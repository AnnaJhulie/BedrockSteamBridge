# BedrockSteamBridge - independent watcher
# Run at Windows logon from Task Scheduler, not as a child of Steam.
$ErrorActionPreference = "SilentlyContinue"
$stateDir = Join-Path $env:LOCALAPPDATA "BedrockSteamBridge"
$stateFile = Join-Path $stateDir "session.json"

while ($true) {
    if (Test-Path -LiteralPath $stateFile) {
        try {
            $session = Get-Content -LiteralPath $stateFile -Raw | ConvertFrom-Json
            $launcherPid = [int]$session.LauncherPid
            $launcherTicks = [long]$session.LauncherStartUtcTicks
            $gamePid = if ($session.GamePid) { [int]$session.GamePid } else { 0 }

            $launcher = Get-Process -Id $launcherPid -ErrorAction SilentlyContinue
            $launcherIsSame = $false

            if ($launcher) {
                $launcherTicksNow = $launcher.StartTime.ToUniversalTime().Ticks
                $launcherIsSame = ($launcherTicksNow -eq $launcherTicks)
            }

            if (-not $launcherIsSame) {
                if ($gamePid -gt 0) {
                    $game = Get-Process -Id $gamePid -ErrorAction SilentlyContinue
                    if ($game -and $game.ProcessName -eq "Minecraft.Windows") {
                        Stop-Process -Id $gamePid -Force -ErrorAction SilentlyContinue
                    }
                }
                Remove-Item -LiteralPath $stateFile -Force -ErrorAction SilentlyContinue
            }
        }
        catch {
            # Ignore a short write/read race; retry on the next pass.
        }
    }

    Start-Sleep -Seconds 1
}
