program test_transition_upgrade;
{$mode objfpc}{$H+}

uses Classes, SysUtils, transitionstate;

procedure Check(Actual, Expected: TUpgradeAction; const Text: string);
begin
  if Actual <> Expected then raise Exception.Create(Text);
  WriteLn('PASS ', Text);
end;

procedure Verify(Value: Boolean; const Diagnostic: string);
begin
  if not Value then raise Exception.Create(Diagnostic);
  WriteLn('PASS ', Diagnostic);
end;

const
  Inventory = '{"effects":[' +
    '{"section":"files","mode":"both","files":["{app}\\DLLs\\runtime.dll"]},' +
    '{"section":"installdelete","mode":"both","operation":"files","destination":"{app}\\*.pyc"},' +
    '{"section":"installdelete","mode":"both","operation":"filesandordirs","destination":"{app}\\lib\\site-packages"}]}';

procedure ExpectPathRejected(const FileName, Persistent, Diagnostic: UnicodeString);
var
  Refused: Boolean;
begin
  Refused := False;
  try
    CheckRetainedInventory(Inventory, 'C:\Agent', [FileName], Persistent);
  except
    on E: Exception do Refused := Pos(UTF8Encode(Diagnostic), E.Message) <> 0;
  end;
  Verify(Refused, UTF8Encode(Diagnostic));
end;

var
  Fixture: TStringList;
  Destination: UnicodeString;
begin
  if ParamCount = 2 then
  begin
    Destination := UnicodeString(ParamStr(2));
    Fixture := TStringList.Create;
    try
      Fixture.LoadFromFile(ParamStr(1));
      CheckRetainedInventory(RawByteString(Fixture.Text), Destination,
        [Destination + '\wapt-get.ini', Destination + '\db\waptdb.sqlite',
         Destination + '\private\host.pem', Destination + '\private\host.crt'],
        Destination + '\private\persistent');
    finally
      Fixture.Free;
    end;
    WriteLn('PASS full frozen Inno inventory preserves standard historical paths');
    Halt(0);
  end;
  Check(DecideUpgrade(False, False), uaInstall, 'ONSTART selects installation without a boot identity');
  Check(DecideUpgrade(False, True), uaDefer, 'historical upgrade conflict');
  Check(DecideUpgrade(True, True), uaDefer, 'historical conflict also defers registration');
  Check(DecideUpgrade(True, False), uaRegister, 'resume confirmed installation without reinstall');
  Verify(not RetryExhausted(False, 2, 0), 'third installation attempt is allowed');
  Verify(RetryExhausted(False, 3, 0), 'installation exhausted can be explicitly rearmed');
  Verify(RetryExhausted(True, 1, 3), 'registration exhausted can be rearmed without reinstalling');
  Verify(not RetryExhausted(True, 3, 0), 'installation budget never applies to registration');
  Verify(not HistoricalTaskBlocks(True, 3, True, False, False), 'idle leftover task no longer blocks');
  Verify(not HistoricalTaskBlocks(True, 3, False, True, True), 'task with missing payload no longer blocks');
  Verify(HistoricalTaskBlocks(True, 3, True, True, False), 'scheduled viable one-shot upgrade blocks');
  Verify(HistoricalTaskBlocks(True, 3, True, False, True), 'viable boot upgrade pending this boot blocks');
  Verify(HistoricalTaskBlocks(False, 4, False, False, False), 'running action blocks even if disabled');
  CheckRetainedInventory(Inventory, 'C:\Agent', ['C:\Agent\wapt-get.ini', 'C:\Agent\db\waptdb.sqlite'],
    'C:\Agent\private\persistent');
  WriteLn('PASS normal configuration, SQLite and persistent paths');
  ExpectPathRejected('C:\Agent\DLLs\runtime.dll', 'C:\Agent\private\persistent', 'overlaps retained');
  ExpectPathRejected('C:\private\configuration.ini', 'C:\Agent\DLLs', 'overlaps historical persistent');
  ExpectPathRejected('C:\Agent\state.pyc', 'C:\Agent\private\persistent', 'cleanup matches');
  ExpectPathRejected('C:\private\configuration.ini', 'C:\Agent\lib\site-packages\state', 'overlaps historical persistent');
end.
