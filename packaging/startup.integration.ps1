$ErrorActionPreference = 'Stop'
if ($env:GITHUB_ACTIONS -ne 'true') { throw 'This real registration test is restricted to an isolated GitHub Actions runner.' }
. "$PSScriptRoot\..\maintenance.ps1"
# Use unique owned entries; never modify the normal application registration.
$nonce = [guid]::NewGuid().ToString('N')
$taskName = "OpenAI Presence CI $nonce"
$runName = "OpenAI Presence CI $nonce"
$watcher = Join-Path $env:SystemRoot 'System32\whoami.exe'
try {
    Set-PublicStartup $true
    Assert-PublicStartup $true
    Write-Output "Real startup registration: task=$($null -ne (Get-PublicTask)) run=$($null -ne (Get-PublicRunValue))"
    Set-PublicStartup $false
    Assert-PublicStartup $false
    Write-Output 'Real startup removal passed.'
} finally {
    Set-PublicStartup $false
}
