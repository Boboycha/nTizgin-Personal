unit NTizgin.UI.BrowserHistory;

interface

uses System.Classes, System.UITypes, FMX.Types, FMX.Layouts, FMX.StdCtrls,
  FMX.Edit, FMX.ListBox, FireDAC.Comp.Client;

type
  TBrowserHistory = class(TLayout)
  private
    FDB: TFDConnection;
    FUser: string;
    FSearch: TEdit;
    FList: TListBox;
    FClear: TButton;
    FConfirm: Boolean;
    procedure Refresh(Sender: TObject);
    procedure Remove(Sender: TObject);
    procedure OpenItem(Sender: TObject);
    procedure SearchKey(Sender: TObject; var Key: Word; var KeyChar: Char; Shift: TShiftState);
  public
    OnOpen: TNotifyEvent;
    SelectedURL: string;
    constructor Create(AOwner: TComponent); override;
    procedure Connect(DB: TFDConnection; const User: string);
    function Suggestions(const Filter: string): TArray<string>;
    procedure Visit(const URL: string);
    procedure Toggle(Sender: TObject);
  end;

implementation

uses System.Math, System.SysUtils, System.StrUtils, FireDAC.Stan.Param, NTizgin.App.Language;

constructor TBrowserHistory.Create(AOwner: TComponent);
  function Button(const Title: string; Handler: TNotifyEvent): TButton;
  begin
    Result := TButton.Create(Self);
    Result.Parent := Self;
    Result.Align := TAlignLayout.Bottom;
    Result.Height := 28;
    Result.Text := UiText(Title);
    Result.OnClick := Handler;
  end;
begin
  inherited;
  Visible := False;
  Align := TAlignLayout.Left;
  Width := 320;
  FSearch := TEdit.Create(Self);
  FSearch.Parent := Self;
  FSearch.Align := TAlignLayout.Top;
  FSearch.TextPrompt := UiText('Поиск в истории');
  FSearch.OnChangeTracking := Refresh;
  FSearch.OnKeyDown := SearchKey;
  FClear := Button('Очистить историю',Remove);
  Button('Удалить',Remove);
  Button('Открыть',OpenItem);
  FList := TListBox.Create(Self);
  FList.Parent := Self;
  FList.Align := TAlignLayout.Client;
  FList.OnDblClick := OpenItem;
  FList.OnKeyDown := SearchKey;
end;

procedure TBrowserHistory.Connect(DB: TFDConnection; const User: string);
begin
  if (DB=nil) or (User='') then Exit;
  DB.ExecSQL('CREATE TABLE IF NOT EXISTS browser_history ('+
    'id INTEGER PRIMARY KEY AUTOINCREMENT, owner TEXT NOT NULL, url TEXT NOT NULL, '+
    'visited TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP)');
  DB.ExecSQL('CREATE INDEX IF NOT EXISTS browser_history_owner ON browser_history(owner,id)');
  FUser := User;
  FDB := DB;
end;

procedure TBrowserHistory.Visit(const URL: string);
begin
  if (FDB=nil) or not (URL.StartsWith('https://',True) or URL.StartsWith('http://',True)) then Exit;
  var Clean := URL.Split(['?','#'])[0];
  var Authority := Clean.Substring(Clean.IndexOf('://')+3).Split(['/'])[0];
  if (Authority='') or Authority.Contains('@') or Clean.Contains('\') or (Clean.Length>4096) then Exit;
  FDB.ExecSQL('INSERT INTO browser_history(owner,url) SELECT ?,? WHERE NOT EXISTS '+
    '(SELECT 1 FROM (SELECT url FROM browser_history WHERE owner=? ORDER BY id DESC LIMIT 1) WHERE url=?)',
    [FUser,Clean,FUser,Clean]);
  FDB.ExecSQL('DELETE FROM browser_history WHERE owner=? AND id <= '+
    '(SELECT id FROM browser_history WHERE owner=? ORDER BY id DESC LIMIT 1 OFFSET 1000)',[FUser,FUser]);
  if Visible then Refresh(nil);
end;

function TBrowserHistory.Suggestions(const Filter: string): TArray<string>;
const
  MaxItems = 8;
begin
  Result := nil;
  if FDB=nil then Exit;
  var Q := TFDQuery.Create(nil);
  try
    Q.Connection := FDB;
    Q.SQL.Text := 'SELECT url FROM browser_history WHERE owner=:owner '+
      'GROUP BY url ORDER BY MAX(id) DESC';
    Q.ParamByName('owner').AsWideString := FUser;
    Q.Open;
    var Search := Filter.Trim;
    while not Q.Eof do
    begin
      var URL := Q.Fields[0].AsWideString;
      if (Search='') or ContainsText(URL,Search) then
      begin
        Result := Result + [URL];
        if Length(Result)=MaxItems then Break;
      end;
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TBrowserHistory.Refresh(Sender: TObject);
begin
  FConfirm := False;
  FClear.Text := UiText('Очистить историю');
  if FDB=nil then Exit;
  var Q := TFDQuery.Create(nil);
  FList.BeginUpdate;
  try
    FList.Clear;
    Q.Connection := FDB;
    Q.SQL.Text := 'SELECT id,url,datetime(visited,''localtime'') AS stamp FROM browser_history '+
      'WHERE owner=:owner ORDER BY id DESC';
    Q.ParamByName('owner').AsWideString := FUser;
    Q.Open;
    while not Q.Eof do
    begin
      var URL := Q.Fields[1].AsWideString;
      var Stamp := Q.Fields[2].AsString;
      if (FSearch.Text.Trim='') or ContainsText(Stamp+' '+URL,FSearch.Text.Trim) then
      begin
        var Row := TListBoxItem.Create(FList);
        Row.Text := Stamp+'  '+URL;
        Row.TagString := URL;
        Row.Tag := Q.Fields[0].AsLargeInt;
        Row.Hint := URL;
        Row.ShowHint := True;
        Row.Parent := FList;
      end;
      Q.Next;
    end;
    if FList.Count>0 then FList.ItemIndex := 0;
  finally
    FList.EndUpdate;
    Q.Free;
  end;
end;

procedure TBrowserHistory.Remove(Sender: TObject);
begin
  if FDB=nil then Exit;
  if Sender=FClear then
  begin
    if not FConfirm then
    begin
      FConfirm := True;
      FClear.Text := UiText('Подтвердить очистку');
      Exit;
    end;
    FDB.ExecSQL('DELETE FROM browser_history WHERE owner=?',[FUser]);
  end
  else if FList.Selected<>nil then
    FDB.ExecSQL('DELETE FROM browser_history WHERE owner=? AND id=?',[FUser,FList.Selected.Tag]);
  Refresh(nil);
end;

procedure TBrowserHistory.OpenItem(Sender: TObject);
begin
  if FList.Selected=nil then Exit;
  SelectedURL := FList.Selected.TagString;
  Visible := False;
  if Assigned(OnOpen) then OnOpen(Self);
end;

procedure TBrowserHistory.SearchKey(Sender: TObject; var Key: Word; var KeyChar: Char; Shift: TShiftState);
begin
  case Key of
    vkReturn: OpenItem(Sender);
    vkEscape: Visible := False;
    vkDelete: if Sender=FList then Remove(Sender) else Exit;
  else Exit;
  end;
  Key := 0;
  KeyChar := #0;
end;

procedure TBrowserHistory.Toggle(Sender: TObject);
begin
  if Visible then begin Visible := False; Exit end;
  if ParentControl<>nil then Width := System.Math.Min(360,ParentControl.Width*0.72);
  Refresh(nil);
  Visible := True;
  if FSearch.CanFocus then FSearch.SetFocus;
end;

end.
