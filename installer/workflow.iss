#define AppVersion "0.6.1"
[Setup]
AppId=CCDASTRO.saspro.Workflow
AppName=CCDASTRO SASpro Workflow
AppVersion={#AppVersion}
AppPublisher=CCDASTRO, Inc.
AppPublisherURL=https://ccdastro.com/
AppSupportURL=https://github.com/CCDASTRO/CCDASTRO-SASpro-Workflow/issues
AppUpdatesURL=https://github.com/CCDASTRO/CCDASTRO-SASpro-Workflow/releases
DefaultDirName={localappdata}\SASpro\scripts\CCDASTROWorkflow
DisableDirPage=yes

DefaultGroupName=CCDASTRO SASpro Workflow
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
OutputDir=..\dist
OutputBaseFilename=CCDASTRO-SASpro-Workflow-{#AppVersion}-Setup
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
#ifdef TestBuild
UninstallFilesDir={app}\.uninstall
#else
UninstallFilesDir={localappdata}\CCDASTRO\SASproWorkflowInstaller
#endif
CloseApplications=no
RestartApplications=no
SetupLogging=yes
#ifdef TestBuild
Uninstallable=yes
CreateUninstallRegKey=no
#endif
[Files]
Source: "..\CCDASTRO_SASpro_Workflow.py"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\ccdastro_saspro\*.py"; DestDir: "{app}\ccdastro_saspro"; Flags: ignoreversion
Source: "..\presets\*.json"; DestDir: "{app}\presets"; Flags: ignoreversion
Source: "..\README.md"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\INSTALL.md"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\INSTALL-WINDOWS.txt"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\LICENSE.txt"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\THIRD_PARTY_NOTICES.md"; DestDir: "{app}"; Flags: ignoreversion
[Icons]
#ifndef TestBuild
Name: "{group}\Installation guide"; Filename: "{app}\INSTALL-WINDOWS.txt"
Name: "{group}\Downloads and updates"; Filename: "https://github.com/CCDASTRO/CCDASTRO-SASpro-Workflow/releases"
Name: "{group}\Uninstall"; Filename: "{uninstallexe}"
#endif
[Run]
Filename: "{app}\INSTALL-WINDOWS.txt"; Description: "Read installation and launch instructions"; Flags: postinstall shellexec skipifsilent
[Code]
var
  LegacyPage: TInputOptionWizardPage;
function LegacyRoot(): String;
begin
#ifdef TestBuild
  Result := ExpandConstant('{param:LEGACYROOT|}');
#else
  Result := ExpandConstant('{localappdata}\SASpro\scripts');
#endif
end;

function HasExactLine(FileName, Expected: String): Boolean;
var
  Lines: TArrayOfString;
  I: Integer;
begin
  Result := False;
  if not LoadStringsFromFile(FileName, Lines) then
    Exit;
  for I := 0 to GetArrayLength(Lines) - 1 do
    if Trim(Lines[I]) = Expected then begin
      Result := True;
      Exit;
    end;
end;

function HasLegacyWorkflow(): Boolean;
begin
  Result :=
    HasExactLine(LegacyRoot() + '\CCDASTRO_SASpro_Workflow.py',
      'SCRIPT_NAME=''CCDASTRO Workflow 0.1.0''') and
    HasExactLine(LegacyRoot() + '\ccdastro_saspro\_core.py',
      'VERSION = ''0.1.0''');
end;

procedure InitializeWizard();
begin
  LegacyPage := CreateInputOptionPage(wpWelcome, 'Back up the old manual workflow',
    'SASpro found a manual CCDASTRO Workflow v0.1.0 installation.',
    'Select the option below to move the old files together into a dated backup outside the Scripts folder. You can restore them later.',
    False, False);
  LegacyPage.Add('Back up the manual v0.1.0 workflow');
end;

function ShouldSkipPage(PageID: Integer): Boolean;
begin
  Result := (PageID = LegacyPage.ID) and (not HasLegacyWorkflow());
end;

procedure BackupLegacyWorkflow();
var
  Parent, Base, Destination, Launcher, Companion: String;
  Suffix: Integer;
begin
  if not HasLegacyWorkflow() then
    RaiseException('The legacy files changed after detection. No legacy files were moved.');
#ifdef TestBuild
  Parent := ExtractFileDir(LegacyRoot()) + '\CCDASTRO-test-backups';
#else
  Parent := ExpandConstant('{localappdata}\CCDASTRO\SASproWorkflowBackups');
#endif
  Base := Parent + '\v0.1.0-' + GetDateTimeString('yyyymmdd-hhnnss', #0, #0);
  Destination := Base;
  Suffix := 1;
  while DirExists(Destination) or FileExists(Destination) do begin
    Destination := Base + '-' + IntToStr(Suffix);
    Suffix := Suffix + 1;
  end;
  Launcher := LegacyRoot() + '\CCDASTRO_SASpro_Workflow.py';
  Companion := LegacyRoot() + '\ccdastro_saspro';
  if not ForceDirectories(Destination) then
    RaiseException('Could not create the legacy backup folder: ' + Destination);
  if not RenameFile(Launcher, Destination + '\CCDASTRO_SASpro_Workflow.py') then
    RaiseException('Could not move the legacy launcher. Its companion was left in place.');
  if not RenameFile(Companion, Destination + '\ccdastro_saspro') then begin
    if not RenameFile(Destination + '\CCDASTRO_SASpro_Workflow.py', Launcher) then
      RaiseException('The legacy launcher is recoverable at ' + Destination +
        '. The companion folder remains in the Scripts folder.');
    RaiseException('Could not move the legacy companion folder. The launcher was restored.');
  end;
  Log('Backed up the manual v0.1.0 workflow to ' + Destination);
  if not WizardSilent then
    MsgBox('Backed up the manual v0.1.0 workflow to:' + #13#10 + Destination,
      mbInformation, MB_OK);
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if CurStep <> ssPostInstall then
    Exit;
  Log('Legacy check: ' + LegacyRoot() + ', detected=' + IntToStr(Ord(HasLegacyWorkflow())) + ', backup request=' + ExpandConstant('{param:BACKUPLEGACY|0}'));
  if WizardSilent then begin
    if (ExpandConstant('{param:BACKUPLEGACY|0}') = '1') and HasLegacyWorkflow() then
      BackupLegacyWorkflow();
  end else if LegacyPage.Values[0] then
    BackupLegacyWorkflow();
end;
function HostIsRunning(): Boolean;
var Locator, Service, Processes: Variant;
begin
#ifdef TestBuild
  Result := False;
#else
  try
    Locator := CreateOleObject('WbemScripting.SWbemLocator');
    Service := Locator.ConnectServer('', 'root\CIMV2');
    Processes := Service.ExecQuery('SELECT Name FROM Win32_Process WHERE Name = ''setiastrosuitepro.exe''');
    Result := Processes.Count > 0;
  except
    RaiseException('Unable to check whether the host is running. Close the host and try the installer again.');
  end;
#endif
end;
function PrepareToInstall(var NeedsRestart: Boolean): String;
begin
  Result := '';
  if HostIsRunning() then
    Result := 'Close Seti Astro Suite Pro and its workflow windows, then click Install again. No application will be closed automatically.';
end;
function InitializeUninstall(): Boolean;
begin
  Result := not HostIsRunning();
  if not Result then MsgBox('Close Seti Astro Suite Pro before uninstalling this workflow.', mbInformation, MB_OK);
end;
