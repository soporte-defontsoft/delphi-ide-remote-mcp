unit Bat.RegexSueltos129;

{ 1.29 (EH8 del revisor del paisaje): la expresion del agente se buscaba con PCRE_NO_UTF8_CHECK, que pide
  un texto UTF-16 valido. Un fuente UTF-16 trae sus sustitutos sueltos tal cual (delphi_read los cuenta como
  corrupcion, U+FFFD) y PCRE juntaba dos sueltos como si fueran una pareja: '[^a]X' no encontraba una linea y en
  otra daba una posicion de mas (medido el 7-nov-2026 contra 958be0fe). Ahora cada suelto se busca como
  U+FFFD, uno por uno, y las posiciones son las del texto.

    X1 '[^a]X': las tres lineas, cada una en su posicion (un suelto, dos seguidos, un emoji entero)
    X2 control: la busqueda literal da las mismas posiciones de la X
    X3 '.' se come UN suelto: 'o.X' casa en la linea del suelto
    X4 el servidor sigue vivo

  De tests\python\test_regex_sueltos_129.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba;

type
  TRegexSueltos129 = class(TPrueba)
  strict private
    procedure Busca(out ASale1: TArray<string>; out ASale2: string; const Q: string; Rx: Boolean);
  public
    procedure Mide; override;
  end;

procedure TRegexSueltos129.Busca(out ASale1: TArray<string>; out ASale2: string; const Q: string; Rx: Boolean);
begin
  var R := Llama('delphi_search', ['root', Jaula, 'query', Q, 'regex', Rx, 'pattern', '*.pas']);
  var J := TJson.De(R);
  ASale1 := Cada(J.Hondo(['folders', 'files', 'hits']), function(const H: TJson): string
begin
  Result := Junta([H['line'].Txt, H['character0'].Txt]);
end);
  ASale2 := R;
end;

{ Miro el fichero, y la palabra entera no esta: son trescientas mil letras seguidas. }
function LaMiro(const AResp: string): Boolean;
begin
  var J := TJson.De(AResp);
  Result := not Fallo(AResp) and (J['filesScanned'].Num = 1) and (J['total'].Num = 0);
end;

procedure TRegexSueltos129.Mide;
begin
  var Lineas_: TArray<string> := ['uno'#$D800'X fin', 'dos '#$D800#$D800'XY', 'tres ' + #$D83D#$DE00 + 'X', 'cuatro'#$D800];
  EscribeCrudo(Jaula + '\u16.pas', 'ÿþ' + AUtf16(string.Join(#13#10, Lineas_)));
  Arranca([], 60);
  var Hits: TArray<string>;
  var R: string;
  Busca(Hits, R, '[^a]X', True);
  Check('X1 [^a]X: las tres lineas en su posicion (un suelto, dos seguidos, un emoji). ROJO contra 958be0fe: falta la ' +
      'primera y la segunda sale una antes', Iguales(Hits,
    [Junta([IntToStr(1), IntToStr(3)]), Junta([IntToStr(2), IntToStr(5)]), Junta([IntToStr(3), IntToStr(5)])]),
    Dice([Junta(Hits), Copy(R, 1, 200)]));
  var Literal: TArray<string>;
  Busca(Literal, R, 'X', False);
  var Regex: TArray<string>;
  var R2: string;
  Busca(Regex, R2, 'X', True);
  Check('X2 control: la X literal y por regex en las mismas posiciones', Iguales(Literal, Regex) and
    Iguales(Regex, [Junta([IntToStr(1), IntToStr(4)]), Junta([IntToStr(2), IntToStr(6)]), Junta([IntToStr(3), IntToStr(7)])]),
    Dice([Junta(Literal), Junta(Regex)]));
  Busca(Hits, R, 'o.X', True);
  Check('X3 "." se come UN sustituto suelto', Iguales(Hits, [Junta([IntToStr(1), IntToStr(2)])]),
    Dice([Junta(Hits), Copy(R, 1, 200)]));
  Check('X4 el servidor sigue vivo', not Fallo(Llama('delphi_list', ['root', Jaula])));
  // X5 (revisor de regresiones de la 1.29): la limpieza de sueltos recorria la linea ENTERA en cada busqueda, y wholeword
  // busca otra vez en la misma linea por cada coincidencia que rechaza: cuadratico en una linea larga
  EscribeDos(Jaula + '\larga.pas', StringOfChar('a', 300000));
  var T0 := Segundos;
  R := Llama('delphi_search', ['root', Jaula, 'query', 'a', 'regex', True, 'wholeword', True, 'pattern', 'larga.pas'], 180);
  var Dt := Segundos - T0;
  Check('X5 regex + wholeword en una linea de 300.000 caracteres: lineal (< 20 s)', (Dt < 20) and LaMiro(R),
    Format('%.1f s | %s', [Dt, Copy(R, 1, 160)]));
  // X6: el camino literal plegaba la linea entera en cada vuelta (7 s en 100.000 caracteres, x4 al doblarla)
  T0 := Segundos;
  R := Llama('delphi_search', ['root', Jaula, 'query', 'a', 'regex', False, 'wholeword', True, 'pattern', 'larga.pas'], 180);
  Dt := Segundos - T0;
  Check('X6 busqueda literal + wholeword en la misma linea: lineal (< 20 s)', (Dt < 20) and LaMiro(R),
    Format('%.1f s | %s', [Dt, Copy(R, 1, 160)]));
end;

initialization
  Apunta('regex_sueltos_129', 'regex con sustitutos sueltos (1.29)', TRegexSueltos129);

end.
