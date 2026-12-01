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

{ Los pixeles llegan en orden BGR (un DIB de Windows, [Mld.Win]); en el PNG
  van en RGB.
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

{ ------------------------------------------------------- PNG desde pixeles }
function GuardarPNG(const ARuta: string; ADatos: PByte;
  AAncho, AAlto, ABytesPorLinea, ABpp: Integer): Boolean;
var
  Fila, Col, Destino: Integer;
  Crudo, Comprimido, Png: TBytes;
  Origen: PByte;
  MS: TMemoryStream;
  Z: TZCompressionStream;
  Fich: TFileStream;
begin
  Result := False;
  if (ADatos = nil) or (AAncho <= 0) or (AAlto <= 0) then
    Exit;
  if (ABpp <> 32) and (ABpp <> 24) then
    Exit;

  { Lineas sin filtrar: un byte de filtro (0) y despues RGB. En memoria los
    canales llegan en orden BGR (little-endian), asi que se reordenan. }
  SetLength(Crudo, AAlto * (1 + AAncho * 3));
  Destino := 0;
  for Fila := 0 to AAlto - 1 do
  begin
    Crudo[Destino] := 0;
    Inc(Destino);
    Origen := ADatos + NativeInt(Fila) * ABytesPorLinea;
    for Col := 0 to AAncho - 1 do
    begin
      Crudo[Destino] := PByte(Origen + 2)^;      // R
      Crudo[Destino + 1] := PByte(Origen + 1)^;  // G
      Crudo[Destino + 2] := PByte(Origen)^;      // B
      Inc(Destino, 3);
      Inc(Origen, ABpp div 8);
    end;
  end;

  MS := TMemoryStream.Create;
  try
    Z := TZCompressionStream.Create(clDefault, MS);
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
