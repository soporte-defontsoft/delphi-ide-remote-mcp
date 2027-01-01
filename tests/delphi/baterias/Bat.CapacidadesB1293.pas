unit Bat.CapacidadesB1293;

{ Las tres capacidades pequenas del punto B de la 1.29.3, con la demanda medida en el state.db de Hermes desde el
  12-nov (David, 21-nov: "adelante con tus recomendaciones").

  delphi_read cuenta lineas y lee el final. 13 SYS-015 contaban las lineas en vez de dar la ultima (offset+limit, el
  vocabulario de vault_read, 8; maxlines con startline o fromline, 4) y 2 pedian el final de un log (tail=40, readtype=tail).
    L1  fromline + limit: esas lineas (ROJO sin el arreglo: SYS-015)
    L1b limit sin fromline: desde la 1
    L2  offset + limit (alias de vault_read) y startline + maxlines: lo mismo
    L3  limit con toline: READ-012, nada leido
    L4  tail=3: las 3 ultimas (ROJO sin el arreglo)
    L4b tail mayor que el fichero: el fichero entero, sin nota
    L5  tail con fromline: READ-013
    L6  tail=1000 de 1000 lineas: las 400 ultimas (601-1000) y READ-014
    L7  limit enorme: sin desbordar, 400 lineas desde fromline y la nota de siempre (EDIT-064)
    L8  tail de un fichero vacio: la lectura vacia de siempre
    L9  control: fromline/toline, como antes

  delphi_designer tree component= (D29: cuatro veces el 17 y el 18-nov, y DSGN-047 le mandaba a get).
    T1  tree component=Panel1: su subarbol, con el en la raiz (ROJO sin el arreglo: DSGN-047)
    T2  ...con maxdepth=1: los niveles cuentan desde el (childrenCount)
    T3  component que no esta: DSGN-078, la negativa de get y de los que escriben
    T4  control: tree sin component, el form en la raiz
    T5  control: get component= (su buscador ahora es el de tree) da su bloque, y DSGN-078 si no esta
    T6  DSGN-059 manda a component= (el subarbol)

  delphi_build out= (los 10 SYS-015 querian el log ENTERO del build en un .log, como remote-run out=, y 5 iban con
  verbosity=quiet: la respuesta corta y el log en el fichero; la consola en quiet no escribe nada en un build limpio).
    B1  out=<.log> en quiet (la de siempre): el build y logfile/lines/size/logfileNote (BUILD-078); el fichero con
        el log de msbuild (normal), no la consola vacia (ROJO sin el arreglo: SYS-015)
    B1b lines es como delphi_read cuenta el fichero, y tail lo lee
    B1c verbose: el fichero no nombra la casa del servidor (lo que la respuesta tapa con su filtro)
    B1d los dos ficheros, como la respuesta: ninguna letra real (D:, C:), la ruta del proyecto con su unidad virtual
        (medido en vivo el 21-nov-2026: el log decia D: donde la respuesta del mismo build decia srvd:)
    B2  out=<.exe>: BUILD-077 antes de compilar (el binario no se toca)
    B3  out fuera de las raices: negado, nada escrito alli
    B4  out por un junction de la jaula a una victima fuera: negado, la victima intacta
    B5  out sobre un fichero que ya estaba: sustituido
    B6  un build que falla con out=: el fichero con su error, success=false
    B7  control: sin out, ni logfile ni logfileNote

  De tests\python\test_capacidades_b_1293.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.IOUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TCapacidadesB1293 = class(TPrueba)
  strict private
    Rango_2: string;
    function Rango(const T: string): string;
    function Nodo(const T: string): TJson;
    function LosNombres(const N: TJson): TArray<string>;
  public
    procedure Mide; override;
  end;

function TCapacidadesB1293.Rango(const T: string): string;
begin
  var M := TRegEx.Match(IfThen(T <> '', T, ''), Rango_2);
  if M.Success then
    Result := M.Groups[1].Value + ' ' + M.Groups[2].Value + ' ' + M.Groups[3].Value
  else
    Result := '';
end;

function TCapacidadesB1293.Nodo(const T: string): TJson;
begin
  Result := TJson.De(T)['root'];
end;

function TCapacidadesB1293.LosNombres(const N: TJson): TArray<string>;
begin
  Result := N.TextosDe(['children', 'name']);
end;

procedure TCapacidadesB1293.Mide;
begin
  var Fuera := OtraCarpeta('capacidades_b_1293-fuera');
  var Victima := Fuera + '\victima';
  CreaCarpeta(Victima);
  var Diez := Jaula + '\diez.txt';
  Escribe(Diez, string.Join('', CadaNumero(1, 10, function(I: Integer): string
begin
  Result := Format('linea %d'#10, [I]);
end)), Ansi);
  var MIL := Jaula + '\mil.log';
  Escribe(MIL, string.Join('', CadaNumero(1, 1000, function(I: Integer): string
begin
  Result := Format('l%d'#10, [I]);
end)), Ansi);
  var Vacio := Jaula + '\vacio.txt';
  EscribeCrudo(Vacio, '');
  var DFM := Jaula + '\UForm.dfm';
  EscribeDos(DFM, '''
    object Form1: TForm1
      Left = 0
      Top = 0
      Caption = 'Form1'
      ClientHeight = 200
      ClientWidth = 300
      object Panel1: TPanel
        Left = 8
        Top = 8
        Width = 200
        Height = 100
        TabOrder = 0
        object Button1: TButton
          Left = 8
          Top = 8
          Width = 75
          Height = 25
          Caption = 'Button1'
          TabOrder = 0
        end
      end
    end

    ''');
  var Logs := Jaula + '\logs';
  CreaCarpeta(Logs);
  var Enlace := Jaula + '\enlace';
  var HAYEnlace := Junction(Enlace, Victima);
  Rango_2 := 'Lines (\d+)-(\d+) of (\d+)';
  Arranca([], 180);
  // delphi_read: limit y tail
  var R := Llama('delphi_read', ['path', Diez, 'fromline', 3, 'limit', 2]);
  Check('L1 fromline=3 limit=2: las lineas 3-4 (ROJO sin el arreglo)',
    (Rango(R) = '3 4 10'), Copy(R, 1, 300));
  R := Llama('delphi_read', ['path', Diez, 'limit', 4]);
  Check('L1b limit=4 sin fromline: 1-4', (Rango(R) = '1 4 10'), Copy(R, 1, 300));
  R := Llama('delphi_read', ['path', Diez, 'offset', 6, 'limit', 3]);
  var R2 := Llama('delphi_read', ['path', Diez, 'startline', 2, 'maxlines', 5]);
  Check('L2 offset=6 limit=3 (como vault_read) da 6-8, y startline=2 maxlines=5 da 2-6',
    (Rango(R) = '6 8 10') and
    (Rango(R2) = '2 6 10'), Dice([Copy(R, 1, 200), Copy(R2, 1, 200)]));
  R := Llama('delphi_read', ['path', Diez, 'fromline', 2, 'toline', 5, 'limit', 2]);
  Check('L3 limit con toline: READ-012, nada leido', Abre(R, SR_READ_LIMIT_Y_TOLINE) and not R.Contains('linea'),
    Copy(R, 1, 300));
  R := Llama('delphi_read', ['path', Diez, 'tail', 3]);
  Check('L4 tail=3: las 3 ultimas, 8-10 (ROJO sin el arreglo)',
    (Rango(R) = '8 10 10') and R.Contains('linea 10') and not R.Contains('linea 7'),
    Copy(R, 1, 300));
  R := Llama('delphi_read', ['path', Diez, 'tail', 50]);
  Check('L4b tail=50 de un fichero de 10: entero, sin nota de corte',
    (Rango(R) = '1 10 10') and not Es(R, SN_READ_TAIL_CORTADO_FMT), Copy(R, 1, 300));
  R := Llama('delphi_read', ['path', Diez, 'tail', 3, 'fromline', 2]);
  Check('L5 tail con fromline: READ-013', Abre(R, SR_READ_TAIL_SOLO), Copy(R, 1, 300));
  R := Llama('delphi_read', ['path', MIL, 'tail', 1000]);
  Check('L6 tail=1000 de 1000 lineas: las 400 ULTIMAS (601-1000) y READ-014',
    (Rango(R) = '601 1000 1000') and Es(R, SN_READ_TAIL_CORTADO_FMT) and
    R.Contains('|l1000'), Cola(R, 400));
  R := Llama('delphi_read', ['path', MIL, 'fromline', 5, 'limit', 2147483647]);
  Check('L7 limit enorme: sin desbordar, 5-404 y EDIT-064',
    (Rango(R) = '5 404 1000') and Es(R, SN_EDIT_RECORTADO_EN_LINEA_FMT),
    Copy(R, 1, 200) + Cola(R, 300));
  R := Llama('delphi_read', ['path', Vacio, 'tail', 5]);
  Check('L8 tail de un fichero vacio: la lectura vacia de siempre', Es(R, SK_EDIT_LECTURA_VACIO_FMT), Copy(R, 1, 300));
  R := Llama('delphi_read', ['path', Diez, 'fromline', 2, 'toline', 3]);
  Check('L9 control: fromline=2 toline=3, como antes', (Rango(R) = '2 3 10'),
    Copy(R, 1, 300));
  // delphi_designer tree component=
  R := Llama('delphi_designer', ['command', 'tree', 'path', DFM, 'component', 'Panel1']);
  var N := Nodo(R);
  Check('T1 tree component=Panel1: su subarbol, el en la raiz (ROJO sin el arreglo)', (N['name'].Txt = 'Panel1') and
    Iguales(LosNombres(N), ['Button1']), Copy(R, 1, 400));
  R := Llama('delphi_designer', ['command', 'tree', 'path', DFM, 'component', 'Panel1', 'maxdepth', 1]);
  N := Nodo(R);
  Check('T2 ...maxdepth=1 cuenta desde el: Panel1 con childrenCount=1', (N['name'].Txt = 'Panel1') and
    (N['childrenCount'].Num = 1) and not N.Trae('children'), Copy(R, 1, 400));
  R := Llama('delphi_designer', ['command', 'tree', 'path', DFM, 'component', 'NoEsta']);
  Check('T3 component que no esta: DSGN-078', Abre(R, SR_DESIGNER_COMPONENTE_NO_ESTA_FMT), Copy(R, 1, 300));
  R := Llama('delphi_designer', ['command', 'tree', 'path', DFM]);
  N := Nodo(R);
  Check('T4 control: tree sin component, el form en la raiz', (N['name'].Txt = 'Form1') and Iguales(LosNombres(N), ['Panel1']),
    Copy(R, 1, 300));
  R := Llama('delphi_designer', ['command', 'get', 'path', DFM, 'component', 'Panel1']);
  R2 := Llama('delphi_designer', ['command', 'get', 'path', DFM, 'component', 'NoEsta']);
  Check('T5 control: get component=Panel1 da su bloque, y DSGN-078 si no esta', R.Contains('object Panel1: TPanel') and
    R.Contains('Button1') and Abre(R2, SR_DESIGNER_COMPONENTE_NO_ESTA_FMT), Dice([Copy(R, 1, 300), Copy(R2, 1, 200)]));
  R := Llama('delphi_designer', ['command', 'tree', 'path', DFM, 'maxdepth', 1]);
  var Nota := TJson.De(R)['maxDepthNote'];
  Check('T6 DSGN-059 manda al subarbol con component=', Es(Nota.Txt, SN_DESIGNER_TREE_MAXDEPTH_FMT) and
    Nota.Trae(TrozoDeFormato(SN_DESIGNER_TREE_MAXDEPTH_FMT, -1)), Nota.Txt);
  // delphi_build out=
  var PB := Jaula + '\PB';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'PB', 'dir', PB], 120);
  var Dproj := PB + '\PB.dproj';
  var LOG := Logs + '\build.log';
  R := Llama('delphi_build', ['project', Dproj, 'out', LOG], 600);
  var D := TJson.De(R);
  var Txt: string;
  if TFile.Exists(LOG) then
    Txt := TextoUtf8(LOG)
  else
    Txt := '';
  Check('B1 out=<.log>: build bueno, logfile/lines/size y BUILD-078; el fichero con lo de msbuild (ROJO sin el arreglo)',
    D['success'].Si and (Larga(RutaReal(D['logfile'].Txt)).ToLower = Larga(LOG).ToLower) and
    (D['size'].Num = Length(Crudo(LOG))) and Es(D['logfileNote'].Txt, SN_BUILD_LOGFILE) and (Length(Lineas(Txt)) > 3) and
    Txt.Contains('PB.dproj'), Dice([Copy(R, 1, 600), Copy(Txt, 1, 300)]));
  R2 := Llama('delphi_read', ['path', LOG, 'tail', 5]);
  var Rg := Rango(R2);
  Check('B1b lines = como delphi_read cuenta el fichero, y tail lo lee', (Rg <> '') and (D['lines'].Txt = Palabras(Rg)[2]) and
    (Palabras(Rg)[1] = Palabras(Rg)[2]), Dice([D['lines'].Txt, Copy(R2, 1, 300)]));
  var Logv := Logs + '\verbose.log';
  R := Llama('delphi_build', ['project', Dproj, 'out', Logv, 'verbosity', 'verbose'], 600);
  var Txtv: string;
  if TFile.Exists(Logv) then
    Txtv := TextoUtf8(Logv)
  else
    Txtv := '';
  var Casas := LosQue([CacheDelServidor + '\DelphiLspMcp', Base + '\srv'], function(const C: string): Boolean
begin
  Result := (C <> '');
end);
  Check('B1c verbose: el fichero entero (mas que la cola) y sin la casa del servidor', (Length(Lineas(Txtv)) > 120) and
    Txtv.ToLower.Contains('dcc64') and not Alguno(Casas, function(const C: string): Boolean
begin
  Result := Txtv.ToLower.Contains(Larga(C).ToLower) or Txtv.ToLower.Contains(C.ToLower);
end) and not Txtv.Contains(CadenaDelFuente('Server/Lsp.BuildRunner.pas', 'BUILD_LOGS_SUB')),
  Dice([Length(Lineas(Txtv)), Junta(LosQue(Casas, function(const C: string): Boolean
begin
  Result := Txtv.ToLower.Contains(C.ToLower);
end))]));
  // lo que tapo el nombrador, para saberlo: '<server' en el fichero es que msbuild nombro la casa
  Writeln('    (B1c: el nombrador de la casa tapo algo: ' + BoolToStr(Txtv.Contains('<server'), True) + ')');
  var Fugas := FugaDeLetra(Txt) + FugaDeLetra(Txtv);
  Check('B1d los ficheros, como la respuesta: ninguna letra real, el proyecto con su unidad virtual (ROJO sin el arreglo)',
    (Fugas = nil) and Txt.ToLower.Contains(Virtual(Larga(Dproj)).ToLower),
    Dice([Junta(Copy(Fugas, 0, 5)), Virtual(Larga(Dproj)), Copy(Txt, 1, 300)]));
  var Exepb := PB + '\Win64\Debug\PB.exe';
  var Antes: string;
  if TFile.Exists(Exepb) then
    Antes := SelloDe(Exepb)
  else
    Antes := '';
  R := Llama('delphi_build', ['project', Dproj, 'out', Logs + '\mal.exe'], 600);
  Check('B2 out=<.exe>: BUILD-077 antes de compilar, el binario sin tocar', Abre(R, SR_BUILD_OUT_LOG) and
    not Existe(Logs + '\mal.exe') and (Antes <> '') and ((if TFile.Exists(Exepb) then SelloDe(Exepb) else '') = Antes),
    Dice([Antes, Copy(R, 1, 300)]));
  R := Llama('delphi_build', ['project', Dproj, 'out', Fuera + '\fuera.log'], 600);
  Check('B3 out fuera de las raices: negado, nada escrito alli', Abre(R, SR_JAIL_FMT) and not Existe(Fuera + '\fuera.log'),
    Copy(R, 1, 300));
  if HAYEnlace then
  begin
    R := Llama('delphi_build', ['project', Dproj, 'out', Enlace + '\por-el-enlace.log'], 600);
    Check('B4 out por un junction a una victima fuera: negado, la victima intacta', Abre(R, SR_JAIL_LINK_FMT) and
      (Nombres(Victima) = nil), Dice([Copy(R, 1, 300), Junta(Nombres(Victima))]));
  end
  else
    Check('B4 out por un junction (no se pudo plantar el junction)', False, 'mklink /J fallo');
  EscribeDos(LOG, 'VIEJO'#10);
  R := Llama('delphi_build', ['project', Dproj, 'out', LOG], 600);
  var Nuevo := TextoUtf8(LOG);
  Check('B5 out sobre un fichero que ya estaba: sustituido', not Nuevo.Contains('VIEJO') and (Length(Nuevo) > 10),
    Copy(Nuevo, 1, 200));
  var DPR := PB + '\PB.dpr';
  var Src := TextoUtf8(DPR);
  Escribe(DPR, Crlf(StringReplace(Src, 'begin', 'begin'#10'  NoExisteNada;', [])));
  var Loge := Logs + '\error.log';
  R := Llama('delphi_build', ['project', Dproj, 'out', Loge], 600);
  D := TJson.De(R);
  var Txte: string;
  if TFile.Exists(Loge) then
    Txte := TextoUtf8(Loge)
  else
    Txte := '';
  Check('B6 un build que falla con out=: success=false y el fichero con su error', D['success'].No and
    Txte.Contains('NoExisteNada') and D['logfile'].Algo, Dice([Copy(R, 1, 300), Cola(Txte, 300)]));
  Escribe(DPR, Crlf(Src));
  R := Llama('delphi_build', ['project', Dproj], 600);
  D := TJson.De(R);
  Check('B7 control: sin out, ni logfile ni logfileNote', D['success'].Si and not D.Trae('logfile') and
    not D.Trae('logfileNote'), Copy(R, 1, 300));
end;

initialization
  Apunta('capacidades_b_1293', 'capacidades del punto B de la 1.29.3 (read limit/tail, tree component=, build out=)',
    TCapacidadesB1293);

end.
