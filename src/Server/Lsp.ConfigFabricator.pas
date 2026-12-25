unit Lsp.ConfigFabricator;

{ The settings file (.delphilsp.json) the engine runs with, ALWAYS ours,
  mined from the .dproj for the configuration and platform the project has
  SELECTED - what the IDE and msbuild build while nobody asks for another.
  It is written to the server's cache (%LOCALAPPDATA%) - user projects are
  never written to.

  The IDE's own .delphilsp.json is never read (1.20.2, David 17-oct-2026:
  "the IDE maintains that json and we do not use the IDE, so we maintain
  ours and ignore the IDE's"): it is written only when the IDE re-sends its
  settings, so on a server it was stale as soon as an agent touched the
  .dproj, and a copy of a project carried one naming the original (measured,
  M4 and Fable 1). Ours is made again on EVERY request, outside the lock that
  keeps its writer, and written only when it changed; Lsp.Session gives it
  again to an engine that is running (which reloads it, the compiler too:
  measured Win64 -> Win32 on a live engine, 18-oct-2026).

  The properties come from THE evaluator of the build (Lsp.Dproj.
  EffectiveProperty: the groups that apply to that build, self-references
  expanded); what CodeGear.Delphi.Targets adds on its own is added here:
  FRAMEWORK_$(FrameworkType) when it is not None (line 151 of the 37.0
  targets), and the library as its lines 132-137 put it (the project's search
  path, then the DelphiLibraryPath of EnvOptions.proj - the IDE's Library
  Path -, and its Debug DCU Path in front with DCC_DebugDCUs). Chaining every
  DCC_Define of every group gave DEBUG and RELEASE at once, a configuration
  that does not exist (measured, T2/M9). }

interface

uses
  System.SysUtils,
  System.Classes,
  Lsp.Discovery;

type
  ELspConfigFabricator = class(Exception);

const
  { Los ambitos de unidad que el IDE reparte a un proyecto nuevo, sin los de
    la VCL (medidos en los Samples de la 37.0): los de todas las plataformas y
    los de Windows. UNA lista para el .dproj que se crea (Lsp.Scaffold) y para
    lo de abajo. }
  AMBITOS_BASE = 'System;Xml;Data;Datasnap;Web;Soap;';
  AMBITOS_WIN64 = 'Winapi;System.Win;Data.Win;Datasnap.Win;Web.Win;Soap.Win;Xml.Win;';
  { POLITICA DE LA CASA, no del compilador: dcc sin -NS no tiene ninguno, y
    'uses Classes' da F2613 (medido el 31-oct-2026, dcc32 y dcc64; msbuild le
    pasa $(DCC_Namespace) y nada mas). Son los que se suponen cuando un
    proyecto no dice los suyos, con ellos 'Classes' es System.Classes, y los
    del generador de las tablas del disenador para los uses sin prefijo del
    fuente de terceros (Lsp.DesignerMetaGen). }
  DEFAULT_NAMESPACES = AMBITOS_WIN64 + AMBITOS_BASE;

{ LOS AMBITOS de unidad con los que compila un proyecto (AXml, su .dproj) en
  APlat/ACfg: su DCC_Namespace efectivo, separado por ';', o los de la
  casa si no dice ninguno (DEFAULT_NAMESPACES). EL lector: lo leia a
  mano el fabricante de ajustes del motor, y lo pregunta tambien el juez de
  "es la misma unidad" de un uses (Lsp.ProjectUnits, V79 de la 1.23.1). }
function AmbitosDelProyecto(const AXml, APlat, ACfg: string): string;

{ LOS ALIAS de unidad con los que compila un proyecto (AXml) en APlat/ACfg,
  como se los da msbuild a dcc (CodeGear.Common.Targets 105-113, UnitAliases):
  su DCC_UnitAlias efectivo DELANTE de los de siempre (los de Generics y, en
  Windows, los de Win*/Dbi*). El motor recibia solo los de siempre: con
  DCC_UnitAlias Legacy=System.SysUtils, dcc compilaba uses Legacy y hover no
  resolvia nada de ella (V119 de la 1.23.1, medido). El hermano de
  AmbitosDelProyecto. }
function AliasDelProyecto(const AXml, APlat, ACfg, ARaizDelIde: string): string;

{ The project (main source, a path) a settings file names in
  settings.project; '' when the file cannot be read or names none. The
  inverse of what FabricateSettings writes there. The engine makes THAT
  file's folder its current directory when it loads the settings (measured
  2026-09-29), so it is the folder an engine holds. }
function ProjectOfSettings(const ASettingsFile: string): string;

{ El PROYECTO con el que contesto el motor, como lo nombran las demas tools:
  el .dproj de ProjectOfSettings (su fuente principal si no hay .dproj); ''
  si los ajustes no nombran ninguno. Lo dicen diagnostics, references y
  rename: una unidad que no lista nadie toma el de mas arriba, y lo que el
  motor dice de ella depende de el. Nunca lanza. }
function ProyectoDeLosAjustes(const ASettingsFile: string): string;

type
  { Con que compila dcc un proyecto, como lo elige el IDE (su configuracion y su plataforma seleccionadas; una que
    no es de Windows, Win32). UNA para el motor (FabricateSettings) y para quien pregunta al compilador
    (Lsp.JuezCompilador, 1.38): con otras opciones, el juez de un rename no diria lo mismo que ve el motor }
  TOpcionesDeDcc = record
    Dcc: string;        // 'dcc32' o 'dcc64'
    Plataforma, Config: string;
    Alias, Defines, Ambitos, Paquetes: string;
    Carpetas: TArray<string>; // las de unidades, objetos, recursos e includes, en su orden
    Pagina: string;     // DCC_CodePage, si el proyecto la fija
    { La linea de opciones, con ACarpetas en el sitio de las suyas. ASalida: donde van las unidades compiladas
      ('' = la del motor, que no escribe en ella) }
    function Linea(const ACarpetas: TArray<string>; const ASalida: string = ''): string;
  end;

{ Las opciones de ADprojPath. Lanza si no se deja leer. }
function OpcionesDeDcc(const ADprojPath: string; const AInfo: TRadStudioInfo): TOpcionesDeDcc;

{ The settings file for ADprojPath, made again from the .dproj, the IDE's
  library and the jail every time it is asked, and written to the cache only
  when its bytes change: the path stays, its disk stamp moves. Returns the
  cached .delphilsp.json path. Raises if the .dproj cannot be mined.
  ACarpetaDeLint, los del motor de lint de una unidad de DEBAJO de la carpeta del
  proyecto (CarpetaDebajoDelProyecto): otro fichero, y otro motor, por carpeta. }
function FabricateSettings(const ADprojPath: string;
  const AInfo: TRadStudioInfo; const ACarpetaDeLint: string = ''): string;

{ Los ajustes de una unidad que ningun proyecto compila: la biblioteca del IDE para Win32 y los ambitos por
  defecto. Sin NINGUNOS, el motor revienta (-32603) con System.SysUtils, System.Classes o una que diga
  TArray<string>, y a la segunda pregunta se cae; con estos las lee todas (medido con el motor a pelo el
  24-dic-2026: 4 de 8 unidades, y ninguna respuesta falsa en 290 posiciones). ACarpeta, la suya, delante, como la busca
  dcc: sin ella el motor no veia a las vecinas, y en 'with F do Total := 3' el Total de F era una local que se llamaba
  igual (revisor de la 1.38: el rename cambiaba lo que hacia, compilando). '' sin RAD Studio. }
function AjustesSinProyecto(const AInfo: TRadStudioInfo; const ACarpeta: string): string;
{ Si el motor puede ENSENAR lo que dice de APath: es de lo que esta sesion
  puede leer (la jaula), de los lugares del IDE o de su zona de biblioteca,
  este o no encendida para los agentes (la firma de un metodo de la VCL sale
  como siempre). EL juez de lo que se recorta de los ajustes del motor y de
  lo que las tools del motor niegan (LSP-038, LSP-039). }
function MotorPuedeEnsenar(const APath: string): Boolean;
{ Las carpetas del search path (DCC_UnitSearchPath) de un proyecto (AXml, su
  .dproj ADprojPath) para el build APlat/ACfg, por EL evaluador, partidas en
  las que el motor puede ensenar (ADentro) y las que no (AFuera). Las leen los
  ajustes del motor y el juez de que unidad es un nombre en un uses
  (Lsp.ProjectUnits.ResolutorDeUnidades, V107 de la 1.23.1). }
procedure CarpetasDelProyecto(const AXml, ADprojPath, APlat, ACfg: string;
  const AInfo: TRadStudioInfo; out ADentro, AFuera: TArray<string>);
{ Las units que el .dpr del proyecto nombra con ruta (in '...') FUERA de lo
  que esta sesion puede leer, por su nombre. No se pueden recortar (son el
  proyecto): completion y signature, que contestan nombres sin decir de
  donde, se niegan (LSP-039). Nunca lanza. }
function UnitsDeFueraDelProyecto(const ADprojPath: string): TArray<string>;
{ La nota de unos ajustes del motor recortados (LSP-037), leida del NOMBRE
  que les pone FabricateSettings (su inversa); '' si no se recorto nada. }
function NotaDeRecorte(const ASettingsFile: string): string;
{ La carpeta de AFile si cuelga por DEBAJO de la del proyecto de ASettingsFile:
  de esa unidad el motor publica los errores y nunca los warnings ni los hints
  (medido el 15-oct-2026 con el motor solo; en la carpeta del proyecto y en una
  hermana publica todo), y lo que lo decide es que la carpeta del "project" de
  sus ajustes sea la suya: FabricateSettings con ACarpetaDeLint (V61 de la 1.25).
  '' en otro caso, y nunca lanza. }
function CarpetaDebajoDelProyecto(const ASettingsFile, AFile: string): string;

implementation

uses
  Lsp.Busqueda,
  System.StrUtils,
  System.IOUtils,
  System.JSON,
  System.Hash,
  System.Generics.Collections,
  Lsp.Client, // PathToUri / UriToPath
  Lsp.Guard,  // CrearCarpeta
  Lsp.Dproj,
  Lsp.Texts,
  Lsp.NetDrives,  // shared tolerant .dproj parser (AllTagValues/MergeProperty/XmlUnescape)
  Lsp.Json,
  System.RegularExpressions,
  Lsp.ProjectUnits, // las units que nombra el .dpr
  Lsp.Puertas,  // LeeTexto: la puerta de leer
  Lsp.Casa,   // la casa del servidor (EscribeEnCasaDelServidor vive en Lsp.Puertas)
  Lsp.Pascal, // SinMayusculas: EL pliegue de lo que no es una ruta
  Lsp.Rutas;  // RutaDesde: EL resolutor de una ruta leida de un fichero

{ AllTagValues / XmlUnescape now live in Lsp.Dproj (shared); MergeProperty is
  gone: the value of ONE build is EffectiveProperty (1.22.0). }

const
  // Bump when the fabrication rules change: cached settings older than the
  // rule are otherwise reused as long as they are newer than the .dproj.
  // 2 = GetIt catalog macros expanded (v0.42.2); 3 = the selected
  // configuration and platform, by the build's evaluator (1.20.2); 4 = the
  // library as msbuild puts it and the IDE's macro table (1.20.2, review);
  // 5 = la salida de las unidades (-NU) en la casa (V91 de la 1.23.1);
  // 6 = los alias de unidad del proyecto (DCC_UnitAlias) en -A (V119);
  // 7 = los paquetes con que compila (-LU), la 1.38
  FABRICATOR_GEN = 7;
  // la carpeta de la cache del servidor con los ajustes del motor
  AJUSTES_SUB = 'configs';
  // la carpeta de la cache del servidor que el motor recibe como salida de
  // las unidades (-NU): nuestra, y vacia (el motor no escribe en ella)
  SALIDA_DEL_MOTOR_SUB = 'lsp-dcu';
  // la marca del recorte en el nombre de unos ajustes: -r<cuantas>x<huella>,
  // antes de la generacion. La huella separa dos sesiones que no ven lo mismo
  // (cada una sus ajustes, y por ellos su motor: Lsp.Session.ClientKey)
  RECORTE_FMT = '-r%dx%.8x';
  RECORTE_PATRON = '-r(\d+)x[0-9A-F]{8}-g\d+\.delphilsp\.json$';
  // ...y la generacion, al final: su lector (PurgaGeneracionesViejas)
  GENERACION_PATRON = '-g(\d+)\.delphilsp\.json$';
  // los ajustes de lint de una unidad de debajo: el proyecto que nombran (no
  // existe ni se crea) y el campo con el de verdad, que es el que se ensena
  PROYECTO_DE_LINT = '__delphi-lint.dpr';
  CAMPO_PROYECTO_REAL = 'mcpRealProject';

{ La plataforma que se le da al motor: la SELECCIONADA si es de Windows; si
  no, Win32 (Code Insight itself is a Windows front-end, y las tools del
  motor lo dicen: delphi_symbols parsea como el compilador de Windows). }
function PlataformaDelMotor(const AProyecto: TDprojInfo): string;
begin
  // la tabla de las plataformas lo dice (Lsp.Dproj): eran dos literales aqui
  // (P9 de la revision de la 1.22.0)
  Result := PlataformaParaElMotor(AProyecto.PlataformaPorDefecto);
end;

{ The IDE's global Library Search Path (registry), cleaned: INSTALLED
  COMPONENT packages (third-party) register their paths there, and projects
  rarely repeat them in the .dproj. NUNCA se recortan: son del IDE (la zona
  de biblioteca), no del proyecto. }
function CarpetasDelIde(const AInfo: TRadStudioInfo; const APlat, ACfg: string): TArray<string>;
begin
  // por EL lector de esa lista (Lsp.Discovery.IdePlatformLibraryPaths), con la
  // configuracion de estos ajustes para las entradas con $(Config): aqui habia
  // otra lectura del registro y otra expansion con su propia tabla de macros
  // (regla del paisaje, 18-oct-2026; medido que daban lo mismo en las 13
  // plataformas de esta maquina, sin entradas relativas ni con $(Config))
  Result := IdePlatformLibraryPaths(AInfo, APlat, VALOR_SEARCH_PATH, ACfg);
end;

function MotorPuedeEnsenar(const APath: string): Boolean;
begin
  Result := LugarDeLecturaDenegado(APath, LUGARES_DEL_MOTOR) = '';
  // ...y nunca la carpeta de datos del usuario del IDE (la de IdeProfilesDir):
  // guarda los .profile, con la contrasena del PAServer, y el motor, como dcc,
  // cita lo que lee; al build ya se le negaba (A9 de la 1.27). Por la ruta REAL:
  // una union de la jaula que lleve alli tambien cuenta (P4 del revisor del
  // paisaje de la 1.29). Despues de la puerta, que niega un UNC sin tocarlo
  if Result then
  begin
    var Info := DiscoverRadStudio;
    if Info.Found and EsRutaAbsoluta(IdeProfilesDir(Info.Version).Trim) and
       EnLugar(RealPath(APath), IdeProfilesDir(Info.Version)) then
      Result := False;
  end;
end;

{ Las carpetas del search path del proyecto para ESE build (APlat/ACfg, por
  EL evaluador) como las ve el motor (CarpetasDeUnaLista), partidas en las que
  puede ensenar y las que no. Las de fuera se quedan fuera de los ajustes: el
  motor veia por ellas lo que ninguna tool deja leer (medido el 9-oct-2026: el
  VALOR de una constante de fuera en completion, su firma y su ruta en
  hover). David: "recortar y negar", coherente con LSP-014. }
procedure CarpetasDelProyecto(const AXml, ADprojPath, APlat, ACfg: string;
  const AInfo: TRadStudioInfo; out ADentro, AFuera: TArray<string>);
var
  Vars: TStringList;
begin
  ADentro := nil;
  AFuera := nil;
  var ADprojDir := TPath.GetDirectoryName(ADprojPath);
  Vars := TStringList.Create;
  try
    // EL lector de la tabla (Lsp.Discovery.MacrosDelProyecto), con las
    // reservadas de msbuild: sin ellas CarpetasDeUnaLista tiraba un search path con
    // $(MSBuildProjectDirectory) -que la puerta del build expande y dcc
    // compila- y el motor no veia esas unidades (hover LSP-029 de una unidad
    // que SI compila; V160d de la 1.23.1, medido). El juez de la jaula
    // (MotorPuedeEnsenar) sigue recortando lo que caiga fuera.
    MacrosDelProyecto(AInfo, ADprojPath, APlat, ACfg, Vars);
    for var P in CarpetasDeUnaLista(EffectiveProperty(AXml, 'DCC_UnitSearchPath', APlat, ACfg),
      ADprojDir, Vars) do
      if MotorPuedeEnsenar(P) then
        ADentro := ADentro + [P]
      else
        AFuera := AFuera + [P];
  finally
    Vars.Free;
  end;
end;

function UnitsDeFueraDelProyecto(const ADprojPath: string): TArray<string>;
var
  Dpr, Dproj: string;
begin
  Result := nil;
  if ResolveProjectPair(ADprojPath, Dpr, Dproj) <> '' then
    Exit;
  // CERRADO, no abierto (revisor de P2a, PA-M1; medido, F7b): un .dpr que
  // no se deja leer AHORA (otro proceso lo tiene) sube, y la tool contesta
  // con eso en vez de con nombres; y cada entrada se juzga sola - un try para
  // toda la lista la vaciaba con una ruta que no se deja juzgar ('a|b.pas'),
  // y completion soltaba el VALOR de una constante de la unit de fuera
  for var U in ProjectUnits(Dpr, False) do
  begin
    var Ensenable := False;
    try
      // por EL lector de lo que lista un .dpr: la que no se resuelve, de fuera
      var Ruta := RutaDeInclude(Dpr, U.Include);
      Ensenable := (Ruta <> '') and MotorPuedeEnsenar(Ruta);
    except
      // la ruta que no se deja juzgar cuenta como de fuera
    end;
    if not Ensenable then
      Result := Result + [U.UnitName];
  end;
end;

function NotaDeRecorte(const ASettingsFile: string): string;
var
  M: TMatch;
begin
  Result := '';
  M := TRegEx.Match(TPath.GetFileName(ASettingsFile), RECORTE_PATRON, [roIgnoreCase]);
  if M.Success then
    Result := MsgFmt(SN_LSP_RECORTE_FMT, [StrToIntDef(M.Groups[1].Value, 0)]);
end;

function CarpetaDebajoDelProyecto(const ASettingsFile, AFile: string): string;
begin
  Result := '';
  try
    // la carpeta del proyecto es la que el motor hace suya al cargar los
    // ajustes (ProjectOfSettings); DEBAJO es dentro y no la misma, y la misma
    // es la que cae dentro en los dos sentidos (un lector: DentroDeSiMismo)
    var Proyecto := ProjectOfSettings(ASettingsFile);
    if Proyecto = '' then
      Exit;
    var DeProyecto := TPath.GetDirectoryName(Proyecto);
    var DeUnidad := TPath.GetDirectoryName(TPath.GetFullPath(AFile));
    if DentroDeSiMismo(DeProyecto, DeUnidad) and not DentroDeSiMismo(DeUnidad, DeProyecto) then
      Result := DeUnidad;
  except
    Result := '';
  end;
end;

var
  // ONE writer of a settings file at a time. Two first requests on a cold
  // project (a hover and a diagnostics, two agents) both wrote the same file:
  // the second answered SYS-027, "Cannot create file" (measured 2026-09-29).
  // Only the write: what is written is composed outside (revision del
  // 18-oct-2026), and the one that waits finds the same bytes and writes
  // nothing.
  GFabLock: TObject;
  // Si el motor puede ensenar cada carpeta del Browsing Path del IDE (su ruta
  // en minusculas -> si): preguntarlo en cada peticion costaba 26-31 ms por
  // las 58 carpetas, mas que todo lo demas (medido el 18-oct-2026, FabProbe).
  // Es POR CARPETA, no una foto de la lista: una que el operador registre
  // con el servidor en marcha (la zona de biblioteca se recarga desde la
  // 1.21.4) se pregunta la primera vez que aparece, y una que quite deja una
  // entrada que nadie lee. Bajo su propio cerrojo (TMonitor del diccionario).
  GNavegable: TDictionary<string, Boolean>;

{ ---- public API ---- }

{ THE reader of a settings file: the project it names (a path) and its
  dllname. False when the file is not there or names no project. A file that
  is there and cannot be READ (the IDE rewriting it) raises, as it always
  did: read as "names no project" it made the settings stale, and that answer
  was cached until the .dproj changed. }
function ReadSettings(const ASettingsFile: string; out AProject, ADll: string): Boolean;
var
  Root: TJSONObject;
begin
  Result := False;
  AProject := '';
  ADll := '';
  if not FileExists(ASettingsFile) then
    Exit;
  // un fichero que no es un objeto, o cuyo "settings" no lo es, no nombra
  // proyecto: se fabrica el nuestro (salia SYS-006 INTERNAL en cada tool del
  // motor: ObjetoJson)
  // el del IDE, junto al proyecto, o el que fabrico el servidor en su casa
  Root := ObjetoJson(LeeTexto(ASettingsFile, [ltJaula, ltCasa]));
  if Root = nil then
    Exit;
  try
    if not (Root.GetValue('settings') is TJSONObject) then
      Exit;
    var Settings := TJSONObject(Root.GetValue('settings'));
    var ProjVal := Settings.GetValue('project');
    if ProjVal = nil then
      Exit;
    AProject := TLspClient.UriToPath(ProjVal.Value);
    var DllVal := Settings.GetValue('dllname');
    if DllVal <> nil then
      ADll := DllVal.Value;
    Result := AProject <> '';
  finally
    Root.Free;
  end;
end;

function ProjectOfSettings(const ASettingsFile: string): string;
var
  Dll: string;
begin
  // Never raises: it is asked while an engine is being started, and a
  // settings file of an unexpected shape must not cost the request.
  try
    if not ReadSettings(ASettingsFile, Result, Dll) then
      Result := '';
  except
    Result := '';
  end;
end;

function ProyectoDeLosAjustes(const ASettingsFile: string): string;
begin
  // los de una unidad de debajo nombran un proyecto que no existe: el de
  // verdad va aparte, en su campo (FabricateSettings con ACarpetaDeLint)
  try
    var Root := ObjetoJson(LeeTexto(ASettingsFile, [ltJaula, ltCasa]));
    if Root <> nil then
    try
      if (Root.GetValue('settings') is TJSONObject) and
         (TJSONObject(Root.GetValue('settings')).GetValue(CAMPO_PROYECTO_REAL) <> nil) then
        Exit(TJSONObject(Root.GetValue('settings')).GetValue(CAMPO_PROYECTO_REAL).Value);
    finally
      Root.Free;
    end;
  except
    // sigue por el de los ajustes: esto es una nota de la respuesta
  end;
  Result := ProjectOfSettings(ASettingsFile);
  if (Result <> '') and FileExists(DprojDe(Result)) then
    Result := DprojDe(Result);
end;

{ Una lista ;-separada como la quiere el motor: sin vacios, sin repetidos y
  sin lo que no es un identificador (una macro sin resolver, una ruta:
  gramatica propia, declarada aqui; el juez seria el motor). Los defines y
  los ambitos. Los trozos, por EL troceador de las listas de msbuild
  (Lsp.Dproj.TrozosDeLista; aqui habia otro Split, P8 de la revision de
  Opus 5.5). Cada trozo, UN identificador (con puntos: un ambito) por EL juez
  (EsIdentificador, Lsp.Pascal): la lista va a la linea de opciones del motor,
  y solo se quitaba lo que llevaba $( o \ - un DCC_Define "X -UD:/fuera" era
  -DX y un -U nuevo, y signature y completion ensenaron una unidad de FUERA
  de la jaula (V150 de la 1.23.1, medido). }
function ListaDeNombres(const ARaw: string): string;
begin
  Result := '';
  for var P in TrozosDeLista(ARaw) do
    if EsIdentificador(P, True) and
       not SinMayusculas(';' + Result + ';').Contains(';' + SinMayusculas(P) + ';') then
      if Result = '' then
        Result := P
      else
        Result := Result + ';' + P;
end;

{ Los paquetes con que compila un proyecto, para el -LU del motor, de lo que dice EL y como los toma
  msbuild: los requires de su .dpk, o el DCC_UsePackage de un programa que usa paquetes en ejecucion
  (CodeGear.Delphi.Targets, _UsePackage). '' si no hay ninguno. Sin la opcion, el motor calla en los
  cuerpos de algunos paquetes que dcc compila sin un error, o contesta -32603 a lo primero: 15 posiciones de
  246 y 2 de 111 en dos de los ejemplos del IDE, y con ella 226 y 89, a la primera y sin esperar nada (medido
  el 24-dic-2026 con el motor a pelo; no es cosa de tiempo: igual a los 0 que a los 12 s. La hermana del -NU de
  V91). Que nombres lleve no lo decide -con uno que no existe, igual-: se le dan los verdaderos. APrincipal: su
  .dpr o su .dpk. }
function PaquetesDelMotor(const AXml, APrincipal, APlat, ACfg: string): string;
begin
  Result := '';
  if not SameText(ExtractFileExt(APrincipal), '.dpk') then
  begin
    if EsVerdadDeMsbuild(EffectiveProperty(AXml, 'UsePackages', APlat, ACfg)) then
      Result := ListaDeNombres(EffectiveProperty(AXml, 'DCC_UsePackage', APlat, ACfg));
    Exit;
  end;
  try
    var Nombres: TArray<string>;
    var Ini, Largo: Integer;
    if ClausulaRequires(LeeTexto(APrincipal, [ltJaula]), Nombres, Ini, Largo) then
      Result := ListaDeNombres(string.Join(';', Nombres));
  except
    // un .dpk que no se deja leer ahora: el motor, como sin ella
  end;
end;

{ Los ajustes de ESTE proyecto (APrefijo, el principio de su nombre) de una
  generacion mas VIEJA que la de ahora -la de un servidor mas nuevo no es de
  este-, con mas de una hora: la regla nueva los deja huerfanos en la casa del
  servidor (revision del 18-oct-2026; el disenador purga asi sus tablas,
  PurgaTablasViejas). Se lista por EntradasDeCarpeta (la de la guarda: lo que
  no se deja listar no se toma por vacio) y se borra por la puerta de borrar,
  con la casa como lugar. Limpiar nunca tumba nada. }
procedure PurgaGeneracionesViejas(const ADir, APrefijo: string);
var
  M: TMatch;
  Edad: TDateTime;
begin
  try
    for var F in EntradasDeCarpeta(ADir) do
    begin
      if not StartsText(APrefijo, TPath.GetFileName(F)) then
        Continue;
      M := TRegEx.Match(TPath.GetFileName(F), GENERACION_PATRON, [roIgnoreCase]);
      if M.Success and (StrToIntDef(M.Groups[1].Value, FABRICATOR_GEN) < FABRICATOR_GEN) and
         FileAge(F, Edad) and (Now - Edad > 1 / 24) then
        BorraFichero(F, ltCasa);
    end;
  except
    // limpiar nunca tumba nada
  end;
end;

{ Las opciones de dcc de unos ajustes, compuestas AQUI para los de un proyecto y los de sin proyecto. ASalida:
  la carpeta de salida de las unidades; '' = la del motor }
function OpcionesDelMotor(const AAlias, ADefines, AAmbitos: string; const ACarpetas: TArray<string>;
  const APaquetes: string; const ASalida: string = ''): string;
begin
  Result := '--no-config';
  if AAlias <> '' then
    Result := Result + ' -A' + AAlias;
  if ADefines <> '' then
    Result := Result + ' -D' + ADefines;
  Result := Result + ' -NS' + AAmbitos + ';';
  var Todas := string.Join(';', ACarpetas);
  Result := Result + Format(' -U"%s" -O"%s" -R"%s" -I"%s"', [Todas, Todas, Todas, Todas]);
  // la salida de las unidades, como la da el IDE a su motor: sin ella el motor
  // en Win32 no resolvia NADA de un programa que usa LockBox, y el IDE si.
  // Medido el 27-oct-2026 con el motor a pelo y los ajustes del IDE: de todo lo
  // que los diferencia decide -NU, basta una carpeta VACIA y el motor no
  // escribe en ella (V91 de la 1.23.1). La nuestra, no la del proyecto: el
  // motor es proceso del servidor y no apunta al workspace
  // (quien compila de verdad da la suya: el juez de un rename no escribe en la del motor)
  Result := Result + Format(' -NU"%s"', [if ASalida <> '' then ASalida else ServerCacheDir(SALIDA_DEL_MOTOR_SUB)]);
  if APaquetes <> '' then
    Result := Result + ' -LU' + APaquetes;
end;

{ Las carpetas de navegacion (el fuente que el motor ensena de lo que solo
  esta compilado): las del IDE, su Browsing Path del registro (EL lector,
  Lsp.Discovery), y las del search path (AFuentes). Era una lista de 14 subcarpetas a
  mano (regla 6; el IDE tiene 58, medido el 17-oct-2026). De las del IDE,
  solo las de sus lugares y su biblioteca, que el motor puede ensenar:
  recortar y negar, como las del proyecto. Sin la jaula, que es de cada
  sesion: el nombre de los ajustes no la lleva y dos sesiones se pisarian
  el fichero. Medido el 18-oct-2026 en esta maquina: 0 de 58 fuera.
  El cerrojo, solo para el diccionario: el juicio de cada carpeta (rutas
  reales: una de la biblioteca en red con el NAS caido espera al timeout)
  va FUERA, o todas las sesiones esperarian detras de esa (lectura del diff
  propio, 18-oct-2026). Dos que la juzguen a la vez dicen lo mismo. }
function CarpetasDeNavegacion(const AInfo: TRadStudioInfo; const APlat: string;
  const AFuentes: TArray<string>): TArray<string>;
var
  Ensenables: TArray<string>;
begin
  Ensenables := nil;
  for var P in IdePlatformLibraryPaths(AInfo, APlat, VALOR_BROWSING_PATH) do
  begin
    var Ensena, Sabido: Boolean;
    System.TMonitor.Enter(GNavegable);
    try
      Sabido := GNavegable.TryGetValue(ClaveDeRuta(P), Ensena);
    finally
      System.TMonitor.Exit(GNavegable);
    end;
    if not Sabido then
    begin
      Ensena := LugarDeLecturaDenegado(P, [ltIde, ltBiblioteca]) = '';
      System.TMonitor.Enter(GNavegable);
      try
        GNavegable.AddOrSetValue(ClaveDeRuta(P), Ensena);
      finally
        System.TMonitor.Exit(GNavegable);
      end;
    end;
    if Ensena then
      Ensenables := Ensenables + [P];
  end;
  Result := nil;
  for var P in Ensenables + AFuentes do
    if not RutaEnLista(P, Result) and TDirectory.Exists(P) then
      Result := Result + [P];
end;

{ EL escritor de unos ajustes del motor, en la casa del servidor. AProyecto, la uri de su fuente
  principal ('' = ninguno); AReal, el .dproj de verdad de unos de lint; APrefijo, el de sus
  generaciones, para purgar las viejas }
function EscribeAjustes(const AFichero, APrefijo, AProyecto, AReal, ADll, AOpciones: string;
  const ANavegacion: TArray<string>): string;
var
  Contenido: string;
begin
  var Root := TJSONObject.Create;
  try
    var Settings := TJSONObject.Create;
    Root.AddPair('settings', Settings);
    Settings.AddPair('project', AProyecto);
    if AReal <> '' then
      Settings.AddPair(CAMPO_PROYECTO_REAL, AReal);
    Settings.AddPair('dllname', ADll);
    Settings.AddPair('dccOptions', AOpciones);
    Settings.AddPair('projectFiles', TJSONArray.Create);
    Settings.AddPair('includeDCUsInUsesCompletion', TJSONBool.Create(True));
    Settings.AddPair('enableKeyWordCompletion', TJSONBool.Create(True));
    var Browsing := TJSONArray.Create;
    Settings.AddPair('browsingPaths', Browsing);
    for var P in ANavegacion do
      Browsing.Add(TLspClient.PathToUri(P));
    Contenido := Root.Format(1);
  finally
    Root.Free;
  end;

  // Whole or not at all, ONE writer at a time: an engine reads this file the
  // moment it is named to it, and another thread may be reading it. The same
  // bytes are not written again (EscribeBytes): its stamp moves only when it
  // changes, which is how Lsp.Session knows to give it again to a running
  // engine.
  System.TMonitor.Enter(GFabLock);
  try
    CrearCarpeta(ExtractFileDir(AFichero));
    CrearCarpeta(ServerCacheDir(SALIDA_DEL_MOTOR_SUB));
    EscribeEnCasaDelServidor(AFichero, Contenido);
    PurgaGeneracionesViejas(ExtractFileDir(AFichero), APrefijo);
    PurgaIntermediosViejos(ExtractFileDir(AFichero)); // los de un escritor que murio a medias
  finally
    System.TMonitor.Exit(GFabLock);
  end;
  Result := AFichero;
end;

function TOpcionesDeDcc.Linea(const ACarpetas: TArray<string>; const ASalida: string): string;
begin
  Result := OpcionesDelMotor(Alias, Defines, Ambitos, ACarpetas, Paquetes, ASalida);
end;

{ Las de un .dproj ya leido: AXml para APlat/ACfg, con ADentro (las de su search path que se pueden ensenar), ADeMas
  (las de un motor de lint, detras de las del proyecto) y ADelIde (las de la biblioteca del IDE, ya leidas).
  APrincipal: su .dpr o su .dpk }
function OpcionesDelXml(const AXml, APrincipal, APlat, ACfg: string; const AInfo: TRadStudioInfo;
  const ADentro, ADeMas, ADelIde: TArray<string>): TOpcionesDeDcc;
begin
  Result := Default(TOpcionesDeDcc);
  Result.Plataforma := APlat;
  Result.Config := ACfg;
  Result.Dcc := (if SameText(APlat, 'Win64') then 'dcc64' else 'dcc32');
  Result.Paquetes := PaquetesDelMotor(AXml, APrincipal, APlat, ACfg);
  Result.Alias := AliasDelProyecto(AXml, APlat, ACfg, AInfo.RootDir);
  Result.Ambitos := AmbitosDelProyecto(AXml, APlat, ACfg);
  Result.Pagina := EffectiveProperty(AXml, 'DCC_CodePage', APlat, ACfg).Trim;

  // La biblioteca, como la pone msbuild (CodeGear.Delphi.Targets:132-137): el
  // search path del proyecto delante de la DelphiLibraryPath -la de
  // EnvOptions.proj, que es el Library Path del IDE y empieza por
  // $(BDSLIB)\$(Platform)\release-, y con DCC_DebugDCUs las carpetas de
  // depuracion del IDE (su Debug DCU Path) delante de todo. Medido el
  // 18-oct-2026 (registro y EnvOptions.proj de la 37.0): la de la biblioteca
  // es release tambien en Debug; el $(BDSLIB)\$(PLATFORM)\$(CONFIG) de la
  // linea 43 de los targets es su RESPALDO (Condition DelphiLibraryPath=='')
  // y no lo que compila msbuild. release va aunque el Library Path no la
  // traiga (un servicio sin el HKCU del IDE).
  var Depuracion: TArray<string> := nil;
  if EsVerdadDeMsbuild(EffectiveProperty(AXml, 'DCC_DebugDCUs', APlat, ACfg)) then // como msbuild (A33)
    Depuracion := IdePlatformLibraryPaths(AInfo, APlat, 'Debug DCU Path', ACfg);
  // ($(BDSLIB) de la tabla del IDE, LibDelIde, no la raiz a mano)
  for var P in Depuracion + ADentro + ADeMas + [LibDelIde(AInfo, APlat)] + ADelIde do
    if not RutaEnLista(P, Result.Carpetas) then
      Result.Carpetas := Result.Carpetas + [P];

  // Los defines de ESA configuracion (EL evaluador: DEBUG;$(DCC_Define) es lo
  // de antes mas DEBUG) y el que ponen los targets por su cuenta:
  // FRAMEWORK_$(FrameworkType) si no es None (CodeGear.Delphi.Targets:151)
  var Marco := EffectiveProperty(AXml, 'FrameworkType', APlat, ACfg);
  var Definidos := EffectiveProperty(AXml, 'DCC_Define', APlat, ACfg);
  if (Marco <> '') and not SameText(Marco, 'None') then
    Definidos := Definidos + ';FRAMEWORK_' + Marco;
  Result.Defines := ListaDeNombres(Definidos);
 end;

function OpcionesDeDcc(const ADprojPath: string; const AInfo: TRadStudioInfo): TOpcionesDeDcc;
var
  Dentro, Fuera: TArray<string>;
begin
  var Xml := LeeTexto(ADprojPath, [ltJaula]);
  var Proyecto := InfoDeDproj(Xml);
  var Plat := PlataformaDelMotor(Proyecto);
  var Cfg := Proyecto.ConfigPorDefecto;
  CarpetasDelProyecto(Xml, ADprojPath, Plat, Cfg, AInfo, Dentro, Fuera);
  Result := OpcionesDelXml(Xml, FuentePrincipalDe(ADprojPath), Plat, Cfg, AInfo, Dentro, nil,
    CarpetasDelIde(AInfo, Plat, Cfg));
end;

function FabricateSettings(const ADprojPath: string;
  const AInfo: TRadStudioInfo; const ACarpetaDeLint: string): string;
var
  Xml, DprojDir, DprPath, Plat, Cfg: string;
  Recorte, Prefijo: string;
  Fuentes, IdePaths, ProjDentro, ProjFuera: TArray<string>;
  CacheDir, CacheFile: string;
  Proyecto: TDprojInfo;
  P: string;
begin
  if not FileExists(ADprojPath) then
    raise ELspConfigFabricator.Create(MsgFmt(SR_BUILD_DPROJ_NO_EXISTE_FMT, [ADprojPath]));
  if not AInfo.Found then
    raise ELspConfigFabricator.Create(MsgText(SE_BUILD_RAD_STUDIO_INSTALLATION_DISCOVERED));

  DprojDir := CarpetaDelDproj(ADprojPath);

  // Todo se compone FUERA del cerrojo, que guarda solo la escritura: cogido
  // durante la fabricacion entera -el registro, rsvars.bat, cada carpeta del
  // search path por la jaula, un .dproj en una unidad de red- cada peticion
  // del motor de cada sesion esperaba a la de otra (revision del 18-oct-2026).
  // El .dproj UNA vez para todas las preguntas, y la pareja que compilan el
  // IDE y msbuild sin que nadie pida otra (los selectores del proyecto)
  Xml := LeeTexto(ADprojPath, [ltJaula]);
  Proyecto := InfoDeDproj(Xml);
  Plat := PlataformaDelMotor(Proyecto);
  Cfg := Proyecto.ConfigPorDefecto;
  IdePaths := CarpetasDelIde(AInfo, Plat, Cfg);
  CarpetasDelProyecto(Xml, ADprojPath, Plat, Cfg, AInfo, ProjDentro, ProjFuera);
  // lo que se recorta de su search path entra en el nombre (dos sesiones que
  // no ven lo mismo, dos ajustes y dos motores)
  Recorte := '';
  if Length(ProjFuera) > 0 then
    Recorte := Format(RECORTE_FMT, [Length(ProjFuera),
      THashFNV1a32.GetHashValue(ClaveDeRuta(string.Join(';', ProjFuera)))]);

  // Cache: <name>-<pathhash>.delphilsp.json under LOCALAPPDATA, made again
  // EVERY time (the .dproj is not all it depends on: the IDE's library, the
  // jail) and written below only when its bytes change
  CacheDir := ServerCacheDir(AJUSTES_SUB);
  Prefijo := Format('%s-%x-', [TPath.GetFileNameWithoutExtension(ADprojPath),
    THashFNV1a32.GetHashValue(ClaveDeRuta(TPath.GetFullPath(ADprojPath)))]);
  // la marca de unos ajustes de lint, delante del recorte y de la generacion,
  // que se leen del final; con el mismo prefijo, los purga lo mismo
  var DeLint := '';
  if ACarpetaDeLint <> '' then
    DeLint := Format('-d%.8x', [THashFNV1a32.GetHashValue(ClaveDeRuta(ACarpetaDeLint))]);
  CacheFile := TPath.Combine(CacheDir, Prefijo + Format('%s%s%s-g%d.delphilsp.json',
    [AInfo.Version.Replace('.', '_'), DeLint, Recorte, FABRICATOR_GEN]));

  // lo que compila el proyecto, por EL lector (FuentePrincipalDe: su <MainSource> como
  // lo lee msbuild, desde la carpeta del .dproj; sin ninguno que se resuelva -"X:y" de
  // otra unidad-, la de al lado por EL inverso, DprDe). Se leia aqui a mano, el primero
  // sin mirar nada mas (R1/P1 de los revisores de la 1.33)
  DprPath := FuentePrincipalDe(ADprojPath);
  // settings.project apunta el motor -y su carpeta de trabajo, el Held de
  // Lsp.Session- a ese .dpr: tiene que estar DENTRO de las raices. Un
  // <MainSource> que resuelve fuera (..\..\fuera\x.dpr) lo sacaba de la jaula:
  // el motor indexaba un proyecto de fuera y signature/completion filtraban sus
  // simbolos (el hermano de V150, el search path; el fallback de '' solo saltaba
  // con una ruta irresoluble, no con una de fuera resoluble). Fuera de las
  // raices vale lo que no tenerla: el .dpr de al lado (DprDe, EL nombrador),
  // que esta donde el .dproj. V160c de la 1.23.1, medido.
  if (DprPath = '') or (LugarDeLecturaDenegado(DprPath, [ltJaula]) <> '') then
    DprPath := DprDe(ADprojPath);
  // (el de verdad: el de lint, abajo, no existe)
  var ElSuyo := DprPath;

  // De una unidad de DEBAJO, el motor solo publica warnings y hints si la
  // carpeta del "project" es la suya, y el fichero no tiene que existir: medido
  // con el motor a pelo el 31-oct-2026, con un nombre que no hay en esa carpeta
  // publica H2077 y con el .dpr real no; una paja en otra carpeta del mismo
  // disco tampoco valia. Nada se escribe en el workspace. Sin el .dpr real, lo
  // que el compilador encuentra por el va al search path: la carpeta del
  // proyecto y las de sus units (in '...'), si el motor las puede ensenar.
  var DelLint: TArray<string> := nil;
  if ACarpetaDeLint <> '' then
  begin
    if MotorPuedeEnsenar(DprojDir) then
      DelLint := [DprojDir];
    try
      for var U in ProjectUnits(DprPath, False) do
      try
        var Ruta := RutaDeInclude(DprPath, U.Include);
        if (Ruta <> '') and MotorPuedeEnsenar(Ruta) and not RutaEnLista(ExtractFileDir(Ruta), DelLint) then
          DelLint := DelLint + [ExtractFileDir(Ruta)];
      except
        // una entrada que no se deja juzgar no entra (UnitsDeFueraDelProyecto)
      end;
    except
      // un .dpr que no se deja leer ahora: el lint va sin sus carpetas
    end;
    DprPath := TPath.Combine(ACarpetaDeLint, PROYECTO_DE_LINT);
  end;

  // lo que dcc recibe, por EL que lo compone (OpcionesDelXml): el motor y quien pregunta al compilador
  // (Lsp.JuezCompilador) ven lo mismo
  var Opciones := OpcionesDelXml(Xml, ElSuyo, Plat, Cfg, AInfo, ProjDentro, DelLint, IdePaths);
  // las de fuente: las del proyecto que se pueden leer y las del IDE, sin
  // repetir (el orden de siempre: primero el proyecto); las del proyecto que
  // no, fuera
  Fuentes := nil;
  for P in ProjDentro + DelLint + IdePaths do
    if not RutaEnLista(P, Fuentes) then
      Fuentes := Fuentes + [P];

  // EL sufijo de su compilador, el que HAY en su bin (TRadStudioInfo). Antes
  // se componia del numero BDS, de dos formas en dos sitios, y solo acertaba
  // desde la 13.
  // el .dproj de verdad, en su campo, cuando no sale del nombre de la fuente (ProyectoDeLosAjustes lo saca con
  // DprojDe): el de unos ajustes de lint, y el que tiene su fuente principal en otra carpeta o con otro nombre. De
  // ese se decia "project" su .dpr, y el juez de un rename no tenia .dproj que compilar (S7 de
  // test_unidad_compartida_137, el 25-dic-2026)
  var DeVerdad := '';
  if (ACarpetaDeLint <> '') or not RutaEnLista(ADprojPath, [DprojDe(ElSuyo)]) then
    DeVerdad := ADprojPath;
  Result := EscribeAjustes(CacheFile, Prefijo, TLspClient.PathToUri(DprPath),
    DeVerdad, Opciones.Dcc + AInfo.SufijoCompilador + '.dll',
    Opciones.Linea(Opciones.Carpetas), CarpetasDeNavegacion(AInfo, Plat, Fuentes));
end;

function AjustesSinProyecto(const AInfo: TRadStudioInfo; const ACarpeta: string): string;
const
  PREFIJO = '_sin-proyecto-';
  PLATAFORMA = 'Win32';
begin
  if not AInfo.Found then
    Exit('');
  var Ide := CarpetasDelIde(AInfo, PLATAFORMA, 'Release');
  var Carpetas: TArray<string> := [];
  if MotorPuedeEnsenar(ACarpeta) then
    Carpetas := [ACarpeta];
  for var P in [LibDelIde(AInfo, PLATAFORMA)] + Ide do
    if not RutaEnLista(P, Carpetas) then
      Carpetas := Carpetas + [P];
  Result := EscribeAjustes(TPath.Combine(ServerCacheDir(AJUSTES_SUB), PREFIJO + Format('%s-%.8x-g%d.delphilsp.json',
    [AInfo.Version.Replace('.', '_'), THashFNV1a32.GetHashValue(ClaveDeRuta(ACarpeta)), FABRICATOR_GEN])), PREFIJO,
    '', '', 'dcc32' + AInfo.SufijoCompilador + '.dll',
    OpcionesDelMotor(AliasDelProyecto('', PLATAFORMA, 'Release', AInfo.RootDir), '',
    AmbitosDelProyecto('', PLATAFORMA, 'Release'), Carpetas, ''), CarpetasDeNavegacion(AInfo, PLATAFORMA, Ide));
end;

function AmbitosDelProyecto(const AXml, APlat, ACfg: string): string;
begin
  Result := ListaDeNombres(EffectiveProperty(AXml, 'DCC_Namespace', APlat, ACfg));
  if Result = '' then
    Result := ListaDeNombres(DEFAULT_NAMESPACES);
end;

function AliasDelProyecto(const AXml, APlat, ACfg, ARaizDelIde: string): string;
var
  P: Integer;
  Nombre, Destino: string;
begin
  // $(DCC_UnitAlias)$(UnitAliases): los del proyecto delante. Cada entrada,
  // Nombre=Destino con dos nombres de unidad (EsIdentificador con puntos): va
  // a la linea de opciones del motor, y un texto con espacios o comillas seria
  // OTRA opcion; una macro sin resolver no es un alias. Cada una con su ';'
  // (msbuild pegaria uno sin el ';' final que escribe el IDE al primero de los
  // de siempre)
  Result := '';
  for var E in TrozosDeLista(EffectiveProperty(AXml, 'DCC_UnitAlias', APlat, ACfg)) do
  begin
    P := Pos('=', E);
    if P = 0 then
      Continue;
    Nombre := Copy(E, 1, P - 1).Trim;
    Destino := Copy(E, P + 1, MaxInt).Trim;
    if EsIdentificador(Nombre, True) and EsIdentificador(Destino, True) then
      Result := Result + Nombre + '=' + Destino + ';';
  end;
  // ...y los de siempre, los que dice su instalacion, por EL evaluador: estaban
  // copiados a mano (V160i de la 1.25; regla 6). Sin leerlos, los del proyecto
  try
    Result := Result + EffectiveProperty(LeeTexto(TPath.Combine(BinDelIde(ARaizDelIde),
      'CodeGear.Common.Targets'), [ltIde]), 'UnitAliases', APlat, ACfg).Trim;
  except
  end;
end;

initialization
  GFabLock := TObject.Create;
  GNavegable := TDictionary<string, Boolean>.Create;

finalization
  GNavegable.Free;
  GFabLock.Free;

end.
