# OpenAI Presence

[![Download for Windows](https://img.shields.io/badge/Download-latest_release-246d4b)](https://github.com/Sad-dead/Openai-Presence/releases/latest)
![Windows x64](https://img.shields.io/badge/Windows-10%20%2F%2011-blue)
![Rust](https://img.shields.io/badge/built_with-Rust-b7410e)
[![MIT license](https://img.shields.io/badge/license-MIT-lightgrey)](LICENSE)
[![Release](https://img.shields.io/github/v/release/Sad-dead/Openai-Presence)](https://github.com/Sad-dead/Openai-Presence/releases)
[![Windows CI](https://github.com/Sad-dead/Openai-Presence/actions/workflows/windows.yml/badge.svg?branch=main)](https://github.com/Sad-dead/Openai-Presence/actions/workflows/windows.yml)

Show ChatGPT or Codex on your Discord profile while using the Windows desktop app. A Rust watcher starts the tray companion when it finds the desktop window. The companion reads the current mode selector, maintains one session timestamp across mode changes, and clears activity when the session ends. Settings opens in a separate process.

## Install the public edition

Use Windows 10 or 11 x64, the supported ChatGPT desktop app and a running Discord desktop client with activity sharing enabled. From the release assets, compare the download with `SHA256SUMS.txt` using `Get-FileHash`. Run the Windows Setup executable under your normal Windows account. These instructions describe the 2.0.1 package.

For the portable distribution, extract the entire ZIP. Run `openai-presence.exe` while ChatGPT is open, or run `install.ps1` to register the watcher, Start shortcut and browser host. Keep the watcher beside the companion. New installs enable sign-in startup. Change it under **Start watcher at sign-in**. Setup uses a per-user logon task where available and a per-user Run entry as fallback.

The public edition installs under `%LOCALAPPDATA%\Programs\OpenAI Presence Public`. Run Setup again to upgrade an existing public installation. Older copies using the shared “OpenAI Presence” directory require a side-by-side installation. Configure the new edition separately.

## Connect Discord

1. Create two applications in the [Discord Developer Portal](https://discord.com/developers/applications). Their display names determine what Discord shows for each mode.
2. Copy each Application ID from General Information into the matching field in Settings. Both fields start empty. Double-click the public tray icon to open Settings.
3. Upload the PNGs from `artwork` under the corresponding applications’ Rich Presence assets, using the keys `chatgpt` and `codex`.
4. Enable Discord activity sharing and open a conversation. The visible mode selector controls which application publishes. Model and effort appear only for recognized composer labels. Stop-generation controls and focused editor change events supply processing and typing signals.

## Privacy and browser support

The desktop detector uses UI Automation events and periodically refreshes the composer controls. It does not read editor text. Privacy mode suppresses model, effort, alias and timestamp. A manually entered alias or description is public when sharing. Per-user settings live in `%LOCALAPPDATA%\OpenAI Presence Public`.

**Experimental browser support** is available for Chrome and Edge. With the public edition installed, use **Load unpacked** on its `extension` directory and refresh ChatGPT. The worker accepts a focused top-level ChatGPT tab. Each native host writes only validated generic activity and browser family to a separate temporary signal; browser model and effort fields are always empty. The browser detector reads no document text, titles or conversation content. Closing the port removes that signal. The engine ignores signals older than nine seconds and prioritizes the desktop window. URLs, titles, conversations, workspace paths, cookies and authorization data are excluded from the protocol.

## Troubleshooting

**Why is Discord blank?** Check the Application ID for the selected mode, Discord’s activity-sharing setting and the running desktop client. Inspect the connection status in Settings. A blank ID keeps that mode local. Discord controls profile rendering and asset propagation.

**Why is the model missing?** The detector omits unrecognized or hidden controls. Check that the composer and mode selector are visible in the supported desktop version.

**What happens when I quit?** Quit stops the engine. The watcher suppresses an immediate relaunch for the same desktop process. Closing Settings only closes the settings window.

## Build and verify

Install stable Rust for the MSVC target, Visual Studio C++ Build Tools with the Windows SDK, and Inno Setup 6. Run `.\build-rust.ps1` at the repository root on Windows x64. It checks formatting, lints all targets, tests the locked dependencies, builds the Rust binaries, scans the staging files, and produces the installer, portable ZIP and checksums in `dist`. Run `.\packaging\smoke.ps1` in a clean Windows profile to compare the packaged payloads and exercise installation and removal.

## Uninstall

Use **Installed apps → OpenAI Presence Public → Uninstall** for Setup installations. Settings are retained by default. The interactive uninstaller offers to remove them. For a script installation, run its `uninstall.ps1`, optionally with `-PurgeSettings`. Remove the unpacked extension from the browser.

This is an unofficial project, independent of OpenAI and Discord. See [MIT license](LICENSE) and [third-party notices](THIRD-PARTY-NOTICES.md).
