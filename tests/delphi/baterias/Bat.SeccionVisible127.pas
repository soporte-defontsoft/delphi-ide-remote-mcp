unit Bat.SeccionVisible127;

{ insert=rutina-global visible=true encuentra el implementation por LA regla de la seccion (P10 del revisor del
  paisaje de la 1.27).

  La declaracion de una rutina visible va delante del implementation; Lsp.Patch lo buscaba como una linea que
  solo dice eso, y FinDeSeccion (Lsp.ClausulaUses), la regla de adduses y del renombrado, lo toma la primera vez
  que la palabra sale entera en el codigo, este donde este en su linea.

    V1 "implementation uses System.SysUtils;" en una linea: la declaracion en el interface y el cuerpo
       (ROJA contra a92f053: no la encontraba, y se deshacia el cuerpo)
    V2 "  TX = record A: Integer; end; implementation": lo de delante sigue en el interface, la declaracion
       detras y el implementation despues (ROJA)
    V3 control: "implementation" sola, como siempre
    y en los tres: el cuerpo detras del implementation, y el fichero sigue en CRLF (la declaracion se
    compone con #10: un LF suelto saldria aqui; revisor de baterias de la 1.27)

  Y el segundo lector de la misma regla (B2 del revisor del paisaje de la 1.27): el resumen del interface de
  delphi_symbols de una carpeta buscaba tambien una linea que solo dijera 'interface' / 'implementation'.

    D1 "implementation uses System.SysUtils;": Publica sale una vez y Privada (del implementation) no (ROJA
       contra c582da0: salian las rutinas del implementation como de la interfaz)
    D2 "unit UD2; interface uses System.Classes;": la interfaz sale, con su uses (ROJA: no salia nada)

  De tests\python\test_seccion_visible_127.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, Bat.Arnes, Bat.Prueba;

type
  TSeccionVisible127 = class(TPrueba)
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TSeccionVisible127.SitioDelExe: string;
begin
  Result := '';
end;

procedure TSeccionVisible127.Mide;
var
  R: string;
begin
  Arranca([], 300);
  var Filas1: TArray<TArray<string>> := [
    ['V1', 'type'#13#10'  TX = record A: Integer; end;'#13#10#13#10'implementation uses System.SysUtils;'#13#10,
      'implementation uses System.SysUtils;'],
    ['V2', 'type'#13#10'  TX = record A: Integer; end; implementation'#13#10, 'implementation'],
    ['V3', 'type'#13#10'  TX = record A: Integer; end;'#13#10#13#10'implementation'#13#10, 'implementation']];
  for var Fila in Filas1 do
  begin
    var Etiqueta_ := Fila[0];
    var Cuerpo := Fila[1];
    var Seccion := Fila[2];
    var Pas := Jaula + '\' + Format('U%s.pas', [Etiqueta_]);
    Escribe(Pas, Format('unit U%s;'#13#10#13#10'interface'#13#10#13#10'%s'#13#10'end.'#13#10, [Etiqueta_, Cuerpo]), Ansi);
    R := Llama('delphi_edit', ['path', Pas, 'insert', 'rutina-global', 'visible', True, 'code',
      'procedure Nueva;'#10'begin'#10'end;']);
    var X := TalCual(Pas);
    var Decl := X.IndexOf('procedure Nueva;');
    var Imp := X.IndexOf(Seccion);
    var DondeCuerpo := X.LastIndexOf('procedure Nueva;');
    Check(Format('%s insert visible con "%s": la declaracion en el interface y el cuerpo detras', [Etiqueta_, Seccion]),
      not Fallo(R) and (Veces('procedure Nueva;', X) = 2) and (0 <= X.IndexOf('TX = record A: Integer; end;')) and
      (X.IndexOf('TX = record A: Integer; end;') < Decl) and (Decl < Imp) and (Imp < DondeCuerpo), Dice([Copy(R, 1, 300), X]));
    Check(Format('%s el fichero sigue en CRLF, sin saltos sueltos', [Etiqueta_]), (Veces(#10, X) = Veces(#13#10, X)) and
      (Veces(#13#10, X) > 0), X);
  end;
  var DIG := Jaula + '\digest';
  CreaCarpeta(DIG);
  Escribe(DIG + '\UD1.pas', 'unit UD1;'#13#10#13#10'interface'#13#10#13#10'procedure ' +
      'Publica;'#13#10#13#10'implementation uses System.SysUtils;'#13#10#13#10'procedure ' +
      'Privada;'#13#10'begin'#13#10'end;'#13#10#13#10'procedure Publica;'#13#10'begin'#13#10'  ' +
      'Privada;'#13#10'end;'#13#10#13#10'end.'#13#10);
  Escribe(DIG + '\UD2.pas', 'unit UD2; interface uses System.Classes;'#13#10#13#10'procedure ' +
      'Visible;'#13#10#13#10'implementation'#13#10#13#10'procedure ' +
      'Oculta;'#13#10'begin'#13#10'end;'#13#10#13#10'procedure Visible;'#13#10'begin'#13#10'end;'#13#10#13#10'end.'#13#10);
  R := Llama('delphi_symbols', ['path', DIG]);
  var Uds := PorClave(DeCadaGrupo(TJson.De(R), 'units'), 'unit');
  var D1 := Uds['UD1'].TextosDe(['declares', 'decl']);
  var D2 := Uds['UD2'];
  Check('D1 resumen con "implementation uses System.SysUtils;": Publica sale una vez y Privada (del implementation) no ' +
      '(ROJA contra c582da0)', Iguales(D1, ['procedure Publica;']), Dice([Junta(D1), Copy(R, 1, 400)]));
  Check('D2 resumen de "unit UD2; interface uses System.Classes;": la interfaz sale, con su uses (ROJA: nada)',
    Iguales(D2.TextosDe(['declares', 'decl']), ['procedure Visible;']) and (D2['uses'].Txt = 'System.Classes'),
    Dice([D2.Txt, Copy(R, 1, 400)]));
end;

initialization
  Apunta('seccion_visible_127', 'la seccion de una rutina visible 1.27 (P10)', TSeccionVisible127);

end.
