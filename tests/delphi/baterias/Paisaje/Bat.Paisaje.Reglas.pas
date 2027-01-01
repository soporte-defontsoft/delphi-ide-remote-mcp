unit Bat.Paisaje.Reglas;

{ Las reglas del paisaje: cada FORMATO, las casas en las que vive ("Fichero.pas/Rutina"; "Fichero.pas/*" es el fichero entero),
  por que, y una copia PLANTADA que la regla tiene que cazar (si no la caza, no mide nada). La lista de casas solo encoge: una
  en la que el formato ya no sale es una puerta abierta para la proxima copia. }

interface

type
  TCasa = record
    Fichero, Rutina: string;
  end;

  TRegla = record
    Nombre, Formato, PorQue, Plantado: string;
    Casas: TArray<TCasa>;
  end;

function ReglasDelPaisaje: TArray<TRegla>;

implementation

uses
  System.SysUtils;

var
  Todas: TArray<TRegla>;

procedure Regla(const ANombre, AFormato: string; const ACasas: array of string; const APorQue, APlantado: string);
var
  R: TRegla;
begin
  R.Nombre := ANombre;
  R.Formato := AFormato;
  R.PorQue := APorQue;
  R.Plantado := APlantado;
  R.Casas := nil;
  for var C in ACasas do
  begin
    var Partes := C.Split(['/'], 2);
    var K: TCasa;
    K.Fichero := Partes[0];
    K.Rutina := Partes[1];
    R.Casas := R.Casas + [K];
  end;
  Todas := Todas + [R];
end;

procedure Reglas1;
begin
  // seccion 6 de la 1.25, revisor del paisaje del 31-oct: formatos que estaban a mano en dos o mas sitios
  // otra pregunta: anadir a una nota del vault, no nacer
  Regla('un fichero que nace acabado en salto a mano',
    '\.EndsWith\(\s*(?:CRLF|#10|#13#10)\s*\)',
    ['Lsp.Lineas.pas/TieneSaltoFinal', 'Mcp.Tools.Vault.pas/TVaultAppendTool.ExecuteWithParams'],
    'TextoQueNace (Lsp.Lineas, V215): delphi_create y el create de un changeset',
    '  if not Body.EndsWith(CRLF) then X := 1;');
  // revisores del paisaje de la 1.30: once fechas para el agente con el separador de hora (y de fecha) de la region,
  // y un DateTimeToStr con su orden; el nodo escribia "scale 1,25" en un Fedora en espanol
  // los cita entre comillas: "hh":"nn" vendor: el suyo, con TFormatSettings.Invariant
  Regla('una fecha con los separadores de la region',
    '\bFormatDateTime\(\s*''[^'']*[:/]|\b(?:DateTimeToStr|DateToStr|TimeToStr)\(',
    ['Mcp.Tools.Db.pas/ValorDeCampo', 'MCPServer.Logger.pas/TLogger.DoWriteLog'],
    'FechaParaAgente (Lsp.Texts, 1.30): separadores fijos',
    '  S := FormatDateTime(''yyyy-mm-dd hh:nn'', Now);');
  Regla('un numero con la coma de la region',
    '\bFormatFloat\(\s*''[^'']*''\s*,\s*[^,()]+\)',
    [],
    'FormatFloat con TFormatSettings.Invariant; en el nodo, NumeroEnTexto (Mld.Textos, 1.30)',
    '  S := FormatFloat(''0.00'', Escala);');
  // un contenedor creado y borrado a mano: el principio y el final de una corrida en un contenedor son AbreEtapa y
  // CierraEtapa (C13 del cierre de la 1.26); ninguna regla miraba el par y el siguiente lo copiaria (revisor del
  // paisaje del cierre) (DaSusClasesAlContenedor pregunta DENTRO de la caja de paquetes: sin carpeta de etapa que
  // abrir ni recuperar)
  Regla('un contenedor creado o borrado a mano',
    '\b(?:CreaContenedor|BorraContenedor)\s*\(',
    ['Lsp.Sandbox.pas/*', 'Lsp.FormRender.pas/DaSusClasesAlContenedor'],
    'AbreEtapa / CierraEtapa (Lsp.Sandbox): el principio y el final de una corrida en un contenedor',
    '  CreaContenedor(''x'', AC);');
  // revisor del paisaje de la 1.25: a mano en once sitios, y a dos se les olvido la columna
  Regla('una posicion escrita a mano',
    'AddPair\(\s*''line0''\s*,\s*TJSONNumber',
    ['Lsp.Listas.pas/PonPosicion'],
    'PonPosicion (Lsp.Listas): line, line0 y character0 de una respuesta',
    '  O.AddPair(''line0'', TJSONNumber.Create(I));');
  Regla('lo que ya estaba, comparado a mano',
    '\bEstaban\s*:=|\bEstaban\.Add',
    ['Lsp.Styles.pas/TLoQueTraeLaEdicion.Filtra'],
    'TLoQueTraeLaEdicion.Filtra (Lsp.Styles): de una nota tras una edicion, solo lo que ella trae',
    '  Estaban := Estaban + [L.Prop];');
  // otra pregunta: todos los comandos que existen, los que escriben tambien
  Regla('los comandos de consulta de git, en otra lista',
    '\[''status'',\s*''diff'',\s*''log''',
    ['Lsp.Args.pas/ConsultasDeGit', 'Mcp.Tools.Git.pas/TDelphiGitTool.ExecuteWithParams'],
    'ConsultasDeGit (Lsp.Args): los que anuncia tools/list y los que deja pasar la puerta',
    '  X := MatchText(C, [''status'', ''diff'', ''log'']);');
  Regla('los alias de siempre copiados',
    'WinTypes=|Generics\.Collections=',
    [],
    'los dice el UnitAliases de CodeGear.Common.Targets (AliasDelProyecto, V160i)',
    '  ALIAS = ''WinTypes=Winapi.Windows'';');
  Regla('los numeros del SDK de Android a mano',
    'SdkVersion=\d',
    ['Lsp.BuildRunner.pas/SdkDeAndroidDelIde'],
    'los dice el paquete de Android del IDE (SdkDeAndroidDelIde, V220)',
    '  SDK = ''targetSdkVersion=35'';');
  // el ayudante del render no compila Lsp.Rutas; el bin del apk es otra carpeta
  Regla('la carpeta bin del IDE a mano',
    '(?:\+\s*|,\s*)''\\?bin(?:\\[^'']*)?''',
    ['Lsp.Rutas.pas/BinDelIde', 'FormRender.Fmx.pas/AplicaEstilo', 'Lsp.Dproj.pas/PaqueteDeAndroid'],
    'BinDelIde (Lsp.Rutas, P25)',
    '  P := TPath.Combine(Raiz, ''bin'');');
  // (las carpetas de biblioteca del .sdk iban escritas en GetSdk: desde E1 de la 1.29 las dice el
  // Linux64.defaultsdkpaths del IDE, BibliotecasDelSdk)
  Regla('donde vive la libc de un sysroot a mano',
    'lib\\x86_64-linux-gnu|''libc\.so\.6''',
    ['Lsp.Discovery.pas/*', 'Mcp.Tools.PAServer.pas/VersionDeGlibc'],
    'CarpetasDeLibc y SysrootMezclado (Lsp.Discovery, P8)',
    '  F := TPath.Combine(Raiz, ''lib\x86_64-linux-gnu'');');
  Regla('LocalSystem por el nombre de la cuenta',
    '''\\?SYSTEM''|(?i:systemprofile)',
    [],
    'SidDeEstaCuenta = SID_DE_LOCALSYSTEM (Lsp.Sandbox, P11): el juez es el SID',
    '  if SameText(Cuenta, ''SYSTEM'') then X := 1;');
  Regla('una lista de units de quien llama cortada a mano',
    '\.Split\(\s*\[\s*'';''\s*,\s*'',''',
    ['Lsp.ClausulaUses.pas/NombresDeUnidades'],
    'NombresDeUnidades (Lsp.ClausulaUses, P13)',
    '  N := L.Split(['';'', '',''], TStringSplitOptions.ExcludeEmpty);');
  Regla('el prefijo de la configuracion a mano',
    '''DELPHI_MCP_''',
    ['Lsp.Sandbox.pas/VariableQueVeElBuild'],
    'VariableQueVeElBuild y EntornoSinConfiguracion (Lsp.Sandbox, P5): lo que msbuild ve del entorno',
    '  if StartsText(''DELPHI_MCP_'', N) then X := 1;');
  Regla('los comandos de adb con dispositivo en otra lista',
    '''install''\s*,\s*''run''\s*,\s*''stop''',
    [],
    'ADB_CAMPOS (Lsp.JuecesDeArgumentos, P6): la tabla de la tool y de la puerta',
    '  if MatchText(C, [''install'', ''run'', ''stop'']) then X := 1;');
  // la caja de un control (BOX=) y la fase en la que esta el ayudante (PHASE=), que la regla no veia (C11 del cierre
  // de la 1.26): sus escritores
  Regla('una linea del pintado del ayudante a mano',
    '\bResponde\(\s*FR_(?:ROOT|PACKAGES|RECT|SIZE|MS|COMPONENTS|NONVISUALS|FIDELITY|CAPTURE|BOX|PHASE)\b',
    ['FormRender.Comun.pas/RespondeRaiz', 'FormRender.Comun.pas/RespondePaquetes',
     'FormRender.Comun.pas/RespondeRect', 'FormRender.Comun.pas/RespondeTamano', 'FormRender.Comun.pas/RespondeMs',
     'FormRender.Comun.pas/RespondeLoCargado', 'FormRender.Comun.pas/RespondeElPintado',
     'FormRender.Comun.pas/RespondeCaja', 'FormRender.Comun.pas/CargaPaquetesDelIde'],
    'RespondeRaiz, RespondePaquetes, RespondeRect, RespondeTamano, RespondeMs, RespondeLoCargado, Respond' +
    'eElPintado y RespondeCaja (FormRender.Comun, P7), y las fases en CargaPaquetesDelIde',
    '  Responde(FR_SIZE, Format(''%dx%d'', [W, H]));');
  // (MedidasEnTexto ya no la escribe a mano: las une por FR_LISTA_SEP, el separador del protocolo; WHEN SEEN de F1
  // de la 1.29) lo que se le contesta al agente, no el protocolo del ayudante (y la region de una captura recortada
  // de desktop y adb, la inversa de ParseRegion: la escribia a mano AnotaRecorte (1.30); desde la 1.33 la escribe
  // RegionComoTexto, su UN nombrador, para la anotacion de un recorte y para CAPT-018 - la misma deuda declarada, en
  // un sitio; el servidor no compila FormRender.Comun)
  Regla('una medida del ayudante a mano',
    '%d,%d,%d,%d',
    ['Mcp.Tools.Designer.pas/PreviewDeForm', 'Lsp.InlineImages.pas/RegionComoTexto'],
    'MedidasEnTexto (FormRender.Comun), y su inversa LeeCuatroEnteros (Lsp.FormRender)',
    '  Dentro := Format(''%d,%d,%d,%d'', [X, Y, W, H]);');
  // V60 de la 1.25: la identidad y la version de una peticion moderna las lee UNO, el de los dos transportes; un
  // segundo lector es una segunda puerta a quien eres
  Regla('el _meta del protocolo moderno leido a mano',
    '\bMETA_MCP_(?:VERSION|CLIENTE|CAPACIDADES)\b',
    ['MCPServer.Types.pas/*', 'MCPServer.JsonRpcProcessor.pas/LeeModerna',
     'MCPServer.JsonRpcProcessor.pas/ProcessRequest'],
    'UN lector del _meta de 2026-07-28 (TMCPJsonRpcProcessor.LeeModerna), para HTTP y stdio',
    '  N := CampoDeTexto(Meta.GetValue(META_MCP_CLIENTE), ''name'');');
  Regla('la identidad propia compuesta a mano',
    '\bSESION_SIN_NOMBRE\s*\+',
    ['Lsp.Identidad.pas/IdentidadPropia'],
    'quien no da un nombre que valga tiene la suya, nunca la del operador (V111, V159, V60): una casa',
    '  TCurrentAgent := SESION_SIN_NOMBRE + FragmentoUnico;');
  Regla('lanzar paclient',
    '\b(?:RunCaptured(?:In|Bytes|EnContenedor)?|RunDetached|CreateProcess\w*|ShellExecute\w*)\s*\(.*(?i:p' +
    'a_?client|\bA?Pc\b)',
    ['Lsp.RemoteRun.pas/Paclient'],
    'UN helper para todo lo que habla con un PAServer (1.16.0: cinco a mano)',
    '  Output := RunCaptured(''"'' + PaClient + ''" --timeout=20 "'' + P + ''"'', 45000, E);');
  // (RunCapturedIn no es casa: delega en RunCore y no lanza nada por su cuenta)
  // brcc32 del build de estilos, DENTRO del AppContainer (2al de la 1.18.2): el lanzado se movio aqui desde
  // BuildStyles (antes compilaba el .rc directo)
  // el demonio de adb, que RunAdb arrancaba dentro, y la captura, que son bytes (1.40)
  // (el juez de un rename, Lsp.JuezCompilador, lanzo dcc por su cuenta del 24 al 25-dic-2026; desde entonces compila
  // por RunMsBuild, el de delphi_build: David, "hacer un MS Build este unificado en un sitio") un ayudante de la
  // caja en su contenedor (los renderizadores, su pregunta de las clases COM y el conversor de estilos): eran tres a
  // mano, R5 de la 1.27
  // ...y el que sigue vivo entre peticiones (el juez vivo, P3 de la 1.32.0): tuberias en los dos sentidos, en su
  // contenedor y su Job, con el entorno de un hijo
  // los que la regla no veia hasta el 18-oct-2026: el nucleo de RunCaptured* (con y sin contenedor), el lanzador del
  // AppContainer, el del motor LSP (DelphiLSP.exe) y el ayudante de remote-run que arranca lo pedido
  // reg.exe export: la copia de una clave del IDE antes de tocarla (V10 de la 1.23)
  Regla('lanzar un programa',
    '\b(?:RunCaptured(?:In|Bytes|EnContenedor)?|RunDetached|CreateProcess\w*|ShellExecute\w*)\s*\(',
    ['Lsp.BuildRunner.pas/RunCaptured', 'Lsp.BuildRunner.pas/RunMsBuild', 'Lsp.BuildRunner.pas/RunDetached',
     'Lsp.ProcessLaunch.pas/*', 'Lsp.RemoteRun.pas/Paclient', 'Mcp.Tools.Styles.pas/CompilaRcEnContenedor',
     'Lsp.TestRunner.pas/CorreEnContenedor', 'Mcp.Tools.Adb.pas/RunAdb', 'Mcp.Tools.Adb.pas/ArrancaAdb',
     'Mcp.Tools.Adb.pas/CapturaDeAdb', 'Mcp.Tools.Git.pas/GitCorre', 'Lsp.FormRender.pas/CorreAyudante',
     'Lsp.BuildRunner.pas/TProcesoVivo.Create', 'Lsp.BuildRunner.pas/RunCore',
     'Lsp.Sandbox.pas/CreateProcessEnContenedor', 'Lsp.Transport.Process.pas/TLspProcessTransport.Start',
     'McpRunJob.dpr/Arrancar', 'Lsp.RegistroDelIde.pas/ExportaClaveDelIde'],
    'cada programa externo se lanza desde UN sitio conocido; uno nuevo se revisa aqui',
    '  Out := RunCapturedIn(''"'' + Exe + ''" algo'', Dir, 1000, C);');
  // (y la orden con el conversor de la caja, que va a su contenedor: 1.26, forma 6)
  Regla('lanzar el conversor de estilos',
    '(?:\b(?:RunCaptured(?:In|Bytes|EnContenedor)?|RunDetached|CreateProcess\w*|ShellExecute\w*)\s*\(.*Co' +
    'millasSinEscape\(A?Exe\))|ComillasSinEscape\([^;]*StyleConverterExe',
    ['Lsp.Styles.pas/CorreStyleConvert'],
    'CorreStyleConvert (1.16.0: defaults y tobin componian la orden a mano; 1.26: corre en su contenedor)',
    '  Out := RunCapturedIn(ComillasSinEscape(Exe) + '' tobin'', Dir, 1000, C);');
  // forma 20 de la 1.26: <raiz>\lib\<plat>\release a mano en los ajustes del motor y el mapa de paquetes; msbuild y
  // el Library Path del IDE dicen $(BDSLIB), que el operador puede redefinir
  Regla('la carpeta de la biblioteca del IDE a mano',
    '''\\lib\\''\s*\+|lib\\Win(?:32|64)\\release|\\release''',
    ['Lsp.Discovery.pas/LibDelIde'],
    'LibDelIde (Lsp.Discovery): $(BDSLIB)\<plat>\release por la tabla de macros del IDE',
    '  Lib := ARaiz + ''\lib\'' + Plat + ''\release'';');
  Regla('nombre de un .profile',
    '\+\s*''\.profile''',
    ['Lsp.Discovery.pas/RutaDePerfil'],
    'RutaDePerfil, y NombreDePerfil su inversa (1.16.0)',
    '  F := TPath.Combine(Dir, Nombre + ''.profile'');');
  Regla('listar los perfiles a mano',
    '(?:GetFiles|FicherosDePerfilesDelIde)\s*\([^)]*''\*\.profile''',
    ['Lsp.Discovery.pas/PerfilesDelIde'],
    'PerfilesDelIde: LA lista de perfiles del IDE, y PerfilDelIde elige de ella (2an de la 1.18.2: cuatro' +
    ' listados a mano en set-profile, profiles, add-profile y reseat; el build pasaba a msbuild el perfil' +
    ' del .dproj sin juez)',
    '  for F in TDirectory.GetFiles(Dir, ''*.profile'') do');
  Regla('listar los SDK a mano',
    '(?:GetFiles|FicherosDePerfilesDelIde)\s*\([^)]*''\*\.sdk''',
    ['Lsp.Discovery.pas/SdksDelIde'],
    'SdksDelIde: LA lista de los .sdk del IDE (punto 4 de la 1.18.2: seis GetFiles a mano en el build, ad' +
    'b, profiles, seat-sdk, HasProfileFor y los sysroots de la puerta; HasProfileFor buscaba el nombre de' +
    ' la plataforma en todo el texto en vez de su Profile_platform)',
    '  for F in TDirectory.GetFiles(Dir, ''*.sdk'') do');
  Regla('listar la carpeta de perfiles del IDE a mano',
    'GetFiles\s*\(\s*IdeProfilesDir\s*\(',
    ['Lsp.Discovery.pas/FicherosDePerfilesDelIde'],
    'FicherosDePerfilesDelIde: LA lista de esa carpeta, por mascara (PerfilesDelIde y SdksDelIde eran el ' +
    'mismo cuerpo dos veces: W2 del 16-oct, V34 de la 1.23)',
    '  for F in TDirectory.GetFiles(IdeProfilesDir(AVersion), ''*.x'') do');
  Regla('leer un designer binario a mano',
    '(?<!function )DesignerFileToText\s*\(',
    ['Lsp.Puertas.pas/TextoDeDesigner'],
    'TextoDeDesigner: EL texto de un designer, binario o de texto, por la puerta de leer (W4 del revisor ' +
    'de cierre de la 1.18.2: cinco sitios lo hacian a mano y el juicio de lo escrito leia un binario como' +
    ' texto y no juzgaba nada)',
    '  Err := DesignerFileToText(APath, Texto);');
  Regla('la nota de codificacion de un form a mano',
    '(?<!function )\b(?:NotaDeFormAncho|NotaDeUtf8SinBomDe)\s*\(',
    ['Lsp.JuicioDeForms.pas/NotaDeCodificacionDeForm'],
    'NotaDeCodificacionDeForm: LA nota de codificacion de un form (ancho, DSGN-121, o UTF-8 sin BOM, READ' +
    '-009) para lint, los escritores del disenador, preview y el lint de delphi_edit/tanda/changeset (W9 ' +
    'del revisor de cierre de la 1.18.2: tres emisores, dos sin READ-009)',
    '  N := NotaDeFormAncho(Nombre, Enc);');
  Regla('listar una carpeta sin saber si se dejo',
    'TDirectory\.GetFileSystemEntries\s*\(',
    ['Mld.Sesion.pas/PrimerSocketPropio'],
    'EntradasDeCarpeta (desde la 1.35, la proyeccion de EntradasConDatos, que pregunta a Windows sin la R' +
    'TL: P2 de los revisores): la RTL da por VACIA una carpeta que Windows no deja listar (FindFirst fall' +
    'a y WalkThroughDirectory no dice nada): la puerta de los metadatos la pasaba, la copia la copiaba va' +
    'cia contestando COPIED y la purga borraba a medias (2g de la 1.18.x). El nodo de Linux, aparte: alli' +
    ' no hay FindFirstFile y su uso tolera el vacio (el otro, el diagnostico de los ojos, se fue el 5-nov' +
    '-2026: la autorizacion de X la dice el juez de la sesion, Mld.Sesion)',
    '  for E in TDirectory.GetFileSystemEntries(Dir) do');
end;

procedure Reglas2;
begin
  Regla('listar ficheros o carpetas sin saber si se dejo',
    'TDirectory\.(?:GetFiles|GetDirectories)\s*\(',
    ['Lsp.BuildRunner.pas/*', 'Lsp.Casa.pas/*', 'Lsp.DesignerMetaGen.pas/*', 'Lsp.Discovery.pas/*',
     'Lsp.Guard.pas/*', 'Lsp.LogSink.pas/*', 'Lsp.PackageMap.pas/*', 'Lsp.Session.pas/*', 'Lsp.Styles.pas/*',
     'Mcp.Tools.Messages.pas/*', 'Mcp.Tools.PAServer.pas/*', 'Mcp.Tools.Report.pas/*', 'Mcp.Tools.Styles.pas/*',
     'Mcp.Tools.Vault.pas/*', 'Mcp.Tools.Workspace.pas/*', 'Mcp.Vault.Seed.pas/*', 'Mld.Sesion.pas/*',
     'FormRender.Comun.pas/*'],
    'GetFiles y GetDirectories pasan por el MISMO WalkThroughDirectory que GetFileSystemEntries (VACIO si' +
    ' Windows no deja listar): unos 50 sitios en 24 unidades el 14-oct-2026, todos detras del recorrido c' +
    'errado de la puerta o fuera de la jaula (B2 del cierre de la 1.19.0, medido por el revisor). La list' +
    'a SOLO ENCOGE: un sitio nuevo lista por EntradasDeCarpeta o recorre con Lsp.Busqueda (WalkFiles, Rec' +
    'orreSinEnlaces)',
    '  for F in TDirectory.GetFiles(Dir, ''*.pas'') do');
  // la busqueda de ficheros vive en UNA unit, con sus normas de uso (David, 22-dic-2026: "centralizar una manera de
  // buscar por la carpeta y que todas las herramientas lo usen"): eran tres recorredores en tres units. Quien
  // recorre un arbol del agente llama a los suyos; el listador crudo, solo ella
  Regla('un arbol recorrido por la RTL',
    '\bsoAllDirectories\b',
    ['Mcp.Tools.PAServer.pas/*', 'Mcp.Vault.Seed.pas/*'],
    'WalkFiles, WalkBajoLaRaiz, FicherosBajo o RecorreSinEnlaces (Lsp.Busqueda): la RTL cruza cualquier u' +
    'nion, aborta entera en la primera carpeta que no se deja y va de una en una por la red. Las dos casa' +
    's preguntan si hay ALGO en una carpeta nuestra (un SDK recien bajado, la semilla del vault)',
    '  L := TDirectory.GetFiles(D, ''*'', TSearchOption.soAllDirectories);');
  Regla('una carpeta listada con FindFirstFileEx',
    '\bFindFirstFileEx\s*\(',
    ['Lsp.Busqueda.pas/EntradasConDatos'],
    'EntradasConDatos (Lsp.Busqueda): EL enumerador de un nivel',
    '  H := FindFirstFileEx(PChar(P), FindExInfoBasic, @FD, FindExSearchNameMatch, nil, 0);');
  Regla('nombre de un .sdk',
    '\+\s*''\.sdk''',
    ['Lsp.Discovery.pas/NombreDeSdk'],
    'NombreDeSdk (fichero, clave del IDE, SDKName, sysroot: el mismo nombre; 1.16.0: 16 a mano)',
    '  F := TPath.Combine(Dir, Nombre + ''.sdk'');');
  Regla('un campo de conexion de un perfil',
    'TagValue\s*\(.*''Profile_(?:host|port|platform|password)''',
    ['Lsp.Discovery.pas/CamposDePerfil'],
    'CamposDePerfil: UN lector del host, el puerto, la plataforma y la contrasena de un perfil (2.4 de la' +
    ' 1.18.0: doce a mano en tres unidades)',
    '  H := TagValue(Xml, ''Profile_host'');');
  Regla('.sdk leido a mano',
    'EndsWith\(''\.sdk''\)',
    ['Lsp.Discovery.pas/NombreDeSdk', 'Lsp.Discovery.pas/NombreSinSdk'],
    'NombreSinSdk es la inversa; "es un .sdk" se pregunta al nombrador',
    '  if not S.ToLower.EndsWith(''.sdk'') then S := S;');
  // sin la comilla de cierre: 'Default_Linux64' entero (el ESCRITOR de get-sdk) no lo cazaba la forma con la comilla
  // pegada, y se quedo fuera del nombrador (Fable, revision de la 1.22.2) (el mismo nombre de valor es el del perfil
  // por defecto en RemoteProfiles: 24-oct-2026)
  Regla('el SDK por defecto del IDE a mano',
    '^(?!\s*PREFIJO_POR_DEFECTO\s*=).*''Default_',
    [],
    'ValorPorDefectoDePlataforma y PlataformaDeValorPorDefecto (Lsp.Discovery, 1.22.2): el nombre del val' +
    'or de lo que el IDE tiene por defecto para una plataforma (PlatformSDKs, RemoteProfiles) se componia' +
    ' en el build y se leia con otro StartsWith en paserver (P7 de Opus 5.5)',
    '  R.WriteString(''Default_Linux64'', NombreDeSdk(S));');
  // las subclaves de una clave del registro: la del IDE por SU lector; la enumeracion de las versiones (una vista de
  // cada colmena) y los contenedores de delphi_test (otra clave, no del IDE), aparte
  Regla('las subclaves de una clave a mano',
    '\.GetKeyNames\s*\(',
    ['Lsp.Discovery.pas/IdeSubclaves', 'Lsp.Discovery.pas/CollectRoot',
     'Lsp.Sandbox.pas/PurgaContenedoresHuerfanos'],
    'IdeSubclaves (Lsp.Discovery, 1.22.2): las plataformas de la biblioteca, los SDK asentados y los perf' +
    'iles remotos se leian a mano en cuatro sitios de dos unidades (Fable)',
    '  R.GetKeyNames(L);');
  // la lista de raices de una negativa: LA de GUARD-002 y WS-022 (RaicesDisponibles: las que se alcanzan, las de
  // solo lectura marcadas). GUARD-021 y GUARD-039 la componian con un Join de todas las de escritura (Fable,
  // revision de la 1.22.2)
  Regla('la lista de raices de una negativa a mano',
    'MsgFmt\s*\(.*\bJoin\s*\([^)]*Roots',
    [],
    'RaicesDisponibles (Lsp.Guard): un mensaje nombra las raices por ella',
    '  Exit(MsgFmt(SR_X_FMT, [P, string.Join('' | '', WorkspaceRoots)]));');
  // el comodin de una lista blanca del operador: '*', 'all' o '0.0.0.0', UNO para las cuatro listas (RemoteHosts y
  // RemoteRunProjects lo admitian, cada una el suyo; GitRemotes y AdbAllowedDevices no)
  Regla('el comodin de una lista blanca a mano',
    '''0\.0\.0\.0''|SameText\([^)]*''all''\)',
    ['Lsp.Settings.pas/EsComodinDeLista'],
    'EsComodinDeLista (Lsp.Settings, 1.22.2; censo de Fable R18, David: "comodin para todas")',
    '  if SameText(E.Trim, ''all'') then Exit;');
  Regla('el manifiesto de despliegue a mano',
    '''\.deployproj''',
    ['Lsp.Extensiones.pas/*'],
    'EXT_MANIFIESTO, EsManifiesto y ManifiestoDe (Lsp.Extensiones, 1.22.2): tres compositores y tres reco' +
    'nocedores lo escribian a mano en el build, la mudanza y config',
    '  F := TPath.ChangeExtension(D, ''.deployproj'');');
  // tambien con la barra delante ('\__delphi-temp\', la forma de los saltos de Lsp.References): esa no la veia y una
  // tercera copia asi entraba sin que nadie la viera (P10 de la revision de Opus 5.5). Sin excepciones desde la
  // forma 9 de la 1.26: los saltos de Lsp.References componen con los nombradores
  Regla('__delphi-temp',
    '''\\?__delphi-temp',
    ['Lsp.Casa.pas/TempFolderName'],
    'la casa del servidor tiene UN nombrador',
    '  if ContainsText(P, ''\__delphi-temp\'') then');
  // las copias muertas del IDE por su nombre: tres formas a mano en la puerta de escribir, la segunda barrera de
  // delphi_edit y el buscador de fuentes (A10 de la 1.23); los nombres viven en Lsp.Guard
  Regla('las copias muertas del IDE por su nombre',
    '^(?!\s*CARPETA_(?:HISTORIA|RECUPERACION)_DEL_IDE\s*=).*''\\?__(?:history|recovery)',
    [],
    'EnCopiaDelIde y CARPETA_HISTORIA_DEL_IDE / CARPETA_RECUPERACION_DEL_IDE (Lsp.Guard)',
    '  if P.Contains(''\__history\'') then');
  // las barras de una ruta cambiadas a mano: ExtractFileDir, StartsWith('\\') y una clave solo ven la '\', y cada
  // sitio decidia por su cuenta si normalizar (A40 de la 1.23, medido: 'C:/x/__history/U.pas' no era una copia del
  // IDE ni '//h/s/x' un UNC; eran 42 sitios a mano). Partir por las dos barras (Split(['\', '/'])) no es esto
  Regla('las barras de una ruta cambiadas a mano',
    'Replace\(\s*''/''\s*,\s*(?:''\\''|PathDelim)\s*\)|Replace\(\s*(?:''\\''|PathDelim)\s*,\s*''/''\s*\)',
    ['Lsp.NetDrives.pas/ConBarrasDeWindows', 'Lsp.NetDrives.pas/ConBarrasNormales'],
    'ConBarrasDeWindows / ConBarrasNormales (Lsp.NetDrives, A40 de la 1.23)',
    '  P := APath.Trim.Replace(''/'', ''\'');');
  // una subida por carpetas a mano: su marca es la parada en la raiz ("el padre es el mismo"), que cada bucle
  // escribia a su modo - once, con tres topes distintos para la misma busqueda y ExtractFileDir en unos (que de
  // \\host\recurso sube a \\host) y GetDirectoryName en otros (A11 de la 1.23)
  Regla('una subida por carpetas a mano',
    'SameText\(\s*(?:Padre|Parent)\s*,|GetDirectoryName\((\w+)\)\s*(?:<>|=)\s*\1\b|\b(\w+)\s*(?:<>|=)\s*(' +
    '?:TPath\.GetDirectoryName|ExtractFileDir)\(\s*\2\s*\)|ExtractFileDir\((\w+)\)\s*(?:<>|=)\s*\3\b',
    ['Lsp.Rutas.pas/Ancestros'],
    'Ancestros y NIVELES_DE_SUBIDA (Lsp.Rutas, A11 de la 1.23): la subida es una y cada uno para donde su' + ' juez diga',
    '  if (Padre = '''') or SameText(Padre, D) then Break;');
  // el marco de un designer por su extension: un .dfm de un modulo de datos de FMX (su CLASSGROUP) es FMX, y layout
  // lo media con la VCL (A13 de la 1.23)
  // (el filtro de ficheros del lint de estilos fue casa hasta C5 del cierre de la 1.26: TieneExtension)
  Regla('el marco de un designer por su extension',
    '(?:EndsWith|SameText|MatchText|MatchStr)\([^;]*''\.(?:dfm|fmx)''',
    ['Lsp.DesignerForma.pas/EsDesignerFmx', 'Lsp.DesignerForma.pas/EsDesignerVcl'],
    'EsDesignerFmx / EsDesignerVcl (Lsp.DesignerForma, A13 de la 1.23)',
    '  if APath.EndsWith(''.dfm'', True) then Exit(''vcl'');');
  // la negativa de un nombre que no es una plataforma: cinco textos y cinco codigos para el mismo hecho
  // (delphi_config cuatro, la puerta del build uno; A14 de la 1.23)
  Regla('la negativa de una plataforma compuesta a mano',
    '^(?!\s*SR_PLATAFORMA_NO_VALIDA_FMT\s*=).*SR_PLATAFORMA_NO_VALIDA_FMT',
    ['Lsp.Dproj.pas/NegativaDePlataforma'],
    'NegativaDePlataforma (Lsp.Dproj, A14 de la 1.23)',
    '  Exit(MsgFmt(SR_PLATAFORMA_NO_VALIDA_FMT, [V, KnownPlatformsList]));');
  // una linea comparada con un ancla a mano: eran cinco comparaciones con tres reglas (el ancla de una linea de
  // Pascal contaba el final exacto, la de texto y los bloques lo recortaban: la misma linea casaba en un bloque y
  // sola no; A15 de la 1.23)
  Regla('una linea comparada con un ancla a mano',
    '(?i)(?:\.Trim|\bTrim\([^()]*\))\s*(?:<>|=)\s*(?:Trim\(\s*)?\w*(?:Old|Ancla|Anchor)\w*',
    ['Lsp.Patch.pas/LineaEsLaDelAncla'],
    'LineaEsLaDelAncla (Lsp.Patch, A15 de la 1.23): los blancos de los dos extremos no cuentan',
    '      if ALines[I + J].Trim <> AOldLines[J].Trim then');
  // la negativa de un ancla repetida, o de un atline que no es ninguna: delphi_textedit decia lo mismo con otros dos
  // codigos (TEXT-009 y TEXT-002; A15 de la 1.23)
  // (y su LECTOR, que la reconoce sin componerla: la tanda lo pregunta para decir que la otra copia la escribio una
  // entrada anterior; informes de Fable, 27-nov-2026)
  Regla('la negativa de un ancla repetida compuesta a mano',
    '(?i)^(?!\s*SR_EDIT_(?:ANCLA_NO_UNICA|LINEA_ESTA_ESE_ANCLA)_FMT\s*=).*SR_EDIT_(?:ANCLA_NO_UNICA|LINEA' +
    '_ESTA_ESE_ANCLA)_FMT',
    ['Lsp.Patch.pas/LineaElegida', 'Lsp.Patch.pas/EsAnclaQueNoEsUnica'],
    'LineaElegida (Lsp.Patch, A15 de la 1.23); EsAnclaQueNoEsUnica la reconoce',
    '      Exit(MsgFmt(SR_EDIT_ANCLA_NO_UNICA_FMT, [Length(Matches), S.Trim]));');
  // el componente que no esta en un form: get tenia su negativa (DSGN-017, sin los nombres) y los comandos que
  // escriben otra (DSGN-078); A16 de la 1.23
  Regla('la negativa de un componente que no esta compuesta a mano',
    '^(?!\s*SR_DESIGNER_COMPONENTE_NO_ESTA_FMT\s*=).*SR_DESIGNER_COMPONENTE_NO_ESTA_FMT',
    ['Lsp.DesignerEdit.pas/ComponenteQueNoEsta'],
    'ComponenteQueNoEsta (Lsp.DesignerEdit, A16 de la 1.23)',
    '  Exit(MsgFmt(SR_DESIGNER_COMPONENTE_NO_ESTA_FMT, [N, F, '''', '''']));');
  // el anuncio de una captura: cada tool lo componia, con su tamano en 'size' (adb) o en 'screenshotBytes' (desktop,
  // designer); A20 de la 1.23
  Regla('el anuncio de una captura compuesto a mano',
    'AddPair\(\s*''screenshot(?:Bytes)?''',
    ['Lsp.InlineImages.pas/DeliverCapture'],
    'DeliverCapture (Lsp.InlineImages, A20 de la 1.23): la ruta solo si es del agente, y screenshotBytes',
    '      Return.AddPair(''screenshotBytes'', TJSONNumber.Create(TFile.GetSize(F)));');
  // el valor de un enumerado o de un conjunto juzgado dos veces, con pistas distintas (S19, A32 de la 1.23)
  Regla('el juicio de un enumerado o un conjunto a mano',
    '^(?!\s*SF_DSGN_(?:NO_ES_VALOR|ES_UN_SET|NO_ES_ELEMENTO)_FMT\s*=).*SF_DSGN_(?:NO_ES_VALOR|ES_UN_SET|N' +
    'O_ES_ELEMENTO)_FMT',
    ['Lsp.DesignerMeta.pas/JuzgaMiembros'],
    'JuzgaMiembros (Lsp.DesignerMeta, A32 de la 1.23)',
    '      Exit(MsgFmt(SF_DSGN_NO_ES_VALOR_FMT, [V, T, string.Join('', '', M)]));');
  // un booleano que lee msbuild comparado con 'true' a mano: msbuild toma tambien on, yes, !false... (A33 de la
  // 1.23). El <Platform> activo es del IDE, no de msbuild: su lector es su casa
  Regla('un booleano de msbuild comparado a mano',
    '(?i)SameText\(\s*(?:EffectiveProperty|ValorDeTramo)\([^;]*,\s*''(?:true|false)''\s*\)',
    ['Lsp.Dproj.pas/PlataformasDelBloque'],
    'EsVerdadDeMsbuild (Lsp.Dproj, A33 de la 1.23)',
    '  if SameText(EffectiveProperty(Xml, ''UsePackages'', P, C), ''true'') then');
  // la palabra que devuelve un valor a lo de por defecto: none/default en set-sdk y set-profile, default/reset en
  // set-output (S31, A37 de la 1.23)
  Regla('la palabra que quita un valor a mano',
    '(?i)(?:SameText|MatchText)\([^;]*''none''[^;]*''default''|(?:SameText|MatchText)\([^;]*''default''[^;]*''re' +
    'set''',
    ['Mcp.Tools.Config.pas/EsPalabraQueQuita'],
    'EsPalabraQueQuita (Mcp.Tools.Config, A37 de la 1.23)',
    '  Quitar := SameText(Sdk, ''none'') or SameText(Sdk, ''default'');');
  // la codificacion de un fichero nuevo elegida a mano: tres reglas (delphi_create, el create de un changeset - que
  // escribia un .dproj SIN BOM - y los de las dos tools de edicion); A21 de la 1.23. (La respuesta de delphi_create
  // la nombraba; desde el cierre de la 1.34 la MIDE del disco, EtiquetaEnDisco, y su casa salio de la fila: la deuda
  // encoge)
  Regla('la codificacion de un fichero nuevo elegida a mano',
    '\bNewFileEncName\b',
    ['Lsp.Deteccion.pas/EncDeFicheroNuevo'],
    'EncDeFicheroNuevo (Lsp.Deteccion, A21 de la 1.23)',
    '  Enc := NewFileEncName;');
  // (P8 del cierre de la 1.34: once sitios componian a mano la clase de la raiz de un designer)
  Regla('la clase de la raiz de un designer a mano',
    '([''\"])T\1\s*\+\s*A?\w',
    ['Lsp.Pascal.pas/ClaseDeRaiz'],
    'ClaseDeRaiz y su inversa NameDeClaseDeRaiz (Lsp.Pascal, P8 del cierre de la 1.34)',
    '  C := ''T'' + AName;');
  // (B6 del revisor de baterias de la 1.34) el arnes (mc.mientras_se_genera) repite una llamada mientras DSGN-051 la
  // ABRA, lo que solo es seguro si la tool no escribio: la negativa de la tabla se LEE solo donde se decide ANTES de
  // escribir. Una tool que la devolviera tras escribir escribiria dos veces en cada bateria
  Regla('la negativa de la tabla del disenador leida',
    '\bA?Falta\.Negativa\b(?!\s*:=)',
    ['Lsp.DesignerEdit.pas/PonTabla', 'Mcp.Tools.Designer.pas/MetaClassInfo', 'Mcp.Tools.Designer.pas/PropInfo',
     'Mcp.Tools.Designer.pas/LintForm'],
    'PonTabla, MetaClassInfo, PropInfo y LintForm: antes de escribir (el arnes repite lo que abre DSGN-05' + '1)',
    '  Result := Falta.Negativa;');
  // el nombre de una codificacion escrito a mano: V208 de la 1.23, que nunca paso a una lista; el repaso del vault
  // del 6-nov lo hallo en siete sitios ('utf8' o 'utf8-bom' compuestos a mano, y uno pasado al lector para sacar la
  // clase que ya era ekUtf8Bom)
  Regla('el nombre de una codificacion escrito a mano',
    '''utf(?:8(?:-bom)?|16-[lb]e|32-[lb]e)''',
    ['Lsp.Codificacion.pas/EncName', 'Lsp.Codificacion.pas/EncKindOf'],
    'EncName y su inversa EncKindOf (Lsp.Codificacion)',
    '  Result.FEnc := ''utf8-bom'';');
  // el salto que pide el agente traducido a mano: cinco SameText(..., 'lf') en los dos create (S1, A38)
  Regla('el salto que pide el agente traducido a mano',
    '(?i)SameText\([^;]*Eol[^;]*''lf''\s*\)',
    ['Lsp.Lineas.pas/SaltoPedido'],
    'SaltoPedido junto a EolDesconocido (Lsp.Lineas, A38 de la 1.23)',
    '  if SameText(A.Eol, ''lf'') then');
  // la carpeta que nombra quien llama y es un fichero: list y package lo decian a mano con el nombre de list, y
  // projects contestaba que no existia (W1, A17 de la 1.23)
  Regla('la carpeta que es un fichero dicha a mano',
    '\bSR_LIST_IS_FILE_FMT\b',
    ['Mcp.Tools.Workspace.pas/CarpetaQueNoEs'],
    'CarpetaQueNoEs (Mcp.Tools.Workspace, A17 de la 1.23)',
    '      Exit(MsgFmt(SR_LIST_IS_FILE_FMT, [Dir]))');
end;

procedure Reglas3;
begin
  // "es un paquete" por la extension: dcc decide por la cabecera (un .dpr que empieza por package da un .bpl, medido
  // el 24-oct-2026); tres sitios miraban '.dpk' y un programa .dpk recibia un requires (A30)
  Regla('un paquete juzgado por su extension',
    '(?i)SameText\([^;]*GetExtension\([^;]*\)\s*,\s*''\.dpk''\s*\)',
    [],
    'EsFuenteDePaquete (Lsp.Pascal, A30 de la 1.23)',
    '  EsPaquete := SameText(TPath.GetExtension(Dpr), ''.dpk'');');
  // una extension comparada con el LOCALE (MatchText, IndexText, AnsiSameText): daba por '.pas' un 'nota.pa' +
  // U+02E2 y por proyecto un 'x.dpr' + U+1D3C + 'j', y delphi_textedit los negaba (123 caracteres asi, medido el
  // 2-nov-2026, forma 25 de la 1.26). SameText contra una extension ASCII dice lo mismo que NTFS (medido) las
  // ordenes de red de delphi_git como lista a mano: estaban en cuatro sitios, y la de la puerta del remoto
  // (RemotoDenegado) es la que decide que orden se juzga por su remoto: una orden de red nueva sin apuntar ahi
  // saldria sin la lista blanca (forma 2 de la 1.26). La de GitLinea es otra pregunta (las que aceptan --no-recurse-
  // submodules)
  Regla('las ordenes de red de git a mano',
    '(?:MatchText|IndexText|AnsiMatchText)\s*\(\s*[\w.()]+\s*,\s*\[\s*''(?:clone|pull|fetch|push|ls-remote' +
    ')''\s*,\s*''(?:clone|pull|fetch|push|ls-remote)''',
    ['Lsp.Args.pas/EsOrdenDeRed', 'Mcp.Tools.Git.pas/GitLinea'],
    'EsOrdenDeRed (Lsp.Args, forma 2 de la 1.26)',
    '    if MatchText(Cmd, [''pull'', ''fetch'', ''push'', ''ls-remote'']) then');
  // la clausula uses NUEVA compuesta a mano ('uses', salto, dos espacios, entradas): la escribian los dos llamadores
  // de EstrenaClausula, que la inserta (forma 3 de la 1.26). Las plantillas de Lsp.Scaffold son esqueletos enteros
  // ...y su forma en linea (' uses A, B;' pegada a la palabra de una unit de una linea), que se quedo a mano al lado
  // de su llamada y la regex no veia: blancos dentro del literal (C3 del revisor del cierre de la 1.26) (y las de un
  // paquete, contains y requires, que tambien componian a mano sus dos escritores: D9 del revisor del paisaje de la
  // 1.28)
  Regla('una clausula uses nueva compuesta a mano',
    '''(?:uses|contains|requires)''\s*\+\s*\w+\s*\+\s*''  ''|''\s+uses\s+''\s*\+',
    ['Lsp.ClausulaUses.pas/EstrenaClausula'],
    'EstrenaClausula (Lsp.ClausulaUses): el escritor de una clausula uses nueva y su forma, la del IDE',
    '    EstrenaClausula(AText, FinLinea, ''uses'' + NL + ''  '' + string.Join('', '', AFaltan) + '';'');');
  // (y las otras dos formas de juzgar el final de un nombre con el locale: EndsWith con IgnoreCase y EndsText,
  // CompareString del usuario; las vio el revisor del cierre de la 1.26, C5)
  // (y una constante EXT_ de la casa: EsManifiesto y el lector de la cache de estilos se le escapaban, A6 del
  // revisor del paisaje de la 1.28)
  // los nombres de DENTRO de un .chm (ITSS): no son del disco, y su juez es el del archivo
  Regla('una extension juzgada con el locale',
    '\b(?:(?:Ansi)?(?:MatchText|IndexText)|AnsiSameText|AnsiCompareText)\s*\(\s*(?:TPath\.GetExtension|Ex' +
    'tractFileExt)\b|\.EndsWith\(\s*(?:''\.\w+''|EXT_\w+|\w*_EXT\b)\s*,\s*True\s*\)|\bEndsText\(\s*(?:''\.|\' +
    'w*_EXT\b|EXT_\w+)',
    ['Lsp.Docs.pas/*'],
    'TieneExtension (Lsp.Rutas, forma 25 de la 1.26): la extension como la compara NTFS (RutaEnLista)',
    '  Result := MatchText(TPath.GetExtension(APath), SOURCE_EXTS);');
  // un perfil o un SDK del IDE (ficheros .profile y .sdk de su carpeta) elegido con el locale: la lista sale de
  // TListaDeRutas, el juez de NTFS, y el elector la recorria con MatchText/IndexText (C5 del cierre de la 1.26)
  Regla('un perfil o un SDK del IDE elegido con el locale',
    '\b(?:MatchText|IndexText|AnsiSameText|AnsiIndexText)\(\s*[^;]*?(?:Sdk|Perfil|Profile)',
    [],
    'IndiceDeRuta / RutaEnLista (Lsp.Rutas): el nombre de un fichero del IDE como lo compara NTFS',
    '  if MatchText(AProfile.Trim, Sirven) then');
  // un nombre que juzga WINDOWS (un fichero de gobierno del vault, un dispositivo reservado) comparado con el
  // locale: en un Windows turco 'vault-instructions.md' no era VAULT-INSTRUCTIONS.md para el juez y si para el
  // disco, y un agente reescribia las instrucciones del servidor (revisor del paisaje de la 1.28, J7) el temporal de
  // una sustitucion escrito fuera de su nucleo: AtomicWrite, el escritor de casi toda la jaula, lo dejaba suelto si
  // la escritura fallaba (disco lleno) y su gemelo EscribeBytes lo borraba (revisor del paisaje de la 1.28, J8).
  // Coloca escribe el suyo con su finally
  Regla('un temporal de sustitucion escrito fuera de su nucleo',
    'WriteAllBytes\(\s*Tmp\b',
    ['Lsp.Puertas.pas/SustituyePorBytes', 'Lsp.Puertas.pas/Coloca'],
    'SustituyePorBytes (Lsp.Puertas): temporal, escritura y renombre, y a medias no se queda',
    '  TFile.WriteAllBytes(Tmp, B);');
  Regla('un nombre de Windows juzgado con el locale',
    '\b(?:Ansi)?(?:MatchText|IndexText|SameText)\s*\([^;]*(?:\bVAULT_(?:REGLAS|INDICE|GUIA_ESCRITURA|INST' +
    'RUCCIONES)\b|''CONIN\$'')',
    [],
    'RutaEnLista (Lsp.Rutas): el nombre como lo compara NTFS',
    '  Result := MatchText(ANombre, [VAULT_REGLAS, VAULT_INDICE]);');
  // LA gramatica de los condicionales de Pascal (que nombre abre, cambia de rama o cierra): estaba en las constantes
  // de Lsp.ProjectUnits y en linea en el evaluador de Lsp.Preproceso (forma 4 de la 1.26). No hay juez (ni dcc ni el
  // motor dicen que nombres abren un condicional): gramatica PROPIA, UNA. TextoActivoEn distingue IFDEF de IFNDEF
  // porque EVALUA la condicion que abre
  Regla('los nombres de los condicionales de Pascal a mano',
    '''(?:IF|ELSE|IFDEF|IFNDEF|IFOPT|ELSEIF|ENDIF|IFEND)''',
    ['Lsp.Pascal.pas/CondicionalDe', 'Lsp.Preproceso.pas/TextoActivoEn'],
    'CondicionalDe (Lsp.Pascal, forma 4 de la 1.26): que hace con su bloque cada directiva condicional',
    '    else if MatchText(D.Nombre, [''ENDIF'', ''IFEND'']) then');
  // ...y su gemela de las directivas de FICHERO (I, R, L): la tenian a mano la mudanza y la puerta del build, el
  // evaluador de ramas y las vistas de un form (C12 del cierre de la 1.26). Los nombres de una letra no se buscan
  // (son de todo); quien copia la lista copia los largos
  Regla('los nombres de las directivas de fichero a mano',
    '''(?:INCLUDE|RESOURCE|LINK)''',
    ['Lsp.Pascal.pas/DirectivaDeFicheroDe'],
    'DirectivaDeFicheroDe (Lsp.Pascal): que fichero nombra una directiva de fichero',
    '    if MatchText(X.Nombre, [''R'', ''RESOURCE'']) then');
  // LA gramatica de las secciones de una clase (C7 del cierre de la 1.32.0): que palabra es una visibilidad, como se
  // escribe y en que orden van. No hay juez (el compilador no se pregunta): gramatica PROPIA, UNA. La tenian el
  // lector de clases (EsVisibilidad, con 'strict' aparte) y el insert de un metodo ('published' a mano)
  // otra palabra: el cacheScope del protocolo MCP, no una seccion de una clase
  Regla('las palabras de visibilidad de una clase a mano',
    '''(?:strict\s+)?(?:private|protected|public|published|automated)''',
    ['Lsp.PascalDecl.pas/VisibilidadDePalabra', 'Lsp.PascalDecl.pas/PalabraDeVisibilidad',
     'MCPServer.JsonRpcProcessor.pas/TMCPJsonRpcProcessor.AnotaModerno'],
    'VisibilidadDePalabra, su inversa PalabraDeVisibilidad y RangoDeSeccion (Lsp.PascalDecl): la palabra ' +
    'de una seccion, como la escribe el IDE y donde va',
    '    if Vis = ''published'' then');
  // LA gramatica de una cadena que NOMBRA codigo (RENAME-051, 1.33): que literal es un nombre que el codigo busca al
  // ejecutar (FindComponent('X'), FindType('Unidad.TX'), una lista 'A;B') y cual es prosa que lo nombra. No hay juez
  // (ni dcc ni el IDE saben que cadena se busca por nombre): gramatica PROPIA, UNA
  Regla('la forma de una cadena que nombra codigo, a mano',
    'Split\(\[\s*'','',\s*'';'',\s*''\|''\s*\]\)',
    ['Lsp.Pascal.pas/CadenaQueNombra'],
    'CadenaQueNombra (Lsp.Pascal, 1.33): una cadena que ES un nombre de codigo frente a la prosa que lo n' + 'ombra',
    '    for var T in S.Split(['','', '';'', ''|'']) do');
  // QUE 'on E:' declara su nombre y que manejador de un except contiene un uso (la revision de los jueces de la
  // 1.38): el motor da el 'on E:' anterior y su arbol de simbolos no los lleva (52 de los 903 de este servidor son
  // un segundo con el mismo nombre). No hay juez que acierte: gramatica PROPIA, UNA
  Regla('el ''on E:'' de un except leido a mano',
    '''[^''\n]*\bon\\s\+',
    ['Lsp.References.pas/DeclaraSuForma', 'Lsp.References.pas/ManejadorQueContiene'],
    'DeclaraSuForma y ManejadorQueContiene (Lsp.References, 1.38): donde se declara el nombre de un on E:' +
    ' y que manejador contiene un uso',
    '    if TRegEx.IsMatch(Linea, ''(?i)^\s*on\s+E\s*:'') then');
  // LO QUE COMPILA un proyecto es su <MainSource>, no el fuente de su nombre: cinco lectores preguntaban a DprDe (el
  // NOMBRE del .dproj) y un .dproj con <MainSource>Otro.dpk</MainSource> sin AppType dejaba su .bpl y su .dcp en las
  // carpetas globales del IDE (R1 de los revisores de la 1.33, medido con dcc64). DprDe es el respaldo de
  // FuentesDelProyecto, y el del motor para un MainSource que resuelve fuera de las raices (V160c de la 1.23.1) "eso
  // no es un proyecto" (CFG-033): de una CARPETA, lo que lleva dentro. Lo decian a mano cuatro puertas y una carpeta
  // no nombraba su .dproj (D12 de los revisores de la 1.33)
  Regla('la negativa de que no es un proyecto a mano',
    '\bSR_UNIT_PROJECT_EXT_FMT\b',
    ['Lsp.Guard.pas/NoEsProyecto'],
    'NoEsProyecto (Lsp.Guard, 1.33): de una carpeta, el LSP-016 que nombra sus .dproj',
    '    Exit(MsgFmt(SR_UNIT_PROJECT_EXT_FMT, [N]));');
  // deshacer las comillas dobles de un literal Pascal: estaba en cuatro sitios (D11 de los revisores de la 1.33)
  Regla('las comillas dobles de un literal Pascal a mano',
    '''''''''''''\s*,\s*''''''''',
    ['Lsp.Pascal.pas/DeshazComillasDobles'],
    'ContenidoDeCadena / DeshazComillasDobles (Lsp.Pascal, 1.33): el literal como lo lee el compilador',
    '  S := StringReplace(S, '''''''''''', '''''''', [rfReplaceAll]);');
  // las lineas del juez del orden y de lo leido, cada una con UN escritor (F9 de los revisores de la 1.33: ORDER=
  // tenia tres y el recorrido de ORDER= y ALIGNED= estaba dos veces con su prefijo a mano)
  Regla('una linea del juez del orden del ayudante a mano',
    '\bResponde\(\s*FR_(?:SCALE|ALIGNED|ORDER|UNSTORED|BYCODE|PARENT_OF|REQUIRES|NOT_ASKED|WRITTEN|READ|I' +
    'GNORED|SUBSTITUTED|PARTIAL|UNAPPLIED|LINE|NOT_LOADED)\b',
    ['FormRender.Comun.pas/RespondeEscala', 'FormRender.Comun.pas/RespondeAlineados',
     'FormRender.Comun.pas/RespondeOrden', 'FormRender.Comun.pas/EscribeComoElIde',
     'FormRender.Comun.pas/RespondeLoLeido', 'FormRender.Comun.pas/ConvierteComoElIde',
     'FormRender.Comun.pas/RespondeFallo', 'FormRender.Comun.pas/RespondeIgnorada'],
    'RespondeEscala, RespondeAlineados, RespondeOrden, EscribeComoElIde, RespondeLoLeido, ConvierteComoEl' +
    'Ide y RespondeFallo (FormRender.Comun, F9 de la 1.33); IGNORED=, por RespondeIgnorada (1.38)',
    '      Responde(FR_ORDER, ListaDelComponente(P + C.Name, O));');
  // ...y las del conversor de estilos (SC_), las que lee Lsp.Styles
  Regla('una linea del conversor de estilos a mano',
    '\bSC_(?:SHADOWED|IGNORED)\s*\+',
    ['DelphiStyleConvert.dpr/Pisados', 'DelphiStyleConvert.dpr/Check'],
    'Pisados y Check (DelphiStyleConvert, F9 de la 1.33)',
    '  Writeln(SC_IGNORED + L);');
  // el texto de un fuente con los lugares del motor, leido a mano: su casa es TLspClient.LoadSourceText (P3 de los
  // revisores de la 1.33: delphi_definition lo leia en tres sitios). El generador de la tabla del disenador lee las
  // fuentes de la biblioteca del IDE y no es del motor
  Regla('el texto de un fuente del motor leido a mano',
    '\bLeeTexto\([^;]*\bLUGARES_DEL_MOTOR\b',
    ['Lsp.DesignerMetaGen.pas/TGenerador.LeeFuente'],
    'TLspClient.LoadSourceText / LoadSourceCode (Lsp.Client)',
    '    L := LeeTexto(APath, LUGARES_DEL_MOTOR);');
  // el borde de un identificador entero escrito a mano (P6 de los revisores de la 1.33: references, delphi_search y
  // el uses de un .dpr)
  Regla('el borde de un identificador entero a mano',
    '\(\s*\w+\s*=\s*1\s*\)\s*or\s+not\s+EsCaracterDeIdent\(|or\s+not\s+EsCaracterDeIdent\(\w+\[\w+\s*\+\s' + '*\w+',
    ['Lsp.Pascal.pas/EsIdentificadorEnteroEn'],
    'EsIdentificadorEnteroEn (Lsp.Pascal, 1.33)',
    '      if ((P = 1) or not EsCaracterDeIdent(L[P - 1])) then');
  // el nombre de un componente comparado con el pliegue de A-Z (F6 de los revisores de la 1.33)
  Regla('el nombre de un componente comparado con SameText',
    '\bSameText\(\s*\w+\.(?:Ruta|Componente)\b(?!\[)|\bSameText\([^;)]*,\s*\w+\.(?:Ruta|Componente)\s*\)',
    [],
    'MismoIdentificador (Lsp.Pascal): como compara Pascal sus nombres',
    '    if SameText(C.Ruta, ANombre) then');
  // la etiqueta charset= de un texto leida a mano (F8 de los revisores de la 1.33: delphi_api y la ayuda)
  Regla('una etiqueta charset leida a mano',
    '''charset=?''',
    ['Lsp.Codificacion.pas/SiguienteCharset'],
    'SiguienteCharset (Lsp.Codificacion, 1.33)',
    '  P := Pos(''charset='', SinMayusculas(ATipo));');
  // el nombre de quien llama por HTTP, nunca el vacio del operador: estaba tres veces (J5 de los revisores de la
  // 1.33)
  Regla('una identidad que podria ser la del operador, a mano',
    ':=\s*IdentidadPropia\b',
    ['Lsp.Identidad.pas/NuncaElOperador'],
    'NuncaElOperador (Lsp.Identidad, 1.33): el suyo o su identidad propia, nunca el vacio',
    '    TCurrentAgent := IdentidadPropia;');
  Regla('lo que compila un proyecto, por su nombre a mano',
    '(?<!function )\bDprDe\(',
    ['Lsp.Dproj.pas/FuentesDelProyecto', 'Lsp.ConfigFabricator.pas/FabricateSettings'],
    'FuentesDelProyecto / FuentePrincipalDe (Lsp.Dproj, 1.33): su <MainSource>, como lo compila msbuild',
    '  Fuente := DprDe(ADprojPath);');
  // ...y lo que ABRE una directiva, llave-dolar o parentesis-asterisco-dolar: lo de ClasesPascal, que la mudanza de
  // un uses volvia a mirar a mano tras un comentario (C12 del cierre de la 1.26) (AbreDirectiva compone la apertura
  // con su marca desde el revisor del paisaje del cierre, que hallo el lector de directivas mirandola por indices:
  // la casa ya no tiene el literal)
  Regla('lo que abre una directiva de Pascal a mano',
    '''(?:\{|\(\*)\$''',
    [],
    'AbreDirectiva (Lsp.Pascal): LA forma de abrir una directiva, la del clasificador ClasesPascal',
    '  if Copy(T, P, 2).Equals(''{$'') then');
  // el trozo unico de la casa (FragmentoUnico) es un INGREDIENTE: cada formato que lo lleva tiene su nombrador, y
  // esas son sus casas. La carpeta nueva de una operacion estaba escrita a mano en cuatro sitios (la etapa de
  // delphi_test y la del .rc de estilos, la bajada del os-release de un target y la del sello de remote-run; forma
  // 11 de la 1.26). Por el nombre y no por '+ FragmentoUnico': dos de ellos partian la suma en dos lineas
  // el fichero -F de un commit la cola del id, que es la capacidad la identidad de una sesion sin nombre el
  // intermedio de una escritura atomica la caja que se llena al lado y entra de un renombre
  Regla('el trozo unico de la casa fuera de su nombrador',
    '\bFragmentoUnico\b',
    ['Lsp.Casa.pas/SelloUnico', 'Lsp.Casa.pas/CarpetaUnica', 'Lsp.Args.pas/NombreDeMensajeGit',
     'Lsp.Changeset.pas/ChangesetBegin', 'Lsp.Identidad.pas/IdentidadPropia',
     'Lsp.Puertas.pas/TemporalDeSustitucion', 'Lsp.FormRender.pas/CajaDePaquetes'],
    'CarpetaUnica (Lsp.Casa, forma 11 de la 1.26): la carpeta nueva de una operacion, ADentroDe\<prefijo>' + '<8 hex>',
    '  Tmp := ServerTempDir(''sdk-'' + FragmentoUnico);');
  // el "es mio" a mano: el agente de la llamada comparado con un dueno de la papelera o con la carpeta bajo una
  // raiz. Lo escribian tres sitios de la purga y el confinamiento (forma 15 de la 1.26); sin identidad (el operador)
  // nada es de otro, y la raiz misma (un nombre vacio) no es la carpeta de nadie
  // (C11 del cierre de la 1.26: tambien a la derecha, con <> y en otra variable, Who)
  Regla('el agente de la llamada comparado a mano',
    '\b(?:SameText|AnsiSameText|CompareText|SameStr)\s*\([^)]*\b(?:Me|Who|CurrentAgent|TCurrentAgent)\b|\' +
    'b(?:CurrentAgent|TCurrentAgent)\s*(?:=|<>)\s*[A-Za-z]|[A-Za-z]\w*\s*(?:=|<>)\s*(?:CurrentAgent|TCurr' +
    'entAgent)\b',
    ['Lsp.Identidad.pas/EsDelAgente'],
    'EsDelAgente y EsDeOtroAgente (Lsp.Identidad, forma 15 de la 1.26): el agente de la llamada por su no' + 'mbre',
    '  if (Owner <> '''') and not SameText(Owner, Me) then');
  // las PALABRAS del protocolo del nodo a mano: las ordenes que el servidor le da (Mcp.Tools.Desktop) y que leen sus
  // dos escritorios (Windows y Linux, McpDesktopNode), y la sesion del lanzador en su linea ___ENV (la escribe
  // McpRunJob, la leia Lsp.RemoteRun con un Substring(4)). Viven en NodeProtocolo.inc, que esta regla no recorre:
  // sin casa (forma 17 de la 1.26)
  Regla('las palabras del protocolo del nodo a mano',
    '''(?:(?:ventanas|escribe|texto|tecla|altab)''|win:)',
    [],
    'NodeProtocolo.inc (src\DesktopNode): NODO_ORDEN_* y JOB_ENV_WIN, la orden y la sesion por su nombre',
    '    Args := Args + [''tecla''] + Mods + [Code];');
  // la vista de CODIGO de un fuente que ve el motor, compuesta a mano: la leian asi la herencia y tres sitios de
  // references (forma 24 de la 1.26). Quien necesita ademas el texto entero lo lee y lo pasa por CodigoPascal
  Regla('la vista de codigo de un fuente del motor a mano',
    '\bCodigoPascal\(\s*(?:TLspClient\.)?LoadSourceText\(',
    ['Lsp.Client.pas/TLspClient.LoadSourceCode'],
    'TLspClient.LoadSourceCode (Lsp.Client, forma 24 de la 1.26): el fuente por la puerta del motor, sin ' +
    'comentarios',
    '      Vista.Text := CodigoPascal(TLspClient.LoadSourceText(APath));');
  // la negativa de escribir un fichero de PROYECTO por una tool de texto: estaba a mano en las tres puertas
  // (delphi_edit, delphi_textedit, delphi_changeset) y la del changeset solo negaba editar: un create de un .dproj
  // se escribia (C4 del revisor del paisaje del cierre de la 1.26)
  Regla('la negativa de un fichero de proyecto a mano',
    '\bSR_EDIT_FICHERO_DE_PROYECTO_FMT\b',
    ['Lsp.Extensiones.pas/ProyectoDenegado'],
    'ProyectoDenegado (Lsp.Extensiones): EL juez de las tres puertas que escriben texto',
    '  if EsRutaDeProyecto(P) then Exit(MsgFmt(SR_EDIT_FICHERO_DE_PROYECTO_FMT, [N]));');
  // los nombres de gobierno del vault a mano: estaban en cuatro sitios y la puerta de escritura conocia tres -
  // VAULT-INSTRUCTIONS.md, las instrucciones de TODOS los clientes, lo creaba un agente (V191)
  // la plantada: la de Mcp.Tools.Vault.VaultGovernance hasta el 30-oct-2026 (V191)
  Regla('un fichero de gobierno del vault nombrado a mano',
    '''(?:AGENTS-VAULT|AGENTS-VAULT-WRITE|MEMORY|VAULT-INSTRUCTIONS)\.md''',
    ['Mcp.Vault.Seed.pas/*'],
    'VAULT_REGLAS / EsFicheroDeGobierno (Mcp.Vault.Seed, V191 de la 1.23.1)',
    '  if SameText(Name, ''MEMORY.md'') then Exit(True);');
  // cualquier carpeta de copias por su nombre, no solo la nuestra: Lsp.References escondia como papelera una
  // segunda, de una tool que no es del servidor, y para todo lo demas era una carpeta (forma 9 de la 1.26). La
  // papelera es UNA, y quien la reconoce por el nombre pregunta a EsNombreDePapelera o EnPapelera
  Regla('__delphi-patch',
    '''\\?__[\w-]*-patch',
    ['Lsp.Casa.pas/*'],
    'BACKUP_SUB / TrashFolderName (Lsp.Casa desde el 8-oct-2026)',
    '  if ContainsText(P, ''\__delphi-patch\'') then');
end;

procedure Reglas4;
begin
  // el NOMBRE de una entrada comparado a mano con el de la papelera o la temporal: tres jueces distintos (SameText,
  // SameFileName, MatchText) en cuatro sitios, y MatchText con el locale no copiaba a la caja de delphi_test una
  // carpeta que NTFS separa de __delphi-temp (U+FE63 por el guion; forma 9 de la 1.26)
  Regla('el nombre de una carpeta del servidor juzgado a mano',
    '\b(?:Same(?:Text|FileName)|AnsiSameText|(?:Ansi)?MatchText|(?:Ansi)?IndexText|RutaEnLista)\s*\([^;]*' +
    '\b(?:TrashFolderName|TempFolderName|CarpetasDesechables|BACKUP_SUB)\b',
    ['Lsp.Casa.pas/EsNombreDePapelera', 'Lsp.Guard.pas/EsCarpetaDesechable'],
    'EsNombreDePapelera (Lsp.Casa) y EsCarpetaDesechable (Lsp.Guard), por el juez de NTFS (forma 9 de la ' + '1.26)',
    '        if SameText(Nombre, TrashFolderName) then');
  // la asignacion de un .pas (StyleLookup := ...;), que no es una linea de form
  Regla('StyleName o StyleLookup leidos con una regex',
    '''Style(?:Name|Lookup)\\s',
    ['Mcp.Tools.Styles.pas/LintStyles'],
    'LineaDePropiedad + LeeLiteralDeForm (2.2 de la 1.18.0: con una regex propia un ''card''#115''tyle'' se l' +
    'eia ''card'', el lint lo daba por estilo que falta)',
    '  M := TRegEx.Match(L, ''StyleName\s*=\s*''''([^'''']+)'''''');');
  // gramaticas de la casa DECLARADAS (CLAUDE.md, punto 6: donde no hay juez, UNA, con nombre y vigilada) LA
  // gramatica de una linea de ordenes de cmd (W37 de la 1.35): que nombre de msbuild cae en el programa, en un
  // argumento suelto o entre comillas (NombresDeUnaOrden), y que caracteres no pueden ir en cada uno. cmd no expone
  // su lector: gramatica PROPIA, UNA
  // la plantada: las dos gramaticas de una orden del build (W37 de la 1.35)
  Regla('los caracteres que cmd lee como orden, a mano',
    '''&''\s*,\s*''\|''\s*,\s*''<''\s*,\s*''>''',
    ['Lsp.Dproj.pas/OrdenDelBuildDenegada'],
    'NombresDeUnaOrden y OrdenDelBuildDenegada (Lsp.Dproj, W37 de la 1.35): donde cae cada nombre en una ' +
    'linea de cmd y que no puede llevar alli',
    '  if CharInSet(C, [''&'', ''|'', ''<'', ''>'']) then Exit;');
  // ...y que parametro de una tarea es el PROGRAMA que corre (ToolExe, ToolPath, ...Location): lo sabe el codigo
  // .NET de cada tarea, al que no se puede preguntar. Cuando corre una orden NO es propia: lo dice la Condition de
  // su target, por EvaluaCondicion (el interruptor del servicio Android estuvo a mano unas horas; David, 19-dic:
  // "cuidado con los hardcodeos, busca jueces")
  Regla('los parametros que nombran el programa de una tarea, a mano',
    '''Tool(?:Exe|Path)''|''InstallPackages''|EndsStr\(\s*''Location''',
    ['Lsp.Dproj.pas/NombresQueLleganAUnaOrden'],
    'NombresQueLleganAUnaOrden (Lsp.Dproj, W37 de la 1.35): las semillas de PROGRAMA de los targets',
    '  if SameText(A, ''ToolExe'') then Exit;');
  // ...los parametros de una tarea que ESCRIBEN o BORRAN una ruta (W40): el juez es el codigo de cada tarea
  Regla('los parametros que escriben o borran una ruta, a mano',
    '''StampFileName''|''MapFileName''',
    ['Lsp.Dproj.pas/EsRutaQueEscribe'],
    'EsRutaQueEscribe (Lsp.Dproj, W40 de la 1.35): las semillas de las escrituras de los targets',
    '  if SameText(A, ''StampFileName'') then Exit;');
  // ...los metadatos bien conocidos de msbuild que son una ruta (W40): gramatica de msbuild, documentada
  Regla('los metadatos de ruta de msbuild, a mano',
    '''relativedir''|''definingprojectdirectory''',
    ['Lsp.Dproj.pas/NombresEnUnaRuta'],
    'NombresEnUnaRuta (Lsp.Dproj, W40 de la 1.35): donde cae cada nombre en una ruta que componen los tar' + 'gets',
    '  if SameText(M, ''relativedir'') then Exit;');
  // ...y las tareas que COMPONEN la linea de su programa con sus atributos, con los que pasan tal cual (W44, medido
  // en la linea de dcc del log del build: -DA B parte en dos) ...y las carpetas donde dcc busca un {$R} relativo
  // (W42/H8: el ResourcePath que compone CodeGear.Delphi.Targets 139-145 con BRCC_OutputDir, DCC_ResourcePath y
  // DCC_TranslatedResourcePath, o redefinido tras los Import)
  Regla('las carpetas de recursos de dcc, a mano',
    '''DCC_TranslatedResourcePath''',
    ['Lsp.BuildRunner.pas/LecturasDelBuildDenegadas'],
    'LecturasDelBuildDenegadas (Lsp.BuildRunner, W42 de la 1.35): Recursos, las carpetas del {$R}',
    '  if SameText(N, ''DCC_TranslatedResourcePath'') then Exit;');
  Regla('las tareas que componen la linea de su programa, a mano',
    '''dcc''\s*,\s*''brcc32''',
    ['Lsp.Dproj.pas/NombresQueLleganAUnaOrden'],
    'NombresQueLleganAUnaOrden (Lsp.Dproj, W44 de la 1.35): QUE tareas se juzgan asi (DCC y BRCC32, las q' +
    'ue corren en todo build); COMO va cada argumento lo dice su juez, el TaskMetadata (ronda 6: la lista' +
    ' a mano de los crudos ya no esta)',
    '  if MatchStr(T, [''dcc'', ''brcc32'']) then Exit;');
  Regla('una mascara de fichero juzgada a mano',
    '\bHasValidFileNameChars\s*\(',
    ['Lsp.Busqueda.pas/EsMascaraValida'],
    'EsMascaraValida (Lsp.Busqueda): imita CheckGetFilesParameters, privado de la RTL; estaba en el recor' +
    'redor y en el lector del pattern de list y search (P1 de los revisores de la 1.35)',
    '  if not TPath.HasValidFileNameChars(Mascara, True) then');
  Regla('las extensiones que se leen en ANSI sin BOM',
    '''\.rc''\s*,\s*''\.ini''|''\.ini''\s*,\s*''\.rc''',
    ['Lsp.Extensiones.pas/EsDeLectorAnsi'],
    'EsDeLectorAnsi (Lsp.Extensiones): brcc32 y GetPrivateProfileString, medidos (Z2#8 de la 1.35); una s' +
    'egunda lista se olvidaria la extension que la primera aprenda',
    '  if TieneExtension(Ruta, [''.ini'', ''.rc'']) then');
  Regla('la linea de un item de una coleccion leida a mano',
    '''\^item',
    ['Lsp.DesignerBin.pas/*'],
    'PATRON_LINEA_DE_ITEM (Lsp.DesignerBin): LA regla de la linea que abre un item, la de LineasDeForm (r' +
    'evisores de la 1.35)',
    '  if TRegEx.IsMatch(T, ''^item(\s*\[\d+\])?$'') then');
  // (FormatDateTime no distingue mayusculas: 'YYYYMMDD' es el mismo formato)
  Regla('el nombre de la carpeta de un dia',
    '(?i)''yyyymmdd''',
    ['Lsp.Casa.pas/NombreDeDia'],
    'NombreDeDia: la carpeta del dia de la papelera y el limite de su purga (2.1f de la 1.18.0: a mano en' +
    ' TrashDayDir y en PurgeOldBackups)',
    '  D := FormatDateTime(''yyyymmdd'', Now);');
  Regla('reconocer la carpeta de un dia',
    '\\d\{8\}',
    ['Lsp.Casa.pas/EsCarpetaDeDia'],
    'EsCarpetaDeDia, el lector de NombreDeDia (2.1f de la 1.18.0: la purga y el restore la reconocian cad' +
    'a uno con su regex)',
    '  if TRegEx.IsMatch(N, ''^\d{8}$'') then');
  // otro programa: la carpeta del NODO, no la del servidor
  // otro programa: el ayudante mira a su lado, en la caja de paquetes
  Regla('la carpeta del servidor',
    '\b(?:ExtractFileDir|ExtractFilePath|TPath\.GetDirectoryName)\s*\(\s*ParamStr\s*\(\s*0\s*\)',
    ['Lsp.Casa.pas/ServerDir', 'McpDesktopNode.dpr/*', 'FormRender.Fmx.pas/AplicaEstilo'],
    'ServerDir: la casa tiene UN compositor (2.7 de la 1.18.0: LugaresProtegidos la escribia a mano)',
    '  D := ExtractFileDir(ParamStr(0));');
  Regla('la carpeta de los informes o del correo sin el workspace',
    '\bCarpetaDe(?:Informes|Mensajes)\b',
    ['Lsp.Casa.pas/*'],
    'BuzonDeInformes / BuzonDeMensajes: la carpeta del workspace la pone el token (8.5 de la 1.18.0, Davi' +
    'd: "la misma estructura separada por workspace"); quien usa la raiz ve lo de todos',
    '  D := TPath.Combine(CarpetaDeInformes, Agente);');
  // (y por Combine sobre la casa: V47 de la 1.23, la forma que no veia)
  Regla('la raiz de los informes o del correo compuesta a mano',
    'ServerDir\(\s*''(?:reports|messages)''|Combine\(\s*ServerDir\b[^;]*''(?:reports|messages)''',
    ['Lsp.Casa.pas/CarpetaDeMensajes', 'Lsp.Casa.pas/CarpetaDeInformes'],
    'CarpetaDeInformes / CarpetaDeMensajes, y por encima el buzon del workspace',
    '  D := ServerDir(''reports'');');
  // (tambien como mascara, '*.by': MascaraDeMarcas; revisor de 9a9c4cc)
  Regla('la extension de la marca de dueno',
    '''\*?\.by''',
    ['Lsp.Casa.pas/*'],
    'MARCA_DUENO_EXT: MarcaDeDueno la escribe, CopiaDeLaMarca la deshace y EsMarcaDeDueno la reconoce, lo' +
    's tres en Lsp.Casa con su formato (David, 8-oct-2026: viajan juntos o ninguno)',
    '  M := Copia + ''.by'';');
  Regla('la forma ''srvX:''',
    '''srv''',
    ['Lsp.Mascara.pas/VirtualUnitOf', 'Lsp.Mascara.pas/EmpiezaPorUnidadVirtual'],
    'VirtualUnitOf la escribe y EmpiezaPorUnidadVirtual la prueba: nadie la compone ni la prueba a mano',
    '  U := ''srv'' + LowerCase(Letra) + '':'';');
  Regla('el host virtual srvhost',
    '''(?:\\\\)?srvhost',
    ['Lsp.Mascara.pas/*'],
    'HOST_VIRTUAL: MaskDriveText lo escribe y ExpandDriveValue lo lee de vuelta, con la misma constante (' +
    '2.10 de la 1.18.0: un literal suelto a cada lado)',
    '  H := ''\\srvhost\'' + Resto;');
  // un MOVIMIENTO que puede copiar: entre unidades MoveFile a secas y TFile.Move copian y borran un fichero (medido
  // el 3-nov-2026, J4 del revisor del paisaje de la 1.27) (RenameFile en Windows ES MoveFile: System.SysUtils de la
  // 37.0, revisor de baterias)
  // la rotacion de nuestro log, en su misma carpeta
  // un temporal NUESTRO a su destino, que puede estar en otro volumen
  Regla('un movimiento que puede copiar',
    '\bMoveFile[AW]?\s*\(|\bRenameFile\s*\(|MoveFileWithProgress|TFile\.Move\s*\(|MOVEFILE_COPY_ALLOWED',
    ['Lsp.LogSink.pas/CierraBloque', 'Lsp.Puertas.pas/Coloca'],
    'RenombraConReintentos (Lsp.Guard) con 0: renombra o falla, nunca copia. El comentario de MueveArbol ' +
    'daba por hecho que MoveFile a secas no copia, y es verdad de una carpeta; MezclaArbol, la papelera y' +
    ' delphi_move mueven ficheros',
    '  if not MoveFile(PChar(A), PChar(B)) then Exit;');
  // donde EMPIEZA una ruta en un texto: el caracter de antes y la opcion pegada se preguntan solo en Lsp.Lugares; el
  // enmascarador y la casa preguntan su regla
  // DECLARADA: la casa de red de CasaEn no empieza detras de \ / ni : (la mitad de una doblada, https://) y si
  // detras de lo demas, donde DelimitadorDeRed no ve una ruta (. - _ @): enmascara DE MAS, y de mas nunca ensena la
  // casa. Era la casa '*' de la fila, que la tapaba (revisor de baterias de la 1.27)
  Regla('donde empieza una ruta en un texto, preguntado a mano',
    '\b(?:CaracterPrevio|OpcionPegada)\s*\(',
    ['Lsp.Lugares.pas/OpcionPegada', 'Lsp.Lugares.pas/InicioDeRuta', 'Lsp.Lugares.pas/DelimitadorDeRed',
     'Lsp.Lugares.pas/CambiaPrefijosEnTexto'],
    'InicioDeRuta (una letra o la casa) y DelimitadorDeRed (la red), en Lsp.Lugares junto a CaracterPrevi' +
    'o y OpcionPegada: el barrido de las letras del enmascarador (MaskDriveText) y la casa (CambiaPrefijo' +
    'sEnTexto) lo escribian cada uno (P8 del revisor del paisaje de la 1.27)',
    '  if CharInSet(CaracterPrevio(T, I), [''A''..''Z'']) then Exit;');
  // LA REGLA de la expansion de ida (B-9, 10-oct-2026; escrita una vez en Lsp.Attributes, ContenidoAttribute): lo
  // que se escribe dentro de un fichero es contenido y no se expande; value, props y state del disenador son la
  // excepcion declarada; lo que no es ruta ni contenido se expande y da igual. Sus casas:
  // la puerta: todo menos [Contenido] la ruta de /files, que no es un tools/call LA EXCEPCION: value y props, valor
  // a valor ...y el state de preview delphi_db: el texto de cada valor de un campo (CH7 de la 1.29) ...y el de un
  // filtro de texto (contains, starts_with, words) la ruta del "from" de una entrada de lote: va dentro de edits,
  // que es [Contenido] (lleva codigo), y la lee la puerta de leer desde ahi (informes de Fable, 1.30)
  Regla('la expansion de ida de una unidad virtual',
    '\bExpandDriveValue\s*\(',
    ['Lsp.Mascara.pas/ExpandVirtualDrives', 'Lsp.Files.pas/ServeFile',
     'Lsp.DesignerEdit.pas/CadenaComoLaEscribeElIde', 'Mcp.Tools.Designer.pas/PreviewDeForm',
     'Mcp.Tools.Db.pas/ValorParaCampo', 'Mcp.Tools.Db.pas/ClausulaDeFiltros', 'Lsp.Patch.pas/ResuelveFrom'],
    'la puerta expande lo que no lleva [Contenido] y el disenador el TEXTO de cada valor: una expansion e' +
    'n otro sitio es una excepcion sin declarar (era una lista de nombres, PARAMS_CON_CONTENIDO, y un val' +
    'ue entre comillas llegaba como srvX: al .dfm)',
    '  V := ExpandDriveValue(V);');
  Regla('la expansion de ida de una llamada con otro predicado',
    '\bExpandVirtualDrives\s*\(',
    ['Lsp.PuertaDeLaLlamada.pas/ExpandeUnidadesVirtuales'],
    'la puerta expande cada llamada UNA vez, preguntando a las marcas [Contenido]: otra llamada con otro ' +
    'predicado seria una excepcion sin declarar (revisor de B-9, 10-oct-2026)',
    '  ExpandVirtualDrives(Args, EsNombreDeContenido);');
  Regla('un paseo del arbol por cada mascara',
    'for\s+(?:var\s+)?\w+\s+in\s+(?:MascarasDe\(|TArray<string>\.Create\(\s*''\*\.|\[\s*''\*\.)',
    [],
    'WalkFiles toma VARIAS mascaras y recorre una vez (cada fichero una vez, una purga de la papelera al ' +
    'pasar): references paseaba tres veces, rename dos y delphi_projects dos (8.3 de la 1.18.0, 10-oct-20' + '26)',
    '  for var Ext in MascarasDe(SOURCE_EXTS) do Fs := WalkFiles(D, Ext);');
  // (y la tool en minusculas delante del '|', con la normalizacion que sea: la deriva probable es otra
  // normalizacion, no la misma; revisor de B-9)
  Regla('la clave tool|parametro de las marcas',
    '''\|''\s*\+\s*TMCPSerializer\.NormalizeKey|\bLowerCase\([^)]*\)\s*\+\s*''\|''',
    ['Lsp.PuertaDeLaLlamada.pas/ClaveDeParam'],
    'ClaveDeParam: la clave de las marcas [RutaDelServidor] y [Contenido], con la normalizacion del binde' +
    'r; estaba a mano en cuatro sitios de Lsp.Guard (B-9, 10-oct-2026)',
    '  K := LowerCase(T) + ''|'' + TMCPSerializer.NormalizeKey(P);');
  Regla('GetTempPath suelto',
    '\bGetTempPath\w*\s*\(',
    [],
    'lo temporal del servidor va en su casa (ServerTempDir), nunca en el %TEMP% del sistema',
    '  T := TPath.GetTempPath();');
  Regla('el .dproj de un .dpr',
    '(?:ChangeExtension|ChangeFileExt)\s*\([^;]*''\.dproj''\)',
    ['Lsp.Dproj.pas/DprojDe'],
    'DprojDe (1.17.0: diez a mano, y delphi_build rechazaba el .dpr que delphi_config resolvia)',
    '  D := ChangeFileExt(P, ''.dproj'');');
  // (el filtro de ficheros del lint de estilos fue casa hasta C5 del cierre de la 1.26: TieneExtension)
  Regla('de que marco es un designer',
    '(?i)(?:EndsWith\s*\(\s*''\.fmx''|(?:GetExtension|ExtractFileExt)\s*\([^)]*\)\s*,\s*''\.fmx'')',
    ['Lsp.DesignerForma.pas/EsDesignerFmx'],
    'EsDesignerFmx (2.3 de la 1.18.0: siete a mano, de tres formas)',
    '  if APath.EndsWith(''.fmx'', True) then');
  Regla('el .dpr de un .dproj',
    '(?:ChangeExtension|ChangeFileExt)\s*\([^;]*''\.dp[rk]''\)',
    ['Lsp.Dproj.pas/DprDe'],
    'DprDe, la inversa de DprojDe (2.2 de la 1.18.0: a mano en el build, delphi_test y el scaffold; y el ' +
    '.dpk de un paquete, que solo sabia ResolveProjectPair: P9)',
    '  D := TPath.ChangeExtension(P, ''.dpr'');');
  Regla('el juez del nombre de un perfil',
    '(?i)(?:IsMatch|CharInSet)\s*\(\s*\w*(?:prof|perfil)\w*\s*,',
    [],
    'Lsp.JuecesDeArgumentos.BadProfileName, la regla de la puerta (2.3 de la 1.18.0: set-profile y remove' +
    '-profile tenian una regex propia que dejaba pasar el punto)',
    '  if not TRegEx.IsMatch(Perfil, ''^[A-Za-z0-9_.-]+$'') then');
end;

procedure Reglas5;
begin
  // las casas del lector de forms de la revision de la 1.17.0 que no tenian regla (punto 10 del revisor de las
  // pruebas; 2.3 de la 1.18.0)
  Regla('la gramatica de las lineas de un form',
    'EndsWith\(\s*''= <''|Contains\(\s*''= \{''|''\(\?i\)\^end\\b',
    [],
    'LineasDeForm (Lsp.DesignerBin): la leian cuatro lectores, cada uno con su parte de la gramatica (rev' +
    'ision de la 1.17.0)',
    '  if L.Trim.EndsWith(''= <'') then');
  // quien lee o escribe un form o un estilo POR SUS LINEAS (LineasDeForm) pregunta antes al parser del IDE si las
  // lee igual: un form que el IDE carga, con el '>' de una coleccion en su propia linea, y set escribia un Left
  // nuevo encima (3b del censo de jueces, 18-oct-2026). Las casas que abren sin Lee lo juzgan aparte
  // EL abridor: lee y juzga el form de una peticion de render: la propuesta del juez por su lugar, o el del preview;
  // lo piden la puerta del preview (con su fichero) y lo que dijo el lector de uno que no cargo (B1 de la 1.32.0)
  // el lint dice cual no tiene la forma
  Regla('un documento de lineas abierto sin su juez',
    '\bTStyleDoc\.Create\s*\(',
    ['Lsp.Styles.pas/TStyleDoc.Lee', 'Lsp.FormRender.pas/DocDelFormDeLaPeticion', 'Mcp.Tools.Styles.pas/LintStyles'],
    'TStyleDoc.Lee (y FormaDistinta): el parser del IDE, con su SourceLine, dice si las lineas se leen co' +
    'mo las lee LineasDeForm (Lsp.DesignerBin.LineaQueElParserLeeDistinta, DSGN-160)',
    '  Doc := TStyleDoc.Create(APath);');
  // el .rc lo leian dos regex de linea (RcPathsDenied y el lint de estilos), cada una con su parte: 'X RCDATA
  // DISCARDABLE "f"' no lo veia ninguna (3c del censo, 18-oct-2026) las listas de Register* (la paleta y, desde el
  // hecho R, el registro al ejecutar) las leia cada lector con su regex: dos gemelas (18-oct-2026, David: "no
  // dupliques reglas") la propiedad que elige las PARTES de un componente ('...ClassName') es gramatica nuestra sin
  // juez (lo decide el setter con GetClass): UNA, declarada (revisor de la 1.20.2) la forma de los atomos del RTL
  // (Vcl.Controls, Vcl.Dialogs, FMX.Platform.Win) que un proceso muerto sin finalizar deja en la tabla global de la
  // sesion: Windows no sabe de quien es un atomo, asi que es gramatica nuestra con UNA casa (la maquina se cayo el
  // 18-oct-2026) la notificacion de cambio de una clave del registro (RegNotifyChangeKeyValue): EL juez de "cambio
  // la configuracion del IDE" para lo que se cachea de ella (la zona de biblioteca, 1.21.4); otra llamada seria otro
  // vigia con otro rearme la clave del IDE en el registro (SOFTWARE\Embarcadero\BDS\<ver>\...) se componia a mano
  // unas 18 veces en cuatro unidades con dos grafias, y dio un bug medido el 9-oct-2026 (SysrootsRegistrados); D9 de
  // la auditoria de duplicados, cerrado en la 1.21.4
  Regla('la clave del IDE en el registro',
    'Embarcadero\\+BDS',
    ['Lsp.Discovery.pas/ClaveDelIde'],
    'ClaveDelIde (Lsp.Discovery): la raiz, la de una version o una subclave; quien la quiera absoluta le ' +
    'pone la barra delante',
    '  if Reg.OpenKeyReadOnly(''SOFTWARE\Embarcadero\BDS\'' + Ver) then');
  // el numero que adb pone a un nombre mDNS repetido: adb no tiene una orden que lo diga, asi que es gramatica
  // nuestra, UNA; la puerta y la lista del workspace preguntan lo mismo (V223) lo que FMX pinta de un control: FMX
  // no lo da hecho (su UpdateRect es lo que REPINTA, y un TShape lo agranda por su trazo), asi que la regla de su
  // pintado - quien recorta a sus hijos y por su ClipRect - es gramatica nuestra copiada de la suya, UNA (B11 de la
  // 1.28)
  // la plantada: una segunda copia de la regla del pintado de FMX (B11 de la 1.28)
  Regla('quien recorta lo que pinta FMX',
    '\bClipChildren\s+or\b[^;]*SmallSizeControl',
    ['FormRender.Fmx.pas/LoQuePinta'],
    'LoQuePinta (FormRender.Fmx): la regla de TControl.PaintAndClipChild, con lo que dicen los controles ' + 'vivos',
    '  if P.ClipChildren or TControlCrack(P).SmallSizeControl then');
  // las plantillas de la wiki que la ayuda de la 13.2 trae sin resolver ({{#multireplace:...}}): no hay juez que las
  // resuelva aqui (ni el IDE ni el visor de Windows, medido el 8-nov-2026), asi que es gramatica nuestra, UNA,
  // medida contra la 13.1 (25 831 franjas iguales)
  // la plantada: una segunda lectura de las plantillas que la ayuda de la 13.2 trae sin resolver (8-nov-2026)
  Regla('las plantillas de la wiki de la ayuda leidas a mano',
    '\{\{#',
    ['Lsp.Docs.pas/SinPlantillasDeWiki'],
    'SinPlantillasDeWiki (Lsp.Docs): la llama DecodificaEntidades, la puerta del texto de la ayuda',
    '  P := Pos(''{{#multireplace:'', S);');
  // el codigo de un mensaje de dcc (E2003, F2613, W1036, H2164) en sus DOS formas, las dos del juez: la de msbuild
  // ("error E2003:") y la de dcc cuando msbuild no la clasifico porque dcc corto el principio de la linea ("Error:
  // E2003 "; C3 de la 1.29.2, medido el 13-nov-2026). Nadie las da ya separadas en campos, asi que es gramatica
  // nuestra, UNA: sus lectores preguntan a PosicionDelCodigo
  Regla('el codigo de un mensaje de dcc leido a mano',
    '\[[EFHW]{1,4}\]\\d',
    ['Lsp.BuildRunner.pas/PosicionDelCodigo'],
    'PosicionDelCodigo (Lsp.BuildRunner): CodigoDelCompilador, CitaTrasElCodigo y EsMensajeSinClasificar ' +
    'le preguntan a ella',
    '  if TRegEx.IsMatch(L, ''\b([EW]\d+):'') then');
  // que operaciones son LARGAS (las que se apuntan en el registro de las operaciones en curso): cuanto tarda algo no
  // lo dice nadie antes de hacerlo, asi que es gramatica nuestra, UNA (R3 de A22, 1.29.1)
  Regla('una lista de las operaciones largas',
    '''delphi_move'',\s*''delphi_delete''',
    ['Lsp.EnCurso.pas/*'],
    'OPERACIONES_LARGAS (Lsp.EnCurso): la pregunta EmpiezaLlamada, al pasar la puerta',
    '  L := [''delphi_move'', ''delphi_delete''];');
  // las propiedades del paquete de Android (APK_*) son de los targets del IDE y ningun proyecto escribe una (0 en
  // ~800 .dproj/.deployproj/.optset, 2-dic-2026): no hay juez de "que propiedad es un destino", asi que la regla es
  // de la casa, UNA, por su prefijo (revisores de la 1.30.1: un <APK_RootDir> vaciaba una carpeta de solo lectura
  // con el Deploy de Android)
  // la plantada: una segunda regla de las propiedades del paquete de Android (revisores de la 1.30.1)
  Regla('el prefijo de las propiedades del paquete de Android a mano',
    '(?i)''apk_''',
    ['Lsp.Dproj.pas/*'],
    'PREFIJO_DEL_PAQUETE_DE_ANDROID y EsDelPaqueteDeAndroid (Lsp.Dproj): HazardScan y set-property le pre' + 'guntan',
    '  if StartsText(''APK_'', Nombre) then Exit;');
  // la forma de una ruta de la instalacion del IDE ($(BDS)\..., sin otra macro, sin .. ni escapes): el IDE no dice
  // cual de sus imports es suyo, asi que es gramatica nuestra, UNA. Eran dos (la de los imports en los que se confia
  // y la del recorrido de los targets del IDE), y la segunda no sabia de escapes (revisores de la 1.30.1)
  // la plantada: la forma de una ruta de la instalacion escrita otra vez: el recorrido de los targets del IDE la
  // tenia suya, sin escapes (revisores de la 1.30.1)
  Regla('la forma de una ruta de la instalacion del IDE a mano',
    'Pos\(\s*''\$\(''\s*,\s*\w+\s*,\s*2\s*\)',
    ['Lsp.Dproj.pas/EsRutaDeLaInstalacion'],
    'EsRutaDeLaInstalacion (Lsp.Dproj): la preguntan IsStockImport y RecorreTargetsDelIde',
    '  if StartsText(''$(BDS)\'', R) and (Pos(''$('', R, 2) = 0) then Exit;');
  // el fuente del IDE que el agente QUISO decir con una ruta que no existe (WS-025): lo que quiso decir no tiene
  // juez, asi que es gramatica nuestra, UNA (el nombre; la carpeta como espacio de nombres; las unidades de la
  // biblioteca que acaban igual). Su forma propia es la carpeta leida como espacio de nombres (revisor del paisaje
  // de la 1.31.1: estaba declarada en su comentario y sin fila)
  // la plantada: una segunda lectura de la carpeta como espacio de nombres (revisor del paisaje de la 1.31.1)
  Regla('el fuente que el agente quiso decir, adivinado a mano',
    '(?:ExtractFileName|TPath\.GetFileName)\(\s*(?:ExtractFileDir|TPath\.GetDirectoryName)\([^;]*\)\)\s*\' + '+\s*''\.''',
    ['Lsp.DesignerMetaGen.pas/FuenteDelIdeParecida'],
    'FuenteDelIdeParecida (Lsp.DesignerMetaGen): la preguntan NotaDeFuenteParecida y NoExisteConFuentePar' +
    'ecida, el "no existe" de las tools que leen',
    '  U := TPath.GetFileName(TPath.GetDirectoryName(P)) + ''.'' + N;');
  // que tools ya se ponen en fila SOLAS (comparten la fila de msbuild y el test corre en su contenedor): dos de
  // ellas sobre el mismo proyecto esperan su turno, no se niegan (R3, 1.29.1)
  Regla('una lista de las que se ponen en fila solas',
    '''delphi_build'',\s*''delphi_test''',
    ['Lsp.EnCurso.pas/*'],
    'EN_LA_FILA_DEL_BUILD (Lsp.EnCurso): la pregunta EmpiezaLlamada antes de negar con SYS-043',
    '  L := [''delphi_build'', ''delphi_test''];');
  // ...y cuales van a un trabajo del destino por su numero, y no a la carpeta del proyecto (V19 de la 1.41)
  Regla('una lista de las que preguntan por un trabajo del destino',
    '''jobs'',\s*''output'',\s*''kill''',
    ['Lsp.EnCurso.pas/*'],
    'DEL_TRABAJO_DEL_DESTINO (Lsp.EnCurso): la pregunta EmpiezaLlamada antes de negar con SYS-043',
    '  L := [''jobs'', ''output'', ''kill''];');
  Regla('el numero de un nombre mDNS de adb leido a mano',
    'Pos\(\s*''\)\.''',
    ['Lsp.Settings.pas/DispositivoSinNumeroMdns'],
    'DispositivoSinNumeroMdns (Lsp.Settings): lo leen BadDeviceName y AdbTargetAllowed',
    '  C := Pos('').'', Nombre);');
  // lo que Windows contesta no se lee del entorno: con uno recortado, la proteccion desaparecia
  Regla('una carpeta del sistema leida del entorno',
    'GetEnvironmentVariable\(\s*''(?:WINDIR|SystemRoot|ProgramFiles[^'']*|LOCALAPPDATA|APPDATA)''',
    [],
    'CarpetasDelSistema, PerfilDelUsuario y DatosDelUsuario (Lsp.Rutas): su API; el entorno, solo en lo q' +
    'ue el operador cambia',
    '  W := GetEnvironmentVariable(''WINDIR'');');
  // una linea de orden con comillas a mano: dos analizadores, dos compositores. EnComillas para el CRT (git, adb,
  // msbuild), ComillasSinEscape para lo que lee la RTL de Delphi y para el programa (V115). Y las operaciones de
  // paclient, cada una con su compositor (V222)
  // (y Arrancar, el del lanzador de remote-run: la linea de su vigia iba a mano; forma 17 de la 1.26)
  // el -fo"r.res" de brcc32: una constante, la que siempre se le dio
  Regla('una linea de orden con comillas a mano',
    '(?:RunCaptured\w*|RunDetached|RunAdb|CorreStyleConvert|Arrancar)\(.*''[^'']*\"|:=\s*''-s\s+\"',
    ['Mcp.Tools.Styles.pas/CompilaRcEnContenedor'],
    'Lsp.ProcessLaunch: EnComillas (CRT) y ComillasSinEscape (RTL de Delphi, y el programa)',
    '  S := RunCaptured(Format(''"%s" x'', [Exe]), 1000, C);');
  // el '--put="?' de Lsp.BuildRunner lee la salida de msbuild: no compone nada (y el plazo, --timeout=: a mano en
  // cuatro sitios de Mcp.Tools.PAServer; forma 18 de la 1.26)
  Regla('una operacion de paclient compuesta a mano',
    '--(?:get|put|Remove|password|timeout)=(?!\"\?)',
    ['Lsp.RemoteRun.pas/PaclientGetVarios', 'Lsp.RemoteRun.pas/PaclientPut', 'Lsp.RemoteRun.pas/PaclientRemove',
     'Lsp.RemoteRun.pas/PaclientPerfilNuevo', 'Lsp.RemoteRun.pas/PaclientPlazo'],
    'Lsp.RemoteRun: PaclientGet, PaclientPut, PaclientRemove, PaclientPerfilNuevo y PaclientPlazo',
    '  Ops := ''--put='' + A;');
  // tres decisiones de jaula sobre el mismo texto, cada una con su lector hasta la 1.24: la raiz mas honda (V174),
  // el juez de un nombre suelto (V178) y una unidad virtual bajo su letra (V171)
  Regla('la raiz mas honda escrita a mano',
    'RutaDentroDe\([^;]*Length\(',
    [],
    'RaizMasHonda (Lsp.Rutas): la jaula, el confinamiento y RaizQueContiene, cada uno con su forma',
    '  if RutaDentroDe(R, Full) and (Length(R) > Length(Mejor)) then');
  Regla('un nombre suelto juzgado a mano',
    '(?:GetFileName|ExtractFileName)\(\s*(\w+)\s*\)\s*<>\s*\1\b',
    [],
    'EsNombreSueltoEn (Lsp.Pascal): el juez es Windows, y una vista de unidad y una captura lo preguntan',
    '  if TPath.GetFileName(Nombre) <> Nombre then');
  Regla('una unidad virtual bajo su letra compuesta a mano',
    'Copy\(\s*\w+,\s*(?:5|Pos\('':'',\s*\w+\)),\s*MaxInt\)',
    ['Lsp.Mascara.pas/RutaBajoSuLetra'],
    'RutaBajoSuLetra (Lsp.Mascara): la inversa del enmascarado',
    '  R := Letra + Copy(V, Pos('':'', V), MaxInt);');
  // el esquema de una direccion de git: git no tiene una orden que diga como la lee sin conectarse, asi que es
  // gramatica nuestra, UNA y calcada de la suya (url.c is_urlschemechar; el '://' en cualquier sitio, como el strstr
  // de connect.c). La leian dos lectores, uno que pedia letra al principio, y los tres quitaban comillas y blancos
  // que git si recibe (V168)
  Regla('el esquema de una direccion de git leido a mano',
    'Pos\(\s*''://''|\[''\+'', ''-'', ''\.''\]',
    ['Lsp.Args.pas/GitUrlHost', 'Lsp.Args.pas/EsquemaDeDireccion', 'Lsp.Args.pas/LargoDeEsquemaGit'],
    'Lsp.Args: LargoDeEsquemaGit (la gramatica), EsquemaDeDireccion y HelperDeDireccion (lo que git lee d' +
    'e ella) y GitUrlHost (la autoridad, detras del primer :// como git)',
    '  if Pos(''://'', Url) > 0 then');
  // la rama ABSOLUTA de una entrada de sitio (la unidad a secas o la ruta -> GetFullPath, letra, barra final, o
  // rechazada) la tenian ParseRootsList y ParseReadOnlyList cada una (D5 de la auditoria de duplicados, 1.21.4):
  // configuracion + jaula = UN lector. Lsp.Rutas canonicaliza rutas con la misma forma (otra pregunta: no una
  // entrada declarada), y VaultNormalizado es la del VaultPath, que no es un sitio de la jaula. Desde A7 de la 1.35
  // los tres y otros ~20 que la escribian sin la unidad a secas piden LA forma completa de una ruta
  // (Lsp.NetDrives.RutaPlena)
  Regla('la rama absoluta de una entrada de sitio',
    'GetFullPath\(\s*RaizSiUnidad\(',
    ['Lsp.NetDrives.pas/RutaPlena', 'Lsp.Rutas.pas/*'],
    'RutaPlena (Lsp.NetDrives), la que piden EntradaAbsolutaDeSitio (Lsp.Settings), VaultNormalizado y Re' +
    'alPathHasta: la forma con la que la jaula compara se mantiene en UN sitio, no a mano en cada lista',
    '  Full := TPath.GetFullPath(RaizSiUnidad(V));');
  // el significado de old/new (old dado = ancla; con new vacio = linea en blanco) estaba en los dos gemelos y en sus
  // dos tandas, donde ya vivio el bug de occurrence (D7 de la auditoria, 1.21.4)
  Regla('el significado de old/new',
    'HasNew\s*:=\s*\(',
    ['Lsp.Patch.pas/SignificadoDeOldNew'],
    'SignificadoDeOldNew (Lsp.Patch): UNA regla para delphi_edit, delphi_textedit y sus tandas',
    '  A.HasNew := (ANew <> '''') or A.HasOld;');
  // ...y la escalera de lo que choca con fragment (old, delete, toline, los modos propios), que estaba en
  // ExecutePatch, en TextEditNucleo y en la tanda (D7)
  Regla('lo que choca con fragment',
    'then\s+\w+\s*:=\s*''old''',
    ['Lsp.Patch.pas/OtroModoConFragmento'],
    'OtroModoConFragmento (Lsp.Patch): la escalera, con los modos propios de quien llama ya decididos',
    '  if A.HasOld then Otros := ''old''');
  // la cadena de ancestros por el motor la recorrian tres bucles con su cuenta y su tope (8 o 20): el disenador
  // (NombresHeredados, ClaseDeJuezDeRaiz) y references (D2 de la auditoria, 1.21.4)
  Regla('la cadena de ancestros por el motor',
    '\bAncestroDe\s*\(',
    ['Lsp.Herencia.pas/TCadenaPorElMotor.Siguiente'],
    'TCadenaPorElMotor.Siguiente (Lsp.Herencia): EL recorredor, con TOPE_SALTOS; quien recorre decide que' +
    ' hacer en cada salto, no cuantos dar',
    '  if not Cadena.AncestroDe(F, L, F2, L2) then');
  // la puerta de escritura del vault (hay vault, se deja escribir, resuelve dentro, no es de gobierno) estaba a mano
  // en append, create y patch (D6 de la auditoria de duplicados, 1.21.4)
  Regla('la puerta de escritura del vault',
    '\bVaultGovernance\s*\(',
    ['Mcp.Tools.Vault.pas/VaultEscrituraDenegada'],
    'VaultEscrituraDenegada (Mcp.Tools.Vault): la EscrituraDenegada del vault; la cuarta tool que escriba' +
    ' la llama, no copia los cuatro pasos',
    '  if VaultGovernance(Full) then');
  Regla('vigilar una clave del registro',
    '\bRegNotifyChangeKeyValue\s*\(',
    ['Lsp.Discovery.pas/ArmaVigia'],
    'ArmaVigia (Lsp.Discovery): VigilaClave abre y arma, CambioLaClave pregunta y rearma; quien cachea al' +
    'go del registro del IDE pregunta a su vigia, ni relee por llamada ni cachea para siempre',
    '  RegNotifyChangeKeyValue(H, True, REG_NOTIFY_CHANGE_LAST_SET, Ev, True);');
  // los asientos de SDKs y perfiles se pisaban y se borraban sin copia, cada uno con su TRegistry de escribir en
  // Mcp.Tools.PAServer (V10 de la 1.23, 24-oct-2026) un TRegistry.Create sin acceso abre con KEY_ALL_ACCESS (el de
  // la RTL): tambien escribe (H13 de la revision del paisaje de Fable, 26-oct-2026)
  // la clave del propio servicio al instalarlo (la del operador, con permisos de admin)
  Regla('escribir el registro',
    '\bTRegistry\.Create\s*\([^)]*KEY_(?:WRITE|ALL_ACCESS)|\bTRegistry\.Create\s*(?:;|\(\s*\))|\.DeleteKe' +
    'y\s*\(|\bReg(?:SetValue|DeleteKey|DeleteValue|CreateKey)\w*\s*\(',
    ['Lsp.RegistroDelIde.pas/EscribeClaveDelIde', 'Lsp.RegistroDelIde.pas/BorraClaveDelIde',
     'Lsp.Service.pas/TDelphiLspMcpService.ServiceAfterInstall'],
    'EscribeClaveDelIde y BorraClaveDelIde (Lsp.RegistroDelIde): LA puerta del registro del IDE, que expo' +
    'rta antes lo que pisa o borra (reg.exe) y no reescribe lo que ya dice lo mismo',
    '  R := TRegistry.Create(KEY_WRITE);');
  // el SHA-256 vive en UNA casa, Lsp.ShaCache: Lsp.RemoteRun y Lsp.Changeset montaban su propio THashSHA2, uno
  // leyendo el binario a mano (V84 de la 1.23.1)
  Regla('el SHA-256 fuera de su casa',
    '\bTHashSHA2\b',
    ['Lsp.ShaCache.pas/*'],
    'Lsp.ShaCache: CachedFileSha256 (el de un fichero, con su cache por fecha y tamano) y Sha256DeBytes (' +
    'el de unos bytes, para quien no puede fiarse de esa cache): un THashSHA2 montado a mano es otro form' +
    'ato de huella y otro lector del disco',
    '  H := THashSHA2.Create(THashSHA2.TSHA2Version.SHA256);');
  // la huella de un fichero en disco (tamano y fecha) se LEE en Lsp.ShaCache y se escribe en UN texto: eran dos
  // lectores de la misma llamada con el enlace al reves (Lsp.TodoONada y DiskStamp) y cinco textos a mano - la caja
  // de paquetes, la cache del estilo, la foto de la carpeta de un test (C30 de la 1.28, 5-nov-2026)
  // la fecha de CREACION de lo que se sustituye, para devolversela tras el renombre: no es una huella
  Regla('la huella de un fichero fuera de su casa',
    '\bGetFileAttributesEx\b',
    ['Lsp.ShaCache.pas/*', 'Lsp.Puertas.pas/SustituyePorRenombre'],
    'Lsp.ShaCache: HuellaDeFichero (tamano y fecha sin abrir el fichero; de un enlace, lo suyo o lo de de' +
    'tras) y DiskStamp (su texto, el unico: para comparar con otra, o para un nombre con HuellaParaNombre' +
    '); otra lectura es otro formato de huella',
    '  if GetFileAttributesEx(PChar(F), GetFileExInfoStandard, @D) then X := 1;');
  // LEER la clave del IDE vive en sus lectores (Lsp.Discovery: IdeConfigValue, IdeSubclaves...); Mcp.Tools.PAServer
  // abria la clave a mano dos veces (V83 de la 1.23.1). La fila de escribir el registro, arriba, solo mira
  // escrituras
  // los dos escritores, que componen la clave que exportan antes de tocarla
  Regla('la clave del IDE leida sin su lector',
    '\bClaveDelIde\(',
    ['Lsp.Discovery.pas/*', 'Lsp.RegistroDelIde.pas/EscribeClaveDelIde', 'Lsp.RegistroDelIde.pas/BorraClaveDelIde'],
    'Lsp.Discovery compone la clave del IDE (ClaveDelIde) y la lee (IdeConfigValue, IdeSubclaves, IdeValo' +
    'resDeClave...): un TRegistry abierto a mano sobre ella es otro lector, sin el except de un valor que' +
    ' no es texto',
    '  if R.OpenKeyReadOnly(ClaveDelIde(AVersion, ''PlatformSDKs'')) then');
  // partir un texto en lineas vive en Lsp.Lineas: habia ~30 troceos a mano con cinco semanticas, casi todos de la
  // SALIDA de un proceso (V87 de la 1.23.1). Los que se quedan, con su porque
  // el inverso exacto de su Join(#10) de lineas sin CR: una ultima en blanco es una linea
  // las lineas como las cuenta TParser, el juez de un form: solo un LF parte
  // transforman texto y lo vuelven a unir byte a byte; el enmascarador parte igual sus dos mitades
  // la pagina de una salida de git conserva el CR de un diff CRLF: sin el, un cambio de solo finales de linea
  // pareceria vacio
  // cuenta las lineas NO vacias de un log (ExcludeEmpty): otra pregunta
  // la cabecera del protocolo LSP: CRLF por su especificacion
  Regla('partir en lineas a mano',
    '\.Split\(\s*\[\s*(?:#13#10|#10|#13|sLineBreak|CRLF)\b',
    ['Lsp.Lineas.pas/SplitToLines', 'Lsp.Patch.pas/DoEdit', 'Lsp.DesignerBin.pas/ParserDeForm',
     'Lsp.Docs.pas/HtmlATexto', 'Lsp.Mascara.pas/EnmascaraLineas', 'Lsp.Mascara.pas/ContenidoTalCual',
     'Mcp.Tools.Git.pas/PaginaDeSalidaGit', 'Mcp.Tools.Git.pas/TDelphiGitTool.ExecuteWithParams',
     'Lsp.Transport.Process.pas/TLspProcessTransport.ReaderLoop'],
    'LineasDelTexto (las de delphi_read: CRLF, LF y CR suelto son un salto, y el final cierra la ultima) ' +
    'y SplitToLines (con la fantasma, para volver a unir): un Split a mano por salto es otra semantica - ' +
    'el CR de un CRLF pegado a la linea, un CR de progreso, una ultima vacia de mas',
    '  for L in AOutput.Split([#13#10, #10]) do X := 1;');
end;

procedure Reglas6;
begin
  // escribir la seguridad de un fichero vive en UNA casa, ReclamaDaclHeredada: le da -como UN objeto, SIN propagar
  // (SetFileSecurity, no SetNamedSecurityInfo, que recorreria el arbol)- una DACL protegida con una sola ACE para el
  // dueno; el barrido de la casa la borra (V9 de la 1.23) (la familia entera, tambien la que recorre el arbol
  // -Tree*- y la de los objetos de USER y del nucleo: H13 de la revision del paisaje de Fable, 26-oct-2026)
  // el SDDL del contenedor de delphi_test, otro escritor de seguridad conocido (ya existia)
  // el permiso del contenedor sobre la estacion y el escritorio (USER), al lanzarlo
  Regla('escribir la seguridad de un objeto',
    '\b(?:SetFileSecurity|SetNamedSecurityInfo|SetKernelObjectSecurity|SetSecurityInfo|TreeSetNamedSecuri' +
    'tyInfo|TreeResetNamedSecurityInfo|SetUserObjectSecurity|SetPrivateObjectSecurity|NtSetSecurityObject' + ')\w*\s*\(',
    ['Lsp.Guard.pas/ReclamaDaclHeredada', 'Lsp.Sandbox.pas/PonDescriptor',
     'Lsp.Sandbox.pas/ActualizaPermisoDeVentanas'],
    'ReclamaDaclHeredada (Lsp.Guard, V9): el reclamo de una carpeta nacida cerrada en la casa, UNA ACE pa' +
    'ra el dueno, SIN propagar (SetFileSecurity, no SetNamedSecurityInfo, que recorre el arbol). Y en Lsp' +
    '.Sandbox, PonDescriptor (el SDDL del contenedor de delphi_test) y ActualizaPermisoDeVentanas (su per' +
    'miso sobre la estacion y el escritorio). Son los tres unicos sitios que escriben la seguridad de un ' +
    'objeto; uno nuevo se revisa aqui',
    '  SetFileSecurityW(PChar(D), DACL_SECURITY_INFORMATION, @SD);');
  // H1 (revision del paisaje de Fable, 26-oct-2026): comparar rutas como el SISTEMA DE FICHEROS -ordinal,
  // CompareStringOrdinal/AnsiCompareFileName- vive en UN sitio, RutaDentroDe. StartsText/SameText linguisticos daban
  // por dentro o iguales lo que NTFS distingue (la eszett y "ss", las tres grafias de la "dz") y se leia y escribia
  // fuera de la jaula (medido contra r1222ci)
  Regla('comparar rutas como el sistema de ficheros',
    '\b(?:AnsiCompareFileName|CompareStringOrdinal)\w*\s*\(',
    ['Lsp.Rutas.pas/RutaDentroDe', 'Lsp.Rutas.pas/TListaDeRutas.CompareStrings'],
    'RutaDentroDe (Lsp.Rutas, H1): el "dentro de o es" de dos rutas por la comparacion ORDINAL del sistem' +
    'a de ficheros (AnsiCompareFileName con CheckVolumeCase=False = CompareStringOrdinal, el motor de Sam' +
    'eFileName). La IGUALDAD de rutas es SameFileName (RTL) y contra una lista RutaEnLista, las dos por e' +
    'l mismo motor; el prefijo, aqui. StartsText/SameText pliegan con el locale y daban por dentro o igua' +
    'les lo que NTFS separa: se leia y escribia fuera de la jaula (medido contra r1222ci). Y el ORDEN de ' +
    'una lista de rutas, TListaDeRutas: un TStringList ordenado comparaba con el locale y juntaba dos rut' +
    'as que el disco separa (2-nov-2026, R15)',
    '  if AnsiCompareFileName(Copy(R, 1, Length(C)), C) = 0 then X := 1;');
  // V118 (28-oct-2026): el valor de las macros RESERVADAS de msbuild que dependen del proyecto y del fichero lo da
  // UN lector, MacrosReservadasDeMsbuild ('Nombre=valor'). Tres tablas las imitaban por separado (ResolveImportPath,
  // ExpandOutputMacros y la tabla de BuildRunner) y derivaron: $(ProjectDir) en un Import importaba fuera de la
  // jaula y $(MSBuildThisFileDirectory) de un .targets de otra carpeta leia fuera (A y D, medido contra V154);
  // $(ProjectDir) NO entra (no reservada, no verificable)
  Regla('las macros reservadas de msbuild, en un lector',
    '''(?:MSBuildProjectDirectory|MSBuildThisFileDirectory|MSBuildProjectName|SanitizedProjectName)=''',
    ['Lsp.Dproj.pas/MacrosReservadasDeMsbuild'],
    'MacrosReservadasDeMsbuild (Lsp.Dproj, V118): EL lector del valor de las macros reservadas de msbuild' +
    ', constantes en la cadena de Import salvo MSBuildThisFileDirectory, que sigue al fichero del valor. ' +
    'Lo usan ResolveImportPath, ExpandOutputMacros y la tabla de Lsp.BuildRunner; nadie arma esas parejas' +
    ' a mano. $(ProjectDir) NO entra: no es reservada y es no verificable (V118, medido el 28-oct-2026)',
    '  T := ''MSBuildThisFileDirectory='' + Carpeta;');
  // ...y su forma ESCRITA a mano, la que esa fila no veia (V81 de la 1.23.1): dos rutas pasadas a minusculas y
  // comparadas por prefijo. ToLower lleva el signo Kelvin (U+212A) a 'k' y NTFS no: IncludeFor escribia 'U.pas' de
  // una unidad de otra carpeta y RelToRoot quitaba una raiz que no era la suya (medido). Un prefijo de TEXTO contra
  // un literal ('file:///') no es esto
  Regla('un "dentro de" de dos rutas por texto',
    '\.ToLower\.StartsWith\(\s*[\w.\[\]()]+\.ToLower\s*\)|LowerCase\([^)]*\)\.StartsWith\(\s*LowerCase\(|' +
    '\.ToUpper\.StartsWith\(\s*[\w.]+\.ToUpper|\bSinMayusculas\([^)]*\)\.StartsWith\(\s*SinMayusculas\(',
    [],
    'RutaDentroDe (Lsp.Rutas): el "dentro de" de dos rutas es el del sistema de ficheros; IncludeFor y Re' +
    'lToRoot lo hacian con .ToLower.StartsWith (V81 de la 1.23.1)',
    '  if Full.ToLower.StartsWith(Base.ToLower) then X := 1;');
  // ...y el TROZO de una ruta bajo una carpeta, cortado a mano por el largo de la carpeta (V106 de la 1.23.1):
  // diecinueve cortes en trece unidades, y dos juzgaban en la forma larga y cortaban la cruda. Por la forma (el
  // envoltorio de la barra) y por los nombres de carpeta de la casa; el nombre de un COMPONENTE bajo su raiz
  // (ARaiz.Name) no es una ruta
  Regla('el trozo de una ruta bajo una carpeta a mano',
    '(?:\.Substring\(|\bCopy\(\s*[\w.\[\]]+\s*,)\s*Length\(\s*(?:(?:IncludeTrailingPathDelimiter|SinBarra' +
    'Final|PrefijoSinBarra)\s*\(|(?:A?Base|A?Root|A?Raiz\w*|A?Dir|Folder|Origen|A?Viejos?(?:\[\w+\])?|A?N' +
    'uevos?(?:\[\w+\])?|MejorReal|Shared|Carpeta)\s*\))',
    [],
    'TrozoBajo y RutaTrasladada (Lsp.Rutas): el juez y el corte del MISMO texto. Con un valor en 8.3, MOV' +
    'E-021 decia que la lib movida estaba en su carpeta, sin el \lib (medido)',
    '  Rel := F.Substring(Length(IncludeTrailingPathDelimiter(Dir)));');
  // ...y el filtro de lo que no es codigo, a mano detras de un paseo (V114 de la 1.23.1): nueve lectores recorrian
  // el arbol y filtraban despues con SkipBajoLaRaiz, y dos lo olvidaron - el proyecto de una unidad era la copia del
  // dia de la papelera, y discover juzgaba la ruta ABSOLUTA (SkipIdeArtifacts(F)): un antepasado llamado Release lo
  // escondia todo. Casas: el paseo de codigo (quien CUENTA lo escondido, delphi_projects, se lo pide a el: 1.41)
  // y quien juzga UN fichero (upload)
  // la plantada: la de Lsp.References.ProjectsSearching hasta el 28-oct-2026 (una de nueve)
  Regla('el filtro de lo que no es codigo de un paseo a mano',
    '\bSkipBajoLaRaiz\(|\bSkipIdeArtifacts\(\s*\w+\s*\)',
    ['Lsp.Busqueda.pas/WalkBajoLaRaiz',
     'Mcp.Tools.Workspace.pas/SubirNucleo'],
    'WalkBajoLaRaiz (Lsp.Busqueda): WalkFiles sin ENTRAR en lo que SkipBajoLaRaiz salta bajo la raiz; tra' +
    's un remove-unit, el proyecto de una unidad era la copia del dia de la papelera (V114, medido)',
    '  for F in WalkFiles(D, [''*.dproj'']) do if not SkipBajoLaRaiz(F, D) then X := 1;');
  // ...y los StyleLookup de un form (V123 de la 1.23.1): la nota del disenador y delphi_styles lint los leian cada
  // uno por su lado y solo la nota sabia de un StyleBook: el lint daba por falta un lookup del StyleBook del form, y
  // la nota decia "the form has no StyleBook" de uno con StyleBook = DM.StyleBook1 (medido)
  // PistaDeEstilo (D8 de la 1.29.3) no lee ningun form: compara el NOMBRE de la propiedad que pide el agente (set,
  // insert, la linea del lint) para decir como seguir cuando no existe. Es el tema de la pista, no un juez que
  // imitar: generalizarla a 'lo que publica un TStyledControl' la daria tambien de Text, falsa
  // la plantada: la del lint de estilos (Mcp.Tools.Styles.LintStyles) hasta el 28-oct-2026
  Regla('un StyleLookup de un form leido a mano',
    '\bSameText\(\s*\w+\s*,\s*''StyleLookup''\s*\)',
    ['Lsp.Styles.pas/LookupsDeForm', 'Lsp.DesignerMeta.pas/PistaDeEstilo'],
    'LookupsDeForm (Lsp.Styles): los StyleLookup con valor de un form, y si toma sus estilos de un StyleB' +
    'ook que no se lee (el suyo, el de otro form, el de su ancestro); lo juzgan la nota DSGN-175 y el lin' + 't',
    '  if not (SameText(Prop, ''StyleLookup'') and LeeLiteralDeForm(Valor, Lookup)) then Continue;');
  // ...y la CLAVE de una ruta real escrita a mano (V82 de la 1.23.1): los tres recorredores de Lsp.Guard guardaban
  // LowerCase(RealPath(..)) en un TStringList sin mayusculas, que compara con el locale y daba ss y la eszett por la
  // misma: WalkFiles se saltaba la segunda carpeta y CopiaArbol no la copiaba (medido). La clave es ClaveDeRuta, en
  // un TDictionary
  Regla('la clave de una ruta real a mano',
    '\b(?:(?:Ansi)?(?:Lower|Upper)Case|SinMayusculas)\(\s*(?:SinBarraFinal\(\s*)?RealPath\(|\bRealPath\([' +
    '^()]*\)\)?\.To(?:Lower|Upper)\b',
    [],
    'ClaveDeRuta (Lsp.Rutas): la clave que junta lo que junta el disco (las mayusculas invariantes), comp' +
    'arada exacta; un LowerCase separa la ene de su mayuscula y un TStringList sin mayusculas junta ss y ' +
    'la eszett (V82 de la 1.23.1)',
    '  Vistos.Add(LowerCase(RealPath(Sub)));');
  // ...y la de una UNIDAD de la biblioteca (V98 de la 1.23.1): el escritor (UnidadesDeLaBiblioteca) las guardaba con
  // LowerCase y cuatro lectores las buscaban con .ToLower, que lleva el casing del idioma: con el turco, IOUtils no
  // casaba con System.IOUtils y volvia el E2004 de V79
  Regla('buscar en la lista de la biblioteca a mano',
    '\bBinarySearch<string>\(\s*\w*(?:Unidades|Biblioteca)\b',
    ['Lsp.Discovery.pas/EnLaBiblioteca'],
    'EnLaBiblioteca (Lsp.Discovery): busca por la MISMA clave con la que UnidadesDeLaBiblioteca escribe (' +
    'ClaveDeIdentificador, sin el idioma del usuario); una busqueda a mano monta otra clave',
    '  if TArray.BinarySearch<string>(Unidades, AName.ToLower, Ix) then X := 1;');
  // la peticion al ayudante de render vive en su nombrador (V102 de la 1.23.1): el conversor de V71 la componia a
  // mano y salia sin la version del IDE
  // DaSusClasesAlContenedor: la pregunta de la caja no lleva form ni IDE, no hay nada comun que poner
  Regla('una peticion de render compuesta a mano',
    '\bDefault\(\s*TPeticionRender\s*\)',
    ['Lsp.FormRender.pas/PeticionDeRender', 'Lsp.FormRender.pas/DaSusClasesAlContenedor'],
    'PeticionDeRender (Lsp.FormRender): lo comun de una peticion al ayudante - framework, ruta, la versio' +
    'n del IDE, la raiz -; quien la usa anade lo suyo (Salida, Convierte...)',
    '  Pet := Default(TPeticionRender);');
  // que es una unidad en una carpeta que dcc mira: la biblioteca y, desde V107 de la 1.23.1, la carpeta y el search
  // path del proyecto (el juez de V79 no los miraba y adduses decia que Graphics era Vcl.Graphics con un
  // Graphics.pas al lado del .dpr) ...y TODA ruta con el pliegue del idioma (V105 de la 1.23.1, la clase de V82
  // ampliada): unos 100 sitios guardaban o comparaban rutas con .ToLower (LCMAP_LINGUISTIC_CASING: en turco la I es
  // la i sin punto y __DELPHI-PATCH no era la papelera; en es-ES la I con punto es la i y el signo Kelvin la k, que
  // NTFS separa), AnsiLowerCase, MatchText/IndexText o AnsiSameText. Gramatica PROPIA y declarada (no hay juez de
  // "esta variable es una ruta"): por el NOMBRE de lo que se pliega. Las casas son las que se quedan a proposito,
  // cada una con su razon en el fuente
  // nombra el mutex y la marca de los contenedores un NOMBRE (workspace, perfil) en un fichero: era
  // CarpetaDeWorkspace nuestros ficheros de tablas, releidos por su nombre una huella, no una comparacion
  Regla('una ruta con el pliegue del idioma',
    '\bAnsi(?:Lower|Upper)Case\(|\b\w*(?:Path|Ruta|Dir|Carpeta|Fichero|File|Full|Dproj)\w*(?:\.Trim)?\.To' +
    'Lower\b|\bSinMayusculas\(\s*\w*(?:Path|Ruta|Dir|Carpeta|Fichero|File|Full|Dproj)\w*(?:\.Trim)?\s*\)|' +
    '\b(?:MatchText|IndexText|AnsiSameText)\(\s*\w*(?:Path|Ruta|Dir|Carpeta|Fichero|Full)\w*\s*,',
    ['Lsp.Casa.pas/ClaveDeCarpeta', 'Lsp.Casa.pas/NombreSinChoques', 'Lsp.DesignerMeta.pas/MetaTable',
     'Lsp.DesignerMetaGen.pas/HuellaDeCarpetas'],
    'los jueces del disco (Lsp.Rutas): SameFileName la igualdad, RutaEnLista una lista, RutaDentroDe el "' +
    'dentro de" y ClaveDeRuta la clave de un diccionario o de un hash (V105 de la 1.23.1)',
    '  Clave := AFichero.ToLower;');
  // ...y la forma de esa clave, escrita en un sitio mas a proposito: Lsp.ShaCache la comparten los renderizadores,
  // que no llevan Lsp.Rutas ni lo que arrastra (V105)
  Regla('la clave de una ruta del disco a mano',
    '\.ToUpperInvariant\b',
    ['Lsp.Rutas.pas/ClaveDeRuta', 'Lsp.ShaCache.pas/CachedFileSha256'],
    'ClaveDeRuta (Lsp.Rutas): las mayusculas invariantes son la clave de una ruta; escrita a mano en otro' +
    ' sitio se separa de la que leen los demas',
    '  K := ARuta.ToUpperInvariant;');
  // ...y lo que NO es una ruta (V108 de la 1.23.1): .ToLower y .ToUpper llevan el casing del idioma del usuario
  // (medido con LCMapStringEx: en turco INIT no era init, una busqueda de items no encontraba Items y TEdit.ToUpper
  // era TED<I con punto>T). Ni uno en src: lo que no es una ruta va por SinMayusculas (Lsp.Pascal), una ruta por
  // ClaveDeRuta, y un nombre ASCII por LowerCase/UpperCase
  Regla('el pliegue del idioma a mano',
    '\.To(?:Lower|Upper)\b',
    [],
    'SinMayusculas (Lsp.Pascal) para lo que no es una ruta, ClaveDeRuta (Lsp.Rutas) para una ruta: .ToLow' +
    'er y .ToUpper llevan el casing del idioma del usuario (V108 de la 1.23.1)',
    '  Cmd := Params.Command.Trim.ToLower;');
  // el de FMX.Types, que indexa StyleName.ToLowerInvariant
  Regla('el pliegue invariante a mano',
    '\.ToLowerInvariant\b',
    ['Lsp.Pascal.pas/SinMayusculas', 'Lsp.Styles.pas/ClaveDeEstilo'],
    'SinMayusculas (Lsp.Pascal): EL pliegue de lo que no es una ruta; escrito a mano en otro sitio se sep' +
    'ara de el en cuanto uno de los dos cambie',
    '  K := S.ToLowerInvariant;');
  Regla('las unidades de una carpeta a mano',
    '''\.dcu''.*''\.pas''|''\.pas''.*''\.dcu''',
    ['Lsp.Discovery.pas/UnidadesEnCarpetas'],
    'UnidadesEnCarpetas (Lsp.Discovery): los .dcu y .pas de una carpeta, por la clave con que se buscan (' +
    'ClaveDeIdentificador), sin bajar a subcarpetas: lo que dcc encuentra por su nombre',
    '  if MatchText(TPath.GetExtension(F), [''.pas'', ''.dcu'']) then X := 1;');
  // la linea "  Could not capture: <motivo>" del nodo estaba a mano en cinco sitios y la sexta salida (NODE-028, sin
  // bus de sesion) no la llevaba: el servidor decia DESK-018 "el nodo no dijo por que" (C13 de los revisores de la
  // 1.19.0; V26 de la 1.23, 24-oct-2026)
  // EL escritor EL lector
  Regla('la linea de fallo del nodo',
    '\bNODO_NO_PUDE\b',
    ['McpDesktopNode.dpr/NoPude', 'Lsp.RemoteRun.pas/MotivoDelNodo'],
    'NoPude (McpDesktopNode): toda salida del nodo que no pudo escribe su motivo con la marca que lee Mot' +
    'ivoDelNodo; la que no la lleve, el servidor la cuenta como un nodo que no dijo por que',
    '      Writeln(''  '', NODO_NO_PUDE, '' '', Bus.Error);');
  // ...y su codigo de Windows detras (V85 de la 1.23.1; fila desde V106): UN escritor y UN lector
  // EL escritor EL lector
  Regla('el codigo de Windows del nodo',
    '\bNODO_CODIGO_WIN\b',
    ['McpDesktopNode.dpr/NoPude', 'Lsp.RemoteRun.pas/CapturaDenegada'],
    'NoPude (McpDesktopNode) lo escribe detras del motivo y CapturaDenegada lo juzga',
    '    if L.Contains(NODO_CODIGO_WIN + ''5'') then');
  // una linea de la salida del nodo leida a mano (V106 de la 1.23.1): cada lector la leia a su manera (Trim,
  // TrimLeft, Contains) y la cabecera de las ventanas se buscaba con Contains, que tomaba por ella una ventana con
  // la marca en su titulo
  Regla('una linea del nodo leida a mano',
    '\.(?:StartsWith|EndsWith|Contains)\(\s*NODO_(?:NO_PUDE|CODIGO_WIN|CAPTURA|VENTANAS|VENTANA)\b',
    ['Lsp.RemoteRun.pas/EsCabeceraDeVentanas'],
    'LineaDelNodo y EsCabeceraDeVentanas (Lsp.RemoteRun): la marca y su valor, sin blancos',
    '    if L.TrimLeft.StartsWith(NODO_CAPTURA) then');
  Regla('la forma de los atomos del RTL',
    '''(?:ControlOfs|WndProcPtr|FIREMONKEY%|Delphi%\.8X)''',
    ['Lsp.AtomosRtl.pas/*'],
    'Lsp.AtomosRtl: los atomos globales que deja un proceso VCL/FMX muerto sin finalizar (llena la tabla,' +
    ' Windows no arranca ningun proceso: 0xC0000142); lo que matamos, lo limpiamos ahi',
    '  N := Format(''Delphi%.8X'', [Pid]);');
  Regla('la propiedad que elige las partes de un componente',
    'EndsWith\(''ClassName''',
    ['Lsp.FormRender.pas/PartesDeClaseNoInstalada'],
    'PartesDeClaseNoInstalada (Lsp.FormRender): lo saltado bajo las partes de una clase que la tabla no t' +
    'iene no se confirma (DSGN-154/163)',
    '  if P.EndsWith(''ClassName'', True) then');
  Regla('el argumento de una llamada a Register* leido a mano',
    '\\s\*\\\(\(\.\*\?\)\\\)\\s\*;',
    ['Lsp.DesignerMetaGen.pas/NombresRegistrados'],
    'NombresRegistrados (Lsp.DesignerMetaGen): EL lector del argumento de una llamada Register* (Registra' +
    'dosEnPaleta y RegistradasAlEjecutar solo le dan el nombre de la rutina)',
    '  for var Mt in TRegEx.Matches(T, ''(?is)RegisterClass\s*\((.*?)\)\s*;'') do');
  // (y el tipo por defecto de un recurso de add-resource, el que pone el IDE en Resources and Images, medido el
  // 18-dic-2026: un literal, en su nucleo; W24 de la 1.35)
  Regla('un .rc leido a mano',
    '''[^'']*(?i:rcdata|rcinclude|#include)[^'']*''',
    ['Lsp.Styles.pas/LeeRc', 'Lsp.ProjectUnits.pas/AddProjectResourceNucleo'],
    'LeeRc (Lsp.Styles): EL lector del .rc, por tokens como brcc32; la segunda barrera y el lint le pregu' +
    'ntan (la puerta es brcc32 en su contenedor)',
    '  for M in TRegEx.Matches(T, ''^\s*(\w+)\s+RCDATA\s+"([^"]+)"'') do');
  Regla('el recorrido del parser con sus lineas',
    '\.SourceLine\b',
    ['Lsp.DesignerBin.pas/LineaQueElParserLeeDistinta'],
    'LineaQueElParserLeeDistinta: EL juez de la forma de las lineas de un form, el recorrido de ObjectTex' +
    'tToBinary con el TParser del IDE; otro recorrido seria otro juez',
    '  L := Parser.SourceLine - 1;');
  Regla('un literal de form leido a mano',
    'Trim\(\s*\[\s*''''''''\s*\]\s*\)|StartsWith\(\s*''''''''\s*\)\s*and\s*[\w.]+\.EndsWith\(\s*''''''''\s*\)',
    [],
    'LeeLiteralDeForm / NombreDeValor (Lsp.DesignerBin): .Trim(['''''''']) en los estilos y las comillas quit' +
    'adas a mano en el renombrado no leian ni #N ni trozos (revision de la 1.17.0; P5)',
    '  N := V.Trim(['''''''']);');
  // sin casa desde el 18-oct-2026: la regex de EsNumeroDeForm / EsEnteroDeForm (la de ValidStyleValue y la del
  // entero del juez eran copias, y aceptaron -$FF; segunda revision de la 1.17.0) no veia los sufijos con que el IDE
  // escribe un TDate, un Single o un Currency (DSGN-092 en un 41500.5d que se escribe por codigo; lote 3 del censo)
  Regla('la gramatica de un numero de un form',
    '\\d\+\(\?:\\\.\\d\+\)\?|\\\$\[0-9A-Fa-f\]\+',
    [],
    'TipoDeValorDeForm (Lsp.DesignerBin): el parser del IDE y el tipo con que deja el valor; EsNumeroDeFo' +
    'rm, EsEnteroDeForm y EsNumeroDeFloat le preguntan',
    '  if TRegEx.IsMatch(V, ''^-?\d+(?:\.\d+)?$'') then');
  Regla('una linea de propiedad de un form compuesta a mano',
    '''\s+[A-Za-z_][\w.]*\s+=\s+''\s*\+|\b\w*Prop\w*\s*\+\s*'' = ''\s*\+',
    [],
    'LineasDePropiedad (Lsp.DesignerBin): Prop = valor, y sus trozos en las lineas de debajo como el IDE ' +
    '(revision de la 1.17.0; la plantilla del frame FMX, 2.3 de la 1.18.0)',
    '  T := ''  Size.Width = '' + FlotanteFmx(320);');
  // (con el juego en cualquier orden: uno que empezaba por la comilla se le escapaba, C1-3 de la 1.28) (F6 del
  // cierre de la 1.34: P.Valor[1] se le escapaba - \w no ve el punto - en Lsp.Styles)
  // la plantada: la de Lsp.DesignerEdit.AlObjetoCargado hasta el 7-nov-2026, que la regla no veia (C1-3 de la 1.28)
  Regla('un valor de bloque preguntado a mano',
    'CharInSet\(\s*[\w.]+\[1\]\s*,\s*\[[^\]]*''[(<{]''',
    ['Lsp.DesignerBin.pas/EsValorDeBloque'],
    'EsValorDeBloque: una lista, un bloque binario o una coleccion (2.3 de la 1.18.0: tres a mano)',
    '  if CharInSet(P.Valor[1], ['''''''', ''#'', ''('', ''<'', ''{'']) then');
  // la linea de un EVENTO: otra pregunta (su valor es un identificador, o nada), sobre lineas que el recorrido ya
  // dio por propiedades; con puntos desde la 1.37 (EditLabel.OnClick, B1)
  Regla('la regex de una linea de propiedad',
    'PATRON_IDENT_PUNTOS\s*\+\s*''\)\\s\*=',
    ['Lsp.DesignerBin.pas/RegexDeLineaDePropiedad', 'Lsp.DesignerBinding.pas/*'],
    'RegexDeLineaDePropiedad (de LineaDePropiedad): PropRaw de layout tenia su copia literal y tomaba un ' +
    'item de una coleccion por una propiedad del objeto (P2 de la segunda revision de la 1.17.0); desde l' +
    'a 1.35 el literal vive en la fabrica que la compila (LineasDeForm la compila una vez por recorrido)',
    '  M := TRegEx.Match(L, ''^('' + PATRON_IDENT_PUNTOS + '')\s*=\s*(.*)$'');');
  // el BOM de UTF-16 LE (FF FE): la otra pregunta, la de la codificacion
  Regla('binario por el primer byte',
    '\[\s*0\s*\]\s*=\s*\$FF\b',
    ['Lsp.DesignerForma.pas/DesignerShapeOf', 'Lsp.Codificacion.pas/KindDeBom'],
    'DesignerShapeOf: solo $FF tambien es el BOM de un texto UTF-16 LE; IsBinaryStyle era la quinta copia' +
    ' del fallo del 24-sep (P3 de la segunda revision de la 1.17.0)',
    '  if (B[0] = $FF) or EsFirmaFmx(B) then');
  Regla('la distancia de edicion',
    'Min\s*\(\s*Min\s*\(',
    ['Lsp.Pascal.pas/EditDistance'],
    'EditDistance (Lsp.Pascal): vivia dentro de delphi_help (1.17.0)',
    '  D[J] := Min(Min(D[J] + 1, D[J - 1] + 1), P + C);');
end;

procedure Reglas7;
begin
  // OTRA pregunta: la lista de los nombres a dos letras o menos
  Regla('el mas parecido',
    '\bEditDistance\s*\(',
    ['Lsp.Pascal.pas/ElMasParecido', 'Mcp.Tools.Help.pas/OneTool'],
    'ElMasParecido (Lsp.Pascal): el UNICO a la menor distancia; delphi_help tenia su copia (revision de l' + 'a 1.17.0)',
    '  if EditDistance(A, C) < Mejor then');
  Regla('convertir un designer con la RTL',
    '\b(?:Object(?:Resource|Binary)ToText|ObjectTextTo(?:Resource|Binary))\s*\(|\.ReadResHeader\b',
    ['Lsp.DesignerForma.pas/DesignerAFlujo', 'Lsp.DesignerForma.pas/DesignerBinarioATexto',
     'Lsp.DesignerForma.pas/DesignerTextoARecurso'],
    'DesignerAFlujo / DesignerBinarioATexto / DesignerTextoARecurso (Lsp.DesignerForma): el servidor y el' +
    ' renderizador convertian cada uno con su llamada a la RTL (P10 de la segunda revision de la 1.17.0)',
    '  ObjectBinaryToText(Bin, Texto);');
  // ...y ese conversor lo corre SOLO un proceso de 32 bits, el ayudante: el servidor se lo pide (V71 de la 1.23.1)
  Regla('el conversor de forms fuera del ayudante de 32 bits',
    '\bDesignerBinarioATexto\s*\(|\bDesignerTextoARecurso\s*\(',
    ['FormRender.Comun.pas/LineasDelDesigner', 'FormRender.Comun.pas/EscribeComoElIde',
     'FormRender.Comun.pas/ConvierteComoElIde'],
    'ConversionDelIde (Lsp.FormRender): en el servidor, Win64, Extended es Double y un flotante convertid' +
    'o salia con otras cifras - to-text con 17 decimales, to-binary con otros bytes (V71, medido con conv' +
    'ert.exe el 27-oct-2026)',
    '  AText := DesignerBinarioATexto(ABytes);');
  Regla('la clave del nombre de un estilo',
    '\.StyleName\.ToLower|\bSinMayusculas\(\s*[\w.\[\]]*\.StyleName\s*\)|SameText\(\s*[\w.\[\]]*\.StyleNa' + 'me\b',
    [],
    'ClaveDeEstilo (Lsp.Styles), la de FMX: ToLowerInvariant (P7 de la segunda revision de la 1.17.0: Sam' +
    'eText en FindStyle y Child, ToLower en el lint)',
    '  if SameText(O.StyleName, AStyleName) then');
  // OTRO Padres: los hijos de cada clase, en el generador
  Regla('la cadena de clases de la tabla',
    '\bPadres\.TryGetValue\s*\(',
    ['Lsp.DesignerMeta.pas/TMetaTable.CadenaDe', 'Lsp.DesignerMetaGen.pas/TGenerador.ResuelveAyudantes'],
    'TMetaTable.CadenaDe: la cadena de una clase hasta su raiz, con su tope (revision de la 1.17.0: cada ' +
    'pregunta de la tabla la recorria a mano)',
    '  while Padres.TryGetValue(C, P) do');
  Regla('el designer de una unidad',
    '(?:ChangeExtension|ChangeFileExt)\s*\([^;]*''\.(?:dfm|fmx)''\)',
    [],
    'DesignersDeUnidad (Lsp.JuicioDeForms), la inversa de UnidadDeDesigner (2.2 de la 1.18.0: cinco a man' +
    'o), y DesignerDeUnidad, el de un marco por ExtDelDesigner (B19 de la 1.35: Lsp.Scaffold, unas quince' + ')',
    '  F := ChangeFileExt(Pas, ''.dfm'');');
  Regla('las extensiones de un proyecto a mano',
    '\[\s*''\.dp(?:r|k|roj)''(?:\s*,\s*''\.dp(?:r|k|roj)'')+\s*\]',
    ['Lsp.Dproj.pas/EsFuentePrincipal'],
    'EsFuentePrincipal (.dpr/.dpk) y EsProyectoOSuFuente (.dproj o su fuente principal), junto a DprojDe/' +
    'DprDe: eran seis listas de "proyecto" y cinco de "fuente principal" a mano, y la de delphi_test deja' +
    'ba fuera el .dpk mientras su negativa lo daba por bueno (R1 de Fable, depuracion de la 1.23)',
    '  if MatchText(TPath.GetExtension(F), [''.dproj'', ''.dpr'']) then');
  // el enlazador busca el nombre de DESARROLLO de una libreria (-lz -> libz.so): otra regla, la de ld
  Regla('el binario de Android en el apk compuesto a mano',
    '''lib''\s*\+[^;]*''\.so''',
    ['Lsp.Dproj.pas/LibreriaDelApk', 'Lsp.BuildRunner.pas/CompletaEnlacesDev'],
    'LibreriaDelApk, lib<proyecto>.so como los targets ($(DllPlatformPrefix)$(MSBuildProjectName).so); lo' +
    ' que deja el build es NombreDelBinario (con OutputExt, lib<p>.<ext>, medido). Lo componian a mano el' +
    ' manifiesto de Android y ResolveBuildOutput (R11 de Fable, depuracion de la 1.23)',
    '  B := ''lib'' + Proyecto + ''.so'';');
  Regla('el .dproj compuesto a mano',
    '\+\s*''\.dproj''',
    [],
    'DprojDe tambien para el que se crea (revision de la 1.17.0: Scaffold y ResolveProjectPair lo componi' +
    'an con + ''.dproj'')',
    '  D := Stem + ''.dproj'';');
  Regla('la unidad de un form',
    '(?:ChangeExtension|ChangeFileExt)\s*\([^;]*''\.?pas''\s*\)',
    ['Lsp.DesignerForma.pas/UnidadDeDesigner'],
    'UnidadDeDesigner (revision de la 1.17.0: cuatro a mano, uno en el renderizador)',
    '  P := ChangeFileExt(Dfm, ''.pas'');');
  // SI es el juez de otra pregunta: si el lector de forms del IDE toma un designer de texto por texto - el del
  // "Invalid stream format" al reabrir un .dfm en UTF-16 o UTF-32 (medido el 24-oct-2026, A28 de la 1.23) -, en UNA
  // casa
  Regla('la forma de un designer',
    '\bTestStreamFormat\s*\(',
    ['Lsp.DesignerForma.pas/ElIdeNoLoTomaPorForm'],
    'DesignerShapeOf / DesignerAFlujo (Lsp.DesignerForma): TestStreamFormat llama binario al texto UTF-16' +
    ' y no salta la cabecera del recurso (preview de un .dfm binario, revision de la 1.17.0); si el IDE l' +
    'o carga como form, ElIdeNoLoTomaPorForm',
    '  if TestStreamFormat(S) = sofBinary then');
  Regla('leer la linea de objeto de un form',
    'object\|inherited\|inline|''[^'']*\^(?:\\s\*)?\(?(?:\?i\))?(?:object|inherited|inline)\b|StartsWith\(\' +
    's*''(?:object|inherited|inline)\b',
    ['Lsp.DesignerForma.pas/RegexDeLineaDeObjeto'],
    'LineaDeObjeto (1.12.0: seis regex; la septima, la del renderizador, en la revision de la 1.17.0; la ' +
    'octava, una sola palabra, en layout: 2.3 de la 1.18.0)',
    '  I := TRegEx.IsMatch(Doc.Lines[N].Trim, ''(?i)^inherited\b'');');
  Regla('el literal de cadena de un form a mano',
    '\w = ''''''\s*\+|SetProp\([^;]*''''''',
    [],
    'TrozosDeLiteral / LineasDePropiedad (revision de la 1.17.0: el StyleName de delphi_styles se escribi' +
    'a entre comillas a mano, sin #N ni trozos)',
    '  T := Ind + ''Caption = '''''' + Nombre + '''''''';');
  Regla('el exe de un renderizador de forms',
    '''DelphiFormRender',
    ['Lsp.FormRender.pas/FormRenderExe'],
    'FormRenderExe (1.17.0, delphi_designer preview): el nombre del ayudante se compone en UN sitio',
    '  E := ServerDir(''DelphiFormRenderVcl.exe'');');
  // ...y su gemela del conversor de estilos: la caja de los contenedores lo copiaba por su literal mientras
  // CorreStyleConvert lo lanza por el nombre de StyleConverterExe (C1 del cierre de la 1.26)
  Regla('el exe del conversor de estilos',
    '''DelphiStyleConvert',
    ['Lsp.Styles.pas/NombreDelConversor'],
    'NombreDelConversor (Lsp.Styles): el nombre del conversor en UN sitio, el que lanza y el que se copia',
    '      Mira(ServerDir, ''DelphiStyleConvert.*'');');
  // lo que un programa Delphi recibe por ParamStr, juzgado a mano: cuatro copias de la comilla, y ninguna miraba el
  // vacio que GetParamStr se salta (C7 del cierre de la 1.26)
  Regla('lo que recibe ParamStr juzgado a mano',
    '\.Contains\(\s*(?:''\"''|#34)\s*\)',
    ['Lsp.ProcessLaunch.pas/LlegaAParamStr'],
    'LlegaAParamStr (Lsp.ProcessLaunch): EL juez de un argumento para un programa Delphi, junto a Comilla' + 'sSinEscape',
    '  if AArg.Contains(''"'') then');
  // una linea de un fichero citada en una respuesta sin su corte: el lint de tablas, lo que salto el ayudante, la
  // clase de un insert, el aviso de rename y la posicion fuera de su linea la citaban entera, y ExtractoDeLinea la
  // cortaba sin decirlo (C15 del cierre de la 1.26). El eco del ancla de un bloque (ApplyBlockEdit) es texto del
  // agente, no de un fichero
  Regla('una linea citada sin su corte',
    '(?:\bMsg(?:Fmt)?\(|^\s*\[).*\b\w*(?:Lines|Lineas)\[[^\]]+\]\.Trim\b',
    ['Lsp.Patch.pas/ApplyBlockEdit'],
    'ExtractoDeLinea / LineaCitada (Lsp.Listas): LA cita de una linea en una respuesta, cortada y diciend' + 'olo',
    '    Warns.Add(MsgFmt(SF_DSGN_LINEA_AVISO_FMT, [I + 1, ALines[I].Trim, AMsg]));');
  // ---- C11 del revisor del paisaje del cierre de la 1.26: formatos que ninguna regla miraba una macro $(X)
  // sustituida a mano. Los expansores eran DOS, deuda declarada (ExpandIdeMacros, cuatro pasadas, y
  // ExpandeReservadas, una), mas el $(ATag) de EffectiveProperty, y sustituian par a par volviendo a mirar lo
  // insertado; msbuild no lo mira (medido el 3-nov-2026). Ahora es UNO, sin Replace: la deuda, en cero (C17) (el
  // primer argumento puede llevar comas, una llamada: con [^,]+ se escapaba el de DestinoDeDespliegue, D8 del
  // revisor del paisaje de la 1.28)
  // la plantada: la de Lsp.Dproj.DestinoDeDespliegue hasta el 7-nov-2026, que la regla no veia (D8 de la 1.28)
  Regla('una macro sustituida a mano',
    '\.Replace\(\s*''\$\(|StringReplace\([^;]*?,\s*''\$\(',
    [],
    'ExpandeMacros (Lsp.Dproj): EL expansor de $(X), una pasada, lo insertado no se vuelve a mirar',
    '  R := StringReplace(AtributoDeTramo(AXml, T, ''ProjectRoot'', ''Name'').Trim, ''$(PROJECTNAME)'', P, []);');
  // un $(X) recorrido a mano: eran seis recorridos y dos recortaban el nombre, que msbuild no recorta, aunque la
  // puerta ya lo sabia (H12 de la 1.22): un grupo con '$( Config )'=='' que msbuild aplica se daba por no aplicado y
  // la puerta no juzgaba lo que pone (C18 del cierre de la 1.26, medido con msbuild). HazardScan busca funciones de
  // propiedad con blancos delante del '[': mas estricto, a proposito
  Regla('un $(X) recorrido a mano',
    '\w+\s*:=\s*Pos\(\s*''\$\(''',
    ['Lsp.Dproj.pas/RecorreMacros', 'Lsp.Dproj.pas/HazardScan'],
    'RecorreMacros (Lsp.Dproj): LA gramatica de $(Nombre), el nombre tal cual, una pasada',
    '  P := Pos(''$('', AValor);');
  // la autorizacion de X de una sesion Wayland: la mascara de su fichero vive en el nodo, con su texto
  Regla('la autorizacion de X de Wayland a mano',
    'mutter-Xwaylandauth',
    ['Mld.Sesion.pas/*', 'Mld.Textos.pas/*'],
    'MASCARA_XWAYLANDAUTH (Mld.Sesion): el fichero de la autorizacion por su mascara',
    '  M := Home + ''/.mutter-Xwaylandauth.*'';');
  // la cuenta del servidor la dice Windows por el SID del proceso, nunca el entorno, que pone quien arranca el
  // proceso (formas 13 y 19 de la 1.26)
  Regla('la cuenta leida del entorno',
    '''USER(?:NAME|DOMAIN)''',
    [],
    'NombreDeEstaCuenta y SidDelProceso (Lsp.Sandbox): la cuenta por Windows',
    '  U := GetEnvironmentVariable(''USERNAME'');');
  // (y la comilla que msbuild desescapa, el compositor de al lado de DesescapaDeMsbuild: otro lector, otro formato)
  Regla('el texto del nodo codificado a mano',
    '''%2[25]''',
    ['Lsp.TextoDelNodo.pas/TextoParaElNodo', 'Lsp.TextoDelNodo.pas/TextoDelServidor',
     'Lsp.Dproj.pas/OpcionDeDccConCarpeta'],
    'TextoParaElNodo y su inversa TextoDelServidor (Lsp.TextoDelNodo)',
    '  T := T.Replace(''"'', ''%22'');');
  // la primera y la ultima linea de un trabajo del lanzador: viven en NodeProtocolo.inc, que esta regla no recorre
  Regla('las lineas del lanzador a mano',
    '''___(?:RC|ENV)=''',
    [],
    'JOB_RC y JOB_ENV (NodeProtocolo.inc, src\DesktopNode)',
    '  if L.StartsWith(''___RC='') then');
  // un texto como lo escribe el codificador JSON: JsonEsc (Lsp.RemoteRun) estaba muerto y la peticion de completion
  // lo hacia en linea (el valor de un par, P.JsonValue :=, no es eso: cambia un campo de un objeto)
  Regla('un texto a JSON a mano',
    '(?<!\.)\b(?!Result\b)\w+\s*:=\s*TJSONString\.Create\(',
    ['Lsp.Json.pas/TextoEnJson'],
    'TextoEnJson (Lsp.Json): un texto como lo escribe el codificador JSON de la casa',
    '  Q := TJSONString.Create(S);');
  Regla('el SID del proceso a mano',
    '\bGetTokenInformation\s*\(',
    ['Lsp.Sandbox.pas/SidDelProceso'],
    'SidDelProceso (Lsp.Sandbox): la identidad del proceso, por su token',
    '  GetTokenInformation(Tok, TokenUser, @B[0], N, N);');
  // un JSON leido a mano: 'ParseJSONValue(...) as TJSONObject' caia con un array (ronda 16) y estaba otra vez en
  // upload; el enmascarador recorre cualquier valor
  // (1.29: el parseo de un valor cualquiera, ValorJson, es el de ObjetoJson y el del cuerpo de delphi_api)
  // el armazon MCP (vendor) lee SU protocolo: el cuerpo de una peticion, la respuesta de una tool, el log; las que
  // llevan 'as TJSONObject' leen un objeto (detras de un StartsWith('{'), o el ToJSON de un objeto), y un JSON roto
  // da nil, que el cast deja en nil
  Regla('un JSON leido a mano',
    '\bParseJSONValue\s*\(',
    ['Lsp.Json.pas/ValorJson', 'Lsp.Json.pas/ListaJson', 'Lsp.Json.pas/ListaDeTextos',
     'Lsp.Mascara.pas/EnmascaraConCitas', 'Lsp.Mascara.pas/EnmascaraJsonSalvo', 'MCPServer.JsonRpcProcessor.pas/*',
     'MCPServer.IdHTTPServer.pas/*', 'MCPServer.ToolsManager.pas/*', 'MCPServer.Logger.pas/*'],
    'ValorJson, ObjetoJson, ListaJson y ListaDeTextos (Lsp.Json): un valor, un objeto, una lista (tambien' +
    ' dos veces codificada)',
    '  O := TJSONObject.ParseJSONValue(T) as TJSONObject;');
  // la papelera o la temporal como un trozo de una ruta, por su texto: el juez es EnPapelera / EnTemporal
  // (EnCarpetaLlamada, sobre la ruta canonica); SkipReason es el atajo de los recorredores, que juzgan el texto de
  // lo que recorren sin ir al disco por cada fichero
  Regla('una carpeta del servidor en una ruta por su texto',
    '''\\''\s*\+\s*(?:TrashFolderName|TempFolderName)\b',
    ['Lsp.Busqueda.pas/SkipReason'],
    'EnPapelera y EnTemporal (Lsp.Guard, EnCarpetaLlamada); SkipReason, el de los recorredores',
    '  if P.Contains(''\'' + TrashFolderName + ''\'') then');
  // (R6 de la 1.27: los dos lados, por los FR_ARG_* de FormRenderProtocolo.inc; queda el uso)
  Regla('la orden del renderizador de forms',
    '''[^'']*--(?:path|state|component|nonvisual|root|style|bds)\b',
    ['FormRender.Textos.pas/*'],
    'los FR_ARG_* de FormRenderProtocolo.inc: ComponeOrdenDeRender la escribe y ParseaArgumentos del ayud' +
    'ante la lee (1.17.0; a mano en los dos hasta la 1.27, R6)',
    '  O := ''"'' + Exe + ''" --path "'' + P + ''"'';');
  // sin casa: ComponeLineaDeObjeto recibe la palabra (AClave) y no la escribe asi
  Regla('la linea de objeto de un form',
    '''(?:object|inherited|inline) ''\s*\+',
    [],
    'ComponeLineaDeObjeto la escribe y LineaDeObjeto la lee (1.17.0: el insert de delphi_designer; las pl' +
    'antillas de Lsp.Scaffold la componian a mano)',
    '  L := ''object '' + Nombre + '': '' + Clase;');
  Regla('un componente por su ruta en el renderizador',
    '\bFindNestedComponent\s*\(',
    ['FormRender.Comun.pas/ComponenteDeRuta'],
    'ComponenteDeRuta: UN lector de Marco1.LblAviso, y de la raiz delante, para component= y state= (segu' +
    'nda revision de la 1.17.0: el estado de un frame suelto con su nombre delante no llegaba)',
    '  C := FindNestedComponent(ARaiz, ANombre);');
end;

procedure Reglas8;
begin
  Regla('un flotante de un form',
    '\.0{18}''|ffFixed\s*,\s*16\s*,\s*18|StringOfChar\s*\(\s*''0''\s*,\s*18\s*\)',
    ['Lsp.DesignerBin.pas/FlotanteDeForm'],
    'FlotanteDeForm: el numero de coma flotante como lo escribe el IDE en UN sitio (1.17.0: insert, set y' +
    ' las plantillas FMX)',
    '  V := IntToStr(N) + ''.000000000000000000'';');
  // la gramatica PASCAL que se lee a mano (punto D/E de adivinar-vs-medir; inventario del 10-oct-2026, medida-
  // pascal-copias): las copias de hoy, declaradas; los lectores son Lsp.Pascal (el end. y la cabecera, sobre la
  // vista del codigo) y Lsp.PascalDecl (TLectorPas), y cada copia que pase a ellos sale de la lista
  Regla('el end. de una unidad leido a mano',
    'end(?:\\s\*|\[ \\t\]\*)?\\\.|(?:=|SameText\([^)]*,)\s*''end\.''',
    ['Lsp.Pascal.pas/EndsConPunto'],
    'EndsConPunto (Lsp.Pascal): eran siete sitios con dos ortografias (laxa "end\s*\." y estricta "end\."' +
    ' sola en su linea); la estricta daba BROKEN STRUCTURE sobre un "program P; begin end." que compila (' +
    'inventario y sonda del 10-oct-2026)',
    '  if TRegEx.IsMatch(T, ''(?im)^\s*end\s*\.'') then');
  // (Palabra = '...' es quien consume la respuesta de CabeceraDeFuente; Kind, el tipo de proyecto)
  // el PARSER de declaraciones (la gramatica de la casa, una) lee sus tokens; las posiciones para escribir son de
  // CabeceraDeFuente (revisor 8, 10-oct-2026)
  Regla('la cabecera de una unidad leida a mano',
    '\((?:\?:)?(?:unit\|)?(?:program|library)\||\^\\s\*\(?(?:unit|program|library|package)\b|StartsWith\(' +
    '\s*''(?:unit|program|library|package) ''|(?<!Palabra )(?<!Kind )=\s*''(?:program|library|package)''',
    ['Lsp.Pascal.pas/CabeceraDeFuente', 'Lsp.PascalDecl.pas/TLectorPas.Lee'],
    'CabeceraDeFuente (Lsp.Pascal): eran cinco lectores de unit/program/library/package - solo FindUses v' +
    'eia package, solo CabeceraDeUnit daba posicion, ExecutePatch la queria en una linea (inventario del ' +
    '10-oct-2026; una casa desde el mismo dia)',
    '  M := TRegEx.Match(T, ''^\s*(program|library)\b'');');
  Regla('la seccion interface/implementation buscada a mano',
    '''\^(?:\[ \\t\]\*|\\s\*)''\s*\+\s*\w+\s*\+\s*''\\b''|\^(?:interface|implementation)\[ \]\*\$|(?:\.Trim\.' +
    'ToLower|\bSinMayusculas\(\s*\w+\.Trim\s*\))\s*=\s*''(?:interface|implementation)''',
    [],
    'FinDeSeccion (Lsp.ClausulaUses): la palabra entera en el codigo, este donde este (estaba cinco veces' +
    ' en tres funciones de ProjectUnits; a principio de linea hasta el 18-oct-2026, y una unit de una lin' +
    'ea no tenia seccion). La deuda que quedaba, la linea exacta de InterfaceDigest (delphi_symbols de un' +
    'a carpeta), cerrada en la 1.27 con SeccionEnLineas (B2 del revisor). La de ExecutePatch, la linea qu' +
    'e es la palabra para la declaracion de una rutina visible, la pregunta desde la 1.27 (P10: con "impl' +
    'ementation uses X;" se deshacia el cuerpo)',
    '  M := TRegEx.Match(T, ''^[ \t]*'' + ASec + ''\b'');');
  // el lanzador que viaja al destino compara el binario de un proceso con SU carpeta; solo enlaza Lsp.ProcessLaunch
  // del servidor (Lsp.Rutas traeria el log y el catalogo de mensajes): declarado, y solo puede encoger
  Regla('la forma canonica de una ruta preguntada a Windows',
    '\bGet(?:LongPathName|FinalPathNameByHandle)\w*\s*\(',
    ['Lsp.Rutas.pas/LongCanonical', 'Lsp.Rutas.pas/NombreFinal', 'McpRunJob.dpr/RutaLarga'],
    'Lsp.Rutas: la forma larga (LongCanonical) y la del final de los enlaces (NombreFinal), en UN sitio; ' +
    'dos formas de la misma raiz a la vez rompieron "es la raiz?" y la raiz del workspace quedo borrable ' +
    '(20-sep-2026). Regla desde el 10-oct (11.5): el inventario del 8-oct miro solo src/Server y no vio l' +
    'a del lanzador',
    '  N := GetLongPathName(PChar(P), @B[0], Length(B));');
  // (EncodeText escribe el BOM byte a byte, una forma que esta regla no ve: 2.1g) (EL lector del BOM del principio,
  // KindDeBom, lo preguntan DetectEnc y el lector de settings.ini, que no puede usar Patch: 9.2 de la 1.18.0)
  // (la deuda declarada de 2.1g de la 1.18.0 - el detector suelto de los renderizadores, desde M2 de la 1.18.2
  // FormParaElParser, que pasaba un UTF-16 a UTF-8 para el parser - se pago en A28 de la 1.23: el IDE no carga ese
  // form, y el parser lo lee tal cual. El de la ayuda se fue en r5: pregunta BomUtf8En y CodecDeCharset)
  Regla('decidir la codificacion de unos bytes',
    '\bGetBufferEncoding\b|\$FF\b[^;]*\$FE\b|\$FE\b[^;]*\$FF\b|\$EF\b[^;]*\$BB\b|\$BB\b[^;]*\$BF\b',
    ['Lsp.Codificacion.pas/KindDeBom', 'Lsp.Codificacion.pas/BomUtf8En'],
    'EL detector (DetectEnc, en Lsp.Deteccion) y el BOM de los codecs (BomUtf8En lo lee, EncodeText lo es' +
    'cribe): nadie mas mira unos bytes para decidir que son (24-sep-2026: dos detectores; 1.18.0: los cod' +
    'ecs salen a Lsp.Codificacion y la decision se queda en Patch; desde la 1.28, en Lsp.Deteccion). Kind' +
    'DeBom es GRAMATICA PROPIA declarada (norma 6 del paisaje): el juez de la RTL, TEncoding.GetBufferEnc' +
    'oding, no conoce UTF-32, y su BOM de LE empieza como el de UTF-16 LE',
    '  if (B[0] = $FF) and (B[1] = $FE) then K := ekUtf16LE;');
  // el juez de la RTL (TEncoding.UTF8.IsBufferValid) en UN sitio
  // la salida de un HIJO por su tuberia: UTF-8 o la pagina de la consola (TPaginaDelHijo), otra pregunta que la del
  // detector de ficheros (UTF-8 o ANSI). Tenia su juez propio (LooksUtf8), que esta regla no veia; desde V106 de la
  // 1.23.1 pregunta a este
  // si unos CARACTERES ya leidos salieron de una secuencia UTF-8 entera (el aviso de acentos rotos, EDIT-083): no
  // decide ninguna codificacion, y sin preguntarlo saltaba con espanol correcto (1.38)
  Regla('UTF-8 estricto preguntado a mano',
    '\b(?:ValidUtf8|IsBufferValid)\s*\(',
    ['Lsp.Deteccion.pas/DetectEnc', 'Lsp.Codificacion.pas/ValidUtf8', 'Lsp.BuildRunner.pas/DecodificaHijo',
     'Lsp.Deteccion.pas/MojibakeLines'],
    'si unos bytes son UTF-8 lo contesta el juez de la RTL, TEncoding.UTF8.IsBufferValid (norma 6: habia ' +
    'una copia a mano, la de la 1.17 aceptaba formas largas), y lo pregunta el detector: otro que lo preg' +
    'unte esta decidiendo una codificacion por su cuenta',
    '  if ValidUtf8(B, 0) then K := ekUtf8;');
  // los DOS escritores (con la regla de ida y vuelta y la del primer caracter no ASCII) y la medida de un cuerpo de
  // varios bytes (la otra casa, la creacion de una unit en delphi_edit, salio con createunit en la 1.28: la deuda
  // encoge)
  // la puerta de escribir: el texto que COMPONE el servidor, en la codificacion de su formato (un .job, una nota del
  // vault, un .sdk), con la de ida y vuelta
  // la decision del escritor: como se LEERIAN los bytes ANSI de un fuente sin codificacion (LecturaCambiada); no
  // escribe nada
  // el texto de un form en los bytes que se le dan al parser del IDE, para PREGUNTARLE si lo lee (9.B de la 1.18.0)
  // o para que lea en UTF-8 el texto de un form ancho que to-text convierte (A28 de la 1.23); no escribe nada. Una
  // casa: lint y to-binary la tenian cada uno (run_all de la 1.18.2 lo cazo)
  // EL volcado de un texto a un out= del agente (el logcat de un dispositivo, el log de delphi_build out=): sin la
  // casa, laxo, en UTF-8 con BOM, antes de colocarlo con ColocaContenido (la puerta del producto). Era la casa del
  // logcat de Mcp.Tools.Adb (punto 4 de la 1.18.2); el out= de delphi_build iba a ser la segunda copia y esta regla
  // la cazo (B de la 1.29.3)
  Regla('codificar el texto de un fichero para escribirlo',
    '\bEncodeText\s*\(',
    ['Lsp.Codificacion.pas/*', 'Lsp.Patch.pas/DoEdit', 'Lsp.Puertas.pas/PatchSaveText',
     'Lsp.Deteccion.pas/Measure', 'Lsp.Puertas.pas/EscribeTexto', 'Lsp.Puertas.pas/EncAlEscribir',
     'Lsp.DesignerBin.pas/TextoParaElParser', 'Lsp.Puertas.pas/ColocaVolcado'],
    'quien codifica el texto de un fichero por su cuenta se salta la regla de ida y vuelta y la del prime' +
    'r caracter no ASCII (David, 9-oct-2026): se escribe por PatchSaveText o DoEdit',
    '  B := EncodeText(Texto, K);');
  // su lado de la escritura: lo que se escribe se lee igual (EDIT-122)
  // delphi_read la pregunta para AVISAR (READ-007), no para escribir
  // una URI del motor: si sus bytes se leen SIN perdida; la lectura laxa daria la misma forma a dos uris rotas
  // distintas al compararlas (1.18.2). No escribe
  Regla('la regla de ida y vuelta preguntada a mano',
    '\bBytesVuelvenIgual\s*\(|\bSR_EDIT_BYTES_NO_VUELVEN_FMT\b|\bSR_EDIT_SE_LEERIA_DISTINTO_FMT\b',
    ['Lsp.Puertas.pas/ReescrituraDenegada', 'Lsp.Puertas.pas/LecturaCambiada', 'Lsp.Patch.pas/NotaDeIdaYVuelta',
     'Lsp.Client.pas/TLspClient.UriLegible'],
    'si unos bytes se pueden reescribir lo dice ReescrituraDenegada, con EL detector, y la preguntan los ' +
    'escritores (DoEdit, PatchSaveText, el del vault): esta regla evita una SEGUNDA copia de la pregunta;' +
    ' que un escritor se OLVIDE de hacerla (el del vault, revisor propio de la 4.1) lo caza su bateria, y' +
    ' lo cazara la regla de la puerta de escribir',
    '  if not BytesVuelvenIgual(B, K) then Exit;');
  // la lista de los fuentes (lleva .pas y .inc) salvo la declaracion de SOURCE_EXTS, o el predicado o el recorrido
  // reescritos con ella (4.1 de la 1.18.0) (una LISTA, con comas: comparar una extension con .pas y con .inc es otra
  // familia, la de HuellaDeCarpetas del generador de tablas)
  // (la deuda de delphi_references -*.pas, *.dpr e *.inc SIN .dpk- se pago en el punto 8 de la 1.18.2: recorre
  // MascarasDe(SOURCE_EXTS))
  Regla('las extensiones de un fuente a mano',
    '^(?!\s*SOURCE_EXTS\s*:).*(?:''\*?\.pas''\s*,[^;]*''\*?\.inc''|''\*?\.inc''\s*,[^;]*''\*?\.pas'')|(?:MatchTex' +
    't|TieneExtension)\s*\([^;]*\bSOURCE_EXTS\s*\)|\bin\s+SOURCE_EXTS\b',
    ['Lsp.Extensiones.pas/EsRutaDeFuente'],
    'EsRutaDeFuente (Lsp.Extensiones): la lista estaba escrita a mano en cinco sitios, y el escritor nece' +
    'sita saber si un fichero lo lee dcc (4.1 de la 1.18.0)',
    '  if MatchText(Ext, [''.pas'', ''.dpr'', ''.dpk'', ''.inc'']) then X := 1;');
  // la lista, como extensiones o como mascaras y en cualquier orden - salvo la declaracion de DESIGNER_EXTS, la
  // UNICA, este donde este -, o el predicado o el recorrido reescritos con ella (revisor propio de la 4.1,
  // 9-oct-2026: una excepcion por posicion tapaba tambien una copia dentro de la funcion bajo la que cae la
  // constante)
  // (DesignersDeUnidad recorria DESIGNER_EXTS; desde B19 de la 1.35 compone el par por DesignerDeUnidad y
  // ExtDelDesigner: su casa se fue, la deuda encogio)
  Regla('las extensiones de un designer a mano',
    '^(?!\s*DESIGNER_EXTS\s*:).*''\*?\.(?:dfm|fmx)''\s*,\s*''\*?\.(?:dfm|fmx)''|(?:MatchText|TieneExtension)\' +
    's*\([^;]*\bDESIGNER_EXTS\s*\)|\bin\s+DESIGNER_EXTS\b',
    ['Lsp.Extensiones.pas/EsRutaDeDesigner'],
    'DESIGNER_EXTS, EsRutaDeDesigner y ExtDelDesigner (Lsp.Extensiones): la lista estaba escrita a mano e' +
    'n nueve sitios, y el detector necesita saber si un fichero es un form (4.1 de la 1.18.0)',
    '  if MatchText(TPath.GetExtension(P), [''.dfm'', ''.fmx'']) then X := 1;');
  // la pregunta "es un .style?" sobre la extension de una ruta; una mascara ('*.style') o el nombre de un producto
  // ('.bin.style') son otras (su casa lo pregunta por EL comparador de extensiones, TieneExtension con STYLE_EXTS:
  // A12 de la 1.35)
  Regla('la extension de un estilo a mano',
    'GetExtension\s*\([^;]*''\.style''|TieneExtension\s*\([^;]*\bSTYLE_EXTS\s*\)',
    ['Lsp.Extensiones.pas/EsRutaDeEstilo'],
    'EsRutaDeEstilo (Lsp.Extensiones): estaba comparada a mano en Lsp.TextEdit y Mcp.Tools.Styles, y el e' +
    'scritor necesita saber si un texto lo lee TParser (M4 de la 1.23)',
    '  if SameText(TPath.GetExtension(P), ''.style'') then X := 1;');
  // run-<job>[.exe], run-<job>.job, <job>.out, <job>.pid, <job>.wait.<pid>.exe: los trozos de su formato escritos
  // como literal, fuera de su nombrador
  Regla('los nombres de un trabajo remoto a mano',
    '''run-''|''\.wait\.''|''\.job''|\.wait\(\?:',
    ['Lsp.NombresDeTrabajo.pas/*'],
    'Lsp.NombresDeTrabajo: los compone el servidor (Lsp.RemoteRun), los lee el lanzador (McpRunJob, Linux' +
    ' y Windows) y la nota de un deploy bloqueado busca el del vigia; estaban a mano en siete sitios y le' +
    'idos de tres formas (V38-P5 de la 1.23)',
    '  F := ''run-'' + JobId + ''.job'';');
  // "hay jaula?" (raices de escritura) escrito a mano en vez de preguntarlo
  Regla('la jaula a mano',
    'Length\s*\(\s*WorkspaceRoots\s*\)\s*(?:=|<>|>|<|>=|<=)\s*[01]\b',
    ['Lsp.Lugares.pas/HayJaula', 'Lsp.Settings.pas/IsReadOnlyNow'],
    'HayJaula (Lsp.Lugares): LA pregunta de si hay raices de escritura; estaba a mano en ocho sitios (V30' +
    ' de la 1.23); IsReadOnlyNow (Lsp.Settings), de donde sale WorkspaceRoots, tiene la suya',
    '  if Length(WorkspaceRoots) = 0 then Exit;');
  // la lista de lo que mantiene el IDE (.dproj, .groupproj) salvo la declaracion de PROJECT_EXTS, o el predicado
  // reescrito con ella: el changeset llevaba la suya CON el .dpk, que es un fuente, y negaba apilarlo diciendo que
  // el commit lo negaria (18-oct-2026). Una comparacion con '.groupproj' sola (es un grupo?) es otra pregunta
  // la plantada: la de Lsp.Changeset hasta el 18-oct-2026
  Regla('las extensiones de un proyecto del IDE a mano',
    '^(?!\s*PROJECT_EXTS\s*:).*''\*?\.(?:dproj|groupproj)''\s*,\s*''\*?\.(?:dproj|groupproj)''|(?:MatchText|T' +
    'ieneExtension)\s*\([^;]*\bPROJECT_EXTS\s*\)|\bin\s+PROJECT_EXTS\b',
    ['Lsp.Extensiones.pas/EsRutaDeProyecto'],
    'EsRutaDeProyecto (Lsp.Extensiones): lo que lleva delphi_config y ni delphi_edit, ni delphi_textedit,' +
    ' ni el changeset escriben',
    '  if MatchText(TPath.GetExtension(Op.Path), [''.dproj'', ''.groupproj'', ''.dpk'']) and');
  Regla('una cadena ASCII preguntada a mano',
    '\bOrd\s*\(\s*\w+\s*\)\s*>\s*127\b',
    ['Lsp.Codificacion.pas/IsAscii'],
    'IsAscii (Lsp.Codificacion): estaba en Lsp.TextEdit y en linea en NombreQueElFicheroNoLee, y to-binar' +
    'y iba a por la tercera (4.1 de la 1.18.0)',
    '  for C in S do if Ord(C) > 127 then Exit(False);');
  // el codec de la pagina en que escribe un hijo en su tuberia: la OEM de la CONSOLA (GetConsoleOutputCP, o GetOEMCP
  // sin consola), otro juez y otra pagina, o la ANSI, que pregunta a PaginaAnsi (salio de RunCore en la 1.22.1 para
  // leer git linea a linea)
  Regla('una pagina de codigos a mano',
    'GetEncoding\s*\(|TEncoding\.(?:ANSI|Default)\b|\bGetACP\b|TMBCSEncoding\.Create\s*\(',
    ['Lsp.Codificacion.pas/*', 'Lsp.BuildRunner.pas/DecodificaHijo'],
    'LA pagina ANSI es la de la maquina, medida en UN lector (PaginaAnsi: GetACP, la de TEncoding.ANSI), ' +
    'y los codecs se crean en la casa (CodecDeCharset para la pagina que declara un formato): r5 de la 1.' +
    '18.0, norma 6 del paisaje - el servidor tenia la 1252 clavada en el detector, TEncoding.ANSI en to-b' +
    'inary y en los estilos y TEncoding.Default en el renderizador, tres definiciones de ANSI; y la ayuda' +
    ' creaba su 1252 en cada busqueda',
    '  E := TEncoding.GetEncoding(1252);');
  Regla('fijar la pagina ANSI',
    '\bUsaPaginaAnsi\s*\(',
    ['Lsp.Codificacion.pas/*'],
    'la pagina ANSI la fija la initialization de Lsp.Codificacion con la de la maquina; otra la piden SOL' +
    'O las pruebas (DUnitX, para medir 1251, 1253 o 932 en una maquina 1252). Un sitio del servidor que l' +
    'a cambie lee y escribe en otra pagina que el IDE y dcc',
    '  UsaPaginaAnsi(1251);');
  // deuda declarada (2.1c de la 1.18.0): quien recorre los sitios por su cuenta recalcula sus formas en cada
  // llamada; se va con el cache de formas y el comparador unico de Lsp.Lugares. Por (fichero, funcion): solo puede
  // encoger (ArgPathOutsideDenied y BordeDeMudanza salieron el 25-oct-2026: preguntan HayJaula, V30 de la 1.23)
  // (NegativaDeUnc salio el 23-oct-2026: su lista de raices es la de RaicesDisponibles)
  // (EnUnVault entro el 3-nov-2026 por un Length(TodosLosVaults) y salio el mismo dia: pregunta HayVaults, revisor
  // de baterias de la 1.27) (PurgeServerTemp salio el 24-oct-2026 con la purga de las raices: V31 de la 1.23)
  // (RootItselfDenied salio el 8-nov-2026: pregunta RaizQueContiene, menores de A de la 1.29)
  Regla('las listas crudas de los sitios',
    '\b(?:WorkspaceRoots|WorkspaceReadOnlyRoots|WorkspaceReadOnlyPaths|LugaresDeclarados|LibraryRoots|Lib' +
    'raryReadRoots|TodosLosVaults|RaicesDeLosWorkspaces|RaicesDelModoLocal|SitiosQueNoSeTocan)\b',
    ['Lsp.Settings.pas/*', 'Lsp.Lugares.pas/*', 'Lsp.Guard.pas/InVault', 'Lsp.Guard.pas/JaulaDecide',
     'Lsp.Guard.pas/LugaresProtegidos', 'Lsp.Guard.pas/PathDenied', 'Lsp.Guard.pas/RaicesDisponibles',
     'Lsp.Guard.pas/RaizEnLetraNoConectada', 'Lsp.Guard.pas/ReadOnlyRootOf', 'Lsp.Mascara.pas/ServedDriveLetters',
     'Lsp.Guard.pas/UncFueraDeLugares', 'Lsp.BuildRunner.pas/UnitSourceFolders',
     'Lsp.References.pas/ProjectsCompiling', 'Lsp.Session.pas/TLspSession.FindDproj',
     'Mcp.Tools.Workspace.pas/TDelphiWorkspaceTool.ExecuteWithParams',
     'Mcp.Tools.Workspace.pas/TDelphiProjectsTool.ExecuteWithParams'],
    'Lsp.Settings lee las listas de los sitios y Lsp.Lugares las recorre: quien las recorre por su cuenta' +
    ' recalcula la forma de un sitio en cada llamada (68 llamadas a las formas medidas el 8-oct-2026, ~30' +
    ' de un sitio), y dos formas de un mismo sitio fueron el workspace borrable del 20-sep-2026',
    '  for R in WorkspaceRoots do');
  Regla('la zona de biblioteca cruda',
    '\bLibraryRoots\b',
    ['Lsp.Lugares.pas/*', 'Lsp.Mascara.pas/ServedDriveLetters'],
    'la zona de biblioteca se juzga con LugaresDeLaBiblioteca (en la forma larga) y por la ruta real (Lsp' +
    '.Rutas.EnAlgunLugar): JaulaDecide la juzgaba por el TEXTO de LibraryRoots, y un enlace plantado en u' +
    'na carpeta de la Library Path que apuntase fuera se leia, y una raiz en 8.3 negaba hasta lo suyo (M1' +
    ' de la 1.18.0, medido con la HKCU virtual). La lista cruda queda para Lsp.Lugares y para las letras ' +
    'que se sirven',
    '  for R in LibraryRoots do');
  // (un TMemIniFile vacio que se llena con SetStrings no lee nada)
  // (y TIniQueApunta, el TIniFile que apunta lo que lee el arranque, B10 de la 1.29.1: un TIniFile con otro nombre,
  // que esta regla dejo de ver el dia que nacio)
  // y los BYTES (P2 de la 1.18.0): un flujo que no se abre para escribir es para leer
  // y lo que Windows abre por la RUTA para leer sus recursos (V47 de la 1.23): un modulo como DATOS y el recurso de
  // version de un exe
  // ...y un .chm, que abre itss.dll por la ruta (V220)
  // ...y el hash de un fichero, que lo lee entero por la ruta (forma 10 de la 1.26: la regla no lo veia)
  // excepciones DECLARADAS, cada una con su motivo; solo pueden encoger la ayuda de la instalacion, que encuentra el
  // servidor (Lsp.Docs), no la nombra el agente
  // settings.ini: su lector es Lsp.Settings y no es lugar de ninguna puerta (C1)
  // (y el fichero de conexiones del operador, que lleva credenciales: desde CH9 de la 1.29 lo lee BytesDelIni, el
  // lector de la configuracion del servidor, y su casa propia se fue)
  // LA puerta (LeeBytes, y el fichero abierto para leerlo a trozos, AbreParaLeer: el de LeeTrozoDeBytes, V80 de la
  // 1.23.1, y el de /files, P8 de la 1.29) y el decodificador que usan ella y LeeTexto, tras la puerta
  // el indice que dcc acaba de escribir en la casa del servidor (el juez de un rename, 1.38): lo abre LA puerta
  // (AbreParaLeer) y sobre ese flujo lo lee el lector de JSON de la RTL, sin subirlo entero (53 MB en 16 MB de
  // memoria, medido)
  // (RepoOf leia .git\HEAD a mano: desde la 1.22.2 la rama la da git, RamaDelRepo) (la descarga de /files abria su
  // TFileStream a mano tras ReadPathDenied: desde P8 de la 1.29 la abre AbreParaLeer, como el trozo de delphi_fetch
  // y el de remote-run) el HASH de un fichero que su tool ya paso por la puerta (delphi_fetch, la descarga, el
  // binario de remote-run, lo recien subido): Lsp.ShaCache lo comparten los renderizadores, que no llevan la puerta
  // ni lo que arrastra
  // el RECLAMO de una captura nuestra antes de entregarla por su enlace: apertura EXCLUSIVA (CreateFile
  // GENERIC_READ, sin compartir, borrado al cerrar) y lectura por el handle de lo que su nombrador ya juzgo
  // (CapturaConsumible); hermano de ConsumeAgentCapture (2am de la 1.18.2: MoveFile daba TRUE a varios GET a la vez)
  // programas que NO son el servidor: los renderizadores y el conversor leen lo que el servidor ya paso por su
  // puerta; el nodo y el lanzador corren en el destino
  // (el .pas que decide lo que se carga, anotado: era de AncestroDeClase y de MaestroDeVista, su gemela para una
  // vista FMX; V120 de la 1.24)
  // (la lista de paquetes que le da el servidor; V65 de la 1.24)
  // (el estilo de una peticion: Atiende, la de cada linea de --serve desde la 1.32.0; era Main)
  // (la copia que el servidor le da a convertir en su temporal, V71)
  // los OLFATEADORES: la cabecera de lo que la tool ya juzgo (la forma de un designer o de un estilo, el BOM de un
  // form, la firma ELF de un paquete; el tamano de un PNG ya sale de sus bytes, 2b), por EL lector de cabeceras:
  // eran cuatro TFileStream a mano en IsBinaryDesignerFile, FormAncho, IsBinaryStyle y delphi_package (V34 de la
  // 1.23)
  // el MOTOR de edicion de la jaula: lo que la tool ya paso por la puerta de la jaula (delphi_read, delphi_edit,
  // delphi_textedit, delphi_changeset, el disenador)
  // (DoEdit leia a mano: desde la 1.37 lee por LeeBytes, que apunta lo conocido dentro del cerrojo, H1/D04)
  // la foto del todo o nada: los bytes de lo que la operacion va a tocar, ya juzgado
  // la de Cambiados, movida (W2 de la 1.18.2) su propio log (C5); el hash de lo que sube remote-run ya es el de
  // Lsp.ShaCache (V84 de la 1.23.1)
  // la captura que deja el portal en la carpeta del operador, a memoria (Q2 de la 1.40)
  // el token de las manos del portal, estado del NODO en el destino (B9 de la 1.28)
  // lo de la INSTALACION del IDE, por la ruta que da su RootDir (el registro), no el agente: los BPL de su bin como
  // DATOS (el mapa de paquetes; el icono de una clase en el renderizador, otro programa) y el recurso de version de
  // bds.exe. LoadLibraryEx y GetFileVersionInfo piden la ruta, no unos bytes: no caben en LeeBytes (V47 de la 1.23)
  // ...y el manifiesto de un ayudante del SERVIDOR (junto a su exe, no lo nombra el agente), leido por Windows como
  // recurso para la copia de la caja: no cabe en LeeBytes (1.27)
  Regla('leer sin la puerta',
    'TFile\.(?:ReadAllText|ReadAllLines|OpenText)\b|\.LoadFromFile\s*\(|TMemIniFile\.Create\s*\((?!\s*'''')' +
    '|TIniFile\.Create\s*\(|TIniQueApunta\.Create\s*\(|TStreamReader\.Create\s*\(|TFile\.(?:ReadAllBytes|' +
    'OpenRead|Open)\b|\bTFileStream\.Create\s*\((?![^;]*\bfm(?:Create|OpenWrite|OpenReadWrite)\b)|\bFileO' +
    'pen\s*\(|\bCreateFile\w*\s*\([^;]*GENERIC_READ|\bLoadLibraryEx\w*\s*\([^;]*LOAD_LIBRARY_AS_(?:DATAFI' +
    'LE|IMAGE_RESOURCE)|\bGetFileVersionInfo\w*\s*\(|\.StgOpenStorage\s*\(|\bGetHash\w*FromFile\s*\(',
    ['Lsp.Chm.pas/TChm.Create', 'Lsp.Settings.pas/ComprobarDuplicadosIni', 'Lsp.Settings.pas/LoadSecurity',
     'Lsp.Settings.pas/FijaDelphiVersionEnElIni', 'Lsp.Settings.pas/BytesDelIni', 'Lsp.Puertas.pas/LeeBytes',
     'Lsp.Puertas.pas/AbreParaLeer', 'Lsp.Puertas.pas/TextoDeFichero',
     'Lsp.JuezCompilador.pas/TJuezCompilador.LeeIndice', 'Lsp.ShaCache.pas/FileSha256',
     'Lsp.Capturas.pas/ReclamaCaptura', 'FormRender.Comun.pas/LineasDelDesigner',
     'FormRender.Comun.pas/TextoDeUnidadAnotada', 'FormRender.Comun.pas/LeeConocidos',
     'FormRender.Comun.pas/TCargador.LeeUno', 'FormRender.Fmx.pas/AplicaEstilo', 'FormRender.Vcl.pas/Atiende',
     'DelphiStyleConvert.dpr/Entrada', 'FormRender.Comun.pas/ConvierteComoElIde',
     'Lsp.DesignerForma.pas/PrimerosBytes', 'Lsp.Puertas.pas/RelecturaDe', 'Lsp.Puertas.pas/PatchSaveText',
     'Lsp.Patch.pas/ReadNumbered', 'Lsp.Patch.pas/ExecutePatch', 'Lsp.TextEdit.pas/DoCreate',
     'Lsp.TextEdit.pas/DoEditLine', 'Lsp.Changeset.pas/FingerprintBytes',
     'Lsp.DesignerEdit.pas/NombreQueLaCodificacionNoLleva', 'Lsp.DesignerBin.pas/DesignerFileToText',
     'Lsp.TodoONada.pas/TFotoDeFicheros.Toma', 'Lsp.TodoONada.pas/TFotoDeFicheros.Restaura',
     'Lsp.TodoONada.pas/TFotoDeFicheros.CambioEn', 'Lsp.LogSink.pas/LineasDe', 'Mld.Sesion.pas/SesionGrafica',
     'McpDesktopNode.dpr/EjecutarLinux', 'McpRunJob.dpr/LanzarYVigilar', 'McpDesktopNode.dpr/RecogerCaptura',
     'McpRunJob.dpr/EsBinarioNativo', 'McpRunJob.dpr/Arrancar', 'Mld.DBus.pas/TokenDeLasManos',
     'Lsp.PackageMap.pas/CargaMapa', 'Lsp.Discovery.pas/InfoDelExe', 'FormRender.Comun.pas/IconoPngDeClase',
     'Lsp.FormRender.pas/ManifiestoDelExe'],
    'LeeTexto y LeeBytes (Lsp.Puertas): LA puerta de leer, con el LUGAR por parametro (jaula, IDE, casa, ' +
    'temporal, vault), por la ruta REAL y con EL detector. 41 lecturas iban por su cuenta (inventario del' +
    ' 9-oct-2026, bloque de las puertas de la 1.18.0): el escaner de peligros leia un Import de fuera de ' +
    'las raices y, limpio, el build lo cargaba de alli; un buzon que era una union entregaba y BORRABA lo' +
    ' de detras. Y los de BYTES (P2): 36 medidos; el vault y la inspeccion de una unidad (la cabecera de ' +
    'su designer) los leian sin la puerta',
    '  Xml := TFile.ReadAllText(Dproj);');
  // (revisor de P3: la primera forma solo veia la mitad - ni CreateFile para escribir, ni fmOpenWrite, ni un
  // fmCreate en la linea de abajo, ni un ini, un zip, un RenameFile o el CopiaNuestra publico que copia sin puerta)
  // (J7 del cierre de la 1.34: el recurso de un exe se escribe EN SITIO por BeginUpdateResource)
  // LA puerta (EscribeBytes) y los escritores de la jaula que ya preguntan la suya: el atomico, el de productos, la
  // copia diaria y la sellada de la papelera
  // el nucleo de EscribeBytes y AtomicWrite: temporal, escritura y renombre, que cada uno escribia a su modo (J8 de
  // la 1.28: el de AtomicWrite dejaba el temporal)
  // el manifiesto del ejecutable de una prueba, en su copia del contenedor (J7 de la 1.34)
  // el renombre que insiste ante un lector de un instante (antes en linea en SustituyePorRenombre; la caja de
  // paquetes del render lo llama tambien)
  // la fecha de creacion de lo que el escritor ACABA de sustituir
  // la reserva del nombre de un informe, tras la puerta sobre su carpeta con el nombre mas largo (CREATE_NEW: no
  // pisa nada) la reserva CREATE_NEW de un documento nuevo (1.29.1: era de Mcp.Tools.Report, ReservarNombre)
  // settings.ini: su lector y escritor es Lsp.Settings (C1), ninguna puerta
  // NUL como salida de error de un hijo: no es un fichero (NulParaUnHijo: lo abrian a mano el motor y el juez vivo,
  // 1.32.0)
  // el zip de delphi_package se arma en su temporal de sustitucion junto al destino, ya comprobado por la jaula, y
  // se pone de un golpe (J4 de la 1.34, a la 1.35: armarlo en la casa lo copiaba entre volumenes con el cerrojo
  // global cogido)
  // los recorredores y movimientos de la jaula (no cruzan enlaces; la puerta antes)
  // (ApplyOneConAvisos salio el 3-nov-2026: el move del changeset renombra por RenombraConReintentos tras
  // MovidoDenegado; su TFile.Move cruzaba volumenes, 1.27. Y MueveArbol, MezclaArbol, DeshazMezcla, MoveToTrash y
  // BorrarNucleo el mismo dia: su MoveFile a secas copiaba un FICHERO entre volumenes, J4 de la 1.27) la caja de
  // paquetes del render: lo de la instalacion a NUESTRO temporal, lo que ningun agente nombra y su jaula negaria
  // (V65 de la 1.24)
  // ...y la vuelta de una copia del ayudante cuyo manifiesto Windows no acepto
  // la subida por trozos de delphi_upload (la puerta de la jaula a la entrada; no atomica). La copia de la regla 11
  // del vault ya escribe por la puerta (P7 de la 1.29)
  // el log rota sus bloques y anade al vivo (C5: su propio fichero, append)
  // la restauracion de la foto va por la puerta (EscribeBytes) salvo una ruta que no cabe con el temporal del
  // escritor (GUARD-028): directa, ya aprobada por EscrituraDenegada, porque no devolverla perdia el fichero
  // (revisor de la noche del 10-oct, A-1)
  // programas que NO son el servidor: escriben donde el servidor les dijo, ya comprobado, o en el destino
  // (EjecutarLinux: la del portal que ya esta como la pidio el servidor, tal cual, en Entrega)
  // (lo convertido, en el --out que le da el servidor en su temporal, V71)
  // el token de las manos del portal: estado del NODO en el destino, fuera de la carpeta que cada despliegue
  // reescribe (B9 de la 1.28)
  Regla('escribir sin la puerta',
    'TFile\.(?:WriteAllText|WriteAllBytes|WriteAllLines|AppendAllText|AppendAllLines|Copy|Move|Create|Ope' +
    'nWrite|CreateText|AppendText|Replace)\s*\(|\.SaveToFile\s*\(|TStreamWriter\.Create\s*\(|\bfm(?:Creat' +
    'e|OpenWrite|OpenReadWrite)\b|WritePrivateProfileString\w*\s*\(|\bCopyFile\w*\s*\(|\bMoveFile\w*\s*\(' +
    '|\bCreateFile\w*\s*\([^;]*(?:GENERIC_WRITE|GENERIC_ALL|FILE_WRITE_DATA|FILE_APPEND_DATA|FILE_WRITE_A' +
    'TTRIBUTES|CREATE_ALWAYS|CREATE_NEW|TRUNCATE_EXISTING|OPEN_ALWAYS)|\bzm(?:Write|ReadWrite)\b|\.Extrac' +
    'tAll\s*\(|\bFileCreate\s*\(|\bRenameFile\s*\(|TIniFile\.Create\s*\(|TIniQueApunta\.Create\s*\(|TMemI' +
    'niFile\.Create\s*\((?!\s*'''')|\.UpdateFile\b|\bCopiaNuestra\s*\(|TFile\.Open\s*\([^;]*\b(?:faWrite|fa' +
    'ReadWrite|fmCreateNew|fmOpenOrCreate|fmTruncate|fmAppend)\b|\bBeginUpdateResource\w*\s*\(',
    ['Lsp.Puertas.pas/CopiaAntesDePisar', 'Lsp.Puertas.pas/SustituyePorBytes',
     'Lsp.FormRender.pas/DaSusClasesAlContenedor', 'Lsp.Guard.pas/RenombraConReintentos', 'Lsp.Puertas.pas/Coloca',
     'Lsp.Puertas.pas/PonFechaDeCreacion', 'Lsp.Puertas.pas/ReservaNombreDeDocumento',
     'Lsp.Settings.pas/LoadSecurity', 'Lsp.Settings.pas/FijaDelphiVersionEnElIni',
     'Lsp.ProcessLaunch.pas/NulParaUnHijo', 'Mcp.Tools.Workspace.pas/TDelphiPackageTool.ExecuteWithParams',
     'Lsp.Papelera.pas/BackupFile', 'Lsp.Papelera.pas/GuardaContenidoActual', 'Lsp.Guard.pas/CopiaNuestra',
     'Lsp.Guard.pas/CopiaArbol', 'Lsp.FormRender.pas/CajaDePaquetes', 'Lsp.FormRender.pas/DaSusClasesAlContenedor',
     'Mcp.Tools.FileOps.pas/MoverNucleo', 'Mcp.Tools.Workspace.pas/SubirNucleo', 'Lsp.LogSink.pas/CierraBloque',
     'Lsp.LogSink.pas/Anade', 'Lsp.TodoONada.pas/TFotoDeFicheros.Restaura', 'Mld.Captura.pas/GuardarPNG',
     'McpDesktopNode.dpr/EjecutarLinux', 'FormRender.Fmx.pas/Atiende', 'FormRender.Vcl.pas/GuardaPng',
     'FormRender.Comun.pas/ConvierteComoElIde', 'McpRunJob.dpr/EscribePid', 'McpRunJob.dpr/LanzarYVigilar',
     'McpRunJob.dpr/Anade', 'McpRunJob.dpr/Arrancar', 'Mld.DBus.pas/GuardaTokenDeLasManos',
     'DelphiStyleConvert.dpr/Convert', 'DelphiStyleConvert.dpr/Defaults'],
    'EscribeTexto y EscribeBytes (Lsp.Puertas): LA puerta de escribir, con el LUGAR por parametro (jaula,' +
    ' IDE, casa, temporal, vault), entero o nada y con la copia que pida el lugar. 18 escritores iban por' +
    ' su cuenta (inventario del 9-oct-2026): el vault escribia encima, sin temporal; la semilla del vault' +
    ', los informes, los mensajes de git y los .job sin puerta; get-sdk pisaba un .sdk del IDE sin copia ' +
    'y las libX.so se copiaban al sysroot sin preguntar',
    '  TFile.WriteAllText(Ruta, Texto, TEncoding.UTF8);');
  // (J7 del cierre de la 1.34: borrar por un handle - su disposicion, o un DELETE_ON_CLOSE)
  // LA puerta de borrar fuera de la jaula (BorraFichero) y los temporales que los escritores acaban de dejar (el
  // suyo, la copia que no se llego a usar)
  // la jaula: su borrado de lo que la operacion acaba de dejar, sus recorredores (no cruzan enlaces; la puerta
  // antes), la papelera y el deshacer BorraNombre: borra un NOMBRE sin tocar los atributos del fichero (un enlace
  // duro de fuera los compartia: 11-oct y 20-oct-2026); su TFile.Delete es el respaldo donde el sistema de ficheros
  // no conoce la disposicion Ex (tambien su SetFileInformationByHandle: J7 de la 1.34)
  // la captura propia que se reclama (se lee y se va con el handle: J7 de la 1.34)
  // LA de quitar una carpeta VACIA, con los reintentos (C30 de la 1.28: estaba a pelo en seis; QuitaCarpetasCreadas,
  // MezclaArbol, RecogeVacias, BorrarNucleo y RemoveProfile ya la llaman)
  // la copia recien hecha que no se uso y su marca: UNA, en Lsp.Guard desde la 1.23 (vivia en FileOps y Lsp.Patch la
  // escribia a mano: H7 de la revision del paisaje de Fable)
  // la cuarentena de una subida y el zip a medias de delphi_package: de la jaula, lo que esa misma operacion dejo
  // el log poda sus bloques viejos (C5)
  // programas que NO son el servidor: lo suyo, en el destino o en el temporal
  Regla('borrar sin la puerta',
    'TFile\.Delete\s*\(|\bDeleteFile\w*\s*\(|\bRemoveDir\w*\s*\(|TDirectory\.Delete\s*\(|\bRemoveDirector' +
    'y\w*\s*\(|\bBorraLoNuestro\s*\(|\bBorraNombre\s*\(|\bSetFileInformationByHandle\w*\s*\(|\bFILE_FLAG_' +
    'DELETE_ON_CLOSE\b',
    ['Lsp.Puertas.pas/BorraFichero', 'Lsp.Puertas.pas/SustituyePorBytes', 'Lsp.Puertas.pas/SustituyePorRenombre',
     'Lsp.Puertas.pas/Coloca', 'Lsp.Guard.pas/BorraNombre', 'Lsp.Guard.pas/BorraLoNuestro',
     'Lsp.Capturas.pas/ConsumeAgentCapture', 'Lsp.Capturas.pas/ReclamaCaptura', 'Lsp.Guard.pas/BorraArbolDentro',
     'Lsp.Guard.pas/VaciaDesechable', 'Lsp.Changeset.pas/ApplyOneConAvisos',
     'Lsp.Guard.pas/QuitaCarpetaConReintentos', 'Lsp.TodoONada.pas/TFotoDeFicheros.Restaura',
     'Lsp.Guard.pas/QuitaMarcaDeDueno', 'Lsp.Guard.pas/QuitaCopiaDeSeguridad',
     'Mcp.Tools.FileOps.pas/BorraDeVerdad', 'Mcp.Tools.FileOps.pas/MoverNucleo',
     'Mcp.Tools.Workspace.pas/SubirNucleo', 'Mcp.Tools.Workspace.pas/TDelphiPackageTool.ExecuteWithParams',
     'Lsp.LogSink.pas/Poda', 'McpDesktopNode.dpr/RecogerCaptura', 'McpRunJob.dpr/BorraPid',
     'McpRunJob.dpr/LanzarYVigilar'],
    'BorraFichero (Lsp.Puertas): LA puerta de borrar fuera de la jaula, con el LUGAR (casa, temporal, vau' +
    'lt, IDE con copia); en la jaula, la papelera. Los temporales de remote-run y de git, el buzon y las ' +
    'purgas de la cache del disenador borraban con TFile.Delete o DeleteFile por su cuenta: detras de una' +
    ' union, fuera (revisor de P3, 9-oct-2026)',
    '  TFile.Delete(Ruta);');
  // (las tres de abajo, del revisor de version de la 1.18.0: la de escribir no las veia)
  Regla('mover o copiar un arbol con la RTL',
    'TDirectory\.(?:Move|Copy)\s*\(',
    [],
    'TDirectory.Move siguio cada union de dentro, copio lo de detras a la jaula y BORRO los originales (2' +
    '5-sep-2026): un arbol se mueve renombrando la carpeta (MueveArbol) y se copia sin cruzar enlaces (Co' +
    'piaArbol); las funciones de arbol de la RTL no pertenecen al servidor (CLAUDE.md)',
    '  TDirectory.Move(Origen, Destino);');
  // un programa que NO es el servidor: la carpeta del estado del nodo en el destino (B9 de la 1.28)
  // otro: el lanzador, en el destino, la carpeta de los trabajos junto a la del proyecto que le da PAServer, que un
  // deploy no reescribe (CarpetaDeLosTrabajos, W16 de la 1.35)
  Regla('crear una carpeta sin la puerta',
    '\bForceDirectories\s*\(|\bCreateDir\s*\(|TDirectory\.CreateDirectory\s*\(|\bCreateDirectory\w*\s*\(',
    ['Lsp.Guard.pas/CrearCarpeta', 'Mld.DBus.pas/GuardaTokenDeLasManos', 'McpRunJob.dpr/LanzarYVigilar'],
    'CrearCarpeta (Lsp.Guard): crear una carpeta tolerando la carrera, detras de la puerta de quien la pi' +
    'de; otra que la creara por su cuenta seria otra puerta',
    '  ForceDirectories(Dir);');
  // (V19 de la 1.23) la marca hace que la entrada juzgue la CARPETA de la ruta y no la ruta: solo donde la tool
  // expande el comodin ella misma y juzga cada entrada que case
  Regla('un parametro de ruta que acepta un comodin en el nombre',
    '\[ComodinEnNombre\]',
    ['Mcp.Tools.FileOps.pas/*'],
    '[ComodinEnNombre] (Lsp.Attributes): con un comodin en el nombre, el suelo de la jaula y la forma lar' +
    'ga miran su carpeta (CarpetaDelComodin). Solo el path de delphi_move y delphi_delete, que expanden e' +
    'l comodin y pasan cada entrada por su puerta; en otro parametro, la ruta con * llegaria a una tool q' +
    'ue no la expande',
    '    [ComodinEnNombre]');
  // (V19 de la 1.23, 25-oct-2026) estaba a mano en seis sitios, y en dos sin la puerta delante
  // la plantada: la de Mcp.Tools.Styles hasta el 25-oct-2026
  Regla('preguntar si existe lo que se va a leer, a mano',
    '\(ReadPathDenied\([^()]*\)\s*=\s*''''\)\s*and\s*\(?T(?:File|Directory)\.Exists\s*\(|T(?:File|Directory' +
    ')\.Exists\s*\([^()]*\)\s*and\s*\(ReadPathDenied\([^()]*\)\s*=\s*''''\)|\(ReadPathDenied\([^()]*\)\s*<>' +
    '\s*''''\)\s*or\s*not\s*\(?T(?:File|Directory)\.Exists\s*\(',
    [],
    'ExisteYSeLee (Lsp.Guard): la puerta de leer PRIMERO y despues si existe; lo de fuera ni se pregunta.' +
    ' La nota de una mudanza contaba un $I y una propiedad que salian de la raiz solo si lo de fuera exis' +
    'tia (25-oct-2026): decia a quien no lo lee si estaba',
    '  Esta := (Ruta <> '''') and (ReadPathDenied(Ruta) = '''') and TFile.Exists(Ruta);');
  // (quitar y poner el +R, con LA guarda una vez: CambiaSoloLectura; el que vuelve al restaurar una foto lo ponia
  // Restaura a mano: J6 y D4 de la 1.34)
  Regla('atributos o fechas sin la puerta',
    '\bSetFileAttributes\w*\s*\(|TFile\.SetAttributes\s*\(|\bSetFileTime\s*\(|TFile\.Set(?:CreationTime|L' +
    'astWriteTime|LastAccessTime)\w*\s*\(',
    ['Lsp.Guard.pas/CambiaSoloLectura', 'Lsp.Guard.pas/BorraArbolDentro', 'Lsp.Puertas.pas/PonFechaDeCreacion'],
    'Cambiar un atributo o una fecha ESCRIBE: los de hoy van detras de la puerta de su operacion (el +R d' +
    'e lo propio, restaurar una foto, la fecha de creacion de lo que el escritor acaba de sustituir); uno' +
    ' nuevo se revisa aqui',
    '  SetFileAttributes(PChar(Ruta), FILE_ATTRIBUTE_NORMAL);');
  // C5 de la 1.34: la clave de un item de coleccion (Columns[5].Header.Text) es un formato NUESTRO (no hay otro
  // juez): UN compositor (PrefijoDeItem, con su punto) y sus lectores al lado (PropDeSuLinea, EsDeLaColeccion;
  // ClaveNormal compara). Componer el indice o leer el '[' / '].' de una clave en otro sitio es otro formato
  // (EsDeLaColeccion lee por ClaveNormal: no casa con el patron y no es casa)
  Regla('la clave de un item de coleccion a mano',
    '''\[''\s*\+\s*IntToStr|LastIndexOf\(''\]\.''\)|\.Contains\(''\[''\)|StartsWith\([^)\n]*\+\s*''\[''',
    ['Lsp.Styles.pas/PrefijoDeItem', 'Lsp.Styles.pas/PropDeSuLinea'],
    'Lsp.Styles: la clave de un item la compone PrefijoDeItem y la leen PropDeSuLinea, EsDeLaColeccion y ' +
    'ClaveNormal (MismaClaveDePropiedad compara); habia un Contains(''['') en delphi_styles y un StartsWith' +
    '(P + ''['') en el set (revisores del cierre de la 1.34)',
    '  Clave := Coleccion + ''['' + IntToStr(I) + ''].'' + Prop;');
  // la firma (en literal o byte a byte, entera o sus letras) y el ancho y alto del IHDR leidos de sus bytes 16..23
  Regla('la cabecera de un PNG',
    '\$89\s*[,;]|Ord\(''P''\)[^;\n]*Ord\(''N''\)|\[\s*(?:1[6-9]|2[0-3])\s*\]\s*shl\s*(?:24|16|8)\b',
    ['Lsp.Png.pas/*'],
    'Lsp.Png: la firma, los datos del IHDR y su lector, uno inverso del otro, para el servidor y el nodo ' +
    '(David, 11-oct-2026: "leer un png no lo vamos a desperdigar"; eran el escritor del nodo y dos lector' +
    'es, uno con la firma entera y otro con sus tres letras)',
    '  W := (B[16] shl 24) or (B[17] shl 16) or (B[18] shl 8) or B[19];');
end;

procedure Reglas9;
begin
  // 2an de la 1.18.2: el build iba por cmd.exe /c "rsvars.bat && msbuild ..." en la carpeta del proyecto, y cmd
  // busca 'msbuild' PRIMERO ahi: un msbuild.bat del agente corria con la cuenta del servicio (medido el 13-oct
  // contra produccion). No es una prohibicion: el servidor ejecuta lo que necesite (David: "internamente podemos
  // ejecutar lo que nos convenga, es el agente el que no debe poder"), pero un shell nuevo se declara aqui con su
  // porque: que nada del agente decida que corre ni como ...y no solo cmd: los otros interpretes de Windows (revisor
  // de baterias, 18-oct-2026: la regla solo conocia cmd y ComSpec)
  // la plantada: la linea del build de hasta la 1.18.1
  Regla('lanzar un shell',
    '\bcmd(?:\.exe)?\s+/[cCkK]\b|\bcmd\.exe\b|\bComSpec\b|\b(?:powershell|pwsh|wscript|cscript|bash|mshta' +
    ')(?:\.exe)?\b|\bsh\.exe\b',
    [],
    'Ningun shell en el servidor sin casa declarada: un shell busca en su carpeta actual, expande variabl' +
    'es y lee metacaracteres, y es donde mas cuesta que nada del agente decida que se ejecuta. msbuild va' +
    ' por su ruta (Lsp.ProcessLaunch.ProgramaEnPath), sin cmd (2an de la 1.18.2)',
    '  Orden := Format(''cmd.exe /c ""%s" && msbuild "%s"'', [Rs, P]);');
  // git por su RUTA (1.19.0): se lanzaba 'git.exe ...' por su nombre, y a un nombre sin carpeta CreateProcess lo
  // busca PRIMERO en la carpeta del exe y en la ACTUAL del proceso (por stdio, la de quien lanza el servidor: el
  // repo del agente); medido el 14-oct con una sonda inerte (test_git_por_ruta_119). Todo programa, por su ruta
  Regla('lanzar un programa por su nombre a secas',
    '\b(?:RunCaptured(?:In|Bytes|EnContenedor)?|RunDetached|CreateProcess\w*|ShellExecute\w*)\s*\(\s*''[A-' +
    'Za-z][\w.-]*(?:\.exe)?[ '']',
    [],
    'Ningun programa por su nombre: su ruta completa, encontrada donde el agente no escribe (ProgramaEnPa' +
    'th en el PATH del servidor, o la del IDE), y entre comillas (git.exe a secas hasta la 1.19.0, medido' +
    ' con una sonda inerte el 14-oct)',
    '  Out := RunCapturedIn(''git.exe status'', '''', 1000, C);');
  // ...y tampoco COMPUESTA en una cadena que luego se lanza (GitLinea devolvia 'git.exe -c ...')
  Regla('una orden que empieza por un programa a secas',
    '''(?:git|msbuild|cmd|paclient|adb|dcc\w*|brcc\w*|rsvars)(?:\.exe|\.bat)?\s+[-/\w\"]',
    [],
    'Una orden se compone con la RUTA del programa entre comillas (EnComillas(RutaDeGit) + ...), nunca co' +
    'n su nombre a secas al principio: quien la lance la buscaria en su carpeta actual',
    '  Linea := ''git.exe -c core.fsmonitor=false status'';');
  // que guarda una propiedad de clase: un objeto suyo (TFont, sus sub-propiedades con punto) o una REFERENCIA a un
  // componente (PopupMenu, un Name). Vivia dentro de TipoQueNoCasa (set); prop no la llamo y decia de un PopupMenu
  // "set writes them dotted" (1.20). Esta regla caza la COPIA; el olvido lo caza test_prop_ruta_120
  // la plantada: la de TipoQueNoCasa hasta la 1.19
  Regla('objeto propio o referencia a mano',
    'Desciende\s*\([^)]*ID_COMPONENTE',
    ['Lsp.DesignerMeta.pas/TMetaTable.EsObjetoPropio', 'Lsp.DesignerMeta.pas/RaizDeDiseno'],
    'EsObjetoPropio: si una propiedad de clase guarda un objeto suyo o una referencia a un componente; la' +
    ' piden set, prop y el filtro de info (1.20). RaizDeDiseno pregunta otra cosa con el mismo juez: si l' +
    'a clase juez de una raiz es un componente (un modulo)',
    '  if not F.Tabla.Desciende(AHoja.TypeId, ID_COMPONENTE) then');
  // el recorrido de una clase y sus descendientes: dos copias del mismo BFS sobre Hijas (PublicadaEnDescendiente,
  // PublicadasDeLaFamilia) y el filtro de info iba a ser la tercera (1.20; propuesta de la auditoria de duplicados).
  // La tabla lo llena al leerse
  // la plantada: la de PublicadaEnDescendiente hasta la 1.19
  Regla('recorrer la familia a mano',
    '\bHijas\.TryGetValue\s*\(',
    ['Lsp.DesignerMeta.pas/TMetaTable.RecorreFamilia', 'Lsp.DesignerMeta.pas/TMetaTable.Create'],
    'RecorreFamilia: AClase y sus descendientes por generaciones, con un visitante; la tabla solo llena H' +
    'ijas al leerse (1.20)',
    '  if not Hijas.TryGetValue(Cola.Dequeue, Hs) then');
  // el XML de proyecto (.dproj, .deployproj, .groupproj, .optset, el .sdk del IDE): UN analisis, el de Lsp.Dproj,
  // contrastado con MSXML -el juez que carga el IDE- por test_oraculo_xml. Habia regex y Pos de etiquetas por todas
  // partes, cada una con su forma: quince en la mudanza, diez en el .groupproj, el ancla del Deploy que no veia el
  // Import con la Condition delante (1.20.1, medido contra los Samples). Tres formas: una TRegEx con una etiqueta en
  // el patron, un Pos/IndexOf/Contains de '<Etiqueta' y un literal de regex sobre una etiqueta (la linea de
  // continuacion de una TRegEx). Componer un elemento nuevo (con XmlAtributo / XmlElemento) no es leerlo y no se
  // caza. Medida contra 7a3733d: 39 copias en 5 unidades; NO ve una aguja guardada en una constante (el ANCHOR del
  // Deploy, el Needle de ReadDproj) ni buscar un texto que no es una etiqueta (Contains('minSdkVersion')): esas las
  // caza el revisor, no esta regla
  // el manifiesto de la copia de un ayudante: su UN compositor, que mete las clases COM delante del cierre del que
  // ya lleva el ayudante (1.27); no es XML de proyecto
  Regla('leer o editar XML de proyecto a mano',
    'TRegEx\.\w+\s*\([^;]*''[^'']*</?[A-Za-z(]|\b(?:Pos|PosEx|PosMin|IndexOf|LastIndexOf|Contains|StartsWit' +
    'h|EndsWith)\s*\(\s*''</?[A-Za-z]|''[^'']*</?[A-Za-z]\w*(?:\\s|\(\?:\\s)|\[\^<\]\*',
    ['Lsp.Docs.pas/*', 'Mcp.Tools.DelphiLsp.pas/TDelphiCompletionTool.ExecuteWithParams',
     'Lsp.FormRender.pas/ManifiestoDeClases'],
    'Por Lsp.Dproj (TramosDeEtiqueta, AtributosDeTramo, ValorDeTramo y sus escritores), que ni siquiera t' +
    'iene estas formas: busca ''<'' + la etiqueta que le piden. Lsp.Docs lee el HTML de la ayuda, no XML de' +
    ' proyecto; la completion mira el texto <error> de un detalle del motor; el manifiesto de un ayudante' +
    ' lo compone ManifiestoDeClases',
    '  M := TRegEx.Match(Xml, ''(?i)<VerInfo_MajorVer>([^<]*)</VerInfo_MajorVer>'');');
  // un juez de UTF-8 a mano (V106 de la 1.23.1): LooksUtf8 (Lsp.BuildRunner) miraba la FORMA de las secuencias por
  // sus mascaras y daba por UTF-8 lo que el decodificador rechazaba (sustitutos CESU-8, sobrelargas); el juez es el
  // de la RTL (Lsp.Codificacion.ValidUtf8, IsBufferValid)
  Regla('un juez de UTF-8 a mano',
    '\band\s+\$(?:E0|F0|F8|C0)\s*\)\s*(?:=|<>)\s*\$(?:C0|E0|F0|80)\b',
    [],
    'ValidUtf8 (Lsp.Codificacion), el juez de la RTL: lo medible no se hardcodea',
    '    if (B[I] and $E0) = $C0 then');
  // el comodin de las copias de la papelera (V106 de la 1.23.1): el sello va DETRAS del nombre (TrashStampedName), y
  // la mascara + '-*' que las recoge la escribian a mano el recorredor (WalkFiles) y la llamada que recupera un lote
  Regla('el comodin de las copias de la papelera a mano',
    '''-\*''',
    ['Lsp.Papelera.pas/MascaraDeCopias'],
    'MascaraDeCopias (Lsp.Papelera), junto a su nombrador TrashStampedName y su lector TrashOriginalName',
    '  for F in TDirectory.GetFiles(D, M + ''-*'') do');
  // el valor <cabeza>|<mensaje en partes> del ayudante de render, IGNORED= y NOTLOADED= (V106 de la 1.23.1): se
  // componia a mano tres veces y tenia dos lectores, y el de NOTLOADED= no leia nada sin cabeza o sin separador (F4
  // de los revisores de la 1.33: ReaderError guardaba 'origen|fichero|mensaje' sin LecturaEnPartes y RespondeLoLeido
  // lo partia con Split; la regla solo veia la forma con LecturaEnPartes)
  Regla('el valor cabeza-y-partes del ayudante a mano',
    '\+\s*FR_PARTES_SEP\s*\+|\.(?:IndexOf|Split)\(\s*\[?\s*FR_PARTES_SEP\b',
    ['FormRender.Comun.pas/EnCabezaYPartes', 'Lsp.FormRender.pas/PartesDeLectura',
     'Lsp.FormRender.pas/DeCabezaYPartes', 'FormRender.Partes.pas/LecturaEnPartes'],
    'EnCabezaYPartes (FormRender.Comun) lo compone y DeCabezaYPartes (Lsp.FormRender), su inversa, lo lee' +
    ': IGNORED= y NOTLOADED= son la misma forma',
    '  Responde(FR_NOT_LOADED, E.ClassName + FR_PARTES_SEP + LecturaEnPartes(E.Message));');
  // un texto cortado por la CABEZA a un tope (V106 de la 1.23.1): once sitios cortaban a mano sin la guarda del par
  // sustituto (un emoji en el tope dejaba medio caracter en la respuesta) y uno con ella. Gramatica PROPIA y
  // declarada (no hay juez de "esto es texto"): un Copy(X, 1, N) o un X.Substring(0, N) a un tope que es una cifra
  // de dos o mas o una CONSTANTE; un tope calculado (una posicion) no es un corte de texto y no se mira. Las casas
  // cortan lo que es ASCII por construccion (un hash, un sello, un nombre ya saneado) o lo que va a un registro, no
  // a una respuesta (revisor del paisaje de la 1.26: siete copias se escapaban por la FORMA - un indice o una
  // llamada en el texto, Copy(Lineas[K], 1, N) o Copy(Trim(X), 1, N), y un tope con Min(N, Length(X)) -; ahora se
  // miran)
  // un hash en hexadecimal el SHA-256 en hexadecimal de un nombre un nombre que se sanea a ASCII un sello de fecha
  Regla('cortar un texto por la cabeza a mano',
    '\bCopy\(\s*(?:[^;,()\[\]]|\[[^\]]*\]|\([^()]*\))+,\s*1\s*,\s*(?:(?:\d{2,}|[A-Z_][A-Z_0-9]{2,})\s*\)|' +
    'Min\(\s*(?:\d{2,}|[A-Z_][A-Z_0-9]{2,})\s*,)|\.Substring\(\s*0\s*,\s*(?:(?:\d{2,}|[A-Z_][A-Z_0-9]{2,}' +
    ')\s*\)|Min\(\s*(?:\d{2,}|[A-Z_][A-Z_0-9]{2,})\s*,)',
    ['Lsp.DesignerMetaGen.pas/HuellaDeCarpetas', 'Lsp.RemoteRun.pas/EnsureNodeCurrent',
     'Lsp.Casa.pas/NombreDeAgente', 'Lsp.LogSink.pas/ClaveDeBloque'],
    'PrincipioDeTexto (Lsp.Listas), el gemelo de FinalDeTexto: el corte que no parte un par sustituto',
    '  Msg := Copy(Salida.Trim, 1, 300);');
  // una LINEA de elemento -la sangria, el elemento, el salto- fuera de su compositor (V97 de la 1.23.1): se componia
  // a mano en seis sitios de cuatro unidades con tres saltos (sLineBreak, CRLF, AppendLine), y dos <Key> de la
  // plantilla iban sin el escritor del elemento. Tres formas: una sangria literal delante de XmlElemento, un
  // AppendLine de un XmlElemento y un elemento con su valor entre la etiqueta y su cierre escritos a mano. Config
  // lleva el salto del fichero que edita (otra forma, sin sangria literal) y XmlSelector es otro escritor
  Regla('una linea de elemento XML a mano',
    '''\s+''\s*\+\s*XmlElemento\s*\(|\bAppendLine\s*\([^;]*\bXmlElemento\s*\(|''\s*<(\w+)>''\s*\+[^'']*\+\s*''<' +
    '/\1>''',
    [],
    'LineaXml (Lsp.Dproj): la sangria, el elemento por XmlElemento (escapado) y el salto; lo que se inser' +
    'ta en un fichero que ya existe, su escritor lo deja con el salto del fichero (medido, MideV97)',
    '  R := R + ''            '' + XmlElemento(''Form'', N) + CRLF;');
  // la Condition de un grupo o de un elemento del .dproj escrita o leida a mano: '$(Base_X)'!='', '$(Cfg_N)'!='',
  // '$(Platform)'=='X', '$(Config)'=='Y'. Los nombradores y sus inversas viven en Lsp.Dproj, y la puerta del build
  // las evalua con EvaluaCondicion (revisor C, 21-oct-2026: nadie lo vigilaba)
  // la plantada: el de set-version hasta la 1.20.1
  Regla('la Condition de un grupo del .dproj a mano',
    '(?i)''\$\((?:base|cfg_)|''''\$\((?:platform|config)\)''''\s*[!=]=',
    ['Lsp.Dproj.pas/DefinerCondition', 'Lsp.Dproj.pas/DeployGroupCondition', 'Lsp.Dproj.pas/ConfigCondition'],
    'los nombradores de Lsp.Dproj (GroupCondition y ConfigDefinerCondition componen sin el literal; Defin' +
    'erCondition, DeployGroupCondition y ConfigCondition lo llevan) y la inversa EsGrupoDeClave (sin lite' +
    'ral: compone y compara); la puerta del build las evalua con EvaluaCondicion, no las compara',
    '  if Pos(''$(Base_'' + P + '')'', Cond) > 0 then');
  // el grupo de VALORES de un build elegido o creado a mano - el grupo por su Condition compuesta con un nombrador,
  // o un definidor / grupo de valores escrito con su compositor - fuera de su casa: GrupoDelBuild,
  // AseguraGrupoDelBuild y PonPropiedadDelBuild (Lsp.Dproj), donde el IDE escribe una opcion de una plataforma y una
  // configuracion. Lo elegian cada uno a su manera set-sdk / set-profile, add-searchpath y remove-searchpath
  // (unificacion 1.22.0)
  Regla('elegir el grupo de un build a mano',
    'GrupoConCondicion\s*\(|CondicionNormalizada\s*\([^;=]*\)\s*=\s*CondicionNormalizada\s*\(\s*(?:GroupC' +
    'ondition|DefinerCondition|ConfigDefinerCondition)\s*\(|PlataformaDeGrupo\s*\(|XmlGrupoDeValores\s*\(' +
    '|XmlGrupoDefinidor',
    ['Lsp.Dproj.pas/*', 'Lsp.Scaffold.pas/*'],
    'GrupoDelBuild / AseguraGrupoDelBuild / PonPropiedadDelBuild (Lsp.Dproj); delphi_create compone el .d' +
    'proj entero con los nombradores (Lsp.Scaffold)',
    '  if GrupoConCondicion(Xml, GroupCondition(Plat), G) then');
  // un <ItemGroup Condition="..."> del .deployproj compuesto a mano: lo componian cinco sitios (el manifiesto de
  // Android y el de las demas plataformas, el hueco y el grupo nuevo de CompletaManifiesto, add-deployfile; revisor
  // del 21-oct-2026)
  Regla('un ItemGroup de despliegue compuesto a mano',
    '''\s*<ItemGroup\s',
    ['Lsp.Dproj.pas/XmlGrupoDeDespliegue'],
    'XmlGrupoDeDespliegue (Lsp.Dproj), con las entradas de XmlDeployFile dentro',
    '  B := ''    <ItemGroup '' + XmlAtributo(''Condition'', C) + ''>'';');
  // una <DCCReference> compuesta a mano: delphi_create la componia dos veces al lado del escritor de add-unit
  // (revisor del 21-oct-2026)
  Regla('una DCCReference compuesta a mano',
    '''\s*<DCCReference\s',
    ['Lsp.ProjectUnits.pas/DccRefXml'],
    'DccRefXml (Lsp.ProjectUnits): add-unit, el rename y delphi_create',
    '  R := ''        <DCCReference '' + XmlAtributo(''Include'', I) + ''/>'';');
  // el argumento de una directiva de fichero ($I, $R, $L) troceado a mano: el bucle de DirectivasDeFichero y el
  // Split()[0] de la vista FMX del renderizador, que con un {$R} vacio leia fuera del array (EAccessViolation,
  // medido el 18-oct-2026). Dos formas: partir el Argumento de una directiva, o mirar si un caracter abre una ruta
  // entre comillas
  // la plantada: el de MaestroDeVista hasta el 18-oct-2026
  Regla('trocear el argumento de una directiva a mano',
    '\.Argumento\b[^;]*\.Split\s*\(|CharInSet\(\s*\w+\[\w+\]\s*,\s*\[''''''''\s*,\s*''\"''\]\s*\)',
    ['Lsp.Pascal.pas/TrozosDeDirectiva'],
    'TrozosDeDirectiva (Lsp.Pascal), junto a DirectivasPascal: lo usan la mudanza, la puerta del build y ' +
    'la vista FMX de los renderizadores',
    '  V := D.Argumento.Trim.Split(['' '', #9])[0];');
  // la marca del grupo de clases que el IDE escribe en un modulo de datos: la componia Lsp.Scaffold a mano y nadie
  // la leia - un modulo de datos .dfm de FMX se juzgaba con la VCL (corpus, 18-oct-2026)
  // la plantada: la de Lsp.Scaffold hasta el 18-oct-2026
  Regla('la marca CLASSGROUP del IDE a mano',
    '''CLASSGROUP|\{%CLASSGROUP',
    ['Lsp.Pascal.pas/*'],
    'GrupoDeClasesDe (el lector) y PseudoDirectivaGrupoDeClases (el compositor), en Lsp.Pascal',
    '  S := ''{%CLASSGROUP ''''FMX.Controls.TControl''''}'';');
  // lo que es la raiz de un designer (form, frame, modulo) por el NOMBRE de una clase: una lista (TFrame,
  // TCustomFrame, TDataModule, TForm, TCustomForm, TForm3D) y un sufijo en Lsp.ProjectUnits, 'frame' dentro del
  // nombre en el ayudante, otra lista en check-binding y una regex del ancestro (TForm*, TDataModule*, TFrame*):
  // fallaban en las 39 unidades de los Samples cuya cadena sale de la unidad (18-oct-2026). Tres formas: el nombre
  // solo entre comillas, mirar si un nombre contiene o acaba en frame/datamodule (o empieza por TFrame, TForm...), y
  // la alternancia de esos nombres en una regex. Componer el fuente de una clase nueva (' = class(TFrame)') no es
  // juzgar, y el kind de delphi_create ('frame-vcl') no es una clase: no se cazan
  // la plantada: la de Lsp.ProjectUnits.RaizDeLaCadena hasta el 18-oct-2026
  Regla('la raiz de un designer por el nombre de su clase',
    '''(?:T(?:Custom)?Frame|T(?:Custom|CommonCustom)?Form(?:3D)?|TDataModule)''|\b(?:Contains|EndsWith)\s*\' +
    '(\s*''(?i:t?frame|t?datamodule)''|\bStartsWith\s*\(\s*''(?i:tframe|tdatamodule|tform)''|\b(?:Form|Frame|' +
    'DataModule)\|(?:Form|Frame|DataModule)\b',
    ['Lsp.FormRender.pas/ClaseDelSustituto', 'Lsp.DesignerMetaGen.pas/TGenerador.EsRaiz'],
    'RaizDeDiseno (Lsp.DesignerMeta: la cadena por el motor hasta la clase que la tabla conoce y su categ' +
    'oria por la jerarquia de la tabla) y su escritor y lector del <DesignClass> (DesignClassDeFrame, Rai' +
    'zDeDesignClass); en el ayudante, la clase CARGADA (EsFrame). Su casa: el sustituto que crea el ayuda' +
    'nte (ClaseDelSustituto) y el generador de la tabla, que lee las raices del fuente por su identidad (' + 'EsRaiz)',
    '    if SameText(AUltimo, ''TFrame'') then Exit(''TFrame'');');
  // el mensaje del lector de forms (Format(SPropertyException, ...) de TReader) partido con un formato propio: el
  // servidor lo partia con el INGLES y el RTL del ayudante habla el idioma de Windows (rtl370.de/.fr/.ja; medido el
  // 18-oct-2026: en aleman no nombraba nada, set escribia sin juzgar y el lint perdia la linea). Dos formas: una
  // regex sobre el texto ingles, y el formato del RTL usado fuera de su casa. Mirar si una salida CONTIENE ese texto
  // (las baterias, los tests) no es partirlo
  // (en FormRender.Partes desde DH6 de la 1.29: el conversor de estilos lo usa tambien, y Lsp.Styles reconstruia el
  // formato del suyo)
  // la plantada: la de Lsp.FormRender.IgnoradaDeTexto hasta el 18-oct-2026
  Regla('el mensaje del lector de forms partido a mano',
    'TRegEx\.\w+\s*\([^;]*''[^'']*Error reading|\bSPropertyException\b',
    ['FormRender.Partes.pas/LecturaEnPartes'],
    'LecturaEnPartes (FormRender.Partes): el ayudante o el conversor lo parte con el formato que lo compu' +
    'so, en su idioma, y lo manda en partes (FR_PARTES_SEP); el servidor lo lee con PartesDeLectura (Lsp.' +
    'FormRender)',
    '  M := TRegEx.Match(ATexto, ''\AError reading ([^.:\s]+)\.([^:\s]+): (.+)\z'');');
  // que una linea de un form es un EVENTO, por el prefijo On: los de un TDataSet (AfterOpen, BeforePost) y los de un
  // TWebModule (BeforeDispatch) no lo llevan, y check-binding los daba por buenos sin manejador o con el suyo en
  // public (medido el 18-oct-2026). Dos formas: el patron 'On' + identificador, y mirar si un nombre empieza por On
  // la clausula requires de un paquete leida con una regex: sobre el codigo con las directivas en blanco, y add-
  // requires la reescribia sin sus {$IFDEF} ni sus comentarios (medido el 18-oct-2026: vcl pasaba a ser de todas las
  // plataformas)
  // la plantada: la de Lsp.ProjectUnits.ClausulaRequires hasta el 18-oct-2026
  Regla('la clausula requires leida con una regex',
    'TRegEx\.\w+\s*\([^;]*''[^'']*\brequires\b',
    [],
    'FindUses con la palabra (APalabra=requires): EL lector de las clausulas, con sus comentarios y sus r' +
    'amas; y ReplaceUses, su escritor (Lsp.ClausulaUses)',
    '  M := TRegEx.Match(Copy(Codigo, Cab.Fin, MaxInt), ''^(\s*)(requires\b\s*(.*?);)'', [roIgnoreCase]);');
  // que una linea es una SENTENCIA, por una lista de palabras clave (el aviso de un metodo partido miraba asi la
  // linea de encima, y dos declaraciones seguidas en un interface avisaban; 18-oct-2026): donde esta cada cuerpo lo
  // sabe el lector
  // la plantada: la del aviso EDIT-101 de Lsp.Patch hasta el 18-oct-2026
  Regla('una sentencia por una lista de palabras clave',
    '''\^\((?:\?:)?if\|while\|for\|case\b',
    [],
    'TUnidadPas (Lsp.PascalDecl): Cuerpos (entre el begin y el end de cada rutina) y FinDeclaraciones (do' +
    'nde acaban las declaraciones)',
    '  S := TRegEx.IsMatch(E, ''^(if|while|for|case|repeat|until|raise|exit|with|begin|try)\b'', [roIgnoreC' + 'ase]);');
  // la plantada: la de Lsp.DesignerBinding hasta el 18-oct-2026
  Regla('un evento por el prefijo On',
    '''(?:\\A|\^\(?)?On''\s*\+|StartsWith\(\s*''On''',
    ['Lsp.DesignerBinding.pas/EsEvento'],
    'EsEvento (Lsp.DesignerBinding): la tabla (Kind m, por la clase del objeto: ClasesDeLasLineas, y la r' +
    'aiz por JuezDeLaRaiz); el nombre solo donde la tabla no sabe, y ahi, declarado',
    '  PATRON_EVENTO = ''On'' + PATRON_IDENT;');
  // lo que es una plataforma (de Windows, de Android, el ABI de su apk) por su nombre: StartsWith('Win'),
  // StartsWith('Android')... en ~20 sitios y SameText(P, 'Android64') para el ABI, dos veces; y tres preguntas con
  // una respuesta ("se compila aqui" por "corre aqui" y por "despliega por PAServer"; censo de jueces, lote 2,
  // 18-oct-2026). Las filas de la tabla (llevan Sistema:) son la casa
  // la plantada: la de Lsp.BuildRunner hasta el 18-oct-2026 (una de nueve)
  Regla('la familia de una plataforma por su nombre a mano',
    '\.StartsWith\(\s*''(?:Win|Android|Linux|OSX|iOS)''|SameText\([^;]*''Android(?:64)?''\s*\)|^(?!.*\bSistem' +
    'a\s*:).*''(?:arm64-v8a|armeabi-v7a)''',
    [],
    'la tabla PLATAFORMAS de Lsp.Dproj y sus preguntas: SistemaDePlataforma, SistemaDelPAServer, CorreEnE' +
    'staMaquina, ExtensionDeEjecutable, CarpetaDeLibreriasDelApk',
    '  if APlat.StartsWith(''Android'', True) then');
  // una ruta LEIDA de un fichero, resuelta a mano: IsPathRooted da por completas "\x" y "X:y" y GetFullPath las
  // resolvia contra el PROCESO del servidor (A9 y A9b de la 1.23, la puerta del build incluida). Las casas son las
  // que solo preguntan si el texto cuelga de la carpeta
  // (la mudanza y el nombre a secas de delphi_test preguntan desde la 1.35 a Lsp.Rutas.EsRutaConRaiz, que no lanza
  // con un '|' o unas comillas: revisor de correccion de la ronda 3) un $I relativo se busca ademas por las
  // carpetas; el completo o a medias, por RutaDesde
  // la rama de ReadOnlyPaths tras su juez (EntradaDeSitio ya nego lo a medias)
  Regla('una ruta leida resuelta a mano',
    '\bTPath\.IsPathRooted\s*\(',
    ['Lsp.DesignerMetaGen.pas/TGenerador.TextoDeInclude', 'Lsp.Settings.pas/ParseReadOnlyList'],
    'RutaDesde (Lsp.Rutas): como la lee quien la lee, desde su carpeta (msbuild en la del .dproj, el ayud' +
    'ante del render en la del form), y EsRutaAMedias para quien niega lo que no resuelve. El juez de los' +
    ' literales del render y la puerta del build miraban en la unidad del proceso lo que el ayudante y ms' +
    'build leen en la del form o la del proyecto (medido, test_rutas_a_medias_1230)',
    '  if not TPath.IsPathRooted(Cand) then Cand := TPath.Combine(Dir, Cand);');
  // un grupo de una regex que puede no estar (opcional, o mas alla de los que hay) juzgado a mano con Groups.Count:
  // cuatro sitios cada uno a su manera (> 2, < 3, > 3 con Success) teniendo GrupoDe, el que lo sabe (B5 del revisor
  // del paisaje de la 1.28)
  // la plantada: las de Lsp.DesignerForma y Lsp.ClausulaUses hasta el 7-nov-2026 (B5 de la 1.28)
  Regla('un grupo de una regex juzgado a mano',
    '\.Groups\.Count\b',
    ['Lsp.Regex.pas/GrupoDe'],
    'GrupoDe (Lsp.Regex, B5 de la 1.28): el valor del grupo, o vacio si no esta',
    '  if M.Success and (M.Groups.Count > 2) then X := 1;');
  // el final de una edicion del disenador (cerrojo, el form es el que se juzgo, escribir) copiado en cada comando:
  // siete copias, y el delete tuvo el juez DENTRO del cerrojo (J9; C1-2 del revisor de la 1.28)
  // la plantada: las siete de Lsp.DesignerEdit hasta el 7-nov-2026 (C1-2 de la 1.28)
  Regla('el cerrojo y la comprobacion de lo juzgado a mano',
    '(?<!function )\bCambioDesdeQueSeJuzgo\s*\(',
    ['Lsp.DesignerEdit.pas/EscribeLoJuzgado'],
    'EscribeLoJuzgado (Lsp.DesignerEdit, C1-2 de la 1.28): con el cerrojo, solo comprobar y escribir',
    '      Result := CambioDesdeQueSeJuzgo(F, Antes, AntesPas);');
  // la clave de "la linea L de ese fichero" compuesta a mano: estaba con '@' en el changeset y con '|' en la
  // herencia y el renombrado (B9 del revisor del paisaje de la 1.28)
  // la plantada: la de Lsp.Rename hasta el 7-nov-2026 (B9 de la 1.28)
  Regla('la clave de una linea de un fichero a mano',
    '''@''\s*\+\s*ClaveDeRuta\b|ClaveDeRuta\([^;]*\)\s*\+\s*''[|@]''\s*\+\s*(?:IntToStr\(|\w+\.ToString\b)',
    ['Lsp.Rutas.pas/ClaveDeLinea'],
    'ClaveDeLinea (Lsp.Rutas, B9 de la 1.28)',
    '  Hechas.Add(ClaveDeRuta(P) + ''|'' + IntToStr(L0));');
  // el documento de un form "o nil" leido a mano: cinco copias del try / Lee <> '' / nil (B1 del paisaje de la
  // 1.32.0)
  Regla('el documento de un form o nil, leido a mano',
    '\bLee\([^()]*\)\s*<>\s*''''',
    ['Lsp.Styles.pas/TStyleDoc.LeeONil'],
    'TStyleDoc.LeeONil (Lsp.Styles, B1 de la 1.32.0): por EL abridor, o nil',
    '  if TStyleDoc.Lee(P, Doc) <> '''' then Doc := nil;');
end;

function ReglasDelPaisaje: TArray<TRegla>;
begin
  if Todas = nil then
  begin
    Reglas1;
    Reglas2;
    Reglas3;
    Reglas4;
    Reglas5;
    Reglas6;
    Reglas7;
    Reglas8;
    Reglas9;
  end;
  Result := Todas;
end;

end.
