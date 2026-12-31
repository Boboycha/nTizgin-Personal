unit NTizgin.Tools.ValueDialog;

interface

uses System.Classes, FMX.Controls, FMX.Menus;

type TValueTarget = (vtCopy, vtSecret, vtAddress, vtAddressList);

procedure AttachTools(Host: TControl; Handler: TNotifyEvent = nil);
function ChooseValue(Sender: TObject; Target: TValueTarget; const Initial: string;
  out Values: TArray<string>; PasswordLength: Integer = 0): Boolean;

implementation

uses System.SysUtils, System.Types, System.UITypes, System.Rtti, FMX.Types,
  FMX.Forms, FMX.Platform, FMX.Edit, FMX.StdCtrls, FMX.Memo,
  NTizgin.App.Language, NTizgin.Tools.ValueTools;

type
  TToolsMenu = class(TPopupMenu)
    procedure OpenTools(Sender: TObject);
    procedure Standalone(Sender: TObject);
  end;

  TValueDialog = class(TForm)
  private
    Input, PasswordBox: TEdit;
    Symbols, Similar, Reveal: TCheckBox;
    Preview: TMemo;
    Summary: TLabel;
    Accept, CopyButton: TButton;
    Target: TValueTarget;
    Values: TArray<string>;
    procedure RefreshValue(Sender: TObject);
    procedure ShowPassword(Sender: TObject);
    procedure CopyValue(Sender: TObject);
    procedure Build(Secret: Boolean; const Initial: string);
  end;

procedure TToolsMenu.OpenTools(Sender: TObject);
begin
  var B := TButton(Sender);
  var P := B.LocalToScreen(PointF(0,B.Height));
  Popup(P.X,P.Y);
end;

procedure TToolsMenu.Standalone(Sender: TObject);
begin
  var Values: TArray<string>;
  ChooseValue(Sender,vtCopy,'',Values);
end;

procedure AttachTools(Host: TControl; Handler: TNotifyEvent);
begin
  var Menu := TToolsMenu.Create(Host);
  if not Assigned(Handler) then
  begin
    Host.PopupMenu := Menu;
    Handler := Menu.Standalone;
  end
  else
  begin
    var Button := TButton.Create(Host);
    Button.Parent := Host;
    Button.Width := 38;
    Button.Align := TAlignLayout.Right;
    Button.Margins.Left := 4;
    Button.Text := '•••';
    Button.Hint := UiText('Генератор паролей')+' / '+UiText('Калькулятор IP');
    Button.ShowHint := True;
    Button.OnClick := Menu.OpenTools;
  end;
  for var I := 0 to 1 do
  begin
    var Item := TMenuItem.Create(Menu);
    Item.Tag := I;
    if I=0 then Item.Text := UiText('Генератор паролей')
    else Item.Text := UiText('Калькулятор IP');
    Item.OnClick := Handler;
    Menu.AddObject(Item);
  end;
end;

procedure TValueDialog.RefreshValue(Sender: TObject);
begin
  Values := nil;
  Summary.Text := '';
  CopyButton.Text := UiText('Копировать');
  if PasswordBox<>nil then
  begin
    PasswordBox.Text := '';
    var N := StrToIntDef(Input.Text.Trim,0);
    if (N>=12) and (N<=128) then
    begin
      PasswordBox.Text := NewPassword(N,Symbols.IsChecked,Similar.IsChecked);
      Values := TArray<string>.Create(PasswordBox.Text);
    end
    else Summary.Text := UiText('Длина пароля')+' 12–128';
  end
  else
  begin
    var R: TNetworkRange;
    Preview.Text := '';
    if CalculateRange(Input.Text.Replace('–','-'),R) then
    begin
      Values := R.Blocks;
      Summary.Text := R.First+' – '+R.Last+sLineBreak+
        UiText('Всего адресов')+'  '+R.Count+'     CIDR  '+Length(Values).ToString;
      Preview.Text := string.Join(sLineBreak,Values);
    end
    else if Input.Text.Trim<>'' then Summary.Text := UiText('Проверьте адрес или границы диапазона');
  end;
  CopyButton.Enabled := Length(Values)>0;
  Accept.Enabled := CopyButton.Enabled and ((Target=vtAddressList) or (Length(Values)=1));
end;

procedure TValueDialog.ShowPassword(Sender: TObject);
begin
  PasswordBox.Password := not Reveal.IsChecked;
end;

procedure TValueDialog.CopyValue(Sender: TObject);
var Clipboard: IFMXClipboardService;
begin
  if (Length(Values)>0) and TPlatformServices.Current.SupportsPlatformService(IFMXClipboardService,Clipboard) then
  begin
    Clipboard.SetClipboard(TValue.From<string>(string.Join(sLineBreak,Values)));
    CopyButton.Text := UiText('Скопировано');
  end;
end;

procedure TValueDialog.Build(Secret: Boolean; const Initial: string);
  procedure Place(C: TControl; X,Y,W,H: Single);
  begin
    C.Parent := Self;
    C.SetBounds(X,Y,W,H);
  end;
  function Btn(const Title: string; X,Y,W: Single; Handler: TNotifyEvent): TButton;
  begin
    Result := TButton.Create(Self);
    Place(Result,X,Y,W,34);
    Result.Text := UiText(Title);
    Result.OnClick := Handler;
  end;
  function Flag(const Title: string; X,Y,W: Single; Checked: Boolean): TCheckBox;
  begin
    Result := TCheckBox.Create(Self);
    Place(Result,X,Y,W,30);
    Result.Text := UiText(Title);
    Result.IsChecked := Checked;
  end;
begin
  BorderStyle := TFmxFormBorderStyle.Single;
  Position := TFormPosition.MainFormCenter;
  ClientWidth := 600;
  var Bottom := 370;
  if Secret then Bottom := 234;
  ClientHeight := Bottom+54;
  var Heading := TLabel.Create(Self);
  Place(Heading,20,12,560,26);
  Input := TEdit.Create(Self);
  Summary := TLabel.Create(Self);
  Summary.WordWrap := True;
  if Secret then
  begin
    Caption := UiText('Генератор паролей');
    Heading.Text := UiText('Длина пароля')+' (12–128)';
    Place(Input,20,42,80,34);
    Input.Text := '24';
    Symbols := Flag('Спецсимволы',116,44,180,True);
    Similar := Flag('Исключить похожие символы',296,44,286,True);
    PasswordBox := TEdit.Create(Self);
    Place(PasswordBox,20,94,560,38);
    PasswordBox.ReadOnly := True;
    PasswordBox.Password := True;
    Reveal := Flag('Показать пароль',20,146,260,False);
    Reveal.OnChange := ShowPassword;
    Btn('Сгенерировать',356,144,224,RefreshValue);
    Place(Summary,20,184,560,40);
    Symbols.OnChange := RefreshValue;
    Similar.OnChange := RefreshValue;
  end
  else
  begin
    Caption := UiText('Калькулятор IP');
    Heading.Text := 'IPv4 / IPv6      192.0.2.7/24      192.0.2.10–192.0.2.50      2001:db8::/64';
    Place(Input,20,42,560,34);
    Input.Text := Initial;
    Place(Summary,20,80,560,70);
    Preview := TMemo.Create(Self);
    Place(Preview,20,156,560,200);
    Preview.ReadOnly := True;
    Preview.WordWrap := False;
  end;
  CopyButton := Btn('Копировать',20,Bottom,154,CopyValue);
  var CancelButton := Btn('Закрыть',300,Bottom,126,nil);
  CancelButton.Cancel := True;
  CancelButton.ModalResult := mrCancel;
  Accept := Btn('Применить',436,Bottom,144,nil);
  if Target=vtAddressList then Accept.Text := UiText('Добавить');
  Accept.Visible := Target<>vtCopy;
  Accept.ModalResult := mrOk;
  if not Accept.Visible then CancelButton.Position.X := 454;
  Input.OnChangeTracking := RefreshValue;
  RefreshValue(nil);
end;

function ChooseValue(Sender: TObject; Target: TValueTarget; const Initial: string;
  out Values: TArray<string>; PasswordLength: Integer): Boolean;
begin
  Values := nil;
  var Secret := TMenuItem(Sender).Tag=0;
  if Secret <> (Target=vtSecret) then Target := vtCopy;
  var Dialog := TValueDialog.CreateNew(nil);
  try
    Dialog.Target := Target;
    Dialog.Build(Secret,Initial);
    if Secret and (PasswordLength>0) and (Dialog.Input.Text<>PasswordLength.ToString) then
    begin
      Dialog.Input.Text := PasswordLength.ToString;
      Dialog.RefreshValue(nil);
    end;
    Result := (Dialog.ShowModal=mrOk) and (Target<>vtCopy) and Dialog.Accept.Enabled;
    if Result then
    begin
      Values := Dialog.Values;
      // Keep a single host usable in fields that expect an address without a mask.
      if (Target=vtAddress) and not Dialog.Input.Text.Contains('/') and
         not Dialog.Input.Text.Contains('-') and not Dialog.Input.Text.Contains('–') then
        Values[0] := Dialog.Input.Text.Trim;
    end;
  finally
    Dialog.Free;
  end;
end;

end.
