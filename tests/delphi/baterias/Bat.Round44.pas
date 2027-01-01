unit Bat.Round44;

{ E2E battery: __delphi-temp, y nada en el %TEMP% de la maquina.

  El servidor escribia sus temporales en el %TEMP% del PC, a mano y en SIETE
  sitios distintos: fuera de toda jaula, sin recoger y sin un nombre comun.
  Medido el 2026-09-21: 56,4 MB olvidados alli -33 capturas del escritorio del
  operador de dos dias antes y una salida de remoterun de 10,7 MB-, y un
  fichero de 10 bytes que una bateria se dejo suelto acabo siendo el "proyecto"
  de las units de otras tres.

  Decision de David: una carpeta nuestra, __delphi-temp, hermana de
  __delphi-patch, y que se pueda borrar en cualquier momento. Con DOS casas y
  un criterio:

      lo del SERVIDOR     junto al ejecutable   (el agente no lo toca nunca)
      lo ENTREGABLE       dentro del workspace  (el agente se lo baja)

  La segunda no es un capricho: delphi_fetch comprueba la jaula, asi que una
  captura fuera de ella es una captura que no se puede entregar - y la tool lo
  prometia por escrito ("bajatela con delphi_fetch").

  De tests\python\test_round44.py. }

interface

implementation

uses
  System.SysUtils, Lsp.Papelera, Bat.Ide, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  TOK = 'r44';

type
  TRound44 = class(TPrueba)
  strict private
    function Pngs(const D: string): TArray<string>;
    function LaLista(const T: string): TArray<string>;
    function Cajones(const D: TJson): string;
    function FotoDeLasViejas: string;
    function Rastro(const Nombre: string): TArray<string>;
  public
    procedure Mide; override;
  end;

function TRound44.Pngs(const D: string): TArray<string>;
begin
  if not TDirectory.Exists(D) then
    Exit(nil);
  Result := LosQue(Debajo(D), function(const Ruta: string): Boolean
begin
  Result := ExtractFileName(Ruta).ToLower.EndsWith('.png');
end);
end;

{ las rutas de un listado de VERDAD (el JSON de delphi_list) }
function TRound44.LaLista(const T: string): TArray<string>;
begin
  Result := Cada(DeCadaGrupo(TJson.De(T)), function(const F: TJson): string
begin
  Result := F['path'].Txt;
end);
end;

{ la suma de los hidden<Motivo>: tiene que dar el hidden total }
function TRound44.Cajones(const D: TJson): string;
begin
  var Suma := 0;
  for var K in D.Textos do
    if K.StartsWith('hidden') and (K <> 'hidden') and D[K].EsEntero then
      Suma := Suma + D[K].Num;
  Result := Suma.ToString;
end;

function TRound44.FotoDeLasViejas: string;
begin
  Result := '';
  for var N in ['delphi-mcp-desktop', 'delphi-mcp-remoterun'] do
  begin
    var V := TPath.GetTempPath + N;
    Result := Result + N + ': ' + (if TDirectory.Exists(V) then Junta(Nombres(V), MaxInt) else 'no esta') + '; ';
  end;
end;

function TRound44.Rastro(const Nombre: string): TArray<string>;
begin
  Result := LosQue(Debajo(Jaula) + Debajo(Jaula, True), function(const Ruta2: string): Boolean
begin
  Result := ExtractFileName(Ruta2).StartsWith(Nombre);
end);
end;

procedure TRound44.Mide;
var
  Vieja: string;
begin
  var Repo_ := Repo;
  var Exedir := Base + '\srv';
  var NodoSRC := BinarioDelNodo('McpDesktopNode.exe');
  var HAYNodo := TFile.Exists(NodoSRC);
  if HAYNodo then
    NodoJunto(Exedir, ['McpDesktopNode.exe']);
  var TempServidor := Exedir + '\' + TEMPORALES;
  var TempJaula := Jaula + '\' + TEMPORALES;
  // El %TEMP% de la MAQUINA: las carpetas que el servidor usaba antes. Se mira que no vuelva a aparecer ninguna.
  // no se borran, que no las ha hecho esta bateria (las borraba al empezar, hasta el 28-dic-2026): se mira que sigan igual
  var Estaban := FotoDeLasViejas;
  // Una migaja plantada a mano en la casa del servidor: al arrancar tiene que desaparecer sola. Declarar una carpeta
  // "borrable" no sirve de nada si no la borra nadie - eso es literalmente como se acumularon los 56 MB.
  CreaCarpeta(TempServidor);
  var Migaja := TempServidor + '\sobra-de-la-vez-anterior.txt';
  EscribeDos(Migaja, 'basura de una ejecucion anterior'#10);
  CreaCarpeta(TempServidor + '\carpeta-vieja');
  // F1-6 (1.29): ...y una de SOLO LECTURA en la raiz de la casa: la purga la borraba con TFile.Delete y sobrevivia, mientras
  // la misma, una carpeta mas abajo, se iba (BorraNombre)
  var MigajaRO := TempServidor + '\solo-lectura-de-la-vez-anterior.txt';
  EscribeDos(MigajaRO, 'basura de solo lectura'#10);
  SoloLectura(MigajaRO, True);
  var Port := PuertoLibre;
  EscribeDos(Exedir + '\settings.ini', string.Join(#10,
    ['[Server]', 'BindIP=127.0.0.1', '', '[Workspace.R44]', Format('Token=%s', [TOK]), Format('Roots=%s', [Jaula]), '']));
  var Proc := ArrancaHttp(Port);
  // sin texto, el mensaje entero en JSON: es lo que ensena el detalle de un FAIL
  var Cli: TCliente := Cliente(Port, TOK, 180, 'r44');
  try
    // T1
    Check('T1 al arrancar se vacia la casa del servidor', not Existe(Migaja) and
      not TDirectory.Exists(TempServidor + '\carpeta-vieja'), Format('sigue ahi %s', [Migaja]));
    Check('T1 F1-6 ...tambien un fichero de solo lectura en la raiz de la casa', not Existe(MigajaRO),
      Format('sigue ahi %s', [MigajaRO]));
    // T2 El fichero del mensaje de git vivia en el %TEMP% de la maquina. Se crea y se borra dentro de la misma llamada, asi
    // que lo que se mide es DONDE: que la casa del servidor exista despues, y la del PC no se toque.
    var ElRepo := Jaula + '\r';
    CreaCarpeta(ElRepo);
    Llama('delphi_git', ['repo', ElRepo, 'command', 'init']);
    // 1.19.0: sin args; cada comando con sus campos
    Llama('delphi_git', ['repo', ElRepo, 'command', 'config', 'name', 'user.email', 'message', 'r44@test']);
    Llama('delphi_git', ['repo', ElRepo, 'command', 'config', 'name', 'user.name', 'message', 'R44']);
    EscribeDos(ElRepo + '\a.txt', 'uno'#10);
    Llama('delphi_git', ['repo', ElRepo, 'command', 'add', 'paths', Lista(['.'])]);
    var C := Llama('delphi_git', ['repo', ElRepo, 'command', 'commit', 'message', 'mensaje'#10#10'con cuerpo']);
    Check('T2 un commit con mensaje sigue funcionando', C.Contains('exit=0') or C.Contains('1 file changed'), Copy(C, 1, 240));
    Check('T2b ...y su fichero temporal se hizo en la casa del servidor', TDirectory.Exists(TempServidor + '\git'),
      Format('no existe %s', [TempServidor + '\git']));
    Check('T2c ...y no quedo rastro del mensaje', (if TDirectory.Exists(TempServidor +
      '\git') then (Nombres(TempServidor + '\git') = nil) else False),
      (if TDirectory.Exists(TempServidor + '\git') then Junta(Nombres(TempServidor + '\git')) else 'no existe'));
    // T3 La captura SIN "out": el defecto. Antes caia en el %TEMP% del PC, donde delphi_fetch no puede ir a buscarla. Hasta
    // 1.0.15 se media aqui con el nodo corriendo EN LOCAL (delphi_desktop sin perfil); desde 1.0.16 el escritorio se alcanza
    // SOLO por un PAServer y un perfil (decision de David, 21-sep), asi que sin PAServer no hay captura que medir en esta
    // bateria. La regla vive en CaptureTarget (Lsp.Capturas), la misma que ya mide T2 con delphi_adb; y el defecto de
    // delphi_desktop se midio EN VIVO el 2026-09-22 contra windows-local y windows-remoto: las capturas cayeron en __delphi-
    // temp\<agente>\desktop del workspace. Se dice, porque una bateria que calla lo que no ha medido es una bateria que miente
    // en verde.
    Writeln('NOTA: T3 y T4 no se miden aqui desde 1.0.16 (el escritorio va por PAServer y perfil); medidos en vivo el ' +
        '2026-09-22.');
    // (T3b RETIRADA en la 1.27: exigia que no existieran carpetas del %TEMP% que la bateria borra al empezar y que nada de lo
    // que llama -git, textedit, list, search, delete- crearia ni con el codigo viejo: no podia fallar; revisor de baterias) T7
    // "__delphi-temp puede limpiarse entero en cada arranque del server" (David). La casa del servidor se vacia en el
    // arranque; la de cada workspace tambien hasta la 1.23, cuando su purga salio (V31: nada nuestro vive en las raices desde
    // la 1.18.2, y la mide test_purga_temporales). La version de "en el primer uso" se probo y se descarto (auditoria 21-sep).
    // Solo purga la PRIMERA instancia viva del exe: un stdio del mismo binario no borra lo que el servicio tiene en vuelo. Lo
    // que se mide es el efecto: lo de la vez anterior no sobrevive. Sin depender del nodo: lo que se mide es el ARRANQUE, y ya
    // no hace falta que nadie pida una captura para que la carpeta se vacie. Esa dependencia era justo el fallo del primer
    // intento.
    if True then
    begin
      // Una captura de la vez anterior, PLANTADA donde las deja el servidor (su casa, desde la 1.18.2): desde 1.0.16 esta
      // bateria no captura, "antes" salia vacia y T7b pasaba sin medir nada.
      var Cap := CasaDeCapturas(Exedir) + '\r44\desktop\captura-vieja.png';
      CreaCarpeta(ExtractFileDir(Cap));
      EscribeCrudo(Cap, #$0089'PNG'#13#10#26#10);
      var Antes := Pngs(TempServidor);
      Check('T7b fixture: hay una captura de la vez anterior', Antes <> nil, TempServidor);
      Para(Proc);
      Sleep(1500);
      // Una migaja de la "ejecucion anterior" que tiene que desaparecer.
      CreaCarpeta(TempServidor);
      Vieja := TempServidor + '\de-la-vez-anterior.txt';
      EscribeDos(Vieja, 'x');
      Proc := ArrancaHttp(Port);
      OtraSesion(Cli, 'r44');
      Check('T7 al rearrancar, la casa del servidor se vacia entera', not Existe(Vieja), Format('sobrevivio %s', [Vieja]));
      Check('T7b ...y las capturas de la vez anterior tampoco sobreviven', not Alguno(Antes, function(const F: string): Boolean
begin
  Result := Existe(F);
end), Format('sobrevivio alguna de %s', [Junta(Copy(Antes, 0, 2))]));
    end;
    // T5 La carpeta es del servidor: se lee, no se escribe dentro.
    var D := Llama('delphi_textedit', ['path', TempJaula + '\mio.txt', 'create', True, 'content', 'no']);
    Check('T5 escribir DENTRO de __delphi-temp se rechaza', Rechazado(D) and Es(D, SR_GUARD_DEAD_TEMP), Copy(D, 1, 240));
    // T6 Y no ensucia los listados: no es papelera, es temporal, asi que se salta SIEMPRE, tambien con includetrash. OJO: T7
    // acaba de vaciar la carpeta, asi que sin plantar nada estas aserciones pasaban hasta sin filtro - cinco angulos de la
    // auditoria del 21-sep las cazaron verdes y vacias. Se planta un png A MANO, por fuera del servidor, para que haya algo
    // que esconder de verdad.
    var Plantado := TempJaula + '\plantada-para-t6.png';
    CreaCarpeta(TempJaula);
    EscribeCrudo(Plantado, 'no es un png de verdad: es el cebo de T6');
    // ...y otro FUERA de __delphi-temp, que el listado SI tiene que dar: sin el, un error o un listado vacio pasaban por "no
    // aparece"
    var Visible := Jaula + '\visible-para-t6.png';
    EscribeCrudo(Visible, 'este si se lista');
    var L1 := Llama('delphi_list', ['root', Jaula, 'pattern', '*.png']);
    var L2 := Llama('delphi_list', ['root', Jaula, 'pattern', '*.png', 'includetrash', True]);
    // Por las RUTAS del listado, no por su texto: desde 1.5.0 la nota nombra __delphi-temp para decir QUE escondio, y
    // nombrarla no es listarla.
    Check('T6 __delphi-temp no aparece en un listado del workspace', Alguno(LaLista(L1), function(const P: string): Boolean
begin
  Result := P.EndsWith('visible-para-t6.png');
end) and not Alguno(LaLista(L1), function(const P: string): Boolean
begin
  Result := P.Contains(TEMPORALES);
end) and not L1.Contains('plantada-para-t6'), Copy(L1, 1, 240));
    Check('T6b ...ni siquiera pidiendo la papelera: no es papelera', Alguno(LaLista(L2), function(const P: string): Boolean
begin
  Result := P.EndsWith('visible-para-t6.png');
end) and not Alguno(LaLista(L2), function(const P: string): Boolean
begin
  Result := P.Contains(TEMPORALES);
end) and not L2.Contains('plantada-para-t6'), Copy(L2, 1, 240));
    // Lo escondido se cuenta EN SU CAJON: hasta 1.5.0 la temporal salia como carpeta de compilacion, con el consejo de pasarla
    // como root; el modo dirs la contaba en otro cajon y a Win64 en ninguno; y delphi_search la escondia sin decirlo (revision
    // de baterias, 26-sep-2026).
    var J1 := TJson.De(L1);
    Check('T6d la temporal se cuenta como temporal del servidor, no como compilacion',
      (J1['hiddenServerTemp'].Num(0) >= 1) and Es(J1['note'].Txt, SN_HIDDEN_TEMP_FMT) and (J1['hidden'].Txt = Cajones(J1)),
      Copy(L1, 1, 300));
    var S1 := Llama('delphi_search', ['root', Jaula, 'query', 'cebo de T6', 'pattern', '*.png']);
    var Js := TJson.De(S1);
    Check('T6e delphi_search tampoco la ensena, pero DICE que la salto y por que', (Js['total'].Num = 0) and
      (Js['hiddenServerTemp'].Num(0) >= 1) and Es(Js['note'].Txt, SN_HIDDEN_TEMP_FMT) and (Js['hidden'].Txt = Cajones(Js)),
      Copy(S1, 1, 300));
    // En el modo dirs, una carpeta de cada motivo: la temporal, una de compilacion (Win64, que antes no entraba en ningun
    // cajon) y una de otra herramienta (.vs, que antes se contaba como git). ...y una VISIBLE al lado, el control en positivo:
    // la negativa sobre una lista vacia no mide nada (revisor de baterias de la 1.15.0)
    for var Una in ['Win64', '.vs', 'VisibleT6'] do
      CreaCarpeta(Jaula + '\' + Una);
    var Ld := Llama('delphi_list', ['root', Jaula, 'dirs', True]);
    var Jd := TJson.De(Ld);
    var LosNombres := Cada(DeCadaGrupo(Jd, 'folders', 'dirs'), function(const F: TJson): string
begin
  Result := F.Debe('name').Txt;
end);
    Check('T6f dirs: cada carpeta en su cajon (temporal, compilacion, herramienta) y el total cuadra',
      MatchStr('VisibleT6', LosNombres) and (Comunes([TEMPORALES, 'Win64', '.vs'], Menos(LosNombres, nil)) = nil) and
      (Jd['hiddenServerTemp'].Num = 1) and (Jd['hiddenBuildArtifacts'].Num = 1) and (Jd['hiddenToolFolders'].Num = 1) and
      not Jd.Trae('hiddenGitInternals') and (Jd['hidden'].Txt = Cajones(Jd)), Copy(Ld, 1, 300));
    Borra(Plantado);
    Borra(Visible);
    // T8 delphi_delete DENTRO de la temporal borra de verdad: de un temporal no se restaura nada, y la copia a la papelera era
    // un temporal mas, guardado dentro de la propia temporal y escondido de todo listado (visto el 26-sep-2026 limpiando dos
    // capturas de 6 MB). "Sin copia" se mide en el DISCO: nada con ese nombre en toda la jaula, ni en una papelera.
    CreaCarpeta(TempJaula + '\borrame-t8');
    EscribeCrudo(TempJaula + '\borrame-t8\cap.png', StringOfChar('x', 64));
    EscribeDos(TempJaula + '\suelto-t8.txt', 'tmp');
    var D1 := Llama('delphi_delete', ['path', TempJaula + '\borrame-t8']);
    Check('T8 borrar una carpeta DENTRO de la temporal: sin copia en ningun sitio', Abre(D1, SN_FILE_DELETE_TEMP_FMT) and
      (Rastro('borrame-t8') = nil), Copy(D1, 1, 200) + ' | ' + Copy(Junta(Rastro('borrame-t8')), 1, 200));
    var D2 := Llama('delphi_delete', ['path', TempJaula + '\suelto-t8.txt']);
    Check('T8b ...y un fichero suelto, igual', Abre(D2, SN_FILE_DELETE_TEMP_FMT) and (Rastro('suelto-t8') = nil),
      Copy(D2, 1, 200) + ' | ' + Copy(Junta(Rastro('suelto-t8')), 1, 200));
    // una papelera que YA esta dentro de la temporal (la dejaba la version anterior) es un temporal mas: se borra, no se
    // protege como papelera
    Vieja := TempJaula + '\' + PAPELERA + '\20200101\' + CAJON_BORRADOS;
    CreaCarpeta(Vieja);
    EscribeCrudo(Vieja + '\vieja-t8.png', 'y');
    var D3 := Llama('delphi_delete', ['path', TempJaula + '\' + PAPELERA]);
    Check('T8c una papelera DENTRO de la temporal tambien se borra, sin copia', Abre(D3, SN_FILE_DELETE_TEMP_FMT) and
      (Rastro('vieja-t8') = nil), Copy(D3, 1, 200) + ' | ' + Copy(Junta(Rastro('vieja-t8')), 1, 200));
    var D4 := Llama('delphi_delete', ['path', TempJaula]);
    Check('T8d la temporal ENTERA no: es de todos los agentes del servidor', Rechazado(D4) and
      Es(D4, SR_FILE_DELETE_TEMP_ROOT_FMT) and TDirectory.Exists(TempJaula), Copy(D4, 1, 200));
  finally
    try
      Para(Proc);
    except
    end;
    Sleep(500);
    Check('las carpetas viejas del temporal de la maquina siguen como estaban: el servidor ya no escribe ahi',
      FotoDeLasViejas = Estaban, Copy(Estaban, 1, 300));
  end;
end;

initialization
  Apunta('round44', 'test_round44', TRound44);

end.
