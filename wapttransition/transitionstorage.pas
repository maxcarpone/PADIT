unit transitionstorage;

{$mode objfpc}{$H+}

interface

uses SysUtils, Windows;

const
  FILE_FLAG_OPEN_REPARSE_POINT = $00200000;

type
  TDirectoryPins = array of THandle;
  ETransitionNTFS = class(Exception);

function GetVolumePathNameW(Path, Volume: PWideChar; Size: DWORD): BOOL;
  stdcall; external 'kernel32.dll' name 'GetVolumePathNameW';

function SecureTransitionRoot(const OverrideRoot: UnicodeString;
  var Pins: TDirectoryPins): UnicodeString;
function SecurityDescriptor(IsDirectory: Boolean): PSECURITY_DESCRIPTOR;
procedure SecureDirectory(const Path: UnicodeString; RequireNew: Boolean = False; Boundary: Boolean = False);
procedure RejectNTFS(const Path: UnicodeString; const Operation, Reason: string);
procedure RaiseNTFSError(const Path: UnicodeString; const Operation: string);
function NTFSHandlePath(Handle: THandle): UnicodeString;
procedure CheckStorageFile(const Path: UnicodeString);
procedure CheckLocalPath(const Path: UnicodeString);
procedure CheckStorageTree(const Path: UnicodeString; Boundary: Boolean = False);
function OpenStorageFile(const Path: UnicodeString; Access, ShareMode,
  Disposition: DWORD): THandle;
function DirectoryHasEntries(const Path: UnicodeString): Boolean;
{$IFDEF PADIT_PARENT_ACL_FIXTURE}
procedure VerifyParentDescriptor(Descriptor: PSECURITY_DESCRIPTOR; const Path: UnicodeString;
  HasChildren: Boolean);
{$ENDIF}

implementation

uses WinDirs;

const
  ReadControl = $00020000;
  InheritOnly = $08;
  GenericExecute = $20000000;
  PrivateForbiddenRights = GENERIC_ALL or GENERIC_READ or GENERIC_WRITE or DWORD($000D0000) or
    FILE_READ_DATA or FILE_READ_EA or FILE_WRITE_DATA or FILE_APPEND_DATA or
    FILE_WRITE_EA or FILE_WRITE_ATTRIBUTES or FILE_DELETE_CHILD;

function SddlToDescriptor(Text: PWideChar; Revision: DWORD;
  out Descriptor: PSECURITY_DESCRIPTOR; Size: PDWORD): BOOL; stdcall;
  external 'advapi32.dll' name 'ConvertStringSecurityDescriptorToSecurityDescriptorW';

procedure RejectNTFS(const Path: UnicodeString; const Operation, Reason: string);
var
  EncodedPath: RawByteString;
begin
  // The CLI and transition.log carry UTF-8 bytes. Avoid Format's conversion
  // of a Unicode path to the process ANSI code page.
  EncodedPath := UTF8Encode(Path);
  SetCodePage(EncodedPath, DefaultSystemCodePage, False);
  raise ETransitionNTFS.Create('NTFS ' + Operation + ' "' + EncodedPath + '": ' + Reason);
end;

procedure RaiseNTFSError(const Path: UnicodeString; const Operation: string);
var
  Code: DWORD;
begin
  Code := GetLastError;
  RejectNTFS(Path, Operation, Format('Win32 %d (%s)', [Code, UTF8Encode(UnicodeString(SysErrorMessage(Code)))]));
end;

function LocalAttributes(const Path: UnicodeString): DWORD;
var
  Code: DWORD;
begin
  Result := GetFileAttributesW(PWideChar(Path));
  if Result = INVALID_FILE_ATTRIBUTES then
  begin
    Code := GetLastError;
    if Code <> ERROR_FILE_NOT_FOUND then RaiseNTFSError(Path, 'read attributes');
  end
  else if (Result and FILE_ATTRIBUTE_REPARSE_POINT) <> 0 then
    RejectNTFS(Path, 'read attributes', 'reparse point');
end;

procedure CheckLocalPath(const Path: UnicodeString);
var
  Current: UnicodeString;
  Attributes: DWORD;
begin
  Current := ExcludeTrailingPathDelimiter(Path);
  if (Length(Current) < 2) or (Current[2] <> ':') then
    RejectNTFS(Path, 'check local path', 'a local Windows drive path is required');
  while Length(Current) > 2 do
  begin
    Attributes := LocalAttributes(Current);
    if Attributes = INVALID_FILE_ATTRIBUTES then
      RejectNTFS(Current, 'check local path', 'required object is missing');
    Current := ExcludeTrailingPathDelimiter(ExtractFileDir(Current));
  end;
end;

function SecurityDescriptor(IsDirectory: Boolean): PSECURITY_DESCRIPTOR;
var
  Sddl, Inheritance: UnicodeString;
begin
  Inheritance := '';
  if IsDirectory then
    Inheritance := 'OICI';
  Sddl := 'O:BAG:BAD:P(A;' + Inheritance + ';FA;;;SY)(A;' +
    Inheritance + ';FA;;;BA)';
  if not SddlToDescriptor(PWideChar(Sddl), 1, Result, nil) then
    RaiseLastOSError;
end;

function SidToText(Sid: PSID; out Text: PWideChar): BOOL;
  stdcall; external 'advapi32.dll' name 'ConvertSidToStringSidW';

function SidText(Sid: PSID): string;
var
  Text: PWideChar;
begin
  Result := '<missing SID>';
  if (Sid = nil) or not SidToText(Sid, Text) then Exit;
  try
    Result := UTF8Encode(UnicodeString(Text));
  finally
    LocalFree(HLOCAL(Text));
  end;
end;

function TrustedSid(const Sid: string; WindowsAncestor: Boolean): Boolean;
begin
  Result := (Sid = 'S-1-5-18') or (Sid = 'S-1-5-32-544') or
    (WindowsAncestor and (Sid = 'S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464'));
end;

procedure VerifyDacl(Descriptor: PSECURITY_DESCRIPTOR; const Path: UnicodeString;
  Forbidden: DWORD; WindowsAncestor, Boundary, IsDirectory: Boolean);
var
  Owner: PSID;
  Acl: PACL;
  Present, Defaulted: BOOL;
  Index, Revision, Granted: DWORD;
  Control: SECURITY_DESCRIPTOR_CONTROL;
  Entry: Pointer;
  Ace: PACCESS_ALLOWED_ACE;
  Sid: string;
begin
  if not GetSecurityDescriptorOwner(Descriptor, Owner, @Defaulted) or
     not GetSecurityDescriptorDacl(Descriptor, @Present, Acl, @Defaulted) or
     not GetSecurityDescriptorControl(Descriptor, @Control, @Revision) then
    RaiseNTFSError(Path, 'decode security descriptor');
  Sid := SidText(Owner);
  if not TrustedSid(Sid, WindowsAncestor) then RejectNTFS(Path, 'check owner', 'untrusted owner ' + Sid);
  if not Present or (Acl = nil) then RejectNTFS(Path, 'check DACL', 'missing or NULL DACL');
  if Boundary and ((Control and $1000) = 0) then
    RejectNTFS(Path, 'check DACL inheritance', 'private boundary inherits from its parent');
  for Index := 1 to Acl^.AceCount do
  begin
    if not GetAce(Acl, Index - 1, Entry) then RaiseNTFSError(Path, 'read DACL entry');
    Ace := PACCESS_ALLOWED_ACE(Entry);
    if ((Ace^.Header.AceFlags and InheritOnly) <> 0) and
       (WindowsAncestor or not IsDirectory or ((Ace^.Header.AceFlags and $03) = 0)) then Continue;
    case Ace^.Header.AceType of
      ACCESS_DENIED_ACE_TYPE: Continue;
      ACCESS_ALLOWED_ACE_TYPE:
        begin
          Granted := Ace^.Mask and Forbidden;
          if not WindowsAncestor and
             (not IsDirectory or ((Ace^.Header.AceFlags and OBJECT_INHERIT_ACE) <> 0)) then
            Granted := Granted or (Ace^.Mask and (GenericExecute or FILE_EXECUTE));
          if Granted = 0 then Continue;
          Sid := SidText(@Ace^.SidStart);
          if not TrustedSid(Sid, WindowsAncestor) then
            RejectNTFS(Path, 'check DACL', Format('ACE #%d, SID %s, forbidden rights 0x%s (mask 0x%s)',
              [Index - 1, Sid, IntToHex(Granted, 8), IntToHex(Ace^.Mask, 8)]));
        end;
      else RejectNTFS(Path, 'check DACL', Format('unsupported ACE #%d (type %d)', [Index - 1, Ace^.Header.AceType]));
    end;
  end;
end;

procedure ReadObjectDacl(Handle: THandle; const Path: UnicodeString; Forbidden: DWORD;
  WindowsAncestor, Boundary, IsDirectory: Boolean);
var
  Buffer: array of Byte;
  Needed: DWORD;
begin
  Needed := 0;
  GetKernelObjectSecurity(Handle, OWNER_SECURITY_INFORMATION or DACL_SECURITY_INFORMATION, nil, 0, @Needed);
  if Needed = 0 then RaiseNTFSError(Path, 'size security descriptor');
  SetLength(Buffer, Needed);
  if not GetKernelObjectSecurity(Handle, OWNER_SECURITY_INFORMATION or DACL_SECURITY_INFORMATION,
     @Buffer[0], Length(Buffer), @Needed) then RaiseNTFSError(Path, 'read security descriptor');
  VerifyDacl(@Buffer[0], Path, Forbidden, WindowsAncestor, Boundary, IsDirectory);
end;

procedure VerifySecurity(const Path: UnicodeString; IsDirectory, Boundary: Boolean);
var
  Handle: THandle;
  Info: TByHandleFileInformation;
begin
  Handle := CreateFileW(PWideChar(Path), ReadControl or FILE_READ_ATTRIBUTES,
    FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil, OPEN_EXISTING,
    FILE_FLAG_OPEN_REPARSE_POINT or FILE_FLAG_BACKUP_SEMANTICS, 0);
  if Handle = INVALID_HANDLE_VALUE then RaiseNTFSError(Path, 'open for security check');
  try
    if not GetFileInformationByHandle(Handle, Info) then RaiseNTFSError(Path, 'read object identity');
    if (Info.dwFileAttributes and FILE_ATTRIBUTE_REPARSE_POINT) <> 0 then
      RejectNTFS(Path, 'check object identity', 'reparse point');
    if (((Info.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY) <> 0) <> IsDirectory) then
      RejectNTFS(Path, 'check object identity', 'unexpected file or directory type');
    if not IsDirectory and (Info.nNumberOfLinks <> 1) then
      RejectNTFS(Path, 'check object identity', 'file has multiple hard links');
    ReadObjectDacl(Handle, Path, PrivateForbiddenRights, False, Boundary, IsDirectory);
  finally
    CloseHandle(Handle);
  end;
end;

procedure SecureDirectory(const Path: UnicodeString; RequireNew, Boundary: Boolean);
var
  Security: TSecurityAttributes;
  Descriptor: PSECURITY_DESCRIPTOR;
  Code: DWORD;
begin
  if RequireNew or (LocalAttributes(Path) = INVALID_FILE_ATTRIBUTES) then
  begin
    Descriptor := SecurityDescriptor(True);
    try
      Security.nLength := SizeOf(Security);
      Security.lpSecurityDescriptor := Descriptor;
      Security.bInheritHandle := False;
      if not CreateDirectoryW(PWideChar(Path), @Security) then
      begin
        Code := GetLastError;
        if RequireNew or (Code <> ERROR_ALREADY_EXISTS) then RaiseNTFSError(Path, 'create private directory');
      end;
    finally
      LocalFree(HLOCAL(Descriptor));
    end;
  end;
  VerifySecurity(Path, True, Boundary);
end;

procedure CheckStorageFile(const Path: UnicodeString);
begin
  if LocalAttributes(Path) <> INVALID_FILE_ATTRIBUTES then
    VerifySecurity(Path, False, False);
end;

function OpenStorageFile(const Path: UnicodeString; Access, ShareMode,
  Disposition: DWORD): THandle;
var
  Security: TSecurityAttributes;
  Descriptor: PSECURITY_DESCRIPTOR;
  Code: DWORD;
begin
  CheckStorageFile(Path);
  Descriptor := SecurityDescriptor(False);
  try
    Security.nLength := SizeOf(Security);
    Security.lpSecurityDescriptor := Descriptor;
    Security.bInheritHandle := False;
    Result := CreateFileW(PWideChar(Path), Access, ShareMode, @Security,
      Disposition, FILE_FLAG_OPEN_REPARSE_POINT or FILE_ATTRIBUTE_NORMAL, 0);
    Code := GetLastError;
  finally
    LocalFree(HLOCAL(Descriptor));
  end;
  SetLastError(Code);
end;

function AncestorForbiddenRights(HasChildren: Boolean): DWORD;
begin
  Result := GENERIC_ALL or DWORD($000D0000) or FILE_DELETE_CHILD;
  // NTFS prevents setting a reparse point on a nonempty directory.
  if not HasChildren then Result := Result or GENERIC_WRITE or FILE_WRITE_ATTRIBUTES;
end;

{$IFDEF PADIT_PARENT_ACL_FIXTURE}
procedure VerifyParentDescriptor(Descriptor: PSECURITY_DESCRIPTOR; const Path: UnicodeString;
  HasChildren: Boolean);
begin
  VerifyDacl(Descriptor, Path, AncestorForbiddenRights(HasChildren), True, False, True);
end;
{$ENDIF}

procedure PinDirectory(const Path: UnicodeString; var Pins: TDirectoryPins;
  ValidateParent: Boolean = False);
var
  Directory: THandle;
  Info: TByHandleFileInformation;
begin
  // Keep each ancestor open without share-delete until the lock is released.
  Directory := CreateFileW(PWideChar(Path), FILE_LIST_DIRECTORY or ReadControl,
    FILE_SHARE_READ or FILE_SHARE_WRITE,
    nil, OPEN_EXISTING, FILE_FLAG_OPEN_REPARSE_POINT or FILE_FLAG_BACKUP_SEMANTICS, 0);
  if Directory = INVALID_HANDLE_VALUE then RaiseNTFSError(Path, 'pin ancestor');
  try
    if not GetFileInformationByHandle(Directory, Info) then RaiseNTFSError(Path, 'read ancestor identity');
    if (Info.dwFileAttributes and (FILE_ATTRIBUTE_DIRECTORY or FILE_ATTRIBUTE_REPARSE_POINT)) <>
       FILE_ATTRIBUTE_DIRECTORY then
      RejectNTFS(Path, 'pin ancestor', 'not an ordinary directory');
    if ValidateParent then
      ReadObjectDacl(Directory, Path, AncestorForbiddenRights(DirectoryHasEntries(Path)), True, False, True);
    SetLength(Pins, Length(Pins) + 1);
    Pins[High(Pins)] := Directory;
  except
    CloseHandle(Directory);
    raise;
  end;
end;

procedure PinAncestors(const Path: UnicodeString; var Pins: TDirectoryPins;
  ValidateParents: Boolean);
var
  Parent, Current: UnicodeString;
begin
  Current := ExcludeTrailingPathDelimiter(Path);
  if (Length(Current) < 2) or (Current[2] <> ':') then
    RejectNTFS(Path, 'check local path', 'a local Windows drive path is required');
  if Length(Current) = 2 then
    Current := IncludeTrailingPathDelimiter(Current)
  else
  begin
    Parent := ExtractFileDir(Current);
    PinAncestors(Parent, Pins, ValidateParents);
  end;
  PinDirectory(Current, Pins, ValidateParents);
end;

function GetFinalTransitionPath(Handle: THandle; Path: PWideChar; Size, Flags: DWORD): DWORD; stdcall;
  external 'kernel32.dll' name 'GetFinalPathNameByHandleW';

function NTFSHandlePath(Handle: THandle): UnicodeString;
var
  Size, Code: DWORD;
begin
  Code := GetLastError;
  SetLength(Result, 32768);
  Size := GetFinalTransitionPath(Handle, PWideChar(Result), Length(Result), 8); // opened DOS path
  SetLastError(Code);
  if (Size = 0) or (Size >= DWORD(Length(Result))) then Exit('<unresolved open file>');
  SetLength(Result, Size);
end;

function FinalDirectoryName(const Path: UnicodeString): UnicodeString;
var
  Handle: THandle;
  Size: DWORD;
begin
  CheckLocalPath(Path);
  Handle := CreateFileW(PWideChar(Path), FILE_READ_ATTRIBUTES,
    FILE_SHARE_READ or FILE_SHARE_WRITE, nil, OPEN_EXISTING,
    FILE_FLAG_BACKUP_SEMANTICS or FILE_FLAG_OPEN_REPARSE_POINT, 0);
  if Handle = INVALID_HANDLE_VALUE then RaiseNTFSError(Path, 'open directory to resolve identity');
  try
    SetLength(Result, 32768);
    Size := GetFinalTransitionPath(Handle, PWideChar(Result), Length(Result), 1); // volume GUID
    if (Size = 0) or (Size >= DWORD(Length(Result))) then
      RaiseNTFSError(Path, 'resolve isolated storage identity');
    SetLength(Result, Size);
  finally
    CloseHandle(Handle);
  end;
end;

procedure RequireSeparateFixtureRoot(const Root, Parent, ProgramData: UnicodeString);
var
  FixtureName, RealName, Leaf: UnicodeString;
begin
  Leaf := ExtractFileName(Root);
  if (Leaf = '') or (Leaf[Length(Leaf)] in ['.', ' ']) or (Pos(':', Leaf) <> 0) then
    raise Exception.Create('Invalid isolated transition directory name');
  if LocalAttributes(Root) = INVALID_FILE_ATTRIBUTES then
    FixtureName := IncludeTrailingPathDelimiter(FinalDirectoryName(Parent)) + Leaf
  else FixtureName := FinalDirectoryName(Root);
  FixtureName := IncludeTrailingPathDelimiter(FixtureName);
  RealName := IncludeTrailingPathDelimiter(FinalDirectoryName(ProgramData)) + 'PADIT\Transition\';
  if UnicodeSameText(Copy(FixtureName, 1, Length(RealName)), RealName) or
     UnicodeSameText(Copy(RealName, 1, Length(FixtureName)), FixtureName) then
    raise Exception.Create('Isolated storage overlaps the production transition directory');
end;

function SecurePaditRoot(const OverrideRoot, Leaf: UnicodeString;
  var Pins: TDirectoryPins): UnicodeString;
var
  Parent, ProgramData: UnicodeString;
  Directory: THandle;
  Info: TByHandleFileInformation;
  Volume, FileSystem: array[0..MAX_PATH] of WideChar;
begin
  ProgramData := GetWindowsSpecialDirUnicode(FOLDERID_ProgramData, False);
  if ProgramData = '' then raise Exception.Create('Could not resolve ProgramData');
  if OverrideRoot = '' then
  begin
    Parent := ProgramData;
    Result := IncludeTrailingPathDelimiter(Parent) + 'PADIT\' + Leaf;
  end
  else
  begin
    Result := ExcludeTrailingPathDelimiter(ExpandFileName(OverrideRoot));
    Parent := ExtractFileDir(Result);
  end;
  PinAncestors(Parent, Pins, OverrideRoot = '');
  if OverrideRoot <> '' then RequireSeparateFixtureRoot(Result, Parent, ProgramData);
  if not GetVolumePathNameW(PWideChar(Parent), @Volume[0], Length(Volume)) or
     not GetVolumeInformationW(@Volume[0], nil, 0, nil, nil, nil,
       @FileSystem[0], Length(FileSystem)) then RaiseNTFSError(Parent, 'query local volume');
  if (GetDriveTypeW(@Volume[0]) <> DRIVE_FIXED) or
     (UnicodeString(PWideChar(@FileSystem[0])) <> 'NTFS') then
    RejectNTFS(Parent, 'check volume', 'a fixed NTFS volume is required');
  if OverrideRoot = '' then
  begin
    SecureDirectory(ExtractFileDir(Result), False, True);
    PinDirectory(ExtractFileDir(Result), Pins);
    VerifySecurity(ExtractFileDir(Result), True, True);
  end;
  SecureDirectory(Result);
  PinDirectory(Result, Pins);
  VerifySecurity(Result, True, OverrideRoot <> '');
  for Directory in Pins do
  begin
    if not GetFileInformationByHandle(Directory, Info) then
      RaiseNTFSError(NTFSHandlePath(Directory), 'recheck ancestor identity');
    if (Info.dwFileAttributes and FILE_ATTRIBUTE_REPARSE_POINT) <> 0 then
      RejectNTFS(NTFSHandlePath(Directory), 'recheck ancestor identity', 'became a reparse point');
  end;
  Result := IncludeTrailingPathDelimiter(Result);
end;

function SecureTransitionRoot(const OverrideRoot: UnicodeString;
  var Pins: TDirectoryPins): UnicodeString;
begin
  Result := SecurePaditRoot(OverrideRoot, 'Transition', Pins);
end;

function ScanDirectory(const Path: UnicodeString; Verify: Boolean): Boolean;
var
  Info: TWin32FindDataW;
  Search: THandle;
  Child, Name: UnicodeString;
  Code: DWORD;
begin
  Result := False;
  Search := FindFirstFileW(PWideChar(IncludeTrailingPathDelimiter(Path) + '*'), Info);
  if Search = INVALID_HANDLE_VALUE then
  begin
    Code := GetLastError;
    if Code = ERROR_FILE_NOT_FOUND then Exit;
    RaiseNTFSError(Path, 'enumerate directory');
  end;
  try
    repeat
      Name := PWideChar(@Info.cFileName[0]);
      if (Name = '.') or (Name = '..') then Continue;
      Result := True;
      if not Verify then Exit;
      Child := IncludeTrailingPathDelimiter(Path) + Name;
      if (Info.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY) <> 0 then
      begin
        VerifySecurity(Child, True, False);
        ScanDirectory(Child, True);
      end
      else
        VerifySecurity(Child, False, False);
    until not FindNextFileW(Search, Info);
    if GetLastError <> ERROR_NO_MORE_FILES then RaiseNTFSError(Path, 'enumerate directory');
  finally
    Windows.FindClose(Search);
  end;
end;

procedure CheckStorageTree(const Path: UnicodeString; Boundary: Boolean);
begin
  VerifySecurity(Path, True, Boundary);
  ScanDirectory(Path, True);
end;

function DirectoryHasEntries(const Path: UnicodeString): Boolean;
begin
  Result := ScanDirectory(Path, False);
end;

end.
