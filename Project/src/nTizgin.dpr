program nTizgin;

uses
  System.SysUtils,
  {$IFDEF LINUX}
  NTizgin.Platform.GtkBackend in 'Platform\NTizgin.Platform.GtkBackend.pas',
  {$ENDIF}
  System.StartUpCopy,
  FMX.Forms,
  FMX.Dialogs,
  FMX.Filter.Effects,
  nbTextDocument in '..\..\..\nbDevopsCockpit\src\nbTextDocument.pas',
  nbCodeEditor in '..\..\..\nbDevopsCockpit\src\nbCodeEditor.pas',
  nbVectorButton in '..\..\..\nbDevopsCockpit\src\nbVectorButton.pas',
  NTizgin.App.Diagnostics in 'App\NTizgin.App.Diagnostics.pas',
  NTizgin.App.Startup in 'App\NTizgin.App.Startup.pas',
  NTizgin.App.Paths in 'App\NTizgin.App.Paths.pas',
  NTizgin.App.Settings in 'App\NTizgin.App.Settings.pas',
  NTizgin.App.Migration in 'App\NTizgin.App.Migration.pas',
  NTizgin.App.NetworkAvailability in 'App\NTizgin.App.NetworkAvailability.pas',
  NTizgin.Auth.Session in 'Auth\NTizgin.Auth.Session.pas',
  NTizgin.Database.Local in 'Database\NTizgin.Database.Local.pas',
  NTizgin.UserNavigation.Repository in 'Navigation\NTizgin.UserNavigation.Repository.pas',
  NTizgin.Broadcast.Coordinator in 'Broadcast\NTizgin.Broadcast.Coordinator.pas',
  NTizgin.Servers.Model in 'Servers\NTizgin.Servers.Model.pas',
  NTizgin.Servers.Search in 'Servers\NTizgin.Servers.Search.pas',
  NTizgin.Servers.Repository in 'Servers\NTizgin.Servers.Repository.pas',
  NTizgin.Scripts.Model in 'Scripts\NTizgin.Scripts.Model.pas',
  NTizgin.Scripts.CheckTypes in 'Scripts\NTizgin.Scripts.CheckTypes.pas',
  NTizgin.Scripts.VariableChecks in 'Scripts\NTizgin.Scripts.VariableChecks.pas',
  NTizgin.Scripts.ShellCheck in 'Scripts\NTizgin.Scripts.ShellCheck.pas',
  NTizgin.Scripts.RuleFiles in 'Scripts\NTizgin.Scripts.RuleFiles.pas',
  NTizgin.Scripts.Diagnostics in 'Scripts\NTizgin.Scripts.Diagnostics.pas',
  NTizgin.Scripts.CheckPanel in 'Scripts\NTizgin.Scripts.CheckPanel.pas',
  NTizgin.Scripts.ShellLaunch in 'Scripts\NTizgin.Scripts.ShellLaunch.pas',
  NTizgin.Scripts.Repository in 'Scripts\NTizgin.Scripts.Repository.pas',
  NTizgin.Scripts.RunModel in 'Scripts\NTizgin.Scripts.RunModel.pas',
  NTizgin.Scripts.RunRepository in 'Scripts\NTizgin.Scripts.RunRepository.pas',
  NTizgin.Scripts.Runner in 'Scripts\NTizgin.Scripts.Runner.pas',
  NTizgin.Formatter.Registry in 'Formatters\NTizgin.Formatter.Registry.pas',
  NTizgin.Formatter.CSV in 'Formatters\NTizgin.Formatter.CSV.pas',
  NTizgin.Formatter.SQL in 'Formatters\NTizgin.Formatter.SQL.pas',
  NTizgin.Formatter.JSON in 'Formatters\NTizgin.Formatter.JSON.pas',
  NTizgin.Formatter.Ini in 'Formatters\NTizgin.Formatter.Ini.pas',
  NTizgin.Scripts.Pane in 'Scripts\NTizgin.Scripts.Pane.pas' {NTizginScriptsPane: TFrame},
  NTizgin.SSHKeys.Service in 'Servers\NTizgin.SSHKeys.Service.pas',
  NTizgin.Platform.SSHKeyDialog in 'Platform\NTizgin.Platform.SSHKeyDialog.pas',
  NTizgin.SSHKeys.Repository in 'Servers\NTizgin.SSHKeys.Repository.pas',
  NTizgin.SFTP.Types in 'SFTP\NTizgin.SFTP.Types.pas',
  NTizgin.SFTP.TransferManager in 'SFTP\NTizgin.SFTP.TransferManager.pas',
  NTizgin.SFTP.Control in 'SFTP\NTizgin.SFTP.Control.pas',
  NTizgin.Terminal.Pane in 'Terminal\NTizgin.Terminal.Pane.pas',
  NTizgin.Terminal.ThemeCoordinator in 'Terminal\NTizgin.Terminal.ThemeCoordinator.pas',
  NTizgin.Terminal.ThemePaths in 'Terminal\NTizgin.Terminal.ThemePaths.pas',
  NTizgin.Platform.Fonts in 'Platform\NTizgin.Platform.Fonts.pas',
  NTizgin.Platform.SecretStore in 'Platform\NTizgin.Platform.SecretStore.pas',
  NTizgin.Platform.WindowPlacement in 'Platform\NTizgin.Platform.WindowPlacement.pas',
  {$IFDEF MSWINDOWS}
  NTizgin.Platform.Fonts.Windows in 'Platform\NTizgin.Platform.Fonts.Windows.pas',
  {$ENDIF }
  {$IFDEF LINUX}
  NTizgin.Platform.Fonts.Linux in 'Platform\NTizgin.Platform.Fonts.Linux.pas',
  {$ENDIF }
  {$IFDEF MACOS}
  NTizgin.Platform.Fonts.Mac in 'Platform\NTizgin.Platform.Fonts.Mac.pas',
  {$ENDIF }
  NTizgin.Terminal.ThemePanel in 'Terminal\NTizgin.Terminal.ThemePanel.pas' {NTizginTerminalThemePanel},
  NTizgin.Workspace.ContentFactory in 'Workspace\NTizgin.Workspace.ContentFactory.pas',
  NTizgin.Workspace.Serializer in 'Workspace\NTizgin.Workspace.Serializer.pas',
  NTizgin.Theme.Manager in 'Theme\NTizgin.Theme.Manager.pas',
  NTizgin.Servers.Pane in 'Servers\NTizgin.Servers.Pane.pas' {NTizginServersPane: TFrame},
  NTizgin.Settings.AppearancePane in 'Settings\NTizgin.Settings.AppearancePane.pas' {NTizginAppearancePane: TFrame},
  NTizgin.Servers.CatalogPane in 'Servers\NTizgin.Servers.CatalogPane.pas' {NTizginServerCatalogPane: TFrame},
  NTizgin.Servers.KeysPane in 'Servers\NTizgin.Servers.KeysPane.pas' {NTizginKeysPane: TFrame},
  NTizgin.Settings.PreferencesPane in 'Settings\NTizgin.Settings.PreferencesPane.pas' {NTizginPreferencesPane: TFrame},
  NTizgin.UI.AboutPane in 'UI\NTizgin.UI.AboutPane.pas' {NTizginAboutPane: TFrame},
  NTizgin.Settings.ShortcutsPane in 'Settings\NTizgin.Settings.ShortcutsPane.pas' {NTizginShortcutSettingsPane: TFrame},
  NTizgin.SFTP.Frame in 'SFTP\NTizgin.SFTP.Frame.pas' {NTizginSFTPFrame: TFrame},
  NTizgin.FileEditor.Frame in 'SFTP\NTizgin.FileEditor.Frame.pas' {NTizginFileEditorFrame: TFrame},
  NTizgin.FileEditor.Pane in 'SFTP\NTizgin.FileEditor.Pane.pas',
  uFmxStyleRecolor in 'Theme\uFmxStyleRecolor.pas',
  NTizgin.UI.Icons in 'UI\NTizgin.UI.Icons.pas',
  NTizgin.UI.Shortcuts in 'UI\NTizgin.UI.Shortcuts.pas',
  NTizgin.UI.DeferredAction in 'UI\NTizgin.UI.DeferredAction.pas',
  NTizgin.UI.About in 'UI\NTizgin.UI.About.pas',
  NTizgin.UI.Preferences in 'UI\NTizgin.UI.Preferences.pas',
  NTizgin.UI.WorkspaceNavigation in 'UI\NTizgin.UI.WorkspaceNavigation.pas',
  NTizgin.UI.MainForm in 'UI\NTizgin.UI.MainForm.pas' {NTizginMainForm},
  NTizgin.UI.TerminalWindow in 'UI\NTizgin.UI.TerminalWindow.pas' {NTizginTerminalWindow},
  NTizgin.Tools.Transport in 'Tools\NTizgin.Tools.Transport.pas',
  NTizgin.Tools.Rules in 'Tools\NTizgin.Tools.Rules.pas',
  NTizgin.Tools.RuleEditor in 'Tools\NTizgin.Tools.RuleEditor.pas' {NTizginRuleEditor: TFrame},
  NTizgin.Tools.Panel in 'Tools\NTizgin.Tools.Panel.pas' {NTizginToolsPanel: TFrame},
  NTizgin.Terminal.ScriptsPanel in 'Terminal\NTizgin.Terminal.ScriptsPanel.pas' {NTizginTerminalScriptsPanel: TFrame},
  nbCodeEditorFindBar in '..\..\..\nbDevopsCockpit\src\nbCodeEditorFindBar.pas' {nbCodeEditorFindBar: TFrame}
  ;

{$R *.res}

//  Unit1 in 'Unit1.pas' {nbCodeEditorFindBar: TFrame};

begin
  Application.Initialize;
  Application.ShowHint := True;
  StartDiagnostics;
  try
    try
      TNTizginApplication.Run;
    except
      on E: Exception do
      begin
        ReportStartupError(E);
        ShowMessage('Ошибка запуска: ' + E.Message);
      end;
    end;
  finally
    StopDiagnostics;
  end;
end.
