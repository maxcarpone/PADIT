unit transitionstate;

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Windows, fpjson, transitionstorage, transitionsecurity, transitionbackup, transitionrelay;

type
  TTransitionState = (tsPrecheck, tsPrecheckFailed, tsPrepared,
    tsBackupInProgress, tsBackupVerified, tsInstalling, tsVerifying,
    tsCompleted, tsRollingBack, tsRolledBack, tsRecoveryRequired, tsAborted);

  TLocalResumeAction = (lraPrecheck, lraBackup, lraAbandonBackup, lraInstall,
    lraAwaitConfirmation, lraRollback, lraRecovery);
  TRelayEntryAction = (reaClaim, reaResume, reaCleanup, reaRecovery);

  TFixtureBackupCheckpoint = procedure(const BackupRoot: UnicodeString);
  ETransitionState = class(Exception);
  ETransitionLockTimeout = class(ETransitionState);

  TLocalMetadata = record
    UUID, Hostname, IdentificationMode, SourceURL, SourceVersion,
    InstallDir, ConfigPath, KeyPath, CertificatePath, DatabasePath,
    ServiceState, TargetURL, TargetVersion: UTF8String;
  end;


  TTransitionStore = class
  private
    FRoot: UnicodeString;
    FLock: THandle;
    FIsolated: Boolean;
    FDirectoryPins: TDirectoryPins;
    procedure Log(const MessageText: string);
    function TryLog(const MessageText: string): Boolean;
    function InstallerPending: Boolean;
    function PrepareRemoteOperation(Data: TJSONObject; const ReceiptPath: UnicodeString;
      ConfirmInventory: Boolean): UnicodeString;
    function ProcessApprovedConfirmation(ConfirmInventory: Boolean): Boolean;
    function FinishConfirmedTransition: Boolean;
    procedure PersistApprovedReceipt(Data, Attempt: TJSONObject; const ReceiptPath: UnicodeString;
      ConfirmInventory: Boolean);
    function CommitVerifiedActivation: Boolean;
    procedure RequireStagedRelayImage;
    function InstallApprovedPayload(Timeout: DWORD;
      const RestoreScope, InstalledFiles: TBackupPaths): Boolean;
    function AbandonInterruptedBackup(const ServiceName: UnicodeString; FixtureProcess: THandle = 0): Boolean;
    function RestoreSettledTransition(const RestoreScope, InstalledFiles: TBackupPaths;
      const IsolatedService: UnicodeString): Boolean;
    function Load(const Path: UnicodeString = ''): TJSONObject;
    function HistoricalSnapshotDigest: string;
    procedure CheckClaimedRelayPrecheck(Data: TJSONObject);
    procedure CheckRelayInactivity(Data: TJSONObject);
    procedure Save(Data: TJSONObject);
    procedure EnsureLocalRestorePlan(const PackagesDir: UnicodeString);
    function ReadLocalRestorePlan(Data: TJSONObject): TJSONObject;
    procedure RequireInstallableRestorePlan;
    procedure RecordInstallerOutcome(Success: Boolean);
    function FinishSettledInstaller: Boolean;
    procedure CommitSettledInstaller(Rollback: Boolean);
    procedure CompleteLocalVerification;
    function CommitState(Next: TTransitionState; const Diagnostic: string = '';
      const BackupDigest: string = ''; InitialServiceState: DWORD = 0;
      const InventoryDigest: string = ''): Boolean;
  public
    constructor Create(const Root: UnicodeString = ''; LockWaitMS: DWORD = 0);
    destructor Destroy; override;
{$IFDEF N6C3B_FIXTURE}
    procedure FixtureRecordInstallerOutcome(Success: Boolean);
    function FixtureCommitSettledInstaller: Boolean;
{$ENDIF}
    // On return, state.json is committed. False reports a journal write failure only.
    function Initialize: Boolean;
    function ReadState: TTransitionState;
    // Same result as Initialize. Before recording ABORTED, the orchestrator must
    // restore normal operation of the historical agent if necessary.
    function Advance(Next: TTransitionState): Boolean;
    // Policy must come from trusted configuration, never the transition package.
    function ResumeClaimedOrchestration(const TransitionID: string; Timeout: DWORD;
      RequestRollback: Boolean): Boolean;
    function RunLocalOrchestrator(Timeout: DWORD; const RestoreScope, InstalledFiles: TBackupPaths;
      RequestRollback: Boolean = False): Boolean;
    function ResumeFixtureRecovery(const Service: UnicodeString;
      const RestoreScope, InstalledFiles: TBackupPaths; RequestRollback: Boolean = False;
      FixtureProcess: THandle = 0): Boolean;
    function RunFixtureOrchestrator(const Service, Scenario, InstallerHash: string; Timeout: DWORD;
      const Metadata: TLocalMetadata; const RestoreScope, InstalledFiles: TBackupPaths;
      RejectPrecheck: Boolean = False; AfterBackup: TFixtureBackupCheckpoint = nil): Boolean;
    function RunFullPrecheck(const Policy: TTransitionSignerPolicy): Boolean;
    {$IFDEF M4A_FIXTURE}
    function PrepareFixtureRemoteOperation: UnicodeString;
    {$ENDIF}
    function ConsumeFixtureRemoteReceipt: Boolean;
    function FinishFixtureActivation(const Service: UnicodeString; Port: Integer): Boolean;
    function ConfirmFixture(const Service: UnicodeString; const ServerURL, UUID, Version,
      ExpectedDigest, ReceivedDigest: string): Boolean;
    // No CLI invokes backup in 2C.1. Isolated execution accepts only a
    // dedicated fixture service, never the installed historical WAPTService.
    function RunBackup(const IsolatedService: UnicodeString = ''): Boolean;
    function RunFixtureCutover(const Service, Scenario: UnicodeString; const InstallerHash: string;
      Timeout: DWORD; const RestoreScope, InstalledFiles: TBackupPaths;
      AfterBackup: TFixtureBackupCheckpoint = nil): Boolean;
    // The orchestrator supplies trusted roots and the exact additions recorded by the installer.
    function RunRollback(const RestoreScope, InstalledFiles: TBackupPaths;
      const IsolatedService: UnicodeString = ''): Boolean;
    // Persist local results without advancing. Only the future orchestrator may
    // enter PREPARED after all local, network and cryptographic checks pass.
    function RecordLocalMetadata(const Metadata: TLocalMetadata): Boolean;
    procedure StageHistoricalSnapshot(const Snapshot: UTF8String);
    procedure RecordAuthenticatedPayload(const ManifestDigest: string);
    procedure RecordFixturePayload(const Snapshot, ManifestDigest: UTF8String);
    procedure ResumePreparedRelay(const TransitionID: string; FixtureScheduler: TRelayScheduler = nil;
      FixtureIdle: TProcedure = nil);
    function ProgramPreparedRelay(const TransitionID: string; FixtureScheduler: TRelayScheduler = nil;
      FixtureAtStartup: Boolean = False): string;
    function ProgramHistoricalRelay(FixtureScheduler: TRelayScheduler = nil;
      FixtureAtStartup: Boolean = False; const ExpectedID: string = ''): string;
    function VerifyHistoricalRelay(const TransitionID: string;
      FixtureScheduler: TRelayScheduler = nil; FixtureIdle: TProcedure = nil;
      FirstClaimOnly: Boolean = False): TRelayEntryAction;
    function PrepareAuthenticatedPayload(const SourceDir: UnicodeString;
      const Snapshot, ManifestDigest: UTF8String): string;
    procedure ReopenPreparation(const TransitionID: string);
    procedure AbandonPreparation(const TransitionID: string; FixtureScheduler: TRelayScheduler = nil);
    procedure PrepareFixtureHandoff(const SourceDir: UnicodeString; const Snapshot, ManifestDigest: UTF8String);
    // The fixture owns the returned exclusive admission handle until it finishes.
    function AcquireFixtureHandoff(Producer: THandle; const Database: UnicodeString; Timeout: DWORD): THandle;
    function HasBackup: Boolean;
    procedure RecordPrecheckFailure(const Diagnostic: string);
    property RootDirectory: UnicodeString read FRoot;
  end;

function ClassifyLocalResume(State: TTransitionState; InstallPending, RequestRollback: Boolean): TLocalResumeAction;
function ClassifyRelayEntry(State: TTransitionState; Claimed, InstallPending: Boolean): TRelayEntryAction;
function CanAdvance(Current, Next: TTransitionState): Boolean;

function IsSafeServerURL(const Value: string): Boolean;

implementation

uses
  Classes, DateUtils, URIParser, jsonparser, jsonscanner, IniFiles, transitionprecheck,
  transitionrestore, transitionbackupwindows, transitioninstall, transitionhandoff;

const
  SchemaVersion = 1;
  MaxStateBytes = 65536;
  MOVEFILE_WRITE_THROUGH = $00000008; // Win32 flag absent from FPC 3.2.2.
  StateNames: array[TTransitionState] of string = (
    'PRECHECK', 'PRECHECK_FAILED', 'PREPARED', 'BACKUP_IN_PROGRESS',
    'BACKUP_VERIFIED', 'INSTALLING', 'VERIFYING', 'COMPLETED',
    'ROLLING_BACK', 'ROLLED_BACK', 'RECOVERY_REQUIRED', 'ABORTED');
  Successors: array[TTransitionState] of set of TTransitionState = (
    [tsPrecheckFailed, tsPrepared, tsRecoveryRequired],                         // PRECHECK
    [],                                                     // PRECHECK_FAILED
    [tsBackupInProgress, tsAborted, tsRecoveryRequired],                        // PREPARED
    [tsBackupVerified, tsRecoveryRequired, tsAborted],      // BACKUP_IN_PROGRESS
    [tsInstalling, tsAborted, tsRecoveryRequired],          // BACKUP_VERIFIED
    [tsVerifying, tsRollingBack, tsRecoveryRequired],       // INSTALLING
    [tsCompleted, tsRollingBack, tsRecoveryRequired],       // VERIFYING
    [],                                                     // COMPLETED
    [tsRolledBack, tsRecoveryRequired],                     // ROLLING_BACK
    [],                                                     // ROLLED_BACK
    [],                                                     // RECOVERY_REQUIRED
    []);                                                    // ABORTED

function ClassifyLocalResume(State: TTransitionState; InstallPending, RequestRollback: Boolean): TLocalResumeAction;
begin
  if InstallPending then Exit(lraRecovery);
  if RequestRollback and (State in [tsPrecheck, tsPrepared, tsBackupVerified]) then
    raise ETransitionState.Create('No installation to roll back in this state');
  case State of
    tsPrecheck: Result := lraPrecheck;
    tsPrepared: Result := lraBackup;
    tsBackupInProgress: Result := lraAbandonBackup;
    tsBackupVerified: Result := lraInstall;
    tsInstalling, tsRecoveryRequired: Result := lraRecovery;
    tsVerifying:
      if RequestRollback then Result := lraRollback
      else Result := lraAwaitConfirmation;
    tsRollingBack: Result := lraRollback;
  else
    raise ETransitionState.Create('State is not eligible for local resume');
  end;
end;

function ClassifyRelayEntry(State: TTransitionState; Claimed, InstallPending: Boolean): TRelayEntryAction;
begin
  case State of
    tsRecoveryRequired: Exit(reaRecovery);
    tsPrecheckFailed, tsCompleted, tsRolledBack, tsAborted:
      begin
        if InstallPending then
          raise ETransitionState.Create('Terminal state conflicts with an uncertain installer outcome');
        Exit(reaCleanup);
      end;
    tsInstalling: Exit(reaRecovery);
  end;
  if InstallPending then Exit(reaRecovery);
  if Claimed then Exit(reaResume);
  if State = tsPrecheck then Exit(reaClaim);
  raise ETransitionState.Create('Historical relay claim is missing from advanced state');
end;

function CanAdvance(Current, Next: TTransitionState): Boolean;
begin
  Result := Next in Successors[Current];
end;

function IsFailure(State: TTransitionState): Boolean;
begin
  Result := State in [tsPrecheckFailed, tsRecoveryRequired];
end;

function ParseState(const Name: string): TTransitionState;
begin
  for Result := Low(TTransitionState) to High(TTransitionState) do
    if Name = StateNames[Result] then
      Exit;
  raise ETransitionState.Create('Unknown transition state');
end;

function UtcNow: string;
var
  Time: TSystemTime;
begin
  GetSystemTime(Time);
  Result := DateToISO8601(SystemTimeToDateTime(Time), True);
end;

function IsUtc(const Value: string): Boolean;
var
  Time: TDateTime;
begin
  Result := (Length(Value) = 24) and TryISO8601ToDate(Value, Time, True) and
    (DateToISO8601(Time, True) = Value);
end;

function IsRemoteConfirmationUtc(const Value: string): Boolean;
begin
  if (Length(Value) = 20) and (Value[20] = 'Z') then
    Result := IsUtc(Copy(Value, 1, 19) + '.000Z')
  else Result := IsUtc(Value);
end;

function NewId: string;
var
  Id: TGUID;
begin
  if CreateGUID(Id) <> 0 then
    raise ETransitionState.Create('Could not create a transition identifier');
  Result := GUIDToString(Id);
end;

function Field(Data: TJSONObject; const Name: string; Kind: TJSONType): TJSONData;
begin
  Result := Data.Find(Name);
  if (Result = nil) or (Result.JSONType <> Kind) then
    raise ETransitionState.Create('Missing or invalid field: ' + Name);
end;

function EmptyFields(const Names: array of string): TJSONObject;
var
  Name: string;
begin
  Result := TJSONObject.Create;
  for Name in Names do
    Result.Add(Name);
end;

function IsSafeServerURL(const Value: string): Boolean;
var
  URL: TURI;
  C: Char;
begin
  Result := False;
  if not ((Pos('http://', Value) = 1) or (Pos('https://', Value) = 1)) then Exit;
  for C in Value do
    if not (C in ['a'..'z', 'A'..'Z', '0'..'9', '-', '.', '_', '~', '/', ':', '[', ']']) then Exit;
  URL := ParseURI(Value, False);
  Result := (URL.Host <> '') and (URL.Username = '') and (URL.Password = '');
end;

procedure ValidateMetadata(Data: TJSONObject; const Names: array of string;
  AllowStrings: Boolean; RequiredCount: Integer);
var
  Value: TJSONData;
  Name: string;
  I, Found: Integer;
  C: Char;
begin
  Found := 0;
  for I := 0 to High(Names) do
  begin
    Name := Names[I];
    Value := Data.Find(Name);
    if Value = nil then
    begin
      if I < RequiredCount then
        raise ETransitionState.Create('Missing state metadata field: ' + Name);
      Continue;
    end;
    Inc(Found);
    if Value.JSONType = jtNull then Continue;
    if not AllowStrings or (Value.JSONType <> jtString) or
       (Value.AsString = '') or (Length(Value.AsString) > 4096) then
      raise ETransitionState.Create('Invalid state metadata field: ' + Name);
    for C in Value.AsString do
      if C < #32 then
        raise ETransitionState.Create('Invalid state metadata field: ' + Name);
    if (Name = 'url') and not IsSafeServerURL(Value.AsString) then
      raise ETransitionState.Create('Unsafe server URL in state metadata');
  end;
  if Data.Count <> Found then
    raise ETransitionState.Create('Unexpected fields in state metadata');
end;

procedure AddMetadata(Data: TJSONObject; const M: TLocalMetadata);
begin
  with Data.Objects['host'] do
  begin
    Strings['uuid'] := M.UUID;
    Strings['hostname'] := M.Hostname;
    Strings['identification_mode'] := M.IdentificationMode;
  end;
  with Data.Objects['source'] do
  begin
    Strings['url'] := M.SourceURL;
    Strings['agent_version'] := M.SourceVersion;
    Strings['install_dir'] := M.InstallDir;
    Strings['config_path'] := M.ConfigPath;
    Strings['key_path'] := M.KeyPath;
    Strings['certificate_path'] := M.CertificatePath;
    Strings['db_path'] := M.DatabasePath;
    Strings['service_state'] := M.ServiceState;
  end;
  with Data.Objects['target'] do
  begin
    Strings['url'] := M.TargetURL;
    Strings['agent_version'] := M.TargetVersion;
  end;
end;

function IsConfirmationDigest(const Value: string): Boolean;
var
  C: AnsiChar;
begin
  if Length(Value) <> 64 then Exit(False);
  for C in Value do
    if not (C in ['0'..'9', 'a'..'f']) then Exit(False);
  Result := True;
end;

procedure Validate(Data: TJSONObject);
var
  Current, Previous: TTransitionState;
  CreatedAt, UpdatedAt, Identifier: string;
  Id: TGUID;
  Backup, Confirmation, Enrollment, Remote: TJSONObject;
  Nonce: string;
  EnrollmentExpiry: Int64;
begin
  if Field(Data, 'schema_version', jtNumber).AsJSON <> IntToStr(SchemaVersion) then
    raise ETransitionState.Create('Unsupported state schema version');

  Identifier := Field(Data, 'transition_id', jtString).AsString;
  if not TryStringToGUID(Identifier, Id) or (GUIDToString(Id) <> Identifier) then
    raise ETransitionState.Create('Invalid transition identifier');
  Current := ParseState(Field(Data, 'state', jtString).AsString);
  if Data.Find('payload_sha256') <> nil then
    if not IsConfirmationDigest(Field(Data, 'payload_sha256', jtString).AsString) then
      raise ETransitionState.Create('Invalid approved payload manifest digest');
  if Data.Find('historical_sha256') <> nil then
    if (Data.Find('payload_sha256') = nil) or
      not IsConfirmationDigest(Field(Data, 'historical_sha256', jtString).AsString) then
      raise ETransitionState.Create('Invalid approved historical snapshot digest');
  if Data.Find('preparation_archiving') <> nil then
    if (Current <> tsPrecheck) or (Data.Find('enrollment') <> nil) or
      ((Data.Find('historical_sha256') = nil) <> (Data.Find('relay_claimed') = nil)) or
      not Field(Data, 'preparation_archiving', jtBoolean).AsBoolean then
      raise ETransitionState.Create('Invalid preparation archival intent');
  if Data.Find('relay_claimed') <> nil then
    if (Data.Find('payload_sha256') = nil) or not Field(Data, 'relay_claimed', jtBoolean).AsBoolean then
      raise ETransitionState.Create('Invalid historical relay claim');
  if Data.Find('enrollment') <> nil then
  begin
    Enrollment := TJSONObject(Field(Data, 'enrollment', jtObject));
    if (Field(Enrollment, 'status', jtString).AsString = 'pending') or (Enrollment.Strings['status'] = 'expired') then
    begin
      if Enrollment.Count <> 1 then raise ETransitionState.Create('Invalid pending enrollment');
    end
    else if (Field(Enrollment, 'status', jtString).AsString <> 'provisional') or
      (Enrollment.Count <> 2) or
      not TryStrToInt64(Field(Enrollment, 'expires_at', jtNumber).AsJSON, EnrollmentExpiry) or
      (EnrollmentExpiry <= 0) then
      raise ETransitionState.Create('Invalid persisted provisional enrollment');
  end;
  if Data.Find('remote_confirmation') <> nil then
  begin
    if (Data.Find('enrollment', jtObject) = nil) or
       (Data.Objects['enrollment'].Strings['status'] <> 'provisional') then
      raise ETransitionState.Create('Remote confirmation requires provisional enrollment');
    Remote := TJSONObject(Field(Data, 'remote_confirmation', jtObject));
    if (Field(Remote, 'status', jtString).AsString = 'pending') or (Remote.Strings['status'] = 'expired') then
    begin
      if Remote.Count <> 1 then raise ETransitionState.Create('Invalid pending remote confirmation');
    end
    else
    begin
      Nonce := Field(Remote, 'nonce', jtString).AsString;
      if (Remote.Count <> 5) or (Remote.Strings['status'] <> 'verified') or
         not IsConfirmationDigest(Nonce + Nonce) or
         not IsConfirmationDigest(Field(Remote, 'host_info_sha256', jtString).AsString) or
         not IsConfirmationDigest(Field(Remote, 'wapt_status_sha256', jtString).AsString) or
         not IsRemoteConfirmationUtc(Field(Remote, 'confirmed_at', jtString).AsString) then
        raise ETransitionState.Create('Invalid persisted remote inventory confirmation');
    end;
  end;
  if (Data.Find('restore_plan_sha256') <> nil) and
    (not IsConfirmationDigest(Field(Data, 'restore_plan_sha256', jtString).AsString) or
     (Data.Find('payload_sha256') = nil) or
     (Data.Objects['backup'].Find('sha256', jtString) = nil)) then
    raise ETransitionState.Create('Invalid persisted restoration plan digest');
  if (Data.Find('installer_success_plan') <> nil) and
    ((Data.Find('restore_plan_sha256') = nil) or
     (Field(Data, 'installer_success_plan', jtString).AsString <> Data.Strings['restore_plan_sha256']) or
     not (Current in [tsInstalling, tsVerifying, tsRollingBack, tsRolledBack, tsCompleted, tsRecoveryRequired])) then
    raise ETransitionState.Create('Invalid durable installer outcome');
  if (Data.Find('installer_failure_plan') <> nil) and
    ((Data.Find('installer_success_plan') <> nil) or (Data.Find('restore_plan_sha256') = nil) or
     (Field(Data, 'installer_failure_plan', jtString).AsString <> Data.Strings['restore_plan_sha256']) or
     not (Current in [tsInstalling, tsRollingBack, tsRolledBack, tsRecoveryRequired])) then
    raise ETransitionState.Create('Invalid durable failed installer outcome');
  if (Data.Find('local_install_verified') <> nil) and
    ((Data.Find('installer_success_plan') = nil) or
     (Field(Data, 'local_install_verified', jtString).AsString <> Data.Strings['installer_success_plan'])) then
    raise ETransitionState.Create('Invalid durable local installation verification');
  if Data.Count <> 11 + Ord(Data.Find('installer_failure_plan') <> nil) + Ord(Data.Find('local_install_verified') <> nil) + Ord(Data.Find('installer_success_plan') <> nil) + Ord(Data.Find('restore_plan_sha256') <> nil) + Ord(Current = tsCompleted) + Ord(Data.Find('payload_sha256') <> nil) +
    Ord(Data.Find('relay_claimed') <> nil) + Ord(Data.Find('enrollment') <> nil) + Ord(Data.Find('remote_confirmation') <> nil) +
    Ord(Data.Find('historical_sha256') <> nil) + Ord(Data.Find('preparation_archiving') <> nil) then
    raise ETransitionState.Create('Unexpected fields in state document');
  if Current = tsCompleted then
  begin
    Confirmation := TJSONObject(Field(Data, 'confirmation', jtObject));
    if (Confirmation.Count <> 2) or not IsConfirmationDigest(Field(Confirmation, 'inventory_sha256', jtString).AsString)
      or not IsUtc(Field(Confirmation, 'confirmed_at', jtString).AsString) then
      raise ETransitionState.Create('Invalid migration confirmation');
  end;
  if Current = tsPrecheck then
    Field(Data, 'previous_state', jtNull)
  else
  begin
    Previous := ParseState(Field(Data, 'previous_state', jtString).AsString);
    if not CanAdvance(Previous, Current) then
      raise ETransitionState.Create('Invalid previous state');
  end;
  CreatedAt := Field(Data, 'created_at', jtString).AsString;
  UpdatedAt := Field(Data, 'updated_at', jtString).AsString;
  if not IsUtc(CreatedAt) or not IsUtc(UpdatedAt) or (UpdatedAt < CreatedAt) then
    raise ETransitionState.Create('Invalid state timestamps');
  ValidateMetadata(TJSONObject(Field(Data, 'host', jtObject)),
    ['uuid', 'hostname', 'identification_mode'], True, 3);
  ValidateMetadata(TJSONObject(Field(Data, 'source', jtObject)),
    ['url', 'agent_version', 'install_dir', 'config_path', 'key_path',
     'certificate_path', 'db_path', 'service_state'], True, 3);
  ValidateMetadata(TJSONObject(Field(Data, 'target', jtObject)),
    ['url', 'agent_version'], True, 2);
  Backup := TJSONObject(Field(Data, 'backup', jtObject));
  if Backup.Find('service_initial_state') <> nil then
  begin
    Identifier := Field(Backup, 'service_initial_state', jtNumber).AsJSON;
    if (Identifier <> IntToStr(SERVICE_RUNNING)) and (Identifier <> IntToStr(SERVICE_STOPPED)) then
      raise ETransitionState.Create('Invalid initial backup service state');
  end
  else if (Current = tsBackupInProgress) or
    ((Current <> tsPrecheck) and (Previous = tsBackupInProgress)) then
    raise ETransitionState.Create('Missing initial backup service state');
  if Backup.Find('sha256') = nil then
  begin
    Field(Backup, 'verified', jtNull);
    if (Backup.Count <> 2 + Ord(Backup.Find('service_initial_state') <> nil)) then
      raise ETransitionState.Create('Invalid pending backup reference');
    Field(Backup, 'manifest', jtNull);
    if Current in [tsBackupVerified, tsInstalling, tsVerifying, tsCompleted, tsRollingBack, tsRolledBack] then
      raise ETransitionState.Create('Verified backup reference is required');
  end
  else if (Backup.Count <> 3 + Ord(Backup.Find('service_initial_state') <> nil)) or not Field(Backup, 'verified', jtBoolean).AsBoolean or
    (Field(Backup, 'manifest', jtString).AsString <> 'backup/manifest.json') or
    (Length(Field(Backup, 'sha256', jtString).AsString) <> 64) then
    raise ETransitionState.Create('Invalid verified backup reference');
  if (Current in [tsPrecheckFailed, tsRecoveryRequired]) or
    ((Current = tsAborted) and (Data.Strings['previous_state'] = 'BACKUP_IN_PROGRESS')) then
  begin
    Identifier := Field(Data, 'last_error', jtString).AsString;
    if (Identifier = '') or (Length(Identifier) > 512) or
       (Pos(#0, Identifier) > 0) or (Pos(#10, Identifier) > 0) or
       (Pos(#13, Identifier) > 0) then
      raise ETransitionState.Create('Invalid transition diagnostic');
  end
  else
    Field(Data, 'last_error', jtNull);
end;

constructor TTransitionStore.Create(const Root: UnicodeString; LockWaitMS: DWORD);
var
  Started: QWord;
  Elapsed: QWord;
  ErrorCode: DWORD;
begin
  inherited Create;
  FLock := INVALID_HANDLE_VALUE;
  if LockWaitMS > 60000 then raise ETransitionState.Create('Invalid bounded transition lock wait');
  FIsolated := Root <> '';
  FRoot := SecureTransitionRoot(Root, FDirectoryPins);
  Started := GetTickCount64;
  repeat
    FLock := OpenStorageFile(FRoot + 'transition.lock', GENERIC_WRITE, 0, OPEN_ALWAYS);
    if FLock <> INVALID_HANDLE_VALUE then Break;
    ErrorCode := GetLastError;
    if ErrorCode <> ERROR_SHARING_VIOLATION then RaiseLastOSError(ErrorCode);
    if LockWaitMS = 0 then raise ETransitionState.Create('Another process holds the transition lock');
    Elapsed := GetTickCount64 - Started;
    if Elapsed >= LockWaitMS then
      raise ETransitionLockTimeout.Create('Historical relay lock wait expired; launch outcome remains uncertain');
    if LockWaitMS - Elapsed < 100 then Sleep(DWORD(LockWaitMS - Elapsed))
    else Sleep(100);
  until False;
  SecureDirectory(FRoot + 'logs');
  SecureDirectory(FRoot + 'backup');
  SecureDirectory(FRoot + 'staging');
  CheckStorageTree(FRoot + 'logs');
  CheckStorageTree(FRoot + 'backup');
  CheckStorageTree(FRoot + 'staging');
end;

function TTransitionStore.HasBackup: Boolean;
begin
  Result := DirectoryHasEntries(FRoot + 'backup');
end;

procedure TTransitionStore.RecordPrecheckFailure(const Diagnostic: string);
begin
  CommitState(tsPrecheckFailed, Diagnostic);
end;

destructor TTransitionStore.Destroy;
var
  I: Integer;
begin
  if FLock <> INVALID_HANDLE_VALUE then
    CloseHandle(FLock);
  for I := High(FDirectoryPins) downto Low(FDirectoryPins) do
    CloseHandle(FDirectoryPins[I]);
  inherited Destroy;
end;

procedure TTransitionStore.Log(const MessageText: string);
var
  Handle: THandle;
  Stream: THandleStream;
  Line: UTF8String;
begin
  Handle := OpenStorageFile(FRoot + 'logs\transition.log', FILE_APPEND_DATA,
    FILE_SHARE_READ, OPEN_ALWAYS);
  if Handle = INVALID_HANDLE_VALUE then
    RaiseLastOSError;
  try
    Stream := THandleStream.Create(Handle);
    try
      Line := UTF8Encode(UnicodeString(UtcNow + ' ' + MessageText + LineEnding));
      Stream.WriteBuffer(Line[1], Length(Line));
    finally
      Stream.Free;
    end;
  finally
    CloseHandle(Handle);
  end;
end;

function TTransitionStore.TryLog(const MessageText: string): Boolean;
begin
  try
    Log(MessageText);
    Result := True;
  except
    // A journal failure must neither mask an exception nor undo a commit.
    Result := False;
  end;
end;

function TTransitionStore.Load(const Path: UnicodeString): TJSONObject;
var
  Handle: THandle;
  ErrorCode: DWORD;
  Stream: THandleStream;
  Parser: TJSONParser;
  Data: TJSONData;
  Payload: UTF8String;
  StatePath: UnicodeString;
begin
  Result := nil;
  StatePath := Path;
  if StatePath = '' then StatePath := FRoot + 'state.json';
  Handle := OpenStorageFile(StatePath, GENERIC_READ,
    FILE_SHARE_READ, OPEN_EXISTING);
  if Handle = INVALID_HANDLE_VALUE then
  begin
    ErrorCode := GetLastError;
    if ErrorCode = ERROR_FILE_NOT_FOUND then
      Exit;
    RaiseLastOSError(ErrorCode);
  end;
  try
    Stream := THandleStream.Create(Handle);
    try
      if (Stream.Size <= 0) or (Stream.Size > MaxStateBytes) then
        raise ETransitionState.Create('Invalid state document size');
      Payload := '';
      SetLength(Payload, Stream.Size);
      Stream.ReadBuffer(Payload[1], Length(Payload));
      if Pos(#0, Payload) <> 0 then
        raise ETransitionState.Create('Invalid state JSON');
      Parser := TJSONParser.Create(Payload, [joUTF8, joStrict]);
      try
        try
          Data := Parser.Parse;
        except
          on E: EParserError do
            raise ETransitionState.Create('Invalid state JSON');
          on E: EJSON do
            raise ETransitionState.Create('Invalid state JSON');
        end;
        try
          if not (Data is TJSONObject) then
            raise ETransitionState.Create('State JSON must be an object');
          Validate(TJSONObject(Data));
          Result := TJSONObject(Data);
          Data := nil;
        finally
          Data.Free;
        end;
      finally
        Parser.Free;
      end;
    finally
      Stream.Free;
    end;
  finally
    CloseHandle(Handle);
  end;
end;

procedure TTransitionStore.Save(Data: TJSONObject);
var
  TempName: UnicodeString;
  Payload: UTF8String;
  Handle: THandle;
  Stream: THandleStream;
begin
  Validate(Data);
  Payload := Data.FormatJSON + LineEnding;
  TempName := FRoot + 'state-' + UnicodeString(NewId) + '.tmp';
  Handle := OpenStorageFile(TempName, GENERIC_WRITE, 0, CREATE_NEW);
  if Handle = INVALID_HANDLE_VALUE then
    RaiseLastOSError;
  try
    try
      Stream := THandleStream.Create(Handle);
      try
        Stream.WriteBuffer(Payload[1], Length(Payload));
        if not FlushFileBuffers(Handle) then
          RaiseLastOSError;
      finally
        Stream.Free;
      end;
    finally
      CloseHandle(Handle);
    end;
    // Same-directory rename, with no cross-volume copy fallback.
    if not MoveFileExW(PWideChar(TempName), PWideChar(FRoot + 'state.json'),
      MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) then
      RaiseLastOSError;
  except
    DeleteFileW(PWideChar(TempName));
    raise;
  end;
end;

function TTransitionStore.Initialize: Boolean;
var
  Data: TJSONObject;
  Stamp: string;
begin
  try
    Data := Load;
    try
      if Data <> nil then
        raise ETransitionState.Create('A transition state already exists');
      Stamp := UtcNow;
      Data := TJSONObject.Create;
      Data.Add('schema_version', SchemaVersion);
      Data.Add('transition_id', NewId);
      Data.Add('state', StateNames[tsPrecheck]);
      Data.Add('previous_state');
      Data.Add('created_at', Stamp);
      Data.Add('updated_at', Stamp);
      Data.Add('host', EmptyFields(['uuid', 'hostname', 'identification_mode']));
      Data.Add('source', EmptyFields(['url', 'agent_version', 'install_dir']));
      Data.Add('target', EmptyFields(['url', 'agent_version']));
      Data.Add('backup', EmptyFields(['verified', 'manifest']));
      Data.Add('last_error');
      Save(Data);
    finally
      Data.Free;
    end;
  except
    on E: Exception do
    begin
      TryLog('ERROR Initialize: ' + E.Message);
      raise;
    end;
  end;
  Result := TryLog('STATE PRECHECK');
end;

function TTransitionStore.ReadState: TTransitionState;
var
  Data: TJSONObject;
begin
  try
    Data := Load;
    try
      if Data = nil then
        raise ETransitionState.Create('No transition state exists');
      Result := ParseState(Data.Strings['state']);
    finally
      Data.Free;
    end;
  except
    on E: Exception do
    begin
      TryLog('ERROR Read: ' + E.Message);
      raise;
    end;
  end;
end;

procedure TTransitionStore.StageHistoricalSnapshot(const Snapshot: UTF8String);
var
  Handle: THandle;
  Stream: THandleStream;
  Path: UnicodeString;
begin
  if ReadState <> tsPrecheck then
    raise ETransitionState.Create('A pending PRECHECK state is required');
  if (Length(Snapshot) = 0) or (Length(Snapshot) > MaxStateBytes) then
    raise ETransitionState.Create('Invalid historical snapshot size');
  Path := FRoot + 'staging\historical.json';
  // Only native code writes the staging file, using the protected store.
  Handle := OpenStorageFile(Path, GENERIC_WRITE, 0, CREATE_NEW);
  if Handle = INVALID_HANDLE_VALUE then RaiseLastOSError;
  try
    try
      Stream := THandleStream.Create(Handle);
      try
        Stream.WriteBuffer(Snapshot[1], Length(Snapshot));
        if not FlushFileBuffers(Handle) then RaiseLastOSError;
      finally
        Stream.Free;
      end;
    finally
      CloseHandle(Handle);
    end;
  except
    DeleteFileW(PWideChar(Path));
    raise;
  end;
end;

procedure TTransitionStore.RequireStagedRelayImage;
var
  Image: UnicodeString;
  Size: DWORD;
begin
  SetLength(Image, 32768);
  Size := GetModuleFileNameW(0, PWideChar(Image), Length(Image));
  if (Size = 0) or (Size >= DWORD(Length(Image))) then RaiseLastOSError;
  SetLength(Image, Size);
  if not UnicodeSameText(Image, FRoot + 'staging\payload\patchs\wapttransition.exe') then
    raise ETransitionState.Create('Historical relay must run from protected staging');
end;

procedure TTransitionStore.RecordAuthenticatedPayload(const ManifestDigest: string);
var
  Data: TJSONObject;
  Locks: TPayloadLocks;
begin
  if FIsolated then raise ETransitionState.Create('Real relay is unavailable in fixture storage');
  if not IsConfirmationDigest(ManifestDigest) then
    raise ETransitionState.Create('Invalid approved manifest digest');
  RequireStagedRelayImage;
  LockVerifiedPayload(FRoot + 'staging\payload', ManifestDigest, Locks);
  try
    Initialize;
    Data := Load;
    try
      Data.Add('payload_sha256', ManifestDigest);
      Save(Data);
    finally
      Data.Free;
    end;
  finally
    ReleasePayload(Locks);
  end;
end;

procedure TTransitionStore.RecordFixturePayload(const Snapshot, ManifestDigest: UTF8String);
var
  Data: TJSONObject;
begin
  if not FIsolated then raise ETransitionState.Create('Fixture record requires isolated storage');
  CheckStagedPayload(FRoot + 'staging\payload', ManifestDigest);
  Initialize;
  StageHistoricalSnapshot(Snapshot);
  Data := Load;
  try
    Data.Add('payload_sha256', ManifestDigest);
    Save(Data);
  finally
    Data.Free;
  end;
end;

procedure TTransitionStore.CheckClaimedRelayPrecheck(Data: TJSONObject);
begin
  if (Data.Strings['state'] <> StateNames[tsPrecheck]) or
    (Data.Find('relay_claimed') = nil) or (Data.Find('historical_sha256', jtString) = nil) or
    (Data.Find('enrollment') <> nil) or (Data.Find('remote_confirmation') <> nil) or
    (Data.Objects['backup'].Find('service_initial_state') <> nil) or
    (Data.Objects['backup'].Find('sha256') <> nil) or HasBackup or InstallerPending then
    raise ETransitionState.Create('Claimed relay cannot be resolved in the current state');
end;

procedure TTransitionStore.CheckRelayInactivity(Data: TJSONObject);
var
  Snapshot: THandle;
  Path: UnicodeString;
begin
  Path := FRoot + 'staging\historical.json';
  Snapshot := OpenStorageFile(Path, GENERIC_READ, FILE_SHARE_READ, OPEN_EXISTING);
  if Snapshot = INVALID_HANDLE_VALUE then
    raise ETransitionState.Create('Protected historical snapshot is unavailable');
  try
    if (Data.Find('historical_sha256', jtString) = nil) or
      (FileSHA256(Snapshot) <> Data.Strings['historical_sha256']) then
      raise ETransitionState.Create('Protected historical snapshot SHA256 mismatch');
    try
      VerifyHistoricalPreparationIdle(ReadDocument(Path), 15 * 60 * 1000);
      TryLog('PRECHECK historical preparation ended and WAPT is idle');
    except
      on E: Exception do
      begin
        TryLog('ERROR historical preparation inactivity: ' + E.Message);
        raise;
      end;
    end;
  finally
    CloseHandle(Snapshot);
  end;
end;

procedure TTransitionStore.ResumePreparedRelay(const TransitionID: string; FixtureScheduler: TRelayScheduler;
  FixtureIdle: TProcedure);
var
  Data: TJSONObject;
  Locks: TPayloadLocks;
begin
  if (FIsolated <> Assigned(FixtureScheduler)) or (Assigned(FixtureIdle) and not FIsolated) then
    raise ETransitionState.Create('Relay resumption fixture requires isolated storage');
  Data := Load;
  try
    if (Data <> nil) and (Data.Strings['transition_id'] = TransitionID) and
      (Data.Find('relay_claimed') <> nil) then
    begin
      CheckClaimedRelayPrecheck(Data);
      if Data.Find('preparation_archiving') <> nil then
        raise ETransitionState.Create('Preparation archival is in progress');
      CheckSettledRelay(FixtureScheduler, FRoot, UnicodeString(TransitionID), False, False);
      if FIsolated then
      begin
        CheckStagedPayload(FRoot + 'staging\payload', Data.Strings['payload_sha256']);
        if HistoricalSnapshotDigest <> Data.Strings['historical_sha256'] then
          raise ETransitionState.Create('Protected historical snapshot SHA256 mismatch');
        if Assigned(FixtureIdle) then FixtureIdle();
      end
      else
      begin
        RequireStagedRelayImage;
        LockVerifiedPayload(FRoot + 'staging\payload', Data.Strings['payload_sha256'], Locks);
        try
          CheckRelayInactivity(Data);
        finally
          ReleasePayload(Locks);
        end;
      end;
      Exit;
    end;
    ReopenPreparation(TransitionID);
    if FIsolated then ProgramManagedRelay(FixtureScheduler, FRoot, UnicodeString(TransitionID), False, True)
    else ScheduleHistoricalRelay(FRoot, UnicodeString(TransitionID), Data.Strings['payload_sha256'], True);
  finally
    Data.Free;
  end;
end;

function TTransitionStore.ProgramPreparedRelay(const TransitionID: string;
  FixtureScheduler: TRelayScheduler; FixtureAtStartup: Boolean): string;
begin
  if TransitionID = '' then raise ETransitionState.Create('Transition identifier is required');
  Result := ProgramHistoricalRelay(FixtureScheduler, FixtureAtStartup, TransitionID);
end;

function TTransitionStore.ProgramHistoricalRelay(FixtureScheduler: TRelayScheduler;
  FixtureAtStartup: Boolean; const ExpectedID: string): string;
var
  Data: TJSONObject;
begin
  if FIsolated <> Assigned(FixtureScheduler) then
    raise ETransitionState.Create('Fixture scheduler requires isolated storage');
  Data := Load;
  try
    if (Data = nil) or (ParseState(Data.Strings['state']) <> tsPrecheck) or
      (Data.Find('payload_sha256', jtString) = nil) or (Data.Find('preparation_archiving') <> nil) then
      raise ETransitionState.Create('No fully staged historical relay');
    if (Data.Find('relay_claimed') <> nil) or InstallerPending then
      raise ETransitionState.Create('Historical relay is already claimed or installation is uncertain');
    try
      Result := Data.Strings['transition_id'];
      if ExpectedID <> '' then ReopenPreparation(ExpectedID)
      else if not FIsolated then ReopenPreparation(Result);
      if FIsolated then
      begin
        CheckStagedPayload(FRoot + 'staging\payload', Data.Strings['payload_sha256']);
        EnsureRelay(FixtureScheduler, FRoot, UnicodeString(Result), FixtureAtStartup);
      end
      else
        ScheduleHistoricalRelay(FRoot, UnicodeString(Result), Data.Strings['payload_sha256']);
    except
      on E: Exception do
      begin
        TryLog('ERROR historical relay programming: ' + E.Message);
        raise;
      end;
    end;
  finally
    Data.Free;
  end;
end;

function TTransitionStore.VerifyHistoricalRelay(const TransitionID: string;
  FixtureScheduler: TRelayScheduler; FixtureIdle: TProcedure; FirstClaimOnly: Boolean): TRelayEntryAction;
var
  Data: TJSONObject;
  Locks: TPayloadLocks;
  Current: TTransitionState;
  Action: TRelayEntryAction;
begin
  if (FIsolated <> Assigned(FixtureScheduler)) or (Assigned(FixtureIdle) and not FIsolated) then
    raise ETransitionState.Create('Fixture scheduler requires isolated storage');
  Data := Load;
  try
    if (Data = nil) or (Data.Strings['transition_id'] <> TransitionID) or
      (Data.Find('preparation_archiving') <> nil) then
      raise ETransitionState.Create('No matching historical relay to verify');
    if FIsolated then
      CheckStagedPayload(FRoot + 'staging\payload', Data.Get('payload_sha256', ''))
    else
    begin
      RequireStagedRelayImage;
      if (Data.Strings['state'] = StateNames[tsPrecheck]) and (Data.Find('relay_claimed') = nil) and
        not InstallerPending then ReopenPreparation(TransitionID);
      LockVerifiedPayload(FRoot + 'staging\payload', Data.Get('payload_sha256', ''), Locks);
    end;
    try
      Current := ParseState(Data.Strings['state']);
      if FirstClaimOnly and (Data.Find('relay_claimed') <> nil) and
        not (Current in [tsPrecheckFailed, tsCompleted, tsRolledBack, tsAborted]) then Exit(reaResume);
      Action := ClassifyRelayEntry(Current, Data.Find('relay_claimed') <> nil, InstallerPending);
      if Action = reaClaim then
      begin
        Data.Add('relay_claimed', True);
        Save(Data);
        TryLog('Historical relay trigger claimed');
      end;
      if (Action = reaRecovery) and (Current <> tsRecoveryRequired) then
        CommitState(tsRecoveryRequired, 'Historical relay interrupted in a phase requiring recovery');
      try
        // A consumed task remains registered but disabled while its transition is unfinished.
        if FIsolated then RetireRelay(FixtureScheduler, FRoot, UnicodeString(TransitionID), Action = reaCleanup)
        else RetireHistoricalRelay(FRoot, UnicodeString(TransitionID), Action = reaCleanup);
      except
        on E: Exception do
        begin
          TryLog('ERROR historical relay task cleanup: ' + E.Message);
          raise;
        end;
      end;
      if Action = reaRecovery then
        raise ETransitionState.Create('Historical relay requires recovery; disabled task and data preserved');
      if (Action in [reaClaim, reaResume]) and (Current = tsPrecheck) then
      begin
        if not FIsolated then CheckRelayInactivity(Data)
        else if Assigned(FixtureIdle) then FixtureIdle();
      end;
      Result := Action;
      if Action = reaCleanup then TryLog('Historical relay task removed')
      else if Action = reaResume then TryLog('Historical relay already claimed; verified without taking control again')
      else TryLog('Historical relay payload verified and trigger disabled');
    finally
      if not FIsolated then ReleasePayload(Locks);
    end;
  finally
    Data.Free;
  end;
end;

function TTransitionStore.PrepareAuthenticatedPayload(const SourceDir: UnicodeString;
  const Snapshot, ManifestDigest: UTF8String): string;
var
  Existing: TJSONObject;
  Parsed: TJSONData;
  Payload, Image: UnicodeString;
  ImageLength: DWORD;
  Locks: TPayloadLocks;
begin
  if not IsConfirmationDigest(ManifestDigest) then
    raise ETransitionState.Create('Invalid approved manifest digest');
  if (Length(Snapshot) = 0) or (Length(Snapshot) > MaxStateBytes) then
    raise ETransitionState.Create('Invalid historical snapshot size');
  if not FIsolated then
  begin
    Parsed := GetJSON(Snapshot);
    try
      if not (Parsed is TJSONObject) or
        (TJSONObject(Parsed).Find('schema_version', jtNumber) = nil) or
        (TJSONObject(Parsed).Find('schema_version').AsJSON <> '1') then
        raise ETransitionState.Create('Invalid historical snapshot format');
    finally
      Parsed.Free;
    end;
    SetLength(Image, 32768);
    ImageLength := GetModuleFileNameW(0, PWideChar(Image), Length(Image));
    if (ImageLength = 0) or (ImageLength >= DWORD(Length(Image))) then RaiseLastOSError;
    SetLength(Image, ImageLength);
    if not UnicodeSameText(Image, IncludeTrailingPathDelimiter(SourceDir) + 'patchs\wapttransition.exe') then
      raise ETransitionState.Create('Preparation must use the authenticated package engine');
  end;
  Existing := Load;
  try
    if Existing <> nil then
    begin
      if (Existing.Strings['state'] = StateNames[tsPrecheck]) and
        (Existing.Find('historical_sha256') = nil) then
        raise ETransitionState.Create('Interrupted preparation preserved; inspection required');
      raise ETransitionState.Create('A transition state already exists; preparation refused');
    end;
  finally
    Existing.Free;
  end;
  if DirectoryHasEntries(FRoot + 'staging') or HasBackup then
    raise ETransitionState.Create('Existing staging or backup data prevents preparation');
  // Persist the transition ID before copying. The final digest is the commit
  // marker and is never written until staging and the snapshot are complete.
  Initialize;
  Payload := FRoot + 'staging\payload';
  try
    StagePayload(SourceDir, Payload, ManifestDigest);
    if FIsolated then CheckStagedPayload(Payload, ManifestDigest)
    else LockVerifiedPayload(Payload, ManifestDigest, Locks);
    try
      if not FIsolated and (Locks[PayloadSetupLock] = INVALID_HANDLE_VALUE) then
        raise ETransitionState.Create('Authenticated preparation requires the signed setup.py');
      StageHistoricalSnapshot(Snapshot);
      Existing := Load;
      try
        Existing.Add('payload_sha256', ManifestDigest);
        Existing.Add('historical_sha256', HistoricalSnapshotDigest);
        Save(Existing);
        Result := Existing.Strings['transition_id'];
      finally
        Existing.Free;
      end;
    finally
      if not FIsolated then ReleasePayload(Locks);
    end;
  except
    on E: Exception do
    begin
      TryLog('ERROR protected preparation interrupted or incomplete');
      raise;
    end;
  end;
  TryLog('PRECHECK Authenticated payload and historical snapshot prepared');
end;

function TTransitionStore.HistoricalSnapshotDigest: string;
var
  Handle: THandle;
begin
  Handle := OpenStorageFile(FRoot + 'staging\historical.json', GENERIC_READ, FILE_SHARE_READ, OPEN_EXISTING);
  if Handle = INVALID_HANDLE_VALUE then
    raise ETransitionState.Create('Protected historical snapshot is unavailable');
  try
    Result := FileSHA256(Handle);
  finally
    CloseHandle(Handle);
  end;
end;

procedure TTransitionStore.ReopenPreparation(const TransitionID: string);
var
  Data: TJSONObject;
  ManifestDigest: string;
  Locks: TPayloadLocks;
begin
  Data := Load;
  try
    if (Data = nil) or (Data.Strings['transition_id'] <> TransitionID) or
      (Data.Strings['state'] <> StateNames[tsPrecheck]) or
      (Data.Find('preparation_archiving') <> nil) or (Data.Find('relay_claimed') <> nil) or
      InstallerPending or HasBackup then
      raise ETransitionState.Create('No matching unopened PRECHECK preparation');
    ManifestDigest := Data.Get('payload_sha256', '');
    if (ManifestDigest = '') or (Data.Find('historical_sha256') = nil) then
      raise ETransitionState.Create('Preparation lacks approved payload or historical snapshot digest');
    if HistoricalSnapshotDigest <> Data.Strings['historical_sha256'] then
      raise ETransitionState.Create('Protected historical snapshot SHA256 mismatch');
    if FIsolated then CheckStagedPayload(FRoot + 'staging\payload', ManifestDigest)
    else
    begin
      LockVerifiedPayload(FRoot + 'staging\payload', ManifestDigest, Locks);
      ReleasePayload(Locks);
    end;
  finally
    Data.Free;
  end;
end;

procedure TTransitionStore.AbandonPreparation(const TransitionID: string;
  FixtureScheduler: TRelayScheduler);
var
  Data: TJSONObject;
  Id: TGUID;
  ArchiveRoot, Archive: UnicodeString;

  procedure MoveWithoutReplacement(const Source, Destination: UnicodeString);
  begin
    if not MoveFileExW(PWideChar(Source), PWideChar(Destination), MOVEFILE_WRITE_THROUGH) then
      RaiseLastOSError;
  end;

  procedure ArchiveDirectory(const Name: UnicodeString);
  var
    Source, Destination: UnicodeString;
  begin
    Source := FRoot + Name;
    Destination := Archive + Name;
    CheckStorageTree(Source);
    if DirectoryExists(Destination) then
    begin
      // The store constructor recreates a moved directory on reopen.
      if DirectoryHasEntries(Source) then
        raise ETransitionState.Create('Archival has conflicting source and destination directories');
    end
    else
      MoveWithoutReplacement(Source, Destination);
    CheckStorageTree(Destination);
  end;

begin
  if FIsolated <> Assigned(FixtureScheduler) then
    raise ETransitionState.Create('Preparation archive fixture requires isolated storage');
  if not TryStringToGUID(TransitionID, Id) or (GUIDToString(Id) <> TransitionID) then
    raise ETransitionState.Create('Invalid preparation identifier');
  ArchiveRoot := FRoot + 'archive';
  Archive := IncludeTrailingPathDelimiter(ArchiveRoot) + UnicodeString(TransitionID) + '\';
  Data := Load;
  try
    if (Data = nil) and DirectoryExists(Archive) then
    begin
      // An interruption after the last rename may only have lost the reply.
      CheckStorageTree(ExcludeTrailingPathDelimiter(Archive));
      Data := Load(Archive + 'state.json');
      if (Data <> nil) and (Data.Strings['transition_id'] = TransitionID) and
        (Data.Find('preparation_archiving') <> nil) then
      begin
        CheckStorageTree(Archive + 'staging');
        CheckStorageTree(Archive + 'logs');
        Exit;
      end;
      raise ETransitionState.Create('Cannot verify completed preparation archive');
    end;
    if (Data = nil) or (Data.Strings['transition_id'] <> TransitionID) then
      raise ETransitionState.Create('No preparation matches the identifier');
    if (Data.Strings['state'] <> StateNames[tsPrecheck]) or
      ((Data.Find('historical_sha256') = nil) <> (Data.Find('relay_claimed') = nil)) or
      (Data.Find('remote_confirmation') <> nil) or
      (Data.Find('enrollment') <> nil) or (Data.Objects['backup'].Find('service_initial_state') <> nil) or
      (Data.Objects['backup'].Find('sha256') <> nil) or HasBackup or InstallerPending then
      raise ETransitionState.Create('Preparation cannot be abandoned in the current state');
    if Data.Find('relay_claimed') <> nil then
    begin
      CheckClaimedRelayPrecheck(Data);
      if Data.Find('preparation_archiving') = nil then
        CheckSettledRelay(FixtureScheduler, FRoot, UnicodeString(TransitionID), False, False)
      else if not DirectoryExists(Archive + 'staging') then
        CheckSettledRelay(FixtureScheduler, FRoot, UnicodeString(TransitionID), True, True)
      else if FIsolated then RequireAbsentRelay(FixtureScheduler, FRoot, UnicodeString(TransitionID))
      else RequireAbsentHistoricalRelay(FRoot, UnicodeString(TransitionID));
    end
    else if FIsolated then RequireAbsentRelay(FixtureScheduler, FRoot, UnicodeString(TransitionID))
    else RequireAbsentHistoricalRelay(FRoot, UnicodeString(TransitionID));

    SecureDirectory(ArchiveRoot);
    if Data.Find('preparation_archiving') = nil then
    begin
      if GetFileAttributesW(PWideChar(ExcludeTrailingPathDelimiter(Archive))) <> INVALID_FILE_ATTRIBUTES then
        raise ETransitionState.Create('Preparation archive already exists');
      Data.Add('preparation_archiving', True);
      Save(Data);
    end;
    SecureDirectory(ExcludeTrailingPathDelimiter(Archive));
    CheckStorageTree(ExcludeTrailingPathDelimiter(Archive));
    if (Data.Find('relay_claimed') <> nil) and not DirectoryExists(Archive + 'staging') then
      CheckSettledRelay(FixtureScheduler, FRoot, UnicodeString(TransitionID), True, True);
    ArchiveDirectory('staging');
    ArchiveDirectory('logs');
    SecureDirectory(FRoot + 'staging');
    SecureDirectory(FRoot + 'logs');
    // Verify both archived trees before moving the active state. This final
    // same-volume rename frees the active slot and never overwrites an archive.
    MoveWithoutReplacement(FRoot + 'state.json', Archive + 'state.json');
  finally
    Data.Free;
  end;
end;

procedure TTransitionStore.PrepareFixtureHandoff(const SourceDir: UnicodeString;
  const Snapshot, ManifestDigest: UTF8String);
begin
  if not FIsolated then raise ETransitionState.Create('Handoff is restricted to isolated fixtures');
  PrepareAuthenticatedPayload(SourceDir, Snapshot, ManifestDigest);
end;

function TTransitionStore.AcquireFixtureHandoff(Producer: THandle;
  const Database: UnicodeString; Timeout: DWORD): THandle;
var
  Data: TJSONObject;
  Ready: THandle;
begin
  if not FIsolated then raise ETransitionState.Create('Handoff is restricted to isolated fixtures');
  Data := Load;
  try
    if (Data = nil) or (ParseState(Data.Strings['state']) <> tsPrecheck) or
      (Data.Find('payload_sha256', jtString) = nil) then
      raise ETransitionState.Create('No fully staged fixture handoff');
    WaitForProducer(Producer, Timeout);
    Result := OpenStorageFile(FRoot + 'staging\fixture-admission.lock', GENERIC_WRITE, 0, OPEN_ALWAYS);
    if Result = INVALID_HANDLE_VALUE then
      raise ETransitionState.Create('Fixture task admission is busy');
    try
      CheckStagedPayload(FRoot + 'staging\payload', Data.Strings['payload_sha256']);
      VerifyBackupDatabase(Database);
      Ready := OpenStorageFile(FRoot + 'staging\fixture-handoff.ready', GENERIC_WRITE, 0, CREATE_NEW);
      if Ready = INVALID_HANDLE_VALUE then raise ETransitionState.Create('Fixture handoff already taken or cannot persist');
      try
        if not FlushFileBuffers(Ready) then RaiseLastOSError;
      finally
        CloseHandle(Ready);
      end;
      TryLog('PRECHECK Isolated handoff accepted');
    except
      CloseHandle(Result);
      raise;
    end;
  finally
    Data.Free;
  end;
end;

function TTransitionStore.RecordLocalMetadata(const Metadata: TLocalMetadata): Boolean;
var
  Data: TJSONObject;
  Stamp: string;
begin
  Data := Load;
  try
    if (Data = nil) or (ParseState(Data.Strings['state']) <> tsPrecheck) then
      raise ETransitionState.Create('A pending PRECHECK state is required');
    AddMetadata(Data, Metadata);
    Stamp := UtcNow;
    if Stamp > Data.Strings['updated_at'] then
      Data.Strings['updated_at'] := Stamp;
    Save(Data);
  finally
    Data.Free;
  end;
  Result := TryLog('PRECHECK Local checks passed');
end;

function TTransitionStore.InstallerPending: Boolean;
begin
  Result := GetFileAttributesW(PWideChar(FRoot + 'staging\installer.pending')) <> INVALID_FILE_ATTRIBUTES;
  if not Result then Result := GetLastError <> ERROR_FILE_NOT_FOUND;
end;

procedure RequireRemoteRollbackAllowed(Data: TJSONObject);
begin
  if (Data.Find('enrollment', jtObject) <> nil) and
     (Data.Objects['enrollment'].Strings['status'] = 'pending') then
    raise ETransitionState.Create('Provisional enrollment outcome is unknown; rollback blocked');
  if (Data.Find('remote_confirmation', jtObject) <> nil) and
    (Data.Objects['remote_confirmation'].Strings['status'] <> 'expired') then
    raise ETransitionState.Create('Remote confirmation is pending or verified; rollback blocked');
end;

function TTransitionStore.ReadLocalRestorePlan(Data: TJSONObject): TJSONObject;
var
  Payload: UnicodeString;
  Info, Component: TJSONObject;
  Handle: THandle;
  Stream: THandleStream;
  Approved, BackupDigest, PlanDigest: string;
  Raw, InventoryBody: RawByteString;
begin
  Approved := Field(Data, 'payload_sha256', jtString).AsString;
  BackupDigest := Field(Data.Objects['backup'], 'sha256', jtString).AsString;
  PlanDigest := Field(Data, 'restore_plan_sha256', jtString).AsString;
  Payload := FRoot + 'staging\payload';
  InventoryBody := RequireApprovedAgentInventory(Payload, Approved);
  Info := TJSONObject(GetJSON(ReadDocument(Payload + '\transition.json'), True));
  try
    Component := Info.Objects['components_sha256'];
    Handle := OpenStorageFile(FRoot + 'staging\restore-plan.json', GENERIC_READ, FILE_SHARE_READ, OPEN_EXISTING);
    if Handle = INVALID_HANDLE_VALUE then
      raise ETransitionState.Create('Approved local restoration plan is missing');
    try
      Stream := THandleStream.Create(Handle);
      try
        if (Stream.Size <= 0) or (Stream.Size > 4 * 1024 * 1024) then
          raise ETransitionState.Create('Invalid local restoration plan size');
        Stream.Position := 0;
        SetLength(Raw, Stream.Size);
        Stream.ReadBuffer(Raw[1], Length(Raw));
      finally
        Stream.Free;
      end;
    finally
      CloseHandle(Handle);
    end;
    Result := VerifyLocalRestorePlan(Raw, PlanDigest, Data.Strings['transition_id'], Approved,
      Component.Strings['agent-inventory.json'], Info.Strings['agent_sha256'], BackupDigest,
      UTF8Decode(Data.Objects['source'].Strings['install_dir']), BytesSHA256(InventoryBody));
  finally
    Info.Free;
  end;
end;

procedure TTransitionStore.EnsureLocalRestorePlan(const PackagesDir: UnicodeString);
var
  Data, Source, Inventory, Manifest, Backup, Plan, Previous: TJSONObject;
  Payload, TempName, PlanPath, ConfigPath, InstallDir: UnicodeString;
  Approved, BackupDigest, PlanDigest: string;
  Raw: UTF8String;
  InventoryBody: RawByteString;
  Handle: THandle;
  Stream: THandleStream;
begin
  if FIsolated then raise ETransitionState.Create('Approved plan requires authenticated production storage');
  Data := Load;
  Inventory := nil;
  Manifest := nil;
  Backup := nil;
  Plan := nil;
  try
    if (Data = nil) or (Data.Strings['state'] <> StateNames[tsBackupVerified]) or InstallerPending then
      raise ETransitionState.Create('Local restoration plan requires a settled verified backup');
    Approved := Field(Data, 'payload_sha256', jtString).AsString;
    BackupDigest := Field(Data.Objects['backup'], 'sha256', jtString).AsString;
    Payload := FRoot + 'staging\payload';
    InventoryBody := RequireApprovedAgentInventory(Payload, Approved);
    Inventory := TJSONObject(GetJSON(InventoryBody, True));
    Manifest := TJSONObject(GetJSON(ReadDocument(Payload + '\transition.json'), True));
    Backup := LoadVerifiedBackup(FRoot + 'backup', Data.Strings['transition_id'], BackupDigest);
    Source := Data.Objects['source'];
    InstallDir := UTF8Decode(Source.Strings['install_dir']);
    ConfigPath := UTF8Decode(Source.Strings['config_path']);
    Plan := BuildLocalRestorePlan(Inventory, Backup, ExcludeTrailingPathDelimiter(FRoot), InstallDir,
      ConfigPath, PackagesDir, IncludeTrailingPathDelimiter(ExtractFileDir(ConfigPath)) + 'cache',
      UTF8Decode(Source.Strings['db_path']), UTF8Decode(Source.Strings['key_path']),
      UTF8Decode(Source.Strings['certificate_path']),
      Manifest.Objects['components_sha256'].Strings['certificates/https.pem'],
      Manifest.Objects['components_sha256'].Strings['certificates/packages.pem']);
    Plan.Add('schema_version', 1);
    Plan.Add('transition_id', Data.Strings['transition_id']);
    Plan.Add('manifest_sha256', Approved);
    Plan.Add('backup_sha256', BackupDigest);
    Plan.Add('inventory_sha256', Manifest.Objects['components_sha256'].Strings['agent-inventory.json']);
    Plan.Add('inventory_body_sha256', BytesSHA256(InventoryBody));
    Plan.Add('installer_sha256', Manifest.Strings['agent_sha256']);
    Raw := Plan.AsJSON;
    if Length(Raw) > 4 * 1024 * 1024 then
      raise ETransitionState.Create('Local restoration plan is too large');
    PlanDigest := BytesSHA256(Raw);
    if Data.Find('restore_plan_sha256') <> nil then
    begin
      Previous := ReadLocalRestorePlan(Data);
      try
        if Data.Strings['restore_plan_sha256'] <> PlanDigest then
          raise ETransitionState.Create('Destinations changed since the approved restoration plan');
      finally
        Previous.Free;
      end;
      Exit;
    end;
    PlanPath := FRoot + 'staging\restore-plan.json';
    Handle := OpenStorageFile(PlanPath, GENERIC_READ, FILE_SHARE_READ, OPEN_EXISTING);
    if Handle <> INVALID_HANDLE_VALUE then
    begin
      // A restart after the rename may only have lost the state binding.
      try
        if FileSHA256(Handle) <> PlanDigest then
          raise ETransitionState.Create('Existing unbound restoration plan differs from verified inputs');
      finally
        CloseHandle(Handle);
      end;
    end
    else
    begin
      if GetLastError <> ERROR_FILE_NOT_FOUND then RaiseLastOSError;
      TempName := PlanPath + '.' + UnicodeString(NewId) + '.tmp';
      Handle := OpenStorageFile(TempName, GENERIC_WRITE, 0, CREATE_NEW);
      if Handle = INVALID_HANDLE_VALUE then RaiseLastOSError;
      try
        try
          Stream := THandleStream.Create(Handle);
          try
            Stream.WriteBuffer(Raw[1], Length(Raw));
            if not FlushFileBuffers(Handle) then RaiseLastOSError;
          finally
            Stream.Free;
          end;
        finally
          CloseHandle(Handle);
        end;
        if not MoveFileExW(PWideChar(TempName), PWideChar(PlanPath), MOVEFILE_WRITE_THROUGH) then RaiseLastOSError;
      except
        DeleteFileW(PWideChar(TempName));
        raise;
      end;
    end;
    Data.Add('restore_plan_sha256', PlanDigest);
    Save(Data);
  finally
    Plan.Free;
    Backup.Free;
    Manifest.Free;
    Inventory.Free;
    Data.Free;
  end;
end;

procedure TTransitionStore.RequireInstallableRestorePlan;
var
  Data, Plan, Backup: TJSONObject;
begin
  Data := Load;
  try
    if Data = nil then raise ETransitionState.Create('Approved local restoration plan is missing');
    Plan := ReadLocalRestorePlan(Data);
    try
      Backup := LoadVerifiedBackup(FRoot + 'backup', Data.Strings['transition_id'],
        Field(Data.Objects['backup'], 'sha256', jtString).AsString);
      try
        RequireHistoricalUninstallSlot(Plan.Arrays['historical_uninstall'],
          UTF8Decode(Plan.Strings['install_dir']),
          VerifyHistoricalUninstallRegistry(FRoot + 'backup', UTF8Decode(Plan.Strings['install_dir']),
            Backup.Arrays['entries']), Backup.Arrays['entries']);
      finally
        Backup.Free;
      end;
      // Until an authenticated installer-write receipt is qualified, prospective
      // additions cannot be guaranteed removable after a failed installation.
      if (Plan.Arrays['installed_candidates'].Count <> 0) or
        (Plan.Arrays['new_directories'].Count <> 0) then
        raise ETransitionInstall.Create('Installation requires qualified attribution of new installer outputs');
    finally
      Plan.Free;
    end;
  finally
    Data.Free;
  end;
end;

function TTransitionStore.Advance(Next: TTransitionState): Boolean;
var
  Data: TJSONObject;
  Digest: string;
begin
  if (Next = tsRollingBack) and (InstallerPending or
    ((not FIsolated) and (ReadState = tsInstalling))) then
    raise ETransitionState.Create('Installer outcome remains uncertain; rollback blocked');
  if Next = tsRollingBack then
  begin
    Data := Load;
    try
      if Data <> nil then RequireRemoteRollbackAllowed(Data);
    finally
      Data.Free;
    end;
  end;
  if Next = tsPrepared then
    raise ETransitionState.Create('PREPARED requires successful full prechecks');
  if Next = tsCompleted then
    raise ETransitionState.Create('COMPLETED requires confirmation from the target server');
  if Next = tsRolledBack then
    raise ETransitionState.Create('ROLLED_BACK requires a fully verified restoration');
  if Next in [tsBackupInProgress, tsBackupVerified] then
    raise ETransitionState.Create('Backup states require the protected backup workflow');
  if (Next = tsAborted) and (ReadState in [tsBackupInProgress, tsBackupVerified]) then
    raise ETransitionState.Create('Restore normal agent operation before recording ABORTED');
  if Next = tsInstalling then
  begin
    try
      Data := Load;
      try
        if (Data = nil) or (ParseState(Data.Strings['state']) <> tsBackupVerified) then
          raise ETransitionState.Create('Forbidden transition: installation requires a verified backup');
        Digest := VerifyBackup(FRoot + 'backup', Data.Strings['transition_id']);
        if Digest <> Data.Objects['backup'].Strings['sha256'] then
          raise ETransitionState.Create('Verified backup manifest no longer matches state');
        if not FIsolated then RequireInstallableRestorePlan;
      finally
        Data.Free;
      end;
    except
      on E: Exception do
      begin
        TryLog('ERROR Advance: ' + E.Message);
        raise;
      end;
    end;
  end;
  Result := CommitState(Next);
end;

function TTransitionStore.RunBackup(const IsolatedService: UnicodeString): Boolean;
var
  Data: TJSONObject;
  Source: TJSONObject;
  ConfigLines, Shortcuts: TStringList;
  Ini: TMemIniFile;
  Roots: TBackupPaths;
  InstallDir, ConfigPath, WorkingDir, DB, Cache, Path, Service: UnicodeString;
  TransitionID, Digest, Diagnostic, ApprovedDigest: string;
  Locks: TPayloadLocks;
  InitialServiceState: DWORD;
  HistoricalService: TWindowsHistoricalService;
  PayloadSize: QWord;
  FailureState: TTransitionState;
  Port: Integer;
  I: Integer;
  StartedJournal, FinishedJournal: Boolean;

  procedure IncludeConfigured(const Name: string);
  begin
    if Ini.ValueExists('global', Name) then
      AddBackupSource(Roots, ResolvePath(UTF8Decode(Ini.ReadString('global', Name, '')), WorkingDir));
  end;

begin
  if FIsolated then
  begin
    if Pos('PADIT_BackupTest_', IsolatedService) <> 1 then
      raise ETransitionState.Create('Isolated backup requires a dedicated test service');
    Service := IsolatedService;
  end
  else
  begin
    if IsolatedService <> '' then raise ETransitionState.Create('Unexpected isolated service override');
    Service := 'WAPTService';
  end;
  Data := Load;
  try
    if (Data = nil) or (ParseState(Data.Strings['state']) <> tsPrepared) then
      raise ETransitionState.Create('Backup requires PREPARED');
    if HasBackup then raise ETransitionBackup.Create('A previous backup exists and will be preserved');
    TransitionID := Data.Strings['transition_id'];
    ApprovedDigest := Data.Get('payload_sha256', '');
    Source := Data.Objects['source'];
    InstallDir := UTF8Decode(Field(Source, 'install_dir', jtString).AsString);
    ConfigPath := UTF8Decode(Field(Source, 'config_path', jtString).AsString);
    DB := UTF8Decode(Field(Source, 'db_path', jtString).AsString);
    WorkingDir := InstallDir;
    if not FIsolated and RegistryValue('SYSTEM\CurrentControlSet\Services\WAPTService\Parameters',
      'AppDirectory', 0, Path) and (Path <> '') then WorkingDir := ResolvePath(Path, InstallDir);
    // Historical WAPT uses dirname(config_filename) + 'cache', including custom INIs.
    Cache := IncludeTrailingPathDelimiter(ExtractFileDir(ConfigPath)) + 'cache';
    Roots := nil;
    AddBackupSource(Roots, InstallDir);
    AddBackupSource(Roots, ConfigPath);
    AddBackupSource(Roots, DB);
    AddBackupSource(Roots, UTF8Decode(Field(Source, 'key_path', jtString).AsString));
    AddBackupSource(Roots, UTF8Decode(Field(Source, 'certificate_path', jtString).AsString));
    ConfigLines := TStringList.Create;
    Ini := TMemIniFile.Create('');
    try
      ConfigLines.Text := RawByteString(ReadDocument(ConfigPath));
      Ini.SetStrings(ConfigLines);
      if not TryStrToInt(Ini.ReadString('global', 'waptservice_port', '8088'), Port) or
        (Port < 1) or (Port > 65535) then raise ETransitionBackup.Create('Invalid WAPT service port');
      IncludeConfigured('private_dir');
      IncludeConfigured('persistent_root_dir');
      IncludeConfigured('public_certs_dir');
      IncludeConfigured('log_directory');
      Path := UTF8Decode(Ini.ReadString('global', 'verify_cert', ''));
      if (Path <> '') and (Path <> '0') and (Path <> '1') and
        not UnicodeSameText(Path, 'true') and not UnicodeSameText(Path, 'false') then
        AddBackupSource(Roots, ResolvePath(Path, WorkingDir));
    finally
      Ini.Free;
      ConfigLines.Free;
    end;
  finally
    Data.Free;
  end;
  if not FIsolated then
  begin
    Shortcuts := TStringList.Create;
    try
      DiscoverWaptShortcuts(InstallDir, Shortcuts);
      for I := 0 to Shortcuts.Count - 1 do AddBackupSource(Roots, UTF8Decode(Shortcuts[I]));
    finally
      Shortcuts.Free;
    end;
    RequireScheduledWaptIdle(InstallDir);
  end;
  if not FIsolated then
    LockVerifiedPayload(FRoot + 'staging\payload', ApprovedDigest, Locks);
  try
    PayloadSize := 0;
    if not FIsolated then
      PayloadSize := FileSizeRequired(FRoot + 'staging\payload\waptagent.exe', 'Missing staged installer');
    CheckBackupSpace(FRoot + 'backup', InstallDir, Roots, Cache, PayloadSize);
    RequireRestorableServiceAccount(Service);
    HistoricalService := nil;
    if not FIsolated then HistoricalService := TWindowsHistoricalService.Create(Service, DB, Port);
    try
      if FIsolated then
      begin
        InitialServiceState := BackupServiceState(Service);
        RequireWaptIdle(Port, InitialServiceState);
      end
      else
        InitialServiceState := WaitForHistoricalIdle(HistoricalService, 15 * 60 * 1000);
      StartedJournal := CommitState(tsBackupInProgress, '', '', InitialServiceState);
      try
        if FIsolated then
        begin
          StopBackupService(Service);
          RequireWaptIdle(Port, BackupServiceState(Service));
        end
        else
          TakeControlOfHistoricalService(HistoricalService, InitialServiceState);
        CaptureBackup(FRoot + 'backup', Cache, DB, InstallDir, TransitionID, Roots,
          InitialServiceState, Service);
        if BackupServiceState(Service) <> SERVICE_STOPPED then
          raise ETransitionBackup.Create('Historical service resumed during backup');
        if FIsolated then RequireWaptIdle(Port, SERVICE_STOPPED)
        else TakeControlOfHistoricalService(HistoricalService, SERVICE_STOPPED);
        Digest := VerifyBackup(FRoot + 'backup', TransitionID);
        FinishedJournal := CommitState(tsBackupVerified, '', Digest);
      except
        on E: Exception do
        begin
          Diagnostic := 'Backup failed after entering BACKUP_IN_PROGRESS';
          if (E is ETransitionBackup) or (E is ELocalPrecheck) then Diagnostic := E.Message;
          FailureState := tsAborted;
          try
            if FIsolated then
            begin
              RestoreBackupService(Service, InitialServiceState);
              if InitialServiceState = SERVICE_RUNNING then RequireWaptIdle(Port, InitialServiceState);
            end
            else
              RestoreHistoricalService(HistoricalService, InitialServiceState);
          except
            on RestoreError: Exception do
            begin
              FailureState := tsRecoveryRequired;
              Diagnostic := Copy(Diagnostic, 1, 350) + '; service restoration failed';
              if (RestoreError is ETransitionBackup) or (RestoreError is ELocalPrecheck) then
                Diagnostic := Diagnostic + ': ' + RestoreError.Message;
            end;
          end;
          CommitState(FailureState, Diagnostic);
          raise;
        end;
      end;
    finally
      HistoricalService.Free;
    end;
  finally
    if not FIsolated then ReleasePayload(Locks);
  end;
  Result := StartedJournal and FinishedJournal;
end;

function TTransitionStore.AbandonInterruptedBackup(const ServiceName: UnicodeString; FixtureProcess: THandle): Boolean;
var
  Data: TJSONObject;
  Service: TWindowsHistoricalService;
  Initial, Current: DWORD;
begin
  if InstallerPending or (ReadState <> tsBackupInProgress) then
    raise ETransitionState.Create('Cannot safely abandon the interrupted backup');
  Data := Load;
  try
    Initial := Field(Data.Objects['backup'], 'service_initial_state', jtNumber).AsInteger;
    Service := TWindowsHistoricalService.Create(ServiceName,
      UTF8Decode(Field(Data.Objects['source'], 'db_path', jtString).AsString), 0);
    try
      try
        Current := Service.State;
        if FIsolated then
        begin
          if (FixtureProcess = 0) or (Current <> SERVICE_STOPPED) then
            raise ETransitionState.Create('Stopped fixture service and its process handle are required');
          WaitForProducer(FixtureProcess, 5000);
          Service.CheckDatabase;
          if Service.State <> SERVICE_STOPPED then
            raise ETransitionState.Create('Fixture service resumed before recovery');
        end
        else if Current = SERVICE_STOPPED then TakeControlOfHistoricalService(Service, SERVICE_STOPPED)
        else if Current <> Initial then
          raise ETransitionState.Create('Interrupted backup left the historical service in an uncertain state');
        RestoreHistoricalService(Service, Initial);
      except
        on E: Exception do
        begin
          TryLog('ERROR interrupted backup: ' + E.Message);
          CommitState(tsRecoveryRequired, 'Cannot verify service recovery after interrupted backup');
          raise;
        end;
      end;
    finally
      Service.Free;
    end;
  finally
    Data.Free;
  end;
  Result := CommitState(tsAborted, 'Interrupted backup preserved; historical service restored');
end;

function TTransitionStore.ResumeClaimedOrchestration(const TransitionID: string; Timeout: DWORD;
  RequestRollback: Boolean): Boolean;
var
  Data: TJSONObject;
  Locks: TPayloadLocks;
begin
  if FIsolated then raise ETransitionState.Create('Explicit orchestration requires protected production storage');
  RequireStagedRelayImage;
  Data := Load;
  try
    if (Data = nil) or (Data.Strings['transition_id'] <> TransitionID) or
      (Data.Find('relay_claimed') = nil) or (Data.Find('preparation_archiving') <> nil) then
      raise ETransitionState.Create('No matching claimed transition');
    CheckSettledRelay(nil, FRoot, UnicodeString(TransitionID), False, False);
    LockVerifiedPayload(FRoot + 'staging\payload', Data.Strings['payload_sha256'], Locks);
    try
      if Data.Strings['state'] = StateNames[tsPrecheck] then CheckRelayInactivity(Data);
      Result := RunLocalOrchestrator(Timeout, nil, nil, RequestRollback);
    finally
      ReleasePayload(Locks);
    end;
  finally
    Data.Free;
  end;
end;

procedure TTransitionStore.RecordInstallerOutcome(Success: Boolean);
var
  Data: TJSONObject;
begin
  Data := Load;
  try
    if (Data = nil) or (Data.Strings['state'] <> StateNames[tsInstalling]) or not InstallerPending then
      raise ETransitionState.Create('Installer outcome has no active installation');
    if (Data.Find('installer_success_plan') <> nil) or (Data.Find('installer_failure_plan') <> nil) then
      raise ETransitionState.Create('Installer outcome is already recorded');
    if Success then
      Data.Add('installer_success_plan', Field(Data, 'restore_plan_sha256', jtString).AsString)
    else
      Data.Add('installer_failure_plan', Field(Data, 'restore_plan_sha256', jtString).AsString);
    Save(Data);
    TryLog('INSTALLING durable installer outcome recorded');
  finally
    Data.Free;
  end;
end;

function TTransitionStore.FinishSettledInstaller: Boolean;
var
  Data: TJSONObject;
  Plan: TJSONObject;
begin
  Data := Load;
  try
    Result := False;
    if (Data = nil) or (Data.Strings['state'] <> StateNames[tsInstalling]) or
      ((Data.Find('installer_success_plan') = nil) and (Data.Find('installer_failure_plan') = nil)) then Exit;
    Plan := ReadLocalRestorePlan(Data);
    Plan.Free;
    CommitSettledInstaller(Data.Find('installer_failure_plan') <> nil);
    Result := True;
  finally
    Data.Free;
  end;
end;

procedure TTransitionStore.CommitSettledInstaller(Rollback: Boolean);
var
  Path: UnicodeString;
  Code: DWORD;
begin
  Path := FRoot + 'staging\installer.pending';
  CheckStorageFile(Path);
  if not DeleteFileW(PWideChar(Path)) then
  begin
    Code := Windows.GetLastError;
    if Code <> ERROR_FILE_NOT_FOUND then
      raise EInstallUncertain.CreateFmt('Cannot clear the settled installer marker (Win32 %d)', [Code]);
  end;
  if Rollback then CommitState(tsRollingBack)
  else CommitState(tsVerifying);
end;

{$IFDEF N6C3B_FIXTURE}
procedure TTransitionStore.FixtureRecordInstallerOutcome(Success: Boolean);
begin
  if not FIsolated then raise ETransitionState.Create('Fixture installer storage required');
  RecordInstallerOutcome(Success);
end;

function TTransitionStore.FixtureCommitSettledInstaller: Boolean;
var
  Data: TJSONObject;
begin
  if not FIsolated then raise ETransitionState.Create('Fixture installer storage required');
  Data := Load;
  try
    Result := (Data <> nil) and (Data.Strings['state'] = StateNames[tsInstalling]) and
      ((Data.Find('installer_success_plan') <> nil) or (Data.Find('installer_failure_plan') <> nil));
    if Result then CommitSettledInstaller(Data.Find('installer_failure_plan') <> nil);
  finally
    Data.Free;
  end;
end;
{$ENDIF}

function PlanPackageCA(Plan: TJSONObject): UnicodeString;
var
  Candidates: TJSONObject;
  Path: UnicodeString;
  I: Integer;
begin
  Result := '';
  Candidates := Plan.Objects['candidate_sha256'];
  for I := 0 to Candidates.Count - 1 do
  begin
    Path := UTF8Decode(Candidates.Names[I]);
    if not UnicodeSameText(ExtractFileName(Path), 'padit-transition-packages.pem') then Continue;
    if Result <> '' then raise ETransitionState.Create('Ambiguous package CA destination');
    Result := Path;
  end;
  if Result = '' then raise ETransitionState.Create('Approved package CA destination is missing');
end;

procedure TTransitionStore.CompleteLocalVerification;
var
  Data, Plan, Backup, Inventory, Source: TJSONObject;
  Entries: TJSONArray;
  Roots: TDirectoryPins;
  ProtectedPaths: TBackupPaths;
  Path, InstallDir, PackageCA, HTTPSCA, Payload, ProofDir, ProductRoot: UnicodeString;
  Approved, PlanDigest, Attempt: string;
  Body, HTTPSBundle, PackagesBundle: RawByteString;
  RepositoryURL: UTF8String;
  Metadata: TLocalMetadata;
  Locks: TPayloadLocks;
  I: Integer;
begin
  if FIsolated or InstallerPending or (ReadState <> tsVerifying) then
    raise ETransitionState.Create('Local verification requires settled production VERIFYING');
  Data := Load;
  try
    if Data.Find('local_install_verified') <> nil then Exit;
    if (Data.Find('enrollment') <> nil) or (Data.Find('remote_confirmation') <> nil) then
      raise ETransitionState.Create('Remote operations preceded durable local verification');
    if Data.Find('installer_success_plan') = nil then
      raise ETransitionState.Create('No durable successful installer outcome');
    Approved := Data.Strings['payload_sha256'];
    Attempt := Data.Strings['transition_id'];
    PlanDigest := Data.Strings['restore_plan_sha256'];
    Payload := FRoot + 'staging\payload';
    ProofDir := FRoot + 'staging';
    Roots := nil;
    LockVerifiedPayload(Payload, Approved, Locks);
    try
      Plan := ReadLocalRestorePlan(Data);
      try
        Body := RequireApprovedAgentInventory(Payload, Approved);
        Backup := LoadVerifiedBackup(FRoot + 'backup', Attempt, Data.Objects['backup'].Strings['sha256']);
        try
          InstallDir := UTF8Decode(Plan.Strings['install_dir']);
          PackageCA := PlanPackageCA(Plan);
          HTTPSCA := InstallDir + '\padit-transition-https.cabundle';
          Source := Data.Objects['source'];
          Metadata := Default(TLocalMetadata);
          Metadata.InstallDir := Source.Strings['install_dir'];
          Metadata.ConfigPath := Source.Strings['config_path'];
          Metadata.DatabasePath := Source.Strings['db_path'];
          Metadata.KeyPath := Source.Strings['key_path'];
          Metadata.CertificatePath := Source.Strings['certificate_path'];
          Metadata.SourceURL := Source.Strings['url'];
          Metadata.TargetURL := Data.Objects['target'].Strings['url'];
          Metadata.TargetVersion := Data.Objects['target'].Strings['agent_version'];
          Metadata.UUID := Data.Objects['host'].Strings['uuid'];
          Metadata.IdentificationMode := Data.Objects['host'].Strings['identification_mode'];
          CheckPayload(Payload, Locks[1], Metadata, RepositoryURL, HTTPSBundle, Approved);
          PackagesBundle := ReadDocument(Payload + '\certificates\packages.pem');
          if BackupServiceState('WAPTService') <> SERVICE_STOPPED then
            raise ETransitionState.Create('WAPTService must remain stopped before publication');
          RequireProductUninstallProcessesIdle;
          RequireScheduledWaptIdle(InstallDir);
          AddBackupSource(ProtectedPaths, UTF8Decode(Metadata.ConfigPath));
          AddBackupSource(ProtectedPaths, UTF8Decode(Metadata.DatabasePath));
          AddBackupSource(ProtectedPaths, UTF8Decode(Metadata.KeyPath));
          AddBackupSource(ProtectedPaths, UTF8Decode(Metadata.CertificatePath));
          AddBackupSource(ProtectedPaths, ExtractFileDir(PackageCA));
          AddBackupSource(ProtectedPaths, ExcludeTrailingPathDelimiter(FRoot));
          AddBackupSource(ProtectedPaths, ExtractFileDir(UTF8Decode(Metadata.ConfigPath)) + '\cache');
          Inventory := TJSONObject(GetJSON(Body, True));
          try
            SealSitePackagesTree(Plan, Backup, Inventory, PlanDigest, Attempt, ProofDir, ProtectedPaths);
          finally
            Inventory.Free;
          end;
          ReconcileSitePackagesTree(Plan, PlanDigest, Attempt, ProofDir, False);
          ReconcileInnoDirectories(Plan, PlanDigest, Attempt, ProofDir, False);
          ReconcileInnoFiles(Plan, Body, PlanDigest, Attempt, ProofDir, False);
          CheckInstalledCutover(Metadata, RepositoryURL, HTTPSCA, PackageCA, HTTPSBundle, PackagesBundle);
          Path := VerifyHistoricalUninstallRegistry(FRoot + 'backup', InstallDir, Backup.Arrays['entries'], False);
          RequireHistoricalUninstallSlot(Plan.Arrays['historical_uninstall'], InstallDir, Path, nil);
          Entries := TJSONArray.Create;
          try
            ReconcileSitePackagesTree(Plan, PlanDigest, Attempt, ProofDir, False, Entries);
            ReconcileInnoDirectories(Plan, PlanDigest, Attempt, ProofDir, False, Entries);
            ReconcileInnoFiles(Plan, Body, PlanDigest, Attempt, ProofDir, False, Entries);
            RecordUninstallFile(Plan, PlanDigest, Attempt, FileSHA256(Locks[4]), ProofDir, HTTPSCA, Entries);
            RecordUninstallFile(Plan, PlanDigest, Attempt, FileSHA256(Locks[5]), ProofDir, PackageCA, Entries);
            ProductRoot := SecureProductUninstallRoot(Roots);
            PersistUninstallInventory(ProductRoot, InstallDir, PackageCA, Entries);
            RegisterProductUninstall(InstallDir, Payload, Approved, Attempt, PlanDigest);
            Data.Add('local_install_verified', PlanDigest);
            Save(Data);
            TryLog('VERIFYING durable local publication and product registration verified');
          finally
            Entries.Free;
          end;
        finally
          Backup.Free;
        end;
      finally
        Plan.Free;
      end;
    finally
      for I := High(Roots) downto Low(Roots) do CloseHandle(Roots[I]);
      ReleasePayload(Locks);
    end;
  finally
    Data.Free;
  end;
end;

function TTransitionStore.RunLocalOrchestrator(Timeout: DWORD; const RestoreScope, InstalledFiles: TBackupPaths;
  RequestRollback: Boolean): Boolean;
var
  Policy: TTransitionSignerPolicy;
  PrecheckJournal, BackupJournal, InstallJournal: Boolean;
  Data: TJSONObject;
  Current: TTransitionState;
  Action: TLocalResumeAction;
  Locks: TPayloadLocks;
begin
  if FIsolated then raise ETransitionState.Create('Use the isolated orchestrator adapter for fixtures');
  if (Timeout = 0) or (Timeout = INFINITE) then
    raise ETransitionState.Create('Invalid install deadline');
  RequireStagedRelayImage;
  Data := Load;
  try
    if (Data = nil) or (Data.Find('relay_claimed') = nil) or
      (Data.Find('preparation_archiving') <> nil) then
      raise ETransitionState.Create('Local orchestration requires a claimed relay');
    LockVerifiedPayload(FRoot + 'staging\payload', Data.Get('payload_sha256', ''), Locks);
  finally
    Data.Free;
  end;
  try
    FinishSettledInstaller;
    Current := ReadState;
    Action := ClassifyLocalResume(Current, InstallerPending, RequestRollback);
    case Action of
      lraRecovery:
        begin
          if Current <> tsRecoveryRequired then
            CommitState(tsRecoveryRequired, 'Installer cannot be proven inactive and settled');
          raise ETransitionState.Create('Local recovery required; automatic installation and restoration blocked');
        end;
      lraAbandonBackup: Exit(AbandonInterruptedBackup('WAPTService'));
      lraAwaitConfirmation:
        begin
          CompleteLocalVerification;
          PrecheckJournal := ProcessApprovedConfirmation(False);
          BackupJournal := ProcessApprovedConfirmation(True);
          Exit(FinishConfirmedTransition and PrecheckJournal and BackupJournal);
        end;
      lraRollback: Exit(RunRollback(nil, nil));
    end;
    PrecheckJournal := True;
    BackupJournal := True;
    if Action = lraPrecheck then
    begin
      Policy := Default(TTransitionSignerPolicy);
      PrecheckJournal := RunFullPrecheck(Policy);
    end;
    if Action in [lraPrecheck, lraBackup] then BackupJournal := RunBackup;
    InstallJournal := InstallApprovedPayload(Timeout, RestoreScope, InstalledFiles);
    CompleteLocalVerification;
    Result := ProcessApprovedConfirmation(False);
    Result := ProcessApprovedConfirmation(True) and Result;
    Result := FinishConfirmedTransition and Result and PrecheckJournal and BackupJournal and InstallJournal;
  finally
    ReleasePayload(Locks);
  end;
end;

function TTransitionStore.ResumeFixtureRecovery(const Service: UnicodeString;
  const RestoreScope, InstalledFiles: TBackupPaths; RequestRollback: Boolean; FixtureProcess: THandle): Boolean;
var
  Current: TTransitionState;
begin
  if not FIsolated or (Pos('PADIT_BackupTest_', Service) <> 1) then
    raise ETransitionState.Create('Recovery fixture requires isolated storage and a dedicated service');
  Current := ReadState;
  case ClassifyLocalResume(Current, InstallerPending, RequestRollback) of
    lraAbandonBackup: Result := AbandonInterruptedBackup(Service, FixtureProcess);
    lraRollback: Result := RunRollback(RestoreScope, InstalledFiles, Service);
    lraAwaitConfirmation: Result := True;
    lraRecovery:
      begin
        if Current <> tsRecoveryRequired then
          CommitState(tsRecoveryRequired, 'Fixture installer outcome is uncertain');
        raise ETransitionState.Create('Local recovery required; installer outcome is uncertain');
      end;
  else
    raise ETransitionState.Create('Recovery fixture requires an interrupted recovery phase');
  end;
end;

function HasCompleteReceipt(const Path: UnicodeString): Boolean;
var
  Candidate: TJSONData;
begin
  Result := False;
  if FileSizeRequired(Path, 'Missing protected receipt') = 0 then Exit;
  try
    Candidate := GetJSON(ReadDocument(Path));
    try
      Result := Candidate is TJSONObject;
    finally
      Candidate.Free;
    end;
  except
    on E: EJSONParser do Exit(False);
  end;
end;

procedure TTransitionStore.PersistApprovedReceipt(Data, Attempt: TJSONObject;
  const ReceiptPath: UnicodeString; ConfirmInventory: Boolean);
var
  Parsed, Intent: TJSONData;
  Receipt, Hashes: TJSONObject;
  CanonicalID, Nonce, ConfirmedAt: string;
  ExpiresAt: Int64;
begin
  CheckStorageFile(ReceiptPath);
  if ConfirmInventory then CheckStorageFile(ReceiptPath + '.intent');
  Parsed := GetJSON(ReadDocument(ReceiptPath));
  try
    if not (Parsed is TJSONObject) then
      raise ETransitionState.Create('Invalid transition receipt');
    Receipt := TJSONObject(Parsed);
    CanonicalID := LowerCase(Copy(Data.Strings['transition_id'], 2, 36));
    if (Field(Receipt, 'transition_id', jtString).AsString <> CanonicalID) or
       (Field(Receipt, 'uuid', jtString).AsString <> Data.Objects['host'].Strings['uuid']) then
      raise ETransitionState.Create('Transition receipt identity differs from local state');
    if ConfirmInventory then
    begin
      Hashes := TJSONObject(Field(Receipt, 'inventory_sha256', jtObject));
      Nonce := Field(Receipt, 'nonce', jtString).AsString;
      ConfirmedAt := Field(Receipt, 'confirmed_at', jtString).AsString;
      if (Receipt.Count <> 5) or (Hashes.Count <> 2) or
         not IsConfirmationDigest(Nonce + Nonce) or not IsRemoteConfirmationUtc(ConfirmedAt) or
         not IsConfirmationDigest(Field(Hashes, 'host_info', jtString).AsString) or
         not IsConfirmationDigest(Field(Hashes, 'wapt_status', jtString).AsString) then
        raise ETransitionState.Create('Invalid signed inventory confirmation receipt');
      Intent := GetJSON(ReadDocument(ReceiptPath + '.intent'));
      try
        if not (Intent is TJSONObject) or
          (TJSONObject(Intent).Get('nonce', '') <> Nonce) or
          (TJSONObject(Intent).Find('inventory_sha256', jtObject) = nil) or
          (TJSONObject(Intent).Objects['inventory_sha256'].Get('host_info', '') <> Hashes.Strings['host_info']) or
          (TJSONObject(Intent).Objects['inventory_sha256'].Get('wapt_status', '') <> Hashes.Strings['wapt_status']) then
          raise ETransitionState.Create('Receipt does not match saved confirmation intent');
      finally
        Intent.Free;
      end;
      Attempt.Strings['status'] := 'verified';
      Attempt.Add('nonce', Nonce);
      Attempt.Add('confirmed_at', ConfirmedAt);
      Attempt.Add('host_info_sha256', Hashes.Strings['host_info']);
      Attempt.Add('wapt_status_sha256', Hashes.Strings['wapt_status']);
    end
    else
    begin
      if (Receipt.Count <> 3) or not TryStrToInt64(Field(Receipt, 'expires_at', jtNumber).AsJSON, ExpiresAt) or
         (ExpiresAt <= 0) then
        raise ETransitionState.Create('Invalid provisional enrollment receipt');
      Attempt.Strings['status'] := 'provisional';
      Attempt.Add('expires_at', ExpiresAt);
    end;
    Save(Data);
  finally
    Parsed.Free;
  end;
end;

function TTransitionStore.PrepareRemoteOperation(Data: TJSONObject;
  const ReceiptPath: UnicodeString; ConfirmInventory: Boolean): UnicodeString;
var
  AttemptKey: string;
  Attempt: TJSONObject;

  procedure ReserveEmptyReceipt(const Path: UnicodeString);
  var
    Handle: THandle;
  begin
    // An interruption before Save can leave an empty protected reservation.
    Handle := OpenStorageFile(Path, GENERIC_WRITE, 0, OPEN_ALWAYS);
    if Handle = INVALID_HANDLE_VALUE then RaiseLastOSError;
    CloseHandle(Handle);
    if FileSizeRequired(Path, 'Missing protected receipt reservation') <> 0 then
      raise ETransitionState.Create('Unexpected existing transition receipt or intent');
  end;

begin
  if ConfirmInventory then
  begin
    AttemptKey := 'remote_confirmation';
    Result := '--confirm';
  end
  else
  begin
    AttemptKey := 'enrollment';
    Result := '--enroll';
  end;
  if Data.Find(AttemptKey) <> nil then Exit('--recover-' + Copy(Result, 3, MaxInt));
  ReserveEmptyReceipt(ReceiptPath);
  if ConfirmInventory then ReserveEmptyReceipt(ReceiptPath + '.intent');
  Attempt := TJSONObject.Create;
  Data.Add(AttemptKey, Attempt);
  Attempt.Add('status', 'pending');
  Save(Data);
end;

{$IFDEF M4A_FIXTURE}
function TTransitionStore.PrepareFixtureRemoteOperation: UnicodeString;
var
  Data: TJSONObject;
begin
  if not FIsolated or InstallerPending or (ReadState <> tsVerifying) then
    raise ETransitionState.Create('Reservation fixture requires isolated VERIFYING');
  Data := Load;
  try
    Result := PrepareRemoteOperation(Data, FRoot + 'staging\remote_confirmation.receipt', True);
  finally
    Data.Free;
  end;
end;
{$ENDIF}

function TTransitionStore.ProcessApprovedConfirmation(ConfirmInventory: Boolean): Boolean;
var
  Data, Enrollment, Backup, Attempt: TJSONObject;
  Payload, InstallDir, WorkingDir, RegistryDir, Runtime, ReceiptPath, Args: UnicodeString;
  KeyPath, CertPath: UnicodeString;
  Locks: TPayloadLocks;
  RuntimeHandle, KeyHandle, CertHandle: THandle;
  Recovering: Boolean;
  Code: DWORD;
  TransitionID: string;
  Operation, AttemptKey: UnicodeString;
  Entry: TJSONObject;
  I: Integer;
  KeyVerified, CertVerified: Boolean;

  function Quote(const Value: UnicodeString): UnicodeString;
  begin
    if (Value = '') or (Pos('"', Value) <> 0) or (Value[Length(Value)] = '\') then
      raise ETransitionState.Create('Unsafe enrollment process argument');
    Result := '"' + Value + '"';
  end;

  function LockLocalFile(const Path: UnicodeString): THandle;
  begin
    CheckLocalPath(Path);
    Result := CreateFileW(PWideChar(Path), GENERIC_READ, FILE_SHARE_READ, nil,
      OPEN_EXISTING, FILE_FLAG_OPEN_REPARSE_POINT, 0);
    if Result = INVALID_HANDLE_VALUE then RaiseLastOSError;
  end;


begin
  if FIsolated or InstallerPending or (ReadState <> tsVerifying) then
    raise ETransitionState.Create('Provisional enrollment requires a settled VERIFYING installation');
  Data := Load;
  try
    if Data.Find('local_install_verified') = nil then
      raise ETransitionState.Create('Remote operations require durable local verification');
    Enrollment := TJSONObject(Data.Find('enrollment', jtObject));
    if ConfirmInventory then
    begin
      AttemptKey := 'remote_confirmation';
      Attempt := TJSONObject(Data.Find('remote_confirmation', jtObject));
      if Attempt <> nil then
      begin
        if Attempt.Strings['status'] = 'verified' then Exit(True);

      end;
      if Enrollment = nil then
        raise ETransitionState.Create('Inventory confirmation requires provisional enrollment');
    end
    else
    begin
      AttemptKey := 'enrollment';
    end;
    Attempt := TJSONObject(Data.Find(UTF8Encode(AttemptKey), jtObject));
    Recovering := Attempt <> nil;
    if Recovering and (Attempt.Strings['status'] = 'expired') then
      raise ETransitionState.Create('Expired remote operation requires an explicit rollback decision');
    if Enrollment <> nil then
    begin
      if ConfirmInventory and (Enrollment.Strings['status'] <> 'provisional') then
        raise ETransitionState.Create('Inventory confirmation requires provisional enrollment');
      if not ConfirmInventory and (Enrollment.Strings['status'] = 'provisional') then Exit(True);
    end;
    Payload := FRoot + 'staging\payload';
    LockVerifiedPayload(Payload, Data.Get('payload_sha256', ''), Locks);
    try
      if Locks[PayloadSetupLock] = INVALID_HANDLE_VALUE then
        raise ETransitionState.Create('Approved enrollment requires the staged identity collector');
      InstallDir := UTF8Decode(Field(Data.Objects['source'], 'install_dir', jtString).AsString);
      KeyPath := UTF8Decode(Field(Data.Objects['source'], 'key_path', jtString).AsString);
      CertPath := UTF8Decode(Field(Data.Objects['source'], 'certificate_path', jtString).AsString);
      WorkingDir := InstallDir;
      if RegistryValue('SYSTEM\CurrentControlSet\Services\WAPTService\Parameters',
        'AppDirectory', 0, RegistryDir) and (RegistryDir <> '') then
        WorkingDir := ResolvePath(RegistryDir, InstallDir);
      Runtime := IncludeTrailingPathDelimiter(InstallDir) + 'waptpython.exe';
      if not Recovering then
      begin
        if BackupServiceState('WAPTService') <> SERVICE_STOPPED then
          raise ETransitionState.Create('WAPTService must remain stopped during transition submission');
        RequireRollbackProcessesIdle;
      end;
      RuntimeHandle := LockLocalFile(Runtime);
      KeyHandle := INVALID_HANDLE_VALUE;
      CertHandle := INVALID_HANDLE_VALUE;
      try
        KeyHandle := LockLocalFile(KeyPath);
        CertHandle := LockLocalFile(CertPath);
        TransitionID := Data.Strings['transition_id'];
        Backup := LoadVerifiedBackup(FRoot + 'backup', TransitionID, Data.Objects['backup'].Strings['sha256']);
        try
          KeyVerified := False;
          CertVerified := False;
          for I := 0 to Backup.Arrays['entries'].Count - 1 do
          begin
            Entry := Backup.Arrays['entries'].Objects[I];
            if UnicodeSameText(UTF8Decode(Entry.Strings['source']), KeyPath) then
              KeyVerified := FileSHA256(KeyHandle) = Entry.Get('sha256', '')
            else if UnicodeSameText(UTF8Decode(Entry.Strings['source']), CertPath) then
              CertVerified := FileSHA256(CertHandle) = Entry.Get('sha256', '');
          end;
          if not (KeyVerified and CertVerified) then
            raise ETransitionState.Create('Installed key or certificate differs from the verified historical backup');
        finally
          Backup.Free;
        end;
        ReceiptPath := FRoot + 'staging\' + AttemptKey + '.receipt';
        Operation := PrepareRemoteOperation(Data, ReceiptPath, ConfirmInventory);
        Attempt := Data.Objects[UTF8Encode(AttemptKey)];
        Args := '-B -E ' + Quote(Payload + '\padit_transition_confirmation.py') + ' ' + Operation + ' ' +
          Quote(FRoot + 'state.json') + ' ' + Quote(ReceiptPath) + ' ' + Quote(Payload) + ' ' + Quote(WorkingDir);
        CheckStorageFile(ReceiptPath);
        if ConfirmInventory then CheckStorageFile(ReceiptPath + '.intent');
        if not Recovering or not HasCompleteReceipt(ReceiptPath) then
        begin
          Code := RunLockedInstaller(Runtime, Args, 60000);
          if Code = 3 then
          begin
            if Recovering then
            begin
              Attempt.Strings['status'] := 'expired';
              Save(Data);
            end;
            raise ETransitionState.Create('Original provisional enrollment expired');
          end;
          if Code <> 0 then
            raise ETransitionState.Create('Transition result remains uncertain; submission will not be repeated');
        end;
        PersistApprovedReceipt(Data, Attempt, ReceiptPath, ConfirmInventory);
      finally
        if CertHandle <> INVALID_HANDLE_VALUE then CloseHandle(CertHandle);
        if KeyHandle <> INVALID_HANDLE_VALUE then CloseHandle(KeyHandle);
        CloseHandle(RuntimeHandle);
      end;
    finally
      ReleasePayload(Locks);
    end;
  finally
    Data.Free;
  end;
  if ConfirmInventory then
    Result := TryLog('Remote signed inventory verified; local activation still required')
  else Result := TryLog('Provisional enrollment acknowledged; inventory confirmation still required');
end;

function TTransitionStore.CommitVerifiedActivation: Boolean;
var
  Data, Remote: TJSONObject;
  Digest: string;
begin
  if InstallerPending or (ReadState <> tsVerifying) then
    raise ETransitionState.Create('Local activation requires VERIFYING');
  Data := Load;
  try
    Remote := TJSONObject(Data.Find('remote_confirmation', jtObject));
    if (Remote = nil) or (Remote.Strings['status'] <> 'verified') then
      raise ETransitionState.Create('Local activation requires a verified remote confirmation');
    Digest := Remote.Strings['host_info_sha256'];
  finally
    Data.Free;
  end;
  Result := CommitState(tsCompleted, '', '', 0, Digest);
end;

function TTransitionStore.ConsumeFixtureRemoteReceipt: Boolean;
var
  Data, Attempt: TJSONObject;
  Path: UnicodeString;
begin
  if not FIsolated or InstallerPending or (ReadState <> tsVerifying) then
    raise ETransitionState.Create('Fixture receipt requires isolated VERIFYING');
  Data := Load;
  try
    Attempt := TJSONObject(Data.Find('remote_confirmation', jtObject));
    if (Attempt = nil) or (Attempt.Strings['status'] <> 'pending') then
      raise ETransitionState.Create('No pending fixture confirmation');
    Path := FRoot + 'staging\remote_confirmation.receipt';
    CheckStorageFile(Path);
    Result := HasCompleteReceipt(Path);
    if Result then PersistApprovedReceipt(Data, Attempt, Path, True);
  finally
    Data.Free;
  end;
end;

function TTransitionStore.FinishFixtureActivation(const Service: UnicodeString; Port: Integer): Boolean;
var
  Data, Remote: TJSONObject;
begin
  if not FIsolated or InstallerPending or (Pos('PADIT_BackupTest_', Service) <> 1) or
     (ReadState <> tsVerifying) then
    raise ETransitionState.Create('Activation fixture requires isolated VERIFYING and a dedicated service');
  Data := Load;
  try
    Remote := TJSONObject(Data.Find('remote_confirmation', jtObject));
    if (Remote = nil) or (Remote.Strings['status'] <> 'verified') then
      raise ETransitionState.Create('Local activation requires a verified remote confirmation');
    LoadVerifiedBackup(FRoot + 'backup', Data.Strings['transition_id'],
      Data.Objects['backup'].Strings['sha256']).Free;
  finally
    Data.Free;
  end;
  RestoreBackupService(Service, SERVICE_RUNNING);
  WaitForOperationalWapt(Service, Port);
  Result := CommitVerifiedActivation;
end;

function TTransitionStore.FinishConfirmedTransition: Boolean;
var
  Data, Source, Remote, Backup, Entry: TJSONObject;
  Metadata: TLocalMetadata;
  Payload, InstallDir, WorkingDir, RegistryDir, ConfigPath, PackagesDir: UnicodeString;
  KeyPath, CertPath, HTTPSPath, PackagePath: UnicodeString;
  RepositoryURL: UTF8String;
  HTTPSBundle, PackageBundle: RawByteString;
  Lines: TStringList;
  Ini: TMemIniFile;
  Locks: TPayloadLocks;
  Identity: THandle;
  I, Port: Integer;
  ID: string;
  State: DWORD;
  KeyOK, CertOK: Boolean;

  function CheckIdentityFile(const Path: UnicodeString; const Expected: string): Boolean;
  begin
    CheckLocalPath(Path);
    Identity := CreateFileW(PWideChar(Path), GENERIC_READ, FILE_SHARE_READ, nil,
      OPEN_EXISTING, FILE_FLAG_OPEN_REPARSE_POINT, 0);
    if Identity = INVALID_HANDLE_VALUE then RaiseLastOSError;
    try
      Result := FileSHA256(Identity) = Expected;
    finally
      CloseHandle(Identity);
    end;
  end;

begin
  if FIsolated or InstallerPending or (ReadState <> tsVerifying) then
    raise ETransitionState.Create('Local finalization requires a settled VERIFYING installation');
  Data := Load;
  try
  try
    if Data.Find('local_install_verified') = nil then
      raise ETransitionState.Create('Activation requires durable local installation verification');
    Remote := TJSONObject(Data.Find('remote_confirmation', jtObject));
    if (Remote = nil) or (Remote.Strings['status'] <> 'verified') then
      raise ETransitionState.Create('Local activation requires a verified remote confirmation');
    ID := Data.Strings['transition_id'];
    Source := Data.Objects['source'];
    Metadata := Default(TLocalMetadata);
    Metadata.InstallDir := Source.Strings['install_dir'];
    Metadata.ConfigPath := Source.Strings['config_path'];
    Metadata.DatabasePath := Source.Strings['db_path'];
    Metadata.KeyPath := Source.Strings['key_path'];
    Metadata.CertificatePath := Source.Strings['certificate_path'];
    Metadata.SourceURL := Source.Strings['url'];
    Metadata.TargetURL := Data.Objects['target'].Strings['url'];
    Metadata.TargetVersion := Data.Objects['target'].Strings['agent_version'];
    Metadata.UUID := Data.Objects['host'].Strings['uuid'];
    Metadata.IdentificationMode := Data.Objects['host'].Strings['identification_mode'];
    Payload := FRoot + 'staging\payload';
    LockVerifiedPayload(Payload, Data.Strings['payload_sha256'], Locks);
    try
      CheckPayload(Payload, Locks[1], Metadata, RepositoryURL, HTTPSBundle, Data.Strings['payload_sha256']);
      PackageBundle := ReadDocument(Payload + '\certificates\packages.pem');
      InstallDir := UTF8Decode(Metadata.InstallDir);
      ConfigPath := UTF8Decode(Metadata.ConfigPath);
      KeyPath := UTF8Decode(Metadata.KeyPath);
      CertPath := UTF8Decode(Metadata.CertificatePath);
      WorkingDir := InstallDir;
      if RegistryValue('SYSTEM\CurrentControlSet\Services\WAPTService\Parameters',
        'AppDirectory', 0, RegistryDir) and (RegistryDir <> '') then
        WorkingDir := ResolvePath(RegistryDir, InstallDir);
      Lines := TStringList.Create;
      Ini := TMemIniFile.Create('');
      try
        Lines.Text := ReadDocument(ConfigPath);
        Ini.SetStrings(Lines);
        if not TryStrToInt(Ini.ReadString('global', 'waptservice_port', '8088'), Port) or
           (Port < 1) or (Port > 65535) then
          raise ETransitionState.Create('Invalid operational WAPT service port');
        PackagesDir := ResolvePath(UTF8Decode(Ini.ReadString('global', 'public_certs_dir',
          UTF8Encode(InstallDir + '\ssl'))), WorkingDir);
      finally
        Ini.Free;
        Lines.Free;
      end;
      HTTPSPath := InstallDir + '\padit-transition-https.cabundle';
      PackagePath := PackagesDir + '\padit-transition-packages.pem';
      State := BackupServiceState('WAPTService');
      if State = SERVICE_STOPPED then
      begin
        CheckInstalledCutover(Metadata, RepositoryURL, HTTPSPath, PackagePath, HTTPSBundle, PackageBundle);
        RestoreBackupService('WAPTService', SERVICE_RUNNING);
      end
      else if State <> SERVICE_RUNNING then
        raise ETransitionState.Create('PADIT service state is uncertain');
      WaitForOperationalWapt('WAPTService', Port);
      CheckInstalledCutover(Metadata, RepositoryURL, HTTPSPath, PackagePath, HTTPSBundle, PackageBundle, True);
      Backup := LoadVerifiedBackup(FRoot + 'backup', ID, Data.Objects['backup'].Strings['sha256']);
      try
        KeyOK := False;
        CertOK := False;
        for I := 0 to Backup.Arrays['entries'].Count - 1 do
        begin
          Entry := Backup.Arrays['entries'].Objects[I];
          if UnicodeSameText(UTF8Decode(Entry.Strings['source']), KeyPath) then
            KeyOK := CheckIdentityFile(KeyPath, Entry.Get('sha256', ''))
          else if UnicodeSameText(UTF8Decode(Entry.Strings['source']), CertPath) then
            CertOK := CheckIdentityFile(CertPath, Entry.Get('sha256', ''));
        end;
        if not (KeyOK and CertOK) then
          raise ETransitionState.Create('Operational identity differs from historical backup');
      finally
        Backup.Free;
      end;
      Result := CommitVerifiedActivation;
      try
        RetireHistoricalRelay(FRoot, UnicodeString(ID), True);
      except
        on E: Exception do
          Result := TryLog('ERROR completed task cleanup: ' + E.Message) and False;
      end;
    finally
      ReleasePayload(Locks);
    end;
  except
    on E: Exception do
    begin
      TryLog('ERROR local finalization after remote confirmation: ' + E.Message);
      raise;
    end;
  end;
  finally
    Data.Free;
  end;
end;

function TTransitionStore.InstallApprovedPayload(Timeout: DWORD;
  const RestoreScope, InstalledFiles: TBackupPaths): Boolean;
const
  HistoricalService = 'WAPTService';
var
  Data, Source, Plan: TJSONObject;
  Metadata: TLocalMetadata;
  Payload, InstallDir, ConfigPath, WorkingDir, PackagesDir, HTTPSCA, PackageCA: UnicodeString;
  Arguments, InstallerPath, MarkerPath, RegistryDir, MapPath: UnicodeString;
  RepositoryURL: UTF8String;
  HTTPSBundle: RawByteString;
  ApprovedDigest, MapDigest: string;
  InventoryBody: RawByteString;
  Locks: TPayloadLocks;
  Policy: TTransitionSignerPolicy;
  Installer, Marker, Key, Cert, Map: THandle;
  Lines: TStringList;
  Ini: TMemIniFile;
  Service: TWindowsHistoricalService;
  InitialState, Code: DWORD;
  MarkerOwned, EnteredInstall, Settled, OutcomeSaved, PhaseJournal: Boolean;
begin
  if InstallerPending then
    raise ETransitionState.Create('Prior installer outcome remains uncertain');
  Data := Load;
  try
    if (Data = nil) or (ParseState(Data.Strings['state']) <> tsBackupVerified) then
      raise ETransitionState.Create('Installation requires BACKUP_VERIFIED');
    InitialState := Field(Data.Objects['backup'], 'service_initial_state', jtNumber).AsInteger;
    ApprovedDigest := Data.Get('payload_sha256', '');
    Source := Data.Objects['source'];
    Metadata.InstallDir := Field(Source, 'install_dir', jtString).AsString;
    Metadata.ConfigPath := Field(Source, 'config_path', jtString).AsString;
    Metadata.DatabasePath := Field(Source, 'db_path', jtString).AsString;
    Metadata.KeyPath := Field(Source, 'key_path', jtString).AsString;
    Metadata.CertificatePath := Field(Source, 'certificate_path', jtString).AsString;
    Metadata.SourceURL := Field(Source, 'url', jtString).AsString;
    Metadata.TargetURL := Field(Data.Objects['target'], 'url', jtString).AsString;
    Metadata.TargetVersion := Field(Data.Objects['target'], 'agent_version', jtString).AsString;
    Metadata.UUID := Field(Data.Objects['host'], 'uuid', jtString).AsString;
    Metadata.IdentificationMode := Field(Data.Objects['host'], 'identification_mode', jtString).AsString;
  finally
    Data.Free;
  end;

  Payload := FRoot + 'staging\payload';
  InstallerPath := Payload + '\waptagent.exe';
  MarkerPath := FRoot + 'staging\installer.pending';
  MarkerOwned := False;
  EnteredInstall := False;
  Settled := False;
  OutcomeSaved := False;
  Map := INVALID_HANDLE_VALUE;
  Key := INVALID_HANDLE_VALUE;
  Cert := INVALID_HANDLE_VALUE;
  Service := TWindowsHistoricalService.Create(HistoricalService, UTF8Decode(Metadata.DatabasePath), 0);
  try
    try
      LockVerifiedPayload(Payload, ApprovedDigest, Locks);
      try
        Policy := LoadTransitionSignerPolicy(Payload);
        Installer := OpenVerifiedInstaller(Payload, Metadata, Policy, RepositoryURL, HTTPSBundle, ApprovedDigest);
        try
          InstallDir := UTF8Decode(Metadata.InstallDir);
          ConfigPath := UTF8Decode(Metadata.ConfigPath);
          WorkingDir := InstallDir;
          if RegistryValue('SYSTEM\CurrentControlSet\Services\WAPTService\Parameters',
            'AppDirectory', 0, RegistryDir) and (RegistryDir <> '') then
            WorkingDir := ResolvePath(RegistryDir, InstallDir);
          Lines := TStringList.Create;
          Ini := TMemIniFile.Create('');
          try
            Lines.Text := ReadDocument(ConfigPath);
            Ini.SetStrings(Lines);
            PackagesDir := ResolvePath(UTF8Decode(Ini.ReadString('global', 'public_certs_dir',
              UTF8Encode(InstallDir + '\ssl'))), WorkingDir);
          finally
            Ini.Free;
            Lines.Free;
          end;
          HTTPSCA := Payload + '\certificates\https.pem';
          PackageCA := Payload + '\certificates\packages.pem';
          RequireScheduledWaptIdle(InstallDir);
          TakeControlOfHistoricalService(Service, SERVICE_STOPPED);
          CheckLocalPath(UTF8Decode(Metadata.KeyPath));
          CheckLocalPath(UTF8Decode(Metadata.CertificatePath));
          Key := CreateFileW(PWideChar(UTF8Decode(Metadata.KeyPath)), GENERIC_READ, FILE_SHARE_READ, nil,
            OPEN_EXISTING, FILE_FLAG_OPEN_REPARSE_POINT, 0);
          Cert := CreateFileW(PWideChar(UTF8Decode(Metadata.CertificatePath)), GENERIC_READ, FILE_SHARE_READ, nil,
            OPEN_EXISTING, FILE_FLAG_OPEN_REPARSE_POINT, 0);
          if (Key = INVALID_HANDLE_VALUE) or (Cert = INVALID_HANDLE_VALUE) then
            raise ETransitionInstall.Create('Cannot protect the historical identity during cutover');
          CheckHistoricalIdentity(UTF8Decode(Metadata.CertificatePath), UTF8Decode(Metadata.KeyPath), Metadata.UUID);
          EnsureLocalRestorePlan(PackagesDir);
          RequireInstallableRestorePlan;
          Data := Load;
          try
            Plan := ReadLocalRestorePlan(Data);
            try
              InventoryBody := RequireApprovedAgentInventory(Payload, ApprovedDigest);
              Map := OpenInnoContentMap(Plan, InventoryBody, Data.Strings['restore_plan_sha256'],
                Data.Strings['transition_id'], FRoot + 'staging', True, MapPath, MapDigest);
            finally
              Plan.Free;
            end;
          finally
            Data.Free;
          end;
          Arguments := TransitionSetupArguments(InstallDir, ConfigPath, PackagesDir, HTTPSCA, PackageCA,
            UTF8Decode(Metadata.TargetURL), UTF8Decode(RepositoryURL), MapPath, MapDigest);
          Marker := OpenStorageFile(MarkerPath, GENERIC_WRITE, 0, CREATE_NEW);
          if Marker = INVALID_HANDLE_VALUE then RaiseLastOSError;
          MarkerOwned := True;
          try
            if not FlushFileBuffers(Marker) then RaiseLastOSError;
          finally
            CloseHandle(Marker);
          end;
          // Revalidate the complete backup and its persisted digest before recording INSTALLING.
          PhaseJournal := Advance(tsInstalling);
          EnteredInstall := True;
          Settled := True; // No process was launched while performing the final local checks.
          TakeControlOfHistoricalService(Service, SERVICE_STOPPED);
          Data := Load;
          try
            Plan := ReadLocalRestorePlan(Data);
            try
              PublishTransitionTrustFiles(Plan, Data.Strings['restore_plan_sha256'],
                Data.Strings['transition_id'], FRoot + 'staging', Payload, PackagesDir, False);
            finally
              Plan.Free;
            end;
          finally
            Data.Free;
          end;
          Settled := False;
          Code := RunLockedInstaller(InstallerPath, Arguments, Timeout);
          Settled := True;
          CheckSetupExit(Code);
          RecordInstallerOutcome(True);
          OutcomeSaved := True;
          if not FinishSettledInstaller then
            raise EInstallUncertain.Create('Cannot persist the settled installation phase');
          MarkerOwned := False;
          Result := PhaseJournal;
        finally
          if Map <> INVALID_HANDLE_VALUE then CloseHandle(Map);
          if Key <> INVALID_HANDLE_VALUE then CloseHandle(Key);
          if Cert <> INVALID_HANDLE_VALUE then CloseHandle(Cert);
          CloseHandle(Installer);
        end;
      finally
        ReleasePayload(Locks);
      end;
    except
      on E: Exception do
      begin
        TryLog('ERROR LOCAL CUTOVER: ' + E.Message);
        if OutcomeSaved then raise;
        if EnteredInstall or (ReadState = tsInstalling) then
        begin
          if (Settled or (E is EInstallNotStarted)) and not (E is EInstallUncertain) and
            MarkerOwned then
          begin
            RecordInstallerOutcome(False);
            if not FinishSettledInstaller then
              raise EInstallUncertain.Create('Cannot persist the failed installation phase');
            RestoreSettledTransition(nil, nil, '');
          end
          else
            CommitState(tsRecoveryRequired, 'Local cutover failed after entering INSTALLING');
        end
        else
        begin
          if MarkerOwned and not DeleteFileW(PWideChar(MarkerPath)) then
          begin
            CommitState(tsRecoveryRequired, 'Cannot clear pre-launch installer marker');
            raise;
          end;
          try
            RestoreHistoricalService(Service, InitialState);
          except
            CommitState(tsRecoveryRequired, 'Cannot restore historical service after pre-launch failure');
            raise;
          end;
          CommitState(tsAborted);
        end;
        raise;
      end;
    end;
  finally
    Service.Free;
  end;
end;

function TTransitionStore.RunFixtureOrchestrator(const Service, Scenario, InstallerHash: string;
  Timeout: DWORD; const Metadata: TLocalMetadata; const RestoreScope, InstalledFiles: TBackupPaths;
  RejectPrecheck: Boolean; AfterBackup: TFixtureBackupCheckpoint): Boolean;
var
  PrecheckJournal, CutoverJournal: Boolean;
begin
  if not FIsolated or (Pos('PADIT_BackupTest_', Service) <> 1) or (ReadState <> tsPrecheck) then
    raise ETransitionState.Create('Fixture orchestration requires an isolated PRECHECK and test service');
  if RejectPrecheck then
  begin
    RecordPrecheckFailure('Fixture precheck rejected');
    raise ETransitionState.Create('Fixture precheck rejected');
  end;
  PrecheckJournal := RecordLocalMetadata(Metadata);
  PrecheckJournal := CommitState(tsPrepared) and PrecheckJournal;
  CutoverJournal := RunFixtureCutover(UnicodeString(Service), UnicodeString(Scenario),
    InstallerHash, Timeout, RestoreScope, InstalledFiles, AfterBackup);
  Result := PrecheckJournal and CutoverJournal;
end;

function TTransitionStore.RunFixtureCutover(const Service, Scenario: UnicodeString;
  const InstallerHash: string; Timeout: DWORD; const RestoreScope, InstalledFiles: TBackupPaths;
  AfterBackup: TFixtureBackupCheckpoint): Boolean;
var
  Data, Source: TJSONObject;
  State: TTransitionState;
  InstallerPath, InstallDir, KeyPath, CertPath, ConfigPath, DatabasePath: UnicodeString;
  Installer, Key, Cert, Marker: THandle;
  Code, InitialState: DWORD;
  PhaseJournal, BackupJournal, Ambiguous, MarkerOwned: Boolean;
  Port: Integer;
  Lines: TStringList;
  Ini: TMemIniFile;
  Arguments, FixtureDir: UnicodeString;
begin
  if not FIsolated or (Pos('PADIT_BackupTest_', Service) <> 1) then
    raise ETransitionState.Create('Cutover is limited to an isolated fixture service');
  if (Scenario <> 'nominal') and (Scenario <> 'exit') and
     (Scenario <> 'timeout') and (Scenario <> 'invalid') then
    raise ETransitionState.Create('Unknown cutover fixture scenario');
  State := ReadState;
  if (State = tsInstalling) or InstallerPending then
    raise ETransitionState.Create('Prior installer outcome is uncertain; do not retry or roll back');
  if not (State in [tsPrepared, tsBackupVerified]) then
    raise ETransitionState.Create('Cutover requires PREPARED or BACKUP_VERIFIED');
  FixtureDir := IncludeTrailingPathDelimiter(ExtractFileDir(ExcludeTrailingPathDelimiter(FRoot)));
  Data := Load;
  try
    Source := Data.Objects['source'];
    InstallDir := UTF8Decode(Field(Source, 'install_dir', jtString).AsString);
    ConfigPath := UTF8Decode(Field(Source, 'config_path', jtString).AsString);
    KeyPath := UTF8Decode(Field(Source, 'key_path', jtString).AsString);
    CertPath := UTF8Decode(Field(Source, 'certificate_path', jtString).AsString);
    DatabasePath := UTF8Decode(Field(Source, 'db_path', jtString).AsString);
    if not UnicodeSameText(InstallDir, FixtureDir + 'agent') or
       not UnicodeSameText(ConfigPath, InstallDir + '\wapt-get.ini') or
       not UnicodeSameText(KeyPath, InstallDir + '\private\machine.pem') or
       not UnicodeSameText(CertPath, InstallDir + '\private\machine.crt') or
       not UnicodeSameText(Copy(ExpandFileName(DatabasePath), 1, Length(FixtureDir)), FixtureDir) then
      raise ETransitionState.Create('Cutover fixture paths do not match the isolated layout');
  finally
    Data.Free;
  end;
  BackupJournal := True;
  if State = tsPrepared then
  begin
    BackupJournal := RunBackup(Service);
    if Assigned(AfterBackup) then AfterBackup(FRoot + 'backup');
  end;
  Installer := INVALID_HANDLE_VALUE;
  Key := INVALID_HANDLE_VALUE;
  Cert := INVALID_HANDLE_VALUE;
  Ambiguous := False;
  MarkerOwned := False;
  Data := Load;
  try
    InitialState := Field(Data.Objects['backup'], 'service_initial_state', jtNumber).AsInteger;
    try
      if BackupServiceState(Service) <> SERVICE_STOPPED then
        raise ETransitionState.Create('Fixture service resumed before installer launch');
      RequireWaptIdle(0, SERVICE_STOPPED);
      InstallerPath := FRoot + 'staging\fixture-installer.exe';
      Installer := OpenStorageFile(InstallerPath, GENERIC_READ, FILE_SHARE_READ, OPEN_EXISTING);
      if (Installer = INVALID_HANDLE_VALUE) or (FileSHA256(Installer) <> InstallerHash) then
        raise ETransitionInstall.Create('Staged fixture installer failed the final SHA256 check');
      CheckLocalPath(KeyPath);
      CheckLocalPath(CertPath);
      Key := CreateFileW(PWideChar(KeyPath), GENERIC_READ, FILE_SHARE_READ, nil, OPEN_EXISTING,
        FILE_FLAG_OPEN_REPARSE_POINT, 0);
      Cert := CreateFileW(PWideChar(CertPath), GENERIC_READ, FILE_SHARE_READ, nil, OPEN_EXISTING,
        FILE_FLAG_OPEN_REPARSE_POINT, 0);
      if (Key = INVALID_HANDLE_VALUE) or (Cert = INVALID_HANDLE_VALUE) then
        raise ETransitionInstall.Create('Cannot protect fixture identity during cutover');
      Marker := OpenStorageFile(FRoot + 'staging\installer.pending', GENERIC_WRITE, 0, CREATE_NEW);
      if Marker = INVALID_HANDLE_VALUE then
        raise ETransitionInstall.Create('Cannot create protected installer uncertainty marker');
      MarkerOwned := True;
      try
        if not FlushFileBuffers(Marker) then
          raise ETransitionInstall.Create('Cannot flush installer uncertainty marker');
      finally
        CloseHandle(Marker);
      end;
      PhaseJournal := Advance(tsInstalling);
      State := tsInstalling;
      Arguments := 'fixture-install ' + Scenario + ' "' + InstallDir + '"';
      try
        Code := RunLockedInstaller(InstallerPath, Arguments, Timeout);
        CheckSetupExit(Code);
      except
        on E: EInstallUncertain do
        begin
          Ambiguous := True;
          TryLog('ERROR INSTALLING: ' + E.Message);
          raise;
        end;
      end;
      if not DeleteFileW(PWideChar(FRoot + 'staging\installer.pending')) then
      begin
        Ambiguous := True;
        raise EInstallUncertain.Create('Cannot clear the installer uncertainty marker');
      end;
      MarkerOwned := False;
      Result := CommitState(tsVerifying) and PhaseJournal and BackupJournal;
      State := tsVerifying;
      if (BackupServiceState(Service) <> SERVICE_STOPPED) or
        (ReadDocument(InstallDir + '\padit-fixture.txt') <> 'PADIT fixture verified') then
        raise ETransitionInstall.Create('Local fixture verification failed');
    except
      on E: Exception do
      begin
        if Key <> INVALID_HANDLE_VALUE then CloseHandle(Key);
        if Cert <> INVALID_HANDLE_VALUE then CloseHandle(Cert);
        Key := INVALID_HANDLE_VALUE;
        Cert := INVALID_HANDLE_VALUE;
        if not Ambiguous then
        begin
          if MarkerOwned and not DeleteFileW(PWideChar(FRoot + 'staging\installer.pending')) then
            raise EInstallUncertain.Create('Cannot clear the installer uncertainty marker');
          if State in [tsInstalling, tsVerifying] then
          begin
            TryLog('ERROR CUTOVER: ' + E.Message);
            RunRollback(RestoreScope, InstalledFiles, Service);
          end
          else
          begin
            try
              RestoreBackupService(Service, InitialState);
              if InitialState = SERVICE_RUNNING then
              begin
                Lines := TStringList.Create;
                Ini := TMemIniFile.Create('');
                try
                  Lines.Text := RawByteString(ReadDocument(ConfigPath));
                  Ini.SetStrings(Lines);
                  if not TryStrToInt(Ini.ReadString('global', 'waptservice_port', '8088'), Port)
                    or (Port < 1) or (Port > 65535) then
                    raise ETransitionInstall.Create('Invalid fixture service port');
                  RequireWaptIdle(Port, BackupServiceState(Service));
                finally
                  Ini.Free;
                  Lines.Free;
                end;
              end;
            except
              CommitState(tsRecoveryRequired, 'Cannot restore fixture service after pre-launch failure');
              raise;
            end;
            TryLog('ERROR CUTOVER: ' + E.Message);
            CommitState(tsAborted);
          end;
        end;
        raise;
      end;
    end;
  finally
    if Key <> INVALID_HANDLE_VALUE then CloseHandle(Key);
    if Cert <> INVALID_HANDLE_VALUE then CloseHandle(Cert);
    if Installer <> INVALID_HANDLE_VALUE then CloseHandle(Installer);
    Data.Free;
  end;
end;

function TTransitionStore.RunRollback(const RestoreScope, InstalledFiles: TBackupPaths;
  const IsolatedService: UnicodeString): Boolean;
begin
  if (not FIsolated) and (ReadState = tsInstalling) then
    raise ETransitionState.Create('Installer outcome remains uncertain; rollback blocked');
  Result := RestoreSettledTransition(RestoreScope, InstalledFiles, IsolatedService);
end;

function TTransitionStore.RestoreSettledTransition(const RestoreScope, InstalledFiles: TBackupPaths;
  const IsolatedService: UnicodeString): Boolean;
var
  Data, Source, Manifest, Plan: TJSONObject;
  ActiveScope, ActiveAdditions: TBackupPaths;
  Previous: TTransitionState;
  BackupRoot, InstallDir, ConfigPath, Database, Cache, Service, Edition, Path,
    FixtureRoot: UnicodeString;
  TransitionID, Digest, Diagnostic: string;
  InitialState, Status: DWORD;
  Body: RawByteString;
  PlanDigest, Approved: string;
  Payload, ProofDir, PackagesDir: UnicodeString;
  StartedJournal: Boolean;
  Port: Integer;
  Lines: TStringList;
  Ini: TMemIniFile;

  procedure ReadConfig;
  begin
    Lines.Text := RawByteString(ReadDocument(ConfigPath));
    Ini.Clear;
    Ini.SetStrings(Lines);
    if not TryStrToInt(Ini.ReadString('global', 'waptservice_port', '8088'), Port) or
      (Port < 1) or (Port > 65535) then
      raise ETransitionState.Create('Invalid local WAPT service port');
  end;

begin
  if InstallerPending then
    raise ETransitionState.Create('Installer outcome remains uncertain; rollback blocked');
  if FIsolated then
  begin
    if Pos('PADIT_BackupTest_', IsolatedService) <> 1 then
      raise ETransitionState.Create('Rollback requires a dedicated fixture service');
    Service := IsolatedService;
    FixtureRoot := IncludeTrailingPathDelimiter(ExtractFileDir(ExcludeTrailingPathDelimiter(FRoot)));
    for Path in RestoreScope do
      if not UnicodeSameText(Copy(ExpandFileName(Path), 1, Length(FixtureRoot)), FixtureRoot) then
        raise ETransitionState.Create('Isolated rollback scope is outside its fixture');
  end
  else
  begin
    if IsolatedService <> '' then raise ETransitionState.Create('Unexpected fixture service override');
    Service := 'WAPTService';
  end;
  Data := Load;
  if Data = nil then raise ETransitionState.Create('No transition is available for rollback');
  try
    RequireRemoteRollbackAllowed(Data);
    Previous := ParseState(Data.Strings['state']);
    if not (Previous in [tsInstalling, tsVerifying, tsRollingBack]) then
      raise ETransitionState.Create('Rollback requires INSTALLING, VERIFYING or ROLLING_BACK');
    try
      Source := Data.Objects['source'];
      InstallDir := UTF8Decode(Field(Source, 'install_dir', jtString).AsString);
      ConfigPath := UTF8Decode(Field(Source, 'config_path', jtString).AsString);
      Database := UTF8Decode(Field(Source, 'db_path', jtString).AsString);
      Cache := IncludeTrailingPathDelimiter(ExtractFileDir(ConfigPath)) + 'cache';
      TransitionID := Data.Strings['transition_id'];
      Digest := Data.Objects['backup'].Strings['sha256'];
      BackupRoot := FRoot + 'backup';
      Manifest := LoadVerifiedBackup(BackupRoot, TransitionID, Digest);
      try
        InitialState := Field(Data.Objects['backup'], 'service_initial_state', jtNumber).AsInteger;
        if Manifest.Integers['service_initial_state'] <> Integer(InitialState) then
          raise ETransitionState.Create('Initial service state differs from verified backup');
        if FIsolated then
        begin
          ActiveScope := RestoreScope;
          ActiveAdditions := InstalledFiles;
        end
        else
        begin
          Plan := ReadLocalRestorePlan(Data);
          try
            LocalRestorePlanPaths(Plan, ActiveScope, ActiveAdditions);

          finally
            Plan.Free;
          end;
        end;
        CheckRestorePaths(Manifest, ActiveScope, ExcludeTrailingPathDelimiter(FRoot), InstallDir, Cache, ActiveAdditions);
        Lines := TStringList.Create;
        Ini := TMemIniFile.Create('');
        try
          if not FIsolated then RequireScheduledWaptIdle(InstallDir);
          Status := BackupServiceState(Service, True);
          if Status = SERVICE_RUNNING then ReadConfig else Port := 8088;
          if Status = 0 then RequireWaptIdle(Port, SERVICE_STOPPED)
          else RequireWaptIdle(Port, Status);
          StartedJournal := True;
          if Previous <> tsRollingBack then StartedJournal := CommitState(tsRollingBack);
          if Status <> 0 then StopBackupService(Service);
          RequireWaptIdle(Port, SERVICE_STOPPED);
          if not FIsolated then
          begin
            RequireRollbackProcessesIdle;
            RequireScheduledWaptIdle(InstallDir);
          end;
          if not FIsolated then
          begin
            Plan := ReadLocalRestorePlan(Data);
            try
              PlanDigest := Data.Strings['restore_plan_sha256'];
              Approved := Data.Strings['payload_sha256'];
              Payload := FRoot + 'staging\payload';
              ProofDir := FRoot + 'staging';
              Body := RequireApprovedAgentInventory(Payload, Approved);
              PackagesDir := ExtractFileDir(PlanPackageCA(Plan));
              ReconcileInnoFiles(Plan, Body, PlanDigest, TransitionID, ProofDir, True);
              ReconcileInnoDirectories(Plan, PlanDigest, TransitionID, ProofDir, True);
              ReconcileSitePackagesTree(Plan, PlanDigest, TransitionID, ProofDir, True);
              PublishTransitionTrustFiles(Plan, PlanDigest, TransitionID, ProofDir, Payload, PackagesDir, True);
              RequireNoUnattributedAdditions(Plan);
              CompensateProductUninstall(InstallDir, Payload, Approved, TransitionID, PlanDigest);
            finally
              Plan.Free;
            end;
          end;
          RestoreVerifiedFiles(BackupRoot, InstallDir, Cache, TransitionID, Digest, ActiveScope, ActiveAdditions);
          if not FIsolated then
          begin
            RequireRollbackProcessesIdle;
            RequireScheduledWaptIdle(InstallDir);
          end;
          RestoreWaptServiceConfig(BackupRoot, Service, Manifest.Arrays['entries']);
          if FIsolated then RestoreWaptRegistry(BackupRoot, Manifest.Arrays['entries'], Service)
          else
          begin
            RestoreWaptRegistry(BackupRoot, Manifest.Arrays['entries']);
            RestoreWaptPath(BackupRoot, InstallDir, Manifest.Arrays['entries']);
          end;
          RestoreWaptTasks(BackupRoot, InstallDir, Service, Manifest.Arrays['entries']);
          ReadConfig;
          VerifyBackupDatabase(Database);
          if not FIsolated then
          begin
            if not RegistryValue('SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\WAPT_is1',
              'DisplayName', KEY_WOW64_32KEY, Edition) and
              not RegistryValue('SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\WAPT_is1',
              'DisplayName', KEY_WOW64_64KEY, Edition) then
              raise ETransitionState.Create('Historical uninstall registration is missing');
            if HistoricalCommunityVersion(IncludeTrailingPathDelimiter(InstallDir) + 'wapt-get.exe',
              Edition) <> Source.Strings['agent_version'] then
              raise ETransitionState.Create('Restored historical agent version differs from state');
            if NormalURL(Ini.ReadString('global', 'wapt_server', '')) <> Source.Strings['url'] then
              raise ETransitionState.Create('Restored historical server URL differs from state');
            CheckHistoricalIdentity(UTF8Decode(Field(Source, 'certificate_path', jtString).AsString),
              UTF8Decode(Field(Source, 'key_path', jtString).AsString), Data.Objects['host'].Strings['uuid']);
          end;
          RestoreBackupService(Service, InitialState);
          if InitialState = SERVICE_RUNNING then RequireWaptIdle(Port, BackupServiceState(Service));
          Result := CommitState(tsRolledBack) and StartedJournal;
          if not FIsolated then
            try
              RetireHistoricalRelay(FRoot, UnicodeString(TransitionID), True);
            except
              on E: Exception do
                Result := TryLog('ERROR rollback task cleanup: ' + E.Message) and False;
            end;
        finally
          Ini.Free;
          Lines.Free;
        end;
      finally
        Manifest.Free;
      end;
    except
      on E: Exception do
      begin
        Diagnostic := 'Rollback failed while restoring or verifying historical WAPT';
        if (E is ETransitionBackup) or (E is ETransitionState) or (E is ELocalPrecheck) or
          (E is ESecurityPrecheck) then Diagnostic := Copy(E.Message, 1, 500);
        CommitState(tsRecoveryRequired, Diagnostic);
        raise;
      end;
    end;
  finally
    Data.Free;
  end;
end;

function TTransitionStore.RunFullPrecheck(const Policy: TTransitionSignerPolicy): Boolean;
var
  Metadata: TLocalMetadata;
  PackagePath: UnicodeString;
  LocalJournal, FinalJournal: Boolean;
  Data: TJSONObject;
  ApprovedDigest: string;
  EffectivePolicy: TTransitionSignerPolicy;
  Locks: TPayloadLocks;
begin
  if ReadState <> tsPrecheck then
    raise ETransitionState.Create('A pending PRECHECK state is required');
  PackagePath := FRoot + 'staging\payload';
  try
    CheckStorageTree(PackagePath);
  except
    RecordPrecheckFailure('Cannot validate protected transition payload directory');
    raise;
  end;
  try
    Data := Load;
    try
      ApprovedDigest := Data.Get('payload_sha256', '');
    finally
      Data.Free;
    end;
    EffectivePolicy := Policy;
    if not FIsolated then
    begin
      LockVerifiedPayload(PackagePath, ApprovedDigest, Locks);
      try
        EffectivePolicy := LoadTransitionSignerPolicy(PackagePath);
      except
        ReleasePayload(Locks);
        raise;
      end;
    end;
    try
      LocalJournal := RunLocalPrecheck(Self, PackagePath, Metadata);
      CheckTransitionSecurity(PackagePath, Metadata, EffectivePolicy, ApprovedDigest);
    finally
      if not FIsolated then ReleasePayload(Locks);
    end;
  except
    on E: Exception do
    begin
      if ReadState = tsPrecheck then
        if (E is ESecurityPrecheck) or (E is ELocalPrecheck) or (E is EHandoff) then
          RecordPrecheckFailure(E.Message)
        else
          RecordPrecheckFailure('Cryptographic or HTTPS precheck failed');
      raise;
    end;
  end;
  FinalJournal := CommitState(tsPrepared);
  Result := LocalJournal and FinalJournal;
end;

function TTransitionStore.ConfirmFixture(const Service: UnicodeString; const ServerURL, UUID, Version,
  ExpectedDigest, ReceivedDigest: string): Boolean;
var
  Data: TJSONObject;
  Lines: TStringList;
  Ini: TMemIniFile;
  Port: Integer;
begin
  if not FIsolated or (Pos('PADIT_BackupTest_', Service) <> 1) then raise ETransitionState.Create('Confirmation adapter is restricted to isolated fixtures');
  if InstallerPending then raise ETransitionState.Create('Installer outcome is uncertain');
  Data := Load;
  try
    if (Data = nil) or (ParseState(Data.Strings['state']) <> tsVerifying) then
      raise ETransitionState.Create('Confirmation requires VERIFYING');
    if not IsSafeServerURL(ServerURL) or (Pos('https://', ServerURL) <> 1) or
      (ServerURL <> Data.Objects['target'].Strings['url']) or
      (UUID = '') or (UUID <> Data.Objects['host'].Strings['uuid']) or
      (Pos('1.8.3.', Version) <> 1) or (Version <> Data.Objects['target'].Strings['agent_version']) or
      not IsConfirmationDigest(ExpectedDigest) or (ExpectedDigest <> ReceivedDigest) then
      raise ETransitionState.Create('Fixture confirmation does not match transition identity or fresh inventory');
    Lines := TStringList.Create;
    Ini := TMemIniFile.Create('');
    try
      Lines.Text := RawByteString(ReadDocument(UTF8Decode(Data.Objects['source'].Strings['config_path'])));
      Ini.SetStrings(Lines);
      if not TryStrToInt(Ini.ReadString('global', 'waptservice_port', '8088'), Port) or
        (Port < 1) or (Port > 65535) then raise ETransitionState.Create('Invalid fixture service port');
      RestoreBackupService(Service, SERVICE_RUNNING);
      RequireWaptIdle(Port, BackupServiceState(Service));
    finally
      Ini.Free;
      Lines.Free;
    end;
    Result := CommitState(tsCompleted, '', '', 0, ReceivedDigest);
  finally
    Data.Free;
  end;
end;

function TTransitionStore.CommitState(Next: TTransitionState; const Diagnostic, BackupDigest: string;
  InitialServiceState: DWORD; const InventoryDigest: string): Boolean;
var
  Data, Confirmation: TJSONObject;
  Current: TTransitionState;
  Stamp, EventText: string;
begin
  try
    Data := Load;
    try
      if Data = nil then
        raise ETransitionState.Create('No transition state exists');
      Current := ParseState(Data.Strings['state']);
      EventText := StateNames[Current] + ' -> ' + StateNames[Next];
      if not CanAdvance(Current, Next) then
        raise ETransitionState.Create('Forbidden transition: ' + EventText);
      Data.Strings['state'] := StateNames[Next];
      Data.Strings['previous_state'] := StateNames[Current];
      Stamp := UtcNow;
      if Stamp > Data.Strings['updated_at'] then
        Data.Strings['updated_at'] := Stamp;
      if IsFailure(Next) then
        Data.Strings['last_error'] := StateNames[Next];
      if (IsFailure(Next) or (Next = tsAborted)) and (Diagnostic <> '') then
      begin
        Data.Strings['last_error'] := Diagnostic;
        EventText := EventText + ' (' + Diagnostic + ')';
      end;
      if Next = tsBackupInProgress then
        Data.Objects['backup'].Integers['service_initial_state'] := InitialServiceState;
      if Next = tsBackupVerified then
      begin
        Data.Objects['backup'].Booleans['verified'] := True;
        Data.Objects['backup'].Strings['manifest'] := 'backup/manifest.json';
        Data.Objects['backup'].Strings['sha256'] := BackupDigest;
      end;
      if Next = tsCompleted then
      begin
        Confirmation := TJSONObject.Create;
        Data.Add('confirmation', Confirmation);
        Confirmation.Add('inventory_sha256', InventoryDigest);
        Confirmation.Add('confirmed_at', Stamp);
      end;
      Save(Data);
    finally
      Data.Free;
    end;
  except
    on E: Exception do
    begin
      TryLog('ERROR Advance: ' + E.Message);
      raise;
    end;
  end;
  if IsFailure(Next) or ((Next = tsAborted) and (Diagnostic <> '')) then
    Result := TryLog('ERROR STATE ' + EventText)
  else
    Result := TryLog('STATE ' + EventText);
end;

end.
