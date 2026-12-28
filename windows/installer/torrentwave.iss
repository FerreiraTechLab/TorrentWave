; Instalador do Windows, só para o usuário atual e sem pedir administrador.
;   flutter build windows --release
;   iscc /DAppVersion=0.1.0 windows\installer\torrentwave.iss

#ifndef AppVersion
  #error Informe a versão com /DAppVersion=x.y.z
#endif

[Setup]
AppId={{7C1B1F0E-5D0B-4B0B-9E55-3B6E0B6F2A41}
AppName=TorrentWave
AppVersion={#AppVersion}
AppPublisher=FerreiraTechLab
AppPublisherURL=https://github.com/FerreiraTechLab/TorrentWave
DefaultDirName={autopf}\TorrentWave
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
; O mesmo mutex de windows\runner\main.cpp: pede para fechar o app antes.
AppMutex=com.ferreiratechlab.torrentwave
ChangesAssociations=yes
LicenseFile=..\..\LICENSE
SetupIconFile=..\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\torrentwave.exe
OutputDir=..\..\dist
OutputBaseFilename=TorrentWave-{#AppVersion}-windows-x64-setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern

[Languages]
Name: "ptbr"; MessagesFile: "compiler:Languages\BrazilianPortuguese.isl"
Name: "en"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "..\..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs
Source: "..\..\third_party\licenses\*.txt"; DestDir: "{app}\licenses"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\TorrentWave"; Filename: "{app}\torrentwave.exe"
Name: "{autodesktop}\TorrentWave"; Filename: "{app}\torrentwave.exe"; Tasks: desktopicon

[Registry]
; Oferece o app em "Aplicativos padrão" sem tomar o lugar de outro cliente.
Root: HKCU; Subkey: "Software\Classes\TorrentWave.Magnet"; ValueType: string; ValueData: "Link magnet"; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\TorrentWave.Magnet"; ValueType: string; ValueName: "URL Protocol"; ValueData: ""
Root: HKCU; Subkey: "Software\Classes\TorrentWave.Magnet\shell\open\command"; ValueType: string; ValueData: """{app}\torrentwave.exe"" ""%1"""
Root: HKCU; Subkey: "Software\Classes\TorrentWave.Torrent"; ValueType: string; ValueData: "Arquivo torrent"; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\Classes\TorrentWave.Torrent\DefaultIcon"; ValueType: string; ValueData: "{app}\torrentwave.exe,0"
Root: HKCU; Subkey: "Software\Classes\TorrentWave.Torrent\shell\open\command"; ValueType: string; ValueData: """{app}\torrentwave.exe"" ""%1"""
Root: HKCU; Subkey: "Software\Classes\.torrent\OpenWithProgids"; ValueType: string; ValueName: "TorrentWave.Torrent"; ValueData: ""; Flags: uninsdeletevalue
Root: HKCU; Subkey: "Software\TorrentWave\Capabilities"; ValueType: string; ValueName: "ApplicationName"; ValueData: "TorrentWave"; Flags: uninsdeletekey
Root: HKCU; Subkey: "Software\TorrentWave\Capabilities"; ValueType: string; ValueName: "ApplicationDescription"; ValueData: "Cliente BitTorrent"
Root: HKCU; Subkey: "Software\TorrentWave\Capabilities\URLAssociations"; ValueType: string; ValueName: "magnet"; ValueData: "TorrentWave.Magnet"
Root: HKCU; Subkey: "Software\TorrentWave\Capabilities\FileAssociations"; ValueType: string; ValueName: ".torrent"; ValueData: "TorrentWave.Torrent"
Root: HKCU; Subkey: "Software\RegisteredApplications"; ValueType: string; ValueName: "TorrentWave"; ValueData: "Software\TorrentWave\Capabilities"; Flags: uninsdeletevalue
; O protocolo em si, só se nenhum outro cliente o registrou.
Root: HKCU; Subkey: "Software\Classes\magnet"; ValueType: string; ValueData: "URL:magnet"; Check: MagnetIsFreeOrOurs
Root: HKCU; Subkey: "Software\Classes\magnet"; ValueType: string; ValueName: "URL Protocol"; ValueData: ""; Check: MagnetIsFreeOrOurs
Root: HKCU; Subkey: "Software\Classes\magnet\shell\open\command"; ValueType: string; ValueData: """{app}\torrentwave.exe"" ""%1"""; Check: MagnetIsFreeOrOurs

[Run]
Filename: "{app}\torrentwave.exe"; Description: "{cm:LaunchProgram,TorrentWave}"; Flags: nowait postinstall skipifsilent

[Code]
const
  MagnetCommand = 'Software\Classes\magnet\shell\open\command';

function MagnetIsOurs(): Boolean;
var
  Command: String;
begin
  Result := RegQueryStringValue(HKCU, MagnetCommand, '', Command) and
    (Pos(Lowercase(ExpandConstant('{app}\torrentwave.exe')), Lowercase(Command)) > 0);
end;

var
  MagnetChecked, MagnetAllowed: Boolean;

function MagnetIsFreeOrOurs(): Boolean;
begin
  { A resposta mudaria assim que a primeira linha gravasse a chave. }
  if not MagnetChecked then
  begin
    MagnetAllowed := MagnetIsOurs() or not RegKeyExists(HKCR, 'magnet');
    MagnetChecked := True;
  end;
  Result := MagnetAllowed;
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if (CurUninstallStep = usUninstall) and MagnetIsOurs() then
    RegDeleteKeyIncludingSubkeys(HKCU, 'Software\Classes\magnet');
end;
