# BedrockSteamBridge - Steam launcher
# Keeps this PowerShell process alive while Minecraft Bedrock is running.
$ErrorActionPreference = "Stop"

$packageFamily = "Microsoft.MinecraftUWP_8wekyb3d8bbwe"
$appId = "Microsoft.MinecraftUWP_8wekyb3d8bbwe!Game"
$processName = "Minecraft.Windows"
$stateDir = Join-Path $env:LOCALAPPDATA "BedrockSteamBridge"
$stateFile = Join-Path $stateDir "session.json"

New-Item -ItemType Directory -Path $stateDir -Force | Out-Null

# Avoid attaching Steam to a Minecraft session that was opened outside Steam.
$alreadyRunning = Get-Process -Name $processName -ErrorAction SilentlyContinue
if ($alreadyRunning) {
    Write-Host "Minecraft Bedrock is already running. Close it, then launch it from Steam."
    exit 1
}

$launcher = Get-Process -Id $PID
$session = [ordered]@{
    LauncherPid = $PID
    LauncherStartUtcTicks = $launcher.StartTime.ToUniversalTime().Ticks
    GamePid = $null
    CreatedUtc = [DateTime]::UtcNow.ToString("o")
}
$session | ConvertTo-Json | Set-Content -LiteralPath $stateFile -Encoding UTF8

try {
    Start-Process -FilePath "explorer.exe" -ArgumentList "shell:AppsFolder\$appId"

    $game = $null
    for ($i = 0; $i -lt 90 -and -not $game; $i++) {
        Start-Sleep -Seconds 1
        $game = Get-Process -Name $processName -ErrorAction SilentlyContinue |
            Select-Object -First 1
    }

    if (-not $game) {
        throw "Minecraft did not start within 90 seconds."
    }

    $session.GamePid = $game.Id
    $session | ConvertTo-Json | Set-Content -LiteralPath $stateFile -Encoding UTF8

    # Steam tracks this PowerShell process until Minecraft exits.
    Wait-Process -Id $game.Id
}
finally {
    # Normal game exit: remove the session marker.
    # If Steam forcibly terminates this script, finally may not run;
    # the independent watcher handles that case.
    Remove-Item -LiteralPath $stateFile -Force -ErrorAction SilentlyContinue
}
