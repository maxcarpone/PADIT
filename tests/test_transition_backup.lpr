program test_transition_backup;

{$mode objfpc}{$H+}

uses Classes, SysUtils, Windows, WinDirs, ActiveX, ComObj, Variants, fpjson, jsonparser, transitionstate,
  transitionbackup, transitionbackupwindows, transitionstorage, transitionrestore, transitionprecheck, transitionsecurity, transitioninstall, transitionhandoff;

var
  ServiceHandle: SERVICE_STATUS_HANDLE;
  ServiceDone: THandle;

procedure Check(Condition: Boolean; const Reason: string);
begin
  if not Condition then raise Exception.Create(Reason);
end;

procedure SetFixtureStatus(State, Accepted: DWORD);
var
  Status: TServiceStatus;
begin
  FillChar(Status, SizeOf(Status), 0);
  Status.dwServiceType := SERVICE_WIN32_OWN_PROCESS;
  Status.dwCurrentState := State;
  Status.dwControlsAccepted := Accepted;
  SetServiceStatus(ServiceHandle, @Status);
end;

function FixtureControl(Code: DWORD): BOOL; stdcall;
begin
  Result := True;
  if Code = SERVICE_CONTROL_STOP then
  begin
    SetFixtureStatus(SERVICE_STOP_PENDING, 0);
    SetEvent(ServiceDone);
  end;
end;

function ReadText(const Path: UnicodeString): UTF8String; forward;
procedure WriteText(const Path: UnicodeString; const Text: UTF8String); forward;

procedure FixtureServiceMain(Count: DWORD; Args: LPPWSTR); stdcall;
var
  Name, StopMarker: UnicodeString;
  State: TJSONObject;
begin
  Name := UnicodeString(ParamStr(2));
  StopMarker := UnicodeString(ParamStr(3));
  ServiceHandle := RegisterServiceCtrlHandlerW(PWideChar(Name), @FixtureControl);
  if ServiceHandle = 0 then Exit;
  if (StopMarker <> '') and FileExists(StopMarker) then
  begin
    SetFixtureStatus(SERVICE_STOPPED, 0);
    Exit;
  end;
  ServiceDone := CreateEventW(nil, True, False, nil);
  if ServiceDone = 0 then Exit;
  try
    SetFixtureStatus(SERVICE_RUNNING, SERVICE_ACCEPT_STOP);
    WaitForSingleObject(ServiceDone, INFINITE);
    if ParamStr(4) <> '' then
    begin
      State := TJSONObject(GetJSON(ReadText(UnicodeString(ParamStr(4)))));
      try
        Check(State.Strings['state'] = 'BACKUP_IN_PROGRESS', 'State not persisted before stop');
        Check(State.Objects['backup'].Integers['service_initial_state'] = SERVICE_RUNNING,
          'Initial service state not persisted before stop');
        WriteText(UnicodeString(ParamStr(4)) + '.observed', 'verified before stop');
      finally
        State.Free;
      end;
    end;
    if StopMarker <> '' then WriteText(StopMarker, 'reject restart');
    SetFixtureStatus(SERVICE_STOPPED, 0);
  finally
    CloseHandle(ServiceDone);
  end;
end;

procedure RunFixtureService;
var
  Table: array[0..1] of TServiceTableEntryW;
  Name: UnicodeString;
begin
  Name := UnicodeString(ParamStr(2));
  Check(Pos('PADIT_BackupTest_', Name) = 1, 'Invalid fixture service name');
  FillChar(Table, SizeOf(Table), 0);
  Table[0].lpServiceName := PWideChar(Name);
  Table[0].lpServiceProc := @FixtureServiceMain;
  Check(StartServiceCtrlDispatcherW(@Table[0]), 'Cannot dispatch fixture service');
end;

function ReadText(const Path: UnicodeString): UTF8String;
var
  Handle: THandle;
  Stream: THandleStream;
begin
  Result := '';
  Handle := FileOpen(Path, fmOpenRead or fmShareDenyWrite);
  if Handle = INVALID_HANDLE_VALUE then RaiseLastOSError;
  try
    Stream := THandleStream.Create(Handle);
    try
      SetLength(Result, Stream.Size);
      if Result <> '' then Stream.ReadBuffer(Result[1], Length(Result));
    finally
      Stream.Free;
    end;
  finally
    FileClose(Handle);
  end;
end;

procedure WriteText(const Path: UnicodeString; const Text: UTF8String);
var
  Handle: THandle;
begin
  Handle := FileCreate(Path);
  if Handle = INVALID_HANDLE_VALUE then RaiseLastOSError;
  try
    if Text <> '' then
      Check(FileWrite(Handle, Text[1], Length(Text)) = Length(Text), 'Cannot write fixture data');
  finally
    FileClose(Handle);
  end;
end;

procedure SeedPrepared(Store: TTransitionStore; const Root: UnicodeString);
var
  State: TJSONObject;
  Path: UnicodeString;
begin
  Check(Store.Initialize, 'Cannot initialize fixture state');
  Path := Store.RootDirectory + 'state.json';
  State := TJSONObject(GetJSON(ReadText(Path)));
  try
    State.Strings['state'] := 'PREPARED';
    State.Strings['previous_state'] := 'PRECHECK';
    State.Objects['host'].Strings['uuid'] := 'fixture-id';
    State.Objects['target'].Strings['url'] := 'https://fixture.example';
    State.Objects['target'].Strings['agent_version'] := '1.8.3.7766';
    with State.Objects['source'] do
    begin
      Strings['install_dir'] := UTF8Encode(Root + '\agent');
      if FileExists(Root + '\settings\custom.ini') then
        Strings['config_path'] := UTF8Encode(Root + '\settings\custom.ini')
      else Strings['config_path'] := UTF8Encode(Root + '\agent\wapt-get.ini');
      Strings['db_path'] := UTF8Encode(Root + '\custom-' + UnicodeString(#$6F22) + '\waptdb.sqlite');
      Strings['key_path'] := UTF8Encode(Root + '\agent\private\machine.pem');
      Strings['certificate_path'] := UTF8Encode(Root + '\agent\private\machine.crt');
    end;
    WriteText(Path, State.FormatJSON);
  finally
    State.Free;
  end;
end;

procedure TestSuccess(const Root, Service: UnicodeString);
var
  Store: TTransitionStore;
  Manifest: TJSONObject;
  Entries: TJSONArray;
  Entry: TJSONObject;
  Destination, Path, ManifestPath: UnicodeString;
  ValidManifest: UTF8String;
  I: Integer;
  DataFound, CacheFound, KeptNonCache, ServiceFound, TaskFound: Boolean;
begin
  Store := TTransitionStore.Create(Root + '\transition');
  try
    SeedPrepared(Store, Root);
    try
      Store.Advance(tsBackupVerified);
      raise Exception.Create('Direct BACKUP_VERIFIED was accepted');
    except
      on E: ETransitionState do Check(Pos('protected backup workflow', E.Message) > 0, E.Message);
    end;
    Check(BackupServiceState(Service) = SERVICE_RUNNING, 'Service fixture was not running');
    Check(Store.RunBackup(Service), 'Backup journal failed');
    Check(BackupServiceState(Service) = SERVICE_STOPPED, 'Backup did not stop the service fixture');
    Check(Store.ReadState = tsBackupVerified, 'Backup did not reach verified state');
    ManifestPath := Store.RootDirectory + 'backup\manifest.json';
    ValidManifest := ReadText(ManifestPath);
    Manifest := TJSONObject(GetJSON(ValidManifest));
    try
      Check(Manifest.Integers['service_initial_state'] = SERVICE_RUNNING, 'Initial service state missing');
      Entries := Manifest.Arrays['entries'];
      DataFound := False;
      CacheFound := False;
      KeptNonCache := False;
      ServiceFound := False;
      TaskFound := False;
      Destination := '';
      for I := 0 to Entries.Count - 1 do
      begin
        Entry := Entries.Objects[I];
        Path := UTF8Decode(Entry.Strings['source']);
        if Pos('\custom-' + UnicodeString(#$6F22), Path) > 0 then DataFound := True;
        if Pos('\settings\cache\', Path) > 0 then CacheFound := True;
        if Pos('\agent\cache\keep.txt', Path) > 0 then KeptNonCache := True;
        if Entry.Get('artifact', '') = 'registry-hive' then ServiceFound := True;
        if Entry.Get('artifact', '') = 'task' then TaskFound := Entry.Get('sddl', '') <> '';
        if UnicodeSameText(ExtractFileName(Path), 'runtime.bin') then
        begin
          Check(Entry.Strings['sddl'] <> '', 'Source ACL missing');
          Check(Entry.QWords['written'] > 0, 'Source time missing');
          Check((Entry.Integers['attributes'] and FILE_ATTRIBUTE_HIDDEN) <> 0, 'Source attributes missing');
          Destination := Store.RootDirectory + 'backup\' + UTF8Decode(Entry.Strings['backup']);
        end;
      end;
      Check(DataFound and not CacheFound and KeptNonCache and ServiceFound and TaskFound and (Destination <> ''),
        'Protected backup inventory is incomplete');
      Check(ReadText(Destination) = 'runtime fixture', 'Backup contents are incorrect');
      CheckStorageFile(Destination);
      // Alter an existing protected fixture file without replacing its ACL.
      WriteText(Destination, 'RUNTIME FIXTURE');
      try
        Store.Advance(tsInstalling);
        raise Exception.Create('Installed from an altered backup');
      except
        on E: ETransitionBackup do Check(Pos('SHA256', E.Message) > 0, E.Message);
      end;
      Check(Store.ReadState = tsBackupVerified, 'Altered backup changed state');
      WriteText(Destination, 'runtime fixture');
      Manifest.Strings['transition_id'] := 'wrong-transition';
      WriteText(ManifestPath, Manifest.FormatJSON);
      try
        Store.Advance(tsInstalling);
        raise Exception.Create('Incoherent manifest permitted installing');
      except
        on E: ETransitionBackup do Check(Pos('does not match', E.Message) > 0, E.Message);
      end;
      WriteText(ManifestPath, ValidManifest);
      Check(Store.Advance(tsInstalling), 'Verified backup did not allow installation state');
    finally
      Manifest.Free;
    end;
  finally
    Store.Free;
  end;
end;

procedure ExpectBackupFailure(const Root, Service, Kind, Expected: UnicodeString;
  StateAfter: TTransitionState);
var
  Store: TTransitionStore;
  Handle: THandle;
  Path: UnicodeString;
begin
  Store := TTransitionStore.Create(Root + '\transition');
  Handle := INVALID_HANDLE_VALUE;
  try
    SeedPrepared(Store, Root);
    if Kind = 'preexisting' then
    begin
      Handle := OpenStorageFile(Store.RootDirectory + 'backup\keep', GENERIC_WRITE, 0, CREATE_NEW);
      Check(Handle <> INVALID_HANDLE_VALUE, 'Cannot seed existing backup fixture');
      CloseHandle(Handle);
      Handle := INVALID_HANDLE_VALUE;
    end
    else if (Kind = 'busy') or (Kind = 'inaccessible') or (Kind = 'restore-fails') then
    begin
      if Kind = 'busy' then Path := Root + '\custom-' + UnicodeString(#$6F22) + '\waptdb.sqlite'
      else Path := Root + '\agent\zzz-inaccessible.bin';
      Handle := CreateFileW(PWideChar(Path), GENERIC_WRITE, FILE_SHARE_READ or FILE_SHARE_WRITE,
        nil, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
      Check(Handle <> INVALID_HANDLE_VALUE, 'Cannot open fixture writer');
    end;
    try
      Store.RunBackup(Service);
      raise Exception.Create('Unsafe backup passed');
    except
      on E: ETransitionBackup do Check(Pos(Expected, UnicodeString(E.Message)) > 0, E.Message);
    end;
    Check(Store.ReadState = StateAfter, 'Unexpected state after backup failure');
    Check(not FileExists(Store.RootDirectory + 'backup\manifest.json'), 'Incomplete backup was finalized');
    if Kind = 'preexisting' then
      Check(FileExists(Store.RootDirectory + 'backup\keep'), 'Existing backup was overwritten');
    if (Kind = 'inaccessible') or (Kind = 'restore-fails') then
    begin
      Check(DirectoryExists(Store.RootDirectory + 'backup\agent\1'), 'Partial backup not identifiable');
      Check(FileExists(Store.RootDirectory + 'state.json.observed'), 'Stop did not observe durable service state');
      if StateAfter = tsAborted then
        Check(BackupServiceState(Service) = SERVICE_RUNNING, 'Initial running state was not restored')
      else
        Check(BackupServiceState(Service) = SERVICE_STOPPED, 'Fixture unexpectedly restarted');
      Path := UTF8Decode(ReadText(Store.RootDirectory + 'state.json'));
      Check(Pos('last_error', Path) > 0, 'Backup diagnostic missing');
      Check((Pos('service restoration failed', Path) > 0) = (StateAfter = tsRecoveryRequired),
        'Restoration diagnostic does not match state');
    end;
  finally
    if Handle <> INVALID_HANDLE_VALUE then CloseHandle(Handle);
    Store.Free;
  end;
end;

procedure TestRestore(const Root, Service: UnicodeString; FailVerification: Boolean = False);
var
  Store: TTransitionStore;
  State, Manifest: TJSONObject;
  Scope, Added: TBackupPaths;
  BackupRoot, RuntimePath, ExtraPath, ForeignPath, CachePath, SQLitePath, AddedCA: UnicodeString;
  TransitionID, Digest: string;
  ManifestText, OriginalSQLite: UTF8String;
  Handle: THandle;
  Manager, Fixture: SC_HANDLE;
  Tasks, Folder: OleVariant;
  Values: TJSONArray;
  Item: TJSONObject;
  Registry: HKEY;
  RegistryKey, RegistryText: UnicodeString;
begin
  Store := TTransitionStore.Create(Root + '\transition');
  try
    Check(SetFileAttributesW(PWideChar(Root + '\agent\runtime.bin'),
      FILE_ATTRIBUTE_HIDDEN or FILE_ATTRIBUTE_READONLY), 'Cannot mark historical runtime read-only');
    SeedPrepared(Store, Root);
    Check(Store.RunBackup(Service), 'Fixture backup failed');
    Check(Store.Advance(tsInstalling), 'Cannot stage fixture rollback');
    State := TJSONObject(GetJSON(ReadText(Store.RootDirectory + 'state.json')));
    try
      TransitionID := State.Strings['transition_id'];
      Digest := State.Objects['backup'].Strings['sha256'];
    finally
      State.Free;
    end;
    BackupRoot := Store.RootDirectory + 'backup\';
    ManifestText := ReadText(BackupRoot + 'manifest.json');
    if FailVerification then
    begin
      Handle := OpenStorageFile(BackupRoot + 'unexpected.tmp', GENERIC_WRITE, 0, CREATE_NEW);
      Check(Handle <> INVALID_HANDLE_VALUE, 'Cannot add simulated corrupt backup member');
      CloseHandle(Handle);
      try
        Store.RunRollback(nil, nil, Service);
        raise Exception.Create('Corrupt backup was accepted');
      except
        on E: ETransitionBackup do Check(Pos('Unlisted object', E.Message) > 0, E.Message);
      end;
      Check(Store.ReadState = tsRecoveryRequired, 'Corrupt backup did not require recovery');
      Check(BackupServiceState(Service) = SERVICE_STOPPED, 'Verification error changed the fixture service');
      Exit;
    end;
    try
      LoadVerifiedBackup(BackupRoot, TransitionID, StringOfChar('0', 64)).Free;
      raise Exception.Create('Backup with wrong committed digest accepted');
    except
      on E: ETransitionBackup do Check(Pos('no longer matches state', E.Message) > 0, E.Message);
    end;
    Manifest := LoadVerifiedBackup(BackupRoot, TransitionID, Digest);
    try
      RuntimePath := Root + '\agent\runtime.bin';
      ExtraPath := Root + '\agent\fixture-added.exe';
      ForeignPath := Root + '\agent\foreign.txt';
      CachePath := Root + '\agent\cache\download.wapt';
      SQLitePath := Root + '\custom-' + UnicodeString(#$6F22) + '\waptdb.sqlite';
      OriginalSQLite := ReadText(SQLitePath);
      AddedCA := IncludeTrailingPathDelimiter(ExtractFileDir(SQLitePath)) + 'padit-transition-packages.pem';
      WriteText(AddedCA, 'new fixture CA');
      Check(SetFileAttributesW(PWideChar(RuntimePath), FILE_ATTRIBUTE_NORMAL),
        'Cannot change fixture runtime attributes');
      WriteText(RuntimePath, 'changed');
      Check(SetFileAttributesW(PWideChar(RuntimePath), FILE_ATTRIBUTE_READONLY),
        'Cannot mark modified destination read-only');
      WriteText(ExtraPath, 'installation addition');
      WriteText(ForeignPath, 'foreign data');
      WriteText(SQLitePath, 'changed database');
      Scope := nil;
      Added := nil;
      AddBackupSource(Scope, Root + '\agent');
      AddBackupSource(Scope, ExtractFileDir(SQLitePath));
      AddBackupSource(Added, ForeignPath);
      try
        CheckRestorePaths(Manifest, Scope, Store.RootDirectory, Root + '\agent', Root + '\agent', Added);
        raise Exception.Create('Overlapping cache accepted');
      except
        on E: ETransitionBackup do Check(Pos('outside the approved scope', E.Message) > 0, E.Message);
      end;
      Added[0] := ExtraPath;
      AddBackupSource(Added, AddedCA);
      CheckRestorePaths(Manifest, Scope, Store.RootDirectory, Root + '\agent', Root + '\agent\cache', Added);
      Handle := CreateFileW(PWideChar(SQLitePath), GENERIC_WRITE, FILE_SHARE_READ or FILE_SHARE_WRITE,
        nil, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
      Check(Handle <> INVALID_HANDLE_VALUE, 'Cannot lock SQLite fixture');
      try
        try
          RestoreVerifiedFiles(BackupRoot, Root + '\agent', Root + '\agent\cache',
            TransitionID, Digest, Scope, Added);
          raise Exception.Create('Locked destination accepted');
        except
          on E: ETransitionBackup do Check(Pos('destination', E.Message) > 0, E.Message);
        end;
      finally
        CloseHandle(Handle);
      end;
      CheckRestorePaths(Manifest, Scope, Store.RootDirectory, Root + '\agent', Root + '\agent\cache', Added);
      RestoreVerifiedFiles(BackupRoot, Root + '\agent', Root + '\agent\cache',
            TransitionID, Digest, Scope, Added);
      RestoreVerifiedFiles(BackupRoot, Root + '\agent', Root + '\agent\cache',
            TransitionID, Digest, Scope, Added);
      Manager := OpenSCManagerW(nil, nil, SC_MANAGER_CONNECT);
      Check(Manager <> 0, 'Cannot open fixture SCM');
      try
        Fixture := OpenServiceW(Manager, PWideChar(Service), SERVICE_CHANGE_CONFIG);
        Check(Fixture <> 0, 'Cannot open fixture service');
        try
          Check(ChangeServiceConfigW(Fixture, High(DWORD), SERVICE_DISABLED, High(DWORD),
            nil, nil, nil, nil, nil, nil, nil), 'Cannot modify fixture service');
        finally
          CloseServiceHandle(Fixture);
        end;
      finally
        CloseServiceHandle(Manager);
      end;
      Check(Succeeded(CoInitialize(nil)), 'Cannot connect to fixture task folder');
      try
        Tasks := CreateOleObject('Schedule.Service');
        Tasks.Connect;
        Folder := Tasks.GetFolder(WideString('\' + Service));
        Folder.DeleteTask('fixture', 0);
      finally
        VarClear(Folder);
        VarClear(Tasks);
        CoUninitialize;
      end;
      RegistryKey := 'SOFTWARE\' + Service;
      Check(RegOpenKeyExW(HKEY_LOCAL_MACHINE, PWideChar(RegistryKey), 0,
        KEY_SET_VALUE or KEY_WOW64_64KEY, Registry) = ERROR_SUCCESS, 'Cannot open synthetic registry key');
      try
        RegistryText := 'changed';
        Check(RegSetValueExW(Registry, 'Sample', 0, REG_SZ, PByte(PWideChar(RegistryText)),
          (Length(RegistryText)+1)*2) = ERROR_SUCCESS, 'Cannot modify synthetic registry key');
      finally
        RegCloseKey(Registry);
      end;
      Check(Store.Advance(tsRollingBack), 'Cannot simulate interrupted rollback');
      FreeAndNil(Store);
      Store := TTransitionStore.Create(Root + '\transition');
      Check(Store.RunRollback(Scope, Added, Service), 'Fixture rollback journal failed');
      Check(Store.ReadState = tsRolledBack, 'Rollback did not commit ROLLED_BACK');
      Check(RegistryValue(RegistryKey, 'Sample', KEY_WOW64_64KEY, RegistryText) and
        (RegistryText = 'original'), 'Historical synthetic registry value not restored');
      Check(BackupServiceState(Service) = SERVICE_RUNNING, 'Fixture initial service state not restored');
      Values := TJSONArray.Create;
      try
        Item := TJSONObject.Create;
        Values.Add(Item);
        Item.Add('index', 1);
        Item.Add('value', UTF8Encode(Root + '\agent'));
        Check(MergeWaptPath(Root + '\agent;C:\foreign;D:\new', Root + '\agent', Values) =
          'C:\foreign;' + Root + '\agent;D:\new', 'PATH merge changed non-WAPT entries');
      finally
        Values.Free;
      end;
      Check(ReadText(RuntimePath) = 'runtime fixture', 'Historical file not restored');
      Check((GetFileAttributesW(PWideChar(RuntimePath)) and (FILE_ATTRIBUTE_HIDDEN or FILE_ATTRIBUTE_READONLY)) =
        (FILE_ATTRIBUTE_HIDDEN or FILE_ATTRIBUTE_READONLY), 'Historical file attributes not restored');
      Check(ReadText(SQLitePath) = OriginalSQLite, 'Custom Unicode SQLite file changed');
      Check(not FileExists(ExtraPath), 'Installation addition not removed');
      Check(not FileExists(AddedCA), 'Transition-only CA in custom directory not removed');
      Check(ReadText(ForeignPath) = 'foreign data', 'Foreign file changed');
      Check(ReadText(CachePath) = 'isolated fixture', 'Package cache changed');
      Check((ReadText(BackupRoot + 'manifest.json') = ManifestText) and
        (VerifyBackup(BackupRoot, TransitionID) = Digest), 'Original backup changed');
    finally
      Manifest.Free;
    end;
  finally
    Store.Free;
  end;
end;

procedure TestOrchestratorRouteContract;
var
  Plan, Checked: TJSONObject;
  Scope: TJSONArray;
  EnvelopeHash, BodyHash, StateHash, Raw: string;
  Arguments: UnicodeString;

  procedure Reject(const Envelope, Body: string);
  begin
    try
      Checked := VerifyLocalRestorePlan(Raw, StateHash, 'fixture', EnvelopeHash,
        Envelope, EnvelopeHash, EnvelopeHash, 'C:\Agent', Body);
      Checked.Free;
      Check(False, 'Expected inventory binding refusal');
    except
      on E: ETransitionBackup do
        if Pos('does not match', E.Message) = 0 then raise;
    end;
  end;

begin
  EnvelopeHash := BytesSHA256('authenticated envelope');
  BodyHash := BytesSHA256('{"effects":[]}');
  Plan := TJSONObject.Create;
  try
    Plan.Add('schema_version', 1);
    Plan.Add('transition_id', 'fixture');
    Plan.Add('manifest_sha256', EnvelopeHash);
    Plan.Add('inventory_sha256', EnvelopeHash);
    Plan.Add('inventory_body_sha256', BodyHash);
    Plan.Add('installer_sha256', EnvelopeHash);
    Plan.Add('backup_sha256', EnvelopeHash);
    Plan.Add('install_dir', 'C:\Agent');
    Scope := TJSONArray.Create;
    Plan.Add('scope', Scope);
    Scope.Add('C:\Agent');
    Plan.Add('installed_candidates', TJSONArray.Create);
    Plan.Add('new_directories', TJSONArray.Create);
    Plan.Add('historical_uninstall', TJSONArray.Create);
    Plan.Add('candidate_sha256', TJSONObject.Create);
    Plan.Add('replacement_sha256', TJSONObject.Create);
    Raw := Plan.AsJSON;
    StateHash := BytesSHA256(Raw);
    Checked := VerifyLocalRestorePlan(Raw, StateHash, 'fixture', EnvelopeHash,
      EnvelopeHash, EnvelopeHash, EnvelopeHash, 'C:\Agent', BodyHash);
    Checked.Free;
    Reject(BodyHash, BodyHash);
    Reject(EnvelopeHash, EnvelopeHash);
    Reject(EnvelopeHash, '');
  finally
    Plan.Free;
  end;
  Arguments := TransitionSetupArguments('C:\Agent', 'C:\custom.ini', 'C:\Trust',
    'C:\server.pem', 'C:\packages.pem', 'https://target.example', 'https://repo.example',
    'C:\Stage With Space\route.ini', BodyHash);
  Check(Pos('/TRANSITION_CONTENT_MAP="C:\Stage With Space\route.ini"', Arguments) > 0,
    'Missing quoted Inno routing path');
  Check(Pos('/TRANSITION_CONTENT_SHA256=' + UnicodeString(BodyHash), Arguments) > 0,
    'Missing Inno routing digest');
  try
    TransitionSetupArguments('C:\Agent', 'C:\custom.ini', 'C:\Trust', 'C:\server.pem',
      'C:\packages.pem', 'https://target.example', 'https://repo.example', 'C:\route.ini', 'invalid');
    Check(False, 'Expected invalid map digest refusal');
  except
    on E: ETransitionInstall do
      if Pos('map digest', E.Message) = 0 then raise;
  end;
end;

{$IFDEF N6C3B_FIXTURE}
procedure TestOrchestratorDurability(const Root: UnicodeString; SimulateClearedMarker: Boolean; Success: Boolean = True);
var
  Store, Concurrent: TTransitionStore;
  Data: TJSONObject;
  StatePath, Marker: UnicodeString;
  Digest: string;
begin
  Check(ForceDirectories(Root), 'Cannot create isolated fixture root');
  Digest := BytesSHA256('fixture plan binding');
  Store := TTransitionStore.Create(Root + '\transition');
  try
    Check(Store.Initialize, 'Cannot initialize installer outcome fixture');
    try
      Concurrent := TTransitionStore.Create(Root + '\transition');
      Concurrent.Free;
      Check(False, 'Second store acquired the transition lock');
    except
      on E: ETransitionState do
        if Pos('transition lock', E.Message) = 0 then raise;
    end;
    StatePath := Store.RootDirectory + 'state.json';
    Marker := Store.RootDirectory + 'staging\installer.pending';
    Data := TJSONObject(GetJSON(ReadText(StatePath), True));
    try
      Data.Strings['state'] := 'INSTALLING';
      Data.Strings['previous_state'] := 'BACKUP_VERIFIED';
      Data.Objects['backup'].Booleans['verified'] := True;
      Data.Objects['backup'].Strings['manifest'] := 'backup/manifest.json';
      Data.Objects['backup'].Strings['sha256'] := Digest;
      Data.Add('payload_sha256', Digest);
      Data.Add('restore_plan_sha256', Digest);
      WriteText(StatePath, Data.AsJSON);
    finally
      Data.Free;
    end;
    Check(not Store.FixtureCommitSettledInstaller, 'Missing marker was treated as successful installation');
    Check(ClassifyLocalResume(Store.ReadState, False, True) = lraRecovery, 'Unknown outcome allowed rollback');
    WriteText(Marker, '');
    Check(not Store.FixtureCommitSettledInstaller, 'Presence of pending marker proved installer outcome');
    Store.FixtureRecordInstallerOutcome(Success);
    Check(FileExists(Marker), 'Marker removed before restart could see durable success');
  finally
    Store.Free;
  end;

  if SimulateClearedMarker then Check(DeleteFileW(PWideChar(Marker)), 'Cannot simulate post-marker interruption');
  Store := TTransitionStore.Create(Root + '\transition');
  try
    Check(Store.FixtureCommitSettledInstaller, 'Durable outcome not recovered after reopening');
    Check(not FileExists(Marker), 'Settled installer marker was not cleared');
    if Success then
      Check(Store.ReadState = tsVerifying, 'Settled installer did not enter VERIFYING')
    else
      Check(Store.ReadState = tsRollingBack, 'Certain installer failure did not enter ROLLING_BACK');
    Check(not Store.FixtureCommitSettledInstaller, 'Settled installation committed twice');
  finally
    Store.Free;
  end;
end;
{$ENDIF}

procedure TestSetupArguments;
const
  UncertainCodes: array[0..3] of DWORD = (8, 9, 1641, TransitionRestartCode);
var
  Arg: UnicodeString;
  Code: DWORD;
begin
  Arg := TransitionSetupArguments('C:\Program Files\Agent', 'D:\Settings\custom.ini', 'D:\Trust',
    'D:\Stage\server.pem', 'D:\Stage\packages.pem', 'https://target.example', 'https://repo.example/wapt');
  Check(Pos('/TRANSITION=1', Arg) > 0, 'Missing transition switch');
  Check(Pos('/NORESTART /NOCLOSEAPPLICATIONS /RESTARTEXITCODE=3010', Arg) > 0,
    'Missing no-restart/no-close switches');
  Check(Pos('/DIR="C:\Program Files\Agent" /TRANSITION_INI="D:\Settings\custom.ini"', Arg) > 0,
    'Historical paths not preserved as distinct quoted arguments');
  Check(Pos('/verify_cert="D:\Stage\server.pem"', Arg) > 0, 'TLS trust argument missing');
  try
    TransitionSetupArguments('C:\Agent', 'C:\custom.ini', 'C:\Trust', '0', 'C:\packages.pem',
      'https://target.example', 'https://repo.example');
    raise Exception.Create('TLS validation could be disabled');
  except
    on E: ETransitionInstall do Check(Pos('local path', E.Message) > 0, E.Message);
  end;
  try
    TransitionSetupArguments('C:\Agent', 'C:\custom.ini', 'C:\Trust', 'C:\server.pem', 'C:\packages.pem',
      'https://target.example', 'http://repo.example');
    raise Exception.Create('HTTP repository accepted');
  except
    on E: ETransitionInstall do Check(Pos('HTTPS URL', E.Message) > 0, E.Message);
  end;
  CheckSetupExit(0);
  for Code := 1 to 7 do
    try
      CheckSetupExit(Code);
      raise Exception.Create('Unsuccessful setup exit accepted');
    except
      on E: EInstallUncertain do raise;
      on E: ETransitionInstall do Check(Pos(IntToStr(Code), E.Message) > 0, E.Message);
    end;
  for Code in UncertainCodes do
    try
      CheckSetupExit(Code);
      raise Exception.Create('Uncertain setup exit accepted');
    except
      on E: EInstallUncertain do Check(Pos(IntToStr(Code), E.Message) > 0, E.Message);
    end;
end;

procedure FixtureInstaller;
var
  Home, IdentityPath, Image, Command: UnicodeString;
  Handle: THandle;
  Startup: TStartupInfoW;
  Child: TProcessInformation;
begin
  Home := UnicodeString(ParamStr(3));
  Check(FileExists(Home + '\private\machine.pem'), 'Fixture identity missing');
  if ParamStr(2) = 'timeout' then
  begin
    Image := UnicodeString(ParamStr(0));
    Command := '"' + Image + '" fixture-delay';
    UniqueString(Command);
    FillChar(Startup, SizeOf(Startup), 0);
    Startup.cb := SizeOf(Startup);
    Check(CreateProcessW(PWideChar(Image), PWideChar(Command), nil, nil, False, CREATE_NO_WINDOW,
      nil, nil, Startup, Child), 'Cannot start fictitious installer descendant');
    CloseHandle(Child.hThread);
    CloseHandle(Child.hProcess);
    Exit;
  end;
  IdentityPath := Home + '\private\machine.pem';
  Handle := CreateFileW(PWideChar(IdentityPath), GENERIC_WRITE,
    FILE_SHARE_READ or FILE_SHARE_WRITE, nil, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
  if Handle <> INVALID_HANDLE_VALUE then
  begin
    CloseHandle(Handle);
    ExitCode := 31;
    Exit;
  end;
  if ParamStr(2) = 'exit' then
  begin
    WriteText(Home + '\padit-fixture.txt', 'partial installer output');
    ExitCode := 7;
  end
  else if ParamStr(2) = 'nominal' then
    WriteText(Home + '\padit-fixture.txt', 'PADIT fixture verified');
end;

procedure AlterL2Backup(const BackupRoot: UnicodeString);
var
  Handle: THandle;
begin
  Handle := OpenStorageFile(BackupRoot + '\unexpected.tmp', GENERIC_WRITE, 0, CREATE_NEW);
  Check(Handle <> INVALID_HANDLE_VALUE, 'Cannot alter L2 fixture backup');
  CloseHandle(Handle);
end;

function FixtureFileSDDL(const Path: UnicodeString): UTF8String;
var
  Handle: THandle;
begin
  Handle := CreateFileW(PWideChar(Path), GENERIC_READ, FILE_SHARE_READ, nil, OPEN_EXISTING, 0, 0);
  if Handle = INVALID_HANDLE_VALUE then RaiseLastOSError;
  try
    Result := SDDL(Handle);
  finally
    CloseHandle(Handle);
  end;
end;

procedure CheckL2LaunchACL(const BackupRoot, CertPath: UnicodeString; const Before: UTF8String);
var
  Manifest, Entry: TJSONObject;
  Entries: TJSONArray;
  I: Integer;
  Actual: UTF8String;
begin
  Actual := FixtureFileSDDL(CertPath);
  Manifest := TJSONObject(GetJSON(ReadText(BackupRoot + '\manifest.json')));
  try
    Entries := Manifest.Arrays['entries'];
    for I := 0 to Entries.Count - 1 do
    begin
      Entry := Entries.Objects[I];
      if not UnicodeSameText(UTF8Decode(Entry.Strings['source']), CertPath) then Continue;
      Check(Entry.Strings['sddl'] = Before, 'L2 certificate backup SDDL differs from original');
      Check(Actual = Before, 'L2 certificate rollback changed NTFS inheritance: ' +
        'original=' + Before + ' actual=' + Actual);
      WriteLn('PASS inherited machine.crt SDDL preserved exactly');
      Exit;
    end;
    raise Exception.Create('L2 certificate missing from backup manifest');
  finally
    Manifest.Free;
  end;
end;

procedure TestCutover(const Root, Service, CaseName: UnicodeString; Integrated: Boolean = False);
var
  Store: TTransitionStore;
  FileHandle: THandle;
  FixtureImage, Path: UnicodeString;
  Payload, OriginalKey: UTF8String;
  Hash, Before: string;
  Scenario: UnicodeString;
  Expected: TTransitionState;
  Scope, Added: TBackupPaths;
  Timeout: DWORD;
  Metadata: TLocalMetadata;
  Hook: TFixtureBackupCheckpoint;
  ServiceName: string;
  DBWriter: THandle;
  Journal, OriginalCertSDDL: UTF8String;
  Stage, P: Integer;
const
  OrderedStates: array[0..4] of string = ('PRECHECK -> PREPARED', 'PREPARED -> BACKUP_IN_PROGRESS',
    'BACKUP_IN_PROGRESS -> BACKUP_VERIFIED', 'BACKUP_VERIFIED -> INSTALLING', 'INSTALLING -> VERIFYING');
begin
  DBWriter := INVALID_HANDLE_VALUE;
  Store := TTransitionStore.Create(Root + '\transition');
  try
    DBWriter := INVALID_HANDLE_VALUE;
    Hook := nil;
    ServiceName := UTF8Encode(Service);
    if Integrated then
    begin
      Check(Store.Initialize, 'Cannot initialize the L2 fixture');
      Metadata := Default(TLocalMetadata);
      Metadata.UUID := 'fixture-id';
      Metadata.Hostname := 'fixture.example';
      Metadata.IdentificationMode := 'configured';
      Metadata.SourceURL := 'https://historical.example';
      Metadata.SourceVersion := '1.8.2.7393';
      Metadata.ServiceState := 'running';
      Metadata.TargetURL := 'https://fixture.example';
      Metadata.TargetVersion := '1.8.3.7766';
      Metadata.InstallDir := UTF8Encode(Root + '\agent');
      Metadata.ConfigPath := Metadata.InstallDir + '\wapt-get.ini';
      Metadata.KeyPath := Metadata.InstallDir + '\private\machine.pem';
      Metadata.CertificatePath := Metadata.InstallDir + '\private\machine.crt';
      Metadata.DatabasePath := UTF8Encode(Root + '\custom-' + UnicodeString(#$6F22) + '\waptdb.sqlite');
    end
    else
    begin
      SeedPrepared(Store, Root);
      if CaseName <> 'cutover-ok' then
        Check(Store.RunBackup(Service), 'Fixture backup did not complete');
    end;
    Scenario := 'nominal';
    Expected := tsVerifying;
    Before := '';
    Timeout := 10000;
    if Integrated and (CaseName = 'cutover-precheck') then
    begin
      Expected := tsPrecheckFailed;
      Before := 'precheck rejected';
    end
    else if Integrated and (CaseName = 'cutover-control') then
    begin
      Expected := tsPrepared;
      ServiceName := ServiceName + '_missing';
      Before := 'service';
    end
    else if Integrated and (CaseName = 'cutover-save') then
    begin
      Expected := tsAborted;
      Before := 'still open for writing';
      DBWriter := CreateFileW(PWideChar(UTF8Decode(Metadata.DatabasePath)), GENERIC_WRITE,
        FILE_SHARE_READ or FILE_SHARE_WRITE, nil, OPEN_EXISTING, 0, 0);
      Check(DBWriter <> INVALID_HANDLE_VALUE, 'Cannot create L2 SQLite writer');
    end
    else if CaseName = 'cutover-exit' then
    begin
      Scenario := 'exit';
      Expected := tsRolledBack;
      Before := 'exit code 7';
    end
    else if CaseName = 'cutover-verify' then
    begin
      Scenario := 'invalid';
      Expected := tsRolledBack;
    end
    else if CaseName = 'cutover-timeout' then
    begin
      Scenario := 'timeout';
      Timeout := 100;
      Expected := tsInstalling;
      Before := 'deadline exceeded';
    end
    else if CaseName = 'cutover-launch' then
    begin
      Expected := tsRolledBack;
      Before := 'Cannot create installer process';
    end
    else if CaseName = 'cutover-tamper' then
    begin
      Expected := tsAborted;
      Before := 'final SHA256';
    end
    else if CaseName = 'cutover-backup' then
    begin
      Expected := tsAborted;
      Before := 'Unlisted object';
      if Integrated then Hook := @AlterL2Backup
      else AlterL2Backup(Store.RootDirectory + 'backup');
    end;
    Scope := nil;
    Added := nil;
    AddBackupSource(Scope, Root + '\agent');
    AddBackupSource(Scope, Root + '\custom-' + UnicodeString(#$6F22));
    AddBackupSource(Added, Root + '\agent\padit-fixture.txt');
    OriginalKey := ReadText(Root + '\agent\private\machine.pem');
    if Integrated and (CaseName = 'cutover-launch') then
    begin
      OriginalCertSDDL := FixtureFileSDDL(Root + '\agent\private\machine.crt');
      Check((Pos('D:AI(', OriginalCertSDDL) > 0) and (Pos(';ID;', OriginalCertSDDL) > 0),
        'L2 launch fixture requires an automatically inherited certificate DACL');
    end;
    FixtureImage := Store.RootDirectory + 'staging\fixture-installer.exe';
    if CaseName = 'cutover-launch' then Payload := 'invalid executable'
    else Payload := ReadText(UnicodeString(ParamStr(0)));
    FileHandle := OpenStorageFile(FixtureImage, GENERIC_READ or GENERIC_WRITE, 0, CREATE_NEW);
    Check(FileHandle <> INVALID_HANDLE_VALUE, 'Cannot create staged fixture installer');
    try
      Check(FileWrite(FileHandle, Payload[1], Length(Payload)) = Length(Payload), 'Cannot stage fixture installer');
      Hash := FileSHA256(FileHandle);
      if CaseName = 'cutover-tamper' then
      begin
        Check(SetFilePointer(FileHandle, 0, nil, FILE_BEGIN) = 0, 'Cannot rewind fixture installer');
        Check(FileWrite(FileHandle, 'XX'[1], 2) = 2, 'Cannot alter fixture installer');
      end;
    finally
      CloseHandle(FileHandle);
    end;
    if Integrated then
    begin
      try
        Check(Store.RunFixtureOrchestrator(ServiceName, UTF8Encode(Scenario), Hash, Timeout, Metadata,
          Scope, Added, CaseName = 'cutover-precheck', Hook), 'L2 fixture journal failed');
        Check(Before = '', 'Unexpected L2 success');
      except
        on E: Exception do
          Check((Before <> '') and (Pos(Before, E.Message) > 0), E.Message);
      end;
      Check(Store.ReadState = Expected, 'Unexpected L2 fixture state');
      if CaseName = 'cutover-launch' then
        CheckL2LaunchACL(Store.RootDirectory + 'backup', Root + '\agent\private\machine.crt', OriginalCertSDDL);
      Journal := ReadText(Store.RootDirectory + 'logs\transition.log');
      if Expected = tsVerifying then
      begin
        for Stage := Low(OrderedStates) to High(OrderedStates) do
        begin
          P := Pos(OrderedStates[Stage], Journal);
          Check(P > 0, 'Missing or out-of-order L2 state: ' + OrderedStates[Stage]);
          Delete(Journal, 1, P + Length(OrderedStates[Stage]) - 1);
        end;
        Check(FileExists(Root + '\agent\padit-fixture.txt'), 'Installer result missing');
        try
          Store.Advance(tsCompleted);
          raise Exception.Create('L2 accepted completion without server confirmation');
        except
          on E: ETransitionState do Check(Pos('confirmation', E.Message) > 0, E.Message);
        end;
      end;
      if Expected = tsInstalling then
      begin
        Check(FileExists(Store.RootDirectory + 'staging\installer.pending'), 'Installer marker lost');
        try
          Store.RunFixtureCutover(Service, Scenario, Hash, Timeout, Scope, Added);
          raise Exception.Create('L2 retried uncertain installer');
        except
          on E: ETransitionState do Check(Pos('uncertain', E.Message) > 0, E.Message);
        end;
        Sleep(1500);
      end;
      Exit;
    end;
    if Expected = tsVerifying then Check(Store.RunFixtureCutover(Service, Scenario, Hash, Timeout, Scope, Added),
      'Fixture cutover journal failed')
    else
      try
        Store.RunFixtureCutover(Service, Scenario, Hash, Timeout, Scope, Added);
        raise Exception.Create('Failed installer was accepted');
      except
        on E: Exception do
          Check((E.Message <> 'Failed installer was accepted') and
            ((Before = '') or (Pos(Before, E.Message) > 0)), E.Message);
      end;
    Check(Store.ReadState = Expected, 'Unexpected fixture cutover state');
    Check(ReadText(Root + '\agent\private\machine.pem') = OriginalKey, 'Historical fixture identity changed');
    Path := Root + '\agent\padit-fixture.txt';
    if Expected = tsVerifying then
    begin
      Check(FileExists(Path), 'Successful installer output missing');
      try
        Store.Advance(tsCompleted);
        raise Exception.Create('Premature completion accepted');
      except
        on E: ETransitionState do Check(Pos('confirmation', E.Message) > 0, E.Message);
      end;
      try
        Store.ConfirmFixture(Service, 'https://fixture.example', 'fixture-id', '1.8.3.7766',
          StringOfChar('a', 64), StringOfChar('b', 64));
        raise Exception.Create('Stale fixture acknowledgement accepted');
      except
        on E: ETransitionState do Check(Pos('fresh inventory', E.Message) > 0, E.Message);
      end;
      Check(Store.ReadState = tsVerifying, 'Rejected acknowledgement changed state');
      if CaseName = 'cutover-confirmfail' then
      begin
        Check(Store.RunRollback(Scope, Added, Service), 'Rollback after confirmation failure failed');
        Check(Store.ReadState = tsRolledBack, 'Confirmation failure did not roll back');
        Check(not FileExists(Path), 'Confirmation rollback did not remove fixture output');
        Check(BackupServiceState(Service) = SERVICE_RUNNING, 'Confirmation rollback did not restore the service');
        Exit;
      end;
      try
        Store.ConfirmFixture(Service + '_missing', 'https://fixture.example', 'fixture-id', '1.8.3.7766',
          StringOfChar('a', 64), StringOfChar('a', 64));
        raise Exception.Create('Confirmation succeeded without a functioning service');
      except
        on E: ETransitionBackup do Check(Pos('service', E.Message) > 0, E.Message);
      end;
      Check(Store.ReadState = tsVerifying, 'Failed service start changed confirmation state');
      Check(Store.ConfirmFixture(Service, 'https://fixture.example', 'fixture-id', '1.8.3.7766',
        StringOfChar('a', 64), StringOfChar('a', 64)), 'Cannot commit fixture confirmation');
      FreeAndNil(Store);
      Store := TTransitionStore.Create(Root + '\transition');
      Check(Store.ReadState = tsCompleted, 'Fixture confirmation did not persist');
      Check(Pos('inventory_sha256', ReadText(Store.RootDirectory + 'state.json')) > 0,
        'Persisted confirmation evidence is missing');
    end
    else if Expected = tsInstalling then
    begin
      FreeAndNil(Store);
      Store := TTransitionStore.Create(Root + '\transition');
      Check(Store.ReadState = tsInstalling, 'Interrupted state did not persist');
      try
        Store.RunFixtureCutover(Service, Scenario, Hash, Timeout, Scope, Added);
        raise Exception.Create('Uncertain installer was retried');
      except
        on E: ETransitionState do Check(Pos('uncertain', E.Message) > 0, E.Message);
      end;
      try
        Store.RunRollback(Scope, Added, Service);
        raise Exception.Create('Rollback allowed with an uncertain installer');
      except
        on E: ETransitionState do Check(Pos('rollback blocked', E.Message) > 0, E.Message);
      end;
      Sleep(1500);
    end
    else
    begin
      Check(not FileExists(Path), 'Introduced fixture file was not removed');
      Check(BackupServiceState(Service) = SERVICE_RUNNING, 'Historical fixture service was not restored');
    end;
  finally
    if DBWriter <> INVALID_HANDLE_VALUE then CloseHandle(DBWriter);
    Store.Free;
  end;
end;

procedure TestVolumes;
const
  GiB = QWord(1024)*1024*1024;
begin
  RequireBackupCapacity(GiB, GiB, 2*GiB, 3*GiB, False);
  try
    RequireBackupCapacity(GiB, GiB, 3*GiB, 3*GiB-1, False);
    raise Exception.Create('Insufficient installation volume accepted');
  except
    on E: ETransitionBackup do
      Check(Pos('installation volume', E.Message) > 0, E.Message);
  end;
  try
    RequireBackupCapacity(GiB, GiB, 2*GiB-1, 4*GiB, False);
    raise Exception.Create('Insufficient backup volume accepted');
  except
    on E: ETransitionBackup do
      Check(Pos('backup volume', E.Message) > 0, E.Message);
  end;
  try
    RequireBackupCapacity(GiB, GiB, 3*GiB, 3*GiB, True);
    raise Exception.Create('Insufficient shared volume accepted');
  except
    on E: ETransitionBackup do
      Check(Pos('installation volume', E.Message) > 0, E.Message);
  end;
  RequireBackupCapacity(GiB, GiB, 4*GiB, 4*GiB, True);
end;

procedure TestInterrupted(const Root: UnicodeString);
var
  Store: TTransitionStore;
  State: TJSONObject;
  Handle: THandle;
begin
  Store := TTransitionStore.Create(Root + '\transition');
  try
    SeedPrepared(Store, Root);
    State := TJSONObject(GetJSON(ReadText(Store.RootDirectory + 'state.json')));
    try
      State.Strings['state'] := 'BACKUP_IN_PROGRESS';
      State.Strings['previous_state'] := 'PREPARED';
      State.Objects['backup'].Integers['service_initial_state'] := SERVICE_RUNNING;
      WriteText(Store.RootDirectory + 'state.json', State.FormatJSON);
    finally
      State.Free;
    end;
    Handle := OpenStorageFile(Store.RootDirectory + 'backup\manifest.tmp', GENERIC_WRITE, 0, CREATE_NEW);
    Check(Handle <> INVALID_HANDLE_VALUE, 'Cannot seed interrupted backup fixture');
    CloseHandle(Handle);
  finally
    Store.Free;
  end;
  Store := TTransitionStore.Create(Root + '\transition');
  try
    Check(Store.ReadState = tsBackupInProgress, 'Interrupted backup state lost');
    Check(Store.HasBackup, 'Interrupted backup evidence lost');
    try
      Store.Advance(tsAborted);
      raise Exception.Create('Interrupted backup could abort without service restoration');
    except
      on E: ETransitionState do Check(Pos('Restore normal agent operation', E.Message) > 0, E.Message);
    end;
    try
      Store.Advance(tsBackupVerified);
      raise Exception.Create('Interrupted backup could be marked verified');
    except
      on E: ETransitionState do Check(Pos('protected backup workflow', E.Message) > 0, E.Message);
    end;
  finally
    Store.Free;
  end;
end;

function FixtureSddlToDescriptor(Text: PWideChar; Revision: DWORD;
  out Descriptor: PSECURITY_DESCRIPTOR; Size: PDWORD): BOOL; stdcall;
  external 'advapi32.dll' name 'ConvertStringSecurityDescriptorToSecurityDescriptorW';

procedure SetFixtureFileDACL(const Path, DACL: UnicodeString);
var
  Descriptor: PSECURITY_DESCRIPTOR;
  Target: THandle;
begin
  Check(FixtureSddlToDescriptor(PWideChar(DACL), 1, Descriptor, nil), 'Invalid fixture DACL');
  try
    Target := CreateFileW(PWideChar(Path), WRITE_DAC, FILE_SHARE_READ, nil, OPEN_EXISTING, 0, 0);
    if Target = INVALID_HANDLE_VALUE then RaiseLastOSError;
    try
      Check(SetKernelObjectSecurity(Target, DACL_SECURITY_INFORMATION or DWORD($80000000), Descriptor),
        'Cannot set isolated fixture DACL');
    finally
      CloseHandle(Target);
    end;
  finally
    LocalFree(HLOCAL(Descriptor));
  end;
end;

procedure TestL4Guards;
const
  BeforeInstall: array[0..2] of TTransitionState = (tsPrecheck, tsPrepared, tsBackupVerified);
var
  State: TTransitionState;
  Store: TTransitionStore;
  ProgramData: UnicodeString;
begin
  for State in BeforeInstall do
    try
      ClassifyLocalResume(State, False, True);
      raise Exception.Create('Rollback request reached a pre-install action');
    except
      on E: ETransitionState do Check(Pos('No installation to roll back', E.Message) > 0, E.Message);
    end;
  ProgramData := GetWindowsSpecialDirUnicode(FOLDERID_ProgramData, False);
  Check(ProgramData <> '', 'Cannot resolve ProgramData');
  try
    // Use only its existing parent to prove rejection before any directory creation.
    Store := TTransitionStore.Create(ProgramData);
    Store.Free;
    raise Exception.Create('Fixture root was allowed to overlap production storage');
  except
    on E: Exception do Check(Pos('overlaps the production transition directory', E.Message) > 0, E.Message);
  end;
end;

procedure TestL3Routing;
var
  State: TTransitionState;
begin
  Check(ClassifyLocalResume(tsPrecheck, False, False) = lraPrecheck, 'PRECHECK routing');
  Check(ClassifyLocalResume(tsPrepared, False, False) = lraBackup, 'PREPARED routing');
  Check(ClassifyLocalResume(tsBackupInProgress, False, False) = lraAbandonBackup, 'Interrupted backup routing');
  Check(ClassifyLocalResume(tsBackupVerified, False, False) = lraInstall, 'BACKUP_VERIFIED routing');
  Check(ClassifyLocalResume(tsInstalling, False, False) = lraRecovery, 'Unproven installer outcome accepted');
  Check(ClassifyLocalResume(tsVerifying, False, False) = lraAwaitConfirmation, 'VERIFYING routing');
  Check(ClassifyLocalResume(tsVerifying, False, True) = lraRollback, 'Explicit restore routing');
  Check(ClassifyLocalResume(tsRollingBack, False, False) = lraRollback, 'Interrupted restore routing');
  for State := tsPrecheck to tsRollingBack do
    Check(ClassifyLocalResume(State, True, True) = lraRecovery, 'Uncertain installer allowed work');
end;

function FixtureQueryServiceProcess(Service: SC_HANDLE; InfoLevel: DWORD; Buffer: Pointer;
  BufferSize: DWORD; var Needed: DWORD): BOOL; stdcall;
  external 'advapi32.dll' name 'QueryServiceStatusEx';

function PinFixtureServiceProcess(const Name: UnicodeString): THandle;
var
  SCM, Service: SC_HANDLE;
  Status: record
    Basic: TServiceStatus;
    PID, Flags: DWORD;
  end;
  Needed: DWORD;
  Candidate: THandle;
  Created, Ended, Kernel, UserTime: TFileTime;
  Image: UnicodeString;
begin
  Check(Pos('PADIT_BackupTest_', Name) = 1, 'Invalid fixture service name');
  SCM := OpenSCManagerW(nil, nil, SC_MANAGER_CONNECT);
  if SCM = 0 then RaiseLastOSError;
  try
    Service := OpenServiceW(SCM, PWideChar(Name), SERVICE_QUERY_STATUS);
    if Service = 0 then RaiseLastOSError;
    try
      if not FixtureQueryServiceProcess(Service, 0, @Status, SizeOf(Status), Needed) then RaiseLastOSError;
      Check((Status.Basic.dwCurrentState = SERVICE_RUNNING) and (Status.PID <> 0),
        'Fixture service has no running process to verify');
      Candidate := OpenProcess(SYNCHRONIZE or $1000, False, Status.PID);
      if Candidate = 0 then RaiseLastOSError;
      try
        if not GetProcessTimes(Candidate, Created, Ended, Kernel, UserTime) then RaiseLastOSError;
        Image := ExpandFileName(UnicodeString(ParamStr(0)));
        Result := OpenProducer(Status.PID,
          (QWord(Created.dwHighDateTime) shl 32) or Created.dwLowDateTime, Image);
        WriteLn('Fixture SCM PID ', Status.PID, ' image ', UTF8Encode(Image));
      finally
        CloseHandle(Candidate);
      end;
    finally
      CloseServiceHandle(Service);
    end;
  finally
    CloseServiceHandle(SCM);
  end;
end;

procedure TestL3Recovery(const Root, Service: UnicodeString; const Mode: string);
var
  Store: TTransitionStore;
  State: TJSONObject;
  Scope: TBackupPaths;
  Handle, FixtureProcess: THandle;
  StoppedAt: QWord;
  CertPath, DBPath, Marker: UnicodeString;
  OriginalACL, OriginalDB, OriginalKey, Manifest: UTF8String;
begin
  Store := TTransitionStore.Create(Root + '\transition');
  Handle := INVALID_HANDLE_VALUE;
  FixtureProcess := 0;
  try
    SeedPrepared(Store, Root);
    CertPath := Root + '\agent\private\machine.crt';
    DBPath := Root + '\custom-' + UnicodeString(#$6F22) + '\waptdb.sqlite';
    OriginalDB := ReadText(DBPath);
    OriginalKey := ReadText(Root + '\agent\private\machine.pem');
    if Mode = 'l3-backup-interrupted' then
    begin
      State := TJSONObject(GetJSON(ReadText(Store.RootDirectory + 'state.json')));
      try
        State.Strings['state'] := 'BACKUP_IN_PROGRESS';
        State.Strings['previous_state'] := 'PREPARED';
        State.Objects['backup'].Integers['service_initial_state'] := SERVICE_RUNNING;
        WriteText(Store.RootDirectory + 'state.json', State.FormatJSON);
      finally
        State.Free;
      end;
      Marker := Store.RootDirectory + 'backup\manifest.tmp';
      Handle := OpenStorageFile(Marker, GENERIC_WRITE, 0, CREATE_NEW);
      Check(Handle <> INVALID_HANDLE_VALUE, 'Cannot create interrupted backup evidence');
      CloseHandle(Handle);
      Handle := INVALID_HANDLE_VALUE;
      FixtureProcess := PinFixtureServiceProcess(Service);
      StopBackupService(Service);
      StoppedAt := GetTickCount64;
      FreeAndNil(Store);
      Store := TTransitionStore.Create(Root + '\transition');
      WaitForProducer(FixtureProcess, 5000);
      WriteLn('Fixture process exit confirmed ', GetTickCount64 - StoppedAt, ' ms after SCM stop');
      Check(Store.ResumeFixtureRecovery(Service, nil, nil, False, FixtureProcess),
        'Interrupted backup recovery journal failed');
      Check(Store.ReadState = tsAborted, 'Interrupted backup was not abandoned');
      Check(FileExists(Marker), 'Interrupted backup evidence lost');
      Check(BackupServiceState(Service) = SERVICE_RUNNING, 'Fixture service did not restart');
      Check(ReadText(DBPath) = OriginalDB, 'Backup interruption changed SQLite');
      Exit;
    end;
    SetFixtureFileDACL(CertPath, 'D:P(A;;FA;;;SY)(A;;FA;;;BA)');
    OriginalACL := FixtureFileSDDL(CertPath);
    Check(Pos('D:P(', OriginalACL) > 0, 'Fixture certificate is not protected');
    Check(Store.RunBackup(Service), 'Fixture backup failed');
    Check(Store.Advance(tsInstalling), 'Cannot establish installation boundary');
    Manifest := ReadText(Store.RootDirectory + 'backup\manifest.json');
    Scope := nil;
    AddBackupSource(Scope, Root + '\agent');
    AddBackupSource(Scope, ExtractFileDir(DBPath));
    if Mode = 'l3-pending' then
    begin
      Marker := Store.RootDirectory + 'staging\installer.pending';
      Handle := OpenStorageFile(Marker, GENERIC_WRITE, 0, CREATE_NEW);
      Check(Handle <> INVALID_HANDLE_VALUE, 'Cannot create pending installer marker');
      CloseHandle(Handle);
      Handle := INVALID_HANDLE_VALUE;
      try
        Store.ResumeFixtureRecovery(Service, Scope, nil, True);
        raise Exception.Create('Uncertain installer was restored or rerun');
      except
        on E: ETransitionState do Check(Pos('Local recovery required', E.Message) > 0, E.Message);
      end;
      Check(Store.ReadState = tsRecoveryRequired, 'Uncertain installer did not require recovery');
      Check(FileExists(Marker), 'Uncertain installer evidence lost');
      Check(FixtureFileSDDL(CertPath) = OriginalACL, 'Uncertain path touched certificate permissions');
    end
    else
    begin
      Check(Store.Advance(tsRollingBack), 'Cannot establish rollback boundary');
      SetFixtureFileDACL(CertPath, 'D:P(A;;FA;;;SY)(A;;FA;;;BA)(A;;FR;;;BU)');
      Check(FixtureFileSDDL(CertPath) <> OriginalACL, 'Fixture did not change the DACL');
      if Mode = 'l3-restore-fail' then
      begin
        Handle := CreateFileW(PWideChar(CertPath), GENERIC_WRITE, FILE_SHARE_READ or FILE_SHARE_WRITE,
          nil, OPEN_EXISTING, 0, 0);
        Check(Handle <> INVALID_HANDLE_VALUE, 'Cannot lock fixture restoration target');
      end;
      FreeAndNil(Store);
      Store := TTransitionStore.Create(Root + '\transition');
      if Mode = 'l3-restore-fail' then
      begin
        try
          Store.ResumeFixtureRecovery(Service, Scope, nil);
          raise Exception.Create('Locked file was accepted');
        except
          on E: ETransitionBackup do Check(Pos('restoration destination', E.Message) > 0, E.Message);
        end;
        Check(Store.ReadState = tsRecoveryRequired, 'Failed restoration did not require recovery');
      end
      else
      begin
        Check(Store.ResumeFixtureRecovery(Service, Scope, nil), 'Interrupted rollback journal failed');
        Check(Store.ReadState = tsRolledBack, 'Interrupted rollback was not verified and committed');
        Check(FixtureFileSDDL(CertPath) = OriginalACL, 'Changed protected certificate DACL differs from manifest');
        Check(BackupServiceState(Service) = SERVICE_RUNNING, 'Historical fixture service did not restart');
        WriteLn('PASS restored changed protected machine.crt SDDL exactly');
      end;
    end;
    Check(ReadText(Store.RootDirectory + 'backup\manifest.json') = Manifest, 'Backup manifest changed');
    Check(ReadText(DBPath) = OriginalDB, 'Fixture SQLite contents changed');
    Check(ReadText(Root + '\agent\private\machine.pem') = OriginalKey, 'Fixture key changed');
  finally
    if FixtureProcess <> 0 then CloseHandle(FixtureProcess);
    if Handle <> INVALID_HANDLE_VALUE then CloseHandle(Handle);
    Store.Free;
  end;
end;

procedure TestM3AFinalization(const Root, Service: UnicodeString; FailStart: Boolean);
var
  Store: TTransitionStore;
  Data: TJSONObject;
  Receipt, Intent, Manifest, Nonce, Hashes, ID, Key, DB: UTF8String;
  Path: UnicodeString;
  Port: Integer;
  H: THandle;

  procedure PutProtected(const FileName: UnicodeString; const Value: UTF8String);
  begin
    H := OpenStorageFile(FileName, GENERIC_WRITE, 0, CREATE_ALWAYS);
    Check(H <> INVALID_HANDLE_VALUE, 'Cannot open protected fixture output');
    try
      if Value <> '' then Check(FileWrite(H, Value[1], Length(Value)) = Length(Value), 'Cannot write fixture output');
      Check(FlushFileBuffers(H), 'Cannot flush fixture output');
    finally
      CloseHandle(H);
    end;
  end;

  procedure ExpectPrecomplete;
  begin
    try
      Store.Advance(tsCompleted);
      raise Exception.Create('Premature completion was accepted');
    except
      on E: ETransitionState do Check(Pos('confirmation', E.Message) > 0, E.Message);
    end;
  end;

begin
  Store := TTransitionStore.Create(Root + '\transition');
  try
    SeedPrepared(Store, Root);
    Check(Store.RunBackup(Service), 'Cannot prepare M3A backup');
    Check(Store.Advance(tsInstalling) and Store.Advance(tsVerifying), 'Cannot reach fixture VERIFYING');
    ExpectPrecomplete;
    Manifest := ReadText(Store.RootDirectory + 'backup\manifest.json');
    Key := ReadText(Root + '\agent\private\machine.pem');
    DB := ReadText(Root + '\custom-' + UnicodeString(#$6F22) + '\waptdb.sqlite');
    Path := Store.RootDirectory + 'staging\remote_confirmation.receipt';
    Data := TJSONObject(GetJSON(ReadText(Store.RootDirectory + 'state.json')));
    try
      ID := LowerCase(Copy(Data.Strings['transition_id'],2,36));
      Data.Add('enrollment', GetJSON('{"status":"provisional","expires_at":2000000000}'));
      Data.Add('remote_confirmation', GetJSON('{"status":"pending"}'));
      WriteText(Store.RootDirectory + 'state.json', Data.FormatJSON);
    finally
      Data.Free;
    end;
    Nonce := StringOfChar('a', 32);
    Hashes := '{"host_info":"' + StringOfChar('b', 64) + '","wapt_status":"' + StringOfChar('c', 64) + '"}';
    Intent := '{"nonce":"' + Nonce + '","inventory_sha256":' + Hashes + '}';
    PutProtected(Path + '.intent', Intent);
    PutProtected(Path, '');
    FreeAndNil(Store);
    Store := TTransitionStore.Create(Root + '\transition');
    CheckStorageFile(Path + '.intent');
    Check(ReadText(Path + '.intent') = Intent, 'Pre-send fixture intent did not survive reopening');
    Check(not Store.ConsumeFixtureRemoteReceipt, 'Missing receipt was accepted');
    PutProtected(Path, '{"nonce":');
    Check(not Store.ConsumeFixtureRemoteReceipt, 'Incomplete receipt was accepted');
    Receipt := '{"uuid":"fixture-id","transition_id":"' + ID + '","confirmed_at":"2026-11-30T00:00:00Z",'+
      '"nonce":"' + Nonce + '","inventory_sha256":' + Hashes + '}';
    PutProtected(Path, StringReplace(Receipt, 'fixture-id', 'different-id', []));
    try
      Store.ConsumeFixtureRemoteReceipt;
      raise Exception.Create('Incoherent receipt was accepted');
    except
      on E: ETransitionState do Check(Pos('identity differs', E.Message) > 0, E.Message);
    end;
    Check(Store.ReadState = tsVerifying, 'Invalid receipt advanced state');
    PutProtected(Path, Receipt);
    FreeAndNil(Store);
    Store := TTransitionStore.Create(Root + '\transition');
    PutProtected(Path, StringReplace(Receipt, '2026-11-30T00:00:00Z', '2026-02-30T00:00:00Z', []));
    try
      Store.ConsumeFixtureRemoteReceipt;
      raise Exception.Create('Invalid calendar date was accepted');
    except
      on E: ETransitionState do Check(Pos('Invalid signed inventory', E.Message) > 0, E.Message);
    end;
    if FailStart then
      PutProtected(Path, StringReplace(Receipt, '2026-11-30T00:00:00Z', '2026-11-30T00:00:00.123Z', []))
    else PutProtected(Path, Receipt);
    Check(Store.ConsumeFixtureRemoteReceipt, 'Valid receipt was not recovered');
    FreeAndNil(Store);
    Store := TTransitionStore.Create(Root + '\transition');
    Check(Store.ReadState = tsVerifying, 'Persisted confirmation could not be reopened');
    ExpectPrecomplete;
    try
      Store.Advance(tsRollingBack);
      raise Exception.Create('Inconsistent transition to ROLLING_BACK allowed');
    except
      on E: ETransitionState do Check(Pos('pending or verified', E.Message) > 0, E.Message);
    end;
    try
      Store.RunRollback(nil, nil, Service);
      raise Exception.Create('Inconsistent restoration allowed');
    except
      on E: ETransitionState do Check(Pos('pending or verified', E.Message) > 0, E.Message);
    end;
    Check(TryStrToInt(ParamStr(4), Port) and (Port > 0) and (Port <= 65535), 'Invalid fixture port');
    WriteText(ExtractFileDir(Root) + '\busy-queue', '1');
    PutProtected(Store.RootDirectory + 'staging\fixture-task', 'simulated relay');
    if FailStart then
    begin
      try
        Store.FinishFixtureActivation(Service + '_missing', Port);
        raise Exception.Create('Missing service activation accepted');
      except
        on E: ETransitionBackup do Check(Pos('service is unavailable', E.Message) > 0, E.Message);
      end;
      Check(Store.ReadState = tsVerifying, 'Failed activation advanced state');
      Check(FileExists(Store.RootDirectory + 'staging\fixture-task'), 'Failed activation removed simulated task');
    end
    else
    begin
      Check(Store.FinishFixtureActivation(Service, Port), 'Fixture activation failed');
      Check(Store.ReadState = tsCompleted, 'Activation did not complete');
      Check(Windows.DeleteFileW(PWideChar(Store.RootDirectory + 'staging\fixture-task')), 'Cannot simulate terminal task cleanup');
      Check(BackupServiceState(Service) = SERVICE_RUNNING, 'Completed fixture service stopped');
    end;
    Check(ReadText(Store.RootDirectory + 'backup\manifest.json') = Manifest, 'Backup manifest changed');
    Check(ReadText(Root + '\agent\private\machine.pem') = Key, 'Fixture identity changed');
    Check(ReadText(Root + '\custom-' + UnicodeString(#$6F22) + '\waptdb.sqlite') = DB, 'Fixture SQLite changed');
  finally
    if FileExists(ExtractFileDir(Root) + '\busy-queue') then Windows.DeleteFileW(PWideChar(ExtractFileDir(Root) + '\busy-queue'));
    Store.Free;
  end;
end;

procedure MakeHugeSparse(const FileName: UnicodeString);
const
  SetSparse = $000900C4;
var
  Handle: THandle;
  HighOffset: LongInt;
  Returned: DWORD;
begin
  Handle := CreateFileW(PWideChar(FileName), GENERIC_WRITE, 0, nil, CREATE_NEW, FILE_ATTRIBUTE_NORMAL, 0);
  Check(Handle <> INVALID_HANDLE_VALUE, 'Cannot create sparse fixture');
  try
    Check(DeviceIoControl(Handle, SetSparse, nil, 0, nil, 0, Returned, nil), 'Cannot mark fixture sparse');
    HighOffset := 1024;
    Check(SetFilePointer(Handle, 0, @HighOffset, FILE_BEGIN) = 0, 'Cannot seek sparse fixture');
    Check(SetEndOfFile(Handle), 'Cannot set sparse fixture length');
  finally
    CloseHandle(Handle);
  end;
end;

procedure TestLocalRestorePlan(const Root: UnicodeString);
var
  Backup, Inventory, Plan, Item, Reloaded: TJSONObject;
  Entries, Paths: TJSONArray;
  Agent, Config, Trust, Cache, NewDir, Foreign, Path: UnicodeString;
  Scope, Additions: TBackupPaths;
  Hash, StoredDigest: string;
  Raw: RawByteString;

  procedure Historical(const Name: UnicodeString; Directory: Boolean);
  var
    Entry: TJSONObject;
  begin
    Entry := TJSONObject.Create;
    Entry.Add('source', UTF8Encode(Name));
    Entry.Add('directory', Directory);
    Entry.Add('attributes', 0);
    Entry.Add('sddl', 'O:BAG:BAD:P(A;;FA;;;SY)(A;;FA;;;BA)');
    Backup.Arrays['entries'].Add(Entry);
  end;

  function Build: TJSONObject;
  begin
    Result := BuildLocalRestorePlan(Inventory, Backup, Root + '\store', Agent, Config,
      Trust, Cache, Root + '\db.sqlite', Root + '\machine.pem', Root + '\machine.crt', Hash, Hash);
  end;

  procedure Reject(const Fragment: string);
  var
    Invalid: TJSONObject;
  begin
    try
      Invalid := Build;
      Invalid.Free;
      raise Exception.Create('An unsafe restore plan was accepted');
    except
      on E: ETransitionBackup do Check(Pos(Fragment, E.Message) > 0, E.Message);
    end;
  end;

begin
  Agent := Root + '\agent';
  Config := Root + '\settings\wapt-get.ini';
  Trust := Root + '\trust';
  Cache := Root + '\settings\cache';
  NewDir := Agent + '\new';
  Foreign := NewDir + '\extra.dat';
  ForceDirectories(Agent);
  ForceDirectories(Trust);
  ForceDirectories(Cache);
  WriteText(Config, 'historical config');
  WriteText(Agent + '\wapt-get.exe', 'historical file');
  WriteText(Cache + '\package.wapt', 'cache');
  Hash := StringOfChar('a', 64);
  Backup := TJSONObject.Create;
  Inventory := TJSONObject.Create;
  try
    Backup.Add('entries', TJSONArray.Create);
    Historical(Agent, True);
    Historical(Agent + '\wapt-get.exe', False);
    Historical(Config, False);
    Historical(Trust, True);
    Entries := TJSONArray.Create;
    Inventory.Add('effects', Entries);
    Item := TJSONObject.Create;
    Entries.Add(Item);
    Item.Add('section', 'files');
    Item.Add('mode', 'both');
    Paths := TJSONArray.Create;
    Item.Add('files', Paths);
    Paths.Add('{app}\wapt-get.exe');
    Paths.Add('{app}\new\module.pyd');
    Item.Add('directories', TJSONArray.Create);
    Item.Add('sha256', TJSONArray.Create);
    Item.Arrays['sha256'].Add(Hash);
    Item.Arrays['sha256'].Add(Hash);
    Plan := Build;
    try
      Plan.Add('schema_version', 1);
      Plan.Add('transition_id', 'fixture-id');
      Plan.Add('manifest_sha256', Hash);
      Plan.Add('inventory_sha256', Hash);
      Plan.Add('installer_sha256', Hash);
      Plan.Add('backup_sha256', Hash);
      Raw := Plan.AsJSON;
      StoredDigest := BytesSHA256(Raw);
      Reloaded := VerifyLocalRestorePlan(Raw, StoredDigest, 'fixture-id', Hash, Hash, Hash, Hash, Agent);
      try
        Check(Reloaded.AsJSON = Raw, 'Reopen changed the original plan');
      finally
        Reloaded.Free;
      end;
      try
        Reloaded := VerifyLocalRestorePlan(Raw + ' ', StoredDigest, 'fixture-id', Hash, Hash, Hash, Hash, Agent);
        Reloaded.Free;
        Check(False, 'Altered plan accepted');
      except
        on E: ETransitionBackup do Check(Pos('digest mismatch', E.Message) > 0, E.Message);
      end;
      try
        Reloaded := VerifyLocalRestorePlan(Raw, StoredDigest, 'fixture-id', Hash, Hash, Hash,
          StringOfChar('b', 64), Agent);
        Reloaded.Free;
        Check(False, 'Plan for another backup accepted');
      except
        on E: ETransitionBackup do Check(Pos('does not match', E.Message) > 0, E.Message);
      end;
      try
        Reloaded := VerifyLocalRestorePlan('', StoredDigest, 'fixture-id', Hash, Hash, Hash, Hash, Agent);
        Reloaded.Free;
        Check(False, 'Missing plan accepted');
      except
        on E: ETransitionBackup do Check(Pos('missing', E.Message) > 0, E.Message);
      end;
      LocalRestorePlanPaths(Plan, Scope, Additions);
      Check(Length(Scope) = 3, 'Custom historical paths missing from plan');
      Check(Length(Additions) = 0, 'Prospective files must not be deleted');
      Check(Plan.Arrays['installed_candidates'].Count = 3, 'Missing candidate outputs');
      Check(Plan.Arrays['new_directories'].Count = 1, 'Missing prospective directory');
      RequireNoUnattributedAdditions(Plan);
      ForceDirectories(NewDir);
      try
        RequireNoUnattributedAdditions(Plan);
        Check(False, 'Unattributed empty directory accepted');
      except
        on E: ETransitionBackup do Check(Pos('Unattributed', E.Message) > 0, E.Message);
      end;
      WriteText(Foreign, 'foreign file');
      try
        RequireNoUnattributedAdditions(Plan);
        Check(False, 'Unattributed nonempty directory accepted');
      except
        on E: ETransitionBackup do Check(Pos('Unattributed', E.Message) > 0, E.Message);
      end;
      Check(FileExists(Foreign) and FileExists(Cache + '\package.wapt'), 'Unrelated data was removed');
      Check(DeleteFileW(PWideChar(Foreign)) and RemoveDirectoryW(PWideChar(NewDir)),
        'Could not remove temporary fixture data');
    finally
      Plan.Free;
    end;
    Backup.Arrays['entries'].Delete(1);
    Reject('not covered');
    Historical(Agent + '\wapt-get.exe', False);
    WriteText(Trust + '\padit-transition-packages.pem', 'foreign CA collision');
    Reject('collides');
    Paths.Strings[0] := '{app}\..\outside.exe';
    Reject('canonical local drive');
  finally
    Inventory.Free;
    Backup.Free;
  end;
end;

procedure TestPublication(const Root, SecondVolumeRoot: UnicodeString);
const
  TransitionID = '{8DBCABF8-45AF-408F-B7E7-3B576987B6AC}';
  Attempt = '{E866DE23-DD77-4738-A217-248016DD04C1}';
var
  Plan, Candidates: TJSONObject;
  Hashes: TJSONArray;
  ProofDir, AgentDir, CertDir, HTTPS, Packages, SourcePath, Orphan, Foreign: UnicodeString;
  Digest, PlanDigest: string;
  Source: THandle;
  FirstVolume, OtherVolume: array[0..MAX_PATH] of WideChar;

  procedure OverwriteInPlace(const Path: UnicodeString; const Value: UTF8String);
  var
    FileHandle: THandle;
    Written: DWORD;
  begin
    FileHandle := CreateFileW(PWideChar(Path), GENERIC_WRITE, 0, nil, OPEN_EXISTING, 0, 0);
    if FileHandle = INVALID_HANDLE_VALUE then RaiseLastOSError;
    try
      Check(WriteFile(FileHandle, Value[1], Length(Value), Written, nil) and
        (Written = DWORD(Length(Value))) and SetEndOfFile(FileHandle), 'Cannot change fixture bytes in place');
    finally
      CloseHandle(FileHandle);
    end;
  end;

  procedure AddCandidate(const Path: UnicodeString);
  begin
    Hashes := TJSONArray.Create;
    Hashes.Add(Digest);
    Candidates.Add(UTF8Encode(Path), Hashes);
  end;

  procedure RejectPublish(const Destination: UnicodeString; const Expected: string);
  begin
    try
      PublishPreparedRestoreFile(Plan, PlanDigest, Attempt, Digest, ProofDir, Destination);
      Check(False, 'Expected publication refusal');
    except
      on E: ETransitionBackup do Check(Pos(Expected, E.Message) > 0, E.Message);
    end;
  end;

begin
  Check(Root <> '', 'Publication fixture root is required');
  ForceDirectories(Root);
  ProofDir := Root + '\proof';
  SecureDirectory(ProofDir);
  AgentDir := Root + '\agent';
  ForceDirectories(AgentDir);
  if SecondVolumeRoot = '' then CertDir := Root + '\custom-trust'
  else CertDir := SecondVolumeRoot + '\custom-trust';
  ForceDirectories(CertDir);
  if SecondVolumeRoot <> '' then
    Check(GetVolumePathNameW(PWideChar(AgentDir), @FirstVolume[0], Length(FirstVolume)) and
      GetVolumePathNameW(PWideChar(CertDir), @OtherVolume[0], Length(OtherVolume)) and
      not UnicodeSameText(UnicodeString(PWideChar(@FirstVolume[0])), UnicodeString(PWideChar(@OtherVolume[0]))),
      'Fixture requires two distinct volume roots for this run');
  HTTPS := AgentDir + '\padit-transition-https.cabundle';
  Packages := CertDir + '\padit-transition-packages.pem';
  Foreign := AgentDir + '\foreign.txt';
  WriteText(Foreign, 'foreign object');
  SourcePath := Root + '\approved-bundle.pem';
  WriteText(SourcePath, 'fixture approved bundle');
  Digest := BytesSHA256('fixture approved bundle');
  Source := CreateFileW(PWideChar(SourcePath), GENERIC_READ, FILE_SHARE_READ, nil, OPEN_EXISTING, 0, 0);
  Check(Source <> INVALID_HANDLE_VALUE, 'Cannot open fixture bundle');
  Plan := TJSONObject.Create;
  try
    Plan.Add('transition_id', TransitionID);
    Plan.Add('installer_sha256', StringOfChar('a', 64));
    Candidates := TJSONObject.Create;
    Plan.Add('candidate_sha256', Candidates);
    AddCandidate(HTTPS);
    AddCandidate(Packages);
    PlanDigest := BytesSHA256(Plan.AsJSON);

    WriteLn('STEP before proof');
    // Interrupted before proof: a private orphan can never publish itself.
    Orphan := AgentDir + '\.padit-stage-' + Attempt;
    SecureDirectory(Orphan);
    WriteText(Orphan + '\orphan', 'incomplete private file');
    RejectPublish(HTTPS, 'Missing durable publication proof');
    Check(not FileExists(HTTPS), 'File published before proof');
    PrepareRestorePublication(Plan, PlanDigest, Attempt, Digest, ProofDir, HTTPS, Source);
    Check(not FileExists(HTTPS), 'Preparation published the file');
    WriteLn('STEP replay before and after first publication');
    // Simulate process re-entry at the proof/publication boundary.
    PrepareRestorePublication(Plan, PlanDigest, Attempt, Digest, ProofDir, HTTPS, Source);
    PublishPreparedRestoreFile(Plan, PlanDigest, Attempt, Digest, ProofDir, HTTPS);
    PublishPreparedRestoreFile(Plan, PlanDigest, Attempt, Digest, ProofDir, HTTPS);
    Check(FileExists(HTTPS), 'Published file is unavailable');

    WriteLn('STEP foreign collision with matching bytes');
    PrepareRestorePublication(Plan, PlanDigest, Attempt, Digest, ProofDir, Packages, Source);
    Sleep(100);
    WriteText(Packages, 'fixture approved bundle');
    RejectPublish(Packages, 'NTFS file index mismatch');
    Check(ReadDocument(Packages) = 'fixture approved bundle', 'Publication overwrote an unrelated file');
    try
      RollbackRestorePublication(Plan, PlanDigest, Attempt, Digest, ProofDir, Packages);
      Check(False, 'Rollback deleted a collision');
    except
      on E: ETransitionBackup do Check(Pos('NTFS file index mismatch', E.Message) > 0, E.Message);
    end;
    WriteLn('STEP publication to a recently vacated NTFS name');
    Check(DeleteFileW(PWideChar(Packages)), 'Cannot clear fixture collision');
    PublishPreparedRestoreFile(Plan, PlanDigest, Attempt, Digest, ProofDir, Packages);
    PublishPreparedRestoreFile(Plan, PlanDigest, Attempt, Digest, ProofDir, Packages);
    WriteLn('STEP changed content on the original NTFS object');
    OverwriteInPlace(HTTPS, 'modified after publication');
    try
      RollbackRestorePublication(Plan, PlanDigest, Attempt, Digest, ProofDir, HTTPS);
      Check(False, 'Rollback accepted changed contents');
    except
      on E: ETransitionBackup do Check(Pos('SHA256 mismatch', E.Message) > 0, E.Message);
    end;
    Check(ReadDocument(HTTPS) = 'modified after publication', 'Changed file was removed');
    WriteLn('STEP alternate data stream on the original NTFS object');
    OverwriteInPlace(HTTPS, 'fixture approved bundle');
    WriteText(HTTPS + ':fixture-extra', 'foreign stream');
    try
      RollbackRestorePublication(Plan, PlanDigest, Attempt, Digest, ProofDir, HTTPS);
      Check(False, 'Rollback accepted an extra NTFS stream');
    except
      on E: ETransitionBackup do Check(Pos('NTFS stream verification failed', E.Message) > 0, E.Message);
    end;
    Check(FileExists(HTTPS) and DeleteFileW(PWideChar(HTTPS + ':fixture-extra')),
      'Fixture alternate stream or base file was lost');
    WriteLn('STEP rollback of both unmodified identities');
    RollbackRestorePublication(Plan, PlanDigest, Attempt, Digest, ProofDir, Packages);
    RollbackRestorePublication(Plan, PlanDigest, Attempt, Digest, ProofDir, HTTPS);
    RollbackRestorePublication(Plan, PlanDigest, Attempt, Digest, ProofDir, HTTPS);
    Check(not FileExists(HTTPS) and not FileExists(Packages), 'Published bundles remained');
    Check(FileExists(Foreign) and FileExists(Orphan + '\orphan'), 'Unrelated evidence was lost');
  finally
    Plan.Free;
    CloseHandle(Source);
  end;
end;

procedure TestSitePackagesTree(const Root: UnicodeString; UnicodeCoverage: Boolean = False);
const
  Attempt = '{E866DE23-DD77-4738-A217-248016DD04C1}';
  StageName = '{F866DE23-DD77-4738-A217-248016DD04C1}';
  TransitionID = '{8DBCABF8-45AF-408F-B7E7-3B576987B6AC}';
var
  Plan, Backup, Inventory, DirEntry, FileEntry, Effect, Candidates: TJSONObject;
  Entries, Effects, Files, Hashes: TJSONArray;
  Agent, Target, PrivateRoot, Incoming, Retained, ProofDir, Foreign, Destination, Stage, First, Second: UnicodeString;
  Captured: TJSONArray;
  Digest: string;
  Excluded: TBackupPaths;
begin
  SecureDirectory(Root);
  Agent := Root + '\agent';
  SecureDirectory(Agent);
  SecureDirectory(Agent + '\lib');
  Target := Agent + '\lib\site-packages';
  SecureDirectory(Target);
  WriteText(Target + '\old.pyd', 'historical');
  PrivateRoot := Agent + '\lib\.padit-tree-' + Attempt;
  SecureDirectory(PrivateRoot);
  Incoming := PrivateRoot + '\incoming';
  SecureDirectory(Incoming);
  First := '\new.pyd';
  Second := '';
  if UnicodeCoverage then
  begin
    First := '\' + UnicodeString(#$6F22) + '.pyd';
    Second := '\' + UnicodeString(#$5B57) + '.pyd';
    WriteText(Incoming + Second, 'different candidate');
  end;
  WriteText(Incoming + First, 'candidate');
  Retained := PrivateRoot + '\retained';
  ProofDir := Root + '\proof';
  SecureDirectory(ProofDir);
  Plan := TJSONObject.Create;
  Backup := TJSONObject.Create;
  Inventory := TJSONObject.Create;
  try
    Plan.Add('transition_id', TransitionID);
    Plan.Add('install_dir', UTF8Encode(Agent));
    Plan.Add('installer_sha256', BytesSHA256('fixture installer'));
    Destination := Agent + '\outside.pyd';
    Candidates := TJSONObject.Create;
    Plan.Add('candidate_sha256', Candidates);
    Hashes := TJSONArray.Create;
    Hashes.Add(BytesSHA256('extracted'));
    Candidates.Add(UTF8Encode(Destination), Hashes);
    Digest := BytesSHA256(Plan.AsJSON);
    Entries := TJSONArray.Create;
    Backup.Add('entries', Entries);
    DirEntry := TJSONObject.Create;
    DirEntry.Add('source', UTF8Encode(Target));
    Entries.Add(DirEntry);
    FileEntry := TJSONObject.Create;
    FileEntry.Add('source', UTF8Encode(Target + '\old.pyd'));
    FileEntry.Add('sha256', BytesSHA256('historical'));
    Entries.Add(FileEntry);
    Effects := TJSONArray.Create;
    Inventory.Add('effects', Effects);
    Effect := TJSONObject.Create;
    Effects.Add(Effect);
    Effect.Add('section', 'files');
    Effect.Add('mode', 'both');
    Files := TJSONArray.Create;
    Files.Add(UTF8Encode(UnicodeString('{app}\lib\site-packages') + First));
    if UnicodeCoverage then Files.Add(UTF8Encode(UnicodeString('{app}\lib\site-packages') + Second));
    Effect.Add('files', Files);
    Hashes := TJSONArray.Create;
    Hashes.Add(BytesSHA256('candidate'));
    if UnicodeCoverage then Hashes.Add(BytesSHA256('different candidate'));
    Effect.Add('sha256', Hashes);
    Effect.Add('directories', TJSONArray.Create);
    SetLength(Excluded, 1);
    if UnicodeCoverage then
    begin
      Excluded[0] := Root + '\cache';
      SealSitePackagesTree(Plan, Backup, Inventory, Digest, Attempt, ProofDir, Excluded);
      ReconcileSitePackagesTree(Plan, Digest, Attempt, ProofDir, False);
      Captured := TJSONArray.Create;
      try
        ReconcileSitePackagesTree(Plan, Digest, Attempt, ProofDir, False, Captured);
        Check((Captured.Count = 3) and (ReadText(Target + First) = 'candidate') and
          (ReadText(Target + Second) = 'different candidate'), 'Unicode tree entries collided');
        WriteLn('PASS U+6F22 and U+5B57 remained distinct; tree SHA256 verified after rename');
      finally
        Captured.Free;
      end;
      Exit;
    end;
    Excluded[0] := Target + '\custom';
    try
      SealSitePackagesTree(Plan, Backup, Inventory, Digest, Attempt, ProofDir, Excluded);
      Check(False, 'Expected isolation refusal');
    except
      on E: ETransitionBackup do Check(Pos('overlaps', E.Message) > 0, E.Message);
    end;
    Excluded[0] := Root + '\cache';
    SealSitePackagesTree(Plan, Backup, Inventory, Digest, Attempt, ProofDir, Excluded);
    Check(MoveFileExW(PWideChar(Target), PWideChar(Retained), 0),
      'Could not simulate interruption between tree renames');
    ReconcileSitePackagesTree(Plan, Digest, Attempt, ProofDir, False);
    ReconcileSitePackagesTree(Plan, Digest, Attempt, ProofDir, False);
    Check(ReadText(Target + '\new.pyd') = 'candidate', 'Prepared tree was not published');
    Foreign := Target + '\foreign.pyd';
    WriteText(Foreign, 'foreign');
    try
      ReconcileSitePackagesTree(Plan, Digest, Attempt, ProofDir, True);
      Check(False, 'Expected rollback refusal with foreign content');
    except
      on E: ETransitionBackup do Check(Pos('preserved', E.Message) > 0, E.Message);
    end;
    Check(ReadText(Foreign) = 'foreign', 'Foreign file was not preserved');
    Check(DeleteFileW(PWideChar(Foreign)), 'Could not remove the injected fixture file');
    ReconcileSitePackagesTree(Plan, Digest, Attempt, ProofDir, True);
    ReconcileSitePackagesTree(Plan, Digest, Attempt, ProofDir, True);
    Check(ReadText(Target + '\old.pyd') = 'historical', 'Historical tree was not restored');
    Stage := Agent + '\.padit-stage-' + Attempt;
    SecureDirectory(Stage);
    WriteText(Stage + '\' + StageName, 'extracted');
    SealExtractedRestoreFile(Plan, Digest, Attempt, BytesSHA256('extracted'), ProofDir, Destination, StageName);
    PublishPreparedRestoreFile(Plan, Digest, Attempt, BytesSHA256('extracted'), ProofDir, Destination);
    Check(ReadText(Destination) = 'extracted', 'Extracted file was not published');
    RollbackRestorePublication(Plan, Digest, Attempt, BytesSHA256('extracted'), ProofDir, Destination);
    Check(not FileExists(Destination), 'Extracted file was not rolled back');
    Check(ReadText(PrivateRoot + '\quarantine\new.pyd') = 'candidate', 'Published tree was not retained');
  finally
    Inventory.Free;
    Backup.Free;
    Plan.Free;
  end;
end;

procedure TestInnoContentRoutes(const Root: UnicodeString; PlanOnly: Boolean = False; UnicodeCandidates: Boolean = False; VerifyPublications: Boolean = False);
const
  Attempt = '{E866DE23-DD77-4738-A217-248016DD04C1}';
  TransitionID = '{8DBCABF8-45AF-408F-B7E7-3B576987B6AC}';
var
  Plan, Inventory, Effect, Proof, Backup: TJSONObject;
  Files, Hashes, RouteIDs: TJSONArray;
  Agent, Nested, Parent, ProofDir, MapPath, OtherMap, Candidate, Stage, Existing, Config, Trust: UnicodeString;
  Digest, PlanDigest, OtherDigest, Hash, Raw, ProofPath: string;
  Map, Writer: THandle;
  ObservedWin32, Attr: DWORD;
  I: Integer;
  RoundTrip: TJSONObject;
  Captured: TJSONArray;
  ParentFound, ChildFound: Boolean;
  First, Second: UnicodeString;

  procedure Step(const Name: string; const Path: UnicodeString);
  begin
    WriteLn('STEP ', Name, ' [', UTF8Encode(Path), ']');
    Flush(Output);
  end;

  procedure FixtureDirectory(const Path: UnicodeString);
  begin
    if PlanOnly then Check(ForceDirectories(Path), 'Cannot create path-only fixture directory')
    else SecureDirectory(Path);
  end;

  procedure Reopen(Prepare: Boolean);
  begin
    Map := OpenInnoContentMap(Plan, Raw, PlanDigest, Attempt, ProofDir, Prepare, MapPath, Digest);
    CloseHandle(Map);
  end;

  procedure RejectMap(const Expected: string);
  begin
    try
      Reopen(False);
      Check(False, 'Expected Inno map refusal');
    except
      on E: ETransitionBackup do
        if Pos(Expected, E.Message) = 0 then raise;
    end;
  end;

  procedure RouteFile(const Relative: string);
  begin
    Files.Add(Relative);
    Hashes.Add(Hash);
    RouteIDs.Add(IntToStr(RouteIDs.Count + 1));
  end;

  procedure Historical(const Path: UnicodeString; Directory: Boolean);
  var
    Entry: TJSONObject;
  begin
    Entry := TJSONObject.Create;
    Entry.Add('source', UTF8Encode(Path));
    Entry.Add('directory', Directory);
    Entry.Add('attributes', 0);
    Entry.Add('sddl', 'O:BAG:BAD:P(A;;FA;;;SY)(A;;FA;;;BA)');
    Backup.Arrays['entries'].Add(Entry);
  end;

  procedure RejectDirectories(Rollback: Boolean; const Expected: string);
  begin
    try
      ReconcileInnoDirectories(Plan, PlanDigest, Attempt, ProofDir, Rollback);
      Check(False, 'Expected directory refusal');
    except
      on E: ETransitionBackup do
        if Pos(Expected, E.Message) = 0 then raise;
    end;
  end;

  procedure MoveFixtureDirectory(const Source, Destination: UnicodeString);
  var
    Handle: THandle;
    Created: TFileTime;
  begin
    Handle := CreateFileW(PWideChar(Source), FILE_READ_ATTRIBUTES, FILE_SHARE_READ, nil, OPEN_EXISTING,
      FILE_FLAG_BACKUP_SEMANTICS, 0);
    if Handle = INVALID_HANDLE_VALUE then RaiseLastOSError;
    try
      Check(GetFileTime(Handle, @Created, nil, nil), 'Cannot read fixture directory creation time');
    finally
      CloseHandle(Handle);
    end;
    Check(MoveFileExW(PWideChar(Source), PWideChar(Destination), 0), 'Cannot move fixture directory');
    Handle := CreateFileW(PWideChar(Destination), FILE_WRITE_ATTRIBUTES, FILE_SHARE_READ, nil, OPEN_EXISTING,
      FILE_FLAG_BACKUP_SEMANTICS, 0);
    if Handle = INVALID_HANDLE_VALUE then RaiseLastOSError;
    try
      Check(SetFileTime(Handle, @Created, nil, nil), 'Cannot restore fixture directory creation time');
    finally
      CloseHandle(Handle);
    end;
  end;

  function Ini(const Section, Key: UnicodeString): UnicodeString;
  var
    Buffer: array[0..1023] of WideChar;
  begin
    GetPrivateProfileStringW(PWideChar(Section), PWideChar(Key), nil, @Buffer[0], Length(Buffer), PWideChar(MapPath));
    Result := UnicodeString(PWideChar(@Buffer[0]));
  end;

begin
  Step('create isolated fixture', Root);
  FixtureDirectory(Root);
  Agent := Root + '\custom-' + UnicodeString(#$6F22);
  FixtureDirectory(Agent);
  FixtureDirectory(Agent + '\lib');
  Parent := Agent + '\new';
  Nested := Parent + '\nested';
  Candidate := Nested + '\addon.dll';
  Existing := Agent + '\historic.dll';
  Config := Root + '\wapt-get.ini';
  Trust := Root + '\packages-trust';
  FixtureDirectory(Trust);
  WriteText(Config, 'historical config');
  WriteText(Existing, 'historical');
  ProofDir := Root + '\proof';
  FixtureDirectory(ProofDir);
  Plan := nil;
  Backup := TJSONObject.Create;
  Inventory := TJSONObject.Create;
  try
    Backup.Add('entries', TJSONArray.Create);
    Historical(Agent, True);
    Historical(Agent + '\lib', True);
    Historical(Existing, False);
    Historical(Config, False);
    Historical(Trust, True);
    Inventory.Add('effects', TJSONArray.Create);
    Effect := TJSONObject.Create;
    Inventory.Arrays['effects'].Add(Effect);
    Effect.Add('section', 'files');
    Effect.Add('mode', 'both');
    Files := TJSONArray.Create;
    Effect.Add('files', Files);
    Hashes := TJSONArray.Create;
    Effect.Add('sha256', Hashes);
    RouteIDs := TJSONArray.Create;
    Effect.Add('routes', RouteIDs);
    Effect.Add('directories', TJSONArray.Create);
    Hash := BytesSHA256('fixture bytes');
    RouteFile('{app}\historic.dll');
    RouteFile('{app}\new\nested\addon.dll');
    RouteFile('{app}\lib\site-packages\pkg\mod.pyd');
    if UnicodeCandidates then
    begin
      First := Nested + '\' + UnicodeString(#$6F22) + '.dll';
      Second := Nested + '\' + UnicodeString(#$5B57) + '.dll';
      RouteFile(UTF8Encode(UnicodeString('{app}\new\nested\') + UnicodeString(#$6F22) + '.dll'));
      RouteFile(UTF8Encode(UnicodeString('{app}\new\nested\') + UnicodeString(#$5B57) + '.dll'));
    end;
    Raw := Inventory.AsJSON;
    Step('build plan with absent implicit parents', Candidate);
    Plan := BuildLocalRestorePlan(Inventory, Backup, ProofDir, Agent, Config, Trust,
      Root + '\cache', Root + '\db.sqlite', Root + '\machine.pem', Root + '\machine.crt', Hash, Hash);
    Plan.Add('transition_id', TransitionID);
    Plan.Add('installer_sha256', BytesSHA256('fixture installer'));
    Plan.Add('inventory_body_sha256', BytesSHA256(Raw));
    PlanDigest := BytesSHA256(Plan.AsJSON);
    RoundTrip := TJSONObject(GetJSON(Plan.AsJSON, True));
    try
      ParentFound := False;
      ChildFound := False;
      for I := 0 to RoundTrip.Arrays['new_directories'].Count - 1 do
      begin
        if UTF8Decode(RoundTrip.Arrays['new_directories'].Strings[I]) = Parent then ParentFound := True;
        if UTF8Decode(RoundTrip.Arrays['new_directories'].Strings[I]) = Nested then ChildFound := True;
      end;
      Check(ParentFound and ChildFound, 'Unicode implicit paths changed in persisted JSON');
      Check(Ord(Agent[Length(Agent)]) = $6F22, 'Fixture custom directory lost U+6F22');
      WriteLn('PASS Unicode U+6F22 paths in persisted JSON');
    finally
      RoundTrip.Free;
    end;
    if UnicodeCandidates then
    begin
      Check(Plan.Objects['candidate_sha256'].Find(UTF8Encode(First)) <> nil, 'Missing U+6F22 candidate');
      Check(Plan.Objects['candidate_sha256'].Find(UTF8Encode(Second)) <> nil, 'Missing U+5B57 candidate');
      ParentFound := False;
      ChildFound := False;
      for I := 0 to Plan.Arrays['installed_candidates'].Count - 1 do
      begin
        if UTF8Decode(Plan.Arrays['installed_candidates'].Strings[I]) = First then ParentFound := True;
        if UTF8Decode(Plan.Arrays['installed_candidates'].Strings[I]) = Second then ChildFound := True;
      end;
      Check(ParentFound and ChildFound, 'Distinct Unicode destinations collided in the plan');
      WriteLn('PASS U+6F22 and U+5B57 remain distinct in plan and proof keys');
      Exit;
    end;
    if PlanOnly then
    begin
      Attr := GetFileAttributesW(PWideChar(Parent));
      ObservedWin32 := Windows.GetLastError;
      Check((Attr = INVALID_FILE_ATTRIBUTES) and (ObservedWin32 = ERROR_FILE_NOT_FOUND),
        'Expected Win32 2 for missing direct parent, got ' + IntToStr(ObservedWin32));
      Attr := GetFileAttributesW(PWideChar(Candidate));
      ObservedWin32 := Windows.GetLastError;
      Check((Attr = INVALID_FILE_ATTRIBUTES) and (ObservedWin32 = ERROR_PATH_NOT_FOUND),
        'Expected Win32 3 for missing ancestor, got ' + IntToStr(ObservedWin32));
      WriteLn('PASS Win32 2 and 3 treated as absence');
      RouteFile('{app}\invalid<name.dll');
      Step('reject invalid destination with a real Win32 error', Agent + '\invalid<name.dll');
      try
        Proof := BuildLocalRestorePlan(Inventory, Backup, ProofDir, Agent, Config, Trust,
          Root + '\cache', Root + '\db.sqlite', Root + '\machine.pem', Root + '\machine.crt', Hash, Hash);
        Proof.Free;
        Check(False, 'Expected invalid destination refusal');
      except
        on E: ETransitionBackup do
        begin
          if (Pos('invalid<name.dll', E.Message) = 0) or (Pos('Win32 123', E.Message) = 0) then raise;
          WriteLn('PASS ', E.Message);
        end;
      end;
      Exit;
    end;
    Step('reject missing map', ProofDir);
    RejectMap('missing');
    Step('prepare and lock map', ProofDir);
    Map := OpenInnoContentMap(Plan, Raw, PlanDigest, Attempt, ProofDir, True, MapPath, Digest);
    try
      Writer := CreateFileW(PWideChar(MapPath), GENERIC_WRITE, FILE_SHARE_READ, nil, OPEN_EXISTING, 0, 0);
      if Writer <> INVALID_HANDLE_VALUE then CloseHandle(Writer);
      Check(Writer = INVALID_HANDLE_VALUE, 'Map was writable during authenticated use');
    finally
      CloseHandle(Map);
    end;
    Step('reopen and read map', MapPath);
    OtherDigest := Digest;
    OtherMap := MapPath;
    Reopen(False);
    Check((OtherDigest = Digest) and (OtherMap = MapPath), 'Routed text changed on reopen');
    Check(Ini('binding', 'plan') = UnicodeString(PlanDigest), 'Map lacks plan binding');
    Check(Ini('destinations', '1') = Agent, 'Replacement is not routed to the custom directory');
    WriteLn('PASS Unicode U+6F22 in wide INI lookup; ACP ', GetACP,
      '; FPC default codepage ', DefaultSystemCodePage);
    Check(Ini('names', '1') = 'historic.dll', 'Replacement basename changed');
    Check(Ini('destinations', '3') = Agent + '\lib\.padit-tree-' + Attempt + '\incoming\pkg',
      'Site-packages route is not private');
    Stage := Ini('destinations', '2') + '\' + Ini('names', '2');
    Check(not DirectoryExists(Parent) and DirectoryExists(ExtractFileDir(Stage)),
      'Preparing the map touched a live destination');
    Step('reject map for another plan', MapPath);
    Plan.Add('fixture_other_plan', True);
    PlanDigest := BytesSHA256(Plan.AsJSON);
    RejectMap('differs');
    Plan.Delete('fixture_other_plan');
    PlanDigest := BytesSHA256(Plan.AsJSON);

    Step('reject foreign parent', Parent);
    Check(CreateDirectoryW(PWideChar(Parent), nil), 'Cannot create foreign fixture directory');
    RejectDirectories(False, 'Foreign');
    Check(DirectoryExists(Parent), 'Foreign fixture directory was removed');
    Step('publish implicit parent and child', Nested);
    Check(RemoveDirectoryW(PWideChar(Parent)), 'Cannot remove injected fixture directory');
    ReconcileInnoDirectories(Plan, PlanDigest, Attempt, ProofDir, False);
    Check(DirectoryExists(Nested), 'Implicit parent or child was not published');
    Step('replay persisted directory proof', Nested);
    ProofPath := UTF8Encode(ProofDir) + '\directory-' + BytesSHA256(UTF8Encode(Nested)) + '.json';
    Proof := TJSONObject(GetJSON(ReadText(UTF8Decode(ProofPath)), True));
    try
      MoveFixtureDirectory(Nested, Agent + '\.padit-dirs-' + Attempt + '\' +
        UTF8Decode(Proof.Strings['stage_name']));
    finally
      Proof.Free;
    end;
    ReconcileInnoDirectories(Plan, PlanDigest, Attempt, ProofDir, False);
    Step('publish and replay staged file', Stage);
    WriteText(Stage, 'fixture bytes');
    ReconcileInnoFiles(Plan, Raw, PlanDigest, Attempt, ProofDir, False);
    ReconcileInnoFiles(Plan, Raw, PlanDigest, Attempt, ProofDir, False);
    Check(ReadText(Candidate) = 'fixture bytes', 'Routed file was not published from the private slot');
    if VerifyPublications then
    begin
      Step('capture final attributed files under the approved map', Candidate);
      Captured := TJSONArray.Create;
      try
        WriteText(Existing, 'fixture bytes');
        ReconcileInnoFiles(Plan, Raw, PlanDigest, Attempt, ProofDir, False, Captured);
        Check((Captured.Count = 1) and (UTF8Decode(Captured.Objects[0].Strings['path']) = Candidate),
          'Durable inventory contains an unexpected route');
        WriteText(Existing, 'changed replacement');
        try
          ReconcileInnoFiles(Plan, Raw, PlanDigest, Attempt, ProofDir, False, Captured);
          Check(False, 'Changed replacement reached durable inventory');
        except
          on E: ETransitionBackup do
            if Pos('replacement differs from inventory', E.Message) = 0 then raise;
        end;
        WriteText(Existing, 'historical');
      finally
        Captured.Free;
      end;
    end;
    ReconcileInnoFiles(Plan, Raw, PlanDigest, Attempt, ProofDir, True);
    Step('reject nonempty directory', Nested);
    WriteText(Nested + '\foreign.txt', 'foreign');
    RejectDirectories(True, 'empty');
    Check(ReadText(Nested + '\foreign.txt') = 'foreign', 'Rollback removed foreign content');
    Check(DeleteFileW(PWideChar(Nested + '\foreign.txt')), 'Cannot remove injected fixture file');
    Step('reject substituted directory', Nested);
    MoveFixtureDirectory(Nested, Root + '\original-dir');
    Check(CreateDirectoryW(PWideChar(Nested), nil), 'Cannot substitute fixture directory');
    RejectDirectories(True, 'Substituted');
    Check(RemoveDirectoryW(PWideChar(Nested)), 'Cannot remove injected substitute');
    Step('roll back directories in reverse order', Nested);
    MoveFixtureDirectory(Root + '\original-dir', Nested);
    ReconcileInnoDirectories(Plan, PlanDigest, Attempt, ProofDir, True);
    ReconcileInnoDirectories(Plan, PlanDigest, Attempt, ProofDir, True);
    Check(not DirectoryExists(Parent) and (ReadText(Existing) = 'historical'), 'Rollback touched historical content');
    Step('reject altered map', MapPath);
    WriteText(MapPath, 'altered');
    RejectMap('differs');
  finally
    Inventory.Free;
    Backup.Free;
    Plan.Free;
  end;
end;


procedure TestInnoUninstallSlot(const Root: UnicodeString);
var
  Paths, Entries: TJSONArray;
  Entry: TJSONObject;
  Agent, Image, Journal, Other: UnicodeString;

  procedure Reject(const Executable: UnicodeString; const Expected: string);
  begin
    try
      RequireHistoricalUninstallSlot(Paths, Agent, Executable, Entries);
      Check(False, 'Expected historical uninstall slot refusal');
    except
      on E: ETransitionBackup do
        if Pos(Expected, E.Message) = 0 then raise;
    end;
  end;

begin
  Agent := Root + '\custom-' + UnicodeString(#$6F22);
  Check(ForceDirectories(Agent), 'Cannot create uninstall fixture');
  Image := Agent + '\unins000.exe';
  Journal := Agent + '\unins000.dat';
  Other := Agent + '\unins001.exe';
  WriteText(Image, 'Not an executable fixture');
  Paths := TJSONArray.Create;
  Entries := TJSONArray.Create;
  try
    Paths.Add(UTF8Encode(Image));
    Entry := TJSONObject.Create;
    Entries.Add(Entry);
    Entry.Add('source', UTF8Encode(Image));
    Entry.Add('sha256', BytesSHA256('Not an executable fixture'));
    Entry := TJSONObject.Create;
    Entries.Add(Entry);
    Entry.Add('source', UTF8Encode(Journal));
    Entry.Add('sha256', BytesSHA256('opaque Inno journal fixture'));
    Reject(Image, 'must both be backed up');
    Paths.Add(UTF8Encode(Journal));
    Reject(Image, 'Missing backed-up');
    WriteText(Journal, 'opaque Inno journal fixture');
    RequireHistoricalUninstallSlot(Paths, Agent, Image, Entries);
    Reject(Root + '\unins000.exe', 'Unexpected historical');
    Reject(Image + ' /SILENT', 'canonical local drive path');
    WriteText(Journal, 'changed');
    Reject(Image, 'changed since backup');
    WriteText(Journal, 'opaque Inno journal fixture');
    WriteText(Other, 'second slot fixture');
    Reject(Image, 'Unexpected live');
    Paths.Add(UTF8Encode(Other));
    Reject(Image, 'Ambiguous historical');
    Paths.Delete(Paths.Count - 1);
    Check(DeleteFileW(PWideChar(Other)), 'Cannot remove isolated second slot');
    RequireHistoricalUninstallSlot(Paths, Agent, Image, Entries);
    try
      Paths.Clear;
      VerifyHistoricalUninstallRegistry(Root, Agent, Paths);
      Check(False, 'Expected missing registry backup refusal');
    except
      on E: ETransitionBackup do
        if Pos('was not backed up', E.Message) = 0 then raise;
    end;
  finally
    Entries.Free;
    Paths.Free;
  end;
end;



procedure TestProductUninstallInventory(const Root: UnicodeString);
const
  TransitionID = '{8DBCABF8-45AF-408F-B7E7-3B576987B6AC}';
  Attempt = '{E866DE23-DD77-4738-A217-248016DD04C1}';
var
  Store, ProofDir, Agent, Target, Absent, SourcePath, Foreign, InventoryPath: UnicodeString;
  Digest, PlanDigest: string;
  Plan, Candidates: TJSONObject;
  Hashes, Entries: TJSONArray;
  Diagnostics: TStringList;
  Source: THandle;
  InventoryBytes: UTF8String;
  ByteIndex: Integer;

  procedure Publish(const Path: UnicodeString);
  begin
    PrepareRestorePublication(Plan, PlanDigest, Attempt, Digest, ProofDir, Path, Source);
    PublishPreparedRestoreFile(Plan, PlanDigest, Attempt, Digest, ProofDir, Path);
    RecordUninstallFile(Plan, PlanDigest, Attempt, Digest, ProofDir, Path, Entries);
  end;

begin
  SecureDirectory(Root);
  Store := Root + '\product';
  ProofDir := Root + '\proof';
  Agent := Root + '\custom-' + UnicodeString(#$6F22);
  SecureDirectory(Store);
  SecureDirectory(ProofDir);
  SecureDirectory(Agent);
  Target := Agent + '\published.dll';
  Absent := Agent + '\removed-by-update.dll';
  Foreign := Agent + '\foreign.dll';
  SourcePath := Root + '\source';
  WriteText(SourcePath, 'published');
  Digest := BytesSHA256('published');
  Source := CreateFileW(PWideChar(SourcePath), GENERIC_READ, FILE_SHARE_READ, nil, OPEN_EXISTING, 0, 0);
  if Source = INVALID_HANDLE_VALUE then RaiseLastOSError;
  Plan := TJSONObject.Create;
  Entries := TJSONArray.Create;
  Diagnostics := TStringList.Create;
  try
    Plan.Add('transition_id', TransitionID);
    Plan.Add('install_dir', UTF8Encode(Agent));
    Plan.Add('installer_sha256', BytesSHA256('fixture installer'));
    Candidates := TJSONObject.Create;
    Plan.Add('candidate_sha256', Candidates);
    Hashes := TJSONArray.Create;
    Hashes.Add(Digest);
    Candidates.Add(UTF8Encode(Target), Hashes);
    Candidates.Add(UTF8Encode(Absent), Hashes.Clone);
    PlanDigest := BytesSHA256(Plan.AsJSON);
    Publish(Target);
    Publish(Absent);
    try
      CleanUninstallInventory(Store, Agent, Diagnostics);
      Check(False, 'Missing inventory was accepted');
    except
      on E: ETransitionBackup do
        if Pos('missing or inaccessible', E.Message) = 0 then raise;
    end;
    PersistUninstallInventory(Store, Agent, '', Entries);
    Check(MoveFileExW(PWideChar(ProofDir), PWideChar(Root + '\offline-transition-proof'), 0),
      'Could not isolate transition proofs');
    Check(DeleteFileW(PWideChar(Absent)), 'Could not simulate removal by classic update');
    WriteText(Foreign, 'foreign');
    Check(CleanUninstallInventory(Store, Agent, Diagnostics), 'Product uninstall failed: ' + Diagnostics.Text);
    Check(not FileExists(Target) and (ReadText(Foreign) = 'foreign'), 'Product uninstall touched foreign data');
    Check(CleanUninstallInventory(Store, Agent, Diagnostics), 'Product uninstall resume failed');
    WriteText(Target, 'replacement');
    Check(not CleanUninstallInventory(Store, Agent, Diagnostics), 'Substitute was accepted');
    Check(ReadText(Target) = 'replacement', 'Product uninstall touched replacement');
    InventoryPath := Store + '\' + UnicodeString(BytesSHA256(UTF8Encode(UnicodeLowerCase(Agent)))) + '.json';
    InventoryBytes := ReadText(InventoryPath);
    ByteIndex := Pos('published.dll', InventoryBytes);
    Check(ByteIndex > 0, 'Fixture inventory has no published path');
    InventoryBytes[ByteIndex] := 'x';
    WriteText(InventoryPath, InventoryBytes);
    try
      CleanUninstallInventory(Store, Agent, Diagnostics);
      Check(False, 'Altered inventory was accepted');
    except
      on E: ETransitionBackup do
        if Pos('digest mismatch', E.Message) = 0 then raise;
    end;
    Check(ReadText(Foreign) = 'foreign', 'Altered inventory touched foreign data');
  finally
    CloseHandle(Source);
    Diagnostics.Free;
    Entries.Free;
    Plan.Free;
  end;
end;


var
  Root, Service: UnicodeString;
  Mode: string;
begin
  try
    Mode := ParamStr(1);
    if Mode = 'service' then RunFixtureService
    else if Mode = 'fixture-delay' then Sleep(1200)
    else if Mode = 'fixture-install' then FixtureInstaller
    else
    begin
      Root := UnicodeString(ParamStr(2));
      Service := UnicodeString(ParamStr(3));
      if Mode = 'n6c2d3-publication' then TestPublication(Root, Service)
      else if Mode = 'n6c2d5b-inventory' then TestProductUninstallInventory(Root)
      else if Mode = 'n6c2d5-uninstall' then TestInnoUninstallSlot(Root)
      else if Mode = 'n6c2d4d-paths' then TestInnoContentRoutes(Root, True)
      else if Mode = 'n6c2d4b-routes' then TestInnoContentRoutes(Root)
      else if Mode = 'n6c2d6a-plan' then TestInnoContentRoutes(Root, True, True)
      else if Mode = 'n6c2d6a-unicode' then TestSitePackagesTree(Root, True)
      else if Mode = 'n6c2d4-tree' then TestSitePackagesTree(Root)
      else if Mode = 'n6c2d-plan' then TestLocalRestorePlan(Root)
{$IFDEF N6C3B_FIXTURE}
      else if Mode = 'n6c3c-failed-outcome' then
      begin
        TestOrchestratorDurability(Root + '\pending-present', False, False);
        TestOrchestratorDurability(Root + '\pending-removed', True, False);
      end
      else if Mode = 'n6c3b-durable' then
      begin
        TestOrchestratorDurability(Root + '\pending-present', False);
        TestOrchestratorDurability(Root + '\pending-removed', True);
      end
{$ENDIF}
      else if Mode = 'n6c3b-publications' then TestInnoContentRoutes(Root, False, False, True)
      else if Mode = 'n6c3b-route-contract' then TestOrchestratorRouteContract
      else if Mode = 'setup-arguments' then TestSetupArguments
      else if (Mode = 'm3a-ok') or (Mode = 'm3a-start-fail') then TestM3AFinalization(Root, Service, Mode = 'm3a-start-fail')
      else if Mode = 'l4-guards' then TestL4Guards
      else if Mode = 'l3-routing' then TestL3Routing
      else if (Mode = 'l3-backup-interrupted') or (Mode = 'l3-pending') or
        (Mode = 'l3-rollback') or (Mode = 'l3-restore-fail') then TestL3Recovery(Root, Service, Mode)
      else if Pos('l2-', Mode) = 1 then TestCutover(Root, Service, 'cutover-' + UnicodeString(Copy(Mode,4,MaxInt)), True)
      else if Pos('cutover-', Mode) = 1 then TestCutover(Root, Service, UnicodeString(Mode))
      else if Mode = 'success' then TestSuccess(Root, Service)
      else if Mode = 'restore' then TestRestore(Root, Service)
      else if Mode = 'restore-failure' then TestRestore(Root, Service, True)
      else if Mode = 'preexisting' then
        ExpectBackupFailure(Root, Service, UnicodeString(Mode), 'previous backup exists', tsPrepared)
      else if (Mode = 'inaccessible') or (Mode = 'busy') then
        ExpectBackupFailure(Root, Service, UnicodeString(Mode), 'inaccessible or still open for writing', tsAborted)
      else if Mode = 'restore-fails' then
        ExpectBackupFailure(Root, Service, UnicodeString(Mode), 'inaccessible or still open for writing', tsRecoveryRequired)
      else if Mode = 'volumes' then
        TestVolumes
      else if Mode = 'interrupted' then TestInterrupted(Root)
      else if Mode = 'space' then
      begin
        MakeHugeSparse(Root + '\agent\huge.sparse');
        ExpectBackupFailure(Root, Service, UnicodeString(Mode), 'Insufficient disk space', tsPrepared);
      end
      else raise Exception.Create('Unknown backup test mode');
      WriteLn('PASS ', Mode);
    end;
  except
    on E: Exception do
    begin
      WriteLn(StdErr, E.ClassName, ': ', E.Message);
      ExitCode := 1;
    end;
  end;
end.
