; Installateur Windows de Carton 3D (Inno Setup 6)
#define AppName "Carton 3D"
#ifndef AppVersion
  #define AppVersion "1.1.0"
#endif

[Setup]
AppId={{6C1F4E2A-93B7-4D58-A1E0-3C2D7B9F5A41}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher=Fares
DefaultDirName={autopf}\Carton 3D
DefaultGroupName=Carton 3D
DisableProgramGroupPage=yes
OutputDir=..\build\installer
OutputBaseFilename=Carton3D-Setup-{#AppVersion}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64
ArchitecturesInstallIn64BitMode=x64
MinVersion=10.0
UninstallDisplayIcon={app}\carton_3d.exe

[Languages]
Name: "french"; MessagesFile: "compiler:Languages\French.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\Carton 3D"; Filename: "{app}\carton_3d.exe"
Name: "{autodesktop}\Carton 3D"; Filename: "{app}\carton_3d.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\carton_3d.exe"; Description: "{cm:LaunchProgram,Carton 3D}"; Flags: nowait postinstall skipifsilent
