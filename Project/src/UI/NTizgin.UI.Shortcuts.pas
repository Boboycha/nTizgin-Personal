unit NTizgin.UI.Shortcuts;

interface

uses
  System.Classes, System.SysUtils, System.Generics.Collections,
  System.UITypes;

type
  TNTizginShortcutCommand = (
    mscNone, mscDocumentSave, mscEditCancel, mscSearchFocus,
    mscItemCreate, mscItemEdit, mscItemDelete, mscServerOpen,
    mscLocalTerminalOpen, mscTerminalNew, mscScriptExecute, mscScriptFormat,
    mscWorkspaceTabClose,
    mscWorkspaceTabNext, mscWorkspaceTabPrevious
  );

  TNTizginShortcutChord = record
    KeyToken: string;
    Shift: TShiftState;
    class function Empty: TNTizginShortcutChord; static;
    function IsEmpty: Boolean;
    function Equals(const AOther: TNTizginShortcutChord): Boolean;
  end;

  TNTizginShortcutBinding = record
    Id: string;
    Category: string;
    DisplayName: string;
    Scope: string;
    Command: TNTizginShortcutCommand;
    DefaultChord: TNTizginShortcutChord;
    CurrentChord: TNTizginShortcutChord;
    TerminalSafe: Boolean;
  end;

  TNTizginShortcutRegistry = class
  private
    FBindings: TList<TNTizginShortcutBinding>;
    FFileName: string;
    FChanged: Boolean;
    procedure AddDefault(const AId, ACategory, ADisplayName, AScope,
      AKeyToken: string; ACommand: TNTizginShortcutCommand;
      AShift: TShiftState; ATerminalSafe: Boolean = False);
    function GetCount: Integer;
    function GetBinding(AIndex: Integer): TNTizginShortcutBinding;
    function FindBinding(const AId: string; out AIndex: Integer): Boolean;
    function FindConflict(const AId: string;
      const AChord: TNTizginShortcutChord): Integer;
    class function NormalizeShift(const AShift: TShiftState): TShiftState; static;
    class function ScopeOverlaps(const ALeft, ARight: string): Boolean; static;
    class function IsReserved(const AChord: TNTizginShortcutChord): Boolean; static;
    class function TryLegacyTextToChord(const AText: string;
      out AChord: TNTizginShortcutChord): Boolean; static;
    function ApplyChord(const AId: string; const AChord: TNTizginShortcutChord;
      AReplaceConflict: Boolean; out AConflictId, AError: string): Boolean;
  public
    class function IsModifierOnlyInput(AKey: Word;
      AKeyChar: WideChar): Boolean; static;
    constructor Create(const AFileName: string);
    destructor Destroy; override;
    procedure Load;
    procedure Save;
    function NormalizeInput(AKey: Word; AKeyChar: WideChar;
      AShift: TShiftState; out AChord: TNTizginShortcutChord): Boolean;
    function Match(AKey: Word; AKeyChar: WideChar; AShift: TShiftState;
      out ACommand: TNTizginShortcutCommand;
      out ATerminalSafe: Boolean): Boolean;
    function TryAssign(const AId: string; const AChord: TNTizginShortcutChord;
      out AConflictId, AError: string): Boolean;
    function ReplaceConflict(const AId: string;
      const AChord: TNTizginShortcutChord; out AError: string): Boolean;
    function Clear(const AId: string): Boolean;
    function Reset(const AId: string): Boolean;
    procedure ResetAll;
    function DisplayText(const AChord: TNTizginShortcutChord): string;
    property Count: Integer read GetCount;
    property Bindings[AIndex: Integer]: TNTizginShortcutBinding read GetBinding;
    property Changed: Boolean read FChanged;
  end;

implementation

uses
  System.IOUtils, System.JSON
{$IF Defined(MSWINDOWS)}
  , Winapi.Windows
{$ENDIF}
  ;

class function TNTizginShortcutChord.Empty: TNTizginShortcutChord;
begin
  Result.KeyToken := '';
  Result.Shift := [];
end;

function TNTizginShortcutChord.IsEmpty: Boolean;
begin
  Result := KeyToken = '';
end;

function TNTizginShortcutChord.Equals(
  const AOther: TNTizginShortcutChord): Boolean;
begin
  Result := SameText(KeyToken, AOther.KeyToken) and
    (Shift = AOther.Shift);
end;

constructor TNTizginShortcutRegistry.Create(const AFileName: string);
var
  Primary: TShiftState;
begin
  inherited Create;
  FFileName := AFileName;
  FBindings := TList<TNTizginShortcutBinding>.Create;
{$IF Defined(MACOS)}
  Primary := [ssCommand];
{$ELSE}
  Primary := [ssCtrl];
{$ENDIF}
  AddDefault('document.save', 'Редактирование', 'Сохранить',
    'context', 'KeyS', mscDocumentSave, Primary);
  AddDefault('edit.cancel', 'Редактирование', 'Отменить редактирование',
    'context', 'Escape', mscEditCancel, []);
  AddDefault('search.focus', 'Навигация', 'Перейти к поиску',
    'context', 'KeyF', mscSearchFocus, Primary);
  AddDefault('terminal.new', 'Терминал', 'Новый терминал',
    'workspace', 'KeyN', mscTerminalNew, Primary, True);
  AddDefault('item.create', 'Элементы', 'Создать элемент',
    'context', '', mscItemCreate, []);
  AddDefault('item.edit', 'Элементы', 'Изменить элемент',
    'context', 'F2', mscItemEdit, []);
  AddDefault('item.delete', 'Элементы', 'Удалить элемент',
    'context', 'Delete', mscItemDelete, []);
  AddDefault('server.open', 'Серверы', 'Открыть терминал',
    'context', 'F5', mscServerOpen, []);
  AddDefault('terminal.local.open', 'Терминал', 'Открыть локальный терминал',
    'global', 'KeyL', mscLocalTerminalOpen, Primary, True);
  AddDefault('script.execute', 'Скрипты', 'Выполнить скрипт',
    'context', 'Enter', mscScriptExecute, Primary);
  AddDefault('script.format', 'Скрипты', 'Форматировать скрипт',
    'context', 'KeyF', mscScriptFormat, [ssShift, ssAlt]);
  AddDefault('workspace.tab.close', 'Рабочая область', 'Закрыть вкладку',
    'workspace', 'KeyW', mscWorkspaceTabClose, Primary);
  AddDefault('workspace.tab.next', 'Рабочая область', 'Следующая вкладка',
    'workspace', 'Tab', mscWorkspaceTabNext, [ssCtrl], True);
  AddDefault('workspace.tab.previous', 'Рабочая область', 'Предыдущая вкладка',
    'workspace', 'Tab', mscWorkspaceTabPrevious, [ssCtrl, ssShift], True);

  AddDefault('terminal.broadcast.toggle', 'Терминал', 'Broadcast',
    'terminal', '', mscNone, []);
  AddDefault('terminal.focus.toggle', 'Терминал', 'Режим фокуса',
    'terminal', '', mscNone, []);
  AddDefault('terminal.theme.open', 'Терминал', 'Темы терминала',
    'terminal', '', mscNone, []);
  AddDefault('terminal.sftp.toggle', 'Терминал', 'Панель SFTP',
    'terminal', '', mscNone, []);
  AddDefault('terminal.scripts.toggle', 'Терминал', 'Панель скриптов',
    'terminal', '', mscNone, []);
  AddDefault('terminal.reconnect', 'Терминал', 'Переподключить',
    'terminal', '', mscNone, []);
  AddDefault('group.create', 'Группы', 'Создать группу',
    'context', '', mscNone, []);
  AddDefault('group.rename', 'Группы', 'Переименовать группу',
    'context', '', mscNone, []);
  AddDefault('group.delete', 'Группы', 'Удалить группу',
    'context', '', mscNone, []);
  AddDefault('sshkey.import', 'SSH-ключи', 'Импортировать ключ',
    'context', '', mscNone, []);
  AddDefault('sshkey.generate', 'SSH-ключи', 'Сгенерировать ключ',
    'context', '', mscNone, []);
  AddDefault('sftp.upload', 'SFTP', 'Загрузить файл',
    'context', '', mscNone, []);
  AddDefault('sftp.download', 'SFTP', 'Скачать файл',
    'context', '', mscNone, []);
  AddDefault('sftp.rename', 'SFTP', 'Переименовать',
    'context', '', mscNone, []);
  AddDefault('sftp.mkdir', 'SFTP', 'Создать папку',
    'context', '', mscNone, []);
  AddDefault('sftp.delete', 'SFTP', 'Удалить',
    'context', '', mscNone, []);
  AddDefault('appearance.theme', 'Внешний вид', 'Выбрать тему',
    'context', '', mscNone, []);
  AddDefault('appearance.scale', 'Внешний вид', 'Масштаб интерфейса',
    'context', '', mscNone, []);
end;

destructor TNTizginShortcutRegistry.Destroy;
begin
  FBindings.Free;
  inherited;
end;

procedure TNTizginShortcutRegistry.AddDefault(const AId, ACategory,
  ADisplayName, AScope, AKeyToken: string; ACommand: TNTizginShortcutCommand;
  AShift: TShiftState; ATerminalSafe: Boolean);
var
  Binding: TNTizginShortcutBinding;
begin
  Binding.Id := AId;
  Binding.Category := ACategory;
  Binding.DisplayName := ADisplayName;
  Binding.Scope := AScope;
  Binding.Command := ACommand;
  Binding.DefaultChord.KeyToken := AKeyToken;
  Binding.DefaultChord.Shift := NormalizeShift(AShift);
  Binding.CurrentChord := Binding.DefaultChord;
  Binding.TerminalSafe := ATerminalSafe;
  FBindings.Add(Binding);
end;

function TNTizginShortcutRegistry.GetCount: Integer;
begin
  Result := FBindings.Count;
end;

function TNTizginShortcutRegistry.GetBinding(
  AIndex: Integer): TNTizginShortcutBinding;
begin
  Result := FBindings[AIndex];
end;

class function TNTizginShortcutRegistry.NormalizeShift(
  const AShift: TShiftState): TShiftState;
begin
  Result := AShift * [ssShift, ssAlt, ssCtrl, ssCommand];
end;

class function TNTizginShortcutRegistry.IsModifierOnlyInput(AKey: Word;
  AKeyChar: WideChar): Boolean;
begin
  Result := (AKeyChar = #0) and
    (AKey in [$10, $11, $12, $5B, $5C]);
end;

function TNTizginShortcutRegistry.FindBinding(const AId: string;
  out AIndex: Integer): Boolean;
var
  I: Integer;
begin
  for I := 0 to FBindings.Count - 1 do
    if SameText(FBindings[I].Id, AId) then
    begin
      AIndex := I;
      Exit(True);
    end;
  AIndex := -1;
  Result := False;
end;

class function TNTizginShortcutRegistry.ScopeOverlaps(
  const ALeft, ARight: string): Boolean;
begin
  Result := SameText(ALeft, ARight) or SameText(ALeft, 'context') or
    SameText(ARight, 'context');
end;

function TNTizginShortcutRegistry.FindConflict(const AId: string;
  const AChord: TNTizginShortcutChord): Integer;
var
  SourceIndex, I: Integer;
begin
  Result := -1;
  if AChord.IsEmpty or not FindBinding(AId, SourceIndex) then Exit;
  for I := 0 to FBindings.Count - 1 do
    if (I <> SourceIndex) and
       ScopeOverlaps(FBindings[SourceIndex].Scope, FBindings[I].Scope) and
       FBindings[I].CurrentChord.Equals(AChord) then
      Exit(I);
end;

class function TNTizginShortcutRegistry.IsReserved(
  const AChord: TNTizginShortcutChord): Boolean;
begin
  Result := ((ssAlt in AChord.Shift) and
             SameText(AChord.KeyToken, 'F4')) or
            ((ssCommand in AChord.Shift) and
             SameText(AChord.KeyToken, 'Tab')) or
            ((ssCtrl in AChord.Shift) and (ssShift in AChord.Shift) and
             (SameText(AChord.KeyToken, 'KeyC') or
              SameText(AChord.KeyToken, 'KeyV')));
end;

function KeyTokenFromVirtualKey(AKey: Word): string;
begin
  if (AKey >= Ord('A')) and (AKey <= Ord('Z')) then
    Exit('Key' + Char(AKey));
  if (AKey >= Ord('0')) and (AKey <= Ord('9')) then
    Exit('Digit' + Char(AKey));
  case AKey of
    vkEscape: Result := 'Escape';
    vkReturn: Result := 'Enter';
    vkTab: Result := 'Tab';
    vkBack: Result := 'Backspace';
    vkDelete: Result := 'Delete';
    vkInsert: Result := 'Insert';
    vkLeft: Result := 'ArrowLeft';
    vkRight: Result := 'ArrowRight';
    vkUp: Result := 'ArrowUp';
    vkDown: Result := 'ArrowDown';
    vkHome: Result := 'Home';
    vkEnd: Result := 'End';
    vkPrior: Result := 'PageUp';
    vkNext: Result := 'PageDown';
    vkF1..vkF12: Result := 'F' + IntToStr(AKey - vkF1 + 1);
  else
    Result := '';
  end;
end;

function TNTizginShortcutRegistry.NormalizeInput(AKey: Word;
  AKeyChar: WideChar; AShift: TShiftState;
  out AChord: TNTizginShortcutChord): Boolean;
{$IF Defined(MSWINDOWS)}
var
  Mapped: SmallInt;
  Layout: HKL;
{$ENDIF}
begin
  AChord := TNTizginShortcutChord.Empty;
  AChord.Shift := NormalizeShift(AShift);
  AChord.KeyToken := KeyTokenFromVirtualKey(AKey);
{$IF Defined(MSWINDOWS)}
  if AChord.KeyToken = '' then
  begin
    Layout := GetKeyboardLayout(0);
    Mapped := VkKeyScanExW(WideChar(AKey), Layout);
    if Mapped = -1 then
      Mapped := VkKeyScanExW(AKeyChar, Layout);
    if Mapped <> -1 then
      AChord.KeyToken := KeyTokenFromVirtualKey(Byte(Mapped));
  end;
{$ENDIF}
  Result := AChord.KeyToken <> '';
end;

function TNTizginShortcutRegistry.Match(AKey: Word; AKeyChar: WideChar;
  AShift: TShiftState; out ACommand: TNTizginShortcutCommand;
  out ATerminalSafe: Boolean): Boolean;
var
  Chord: TNTizginShortcutChord;
  Binding: TNTizginShortcutBinding;
begin
  ACommand := mscNone;
  ATerminalSafe := False;
  if not NormalizeInput(AKey, AKeyChar, AShift, Chord) then Exit(False);
  for Binding in FBindings do
    if (Binding.Command <> mscNone) and
       Binding.CurrentChord.Equals(Chord) then
    begin
      ACommand := Binding.Command;
      ATerminalSafe := Binding.TerminalSafe;
      Exit(True);
    end;
  Result := False;
end;

function TNTizginShortcutRegistry.ApplyChord(const AId: string;
  const AChord: TNTizginShortcutChord; AReplaceConflict: Boolean;
  out AConflictId, AError: string): Boolean;
var
  Index, ConflictIndex: Integer;
  Binding, Conflict: TNTizginShortcutBinding;
begin
  Result := False;
  AConflictId := '';
  AError := '';
  if not FindBinding(AId, Index) then
  begin
    AError := 'Неизвестная команда';
    Exit;
  end;
  if not AChord.IsEmpty and IsReserved(AChord) then
  begin
    AError := 'Это сочетание зарезервировано системой или терминалом';
    Exit;
  end;
  ConflictIndex := FindConflict(AId, AChord);
  if ConflictIndex >= 0 then
  begin
    AConflictId := FBindings[ConflictIndex].Id;
    if not AReplaceConflict then Exit;
    Conflict := FBindings[ConflictIndex];
    Conflict.CurrentChord := TNTizginShortcutChord.Empty;
    FBindings[ConflictIndex] := Conflict;
  end;
  Binding := FBindings[Index];
  Binding.CurrentChord := AChord;
  FBindings[Index] := Binding;
  FChanged := True;
  Save;
  Result := True;
end;

function TNTizginShortcutRegistry.TryAssign(const AId: string;
  const AChord: TNTizginShortcutChord; out AConflictId,
  AError: string): Boolean;
begin
  Result := ApplyChord(AId, AChord, False, AConflictId, AError);
end;

function TNTizginShortcutRegistry.ReplaceConflict(const AId: string;
  const AChord: TNTizginShortcutChord; out AError: string): Boolean;
var
  ConflictId: string;
begin
  Result := ApplyChord(AId, AChord, True, ConflictId, AError);
end;

function TNTizginShortcutRegistry.Clear(const AId: string): Boolean;
var
  Conflict, Error: string;
begin
  Result := ApplyChord(AId, TNTizginShortcutChord.Empty, False,
    Conflict, Error);
end;

function TNTizginShortcutRegistry.Reset(const AId: string): Boolean;
var
  Index: Integer;
  Conflict, Error: string;
begin
  Result := FindBinding(AId, Index) and
    ApplyChord(AId, FBindings[Index].DefaultChord, True, Conflict, Error);
end;

procedure TNTizginShortcutRegistry.ResetAll;
var
  I: Integer;
  Binding: TNTizginShortcutBinding;
begin
  for I := 0 to FBindings.Count - 1 do
  begin
    Binding := FBindings[I];
    Binding.CurrentChord := Binding.DefaultChord;
    FBindings[I] := Binding;
  end;
  FChanged := True;
  Save;
end;

function TNTizginShortcutRegistry.DisplayText(
  const AChord: TNTizginShortcutChord): string;
var
  KeyText: string;
begin
  if AChord.IsEmpty then Exit('Не назначено');
  Result := '';
  if ssCtrl in AChord.Shift then Result := Result + 'Ctrl+';
  if ssCommand in AChord.Shift then Result := Result + 'Command+';
  if ssAlt in AChord.Shift then Result := Result + 'Alt+';
  if ssShift in AChord.Shift then Result := Result + 'Shift+';
  KeyText := AChord.KeyToken;
  if KeyText.StartsWith('Key') then Delete(KeyText, 1, 3)
  else if KeyText.StartsWith('Digit') then Delete(KeyText, 1, 5);
  Result := Result + KeyText;
end;

class function TNTizginShortcutRegistry.TryLegacyTextToChord(
  const AText: string; out AChord: TNTizginShortcutChord): Boolean;
var
  Parts: TArray<string>;
  Part, Token: string;
begin
  AChord := TNTizginShortcutChord.Empty;
  Parts := AText.Split(['+']);
  for Part in Parts do
  begin
    Token := Trim(Part);
    if SameText(Token, 'Ctrl') or SameText(Token, 'Control') then
      Include(AChord.Shift, ssCtrl)
    else if SameText(Token, 'Command') or SameText(Token, 'Cmd') then
      Include(AChord.Shift, ssCommand)
    else if SameText(Token, 'Alt') or SameText(Token, 'Option') then
      Include(AChord.Shift, ssAlt)
    else if SameText(Token, 'Shift') then
      Include(AChord.Shift, ssShift)
    else if Length(Token) = 1 then
      AChord.KeyToken := 'Key' + UpperCase(Token)
    else
      AChord.KeyToken := Token;
  end;
  AChord.Shift := NormalizeShift(AChord.Shift);
  Result := not AChord.IsEmpty;
end;

procedure TNTizginShortcutRegistry.Load;
var
  Text, Id, Shortcut, Token: string;
  Root, Obj: TJSONObject;
  Items, Modifiers: TJSONArray;
  Item, Modifier: TJSONValue;
  Index, Version, ItemCreateIndex, TerminalNewIndex: Integer;
  Chord, TerminalNewChord: TNTizginShortcutChord;
  Binding: TNTizginShortcutBinding;
  TerminalNewFound, Migrated: Boolean;
begin
  if (FFileName = '') or not TFile.Exists(FFileName) then Exit;
  TerminalNewFound := False;
  Migrated := False;
  try
    Text := TFile.ReadAllText(FFileName, TEncoding.UTF8);
    Root := TJSONObject.ParseJSONValue(Text) as TJSONObject;
    try
      if Root = nil then Exit;
      Version := Root.GetValue<Integer>('schemaVersion', 1);
      Items := Root.GetValue<TJSONArray>('bindings');
      if Items = nil then Exit;
      for Item in Items do
        if Item is TJSONObject then
        begin
          Obj := TJSONObject(Item);
          Id := Obj.GetValue<string>('id', '');
          if SameText(Id, 'terminal.new') then
            TerminalNewFound := True;
          if not FindBinding(Id, Index) then Continue;
          Chord := TNTizginShortcutChord.Empty;
          if Version >= 2 then
          begin
            Chord.KeyToken := Obj.GetValue<string>('key', '');
            Modifiers := Obj.GetValue<TJSONArray>('modifiers');
            if Modifiers <> nil then
              for Modifier in Modifiers do
              begin
                Token := Modifier.Value;
                if SameText(Token, 'Ctrl') then Include(Chord.Shift, ssCtrl)
                else if SameText(Token, 'Shift') then Include(Chord.Shift, ssShift)
                else if SameText(Token, 'Alt') then Include(Chord.Shift, ssAlt)
                else if SameText(Token, 'Command') then Include(Chord.Shift, ssCommand);
              end;
          end
          else
          begin
            Shortcut := Obj.GetValue<string>('shortcut', '');
            if (Shortcut <> '') and
               not TryLegacyTextToChord(Shortcut, Chord) then Continue;
          end;
          Binding := FBindings[Index];
          Binding.CurrentChord := Chord;
          FBindings[Index] := Binding;
        end;
    finally
      Root.Free;
    end;
    if not TerminalNewFound and
      FindBinding('terminal.new', TerminalNewIndex) and
      FindBinding('item.create', ItemCreateIndex) then
    begin
      TerminalNewChord := FBindings[TerminalNewIndex].CurrentChord;
      if FBindings[ItemCreateIndex].CurrentChord.Equals(TerminalNewChord) then
      begin
        Binding := FBindings[ItemCreateIndex];
        Binding.CurrentChord := TNTizginShortcutChord.Empty;
        FBindings[ItemCreateIndex] := Binding;
        Migrated := True;
      end;
    end;
    FChanged := Migrated;
    if Migrated then
      Save;
  except
    FChanged := False;
  end;
end;

procedure TNTizginShortcutRegistry.Save;
var
  Root, Obj: TJSONObject;
  Items, Modifiers: TJSONArray;
  Binding: TNTizginShortcutBinding;
begin
  if FFileName = '' then Exit;
  Root := TJSONObject.Create;
  try
    Root.AddPair('schemaVersion', TJSONNumber.Create(2));
    Items := TJSONArray.Create;
    Root.AddPair('bindings', Items);
    for Binding in FBindings do
    begin
      Obj := TJSONObject.Create;
      Obj.AddPair('id', Binding.Id);
      Obj.AddPair('key', Binding.CurrentChord.KeyToken);
      Modifiers := TJSONArray.Create;
      if ssCtrl in Binding.CurrentChord.Shift then Modifiers.Add('Ctrl');
      if ssShift in Binding.CurrentChord.Shift then Modifiers.Add('Shift');
      if ssAlt in Binding.CurrentChord.Shift then Modifiers.Add('Alt');
      if ssCommand in Binding.CurrentChord.Shift then Modifiers.Add('Command');
      Obj.AddPair('modifiers', Modifiers);
      Items.AddElement(Obj);
    end;
    ForceDirectories(TPath.GetDirectoryName(FFileName));
    TFile.WriteAllText(FFileName, Root.Format(2), TEncoding.UTF8);
    FChanged := False;
  finally
    Root.Free;
  end;
end;

end.
