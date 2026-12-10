unit transitionrelay;

{$mode objfpc}{$H+}

interface

uses Windows, SysUtils;

const
  RelayStartupDeferredCode = 5;

type
  ETransitionRelay = class(Exception);

  TRelayTask = record
    Name, ImagePath, WorkingDirectory, Arguments, Principal: UnicodeString;
    AtStartup, OnShutdown: Boolean;
  end;

  TRelayTaskStatus = (rtsAbsent, rtsBoot, rtsImmediate, rtsDisabled);

  TRelayObservation = record
    Status: TRelayTaskStatus;
    Busy, AtStartup: Boolean;
    LastRun: Int64;
    ExitCode: DWORD;
  end;

  TRelayScheduler = class
    procedure RegisterNew(const Task: TRelayTask); virtual; abstract;
    procedure RunNow(const Name: UnicodeString); virtual; abstract;
    function OwnedStatus(const Task: TRelayTask): TRelayTaskStatus; virtual; abstract;
    procedure DisableOwned(const Task: TRelayTask); virtual; abstract;
    procedure DeleteOwned(const Task: TRelayTask); virtual; abstract;
    function ObserveOwned(const Task: TRelayTask): TRelayObservation; virtual;
    procedure EnableOwnedBoot(const Task: TRelayTask); virtual;
  end;

{$IFDEF N6B_FIXTURE}
function CreateWindowsRelayFixtureScheduler: TRelayScheduler;
procedure StageInitialRelayAttempt(const Root, ID: UnicodeString; AtStartup: Boolean);
{$ENDIF}
procedure RequireSystemRelayProcess;
procedure SetShutdownStartupTask(const Root, ID: UnicodeString; Enable: Boolean);
procedure CheckShutdownStartupTask(const Root, ID: UnicodeString);
procedure CancelUnclaimedBootRelay(Scheduler: TRelayScheduler; const Root, ID: UnicodeString);
procedure CheckSettledRelay(Scheduler: TRelayScheduler; const Root, ID: UnicodeString;
  Remove, AllowAbsent: Boolean);
procedure ProgramRelay(Scheduler: TRelayScheduler; const ProtectedRoot, TransitionID: UnicodeString;
  WaptExitActive: Boolean);
procedure EnsureRelay(Scheduler: TRelayScheduler; const ProtectedRoot, TransitionID: UnicodeString;
  WaptExitActive: Boolean);
procedure RetireRelay(Scheduler: TRelayScheduler; const ProtectedRoot, TransitionID: UnicodeString;
  Remove: Boolean);
procedure RequireAbsentRelay(Scheduler: TRelayScheduler; const ProtectedRoot, TransitionID: UnicodeString);
procedure RequireAbsentHistoricalRelay(const ProtectedRoot, TransitionID: UnicodeString);
procedure RetireHistoricalRelay(const ProtectedRoot, TransitionID: UnicodeString; Remove: Boolean);
function IsAttributedRelayTimeout(const Observed: TRelayObservation;
  AtStartup, Started, TimedOut: Boolean; Baseline: Int64): Boolean;
procedure ProgramManagedRelay(Scheduler: TRelayScheduler; const Root, ID: UnicodeString;
  AtStartup, Resume: Boolean);
function BeginManagedRelay(Scheduler: TRelayScheduler; const Root, ID: UnicodeString): string;
procedure RecordManagedRelayTimeout(const Root: UnicodeString; const Nonce: string);
function BeginHistoricalRelayAttempt(const ID: UnicodeString; out Root: UnicodeString;
  Claim: Boolean = True): string;
procedure ScheduleHistoricalRelay(const ProtectedRoot, TransitionID: UnicodeString;
  const ApprovedDigest: string; Resume: Boolean = False);

implementation

uses ActiveX, ComObj, Variants, Classes, fpjson, jsonparser, jsonscanner,
  transitionprecheck, transitionhandoff, transitionsecurity, transitionstorage;

const
  SystemSID = 'S-1-5-18';
  PayloadPath = 'staging\payload';
  EnginePath = 'patchs\wapttransition.exe';
  TaskCreate = 2;
  TaskLogonServiceAccount = 5;
  TaskTriggerBoot = 8;
  TaskTriggerEvent = 0;
  ShutdownSubscription = '<QueryList><Query Id="0" Path="System"><Select Path="System">' +
    '*[System[Provider[@Name=''User32''] and EventID=1074]]</Select></Query></QueryList>';
  TaskActionExec = 0;
  TaskInstancesIgnoreNew = 2;
  TaskRunLevelHighest = 1;
  TaskStateQueued = 2;
  TaskStateRunning = 4;
  TaskHasNotRun = $00041303;
  RelayLockTimeoutCode = 4;
  MoveFileWriteThrough = $00000008;

type
  TWindowsRelayScheduler = class(TRelayScheduler)
  private
    Service, Folder: OleVariant;
    procedure Connect;
    function FindOwned(const Task: TRelayTask): OleVariant;
  public
    procedure RegisterNew(const Task: TRelayTask); override;
    procedure RunNow(const Name: UnicodeString); override;
    function OwnedStatus(const Task: TRelayTask): TRelayTaskStatus; override;
    procedure DisableOwned(const Task: TRelayTask); override;
    procedure DeleteOwned(const Task: TRelayTask); override;
    function ObserveOwned(const Task: TRelayTask): TRelayObservation; override;
    procedure EnableOwnedBoot(const Task: TRelayTask); override;
  end;

function TRelayScheduler.ObserveOwned(const Task: TRelayTask): TRelayObservation;
begin
  raise ETransitionRelay.Create('Scheduler cannot establish relay attempt outcome');
end;

procedure TRelayScheduler.EnableOwnedBoot(const Task: TRelayTask);
begin
  raise ETransitionRelay.Create('Scheduler cannot rearm the existing boot task');
end;

{$IFDEF N6B_FIXTURE}
function CreateWindowsRelayFixtureScheduler: TRelayScheduler;
begin
  Result := TWindowsRelayScheduler.Create;
end;
{$ENDIF}

function RelayTask(const ProtectedRoot, TransitionID: UnicodeString; AtStartup: Boolean): TRelayTask;
var
  Id: TGUID;
begin
  if not TryStringToGUID(UTF8Encode(TransitionID), Id) or (UnicodeString(GUIDToString(Id)) <> TransitionID) then
    raise ETransitionRelay.Create('Invalid relay transition identifier');
  Result.Name := 'PADIT-Transition-' + Copy(TransitionID, 2, 36);
  Result.WorkingDirectory := IncludeTrailingPathDelimiter(ProtectedRoot) + PayloadPath;
  Result.ImagePath := IncludeTrailingPathDelimiter(Result.WorkingDirectory) + EnginePath;
  Result.Arguments := '--historical-relay ' + TransitionID;
  Result.Principal := SystemSID;
  Result.AtStartup := AtStartup;
  Result.OnShutdown := False;
end;

procedure ProgramRelay(Scheduler: TRelayScheduler; const ProtectedRoot, TransitionID: UnicodeString;
  WaptExitActive: Boolean);
var
  Task: TRelayTask;
begin
  Task := RelayTask(ProtectedRoot, TransitionID, WaptExitActive);
  try
    Scheduler.RegisterNew(Task);
  except
    on E: Exception do
      raise ETransitionRelay.Create('Cannot register a new historical relay: ' + E.Message);
  end;
  if not Task.AtStartup then
    try
      Scheduler.RunNow(Task.Name);
    except
      on E: Exception do
        // The request may have reached the scheduler. Keep the registration for reconciliation.
        raise ETransitionRelay.Create('Historical relay launch outcome is uncertain: ' + E.Message);
    end;
end;

procedure EnsureRelay(Scheduler: TRelayScheduler; const ProtectedRoot, TransitionID: UnicodeString;
  WaptExitActive: Boolean);
begin
  case Scheduler.OwnedStatus(RelayTask(ProtectedRoot, TransitionID, WaptExitActive)) of
    rtsAbsent: ProgramRelay(Scheduler, ProtectedRoot, TransitionID, WaptExitActive);
    rtsBoot: Exit; // A previously armed boot trigger is still pending.
    rtsImmediate: raise ETransitionRelay.Create('Existing immediate relay has an uncertain launch outcome');
    rtsDisabled: raise ETransitionRelay.Create('Historical relay trigger was already consumed');
  end;
end;

procedure RetireRelay(Scheduler: TRelayScheduler; const ProtectedRoot, TransitionID: UnicodeString;
  Remove: Boolean);
var
  Task: TRelayTask;
  Status: TRelayTaskStatus;
begin
  Task := RelayTask(ProtectedRoot, TransitionID, False);
  try
    Status := Scheduler.OwnedStatus(Task);
    if Status = rtsAbsent then Exit;
    if Remove then Scheduler.DeleteOwned(Task)
    else if Status <> rtsDisabled then Scheduler.DisableOwned(Task);
  except
    on E: Exception do raise ETransitionRelay.Create('Cannot retire the historical relay: ' + E.Message);
  end;
end;

procedure TWindowsRelayScheduler.Connect;
begin
  if not VarIsEmpty(Folder) then Exit;
  Service := CreateOleObject('Schedule.Service');
  Service.Connect;
  Folder := Service.GetFolder(WideString('\'));
end;

function SidToText(Value: PSID; out ResultText: PWideChar): BOOL; stdcall;
  external 'advapi32.dll' name 'ConvertSidToStringSidW';

function IsSystemAccount(const Account: UnicodeString): Boolean;
var
  Sid: array[0..67] of Byte;
  Domain: array[0..255] of WideChar;
  SidSize, DomainSize: DWORD;
  Use: SID_NAME_USE;
  Text: PWideChar;

begin
  if Account = SystemSID then Exit(True);
  SidSize := SizeOf(Sid);
  DomainSize := Length(Domain);
  Result := False;
  if not LookupAccountNameW(nil, PWideChar(Account), @Sid[0], SidSize, @Domain[0], DomainSize, Use) then Exit;
  if not SidToText(PSID(@Sid[0]), Text) then Exit;
  try
    Result := UnicodeString(Text) = SystemSID;
  finally
    LocalFree(HLOCAL(Text));
  end;
end;

function TWindowsRelayScheduler.FindOwned(const Task: TRelayTask): OleVariant;
var
  Definition, Actions, Action, Principal: OleVariant;
  UserId: UnicodeString;
begin
  Connect;
  try
    Result := Folder.GetTask(WideString(Task.Name));
  except
    on E: EOleSysError do
      if DWORD(E.ErrorCode) = $80070002 then Exit(Unassigned) else raise;
  end;
  Definition := Result.Definition;
  Principal := Definition.Principal;
  UserId := UnicodeString(Principal.UserId);
  Actions := Definition.Actions;
  if Integer(Actions.Count) <> 1 then
    raise ETransitionRelay.Create('Unexpected actions in existing relay task');
  Action := Actions.Item[1];
  if (Integer(Action.&Type) <> TaskActionExec) or
     (Integer(Principal.LogonType) <> TaskLogonServiceAccount) or
     not IsSystemAccount(UserId) or
     not UnicodeSameText(UnicodeString(Action.Path), Task.ImagePath) or
     not UnicodeSameText(UnicodeString(Action.WorkingDirectory), Task.WorkingDirectory) or
     (UnicodeString(Action.Arguments) <> Task.Arguments) then
    raise ETransitionRelay.Create('Existing task does not belong to this transition');
end;

function TWindowsRelayScheduler.OwnedStatus(const Task: TRelayTask): TRelayTaskStatus;
var
  Registered, Triggers, Trigger: OleVariant;
begin
  Registered := FindOwned(Task);
  if VarIsEmpty(Registered) then Exit(rtsAbsent);
  if not Boolean(Registered.Enabled) then Exit(rtsDisabled);
  Triggers := Registered.Definition.Triggers;
  if Integer(Triggers.Count) = 0 then Exit(rtsImmediate);
  if Integer(Triggers.Count) = 1 then
  begin
    Trigger := Triggers.Item[1];
    if (Integer(Trigger.&Type) = TaskTriggerBoot) and Boolean(Trigger.Enabled) then Exit(rtsBoot);
  end;
  raise ETransitionRelay.Create('Existing relay has an unexpected trigger');
end;

function TWindowsRelayScheduler.ObserveOwned(const Task: TRelayTask): TRelayObservation;
var
  Registered, Instances, Definition, Triggers, Trigger: OleVariant;
  State: Integer;

  function Busy: Boolean;
  begin
    State := Integer(Registered.State);
    if not (State in [1..4]) then raise ETransitionRelay.Create('Historical relay task state is unknown');
    Instances := Registered.GetInstances(0);
    Result := (State in [TaskStateQueued, TaskStateRunning]) or (Integer(Instances.Count) <> 0);
  end;

begin
  Result := Default(TRelayObservation);
  Registered := FindOwned(Task);
  if VarIsEmpty(Registered) then Exit;
  Definition := Registered.Definition;
  Triggers := Definition.Triggers;
  case Integer(Triggers.Count) of
    0: Result.AtStartup := False;
    1:
      begin
        Trigger := Triggers.Item[1];
        if (Integer(Trigger.&Type) <> TaskTriggerBoot) or not Boolean(Trigger.Enabled) then
          raise ETransitionRelay.Create('Existing relay has an unexpected trigger');
        Result.AtStartup := True;
      end;
  else
    raise ETransitionRelay.Create('Existing relay has an unexpected trigger');
  end;
  if Boolean(Definition.Settings.AllowDemandStart) = Result.AtStartup then
    raise ETransitionRelay.Create('Existing relay has unexpected demand-start settings');
  if not Boolean(Registered.Enabled) then Result.Status := rtsDisabled
  else if Result.AtStartup then Result.Status := rtsBoot
  else Result.Status := rtsImmediate;
  Result.Busy := Busy;
  Result.LastRun := Round(VarToDateTime(Registered.LastRunTime) * 86400000);
  Result.ExitCode := DWORD(Integer(Registered.LastTaskResult));
  Result.Busy := Busy or Result.Busy;
  if Result.LastRun <> Round(VarToDateTime(Registered.LastRunTime) * 86400000) then Result.Busy := True;
end;

procedure TWindowsRelayScheduler.EnableOwnedBoot(const Task: TRelayTask);
var
  Registered: OleVariant;
begin
  Registered := FindOwned(Task);
  if VarIsEmpty(Registered) then raise ETransitionRelay.Create('Existing boot task is missing');
  Registered.Enabled := True;
end;

procedure TWindowsRelayScheduler.DisableOwned(const Task: TRelayTask);
var
  Registered: OleVariant;
begin
  Registered := FindOwned(Task);
  if not VarIsEmpty(Registered) then Registered.Enabled := False;
end;

procedure TWindowsRelayScheduler.DeleteOwned(const Task: TRelayTask);
begin
  if not VarIsEmpty(FindOwned(Task)) then Folder.DeleteTask(WideString(Task.Name), 0);
end;

procedure RetireHistoricalRelay(const ProtectedRoot, TransitionID: UnicodeString; Remove: Boolean);
var
  Scheduler: TWindowsRelayScheduler;
begin
  OleCheck(CoInitialize(nil));
  try
    Scheduler := TWindowsRelayScheduler.Create;
    try
      RetireRelay(Scheduler, ProtectedRoot, TransitionID, Remove);
    finally
      Scheduler.Free;
    end;
  finally
    CoUninitialize;
  end;
end;

procedure TWindowsRelayScheduler.RegisterNew(const Task: TRelayTask);
var
  Definition, Settings, Principal, Action, Trigger, Registered: OleVariant;
begin
  Connect;
  Definition := Service.NewTask(0);
  Principal := Definition.Principal;
  Principal.UserId := WideString(Task.Principal);
  Principal.LogonType := TaskLogonServiceAccount;
  Principal.RunLevel := TaskRunLevelHighest;
  Settings := Definition.Settings;
  Settings.MultipleInstances := TaskInstancesIgnoreNew;
  Settings.DisallowStartIfOnBatteries := False;
  Settings.StopIfGoingOnBatteries := False;
  Settings.ExecutionTimeLimit := WideString('PT0S');
  Settings.AllowDemandStart := not (Task.AtStartup or Task.OnShutdown);
  if Task.OnShutdown then
  begin
    Settings.StartWhenAvailable := False;
    Settings.ExecutionTimeLimit := WideString('PT1M');
    Trigger := Definition.Triggers.Create(TaskTriggerEvent);
    Trigger.Subscription := WideString(ShutdownSubscription);
    Trigger.Enabled := True;
  end
  else if Task.AtStartup then
  begin
    Trigger := Definition.Triggers.Create(TaskTriggerBoot);
    Trigger.Enabled := True;
    Settings.AllowDemandStart := False;
  end;
  // Without a trigger, immediate mode runs only on the explicit Run request.
  Action := Definition.Actions.Create(TaskActionExec);
  Action.Path := WideString(Task.ImagePath);
  Action.WorkingDirectory := WideString(Task.WorkingDirectory);
  Action.Arguments := WideString(Task.Arguments);
  Registered := Folder.RegisterTaskDefinition(WideString(Task.Name), Definition, TaskCreate,
    WideString(Task.Principal), Unassigned, TaskLogonServiceAccount, Unassigned);
end;

procedure TWindowsRelayScheduler.RunNow(const Name: UnicodeString);
var
  Registered, Running: OleVariant;
begin
  Registered := Folder.GetTask(WideString(Name));
  Running := Registered.Run(Unassigned);
end;

procedure RequireAbsentRelay(Scheduler: TRelayScheduler; const ProtectedRoot, TransitionID: UnicodeString);
begin
  if Scheduler.OwnedStatus(RelayTask(ProtectedRoot, TransitionID, False)) <> rtsAbsent then
    raise ETransitionRelay.Create('Existing historical relay prevents preparation abandonment');
end;

procedure RequireAbsentHistoricalRelay(const ProtectedRoot, TransitionID: UnicodeString);
var
  Scheduler: TWindowsRelayScheduler;
begin
  OleCheck(CoInitialize(nil));
  try
    Scheduler := TWindowsRelayScheduler.Create;
    try
      RequireAbsentRelay(Scheduler, ProtectedRoot, TransitionID);
    finally
      Scheduler.Free;
    end;
  finally
    CoUninitialize;
  end;
end;

type
  TRelayAttempt = record
    TransitionID, Nonce: string;
    AtStartup: Boolean;
    Baseline: Int64;
  end;

function CanonicalID(const Value: string): Boolean;
var
  Id: TGUID;
begin
  Result := TryStringToGUID(Value, Id) and (GUIDToString(Id) = Value);
end;

function AttemptPath(const Root: UnicodeString): UnicodeString;
begin
  Result := IncludeTrailingPathDelimiter(Root) + 'staging\relay-attempt.json';
end;

function AttemptMarker(const Root, Kind: UnicodeString; const Nonce: string): UnicodeString;
begin
  if not CanonicalID(Nonce) then raise ETransitionRelay.Create('Invalid relay attempt nonce');
  Result := IncludeTrailingPathDelimiter(Root) + 'staging\relay-' + Kind + '-' + UnicodeString(Nonce);
end;

function HasAttemptMarker(const Path: UnicodeString): Boolean;
var
  Handle: THandle;
  Code: DWORD;
begin
  Handle := OpenStorageFile(Path, GENERIC_READ, FILE_SHARE_READ, OPEN_EXISTING);
  if Handle = INVALID_HANDLE_VALUE then
  begin
    Code := GetLastError;
    if Code <> ERROR_FILE_NOT_FOUND then RaiseLastOSError(Code);
    Exit(False);
  end;
  try
    if GetFileSize(Handle, nil) <> 0 then raise ETransitionRelay.Create('Invalid relay attempt marker');
    Result := True;
  finally
    CloseHandle(Handle);
  end;
end;

procedure WriteAttemptMarker(const Path: UnicodeString);
var
  Handle: THandle;
begin
  Handle := OpenStorageFile(Path, GENERIC_WRITE, 0, CREATE_NEW);
  if Handle = INVALID_HANDLE_VALUE then
    raise ETransitionRelay.Create('Relay attempt marker already exists or could not be created');
  try
    if not FlushFileBuffers(Handle) then RaiseLastOSError;
  finally
    CloseHandle(Handle);
  end;
end;

function ReadAttempt(const Root: UnicodeString; out Attempt: TRelayAttempt): Boolean;
var
  Handle: THandle;
  Code, Size, Count: DWORD;
  Text: UTF8String;
  Data: TJSONData;
  Fields: TJSONObject;
  Parser: TJSONParser;
begin
  Handle := OpenStorageFile(AttemptPath(Root), GENERIC_READ, FILE_SHARE_READ, OPEN_EXISTING);
  if Handle = INVALID_HANDLE_VALUE then
  begin
    Code := GetLastError;
    if Code <> ERROR_FILE_NOT_FOUND then RaiseLastOSError(Code);
    Exit(False);
  end;
  try
    Size := GetFileSize(Handle, nil);
    if (Size = 0) or (Size > 4096) then raise ETransitionRelay.Create('Invalid relay attempt size');
    SetLength(Text, Size);
    if not ReadFile(Handle, Text[1], Size, Count, nil) or (Count <> Size) then RaiseLastOSError;
    Parser := TJSONParser.Create(Text, [joUTF8, joStrict]);
    try
      Data := Parser.Parse;
      try
        if not (Data is TJSONObject) then raise ETransitionRelay.Create('Invalid relay attempt document');
        Fields := TJSONObject(Data);
        if (Fields.Count <> 4) or (Fields.Find('transition_id', jtString) = nil) or
          (Fields.Find('nonce', jtString) = nil) or (Fields.Find('at_startup', jtBoolean) = nil) or
          (Fields.Find('baseline', jtString) = nil) then raise ETransitionRelay.Create('Invalid relay attempt fields');
        Attempt.TransitionID := Fields.Strings['transition_id'];
        Attempt.Nonce := Fields.Strings['nonce'];
        Attempt.AtStartup := Fields.Booleans['at_startup'];
        if not CanonicalID(Attempt.TransitionID) or not CanonicalID(Attempt.Nonce) or
          not TryStrToInt64(Fields.Strings['baseline'], Attempt.Baseline) or (Attempt.Baseline < 0) then
          raise ETransitionRelay.Create('Invalid relay attempt values');
      finally
        Data.Free;
      end;
    finally
      Parser.Free;
    end;
  finally
    CloseHandle(Handle);
  end;
  Result := True;
end;

procedure WriteAttempt(const Root, ID: UnicodeString; AtStartup: Boolean; Baseline: Int64; Initial: Boolean = False);
var
  IdValue: TGUID;
  Data: TJSONObject;
  Text: UTF8String;
  Path, Temporary: UnicodeString;
  Handle: THandle;
  Count: DWORD;
begin
  if CreateGUID(IdValue) <> 0 then raise ETransitionRelay.Create('Cannot create relay attempt identifier');
  Data := TJSONObject.Create;
  try
    Data.Add('transition_id', UTF8Encode(ID));
    Data.Add('nonce', GUIDToString(IdValue));
    Data.Add('at_startup', AtStartup);
    Data.Add('baseline', IntToStr(Baseline));
    Text := Data.AsJSON;
  finally
    Data.Free;
  end;
  Path := AttemptPath(Root);
  Temporary := Path + '.' + UnicodeString(GUIDToString(IdValue)) + '.tmp';
  Handle := OpenStorageFile(Temporary, GENERIC_WRITE, 0, CREATE_NEW);
  if Handle = INVALID_HANDLE_VALUE then RaiseLastOSError;
  try
    try
      if not WriteFile(Handle, Text[1], Length(Text), Count, nil) or (Count <> DWORD(Length(Text))) or
        not FlushFileBuffers(Handle) then RaiseLastOSError;
    finally
      CloseHandle(Handle);
    end;
    if Initial then WriteAttemptMarker(AttemptMarker(Root, 'unregistered', GUIDToString(IdValue)));
    if not MoveFileExW(PWideChar(Temporary), PWideChar(Path), MOVEFILE_REPLACE_EXISTING or MoveFileWriteThrough) then
      RaiseLastOSError;
  except
    DeleteFileW(PWideChar(Temporary));
    raise;
  end;
end;

procedure StageInitialRelayAttempt(const Root, ID: UnicodeString; AtStartup: Boolean);
begin
  WriteAttempt(Root, ID, AtStartup, 0, True);
end;

procedure CancelUnclaimedBootRelay(Scheduler: TRelayScheduler; const Root, ID: UnicodeString);
var
  Task: TRelayTask;
  Attempt: TRelayAttempt;
  Observed: TRelayObservation;
  WindowsScheduler: TWindowsRelayScheduler;
begin
  WindowsScheduler := nil;
  if Scheduler = nil then
  begin
    OleCheck(CoInitialize(nil));
    try
      WindowsScheduler := TWindowsRelayScheduler.Create;
    except
      CoUninitialize;
      raise;
    end;
    Scheduler := WindowsScheduler;
  end;
  try
    Task := RelayTask(Root, ID, True);
    Observed := Scheduler.ObserveOwned(Task);
    if Observed.Status = rtsAbsent then Exit;
    if not ReadAttempt(Root, Attempt) or (Attempt.TransitionID <> UTF8Encode(ID)) or
      not Attempt.AtStartup or not Observed.AtStartup or Observed.Busy or
      HasAttemptMarker(AttemptMarker(Root, 'started', Attempt.Nonce)) then
      raise ETransitionRelay.Create('Cannot cancel an active or unattributed boot relay');
    if Observed.Status <> rtsDisabled then Scheduler.DisableOwned(Task);
    Observed := Scheduler.ObserveOwned(Task);
    if Observed.Status = rtsAbsent then Exit;
    if Observed.Busy or (Observed.Status <> rtsDisabled) then
      raise ETransitionRelay.Create('Boot relay is not disabled and idle');
    Scheduler.DeleteOwned(Task);
    RequireAbsentRelay(Scheduler, Root, ID);
  finally
    if WindowsScheduler <> nil then
    begin
      WindowsScheduler.Free;
      CoUninitialize;
    end;
  end;
end;

procedure CheckSettledRelay(Scheduler: TRelayScheduler; const Root, ID: UnicodeString;
  Remove, AllowAbsent: Boolean);
var
  Task: TRelayTask;
  Attempt: TRelayAttempt;
  Observed: TRelayObservation;
  WindowsScheduler: TRelayScheduler;
begin
  if not ReadAttempt(Root, Attempt) or (Attempt.TransitionID <> UTF8Encode(ID)) then
    raise ETransitionRelay.Create('Missing matching claimed relay attempt');
  if not HasAttemptMarker(AttemptMarker(Root, 'started', Attempt.Nonce)) then
    raise ETransitionRelay.Create('Claimed relay attempt lacks its start marker');
  Task := RelayTask(Root, ID, Attempt.AtStartup);
  WindowsScheduler := nil;
  if Scheduler = nil then
  begin
    OleCheck(CoInitialize(nil));
    try
      WindowsScheduler := TWindowsRelayScheduler.Create;
    except
      CoUninitialize;
      raise;
    end;
    Scheduler := WindowsScheduler;
  end;
  try
    Observed := Scheduler.ObserveOwned(Task);
    if Observed.Status = rtsAbsent then
    begin
      if AllowAbsent then Exit;
      raise ETransitionRelay.Create('Claimed relay task is missing');
    end;
    if Observed.Busy or (Observed.Status <> rtsDisabled) or
      (Observed.AtStartup <> Attempt.AtStartup) then
      raise ETransitionRelay.Create('Claimed relay task is not disabled and idle');
    if Remove then
    begin
      Scheduler.DeleteOwned(Task);
      RequireAbsentRelay(Scheduler, Root, ID);
    end;
  finally
    if WindowsScheduler <> nil then
    begin
      WindowsScheduler.Free;
      CoUninitialize;
    end;
  end;
end;

function IsAttributedRelayTimeout(const Observed: TRelayObservation;
  AtStartup, Started, TimedOut: Boolean; Baseline: Int64): Boolean;
begin
  Result := not Observed.Busy and (Observed.AtStartup = AtStartup) and
    ((AtStartup and (Observed.Status = rtsDisabled)) or
     (not AtStartup and (Observed.Status = rtsImmediate))) and
    Started and TimedOut and (Observed.ExitCode = RelayLockTimeoutCode) and
    (Observed.LastRun > Baseline);
end;

procedure ProgramManagedRelay(Scheduler: TRelayScheduler; const Root, ID: UnicodeString;
  AtStartup, Resume: Boolean);
var
  Task: TRelayTask;
  Attempt: TRelayAttempt;
  Observed: TRelayObservation;
  Started, ExistingAttempt: Boolean;
  Unregistered: UnicodeString;
begin
  ExistingAttempt := ReadAttempt(Root, Attempt);
  if not ExistingAttempt then
  begin
    if Resume then raise ETransitionRelay.Create('No persisted relay attempt to resume');
    RequireAbsentRelay(Scheduler, Root, ID);
    StageInitialRelayAttempt(Root, ID, AtStartup);
    if not ReadAttempt(Root, Attempt) then raise ETransitionRelay.Create('Missing staged relay attempt');
  end;
  if Attempt.TransitionID <> UTF8Encode(ID) then raise ETransitionRelay.Create('Relay attempt belongs to another transition');
  Task := RelayTask(Root, ID, Attempt.AtStartup);
  Observed := Scheduler.ObserveOwned(Task);
  if Observed.Busy then raise ETransitionRelay.Create('Historical relay instance is active or queued');
  Unregistered := AttemptMarker(Root, 'unregistered', Attempt.Nonce);
  if Observed.Status = rtsAbsent then
  begin
    if (Attempt.Baseline <> 0) or not HasAttemptMarker(Unregistered) or
      HasAttemptMarker(AttemptMarker(Root, 'registering', Attempt.Nonce)) or
      HasAttemptMarker(AttemptMarker(Root, 'started', Attempt.Nonce)) or
      HasAttemptMarker(AttemptMarker(Root, 'timeout', Attempt.Nonce)) then
      raise ETransitionRelay.Create('Missing historical relay task with uncertain execution');
    if ExistingAttempt and not Resume then
      raise ETransitionRelay.Create('Missing task requires explicit relay resumption');
    // Keep an irreversible boundary before the first scheduler call.
    WriteAttemptMarker(AttemptMarker(Root, 'registering', Attempt.Nonce));
    ProgramRelay(Scheduler, Root, ID, Attempt.AtStartup);
    Exit;
  end;
  if (Observed.AtStartup <> Attempt.AtStartup) or
    (HasAttemptMarker(Unregistered) and
     not HasAttemptMarker(AttemptMarker(Root, 'registering', Attempt.Nonce))) then
    raise ETransitionRelay.Create('Existing historical relay task is inconsistent with its attempt');
  Started := HasAttemptMarker(AttemptMarker(Root, 'started', Attempt.Nonce));
  if Attempt.AtStartup and (Observed.Status = rtsBoot) and not Started then
  begin
    if ((Attempt.Baseline = 0) and (Observed.ExitCode = TaskHasNotRun)) or
      ((Attempt.Baseline > 0) and (Observed.LastRun = Attempt.Baseline) and
       (Observed.ExitCode = RelayLockTimeoutCode)) or
      ((Observed.LastRun > Attempt.Baseline) and (Observed.ExitCode = RelayStartupDeferredCode)) then Exit;
    Scheduler.DisableOwned(Task);
    raise ETransitionRelay.Create('Armed boot task has an uncertain previous run; trigger disabled');
  end;
  if not Resume then raise ETransitionRelay.Create('Existing relay requires explicit outcome reconciliation');
  if not IsAttributedRelayTimeout(Observed, Attempt.AtStartup, Started,
    HasAttemptMarker(AttemptMarker(Root, 'timeout', Attempt.Nonce)), Attempt.Baseline) then
    raise ETransitionRelay.Create('Relay lock timeout is not attributable to the last attempt');
  WriteAttempt(Root, ID, Attempt.AtStartup, Observed.LastRun);
  if Attempt.AtStartup then Scheduler.EnableOwnedBoot(Task)
  else Scheduler.RunNow(Task.Name);
end;

function BeginManagedRelay(Scheduler: TRelayScheduler; const Root, ID: UnicodeString): string;
var
  Attempt: TRelayAttempt;
  Observed: TRelayObservation;
  Task: TRelayTask;
  Started: UnicodeString;
begin
  if not ReadAttempt(Root, Attempt) or (Attempt.TransitionID <> UTF8Encode(ID)) then
    raise ETransitionRelay.Create('Relay has no matching persisted attempt');
  Task := RelayTask(Root, ID, Attempt.AtStartup);
  Observed := Scheduler.ObserveOwned(Task);
  if (Observed.Status = rtsAbsent) or not Observed.Busy or
    (Observed.AtStartup <> Attempt.AtStartup) then
    raise ETransitionRelay.Create('Relay start is not attributable to its active scheduled task');
  Started := AttemptMarker(Root, 'started', Attempt.Nonce);
  if HasAttemptMarker(Started) then
  begin
    if Attempt.AtStartup then RetireRelay(Scheduler, Root, ID, False);
    raise ETransitionRelay.Create('Relay attempt was already consumed');
  end;
  WriteAttemptMarker(Started);
  // A boot attempt cannot reach the lock (and return 4) until the
  // trigger is disabled. A duplicate may only try to disable it again.
  if Attempt.AtStartup then RetireRelay(Scheduler, Root, ID, False);
  Result := Attempt.Nonce;
end;

procedure RecordManagedRelayTimeout(const Root: UnicodeString; const Nonce: string);
begin
  WriteAttemptMarker(AttemptMarker(Root, 'timeout', Nonce));
end;

procedure RequireSystemRelayProcess;
var
  Token: THandle;
  Size: DWORD;
  Information: array[0..1023] of Byte;
  Text: PWideChar;
begin
  if not OpenProcessToken(GetCurrentProcess, TOKEN_QUERY, @Token) then RaiseLastOSError;
  try
    if not GetTokenInformation(Token, TokenUser, @Information[0], SizeOf(Information), Size) then RaiseLastOSError;
    if not SidToText(PSID(PPointer(@Information[0])^), Text) then RaiseLastOSError;
    try
      if UnicodeString(Text) <> SystemSID then raise ETransitionRelay.Create('Relay process requires SYSTEM');
    finally
      LocalFree(HLOCAL(Text));
    end;
  finally
    CloseHandle(Token);
  end;
end;

function BeginHistoricalRelayAttempt(const ID: UnicodeString; out Root: UnicodeString;
  Claim: Boolean): string;
var
  Scheduler: TWindowsRelayScheduler;
  Pins: TDirectoryPins;
  Image: UnicodeString;
  Size: DWORD;
  I: Integer;
  Task: TRelayTask;
  Observed: TRelayObservation;
  Attempt: TRelayAttempt;
begin
  RequireSystemRelayProcess;
  Root := SecureTransitionRoot('', Pins);
  try
    SetLength(Image, 32768);
    Size := GetModuleFileNameW(0, PWideChar(Image), Length(Image));
    if (Size = 0) or (Size >= DWORD(Length(Image))) then RaiseLastOSError;
    SetLength(Image, Size);
    if not UnicodeSameText(Image, RelayTask(Root, ID, False).ImagePath) then
      raise ETransitionRelay.Create('Relay attempt requires its protected staged image');
    OleCheck(CoInitialize(nil));
    try
      Scheduler := TWindowsRelayScheduler.Create;
      try
        if not Claim then
        begin
          if not ReadAttempt(Root, Attempt) or (Attempt.TransitionID <> UTF8Encode(ID)) then
            raise ETransitionRelay.Create('Relay has no matching persisted attempt');
          Observed := Scheduler.ObserveOwned(RelayTask(Root, ID, Attempt.AtStartup));
          if (Observed.Status = rtsAbsent) or not Observed.Busy or
            (Observed.AtStartup <> Attempt.AtStartup) or
            HasAttemptMarker(AttemptMarker(Root, 'started', Attempt.Nonce)) then
            raise ETransitionRelay.Create('Relay is not an unconsumed scheduled invocation');
          Exit(Attempt.Nonce);
        end;
        try
          Result := BeginManagedRelay(Scheduler, Root, ID);
        except
          // An already-invoked boot task with ambiguous evidence must not
          // keep starting at later boots when the scheduler is reachable.
          try
            Task := RelayTask(Root, ID, False);
            Observed := Scheduler.ObserveOwned(Task);
            if Observed.Busy and (Observed.Status = rtsBoot) then Scheduler.DisableOwned(Task);
          except
            // Preserve the original failure. No lock wait or work follows.
          end;
          raise;
        end;
      finally
        Scheduler.Free;
      end;
    finally
      CoUninitialize;
    end;
  finally
    for I := High(Pins) downto Low(Pins) do CloseHandle(Pins[I]);
  end;
end;

function ShutdownStartupTask(const Root, ID: UnicodeString): TRelayTask;
begin
  Result := RelayTask(Root, ID, False);
  Result.Name := Result.Name + '-Startup';
  Result.OnShutdown := True;
  Result.Arguments := '--suspend-startup ' + ID;
end;

function FindShutdownStartupTask(Scheduler: TWindowsRelayScheduler; const Task: TRelayTask): OleVariant;
var
  Triggers, Trigger: OleVariant;
begin
  Result := Scheduler.FindOwned(Task);
  if VarIsEmpty(Result) then Exit;
  Triggers := Result.Definition.Triggers;
  if Integer(Triggers.Count) <> 1 then
    raise ETransitionRelay.Create('Startup suspension task has unexpected triggers');
  Trigger := Triggers.Item[1];
  if (Integer(Trigger.&Type) <> TaskTriggerEvent) or not Boolean(Trigger.Enabled) or
    (UnicodeString(Trigger.Subscription) <> ShutdownSubscription) or
    Boolean(Result.Definition.Settings.AllowDemandStart) then
    raise ETransitionRelay.Create('Startup suspension task has an unexpected trigger');
end;

procedure SetShutdownStartupTask(const Root, ID: UnicodeString; Enable: Boolean);
var
  Scheduler: TWindowsRelayScheduler;
  Task: TRelayTask;
  Registered: OleVariant;
begin
  Task := ShutdownStartupTask(Root, ID);
  OleCheck(CoInitialize(nil));
  try
    Scheduler := TWindowsRelayScheduler.Create;
    try
      Registered := FindShutdownStartupTask(Scheduler, Task);
      if Enable then
      begin
        if VarIsEmpty(Registered) then Scheduler.RegisterNew(Task)
        else if not Boolean(Registered.Enabled) then Registered.Enabled := True;
      end
      else if not VarIsEmpty(Registered) then
      begin
        Registered.Enabled := False;
        Scheduler.DeleteOwned(Task);
      end;
    finally
      VarClear(Registered);
      Scheduler.Free;
    end;
  finally
    CoUninitialize;
  end;
end;

procedure CheckShutdownStartupTask(const Root, ID: UnicodeString);
var
  Scheduler: TWindowsRelayScheduler;
  Registered: OleVariant;
begin
  RequireSystemRelayProcess;
  OleCheck(CoInitialize(nil));
  try
    Scheduler := TWindowsRelayScheduler.Create;
    try
      Registered := FindShutdownStartupTask(Scheduler, ShutdownStartupTask(Root, ID));
      if VarIsEmpty(Registered) then raise ETransitionRelay.Create('Missing Startup suspension task');
      if not Boolean(Registered.Enabled) or (Integer(Registered.GetInstances(0).Count) = 0) then
        raise ETransitionRelay.Create('Startup suspension task is not running');
    finally
      VarClear(Registered);
      Scheduler.Free;
    end;
  finally
    CoUninitialize;
  end;
end;

procedure ScheduleHistoricalRelay(const ProtectedRoot, TransitionID: UnicodeString;
  const ApprovedDigest: string; Resume: Boolean);
var
  Locks: TPayloadLocks;
  Payload: UnicodeString;
  Scheduler: TWindowsRelayScheduler;
begin
  if ApprovedDigest = '' then
    raise ETransitionRelay.Create('Approved manifest digest is missing');
  Payload := IncludeTrailingPathDelimiter(ProtectedRoot) + PayloadPath;
  LockVerifiedPayload(Payload, ApprovedDigest, Locks);
  try
    OleCheck(CoInitialize(nil));
    try
      Scheduler := TWindowsRelayScheduler.Create;
      try
        ProgramManagedRelay(Scheduler, ProtectedRoot, TransitionID, True, Resume);
      finally
        Scheduler.Free;
      end;
    finally
      CoUninitialize;
    end;
  finally
    ReleasePayload(Locks);
  end;
end;

end.
