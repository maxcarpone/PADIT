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
procedure LockVerifiedPayload(const Directory: UnicodeString; const ApprovedDigest: string;
  out Locks: TPayloadLocks);
procedure CheckStagedPayload(const Directory: UnicodeString; const ApprovedDigest: string);
function RequireUpgradeInstallerContract(const Directory: UnicodeString; const Locks: TPayloadLocks): RawByteString;
implementation

uses Classes, base64, fpjson, jsonparser, jsonscanner, transitionstorage, transitionauthenticode;

const
  Components: array[0..6] of UnicodeString = ('waptagent.exe', 'patchs/wapttransition.exe',
    'certificates/https.pem', 'certificates/packages.pem',
    'waptagent.sha256', 'signer-policy.json', 'setup.py');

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

function RequireUpgradeInstallerContract(const Directory: UnicodeString; const Locks: TPayloadLocks): RawByteString;
const
  EndEnvelope = ',"schema_version":1}';
var
  Stream: THandleStream;
  Data: TJSONObject;
  Raw, Prefix, Body, BinaryDigest: RawByteString;
  Digest, AgentHash, Version, Reference, Expected: string;
  I: Integer;
  Parsed: TJSONData;
  Effects: TJSONArray;
  Found: Boolean;
begin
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
  Parsed := GetJSON(Body, True);
  try
    Require(Parsed is TJSONObject, 'Invalid upgrade inventory');
    Effects := TJSONArray(TJSONObject(Parsed).Find('dynamic', jtArray));
    Require(Effects <> nil, 'Upgrade inventory is missing its installer contract');
    Found := False;
    for I := 0 to Effects.Count - 1 do
      if Effects.Strings[I] = 'PADIT upgrade retains the historical service and configuration' then Found := True;
    Require(Found, 'The installer does not support the simplified PADIT upgrade');
    Result := Body;
  finally
    Parsed.Free;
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

end.
