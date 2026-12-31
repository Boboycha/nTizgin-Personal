unit NTizgin.UI.Glass;

interface

uses System.SysUtils, System.Classes, System.Types, System.UITypes, FMX.Types, FMX.Graphics, FMX.Controls;

type
  TGlassTheme = (gtAmber, gtAurora, gtOrchid);
  TGlassPreset = record
    Base, Surface, Accent: TAlphaColor;
  end;

const
  Palettes: array[TGlassTheme] of TGlassPreset = (
    (Base:$FF03162C; Surface:$FF05182D; Accent:$FFFFC55B),
    (Base:$FF011B21; Surface:$FF042124; Accent:$FF49F3CE),
    (Base:$FF1A0C31; Surface:$FF201137; Accent:$FFE598FF));

type
  TGlassPalette = record
    Base, Surface, Accent, Text, Muted, Selected, Hover, Card, Grid: TAlphaColor;
    Wave: array[0..3] of TAlphaColor;
    Dark: Boolean;
    Alpha: Double;
  end;

  TGlassScene = class(TControl)
  private
    FSharp, FFrost: TBitmap;
    FBuilds: Integer;
    FTheme: TGlassTheme;
    FRevision: Integer;
    FLine, FLower, FShadow, FHighlight: TBytes;
    function SourceRect(const Area: TRectF): TRectF;
    procedure Build;
    procedure Render(const P: TGlassPalette);
    procedure SetTheme(Value: TGlassTheme);
  protected
    procedure Paint; override;
  public
    Glass: Boolean;
    property Theme: TGlassTheme read FTheme write SetTheme;
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    constructor CreateBackdrop(AOwner: TComponent; const Palette: TGlassPalette);
    procedure DrawRegion(Target: TControl);
    property Builds: Integer read FBuilds;
  end;

  TGlassBackdrop = class(TControl)
  protected
    procedure Paint; override;
  public
    Source: TGlassScene;
  end;

  TnbGlassPanel = class(TControl)
  private
    FScene: TGlassScene;
    FSheen: TBrush;
    FRim: TStrokeBrush;
    FTile: TBitmap;
    FCrop: TRect;
    FRevision: Integer;
    FRX, FRY: Integer;
    procedure UpdateTile(const Crop: TRect; RX, RY: Integer);
  protected
    procedure Paint; override;
  public
    Embedded: Boolean;
    destructor Destroy; override;
    constructor CreatePanel(AOwner: TComponent; Scene: TGlassScene);
  end;

function DarkBase(Base: TAlphaColor): Boolean;
function GlassPalette(Base, Foreground, Blue, Cyan, Magenta, Yellow: TAlphaColor): TGlassPalette;

implementation

uses System.Math;

const
  W = 1440;
  H = 900;

function RGB(R,G,B: Integer): TAlphaColor; inline;
begin
  Result := $FF000000 or (Cardinal(R) shl 16) or (Cardinal(G) shl 8) or Cardinal(B);
end;

// Sliding window on a single channel. Three passes approximate a Gaussian.
procedure Blur(const Src, Dest: TBytes; Count, Lines, Step, Stride: Integer);
const Radius = 5;
begin
  for var L := 0 to Lines-1 do
  begin
    var Base := L*Stride;
    var Sum := 0;
    for var I := -Radius to Radius do Inc(Sum,Src[Base+Max(0,I)*Step]);
    for var I := 0 to Count-1 do
    begin
      Dest[Base+I*Step] := (Sum+Radius) div (2*Radius+1);
      Dec(Sum, Src[Base+Max(0,I-Radius)*Step]);
      Inc(Sum, Src[Base+Min(Count-1,I+Radius+1)*Step]);
    end;
  end;
end;

type
  TCurve = array[0..W-1] of Single;

function Cubic(A,B,C,D,T: Double): Double; inline;
begin
  var S := 1-T;
  Result := S*S*S*A + 3*S*T*(S*B+T*C) + T*T*T*D;
end;

// All backdrop paths advance monotonically in X. Sample their cubic
// segments at pixel centres, including the reflected SVG S controls.
procedure Segment(var Curve: TCurve; X0,Y0,X1,Y1,X2,Y2,X3,Y3: Integer);
begin
  for var X := Max(0,X0) to Min(W,X3)-1 do
  begin
    var Lo := 0.0;
    var Hi := 1.0;
    for var I := 1 to 18 do
    begin
      var T := (Lo+Hi)*0.5;
      if Cubic(X0,X1,X2,X3,T)<X+0.5 then Lo := T else Hi := T;
    end;
    Curve[X] := Cubic(Y0,Y1,Y2,Y3,(Lo+Hi)*0.5);
  end;
end;

// Sweep a round brush over each sampled segment. On tight bends the
// two edges can come from different segments of the centre line.
procedure Stroke(const Curve: TCurve; var Mask: TBytes; Radius: Single;
  DX: Integer = 0; DY: Integer = 0);
begin
  var Reach := Ceil(Radius);
  for var X := 0 to W-1 do
  begin
    var U := X-DX;
    var Top := 1.0E6;
    var Bottom := -1.0E6;
    for var I := U-Reach to U+Reach-1 do
    begin
      var J := EnsureRange(I,0,W-2);
      var K := Curve[J+1]-Curve[J];
      var Centre := Curve[J]+(U-J)*K+DY-0.5;
      var Offset := K*Radius/Sqrt(1+K*K);
      var A := EnsureRange(-Offset,Double(I-U),Double(I+1-U));
      var B := EnsureRange(Offset,Double(I-U),Double(I+1-U));
      Top := Min(Top,Centre+A*K-Sqrt(Max(0.0,Radius*Radius-A*A)));
      Bottom := Max(Bottom,Centre+B*K+Sqrt(Max(0.0,Radius*Radius-B*B)));
    end;
    for var Y := Max(0,Floor(Top)) to Min(H-1,Ceil(Bottom)) do
    begin
      var Coverage := EnsureRange(0.5+Min(Y-Top,Bottom-Y),0.0,1.0);
      var Index := Y*W+X;
      Mask[Index] := Max(Integer(Mask[Index]),Integer(Round(Coverage*255)));
    end;
  end;
end;

procedure TGlassScene.Build;
var C: TCurve;
begin
  SetLength(FLine,W*H);
  SetLength(FLower,W*H);
  SetLength(FShadow,W*H);
  SetLength(FHighlight,W*H);
  Segment(C,-40,640,180,560,170,120,460,60);
  Segment(C,460,60,750,0,900,210,1080,60);
  Segment(C,1080,60,1260,-90,1330,-20,1500,60);
  Stroke(C,FShadow,15,6,16);
  Stroke(C,FLine,12);
  Stroke(C,FHighlight,1.5,0,-6);
  Segment(C,-40,860,260,900,520,700,800,850);
  Segment(C,800,850,1080,1000,1090,760,1130,520);
  Segment(C,1130,520,1170,280,1330,420,1500,330);
  Stroke(C,FLower,12);
  Segment(C,-40,854,260,894,520,694,800,844);
  Segment(C,800,844,1080,994,1084,754,1124,514);
  Segment(C,1124,514,1164,274,1330,414,1500,324);
  Stroke(C,FHighlight,1.5);
  Inc(FBuilds);
end;

function Tint(Base, Accent: TAlphaColor; Light, Intensity: Integer): TAlphaColor;
  function Channel(Shift, Extra: Integer): Integer;
  begin
    Result := Min(255,Integer((Base shr Shift) and 255)+Extra+
      Integer((Accent shr Shift) and 255)*Intensity div 255);
  end;
begin
  Result := RGB(Channel(16,Light div 2),Channel(8,Light),Channel(0,Light));
end;

function Blend(A,B: TAlphaColor; Amount: Double): TAlphaColor;
var L,R: TAlphaColorRec;
begin
  L := TAlphaColorRec(A);
  R := TAlphaColorRec(B);
  Result := RGB(Round(L.R+(R.R-L.R)*Amount),Round(L.G+(R.G-L.G)*Amount),
    Round(L.B+(R.B-L.B)*Amount));
end;

function Luminance(C: TAlphaColor): Double;
  function Linear(Channel: Byte): Double;
  begin
    Result := Channel/255;
    if Result<=0.03928 then Result := Result/12.92
    else Result := Power((Result+0.055)/1.055,2.4);
  end;
var V: TAlphaColorRec;
begin
  V := TAlphaColorRec(C);
  Result := 0.2126*Linear(V.R)+0.7152*Linear(V.G)+0.0722*Linear(V.B);
end;

function DarkBase(Base: TAlphaColor): Boolean;
begin
  Result := Sqr(Luminance(Base)+0.05)<1.05*0.05;
end;

function GlassPalette(Base, Foreground, Blue, Cyan, Magenta, Yellow: TAlphaColor): TGlassPalette;
const
  White = $FFFFFFFF;
  Black = $FF000000;
var
  Selection: Integer;
  Ink: TAlphaColor;
  Samples: array[0..9] of TAlphaColor;

  function Readable(C: TAlphaColor; Count: Integer; Ratio: Double): Boolean;
  begin
    var Lum := Luminance(C)+0.05;
    for var I := 0 to Count-1 do
    begin
      var BG := Luminance(Samples[I])+0.05;
      if Max(Lum,BG)<Ratio*Min(Lum,BG) then Exit(False);
    end;
    Result := True;
  end;

  function Adjust(C: TAlphaColor; Count: Integer; Ratio: Double): TAlphaColor;
  begin
    for var Step := 0 to 20 do
    begin
      Result := Blend(C,Ink,Step/20);
      if Readable(Result,Count,Ratio) then Exit;
    end;
  end;

begin
  Result.Base := Base;
  Result.Accent := Yellow;
  Result.Dark := DarkBase(Base);
  if Result.Dark then
  begin
    Ink := White;
    Result.Wave[0] := Blend(Base,Blue,0.4);
    Result.Wave[1] := Blend(Base,Cyan,0.36);
    Result.Wave[2] := Blend(Base,Blue,0.24);
    Result.Wave[3] := Blend(Base,Black,0.35);
    Result.Surface := Blend(Base,Black,0.22);
    Result.Alpha := 0.57;
    Selection := 16;
    Result.Hover := $17FFFFFF;
    Result.Card := $50000000;
  end
  else
  begin
    Ink := Black;
    Result.Wave[0] := Blend(Base,Cyan,0.25);
    Result.Wave[1] := Blend(Base,Blue,0.34);
    Result.Wave[2] := Blend(Base,Blue,0.55);
    Result.Wave[3] := Blend(Base,Magenta,0.45);
    Result.Surface := Blend(Base,White,0.72);
    Result.Alpha := 0.70;
    Selection := 60;
    Result.Hover := $66FFFFFF;
    Result.Card := $8CFFFFFF;
  end;
  // Five backdrop samples, then the same five under a selected row.
  for var I := 0 to 3 do Samples[I] := Blend(Result.Wave[I],Result.Surface,Result.Alpha);
  Samples[4] := Blend(Base,Result.Surface,Result.Alpha);
  repeat
    for var I := 0 to 4 do Samples[I+5] := Blend(Samples[I],White,Selection/100);
    if not Result.Dark or (Selection<=5) or Readable(Ink,10,4.6) then Break;
    Dec(Selection);
  until False;
  Result.Selected := (Cardinal(Round(Selection*2.55)) shl 24) or $FFFFFF;
  Result.Text := Adjust(Adjust(Foreground,5,7),10,4.5);
  Result.Muted := Adjust(Blend(Result.Text,Result.Surface,0.28),10,4.5);
  Result.Grid := (Ink and $FFFFFF) or $24000000;
end;

function DemoPalette(Theme: TGlassTheme): TGlassPalette;
begin
  var P := Palettes[Theme];
  Result := GlassPalette(P.Base,$FFFFFFFF,P.Surface,P.Accent,P.Surface,P.Accent);
end;

procedure TGlassScene.SetTheme(Value: TGlassTheme);
begin
  Render(DemoPalette(Value));
  FTheme := Value;
end;

function Mix(A, B: TAlphaColor; Weight: Integer): TAlphaColor; inline;
var L,R: TAlphaColorRec;
begin
  L := TAlphaColorRec(A);
  R := TAlphaColorRec(B);
  Result := RGB((L.R*(255-Weight)+R.R*Weight) div 255,
    (L.G*(255-Weight)+R.G*Weight) div 255,
    (L.B*(255-Weight)+R.B*Weight) div 255);
end;

function Saturate(C: TAlphaColor): TAlphaColor; inline;
var V: TAlphaColorRec;
begin
  V := TAlphaColorRec(C);
  var Grey := (54*V.R+183*V.G+19*V.B) shr 8;
  Result := RGB(EnsureRange((9*V.R-4*Grey) div 5,0,255),
    EnsureRange((9*V.G-4*Grey) div 5,0,255),EnsureRange((9*V.B-4*Grey) div 5,0,255));
end;

// Sample the whole painted backdrop at quarter resolution. Each channel
// is blurred once per palette, independently of panel movement or input.
procedure MakeFrost(const Data,Frost: TBitmapData; const P: TGlassPalette);
const
  BW = W div 4;
  BH = H div 4;
var
  A,B: TBytes;
  Pixels: TArray<TAlphaColor>;
begin
  SetLength(A,BW*BH);
  SetLength(B,BW*BH);
  SetLength(Pixels,BW*BH);
  for var Y := 0 to BH-1 do
    for var X := 0 to BW-1 do
      Pixels[Y*BW+X] := Mix(
        Mix(Data.GetPixel(4*X+1,4*Y+1),Data.GetPixel(4*X+3,4*Y+1),128),
        Mix(Data.GetPixel(4*X+1,4*Y+3),Data.GetPixel(4*X+3,4*Y+3),128),128);
  for var Channel := 0 to 2 do
  begin
    var Shift := Channel*8;
    for var I := 0 to High(A) do A[I] := (Pixels[I] shr Shift) and 255;
    for var Pass := 1 to 3 do
    begin
      Blur(A,B,BW,BH,1,BW);
      Blur(B,A,BH,BW,BW,1);
    end;
    for var I := 0 to High(A) do
      Pixels[I] := (Pixels[I] and not (Cardinal(255) shl Shift)) or (Cardinal(A[I]) shl Shift);
  end;
  var Top := Blend(P.Surface,$FFFFFFFF,IfThen(P.Dark,0.14,0.5));
  for var Y := 0 to H-1 do
  begin
    var V := Max(0,Y-2);
    var Row := (V div 4)*BW;
    var Next := Min(Row+BW,(BH-1)*BW);
    for var X := 0 to W-1 do
    begin
      var U := Max(0,X-2);
      var L := U div 4;
      var R := Min(L+1,BW-1);
      var Weight := (U mod 4)*64;
      var Back := Mix(Mix(Pixels[Row+L],Pixels[Row+R],Weight),
        Mix(Pixels[Next+L],Pixels[Next+R],Weight),(V mod 4)*64);
      var D := (X*H+Y*W)*255 div (2*W*H);
      var Edge := Max(0,Max(255-D*255 div 87,(D-189)*255 div 66));
      Frost.SetPixel(X,Y,Mix(Saturate(Back),Mix(P.Surface,Top,Edge),
        Round(P.Alpha*255)-Edge div 50));
    end;
  end;
end;

procedure TGlassScene.Render(const P: TGlassPalette);
var
  Data,Frost: TBitmapData;
  Crest,Middle,Bottom: TCurve;
begin
  Segment(Crest,0,210,260,60,420,330,720,220);
  Segment(Crest,720,220,1020,110,1180,20,1440,190);
  Segment(Middle,0,520,240,380,520,640,820,480);
  Segment(Middle,820,480,1120,320,1240,380,1440,500);
  Segment(Bottom,0,760,320,620,640,860,960,720);
  Segment(Bottom,960,720,1280,580,1300,660,1440,740);
  var Bright := Blend(P.Accent,$FFFFFFFF,0.5);
  var Shade := Blend(P.Accent,$FF000000,0.45);
  var Shadow := Blend(P.Base,$FF000000,IfThen(P.Dark,0.8,0.65));
  var Depth := 82;
  if P.Dark then Depth := 153;
  if not FSharp.Map(TMapAccess.ReadWrite,Data) then raise Exception.Create('Background');
  try
    for var Y := 0 to H-1 do
      for var X := 0 to W-1 do
      begin
        var D := (X*H+Y*W)*255 div (2*W*H);
        var Ground := P.Wave[3];
        if Y<Crest[X] then Ground := Mix(P.Wave[0],P.Base,D)
        else if Y<Middle[X] then Ground := Mix(P.Wave[1],P.Wave[2],D)
        else if Y<Bottom[X] then Ground := Mix(P.Wave[2],P.Wave[0],X*255 div W);
        var Index := Y*W+X;
        if FShadow[Index]>0 then Ground := Mix(Ground,Shadow,FShadow[Index]*Depth div 255);
        var Coverage := FLine[Index]+FLower[Index];
        if Coverage>0 then
        begin
          // The diagonal gradient is local to each ribbon's bounding box.
          if FLine[Index]>0 then
            D := EnsureRange(Round(127.5*((X+40)/1540+(Y+24)/664)),0,255)
          else
            D := EnsureRange(Round(127.5*((X+40)/1540+(Y-330)/562)),0,255);
          var Ribbon: TAlphaColor;
          if D<115 then Ribbon := Mix(Bright,P.Accent,D*255 div 115)
          else Ribbon := Mix(P.Accent,Shade,(D-115)*255 div 140);
          Ground := Mix(Ground,Ribbon,Coverage);
        end;
        if FHighlight[Index]>0 then Ground := Mix(Ground,Bright,FHighlight[Index]);
        Data.SetPixel(X,Y,Ground);
      end;
    if not FFrost.Map(TMapAccess.Write,Frost) then raise Exception.Create('Glass');
    try
      MakeFrost(Data,Frost,P);
    finally
      FFrost.Unmap(Frost);
    end;
  finally
    FSharp.Unmap(Data);
  end;
  Inc(FRevision);
  Repaint;
end;

constructor TGlassScene.Create(AOwner: TComponent);
begin
  CreateBackdrop(AOwner, DemoPalette(gtAmber));
end;

constructor TGlassScene.CreateBackdrop(AOwner: TComponent; const Palette: TGlassPalette);
begin
  inherited Create(AOwner);
  HitTest := False;
  Glass := True;
  FSharp := TBitmap.Create(W,H);
  FFrost := TBitmap.Create(W,H);
  Build;
  Render(Palette);
end;

destructor TGlassScene.Destroy;
begin
  FFrost.Free;
  FSharp.Free;
  inherited;
end;

// SVG xMidYMid slice. Both layers use the same centred, uniform scale.
function TGlassScene.SourceRect(const Area: TRectF): TRectF;
begin
  if Min(Width,Height)<1 then Exit(FSharp.BoundsF);
  var Scale := Min(W/Width,H/Height);
  var DX := (W-Width*Scale)*0.5;
  var DY := (H-Height*Scale)*0.5;
  Result := RectF(DX+Area.Left*Scale,DY+Area.Top*Scale,
    DX+Area.Right*Scale,DY+Area.Bottom*Scale);
end;

procedure TGlassScene.Paint;
begin
  if Glass then Canvas.DrawBitmap(FSharp,SourceRect(LocalRect),LocalRect,1)
  else begin
    Canvas.Fill.Color := Palettes[Theme].Base;
    Canvas.FillRect(LocalRect,0,0,[],1);
  end;
end;

procedure TGlassScene.DrawRegion(Target: TControl);
begin
  if Min(Width,Height)<1 then Exit;
  var O := AbsoluteToLocal(Target.LocalToAbsolute(PointF(0,0)));
  Target.Canvas.DrawBitmap(FSharp,SourceRect(RectF(O.X,O.Y,
    O.X+Target.Width,O.Y+Target.Height)),
    Target.LocalRect,Target.AbsoluteOpacity);
end;

procedure TGlassBackdrop.Paint;
begin
  Source.DrawRegion(Self);
end;

constructor TnbGlassPanel.CreatePanel(AOwner: TComponent; Scene: TGlassScene);
begin
  inherited Create(AOwner);
  FScene := Scene;
  HitTest := False;
  FTile := TBitmap.Create;
  FRim := TStrokeBrush.Create(TBrushKind.Gradient,0);
  FRim.Gradient.StartPosition.Point := PointF(0,0);
  FRim.Gradient.StopPosition.Point := PointF(0,1);
  FRim.Gradient.Color := $91FFFFFF;
  FRim.Gradient.Color1 := $45C7D4EC;
  FRim.Thickness := 1;
  FSheen := TBrush.Create(TBrushKind.Gradient,0);
  FSheen.Gradient.StartPosition.Point := PointF(0,0);
  FSheen.Gradient.StopPosition.Point := PointF(0,1);
  FSheen.Gradient.Color := $39F2F6FF;
  FSheen.Gradient.Color1 := $00B6DFFF;
end;

destructor TnbGlassPanel.Destroy;
begin
  FTile.Free;
  FRim.Free;
  FSheen.Free;
  inherited;
end;

// Cache both sides of the rim. Transparent corners would expose the
// rectangular FMX style of the parent instead of the window backdrop.
procedure TnbGlassPanel.UpdateTile(const Crop: TRect; RX, RY: Integer);
var Src, Sharp, Dst: TBitmapData;

  procedure CornerPixel(X,Y,Weight: Integer);
  begin
    var SX := Crop.Left+X;
    var SY := Crop.Top+Y;
    Dst.SetPixel(X,Y,Mix(Sharp.GetPixel(SX,SY),Src.GetPixel(SX,SY),Weight));
  end;

begin
  if (FRevision=FScene.FRevision) and (FCrop=Crop) and (FRX=RX) and (FRY=RY) then Exit;
  FTile.SetSize(Crop.Width,Crop.Height);
  if not FScene.FFrost.Map(TMapAccess.Read,Src) then Exit;
  try
    if not FScene.FSharp.Map(TMapAccess.Read,Sharp) then Exit;
    try
      if not FTile.Map(TMapAccess.Write,Dst) then Exit;
      try
        for var Y := 0 to Crop.Height-1 do
        begin
          if (Src.PixelFormat=Dst.PixelFormat) and (Src.BytesPerPixel=4) then
            System.Move(PByte(Src.GetScanline(Crop.Top+Y))[Crop.Left*4],
              PByte(Dst.GetScanline(Y))[0],Crop.Width*4)
          else
            for var X := 0 to Crop.Width-1 do
              Dst.SetPixel(X,Y,Src.GetPixel(Crop.Left+X,Crop.Top+Y));
          var Edge := Min(Y,Crop.Height-1-Y);
          if Edge>=RY then Continue;
          var DX := RX*(1-Sqrt(1-Sqr(1-(Edge+0.5)/RY)));
          for var X := 0 to Ceil(DX)-1 do
          begin
            var Weight := Max(0,Round((X+1-DX)*255));
            CornerPixel(X,Y,Weight);
            CornerPixel(Crop.Width-X-1,Y,Weight);
          end;
        end;
      finally
        FTile.Unmap(Dst);
      end;
    finally
      FScene.FSharp.Unmap(Sharp);
    end;
    FRevision := FScene.FRevision;
    FCrop := Crop;
    FRX := RX;
    FRY := RY;
  finally
    FScene.FFrost.Unmap(Src);
  end;
end;

procedure TnbGlassPanel.Paint;
var Origin: TPointF;
begin
  if (Min(Width,Height)<4) or (Min(FScene.Width,FScene.Height)<1) then Exit;
  var Radius := Min(18,Trunc(Min(Width,Height)/2));
  // Nested panels already sit on frosted glass. Leave their corners open
  // so they never sample the sharp wallpaper behind the outer surface.
  if Embedded then
  begin
    Radius := Min(Radius,12);
    Canvas.FillRect(RectF(1,1,Width-1,Min(22.0,Height-1)),Radius-1,Radius-1,
      [TCorner.TopLeft,TCorner.TopRight],AbsoluteOpacity*0.45,FSheen);
  end
  else if FScene.Glass then
  begin
    var Region := FScene.FFrost.BoundsF;
    if Root=FScene.Root then
    begin
      Origin := FScene.AbsoluteToLocal(LocalToAbsolute(PointF(0,0)));
      Region := FScene.SourceRect(RectF(Origin.X,Origin.Y,Origin.X+Width,Origin.Y+Height));
    end;
    var L := EnsureRange(Round(Region.Left),0,W-1);
    var T := EnsureRange(Round(Region.Top),0,H-1);
    var Crop := Rect(L,T,EnsureRange(Round(Region.Right),L+1,W),
      EnsureRange(Round(Region.Bottom),T+1,H));
    UpdateTile(Crop,Min(Crop.Width div 2,Round(Radius*Crop.Width/Width)),
      Min(Crop.Height div 2,Round(Radius*Crop.Height/Height)));
    Canvas.DrawBitmap(FTile,FTile.BoundsF,LocalRect,AbsoluteOpacity);
    Canvas.FillRect(RectF(1,1,Width-1,Min(27.0,Height-1)),Radius-1,Radius-1,
      [TCorner.TopLeft,TCorner.TopRight],AbsoluteOpacity,FSheen);
  end
  else begin
    Canvas.Fill.Color := Tint(Palettes[FScene.Theme].Surface,0,18,0);
    Canvas.FillRect(LocalRect,Radius,Radius,AllCorners,AbsoluteOpacity);
  end;
  var RimOpacity := AbsoluteOpacity * 0.52;
  if Embedded then RimOpacity := AbsoluteOpacity * 0.30;
  Canvas.DrawRect(RectF(0.5,0.5,Width-0.5,Height-0.5),Radius-0.5,Radius-0.5,
    AllCorners,RimOpacity,FRim);
end;

end.
