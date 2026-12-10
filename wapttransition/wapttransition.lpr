program wapttransition;

{$mode objfpc}{$H+}
{$apptype console}

uses
  JwaWinBase, JwaWinNT, SysUtils, Windows, transitionstate, transitionprecheck,
  transitionauthenticode, transitionrelay, transitionbackupwindows;

{$R *.res}

const
  ExitUsage = 2;
  MaxExecutablePath = 32768;

function FileVersion: string;
var
  Executable: UnicodeString;
  Info: array of Byte;
  PathLength, Handle, Size, ValueSize: DWORD;
  Value: Pointer;
  Version: PVSFixedFileInfo;
begin
  SetLength(Executable, MaxExecutablePath);
  PathLength := GetModuleFileNameW(0, PWideChar(Executable), Length(Executable));
  if (PathLength = 0) or (PathLength >= DWORD(Length(Executable))) then
    RaiseLastOSError;
  SetLength(Executable, PathLength);
  Handle := 0;
  Size := GetFileVersionInfoSizeW(PWideChar(Executable), Handle);
  if Size = 0 then
    RaiseLastOSError;
  Info := nil;
  SetLength(Info, Size);
  if not GetFileVersionInfoW(PWideChar(Executable), 0, Size, @Info[0]) then
    RaiseLastOSError;
  Value := nil;
  ValueSize := 0;
  if not VerQueryValueW(@Info[0], PWideChar(UnicodeString('\')), Value, ValueSize) then
    raise Exception.Create('Missing version resource');
  if ValueSize < SizeOf(TVSFixedFileInfo) then
    raise Exception.Create('Invalid version resource');
  Version := PVSFixedFileInfo(Value);
  Result := Format('%d.%d.%d.%d', [
    HiWord(Version^.dwFileVersionMS), LoWord(Version^.dwFileVersionMS),
    HiWord(Version^.dwFileVersionLS), LoWord(Version^.dwFileVersionLS)]);
end;

procedure HandleStagedPayload;
var
  Store: TTransitionStore;
  Root: UnicodeString;
begin
  if ParamStr(1) = '--historical-relay' then
  begin
    BeginHistoricalRelayAttempt(UnicodeString(ParamStr(2)), Root, False);
    try
      Store := TTransitionStore.Create('', 30000);
    except
      on E: ETransitionLockTimeout do
      begin
        WriteLn(StdErr, 'Historical migration deferred: ', E.Message);
        ExitCode := RelayStartupDeferredCode;
        Exit;
      end;
    end;
  end
  else
    Store := TTransitionStore.Create;
  try
    if ParamStr(1) = '--record-authenticated-payload' then
      Store.RecordAuthenticatedPayload(ParamStr(2))
    else if Store.StartupReadyAtBoot(ParamStr(2)) then
    begin
      BeginHistoricalRelayAttempt(UnicodeString(ParamStr(2)), Root);
      if Store.VerifyHistoricalRelay(ParamStr(2), nil, nil, True) = reaClaim then
        Store.RunLocalOrchestrator(15 * 60 * 1000, nil, nil);
    end
    else ExitCode := RelayStartupDeferredCode;
  finally
    Store.Free;
  end;
end;

procedure HandlePreparation;
const
  MaxSnapshot = 65536;
var
  Store: TTransitionStore;
  Snapshot: UTF8String;
  Buffer: array[0..4095] of AnsiChar;
  Block: RawByteString;
  Count: DWORD;
begin
  Snapshot := '';
  repeat
    if not ReadFile(GetStdHandle(STD_INPUT_HANDLE), Buffer[0], SizeOf(Buffer), Count, nil) then
    begin
      if GetLastError <> ERROR_BROKEN_PIPE then RaiseLastOSError;
      Break;
    end;
    if Length(Snapshot) + Count > MaxSnapshot then
      raise Exception.Create('Historical snapshot exceeds preparation limit');
    SetString(Block, PAnsiChar(@Buffer[0]), Count);
    Snapshot := Snapshot + Block;
  until Count = 0;
  Store := TTransitionStore.Create;
  try
    WriteLn(Store.PrepareAuthenticatedPayload(UnicodeString(ParamStr(2)), Snapshot, ParamStr(3)));
  finally
    Store.Free;
  end;
end;

function ReadUpgradeDeadline(Index: Integer): QWord;
begin
  if not TryStrToQWord(ParamStr(Index), Result) or (Result = 0) or
    (Result > GetTickCount64 + HistoricalUpgradeWaitMS) then
    raise EHistoricalUpgrade.Create('Invalid historical upgrade wait deadline');
end;

procedure HandleUpgradePreflight;
begin
  WaitForHistoricalUpgrade(ReadUpgradeDeadline(2), True);
end;

procedure HandlePreparationRecovery;
var
  Store: TTransitionStore;
begin
  Store := TTransitionStore.Create;
  try
    if ParamStr(1) = '--verify-preparation' then Store.ReopenPreparation(ParamStr(2))
    else if ParamStr(1) = '--program-historical-relay' then
    begin
      if ParamCount = 3 then Store.ProgramPreparedRelay(ParamStr(2), nil, False, ReadUpgradeDeadline(3))
      else Store.ProgramPreparedRelay(ParamStr(2));
    end
    else if ParamStr(1) = '--resume-historical-relay' then Store.ResumePreparedRelay(ParamStr(2))
    else Store.AbandonPreparation(ParamStr(2));
    WriteLn(ParamStr(2));
  finally
    Store.Free;
  end;
end;

procedure HandleOrchestrationResume;
var
  Store: TTransitionStore;
begin
  Store := TTransitionStore.Create;
  try
    if ParamStr(1) = '--finalize-local-transition' then Store.FinalizeTransition(ParamStr(2))
    else Store.ResumeClaimedOrchestration(ParamStr(2), 15 * 60 * 1000,
      ParamStr(1) = '--rollback-local-transition');
  finally
    Store.Free;
  end;
end;

procedure PrintHelp;
begin
  WriteLn('PADIT Transition');
  WriteLn('Usage: wapttransition.exe --help | --version');
  WriteLn('  --help     Show this help.');
  WriteLn('  --version  Show the executable version.');
  WriteLn('Exit codes: 0 success, 1 runtime error, 2 invalid arguments.');
end;

function HasPrivilegedToken: Boolean;
var
  AdminSid: array[0..JwaWinNT.SECURITY_MAX_SID_SIZE - 1] of Byte;
  Size: DWORD;
  Member: BOOL;
begin
  Size := SizeOf(AdminSid);
  if not JwaWinBase.CreateWellKnownSid(JwaWinNT.WinBuiltinAdministratorsSid,
    nil, @AdminSid[0], Size) then RaiseLastOSError;
  if not JwaWinBase.CheckTokenMembership(0, @AdminSid[0], Member) then
    RaiseLastOSError;
  Result := Member;
end;

var
  TransitionCommand: procedure;
  LogOperation: Boolean;

begin
  TransitionCommand := nil;
  LogOperation := False;
  try
    if (ParamCount = 1) and (ParamStr(1) = '--help') then
      PrintHelp
    else if (ParamCount = 1) and (ParamStr(1) = '--version') then
      WriteLn('wapttransition ', FileVersion)
    else if (ParamCount = 5) and (ParamStr(1) = '--verify-isolated-installer') then
    begin
      CheckIsolatedInstallerFiles(UnicodeString(ParamStr(2)), UnicodeString(ParamStr(3)),
        ParamStr(4), ParamStr(5));
      WriteLn('PASS isolated Authenticode');
    end
    else if (ParamCount = 3) and (ParamStr(1) = '--prepare-authenticated-payload') then
      TransitionCommand := @HandlePreparation
    else if (ParamCount = 2) and (ParamStr(1) = '--check-historical-upgrade') then
      TransitionCommand := @HandleUpgradePreflight
    else if (ParamCount = 3) and (ParamStr(1) = '--program-historical-relay') then
      TransitionCommand := @HandlePreparationRecovery
    else if (ParamCount = 2) and ((ParamStr(1) = '--verify-preparation') or
      (ParamStr(1) = '--abandon-preparation') or
      (ParamStr(1) = '--program-historical-relay') or
      (ParamStr(1) = '--resume-historical-relay')) then
      TransitionCommand := @HandlePreparationRecovery
    else if (ParamCount = 2) and ((ParamStr(1) = '--resume-local-transition') or
      (ParamStr(1) = '--rollback-local-transition') or
      (ParamStr(1) = '--finalize-local-transition')) then
      TransitionCommand := @HandleOrchestrationResume
    else if (ParamCount = 2) and ((ParamStr(1) = '--historical-relay') or
      (ParamStr(1) = '--record-authenticated-payload')) then
      TransitionCommand := @HandleStagedPayload
    else
    begin
      if ParamCount = 1 then
        WriteLn(StdErr, 'Unknown argument: ', ParamStr(1))
      else
        WriteLn(StdErr, 'Expected exactly one argument.');
      WriteLn(StdErr, 'Usage: wapttransition.exe --help | --version');
      ExitCode := ExitUsage;
    end;
    if Assigned(TransitionCommand) then
    begin
      if not HasPrivilegedToken then
        raise Exception.Create(ParamStr(1) + ': an elevated administrator or SYSTEM token is required');
      LogOperation := True;
      TransitionCommand;
    end;
  except
    on E: EStartupNotSuspended do
    begin
      if LogOperation then LogTransitionException('Historical migration deferred: ' + E.Message);
      WriteLn(StdErr, 'Historical migration deferred: ', E.Message);
      ExitCode := RelayStartupDeferredCode;
    end;
    on E: ETransitionLockTimeout do
    begin
      if LogOperation then LogTransitionException(E.Message);
      WriteLn(StdErr, 'wapttransition: ', E.Message);
      ExitCode := 4;
    end;
    on E: Exception do
    begin
      if LogOperation then LogTransitionException(E.Message);
      WriteLn(StdErr, 'wapttransition: ', E.Message);
      ExitCode := 1;
    end;
  end;
end.
