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
$receipt = Join-Path $publicDir 'install-result.json'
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
    $tasks = @(Get-ScheduledTask -TaskPath '\' -TaskName $taskName -ErrorAction SilentlyContinue)
    if ($tasks.Count -gt 1) { throw 'Conflicting scheduled tasks.' }
    if ($tasks.Count -eq 1) {
        $task = $tasks[0]
        if ($task.Actions.Count -ne 1 -or $task.Actions[0].Execute -ne $watcher) {
            throw 'Conflicting scheduled task.'
        }
        return $task
    }
}
function Get-PublicRunValue {
    if (!(Test-Path -LiteralPath $runKey)) { return $null }
    $value = Get-ItemProperty -LiteralPath $runKey -ErrorAction Stop
    $property = $value.PSObject.Properties[$runName]
    if ($null -ne $property) { return [string]$property.Value }
    return $null
}
function Assert-OwnedPublicRun {
    $value = Get-PublicRunValue
    if ($null -ne $value -and $value -cne ('"' + $watcher + '"')) {
        throw 'Conflicting startup entry.'
    }
    return $value
}
function Remove-PublicRun {
    if ($null -ne (Assert-OwnedPublicRun)) {
        Remove-ItemProperty -LiteralPath $runKey -Name $runName -ErrorAction Stop
    }
}
function Remove-PublicTask {
    $task = Get-PublicTask
    if ($task) {
        if ($task.State -eq 'Running') {
            Stop-ScheduledTask -TaskPath '\' -TaskName $taskName -ErrorAction Stop
        }
        Unregister-ScheduledTask -TaskPath '\' -TaskName $taskName -Confirm:$false -ErrorAction Stop
        # Confirm via the scheduler; fall back to its native command if the task persists.
        for ($attempt = 0; $attempt -lt 10; $attempt++) {
            if (!(Get-PublicTask)) { return }
            Start-Sleep -Milliseconds 100
        }
        if (Get-PublicTask) {
            $scheduler = Join-Path $env:SystemRoot 'System32\schtasks.exe'
            & $scheduler /Delete /TN ('\' + $taskName) /F | Out-Null
            if ($LASTEXITCODE -ne 0 -and (Get-PublicTask)) { throw 'Scheduled task deletion failed.' }
        }
    }
}
function Assert-PublicStartup([bool]$Enabled) {
    # The Task Scheduler can take a moment to expose the result of unregistering.
    for ($attempt = 0; $attempt -lt 25; $attempt++) {
        $task = Get-PublicTask
        $run = Assert-OwnedPublicRun
        $hasTask = $null -ne $task
        $hasRun = $null -ne $run
        if (!$Enabled -and !$hasTask -and !$hasRun) { return }
        if ($Enabled -and (($hasTask -and !$hasRun -and $task.State -ne 'Disabled') -or (!$hasTask -and $hasRun))) { return }
        Start-Sleep -Milliseconds 200
    }
    throw "Startup registration did not match preference: enabled=$Enabled task=$hasTask run=$hasRun"
}
function Read-PublicStartupPreference([string]$SettingsFile) {
    if (!(Test-Path -LiteralPath $SettingsFile)) { return $true }
    $data = Get-Content -LiteralPath $SettingsFile -Raw | ConvertFrom-Json -ErrorAction Stop
    $property = $data.PSObject.Properties['startup']
    # An older or incomplete settings file must not silently opt the user in.
    if ($null -eq $property) { return $false }
    if ($property.Value -isnot [bool]) { throw 'Invalid startup preference.' }
    return $property.Value
}
function Set-PublicStartup([bool]$Enabled) {
    # Verify ownership before modifying either registration.
    $null = Get-PublicTask
    $null = Assert-OwnedPublicRun
    if (!$Enabled) {
        Remove-PublicTask
        Remove-PublicRun
        Assert-PublicStartup $false
        return
    }
    try {
        $action = New-ScheduledTaskAction -Execute $watcher
        $trigger = New-ScheduledTaskTrigger -AtLogOn -User $sid
        $options = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -MultipleInstances IgnoreNew
        Register-ScheduledTask -TaskPath '\' -TaskName $taskName -User $sid -RunLevel Limited -Action $action -Trigger $trigger -Settings $options -Force -ErrorAction Stop | Out-Null
        Remove-PublicRun
        Assert-PublicStartup $true
    } catch {
        # If task registration is unavailable, install exactly one owned Run entry.
        $null = Assert-OwnedPublicRun
        Remove-PublicTask
        if (!(Test-Path -LiteralPath $runKey)) { New-Item -Path $runKey -Force | Out-Null }
        New-ItemProperty -LiteralPath $runKey -Name $runName -Value ('"' + $watcher + '"') -PropertyType String -Force -ErrorAction Stop | Out-Null
        Assert-PublicStartup $true
    }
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
    foreach ($name in $files + @('native.json','maintenance.lock','public-edition.marker','install-result.json')) { Assert-PlainPath (Join-Path $publicDir $name) }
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
