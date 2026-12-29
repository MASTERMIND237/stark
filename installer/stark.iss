#define StarkVersion "1.0.0"

[Setup]
AppId={{7D05D894-6396-4A77-90A6-36E1B8E80A67}
AppName=Stark
AppVersion={#StarkVersion}
AppPublisher=Stark
DefaultDirName={localappdata}\Programs\Stark
DefaultGroupName=Stark
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64
ArchitecturesInstallIn64BitMode=x64
OutputBaseFilename=stark-windows-x64-setup
OutputDir=..\build\installer-output
SetupIconFile=..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\stark.exe
WizardStyle=modern
Compression=lzma2
SolidCompression=yes

[Languages]
Name: "french"; MessagesFile: "compiler:Languages\French.isl"

[Tasks]
Name: "desktopicon"; Description: "Créer une icône sur le Bureau"; GroupDescription: "Raccourcis :"; Flags: unchecked

[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\Stark"; Filename: "{app}\stark.exe"
Name: "{autodesktop}\Stark"; Filename: "{app}\stark.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\stark.exe"; Description: "Lancer Stark"; Flags: postinstall nowait skipifsilent
