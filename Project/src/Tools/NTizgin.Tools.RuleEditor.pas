unit NTizgin.Tools.RuleEditor;

interface

uses
  System.Classes, System.SysUtils, FMX.Types, FMX.Controls, FMX.Forms,
  FMX.Layouts, FMX.StdCtrls, FMX.Controls.Presentation, FMX.Edit, FMX.ListBox;

type
  TNTizginRuleEditor = class(TFrame)
  published
    Buttons: TLayout;
    OkButton: TButton;
    CancelButton: TButton;
    FieldsScroll: TVertScrollBox;
    FirewallLayout: TLayout;
    SourceLabel: TLabel;
    SourceEdit: TEdit;
    PortLabel: TLabel;
    PortEdit: TEdit;
    ProtocolLabel: TLabel;
    ProtocolCombo: TComboBox;
    ActionLabel: TLabel;
    ActionCombo: TComboBox;
    HbaLayout: TLayout;
    KindLabel: TLabel;
    KindCombo: TComboBox;
    DatabaseLabel: TLabel;
    DatabaseEdit: TEdit;
    UserLabel: TLabel;
    UserEdit: TEdit;
    AddressLabel: TLabel;
    AddressEdit: TEdit;
    MethodLabel: TLabel;
    MethodCombo: TComboBox;
  private
    FFirewall: Boolean;
  public
    procedure BeginEdit(AFirewall: Boolean; const AValues: TArray<string>);
    function ReadValues(out AValues: TArray<string>; out AError: string): Boolean;
  end;

implementation

uses
  System.Types, System.Character;

{$R *.fmx}

function DecimalInRange(const S: string; AMin, AMax: Integer): Boolean;
var
  C: Char;
  N: Integer;
begin
  if (S = '') or (Length(S) > 5) then
    Exit(False);
  N := 0;
  for C in S do
  begin
    if not CharInSet(C, ['0'..'9']) then
      Exit(False);
    N := N * 10 + Ord(C) - Ord('0');
  end;
  Result := (N >= AMin) and (N <= AMax);
end;

function ValidIPv4(const S: string): Boolean;
var
  Parts: TArray<string>;
  Part: string;
begin
  Parts := S.Split(['.']);
  if Length(Parts) <> 4 then
    Exit(False);
  for Part in Parts do
  begin
    if not DecimalInRange(Part, 0, 255) then
      Exit(False);
    if (Length(Part) > 1) and (Part[1] = '0') then
      Exit(False);
  end;
  Result := True;
end;

function ValidIPv6(const S: string): Boolean;
var
  Address, Part: string;
  P, Count: Integer;
  C: Char;
begin
  Address := S;
  // An embedded IPv4 suffix occupies two groups.
  if Address.Contains('.') then
  begin
    P := LastDelimiter(':', Address);
    if (P = 0) or not ValidIPv4(Copy(Address, P + 1, MaxInt)) then
      Exit(False);
    Address := Copy(Address, 1, P) + '0:0';
  end;
  P := Pos('::', Address);
  if (Address.StartsWith(':') and not Address.StartsWith('::')) or
     (Address.EndsWith(':') and not Address.EndsWith('::')) or
     Address.Contains(':::') or ((P > 0) and (Pos('::', Address, P + 2) > 0)) then
    Exit(False);

  Count := 0;
  for Part in Address.Split([':'], TStringSplitOptions.ExcludeEmpty) do
  begin
    if Length(Part) > 4 then
      Exit(False);
    for C in Part do
      if not CharInSet(C, ['0'..'9', 'a'..'f', 'A'..'F']) then
        Exit(False);
    Inc(Count);
  end;
  Result := ((P = 0) and (Count = 8)) or ((P > 0) and (Count < 8));
end;

function ValidCIDR(const S: string; AAllowIPv6: Boolean): Boolean;
var
  Parts: TArray<string>;
begin
  Parts := S.Split(['/']);
  if Length(Parts) <> 2 then
    Exit(False);
  if Length(Parts[1]) > 3 then
    Exit(False);
  if Parts[0].Contains(':') then
    Result := AAllowIPv6 and ValidIPv6(Parts[0]) and DecimalInRange(Parts[1], 0, 128)
  else
    Result := ValidIPv4(Parts[0]) and DecimalInRange(Parts[1], 0, 32);
end;

function ValidHbaName(const S: string): Boolean;
var
  C: Char;
begin
  // One unquoted name per field. Exclude file references and HBA separators.
  if S.IsEmpty or (Length(S) > 63) or not CharInSet(S[1], ['a'..'z','A'..'Z','_']) then
    Exit(False);
  for C in S do
    if not CharInSet(C, ['a'..'z','A'..'Z','0'..'9','_', '-', '$']) then
      Exit(False);
  Result := True;
end;

procedure TNTizginRuleEditor.BeginEdit(AFirewall: Boolean; const AValues: TArray<string>);

  function ValueAt(I: Integer): string;
  begin
    if I < Length(AValues) then
      Result := AValues[I]
    else
      Result := '';
  end;

  procedure SelectValue(ACombo: TComboBox; I: Integer);
  begin
    if Length(AValues) = 0 then
      ACombo.ItemIndex := 0
    else
      ACombo.ItemIndex := ACombo.Items.IndexOf(Trim(ValueAt(I)).ToLower);
  end;

begin
  FFirewall := AFirewall;
  FirewallLayout.Visible := AFirewall;
  HbaLayout.Visible := not AFirewall;
  if AFirewall then
  begin
    SourceEdit.Text := ValueAt(0);
    PortEdit.Text := ValueAt(1);
    SelectValue(ProtocolCombo, 2);
    SelectValue(ActionCombo, 3);
  end
  else
  begin
    SelectValue(KindCombo, 0);
    DatabaseEdit.Text := ValueAt(1);
    UserEdit.Text := ValueAt(2);
    AddressEdit.Text := ValueAt(3);
    SelectValue(MethodCombo, 4);
  end;
  FieldsScroll.ViewportPosition := PointF(0, 0);
end;

function TNTizginRuleEditor.ReadValues(out AValues: TArray<string>;
  out AError: string): Boolean;
var
  Address, Port, DatabaseName, UserName: string;

  function Fail(const AMessage: string; AControl: TControl): Boolean;
  begin
    AError := AMessage;
    if AControl.CanFocus then
      AControl.SetFocus;
    Result := False;
  end;

begin
  AValues := nil;
  AError := '';
  if FFirewall then
  begin
    Address := Trim(SourceEdit.Text);
    Port := Trim(PortEdit.Text);
    if not ValidCIDR(Address, False) then
      Exit(Fail('Укажите источник IPv4 в формате CIDR, например 192.0.2.0/24.', SourceEdit));
    if not DecimalInRange(Port, 1, 65535) then
      Exit(Fail('Введите номер порта от 1 до 65535.', PortEdit));
    if ProtocolCombo.ItemIndex < 0 then
      Exit(Fail('Выберите протокол.', ProtocolCombo));
    if ActionCombo.ItemIndex < 0 then
      Exit(Fail('Выберите действие.', ActionCombo));
    AValues := TArray<string>.Create(Address, IntToStr(StrToInt(Port)),
      ProtocolCombo.Items[ProtocolCombo.ItemIndex], ActionCombo.Items[ActionCombo.ItemIndex]);
  end
  else
  begin
    DatabaseName := Trim(DatabaseEdit.Text);
    UserName := Trim(UserEdit.Text);
    Address := Trim(AddressEdit.Text);
    if KindCombo.ItemIndex < 0 then
      Exit(Fail('Выберите тип подключения.', KindCombo));
    if not ValidHbaName(DatabaseName) then
      Exit(Fail('Укажите одно имя базы данных без пробелов и кавычек.', DatabaseEdit));
    if not ValidHbaName(UserName) then
      Exit(Fail('Укажите одно имя пользователя без пробелов и кавычек.', UserEdit));
    if (Address <> 'all') and not ValidCIDR(Address, True) then
      Exit(Fail('Укажите all или адрес в формате CIDR, например 192.0.2.1/32 или ::1/128.', AddressEdit));
    if MethodCombo.ItemIndex < 0 then
      Exit(Fail('Выберите метод аутентификации.', MethodCombo));
    AValues := TArray<string>.Create(KindCombo.Items[KindCombo.ItemIndex],
      DatabaseName, UserName, Address, MethodCombo.Items[MethodCombo.ItemIndex]);
  end;
  Result := True;
end;

end.
