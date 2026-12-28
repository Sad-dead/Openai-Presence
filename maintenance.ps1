$ErrorActionPreference = 'Stop'
$publicDir = Join-Path $env:LOCALAPPDATA 'Programs\OpenAI Presence Public'
$preferences = Join-Path $env:LOCALAPPDATA 'OpenAI Presence Public'
$program = Join-Path $publicDir 'openai-presence.exe'
$watcher = Join-Path $publicDir 'openai-presence-watcher.exe'
$sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
$taskName = "OpenAI Presence Public ($sid)"
$runKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$runName = 'OpenAI Presence Public Watcher'
$link = Join-Path ([Environment]::GetFolderPath('Programs')) 'OpenAI Presence Public.lnk'
$manifest = Join-Path $publicDir 'native.json'
$marker = Join-Path $publicDir 'public-edition.marker'
$identity = 'OpenAI-Presence-public-install-v1'
$files = @('openai-presence.exe','openai-presence-watcher.exe','extension\detect.js','extension\worker.js','extension\manifest.json','extension\id.txt','artwork\chatgpt.png','artwork\codex.png','artwork\presence.ico','README.md','LICENSE','THIRD-PARTY-NOTICES.md','install.ps1','uninstall.ps1','maintenance.ps1','startup.ps1')

function Assert-PlainPath([string]$path) {
    while ($path) {
        if ((Test-Path -LiteralPath $path) -and ((Get-Item -Force -LiteralPath $path).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw "Linked path encountered. Installation stopped."
        }
        $path = Split-Path -Parent $path
    }
}
function Get-PublicTask {
    $task = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
    if ($task -and ($task.Actions.Count -ne 1 -or $task.Actions[0].Execute -ne $watcher)) {
        throw 'Conflicting scheduled task.'
    }
    $task
}
function Set-PublicStartup([bool]$enabled) {
    try { $existing = Get-ItemPropertyValue -LiteralPath $runKey -Name $runName -ErrorAction Stop } catch { $existing = $null }
    $quoted = '"' + $watcher + '"'
    if ($existing -and $existing -ne $quoted) { throw 'Conflicting startup entry.' }
    $task = Get-PublicTask
    if ($enabled) {
        try {
            $action = New-ScheduledTaskAction -Execute $watcher
            $trigger = New-ScheduledTaskTrigger -AtLogOn -User $sid
            $options = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -MultipleInstances IgnoreNew
            Register-ScheduledTask -TaskName $taskName -User $sid -RunLevel Limited -Action $action -Trigger $trigger -Settings $options -Force -ErrorAction Stop | Out-Null
        } catch {
            if (!(Test-Path $runKey)) { New-Item -Path $runKey | Out-Null }
            New-ItemProperty $runKey $runName $quoted -PropertyType String -Force | Out-Null
            return
        }
    } else {
        $registered = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
        if ($registered) { Unregister-ScheduledTask -TaskName $taskName -Confirm:$false -ErrorAction Stop }
    }
    if ($existing) { Remove-ItemProperty -LiteralPath $runKey -Name $runName }
}
function Stop-PublicProcesses([string[]]$targets) {
    foreach ($target in $targets) {
        $name = [IO.Path]::GetFileNameWithoutExtension($target)
        foreach ($p in @(Get-Process -Name $name -ErrorAction SilentlyContinue)) {
            if ($p.Path -and $p.Path -eq $target) {
                $p.Kill()
                if (!$p.WaitForExit(8000)) { throw 'Public process did not exit.' }
            }
        }
    }
}
function Confirm-PublicRoot {
    Assert-PlainPath $publicDir
    foreach ($name in $files + @('native.json','maintenance.lock','public-edition.marker')) { Assert-PlainPath (Join-Path $publicDir $name) }
    if (Test-Path $marker) {
        if ([IO.File]::ReadAllText($marker) -ne $identity) { throw 'Unknown installation marker.' }
    } elseif (Test-Path $publicDir) {
        if (@(Get-ChildItem -Force $publicDir | Where-Object Name -ne 'Setup').Count) { throw 'Unrecognized installation. Choose an empty public installation directory.' }
    }
}
function Get-HostKeys {
    foreach ($browser in 'Google\Chrome','Microsoft\Edge') { "HKCU:\Software\$browser\NativeMessagingHosts\local.openai_presence_public" }
}
function Remove-EmptyDirectory($dir) {
    if ((Test-Path -LiteralPath $dir) -and !(Get-ChildItem -LiteralPath $dir -Force)) { [IO.Directory]::Delete($dir) }
}
