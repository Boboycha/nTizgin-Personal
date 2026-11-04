unit NTizgin.Style.SemanticRecolor;

interface

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Math,
  System.RegularExpressions,
  System.TypInfo,
  System.Generics.Collections;

type
  TSemanticThemeRole = (
    trBackground, trSurface, trSurfaceElevated, trSurfaceHover,
    trSurfacePressed, trTextPrimary, trTextSecondary, trTextDisabled,
    trSelectionBackground, trSelectionText, trAccent, trAccentHover,
    trAccentPressed, trAccentDisabled, trAccentText, trBorder,
    trBorderFocused, trPopupBackground, trPopupText, trScrollbarTrack,
    trScrollbarThumb, trScrollbarThumbHover, trScrollbarThumbPressed,
    trStatusCriticalBg, trStatusCriticalText, trStatusSuccessBg,
    trStatusSuccessText, trStatusWarningBg, trStatusWarningText,
    trStatusInfoBg, trStatusInfoText
  );

  TSemanticRecolorStats = record
    TotalOccurrences: Integer;
    RemappedOccurrences: Integer;
    UnchangedOccurrences: Integer;
    RoleCounts: array[TSemanticThemeRole] of Integer;
  end;

  TSemanticStyleRecolor = class
  private type
    TStyleNode = class
    private
      FObjectName: string;
      FClassName: string;
      FParent: TStyleNode;
      FProps: TDictionary<string, string>;
    public
      constructor Create(const AObjectName, AClassName: string;
        AParent: TStyleNode);
      destructor Destroy; override;
      function GetProp(const AName: string): string;
      property ClassName: string read FClassName;
      property Parent: TStyleNode read FParent;
      property Props: TDictionary<string, string> read FProps;
    end;

    TColorOccurrence = record
      LineIndex: Integer;
      Node: TStyleNode;
      PropName: string;
      Alpha: string;
      RGB: string;
    end;

    TThemePalette = record
      Colors: array[TSemanticThemeRole] of string;
      function ColorOf(ARole: TSemanticThemeRole): string;
    end;
  private
    class function LoadFlatYaml(const AFileName: string):
      TDictionary<string, string>; static;
    class function RequiredValue(const AMap: TDictionary<string, string>;
      const AKey: string): string; static;
    class function NormalizeHex(const AColor: string): string; static;
    class function HexToRGB(const AHex: string; out R, G, B: Double): Boolean; static;
    class function RGBToHex(R, G, B: Double): string; static;
    class function Blend(const A, B: string; T: Double): string; static;
    class function Luminance(const AColor: string): Double; static;
    class function ContrastText(const ABg, ALight, ADark: string): string; static;
    class function BuildPalette(const AMap: TDictionary<string, string>):
      TThemePalette; static;

    class procedure ParseObjectHeader(const S: string;
      out AName, AClassName: string); static;
    class procedure ParseStyle(const ALines: TArray<string>;
      ANodes: TObjectList<TStyleNode>;
      AOccurrences: TList<TColorOccurrence>); static;
    class function StyleChain(ANode: TStyleNode): TArray<string>; static;
    class function ClassChain(ANode: TStyleNode): TArray<string>; static;
    class function AnyIn(const AChain: TArray<string>;
      const AKeys: array of string): Boolean; static;
    class function IsTextClass(const S: string): Boolean; static;
    class function IsNeutralTint(const ARGB: string): Boolean; static;
    class function TryClassify(ANode: TStyleNode; const AProp, AAlpha,
      ARGB: string; out ARole: TSemanticThemeRole): Boolean; static;
    class function ReplaceFirst(const S, OldValue, NewValue: string): string; static;
    class function RoleName(ARole: TSemanticThemeRole): string; static;
  public
    class procedure Generate(const ASourceStyleFile, ASchemeYamlFile,
      AOutputStyleFile: string; out AStats: TSemanticRecolorStats); static;
    class function StatsToText(const AStats: TSemanticRecolorStats;
      const AOutputStyleFile: string): string; static;
  end;

implementation

{ TStyleNode }

constructor TSemanticStyleRecolor.TStyleNode.Create(
  const AObjectName, AClassName: string; AParent: TStyleNode);
begin
  inherited Create;
  FObjectName := AObjectName;
  FClassName := AClassName;
  FParent := AParent;
  FProps := TDictionary<string, string>.Create;
end;

destructor TSemanticStyleRecolor.TStyleNode.Destroy;
begin
  FProps.Free;
  inherited;
end;

function TSemanticStyleRecolor.TStyleNode.GetProp(const AName: string): string;
begin
  if not FProps.TryGetValue(AName, Result) then
    Result := '';
end;

function TSemanticStyleRecolor.TThemePalette.ColorOf(
  ARole: TSemanticThemeRole): string;
begin
  Result := Colors[ARole];
end;

{ YAML }

class function TSemanticStyleRecolor.LoadFlatYaml(
  const AFileName: string): TDictionary<string, string>;
var
  L, Key, Value: string;
  P, CommentPos: Integer;
begin
  if not TFile.Exists(AFileName) then
    raise EFileNotFoundException.CreateFmt('Theme file not found: %s', [AFileName]);

  Result := TDictionary<string, string>.Create;
  for L in TFile.ReadAllLines(AFileName, TEncoding.UTF8) do
  begin
    L := Trim(L);
    if (L = '') or L.StartsWith('#') or L.StartsWith('---') then
      Continue;
    P := Pos(':', L);
    if P <= 1 then
      Continue;
    Key := Trim(Copy(L, 1, P - 1));
    Value := Trim(Copy(L, P + 1, MaxInt));
    CommentPos := Pos(' #', Value);
    if CommentPos > 0 then
      Value := Trim(Copy(Value, 1, CommentPos - 1));
    if (Length(Value) >= 2) and
       (((Value[1] = '"') and (Value[Length(Value)] = '"')) or
        ((Value[1] = '''') and (Value[Length(Value)] = ''''))) then
      Value := Copy(Value, 2, Length(Value) - 2);
    Result.AddOrSetValue(Key, Value);
  end;
end;

class function TSemanticStyleRecolor.RequiredValue(
  const AMap: TDictionary<string, string>; const AKey: string): string;
begin
  if not AMap.TryGetValue(AKey, Result) or (Trim(Result) = '') then
    raise EConvertError.CreateFmt('Required theme key is missing: %s', [AKey]);
end;

{ Color math }

class function TSemanticStyleRecolor.NormalizeHex(const AColor: string): string;
begin
  Result := Trim(AColor);
  if Result.StartsWith('#') then
    Delete(Result, 1, 1);
  if Length(Result) < 6 then
    raise EConvertError.CreateFmt('Invalid RGB color: %s', [AColor]);
  Result := UpperCase(Copy(Result, 1, 6));
end;

class function TSemanticStyleRecolor.HexToRGB(const AHex: string;
  out R, G, B: Double): Boolean;
var
  H: string;
  RV, GV, BV: Integer;
begin
  Result := False;
  H := NormalizeHex(AHex);
  if not TryStrToInt('$' + Copy(H, 1, 2), RV) then Exit;
  if not TryStrToInt('$' + Copy(H, 3, 2), GV) then Exit;
  if not TryStrToInt('$' + Copy(H, 5, 2), BV) then Exit;
  R := RV / 255;
  G := GV / 255;
  B := BV / 255;
  Result := True;
end;

class function TSemanticStyleRecolor.RGBToHex(R, G, B: Double): string;
  function ByteHex(V: Double): string;
  begin
    Result := IntToHex(EnsureRange(Round(V * 255), 0, 255), 2);
  end;
begin
  Result := ByteHex(R) + ByteHex(G) + ByteHex(B);
end;

class function TSemanticStyleRecolor.Blend(const A, B: string;
  T: Double): string;
var
  R1, G1, B1, R2, G2, B2: Double;
begin
  if not HexToRGB(A, R1, G1, B1) then
    raise EConvertError.CreateFmt('Invalid color: %s', [A]);
  if not HexToRGB(B, R2, G2, B2) then
    raise EConvertError.CreateFmt('Invalid color: %s', [B]);
  T := EnsureRange(T, 0.0, 1.0);
  Result := RGBToHex(R1 + (R2 - R1) * T,
    G1 + (G2 - G1) * T, B1 + (B2 - B1) * T);
end;

class function TSemanticStyleRecolor.Luminance(const AColor: string): Double;
var
  R, G, B: Double;
begin
  HexToRGB(AColor, R, G, B);
  Result := 0.2126 * R + 0.7152 * G + 0.0722 * B;
end;

class function TSemanticStyleRecolor.ContrastText(const ABg, ALight,
  ADark: string): string;
begin
  if Luminance(ABg) > 0.55 then
    Result := NormalizeHex(ADark)
  else
    Result := NormalizeHex(ALight);
end;

class function TSemanticStyleRecolor.BuildPalette(
  const AMap: TDictionary<string, string>): TThemePalette;
var
  BG, FG, UI, ACC, ACCHI, SEL: string;
begin
  BG := RequiredValue(AMap, 'background');
  FG := RequiredValue(AMap, 'foreground');
  UI := RequiredValue(AMap, 'terminal_ui');
  ACC := RequiredValue(AMap, 'color_05');
  ACCHI := RequiredValue(AMap, 'color_13');
  SEL := NormalizeHex(RequiredValue(AMap, 'selection'));

  Result.Colors[trBackground] := NormalizeHex(BG);
  Result.Colors[trSurface] := Blend(BG, UI, 0.15);
  Result.Colors[trSurfaceElevated] := Blend(BG, UI, 0.32);
  Result.Colors[trSurfaceHover] := Blend(BG, UI, 0.24);
  Result.Colors[trSurfacePressed] := Blend(BG, '#000000', 0.18);
  Result.Colors[trTextPrimary] := NormalizeHex(FG);
  Result.Colors[trTextSecondary] := NormalizeHex(UI);
  Result.Colors[trTextDisabled] := Blend(FG, BG, 0.55);
  Result.Colors[trSelectionBackground] := SEL;
  Result.Colors[trSelectionText] := ContrastText(SEL, FG, BG);
  Result.Colors[trAccent] := NormalizeHex(ACC);
  Result.Colors[trAccentHover] := NormalizeHex(ACCHI);
  Result.Colors[trAccentPressed] := Blend(ACC, '#000000', 0.20);
  Result.Colors[trAccentDisabled] := Blend(ACC, BG, 0.50);
  Result.Colors[trAccentText] := ContrastText(ACC, FG, BG);
  Result.Colors[trBorder] := Blend(UI, BG, 0.50);
  Result.Colors[trBorderFocused] := NormalizeHex(ACC);
  Result.Colors[trPopupBackground] := Blend(BG, UI, 0.32);
  Result.Colors[trPopupText] := NormalizeHex(FG);
  Result.Colors[trScrollbarTrack] := Blend(BG, UI, 0.15);
  Result.Colors[trScrollbarThumb] := NormalizeHex(UI);
  Result.Colors[trScrollbarThumbHover] := Blend(UI, '#FFFFFF', 0.20);
  Result.Colors[trScrollbarThumbPressed] := NormalizeHex(ACC);
  Result.Colors[trStatusCriticalBg] := Blend(RequiredValue(AMap, 'color_02'), BG, 0.30);
  Result.Colors[trStatusCriticalText] := NormalizeHex(RequiredValue(AMap, 'color_10'));
  Result.Colors[trStatusSuccessBg] := Blend(RequiredValue(AMap, 'color_03'), BG, 0.30);
  Result.Colors[trStatusSuccessText] := NormalizeHex(RequiredValue(AMap, 'color_11'));
  Result.Colors[trStatusWarningBg] := Blend(RequiredValue(AMap, 'color_04'), BG, 0.30);
  Result.Colors[trStatusWarningText] := NormalizeHex(RequiredValue(AMap, 'color_12'));
  Result.Colors[trStatusInfoBg] := Blend(ACC, BG, 0.30);
  Result.Colors[trStatusInfoText] := NormalizeHex(ACCHI);
end;

{ Parser }

class procedure TSemanticStyleRecolor.ParseObjectHeader(const S: string;
  out AName, AClassName: string);
var
  T: string;
  P: Integer;
begin
  T := Trim(S);
  if T.StartsWith('object ') then Delete(T, 1, 7)
  else if T.StartsWith('inherited ') then Delete(T, 1, 10);
  P := Pos(':', T);
  if P > 0 then
  begin
    AName := Trim(Copy(T, 1, P - 1));
    AClassName := Trim(Copy(T, P + 1, MaxInt));
  end
  else
  begin
    AName := T;
    AClassName := '';
  end;
end;

class procedure TSemanticStyleRecolor.ParseStyle(
  const ALines: TArray<string>; ANodes: TObjectList<TStyleNode>;
  AOccurrences: TList<TColorOccurrence>);
var
  Root, Node, Target: TStyleNode;
  Stack: TList<TStyleNode>;
  I, J, Pops, P: Integer;
  S, Key, Value, ObjName, ClassName: string;
  M: TMatch;
  Occ: TColorOccurrence;
begin
  Root := TStyleNode.Create('ROOT', 'ROOT', nil);
  ANodes.Add(Root);
  Stack := TList<TStyleNode>.Create;
  try
    Stack.Add(Root);
    for I := 0 to High(ALines) do
    begin
      S := Trim(ALines[I]);
      if S = '' then Continue;

      if S.StartsWith('object ') or S.StartsWith('inherited ') then
      begin
        ParseObjectHeader(S, ObjName, ClassName);
        J := Stack.Count - 1;
        Target := Stack[J];
        while (Target = nil) and (J > 0) do
        begin
          Dec(J);
          Target := Stack[J];
        end;
        Node := TStyleNode.Create(ObjName, ClassName, Target);
        ANodes.Add(Node);
        Stack.Add(Node);
      end
      else if SameText(S, 'item') then
      begin
        J := Stack.Count - 1;
        Target := Stack[J];
        while (Target = nil) and (J > 0) do
        begin
          Dec(J);
          Target := Stack[J];
        end;
        Node := TStyleNode.Create('', 'item', Target);
        ANodes.Add(Node);
        Stack.Add(Node);
      end
      else if S.EndsWith('= <') or S.EndsWith('=<') then
        Stack.Add(nil)
      else if SameText(S, 'end') or SameText(S, 'end>') then
      begin
        if SameText(S, 'end>') then Pops := 2 else Pops := 1;
        while (Pops > 0) and (Stack.Count > 1) do
        begin
          Stack.Delete(Stack.Count - 1);
          Dec(Pops);
        end;
      end
      else
      begin
        P := Pos('=', S);
        if P <= 0 then Continue;
        Key := Trim(Copy(S, 1, P - 1));
        Value := Trim(Copy(S, P + 1, MaxInt));
        J := Stack.Count - 1;
        Target := Stack[J];
        while (Target = nil) and (J > 0) do
        begin
          Dec(J);
          Target := Stack[J];
        end;
        if Target = nil then Continue;
        Target.Props.AddOrSetValue(Key, Value);
        M := TRegEx.Match(Value, '^x([0-9A-Fa-f]{2})([0-9A-Fa-f]{6})$');
        if M.Success then
        begin
          Occ.LineIndex := I;
          Occ.Node := Target;
          Occ.PropName := Key;
          Occ.Alpha := UpperCase(M.Groups[1].Value);
          Occ.RGB := UpperCase(M.Groups[2].Value);
          AOccurrences.Add(Occ);
        end;
      end;
    end;
  finally
    Stack.Free;
  end;
end;

class function TSemanticStyleRecolor.StyleChain(
  ANode: TStyleNode): TArray<string>;
var
  L: TList<string>;
  S: string;
begin
  L := TList<string>.Create;
  try
    while (ANode <> nil) and not SameText(ANode.ClassName, 'ROOT') do
    begin
      S := LowerCase(ANode.GetProp('StyleName').Replace('''', '').Replace('"', ''));
      if S <> '' then L.Add(S);
      ANode := ANode.Parent;
    end;
    Result := L.ToArray;
  finally
    L.Free;
  end;
end;

class function TSemanticStyleRecolor.ClassChain(
  ANode: TStyleNode): TArray<string>;
var
  L: TList<string>;
begin
  L := TList<string>.Create;
  try
    while (ANode <> nil) and not SameText(ANode.ClassName, 'ROOT') do
    begin
      L.Add(ANode.ClassName);
      ANode := ANode.Parent;
    end;
    Result := L.ToArray;
  finally
    L.Free;
  end;
end;

class function TSemanticStyleRecolor.AnyIn(const AChain: TArray<string>;
  const AKeys: array of string): Boolean;
var
  N, K: string;
begin
  for N in AChain do
    for K in AKeys do
      if Pos(LowerCase(K), LowerCase(N)) > 0 then Exit(True);
  Result := False;
end;

class function TSemanticStyleRecolor.IsTextClass(const S: string): Boolean;
begin
  Result := SameText(S, 'TText') or SameText(S, 'TGlyph') or SameText(S, 'TPath');
end;

class function TSemanticStyleRecolor.IsNeutralTint(const ARGB: string): Boolean;
var
  R, G, B, MaxC, MinC, L, Sat: Double;
begin
  if not HexToRGB(ARGB, R, G, B) then Exit(False);
  MaxC := Max(R, Max(G, B));
  MinC := Min(R, Min(G, B));
  L := (MaxC + MinC) / 2;
  if SameValue(MaxC, MinC) then Sat := 0
  else if L <= 0.5 then Sat := (MaxC - MinC) / (MaxC + MinC)
  else Sat := (MaxC - MinC) / (2 - MaxC - MinC);
  Result := (Sat < 0.12) and ((L > 0.88) or (L < 0.10));
end;

class function TSemanticStyleRecolor.TryClassify(ANode: TStyleNode;
  const AProp, AAlpha, ARGB: string; out ARole: TSemanticThemeRole): Boolean;
var
  Chain, Classes: TArray<string>;
  Trigger, PropName, CurrentClass: string;
  IsAnim, DisabledCtx, TextLike, AccentCtx: Boolean;
  function Has(const Keys: array of string): Boolean;
  begin
    Result := AnyIn(Chain, Keys);
  end;
begin
  Result := False;
  if SameText(AAlpha, '00') then Exit;

  Chain := StyleChain(ANode);
  Classes := ClassChain(ANode);
  if Length(Classes) > 0 then CurrentClass := Classes[0] else CurrentClass := '';
  Trigger := LowerCase(ANode.GetProp('Trigger').Replace('''', ''));
  IsAnim := SameText(ANode.ClassName, 'TColorAnimation') or
    SameText(ANode.ClassName, 'TFloatAnimation');
  if IsAnim then
  begin
    PropName := ANode.GetProp('PropertyName').Replace('''', '');
    if PropName = '' then PropName := AProp;
  end
  else
    PropName := AProp;

  DisabledCtx := Has(['disabled']) or (Pos('isenabled=false', Trigger) > 0);
  TextLike := SameText(PropName, 'TextSettings.FontColor') or
    Has(['foreground']) or IsTextClass(CurrentClass);

  if (SameText(PropName, 'Fill.Color') or SameText(PropName, 'Color')) and
     (StrToInt('$' + AAlpha) < $40) and IsNeutralTint(ARGB) then Exit;

  if DisabledCtx then
  begin
    if TextLike then ARole := trTextDisabled
    else if Has(['accent','checked','switch','progress','indicator']) then
      ARole := trAccentDisabled
    else ARole := trBorder;
    Exit(True);
  end;

  if Has(['selection','selected']) or (Pos('isselected=true', Trigger) > 0) then
  begin
    if TextLike then ARole := trSelectionText else ARole := trSelectionBackground;
    Exit(True);
  end;

  if Has(['popup']) then
  begin
    if TextLike then ARole := trPopupText else ARole := trPopupBackground;
    Exit(True);
  end;

  if Has(['scrollbar']) then
  begin
    if (Pos('ispressed=true', Trigger) > 0) or Has(['pressed']) then
      ARole := trScrollbarThumbPressed
    else if (Pos('ismouseover=true', Trigger) > 0) or Has(['hover']) then
      ARole := trScrollbarThumbHover
    else if Has(['track']) then ARole := trScrollbarTrack
    else ARole := trScrollbarThumb;
    Exit(True);
  end;

  AccentCtx := Has(['accent','checked','indicator','progress','selectionpoint']) or
    (Has(['switch']) and Has(['on']));
  if AccentCtx then
  begin
    if TextLike or (Has(['mark','glyph','thumb']) and Has(['on','checked'])) then
      ARole := trAccentText
    else if (Pos('ispressed=true', Trigger) > 0) or Has(['pressed']) then
      ARole := trAccentPressed
    else if (Pos('ismouseover=true', Trigger) > 0) or Has(['hover']) then
      ARole := trAccentHover
    else ARole := trAccent;
    Exit(True);
  end;

  if Has(['critical','error']) then
  begin
    if TextLike then ARole := trStatusCriticalText else ARole := trStatusCriticalBg;
    Exit(True);
  end;
  if Has(['success']) then
  begin
    if TextLike then ARole := trStatusSuccessText else ARole := trStatusSuccessBg;
    Exit(True);
  end;
  if Has(['warning','caution']) then
  begin
    if TextLike then ARole := trStatusWarningText else ARole := trStatusWarningBg;
    Exit(True);
  end;
  if Has(['infobar_info']) then
  begin
    if TextLike then ARole := trStatusInfoText else ARole := trStatusInfoBg;
    Exit(True);
  end;

  if SameText(PropName, 'Stroke.Color') or Has(['border']) then
  begin
    if (Pos('isfocused=true', Trigger) > 0) or Has(['focus']) then
      ARole := trBorderFocused else ARole := trBorder;
    Exit(True);
  end;

  if SameText(PropName, 'TextSettings.FontColor') or
     SameText(PropName, 'HotColor') or SameText(PropName, 'FocusedColor') or
     SameText(PropName, 'NormalColor') or SameText(PropName, 'PressedColor') or
     Has(['foreground']) or IsTextClass(CurrentClass) then
  begin
    if Has(['hint','detail','description','subtitle','placeholder']) then
      ARole := trTextSecondary else ARole := trTextPrimary;
    Exit(True);
  end;

  if Has(['appbackground']) and SameText(AAlpha, 'FF') then
  begin
    ARole := trBackground;
    Exit(True);
  end;

  if SameText(PropName, 'Fill.Color') or SameText(PropName, 'Color') then
  begin
    if (Pos('ispressed=true', Trigger) > 0) or Has(['pressed','_pressed']) then
      ARole := trSurfacePressed
    else if (Pos('ismouseover=true', Trigger) > 0) or Has(['hover']) then
      ARole := trSurfaceHover
    else if Has(['focused']) and Has(['edit','memo','combo','popup']) then
      ARole := trSurfaceElevated
    else ARole := trSurface;
    Exit(True);
  end;

  if SameText(PropName, 'Brush.Color') then
  begin
    if Has(['system_attention']) then begin ARole := trAccent; Exit(True); end;
    if Has(['alternatingrowbackground','scrollbackground','linefill',
      'editorlinefill','dropline','system_neutral']) then
    begin ARole := trSurface; Exit(True); end;
  end;

  if SameText(PropName, 'ActiveColor') then begin ARole := trTextPrimary; Exit(True); end;
  if SameText(PropName, 'FillOn.Color') then begin ARole := trAccent; Exit(True); end;
  if SameText(PropName, 'Thumb.Color') then begin ARole := trTextSecondary; Exit(True); end;
  if SameText(CurrentClass, 'TFillRGBEffect') then begin ARole := trTextPrimary; Exit(True); end;
end;

class function TSemanticStyleRecolor.ReplaceFirst(const S, OldValue,
  NewValue: string): string;
var
  P: Integer;
begin
  Result := S;
  P := Pos(OldValue, Result);
  if P > 0 then
  begin
    Delete(Result, P, Length(OldValue));
    Insert(NewValue, Result, P);
  end;
end;

class function TSemanticStyleRecolor.RoleName(
  ARole: TSemanticThemeRole): string;
begin
  Result := GetEnumName(TypeInfo(TSemanticThemeRole), Ord(ARole));
  if Result.StartsWith('tr') then Delete(Result, 1, 2);
end;

class procedure TSemanticStyleRecolor.Generate(const ASourceStyleFile,
  ASchemeYamlFile, AOutputStyleFile: string; out AStats: TSemanticRecolorStats);
var
  Scheme: TDictionary<string, string>;
  Palette: TThemePalette;
  Nodes: TObjectList<TStyleNode>;
  Occurrences: TList<TColorOccurrence>;
  Lines, NewLines: TArray<string>;
  Occ: TColorOccurrence;
  Role: TSemanticThemeRole;
  OldToken, NewToken, OutDir: string;
  Enc: TEncoding;
begin
  if not TFile.Exists(ASourceStyleFile) then
    raise EFileNotFoundException.CreateFmt('Source style not found: %s', [ASourceStyleFile]);

  Scheme := LoadFlatYaml(ASchemeYamlFile);
  Nodes := TObjectList<TStyleNode>.Create(True);
  Occurrences := TList<TColorOccurrence>.Create;
  try
    Palette := BuildPalette(Scheme);
    Lines := TFile.ReadAllLines(ASourceStyleFile, TEncoding.UTF8);
    NewLines := Copy(Lines);
    ParseStyle(Lines, Nodes, Occurrences);
    AStats := Default(TSemanticRecolorStats);
    AStats.TotalOccurrences := Occurrences.Count;

    for Occ in Occurrences do
      if TryClassify(Occ.Node, Occ.PropName, Occ.Alpha, Occ.RGB, Role) then
      begin
        OldToken := 'x' + Occ.Alpha + Occ.RGB;
        NewToken := 'x' + Occ.Alpha + Palette.ColorOf(Role);
        NewLines[Occ.LineIndex] := ReplaceFirst(NewLines[Occ.LineIndex], OldToken, NewToken);
        Inc(AStats.RemappedOccurrences);
        Inc(AStats.RoleCounts[Role]);
      end;

    AStats.UnchangedOccurrences := AStats.TotalOccurrences - AStats.RemappedOccurrences;
    OutDir := ExtractFileDir(AOutputStyleFile);
    if (OutDir <> '') and not TDirectory.Exists(OutDir) then
      TDirectory.CreateDirectory(OutDir);
    Enc := TUTF8Encoding.Create(False);
    try
      TFile.WriteAllText(AOutputStyleFile, string.Join(sLineBreak, NewLines), Enc);
    finally
      Enc.Free;
    end;
  finally
    Occurrences.Free;
    Nodes.Free;
    Scheme.Free;
  end;
end;

class function TSemanticStyleRecolor.StatsToText(
  const AStats: TSemanticRecolorStats; const AOutputStyleFile: string): string;
var
  R: TSemanticThemeRole;
  B: TStringBuilder;
begin
  B := TStringBuilder.Create;
  try
    B.AppendLine(Format('Total colour occurrences found: %d', [AStats.TotalOccurrences]));
    B.AppendLine(Format('Occurrences remapped:           %d', [AStats.RemappedOccurrences]));
    B.AppendLine(Format('Occurrences left unchanged:     %d', [AStats.UnchangedOccurrences]));
    B.AppendLine;
    B.AppendLine('By role:');
    for R := Low(TSemanticThemeRole) to High(TSemanticThemeRole) do
      if AStats.RoleCounts[R] > 0 then
        B.AppendLine(Format('  %-24s %4d', [RoleName(R), AStats.RoleCounts[R]]));
    B.AppendLine;
    B.AppendLine('Output: ' + AOutputStyleFile);
    Result := B.ToString;
  finally
    B.Free;
  end;
end;

end.
