unit NTizgin.Scripts.CheckTypes;

interface

uses System.Generics.Collections;

type
  TScriptIssueLevel = (siError, siWarning, siInfo);
  TScriptIssue = record
    Level: TScriptIssueLevel;
    Line, Column: Integer;
    Code, MessageText: string;
    class function Create(ALevel: TScriptIssueLevel; ALine, AColumn: Integer;
      const ACode, AMessage: string): TScriptIssue; static;
  end;
  TScriptIssues = TList<TScriptIssue>;

implementation

class function TScriptIssue.Create(ALevel: TScriptIssueLevel; ALine, AColumn: Integer;
  const ACode, AMessage: string): TScriptIssue;
begin
  Result.Level := ALevel;
  Result.Line := ALine;
  Result.Column := AColumn;
  Result.Code := ACode;
  Result.MessageText := AMessage;
end;

end.
