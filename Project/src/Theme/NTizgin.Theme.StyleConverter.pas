unit NTizgin.Theme.StyleConverter;

interface

uses
  NTizgin.Theme.StyleGenerator;

type
  TNTizginThemeStyleConverter = class sealed
  public
    class function ConvertYAMLFile(const AThemeYAMLFile,
      ADonorStyleFile: string): string; overload; static;
    class function ConvertYAMLFile(const AThemeYAMLFile,
      ADonorStyleFile, ATargetStyleFile: string):
      TNTizginStyleGenerationResult; overload; static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils;

class function TNTizginThemeStyleConverter.ConvertYAMLFile(
  const AThemeYAMLFile, ADonorStyleFile: string): string;
begin
  Result := TPath.ChangeExtension(ExpandFileName(AThemeYAMLFile), '.style');
  ConvertYAMLFile(AThemeYAMLFile, ADonorStyleFile, Result);
end;

class function TNTizginThemeStyleConverter.ConvertYAMLFile(
  const AThemeYAMLFile, ADonorStyleFile,
  ATargetStyleFile: string): TNTizginStyleGenerationResult;
begin
  if not FileExists(AThemeYAMLFile) then
    raise EFileNotFoundException.CreateFmt('Theme YAML not found: %s',
      [AThemeYAMLFile]);
  if not FileExists(ADonorStyleFile) then
    raise EFileNotFoundException.CreateFmt('Donor style not found: %s',
      [ADonorStyleFile]);
  if Trim(ATargetStyleFile) = '' then
    raise EArgumentException.Create('Target style file is empty');

  ForceDirectories(ExtractFilePath(ExpandFileName(ATargetStyleFile)));
  Result := TNTizginStyleGenerator.GenerateFileFromYAML(
    ExpandFileName(ADonorStyleFile), ExpandFileName(AThemeYAMLFile),
    ExpandFileName(ATargetStyleFile));
end;

end.
