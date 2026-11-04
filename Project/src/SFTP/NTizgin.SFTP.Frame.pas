unit NTizgin.SFTP.Frame;

interface

uses
  System.Classes, FMX.Types, FMX.Controls, FMX.Forms, FMX.Layouts,
  FMX.StdCtrls, FMX.ListBox, nbFilePane, FMX.Controls.Presentation,
  nbDocking.Types, nbDocking.PaneHost;

type
  TNTizginSFTPFrame = class(TFrame)
    TransferLabel: TLabel;
    ProgressBar: TProgressBar;
    CancelButton: TButton;
    StatusLabel: TLabel;
    FilePanelsHost: TnbDockingPaneHost;
    LeftLayout: TnbDockingPaneContent;
    LeftSelector: TComboBox;
    LeftPane: TnbFilePane;
    RightLayout: TnbDockingPaneContent;
    RightSelector: TComboBox;
    RightPane: TnbFilePane;
    LocalPaneButton: TSpeedButton;
  end;

implementation

{$R *.fmx}

end.
