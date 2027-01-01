unit Bat.DesignerModalresult1191;

{ delphi_designer: un subrango Low(T)..High(T) es de la base de T (1.19.1; Hermes,
  15-oct-2026, informe 002938).

  TModalResult = Low(Integer)..High(Integer) (System.UITypes). El generador de tablas
  solo tomaba por entero un subrango cuyo limite bajo empezase por un numero (TColor,
  TCursor): este quedaba sin base y set y lint dejaban pasar cualquier cosa. Medido
  contra 1bdb4d7: `set ModalResult=mrOK` se escribia, lint decia CLEAN, y el cargador
  real lo rechazaba (preview: ignored "Invalid property value" + DSGN-114, el form no
  abre). El IDE escribe el numero.

    M1 set ModalResult=mrOK: negado (DSGN-093: un numero entero), nada escrito
    M2 set ModalResult=1: escrito, y el preview no lo ignora
    M3 lint de un form con "ModalResult = mrOK" escrito a mano: no CLEAN, lo nombra
    M4 control: Color=clRed (TColor, subrango con constantes registradas) sigue valiendo

  Y el mismo hueco con una constante con nombre en el limite (V17 de la 1.23):
  THelpContext = -MaxInt..MaxInt (System.Classes), el HelpContext de todos los
  controles, quedaba sin base y set escribia cualquier cosa. Rojo contra r1222bi: H1
  (H3 es el control: lint ya preguntaba al lector de forms del IDE, que lo niega).

    H1 set HelpContext=abc: negado como entero (DSGN-093), nada escrito
    H2 set HelpContext=7: escrito
    H3 control: lint de un form con "HelpContext = abc" escrito a mano: no CLEAN, lo nombra

  De tests\python\test_designer_modalresult_1191.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TDesignerModalresult1191 = class(TPrueba)
  strict private
    function D(const Kw: array of const): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TDesignerModalresult1191.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TDesignerModalresult1191.D(const Kw: array of const): string;
begin
  Result := Llama('delphi_designer', Kw, 300);
end;

procedure TDesignerModalresult1191.Mide;
begin
  Arranca([], 300);
  var Listas := Tablas(Srv);
  Check('fixture: las tablas del disenador estan listas', Todos(Listas, TablaLista), Copy(Junta(Listas), 1, 300));
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'Modal', 'dir', Jaula]);
  var DFM := Jaula + '\UMain.dfm';
  D(['command', 'insert', 'path', DFM, 'classname', 'TButton', 'component', 'BtnOk']);
  var P := TJson.De(D(['command', 'prop', 'classname', 'TButton', 'prop', 'ModalResult']));
  Check('M0 prop ModalResult dice que toma un numero, sin tener que probar', P['takes'].Trae('whole number'),
    Copy(P.Txt, 1, 300));
  P := TJson.De(D(['command', 'prop', 'classname', 'TButton', 'prop', 'Cursor']));
  Check('M0 control: Cursor sigue dando sus constantes', P['takes'].Trae('crDefault'), Copy(P.Txt, 1, 300));
  var Antes := TalCual(DFM);
  var R := D(['command', 'set', 'path', DFM, 'component', 'BtnOk', 'prop', 'ModalResult', 'value', 'mrOK']);
  Check('M1 set ModalResult=mrOK: negado como entero (DSGN-093) y nada escrito', Rechazado(R) and
    Es(R, SR_DESIGNER_SET_TIPO_FMT) and (TalCual(DFM) = Antes), Copy(R, 1, 300));
  R := D(['command', 'set', 'path', DFM, 'component', 'BtnOk', 'prop', 'ModalResult', 'value', '1']);
  var Pv := D(['command', 'preview', 'path', DFM, 'maxwidth', 200]);
  // (revisor de baterias, 18-oct-2026) sin "ignored" no se miraba el preview: uno que fallaba (el form no carga, el
  // renderizador) pasaba
  Check('M2 set ModalResult=1: escrito, y el preview no lo ignora', not Fallo(R) and
    TalCual(DFM).Contains('ModalResult = 1') and not Fallo(Pv) and
    not (TJson.De(Pv)['ignored'].Txt).Contains('ModalResult'), Dice([Copy(R, 1, 200), Copy(Pv, 1, 300)]));
  Llama('delphi_edit', ['path', DFM, 'old', 'ModalResult = 1', 'new', 'ModalResult = mrOK']);
  R := D(['command', 'lint', 'path', DFM]);
  Check('M3 lint con "ModalResult = mrOK" escrito a mano: no CLEAN, y lo nombra', not Es(R, SN_DESIGNER_LINT_OK_FMT) and
    R.Contains('ModalResult'), Copy(R, 1, 400));
  Llama('delphi_edit', ['path', DFM, 'old', 'ModalResult = mrOK', 'new', 'ModalResult = 1']);
  R := D(['command', 'set', 'path', DFM, 'component', 'FormMain', 'prop', 'Color', 'value', 'clRed']);
  Check('M4 control: Color=clRed (TColor con sus constantes) sigue valiendo', not Fallo(R) and
    TalCual(DFM).Contains('Color = clRed'), Copy(R, 1, 300));
  Antes := TalCual(DFM);
  R := D(['command', 'set', 'path', DFM, 'component', 'BtnOk', 'prop', 'HelpContext', 'value', 'abc']);
  Check('H1 set HelpContext=abc: negado como entero (DSGN-093) y nada escrito', Rechazado(R) and
    Es(R, SR_DESIGNER_SET_TIPO_FMT) and (TalCual(DFM) = Antes), Copy(R, 1, 300));
  R := D(['command', 'set', 'path', DFM, 'component', 'BtnOk', 'prop', 'HelpContext', 'value', '7']);
  Check('H2 set HelpContext=7: escrito', not Fallo(R) and TalCual(DFM).Contains('HelpContext = 7'), Copy(R, 1, 300));
  Llama('delphi_edit', ['path', DFM, 'old', 'HelpContext = 7', 'new', 'HelpContext = abc']);
  R := D(['command', 'lint', 'path', DFM]);
  Check('H3 control: lint con "HelpContext = abc" escrito a mano: no CLEAN, y lo nombra',
    not Es(R, SN_DESIGNER_LINT_OK_FMT) and R.Contains('HelpContext'), Copy(R, 1, 400));
end;

initialization
  Apunta('designer_modalresult_1191', 'designer ModalResult 1.19.1', TDesignerModalresult1191);

end.
