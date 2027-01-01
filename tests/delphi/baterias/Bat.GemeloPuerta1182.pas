unit Bat.GemeloPuerta1182;

{ El gemelo designer de una unit, por la puerta (1.18.2, punto 2c).

  Hasta la 1.22 delphi_move y delphi_delete de una unit se llevaban su .dfm/.fmx
  con ella, y la puerta juzgaba solo la UNIT: el gemelo se movia, se copiaba o iba
  a la papelera sin preguntar nada (2c). Desde V19 (1.23) el par no viaja solo:
  se nombra con un comodin (U.*), y CADA entrada que case pasa SU puerta. Comparten
  carpeta, asi que la diferencia esta en lo que la puerta dice de ESE fichero:
  aqui, una entrada de ReadOnlyPaths que lo nombra a el solo.

    G0  control: la puerta niega editar y mover el .dfm de solo lectura
    G1  mover U.* con su .dfm de solo lectura: se niega y todo queda (ni la unit
        movida, ni copia en la papelera, ni la carpeta de destino creada)
    G1c ...y la unit sola SI se mueve (el par no viaja solo): el .dfm se queda y
        la respuesta avisa del par partido (FILE-051)
    G2  borrar D.* con su .dfm de solo lectura: se niega, todo o nada
    G2c ...y la unit sola SI va a la papelera, con el aviso del par
    G3  control: COPIAR C.* si (leer lo de solo lectura es libre), y el original
        intacto
    G4  mover W.* adonde su .dfm caeria en solo lectura: se niega
    G5  COPIAR Z.* adonde su .dfm caeria en solo lectura: se niega
    (los destinos son carpetas que aun no existen: un move que no se hace no las
    crea)

  Y su segundo emisor, una CARPETA entera (2r, revisor del 2c): lo que lleva
  dentro llega al destino sin que nadie pregunte por ello, y la puerta solo
  miraba si el ORIGEN contenia un lugar protegido.

    F1  mover una carpeta adonde algo de dentro caeria en solo lectura: se
        niega (MOVE-020) y nada se mueve
    F2  COPIAR una carpeta igual: se niega y no queda nada
    F2b ...y se niega ANTES de copiar nada (CopiaDenegada): con un fichero del
        origen cogido por otro proceso, el rechazo es MOVE-020 y no el fallo
        de la copia. Sin esa pregunta lo para igual el mudador al final (la
        red: F2 sigue verde), pero despues de copiarlo todo a la bajada
    F3  control: a un destino sin nada protegido dentro, si
    F4  el destino por un junction (J6 -> real6) y la entrada por su ruta real:
        se compara por donde ESTA el destino (RutaDelEnlace), no por su texto

  Y restaurar desde la papelera (1.18.3; la bateria que faltaba): la unit y su
  designer vuelven con delphi_move desde sus copias de __delphi-patch, y el sitio
  de vuelta del designer es de solo lectura.

    R0  control: borrar R.* manda la unit y su .dfm a la papelera
    R1  restaurar los dos adonde el .dfm es de solo lectura: la unit vuelve, el
        .dfm NO se escribe alli (GUARD-012) y su copia sigue en la papelera para
        otro intento

  De tests\python\test_gemelo_puerta_1182.py. }

interface

implementation

uses
  System.SysUtils, Lsp.Papelera, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  PAS = '''
    unit {0};

    interface

    uses
      Vcl.Forms;

    type
      TForm{0} = class(TForm)
      end;

    var
      Form{0}: TForm{0};

    implementation

    {{$R *.dfm}}

    end.

    ''';
  DFM = '''
    object Form{0}: TForm{0}
      Left = 0
      Top = 0
      Caption = 'Form{0}'
      ClientHeight = 100
      ClientWidth = 200
    end

    ''';

type
  TGemeloPuerta1182 = class(TPrueba)
  strict private
    Antes: TJson;
    function Guarda(const Ruta: string; const ElTexto: string): string;
    function BytesDe(const Ruta: string): string;
    function Intacto(const Rutas: TArray<string>): Boolean;
    function EnPapelera(const Nombre: string): TArray<string>;
  public
    procedure Mide; override;
  end;

function TGemeloPuerta1182.Guarda(const Ruta: string; const ElTexto: string): string;
begin
  Escribe(Ruta, Crlf(ElTexto));
  Result := Ruta;
end;

function TGemeloPuerta1182.BytesDe(const Ruta: string): string;
begin
  Exit(Crudo(Ruta));
end;

function TGemeloPuerta1182.Intacto(const Rutas: TArray<string>): Boolean;
begin
  Result := Todos(Rutas, function(const P: string): Boolean
begin
  Result := TFile.Exists(P) and (BytesDe(P) = Antes.Debe(P).Txt);
end);
end;

function TGemeloPuerta1182.EnPapelera(const Nombre: string): TArray<string>;
begin
  Result := LosQue(Debajo(Jaula) + Debajo(Jaula, True), function(const Ruta: string): Boolean
begin
  Result := Ruta.Contains('\' + PAPELERA + '\') and ExtractFileName(Ruta).StartsWith(Nombre, True);
end);
end;

procedure TGemeloPuerta1182.Mide;
begin
  for var D in ['', 'copia', 'otra'] do
    CreaCarpeta(Jaula + '\' + D);
  var UPAS := Guarda(Jaula + '\U.pas', Formato(PAS, ['U']));
  var UDFM := Guarda(Jaula + '\U.dfm', Formato(DFM, ['U']));
  // una unit por comprobacion: un fallo de una no tapa a la siguiente
  var DPAS := Guarda(Jaula + '\D.pas', Formato(PAS, ['D']));
  var DDFM := Guarda(Jaula + '\D.dfm', Formato(DFM, ['D']));
  var CPAS := Guarda(Jaula + '\C.pas', Formato(PAS, ['C']));
  var CDFM := Guarda(Jaula + '\C.dfm', Formato(DFM, ['C']));
  var WPAS := Guarda(Jaula + '\otra\W.pas', Formato(PAS, ['W']));
  var WDFM := Guarda(Jaula + '\otra\W.dfm', Formato(DFM, ['W']));
  var ZPAS := Guarda(Jaula + '\otra\Z.pas', Formato(PAS, ['Z']));
  var ZDFM := Guarda(Jaula + '\otra\Z.dfm', Formato(DFM, ['Z']));
  Antes := DicDe([UPAS, UDFM, DPAS, DDFM, CPAS, CDFM, WPAS, WDFM, ZPAS, ZDFM], function(P: string): string
begin
  Result := BytesDe(P);
end);
  // destinos en carpetas que NO existen: un move que no se hace no las crea
  var Nuevo1 := Jaula + '\nuevo1';
  var Nuevo4 := Jaula + '\nuevo4';
  var Nuevo5 := Jaula + '\nuevo5';
  var Nuevof := Jaula + '\nuevoF';
  var Nuevog := Jaula + '\nuevoG';
  var Nuevok := Jaula + '\nuevoK';
  var Real6 := Jaula + '\real6';
  var J6 := Jaula + '\J6';
  CreaCarpeta(Real6);
  Exige(Junction(J6, Real6), 'no se pudo crear el junction J6');
  // solo lectura: los .dfm de U, D y C, y los .dfm que tendria W en nuevo4\ y nuevo5\ y lo que llegaria con una carpeta (F1,
  // F2) y el sitio de vuelta del designer de R (R1)
  var Solo := string.Join(';', [UDFM, DDFM, CDFM, Nuevo4 + '\W.dfm', Nuevo5 + '\Z.dfm', Nuevof + '\F\U.dfm', Nuevog +
    '\G\U.dfm', Nuevok + '\K\U.dfm', Real6 + '\A\U.dfm', Jaula + '\vuelta\R.dfm']);
  CreaCarpeta(Jaula + '\rest');
  var RPAS := Guarda(Jaula + '\rest\R.pas', Formato(PAS, ['R']));
  var RDFM := Guarda(Jaula + '\rest\R.dfm', Formato(DFM, ['R']));
  var SRC := Jaula + '\src';
  for var N in ['F', 'G', 'H', 'K', 'M'] do
  begin
    CreaCarpeta(SRC + '\' + N);
    Guarda(SRC + '\' + N + '\nota.txt', 'hola ' + N);
    Guarda(SRC + '\' + N + '\U.dfm', Formato(DFM, ['U']));
  end;
  Arranca(['DELPHI_MCP_READONLY_PATHS=' + Solo]);
  var R := Llama('delphi_edit', ['path', UDFM, 'old', '  Caption = ''FormU''', 'new', '  Caption = ''Otro''']);
  var R2 := Llama('delphi_move', ['path', UDFM, 'dest', Nuevo1 + '\U.dfm']);
  // por la regla de SOLO LECTURA (GUARD-012), no por otra (revisor de baterias, 18-oct-2026): si no, G3 deja de probar que
  // leer lo de solo lectura es libre
  Check('G0 control: el .dfm de solo lectura no se edita ni se mueve por si solo', Es(R, SR_READONLY_PATH_FMT) and
    Es(R2, SR_READONLY_PATH_FMT) and Intacto([UDFM]), Dice([Copy(R, 1, 300), Copy(R2, 1, 300)]));
  R := Llama('delphi_move', ['path', Jaula + '\U.*', 'dest', Nuevo1]);
  Check('G1a mover U.* con su .dfm de solo lectura: lo niega la puerta de ESA entrada (GUARD-012)',
    Es(R, SR_READONLY_PATH_FMT) and R.Contains('U.dfm'), Copy(R, 1, 400));
  Check('G1b ...y todo queda: nada movido, nada en la papelera, ninguna carpeta creada', Intacto([UPAS, UDFM]) and
    not Existe(Nuevo1) and (EnPapelera('U.') = nil), Dice([Existe(Nuevo1), Junta(EnPapelera('U.'))]));
  R := Llama('delphi_delete', ['path', Jaula + '\D.*']);
  Check('G2a borrar D.* con su .dfm de solo lectura: lo niega su puerta, antes de tocar nada', Rechazado(R) and
    Es(R, SR_READONLY_PATH_FMT) and R.Contains('D.dfm'), Copy(R, 1, 400));
  Check('G2b ...y todo queda: ni la unit ni su .dfm en la papelera', Intacto([DPAS, DDFM]) and (EnPapelera('D.dfm') = nil) and
    (EnPapelera('D.pas') = nil), Dice([Copy(R, 1, 400), Junta(EnPapelera('D.'))]));
  // que C.dfm ES de solo lectura (si no, el control no mide nada)
  R := Llama('delphi_edit', ['path', CDFM, 'old', '  Caption = ''FormC''', 'new', '  Caption = ''Otro''']);
  Check('G3a control: C.dfm es de solo lectura de verdad (no se edita)', Es(R, SR_READONLY_PATH_FMT), Copy(R, 1, 300));
  var Copia := Jaula + '\copia';
  R := Llama('delphi_move', ['path', Jaula + '\C.*', 'dest', Copia, 'copy', True]);
  Check('G3 control: COPIAR C.* si, la unit y su .dfm (leer lo de solo lectura es libre), y el original intacto',
    not Fallo(R) and TFile.Exists(Copia + '\C.pas') and TFile.Exists(Copia + '\C.dfm') and Intacto([CPAS, CDFM]),
    Copy(R, 1, 400));
  R := Llama('delphi_move', ['path', Jaula + '\otra\W.*', 'dest', Nuevo4]);
  Check('G4a mover W.* adonde su .dfm caeria en solo lectura: lo niega la puerta de ese destino',
    Es(R, SR_READONLY_PATH_FMT) and R.Contains('W.dfm'), Copy(R, 1, 400));
  Check('G4b ...y todo queda: nada movido, nada en la papelera, ninguna carpeta creada', Intacto([WPAS, WDFM]) and
    not Existe(Nuevo4) and (EnPapelera('W.') = nil), Dice([Existe(Nuevo4), Junta(EnPapelera('W.'))]));
  R := Llama('delphi_move', ['path', Jaula + '\otra\Z.*', 'dest', Nuevo5, 'copy', True]);
  // (la decision de la copia lo dice antes que la puerta de escribir: MOVE-020)
  Check('G5a COPIAR Z.* adonde su .dfm caeria en solo lectura: lo niega la decision de la copia (MOVE-020)',
    Abre(R, SR_MUDANZA_DESTINO_PROTEGIDO_FMT) and R.Contains('Z.dfm'), Copy(R, 1, 400));
  Check('G5b ...y no queda ni la copia ni su carpeta, y el original intacto', Intacto([ZPAS, ZDFM]) and not Existe(Nuevo5),
    BoolToStr(Existe(Nuevo5), True));
  // la unit SOLA, nombrada por su nombre: el par no viaja solo (V19)
  R := Llama('delphi_move', ['path', UPAS, 'dest', Nuevo1 + '\V.pas']);
  Check('G1c la unit sola SI se mueve: su .dfm de solo lectura se queda, y FILE-051 avisa del par',
    Abre(R, SK_MOVE_MOVIDO_FMT) and TFile.Exists(Nuevo1 + '\V.pas') and Intacto([UDFM]) and Es(R, SN_FILE_PAR_PARTIDO_FMT),
    Copy(R, 1, 500));
  R := Llama('delphi_delete', ['path', DPAS]);
  Check('G2c ...y borrar la unit sola SI la manda a la papelera: el .dfm se queda, con el aviso',
    Abre(R, SK_FILE_BORRADO_PAPELERA_FMT) and not Existe(DPAS) and Intacto([DDFM]) and Es(R, SN_FILE_PAR_PARTIDO_FMT),
    Copy(R, 1, 500));
  // F (2r) (el estado primero: contra la 1.18.1 la clave nueva no esta en el catalogo)
  R := Llama('delphi_move', ['path', SRC + '\F', 'dest', Nuevof + '\F']);
  Check('F1 mover una CARPETA adonde algo de dentro caeria en solo lectura: se niega y nada se mueve',
    TFile.Exists(SRC + '\F\U.dfm') and not Existe(Nuevof) and (EnPapelera('F-') = nil) and
    Abre(R, SR_MUDANZA_DESTINO_PROTEGIDO_FMT), Copy(R, 1, 400));
  R := Llama('delphi_move', ['path', SRC + '\G', 'dest', Nuevog + '\G', 'copy', True]);
  Check('F2 COPIAR una carpeta adonde algo de dentro caeria en solo lectura: se niega y no queda nada',
    TFile.Exists(SRC + '\G\U.dfm') and not Existe(Nuevog) and Abre(R, SR_MUDANZA_DESTINO_PROTEGIDO_FMT), Copy(R, 1, 400));
  var Preso3 := Cogido(SRC + '\K\nota.txt');
  try
    R := Llama('delphi_move', ['path', SRC + '\K', 'dest', Nuevok + '\K', 'copy', True]);
  finally
    Preso3.Free;
  end;
  Check('F2b ...y ANTES de copiar nada: con un fichero del origen cogido, MOVE-020 y no el fallo de la copia',
    Abre(R, SR_MUDANZA_DESTINO_PROTEGIDO_FMT) and not Existe(Nuevok) and TFile.Exists(SRC + '\K\U.dfm'), Copy(R, 1, 400));
  R := Llama('delphi_move', ['path', SRC + '\H', 'dest', Jaula + '\libre\H']);
  Check('F3 control: a un destino sin nada protegido dentro, la carpeta se mueve con lo suyo', not Fallo(R) and
    TFile.Exists(Jaula + '\libre\H\U.dfm') and not Existe(SRC + '\H'), Copy(R, 1, 400));
  R := Llama('delphi_move', ['path', SRC + '\M', 'dest', J6 + '\A']);
  Check('F4 el destino por un junction, la entrada por su ruta real: se niega y nada se mueve',
    TFile.Exists(SRC + '\M\U.dfm') and not Existe(Real6 + '\A') and Abre(R, SR_MUDANZA_DESTINO_PROTEGIDO_FMT), Copy(R, 1, 400));
  // R (1.18.3)
  R := Llama('delphi_delete', ['path', Jaula + '\rest\R.*']);
  var CpPas := LosQue(EnPapelera('R.pas'), function(const C: string): Boolean
begin
  Result := TFile.Exists(C);
end);
  var CpDfm := LosQue(EnPapelera('R.dfm'), function(const C: string): Boolean
begin
  Result := TFile.Exists(C);
end);
  Check('R0 control: borrar R.* manda la unit y su .dfm a la papelera', not Fallo(R) and (CpPas <> nil) and (CpDfm <> nil) and
    not Existe(RPAS) and not Existe(RDFM), Dice([Copy(R, 1, 300), Junta(CpPas), Junta(CpDfm)]));
  var Vuelta := Jaula + '\vuelta';
  var R1: string;
  if CpPas <> nil then
    R1 := Llama('delphi_move', ['path', CpPas[0], 'dest', Vuelta + '\R.pas'])
  else
    R1 := '';
  if CpDfm <> nil then
    R2 := Llama('delphi_move', ['path', CpDfm[0], 'dest', Vuelta + '\R.dfm'])
  else
    R2 := '';
  Check('R1 restaurar la unit y su .dfm adonde el .dfm es de solo lectura: la unit vuelve, el .dfm no se escribe alli y ' +
      'su copia sigue en la papelera', Abre(R1, SK_MOVE_MOVIDO_FMT) and TFile.Exists(Vuelta + '\R.pas') and
    not Existe(Vuelta + '\R.dfm') and (CpDfm <> nil) and TFile.Exists(CpDfm[0]) and
    Abre(R2, SR_READONLY_PATH_FMT), Dice([Copy(R1, 1, 300), Copy(R2, 1, 300)]));
  Check('el servidor sigue vivo', not Fallo(Llama('delphi_list', ['root', Jaula])));
end;

initialization
  Apunta('gemelo_puerta_1182', 'gemelo por la puerta 1182', TGemeloPuerta1182);

end.
