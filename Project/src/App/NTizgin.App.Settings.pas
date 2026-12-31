unit NTizgin.App.Settings;

interface

uses
  NTizgin.App.Language,
  System.Generics.Collections;

type
  TNTizginAppearanceMode = (amClassic, amThemeGlass, amAmber, amAurora, amOrchid);


  TNTizginMachineConfig = class
  private
    FUpdateManifestUrl: string;
    FFileName: string;
  public
    constructor Create;
    procedure Load;

    property UpdateManifestUrl: string read FUpdateManifestUrl;
    property FileName: string read FFileName;
  end;

  TNTizginUserSettings = class
  private
    FLastSub: string;
    FLastUsername: string;
    FAppearanceMode: TNTizginAppearanceMode;
    FAppThemeFile: string;
    FUILanguage: TUILanguage;
    FUIScale: Single;
    FSFTPPathHistory: TDictionary<string, TArray<string>>;
    FFileName: string;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Load;
    procedure Save;
    function GetSFTPPathHistory(const AKey: string): TArray<string>;
    procedure SetSFTPPathHistory(const AKey: string;
      const AHistory: TArray<string>);

    property LastSub: string read FLastSub write FLastSub;
    property LastUsername: string read FLastUsername write FLastUsername;
    property AppearanceMode: TNTizginAppearanceMode read FAppearanceMode write FAppearanceMode;
    property AppThemeFile: string read FAppThemeFile write FAppThemeFile;
    property UILanguage: TUILanguage read FUILanguage write FUILanguage;
    property UIScale: Single read FUIScale write FUIScale;
    property FileName: string read FFileName;
  end;

function NTizginDefaultUpdateManifestUrl: string;

implementation

uses
  System.SysUtils, System.Classes, System.JSON, System.IOUtils,
  NTizgin.App.Paths;

const
  MACHINE_FILE_NAME = 'ntizgin.machine.json';
  SETTINGS_FILE_NAME = 'ntizgin.settings.json';
  JSON_UPDATE_MANIFEST_URL = 'updateManifestUrl';
  JSON_LAST_SUB = 'lastSub';
  JSON_LAST_USERNAME = 'lastUsername';
  JSON_APP_THEME_FILE = 'appThemeFile';
  JSON_APPEARANCE = 'appearanceMode';
  AppearanceNames: array[TNTizginAppearanceMode] of string =
    ('classic', 'glass', 'glass-amber', 'glass-aurora', 'glass-orchid');
  JSON_UI_LANGUAGE = 'uiLanguage';
  JSON_UI_SCALE = 'uiScale';
  JSON_SFTP_PATH_HISTORY = 'sftpPathHistory';


function NTizginDefaultUpdateManifestUrl: string;
begin
  Result := '';
end;

constructor TNTizginMachineConfig.Create;
begin
  inherited Create;
  FFileName := NTizginMachineFile(MACHINE_FILE_NAME);
  if not TFile.Exists(FFileName) then
    FFileName := TPath.Combine(NTizginApplicationDir, 'markaz.machine.json');
end;

procedure TNTizginMachineConfig.Load;
var
  Value: TJSONValue;
  Obj: TJSONObject;
begin
  FUpdateManifestUrl := '';
  Exit;
  if not TFile.Exists(FFileName) then
    Exit;

  Value := TJSONObject.ParseJSONValue(TFile.ReadAllText(FFileName, TEncoding.UTF8));
  try
    Obj := Value as TJSONObject;
    if Obj = nil then
      raise Exception.Create('ntizgin.machine.json: некорректный JSON');
    if Obj.GetValue(JSON_UPDATE_MANIFEST_URL) <> nil then
      FUpdateManifestUrl := Obj.GetValue<string>(JSON_UPDATE_MANIFEST_URL);
  finally
    Value.Free;
  end;
end;


constructor TNTizginUserSettings.Create;
begin
  inherited Create;
  FFileName := NTizginConfigFile(SETTINGS_FILE_NAME);
  FSFTPPathHistory := TDictionary<string, TArray<string>>.Create;
  FUILanguage := ulRussian;
  FUIScale := 1.0;
end;

destructor TNTizginUserSettings.Destroy;
begin
  FSFTPPathHistory.Free;
  inherited;
end;

procedure TNTizginUserSettings.Load;
var
  Value: TJSONValue;
  Obj: TJSONObject;
  HistoryObj: TJSONObject;
  Pair: TJSONPair;
  Arr: TJSONArray;
  I: Integer;
  Items: TArray<string>;
begin
  FLastSub := '';
  FLastUsername := '';
  FAppThemeFile := '';
  FAppearanceMode := amClassic;
  FUILanguage := ulRussian;
  FUIScale := 1.0;
  FSFTPPathHistory.Clear;
  if not TFile.Exists(FFileName) then
    Exit;

  Value := TJSONObject.ParseJSONValue(TFile.ReadAllText(FFileName, TEncoding.UTF8));
  try
    Obj := Value as TJSONObject;
    if Obj = nil then
      Exit;
    if Obj.GetValue(JSON_LAST_SUB) <> nil then
      FLastSub := Obj.GetValue<string>(JSON_LAST_SUB);
    if Obj.GetValue(JSON_LAST_USERNAME) <> nil then
      FLastUsername := Obj.GetValue<string>(JSON_LAST_USERNAME);
    if Obj.GetValue(JSON_APP_THEME_FILE) <> nil then
      FAppThemeFile := Obj.GetValue<string>(JSON_APP_THEME_FILE);
    if Obj.GetValue(JSON_APPEARANCE) is TJSONString then
      for var Mode := Low(TNTizginAppearanceMode) to High(TNTizginAppearanceMode) do
        if Obj.GetValue(JSON_APPEARANCE).Value = AppearanceNames[Mode] then
          FAppearanceMode := Mode;
    if Obj.GetValue(JSON_UI_LANGUAGE) is TJSONString then
      FUILanguage := ParseLanguage(Obj.GetValue(JSON_UI_LANGUAGE).Value);
    if Obj.GetValue(JSON_UI_SCALE) <> nil then
      FUIScale := Obj.GetValue<Single>(JSON_UI_SCALE);
    if (FUIScale < 1.0) or (FUIScale > 2.0) then
      FUIScale := 1.0;
    HistoryObj := Obj.GetValue(JSON_SFTP_PATH_HISTORY) as TJSONObject;
    if HistoryObj <> nil then
      for Pair in HistoryObj do
        if Pair.JsonValue is TJSONArray then
        begin
          Arr := TJSONArray(Pair.JsonValue);
          SetLength(Items, Arr.Count);
          for I := 0 to Arr.Count - 1 do
            Items[I] := Arr.Items[I].Value;
          FSFTPPathHistory.AddOrSetValue(Pair.JsonString.Value, Items);
        end;
  finally
    Value.Free;
  end;
end;

procedure TNTizginUserSettings.Save;
var
  Obj: TJSONObject;
  HistoryObj: TJSONObject;
  Arr: TJSONArray;
  Pair: TPair<string, TArray<string>>;
  Path: string;
begin
  Obj := TJSONObject.Create;
  try
    if FLastSub <> '' then
      Obj.AddPair(JSON_LAST_SUB, FLastSub);
    if FLastUsername <> '' then
      Obj.AddPair(JSON_LAST_USERNAME, FLastUsername);
    if FAppThemeFile <> '' then
      Obj.AddPair(JSON_APP_THEME_FILE, FAppThemeFile);
    Obj.AddPair(JSON_APPEARANCE, AppearanceNames[FAppearanceMode]);
    Obj.AddPair(JSON_UI_LANGUAGE, LanguageCodes[FUILanguage]);
    Obj.AddPair(JSON_UI_SCALE, TJSONNumber.Create(FUIScale));
    HistoryObj := TJSONObject.Create;
    for Pair in FSFTPPathHistory do
    begin
      Arr := TJSONArray.Create;
      for Path in Pair.Value do
        if Trim(Path) <> '' then
          Arr.Add(Path);
      if Arr.Count > 0 then
        HistoryObj.AddPair(Pair.Key, Arr)
      else
        Arr.Free;
    end;
    if HistoryObj.Count > 0 then
      Obj.AddPair(JSON_SFTP_PATH_HISTORY, HistoryObj)
    else
      HistoryObj.Free;
    TFile.WriteAllText(FFileName, Obj.ToJSON, TEncoding.UTF8);
  finally
    Obj.Free;
  end;
end;

function TNTizginUserSettings.GetSFTPPathHistory(
  const AKey: string): TArray<string>;
begin
  Result := nil;
  if (Trim(AKey) = '') or (FSFTPPathHistory = nil) then
    Exit;
  FSFTPPathHistory.TryGetValue(AKey, Result);
end;

procedure TNTizginUserSettings.SetSFTPPathHistory(const AKey: string;
  const AHistory: TArray<string>);
begin
  if (Trim(AKey) = '') or (FSFTPPathHistory = nil) then
    Exit;
  if Length(AHistory) = 0 then
    FSFTPPathHistory.Remove(AKey)
  else
    FSFTPPathHistory.AddOrSetValue(AKey, Copy(AHistory));
end;

end.
