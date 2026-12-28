$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\maintenance.ps1"
if ((Test-Path $publicDir) -or (Test-Path $preferences)) { throw 'Use a clean public edition profile for the smoke test.' }
$setup = (Resolve-Path "$PSScriptRoot\..\dist\OpenAIPresence-Windows-Setup.exe").Path
function Run-Setup($exe) {
    $log = Join-Path ([IO.Path]::GetTempPath()) ("presence-setup-" + [guid]::NewGuid() + '.log')
    $arguments = '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /LOG="' + $log + '"'
    $p = Start-Process -PassThru -WindowStyle Hidden -FilePath $exe -ArgumentList $arguments
    if (!$p.WaitForExit(90000)) { throw 'Setup timed out' }
    # Inno's uninstaller can launch a temporary child and return from the original
    # executable before the child closes its log. Wait for that real completion.
    $logText = $null
    for ($attempt = 0; $attempt -lt 150; $attempt++) {
        $stream = $null
        $reader = $null
        try {
            $stream = [IO.File]::Open($log,[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::None)
            $reader = [IO.StreamReader]::new($stream)
            $logText = $reader.ReadToEnd()
            break
        } catch [IO.IOException] {
            Start-Sleep -Milliseconds 200
        } finally {
            if ($reader) { $reader.Dispose() }
            if ($stream) { $stream.Dispose() }
        }
    }
    if ($null -eq $logText) { throw 'Setup or uninstall child did not close its diagnostic log.' }
    $logText -split "\r?\n" | Select-String 'Presence script started=|Installation process succeeded|Installation process failed|Error message:' | ForEach-Object { Write-Host $_.Line }
    if ($logText -notmatch 'Presence script started=True; exit=0') { throw 'Setup maintenance script did not report success.' }
    # The log remains in the isolated runner temporary directory for diagnostics.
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
$firstReceipt = Get-Content -LiteralPath $receipt -Raw | ConvertFrom-Json
if ($firstReceipt.startup -ne $true -or !$firstReceipt.nonce) { throw 'Initial install receipt invalid' }
foreach ($key in Get-HostKeys) { if ((Get-Item $key).GetValue('') -ne $manifest) { throw 'Host registration missing' } }
if (!(Test-Path $link)) { throw 'Start shortcut missing' }
$settingsFile = Join-Path $preferences 'settings.json'
[IO.File]::WriteAllText($settingsFile,'{"startup":false}')
$disabledHash = (Get-FileHash -LiteralPath $settingsFile).Hash
if ((Read-PublicStartupPreference $settingsFile) -ne $false) { throw 'Disabled preference fixture not written' }
Run-Setup $setup
if ((Get-FileHash -LiteralPath $settingsFile).Hash -ne $disabledHash) { throw 'Upgrade modified existing settings' }
$secondReceipt = Get-Content -LiteralPath $receipt -Raw | ConvertFrom-Json
if ($secondReceipt.nonce -eq $firstReceipt.nonce) { throw 'Setup did not execute the new install script on upgrade' }
Write-Output "Upgrade receipt: startup=$($secondReceipt.startup) task=$($secondReceipt.task) run=$($secondReceipt.run)"
if ($secondReceipt.startup -ne $false -or $secondReceipt.task -or $secondReceipt.run) { throw 'Installer startup receipt disagrees with disabled preference' }
Assert-PublicStartup $false
if ((Read-PublicStartupPreference $settingsFile) -ne $false) { throw 'Upgrade enabled disabled startup preference' }
Write-Output 'Disabled startup preserved across Setup upgrade.'
# Test the portable installer too, with the same condition.
& (Join-Path $temp 'install.ps1')
Assert-PublicStartup $false
if ((Get-FileHash -LiteralPath $settingsFile).Hash -ne $disabledHash) { throw 'Portable upgrade modified settings' }
$sentinel = Join-Path $publicDir 'user-file.txt'
[IO.File]::WriteAllText($sentinel,'preserve')
$uninstaller = Join-Path $publicDir 'Setup\unins000.exe'
Run-Setup $uninstaller
$removedPaths = @($program,$watcher,$link,$marker,$receipt,$uninstaller)
for ($attempt = 0; $attempt -lt 150; $attempt++) {
    if (!@($removedPaths | Where-Object { Test-Path -LiteralPath $_ }).Count) { break }
    Start-Sleep -Milliseconds 200
}
if (!(Test-Path -LiteralPath $sentinel) -or !(Test-Path -LiteralPath $settingsFile) -or @($removedPaths | Where-Object { Test-Path -LiteralPath $_ }).Count) { throw 'Unexpected uninstall result' }
if ((Get-FileHash -LiteralPath $settingsFile).Hash -ne $disabledHash) { throw 'Uninstall changed retained settings' }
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
