unit transitionhandoff;

{$mode objfpc}{$H+}

interface

uses Windows, SysUtils, transitionsecurity;

const
  PayloadSetupLock = 7;
  PayloadInstallerDERLock = 8;
  PayloadInventoryLock = 9;

type
  EHandoff = class(Exception);
  TPayloadLocks = array[0..PayloadInventoryLock] of THandle;

procedure StagePayload(const SourceDir, Destination: UnicodeString; const ManifestDigest: string);
procedure ReleasePayload(var Locks: TPayloadLocks);
procedure CheckStagedRunningEngine(const Root, ImagePath: UnicodeString; Image: THandle;
  const Policy: TTransitionSignerPolicy; const ApprovedDigest: string);
procedure LockVerifiedPayload(const Directory: UnicodeString; const ApprovedDigest: string;
  out Locks: TPayloadLocks);
procedure CheckStagedInstallerAuthenticode(const Root: UnicodeString; Installer: THandle;
  const Policy: TTransitionSignerPolicy; const ApprovedDigest: string);
procedure CheckStagedPayload(const Directory: UnicodeString; const ApprovedDigest: string);
function RequireApprovedAgentInventory(const Directory: UnicodeString; const ApprovedDigest: string): RawByteString;
function OpenProducer(PID: DWORD; Created: QWord; const ImagePath: UnicodeString; AllowExited: Boolean = False): THandle;
procedure WaitForProducer(Producer: THandle; Timeout: DWORD);

implementation

uses Classes, base64, fpjson, jsonparser, jsonscanner, transitionstorage, transitionauthenticode;

const
  Components: array[0..6] of UnicodeString = ('waptagent.exe', 'patchs/wapttransition.exe',
    'certificates/https.pem', 'certificates/packages.pem',
    'waptagent.sha256', 'signer-policy.json', 'setup.py');
  QueryLimited = $1000;

procedure Require(Condition: Boolean; const MessageText: string);
begin
  if not Condition then raise EHandoff.Create(MessageText);
end;

function FileHandle(const Path: UnicodeString; Protected: Boolean): THandle;
begin
  if Protected then Result := OpenStorageFile(Path, GENERIC_READ, FILE_SHARE_READ, OPEN_EXISTING)
  else
  begin
    CheckLocalPath(Path);
    Result := CreateFileW(PWideChar(Path), GENERIC_READ, FILE_SHARE_READ, nil, OPEN_EXISTING,
      FILE_FLAG_OPEN_REPARSE_POINT, 0);
  end;
  Require(Result <> INVALID_HANDLE_VALUE, 'Cannot open transition component');
end;

function Manifest(const Directory: UnicodeString): TJSONObject;
var
  Handle: THandle;
  Stream: THandleStream;
  Parser: TJSONParser;
  Parsed: TJSONData;
begin
  Handle := FileHandle(IncludeTrailingPathDelimiter(Directory) + 'transition.json', True);
  try
    Stream := THandleStream.Create(Handle);
    try
      Require((Stream.Size > 0) and (Stream.Size <= 65536), 'Invalid transition manifest size');
      Parser := TJSONParser.Create(Stream, [joUTF8, joStrict]);
      try
        Parsed := Parser.Parse;
        if not (Parsed is TJSONObject) then
        begin
          Parsed.Free;
          raise EHandoff.Create('Transition manifest must be an object');
        end;
        Result := TJSONObject(Parsed);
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

function ComponentHashes(Data: TJSONObject): TJSONObject;
begin
  Require((Data.Count = 10) and (Data.Find('schema_version', jtNumber) <> nil) and
    (Data.Find('schema_version').AsJSON = '2') and (Data.Find('deployable', jtBoolean) <> nil) and
    Data.Booleans['deployable'], 'Unsupported transition contract');
  Result := TJSONObject(Data.Find('components_sha256', jtObject));
  Require(Result <> nil, 'Missing transition component list');
  Require(Result.Count = Length(Components) - Ord(Result.Find('setup.py') = nil) +
    Ord(Result.Find(IsolatedInstallerDER) <> nil) +
    Ord(Result.Find('agent-inventory.json') <> nil), 'Invalid transition component list');
end;

procedure ReleasePayload(var Locks: TPayloadLocks);
var
  I: Integer;
begin
  for I := Low(Locks) to High(Locks) do
    if Locks[I] <> INVALID_HANDLE_VALUE then
    begin
      CloseHandle(Locks[I]);
      Locks[I] := INVALID_HANDLE_VALUE;
    end;
end;

procedure LockPayload(const Directory: UnicodeString; const ApprovedDigest: string;
  out Locks: TPayloadLocks);
var
  Root, Name: UnicodeString;
  Data, Hashes: TJSONObject;
  I: Integer;
begin
  for I := Low(Locks) to High(Locks) do Locks[I] := INVALID_HANDLE_VALUE;
  Root := IncludeTrailingPathDelimiter(Directory);
  Require(ApprovedDigest <> '', 'Approved manifest digest is missing');
  try
    Locks[0] := FileHandle(Root + 'transition.json', True);
    Require(FileSHA256(Locks[0]) = ApprovedDigest, 'Staged manifest no longer matches approved digest');
    Data := Manifest(Root);
    try
      Hashes := ComponentHashes(Data);
      for I := Low(Components) to High(Components) do
      begin
        Name := Components[I];
        if (Name = 'setup.py') and (Hashes.Find('setup.py') = nil) then Continue;
        Locks[I + 1] := FileHandle(Root + UTF8Decode(StringReplace(UTF8Encode(Name), '/', '\', [rfReplaceAll])), True);
        Require(FileSHA256(Locks[I + 1]) = Hashes.Get(UTF8Encode(Name), ''),
          'Staged component SHA256 mismatch');
      end;
      if Hashes.Find('agent-inventory.json') <> nil then
      begin
        Locks[PayloadInventoryLock] := FileHandle(Root + 'agent-inventory.json', True);
        Require(FileSHA256(Locks[PayloadInventoryLock]) = Hashes.Get('agent-inventory.json', ''),
          'Staged agent inventory SHA256 mismatch');
      end;
      if Hashes.Find(IsolatedInstallerDER) <> nil then
      begin
        Require(Locks[PayloadSetupLock] <> INVALID_HANDLE_VALUE, 'Isolated policy requires signed setup.py');
        Locks[PayloadInstallerDERLock] := FileHandle(Root + 'certificates\authenticode-installer.der', True);
        Require(FileSHA256(Locks[PayloadInstallerDERLock]) = Hashes.Get(IsolatedInstallerDER, ''),
          'Staged installer DER SHA256 mismatch');
      end;
    finally
      Data.Free;
    end;
  except
    ReleasePayload(Locks);
    raise;
  end;
end;

procedure CheckStagedPayload(const Directory: UnicodeString; const ApprovedDigest: string);
var
  Locks: TPayloadLocks;
begin
  LockPayload(Directory, ApprovedDigest, Locks);
  ReleasePayload(Locks);
end;

procedure CheckInstallerWithLocks(const Root: UnicodeString; Installer: THandle;
  const Policy: TTransitionSignerPolicy; const Locks: TPayloadLocks);
begin
  Require(Policy.IsolatedInstaller = (Locks[PayloadInstallerDERLock] <> INVALID_HANDLE_VALUE),
    'Authenticated installer DER does not match the signer policy');
  if Policy.IsolatedInstaller then
    CheckIsolatedInstallerFromHandles(Installer, Locks[PayloadInstallerDERLock], FileSHA256(Locks[1]),
      Policy.InstallerSignerSHA256)
  else
    CheckAuthenticode(IncludeTrailingPathDelimiter(Root) + 'waptagent.exe', Installer, Policy.InstallerSignerSHA256);
end;

procedure CheckStagedInstallerAuthenticode(const Root: UnicodeString; Installer: THandle;
  const Policy: TTransitionSignerPolicy; const ApprovedDigest: string);
var
  Locks: TPayloadLocks;
  Authenticated: TTransitionSignerPolicy;
begin
  if ApprovedDigest = '' then
  begin
    // Legacy fixture prechecks can supply a Windows policy without staging.
    Require(not Policy.IsolatedInstaller, 'Isolated installer requires an approved manifest digest');
    CheckAuthenticode(IncludeTrailingPathDelimiter(Root) + 'waptagent.exe', Installer, Policy.InstallerSignerSHA256);
    Exit;
  end;
  LockPayload(Root, ApprovedDigest, Locks);
  try
    Authenticated := LoadTransitionSignerPolicy(Root);
    Require((Policy.IsolatedInstaller = Authenticated.IsolatedInstaller) and
      (Policy.PinnedEngine = Authenticated.PinnedEngine) and
      (Policy.InstallerSignerSHA256 = Authenticated.InstallerSignerSHA256) and
      (Policy.EngineSignerSHA256 = Authenticated.EngineSignerSHA256),
      'Installer policy differs from authenticated staging');
    CheckInstallerWithLocks(Root, Installer, Authenticated, Locks);
  finally
    ReleasePayload(Locks);
  end;
end;

procedure CheckTransitionEngine(const Path: UnicodeString; Image: THandle;
  const Policy: TTransitionSignerPolicy);
begin
  if Policy.PinnedEngine then
  begin
    try
      CheckPinnedEngine(Image, Policy.EngineSignerSHA256);
    except
      on E: Exception do raise ESecurityPrecheck.Create(UTF8Encode(ExtractFileName(Path)) + ': ' + E.Message);
    end;
  end
  else CheckAuthenticode(Path, Image, Policy.EngineSignerSHA256);
end;

procedure CheckStagedRunningEngine(const Root, ImagePath: UnicodeString; Image: THandle;
  const Policy: TTransitionSignerPolicy; const ApprovedDigest: string);
var
  Locks: TPayloadLocks;
  Authenticated: TTransitionSignerPolicy;
begin
  if not Policy.PinnedEngine then
  begin
    CheckAuthenticode(ImagePath, Image, Policy.EngineSignerSHA256);
    Exit;
  end;
  LockPayload(Root, ApprovedDigest, Locks);
  try
    Authenticated := LoadTransitionSignerPolicy(Root);
    Require(Authenticated.PinnedEngine and (Authenticated.EngineSignerSHA256 = Policy.EngineSignerSHA256),
      'Running engine policy differs from authenticated staging');
    Require(FileSHA256(Image) = FileSHA256(Locks[2]), 'Running engine differs from approved content');
    CheckTransitionEngine(ImagePath, Image, Authenticated);
  finally
    ReleasePayload(Locks);
  end;
end;

procedure LockVerifiedPayload(const Directory: UnicodeString; const ApprovedDigest: string;
  out Locks: TPayloadLocks);
var
  Root: UnicodeString;
  Policy: TTransitionSignerPolicy;
begin
  Root := IncludeTrailingPathDelimiter(Directory);
  CheckStorageTree(Directory);
  LockPayload(Directory, ApprovedDigest, Locks);
  try
    Policy := LoadTransitionSignerPolicy(Root);
    CheckTransitionEngine(Root + 'patchs\wapttransition.exe', Locks[2], Policy);
    CheckInstallerWithLocks(Root, Locks[1], Policy, Locks);
  except
    ReleasePayload(Locks);
    raise;
  end;
end;

procedure ReadInstallerInventoryReference(const Path: UnicodeString; out Version, Reference: string);
const
  ReferenceLength = 47;
var
  Buffer: array of Byte;
  Text: PWideChar;
  Offset: PtrUInt;
  I: DWORD;
  Marker: UnicodeString;
  Handle, Size, ValueSize: DWORD;
  Value: Pointer;
  FixedInfo: PVSFixedFileInfo;
  Language: PWord;
  Query: UnicodeString;
begin
  Handle := 0;
  Size := GetFileVersionInfoSizeW(PWideChar(Path), Handle);
  Require(Size > 0, 'Missing installer PE version resource');
  SetLength(Buffer, Size);
  Require(GetFileVersionInfoW(PWideChar(Path), 0, Size, @Buffer[0]) and
    VerQueryValueW(@Buffer[0], '\', Value, ValueSize) and
    (ValueSize >= SizeOf(TVSFixedFileInfo)), 'Invalid installer PE version resource');
  FixedInfo := PVSFixedFileInfo(Value);
  Require(FixedInfo^.dwSignature = $FEEF04BD, 'Invalid installer PE version signature');
  Version := Format('%d.%d.%d.%d', [HiWord(FixedInfo^.dwFileVersionMS),
    LoWord(FixedInfo^.dwFileVersionMS), HiWord(FixedInfo^.dwFileVersionLS), LoWord(FixedInfo^.dwFileVersionLS)]);
  Require(VerQueryValueW(@Buffer[0], '\VarFileInfo\Translation', Value, ValueSize) and
    (ValueSize >= 2 * SizeOf(Word)), 'Missing installer PE inventory translation');
  Language := PWord(Value);
  Query := UnicodeString(Format('\StringFileInfo\%.4x%.4x\OriginalFilename', [Language[0], Language[1]]));
  Require(VerQueryValueW(@Buffer[0], PWideChar(Query), Value, ValueSize) and
    (Value <> nil) and (ValueSize > ReferenceLength), 'Missing installer PE inventory reference');
  Require(PtrUInt(Value) >= PtrUInt(@Buffer[0]), 'Invalid installer PE inventory reference bounds');
  Offset := PtrUInt(Value) - PtrUInt(@Buffer[0]);
  Require((Offset <= Size) and (ValueSize <= (Size - Offset) div SizeOf(WideChar)),
    'Invalid installer PE inventory reference bounds');
  Text := PWideChar(Value);
  Require(Text[ValueSize - 1] = #0, 'Unterminated installer PE inventory reference');
  for I := ReferenceLength to ValueSize - 2 do
    Require(Text[I] = ' ', 'Invalid installer PE inventory reference padding');
  SetString(Marker, Text, ReferenceLength);
  Reference := UTF8Encode(Marker);
end;

procedure CheckInventoryCoverage(const Body: RawByteString);
const
  ExpectedDynamic: array[0..6] of string = (
    'ApplyTransitionConfig: write wapt_server, repo_url and verify_cert in {param:TRANSITION_INI}',
    'Inno transition trust: install {app}\padit-transition-https.cabundle',
    'Inno transition trust: install {param:TRANSITION_PACKAGES_DIR}\padit-transition-packages.pem',
    'Inno uninstall: resolve uninstall executable and data file under {app} and WAPT_is1 registry metadata',
    'Inno ChangesEnvironment: environment-change notification',
    'Classic only: import public Authenticode root and stop WAPT processes',
    'Transition: require silent, no-close, no-restart and SCM stopped');
var
  Parsed: TJSONData;
  Inventory, Effect: TJSONObject;
  Effects, Dynamic: TJSONArray;
  Section, Mode: string;
  I: Integer;
  HasFiles, HasDirectories, HasCleanup: Boolean;
begin
  Parsed := GetJSON(Body, True);
  try
    Require(Parsed is TJSONObject, 'Invalid agent inventory object');
    Inventory := TJSONObject(Parsed);
    Require((Inventory.Count = 3) and (Inventory.Find('schema_version', jtNumber) <> nil) and
      (Inventory.Find('schema_version').AsJSON = '3') and
      (Inventory.Find('effects', jtArray) <> nil) and (Inventory.Find('dynamic', jtArray) <> nil),
      'Unsupported agent inventory coverage schema');
    Effects := Inventory.Arrays['effects'];
    Dynamic := Inventory.Arrays['dynamic'];
    Require((Effects.Count > 0) and (Dynamic.Count = Length(ExpectedDynamic)),
      'Incomplete agent inventory coverage');
    for I := Low(ExpectedDynamic) to High(ExpectedDynamic) do
      Require((Dynamic.Items[I].JSONType = jtString) and (Dynamic.Strings[I] = ExpectedDynamic[I]),
        'Unknown or incomplete dynamic agent inventory coverage');
    HasFiles := False;
    HasDirectories := False;
    HasCleanup := False;
    for I := 0 to Effects.Count - 1 do
    begin
      Require(Effects.Items[I] is TJSONObject, 'Invalid agent inventory entry');
      Effect := Effects.Objects[I];
      Section := Effect.Get('section', '');
      Mode := Effect.Get('mode', '');
      if Section = 'files' then
      begin
        Require((Mode = 'classic') or
          (((Mode = 'both') or (Mode = 'transition')) and
           (Effect.Find('files', jtArray) <> nil) and (Effect.Find('directories', jtArray) <> nil) and
           (Effect.Find('absent', jtBoolean) <> nil) and
           (Effect.Find('sha256', jtArray) <> nil) and
           (Effect.Arrays['sha256'].Count = Effect.Arrays['files'].Count)), 'Incomplete file inventory coverage');
        if Mode <> 'classic' then
        begin
          Require(Effect.Booleans['absent'] =
            ((Effect.Arrays['files'].Count = 0) and (Effect.Arrays['directories'].Count = 0)),
            'Inconsistent absent inventory source');
          if Effect.Arrays['files'].Count > 0 then HasFiles := True;
        end;
      end
      else if (Section = 'dirs') or (Section = 'installdelete') then
      begin
        Require(((Mode = 'classic') or (Mode = 'both')) and
          (Effect.Get('destination', '') <> ''), 'Incomplete directory or deletion coverage');
        if Mode = 'both' then
          if Section = 'dirs' then HasDirectories := True else HasCleanup := True;
      end
      else
        Require((((Section = 'ini') or (Section = 'registry') or (Section = 'run') or
          (Section = 'icons')) and (Mode = 'classic')) or
          ((Section = 'uninstallrun') and (Mode = 'uninstall')), 'Unknown agent inventory effect');
    end;
    Require(HasFiles and HasDirectories and HasCleanup, 'Incomplete agent inventory coverage');
  finally
    Parsed.Free;
  end;
end;

function RequireApprovedAgentInventory(const Directory: UnicodeString; const ApprovedDigest: string): RawByteString;
const
  EndEnvelope = ',"schema_version":1}';
var
  Locks: TPayloadLocks;
  Stream: THandleStream;
  Data: TJSONObject;
  Raw, Prefix, Body, BinaryDigest: RawByteString;
  Digest, AgentHash, Version, Reference, Expected: string;
  I: Integer;
begin
  LockVerifiedPayload(Directory, ApprovedDigest, Locks);
  try
    Require(Locks[PayloadInventoryLock] <> INVALID_HANDLE_VALUE, 'An authenticated agent inventory is required');
    ReadInstallerInventoryReference(IncludeTrailingPathDelimiter(Directory) + 'waptagent.exe', Version, Reference);
    AgentHash := FileSHA256(Locks[1]);
    Data := Manifest(Directory);
    try
      Require((Data.Get('agent_version', '') = Version) and
        (Data.Get('agent_sha256', '') = AgentHash), 'Agent inventory installer does not match the approved manifest');
    finally
      Data.Free;
    end;
    Stream := THandleStream.Create(Locks[PayloadInventoryLock]);
    try
      Require((Stream.Size > 0) and (Stream.Size <= 4 * 1024 * 1024), 'Invalid agent inventory size');
      Stream.Position := 0;
      SetLength(Raw, Stream.Size);
      Stream.ReadBuffer(Raw[1], Length(Raw));
    finally
      Stream.Free;
    end;
    Prefix := '{"agent_sha256":"' + AgentHash + '","agent_version":"' + Version + '","inventory":';
    Require((Copy(Raw, 1, Length(Prefix)) = Prefix) and
      (Copy(Raw, Length(Raw) - Length(EndEnvelope) + 1, Length(EndEnvelope)) = EndEnvelope),
      'Agent inventory envelope does not match the signed installer');
    Body := Copy(Raw, Length(Prefix) + 1, Length(Raw) - Length(Prefix) - Length(EndEnvelope));
    Digest := BytesSHA256(Body);
    SetLength(BinaryDigest, 32);
    for I := 1 to 32 do BinaryDigest[I] := AnsiChar(StrToInt('$' + Copy(Digest, 2 * I - 1, 2)));
    Expected := EncodeStringBase64(BinaryDigest);
    Expected := StringReplace(StringReplace(Expected, '+', '-', [rfReplaceAll]), '/', '_', [rfReplaceAll]);
    Require(Reference = 'PI1-' + Copy(Expected, 1, 43), 'Agent inventory differs from the signed PE reference');
    CheckInventoryCoverage(Body);
    Result := Body;
  finally
    ReleasePayload(Locks);
  end;
end;

procedure StagePayload(const SourceDir, Destination: UnicodeString; const ManifestDigest: string);
var
  Src, Dst, Name: UnicodeString;
  Data, Hashes: TJSONObject;

  procedure CopyVerified(const Relative: UnicodeString; const Digest: string; MaxBytes: Int64);
  var
    Source, Target: THandle;
    Input, Output: THandleStream;
    LocalName: UnicodeString;
    Info: TByHandleFileInformation;
  begin
    LocalName := UTF8Decode(StringReplace(UTF8Encode(Relative), '/', '\', [rfReplaceAll]));
    Source := FileHandle(Src + LocalName, False);
    try
      Require(GetFileInformationByHandle(Source, Info) and (Info.nNumberOfLinks = 1) and
        ((Info.dwFileAttributes and (FILE_ATTRIBUTE_DIRECTORY or FILE_ATTRIBUTE_REPARSE_POINT)) = 0),
        'Unsafe source component handle');
      Input := THandleStream.Create(Source);
      try
        Require((Input.Size > 0) and (Input.Size <= MaxBytes), 'Invalid transition component size');
        Require(FileSHA256(Source) = Digest, 'Approved source component SHA256 differs');
        Input.Position := 0;
        Target := OpenStorageFile(Dst + LocalName, GENERIC_READ or GENERIC_WRITE, 0, CREATE_NEW);
        Require(Target <> INVALID_HANDLE_VALUE, 'Cannot create protected transition component');
        try
          Output := THandleStream.Create(Target);
          try
            Output.CopyFrom(Input, 0);
            Require(FlushFileBuffers(Target) and (FileSHA256(Target) = Digest),
              'Cannot verify copied transition component');
          finally
            Output.Free;
          end;
        finally
          CloseHandle(Target);
        end;
      finally
        Input.Free;
      end;
    finally
      CloseHandle(Source);
    end;
  end;

begin
  Src := IncludeTrailingPathDelimiter(SourceDir);
  Dst := IncludeTrailingPathDelimiter(Destination);
  Require(not DirectoryExists(Destination), 'Transition staging already exists');
  SecureDirectory(Destination);
  SecureDirectory(Dst + 'patchs');
  SecureDirectory(Dst + 'certificates');
  CopyVerified('transition.json', ManifestDigest, 65536);
  Data := Manifest(Dst);
  try
    Hashes := ComponentHashes(Data);
    for Name in Components do
      if (Name <> 'setup.py') or (Hashes.Find('setup.py') <> nil) then
        CopyVerified(Name, Hashes.Get(UTF8Encode(Name), ''), Int64(2)*1024*1024*1024);
    if Hashes.Find(IsolatedInstallerDER) <> nil then
      CopyVerified(IsolatedInstallerDER, Hashes.Get(IsolatedInstallerDER, ''), 65536);
    if Hashes.Find('agent-inventory.json') <> nil then
      CopyVerified('agent-inventory.json', Hashes.Get('agent-inventory.json', ''), 4*1024*1024);
  finally
    Data.Free;
  end;
end;

function ProducerImage(Process: THandle; Flags: DWORD; Path: PWideChar; var Size: DWORD): BOOL; stdcall;
  external 'kernel32.dll' name 'QueryFullProcessImageNameW';

function OpenProducer(PID: DWORD; Created: QWord; const ImagePath: UnicodeString; AllowExited: Boolean): THandle;
var
  Image: UnicodeString;
  Size: DWORD;
  CreatedTime, ExitTime, KernelTime, UserTime: TFileTime;
begin
  Result := OpenProcess(SYNCHRONIZE or QueryLimited, False, PID);
  if (Result = 0) and AllowExited and (GetLastError = ERROR_INVALID_PARAMETER) then Exit;
  Require(Result <> 0, 'Cannot open historical producer');
  try
    Require(GetProcessTimes(Result, CreatedTime, ExitTime, KernelTime, UserTime),
      'Cannot read historical producer creation time');
    if Created <> ((QWord(CreatedTime.dwHighDateTime) shl 32) or CreatedTime.dwLowDateTime) then
    begin
      Require(AllowExited, 'Historical producer identity does not match');
      CloseHandle(Result);
      Exit(0);
    end;
    SetLength(Image, 32768);
    Size := Length(Image);
    Require(ProducerImage(Result, 0, PWideChar(Image), Size), 'Cannot identify historical producer image');
    SetLength(Image, Size);
    Require(UnicodeSameText(Image, ImagePath), 'Historical producer image does not match');
  except
    CloseHandle(Result);
    raise;
  end;
end;

procedure WaitForProducer(Producer: THandle; Timeout: DWORD);
begin
  Require((Timeout > 0) and (Timeout <> INFINITE), 'Historical producer wait must be bounded');
  case WaitForSingleObject(Producer, Timeout) of
    WAIT_OBJECT_0: Exit;
    WAIT_TIMEOUT: raise EHandoff.Create('Historical producer is still active at deadline');
    else raise EHandoff.Create('Cannot determine historical producer completion');
  end;
end;

end.
