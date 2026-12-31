unit NTizgin.UI.AboutPane;

interface

uses
  System.Classes, System.SysUtils, System.Types, System.UITypes,
  FMX.Forms, FMX.Types, FMX.Controls, FMX.Layouts, FMX.StdCtrls,
  FMX.ActnList, NTizgin.App.Language;

type
  TNTizginAboutPane = class(TFrame)
    AboutPane: TLayout;
    ReportsButton: TButton;
    AboutContentLayout: TLayout;
    AboutTitleLabel: TLabel;
    AboutProductLabel: TLabel;
    AboutCurrentVersionCaptionLabel: TLabel;
    AboutCurrentVersionValueLabel: TLabel;
    AboutRemoteVersionCaptionLabel: TLabel;
    AboutRemoteVersionValueLabel: TLabel;
    AboutUpdateStatusLabel: TLabel;
    AboutDownloadProgress: TProgressBar;
    AboutReleaseSummaryLabel: TLabel;
    AboutCheckButton: TButton;
    AboutInstallButton: TButton;
    ActCheckUpdates: TAction;
    ActInstallUpdate: TAction;
    AboutRefreshTimer: TTimer;
    PaneActions: TActionList;
    procedure CheckUpdatesExecute(Sender: TObject);
    procedure InstallUpdateExecute(Sender: TObject);
  public
    OnRefresh: procedure of object;
    procedure RenderUpdate;
    procedure RefreshReportCaption;
    procedure ApplyLanguage;
  end;

implementation

{$R *.fmx}

uses
  NTizgin.Platform.Confirmation, NTizgin.App.Update, NTizgin.UI.About, NTizgin.App.Diagnostics;

procedure TNTizginAboutPane.RefreshReportCaption;
begin
  ReportsButton.Text := UiText('Отчёты об ошибках');
{$IF Defined(MACOS) and not Defined(IOS)}
  if HasPendingDiagnostics then ReportsButton.Text := '● ' + ReportsButton.Text;
{$ENDIF}
end;

procedure TNTizginAboutPane.ApplyLanguage;
begin
  RefreshReportCaption;
  if Assigned(AboutTitleLabel) and IsUiText(AboutTitleLabel.Text, 'О программе') then
    AboutTitleLabel.Text := UiText('О программе');
  if Assigned(AboutCurrentVersionCaptionLabel) and IsUiText(AboutCurrentVersionCaptionLabel.Text, 'Текущая версия') then
    AboutCurrentVersionCaptionLabel.Text := UiText('Текущая версия');
  if Assigned(AboutRemoteVersionCaptionLabel) and IsUiText(AboutRemoteVersionCaptionLabel.Text, 'Версия на сервере') then
    AboutRemoteVersionCaptionLabel.Text := UiText('Версия на сервере');
  if Assigned(AboutUpdateStatusLabel) and IsUiText(AboutUpdateStatusLabel.Text, 'Проверка ещё не выполнялась.') then
    AboutUpdateStatusLabel.Text := UiText('Проверка ещё не выполнялась.');
  if Assigned(ActCheckUpdates) and IsUiText(ActCheckUpdates.Text, 'Проверить обновления') then
    ActCheckUpdates.Text := UiText('Проверить обновления');
  if Assigned(ActInstallUpdate) and IsUiText(ActInstallUpdate.Text, 'Скачать и установить') then
    ActInstallUpdate.Text := UiText('Скачать и установить');
end;

procedure TNTizginAboutPane.CheckUpdatesExecute(Sender: TObject);
begin
  TNTizginUpdateMonitor.CheckAsync('about_manual');
  AboutRefreshTimer.Enabled := True;
  if Assigned(OnRefresh) then OnRefresh else RenderUpdate;
end;

procedure TNTizginAboutPane.InstallUpdateExecute(Sender: TObject);
begin
{$IF Defined(MACOS) and Defined(CPUARM64) and not Defined(IOS)}
  TNTizginUpdateMonitor.TraceConfirmation('requested');
{$ENDIF}
  var Confirmed := ConfirmNTizginAction(
    'Скачать обновление, закрыть nTizgin и установить новую версию?');
{$IF Defined(MACOS) and Defined(CPUARM64) and not Defined(IOS)}
  if Confirmed then TNTizginUpdateMonitor.TraceConfirmation('accepted')
  else TNTizginUpdateMonitor.TraceConfirmation('cancelled');
{$ENDIF}
  if not Confirmed then Exit;
  TNTizginUpdateMonitor.InstallAsync;
  if Assigned(OnRefresh) then OnRefresh else RenderUpdate;
  AboutRefreshTimer.Enabled := True;
end;

procedure TNTizginAboutPane.RenderUpdate;
begin
  var State := TNTizginUpdateMonitor.Snapshot;
  var View := AboutUpdateView(State, TThread.GetTickCount64);
  AboutCurrentVersionValueLabel.Text := NTIZGIN_APP_VERSION;
  AboutRemoteVersionValueLabel.Text := View.RemoteVersion;
  AboutReleaseSummaryLabel.Text := View.Summary;
  AboutReleaseSummaryLabel.Visible := View.ShowSummary;
  AboutDownloadProgress.Visible := View.ShowProgress;
  AboutDownloadProgress.Value := View.Progress;
  AboutUpdateStatusLabel.Text := View.StatusText;
  AboutInstallButton.Visible := View.CanInstall;
  ActInstallUpdate.Enabled := View.CanInstall;
  ActCheckUpdates.Enabled := View.CanCheck;
  AboutRefreshTimer.Enabled := View.Refresh;
end;

end.
