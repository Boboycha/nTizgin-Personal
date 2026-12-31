unit NTizgin.Theme.Manager;

interface

uses
  System.Classes, System.UITypes, FMX.Types, FMX.Controls,
  NTizgin.App.Settings;

type
  TNTizginAppThemeInfo = record
    DisplayName: string;
    FileName: string;
    FullPath: string;
  end;

  TNTizginAppThemeInfoArray = TArray<TNTizginAppThemeInfo>;

  TNTizginAppThemeColors = record
    Background: TAlphaColor;
    Surface: TAlphaColor;
    Text: TAlphaColor;
    Accent: TAlphaColor;
  end;

  TNTizginAppThemeAppliedEvent = procedure(Sender: TObject;
    const AColors: TNTizginAppThemeColors) of object;

  TNTizginAppThemeManager = class
  private
    FStyleBook: TStyleBook;
    FSettings: TNTizginUserSettings;
    FThemes: TNTizginAppThemeInfoArray;
    FSelectedFileName: string;
    FOnApplied: TNTizginAppThemeAppliedEvent;
    FShuttingDown: Boolean;
    function FindDefaultStyle: string;
    function FindThemesDir: string;
    function FindUniThemesDir: string;
    function FindTopLevelResource(const AStyleName: string): TFmxObject;
    function LoadStyle(const AFileName: string): Boolean;
    function ReadThemeColors: TNTizginAppThemeColors;
    procedure Log(const AMessage: string);
  public
    constructor Create(AStyleBook: TStyleBook; ASettings: TNTizginUserSettings);
    procedure BeginShutdown;
    procedure Refresh;
    procedure Restore;
    function Apply(const AFileName: string): Boolean;
    function IndexOf(const AFileName: string): Integer;
    function SelectedUniThemeFile: string;

    property Themes: TNTizginAppThemeInfoArray read FThemes;
    property SelectedFileName: string read FSelectedFileName;
    property OnApplied: TNTizginAppThemeAppliedEvent read FOnApplied
      write FOnApplied;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.Generics.Collections,
  FMX.Objects, FMX.Styles, NTizgin.App.Paths;

type
  TStyleBookAccess = class(TStyleBook);

const
  DEFAULT_THEME_NAME = 'nTizgin Default';
  DEFAULT_THEME_FILE = 'nTizgin Default.style';
  BUNDLED_THEME_FILE = 'Termius Dark.style';

function BlendColor(A, B: TAlphaColor; T: Single): TAlphaColor;
var
  AR, AG, AB, BR, BG, BB: Byte;
begin
  AR := (A shr 16) and $FF; AG := (A shr 8) and $FF; AB := A and $FF;
  BR := (B shr 16) and $FF; BG := (B shr 8) and $FF; BB := B and $FF;
  Result := $FF000000 or
    (TAlphaColor(Round(AR + (BR - AR) * T)) shl 16) or
    (TAlphaColor(Round(AG + (BG - AG) * T)) shl 8) or
    TAlphaColor(Round(AB + (BB - AB) * T));
end;

function TNTizginAppThemeManager.FindTopLevelResource(
  const AStyleName: string): TFmxObject;
var
  I: Integer;
begin
  Result := nil;
  if FStyleBook.Style = nil then
    Exit;
  for I := 0 to FStyleBook.Style.ChildrenCount - 1 do
    if SameText(FStyleBook.Style.Children[I].StyleName, AStyleName) then
      Exit(FStyleBook.Style.Children[I]);
end;
constructor TNTizginAppThemeManager.Create(AStyleBook: TStyleBook;
  ASettings: TNTizginUserSettings);
begin
  inherited Create;
  if AStyleBook = nil then
    raise EArgumentNilException.Create('AStyleBook');
  if ASettings = nil then
    raise EArgumentNilException.Create('ASettings');
  FStyleBook := AStyleBook;
  FSettings := ASettings;
  FStyleBook.UseStyleManager := True;
  Refresh;
end;

function TNTizginAppThemeManager.FindThemesDir: string;
var
  Candidate: string;
begin
  Candidate := System.IOUtils.TPath.Combine(NTizginExeDir, 'themes');
  if TDirectory.Exists(Candidate) then
    Exit(Candidate);
  Candidate := NTizginAssetDir('styles');
  if TDirectory.Exists(Candidate) then
    Exit(Candidate);
  Result := '';
end;

function TNTizginAppThemeManager.FindUniThemesDir: string;
var
  Candidate: string;
begin
  Candidate := System.IOUtils.TPath.Combine(NTizginExeDir, 'themes');
  if TDirectory.Exists(Candidate) then
    Exit(Candidate);
  Candidate := NTizginAssetDir('termius');
  if TDirectory.Exists(Candidate) then
    Exit(Candidate);
  Result := '';
end;
function TNTizginAppThemeManager.FindDefaultStyle: string;
var
  Candidate, ThemeDir: string;
begin
  ThemeDir := FindThemesDir;
  if ThemeDir <> '' then
  begin
    Candidate := System.IOUtils.TPath.Combine(ThemeDir, DEFAULT_THEME_FILE);
    if TFile.Exists(Candidate) then
      Exit(Candidate);
  end;
  var Assets := NTizginAssetDir('files');
  if Assets = '' then Exit('');
  Candidate := System.IOUtils.TPath.Combine(Assets, 'winui3.style');
  if TFile.Exists(Candidate) then
    Exit(Candidate);
  Result := '';
end;

procedure TNTizginAppThemeManager.Refresh;
var
  Files: TStringList;
  FileName, ThemeDir: string;
  Item: TNTizginAppThemeInfo;
  Items: TList<TNTizginAppThemeInfo>;
begin
  Items := TList<TNTizginAppThemeInfo>.Create;
  Files := TStringList.Create;
  try
    Item.DisplayName := DEFAULT_THEME_NAME;
    Item.FileName := DEFAULT_THEME_FILE;
    Item.FullPath := FindDefaultStyle;
    ThemeDir := FindThemesDir;
    // Keep the actual file name so lists use the matching YAML palette.
    if (Item.FullPath = '') and (ThemeDir <> '') then
    begin
      FileName := System.IOUtils.TPath.Combine(ThemeDir, BUNDLED_THEME_FILE);
      if TFile.Exists(FileName) then
      begin
        Item.FullPath := FileName;
        Item.FileName := BUNDLED_THEME_FILE;
        Item.DisplayName := System.IOUtils.TPath.GetFileNameWithoutExtension(FileName);
      end;
    end;
    Items.Add(Item);

    if ThemeDir <> '' then
    begin
      for FileName in TDirectory.GetFiles(ThemeDir, '*.style') do
        if not SameText(System.IOUtils.TPath.GetFileName(FileName), Items[0].FileName) then
          Files.Add(FileName);
      Files.Sort;
      for FileName in Files do
      begin
        Item.DisplayName := System.IOUtils.TPath.GetFileNameWithoutExtension(FileName);
        Item.FileName := System.IOUtils.TPath.GetFileName(FileName);
        Item.FullPath := FileName;
        Items.Add(Item);
      end;
    end;
    FThemes := Items.ToArray;
  finally
    Files.Free;
    Items.Free;
  end;
end;

procedure TNTizginAppThemeManager.Log(const AMessage: string);
begin
  TFile.AppendAllText(NTizginDataFile('ntizgin.log'),
    FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + ' [theme] ' + AMessage +
    sLineBreak, TEncoding.UTF8);
end;

function TNTizginAppThemeManager.LoadStyle(const AFileName: string): Boolean;
begin
  if FShuttingDown then
    Exit(False);
  Result := (AFileName <> '') and TFile.Exists(AFileName);
  if not Result then
    Exit;

  RemoveCustomFindStyleResource(
    TStyleBookAccess(FStyleBook).CustomFindStyleResource);
  try
    try
      FStyleBook.LoadFromFile(AFileName);
      TStyleManager.UpdateScenes;
    except
      on E: Exception do
      begin
        Log(Format('Cannot load %s: %s', [AFileName, E.Message]));
        Result := False;
      end;
    end;
  finally
    AddCustomFindStyleResource(
      TStyleBookAccess(FStyleBook).CustomFindStyleResource);
  end;
end;
function TNTizginAppThemeManager.ReadThemeColors: TNTizginAppThemeColors;
var
  Resource, Child: TFmxObject;
  Overlay: TAlphaColor;
  Opacity: Single;
begin
  Result.Background := $FFF3F3F3;
  Result.Surface := $FFFFFFFF;
  Result.Text := $FF202020;
  Result.Accent := $FF3D6FB5;

  Resource := FindTopLevelResource('panelstyle_appbackground');
  if Resource is TShape then
    Result.Background := TShape(Resource).Fill.Color;

  Resource := FindTopLevelResource('panelstyle');
  if Resource is TShape then
  begin
    Overlay := TShape(Resource).Fill.Color;
    Opacity := ((Overlay shr 24) and $FF) / 255;
    Result.Surface := BlendColor(Result.Background, Overlay or $FF000000,
      Opacity);
  end
  else
    Result.Surface := BlendColor(Result.Background, Result.Text, 0.08);

  Resource := FindTopLevelResource('labelstyle');
  if Resource <> nil then
  begin
    Child := Resource.FindStyleResource('text', False);
    if Child is TText then
      Result.Text := TText(Child).TextSettings.FontColor;
  end;

  Resource := FindTopLevelResource('buttonstyle_accent');
  if Resource <> nil then
  begin
    Child := Resource.FindStyleResource('background', False);
    if Child is TShape then
      Result.Accent := TShape(Child).Fill.Color;
  end;
end;

function TNTizginAppThemeManager.SelectedUniThemeFile: string;
var
  ThemeDir, BaseName, Candidate: string;
begin
  Result := '';
  ThemeDir := FindUniThemesDir;
  if ThemeDir = '' then
    Exit;
  BaseName := System.IOUtils.TPath.GetFileNameWithoutExtension(
    FSelectedFileName);
  Candidate := System.IOUtils.TPath.Combine(ThemeDir, BaseName + '.yml');
  if TFile.Exists(Candidate) then
    Result := Candidate;
end;
function TNTizginAppThemeManager.IndexOf(const AFileName: string): Integer;
var
  I: Integer;
begin
  Result := 0;
  if Trim(AFileName) = '' then
    Exit;
  for I := 0 to High(FThemes) do
    if SameText(FThemes[I].FileName, System.IOUtils.TPath.GetFileName(AFileName)) then
      Exit(I);
end;

procedure TNTizginAppThemeManager.BeginShutdown;
begin
  FShuttingDown := True;
  FOnApplied := nil;
end;

function TNTizginAppThemeManager.Apply(const AFileName: string): Boolean;
var
  Index: Integer;
  Path: string;
  Colors: TNTizginAppThemeColors;
begin
  if FShuttingDown then
    Exit(False);
  Index := IndexOf(AFileName);
  Path := FThemes[Index].FullPath;
  Result := LoadStyle(Path);
  if not Result and (Index <> 0) then
  begin
    Log(Format('Theme %s is unavailable; using %s',
      [AFileName, FThemes[0].DisplayName]));
    Index := 0;
    Result := LoadStyle(FThemes[0].FullPath);
  end;
  if not Result then
    Log('Default theme is unavailable; FMX platform style remains active');

  if Result then
  begin
    FSelectedFileName := FThemes[Index].FileName;
    FSettings.AppThemeFile := FSelectedFileName;
    FSettings.Save;
  end;
  Colors := ReadThemeColors;
  if Result then
    Log(Format('Applied %s: background=%.8x surface=%.8x text=%.8x accent=%.8x',
    [FSelectedFileName, Colors.Background, Colors.Surface, Colors.Text,
     Colors.Accent]));
  if Assigned(FOnApplied) then
    FOnApplied(Self, Colors);
end;

procedure TNTizginAppThemeManager.Restore;
begin
  Apply(FSettings.AppThemeFile);
end;

end.
