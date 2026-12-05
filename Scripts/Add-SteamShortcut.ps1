[CmdletBinding()]
param([switch]$Remove)

$ErrorActionPreference = "Stop"
$AppName = "Minecraft for Windows (BedrockSteamBridge)"
$LauncherName = "Start-MinecraftSteam.ps1"

function Get-SteamInstallPath {
    $candidates = @()
    foreach ($key in @("HKCU:\Software\Valve\Steam","HKLM:\SOFTWARE\WOW6432Node\Valve\Steam","HKLM:\SOFTWARE\Valve\Steam")) {
        try {
            $item = Get-ItemProperty -LiteralPath $key -ErrorAction Stop
            $path = if ($item.SteamPath) { $item.SteamPath } else { $item.InstallPath }
            if ($path) { $candidates += ($path -replace '/', '\') }
        } catch {}
    }
    if (${env:ProgramFiles(x86)}) { $candidates += (Join-Path ${env:ProgramFiles(x86)} "Steam") }
    if ($env:ProgramFiles) { $candidates += (Join-Path $env:ProgramFiles "Steam") }
    foreach ($path in ($candidates | Select-Object -Unique)) {
        if (Test-Path -LiteralPath (Join-Path $path "userdata")) { return (Get-Item -LiteralPath $path).FullName }
    }
    throw "Steam was not found. Install Steam and sign in once, then run this installer again."
}

function Get-SteamAccountFolder([string]$SteamPath) {
    $folders = @(Get-ChildItem -LiteralPath (Join-Path $SteamPath "userdata") -Directory | Where-Object { $_.Name -match '^\d+$' })
    if ($folders.Count -eq 0) { throw "No Steam profile was found. Sign in to Steam once, then retry." }
    if ($folders.Count -eq 1) { return $folders[0].FullName }

    $loginFile = Join-Path $SteamPath "config\loginusers.vdf"
    if (Test-Path -LiteralPath $loginFile) {
        $content = Get-Content -LiteralPath $loginFile -Raw
        foreach ($match in [regex]::Matches($content, '(?s)"(?<id>\d{17})"\s*\{(?<body>[^{}]*)\}')) {
            if ($match.Groups["body"].Value -match '"MostRecent"\s+"1"') {
                try {
                    $id = [uint32]([uint64]$match.Groups["id"].Value - [uint64]76561197960265728)
                    $found = $folders | Where-Object { $_.Name -eq "$id" } | Select-Object -First 1
                    if ($found) { return $found.FullName }
                } catch {}
            }
        }
    }

    Write-Host "Multiple Steam profiles were found. Select the account for this shortcut:"
    for ($i=0; $i -lt $folders.Count; $i++) { Write-Host ("[{0}] Profile {1}" -f ($i+1),$folders[$i].Name) }
    do {
        $answer = Read-Host "Profile number"
        $n = 0
        $valid = [int]::TryParse($answer,[ref]$n) -and $n -ge 1 -and $n -le $folders.Count
        if (-not $valid) { Write-Host "Invalid selection." }
    } until ($valid)
    return $folders[$n-1].FullName
}

function Read-ZString([byte[]]$Data, $Cursor) {
    $start = [int]$Cursor.Value
    while ($Cursor.Value -lt $Data.Length -and $Data[$Cursor.Value] -ne 0) { $Cursor.Value++ }
    if ($Cursor.Value -ge $Data.Length) { throw "Invalid shortcuts.vdf: unterminated string." }
    $count = [int]$Cursor.Value - $start
    $result = [Text.Encoding]::UTF8.GetString($Data,$start,$count)
    $Cursor.Value++
    return $result
}
function Read-Bytes([byte[]]$Data, $Cursor, [int]$Count) {
    if ($Cursor.Value + $Count -gt $Data.Length) { throw "Invalid shortcuts.vdf: unexpected end of file." }
    $result = New-Object byte[] $Count
    [Array]::Copy($Data,[int]$Cursor.Value,$result,0,$Count)
    $Cursor.Value += $Count
    return ,$result
}
function Read-VdfObject([byte[]]$Data, $Cursor) {
    $obj = [ordered]@{}
    while ($Cursor.Value -lt $Data.Length) {
        $type = [int]$Data[$Cursor.Value]
        $Cursor.Value++
        if ($type -eq 8) { return ,$obj }
        $key = Read-ZString $Data $Cursor
        switch ($type) {
            0 { $value = Read-VdfObject $Data $Cursor }
            1 { $value = Read-ZString $Data $Cursor }
            2 { $bytes = Read-Bytes $Data $Cursor 4; $value = [BitConverter]::ToInt32($bytes,0) }
            3 { $value = [pscustomobject]@{ VdfType=3; Bytes=(Read-Bytes $Data $Cursor 4) } }
            # Steam stores pointer values as 64-bit values in its client VDF files.
            4 { $value = [pscustomobject]@{ VdfType=4; Bytes=(Read-Bytes $Data $Cursor 8) } }
            5 {
                # Steam's wide-string format prefixes a 32-bit character count,
                # including the terminating UTF-16 null character.
                $lengthBytes = Read-Bytes $Data $Cursor 4
                $characterCount = [BitConverter]::ToInt32($lengthBytes,0)
                if ($characterCount -lt 0 -or $characterCount -gt 1048576) { throw "Invalid Steam VDF wide-string length." }
                $value = [pscustomobject]@{ VdfType=5; Bytes=(Read-Bytes $Data $Cursor ($characterCount * 2)) }
            }
            6 { $value = [pscustomobject]@{ VdfType=6; Bytes=(Read-Bytes $Data $Cursor 4) } }
            7 { $value = [pscustomobject]@{ VdfType=7; Bytes=(Read-Bytes $Data $Cursor 8) } }
            9 {
                # Binary blob: uint32 byte length followed by that many bytes.
                $lengthBytes = Read-Bytes $Data $Cursor 4
                $blobLength = [BitConverter]::ToUInt32($lengthBytes,0)
                if ($blobLength -gt 16777216) { throw "Steam VDF blob is unexpectedly large." }
                $value = [pscustomobject]@{ VdfType=9; Bytes=(Read-Bytes $Data $Cursor ([int]$blobLength)) }
            }
            10 { $value = [pscustomobject]@{ VdfType=10; Bytes=(Read-Bytes $Data $Cursor 8) } }
            default { throw "Unsupported Steam VDF field type $type. No changes were made." }
        }
        $obj[$key] = $value
    }
    throw "Invalid shortcuts.vdf: object terminator is missing."
}
function Add-ZString($Buffer,[string]$Value) {
    $Buffer.AddRange([Text.Encoding]::UTF8.GetBytes($Value)); $Buffer.Add(0)
}
function Write-VdfObject($Buffer,$Object) {
    foreach ($key in $Object.Keys) {
        $value = $Object[$key]
        if ($value -is [System.Collections.IDictionary]) {
            $Buffer.Add(0); Add-ZString $Buffer ([string]$key)
            Write-VdfObject $Buffer $value; $Buffer.Add(8)
        } elseif ($value -is [string]) {
            $Buffer.Add(1); Add-ZString $Buffer ([string]$key); Add-ZString $Buffer $value
        } elseif ($value -is [int]) {
            $Buffer.Add(2); Add-ZString $Buffer ([string]$key)
            $Buffer.AddRange([BitConverter]::GetBytes($value))
        } elseif ($null -ne $value -and $null -ne $value.PSObject.Properties["VdfType"]) {
            $type = [int]$value.VdfType
            $Buffer.Add($type); Add-ZString $Buffer ([string]$key)
            if ($type -eq 5) {
                $characterCount = [int](([byte[]]$value.Bytes).Length / 2)
                $Buffer.AddRange([BitConverter]::GetBytes($characterCount))
                $Buffer.AddRange([byte[]]$value.Bytes)
            } elseif ($type -eq 9) {
                $blob = [byte[]]$value.Bytes
                $Buffer.AddRange([BitConverter]::GetBytes([uint32]$blob.Length))
                $Buffer.AddRange($blob)
            } else {
                $Buffer.AddRange([byte[]]$value.Bytes)
            }
        } else { throw "Cannot preserve Steam VDF field '$key'. No changes were made." }
    }
}
function Get-Crc32([byte[]]$Bytes) {
    [uint32]$crc = 4294967295
    foreach ($byte in $Bytes) {
        $crc = $crc -bxor [uint32]$byte
        for ($i=0; $i -lt 8; $i++) {
            if (($crc -band 1) -ne 0) { $crc = [uint32](($crc -shr 1) -bxor [uint32]3988292384) }
            else { $crc = [uint32]($crc -shr 1) }
        }
    }
    return [uint32]($crc -bxor [uint32]4294967295)
}
function Find-FieldKey($Object,[string]$Name) {
    foreach ($key in $Object.Keys) { if ([string]$key -ieq $Name) { return [string]$key } }
    return $null
}
function Save-Shortcuts([string]$Path,$Entries) {
    $buffer = New-Object 'System.Collections.Generic.List[byte]'
    $buffer.Add(0); Add-ZString $buffer "shortcuts"
    Write-VdfObject $buffer $Entries
    $buffer.Add(8); $buffer.Add(8)
    $temp = "$Path.bedrocksteambridge.tmp"
    [IO.File]::WriteAllBytes($temp,$buffer.ToArray())

    # Parse the temporary file before touching the user's original.
    $test = [IO.File]::ReadAllBytes($temp)
    $cursor = @{ Value=0 }
    if ($test[$cursor.Value] -ne 0) { throw "Temporary Steam file failed validation." }
    $cursor.Value++
    if ((Read-ZString $test $cursor) -ne "shortcuts") { throw "Temporary Steam file has an invalid root." }
    $null = Read-VdfObject $test $cursor
    if ($cursor.Value -ge $test.Length -or $test[$cursor.Value] -ne 8 -or $cursor.Value -ne ($test.Length - 1)) {
        throw "Temporary Steam file failed terminator validation."
    }

    if (Test-Path -LiteralPath $Path) {
        $backup = "$Path.bedrocksteambridge-$(Get-Date -Format 'yyyyMMdd-HHmmss-fff').bak"
        Copy-Item -LiteralPath $Path -Destination $backup -ErrorAction Stop
        Move-Item -LiteralPath $temp -Destination $Path -Force
        Write-Host "Backup created: $backup"
    } else { Move-Item -LiteralPath $temp -Destination $Path }
}

# Fail early if Minecraft for Windows is not installed for this Windows user.
$minecraftPackage = Get-AppxPackage -Name "Microsoft.MinecraftUWP" -ErrorAction SilentlyContinue
if (-not $minecraftPackage) {
    throw "Minecraft for Windows was not found for this Windows user. Install it from Microsoft Store or the Xbox app, launch it once, then retry."
}

$steamPath = Get-SteamInstallPath
if (@(Get-Process -Name steam -ErrorAction SilentlyContinue).Count -gt 0) {
    Write-Host ""
    Write-Host "Steam must be completely closed before its library can be updated."
    Write-Host "Choose Steam > Exit, and check the system tray."
    do {
        Read-Host "When Steam is closed, press Enter"
        Start-Sleep -Seconds 2
        $stillRunning = @(Get-Process -Name steam -ErrorAction SilentlyContinue).Count -gt 0
        if ($stillRunning) { Write-Host "Steam is still running. Close it fully first." }
    } while ($stillRunning)
}

$profile = Get-SteamAccountFolder $steamPath
$config = Join-Path $profile "config"
New-Item -ItemType Directory -Path $config -Force | Out-Null
$shortcutsFile = Join-Path $config "shortcuts.vdf"
$entries = [ordered]@{}
if (Test-Path -LiteralPath $shortcutsFile) {
    $data = [IO.File]::ReadAllBytes($shortcutsFile)
    if ($data.Length -lt 3 -or $data[0] -ne 0) { throw "Steam shortcuts.vdf is not a supported binary VDF. No changes were made." }
    $cursor = @{ Value=1 }
    if ((Read-ZString $data $cursor) -ne "shortcuts") { throw "Unexpected shortcuts.vdf root. No changes were made." }
    $entries = Read-VdfObject $data $cursor
    if ($cursor.Value -ge $data.Length -or $data[$cursor.Value] -ne 8 -or $cursor.Value -ne ($data.Length - 1)) {
        throw "Steam shortcuts.vdf has unexpected trailing data. No changes were made."
    }
}

$existingKey = $null
foreach ($key in $entries.Keys) {
    $entry = $entries[$key]
    $nameKey = Find-FieldKey $entry "AppName"
    $exeKey = Find-FieldKey $entry "Exe"
    $name = if ($nameKey) { [string]$entry[$nameKey] } else { "" }
    $exe = if ($exeKey) { [string]$entry[$exeKey] } else { "" }
    if ($exe -like "*$LauncherName*") { $existingKey = [string]$key; break }
    if ($name -eq $AppName) {
        throw "A different Steam shortcut is already named '$AppName'. Rename or remove that entry in Steam, then run the installer again. No Steam changes were made."
    }
}

if ($Remove) {
    if ($existingKey) {
        $entries.Remove($existingKey)
        Save-Shortcuts $shortcutsFile $entries
        Write-Host "Removed the BedrockSteamBridge shortcut from Steam."
    } else { Write-Host "No BedrockSteamBridge shortcut found in this Steam profile." }
    exit 0
}

$launcher = Join-Path $PSScriptRoot $LauncherName
if (-not (Test-Path -LiteralPath $launcher)) { throw "Launcher script not found: $launcher" }
$powerShell = Join-Path $env:SystemRoot "System32\WindowsPowerShell\v1.0\powershell.exe"
$exeField = '"' + $powerShell + '"'
$startDir = '"' + (Split-Path -Parent $powerShell) + '"'
$launchOptions = '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + $launcher + '"'

if ($existingKey) {
    Write-Host "Updating the existing BedrockSteamBridge Steam entry."
    $entry = $entries[$existingKey]
} else {
    $indexes = @($entries.Keys | Where-Object { "$_" -match '^\d+$' } | ForEach-Object { [int]$_ })
    $next = if ($indexes.Count) { ([int](($indexes | Measure-Object -Maximum).Maximum)+1).ToString() } else { "0" }
    $entry = [ordered]@{}
    $entries[$next] = $entry
}

$appId = (Get-Crc32 ([Text.Encoding]::UTF8.GetBytes($exeField + $AppName))) -bor [uint32]2147483648
$entry["appid"] = [BitConverter]::ToInt32([BitConverter]::GetBytes([uint32]$appId),0)
$entry["AppName"] = $AppName
$entry["Exe"] = $exeField
$entry["StartDir"] = $startDir
$entry["icon"] = ""
$entry["ShortcutPath"] = ""
$entry["LaunchOptions"] = $launchOptions
$entry["IsShortcut"] = 1
$entry["IsHidden"] = 0
$entry["AllowDesktopConfig"] = 1
$entry["AllowOverlay"] = 1
$entry["OpenVR"] = 0
$entry["Devkit"] = 0
$entry["DevkitGameID"] = ""
$entry["LastPlayTime"] = 0
$entry["FlatpakAppID"] = ""
if (-not $entry.Contains("tags")) { $entry["tags"] = [ordered]@{} }

Save-Shortcuts $shortcutsFile $entries
Write-Host ""
Write-Host "Steam shortcut configured. Reopen Steam and find '$AppName' in your Library."
