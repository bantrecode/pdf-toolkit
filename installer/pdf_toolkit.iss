; Bộ cài Windows cho PDF Toolkit (Inno Setup 6).
; Build: ISCC.exe /DAppVersion=1.2.1 installer\pdf_toolkit.iss  (sau khi chạy `flutter build windows --release`)
#ifndef AppVersion
  #define AppVersion "1.0.0"
#endif

[Setup]
AppId={{6F1B6C1E-3A52-4E0B-9D4C-5D7B1A9E2C31}
AppName=PDF Toolkit
AppVersion={#AppVersion}
AppPublisher=PDF Toolkit
DefaultDirName={autopf}\PDF Toolkit
DefaultGroupName=PDF Toolkit
DisableProgramGroupPage=yes
UninstallDisplayIcon={app}\pdf_toolkit.exe
UninstallDisplayName=PDF Toolkit
SetupIconFile=..\windows\runner\resources\app_icon.ico
OutputDir=..\build\installer
OutputBaseFilename=PdfToolkit-Setup-{#AppVersion}
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
PrivilegesRequired=admin
CloseApplications=yes

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "Create a &desktop shortcut"; GroupDescription: "Shortcuts:"

[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\PDF Toolkit"; Filename: "{app}\pdf_toolkit.exe"
Name: "{autodesktop}\PDF Toolkit"; Filename: "{app}\pdf_toolkit.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\pdf_toolkit.exe"; Description: "Launch PDF Toolkit"; Flags: nowait postinstall skipifsilent
