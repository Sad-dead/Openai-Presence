# OpenAI Presence

A lightweight, unofficial Windows companion that displays your ChatGPT and Codex activity in Discord using Rich Presence. Built in Rust with an independent headless engine and a graphical settings window that opens only when needed.

![OpenAI Presence artwork](artwork/chatgpt.png)

## Features

- Automatically detect the unified ChatGPT desktop application's current ChatGPT or Codex mode.
- Display the detected model, reasoning effort, typing and processing activity when the application exposes reliable accessibility signals.
- Preserve the elapsed session timer across mode changes and Discord reconnections.
- Launch and stop the companion with the desktop application through a background watcher.
- Run quietly in the Windows notification area; opening and closing Settings does not restart the engine.
- Customize descriptions, Discord artwork, and privacy preferences locally.
- Use Discord's local RPC connection; no Discord bot token or OpenAI API key is required.

## Requirements

- Windows 10 or 11 (x64)
- Discord desktop, signed in with activity sharing enabled
- ChatGPT desktop with the supported ChatGPT/Codex mode selector

The engine is designed for the unified Windows desktop application. Model, effort, and activity labels can change after ChatGPT updates; unsupported or unavailable metadata may be omitted.

## Install

Download the Windows ZIP from this repository's Releases when a release is available, or build it from source using the instructions below. The Windows build workflow also produces a package artifact.

1. Extract the ZIP to a folder.
2. Run `install.ps1` in Windows PowerShell:
   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1
   ```
3. Open ChatGPT and locate OpenAI Presence in the notification area. Choose **Open settings**.
4. Configure your Discord Application IDs and artwork keys. The public edition has no personal Application IDs preconfigured.

The installer registers a per-user watcher through Windows startup. Make sure **OpenAI Presence Watcher** is enabled in Windows Startup Apps if you want it to start at sign-in. No administrator elevation is required for the normal per-user installation.

## Configure Discord

1. Visit the [Discord Developer Portal](https://discord.com/developers/applications).
2. Create two applications, one named ChatGPT and another named Codex, or use names you have permission to use.
3. Copy each **Application ID** from General Information into the corresponding Settings field.
4. In **Rich Presence → Art Assets**, upload the corresponding PNG from `artwork/` or your own permitted artwork.
5. Set the asset keys to match the uploaded names, such as `chatgpt` and `codex`.
6. Save the settings and enable activity sharing in Discord.

Do not use or share bot tokens, client secrets, account passwords, or API keys. Empty Application IDs permit local detection without publishing that product to Discord.

## Optional browser bridge

The repository also includes a Manifest V3 Chrome/Edge extension and native messaging bridge for ChatGPT. The desktop engine is the primary supported integration; browser-only behavior may require additional verification.

After installation, open `chrome://extensions` or `edge://extensions`, enable Developer mode, and load the unpacked extension from `%LOCALAPPDATA%\Programs\OpenAI Presence\extension`.

## Privacy

The companion uses local Windows accessibility signals and reads only the relevant model/effort labels and interaction/processing indicators. The typing state does not require reading the composed text. It is not intended to collect prompts, conversation contents, source code, credentials, or private project paths.

Settings are stored locally at `%LOCALAPPDATA%\OpenAI Presence\settings.json`. Diagnostic logs contain runtime status and activity metadata; review and redact them before sharing. Discord receives the activity fields you enable. You can disable model, effort, typing, processing, and other optional details in Settings.

## Build from source

Install [Rust](https://rust-lang.org/tools/install/) with the stable Windows MSVC toolchain, [Visual Studio Build Tools](https://visualstudio.microsoft.com/downloads/) with Desktop development with C++ and the Windows SDK, and [Git](https://git-scm.com/).

From the repository root:

```powershell
cargo fmt --all -- --check
cargo clippy --locked --bins -- -D warnings
cargo test --locked
cargo build --release --locked
.\build-rust.ps1
```

The build script creates `dist\OpenAIPresence-Rust-Windows.zip` and a SHA-256 checksum. The two main programs are `openai-presence.exe` and `openai-presence-watcher.exe`. The background engine and optional settings mode share an executable but the engine does not launch the graphical interface.

The binaries are unsigned. Download only from a trusted build or compile the source yourself. The automated Windows workflow checks formatting, lints, tests, and compilation; live Discord and desktop accessibility behavior still require manual testing.

## Uninstall

Quit the companion from its tray menu, close the watcher and optional browser extension, and run `uninstall.ps1`. To remove personal settings as well, use `-PurgeSettings`.

## License and attribution

Original project code is licensed under the [MIT License](LICENSE). See [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md) for reference and dependency attribution.

This project is unofficial and is not affiliated with, endorsed by, or sponsored by OpenAI, ChatGPT, Codex, or Discord.
