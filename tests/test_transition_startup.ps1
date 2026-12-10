param([Parameter(Mandatory=$true)][string]$Runner, [switch]$VerifyProtectedBackup)
$ErrorActionPreference = 'Stop'
$Runner = (Resolve-Path -LiteralPath $Runner).Path
$fixture = Join-Path $env:TEMP ('W109-273A-fixture-' + [guid]::NewGuid().ToString('N'))
$startup = Join-Path $fixture 'Startup'
$app = Join-Path $fixture 'WAPT'
New-Item -ItemType Directory -Path $startup,$app | Out-Null
$tray = Join-Path $startup 'WAPT tray helper.lnk'
$session = Join-Path $startup 'WAPT session setup.lnk'
$other = Join-Path $startup 'Other WAPT command.lnk'
$external = Join-Path $startup 'Other application.lnk'
$trayExe = Join-Path $app 'wapttray.exe'
$getExe = Join-Path $app 'wapt-get.exe'
New-Item -ItemType File -Path $trayExe,$getExe | Out-Null
$shell = New-Object -ComObject WScript.Shell
function New-Shortcut($path,$target,$arguments) {
    $link = $shell.CreateShortcut($path)
    $link.TargetPath = $target
    $link.Arguments = $arguments
    $link.Save()
}
New-Shortcut $tray $trayExe ''
New-Shortcut $session $getExe 'session-setup ALL'
New-Shortcut $other $getExe 'update'
New-Shortcut $external "$env:WINDIR\explorer.exe" ''
$entries = foreach ($file in $tray,$session) {
    @{source=$file; directory=$false; sha256=(Get-FileHash -LiteralPath $file).Hash.ToLowerInvariant()}
}
$manifest = Join-Path $fixture 'verified-entries.json'
[IO.File]::WriteAllText($manifest, (ConvertTo-Json -InputObject @($entries) -Depth 3),
    [Text.UTF8Encoding]::new($false))
function Invoke-Step($action) {
    & $Runner $startup $app $manifest $action
    if ($LASTEXITCODE -ne 0) { throw "Action failed: $action" }
}
function Assert-Presence($first,$second) {
    if ((Test-Path -LiteralPath $tray) -ne $first -or (Test-Path -LiteralPath $session) -ne $second -or
        -not (Test-Path -LiteralPath $other) -or -not (Test-Path -LiteralPath $external)) {
        throw 'Unexpected Startup contents'
    }
}
function Invoke-BlockedStep($action, $message = 'move Startup shortcut', $installation = $app) {
    $ErrorActionPreference = 'Continue'
    $result = & $Runner $startup $installation $manifest $action 2>&1 | Out-String
    if ($LASTEXITCODE -eq 0 -or $result -notmatch $message) {
        throw "Expected a blocked rename: $result"
    }
}
Invoke-BlockedStep 'verify' 'Startup shortcut was not suspended'
Assert-Presence $true $true
'PASS absent suspension is refused without removing either shortcut'
$lock = [IO.File]::Open($session,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::Read)
try {
    Invoke-BlockedStep 'suspend'
    Assert-Presence $false $true
    Invoke-BlockedStep 'verify' 'Startup shortcut was not suspended'
} finally { $lock.Dispose() }
Invoke-Step 'restore'
Assert-Presence $true $true
'PASS abandon with partial Startup suspension'
Invoke-BlockedStep 'suspend' 'Expected Startup shortcut was not discovered' $fixture
Assert-Presence $true $true
'PASS a manifest shortcut outside the selected installation is refused'

$fso = New-Object -ComObject Scripting.FileSystemObject
$shortApp = $fso.GetFolder($app).ShortPath
$storedTrayTarget = $shell.CreateShortcut($tray).TargetPath
if ($shortApp -ieq (Split-Path -Parent $storedTrayTarget)) {
    throw 'The test volume did not provide a distinct 8.3 spelling for the fixture installation'
}
$lock = [IO.File]::Open($session,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::Read)
try {
    Invoke-BlockedStep 'suspend' 'Win32 32' $shortApp
    Assert-Presence $false $true
} finally { $lock.Dispose() }
Invoke-Step 'restore'
Assert-Presence $true $true
'PASS equivalent 8.3 and long paths select the tray and reject renaming locked session-setup'

Invoke-Step 'suspend'
Invoke-Step 'suspend'
Invoke-Step 'verify'
Assert-Presence $false $false
'PASS complete suspension proof, repeated suspend, unrelated shortcuts preserved'
$parked = Join-Path $fixture 'padit-{273A0000-0000-0000-0000-000000000001}-WAPT session setup.lnk.disabled'
$lock = [IO.File]::Open($parked,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::Read)
try {
    Invoke-BlockedStep 'restore'
    Assert-Presence $true $false
} finally { $lock.Dispose() }
Invoke-Step 'restore'
Invoke-Step 'restore'
Assert-Presence $true $true
foreach ($entry in $entries) {
    if ((Get-FileHash -LiteralPath $entry.source).Hash -ne $entry.sha256) { throw 'Restored bytes differ' }
}
'PASS interrupted publication, replay in new process, repeated restore, exact bytes'

Copy-Item -LiteralPath $Runner -Destination $getExe -Force
$process = Start-Process -FilePath $getExe -ArgumentList 'hold','2000' -WindowStyle Hidden -PassThru
try {
    $ErrorActionPreference = 'Continue'
    $result = & $Runner wait $app 100 2>&1 | Out-String
    if ($LASTEXITCODE -eq 0 -or $result -notmatch 'Timed out waiting') {
        throw "Expected a bounded wait failure: $result"
    }
    $ErrorActionPreference = 'Stop'
    & $Runner wait $app 4000
    if ($LASTEXITCODE -ne 0) { throw 'Wait failed for naturally exiting CLI process' }
} finally {
    $process.WaitForExit(4000) | Out-Null
}
'PASS bounded timeout and natural exit of matching CLI process'

if ($VerifyProtectedBackup) {
    $backup = Join-Path $fixture 'backup-startup'
    & $Runner $startup $app $manifest capture $backup
    if ($LASTEXITCODE -ne 0) { throw 'Protected Startup backup failed' }
    Assert-Presence $true $true
    & $Runner $startup $app $manifest suspend $backup
    if ($LASTEXITCODE -ne 0) { throw 'Protected Startup suspension failed' }
    Assert-Presence $false $false
    & $Runner $startup $app $manifest restore $backup
    if ($LASTEXITCODE -ne 0) { throw 'Protected Startup replay failed' }
    Assert-Presence $true $true
    'PASS independent protected backup, suspension and replay in distinct processes'
}
