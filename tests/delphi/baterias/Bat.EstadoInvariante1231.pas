unit Bat.EstadoInvariante1231;

{ 1.23.1 (V121) - the state= of delphi_designer preview reads a number as a
  form writes it, whatever the machine's locale. The helper applied it with
  SetPropValue, which converts the text through a Variant with the USER's
  locale: on a Spanish Windows (decimal comma) Position.X=10.5 was 105, and
  100.5 put the control outside the capture (CAPT-007). Measured on 28-oct-2026
  against the build of V150 (5931938), es-ES. The reader is
  Lsp.DesignerForma.LeeFlotanteDeForm, the inverse of FlotanteDeForm (the RTL's
  form parser: decimal point always, the s/c/d suffix, the sign in front).

    E1 state=Rect1.Position.X=100.5 on an FMX form: the rectangle is drawn at
       x=100 (componentRect), not at 1005
    E2 a negative one, Position.Y=-0.5 with the rectangle at y=10: drawn at y 0
       or -1, not at -5
    E3 control: an integer, Position.X=30, at 30
    E4 (V173k) Opacity=0,5 - a number the form parser does not read (a comma):
       refused (RENDER-024), not drawn through the user's locale; designer set
       refuses the same value (DSGN-092). RED against 1d746fd on es-ES

  E1 and E2 are RED against the build before ONLY where the decimal separator
  is not '.' (this machine: es-ES); E3 is green with both, everywhere.

  De tests\python\test_estado_invariante_1231.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, FormRender.Textos;

type
  TEstadoInvariante1231 = class(TPrueba)
  strict private
    FMX: string;
    procedure Rect(out ASale1: TArray<string>; out ASale2: TJson; const Estado: string);
  protected
    function SitioDelExe: string; override;
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TEstadoInvariante1231.SitioDelExe: string;
begin
  Result := '';
end;

function TEstadoInvariante1231.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

{ componentRect del preview de Rect1 con ese state: (x, y) o None (y la respuesta). }
procedure TEstadoInvariante1231.Rect(out ASale1: TArray<string>; out ASale2: TJson; const Estado: string);
begin
  var J := TJson.De(Llama('delphi_designer', ['command', 'preview', 'path', FMX, 'component', 'Rect1', 'state', Estado,
    'inline', False, 'out', Base + '\cap' + '\'], 300));
  ASale1 := Copy(J['componentRect'].Txt.Split([',']), 0, 2); // sin componentRect, nada
  ASale2 := J;
end;

procedure TEstadoInvariante1231.Mide;
var
  Estado: string;
begin
  // E1/E2 solo DISTINGUEN el arreglo donde el separador decimal del usuario no es '.': lo dice Windows (GetLocaleInfoEx,
  // LOCALE_SDECIMAL del usuario), y si es '.', la bateria lo avisa en vez de contar un verde que no mide nada (revisor de
  // baterias de la 1.27)
  var Separador := FormatSettings.DecimalSeparator;
  if Separador = '.' then
    Writeln('NOTA E1/E2 no discriminan aqui: el separador decimal del usuario ya es ''.'', y el lector del locale daria ' +
        'lo mismo (solo E3 y E4 miden)');
  // el renderizador que acompana al exe bajo prueba
  Arranca(['DELPHI_MCP_ROOTS=' + Base], 600);
  var D := Base + '\fmx';
  var R := Llama('delphi_create', ['kind', 'project-fmx', 'name', 'Est', 'dir', D]);
  Check('preparacion: el FMX', not Fallo(R), Copy(R, 1, 200));
  FMX := D + '\UMain.fmx';
  R := Llama('delphi_designer', ['command', 'insert', 'path', FMX, 'classname', 'TRectangle', 'component', 'Rect1']);
  Check('preparacion: un TRectangle en 10,10', not Fallo(R), Copy(R, 1, 200));
  var P: TArray<string>;
  var J: TJson;
  Rect(P, J, 'Rect1.Position.X=100.5');
  Check('E1 Position.X=100.5: dibujado en x=100, no en 1005', (P <> nil) and MatchStr(P[0], [IntToStr(100), IntToStr(101)]),
    Dice([Junta(P), Copy(J.Txt, 1, 300)]));
  Rect(P, J, 'Rect1.Position.Y=-0.5');
  Check('E2 Position.Y=-0.5: dibujado en y 0 o -1, no en -5', (P <> nil) and MatchStr(P[1], [IntToStr(0), IntToStr(-1)]),
    Dice([Junta(P), Copy(J.Txt, 1, 300)]));
  Rect(P, J, 'Rect1.Position.X=30');
  Check('E3 control: Position.X=30 en x=30', (P <> nil) and (P[0] = '30'), Dice([Junta(P), Copy(J.Txt, 1, 300)]));
  R := Llama('delphi_designer', ['command', 'preview', 'path', FMX, 'component', 'Rect1', 'state', 'Rect1.Opacity=0,5',
    'inline', False, 'out', Base + '\cap' + '\'], 300);
  Check('E4 (V173k) Opacity=0,5: negado (RENDER-024), no pintado por el locale', Abre(R, SR_RENDER_ESTADO_FLOTANTE_FMT) and
    not R.Contains('componentRect'), Copy(R, 1, 300));
  // Prueba en vivo de la 1.29: un entero que el parser de forms no lee (--5) y un enumerado que no es de su tipo salian
  // DSGN-061 INTERNAL (EVariantTypeCastError); son el valor del agente: INVALID_PARAM con su porque. Y su control: un entero
  // como lo escribe un form ($1F) y un enumerado del tipo se dibujan
  var Filas1: TArray<TArray<string>> := [
    ['Rect1.Tag=--5', SR_RENDER_ESTADO_ENTERO_FMT],
    ['Rect1.Tag=- 5', SR_RENDER_ESTADO_ENTERO_FMT],
    ['Rect1.Align=NoEsUnAlign', SR_RENDER_ESTADO_VALOR_FMT]];
  for var Fila in Filas1 do
  begin
    Estado := Fila[0];
    var Cte := Fila[1];
    R := Llama('delphi_designer', ['command', 'preview', 'path', FMX, 'component', 'Rect1', 'state', Estado, 'inline', False,
      'out', Base + '\cap' + '\'], 300);
    Check(Format('E5 %s: INVALID_PARAM con su porque (salia DSGN-061 INTERNAL)', [Estado]), Abre(R, Cte) and
      not R.Contains('INTERNAL') and not R.Contains('componentRect'), Copy(R, 1, 300));
  end;
  for Estado in ['Rect1.Tag=$1F', 'Rect1.Tag=-5', 'Rect1.Align=Client'] do
  begin
    Rect(P, J, Estado);
    Check(Format('E5b control: %s se dibuja', [Estado]), P <> nil, Copy(J.Txt, 1, 300));
  end;
  Cierra(Srv);
end;

initialization
  Apunta('estado_invariante_1231', 'estado-invariante-1231 battery', TEstadoInvariante1231);

end.
