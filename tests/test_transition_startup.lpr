program test_transition_startup;

{$mode objfpc}{$H+}

uses SysUtils, Classes, Windows, fpjson, jsonparser, transitionbackupwindows,
  transitionbackup, transitionprecheck;

var
  Input: TStringList;
  Entries: TJSONArray;
  Backup: TJSONObject;
  Sources: TBackupPaths;
  Digest: string;
  I: Integer;
const
  ID = '{273A0000-0000-0000-0000-000000000001}';
begin
  if (ParamCount = 2) and (ParamStr(1) = 'hold') then
  begin
    Sleep(StrToInt(ParamStr(2)));
    Halt(0);
  end;
  if (ParamCount = 3) and (ParamStr(1) = 'wait') then
  begin
    WaitInstallationCLI(UnicodeString(ParamStr(2)), StrToInt(ParamStr(3)));
    Halt(0);
  end;
  if ParamCount = 5 then
  begin
    if ParamStr(4) = 'capture' then
    begin
      Input := TStringList.Create;
      try
        DiscoverWaptShortcuts(UnicodeString(ParamStr(2)), Input, True, UnicodeString(ParamStr(1)));
        for I := 0 to Input.Count - 1 do AddBackupSource(Sources, UTF8Decode(Input[I]));
        CaptureStartupBackup(UnicodeString(ParamStr(5)), ID, Sources, SERVICE_RUNNING);
        VerifyBackup(UnicodeString(ParamStr(5)), ID);
      finally
        Input.Free;
      end;
    end
    else
    begin
      Backup := ReadVerifiedBackup(UnicodeString(ParamStr(5)), ID, Digest);
      try
        SetWaptStartupSuspended(UnicodeString(ParamStr(1)), UnicodeString(ParamStr(2)),
          ID, Backup.Arrays['entries'], ParamStr(4) <> 'restore', nil, ParamStr(4) = 'verify');
      finally
        Backup.Free;
      end;
    end;
    Halt(0);
  end;
  if ParamCount <> 4 then Halt(2);
  Input := TStringList.Create;
  try
    Input.LoadFromFile(ParamStr(3));
    Entries := TJSONArray(GetJSON(Input.Text, True));
    try
      SetWaptStartupSuspended(UnicodeString(ParamStr(1)), UnicodeString(ParamStr(2)),
        ID, Entries, ParamStr(4) <> 'restore', nil, ParamStr(4) = 'verify');
    finally
      Entries.Free;
    end;
  finally
    Input.Free;
  end;
end.
