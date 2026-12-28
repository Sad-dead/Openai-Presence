$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\maintenance.ps1"
if ((Test-Path $publicDir) -or (Test-Path $preferences)) { throw 'Use a clean public edition profile for the smoke test.' }
$setup = (Resolve-Path "$PSScriptRoot\..\dist\OpenAIPresence-Windows-Setup.exe").Path
function Run-Setup($exe) {
    $p = Start-Process -PassThru -WindowStyle Hidden -FilePath $exe -ArgumentList '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART'
    if (!$p.WaitForExit(90000)) { throw 'Setup timed out' }
    if ($p.ExitCode) { throw "Setup returned $($p.ExitCode)" }
}
$zip = (Resolve-Path "$PSScriptRoot\..\dist\OpenAIPresence-Windows-Portable.zip").Path
$temp = (New-Item -ItemType Directory -Path (Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid()))).FullName
function Get-RunValue {
    try { return Get-ItemPropertyValue -LiteralPath $runKey -Name $runName -ErrorAction Stop } catch { return $null }
}
Expand-Archive $zip $temp
Run-Setup $setup
foreach ($file in $files) {
    if ((Get-FileHash (Join-Path $publicDir $file)).Hash -ne (Get-FileHash (Join-Path $temp $file)).Hash) { throw "Installer/ZIP mismatch: $file" }
}
if (!(Get-PublicTask) -and !(Get-RunValue)) { throw 'Sign-in registration missing' }
foreach ($key in Get-HostKeys) { if ((Get-Item $key).GetValue('') -ne $manifest) { throw 'Host registration missing' } }
if (!(Test-Path $link)) { throw 'Start shortcut missing' }
$settingsFile = Join-Path $preferences 'settings.json'
[IO.File]::WriteAllText($settingsFile,'{"startup":false}')
Run-Setup $setup
if ((Get-PublicTask) -or (Get-RunValue)) { throw 'Upgrade enabled disabled startup' }
$sentinel = Join-Path $publicDir 'user-file.txt'
[IO.File]::WriteAllText($sentinel,'preserve')
Run-Setup (Join-Path $publicDir 'Setup\unins000.exe')
if (!(Test-Path $sentinel) -or !(Test-Path $settingsFile) -or (Test-Path $program) -or (Test-Path $watcher) -or (Test-Path $link)) { throw 'Unexpected uninstall result' }
foreach ($key in Get-HostKeys) { if (Test-Path $key) { throw 'Browser registration left behind' } }
[IO.File]::Delete($sentinel)
Remove-EmptyDirectory $publicDir
foreach ($name in 'runtime.log','settings.json') { [IO.File]::Delete((Join-Path $preferences $name)) }
Remove-EmptyDirectory $preferences
foreach ($file in $files) { [IO.File]::Delete((Join-Path $temp $file)) }
foreach ($sub in 'extension','artwork') { [IO.Directory]::Delete((Join-Path $temp $sub)) }
[IO.Directory]::Delete($temp)
Write-Output 'Installation, payload parity, startup registration, upgrade and uninstall passed.'
