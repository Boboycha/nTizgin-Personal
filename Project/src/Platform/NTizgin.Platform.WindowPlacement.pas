unit NTizgin.Platform.WindowPlacement;

interface

uses
  System.Types, System.JSON, FMX.Forms;

type
  TWindowMonitor = record
    Key: string;
    Area: TRectF;
    Primary: Boolean;
  end;

function ResolveWindowBounds(Data: TJSONObject; const Monitors: TArray<TWindowMonitor>;
  out Bounds: TRectF; CenterWidth: Integer = 0; CenterHeight: Integer = 0): Boolean;
procedure SaveWindowBounds(Form: TCommonCustomForm; Data: TJSONObject);
function ReadWindowBounds(Data: TJSONObject; out Bounds: TRectF): Boolean;
procedure PositionLogin(Form: TCommonCustomForm; const Workspace: string);

implementation

uses
  System.SysUtils, System.UITypes, System.Math, System.IOUtils, FMX.Types
  {$IFDEF MSWINDOWS}, Winapi.Windows, Winapi.MultiMon{$ENDIF}
  {$IF Defined(MACOS) and not Defined(IOS)}
  , Macapi.AppKit, Macapi.Foundation, Macapi.Helpers, Macapi.CoreFoundation,
    Macapi.CoreGraphics
  {$ENDIF};

{$IF Defined(MACOS) and not Defined(IOS)}
function CGDisplayCreateUUIDFromDisplayID(Display: UInt32): CFUUIDRef;
  cdecl; external libCoreGraphics name 'CGDisplayCreateUUIDFromDisplayID';
{$ENDIF}

function MonitorKey(const Display: TDisplay): string;
begin
  Result := '';
  if Display.Id = 0 then Exit;
  {$IF Defined(MACOS) and not Defined(IOS)}
  // FMX Id is an NSScreen pointer, valid only for this process.
  var Screens := TNSScreen.OCClass.screens;
  if (Display.Index < 0) or (Display.Index >= Integer(Screens.count)) then Exit;
  var Native := TNSScreen.Wrap(Screens.objectAtIndex(Display.Index));
  var Number := Native.deviceDescription.objectForKey(
    NSObjectToID(StrToNSStr('NSScreenNumber')));
  if Number = nil then Exit;
  var UUID := CGDisplayCreateUUIDFromDisplayID(TNSNumber.Wrap(Number).unsignedIntValue);
  if UUID = nil then Exit;
  try
    var S := CFUUIDCreateString(nil, UUID);
    if S <> nil then
    try
      Result := CFStringRefToStr(S);
    finally
      CFRelease(S);
    end;
  finally
    CFRelease(UUID);
  end;
  {$ELSEIF Defined(MSWINDOWS)}
  var Info: MONITORINFOEXW;
  Info.cbSize := SizeOf(Info);
  if GetMonitorInfo(Display.Id, @Info) then
    Result := string(PWideChar(@Info.szDevice[0]));
  {$ENDIF}
end;

function CurrentMonitors: TArray<TWindowMonitor>;
begin
  Result := nil;
  for var I := 0 to Screen.DisplayCount - 1 do
  begin
    var Display := Screen.Displays[I];
    if Display.Workarea.IsEmpty then Continue;
    var N := Length(Result);
    SetLength(Result, N+1);
    Result[N].Area := Display.Workarea;
    Result[N].Primary := Display.Primary;
    Result[N].Key := MonitorKey(Display);
  end;
end;

procedure SaveWindowBounds(Form: TCommonCustomForm; Data: TJSONObject);
begin
  Data.AddPair('left', TJSONNumber.Create(Form.Left));
  Data.AddPair('top', TJSONNumber.Create(Form.Top));
  Data.AddPair('width', TJSONNumber.Create(Form.Width));
  Data.AddPair('height', TJSONNumber.Create(Form.Height));
  Data.AddPair('maximized', TJSONBool.Create(Form.WindowState = TWindowState.wsMaximized));
  try
    var Display := Screen.DisplayFromForm(Form);
    var Key := MonitorKey(Display);
    if Key <> '' then Data.AddPair('display', Key);
    Data.AddPair('workLeft', TJSONNumber.Create(Round(Display.Workarea.Left)));
    Data.AddPair('workTop', TJSONNumber.Create(Round(Display.Workarea.Top)));
  except
    // A display can disappear while shutting down. Keep absolute bounds.
  end;
end;

function ResolveWindowBounds(Data: TJSONObject; const Monitors: TArray<TWindowMonitor>;
  out Bounds: TRectF; CenterWidth, CenterHeight: Integer): Boolean;

  function Coord(const Name: string; Default: Integer): Integer;
  begin
    var Value := Data.GetValue(Name);
    if (Value is TJSONNumber) and TryStrToInt(Value.Value, Result) and
      InRange(Result, -1000000, 1000000) then Exit;
    Result := Default;
  end;

begin
  Result := False;
  if (Data = nil) or (Length(Monitors) = 0) then Exit;
  var X := Coord('left', 100);
  var Y := Coord('top', 100);
  var W := Max(400, Coord('width', 1024));
  var H := Max(300, Coord('height', 640));
  var Key := '';
  if Data.GetValue('display') is TJSONString then Key := Data.GetValue('display').Value;
  var Target := -1;
  var Primary := 0;
  var Best := Single(0);
  for var I := 0 to High(Monitors) do
  begin
    if Monitors[I].Primary then Primary := I;
    if Key <> '' then
    begin
      if SameText(Key, Monitors[I].Key) then
      begin
        Target := I;
        Inc(X, Round(Monitors[I].Area.Left) - Coord('workLeft', Round(Monitors[I].Area.Left)));
        Inc(Y, Round(Monitors[I].Area.Top) - Coord('workTop', Round(Monitors[I].Area.Top)));
        Break;
      end;
    end
    else
    begin
      var R := TRectF.Intersect(RectF(X,Y,X+W,Y+H), Monitors[I].Area);
      if not R.IsEmpty and (R.Width * R.Height > Best) then
      begin
        Target := I;
        Best := R.Width * R.Height;
      end;
    end;
  end;
  var Center := (Target < 0) or (CenterWidth > 0);
  if Target < 0 then Target := Primary;
  var Area := Monitors[Target].Area;
  if Area.IsEmpty then Exit;
  if CenterWidth > 0 then
  begin
    W := CenterWidth;
    H := CenterHeight;
  end;
  W := Min(W, Floor(Area.Width));
  H := Min(H, Floor(Area.Height));
  if Center then
  begin
    X := Round(Area.CenterPoint.X - W/2);
    Y := Round(Area.CenterPoint.Y - H/2);
  end;
  X := EnsureRange(X, Round(Area.Left), Round(Area.Right) - W);
  Y := EnsureRange(Y, Round(Area.Top), Round(Area.Bottom) - H);
  Bounds := RectF(X,Y,X+W,Y+H);
  Result := True;
end;

function ReadWindowBounds(Data: TJSONObject; out Bounds: TRectF): Boolean;
begin
  try
    Result := ResolveWindowBounds(Data, CurrentMonitors, Bounds);
  except
    Result := False;
  end;
end;

procedure PositionLogin(Form: TCommonCustomForm; const Workspace: string);
var
  Bounds: TRectF;
begin
  try
    if not TFile.Exists(Workspace) then Exit;
    var Root := TJSONObject.ParseJSONValue(TFile.ReadAllText(Workspace, TEncoding.UTF8));
    try
      if (Root is TJSONObject) and (TJSONObject(Root).GetValue('mainWindow') is TJSONObject)
        and ResolveWindowBounds(TJSONObject(TJSONObject(Root).GetValue('mainWindow')),
          CurrentMonitors, Bounds, Form.Width, Form.Height) then
      begin
        Form.Position := TFormPosition.Designed;
        Form.SetBoundsF(Bounds);
      end;
    finally
      Root.Free;
    end;
  except
    // Invalid workspace data must never prevent sign-in.
    Form.Position := TFormPosition.ScreenCenter;
  end;
end;

end.
