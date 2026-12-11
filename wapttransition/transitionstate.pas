unit transitionstate;

{$mode objfpc}{$H+}

interface

uses Windows, SysUtils;

procedure PrepareUpgrade(const Source, Digest: UnicodeString; const PlanText: UTF8String);
procedure RunUpgrade;
type TUpgradeAction = (uaDefer, uaInstall, uaRegister);
function HistoricalTaskBlocks(Enabled: Boolean; State: Integer;
  HasInputs, FutureRun, BootPending: Boolean): Boolean;
function RetryExhausted(Installed: Boolean; Attempts, RegistrationAttempts: Integer): Boolean;
procedure CheckRetainedInventory(const Inventory: RawByteString; const InstallDir: UnicodeString;
  const Files: array of UnicodeString; const PersistentDir: UnicodeString);
function DecideUpgrade(Installed, Conflict: Boolean): TUpgradeAction;

implementation

uses Classes, fpjson, jsonparser, ActiveX, ComObj, Variants, DateUtils, ShellApi,
  transitionstorage, transitionhandoff, transitionsecurity, transitioninstall;

const
  TaskName = 'PADIT-Transition';
  PlanName = 'upgrade.json';
  MaxAttempts = 3;
  MaxRegistrationAttempts = 3;
  MoveFileWriteThrough = $00000008;
  RestartRequired = 3010;
  PrerequisiteRestartRequired = 8;

type
  TProcessEntry = record
    Size, Usage, ProcessId: DWORD;
    DefaultHeap: PtrUInt;
    ModuleId, Threads, ParentId: DWORD;
    Priority: LongInt;
    Flags: DWORD;
    ExeFile: array[0..MAX_PATH - 1] of WideChar;
  end;

function CreateToolhelp32Snapshot(Flags, ProcessId: DWORD): THandle;
  stdcall; external 'kernel32.dll' name 'CreateToolhelp32Snapshot';
function Process32First(Snapshot: THandle; var Entry: TProcessEntry): BOOL;
  stdcall; external 'kernel32.dll' name 'Process32FirstW';
function Process32Next(Snapshot: THandle; var Entry: TProcessEntry): BOOL;
  stdcall; external 'kernel32.dll' name 'Process32NextW';

function ReplaceFileW(Replaced, Replacement, Backup: PWideChar; Flags: DWORD;
  Exclude, Reserved: Pointer): BOOL; stdcall; external 'kernel32.dll';

function PathMatchSpecW(const Path, Spec: PWideChar): BOOL; stdcall; external 'shlwapi.dll';

procedure Require(OK: Boolean; const Diagnostic: string);
begin
  if not OK then raise Exception.Create(Diagnostic);
end;

function DecideUpgrade(Installed, Conflict: Boolean): TUpgradeAction;
begin
  if Conflict then Exit(uaDefer);
  if Installed then Exit(uaRegister);
  Result := uaInstall;
end;

function W(Data: TJSONObject; const Name: string): UnicodeString;
begin
  Result := UTF8Decode(Data.Strings[Name]);
end;

function Quote(const Value: UnicodeString): UnicodeString;
begin
  Require((Value <> '') and (Pos('"', Value) = 0) and (Value[Length(Value)] <> '\'),
    'Invalid transition command argument');
  Result := '"' + Value + '"';
end;

function ReadObject(const Path: UnicodeString): TJSONObject;
var
  Handle: THandle;
  Stream: THandleStream;
  Parsed: TJSONData;
begin
  Handle := OpenStorageFile(Path, GENERIC_READ, FILE_SHARE_READ, OPEN_EXISTING);
  if Handle = INVALID_HANDLE_VALUE then RaiseNTFSError(Path, 'read protected upgrade document');
  try
    Stream := THandleStream.Create(Handle);
    try
      Require((Stream.Size > 0) and (Stream.Size <= 65536), 'Invalid upgrade document size');
      Parsed := GetJSON(Stream, True);
      if not (Parsed is TJSONObject) then
      begin
        Parsed.Free;
        raise Exception.Create('Invalid upgrade document');
      end;
      Result := TJSONObject(Parsed);
    finally
      Stream.Free;
    end;
  finally
    CloseHandle(Handle);
  end;
end;

procedure SaveObject(const Path: UnicodeString; Data: TJSONObject);
var
  Handle: THandle;
  Body: RawByteString;
  Written: DWORD;
  Temp: UnicodeString;
  Id: TGUID;
begin
  OleCheck(CreateGUID(Id));
  Temp := Path + UnicodeString(GUIDToString(Id));
  Handle := OpenStorageFile(Temp, GENERIC_WRITE, 0, CREATE_NEW);
  if Handle = INVALID_HANDLE_VALUE then RaiseNTFSError(Temp, 'create upgrade document');
  try
    try
      Body := Data.AsJSON;
      if not WriteFile(Handle, Body[1], Length(Body), Written, nil) or
        (Written <> DWORD(Length(Body))) or not FlushFileBuffers(Handle) then
        RaiseNTFSError(Temp, 'write upgrade document');
    finally
      CloseHandle(Handle);
    end;
    if not MoveFileExW(PWideChar(Temp), PWideChar(Path),
      MOVEFILE_REPLACE_EXISTING or MoveFileWriteThrough) then RaiseNTFSError(Path, 'publish upgrade document');
  finally
    DeleteFileW(PWideChar(Temp));
  end;
end;

procedure Log(const Root: UnicodeString; const MessageText: string);
var
  Handle: THandle;
  Line: RawByteString;
  Written: DWORD;
begin
  Line := FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + ' ' + MessageText + LineEnding;
  Write(StdErr, Line);
  Handle := OpenStorageFile(Root + 'upgrade.log', FILE_APPEND_DATA, FILE_SHARE_READ, OPEN_ALWAYS);
  if Handle = INVALID_HANDLE_VALUE then Exit;
  try
    WriteFile(Handle, Line[1], Length(Line), Written, nil);
  finally
    CloseHandle(Handle);
  end;
end;

function TaskFolder: OleVariant;
var
  Scheduler: OleVariant;
begin
  Scheduler := CreateOleObject('Schedule.Service');
  Scheduler.Connect;
  Result := Scheduler.GetFolder(WideString('\'));
end;

function FindTask(const Folder: OleVariant; const Name: WideString): OleVariant;
begin
  try
    Result := Folder.GetTask(Name);
  except
    on E: EOleSysError do
      if DWORD(E.ErrorCode) = $80070002 then Exit(Unassigned) else raise;
  end;
end;

procedure ActionsMatch(const Task: OleVariant; const Engine: UnicodeString);
var
  Actions, Action: OleVariant;
begin
  Actions := Task.Definition.Actions;
  Require(Integer(Actions.Count) = 1, 'Unexpected PADIT task definition');
  Action := Actions.Item[1];
  Require((Integer(Action.&Type) = 0) and UnicodeSameText(UnicodeString(Action.Path), Engine) and
    (UnicodeString(Action.Arguments) = '--upgrade-at-boot'), 'Unexpected PADIT task action');
end;

procedure RegisterBootTask(const Engine: UnicodeString);
var
  Scheduler, Folder, Definition, Trigger, Action, Principal, Settings, Task: OleVariant;
begin
  Scheduler := CreateOleObject('Schedule.Service');
  Scheduler.Connect;
  Folder := Scheduler.GetFolder(WideString('\'));
  Task := FindTask(Folder, TaskName);
  if not VarIsEmpty(Task) then
  begin
    ActionsMatch(Task, Engine);
    Require(Boolean(Task.Enabled), 'The protected PADIT upgrade task is disabled');
    Exit;
  end;
  Definition := Scheduler.NewTask(0);
  Principal := Definition.Principal;
  Principal.UserId := WideString('S-1-5-18');
  Principal.LogonType := 5;
  Principal.RunLevel := 1;
  Settings := Definition.Settings;
  Settings.AllowDemandStart := False;
  Settings.StartWhenAvailable := False;
  Settings.DisallowStartIfOnBatteries := False;
  Settings.StopIfGoingOnBatteries := False;
  Settings.MultipleInstances := 2;
  Settings.ExecutionTimeLimit := WideString('PT0S');
  Trigger := Definition.Triggers.Create(8);
  Trigger.Enabled := True;
  Action := Definition.Actions.Create(0);
  Action.Path := WideString(Engine);
  Action.WorkingDirectory := WideString(ExtractFileDir(Engine));
  Action.Arguments := WideString('--upgrade-at-boot');
  Task := Folder.RegisterTaskDefinition(WideString(TaskName), Definition, 2,
    WideString('SYSTEM'), Unassigned, 5, Unassigned);
end;

procedure RemoveBootTask(const Engine: UnicodeString);
var
  Folder, Task: OleVariant;
begin
  Folder := TaskFolder;
  Task := FindTask(Folder, TaskName);
  if VarIsEmpty(Task) then Exit;
  ActionsMatch(Task, Engine);
  Task.Enabled := False;
  Folder.DeleteTask(WideString(TaskName), 0);
end;

function HistoricalTaskBlocks(Enabled: Boolean; State: Integer;
  HasInputs, FutureRun, BootPending: Boolean): Boolean;
begin
  Result := (State in [2, 4]) or (Enabled and HasInputs and (FutureRun or BootPending));
end;

function HistoricalTaskHasInputs(const Task: OleVariant): Boolean;
var
  Actions, Action: OleVariant;
  Launcher, Location, Argument, Command: UnicodeString;
  Args: PPWideChar;
  Count, I: Integer;
begin
  Actions := Task.Definition.Actions;
  if Integer(Actions.Count) <> 1 then Exit(False);
  Action := Actions.Item[1];
  if Integer(Action.&Type) <> 0 then Exit(False);
  Launcher := UnicodeString(Action.Path);
  if not UnicodeSameText(ExtractFileName(Launcher), 'waptdeploy.exe') or not FileExists(Launcher) then
    Exit(False);
  Command := 'waptdeploy.exe ' + UnicodeString(Action.Arguments);
  Args := CommandLineToArgvW(PWideChar(Command), @Count);
  if Args = nil then RaiseLastOSError;
  try
    for I := 1 to Count - 1 do
    begin
      Argument := Args[I];
      if not UnicodeSameText(Copy(Argument, 1, 15), '--waptsetupurl=') then Continue;
      Location := Copy(Argument, 16, MaxInt);
      if (Location = '') then Exit(False);
      if Pos('http://', LowerCase(Location)) = 1 then Exit(True);
      if Pos('https://', LowerCase(Location)) = 1 then Exit(True);
      if not FileExists(Location) then Location := ExtractFilePath(Launcher) + Location;
      Exit(FileExists(Location));
    end;
  finally
    LocalFree(HLOCAL(Args));
  end;
  Result := False;
end;

function PendingHistoricalTask: Boolean;
var
  Task, Triggers, Trigger: OleVariant;
  State, I: Integer;
  Current, Boot, LastRun, Boundary: TDateTime;
  Value: OleVariant;
  BoundaryText: string;
begin
  Task := FindTask(TaskFolder, 'fullwaptupgrade');
  if VarIsEmpty(Task) then Exit(False);
  State := Integer(Task.State);
  if State in [2, 4] then Exit(True);
  if not Boolean(Task.Enabled) or not HistoricalTaskHasInputs(Task) then Exit(False);
  Current := Now;
  Value := Task.NextRunTime;
  if not (VarIsEmpty(Value) or VarIsNull(Value)) and (VarToDateTime(Value) > Current) then Exit(True);
  Value := Task.LastRunTime;
  LastRun := 0;
  if not (VarIsEmpty(Value) or VarIsNull(Value)) then LastRun := VarToDateTime(Value);
  Boot := Current - (GetTickCount64 / MSecsPerDay);
  Triggers := Task.Definition.Triggers;
  for I := 1 to Integer(Triggers.Count) do
  begin
    Trigger := Triggers.Item[I];
    if not Boolean(Trigger.Enabled) or (Integer(Trigger.&Type) <> 8) then Continue;
    BoundaryText := VarToStr(Trigger.EndBoundary);
    if (BoundaryText <> '') and TryISO8601ToDate(BoundaryText, Boundary, False) and
      (Boundary <= Current) then Continue;
    BoundaryText := VarToStr(Trigger.StartBoundary);
    if (BoundaryText <> '') and TryISO8601ToDate(BoundaryText, Boundary, False) and
      (Boundary > Boot) then Continue;
    Exit(HistoricalTaskBlocks(True, State, True, False, LastRun < Boot));
  end;
  Result := False;
end;

function HistoricalUpgradeActive: Boolean;
var
  Snapshot: THandle;
  Entry: TProcessEntry;
  Name: UnicodeString;
begin
  if PendingHistoricalTask then Exit(True);
  Snapshot := CreateToolhelp32Snapshot(2, 0);
  if Snapshot = INVALID_HANDLE_VALUE then RaiseLastOSError;
  try
    Entry.Size := SizeOf(Entry);
    if not Process32First(Snapshot, Entry) then RaiseLastOSError;
    repeat
      Name := PWideChar(@Entry.ExeFile[0]);
      if UnicodeSameText(Name, 'waptdeploy.exe') or UnicodeSameText(Name, 'waptagent.exe') or
        UnicodeSameText(Name, 'waptagent.tmp') or UnicodeSameText(Name, 'wapt-get.exe') or
        UnicodeSameText(Name, 'waptexit.exe') then Exit(True);
    until not Process32Next(Snapshot, Entry);
    if GetLastError <> ERROR_NO_MORE_FILES then RaiseLastOSError;
  finally
    CloseHandle(Snapshot);
  end;
  Result := False;
end;

function DigestFile(const Path: UnicodeString): string;
var
  Handle: THandle;
begin
  CheckLocalPath(Path);
  Handle := CreateFileW(PWideChar(Path), GENERIC_READ, FILE_SHARE_READ, nil, OPEN_EXISTING,
    FILE_FLAG_OPEN_REPARSE_POINT, 0);
  if Handle = INVALID_HANDLE_VALUE then RaiseNTFSError(Path, 'read retained identity');
  try
    Result := FileSHA256(Handle);
  finally
    CloseHandle(Handle);
  end;
end;

function UpgradeLock(const Root: UnicodeString; DeferIfBusy: Boolean = False): THandle;
begin
  Result := OpenStorageFile(Root + 'upgrade.lock', GENERIC_READ or GENERIC_WRITE, 0, OPEN_ALWAYS);
  if Result = INVALID_HANDLE_VALUE then
    if not DeferIfBusy or (GetLastError <> ERROR_SHARING_VIOLATION) then
      RaiseNTFSError(Root, 'acquire upgrade lock');
end;

function RetryExhausted(Installed: Boolean; Attempts, RegistrationAttempts: Integer): Boolean;
begin
  if Installed then Result := RegistrationAttempts >= MaxRegistrationAttempts
  else Result := Attempts >= MaxAttempts;
end;

function AtOrBelow(const Path, Parent: UnicodeString): Boolean;
var
  Prefix: UnicodeString;
begin
  Prefix := IncludeTrailingPathDelimiter(Parent);
  Result := UnicodeSameText(Path, Parent) or
    UnicodeSameText(Copy(Path, 1, Length(Prefix)), Prefix);
end;

procedure CheckRealPath(const Path: UnicodeString);
var
  Current, Name: UnicodeString;
  Attributes: DWORD;
begin
  Require((Length(Path) >= 3) and (Copy(Path, 2, 2) = ':\') and (Pos('~', Path) = 0) and
    (Pos(':', Copy(Path, 3, MaxInt)) = 0) and UnicodeSameText(ExpandFileName(Path), Path),
    'Installation path is not canonical');
  Current := Path;
  while Length(Current) > 3 do
  begin
    Name := ExtractFileName(Current);
    Require((Name <> '') and not (Name[Length(Name)] in ['.', ' ']), 'Ambiguous installation path');
    Current := ExtractFileDir(Current);
  end;
  Current := Path;
  while Length(Current) > 3 do
  begin
    Attributes := GetFileAttributesW(PWideChar(Current));
    if Attributes <> INVALID_FILE_ATTRIBUTES then Break;
    Require(GetLastError in [ERROR_FILE_NOT_FOUND, ERROR_PATH_NOT_FOUND],
      'Cannot inspect installation path');
    Current := ExtractFileDir(Current);
  end;
  CheckLocalPath(Current);
end;

procedure CheckRetainedInventory(const Inventory: RawByteString; const InstallDir: UnicodeString;
  const Files: array of UnicodeString; const PersistentDir: UnicodeString);
var
  Data: TJSONData;
  Effects, Destinations: TJSONArray;
  Effect: TJSONObject;
  I, J: Integer;
  Section, Mode: string;
  Relative, Destination, Parent, Path: UnicodeString;

  procedure CheckDestination(const Target: UnicodeString; IsDirectory: Boolean);
  var
    FilePath: UnicodeString;
  begin
    CheckRealPath(Target);
    for FilePath in Files do
      Require(not UnicodeSameText(Target, FilePath) and (IsDirectory or not AtOrBelow(FilePath, Target)),
        'Installer destination overlaps retained historical data: ' + UTF8Encode(FilePath));
    if not IsDirectory then
      Require(not AtOrBelow(Target, PersistentDir) and not AtOrBelow(PersistentDir, Target),
        'Installer destination overlaps historical persistent data');
  end;

begin
  // Inno creates the uninstall slot independently of the explicit inventory.
  for Path in Files do
    if UnicodeSameText(ExtractFileDir(Path), InstallDir) then
      Require(Copy(LowerCase(ExtractFileName(Path)), 1, 5) <> 'unins',
        'Retained file overlaps the Inno uninstall slot');
  if UnicodeSameText(ExtractFileDir(PersistentDir), InstallDir) then
    Require(Copy(LowerCase(ExtractFileName(PersistentDir)), 1, 5) <> 'unins',
      'Persistent data overlaps the Inno uninstall slot');
  Data := GetJSON(Inventory, True);
  try
    Effects := TJSONObject(Data).Arrays['effects'];
    for I := 0 to Effects.Count - 1 do
    begin
      Effect := Effects.Objects[I];
      Section := Effect.Strings['section'];
      Mode := Effect.Strings['mode'];
      if Mode = 'classic' then Continue;
      if Section = 'installdelete' then
      begin
        Destination := InstallDir + Copy(W(Effect, 'destination'), 6, MaxInt);
        if Effect.Strings['operation'] = 'filesandordirs' then
          CheckDestination(Destination, False)
        else
        begin
          Parent := ExtractFileDir(Destination);
          CheckRealPath(Parent);
          Require(not AtOrBelow(Parent, PersistentDir), 'Installer cleanup overlaps persistent data');
          for Path in Files do
            if UnicodeSameText(ExtractFileDir(Path), Parent) then
              Require(not PathMatchSpecW(PWideChar(ExtractFileName(Path)), PWideChar(ExtractFileName(Destination))),
                'Installer cleanup matches retained historical data');
        end;
        Continue;
      end;
      if Section = 'dirs' then
      begin
        Relative := W(Effect, 'destination');
        Destination := InstallDir + Copy(Relative, 6, MaxInt);
        CheckDestination(Destination, True);
        Continue;
      end;
      if Section <> 'files' then Continue;
      Destinations := Effect.Arrays['files'];
      for J := 0 to Destinations.Count - 1 do
      begin
        Relative := UTF8Decode(Destinations.Strings[J]);
        Destination := InstallDir + Copy(Relative, 6, MaxInt);
        CheckDestination(Destination, False);
      end;
    end;
  finally
    Data.Free;
  end;
end;

procedure CheckRetainedPath(const Path: UnicodeString);
var
  Handle: THandle;
  Info: TByHandleFileInformation;
begin
  CheckRealPath(Path);
  if not FileExists(Path) then Exit;
  Handle := CreateFileW(PWideChar(Path), FILE_READ_ATTRIBUTES,
    FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil, OPEN_EXISTING,
    FILE_FLAG_OPEN_REPARSE_POINT, 0);
  if Handle = INVALID_HANDLE_VALUE then RaiseNTFSError(Path, 'inspect retained file');
  try
    Require(GetFileInformationByHandle(Handle, Info) and (Info.nNumberOfLinks = 1),
      'An aliased historical file cannot be protected during installation');
  finally
    CloseHandle(Handle);
  end;
end;

procedure CheckRetainedData(Plan: TJSONObject; const Inventory: RawByteString);
var
  Files: array[0..6] of UnicodeString;
  Path, DB, Persistent: UnicodeString;
begin
  DB := W(Plan, 'database_path');
  Persistent := W(Plan, 'persistent_dir');
  Files[0] := W(Plan, 'config_path');
  Files[1] := W(Plan, 'key_path');
  Files[2] := W(Plan, 'certificate_path');
  Files[3] := DB;
  Files[4] := DB + '-wal';
  Files[5] := DB + '-shm';
  Files[6] := DB + '-journal';
  for Path in Files do CheckRetainedPath(Path);
  CheckRetainedPath(Persistent);
  CheckRetainedInventory(Inventory, W(Plan, 'install_dir'), Files, Persistent);
end;

procedure CheckTrustDestinations(Plan: TJSONObject);
const
  Retained: array[0..3] of string = ('key_path', 'certificate_path', 'config_path', 'database_path');
var
  Name: string;
  TLS, PackagesCA, Path: UnicodeString;
begin
  TLS := IncludeTrailingPathDelimiter(W(Plan, 'install_dir')) + 'padit-transition-https.cabundle';
  PackagesCA := IncludeTrailingPathDelimiter(W(Plan, 'packages_dir')) + 'padit-transition-packages.pem';
  CheckLocalPath(W(Plan, 'packages_dir'));
  CheckLocalPath(W(Plan, 'working_dir'));
  Require(not AtOrBelow(TLS, W(Plan, 'persistent_dir')) and
    not AtOrBelow(PackagesCA, W(Plan, 'persistent_dir')), 'Target trust overlaps persistent data');
  for Name in Retained do
  begin
    Path := W(Plan, Name);
    Require(not UnicodeSameText(Path, TLS) and not UnicodeSameText(Path, PackagesCA),
      'A target trust destination overlaps retained historical data');
  end;
end;

procedure CheckIdentity(Plan: TJSONObject); forward;

procedure PrepareUpgrade(const Source, Digest: UnicodeString; const PlanText: UTF8String);
const
  SameFields: array[0..9] of string = ('uuid', 'identification_mode', 'install_dir', 'working_dir',
    'config_path', 'database_path', 'persistent_dir', 'key_path', 'certificate_path', 'packages_dir');
var
  Root, Payload: UnicodeString;
  Pins: TDirectoryPins;
  Lock: THandle;
  Locks: TPayloadLocks;
  Plan, Manifest, Existing: TJSONObject;
  Parsed: TJSONData;
  Id: TGUID;
  Field: string;
  Rearm: Boolean;
  Inventory: RawByteString;
  I: Integer;
begin
  Parsed := GetJSON(PlanText, True);
  try
    Require(Parsed is TJSONObject, 'Invalid historical preparation');
    Plan := TJSONObject(Parsed);
    Root := SecureTransitionRoot('', Pins);
    try
      Lock := UpgradeLock(Root);
      try
        Require(not FileExists(Root + 'state.json'), 'A legacy migration is still pending');
        if FileExists(Root + PlanName) then
        begin
          Existing := ReadObject(Root + PlanName);
          try
            Require(Existing.Strings['digest'] = UTF8Encode(Digest),
              'Explicit retry requires the same authenticated upgrade package');
            for Field in SameFields do
              Require(UnicodeSameText(W(Existing, Field), W(Plan, Field)),
                'Historical data location or identity changed since preparation: ' + Field);
            CheckIdentity(Existing);
            Rearm := RetryExhausted(Existing.Booleans['installed'], Existing.Integers['attempts'],
              Existing.Get('registration_attempts', 0));
            Require(Rearm or
              (Existing.Booleans['installed'] and (Existing.Get('registration_attempts', 0) = 0)) or
              (not Existing.Booleans['installed'] and (Existing.Integers['attempts'] = 0)),
              'A PADIT upgrade is already active');
            Require(TryStringToGUID(Existing.Strings['transition_id'], Id) and
              (GUIDToString(Id) = Existing.Strings['transition_id']), 'Invalid upgrade ID');
            Payload := Root + W(Existing, 'transition_id') + '\';
            LockVerifiedPayload(Payload, UTF8Encode(Digest), Locks);
            try
              Inventory := RequireUpgradeInstallerContract(Payload, Locks);
              CheckRetainedData(Existing, Inventory);
              CheckTrustDestinations(Existing);
              if Rearm then
              begin
                RemoveBootTask(Payload + 'patchs\wapttransition.exe');
                if Existing.Booleans['installed'] then Existing.Integers['registration_attempts'] := 0
                else
                begin
                  Require(DigestFile(W(Existing, 'config_path')) = Existing.Strings['config_sha256'],
                    'Historical configuration changed; refusing to rebaseline the retained data');
                  Existing.Integers['attempts'] := 0;
                end;
                SaveObject(Root + PlanName, Existing);
                Log(Root, 'Explicit redeployment: retry budget renewed without replacing retained data');
              end;
              RegisterBootTask(Payload + 'patchs\wapttransition.exe');
            finally
              ReleasePayload(Locks);
            end;
            Exit;
          finally
            Existing.Free;
          end;
        end;
        CheckLocalPath(W(Plan, 'install_dir'));
        CheckLocalPath(W(Plan, 'config_path'));
        CheckLocalPath(W(Plan, 'database_path'));
        Require(FileExists(W(Plan, 'database_path')), 'Historical SQLite database is missing');
        CheckTrustDestinations(Plan);
        Plan.Add('config_sha256', DigestFile(W(Plan, 'config_path')));
        Plan.Add('key_sha256', DigestFile(W(Plan, 'key_path')));
        Plan.Add('certificate_sha256', DigestFile(W(Plan, 'certificate_path')));
        OleCheck(CreateGUID(Id));
        Plan.Add('transition_id', UTF8Encode(UnicodeString(GUIDToString(Id))));
        Plan.Add('digest', UTF8Encode(Digest));
        Plan.Add('attempts', 0);
        Plan.Add('installed', False);
        Payload := Root + W(Plan, 'transition_id') + '\';
        StagePayload(Source, ExcludeTrailingPathDelimiter(Payload), UTF8Encode(Digest));
        LockVerifiedPayload(Payload, UTF8Encode(Digest), Locks);
        try
          Inventory := RequireUpgradeInstallerContract(Payload, Locks);
          CheckRetainedData(Plan, Inventory);
          Manifest := ReadObject(Payload + 'transition.json');
          try
            Require(UnicodeSameText(ExcludeTrailingPathDelimiter(W(Plan, 'source_url')),
              ExcludeTrailingPathDelimiter(W(Manifest, 'source_server_url'))),
              'Transition package does not match the historical server');
          finally
            Manifest.Free;
          end;
          SaveObject(Root + PlanName, Plan);
          RegisterBootTask(Payload + 'patchs\wapttransition.exe');
          Log(Root, 'Signed PADIT upgrade prepared for the next natural boot');
        finally
          ReleasePayload(Locks);
        end;
      finally
        CloseHandle(Lock);
      end;
    finally
      for I := High(Pins) downto Low(Pins) do CloseHandle(Pins[I]);
    end;
  finally
    Parsed.Free;
  end;
end;

procedure PublishReceipt(const Root: UnicodeString; Plan, Manifest: TJSONObject);
var
  Receipt, Source, Target, Host: TJSONObject;
begin
  Receipt := TJSONObject.Create;
  try
    Receipt.Add('transition_id', Plan.Strings['transition_id']);
    Receipt.Add('state', 'COMPLETED');
    Receipt.Add('local_install_verified', True);
    Source := TJSONObject.Create;
    Receipt.Add('source', Source);
    Source.Add('install_dir', Plan.Strings['install_dir']);
    Target := TJSONObject.Create;
    Receipt.Add('target', Target);
    Target.Add('url', Manifest.Strings['target_server_url']);
    Host := TJSONObject.Create;
    Receipt.Add('host', Host);
    Host.Add('uuid', Plan.Strings['uuid']);
    Host.Add('identification_mode', Plan.Strings['identification_mode']);
    SaveObject(Root + 'migration.json', Receipt);
  finally
    Receipt.Free;
  end;
end;

procedure CheckIdentity(Plan: TJSONObject);
begin
  Require((DigestFile(W(Plan, 'key_path')) = Plan.Strings['key_sha256']) and
    (DigestFile(W(Plan, 'certificate_path')) = Plan.Strings['certificate_sha256']),
    'Historical machine identity has changed');
  Require(FileExists(W(Plan, 'database_path')), 'Historical SQLite database is missing');
end;

procedure StopWaptForTargetChange;
var
  Manager, Service: SC_HANDLE;
  Status: TServiceStatus;
  Deadline: QWord;
  Code: DWORD;
begin
  Manager := OpenSCManager(nil, nil, SC_MANAGER_CONNECT);
  if Manager = 0 then RaiseLastOSError;
  try
    Service := OpenServiceW(Manager, 'WAPTService', SERVICE_STOP or SERVICE_QUERY_STATUS);
    if Service = 0 then RaiseLastOSError;
    try
      Deadline := GetTickCount64 + 30000;
      repeat
        if not QueryServiceStatus(Service, Status) then RaiseLastOSError;
        if Status.dwCurrentState = SERVICE_STOPPED then Exit;
        if not (Status.dwCurrentState in [SERVICE_START_PENDING, SERVICE_STOP_PENDING]) and
          not ControlService(Service, SERVICE_CONTROL_STOP, Status) then
        begin
          Code := GetLastError;
          if Code = ERROR_SERVICE_NOT_ACTIVE then Exit;
          if Code <> ERROR_SERVICE_CANNOT_ACCEPT_CTRL then RaiseLastOSError(Code);
        end;
        Sleep(250);
      until GetTickCount64 >= Deadline;
      raise Exception.Create('WAPTService did not stop before applying target configuration');
    finally
      CloseServiceHandle(Service);
    end;
  finally
    CloseServiceHandle(Manager);
  end;
end;

procedure ApplyTarget(const Root, Payload: UnicodeString; Plan, Manifest: TJSONObject);
var
  Config, TLS, PackagesCA, Repo, Server, Temp: UnicodeString;
  Original, Updated: string;
  Input, Output: THandle;
  Source, Destination: THandleStream;
  Id: TGUID;

  procedure SetTarget(const Section, Key, Value: UnicodeString);
  begin
    if not WritePrivateProfileStringW(PWideChar(Section), PWideChar(Key), PWideChar(Value), PWideChar(Temp)) then
      RaiseNTFSError(Config, 'write target configuration');
  end;

begin
  Config := W(Plan, 'config_path');
  TLS := IncludeTrailingPathDelimiter(W(Plan, 'install_dir')) + 'padit-transition-https.cabundle';
  PackagesCA := IncludeTrailingPathDelimiter(W(Plan, 'packages_dir')) + 'padit-transition-packages.pem';
  Require((DigestFile(TLS) = DigestFile(Payload + 'certificates\https.pem')) and
    (DigestFile(PackagesCA) = DigestFile(Payload + 'certificates\packages.pem')),
    'Published HTTPS or package trust differs from the signed payload');
  Original := DigestFile(Config);
  if Original = Plan.Get('target_config_sha256', '') then Exit;
  Require(Original = Plan.Strings['config_sha256'], 'Historical configuration changed since preparation');
  StopWaptForTargetChange;
  Repo := W(Manifest, 'target_repo_url');
  Server := W(Manifest, 'target_server_url');
  OleCheck(CreateGUID(Id));
  Temp := Config + '.padit-' + UnicodeString(GUIDToString(Id));
  Input := CreateFileW(PWideChar(Config), GENERIC_READ, FILE_SHARE_READ, nil, OPEN_EXISTING,
    FILE_FLAG_OPEN_REPARSE_POINT, 0);
  if Input = INVALID_HANDLE_VALUE then RaiseNTFSError(Config, 'read historical configuration');
  try
    try
      Output := OpenStorageFile(Temp, GENERIC_WRITE, 0, CREATE_NEW);
      if Output = INVALID_HANDLE_VALUE then RaiseNTFSError(Temp, 'create target configuration');
      try
        Source := THandleStream.Create(Input);
        try
          Destination := THandleStream.Create(Output);
          try
            Destination.CopyFrom(Source, 0);
          finally
            Destination.Free;
          end;
        finally
          Source.Free;
        end;
      finally
        CloseHandle(Output);
      end;
      SetTarget('global', 'verify_cert', TLS);
      SetTarget('global', 'repo_url', Repo);
      SetTarget('global', 'wapt_server', Server);
      if Plan.Get('named_main_repository', False) then
      begin
        SetTarget('wapt', 'repo_url', Repo);
        SetTarget('wapt', 'verify_cert', TLS);
      end;
      Output := OpenStorageFile(Temp, GENERIC_WRITE, 0, OPEN_EXISTING);
      if Output = INVALID_HANDLE_VALUE then RaiseNTFSError(Temp, 'open prepared configuration');
      try
        if not FlushFileBuffers(Output) then RaiseNTFSError(Temp, 'flush prepared configuration');
      finally
        CloseHandle(Output);
      end;
      Updated := DigestFile(Temp);
      // Persist the expected result first so an interruption can recognize either complete INI.
      Plan.Strings['target_config_sha256'] := Updated;
      SaveObject(Root + PlanName, Plan);
    finally
      CloseHandle(Input);
    end;
    Require(DigestFile(Config) = Original, 'Historical configuration changed during target preparation');
    if not ReplaceFileW(PWideChar(Config), PWideChar(Temp), nil, 0, nil, nil) then
      RaiseNTFSError(Config, 'publish target configuration');
    Require(DigestFile(Config) = Updated, 'Target configuration could not be verified');
  finally
    DeleteFileW(PWideChar(Temp));
  end;
end;

procedure CleanupPayload(const Payload, Engine: UnicodeString);
const
  Files: array[0..7] of UnicodeString = ('waptagent.exe', 'waptagent.sha256', 'transition.json',
    'signer-policy.json', 'setup.py', 'agent-inventory.json', 'certificates\https.pem', 'certificates\packages.pem');
var
  Name: UnicodeString;
begin
  for Name in Files do DeleteFileW(PWideChar(Payload + Name));
  DeleteFileW(PWideChar(Payload + 'certificates\authenticode-installer.der'));
  RemoveDirectoryW(PWideChar(Payload + 'certificates'));
  // Windows can keep the executing image mapped until the next natural boot.
  if not DeleteFileW(PWideChar(Engine)) then MoveFileExW(PWideChar(Engine), nil, MOVEFILE_DELAY_UNTIL_REBOOT);
  MoveFileExW(PWideChar(Payload + 'patchs'), nil, MOVEFILE_DELAY_UNTIL_REBOOT);
  MoveFileExW(PWideChar(ExcludeTrailingPathDelimiter(Payload)), nil, MOVEFILE_DELAY_UNTIL_REBOOT);
end;

procedure RunUpgrade;
var
  Root, Payload, Engine, InstallDir, Runtime, CodePath, Args, ConfirmationLog: UnicodeString;
  Pins: TDirectoryPins;
  Lock, ConfirmationOutput: THandle;
  Locks: TPayloadLocks;
  Plan, Manifest: TJSONObject;
  Id: TGUID;
  LogID: TGUID;
  Inventory: RawByteString;
  Mode: TUpgradeAction;
  Code: DWORD;
  I: Integer;
begin
  Root := SecureTransitionRoot('', Pins);
  try
    Lock := UpgradeLock(Root, True);
    if Lock = INVALID_HANDLE_VALUE then
    begin
      Log(Root, 'Deferred: another PADIT transition operation holds the upgrade lock');
      Exit;
    end;
    try
      if not FileExists(Root + PlanName) then
      begin
        Log(Root, 'Skipped: no prepared PADIT upgrade');
        Exit;
      end;
      Plan := ReadObject(Root + PlanName);
      try
        try
          Require(TryStringToGUID(Plan.Strings['transition_id'], Id) and
            (GUIDToString(Id) = Plan.Strings['transition_id']), 'Invalid upgrade ID');
          Payload := Root + W(Plan, 'transition_id') + '\';
          Engine := Payload + 'patchs\wapttransition.exe';
          Require(UnicodeSameText(UnicodeString(ParamStr(0)), Engine), 'Upgrade must run from its protected payload');
          if RetryExhausted(Plan.Booleans['installed'], Plan.Integers['attempts'],
            Plan.Get('registration_attempts', 0)) then
          begin
            RemoveBootTask(Engine);
            Log(Root, 'Automatic attempts exhausted; protected payload and journal retained');
            Exit;
          end;
          // ONSTART under SYSTEM is the execution boundary.
          Mode := DecideUpgrade(Plan.Booleans['installed'], HistoricalUpgradeActive);
          if Mode = uaDefer then
          begin
            Log(Root, 'Deferred: historical WAPT upgrade or command-line work is pending or active');
            Exit;
          end;

          try
            LockVerifiedPayload(Payload, Plan.Strings['digest'], Locks);
          except
            Log(Root, 'Protected payload failed verification; disabling further launches');
            RemoveBootTask(Engine);
            raise;
          end;
          try
            Inventory := RequireUpgradeInstallerContract(Payload, Locks);
            Manifest := ReadObject(Payload + 'transition.json');
            try
              CheckIdentity(Plan);
              CheckTrustDestinations(Plan);
              CheckRetainedData(Plan, Inventory);
              InstallDir := IncludeTrailingPathDelimiter(W(Plan, 'install_dir'));
              if Mode = uaInstall then
              begin
                Require(DigestFile(W(Plan, 'config_path')) = Plan.Strings['config_sha256'],
                  'Historical configuration changed since preparation');
                OleCheck(CreateGUID(LogID));
                Plan.Integers['attempts'] := Plan.Integers['attempts'] + 1;
                SaveObject(Root + PlanName, Plan);
                Log(Root, Format('Inno installation attempt %d of %d', [Plan.Integers['attempts'], MaxAttempts]));
                Args := '/PADITUPGRADE=1 /VERYSILENT /SUPPRESSMSGBOXES /SP- /NORESTART /RESTARTEXITCODE=3010' +
                  ' /DIR=' + Quote(ExcludeTrailingPathDelimiter(InstallDir)) +
                  ' /LOG=' + Quote(Root + 'inno-' + UnicodeString(GUIDToString(LogID)) + '.log') +
                  ' /TRANSITION_INI=' + Quote(W(Plan, 'config_path')) +
                  ' /TRANSITION_CONFIG_SHA256=' + UTF8Decode(Plan.Strings['config_sha256']) +
                  ' /TRANSITION_PACKAGES_DIR=' + Quote(W(Plan, 'packages_dir')) +
                  ' /verify_cert=' + Quote(Payload + 'certificates\https.pem') +
                  ' /CopyPackagesTrustedCA=' + Quote(Payload + 'certificates\packages.pem') +
                  ' /wapt_server=' + Quote(W(Manifest, 'target_server_url')) +
                  ' /repo_url=' + Quote(W(Manifest, 'target_repo_url'));
                Code := RunLockedInstaller(Payload + 'waptagent.exe', Args, 15 * 60 * 1000);
                Log(Root, Format('Inno exit code %d', [Code]));
                if Code = PrerequisiteRestartRequired then
                begin
                  if Plan.Get('prerequisite_restart_refunded', False) then
                    raise Exception.Create('Inno repeatedly requires a prerequisite restart (exit 8)');
                  Plan.Integers['attempts'] := Plan.Integers['attempts'] - 1;
                  Plan.Booleans['prerequisite_restart_refunded'] := True;
                  SaveObject(Root + PlanName, Plan);
                  Log(Root, 'Deferred: Windows must restart before Inno can install PADIT; attempt restored');
                  Exit;
                end;
                if (Code <> 0) and (Code <> RestartRequired) then
                  raise Exception.CreateFmt('Inno failed (exit %d)', [Code]);
                Plan.Booleans['installed'] := True;
                SaveObject(Root + PlanName, Plan);
                if Code = RestartRequired then
                begin
                  Log(Root, 'Deferred: Inno requires a Windows restart before registration');
                  Exit;
                end;
              end;
              Plan.Integers['registration_attempts'] := Plan.Get('registration_attempts', 0) + 1;
              SaveObject(Root + PlanName, Plan);
              CheckIdentity(Plan);
              // The receipt is effective only for the target URL. Publish it first so
              // a reboot after switching the INI still uses identity-preserving registration.
              PublishReceipt(Root, Plan, Manifest);
              ApplyTarget(Root, Payload, Plan, Manifest);
              Runtime := InstallDir + 'waptpython.exe';
              CodePath := InstallDir + 'wapt-get.py';
              OleCheck(CreateGUID(LogID));
              ConfirmationLog := 'confirm-' + UnicodeString(GUIDToString(LogID)) + '.log';
              ConfirmationOutput := OpenStorageFile(Root + ConfirmationLog, GENERIC_WRITE, FILE_SHARE_READ, CREATE_NEW);
              if ConfirmationOutput = INVALID_HANDLE_VALUE then
                RaiseNTFSError(Root + ConfirmationLog, 'open confirmation log');
              try
                Log(Root, 'Running confirm-padit-upgrade; stdout and stderr: ' + UTF8Encode(ConfirmationLog));
                Code := RunLockedInstaller(Runtime, '-u -B -E ' + Quote(CodePath) + ' --direct -c ' +
                  Quote(W(Plan, 'config_path')) + ' confirm-padit-upgrade ' +
                  UTF8Decode(Manifest.Strings['agent_version']) + ' ' + Quote(W(Plan, 'uuid')) +
                  ' ' + Quote(W(Plan, 'identification_mode')) + ' ' + Quote(W(Plan, 'key_path')) +
                  ' ' + Quote(W(Plan, 'database_path')), 120000, W(Plan, 'working_dir'), ConfirmationOutput);
                Log(Root, Format('confirm-padit-upgrade exit code %d', [Code]));
                Require(Code = 0, Format('PADIT confirmation failed (exit %d); see %s; retrying registration at next boot',
                  [Code, UTF8Encode(ConfirmationLog)]));
              finally
                CloseHandle(ConfirmationOutput);
              end;
            finally
              Manifest.Free;
            end;
          finally
            ReleasePayload(Locks);
          end;
          RemoveBootTask(Engine);
          if not DeleteFileW(PWideChar(Root + PlanName)) then RaiseNTFSError(Root + PlanName, 'remove completed upgrade');
          CleanupPayload(Payload, Engine);
          Log(Root, 'PADIT upgrade and target registration complete');
        except
          on E: Exception do
          begin
            Log(Root, E.Message);
            if RetryExhausted(Plan.Booleans['installed'], Plan.Integers['attempts'],
              Plan.Get('registration_attempts', 0)) then
            begin
              RemoveBootTask(Engine);
              Log(Root, 'Automatic attempts exhausted; protected payload and journal retained');
            end;
            raise;
          end;
        end;
      finally
        Plan.Free;
      end;
    finally
      CloseHandle(Lock);
    end;
  finally
    for I := High(Pins) downto Low(Pins) do CloseHandle(Pins[I]);
  end;
end;

end.
