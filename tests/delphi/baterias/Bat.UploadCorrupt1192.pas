unit Bat.UploadCorrupt1192;

{ A de la 1.19.2 (Hermes sobre la 1.19.1, informe 115312): una subida cuyo
  sha256 final no casa se apartaba como "<nombre>.corrupt" AL LADO, en la carpeta
  viva, compuesto a mano: se quedaba para siempre (tambien tras volver a subirlo
  bien), salia en delphi_list como un fichero mas y `git add .` se lo llevaba.
  Ahora va a la PAPELERA, sellada en su cajon (corrupt) por el nombrador de las
  copias, como lo que pisa una subida (replaced): recuperable, fuera de los
  listados y de git.

    K1 una subida con el sha mal: UPLOAD-011, "quarantined" en la papelera
       (__delphi-patch, cajon corrupt), nada publicado con su nombre y ningun
       <nombre>.corrupt al lado (ROJO en produccion)
    K2 la copia de la papelera tiene los bytes de la subida mala
    K3 otra subida mala: su copia es otra, la primera sigue
    K4 subida buena despues: verified, publicada, y la carpeta sin .corrupt (ROJO)
    K5 delphi_list de la carpeta: solo el fichero bueno
    K6 (1.22.0) el fichero ENTERO en una llamada con el sha mal, sobre el bueno: UPLOAD-015, no
       se escribe nada (el bueno sigue con su nombre) y no hay copia nueva en ningun cajon. Antes
       se escribia, el bueno iba a la papelera y lo subido se apartaba: el fichero dejaba de
       estar con su nombre (test completo de Hermes; ROJO contra rel1220j)
    K7 (1.22.0) a trozos sobre el bueno con el sha mal: UPLOAD-011 dice como volver al de antes
       (delphi_move de la copia que nombro "backup"), y siguiendo el mensaje vuelve byte a
       byte (ROJO contra rel1220j en el mensaje)

  Las subidas malas de K1-K3 van a TROZOS (mc.subida_en_dos): con el fichero entero en una
  llamada, desde la 1.22.0, no se escribe nada y no hay cuarentena que medir.

  De tests\python\test_upload_corrupt_1192.py. }

interface

implementation

uses
  System.SysUtils, Lsp.Papelera, Bat.Ide, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TUploadCorrupt1192 = class(TPrueba)
  strict private
    DIR: string;
    F: string;
    procedure Sube(out ASale1: TJson; out ASale2: string; const Datos: string; const Sha: string);
    procedure Cajones(out ASale1: Integer; out ASale2: Integer);
    function Corruptos: TArray<string>;
  public
    procedure Mide; override;
  end;

{ A trozos (dos llamadas): la respuesta de la ultima. }
procedure TUploadCorrupt1192.Sube(out ASale1: TJson; out ASale2: string; const Datos: string; const Sha: string);
var
  R: string;
begin
  for var A in SubidaEnDos(F, Datos, Sha) do
  begin
    R := Llama('delphi_upload', A);
  end;
  try
    ASale1 := TJson.Cargado(R);
    ASale2 := R;
    Exit;
  except
    ASale1 := TJson.De('{}');
    ASale2 := R;
    Exit;
  end;
end;

{ Las copias de carga.bin en los cajones de lo corrupto y lo sustituido. }
procedure TUploadCorrupt1192.Cajones(out ASale1: Integer; out ASale2: Integer);
begin
  ASale1 := Length(Copias(DIR, 'carga.bin', CAJON_CORRUPTOS));
  ASale2 := Length(Copias(DIR, 'carga.bin', CAJON_SUSTITUIDOS));
end;

{ Lo que hay al lado del fichero con .corrupt en el nombre. }
function TUploadCorrupt1192.Corruptos: TArray<string>;
begin
  Result := LosQue(Nombres(DIR), function(const N: string): Boolean
begin
  Result := N.Contains('.corrupt');
end);
end;

procedure TUploadCorrupt1192.Mide;
begin
  DIR := Jaula + '\datos';
  CreaCarpeta(DIR);
  Arranca;
  F := DIR + '\carga.bin';
  var J: TJson;
  var R: string;
  Sube(J, R, 'MALO-1', StringOfChar('0', 64));
  var Q1 := J['quarantined'].Txt;
  Check('K1 sha mal: UPLOAD-011, a la papelera (cajon corrupt), nada publicado y ningun .corrupt al lado',
    Es(R, SR_UPLOAD_SHA_MISMATCH_FMT) and Q1.Contains(Format('\%s\', [PAPELERA])) and
    Q1.Contains(Format('\%s\', [CAJON_CORRUPTOS])) and not Existe(F) and (Corruptos = nil),
    Dice([Copy(R, 1, 400), Junta(Corruptos)]));
  var LasCopias := Copias(DIR, 'carga.bin', CAJON_CORRUPTOS);
  Check('K2 la copia de la papelera tiene los bytes de la subida mala', Alguno(LasCopias, function(const C: string): Boolean
begin
  Result := (Crudo(C) = 'MALO-1');
end), Junta(LasCopias));
  var Sobra5: TJson;
  var Sobra6: string;
  Sube(Sobra5, Sobra6, 'MALO-2', StringOfChar('0', 64));
  LasCopias := Copias(DIR, 'carga.bin', CAJON_CORRUPTOS);
  var Contenidos := Ordena(Cada(LasCopias, function(C: string): string
begin
  Result := Crudo(C);
end));
  Check('K3 otra subida mala: su copia es otra y la primera sigue', Iguales(Contenidos, ['MALO-1', 'MALO-2']),
    Junta(Contenidos));
  var Bueno := 'BUENO';
  Sube(J, R, Bueno, Sha256De(Bueno));
  Check('K4 subida buena: verified, publicada, y la carpeta sin .corrupt', J['verified'].Si and (Crudo(F) = Bueno) and
    (Corruptos = nil), Dice([Copy(R, 1, 300), Junta(Corruptos)]));
  var LaLista := Llama('delphi_list', ['root', DIR, 'pattern', '*']);
  Check('K5 delphi_list de la carpeta: solo el fichero bueno', LaLista.Contains('carga.bin') and
    not LaLista.Contains('.corrupt') and not LaLista.Contains('MALO'), Copy(LaLista, 1, 300));
  var Antes1, Antes2: Integer;
  Cajones(Antes1, Antes2);
  R := Llama('delphi_upload', ['path', F, 'chunkbase64', DeUtf8(EnBase64('MALO-3')), 'offset', 0, 'sha256',
    StringOfChar('0', 64)]);
  var Ahora1, Ahora2: Integer;
  Cajones(Ahora1, Ahora2);
  Check('K6 entero en una llamada con el sha mal: UPLOAD-015, nada escrito y el bueno sigue con su nombre', Rechazado(R) and
    Es(R, SR_UPLOAD_SHA_ENTERO_MISMATCH_FMT) and (Crudo(F) = Bueno) and (Ahora1 = Antes1) and (Ahora2 = Antes2), Copy(R, 1, 300));
  var Trozos := SubidaEnDos(F, 'MALO-4', StringOfChar('0', 64));
  var J1 := TJson.De(Llama('delphi_upload', Trozos[0]));
  R := Llama('delphi_upload', Trozos[1]);
  var Copia := J1['backup'];
  Check('K7 a trozos sobre el bueno con el sha mal: UPLOAD-011 dice como volver al de antes',
    Es(R, SR_UPLOAD_SHA_MISMATCH_FMT) and R.Contains('delphi_move') and R.Contains('backup') and (Copia.Txt <> '') and
    not Existe(F), Dice([Copy(R, 1, 400), Copia.Txt]));
  R := Llama('delphi_move', ['path', Copia.Copia, 'dest', F]);
  Check('K7 ...y siguiendo el mensaje vuelve byte a byte', Existe(F) and (Crudo(F) = Bueno), Copy(R, 1, 300));
end;

initialization
  Apunta('upload_corrupt_1192', 'upload: la subida mala a la papelera 1.19.2 (A)', TUploadCorrupt1192);

end.
