program test_transition_authenticode;

{$mode objfpc}{$H+}

uses SysUtils, Windows, transitionauthenticode, transitionsecurity;

procedure CheckEngine(const Path: UnicodeString);
var
  Image: THandle;
begin
  Image := CreateFileW(PWideChar(Path), GENERIC_READ, FILE_SHARE_READ, nil, OPEN_EXISTING, 0, 0);
  if Image = INVALID_HANDLE_VALUE then RaiseLastOSError;
  try
    if ParamStr(2) = '--windows-engine' then
      CheckAuthenticode(Path, Image, ParamStr(4))
    else CheckPinnedEngine(Image, ParamStr(4));
  finally
    CloseHandle(Image);
  end;
end;

begin
  try
    if ParamCount <> 4 then
    begin
      WriteLn(StdErr, 'Usage: test_transition_authenticode IMAGE APPROVED_DER IMAGE_SHA256 SIGNER_SHA256');
      Halt(2);
    end;
    if (ParamStr(2) = '--pinned-engine') or (ParamStr(2) = '--windows-engine') then
      CheckEngine(UnicodeString(ParamStr(1)))
    else CheckIsolatedInstallerFiles(UnicodeString(ParamStr(1)), UnicodeString(ParamStr(2)),
      ParamStr(3), ParamStr(4));
    WriteLn('PASS isolated Authenticode');
  except
    on E: Exception do
    begin
      WriteLn(StdErr, E.Message);
      ExitCode := 1;
    end;
  end;
end.
