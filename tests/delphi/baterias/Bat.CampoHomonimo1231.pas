unit Bat.CampoHomonimo1231;

{ La DECLARACION de un campo y un homonimo de la unidad (V181 de la 1.23.1, Hermes en la VM,
  test completo del 29-oct).

  Sobre la declaracion de un campo (Blocked: Integer dentro de un record), DelphiLSP contesta a
  veces una var o una const de la unidad del MISMO nombre, o nada: medido a pelo el 29-oct, con
  los ajustes del servidor (record Blocked -> la const Blocked; campo Tope de una clase y de un
  record -> la var global Tope; un campo sin homonimo -> nada). references valida cada candidato
  con esa respuesta, asi que references de la const CONFIRMABA la declaracion del campo y
  rename_symbol la renombraba: dejaba R.Blocked sin campo y el proyecto sin compilar. Un campo no
  tiene declaracion adelantada ni gemelo: su declaracion es su definicion. Quien dice que una
  posicion declara un campo es el motor mismo, su documentSymbol (Lsp.References.DefinicionCorregida).

    H1 references de la const Blocked: la declaracion del campo Blocked NO sale confirmada, sale
       rechazada (ROJA contra b48699c: confirmada)
    H2 delphi_definition sobre la declaracion del campo Blocked: el campo (ROJA: la const)
    H3 references de la var global Tope: ninguna de las dos declaraciones de campo Tope (ROJA)
    H4 references desde la declaracion del campo Tope de la clase: ella y su uso C.Tope, no la var
       (ROJA: la var y sus usos)
    H5 delphi_definition sobre un campo SIN homonimo (Solo): el campo (el motor no contestaba nada)
    H8 delphi_definition kind=declaration sobre las declaraciones de campo (Blocked, Tope, Solo): el
       campo mismo (ROJA aun con la correccion de references: esta rama encadenaba declaration desde
       lo que contestaba el motor, la const, la var o nada)
    H6 (control) references de la clase TAdelantada: su declaracion ADELANTADA sale confirmada (es
       el mismo simbolo: la correccion no la toca)
    H7 rename_symbol apply de la const Clave de una unidad cuyo record tiene un campo Clave SIN usos
       (el caso de Hermes): el campo NO se renombra - rename lo niega con el campo entre los homonimos
       (RENAME-017) o lo aplica dejandolo - y el proyecto compila (ROJA contra b48699c: applicable,
       y el campo renombrado en silencio: compila igual, nadie lo ve)

  De tests\python\test_campo_homonimo_1231.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba;

const
  UNIDAD = 'unit UHomonimos;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TSinHomonimo = record'#13#10'    Solo: ' +
      'Integer;'#13#10'  end;'#13#10'  PBlocked = record'#13#10'    Blocked: Integer;'#13#10'  end;'#13#10'  ' +
      'TClaseCampo = class'#13#10'    Tope: Integer;'#13#10'  end;'#13#10'  TRecPropio = record'#13#10'    Tope: ' +
      'Integer;'#13#10'  end;'#13#10'  TAdelantada = class;'#13#10'  TAdelantada = class'#13#10'  ' +
      'end;'#13#10#13#10'const'#13#10'  Blocked = 0;'#13#10#13#10'var'#13#10'  Tope: ' +
      'Integer;'#13#10#13#10'implementation'#13#10#13#10'procedure Usa;'#13#10'var'#13#10'  R: PBlocked;'#13#10'  C: ' +
      'TClaseCampo;'#13#10'  P: TRecPropio;'#13#10'  A: TAdelantada;'#13#10'  S: TSinHomonimo;'#13#10'begin'#13#10'  ' +
      'R.Blocked := Blocked;'#13#10'  Tope := C.Tope + P.Tope + S.Solo;'#13#10'  A := nil;'#13#10'end;'#13#10#13#10'end.'#13#10;
  UNIDAD_SOLO = 'unit UCampoSolo;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  PSolo = record'#13#10'    Clave: ' +
      'Integer;'#13#10'  end;'#13#10#13#10'const'#13#10'  Clave = 1;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;

type
  TCampoHomonimo1231 = class(TPrueba)
  strict private
    PAS: string;
    function LasLineas(const R: TJson; const Campo: string): TArray<string>;
    function Refs(Linea: Integer; Col: Integer): TJson;
  public
    procedure Mide; override;
  end;

{ Las line0 de los aciertos de un campo (confirmed, unverified, rejected) de references. }
function TCampoHomonimo1231.LasLineas(const R: TJson; const Campo: string): TArray<string>;
begin
  var Sale: TArray<string> := nil;
  for var D in R[Campo].Lista do
  begin
    for var F in D['files'].Lista do
      Sale := Sale + F.TextosDe(['hits', 'line0']);
  end;
  Result := Ordena(Sale);
end;

{ references, repetida mientras el motor (frio) deje algo sin verificar. }
function TCampoHomonimo1231.Refs(Linea: Integer; Col: Integer): TJson;
begin
  var R := TJson.De('{}');
  for var X := 0 to 3 do
  begin
    R := TJson.De(Llama('delphi_references', ['path', PAS, 'line', Linea, 'character', Col], 300));
    if not R['unverified'].Algo then
      Break;
  end;
  Result := R;
end;

procedure TCampoHomonimo1231.Mide;
begin
  Arranca([], 300);
  // 5-7: Solo en 6 8-10: Blocked en 9 11-13: Tope en 12 14-16: Tope en 15 17 y 18 22 25 37 38
  // el caso de Hermes: un campo sin usos y una const de la unidad con su nombre el campo en 6 la const en 10
  var D := Jaula + '\p';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'P', 'dir', D]);
  var Dproj := D + '\P.dproj';
  PAS := D + '\UHomonimos.pas';
  var Solo := D + '\UCampoSolo.pas';
  Escribe(PAS, UNIDAD, Ansi);
  Escribe(Solo, UNIDAD_SOLO, Ansi);
  for var U in [PAS, Solo] do
    Llama('delphi_config', ['command', 'add-unit', 'project', Dproj, 'path', U]);
  Check('preparacion: el proyecto compila', TJson.De(Llama('delphi_build', ['project', Dproj], 600))['success'].Si);
  Llama('delphi_hover', ['path', PAS, 'line', 37, 'character', 4], 300);
  var R := Refs(22, 2);
  Check('H1 references de la const Blocked: la declaracion del campo (9) no sale confirmada, sale rechazada',
    not MatchStr(IntToStr(9), LasLineas(R, 'confirmed')) and MatchStr(IntToStr(9), LasLineas(R, 'rejected')) and
    MatchStr(IntToStr(22), LasLineas(R, 'confirmed')), Copy(R.Txt, 1, 700));
  var J := TJson.De(Llama('delphi_definition', ['path', PAS, 'line', 9, 'character', 4], 300));
  Check('H2 delphi_definition sobre la declaracion del campo Blocked: el campo (9)', J['line0'].Num = 9, Copy(J.Txt, 1, 400));
  R := Refs(25, 2);
  Check('H3 references de la var global Tope: ninguna declaracion de campo Tope (12, 15)',
    (Comunes([IntToStr(12), IntToStr(15)], Menos(LasLineas(R, 'confirmed'), nil)) = nil) and
    MatchStr(IntToStr(25), LasLineas(R, 'confirmed')), Copy(R.Txt, 1, 700));
  R := Refs(12, 4);
  var Conf := LasLineas(R, 'confirmed');
  Check('H4 references desde el campo Tope de la clase: el (12) y su uso C.Tope (38), no la var (25)',
    MatchStr(IntToStr(12), Conf) and MatchStr(IntToStr(38), Conf) and not MatchStr(IntToStr(25), Conf) and
    not MatchStr(IntToStr(15), Conf), Copy(R.Txt, 1, 700));
  J := TJson.De(Llama('delphi_definition', ['path', PAS, 'line', 6, 'character', 4], 300));
  Check('H5 delphi_definition sobre un campo sin homonimo (Solo): el campo (6)', J['line0'].Num = 6, Copy(J.Txt, 1, 400));
  var Malas: TArray<string> := nil;
  for var Linea in [IntToStr(9), IntToStr(12), IntToStr(6)] do
  begin
    J := TJson.De(Llama('delphi_definition', ['path', PAS, 'line', Linea, 'character', 4, 'kind', 'declaration'], 300));
    if J['line0'].Txt <> Linea then
      Malas := Malas + [Junta([Linea, J['line0'].Txt])];
  end;
  Check('H8 delphi_definition kind=declaration sobre los campos Blocked (9), Tope (12) y Solo (6): el campo mismo',
    Malas = nil, Junta(Malas));
  R := Refs(18, 2);
  Check('H6 (control) references de TAdelantada: la declaracion adelantada (17) sale confirmada',
    Menos([IntToStr(17), IntToStr(18)], Menos(LasLineas(R, 'confirmed'), nil)) = nil, Copy(R.Txt, 1, 700));
  // el motor frio deja sin verificar, y rename lo niega por eso
  for var X := 0 to 2 do
  begin
    J := TJson.De(Llama('delphi_rename_symbol', ['path', Solo, 'line', 10, 'character', 2, 'newname', 'Llave'], 300));
    if not J['unverifiedCount'].Algo then
      Break;
  end;
  J := TJson.De(Llama('delphi_rename_symbol', ['path', Solo, 'line', 10, 'character', 2, 'newname', 'Llave', 'mode', 'apply'],
    300));
  var ElTexto := Lineas(TextoUtf8(Solo));
  var B := TJson.De(Llama('delphi_build', ['project', Dproj], 600));
  var Negado := J['applicable'].No and MatchStr('RENAME-017', Ids(string.Join(' ', J['blockers'].Textos)));
  var Aplicado := J['applicable'].Si and (ElTexto[10].Trim = 'Llave = 1;');
  Check('H7 rename apply de la const Clave con un campo Clave sin usos: el campo NO se renombra (negado con RENAME-017 ' +
      'o aplicado sin el) y el proyecto compila', (ElTexto[6].Trim = 'Clave: Integer;') and (Negado or Aplicado) and
    B['success'].Si, Dice([Cola(J.Txt, 900), ElTexto[6], ElTexto[10], Copy(B.Txt, 1, 300)]));
end;

initialization
  Apunta('campo_homonimo_1231', 'la declaracion de un campo y un homonimo de la unidad 1231 (V181)', TCampoHomonimo1231);

end.
