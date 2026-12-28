param([switch]$PurgeSettings)
$ErrorActionPreference='Stop'
$dest=Join-Path $env:LOCALAPPDATA 'Programs\OpenAI Presence'
if(Get-Process OpenAIPresence -ErrorAction SilentlyContinue){throw 'Quit OpenAI Presence from its tray menu and disable the extension before uninstalling.'}
foreach($browser in 'Google\Chrome','Microsoft\Edge'){
 $key="HKCU:\Software\$browser\NativeMessagingHosts\local.openai_presence"
 if(Test-Path $key){Remove-Item -LiteralPath $key}
}
Remove-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -Name 'OpenAI Presence' -ErrorAction SilentlyContinue
Remove-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -Name 'OpenAI Presence Watcher' -ErrorAction SilentlyContinue
$link=Join-Path ([Environment]::GetFolderPath('Programs')) 'OpenAI Presence.lnk'
if(Test-Path $link){Remove-Item -LiteralPath $link}
function Remove-AppDirectory($path,$parent,$leaf){
 if(Test-Path -LiteralPath $path){
  $resolved=(Resolve-Path -LiteralPath $path).ProviderPath
  if($resolved -ne [IO.Path]::Combine((Resolve-Path -LiteralPath $parent).ProviderPath,$leaf)){throw 'Unexpected installation directory'}
  if((Get-Item -LiteralPath $resolved).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Unexpected linked directory'}
  Remove-Item -LiteralPath $resolved -Recurse -Force
 }
}
Remove-AppDirectory $dest (Join-Path $env:LOCALAPPDATA 'Programs') 'OpenAI Presence'
if($PurgeSettings){Remove-AppDirectory (Join-Path $env:LOCALAPPDATA 'OpenAI Presence') $env:LOCALAPPDATA 'OpenAI Presence'}
Write-Output 'Uninstalled. Remove the unpacked extension in your browser.'
