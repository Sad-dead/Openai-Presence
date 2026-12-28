$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\maintenance.ps1"
# Unit test with mocked task/registry cmdlets. Never touches Windows registration.
$script:fakeTask = $null
$script:fakeRun = $null
$script:failRegistration = $false
$script:runExists = $true
function Get-ScheduledTask {
    param($TaskPath,$TaskName,$ErrorAction)
    if ($TaskPath -ne '\' -or $TaskName -ne $script:taskName) { throw 'Unexpected task query' }
    if ($null -ne $script:fakeTask) { $script:fakeTask }
}
function New-ScheduledTaskAction { param($Execute) [pscustomobject]@{Execute=$Execute} }
function New-ScheduledTaskTrigger { param([switch]$AtLogOn,$User) [pscustomobject]@{User=$User} }
function New-ScheduledTaskSettingsSet { param($ExecutionTimeLimit,[switch]$AllowStartIfOnBatteries,[switch]$DontStopIfGoingOnBatteries,$MultipleInstances) [pscustomobject]@{} }
function Register-ScheduledTask {
    param($TaskPath,$TaskName,$User,$RunLevel,$Action,$Trigger,$Settings,[switch]$Force,$ErrorAction)
    if ($TaskPath -ne '\' -or $TaskName -ne $script:taskName) { throw 'Unexpected task registration' }
    if ($script:failRegistration) { throw 'Simulated task registration unavailable' }
    $script:fakeTask = [pscustomobject]@{Actions=@($Action);State='Ready'}
}
function Stop-ScheduledTask { param($TaskPath,$TaskName,$ErrorAction) $script:fakeTask.State='Ready' }
function Unregister-ScheduledTask { param($TaskPath,$TaskName,$Confirm,$ErrorAction) $script:fakeTask=$null }
function Test-Path {
    param($LiteralPath)
    if ($LiteralPath -eq $script:runKey) { return $script:runExists }
    Microsoft.PowerShell.Management\Test-Path -LiteralPath $LiteralPath
}
function Get-ItemProperty {
    param($LiteralPath,$ErrorAction)
    if ($LiteralPath -ne $script:runKey) { throw 'Unexpected registry read' }
    $properties = @{}
    if ($null -ne $script:fakeRun) { $properties[$script:runName]=$script:fakeRun }
    [pscustomobject]$properties
}
function New-Item { param($Path,[switch]$Force) if ($Path -ne $script:runKey) { throw 'Unexpected registry mutation' }; $script:runExists=$true }
function New-ItemProperty {
    param($LiteralPath,$Name,$Value,$PropertyType,[switch]$Force,$ErrorAction)
    if ($LiteralPath -ne $script:runKey -or $Name -ne $script:runName) { throw 'Unexpected registry write' }
    $script:fakeRun=$Value
}
function Remove-ItemProperty {
    param($LiteralPath,$Name,$ErrorAction)
    if ($LiteralPath -ne $script:runKey -or $Name -ne $script:runName) { throw 'Unexpected registry removal' }
    $script:fakeRun=$null
}
function Require([bool]$Condition,[string]$Message) { if (!$Condition) { throw $Message } }
$temp = Join-Path ([IO.Path]::GetTempPath()) ("presence-pref-test-" + [guid]::NewGuid() + ".json")
try {
    Require (Read-PublicStartupPreference $temp) 'Fresh default was wrong'
    [IO.File]::WriteAllText($temp,'{"startup":false}')
    Require (!(Read-PublicStartupPreference $temp)) 'False preference parsed incorrectly'
    $script:fakeTask = [pscustomobject]@{Actions=@([pscustomobject]@{Execute=$watcher});State='Running'}
    $script:fakeRun = '"' + $watcher + '"'
    Set-PublicStartup (Read-PublicStartupPreference $temp)
    Require ($null -eq $script:fakeTask -and $null -eq $script:fakeRun) 'Both registrations must be removed'
    Set-PublicStartup $false
    [IO.File]::WriteAllText($temp,'{}')
    Require (!(Read-PublicStartupPreference $temp)) 'Incomplete settings silently enabled startup'
    [IO.File]::WriteAllText($temp,'{"startup":true}')
    Set-PublicStartup (Read-PublicStartupPreference $temp)
    Require ($null -ne $script:fakeTask -and $null -eq $script:fakeRun) 'Task registration missing'
    $script:failRegistration=$true
    Set-PublicStartup $true
    Require ($null -eq $script:fakeTask -and $script:fakeRun -eq ('"' + $watcher + '"')) 'Run fallback not exclusive'
    Set-PublicStartup $false
    Require ($null -eq $script:fakeTask -and $null -eq $script:fakeRun) 'Fallback not removed'
    $script:fakeRun='unowned'
    $rejected=$false
    try { Set-PublicStartup $false } catch { $rejected=$true }
    Require ($rejected -and $script:fakeRun -eq 'unowned') 'Conflicting startup entry was modified'
    [IO.File]::WriteAllText($temp,'{"startup":"false"}')
    $rejected=$false
    try { $null = Read-PublicStartupPreference $temp } catch { $rejected=$true }
    Require $rejected 'Non-boolean startup was accepted'
    Write-Output 'Startup preference tests passed: fresh install, disabled upgrade, fallback, conflicts, invalid types.'
} finally { [IO.File]::Delete($temp) }
