#define MyAppName "BedrockSteamBridge"
#define MyAppVersion "0.2.0"
#define MyAppPublisher "BedrockSteamBridge Contributors"

[Setup]
AppId={{D6A7B7D9-3F0C-4B89-9D2C-6A9FBD70B2C1}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher={#MyAppPublisher}
DefaultDirName={localappdata}\Programs\BedrockSteamBridge
DefaultGroupName={#MyAppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
OutputDir=..\Output
OutputBaseFilename=BedrockSteamBridge-Setup-{#MyAppVersion}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
UninstallDisplayName={#MyAppName}
UninstallFilesDir={app}\_uninstall
CloseApplications=no
ArchitecturesAllowed=x86 x64compatible
SetupLogging=yes

[Files]
Source: "..\Scripts\Start-MinecraftSteam.ps1"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\Scripts\Watch-MinecraftSteam.ps1"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\Scripts\Install.ps1"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\Scripts\Uninstall.ps1"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\Scripts\Add-SteamShortcut.ps1"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\README.md"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\TESTING.md"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\LICENSE"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{group}\Uninstall BedrockSteamBridge"; Filename: "{uninstallexe}"

[UninstallRun]
Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; Parameters: "-NoProfile -ExecutionPolicy Bypass -File ""{app}\Uninstall.ps1"""; Flags: runhidden waituntilterminated; RunOnceId: "UninstallBedrockSteamBridge"

[Code]
procedure CurStepChanged(CurStep: TSetupStep);
var
  ResultCode: Integer;
  PowerShellPath: String;
  ScriptPath: String;
  Params: String;
begin
  if CurStep = ssPostInstall then
  begin
    PowerShellPath := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
    ScriptPath := ExpandConstant('{app}\Install.ps1');
    Params := '-NoProfile -ExecutionPolicy Bypass -File "' + ScriptPath + '"';

    if not Exec(PowerShellPath, Params, ExpandConstant('{app}'), SW_SHOW, ewWaitUntilTerminated, ResultCode) then
      RaiseException('Could not start Windows PowerShell to configure BedrockSteamBridge.');

    if ResultCode <> 0 then
      RaiseException('BedrockSteamBridge setup did not complete. Review the PowerShell message, then run Install.ps1 from the installed folder to retry.');
  end;
end;
