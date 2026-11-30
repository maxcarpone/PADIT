program test_transition_authenticode;

{$mode objfpc}{$H+}

uses SysUtils, transitionauthenticode;

begin
  try
    if ParamCount <> 4 then
    begin
      WriteLn(StdErr, 'Usage: test_transition_authenticode IMAGE APPROVED_DER IMAGE_SHA256 SIGNER_SHA256');
      Halt(2);
    end;
    CheckIsolatedInstallerFiles(UnicodeString(ParamStr(1)), UnicodeString(ParamStr(2)),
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
