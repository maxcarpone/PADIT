program test_transition_historical_upgrade;

{$mode objfpc}{$H+}

uses SysUtils, Windows, Process, transitionprecheck, transitionbackupwindows;

var
  Calls: Integer;
  Worker: TProcess;
  Runtime, Root: UnicodeString;
  Started: QWord;

procedure Check(Condition: Boolean; const Diagnostic: string);
begin
  if not Condition then raise Exception.Create(Diagnostic);
end;

function Clear(Preparing: Boolean): string;
begin
  Inc(Calls);
  Result := '';
end;

function ScheduledAtBoot(Preparing: Boolean): string;
begin
  Inc(Calls);
  if Preparing then raise EHistoricalUpgrade.Create('fullwaptupgrade is scheduled for the next Windows boot');
  Result := 'fullwaptupgrade pending';
end;

function StillBusy(Preparing: Boolean): string;
begin
  Inc(Calls);
  Result := 'fullwaptupgrade running';
end;

function DetachedWorker(Preparing: Boolean): string;
begin
  Inc(Calls);
  Result := UTF8Encode(HistoricalUpgradeProcess);
end;

procedure ExpectDeferred(Deadline: QWord; Probe: THistoricalUpgradeProbe; const Diagnostic: string);
begin
  try
    WaitForHistoricalUpgrade(Deadline, True, Probe);
    raise Exception.Create('Expected a historical upgrade deferral');
  except
    on E: EHistoricalUpgrade do Check(Pos(Diagnostic, E.Message) <> 0, E.Message);
  end;
end;

begin
  if ParamStr(1) = 'hold' then
  begin
    Sleep(900);
    Halt(0);
  end;
  Root := ExtractFilePath(UnicodeString(ParamStr(0)));
  Calls := 0;
  WaitForHistoricalUpgrade(GetTickCount64, True, @Clear);
  Check(Calls = 1, 'An idle machine must use only one observation');
  WriteLn('PASS no conflict, immediate return');

  Check(ClassifyHistoricalUpgradeTask(True, 3, True) = hutAtBoot, 'Boot trigger not detected');
  Check(ClassifyHistoricalUpgradeTask(True, 3, False) = hutPending, 'Enabled task not detected');
  Check(ClassifyHistoricalUpgradeTask(True, 2, True) = hutActive, 'Queued task not detected');
  Check(ClassifyHistoricalUpgradeTask(True, 4, True) = hutActive, 'Running task not detected');
  Check(ClassifyHistoricalUpgradeTask(False, 1, False) = hutNone, 'Disabled task reported active');
  Calls := 0;
  ExpectDeferred(GetTickCount64 + 5000, @ScheduledAtBoot, 'next Windows boot');
  Check(Calls = 1, 'A boot-only upgrade must report immediately during preparation');
  WriteLn('PASS scheduled, queued and running task classification, boot-only deferral');

  Calls := 0;
  Started := GetTickCount64;
  ExpectDeferred(Started + 100, @StillBusy, 'fullwaptupgrade running');
  Check((GetTickCount64 - Started < 1500) and (Calls >= 1), 'Persistent conflict exceeded its deadline');
  WriteLn('PASS persistent activity expires at the original deadline');

  Worker := TProcess.Create(nil);
  try
    Worker.Executable := UTF8Encode(Root + 'waptagent.tmp');
    Worker.Parameters.Add('hold');
    Worker.Execute;
    Check(HistoricalUpgradeProcess = 'waptagent.tmp', 'Detached installer is not visible');
    Calls := 0;
    WaitForHistoricalUpgrade(GetTickCount64 + 5000, True, @DetachedWorker);
    Check(Calls > 1, 'Did not wait for the installer');
    Worker.WaitOnExit;
    Check(HistoricalUpgradeProcess = '', 'Installer still visible after exit');
  finally
    Worker.Free;
  end;
  WriteLn('PASS installer survives task disappearance, then clears during wait');

  try
    RequireHealthyHistoricalService(SERVICE_PAUSED);
    raise Exception.Create('Paused historical service accepted');
  except
    on E: ELocalPrecheck do Check(Pos('PAUSED', E.Message) <> 0, E.Message);
  end;
  RequireHealthyHistoricalService(SERVICE_RUNNING);
  RequireHealthyHistoricalService(SERVICE_STOPPED);
  WriteLn('PASS PAUSED refused, existing running and stopped paths retained');

  Runtime := UnicodeString(ParamStr(2));
  if ParamStr(1) = 'runtime-pass' then
  begin
    RequireHealthyHistoricalRuntime(Runtime, 5000);
    WriteLn('PASS historical Python import without bytecode');
  end
  else if (ParamStr(1) = 'runtime-missing') or (ParamStr(1) = 'runtime-import-error') then
  begin
    try
      RequireHealthyHistoricalRuntime(Runtime, 5000);
      raise Exception.Create('Incomplete historical Python accepted');
    except
      on E: ELocalPrecheck do
        if ParamStr(1) = 'runtime-missing' then
          Check(Pos('site-packages is missing', E.Message) <> 0, E.Message)
        else
          Check(Pos('import requests failed', E.Message) <> 0, E.Message);
    end;
    WriteLn('PASS incomplete historical Python deferred: ', ParamStr(1));
  end;
end.
