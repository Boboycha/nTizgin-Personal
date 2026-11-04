unit NTizgin.UI.Icons;

interface

type
  TNTizginIcon = (miNone, miServers,
    miKeys, miScripts, miSFTP,
    miSettings, miTerminal, miAdd, miEdit, miDelete, miSave, miCancel,
    miTheme, miClose);

function NTizginIconIndex(const AIcon: TNTizginIcon): Integer;
function NTizginIconGlyph(const AIcon: TNTizginIcon): string;

implementation

function NTizginIconIndex(const AIcon: TNTizginIcon): Integer;
begin
  case AIcon of
    miServers: Result := 0;
    miKeys: Result := 2;
    miScripts: Result := 3;
    miSFTP: Result := 4;
    miSettings: Result := 5;
    miTerminal: Result := 6;
    miAdd: Result := 7;
    miEdit: Result := 8;
    miDelete: Result := 9;
    miSave: Result := 10;
    miCancel: Result := 11;
    miTheme: Result := 12;
    miClose: Result := 13;
  else
    Result := -1;
  end;
end;

function NTizginIconGlyph(const AIcon: TNTizginIcon): string;
begin
  case AIcon of
    miServers: Result := 'server';
    miKeys: Result := 'key';
    miScripts: Result := 'script';
    miSFTP: Result := 'folder';
    miSettings: Result := 'settings';
    miTerminal: Result := 'terminal';
    miAdd: Result := 'add';
    miEdit: Result := 'edit';
    miDelete: Result := 'delete';
    miSave: Result := 'save';
    miCancel: Result := 'cancel';
    miTheme: Result := 'theme';
    miClose: Result := 'close';
  else
    Result := '';
  end;
end;

end.
