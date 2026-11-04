unit NTizgin.Auth.Session;

interface

uses
  System.SysUtils;

type

  TNTizginAuthSession = class
  private
    FAccessToken: string;
    FAccessExpiresAt: TDateTime;
    FSub: string;
    FUsername: string;
    FOffline: Boolean;

  public
    class function CreateOffline(const ASub, AUsername: string): TNTizginAuthSession;

    function IsAccessExpired: Boolean;

    property Sub: string read FSub;
    property Username: string read FUsername;
    property AccessToken: string read FAccessToken;
    property AccessExpiresAt: TDateTime read FAccessExpiresAt;
    property Offline: Boolean read FOffline;
  end;

implementation

uses
  System.DateUtils
  ;


class function TNTizginAuthSession.CreateOffline(const ASub,
  AUsername: string): TNTizginAuthSession;
begin
  Result := TNTizginAuthSession.Create;
  Result.FSub := ASub;
  Result.FUsername := AUsername;
  Result.FAccessToken := 'offline';
  Result.FAccessExpiresAt := Now + 8 / 24;
  Result.FOffline := True;
end;


function TNTizginAuthSession.IsAccessExpired: Boolean;
begin
  Result := (FAccessToken = '') or (Now >= FAccessExpiresAt);
end;


end.
