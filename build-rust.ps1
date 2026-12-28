$ErrorActionPreference='Stop'
Set-Location $PSScriptRoot
cargo fmt --all
cargo clippy --bins -- -D warnings
cargo test
cargo build --release
$out=New-Item -ItemType Directory -Force dist\OpenAIPresence-Rust
Copy-Item target\release\openai-presence.exe $out -Force
Copy-Item target\release\openai-presence-watcher.exe $out -Force
Copy-Item extension,artwork,README.md,LICENSE,THIRD-PARTY-NOTICES.md,install.ps1,uninstall.ps1 $out -Recurse -Force
Compress-Archive -Path "$out\*" -DestinationPath dist\OpenAIPresence-Rust-Windows.zip -Force
(Get-FileHash dist\OpenAIPresence-Rust-Windows.zip -Algorithm SHA256).Hash | Set-Content dist\SHA256SUMS.txt
