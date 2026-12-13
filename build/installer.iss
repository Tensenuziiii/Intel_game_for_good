; Inno Setup 6.3+ script for the city game. build.ps1 calls it with:
;   ISCC /DSourceDir=<build\dist\CityGame> /DOutDir=<build\out> /DAppVersion=x.y.z [/DGameExe=game\X.exe]
;
; Installs per user into %LOCALAPPDATA%\Programs\CityGame, so no admin prompt is needed
; on the judges' machines. Nothing is downloaded during install or play.

#ifndef SourceDir
  #define SourceDir "dist\CityGame"
#endif
#ifndef OutDir
  #define OutDir "out"
#endif
#ifndef AppVersion
  #define AppVersion "0.1.0"
#endif
#define AppName "The City Doesn't Tell You What's Wrong"

[Setup]
AppId={{6E0B7C1E-3E6A-4C55-9F6B-1C2D3A4B5C6D}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher=Hitesh, Vignesh, Anirudh (Intel Game Hackathon)
DefaultDirName={localappdata}\Programs\CityGame
DefaultGroupName=City Game
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir={#OutDir}
OutputBaseFilename=CityGame-Setup-{#AppVersion}
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
UninstallDisplayName={#AppName}
; If the installer grows past about 2 GB (a bigger model), turn this on. Inno Setup
; then writes CityGame-Setup-x.y.z-1.bin next to the .exe; ship both files together.
; DiskSpanning=yes

[Tasks]
Name: "desktopicon"; Description: "Create a desktop shortcut"; GroupDescription: "Shortcuts:"

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
#ifdef GameExe
Name: "{group}\City Game"; Filename: "{app}\{#GameExe}"; WorkingDir: "{app}\game"
Name: "{userdesktop}\City Game"; Filename: "{app}\{#GameExe}"; WorkingDir: "{app}\game"; Tasks: desktopicon
#endif
Name: "{group}\Start AI service (test)"; Filename: "{app}\Start AI service (test).cmd"; WorkingDir: "{app}"
Name: "{group}\Uninstall City Game"; Filename: "{uninstallexe}"

[Run]
#ifdef GameExe
Filename: "{app}\{#GameExe}"; Description: "Start the game now"; Flags: nowait postinstall skipifsilent
#endif

[UninstallDelete]
; Python writes these at run time
Type: filesandordirs; Name: "{app}\ai\__pycache__"
Type: filesandordirs; Name: "{app}\ai\cityai\__pycache__"
