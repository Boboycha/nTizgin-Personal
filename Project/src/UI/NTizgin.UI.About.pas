unit NTizgin.UI.About;

interface

uses NTizgin.App.Update;

type
  TAboutUpdateView = record
    RemoteVersion, Summary, StatusText: string;
    Progress: Single;
    CanInstall, CanCheck, Refresh, ShowProgress, ShowSummary: Boolean;
  end;

function AboutUpdateView(const State: TNTizginUpdateSnapshot; Tick: UInt64): TAboutUpdateView;

implementation

uses System.SysUtils, NTizgin.App.Language;

function AboutUpdateView(const State: TNTizginUpdateSnapshot; Tick: UInt64): TAboutUpdateView;
begin
  Result := Default(TAboutUpdateView);
  if State.RemoteVersion <> '' then
    Result.RemoteVersion := State.RemoteVersion
  else
    Result.RemoteVersion := '-';
  Result.Summary := State.Summary;
  Result.ShowSummary := State.Summary <> '';

  Result.ShowProgress := (State.Status = nusDownloading) and
    (State.TotalBytes > 0);
  case State.Status of
    nusIdle:
      Result.StatusText := UiText('Проверка ещё не выполнялась.');
    nusChecking:
      Result.StatusText := UiText('Проверяем обновления...');
    nusUpToDate:
      Result.StatusText := UiText('Установлена актуальная версия.');
    nusUpdateAvailable:
      if State.ArtifactPresent then
        Result.StatusText := UiText('Доступно обновление.')
      else
        Result.StatusText :=
          'Доступна новая версия, пакет ещё не опубликован.';
    nusDownloading:
      begin
        if State.TotalBytes > 0 then
          Result.Progress := 100.0 * State.DownloadedBytes / State.TotalBytes
        else
          Result.Progress := 0;
        if State.MacPreparationStarted <> 0 then
          Result.StatusText := Format('Подготовка обновления macOS · %d с',
            [(Tick - State.MacPreparationStarted) div 1000])
        else if State.Verifying then
          Result.StatusText := 'Загрузка завершена. Проверяем пакет…'
        else if State.TotalBytes > 0 then
          Result.StatusText := Format('Скачиваем обновление · %d%% · %.1f из %.1f МБ',
            [State.DownloadedBytes * 100 div State.TotalBytes,
             State.DownloadedBytes / 1000000, State.TotalBytes / 1000000])
        else
          Result.StatusText := 'Подключаемся к серверу обновлений…';
      end;
    nusInstalling:
      if State.WaitingForDialog then
        Result.StatusText := 'Закройте диалоговое окно, чтобы продолжить обновление.'
      else Result.StatusText :=
        'Обновление подготовлено. nTizgin будет перезапущен.';
    nusFailed:
      if State.ErrorText <> '' then
        Result.StatusText := 'Ошибка обновления: ' + State.ErrorText
      else
        Result.StatusText :=
          'Не удалось проверить обновления. Работа приложения не затронута.';
    nusDisabled:
      Result.StatusText := 'Проверка обновлений отключена.';
  end;
  Result.CanInstall := (State.Status = nusUpdateAvailable) and
    State.ArtifactPresent;
  Result.CanCheck := not (State.Status in [nusChecking, nusDownloading, nusInstalling]);
  Result.Refresh := State.Status in
    [nusChecking, nusDownloading, nusInstalling];
end;

end.
