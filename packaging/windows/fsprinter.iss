; Instalador de Windows (Inno Setup). Se instala por usuario, sin pedir permisos
; de administrador, y al actualizar cierra la app si sigue abierta.
; Lo compila package.ps1, que pasa la versión en AppVersion.

[Setup]
AppId={{6F0B7C52-3C1E-4D0B-9B57-0C6C8E6B7A41}
AppName=FS Printer
AppVersion={#AppVersion}
AppPublisher=FacturaScripts
AppPublisherURL=https://facturascripts.com/fsprinter
DefaultDirName={autopf}\FSPrinter
DefaultGroupName=FS Printer
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
CloseApplications=force
SetupIconFile=..\..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\fsprinter.exe
OutputDir=..\..\dist
OutputBaseFilename=FSPrinter-Setup
Compression=lzma2
SolidCompression=yes

[Languages]
Name: "spanish"; MessagesFile: "compiler:Languages\Spanish.isl"
Name: "english"; MessagesFile: "compiler:Default.isl"

[Files]
Source: "..\..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs

[Icons]
Name: "{group}\FS Printer"; Filename: "{app}\fsprinter.exe"
Name: "{autodesktop}\FS Printer"; Filename: "{app}\fsprinter.exe"

[Run]
Filename: "{app}\fsprinter.exe"; Description: "{cm:LaunchProgram,FS Printer}"; Flags: nowait postinstall skipifsilent

[Code]
{ La app antigua (1.x, hecha con Electron) se instalaba en esta misma carpeta con
  su propio desinstalador. Si se quedase en la lista de programas, quitarla
  después borraría también esta app, así que se desinstala antes de copiar nada.
  Su configuración (%APPDATA%\fsprinter) se conserva: la importa la app nueva. }
const
  OldGuid = '5d35906d-fc32-520e-88b6-99097a2168c2';
  UninstallKey = 'Software\Microsoft\Windows\CurrentVersion\Uninstall\';

procedure RemoveElectronApp;
var
  Dir, Uninstaller, TempCopy: String;
  ResultCode: Integer;
begin
  if not RegKeyExists(HKCU, UninstallKey + OldGuid) then
    Exit;

  if RegQueryStringValue(HKCU, 'Software\' + OldGuid, 'InstallLocation', Dir) and (Dir <> '') then
  begin
    { Desde una copia y con _?= espera a que termine y puede borrar la carpeta,
      igual que hacía el actualizador de Electron. /S también cierra la app. }
    Uninstaller := AddBackslash(Dir) + 'Uninstall FSPrinter.exe';
    TempCopy := ExpandConstant('{tmp}\old-uninstaller.exe');
    if FileExists(Uninstaller) and FileCopy(Uninstaller, TempCopy, False) then
      if not Exec(TempCopy, '/S /KEEP_APP_DATA /currentuser _?=' + Dir, '', SW_HIDE, ewWaitUntilTerminated, ResultCode) then
        Log('No se pudo ejecutar el desinstalador antiguo: ' + SysErrorMessage(ResultCode))
      else
        Log('Desinstalador antiguo terminado con código ' + IntToStr(ResultCode));
    { Si ha fallado, al menos que no se pueda lanzar más adelante. }
    DeleteFile(Uninstaller);
  end;

  RegDeleteKeyIncludingSubkeys(HKCU, UninstallKey + OldGuid);
  RegDeleteKeyIncludingSubkeys(HKCU, 'Software\' + OldGuid);
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  RemoveElectronApp;
  Result := '';
end;
