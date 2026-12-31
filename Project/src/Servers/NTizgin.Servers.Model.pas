unit NTizgin.Servers.Model;

interface

uses
  System.SysUtils;

type
  TServerAuthType = (satPassword, satPublicKey);
  TTerminalFontStyle = (tfsRegular, tfsBold, tfsItalic, tfsBoldItalic);

  TLocalServer = record
    Id: Integer;
    GroupId: Integer;
    Name: string;
    Host: string;
    Port: Integer;
    Username: string;
    AuthType: TServerAuthType;
    Password: string;
    KeyId: Integer;
    Notes: string;
    LastConnected: TDateTime;
    ThemeFile: string;
    FontFamily: string;
    FontSize: Single;
    FontStyle: TTerminalFontStyle;
    function DisplayName: string;
  end;

  TLocalServerArray = TArray<TLocalServer>;

  TLocalServerGroup = record
    Id: Integer;
    ParentId: Integer;
    Name: string;
    SortOrder: Integer;
  end;

  TLocalServerGroupArray = TArray<TLocalServerGroup>;

  TLocalSSHKey = record
    Id: Integer;
    Name: string;
    KeyType: string;
    KeyData: string;
    KeyPub: string;
  end;

  TLocalSSHKeyInfo = record
    Id: Integer;
    Name: string;
    KeyType: string;
    KeyPub: string;
    ReferenceCount: Integer;
  end;

  TLocalSSHKeyInfoArray = TArray<TLocalSSHKeyInfo>;

  TFleetImportSummary = record
    KeysAdded: Integer;
    KeysReused: Integer;
    ServersAdded: Integer;
    ServersSkipped: Integer;
  end;

implementation

function TLocalServer.DisplayName: string;
begin
  Result := Trim(Name);
  if Result = '' then
    Result := Host;
end;

end.
