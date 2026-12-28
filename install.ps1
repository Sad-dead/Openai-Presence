$ErrorActionPreference='Stop'
$source=$PSScriptRoot
if(!(Test-Path "$source\openai-presence.exe")){$source=Join-Path $source 'dist\OpenAIPresence-Rust'}
$dest=Join-Path $env:LOCALAPPDATA 'Programs\OpenAI Presence'
New-Item -Type Directory -Force $dest | Out-Null
if([IO.Path]::GetFullPath($source) -ne [IO.Path]::GetFullPath($dest)){
 foreach($file in 'openai-presence.exe','openai-presence-watcher.exe','extension','artwork','install.ps1','uninstall.ps1','README.md'){ $candidate=Join-Path $source $file; if(Test-Path $candidate){Copy-Item -LiteralPath $candidate -Destination $dest -Recurse -Force} }
}
$id=(Get-Content "$dest\extension\id.txt" -Raw).Trim()
$manifest=Join-Path $dest 'native.json'
$native=Join-Path $dest 'openai-presence.exe'
if(!(Test-Path $native)){throw "Rust native host missing: $native"}
@{name='local.openai_presence';description='OpenAI Presence browser bridge';path=$native;type='stdio';allowed_origins=@("chrome-extension://$id/")} | ConvertTo-Json | ForEach-Object {[IO.File]::WriteAllText($manifest,$_,[Text.UTF8Encoding]::new($false))}
foreach($browser in 'Google\Chrome','Microsoft\Edge'){
 $key="HKCU:\Software\$browser\NativeMessagingHosts\local.openai_presence"
 New-Item -Force $key -Value $manifest | Out-Null
}
$shortcut=(New-Object -ComObject WScript.Shell).CreateShortcut((Join-Path ([Environment]::GetFolderPath('Programs')) 'OpenAI Presence.lnk'))
$shortcut.TargetPath=$native
$shortcut.Save()
$watcher=Join-Path $dest 'openai-presence-watcher.exe'
if(Test-Path $watcher){
 $run=Get-Item 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
 Set-ItemProperty -LiteralPath $run.PSPath -Name 'OpenAI Presence Watcher' -Value ('"'+$watcher+'"')
 Start-Process -FilePath $watcher -WindowStyle Hidden
}
Write-Output "Installed. Load the unpacked extension from $dest\extension and open OpenAI Presence from Start."
