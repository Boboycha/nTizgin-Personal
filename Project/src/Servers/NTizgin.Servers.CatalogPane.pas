unit NTizgin.Servers.CatalogPane;

interface

uses
  System.Classes, System.SysUtils, System.Types, System.UITypes,
  FMX.Forms, FMX.Types, FMX.Controls, FMX.Layouts, FMX.StdCtrls,
  FMX.ActnList, NTizgin.App.Language,
  System.Generics.Collections, FMX.Edit, FMX.Memo, FMX.ListBox,
  nbDocking.PaneHost, nbDocking.Types, UniList.Control, UniList.Items,
  UniList.Types, UniList.Columns, NTizgin.Database.Local, NTizgin.SSHKeys.Repository,
  FMX.Objects, FMX.ComboEdit, nbVectorButton, UniList.Search,
  NTizgin.UserNavigation.Repository, NTizgin.Servers.Model, FMX.Menus,
  NTizgin.Servers.Repository, NTizgin.Servers.Search;

type
  TServerEditorMode = (semNone, semCreate, semEdit);
  TNTizginServerCatalogPane = class(TFrame)
    ServersDockPane: TnbDockingPaneHost;
    ServerGroupsDockPanel: TnbDockingPaneContent;
    GroupsPanel: TLayout;
    GroupsList: TUniListView;
    ServerBodyDockPanel: TnbDockingPaneContent;
    ServerList: TUniListView;
    ServerHeaderContent: TLayout;
    Rectangle1: TRectangle;
    SearchEdit: TComboEdit;
    ServerHistoryButton: TnbVectorButton;
    ServerEditDockPanel: TnbDockingPaneContent;
    EditorPanel: TLayout;
    EditorTitleLabel: TLabel;
    NameEdit: TEdit;
    HostEdit: TEdit;
    PortEdit: TEdit;
    UsernameEdit: TEdit;
    GroupCombo: TComboBox;
    AuthTypeCombo: TComboBox;
    PasswordEdit: TEdit;
    PublicKeyHintLabel: TLabel;
    ServerKeyCombo: TComboBox;
    NotesMemo: TMemo;
    SaveButton: TnbVectorButton;
    CancelButton: TnbVectorButton;
    ActServerAdd: TAction;
    ActServerOpen: TAction;
    ActServerEdit: TAction;
    ActServerSearchHistory: TAction;
    ActServerFavorite: TAction;
    ActServerDuplicate: TAction;
    ActServerDelete: TAction;
    ActSortAscending: TAction;
    ActSortDescending: TAction;
    ActToggleGroups: TAction;
    ActGroupAdd: TAction;
    ActGroupAddChild: TAction;
    ActGroupRename: TAction;
    ActGroupDelete: TAction;
    ActSave: TAction;
    ActCancel: TAction;
    ServerContextMenu: TPopupMenu;
    ServerMenuOpen: TMenuItem;
    ServerMenuEdit: TMenuItem;
    ServerMenuDuplicate: TMenuItem;
    ServerMenuDelete: TMenuItem;
    PaneActions: TActionList;
    procedure AddChildGroupButtonClick(Sender: TObject);
    procedure ToggleGroupsActionExecute(Sender: TObject);
    procedure AddGroupButtonClick(Sender: TObject);
    procedure AddServerButtonClick(Sender: TObject);
    procedure AuthTypeComboChange(Sender: TObject);
    procedure CancelButtonClick(Sender: TObject);
    procedure DeleteGroupButtonClick(Sender: TObject);
    procedure DeleteServerButtonClick(Sender: TObject);
    procedure DuplicateServerExecute(Sender: TObject);
    procedure EditServerButtonClick(Sender: TObject);
    procedure GroupsListItemClick(Sender: TObject; const AItemIndex: Integer);
    procedure RenameGroupButtonClick(Sender: TObject);
    procedure SaveButtonClick(Sender: TObject);
    procedure ServerFavoriteExecute(Sender: TObject);
    procedure ServerListItemClick(Sender: TObject; const AItemIndex: Integer);
    procedure SortAscendingExecute(Sender: TObject);
    procedure SortDescendingExecute(Sender: TObject);
    procedure ServerSelectionActionUpdate(Sender: TObject);
    procedure GroupSelectionActionUpdate(Sender: TObject);
    procedure EditorActionUpdate(Sender: TObject);
  private
    FGroupsWidth: Single;
    FRepository: TLocalServersRepository;
    FGroups: TLocalServerGroupArray;
    FServers: TLocalServerArray;
    FFilteredServers: TLocalServerArray;
    FSelectedGroupId: Integer;
    FSelectedServerId: Integer;
    FEditorMode: TServerEditorMode;
    FPendingCreateServer: TLocalServer;
    FServerSortDescending: Boolean;
    FUserNavigation: TNTizginUserNavigationRepository;
    FKeyInfos: TLocalSSHKeyInfoArray;
    procedure ClearEditor;
    function DuplicateServerName(const ASourceName: string): string;
    procedure EnsureRepository;
    function CurrentGroupId: Integer;
    procedure LoadServerToEditor(const AServer: TLocalServer);
    function PromptGroupName(const ACaption: string; var AName: string): Boolean;
    function ReadEditorServer: TLocalServer;
    procedure RefreshGroupCombo;
    procedure RefreshGroupsList;
    procedure SelectServerById(AServerId: Integer);
    procedure SetEditorMode(AMode: TServerEditorMode);
    procedure RefreshServerSort;
    procedure UpdateAuthControls;
    procedure UpdateCommandState;
  public
    OnCatalogChanged: procedure of object;
    SearchExactIP: string;
    procedure InitializeServersPane(ADatabase: TNTizginLocalDatabase;
      ANavigation: TNTizginUserNavigationRepository);
    procedure SetKeys(const AKeys: TLocalSSHKeyInfoArray);
    destructor Destroy; override;
    property Repository: TLocalServersRepository read FRepository;
    property Servers: TLocalServerArray read FServers;
    property FilteredServers: TLocalServerArray read FFilteredServers;
    property SelectedServerId: Integer read FSelectedServerId;
    procedure ApplyServerFilterAndSort;
    procedure LoadGroups;
    procedure LoadServers;
    procedure RefreshServerList;
    procedure RefreshServerKeyCombo(ASelectedKeyId: Integer);
    procedure ApplyLanguage;
  end;

implementation

{$R *.fmx}

uses
  FMX.Dialogs, FMX.DialogService.Sync, NTizgin.UI.DockingChrome;

const
  NAV_GROUP_FAVORITES = -1;
  NAV_GROUP_RECENT = -2;

procedure TNTizginServerCatalogPane.ApplyLanguage;
begin
  if Assigned(ServerGroupsDockPanel) and IsUiText(ServerGroupsDockPanel.Caption, 'Группы') then
    ServerGroupsDockPanel.Caption := UiText('Группы');
  if Assigned(ServerBodyDockPanel) and IsUiText(ServerBodyDockPanel.Caption, 'Серверы') then
    ServerBodyDockPanel.Caption := UiText('Серверы');
  if Assigned(ServerEditDockPanel) and IsUiText(ServerEditDockPanel.Caption, 'Редактор') then
    ServerEditDockPanel.Caption := UiText('Редактор');
  if Assigned(EditorTitleLabel) and IsUiText(EditorTitleLabel.Text, 'Редактор сервера') then
    EditorTitleLabel.Text := UiText('Редактор сервера');
  if Assigned(NameEdit) then NameEdit.TextPrompt := UiText('Название');
  if Assigned(PublicKeyHintLabel) and IsUiText(PublicKeyHintLabel.Text, 'SSH-ключ') then
    PublicKeyHintLabel.Text := UiText('SSH-ключ');
  if Assigned(ActServerAdd) then ActServerAdd.Hint := UiText('Добавить локальный сервер');
  if Assigned(ActServerOpen) and IsUiText(ActServerOpen.Text, 'Открыть терминал') then
    ActServerOpen.Text := UiText('Открыть терминал');
  if Assigned(ActServerEdit) and IsUiText(ActServerEdit.Text, 'Изменить') then
    ActServerEdit.Text := UiText('Изменить');
  if Assigned(ActServerEdit) then ActServerEdit.Hint := UiText('Изменить выбранный сервер');
  if Assigned(ActServerSearchHistory) then ActServerSearchHistory.Hint := UiText('Показать историю поиска');
  if Assigned(ActServerFavorite) and IsUiText(ActServerFavorite.Text, 'Избранное') then
    ActServerFavorite.Text := UiText('Избранное');
  if Assigned(ActServerFavorite) then ActServerFavorite.Hint := UiText('Добавить или убрать из избранного');
  if Assigned(ActServerDuplicate) and IsUiText(ActServerDuplicate.Text, 'Дублировать') then
    ActServerDuplicate.Text := UiText('Дублировать');
  if Assigned(ActServerDelete) and IsUiText(ActServerDelete.Text, 'Удалить') then
    ActServerDelete.Text := UiText('Удалить');
  if Assigned(ActServerDelete) then ActServerDelete.Hint := UiText('Удалить выбранный сервер');
  if Assigned(ActSortAscending) then ActSortAscending.Hint := UiText('Сортировать по возрастанию');
  if Assigned(ActSortDescending) then ActSortDescending.Hint := UiText('Сортировать по убыванию');
  if Assigned(ActToggleGroups) then ActToggleGroups.Hint := UiText('Показать или скрыть группы серверов');
  if Assigned(ActGroupAdd) then ActGroupAdd.Hint := UiText('Добавить группу серверов');
  if Assigned(ActGroupAddChild) then ActGroupAddChild.Hint := UiText('Добавить дочернюю группу');
  if Assigned(ActGroupRename) then ActGroupRename.Hint := UiText('Переименовать выбранную группу');
  if Assigned(ActGroupDelete) then ActGroupDelete.Hint := UiText('Удалить выбранную группу');
  if Assigned(ActSave) and IsUiText(ActSave.Text, 'Сохранить') then
    ActSave.Text := UiText('Сохранить');
  if Assigned(ActSave) then ActSave.Hint := UiText('Сохранить сервер');
  if Assigned(ActCancel) and IsUiText(ActCancel.Text, 'Отмена') then
    ActCancel.Text := UiText('Отмена');
  if Assigned(ActCancel) then ActCancel.Hint := UiText('Отменить редактирование');
end;

procedure TNTizginServerCatalogPane.AddChildGroupButtonClick(Sender: TObject);
var
  Group: TLocalServerGroup;
  Name: string;
begin
  EnsureRepository;
  if FSelectedGroupId <= 0 then
  begin
    ShowMessage('Сначала выберите родительскую группу.');
    Exit;
  end;
  Name := '';
  if not PromptGroupName('Новая дочерняя группа', Name) then
    Exit;
  Group := Default(TLocalServerGroup);
  Group.ParentId := FSelectedGroupId;
  Group.Name := Name;
  FRepository.SaveGroup(Group);
  LoadGroups;
end;

procedure TNTizginServerCatalogPane.ToggleGroupsActionExecute(Sender: TObject);
begin
  ToggleServerGroups(ServersDockPane, ServerBodyDockPanel, ServerGroupsDockPanel,
    FGroupsWidth, TAction(Sender).Hint);
end;

procedure TNTizginServerCatalogPane.AddGroupButtonClick(Sender: TObject);
var
  Group: TLocalServerGroup;
  Name: string;
begin
  EnsureRepository;
  Name := '';
  if not PromptGroupName('Новая группа', Name) then
    Exit;
  Group := Default(TLocalServerGroup);
  Group.Name := Name;
  FRepository.SaveGroup(Group);
  LoadGroups;
end;

procedure TNTizginServerCatalogPane.AddServerButtonClick(Sender: TObject);
begin
  FPendingCreateServer := Default(TLocalServer);
  FPendingCreateServer.GroupId := FSelectedGroupId;
  FPendingCreateServer.Port := 22;
  FPendingCreateServer.AuthType := satPassword;
  FPendingCreateServer.FontFamily := 'Source Code Pro';
  FPendingCreateServer.FontSize := 13;
  FPendingCreateServer.FontStyle := tfsRegular;
  LoadServerToEditor(FPendingCreateServer);
  SetEditorMode(semCreate);
end;

procedure TNTizginServerCatalogPane.ApplyServerFilterAndSort;
var
  Selection: TLocalSelection;
  Ids: TArray<Integer>;
begin
  case FSelectedGroupId of
  NAV_GROUP_FAVORITES:
      begin
        Selection := lsFavorites;
        Ids := FUserNavigation.LoadFavoriteIds('local');
      end;
  NAV_GROUP_RECENT:
      begin
        Selection := lsRecent;
        Ids := FUserNavigation.LoadRecentIds('local', 20);
      end;
  else
    Selection := lsAll;
  end;
  FFilteredServers := FilterLocalServers(FServers, SearchEdit.Text,
    SearchExactIP, Selection, Ids, FServerSortDescending);
end;

procedure TNTizginServerCatalogPane.AuthTypeComboChange(Sender: TObject);
begin
  UpdateAuthControls;
end;

procedure TNTizginServerCatalogPane.CancelButtonClick(Sender: TObject);
begin
  FPendingCreateServer := Default(TLocalServer);
  if FSelectedServerId <> 0 then
    LoadServerToEditor(FRepository.LoadServer(FSelectedServerId))
  else
    ClearEditor;
  SetEditorMode(semNone);
end;

procedure TNTizginServerCatalogPane.ClearEditor;
begin
  NameEdit.Text := '';
  HostEdit.Text := '';
  PortEdit.Text := '22';
  UsernameEdit.Text := '';
  GroupCombo.ItemIndex := 0;
  AuthTypeCombo.ItemIndex := 0;
  PasswordEdit.Text := '';
  NotesMemo.Text := '';
  ServerKeyCombo.ItemIndex := -1;
  UpdateAuthControls;
  UpdateCommandState;
end;

procedure TNTizginServerCatalogPane.DeleteGroupButtonClick(Sender: TObject);
begin
  EnsureRepository;
  if FSelectedGroupId <= 0 then
  begin
    ShowMessage('Выберите группу для удаления.');
    Exit;
  end;
  if TDialogServiceSync.MessageDialog('Удалить группу? Серверы и дочерние группы будут перенесены к родителю.',
    TMsgDlgType.mtConfirmation, [TMsgDlgBtn.mbYes, TMsgDlgBtn.mbNo], TMsgDlgBtn.mbNo, 0) <> mrYes then
    Exit;
  FRepository.DeleteGroup(FSelectedGroupId);
  FSelectedGroupId := 0;
  LoadGroups;
  LoadServers;
end;

procedure TNTizginServerCatalogPane.DeleteServerButtonClick(Sender: TObject);
begin
  EnsureRepository;
  if FSelectedServerId = 0 then
  begin
    ShowMessage('Выберите сервер для удаления.');
    Exit;
  end;
  if TDialogServiceSync.MessageDialog('Удалить выбранный сервер?', TMsgDlgType.mtConfirmation,
    [TMsgDlgBtn.mbYes, TMsgDlgBtn.mbNo], TMsgDlgBtn.mbNo, 0) <> mrYes then
    Exit;
  FRepository.DeleteServer(FSelectedServerId);
  FSelectedServerId := 0;
  ClearEditor;
  LoadServers;
end;

function TNTizginServerCatalogPane.DuplicateServerName(
  const ASourceName: string): string;
var
  Candidate: string;
  Existing: TLocalServer;
  Number: Integer;
  Used: Boolean;
begin
  Number := 1;
  repeat
    if Number = 1 then
      Candidate := ASourceName + ' (копия)'
    else
      Candidate := Format('%s (копия %d)', [ASourceName, Number]);
    Used := False;
    for Existing in FRepository.LoadServers(-1) do
      if SameText(Trim(Existing.Name), Trim(Candidate)) then
      begin
        Used := True;
        Break;
      end;
    Inc(Number);
  until not Used;
  Result := Candidate;
end;

procedure TNTizginServerCatalogPane.DuplicateServerExecute(Sender: TObject);
begin
  EnsureRepository;
  if FSelectedServerId = 0 then
    Exit;
  FPendingCreateServer := FRepository.LoadServer(FSelectedServerId);
  FPendingCreateServer.Id := 0;
  FPendingCreateServer.LastConnected := 0;
  FPendingCreateServer.Name := DuplicateServerName(
    FPendingCreateServer.DisplayName);
  LoadServerToEditor(FPendingCreateServer);
  SetEditorMode(semCreate);
end;

procedure TNTizginServerCatalogPane.EditServerButtonClick(Sender: TObject);
begin
  EnsureRepository;
  if FSelectedServerId = 0 then
  begin
    ShowMessage('Выберите сервер для редактирования.');
    Exit;
  end;
  LoadServerToEditor(FRepository.LoadServer(FSelectedServerId));
  SetEditorMode(semEdit);
end;

procedure TNTizginServerCatalogPane.EnsureRepository;
begin
  if FRepository = nil then
    raise ENTizginServersError.Create('Раздел серверов не инициализирован.');
end;

function TNTizginServerCatalogPane.CurrentGroupId: Integer;
begin
  Result := 0;
  if (GroupCombo.ItemIndex > 0) and (GroupCombo.ItemIndex - 1 <= High(FGroups)) then
    Result := FGroups[GroupCombo.ItemIndex - 1].Id;
end;

procedure TNTizginServerCatalogPane.GroupsListItemClick(Sender: TObject; const AItemIndex: Integer);
var
  GroupId: Integer;
begin
  if (AItemIndex < 0) or (AItemIndex >= GroupsList.Items.Count) then
    Exit;
  if SameText(GroupsList.Items[AItemIndex].ID, 'favorites') then
    FSelectedGroupId := NAV_GROUP_FAVORITES
  else if SameText(GroupsList.Items[AItemIndex].ID, 'recent') then
    FSelectedGroupId := NAV_GROUP_RECENT
  else if SameText(GroupsList.Items[AItemIndex].ID, 'all') then
    FSelectedGroupId := 0
  else if TryStrToInt(GroupsList.Items[AItemIndex].ID, GroupId) then
    FSelectedGroupId := GroupId
  else
    Exit;
  FSelectedServerId := 0;
  ClearEditor;
  LoadServers;
  UpdateCommandState;
end;

procedure TNTizginServerCatalogPane.InitializeServersPane(ADatabase: TNTizginLocalDatabase;
      ANavigation: TNTizginUserNavigationRepository);
begin
  FUserNavigation := ANavigation;
  GroupsList.Actions.Clear;
  GroupsList.Columns.Clear;
  with GroupsList.Columns.Add do
  begin
    FieldName := 'title';
    Caption := UiText('Название');
    WidthMode := ucwmFill;
    MinWidth := 100;
  end;

  ServerList.Actions.Clear;
  with ServerList.Actions.Add do
  begin
    Name := 'favorite-add';
    Caption := UiText('Добавить в избранное');
    Icon := uviStar;
    Width := 30;
    VisibleField := 'not_favorite';
    Action := ActServerFavorite;
  end;
  with ServerList.Actions.Add do
  begin
    Name := 'favorite-remove';
    Caption := UiText('Убрать из избранного');
    Icon := uviStarFilled;
    Width := 30;
    VisibleField := 'is_favorite';
    Visibility := ucavAlways;
    Action := ActServerFavorite;
  end;
  with ServerList.Actions.Add do
  begin
    Name := 'edit';
    Caption := UiText('Изменить');
    Icon := uviEdit;
    Width := 30;
    Action := ActServerEdit;
  end;
  with ServerList.Actions.Add do
  begin
    Name := 'delete';
    Caption := UiText('Удалить');
    Icon := uviDelete;
    Width := 30;
    Action := ActServerDelete;
  end;

  FRepository.Free;
  FRepository := TLocalServersRepository.Create(ADatabase);
  FSelectedGroupId := 0;
  FSelectedServerId := 0;
  SetEditorMode(semNone);
  LoadGroups;
  LoadServers;
end;

procedure TNTizginServerCatalogPane.LoadGroups;
var
  Group: TLocalServerGroup;
  SelectionExists: Boolean;
begin
  EnsureRepository;
  FGroups := FRepository.LoadGroups;
  SelectionExists := FSelectedGroupId <= 0;
  for Group in FGroups do
    if Group.Id = FSelectedGroupId then
    begin
      SelectionExists := True;
      Break;
    end;
  if not SelectionExists then
    FSelectedGroupId := 0;
  RefreshGroupsList;
  RefreshGroupCombo;
  UpdateCommandState;
end;

procedure TNTizginServerCatalogPane.LoadServers;
var
  OldSelected: Integer;
begin
  EnsureRepository;
  OldSelected := FSelectedServerId;
  if FSelectedGroupId <= 0 then
    FServers := FRepository.LoadServers(-1)
  else
    FServers := FRepository.LoadServers(FSelectedGroupId);
  ApplyServerFilterAndSort;
  RefreshServerList;
  SelectServerById(OldSelected);
  if Assigned(OnCatalogChanged) then OnCatalogChanged;
end;

procedure TNTizginServerCatalogPane.LoadServerToEditor(const AServer: TLocalServer);
var
  I: Integer;
begin
  NameEdit.Text := AServer.Name;
  HostEdit.Text := AServer.Host;
  PortEdit.Text := AServer.Port.ToString;
  UsernameEdit.Text := AServer.Username;
  GroupCombo.ItemIndex := 0;
  for I := 0 to High(FGroups) do
    if FGroups[I].Id = AServer.GroupId then
    begin
      GroupCombo.ItemIndex := I + 1;
      Break;
    end;
  AuthTypeCombo.ItemIndex := Ord(AServer.AuthType);
  PasswordEdit.Text := AServer.Password;
  NotesMemo.Text := AServer.Notes;
  RefreshServerKeyCombo(AServer.KeyId);
  UpdateAuthControls;
end;

function TNTizginServerCatalogPane.PromptGroupName(const ACaption: string;
  var AName: string): Boolean;
var
  Values: array[0..0] of string;
begin
  Values[0] := AName;
  Result := TDialogServiceSync.InputQuery(ACaption, ['Имя группы'], Values);
  if Result then
    AName := Trim(Values[0]);
  Result := Result and (AName <> '');
end;

function TNTizginServerCatalogPane.ReadEditorServer: TLocalServer;
begin
  if FEditorMode = semEdit then
    Result := FRepository.LoadServer(FSelectedServerId)
  else
    Result := FPendingCreateServer;
  Result.GroupId := CurrentGroupId;
  Result.Name := Trim(NameEdit.Text);
  Result.Host := Trim(HostEdit.Text);
  Result.Port := StrToIntDef(Trim(PortEdit.Text), 0);
  Result.Username := Trim(UsernameEdit.Text);
  if AuthTypeCombo.ItemIndex = Ord(satPublicKey) then
    Result.AuthType := satPublicKey
  else
    Result.AuthType := satPassword;
  Result.Password := PasswordEdit.Text;
  Result.KeyId := 0;
  if (Result.AuthType = satPublicKey) and (ServerKeyCombo.ItemIndex >= 0)
    and (ServerKeyCombo.ItemIndex <= High(FKeyInfos)) then
    Result.KeyId := FKeyInfos[ServerKeyCombo.ItemIndex].Id;
  Result.Notes := NotesMemo.Text;
end;

procedure TNTizginServerCatalogPane.RefreshGroupCombo;
var
  Group: TLocalServerGroup;
begin
  GroupCombo.Items.Clear;
  GroupCombo.Items.Add('(без группы)');
  for Group in FGroups do
    GroupCombo.Items.Add(Group.Name);
  GroupCombo.ItemIndex := 0;
end;

procedure TNTizginServerCatalogPane.RefreshGroupsList;
var
  Item: TUniListItem;
  Group: TLocalServerGroup;
  SelectedIndex: Integer;
begin
  GroupsList.Items.BeginUpdate;
  try
    GroupsList.Items.Clear;
    SelectedIndex := 0;
    Item := GroupsList.Items.Add;
    Item.ID := 'favorites';
    Item.Title := '★ Избранные';
    Item.IconText := 'Fav';
    if FSelectedGroupId = NAV_GROUP_FAVORITES then
      SelectedIndex := GroupsList.Items.Count - 1;
    Item := GroupsList.Items.Add;
    Item.ID := 'recent';
    Item.Title := 'Недавние';
    Item.IconText := 'Recent';
    if FSelectedGroupId = NAV_GROUP_RECENT then
      SelectedIndex := GroupsList.Items.Count - 1;
    Item := GroupsList.Items.Add;
    Item.ID := 'all';
    Item.Title := 'Все серверы';
    Item.IconText := 'All';
    if FSelectedGroupId = 0 then
      SelectedIndex := GroupsList.Items.Count - 1;
    for Group in FGroups do
    begin
      Item := GroupsList.Items.Add;
      Item.ID := Group.Id.ToString;
      if Group.ParentId <> 0 then
        Item.ParentID := Group.ParentId.ToString;
      Item.Title := Group.Name;
      Item.IconText := 'Grp';
      if Group.Id = FSelectedGroupId then
        SelectedIndex := GroupsList.Items.Count - 1;
    end;
  finally
    GroupsList.Items.EndUpdate;
  end;
  GroupsList.SelectedIndex := SelectedIndex;
end;

procedure TNTizginServerCatalogPane.RefreshServerList;
var
  Item: TUniListItem;
  Server: TLocalServer;
  Detail: string;
  FavoriteIds: TArray<Integer>;
  I: Integer;
  IsFavorite: Boolean;
begin
  FavoriteIds := FUserNavigation.LoadFavoriteIds('local');
  TArray.Sort<Integer>(FavoriteIds);
  ServerList.Items.BeginUpdate;
  try
    ServerList.Items.Clear;
    for Server in FFilteredServers do
    begin
      Item := ServerList.Items.Add;
      Item.ID := Server.Id.ToString;
      Item.Title := Server.DisplayName;
      IsFavorite := TArray.BinarySearch<Integer>(FavoriteIds, Server.Id, I);
      Item.SetField('is_favorite', IsFavorite);
      Item.SetField('not_favorite', not IsFavorite);
      Item.Text := Server.Host;
      Detail := Server.Username + '@' + Server.Host;
      if Server.Port <> 22 then
        Detail := Detail + ':' + Server.Port.ToString;
      Item.Detail := Detail;
      Item.IconText := 'Srv';
      Item.SetField('server_id', Server.Id);
      Item.SetField('host', Server.Host);
      Item.SetField('username', Server.Username);

    end;
  finally
    ServerList.Items.EndUpdate;
  end;
end;

procedure TNTizginServerCatalogPane.RenameGroupButtonClick(Sender: TObject);
var
  Group: TLocalServerGroup;
  Name: string;
begin
  EnsureRepository;
  if FSelectedGroupId <= 0 then
  begin
    ShowMessage('Выберите группу для переименования.');
    Exit;
  end;
  Group := FRepository.LoadGroup(FSelectedGroupId);
  Name := Group.Name;
  if not PromptGroupName('Переименовать группу', Name) then
    Exit;
  Group.Name := Name;
  FRepository.SaveGroup(Group);
  LoadGroups;
end;

procedure TNTizginServerCatalogPane.SaveButtonClick(Sender: TObject);
var
  Server: TLocalServer;
begin
  EnsureRepository;
  try
    Server := ReadEditorServer;
    FRepository.SaveServer(Server);
    FPendingCreateServer := Default(TLocalServer);
    FSelectedServerId := Server.Id;
    SetEditorMode(semNone);
    LoadServers;
  except
    on E: Exception do
      ShowMessage(E.Message);
  end;
end;

procedure TNTizginServerCatalogPane.SelectServerById(AServerId: Integer);
var
  I: Integer;
begin
  ServerList.SelectedIndex := -1;
  if AServerId = 0 then
    Exit;
  for I := 0 to High(FFilteredServers) do
    if FFilteredServers[I].Id = AServerId then
    begin
      ServerList.SelectedIndex := I;
      UpdateCommandState;
      Exit;
    end;
  FSelectedServerId := 0;
  ClearEditor;
  UpdateCommandState;
end;

procedure TNTizginServerCatalogPane.ServerFavoriteExecute(Sender: TObject);
var
  Index, ServerId: Integer;
begin
  Index := ServerList.ActionItemIndex;
  if (Index < 0) or (Index >= ServerList.Items.Count) then Exit;
  if not TryStrToInt(ServerList.Items[Index].ID, ServerId) then Exit;
  FUserNavigation.ToggleFavorite('local', ServerId);
  RefreshGroupsList;
  ApplyServerFilterAndSort;
  RefreshServerList;
  SelectServerById(FSelectedServerId);
end;

procedure TNTizginServerCatalogPane.ServerListItemClick(Sender: TObject; const AItemIndex: Integer);
begin
  if (AItemIndex < 0) or (AItemIndex > High(FFilteredServers)) then
    Exit;
  FSelectedServerId := FFilteredServers[AItemIndex].Id;
  LoadServerToEditor(FFilteredServers[AItemIndex]);
  SetEditorMode(semNone);
  UpdateCommandState;
end;

procedure TNTizginServerCatalogPane.SetEditorMode(AMode: TServerEditorMode);
begin
  FEditorMode := AMode;
  SetDockEditorVisible(ServersDockPane, ServerBodyDockPanel,
    ServerEditDockPanel, AMode in [semCreate, semEdit]);
  NameEdit.Enabled := AMode in [semCreate, semEdit];
  HostEdit.Enabled := AMode in [semCreate, semEdit];
  PortEdit.Enabled := AMode in [semCreate, semEdit];
  UsernameEdit.Enabled := AMode in [semCreate, semEdit];
  GroupCombo.Enabled := AMode in [semCreate, semEdit];
  AuthTypeCombo.Enabled := AMode in [semCreate, semEdit];
  ServerKeyCombo.Enabled := AMode in [semCreate, semEdit];
  NotesMemo.Enabled := AMode in [semCreate, semEdit];
  EditorTitleLabel.Text := UiText('Редактор сервера');
  if AMode = semCreate then
    EditorTitleLabel.Text := 'Новый сервер'
  else if AMode = semEdit then
    EditorTitleLabel.Text := 'Редактирование сервера';
  UpdateAuthControls;
  UpdateCommandState;
end;

procedure TNTizginServerCatalogPane.RefreshServerSort;
begin
  ApplyServerFilterAndSort;
  RefreshServerList;
  SelectServerById(FSelectedServerId);
end;

procedure TNTizginServerCatalogPane.SortAscendingExecute(Sender: TObject);
begin
  if not FServerSortDescending then Exit;
  FServerSortDescending := False;
  RefreshServerSort;
end;

procedure TNTizginServerCatalogPane.SortDescendingExecute(Sender: TObject);
begin
  if FServerSortDescending then Exit;
  FServerSortDescending := True;
  RefreshServerSort;
end;

procedure TNTizginServerCatalogPane.UpdateAuthControls;
begin
  PasswordEdit.Enabled := (FEditorMode in [semCreate, semEdit]) and
    (AuthTypeCombo.ItemIndex <> Ord(satPublicKey));
  PublicKeyHintLabel.Visible := AuthTypeCombo.ItemIndex = Ord(satPublicKey);
  ServerKeyCombo.Visible := PublicKeyHintLabel.Visible;
  ServerKeyCombo.Enabled := PublicKeyHintLabel.Visible and
    (FEditorMode in [semCreate, semEdit]);
  if AuthTypeCombo.ItemIndex = Ord(satPublicKey) then
    PasswordEdit.Text := ''
  else
    ServerKeyCombo.ItemIndex := -1;
end;

procedure TNTizginServerCatalogPane.UpdateCommandState;
begin
  ActServerOpen.Update;
  ActServerEdit.Update;
  ActServerDuplicate.Update;
  ActServerDelete.Update;
  ActGroupAddChild.Update;
  ActGroupRename.Update;
  ActGroupDelete.Update;
  ActSave.Update;
  ActCancel.Update;
end;

procedure TNTizginServerCatalogPane.ServerSelectionActionUpdate(Sender: TObject);
begin
  TAction(Sender).Enabled := FSelectedServerId <> 0;
end;

procedure TNTizginServerCatalogPane.GroupSelectionActionUpdate(Sender: TObject);
begin
  TAction(Sender).Enabled := FSelectedGroupId > 0;
end;

procedure TNTizginServerCatalogPane.EditorActionUpdate(Sender: TObject);
begin
  TAction(Sender).Enabled := FEditorMode in [semCreate, semEdit];
end;

procedure TNTizginServerCatalogPane.RefreshServerKeyCombo(ASelectedKeyId: Integer);
var
  Info: TLocalSSHKeyInfo;
  I: Integer;
begin
  ServerKeyCombo.Items.BeginUpdate;
  try
    ServerKeyCombo.Items.Clear;
    ServerKeyCombo.ItemIndex := -1;
    I := 0;
    for Info in FKeyInfos do
    begin
      ServerKeyCombo.Items.Add(Info.Name);
      if Info.Id = ASelectedKeyId then
        ServerKeyCombo.ItemIndex := I;
      Inc(I);
    end;
  finally
    ServerKeyCombo.Items.EndUpdate;
  end;
end;

procedure TNTizginServerCatalogPane.SetKeys(const AKeys: TLocalSSHKeyInfoArray);
var
  Selected: Integer;
begin
  Selected := 0;
  if (ServerKeyCombo.ItemIndex >= 0) and (ServerKeyCombo.ItemIndex <= High(FKeyInfos)) then
    Selected := FKeyInfos[ServerKeyCombo.ItemIndex].Id;
  FKeyInfos := AKeys;
  RefreshServerKeyCombo(Selected);
end;

destructor TNTizginServerCatalogPane.Destroy;
begin
  FRepository.Free;
  inherited;
end;

end.
