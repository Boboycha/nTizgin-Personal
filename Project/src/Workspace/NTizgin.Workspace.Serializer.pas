unit NTizgin.Workspace.Serializer;

interface

uses
  System.Classes, System.Generics.Collections, System.JSON, System.Types,
  nbDocking.PaneHost, nbDocking.PaneTree, nbDocking.Types,
  NTizgin.Terminal.Pane,
  NTizgin.UI.BrowserPane,
  NTizgin.Workspace.ContentFactory;

type
  TWorkspaceCreateWindowHostEvent = function(Sender: TObject;
    const ABounds: TRectF; AMaximized: Boolean): TnbDockingPaneHost of object;

  TNTizginWorkspaceSerializer = class
  private
    FDockHost: TnbDockingPaneHost;
    FFactory: TNTizginWorkspaceContentFactory;
    FFileName: string;
    FRestoring: Boolean;
    FBrowserPages: TJSONArray;
    FOnCreateWindowHost: TWorkspaceCreateWindowHostEvent;
    procedure Log(const AMessage: string);
    function SerializeNode(ANode: TPaneNode; AActiveLeaf: TPaneLeaf;
      const APath: string; var AActivePath: string): TJSONObject;
    function BuildNode(ATree: TPaneTree; AObject: TJSONObject;
      const APath, AActivePath: string; out AActiveLeaf: TPaneLeaf;
      ACreated: TList<TnbDockingPaneContent>): TPaneNode;
    procedure ReleaseCreated(ACreated: TList<TnbDockingPaneContent>);
    procedure SerializeHost(AHost: TnbDockingPaneHost; AObject: TJSONObject);
    function RestoreHost(AHost: TnbDockingPaneHost; AObject: TJSONObject;
      const ALogPrefix: string): Boolean;
    procedure AtomicWrite(const AText: string);
  protected
    procedure ReplaceFile(const ATempFile: string); virtual;
  public
    constructor Create(ADockHost: TnbDockingPaneHost;
      AFactory: TNTizginWorkspaceContentFactory; const AFileName: string);
    procedure Save; overload;
    procedure Save(const AWindowHosts: array of TnbDockingPaneHost); overload;
    function Restore: Boolean;
    property FileName: string read FFileName;
    property Restoring: Boolean read FRestoring;
    property OnCreateWindowHost: TWorkspaceCreateWindowHostEvent
      read FOnCreateWindowHost write FOnCreateWindowHost;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.Math, System.UITypes, FMX.Forms,
  NTizgin.Platform.WindowPlacement, NTizgin.App.Paths
  {$IFDEF MSWINDOWS}, Winapi.Windows{$ENDIF};

const
  WORKSPACE_VERSION = 2;

function JsonObject(AObject: TJSONObject; const AName: string): TJSONObject;
var
  Value: TJSONValue;
begin
  Result := nil;
  if AObject = nil then Exit;
  Value := AObject.GetValue(AName);
  if Value is TJSONObject then Result := TJSONObject(Value);
end;

function JsonArray(AObject: TJSONObject; const AName: string): TJSONArray;
var
  Value: TJSONValue;
begin
  Result := nil;
  if AObject = nil then Exit;
  Value := AObject.GetValue(AName);
  if Value is TJSONArray then Result := TJSONArray(Value);
end;

function JsonText(AObject: TJSONObject; const AName,
  ADefault: string): string;
var
  Value: TJSONValue;
begin
  Result := ADefault;
  if AObject = nil then Exit;
  Value := AObject.GetValue(AName);
  if Value <> nil then
    Result := Value.Value;
end;

function JsonInteger(AObject: TJSONObject; const AName: string;
  ADefault: Integer): Integer;
var
  Value: TJSONValue;
begin
  Result := ADefault;
  if AObject = nil then Exit;
  Value := AObject.GetValue(AName);
  if Value <> nil then
    Result := StrToIntDef(Value.Value, ADefault);
end;

function JsonBoolean(AObject: TJSONObject; const AName: string;
  ADefault: Boolean): Boolean;
var
  Value: TJSONValue;
begin
  Result := ADefault;
  if AObject = nil then Exit;
  Value := AObject.GetValue(AName);
  if Value is TJSONBool then
    Result := TJSONBool(Value).AsBoolean;
end;

function JsonPositiveSize(AValue: TJSONValue; out ASize: Single): Boolean;
var
  Number: Double;
begin
  Result := (AValue <> nil) and TryStrToFloat(AValue.Value, Number,
    TFormatSettings.Invariant) and not IsNan(Number) and not IsInfinite(Number)
    and (Number > 0);
  if Result then
    ASize := Number
  else
    ASize := 0;
end;

constructor TNTizginWorkspaceSerializer.Create(ADockHost: TnbDockingPaneHost;
  AFactory: TNTizginWorkspaceContentFactory; const AFileName: string);
begin
  inherited Create;
  if ADockHost = nil then
    raise EArgumentNilException.Create('ADockHost');
  if AFactory = nil then
    raise EArgumentNilException.Create('AFactory');
  if Trim(AFileName) = '' then
    raise EArgumentException.Create('AFileName');
  FDockHost := ADockHost;
  FFactory := AFactory;
  FFileName := AFileName;
end;

procedure TNTizginWorkspaceSerializer.Log(const AMessage: string);
begin
  try
    TFile.AppendAllText(NTizginDataFile('ntizgin.log'),
      FormatDateTime('yyyy-mm-dd hh:nn:ss.zzz', Now) + ' workspace: ' +
      AMessage + sLineBreak, TEncoding.UTF8);
  except
    // Workspace recovery must not depend on logging.
  end;
end;

function TNTizginWorkspaceSerializer.SerializeNode(ANode: TPaneNode;
  AActiveLeaf: TPaneLeaf; const APath: string;
  var AActivePath: string): TJSONObject;
var
  Leaf: TPaneLeaf;
  Split: TPaneSplit;
  Pane: TNTizginTerminalPane;
  Children, Sizes: TJSONArray;
  ChildObject: TJSONObject;
  I: Integer;
begin
  Result := nil;
  if ANode = nil then Exit;

  if ANode is TPaneLeaf then
  begin
    Leaf := TPaneLeaf(ANode);
    if Leaf.Content is TNTizginBrowserPane then
    begin
      Result := TJSONObject.Create;
      Result.AddPair('kind', 'leaf');
      Result.AddPair('contentKind', 'browser');
      var URL := TNTizginBrowserPane(Leaf.Content).LastPage;
      if URL <> '' then
      begin
        Result.AddPair('pageIndex', TJSONNumber.Create(FBrowserPages.Count));
        FBrowserPages.Add(URL);
      end;
      if Leaf = AActiveLeaf then AActivePath := APath;
      Exit;
    end;

    if not (Leaf.Content is TNTizginTerminalPane) then Exit;
    Pane := TNTizginTerminalPane(Leaf.Content);

    Result := TJSONObject.Create;
    Result.AddPair('kind', 'leaf');
    if Pane.IsLocalTerminal then
    begin
      Result.AddPair('contentKind', 'localTerminal');
      Result.AddPair('themeFile', Pane.Server.ThemeFile);
      Result.AddPair('fontFamily', Pane.Server.FontFamily);
      Result.AddPair('fontSize', TJSONNumber.Create(Pane.Server.FontSize));
      Result.AddPair('fontStyle', TJSONNumber.Create(Ord(Pane.Server.FontStyle)));
    end
    else
    begin
      if Pane.ServerId <= 0 then
      begin
        Result.Free;
        Exit(nil);
      end;
      Result.AddPair('contentKind', 'terminal');
      Result.AddPair('serverId', TJSONNumber.Create(Pane.ServerId));
    end;
    Result.AddPair('instance', TJSONNumber.Create(Pane.InstanceNumber));
    Result.AddPair('caption', Pane.Caption);
    if Leaf = AActiveLeaf then
      AActivePath := APath;
    Exit;
  end;

  Split := ANode.AsSplit;
  if Split = nil then Exit;
  Children := TJSONArray.Create;
  Sizes := TJSONArray.Create;
  try
    for I := 0 to Split.ChildCount - 1 do
    begin
      ChildObject := SerializeNode(Split.Children[I], AActiveLeaf,
        APath + '/' + I.ToString, AActivePath);
      if ChildObject <> nil then
      begin
        Children.AddElement(ChildObject);
        Sizes.AddElement(TJSONNumber.Create(Split.GetSize(I)));
      end;
    end;
    if Children.Count = 0 then Exit;

    Result := TJSONObject.Create;
    Result.AddPair('kind', 'split');
    if Split.Orientation = poHorizontal then
      Result.AddPair('orientation', 'horizontal')
    else
      Result.AddPair('orientation', 'vertical');
    Result.AddPair('children', Children);
    Result.AddPair('sizes', Sizes);
    Children := nil;
    Sizes := nil;
  finally
    Children.Free;
    Sizes.Free;
  end;
end;

function TNTizginWorkspaceSerializer.BuildNode(ATree: TPaneTree;
  AObject: TJSONObject; const APath, AActivePath: string;
  out AActiveLeaf: TPaneLeaf;
  ACreated: TList<TnbDockingPaneContent>): TPaneNode;
var
  Kind, ContentKind, Orientation: string;
  Pane: TnbDockingPaneContent;
  Leaf: TPaneLeaf;
  Split: TPaneSplit;
  Children, Sizes: TJSONArray;
  ChildObject: TJSONObject;
  ChildNode, Survivor: TPaneNode;
  ChildSizes: TList<Single>;
  FinalSizes: TArray<Single>;
  ChildSize: Single;
  SizesValid: Boolean;
  I: Integer;
begin
  Result := nil;
  if AObject = nil then Exit;
  Kind := JsonText(AObject, 'kind', '');

  if SameText(Kind, 'leaf') then
  begin
    ContentKind := JsonText(AObject, 'contentKind',
      JsonText(AObject, 'content', ''));
    Pane := FFactory.CreateContent(ContentKind, AObject);
    if Pane = nil then Exit;
    ACreated.Add(Pane);
    if (Pane is TNTizginBrowserPane) and (FBrowserPages <> nil) then
    begin
      var PageIndex := JsonInteger(AObject, 'pageIndex', -1);
      if (PageIndex >= 0) and (PageIndex < FBrowserPages.Count) and
        (FBrowserPages.Items[PageIndex] is TJSONString) then
        TNTizginBrowserPane(Pane).RestorePage(FBrowserPages.Items[PageIndex].Value);
    end;
    Leaf := TPaneLeaf.Create(ATree, Pane);
    if SameText(APath, AActivePath) then
      AActiveLeaf := Leaf;
    Exit(Leaf);
  end;

  if not SameText(Kind, 'split') then
  begin
    Log('invalid node kind skipped: ' + Kind);
    Exit;
  end;

  Children := JsonArray(AObject, 'children');
  if Children = nil then
  begin
    Log('split without children skipped');
    Exit;
  end;
  Sizes := JsonArray(AObject, 'sizes');
  SizesValid := (Sizes <> nil) and (Sizes.Count = Children.Count);
  Orientation := JsonText(AObject, 'orientation', 'horizontal');
  if SameText(Orientation, 'vertical') then
    Split := TPaneSplit.Create(ATree, poVertical)
  else
    Split := TPaneSplit.Create(ATree, poHorizontal);
  ChildSizes := TList<Single>.Create;
  try
    try
      for I := 0 to Children.Count - 1 do
    begin
      if not (Children.Items[I] is TJSONObject) then
      begin
        SizesValid := False;
        Continue;
      end;
      ChildObject := TJSONObject(Children.Items[I]);
      ChildNode := BuildNode(ATree, ChildObject,
        APath + '/' + I.ToString, AActivePath, AActiveLeaf, ACreated);
      if ChildNode = nil then Continue;
      Split.InsertChild(Split.ChildCount, ChildNode);
      if SizesValid and JsonPositiveSize(Sizes.Items[I], ChildSize) then
        ChildSizes.Add(ChildSize)
      else
      begin
        SizesValid := False;
        ChildSizes.Add(1);
      end;
    end;

    if Split.ChildCount = 0 then
    begin
      Split.Free;
      Exit(nil);
    end;
    if Split.ChildCount = 1 then
    begin
      Survivor := Split.Children[0];
      Split.RemoveChild(Survivor);
      Split.Free;
      Exit(Survivor);
    end;

    if SizesValid and (ChildSizes.Count = Split.ChildCount) then
    begin
      FinalSizes := ChildSizes.ToArray;
      Split.SetSizes(FinalSizes);
    end;
      Result := Split;
    except
      Split.Free;
      raise;
    end;
  finally
    ChildSizes.Free;
  end;
end;

procedure TNTizginWorkspaceSerializer.ReleaseCreated(
  ACreated: TList<TnbDockingPaneContent>);
var
  I: Integer;
begin
  for I := ACreated.Count - 1 downto 0 do
    FFactory.ReleaseContent(ACreated[I]);
  ACreated.Clear;
end;

procedure TNTizginWorkspaceSerializer.ReplaceFile(const ATempFile: string);
begin
{$IFDEF MSWINDOWS}
    if not MoveFileEx(PChar(ATempFile), PChar(FFileName),
      MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) then
      RaiseLastOSError;
{$ELSE}
    { SysUtils calls POSIX rename: replacement within this directory is atomic.
      Do not delete the previous workspace before a successful replacement. }
    if not System.SysUtils.RenameFile(ATempFile, FFileName) then
      RaiseLastOSError;
{$ENDIF}
end;

procedure TNTizginWorkspaceSerializer.AtomicWrite(const AText: string);
var
  TempFile: string;
begin
  ForceDirectories(ExtractFilePath(FFileName));
  TempFile := FFileName + '.tmp';
  try
    TFile.WriteAllText(TempFile, AText, TEncoding.UTF8);
    ReplaceFile(TempFile);
  finally
    if TFile.Exists(TempFile) then
      TFile.Delete(TempFile);
  end;
end;

procedure TNTizginWorkspaceSerializer.SerializeHost(AHost: TnbDockingPaneHost;
  AObject: TJSONObject);
var
  TabObject, TreeObject: TJSONObject;
  Tabs: TJSONArray;
  Tree: TPaneTree;
  ActivePath: string;
  I, SavedIndex, ActiveSavedIndex: Integer;
begin
  if (AHost = nil) or (AObject = nil) then Exit;
  Tabs := TJSONArray.Create;
  AObject.AddPair('tabs', Tabs);
  SavedIndex := 0;
  ActiveSavedIndex := -1;
  for I := 0 to AHost.TabCount - 1 do
  begin
    Tree := AHost.TabTree(I);
    if (Tree = nil) or (Tree.Root = nil) then Continue;
    ActivePath := '';
    TreeObject := SerializeNode(Tree.Root, AHost.TabActiveLeaf(I),
      '', ActivePath);
    if TreeObject = nil then Continue;
    TabObject := TJSONObject.Create;
    TabObject.AddPair('caption', AHost.TabCaption(I));
    TabObject.AddPair('activeLeaf', ActivePath);
    TabObject.AddPair('tree', TreeObject);
    Tabs.AddElement(TabObject);
    if I = AHost.ActiveTabIndex then
      ActiveSavedIndex := SavedIndex;
    Inc(SavedIndex);
  end;
  AObject.AddPair('activeTab', TJSONNumber.Create(ActiveSavedIndex));
  AObject.AddPair('focusMode', TJSONBool.Create(AHost.FocusMode and (ActiveSavedIndex >= 0)));
end;

procedure TNTizginWorkspaceSerializer.Save;
begin
  Save([]);
end;

procedure TNTizginWorkspaceSerializer.Save(
  const AWindowHosts: array of TnbDockingPaneHost);
var
  Root, WindowObject: TJSONObject;
  Windows: TJSONArray;
  Host: TnbDockingPaneHost;
  I: Integer;
begin
  if FRestoring or (FDockHost = nil) then Exit;
  Root := TJSONObject.Create;
  try
    FBrowserPages := TJSONArray.Create;
    Root.AddPair('version', TJSONNumber.Create(WORKSPACE_VERSION));
    if FDockHost.Root is TCommonCustomForm then
    begin
      WindowObject := TJSONObject.Create;
      Root.AddPair('mainWindow', WindowObject);
      SaveWindowBounds(TCommonCustomForm(FDockHost.Root), WindowObject);
    end;
    SerializeHost(FDockHost, Root);
    Windows := TJSONArray.Create;
    Root.AddPair('windows', Windows);
    for I := 0 to High(AWindowHosts) do
    begin
      Host := AWindowHosts[I];
      if (Host = nil) or (Host.TabCount = 0) then Continue;
      WindowObject := TJSONObject.Create;
      if Host.Root is TCommonCustomForm then
        SaveWindowBounds(TCommonCustomForm(Host.Root), WindowObject);
      SerializeHost(Host, WindowObject);
      if WindowObject.GetValue<TJSONArray>('tabs').Count > 0 then
        Windows.AddElement(WindowObject)
      else
        WindowObject.Free;
    end;
    // Publish the encrypted snapshot before the layout, retire its predecessor
    // only after atomic replacement. Never put a URL into the workspace file.
    var Snapshot := TGUID.NewGuid.ToString;
    if FBrowserPages.Count > 0 then
      try
        FFactory.SaveBrowserPages(FFileName, Snapshot, FBrowserPages.ToJSON);
        Root.AddPair('browserSnapshot', Snapshot);
      except
        on E: Exception do Log('browser snapshot unavailable: ' + E.ClassName);
      end;
    AtomicWrite(Root.Format(2));
    try
      FFactory.PruneBrowserPages(FFileName, Snapshot);
    except
      on E: Exception do Log('browser cleanup skipped: ' + E.ClassName);
    end;
    Log(Format('save success: path=%s tabs=%d windows=%d',
      [FFileName, Root.GetValue<TJSONArray>('tabs').Count, Windows.Count]));
  except
    on E: Exception do
      Log('save failed: ' + E.ClassName + ': ' + E.Message);
  end;
  FreeAndNil(FBrowserPages);
  Root.Free;
end;

function TNTizginWorkspaceSerializer.RestoreHost(AHost: TnbDockingPaneHost;
  AObject: TJSONObject; const ALogPrefix: string): Boolean;
var
  TabObject, TreeObject: TJSONObject;
  Tabs: TJSONArray;
  Node: TPaneNode;
  ActiveLeaf: TPaneLeaf;
  Created: TList<TnbDockingPaneContent>;
  Caption, ActivePath: string;
  ActiveSavedIndex: Integer;
  I, TabIndex, FirstRestoredTab, ActiveRestoredTab, RestoredLeaves: Integer;
begin
  Result := False;
  if (AHost = nil) or (AObject = nil) then Exit;
  Tabs := JsonArray(AObject, 'tabs');
  if Tabs = nil then
    raise EConvertError.Create(ALogPrefix + ' tabs array is missing');

  ActiveSavedIndex := JsonInteger(AObject, 'activeTab', -1);
  FirstRestoredTab := -1;
  ActiveRestoredTab := -1;
  RestoredLeaves := 0;
  for I := 0 to Tabs.Count - 1 do
  begin
    if not (Tabs.Items[I] is TJSONObject) then
    begin
      Log(Format('%s tab %d skipped: not an object', [ALogPrefix, I]));
      Continue;
    end;
    TabObject := TJSONObject(Tabs.Items[I]);
    TreeObject := JsonObject(TabObject, 'tree');
    if TreeObject = nil then
    begin
      Log(Format('%s tab %d skipped: tree is missing', [ALogPrefix, I]));
      Continue;
    end;

    Caption := Trim(JsonText(TabObject, 'caption', 'Group'));
    if Caption = '' then Caption := 'Group';
    ActivePath := JsonText(TabObject, 'activeLeaf', '');
    TabIndex := AHost.AddTab(Caption);
    Created := TList<TnbDockingPaneContent>.Create;
    Node := nil;
    try
      try
        ActiveLeaf := nil;
        Node := BuildNode(AHost.TabTree(TabIndex), TreeObject, '',
          ActivePath, ActiveLeaf, Created);
        if Node = nil then
        begin
          ReleaseCreated(Created);
          AHost.CloseTab(TabIndex);
          Log(Format('%s tab %d skipped: no restorable documents',
            [ALogPrefix, I]));
          Continue;
        end;
        AHost.ReplaceTabTree(TabIndex, Node, ActiveLeaf);
        Node := nil;
        Inc(RestoredLeaves, Created.Count);
        if FirstRestoredTab < 0 then FirstRestoredTab := TabIndex;
        if I = ActiveSavedIndex then ActiveRestoredTab := TabIndex;
        Result := True;
      except
        on E: Exception do
        begin
          { ReplaceTabTree adopts the root before activation callbacks run.
            On failure, clear the host's root/active references first. Closing
            a populated tab would queue another free of the created contents. }
          if (Node <> nil) and (AHost.TabTree(TabIndex) <> nil) and
            (AHost.TabTree(TabIndex).Root = Node) then
          begin
            Node := nil;
            AHost.ReplaceTabTree(TabIndex, nil, nil);
          end;
          Node.Free;
          ReleaseCreated(Created);
          AHost.CloseTab(TabIndex);
          Log(Format('%s tab %d restore failed: %s: %s',
            [ALogPrefix, I, E.ClassName, E.Message]));
        end;
      end;
    finally
      Created.Free;
    end;
  end;

  if ActiveRestoredTab >= 0 then
  begin
    AHost.ActivateTab(ActiveRestoredTab);
    // Only project the original group, never a fallback tab after recovery.
    AHost.FocusMode := JsonBoolean(AObject, 'focusMode', False);
  end
  else if FirstRestoredTab >= 0 then
    AHost.ActivateTab(FirstRestoredTab);
  Log(Format('%s restore: tabs=%d leaves=%d',
    [ALogPrefix, AHost.TabCount, RestoredLeaves]));
end;

function TNTizginWorkspaceSerializer.Restore: Boolean;
var
  Text: string;
  Value: TJSONValue;
  Root, WindowObject: TJSONObject;
  Windows: TJSONArray;
  Host: TnbDockingPaneHost;
  Bounds: TRectF;
  Form: TCommonCustomForm;
  Version, I, RestoredWindowCount: Integer;
begin
  Result := False;
  if FRestoring or not TFile.Exists(FFileName) then Exit;
  Log('restore start: path=' + FFileName);
  Value := nil;
  FRestoring := True;
  try
    try
      Text := TFile.ReadAllText(FFileName, TEncoding.UTF8);
      Value := TJSONObject.ParseJSONValue(Text);
      if not (Value is TJSONObject) then
        raise EConvertError.Create('workspace root is not a JSON object');
      Root := TJSONObject(Value);
      Version := JsonInteger(Root, 'version', -1);
      if not (Version in [1, WORKSPACE_VERSION]) then
        raise EConvertError.CreateFmt('unsupported workspace version %d',
          [Version]);

      WindowObject := JsonObject(Root, 'mainWindow');
      if (WindowObject <> nil) and (FDockHost.Root is TCommonCustomForm) and
        ReadWindowBounds(WindowObject, Bounds) then
      try
        Form := TCommonCustomForm(FDockHost.Root);
        Form.Position := TFormPosition.Designed;
        Form.SetBoundsF(Bounds);
        if JsonBoolean(WindowObject, 'maximized', False) then
          Form.WindowState := TWindowState.wsMaximized;
      except
        on E: Exception do Log('main window bounds skipped: ' + E.ClassName);
      end;
      try
        var Pages := FFactory.LoadBrowserPages(FFileName, JsonText(Root, 'browserSnapshot', ''));
        if Pages <> '' then
        begin
          var Parsed := TJSONObject.ParseJSONValue(Pages);
          if Parsed is TJSONArray then FBrowserPages := TJSONArray(Parsed)
          else Parsed.Free;
        end;
      except
        on E: Exception do Log('browser restore skipped: ' + E.ClassName);
      end;
      Result := RestoreHost(FDockHost, Root, 'main');
      RestoredWindowCount := 0;
      if (Version >= 2) and Assigned(FOnCreateWindowHost) then
      begin
        Windows := JsonArray(Root, 'windows');
        if Windows <> nil then
          for I := 0 to Windows.Count - 1 do
          begin
            if not (Windows.Items[I] is TJSONObject) then Continue;
            WindowObject := TJSONObject(Windows.Items[I]);
            Host := nil;
            try
              { Validate before creating a visible window. A broken window must
                not prevent later independent windows from being recovered. }
              if not (WindowObject.GetValue('tabs') is TJSONArray) then
                raise EConvertError.Create('window tabs array is missing or invalid');
              if WindowObject.GetValue<TJSONArray>('tabs').Count = 0 then Continue;
              if not ReadWindowBounds(WindowObject, Bounds) then
                Bounds := RectF(100, 100, 1124, 740);
              Host := FOnCreateWindowHost(Self, Bounds,
                JsonBoolean(WindowObject, 'maximized', False));
              if Host = nil then
              begin
                Log(Format('window %d skipped: host was not created', [I]));
                Continue;
              end;
              if RestoreHost(Host, WindowObject, Format('window %d', [I])) then
              begin
                Inc(RestoredWindowCount);
                Result := True;
              end
              else if Host.Root is TCommonCustomForm then
                TCommonCustomForm(Host.Root).Close;
            except
              on E: Exception do
              begin
                if Host <> nil then
                  if Host.TabCount > 0 then
                  begin
                    { Keep any documents already restored in this window. }
                    Inc(RestoredWindowCount);
                    Result := True;
                  end
                  else if Host.Root is TCommonCustomForm then
                    TCommonCustomForm(Host.Root).Close;
                Log(Format('window %d restore failed: %s: %s',
                  [I, E.ClassName, E.Message]));
              end;
            end;
          end;
      end;
      Log(Format('restore success: version=%d windows=%d',
        [Version, RestoredWindowCount]));
    except
      on E: Exception do
      begin
        Result := False;
        Log('restore failed: ' + E.ClassName + ': ' + E.Message);
      end;
    end;
  finally
    FreeAndNil(FBrowserPages);
    Value.Free;
    FRestoring := False;
  end;
end;

end.
