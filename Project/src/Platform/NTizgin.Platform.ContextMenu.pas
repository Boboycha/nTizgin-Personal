unit NTizgin.Platform.ContextMenu;

interface

uses System.Types, FMX.Controls, FMX.Menus;

procedure ShowNTizginContextMenu(AMenu: TPopupMenu; AAnchor: TControl;
  const AScreenPoint: TPointF);

implementation

{$IF Defined(MACOS) and not Defined(IOS)}
uses
  System.Classes, System.SysUtils, System.TypInfo, System.Generics.Collections,
  FMX.Types, FMX.Forms, FMX.Platform.Mac, FMX.Helpers.Mac,
  Macapi.AppKit, Macapi.Foundation, Macapi.CocoaTypes, Macapi.ObjectiveC,
  Macapi.Helpers, Macapi.ObjCRuntime;

type
  TPopupMenuAccess = class(TPopupMenu);
  TMenuItemAccess = class(TMenuItem);
  TMenuSelection = class(TComponent)
  private
    FItems: TList<TMenuItem>;
    FSelected: TMenuItem;
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    constructor Create; reintroduce;
    destructor Destroy; override;
    function Add(AItem: TMenuItem): Integer;
    procedure Select(AIndex: NativeInt);
  end;

  INTizginMenuTarget = interface(NSObject)
    ['{44FB60CD-1B04-4574-B28F-BD19EA79AD71}']
    procedure invokeMenuItem(Sender: Pointer); cdecl;
  end;

  TNativeMenuTarget = class(TOCLocal)
  private
    FSelection: TMenuSelection;
  public
    constructor Create(ASelection: TMenuSelection);
    function GetObjectiveCClass: PTypeInfo; override;
    procedure invokeMenuItem(Sender: Pointer); cdecl;
  end;

constructor TMenuSelection.Create;
begin
  inherited Create(nil);
  FItems := TList<TMenuItem>.Create;
end;

destructor TMenuSelection.Destroy;
var Item: TMenuItem;
begin
  for Item in FItems do
    if Item <> nil then Item.RemoveFreeNotification(Self);
  FItems.Free;
  inherited;
end;

procedure TMenuSelection.Notification(AComponent: TComponent; Operation: TOperation);
var I: Integer;
begin
  inherited;
  if (Operation <> opRemove) or (FItems = nil) then Exit;
  for I := 0 to FItems.Count - 1 do
    if FItems[I] = AComponent then FItems[I] := nil;
  if FSelected = AComponent then FSelected := nil;
end;

function TMenuSelection.Add(AItem: TMenuItem): Integer;
begin
  Result := FItems.Add(AItem);
  AItem.FreeNotification(Self);
end;

procedure TMenuSelection.Select(AIndex: NativeInt);
begin
  if (AIndex >= 0) and (AIndex < FItems.Count) then
    FSelected := FItems[AIndex];
end;

constructor TNativeMenuTarget.Create(ASelection: TMenuSelection);
begin
  inherited Create;
  FSelection := ASelection;
end;

function TNativeMenuTarget.GetObjectiveCClass: PTypeInfo;
begin
  Result := TypeInfo(INTizginMenuTarget);
end;

procedure TNativeMenuTarget.invokeMenuItem(Sender: Pointer);
begin
  FSelection.Select(TNSMenuItem.Wrap(Sender).tag);
end;

function BuildNativeMenu(const Source: IItemsContainer; Selection: TMenuSelection;
  Target: TNativeMenuTarget): NSMenu;
var
  I: Integer;
  Item: TMenuItem;
  NativeItem: NSMenuItem;
  Submenu: NSMenu;
  Children: IItemsContainer;
  Key: Char;
  Modifiers: NSUInteger;
begin
  Result := TNSMenu.Wrap(TNSMenu.Alloc.initWithTitle(StrToNSStr('')));
  try
    Result.setAutoenablesItems(False);
    for I := 0 to Source.GetItemsCount - 1 do
    begin
      if not (Source.GetItem(I) is TMenuItem) then Continue;
      Item := TMenuItem(Source.GetItem(I));
      if not Item.Visible then Continue;
      if Item.Text = '-' then
      begin
        Result.addItem(TNSMenuItem.Wrap(TNSMenuItem.OCClass.separatorItem));
        Continue;
      end;
      NativeItem := TNSMenuItem.Wrap(TNSMenuItem.Alloc.initWithTitle(
        StrToNSStr(DelAmp(Item.Text)), sel_getUid('invokeMenuItem:'), StrToNSStr('')));
      try
        NativeItem.setTarget(Target.GetObjectID);
        NativeItem.setTag(Selection.Add(Item));
        NativeItem.setEnabled(Item.Enabled);
        if Item.IsChecked then NativeItem.setState(NSOnState);
        if Item.ShortCut <> 0 then
        begin
          FMX.Helpers.Mac.ShortCutToMacKey(Item.ShortCut, Key, Modifiers);
          NativeItem.setKeyEquivalent(StrToNSStr(Key));
          NativeItem.setKeyEquivalentModifierMask(Modifiers);
        end;
        if Supports(Item, IItemsContainer, Children) and (Children.GetItemsCount > 0) then
        begin
          Submenu := BuildNativeMenu(Children, Selection, Target);
          try NativeItem.setSubmenu(Submenu); finally Submenu.release; end;
        end;
        Result.addItem(NativeItem);
      finally NativeItem.release; end;
    end;
  except Result.release; raise; end;
end;
{$ENDIF}

procedure ShowNTizginContextMenu(AMenu: TPopupMenu; AAnchor: TControl;
  const AScreenPoint: TPointF);
{$IF Defined(MACOS) and not Defined(IOS)}
var
  Form: TCommonCustomForm;
  View: NSView;
  Point: TPointF;
  Location: NSPoint;
  Selection: TMenuSelection;
  Target: TNativeMenuTarget;
  NativeMenu: NSMenu;
  Pool: NSAutoreleasePool;
{$ENDIF}
begin
  AMenu.PopupComponent := AAnchor;
{$IF Defined(MACOS) and not Defined(IOS)}
  if (AAnchor.Root = nil) or not (AAnchor.Root.GetObject is TCommonCustomForm) then Exit;
  Form := TCommonCustomForm(AAnchor.Root.GetObject);
  TPopupMenuAccess(AMenu).DoPopup;
  View := TNSView.Wrap(WindowHandleToPlatform(Form.Handle).Wnd.contentView);
  Point := Form.ScreenToClient(AScreenPoint);
  if View.isFlipped then Location := NSMakePoint(Point.X, Point.Y)
  else Location := NSMakePoint(Point.X, View.bounds.size.height - Point.Y);
  Pool := TNSAutoreleasePool.Create;
  Selection := TMenuSelection.Create;
  try
    Target := TNativeMenuTarget.Create(Selection);
    try
      NativeMenu := BuildNativeMenu(AMenu as IItemsContainer, Selection, Target);
      try
        NativeMenu.popUpMenuPositioningItem(nil, Location, View);
      finally NativeMenu.release; end;
    finally Target.Free; end;
    // Run FMX actions after AppKit has finished tracking and released its menu.
    if (Selection.FSelected <> nil) and Selection.FSelected.Enabled and
      Selection.FSelected.Visible then TMenuItemAccess(Selection.FSelected).Click;
  finally Selection.Free; Pool.release; end;
{$ELSE}
  AMenu.Popup(AScreenPoint.X, AScreenPoint.Y);
{$ENDIF}
end;

end.
