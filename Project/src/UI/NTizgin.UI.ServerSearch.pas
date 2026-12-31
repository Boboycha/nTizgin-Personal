unit NTizgin.UI.ServerSearch;

interface

uses FMX.ComboEdit;

procedure ConfigureServerSearch(Edit: TComboEdit);

implementation

uses FMX.ComboEdit.Style, FMX.Presentation.Style, FMX.Presentation.Factory;

const
  ServerSearchPresentation = 'ntizgin-server-search';

type
  TServerSearchStyle = class(TStyledComboEdit)
  public
    class procedure Choose(Sender: TObject; var Name: string);
  protected
    procedure StartAutocompletion(const ACandidate: string); override;
  end;

class procedure TServerSearchStyle.Choose(Sender: TObject; var Name: string);
begin
  Name := ServerSearchPresentation;
end;

procedure ConfigureServerSearch(Edit: TComboEdit);
begin
  Edit.OnPresentationNameChoosing := TServerSearchStyle.Choose;
  Edit.LoadPresentation;
end;

procedure TServerSearchStyle.StartAutocompletion(const ACandidate: string);
begin
  // History is selected explicitly via the dropdown or arrow keys.
  StopAutocompletion;
end;

initialization
  TPresentationProxyFactory.Current.Register(ServerSearchPresentation,
    TStyledPresentationProxy<TServerSearchStyle>);
finalization
  TPresentationProxyFactory.Current.Unregister(ServerSearchPresentation,
    TStyledPresentationProxy<TServerSearchStyle>);
end.
