unit Bat.StylesIlegible135;

{ Z3b#8 de las revisiones de la 1.35 (W3e): un .style que otro proceso tiene cogido (abierto sin
  compartir) tumbaba `delphi_styles lint` de la carpeta ENTERO con SYS-027, y se perdia lo de todos los
  demas (medido el 17-dic con sonda_z3b8b.py). El TStyleDoc de cada fichero se creaba fuera de su try.
  Ahora el que no se deja leer sale en "unreadable" con el error de su lector (STYLE-081), las pasadas
  siguientes miran solo los legibles y clean es false: no se sabe si el ilegible esta limpio.

    S1 lint de la carpeta con b.style cogido sin compartir: contesta (no SYS-027), con el de a.style.
       ROJA contra el build sin el arreglo: SYS-027, nada de a.style.
    S2 ...b.style en "unreadable", con su error, y la nota STYLE-081.
    S3 ...clean es false (no se sabe si b.style esta limpio).
    S4 control: soltado b.style, el mismo lint sale limpio y sin "unreadable".

  De tests\python\test_styles_ilegible_135.py. }

interface

implementation

uses
  System.SysUtils, System.Classes, Winapi.Windows, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  TITULO = '1.35: W3e, un .style ilegible no tumba el lint de la carpeta';
  ESTILO = 'object TStyleContainer'#13#10'  object TLayout'#13#10'    StyleName = ''%s'''#13#10'    Align = ' +
      'Client'#13#10'  end'#13#10'end'#13#10;

type
  TStylesIlegible135 = class(TPrueba)
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TStylesIlegible135.Ayudantes: TArray<string>;
begin
  Result := [CONVERSOR];
end;

procedure TStylesIlegible135.Mide;
begin
  var Filas1: TArray<TArray<string>> := [
    ['a.style', 'uno'],
    ['b.style', 'dos']];
  for var Fila in Filas1 do
  begin
    var Nombre := Fila[0];
    var EstiloLeido := Fila[1];
    Escribe(Jaula + '\' + Nombre, Format(ESTILO, [EstiloLeido]), Ansi);
  end;
  Arranca([], 300);
  var Cogido_: TStream := nil;
  try
    // GENERIC_READ sin compartir (ShareMode 0): nadie mas lo abre mientras dure
    Cogido_ := Cogido(Jaula + '\b.style');
    var R := Llama('delphi_styles', ['command', 'lint', 'path', Jaula], 300);
    var J := TJson.De(R);
    Check('S1 lint de la carpeta con b.style cogido: contesta (no SYS-027), y con lo de a.style', not Fallo(R) and
      (J['styleNames'].Num = 1), Copy(R, 1, 400));
    var Ile := J['unreadable'];
    Check('S2 ...b.style en "unreadable" con su error, y la nota STYLE-081', (Length(Ile.Lista) = 1) and
      (Ile.Debe('[0]')['file'].Txt = 'b.style') and Ile.Debe('[0]')['error'].Algo and
      Es(J['unreadableNote'].Txt, SN_STYLES_ILEGIBLES_FMT), Copy(R, 1, 600));
    Check('S3 ...clean es false: no se sabe si b.style esta limpio', J['clean'].No, Copy(R, 1, 400));
    FreeAndNil(Cogido_);
    R := Llama('delphi_styles', ['command', 'lint', 'path', Jaula], 300);
    J := TJson.De(R);
    Check('S4 control: soltado, el mismo lint sale limpio y sin "unreadable"', J['clean'].Si and not J.Trae('unreadable') and
      (J['styleNames'].Num = 2), Copy(R, 1, 400));
  finally
    Cogido_.Free;
  end;
end;

initialization
  Apunta('styles_ilegible_135', '1.35: W3e, un .style ilegible no tumba el lint de la carpeta', TStylesIlegible135);

end.
