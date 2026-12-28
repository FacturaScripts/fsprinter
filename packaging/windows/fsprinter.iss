; Instalador de Windows (Inno Setup). Se instala por usuario, sin pedir permisos
; de administrador, y al actualizar cierra la app si sigue abierta.
; Lo compila package.ps1, que pasa la versión en AppVersion.

[Setup]
AppId={{6F0B7C52-3C1E-4D0B-9B57-0C6C8E6B7A41}
AppName=FSPrinter
AppVersion={#AppVersion}
AppPublisher=FacturaScripts
AppPublisherURL=https://facturascripts.com/fsprinter
DefaultDirName={autopf}\FSPrinter
DefaultGroupName=FSPrinter
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
CloseApplications=force
SetupIconFile=..\..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\fsprinter.exe
OutputDir=..\..\dist
OutputBaseFilename=FSPrinter-windows-Setup
Compression=lzma2
SolidCompression=yes

[Languages]
Name: "spanish"; MessagesFile: "compiler:Languages\Spanish.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[Files]
Source: "..\..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs

[Icons]
Name: "{group}\FSPrinter"; Filename: "{app}\fsprinter.exe"
Name: "{autodesktop}\FSPrinter"; Filename: "{app}\fsprinter.exe"

[Run]
Filename: "{app}\fsprinter.exe"; Description: "{cm:LaunchProgram,FSPrinter}"; Flags: nowait postinstall skipifsilent
