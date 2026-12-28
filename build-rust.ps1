param([switch]$PackageOnly)
$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $PSScriptRoot
. "$PSScriptRoot\maintenance.ps1"
function Invoke-Checked($command, [string[]]$arguments) {
    & $command @arguments
    if ($LASTEXITCODE -ne 0) { throw "$command failed ($LASTEXITCODE)" }
}
if (!$PackageOnly) {
    Invoke-Checked cargo @('fmt','--all','--','--check')
    Invoke-Checked cargo @('clippy','--locked','--all-targets','--','-D','warnings')
    Invoke-Checked cargo @('test','--locked')
}
$env:CARGO_ENCODED_RUSTFLAGS = "--remap-path-prefix=$env:USERPROFILE=/build" + [char]31 + '-Clink-arg=/PDBALTPATH:%_PDB%'
if (!$PSScriptRoot.StartsWith($env:USERPROFILE,[StringComparison]::OrdinalIgnoreCase)) {
    $env:CARGO_ENCODED_RUSTFLAGS += [char]31 + "--remap-path-prefix=$PSScriptRoot=/src"
}
Invoke-Checked cargo @('build','--locked','--release')
$metadata = cargo metadata --locked --format-version 1 --no-deps | ConvertFrom-Json
if ($LASTEXITCODE) { throw 'Cargo metadata failed.' }
$version = $metadata.packages[0].version
$out = (New-Item -ItemType Directory -Path (Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid()))).FullName
foreach ($file in $files) {
    $source = Join-Path $PSScriptRoot $file
    if ($file.EndsWith('.exe')) { $source = Join-Path $metadata.target_directory "release\$file" }
    $dest = Join-Path $out $file
    [IO.Directory]::CreateDirectory((Split-Path $dest)) | Out-Null
    Copy-Item -LiteralPath $source -Destination $dest
}
& "$PSScriptRoot\packaging\scan.ps1" $out
$dist = [IO.Directory]::CreateDirectory((Join-Path $PSScriptRoot 'dist')).FullName
$compiler = @((Get-Command ISCC.exe -ErrorAction SilentlyContinue).Source,
    (Join-Path ${env:ProgramFiles(x86)} 'Inno Setup 6\ISCC.exe'),
    (Join-Path $env:LOCALAPPDATA 'Programs\Inno Setup 6\ISCC.exe')) | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
if (!$compiler) { throw 'Install Inno Setup 6 to build Setup.exe.' }
Invoke-Checked $compiler @('/Qp',"/DVersion=$version","/DPayload=$out",(Join-Path $PSScriptRoot 'packaging\setup.iss'))
$zip = Join-Path $dist 'OpenAIPresence-Windows-Portable.zip'
Compress-Archive -Path "$out\*" -DestinationPath $zip -Force
$lines = foreach ($name in 'OpenAIPresence-Windows-Setup.exe','OpenAIPresence-Windows-Portable.zip') {
    (Get-FileHash (Join-Path $dist $name) -Algorithm SHA256).Hash.ToLowerInvariant() + '  ' + $name
}
[IO.File]::WriteAllLines((Join-Path $dist 'SHA256SUMS.txt'),[string[]]$lines,[Text.UTF8Encoding]::new($false))
foreach ($file in $files) { [IO.File]::Delete((Join-Path $out $file)) }
foreach ($sub in 'extension','artwork') { [IO.Directory]::Delete((Join-Path $out $sub)) }
[IO.Directory]::Delete($out)
