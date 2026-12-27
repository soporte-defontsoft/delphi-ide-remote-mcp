unit Mld.Captura;

{ El escritor de PNG del nodo, sin ImageMagick ni ninguna herramienta externa.

  El PNG se escribe a mano (firma + IHDR + IDAT + IEND) porque es un formato
  sencillo y la RTL ya trae el deflate que necesita (System.ZLib). Asi el
  binario sigue sin depender de nada instalado en la maquina destino. La
  firma y los datos del IHDR son los de Lsp.Png, los mismos que lee el
  servidor (11-oct-2026: se componian aqui a mano). Y los trozos tambien
  (1.29.4): TrozoPng, con el CRC32 de zlib - aqui habia una tabla propia - y los
  datos en IDAT de 65.535 bytes o menos (IdatsDe), los que el lector de la VCL
  del servidor lee bien: con uno solo, de mas, rechazaba capturas buenas.

  Aqui vivia tambien TCamara, la captura por XGetImage de una ventana de X11:
  nadie la llamaba desde que la captura de Linux va por el portal del
  escritorio, y se retiro el 28-sep-2026 con lo que solo ella usaba. }

interface

{ Los pixeles llegan en orden BGR (un DIB de Windows, [Mld.Win], o un cuadro de
  PipeWire, [Mld.PipeWire]); en el PNG van en RGB.
  ADatos apunta al primer pixel de la primera fila; ABytesPorLinea es el
  salto real entre filas (puede llevar relleno). }
function GuardarPNG(const ARuta: string; ADatos: PByte;
  AAncho, AAlto, ABytesPorLinea, ABpp: Integer): Boolean;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.ZLib,
  Lsp.Png,      // FIRMA_PNG, DatosIhdr, TrozoPng, IdatsDe: EL formato de un PNG
  Mld.Textos;

const
  { el filtro 1 de PNG: cada byte, menos el mismo canal del pixel de la izquierda. Una
    foto pesa un cuarto menos y se comprime en la mitad de tiempo; una pantalla de
    colores lisos, igual que sin filtro (medido el 27-dic-2026 con las dos) }
  FILTRO_IZQUIERDA = 1;
  { desde aqui, comprimir deprisa: una pantalla entera de 3440x1440 con una foto son
    0,3 s contra 0,9, y pesa lo mismo. Las reducidas, mejor pequenas: son milisegundos }
  PIXELES_DE_UNA_GRANDE = 2000000;

{ ------------------------------------------------------- PNG desde pixeles }
function GuardarPNG(const ARuta: string; ADatos: PByte;
  AAncho, AAlto, ABytesPorLinea, ABpp: Integer): Boolean;
var
  Fila, Col, Paso: Integer;
  Crudo, Comprimido, Png: TBytes;
  Origen, Destino: PByte;
  R, G, B, R0, G0, B0: Byte;
  Nivel: TCompressionLevel;
  MS: TMemoryStream;
  Z: TZCompressionStream;
  Fich: TFileStream;
begin
  Result := False;
  if (ADatos = nil) or (AAncho <= 0) or (AAlto <= 0) then
    Exit;
  if (ABpp <> 32) and (ABpp <> 24) then
    Exit;

  { Cada linea, su byte de filtro y despues RGB. En memoria los canales llegan en
    orden BGR (little-endian), asi que se reordenan. }
  Paso := ABpp div 8;
  SetLength(Crudo, AAlto * (1 + AAncho * 3));
  Destino := @Crudo[0];
  for Fila := 0 to AAlto - 1 do
  begin
    Destino^ := FILTRO_IZQUIERDA;
    Inc(Destino);
    Origen := ADatos + NativeInt(Fila) * ABytesPorLinea;
    R0 := 0;
    G0 := 0;
    B0 := 0;
    for Col := 0 to AAncho - 1 do
    begin
      B := Origen[0];
      G := Origen[1];
      R := Origen[2];
      Destino[0] := Byte(R - R0);
      Destino[1] := Byte(G - G0);
      Destino[2] := Byte(B - B0);
      R0 := R;
      G0 := G;
      B0 := B;
      Inc(Destino, 3);
      Inc(Origen, Paso);
    end;
  end;
  if AAncho * AAlto >= PIXELES_DE_UNA_GRANDE then
    Nivel := clFastest
  else
    Nivel := clDefault;

  MS := TMemoryStream.Create;
  try
    Z := TZCompressionStream.Create(Nivel, MS);
    try
      Z.WriteBuffer(Crudo[0], Length(Crudo));
    finally
      Z.Free;
    end;
    SetLength(Comprimido, MS.Size);
    if MS.Size > 0 then
    begin
      MS.Position := 0;
      MS.ReadBuffer(Comprimido[0], MS.Size);
    end;
  finally
    MS.Free;
  end;

  Fich := TFileStream.Create(ARuta, fmCreate);
  try
    SetLength(Png, Length(FIRMA_PNG));
    Move(FIRMA_PNG[0], Png[0], Length(FIRMA_PNG));
    Png := Png + TrozoPng(TROZO_IHDR, DatosIhdr(AAncho, AAlto)) + IdatsDe(Comprimido) +
      TrozoPng(TROZO_IEND, nil);
    Fich.WriteBuffer(Png[0], Length(Png));
  finally
    Fich.Free;
  end;
  Result := True;
end;

end.
