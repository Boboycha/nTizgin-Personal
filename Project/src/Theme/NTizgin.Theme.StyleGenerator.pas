unit NTizgin.Theme.StyleGenerator;

interface

uses
  System.UITypes,
  FMX.Controls,
  UniList.Theme;

type
  TNTizginThemePalette = record
    AppBackground: TAlphaColor;
    Surface: TAlphaColor;
    SurfaceElevated: TAlphaColor;
    SurfaceHover: TAlphaColor;
    SurfacePressed: TAlphaColor;
    TextPrimary: TAlphaColor;
    TextSecondary: TAlphaColor;
    TextDisabled: TAlphaColor;
    Border: TAlphaColor;
    BorderFocused: TAlphaColor;
    Accent: TAlphaColor;
    AccentHover: TAlphaColor;
    AccentPressed: TAlphaColor;
    AccentDisabled: TAlphaColor;
    AccentText: TAlphaColor;
    SelectionBackground: TAlphaColor;
    SelectionText: TAlphaColor;
    PopupBackground: TAlphaColor;
    PopupText: TAlphaColor;
    ScrollbarTrack: TAlphaColor;
    ScrollbarThumb: TAlphaColor;
    ScrollbarThumbHover: TAlphaColor;
    ScrollbarThumbPressed: TAlphaColor;
    NeutralOverlayBase: TAlphaColor;
    class function FromTheme(const ATheme: TUniThemeDefinition):
      TNTizginThemePalette; static;
  end;

  TNTizginStyleGenerationResult = record
    ColorCount: Integer;
    ChangedColorCount: Integer;
  end;

  TNTizginStyleGenerator = class sealed
  public
    class function GenerateFile(const ADonorStyleFile, ATargetStyleFile: string;
      const ATheme: TUniThemeDefinition): TNTizginStyleGenerationResult; static;
    class function GenerateFileFromYAML(const ADonorStyleFile,
      AThemeYAMLFile, ATargetStyleFile: string):
      TNTizginStyleGenerationResult; static;
    class function LoadStyleBook(const AStyleBook: TStyleBook;
      const ADonorStyleFile: string; const ATheme: TUniThemeDefinition):
      TNTizginStyleGenerationResult; static;
    class function LoadStyleBookFromYAML(const AStyleBook: TStyleBook;
      const ADonorStyleFile, AThemeYAMLFile: string):
      TNTizginStyleGenerationResult; static;
  end;

  TNTizginRuntimeStyleMap = class
  private
    FImpl: TObject;
  public
    constructor Create(const AStyleBook: TStyleBook);
    destructor Destroy; override;
    function Apply(const ATheme: TUniThemeDefinition): Integer;
    function Count: Integer;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Math,
  System.RegularExpressions,
  System.Generics.Collections,
  System.Rtti,
  System.TypInfo,
  FMX.Types,
  FMX.Styles;

type
  TStyleNode = record
    ClassName: string;
    StyleName: string;
    TargetProperty: string;
    Trigger: string;
  end;

  TResolvedColor = record
    Replace: Boolean;
    Color: TAlphaColor;
  end;

  TCachedStyleStream = class
  public
    Data: TBytes;
    Generation: TNTizginStyleGenerationResult;
  end;

var
  GStyleStreamCache: TObjectDictionary<string, TCachedStyleStream>;

function ColorWithAlpha(const AColor: TAlphaColor; const AAlpha: Byte):
  TAlphaColor;
begin
  Result := (TAlphaColor(AAlpha) shl 24) or (AColor and $00FFFFFF);
end;

function AlphaOf(const AColor: TAlphaColor): Byte;
begin
  Result := (AColor shr 24) and $FF;
end;

function RGBOf(const AColor: TAlphaColor): Cardinal;
begin
  Result := AColor and $00FFFFFF;
end;

function ContrastMarkColor(const AColor: TAlphaColor): TAlphaColor;
var
  R, G, B: Integer;
  Luma: Integer;
begin
  R := (AColor shr 16) and $FF;
  G := (AColor shr 8) and $FF;
  B := AColor and $FF;
  Luma := (R * 299 + G * 587 + B * 114) div 1000;
  if Luma >= 96 then
    Result := $FF000000
  else
    Result := $FFFFFFFF;
end;

class function TNTizginThemePalette.FromTheme(
  const ATheme: TUniThemeDefinition): TNTizginThemePalette;
var
  IsDark: Boolean;
begin
  if ATheme = nil then
    raise EArgumentNilException.Create('ATheme');

  IsDark := ATheme.Variant = utvDark;
  Result.AppBackground := ATheme.Background;
  Result.Surface := UniBlendColor(ATheme.Background, ATheme.Foreground,
    IfThen(IsDark, 0.055, 0.025));
  Result.SurfaceHover := UniBlendColor(Result.Surface, ATheme.Foreground,
    IfThen(IsDark, 0.09, 0.055));
  Result.SurfacePressed := UniBlendColor(ATheme.Background,
    ATheme.Selection, 0.72);
  Result.TextPrimary := ATheme.Foreground;
  Result.TextSecondary := UniBlendColor(ATheme.Foreground,
    ATheme.Background, 0.38);
  Result.TextDisabled := ColorWithAlpha(Result.TextSecondary, $66);
  Result.SurfaceElevated := UniBlendColor(ATheme.Background,
    ATheme.TerminalUI, IfThen(IsDark, 0.22, 0.10));
  Result.Border := UniBlendColor(ATheme.Background, ATheme.TerminalUI, 0.48);
  Result.BorderFocused := ATheme.Cursor;
  Result.Accent := ATheme.Cursor;
  Result.AccentHover := ColorWithAlpha(ATheme.Cursor, $E6);
  Result.AccentPressed := ColorWithAlpha(ATheme.Cursor, $CC);
  Result.AccentDisabled := ColorWithAlpha(ATheme.Cursor, $66);
  Result.AccentText := ContrastMarkColor(ATheme.Cursor);
  Result.SelectionBackground := Result.SurfacePressed;
  Result.SelectionText := ATheme.Foreground;
  Result.PopupBackground := Result.SurfaceElevated;
  Result.PopupText := ATheme.Foreground;
  Result.ScrollbarTrack := ColorWithAlpha(ATheme.Background, $33);
  Result.ScrollbarThumb := ColorWithAlpha(ATheme.TerminalUI, $8A);
  Result.ScrollbarThumbHover := ColorWithAlpha(ATheme.TerminalUI, $C8);
  Result.ScrollbarThumbPressed := ATheme.TerminalUI;
  if IsDark then
    Result.NeutralOverlayBase := $FFFFFFFF
  else
    Result.NeutralOverlayBase := $FF000000;
end;

function ContainsText(const AText, APart: string): Boolean;
begin
  Result := Pos(APart, AText) > 0;
end;

function ContainsAny(const AText: string;
  const AParts: array of string): Boolean;
var
  Part: string;
begin
  for Part in AParts do
    if ContainsText(AText, Part) then
      Exit(True);
  Result := False;
end;

function IsTransparent(const AColor: TAlphaColor): Boolean;
begin
  Result := AlphaOf(AColor) = 0;
end;

function IsNeutralTranslucent(const AColor: TAlphaColor): Boolean;
var
  RGB: Cardinal;
begin
  RGB := RGBOf(AColor);
  Result := (AlphaOf(AColor) < $FF) and
    ((RGB = $000000) or (RGB = $FFFFFF));
end;

function PreserveAlpha(const ATarget, ASource: TAlphaColor): TAlphaColor;
begin
  Result := ColorWithAlpha(ATarget, AlphaOf(ASource));
end;

function Replacement(const AColor: TAlphaColor): TResolvedColor;
begin
  Result.Replace := True;
  Result.Color := AColor;
end;

function ReplacementPreservingAlpha(const ATarget,
  ASource: TAlphaColor): TResolvedColor;
begin
  Result := Replacement(PreserveAlpha(ATarget, ASource));
end;

function KeepColor: TResolvedColor;
begin
  Result.Replace := False;
  Result.Color := 0;
end;

function ResolveColor(const AResource, APath, AProperty, ATargetProperty,
  ATrigger: string; const AColor: TAlphaColor; const APalette: TNTizginThemePalette):
  TResolvedColor;
var
  ResourceName, ObjectPath, PropertyName, TargetProperty, Trigger: string;
  PreserveSourceAlpha: Boolean;
  Target: TAlphaColor;
begin
  Result := KeepColor;
  ResourceName := LowerCase(AResource);
  ObjectPath := LowerCase(APath);
  PropertyName := LowerCase(AProperty);
  TargetProperty := LowerCase(ATargetProperty);
  Trigger := LowerCase(ATrigger);
  PreserveSourceAlpha := AlphaOf(AColor) < $FF;

  if IsTransparent(AColor) then
    Exit;

  if IsNeutralTranslucent(AColor) and
     ContainsAny(PropertyName, ['fill.color', 'stroke.color', 'color',
       'startvalue', 'stopvalue']) and
     (ContainsAny(ObjectPath, ['background', 'bg_rest',
       'background_pressed', '[hover]']) or
      ContainsAny(ResourceName, ['button', 'panelstyle', 'edit', 'memo',
        'combobox', 'spinbox', 'listboxitem', 'groupbox'])) then
    Exit(ReplacementPreservingAlpha(APalette.NeutralOverlayBase, AColor));

  if (ResourceName = 'backgroundstyle') and
     (PropertyName = 'fill.color') and
     (ObjectPath.EndsWith('[backgroundstyle]') or
      ObjectPath.EndsWith('[rnd]')) then
    Exit(Replacement(APalette.AppBackground));

  if ResourceName = 'panelstyle_appbackground' then
  begin
    if PropertyName = 'fill.color' then
      Exit(Replacement(APalette.AppBackground));
    if ContainsText(PropertyName, 'stroke') then
      Exit(ReplacementPreservingAlpha(APalette.Border, AColor));
  end;

  if ContainsAny(PropertyName, ['fontcolor', 'hotcolor', 'focusedcolor',
    'normalcolor', 'pressedcolor', 'activecolor', 'inactivecolor',
    'foreground']) then
    Exit(Replacement(APalette.TextPrimary));

  if ContainsText(TargetProperty, 'fontcolor') then
    Exit(Replacement(APalette.TextPrimary));

  if ContainsText(ObjectPath, 'tbrushobject[foreground]') and
     (PropertyName = 'brush.color') then
    Exit(Replacement(APalette.TextPrimary));

  if ContainsAny(ObjectPath, ['selection', 'selected']) or
     ContainsText(PropertyName, 'selection') then
  begin
    if ContainsAny(PropertyName, ['font', 'text']) then
      Exit(Replacement(APalette.SelectionText));
    if PreserveSourceAlpha then
      Exit(ReplacementPreservingAlpha(APalette.SelectionBackground, AColor));
    Exit(Replacement(APalette.SelectionBackground));
  end;

  if ContainsText(ResourceName, 'switch') then
  begin
    if ContainsAny(PropertyName, ['fillon', 'thumbon']) or
       ContainsAny(ObjectPath, ['checked', 'fill_slide', 'true']) then
    begin
      if ContainsText(PropertyName, 'thumbon') then
        Target := APalette.AccentText
      else
        Target := APalette.Accent;
      if PreserveSourceAlpha then
        Exit(ReplacementPreservingAlpha(Target, AColor));
      Exit(Replacement(Target));
    end;
    if ContainsAny(PropertyName, ['thumb.color', 'thumbstroke', 'stroke']) then
    begin
      if PreserveSourceAlpha then
        Exit(ReplacementPreservingAlpha(APalette.Border, AColor));
      Exit(Replacement(APalette.Border));
    end;
  end;

  if ContainsAny(ResourceName, ['trackbar', 'thumbbar', 'progressbar']) then
  begin
    if ContainsAny(ObjectPath, ['highlight', 'indicator', '[hi]',
      'pressed_fill']) or
       ContainsAny(PropertyName, ['startvalue', 'stopvalue']) then
    begin
      if ContainsText(PropertyName, 'stopvalue') then
        Target := APalette.AccentPressed
      else
        Target := APalette.Accent;
      if PreserveSourceAlpha then
        Exit(ReplacementPreservingAlpha(Target, AColor));
      Exit(Replacement(Target));
    end;
    if ContainsAny(ObjectPath, ['track', 'background']) then
    begin
      if IsNeutralTranslucent(AColor) then
        Exit;
      Exit(Replacement(APalette.SurfaceElevated));
    end;
  end;

  if ContainsAny(ResourceName, ['checkbox', 'radiobutton']) then
  begin
    if ContainsAny(ObjectPath, ['background_checked', 'check', 'checked']) or
       (RGBOf(AColor) = $60CDFF) then
    begin
      if ContainsText(PropertyName, 'stopvalue') then
        Target := APalette.AccentHover
      else if ContainsAny(ObjectPath, ['mark', 'glyph']) then
        Target := APalette.AccentText
      else
        Target := APalette.Accent;
      if PreserveSourceAlpha then
        Exit(ReplacementPreservingAlpha(Target, AColor));
      Exit(Replacement(Target));
    end;
    if ContainsText(PropertyName, 'stroke') then
    begin
      if PreserveSourceAlpha then
        Exit(ReplacementPreservingAlpha(APalette.Border, AColor));
      Exit(Replacement(APalette.Border));
    end;
  end;

  if ContainsAny(ResourceName, ['scrollbar', 'thumbstyle']) and
     ContainsAny(ObjectPath, ['thumb', 'background']) then
  begin
    if ContainsText(PropertyName, 'stopvalue') then
      Target := APalette.ScrollbarThumbHover
    else
      Target := APalette.ScrollbarThumb;
    if PreserveSourceAlpha then
      Exit(ReplacementPreservingAlpha(Target, AColor));
    Exit(Replacement(Target));
  end;

  if ContainsAny(ResourceName, ['spinbox', 'memo']) then
  begin
    if ContainsText(ObjectPath, 'bg_focused') then
    begin
      if PreserveSourceAlpha then
        Exit(ReplacementPreservingAlpha(APalette.SurfaceElevated, AColor));
      Exit(Replacement(APalette.SurfaceElevated));
    end;
    if ContainsText(ObjectPath, 'focus') and
       ContainsAny(PropertyName, ['stroke', 'stopvalue']) then
    begin
      if PreserveSourceAlpha then
        Exit(ReplacementPreservingAlpha(APalette.BorderFocused, AColor));
      Exit(Replacement(APalette.BorderFocused));
    end;
    if ContainsAny(ObjectPath, ['buttons', 'items', '[bg]']) then
    begin
      if PreserveSourceAlpha then
        Exit(ReplacementPreservingAlpha(APalette.SurfaceElevated, AColor));
      Exit(Replacement(APalette.SurfaceElevated));
    end;
  end;

  if ContainsText(ResourceName, 'listboxitem') and
     ContainsAny(ObjectPath, ['background', 'selected', 'selection',
       'hover', 'highlight', '[sel]']) then
  begin
    if PreserveSourceAlpha then
      Exit(ReplacementPreservingAlpha(APalette.SelectionBackground, AColor));
    Exit(Replacement(APalette.SelectionBackground));
  end;

  if (ResourceName = 'combopopupstyle') and
     ContainsText(ObjectPath, '[background]') then
  begin
    if PropertyName = 'fill.color' then
      Exit(Replacement(APalette.PopupBackground));
    if ContainsText(PropertyName, 'stroke') then
      Exit(ReplacementPreservingAlpha(APalette.Border, AColor));
  end;

  if ContainsAny(ResourceName, ['listbox', 'combobox']) and
     ContainsAny(ObjectPath, ['popup', 'background', 'content', '[bg]']) then
  begin
    if IsNeutralTranslucent(AColor) then
      Exit;
    Exit(Replacement(APalette.PopupBackground));
  end;

  if ContainsText(ResourceName, 'groupbox') then
  begin
    if ContainsText(PropertyName, 'stroke') then
    begin
      if PreserveSourceAlpha then
        Exit(ReplacementPreservingAlpha(APalette.Border, AColor));
      Exit(Replacement(APalette.Border));
    end;
    if ContainsAny(ObjectPath, ['background', '[bg]']) then
    begin
      if IsNeutralTranslucent(AColor) then
        Exit;
      Exit(Replacement(APalette.Surface));
    end;
  end;

  if ContainsText(ObjectPath, 'tfillrgbeffect') and
     (PropertyName = 'color') then
  begin
    if ContainsAny(ObjectPath, ['checked', 'selected', '[sel]', '[mark]']) or
       ContainsAny(Trigger, ['ischecked=true', 'isselected=true']) then
      Exit(Replacement(APalette.AccentText));
    Exit(ReplacementPreservingAlpha(APalette.TextPrimary, AColor));
  end;

  if TargetProperty <> '' then
  begin
    if ContainsText(TargetProperty, 'stroke.color') and
       ContainsText(Trigger, 'isfocused=true') then
      Exit(ReplacementPreservingAlpha(APalette.BorderFocused, AColor));

    if ContainsText(TargetProperty, 'fill.color') then
    begin
      if ContainsText(Trigger, 'ismouseover=true') then
        Exit(ReplacementPreservingAlpha(APalette.SurfaceHover, AColor));
      if ContainsText(Trigger, 'ispressed=true') then
        Exit(ReplacementPreservingAlpha(APalette.SurfacePressed, AColor));
    end;
  end;
end;

type
  TStyleColorEntry = class
  public
    Instance: TObject;
    Prop: TRttiProperty;
    ResourceName: string;
    ObjectPath: string;
    PropertyName: string;
    TargetProperty: string;
    Trigger: string;
    SourceColor: TAlphaColor;
  end;

  TNTizginRuntimeStyleMapImpl = class
  private
    FContext: TRttiContext;
    FStyleBook: TStyleBook;
    FEntries: TObjectList<TStyleColorEntry>;
    FVisited: TDictionary<TObject, Byte>;
    procedure Build;
    function ReadStringProperty(const AObject: TObject;
      const AName: string): string;
    function IsNestedStyleProperty(const AName: string): Boolean;
    procedure WalkObject(const AObject: TObject; const AResource,
      APath, APrefix, ATargetProperty, ATrigger: string;
      const ADepth: Integer);
    procedure WalkFmxObject(const AObject: TFmxObject;
      const AResource, AParentPath: string);
  public
    constructor Create(const AStyleBook: TStyleBook);
    destructor Destroy; override;
    function Apply(const ATheme: TUniThemeDefinition): Integer;
    function Count: Integer;
  end;

constructor TNTizginRuntimeStyleMapImpl.Create(const AStyleBook: TStyleBook);
begin
  inherited Create;
  if AStyleBook = nil then
    raise EArgumentNilException.Create('AStyleBook');

  FContext := TRttiContext.Create;
  FStyleBook := AStyleBook;
  FEntries := TObjectList<TStyleColorEntry>.Create(True);
  Build;
end;

procedure TNTizginRuntimeStyleMapImpl.Build;
var
  Root: TFmxObject;
  Child: TFmxObject;
  ChildIndex: Integer;
  ResourceName: string;
begin
  FEntries.Clear;
  FreeAndNil(FVisited);
  FVisited := TDictionary<TObject, Byte>.Create;
  try
    Root := FStyleBook.Style;
    if Root <> nil then
      for ChildIndex := 0 to Root.ChildrenCount - 1 do
      begin
        Child := Root.Children[ChildIndex];
        ResourceName := Child.StyleName;
        if ResourceName <> '' then
          WalkFmxObject(Child, ResourceName, '');
      end;
  finally
    FreeAndNil(FVisited);
  end;
end;
destructor TNTizginRuntimeStyleMapImpl.Destroy;
begin
  FVisited.Free;
  FEntries.Free;
  FContext.Free;
  inherited;
end;

function TNTizginRuntimeStyleMapImpl.ReadStringProperty(
  const AObject: TObject; const AName: string): string;
var
  RttiType: TRttiType;
  RttiProp: TRttiProperty;
begin
  Result := '';
  if AObject = nil then
    Exit;
  RttiType := FContext.GetType(AObject.ClassType);
  RttiProp := RttiType.GetProperty(AName);
  if (RttiProp <> nil) and RttiProp.IsReadable and
     (RttiProp.PropertyType.TypeKind in [tkString, tkLString, tkWString,
       tkUString]) then
    Result := RttiProp.GetValue(AObject).AsString;
end;

function TNTizginRuntimeStyleMapImpl.IsNestedStyleProperty(
  const AName: string): Boolean;
begin
  Result := SameText(AName, 'Fill') or SameText(AName, 'Stroke') or
    SameText(AName, 'Brush') or SameText(AName, 'TextSettings') or
    SameText(AName, 'FillOn') or SameText(AName, 'Gradient') or
    SameText(AName, 'Points');
end;

procedure TNTizginRuntimeStyleMapImpl.WalkObject(const AObject: TObject;
  const AResource, APath, APrefix, ATargetProperty, ATrigger: string;
  const ADepth: Integer);
var
  RttiType: TRttiType;
  RttiProp: TRttiProperty;
  Entry: TStyleColorEntry;
  Value: TValue;
  NestedObject: TObject;
  Collection: TCollection;
  ItemIndex: Integer;
  PropertyPath: string;
begin
  if (AObject = nil) or (ADepth > 4) or FVisited.ContainsKey(AObject) then
    Exit;
  FVisited.Add(AObject, 0);

  RttiType := FContext.GetType(AObject.ClassType);
  for RttiProp in RttiType.GetProperties do
  begin
    if RttiProp.IsReadable and RttiProp.IsWritable and
       SameText(RttiProp.PropertyType.Name, 'TAlphaColor') then
    begin
      Entry := TStyleColorEntry.Create;
      Entry.Instance := AObject;
      Entry.Prop := RttiProp;
      Entry.ResourceName := AResource;
      Entry.ObjectPath := APath;
      if APrefix = '' then
        Entry.PropertyName := RttiProp.Name
      else
        Entry.PropertyName := APrefix + '.' + RttiProp.Name;
      Entry.TargetProperty := ATargetProperty;
      Entry.Trigger := ATrigger;
      Entry.SourceColor := TAlphaColor(
        RttiProp.GetValue(AObject).AsOrdinal);
      FEntries.Add(Entry);
    end
    else if (ADepth < 4) and RttiProp.IsReadable and
            IsNestedStyleProperty(RttiProp.Name) and
            (RttiProp.PropertyType.TypeKind = tkClass) then
    begin
      Value := RttiProp.GetValue(AObject);
      if Value.IsObject then
      begin
        NestedObject := Value.AsObject;
        if APrefix = '' then
          PropertyPath := RttiProp.Name
        else
          PropertyPath := APrefix + '.' + RttiProp.Name;
        WalkObject(NestedObject, AResource, APath + '/' +
          NestedObject.ClassName + '[' + LowerCase(RttiProp.Name) + ']',
          PropertyPath, ATargetProperty, ATrigger, ADepth + 1);
      end;
    end;
  end;

  if AObject is TCollection then
  begin
    Collection := TCollection(AObject);
    for ItemIndex := 0 to Collection.Count - 1 do
      WalkObject(Collection.Items[ItemIndex], AResource,
        APath + '/' + Collection.Items[ItemIndex].ClassName,
        APrefix, ATargetProperty, ATrigger, ADepth + 1);
  end;
end;

procedure TNTizginRuntimeStyleMapImpl.WalkFmxObject(
  const AObject: TFmxObject; const AResource, AParentPath: string);
var
  Path: string;
  Child: TFmxObject;
  ChildIndex: Integer;
  TargetProperty: string;
  Trigger: string;
begin
  Path := AParentPath;
  if Path <> '' then
    Path := Path + '/';
  Path := Path + AObject.ClassName;
  if AObject.StyleName <> '' then
    Path := Path + '[' + AObject.StyleName + ']';

  TargetProperty := ReadStringProperty(AObject, 'PropertyName');
  Trigger := ReadStringProperty(AObject, 'Trigger');
  WalkObject(AObject, AResource, Path, '', TargetProperty, Trigger, 0);

  for ChildIndex := 0 to AObject.ChildrenCount - 1 do
  begin
    Child := AObject.Children[ChildIndex];
    WalkFmxObject(Child, AResource, Path);
  end;
end;

function TNTizginRuntimeStyleMapImpl.Apply(
  const ATheme: TUniThemeDefinition): Integer;
var
  Palette: TNTizginThemePalette;
  Entry: TStyleColorEntry;
  Resolved: TResolvedColor;
  CurrentColor: TAlphaColor;
begin
  if ATheme = nil then
    raise EArgumentNilException.Create('ATheme');

  Result := 0;
  Palette := TNTizginThemePalette.FromTheme(ATheme);
  for Entry in FEntries do
  begin
    Resolved := ResolveColor(Entry.ResourceName, Entry.ObjectPath,
      Entry.PropertyName, Entry.TargetProperty, Entry.Trigger,
      Entry.SourceColor, Palette);
    if Resolved.Replace then
    begin
      CurrentColor := TAlphaColor(Entry.Prop.GetValue(
        Entry.Instance).AsOrdinal);
      if CurrentColor <> Resolved.Color then
      begin
        Entry.Prop.SetValue(Entry.Instance,
          TValue.From<TAlphaColor>(Resolved.Color));
        Inc(Result);
      end;
    end;
  end;
  if Result > 0 then
  begin
    TStyleManager.UpdateScenes;
    Build;
  end;
end;

function TNTizginRuntimeStyleMapImpl.Count: Integer;
begin
  Result := FEntries.Count;
end;

constructor TNTizginRuntimeStyleMap.Create(const AStyleBook: TStyleBook);
begin
  inherited Create;
  FImpl := TNTizginRuntimeStyleMapImpl.Create(AStyleBook);
end;

destructor TNTizginRuntimeStyleMap.Destroy;
begin
  FImpl.Free;
  inherited;
end;

function TNTizginRuntimeStyleMap.Apply(
  const ATheme: TUniThemeDefinition): Integer;
begin
  Result := TNTizginRuntimeStyleMapImpl(FImpl).Apply(ATheme);
end;

function TNTizginRuntimeStyleMap.Count: Integer;
begin
  Result := TNTizginRuntimeStyleMapImpl(FImpl).Count;
end;
function ParseStyleColor(const AToken: string;
  out AColor: TAlphaColor): Boolean;
var
  Token: string;
  Value: UInt64;
begin
  Token := Trim(AToken);
  if SameText(Token, 'claWhite') then
    Token := '$FFFFFFFF'
  else if SameText(Token, 'claBlack') then
    Token := '$FF000000'
  else if SameText(Token, 'claNull') then
    Token := '$00000000'
  else if (Length(Token) = 9) and ((Token[1] = 'x') or (Token[1] = '$')) then
    Token := '$' + Copy(Token, 2, 8)
  else
    Exit(False);

  Result := TryStrToUInt64(Token, Value);
  if Result then
    AColor := TAlphaColor(Value);
end;

function StyleColorToken(const AColor: TAlphaColor): string;
begin
  Result := 'x' + IntToHex(AColor, 8);
end;

function LeadingSpaceCount(const AText: string): Integer;
begin
  Result := 0;
  while (Result < Length(AText)) and (AText[Result + 1] = ' ') do
    Inc(Result);
end;

function BuildPath(const AStack: TList<TStyleNode>): string;
var
  Node: TStyleNode;
  Part: string;
begin
  Result := '';
  for Node in AStack do
  begin
    Part := Node.ClassName;
    if Node.StyleName <> '' then
      Part := Part + '[' + Node.StyleName + ']';
    if Result <> '' then
      Result := Result + '/';
    Result := Result + Part;
  end;
end;

procedure MaterializeDefaultColors(var ALines: TArray<string>;
  const APalette: TNTizginThemePalette;
  var AResult: TNTizginStyleGenerationResult);
var
  Output: TList<string>;
  Index: Integer;
  Indent: string;
begin
  Output := TList<string>.Create;
  try
    Index := 0;
    while Index <= High(ALines) do
    begin
      Output.Add(ALines[Index]);
      if SameText(Trim(ALines[Index]), 'StyleName = ''foreground''') and
         (Index < High(ALines)) and
         SameText(Trim(ALines[Index + 1]), 'end') then
      begin
        Indent := Copy(ALines[Index], 1, LeadingSpaceCount(ALines[Index]));
        Output.Add(Indent + 'Brush.Color = ' +
          StyleColorToken(APalette.TextPrimary));
        Inc(AResult.ColorCount);
        Inc(AResult.ChangedColorCount);
      end;
      Inc(Index);
    end;
    ALines := Output.ToArray;
  finally
    Output.Free;
  end;
end;
function TransformStyle(const ADonorStyleFile: string;
  const ATheme: TUniThemeDefinition; out AResult: TNTizginStyleGenerationResult):
  TArray<string>;
var
  Lines: TArray<string>;
  Stack: TList<TStyleNode>;
  Palette: TNTizginThemePalette;
  ObjectMatch, StyleNameMatch, ContextMatch, ColorMatch: TMatch;
  Node: TStyleNode;
  CurrentResource, Path, PropertyName, Token: string;
  AnimationProperty, AnimationTrigger: string;
  PendingTopLevelResource: Boolean;
  Index: Integer;
  SourceColor: TAlphaColor;
  Resolved: TResolvedColor;
begin
  if not FileExists(ADonorStyleFile) then
    raise EFileNotFoundException.CreateFmt('Donor style not found: %s',
      [ADonorStyleFile]);
  if ATheme = nil then
    raise EArgumentNilException.Create('ATheme');

  Lines := TFile.ReadAllLines(ADonorStyleFile, TEncoding.UTF8);
  Palette := TNTizginThemePalette.FromTheme(ATheme);
  Stack := TList<TStyleNode>.Create;
  try
    CurrentResource := '';
    PendingTopLevelResource := False;
    AResult.ColorCount := 0;
    AResult.ChangedColorCount := 0;

    for Index := 0 to High(Lines) do
    begin
      ObjectMatch := TRegEx.Match(Lines[Index],
        '^(?<indent>\s*)(object|inherited)\s+' +
        '((?<name>[A-Za-z0-9_]+)\s*:\s*)?' +
        '(?<class>[A-Za-z0-9_.]+)(\s+\[[^\]]+\])?');
      if ObjectMatch.Success then
      begin
        PendingTopLevelResource :=
          ObjectMatch.Groups['indent'].Value.Length = 2;
        Node.ClassName := ObjectMatch.Groups['class'].Value;
        Node.StyleName := '';
        Node.TargetProperty := '';
        Node.Trigger := '';
        Stack.Add(Node);
      end
      else if TRegEx.IsMatch(Lines[Index], '^\s*end\s*$') then
      begin
        if Stack.Count > 0 then
          Stack.Delete(Stack.Count - 1);
      end
      else
      begin
        StyleNameMatch := TRegEx.Match(Lines[Index],
          '^\s*StyleName\s*=\s*''(?<name>[^'']+)''');
        if StyleNameMatch.Success and (Stack.Count > 0) then
        begin
          Node := Stack[Stack.Count - 1];
          Node.StyleName := StyleNameMatch.Groups['name'].Value;
          Stack[Stack.Count - 1] := Node;
          if PendingTopLevelResource then
          begin
            CurrentResource := Node.StyleName;
            PendingTopLevelResource := False;
          end;
        end;

        ContextMatch := TRegEx.Match(Lines[Index],
          '^\s*(?<prop>PropertyName|Trigger)\s*=\s*''(?<value>[^'']*)''');
        if ContextMatch.Success and (Stack.Count > 0) then
        begin
          Node := Stack[Stack.Count - 1];
          if SameText(ContextMatch.Groups['prop'].Value, 'PropertyName') then
            Node.TargetProperty := ContextMatch.Groups['value'].Value
          else
            Node.Trigger := ContextMatch.Groups['value'].Value;
          Stack[Stack.Count - 1] := Node;
        end;
      end;

      ColorMatch := TRegEx.Match(Lines[Index],
        '^\s*(?<prop>[A-Za-z0-9_.]+)\s*=\s*' +
        '(?<color>(x|\$)[0-9A-Fa-f]{8}|claWhite|claBlack|claNull)\s*$');
      if not ColorMatch.Success then
        Continue;

      PropertyName := ColorMatch.Groups['prop'].Value;
      Token := ColorMatch.Groups['color'].Value;
      if not ParseStyleColor(Token, SourceColor) then
        Continue;

      Inc(AResult.ColorCount);
      Path := BuildPath(Stack);
      AnimationProperty := '';
      AnimationTrigger := '';
      if Stack.Count > 0 then
      begin
        AnimationProperty := Stack[Stack.Count - 1].TargetProperty;
        AnimationTrigger := Stack[Stack.Count - 1].Trigger;
      end;
      Resolved := ResolveColor(CurrentResource, Path, PropertyName,
        AnimationProperty, AnimationTrigger, SourceColor, Palette);
      if Resolved.Replace and (Resolved.Color <> SourceColor) then
      begin
        Lines[Index] := StringReplace(Lines[Index], Token,
          StyleColorToken(Resolved.Color), []);
        Inc(AResult.ChangedColorCount);
      end;
    end;
    MaterializeDefaultColors(Lines, Palette, AResult);
    Result := Lines;
  finally
    Stack.Free;
  end;
end;

class function TNTizginStyleGenerator.GenerateFile(
  const ADonorStyleFile, ATargetStyleFile: string;
  const ATheme: TUniThemeDefinition): TNTizginStyleGenerationResult;
var
  Lines: TArray<string>;
begin
  Lines := TransformStyle(ADonorStyleFile, ATheme, Result);
  ForceDirectories(ExtractFilePath(ATargetStyleFile));
  TFile.WriteAllLines(ATargetStyleFile, Lines, TEncoding.UTF8);
end;

class function TNTizginStyleGenerator.GenerateFileFromYAML(
  const ADonorStyleFile, AThemeYAMLFile,
  ATargetStyleFile: string): TNTizginStyleGenerationResult;
var
  Theme: TUniThemeDefinition;
begin
  Theme := TUniThemeManager.LoadFromYAMLFile(AThemeYAMLFile);
  if Theme = nil then
    raise EFileNotFoundException.CreateFmt('Theme YAML not found: %s',
      [AThemeYAMLFile]);
  try
    Result := GenerateFile(ADonorStyleFile, ATargetStyleFile, Theme);
  finally
    Theme.Free;
  end;
end;
class function TNTizginStyleGenerator.LoadStyleBook(
  const AStyleBook: TStyleBook; const ADonorStyleFile: string;
  const ATheme: TUniThemeDefinition): TNTizginStyleGenerationResult;
var
  Lines: TArray<string>;
  Text: string;
  Stream: TStringStream;
begin
  if AStyleBook = nil then
    raise EArgumentNilException.Create('AStyleBook');

  Lines := TransformStyle(ADonorStyleFile, ATheme, Result);
  Text := string.Join(sLineBreak, Lines) + sLineBreak;
  Stream := TStringStream.Create(Text, TEncoding.UTF8);
  try
    Stream.Position := 0;
    AStyleBook.LoadFromStream(Stream);
  finally
    Stream.Free;
  end;
  TStyleManager.UpdateScenes;
end;

class function TNTizginStyleGenerator.LoadStyleBookFromYAML(
  const AStyleBook: TStyleBook; const ADonorStyleFile,
  AThemeYAMLFile: string): TNTizginStyleGenerationResult;
var
  CacheKey: string;
  Cached: TCachedStyleStream;
  Theme: TUniThemeDefinition;
  Lines: TArray<string>;
  Text: string;
  Stream: TBytesStream;
begin
  if AStyleBook = nil then
    raise EArgumentNilException.Create('AStyleBook');
  if not FileExists(ADonorStyleFile) then
    raise EFileNotFoundException.CreateFmt('Donor style not found: %s',
      [ADonorStyleFile]);
  if not FileExists(AThemeYAMLFile) then
    raise EFileNotFoundException.CreateFmt('Theme YAML not found: %s',
      [AThemeYAMLFile]);

  CacheKey := ExpandFileName(ADonorStyleFile) + '|' +
    IntToStr(DateTimeToFileDate(TFile.GetLastWriteTime(ADonorStyleFile))) + '|' +
    ExpandFileName(AThemeYAMLFile) + '|' +
    IntToStr(DateTimeToFileDate(TFile.GetLastWriteTime(AThemeYAMLFile)));

  if GStyleStreamCache = nil then
    GStyleStreamCache := TObjectDictionary<string, TCachedStyleStream>.Create(
      [doOwnsValues]);

  if not GStyleStreamCache.TryGetValue(CacheKey, Cached) then
  begin
    Theme := TUniThemeManager.LoadFromYAMLFile(AThemeYAMLFile);
    if Theme = nil then
      raise EFileNotFoundException.CreateFmt('Theme YAML not found: %s',
        [AThemeYAMLFile]);
    try
      Cached := TCachedStyleStream.Create;
      Lines := TransformStyle(ADonorStyleFile, Theme, Cached.Generation);
      Text := string.Join(sLineBreak, Lines) + sLineBreak;
      Cached.Data := TEncoding.UTF8.GetBytes(Text);
      GStyleStreamCache.Add(CacheKey, Cached);
    finally
      Theme.Free;
    end;
  end;

  Result := Cached.Generation;
  Stream := TBytesStream.Create(Cached.Data);
  try
    Stream.Position := 0;
    AStyleBook.LoadFromStream(Stream);
  finally
    Stream.Free;
  end;
  TStyleManager.UpdateScenes;
end;

initialization

finalization
  GStyleStreamCache.Free;
end.
