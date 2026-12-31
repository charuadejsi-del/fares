; Installateur Windows de Dzair Moto (Inno Setup 6). Installe pour l'utilisateur, sans droits administrateur.
; ISCC /DDZSRC=<dossier du jeu> /DDZVER=<version> /DDZOUT=<sortie> dzair-moto.iss
; (VER est deja pris : numero de version d'Inno Setup)
#define ARABE FileExists(CompilerPath + "Languages\Arabic.isl")
[Setup]
AppId={{7C1D7C0E-5B0B-4C77-9E0C-D2A1A0070013}
AppName=Dzair Moto
AppVersion={#DZVER}
AppVerName=Dzair Moto {#DZVER}
DefaultDirName={autopf}\Dzair Moto
DefaultGroupName=Dzair Moto
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
#if Ver >= 0x06030000
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
#else
ArchitecturesAllowed=x64
ArchitecturesInstallIn64BitMode=x64
#endif
MinVersion=10.0
OutputDir={#DZOUT}
OutputBaseFilename=DzairMoto-Setup
SetupIconFile=dzair-moto.ico
UninstallDisplayIcon={app}\dzair-moto.ico
UninstallDisplayName=Dzair Moto
WizardStyle=modern
WizardImageFile=cote.bmp
WizardSmallImageFile=petit.bmp
Compression=lzma2/fast
SolidCompression=yes
CloseApplications=yes
ShowLanguageDialog=auto

[Languages]
Name: "fr"; MessagesFile: "compiler:Languages\French.isl"
#if ARABE
Name: "ar"; MessagesFile: "compiler:Languages\Arabic.isl"
#endif

[CustomMessages]
fr.Jouer=Lancer Dzair Moto
fr.Lisez=Lire les commandes du jeu
#if ARABE
ar.Jouer=تشغيل Dzair Moto
ar.Lisez=قراءة أزرار اللعبة
#endif

[Tasks]
Name: "bureau"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"

[Files]
Source: "{#DZSRC}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "dzair-moto.ico"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{group}\Dzair Moto"; Filename: "{app}\DzairMoto.exe"; WorkingDir: "{app}"; IconFilename: "{app}\dzair-moto.ico"
Name: "{group}\{cm:Lisez}"; Filename: "{app}\LISEZMOI-PC.txt"
Name: "{group}\{cm:UninstallProgram,Dzair Moto}"; Filename: "{uninstallexe}"
Name: "{autodesktop}\Dzair Moto"; Filename: "{app}\DzairMoto.exe"; WorkingDir: "{app}"; IconFilename: "{app}\dzair-moto.ico"; Tasks: bureau

[Run]
Filename: "{app}\DzairMoto.exe"; Description: "{cm:Jouer}"; Flags: nowait postinstall skipifsilent
; Les parties enregistrees (%APPDATA%\Godot) ne sont ni touchees a l'installation ni effacees a la desinstallation.
