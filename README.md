# BedrockSteamBridge

BedrockSteamBridge connects **Minecraft for Windows (Bedrock Edition)** from the Microsoft Store / Xbox app to the Steam Library as a non-Steam shortcut.

## Features

- Add a **Minecraft for Windows** entry to the Steam Library.
- Launch Minecraft through Steam.
- Keep the PowerShell launcher alive while Minecraft is running so Steam can track playtime.
- Close the Minecraft session when Steam stops the launcher, using an independent Windows Task Scheduler watcher.
- Back up Steam's `shortcuts.vdf` before changing it.
- Update an existing BedrockSteamBridge entry instead of creating a duplicate.

> **Project status:** Experimental. The launcher and watcher have been tested on the original developer's Windows PC. The automated Steam shortcut writer and installer still need testing on additional Windows/Steam configurations.

## Requirements

- Windows 10 or Windows 11.
- Minecraft for Windows installed through Microsoft Store or the Xbox app.
- Steam for Windows, signed in at least once.
- Windows PowerShell 5.1.
- Permission to create a scheduled task for the current Windows user.
- Steam must be fully closed during the shortcut configuration step.

## Recommended installation (Setup EXE)

1. Download `BedrockSteamBridge-Setup-0.2.0.exe` from the project's GitHub Releases page.
2. Run the installer.
3. When the setup console asks, save your work and exit Steam completely (Steam menu > Exit; also check the system tray).
4. Press Enter in the setup console after Steam has closed.
5. If more than one Steam profile is detected and no recent profile can be identified, choose the profile that should receive the shortcut.
6. Reopen Steam. Find **Minecraft for Windows** in your Library and launch it.

The installer is per-user and does not require administrator privileges. It installs the project files under `%LOCALAPPDATA%\Programs\BedrockSteamBridge` and installs the watcher under `%LOCALAPPDATA%\BedrockSteamBridge`.

### What the installer changes

- Creates or updates the Windows scheduled task **BedrockSteamBridge Watcher** for the current Windows user.
- Adds or updates one non-Steam shortcut in the selected Steam profile.
- Creates a timestamped backup beside `shortcuts.vdf` before replacing that file.
- Does not modify Minecraft files, worlds, Microsoft accounts, or Steam game installations.

If Steam is open, the shortcut helper waits for you to exit Steam. It does not terminate Steam automatically.

## Build the installer from source

The repository contains an Inno Setup script. To compile the EXE:

1. Install Inno Setup 6 or 7 on a Windows computer.
2. Open PowerShell in the repository folder.
3. Run:

   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File .\Installer\Build-Installer.ps1
   ```

4. The installer will be created in the `Output` folder.

The repository does not include a precompiled EXE. The GitHub Actions workflow also builds the installer on Windows for pushes, pull requests, and manual runs; download the generated artifact from the workflow run. A release maintainer must still review and publish the resulting installer to GitHub Releases.

## Manual installation (without the EXE)

1. Download or clone this repository.
2. Extract the folder to a permanent location.
3. Close Steam completely.
4. Open PowerShell in the extracted folder and run:

   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File .\Scripts\Install.ps1
   ```

5. Follow the on-screen Steam profile / close-Steam prompts.
6. Reopen Steam and launch **Minecraft for Windows** from the Library.

## How it works

Steam tracks the PowerShell launcher process, not the Minecraft process directly. `Start-MinecraftSteam.ps1` launches the Microsoft Store application through its AppsFolder application ID and waits for `Minecraft.Windows` to exit.

A separate watcher, started by Windows Task Scheduler at user logon, monitors a session file under `%LOCALAPPDATA%\BedrockSteamBridge`. If Steam terminates the launcher while Minecraft is still running, the watcher closes the Minecraft process associated with that session. If Minecraft closes normally, the launcher exits and Steam stops tracking playtime.

`Add-SteamShortcut.ps1` writes the non-Steam entry to the selected Steam profile's binary `shortcuts.vdf`. Steam must be closed because it can overwrite this file while running. The helper writes a temporary file, verifies that it can be parsed, creates a backup of the original, and then replaces it.

## Uninstall

Run:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Scripts\Uninstall.ps1
```

This removes the scheduled watcher and its runtime directory. It intentionally leaves the Steam Library shortcut in place so the user can remove it manually:

1. Open Steam.
2. Right-click **Minecraft for Windows**.
3. Choose **Manage > Remove non-Steam game from your library**.

The timestamped `shortcuts.vdf` backup is not deleted by the uninstaller.

## Limitations and safety notes

- Close Minecraft before launching it through Steam. The launcher refuses to start a Steam session if Minecraft is already running.
- Using Steam's **Stop** button force-closes the Minecraft process. Save your world before stopping the game through Steam.
- Microsoft may change the package name, application ID, or process name in future updates.
- The watcher depends on Windows Task Scheduler and the signed-in Windows user session.
- The Steam shortcut helper supports common binary VDF field types. If it encounters an unsupported field type or an invalid file, it stops without replacing the original.
- The installer and shortcut helper have not yet been tested across a range of Windows versions, Steam account layouts, or existing `shortcuts.vdf` variants.
- This project is not affiliated with, endorsed by, or maintained by Microsoft, Mojang, or Valve.
- The scripts do not access Microsoft accounts, passwords, Minecraft worlds, or personal files.

## Contributing

Compatibility reports, improvements, and bug fixes are welcome. When opening an issue, include your Windows version, Steam installation type, and Minecraft version. Do not attach account credentials or personal data.

## License

MIT. See `LICENSE`.
