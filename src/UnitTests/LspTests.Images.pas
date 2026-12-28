unit LspTests.Images;

{ Captura en UN SOLO PASO (25-sep-2026): el escalado en memoria, el adjunto
  que viaja como item image y se lleva una sola vez, y el reconocedor de
  capturas del agente con sus dos subcarpetas (desktop y android). Y el
  tamano y el recorte EN MEMORIA, que leen y escriben por las puertas quienes
  los llaman (1.18.2, 2b). }

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TImageTests = class
  public
    [Test] procedure EscalaReduceAlAnchoMaximo;
    [Test] procedure EscalaNoTocaLoQueYaCabe;
    [Test] procedure AdjuntoViajaComoItemImage;
    [Test] procedure AdjuntoSeConsumeAlEnvolver;
    [Test] procedure LimpiarDescartaAdjuntos;
    [Test] procedure CapturaDelAgenteReconoceSusDosSubcarpetas;
    [Test] procedure FrameSinTokenDejaLosPixelesComoVienen;
    [Test] procedure FrameConvierteEscalaYOrigen;
    [Test] procedure FrameEsLaInversaDeSuNombrador;
    [Test] procedure FrameRechazaFormaYPuntoFuera;
    [Test] procedure CapturaConOutEnTemporalesSeRechaza;
    [Test] procedure BorradoSoloDentroDeLoDesechable;
    [Test] procedure BorradoNuncaUnidadNiSistema;
    [Test] procedure DescargaTemporalNombradorYLector;
    [Test] procedure SinCapturaDiceElMotivo;
    [Test] procedure DenegadaPorElCodigoNoPorLaFrase;
    [Test] procedure TamanoSaleDeLaCabecera;
    [Test] procedure CabeceraPngLectorInversoDelEscritor;
    [Test] procedure EscritorDelNodoLoLeeElDecodificador;
    [Test] procedure IdatLargoQueLaVclNoLeeSeLeeRepartido;
    [Test] procedure IdatLargoDanadoSeSigueRechazando;
    [Test] procedure SinIdatLargoSaleTalCual;
    [Test] procedure EscritorDelNodoReparteSusIdat;
    [Test] procedure RecorteEnMemoriaSeAjustaAlLienzo;
    [Test] procedure CasaDeEntregablesReconoceASuNombrador;
    [Test] procedure ColocarEnLaCasaLoJuzgaSuNombrador;
    [Test] procedure CapturaSinSalidaSeConsumeYLoDice;
    [Test] procedure EnLineaLoQueCabeSaleTalCual;
    [Test] procedure EnLineaLoQueNoCabePasaAJpegDelMismoTamano;
    [Test] procedure EnLineaLoQueNiAsiCabeLoDice;
    [Test] procedure EntregaEnLineaGrandeCabeConElMismoFrame;
    [Test] procedure GestoBienDejaSoloLaAccion;
    [Test] procedure GestoConAvisoLoConserva;
    [Test] procedure StatusYFalloSonDiagnosticoSinProtocoloNiUso;
    [Test] procedure NodoWindowsGestoBienDejaSoloLaAccion;
    [Test]
    procedure LasLineasDelNodoTienenUnLector;
    [Test]
    procedure NodoLinuxCgroupEsDelArranque;
    [Test]
    procedure FrameRegionConvierteLasDosEsquinas;
    [Test]
    procedure FrameRegionRechazaLaQueNoCabe;
    [Test]
    procedure PixelesDePngLeeLoQueEscribeElNodo;
    [Test]
    procedure PixelesDePngComoElJuezDeLaVcl;
    [Test]
    procedure CambioEntrePixelesDaCuantosYDonde;
    [Test]
    procedure LineaDeCambioLectorInversoDelCompositor;
    // Q2 de la 1.40
    [Test] procedure EscalaEsLaMediaYNoTiraLineas;
    [Test] procedure ReducirNoCambiaUnColorLiso;
    [Test] procedure LineaDeTamanoLectorInversoDelCompositor;
    [Test] procedure ElPngDetrasDeUnTextoYElCortado;
    [Test]
    procedure ElTrozoQueRecortaElNodo;
    [Test]
    procedure LoQueCambiaFueraDelTrozo;
    [Test]
    procedure ElAnchoQueCabe;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Types,
  System.JSON,
  Vcl.Graphics,
  Vcl.Imaging.pngimage,
  Lsp.Imagen,
  Lsp.Png,
  Mld.Captura,   // GuardarPNG: el escritor de PNG del nodo de escritorio
  Mld.Textos,    // el catalogo del nodo (ANTES de Lsp.Texts: su MsgFmt no tapa al de la casa)
  Lsp.InlineImages,
  Lsp.Base64,
  Lsp.Guard,
  Lsp.RemoteRun, // MotivoSinCaptura
  Lsp.TextoDelNodo, // LineaDeCambio y su lector (W23)
  Lsp.Texts,
  Lsp.Puertas,   // ColocaContenido con su lugar (2i)
  Lsp.Casa,
  Vcl.Imaging.jpeg, // las imagenes en linea que no caben en PNG
  System.StrUtils,
  System.Math,
  System.ZLib,   // adler32: la cola del zlib que se escribe a mano abajo
  Lsp.Capturas;

function PngDe(W, H: Integer): TArray<Byte>;
var
  Bmp: TBitmap;
  Png: TPngImage;
  S: TBytesStream;
begin
  Bmp := TBitmap.Create;
  Png := TPngImage.Create;
  S := TBytesStream.Create;
  try
    Bmp.PixelFormat := pf24bit;
    Bmp.SetSize(W, H);
    Bmp.Canvas.Brush.Color := clRed;
    Bmp.Canvas.FillRect(Rect(0, 0, W, H));
    Png.Assign(Bmp);
    Png.SaveToStream(S);
    Result := Copy(S.Bytes, 0, S.Size);
  finally
    S.Free;
    Png.Free;
    Bmp.Free;
  end;
end;

{ Un PNG que pesa como una captura de verdad: un degradado con ruido (el
  ruido es lo que no comprime en PNG - el fondo de foto del Zorin, 972 KB a
  1280, 16-oct-2026 - y un JPEG si lo aguanta). Determinista: su propio
  generador, no Random. }
function PngRuidoso(W, H: Integer): TArray<Byte>;
var
  Bmp: TBitmap;
  Png: TPngImage;
  S: TBytesStream;
  Fila: PByte;
  Semilla: Cardinal;

  function Canal(Base: Integer): Byte;
  begin
    Semilla := Semilla * 1103515245 + 12345;
    Result := Byte(Max(0, Min(255, Base + Integer((Semilla shr 16) mod 49) - 24)));
  end;

begin
  Bmp := TBitmap.Create;
  Png := TPngImage.Create;
  S := TBytesStream.Create;
  Semilla := 20261016;
  try
    Bmp.PixelFormat := pf24bit;
    Bmp.SetSize(W, H);
    for var Y := 0 to H - 1 do
    begin
      Fila := Bmp.ScanLine[Y];
      for var X := 0 to W - 1 do
      begin
        Fila[X * 3] := Canal(X * 255 div W);
        Fila[X * 3 + 1] := Canal(Y * 255 div H);
        Fila[X * 3 + 2] := Canal(128);
      end;
    end;
    Png.Assign(Bmp);
    Png.SaveToStream(S);
    Result := Copy(S.Bytes, 0, S.Size);
  finally
    S.Free;
    Png.Free;
    Bmp.Free;
  end;
end;

{ El ancho y el alto de un JPEG, por el decodificador de la RTL. }
procedure TamanoJpeg(const B: TArray<Byte>; out W, H: Integer);
var
  Jpg: TJPEGImage;
  S: TBytesStream;
begin
  Jpg := TJPEGImage.Create;
  S := TBytesStream.Create(B);
  try
    Jpg.LoadFromStream(S);
    W := Jpg.Width;
    H := Jpg.Height;
  finally
    S.Free;
    Jpg.Free;
  end;
end;

function Iguales(const A, B: TArray<Byte>): Boolean;
begin
  Result := (Length(A) = Length(B)) and
    ((Length(A) = 0) or CompareMem(@A[0], @B[0], Length(A)));
end;

{ Un PNG BUENO que el lector de la VCL rechaza con "crc error" (24-nov-2026, una
  captura de gnome-screenshot del Fedora): un solo IDAT cuyo zlib son tres bloques
  guardados, de tamano exacto, y cuya cola - la suma adler32 - queda justo detras de
  los dos pedazos de 65.535 bytes que lee la VCL. 3360 x 13 RGB: 13 filas de
  1 + 3360 x 3 = 10.081 bytes, 131.053; 2 (cabecera zlib) + 3 x 5 (cabeceras de
  bloque) + 131.053 = 131.070 = 2 x 65.535, y los 4 de adler32 detras. ACrudo, las
  filas; ADatos, el zlib entero. }
function PngConIdatQueLaVclNoLee(out ACrudo, ADatos: TArray<Byte>): TArray<Byte>;
const
  ANCHO = 3360;
  ALTO = 13;
var
  I, P, N, Bloque: Integer;
  A: Cardinal;
begin
  SetLength(ACrudo, ALTO * (1 + ANCHO * 3));
  for I := 0 to High(ACrudo) do
    ACrudo[I] := Byte(I * 7 + I div 251);
  for I := 0 to ALTO - 1 do
    ACrudo[I * (1 + ANCHO * 3)] := 0; // el filtro de cada fila: ninguno
  ADatos := [$78, $01];
  P := 0;
  for Bloque := 1 to 3 do
  begin
    N := Length(ACrudo) div 3;
    if Bloque = 3 then
      N := Length(ACrudo) - P;
    ADatos := ADatos + [Byte(Ord(Bloque = 3)), Byte(N), Byte(N shr 8), Byte(not N),
      Byte((not N) shr 8)] + Copy(ACrudo, P, N);
    Inc(P, N);
  end;
  A := adler32(adler32(0, nil, 0), @ACrudo[0], Length(ACrudo));
  ADatos := ADatos + [Byte(A shr 24), Byte(A shr 16), Byte(A shr 8), Byte(A)];
  SetLength(Result, Length(FIRMA_PNG));
  Move(FIRMA_PNG[0], Result[0], Length(FIRMA_PNG));
  Result := Result + TrozoPng(TROZO_IHDR, DatosIhdr(ANCHO, ALTO)) + TrozoPng(TROZO_IDAT, ADatos) +
    TrozoPng(TROZO_IEND, nil);
end;

procedure TImageTests.EscalaReduceAlAnchoMaximo;
var
  Sal: TArray<Byte>;
  Esc: Double;
  W, H: Integer;
begin
  Assert.AreEqual('', EscalaPngBytes(PngDe(2000, 100), 1000, Sal, Esc, W, H));
  Assert.AreEqual(1000, W);
  Assert.AreEqual(50, H);
  Assert.AreEqual(0.5, Esc, 0.0001);
  Assert.IsTrue(Length(Sal) > 0, 'sin bytes de salida');
end;

{ Rayas de un pixel, negra y blanca, a la mitad: cada pixel es la media de una y otra, y
  no una de las dos. Con y sin canal alfa, que iban por dos caminos de la VCL y los dos
  tiraban columnas: la letra de toda captura reducida salia dentada (ROJO en la 1.39.0:
  salian 0 o 255) }
procedure TImageTests.EscalaEsLaMediaYNoTiraLineas;
var
  Sal: TArray<Byte>;
  P: TPixelesPng;
  Esc: Double;
  W, H: Integer;
  Png: TPngImage;
  S: TBytesStream;
begin
  for var ConAlfa := False to True do
  begin
    if ConAlfa then
      Png := TPngImage.CreateBlank(COLOR_RGBALPHA, 8, 1000, 20)
    else
      Png := TPngImage.CreateBlank(COLOR_RGB, 8, 1000, 20);
    S := TBytesStream.Create;
    try
      for var Y := 0 to 19 do
      begin
        for var X := 0 to 999 do
          Png.Pixels[X, Y] := IfThen(Odd(X), clWhite, clBlack);
        if ConAlfa then
          FillChar(Png.AlphaScanline[Y]^, 1000, 255);
      end;
      Png.SaveToStream(S);
      Assert.AreEqual('', EscalaPngBytes(Copy(S.Bytes, 0, S.Size), 500, Sal, Esc, W, H));
    finally
      S.Free;
      Png.Free;
    end;
    Assert.IsTrue(PixelesDePng(Sal, P), 'la reducida se lee');
    for var I := 0 to High(P.Datos) do
      if (P.Datos[I] < 126) or (P.Datos[I] > 129) then
        Assert.Fail(Format('alfa=%s: el byte %d vale %d, y la media de 0 y 255 es 127',
          [BoolToStr(ConAlfa, True), I, P.Datos[I]]));
  end;
end;

{ Los pesos de cada pixel suman justo uno, con una reduccion que no es entera (3440 a
  1280): un color liso sale el mismo, sin bandas }
procedure TImageTests.ReducirNoCambiaUnColorLiso;
var
  Ent, Sal: TArray<Byte>;
  W, H: Integer;
begin
  SetLength(Ent, 3440 * 40 * 4);
  for var I := 0 to High(Ent) do
    Ent[I] := Byte(255 - (I mod 4) * 60);
  Sal := ReducePixeles(Ent, 3440, 40, 1280, W, H);
  Assert.AreEqual(1280, W);
  Assert.AreEqual(15, H);
  Assert.AreEqual(1280 * 15 * 4, Integer(Length(Sal)));
  for var I := 0 to High(Sal) do
    if (I mod 4 < 3) and (Sal[I] <> 255 - (I mod 4) * 60) then
      Assert.Fail(Format('el byte %d vale %d', [I, Sal[I]]));
  Assert.IsTrue(Iguales(Ent, ReducePixeles(Ent, 3440, 40, 0, W, H)), 'sin ancho pedido, la misma');
  Assert.AreEqual(3440, W);
end;

{ la captura de Android: el PNG viene detras de lo que mide la pantalla, y uno cortado por
  el camino trae su tamano en la cabecera }
procedure TImageTests.ElPngDetrasDeUnTextoYElCortado;
var
  Png, Todo: TArray<Byte>;
  W, H, Donde: Integer;
begin
  Png := [];
  for var B in FIRMA_PNG do
    Png := Png + [B];
  Png := Png + TrozoPng(TROZO_IHDR, DatosIhdr(7, 5)) + TrozoPng(TROZO_IDAT, [1, 2, 3]) + TrozoPng(TROZO_IEND, nil);
  Todo := TArray<Byte>(TEncoding.ASCII.GetBytes('Physical size: 7x5'#10)) + Png;
  Donde := DondeEmpiezaElPng(Todo);
  Assert.AreEqual(19, Donde);
  Assert.IsTrue(PngEntero(Copy(Todo, Donde, MaxInt)), 'entero');
  Assert.IsTrue(PngEntero(Png + [9, 9]), 'lo que venga detras del IEND no lo estropea');
  Assert.AreEqual(-1, DondeEmpiezaElPng(Copy(Todo, 0, 22)), 'media firma no es un PNG');
  Assert.AreEqual(-1, DondeEmpiezaElPng(nil), 'nada');
  for var N := 0 to Length(Png) - 1 do
    Assert.IsFalse(PngEntero(Copy(Png, 0, N)), Format('cortado a los %d bytes', [N]));
  Assert.IsTrue(TamanoPngBytes(Copy(Png, 0, 40), W, H) and (W = 7), 'y cortado, su cabecera si dice un tamano');
  Todo := Copy(Png);
  Todo[42] := Todo[42] xor 1; // un byte del IDAT
  Assert.IsFalse(PngEntero(Todo), 'un byte cambiado');
end;

procedure TImageTests.LineaDeTamanoLectorInversoDelCompositor;
var
  V: string;
  W, H: Integer;
begin
  Assert.IsTrue(LineaDelNodo(LineaDeTamano(3440, 1440) + #13, NODO_TAMANO, V), 'con su marca');
  Assert.IsTrue(LeeLineaDeTamano(V, W, H), V);
  Assert.AreEqual('3440x1440', Format('%dx%d', [W, H]));
  Assert.IsFalse(LeeLineaDeTamano('3440', W, H), 'le falta un numero');
  Assert.IsFalse(LeeLineaDeTamano('0 1440', W, H), 'un cero no es un tamano');
  Assert.AreEqual(0, H, 'y no deja medio dato');
  Assert.AreEqual('', SalidaParaElAgente(LineaDeTamano(5, 1), False), 'no se le ensena');
end;

procedure TImageTests.EscalaNoTocaLoQueYaCabe;
var
  Ent, Sal: TArray<Byte>;
  Esc: Double;
  W, H: Integer;
begin
  Ent := PngDe(500, 40);
  Assert.AreEqual('', EscalaPngBytes(Ent, 1000, Sal, Esc, W, H));
  Assert.AreEqual(1.0, Esc, 0.0001);
  Assert.AreEqual(500, W);
  Assert.IsTrue(Iguales(Sal, Ent), 'lo que ya cabe debe salir tal cual');
end;

procedure TImageTests.AdjuntoViajaComoItemImage;
var
  Arr: TJSONArray;
  B, Dec: TArray<Byte>;
begin
  ClearAttachedImages;
  B := PngDe(10, 10);
  AttachImage(B, 'image/png');
  Arr := WrapWithAttachedImages('{"ok":true}');
  try
    Assert.IsNotNull(Arr);
    Assert.AreEqual(2, Arr.Count);
    Assert.AreEqual('text', (Arr.Items[0] as TJSONObject).GetValue<string>('type'));
    Assert.AreEqual('{"ok":true}', (Arr.Items[0] as TJSONObject).GetValue<string>('text'));
    Assert.AreEqual('image', (Arr.Items[1] as TJSONObject).GetValue<string>('type'));
    Assert.AreEqual('image/png', (Arr.Items[1] as TJSONObject).GetValue<string>('mimeType'));
    Assert.AreEqual('', Base64ToBytes((Arr.Items[1] as TJSONObject).GetValue<string>('data'), 'data', Dec));
    Assert.IsTrue(Iguales(Dec, B), 'la imagen no vuelve byte a byte');
  finally
    Arr.Free;
  end;
end;

procedure TImageTests.AdjuntoSeConsumeAlEnvolver;
begin
  ClearAttachedImages;
  AttachImage(PngDe(4, 4), 'image/png');
  WrapWithAttachedImages('x').Free;
  Assert.IsNull(WrapWithAttachedImages('x'), 'el adjunto viajo dos veces');
end;

procedure TImageTests.LimpiarDescartaAdjuntos;
begin
  AttachImage(PngDe(4, 4), 'image/png');
  ClearAttachedImages;
  Assert.IsNull(WrapWithAttachedImages('x'), 'un adjunto sobrevivio a la limpieza');
end;

procedure TImageTests.CapturaDelAgenteReconoceSusDosSubcarpetas;
begin
  Assert.IsTrue(IsAgentCapture('C:\w\__delphi-temp\hermes\desktop\desktop-a.png'), 'desktop');
  Assert.IsTrue(IsAgentCapture('C:\w\__delphi-temp\hermes\android\android-a.png'), 'android');
  Assert.IsFalse(IsAgentCapture('C:\w\capturas\desktop\a.png'), 'un out= del agente no es temporal');
  Assert.IsFalse(IsAgentCapture('C:\w\__delphi-temp\hermes\desktop\a.txt'), 'solo png');
end;

procedure TImageTests.FrameSinTokenDejaLosPixelesComoVienen;
var
  X, Y: Integer;
begin
  Assert.AreEqual('', FramePoint('', '330', '288', X, Y));
  Assert.AreEqual(330, X);
  Assert.AreEqual(288, Y);
end;

procedure TImageTests.FrameConvierteEscalaYOrigen;
var
  X, Y: Integer;
begin
  // escritorio de 3440 servido a 1280: (640,268) de la imagen -> (1720,720)
  Assert.AreEqual('', FramePoint('1280x536@3440x1440+0+0', '640', '268', X, Y));
  Assert.AreEqual(1720, X);
  Assert.AreEqual(720, Y);
  // recorte de 400x300 en (1000,200) sin escalar: se suma el origen
  Assert.AreEqual('', FramePoint('400x300@400x300+1000+200', '10', '20', X, Y));
  Assert.AreEqual(1010, X);
  Assert.AreEqual(220, Y);
  // Android: PNG de 1080x2400 y pantalla en vigor 720x1600 (tapScale 2/3)
  Assert.AreEqual('', FramePoint('1080x2400@720x1600+0+0', '540', '1200', X, Y));
  Assert.AreEqual(360, X);
  Assert.AreEqual(800, Y);
end;

procedure TImageTests.FrameEsLaInversaDeSuNombrador;
var
  X, Y: Integer;
begin
  Assert.AreEqual('1280x536@3440x1440+5+-7', FrameOf(1280, 536, 3440, 1440, 5, -7));
  Assert.AreEqual('', FramePoint(FrameOf(1280, 536, 3440, 1440, 5, -7), '0', '0', X, Y));
  Assert.AreEqual(5, X);
  Assert.AreEqual(-7, Y);
end;

procedure TImageTests.FrameRechazaFormaYPuntoFuera;
var
  X, Y: Integer;
begin
  Assert.IsTrue(EsRechazo(FramePoint('1280x536', '1', '1', X, Y)), 'un frame malo se rechaza');
  Assert.IsTrue(EsRechazo(FramePoint('0x536@3440x1440+0+0', '1', '1', X, Y)), 'un frame malo se rechaza');
  Assert.IsTrue(EsRechazo(FramePoint('1280x536@3440x1440+0+0', '1280', '10', X, Y)), 'un frame malo se rechaza');
  Assert.IsTrue(EsRechazo(FramePoint('1280x536@3440x1440+0+0', '-1', '10', X, Y)), 'un frame malo se rechaza');
end;

procedure TImageTests.CapturaConOutEnTemporalesSeRechaza;
var
  F, R: string;
begin
  // Junto al ejecutor: dentro del repo, o sea dentro de la jaula con la que
  // lo lance el servidor de pruebas (una ruta de fuera la rechaza la jaula y
  // nunca llega a la regla de temporales).
  R := CaptureTarget(ExtractFilePath(ParamStr(0)) + '__delphi-temp\cap.png',
    CAPTURE_SUB_DESKTOP, 'desktop', '.png', F);
  Assert.IsTrue(EsRechazo(R), 'una captura con out= en __delphi-temp se acumula: ' + R);
  Assert.IsTrue(HasMsg(R, SN_CAPTURE_OUT_TEMP_HINT), 'el rechazo dice que se omita out: ' + R);
  // (la jaula la pone el servidor que lanza el ejecutor: aqui solo la regla)
  Assert.AreEqual('', DeadCopyWriteDenied('C:\w\proyecto\capturas\cap.png'),
    'una carpeta del proyecto no es una carpeta muerta');
end;

procedure TImageTests.BorradoSoloDentroDeLoDesechable;
begin
  Assert.AreEqual('', BorradoDenegado('C:\w\proyecto\__delphi-temp\x'), 'dentro de la temporal');
  Assert.AreEqual('', BorradoDenegado('C:\w\proyecto\__delphi-temp\hermes\desktop'),
    'el __ se exige a la RAIZ de la zona; lo de dentro se llama como sea');
  Assert.AreEqual('', BorradoDenegado('C:\w\proyecto\__delphi-patch\20260918'), 'dentro de la papelera');
  Assert.AreEqual('', BorradoDenegado('C:\w\capturas\__tmp-abcd1234'), 'una descarga temporal');
  Assert.IsTrue(EsMsg(BorradoDenegado('C:\w\proyecto\__delphi-temp'), SR_BORRADO_DENEGADO_FMT), 'la temporal misma, no');
  Assert.IsTrue(EsMsg(BorradoDenegado('C:\w\proyecto\__delphi-patch'), SR_BORRADO_DENEGADO_FMT), 'la papelera misma, no');
  Assert.IsTrue(EsMsg(BorradoDenegado('C:\w\proyecto\src'), SR_BORRADO_DENEGADO_FMT), 'una carpeta de proyecto, no');
  Assert.IsTrue(EsMsg(BorradoDenegado('C:\w\capturas\__tmp-zz'), SR_BORRADO_DENEGADO_FMT), 'un __tmp- que no es del nombrador, no');
  Assert.IsTrue(EsMsg(BorradoDenegado('C:\w\capturas\.tmp-abcd1234'), SR_BORRADO_DENEGADO_FMT), 'el prefijo viejo, sin __, no');
  Assert.IsTrue(EsMsg(BorradoDenegado('C:\w\delphi-temp\x'), SR_BORRADO_DENEGADO_FMT), 'una carpeta que se llama casi igual pero sin __, no');
  // la negativa PROPIA ante los metadatos git, dentro de lo desechable: P4 de
  // test_purga_repo_118 la pide por la tool y la para antes la puerta de
  // entrada, asi que esta no la media nadie (2g de la 1.18.x)
  Assert.IsTrue(EsMsg(BorradoDenegado('C:\w\proyecto\__delphi-patch\20260918\repo\.git'),
    SR_GUARD_GIT_METADATA_FMT), 'el .git de un repo de la papelera, no');
  Assert.IsTrue(EsMsg(BorradoDenegado('C:\w\proyecto\__delphi-temp\repo\.git\objects'),
    SR_GUARD_GIT_METADATA_FMT), 'dentro de un .git de la temporal, no');
end;

procedure TImageTests.BorradoNuncaUnidadNiSistema;
begin
  Assert.IsTrue(EsMsg(BorradoDenegado(''), SR_BORRADO_DENEGADO_FMT), 'vacia');
  Assert.IsTrue(EsMsg(BorradoDenegado('relativo\__delphi-temp\x'), SR_BORRADO_DENEGADO_FMT), 'relativa');
  Assert.IsTrue(EsMsg(BorradoDenegado('C:\'), SR_BORRADO_DENEGADO_FMT), 'unidad');
  Assert.IsTrue(EsMsg(BorradoDenegado('\\servidor\recurso'), SR_BORRADO_DENEGADO_FMT), 'recurso compartido');
  Assert.IsTrue(EsMsg(BorradoDenegado(GetEnvironmentVariable('WINDIR')), SR_BORRADO_DENEGADO_FMT), 'Windows');
  // (en el contenedor de delphi_test el padre de esta carpeta no se deja abrir
  // y la carpeta misma si: las dos formas tienen que negar; medido el 14-oct)
  Assert.IsTrue(EsMsg(BorradoDenegado(ExtractFileDir(ParamStr(0))), SR_BORRADO_DENEGADO_FMT),
    'la carpeta del ejecutable: ' + ExtractFileDir(ParamStr(0)));
end;

procedure TImageTests.DescargaTemporalNombradorYLector;
begin
  Assert.IsTrue(EsCarpetaDescarga(ExtractFileName(NuevaCarpetaDescarga('C:\w'))), 'el lector reconoce al nombrador');
  Assert.IsFalse(EsCarpetaDescarga('__tmp-'), 'sin hex');
  Assert.IsFalse(EsCarpetaDescarga('tmp-abcd1234'), 'sin __');
  Assert.IsFalse(EsCarpetaDescarga('.tmp-abcd1234'), 'el prefijo viejo');
  // ...y EL nombrador de una carpeta nueva (forma 11 de la 1.26), del que la de
  // descarga es una: dentro de la que se le da, su prefijo y 8 hex, otra cada vez
  var U := CarpetaUnica('C:\w', 'test-');
  Assert.AreEqual('C:\w', ExtractFileDir(U));
  Assert.IsTrue(ExtractFileName(U).StartsWith('test-') and (Length(ExtractFileName(U)) = Length('test-') + 8), U);
  Assert.AreNotEqual(U, CarpetaUnica('C:\w', 'test-'), 'otra cada vez');
end;

procedure TImageTests.SinCapturaDiceElMotivo;
var
  R: string;
begin
  // Una respuesta sin captura dice POR QUE, nunca la fontaneria ("el nodo
  // no dijo donde dejo la captura", hasta la 1.5.2).
  R := MotivoSinCaptura('', SN_REMOTERUN_ENV_NONE);
  Assert.IsTrue(HasMsg(R, SN_DESKTOP_MOTIVO_SIN_SESION), 'sin sesion: ' + R);
  R := MotivoSinCaptura('  ' + NODO_CODIGO_WIN + '5', '');
  Assert.IsTrue(HasMsg(R, SN_DESKTOP_MOTIVO_DENEGADA), 'Windows bloqueado: ' + R);
  R := MotivoSinCaptura('-- 2. la pantalla'#10 +
    '  ' + NODO_NO_PUDE + ' org.freedesktop.DBus.Error.NoReply: no reply'#10,
    SN_REMOTERUN_ENV_INHERITED);
  Assert.IsTrue(R.Contains('NoReply'), 'el motivo del propio nodo: ' + R);
  // el NODO primero: el lanzador decia 'sin entorno' y tapaba lo que el nodo
  // habia mirado de verdad (revision 26-sep-2026)
  R := MotivoSinCaptura('  ' + NODO_NO_PUDE + ' no graphical session open for the operator user'#10,
    SN_REMOTERUN_ENV_NONE);
  Assert.IsTrue(R.Contains('operator user'), 'el motivo del nodo gana al del entorno: ' + R);
  R := MotivoSinCaptura('nodo listo', '');
  Assert.IsTrue(HasMsg(R, SN_DESKTOP_MOTIVO_NINGUNO), 'sin motivo: ' + R);
  Assert.IsTrue(EsMsg(R, SR_DESKTOP_SIN_CAPTURA_FMT), 'el motivo va en su mensaje: ' + R);
end;

procedure TImageTests.DenegadaPorElCodigoNoPorLaFrase;
begin
  // V85 de la 1.23.1: Windows niega en SU idioma ("Acces refuse" en un destino
  // frances, y la frase salia "ninguno"); el nodo dice el codigo y se juzga el
  Assert.IsTrue(CapturaDenegada('  ' + NODO_NO_PUDE + ' the screen copy failed (Acces refuse [5])'#10 +
    '  ' + NODO_CODIGO_WIN + '5'#10), 'el 5 es la negativa, diga lo que diga la frase');
  Assert.IsFalse(CapturaDenegada('  ' + NODO_NO_PUDE + ' x'#10'  ' + NODO_CODIGO_WIN + '6'#10),
    'otro codigo no');
  Assert.IsFalse(CapturaDenegada('  Error: Acceso denegado.'), 'la frase sola ya no decide');
end;

procedure TImageTests.TamanoSaleDeLaCabecera;
var
  W, H: Integer;
  B: TArray<Byte>;
begin
  Assert.IsTrue(TamanoPngBytes(PngDe(37, 11), W, H), 'un PNG');
  Assert.AreEqual(37, W);
  Assert.AreEqual(11, H);
  Assert.IsFalse(TamanoPngBytes(TEncoding.ASCII.GetBytes('esto no es un png, aunque mida mas de 24'), W, H),
    'sin la firma no es un PNG');
  Assert.AreEqual(0, W, 'lo que no es un PNG no mide nada');
  B := Copy(PngDe(37, 11), 0, 23);
  Assert.IsFalse(TamanoPngBytes(B, W, H), 'una cabecera cortada (23 bytes) no se lee fuera de su sitio');
  Assert.IsFalse(TamanoPngBytes(nil, W, H), 'nada no es un PNG');
end;

procedure TImageTests.CabeceraPngLectorInversoDelEscritor;
var
  B, D: TArray<Byte>;
  W, H: Integer;
begin
  // lo que escribe el nodo (Mld.Captura): la firma y un trozo IHDR con
  // DatosIhdr - su longitud, su tipo y sus datos; el CRC no lo mira el lector
  D := DatosIhdr(3440, 1440);
  SetLength(B, Length(FIRMA_PNG));
  Move(FIRMA_PNG[0], B[0], Length(FIRMA_PNG));
  B := B + [0, 0, 0, Byte(Length(D))] + TEncoding.ASCII.GetBytes(TROZO_IHDR) + D + [0, 0, 0, 0];
  Assert.IsTrue(TamanoPngBytes(B, W, H), 'el lector lee lo que compone el escritor');
  Assert.AreEqual(3440, W);
  Assert.AreEqual(1440, H);
  Assert.AreEqual(13, Integer(Length(D)), 'los datos del IHDR son 13 bytes');
  // otro trozo en el sitio del IHDR no es una cabecera
  B[12] := Ord('X');
  Assert.IsFalse(TamanoPngBytes(B, W, H), 'sin IHDR en su sitio no es un PNG');
  Assert.AreEqual(0, W);
end;

procedure TImageTests.EscritorDelNodoLoLeeElDecodificador;
var
  Pix: TArray<Byte>;
  F: string;
  Png: TPngImage;
  W, H: Integer;
begin
  // 3 x 2 en BGRA de 32 bits, como el DIB que captura el nodo: azul en (0,0)
  // y rojo en (2,1). El juez es el decodificador de la RTL, que comprueba los
  // CRC al cargar: la firma y el IHDR salen de Lsp.Png desde el 11-oct-2026
  SetLength(Pix, 3 * 2 * 4);
  FillChar(Pix[0], Length(Pix), 0);
  Pix[0] := 255;
  Pix[(1 * 3 + 2) * 4 + 2] := 255;
  F := TPath.Combine(ExtractFilePath(ParamStr(0)), 'nodo-escritor-prueba.png');
  try
    Assert.IsTrue(GuardarPNG(F, @Pix[0], 3, 2, 3 * 4, 32), 'el escritor del nodo');
    Assert.IsTrue(TamanoPngBytes(TFile.ReadAllBytes(F), W, H), 'el lector de la casa lo lee');
    Assert.AreEqual(3, W);
    Assert.AreEqual(2, H);
    Png := TPngImage.Create;
    try
      Png.LoadFromFile(F);
      Assert.AreEqual(3, Png.Width);
      Assert.AreEqual(2, Png.Height);
      Assert.AreEqual(Integer(clBlue), Integer(Png.Pixels[0, 0]), 'azul en (0,0)');
      Assert.AreEqual(Integer(clRed), Integer(Png.Pixels[2, 1]), 'rojo en (2,1)');
      Assert.AreEqual(Integer(clBlack), Integer(Png.Pixels[1, 0]), 'negro en (1,0)');
    finally
      Png.Free;
    end;
  finally
    System.SysUtils.DeleteFile(F);
  end;
end;

procedure TImageTests.IdatLargoQueLaVclNoLeeSeLeeRepartido;
var
  Png, Crudo, Datos, Partido, Juntos, Sal: TArray<Byte>;
  Trozos: TArray<TTrozoPng>;
  Lector: TPngImage;
  S: TBytesStream;
  Rechazado: Boolean;
  X, Y, W, H, AO, HO, Fila: Integer;
begin
  Png := PngConIdatQueLaVclNoLee(Crudo, Datos);
  // la roja es la de la VCL: este PNG bueno, leido tal cual, es "crc error" (si un dia la
  // VCL lo lee, esto lo dice y IdatPartidos sobra)
  Rechazado := False;
  Lector := TPngImage.Create;
  S := TBytesStream.Create(Png);
  try
    try
      Lector.LoadFromStream(S);
    except
      on EPngInvalidCRC do
        Rechazado := True;
    end;
  finally
    S.Free;
    Lector.Free;
  end;
  Assert.IsTrue(Rechazado, 'la VCL rechaza este PNG bueno (si ya no, sobra IdatPartidos)');
  // repartido: los mismos datos comprimidos, en IDAT de 65.535 o menos y con su CRC
  Partido := IdatPartidos(Png);
  Assert.IsTrue(TrozosPng(Partido, Trozos), 'sigue siendo un PNG');
  Juntos := nil;
  for var T in Trozos do
    if T.Tipo = TROZO_IDAT then
    begin
      Assert.IsTrue(T.Largo <= IDAT_MAXIMO_LEGIBLE, 'un IDAT de ' + IntToStr(T.Largo));
      Assert.IsTrue(T.CrcBien, 'con su CRC');
      Juntos := Juntos + Copy(Partido, T.Desde, T.Largo);
    end;
  Assert.IsTrue(Iguales(Datos, Juntos), 'los mismos datos comprimidos');
  // y el lector de la casa lo lee: el recorte sale, con los pixeles que son
  X := 10;
  Y := 5;
  W := 4;
  H := 4;
  Assert.AreEqual('', RecortaPngBytes(Png, X, Y, W, H, AO, HO, Sal));
  Assert.AreEqual(3360, AO);
  Assert.AreEqual(13, HO);
  Fila := 5 * (1 + 3360 * 3) + 1 + 10 * 3;
  Lector := TPngImage.Create;
  S := TBytesStream.Create(Sal);
  try
    Lector.LoadFromStream(S);
    Assert.AreEqual(Integer(Crudo[Fila] or (Crudo[Fila + 1] shl 8) or (Crudo[Fila + 2] shl 16)),
      Integer(Lector.Pixels[0, 0]), 'el pixel (10,5) de la imagen');
  finally
    S.Free;
    Lector.Free;
  end;
end;

procedure TImageTests.IdatLargoDanadoSeSigueRechazando;
var
  Png, Crudo, Datos, Sal: TArray<Byte>;
  Trozos: TArray<TTrozoPng>;
  X, Y, W, H, AO, HO: Integer;
begin
  Png := PngConIdatQueLaVclNoLee(Crudo, Datos);
  Assert.IsTrue(TrozosPng(Png, Trozos));
  // un byte cambiado en medio de los datos: su CRC ya no cuadra
  for var T in Trozos do
    if T.Tipo = TROZO_IDAT then
      Png[T.Desde + 1000] := Png[T.Desde + 1000] xor $FF;
  Assert.IsTrue(Iguales(Png, IdatPartidos(Png)), 'danado: sale tal cual, sin repartir');
  X := 0;
  Y := 0;
  W := 4;
  H := 4;
  Assert.IsTrue(HasMsg(RecortaPngBytes(Png, X, Y, W, H, AO, HO, Sal), SR_CAPT_NO_PUDE_RECORTAR_FMT),
    'y el lector lo rechaza');
  Assert.AreEqual('INTERNAL', MsgOutcome(RecortaPngBytes(Png, X, Y, W, H, AO, HO, Sal)),
    'un fallo del servidor, no un parametro del agente');
end;

procedure TImageTests.SinIdatLargoSaleTalCual;
var
  B: TArray<Byte>;
begin
  B := PngDe(100, 50);
  Assert.IsTrue(Iguales(B, IdatPartidos(B)), 'ningun IDAT largo: los mismos bytes');
  B := TEncoding.ASCII.GetBytes('no es un png');
  Assert.IsTrue(Iguales(B, IdatPartidos(B)), 'lo que no es un PNG, tal cual');
end;

procedure TImageTests.EscritorDelNodoReparteSusIdat;
var
  Pix, B: TArray<Byte>;
  Trozos: TArray<TTrozoPng>;
  F: string;
  N: Integer;
  X: Cardinal;
  Png: TPngImage;
begin
  // ruido (xorshift: no comprime), 400 x 200 en BGRA: 240.000 bytes de filas, mas de un IDAT
  SetLength(Pix, 400 * 200 * 4);
  X := 2463534242;
  for var I := 0 to High(Pix) do
  begin
    X := X xor (X shl 13);
    X := X xor (X shr 17);
    X := X xor (X shl 5);
    Pix[I] := Byte(X);
  end;
  F := TPath.Combine(ExtractFilePath(ParamStr(0)), 'nodo-idat-prueba.png');
  try
    Assert.IsTrue(GuardarPNG(F, @Pix[0], 400, 200, 400 * 4, 32), 'el escritor del nodo');
    B := TFile.ReadAllBytes(F);
    Assert.IsTrue(TrozosPng(B, Trozos), 'un PNG entero');
    N := 0;
    for var T in Trozos do
      if T.Tipo = TROZO_IDAT then
      begin
        Inc(N);
        Assert.IsTrue(T.Largo <= IDAT_MAXIMO_LEGIBLE, 'un IDAT de ' + IntToStr(T.Largo));
        Assert.IsTrue(T.CrcBien, 'con su CRC');
      end;
    Assert.IsTrue(N > 1, 'el ruido no comprime: mas de un IDAT (' + IntToStr(N) + ')');
    Png := TPngImage.Create;
    try
      Png.LoadFromFile(F);
      Assert.AreEqual(400, Png.Width);
      Assert.AreEqual(200, Png.Height);
    finally
      Png.Free;
    end;
  finally
    System.SysUtils.DeleteFile(F);
  end;
end;

procedure TImageTests.RecorteEnMemoriaSeAjustaAlLienzo;
var
  X, Y, W, H, AO, HO, SW, SH: Integer;
  Sal: TArray<Byte>;
begin
  // se sale por la derecha y por abajo: se recorta el recorte
  X := 90;
  Y := 40;
  W := 30;
  H := 30;
  Assert.AreEqual('', RecortaPngBytes(PngDe(100, 50), X, Y, W, H, AO, HO, Sal));
  Assert.AreEqual(10, W, 'ancho ajustado al lienzo');
  Assert.AreEqual(10, H, 'alto ajustado al lienzo');
  Assert.AreEqual(100, AO);
  Assert.AreEqual(50, HO);
  Assert.IsTrue(TamanoPngBytes(Sal, SW, SH), 'la salida es un PNG');
  Assert.AreEqual(10, SW);
  Assert.AreEqual(10, SH);
  // y por la izquierda: el origen pasa a 0 y el ancho pierde lo de fuera
  X := -5;
  Y := 0;
  W := 20;
  H := 5;
  Assert.AreEqual('', RecortaPngBytes(PngDe(100, 50), X, Y, W, H, AO, HO, Sal));
  Assert.AreEqual(0, X);
  Assert.AreEqual(15, W);
  // entero fuera de la imagen: el motivo, y ninguna salida
  X := 200;
  Y := 0;
  W := 10;
  H := 10;
  Assert.IsTrue(HasMsg(RecortaPngBytes(PngDe(100, 50), X, Y, W, H, AO, HO, Sal),
    SN_CAPT_RECORTE_FUERA_CAPTURA_FMT), 'fuera de la captura');
  Assert.AreEqual(0, Integer(Length(Sal)), 'un recorte que no se hizo no deja bytes');
  // lo que no es un PNG: el motivo, y ninguna salida
  X := 0;
  Y := 0;
  W := 10;
  H := 10;
  Assert.IsTrue(HasMsg(RecortaPngBytes(TEncoding.ASCII.GetBytes('no es un png'), X, Y, W, H, AO, HO, Sal),
    SR_CAPT_NO_PUDE_RECORTAR_FMT), 'no es un PNG');
  Assert.AreEqual(0, Integer(Length(Sal)), 'un recorte que fallo no deja bytes');
end;

procedure TImageTests.CasaDeEntregablesReconoceASuNombrador;
begin
  // el lector reconoce lo que compone el nombrador (AgentTempDir); una carpeta
  // cualquiera no. La casa es NUESTRA: en la temporal del servidor, nunca en
  // un workspace (1.18.2, 2af), y el resto de esa temporal (el mensaje de un
  // commit, un contenedor de test) no es una captura que se entregue. Los
  // enlaces y los workspaces los mide test_captura_puertas_1182 (S3, E1-E4)
  Assert.IsTrue(EnCasaDeEntregables(AgentTempDir(CAPTURE_SUB_DESIGNER) + '\designer-x.png'),
    'lo que compone el nombrador');
  Assert.IsTrue(StartsText(IncludeTrailingPathDelimiter(ServerTempDir('')), AgentTempDir(CAPTURE_SUB_DESIGNER)),
    'la casa, en la temporal del servidor: ' + AgentTempDir(CAPTURE_SUB_DESIGNER));
  Assert.IsFalse(EnCasaDeEntregables(ServerTempDir('git') + '\designer\designer-x.png'),
    'el resto de la temporal del servidor no es la casa de capturas');
  Assert.IsFalse(EnCasaDeEntregables('C:\w\capturas\designer\designer-x.png'), 'una carpeta cualquiera');
end;

procedure TImageTests.ColocarEnLaCasaLoJuzgaSuNombrador;
var
  Dentro, Fuera, Motivo: string;
begin
  // con ltEntregables, Coloca pregunta la puerta de la casa (EscribeBytes) y
  // no la de la jaula (1.18.2, 2i): lo que compone el nombrador se coloca; una
  // ruta de la raiz del ejecutor fuera de su casa, que la jaula SI admitiria,
  // se niega antes de crear nada. La segunda barrera: por la tool, CaptureTarget
  // ya niega antes (CAPT-010) y esto no se ve
  Dentro := AgentTempDir(CAPTURE_SUB_DESKTOP) + '\desktop-dunit-casa.png';
  ColocaContenido(Dentro, PngDe(4, 4), ltEntregables);
  try
    Assert.IsTrue(TFile.Exists(Dentro), 'en la casa se coloca');
  finally
    TFile.Delete(Dentro);
  end;
  Fuera := ExtractFilePath(ParamStr(0)) + 'fuera-de-la-casa-dunit\x.png';
  Motivo := '';
  try
    ColocaContenido(Fuera, PngDe(4, 4), ltEntregables);
  except
    on E: Exception do
      Motivo := E.Message;
  end;
  Assert.IsTrue(HasMsg(Motivo, SR_GUARD_FUERA_DE_LUGARES_FMT), 'fuera de la casa: ' + Motivo);
  Assert.IsFalse(TDirectory.Exists(ExtractFileDir(Fuera)), 'y sin crear su carpeta');
end;

procedure TImageTests.CapturaSinSalidaSeConsumeYLoDice;
var
  F: string;
  Ret: TJSONObject;
begin
  // 2ai de la 1.18.2: sin la ruta /files (stdio; el ejecutor de pruebas no la
  // sirve) una captura NUESTRA con inline=false no tiene por donde salir. Las
  // que se piden asi se niegan antes de capturar; la que llega a
  // DeliverCapture (la de un gesto, que ya se hizo) se consume - no se queda
  // en nuestra casa sin nadie que la recoja - y se dice (CAPT-011)
  F := AgentTempDir(CAPTURE_SUB_DESKTOP) + '\desktop-dunit-sinsalida.png';
  ColocaContenido(F, PngDe(4, 4), ltEntregables);
  Ret := TJSONObject.Create;
  try
    DeliverCapture('delphi_desktop', F, False, 0, 0, 0, 1, 1, Ret);
    Assert.IsFalse(TFile.Exists(F), 'consumida: no se queda en nuestra casa');
    Assert.IsTrue(Ret.GetValue<Boolean>('consumed', False), 'y la respuesta lo dice (consumed)');
    Assert.IsTrue(HasMsg(Ret.GetValue<string>('downloadNote', ''), SN_CAPTURE_SIN_ENLACE),
      'con CAPT-011: ' + Ret.ToJSON);
    Assert.IsNull(Ret.GetValue('download'), 'sin enlace');
    Assert.IsNull(Ret.GetValue('frame'), 'ni frame: no queda imagen que medir (revisor del 2ai)');
  finally
    Ret.Free;
    if TFile.Exists(F) then
      TFile.Delete(F);
  end;
  // ...y la regla que la niega ANTES de capturar, la misma para las tres tools
  Assert.IsTrue(HasMsg(CapturaSinSalidaDenegada(False, ''), SR_CAPTURE_SIN_SALIDA),
    'inline=false sin out= y sin enlace: CAPT-012');
  Assert.AreEqual('', CapturaSinSalidaDenegada(True, ''), 'en linea sale por la respuesta');
  Assert.AreEqual('', CapturaSinSalidaDenegada(False, 'C:\x\y.png'), 'con out= es un fichero suyo');
end;

const
  // Salidas REALES del nodo Linux (el Zorin, 16-oct-2026), tal como las guardo
  // Hermes: un tap, y el arranque de un status con su uso de consola
  CAPTURA_ZORIN = 'CAPTURE=/home/usuario/PAServer-132/scratch-dir/usuario-zorin/McpDesktopNode/captura.png';
  ARRANQUE_ZORIN =
    '[NODE-026] McpDesktop - Linux desktop control node'#10#10 +
    '[NODE-027] -- 1. system libraries (nothing to install) --'#10 +
    '  [NODE-020] libdbus-1.so.3   open, symbols 6/6'#10 +
    '  [NODE-020] libei.so.1       open, symbols 6/6'#10 +
    '  cgroup: 0::/user.slice/user-1000.slice/user@1000.service/app.slice/paserver-132.service'#10#10 +
    '[NODE-029] -- 2. the screen: scale and screenshot --'#10 +
    '  [NODE-030] The desktop says its scale is 1,25'#10 +
    CAPTURA_ZORIN + #10 +
    '  1 visible windows:'#10 +
    '  [NODE-024] (X11/Xwayland windows: native Wayland windows do not appear in the list)'#10 +
    '  WINDOW 0 0 3440 1390 MiApp'#10#10 +
    '[NODE-032] -- 3. the hands --'#10 +
    '  [NODE-036] ready. logical screen 2752x1152, scale 1,25'#10;
  DESPUES_ZORIN =
    CAPTURA_ZORIN + #10 +
    '  1 visible windows:'#10 +
    '  [NODE-024] (X11/Xwayland windows: native Wayland windows do not appear in the list)'#10 +
    '  WINDOW 0 0 3440 1390 MiApp'#10#10 +
    '[NODE-017] node ready';

procedure TImageTests.GestoBienDejaSoloLaAccion;
var
  Tap, Escrito: string;
begin
  Tap := ARRANQUE_ZORIN + '  [NODE-014] CLICK at pixel (2733,239) of the screenshot'#10 + DESPUES_ZORIN;
  Assert.AreEqual('[NODE-014] CLICK at pixel (2733,239) of the screenshot', SalidaParaElAgente(Tap, True),
    'de un tap que salio queda la accion y nada mas');
  Escrito := '  [NODE-039] WRITTEN "tiquet" at pixel (3104,137)  [keyboard: the desktop''s own (Spanish, ' +
    '159 characters)] (typed; the focus is NOT verified: check it on the screenshot)';
  Assert.AreEqual(Escrito.Trim, SalidaParaElAgente(ARRANQUE_ZORIN + Escrito + #10 + DESPUES_ZORIN, True),
    'el aviso de que el foco no se comprueba va con la accion');
  // una captura que salio no tiene nada que decir: sin nodeOutput
  Assert.AreEqual('', SalidaParaElAgente(ARRANQUE_ZORIN + DESPUES_ZORIN, True));
  // y la salida en CRLF (un nodo Windows) se lee igual
  Assert.AreEqual('[NODE-014] CLICK at pixel (2733,239) of the screenshot',
    SalidaParaElAgente(Tap.Replace(#10, #13#10), True));
end;

procedure TImageTests.GestoConAvisoLoConserva;
var
  R: string;
begin
  // el canal de entrada no llego a estar listo: sale con captura y SIN error
  // (no lleva etiqueta de fallo), y es justo lo que dice que el gesto puede no
  // haberse hecho: se queda
  R := SalidaParaElAgente(ARRANQUE_ZORIN + '  [NODE-035] The channel never became ready: timeout'#10 +
    DESPUES_ZORIN, True);
  Assert.IsTrue(R.Contains('[NODE-035]'), 'el aviso se queda: ' + R);
  Assert.IsFalse(R.Contains('NODE-026') or R.Contains('cgroup') or R.Contains('CAPTURE='), 'el arranque no: ' + R);
end;

procedure TImageTests.StatusYFalloSonDiagnosticoSinProtocoloNiUso;
var
  Status, R: string;
begin
  Status := ARRANQUE_ZORIN +
    '  [NODE-041] usage: <x> <y>   click that pixel of the screenshot'#10 +
    '                  altab     switch window with the keyboard'#10 +
    '                  tecla <n> press a key (evdev: Escape 1, Enter 28)'#10 +
    '                  texto <t> type that text wherever the focus is'#10 +
    '                  escribe <x> <y> <t>  click there AND type: a single trip'#10 +
    '                  ventanas  show ALL the windows (Super key),'#10 +
    '                            for when they cover each other'#10 +
    '  (to give a window the focus, click its title bar)'#10#10 +
    '[NODE-017] node ready';
  R := SalidaParaElAgente(Status, False);
  Assert.IsTrue(R.Contains('[NODE-026]') and R.Contains('cgroup') and R.Contains('[NODE-036]') and
    R.Contains('[NODE-017]'), 'status es el diagnostico: el arranque se queda: ' + R);
  Assert.IsFalse(R.Contains('CAPTURE=') or R.Contains('/home/'), 'nunca la ruta nuestra del destino: ' + R);
  Assert.IsFalse(R.Contains('WINDOW ') or R.Contains('visible windows:'), 'ni el protocolo de ventanas: ' + R);
  Assert.IsFalse(R.Contains('usage') or R.Contains('tecla') or R.Contains('escribe') or R.Contains('title bar'),
    'ni el uso de consola con sus lineas: ' + R);
  // un fallo: va el diagnostico con el motivo del nodo
  R := SalidaParaElAgente('[NODE-026] McpDesktop - Linux desktop control node'#10 +
    '  ' + NODO_NO_PUDE + ' no graphical session open for the operator user'#10 + '[NODE-017] node ready', False);
  Assert.IsTrue(R.Contains(NODO_NO_PUDE) and R.Contains('[NODE-026]'), 'el fallo lleva su motivo: ' + R);
end;

procedure TImageTests.NodoWindowsGestoBienDejaSoloLaAccion;
var
  Salida, Clic: string;
begin
  // el arranque del nodo Windows compuesto con SU catalogo: si el nodo cambia
  // un texto, esta prueba lo sigue
  Clic := Format(Mld.Textos.SK_NODE_CLIC_EN_PIXEL_FMT, [10, 20]);
  Salida := Mld.Textos.SN_NODE_CONTROL_ESCRITORIO_WINDOWS + #13#10 +
    'Windows 11 (Version 24H2, OS Build 26100.4351, 64-bit Edition)'#13#10 +
    Format(Mld.Textos.SN_NODE_ESCRITORIO_PIXELES_ESCALA_FMT, [1920, 1080, '1.00']) + #13#10 +
    Format(Mld.Textos.SF_NODE_ESTADO_FMT, ['active']) + #13#10 +
    Clic + #13#10 +
    'CAPTURE=C:\Users\op\PAServer\scratch-dir\op-win\McpDesktopNode\captura.png'#13#10 +
    '  1 visible windows:'#13#10 +
    '  WINDOW 0 0 800 600 Proyecto1'#13#10 +
    Mld.Textos.SN_NODE_NODO_LISTO;
  Assert.AreEqual(Clic.Trim, SalidaParaElAgente(Salida, True), 'Windows: la accion y nada mas');
end;

procedure TImageTests.EnLineaLoQueCabeSaleTalCual;
var
  Ent, Sal: TArray<Byte>;
  Mime: string;
begin
  Ent := PngDe(500, 40);
  Assert.AreEqual('', CabeEnLineaBytes(Ent, INLINE_MAX_BYTES, Sal, Mime));
  Assert.AreEqual('image/png', Mime);
  Assert.IsTrue(Iguales(Sal, Ent), 'lo que cabe sale tal cual, sin perder nada');
end;

procedure TImageTests.EnLineaLoQueNoCabePasaAJpegDelMismoTamano;
var
  Ent, Sal: TArray<Byte>;
  Mime: string;
  W, H: Integer;
begin
  Ent := PngRuidoso(400, 300);
  // la premisa, medida: si el PNG cupiera, esto pasaria sin probar nada
  Assert.IsTrue(Length(Ent) > 60000, 'el PNG de prueba tiene que pasarse del tope: ' + IntToStr(Length(Ent)));
  Assert.AreEqual('', CabeEnLineaBytes(Ent, 60000, Sal, Mime));
  Assert.AreEqual('image/jpeg', Mime);
  Assert.IsTrue((Length(Sal) > 0) and (Length(Sal) <= 60000), 'cabe: ' + IntToStr(Length(Sal)));
  TamanoJpeg(Sal, W, H);
  Assert.AreEqual(400, W, 'el MISMO ancho: el frame no cambia');
  Assert.AreEqual(300, H, 'el MISMO alto');
end;

procedure TImageTests.EnLineaLoQueNiAsiCabeLoDice;
var
  Sal: TArray<Byte>;
  Mime: string;
begin
  Assert.IsTrue(HasMsg(CabeEnLineaBytes(PngRuidoso(400, 300), 100, Sal, Mime), SN_CAPT_NO_CABE_EN_LINEA_FMT),
    'ni en JPEG cabe: lo dice (CAPT-014)');
  Assert.AreEqual(0, Integer(Length(Sal)), 'y no entrega nada a medias');
end;

procedure TImageTests.EntregaEnLineaGrandeCabeConElMismoFrame;
var
  F: string;
  Png, Dec: TArray<Byte>;
  Ret: TJSONObject;
  Arr: TJSONArray;
  W, H, X, Y: Integer;
begin
  // el caso del Zorin por la entrega de verdad: una captura nuestra que en PNG
  // no cabe en una respuesta llega en JPEG, del MISMO tamano, con el MISMO
  // frame, y un toque medido sobre ella cae donde caia
  Png := PngRuidoso(1200, 700);
  Assert.IsTrue(Length(Png) > INLINE_MAX_BYTES, 'la premisa: el PNG no cabe: ' + IntToStr(Length(Png)));
  F := AgentTempDir(CAPTURE_SUB_DESKTOP) + '\desktop-dunit-grande.png';
  ColocaContenido(F, Png, ltEntregables);
  ClearAttachedImages;
  Ret := TJSONObject.Create;
  try
    Assert.IsTrue(DeliverCapture('delphi_desktop', F, True, 0, 0, 0, 1, 1, Ret), 'viajo en linea: ' + Ret.ToJSON);
    Assert.AreEqual(1200, Ret.GetValue<Integer>('inlineWidth'));
    Assert.AreEqual(700, Ret.GetValue<Integer>('inlineHeight'));
    Assert.AreEqual('1200x700@1200x700+0+0', Ret.GetValue<string>('frame'), 'el frame de siempre');
    Assert.AreEqual('', FramePoint(Ret.GetValue<string>('frame'), '600', '350', X, Y));
    Assert.AreEqual(600, X, 'un toque cae donde caia');
    Assert.AreEqual(350, Y);
    Arr := WrapWithAttachedImages('x');
    try
      Assert.IsNotNull(Arr, 'la imagen va adjunta');
      Assert.AreEqual('image/jpeg', (Arr.Items[1] as TJSONObject).GetValue<string>('mimeType'));
      Assert.AreEqual('', Base64ToBytes((Arr.Items[1] as TJSONObject).GetValue<string>('data'), 'data', Dec));
      // lo que viaja cabe: se mide en la imagen adjunta (inlineBytes ya no va, fila 9 de la 1.29.4)
      Assert.IsTrue(Length(Dec) <= INLINE_MAX_BYTES, 'cabe: ' + IntToStr(Length(Dec)));
      TamanoJpeg(Dec, W, H);
      Assert.AreEqual(1200, W);
      Assert.AreEqual(700, H);
    finally
      Arr.Free;
    end;
  finally
    Ret.Free;
    ClearAttachedImages;
    if TFile.Exists(F) then
      TFile.Delete(F);
  end;
end;

{ V106 de la 1.23.1: UN lector de las lineas del nodo (cada uno la leia a su
  manera), y la cabecera de las ventanas por su forma: una ventana cuyo titulo
  lleve la marca no abre la lista (Mcp.Tools.Desktop la buscaba con Contains) }
procedure TImageTests.LasLineasDelNodoTienenUnLector;
var
  V: string;
begin
  Assert.IsTrue(LineaDelNodo('  ' + NODO_CODIGO_WIN + '5 ', NODO_CODIGO_WIN, V), 'con su sangria');
  Assert.AreEqual('5', V);
  Assert.IsTrue(LineaDelNodo(NODO_CAPTURA + 'C:\x\captura.png'#13, NODO_CAPTURA, V));
  Assert.AreEqual('C:\x\captura.png', V, 'sin el CR');
  Assert.IsFalse(LineaDelNodo('  otra cosa', NODO_NO_PUDE, V));
  Assert.AreEqual('', V, 'sin marca, sin valor');
  Assert.IsTrue(EsCabeceraDeVentanas('  3 ' + NODO_VENTANAS));
  Assert.IsFalse(EsCabeceraDeVentanas('  ' + NODO_VENTANA + '0 0 10 10 Lista de ' + NODO_VENTANAS),
    'una ventana con la marca en su titulo no abre la lista');
end;

procedure TImageTests.NodoLinuxCgroupEsDelArranque;
var
  Cgroup, Tap, R: string;
begin
  // el cgroup del nodo Linux como lo dice HOY (B2 de la 1.31): con la etiqueta de su
  // catalogo, y no sin ninguna. Es del arranque (NODO_RUTINA): de un gesto que salio no
  // llega al agente; en un status o un fallo, que son el diagnostico, si
  Cgroup := Format(Mld.Textos.SN_NODE_CGROUP_FMT,
    ['0::/user.slice/user-1000.slice/user@1000.service/app.slice/paserver-132.service']);
  Tap := '[NODE-026] McpDesktop - Linux desktop control node'#10 + Cgroup + #10 +
    '  [NODE-014] CLICK at pixel (10,20) of the screenshot'#10 + '[NODE-017] node ready';
  Assert.AreEqual('[NODE-014] CLICK at pixel (10,20) of the screenshot', SalidaParaElAgente(Tap, True),
    'de un gesto que salio, el cgroup no llega al agente');
  R := SalidaParaElAgente(Tap, False);
  Assert.IsTrue(R.Contains(Cgroup.Trim), 'en un status o un fallo es diagnostico, con su etiqueta: ' + R);
end;

procedure TImageTests.FrameRegionConvierteLasDosEsquinas;
var
  X, Y, W, H: Integer;
begin
  // sin frame, la region tal cual (los pixeles de siempre)
  X := 10; Y := 20; W := 30; H := 40;
  Assert.AreEqual('', FrameRegion('', X, Y, W, H));
  Assert.AreEqual(10, X); Assert.AreEqual(20, Y); Assert.AreEqual(30, W); Assert.AreEqual(40, H);
  // escritorio de 3440 servido a 1280: las dos esquinas, como FramePoint convierte un punto
  X := 640; Y := 268; W := 128; H := 53;
  Assert.AreEqual('', FrameRegion('1280x536@3440x1440+0+0', X, Y, W, H));
  Assert.AreEqual(1720, X); Assert.AreEqual(720, Y); Assert.AreEqual(344, W); Assert.AreEqual(142, H);
  // recorte de 400x300 en (1000,200) sin escalar: se suma el origen
  X := 10; Y := 20; W := 50; H := 60;
  Assert.AreEqual('', FrameRegion('400x300@400x300+1000+200', X, Y, W, H));
  Assert.AreEqual(1010, X); Assert.AreEqual(220, Y); Assert.AreEqual(50, W); Assert.AreEqual(60, H);
  // Android: PNG de 1080x2400 y pantalla en vigor 720x1600 -> pixeles de la PANTALLA
  X := 540; Y := 1200; W := 108; H := 240;
  Assert.AreEqual('', FrameRegion('1080x2400@720x1600+0+0', X, Y, W, H));
  Assert.AreEqual(360, X); Assert.AreEqual(800, Y); Assert.AreEqual(72, W); Assert.AreEqual(160, H);
  // la imagen entera es la region entera del espacio que cubre
  X := 0; Y := 0; W := 1280; H := 536;
  Assert.AreEqual('', FrameRegion('1280x536@3440x1440+0+0', X, Y, W, H));
  Assert.AreEqual(0, X); Assert.AreEqual(0, Y); Assert.AreEqual(3440, W); Assert.AreEqual(1440, H);
end;

procedure TImageTests.FrameRegionRechazaLaQueNoCabe;
var
  X, Y, W, H: Integer;
begin
  // se sale de la imagen del frame (1200+100 > 1280): una region en pixeles del escritorio,
  // como hasta la 1.32, no se recorta como si fuera de la imagen
  X := 1200; Y := 10; W := 100; H := 10;
  Assert.IsTrue(EsRechazo(FrameRegion('1280x536@3440x1440+0+0', X, Y, W, H)), 'region fuera de la imagen');
  Assert.IsTrue(FrameRegion('1280x536@3440x1440+0+0', X, Y, W, H).Contains('CAPT-018'), 'su codigo');
  X := -1; Y := 0; W := 10; H := 10;
  Assert.IsTrue(EsRechazo(FrameRegion('1280x536@3440x1440+0+0', X, Y, W, H)), 'origen negativo');
  // un frame malo, como en FramePoint
  X := 0; Y := 0; W := 10; H := 10;
  Assert.IsTrue(FrameRegion('1280x536', X, Y, W, H).Contains('CAPT-004'), 'frame sin su forma');
end;

// W23 de la 1.35: EL lector de los pixeles de un PNG (Lsp.Png.PixelesDePng), el
// que usa el nodo de Linux para comparar la captura de antes de un gesto con la
// de despues. Lee lo que escribe el escritor del nodo...
procedure TImageTests.PixelesDePngLeeLoQueEscribeElNodo;
var
  Pix: TArray<Byte>;
  F: string;
  P: TPixelesPng;
begin
  // 3 x 2 en BGRA, el DIB del nodo: azul en (0,0) y rojo en (2,1)
  SetLength(Pix, 3 * 2 * 4);
  FillChar(Pix[0], Length(Pix), 0);
  Pix[0] := 255;
  Pix[(1 * 3 + 2) * 4 + 2] := 255;
  F := TPath.Combine(ExtractFilePath(ParamStr(0)), 'nodo-pixeles-prueba.png');
  try
    Assert.IsTrue(GuardarPNG(F, @Pix[0], 3, 2, 3 * 4, 32), 'el escritor del nodo');
    Assert.IsTrue(PixelesDePng(TFile.ReadAllBytes(F), P), 'el lector de pixeles lo lee');
    Assert.AreEqual(3, P.Ancho);
    Assert.AreEqual(2, P.Alto);
    Assert.AreEqual(3, P.BytesPorPixel, 'RGB');
    Assert.AreEqual(3, P.Canales);
    Assert.AreEqual(3 * 2 * 3, Integer(Length(P.Datos)));
    Assert.AreEqual(0, Integer(P.Datos[0]), 'azul en (0,0): R');
    Assert.AreEqual(255, Integer(P.Datos[2]), 'azul en (0,0): B');
    Assert.AreEqual(255, Integer(P.Datos[(1 * 3 + 2) * 3]), 'rojo en (2,1): R');
    Assert.AreEqual(0, Integer(P.Datos[(1 * 3 + 2) * 3 + 2]), 'rojo en (2,1): B');
  finally
    System.SysUtils.DeleteFile(F);
  end;
end;

// ...y lo mismo que el JUEZ, el lector de PNG de la VCL, en una imagen que su
// escritor guarda con todos los filtros del formato (los elige por fila), en RGB y
// en RGBA. Los filtros que de verdad salieron se miden en los datos, no se suponen
procedure TImageTests.PixelesDePngComoElJuezDeLaVcl;
const
  W = 48;
  H = 40;

  // los filtros de las filas de un PNG: el primer byte de cada una, descomprimido
  function FiltrosUsados(const ABytes: TArray<Byte>; ALinea: Integer): string;
  var
    Trozos: TArray<TTrozoPng>;
    Comp, Crudo: TArray<Byte>;
    Vistos: array[0..4] of Boolean;
  begin
    Result := '';
    Assert.IsTrue(TrozosPng(ABytes, Trozos));
    Comp := nil;
    for var T in Trozos do
      if T.Tipo = TROZO_IDAT then
        Comp := Comp + Copy(ABytes, T.Desde, T.Largo);
    ZDecompress(Comp, Crudo);
    FillChar(Vistos, SizeOf(Vistos), 0);
    for var F := 0 to H - 1 do
      if Crudo[F * (ALinea + 1)] <= 4 then
        Vistos[Crudo[F * (ALinea + 1)]] := True;
    for var K := 0 to 4 do
      if Vistos[K] then
        Result := Result + IntToStr(K);
  end;

var
  Png: TPngImage;
  MS: TMemoryStream;
  Bytes: TArray<Byte>;
  P: TPixelesPng;
begin
  // cada filtro, UNO cada vez: con todos, el escritor de la VCL eligio el mismo para
  // todas las filas (medido: solo la media, el 3)
  for var Vez := 0 to 9 do
  begin
    var ConAlfa := Vez >= 5;
    var Filtro := Vez mod 5;
    if ConAlfa then
      Png := TPngImage.CreateBlank(COLOR_RGBALPHA, 8, W, H)
    else
      Png := TPngImage.CreateBlank(COLOR_RGB, 8, W, H);
    MS := TMemoryStream.Create;
    try
      // degradados en las dos direcciones, una diagonal y algo de ruido fijo
      for var Y := 0 to H - 1 do
        for var X := 0 to W - 1 do
        begin
          var R := (X * 5) and $FF;
          var G := (Y * 6) and $FF;
          var B := ((X + Y) * 3 + ((X * 7 + Y * 13) mod 11) * 9) and $FF;
          if (Y mod 7 = 3) then
            R := (X * X + Y) and $FF;
          Png.Pixels[X, Y] := TColor(R or (G shl 8) or (B shl 16));
          if ConAlfa then
            Png.AlphaScanline[Y]^[X] := Byte((X * 4 + Y) and $FF);
        end;
      Png.Filters := [TFilter(Filtro)];
      Png.SaveToStream(MS);
      SetLength(Bytes, MS.Size);
      Move(MS.Memory^, Bytes[0], MS.Size);
      Assert.IsTrue(PixelesDePng(Bytes, P), 'lo lee (alfa: ' + BoolToStr(ConAlfa, True) + ')');
      Assert.AreEqual(W, P.Ancho);
      Assert.AreEqual(H, P.Alto);
      Assert.AreEqual(IfThen(ConAlfa, 4, 3), P.BytesPorPixel);
      Assert.AreEqual(3, P.Canales);
      var Filtros := FiltrosUsados(Bytes, W * P.BytesPorPixel);
      // el filtro pedido salio de verdad en los datos: si no, la prueba no prueba lo
      // que dice (medido, no supuesto)
      Assert.IsTrue(Filtros.Contains(IntToStr(Filtro)), Format('pedido el %d, el juez uso: %s',
        [Filtro, Filtros]));
      for var Y := 0 to H - 1 do
        for var X := 0 to W - 1 do
        begin
          var C := Integer(Png.Pixels[X, Y]);
          var I := (Y * W + X) * P.BytesPorPixel;
          if (P.Datos[I] <> (C and $FF)) or (P.Datos[I + 1] <> ((C shr 8) and $FF)) or
             (P.Datos[I + 2] <> ((C shr 16) and $FF)) then
            Assert.Fail(Format('pixel (%d,%d) distinto del juez (filtros %s, alfa %s)',
              [X, Y, Filtros, BoolToStr(ConAlfa, True)]));
          if ConAlfa and (P.Datos[I + 3] <> Png.AlphaScanline[Y]^[X]) then
            Assert.Fail(Format('alfa (%d,%d) distinto del juez', [X, Y]));
        end;
    finally
      MS.Free;
      Png.Free;
    end;
  end;
  // lo que no es un PNG, o uno cortado, no se lee
  Assert.IsFalse(PixelesDePng([1, 2, 3], P), 'no es un PNG');
  Assert.IsFalse(PixelesDePng(Copy(Bytes, 0, Length(Bytes) div 2), P), 'cortado');
end;

// EL comparador de dos capturas: cuantos pixeles cambiaron y el rectangulo que los
// contiene; el alfa no cuenta (un DIB de Windows no lo garantiza)
procedure TImageTests.CambioEntrePixelesDaCuantosYDonde;
const
  W = 10;
  H = 5;
var
  A, B: TArray<Byte>;
  C: TCambioDePixeles;
begin
  SetLength(A, W * H * 4);
  FillChar(A[0], Length(A), 7);
  B := Copy(A);
  C := CambioEntrePixeles(@A[0], @B[0], W, H, W * 4, 4, 3);
  Assert.IsTrue(C.Pixeles = 0, 'iguales: nada');
  Assert.AreEqual(0, C.Ancho + C.Alto + C.X + C.Y, 'sin rectangulo');
  B[(1 * W + 2) * 4 + 0] := 9;  // (2,1), su primer canal
  B[(3 * W + 7) * 4 + 2] := 9;  // (7,3), su tercer canal
  B[(4 * W + 5) * 4 + 3] := 9;  // (5,4), solo su alfa: no cuenta
  C := CambioEntrePixeles(@A[0], @B[0], W, H, W * 4, 4, 3);
  Assert.IsTrue(C.Pixeles = 2, 'dos pixeles, no el del alfa: ' + IntToStr(C.Pixeles));
  Assert.AreEqual(2, C.X);
  Assert.AreEqual(1, C.Y);
  Assert.AreEqual(6, C.Ancho, 'de x=2 a x=7');
  Assert.AreEqual(3, C.Alto, 'de y=1 a y=3: el alfa de y=4 no lo alarga');
end;

// La linea CHANGED= del nodo: su lector es la inversa de su compositor, y lo que no
// es una no se toma por una
procedure TImageTests.LineaDeCambioLectorInversoDelCompositor;
var
  V: string;
  N: Int64;
  X, Y, W, H: Integer;
begin
  Assert.IsTrue(LineaDelNodo(LineaDeCambio(1234, 10, 20, 300, 40) + #13, NODO_CAMBIO, V), 'con su marca');
  Assert.IsTrue(LeeLineaDeCambio(V, N, X, Y, W, H), V);
  Assert.IsTrue(N = 1234, IntToStr(N));
  Assert.AreEqual(10, X); Assert.AreEqual(20, Y); Assert.AreEqual(300, W); Assert.AreEqual(40, H);
  Assert.IsTrue(LineaDelNodo(LineaDeCambio(0, 0, 0, 0, 0), NODO_CAMBIO, V));
  Assert.IsTrue(LeeLineaDeCambio(V, N, X, Y, W, H), 'nada cambio tambien es una');
  Assert.IsTrue(N = 0, IntToStr(N));
  Assert.IsFalse(LeeLineaDeCambio('5 1 2 3', N, X, Y, W, H), 'le falta un numero');
  Assert.IsFalse(LeeLineaDeCambio('-1 0 0 0 0', N, X, Y, W, H), 'negativo');
  Assert.IsFalse(LeeLineaDeCambio('5 1 2 3 x', N, X, Y, W, H), 'no es un numero');
  // ...y no llega al agente en la salida del nodo: va en screenChanged
  Assert.AreEqual('', SalidaParaElAgente(LineaDeCambio(5, 1, 2, 3, 4), False), 'no se le ensena');
end;

procedure TImageTests.ElTrozoQueRecortaElNodo;
const
  // lo pedido y lo que queda en un lienzo de 60 x 40; sin W, no queda nada
  CASOS: array[0..5, 0..7] of Integer = (
    (10, 5, 20, 8, 10, 5, 20, 8),
    (-4, -3, 20, 8, 0, 0, 16, 5),
    (50, 35, 20, 8, 50, 35, 10, 5),
    (50, 35, MaxInt, MaxInt, 50, 35, 10, 5), // X + W desborda
    (60, 0, 5, 5, 0, 0, 0, 0),
    (-20, 0, 20, 5, 0, 0, 0, 0));
var
  Ent, Sal: TArray<Byte>;
  X, Y, W, H, AX, AY, AW, AH: Integer;
  V: string;
begin
  SetLength(Ent, 60 * 40 * 4);
  for var F := 0 to 39 do
    for var C := 0 to 59 do
    begin
      Ent[(F * 60 + C) * 4] := C;
      Ent[(F * 60 + C) * 4 + 1] := F;
    end;
  for var I := 0 to High(CASOS) do
  begin
    X := CASOS[I, 0];
    Y := CASOS[I, 1];
    W := CASOS[I, 2];
    H := CASOS[I, 3];
    Assert.AreEqual(CASOS[I, 6] > 0, AjustaAlLienzo(X, Y, W, H, 60, 40), Format('caso %d: si queda algo', [I]));
    if CASOS[I, 6] = 0 then
      Continue;
    Assert.AreEqual(TrozoEnTexto(CASOS[I, 4], CASOS[I, 5], CASOS[I, 6], CASOS[I, 7]), TrozoEnTexto(X, Y, W, H),
      Format('caso %d', [I]));
    Sal := RecortaPixeles(Ent, 60, X, Y, W, H);
    Assert.AreEqual(W * H * 4, Integer(Length(Sal)));
    for var F := 0 to H - 1 do
      for var C := 0 to W - 1 do
        if (Sal[(F * W + C) * 4] <> X + C) or (Sal[(F * W + C) * 4 + 1] <> Y + F) then
          Assert.Fail(Format('caso %d: el pixel %d,%d es el %d,%d', [I, C, F, Sal[(F * W + C) * 4], Sal[(F * W + C) * 4 + 1]]));
  end;
  // y su linea: el lector, inverso del compositor, y no se le ensena al agente
  Assert.IsTrue(LineaDelNodo(LineaDeTrozo(3, 0, 20, 8) + #13, NODO_TROZO, V) and LeeTrozo(V, AX, AY, AW, AH), V);
  Assert.AreEqual('3 0 20 8', TrozoEnTexto(AX, AY, AW, AH));
  Assert.IsFalse(LeeTrozo('3 0 20', AX, AY, AW, AH), 'le falta un numero');
  Assert.IsFalse(LeeTrozo('3 0 0 8', AX, AY, AW, AH), 'sin ancho no hay trozo');
  Assert.IsFalse(LeeTrozo('-3 0 20 8', AX, AY, AW, AH), 'negativo: lo ajusta el servidor');
  Assert.AreEqual('', SalidaParaElAgente(LineaDeTrozo(3, 0, 20, 8), False), 'no se le ensena');
end;

procedure TImageTests.LoQueCambiaFueraDelTrozo;
var
  Antes, Despues: TArray<Byte>;
  X, Y, W, H, Ancho: Integer;

  procedure Pinta(AX, AY, AW, AH: Integer);
  begin
    Despues := Copy(Antes);
    for var F := AY to AY + AH - 1 do
      for var C := AX to AX + AW - 1 do
        Despues[(F * 400 + C) * 4] := 255;
  end;

begin
  // un escritorio de 400 x 300 (una de cada 2000 partes son 60 pixeles) y el trozo 100,50 200x100
  SetLength(Antes, 400 * 300 * 4);
  Pinta(150, 80, 50, 50);
  Assert.IsFalse(CambiaFuera(Antes, Despues, 400, 300, 100, 50, 200, 100), 'todo dentro');
  Pinta(0, 0, 0, 0);
  Assert.IsFalse(CambiaFuera(Antes, Despues, 400, 300, 100, 50, 200, 100), 'nada');
  Pinta(390, 290, 10, 6);
  Assert.IsFalse(CambiaFuera(Antes, Despues, 400, 300, 100, 50, 200, 100), 'el reloj: 60 justos');
  Pinta(390, 280, 10, 7);
  Assert.IsTrue(CambiaFuera(Antes, Despues, 400, 300, 100, 50, 200, 100), 'algo mas que el reloj');
  Pinta(250, 100, 100, 100);
  Assert.IsTrue(CambiaFuera(Antes, Despues, 400, 300, 100, 50, 200, 100), 'un dialogo que asoma');
  Assert.IsFalse(CambiaFuera(Antes, Despues, 400, 300, 0, 0, 400, 300), 'fuera del escritorio entero no hay nada');
  // y el trozo, el del frame de una ventana o una region; el de la pantalla entera no lo es
  Assert.IsTrue(TrozoDelFrame('900x537@1250x746+10+20/3440x1440', X, Y, W, H, Ancho));
  Assert.AreEqual(900, Ancho);
  Assert.AreEqual('10 20 1250 746', TrozoEnTexto(X, Y, W, H));
  Assert.IsFalse(TrozoDelFrame('1280x536@3440x1440+0+0/3440x1440', X, Y, W, H, Ancho), 'entera');
  Assert.IsFalse(TrozoDelFrame('1280x800@2000x1200+0+0', X, Y, W, H, Ancho), 'sin el escritorio (Android, el disenador)');
  Assert.IsFalse(TrozoDelFrame('una cosa', X, Y, W, H, Ancho), 'no es un frame');
end;

procedure TImageTests.ElAnchoQueCabe;
const
  TOPE = 1024 * 768;
begin
  Assert.AreEqual(1280, AnchoQueCabe(3440, 1440, 1280, TOPE), 'una pantalla ancha: manda el ancho');
  Assert.AreEqual(1088, AnchoQueCabe(1350, 896, 1280, TOPE), 'una ventana casi cuadrada: la superficie');
  Assert.AreEqual(700, AnchoQueCabe(700, 546, 1280, TOPE), 'la que cabe, la suya');
  Assert.AreEqual(1280, AnchoQueCabe(1350, 896, 1280, 0), 'sin tope de superficie');
  Assert.AreEqual(1350, AnchoQueCabe(1350, 896, 0, 0), 'sin ninguno');
  Assert.AreEqual(1, AnchoQueCabe(2, 9000000, 0, TOPE), 'nunca nada');
  // la que ya se redujo no se reduce otra vez, sea cual sea su forma
  for var W := 300 to 3900 do
    if W mod 37 = 0 then
      for var H := 200 to 2400 do
        if H mod 53 = 0 then
        begin
          var A := AnchoQueCabe(W, H, 1280, TOPE);
          var B := Round(H * (A / W));
          if B < 1 then
            B := 1;
          if AnchoQueCabe(A, B, 1280, TOPE) <> A then
            Assert.Fail(Format('%d x %d da %d x %d, y esa se reduciria otra vez a %d', [W, H, A, B,
              AnchoQueCabe(A, B, 1280, TOPE)]));
        end;
end;

initialization
  TDUnitX.RegisterTestFixture(TImageTests);

end.
