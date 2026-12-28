param([Parameter(Mandatory)][string]$Directory)
$ErrorActionPreference = 'Stop'
$deny = @($env:USERPROFILE, ($env:USERPROFILE -replace '\\','/'))
if ($env:PRESENCE_SCAN_IDENTIFIERS) { $deny += $env:PRESENCE_SCAN_IDENTIFIERS -split ',' }
foreach ($file in Get-ChildItem -LiteralPath $Directory -File -Recurse) {
    $bytes = [IO.File]::ReadAllBytes($file.FullName)
    $latin = [Text.Encoding]::GetEncoding(28591).GetString($bytes)
    foreach ($needle in $deny) {
        if (!$needle) { continue }
        foreach ($encoding in [Text.Encoding]::UTF8,[Text.Encoding]::Unicode) {
            $pattern = [Text.Encoding]::GetEncoding(28591).GetString($encoding.GetBytes($needle))
            if ($latin.IndexOf($pattern,[StringComparison]::OrdinalIgnoreCase) -ge 0) { throw "Private identifier in $($file.Name)" }
        }
    }
    if ($latin -match '(?:gh[pousr]_[A-Za-z0-9]{32,}|-----BEGIN [A-Z ]*PRIVATE KEY-----|mfa\.[A-Za-z0-9_-]{50,})') { throw "Credential pattern in $($file.Name)" }
}
Write-Host 'Payload privacy scan passed.'
