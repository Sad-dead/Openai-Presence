<p align="center">
  <img src="docs/assets/openai-presence-cover.png" alt="OpenAI Presence — ChatGPT and Codex Discord Rich Presence for Windows" width="100%">
</p>

<h1 align="center">OpenAI Presence</h1>

<p align="center">
  Show the ChatGPT or Codex mode you're using on your Discord profile.<br>
  A lightweight, unofficial Windows companion written in Rust.
</p>

<p align="center">
  <a href="https://github.com/Sad-dead/Openai-Presence/releases/latest/download/OpenAIPresence-Windows-Setup.exe"><img alt="Download Windows installer" src="https://img.shields.io/badge/Download-Windows_Setup-246d4b?style=for-the-badge"></a>
  <a href="https://github.com/Sad-dead/Openai-Presence/releases/latest/download/OpenAIPresence-Windows-Portable.zip"><img alt="Download portable ZIP" src="https://img.shields.io/badge/Download-Portable_ZIP-344b78?style=for-the-badge"></a>
</p>

<p align="center">
  <a href="https://github.com/Sad-dead/Openai-Presence/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/Sad-dead/Openai-Presence"></a>
  <a href="https://github.com/Sad-dead/Openai-Presence/actions/workflows/windows.yml"><img alt="Windows CI" src="https://github.com/Sad-dead/Openai-Presence/actions/workflows/windows.yml/badge.svg?branch=main"></a>
  <img alt="Windows 10 or 11 x64" src="https://img.shields.io/badge/Windows-10%20%2F%2011%20x64-2879c2">
  <img alt="Built with Rust" src="https://img.shields.io/badge/Built_with-Rust-b7410e">
  <a href="LICENSE"><img alt="MIT license" src="https://img.shields.io/badge/License-MIT-lightgrey"></a>
</p>

<p align="center">
  <a href="#quick-start">Quick start</a> ·
  <a href="#features">Features</a> ·
  <a href="#privacy">Privacy</a> ·
  <a href="#troubleshooting">Help</a> ·
  <a href="#build-from-source">Build from source</a>
</p>

> **Before you download:** This project is not affiliated with OpenAI or Discord. You need your own two Discord Application IDs for Rich Presence; the public edition does not include shared credentials or preconfigured IDs.

## Features

| Feature | What it does |
| --- | --- |
| Automatic mode switching | Follows the visible ChatGPT/Codex mode selector in the unified Windows desktop app. |
| Live activity | Shows a recognized model, reasoning effort, and typing or processing status when the relevant controls expose reliable signals. |
| Continuous timer | Keeps the session start across mode switches and Discord reconnects while the same engine session remains active. |
| Automatic lifecycle | A small watcher starts the companion alongside ChatGPT and clears activity when the desktop session ends. |
| Lightweight background engine | Rust-based tray engine; Settings is a separate process and can be closed without stopping activity. |
| Personalization | Configure your own Discord applications, descriptions, optional Codex alias, and visibility preferences. |
| Privacy controls | Choose which details you share. The detector does not read your prompt or conversation text. |
| Experimental browser support | Generic activity from supported Chrome and Edge tabs, with desktop detection taking priority. |

### How activity looks

| <img src="artwork/chatgpt.png" width="48" alt=""> ChatGPT | <img src="artwork/codex.png" width="48" alt=""> Codex |
| --- | --- |
| **Chatting with ChatGPT** | **Working on a project** |
| Writing a prompt / Generating a response | Writing a prompt / Working on a task |
| Recognized model and reasoning effort | Recognized model and reasoning effort |
| Elapsed session time · Open ChatGPT | Elapsed session time · Open Codex |

These are examples of the activity fields, not simulated Discord screenshots. Your names, artwork, visibility settings, and the supported desktop controls determine what appears.

## Quick start

**Requirements:** Windows 10 or 11 (x64), the supported ChatGPT desktop application, and a running Discord desktop client with activity sharing enabled.

1. **Install.** Download [Windows Setup](https://github.com/Sad-dead/Openai-Presence/releases/latest/download/OpenAIPresence-Windows-Setup.exe) from the latest release, verify its SHA-256 checksum, and run it under your normal Windows account. You can also [download the portable ZIP](https://github.com/Sad-dead/Openai-Presence/releases/latest/download/OpenAIPresence-Windows-Portable.zip) and extract the entire archive.
2. **Create two Discord applications.** Open the [Discord Developer Portal](https://discord.com/developers/applications) and create applications named **ChatGPT** and **Codex** (or choose your own display names).
3. **Connect them.** Open the ChatGPT desktop app. Double-click the **OpenAI Presence Public** tray icon, then paste each Application ID into its matching Settings field.
4. **Add artwork.** Upload [chatgpt.png](artwork/chatgpt.png) under the ChatGPT application's Rich Presence assets as `chatgpt`, and [codex.png](artwork/codex.png) under Codex as `codex`.
5. **You're ready.** Enable Discord activity sharing and check your profile. Switch between ChatGPT and Codex using the desktop app's mode selector.

**New to Discord Rich Presence?** Follow the [complete installation and configuration guide](docs/SETUP.md) for checksums, portable mode, browser setup, updates, and uninstall instructions.

## Privacy

- Desktop mode detection uses Windows UI Automation events and refreshes visible composer controls. It does not read editor text.
- The browser extension publishes validated generic activity only: no conversation content, titles, URLs, workspace paths, cookies, or authorization data are passed through its protocol.
- Privacy mode suppresses model, effort, alias and elapsed time, and uses generic activity text. A custom description or alias can be public when sharing.
- Settings and application IDs are stored locally in `%LOCALAPPDATA%\OpenAI Presence Public`. No Discord bot token or client secret is required.

For vulnerability reports, see [Security policy](SECURITY.md).

## Troubleshooting

| Problem | What to check |
| --- | --- |
| No activity in Discord | Check the active mode's Application ID, Discord's desktop client and activity-sharing settings, and the status shown in Settings. |
| Image is missing | Upload the corresponding asset under the exact lowercase key, `chatgpt` or `codex`. Discord controls asset propagation and rendering. |
| Model or effort is missing | Keep a supported composer and its model controls visible. Unrecognized labels are intentionally omitted. |
| Activity stops after clicking Quit | Quit stops the engine and suppresses an immediate relaunch for the same ChatGPT process. Reopen ChatGPT to begin a new session. Closing Settings does not stop the engine. |
| App doesn't start at sign-in | Check **Start watcher at sign-in** in Settings and see the [setup guide](docs/SETUP.md#startup-and-updates). |

If you still need help, check the [support guide](SUPPORT.md) or ask in [Discussions](https://github.com/Sad-dead/Openai-Presence/discussions). For reproducible bugs and concrete feature requests, use the [issue forms](https://github.com/Sad-dead/Openai-Presence/issues/new/choose). Include your app and Windows versions, what happened, and redacted diagnostics. Never post your prompts, private paths, IDs, or credentials.

## Build from source

On Windows x64, install stable Rust for the MSVC target, Visual Studio C++ Build Tools with a Windows SDK, and Inno Setup 6. From the repository root:

```powershell
.\build-rust.ps1
```

This checks formatting, lints all targets, tests locked dependencies, builds the binaries, scans the staging files, and packages the installer, portable ZIP and SHA-256 checksums into `dist`. Run `.\packaging\smoke.ps1` in a clean Windows profile for installation, upgrade and removal verification.

## Project

- [Changelog](CHANGELOG.md) · [Releases](https://github.com/Sad-dead/Openai-Presence/releases)
- [Discussions](https://github.com/Sad-dead/Openai-Presence/discussions) · [Support](SUPPORT.md) · [Roadmap](ROADMAP.md) · [Issue forms](https://github.com/Sad-dead/Openai-Presence/issues/new/choose)
- [Contributing](CONTRIBUTING.md) · [Code of conduct](CODE_OF_CONDUCT.md) · [Security policy](SECURITY.md) · [Maintenance and releases](docs/MAINTENANCE.md)
- [MIT license](LICENSE) · [Third-party notices](THIRD-PARTY-NOTICES.md)

OpenAI Presence is an independent, unofficial project. OpenAI, ChatGPT, Codex and Discord are names of their respective owners. No affiliation or endorsement is implied.
