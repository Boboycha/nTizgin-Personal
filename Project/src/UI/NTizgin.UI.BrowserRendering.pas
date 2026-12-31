unit NTizgin.UI.BrowserRendering;

interface

uses System.Classes, FMX.Controls, FMX.Menus, Aelita.WebView.FMX;

type
  TBrowserRenderMenu = class(TPopupMenu)
  private
    FHost: string;
    FView: TAelitaWebView;
    procedure Choose(Sender: TObject);
    procedure ApplyPolicy;
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure Attach(View: TAelitaWebView);
    procedure OpenFor(Anchor: TControl; const URL: string);
  end;

implementation

uses System.SysUtils, System.Types, System.IniFiles, System.Generics.Collections,
  System.Net.URLClient, FMX.Dialogs, Aelita.WebView.Rendering,
  NTizgin.App.Paths, NTizgin.App.Language, NTizgin.Platform.ContextMenu,
  NTizgin.Platform.WebRenderer;

const
  Titles: array[TWebRenderMode] of string =
    ('Обычный режим', 'Быстрый режим', 'Автоматический режим');
  SiteTag = 10;

var
  Menus: TList<TBrowserRenderMenu>;
  DefaultMode: TWebRenderMode;
  Rules: TArray<TWebRenderRule>;

function Settings: TMemIniFile;
begin
  Result := TMemIniFile.Create(NTizginConfigFile('browser-render.ini'), TEncoding.UTF8);
end;

procedure ReadPolicy(Ini: TMemIniFile);
var
  Names: TStringList;
  Name: string;
  N: Integer;
begin
  N := Ini.ReadInteger('Browser', 'Mode', 0);
  if not (N in [0..2]) then N := 0;
  DefaultMode := TWebRenderMode(N);
  Rules := nil;
  Names := TStringList.Create;
  try
    Ini.ReadSection('Sites', Names);
    for Name in Names do
    begin
      N := Ini.ReadInteger('Sites', Name, -1);
      if not (N in [0..2]) then Continue;
      try
        Rules := Rules + [TWebRenderRule.Create(Name, TWebRenderMode(N))];
      except
        on E: EArgumentException do Continue;
      end;
    end;
  finally
    Names.Free;
  end;
end;

constructor TBrowserRenderMenu.Create(AOwner: TComponent);
begin
  inherited;
  if Menus = nil then
  begin
    Menus := TList<TBrowserRenderMenu>.Create;
    try
      var Ini := Settings;
      try
        ReadPolicy(Ini);
      finally
        Ini.Free;
      end;
    except
      DefaultMode := wrNormal;
      Rules := nil;
    end;
  end;
  Menus.Add(Self);
end;

destructor TBrowserRenderMenu.Destroy;
begin
  if Menus <> nil then
  begin
    Menus.Remove(Self);
    if Menus.Count = 0 then FreeAndNil(Menus);
  end;
  inherited;
end;

procedure TBrowserRenderMenu.Notification(AComponent: TComponent; Operation: TOperation);
begin
  if (Operation = opRemove) and (AComponent = FView) then FView := nil;
  inherited;
end;

procedure TBrowserRenderMenu.Attach(View: TAelitaWebView);
begin
  FView := View;
  View.FreeNotification(Self);
  ApplyPolicy;
end;

procedure TBrowserRenderMenu.ApplyPolicy;
var
  Renderer: TWebRenderer;
  Rule: TWebRenderRule;
begin
  if (FView = nil) or (csDestroying in FView.ComponentState) then Exit;
  Renderer := wgrUnknown;
  if DefaultMode = wrAuto then Renderer := DesktopWebRenderer
  else for Rule in Rules do
    if Rule.Mode = wrAuto then
    begin
      Renderer := DesktopWebRenderer;
      Break;
    end;
  FView.ConfigureRendering(DefaultMode, Rules, Renderer);
end;

procedure TBrowserRenderMenu.Choose(Sender: TObject);
var
  N: Integer;
  Item: TBrowserRenderMenu;
begin
  N := TMenuItem(Sender).Tag;
  try
    var Ini := Settings;
    try
      if N < SiteTag then Ini.WriteInteger('Browser', 'Mode', N)
      else if N = SiteTag then Ini.DeleteKey('Sites', FHost)
      else Ini.WriteInteger('Sites', FHost, N - SiteTag - 1);
      Ini.UpdateFile;
      ReadPolicy(Ini);
    finally
      Ini.Free;
    end;
  except
    ShowMessage(UiText('Не удалось сохранить режим'));
    Exit;
  end;
  for Item in Menus do Item.ApplyPolicy;
end;

procedure TBrowserRenderMenu.OpenFor(Anchor: TControl; const URL: string);
var
  Mode: TWebRenderMode;
  Rule: TWebRenderRule;
  Selected: Integer;

  procedure AddEntry(const Caption: string; Value: Integer; Checked: Boolean);
  var Entry: TMenuItem;
  begin
    Entry := TMenuItem.Create(Self);
    Entry.Text := Caption;
    Entry.Tag := Value;
    Entry.IsChecked := Checked;
    Entry.Enabled := Value >= 0;
    if Entry.Enabled then Entry.OnClick := Choose;
    AddObject(Entry);
  end;

begin
  Clear;
  FHost := '';
  try
    FHost := TWebRenderRule.Create(TURI.Create(URL).Host, wrNormal).Host;
  except
    on E: EArgumentException do FHost := '';
    on E: ENetURIException do FHost := '';
  end;
  AddEntry(UiText('Режим для всех сайтов'), -1, False);
  for Mode := Low(TWebRenderMode) to High(TWebRenderMode) do
    AddEntry(UiText(Titles[Mode]), Ord(Mode), Mode = DefaultMode);
  if FHost <> '' then
  begin
    Selected := SiteTag;
    for Rule in Rules do
      if Rule.Host = FHost then Selected := SiteTag + 1 + Ord(Rule.Mode);
    AddEntry(FHost, -1, False);
    AddEntry(UiText('Общий режим'), SiteTag, Selected = SiteTag);
    for Mode := Low(TWebRenderMode) to High(TWebRenderMode) do
      AddEntry(UiText(Titles[Mode]), SiteTag + 1 + Ord(Mode), Selected = SiteTag + 1 + Ord(Mode));
  end;
  ShowNTizginContextMenu(Self, Anchor, Anchor.LocalToScreen(PointF(0, Anchor.Height)));
end;

end.
