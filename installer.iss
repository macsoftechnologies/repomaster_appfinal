[Setup]
AppName=Repo Master
AppVersion=0.0.7
AppPublisher=RepoMaster
AppPublisherURL=https://repomaster.com/repo
AppSupportURL=https://repomaster.com/repo
AppUpdatesURL=https://repomaster.com/repo
AppCopyright=© 2026 RepoMaster
DefaultDirName={pf}\RepoMaster
DefaultGroupName=RepoMaster
OutputBaseFilename=RepoMaster_Setup
Compression=lzma
SolidCompression=yes
SetupIconFile=build\windows\x64\runner\Release\app_icon.ico
ArchitecturesInstallIn64BitMode=x64
DisableProgramGroupPage=yes

[Files]
Source: "build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: recursesubdirs ignoreversion
Source: "installer\VC_redist.x64.exe"; DestDir: "{tmp}"; Flags: deleteafterinstall

[Icons]
Name: "{group}\RepoMaster"; Filename: "{app}\repo_master.exe"; IconFilename: "{app}\repo_master.exe"
Name: "{commondesktop}\RepoMaster"; Filename: "{app}\repo_master.exe"; IconFilename: "{app}\repo_master.exe"
[Run]
Filename: "{tmp}\VC_redist.x64.exe"; Parameters: "/install /quiet /norestart"; StatusMsg: "Installing required components..."; Flags: waituntilterminated
Filename: "{app}\repo_master.exe"; Description: "Launch RepoMaster"; Flags: nowait postinstall skipifsilent