unit NTizgin.SFTP.Frame;

interface

uses
  System.Classes, System.UITypes, FMX.Objects, UniList.Control, NTizgin.SFTP.TransferManager,
  FMX.Types, FMX.Controls, FMX.Forms, FMX.Layouts,
  FMX.StdCtrls, FMX.ListBox, nbFilePane, FMX.Controls.Presentation,
  nbDocking.Types, nbDocking.PaneHost;

type
  TNTizginSFTPFrame = class(TFrame)
    TransferPanel: TLayout;
    TransferFooter: TLayout;
    TransferGrip: TRectangle;
    TransferSplitter: TSplitter;
    TransferLabel: TLabel;
    ProgressBar: TProgressBar;
    CancelButton: TButton;
    StatusLabel: TLabel;
    FilePanelsHost: TnbDockingPaneHost;
    LeftLayout: TnbDockingPaneContent;
    LeftSelector: TComboBox;
    LeftPane: TnbFilePane;
    RightLayout: TnbDockingPaneContent;
    RightSelector: TComboBox;
    RightPane: TnbFilePane;
    LocalPaneButton: TSpeedButton;
    procedure TransferSplitterMoved(Sender: TObject);
  private
    FTransferHeight: Single;
    FQueue: TUniListView;
    FManager: TNTizginSFTPTransferManager;
    FBar: TRectangle;
    FIndicator: TRectangle;
    FTabs: array[0..2] of TText;
    FAction: TButton;
    FLimit, FLess, FMore: TText;
    FPage: Integer;
    FWasBusy, FExpanded: Boolean;
    procedure SwitchPage(Sender: TObject);
    procedure LimitChanged(Sender: TObject);
    procedure ItemAction(Sender: TObject);
    procedure QueueAction(Sender: TObject; const AItemIndex: Integer;
      const AActionName: string);
    procedure ItemClicked(Sender: TObject; const Index: Integer);
    function SelectedJob: Integer;
    procedure RenderQueue;
    procedure LayoutBar;
    procedure FitTransfer;
  protected
    procedure Resize; override;
  public
    procedure SetupQueue;
    procedure ApplyQueueColors(Background, Surface, Text, Accent: TAlphaColor);
    procedure UpdateQueue(Manager: TNTizginSFTPTransferManager; Busy: Boolean);
    procedure SetTransferVisible(Busy, ShowStatus: Boolean);
  end;

implementation

uses System.Generics.Collections, UniList.Items, System.Math, System.SysUtils, FMX.Graphics, nbSFTPTransfer.Queue, UniList.Types, UniList.Columns;

{$R *.fmx}

procedure TNTizginSFTPFrame.SetupQueue;
  function LimitLabel(const AName, Caption: string; X, Delta: Integer): TText;
  begin
    Result := TText.Create(Self);
    Result.Name := AName;
    Result.Parent := TransferFooter;
    Result.SetBounds(X,0,28,32);
    Result.Text := Caption;
    Result.Tag := Delta;
    Result.Hint := 'Параллельные передачи (1–8)';
    Result.ShowHint := True;
    Result.HitTest := True;
    if Delta <> 0 then
    begin
      Result.Cursor := crHandPoint;
      Result.Font.Size := 18;
      Result.OnClick := LimitChanged;
    end;
  end;
begin
  FBar := TRectangle.Create(Self);
  FBar.Stroke.Kind := TBrushKind.None;
  FBar.Parent := TransferPanel;
  FBar.Align := TAlignLayout.Top;
  FBar.Height := 30;
  for var I := 0 to High(FTabs) do
  begin
    FTabs[I] := TText.Create(Self);
    FTabs[I].Parent := FBar;
    FTabs[I].Tag := I;
    FTabs[I].Name := 'QueueTab' + I.ToString;
    FTabs[I].HitTest := True;
    FTabs[I].Cursor := crHandPoint;
    FTabs[I].WordWrap := False;
    FTabs[I].TextSettings.Font.Size := 12;
    FTabs[I].OnClick := SwitchPage;
  end;
  FAction := TButton.Create(Self);
  FAction.Parent := FBar;
  FAction.Name := 'QueueAction';
  FIndicator := TRectangle.Create(Self);
  FIndicator.Parent := FBar;
  FIndicator.HitTest := False;
  FIndicator.Stroke.Kind := TBrushKind.None;
  FAction.OnClick := ItemAction;
  FLess := LimitLabel('QueueLess','−',0,-1);
  FLimit := LimitLabel('QueueLimit','×4',28,0);
  FMore := LimitLabel('QueueMore','+',56,1);
  TransferLabel.Margins.Left := 90;
  LayoutBar;
  FQueue := TUniListView.Create(Self);
  FQueue.Name := 'QueueList';
  FQueue.Parent := TransferPanel;
  FQueue.Align := TAlignLayout.Client;
  FQueue.ViewMode := uvmList;
  FQueue.TreeKeyField := 'node';
  FQueue.TreeParentField := 'parent';
  FQueue.TreeColumn := 'path';
  FQueue.TreeIndent := 16;
  FQueue.Actions.Clear;
  with FQueue.Actions.Add do
  begin
    Name := 'cancel';
    Caption := 'Отменить передачу';
    Icon := uviCancel;
    Width := 20;
    VisibleField := 'canCancel';
  end;
  FQueue.OnItemAction := QueueAction;
  FQueue.Columns.Clear;
  FQueue.ContentPadding := 0;
  FQueue.CornerRadius := 0;
  FQueue.ListHeaderHeight := 0;
  FQueue.ListRowHeight := 26;
  FQueue.ListAutoRowHeight := False;
  FQueue.ListGridLines := False;
  FQueue.AllowColumnReorder := False;
  FQueue.FontSize := 12;
  FQueue.OnItemClick := ItemClicked;
  with FQueue.Columns.Add do
  begin
    FieldName := 'path';
    WidthMode := ucwmFill;
    MaxWidth := 16384;
    Sortable := False;
  end;
  with FQueue.Columns.Add do
  begin
    FieldName := 'state';
    WidthMode := ucwmFixed;
    Width := 118;
    Sortable := False;
  end;
end;

procedure TNTizginSFTPFrame.ApplyQueueColors(Background, Surface, Text, Accent: TAlphaColor);
begin
  TransferGrip.Fill.Color := Text;
  TransferGrip.Opacity := 0.55;
  FBar.Fill.Color := Surface;
  FIndicator.Fill.Color := Accent;
  for var Tab in FTabs do Tab.Color := Text;
  FLimit.Color := Text;
  FLess.Color := Accent;
  FMore.Color := Accent;
  FQueue.BackgroundColor := Background;
  FQueue.CardColor := Background;
  FQueue.AlternateRowColor := Surface;
  FQueue.CardHotColor := Surface;
  FQueue.CardSelectedColor := $40000000 or (Accent and $FFFFFF);
  FQueue.HeaderColor := Background;
  FQueue.TextColor := Text;
  FQueue.SecondaryTextColor := Text;
  FQueue.AccentColor := Accent;
end;

procedure TNTizginSFTPFrame.LayoutBar;
begin
  if FIndicator = nil then Exit;
  var W := Max(0,Width-4);
  var ButtonWidth := Min(118.0, W * 0.28);
  if FPage <> 2 then ButtonWidth := 0;
  var TabWidth := (W - ButtonWidth) / 3;
  for var I := 0 to High(FTabs) do
    FTabs[I].SetBounds(I * TabWidth,1,TabWidth,28);
  FIndicator.SetBounds(FPage*TabWidth+3,28,Max(0,TabWidth-6),2);
  FAction.SetBounds(W-ButtonWidth,2,ButtonWidth,26);
end;

procedure TNTizginSFTPFrame.SwitchPage(Sender: TObject);
begin
  FPage := TControl(Sender).Tag;
  LayoutBar;
  FQueue.Clear;
  FQueue.ScrollY := 0;
  RenderQueue;
end;

procedure TNTizginSFTPFrame.LimitChanged(Sender: TObject);
begin
  if FManager <> nil then
    FManager.SetParallelism(FManager.Queue.Limit + TControl(Sender).Tag);
end;

function TNTizginSFTPFrame.SelectedJob: Integer;
begin
  Result := -1;
  var Index := FQueue.SelectedIndex;
  if (Index >= 0) and (Index < FQueue.Items.Count) then
    Result := StrToIntDef(FQueue.Items[Index].ID,-1);
end;

procedure TNTizginSFTPFrame.ItemAction(Sender: TObject);
begin
  if FManager = nil then Exit;
  if FPage = 2 then FManager.Retry(SelectedJob);
end;

procedure TNTizginSFTPFrame.QueueAction(Sender: TObject; const AItemIndex: Integer;
  const AActionName: string);
begin
  if (FManager = nil) or (FPage <> 0) or (AActionName <> 'cancel') or
     (AItemIndex < 0) or (AItemIndex >= FQueue.Items.Count) then Exit;
  var Row := FQueue.Items[AItemIndex];
  if Row.ID.StartsWith('dir:') then
  begin
    FManager.CancelBranch(Row.FieldAsInteger('root',-1),Row.FieldAsString('prefix',''));
    Exit;
  end;
  var ID := StrToIntDef(Row.ID,-1);
  if (ID >= 0) and (ID < FManager.Queue.Count) and
     (FManager.Queue[ID].State in [jsWaiting, jsRunning, jsFolder]) then
    FManager.CancelItem(ID);
end;

procedure TNTizginSFTPFrame.ItemClicked(Sender: TObject; const Index: Integer);
begin
  if FManager = nil then Exit;
  var ID := SelectedJob;
  FAction.Visible := FPage = 2;
  FQueue.ShowHint := (ID >= 0) and (ID < FManager.Queue.Count);
  if FQueue.ShowHint then
    FQueue.Hint := Trim(FManager.Queue[ID].Name + '  ' + FManager.Queue[ID].Error)
  else FQueue.Hint := '';
  FAction.Enabled := (ID >= 0) and (ID < FManager.Queue.Count);
  if FPage = 2 then
  begin
    if FAction.Enabled then
    begin
      FAction.Text := 'Повторить';
      FAction.Enabled := FManager.Queue[ID].CanRetry;
    end
    else
    begin
      FAction.Text := 'Повторить все';
      FAction.Enabled := False;
      for var I := 0 to FManager.Queue.Count-1 do
        if (FManager.Queue[I].State = jsFailed) and FManager.Queue[I].CanRetry then
        begin
          FAction.Enabled := True;
          Break;
        end;
    end;
  end;
end;

procedure TNTizginSFTPFrame.RenderQueue;
const
  Titles: array[0..2] of string = ('Очередь','Успешные','Ошибки');
var
  Counts: array[0..2] of Integer;
  State, Path, ParentKey: string;
  N: Integer;
  function NextRow(const Key, Parent, Caption: string): TUniListItem;
  begin
    if N = FQueue.Items.Count then FQueue.Items.Add;
    Result := FQueue.Items[N];
    Inc(N);
    if Result.ID = Key then Exit;
    Result.ID := Key;
    Result.SetField('node',Key);
    Result.SetField('parent',Parent);
    Result.SetField('path',Caption);
  end;
begin
  if FManager = nil then Exit;
  var Jobs := FManager.Queue;
  var Selected := SelectedJob;
  var NewSelection := -1;
  FillChar(Counts,SizeOf(Counts),0);
  N := 0;
  var Roots := TDictionary<TnbQueueItem,Integer>.Create;
  var Dirs := TDictionary<string,Boolean>.Create;
  var HasTree := False;
  FQueue.BeginUpdate;
  try
    for var I := 0 to Jobs.Count-1 do
    begin
      var Job := Jobs[I];
      var Page := 0;
      case Job.State of
        jsDone: Page := 1;
        jsFailed, jsCancelled: Page := 2;
      end;
      if (Page <> 0) and Job.HasChildren then Continue;
      if not Job.HasChildren then Inc(Counts[Page]);
      if Page <> FPage then Continue;
      ParentKey := '';
      Path := Job.Name;
      if Job.IsFolder then
      begin
        Path := Path + '/';
        Roots.Add(Job,I);
      end;
      if (Page = 0) and (Job.Parent <> nil) then
      begin
        HasTree := True;
        var Root := Roots[Job.Parent];
        ParentKey := Root.ToString;
        var Prefix := Job.Parent.Name + '/';
        Path := Path.Substring(Prefix.Length);
        var Slash := Path.IndexOf('/');
        while Slash >= 0 do
        begin
          var Part := Path.Substring(0,Slash+1);
          Prefix := Prefix + Part;
          // UniListView compares keys case-insensitively. Preserve POSIX case.
          var Key := 'dir:' + ParentKey + ':';
          for var Ch in Part do Key := Key + IntToHex(Ord(Ch),4);
          if not Dirs.ContainsKey(Key) then
          begin
            Dirs.Add(Key,True);
            var Dir := NextRow(Key,ParentKey,Part);
            Dir.SetField('root',Root);
            Dir.SetField('prefix',Prefix);
            Dir.SetField('state','');
            Dir.SetField('canCancel',True);
          end;
          ParentKey := Key;
          Path := Path.Substring(Slash+1);
          Slash := Path.IndexOf('/');
        end;
      end;
      if Job.Error <> '' then Path := Path + '  ·  ' + Job.Error;
      if I = Selected then NewSelection := N;
      var Row := NextRow(I.ToString,ParentKey,Path);
      case Job.State of
        jsWaiting: State := 'В очереди';
        jsRunning: if Job.IsFolder then State := 'Обход папки'
                   else State := Job.Percent.ToString + '%';
        jsFolder: State := Job.Percent.ToString + '%';
        jsStopping: State := 'Остановка';
        jsDone: State := 'Готово';
        jsFailed: State := 'Ошибка';
        jsCancelled: State := 'Отменено';
      end;
      if Row.FieldAsString('state','') <> State then
      begin
        Row.SetField('state',State);
        Row.SetField('canCancel',Job.State in [jsWaiting, jsRunning, jsFolder]);
      end;
    end;
    while FQueue.Items.Count > N do
      FQueue.Items.Delete(FQueue.Items.Count-1);
    FQueue.TreeMode := HasTree;
    FQueue.SelectedIndex := NewSelection;
  finally
    Dirs.Free;
    Roots.Free;
    FQueue.EndUpdate;
  end;
  if HasTree and not FExpanded then
  begin
    FQueue.ExpandAll;
    FExpanded := True;
  end;
  for var I := 0 to High(FTabs) do
  begin
    if I = FPage then FTabs[I].Opacity := 1 else FTabs[I].Opacity := 0.76;
    FTabs[I].Text := Titles[I] + ' ' + Counts[I].ToString;
  end;
  ItemClicked(Self,NewSelection);
end;

procedure TNTizginSFTPFrame.UpdateQueue(Manager: TNTizginSFTPTransferManager; Busy: Boolean);
begin
  FManager := Manager;
  if Manager = nil then Exit;
  FLimit.Text := '×' + Manager.Queue.Limit.ToString;
  FLess.Enabled := Manager.Queue.Limit > 1;
  FMore.Enabled := Manager.Queue.Limit < 8;
  if (Busy <> FWasBusy) or (Manager.Queue.Count = 0) then
  begin
    FExpanded := False;
    FQueue.Clear;
    FQueue.ScrollY := 0;
    FPage := 0;
    if not Busy and (Manager.Queue.Count > 0) then
    begin
      FPage := 1;
      for var I := 0 to Manager.Queue.Count-1 do
        if Manager.Queue[I].CanRetry then
        begin
          FPage := 2;
          Break;
        end;
    end;
  end;
  LayoutBar;
  FWasBusy := Busy;
  RenderQueue;
end;

procedure TNTizginSFTPFrame.FitTransfer;
const
  MinFileHeight = 100;
begin
  if (TransferPanel = nil) or (TransferSplitter = nil) or
    (csDestroying in ComponentState) or not TransferPanel.Visible then Exit;
  if FTransferHeight = 0 then FTransferHeight := TransferPanel.Height;
  TransferPanel.Height := EnsureRange(FTransferHeight, TransferSplitter.MinSize,
    Max(TransferSplitter.MinSize, Height - MinFileHeight - TransferSplitter.Height));
end;

procedure TNTizginSFTPFrame.Resize;
begin
  inherited;
  LayoutBar;
  FitTransfer;
end;

procedure TNTizginSFTPFrame.TransferSplitterMoved(Sender: TObject);
begin
  FTransferHeight := TransferPanel.Height;
  FitTransfer;
  FTransferHeight := TransferPanel.Height;
end;

procedure TNTizginSFTPFrame.SetTransferVisible(Busy, ShowStatus: Boolean);
begin
  var History := (FManager <> nil) and (FManager.Queue.Count > 0);
  StatusLabel.Visible := ShowStatus and not (Busy or History);
  if Busy then CancelButton.Text := 'Отмена всех'
  else CancelButton.Text := 'Закрыть';
  CancelButton.Hint := CancelButton.Text;
  Busy := Busy or History;
  CancelButton.Enabled := Busy;
  if TransferPanel.Visible = Busy then Exit;
  TransferPanel.Visible := Busy;
  TransferSplitter.Visible := Busy;
  FitTransfer;
end;

end.
