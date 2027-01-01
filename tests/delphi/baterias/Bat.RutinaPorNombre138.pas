unit Bat.RutinaPorNombre138;

{ 1.38 (R7): una rutina se lee por su nombre, y delphi_search dice en que rutina cae cada acierto.

  Un agente sabe el nombre de lo que quiere leer, no sus lineas: lo pedia a ojo con fromline/toline, o acababa en awk
  (informe de campo del 22-dic-2026: "delphi_symbols da el inicio y no el fin").

    L1 delphi_read routine=TCaso.Guarda: la rutina entera, de su cabecera a su end, y nada mas (ROJO en la 1.37: SYS-015)
    L2 ...y como lo escriba quien pide: Guarda a secas, con la palabra delante, con su cabecera, en minusculas
    L3 un metodo de una clase generica, con <T> y sin el; y uno de una clase anidada
    L4 un nombre de varias (dos clases, una sobrecarga): cada una con sus lineas, y nada leido; con su clase, la suya
    L5 un nombre mal escrito: el que se le parece; uno que solo se declara (abstract): no se inventa un cuerpo
    L6 con fromline, tail o limit: se dice; un .md: se dice; symbol= y method= valen
    L7 una de mas de 400 lineas: se corta y dice el tramo que falta, que se lee
    L8 con IFDEF: dos cabeceras con un cuerpo comun, un begin en cada rama, y una rutina entera en la que no se compila; las
       de detras, en su sitio (revisor de la 1.38: en Vcl.Forms se perdian 629)
    L9 un .inc sin cabecera; una anidada en otra: dice su linea y en cual esta; una que solo se declara: su linea
    L10 una global que se llama como un metodo (dirigido de Hermes de la 1.38): se lee la global y se dicen los otros, con sus
       lineas (ROJO: no los decia); con su clase, el metodo, sin nota
    L11 tras una directiva partida en varias lineas, cada rutina sigue en SU linea (revisor de la 1.38: se leia OTRA; en
       System.pas, 217 lineas en la rutina de al lado)
    L12 una rutina de la rama que no se compila con una directiva DENTRO: entera (ROJO: cortada en la directiva y dada por
       entera); y las que van detras de una con el cuerpo repartido en ramas (ROJO con la primera forma del arreglo: se
       perdian cuatro de System.SysUtils)
    L14 formas que compilan y descuadraban el corte: una palabra de bloque tras un punto (Obj.Begin, Range.Case, por
       OLE) y un record declarado dentro del cuerpo (en un metodo anonimo, en un var en linea). ROJO: la rutina salia
       hasta el end. de la unidad, o cortada en el end del record, y la de detras no se encontraba
    L13 READ-016 con mas cabeceras de ese nombre de las que caben: primero la escrita con la clase pedida, y dice cuantas
       deja fuera (revisor de la 1.38: TSemaphore.WaitFor en System.SyncObjs daba las diez primeras, y la suya es otra)
    S5 lo que routine= NO mira se dice (revisor de la 1.38: 3 aciertos de 5 y ni una nota): una anidada en otra rutina y
       media rama de un IFDEF sin delimitar, con su fichero y su linea (SEARCH-013); dos cabeceras con un cuerpo comun, no
    S1 search: in en cada acierto que cae en una rutina, y ninguno en la interfaz, entre dos ni en un .dfm
    S2 search routine=: solo dentro de la rutina, en un fichero y en una carpeta
    S3 search routine= de una que no esta: SEARCH-012 y no un "total 0" a secas
    S4 search routine= de una global que se llama como un metodo: los aciertos de las dos (ROJO: solo los de la global)

  De tests\python\test_rutina_por_nombre_138.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TRutinaPorNombre138 = class(TPrueba)
  strict private
    D9: string;
    DOS: TArray<string>;
    F: string;
    Lineas_: TArray<string>;
    Fi: string;
    function LeeUno(K: TJson): string;
    function Tramo_(const R: string): TArray<string>;
    procedure De(out ASale1: Integer; out ASale2: Integer; out ASale3: Integer; const Cabecera: string; const Fin: string = 'end;'; N: Integer = 0);
    function DeTodo(const Cabecera: string; const Fin: string = 'end;'; N: Integer = 0): TArray<string>;
    procedure Busca(out ASale1: TArray<string>; out ASale2: TJson; out ASale3: string; const K: array of const);
    procedure EnIf(out ASale1: TArray<string>; out ASale2: string; const N: string);
    function EnIfTodo(const N: string): TArray<string>;
    function Otra(const Nombre: string; const LasLineas: TArray<string>): string;
    function En(const P: string; const N: string): TArray<string>;
    function Aciertos(const P: string; const Q: string): TArray<string>;
    function DentroDe(const Hits: TArray<string>): TArray<string>;
    function LineasDe(const Hits: TArray<string>): TArray<string>;
    function ConTotal(Desde, Hasta: Integer): TArray<string>;
    procedure U9(const Nombre: string; const CuerpoLeido: TArray<string>);
    procedure Corte(out ASale1: TArray<string>; out ASale2: TArray<string>; out ASale3: TArray<string>; out ASale4: Integer; const Nombre: string; const Uno: TArray<string>);
  public
    procedure Mide; override;
  end;

function TRutinaPorNombre138.LeeUno(K: TJson): string;
begin
  Result := Llama('delphi_read', Con(Dic(['path', F]), K), 60);
end;

function TRutinaPorNombre138.Tramo_(const R: string): TArray<string>;
begin
  var N := Cada(Todas(R, '(?m)^\s*(\d+)\|'), function(X: string): string
begin
  Result := IntToStr(StrToInt(X));
end);
  if N <> nil then
    Result := [N[0], N[High(N)], IntToStr(Length(N))]
  else
    Result := nil;
end;

{ El tramo (1-based) de la rutina de esa cabecera en el implementation: hasta su 'end;' sin sangrar. }
procedure TRutinaPorNombre138.De(out ASale1: Integer; out ASale2: Integer; out ASale3: Integer; const Cabecera: string; const Fin: string = 'end;'; N: Integer = 0);
begin
  var I := IndicesDe(Lineas_, function(const L: string): Boolean
begin
  Result := L = Cabecera;
end)[High(IndicesDe(Lineas_, function(const L: string): Boolean
begin
  Result := L = Cabecera;
end))];
  var J := I;
  while Lineas_[J] <> Fin do
    Inc(J);
  ASale1 := I + 1;
  ASale2 := J + 1;
  ASale3 := J - I + 1;
end;

function TRutinaPorNombre138.DeTodo(const Cabecera: string; const Fin: string = 'end;'; N: Integer = 0): TArray<string>;
begin
  var V1: Integer;
  var V2: Integer;
  var V3: Integer;
  De(V1, V2, V3, Cabecera, Fin, N);
  Result := [IntToStr(V1), IntToStr(V2), IntToStr(V3)];
end;

procedure TRutinaPorNombre138.Busca(out ASale1: TArray<string>; out ASale2: TJson; out ASale3: string; const K: array of const);
begin
  var R := Llama('delphi_search', Une(['root', F, 'query', 'Total'], K), 60);
  var J := TJson.De(R);
  ASale1 := Cada(Dentro(Dentro(J['folders'].Lista, 'files'), 'hits'), function(const H: TJson): string
begin
  Result := H.Debe('line').Txt + ' ' + H['in'].Txt;
end);
  ASale2 := J;
  ASale3 := R;
end;

procedure TRutinaPorNombre138.EnIf(out ASale1: TArray<string>; out ASale2: string; const N: string);
begin
  var R := Llama('delphi_read', ['path', Fi, 'routine', N], 60);
  ASale1 := Tramo_(R);
  ASale2 := R;
end;

function TRutinaPorNombre138.EnIfTodo(const N: string): TArray<string>;
begin
  var V1: TArray<string>;
  var V2: string;
  EnIf(V1, V2, N);
  Result := [Junta(V1), V2];
end;

function TRutinaPorNombre138.Otra(const Nombre: string; const LasLineas: TArray<string>): string;
begin
  var P := Jaula + '\' + Nombre;
  EscribeCrudo(P, AUtf8(string.Join(#13#10, LasLineas)));
  Result := P;
end;

function TRutinaPorNombre138.En(const P: string; const N: string): TArray<string>;
begin
  Result := Tramo_(Llama('delphi_read', ['path', P, 'routine', N], 60));
end;

function TRutinaPorNombre138.Aciertos(const P: string; const Q: string): TArray<string>;
var
  H: TArray<string>;
  J: TJson;
  R: string;
begin
  Busca(H, J, R, ['root', P, 'query', Q]);
  Result := DentroDe(H);
end;

{ La rutina de cada acierto, y su linea. }
function TRutinaPorNombre138.DentroDe(const Hits: TArray<string>): TArray<string>;
begin
  Result := Cada(Hits, function(X: string): string
begin
  Result := X.Split([' '], 2)[1];
end);
end;

function TRutinaPorNombre138.LineasDe(const Hits: TArray<string>): TArray<string>;
begin
  Result := Cada(Hits, function(X: string): string
begin
  Result := X.Split([' '])[0];
end);
end;

{ Las lineas del fuente que nombran Total, entre esas dos. }
function TRutinaPorNombre138.ConTotal(Desde, Hasta: Integer): TArray<string>;
begin
  Result := nil;
  for var I := Desde to Hasta do
    if Lineas_[I - 1].Contains('Total') then
      Result := Result + [IntToStr(I)];
end;

procedure TRutinaPorNombre138.U9(const Nombre: string; const CuerpoLeido: TArray<string>);
begin
  var Ls: TArray<string> := [Format('unit %s;', [Nombre]), 'interface', 'type', '  TFoo = class', '    procedure Apunta;',
    '    procedure Otra;', '  end;', 'implementation'];
  Ls := Ls + CuerpoLeido + ['end.', ''];
  EscribeCrudo(D9 + '\' + Nombre + '.pas', AUtf8(string.Join(#13#10, Ls)));
end;

procedure TRutinaPorNombre138.Corte(out ASale1: TArray<string>; out ASale2: TArray<string>; out ASale3: TArray<string>; out ASale4: Integer; const Nombre: string; const Uno: TArray<string>);
begin
  var Ls: TArray<string> := [Format('unit %s;', [Nombre]), 'interface', 'uses',
    '  System.SysUtils, System.Classes, System.Variants;', 'procedure Dos;', 'implementation'] + Uno + DOS + ['end.'];
  var P := Otra(Nombre + '.pas', Ls);
  var Ini := IndexStr(Uno[0], Copy(Ls, 6, MaxInt)) + 7;
  ASale1 := En(P, ((Palabras(Uno[0])[1]).Split(['('])[0]).TrimRight([';']));
  ASale2 := [IntToStr(Ini), IntToStr((Ini + Length(Uno)) - 1), IntToStr(Length(Uno))];
  ASale3 := En(P, 'Dos');
  ASale4 := IndexStr('procedure Dos;', Copy(Ls, 6, MaxInt)) + 7;
end;

procedure TRutinaPorNombre138.Mide;
var
  N: string;
  Nombre: string;
  Que: string;
begin
  F := Jaula + '\UCaso.pas';
  var Unidad := Format('unit UCaso;'#10'interface'#10'type'#10'  TBase = class'#10'    procedure SinCuerpo; virtual; ' +
      'abstract;'#10'  end;'#10'  TCaso = class(TBase)'#10'  type'#10'    TDentro = class'#10'      procedure ' +
      'Mira;'#10'    end;'#10'  public'#10'    procedure Guarda(A: Integer); // Total de aqui'#10'    procedure Pon(A: ' +
      'Integer); overload;'#10'    procedure Pon(const A: string); overload;'#10'  end;'#10'  TOtro = class'#10'    ' +
      'procedure Pinta;'#10'    function Guarda: Integer;'#10'  end;'#10'  TLista<T> = class'#10'    procedure ' +
      'Anade(const A: T);'#10'  end;'#10'procedure Suelta;'#10'implementation'#10'{ Total, fuera de todo ' +
      '}'#10'procedure TCaso.TDentro.Mira;'#10'begin'#10'end;'#10'procedure TCaso.Guarda(A: Integer);'#10'var'#10'  ' +
      'Total: Integer;'#10'  function Doble(X: Integer): Integer;'#10'  begin'#10'    Result := X * 2; // Total ' +
      'anidada'#10'  end;'#10'begin'#10'  Total := Doble(A); // cuesta 3 { end; }'#10'  if Total > 0 then'#10'  ' +
      'begin'#10'    Total := 0;'#10'  end;'#10'end;'#10'// Total entre dos'#10'procedure TCaso.Pon(A: ' +
      'Integer);'#10'begin'#10'end;'#10'procedure TCaso.Pon(const A: string);'#10'begin'#10'end;'#10'procedure ' +
      'TOtro.Pinta;'#10'begin'#10'end;'#10'function TOtro.Guarda: Integer;'#10'begin'#10'  var Total := 1;'#10'  Result ' +
      ':= Total;'#10'end;'#10'procedure TLista<T>.Anade(const A: T);'#10'begin'#10'end;'#10'procedure ' +
      'Suelta;'#10'begin'#10'%s'#10'end;'#10'end.'#10, [string.Join(#10, CadaNumero(0, 499, function(I: Integer): string
begin
  Result := Format('  Writeln(%d);', [I]);
end))]);
  Lineas_ := Unidad.Split([#10]);
  EscribeCrudo(F, AUtf8(Unidad.Replace(#10, #13#10)));
  EscribeCrudo(Jaula + '\UOtra.pas', 'unit UOtra;'#13#10'interface'#13#10'implementation'#13#10'procedure ' +
      'Nada;'#13#10'begin'#13#10'  // Total'#13#10'end;'#13#10'end.'#13#10);
  EscribeCrudo(Jaula + '\F.dfm', 'object F: TF'#13#10'  Caption = ''Total'''#13#10'end'#13#10);
  EscribeCrudo(Jaula + '\nota.md', '# Total'#13#10);
  Arranca;
  var Guarda := DeTodo('procedure TCaso.Guarda(A: Integer);');
  var R := LeeUno(Dic(['routine', 'TCaso.Guarda']));
  Check('L1 routine=TCaso.Guarda: de su cabecera a su end, con la anidada dentro (ROJO en la 1.37)',
    Iguales(Tramo_(R), Guarda) and R.Contains('procedure TCaso.Guarda(A: Integer);'),
    Dice([Junta(Tramo_(R)), Junta(Guarda), Copy(R, 1, 300)]));
  for N in ['tcaso.guarda', 'procedure TCaso.Guarda', 'TCaso.Guarda(A: Integer)', 'procedure TCaso.Guarda(A: Integer);'] do
    Check(Format('L2 ...escrito %s', [Repr(N)]), Iguales(Tramo_(LeeUno(Dic(['routine', N]))), Guarda),
      Copy(LeeUno(Dic(['routine', N])), 1, 200));
  Check('L2 ...y Pinta a secas, que solo es de una clase',
    Iguales(Tramo_(LeeUno(Dic(['routine', 'Pinta']))), DeTodo('procedure TOtro.Pinta;')),
    Copy(LeeUno(Dic(['routine', 'Pinta'])), 1, 300));
  var A := DeTodo('procedure TLista<T>.Anade(const A: T);');
  Check('L3 la de una clase generica, con <T> y sin el', Iguales(Tramo_(LeeUno(Dic(['routine', 'TLista<T>.Anade']))), A) and
    Iguales(Tramo_(LeeUno(Dic(['routine', 'TLista.Anade']))), A), Copy(LeeUno(Dic(['routine', 'TLista<T>.Anade'])), 1, 300));
  var M := DeTodo('procedure TCaso.TDentro.Mira;');
  Check('L3 ...y la de una clase anidada, entera y por su final',
    Iguales(Tramo_(LeeUno(Dic(['routine', 'TCaso.TDentro.Mira']))), M) and
    Iguales(Tramo_(LeeUno(Dic(['routine', 'TDentro.Mira']))), M), Copy(LeeUno(Dic(['routine', 'TDentro.Mira'])), 1, 300));
  R := LeeUno(Dic(['routine', 'Guarda']));
  var O := DeTodo('function TOtro.Guarda: Integer;');
  Check('L4 un nombre de dos clases: las dos con sus lineas, y nada leido', Es(R, SR_READ_RUTINA_VARIAS_FMT) and
    (Tramo_(R) = nil) and R.Contains(Format('TCaso.Guarda (lines %s-%s)', [Guarda[0], Guarda[1]])) and
    R.Contains(Format('TOtro.Guarda (lines %s-%s)', [O[0], O[1]])) and
    TRegEx.IsMatch(R, PatronDeFormato(SF_READ_VARIAS_POR_SU_CLASE)), Copy(R, 1, 500));
  Check('L4 ...y con su clase, la suya', Iguales(Tramo_(LeeUno(Dic(['routine', 'TOtro.Guarda']))), O),
    Copy(LeeUno(Dic(['routine', 'TOtro.Guarda'])), 1, 200));
  R := LeeUno(Dic(['routine', 'TCaso.Pon']));
  Check('L4 una sobrecarga: las dos, y sus lineas sirven', Es(R, SR_READ_RUTINA_VARIAS_FMT) and
    (Veces('TCaso.Pon (lines', R) = 2), Copy(R, 1, 400));
  // (ROJO en la r14: aconsejaba "Send the name with its class", y con su clase daba el mismo READ-017)
  Check('L4 ...y no manda poner la clase, que ya va y no las separa: dice que son sobrecargas y que se leen por sus lineas',
    TRegEx.Match(R, PatronDeFormato(SF_READ_VARIAS_SOBRECARGAS)).Success and
    not TRegEx.Match(R, PatronDeFormato(SF_READ_VARIAS_POR_SU_CLASE)).Success, Copy(R, 1, 400));
  R := LeeUno(Dic(['routine', 'TCaso.Gurda']));
  Check('L5 mal escrito: dice el que se le parece', Es(R, SR_READ_RUTINA_NO_ESTA_FMT) and R.Contains('Is it TCaso.Guarda?'),
    Copy(R, 1, 300));
  R := LeeUno(Dic(['routine', 'SinCuerpo']));
  Check('L5 uno que solo se declara: no lo inventa', Es(R, SR_READ_RUTINA_NO_ESTA_FMT) and (Tramo_(R) = nil), Copy(R, 1, 300));
  for var K in [Dic(['fromline', 3]), Dic(['toline', 3]), Dic(['limit', 3]), Dic(['tail', 3])] do
  begin
    R := LeeUno(TJson.De(EnJson(Con(Dic(['routine', 'Guarda']), K))));
    Check(Format('L6 con %s: no se combina, y se dice', [K.Textos[0]]), Es(R, SR_READ_RUTINA_SOLA) and (Tramo_(R) = nil),
      Copy(R, 1, 200));
  end;
  R := Llama('delphi_read', ['path', Jaula + '\nota.md', 'routine', 'X'], 60);
  Check('L6 un .md no tiene rutinas', Es(R, SR_READ_RUTINA_NO_ES_PASCAL_FMT), Copy(R, 1, 200));
  Check('L6 symbol= y method= valen', Iguales(Tramo_(LeeUno(Dic(['symbol', 'TCaso.Guarda']))), Guarda) and
    Iguales(Tramo_(LeeUno(Dic(['method', 'TCaso.Guarda']))), Guarda), Copy(LeeUno(Dic(['symbol', 'TCaso.Guarda'])), 1, 200));
  var S := DeTodo('procedure Suelta;');
  R := LeeUno(Dic(['routine', 'Suelta']));
  var MLeido := TRegEx.Match(R, '\[READ-018\].*fromline=(\d+) and toline=(\d+)');
  Check(Format('L7 una de %s lineas: 400 y el tramo que falta', [S[2]]),
    Iguales(Tramo_(R), [S[0], IntToStr(StrToInt(S[0]) + 399), '400']) and MLeido.Success and
    (MLeido.Groups[2].Value = S[1]), Dice([Junta(Tramo_(R)), Junta(S), Cola(R, 200)]));
  if MLeido.Success then
  begin
    R := LeeUno(Dic(['fromline', StrToInt(MLeido.Groups[1].Value), 'toline', StrToInt(MLeido.Groups[2].Value)]));
    Check('L7 ...que se lee, hasta su end', Iguales(Tramo_(R), [IntToStr(StrToInt(S[0]) + 400), S[1], IntToStr(StrToInt(S[2]) - 400)]), Junta(Tramo_(R)));
  end;
  // dos variables de tipo rutina con su convencion: la segunda se tomaba por una rutina que no acababa nunca
  var Ifd: TArray<string> := ['unit UIf;', 'interface', 'procedure Cab(A: Integer);', 'implementation',
    'var P: function(A: Integer): Integer; stdcall; Q: procedure(B: Boolean); cdecl;', '{$IFDEF RARO}',
    'procedure Cab(A: string);', '{$ELSE}', 'procedure Cab(A: Integer);', '{$ENDIF}', 'begin', '  // aguja 1', 'end;',
    'procedure Rama;', '{$IFDEF RARO}', 'begin', '  // aguja 2', '{$ELSE}', 'begin', '  // aguja 3', '{$ENDIF}', 'end;',
    '{$IFDEF RARO}', 'procedure Oculta;', 'begin', '  // aguja 4', 'end;', '{$ENDIF}', 'procedure Ultima;', 'begin',
    '  // aguja 5', 'end;', 'end.'];
  Fi := Jaula + '\UIf.pas';
  EscribeCrudo(Fi, AUtf8(string.Join(#13#10, Ifd)));
  Check('L8 una cabecera en cada rama y el cuerpo comun: la de la rama que se lee, hasta su end',
    (EnIfTodo('Cab')[0] = Junta(['9', '13', '5'])), Junta(EnIfTodo('Cab')));
  Check('L8 un begin en cada rama', (EnIfTodo('Rama')[0] = Junta(['14', '22', '9'])),
    Junta(EnIfTodo('Rama')));
  Check('L8 una rutina entera en la otra rama', (EnIfTodo('Oculta')[0] = Junta(['24', '27', '4'])),
    Junta(EnIfTodo('Oculta')));
  Check('L8 ...y la de detras, en su sitio', (EnIfTodo('Ultima')[0] = Junta(['29', '32', '4'])),
    Junta(EnIfTodo('Ultima')));
  var H: TArray<string>;
  var J: TJson;
  Busca(H, J, R, ['root', Fi, 'query', 'aguja']);
  Check('L8 search: cada acierto con la suya', Iguales(DentroDe(H), ['Cab', 'Rama', 'Rama', 'Oculta', 'Ultima']), Junta(H));
  var Fc := Jaula + '\trozo.inc';
  EscribeCrudo(Fc, '// un trozo'#13#10'procedure DeInc;'#13#10'begin'#13#10'  Beep;'#13#10'end;'#13#10);
  R := Llama('delphi_read', ['path', Fc, 'routine', 'DeInc'], 60);
  Check('L9 un .inc, que no tiene unit', Iguales(Tramo_(R), [IntToStr(2), IntToStr(5), IntToStr(4)]), Copy(R, 1, 300));
  R := LeeUno(Dic(['routine', 'Doble']));
  var LaDoble := IndexStr('  function Doble(X: Integer): Integer;', Lineas_) + 1;
  Check('L9 una anidada: su linea y la de fuera', Es(R, SR_READ_RUTINA_NO_ESTA_FMT) and
    R.Contains(Format('%d (inside TCaso.Guarda)', [LaDoble])) and (Tramo_(R) = nil), Copy(R, 1, 400));
  R := LeeUno(Dic(['routine', 'SinCuerpo']));
  Check('L9 una que solo se declara: la linea de su declaracion',
    R.Contains(Format('at line %d:', [IndexStr('    procedure SinCuerpo; virtual; abstract;', Lineas_) + 1])), Copy(R, 1, 400));
  Check('(guarda) sin routine, como siempre', Iguales(Tramo_(LeeUno(Dic(['fromline', 2, 'toline', 4]))),
    [IntToStr(2), IntToStr(4), IntToStr(3)]), Copy(LeeUno(Dic(['fromline', 2, 'toline', 4])), 1, 200));
  var Fm := Otra('UMul.pas', ['unit UMul;', '', 'interface', '', '{$IF Defined(ANDROID) or', '     Defined(IOS) or',
    '     Defined(MACOS) or', '     Defined(LINUX) or', '     Defined(MSWINDOWS)}', 'const', '  X = 1;', '{$ENDIF}', '',
    'implementation', '', 'procedure Lee;', 'begin', '  Writeln(''lee'');', 'end;', '', 'procedure BorraTodo;', 'begin',
    '  Writeln(''borra'');', 'end;', '', 'end.']);
  Check('L11 tras una directiva de cinco lineas: cada rutina en su linea',
    Iguales(En(Fm, 'Lee'), [IntToStr(16), IntToStr(19), IntToStr(4)]) and
    Iguales(En(Fm, 'BorraTodo'), [IntToStr(21), IntToStr(24), IntToStr(4)]),
    Dice([Junta(En(Fm, 'Lee')), Junta(En(Fm, 'BorraTodo'))]));
  Check('L11 ...y cada acierto, en la suya', Iguales(Aciertos(Fm, 'Writeln'), ['Lee', 'BorraTodo']), Junta(Aciertos(Fm, 'Writeln')));
  var Fa := Otra('UAnd.pas', ['unit UAnd;', 'interface', 'implementation', '{$IFDEF ANDROID}',
    'procedure Pide(const A: string);', 'begin', '  if A = '''' then', '    Exit;', '  {$IFDEF DEBUG}', '  Writeln(''pide'');',
    '  {$ENDIF}', '  Writeln(''concede'');', 'end;', '{$ENDIF}', 'procedure Otra;', 'begin', '  Writeln(''otra'');', 'end;',
    'end.']);
  Check('L12 una de la otra rama con una directiva dentro: entera, hasta su end',
    Iguales(En(Fa, 'Pide'), [IntToStr(5), IntToStr(13), IntToStr(9)]), Junta(En(Fa, 'Pide')));
  Check('L12 ...y sus aciertos, todos suyos', Iguales(Aciertos(Fa, 'Writeln'), ['Pide', 'Pide', 'Otra']),
    Junta(Aciertos(Fa, 'Writeln')));
  var Fp := Otra('UPos.pas', ['unit UPos;', 'interface', 'implementation', '{$IFDEF POSIX}', 'function Nombre: string;',
    '{$IF defined(USE_LIBICU)}', 'begin', '  Result := ''icu'';', 'end;', '{$ELSEIF defined(MACOS)}', 'begin',
    '  Result := ''mac'';', 'end;', '{$ENDIF}', '', 'function Despues: Integer;', 'begin', '  Result := 1;', 'end;',
    '{$ENDIF POSIX}', 'procedure Activa;', 'begin', 'end;', 'end.']);
  Check('L12 la de detras de una con el cuerpo repartido en ramas, en la otra rama: sale, y en su sitio',
    Iguales(En(Fp, 'Despues'), [IntToStr(16), IntToStr(19), IntToStr(4)]) and
    Iguales(En(Fp, 'Activa'), [IntToStr(21), IntToStr(23), IntToStr(3)]),
    Dice([Junta(En(Fp, 'Despues')), Junta(En(Fp, 'Activa'))]));
  Check('L12 ...y el acierto de dentro es suyo', Iguales(Aciertos(Fp, 'Result := 1'), ['Despues']),
    Junta(Aciertos(Fp, 'Result := 1')));
  Busca(H, J, R, []);
  var Esperado: TArray<string> := nil;
  for var Num in ConTotal(1, Length(Lineas_)) do
    Esperado := Esperado + [Num + ' ' + (if MatchStr(Num, ConTotal(StrToInt(Guarda[0]), StrToInt(Guarda[1]))) then 'TCaso.Guarda'
      else if MatchStr(Num, ConTotal(StrToInt(O[0]), StrToInt(O[1]))) then 'TOtro.Guarda' else '')];
  Check('S1 search: in en cada acierto de una rutina y en ninguno de fuera (ROJO en la 1.37: sin in)',
    Iguales(H, Esperado) and (Length(LosQue(DentroDe(H), function(const X: string): Boolean
begin
  Result := X = 'TCaso.Guarda';
end)) > 1) and MatchStr('', DentroDe(H)), Dice([Junta(H), Junta(Esperado)]));
  Busca(H, J, R, ['root', Jaula, 'pattern', '*.dfm;*.md']);
  Check('S1 (guarda) en un .dfm y en un .md, sin in', Iguales(DentroDe(H), ['', '']), Copy(R, 1, 300));
  Busca(H, J, R, ['routine', 'TCaso.Guarda']);
  Check('S2 search routine= en un fichero: solo los de dentro', Iguales(LineasDe(H), ConTotal(StrToInt(Guarda[0]), StrToInt(Guarda[1]))) and (J['total'].Num = Length(H)),
  Dice([Junta(H), Copy(R, 1, 200)]));
  Busca(H, J, R, ['root', Jaula, 'routine', 'Guarda']);
  Check('S2 ...en una carpeta y por el nombre a secas: los de las dos clases', Iguales(LineasDe(H), ConTotal(StrToInt(Guarda[0]), StrToInt(Guarda[1])) + ConTotal(StrToInt(O[0]), StrToInt(O[1]))), Dice([Junta(H), Copy(R, 1, 200)]));
  Busca(H, J, R, ['routine', 'TCaso.Guarda', 'query', '^\s*Total\s*:=', 'regex', True]);
  Check('S2 ...y con una expresion', Length(H) = 2, Dice([Junta(H), Copy(R, 1, 300)]));
  for N in ['procedure TCaso.Guarda;', 'TCaso.Guarda(A: Integer)', 'tcaso.guarda'] do
  begin
    var H2: TArray<string>;
    Busca(H2, J, R, ['root', Jaula, 'routine', N]);
    Check(Format('S2 ...escrito %s, como en delphi_read', [Repr(N)]),
      Length(H2) = Length(ConTotal(StrToInt(Guarda[0]), StrToInt(Guarda[1]))),
      Dice([Junta(H2), Copy(R, 1, 300)]));
  end;
  Busca(H, J, R, ['root', Jaula, 'routine', 'NoEsta']);
  Check('S3 una que no esta en ninguno: SEARCH-012', (H = nil) and Es(J['routineNote'].Txt, SN_SEARCH_RUTINA_NO_ESTA_FMT),
    Copy(R, 1, 400));
  Busca(H, J, R, ['routine', 'TCaso.Guarda', 'query', 'nadaQueVer']);
  Check('S3 (guarda) la rutina esta y el texto no: total 0 sin esa nota', (J['total'].Num = 0) and (H = nil) and
    not J.Trae('routineNote'), Copy(R, 1, 300));
  // L10 y S4
  var G := Jaula + '\UGlobal.pas';
  var LG: TArray<string> := ['unit UGlobal;', 'interface', 'type', '  TFicha = class', '    procedure Limpiar;', '  end;',
    'procedure Limpiar;', 'implementation', 'procedure TFicha.Limpiar;', 'begin', '  // aguja de la clase', 'end;',
    'procedure Limpiar;', 'begin', '  // aguja global', 'end;', 'end.'];
  EscribeCrudo(G, AUtf8(string.Join(#13#10, LG + [''])));
  R := LeeUno(Dic(['path', G, 'routine', 'Limpiar']));
  Check('L10 la global, y el metodo que se llama igual, dicho con sus lineas (ROJO)',
    Iguales(Tramo_(R), [IntToStr(13), IntToStr(16), IntToStr(4)]) and Es(R, SN_READ_RUTINA_OTRAS_FMT) and
    R.Contains('TFicha.Limpiar (lines 9-12)'), Copy(R, 1, 500));
  R := LeeUno(Dic(['path', G, 'routine', 'TFicha.Limpiar']));
  Check('L10 ...y con su clase, el metodo, sin esa nota', Iguales(Tramo_(R), [IntToStr(9), IntToStr(12), IntToStr(4)]) and
    NoEs(R, SN_READ_RUTINA_OTRAS_FMT), Copy(R, 1, 400));
  R := LeeUno(Dic(['routine', 'Suelta']));
  Check('L10 (guarda) una global sin otra de su nombre, sin la nota', (Tramo_(R) <> nil) and NoEs(R, SN_READ_RUTINA_OTRAS_FMT),
    Copy(R, 1, 300));
  Busca(H, J, R, ['root', G, 'routine', 'Limpiar', 'query', 'aguja']);
  Check('S4 search routine=Limpiar: en la global y en el metodo, cada uno con su in (ROJO)',
    Iguales(H, ['11 TFicha.Limpiar', '15 Limpiar']), Dice([Junta(H), Copy(R, 1, 400)]));
  // S5: lo que routine= no mira, dicho
  D9 := Jaula + '\b9';
  CreaCarpeta(D9);
  U9('UA', ['procedure TFoo.Apunta;', 'begin', '  // aguja9 A', 'end;', 'procedure TFoo.Otra;', 'begin', 'end;']);
  U9('UB', ['procedure TFoo.Otra;', '  procedure Apunta;', '  begin', '    // aguja9 B anidada', '  end;', 'begin',
    '  Apunta;', 'end;']);
  U9('UD', ['{$IFDEF ANDROID}', 'procedure TFoo.Apunta;', 'begin', '  // aguja9 D android', '{$ELSE}',
    'procedure TFoo.Apunta;', 'begin', '  // aguja9 D win', '{$ENDIF}', 'end;']);
  U9('UF', ['{$IFDEF ANDROID}', 'procedure TFoo.Apunta(A: Integer);', '{$ELSE}', 'procedure TFoo.Apunta;', '{$ENDIF}', 'begin',
    '  // aguja9 F comun', 'end;']);
  Busca(H, J, R, ['root', D9, 'routine', 'Apunta', 'query', 'aguja9']);
  var Nota := J['notSearchedNote'].Txt;
  Check('S5 una anidada en otra y media rama sin delimitar: dichas, con su fichero y su linea (ROJO: 3 aciertos y ni ' +
      'una nota)', (Length(H) = 3) and Es(Nota, SN_SEARCH_RUTINA_SIN_MIRAR_FMT) and Nota.StartsWith('[SEARCH-013] 2 file') and
    Nota.Contains('UB.pas:10 (inside TFoo.Otra)') and Nota.Contains('UD.pas:10'), Copy(R, 1, 800));
  Check('S5 ...y dos cabeceras, una por rama, con un cuerpo comun, no: ese cuerpo se miro', (Veces('.pas:', Nota) = 2) and
    not Nota.Contains('UF.pas') and not Nota.Contains('UA.pas'), Nota);
  Busca(H, J, R, ['root', D9, 'routine', 'TFoo.Apunta', 'query', 'aguja9']);
  Nota := J['notSearchedNote'].Txt;
  Check('S5 ...pedida con su clase: la de la media rama si, y la anidada, que no es de esa clase, no',
    Nota.Contains('UD.pas:10') and not Nota.Contains('UB.pas'), Copy(R, 1, 800));
  Busca(H, J, R, ['root', D9, 'routine', 'Otra', 'query', 'aguja9']);
  Check('S5 (guarda) sin ninguna que no se mire, sin la nota', (Length(H) = 1) and not J.Trae('notSearchedNote'),
    Copy(R, 1, 400));
  // ...y la media rama de una rutina GLOBAL, que no lleva clase: tambien se dice (rev8 de la 1.38: ROJO contra d2cf0e4f - solo
  // se decia la que iba con su clase); su declaracion del interface, que no tiene cuerpo, no
  var DG := Jaula + '\b9g';
  CreaCarpeta(DG);
  EscribeCrudo(DG + '\UG.pas', AUtf8(string.Join(#13#10,
    ['unit UG;', 'interface', 'procedure Apunta;', 'implementation', '{$IFDEF ANDROID}', 'procedure Apunta;', 'begin',
    '  // aguja9 G android', '{$ELSE}', 'procedure Apunta;', 'begin', '  // aguja9 G win', '{$ENDIF}', 'end;', 'end.', ''])));
  Busca(H, J, R, ['root', DG, 'routine', 'Apunta', 'query', 'aguja9']);
  Nota := J['notSearchedNote'].Txt;
  Check('S5 la media rama de una rutina global: dicha, con su linea, y la declaracion del interface no', (Length(H) = 1) and
    Es(Nota, SN_SEARCH_RUTINA_SIN_MIRAR_FMT) and Nota.Contains('UG.pas:6') and (Veces('.pas:', Nota) = 1), Copy(R, 1, 800));
  // ...y de una simple DECLARACION de detras del implementation, no: no hay cuerpo que mirar (rev11 de la 1.38: ROJO contra
  // 96523b8a - se decia de estas cuatro, por un "begin" o un "asm" que eran trozo de otro nombre)
  var Cuerpo: TArray<string> := ['procedure TCosa.Apunta;', 'begin', '  // aguja9 C', 'end;'];
  var Clase: TArray<string> := ['type', '  TCosa = class', '    procedure Apunta;', '    %s', '  end;'];
  for var Num := 0 to 3 do
  begin
    var CualEs: TArray<string> := ['un metodo de una clase del implementation, delante de BeginUpdate', '...delante de HasMore',
      '...en un programa', 'un forward'];
    var Ls: TArray<string>;
    if Num = 3 then
      Ls := ['unit UC4;', 'interface', 'implementation', 'procedure Apunta; forward;', 'const', '  MarcaDeBegin = 1;',
        'procedure Otra;', 'begin', '  Apunta;', 'end;', 'procedure Apunta;', 'begin', '  // aguja9 C', 'end;', 'end.', '']
    else
    begin
      if Num = 2 then
        Ls := ['program PC3;']
      else
        Ls := [Format('unit UC%d;', [Num + 1]), 'interface', 'implementation'];
      Ls := Ls + Clase + Cuerpo;
      if Num = 1 then
        Ls := Ls + ['function TCosa.HasMore: Boolean;', 'begin', 'end;', 'end.', '']
      else
        Ls := Ls + ['procedure TCosa.BeginUpdate;', 'begin', 'end;'];
      if Num = 2 then
        Ls := Ls + ['begin'];
      if Num <> 1 then
        Ls := Ls + ['end.', ''];
    end;
    var Suya := Jaula + Format('\b9d%d', [Num]);
    CreaCarpeta(Suya);
    EscribeCrudo(Suya + '\' + (if Num = 2 then 'PC3.dpr' else Format('UC%d.pas', [Num + 1])), AUtf8(string.Join(#13#10, Ls)
      .Replace('%s', (if Num = 1 then 'function HasMore: Boolean;' else 'procedure BeginUpdate;'))));
    Busca(H, J, R, ['root', Suya, 'routine', 'Apunta', 'query', 'aguja9']);
    Check(Format('S5 %s: su cuerpo se mira, y de su declaracion no se dice nada', [CualEs[Num]]), (Length(H) = 1) and
      not J.Trae('notSearchedNote'), Copy(R, 1, 500));
  end;
  // L13: las cabeceras de READ-016
  var LW: TArray<string> := ['unit UMuchas;', 'interface', 'type'];
  for var I := 1 to 12 do
    LW := LW + [Format('  TC%d = class', [I]), '    function WaitFor: Integer;', '  end;'];
  LW := LW +
    ['implementation', '{$IFDEF POSIX}', 'function TC12.WaitFor: Integer;', '{$IF Defined(LINUX)}', 'begin', '  Result := 1;',
    'end;', '{$ENDIF}', '{$IFDEF MACOS}', 'begin', '  Result := 2;', 'end;', '{$ENDIF}', '{$ENDIF}', 'end.'];
  var Fw := Otra('UMuchas.pas', LW);
  R := Llama('delphi_read', ['path', Fw, 'routine', 'TC12.WaitFor'], 60);
  Check('L13 trece cabeceras de ese nombre: primero la escrita con la clase pedida, y dice que deja tres (ROJO: las ' +
      'diez primeras)', Es(R, SR_READ_RUTINA_NO_ESTA_FMT) and
    R.Contains(Format('at line %d, ', [IndexStr('function TC12.WaitFor: Integer;', LW) + 1])) and R.Contains('(and 3 more)'),
    Copy(R, 1, 500));
  // L14: formas que compilan y descuadraban el corte (rev6 de la 1.38, medido con dcc64: ROJO contra d2cf0e4f)
  DOS := ['procedure Dos;', 'begin', '  Writeln(''dos'');', 'end;'];
  var LosQue1: TArray<string> := ['una palabra de bloque tras un punto, por OLE (Range.Case, Range.End)',
    'un par Begin / End por OLE', 'un record local de un metodo anonimo', 'un var en linea de tipo record'];
  var LosNombre1: TArray<string> := ['URutCase', 'URutBegin', 'URutAnon', 'URutVar'];
  var LosUno1: TArray<TArray<string>> := [['procedure Uno(const Word: OleVariant);', 'begin',
    '  Word.Selection.Range.Case := 1;', '  Writeln(Word.Selection.Range.End);', 'end;'],
    ['procedure Uno(const Obj: OleVariant);', 'begin', '  Obj.Begin;', '  Obj.End;', 'end;'],
    ['procedure Uno;', 'begin', '  TThread.Queue(nil,', '    procedure', '    type', '      TPar = record',
    '        A, B: Integer;', '      end;', '    var', '      P: TPar;', '    begin', '      P.A := 1;', '      Writeln(P.A);',
    '    end);', 'end;'], ['procedure Uno;', 'begin', '  var R: record', '    A, B: Integer;', '  end;', '  R.A := 1;',
    '  Writeln(R.A);', 'end;']];
  for var N1 := 0 to 3 do
  begin
    Que := LosQue1[N1];
    Nombre := LosNombre1[N1];
    var Uno := LosUno1[N1];
    var Suyo: TArray<string>;
    var DeVerdad: TArray<string>;
    var DosLeido: TArray<string>;
    var LineaDos: Integer;
    Corte(Suyo, DeVerdad, DosLeido, LineaDos, Nombre, Uno);
    Check(Format('L14 %s: la rutina sale entera, hasta su end, y la de detras se encuentra', [Que]),
      Iguales(Suyo, DeVerdad) and (DosLeido <> nil) and (DosLeido[0] = IntToStr(LineaDos)) and (DosLeido[2] = '4'),
      Dice([Junta(Suyo), Junta(DeVerdad), Junta(DosLeido)]));
  end;
end;

initialization
  Apunta('rutina_por_nombre_138', '1.38: una rutina por su nombre', TRutinaPorNombre138);

end.
