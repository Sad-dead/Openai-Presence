# Installation and configuration

[Back to OpenAI Presence](../README.md) · [Latest release](https://github.com/Sad-dead/Openai-Presence/releases/latest)

This guide covers the public Windows distribution introduced in v2.0.1.

## 1. Download and verify

You need Windows 10 or 11 x64, a supported version of the ChatGPT desktop application, and Discord's desktop client.

| Release asset | Choose this if… |
| --- | --- |
| [Windows Setup](https://github.com/Sad-dead/Openai-Presence/releases/latest/download/OpenAIPresence-Windows-Setup.exe) | You want a normal installation, Start shortcut and automatic watcher. Recommended for most users. |
| [Portable ZIP](https://github.com/Sad-dead/Openai-Presence/releases/latest/download/OpenAIPresence-Windows-Portable.zip) | You prefer extracting and launching the companion manually, or running the included install script. |
| [SHA256SUMS.txt](https://github.com/Sad-dead/Openai-Presence/releases/latest/download/SHA256SUMS.txt) | You want to verify the integrity of either downloaded package. |

Download only from the project's release page. In PowerShell, navigate to your downloads folder and run the command for the file you downloaded:

```powershell
Get-FileHash .\OpenAIPresence-Windows-Setup.exe -Algorithm SHA256
Get-FileHash .\OpenAIPresence-Windows-Portable.zip -Algorithm SHA256
```

Compare the hash with the corresponding line in `SHA256SUMS.txt` from the same release. If it differs, do not run the file. If Windows displays a security or reputation warning, review the release, checksum and source before deciding whether to proceed. Do not disable your system's security protections.

### Setup (recommended)

Run the installer under your normal Windows account. The public edition installs to:

```text
%LOCALAPPDATA%\Programs\OpenAI Presence Public
```

Open ChatGPT and look for **OpenAI Presence Public** in the system tray near the Windows clock. You may need to open the hidden-icons menu.

### Portable

Extract the entire ZIP into a folder. Keep the companion, watcher, extension, artwork and scripts together. With ChatGPT open, launch `openai-presence.exe`. If you prefer registration of the watcher, Start shortcut and browser native host, run the included `install.ps1`. A manual launch alone does not register startup.

## 2. Create your Discord applications

1. Visit the [Discord Developer Portal](https://discord.com/developers/applications) and sign in.
2. Create a **New Application** named **ChatGPT**. From **General Information**, copy its **Application ID**.
3. Create another application named **Codex** and copy its separate **Application ID**.

The application names are the names Discord can show in your activity. You may choose different display names. These IDs are application identifiers; a Discord bot token, OAuth client secret, or user token is **not required**. Do not enter a token or secret in Settings.

### Upload artwork

Open each application's Rich Presence art assets in the Developer Portal and upload the corresponding project image using these exact asset names:

| Application | File | Asset key |
| --- | --- | --- |
| ChatGPT | [chatgpt.png](../artwork/chatgpt.png) | `chatgpt` |
| Codex | [codex.png](../artwork/codex.png) | `codex` |

You can use your own artwork with the same keys. If the assets do not show immediately, allow Discord time to propagate them. Portal navigation and profile rendering are controlled by Discord and can change.

## 3. Connect OpenAI Presence

1. Launch the ChatGPT desktop app and Discord desktop client.
2. Double-click the OpenAI Presence Public tray icon (or choose **Open settings**).
3. Under **Activity**, paste the first ID into **ChatGPT application ID**, and the second into **Codex application ID**. The fields are blank on a fresh installation.
4. Use Discord's activity privacy settings to enable sharing detected activity.
5. Return to the ChatGPT desktop app. The top-left mode selector determines whether the companion publishes ChatGPT or Codex.

The Settings preview and connection status help diagnose issues. A blank ID keeps that mode local and prevents publishing to Discord. Closing Settings only closes the settings process.

## 4. Choose what you share

The **Visibility** section allows you to choose model, reasoning effort, typing, processing, idle status and elapsed time. Availability depends on the relevant signals being exposed by the supported desktop app.

- **Privacy mode:** Generic activity text, without model, reasoning effort, alias or timer.
- **Descriptions:** Customize ChatGPT and Codex's default activity descriptions.
- **Public Codex alias:** Optional short label; visible to other people when shared. Do not use a private workspace name unless you want to share it.
- **Small asset keys:** Optional Discord art assets belonging to the corresponding application.
- **Stop sharing:** Stops publishing without requiring you to uninstall the companion.

The detector does not read editor text. The project's public settings are stored separately in `%LOCALAPPDATA%\OpenAI Presence Public`.

## 5. Browser support (experimental)

The Windows desktop app provides the richer model and effort detection. Browser support publishes generic activity only and does not read DOM text, conversation titles or messages.

With the public edition installed:

1. Open your browser's extension manager (Chrome or Edge) and enable developer mode.
2. Use **Load unpacked** and choose the installed public edition's `extension` folder.
3. Refresh a ChatGPT tab and keep the native messaging host installed.

The browser worker accepts a focused top-level ChatGPT tab. Each host writes a validated generic activity signal with its browser family; the signal expires after nine seconds and is removed when the native connection closes. The desktop window takes priority. Browser model and effort fields remain empty.

## Startup and updates

New installations enable sign-in startup. Setup uses a per-user logon task where available, with a per-user Run entry as fallback. Change this behavior using **Start watcher at sign-in** in Settings.

The tray's **Quit** command stops the engine without immediately relaunching it for the same ChatGPT process. To resume automatically after Quit, close and reopen the ChatGPT application. Closing the Settings window with X does not stop the background engine.

To update, download and run the latest matching Setup executable again. Settings and startup preferences are preserved on upgrade. Earlier installations using the shared **OpenAI Presence** directory are separate from the public edition; do not copy private settings into the public package.

## Uninstall

- **Setup:** Open Windows **Installed apps**, select **OpenAI Presence Public**, and choose **Uninstall**. Settings are retained unless you choose to remove them.
- **Script installation:** Run `uninstall.ps1`, optionally with `-PurgeSettings` to remove public settings.
- **Manual portable launch:** Quit the companion before removing the extracted folder. If you registered it using the script, use the script uninstaller first.
- Remove the unpacked browser extension from Chrome or Edge if you enabled it.

## Need help?

Check the [troubleshooting table](../README.md#troubleshooting) and [support guide](../SUPPORT.md). Ask setup questions in [Discussions](https://github.com/Sad-dead/Openai-Presence/discussions); for reproducible bugs, search [open issues](https://github.com/Sad-dead/Openai-Presence/issues) and use the [issue forms](https://github.com/Sad-dead/Openai-Presence/issues/new/choose). For security issues, follow the [security policy](../SECURITY.md).
