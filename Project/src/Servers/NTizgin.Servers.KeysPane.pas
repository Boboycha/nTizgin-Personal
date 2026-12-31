unit NTizgin.Servers.KeysPane;

interface

uses
  System.Classes, System.SysUtils, System.Types, System.UITypes,
  FMX.Forms, FMX.Types, FMX.Controls, FMX.Layouts, FMX.StdCtrls,
  FMX.ActnList, NTizgin.App.Language,
  System.Generics.Collections, FMX.Edit, FMX.Memo, FMX.ListBox,
  nbDocking.PaneHost, nbDocking.Types, UniList.Control, UniList.Items,
  UniList.Types, UniList.Columns, NTizgin.Database.Local, NTizgin.SSHKeys.Repository, NTizgin.Servers.Model;

type
  TNTizginKeysPane = class(TFrame)
    KeysDockPane: TnbDockingPaneHost;
    KeyListDockPanel: TnbDockingPaneContent;
    KeyList: TUniListView;
    KeyStatusLabel: TLabel;
    KeyEditorDockPanel: TnbDockingPaneContent;
    KeyGenerationLayout: TLayout;
    KeyGenerationControls: TLayout;
    KeyTypeCombo: TComboBox;
    KeyBitsCombo: TComboBox;
    KeyEditorPanel: TLayout;
    KeyNameEdit: TEdit;
    KeyTypeLabel: TLabel;
    KeyPrivateMemo: TMemo;
    KeyPublicMemo: TMemo;
    ActKeyAdd: TAction;
    ActKeyEdit: TAction;
    ActKeyDelete: TAction;
    ActKeyImport: TAction;
    ActFleetImport: TAction;
    ActKeyGenerate: TAction;
    ActKeySave: TAction;
    ActKeyCancel: TAction;
    PaneActions: TActionList;
    procedure KeyListItemClick(Sender: TObject; const AItemIndex: Integer);
    procedure KeyListItemAction(Sender: TObject; const AItemIndex: Integer;
      const AActionName: string);
    procedure KeyTypeComboChange(Sender: TObject);
    procedure KeyGenerateExecute(Sender: TObject);
    procedure KeyAddExecute(Sender: TObject);
    procedure KeyEditExecute(Sender: TObject);
    procedure KeyDeleteExecute(Sender: TObject);
    procedure KeyImportExecute(Sender: TObject);
    procedure FleetImportExecute(Sender: TObject);
    procedure KeySaveExecute(Sender: TObject);
    procedure KeyCancelExecute(Sender: TObject);
    procedure KeySelectionActionUpdate(Sender: TObject);
    procedure KeyEditorActionUpdate(Sender: TObject);
  private
    FKeyRepository: TLocalSSHKeysRepository;
    FKeyInfos: TLocalSSHKeyInfoArray;
    FSelectedKeyId: Integer;
    FEditingKeyId: Integer;
    FKeyEditing: Boolean;
    procedure LoadKeys;
    procedure RefreshKeyList;
    procedure SetKeyEditorMode(AEditing: Boolean);
    procedure LoadSelectedKeyForEdit;
  public
    OnKeysLoaded: procedure(const AKeys: TLocalSSHKeyInfoArray) of object;
    OnBindingsChanged: procedure(ADeleted: Boolean) of object;
    OnReloadGroups: procedure of object;
    OnReloadServers: procedure of object;
    procedure InitializeKeysPane(ADatabase: TNTizginLocalDatabase);
    destructor Destroy; override;
    procedure ApplyLanguage;
  end;

implementation

{$R *.fmx}

uses
  FMX.Dialogs, FMX.DialogService.Sync, NTizgin.SSHKeys.Service,
  NTizgin.Platform.SSHKeyDialog;

procedure TNTizginKeysPane.ApplyLanguage;
begin
  if Assigned(KeyListDockPanel) and IsUiText(KeyListDockPanel.Caption, 'SSH-ключи') then
    KeyListDockPanel.Caption := UiText('SSH-ключи');
  if Assigned(KeyEditorDockPanel) and IsUiText(KeyEditorDockPanel.Caption, 'Редактор') then
    KeyEditorDockPanel.Caption := UiText('Редактор');
  if Assigned(KeyNameEdit) then KeyNameEdit.TextPrompt := UiText('Название');
  if Assigned(ActKeyAdd) and IsUiText(ActKeyAdd.Text, 'Новый ключ') then
    ActKeyAdd.Text := UiText('Новый ключ');
  if Assigned(ActKeyEdit) and IsUiText(ActKeyEdit.Text, 'Изменить') then
    ActKeyEdit.Text := UiText('Изменить');
  if Assigned(ActKeyDelete) and IsUiText(ActKeyDelete.Text, 'Удалить') then
    ActKeyDelete.Text := UiText('Удалить');
  if Assigned(ActKeyImport) and IsUiText(ActKeyImport.Text, 'Импорт ключа') then
    ActKeyImport.Text := UiText('Импорт ключа');
  if Assigned(ActFleetImport) and IsUiText(ActFleetImport.Text, 'Импорт nbFleet') then
    ActFleetImport.Text := UiText('Импорт nbFleet');
  if Assigned(ActKeyGenerate) and IsUiText(ActKeyGenerate.Text, 'Сгенерировать') then
    ActKeyGenerate.Text := UiText('Сгенерировать');
  if Assigned(ActKeySave) and IsUiText(ActKeySave.Text, 'Сохранить') then
    ActKeySave.Text := UiText('Сохранить');
  if Assigned(ActKeyCancel) and IsUiText(ActKeyCancel.Text, 'Отмена') then
    ActKeyCancel.Text := UiText('Отмена');
end;

procedure TNTizginKeysPane.InitializeKeysPane(ADatabase: TNTizginLocalDatabase);
begin
  FKeyRepository.Free;
  FKeyRepository := TLocalSSHKeysRepository.Create(ADatabase);
  FSelectedKeyId := 0;
  FEditingKeyId := 0;
  KeyTypeCombo.ItemIndex := 0;
  KeyTypeComboChange(KeyTypeCombo);
  SetKeyEditorMode(False);
  LoadKeys;
end;

procedure TNTizginKeysPane.LoadKeys;
begin
  if FKeyRepository = nil then Exit;
  FKeyInfos := FKeyRepository.LoadInfos;
  RefreshKeyList;
  if Assigned(OnKeysLoaded) then OnKeysLoaded(FKeyInfos);
end;

procedure TNTizginKeysPane.RefreshKeyList;
var
  Item: TUniListItem;
  Info: TLocalSSHKeyInfo;
  SelectedIndex, I: Integer;
begin
  KeyList.Items.BeginUpdate;
  try
    KeyList.Items.Clear;
    SelectedIndex := -1;
    I := 0;
    for Info in FKeyInfos do
    begin
      Item := KeyList.Items.Add;
      Item.ID := Info.Id.ToString;
      Item.Title := Info.Name;
      Item.Text := Info.KeyType;
      Item.Detail := Format('Привязок: %d', [Info.ReferenceCount]);
      Item.IconText := 'Key';
      Item.SetField('key_id', Info.Id);
      if Info.Id = FSelectedKeyId then
        SelectedIndex := I;
      Inc(I);
    end;
    KeyList.SelectedIndex := SelectedIndex;
  finally
    KeyList.Items.EndUpdate;
  end;
  if KeyList.SelectedIndex < 0 then
    FSelectedKeyId := 0;
  KeyStatusLabel.Text := Format('Ключей: %d', [Length(FKeyInfos)]);
end;

procedure TNTizginKeysPane.SetKeyEditorMode(AEditing: Boolean);
begin
  if AEditing then
  begin
    KeyEditorDockPanel.Visible := True;
    if KeyEditorDockPanel.Parent = nil then
    begin
      KeysDockPane.ActivateContent(KeyListDockPanel);
      if KeysDockPane.ActiveLeafContent = KeyListDockPanel then
        KeysDockPane.SplitActive(sdRight, KeyEditorDockPanel);
    end;
  end
  else if KeyEditorDockPanel.Parent <> nil then
  begin
    KeysDockPane.ActivateContent(KeyEditorDockPanel);
    if KeysDockPane.ActiveLeafContent = KeyEditorDockPanel then
      KeysDockPane.TakeActiveContent;
    KeyEditorDockPanel.Visible := False;
  end;

  FKeyEditing := AEditing;
  KeyNameEdit.Enabled := AEditing;
  KeyPrivateMemo.Enabled := AEditing;
  KeyGenerationLayout.Enabled := AEditing;
  if not AEditing then
    KeyPrivateMemo.Text := '';
  ActKeySave.Update;
  ActKeyCancel.Update;
end;

procedure TNTizginKeysPane.LoadSelectedKeyForEdit;
var
  Key: TLocalSSHKey;
begin
  if FSelectedKeyId = 0 then Exit;
  Key := FKeyRepository.LoadKey(FSelectedKeyId);
  try
    FEditingKeyId := Key.Id;
    KeyNameEdit.Text := Key.Name;
    KeyPrivateMemo.Text := Key.KeyData;
    KeyTypeLabel.Text := Key.KeyType;
    KeyPublicMemo.Text := Key.KeyPub;
    SetKeyEditorMode(True);
  finally
    Key.KeyData := '';
    Key.KeyPub := '';
  end;
end;

procedure TNTizginKeysPane.KeyListItemClick(Sender: TObject;
  const AItemIndex: Integer);
var
  Info: TLocalSSHKeyInfo;
begin
  if (AItemIndex < 0) or (AItemIndex > High(FKeyInfos)) then
  begin
    FSelectedKeyId := 0;
    KeyNameEdit.Text := '';
    KeyTypeLabel.Text := '';
    KeyPublicMemo.Text := '';
    Exit;
  end;
  Info := FKeyInfos[AItemIndex];
  FSelectedKeyId := Info.Id;
  if FEditingKeyId = 0 then
  begin
    KeyNameEdit.Text := Info.Name;
    KeyTypeLabel.Text := Info.KeyType;
    KeyPublicMemo.Text := Info.KeyPub;
  end;
end;

procedure TNTizginKeysPane.KeyListItemAction(Sender: TObject;
  const AItemIndex: Integer; const AActionName: string);
begin
  if (AItemIndex < 0) or (AItemIndex > High(FKeyInfos)) then Exit;
  KeyList.SelectedIndex := AItemIndex;
  KeyListItemClick(KeyList, AItemIndex);
  if SameText(AActionName, 'edit') then
    ActKeyEdit.Execute
  else if SameText(AActionName, 'delete') then
    ActKeyDelete.Execute;
end;

procedure TNTizginKeysPane.KeyTypeComboChange(Sender: TObject);
begin
  KeyBitsCombo.Items.BeginUpdate;
  try
    KeyBitsCombo.Items.Clear;
    case KeyTypeCombo.ItemIndex of
      1:
        begin
          KeyBitsCombo.Items.Add('256');
          KeyBitsCombo.Items.Add('384');
          KeyBitsCombo.Items.Add('521');
          KeyBitsCombo.ItemIndex := 0;
          KeyBitsCombo.Enabled := True;
        end;
      2:
        begin
          KeyBitsCombo.Items.Add('2048');
          KeyBitsCombo.Items.Add('3072');
          KeyBitsCombo.Items.Add('4096');
          KeyBitsCombo.ItemIndex := 2;
          KeyBitsCombo.Enabled := True;
        end;
    else
      KeyBitsCombo.Items.Add('');
      KeyBitsCombo.ItemIndex := 0;
      KeyBitsCombo.Enabled := False;
    end;
  finally
    KeyBitsCombo.Items.EndUpdate;
  end;
end;

procedure TNTizginKeysPane.KeyGenerateExecute(Sender: TObject);
var
  Options: TSSHKeyGenerationOptions;
  Pair: TSSHKeyPair;
begin
  if not FKeyEditing then Exit;
  if Trim(KeyNameEdit.Text) = '' then
    KeyNameEdit.Text := FormatDateTime('"key-"yyyymmdd"-"hhnnss', Now);
  Options := DefaultSSHKeyGenerationOptions;
  case KeyTypeCombo.ItemIndex of
    1: Options.KeyType := sktECDSA;
    2: Options.KeyType := sktRSA;
  else
    Options.KeyType := sktED25519;
  end;
  if Options.KeyType = sktECDSA then
    case KeyBitsCombo.ItemIndex of
      1: Options.ECDSABits := ecb384;
      2: Options.ECDSABits := ecb521;
    else
      Options.ECDSABits := ecb256;
    end
  else if Options.KeyType = sktRSA then
    case KeyBitsCombo.ItemIndex of
      0: Options.RSABits := rb2048;
      1: Options.RSABits := rb3072;
    else
      Options.RSABits := rb4096;
    end;
  Options.Comment := Trim(KeyNameEdit.Text);
  Pair := Default(TSSHKeyPair);
  try
    Pair := GenerateSSHKey(Options);
    KeyPrivateMemo.Text := Trim(Pair.PrivateKey);
    KeyPublicMemo.Text := Trim(Pair.PublicKey);
    KeyTypeLabel.Text := KeyTypeCombo.Items[KeyTypeCombo.ItemIndex];
  except
    on E: Exception do
      ShowMessage('Генерация ключа не выполнена: ' + E.Message);
  end;
  Pair.PrivateKey := '';
  Pair.PublicKey := '';
end;

procedure TNTizginKeysPane.KeyAddExecute(Sender: TObject);
begin
  FEditingKeyId := 0;
  KeyNameEdit.Text := '';
  KeyPrivateMemo.Text := '';
  KeyTypeLabel.Text := '';
  KeyPublicMemo.Text := '';
  SetKeyEditorMode(True);
  KeyNameEdit.SetFocus;
end;

procedure TNTizginKeysPane.KeyEditExecute(Sender: TObject);
begin
  LoadSelectedKeyForEdit;
end;

procedure TNTizginKeysPane.KeyDeleteExecute(Sender: TObject);
var
  Used, KeyId: Integer;
  MessageText: string;
begin
  KeyId := FSelectedKeyId;
  if KeyId = 0 then Exit;
  Used := FKeyRepository.CountKeyReferences(KeyId);
  if Used > 0 then
    MessageText := Format('Привязок к настройкам подключения: %d. Удалить SSH-ключ и очистить эти привязки?', [Used])
  else
    MessageText := 'Удалить выбранный SSH-ключ?';
  if TDialogServiceSync.MessageDialog(MessageText, TMsgDlgType.mtConfirmation,
    [TMsgDlgBtn.mbYes, TMsgDlgBtn.mbNo], TMsgDlgBtn.mbNo, 0) <> mrYes then Exit;
  if KeyId <> FSelectedKeyId then Exit;
  FKeyRepository.DeleteKey(KeyId);
  if Assigned(OnBindingsChanged) then OnBindingsChanged(True);
  FSelectedKeyId := 0;
  FEditingKeyId := 0;
  KeyTypeCombo.ItemIndex := 0;
  KeyTypeComboChange(KeyTypeCombo);
  SetKeyEditorMode(False);
  LoadKeys;
  if Assigned(OnReloadServers) then OnReloadServers;
end;

procedure TNTizginKeysPane.KeyImportExecute(Sender: TObject);
var
  Files, Failed: TStringList;
  Added, Duplicates: Integer;
  Pair: TSSHKeyPair;
  PublicKey, KeyType, Msg: string;
begin
  if FKeyRepository = nil then Exit;
  Files := TStringList.Create;
  try
    if not SelectSSHKeyFiles(Files) then Exit;
    if Files.Count > 1 then
    begin
      Msg := Format(UiText('Выбрано файлов: %d. Сохранить новые SSH-ключи?'), [Files.Count]);
      if TDialogServiceSync.MessageDialog(Msg, TMsgDlgType.mtConfirmation,
        [TMsgDlgBtn.mbYes, TMsgDlgBtn.mbNo], TMsgDlgBtn.mbNo, 0) <> mrYes then Exit;
      Failed := TStringList.Create;
      try
        Added := FKeyRepository.ImportKeyFiles(Files, Failed, Duplicates);
        if Added > 0 then
        begin
          LoadKeys;
          if Assigned(OnBindingsChanged) then OnBindingsChanged(False);
        end;
        Msg := Format(UiText('Добавлено: %d. Повторы: %d. Ошибки: %d.'),
          [Added, Duplicates, Failed.Count]);
        if Failed.Count > 0 then
          Msg := Msg + sLineBreak + UiText('Не удалось импортировать:') +
            sLineBreak + TrimRight(Failed.Text);
        ShowMessage(Msg);
      finally
        Failed.Free;
      end;
      Exit;
    end;

    Pair := Default(TSSHKeyPair);
    try
      Pair := ReadSSHKeyPairFile(Files[0]);
      ValidateAndDescribeSSHKey(Pair.PrivateKey, Pair.PublicKey, PublicKey,
        KeyType);
      Pair.PublicKey := PublicKey;
      FEditingKeyId := 0;
      KeyNameEdit.Text := ExtractFileName(Files[0]);
      if SameText(ExtractFileExt(KeyNameEdit.Text), '.pub') then
        KeyNameEdit.Text := ChangeFileExt(KeyNameEdit.Text, '');
      KeyPrivateMemo.Text := Trim(Pair.PrivateKey);
      KeyPublicMemo.Text := Trim(Pair.PublicKey);
      KeyTypeLabel.Text := KeyType;
      SetKeyEditorMode(True);
    finally
      Pair.PrivateKey := '';
      Pair.PublicKey := '';
    end;
  finally
    Files.Free;
  end;
end;

procedure TNTizginKeysPane.FleetImportExecute(Sender: TObject);
var
  Dialog: TOpenDialog;
  Summary: TFleetImportSummary;
begin
  Dialog := TOpenDialog.Create(nil);
  try
    Dialog.Title := 'Выберите fleet.db';
    Dialog.Filter := 'SQLite database (*.db)|*.db|Все файлы (*.*)|*.*';
    if not Dialog.Execute then Exit;
    try
      Summary := FKeyRepository.ImportFromFleet(Dialog.FileName);
      LoadKeys;
      if Assigned(OnReloadGroups) then OnReloadGroups;
      if Assigned(OnReloadServers) then OnReloadServers;
      ShowMessage(Format('Импорт завершён.' + sLineBreak
        + 'Ключи: добавлено %d, использовано существующих %d.' + sLineBreak
        + 'Серверы: добавлено %d, пропущено %d.',
        [Summary.KeysAdded, Summary.KeysReused,
         Summary.ServersAdded, Summary.ServersSkipped]));
    except
      on E: Exception do
        ShowMessage('Импорт не выполнен: ' + E.Message);
    end;
  finally
    Dialog.Free;
  end;
end;

procedure TNTizginKeysPane.KeySaveExecute(Sender: TObject);
var
  Key: TLocalSSHKey;
begin
  Key := Default(TLocalSSHKey);
  try
    Key.Id := FEditingKeyId;
    Key.Name := Trim(KeyNameEdit.Text);
    Key.KeyData := KeyPrivateMemo.Text;
    try
      FKeyRepository.SaveKey(Key);
      FSelectedKeyId := Key.Id;
      FEditingKeyId := 0;
      SetKeyEditorMode(False);
      LoadKeys;
      if Assigned(OnReloadServers) then OnReloadServers;
    except
      on E: Exception do
        ShowMessage(E.Message);
    end;
  finally
    Key.KeyData := '';
    Key.KeyPub := '';
  end;
end;

procedure TNTizginKeysPane.KeyCancelExecute(Sender: TObject);
begin
  FEditingKeyId := 0;
  KeyTypeCombo.ItemIndex := 0;
  KeyTypeComboChange(KeyTypeCombo);
  SetKeyEditorMode(False);
  KeyListItemClick(KeyList, KeyList.SelectedIndex);
end;

procedure TNTizginKeysPane.KeySelectionActionUpdate(Sender: TObject);
begin
  TAction(Sender).Enabled := (FSelectedKeyId <> 0) and not FKeyEditing;
end;

procedure TNTizginKeysPane.KeyEditorActionUpdate(Sender: TObject);
begin
  TAction(Sender).Enabled := FKeyEditing;
end;

destructor TNTizginKeysPane.Destroy;
begin
  FKeyRepository.Free;
  inherited;
end;

end.
