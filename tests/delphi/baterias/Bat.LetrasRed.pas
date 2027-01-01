unit Bat.LetrasRed;

{ Un sitio se declara con su LETRA, y las letras de red las conecta el
  servidor (1.9.0; Lsp.NetDrives y el cargador de Lsp.Settings).

  Un servicio no ve las letras de red del escritorio aunque corra con la misma
  cuenta (medido el 1-oct-2026): una raiz en una letra asi fallaba ("the drive
  cannot be found") y el arranque no decia nada. Ahora el arranque mira la letra
  de cada raiz, referencia y vault de sus workspaces: la que no ve la busca en
  los mapeos persistentes de la cuenta (HKCU\Network), la conecta, comprueba
  que entra, y lo dice en el log.

  La regla de la conexion, con la maquina simulada, la miden las unitarias
  (LspTests.LetrasDeRed). Conectar de verdad NO se mide aqui ni alli: haria
  falta un mapeo persistente sin conectar, y esta bateria no toca ni el registro
  ni las unidades de la maquina. Lo midio el log de un servicio instalado asi.
  Aqui, el arranque de verdad: QUE sitios mira y que dice.

    L1  (guarda) el servidor atiende con una raiz en una letra que no existe:
        lo declarado sigue declarado
    L2  el arranque AVISA de esa raiz: la letra, que no hay mapeo, y la raiz
    L3  lo mismo con una referencia (ReadOnlyRoots)
    L4  un workspace CERRADO no cuenta: de su letra no se dice nada
    L5  de las raices en unidades locales no se dice nada
    L7  las raices del modo local (las del entorno) tambien se miran
    L8  ...y el vault (VaultPath)
    L6  una raiz en una unidad de red CONECTADA: el arranque dice que se entra,
        y de una que no existe alli, que no se abre. Solo si
        DELPHI_MCP_TEST_NETDIR nombra una carpeta de una unidad de red conectada
        (la misma variable que J17 de test_git_jaula)

  Y la otra mitad (David, 1-oct-2026): una entrada que no sea una ruta con
  letra - una ruta de red, un prefijo de dispositivo - no se carga, y el arranque
  lo dice. El host de estas pruebas no existe: nada de esto sale a la red.

    U1  un workspace cuya unica raiz es una ruta de red queda CERRADO (403 SYS-034 con su token; 401 hasta la 1.18.2), en
        todas sus escrituras: \\host\..., //host/..., \\?\UNC\..., \\.\UNC\...,
        \\?\GLOBALROOT\... y \\?\C:\...; y la que empieza por UNA barra
        (\carpeta: la raiz de la unidad actual del proceso)
    U2  el arranque AVISA de cada una: la clave y la entrada
    U3  el que mezcla en Roots letra y ruta de red carga lo de letra y sigue
        atendiendo: sus raices son las de letra
    U5  ...y la ruta de red que NO se cargo esta fuera para su agente (GUARD-002)
    U4  una PROTECCION (ReadOnlyRoots, ReadOnlyPaths, VaultPath) que no se carga
        - una ruta de red, o una entrada que no parsea - CIERRA el workspace
        (403 SYS-034): sin ella, lo que nombra podria escribirse. El aviso lo dice.
        Tambien la que empieza por una barra (ReadOnlyPaths=\dentro se cargaba
        contra la unidad del proceso y "dentro" se escribia: medido)
    U6  las del entorno (modo local, por stdio): una raiz en ruta de red no se
        carga y la de letra sigue; una proteccion que no se carga lo cierra
        todo, con SU motivo (GUARD-030): la jaula antes de mirar nada en el
        disco, delphi_projects sin root, y el vault del entorno, que no se lee
    U7  un cliente local con el token de un workspace CERRADO no pasa al modo
        local de confianza (leia toda la maquina): queda cerrado (GUARD-030).
        Con el de uno abierto, su jaula
    U8  el cierre del modo local (una proteccion del entorno que no se cargo,
        o unas DELPHI_MCP_ROOTS de las que no cargo ninguna) no le toca a quien
        entra con el token de un workspace abierto
    U9  el token de LECTURA de un workspace en el entorno del servidor ata al
        cliente LOCAL: quien entra por HTTP con su token de escritura, escribe
        (dejaba el servidor entero en solo lectura)

  Y una entrada de ReadOnlyPaths que cae FUERA de las raices de su workspace
  (1.9.1). ReadOnlyPaths marca de solo lectura lo que ya esta DENTRO de la
  jaula; para leer una carpeta de fuera la clave es ReadOnlyRoots. Medido el
  2-oct-2026 en la VM: dos workspaces con ReadOnlyPaths=L:\... para leer codigo
  de fuera, y ninguno lo leia, sin una palabra en el arranque.

    R1  esa entrada se carga: el workspace atiende, otro workspace cuya raiz la
        contiene no la borra (es un lugar que no se toca), y su agente no la
        lee: esta fuera (GUARD-002)
    R2  el arranque lo AVISA con la clave y la entrada, y dice que la clave para
        leer fuera es ReadOnlyRoots; una unidad entera sale con su barra (X:\);
        la que esta en la raiz por el texto y sale por un junction, tambien (la
        jaula mide la ruta real); la relativa que sale al mismo sitio desde dos
        raices, una vez; de una seccion sin token, que se ignora, nada
    R3  de las que caen dentro no se dice nada: absoluta dentro de la raiz,
        relativa (la carpeta de cada raiz), dentro de una referencia propia, la
        escrita en 8.3 cuya forma larga esta dentro, la que CONTIENE la raiz
        (la deja entera de solo lectura: se mide) y la escrita por la ruta real
        de una raiz que es un junction. La que contiene la raiz por el TEXTO
        tambien protege: no se avisa, con nombres largos o alias 8.3.
        La medida anterior dependia del TEMP corto (corregida el 4-oct-2026).
    R4  las del entorno (modo local): con DELPHI_MCP_ROOTS se avisa igual, con
        la clave del entorno (DELPHI_MCP_READONLY_ROOTS), sin cerrar nada; sin
        raices no hay "fuera" (el modo local de confianza lee toda la maquina)
        y no se dice nada
    (R2-R4 vienen tambien de la primera revision de la 1.9.1: el primer aviso
    comparaba por el texto, y una entrada que contenia la raiz o un junction
    eran un aviso falso o uno que faltaba)

  De tests\python\test_letras_red.py. }

interface

implementation

uses
  Bat.Ide, System.SysUtils, System.JSON, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;


{$TEXTBLOCK LF}

const
  UNC_RAIZ = '\\servidor-lr\recurso\otra';
  UNC_REF = '\\servidor-lr\recurso\ref';
  UNC_RO = '\\servidor-lr\recurso\solo';
  UNC_VAULT = '\\servidor-lr\recurso\vault';
  UNC_ENTORNO = '\\servidor-lr\recurso\entorno';
  SOLO_LECTURA = 'ReadOnlyPaths';
  // las entradas de las que el arranque tiene que avisar; de las demas, nada
  SE_AVISAN: TArray<string> = ['SoloFuera', 'SoloUnidad', 'SoloRelFuera', 'SoloEnlaceFuera'];

type
  { Un workspace de los de aqui: su raiz, la linea que se mide (clave y entrada) y las demas suyas. }
  TWs = record
    Nombre, Raiz, Clave, Entrada, Ademas: string;
  end;

  TLetrasRed = class(TPrueba)
  strict private
    Jaula2: string;
    Puerto: Integer;
    Avisos: TArray<string>;    // los del arranque por HTTP
    LoUltimo: TJson;           // lo que contesto el ultimo servidor local a lo demas que se le pregunta
    function Inicia(const AToken: string): Integer;
    function LosQueNo(const ACuales: TArray<TWs>; ACodigo: Integer): string;
    procedure MideEscritoPorHttp;
    procedure MideArranque(const ASalida: string; const ASinLetra, AProtegen, ASolos: TArray<TWs>);
    procedure MideLocal;
    { delphi_list de esa ruta por un servidor local con ese entorno (y el settings.ini de la bateria), y los avisos de su arranque. En LoUltimo, lo
      que contesta a las dos tools que no pasan por una ruta, a un FICHERO nombrado con barra final, a una ruta de red de un host que no existe y,
      con AVault, a la nota del vault. }
    function Local(const AEntorno: TArray<string>; const ANombre, ARuta: string; out AAvisos: TArray<string>; AVault: Boolean = False): string;
  private
    Falta, Ref, Cerrada, Entorno, LetraVault: string;
    RaizFalta, RaizRef, RaizCerrada, RaizEntorno, RaizVault: string;
    FueraRO, ComunRO, EnlaceFuera, Caja, CajaRaiz, NetDir: string;
    HayCorto, HayEnlaces: Boolean;
  public
    procedure Mide; override;
  end;

function Ws(const ANombre, ARaiz: string; const AClave: string = ''; const AEntrada: string = ''; const AAdemas: string = ''): TWs;
begin
  Result.Nombre := ANombre;
  Result.Raiz := ARaiz;
  Result.Clave := AClave;
  Result.Entrada := AEntrada;
  Result.Ademas := AAdemas;
end;

function Seccion(const AWs: TWs): string;
begin
  Result := Format('[Workspace.%s]'#10'Token=%s-lr'#10'Roots=%s'#10, [AWs.Nombre, AWs.Nombre.ToLower, AWs.Raiz]);
  if AWs.Ademas <> '' then
    Result := Result + AWs.Ademas + #10;
  if AWs.Clave <> '' then
    Result := Result + AWs.Clave + '=' + AWs.Entrada + #10;
  Result := Result + #10;
end;

{ Alguna de esas lineas trae todos los trozos. }
function UnaCon(const ALineas, ATrozos: TArray<string>): Boolean;
begin
  for var L in ALineas do
    if TraeTodas(L, ATrozos) then
      Exit(True);
  Result := False;
end;

function AvisaDe(const AAvisos: TArray<string>; const AClave, AEntrada: string; const AAdemas: string = ''): Boolean;
begin
  Result := UnaCon(AAvisos, [AClave, AEntrada, UnoUOtro(AAdemas, 'NOT loaded'), 'NOT loaded']);
end;

function AvisoDeFuera(const AClave, AEntrada: string; const AConsejo: string = 'ReadOnlyRoots'): string;
begin
  Result := Format(SL_GUARD_SOLO_LECTURA_FUERA_FMT, [AClave, AEntrada, AConsejo]);
end;

{ El trozo fijo de ese aviso, entre la clave y la entrada: para decir que NO esta. }
function TrozoDeFuera: string;
begin
  Result := TrozoDeFormato(SL_GUARD_SOLO_LECTURA_FUERA_FMT, 1);
end;

{ El status HTTP del initialize con ese token. }
function TLetrasRed.Inicia(const AToken: string): Integer;
begin
  Result := PostSuelto(Format('http://127.0.0.1:%d/mcp', [Puerto]), EnJson(Obj(['jsonrpc', '2.0', 'id', 1, 'method', 'initialize', 'params',
    Obj(['protocolVersion', '2025-06-18', 'capabilities', Obj([]), 'clientInfo', Obj(['name', 'letras-red', 'version', '1'])])])), AToken).Codigo;
end;

{ Los que no contestan con ese codigo, con el suyo; '' si todos. }
function TLetrasRed.LosQueNo(const ACuales: TArray<TWs>; ACodigo: Integer): string;
begin
  Result := '';
  for var W in ACuales do
  begin
    var Da := Inicia(W.Nombre.ToLower + '-lr');
    if Da <> ACodigo then
      Result := Result + Format('%s=%d ', [W.Nombre, Da]);
  end;
end;

procedure TLetrasRed.Mide;
begin
  Jaula2 := Base + '\jail2';
  CreaCarpeta(Jaula2 + '\dentro');
  var Libres := LetrasLibres(5);
  Exige(Length(Libres) = 5, 'esta maquina no tiene cinco letras libres: ' + Junta(Libres));
  Falta := Libres[0];
  Ref := Libres[1];
  Cerrada := Libres[2];
  Entorno := Libres[3];
  LetraVault := Libres[4];
  RaizFalta := Falta + ':\nada';
  RaizRef := Ref + ':\referencia';
  RaizCerrada := Cerrada + ':\cerrada';
  RaizEntorno := Entorno + ':\entorno';
  RaizVault := LetraVault + ':\vault';
  NetDir := CarpetaDada(VARIABLE_DE_RED);
  var NetFalta := NetDir + '\no-existe-lr';
  // las entradas que NO son una ruta con letra (un host que no existe: no se sale a la red)
  var SinLetra: TArray<TWs> := [Ws('Unc', '\\servidor-lr\recurso\proyectos'), Ws('Barras', '//servidor-lr/recurso/barras'),
    Ws('Largo', '\\?\UNC\servidor-lr\recurso\largo'), Ws('Punto', '\\.\UNC\servidor-lr\recurso\punto'),
    Ws('Global', '\\?\GLOBALROOT\Device\Mup\servidor-lr\recurso\global'), Ws('Dispositivo', '\\?\C:\dispositivo-lr'),
    // relativa a la carpeta ACTUAL de esa unidad: no es un sitio
    Ws('DeUnidad', Copy(Jaula, 1, 1) + ':carpeta-lr'), Ws('Comodin', Jaula + '\proy*'),
    // la raiz de la unidad ACTUAL del proceso: tampoco
    Ws('DeRaiz', '\proyectos-lr'), Ws('DeRaiz2', '/proyectos-lr'),
    // ...ni la RELATIVA: se cargaba contra la carpeta del proceso
    Ws('Relativa', 'proyectos-lr'),
    // ...ni la que, escrita con su letra, Windows completa como un DISPOSITIVO (un nombre reservado: X:\carpeta\nul es \\.\nul): la regla se mira
    // tambien sobre la ruta ya completa
    Ws('Reservado', Copy(Jaula, 1, 1) + ':\carpeta-lr\nul')];
  // una proteccion que no se carga
  var Protegen: TArray<TWs> := [Ws('Protege', Jaula2, 'ReadOnlyRoots', UNC_REF), Ws('Protege2', Jaula2, SOLO_LECTURA, UNC_RO),
    Ws('Protege3', Jaula2, SOLO_LECTURA, 'dentro\*'), Ws('Protege4', Jaula2, 'VaultPath', UNC_VAULT),
    // un comodin se cargaba tal cual, no casaba con nada y no protegia nada
    Ws('Protege5', Jaula2, 'ReadOnlyRoots', Jaula + '\ref*'), Ws('Protege6', Jaula2, 'VaultPath', Jaula + '\vault?'),
    // ...y la que no parsea (un caracter que Windows no admite en una ruta)
    Ws('Protege7', Jaula2, SOLO_LECTURA, 'dentro\a|b'),
    // ...y la que empieza por una barra: es la raiz de la unidad actual del proceso, no "dentro" de la raiz del workspace (se cargaba, sin aviso, y
    // lo que el operador creia protegido se escribia)
    Ws('Protege8', Jaula2, SOLO_LECTURA, '\dentro'), Ws('Protege9', Jaula2, 'ReadOnlyRoots', '\ref-lr'),
    Ws('Protege10', Jaula2, 'VaultPath', '/vault-lr'),
    // ...y la relativa, que solo vale en ReadOnlyPaths ("vendor" de cada raiz)
    Ws('Protege11', Jaula2, 'ReadOnlyRoots', 'ref-lr'), Ws('Protege12', Jaula2, 'VaultPath', 'vault-lr'),
    Ws('Protege13', Jaula2, SOLO_LECTURA, Copy(Jaula, 1, 1) + ':\carpeta-lr\nul')];
  // (R) ReadOnlyPaths fuera de las raices de su workspace
  FueraRO := Jaula + '\fuera-ro';
  CreaCarpeta(FueraRO);
  CreaCarpeta(Jaula + '\sub-ro');
  var Jaula2Larga := UnoUOtro(Larga(Jaula2), Jaula2);
  var CortoRO := Corta(Jaula2 + '\dentro');
  // solo si el volumen da nombres 8.3 y el corto es otro texto que el largo
  HayCorto := CortoRO.Contains('~') and not SameText(CortoRO, Jaula2Larga + '\dentro');
  // una raiz que ES un junction a la segunda jaula; uno DENTRO de ella que sale fuera (a otra carpeta que FueraRO: si apuntase a ella, la protegeria
  // tambien y el check del borrado de R1 tendria dos protectores; segunda revision); y una caja con una raiz dentro que es un junction a ella
  var EnlaceRaiz := Base + '\raiz-enlace';
  CreaCarpeta(Jaula + '\enlazada-ro');
  EnlaceFuera := Jaula2 + '\ext';
  Caja := Base + '\caja';
  CreaCarpeta(Caja);
  CajaRaiz := Caja + '\proj';
  HayEnlaces := Junction(EnlaceRaiz, Jaula2) and Junction(EnlaceFuera, Jaula + '\enlazada-ro') and Junction(CajaRaiz, Jaula2);
  ComunRO := Base + '\comun-ro';
  var Solos: TArray<TWs> := [Ws('SoloFuera', Jaula2, SOLO_LECTURA, FueraRO), Ws('SoloUnidad', Jaula2, SOLO_LECTURA, Falta + ':\'),
    Ws('SoloDentro', Jaula2, SOLO_LECTURA, Jaula2 + '\dentro'), Ws('SoloRelativa', Jaula2, SOLO_LECTURA, 'dentro'),
    Ws('SoloEnRef', Jaula2, SOLO_LECTURA, Jaula + '\sub-ro', 'ReadOnlyRoots=' + Jaula),
    // CONTIENE la raiz: la deja entera de solo lectura, no es de fuera
    Ws('SoloEncima', Jaula2 + '\dentro', SOLO_LECTURA, Jaula2),
    // relativa que sale fuera, al mismo sitio desde las dos raices
    Ws('SoloRelFuera', Jaula + ';' + Jaula2, SOLO_LECTURA, '..\comun-ro')];
  if HayCorto then
    Solos := Solos + [Ws('SoloCorto', Jaula2Larga, SOLO_LECTURA, CortoRO)];
  if HayEnlaces then
    // la ultima CONTIENE la raiz por el texto (la raiz sale a la segunda jaula): protege su descendencia tambien por el alias 8.3, igual que por el
    // nombre largo
    Solos := Solos + [Ws('SoloEnlaceRaiz', EnlaceRaiz, SOLO_LECTURA, Jaula2 + '\dentro'), Ws('SoloEnlaceFuera', Jaula2, SOLO_LECTURA, EnlaceFuera),
      Ws('SoloEncimaTexto', CajaRaiz, SOLO_LECTURA, Caja)];
  var Ini := Format('[Workspace.Local]'#10'Token=local-lr'#10'Roots=%s'#10'ReadOnlyRoots=%s'#10'VaultPath=%s'#10#10, [Jaula, RaizRef, RaizVault]) +
    Seccion(Ws('Falta', RaizFalta)) +
    // el mismo valor en los dos tokens: el arranque lo CIERRA
    Seccion(Ws('Cerrado', RaizCerrada, 'ReadOnlyToken', 'cerrado-lr')) + Seccion(Ws('Mixto', Jaula2 + ';' + UNC_RAIZ)) +
    Seccion(Ws('Lector', Jaula2, 'ReadOnlyToken', 'lector-ro-lr'));
  for var W in SinLetra + Protegen + Solos do
    Ini := Ini + Seccion(W);
  // sin token: la seccion se ignora entera (y se dice), de su ReadOnlyPaths nada
  Ini := Ini + Format('[Workspace.SoloSinToken]'#10'Roots=%s'#10'ReadOnlyPaths=%s'#10#10, [Jaula2, FueraRO]);
  if NetDir <> '' then
    Ini := Ini + Seccion(Ws('Red', NetDir + ';' + NetFalta));
  EscribeDos(ExtractFilePath(Exe) + 'settings.ini', Ini);
  // (su salida va a un FICHERO: por una tuberia, los avisos de arranque la llenaban antes de que nadie la leyese y el servidor se quedaba escribiendo su
  // log, sin llegar a escuchar)
  Puerto := PuertoLibre;
  var Salida := Base + '\arranque.txt';
  var Proc := ArrancaHttp(Puerto, ['DELPHI_MCP_BIND_IP=127.0.0.1', 'DELPHI_MCP_ROOTS=' + RaizEntorno,
    // (U9) el token de LECTURA de un workspace, en el entorno
    'DELPHI_MCP_READONLY_TOKEN=lector-ro-lr'], '', False, Salida);
  Check('L1 (guarda) el servidor atiende al workspace cuya raiz esta en una letra que no existe', Inicia('falta-lr') = 200);
  // un workspace CERRADO con su token bueno: 403 SYS-034 (J9 de la 1.18.2; era 401)
  Check('L4a (control) el workspace de los dos tokens iguales esta cerrado: 403 (SYS-034)', Inicia('cerrado-lr') = 403);
  var Mal := LosQueNo(SinLetra, 403);
  Check(Format('U1 un workspace cuya unica raiz no es una ruta con letra queda CERRADO: 403 en sus %d escrituras', [Length(SinLetra)]), Mal = '', Mal);
  MideEscritoPorHttp;
  Mal := LosQueNo(Protegen, 403);
  Check('U4 una proteccion que no se carga CIERRA el workspace: 403 (referencia, solo lectura, vault, y sus comodines)', Mal = '', Mal);
  Mal := LosQueNo(Solos, 200);
  Check(Format('R1 (guarda) una entrada de ReadOnlyPaths fuera de las raices se carga: los %d workspaces atienden', [Length(Solos)]), Mal = '', Mal);
  var T := Cliente(Puerto, 'solofuera-lr', 120, 'letras-red-solo-fuera').Call('delphi_list', ['root', FueraRO, 'dirs', True], 120);
  Check('R1 (guarda) ...pero su agente no la lee: esta fuera (GUARD-002)', Abre(T, SR_JAIL_FMT), Copy(T, 1, 200));
  T := Cliente(Puerto, 'local-lr', 120, 'letras-red-local').Call('delphi_delete', ['path', FueraRO], 120);
  Check('R1 (guarda) ...y se CARGA: otro workspace cuya raiz la contiene no la borra (un lugar que no se toca)', (Abre(T, SR_MUDANZA_PROTEGIDA_FMT) or
    Abre(T, SR_BORRADO_DENEGADO_FMT)) and TDirectory.Exists(FueraRO), Copy(T, 1, 300));
  var Escrito := Jaula2 + '\dentro\escrito-encima.txt';
  T := Cliente(Puerto, 'soloencima-lr', 120, 'letras-red-solo-encima').Call('delphi_textedit', ['path', Escrito, 'create', True, 'content', 'x'#10], 120);
  Check('R3 (guarda) una entrada que CONTIENE la raiz la deja entera de solo lectura: no es de fuera', Abre(T, SR_READONLY_PATH_FMT) and
    not Existe(Escrito), Copy(T, 1, 200));
  if HayEnlaces then
  begin
    T := Cliente(Puerto, 'soloencimatexto-lr', 120, 'letras-red-solo-encima-texto').Call('delphi_textedit', ['path', CajaRaiz +
      '\escrito-encima-texto.txt', 'create', True, 'content', 'x'#10], 120);
    Check('R2 la que contiene la raiz por el texto protege aunque sea un junction a otro sitio', Abre(T, SR_READONLY_PATH_FMT) and
      not Existe(Jaula2 + '\escrito-encima-texto.txt'), Copy(T, 1, 200));
  end;
  Para(Proc);
  MideArranque(TextoUtf8(Salida), SinLetra, Protegen, Solos);
  MideLocal;
end;

{ Quien mezcla una raiz de letra y otra de red. }
procedure TLetrasRed.MideEscritoPorHttp;
begin
  var Cm := Cliente(Puerto, 'mixto-lr', 120, 'letras-red-mixto');
  var R := Cm.Call('delphi_workspace', [], 120);
  Check('U3 el que mezcla letra y ruta de red atiende, y sus raices son las de letra', Iguales(TJson.De(R)['roots'].Textos, [Virtual(Jaula2)]),
    Copy(R, 1, 300));
  var T := Cm.Call('delphi_read', ['path', UNC_RAIZ + '\f.txt'], 120);
  Check('U5 la ruta de red que no se cargo esta fuera para su agente (GUARD-002)', Abre(T, SR_JAIL_FMT), Copy(T, 1, 200));
  var Escrito := Jaula2 + '\escrito-por-http.txt';
  T := Cm.Call('delphi_textedit', ['path', Escrito, 'create', True, 'content', 'x'#10], 120);
  Check('U9 con el token de LECTURA de otro workspace en el entorno del servidor, quien entra por HTTP con su token de escritura ESCRIBE',
    Existe(Escrito) and not Fallo(T), Copy(T, 1, 200));
end;

{ Lo que dijo al arrancar. }
procedure TLetrasRed.MideArranque(const ASalida: string; const ASinLetra, AProtegen, ASolos: TArray<TWs>);
begin
  var Todas_ := Lineas(ASalida);
  Avisos := LosQue(Todas_, function(const L: string): Boolean
    begin
      Result := L.Contains('WARN');
    end);
  var Ensena := Copy(Junta(Avisos), 1, 3000);
  var SinMapeo: TFunc<string, string, Boolean> := function(ALetra, ASitio: string): Boolean
    begin
      Result := UnaCon(Avisos, ['drive ' + ALetra + ':', 'names no share', ASitio]);
    end;
  Check('L2 el arranque AVISA de la raiz en una letra que no existe: letra, sin mapeo y raiz', SinMapeo(Falta, RaizFalta), Ensena);
  Check('L3 ...y de la referencia (ReadOnlyRoots) en otra', SinMapeo(Ref, RaizRef), Ensena);
  Check('L8 ...y del vault (VaultPath) en otra', SinMapeo(LetraVault, RaizVault), Ensena);
  Check('L4 un workspace CERRADO no cuenta: de su letra no se dice nada', (Avisos <> nil) and not UnaCon(Todas_, ['drive ' + Cerrada + ':']) and
    not ASalida.Contains(RaizCerrada), Ensena);
  // lo que el arranque cargo de cada workspace (1.30: los nombres solos no decian si una raiz recien declarada se habia leido); de uno cerrado, nada - su
  // aviso ya dice que no admite a nadie (ROJO antes del arreglo de L4)
  Check('L9 el arranque dice lo que cargo de un workspace abierto (Falta: su raiz), y del cerrado ninguna linea',
    UnaCon(Todas_, [TrozoDeFormato(SL_SYS_WORKSPACE_RAICES_FMT, 0, ['Falta']), RaizFalta]) and
    not UnaCon(Todas_, [TrozoDeFormato(SL_SYS_WORKSPACE_RAICES_FMT, 0, ['Cerrado'])]), Copy(ASalida, 1, 600));
  Check('L7 las raices del modo local (el entorno) tambien se miran', SinMapeo(Entorno, RaizEntorno), Ensena);
  var Suya := Copy(Jaula, 1, 1).ToUpper;
  Check('L5 de la raiz en una unidad local no se dice nada', not UnaCon(Todas_, ['drive ' + Suya + ':']) and
    not UnaCon(Todas_, ['is reachable', Jaula]), Ensena);
  var Faltan := '';
  for var W in ASinLetra do
    if not AvisaDe(Avisos, Format('[Workspace.%s] Roots=', [W.Nombre]), W.Raiz) then
      Faltan := Faltan + W.Nombre + ' ';
  Check('U2 el arranque AVISA de cada raiz que no cargo: la clave y la entrada', Faltan = '', Faltan);
  Check('U3 ...y el arranque avisa de la entrada de Roots que no cargo, sin cerrar a nadie', AvisaDe(Avisos, '[Workspace.Mixto] Roots=', UNC_RAIZ) and
    not UnaCon(Avisos, ['[Workspace.Mixto]', 'NOBODY']), Ensena);
  Faltan := '';
  for var W in AProtegen do
    if not AvisaDe(Avisos, Format('[Workspace.%s] %s=', [W.Nombre, W.Clave]), W.Entrada, 'NOBODY') then
      Faltan := Faltan + W.Nombre + ' ';
  Check('U4 ...y el aviso dice la clave, la entrada y que no admite a nadie', Faltan = '', Faltan);
  Check('R2 el arranque AVISA de la entrada de ReadOnlyPaths fuera de las raices: la clave, la entrada y ReadOnlyRoots',
    UnaCon(Avisos, [AvisoDeFuera('[Workspace.SoloFuera] ReadOnlyPaths=', FueraRO)]), Ensena);
  Check(Format('R2 ...y una unidad entera sale con su barra (%s:\, no %0:s:)', [Falta]), UnaCon(Avisos,
    [AvisoDeFuera('[Workspace.SoloUnidad] ReadOnlyPaths=', Falta + ':\')]), Ensena);
  var Rel := LosQue(Avisos, function(const L: string): Boolean
    begin
      Result := L.Contains('[Workspace.SoloRelFuera]') and L.Contains(TrozoDeFuera);
    end);
  Check('R2 ...y la relativa que sale al mismo sitio desde dos raices, UNA vez', (Length(Rel) = 1) and Rel[0].Contains(ComunRO), Junta(Rel));
  if HayEnlaces then
  begin
    Check('R2 ...y la que esta en la raiz por el texto y sale por un junction: la jaula mide la ruta real', UnaCon(Avisos,
      [AvisoDeFuera('[Workspace.SoloEnlaceFuera] ReadOnlyPaths=', EnlaceFuera)]), Ensena);
    Check('R2 la que contiene la raiz por el texto no da el aviso de fuera: protege (medido arriba)', not UnaCon(Avisos,
      [AvisoDeFuera('[Workspace.SoloEncimaTexto] ReadOnlyPaths=', Caja)]), Ensena);
  end
  else
    Writeln('NOTA R2/R3: no se pudo crear un junction aqui: no se miden las entradas por un junction');
  Check('R2 (guarda) de una seccion sin token, que se ignora entera, no se dice nada (y la seccion se leyo)', not UnaCon(Avisos,
    ['[Workspace.SoloSinToken]', TrozoDeFuera]) and UnaCon(Avisos, ['SoloSinToken']), Ensena);
  var Dichos := '';
  for var W in ASolos do
    if not MatchStr(W.Nombre, SE_AVISAN) and UnaCon(Avisos, [Format('[Workspace.%s]', [W.Nombre]), TrozoDeFuera]) then
      Dichos := Dichos + W.Nombre + ' ';
  Check('R3 (guarda) de las que caen dentro no se dice nada: absoluta, relativa, en una referencia propia, la que contiene la raiz' +
    IfThen(HayCorto, ', en 8.3') + IfThen(HayEnlaces, ' y por la ruta real de una raiz que es un junction'), Dichos = '', Dichos);
  if not HayCorto then
    Writeln(Format('NOTA R3: este volumen no da un nombre 8.3 distinto para %s: no se mide la entrada escrita en 8.3', [Jaula2 + '\dentro']));
  if NetDir <> '' then
  begin
    var Bien := False;
    for var L in Todas_ do
      Bien := Bien or L.Contains('Network drive ' + Copy(NetDir, 1, 1).ToUpper + ':') and L.Contains(NetDir) and L.Contains('is reachable') and
        not L.Contains('WARN') and not L.Contains(NetDir + '\no-existe-lr');
    Check('L6 una raiz en una unidad de red conectada: el arranque dice que se entra', Bien, Ensena);
    Check('L6 ...y de una que no existe alli, que no se abre', UnaCon(Avisos, [NetDir + '\no-existe-lr', 'could not be opened']), Ensena);
  end
  else
    Writeln('NOTA L6: sin DELPHI_MCP_TEST_NETDIR (una carpeta de una unidad de red conectada) no se mide la raiz en una letra de red que ya esta ' +
      'conectada');
end;

function TLetrasRed.Local(const AEntorno: TArray<string>; const ANombre, ARuta: string; out AAvisos: TArray<string>; AVault: Boolean): string;
begin
  var Errores := Base + '\' + ANombre + '.err.txt';
  var S: TCliente := Arranca(['DELPHI_MCP_ROOTS='] + AEntorno, 120, '', '', ANombre, '', Errores);
  Result := S.Call('delphi_list', ['root', ARuta, 'dirs', True], 60);
  var Vault := '';
  if AVault then
    Vault := S.Call('vault_read', ['path', 'nota.md'], 60);
  LoUltimo := Dic(['workspace', S.Call('delphi_workspace', [], 60), 'projects', S.Call('delphi_projects', [], 60),
    'fichero', S.Call('delphi_list', ['root', Jaula2 + '\Local.dproj\'], 60), 'unc', S.Call('delphi_list', ['root', UNC_ENTORNO + '\otra\'], 60),
    'fuera', S.Call('delphi_list', ['root', Jaula + '\fuera.txt\'], 60), 'vault', Vault]);
  Cierra(S);
  AAvisos := LosQue(Lineas(TextoUtf8(Errores)), function(const L: string): Boolean
    begin
      Result := L.Contains('WARN');
    end);
end;

{ El modo local (stdio): el entorno, y el token de un workspace. }
procedure TLetrasRed.MideLocal;
begin
  // un proyecto en la raiz del modo local: lo que delphi_projects encontraria; un fichero FUERA de esa raiz, y un vault de verdad
  EscribeDos(Jaula2 + '\Local.dproj', '<Project/>'#10);
  EscribeDos(Jaula + '\fuera.txt', 'fuera'#10);
  var VaultDir := Base + '\vault';
  CreaCarpeta(VaultDir);
  EscribeDos(VaultDir + '\nota.md', '# nota'#10'SECRETO-LR'#10);
  var Av: TArray<string>;
  var T := Local(['DELPHI_MCP_ROOTS=' + Jaula2 + ';' + UNC_ENTORNO], 'lr-entorno', Jaula2, Av);
  Check('U6 una raiz del entorno en ruta de red no se carga, se avisa, y la de letra sigue', AvisaDe(Av, 'DELPHI_MCP_ROOTS', UNC_ENTORNO) and
    T.Contains('dentro') and not Fallo(T), Copy(T, 1, 160) + ' | ' + Junta(Av));
  Check('U6 (control) ...y ahi delphi_projects sin root SI encuentra el proyecto de la raiz', LoUltimo['projects'].Trae('Local.dproj'),
    Copy(LoUltimo['projects'].Txt, 1, 300));
  Check('U6 (control) ...y un fichero nombrado con barra final dice que es un fichero (GUARD-025)', Abre(LoUltimo['fichero'].Txt,
    SR_GUARD_BARRA_FINAL_FMT), Copy(LoUltimo['fichero'].Txt, 1, 300));
  Check('U6 ...pero de uno de FUERA de la jaula no: la jaula va antes (se contestaba si alli habia un fichero)', Abre(LoUltimo['fuera'].Txt,
    SR_JAIL_FMT), Copy(LoUltimo['fuera'].Txt, 1, 300));
  for var Clave in ['DELPHI_MCP_READONLY_ROOTS', 'DELPHI_MCP_READONLY_PATHS', 'DELPHI_MCP_VAULT_PATH'] do
  begin
    T := Local(['DELPHI_MCP_ROOTS=' + Jaula2, Clave + '=' + UNC_ENTORNO], 'lr-' + Cola(Clave, 5).ToLower, Jaula2, Av);
    Check(Format('U6 ...y %s en ruta de red lo cierra todo, con su motivo (GUARD-030)', [Clave]), AvisaDe(Av, Clave, UNC_ENTORNO, 'NOBODY') and
      Abre(T, SR_LOCAL_CERRADO_FMT) and T.Contains('was not loaded'), Copy(T, 1, 200) + ' | ' + Junta(Av));
    var Ws_ := TJson.De(LoUltimo['workspace'].Txt);
    var Proys := LoUltimo['projects'].Txt;
    Check(Format('U6 ...tambien para lo que no pasa por una ruta: delphi_workspace dice cerrado y no ensena raices, y delphi_projects, el motivo del ' +
      'cierre (%s)', [Clave]), Ws_['jail'].Txt.StartsWith('closed (') and Ws_['roots'].Vacia and Abre(Proys, SR_LOCAL_CERRADO_FMT) and
      not Proys.Contains('Local.dproj'), Copy(LoUltimo['workspace'].Txt, 1, 200) + ' | ' + Copy(Proys, 1, 200));
    Check(Format('U6 ...y antes de mirar nada en el disco: de un fichero con barra final no se dice que existe, y una ruta de red sale con el motivo ' +
      'del cierre, no como "fuera de" unas raices que no hay (%s)', [Clave]), Abre(LoUltimo['fichero'].Txt, SR_LOCAL_CERRADO_FMT) and
      Abre(LoUltimo['unc'].Txt, SR_LOCAL_CERRADO_FMT), Copy(LoUltimo['fichero'].Txt, 1, 200) + ' | ' + Copy(LoUltimo['unc'].Txt, 1, 200));
  end;
  Local(['DELPHI_MCP_ROOTS=' + Jaula2, 'DELPHI_MCP_VAULT_PATH=' + VaultDir], 'lr-vault-abierto', Jaula2, Av, True);
  Check('U6 (control) el vault del entorno se lee en el modo local abierto', LoUltimo['vault'].Trae('SECRETO-LR'), Copy(LoUltimo['vault'].Txt, 1, 200));
  Local(['DELPHI_MCP_ROOTS=' + Jaula2, 'DELPHI_MCP_VAULT_PATH=' + VaultDir, 'DELPHI_MCP_READONLY_ROOTS=' + UNC_ENTORNO], 'lr-vault-cerrado', Jaula2, Av,
    True);
  // su negativa, no "cualquier fallo": pasaba con el servidor caido (G5 del revisor de baterias de la 1.27). El modo cerrado no tiene vault
  // (Lsp.Settings.VaultPath)
  Check('U6 ...y en el modo local cerrado no se lee: no hay vault', not LoUltimo['vault'].Trae('SECRETO-LR') and Abre(LoUltimo['vault'].Txt,
    SR_VAULT_UNSET), Copy(LoUltimo['vault'].Txt, 1, 200));
  T := Local(['DELPHI_MCP_TOKEN=unc-lr'], 'lr-token-cerrado', Jaula2, Av);
  Check('U7 un cliente local con el token de un workspace CERRADO queda cerrado (no lee la maquina)', Abre(T, SR_LOCAL_CERRADO_FMT) and
    T.Contains('[Workspace.Unc]'), Copy(T, 1, 300));
  T := Local(['DELPHI_MCP_TOKEN=mixto-lr'], 'lr-token-abierto', Jaula2, Av);
  var T2 := Local(['DELPHI_MCP_TOKEN=mixto-lr'], 'lr-token-abierto2', Jaula, Av);
  Check('U7 (control) ...y con el de uno abierto, su jaula: lo suyo si, lo de fuera no', T.Contains('dentro') and not Fallo(T) and Abre(T2, SR_JAIL_FMT),
    Copy(T, 1, 160) + ' | ' + Copy(T2, 1, 160));
  for var Como in ['DELPHI_MCP_TOKEN=lector-ro-lr', 'DELPHI_MCP_READONLY_TOKEN=lector-ro-lr', 'DELPHI_MCP_READONLY_TOKEN=lector-lr'] do
  begin
    T := Local([Como], 'lr-lector', Jaula, Av);
    var Ws_ := LoUltimo['workspace'].Txt;
    Check(Format('U7 %s ata el proceso a la jaula de ese workspace, en solo lectura (no ataba nada: modo local)', [Como]), Abre(T, SR_JAIL_FMT) and
      Ws_.Replace(' ', '').Contains('"workspace":"Lector"') and Ws_.Replace(' ', '').Contains('"access":"read-only"'), Copy(T, 1, 160) + ' | ' +
      Copy(Ws_, 1, 300));
  end;
  T := Local(['DELPHI_MCP_TOKEN=mixto-lr', 'DELPHI_MCP_READONLY_ROOTS=' + UNC_ENTORNO], 'lr-token-y-cierre', Jaula2, Av);
  Check('U8 el cierre del modo local no le toca a quien entra con el token de un workspace abierto', AvisaDe(Av, 'DELPHI_MCP_READONLY_ROOTS',
    UNC_ENTORNO) and T.Contains('dentro') and not Fallo(T), Copy(T, 1, 200) + ' | ' + Junta(Av));
  T := Local(['DELPHI_MCP_TOKEN=mixto-lr', 'DELPHI_MCP_ROOTS=' + UNC_ENTORNO], 'lr-token-y-raices', Jaula2, Av);
  Check('U8 ...ni unas DELPHI_MCP_ROOTS de las que no cargo ninguna (se le negaba todo: WS-004)', AvisaDe(Av, 'DELPHI_MCP_ROOTS', UNC_ENTORNO) and
    T.Contains('dentro') and not Fallo(T) and LoUltimo['projects'].Trae('Local.dproj'), Copy(T, 1, 200) + ' | ' + Copy(LoUltimo['projects'].Txt, 1, 160));
  T := Local(['DELPHI_MCP_ROOTS=' + UNC_ENTORNO], 'lr-raices-sin-token', Jaula2, Av);
  Check('U8 (control) ...y sin token, esas raices cierran el modo local como siempre (WS-004)', Abre(T, SR_ROOTS_INVALID), Copy(T, 1, 200));
  T := Local(['DELPHI_MCP_ROOTS=' + Jaula2, 'DELPHI_MCP_READONLY_PATHS=' + FueraRO], 'lr-ro-fuera', Jaula2, Av);
  Check('R4 una DELPHI_MCP_READONLY_PATHS fuera de DELPHI_MCP_ROOTS se avisa igual, con la clave del entorno, y no cierra nada', UnaCon(Av,
    [AvisoDeFuera('DELPHI_MCP_READONLY_PATHS', FueraRO, 'DELPHI_MCP_READONLY_ROOTS')]) and T.Contains('dentro') and not Fallo(T), Copy(T, 1, 200) + ' | ' +
    Junta(Av));
  T := Local(['DELPHI_MCP_READONLY_PATHS=' + FueraRO], 'lr-ro-sin-raices', Jaula2, Av);
  // (control: los avisos de ese proceso SI se leyeron - el del ini sale en los dos)
  Check('R4 (guarda) ...y sin raices no hay fuera: el modo local de confianza no dice nada', not UnaCon(Av, ['DELPHI_MCP_READONLY_PATHS', TrozoDeFuera]) and
    UnaCon(Av, ['[Workspace.SoloFuera]', TrozoDeFuera]) and T.Contains('dentro') and not Fallo(T), Copy(T, 1, 200) + ' | ' + Junta(Av));
end;

initialization
  Apunta('letras_red', 'letras de red battery', TLetrasRed);

end.
