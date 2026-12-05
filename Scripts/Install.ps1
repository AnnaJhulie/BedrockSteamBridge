# Install BedrockSteamBridge for the current Windows user.
# Windows PowerShell 5.1 is supported. The tested launcher and watcher are kept unchanged.
[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"
$installDir = Join-Path $env:LOCALAPPDATA "BedrockSteamBridge"
$watcherSource = Join-Path $PSScriptRoot "Watch-MinecraftSteam.ps1"
$watcherTarget = Join-Path $installDir "Watch-MinecraftSteam.ps1"
$steamHelper = Join-Path $PSScriptRoot "Add-SteamShortcut.ps1"
$taskName = "BedrockSteamBridge Watcher"
$powerShell = Join-Path $env:SystemRoot "System32\WindowsPowerShell\v1.0\powershell.exe"

try {
    if (-not (Test-Path -LiteralPath $watcherSource)) { throw "Watcher script is missing: $watcherSource" }
    if (-not (Test-Path -LiteralPath $steamHelper)) { throw "Steam setup script is missing: $steamHelper" }

    New-Item -ItemType Directory -Path $installDir -Force | Out-Null
    Copy-Item -LiteralPath $watcherSource -Destination $watcherTarget -Force

    $arguments = "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$watcherTarget`""
    $action = New-ScheduledTaskAction -Execute $powerShell -Argument $arguments
    $trigger = New-ScheduledTaskTrigger -AtLogOn -User $env:USERNAME
    $settings = New-ScheduledTaskSettingsSet -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew
    Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -Settings $settings -Description "Independent watcher for BedrockSteamBridge" -Force | Out-Null
    Start-ScheduledTask -TaskName $taskName

    # This step asks the user to close Steam, backs up shortcuts.vdf, and adds
    # the non-Steam entry. The helper never edits the file while Steam is open.
    & $powerShell -NoProfile -ExecutionPolicy Bypass -File $steamHelper
    if ($LASTEXITCODE -ne 0) { throw "Steam shortcut configuration failed (exit code $LASTEXITCODE)." }

    Write-Host ""
    Write-Host "BedrockSteamBridge installation completed."
    Write-Host "Reopen Steam and launch 'Minecraft for Windows' from your Library."
}
catch {
    Write-Host ("Installation failed: " + $_.Exception.Message)
    # Avoid leaving a background task behind when setup did not complete.
    Stop-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
    Unregister-ScheduledTask -TaskName $taskName -Confirm:$false -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $watcherTarget -Force -ErrorAction SilentlyContinue
    exit 1
}
