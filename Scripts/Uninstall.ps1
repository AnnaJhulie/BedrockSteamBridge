# Remove BedrockSteamBridge's Windows watcher for the current user.
[CmdletBinding()]
param()

$taskName = "BedrockSteamBridge Watcher"
$installDir = Join-Path $env:LOCALAPPDATA "BedrockSteamBridge"

Stop-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
Unregister-ScheduledTask -TaskName $taskName -Confirm:$false -ErrorAction SilentlyContinue
Remove-Item -LiteralPath $installDir -Recurse -Force -ErrorAction SilentlyContinue

Write-Host "BedrockSteamBridge watcher removed."
Write-Host "The Steam Library entry is not removed automatically."
Write-Host "To remove it, open Steam, right-click 'Minecraft for Windows', and choose Manage > Remove non-Steam game from your library."
