[Setup]
AppId=OpenAI-Presence-Public
AppName=OpenAI Presence Public
AppVersion={#Version}
VersionInfoVersion={#Version}.0
AppPublisher=OpenAI Presence contributors
AppPublisherURL=https://github.com/Sad-dead/Openai-Presence
DefaultDirName={localappdata}\Programs\OpenAI Presence Public
DisableDirPage=yes
UsePreviousAppDir=no
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
WizardStyle=modern
Compression=lzma2
SolidCompression=yes
SetupIconFile=..\artwork\presence.ico
LicenseFile=..\LICENSE
OutputBaseFilename=OpenAIPresence-Windows-Setup
OutputDir=..\dist
UninstallFilesDir={app}\Setup
CloseApplications=no
[Files]
Source: "{#Payload}\*"; DestDir: "{tmp}\payload"; Flags: recursesubdirs deleteafterinstall
[Code]
function Script(const Name, Extra: String): Boolean;
var Code: Integer;
    Started: Boolean;
begin
  Started := Exec(ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'),
    '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' + Name + '" ' + Extra,
    '', SW_HIDE, ewWaitUntilTerminated, Code);
  if Started then
    Log('Presence script started=True; exit=' + IntToStr(Code))
  else
    Log('Presence script started=False; error=' + IntToStr(Code));
  Result := Started and (Code = 0);
end;
procedure CurStepChanged(Step: TSetupStep);
begin
  if Step = ssPostInstall then
    if not Script(ExpandConstant('{tmp}\payload\install.ps1'), '') then
      RaiseException('Public installation failed. Check for conflicting public files or startup entries.');
end;
function InitializeUninstall(): Boolean;
var Extra: String;
begin
  Extra := '';
  if not UninstallSilent then
    if MsgBox('Also remove the public edition settings?', mbConfirmation, MB_YESNO or MB_DEFBUTTON2) = IDYES then Extra := '-PurgeSettings';
  Result := Script(ExpandConstant('{app}\uninstall.ps1'), Extra);
end;
