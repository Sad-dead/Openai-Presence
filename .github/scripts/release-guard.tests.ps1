$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'release-guard.ps1')

function Assert-Throws([scriptblock]$Operation, [string]$Pattern) {
    try { & $Operation | Out-Null } catch {
        if ($_.Exception.Message -like "*$Pattern*") { return }
        throw
    }
    throw "Expected failure: $Pattern"
}

$root = Join-Path ([IO.Path]::GetTempPath()) ("presence-release-test-" + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $root | Out-Null
$names = @(Get-PayloadNames)
foreach ($name in $names) { Set-Content -LiteralPath (Join-Path $root $name) -Value $name -NoNewline }
$checksums = @($names | ForEach-Object { "{0}  {1}" -f (Get-FileHash -LiteralPath (Join-Path $root $_)).Hash.ToLowerInvariant(), $_ })
$checksumPath = Join-Path $root 'SHA256SUMS.txt'
Set-Content -LiteralPath $checksumPath -Value $checksums
Assert-ReleasePayload $root

# Reject corruption, missing/duplicated checksums, and unexpected filenames.
Set-Content -LiteralPath (Join-Path $root $names[0]) -Value 'corrupted' -NoNewline
Assert-Throws { Assert-ReleasePayload $root } 'Checksum mismatch'
Set-Content -LiteralPath (Join-Path $root $names[0]) -Value $names[0] -NoNewline
Set-Content -LiteralPath $checksumPath -Value @($checksums[0], $checksums[0])
Assert-Throws { Assert-ReleasePayload $root } 'Unexpected or duplicate'
Set-Content -LiteralPath $checksumPath -Value @($checksums[0], $checksums[1].Replace($names[1], '..\outside.zip'))
Assert-Throws { Assert-ReleasePayload $root } 'Invalid checksum entry'
Set-Content -LiteralPath $checksumPath -Value @($checksums[0])
Assert-Throws { Assert-ReleasePayload $root } 'Unexpected number'
Set-Content -LiteralPath $checksumPath -Value $checksums
Assert-ReleasePayload $root

if ((Get-ReleaseDecision $true '' 'commit') -ne 'existing') { throw 'Existing releases should not need a new approval.' }
if ((Get-ReleaseDecision $false 'commit' 'commit') -ne 'publish') { throw 'Approved new release must be publishable.' }
Assert-Throws { Get-ReleaseDecision $false '' 'commit' } 'Manual Windows and Discord verification'
Assert-Throws { Get-ReleaseDecision $false 'other' 'commit' } 'Manual Windows and Discord verification'

$release = [pscustomobject]@{
    tag_name = 'v2.0.1'
    draft = $false
    prerelease = $false
    assets = @((@($names) + 'SHA256SUMS.txt') | ForEach-Object {
        [pscustomobject]@{ name = $_; state = 'uploaded'; size = 1 }
    })
}
Assert-ExistingRelease $release 'v2.0.1'
Assert-Throws { Assert-ExistingRelease $release 'v2.0.2' } 'exact tag'
$release.draft = $true
Assert-Throws { Assert-ExistingRelease $release 'v2.0.1' } 'published stable'
$release.draft = $false
$release.assets = @($release.assets | Where-Object { $_.name -ne 'SHA256SUMS.txt' })
Assert-Throws { Assert-ExistingRelease $release 'v2.0.1' } 'missing a complete asset'

# Only delete known test files and the unique test directory created above.
foreach ($name in (@($names) + 'SHA256SUMS.txt')) { Remove-Item -LiteralPath (Join-Path $root $name) }
Remove-Item -LiteralPath $root
Write-Host 'Release guard tests passed (payload integrity, exact tag, approval, existing-release handling).'
