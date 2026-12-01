program test_transition_hook;

{$mode objfpc}{$H+}

uses Windows, SysUtils, Classes, ActiveX, ComObj, transitionstate, transitionhandoff, transitionrelay, transitionstorage;

type
  TFixtureScheduler = class(TRelayScheduler)
    Root: string;
    Fail, FailRun: Boolean;
    procedure Mark(const Name, Value: string);
    procedure RegisterNew(const Task: TRelayTask); override;
    procedure RunNow(const Name: UnicodeString); override;
    function OwnedStatus(const Task: TRelayTask): TRelayTaskStatus; override;
    procedure DisableOwned(const Task: TRelayTask); override;
    procedure DeleteOwned(const Task: TRelayTask); override;
    function ObserveOwned(const Task: TRelayTask): TRelayObservation; override;
    procedure EnableOwnedBoot(const Task: TRelayTask); override;
  end;

procedure TFixtureScheduler.Mark(const Name, Value: string);
var
  Stream: TStringStream;
begin
  Stream := TStringStream.Create(Value);
  try
    Stream.SaveToFile(Root + '\' + Name);
  finally
    Stream.Free;
  end;
end;

procedure TFixtureScheduler.RegisterNew(const Task: TRelayTask);
begin
  if Fail then raise Exception.Create('fixture scheduling failure');
  if FileExists(Root + '\fixture-schedule') then
    raise Exception.Create('Fixture scheduler refused duplicate registration');
  if Task.AtStartup then Mark('fixture-mode', 'boot') else Mark('fixture-mode', 'immediate');
  if Task.AtStartup then Mark('fixture-schedule', 'boot')
  else Mark('fixture-schedule', 'immediate');
end;

procedure TFixtureScheduler.RunNow(const Name: UnicodeString);
begin
  Mark('fixture-run-request', UTF8Encode(Name));
  if FailRun then raise Exception.Create('fixture lost the run response');
end;

function TFixtureScheduler.OwnedStatus(const Task: TRelayTask): TRelayTaskStatus;
var
  Stream: TStringStream;
begin
  if not FileExists(Root + '\fixture-schedule') then Exit(rtsAbsent);
  Stream := TStringStream.Create('');
  try
    Stream.LoadFromFile(Root + '\fixture-schedule');
    case Stream.DataString of
      'boot': Result := rtsBoot;
      'immediate': Result := rtsImmediate;
      'disabled': Result := rtsDisabled;
    else
      raise Exception.Create('Invalid fixture schedule');
    end;
  finally
    Stream.Free;
  end;
end;

procedure TFixtureScheduler.DisableOwned(const Task: TRelayTask);
begin
  Mark('fixture-schedule', 'disabled');
end;

procedure TFixtureScheduler.DeleteOwned(const Task: TRelayTask);
begin
  if not DeleteFile(Root + '\fixture-schedule') then RaiseLastOSError;
end;

function TFixtureScheduler.ObserveOwned(const Task: TRelayTask): TRelayObservation;
var
  Lines: TStringList;
begin
  Result := Default(TRelayObservation);
  Result.Status := OwnedStatus(Task);
  if Result.Status = rtsAbsent then Exit;
  Result.ExitCode := $00041303;
  Lines := TStringList.Create;
  try
    Lines.LoadFromFile(Root + '\fixture-mode');
    Result.AtStartup := Lines.Text = 'boot' + LineEnding;
    if FileExists(Root + '\fixture-observation') then
    begin
      Lines.LoadFromFile(Root + '\fixture-observation');
      Result.Busy := Lines[0] = 'busy';
      Result.LastRun := StrToInt64(Lines[1]);
      Result.ExitCode := StrToInt(Lines[2]);
    end;
  finally
    Lines.Free;
  end;
end;

procedure TFixtureScheduler.EnableOwnedBoot(const Task: TRelayTask);
begin
  if OwnedStatus(Task) <> rtsDisabled then raise Exception.Create('Fixture boot task must be disabled');
  Mark('fixture-schedule', 'boot');
end;

procedure CheckFixtureRelayIdle;
begin
  if ParamStr(4) = 'busy' then raise Exception.Create('fixture inactivity failed');
  if ParamStr(4) = 'interrupt' then
  begin
    WriteLn('fixture interrupted after claim');
    Flush(Output);
    Halt(77);
  end;
  WriteLn('PASS fixture inactivity');
end;

procedure TestTimeoutAttribution;
var
  O: TRelayObservation;
begin
  O := Default(TRelayObservation);
  O.Status := rtsImmediate;
  O.LastRun := 101;
  O.ExitCode := 4;
  if not IsAttributedRelayTimeout(O, False, True, True, 100) then raise Exception.Create('Correlated timeout refused');
  if IsAttributedRelayTimeout(O, False, True, True, 101) then raise Exception.Create('Stale scheduler result accepted');
  if IsAttributedRelayTimeout(O, False, True, False, 100) then raise Exception.Create('Uncertain result accepted');
  if IsAttributedRelayTimeout(O, False, False, True, 100) then raise Exception.Create('Unstarted attempt accepted');
  O.Busy := True;
  if IsAttributedRelayTimeout(O, False, True, True, 100) then raise Exception.Create('Live instance accepted');
  O.Busy := False;
  O.AtStartup := True;
  O.Status := rtsBoot;
  if IsAttributedRelayTimeout(O, True, True, True, 100) then raise Exception.Create('Armed boot was treated as consumed');
  O.Status := rtsDisabled;
  if not IsAttributedRelayTimeout(O, True, True, True, 100) then raise Exception.Create('Consumed boot timeout refused');
  if IsAttributedRelayTimeout(O, False, True, True, 100) then raise Exception.Create('Boot task used for immediate attempt');
  WriteLn('PASS relay timeout attribution');
end;

{$IFDEF N6B_FIXTURE}
function TokenSidToString(Sid: PSID; out Text: PWideChar): BOOL; stdcall;
  external 'advapi32.dll' name 'ConvertSidToStringSidW';

procedure RequireSystem;
var
  Token: THandle;
  Size: DWORD;
  Information: array[0..1023] of Byte;
  SidText: PWideChar;
begin
  if not OpenProcessToken(GetCurrentProcess, TOKEN_QUERY, @Token) then RaiseLastOSError;
  try
    if not GetTokenInformation(Token, TokenUser, @Information[0], SizeOf(Information), Size) then RaiseLastOSError;
    if not TokenSidToString(PSID(PPointer(@Information[0])^), SidText) then RaiseLastOSError;
    try
      if UnicodeString(SidText) <> 'S-1-5-18' then raise Exception.Create('Relay fixture requires SYSTEM');
    finally
      LocalFree(HLOCAL(SidText));
    end;
  finally
    CloseHandle(Token);
  end;
end;

procedure RunSystemFixture(const ID: string);
var
  Root, PatchDir: UnicodeString;
  Store: TTransitionStore;
  Scheduler: TRelayScheduler;
  Marker: TFixtureScheduler;
  Nonce: string;
begin
  RequireSystem;
  PatchDir := ExtractFileDir(UnicodeString(ParamStr(0)));
  Root := ExtractFileDir(ExtractFileDir(ExtractFileDir(PatchDir)));
  if not UnicodeSameText(PatchDir, Root + '\staging\payload\patchs') then
    raise Exception.Create('Invalid SYSTEM fixture image path');
  Marker := TFixtureScheduler.Create;
  try
    Marker.Root := UTF8Encode(Root);
    Marker.Mark('fixture-system-entry', 'S-1-5-18');
    OleCheck(CoInitialize(nil));
    try
      Scheduler := CreateWindowsRelayFixtureScheduler;
      try
        Nonce := '';
        if FileExists(Root + '\staging\relay-attempt.json') then
          Nonce := BeginManagedRelay(Scheduler, Root, ID);
        try
          Store := TTransitionStore.Create(Root, 30000);
        except
          on E: ETransitionLockTimeout do
          begin
            if Nonce <> '' then RecordManagedRelayTimeout(Root, Nonce);
            Marker.Mark('fixture-system-timeout', '4');
            raise;
          end;
        end;
        try
          Store.ReopenPreparation(ID);
          if Store.VerifyHistoricalRelay(ID, Scheduler) <> reaClaim then
            raise Exception.Create('SYSTEM fixture did not claim the relay');
          Marker.Mark('fixture-system-result', 'PASS SYSTEM relay claimed');
        finally
          Store.Free;
        end;
      finally
        Scheduler.Free;
      end;
    finally
      CoUninitialize;
    end;
  finally
    Marker.Free;
  end;
end;
{$ENDIF}

var
  Store: TTransitionStore;
  Scheduler: TFixtureScheduler;
  Snapshot: UTF8String;
  Mode: string;
  Archive: UnicodeString;
  WaitMS: DWORD;
  Deadline: QWord;
  {$IFDEF N6B_FIXTURE}
  WindowsScheduler: TRelayScheduler;
  {$ENDIF}
begin
  try
    if (ParamCount = 1) and (ParamStr(1) = 'n6b4-policy-only') then
    begin
      TestTimeoutAttribution;
      Halt(0);
    end;
    if (ParamCount < 2) or (ParamStr(2) = '') then raise Exception.Create('Fixture root required');
    Mode := ParamStr(1);
    {$IFDEF N6B_FIXTURE}
    if (Mode = '--historical-relay') and (ParamCount = 2) then
    begin
      RunSystemFixture(ParamStr(2));
      Halt(0);
    end;
    {$ENDIF}
    WaitMS := 0;
    if Mode = 'n6b-wait-lock' then WaitMS := StrToInt(ParamStr(3));
    Store := TTransitionStore.Create(UnicodeString(ParamStr(2)), WaitMS);
    try
      if Mode = 'stage' then
      begin
        StagePayload(UnicodeString(ParamStr(3)), Store.RootDirectory + 'staging\payload', ParamStr(4));
        WriteLn(UTF8Encode(Store.RootDirectory + 'staging\payload'));
      end
      else if Mode = 'n6b-wait-lock' then
        WriteLn('PASS lock acquired')
      else if Mode = 'n6b-hold-lock' then
      begin
        WriteLn('READY');
        Flush(Output);
        ReadLn(Snapshot);
      end
      else if Mode = 'n6b-program' then
      begin
        Scheduler := TFixtureScheduler.Create;
        try
          Scheduler.Root := ParamStr(2);
          Scheduler.Fail := ParamStr(4) = 'register-error';
          Scheduler.FailRun := ParamStr(4) = 'run-uncertain';
          WriteLn(Store.ProgramPreparedRelay(ParamStr(3), Scheduler, ParamStr(4) = 'boot'));
        finally
          Scheduler.Free;
        end;
      end
      else if Pos('n6b4-fixture-', Mode) = 1 then
      begin
        Scheduler := TFixtureScheduler.Create;
        try
          Scheduler.Root := ParamStr(2);
          if Mode = 'n6b4-fixture-program' then
          begin
            Store.ReopenPreparation(ParamStr(3));
            ProgramManagedRelay(Scheduler, Store.RootDirectory, UnicodeString(ParamStr(3)), ParamStr(4) = 'boot', False);
          end
          else if Mode = 'n6b4-fixture-start' then
            WriteLn(BeginManagedRelay(Scheduler, Store.RootDirectory, UnicodeString(ParamStr(3))))
          else if Mode = 'n6b4-fixture-timeout' then
            RecordManagedRelayTimeout(Store.RootDirectory, ParamStr(3))
          else if Mode = 'n6b4-fixture-resume' then Store.ResumePreparedRelay(ParamStr(3), Scheduler)
          {$IFDEF N6B_FIXTURE}
          else if Mode = 'n6b4-fixture-stage-attempt' then
          begin
            Store.ReopenPreparation(ParamStr(3));
            StageInitialRelayAttempt(Store.RootDirectory, UnicodeString(ParamStr(3)), False);
          end
          else if Mode = 'n6b4-fixture-claim' then
            Store.VerifyHistoricalRelay(ParamStr(3), Scheduler, @CheckFixtureRelayIdle)
          else if Mode = 'n6b4-fixture-resolve' then
            Store.ResumePreparedRelay(ParamStr(3), Scheduler, @CheckFixtureRelayIdle)
          else if Mode = 'n6b4-fixture-abandon' then Store.AbandonPreparation(ParamStr(3), Scheduler)
          {$ENDIF}
          else raise Exception.Create('Invalid managed relay fixture command');
        finally
          Scheduler.Free;
        end;
      end
      {$IFDEF N6B_FIXTURE}
      else if (Pos('n6b-real-', Mode) = 1) or (Pos('n6b4-real-', Mode) = 1) then
      begin
        OleCheck(CoInitialize(nil));
        try
          WindowsScheduler := CreateWindowsRelayFixtureScheduler;
          try
            if Mode = 'n6b4-real-timeout' then
            begin
              Store.ReopenPreparation(ParamStr(3));
              ProgramManagedRelay(WindowsScheduler, Store.RootDirectory, UnicodeString(ParamStr(3)), False, False);
              Deadline := GetTickCount64 + 45000;
              while not FileExists(Store.RootDirectory + 'fixture-system-timeout') do
              begin
                if GetTickCount64 >= Deadline then raise Exception.Create('SYSTEM fixture timeout did not occur');
                Sleep(50);
              end;
            end
            else if Mode = 'n6b4-real-resume' then Store.ResumePreparedRelay(ParamStr(3), WindowsScheduler)
            else if Mode = 'n6b-real-program' then
            begin
              WriteLn(Store.ProgramPreparedRelay(ParamStr(3), WindowsScheduler, ParamStr(4) = 'boot'));
              if ParamStr(4) <> 'boot' then
              begin
                Deadline := GetTickCount64 + 10000;
                Repeat
                  if GetTickCount64 >= Deadline then raise Exception.Create('SYSTEM fixture did not enter during held lock');
                  if not FileExists(Store.RootDirectory + 'fixture-system-entry') then Sleep(50);
                Until FileExists(Store.RootDirectory + 'fixture-system-entry');
                if FileExists(Store.RootDirectory + 'fixture-system-result') then
                  raise Exception.Create('SYSTEM fixture bypassed the preparation lock');
              end;
            end
            else if Mode = 'n6b-real-abandon' then
              Store.AbandonPreparation(ParamStr(3), WindowsScheduler)
            else if Mode = 'n6b-real-cleanup' then
              RetireRelay(WindowsScheduler, Store.RootDirectory, UnicodeString(ParamStr(3)), True)
            else raise Exception.Create('Invalid real scheduler fixture command');
          finally
            WindowsScheduler.Free;
          end;
        finally
          CoUninitialize;
        end;
      end
      {$ENDIF}
      else if Mode = 'prepare-only' then
      begin
        ReadLn(Snapshot);
        WriteLn(Store.PrepareAuthenticatedPayload(UnicodeString(ParamStr(3)), Snapshot, ParamStr(4)));
      end
      else if Mode = 'reopen-preparation' then
      begin
        Store.ReopenPreparation(ParamStr(3));
        WriteLn(ParamStr(3));
      end
      else if Mode = 'abandon-preparation' then
      begin
        Scheduler := TFixtureScheduler.Create;
        try
          Scheduler.Root := ParamStr(2);
          Store.AbandonPreparation(ParamStr(3), Scheduler);
          WriteLn(ParamStr(3));
        finally
          Scheduler.Free;
        end;
      end
      else if Mode = 'simulate-archive-move' then
      begin
        // Model termination after the first directory was moved, with a
        // conflicting logs entry forcing the real abandon operation to stop.
        Archive := Store.RootDirectory + 'archive';
        SecureDirectory(Archive);
        Archive := Archive + '\' + UnicodeString(ParamStr(3));
        SecureDirectory(Archive);
        SecureDirectory(Archive + '\logs');
      end
      else if Mode = 'check-prepared' then
      begin
        if Store.ReadState <> tsPrecheck then raise Exception.Create('Expected PRECHECK');
        CheckStagedPayload(Store.RootDirectory + 'staging\payload', ParamStr(3));
        WriteLn('PASS protected preparation reopened');
      end
      else if Mode = 'record' then
      begin
        ReadLn(Snapshot);
        Store.RecordFixturePayload(Snapshot, ParamStr(3));
      end
      else if (Mode = 'program') or (Mode = '--historical-relay') then
      begin
        Scheduler := TFixtureScheduler.Create;
        try
          Scheduler.Root := ParamStr(2);
          if Mode = 'program' then
          begin
            Scheduler.Fail := ParamStr(3) = 'fail';
            WriteLn(Store.ProgramHistoricalRelay(Scheduler, ParamStr(3) = 'boot'));
          end
          else
          begin
            if Store.VerifyHistoricalRelay(ParamStr(3), Scheduler) <> reaClaim then
              raise Exception.Create('Fixture relay was already claimed or requires recovery');
            if Store.ReadState <> tsPrecheck then raise Exception.Create('Fixture crossed PRECHECK');
            WriteLn('READY FOR LOCAL ORCHESTRATOR');
          end;
        finally
          Scheduler.Free;
        end;
      end
      else
        raise Exception.Create('Invalid fixture command');
    finally
      Store.Free;
    end;
  except
    on E: ETransitionLockTimeout do
    begin
      WriteLn(StdErr, E.Message);
      ExitCode := 4;
    end;
    on E: Exception do
    begin
      WriteLn(StdErr, E.Message);
      ExitCode := 1;
    end;
  end;
end.