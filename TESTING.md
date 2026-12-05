# Windows compatibility test plan

Do not use a real Steam profile as the first parser test. Start with a disposable Windows user profile or a backup copy of `shortcuts.vdf`.

## Before testing

- Record the Windows edition/build (`winver`).
- Record the Minecraft for Windows version.
- Record the Steam client version.
- Confirm Minecraft opens normally from the Start menu.
- Back up the entire Steam `userdata` folder.

## Installer checks

- Run `BedrockSteamBridge-Setup-0.2.0.exe` as a standard user.
- Confirm the installer does not request administrator access.
- Confirm it waits for Steam to exit instead of terminating Steam.
- Confirm it selects the most-recent Steam profile, or asks when the active profile cannot be identified.
- Confirm a timestamped `shortcuts.vdf` backup is created.
- Confirm the Steam entry is named `Minecraft for Windows`.
- Run the installer a second time and confirm it updates the existing entry rather than creating a duplicate.
- Confirm the scheduled task `BedrockSteamBridge Watcher` exists and starts.

## Runtime checks

- Start Minecraft from the new Steam Library entry.
- Confirm Steam playtime increases while Minecraft is open.
- Close Minecraft normally and confirm Steam stops counting.
- Start Minecraft again, then use Steam's Stop button after saving the world.
- Confirm Minecraft closes and the Steam session ends.
- Confirm launching while Minecraft is already open is rejected with a clear message.

## Uninstall checks

- Run the uninstaller.
- Confirm the scheduled task and runtime watcher folder are removed.
- Confirm the Steam shortcut remains until the user removes it manually.
- Confirm the timestamped Steam backup remains available.

## Required compatibility matrix

At minimum, test on:
- Windows 10 + Steam stable.
- Windows 11 + Steam stable.
- A Steam profile with no existing non-Steam shortcuts.
- A Steam profile with many existing non-Steam shortcuts and tags.
- A Windows account with multiple Steam profiles.
- An existing Steam `shortcuts.vdf` containing the common binary VDF field types.

Record failures and keep the original `shortcuts.vdf` backup. Do not report compatibility for a configuration until all relevant checks pass.
