unit NTizgin.Servers.Pane;

interface

uses
  System.SysUtils, System.Classes, System.UITypes, System.Actions,
  FMX.Types, FMX.Controls, FMX.Forms, FMX.Layouts, FMX.StdCtrls, FMX.Edit, FMX.Memo,
  FMX.ListBox, FMX.Controls.Presentation, FMX.ActnList, FMX.ImgList,
  UniList.Control, UniList.Items, UniList.Columns,
  NTizgin.Database.Local, NTizgin.Servers.Model, NTizgin.Servers.Repository;

type
  TServerEditorMode = (semNone, semCreate, semEdit);
  TServerSortField = (ssfName, ssfHost, ssfUsername);
  TLocalServerOpenEvent = procedure(Sender: TObject; AServerId: Integer) of object;

  TNTizginServersPane = class(TFrame)
    RootLayout: TLayout;
    ToolbarLayout: TLayout;
    SearchEdit: TEdit;
    SortCombo: TComboBox;
    SortDirectionCombo: TComboBox;
    AddServerButton: TButton;
    EditServerButton: TButton;
    DeleteServerButton: TButton;
    OpenTerminalButton: TButton;
    AddGroupButton: TButton;
    AddChildGroupButton: TButton;
    RenameGroupButton: TButton;
    DeleteGroupButton: TButton;
    BodyLayout: TLayout;
    GroupsPanel: TLayout;
    GroupsList: TUniListView;
    ServerList: TUniListView;
    EditorPanel: TLayout;
    EditorTitleLabel: TLabel;
    NameEdit: TEdit;
    HostEdit: TEdit;
    PortEdit: TEdit;
    UsernameEdit: TEdit;
    GroupCombo: TComboBox;
    AuthTypeCombo: TComboBox;
    PasswordEdit: TEdit;
    NotesMemo: TMemo;
    PublicKeyHintLabel: TLabel;
    SaveButton: TButton;
    CancelButton: TButton;
    Commands: TActionList;
    ActServerAdd: TAction;
    ActServerEdit: TAction;
    ActServerDelete: TAction;
    ActServerOpenTerminal: TAction;
    ActGroupAdd: TAction;
    ActGroupAddChild: TAction;
    ActGroupRename: TAction;
    ActGroupDelete: TAction;
    ActSave: TAction;
    ActCancel: TAction;
    procedure AddServerButtonClick(Sender: TObject);
    procedure EditServerButtonClick(Sender: TObject);
    procedure DeleteServerButtonClick(Sender: TObject);
    procedure AddGroupButtonClick(Sender: TObject);
    procedure AddChildGroupButtonClick(Sender: TObject);
    procedure RenameGroupButtonClick(Sender: TObject);
    procedure DeleteGroupButtonClick(Sender: TObject);
    procedure SaveButtonClick(Sender: TObject);
    procedure CancelButtonClick(Sender: TObject);
    procedure SearchEditChangeTracking(Sender: TObject);
    procedure SortComboChange(Sender: TObject);
    procedure AuthTypeComboChange(Sender: TObject);
    procedure GroupsListItemClick(Sender: TObject; const AItemIndex: Integer);
    procedure ServerListItemClick(Sender: TObject; const AItemIndex: Integer);
    procedure ServerListDblClick(Sender: TObject);
    procedure OpenTerminalButtonClick(Sender: TObject);
    procedure ServerSelectionActionUpdate(Sender: TObject);
    procedure GroupSelectionActionUpdate(Sender: TObject);
    procedure EditorActionUpdate(Sender: TObject);
  private
    FRepository: TLocalServersRepository;
    FGroups: TLocalServerGroupArray;
    FServers: TLocalServerArray;
    FFilteredServers: TLocalServerArray;
    FSelectedGroupId: Integer;
    FSelectedServerId: Integer;
    FEditorMode: TServerEditorMode;
    FOnOpenTerminal: TLocalServerOpenEvent;

    procedure EnsureRepository;
    procedure LoadGroups;
    procedure LoadServers;
    procedure ApplyServerFilterAndSort;
    procedure RefreshGroupsList;
    procedure RefreshServerList;
    procedure RefreshGroupCombo;
    procedure SelectServerById(AServerId: Integer);
    procedure LoadServerToEditor(const AServer: TLocalServer);
    procedure ClearEditor;
    procedure SetEditorMode(AMode: TServerEditorMode);
    procedure UpdateAuthControls;
    procedure UpdateCommandState;
    procedure RequestOpenSelectedServer;
    function CurrentGroupId: Integer;
    function PromptGroupName(const ACaption: string; var AName: string): Boolean;
    function ReadEditorServer: TLocalServer;
  public
    destructor Destroy; override;
    procedure Initialize(ADatabase: TNTizginLocalDatabase; AImages: TCustomImageList);
    procedure ApplyThemeFromFile(const AFileName: string);
    property OnOpenTerminal: TLocalServerOpenEvent read FOnOpenTerminal
      write FOnOpenTerminal;
  end;

implementation

{$R *.fmx}

uses
  NTizgin.UI.PasswordButton,
  NTizgin.UI.ListRules,
  System.StrUtils, System.Generics.Collections, System.Generics.Defaults, FMX.Dialogs, FMX.DialogService.Sync, NTizgin.UI.Icons;

procedure TNTizginServersPane.ApplyThemeFromFile(const AFileName: string);
begin
  if (AFileName = '') or not FileExists(AFileName) then
    Exit;
  GroupsList.LoadThemeFromFile(AFileName);
  ServerList.LoadThemeFromFile(AFileName);
  GroupsList.Repaint;
  ServerList.Repaint;
end;
procedure TNTizginServersPane.AddChildGroupButtonClick(Sender: TObject);
var
  Group: TLocalServerGroup;
  Name: string;
begin
  EnsureRepository;
  if FSelectedGroupId = 0 then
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

procedure TNTizginServersPane.AddGroupButtonClick(Sender: TObject);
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

procedure TNTizginServersPane.AddServerButtonClick(Sender: TObject);
var
  Server: TLocalServer;
begin
  Server := Default(TLocalServer);
  Server.GroupId := FSelectedGroupId;
  Server.Port := 22;
  Server.AuthType := satPassword;
  LoadServerToEditor(Server);
  SetEditorMode(semCreate);
end;

procedure TNTizginServersPane.ApplyServerFilterAndSort;
var
  Filter: string;
  Items: TList<TLocalServer>;
  Server: TLocalServer;

  function MatchServer(const AServer: TLocalServer): Boolean;
  begin
    Result := (Filter = '')
      or ContainsText(AServer.DisplayName, Filter)
      or ContainsText(AServer.Host, Filter)
      or ContainsText(AServer.Username, Filter)
      or ContainsText(AServer.Notes, Filter);
  end;

begin
  Filter := Trim(SearchEdit.Text);
  Items := TList<TLocalServer>.Create;
  try
    for Server in FServers do
      if MatchServer(Server) then
        Items.Add(Server);
    Items.Sort(TComparer<TLocalServer>.Construct(
      function(const Left, Right: TLocalServer): Integer
      var
        Asc: Boolean;
      begin
        case TServerSortField(SortCombo.ItemIndex) of
          ssfHost: Result := CompareText(Left.Host, Right.Host);
          ssfUsername: Result := CompareText(Left.Username, Right.Username);
        else
          Result := CompareText(Left.DisplayName, Right.DisplayName);
        end;
        Asc := SortDirectionCombo.ItemIndex <= 0;
        if not Asc then
          Result := -Result;
      end));
    FFilteredServers := Items.ToArray;
  finally
    Items.Free;
  end;
end;

procedure TNTizginServersPane.AuthTypeComboChange(Sender: TObject);
begin
  UpdateAuthControls;
end;

procedure TNTizginServersPane.CancelButtonClick(Sender: TObject);
begin
  if FSelectedServerId <> 0 then
    LoadServerToEditor(FRepository.LoadServer(FSelectedServerId))
  else
    ClearEditor;
  SetEditorMode(semNone);
end;

procedure TNTizginServersPane.ClearEditor;
begin
  NameEdit.Text := '';
  HostEdit.Text := '';
  PortEdit.Text := '22';
  UsernameEdit.Text := '';
  GroupCombo.ItemIndex := 0;
  AuthTypeCombo.ItemIndex := 0;
  PasswordEdit.Text := '';
  NotesMemo.Text := '';
  UpdateAuthControls;
  UpdateCommandState;
end;

procedure TNTizginServersPane.DeleteGroupButtonClick(Sender: TObject);
begin
  EnsureRepository;
  if FSelectedGroupId = 0 then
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

procedure TNTizginServersPane.DeleteServerButtonClick(Sender: TObject);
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

destructor TNTizginServersPane.Destroy;
begin
  FRepository.Free;
  inherited;
end;

procedure TNTizginServersPane.EditServerButtonClick(Sender: TObject);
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

procedure TNTizginServersPane.EnsureRepository;
begin
  if FRepository = nil then
    raise ENTizginServersError.Create('Раздел серверов не инициализирован.');
end;

function TNTizginServersPane.CurrentGroupId: Integer;
begin
  Result := 0;
  if (GroupCombo.ItemIndex > 0) and (GroupCombo.ItemIndex - 1 <= High(FGroups)) then
    Result := FGroups[GroupCombo.ItemIndex - 1].Id;
end;


procedure TNTizginServersPane.GroupsListItemClick(Sender: TObject; const AItemIndex: Integer);
var
  GroupId: Integer;
begin
  if (AItemIndex < 0) or (AItemIndex >= GroupsList.Items.Count) then
    Exit;
  if SameText(GroupsList.Items[AItemIndex].ID, 'all') then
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

procedure TNTizginServersPane.Initialize(ADatabase: TNTizginLocalDatabase; AImages: TCustomImageList);
begin
  AddPasswordButton(PasswordEdit);
  BindListRules(GroupsList, 'Servers.Pane.GroupsList');
  BindListRules(ServerList, 'Servers.Pane.ServerList');
  Commands.Images := AImages;
  AddServerButton.Images := AImages;
  EditServerButton.Images := AImages;
  DeleteServerButton.Images := AImages;
  OpenTerminalButton.Images := AImages;
  AddGroupButton.Images := AImages;
  AddChildGroupButton.Images := AImages;
  RenameGroupButton.Images := AImages;
  DeleteGroupButton.Images := AImages;
  SaveButton.Images := AImages;
  CancelButton.Images := AImages;
  ActServerAdd.ImageIndex := NTizginIconIndex(miAdd);
  ActServerEdit.ImageIndex := NTizginIconIndex(miEdit);
  ActServerDelete.ImageIndex := NTizginIconIndex(miDelete);
  ActServerOpenTerminal.ImageIndex := NTizginIconIndex(miTerminal);
  ActGroupAdd.ImageIndex := NTizginIconIndex(miAdd);
  ActGroupAddChild.ImageIndex := NTizginIconIndex(miAdd);
  ActGroupRename.ImageIndex := NTizginIconIndex(miEdit);
  ActGroupDelete.ImageIndex := NTizginIconIndex(miDelete);
  ActSave.ImageIndex := NTizginIconIndex(miSave);
  ActCancel.ImageIndex := NTizginIconIndex(miCancel);
  FRepository.Free;
  FRepository := TLocalServersRepository.Create(ADatabase);
  FSelectedGroupId := 0;
  FSelectedServerId := 0;
  SetEditorMode(semNone);
  LoadGroups;
  LoadServers;
end;

procedure TNTizginServersPane.LoadGroups;
var
  Group: TLocalServerGroup;
  SelectionExists: Boolean;
begin
  EnsureRepository;
  FGroups := FRepository.LoadGroups;
  SelectionExists := FSelectedGroupId = 0;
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

procedure TNTizginServersPane.LoadServers;
var
  OldSelected: Integer;
begin
  EnsureRepository;
  OldSelected := FSelectedServerId;
  if FSelectedGroupId = 0 then
    FServers := FRepository.LoadServers(-1)
  else
    FServers := FRepository.LoadServers(FSelectedGroupId);
  ApplyServerFilterAndSort;
  RefreshServerList;
  SelectServerById(OldSelected);
end;

procedure TNTizginServersPane.LoadServerToEditor(const AServer: TLocalServer);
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
  UpdateAuthControls;
end;

procedure TNTizginServersPane.OpenTerminalButtonClick(Sender: TObject);
begin
  RequestOpenSelectedServer;
end;

function TNTizginServersPane.PromptGroupName(const ACaption: string; var AName: string): Boolean;
var
  Values: array[0..0] of string;
begin
  Values[0] := AName;
  Result := TDialogServiceSync.InputQuery(ACaption, ['Имя группы'], Values);
  if Result then
    AName := Trim(Values[0]);
  Result := Result and (AName <> '');
end;

function TNTizginServersPane.ReadEditorServer: TLocalServer;
begin
  if FEditorMode = semEdit then
    Result := FRepository.LoadServer(FSelectedServerId)
  else
  begin
    Result := Default(TLocalServer);
    Result.FontFamily := 'Source Code Pro';
    Result.FontSize := 13;
    Result.FontStyle := tfsRegular;
  end;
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
  Result.Notes := NotesMemo.Text;
end;

procedure TNTizginServersPane.RefreshGroupCombo;
var
  Group: TLocalServerGroup;
begin
  GroupCombo.Items.Clear;
  GroupCombo.Items.Add('(без группы)');
  for Group in FGroups do
    GroupCombo.Items.Add(Group.Name);
  GroupCombo.ItemIndex := 0;
end;

procedure TNTizginServersPane.RefreshGroupsList;
var
  Item: TUniListItem;
  Group: TLocalServerGroup;
  SelectedIndex: Integer;
begin
  GroupsList.Items.BeginUpdate;
  try
    GroupsList.Items.Clear;
    Item := GroupsList.Items.Add;
    Item.ID := 'all';
    Item.Title := 'Все серверы';
    Item.IconText := 'All';
    SelectedIndex := 0;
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

procedure TNTizginServersPane.RefreshServerList;
var
  Item: TUniListItem;
  Server: TLocalServer;
  Detail: string;
begin
  ServerList.Items.BeginUpdate;
  try
    ServerList.Items.Clear;
    for Server in FFilteredServers do
    begin
      Item := ServerList.Items.Add;
      Item.ID := Server.Id.ToString;
      Item.Title := Server.DisplayName;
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

procedure TNTizginServersPane.RenameGroupButtonClick(Sender: TObject);
var
  Group: TLocalServerGroup;
  Name: string;
begin
  EnsureRepository;
  if FSelectedGroupId = 0 then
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

procedure TNTizginServersPane.RequestOpenSelectedServer;
begin
  if (FSelectedServerId <> 0) and Assigned(FOnOpenTerminal) then
    FOnOpenTerminal(Self, FSelectedServerId);
end;

procedure TNTizginServersPane.SaveButtonClick(Sender: TObject);
var
  Server: TLocalServer;
begin
  EnsureRepository;
  try
    Server := ReadEditorServer;
    FRepository.SaveServer(Server);
    FSelectedServerId := Server.Id;
    SetEditorMode(semNone);
    LoadServers;
  except
    on E: Exception do
      ShowMessage(E.Message);
  end;
end;

procedure TNTizginServersPane.SearchEditChangeTracking(Sender: TObject);
begin
  ApplyServerFilterAndSort;
  RefreshServerList;
end;

procedure TNTizginServersPane.SelectServerById(AServerId: Integer);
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

procedure TNTizginServersPane.ServerListDblClick(Sender: TObject);
begin
  RequestOpenSelectedServer;
end;

procedure TNTizginServersPane.ServerListItemClick(Sender: TObject; const AItemIndex: Integer);
begin
  if (AItemIndex < 0) or (AItemIndex > High(FFilteredServers)) then
    Exit;
  FSelectedServerId := FFilteredServers[AItemIndex].Id;
  LoadServerToEditor(FFilteredServers[AItemIndex]);
  SetEditorMode(semNone);
  UpdateCommandState;
end;

procedure TNTizginServersPane.SetEditorMode(AMode: TServerEditorMode);
begin
  FEditorMode := AMode;
  NameEdit.Enabled := AMode in [semCreate, semEdit];
  HostEdit.Enabled := AMode in [semCreate, semEdit];
  PortEdit.Enabled := AMode in [semCreate, semEdit];
  UsernameEdit.Enabled := AMode in [semCreate, semEdit];
  GroupCombo.Enabled := AMode in [semCreate, semEdit];
  AuthTypeCombo.Enabled := AMode in [semCreate, semEdit];
  NotesMemo.Enabled := AMode in [semCreate, semEdit];
  EditorTitleLabel.Text := 'Редактор сервера';
  if AMode = semCreate then
    EditorTitleLabel.Text := 'Новый сервер'
  else if AMode = semEdit then
    EditorTitleLabel.Text := 'Редактирование сервера';
  UpdateAuthControls;
  UpdateCommandState;
end;

procedure TNTizginServersPane.SortComboChange(Sender: TObject);
begin
  ApplyServerFilterAndSort;
  RefreshServerList;
  SelectServerById(FSelectedServerId);
end;

procedure TNTizginServersPane.UpdateAuthControls;
begin
  PasswordEdit.Enabled := (FEditorMode in [semCreate, semEdit]) and
    (AuthTypeCombo.ItemIndex <> Ord(satPublicKey));
  PublicKeyHintLabel.Visible := AuthTypeCombo.ItemIndex = Ord(satPublicKey);
  if AuthTypeCombo.ItemIndex = Ord(satPublicKey) then
    PasswordEdit.Text := '';
end;

procedure TNTizginServersPane.UpdateCommandState;
begin
  ActServerEdit.Update;
  ActServerDelete.Update;
  ActServerOpenTerminal.Update;
  ActGroupAddChild.Update;
  ActGroupRename.Update;
  ActGroupDelete.Update;
  ActSave.Update;
  ActCancel.Update;
end;

procedure TNTizginServersPane.ServerSelectionActionUpdate(Sender: TObject);
begin
  TAction(Sender).Enabled := FSelectedServerId <> 0;
end;

procedure TNTizginServersPane.GroupSelectionActionUpdate(Sender: TObject);
begin
  TAction(Sender).Enabled := FSelectedGroupId <> 0;
end;

procedure TNTizginServersPane.EditorActionUpdate(Sender: TObject);
begin
  TAction(Sender).Enabled := FEditorMode in [semCreate, semEdit];
end;

end.
