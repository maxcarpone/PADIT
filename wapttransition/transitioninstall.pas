unit transitioninstall;

{$mode objfpc}{$H+}

interface

uses Windows, SysUtils;

type
  ETransitionInstall = class(Exception);
  EInstallUncertain = class(ETransitionInstall);
  EInstallNotStarted = class(ETransitionInstall);

// Keep the verified installer handle open with writes and deletion denied.
function RunLockedInstaller(const Path, Arguments: UnicodeString; Timeout: DWORD;
  const Directory: UnicodeString = ''): DWORD;

implementation

const
  JobBasicAccounting = 1;

type
  TJobAccounting = record
    UserTime, KernelTime, PeriodUserTime, PeriodKernelTime: Int64;
    PageFaults, TotalProcesses, ActiveProcesses, TerminatedProcesses: DWORD;
  end;

function NewJob(Attributes: Pointer; Name: PWideChar): THandle; stdcall;
  external 'kernel32.dll' name 'CreateJobObjectW';
function AssignJob(Job, Process: THandle): BOOL; stdcall;
  external 'kernel32.dll' name 'AssignProcessToJobObject';
function QueryJob(Job: THandle; InfoClass: Integer; Info: Pointer; Size: DWORD;
  Returned: PDWORD): BOOL; stdcall;
  external 'kernel32.dll' name 'QueryInformationJobObject';

function RunLockedInstaller(const Path, Arguments: UnicodeString; Timeout: DWORD;
  const Directory: UnicodeString): DWORD;
var
  Job: THandle;
  Startup: TStartupInfoW;
  Process: TProcessInformation;
  Command, WorkingDir: UnicodeString;
  Deadline: QWord;
  Accounting: TJobAccounting;

  procedure RejectSuspendedProcess;
  begin
    // The primary thread has never run. No installer code has executed.
    if not TerminateProcess(Process.hProcess, 1) or
      (WaitForSingleObject(Process.hProcess, 5000) <> WAIT_OBJECT_0) then
      raise EInstallUncertain.Create('Cannot account for suspended installer process');
    raise EInstallNotStarted.Create('Cannot start the installer inside its tracking job');
  end;

begin
  if (Timeout = 0) or (Pos('"', Path) > 0) then
    raise EInstallNotStarted.Create('Invalid installer launch settings');
  Job := NewJob(nil, nil);
  if Job = 0 then raise EInstallNotStarted.Create('Cannot create installer tracking job');
  try
    FillChar(Startup, SizeOf(Startup), 0);
    Startup.cb := SizeOf(Startup);
    Command := '"' + Path + '" ' + Arguments;
    UniqueString(Command);
    WorkingDir := Directory;
    if WorkingDir = '' then WorkingDir := ExtractFileDir(Path);
    if not CreateProcessW(PWideChar(Path), PWideChar(Command), nil, nil, False,
      CREATE_SUSPENDED or CREATE_NO_WINDOW, nil, PWideChar(WorkingDir), Startup, Process) then
      raise EInstallNotStarted.CreateFmt('Cannot create installer process (%d)', [GetLastError]);
    try
      if not AssignJob(Job, Process.hProcess) then RejectSuspendedProcess;
      if ResumeThread(Process.hThread) = High(DWORD) then RejectSuspendedProcess;
      Deadline := GetTickCount64 + Timeout;
      repeat
        if not QueryJob(Job, JobBasicAccounting, @Accounting, SizeOf(Accounting), nil) then
          raise EInstallUncertain.Create('Cannot determine installer process tree status');
        if Accounting.ActiveProcesses = 0 then Break;
        if GetTickCount64 >= Deadline then
          raise EInstallUncertain.Create('Installer deadline exceeded and process tree may still be active');
        Sleep(25);
      until False;
      if not GetExitCodeProcess(Process.hProcess, @Result) then
        raise EInstallUncertain.Create('Cannot read installer exit status');
    finally
      CloseHandle(Process.hThread);
      CloseHandle(Process.hProcess);
    end;
  finally
    // Closing a job without KILL_ON_JOB_CLOSE leaves active processes alone.
    CloseHandle(Job);
  end;
end;

end.
