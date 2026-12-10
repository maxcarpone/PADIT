unit transitionrestore;

{$mode objfpc}{$H+}

interface

uses Windows, SysUtils, Classes, fpjson, transitionbackup;

// The caller owns the trusted destination scope, recorded installer additions and service quiescence.
procedure RestoreVerifiedFiles(const BackupRoot, InstallDir, CacheDir: UnicodeString;
  const TransitionID, Digest: string; const Scope, InstalledFiles: TBackupPaths;
  DeferredFiles: TStrings = nil);
procedure CheckRestorePaths(Manifest: TJSONObject; const Scope: TBackupPaths;
  const StoreRoot, InstallDir, CacheDir: UnicodeString; const InstalledFiles: TBackupPaths);
function BuildLocalRestorePlan(Inventory, Backup: TJSONObject; const StoreRoot, InstallDir,
  ConfigPath, PackagesDir, CacheDir, Database, KeyPath, CertPath: UnicodeString;
  const HTTPSDigest, PackageDigest: string): TJSONObject;
function VerifyLocalRestorePlan(const Raw: RawByteString; const PlanDigest, TransitionID, Approved,
  InventoryDigest, InstallerDigest, BackupDigest: string; const InstallDir: UnicodeString;
  const InventoryBodyDigest: string = ''): TJSONObject;
procedure LocalRestorePlanPaths(Plan: TJSONObject; out Scope, InstalledFiles: TBackupPaths);
// Keep the returned handle open while Inno uses the map. Publish the attributed
// directories before the individual files, and reverse that order on rollback.
function OpenInnoContentMap(Plan: TJSONObject; const InventoryRaw: RawByteString;
  const PlanDigest, Attempt: string; const ProofDir: UnicodeString; Prepare: Boolean;
  out MapPath: UnicodeString; out Digest: string): THandle;
procedure ReconcileInnoDirectories(Plan: TJSONObject; const PlanDigest, Attempt: string;
  const ProofDir: UnicodeString; Rollback: Boolean);
procedure ReconcileInnoFiles(Plan: TJSONObject; const InventoryRaw: RawByteString;
  const PlanDigest, Attempt: string; const ProofDir: UnicodeString; Rollback: Boolean);
procedure RequireHistoricalUninstallSlot(Paths: TJSONArray; const InstallDir, Executable: UnicodeString; Entries: TJSONArray);
procedure RequireNoUnattributedAdditions(Plan: TJSONObject);
procedure PrepareRestorePublication(Plan: TJSONObject; const PlanDigest, Attempt, ExpectedSHA256: string;
  const ProofDir, Destination: UnicodeString; Source: THandle);
procedure SealExtractedRestoreFile(Plan: TJSONObject; const PlanDigest, Attempt, ExpectedSHA256: string;
  const ProofDir, Destination: UnicodeString; const StageName: string);
procedure PublishPreparedRestoreFile(Plan: TJSONObject; const PlanDigest, Attempt, ExpectedSHA256: string;
  const ProofDir, Destination: UnicodeString);
procedure RollbackRestorePublication(Plan: TJSONObject; const PlanDigest, Attempt, ExpectedSHA256: string;
  const ProofDir, Destination: UnicodeString);
procedure RollbackInnoTrustFiles(Plan: TJSONObject; const HTTPSCA, PackageCA: UnicodeString);

procedure RequireInstallPublicationCoverage(Plan, Backup: TJSONObject; const InventoryRaw: RawByteString;
  const PlanDigest, Attempt: string; const ProofDir, PackageCA: UnicodeString;
  const HTTPSDigest, PackageDigest: string);
procedure VerifyUnsealedSitePackagesRollback(Plan, Backup: TJSONObject; const PlanDigest, Attempt: string;
  const ProofDir: UnicodeString);
procedure SealSitePackagesTree(Plan, Backup, Inventory: TJSONObject; const PlanDigest, Attempt: string;
  const ProofDir: UnicodeString; const Excluded: TBackupPaths);
procedure ReconcileSitePackagesTree(Plan: TJSONObject; const PlanDigest, Attempt: string;
  const ProofDir: UnicodeString; Rollback: Boolean);

implementation

uses jsonparser, transitionstorage, transitionsecurity, transitionhandoff,
  transitionbackupwindows, transitionprecheck;

const
  FileMetadata = FILE_ATTRIBUTE_READONLY or FILE_ATTRIBUTE_HIDDEN or
    FILE_ATTRIBUTE_SYSTEM or FILE_ATTRIBUTE_ARCHIVE or FILE_ATTRIBUTE_NOT_CONTENT_INDEXED;
  OwnerGroupDacl = OWNER_SECURITY_INFORMATION or GROUP_SECURITY_INFORMATION or DACL_SECURITY_INFORMATION;

function SddlToDescriptor(Text: PWideChar; Revision: DWORD;
  out Descriptor: PSECURITY_DESCRIPTOR; Size: PDWORD): BOOL; stdcall;
  external 'advapi32.dll' name 'ConvertStringSecurityDescriptorToSecurityDescriptorW';

type
  TFileBasicMetadata = record
    Created, Accessed, Written, Changed: Int64;
    Attributes, Padding: DWORD;
  end;

function SetFileInformation(Handle: THandle; InfoClass: Integer; Data: Pointer; Size: DWORD): BOOL; stdcall;
  external 'kernel32.dll' name 'SetFileInformationByHandle';

procedure Require(Condition: Boolean; const Diagnostic: string);
begin
  if not Condition then raise ETransitionBackup.Create(Diagnostic);
end;

function Below(const Path, Parent: UnicodeString): Boolean;
begin
  Result := UnicodeSameText(Path, Parent) or UnicodeSameText(
    Copy(Path, 1, Length(IncludeTrailingPathDelimiter(Parent))),
    IncludeTrailingPathDelimiter(Parent));
end;

// An ASCII ordinal key keeps TStringList independent of its ANSI code page.
// Four digits per UTF-16 unit preserve distinct Windows path names and order.
function PathKey(const Path: UnicodeString): string;
var
  I: Integer;
  UnitHex: string;
begin
  SetLength(Result, Length(Path) * 4);
  for I := 1 to Length(Path) do
  begin
    UnitHex := IntToHex(Ord(Path[I]), 4);
    Move(UnitHex[1], Result[(I - 1) * 4 + 1], 4);
  end;
end;

function PathFromKey(const Key: string): UnicodeString;
var
  I: Integer;
begin
  SetLength(Result, Length(Key) div 4);
  for I := 1 to Length(Result) do
    Result[I] := WideChar(StrToInt('$' + Copy(Key, (I - 1) * 4 + 1, 4)));
end;

function Attributes(const Path: UnicodeString): DWORD;
var
  Code: DWORD;
begin
  Result := GetFileAttributesW(PWideChar(Path));
  if Result = INVALID_FILE_ATTRIBUTES then
  begin
    Code := Windows.GetLastError;
    case Code of
      ERROR_FILE_NOT_FOUND, ERROR_PATH_NOT_FOUND: Exit;
    end;
    raise ETransitionBackup.CreateFmt('Cannot inspect restoration path "%s" (GetFileAttributesW, Win32 %d)',
      [UTF8Encode(Path), Code]);
  end;
  Require((Result and (FILE_ATTRIBUTE_REPARSE_POINT or FILE_ATTRIBUTE_ENCRYPTED)) = 0,
    'Unsupported reparse point or encrypted restoration path: ' + UTF8Encode(Path));
end;

procedure ValidatePath(const Path: UnicodeString; IsDirectory: Boolean);

  function Inspect(const Part: UnicodeString; Directory: Boolean): Boolean;
  var
    Parent: UnicodeString;
    Attr: DWORD;
  begin
    Require((ExtractFileName(Part) <> '') and
      not (Part[Length(Part)] in [' ', '.']) and (Pos(#0, Part) = 0),
      'Invalid restoration path component: ' + UTF8Encode(Part));
    Parent := ExcludeTrailingPathDelimiter(ExtractFileDir(Part));
    if Length(Parent) > 2 then
      if not Inspect(Parent, True) then Exit(False);
    Attr := Attributes(Part);
    Result := Attr <> INVALID_FILE_ATTRIBUTES;
    if Result then Require(((Attr and FILE_ATTRIBUTE_DIRECTORY) <> 0) = Directory,
      'Restoration path has an unexpected type: ' + UTF8Encode(Part));
  end;

begin
  Require((Length(Path) > 3) and ((Path[1] in ['A'..'Z', 'a'..'z'])) and
    (Copy(Path, 2, 2) = ':\') and UnicodeSameText(ExpandFileName(Path), Path) and
    (Pos('/', Path) = 0) and (Pos(':', Copy(Path, 3, MaxInt)) = 0),
    'Restoration path must be a canonical local drive path: ' + UTF8Encode(Path));
  Inspect(Path, IsDirectory);
end;

function Original(Entry: TJSONObject): UnicodeString;
begin
  Result := UTF8Decode(Entry.Strings['source']);
end;

procedure CheckRestorePaths(Manifest: TJSONObject; const Scope: TBackupPaths;
  const StoreRoot, InstallDir, CacheDir: UnicodeString; const InstalledFiles: TBackupPaths);
var
  Entries: TJSONArray;
  Entry: TJSONObject;
  Path, Root, Candidate: UnicodeString;
  Found: Boolean;
  I: Integer;
  Destinations: TStringList;
  Descriptor: PSECURITY_DESCRIPTOR;
begin
  Entries := Manifest.Arrays['entries'];
  Destinations := TStringList.Create;
  Destinations.UseLocale := False;
  try
    Destinations.Sorted := True;
    Destinations.CaseSensitive := True;
    for I := 0 to Entries.Count - 1 do
    begin
      Entry := Entries.Objects[I];
      if Entry.Find('artifact') <> nil then Continue;
      Path := Original(Entry);
      ValidatePath(Path, Entry.Booleans['directory']);
      Found := False;
      for Root in Scope do
        if Below(Path, Root) then Found := True;
      Require(Found and not Below(Path, StoreRoot) and not Below(StoreRoot, Path) and
        not Below(Path, CacheDir), 'Restoration path is outside the approved scope');
      Require(Destinations.IndexOf(PathKey(UnicodeLowerCase(Path))) < 0,
        'Duplicate original restoration path');
      Destinations.Add(PathKey(UnicodeLowerCase(Path)));
      Require((Entry.QWords['attributes'] and not QWord(FileMetadata or
        FILE_ATTRIBUTE_DIRECTORY or FILE_ATTRIBUTE_NORMAL)) = 0,
        'Validate original NTFS attributes: unsupported flags for ' + UTF8Encode(Path));
      Require(SddlToDescriptor(PWideChar(UTF8Decode(Entry.Strings['sddl'])), 1, Descriptor, nil),
        'Decode original NTFS permissions: invalid descriptor for ' + UTF8Encode(Path));
      LocalFree(HLOCAL(Descriptor));
    end;
    for Candidate in InstalledFiles do
    begin
      ValidatePath(Candidate, False);
      Found := False;
      for Root in Scope do
        if Below(Candidate, Root) then Found := True;
      Require((Below(Candidate, InstallDir) or (Found and
        UnicodeSameText(ExtractFileName(Candidate), 'padit-transition-packages.pem'))) and
        not UnicodeSameText(Candidate, InstallDir) and
        not Below(Candidate, CacheDir) and not Below(Candidate, StoreRoot),
        'Removal is outside the installation or overlaps protected data');
      Require(Destinations.IndexOf(PathKey(UnicodeLowerCase(Candidate))) < 0,
        'Removal would delete a historical object');
    end;
  finally
    Destinations.Free;
  end;
end;

const
  UninstallPatterns: array[0..2] of UnicodeString = ('unins???.exe', 'unins???.dat', 'unins???.msg');

function BuildLocalRestorePlan(Inventory, Backup: TJSONObject; const StoreRoot, InstallDir,
  ConfigPath, PackagesDir, CacheDir, Database, KeyPath, CertPath: UnicodeString;
  const HTTPSDigest, PackageDigest: string): TJSONObject;
var
  Existing, Candidates, Directories: TStringList;
  Objects, Effects, Files: TJSONArray;
  Entry, Effect, ProofInputs, Replacements: TJSONObject;
  Scope: TBackupPaths;
  Path, Name: UnicodeString;
  I, J: Integer;

  procedure CheckDestination(const Destination: UnicodeString; Directory: Boolean);
  begin
    ValidatePath(Destination, Directory);
    Require(not Below(Destination, CacheDir) and not Below(Destination, StoreRoot) and
      not Below(StoreRoot, Destination) and (Directory or
      (not UnicodeSameText(Destination, Database) and not UnicodeSameText(Destination, KeyPath) and
       not UnicodeSameText(Destination, CertPath))), 'Installation destination overlaps protected historical data');
  end;

  procedure RequireCovered(const Destination: UnicodeString; Directory: Boolean);
  var
    Index: Integer;
  begin
    CheckDestination(Destination, Directory);
    Index := Existing.IndexOf(PathKey(UnicodeLowerCase(Destination)));
    Require((Index >= 0) and
      (TJSONObject(Existing.Objects[Index]).Booleans['directory'] = Directory),
      'Historical installation destination is not covered by the verified backup: ' + UTF8Encode(Destination));
  end;

  function Resolve(const Relative: UnicodeString): UnicodeString;
  begin
    Require((Copy(Relative, 1, 6) = '{app}\') or (Relative = '{app}'),
      'Inventory destination outside the application directory');
    Result := InstallDir + Copy(Relative, 6, MaxInt);
    Require(Below(Result, InstallDir), 'Inventory destination escapes the application directory');
  end;

  procedure CheckDirectory(const Destination: UnicodeString);
  var
    Parent: UnicodeString;
  begin
    CheckDestination(Destination, True);
    if Attributes(Destination) <> INVALID_FILE_ATTRIBUTES then
      RequireCovered(Destination, True)
    else
    begin
      Require(Existing.IndexOf(PathKey(UnicodeLowerCase(Destination))) < 0,
        'Historical directory disappeared after backup');
      Directories.Add(PathKey(Destination));
      Parent := ExtractFileDir(Destination);
      if not UnicodeSameText(Parent, InstallDir) then
      begin
        Require(Below(Parent, InstallDir), 'New directory escapes the installation root');
        CheckDirectory(Parent);
      end;
    end;
  end;

  procedure CheckFile(const Destination: UnicodeString; const Digest: string);
  var
    Parent: UnicodeString;
  begin
    CheckDestination(Destination, False);
    Require(IsSHA256(Digest), 'Invalid inventory file digest');
    Require(not UnicodeSameText(Destination, ConfigPath), 'Static installer file overlaps historical configuration');
    if Attributes(Destination) <> INVALID_FILE_ATTRIBUTES then
    begin
      RequireCovered(Destination, False);
      if Replacements.Find(UTF8Encode(Destination), jtArray) = nil then
        Replacements.Add(UTF8Encode(Destination), TJSONArray.Create);
      Replacements.Arrays[UTF8Encode(Destination)].Add(Digest);
    end
    else
    begin
      Require(Existing.IndexOf(PathKey(UnicodeLowerCase(Destination))) < 0,
        'Historical file disappeared after backup');
      Candidates.Add(PathKey(Destination));
      if ProofInputs.Find(UTF8Encode(Destination), jtArray) = nil then
        ProofInputs.Add(UTF8Encode(Destination), TJSONArray.Create);
      ProofInputs.Arrays[UTF8Encode(Destination)].Add(Digest);
    end;
    Parent := ExcludeTrailingPathDelimiter(ExtractFileDir(Destination));
    while Below(Parent, InstallDir) and not UnicodeSameText(Parent, InstallDir) do
    begin
      CheckDirectory(Parent);
      Parent := ExcludeTrailingPathDelimiter(ExtractFileDir(Parent));
    end;
  end;

  procedure CheckDeletion(const Destination: UnicodeString; Recursive: Boolean);
  var
    Search: THandle;
    Item: TWin32FindDataW;
    Child: UnicodeString;
    ErrorCode: DWORD;
  begin
    if Recursive then
    begin
      CheckDestination(Destination, True);
      if Attributes(Destination) = INVALID_FILE_ATTRIBUTES then Exit;
      RequireCovered(Destination, True);
      Require(not Below(CacheDir, Destination) and not Below(Database, Destination) and
        not Below(ConfigPath, Destination) and not Below(KeyPath, Destination) and
        not Below(CertPath, Destination) and not Below(PackagesDir, Destination),
        'Runtime deletion overlaps historical data');
      Child := IncludeTrailingPathDelimiter(Destination);
      Search := FindFirstFileW(PWideChar(Child + '*'), Item);
    end
    else
    begin
      Child := IncludeTrailingPathDelimiter(ExtractFileDir(Destination));
      CheckDestination(ExcludeTrailingPathDelimiter(Child), True);
      if Attributes(ExcludeTrailingPathDelimiter(Child)) = INVALID_FILE_ATTRIBUTES then Exit;
      Search := FindFirstFileW(PWideChar(Destination), Item);
    end;
    if Search = INVALID_HANDLE_VALUE then
    begin
      Require(GetLastError = ERROR_FILE_NOT_FOUND, 'Cannot inspect an installer deletion or output rule');
      Exit;
    end;
    try
      repeat
        if (UnicodeString(Item.cFileName) = '.') or (UnicodeString(Item.cFileName) = '..') then Continue;
        if (Item.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY) <> 0 then
        begin
          Require(Recursive, 'Ambiguous directory matching installer file rule');
          CheckDeletion(Child + UnicodeString(Item.cFileName), True);
        end
        else
          RequireCovered(Child + UnicodeString(Item.cFileName), False);
      until not FindNextFileW(Search, Item);
      ErrorCode := GetLastError;
      Require(ErrorCode = ERROR_NO_MORE_FILES, 'Cannot enumerate installer deletion or output rule');
    finally
      Windows.FindClose(Search);
    end;
  end;

  function StringArray(List: TStringList): TJSONArray;
  var
    Index: Integer;
  begin
    Result := TJSONArray.Create;
    for Index := 0 to List.Count - 1 do Result.Add(UTF8Encode(PathFromKey(List[Index])));
  end;

begin
  Existing := TStringList.Create;
  Existing.UseLocale := False;
  Candidates := TStringList.Create;
  Candidates.UseLocale := False;
  Directories := TStringList.Create;
  Directories.UseLocale := False;
  Result := nil;
  ProofInputs := TJSONObject.Create;
  Replacements := TJSONObject.Create;
  try
    try
      Existing.Sorted := True;
      Existing.CaseSensitive := True;
      Existing.Duplicates := dupError;
      Candidates.Sorted := True;
      Candidates.Duplicates := dupIgnore;
      Directories.Sorted := True;
      Directories.Duplicates := dupIgnore;
      AddBackupSource(Scope, InstallDir);
      Objects := Backup.Arrays['entries'];
      for I := 0 to Objects.Count - 1 do
      begin
        Entry := Objects.Objects[I];
        if Entry.Find('artifact') <> nil then Continue;
        Path := Original(Entry);
        Existing.AddObject(PathKey(UnicodeLowerCase(Path)), Entry);
        if not Below(Path, InstallDir) then AddBackupSource(Scope, Path);
      end;
      CheckRestorePaths(Backup, Scope, StoreRoot, InstallDir, CacheDir, nil);
      CheckDeletion(InstallDir + '\lib\site-packages', True);
      RequireCovered(ConfigPath, False);
      RequireCovered(PackagesDir, True);
      RequireCovered(InstallDir, True);
      Effects := Inventory.Arrays['effects'];
      for I := 0 to Effects.Count - 1 do
      begin
        Effect := Effects.Objects[I];
        if Effect.Get('mode', '') = 'classic' then Continue;
        Name := UTF8Decode(Effect.Get('section', ''));
        if Name = 'files' then
        begin
          Files := Effect.Arrays['files'];
          for J := 0 to Files.Count - 1 do
            CheckFile(Resolve(UTF8Decode(Files.Strings[J])), Effect.Arrays['sha256'].Strings[J]);
          Files := Effect.Arrays['directories'];
          for J := 0 to Files.Count - 1 do CheckDirectory(Resolve(UTF8Decode(Files.Strings[J])));
        end
        else if Name = 'dirs' then CheckDirectory(Resolve(UTF8Decode(Effect.Strings['destination'])))
        else if Name = 'installdelete' then
          CheckDeletion(Resolve(UTF8Decode(Effect.Strings['destination'])), Effect.Strings['operation'] = 'filesandordirs')
        else Require((Name = 'uninstallrun') and (Effect.Get('mode', '') = 'uninstall'),
          'Uncovered Windows installer effect');
      end;
      CheckFile(InstallDir + '\padit-transition-https.cabundle', HTTPSDigest);
      CheckFile(PackagesDir + '\padit-transition-packages.pem', PackageDigest);
      for I := Low(UninstallPatterns) to High(UninstallPatterns) do
        CheckDeletion(IncludeTrailingPathDelimiter(InstallDir) + UninstallPatterns[I], False);
      Result := TJSONObject.Create;
      Files := TJSONArray.Create;
      Result.Add('scope', Files);
      for Path in Scope do Files.Add(UTF8Encode(Path));
      Result.Add('installed_candidates', StringArray(Candidates));
      Result.Add('candidate_sha256', ProofInputs);
      Result.Add('replacement_sha256', Replacements);
      Replacements := nil;
      ProofInputs := nil;
      Result.Add('new_directories', StringArray(Directories));
      Result.Add('install_dir', UTF8Encode(InstallDir));
      Files := TJSONArray.Create;
      Result.Add('historical_uninstall', Files);
      for I := 0 to Existing.Count - 1 do
      begin
        Path := Original(TJSONObject(Existing.Objects[I]));
        if UnicodeSameText(ExtractFileDir(Path), InstallDir) and
          UnicodeSameText(Copy(ExtractFileName(Path), 1, 5), 'unins') then Files.Add(UTF8Encode(Path));
      end;
    except
      FreeAndNil(Result);
      raise;
    end;
  finally
    ProofInputs.Free;
    Replacements.Free;
    Existing.Free;
    Candidates.Free;
    Directories.Free;
  end;
end;

function VerifyLocalRestorePlan(const Raw: RawByteString; const PlanDigest, TransitionID, Approved,
  InventoryDigest, InstallerDigest, BackupDigest: string; const InstallDir: UnicodeString;
  const InventoryBodyDigest: string): TJSONObject;
var
  Parsed: TJSONData;
begin
  Require((Raw <> '') and (Length(Raw) <= 4 * 1024 * 1024), 'Approved local restoration plan is missing or oversized');
  Require(IsSHA256(PlanDigest) and (BytesSHA256(Raw) = PlanDigest), 'Local restoration plan digest mismatch');
  Parsed := GetJSON(Raw, True);
  try
    Require(Parsed is TJSONObject, 'Invalid local restoration plan object');
    Result := TJSONObject(Parsed);
    Require((((InventoryBodyDigest = '') and ((Result.Count = 12) or
      ((Result.Count = 13) and (Result.Find('replacement_sha256', jtObject) <> nil)))) or
      ((Result.Count = 14) and (Result.Find('replacement_sha256', jtObject) <> nil) and
       IsSHA256(InventoryBodyDigest) and
       (Result.Get('inventory_body_sha256', '') = InventoryBodyDigest))) and
      (Result.Find('schema_version', jtNumber) <> nil) and
      (Result.Find('schema_version').AsJSON = '1') and
      (Result.Get('transition_id', '') = TransitionID) and
      (Result.Get('manifest_sha256', '') = Approved) and
      (Result.Get('backup_sha256', '') = BackupDigest) and
      (Result.Get('inventory_sha256', '') = InventoryDigest) and
      (Result.Get('installer_sha256', '') = InstallerDigest) and
      (Result.Get('install_dir', '') = UTF8Encode(InstallDir)) and
      (Result.Find('scope', jtArray) <> nil) and (Result.Arrays['scope'].Count > 0) and
      (Result.Find('installed_candidates', jtArray) <> nil) and
      (Result.Find('candidate_sha256', jtObject) <> nil) and
      (Result.Find('new_directories', jtArray) <> nil) and
      (Result.Find('historical_uninstall', jtArray) <> nil),
      'Local restoration plan does not match the approved transition');
  except
    Parsed.Free;
    raise;
  end;
end;

procedure LocalRestorePlanPaths(Plan: TJSONObject; out Scope, InstalledFiles: TBackupPaths);
var
  List: TJSONArray;
  I: Integer;
begin
  List := Plan.Arrays['scope'];
  SetLength(Scope, List.Count);
  for I := 0 to List.Count - 1 do Scope[I] := UTF8Decode(List.Strings[I]);
  // Candidates are prospective only. Never hand them to the deletion routine.
  InstalledFiles := nil;
end;

function ObjectIdentity(Handle: THandle): string; forward;

procedure RequireHistoricalUninstallSlot(Paths: TJSONArray; const InstallDir, Executable: UnicodeString; Entries: TJSONArray);

var
  Base, Name, Path: UnicodeString;
  HasExecutable, HasLog, HasMessages: Boolean;
  I, J: Integer;
  Item: TWin32FindDataW;
  Search, FileHandle: THandle;
  Hash: string;
  Known: Boolean;
begin
  ValidatePath(Executable, False);
  Name := ExtractFileName(Executable);
  Require(UnicodeSameText(ExtractFileDir(Executable), InstallDir) and (Length(Name) = 12) and
    UnicodeSameText(Copy(Name, 1, 5), 'unins') and (Name[6] in ['0'..'9']) and
    (Name[7] in ['0'..'9']) and (Name[8] in ['0'..'9']) and
    UnicodeSameText(ExtractFileExt(Name), '.exe'), 'Unexpected historical Inno uninstaller path');
  Base := Copy(Executable, 1, Length(Executable) - 4);
  HasExecutable := False;
  HasLog := False;
  HasMessages := False;
  for I := 0 to Paths.Count - 1 do
  begin
    Path := UTF8Decode(Paths.Strings[I]);
    if UnicodeSameText(Path, Base + '.exe') and not HasExecutable then HasExecutable := True
    else if UnicodeSameText(Path, Base + '.dat') and not HasLog then HasLog := True
    else if UnicodeSameText(Path, Base + '.msg') and not HasMessages then HasMessages := True
    else raise ETransitionBackup.Create('Ambiguous historical Inno uninstall slot');
    Require(Attributes(Path) <> INVALID_FILE_ATTRIBUTES, 'Missing backed-up Inno uninstall file');
    if Entries = nil then Continue;
    Hash := '';
    for J := 0 to Entries.Count - 1 do
      if (Entries.Objects[J].Find('artifact') = nil) and
        UnicodeSameText(Original(Entries.Objects[J]), Path) then
        Hash := Entries.Objects[J].Get('sha256', '');
    Require(IsSHA256(Hash), 'Missing verified Inno uninstall file digest');
    FileHandle := CreateFileW(PWideChar(Path), GENERIC_READ, FILE_SHARE_READ, nil, OPEN_EXISTING,
      FILE_FLAG_OPEN_REPARSE_POINT, 0);
    if FileHandle = INVALID_HANDLE_VALUE then RaiseNTFSError(Path, 'open historical uninstaller');
    try
      CheckStreams(FileHandle);
      ObjectIdentity(FileHandle);
      Require(FileSHA256(FileHandle) = Hash, 'Historical Inno uninstall file changed since backup');
    finally
      CloseHandle(FileHandle);
    end;
  end;
  Require(HasExecutable and HasLog, 'Historical Inno executable and journal must both be backed up');
  for I := Low(UninstallPatterns) to High(UninstallPatterns) do
  begin
    Search := FindFirstFileW(PWideChar(IncludeTrailingPathDelimiter(InstallDir) + UninstallPatterns[I]), Item);
    if Search = INVALID_HANDLE_VALUE then
    begin
      Require(Windows.GetLastError = ERROR_FILE_NOT_FOUND, 'Cannot inspect live Inno uninstall slot');
      Continue;
    end;
    try
      repeat
        Path := IncludeTrailingPathDelimiter(InstallDir) + UnicodeString(Item.cFileName);
        Known := False;
        for J := 0 to Paths.Count - 1 do
          if UnicodeSameText(Path, UTF8Decode(Paths.Strings[J])) then Known := True;
        Require(Known, 'Unexpected live Inno uninstall slot');
      until not FindNextFileW(Search, Item);
      Require(Windows.GetLastError = ERROR_NO_MORE_FILES, 'Cannot enumerate live Inno uninstall slots');
    finally
      Windows.FindClose(Search);
    end;
  end;
end;

procedure RequireNoUnattributedAdditions(Plan: TJSONObject);
var
  Path, Root: UnicodeString;
  Search: THandle;
  Item: TWin32FindDataW;
  List: TJSONArray;
  I, J, K: Integer;
  Known: Boolean;
begin
  for K := 0 to 1 do
  begin
    if K = 0 then List := Plan.Arrays['installed_candidates'] else List := Plan.Arrays['new_directories'];
    for J := 0 to List.Count - 1 do
    begin
      Path := UTF8Decode(List.Strings[J]);
      Require(Attributes(Path) = INVALID_FILE_ATTRIBUTES,
        'Unattributed installation addition preserved: ' + UTF8Encode(Path));
    end;
  end;
  Root := IncludeTrailingPathDelimiter(UTF8Decode(Plan.Strings['install_dir']));
  List := Plan.Arrays['historical_uninstall'];
  for I := Low(UninstallPatterns) to High(UninstallPatterns) do
  begin
    Search := FindFirstFileW(PWideChar(Root + UninstallPatterns[I]), Item);
    if Search = INVALID_HANDLE_VALUE then
    begin
      Require(GetLastError = ERROR_FILE_NOT_FOUND, 'Cannot inspect uninstaller outputs');
      Continue;
    end;
    try
      repeat
        Known := False;
        Path := Root + UnicodeString(Item.cFileName);
        for J := 0 to List.Count - 1 do
          if UnicodeSameText(UTF8Decode(List.Strings[J]), Path) then Known := True;
        Require(Known, 'Unattributed uninstaller output preserved: ' + UTF8Encode(Path));
      until not FindNextFileW(Search, Item);
      Require(GetLastError = ERROR_NO_MORE_FILES, 'Cannot enumerate uninstaller outputs');
    finally
      Windows.FindClose(Search);
    end;
  end;
end;

procedure PinParents(const Path: UnicodeString; var Pins: TDirectoryPins);
var
  Parent: UnicodeString;
  Handle: THandle;
  Info: TByHandleFileInformation;
  Code: DWORD;
begin
  Parent := ExcludeTrailingPathDelimiter(ExtractFileDir(Path));
  if Length(Parent) <= 2 then Exit;
  PinParents(Parent, Pins);
  Handle := CreateFileW(PWideChar(Parent), FILE_READ_ATTRIBUTES, FILE_SHARE_READ or FILE_SHARE_WRITE,
    nil, OPEN_EXISTING, FILE_FLAG_OPEN_REPARSE_POINT or FILE_FLAG_BACKUP_SEMANTICS, 0);
  if Handle = INVALID_HANDLE_VALUE then
  begin
    Code := Windows.GetLastError;
    raise ETransitionBackup.CreateFmt('Cannot pin restoration parent "%s" (CreateFileW, Win32 %d)',
      [UTF8Encode(Parent), Code]);
  end;
  SetLength(Pins, Length(Pins) + 1);
  Pins[High(Pins)] := Handle;
  if not GetFileInformationByHandle(Handle, Info) then RaiseNTFSError(Parent, 'read restoration parent identity');
  if (Info.dwFileAttributes and (FILE_ATTRIBUTE_DIRECTORY or FILE_ATTRIBUTE_REPARSE_POINT)) <>
     FILE_ATTRIBUTE_DIRECTORY then RejectNTFS(Parent, 'pin restoration parent', 'not an ordinary directory');
end;

procedure ReleasePins(const Pins: TDirectoryPins);
var
  I: Integer;
begin
  for I := High(Pins) downto Low(Pins) do CloseHandle(Pins[I]);
end;

const
  DeleteAccess = $00010000;
  ReplaceFileNameInfo = 3;
  DeleteFileDispositionInfo = 4;
  MoveWriteThrough = $00000008;

type
  TPublicationContext = record
    Proof, PrivateDir: UnicodeString;
    Identity: TJSONObject;
  end;

function ListedPath(Paths: TJSONArray; const Path: UnicodeString): Boolean;
var
  I: Integer;
begin
  Result := True;
  for I := 0 to Paths.Count - 1 do
    if UnicodeSameText(UTF8Decode(Paths.Strings[I]), Path) then Exit;
  Result := False;
end;

function ExistingPublicationParent(Plan: TJSONObject; const Destination: UnicodeString): UnicodeString;
var
  Directories: TJSONArray;
begin
  Result := ExtractFileDir(Destination);
  Directories := TJSONArray(Plan.Find('new_directories', jtArray));
  if Directories <> nil then
    while ListedPath(Directories, Result) do Result := ExtractFileDir(Result);
end;

function VerifyPublicationVolume(const Parent: UnicodeString): DWORD;
var
  Volume, FileSystem: array[0..MAX_PATH] of WideChar;
begin
  CheckLocalPath(Parent);
  if not GetVolumePathNameW(PWideChar(Parent), @Volume[0], Length(Volume)) or
     not GetVolumeInformationW(@Volume[0], nil, 0, @Result, nil, nil, @FileSystem[0], Length(FileSystem)) then
    RaiseNTFSError(Parent, 'query publication volume');
  if not UnicodeSameText(UnicodeString(PWideChar(@FileSystem[0])), 'NTFS') then
    RejectNTFS(Parent, 'check publication volume', 'NTFS required');
end;

function PublicationContext(Plan: TJSONObject; const PlanDigest, Attempt, ExpectedSHA256: string;
  const ProofDir, Destination: UnicodeString): TPublicationContext;
var
  Allowed: TJSONArray;
  ID: TGUID;
  I: Integer;
  Match: Boolean;
  Key: string;
  Parent: UnicodeString;
begin
  Require(IsSHA256(PlanDigest) and (BytesSHA256(Plan.AsJSON) = PlanDigest) and
    IsSHA256(ExpectedSHA256) and IsSHA256(Plan.Get('installer_sha256', '')) and
    TryStringToGUID(Plan.Get('transition_id', ''), ID) and
    TryStringToGUID(Attempt, ID) and (GUIDToString(ID) = Attempt),
    'Invalid publication plan or attempt');
  ValidatePath(Destination, False);
  Parent := ExistingPublicationParent(Plan, Destination);
  VerifyPublicationVolume(Parent);
  Key := UTF8Encode(Destination);
  Allowed := TJSONArray(Plan.Objects['candidate_sha256'].Find(Key, jtArray));
  Match := False;
  if Allowed <> nil then
    for I := 0 to Allowed.Count - 1 do
      if Allowed.Strings[I] = ExpectedSHA256 then Match := True;
  Require(Match, 'Publication destination and digest are outside the approved plan');
  ValidatePath(ProofDir, True);
  CheckLocalPath(ProofDir);
  CheckStorageTree(ProofDir);
  Result.Proof := IncludeTrailingPathDelimiter(ProofDir) + UnicodeString(BytesSHA256(Key)) + '.json';
  Result.PrivateDir := Parent + '\.padit-stage-' + UnicodeString(Attempt);
  Result.Identity := TJSONObject.Create;
  Result.Identity.Add('schema_version', 1);
  Result.Identity.Add('transition_id', Plan.Strings['transition_id']);
  Result.Identity.Add('plan_sha256', PlanDigest);
  Result.Identity.Add('installer_sha256', Plan.Strings['installer_sha256']);
  Result.Identity.Add('attempt', Attempt);
  Result.Identity.Add('destination', Key);
  Result.Identity.Add('sha256', ExpectedSHA256);
end;

function ObjectIdentity(Handle: THandle): string;
var
  Info: TByHandleFileInformation;
begin
  if not GetFileInformationByHandle(Handle, Info) then RaiseNTFSError(NTFSHandlePath(Handle), 'read publication file identity');
  if (Info.nNumberOfLinks <> 1) or
     ((Info.dwFileAttributes and (FILE_ATTRIBUTE_DIRECTORY or FILE_ATTRIBUTE_REPARSE_POINT)) <> 0) then
    RejectNTFS(NTFSHandlePath(Handle), 'verify publication file identity', 'unexpected type, reparse point or multiple links');
  Result := IntToHex(Info.dwVolumeSerialNumber, 8) + ':' +
    IntToHex(Info.nFileIndexHigh, 8) + IntToHex(Info.nFileIndexLow, 8) + ':' +
    IntToHex(Info.ftCreationTime.dwHighDateTime, 8) + IntToHex(Info.ftCreationTime.dwLowDateTime, 8);
end;

function ReadPublicationProof(const Context: TPublicationContext): TJSONObject;
var
  Handle: THandle;
  Stream: THandleStream;
  Parsed: TJSONData;
  ID: TGUID;
  I: Integer;
begin
  Handle := OpenStorageFile(Context.Proof, GENERIC_READ, FILE_SHARE_READ, OPEN_EXISTING);
  if Handle = INVALID_HANDLE_VALUE then
  begin
    if GetLastError = ERROR_FILE_NOT_FOUND then Exit(nil);
    RaiseNTFSError(Context.Proof, 'open publication proof');
  end;
  try
    Stream := THandleStream.Create(Handle);
    try
      Require((Stream.Size > 0) and (Stream.Size <= 16384), 'Invalid publication proof size');
      Parsed := GetJSON(Stream, True);
    finally
      Stream.Free;
    end;
  finally
    CloseHandle(Handle);
  end;
  try
    Require(Parsed is TJSONObject, 'Invalid publication proof object');
    Result := TJSONObject(Parsed);
    Require((Result.Count = Context.Identity.Count + 2) and
      TryStringToGUID(Result.Get('stage_name', ''), ID) and
      (GUIDToString(ID) = Result.Get('stage_name', '')) and
      (Length(Result.Get('identity', '')) = 42), 'Incomplete publication proof');
    for I := 0 to Context.Identity.Count - 1 do
      Require((Result.Find(Context.Identity.Names[I]) <> nil) and
        (Result.Find(Context.Identity.Names[I]).AsJSON = Context.Identity.Items[I].AsJSON),
        'Publication proof does not match the approved attempt');
  except
    Parsed.Free;
    raise;
  end;
end;

procedure SavePublicationProof(const Path: UnicodeString; Proof: TJSONObject);
var
  Temp: UnicodeString;
  ID: TGUID;
  Data: RawByteString;
  Handle: THandle;
  Stream: THandleStream;
begin
  Require(CreateGUID(ID) = 0, 'Cannot allocate publication proof');
  Temp := Path + '.' + UnicodeString(GUIDToString(ID)) + '.tmp';
  Handle := OpenStorageFile(Temp, GENERIC_WRITE, 0, CREATE_NEW);
  if Handle = INVALID_HANDLE_VALUE then RaiseNTFSError(Temp, 'create publication proof');
  try
    try
      Stream := THandleStream.Create(Handle);
      try
        Data := Proof.AsJSON;
        Stream.WriteBuffer(Data[1], Length(Data));
        if not FlushFileBuffers(Handle) then RaiseNTFSError(Temp, 'flush publication proof');
      finally
        Stream.Free;
      end;
    finally
      CloseHandle(Handle);
    end;
    if not MoveFileExW(PWideChar(Temp), PWideChar(Path), MoveWriteThrough) then RaiseNTFSError(Path, 'publish proof');
  except
    DeleteFileW(PWideChar(Temp));
    raise;
  end;
end;

procedure PrepareRestorePublication(Plan: TJSONObject; const PlanDigest, Attempt, ExpectedSHA256: string;
  const ProofDir, Destination: UnicodeString; Source: THandle);
var
  Context: TPublicationContext;
  Proof: TJSONObject;
  Stage: UnicodeString;
  ID: TGUID;
  Pins: TDirectoryPins;
  Handle: THandle;
  Input, Output: THandleStream;
begin
  Context := PublicationContext(Plan, PlanDigest, Attempt, ExpectedSHA256, ProofDir, Destination);
  Pins := nil;
  try
    PinParents(Destination, Pins);
    PinParents(Context.Proof, Pins);
    CheckStorageTree(ProofDir);
    Proof := ReadPublicationProof(Context);
    if Proof <> nil then
    begin
      Proof.Free;
      Exit;
    end;
    Require(Attributes(Destination) = INVALID_FILE_ATTRIBUTES, 'Publication destination already exists');
    Require(FileSHA256(Source) = ExpectedSHA256, 'Publication source differs from the approved digest');
    SecureDirectory(Context.PrivateDir, False, True);
    Require(CreateGUID(ID) = 0, 'Cannot allocate private publication file');
    Stage := Context.PrivateDir + '\' + UnicodeString(GUIDToString(ID));
    PinParents(Stage, Pins);
    Handle := OpenStorageFile(Stage, GENERIC_READ or GENERIC_WRITE, 0, CREATE_NEW);
    if Handle = INVALID_HANDLE_VALUE then RaiseNTFSError(Stage, 'create staged publication file');
    try
      Input := THandleStream.Create(Source);
      try
        Output := THandleStream.Create(Handle);
        try
          Input.Position := 0;
          Output.CopyFrom(Input, Input.Size);
          Require(FlushFileBuffers(Handle) and (FileSHA256(Handle) = ExpectedSHA256),
            'Cannot synchronize or verify the private publication file');
        finally
          Output.Free;
        end;
      finally
        Input.Free;
      end;
      Context.Identity.Add('stage_name', GUIDToString(ID));
      Context.Identity.Add('identity', ObjectIdentity(Handle));
      SavePublicationProof(Context.Proof, Context.Identity);
    finally
      CloseHandle(Handle);
    end;
  finally
    ReleasePins(Pins);
    Context.Identity.Free;
  end;
end;

procedure RenamePublicationFile(Handle: THandle; const Destination: UnicodeString);
type
  TRenameInfo = record
    ReplaceExisting: DWORD;
    RootDirectory: THandle;
    NameBytes: DWORD;
    Name: WideChar;
  end;
  PRenameInfo = ^TRenameInfo;
var
  Buffer: array of Byte;
  Header: TRenameInfo;
  Info: PRenameInfo;
  Size: DWORD;
begin
  Size := DWORD(PtrUInt(@Header.Name) - PtrUInt(@Header)) + (Length(Destination) + 1) * SizeOf(WideChar);
  SetLength(Buffer, Size);
  Info := PRenameInfo(@Buffer[0]);
  Info^.NameBytes := Length(Destination) * SizeOf(WideChar);
  Move(Destination[1], Info^.Name, Info^.NameBytes);
  if not SetFileInformation(Handle, ReplaceFileNameInfo, Info, Size) then
    RaiseNTFSError(Destination, 'publish object without replacement');
end;

procedure VerifyPublicationFile(Handle: THandle; Proof: TJSONObject; const Digest: string);
var
  Observed, Expected: string;
begin
  Observed := ObjectIdentity(Handle);
  Expected := Proof.Strings['identity'];
  Require(Copy(Observed, 1, 8) = Copy(Expected, 1, 8), 'Publication volume serial mismatch: ' + Proof.Strings['destination']);
  Require(Copy(Observed, 10, 16) = Copy(Expected, 10, 16), 'Publication NTFS file index mismatch: ' + Proof.Strings['destination']);
  Require(Copy(Observed, 27, 16) = Copy(Expected, 27, 16),
    'Publication creation FILETIME mismatch (expected ' + Copy(Expected, 27, 16) +
    ', observed ' + Copy(Observed, 27, 16) + '): ' + Proof.Strings['destination']);
  Require(FileSHA256(Handle) = Digest, 'Publication SHA256 mismatch');
  CheckStreams(Handle);
end;

procedure ResolveRestorePublication(Plan: TJSONObject; const PlanDigest, Attempt, ExpectedSHA256: string;
  const ProofDir, Destination: UnicodeString; Rollback: Boolean);
var
  Context: TPublicationContext;
  Proof: TJSONObject;
  Pins: TDirectoryPins;
  Stage: UnicodeString;
  Handle: THandle;
  Disposition: Byte;
  BeforeRename, AfterRename: TFileTime;
begin
  Context := PublicationContext(Plan, PlanDigest, Attempt, ExpectedSHA256, ProofDir, Destination);
  Pins := nil;
  Proof := nil;
  try
    if Rollback and (Attributes(Destination) = INVALID_FILE_ATTRIBUTES) then Exit;
    PinParents(Destination, Pins);
    PinParents(Context.Proof, Pins);
    CheckStorageTree(ProofDir);
    Proof := ReadPublicationProof(Context);
    if Rollback and (Attributes(Destination) = INVALID_FILE_ATTRIBUTES) then Exit;
    Require(Proof <> nil, 'Missing durable publication proof');
    Handle := CreateFileW(PWideChar(Destination), GENERIC_READ or DeleteAccess, 0, nil,
      OPEN_EXISTING, FILE_FLAG_OPEN_REPARSE_POINT, 0);
    if Handle <> INVALID_HANDLE_VALUE then
    begin
      try
        VerifyPublicationFile(Handle, Proof, ExpectedSHA256);
        if Rollback then
        begin
          Disposition := 1;
          Require(SetFileInformation(Handle, DeleteFileDispositionInfo, @Disposition, SizeOf(Disposition)),
            'Cannot remove the verified published file');
        end;
      finally
        CloseHandle(Handle);
      end;
      Exit;
    end;
    if Rollback or (GetLastError <> ERROR_FILE_NOT_FOUND) then
      RaiseNTFSError(Destination, 'exclusively open publication destination');
    // Only the recorded same-parent private path may be used on replay.
    CheckStorageTree(Context.PrivateDir, True);
    Stage := Context.PrivateDir + '\' + UTF8Decode(Proof.Strings['stage_name']);
    PinParents(Stage, Pins);
    Handle := OpenStorageFile(Stage, GENERIC_READ or GENERIC_WRITE or DeleteAccess, 0, OPEN_EXISTING);
    if Handle = INVALID_HANDLE_VALUE then RaiseNTFSError(Stage, 'open staged publication file');
    try
      VerifyPublicationFile(Handle, Proof, ExpectedSHA256);
      if not GetFileTime(Handle, @BeforeRename, nil, nil) then RaiseNTFSError(Stage, 'read creation time before publication');
      RenamePublicationFile(Handle, Destination);
      if not GetFileTime(Handle, @AfterRename, nil, nil) then RaiseNTFSError(Destination, 'read creation time after publication');
      // NTFS can inherit the creation time of a recently deleted destination.
      // Correct only the file we just renamed, on the same exclusive handle.
      if (AfterRename.dwLowDateTime <> BeforeRename.dwLowDateTime) or
        (AfterRename.dwHighDateTime <> BeforeRename.dwHighDateTime) then
      begin
        if not SetFileTime(Handle, @BeforeRename, nil, nil) then RaiseNTFSError(Destination, 'restore creation time after publication');
        if not FlushFileBuffers(Handle) then RaiseNTFSError(Destination, 'flush published file');
      end;
      VerifyPublicationFile(Handle, Proof, ExpectedSHA256);
    finally
      CloseHandle(Handle);
    end;
  finally
    Proof.Free;
    ReleasePins(Pins);
    Context.Identity.Free;
  end;
end;

procedure SealExtractedRestoreFile(Plan: TJSONObject; const PlanDigest, Attempt, ExpectedSHA256: string;
  const ProofDir, Destination: UnicodeString; const StageName: string);
var
  Context: TPublicationContext;
  Pins: TDirectoryPins;
  Handle: THandle;
  Proof: TJSONObject;
  ID: TGUID;
  Stage: UnicodeString;
begin
  Require(TryStringToGUID(StageName, ID) and (GUIDToString(ID) = StageName), 'Invalid extracted file name');
  Context := PublicationContext(Plan, PlanDigest, Attempt, ExpectedSHA256, ProofDir, Destination);
  Pins := nil;
  try
    Stage := IncludeTrailingPathDelimiter(Context.PrivateDir) + UnicodeString(StageName);
    PinParents(Stage, Pins);
    PinParents(Context.Proof, Pins);
    CheckStorageTree(Context.PrivateDir, True);
    Proof := ReadPublicationProof(Context);
    try
      if Proof <> nil then
      begin
        Require(Proof.Strings['stage_name'] = StageName, 'Extracted file conflicts with existing proof');
        Exit;
      end;
    finally
      Proof.Free;
    end;
    Handle := OpenStorageFile(Stage, GENERIC_READ or GENERIC_WRITE, FILE_SHARE_READ, OPEN_EXISTING);
    if Handle = INVALID_HANDLE_VALUE then RaiseNTFSError(Stage, 'open extracted publication file');
    try
      CheckStreams(Handle);
      Require((FileSHA256(Handle) = ExpectedSHA256) and FlushFileBuffers(Handle),
        'Extracted file differs from authenticated inventory');
      Context.Identity.Add('stage_name', StageName);
      Context.Identity.Add('identity', ObjectIdentity(Handle));
      SavePublicationProof(Context.Proof, Context.Identity);
    finally
      CloseHandle(Handle);
    end;
  finally
    ReleasePins(Pins);
    Context.Identity.Free;
  end;
end;

procedure PublishPreparedRestoreFile(Plan: TJSONObject; const PlanDigest, Attempt, ExpectedSHA256: string;
  const ProofDir, Destination: UnicodeString);
begin
  ResolveRestorePublication(Plan, PlanDigest, Attempt, ExpectedSHA256, ProofDir, Destination, False);
end;

procedure RollbackRestorePublication(Plan: TJSONObject; const PlanDigest, Attempt, ExpectedSHA256: string;
  const ProofDir, Destination: UnicodeString);
begin
  ResolveRestorePublication(Plan, PlanDigest, Attempt, ExpectedSHA256, ProofDir, Destination, True);
end;

type
  TSitePackagesPaths = record
    Target, PrivateRoot, Incoming, Retained, Quarantine, Proof: UnicodeString;
  end;

function SitePackagesPaths(Plan: TJSONObject; const PlanDigest, Attempt: string;
  const ProofDir: UnicodeString): TSitePackagesPaths;
var
  ID: TGUID;
  Volume, FS: array[0..MAX_PATH] of WideChar;
begin
  Require(IsSHA256(PlanDigest) and (BytesSHA256(Plan.AsJSON) = PlanDigest) and
    IsSHA256(Plan.Get('installer_sha256', '')) and TryStringToGUID(Plan.Get('transition_id', ''), ID) and
    TryStringToGUID(Attempt, ID) and (GUIDToString(ID) = Attempt), 'Invalid site-packages publication attempt');
  Result.Target := IncludeTrailingPathDelimiter(UTF8Decode(Plan.Get('install_dir', ''))) + 'lib\site-packages';
  ValidatePath(Result.Target, True);
  CheckLocalPath(ExtractFileDir(Result.Target));
  if not GetVolumePathNameW(PWideChar(ExtractFileDir(Result.Target)), @Volume[0], Length(Volume)) or
     not GetVolumeInformationW(@Volume[0], nil, 0, nil, nil, nil, @FS[0], Length(FS)) then
    RaiseNTFSError(Result.Target, 'query site-packages volume');
  if not UnicodeSameText(UnicodeString(PWideChar(@FS[0])), 'NTFS') then
    RejectNTFS(Result.Target, 'check site-packages volume', 'NTFS required');
  Result.PrivateRoot := ExtractFileDir(Result.Target) + '\.padit-tree-' + UnicodeString(Attempt);
  Result.Incoming := Result.PrivateRoot + '\incoming';
  Result.Retained := Result.PrivateRoot + '\retained';
  Result.Quarantine := Result.PrivateRoot + '\quarantine';
  ValidatePath(ProofDir, True);
  Result.Proof := IncludeTrailingPathDelimiter(ProofDir) + 'site-packages.json';
end;

function TreeHandleIdentity(Handle: THandle; Directory: Boolean; out Digest: string): string;
var
  Info: TByHandleFileInformation;
begin
  if not GetFileInformationByHandle(Handle, Info) then RaiseNTFSError(NTFSHandlePath(Handle), 'read site-packages identity');
  if ((Info.dwFileAttributes and (FILE_ATTRIBUTE_REPARSE_POINT or FILE_ATTRIBUTE_ENCRYPTED)) <> 0) or
     (((Info.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY) <> 0) <> Directory) or
     (not Directory and (Info.nNumberOfLinks <> 1)) then
    RejectNTFS(NTFSHandlePath(Handle), 'verify site-packages identity', 'unexpected type, encryption, reparse point or multiple links');
  CheckStreams(Handle);
  Digest := '';
  if not Directory then Digest := FileSHA256(Handle);
  Result := IntToHex(Info.dwVolumeSerialNumber, 8) + ':' +
    IntToHex(Info.nFileIndexHigh, 8) + IntToHex(Info.nFileIndexLow, 8) + ':' +
    IntToHex(Info.ftCreationTime.dwHighDateTime, 8) + IntToHex(Info.ftCreationTime.dwLowDateTime, 8);
end;

function TreeIdentity(const Path: UnicodeString; Directory: Boolean; out Digest: string): string;
var
  Handle: THandle;
begin
  Handle := CreateFileW(PWideChar(Path), GENERIC_READ, FILE_SHARE_READ, nil, OPEN_EXISTING,
    FILE_FLAG_OPEN_REPARSE_POINT or FILE_FLAG_BACKUP_SEMANTICS, 0);
  if Handle = INVALID_HANDLE_VALUE then RaiseNTFSError(Path, 'open site-packages object');
  try
    Result := TreeHandleIdentity(Handle, Directory, Digest);
  finally
    CloseHandle(Handle);
  end;
end;

function SnapshotSiteTree(const Root: UnicodeString; Coverage: TStringList = nil;
  RootHandle: THandle = 0): string;
var
  Observed, Identities: TStringList;

  procedure Walk(const Path, Relative: UnicodeString; Directory: Boolean);
  var
    Search: THandle;
    Item: TWin32FindDataW;
    Name: UnicodeString;
    Digest, ID: string;
    Code: DWORD;
  begin
    if (Relative = '') and (RootHandle <> 0) then
      ID := TreeHandleIdentity(RootHandle, True, Digest)
    else
      ID := TreeIdentity(Path, Directory, Digest);
    Observed.Add(PathKey(Relative) + '=' + Digest);
    Identities.Add(PathKey(Relative) + '=' + ID + ':' + Digest);
    if not Directory then Exit;
    Search := FindFirstFileW(PWideChar(IncludeTrailingPathDelimiter(Path) + '*'), Item);
    if Search = INVALID_HANDLE_VALUE then
    begin
      if GetLastError <> ERROR_FILE_NOT_FOUND then RaiseNTFSError(Path, 'enumerate site-packages tree');
      Exit;
    end;
    try
      repeat
        Name := UnicodeString(Item.cFileName);
        if (Name = '.') or (Name = '..') then Continue;
        Require((Item.dwFileAttributes and FILE_ATTRIBUTE_REPARSE_POINT) = 0,
          'Check site-packages tree: reparse point at ' + UTF8Encode(IncludeTrailingPathDelimiter(Path) + Name));
        Walk(IncludeTrailingPathDelimiter(Path) + Name, Relative + '\' + Name,
          (Item.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY) <> 0);
      until not FindNextFileW(Search, Item);
      Code := GetLastError;
      if Code <> ERROR_NO_MORE_FILES then RaiseNTFSError(Path, 'enumerate site-packages tree');
    finally
      Windows.FindClose(Search);
    end;
  end;

begin
  Observed := TStringList.Create;
  Observed.UseLocale := False;
  Identities := TStringList.Create;
  Identities.UseLocale := False;
  try
    Observed.Sorted := True;
    Identities.Sorted := True;
    Observed.CaseSensitive := True;
    Identities.CaseSensitive := True;
    Walk(Root, '', True);
    if Coverage <> nil then
      Require(Coverage.Text = Observed.Text, 'Site-packages tree differs from authenticated coverage');
    Result := BytesSHA256(StringReplace(Identities.Text, LineEnding, #10, [rfReplaceAll]));
  finally
    Identities.Free;
    Observed.Free;
  end;
end;

function VerifiedHistoricalSiteTree(const Target: UnicodeString; Backup: TJSONObject): string;
var
  Coverage: TStringList;
  Entries: TJSONArray;
  Entry: TJSONObject;
  Path: UnicodeString;
  I: Integer;
begin
  Coverage := TStringList.Create;
  try
    Coverage.UseLocale := False;
    Coverage.Sorted := True;
    Coverage.CaseSensitive := True;
    Coverage.Duplicates := dupError;
    Entries := Backup.Arrays['entries'];
    for I := 0 to Entries.Count - 1 do
    begin
      Entry := Entries.Objects[I];
      if Entry.Find('artifact') <> nil then Continue;
      Path := Original(Entry);
      if Below(Path, Target) then
        Coverage.Add(PathKey(Copy(Path, Length(Target) + 1, MaxInt)) + '=' + Entry.Get('sha256', ''));
    end;
    Require(Coverage.Count > 0, 'Site-packages has incomplete historical coverage');
    Result := SnapshotSiteTree(Target, Coverage);
  finally
    Coverage.Free;
  end;
end;

procedure VerifyUnsealedSitePackagesRollback(Plan, Backup: TJSONObject; const PlanDigest, Attempt: string;
  const ProofDir: UnicodeString);
var
  Tree: TSitePackagesPaths;
begin
  Tree := SitePackagesPaths(Plan, PlanDigest, Attempt, ProofDir);
  if Attributes(Tree.Proof) <> INVALID_FILE_ATTRIBUTES then Exit;
  Require((Attributes(Tree.Retained) = INVALID_FILE_ATTRIBUTES) and
    (Attributes(Tree.Quarantine) = INVALID_FILE_ATTRIBUTES), 'Missing tree proof after publication');
  // Inno writes to the private incoming tree. Its incomplete contents are retained.
  if Attributes(Tree.PrivateRoot) <> INVALID_FILE_ATTRIBUTES then CheckStorageTree(Tree.PrivateRoot, True);
  VerifiedHistoricalSiteTree(Tree.Target, Backup);
end;

procedure SealSitePackagesTree(Plan, Backup, Inventory: TJSONObject; const PlanDigest, Attempt: string;
  const ProofDir: UnicodeString; const Excluded: TBackupPaths);
const
  RelativeRoot = '{app}\lib\site-packages';
var
  Paths: TSitePackagesPaths;
  NewCoverage: TStringList;
  Pins: TDirectoryPins;
  Proof, Entry: TJSONObject;
  Entries, Destinations: TJSONArray;
  Path, Relative: UnicodeString;
  I, J: Integer;

  procedure AddIncoming(const Target: UnicodeString; const Hash: string);
  var
    Parent: UnicodeString;
  begin
    if not Below(Target, RelativeRoot) then Exit;
    Relative := Copy(Target, Length(RelativeRoot) + 1, MaxInt);
    if Hash <> '' then Require(IsSHA256(Hash), 'Invalid authenticated site-packages hash');
    NewCoverage.Add(PathKey(Relative) + '=' + Hash);
    Parent := ExtractFileDir(Relative);
    while Parent <> '' do
    begin
      if Parent <> '\' then NewCoverage.Add(PathKey(Parent) + '=');
      if Parent = '\' then Break;
      Parent := ExtractFileDir(Parent);
    end;
  end;

begin
  Paths := SitePackagesPaths(Plan, PlanDigest, Attempt, ProofDir);
  Require(Length(Excluded) > 0, 'Site-packages isolation roots are required');
  for Path in Excluded do
    Require((Path <> '') and not Below(Path, Paths.Target) and not Below(Paths.Target, Path),
      'Site-packages overlaps a protected historical path');
  NewCoverage := TStringList.Create;
  NewCoverage.UseLocale := False;
  Proof := TJSONObject.Create;
  Pins := nil;
  try
    PinParents(Paths.Target, Pins);
    PinParents(Paths.Incoming, Pins);
    PinParents(Paths.Proof, Pins);
    CheckStorageTree(ProofDir);
    // A previous attempt may already have sealed the incoming tree.
    // ReconcileSitePackagesTree will validate the protected proof before any rename.
    if Attributes(Paths.Proof) <> INVALID_FILE_ATTRIBUTES then Exit;
    CheckStorageTree(Paths.PrivateRoot, True);
    NewCoverage.Sorted := True;
    NewCoverage.CaseSensitive := True;
    NewCoverage.Duplicates := dupIgnore;
    NewCoverage.Add('=');
    Entries := Inventory.Arrays['effects'];
    for I := 0 to Entries.Count - 1 do
    begin
      Entry := Entries.Objects[I];
      if Entry.Get('mode', '') = 'classic' then Continue;
      if Entry.Get('section', '') = 'dirs' then
        AddIncoming(UTF8Decode(Entry.Strings['destination']), '');
      if Entry.Get('section', '') <> 'files' then Continue;
      Destinations := Entry.Arrays['files'];
      for J := 0 to Destinations.Count - 1 do
        AddIncoming(UTF8Decode(Destinations.Strings[J]), Entry.Arrays['sha256'].Strings[J]);
      Destinations := Entry.Arrays['directories'];
      for J := 0 to Destinations.Count - 1 do AddIncoming(UTF8Decode(Destinations.Strings[J]), '');
    end;
    Require(NewCoverage.Count > 1,
      'Site-packages has incomplete historical or installer coverage');
    Require((Attributes(Paths.Retained) = INVALID_FILE_ATTRIBUTES) and
      (Attributes(Paths.Quarantine) = INVALID_FILE_ATTRIBUTES), 'Site-packages private name is already occupied');
    Proof.Add('schema_version', 1);
    Proof.Add('transition_id', Plan.Strings['transition_id']);
    Proof.Add('plan_sha256', PlanDigest);
    Proof.Add('installer_sha256', Plan.Strings['installer_sha256']);
    Proof.Add('attempt', Attempt);
    Proof.Add('target', UTF8Encode(Paths.Target));
    Proof.Add('old_tree', VerifiedHistoricalSiteTree(Paths.Target, Backup));
    Proof.Add('new_tree', SnapshotSiteTree(Paths.Incoming, NewCoverage));
    SavePublicationProof(Paths.Proof, Proof);
  finally
    ReleasePins(Pins);
    Proof.Free;
    NewCoverage.Free;
  end;
end;

procedure ReconcileSitePackagesTree(Plan: TJSONObject; const PlanDigest, Attempt: string;
  const ProofDir: UnicodeString; Rollback: Boolean);
var
  Paths: TSitePackagesPaths;
  Pins: TDirectoryPins;
  FileHandle: THandle;
  Stream: THandleStream;
  Parsed: TJSONData;
  Proof: TJSONObject;
  OldTree, NewTree, Target, Retained, Incoming, Quarantine: string;
  function Stamp(const Path: UnicodeString): string;
  begin
    if Attributes(Path) = INVALID_FILE_ATTRIBUTES then Exit('');
    ValidatePath(Path, True);
    Result := SnapshotSiteTree(Path);
  end;

  procedure MoveVerified(const Source, Destination: UnicodeString; const Digest: string);
  var
    Handle: THandle;
    BeforeRename, AfterRename: TFileTime;
  begin
    Require(Stamp(Destination) = '', 'Site-packages destination is occupied');
    Handle := CreateFileW(PWideChar(Source), GENERIC_READ or FILE_WRITE_ATTRIBUTES or DeleteAccess,
      FILE_SHARE_READ or FILE_SHARE_WRITE, nil, OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS or FILE_FLAG_OPEN_REPARSE_POINT, 0);
    if Handle = INVALID_HANDLE_VALUE then RaiseNTFSError(Source, 'open tree for publication');
    try
      Require(SnapshotSiteTree(Source, nil, Handle) = Digest, 'Site-packages changed before rename');
      if not GetFileTime(Handle, @BeforeRename, nil, nil) then RaiseNTFSError(Source, 'read tree creation time before publication');
      RenamePublicationFile(Handle, Destination);
      if not GetFileTime(Handle, @AfterRename, nil, nil) then RaiseNTFSError(NTFSHandlePath(Handle), 'read creation time after publication');
      if (BeforeRename.dwHighDateTime <> AfterRename.dwHighDateTime) or
        (BeforeRename.dwLowDateTime <> AfterRename.dwLowDateTime) then
        if not SetFileTime(Handle, @BeforeRename, nil, nil) then RaiseNTFSError(NTFSHandlePath(Handle), 'restore creation time after publication');
    finally
      CloseHandle(Handle);
    end;
    Require(Stamp(Destination) = Digest, 'Site-packages changed during rename; tree preserved');
  end;

begin
  Paths := SitePackagesPaths(Plan, PlanDigest, Attempt, ProofDir);
  Pins := nil;
  Parsed := nil;
  try
    if Rollback and (Attributes(Paths.Proof) = INVALID_FILE_ATTRIBUTES) then
    begin
      Require((Attributes(Paths.Retained) = INVALID_FILE_ATTRIBUTES) and
        (Attributes(Paths.Quarantine) = INVALID_FILE_ATTRIBUTES), 'Missing tree proof after publication');
      Exit;
    end;
    PinParents(Paths.Target, Pins);
    PinParents(Paths.Incoming, Pins);
    PinParents(Paths.Proof, Pins);
    CheckStorageTree(ProofDir);
    Require(DirectoryExists(Paths.PrivateRoot), 'Missing site-packages private root');
    SecureDirectory(Paths.PrivateRoot, False, True);
    FileHandle := OpenStorageFile(Paths.Proof, GENERIC_READ, FILE_SHARE_READ, OPEN_EXISTING);
    if FileHandle = INVALID_HANDLE_VALUE then RaiseNTFSError(Paths.Proof, 'open site-packages proof');
    try
      Stream := THandleStream.Create(FileHandle);
      try
        Require((Stream.Size > 0) and (Stream.Size < 16384), 'Invalid site-packages publication proof');
        Parsed := GetJSON(Stream, True);
      finally
        Stream.Free;
      end;
    finally
      CloseHandle(FileHandle);
    end;
    Require(Parsed is TJSONObject, 'Invalid site-packages publication proof');
    Proof := TJSONObject(Parsed);
    OldTree := Proof.Get('old_tree', '');
    NewTree := Proof.Get('new_tree', '');
    Require((Proof.Count = 8) and (Proof.Get('schema_version', 0) = 1) and
      (Proof.Get('transition_id', '') = Plan.Strings['transition_id']) and
      (Proof.Get('plan_sha256', '') = PlanDigest) and (Proof.Get('installer_sha256', '') = Plan.Strings['installer_sha256']) and
      (Proof.Get('attempt', '') = Attempt) and (Proof.Get('target', '') = UTF8Encode(Paths.Target)) and
      IsSHA256(OldTree) and IsSHA256(NewTree), 'Site-packages proof does not match approved attempt');
    Target := Stamp(Paths.Target);
    Retained := Stamp(Paths.Retained);
    Incoming := Stamp(Paths.Incoming);
    Quarantine := Stamp(Paths.Quarantine);
    if Rollback then
    begin
      if (Target = OldTree) and (Retained = '') and
        (((Incoming = NewTree) and (Quarantine = '')) or ((Incoming = '') and (Quarantine = NewTree))) then Exit;
      Require((Retained = OldTree) and ((Target = '') or (Target = NewTree)),
        'Unattributed or changed site-packages tree preserved');
      if Target = NewTree then
      begin
        Require((Incoming = '') and (Quarantine = ''), 'Site-packages rollback names are occupied');
        MoveVerified(Paths.Target, Paths.Quarantine, NewTree);
      end
      else Require(((Incoming = NewTree) and (Quarantine = '')) or
        ((Incoming = '') and (Quarantine = NewTree)), 'Site-packages rollback proof is incomplete');
      MoveVerified(Paths.Retained, Paths.Target, OldTree);
    end
    else
    begin
      if (Target = NewTree) and (Retained = OldTree) and (Incoming = '') and (Quarantine = '') then Exit;
      Require((Incoming = NewTree) and (Quarantine = '') and
        (((Target = OldTree) and (Retained = '')) or ((Target = '') and (Retained = OldTree))),
        'Unattributed or changed site-packages tree preserved');
      if Target = OldTree then MoveVerified(Paths.Target, Paths.Retained, OldTree);
      MoveVerified(Paths.Incoming, Paths.Target, NewTree);
    end;
  finally
    Parsed.Free;
    ReleasePins(Pins);
  end;
end;

function StageGUID(const Key: string): string;
var
  Hash: string;
begin
  Hash := UpperCase(BytesSHA256(Key));
  Result := '{' + Copy(Hash, 1, 8) + '-' + Copy(Hash, 9, 4) + '-' +
    Copy(Hash, 13, 4) + '-' + Copy(Hash, 17, 4) + '-' + Copy(Hash, 21, 12) + '}';
end;

procedure VerifyContentAttempt(Plan: TJSONObject; const PlanDigest, Attempt: string);
var
  ID: TGUID;
begin
  Require(IsSHA256(PlanDigest) and (BytesSHA256(Plan.AsJSON) = PlanDigest) and
    IsSHA256(Plan.Get('installer_sha256', '')) and TryStringToGUID(Plan.Get('transition_id', ''), ID) and
    TryStringToGUID(Attempt, ID) and (GUIDToString(ID) = Attempt), 'Invalid Inno content attempt');
end;

function MatchesDestination(Bindings: TJSONObject; const Target: UnicodeString; const Hash: string): Boolean;
var
  Allowed: TJSONArray;
  I: Integer;
begin
  Result := False;
  Allowed := TJSONArray(Bindings.Find(UTF8Encode(Target), jtArray));
  if Allowed <> nil then
    for I := 0 to Allowed.Count - 1 do
      if Allowed.Strings[I] = Hash then Exit(True);
end;

function InnoContentRoutes(Plan: TJSONObject; const InventoryRaw: RawByteString;
  const PlanDigest, Attempt: string; const ProofDir: UnicodeString): TJSONArray;
var
  Tree: TSitePackagesPaths;
  InstallDir, Relative, Target, Parent: UnicodeString;
  Hash, StageName, Route, Kind: string;
  Inventory: TJSONData;
  Effects, Files, Hashes, RouteIDs: TJSONArray;
  Effect, Item, Candidates, Replacements: TJSONObject;
  NewFiles: TStringList;
  I, J: Integer;
begin
  VerifyContentAttempt(Plan, PlanDigest, Attempt);
  Require((InventoryRaw <> '') and IsSHA256(Plan.Get('inventory_body_sha256', '')) and
    (BytesSHA256(InventoryRaw) = Plan.Strings['inventory_body_sha256']), 'Inno inventory differs from approved plan');
  Candidates := TJSONObject(Plan.Find('candidate_sha256', jtObject));
  Replacements := TJSONObject(Plan.Find('replacement_sha256', jtObject));
  Require((Candidates <> nil) and (Replacements <> nil), 'Plan has no authenticated Inno destinations');
  Tree := SitePackagesPaths(Plan, PlanDigest, Attempt, ProofDir);
  InstallDir := UTF8Decode(Plan.Strings['install_dir']);
  Inventory := GetJSON(InventoryRaw, True);
  Result := nil;
  NewFiles := TStringList.Create;
  NewFiles.UseLocale := False;
  try
    try
      NewFiles.Sorted := True;
      NewFiles.Duplicates := dupError;
      NewFiles.CaseSensitive := True;
      Require(Inventory is TJSONObject, 'Invalid Inno inventory');
      Effects := TJSONObject(Inventory).Arrays['effects'];
      Result := TJSONArray.Create;
      for I := 0 to Effects.Count - 1 do
      begin
        Effect := Effects.Objects[I];
        if (Effect.Get('section', '') <> 'files') or (Effect.Get('mode', '') = 'classic') then Continue;
        Files := Effect.Arrays['files'];
        Hashes := Effect.Arrays['sha256'];
        RouteIDs := TJSONArray(Effect.Find('routes', jtArray));
        Require((RouteIDs <> nil) and (Files.Count = Hashes.Count) and (Files.Count = RouteIDs.Count),
          'Missing or inconsistent authenticated Inno route IDs');
        for J := 0 to Files.Count - 1 do
        begin
          Route := RouteIDs.Strings[J];
          Require(Route = IntToStr(Result.Count + 1), 'Unexpected or duplicate Inno route ID');
          Relative := UTF8Decode(Files.Strings[J]);
          Require(Copy(Relative, 1, 6) = '{app}\', 'Inno route is outside the installation root');
          Target := InstallDir + Copy(Relative, 6, MaxInt);
          ValidatePath(Target, False);
          Hash := Hashes.Strings[J];
          Require(IsSHA256(Hash) and
            (MatchesDestination(Candidates, Target, Hash) xor MatchesDestination(Replacements, Target, Hash)),
            'Inno route is absent or ambiguous in the approved plan');
          StageName := UTF8Encode(ExtractFileName(Target));
          if Below(Target, Tree.Target) then
          begin
            Require(not UnicodeSameText(Target, Tree.Target), 'Inno file collides with site-packages root');
            Kind := 'tree';
            Parent := Tree.Incoming + Copy(ExtractFileDir(Target), Length(Tree.Target) + 1, MaxInt);
          end
          else if MatchesDestination(Candidates, Target, Hash) then
          begin
            Kind := 'addition';
            Require(NewFiles.IndexOf(PathKey(UnicodeLowerCase(Target))) < 0, 'Ambiguous new Inno file');
            NewFiles.Add(PathKey(UnicodeLowerCase(Target)));
            StageName := StageGUID(Attempt + ':' + Route);
            Parent := ExistingPublicationParent(Plan, Target) + '\.padit-stage-' + UnicodeString(Attempt);
          end
          else
          begin
            Kind := 'replacement';
            Parent := ExtractFileDir(Target);
          end;
          Require((Pos(#13, Parent) = 0) and (Pos(#10, Parent) = 0) and
            (Pos(#13, StageName) = 0) and (Pos(#10, StageName) = 0) and
            (StageName <> '') and (Trim(StageName) = StageName) and
            (StageName[1] <> #39), 'Unsafe Inno route value');
          Item := TJSONObject.Create;
          Result.Add(Item);
          Item.Add('route', Route);
          Item.Add('kind', Kind);
          Item.Add('directory', UTF8Encode(Parent));
          Item.Add('name', StageName);
          Item.Add('target', UTF8Encode(Target));
          Item.Add('sha256', Hash);
        end;
      end;
      Require(Result.Count > 0, 'Inno inventory has no transition content');
    except
      FreeAndNil(Result);
      raise;
    end;
  finally
    NewFiles.Free;
    Inventory.Free;
  end;
end;

procedure RequireInstallPublicationCoverage(Plan, Backup: TJSONObject; const InventoryRaw: RawByteString;
  const PlanDigest, Attempt: string; const ProofDir, PackageCA: UnicodeString;
  const HTTPSDigest, PackageDigest: string);
var
  Routes, Candidates, Directories: TJSONArray;
  Route: TJSONObject;
  Tree: TSitePackagesPaths;
  Path, InstallDir: UnicodeString;
  I, J: Integer;
  Covered: Boolean;
begin
  Tree := SitePackagesPaths(Plan, PlanDigest, Attempt, ProofDir);
  VerifiedHistoricalSiteTree(Tree.Target, Backup);
  Require((Attributes(Tree.Proof) = INVALID_FILE_ATTRIBUTES) and
    (Attributes(Tree.Retained) = INVALID_FILE_ATTRIBUTES) and
    (Attributes(Tree.Quarantine) = INVALID_FILE_ATTRIBUTES),
    'Unexpected site-packages publication before installer launch');
  RequireNoUnattributedAdditions(Plan);
  Routes := InnoContentRoutes(Plan, InventoryRaw, PlanDigest, Attempt, ProofDir);
  try
    InstallDir := UTF8Decode(Plan.Strings['install_dir']);
    Candidates := Plan.Arrays['installed_candidates'];
    for I := 0 to Candidates.Count - 1 do
    begin
      Path := UTF8Decode(Candidates.Strings[I]);
      Covered := (UnicodeSameText(Path, InstallDir + '\padit-transition-https.cabundle') and
        MatchesDestination(Plan.Objects['candidate_sha256'], Path, HTTPSDigest)) or
        (UnicodeSameText(Path, PackageCA) and
        MatchesDestination(Plan.Objects['candidate_sha256'], Path, PackageDigest));
      for J := 0 to Routes.Count - 1 do
      begin
        Route := Routes.Objects[J];
        if (Route.Strings['kind'] <> 'replacement') and
          UnicodeSameText(Path, UTF8Decode(Route.Strings['target'])) then Covered := True;
      end;
      Require(Covered, 'No authenticated publication route for: ' + UTF8Encode(Path));
      if not Below(Path, Tree.Target) then VerifyPublicationVolume(ExistingPublicationParent(Plan, Path));
    end;
    Directories := Plan.Arrays['new_directories'];
    for I := 0 to Directories.Count - 1 do
    begin
      Path := UTF8Decode(Directories.Strings[I]);
      ValidatePath(Path, True);
      Require(Below(Path, InstallDir) and not UnicodeSameText(Path, InstallDir),
        'Unapproved Inno directory');
      if not Below(Path, Tree.Target) then VerifyPublicationVolume(ExistingPublicationParent(Plan, Path));
    end;
  finally
    Routes.Free;
  end;
end;

procedure SecureContentPath(const Path, Parent: UnicodeString);
var
  Pins: TDirectoryPins;
begin
  Require(Below(Path, Parent) and not UnicodeSameText(Path, Parent), 'Private content path escaped its parent');
  if not UnicodeSameText(ExtractFileDir(Path), Parent) then SecureContentPath(ExtractFileDir(Path), Parent);
  Pins := nil;
  try
    PinParents(Path, Pins);
    SecureDirectory(Path, False, UnicodeSameText(ExtractFileDir(Path), Parent));
  finally
    ReleasePins(Pins);
  end;
end;

function OpenInnoContentMap(Plan: TJSONObject; const InventoryRaw: RawByteString;
  const PlanDigest, Attempt: string; const ProofDir: UnicodeString; Prepare: Boolean;
  out MapPath: UnicodeString; out Digest: string): THandle;
var
  Tree: TSitePackagesPaths;
  Pins: TDirectoryPins;
  Routes: TJSONArray;
  Item: TJSONObject;
  Inventory: TJSONData;
  Effects, Directories: TJSONArray;
  Effect: TJSONObject;
  MapText, Names, Path, Temp, Suffix: UnicodeString;
  Bytes: RawByteString;
  Stream: THandleStream;
  Handle: THandle;
  ID: TGUID;
  I, J: Integer;

  procedure PrepareTreeDirectory(const Relative: UnicodeString);
  begin
    if not Below(Relative, '{app}\lib\site-packages') then Exit;
    Path := Tree.Incoming + Copy(Relative, Length('{app}\lib\site-packages') + 1, MaxInt);
    ValidatePath(Path, True);
    SecureContentPath(Path, ExtractFileDir(Tree.PrivateRoot));
  end;

begin
  Routes := InnoContentRoutes(Plan, InventoryRaw, PlanDigest, Attempt, ProofDir);
  Pins := nil;
  try
    Tree := SitePackagesPaths(Plan, PlanDigest, Attempt, ProofDir);
    MapPath := IncludeTrailingPathDelimiter(ProofDir) + 'inno-' + UnicodeString(Attempt) + '.ini';
    PinParents(MapPath, Pins);
    CheckStorageTree(ProofDir);
    MapText := UnicodeString(#$FEFF) + '[binding]'#13#10 +
      'plan=' + UnicodeString(PlanDigest) + #13#10 + 'attempt=' + UnicodeString(Attempt) + #13#10 +
      '[destinations]'#13#10;
    Names := '[names]'#13#10;
    for I := 0 to Routes.Count - 1 do
    begin
      Item := Routes.Objects[I];
      Suffix := UnicodeString(Item.Strings['route']) + '=';
      MapText := MapText + Suffix + UTF8Decode(Item.Strings['directory']) + #13#10;
      Names := Names + Suffix + UTF8Decode(Item.Strings['name']) + #13#10;
    end;
    MapText := MapText + Names;
    SetLength(Bytes, Length(MapText) * SizeOf(WideChar));
    Move(MapText[1], Bytes[1], Length(Bytes));
    Digest := BytesSHA256(Bytes);
    if Prepare and (Attributes(MapPath) = INVALID_FILE_ATTRIBUTES) then
    begin
      for I := 0 to Routes.Count - 1 do
      begin
        Item := Routes.Objects[I];
        Path := UTF8Decode(Item.Strings['directory']);
        if Item.Strings['kind'] = 'tree' then SecureContentPath(Path, ExtractFileDir(Tree.PrivateRoot))
        else if Item.Strings['kind'] = 'addition' then SecureContentPath(Path, ExtractFileDir(Path))
        else Require(Attributes(UTF8Decode(Item.Strings['target'])) <> INVALID_FILE_ATTRIBUTES,
          'Historical replacement no longer exists');
      end;
      Inventory := GetJSON(InventoryRaw, True);
      try
        Effects := TJSONObject(Inventory).Arrays['effects'];
        for I := 0 to Effects.Count - 1 do
        begin
          Effect := Effects.Objects[I];
          if Effect.Get('mode', '') = 'classic' then Continue;
          if Effect.Strings['section'] = 'files' then
          begin
            Directories := Effect.Arrays['directories'];
            for J := 0 to Directories.Count - 1 do PrepareTreeDirectory(UTF8Decode(Directories.Strings[J]));
          end
          else if Effect.Strings['section'] = 'dirs' then PrepareTreeDirectory(UTF8Decode(Effect.Strings['destination']));
        end;
      finally
        Inventory.Free;
      end;
      Require(CreateGUID(ID) = 0, 'Cannot allocate Inno content map');
      Temp := MapPath + UnicodeString(GUIDToString(ID)) + '.tmp';
      Handle := OpenStorageFile(Temp, GENERIC_WRITE, 0, CREATE_NEW);
      if Handle = INVALID_HANDLE_VALUE then RaiseNTFSError(Temp, 'create protected content map');
      try
        try
          Stream := THandleStream.Create(Handle);
          try
            Stream.WriteBuffer(Bytes[1], Length(Bytes));
            if not FlushFileBuffers(Handle) then RaiseNTFSError(Temp, 'flush protected content map');
          finally
            Stream.Free;
          end;
        finally
          CloseHandle(Handle);
        end;
        if not MoveFileExW(PWideChar(Temp), PWideChar(MapPath), MoveWriteThrough) then RaiseNTFSError(MapPath, 'publish protected content map');
      except
        DeleteFileW(PWideChar(Temp));
        raise;
      end;
    end;
    Result := OpenStorageFile(MapPath, GENERIC_READ, FILE_SHARE_READ, OPEN_EXISTING);
    if Result = INVALID_HANDLE_VALUE then RaiseNTFSError(MapPath, 'open protected content map');
    try
      Require(FileSHA256(Result) = Digest, 'Protected Inno content map differs from the approved attempt');
    except
      CloseHandle(Result);
      raise;
    end;
  finally
    ReleasePins(Pins);
    Routes.Free;
  end;
end;

procedure ReconcileInnoFiles(Plan: TJSONObject; const InventoryRaw: RawByteString;
  const PlanDigest, Attempt: string; const ProofDir: UnicodeString; Rollback: Boolean);
var
  Routes: TJSONArray;
  Item: TJSONObject;
  I: Integer;
  Target, MapPath: UnicodeString;
  Hash, MapDigest: string;
  Map, Image: THandle;
  Pins: TDirectoryPins;
begin
  Map := OpenInnoContentMap(Plan, InventoryRaw, PlanDigest, Attempt, ProofDir, False, MapPath, MapDigest);
  try
    Routes := InnoContentRoutes(Plan, InventoryRaw, PlanDigest, Attempt, ProofDir);
    try
      for I := 0 to Routes.Count - 1 do
      begin
        Item := Routes.Objects[I];
        Target := UTF8Decode(Item.Strings['target']);
        if (Item.Strings['kind'] = 'replacement') and not Rollback then
        begin
          Pins := nil;
          try
            PinParents(Target, Pins);
            Image := CreateFileW(PWideChar(Target), GENERIC_READ, FILE_SHARE_READ, nil, OPEN_EXISTING,
              FILE_FLAG_OPEN_REPARSE_POINT, 0);
            if Image = INVALID_HANDLE_VALUE then RaiseNTFSError(Target, 'open historical replacement');
            try
              ObjectIdentity(Image);
              CheckStreams(Image);
              Require(MatchesDestination(Plan.Objects['replacement_sha256'], Target, FileSHA256(Image)),
                'Installed historical replacement differs from inventory: ' + UTF8Encode(Target));
            finally
              CloseHandle(Image);
            end;
          finally
            ReleasePins(Pins);
          end;
        end;
        if Item.Strings['kind'] <> 'addition' then Continue;
        Hash := Item.Strings['sha256'];
        if Rollback then
          RollbackRestorePublication(Plan, PlanDigest, Attempt, Hash, ProofDir, Target)
        else
        begin
          SealExtractedRestoreFile(Plan, PlanDigest, Attempt, Hash, ProofDir, Target, Item.Strings['name']);
          PublishPreparedRestoreFile(Plan, PlanDigest, Attempt, Hash, ProofDir, Target);
        end;
      end;
    finally
      Routes.Free;
    end;
  finally
    CloseHandle(Map);
  end;
end;

procedure RequireEmptyPublishedDirectory(const Path: UnicodeString);
var
  Search: THandle;
  Item: TWin32FindDataW;
begin
  Search := FindFirstFileW(PWideChar(Path + '\*'), Item);
  if Search = INVALID_HANDLE_VALUE then
  begin
    Require(GetLastError = ERROR_FILE_NOT_FOUND, 'Cannot verify publication directory is empty');
    Exit;
  end;
  try
    repeat
      Require((UnicodeString(Item.cFileName) = '.') or (UnicodeString(Item.cFileName) = '..'),
        'Publication directory is not empty; preserved');
    until not FindNextFileW(Search, Item);
    Require(GetLastError = ERROR_NO_MORE_FILES, 'Cannot verify publication directory is empty');
  finally
    Windows.FindClose(Search);
  end;
end;

function CompareInnoDirectoryPaths(A, B: Pointer): Integer;
var
  Left, Right: UnicodeString;
begin
  Left := UTF8Decode(TJSONData(A).AsString);
  Right := UTF8Decode(TJSONData(B).AsString);
  Result := Length(Left) - Length(Right);
  if Result = 0 then Result := UnicodeCompareText(Left, Right);
end;

procedure ReconcileInnoDirectories(Plan: TJSONObject; const PlanDigest, Attempt: string;
  const ProofDir: UnicodeString; Rollback: Boolean);
var
  Paths: TJSONArray;
  Tree: TSitePackagesPaths;
  I: Integer;

  procedure Resolve(const Target: UnicodeString);
  var
    Anchor, StageRoot, Stage, Path: UnicodeString;
    StageName, Hash, Identity: string;
    Context: TPublicationContext;
    Proof: TJSONObject;
    Pins: TDirectoryPins;
    Handle: THandle;
    Volume: DWORD;
    ID: TGUID;
    Disposition: Byte;
    BeforeRename, AfterRename: TFileTime;
  begin
    if Below(Target, Tree.Target) then Exit;
    ValidatePath(Target, True);
    Require(Below(Target, UTF8Decode(Plan.Strings['install_dir'])) and
      not UnicodeSameText(Target, UTF8Decode(Plan.Strings['install_dir'])), 'Unapproved Inno directory');
    Context.Identity := TJSONObject.Create;
    Proof := nil;
    Pins := nil;
    try
      Anchor := ExistingPublicationParent(Plan, Target);
      Volume := VerifyPublicationVolume(Anchor);
      Hash := BytesSHA256(UTF8Encode(Target));
      Context.Proof := IncludeTrailingPathDelimiter(ProofDir) + 'directory-' + UnicodeString(Hash) + '.json';
      Context.Identity.Add('schema_version', 1);
      Context.Identity.Add('transition_id', Plan.Strings['transition_id']);
      Context.Identity.Add('plan_sha256', PlanDigest);
      Context.Identity.Add('installer_sha256', Plan.Strings['installer_sha256']);
      Context.Identity.Add('attempt', Attempt);
      Context.Identity.Add('destination', UTF8Encode(Target));
      PinParents(Context.Proof, Pins);
      CheckStorageTree(ProofDir);
      Proof := ReadPublicationProof(Context);
      StageName := '';
      if Proof <> nil then StageName := Proof.Strings['stage_name']
      else if not Rollback then
      begin
        Require(CreateGUID(ID) = 0, 'Cannot allocate private directory');
        StageName := GUIDToString(ID);
      end;
      if Rollback and (Attributes(Target) = INVALID_FILE_ATTRIBUTES) then Exit;
      PinParents(Target, Pins);
      StageRoot := Anchor + '\.padit-dirs-' + UnicodeString(Attempt);
      Stage := StageRoot + '\' + UnicodeString(StageName);
      Path := Target;
      if Attributes(Target) = INVALID_FILE_ATTRIBUTES then
      begin
        Require(not Rollback, 'Published directory disappeared during rollback');
        SecureDirectory(StageRoot, False, True);
        PinParents(Stage, Pins);
        Path := Stage;
        if Proof = nil then
        begin
          SecureDirectory(Stage, True);
        end;
      end;
      Require((Proof <> nil) or (Path = Stage), 'Foreign Inno directory was preserved');
      Handle := CreateFileW(PWideChar(Path), GENERIC_READ or FILE_WRITE_ATTRIBUTES or DeleteAccess,
        FILE_SHARE_READ or FILE_SHARE_WRITE, nil, OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS or FILE_FLAG_OPEN_REPARSE_POINT, 0);
      if Handle = INVALID_HANDLE_VALUE then RaiseNTFSError(Path, 'open publication directory');
      try
        Identity := TreeHandleIdentity(Handle, True, Hash);
        if Rollback or (Path = Stage) then RequireEmptyPublishedDirectory(Path);
        Require(Copy(Identity, 1, 8) = IntToHex(Volume, 8), 'Directory publication crosses NTFS volumes: ' + UTF8Encode(Target));
        if Proof = nil then
        begin
          Context.Identity.Add('stage_name', StageName);
          Context.Identity.Add('identity', Identity);
          SavePublicationProof(Context.Proof, Context.Identity);
        end
        else
          Require((Proof.Strings['stage_name'] = StageName) and (Proof.Strings['identity'] = Identity),
            'Substituted Inno directory was preserved');
        if Rollback then
        begin
          Disposition := 1;
          Require(SetFileInformation(Handle, DeleteFileDispositionInfo, @Disposition, SizeOf(Disposition)),
            'Published Inno directory could not be removed while empty; preserved');
        end
        else if Path = Stage then
        begin
          if not GetFileTime(Handle, @BeforeRename, nil, nil) then RaiseNTFSError(Stage, 'read directory creation time before publication');
          RenamePublicationFile(Handle, Target);
          if not GetFileTime(Handle, @AfterRename, nil, nil) then RaiseNTFSError(NTFSHandlePath(Handle), 'read creation time after publication');
          if (BeforeRename.dwHighDateTime <> AfterRename.dwHighDateTime) or
            (BeforeRename.dwLowDateTime <> AfterRename.dwLowDateTime) then
            if not SetFileTime(Handle, @BeforeRename, nil, nil) then RaiseNTFSError(NTFSHandlePath(Handle), 'restore creation time after publication');
          Require(TreeHandleIdentity(Handle, True, Hash) = Identity, 'Published directory identity changed');
        end;
      finally
        CloseHandle(Handle);
      end;
    finally
      Proof.Free;
      Context.Identity.Free;
      ReleasePins(Pins);
    end;
  end;

begin
  VerifyContentAttempt(Plan, PlanDigest, Attempt);
  Tree := SitePackagesPaths(Plan, PlanDigest, Attempt, ProofDir);
  // JSON strings are UTF-8. An ANSI TStringList would transcode them on insertion.
  Paths := TJSONArray(Plan.Arrays['new_directories'].Clone);
  try
    Paths.Sort(@CompareInnoDirectoryPaths);
    for I := 1 to Paths.Count - 1 do
      Require(CompareInnoDirectoryPaths(Paths.Items[I - 1], Paths.Items[I]) <> 0,
        'Duplicate Inno directory in approved plan');
    if Rollback then
      for I := Paths.Count - 1 downto 0 do Resolve(UTF8Decode(Paths.Strings[I]))
    else
      for I := 0 to Paths.Count - 1 do Resolve(UTF8Decode(Paths.Strings[I]));
  finally
    Paths.Free;
  end;
end;

function Clock(Value: QWord): TFileTime;
begin
  Result.dwLowDateTime := DWORD(Value);
  Result.dwHighDateTime := DWORD(Value shr 32);
end;

function ComparableNTFSPermissions(const Descriptor: UTF8String): UTF8String;
var
  Dacl, Finish, AutoInherited: SizeInt;
begin
  Result := Descriptor;
  Dacl := Pos('D:', Result);
  Finish := Pos('(', Result);
  if Finish = 0 then Finish := Length(Result) + 1;
  AutoInherited := Pos('AI', Copy(Result, Dacl + 2, Finish - Dacl - 2));
  if (Dacl > 0) and (AutoInherited > 0) then Delete(Result, Dacl + AutoInherited + 1, 2);
end;

procedure ApplyMetadata(FileHandle: THandle; Entry: TJSONObject);
var
  Created, Accessed, Written: TFileTime;
  Descriptor: PSECURITY_DESCRIPTOR;
  Attr, Revision, Parts: DWORD;
  Control: SECURITY_DESCRIPTOR_CONTROL;
  Info: TByHandleFileInformation;
  Basic: TFileBasicMetadata;
begin
  Created := Clock(Entry.QWords['created']);
  Accessed := Clock(Entry.QWords['accessed']);
  Written := Clock(Entry.QWords['written']);
  if not SetFileTime(FileHandle, @Created, @Accessed, @Written) then
    RaiseNTFSError(Original(Entry), 'restore timestamps');
  Attr := DWORD(Entry.QWords['attributes']) and FileMetadata;
  if Attr = 0 then Attr := FILE_ATTRIBUTE_NORMAL;
  FillChar(Basic, SizeOf(Basic), 0);
  Basic.Attributes := Attr;
  if not SetFileInformation(FileHandle, 0, @Basic, SizeOf(Basic)) then RaiseNTFSError(Original(Entry), 'restore attributes');
  if not GetFileInformationByHandle(FileHandle, Info) then RaiseNTFSError(Original(Entry), 'read restored attributes');
  Require(((Info.dwFileAttributes and FileMetadata) = (Attr and FileMetadata)) and
    (CompareFileTime(@Info.ftCreationTime, @Created) = 0) and
    (CompareFileTime(@Info.ftLastAccessTime, @Accessed) = 0) and
    (CompareFileTime(@Info.ftLastWriteTime, @Written) = 0), 'Verify restored NTFS metadata: timestamps or attributes differ at ' + Entry.Strings['source']);
  // Reapplying an identical DACL may clear the NTFS auto-inherited flag.
  if ComparableNTFSPermissions(SDDL(FileHandle)) = ComparableNTFSPermissions(Entry.Strings['sddl']) then Exit;
  if not SddlToDescriptor(PWideChar(UTF8Decode(Entry.Strings['sddl'])), 1, Descriptor, nil) then
    RaiseNTFSError(Original(Entry), 'decode saved NTFS permissions');
  try
    if not GetSecurityDescriptorControl(Descriptor, @Control, @Revision) then
      RaiseNTFSError(Original(Entry), 'read saved NTFS protection flag');
    Parts := OwnerGroupDacl;
    if (Control and $1000) <> 0 then Parts := Parts or DWORD($80000000) // protected DACL
    else Parts := Parts or DWORD($20000000); // unprotected DACL
    if not SetKernelObjectSecurity(FileHandle, Parts, Descriptor) then
      RaiseNTFSError(Original(Entry), 'restore original NTFS permissions');
    if ComparableNTFSPermissions(SDDL(FileHandle)) <> ComparableNTFSPermissions(Entry.Strings['sddl']) then
      RejectNTFS(Original(Entry), 'verify restored NTFS permissions', 'owner, group or DACL differs from manifest');
  finally
    LocalFree(HLOCAL(Descriptor));
  end;
end;

function OpenFileForRestoration(const Path: UnicodeString; Attr, Flags: DWORD): THandle;
const
  Access = GENERIC_READ or GENERIC_WRITE or WRITE_DAC or WRITE_OWNER;
var
  Metadata: THandle;
  Info: TByHandleFileInformation;
  Basic: TFileBasicMetadata;
  RemovedReadOnly: Boolean;
begin
  if Attr = INVALID_FILE_ATTRIBUTES then
    Exit(CreateFileW(PWideChar(Path), Access, 0, nil, CREATE_NEW, Flags, 0));
  if (Attr and FILE_ATTRIBUTE_READONLY) = 0 then
    Exit(CreateFileW(PWideChar(Path), Access, 0, nil, OPEN_EXISTING, Flags, 0));

  // Attribute-only access can coexist with the exclusive content handle.
  Metadata := CreateFileW(PWideChar(Path), FILE_READ_ATTRIBUTES or FILE_WRITE_ATTRIBUTES,
    FILE_SHARE_READ or FILE_SHARE_WRITE, nil, OPEN_EXISTING, Flags, 0);
  if Metadata = INVALID_HANDLE_VALUE then RaiseNTFSError(Path, 'open read-only restoration destination');
  RemovedReadOnly := False;
  Result := INVALID_HANDLE_VALUE;
  try
    Require(GetFileInformationByHandle(Metadata, Info) and (Info.nNumberOfLinks = 1) and
      ((Info.dwFileAttributes and (FILE_ATTRIBUTE_REPARSE_POINT or FILE_ATTRIBUTE_DIRECTORY or
        FILE_ATTRIBUTE_ENCRYPTED)) = 0), 'Verify read-only restoration destination: unsafe object at ' + UTF8Encode(Path));
    FillChar(Basic, SizeOf(Basic), 0);
    Basic.Attributes := (Info.dwFileAttributes and FileMetadata) and not FILE_ATTRIBUTE_READONLY;
    if Basic.Attributes = 0 then Basic.Attributes := FILE_ATTRIBUTE_NORMAL;
    if not SetFileInformation(Metadata, 0, @Basic, SizeOf(Basic)) then RaiseNTFSError(Path, 'clear read-only attribute');
    RemovedReadOnly := True;
    Result := CreateFileW(PWideChar(Path), Access, 0, nil, OPEN_EXISTING, Flags, 0);
  finally
    if RemovedReadOnly and (Result = INVALID_HANDLE_VALUE) then
    begin
      Basic.Attributes := Info.dwFileAttributes and FileMetadata;
      if not SetFileInformation(Metadata, 0, @Basic, SizeOf(Basic)) then RaiseNTFSError(Path, 'reinstate read-only attribute');
    end;
    CloseHandle(Metadata);
  end;
end;

procedure RestoreEntry(Entry: TJSONObject; const BackupRoot: UnicodeString; DirectoryMetadata: Boolean);
var
  Pins: TDirectoryPins;
  Path: UnicodeString;
  Source, Target: THandle;
  ReadCount, Written, Attr, Flags: DWORD;
  Info: TByHandleFileInformation;
  Data: array[0..65535] of Byte;
  IsDirectory: Boolean;
begin
  Path := Original(Entry);
  IsDirectory := Entry.Booleans['directory'];
  Pins := nil;
  try
    PinParents(Path, Pins);
    Attr := Attributes(Path);
    if IsDirectory and (Attr = INVALID_FILE_ATTRIBUTES) then
      Require(CreateDirectoryW(PWideChar(Path), nil), 'Cannot create historical directory');
    if IsDirectory and not DirectoryMetadata then Exit;
    Flags := FILE_FLAG_OPEN_REPARSE_POINT or FILE_FLAG_BACKUP_SEMANTICS;
    if IsDirectory then
      Target := CreateFileW(PWideChar(Path), GENERIC_READ or GENERIC_WRITE or WRITE_DAC or WRITE_OWNER,
        FILE_SHARE_READ or FILE_SHARE_WRITE, nil, OPEN_EXISTING, Flags, 0)
    else
      Target := OpenFileForRestoration(Path, Attr, Flags);
    if Target = INVALID_HANDLE_VALUE then RaiseNTFSError(Path, 'open historical restoration destination');
    try
      Require(GetFileInformationByHandle(Target, Info) and
        ((Info.dwFileAttributes and (FILE_ATTRIBUTE_REPARSE_POINT or FILE_ATTRIBUTE_ENCRYPTED)) = 0) and
        (((Info.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY) <> 0) = IsDirectory) and
        (IsDirectory or (Info.nNumberOfLinks = 1)), 'Verify restoration identity: unsafe object at ' + UTF8Encode(Path));
      if not IsDirectory then
      begin
        CheckStreams(Target);
        Source := OpenStorageFile(IncludeTrailingPathDelimiter(BackupRoot) +
          UTF8Decode(Entry.Strings['backup']), GENERIC_READ, FILE_SHARE_READ, OPEN_EXISTING);
        Require(Source <> INVALID_HANDLE_VALUE, 'Cannot read verified backup file');
        try
          Require((FileSHA256(Source) = Entry.Strings['sha256']) and
            (SetFilePointer(Source, 0, nil, FILE_BEGIN) = 0), 'Backup changed before restoration');
          repeat
            Require(ReadFile(Source, Data[0], SizeOf(Data), ReadCount, nil), 'Cannot read backup data');
            if ReadCount = 0 then Break;
            Require(WriteFile(Target, Data[0], ReadCount, Written, nil) and (Written = ReadCount),
              'Incomplete restoration write');
          until False;
          Require(SetEndOfFile(Target) and FlushFileBuffers(Target), 'Cannot flush restored file');
          Require(FileSHA256(Target) = Entry.Strings['sha256'], 'Restored file SHA256 differs from backup');
        finally
          CloseHandle(Source);
        end;
      end;
      ApplyMetadata(Target, Entry);
    finally
      CloseHandle(Target);
    end;
  finally
    ReleasePins(Pins);
  end;
end;

procedure RemoveInstalledFile(const Path: UnicodeString; const ExpectedDigest: string = '');
var
  Pins: TDirectoryPins;
  Handle: THandle;
  Info: TByHandleFileInformation;
  DeleteFileInfo: Byte;
begin
  Pins := nil;
  if Attributes(Path) = INVALID_FILE_ATTRIBUTES then Exit;
  try
    PinParents(Path, Pins);
    Handle := CreateFileW(PWideChar(Path), DeleteAccess or GENERIC_READ, 0,
      nil, OPEN_EXISTING, FILE_FLAG_OPEN_REPARSE_POINT, 0);
    Require(Handle <> INVALID_HANDLE_VALUE, 'Cannot open a recorded installation addition for removal');
    try
      Require(GetFileInformationByHandle(Handle, Info) and (Info.nNumberOfLinks = 1) and
        ((Info.dwFileAttributes and (FILE_ATTRIBUTE_DIRECTORY or FILE_ATTRIBUTE_REPARSE_POINT)) = 0),
        'Cannot remove an unsafe installation addition');
      CheckStreams(Handle);
      if ExpectedDigest <> '' then
        Require(FileSHA256(Handle) = ExpectedDigest,
          'Unexpected content in new trust file, preserved: ' + UTF8Encode(Path));
      DeleteFileInfo := 1;
      Require(SetFileInformation(Handle, 4, @DeleteFileInfo, SizeOf(DeleteFileInfo)),
        'Cannot remove a recorded installation addition');
    finally
      CloseHandle(Handle);
    end;
  finally
    ReleasePins(Pins);
  end;
end;

procedure RollbackInnoTrustFiles(Plan: TJSONObject; const HTTPSCA, PackageCA: UnicodeString);

  procedure RemoveNewTrustFile(const Path: UnicodeString);
  var
    Digests: TJSONData;
  begin
    Digests := Plan.Objects['candidate_sha256'].Find(UTF8Encode(Path), jtArray);
    if Digests = nil then Exit; // Replacements are restored from the verified backup.
    Require((TJSONArray(Digests).Count = 1) and IsSHA256(TJSONArray(Digests).Strings[0]),
      'Invalid trust file digest in approved plan');
    RemoveInstalledFile(Path, TJSONArray(Digests).Strings[0]);
  end;

begin
  RemoveNewTrustFile(HTTPSCA);
  RemoveNewTrustFile(PackageCA);
end;

procedure RestoreFiles(Manifest: TJSONObject; const BackupRoot: UnicodeString;
  const InstalledFiles: TBackupPaths; DeferredFiles: TStrings);
var
  Entries: TJSONArray;
  Entry: TJSONObject;
  Path: UnicodeString;
  Token: THandle;
  Requested, OriginalPrivileges: TTokenPrivileges;
  Returned: DWORD;
  I: Integer;
begin
  Require(OpenProcessToken(GetCurrentProcess, TOKEN_ADJUST_PRIVILEGES or TOKEN_QUERY, @Token),
    'Cannot open restore privilege token');
  try
    FillChar(Requested, SizeOf(Requested), 0);
    Requested.PrivilegeCount := 1;
    Requested.Privileges[0].Attributes := SE_PRIVILEGE_ENABLED;
    Require(LookupPrivilegeValueW(nil, 'SeRestorePrivilege', @Requested.Privileges[0].Luid),
      'Cannot locate restore privilege');
    SetLastError(ERROR_SUCCESS);
    Require(AdjustTokenPrivileges(Token, False, @Requested, SizeOf(OriginalPrivileges),
      @OriginalPrivileges, @Returned) and (GetLastError = ERROR_SUCCESS),
      'Restore privilege is not available');
    try
      Entries := Manifest.Arrays['entries'];
      for I := 0 to Entries.Count - 1 do
      begin
        Entry := Entries.Objects[I];
        if (Entry.Find('artifact') = nil) and
          ((DeferredFiles = nil) or (DeferredFiles.IndexOf(Entry.Strings['source']) < 0)) then
          RestoreEntry(Entry, BackupRoot, False);
      end;
      for Path in InstalledFiles do RemoveInstalledFile(Path);
      for I := Entries.Count - 1 downto 0 do
      begin
        Entry := Entries.Objects[I];
        if (Entry.Find('artifact') = nil) and Entry.Booleans['directory'] then
          RestoreEntry(Entry, BackupRoot, True);
      end;
    finally
      AdjustTokenPrivileges(Token, False, @OriginalPrivileges, 0, nil, nil);
    end;
  finally
    CloseHandle(Token);
  end;
end;

procedure RestoreVerifiedFiles(const BackupRoot, InstallDir, CacheDir: UnicodeString;
  const TransitionID, Digest: string; const Scope, InstalledFiles: TBackupPaths;
  DeferredFiles: TStrings);
var
  Manifest: TJSONObject;
begin
  Manifest := LoadVerifiedBackup(BackupRoot, TransitionID, Digest);
  try
    CheckRestorePaths(Manifest, Scope, ExcludeTrailingPathDelimiter(
      ExtractFileDir(ExcludeTrailingPathDelimiter(BackupRoot))), InstallDir, CacheDir, InstalledFiles);
    RestoreFiles(Manifest, BackupRoot, InstalledFiles, DeferredFiles);
  finally
    Manifest.Free;
  end;
end;

end.
