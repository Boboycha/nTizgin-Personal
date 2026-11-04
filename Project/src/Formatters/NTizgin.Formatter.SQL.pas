unit NTizgin.Formatter.SQL;

(* Форматтер SQL: токенизация с расстановкой переносов перед
   основными клаузами. Строки '...', идентификаторы "..." и `...`,
   комментарии -- и /* .. */ и регистр текста не изменяются. *)

interface

(* Регистрация вызывается явно из NTizgin.Formatter.Registry.pas, а не из
   initialization этого юнита: юнит нигде не референсится напрямую (только
   через строковый language id), и cross-platform smart-linker (в
   частности на Linux) может посчитать его неиспользуемым и выбросить из
   сборки вместе с регистрацией. *)
procedure RegisterSqlFormatter;

implementation

uses
  System.SysUtils, System.Character, System.Generics.Collections,
  NTizgin.Formatter.Registry;

type
  TSqlTokenKind = (tkWord, tkString, tkComment, tkSymbol);

  TSqlToken = record
    Kind: TSqlTokenKind;
    Text: string;
  end;

(* Разбивает SQL на токены, сохраняя строки '...', идентификаторы
   "..." и `...`, комментарии -- и /* */ как единые фрагменты *)
function TokenizeSql(const AText: string): TArray<TSqlToken>;
var
  List: TList<TSqlToken>;
  I, Start, Len: Integer;

  procedure Add(AKind: TSqlTokenKind; const S: string);
  var
    Token: TSqlToken;
  begin
    Token.Kind := AKind;
    Token.Text := S;
    List.Add(Token);
  end;

begin
  List := TList<TSqlToken>.Create;
  try
    Len := Length(AText);
    I := 1;
    while I <= Len do
    begin
      if AText[I].IsWhiteSpace then
      begin
        Inc(I);
        Continue;
      end;
      Start := I;
      if AText[I] = '''' then
      begin
        Inc(I);
        while I <= Len do
        begin
          if AText[I] = '''' then
          begin
            (* '' внутри строки — экранированная кавычка *)
            if (I < Len) and (AText[I + 1] = '''') then
              Inc(I, 2)
            else
            begin
              Inc(I);
              Break;
            end;
          end
          else
            Inc(I);
        end;
        Add(tkString, Copy(AText, Start, I - Start));
      end
      else if (AText[I] = '"') or (AText[I] = '`') then
      begin
        var Quote := AText[I];
        Inc(I);
        while (I <= Len) and (AText[I] <> Quote) do
          Inc(I);
        if I <= Len then
          Inc(I);
        Add(tkString, Copy(AText, Start, I - Start));
      end
      else if (AText[I] = '-') and (I < Len) and (AText[I + 1] = '-') then
      begin
        while (I <= Len) and (AText[I] <> #10) and (AText[I] <> #13) do
          Inc(I);
        Add(tkComment, Copy(AText, Start, I - Start));
      end
      else if (AText[I] = '/') and (I < Len) and (AText[I + 1] = '*') then
      begin
        Inc(I, 2);
        while (I < Len) and not ((AText[I] = '*') and (AText[I + 1] = '/')) do
          Inc(I);
        if I < Len then
          Inc(I, 2)
        else
          I := Len + 1;
        Add(tkComment, Copy(AText, Start, I - Start));
      end
      else if AText[I].IsLetterOrDigit or (AText[I] = '_') then
      begin
        while (I <= Len) and
          (AText[I].IsLetterOrDigit or (AText[I] = '_') or (AText[I] = '.')) do
          Inc(I);
        Add(tkWord, Copy(AText, Start, I - Start));
      end
      else
      begin
        Add(tkSymbol, AText[I]);
        Inc(I);
      end;
    end;
    Result := List.ToArray;
  finally
    List.Free;
  end;
end;

function FormatSql(const AText: string;
  out AFormatted, AError: string): Boolean;
const
  (* Клаузы, начинающие новую строку без дополнительного отступа *)
  MajorKeywords: array[0..14] of string = (
    'select', 'from', 'where', 'group', 'having', 'order', 'limit',
    'offset', 'union', 'values', 'set', 'insert', 'update', 'delete',
    'returning');
  (* Клаузы, начинающие новую строку с дополнительным отступом *)
  MinorKeywords: array[0..2] of string = ('and', 'or', 'on');
  (* Модификаторы JOIN; сами по себе (LEFT(...) как функция) строку не рвут *)
  JoinModifiers: array[0..5] of string = (
    'left', 'right', 'inner', 'outer', 'cross', 'full');
var
  Tokens: TArray<TSqlToken>;
  Builder: TStringBuilder;
  I, Depth: Integer;
  AtLineStart: Boolean;

  function IsIn(const AWord: string; const AList: array of string): Boolean;
  var
    S: string;
  begin
    for S in AList do
      if SameText(AWord, S) then
        Exit(True);
    Result := False;
  end;

  procedure NewLine(AExtraIndent: Integer);
  begin
    if Builder.Length = 0 then
      Exit;
    Builder.Append(#10);
    Builder.Append(StringOfChar(' ', (Depth + AExtraIndent) * 2));
    AtLineStart := True;
  end;

  procedure AppendToken(const S: string);
  begin
    if not AtLineStart and (Builder.Length > 0) then
    begin
      var Last := Builder.Chars[Builder.Length - 1];
      (* Пробел не нужен после открывающей скобки и перед , ) ; *)
      if not CharInSet(Last, ['(']) and
        not ((Length(S) = 1) and CharInSet(S[1], [',', ')', ';'])) then
        Builder.Append(' ');
    end;
    Builder.Append(S);
    AtLineStart := False;
  end;

begin
  Tokens := TokenizeSql(AText);
  Result := Length(Tokens) > 0;
  if not Result then
  begin
    AError := 'Не удалось разобрать SQL.';
    Exit;
  end;
  Builder := TStringBuilder.Create;
  try
    Depth := 0;
    AtLineStart := True;
    for I := 0 to High(Tokens) do
      case Tokens[I].Kind of
        tkComment:
          begin
            NewLine(0);
            Builder.Append(Tokens[I].Text);
            AtLineStart := False;
          end;
        tkSymbol:
          begin
            if Tokens[I].Text = '(' then
            begin
              AppendToken('(');
              Inc(Depth);
            end
            else if Tokens[I].Text = ')' then
            begin
              if Depth > 0 then
                Dec(Depth);
              AppendToken(')');
            end
            else
              AppendToken(Tokens[I].Text);
          end;
        tkWord:
          begin
            if IsIn(Tokens[I].Text, MajorKeywords) then
              NewLine(0)
            else if IsIn(Tokens[I].Text, MinorKeywords) then
              NewLine(1)
            else if SameText(Tokens[I].Text, 'join') and
              ((I = 0) or not IsIn(Tokens[I - 1].Text, JoinModifiers)) then
              NewLine(0)
            else if IsIn(Tokens[I].Text, JoinModifiers) and
              ((I = 0) or not IsIn(Tokens[I - 1].Text, JoinModifiers)) and
              (I < High(Tokens)) and (Tokens[I + 1].Kind = tkWord) and
              (SameText(Tokens[I + 1].Text, 'join') or
                IsIn(Tokens[I + 1].Text, JoinModifiers)) then
              NewLine(0);
            AppendToken(Tokens[I].Text);
          end;
      else
        AppendToken(Tokens[I].Text);
      end;
    AFormatted := Builder.ToString;
  finally
    Builder.Free;
  end;
end;

procedure RegisterSqlFormatter;
begin
  RegisterFormatter(['sql'], FormatSql);
end;

end.
