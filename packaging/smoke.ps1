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
Expand-Archive $zip $temp
Run-Setup $setup
foreach ($file in $files) {
    if ((Get-FileHash (Join-Path $publicDir $file)).Hash -ne (Get-FileHash (Join-Path $temp $file)).Hash) { throw "Installer/ZIP mismatch: $file" }
}
Assert-PublicStartup $true
Write-Output 'Initial startup registered.'
foreach ($key in Get-HostKeys) { if ((Get-Item $key).GetValue('') -ne $manifest) { throw 'Host registration missing' } }
if (!(Test-Path $link)) { throw 'Start shortcut missing' }
$settingsFile = Join-Path $preferences 'settings.json'
[IO.File]::WriteAllText($settingsFile,'{"startup":false}')
$disabledHash = (Get-FileHash -LiteralPath $settingsFile).Hash
if ((Read-PublicStartupPreference $settingsFile) -ne $false) { throw 'Disabled preference fixture not written' }
Run-Setup $setup
if ((Get-FileHash -LiteralPath $settingsFile).Hash -ne $disabledHash) { throw 'Upgrade modified existing settings' }
Assert-PublicStartup $false
if ((Read-PublicStartupPreference $settingsFile) -ne $false) { throw 'Upgrade enabled disabled startup preference' }
Write-Output 'Disabled startup preserved across Setup upgrade.'
# Test the portable installer too, with the same condition.
& (Join-Path $temp 'install.ps1')
Assert-PublicStartup $false
if ((Get-FileHash -LiteralPath $settingsFile).Hash -ne $disabledHash) { throw 'Portable upgrade modified settings' }
$sentinel = Join-Path $publicDir 'user-file.txt'
[IO.File]::WriteAllText($sentinel,'preserve')
Run-Setup (Join-Path $publicDir 'Setup\unins000.exe')
if (!(Test-Path $sentinel) -or !(Test-Path $settingsFile) -or (Test-Path $program) -or (Test-Path $watcher) -or (Test-Path $link)) { throw 'Unexpected uninstall result' }
Assert-PublicStartup $false
foreach ($key in Get-HostKeys) { if (Test-Path $key) { throw 'Browser registration left behind' } }
[IO.File]::Delete($sentinel)
Remove-EmptyDirectory $publicDir
foreach ($name in 'runtime.log','settings.json') { [IO.File]::Delete((Join-Path $preferences $name)) }
Remove-EmptyDirectory $preferences
foreach ($file in $files) { [IO.File]::Delete((Join-Path $temp $file)) }
foreach ($sub in 'extension','artwork') { [IO.Directory]::Delete((Join-Path $temp $sub)) }
[IO.Directory]::Delete($temp)
Write-Output 'Installation, payload parity, startup registration, upgrade and uninstall passed.'
