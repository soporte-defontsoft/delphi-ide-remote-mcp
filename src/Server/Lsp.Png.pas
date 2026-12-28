unit Lsp.Png;

{ EL FORMATO de la cabecera de un PNG: la firma y los datos del trozo IHDR,
  con su escritor (DatosIhdr, lo que el nodo escribe) y su lector
  (TamanoPngBytes), uno inverso del otro. Lo usan el servidor (el tamano de
  una captura: Lsp.InlineImages, delphi_adb) y el nodo de escritorio (su
  escritor de PNG, Mld.Captura, y el tamano de lo que capturo), que corre
  tambien en Linux: aqui solo System, nada de VCL ni de Windows. Estaba
  escrito tres veces - el escritor del nodo y dos lectores, uno que miraba la
  firma entera y otro solo sus tres letras - (David, 11-oct-2026: "leer un
  png no lo vamos a desperdigar"). Vigilado por test_paisaje ("la cabecera de
  un PNG").

  Y sus TROZOS (1.29.4): EL compositor de un trozo (TrozoPng, con el CRC32 de
  zlib; el nodo tenia su propia tabla) y su inversa (TrozosPng), y el reparto
  de los datos de la imagen en IDAT que el lector de la VCL lee bien
  (IdatsDe, IdatPartidos). }

interface

const
  { los 8 bytes con que empieza todo PNG }
  FIRMA_PNG: array[0..7] of Byte = ($89, $50, $4E, $47, $0D, $0A, $1A, $0A);
  { el tipo del primer trozo, el de la cabecera }
  TROZO_IHDR = 'IHDR';
  { los bytes que lee TamanoPngBytes: la firma, la longitud y el tipo del trozo y
    sus dos enteros. Quien solo quiere el tamano lee eso y no la imagen entera
    (la nota de tamano de delphi_desktop leia el PNG entero; revisor del paisaje
    de la 1.29.3) }
  BYTES_DE_CABECERA_PNG = 24;
  { los tipos del trozo de los datos de la imagen y del ultimo }
  TROZO_IDAT = 'IDAT';
  TROZO_IEND = 'IEND';
  { El IDAT mas largo que el lector de PNG de la VCL (Vcl.Imaging.pngimage) lee
    siempre bien. Lee los datos en pedazos de ZLIBAllocate = High(Word) bytes y
    deja de leer en cuanto tiene todas las filas; si eso pasa a MITAD de un IDAT
    (uno mas largo, con la cola de zlib - su suma adler32 - en otro pedazo),
    toma como CRC los 4 bytes que siguen y rechaza con "crc error" un PNG bueno.
    Medido el 24-nov-2026 con una captura de gnome-screenshot: un IDAT de
    393.215 = 6 x 65.535 + 5, y el mismo partido en IDAT de 65.535 o menos se
    lee. ZLIBAllocate es una constante de la implementation de esa unidad: no
    hay juez que preguntar. }
  IDAT_MAXIMO_LEGIBLE = High(Word);

type
  { Un trozo de un PNG leido por TrozosPng: su tipo (4 letras), donde empiezan
    sus datos y cuantos son, y si su CRC cuadra }
  TTrozoPng = record
    Tipo: AnsiString;
    Desde: Integer;
    Largo: Integer;
    CrcBien: Boolean;
  end;

  { Los pixeles de un PNG leidos por PixelesDePng: filas de arriba abajo, sin el
    byte de su filtro, Ancho * BytesPorPixel bytes cada una; los canales de
    color primero (gris, o R G B) y el alfa detras si lo lleva }
  TPixelesPng = record
    Ancho, Alto: Integer;
    BytesPorPixel: Integer; // 1 gris, 2 gris y alfa, 3 RGB, 4 RGBA
    Canales: Integer;       // los de color, los que se comparan: 1 o 3
    Datos: TArray<Byte>;
  end;

  { Lo que cambio entre dos capturas del mismo tamano (CambioEntrePixeles):
    cuantos pixeles y el rectangulo que los contiene, en pixeles de la captura;
    sin cambio, 0 y el rectangulo a 0 }
  TCambioDePixeles = record
    Pixeles: Int64;
    X, Y, Ancho, Alto: Integer;
  end;

{ Los 13 bytes de datos del trozo IHDR de una imagen de AAncho x AAlto,
  color verdadero RGB de 8 bits por canal, sin entrelazar: lo que escribe el
  nodo detras de la firma (con su longitud, su tipo y su CRC). }
function DatosIhdr(AAncho, AAlto: Integer): TArray<Byte>;

{ Ancho y alto de un PNG por su cabecera, sin decodificar la imagen: la
  firma, el trozo IHDR en su sitio (bytes 12..15) y sus dos enteros
  big-endian (16..23). False, y 0 x 0, si no es un PNG. La inversa de
  FIRMA_PNG + un trozo TROZO_IHDR con DatosIhdr. }
function TamanoPngBytes(const ABytes: TArray<Byte>; out W, H: Integer): Boolean;

{ Un trozo de PNG entero: la longitud de los datos (big-endian), el tipo, los
  datos y el CRC32 de zlib sobre el tipo y los datos. EL compositor de un
  trozo: lo usan el escritor del nodo y el reparto de un IDAT. }
function TrozoPng(const ATipo: AnsiString; const ADatos: TArray<Byte>): TArray<Byte>;

{ Los trozos de un PNG, en orden y hasta el IEND: la inversa de TrozoPng. False
  si no empieza por FIRMA_PNG o un trozo esta cortado (en ATrozos, los leidos
  hasta ahi). }
function TrozosPng(const ABytes: TArray<Byte>; out ATrozos: TArray<TTrozoPng>): Boolean;

{ Donde empieza el PNG que viene detras de otra cosa (lo que dijo antes el programa que
  lo escribe): la posicion de FIRMA_PNG, o -1. }
function DondeEmpiezaElPng(const ABytes: TArray<Byte>): Integer;
{ Si es un PNG ENTERO: todos sus trozos, con su CRC, hasta el IEND. A uno cortado por el
  camino no se le nota en la cabecera. }
function PngEntero(const ABytes: TArray<Byte>): Boolean;

{ Los trozos IDAT de unos datos comprimidos, en pedazos de AMaximo bytes o
  menos: lo que escribe el nodo y en lo que se reparte un IDAT demasiado largo. }
function IdatsDe(const AComprimido: TArray<Byte>;
  AMaximo: Integer = IDAT_MAXIMO_LEGIBLE): TArray<Byte>;

{ El mismo PNG con cada IDAT de mas de AMaximo bytes repartido con IdatsDe: los
  mismos datos comprimidos, la misma imagen. Sin ninguno tan largo, ABytes tal
  cual. Lo que no es un PNG entero, o un IDAT largo con su CRC mal, tambien sale
  tal cual: lo juzga quien lo lea, y un PNG danado de verdad se sigue
  rechazando. }
function IdatPartidos(const ABytes: TArray<Byte>;
  AMaximo: Integer = IDAT_MAXIMO_LEGIBLE): TArray<Byte>;

{ EL lector de los pixeles de un PNG (W23 de la 1.35): el nodo de escritorio de
  Linux compara la captura de antes de un gesto con la de despues, y alli no hay
  VCL. Los datos de los IDAT, descomprimidos con la zlib de la RTL, y cada fila
  sin su filtro (los cinco del formato). Solo lo que escriben las capturas: 8
  bits por canal, gris, RGB, gris y alfa o RGBA, sin entrelazar; otra cosa (una
  paleta, 16 bits, entrelazado) o un PNG cortado, False. Lo vigila su juez, el
  lector de la VCL, en las pruebas de la casa (LspTests.Images). }
function PixelesDePng(const ABytes: TArray<Byte>; out APixeles: TPixelesPng): Boolean;

{ Lo que cambio entre dos capturas del mismo tamano y la misma forma (AAntes y
  ADespues, AAlto filas de ABytesPorLinea bytes; cada pixel ABytesPorPixel
  bytes, de los que se comparan los ACanales primeros: el color, no el alfa, que
  un DIB de Windows no garantiza). La de antes y la de despues de un gesto, en
  los dos nodos: de PixelesDePng en Linux, del DIB de la captura en Windows. }
function CambioEntrePixeles(AAntes, ADespues: PByte; AAncho, AAlto, ABytesPorLinea,
  ABytesPorPixel, ACanales: Integer): TCambioDePixeles;

{ La imagen APixeles (AAlto filas de AAncho * 4 bytes; el cuarto de cada pixel no se
  mira) reducida a AMaxAncho de ancho, con su alto en proporcion en AW y AH: cada
  pixel es la media de los que tapa, los de los bordes en su parte. EL reductor de una
  captura: el del servidor (Lsp.Imagen.EscalaPngBytes) y el del nodo de escritorio, que
  la manda ya reducida (Q2 de la 1.40). Si ya cabe, la misma. }
function ReducePixeles(const APixeles: TArray<Byte>; AAncho, AAlto, AMaxAncho: Integer;
  out AW, AH: Integer): TArray<Byte>;

{ El ancho al que se reduce una imagen de AAncho x AAlto para que no pase de AMaxAncho (0,
  sin tope) ni, con su alto en proporcion, de AMaxPixeles (0, sin tope): lo que cuesta a un
  modelo es la superficie, y una ventana casi cuadrada a 1280 de ancho costaba la mitad mas
  que una pantalla ancha. El de una que ya sale de aqui es el suyo: no se reduce dos veces. }
function AnchoQueCabe(AAncho, AAlto, AMaxAncho, AMaxPixeles: Integer): Integer;

{ Un recorte X, Y, W, H, ajustado al lienzo de AAncho x AAlto: lo que se sale por un lado
  se pierde, no se inventa. False si no queda nada. EL ajuste de los dos que recortan una
  captura: el servidor (Lsp.Imagen.RecortaPngBytes) y el nodo de escritorio. }
function AjustaAlLienzo(var X, Y, W, H: Integer; AAncho, AAlto: Integer): Boolean;

{ Si entre dos capturas (de la forma de ReducePixeles) cambio algo FUERA de un trozo ya
  ajustado al lienzo: entonces ese trozo solo no ensena lo que hizo un gesto. Que es algo
  y que es el reloj no lo dice nadie; regla de la casa: menos de una parte de cada 2000 de
  la pantalla no cuenta (el reloj del panel son unos cientos de pixeles; un globo de ayuda,
  el doble de esa parte). }
function CambiaFuera(const AAntes, ADespues: TArray<Byte>; AAncho, AAlto, X, Y, W, H: Integer): Boolean;

{ ...y ese trozo de APixeles (la forma de ReducePixeles), ya ajustado }
function RecortaPixeles(const APixeles: TArray<Byte>; AAncho, X, Y, W, H: Integer): TArray<Byte>;

implementation

uses
  System.SysUtils, // CompareMem
  System.ZLib; // crc32: el juez del CRC de un trozo; ZDecompress, el de los datos

function DatosIhdr(AAncho, AAlto: Integer): TArray<Byte>;
begin
  SetLength(Result, 13);
  Result[0] := Byte(AAncho shr 24);
  Result[1] := Byte(AAncho shr 16);
  Result[2] := Byte(AAncho shr 8);
  Result[3] := Byte(AAncho);
  Result[4] := Byte(AAlto shr 24);
  Result[5] := Byte(AAlto shr 16);
  Result[6] := Byte(AAlto shr 8);
  Result[7] := Byte(AAlto);
  Result[8] := 8;   // 8 bits por canal
  Result[9] := 2;   // color verdadero RGB
  Result[10] := 0;  // compresion deflate
  Result[11] := 0;  // filtrado estandar
  Result[12] := 0;  // sin entrelazado
end;

function TamanoPngBytes(const ABytes: TArray<Byte>; out W, H: Integer): Boolean;
var
  I: Integer;
begin
  Result := False;
  W := 0;
  H := 0;
  if Length(ABytes) < BYTES_DE_CABECERA_PNG then
    Exit;
  for I := 0 to High(FIRMA_PNG) do
    if ABytes[I] <> FIRMA_PNG[I] then
      Exit;
  // bytes 8..11, la longitud del trozo; 12..15, su tipo
  for I := 0 to 3 do
    if ABytes[12 + I] <> Ord(TROZO_IHDR[I + 1]) then
      Exit;
  W := (ABytes[16] shl 24) or (ABytes[17] shl 16) or (ABytes[18] shl 8) or ABytes[19];
  H := (ABytes[20] shl 24) or (ABytes[21] shl 16) or (ABytes[22] shl 8) or ABytes[23];
  if (W <= 0) or (H <= 0) then
  begin
    W := 0;
    H := 0;
    Exit;
  end;
  Result := True;
end;

function LeeBE(const B: TArray<Byte>; P: Integer): Int64;
begin
  Result := (Int64(B[P]) shl 24) or (Int64(B[P + 1]) shl 16) or (Int64(B[P + 2]) shl 8) or B[P + 3];
end;

procedure PonBE(var B: TArray<Byte>; P: Integer; V: Cardinal);
begin
  B[P] := Byte(V shr 24);
  B[P + 1] := Byte(V shr 16);
  B[P + 2] := Byte(V shr 8);
  B[P + 3] := Byte(V);
end;

function CrcDe(const B: TArray<Byte>; ADesde, ALargo: Integer): Cardinal;
begin
  Result := crc32(0, nil, 0);
  if ALargo > 0 then
    Result := crc32(Result, @B[ADesde], ALargo);
end;

function TrozoPng(const ATipo: AnsiString; const ADatos: TArray<Byte>): TArray<Byte>;
var
  N, I: Integer;
begin
  N := Length(ADatos);
  SetLength(Result, 12 + N);
  PonBE(Result, 0, N);
  for I := 0 to 3 do
    Result[4 + I] := Byte(ATipo[I + 1]);
  if N > 0 then
    Move(ADatos[0], Result[8], N);
  PonBE(Result, 8 + N, CrcDe(Result, 4, 4 + N));
end;

function TrozosPng(const ABytes: TArray<Byte>; out ATrozos: TArray<TTrozoPng>): Boolean;
var
  P: Integer;
  Largo: Int64;
  T: TTrozoPng;
begin
  ATrozos := nil;
  Result := False;
  if Length(ABytes) < Length(FIRMA_PNG) then
    Exit;
  for P := 0 to High(FIRMA_PNG) do
    if ABytes[P] <> FIRMA_PNG[P] then
      Exit;
  P := Length(FIRMA_PNG);
  while P + 12 <= Length(ABytes) do
  begin
    Largo := LeeBE(ABytes, P);
    if P + 12 + Largo > Length(ABytes) then
      Exit;
    T.Tipo := AnsiChar(ABytes[P + 4]) + AnsiChar(ABytes[P + 5]) + AnsiChar(ABytes[P + 6]) +
      AnsiChar(ABytes[P + 7]);
    T.Desde := P + 8;
    T.Largo := Integer(Largo);
    T.CrcBien := CrcDe(ABytes, P + 4, 4 + T.Largo) = LeeBE(ABytes, P + 8 + T.Largo);
    ATrozos := ATrozos + [T];
    Inc(P, 12 + T.Largo);
    if T.Tipo = TROZO_IEND then
      Break;
  end;
  Result := True;
end;

function DondeEmpiezaElPng(const ABytes: TArray<Byte>): Integer;
begin
  for Result := 0 to Length(ABytes) - Length(FIRMA_PNG) do
    if CompareMem(@ABytes[Result], @FIRMA_PNG[0], Length(FIRMA_PNG)) then
      Exit;
  Result := -1;
end;

function PngEntero(const ABytes: TArray<Byte>): Boolean;
var
  Trozos: TArray<TTrozoPng>;
begin
  Result := TrozosPng(ABytes, Trozos) and (Trozos <> nil) and (Trozos[High(Trozos)].Tipo = TROZO_IEND);
  for var T in Trozos do
    Result := Result and T.CrcBien;
end;

function IdatsDe(const AComprimido: TArray<Byte>; AMaximo: Integer): TArray<Byte>;
var
  P, N: Integer;
begin
  Result := nil;
  P := 0;
  repeat
    N := Length(AComprimido) - P;
    if N > AMaximo then
      N := AMaximo;
    Result := Result + TrozoPng(TROZO_IDAT, Copy(AComprimido, P, N));
    Inc(P, N);
  until P >= Length(AComprimido);
end;

function IdatPartidos(const ABytes: TArray<Byte>; AMaximo: Integer): TArray<Byte>;
var
  Trozos: TArray<TTrozoPng>;
  HayLargo: Boolean;
  Fin: Integer;
begin
  Result := ABytes;
  if not TrozosPng(ABytes, Trozos) then
    Exit;
  HayLargo := False;
  for var T in Trozos do
    if (T.Tipo = TROZO_IDAT) and (T.Largo > AMaximo) then
    begin
      // un CRC que no cuadra es un PNG danado de verdad: lo rechaza el lector
      if not T.CrcBien then
        Exit;
      HayLargo := True;
    end;
  if not HayLargo then
    Exit;
  Result := Copy(ABytes, 0, Length(FIRMA_PNG));
  Fin := Length(FIRMA_PNG);
  for var T in Trozos do
  begin
    if (T.Tipo = TROZO_IDAT) and (T.Largo > AMaximo) then
      Result := Result + IdatsDe(Copy(ABytes, T.Desde, T.Largo), AMaximo)
    else
      Result := Result + Copy(ABytes, T.Desde - 8, T.Largo + 12);
    Fin := T.Desde + T.Largo + 4;
  end;
  // lo que venga detras del ultimo trozo, tal cual
  if Fin < Length(ABytes) then
    Result := Result + Copy(ABytes, Fin, Length(ABytes) - Fin);
end;

function PixelesDePng(const ABytes: TArray<Byte>; out APixeles: TPixelesPng): Boolean;
var
  Trozos: TArray<TTrozoPng>;
  Comprimido, Crudo: TArray<Byte>;
  P, W, H, Bpp, Linea, Col: Integer;
begin
  Result := False;
  APixeles := Default(TPixelesPng);
  if not TrozosPng(ABytes, Trozos) or (Length(Trozos) = 0) or (Trozos[0].Tipo <> TROZO_IHDR) or
     (Trozos[0].Largo < 13) then
    Exit;
  P := Trozos[0].Desde;
  W := Integer(LeeBE(ABytes, P));
  H := Integer(LeeBE(ABytes, P + 4));
  // 8 bits por canal, la compresion y el filtrado del formato, sin entrelazar
  if (W <= 0) or (H <= 0) or (ABytes[P + 8] <> 8) or (ABytes[P + 10] <> 0) or (ABytes[P + 11] <> 0) or
     (ABytes[P + 12] <> 0) then
    Exit;
  case ABytes[P + 9] of
    0: begin Bpp := 1; APixeles.Canales := 1; end; // gris
    2: begin Bpp := 3; APixeles.Canales := 3; end; // RGB
    4: begin Bpp := 2; APixeles.Canales := 1; end; // gris y alfa
    6: begin Bpp := 4; APixeles.Canales := 3; end; // RGBA
  else
    Exit; // una paleta: una captura no la escribe
  end;
  if Int64(W) * Bpp * H + H >= MaxInt then
    Exit;
  Linea := W * Bpp;
  // los datos de todos los IDAT, en su orden: medido el largo antes, que una
  // captura del portal trae cientos de trozos
  P := 0;
  for var T in Trozos do
    if T.Tipo = TROZO_IDAT then
      Inc(P, T.Largo);
  SetLength(Comprimido, P);
  P := 0;
  for var T in Trozos do
    if (T.Tipo = TROZO_IDAT) and (T.Largo > 0) then
    begin
      Move(ABytes[T.Desde], Comprimido[P], T.Largo);
      Inc(P, T.Largo);
    end;
  try
    ZDecompress(Comprimido, Crudo, H * (Linea + 1));
  except
    Exit; // datos danados: no hay pixeles que leer
  end;
  if Length(Crudo) < H * (Linea + 1) then
    Exit;
  SetLength(APixeles.Datos, H * Linea);
  for var Fila := 0 to H - 1 do
  begin
    var Src := Fila * (Linea + 1) + 1;
    var Dst := Fila * Linea;
    // cada byte, mas el que predice su filtro con el de su izquierda (A, el mismo
    // canal del pixel anterior), el de arriba (B) y el de arriba a la izquierda (C)
    case Crudo[Src - 1] of
      0: Move(Crudo[Src], APixeles.Datos[Dst], Linea);
      1:
        for Col := 0 to Linea - 1 do
          if Col < Bpp then
            APixeles.Datos[Dst + Col] := Crudo[Src + Col]
          else
            APixeles.Datos[Dst + Col] := Byte(Crudo[Src + Col] + APixeles.Datos[Dst + Col - Bpp]);
      2:
        for Col := 0 to Linea - 1 do
          if Fila = 0 then
            APixeles.Datos[Dst + Col] := Crudo[Src + Col]
          else
            APixeles.Datos[Dst + Col] := Byte(Crudo[Src + Col] + APixeles.Datos[Dst - Linea + Col]);
      3, 4:
        for Col := 0 to Linea - 1 do
        begin
          var A := 0;
          var B := 0;
          var C := 0;
          if Col >= Bpp then
            A := APixeles.Datos[Dst + Col - Bpp];
          if Fila > 0 then
          begin
            B := APixeles.Datos[Dst - Linea + Col];
            if Col >= Bpp then
              C := APixeles.Datos[Dst - Linea + Col - Bpp];
          end;
          var Prediccion := 0;
          if Crudo[Src - 1] = 3 then
            Prediccion := (A + B) shr 1 // la media
          else
          begin
            // Paeth: de los tres, el mas cercano a A + B - C
            var PA := Abs(B - C);
            var PB := Abs(A - C);
            var PC := Abs(A + B - 2 * C);
            if (PA <= PB) and (PA <= PC) then
              Prediccion := A
            else if PB <= PC then
              Prediccion := B
            else
              Prediccion := C;
          end;
          APixeles.Datos[Dst + Col] := Byte(Crudo[Src + Col] + Prediccion);
        end;
    else
      Exit; // un filtro que el formato no tiene: no es un PNG bueno
    end;
  end;
  APixeles.Ancho := W;
  APixeles.Alto := H;
  APixeles.BytesPorPixel := Bpp;
  Result := True;
end;

function CambioEntrePixeles(AAntes, ADespues: PByte; AAncho, AAlto, ABytesPorLinea,
  ABytesPorPixel, ACanales: Integer): TCambioDePixeles;
var
  MinX, MinY, MaxX, MaxY: Integer;
begin
  Result := Default(TCambioDePixeles);
  if (AAntes = nil) or (ADespues = nil) then
    Exit;
  MinX := MaxInt;
  MinY := MaxInt;
  MaxX := -1;
  MaxY := -1;
  for var Fila := 0 to AAlto - 1 do
  begin
    var FA := AAntes + NativeInt(Fila) * ABytesPorLinea;
    var FD := ADespues + NativeInt(Fila) * ABytesPorLinea;
    // la fila entera igual, lo comun: de una vez
    if CompareMem(FA, FD, AAncho * ABytesPorPixel) then
      Continue;
    for var Col := 0 to AAncho - 1 do
    begin
      var Distinto := False;
      for var K := 0 to ACanales - 1 do
        if FA[Col * ABytesPorPixel + K] <> FD[Col * ABytesPorPixel + K] then
          Distinto := True;
      if not Distinto then
        Continue;
      Inc(Result.Pixeles);
      if Col < MinX then
        MinX := Col;
      if Col > MaxX then
        MaxX := Col;
      if Fila < MinY then
        MinY := Fila;
      MaxY := Fila;
    end;
  end;
  if Result.Pixeles = 0 then
    Exit;
  Result.X := MinX;
  Result.Y := MinY;
  Result.Ancho := MaxX - MinX + 1;
  Result.Alto := MaxY - MinY + 1;
end;

function AnchoQueCabe(AAncho, AAlto, AMaxAncho, AMaxPixeles: Integer): Integer;
begin
  Result := AAncho;
  if (AMaxAncho > 0) and (Result > AMaxAncho) then
    Result := AMaxAncho;
  if (AMaxPixeles <= 0) or (AAncho <= 0) or (AAlto <= 0) then
    Exit;
  // una fila de margen: el redondeo del alto de la que ya se redujo
  if Int64(Result) * Round(AAlto * (Result / AAncho)) > Int64(AMaxPixeles) + Result then
    Result := Trunc(Sqrt(AMaxPixeles * (AAncho / AAlto)));
  if Result < 1 then
    Result := 1;
end;

function AjustaAlLienzo(var X, Y, W, H: Integer; AAncho, AAlto: Integer): Boolean;
begin
  if X < 0 then
  begin
    Inc(W, X);
    X := 0;
  end;
  if Y < 0 then
  begin
    Inc(H, Y);
    Y := 0;
  end;
  // (W > AAncho - X y no X + W > AAncho: con un W de diez cifras la suma desborda)
  if W > AAncho - X then
    W := AAncho - X;
  if H > AAlto - Y then
    H := AAlto - Y;
  Result := (W > 0) and (H > 0);
end;

function CambiaFuera(const AAntes, ADespues: TArray<Byte>; AAncho, AAlto, X, Y, W, H: Integer): Boolean;
var
  Todo, Dentro: Int64;
  Desde: NativeInt;
begin
  Desde := (NativeInt(Y) * AAncho + X) * 4;
  Todo := CambioEntrePixeles(@AAntes[0], @ADespues[0], AAncho, AAlto, AAncho * 4, 4, 3).Pixeles;
  Dentro := CambioEntrePixeles(@AAntes[Desde], @ADespues[Desde], W, H, AAncho * 4, 4, 3).Pixeles;
  Result := (Todo - Dentro) * 2000 > Int64(AAncho) * AAlto;
end;

function RecortaPixeles(const APixeles: TArray<Byte>; AAncho, X, Y, W, H: Integer): TArray<Byte>;
begin
  SetLength(Result, NativeInt(W) * H * 4);
  for var Fila := 0 to H - 1 do
    Move(APixeles[(NativeInt(Y + Fila) * AAncho + X) * 4], Result[NativeInt(Fila) * W * 4], W * 4);
end;

function ReducePixeles(const APixeles: TArray<Byte>; AAncho, AAlto, AMaxAncho: Integer;
  out AW, AH: Integer): TArray<Byte>;
const
  // los pesos de cada pixel de salida suman UNO en cada eje: el producto de los dos
  // por 255 cabe en 32 bits
  UNO = 4096;
type
  // de que pixeles de origen sale uno de salida, y con cuanto de cada uno
  TReparto = record
    Desde: Integer;
    Pesos: TArray<Cardinal>;
  end;

  function Reparte(AOrigen, ADestino: Integer): TArray<TReparto>;
  var
    D, I, Primero, Ultimo, Queda: Integer;
    Empieza, Acaba: Double;
  begin
    SetLength(Result, ADestino);
    for D := 0 to ADestino - 1 do
    begin
      Empieza := D * AOrigen / ADestino;
      Acaba := (D + 1) * AOrigen / ADestino;
      Primero := Trunc(Empieza);
      Ultimo := Trunc(Acaba);
      if (Ultimo > Primero) and (Ultimo >= Acaba) then
        Dec(Ultimo);
      if Ultimo > AOrigen - 1 then
        Ultimo := AOrigen - 1;
      Result[D].Desde := Primero;
      SetLength(Result[D].Pesos, Ultimo - Primero + 1);
      Queda := UNO;
      for I := Primero to Ultimo do
      begin
        var Izq: Double := I;
        if Empieza > Izq then
          Izq := Empieza;
        var Der: Double := I + 1;
        if Acaba < Der then
          Der := Acaba;
        var Peso := Round((Der - Izq) / (Acaba - Empieza) * UNO);
        // el redondeo, al ultimo: suman UNO justo
        if (I = Ultimo) or (Peso > Queda) then
          Peso := Queda;
        Result[D].Pesos[I - Primero] := Peso;
        Dec(Queda, Peso);
      end;
    end;
  end;

var
  Columnas, Filas: TArray<TReparto>;
  Fila, Suma: TArray<Cardinal>;
  FilaDe, X, Y, I, K: Integer;
  Origen, Salida: PByte;
  R, G, B, Peso: Cardinal;
begin
  AW := AAncho;
  AH := AAlto;
  if (AMaxAncho <= 0) or (AAncho <= AMaxAncho) or (AAlto <= 0) then
    Exit(APixeles);
  AW := AMaxAncho;
  AH := Round(AAlto * (AMaxAncho / AAncho));
  if AH < 1 then
    AH := 1;
  Columnas := Reparte(AAncho, AW);
  Filas := Reparte(AAlto, AH);
  SetLength(Result, AW * AH * 4);
  SetLength(Fila, AW * 3);
  SetLength(Suma, AW * 3);
  FilaDe := -1; // la de origen que hay en Fila, ya reducida de ancho: la comparten dos de salida
  for Y := 0 to AH - 1 do
  begin
    FillChar(Suma[0], Length(Suma) * SizeOf(Cardinal), 0);
    for K := 0 to High(Filas[Y].Pesos) do
    begin
      if FilaDe <> Filas[Y].Desde + K then
      begin
        FilaDe := Filas[Y].Desde + K;
        for X := 0 to AW - 1 do
        begin
          Origen := @APixeles[(NativeInt(FilaDe) * AAncho + Columnas[X].Desde) * 4];
          B := 0;
          G := 0;
          R := 0;
          for I := 0 to High(Columnas[X].Pesos) do
          begin
            Peso := Columnas[X].Pesos[I];
            Inc(B, Origen[0] * Peso);
            Inc(G, Origen[1] * Peso);
            Inc(R, Origen[2] * Peso);
            Inc(Origen, 4);
          end;
          Fila[X * 3] := B;
          Fila[X * 3 + 1] := G;
          Fila[X * 3 + 2] := R;
        end;
      end;
      Peso := Filas[Y].Pesos[K];
      for X := 0 to High(Suma) do
        Inc(Suma[X], Fila[X] * Peso);
    end;
    Salida := @Result[NativeInt(Y) * AW * 4];
    for X := 0 to AW - 1 do
    begin
      Salida[0] := Suma[X * 3] shr 24;
      Salida[1] := Suma[X * 3 + 1] shr 24;
      Salida[2] := Suma[X * 3 + 2] shr 24;
      Salida[3] := 255;
      Inc(Salida, 4);
    end;
  end;
end;

end.
