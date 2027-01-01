unit Bat.CuarentenaPuerta1184;

{ 2t de la 1.18.x (1.18.4): la cuarentena de delphi_upload (un fichero cuyo
  sha final no casa) movia y borraba con primitivas crudas sobre un destino
  DERIVADO que la puerta no habia visto: la puerta del upload juzgaba <nombre>,
  no <nombre>.corrupt. Desde la A de la 1.19.2 la subida mala ya no va a un
  <nombre>.corrupt al lado: va a la PAPELERA, sellada en su cajon (corrupt), por
  el nombrador de las copias, que pasa la puerta de escribir sobre la ruta real
  (TrashPathFor). Lo que esta bateria protege sigue igual: la cuarentena solo
  escribe donde la puerta aprobo.

    Q1 un <nombre>.corrupt de ReadOnlyPaths (de antes): la cuarentena ni lo toca
       ni lo usa; la subida mala va a la papelera
    Q2 control: dos subidas malas, dos copias selladas en el cajon de lo
       corrupto, y nada al lado (F3 de test_round9)
    Q3 la papelera de solo lectura (ReadOnlyPaths): la cuarentena no escribe
       alli; el malo se queda con su nombre y el error lo dice: UPLOAD-012

  De tests\python\test_cuarentena_puerta_1184.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, Lsp.Papelera, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TCuarentenaPuerta1184 = class(TPrueba)
  strict private
    function Lanza(const Solo: string = ''): TCliente;
    function Sube(const S: TCliente; const Ruta: string; const Datos: string): TJson;
  public
    procedure Mide; override;
  end;

function TCuarentenaPuerta1184.Lanza(const Solo: string = ''): TCliente;
begin
  if Solo <> '' then
    Result := Arranca(['DELPHI_MCP_READONLY_PATHS=' + Solo], 120)
  else
    Result := Arranca([], 120);
end;

function TCuarentenaPuerta1184.Sube(const S: TCliente; const Ruta: string; const Datos: string): TJson;
var
  R: string;
begin
  // a trozos: con el fichero entero en una llamada no se escribe nada y no hay cuarentena que medir (UPLOAD-015, 1.22.0)
  for var A in SubidaEnDos(Ruta, Datos, StringOfChar('0', 64)) do
  begin
    R := S.Call('delphi_upload', A);
  end;
  try
    Exit(TJson.Cargado(R));
  except
    Exit(TJson.De(EnJson(Obj(['texto', R]))));
  end;
end;

procedure TCuarentenaPuerta1184.Mide;
begin
  // Q1: un .corrupt de antes, declarado de solo lectura
  var D1 := Jaula + '\q1';
  CreaCarpeta(D1);
  var F1 := D1 + '\q1.bin';
  var Q1 := F1 + '.corrupt';
  EscribeCrudo(Q1, 'PROTEGIDO');
  var S := Lanza(Q1);
  var J := Sube(S, F1, 'MALO');
  // (revisor de baterias, 18-oct-2026) desde la A de la 1.19.2 la cuarentena ya no compone <nombre>.corrupt: que no lo toque
  // no puede fallar y queda de guarda; lo que mide es que la subida mala va a la PAPELERA (la proteccion de lo de solo lectura
  // la mide Q3)
  Check('Q1 la subida mala va a la papelera (y un .corrupt de antes, de solo lectura, sigue)', (Crudo(Q1) = 'PROTEGIDO') and
    not Existe(F1) and J.Trae('quarantined') and Iguales(Cada(Copias(D1, 'q1.bin', CAJON_CORRUPTOS), function(C: string): string
begin
  Result := Crudo(C);
end), ['MALO']), Dice([Crudo(Q1), Existe(F1), Copy(J.Txt, 1, 300)]));
  // Q2: control, sin nada protegido
  var D2 := Jaula + '\q2';
  CreaCarpeta(D2);
  var F2 := D2 + '\q2.bin';
  S := Lanza;
  Sube(S, F2, 'AAA');
  J := Sube(S, F2, 'BBB');
  var LasCopias := Ordena(Cada(Copias(D2, 'q2.bin', CAJON_CORRUPTOS), function(C: string): string
begin
  Result := Crudo(C);
end));
  Check('Q2 control: dos subidas malas, dos copias en el cajon de lo corrupto y nada al lado', J.Trae('quarantined') and
    Iguales(LasCopias, ['AAA', 'BBB']) and not Existe(F2) and not Existe(F2 + '.corrupt'),
    Dice([Copy(J.Txt, 1, 300), Junta(LasCopias)]));
  // Q3: la papelera de esa carpeta, de solo lectura
  var D3 := Jaula + '\q3';
  CreaCarpeta(D3 + '\' + PAPELERA);
  var F3 := D3 + '\q3.bin';
  S := Lanza(D3 + '\' + PAPELERA);
  J := Sube(S, F3, 'MALO');
  Check('Q3 la papelera de solo lectura: la cuarentena no escribe alli, el malo se queda con su nombre (UPLOAD-012)',
    Es(J['error'].Txt, SR_UPLOAD_SHA_MISMATCH_SIN_CUARENTENA_FMT) and not J.Trae('quarantined') and (Crudo(F3) = 'MALO') and
    (Copias(D3, 'q3.bin', CAJON_CORRUPTOS) = nil), Copy(J.Txt, 1, 300));
end;

initialization
  Apunta('cuarentena_puerta_1184', 'puerta de la cuarentena del upload 1184', TCuarentenaPuerta1184);

end.
