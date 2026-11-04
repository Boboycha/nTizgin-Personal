unit NTizgin.App.Migration;

interface

procedure MigrateLegacyApplicationFiles;

implementation

uses
  System.SysUtils, System.IOUtils,
  NTizgin.App.Paths;

procedure CopyIfNeeded(const ASource, ADestination: string);
begin
  if not TFile.Exists(ASource) or TFile.Exists(ADestination) then
    Exit;
  TFile.Copy(ASource, ADestination, False);
end;

procedure MigrateLegacyApplicationFiles;
var
  LegacyMachineFile, NewMachineFile: string;
begin
  // Creating these directories is part of startup path resolution.
  NTizginConfigDir;
  NTizginDataDir;
  NTizginCacheDir;

  CopyIfNeeded(NTizginLegacyFile('markaz.settings.json'),
    NTizginConfigFile('ntizgin.settings.json'));
  CopyIfNeeded(NTizginLegacyFile('keybindings.json'),
    NTizginConfigFile('keybindings.json'));
  CopyIfNeeded(NTizginLegacyFile('nbmarkaz.workspace.json'),
    NTizginDataFile('ntizgin.workspace.json'));
  CopyIfNeeded(NTizginLegacyFile('markaz.log'),
    NTizginDataFile('ntizgin.log'));

  LegacyMachineFile := TPath.Combine(NTizginApplicationDir,
    'markaz.machine.json');
  NewMachineFile := NTizginMachineFile('ntizgin.machine.json');
  if TDirectory.Exists(NTizginMachineConfigDir) then
    CopyIfNeeded(LegacyMachineFile, NewMachineFile);
end;

end.
