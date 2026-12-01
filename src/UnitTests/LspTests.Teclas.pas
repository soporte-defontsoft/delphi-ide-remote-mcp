unit LspTests.Teclas;

{ Las teclas por NOMBRE que promete delphi_desktop (Lsp.Texts.TECLAS_POR_NOMBRE) y las
  que sabe pulsar el nodo de Windows (Mld.Win.TeclaPorNombre). La lista se escribe UNA
  vez, en el catalogo, y el juez de cada nombre es la funcion del propio nodo, no otra
  lista. El 30-nov-2026 un agente pidio pagedown en Windows (una pantalla con Av.Pag) y
  el nodo no la conocia: NODE-010, sin otro camino para pulsarla.
  Y los numeros de los mensajes del nodo (Mld.Textos.NumeroEnTexto): con punto en
  cualquier configuracion regional; el Fedora en espanol decia "scale 1,25". }

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TTeclasPorNombreTests = class
  public
    [Test]
    procedure ElNodoDeWindowsSabeCadaNombreDeLaLista;
    [Test]
    procedure LasDePaginaEInsertEstanEnLaLista;
  end;

  [TestFixture]
  TNumerosDelNodoTests = class
  public
    [Test]
    procedure ConComaRegionalSalenConPunto;
  end;

implementation

uses
  System.SysUtils,
  Mld.Textos,
  Lsp.Texts,
  Mld.Win;

{ Los nombres de la lista, separados por comas; "f1..f12" y "a..z" son tramos. }
function NombresDeLaLista: TArray<string>;
begin
  Result := nil;
  for var Trozo in TECLAS_POR_NOMBRE.Split([',']) do
  begin
    var T := Trozo.Trim;
    var P := Pos('..', T);
    if P = 0 then
    begin
      Result := Result + [T];
      Continue;
    end;
    var Ini := Copy(T, 1, P - 1);
    var Fin := Copy(T, P + 2, MaxInt);
    if (Length(Ini) = 1) and (Length(Fin) = 1) then
    begin
      for var C := Ini[1] to Fin[1] do
        Result := Result + [string(C)];
      Continue;
    end;
    // f1..f12: el prefijo de letras y los numeros
    var Pre := '';
    for var C in Ini do
      if CharInSet(C, ['a'..'z']) then
        Pre := Pre + C;
    for var N := StrToInt(Copy(Ini, Length(Pre) + 1, MaxInt)) to StrToInt(Copy(Fin, Length(Pre) + 1, MaxInt)) do
      Result := Result + [Pre + IntToStr(N)];
  end;
end;

procedure TTeclasPorNombreTests.ElNodoDeWindowsSabeCadaNombreDeLaLista;
var
  Nombres: TArray<string>;
begin
  Nombres := NombresDeLaLista;
  // 19 nombres sueltos + f1..f12 + a..z: si el troceo fallara no se miraria nada
  Assert.IsTrue(Length(Nombres) >= 57, 'la lista se leyo con ' + IntToStr(Length(Nombres)) + ' nombres');
  for var N in Nombres do
    Assert.AreNotEqual<Word>(0, TeclaPorNombre(N), 'el nodo de Windows no sabe pulsar "' + N + '"');
end;

procedure TTeclasPorNombreTests.LasDePaginaEInsertEstanEnLaLista;
const
  DEL_CASO: array[0..2] of string = ('pageup', 'pagedown', 'insert');
var
  Todos: string;
begin
  Todos := ',' + string.Join(',', NombresDeLaLista) + ',';
  for var N in DEL_CASO do
    Assert.IsTrue(Pos(',' + N + ',', Todos) > 0, '"' + N + '" no esta en la lista de la tool');
end;

procedure TNumerosDelNodoTests.ConComaRegionalSalenConPunto;
var
  Antes: Char;
begin
  Antes := FormatSettings.DecimalSeparator;
  FormatSettings.DecimalSeparator := ',';
  try
    // control: lo que escribia el nodo con esa configuracion
    Assert.AreEqual('1,25', FormatFloat('0.00', 1.25));
    Assert.AreEqual('1.25', NumeroEnTexto(1.25));
    Assert.AreEqual('3', NumeroEnTexto(3.2, '0'));
  finally
    FormatSettings.DecimalSeparator := Antes;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TTeclasPorNombreTests);
  TDUnitX.RegisterTestFixture(TNumerosDelNodoTests);

end.
