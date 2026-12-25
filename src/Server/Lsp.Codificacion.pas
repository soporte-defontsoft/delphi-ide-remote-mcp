unit Lsp.Codificacion;

{ LOS CODECS DE LA CASA: las clases de codificacion de un fuente (TEncKind),
  su nombre y su inversa (EncName / EncKindOf), los bytes de su BOM
  (PreambleLen, BomUtf8En), el UTF-8 estricto (ValidUtf8), el decodificador y
  el codificador (DecodeBytes / EncodeText, con ECaracterNoCabe: el caracter
  que no cabe en la pagina de codigos del fichero) y LA pagina ANSI que
  comparten (PaginaAnsi: la de la maquina, la que usan el IDE y dcc; su codec,
  y el mapa de sus caracteres de un byte que lee ByteCp).

  Salen de Lsp.Patch el 8-oct-2026 (la 1.18.0, la version de la limpieza),
  movidos sin cambiar una linea. Son PUROS: no saben nada del IDE ni de la
  jaula. DECIDIR la codificacion de unos bytes no es de aqui: EL detector
  (DetectEnc, que para el ASCII sin BOM pregunta al IDE) vive en
  Lsp.Deteccion, y test_paisaje lo fija alli. }

interface

uses
  System.SysUtils; // Exception: ECaracterNoCabe es una de ellas

{ Las clases de codificacion de un fuente: las decide EL detector
  (Lsp.Deteccion.DetectEnc) y las leen y escriben sus dos inversas, DecodeBytes y
  EncodeText (aqui abajo). UTF-16 (LE y BE, siempre con BOM: es como lo
  escribe el IDE cuando se elige ese formato al ver un .dfm como texto) entro
  el 24-sep-2026. UTF-32 (LE y BE, con BOM) el 9-oct-2026: el IDE deja
  guardar un fuente asi (dcc no lo compila: F2438) y su BOM de LE empieza
  como el de UTF-16 LE - se leia como UTF-16, con un NUL entre letra y
  letra, y se reescribia en UTF-16 (4.1 de la 1.18.0, David). }
type
  TEncKind = (ekUtf8Bom, ekUtf8, ekAnsi, ekUtf16LE, ekUtf16BE, ekUtf32LE, ekUtf32BE);

const
  { Las de VARIOS bytes por caracter (siempre con BOM): su cuerpo lleva
    ceros y no es binario, y sus saltos y acentos se miden sobre el texto, no
    byte a byte. UNA lista: Measure, LooksBinaryBytes y el recuento de bytes
    altos de DoEdit la tenian escrita cada uno, sin UTF-32 (4.1 de la 1.18.0). }
  ENC_ANCHAS = [ekUtf16LE, ekUtf16BE, ekUtf32LE, ekUtf32BE];

{ Si hay un BOM de UTF-8 (EF BB BF) en B a partir de AIndice. El de un
  fichero va en el 0 (DetectEnc); Lsp.Settings busca tambien los de mitad de un
  settings.ini, que Windows no ve (LineaConBomAntesDeSeccion). }
function BomUtf8En(const B: TArray<Byte>; AIndice: Integer): Boolean;
{ El BOM con el que EMPIEZA B, si lleva uno de los que conoce la casa: el de
  UTF-8 (ekUtf8Bom), el de UTF-16 o el de UTF-32, little o big endian. Sin
  BOM, False. Lo
  preguntan EL detector (Lsp.Deteccion.DetectEnc) y el lector de settings.ini
  (Lsp.Settings, que no puede usar Patch): la pregunta de FE FF estaba
  escrita a mano en los dos (9.2 de la 1.18.0). }
function KindDeBom(const B: TArray<Byte>; out AKind: TEncKind): Boolean;
{ Si S es solo ASCII (ningun caracter por encima de 127): cabe en cualquier
  codificacion de la casa y en el parser de forms de la RTL. Estaba escrito
  en Lsp.TextEdit y en linea en Lsp.DesignerBin (4.1 de la 1.18.0). }
function IsAscii(const S: string): Boolean;
{ Si algun byte de B pasa de 127 (un BOM tambien: todos llevan uno). Sin
  ninguno, el fichero no tiene codificacion que respetar: lo preguntan EL
  detector (Lsp.Deteccion.DetectEnc) y el escritor que elige la del primer
  caracter no ASCII (Lsp.Puertas.EncAlEscribir). }
function HayByteAlto(const B: TArray<Byte>): Boolean;
{ La siguiente aparicion de APatron (bytes en MINUSCULAS) en ABytes entre ADesde y AHasta
  (excluido), sin distinguir mayusculas ASCII; -1 si no. EL buscador de unos bytes en otros: era de
  Lsp.Docs (la ayuda) y el juez de las tareas del IDE (Lsp.Dproj.OpcionesDelJuez) tenia su copia, que
  si distinguia mayusculas (revisor del paisaje A de la ronda 7 de la 1.35) }
function BuscaBytes(const ABytes, APatron: TArray<Byte>; ADesde, AHasta: Integer): Integer;
{ ...y la ultima que EMPIEZA en ADesde o antes; -1 si no. }
function BuscaBytesAtras(const ABytes, APatron: TArray<Byte>; ADesde: Integer): Integer;
{ Si S cabe entero en la pagina ANSI: el codec lo escribe y, al leerlo, da
  el mismo texto (Windows APROXIMA lo que no cabe: una Omega sale 'O' en
  1252 y una e acentuada 'e' en 1251, medido el 9-oct-2026; la vuelta lo
  delata). Lo pregunta el escritor que elige la codificacion de un fuente
  que no tenia ninguna (Lsp.Puertas.EncAlEscribir: el primer caracter no
  ASCII). to-binary ya no: da los bytes de disco al parser del IDE
  (DesignerAFlujo, tal cual; M2 del punto 4 de la 1.18.2). }
function CabeEnAnsi(const S: string): Boolean;
{ El siguiente sustituto de S que esta SIN su pareja, desde I (que avanza
  detras de el); #0 si no quedan. La pareja la reconoce la RTL. EL lector del
  sustituto suelto: lo usan el codificador (SustitutoNuevo) y lo que compone
  un literal de form (Lsp.DesignerBin.SueltoEnLiteral), que escribe ASCII y
  el codificador ya no ve (punto 4 de la 1.18.2). }
function SiguienteSuelto(const S: string; var I: Integer): Char;
{ El primer sustituto suelto de S que es NUEVO respecto a AAntes, contados por
  valor, o que K no escribiria tal cual ('' si ninguno): la regla de los
  escritores, y la de un literal de form (SueltoEnLiteral, R8 de la 1.18.2). }
function SustitutoNuevo(const S, AAntes: string; K: TEncKind): string;
{ LA pagina ANSI: la que usan el IDE y dcc para leer un fuente sin BOM que
  no es UTF-8 (medido el 9-oct-2026, bytes del exe: E1 C3 A1 sale U+00E1
  U+00C3 U+00A1 con la 1252 de esta maquina), la de TEncoding.ANSI de la
  RTL: GetACP. UN lector (norma 6 del paisaje, "lo medible no se
  hardcodea"): hasta el 9-oct-2026 el servidor la tenia clavada en 1252, y
  otros dos sitios usaban la de la maquina - en un Windows ruso, griego o
  polaco se leian y escribian mal los acentos de todo fuente ANSI.
  El DCC_CodePage de un proyecto NO se lee, a proposito: la codificacion la
  decide cada FICHERO (con BOM manda el BOM, aunque DCC_CodePage diga otra;
  sin BOM, UTF-8 si lo es y ANSI si no), y la pagina del proyecto solo diria
  que ANSI usa dcc - el editor del IDE la ignora y lee en la de la maquina
  (captura de David). Ninguno de los 3.258 .dproj de David la pone (medido el
  9-oct-2026); si uno la pusiera distinta de la maquina, dcc leeria sus
  fuentes ANSI en otra pagina que el IDE y el servidor (limite declarado). }
function PaginaAnsi: Cardinal;
{ SOLO las pruebas: la casa con OTRA pagina ANSI (1251, 1253, 932...), para
  medir en esta maquina lo que haria otra - con la 1252 clavada en el codigo
  y una maquina 1252, ninguna prueba lo distingue. El servidor no la llama:
  su initialization la fija con la de la maquina. }
procedure UsaPaginaAnsi(APagina: Cardinal);
{ Un codec NUEVO (quien lo pide lo libera) de la pagina que DECLARA un
  formato por su nombre ('windows-1252', 'utf-8', 'shift_jis', 'cp1251'),
  por la tabla de nombres de la RTL (TEncoding.GetEncoding), y tolerante como
  los de la casa: un byte que no cuadra sale U+FFFD o el que da Windows,
  nunca una excepcion. nil si la RTL no conoce el nombre. Para lo que no es
  un fuente y dice su propio juego de caracteres (la ayuda: el meta de cada
  pagina, que no es la ANSI de la maquina); un fuente lo decide EL detector. }
function CodecDeCharset(const ANombre: string): TEncoding;
{ ...y LA etiqueta que se le da: la SIGUIENTE charset=<etiqueta> de ATexto desde
  ADesde (0-based), con comillas o sin ellas y con blancos alrededor del '=' (el meta
  de HTML5, <meta charset="utf-8">, y el parametro de un Content-Type), hasta su
  comilla, un blanco, ';', '>' o '/'. ADesde queda detras, para buscar la siguiente
  si esta no vale. '' sin mas; la palabra charset sin '=' detras (la de un titulo) se
  salta. La leian a mano delphi_api (el Content-Type de una respuesta) y la ayuda (el
  meta de una pagina), cada uno con su gramatica (F8 de los revisores de la 1.33). }
function SiguienteCharset(const ATexto: string; var ADesde: Integer): string;
{ La pagina que WINDOWS da a una etiqueta de juego de caracteres de HTML o
  MIME ('iso-8859-1', 'shift_jis', 'latin1'...): su base de datos MIME
  (HKCR\MIME\Database\Charset: InternetEncoding, siguiendo AliasForCharset),
  la de MLang y los navegadores. EL juez de una etiqueta (norma 6): la tabla
  de la RTL manda iso-8859-1 a la 28591, y la pagina de la ayuda que lo
  declara lleva las comillas 93/94 de 1252 (revisor propio de r5, medido);
  Windows la manda a 1252 (medido el 13-oct, B4 de la 1.18.2). 0 si Windows
  no la conoce. Cacheada por etiqueta: la ayuda la pregunta por pagina. }
function PaginaDeCharset(const AEtiqueta: string): Integer;
{ Si los bytes B vuelven IGUALES al leerlos en K y volver a escribirlos en K:
  lo que ya esta se escribe con los mismos bytes. Un UTF-32 mal formado, un
  UTF-8 con BOM y el cuerpo roto, un UTF-16 de longitud impar - cualquier
  byte que su codificacion no guarda - da False: reescribir el fichero
  cambiaria bytes que nadie toco. La pregunta de los escritores es
  Lsp.Puertas.ReescrituraDenegada, que la compone con EL detector (David,
  9-oct-2026: la regla de ida y vuelta, en el escritor); delphi_read la
  pregunta para avisar (READ-007). }
function BytesVuelvenIgual(const B: TArray<Byte>; K: TEncKind): Boolean;

{ Los mismos bytes, uno a uno: EL comparador (el de la foto de Lsp.TodoONada
  y el de la ida y vuelta: estaba escrito dos veces). }
function BytesIguales(const A, B: TArray<Byte>): Boolean;
function DecodeBytes(const B: TArray<Byte>; K: TEncKind): string;
{ S en los bytes de K. AEstricto (el de todo escritor): un sustituto SUELTO -la
  mitad de un caracter de mas alla de U+FFFF, sin la otra- no es un caracter en
  ninguna codificacion y se niega con ECaracterNoCabe; UTF-8 lo escribia como
  EF BF BD, UTF-32 como U+FFFD y UTF-16 crudo, y solo la ANSI lo negaba
  (codificacion M1 del revisor de version de la 1.18.0). AAntes: el texto que
  S SUSTITUYE (el del fichero, leido en K), si lo hay. Un suelto que ya estaba
  en el (uno por uno) y que K escribe tal cual - un UTF-16 que ya lo traia - se
  escribe como estaba: la regla es para lo NUEVO, y negarlo dejaba sin editar
  un fichero por una linea que nadie tocaba (revisor de version de la
  1.18.1). Laxo, para quien solo MIDE un texto que ya existe (Measure,
  HighCount, el parser de un form) y para el juez de la ida y vuelta
  (BytesVuelvenIgual, donde juzgan los bytes): lo de siempre, sin negar. }
function EncodeText(const S: string; K: TEncKind; AEstricto: Boolean = True;
  const AAntes: string = ''): TArray<Byte>;
{ Cuantos bytes ocupa S en la pagina ANSI de la casa (PaginaAnsi). Para CONTAR - las columnas que da dcc de un fuente
  ANSI, que cuenta en los bytes del fichero (Lsp.JuezCompilador) -, nunca para escribir: lo que no cabe cuenta como
  su sustituto }
function BytesEnAnsi(const S: string): Integer;
function EncName(K: TEncKind): string;
function EncKindOf(const AName: string): TEncKind;
function PreambleLen(K: TEncKind): Integer;
{ UTF-8 ESTRICTO desde AOffset: cada byte alto forma una secuencia valida,
  la de RFC 3629 (sin formas largas, sin sustitutos, nada por encima de
  U+10FFFF). Lo contesta el juez de la RTL, TEncoding.UTF8.IsBufferValid: el
  mismo con el que TFile.ReadAllText elige entre UTF-8 y ANSI. Lo pregunta
  EL detector (Lsp.Deteccion.DetectEnc), para decidir: UTF-8 valido entero es
  UTF-8, cualquier otra cosa es ANSI - como el IDE, que detecta un UTF-8 sin
  BOM (medido el 9-oct-2026), y como dcc. Una regla propia ("UTF-8 danado":
  secuencias buenas junto a bytes que no lo son) contradecia a los dos: una
  E acentuada seguida de una comilla tipografica son, en 1252, un caracter
  UTF-8 valido, y un ANSI legitimo se leia con U+FFFD y no se editaba
  (revisor propio de la 4.1; David: "si hay juez lo seguimos"). }
function ValidUtf8(const B: TArray<Byte>; AOffset: Integer): Boolean;
{ El byte ANSI de un caracter que la pagina escribe en UN byte, -1 si no lo
  hay (no cabe, o en una pagina de varios bytes va en dos): el mismo codec
  que EncodeText, leido y escrito byte a byte al fijar la pagina. Lo
  pregunta el que busca mojibake (Lsp.Deteccion.MojibakeLines), que para
  U+0080..U+00FF mira ademas la lectura Latin-1. }
function ByteCp(C: Char): Integer;

type
  { Un caracter que no cabe en la pagina de codigos del fichero. Lleva SU
    codigo (el lector lo sacaba del texto con una regex) y su mensaje ya es
    la negativa entera, con su resultado: una tanda o un changeset que la
    reciben como excepcion dicen DENIED, no INTERNAL (revision 27-sep-2026). }
  ECaracterNoCabe = class(Exception)
  public
    Codigo: Integer;
    constructor Crea(const ACaracter: string; AK: TEncKind);
  end;

implementation

uses
  Winapi.Windows, // GetACP: la pagina ANSI de la maquina
  System.Character, // los pares de sustitutos, por la RTL
  System.Generics.Collections,
  Lsp.Texts,
  Lsp.Pascal, // SinMayusculas: EL pliegue de lo que no es una ruta
  System.Win.Registry;

var
  GPaginaAnsi: Cardinal;
  GAnsi: TEncoding; // el codec de esa pagina, como TEncoding.ANSI (sin banderas)
  GUtf8Laxo: TEncoding; // sin MB_ERR_INVALID_CHARS: lee U+FFFD donde el estricto lanza
  GHighMap: TDictionary<Char, Byte>; // los caracteres de un byte de 80 a FF, sacados del codec
  // el codec y el mapa de una pagina que se cambio (solo lo hacen las
  // pruebas): un hilo puede estar leyendo con ellos, y se liberan al acabar
  GRetirados: TObjectList<TObject>;
  GCharsets: TDictionary<string, Integer>; // PaginaDeCharset: etiqueta en minusculas -> pagina (0 = no la conoce)


function BytesEnAnsi(const S: string): Integer;
begin
  Result := Length(EncodeText(S, ekAnsi, False));
end;

function EncName(K: TEncKind): string;
begin
  case K of
    ekUtf8Bom: Result := 'utf8-bom';
    ekUtf8: Result := 'utf8';
    ekUtf16LE: Result := 'utf16-le';
    ekUtf16BE: Result := 'utf16-be';
    ekUtf32LE: Result := 'utf32-le';
    ekUtf32BE: Result := 'utf32-be';
  else
    // la forma 'cpNNNN', la que entiende tambien TEncoding.GetEncoding
    Result := 'cp' + UIntToStr(GPaginaAnsi);
  end;
end;

{ La inversa de EncName: el nombre que sale de una lectura vuelve a entrar
  como clase al guardar. Un nombre desconocido es la ANSI, como siempre. }
function EncKindOf(const AName: string): TEncKind;
begin
  if AName = 'utf8-bom' then
    Result := ekUtf8Bom
  else if AName = 'utf8' then
    Result := ekUtf8
  else if AName = 'utf16-le' then
    Result := ekUtf16LE
  else if AName = 'utf16-be' then
    Result := ekUtf16BE
  else if AName = 'utf32-le' then
    Result := ekUtf32LE
  else if AName = 'utf32-be' then
    Result := ekUtf32BE
  else
    Result := ekAnsi;
end;

{ Bytes de BOM que preceden al texto en esa clase. }
function PreambleLen(K: TEncKind): Integer;
begin
  case K of
    ekUtf8Bom: Result := 3;
    ekUtf16LE, ekUtf16BE: Result := 2;
    ekUtf32LE, ekUtf32BE: Result := 4;
  else
    Result := 0;
  end;
end;

function ValidUtf8(const B: TBytes; AOffset: Integer): Boolean;
begin
  // EL juez de la RTL (el automata de Bjoern Hoehrmann). Aqui habia una copia
  // a mano, que hasta el 9-oct-2026 aceptaba formas largas y sustitutos: un
  // CP1252 con E0 80 80 se tomaba por UTF-8 y su lectura reventaba (norma 6
  // del paisaje, "lo medible no se hardcodea")
  Result := (AOffset >= Length(B)) or
    TEncoding.UTF8.IsBufferValid(@B[AOffset], Length(B) - AOffset);
end;

function BomUtf8En(const B: TArray<Byte>; AIndice: Integer): Boolean;
begin
  Result := (AIndice >= 0) and (AIndice + 2 <= High(B)) and (B[AIndice] = $EF) and
    (B[AIndice + 1] = $BB) and (B[AIndice + 2] = $BF);
end;

function KindDeBom(const B: TArray<Byte>; out AKind: TEncKind): Boolean;
begin
  Result := True;
  if BomUtf8En(B, 0) then
    AKind := ekUtf8Bom
  // el de UTF-32 LE (FF FE 00 00) ANTES que el de UTF-16 LE, que es su principio
  else if (Length(B) >= 4) and (B[0] = $FF) and (B[1] = $FE) and (B[2] = 0) and (B[3] = 0) then
    AKind := ekUtf32LE
  else if (Length(B) >= 2) and (B[0] = $FF) and (B[1] = $FE) then
    AKind := ekUtf16LE
  else if (Length(B) >= 2) and (B[0] = $FE) and (B[1] = $FF) then
    AKind := ekUtf16BE
  else if (Length(B) >= 4) and (B[0] = 0) and (B[1] = 0) and (B[2] = $FE) and (B[3] = $FF) then
    AKind := ekUtf32BE
  else
    Result := False;
end;

function IsAscii(const S: string): Boolean;
var
  C: Char;
begin
  for C in S do
    if Ord(C) > 127 then
      Exit(False);
  Result := True;
end;

function HayByteAlto(const B: TArray<Byte>): Boolean;
var
  X: Byte;
begin
  for X in B do
    if X > 127 then
      Exit(True);
  Result := False;
end;

function MinAscii(B: Byte): Byte; inline;
begin
  if (B >= Ord('A')) and (B <= Ord('Z')) then
    Result := B + 32
  else
    Result := B;
end;

function BuscaBytes(const ABytes, APatron: TArray<Byte>; ADesde, AHasta: Integer): Integer;
var
  I, J, M: Integer;
  P0: Byte;
begin
  M := Length(APatron);
  if (M = 0) or (AHasta > Length(ABytes)) then
    AHasta := Length(ABytes);
  if M = 0 then
    Exit(-1);
  P0 := APatron[0];
  if ADesde > 0 then
    I := ADesde
  else
    I := 0;
  while I <= AHasta - M do
  begin
    if MinAscii(ABytes[I]) = P0 then
    begin
      J := 1;
      while (J < M) and (MinAscii(ABytes[I + J]) = APatron[J]) do
        Inc(J);
      if J = M then
        Exit(I);
    end;
    Inc(I);
  end;
  Result := -1;
end;

function BuscaBytesAtras(const ABytes, APatron: TArray<Byte>; ADesde: Integer): Integer;
var
  I, J, M: Integer;
begin
  M := Length(APatron);
  I := ADesde;
  if I > Length(ABytes) - M then
    I := Length(ABytes) - M;
  while I >= 0 do
  begin
    J := 0;
    while (J < M) and (MinAscii(ABytes[I + J]) = APatron[J]) do
      Inc(J);
    if J = M then
      Exit(I);
    Dec(I);
  end;
  Result := -1;
end;

function CabeEnAnsi(const S: string): Boolean;
begin
  Result := GAnsi.GetString(GAnsi.GetBytes(S)) = S;
end;

{ El caracter ENTERO que empieza en S[I]: uno, o los dos de un par de
  sustitutos (un emoji), por la RTL. }
function CaracterEn(const S: string; I: Integer): string;
begin
  if S[I].IsHighSurrogate and (I < Length(S)) and S[I + 1].IsLowSurrogate then
    Result := Copy(S, I, 2)
  else
    Result := S[I];
end;

{ El siguiente sustituto de S que esta SIN su pareja, desde I (que avanza
  detras de el); #0 si no quedan. La pareja la reconoce la RTL (CaracterEn) y
  lo que queda suelto no es un caracter. CaracterEn solo se pregunta donde
  hay un sustituto: creaba una cadena por caracter y un read de 6,9 MB pasaba
  de 0,05 a 0,19 s (revisor de version de la 1.18.1). }
function SiguienteSuelto(const S: string; var I: Integer): Char;
var
  T: string;
begin
  while I <= Length(S) do
  begin
    if not S[I].IsSurrogate then
    begin
      Inc(I);
      Continue;
    end;
    T := CaracterEn(S, I);
    Inc(I, Length(T));
    if Length(T) = 1 then
      Exit(T[1]);
  end;
  Result := #0;
end;

{ Si K escribe el sustituto suelto C y, al leerlo, vuelve C: lo contesta el
  codec, no una lista de codificaciones (UTF-16 lo guarda tal cual; UTF-8 y
  UTF-32 escriben U+FFFD; la ANSI no lo tiene). }
function SueltoVuelveIgual(C: Char; K: TEncKind): Boolean;
begin
  try
    Result := DecodeBytes(EncodeText(C, K, False), K) = C;
  except
    on ECaracterNoCabe do
      Result := False;
    on EEncodingError do
      Result := False;
  end;
end;

{ El primer sustituto suelto de S que es NUEVO ('' si no hay ninguno): el que
  no estaba ya en AAntes, contados uno a uno (dos iguales en S y uno en
  AAntes: el segundo es nuevo), o el que K no escribiria tal cual. Lo que ya
  estaba en el fichero se escribe como estaba; medio caracter del agente, no
  (revisor de version de la 1.18.1: un UTF-16 con un suelto en una linea que
  nadie tocaba dejo de editarse por ningun escritor). }
function SustitutoNuevo(const S, AAntes: string; K: TEncKind): string;
var
  Ya: TDictionary<Char, Integer>;
  I, N: Integer;
  C: Char;
begin
  Result := '';
  Ya := TDictionary<Char, Integer>.Create;
  try
    I := 1;
    C := SiguienteSuelto(AAntes, I);
    while C <> #0 do
    begin
      if Ya.TryGetValue(C, N) then
        Ya[C] := N + 1
      else
        Ya.Add(C, 1);
      C := SiguienteSuelto(AAntes, I);
    end;
    I := 1;
    C := SiguienteSuelto(S, I);
    while C <> #0 do
    begin
      if not (Ya.TryGetValue(C, N) and (N > 0) and SueltoVuelveIgual(C, K)) then
        Exit(C);
      Ya[C] := N - 1;
      C := SiguienteSuelto(S, I);
    end;
  finally
    Ya.Free;
  end;
end;

{ El primer caracter de S que la pagina ANSI no devuelve igual, ENTERO (un
  par de sustitutos va junto: devolvia solo el alto, y la negativa nombraba
  U+D83D y proponia ese literal; r5-L1 de la 1.18.0); si ninguno suelto
  falla, el primero no ASCII. }
function PrimeroQueNoCabe(const S: string): string;
var
  I: Integer;
  T: string;
begin
  I := 1;
  while I <= Length(S) do
  begin
    T := CaracterEn(S, I);
    if GAnsi.GetString(GAnsi.GetBytes(T)) <> T then
      Exit(T);
    Inc(I, Length(T));
  end;
  for I := 1 to Length(S) do
    if Ord(S[I]) > 127 then
      Exit(CaracterEn(S, I));
  Result := S[1];
end;

function BytesVuelvenIgual(const B: TArray<Byte>; K: TEncKind): Boolean;
var
  Vuelta: TArray<Byte>;
begin
  try
    // LAXO: aqui el juez son los BYTES. Un suelto que ya estaba en un UTF-16
    // vuelve igual y se queda; en estricto, la regla del texto NUEVO negaba
    // reescribir lo que nadie toco (revisor de version de la 1.18.1)
    Vuelta := EncodeText(DecodeBytes(B, K), K, False);
  except
    // un caracter que no cabe, o un decodificador que se niega: no vuelve
    on ECaracterNoCabe do
      Exit(False);
    on EEncodingError do
      Exit(False);
  end;
  Result := BytesIguales(Vuelta, B);
end;

function BytesIguales(const A, B: TArray<Byte>): Boolean;
begin
  Result := (Length(A) = Length(B)) and
    ((Length(A) = 0) or CompareMem(@A[0], @B[0], Length(A)));
end;

{ UTF-32 a mano: la RTL no tiene su codec y Windows no convierte las paginas
  12000/12001. Desde AInicio, de cuatro en cuatro bytes; un valor que no es
  un caracter (un sustituto suelto, mas alla de U+10FFFF) y una cola de menos
  de cuatro bytes salen U+FFFD, como lee un byte malo el decodificador de
  UTF-8 de la RTL. }
function DecodeUtf32(const B: TArray<Byte>; AInicio: Integer; ABigEndian: Boolean): string;
var
  I: Integer;
  CP: Cardinal;
  SB: TStringBuilder;
begin
  SB := TStringBuilder.Create;
  try
    I := AInicio;
    while I + 3 <= High(B) do
    begin
      if ABigEndian then
        CP := (Cardinal(B[I]) shl 24) or (Cardinal(B[I + 1]) shl 16) or (Cardinal(B[I + 2]) shl 8) or B[I + 3]
      else
        CP := B[I] or (Cardinal(B[I + 1]) shl 8) or (Cardinal(B[I + 2]) shl 16) or (Cardinal(B[I + 3]) shl 24);
      if (CP > $10FFFF) or ((CP >= $D800) and (CP <= $DFFF)) then
        SB.Append(#$FFFD)
      else if CP >= $10000 then
      begin
        Dec(CP, $10000);
        SB.Append(Char($D800 + (CP shr 10))).Append(Char($DC00 + (CP and $3FF)));
      end
      else
        SB.Append(Char(CP));
      Inc(I, 4);
    end;
    // lo que sobra al final (menos de cuatro bytes) no es un caracter: U+FFFD
    if I <= High(B) then
      SB.Append(#$FFFD);
    Result := SB.ToString;
  finally
    SB.Free;
  end;
end;

{ La inversa: cada caracter (un par de sustitutos, uno) en cuatro bytes; un
  sustituto suelto, U+FFFD. }
function EncodeUtf32(const S: string; ABigEndian: Boolean): TArray<Byte>;
var
  I, N: Integer;
  CP: Cardinal;
begin
  SetLength(Result, Length(S) * 4);
  N := 0;
  I := 1;
  while I <= Length(S) do
  begin
    CP := Ord(S[I]);
    if (CP >= $D800) and (CP <= $DBFF) and (I < Length(S)) and
       (Ord(S[I + 1]) >= $DC00) and (Ord(S[I + 1]) <= $DFFF) then
    begin
      CP := $10000 + ((CP - $D800) shl 10) + (Cardinal(Ord(S[I + 1])) - $DC00);
      Inc(I);
    end
    else if (CP >= $D800) and (CP <= $DFFF) then
      CP := $FFFD;
    if ABigEndian then
    begin
      Result[N] := Byte(CP shr 24); Result[N + 1] := Byte(CP shr 16);
      Result[N + 2] := Byte(CP shr 8); Result[N + 3] := Byte(CP);
    end
    else
    begin
      Result[N] := Byte(CP); Result[N + 1] := Byte(CP shr 8);
      Result[N + 2] := Byte(CP shr 16); Result[N + 3] := Byte(CP shr 24);
    end;
    Inc(N, 4);
    Inc(I);
  end;
  SetLength(Result, N);
end;

function DecodeBytes(const B: TBytes; K: TEncKind): string;
begin
  case K of
    // el UTF-8 TOLERANTE: un byte malo sale U+FFFD, no una excepcion. El
    // estricto (TEncoding.UTF8) tumbaba delphi_read y delphi_search con un
    // SYS-006 en un fichero con BOM y el cuerpo roto (medido el 9-oct-2026);
    // lo estricto es del detector (ValidUtf8) y de los escritores
    // (BytesVuelvenIgual)
    ekUtf8Bom: Result := GUtf8Laxo.GetString(B, 3, Length(B) - 3);
    ekUtf8: Result := GUtf8Laxo.GetString(B);
    // los pares de bytes, y un byte suelto al final sale U+FFFD, como cualquier
    // byte que no cuadra: la RTL lo dejaba fuera callado (divide entre dos) y
    // delphi_edit reescribia el fichero sin el (revisor propio de la 4.1,
    // medido). La ida y vuelta lo ve: no vuelve igual, nadie lo reescribe
    ekUtf16LE, ekUtf16BE:
      begin
        if K = ekUtf16LE then
          Result := TEncoding.Unicode.GetString(B, 2, (Length(B) - 2) and not 1)
        else
          Result := TEncoding.BigEndianUnicode.GetString(B, 2, (Length(B) - 2) and not 1);
        if Odd(Length(B)) then
          Result := Result + #$FFFD;
      end;
    ekUtf32LE: Result := DecodeUtf32(B, 4, False);
    ekUtf32BE: Result := DecodeUtf32(B, 4, True);
  else
    Result := GAnsi.GetString(B);
  end;
end;

constructor ECaracterNoCabe.Crea(const ACaracter: string; AK: TEncKind);
var
  Hex, Que: string;
begin
  // su codigo de VERDAD: el de un par de sustitutos, por la RTL
  if Length(ACaracter) = 2 then
    Codigo := Integer(Char.ConvertToUtf32(ACaracter[1], ACaracter[2]))
  else
    Codigo := Ord(ACaracter[1]);
  Hex := IntToHex(Codigo, 4);
  // un sustituto suelto no se nombra crudo: en el JSON de la respuesta seria
  // otro sustituto suelto; y no le falta una codificacion, no es un caracter
  if (Length(ACaracter) = 1) and ACaracter[1].IsSurrogate then
    Que := MsgFmt(SF_EDIT_SUSTITUTO_SUELTO_FMT, [Hex])
  else
    Que := MsgFmt(SF_EDIT_CARACTER_NO_EXISTE_FMT, [ACaracter, Hex, EncName(AK)]);
  inherited Create(MsgFmt(SR_EDIT_CARACTERES_NO_CABEN_FMT, [Que, EncName(AK)]));
end;

function EncodeText(const S: string; K: TEncKind; AEstricto: Boolean;
  const AAntes: string): TBytes;
var
  Body: TBytes;
begin
  // el escritor niega aqui, una vez para todas las codificaciones, el
  // sustituto suelto NUEVO (la nota de la interface)
  if AEstricto then
  begin
    var Suelto := SustitutoNuevo(S, AAntes, K);
    if Suelto <> '' then
      raise ECaracterNoCabe.Crea(Suelto, K);
  end;
  case K of
    ekUtf16LE: Exit(TEncoding.Unicode.GetPreamble + TEncoding.Unicode.GetBytes(S));
    ekUtf16BE: Exit(TEncoding.BigEndianUnicode.GetPreamble + TEncoding.BigEndianUnicode.GetBytes(S));
    // el BOM es el caracter U+FEFF, por el mismo codificador
    ekUtf32LE: Exit(EncodeUtf32(#$FEFF + S, False));
    ekUtf32BE: Exit(EncodeUtf32(#$FEFF + S, True));
  end;
  if K <> ekAnsi then
  begin
    Body := TEncoding.UTF8.GetBytes(S);
    if K = ekUtf8Bom then
    begin
      SetLength(Result, Length(Body) + 3);
      Result[0] := $EF; Result[1] := $BB; Result[2] := $BF;
      if Length(Body) > 0 then
        Move(Body[0], Result[3], Length(Body));
    end
    else
      Result := Body;
    Exit;
  end;
  // la ANSI: lo que su codec escribe y, al leerlo, vuelve igual. Windows
  // APROXIMA lo que no cabe (una Omega sale 'O' en 1252, medido): la vuelta
  // lo delata, y el primer caracter que no vuelve se niega con su codigo, en
  // cualquier pagina, de un byte o de varios (una tabla propia de que cabe
  // era la de 1252)
  Result := GAnsi.GetBytes(S);
  if GAnsi.GetString(Result) <> S then
    raise ECaracterNoCabe.Crea(PrimeroQueNoCabe(S), K);
end;

function ByteCp(C: Char): Integer;
var
  B: Byte;
begin
  // el ASCII es el mismo en toda pagina ANSI de Windows; lo demas, lo que el
  // codec lee de cada byte y vuelve a escribir en el (UsaPaginaAnsi): un
  // U+0080 no lo da ningun byte de 1252 (el 80 es el euro) y no cabe
  if Ord(C) < $80 then
    Exit(Ord(C));
  if GHighMap.TryGetValue(C, B) then
    Exit(B);
  Result := -1;
end;

function PaginaAnsi: Cardinal;
begin
  Result := GPaginaAnsi;
end;

function PaginaDeCharset(const AEtiqueta: string): Integer;
var
  Etiqueta, Actual: string;
  Reg: TRegistry;
begin
  Result := 0;
  Etiqueta := SinMayusculas(AEtiqueta.Trim);
  // una etiqueta es un nombre corto, sin separadores: lo que viene del
  // fichero no navega por el registro
  if (Etiqueta = '') or (Length(Etiqueta) > 64) or (Etiqueta.IndexOfAny(['\', '/']) >= 0) then
    Exit;
  TMonitor.Enter(GCharsets);
  try
    if GCharsets.TryGetValue(Etiqueta, Result) then
      Exit;
  finally
    TMonitor.Exit(GCharsets);
  end;
  Reg := TRegistry.Create(KEY_READ);
  try
    try
      Reg.RootKey := HKEY_CLASSES_ROOT;
      Actual := Etiqueta;
      // un alias apunta a otra etiqueta (latin1 -> iso-8859-1): pocos saltos
      for var Salto := 1 to 4 do
      begin
        if (Actual = '') or (Actual.IndexOfAny(['\', '/']) >= 0) or
           not Reg.OpenKeyReadOnly('MIME\Database\Charset\' + Actual) then
          Break;
        try
          if Reg.ValueExists('InternetEncoding') then
          begin
            Result := Reg.ReadInteger('InternetEncoding');
            Break;
          end;
          if not Reg.ValueExists('AliasForCharset') then
            Break;
          Actual := SinMayusculas(Reg.ReadString('AliasForCharset').Trim);
        finally
          Reg.CloseKey;
        end;
      end;
    except
      // un registro que no se lee: la tabla de la RTL, en quien llama; y no se
      // guarda, que un fallo pasajero no valga para toda la vida del proceso
      // (R9 del revisor propio del punto 4)
      Exit(0);
    end;
  finally
    Reg.Free;
  end;
  TMonitor.Enter(GCharsets);
  try
    GCharsets.AddOrSetValue(Etiqueta, Result);
  finally
    TMonitor.Exit(GCharsets);
  end;
end;

function CodecDeCharset(const ANombre: string): TEncoding;
var
  Rtl: TEncoding;
  Pagina: Integer;
begin
  // primero EL juez de una etiqueta, el de Windows; si no la conoce, la tabla
  // de nombres de la RTL
  Pagina := PaginaDeCharset(ANombre);
  if Pagina = 1200 then
    Exit(TUnicodeEncoding.Create)
  else if Pagina = 1201 then
    Exit(TBigEndianUnicodeEncoding.Create)
  else if Pagina = 0 then
  begin
    try
      Rtl := TEncoding.GetEncoding(ANombre);
    except
      on EEncodingError do
        Exit(nil);
    end;
    Pagina := Rtl.CodePage;
    // UTF-16 no lo convierte MultiByteToWideChar: el de la RTL, que no lanza
    if (Pagina = 1200) or (Pagina = 1201) then
      Exit(Rtl);
    Rtl.Free;
  end;
  // sin banderas, como TEncoding.ANSI: el UTF-8 de la RTL lanza con un byte malo.
  // Una pagina que la base MIME nombra y Windows no tiene (x-user-defined es
  // 50000, _autodetect 50932: GetCPInfo dice que no, medido) lanzaba aqui y
  // tumbaba la busqueda entera de delphi_docs: nil, como una que no conoce
  // (R3 del revisor propio del punto 4 de la 1.18.2)
  try
    Result := TMBCSEncoding.Create(Pagina, 0, 0);
  except
    on EEncodingError do
      Result := nil;
  end;
end;

function SiguienteCharset(const ATexto: string; var ADesde: Integer): string;
const
  PALABRA = 'charset';
var
  Bajo: string;
  P, Q, R: Integer;
  ConIgual: Boolean;
begin
  Result := '';
  if ADesde < 0 then
    ADesde := 0;
  Bajo := SinMayusculas(ATexto); // las mismas posiciones: se busca en el, se corta en ATexto
  P := Bajo.IndexOf(PALABRA, ADesde);
  while P >= 0 do
  begin
    Q := P + Length(PALABRA);
    ConIgual := False;
    while (Q < Length(ATexto)) and CharInSet(ATexto.Chars[Q], [' ', #9, '=', '"', '''']) do
    begin
      if ATexto.Chars[Q] = '=' then
        ConIgual := True;
      Inc(Q);
    end;
    R := Q;
    while (R < Length(ATexto)) and not CharInSet(ATexto.Chars[R], [' ', #9, '"', '''', ';', '>', '/']) do
      Inc(R);
    ADesde := Q;
    if ConIgual and (R > Q) then
      Exit(ATexto.Substring(Q, R - Q));
    P := Bajo.IndexOf(PALABRA, Q);
  end;
  ADesde := Length(ATexto);
end;

procedure UsaPaginaAnsi(APagina: Cardinal);
var
  B: Byte;
  S: string;
  Uno: TBytes;
  Nuevo: TEncoding;
  Mapa: TDictionary<Char, Byte>;
begin
  // lo nuevo PRIMERO y el cambio despues: una pagina que no existe lanza aqui
  // y deja la de antes entera (revisor propio de r5). El codec de
  // TEncoding.ANSI, sin banderas: lee como la RTL y el IDE
  Nuevo := TMBCSEncoding.Create(APagina, 0, 0);
  Mapa := TDictionary<Char, Byte>.Create;
  try
    // los caracteres que la pagina escribe en UN byte y que vuelven a el. En
    // 1252 tambien los cinco que no define (81 8D 8F 90 9D): Windows los lee
    // como U+0081... y los vuelve a escribir en su byte (medido). En una
    // pagina de varios bytes, un byte de cabecera solo no vuelve a si mismo
    // y no entra
    for B := $80 to $FF do
    begin
      S := Nuevo.GetString(TBytes.Create(B));
      if (Length(S) = 1) and (S[1] <> #$FFFD) then
      begin
        Uno := Nuevo.GetBytes(S);
        if (Length(Uno) = 1) and (Uno[0] = B) then
          Mapa.AddOrSetValue(S[1], B);
      end;
    end;
  except
    Mapa.Free;
    Nuevo.Free;
    raise;
  end;
  // lo de antes no se libera aqui: otro hilo puede estar leyendo con ello
  if GAnsi <> nil then
    GRetirados.Add(GAnsi);
  if GHighMap <> nil then
    GRetirados.Add(GHighMap);
  GAnsi := Nuevo;
  GHighMap := Mapa;
  GPaginaAnsi := APagina;
end;

initialization
  GUtf8Laxo := TMBCSEncoding.Create(CP_UTF8, 0, 0);
  GRetirados := TObjectList<TObject>.Create(True);
  GCharsets := TDictionary<string, Integer>.Create;
  // la de la maquina: la de TEncoding.ANSI, TMBCSEncoding.Create(GetACP, 0, 0)
  UsaPaginaAnsi(GetACP);

finalization
  GHighMap.Free;
  GUtf8Laxo.Free;
  GAnsi.Free;
  GRetirados.Free;
  GCharsets.Free;

end.
