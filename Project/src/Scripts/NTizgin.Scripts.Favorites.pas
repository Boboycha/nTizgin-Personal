unit NTizgin.Scripts.Favorites;

interface

uses System.Classes;

function LoadScriptFavorites: TStringList;

implementation

uses System.IOUtils, System.SysUtils, NTizgin.App.Paths;

function LoadScriptFavorites: TStringList;
begin
  Result := TStringList.Create;
  Result.Sorted := True;
  Result.Duplicates := dupIgnore;
  var FileName := NTizginConfigFile('script-favorites.txt');
  if TFile.Exists(FileName) then
    try
      Result.LoadFromFile(FileName, TEncoding.UTF8);
    except
      on E: EInOutError do Result.Clear;
      on E: EStreamError do Result.Clear;
    end;
end;

end.
