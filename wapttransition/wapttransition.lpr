program wapttransition;

{$mode objfpc}{$H+}
{$apptype console}

uses
  JwaWinBase, JwaWinNT, SysUtils, Windows, ActiveX, ComObj, transitionstate,
  transitionauthenticode;

{$R *.res}

const
  ExitUsage = 2;
  MaxExecutablePath = 32768;

function FindDllBinding(Flags: DWORD; Extension: Pointer; Section: ULONG;
  Name: PWideChar; Data: PActCtxSectionKeyedData): BOOL; stdcall;
  external 'kernel32.dll' name 'FindActCtxSectionStringW';

procedure CheckVc9(const Manifest: UnicodeString);
const
  AssemblyDetail = 3;
var
  Context: ACTCTXW;
  Binding: TActCtxSectionKeyedData;
  Details: PActivationContextAssemblyDetailedInformation;
  Buffer: array of Byte;
  Size: SIZE_T;
  Handle, LibraryHandle: THandle;
  Cookie: ULONG_PTR;
  WindowsPath: array[0..MAX_PATH] of WideChar;
  LoadedPath: array[0..MaxExecutablePath - 1] of WideChar;
  WinSxS, Directory, Runtime: UnicodeString;
  PathLength: UINT;
begin
  PathLength := GetWindowsDirectoryW(@WindowsPath[0], Length(WindowsPath));
  if (PathLength = 0) or (PathLength >= Length(WindowsPath)) then RaiseLastOSError;
  WinSxS := UnicodeString(PWideChar(@WindowsPath[0])) + '\WinSxS\';
  FillChar(Context, SizeOf(Context), 0);
  Context.cbSize := SizeOf(Context);
  Context.lpSource := PWideChar(Manifest);
  Handle := CreateActCtxW(Context);
  if Handle = INVALID_HANDLE_VALUE then RaiseLastOSError;
  try
    if not ActivateActCtx(Handle, Cookie) then RaiseLastOSError;
    try
      FillChar(Binding, SizeOf(Binding), 0);
      Binding.cbSize := SizeOf(Binding);
      if not FindDllBinding(0, nil, ACTIVATION_CONTEXT_SECTION_DLL_REDIRECTION,
        'msvcr90.dll', @Binding) then RaiseLastOSError;
      Size := 0;
      if QueryActCtxW(0, Handle, @Binding.ulAssemblyRosterIndex, AssemblyDetail, nil, 0, @Size)
        or (GetLastError <> ERROR_INSUFFICIENT_BUFFER) or
        (Size < SizeOf(TActivationContextAssemblyDetailedInformation)) or (Size > 65536) then
        raise Exception.Create('Cannot identify the VC9 side-by-side assembly');
      SetLength(Buffer, Size);
      if not QueryActCtxW(0, Handle, @Binding.ulAssemblyRosterIndex, AssemblyDetail,
        @Buffer[0], Size, @Size) then RaiseLastOSError;
      Details := PActivationContextAssemblyDetailedInformation(@Buffer[0]);
      Directory := UnicodeString(Details^.lpAssemblyDirectoryName);
      if (Pos('x86_microsoft.vc90.crt_', LowerCase(Directory)) <> 1) or
        (ExtractFileName(Directory) <> Directory) or (Pos('/', Directory) <> 0) or
        not UnicodeSameText(Copy(UnicodeString(Details^.lpAssemblyManifestPath), 1,
          Length(WinSxS)), WinSxS) then
        raise Exception.Create('VC9 x86 did not resolve to WinSxS');
      Runtime := WinSxS + Directory + '\msvcr90.dll';
      // Do not load a DLL from the executable directory or PATH as a fallback.
      LibraryHandle := LoadLibraryW(PWideChar(Runtime));
      if LibraryHandle = 0 then RaiseLastOSError;
      try
        PathLength := GetModuleFileNameW(LibraryHandle, @LoadedPath[0], Length(LoadedPath));
        if (PathLength = 0) or (PathLength >= Length(LoadedPath)) then RaiseLastOSError;
        if not UnicodeSameText(UnicodeString(PWideChar(@LoadedPath[0])), Runtime) then
          raise Exception.Create('VC9 x86 was loaded outside the selected WinSxS assembly');
        WriteLn('PASS VC9 x86 from ', UTF8Encode(Runtime));
      finally
        FreeLibrary(LibraryHandle);
      end;
    finally
      DeactivateActCtx(0, Cookie);
    end;
  finally
    ReleaseActCtx(Handle);
  end;
end;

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

procedure HandlePreparation;
const
  MaxSnapshot = 65536;
var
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
  PrepareUpgrade(UnicodeString(ParamStr(2)), UnicodeString(ParamStr(3)), Snapshot);
end;

procedure RequireSystemProcess;
var
  Token: THandle;
  Size: DWORD;
  Information: array[0..1023] of Byte;
  SID: array[0..JwaWinNT.SECURITY_MAX_SID_SIZE - 1] of Byte;
  SIDSize: DWORD;
begin
  if not OpenProcessToken(GetCurrentProcess, TOKEN_QUERY, @Token) then RaiseLastOSError;
  try
    if not GetTokenInformation(Token, TokenUser, @Information[0], SizeOf(Information), Size) then RaiseLastOSError;
    SIDSize := SizeOf(SID);
    if not JwaWinBase.CreateWellKnownSid(JwaWinNT.WinLocalSystemSid, nil, @SID[0], SIDSize) then RaiseLastOSError;
    if not EqualSid(PSID(PPointer(@Information[0])^), @SID[0]) then
      raise Exception.Create('PADIT startup requires LocalSystem');
  finally
    CloseHandle(Token);
  end;
end;

procedure HandleBoot;
begin
  RequireSystemProcess;
  RunUpgrade;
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

begin
  TransitionCommand := nil;
  try
    if (ParamCount = 1) and (ParamStr(1) = '--help') then
      PrintHelp
    else if (ParamCount = 1) and (ParamStr(1) = '--version') then
      WriteLn('wapttransition ', FileVersion)
    else if (ParamCount = 2) and (ParamStr(1) = '--check-vc9') then
      CheckVc9(UnicodeString(ParamStr(2)))
    else if (ParamCount = 5) and (ParamStr(1) = '--verify-isolated-installer') then
    begin
      CheckIsolatedInstallerFiles(UnicodeString(ParamStr(2)), UnicodeString(ParamStr(3)),
        ParamStr(4), ParamStr(5));
      WriteLn('PASS isolated Authenticode');
    end
    else if (ParamCount = 3) and (ParamStr(1) = '--prepare-authenticated-payload') then
      TransitionCommand := @HandlePreparation
    else if (ParamCount = 1) and (ParamStr(1) = '--upgrade-at-boot') then
      TransitionCommand := @HandleBoot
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
      OleCheck(CoInitialize(nil));
      try
        TransitionCommand;
      finally
        CoUninitialize;
      end;
    end;
  except
    on E: Exception do
    begin
      WriteLn(StdErr, 'wapttransition: ', E.Message);
      ExitCode := 1;
    end;
  end;
end.
