[Setup]
AppId=VntApp-Desktop
AppName=VntApp
AppVersion=1.2.13
DefaultDirName={autopf}\VntApp
DefaultGroupName=VntApp
UninstallDisplayIcon={app}\vnt_app.exe
ArchitecturesAllowed=x64
ArchitecturesInstallIn64BitMode=x64

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\VntApp"; Filename: "{app}\vnt_app.exe"; WorkingDir: "{app}"
