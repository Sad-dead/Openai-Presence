param(
    [ValidateSet('Functions', 'Inspect', 'Publish')]
    [string]$Mode = 'Functions',
    [string]$Directory
)
$ErrorActionPreference = 'Stop'

function Get-PayloadNames {
    @('OpenAIPresence-Windows-Setup.exe', 'OpenAIPresence-Windows-Portable.zip')
}

function Assert-ReleasePayload([string]$Path) {
    $expected = @(Get-PayloadNames)
    $checksumFile = Join-Path $Path 'SHA256SUMS.txt'
    $lines = @(Get-Content -LiteralPath $checksumFile | Where-Object { $_.Trim() })
    if ($lines.Count -ne $expected.Count) { throw 'Unexpected number of checksum entries.' }
    $seen = @()
    foreach ($line in $lines) {
        if ($line -cnotmatch '^([a-fA-F0-9]{64})  ([^/\\]+)$') { throw 'Invalid checksum entry.' }
        $hash = $Matches[1]
        $file = $Matches[2]
        if ($file -cnotin $expected -or $file -cin $seen) { throw 'Unexpected or duplicate checksum filename.' }
        $seen += $file
        $payload = Join-Path $Path $file
        if (-not (Test-Path -LiteralPath $payload -PathType Leaf)) { throw "Missing payload: $file" }
        if ((Get-FileHash -LiteralPath $payload -Algorithm SHA256).Hash -ine $hash) {
            throw "Checksum mismatch: $file"
        }
    }
}

function Get-ReleaseDecision([bool]$Exists, [string]$ApprovedSha, [string]$CommitSha) {
    if ($Exists) { return 'existing' }
    if (-not $CommitSha -or $ApprovedSha -cne $CommitSha) {
        throw 'Manual Windows and Discord verification required for this commit. Set RELEASE_VERIFIED_SHA only after verification.'
    }
    return 'publish'
}

function Assert-ExistingRelease($Release, [string]$Tag) {
    if ($Release.tag_name -cne $Tag -or $Release.draft -or $Release.prerelease) {
        throw 'Existing release is not a published stable release for this exact tag; inspect it manually.'
    }
    foreach ($name in (@(Get-PayloadNames) + 'SHA256SUMS.txt')) {
        $matchesForName = @($Release.assets | Where-Object { $_.name -ceq $name })
        if ($matchesForName.Count -ne 1 -or $matchesForName[0].state -cne 'uploaded' -or $matchesForName[0].size -le 0) {
            throw "Existing release is missing a complete asset: $name"
        }
    }
}

function Get-ExistingRelease {
    $tag = [Uri]::EscapeDataString($env:GITHUB_REF_NAME)
    $response = Invoke-WebRequest -Uri "$env:GITHUB_API_URL/repos/$env:GITHUB_REPOSITORY/releases/tags/$tag" -Headers @{
        Authorization = "Bearer $env:GH_TOKEN"
        Accept = 'application/vnd.github+json'
    } -SkipHttpErrorCheck -TimeoutSec 30
    if ($response.StatusCode -eq 404) { return $null }
    if ($response.StatusCode -ne 200) { throw "Release lookup failed (HTTP $($response.StatusCode)); no publication attempted." }
    return ($response.Content | ConvertFrom-Json)
}

function Assert-Tag {
    if ($env:GITHUB_REF_TYPE -cne 'tag' -or $env:GITHUB_REF_NAME -cnotmatch '^v[0-9]') {
        throw 'Select a version tag when running Tagged release.'
    }
    $head = git rev-parse HEAD
    if ($LASTEXITCODE -ne 0 -or $head -cne $env:GITHUB_SHA) { throw 'Wrong checkout commit.' }
    $tagCommit = git rev-parse "refs/tags/$($env:GITHUB_REF_NAME)^{commit}"
    if ($LASTEXITCODE -ne 0 -or $tagCommit -cne $env:GITHUB_SHA) { throw 'Tag does not resolve to the event commit.' }
}

function Verify-PublishedRelease($Release) {
    Assert-ExistingRelease $Release $env:GITHUB_REF_NAME
    $names = @(Get-PayloadNames) + 'SHA256SUMS.txt'
    $scratch = Join-Path $env:RUNNER_TEMP ("published-release-" + [Guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $scratch | Out-Null
    $downloadArgs = @('release', 'download', $env:GITHUB_REF_NAME, '--repo', $env:GITHUB_REPOSITORY, '--dir', $scratch)
    foreach ($name in $names) { $downloadArgs += @('--pattern', $name) }
    & gh @downloadArgs
    if ($LASTEXITCODE -ne 0) { throw 'Could not download the existing release for verification.' }
    Assert-ReleasePayload $scratch
    foreach ($name in $names) {
        $asset = $Release.assets | Where-Object { $_.name -ceq $name }
        $path = Join-Path $scratch $name
        if ((Get-Item -LiteralPath $path).Length -ne $asset.size) { throw "Asset size mismatch: $name" }
        if ($asset.digest) {
            $actual = 'sha256:' + (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()
            if ($actual -ine $asset.digest) { throw "Published digest mismatch: $name" }
        }
    }
    Write-Host 'Existing release verified. Its assets and tag were left unchanged.'
}

if ($Mode -eq 'Functions') { return }
Assert-Tag
$existing = Get-ExistingRelease
$decision = Get-ReleaseDecision ($null -ne $existing) $env:VERIFIED_SHA $env:GITHUB_SHA
if ($decision -eq 'existing') {
    Verify-PublishedRelease $existing
    if ($Mode -eq 'Inspect') { 'publish=false' >> $env:GITHUB_OUTPUT }
    return
}
if ($Mode -eq 'Inspect') {
    'publish=true' >> $env:GITHUB_OUTPUT
    return
}

if (-not $Directory) { throw 'Missing verified artifact directory.' }
Assert-ReleasePayload $Directory
$files = @((Get-PayloadNames) + 'SHA256SUMS.txt' | ForEach-Object { Join-Path $Directory $_ })
& gh release create $env:GITHUB_REF_NAME --verify-tag --repo $env:GITHUB_REPOSITORY --generate-notes @files
if ($LASTEXITCODE -ne 0) {
    # A concurrently created release is acceptable only if its exact published payload verifies.
    $existing = Get-ExistingRelease
    if ($null -eq $existing) { throw 'Release creation failed; no replacement attempted.' }
    Verify-PublishedRelease $existing
}
