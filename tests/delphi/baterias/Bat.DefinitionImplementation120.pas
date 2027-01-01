unit Bat.DefinitionImplementation120;

{ delphi_definition kind=implementation (1.20, Hermes en la VM 13.2 y medido aqui en
  13.1): la descripcion decia "DelphiLSP answers it like declaration - measured", y la
  peticion textDocument/implementation contesta, sobre una LLAMADA, la declaracion del
  metodo que la CONTIENE (ShowMessage dentro de TFormMain.Greet -> Greet): otra cosa que
  el simbolo pedido. La implementacion de un simbolo es su cuerpo, lo que da definition:
  desde la 1.20 kind=implementation es definition.

    D1 definition de una llamada a una rutina de otra unidad: su cuerpo (UComun)
    D2 kind=implementation: lo MISMO que D1, nunca el metodo que contiene la llamada
       (ROJO en 3cc31fc: UsoZ.pas, la cabecera de Llama)
    D3 kind=declaration: la de la interface de UComun
    D4 kind=declaration desde la CABECERA del cuerpo de Saluda: la de la interface (1.22.1; ROJO
       contra la 1.22.0: el cuerpo - definition ya es la declaracion y la cadena seguia al cuerpo)
    D5 lo mismo con un metodo, TFoo.Bar: su declaracion en la clase (ROJO igual)
    D6 control: kind=declaration desde la propia declaracion de la interface, ella misma
    D10 (V1 de la 1.41) el range de una respuesta es el nombre: empieza en su primera letra y acaba detras de la ultima.
       ROJA contra la 1.40.0: acababa donde empezaba, un rango vacio
    D7 definition (y kind=implementation) desde la CABECERA del cuerpo: el cuerpo, que es lo que promete la
       descripcion; el motor contesta ahi la declaracion (Mistral por Hermes, 24-dic-2026; ROJAS contra la 1.37.0)
    D8 lo mismo con un metodo, TFoo.Bar, y con la segunda de dos sobrecargas (ROJAS igual), esta con su rango entero
    D9 controles: desde la declaracion, el cuerpo; desde un parametro de esa cabecera, el parametro

  De tests\python\test_definition_implementation_120.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba;

{$TEXTBLOCK LF}

type
  TDefinitionImplementation120 = class(TPrueba)
  strict private
    Uso: string;
    procedure Destino(out ASale1: string; out ASale2: TJson; out ASale3: TJson; const Kind: string);
  public
    procedure Mide; override;
  end;

procedure TDefinitionImplementation120.Destino(out ASale1: string; out ASale2: TJson; out ASale3: TJson; const Kind: string);
begin
  var Args := Obj(['path', Uso, 'line', 7, 'character', 4]);
  if Kind <> '' then
    Anade(Args, ['kind', Kind]);
  var J := TJson.De(Llama('delphi_definition', Args, 300));
  ASale1 := ExtractFileName(J['path'].Txt);
  ASale2 := J['line0'];
  ASale3 := J;
end;

procedure TDefinitionImplementation120.Mide;
var
  Caso: string;
  Col: Integer;
  Esperada: Integer;
  J: TJson;
  Linea: Integer;
  Path: string;
begin
  Arranca([], 300);
  var D := Jaula + '\p';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'P', 'dir', D]);
  var Dproj := D + '\P.dproj';
  var Comun := D + '\UComun.pas';
  Uso := D + '\UsoZ.pas';
  // UComun: 0 unit, 1 interface, 2 procedure Saluda;, 3 implementation, 4 procedure Saluda;
  EscribeDos(Comun, '''
    unit UComun;
    interface
    procedure Saluda;
    implementation
    procedure Saluda;
    begin
    end;
    end.

    ''');
  // UsoZ: la llamada a Saluda en la linea 0-based 7, columna 2..7
  EscribeDos(Uso, '''
    unit UsoZ;
    interface
    procedure Llama;
    implementation
    uses UComun;
    procedure Llama;
    begin
      Saluda;
    end;
    end.

    ''');
  var Clase := D + '\UClaseZ.pas';
  // UClaseZ: 5 la declaracion de Bar en la clase, 8 la cabecera de su cuerpo (Bar en la col 14)
  EscribeDos(Clase, '''
    unit UClaseZ;
    interface
    type
      TFoo = class
      public
        function Bar(A: Integer): Integer;
      end;
    implementation
    function TFoo.Bar(A: Integer): Integer;
    begin
      Result := A + 1;
    end;
    end.

    ''');
  var Sobre := D + '\USobreZ.pas';
  // USobreZ: 2 y 3 las declaraciones, 5 el cuerpo de la primera, 8 el de la segunda
  EscribeDos(Sobre, '''
    unit USobreZ;
    interface
    procedure Pon(A: Integer); overload;
    procedure Pon(const A: string); overload;
    implementation
    procedure Pon(A: Integer);
    begin
    end;
    procedure Pon(const A: string);
    begin
    end;
    end.

    ''');
  for var U in [Uso, Comun, Clase, Sobre] do
    Llama('delphi_config', ['command', 'add-unit', 'project', Dproj, 'path', U]);
  Llama('delphi_hover', ['path', Uso, 'line', 7, 'character', 4], 300);
  var F1: string;
  var L1: TJson;
  var J1: TJson;
  Destino(F1, L1, J1, '');
  Check('D1 definition de la llamada: el cuerpo de Saluda en UComun (linea0 4)', (F1 = 'UComun.pas') and (L1.Num = 4),
    Copy(J1.Txt, 1, 300));
  var F2: string;
  var L2: TJson;
  var J2: TJson;
  Destino(F2, L2, J2, 'implementation');
  // (revisor de baterias de la 1.27) con D1 caido, dos respuestas vacias eran "iguales" (('', None)): el destino es el de D1,
  // en UComun
  Check('D2 kind=implementation = definition, no el metodo que contiene la llamada', Iguales([F2, L2.Txt], [F1, L1.Txt]) and
    (F2 = 'UComun.pas'), Copy(J2.Txt, 1, 300));
  var F3: string;
  var L3: TJson;
  var J3: TJson;
  Destino(F3, L3, J3, 'declaration');
  Check('D3 kind=declaration: la de la interface de UComun (linea0 2)', (F3 = 'UComun.pas') and (L3.Num = 2),
    Copy(J3.Txt, 1, 300));
  // D10: el texto que abarca el range de la respuesta, en su fichero ('' si es vacio o de varias lineas)
  var Nombrado: TFunc<TJson, string, string> := function(J: TJson; AFichero: string): string
    begin
      Result := '';
      var De := J['range']['start'];
      var A := J['range']['end'];
      if De.Algo and (De['line'].Num = A['line'].Num) then
        Result := Copy(Lineas(TalCual(AFichero))[Trunc(De['line'].Num)], Trunc(De['character'].Num) + 1,
          Trunc(A['character'].Num - De['character'].Num));
    end;
  Check('D10 el range de definition y el de declaration son el nombre, Saluda (ROJA contra la 1.40.0: vacios)',
    (Nombrado(J1, Comun) = 'Saluda') and (Nombrado(J3, Comun) = 'Saluda'), Dice([J1['range'].Txt, J3['range'].Txt]));
  var DeMetodo := TJson.De(Llama('delphi_definition', ['path', Clase, 'line', 8, 'character', 15, 'kind', 'declaration'], 300));
  Check('D10 ...y el de un metodo, Bar, dentro de su clase', Nombrado(DeMetodo, Clase) = 'Bar', DeMetodo['range'].Txt);
  var LosCaso1: TArray<string> := ['D4 desde la cabecera del cuerpo de Saluda', 'D5 desde la cabecera del cuerpo de TFoo.Bar',
    'D6 control: desde la declaracion de Saluda'];
  var LosPath1: TArray<string> := [Comun, Clase, Comun];
  var LosLinea1: TArray<Integer> := [4, 8, 2];
  var LosCol1: TArray<Integer> := [12, 15, 12];
  var LosEsperada1: TArray<Integer> := [2, 5, 2];
  for var N1 := 0 to 2 do
  begin
    Caso := LosCaso1[N1];
    Path := LosPath1[N1];
    Linea := LosLinea1[N1];
    Col := LosCol1[N1];
    Esperada := LosEsperada1[N1];
    J := TJson.De(Llama('delphi_definition', ['path', Path, 'line', Linea, 'character', Col, 'kind', 'declaration'], 300));
    Check(Format('%s: kind=declaration da la declaracion (linea0 %d)', [Caso, Esperada]),
      (ExtractFileName(J['path'].Txt) = ExtractFileName(Path)) and (J['line0'].Num = Esperada), Copy(J.Txt, 1, 300));
  end;
  var LosCaso2: TArray<string> := ['D7 desde la cabecera del cuerpo de Saluda, definition', 'D7 ...y kind=implementation',
    'D8 desde la cabecera del cuerpo de TFoo.Bar', 'D8 ...y desde la de la segunda sobrecarga',
    'D9 control: desde la declaracion de Saluda', 'D9 control: desde la declaracion de la segunda sobrecarga',
    'D9 control: desde el parametro A de la cabecera de TFoo.Bar'];
  var LosPath2: TArray<string> := [Comun, Comun, Clase, Sobre, Comun, Sobre, Clase];
  var LosLinea2: TArray<Integer> := [4, 4, 8, 8, 2, 3, 8];
  var LosCol2: TArray<Integer> := [12, 12, 15, 11, 12, 11, 18];
  var LosKind2: TArray<string> := ['', 'implementation', '', '', '', '', ''];
  var LosEsperada2: TArray<Integer> := [4, 4, 8, 8, 4, 8, 8];
  for var N2 := 0 to 6 do
  begin
    Caso := LosCaso2[N2];
    Path := LosPath2[N2];
    Linea := LosLinea2[N2];
    Col := LosCol2[N2];
    var Kind := LosKind2[N2];
    Esperada := LosEsperada2[N2];
    var Args := Obj(['path', Path, 'line', Linea, 'character', Col]);
    if Kind <> '' then
      Anade(Args, ['kind', Kind]);
    J := TJson.De(Llama('delphi_definition', Args, 300));
    var Nombre: string;
    if Caso.Contains('parametro') then
      Nombre := 'A'
    else
      Nombre := PorClave([TJson.De(EnJson(Obj(['k', Comun, 'v', 'Saluda']))), TJson.De(EnJson(Obj(['k', Clase, 'v', 'Bar']))),
        TJson.De(EnJson(Obj(['k', Sobre, 'v', 'Pon'])))], 'k', 'v')[Path].Txt;
    Check(Format('%s: linea0 %d, %s', [Caso, Esperada, Nombre]), (ExtractFileName(J['path'].Txt) = ExtractFileName(Path)) and
      (J['line0'].Num = Esperada) and (J['name'].Txt = Nombre), Copy(J.Txt, 1, 300));
    // de un metodo el motor da la posicion, sin rango
    if (Path = Sobre) and (Kind = '') and (Linea = 8) then
    begin
      var Fin := J['range']['end']['line'];
      Check('D8 ...con el rango del cuerpo entero, no solo su cabecera', Fin.Num > Esperada, Copy(J.Txt, 1, 300));
    end;
  end;
end;

initialization
  Apunta('definition_implementation_120', 'definition kind=implementation es definition 120', TDefinitionImplementation120);

end.
