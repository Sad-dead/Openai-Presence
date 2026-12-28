param([Parameter(Mandatory)][ValidateSet('Enable','Disable')]$Mode)
. "$PSScriptRoot\maintenance.ps1"
if ($PSScriptRoot -ne $publicDir -or !(Test-Path $marker)) { throw 'Install the public edition before enabling sign-in startup.' }
Confirm-PublicRoot
Set-PublicStartup ($Mode -eq 'Enable')
if ($Mode -eq 'Enable') { Start-Process -FilePath $watcher -WindowStyle Hidden }
else { Stop-PublicProcesses @($watcher) }
