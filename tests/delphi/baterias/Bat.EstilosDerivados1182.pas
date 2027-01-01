unit Bat.EstilosDerivados1182;

{ Lo que escriben el conversor y brcc32 en delphi_styles build (1.18.2, 2s).

  build convierte cada .style de texto a <n>.bin.style y compila el .rc a .res
  con procesos EXTERNOS. La puerta solo miraba la CARPETA y cada proceso abria
  su fichero de salida el mismo (TFileStream fmCreate, brcc32 -fo): lo que la
  jaula dice de ESE fichero no lo preguntaba nadie. Ahora escriben en un
  temporal del servidor y el derivado lo coloca EL escritor de un producto
  (Lsp.Puertas.ColocaProducto: la puerta en el momento de escribir, la copia
  sellada de lo que habia y el renombre), y antes de lanzar nada se pregunta
  por TODOS los destinos, por los .style que lee el conversor y por el .rc: una
  negativa no deja nada a medias. La carpeta tiene DOS estilos: lo que se
  convertiria antes de la negativa es el otro.

    S1  una entrada de ReadOnlyPaths que nombra Bat.bin.style: GUARD-012 ANTES de
        convertir nada (Otro.bin.style no nace), Bat.bin.style intacto y sin .res
    S2  ...que nombra el .res: GUARD-012 antes de convertir (ningun .bin.style nace)
    S3  el .bin.style es un HARDLINK de un fichero de FUERA de las raices: desde
        la 1.21.1, GUARD-041/042 ANTES de convertir (colocar copia antes lo que
        habia, y copiarlo era leer el de fuera), la victima intacta y sus
        bytes fuera de la papelera; hasta la 1.21.0 se sustituia y la copia
        sellada se los llevaba
    S4  ...y el .res, igual
    S5  un .bin.style con el atributo +R: su negativa (SYS-029), no un error del
        conversor
    S6  lo que habia en un derivado de UN nombre se puede recuperar: la copia
        sellada en la papelera
    S7  nada del proceso se queda: ni temporales en la carpeta de estilos ni la
        carpeta de la llamada en la temporal del servidor
    S8  un .style que es un enlace a uno de FUERA: la puerta de leer antes de que
        el conversor lo lea (sin el privilegio de crear un enlace de fichero, NOTA)
    S9  un .bin.style que es una CARPETA: LSP-016 antes de convertir (salia SYS-028
        tras cinco reintentos, con el otro ya colocado; revisor del 2s)
    S10 un .rc que nombra un fichero de fuera: STYLE-023 antes de convertir (se
        preguntaba despues, con los .bin.style ya colocados; revisor del 2s)
    S11 un servidor MAS HONDO que la jaula y un estilo de nombre largo que su
        destino admite: convierte (la temporal con el nombre del estilo no lo
        cabia, y el error ensenaba la casa por dentro; revisor del 2s)
    S12 un estilo que no convierte: tampoco queda nada en la temporal
    S13 una linea DISCARDABLE a la CASA del servidor: desde el 3c del censo de
        jueces (1.20.2) la ve la SEGUNDA barrera (EL lector del .rc, LeeRc, por
        tokens): STYLE-023 y ningun .res; antes la gramatica no la veia y la
        paraba solo el contenedor (2al)
    S14 ...y una macro #define a la casa del servidor: la lectura no sigue el
        preprocesador, pero lo que nombra una directiva si lo juzga (H1 de la
        1.20.2): STYLE-023 y ningun .res
    H1  un #define a un fichero world-readable del SO (C:/Windows, que el
        AppContainer concede): la segunda barrera lo niega y el .res no lo lleva
    S15 el CONTENEDOR solo (S13/S14/S16 los para ya la barrera): un absoluto a
        un fichero de la PROPIA carpeta de estilos pasa la barrera, y brcc32, que
        solo ve la copia de la etapa, no lo abre
    S16 un '..' que desde la jaula se queda dentro y desde la ETAPA (la copia de
        la carpeta en la casa del servidor) sube - a la casa, y a un fichero
        world-readable del SO (etc\hosts, que el AppContainer concede y entraba:
        medido) -: STYLE-052, todo dentro de la carpeta de estilos (CHAPUZA
        TEMPORAL de la 1.20.2, David 18-oct, hasta el token LPAC de la 1.22)

  De tests\python\test_estilos_derivados_1182.py. }

interface

implementation

uses
  System.SysUtils, System.Math, Lsp.Papelera, Bat.Ide, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  STYLE = '''
    object TStyleContainer
      object TStyleDescription
        StyleName = 'Description'
        Title = 'Derivados'
        Version = '1.0'
      end
      object TLayout
        StyleName = 'cardstyle'
        Size.Width = 100.000000000000000000
        object TRectangle
          StyleName = 'background'
          Fill.Color = xFFFFFFFF
        end
      end
    end

    ''';

type
  TEstilosDerivados1182 = class(TPrueba)
  strict private
    BIN: string;
    OtroBIN: string;
    RES: string;
    STY: string;
    function BytesDe(const P: string): string;
    procedure Limpia;
    function Build(const Srv: TCliente): string;
    function Arranca_(const Solo: string = ''): TCliente;
    function Hardlink(const Enlace: string; const Original: string): Boolean;
    function Papelera_: TArray<string>;
    procedure CarpetaHonda(out ASale1: string; out ASale2: string; out ASale3: string; HondoLeido: Integer);
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TEstilosDerivados1182.Ayudantes: TArray<string>;
begin
  Result := [CONVERSOR];
end;

function TEstilosDerivados1182.BytesDe(const P: string): string;
begin
  if Existe(P) then
    Result := Crudo(P)
  else
    Result := '';
end;

procedure TEstilosDerivados1182.Limpia;
begin
  for var P in [BIN, RES, OtroBIN] do
  begin
    if TFile.Exists(P) then
      TFile.SetAttributes(P, []);
    if EstaElNombre(P) then
      Borra(P);
  end;
end;

function TEstilosDerivados1182.Build(const Srv: TCliente): string;
begin
  Result := Srv.Call('delphi_styles', ['path', STY, 'command', 'build']);
end;

function TEstilosDerivados1182.Arranca_(const Solo: string = ''): TCliente;
begin
  var Env: TArray<string> := ['DELPHI_MCP_ROOTS=' + Jaula];
  if Solo <> '' then
    Env := Env + ['DELPHI_MCP_READONLY_PATHS=' + Solo];
  Result := Arranca(Env);
end;

function TEstilosDerivados1182.Hardlink(const Enlace: string; const Original: string): Boolean;
begin
  try
    EnlaceDuro(Enlace, Original);
    Result := True;
  except
    Result := False;
  end;
end;

function TEstilosDerivados1182.Papelera_: TArray<string>;
begin
  Result := Ordena(Ficheros(STY + '\' + PAPELERA, '*', True));
end;

procedure TEstilosDerivados1182.CarpetaHonda(out ASale1: string; out ASale2: string; out ASale3: string; HondoLeido: Integer);
begin
  var StyLeido := Jaula + '\' + string.Join('\', CadaNumero(0, HondoLeido - 1, function(I: Integer): string
begin
  Result := Format('h%d', [I]);
end) + ['Styles']);
  CreaCarpeta(StyLeido);
  Escribe(StyLeido + '\Bat.style', STYLE);
  ASale1 := StyLeido;
  ASale2 := StyLeido + '\Bat.Estilos.rc';
  ASale3 := StyLeido + '\Bat.Estilos.res';
end;

procedure TEstilosDerivados1182.Mide;
var
  Clave: string;
  LasCopias: TArray<string>;
  Entra: Boolean;
  Fuga: Boolean;
  HayEnlace: Boolean;
  Otros: TArray<string>;
  R: string;
begin
  // FUERA de la raiz
  var Victima := OtraCarpeta('estilos_derivados_1182-victima');
  STY := Jaula + '\Styles';
  CreaCarpeta(STY);
  var Srvdir := ExtractFileDir(Exe);
  var SRC := STY + '\Bat.style';
  BIN := STY + '\Bat.bin.style';
  var RC := STY + '\Bat.Estilos.rc';
  RES := STY + '\Bat.Estilos.res';
  Escribe(SRC, STYLE);
  OtroBIN := STY + '\Otro.bin.style';
  Escribe(STY + '\Otro.style', STYLE);
  Escribe(RC, Crlf('BAT RCDATA "Bat.bin.style"'#10));
  var Viejo := 'NO SOY UN ESTILO: lo que habia';
  // S1/S2: ReadOnlyPaths nombra un derivado
  var Filas1: TArray<TArray<string>> := [
    ['S1', BIN],
    ['S2', RES]];
  for var Fila in Filas1 do
  begin
    Clave := Fila[0];
    var Ro := Fila[1];
    Limpia;
    EscribeCrudo(Ro, Viejo);
    var Srv: TCliente := Arranca_(Ro);
    R := Build(Srv);
    Otros := LosQue([BIN, RES, OtroBIN], function(const P: string): Boolean
begin
  Result := (P <> Ro);
end);
    Check(Format('%s ReadOnlyPaths nombra %s: GUARD-012 antes de convertir, el fichero intacto y nada mas nace',
      [Clave, ExtractFileName(Ro)]), Abre(R, SR_READONLY_PATH_FMT) and (BytesDe(Ro) = Viejo) and
      (LosQue(Otros, function(const P: string): Boolean
begin
  Result := Existe(P);
end) = nil), Dice([Copy(R, 1, 300), (if (BytesDe(Ro) <> '') then Copy(BytesDe(Ro), 1, 20) else ''),
  Junta(LosQue(Otros, function(const P: string): Boolean
begin
  Result := Existe(P);
end))]));
  end;
  // S3/S4: un hardlink a una victima de fuera
  Srv := Arranca_;
  var Filas2: TArray<TArray<string>> := [
    ['S3', BIN],
    ['S4', RES]];
  for var Fila in Filas2 do
  begin
    Clave := Fila[0];
    var Derivado := Fila[1];
    Limpia;
    var VictimaLeido := Victima + '\' + Clave + '.dat';
    EscribeCrudo(VictimaLeido, Viejo);
    if not Hardlink(Derivado, VictimaLeido) then
    begin
      Check(Format('%s el hardlink de la prueba se crea', [Clave]), False);
      Continue;
    end;
    R := Build(Srv);
    Otros := LosQue([BIN, RES, OtroBIN], function(const P: string): Boolean
begin
  Result := (P <> Derivado) and Existe(P);
end);
    Check(Format('%s %s es un hardlink de un fichero de fuera: GUARD-041/042 antes de convertir, la victima intacta y ' +
        'nada nace', [Clave, ExtractFileName(Derivado)]),
      (Abre(R, SR_JAIL_ENLACE_DURO_FMT) or Abre(R, SR_JAIL_ENLACE_DURO_SIN_NOMBRES_FMT)) and
      (BytesDe(VictimaLeido) = Viejo) and (Otros = nil),
      Dice([Copy(R, 1, 300), Copy(BytesDe(VictimaLeido), 1, 20), Junta(Otros)]));
    LasCopias := Ficheros(STY + '\' + PAPELERA, ExtractFileName(Derivado) + '*', True);
    Check(Format('%s los bytes de la victima no entran en la papelera', [Clave]),
      not Alguno(LasCopias, function(const C: string): Boolean
begin
  Result := (BytesDe(C) = Viejo);
end), Junta(LasCopias));
    Borra(Derivado);
    Borra(VictimaLeido);
  end;
  // S6: lo que habia en un derivado de UN nombre, recuperable
  Limpia;
  EscribeCrudo(BIN, Viejo);
  R := Build(Srv);
  LasCopias := Ficheros(STY + '\' + PAPELERA, 'Bat.bin.style*', True);
  Check('S6 lo que habia en Bat.bin.style (un nombre) queda en la papelera, sellado, y el derivado es nuevo',
    TJson.De(R)['ok'].Si and BytesDe(BIN).StartsWith('FMX_STYLE') and Alguno(LasCopias, function(const C: string): Boolean
begin
  Result := (BytesDe(C) = Viejo);
end), Dice([Copy(R, 1, 300), Junta(LasCopias)]));
  // I5 del cierre de la 1.28: un build que da EXACTAMENTE lo que ya hay no reescribe ni sella nada (la regla de EscribeBytes,
  // MismosBytes, ahora tambien en Coloca); sellaba una copia identica de cada derivado en CADA build (medido el 6-nov en el
  // sandbox: mismo SHA-256). ROJA contra 416271b
  var Antes := Papelera_;
  var BinAntes := BytesDe(BIN);
  var Cuando := SelloDe(BIN);
  R := Build(Srv);
  var Nuevos := LosQue(Papelera_, function(const P: string): Boolean
begin
  Result := not MatchStr(P, Antes);
end);
  Check('I5 un build que da lo que ya hay no sella copias en la papelera ni reescribe el derivado', TJson.De(R)['ok'].Si and
    (Nuevos = nil) and (BytesDe(BIN) = BinAntes) and (SelloDe(BIN) = Cuando), Dice([Copy(R, 1, 300), Junta(Nuevos)]));
  // S5: el +R
  Limpia;
  EscribeCrudo(BIN, Viejo);
  SoloLectura(BIN, True);
  try
    R := Build(Srv);
    Check('S5 un .bin.style con +R: SYS-029 antes de convertir (no un error del conversor) y el fichero intacto',
      Abre(R, SR_SOLO_LECTURA_ATRIBUTO_FMT) and (BytesDe(BIN) = Viejo) and not Existe(OtroBIN), Copy(R, 1, 300));
  finally
    SoloLectura(BIN, False);
  end;
  // S9: el destino es una carpeta
  Limpia;
  CreaCarpeta(BIN);
  R := Build(Srv);
  Check('S9 un .bin.style que es una CARPETA: LSP-016 antes de convertir, y el otro no nace',
    Abre(R, SR_LSP_IS_FOLDER_FMT) and TDirectory.Exists(BIN) and not Existe(OtroBIN), Copy(R, 1, 300));
  QuitaCarpeta(BIN);
  // S10: un .rc que nombra un fichero de fuera
  Limpia;
  var FueraRC := Victima + '\secreto.txt';
  EscribeDos(FueraRC, 'secreto');
  Escribe(RC, Crlf(Format('BAT RCDATA "%s"'#10, [FueraRC])));
  R := Build(Srv);
  Check('S10 un .rc que nombra un fichero de fuera: STYLE-023 antes de convertir, y ningun derivado nace',
    Abre(R, SR_STYLES_RC_OUTSIDE_FMT) and (LosQue([BIN, RES, OtroBIN], function(const P: string): Boolean
begin
  Result := Existe(P);
end) = nil), Copy(R, 1, 300));
  Escribe(RC, Crlf('BAT RCDATA "Bat.bin.style"'#10));
  // S13/S14: el .rc que SE SALTA la gramatica (2al): brcc32 en el AppContainer no alcanza lo SENSIBLE. La victima, en la CASA
  // del servidor (SRVDIR, donde vive settings.ini con el token): el contenedor no la lee
  var Secreto := Srvdir + '\secreto_casa.txt';
  EscribeDos(Secreto, 'SECRETO-2AL ' + StringOfChar('x', 40));
  var Filas3: TArray<TArray<string>> := [
    ['S13 una linea DISCARDABLE', Format('X RCDATA DISCARDABLE "%s"', [Secreto])],
    ['S14 una macro #define', Format('#define F "%s"'#10'X RCDATA F', [Secreto])]];
  for var Fila in Filas3 do
  begin
    Clave := Fila[0];
    var Linea := Fila[1];
    Limpia;
    Escribe(RC, Crlf(Linea + #10));
    R := Build(Srv);
    Fuga := Existe(RES) and Crudo(RES).Contains('SECRETO-2AL');
    // S13 (lista con bandera) la para la segunda barrera; S14 (#define) ya no es lista y la para antes el juez de lista blanca
    // (V54): sin fuga en el .res
    Check(Format('%s a la CASA del servidor: negado y el .res NO la lleva', [Clave]),
      (Abre(R, SR_STYLES_RC_OUTSIDE_FMT) or Abre(R, SR_STYLES_RC_NO_LISTA_FMT)) and not Fuga, Dice([Copy(R, 1, 200), Fuga]));
  end;
  Borra(Secreto);
  // H1 (residuo del 2al): un fichero que el SO concede a TODOS LOS PAQUETES DE APLICACIONES (C:\Windows) el AppContainer SI lo
  // lee -> por un #define entraba en el .res. David 18-oct: la segunda barrera mira tambien lo que nombra una directiva
  // (opcion a); lo que componga una macro, el token LPAC (1.21)
  var Publico := GetEnvironmentVariable('WINDIR') + '\System32\drivers\etc\hosts';
  if Existe(Publico) and (Length(Crudo(Publico)) > 40) then
  begin
    var Marca := Crudo(Publico);
    Limpia;
    Escribe(RC, Crlf(Format('#define F "%s"'#10'X RCDATA DISCARDABLE F'#10, [Publico])));
    R := Build(Srv);
    // su contenido REAL en el .res
    Entra := Existe(RES) and Crudo(RES).Contains(Marca);
    Check('H1 un #define a un fichero world-readable del SO (etc\hosts): la segunda barrera lo niega negado y el .res ' +
        'NO lo lleva', (Abre(R, SR_STYLES_RC_OUTSIDE_FMT) or Abre(R, SR_STYLES_RC_NO_LISTA_FMT)) and not Entra,
      Dice([Copy(R, 1, 200), Entra]));
  end
  else
  begin
    // el salto se dice (revisor de baterias de la 1.27)
    Writeln(Format('NOTA H1 no se mide: no hay %s con contenido que reconocer en el .res', [Publico]));
  end;
  // S15: el CONTENEDOR, solo: un absoluto a un fichero de la PROPIA carpeta - la barrera lo deja (esta dentro) y brcc32, que
  // solo ve la copia de la etapa, no abre el real: confinado no llega ni a lo que el agente lee
  Limpia;
  Escribe(RC, Crlf(Format('X RCDATA "%s"'#10, [SRC])));
  R := Build(Srv);
  Check('S15 el contenedor: un absoluto a un fichero de la propia carpeta pasa la barrera y brcc32 confinado no lo abre ' +
      '(solo ve la copia de la etapa)', not Abre(R, SR_STYLES_RC_OUTSIDE_FMT) and
    not Abre(R, SR_STYLES_RC_FUERA_DE_CARPETA_FMT) and TJson.De(R)['ok'].No and R.Contains('annot open'), Copy(R, 1, 300));
  // S16: un '..' que DESDE LA JAULA se queda dentro y desde la ETAPA (la copia de la carpeta en <casa>\<temporal>\styles-rc-X)
  // sube: a la casa, y a un fichero world-readable del SO contando lo hondo que esta la etapa (el contenedor lo concedia y
  // entraba, medido). CHAPUZA TEMPORAL hasta LPAC
  var Honda: string;
  var RCH: string;
  var RESH: string;
  CarpetaHonda(Honda, RCH, RESH, 1);
  EscribeDos(Secreto, 'SECRETO-2AL ' + StringOfChar('x', 40));
  Escribe(RCH, Crlf(Format('X RCDATA "..\..\%s"'#10, [ExtractFileName(Secreto)])));
  R := Llama('delphi_styles', ['path', Honda, 'command', 'build']);
  Fuga := Existe(RESH) and Crudo(RESH).Contains('SECRETO-2AL');
  Check('S16 un .. que desde la etapa sube a la CASA: STYLE-052 (fuera de la carpeta de estilos) y el .res NO la lleva',
    Abre(R, SR_STYLES_RC_FUERA_DE_CARPETA_FMT) and not Fuga, Dice([Copy(R, 1, 300), Fuga]));
  Borra(Secreto);
  // <SRVDIR>\<temporal>\styles-rc-X
  var Prof := Length(Srvdir.Substring(Length(ExtractFileDrive(Srvdir))).Trim(['\']).Split(['\'])) + 2;
  if Existe(Publico) and (ExtractFileDrive(Srvdir).ToLower = ExtractFileDrive(Publico).ToLower) then
  begin
    CarpetaHonda(Honda, RCH, RESH, Prof);
    Escribe(RCH, Crlf(Format('X RCDATA "%s%s"'#10,
      [DupeString('..\', Prof), Publico.Substring(Length(ExtractFileDrive(Publico))).TrimLeft(['\'])])));
    R := Llama('delphi_styles', ['path', Honda, 'command', 'build']);
    Entra := Existe(RESH) and Crudo(RESH).Contains(Crudo(Publico));
    Check('S16 un .. que desde la etapa llega a un fichero world-readable del SO (etc\hosts): STYLE-052 y el .res NO lo lleva',
      Abre(R, SR_STYLES_RC_FUERA_DE_CARPETA_FMT) and not Entra, Dice([Copy(R, 1, 300), Entra]));
  end
  else
    Writeln(Format('NOTA S16 (hosts) no se mide: la casa del servidor y %s no estan en la misma unidad', [Publico]));
  Escribe(RC, Crlf('BAT RCDATA "Bat.bin.style"'#10));
  Escribe(RC, Crlf('BAT RCDATA "Bat.bin.style"'#10));
  // control y S7
  Limpia;
  R := Build(Srv);
  var J := TJson.De(R);
  Check('S0 el control: build convierte y compila el .rc', J['ok'].Si and BytesDe(BIN).StartsWith('FMX_STYLE') and Existe(RES),
    Copy(R, 1, 300));
  var Restos := LosQue(Nombres(STY), function(const F: string): Boolean
begin
  Result := F.EndsWith(CadenaDelFuente('Server/Lsp.Puertas.pas', 'TEMPORAL_DE_SUSTITUCION_EXT'));
end);
  // la temporal del servidor (la de su exe): ni el derivado ni la carpeta de la llamada
  var Temporal := Entradas(Srvdir + '\' + TEMPORALES, '*');
  Check('S7 nada del proceso se queda: ni temporales en la carpeta ni en la temporal del servidor', (Restos = nil) and
    (LosQue(Temporal, function(const P: string): Boolean
begin
  Result := (P.ToLower.EndsWith('.bin.style') or P.ToLower.EndsWith('.res')) or
    ExtractFileName(P).StartsWith(CadenaDelFuente('Server/Lsp.Casa.pas', 'DESCARGA_PREFIJO'));
end) = nil), Dice([Junta(Restos), Junta(Temporal)]));
  // S8: el .style que se lee, por la puerta de leer
  var Fuera := Victima + '\Fuera.style';
  Escribe(Fuera, STYLE);
  var Enlace_2 := STY + '\Fuera.style';
  try
    Exige(Symlink(Enlace_2, Fuera), 'el enlace simbolico');
    HayEnlace := True;
  except
    HayEnlace := False;
  end;
  if HayEnlace then
  begin
    R := Build(Srv);
    // la de la jaula (un enlace que sale), no cualquier negativa (revisor de baterias de la 1.27)
    Check('S8 un .style enlazado a uno de fuera: la puerta de leer lo niega y su binario no nace',
      (Es(R, SR_JAIL_LINK_FMT) or Es(R, SR_JAIL_FMT)) and not Existe(STY + '\Fuera.bin.style'), Copy(R, 1, 300));
    // el enlace, no lo de detras
    Borra(Enlace_2);
  end
  else
    Writeln('NOTA S8 no se mide: esta cuenta no puede crear un enlace de FICHERO (privilegio o modo desarrollador); lo ' +
        'cierra ReadPathDenied en DerivadosDenegados (Mcp.Tools.Styles)');
  // S12: un estilo que no convierte, y la temporal
  var Rotos := Jaula + '\Rotos';
  CreaCarpeta(Rotos);
  Escribe(Rotos + '\Roto.style', Crlf('object TStyleContainer'#10'  esto no'#10));
  R := Llama('delphi_styles', ['path', Rotos, 'command', 'build']);
  Temporal := Entradas(Srvdir + '\' + TEMPORALES, '*');
  Check('S12 un estilo que no convierte es un fallo, y en la temporal del servidor no queda la carpeta de la llamada',
    TJson.De(R)['ok'].No and (LosQue(Temporal, function(const P: string): Boolean
begin
  Result := ExtractFileName(P).StartsWith(CadenaDelFuente('Server/Lsp.Casa.pas', 'DESCARGA_PREFIJO'));
end) = nil), Dice([Copy(R, 1, 300), Junta(Temporal)]));
  // S11: el servidor mas hondo que la jaula
  var Largos := Jaula + '\Largos';
  CreaCarpeta(Largos);
  // el destino, en el limite que admite el escritor atomico (232); la temporal con el nombre del estilo pasaria de 259 con el
  // servidor 40 mas hondo que la carpeta (medido en la forma LARGA, como lo mide el escritor: %TEMP% llega en 8.3)
  var Tronco := StringOfChar('e', ((232 - Length(Larga(Largos))) - 1) - Length('.bin.style'));
  Escribe(Largos + '\' + Tronco + '.style', STYLE);
  var Hondo := Base + '\srvhondo';
  Hondo := Hondo + '\' + StringOfChar('h', Max(1,
    (((Length(Larga(Largos)) + 40) - Length(Larga(Base))) - Length('srvhondo')) - 2));
  Arranca([], 120, '', CopiaExe(Hondo, [CONVERSOR]));
  R := Llama('delphi_styles', ['path', Largos, 'command', 'build']);
  Check('S11 un servidor mas hondo que la jaula y un nombre largo que su destino admite: convierte, sin la casa en la ' +
      'respuesta', TJson.De(R)['ok'].Si and not R.Contains('<server') and TFile.Exists(Largos + '\' + Tronco + '.bin.style'),
    Dice([Length(Hondo), Copy(R, 1, 400)]));
  Limpia;
end;

initialization
  Apunta('estilos_derivados_1182', 'derivados de delphi_styles build 1182', TEstilosDerivados1182);

end.
