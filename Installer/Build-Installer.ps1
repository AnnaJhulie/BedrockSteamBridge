[CmdletBinding()]
param(
    [string]$InnoSetupPath = "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe"
)

$ErrorActionPreference = "Stop"
$projectRoot = Split-Path -Parent $PSScriptRoot
$issFile = Join-Path $PSScriptRoot "BedrockSteamBridge.iss"
$outputDir = Join-Path $projectRoot "Output"

if (-not (Test-Path -LiteralPath $InnoSetupPath)) {
    $alternates = @(
        "$env:ProgramFiles\Inno Setup 6\ISCC.exe",
        "$env:ProgramFiles\Inno Setup 7\ISCC.exe",
        "${env:ProgramFiles(x86)}\Inno Setup 7\ISCC.exe"
    )
    $found = $alternates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
    if ($found) { $InnoSetupPath = $found }
    else {
        throw "Inno Setup compiler (ISCC.exe) was not found. Install Inno Setup 6 or 7, then run this script again."
    }
}

New-Item -ItemType Directory -Path $outputDir -Force | Out-Null
& $InnoSetupPath $issFile
if ($LASTEXITCODE -ne 0) { throw "Inno Setup compilation failed with exit code $LASTEXITCODE." }

Write-Host "Installer build completed:"
Get-ChildItem -LiteralPath $outputDir -Filter "BedrockSteamBridge-Setup-*.exe"
