unit Bat.Ide;

{ Lo que las baterias le preguntan a ESTA maquina: el IDE instalado (su registro, sus SDKs, sus perfiles), las constantes de los
  fuentes del servidor, la red mientras dura una llamada, y una peticion HTTP a pelo.

  La instalacion es la que usa el servidor bajo prueba (delphi_installs), nunca una version escrita aqui. }

interface

uses
  System.SysUtils, System.JSON, Bat.Arnes, System.Generics.Collections;

type
  TRespuestaHttp = record
    Codigo: Integer;
    Cabeceras, Cuerpo: string;
    Mensaje: string; // de Moderna: el suyo entero; '' si no lo trae
    function Cabecera(const ANombre: string): string;
  end;

{ ---- el IDE ---- }
{ '37.0'; preguntada una vez por bateria a un servidor de prueba. '' si no hay instalacion. }
function VersionDelIde: string;
{ Un texto de HKCU\Software\Embarcadero\BDS\<version>[\ASubclave]; '' si no esta. }
function ValorDelIde(const ASubclave, ANombre: string): string;
{ Los nombres de los valores de una clave del IDE de esta maquina, sin tocarla; nil si no esta. }
function ValoresDelIde(const ASubclave: string): TArray<string>;
{ ...y sus subclaves. }
function ClavesDelIde(const ASubclave: string): TArray<string>;
function RaizInstalada: string;
{ El sufijo de sus paquetes ('370'), el de su dcc32370.dll. }
function SufijoDelIde: string;
{ La carpeta de SDKs, en el orden del servidor: la que el operador redefine en el IDE, o la de Documentos. }
function CarpetaSdks: string;
{ Un APPDATA de mentira en ABase: los .proj y los .sdk de verdad, y un perfil ANombre a AHost. La carpeta vacia que paclient
  deje para ese perfil entre los SDKs de la maquina se recoge al acabar, si no estaba. }
function AppdataPerfil(const ABase: string; const ANombre: string = 'x'; const AHost: string = '127.0.0.1';
  const APlataforma: string = 'Win64'; APorDefecto: Boolean = False): string;
{ Las carpetas VACIAS que paclient dejo para los perfiles de esta bateria y que no estaban: se quitan (tambien al acabar). }
procedure RecogeHuellas;
{ El .delphilsp.json que fabrico el servidor para ese .dpr, en su cache (o en la de AAppdata); '' si ninguno. }
function AjustesFabricados(const ADpr: string; const AAppdata: string = ''): string;
{ La bateria NECESITA lo que contesta el paclient del IDE al fallar: va a este equipo, al puerto de PAServer. Si alli escucha
  uno, es un fallo y no se pide (False); si no, queda dicho que ese Deploy se permite. }
function PaclientDelIdeSinDestino(const ADproj, AMotivo: string): Boolean;

{ ---- proyectos ---- }
{ El .dpr de ese proyecto, un programa que no compila; el identificador que no existe. }
function NoCompila(const ADproj: string): string;
procedure EscribeGrupoVacio(const AFichero: string);
{ Un grupo nuevo con esos proyectos; lo que contesta el ultimo add-project. }
function Agrupa(ACliente: TCliente; const AGrupo: string; const AProyectos: TArray<string>): string;
{ La clave (Cfg_1) de una configuracion en el .dproj; '?' si no la declara. }
function ClaveDeConfig(const AXml, AConfig: string): string;
{ La regex del nombre de las tablas del disenador en la cache: version de los paquetes, marco, huella y generacion. }
function PatronDeTablas(const AVersion: string; const AMarco: string = 'vcl|fmx'): string;
{ ...y quien lo compone: la de un marco ('vcl'), con la huella de su fuente y la generacion del servidor que la hizo. }
function NombreDeTabla(const AVersion, ABuild, AMarco, AHuella: string; AGeneracion: Integer): string;

{ ---- los fuentes del servidor ---- }
{ Una constante de un fuente, ARel desde src ('Server/Lsp.Casa.pas'). El fuente va DENTRO del exe (Fuentes.rc), el de cuando se
  compilo: en la maquina donde corra puede no haber repo. Si no esta, es un fallo de la bateria. }
function CadenaDelFuente(const ARel, ANombre: string): string;
function EnteroDelFuente(const ARel, ANombre: string): Integer;
{ Uno de esos fuentes, entero; y un fichero de los que van dentro del programa, a un sitio. }
function FuenteEntero(const ARel: string): string;
procedure SacaFichero(const ARel, ADonde: string);
{ Un fichero de la papelera que es la marca de dueno de una copia (el nombre, o la ruta). }
{ El buzon de ese agente en ese workspace, dentro de ARaiz (messages o reports, junto al exe), y la casa de sus capturas. Sin
  workspace, el del proceso local: las baterias en stdio. }
function Buzon(const ARaiz: string; const AAgente: string = ''; const AWorkspace: string = ''): string;
function CasaDeCapturas(const ASrvDir: string): string; overload; // la de todos los workspaces
function CasaDeCapturas(const ASrvDir, AAgente, AWorkspace: string): string; overload;
{ Dos intermedios del escritor atomico ('.<nombre>.<8 hex>' y su extension) en esa carpeta: uno de hace dos horas (un escritor que
  murio a medias: la purga de la casa lo quita) y uno de ahora (uno vivo: se queda). }
procedure PlantaIntermedios(const ACarpeta: string; out AViejo, AFresco: string);
{ Lo que el servidor recuerda del escritorio de un perfil, en su cache (AAppdata, su LOCALAPPDATA). }
{ Medir contra un destino DE VERDAD, que recibe el nodo de este servidor, solo si quien corre la bateria lo pide (V52). }
const
  DESTINO_REAL = 'MCP_BATERIAS_DESTINO_REAL';
function DestinoRealPedido: Boolean;
{ El host de un perfil REAL del IDE; solo esa clave, que el fichero lleva la contrasena del PAServer. '' si no esta. }
function HostDePerfil(const APerfil: string): string;
function LlegoAAdb(const AResp: string): Boolean; // la orden llego a adb y contesto, bien o mal: no la paro una puerta
function PrefiereUtf8: Boolean;                    // el IDE de esta maquina crea los fuentes en UTF-8 (con BOM), no en ANSI
function EscritorioVisto(const APerfil: string; const AWorkspace: string = ''; const AAppdata: string = ''): string;
{ El 'host' que dice un servidor lanzado aqui es el de esta maquina; vacio no vale. }
function EsEstaMaquina(const AHost: string): Boolean;
{ La salida de un remote-run, partida por la frontera de lo nuevo (RUN-034), que no es del programa. Devuelve la frontera: '' si no
  la trae, y entonces todo es de antes. }
function FronteraDeSalida(const ASalida: string; out AAntes, ADespues: TArray<string>): string;
{ Un programa de consola (Win64) con esa fuente en su .dpr, compilado por ese servidor en ACarpeta, que tiene que ser suya: su exe.
  Es lo que una bateria necesita correr y no hay en la maquina. }
function UnPrograma(ACliente: TCliente; const ACarpeta, ANombre, AFuente: string): string;
{ Lo mismo, con solo su cuerpo (entre begin y end.), en ACarpeta\ANombre: un adb o un ayudante de mentira. }
function DeMentira(ACliente: TCliente; const ACarpeta, ANombre, ACuerpo: string): string;
{ El SDK de Android de un APPDATA de prueba (AppdataPerfil) dice que su adb es ese: el servidor lee SDKAdbPath de los .sdk. }
procedure ApuntaAdb(const AAppdata, AAdb: string);
{ La rama (else if) del cuerpo de un adb de mentira (DeMentira; A, sus argumentos) que contesta a la captura de delphi_adb: lo que mide la pantalla y,
  detras, los bytes de base.png, que esta junto a el. AAntes: Pascal que se corre con esos bytes en B, para fallar o cambiarlos. }
function RamaDeLaCaptura(const ATamano: string; const AAntes: string = ''): string;
{ El id de un trabajo (o de una captura): el sello unico del servidor, entero. }
function EsSelloUnico(const AId: string): Boolean;
{ Las ordenes que apunto en ese fichero un adb de mentira (su linea cruda) desde la ultima vez, troceadas por Windows y sin su exe; no las de
  start-server, que la tool lanza antes de cada una. Y en un texto, para el detalle. }
function OrdenesDeAdb(const AFichero: string): TArray<TArray<string>>;
function Dichas(const AOrdenes: TArray<TArray<string>>): string;
{ Una linea de ordenes, troceada como la trocea Windows (CommandLineToArgvW): lo que recibe un programa C como adb.exe. }
function ArgvDeWindows(const ALinea: string): TArray<string>;
{ Los nombres de lo que cuelga de la raiz de un form, por el orden del fichero. }
function HijosDelForm(const AFichero: string): TArray<string>;
{ Si esa lista agrupada nombra cada carpeta UNA vez y, dentro de cada una, cada fichero una vez. }
function UnaVez(const AResp: TJson; const ACampo: string = 'folders'; const AHijos: string = 'files'): Boolean;
function EsMarcaDeDueno(const ANombre: string): Boolean;
function MarcaDe(const ACopia: string): string; // la marca de dueno de esa copia de la papelera
{ Planta la marca de una copia de la bateria con lo que el SERVIDOR escribio en la de AReal, que hizo el mismo agente: aqui no se
  compone el nombre de nadie. Una copia sellada de verdad lleva siempre su marca, y sin ella no la purga ningun agente. }
procedure MarcaComo(const AReal, APlantada: string);
{ La carpeta de los informes de los agentes, junto al servidor. }
function INFORMES: string;
{ El proyecto con el que el lint pregunta al motor, sin su extension. }
function ProyectoDeLint: string;

{ ---- el lector de forms ---- }
{ Si la instalacion trae los recursos de ese idioma ('DE') para el RTL. }
function RtlTieneIdioma(const AIdioma: string): Boolean;
{ Lo que dice un renderizador lanzado a mano y con su RTL en ese idioma ('', el que le da Windows) al cargar un form. El idioma de
  un exe se elige en HKCU, con la ruta de la COPIA de la bateria, y se quita al volver: es el unico sitio donde una bateria
  escribe en el registro. }
function JuezEnIdioma(const ARender, AForm: string; const AIdioma: string = ''): string;
{ El motivo y el mensaje de lo que el lector dijo de esa propiedad de ese componente; dos vacios si nada. }
function LoQueDijoElLector(const ASalida, AComponente, APropiedad: string): TArray<string>;

{ ---- los catalogos de mensajes ---- }
type
  { El nombre de cada constante y su texto. }
  TCatalogo = TList<TPair<string, string>>;
{ Las constantes de texto de un catalogo Pascal: literales, #nn y #$hh; una llave DENTRO de un literal no abre un comentario. Una
  referencia a otra constante del mismo catalogo se resuelve; sLineBreak es CRLF. ASufijo, lo que se pega a cada nombre. }
function LeeCatalogo(const ATexto, ASufijo: string): TCatalogo;
{ Los tres catalogos (el del servidor, el del nodo y el de los renderizadores), leidos una vez: el texto de cada constante. }
function Catalogo: TJson;

{ ---- las respuestas ---- }
{ Los ficheros de una respuesta por carpetas (folders: [ dir, files ]): cada uno, un objeto con su path entero y su name. }
function DeCadaGrupo(const AResp: TJson; const ACampo: string = 'folders'; const AHijos: string = 'files'): TArray<TJson>;
{ Los aciertos de una lista por carpetas y ficheros, cada uno con su path entero: los de delphi_search (folders), los de
  delphi_references (confirmed, unverified, mentions, rejected) y los cambios de un renombrado. }
function Aciertos(const AResp: TJson; const ACampo: string = 'folders'): TArray<TJson>;
{ Los argumentos de una subida en dos trozos; el segundo, con su huella. }
function SubidaEnDos(const ARuta, ACrudo, ASha256: string): TArray<TJSONObject>;

{ Si es un XML bien formado, para el lector del IDE (MSXML 6). Y lo que ADice de cada nodo de ese camino (sin espacios de
  nombres: '//*[local-name()="ItemGroup"]'), en el orden del texto. }
function XmlBienFormado(const AFichero: string): Boolean;
function NodosXml(const AXml, ACamino: string; ADice: TFunc<Variant, string>): TArray<string>;
{ Un atributo de un nodo; '' si no lo lleva. }
function AtributoXml(const ANodo: Variant; const ANombre: string): string;
{ Las propiedades del PropertyGroup de un .dproj con esa Condition ('*', el primero), en su orden; vacio si no esta. }
function GrupoDelDproj(const AXml, ACondicion: string): TJson;

{ ---- la red ---- }
const
  META = 'io.modelcontextprotocol/';
  META_CAPACIDADES = META + 'clientCapabilities';
  ACEPTA_STREAMABLE = 'application/json, text/event-stream';
  PROTOCOLO_MODERNO = '2026-07-28';
{ Un POST sin la sesion del arnes. ACabeceras, 'Origin: http://x'. }
function PostSuelto(const AUrl, ACuerpo: string; const AToken: string = ''; const ASesion: string = '';
  const AAcepta: string = ACEPTA_STREAMABLE; APlazo: Integer = 120; const ACabeceras: TArray<string> = nil): TRespuestaHttp;
{ Los params de una peticion moderna, con su _meta. Sin nombre no se presenta; sin version o sin capacidades, ese campo falta. Lo que
  AParams traiga ya en su _meta manda. }
function ParamsModernos(AParams: TJSONObject; const ANombre: string = 'bateria'; const AVersion: string = PROTOCOLO_MODERNO;
  ACapacidades: Boolean = True): TJSONObject;
{ Una peticion del protocolo moderno, sin sesion. ASin, las cabeceras que no se mandan; ACabeceras ('Mcp-Name: x'), las que se
  cambian o se anaden. }
function Moderna(ACliente: TCliente; const AMetodo: string; AParams: TJSONObject = nil; const ANombre: string = 'bateria';
  const AVersion: string = PROTOCOLO_MODERNO; ACapacidades: Boolean = True; const ASin: TArray<string> = nil;
  const ACabeceras: TArray<string> = nil; const ASesion: string = ''; APlazo: Integer = 120): TRespuestaHttp;
{ El texto de una tool llamada asi; sin respuesta, la marca de siempre. }
function LlamaModerna(ACliente: TCliente; const ANombre, ATool: string; AArgs: TJSONObject; APlazo: Integer = 300): string;
{ Una variante de PRUEBA del renderizador de forms AFw ('Vcl' o 'Fmx'), hecha y compilada POR EL SERVIDOR, como la haria un agente:
  sus fuentes, copiados a <jaula>\variante<fw><etiqueta>; cada cambio (fichero, linea de antes, linea de despues) entra con
  delphi_edit, que lo niega si esa linea no esta UNA vez; cada unidad de src\Render\Pruebas, con add-unit; y delphi_build. Su exe;
  si un paso no sale, la bateria se corta con lo que contesto. }
function VarianteDelRenderizador(ACliente: TCliente; const AJaula, AFw: string; const ACambios: TArray<TArray<string>>;
  const AUnidades: TArray<string>; const AEtiqueta: string = ''): string;
{ Una llamada a una tool por HTTP SIN la cabecera Mcp-Session-Id y sin initialize, con el token de ese cliente: su texto. }
function LlamaSinSesion(ACliente: TCliente; const ATool: string; AArgs: TJSONObject): string;
{ Un GET sin la sesion del arnes; su cuerpo, en crudo. ACabeceras, 'Accept: text/event-stream'. }
function PideSuelto(const AUrl, AToken: string; APlazo: Integer = 60; const ACabeceras: TArray<string> = nil): TRespuestaHttp;
{ Una direccion de TEST-NET (RFC 5737) que ninguna bateria ha usado hoy: Windows recuerda las que no contestan. }
function HostTestnetNuevo: string;
{ Las conexiones TCP a AHost que se vieron mientras duraba AHace. }
function RedDurante(const AHost: string; AHace: TProc): TArray<string>;

implementation

uses
  Winapi.Windows, Winapi.ShellAPI, Winapi.SHFolder, Winapi.ActiveX, System.Win.ComObj, System.Variants, System.Classes, System.IOUtils,
  System.RegularExpressions, System.Win.Registry,
  System.Net.HttpClient, System.Net.URLClient, System.NetEncoding, System.Hash, Bat.Prueba, System.StrUtils, Winapi.Winsock2, Lsp.Texts;

var
  Version: string;
  Huellas: TArray<string>; // las que no estaban
  ElCatalogo: TJson;

function TRespuestaHttp.Cabecera(const ANombre: string): string;
begin
  Result := '';
  var M := TRegEx.Match(Cabeceras, '^' + TRegEx.Escape(ANombre) + ': (.*)$', [roMultiLine, roIgnoreCase]);
  if M.Success then
    Result := M.Groups[1].Value.TrimRight;
end;

function VersionDelIde: string;
begin
  if Version = '' then
  begin
    var Casa := Carpeta(Format('d_version-activa-%d', [GetCurrentProcessId]));
    var S := TStdio.Create(CopiaExe(Casa + '\srv', []), ['DELPHI_MCP_ROOTS=' + Casa], 'version-activa');
    try
      Version := InstalacionActiva(S)['version'].Txt;
    finally
      S.Free;
      Borra(Casa);
    end;
  end;
  Result := Version;
end;

function ValorDelIde(const ASubclave, ANombre: string): string;
begin
  Result := '';
  var R := TRegistry.Create(KEY_READ);
  try
    R.RootKey := HKEY_CURRENT_USER;
    var Clave := 'Software\Embarcadero\BDS\' + VersionDelIde;
    if ASubclave <> '' then
      Clave := Clave + '\' + ASubclave;
    if R.OpenKeyReadOnly(Clave) and R.ValueExists(ANombre) and (R.GetDataType(ANombre) in [rdString, rdExpandString]) then
      Result := R.ReadString(ANombre);
  finally
    R.Free;
  end;
end;

function DelRegistroDelIde(const ASubclave: string; AClaves: Boolean): TArray<string>;
begin
  Result := nil;
  var R := TRegistry.Create(KEY_READ);
  var Sus := TStringList.Create;
  try
    R.RootKey := HKEY_CURRENT_USER;
    if R.OpenKeyReadOnly('Software\Embarcadero\BDS\' + VersionDelIde + '\' + ASubclave) then
      if AClaves then
        R.GetKeyNames(Sus)
      else
        R.GetValueNames(Sus);
    Result := Sus.ToStringArray;
  finally
    Sus.Free;
    R.Free;
  end;
end;

function ValoresDelIde(const ASubclave: string): TArray<string>;
begin
  Result := DelRegistroDelIde(ASubclave, False);
end;

function ClavesDelIde(const ASubclave: string): TArray<string>;
begin
  Result := DelRegistroDelIde(ASubclave, True);
end;

function RaizInstalada: string;
begin
  Result := ValorDelIde('', 'RootDir').TrimRight(['\']);
end;

function SufijoDelIde: string;
begin
  Result := '';
  for var F in Ficheros(RaizInstalada + '\bin', 'dcc32*.dll') do
  begin
    var M := TRegEx.Match(ExtractFileName(F), '^dcc32(\d{3})\.dll$', [roIgnoreCase]);
    if M.Success then
      Exit(M.Groups[1].Value);
  end;
end;

function CarpetaSdks: string;
var
  Suya: array [0 .. MAX_PATH] of Char;
begin
  Result := ValorDelIde('Environment Variables', 'BDSPLATFORMSDKSDIR');
  for var M in TRegEx.Matches(Result, '\$\((\w+)\)') do
    if GetEnvironmentVariable(M.Groups[1].Value) <> '' then
      Result := Result.Replace(M.Value, GetEnvironmentVariable(M.Groups[1].Value));
  if (Result <> '') and not Result.Contains('$(') then
    Exit(Result.TrimRight(['\']));
  SHGetFolderPath(0, CSIDL_PERSONAL, 0, 0, Suya);
  Result := string(Suya) + '\Embarcadero\Studio\SDKs';
end;

function AppdataPerfil(const ABase, ANombre, AHost, APlataforma: string; APorDefecto: Boolean): string;
const
  PERFIL = '<?xml version="1.0" encoding="utf-8"?>'#10 +
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003" DefaultTargets="">'#10'  <PropertyGroup>'#10 +
    '    <Profile_platform>%s</Profile_platform>'#10'    <Profile_host>%s</Profile_host>'#10 +
    '    <Profile_port>64211</Profile_port>'#10'    <Profile_password>00</Profile_password>'#10'  </PropertyGroup>'#10 +
    '</Project>'#10;
begin
  Result := ABase + '\appdata';
  var DeVerdad := GetEnvironmentVariable('APPDATA') + '\Embarcadero\BDS';
  if TDirectory.Exists(DeVerdad) then
    for var Suya in TDirectory.GetDirectories(DeVerdad) do
    begin
      var Aqui := Result + '\Embarcadero\BDS\' + ExtractFileName(Suya);
      ForceDirectories(Aqui);
      for var F in TDirectory.GetFiles(Suya) do
        if F.ToLower.EndsWith('.proj') or F.ToLower.EndsWith('.sdk') then
          try
            TFile.Copy(F, Aqui + '\' + ExtractFileName(F), True);
          except
            on E: EInOutError do; // el IDE lo tiene abierto: sin el, como sin instalar
          end;
      EscribeCrudo(Aqui + '\' + ANombre + '.profile', AUtf8(Format(PERFIL, [APlataforma, AHost]).Replace(#10, #13#10)));
      var Opciones := Aqui + '\EnvOptions.proj';
      if APorDefecto and TFile.Exists(Opciones) then
      begin
        var T := DeUtf8(Crudo(Opciones));
        var Grupo := Format('<PropertyGroup Condition="''$(Platform)''==''%s''">', [APlataforma]);
        Exige(T.Contains(Grupo), 'EnvOptions.proj sin el grupo de ' + APlataforma);
        EscribeCrudo(Opciones, AUtf8(StringReplace(T, Grupo, Grupo + #13#10'        <DefaultProfile>' + ANombre +
          '</DefaultProfile>', [])));
      end;
    end;
  var Huella := CarpetaSdks + '\' + ANombre;
  if not EstaElNombre(Huella) then
    Pon(Huellas, Huella);
end;

{ ---- proyectos ---- }

procedure EscribeGrupoVacio(const AFichero: string);
begin
  EscribeCrudo(AFichero, #$00EF#$00BB#$00BF'<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '    <PropertyGroup>'#13#10'        <ProjectGuid>{8CE8EDB2-1C71-4284-B6E5-466F36010B99}</ProjectGuid>'#13#10 +
    '    </PropertyGroup>'#13#10'    <ProjectExtensions>'#13#10 +
    '        <Borland.Personality>Default.Personality.12</Borland.Personality>'#13#10'        <Borland.ProjectType/>'#13#10 +
    '        <BorlandProject>'#13#10'            <Default.Personality/>'#13#10'        </BorlandProject>'#13#10 +
    '    </ProjectExtensions>'#13#10'    <Import Project="$(BDS)\Bin\CodeGear.Group.Targets" ' +
    'Condition="Exists(''$(BDS)\Bin\CodeGear.Group.Targets'')"/>'#13#10'</Project>'#13#10);
end;

function Agrupa(ACliente: TCliente; const AGrupo: string; const AProyectos: TArray<string>): string;
begin
  EscribeGrupoVacio(AGrupo);
  Result := '';
  for var P in AProyectos do
    Result := ACliente.Call('delphi_config', ['command', 'add-project', 'project', AGrupo, 'path', P]);
end;

function ClaveDeConfig(const AXml, AConfig: string): string;
begin
  var M := TRegEx.Match(AXml, Format('<BuildConfiguration\s+Include="%s">\s*<Key>(\w+)</Key>', [TRegEx.Escape(AConfig)]));
  if not M.Success then
    Exit('?');
  Result := M.Groups[1].Value;
end;

function PatronDeTablas(const AVersion, AMarco: string): string;
begin
  Result := Format('^tabla_%s_([\d.]*)_(%s)_([0-9a-f]{12})_g(\d+)\.txt$', [TRegEx.Escape(AVersion), AMarco]);
end;

function NombreDeTabla(const AVersion, ABuild, AMarco, AHuella: string; AGeneracion: Integer): string;
begin
  Result := Format('tabla_%s_%s_%s_%s_g%d.txt', [AVersion, ABuild, AMarco, AHuella, AGeneracion]);
end;

{ ---- los fuentes del servidor ---- }

{ Lo que va dentro del programa con ese nombre (Fuentes.rc). }
function DeDentro(const ARel: string): TBytes;
begin
  var Suyo := ARel.Substring(ARel.LastIndexOf('/') + 1).Replace('.', '_').Replace('-', '_').ToUpper;
  Exige(FindResource(HInstance, PChar(Suyo), RT_RCDATA) <> 0, ARel + ' no va en Fuentes.rc');
  var Dentro := TResourceStream.Create(HInstance, Suyo, RT_RCDATA);
  try
    SetLength(Result, Dentro.Size);
    Dentro.ReadBuffer(Result, Length(Result));
  finally
    Dentro.Free;
  end;
end;

function FuenteEntero(const ARel: string): string;
begin
  Result := SinMarca(TEncoding.UTF8.GetString(DeDentro(ARel)));
end;

procedure SacaFichero(const ARel, ADonde: string);
begin
  Escribe(ADonde, DeDentro(ARel));
end;

function DelFuente(const ARel, ANombre, AValor: string): string;
begin
  var M := TRegEx.Match(FuenteEntero(ARel).Replace(#13#10, #10),
    Format('^\s*%s\s*(?::\s*[\w.]+\s*)?=\s*%s\s*;', [TRegEx.Escape(ANombre), AValor]), [roMultiLine, roIgnoreCase]);
  Exige(M.Success, Format('la constante %s no esta en %s', [ANombre, ARel]));
  Result := M.Groups[1].Value;
end;

function CadenaDelFuente(const ARel, ANombre: string): string;
begin
  Result := '';
  // puede ir partida en varias lineas: 'una parte ' + 'y la otra'
  var Entera := DelFuente(ARel, ANombre, '(''(?:[^''\r\n]|'''')*''(?:\s*\+\s*''(?:[^''\r\n]|'''')*'')*)');
  for var Trozo in TRegEx.Matches(Entera, '''((?:[^''\r\n]|'''')*)''') do
    Result := Result + Trozo.Groups[1].Value.Replace('''''', '''');
end;

function EnteroDelFuente(const ARel, ANombre: string): Integer;
begin
  Result := 1;
  for var Factor in DelFuente(ARel, ANombre, '(\d+(?:\s*\*\s*\d+)*)').Split(['*']) do
    Result := Result * StrToInt(Factor.Trim);
end;

function INFORMES: string;
begin
  var M := TRegEx.Match(FuenteEntero('Server/Lsp.Casa.pas'),
    'function CarpetaDeInformes: string;\s*begin\s*Result := ServerDir\(''([^'']*)''\)');
  Exige(M.Success, 'CarpetaDeInformes ya no se escribe asi');
  Result := M.Groups[1].Value;
end;

{ Letras y cifras ASCII, lo demas un guion, 40 como mucho, sin guiones en los bordes, en minusculas. }
function Slug(const ATexto: string): string;
begin
  Result := '';
  for var C in ATexto do
  begin
    if CharInSet(C, ['a'..'z', 'A'..'Z', '0'..'9']) then
      Result := Result + C
    else if (Result <> '') and not Result.EndsWith('-') then
      Result := Result + '-';
    if Length(Result) >= 40 then
      Break;
  end;
  Result := Result.Trim(['-']).ToLower;
end;

{ Como trozo de un nombre de fichero, sin que dos distintos coincidan. }
function NombreSinChoques(const ANombre: string): string;
begin
  Result := Slug(ANombre);
  if Result <> ANombre.ToLower then
    Result := Result + IfThen(Result <> '', '-') + THashMD5.GetHashString(ANombre.ToLower).Substring(0, 8);
end;

function Buzon(const ARaiz, AAgente, AWorkspace: string): string;

  function DeLaCasa(const ANombre: string): string;
  begin
    Result := CadenaDelFuente('Server/Lsp.Casa.pas', ANombre);
  end;

begin
  Result := ARaiz + '\' + (if AWorkspace = '' then DeLaCasa('BUZON_SIN_WORKSPACE')
    else DeLaCasa('BUZON_PREFIJO_WORKSPACE') + NombreSinChoques(AWorkspace));
  if Slug(AAgente) <> '' then
    Result := Result + '\' + Slug(AAgente);
end;

function CasaDeCapturas(const ASrvDir: string): string;
begin
  Result := ASrvDir + '\' + TEMPORALES + '\' + CadenaDelFuente('Server/Lsp.Casa.pas', 'CAPTURAS_SUB');
end;

function CasaDeCapturas(const ASrvDir, AAgente, AWorkspace: string): string;
begin
  Result := Buzon(CasaDeCapturas(ASrvDir), AAgente, AWorkspace);
end;

function EscritorioVisto(const APerfil, AWorkspace, AAppdata: string): string;
begin
  var Suya := FuenteEntero('Server/Lsp.Casa.pas');
  Suya := Suya.Substring(Suya.LastIndexOf('function FicheroDeEscritorioVisto('), 400);
  var M := TRegEx.Match(Suya, '(?s)TPath\.Combine\(''(\w+)'', CarpetaDeWorkspace.*?NombreSinChoques\(APerfil\) \+ ''(\.\w+)''');
  Exige(M.Success, 'FicheroDeEscritorioVisto ya no se lee');
  Result := (if AAppdata = '' then CacheDelServidor else AAppdata) + '\DelphiLspMcp\' +
    Buzon(M.Groups[1].Value, '', AWorkspace) + '\' + NombreSinChoques(APerfil) + M.Groups[2].Value;
end;

function UnPrograma(ACliente: TCliente; const ACarpeta, ANombre, AFuente: string): string;
begin
  var R := ACliente.Call('delphi_create', ['kind', 'project-console', 'name', ANombre, 'dir', ACarpeta], 180);
  Exige(not Fallo(R), 'el proyecto ' + ANombre + ': ' + R);
  Escribe(ACarpeta + '\' + ANombre + '.dpr', Crlf(AFuente));
  R := ACliente.Call('delphi_build', ['project', ACarpeta + '\' + ANombre + '.dproj', 'platform', 'Win64'], 600);
  Exige(TJson.De(R)['success'].Si, 'no compila ' + ANombre + ': ' + R);
  Result := RutaReal(TJson.De(R)['output'].Txt);
end;

function DeMentira(ACliente: TCliente; const ACarpeta, ANombre, ACuerpo: string): string;
begin
  Result := UnPrograma(ACliente, ACarpeta + '\' + ANombre, ANombre, Format('program %s;'#10#10'{$APPTYPE CONSOLE}'#10#10'uses'#10 +
    '  Winapi.Windows, System.SysUtils, System.IOUtils;'#10#10'begin'#10'%send.'#10, [ANombre, ACuerpo]));
  Check('fixture: el ayudante de mentira ' + ANombre + ' compila', TFile.Exists(Result), Result);
end;

function EsSelloUnico(const AId: string): Boolean;
const
  CASA = 'Server/Lsp.Casa.pas';
begin
  var M := TRegEx.Match(FuenteEntero(CASA), 'SELLO_UNICO_PATRON = ''([^'']*)'' \+ FRAGMENTO_UNICO_PATRON;');
  Exige(M.Success, 'SELLO_UNICO_PATRON ya no se lee en ' + CASA);
  Result := TRegEx.IsMatch(AId, '\A' + M.Groups[1].Value + CadenaDelFuente(CASA, 'FRAGMENTO_UNICO_PATRON') + '\z');
end;

function OrdenesDeAdb(const AFichero: string): TArray<TArray<string>>;
begin
  Result := nil;
  if not Existe(AFichero) then
    Exit;
  for var L in Lineas(TextoUtf8(AFichero)) do
    if L.Trim <> '' then
    begin
      var Trozos := ArgvDeWindows(L);
      if not MatchStr('start-server', Trozos) then
        Result := Result + [Copy(Trozos, 1)];
    end;
  Borra(AFichero);
end;

function Dichas(const AOrdenes: TArray<TArray<string>>): string;
begin
  Result := '';
  for var Una in AOrdenes do
    Result := Result + '[' + string.Join(' | ', Una) + '] ';
end;

function RamaDeLaCaptura(const ATamano, AAntes: string): string;
begin
  Result := '  else if (Length(A) >= 2) and (A[0] = ''exec-out'') and A[1].StartsWith(''screencap -p'') then'#10'  begin'#10 +
    '    var B := TFile.ReadAllBytes(TPath.Combine(ExtractFilePath(ParamStr(0)), ''base.png''));'#10 + AAntes +
    '    Write(''Physical size: ' + ATamano + '''#10''Physical density: 160''#10);'#10'    Flush(Output);'#10 +
    '    FileWrite(GetStdHandle(STD_OUTPUT_HANDLE), B[0], Length(B));'#10'  end'#10;
end;

procedure ApuntaAdb(const AAppdata, AAdb: string);
begin
  var Con := 0;
  for var F in Ficheros(AAppdata, '*.sdk', True) do
  begin
    var T := TextoUtf8(F);
    if T.Contains('<SDKAdbPath>') then
    begin
      Inc(Con);
      EscribeCrudo(F, AUtf8(Sustituye(T, '<SDKAdbPath>[^<]*</SDKAdbPath>',
        function(M: TMatch): string
        begin
          Result := '<SDKAdbPath>' + AAdb + '</SDKAdbPath>';
        end)));
    end;
  end;
  if Con = 0 then
    for var V in Nombres(AAppdata + '\Embarcadero\BDS') do
      EscribeCrudo(AAppdata + '\Embarcadero\BDS\' + V + '\AdbFalso.sdk',
        AUtf8('<Project><PropertyGroup><SDKAdbPath>' + AAdb + '</SDKAdbPath></PropertyGroup></Project>'#13#10));
end;

function ArgvDeWindows(const ALinea: string): TArray<string>;
var
  Cuantos: Integer;
begin
  var Trozos := CommandLineToArgvW(PChar(ALinea), Cuantos);
  Win32Check(Trozos <> nil);
  try
    Result := nil;
    for var I := 0 to Cuantos - 1 do
      Result := Result + [string(PPWideChar(PByte(Trozos) + I * SizeOf(PWideChar))^)];
  finally
    LocalFree(HLOCAL(Trozos));
  end;
end;

function HijosDelForm(const AFichero: string): TArray<string>;
begin
  Result := nil;
  for var L in Lineas(Crudo(AFichero)) do
    if L.StartsWith('  object ') or L.StartsWith('  inline ') then
      Result := Result + [Palabras(L)[1].TrimRight([':'])];
end;

function UnaVez(const AResp: TJson; const ACampo, AHijos: string): Boolean;

  function SinRepetidos(const A: TArray<string>): Boolean;
  begin
    Result := Length(SinRepetir(A)) = Length(A);
  end;

begin
  var Carpetas: TArray<string> := nil;
  Result := True;
  for var G in AResp[ACampo].Lista do
  begin
    Carpetas := Carpetas + [G['dir'].Txt.ToLower];
    var Suyos: TArray<string> := nil;
    for var E in G[AHijos].Lista do
      Suyos := Suyos + [(if E.Trae('name') then E['name'].Txt else E.Txt).ToLower];
    Result := Result and SinRepetidos(Suyos);
  end;
  Result := Result and SinRepetidos(Carpetas);
end;

function EsEstaMaquina(const AHost: string): Boolean;
begin
  Result := (AHost <> '') and SameText(AHost, GetEnvironmentVariable('COMPUTERNAME'));
end;

function FronteraDeSalida(const ASalida: string; out AAntes, ADespues: TArray<string>): string;
begin
  AAntes := Lineas(ASalida);
  ADespues := nil;
  Result := '';
  for var I := 0 to High(AAntes) do
    if Abre(AAntes[I], SN_REMOTERUN_LO_NUEVO_FMT) then
    begin
      Result := AAntes[I];
      ADespues := Copy(AAntes, I + 1, MaxInt);
      AAntes := Copy(AAntes, 0, I);
      Exit;
    end;
end;

procedure PlantaIntermedios(const ACarpeta: string; out AViejo, AFresco: string);
begin
  var Ext := CadenaDelFuente('Server/Lsp.Puertas.pas', 'TEMPORAL_DE_SUSTITUCION_EXT');
  CreaCarpeta(ACarpeta);
  AViejo := ACarpeta + '\.muerto.txt.0123abcd' + Ext;
  AFresco := ACarpeta + '\.vivo.txt.89abcdef' + Ext;
  EscribeCrudo(AViejo, 'x');
  EscribeCrudo(AFresco, 'x');
  Envejece(AViejo, 2 * 3600);
end;

function MarcaDe(const ACopia: string): string;
begin
  Result := ACopia + CadenaDelFuente('Server/Lsp.Casa.pas', 'MARCA_DUENO_EXT');
end;

function EsMarcaDeDueno(const ANombre: string): Boolean;
begin
  Result := ANombre.EndsWith(MarcaDe(''), True);
end;

procedure MarcaComo(const AReal, APlantada: string);
begin
  EscribeCrudo(MarcaDe(APlantada), Crudo(MarcaDe(AReal)));
end;

function ProyectoDeLint: string;
begin
  Result := ChangeFileExt(CadenaDelFuente('Server/Lsp.ConfigFabricator.pas', 'PROYECTO_DE_LINT'), '');
end;

function XmlBienFormado(const AFichero: string): Boolean;
begin
  CoInitialize(nil); // hasta que acabe el programa: lo que el compilador guarda de D se suelta al salir, despues de un CoUninitialize
  var D: Variant := CreateOleObject('Msxml2.DOMDocument.6.0');
  D.async := False;
  D.validateOnParse := False;
  Result := D.load(AFichero);
end;

function NodosXml(const AXml, ACamino: string; ADice: TFunc<Variant, string>): TArray<string>;
begin
  CoInitialize(nil);
  Result := nil;
  var D: Variant := CreateOleObject('Msxml2.DOMDocument.6.0');
  D.async := False;
  D.validateOnParse := False;
  // la declaracion dice utf-8, y lo que se le da ya es texto
  if not D.loadXML(TRegEx.Replace(SinMarca(AXml), '\A\s*<\?xml[^>]*\?>', '')) then
    raise EBateria.Create('no es XML: ' + VarToStr(D.parseError.reason));
  var Nodos: Variant := D.selectNodes(ACamino);
  for var I := 0 to Integer(Nodos.length) - 1 do
    Result := Result + [ADice(Nodos.item[I])];
end;

function AtributoXml(const ANodo: Variant; const ANombre: string): string;
begin
  Result := VarToStr(ANodo.getAttribute(ANombre));
end;

function GrupoDelDproj(const AXml, ACondicion: string): TJson;
begin
  var Grupos := NodosXml(AXml, '//*[local-name()="PropertyGroup"]', function(G: Variant): string
    begin
      if (ACondicion <> '*') and (AtributoXml(G, 'Condition').Replace(' ', '') <> ACondicion.Replace(' ', '')) then
        Exit('');
      var O := TJSONObject.Create;
      for var I := 0 to Integer(G.childNodes.length) - 1 do
      begin
        var E: Variant := G.childNodes.item[I];
        if Integer(E.nodeType) = 1 then
          O.AddPair(VarToStr(E.baseName), VarToStr(E.text));
      end;
      Result := EnJson(O);
    end);
  Result := TJson.De('{}');
  for var G in Grupos do
    if G <> '' then
      Exit(TJson.De(G));
end;

{ ---- el lector de forms ---- }

function RtlTieneIdioma(const AIdioma: string): Boolean;
begin
  Result := (SufijoDelIde <> '') and TFile.Exists(Format('%s\bin\rtl%s.%s', [RaizInstalada, SufijoDelIde, AIdioma.ToLower]));
end;

function JuezEnIdioma(const ARender, AForm, AIdioma: string): string;
const
  LOCALES = 'Software\Embarcadero\Locales';
begin
  var R := TRegistry.Create;
  try
    var Suyo := Larga(ARender);
    if AIdioma <> '' then
    begin
      Exige(R.OpenKey(LOCALES, True), LOCALES);
      // los que dejo una bateria que murio a medias: de las baterias, y con el exe ya borrado
      var Todos := TStringList.Create;
      R.GetValueNames(Todos);
      for var N in Todos do
        if N.StartsWith(Larga(RaizDeLasBaterias) + '\', True) and not TFile.Exists(N) then
          R.DeleteValue(N);
      Todos.Free;
      R.WriteString(Suyo, AIdioma);
    end;
    try
      Result := Ejecuta([ARender, '--path', AForm, '--writeback', 'on', '--timeout', '120000', '--bds', VersionDelIde, '--bdsroot',
        RaizInstalada], ExtractFileDir(AForm), nil, 240).Texto;
    finally
      if AIdioma <> '' then
        R.DeleteValue(Suyo);
    end;
  finally
    R.Free;
  end;
end;

function LoQueDijoElLector(const ASalida, AComponente, APropiedad: string): TArray<string>;
const
  PROTOCOLO_DEL_LECTOR = 'Render/FormRenderProtocolo.inc';
begin
  for var L in Lineas(ASalida) do
    for var Clave in [CadenaDelFuente(PROTOCOLO_DEL_LECTOR, 'FR_NOT_LOADED'), CadenaDelFuente(PROTOCOLO_DEL_LECTOR, 'FR_IGNORED')] do
      if L.StartsWith(Clave) then
      begin
        var P := L.Substring(Length(Clave)).Split([CadenaDelFuente(PROTOCOLO_DEL_LECTOR, 'FR_PARTES_SEP')], 6);
        if (Length(P) = 6) and (P[2] = AComponente) and (P[3] = APropiedad) then
          Exit(TArray<string>.Create(P[4], P[5]));
      end;
  Result := ['', ''];
end;

{ ---- los catalogos de mensajes ---- }

function LeeCatalogo(const ATexto, ASufijo: string): TCatalogo;
const
  TROZO = '''((?:[^'']|'''')*)''|#(\$[0-9A-Fa-f]+|\d+)|//[^\n]*|\{[^}]*\}|\(\*[\s\S]*?\*\)|([A-Za-z_]\w*)|(;)';
var
  Crudas: TDictionary<string, TArray<string>>; // cada trozo, con lo que es delante: 's' un texto, 'r' una referencia

  function Texto(const ANombre: string; AHondo: Integer): string;
  begin
    Result := '';
    var Suyos: TArray<string>;
    if (AHondo > 10) or not Crudas.TryGetValue(ANombre, Suyos) then
      Exit;
    for var T in Suyos do
      if T[1] = 's' then
        Result := Result + T.Substring(1)
      else if SameText(T, 'rsLineBreak') then
        Result := Result + sLineBreak
      else
        Result := Result + Texto(T.Substring(1), AHondo + 1);
  end;

begin
  Result := TCatalogo.Create;
  Crudas := TDictionary<string, TArray<string>>.Create;
  try
    var Nombres: TArray<string> := nil;
    var Pieza := TRegEx.Create(TROZO);
    for var M in TRegEx.Matches(ATexto, '(?m)^  ([A-Z][A-Z0-9_]*)\s*=') do
    begin
      var Antes := ATexto.Substring(0, M.Index - 1);
      if Antes.LastIndexOf('{') > Antes.LastIndexOf('}') then
        Continue; // dentro de un comentario
      var Trozos: TArray<string> := nil;
      var HayTexto := False;
      var P := Pieza.Match(ATexto, M.Index + M.Length);
      while P.Success and (P.Value <> ';') do
      begin
        if P.Value[1] = '''' then
          Trozos := Trozos + ['s' + P.Groups[1].Value.Replace('''''', '''')]
        else if P.Value[1] = '#' then
          Trozos := Trozos + ['s' + Char(StrToInt(P.Groups[2].Value))]
        else if (P.Groups.Count > 3) and (P.Groups[3].Value <> '') then
          Trozos := Trozos + ['r' + P.Value];
        HayTexto := HayTexto or CharInSet(P.Value[1], ['''', '#']);
        P := P.NextMatch;
      end;
      if HayTexto and not Crudas.ContainsKey(M.Groups[1].Value) then
      begin
        Crudas.Add(M.Groups[1].Value, Trozos);
        Nombres := Nombres + [M.Groups[1].Value];
      end;
    end;
    for var N in Nombres do
      Result.Add(TPair<string, string>.Create(N + ASufijo, Texto(N, 0)));
  finally
    Crudas.Free;
  end;
end;

function Catalogo: TJson;
begin
  if not ElCatalogo.Hay then
  begin
    var O := TJSONObject.Create;
    for var Rel in ['Server/Lsp.Texts.pas', 'DesktopNode/Mld.Textos.pas', 'Render/FormRender.Textos.pas'] do
    begin
      var Suyo := LeeCatalogo(FuenteEntero(Rel), '');
      for var C in Suyo do
        if O.Values[C.Key] = nil then // el primero que lo dice
          O.AddPair(C.Key, C.Value);
      Suyo.Free;
    end;
    ElCatalogo := TJson.De(EnJson(O));
  end;
  Result := ElCatalogo;
end;

{ ---- las respuestas ---- }

function DeCadaGrupo(const AResp: TJson; const ACampo, AHijos: string): TArray<TJson>;
begin
  Result := nil;
  for var G in AResp[ACampo].Lista do
  begin
    var Dir := G['dir'].Txt;
    Exige(G['dir'].Hay and G[AHijos].Hay, ACampo + ': un grupo sin la forma dir + ' + AHijos + ': ' + G.Txt);
    Exige(not Dir.EndsWith(':'), 'dir de una unidad SIN barra: ' + Dir);
    if not Dir.EndsWith('\') then
      Dir := Dir + '\';
    for var E in G[AHijos].Lista do
    begin
      var Uno: TJSONObject;
      var Nombre := E.Txt;
      if Nombre.StartsWith('{') then
      begin
        Exige(not E.Trae('path') and not E.Trae('dir'), ACampo + ': una entrada trae su propia ruta: ' + E.Txt);
        Uno := E.Copia as TJSONObject;
        Nombre := E['name'].Txt;
      end
      else
        Uno := Obj(['name', Nombre]);
      try
        Uno.AddPair('path', Dir + Nombre);
        Result := Result + [TJson.De(Uno.ToJSON)];
      finally
        Uno.Free;
      end;
    end;
  end;
end;

function Aciertos(const AResp: TJson; const ACampo: string): TArray<TJson>;
begin
  Result := nil;
  for var F in DeCadaGrupo(AResp, ACampo) do
    for var H in F['hits'].Lista do
    begin
      Exige(not H.Trae('path') and not H.Trae('dir'), ACampo + ': un acierto trae su propia ruta: ' + H.Txt);
      var Uno := H.Copia as TJSONObject;
      try
        Uno.AddPair('path', F['path'].Txt);
        Result := Result + [TJson.De(Uno.ToJSON)];
      finally
        Uno.Free;
      end;
    end;
end;

function SubidaEnDos(const ARuta, ACrudo, ASha256: string): TArray<TJSONObject>;
begin
  Exige(ACrudo.Length >= 2, 'una subida en dos necesita 2 bytes o mas');
  var M := ACrudo.Length div 2;
  Result := [Obj(['path', ARuta, 'offset', 0, 'chunkbase64', EnBase64(ACrudo.Substring(0, M))]),
    Obj(['path', ARuta, 'offset', M, 'chunkbase64', EnBase64(ACrudo.Substring(M)), 'sha256', ASha256])];
end;

{ ---- la red ---- }

function PideSuelto(const AUrl, AToken: string; APlazo: Integer; const ACabeceras: TArray<string>): TRespuestaHttp;
begin
  var Cliente := THTTPClient.Create;
  try
    Cliente.ResponseTimeout := APlazo * 1000;
    var Suyas: TNetHeaders := nil;
    if AToken <> '' then
      Suyas := [TNetHeader.Create('Authorization', 'Bearer ' + AToken)];
    for var C in ACabeceras do
      Suyas := Suyas + [TNetHeader.Create(C.Substring(0, C.IndexOf(':')), C.Substring(C.IndexOf(':') + 1).Trim)];
    var R := Cliente.Get(AUrl, nil, Suyas);
    Result.Codigo := R.StatusCode;
    var B: TBytes;
    SetLength(B, R.ContentStream.Size);
    R.ContentStream.Position := 0;
    R.ContentStream.ReadBuffer(B, Length(B));
    Result.Cuerpo := DeBytes(B);
    Result.Cabeceras := '';
    for var H in R.Headers do
      Result.Cabeceras := Result.Cabeceras + H.Name + ': ' + H.Value + #10;
  finally
    Cliente.Free;
  end;
end;

function DestinoRealPedido: Boolean;
begin
  Result := GetEnvironmentVariable(DESTINO_REAL) = '1';
end;

function HostDePerfil(const APerfil: string): string;
begin
  var Fichero := GetEnvironmentVariable('APPDATA') + '\Embarcadero\BDS\' + VersionDelIde + '\' + APerfil + '.profile';
  Result := '';
  if TFile.Exists(Fichero) then
    Result := string.Join('', Copy(Todas(TextoUtf8(Fichero), '<Profile_host>([^<]+)</Profile_host>'), 0, 1));
end;

function LlegoAAdb(const AResp: string): Boolean;
begin
  Result := Abre(AResp, SR_ADB_GONE_FMT) or Abre(AResp, SR_ADB_FALLO_FMT) or Abre(AResp, SR_ADB_CONNECT_FALLO_FMT) or
    Abre(AResp, SR_ADB_RUN_FALLO_FMT) or not Fallo(AResp);
end;

function PrefiereUtf8: Boolean;
begin
  Result := ValorDelIde('Editor', 'DefaultFileFilter').ToLower.Contains('utf8toutf8');
end;

function ParamsModernos(AParams: TJSONObject; const ANombre, AVersion: string; ACapacidades: Boolean): TJSONObject;
begin
  Result := AParams;
  if Result = nil then
    Result := TJSONObject.Create;
  var Suyo := TJSONObject.Create;
  var Traia := Result.RemovePair('_meta');
  if AVersion <> '' then
    Suyo.AddPair(META + 'protocolVersion', AVersion);
  if ACapacidades then
    Suyo.AddPair(META_CAPACIDADES, TJSONObject.Create);
  if ANombre <> '' then
    Suyo.AddPair(META + 'clientInfo', Obj(['name', ANombre, 'version', '1']));
  if Traia <> nil then
    for var Par in Traia.JsonValue as TJSONObject do
    begin
      Suyo.RemovePair(Par.JsonString.Value).Free;
      Suyo.AddPair(Par.JsonString.Value, Par.JsonValue.Clone as TJSONValue);
    end;
  Traia.Free;
  Result.AddPair('_meta', Suyo);
end;

var
  UltimaModerna: Integer = 50000; // los id de estas, lejos de los del cliente

function Moderna(ACliente: TCliente; const AMetodo: string; AParams: TJSONObject; const ANombre, AVersion: string;
  ACapacidades: Boolean; const ASin, ACabeceras: TArray<string>; const ASesion: string; APlazo: Integer): TRespuestaHttp;
begin
  var Cli := ACliente as THttp;
  var Id := AtomicIncrement(UltimaModerna);
  var Params := ParamsModernos(AParams, ANombre, AVersion, ACapacidades);
  var Suyas := TDictionary<string, string>.Create;
  try
    Suyas.Add('MCP-Protocol-Version', UnoUOtro(AVersion, PROTOCOLO_MODERNO));
    Suyas.Add('Mcp-Method', AMetodo);
    var Destino := Params.GetValue<string>('name', Params.GetValue<string>('uri', ''));
    if MatchStr(AMetodo, ['tools/call', 'resources/read', 'prompts/get']) and (Destino <> '') then
      Suyas.Add('Mcp-Name', Destino);
    for var C in ACabeceras do
      if C.Substring(C.IndexOf(':') + 1).Trim <> '' then // una vacia, WinHTTP no la manda: revienta
        Suyas.AddOrSetValue(C.Substring(0, C.IndexOf(':')), C.Substring(C.IndexOf(':') + 1).Trim);
    for var C in ASin do
      Suyas.Remove(C);
    var Lineas: TArray<string> := nil;
    for var C in Suyas do
      Lineas := Lineas + [C.Key + ': ' + C.Value];
    Result := PostSuelto(Cli.Url, EnJson(Obj(['jsonrpc', '2.0', 'id', Id, 'method', AMetodo, 'params', Params])), Cli.Token, ASesion,
      ACEPTA_STREAMABLE, APlazo, Lineas);
  finally
    Suyas.Free;
  end;
  Result.Mensaje := '';
  var Fingido := RespuestaFingida;
  if Fingido <> '' then
  begin
    if Fingido <> SIN_RESPUESTA then
      Result.Mensaje := EnJson(Obj(['result', Obj(['content', TJSONArray.Create(Obj(['type', 'text', 'text', Fingido]))])]));
    Exit;
  end;
  for var M in MensajesDe(Result.Cuerpo) do
    if TJson.De(M)['id'].Num = Id then
      Result.Mensaje := M;
end;

function LlamaModerna(ACliente: TCliente; const ANombre, ATool: string; AArgs: TJSONObject; APlazo: Integer): string;
begin
  var M := Moderna(ACliente, 'tools/call', Obj(['name', ATool, 'arguments', AArgs]), ANombre, PROTOCOLO_MODERNO, True, nil, nil, '',
    APlazo).Mensaje;
  if M = '' then
    Exit(SIN_RESPUESTA);
  Result := TextoDe(TJson.De(M));
end;

function VarianteDelRenderizador(ACliente: TCliente; const AJaula, AFw: string; const ACambios: TArray<TArray<string>>;
  const AUnidades: TArray<string>; const AEtiqueta: string): string;
var
  Errores: string;
begin
  var Nombre := 'DelphiFormRender' + AFw;
  var Fuentes := Repo + '\src\Render';
  var Suya := AJaula + '\variante' + AFw + AEtiqueta;
  var Destino := Suya + '\Render';
  ForceDirectories(Destino + '\Pruebas');
  ForceDirectories(Suya + '\Server');
  for var F in TDirectory.GetFiles(Fuentes) do
    if MatchText(ExtractFileExt(F), ['.pas', '.inc']) or ExtractFileName(F).StartsWith(Nombre + '.') then
      CopiaFichero(F, Destino + '\' + ExtractFileName(F));
  for var M in TRegEx.Matches(Crudo(Fuentes + '\' + Nombre + '.dpr'), 'in ''\.\.\\Server\\([^'']+)''') do
    CopiaFichero(Repo + '\src\Server\' + M.Groups[1].Value, Suya + '\Server\' + M.Groups[1].Value);
  for var C in ACambios do
  begin
    var R := ACliente.Call('delphi_edit', ['path', Destino + '\' + C[0], 'old', C[1], 'new', C[2]]);
    Exige(not Fallo(R), 'cambio en ' + C[0] + ': ' + Copy(R, 1, 400));
  end;
  var Dproj := Destino + '\' + Nombre + '.dproj';
  for var U in AUnidades do
  begin
    CopiaFichero(Fuentes + '\Pruebas\' + U, Destino + '\Pruebas\' + U);
    var R := ACliente.Call('delphi_config', ['command', 'add-unit', 'project', Dproj, 'path', Destino + '\Pruebas\' + U]);
    Exige(not Fallo(R), 'add-unit ' + U + ': ' + Copy(R, 1, 400));
  end;
  Exige(Construye(ACliente, Dproj, Errores, 'Win32', 'Release'), 'build de la variante: ' + Errores);
  Result := Destino + '\Win32\Release\' + Nombre + '.exe';
  Exige(TFile.Exists(Result), 'sin el exe de la variante: ' + Result);
end;

function LlamaSinSesion(ACliente: TCliente; const ATool: string; AArgs: TJSONObject): string;
const
  ID_SUYO = 888;
begin
  var Cli := ACliente as THttp;
  Result := RespuestaFingida;
  if Result <> '' then
  begin
    AArgs.Free;
    Exit;
  end;
  for var M in MensajesDe(PostSuelto(Cli.Url, EnJson(Obj(['jsonrpc', '2.0', 'id', ID_SUYO, 'method', 'tools/call', 'params',
    Obj(['name', ATool, 'arguments', AArgs])])), Cli.Token).Cuerpo) do
    if TJson.De(M)['id'].Num = ID_SUYO then
      Exit(TextoDe(TJson.De(M)));
end;

function PostSuelto(const AUrl, ACuerpo, AToken, ASesion, AAcepta: string; APlazo: Integer;
  const ACabeceras: TArray<string>): TRespuestaHttp;
begin
  var Suyas: TNetHeaders := [TNetHeader.Create('Content-Type', 'application/json'), TNetHeader.Create('Accept', AAcepta)];
  if AToken <> '' then
    Suyas := Suyas + [TNetHeader.Create('Authorization', 'Bearer ' + AToken)];
  if ASesion <> '' then
    Suyas := Suyas + [TNetHeader.Create('Mcp-Session-Id', ASesion)];
  for var C in ACabeceras do
  begin
    var Nombre := C.Substring(0, C.IndexOf(':'));
    var I := 0;
    while (I < Length(Suyas)) and not SameText(Suyas[I].Name, Nombre) do
      Inc(I);
    if I = Length(Suyas) then
      SetLength(Suyas, I + 1); // y una que ya va, se cambia
    Suyas[I] := TNetHeader.Create(Nombre, C.Substring(C.IndexOf(':') + 1).Trim);
  end;
  var Cliente := THTTPClient.Create;
  var Cuerpo := TStringStream.Create(ACuerpo, TEncoding.UTF8);
  try
    Cliente.ResponseTimeout := APlazo * 1000;
    var R := Cliente.Post(AUrl, Cuerpo, nil, Suyas);
    Result.Codigo := R.StatusCode;
    Result.Cuerpo := R.ContentAsString(TEncoding.UTF8);
    Result.Cabeceras := '';
    for var H in R.Headers do
      Result.Cabeceras := Result.Cabeceras + H.Name + ': ' + H.Value + #10;
  finally
    Cuerpo.Free;
    Cliente.Free;
  end;
end;

function HostTestnetNuevo: string;
begin
  // la misma libreta que las baterias en Python: un fichero por direccion, de un dia
  var Libreta := TPath.Combine(TPath.GetTempPath, 'delphi-mcp-testnet-reservado');
  ForceDirectories(Libreta);
  for var F in TDirectory.GetFiles(Libreta) do
    if TFile.GetLastWriteTime(F) < Now - 1 then
      DeleteFile(PChar(F));
  for var Red in ['198.51.100.', '203.0.113.', '192.0.2.'] do
    for var N := 1 to 254 do
    begin
      Result := Red + IntToStr(N);
      if (Result = '198.51.100.7') or (Result = '203.0.113.211') then
        Continue;
      var Hoja := CreateFile(PChar(Libreta + '\' + Result), GENERIC_WRITE, 0, nil, CREATE_NEW, FILE_ATTRIBUTE_NORMAL, 0);
      if Hoja = INVALID_HANDLE_VALUE then
        Continue;
      CloseHandle(Hoja);
      Exit;
    end;
  raise EBateria.Create('TEST-NET agotado: no se reutiliza una direccion que Windows ya recuerda');
end;

function RedDurante(const AHost: string; AHace: TProc): TArray<string>;
var
  Vistas: TArray<string>;
  Averia: string;
  Fin: Boolean;
begin
  Fin := False;
  var Hilo := TThread.CreateAnonymousThread(
    procedure
    begin
      try
        repeat
          var Ultima := Fin; // una mirada mas despues de acabar
          var S := Ejecuta(['netstat', '-n', '-p', 'TCP']);
          Exige(S.Codigo = 0, 'netstat: ' + S.Texto);
          for var L in Lineas(S.Texto) do
            if L.Contains(' ' + AHost + ':') then
              Pon(Vistas, TRegEx.Replace(L.Trim, '\s+', ' '));
          if Ultima then
            Break;
        until False;
      except
        on E: Exception do
          Averia := E.Message;
      end;
    end);
  Hilo.FreeOnTerminate := False;
  Hilo.Start;
  try
    AHace();
  finally
    Fin := True;
    Hilo.WaitFor;
    Hilo.Free;
  end;
  Exige(Averia = '', 'no se pudo mirar la tabla TCP: ' + Averia);
  Result := Ordena(Vistas);
end;

function AjustesFabricados(const ADpr, AAppdata: string): string;
begin
  Result := '';
  var Carpeta := IfThen(AAppdata = '', CacheDelServidor, AAppdata) + '\DelphiLspMcp\configs';
  if TDirectory.Exists(Carpeta) then
    for var F in TDirectory.GetFiles(Carpeta) do
    begin
      var De := TJson.De(SinMarca(TextoUtf8(F)))['settings']['project'].Txt;
      if De.StartsWith('file:') then
        De := TNetEncoding.URL.Decode(TRegEx.Replace(De, '^file:/*', ''), []).Replace('/', '\');
      if (De <> '') and SameText(Larga(RutaReal(De)), Larga(ADpr)) then
        Exit(F);
    end;
end;

function PaclientDelIdeSinDestino(const ADproj, AMotivo: string): Boolean;
const
  PUERTO = 64211; // al que va con un perfil que no encuentra
var
  A: TSockAddrIn;
begin
  FillChar(A, SizeOf(A), 0);
  A.sin_family := AF_INET;
  A.sin_addr.S_addr := htonl(INADDR_LOOPBACK);
  A.sin_port := htons(PUERTO);
  var S := socket(AF_INET, SOCK_STREAM, 0);
  Exige(S <> INVALID_SOCKET, 'no se pudo mirar si alguien escucha en ' + PUERTO.ToString); // sin mirar no se permite
  Result := connect(S, TSockAddr(A), SizeOf(A)) <> 0;
  closesocket(S);
  if Result then
    PermiteDeploy(ADproj)
  else
    Check(Format('W26 nada escucha en 127.0.0.1:%d, donde iria el paclient del IDE de %s (%s)', [PUERTO,
      ExtractFileName(ADproj), AMotivo]), False, 'un PAServer en esta maquina: la bateria no despliega alli');
end;

procedure RecogeHuellas;
begin
  // solo las que no estaban, y si siguen vacias (RemoveDir no quita otra cosa); un enlace, tampoco
  for var H in Huellas do
    if not EsEnlace(H) then
      RemoveDir(PChar(H));
end;

function NoCompila(const ADproj: string): string;
begin
  Result := 'NoCompilaEnLaBateria';
  EscribeCrudo(ChangeFileExt(ADproj, '.dpr'), 'program ' + ChangeFileExt(ExtractFileName(ADproj), '') +
    ';'#13#10#13#10'{$APPTYPE CONSOLE}'#13#10#13#10'begin'#13#10'  ' + Result + ';'#13#10'end.'#13#10);
end;

initialization

finalization
  RecogeHuellas;

end.
