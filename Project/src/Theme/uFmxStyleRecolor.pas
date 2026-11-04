unit uFmxStyleRecolor;

(* ---------------------------------------------------------------------------
   Semantic recolouring of an FMX .style file (StyleBook resource text) using
   a Termius-format colour scheme (.yml) and the mapping rules described in
   stylebook-semantic-color-mapping-rules.md.

   This is a direct port of semantic_recolor.py: same tree parser (object /
   end / item / gradient array), same role-classification priority order,
   same theme-agnostic palette construction (built only from generic scheme
   keys: background, foreground, terminal_ui, color_02..15, selection - no
   theme name is ever referenced in the code).

   Usage:
     var
       RemappedCount, TotalCount: Integer;
     begin
       RecolorFmxStyle('winui3.style', 'Ocean.yml', 'winui3_ocean.style',
         RemappedCount, TotalCount);
     end;
--------------------------------------------------------------------------- *)

interface

uses
  System.SysUtils, System.Classes, System.Generics.Collections,
  System.RegularExpressions, System.Math, System.IOUtils;

type
  TColorRole = (
    crNone,
    crBackground, crSurface, crSurfaceElevated, crSurfaceHover, crSurfacePressed,
    crTextPrimary, crTextSecondary, crTextDisabled,
    crSelectionBackground, crSelectionText,
    crAccent, crAccentHover, crAccentPressed, crAccentDisabled, crAccentText,
    crBorder, crBorderFocused,
    crPopupBackground, crPopupText,
    crScrollbarTrack, crScrollbarThumb, crScrollbarThumbHover, crScrollbarThumbPressed,
    crStatusCriticalBg, crStatusCriticalText,
    crStatusSuccessBg, crStatusSuccessText,
    crStatusWarningBg, crStatusWarningText,
    crStatusInfoBg, crStatusInfoText
  );

  (* Flat Termius-style colour scheme: every value is a plain 6-digit hex
     string (no leading '#', no alpha) except Selection, which may carry its
     own trailing alpha byte as in the source .yml. *)
  TThemeScheme = record
    Background: string;
    Foreground: string;
    TerminalUI: string;
    Cursor: string;
    Selection: string;   (* may be 8 hex chars: RRGGBBAA *)
    Colors: array[1..16] of string;
  end;

  TStyleNode = class
  public
    ClsName: string;
    Parent: TStyleNode;
    Props: TDictionary<string, string>;
    constructor Create(const AClsName: string; AParent: TStyleNode);
    destructor Destroy; override;
  end;

  TColorOccurrence = record
    LineIndex: Integer;
    Node: TStyleNode;
    PropName: string;
    Alpha: string;  (* 2 hex chars *)
    RGB: string;    (* 6 hex chars *)
  end;

  TFmxStyleRecolorer = class
  private
    FScheme: TThemeScheme;
    FPalette: array[TColorRole] of string;
    FAllNodes: TObjectList<TStyleNode>;

    (* ---- colour math (ported from Python colorsys) -------------------- *)
    procedure HexToRGB(const Hex: string; out R, G, B: Double);
    function RGBToHex(R, G, B: Double): string;
    procedure RGBtoHLS(R, G, B: Double; out H, L, S: Double);
    function Blend(const Hex1, Hex2: string; T: Double): string;
    function Luminance(const Hex: string): Double;
    function ContrastText(const Hex, LightChoice, DarkChoice: string): string;
    function StripAlpha(const Hex: string): string;
    function IsNeutralTint(const RGBHex: string): Boolean;

    procedure BuildPalette;

    (* ---- tree context helpers ------------------------------------------ *)
    function StyleNameChain(Node: TStyleNode): TArray<string>;
    function ClassChain(Node: TStyleNode): TArray<string>;
    function AnyIn(const Chain: TArray<string>; const Keys: array of string): Boolean;
    function GetProp(Node: TStyleNode; const Key, Default: string): string;

    function Classify(Node: TStyleNode; PropName, Alpha, RGB: string): TColorRole;
  public
    constructor Create(const ThemeYamlPath: string);
    destructor Destroy; override;

    (* Parses SourceStylePath, recolours it against the loaded theme, writes
       the result to OutputStylePath. Returns the number of colour
       occurrences that were remapped; TotalCount receives the total number
       of colour occurrences found (remapped + intentionally left alone). *)
    function RecolorFile(const SourceStylePath, OutputStylePath: string;
      out TotalCount: Integer): Integer;
  end;

(* Convenience one-shot function - loads the theme, recolours the file,
   frees everything. Returns True on success. *)
function RecolorFmxStyle(const SourceStylePath, ThemeYamlPath, OutputStylePath: string;
  out RemappedCount, TotalCount: Integer): Boolean;

function LoadThemeScheme(const YamlPath: string): TThemeScheme;

implementation

const
  HEX8_PATTERN = '^x([0-9A-Fa-f]{2})([0-9A-Fa-f]{6})$';

(* ============================================================ TStyleNode = *)

constructor TStyleNode.Create(const AClsName: string; AParent: TStyleNode);
begin
  inherited Create;
  ClsName := AClsName;
  Parent := AParent;
  Props := TDictionary<string, string>.Create;
end;

destructor TStyleNode.Destroy;
begin
  Props.Free;
  inherited;
end;

(* ============================================================ YAML loader = *)

function NormalizeHex(const S: string): string;
begin
  Result := S.Trim.Trim(['''']).Trim(['#']);
  Result := Result.ToUpper;
end;

function LoadThemeScheme(const YamlPath: string): TThemeScheme;
var
  Lines: TArray<string>;
  Line, Key, Value: string;
  P, ColorIdx: Integer;
begin
  FillChar(Result, SizeOf(Result), 0);
  Lines := TFile.ReadAllLines(YamlPath, TEncoding.UTF8);
  for Line in Lines do
  begin
    P := Pos(':', Line);
    if P = 0 then
      Continue;
    Key := LowerCase(Trim(Copy(Line, 1, P - 1)));
    Value := Trim(Copy(Line, P + 1, MaxInt));
    Value := Value.Trim([' ', '''', #13, #10]);

    if Key = 'background' then
      Result.Background := NormalizeHex(Value)
    else if Key = 'foreground' then
      Result.Foreground := NormalizeHex(Value)
    else if Key = 'terminal_ui' then
      Result.TerminalUI := NormalizeHex(Value)
    else if Key = 'cursor' then
      Result.Cursor := NormalizeHex(Value)
    else if Key = 'selection' then
      Result.Selection := NormalizeHex(Value)
    else if Key.StartsWith('color_') then
    begin
      if TryStrToInt(Copy(Key, 7, 2), ColorIdx) and (ColorIdx >= 1) and (ColorIdx <= 16) then
        Result.Colors[ColorIdx] := NormalizeHex(Value);
    end;
  end;
end;

(* ======================================================= colour utilities = *)

procedure TFmxStyleRecolorer.HexToRGB(const Hex: string; out R, G, B: Double);
var
  H: string;
begin
  H := Hex;
  if Length(H) > 6 then
    H := Copy(H, 1, 6); (* drop any trailing alpha byte *)
  R := StrToInt('$' + Copy(H, 1, 2)) / 255.0;
  G := StrToInt('$' + Copy(H, 3, 2)) / 255.0;
  B := StrToInt('$' + Copy(H, 5, 2)) / 255.0;
end;

function TFmxStyleRecolorer.RGBToHex(R, G, B: Double): string;

  function Ch(V: Double): Integer;
  begin
    Result := EnsureRange(Round(V * 255.0), 0, 255);
  end;

begin
  Result := Format('%.2X%.2X%.2X', [Ch(R), Ch(G), Ch(B)]);
end;

(* Direct port of Python's colorsys.rgb_to_hls *)
procedure TFmxStyleRecolorer.RGBtoHLS(R, G, B: Double; out H, L, S: Double);
var
  MaxC, MinC, SumC, RangeC, Rc, Gc, Bc: Double;
begin
  MaxC := Max(R, Max(G, B));
  MinC := Min(R, Min(G, B));
  SumC := MaxC + MinC;
  RangeC := MaxC - MinC;
  L := SumC / 2.0;

  if MinC = MaxC then
  begin
    H := 0.0;
    S := 0.0;
    Exit;
  end;

  if L <= 0.5 then
    S := RangeC / SumC
  else
    S := RangeC / (2.0 - SumC);

  Rc := (MaxC - R) / RangeC;
  Gc := (MaxC - G) / RangeC;
  Bc := (MaxC - B) / RangeC;

  if R = MaxC then
    H := Bc - Gc
  else if G = MaxC then
    H := 2.0 + Rc - Bc
  else
    H := 4.0 + Gc - Rc;

  H := H / 6.0;
  if H < 0 then
    H := H + 1.0;
end;

function TFmxStyleRecolorer.Blend(const Hex1, Hex2: string; T: Double): string;
var
  R1, G1, B1, R2, G2, B2: Double;
begin
  HexToRGB(Hex1, R1, G1, B1);
  HexToRGB(Hex2, R2, G2, B2);
  Result := RGBToHex(R1 + (R2 - R1) * T, G1 + (G2 - G1) * T, B1 + (B2 - B1) * T);
end;

function TFmxStyleRecolorer.Luminance(const Hex: string): Double;
var
  R, G, B: Double;
begin
  HexToRGB(Hex, R, G, B);
  Result := 0.2126 * R + 0.7152 * G + 0.0722 * B;
end;

function TFmxStyleRecolorer.ContrastText(const Hex, LightChoice, DarkChoice: string): string;
begin
  if Luminance(Hex) > 0.55 then
    Result := DarkChoice
  else
    Result := LightChoice;
end;

function TFmxStyleRecolorer.StripAlpha(const Hex: string): string;
begin
  if Length(Hex) >= 6 then
    Result := Copy(Hex, 1, 6)
  else
    Result := Hex;
end;

(* Near-pure white or near-pure black: used in WinUI-style controls as a
   translucent "frosted glass" sheen (Fill.Color at low alpha). This trick
   lightens/darkens whatever sits behind it regardless of hue, so it must
   stay white/black rather than be recoloured to the surface hue - which
   would make it nearly invisible against a same-hue background. *)
function TFmxStyleRecolorer.IsNeutralTint(const RGBHex: string): Boolean;
var
  R, G, B, H, L, S: Double;
begin
  HexToRGB(RGBHex, R, G, B);
  RGBtoHLS(R, G, B, H, L, S);
  Result := (S < 0.12) and ((L > 0.88) or (L < 0.10));
end;

(* ======================================================== palette builder = *)

procedure TFmxStyleRecolorer.BuildPalette;
var
  BG, FG, UI, Acc, AccHi: string;
begin
  BG := FScheme.Background;
  FG := FScheme.Foreground;
  UI := FScheme.TerminalUI;
  Acc := FScheme.Colors[5];    (* color_05 *)
  AccHi := FScheme.Colors[13]; (* color_13 *)

  FPalette[crBackground]          := BG;
  FPalette[crSurface]             := Blend(BG, UI, 0.15);
  FPalette[crSurfaceElevated]     := Blend(BG, UI, 0.32);
  FPalette[crSurfaceHover]        := Blend(BG, UI, 0.24);
  FPalette[crSurfacePressed]      := Blend(BG, '000000', 0.18);
  FPalette[crTextPrimary]         := FG;
  FPalette[crTextSecondary]       := UI;
  FPalette[crTextDisabled]        := Blend(FG, BG, 0.55);
  FPalette[crSelectionBackground] := StripAlpha(FScheme.Selection);
  FPalette[crSelectionText]       := ContrastText(StripAlpha(FScheme.Selection), FG, BG);
  FPalette[crAccent]              := Acc;
  FPalette[crAccentHover]         := AccHi;
  FPalette[crAccentPressed]       := Blend(Acc, '000000', 0.20);
  FPalette[crAccentDisabled]      := Blend(Acc, BG, 0.50);
  FPalette[crAccentText]          := ContrastText(Acc, FG, BG);
  FPalette[crBorder]              := Blend(UI, BG, 0.50);
  FPalette[crBorderFocused]       := Acc;
  FPalette[crPopupBackground]     := Blend(BG, UI, 0.32);
  FPalette[crPopupText]           := FG;
  FPalette[crScrollbarTrack]      := Blend(BG, UI, 0.15);
  FPalette[crScrollbarThumb]      := UI;
  FPalette[crScrollbarThumbHover] := Blend(UI, 'FFFFFF', 0.20);
  FPalette[crScrollbarThumbPressed] := Acc;
  FPalette[crStatusCriticalBg]    := Blend(FScheme.Colors[2], BG, 0.30);
  FPalette[crStatusCriticalText]  := FScheme.Colors[10];
  FPalette[crStatusSuccessBg]     := Blend(FScheme.Colors[3], BG, 0.30);
  FPalette[crStatusSuccessText]   := FScheme.Colors[11];
  FPalette[crStatusWarningBg]     := Blend(FScheme.Colors[4], BG, 0.30);
  FPalette[crStatusWarningText]   := FScheme.Colors[12];
  FPalette[crStatusInfoBg]        := Blend(Acc, BG, 0.30);
  FPalette[crStatusInfoText]      := AccHi;
end;

(* ======================================================== tree constructor = *)

constructor TFmxStyleRecolorer.Create(const ThemeYamlPath: string);
begin
  inherited Create;
  FScheme := LoadThemeScheme(ThemeYamlPath);
  FAllNodes := TObjectList<TStyleNode>.Create(True);
  BuildPalette;
end;

destructor TFmxStyleRecolorer.Destroy;
begin
  FAllNodes.Free;
  inherited;
end;

function TFmxStyleRecolorer.GetProp(Node: TStyleNode; const Key, Default: string): string;
begin
  if (Node = nil) or (not Node.Props.TryGetValue(Key, Result)) then
    Result := Default;
end;

function TFmxStyleRecolorer.StyleNameChain(Node: TStyleNode): TArray<string>;
var
  List: TList<string>;
  N: TStyleNode;
  SN: string;
begin
  List := TList<string>.Create;
  try
    N := Node;
    while (N <> nil) and (N.ClsName <> 'ROOT') do
    begin
      if N.Props.TryGetValue('StyleName', SN) then
        List.Add(LowerCase(SN.Trim([''''])));
      N := N.Parent;
    end;
    Result := List.ToArray;
  finally
    List.Free;
  end;
end;

function TFmxStyleRecolorer.ClassChain(Node: TStyleNode): TArray<string>;
var
  List: TList<string>;
  N: TStyleNode;
begin
  List := TList<string>.Create;
  try
    N := Node;
    while (N <> nil) and (N.ClsName <> 'ROOT') do
    begin
      List.Add(N.ClsName);
      N := N.Parent;
    end;
    Result := List.ToArray;
  finally
    List.Free;
  end;
end;

function TFmxStyleRecolorer.AnyIn(const Chain: TArray<string>; const Keys: array of string): Boolean;
var
  S, K: string;
begin
  for S in Chain do
    for K in Keys do
      if Pos(K, S) > 0 then
        Exit(True);
  Result := False;
end;

(* ============================================================== classifier = *)

function TFmxStyleRecolorer.Classify(Node: TStyleNode; PropName, Alpha, RGB: string): TColorRole;
var
  Chain, Classes: TArray<string>;
  Trigger, EffectiveProp: string;
  IsAnim, IsDisabledCtx, IsTextLike, AccentCtx: Boolean;
begin
  if SameText(Alpha, '00') then
    Exit(crNone); (* fully transparent -> untouched *)

  Chain := StyleNameChain(Node);
  Classes := ClassChain(Node);
  Trigger := LowerCase(GetProp(Node, 'Trigger', '').Trim(['''']));
  IsAnim := (Node.ClsName = 'TColorAnimation') or (Node.ClsName = 'TFloatAnimation');

  (* for animations, the colour actually belongs to PropertyName
     (Fill.Color / Stroke.Color / ...), not to StartValue/StopValue itself *)
  if IsAnim then
    EffectiveProp := GetProp(Node, 'PropertyName', PropName).Trim([''''])
  else
    EffectiveProp := PropName;

  IsDisabledCtx := AnyIn(Chain, ['disabled']) or (Pos('isenabled=false', Trigger) > 0);
  IsTextLike := (EffectiveProp = 'TextSettings.FontColor') or AnyIn(Chain, ['foreground'])
    or ((Length(Classes) > 0) and ((Classes[0] = 'TText') or (Classes[0] = 'TGlyph') or (Classes[0] = 'TPath')));

  (* rule 4 exception: translucent white/black "sheen" fills are a hue-
     independent lightening/darkening trick, not a themed surface colour *)
  if ((EffectiveProp = 'Fill.Color') or (EffectiveProp = 'Color'))
     and (StrToInt('$' + Alpha) < $40) and IsNeutralTint(RGB) then
    Exit(crNone);

  (* rule 9: disabled text / accent *)
  if IsDisabledCtx then
  begin
    if IsTextLike then
      Exit(crTextDisabled);
    if AnyIn(Chain, ['accent', 'checked', 'switch', 'progress', 'indicator']) then
      Exit(crAccentDisabled);
    Exit(crBorder);
  end;

  (* rule 10: selection - more specific context wins over generic text/bg *)
  if AnyIn(Chain, ['selection', 'selected']) or (Pos('isselected=true', Trigger) > 0) then
  begin
    if IsTextLike then
      Exit(crSelectionText);
    Exit(crSelectionBackground);
  end;

  (* rule 13: popup *)
  if AnyIn(Chain, ['popup']) then
  begin
    if IsTextLike then
      Exit(crPopupText);
    Exit(crPopupBackground);
  end;

  (* rule 14: scrollbar *)
  if AnyIn(Chain, ['scrollbar']) then
  begin
    if (Pos('ispressed=true', Trigger) > 0) or AnyIn(Chain, ['pressed']) then
      Exit(crScrollbarThumbPressed);
    if (Pos('ismouseover=true', Trigger) > 0) or AnyIn(Chain, ['hover']) then
      Exit(crScrollbarThumbHover);
    if AnyIn(Chain, ['track']) then
      Exit(crScrollbarTrack);
    Exit(crScrollbarThumb);
  end;

  (* rule 11: accent family (checked marks, active track/thumb, focus indicator, progress) *)
  AccentCtx := AnyIn(Chain, ['accent', 'checked', 'indicator', 'progress', 'selectionpoint'])
    or (AnyIn(Chain, ['switch']) and AnyIn(Chain, ['on']));
  if AccentCtx then
  begin
    if IsTextLike or (AnyIn(Chain, ['mark', 'glyph', 'thumb']) and AnyIn(Chain, ['on', 'checked'])) then
      Exit(crAccentText);
    if (Pos('ispressed=true', Trigger) > 0) or AnyIn(Chain, ['pressed']) then
      Exit(crAccentPressed);
    if (Pos('ismouseover=true', Trigger) > 0) or AnyIn(Chain, ['hover']) then
      Exit(crAccentHover);
    Exit(crAccent);
  end;

  (* status colour families - determinable via naming, not a themed guess *)
  if AnyIn(Chain, ['critical', 'error']) then
  begin
    if IsTextLike or ((Length(Classes) > 0) and (Classes[0] = 'TText')) then
      Exit(crStatusCriticalText);
    Exit(crStatusCriticalBg);
  end;
  if AnyIn(Chain, ['success']) then
  begin
    if IsTextLike or ((Length(Classes) > 0) and (Classes[0] = 'TText')) then
      Exit(crStatusSuccessText);
    Exit(crStatusSuccessBg);
  end;
  if AnyIn(Chain, ['warning', 'caution']) then
  begin
    if IsTextLike or ((Length(Classes) > 0) and (Classes[0] = 'TText')) then
      Exit(crStatusWarningText);
    Exit(crStatusWarningBg);
  end;
  if AnyIn(Chain, ['infobar_info']) then
  begin
    if IsTextLike or ((Length(Classes) > 0) and (Classes[0] = 'TText')) then
      Exit(crStatusInfoText);
    Exit(crStatusInfoBg);
  end;

  (* rule 12: borders *)
  if (EffectiveProp = 'Stroke.Color') or AnyIn(Chain, ['border']) then
  begin
    if (Pos('isfocused=true', Trigger) > 0) or AnyIn(Chain, ['focus']) then
      Exit(crBorderFocused);
    Exit(crBorder);
  end;

  (* rule 7/8: generic text / foreground *)
  if (EffectiveProp = 'TextSettings.FontColor') or (EffectiveProp = 'HotColor')
     or (EffectiveProp = 'FocusedColor') or (EffectiveProp = 'NormalColor')
     or (EffectiveProp = 'PressedColor') or AnyIn(Chain, ['foreground'])
     or ((Length(Classes) > 0) and ((Classes[0] = 'TText') or (Classes[0] = 'TGlyph') or (Classes[0] = 'TPath'))) then
  begin
    if AnyIn(Chain, ['hint', 'detail', 'description', 'subtitle', 'placeholder']) then
      Exit(crTextSecondary);
    Exit(crTextPrimary);
  end;

  (* rule 5/6: app background vs. ordinary surface *)
  if AnyIn(Chain, ['appbackground']) and SameText(Alpha, 'FF') then
    Exit(crBackground);

  if (EffectiveProp = 'Fill.Color') or (EffectiveProp = 'Color') then
  begin
    if (Pos('ispressed=true', Trigger) > 0) or AnyIn(Chain, ['pressed', '_pressed']) then
      Exit(crSurfacePressed);
    if (Pos('ismouseover=true', Trigger) > 0) or AnyIn(Chain, ['hover']) then
      Exit(crSurfaceHover);
    if AnyIn(Chain, ['focused']) and AnyIn(Chain, ['edit', 'memo', 'combo', 'popup']) then
      Exit(crSurfaceElevated);
    Exit(crSurface);
  end;

  (* misc named brush roles *)
  if EffectiveProp = 'Brush.Color' then
  begin
    if AnyIn(Chain, ['system_attention']) then
      Exit(crAccent);
    if AnyIn(Chain, ['alternatingrowbackground', 'scrollbackground', 'linefill',
                     'editorlinefill', 'dropline', 'system_neutral']) then
      Exit(crSurface);
  end;

  if EffectiveProp = 'ActiveColor' then
    Exit(crTextPrimary);
  if EffectiveProp = 'FillOn.Color' then
    Exit(crAccent);
  if EffectiveProp = 'Thumb.Color' then
    Exit(crTextSecondary);

  (* rule 25: TFillRGBEffect - icon colour, defaults to primary text *)
  if (Length(Classes) > 0) and (Classes[0] = 'TFillRGBEffect') then
    Exit(crTextPrimary);

  Result := crNone; (* rule 29: unknown -> unchanged (e.g. ShadowColor) *)
end;

(* ================================================================= parser = *)

function TFmxStyleRecolorer.RecolorFile(const SourceStylePath, OutputStylePath: string;
  out TotalCount: Integer): Integer;
var
  RawText: string;
  Lines: TArray<string>;
  Stack: TList<TObject>;         (* TStyleNode or nil (array marker) *)
  I, J, Pops: Integer;
  S, Key, Val: string;
  Node, Target: TStyleNode;
  Occurrences: TList<TColorOccurrence>;
  Occ: TColorOccurrence;
  M: TMatch;
  Role: TColorRole;
  NewRGB: string;
  Root: TStyleNode;
begin
  Result := 0;
  TotalCount := 0;

  RawText := TEncoding.UTF8.GetString(TFile.ReadAllBytes(SourceStylePath));
  Lines := RawText.Split([#10]);

  Root := TStyleNode.Create('ROOT', nil);
  FAllNodes.Add(Root);

  Stack := TList<TObject>.Create;
  Occurrences := TList<TColorOccurrence>.Create;
  try
    Stack.Add(Root);

    for I := 0 to High(Lines) do
    begin
      S := Lines[I].Trim([' ', #13, #9]);
      if S = '' then
        Continue;

      if S.StartsWith('object ') then
      begin
        Key := Trim(Copy(S, Length('object ') + 1, MaxInt));
        J := Pos(':', Key);
        if J > 0 then
          Key := Trim(Copy(Key, 1, J - 1));

        (* nearest real node to attach to as parent *)
        Target := nil;
        J := Stack.Count - 1;
        while (Target = nil) and (J >= 0) do
        begin
          if Stack[J] <> nil then
            Target := TStyleNode(Stack[J]);
          Dec(J);
        end;

        Node := TStyleNode.Create(Key, Target);
        FAllNodes.Add(Node);
        Stack.Add(Node);
      end
      else if S = 'item' then
      begin
        Target := nil;
        J := Stack.Count - 1;
        while (Target = nil) and (J >= 0) do
        begin
          if Stack[J] <> nil then
            Target := TStyleNode(Stack[J]);
          Dec(J);
        end;
        Node := TStyleNode.Create('item', Target);
        FAllNodes.Add(Node);
        Stack.Add(Node);
      end
      else if S.EndsWith('= <') or S.EndsWith('=<') then
        Stack.Add(nil)
      else if (S = 'end') or (S = 'end>') then
      begin
        if S = 'end>' then Pops := 2 else Pops := 1;
        for J := 1 to Pops do
          if Stack.Count > 1 then
            Stack.Delete(Stack.Count - 1);
      end
      else if Pos('=', S) > 0 then
      begin
        J := Pos('=', S);
        Key := Trim(Copy(S, 1, J - 1));
        Val := Trim(Copy(S, J + 1, MaxInt));

        Target := nil;
        J := Stack.Count - 1;
        while (Target = nil) and (J >= 0) do
        begin
          if Stack[J] <> nil then
            Target := TStyleNode(Stack[J]);
          Dec(J);
        end;

        if Target <> nil then
        begin
          Target.Props.AddOrSetValue(Key, Val);
          M := TRegEx.Match(Val, HEX8_PATTERN);
          if M.Success then
          begin
            Occ.LineIndex := I;
            Occ.Node := Target;
            Occ.PropName := Key;
            Occ.Alpha := M.Groups[1].Value;
            Occ.RGB := UpperCase(M.Groups[2].Value);
            Occurrences.Add(Occ);
          end;
        end;
      end;
    end;

    TotalCount := Occurrences.Count;

    for Occ in Occurrences do
    begin
      Role := Classify(Occ.Node, Occ.PropName, Occ.Alpha, Occ.RGB);
      if Role = crNone then
        Continue;

      NewRGB := FPalette[Role];
      Inc(Result);
      Lines[Occ.LineIndex] := StringReplace(Lines[Occ.LineIndex],
        'x' + Occ.Alpha + Occ.RGB, 'x' + Occ.Alpha + NewRGB, [rfIgnoreCase]);
    end;

    TFile.WriteAllBytes(OutputStylePath, TEncoding.UTF8.GetBytes(String.Join(#10, Lines)));
  finally
    Occurrences.Free;
    Stack.Free;
  end;
end;

(* ========================================================= public function = *)

function RecolorFmxStyle(const SourceStylePath, ThemeYamlPath, OutputStylePath: string;
  out RemappedCount, TotalCount: Integer): Boolean;
var
  Recolorer: TFmxStyleRecolorer;
begin
  Recolorer := TFmxStyleRecolorer.Create(ThemeYamlPath);
  try
    RemappedCount := Recolorer.RecolorFile(SourceStylePath, OutputStylePath, TotalCount);
    Result := True;
  finally
    Recolorer.Free;
  end;
end;

end.
