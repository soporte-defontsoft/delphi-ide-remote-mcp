unit Bat.RutaSinUri1182;

{ Punto 4 de la 1.18.2 (rondas de la 1.18.1: "sustituto suelto en el NOMBRE de
  una carpeta, PathToUri da FFFD"; MEDIDO en produccion el 14-oct con
  sonda_suelto_carpeta.py): Windows deja crear una carpeta con medio caracter
  (U+D800 suelto) en el nombre, pero la uri de un fichero es UTF-8 y no lo
  lleva: el motor contestaba de OTRA ruta - definition y hover null (LSP-029, "la
  posicion no cae en un identificador"), references LSP-003, diagnostics "0
  errores" -, todo falso. Ahora la regla de las tools del motor
  (NoEsFuenteDelphi) lo dice: LSP-044.

    S1 definition en un proyecto bajo esa carpeta: LSP-044 (ROJO en produccion)
    S2 hover, references y diagnostics, lo mismo
    S3 control: el mismo proyecto en una carpeta normal contesta

  De tests\python\test_ruta_sin_uri_1182.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  UNIDAD = '''
    unit UA;

    interface

    function Doble(N: Integer): Integer;

    implementation

    function Doble(N: Integer): Integer;
    begin
      Result := N * 2;
    end;

    end.

    ''';

type
  TRutaSinUri1182 = class(TPrueba)
  strict private
    procedure Proyecto(out ASale1: string; out ASale2: Integer; out ASale3: Integer; const Srv: TCliente; const Dir: string);
  public
    procedure Mide; override;
  end;

procedure TRutaSinUri1182.Proyecto(out ASale1: string; out ASale2: Integer; out ASale3: Integer; const Srv: TCliente; const Dir: string);
begin
  var D := Jaula + '\' + Dir + '\P';
  Srv.Call('delphi_create', ['kind', 'project-console', 'name', 'P', 'dir', D], 120);
  Srv.Call('delphi_create', ['kind', 'unit', 'name', 'UA', 'project', D + '\P.dpr', 'content', UNIDAD], 120);
  var Dpr := D + '\P.dpr';
  Srv.Call('delphi_edit', ['path', Dpr, 'old', '    Writeln(''P running'');', 'new', '    Writeln(''P running'', Doble(21));'],
    120);
  // la linea se busca: el esqueleto de consola cambia (1.20.1, {$R *.res})
  var LasLineas := Lineas(TextoUtf8(Dpr));
  var Lin := IndiceDe(LasLineas, function(const L: string): Boolean
begin
  Result := L.Contains('Doble(21)');
end);
  ASale1 := Dpr;
  ASale2 := Lin;
  ASale3 := LasLineas[Lin].IndexOf('Doble') + 2;
end;

procedure TRutaSinUri1182.Mide;
begin
  Arranca([], 300);
  var Dpr: string;
  var Lin: Integer;
  var Col: Integer;
  Proyecto(Dpr, Lin, Col, Srv, 'Suelto' + #55296 + 'X');
  var Pos := Dic(['path', Dpr, 'line', Lin, 'character', Col]);
  var R := Llama('delphi_definition', Con(Pos, []), 240);
  Check('S1 definition bajo una carpeta con medio caracter: LSP-044', Es(R, SR_LSP_RUTA_SIN_URI_FMT), Dice([Copy(R, 1, 400)]));
  var Otros: TArray<string> := [Llama('delphi_hover', Con(Pos, []), 240), Llama('delphi_references', Con(Pos, []), 240),
    Llama('delphi_diagnostics', ['path', Dpr], 240)];
  Check('S2 hover, references y diagnostics: LSP-044', Todos(Otros, function(const X: string): Boolean
begin
  Result := Es(X, SR_LSP_RUTA_SIN_URI_FMT);
end), Dice([Copy(Junta(Otros), 1, 400)]));
  Proyecto(Dpr, Lin, Col, Srv, 'Normal');
  R := Llama('delphi_definition', ['path', Dpr, 'line', Lin, 'character', Col], 240);
  Check('S3 control: en una carpeta normal la definicion sale', R.Contains('UA.pas') and not R.Contains('LSP-04'),
    Copy(R, 1, 300));
  // W12 del revisor de cierre: el control de un par VALIDO (un emoji entero): el nombrador lo escribe (no LSP-044); lo que el
  // motor haga con el es otra cosa (LSP-043, el motor pierde la carpeta)
  Proyecto(Dpr, Lin, Col, Srv, 'Par' + #$D83D#$DE00);
  R := Llama('delphi_definition', ['path', Dpr, 'line', Lin, 'character', Col], 240);
  // (revisor de baterias, 18-oct-2026) la ausencia sola pasaba con cualquier fallo: lo que pasa de verdad ahi es LSP-043 (el
  // motor pierde la carpeta, test_motor_sin_carpeta E1) o la definicion, sin fallo
  Check('S4 control: un par de sustitutos ENTERO no es medio caracter: nada de LSP-044 (LSP-043 o la definicion)',
    not Es(R, SR_LSP_RUTA_SIN_URI_FMT) and (Es(R, SR_LSP_MOTOR_SIN_CARPETA_FMT) or (R.Contains('UA.pas') and not Fallo(R))),
    Dice([Copy(R, 1, 400)]));
  // W5 del revisor de cierre: LSP-044 vivia en un borde (NoEsFuenteDelphi) y el NOMBRADOR seguia escribiendo U+FFFD en
  // silencio: un candidato de references bajo una carpeta con medio caracter se abria en el motor por otra ruta y acababa sin
  // verificar sin decir por que. (Un search path asi no puede existir: el escritor del .dproj lo rechaza, EDIT-078.) Ahora lo
  // dice el nombrador a quien se lo pida, y references lo cuenta por candidato
  var Sub := Jaula + '\Normal\P\' + 'sub' + #56320;
  CreaCarpeta(Sub);
  EscribeCrudo(Sub + '\UB.pas', #$EF#$BB#$BF + AUtf8('unit ' +
      'UB;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'uses UA;'#13#10#13#10'function Cuatro: ' +
      'Integer;'#13#10'begin'#13#10'  Result := Doble(2);'#13#10'end;'#13#10#13#10'end.'#13#10));
  R := Llama('delphi_references', ['path', Dpr, 'line', Lin, 'character', Col], 240);
  // MEDIDO (14-oct, con el motor solo y con el servidor): con esa carpeta en el arbol del proyecto el MOTOR pierde la carpeta
  // tambien de sus vecinas (la definicion de Doble sale file:///UA.pas), asi que la respuesta es LSP-043 antes de llegar a los
  // candidatos; el candidato sin uri queda como guarda declarada (unit tests del nombrador). Lo que no puede pasar: U+FFFD en
  // la respuesta, ni una ruta que no es la del fichero
  Check('S5 una unidad bajo una carpeta con medio caracter en el arbol: el motor pierde la carpeta (LSP-043, medido) o ' +
      'el candidato queda sin verificar con su motivo (LSP-044); nunca U+FFFD',
    (Es(R, SR_LSP_MOTOR_SIN_CARPETA_FMT) or (Es(R, SR_LSP_RUTA_SIN_URI_FMT) and R.Contains('UB.pas'))) and
    not R.Contains(#$FFFD) and not R.Contains('FFFD'), Dice([Copy(R, 1, 400)]));
end;

initialization
  Apunta('ruta_sin_uri_1182', 'ruta que el motor no puede nombrar 1182 (punto 4)', TRutaSinUri1182);

end.
