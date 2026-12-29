. "$PSScriptRoot\maintenance.ps1"
Confirm-PublicRoot
Assert-PlainPath $preferences
$settings = Join-Path $preferences 'settings.json'
Assert-PlainPath $settings
foreach ($name in $files) {
    if (!(Test-Path -LiteralPath (Join-Path $PSScriptRoot $name) -PathType Leaf)) { throw "Missing package file: $name" }
}
foreach ($key in Get-HostKeys) {
    if ((Test-Path $key) -and (Get-Item $key).GetValue('') -ne $manifest) { throw 'Conflicting browser host registration.' }
}
$shell = New-Object -ComObject WScript.Shell
if ((Test-Path $link) -and $shell.CreateShortcut($link).TargetPath -ne $program) { throw 'Conflicting shortcut.' }
[IO.Directory]::CreateDirectory($publicDir) | Out-Null
[IO.File]::WriteAllText($marker,$identity)
$lock = Join-Path $publicDir 'maintenance.lock'
[IO.File]::WriteAllText($lock,$identity)
Stop-PublicProcesses @($watcher,$program)
# Read the durable preference after stopping the old engine, not before.
$enabled = Read-PublicStartupPreference $settings
Write-Output "Applying startup preference: $enabled"
if ($PSScriptRoot -ne $publicDir) {
    foreach ($name in $files) {
        $dest = Join-Path $publicDir $name
        [IO.Directory]::CreateDirectory((Split-Path $dest)) | Out-Null
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot $name) -Destination $dest -Force
    }
}
$hostName = 'local.openai_presence_public'
$id = (Get-Content (Join-Path $publicDir 'extension\id.txt') -Raw).Trim()
$native = @{name=$hostName;description='OpenAI Presence Public';path=$program;type='stdio';allowed_origins=@("chrome-extension://$id/")}
[IO.File]::WriteAllText($manifest,($native | ConvertTo-Json),[Text.UTF8Encoding]::new($false))
foreach ($key in Get-HostKeys) { New-Item -Path $key -Value $manifest -Force | Out-Null }
$shortcut = $shell.CreateShortcut($link)
$shortcut.TargetPath = $program
$shortcut.Save()
if (!(Test-Path -LiteralPath $settings)) {
    [IO.Directory]::CreateDirectory($preferences) | Out-Null
    [IO.File]::WriteAllText($settings,'{"startup":true}')
}
Set-PublicStartup $enabled
Assert-PublicStartup $enabled
if ((Read-PublicStartupPreference $settings) -ne $enabled) { throw 'Startup preference changed during installation.' }
$result = @{ nonce = [guid]::NewGuid().ToString(); startup = $enabled; task = ($null -ne (Get-PublicTask)); run = ($null -ne (Get-PublicRunValue)) }
[IO.File]::WriteAllText($receipt,($result | ConvertTo-Json -Compress),[Text.UTF8Encoding]::new($false))
Remove-Item -LiteralPath $lock
if ($enabled) { Start-Process -FilePath $watcher -WindowStyle Hidden }
Write-Output 'Public edition installed.'
