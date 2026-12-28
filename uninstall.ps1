param([switch]$PurgeSettings)
. "$PSScriptRoot\maintenance.ps1"
Confirm-PublicRoot
if (!(Test-Path $marker)) { throw 'Public installation marker is missing.' }
$lock = Join-Path $publicDir 'maintenance.lock'
[IO.File]::WriteAllText($lock,$identity)
Set-PublicStartup $false
Stop-PublicProcesses @($watcher,$program)
foreach ($key in Get-HostKeys) {
    if ((Test-Path $key) -and (Get-Item $key).GetValue('') -eq $manifest) { Remove-Item -LiteralPath $key }
}
if ((Test-Path $link) -and (New-Object -ComObject WScript.Shell).CreateShortcut($link).TargetPath -eq $program) {
    Remove-Item -LiteralPath $link
}
foreach ($name in $files + @('native.json','public-edition.marker','maintenance.lock','install-result.json')) {
    $item = Join-Path $publicDir $name
    if (Test-Path -LiteralPath $item -PathType Leaf) { [IO.File]::Delete($item) }
}
foreach ($name in 'extension','artwork') { Remove-EmptyDirectory (Join-Path $publicDir $name) }
Remove-EmptyDirectory $publicDir
if ($PurgeSettings) {
    foreach ($name in 'settings.json','settings.json.tmp','runtime.log') {
        $item = Join-Path $preferences $name
        Assert-PlainPath $item
        if (Test-Path -LiteralPath $item -PathType Leaf) { [IO.File]::Delete($item) }
    }
    Remove-EmptyDirectory $preferences
}
