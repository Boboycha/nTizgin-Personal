unit NTizgin.SFTP.Types;

interface

type
  TNTizginSFTPMode = (smSingle, smDual);
  TNTizginSFTPServerSource = (sssLocal, sssRemote);
  TNTizginSFTPNavigationSource = (snsUser, snsTerminalSync, snsInitialOpen);

  TNTizginSFTPNavigationEvent = procedure(Sender: TObject;
    const APath: string; ASource: TNTizginSFTPNavigationSource) of object;
  TNTizginSFTPPathHistoryNeededEvent = procedure(Sender: TObject;
    const AKey: string; out AHistory: TArray<string>) of object;
  TNTizginSFTPPathHistoryChangedEvent = procedure(Sender: TObject;
    const AKey: string; const AHistory: TArray<string>) of object;

implementation

end.
