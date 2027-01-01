unit Bat.Arnes;

{ El arnes de las baterias en Delphi: la parte de tests\python\mcp_cliente.py que usan las cuatro de la medida. Los mensajes se
  nombran por la constante del propio servidor (Lsp.Texts): una que no existe no compila. }

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.JSON, System.Generics.Collections;

type
  EBateria = class(Exception);

  { Lo que se le puede pedir a un servidor, vaya por stdio o por HTTP. }
  TCliente = class abstract
  strict protected
    FRid: Integer;
    FPlazo: Integer;
    FInicio: string;
    FStubLog: string;
    procedure Saluda(const ANombre, AProtocolo: string);
    { La respuesta entera (JSON-RPC) a esa peticion, o nil si no llega. AParams pasa a ser suyo. }
    function Pide(const AMetodo: string; AParams: TJSONObject; APlazo: Integer): TJSONObject; virtual; abstract;
    function Peticion(AId: Integer; const AMetodo: string; AParams: TJSONObject): string;
    { AProtocolo, el que dice hablar el cliente; '', PROTOCOLO. }
    function Presentacion(const ANombre: string; const AProtocolo: string = ''): TJSONObject;
  public
    { El texto de la tool. Si la nego porque la tabla del disenador se esta generando, otra vez. APlazo en segundos. }
    function Call(const ATool: string; const AArgs: array of const; APlazo: Integer = 0): string; overload;
    function Call(const ATool: string; AArgs: TJSONObject; APlazo: Integer = 0): string; overload; // AArgs pasa a ser suyo
    { Una peticion cualquiera del protocolo (tools/list): su respuesta ENTERA, en JSON; '' si no llega. }
    function Entera(const AMetodo: string; AParams: TJSONObject = nil; APlazo: Integer = 0): string;
    { La MISMA sesion, que vuelve a presentarse con otro nombre. }
    procedure DiceSer(const ANombre: string);
    { Lo que contesto al initialize, ENTERO, en JSON; '' si no llego. }
    property Inicio: string read FInicio;
    { Con un paclient de mentira, el registro de lo que se le pide de verdad (su MCP_STUB_LOG); '', sin el. }
    property StubLog: string read FStubLog;
  end;

  { Un servidor en modo terminal stdio, como lo lanza un cliente local. }
  TStdio = class(TCliente)
  strict private
    FProceso: THandle;
    FPid: Integer;
    FTid: DWORD;
    FEntrada, FSalida: THandle;
    FLineas: TThreadedQueue<string>;
    FHilo: TThread;
    FCallado: Boolean; // ya no dira nada mas: ha salido, o le han matado
    procedure Manda(const ATexto: string);
    procedure Lee;
  strict protected
    function Pide(const AMetodo: string; AParams: TJSONObject; APlazo: Integer): TJSONObject; override;
  public
    { AEntorno, 'CLAVE=valor' (vacio, sin ella) y lo de su linea de ordenes ('--readonly'). ACarpeta, donde corre; '', donde
      corra la bateria. AErrores, el fichero donde queda lo que escribe por su salida de errores: entero, cuando ha cerrado. }
    constructor Create(const AExe: string; const AEntorno: array of string; const ANombre: string; APlazo: Integer = 120;
      const ACarpeta: string = ''; const AProtocolo: string = ''; const AErrores: string = '');
    destructor Destroy; override; // fin de stdin: el cliente se fue, y el servidor sale limpio
    { Una peticion ya escrita, tal cual, y su respuesta entera. }
    function Cruda(const ALinea: string; AId: Integer; APlazo: Integer = 60): string;
    { Una linea que no espera nada (un aviso, o una peticion cuya respuesta se recoge despues); y la respuesta de ese id, con los avisos
      (progress) que llegan antes, por su orden. }
    procedure Di(const ALinea: string);
    function Espera(AId, APlazo: Integer; out AAvisos: TArray<string>): string;
    { Los ids de todo lo que va contestando, por su orden, hasta el de esa (o hasta que se acabe el plazo). }
    function HastaLa(AId, APlazo: Integer): TArray<string>;
    property Pid: Integer read FPid;
  end;

  { Un servidor HTTP lanzado por la bateria: se PARA con CTRL_BREAK, no se mata (deja sus atomos globales). }
  TServidorHttp = class
  strict private
    FProceso: THandle;
    FPid, FTid: DWORD;
  public
    { ADelIni: el puerto lo dice su settings.ini, y APuerto es el que se espera; si no, va en su linea de ordenes. ASalida, el
      fichero donde queda lo que escribe en su consola. ACarpeta, donde corre; '', donde corra la bateria. }
    constructor Create(const AExe: string; APuerto: Integer; const AEntorno: array of string; ADelIni: Boolean = False;
      const ASalida: string = ''; const ACarpeta: string = '');
    destructor Destroy; override;
    function Vivo: Boolean;
    property Pid: DWORD read FPid;
  end;

  { Un programa con el que se habla linea a linea por sus tuberias (el ayudante con --serve). Al soltarlo se mata si sigue. }
  TCharla = class
  strict private
    FProceso: THandle;
    FPid, FTid: DWORD;
    FEntrada, FSalida: THandle;
    FResto: TBytes;
  public
    constructor Create(const AOrden: string; const ACarpeta: string = '');
    destructor Destroy; override;
    { En UTF-8 y tal cual; si ya no escucha, EOSError. }
    procedure Di(const ATexto: string);
    { La siguiente, sin su salto. False si ha salido y no queda ninguna. }
    function Linea(out ALinea: string; APlazo: Integer = 120): Boolean;
    procedure Calla; // cierra su entrada
    { Con que codigo sale; -1 si no sale en ese plazo. }
    function Espera(APlazo: Integer): Integer;
  end;

  THttp = class(TCliente)
  strict private
    FUrl, FToken, FSesion: string;
    function Post(const ACuerpo: string; APlazo: Integer; out AEstado: Integer): string;
  strict protected
    function Pide(const AMetodo: string; AParams: TJSONObject; APlazo: Integer): TJSONObject; override;
  public
    constructor Create(APuerto: Integer; const AToken, ANombre: string; APlazo: Integer = 120);
    property Sesion: string read FSesion;
    property Url: string read FUrl;
    property Token: string read FToken;
    { Otro cliente del mismo servidor, con el mismo token y ese nombre ('' tambien vale: una sesion que no dice quien es). }
    function ComoOtro(const ANombre: string): THttp;
  end;

const
  PLAZO_PARADA = 15; // segundos: el servidor que no se va al pedirselo, se mata

var
  { Con que codigo ha salido el ultimo servidor que se ha parado; -1, no se fue solo. }
  UltimaParada: Integer;

type
  { La respuesta JSON de una tool, o un trozo suyo: J['files[0].hits'].Lista. Lo que no esta vale vacio (Hay lo dice), y nadie
    la libera: se va con el ultimo que la mira. }
  TJson = record
  strict private
    FDuena: IInterface;
    FValor: TJSONValue;
    function Trozo(const ARuta: string): TJson;
  public
    { La respuesta como JSON, y si no lo es, vacio; Cargado corta la bateria: sobre una respuesta rota, 'no trae X' es verdad. }
    class function De(const ATexto: string): TJson; static;
    class function Cargado(const ATexto: string): TJson; static;
    function Hay: Boolean;
    { De que clase es: un texto, un numero entero, una lista o un objeto. }
    function EsTexto: Boolean;
    function EsEntero: Boolean;
    function EsLista: Boolean;
    function EsObjeto: Boolean;
    { Una copia suelta, para meterla en otro JSON; lo que no esta, null. }
    function Copia: TJSONValue;
    { Lo que hay detras de cada nombre de un objeto, en orden. }
    function Valores: TArray<TJson>;
    { Si dice algo: ni falta, ni false, ni 0, ni vacio. Hay solo mira que este: un false y una lista vacia estan. }
    function Algo: Boolean;
    function Txt: string;
    function Num(ASiNoEsta: Integer = -1): Integer;
    function Si: Boolean;
    { Dice que NO: esta, y es un false. Un 'not Si' tambien da por bueno que falte. }
    function No: Boolean;
    { Una lista que esta, y sin nada: la que falta tambien da Lista = nil. }
    function Vacia: Boolean;
    { Lo mismo que Campo, pero si no esta la bateria se corta: para lo que TIENE que venir. }
    function Debe(const ARuta: string): TJson;
    { Lo trae: un elemento de una lista, una clave de un objeto, o un trozo de un texto. }
    function Trae(const AQue: string): Boolean;
    function Lista: TArray<TJson>;
    function Textos: TArray<string>; // los de una lista, o las claves de un objeto
    { Bajando por listas: ['confirmed', 'files', 'name'] es el name de cada fichero de cada confirmed. }
    function TextosDe(const ACampos: TArray<string>): TArray<string>;
    { Lo mismo, los trozos y no su texto: ['confirmed', 'files'] es cada fichero de cada confirmed. }
    function Hondo(const ACampos: TArray<string>): TArray<TJson>;
    property Campo[const ARuta: string]: TJson read Trozo; default;
  end;

  { Una pregunta de muchas: con el cliente de su hilo, la numero I. }
  TPregunta = reference to function(ACliente: TCliente; I: Integer): string;

  TBateria = reference to procedure;
  TFichaDeBateria = record
    Nombre, Titulo: string;
    Hace: TBateria;
    JuzgaFuentes: Boolean;
  end;

{ Cada unidad de bateria se apunta en su initialization: anadir una es anadir su unidad al proyecto. AJuzgaFuentes: lo que mide
  son los fuentes del servidor; en una maquina sin el repo no mide, y lo dice. }
procedure Apunta(const ANombre, ATitulo: string; AHace: TBateria; AJuzgaFuentes: Boolean = False);
{ Los nombres de las que dice AFiltros (el nombre o un trozo; con un menos delante, las que no); sin filtros, todas. }
function Elegidas(const AFiltros: TArray<string>): TArray<string>;
{ Corre ESA en este proceso. Devuelve cuantas salieron rojas: 0 o 1. }
function CorreAqui(const ANombre: string): Integer;
procedure DiceLasQueHay;

{ Una pregunta sobre muchas cosas a la vez, por HTTP: un cliente y una sesion por hilo, y las respuestas en su orden. Una que
  revienta vuelve como 'EXCEPCION ...' en su sitio, no tumba las demas. Los hilos, el doble de nucleos, hasta 8. }
function EnParalelo(ACuantas, APuerto: Integer; const AToken: string; APregunta: TPregunta; APlazo: Integer = 120): TArray<string>;
{ delphi_designer info o prop, repetido mientras diga que la tabla del disenador se esta generando (en segundo plano, la primera
  vez) y no traiga AQuiere. }
function EsperaInfo(ACliente: TCliente; const AArgs: array of const; const AQuiere: string; ATope: Integer = 240): string;

procedure Check(const ANombre: string; AOk: Boolean; const ADetalle: string = '');
procedure NoMide(const AMotivo: string);
{ Lo que la bateria necesita para poder medir: sin ello, se corta. }
procedure Exige(AOk: Boolean; const AMotivo: string);
{ Un trozo de una bateria: si revienta, falla el solo y se sigue con el siguiente. }
procedure Tramo(const ANombre: string; AHace: TProc);

const
  { Los programas que van junto al servidor. }
  RENDERIZADORES: TArray<string> = ['DelphiFormRenderVcl.exe', 'DelphiFormRenderFmx.exe'];
  { Donde trabajan las baterias que piden la red, u otro disco: una carpeta que se da en el entorno, o en la linea de orden (--red y --disco: PAServer
    no pasa entorno). }
  VARIABLE_DE_RED = 'DELPHI_MCP_TEST_NETDIR';
  VARIABLE_DE_DISCO = 'DELPHI_MCP_TEST_DISKDIR';
  { El cliente que no dice su nombre: el servidor lo toma por el operador. }
  SIN_NOMBRE = #0;
  SIN_SALUDO = #1; // ni se presenta ni abre sesion: quien habla el protocolo moderno
  { La version del protocolo que dice hablar el cliente. }
  PROTOCOLO = '2025-06-18';
  CONVERSOR = 'DelphiStyleConvert.exe';

var
  { El servidor que se prueba. }
  ExeBajoPrueba: string;

{ Su version ('1.40.0'), y si es la de estas baterias: sus mensajes van compilados aqui dentro. }
function VersionBajoPrueba: string;
function EsDeEstaVersion: Boolean;

{ El repositorio que se mide: el de esta carpeta, o el que diga BATERIAS_REPO (otro arbol de trabajo). }
function Repo: string;
{ Si ahi esta el arbol del servidor: donde corra este programa puede no haberlo. }
function HayFuentes: Boolean;
{ Lo mismo, para la bateria que solo lo quiere para una parte: si no esta dice QUE no se mide, y es True. }
function SinFuentes(const AQue: string): Boolean;
{ Una ruta para las funciones de Windows: con su prefijo si es tan larga que sin el no la abren. }
function ParaWindows(const ARuta: string): string;
function Carpeta(const ANombre: string): string;
{ La de todas: %TEMP%\delphi-mcp-tests. }
function RaizDeLasBaterias: string;
{ '' si las baterias pueden borrar esa ruta; si no, por que no. Solo lo de DENTRO de su carpeta del temporal
  (delphi-mcp-tests), y sin cruzar un enlace para llegar. Solo mira: no toca nada. }
function PorQueNoSeBorra(const ARuta: string): string;
{ La carpeta que se da a las baterias en esa variable, creada si falta (borrarla entera entre dos pasadas no apaga lo que se mide
  en ella); '' sin variable, o si no se puede crear. }
function CarpetaDada(const AVariable: string): string;
{ Una carpeta de esta bateria en la unidad de red que se da con DELPHI_MCP_TEST_NETDIR (una carpeta de una unidad conectada), recien creada; '' sin ella.
  Es lo unico de fuera del temporal que Borra quita: lo que ESTE proceso ha creado aqui, y nada mas. Al acabar la bateria se quita sola. }
function CarpetaDeRed(const ANombre: string): string;
{ EL borrado de las baterias, de un fichero o de un arbol. Pregunta antes a PorQueNoSeBorra, y si no se puede, se corta. }
procedure Borra(const ARuta: string);
{ La carpeta de una bateria que acaba: se borra. Con algun rojo, no: pasa a llamarse roja_<nombre>, con el log de su servidor dentro
  -lo que contesto entero-, y se dice donde queda. La de la pasada anterior se quita. }
procedure BorraOAparta(const ARuta: string; ARoja: Boolean = False);
const
  APARTADA = 'roja_'; // delante del nombre de su carpeta
{ Si un proceso esta usando ahora esa carpeta de las baterias (d_<nombre>): la bateria que la tiene, viva. }
function EstaEnUso(const ANombre: string): Boolean;
{ La credencial de las bases de prueba no se queda en la carpeta de una que sale roja o que se corta: el json de conexiones que la bateria puso
  junto a su servidor, si lo puso. }
procedure SinCredenciales(const ACarpeta: string);
{ El LOCALAPPDATA de los servidores de prueba (sus tablas del disenador, lo del motor): es de TODAS las baterias. }
function CacheDelServidor: string;
{ El entorno de un programa de la bateria: el de esta maquina sin las DELPHI_MCP_*, y encima ese. }
function BloqueDeEntorno(const AExtra: array of string): string;
function CopiaExe(const ADestino: string; const AAyudantes: array of string): string;
procedure Escribe(const AFichero: string; const ABytes: TBytes); overload;
procedure Escribe(const AFichero, ATexto: string; AEnc: TEncoding = nil); overload;
function Ansi: TEncoding;
{ Mata ese proceso y recoge los atomos globales que su RTL deja en la tabla de la sesion: con 16384 llena, en esta maquina no
  nacia un proceso mas (18-oct-2026). ATid, su hilo principal. }
procedure MataYRecoge(AProceso: THandle; APid, ATid: DWORD);
{ La de kernel32: Winapi.Windows no la declara. }
function OpenThread(AQue: DWORD; AHereda: BOOL; ATid: DWORD): THandle; stdcall; external kernel32;
{ Cuantos trabajos se le han subido al paclient de mentira (los --put de un .job de su registro). }
function TrabajosDelStub(const ALog: string): Integer;
function PuertoLibre: Integer;
{ Los mensajes de una respuesta HTTP, cada uno en su JSON: el cuerpo entero, o los eventos de un text/event-stream. }
function MensajesDe(const ACrudo: string): TArray<string>;
{ BATERIAS_FINGE: en vez de preguntar, un servidor que no contesta (mudo), que se niega a todo (niega) o que dice que si a todo sin
  decir nada (vacio). Lo que salga verde asi no mide lo que promete, o tiene al lado quien lo mida. '', si se pregunta de verdad. }
const
  SIN_RESPUESTA = '(timeout)';
function RespuestaFingida: string;
const
  SIN_CHECKS = 'SIN CHECKS:'; // la linea de la que dice por que no mide
{ Si esa salida la lleva: una linea que EMPIEZA por ella, no una respuesta que la cite. }
function SinChecksDe(const ASalida: string): Boolean;
{ ---- adb: las baterias tienen el SUYO, en un puerto libre que heredan sus servidores y que no se conecta solo a los aparatos
  emparejados. El de todos (5037) es el del IDE y el de la tablet de quien trabaja aqui: el 27-dic-2026 una bateria lo tomo por
  suyo, lo paro, y la tablet se caia y volvia cada diez segundos. ---- }
function AdbVivo(APuerto: Integer = 0): Boolean; // sin puerto, el de las baterias
procedure AdbPropio;   // al empezar el programa
procedure ParaUnAdb(APuerto: Integer); // el que arranco una bateria en un puerto suyo
procedure ParaElAdb;   // al acabar: el que haya arrancado una bateria no se queda en la maquina
function Junction(const AEnlace, ADestino: string): Boolean;
{ Lo que escribe un programa, por sus dos salidas, y su codigo. APlazo en segundos (0, sin el): al que lo agota se le mata, y es
  una excepcion. }
function Corre(const AOrden, ACarpeta: string; const AEntorno: array of string; out ACodigo: DWORD; APlazo: Integer = 0): string;

{ La respuesta trae ese mensaje, en cualquier sitio / lo que declara el que la abre. }
function Es(const AResp, AConstante: string): Boolean;
{ El mensaje que ABRE la respuesta es ese: su etiqueta es lo primero (en una JSON, lo primero de su "error"). }
function Abre(const AResp, AConstante: string): Boolean;
function Etiqueta(const AConstante: string): string;
{ Una ruta como la escribe el servidor (srvd:\...), en la de esta maquina. }
function RutaReal(const ARuta: string): string;
{ Esta bateria pide un Deploy de ese proyecto que llega al paclient del IDE, y sabe que no va a ninguna maquina. }
procedure PermiteDeploy(const ADproj: string);
{ El Delphi que usa ese servidor, como lo dice su delphi_installs; vacio si no hay ninguno. }
function InstalacionActiva(ACliente: TCliente): TJson;
{ La carpeta del Delphi que usa ese servidor, y lo que su rsvars.bat pone en una variable; '' si no hay. }
function RaizDelIde(ACliente: TCliente): string;
function VariableDeRsvars(ACliente: TCliente; const ANombre: string): string;
{ El texto con una averia puesta, para un mutante. Si AViejo ya no esta, lo dice: un mutante que no cambia nada compara el
  texto consigo mismo y no mide. }
function Estropea(const ATexto, AViejo, ANuevo: string): string;
{ Los trozos FIJOS de un mensaje, lo que queda entre sus huecos de Format: 'a %s b %d c' -> ['a ', ' b ', ' c'], uno mas que
  huecos. El trozo I y, con valores, el tramo que sigue con ellos en sus huecos. Y la regex que casa con el mensaje entero. }
function TrozosDeFormato(const AFormato: string): TArray<string>;
function TrozoDeFormato(const AFormato: string; I: Integer; const AValores: TArray<string> = nil): string;
function PatronDeFormato(const AFormato: string; const AHueco: string = '(.*?)'): string;
{ El resultado de una respuesta, como lo declara el servidor: '' si es buena; NO_ANSWER si no la hay. }
function Resultado(const AResp: string): string;
function Fallo(const AResp: string): Boolean;
function Rechazado(const AResp: string): Boolean;
function Tras(const AResp, AMarca: string): string;
{ Las rutas de los aciertos de un delphi_search. }
function RutasDeAciertos(const AResp: string): TArray<string>;
function IdDeChangeset(const AResp: string): string;

{ ['path', P, 'create', True, 'limit', 20] -> un objeto; y uno de sus valores. }
function Argumentos(const A: array of const): TJSONObject;
function ValorJson(const V: TVarRec): TJSONValue;
function ClaveDe(const V: TVarRec): string; // una de una sola letra llega como caracter

{ Listas como conjuntos: AValor puesto si no estaba; lo de A que no esta en B, sin repetir y en orden; y si son los mismos. }
procedure Pon(var ALista: TArray<string>; const AValor: string);
function Menos(const A, B: TArray<string>): TArray<string>;
function Mismos(const A, B: TArray<string>): Boolean;
{ Y como listas: tambien en el mismo orden y con los mismos repetidos. }
function Iguales(const A, B: TArray<string>): Boolean;
{ Las primeras AMaximo, para el detalle de un check. }
function Junta(const A: TArray<string>; AMaximo: Integer = 12): string;

implementation

uses
  System.IOUtils, System.StrUtils, System.Math, System.SyncObjs, System.Generics.Defaults, System.RegularExpressions, System.Net.HttpClient, System.Net.URLClient, System.Types,
  Winapi.Winsock2, Lsp.Texts, Lsp.AtomosRtl, Bat.Llamadas;

const
  SIN_CONTENIDO = '(no content)';
  ERROR_RPC = 'MCPERROR ';
  NO_ANSWER = 'NO_ANSWER';

var
  Fichas: TList<TFichaDeBateria>;
  { Lanzar es de uno en uno: el extremo de una tuberia que hereda un hijo lo heredaria tambien el que nazca a la vez, y quien la
    lee no veria el final hasta que acabasen los dos. }
  DeUnoEnUno: TObject;
  DeRed: TArray<string>; // las que ha creado CarpetaDeRed en este proceso, en su forma larga
  Mias: TArray<string>;  // las del temporal que ha tomado Carpeta en este proceso
  Bien, Mal: Integer;
  Saltada: string;
  { Las llamadas que no tuvieron respuesta, o que acabaron en un error interno: 'no trae X' las da por buenas. Se dicen al final. }
  Rotas: TArray<string>;

{ ---- la lista y su recuento ---- }

procedure Apunta(const ANombre, ATitulo: string; AHace: TBateria; AJuzgaFuentes: Boolean);
var
  F: TFichaDeBateria;
begin
  F.Nombre := ANombre;
  F.Titulo := ATitulo;
  F.Hace := AHace;
  F.JuzgaFuentes := AJuzgaFuentes;
  Fichas.Add(F);
end;

{ Las que usa el propio programa (Bat.Autocontrol, Bat.Documentos): se corren por su nombre, y no salen en la lista ni en una pasada. }
function EsDeDentro(const ANombre: string): Boolean;
begin
  Result := ANombre.StartsWith('_');
end;

procedure DiceLasQueHay;
begin
  for var F in Fichas do
    if not EsDeDentro(F.Nombre) then
      Writeln(F.Nombre.PadRight(32), F.Titulo);
end;

function Elegida(const ANombre: string; const AFiltros: TArray<string>): Boolean;
begin
  // un filtro con un menos delante las quita; si solo hay de esos, se parte de todas
  var Pide := False;
  Result := False;
  for var X in AFiltros do
    if X.StartsWith('-') then
    begin
      if ANombre.ToLower.Contains(X.Substring(1).ToLower) then
        Exit(False);
    end
    else
    begin
      Pide := True;
      Result := Result or ANombre.ToLower.Contains(X.ToLower);
    end;
  Result := Result or not Pide;
end;

{ Lo que no cabe en la pagina de la salida, escrito \u0425: un '?' no dice que letra era, y dos nombres distintos salian iguales. }
function Escribible(const ATexto: string): string;

  function Cabe(C: Char): Boolean;
  var
    Buf: array[0..7] of AnsiChar;
    Mala: BOOL;
  begin
    var Pagina: Cardinal := TTextRec(Output).CodePage;
    // por su numero: #128, escrito asi, es el euro (U+20AC) y no el caracter 128
    if (Ord(C) < 128) or (Pagina = CP_UTF8) then
      Exit(True);
    Mala := False;
    WideCharToMultiByte(Pagina, WC_NO_BEST_FIT_CHARS, @C, 1, Buf, SizeOf(Buf), nil, @Mala);
    Result := not Mala;
  end;

begin
  Result := '';
  for var C in ATexto do
    if Cabe(C) then
      Result := Result + C
    else
      Result := Result + '\u' + IntToHex(Ord(C), 4).ToLower;
end;

procedure Check(const ANombre: string; AOk: Boolean; const ADetalle: string);
begin
  if AOk then
  begin
    Inc(Bien);
    Writeln('  PASS ', Escribible(ANombre));
  end
  else
  begin
    Inc(Mal);
    Writeln('  FAIL ', Escribible(ANombre), ' | ',
      Escribible(Copy(string.Join(' ', ADetalle.Split([#13, #10], TStringSplitOptions.ExcludeEmpty)), 1, 6000)));
  end;
  Flush(Output); // para verla avanzar, y para que lo hecho no se pierda si el proceso muere
end;

procedure Exige(AOk: Boolean; const AMotivo: string);
begin
  if not AOk then
    raise EBateria.Create('sin esto no se puede medir: ' + AMotivo);
end;

procedure Tramo(const ANombre: string; AHace: TProc);
begin
  try
    AHace();
  except
    on EAbort do
      raise;
    on E: Exception do
      Check(ANombre + ': excepcion a mitad', False, E.ClassName + ': ' + E.Message);
  end;
end;

procedure NoMide(const AMotivo: string);
begin
  Saltada := AMotivo;
  Abort;
end;

function Elegidas(const AFiltros: TArray<string>): TArray<string>;
begin
  Result := nil;
  for var F in Fichas do
    if not EsDeDentro(F.Nombre) and Elegida(F.Nombre, AFiltros) then
      Result := Result + [F.Nombre];
  // un nombre mal escrito entre otros buenos se quedaba callado: la pasada salia verde sin haberla corrido (29-dic-2026)
  for var X in AFiltros do
  begin
    var Alguna := False;
    for var F in Fichas do
      Alguna := Alguna or not EsDeDentro(F.Nombre) and Elegida(F.Nombre, [X.TrimLeft(['-'])]);
    if not Alguna then
      raise EBateria.Create('ninguna bateria lleva eso en el nombre: ' + X);
  end;
end;

function CorreAqui(const ANombre: string): Integer;
begin
  Result := 0;
  var Corridas := 0;
  for var F in Fichas do
    if SameText(F.Nombre, ANombre) then
    begin
      Inc(Corridas);
      Bien := 0;
      Mal := 0;
      Saltada := '';
      Rotas := nil;
      var T0 := GetTickCount64;
      Writeln('---- ', F.Nombre);
      try
        if F.JuzgaFuentes and not HayFuentes then
          NoMide('juzga los fuentes del servidor, y aqui no estan');
        Tramo(F.Titulo, F.Hace);
      except
        on EAbort do
          ;
      end;
      for var R in DeRed do
      begin
        Borra(R);
        if TDirectory.Exists(R) then
          Writeln('NOTA: ', R, ' no se ha podido quitar entera (la red la retiene): se quita a mano');
      end;
      DeRed := nil;
      if Saltada <> '' then
        Writeln(SIN_CHECKS, ' ', Saltada)
      else if Bien + Mal = 0 then
        Check(F.Titulo + ': 0 checks - una bateria que no mide nada no sale verde', False);
      if Rotas <> nil then
        Writeln(Format('NOTA %d llamada(s) sin respuesta o con un error interno: %s', [Length(Rotas), Junta(Rotas, 3)]));
      DiceLasLlamadas;
      Writeln(Format('== %s: %d PASS / %d FAIL == %.1f s', [F.Titulo, Bien, Mal, (GetTickCount64 - T0) / 1000]));
      if Mal > 0 then
        Inc(Result);
    end;
  if Corridas = 0 then
  begin
    Writeln('ninguna bateria se llama asi');
    Result := 1;
  end;
end;

function VersionBajoPrueba: string;
var
  Mayor, Menor, Parche: Cardinal;
begin
  if not GetProductVersion(ExeBajoPrueba, Mayor, Menor, Parche) then
    raise EBateria.Create('no es un servidor: ' + ExeBajoPrueba);
  Result := Format('%d.%d.%d', [Mayor, Menor, Parche]);
end;

function EsDeEstaVersion: Boolean;
begin
  Result := (SERVER_VERSION + '-').StartsWith(VersionBajoPrueba + '-');
end;

{ ---- ficheros ---- }

function Repo: string;
begin
  Result := GetEnvironmentVariable('BATERIAS_REPO');
  if Result = '' then // <repo>\tests\delphi\Win64\Release\Baterias.exe
    Result := TPath.GetFullPath(ExtractFilePath(ParamStr(0)) + '..\..\..\..');
end;

function HayFuentes: Boolean;
begin
  Result := TDirectory.Exists(Repo + '\src\Server');
end;

function SinFuentes(const AQue: string): Boolean;
begin
  Result := not HayFuentes;
  if Result then
    Writeln('NOTA: sin los fuentes del servidor en esta maquina no se mide ' + AQue);
end;

function ParaWindows(const ARuta: string): string;
begin
  Result := ARuta;
  if (Length(ARuta) > 240) and not ARuta.StartsWith('\\?\') then
    Result := '\\?\' + ARuta;
end;

function RaizDeLasBaterias: string;
begin
  Result := TPath.Combine(TPath.GetTempPath, 'delphi-mcp-tests');
end;

{ Un enlace se quita como enlace, nunca lo de detras. }
procedure BorraUna(const ARuta: string);
var
  SR: TSearchRec;
  Atr, Codigo: DWORD;
begin
  Atr := GetFileAttributes(PChar(ParaWindows(ARuta)));
  if Atr = INVALID_FILE_ATTRIBUTES then
    Exit;
  if Atr and FILE_ATTRIBUTE_DIRECTORY = 0 then
  begin
    SetFileAttributes(PChar(ParaWindows(ARuta)), FILE_ATTRIBUTE_NORMAL); // los objetos de un .git son de solo lectura
    Winapi.Windows.DeleteFile(PChar(ParaWindows(ARuta)));
    Exit;
  end;
  if Atr and FILE_ATTRIBUTE_REPARSE_POINT = 0 then
  begin
    var Ve := FindFirst(ParaWindows(ARuta) + '\*', faAnyFile, SR);
    // cerrada por una bateria (Ilegible) que no llego a abrirla: con un servidor viejo se la llevo a otro sitio (30-dic-2026)
    if Ve = ERROR_ACCESS_DENIED then
    begin
      Corre(Format('icacls "%s" /reset', [ARuta]), '', [], Codigo);
      Ve := FindFirst(ParaWindows(ARuta) + '\*', faAnyFile, SR);
    end;
    if Ve = 0 then
    try
      repeat
        if (SR.Name <> '.') and (SR.Name <> '..') then
          BorraUna(ARuta + '\' + SR.Name);
      until FindNext(SR) <> 0;
    finally
      System.SysUtils.FindClose(SR);
    end;
  end;
  RemoveDirectory(PChar(ParaWindows(ARuta)));
end;

{ Sin puntos y en su forma larga: C:\Users\ABCDEF~1 es la misma carpeta que la de verdad. }
function FormaEntera(const ACual: string): string;
var
  Buf: array [0 .. 32767] of Char;
begin
  var Hay := ExcludeTrailingPathDelimiter(TPath.GetFullPath(ACual.Replace('\\?\', '')));
  var Queda := '';
  while (Hay.Length > 3) and (GetFileAttributes(PChar(ParaWindows(Hay))) = INVALID_FILE_ATTRIBUTES) do
  begin
    Queda := '\' + ExtractFileName(Hay) + Queda;
    Hay := ExtractFileDir(Hay);
  end;
  if GetLongPathName(PChar(Hay), Buf, Length(Buf)) > 0 then
    Hay := Buf;
  Result := ExcludeTrailingPathDelimiter(Hay) + Queda;
end;

function CarpetaDada(const AVariable: string): string;
begin
  Result := GetEnvironmentVariable(AVariable).Trim.TrimRight(['\']);
  if (Result <> '') and not ForceDirectories(Result) then
    Result := '';
end;

function CarpetaDeRed(const ANombre: string): string;
begin
  var Neta := CarpetaDada(VARIABLE_DE_RED);
  if Neta = '' then
    Exit('');
  Result := Format('%s\%s_%d', [Neta, ANombre, GetCurrentProcessId]);
  if not CreateDirectory(PChar(Result), nil) then // la que ya esta es de otro: ni se usa ni se quita
    raise EBateria.CreateFmt('no se crea %s: %s', [Result, SysErrorMessage(GetLastError)]);
  DeRed := DeRed + [FormaEntera(Result)];
end;

function PorQueNoSeBorra(const ARuta: string): string;
begin
  if ARuta.Trim = '' then
    Exit('la ruta viene vacia');
  if ExtractFileDrive(ARuta.Replace('\\?\', '')) = '' then
    Exit('no dice en que unidad esta');
  var Casa := FormaEntera(RaizDeLasBaterias);
  var Suya := FormaEntera(ARuta);
  for var R in DeRed do
    if (Suya + '\').ToLower.StartsWith(R.ToLower + '\') then
      Casa := ExtractFileDir(R);
  if not Suya.ToLower.StartsWith(Casa.ToLower + '\') then
    Exit('no esta dentro de ' + Casa);
  // los de por medio, uno a uno: detras de un enlace ya no es su carpeta
  var Encima := ExtractFileDir(Suya);
  while Encima.Length >= Casa.Length do
  begin
    var Atr := GetFileAttributes(PChar(ParaWindows(Encima)));
    if (Atr <> INVALID_FILE_ATTRIBUTES) and (Atr and FILE_ATTRIBUTE_REPARSE_POINT <> 0) then
      Exit('se llega a ella cruzando el enlace ' + Encima);
    Encima := ExtractFileDir(Encima);
  end;
  Result := '';
end;

procedure Borra(const ARuta: string);
begin
  var Pega := PorQueNoSeBorra(ARuta);
  if Pega <> '' then
    raise EBateria.CreateFmt('NO SE BORRA %s: %s', [ARuta, Pega]);
  // unas pasadas: un proceso que acaba de morir suelta sus ficheros un poco despues
  for var I := 1 to 20 do
  begin
    BorraUna(ARuta);
    if GetFileAttributes(PChar(ARuta)) = INVALID_FILE_ATTRIBUTES then
      Exit;
    Sleep(500);
  end;
end;

procedure SinCredenciales(const ACarpeta: string);
begin
  for var Sitio in ['\srv', ''] do
  begin
    var F := ACarpeta + Sitio + '\connections\databases\db-connections.json';
    if TFile.Exists(F) and (PorQueNoSeBorra(F) = '') then
      Borra(F);
  end;
end;

procedure BorraOAparta(const ARuta: string; ARoja: Boolean);
begin
  if (ARoja or (Mal > 0)) and TDirectory.Exists(ARuta) and SameFileName(ExtractFileDir(ARuta), RaizDeLasBaterias) and
    not ExtractFileName(ARuta).StartsWith(APARTADA) then
  begin
    var Guardada := RaizDeLasBaterias + '\' + APARTADA + ExtractFileName(ARuta);
    Borra(Guardada);
    for var I := 1 to 10 do // un proceso que acaba de salir suelta lo suyo un momento despues
      if RenameFile(ARuta, Guardada) then
      begin
        SinCredenciales(Guardada);
        Writeln('NOTA: con un rojo, su carpeta se queda en ', Guardada);
        Exit;
      end
      else
        Sleep(500);
  end;
  Borra(ARuta);
end;

function CerrojoDeCarpeta(const ANombre: string): string;
begin
  // una barra dentro del nombre no le vale a Windows (d_x\y): va la otra
  Result := 'Local\BateriasDelphi-carpeta-' + ANombre.ToLower.Replace('\', '/');
end;

function EstaEnUso(const ANombre: string): Boolean;
begin
  var H := OpenMutex(SYNCHRONIZE, False, PChar(CerrojoDeCarpeta(ANombre)));
  Result := (H <> 0) or (GetLastError <> ERROR_FILE_NOT_FOUND); // uno que no se deja mirar tambien cuenta
  if H <> 0 then
    CloseHandle(H);
end;

{ La misma bateria corriendo dos veces a la vez se borraria la carpeta a si misma, y las dos saldrian rojas sin que se supiera por que (29-dic-2026). El
  nombre dura lo que el proceso. }
procedure EsSoloMia(const ANombre: string);
begin
  TMonitor.Enter(DeUnoEnUno);
  try
    if MatchText(ANombre, Mias) then
      Exit;
    if CreateMutex(nil, False, PChar(CerrojoDeCarpeta(ANombre))) = 0 then
      RaiseLastOSError;
    if GetLastError = ERROR_ALREADY_EXISTS then
      raise EBateria.CreateFmt('otra bateria esta usando la carpeta %s: la misma, dos veces a la vez, no se puede', [ANombre]);
    Mias := Mias + [ANombre];
  finally
    TMonitor.Exit(DeUnoEnUno);
  end;
end;

function Carpeta(const ANombre: string): string;
begin
  EsSoloMia(ANombre);
  Result := TPath.Combine(RaizDeLasBaterias, ANombre);
  Borra(Result);
  if TDirectory.Exists(Result) then
    raise EBateria.CreateFmt('no puedo vaciar %s (algo lo tiene abierto?)', [Result]);
  ForceDirectories(Result);
end;

function CopiaExe(const ADestino: string; const AAyudantes: array of string): string;
begin
  ForceDirectories(ADestino);
  Result := TPath.Combine(ADestino, 'DelphiLspMcp.exe');
  TFile.Copy(ExeBajoPrueba, Result, True);
  for var N in AAyudantes do
  begin
    var Suyo := TPath.Combine(TPath.GetDirectoryName(ExeBajoPrueba), N);
    // un servidor de cuando ese programa no existia corre sin el: asi se ve roja una bateria contra el de antes de su arreglo
    if TFile.Exists(Suyo) or EsDeEstaVersion then
      TFile.Copy(Suyo, TPath.Combine(ADestino, N), True)
    else
      Writeln(Format('NOTA: el servidor es %s y no trae %s', [VersionBajoPrueba, N]));
  end;
end;

procedure Escribe(const AFichero: string; const ABytes: TBytes);
begin
  if not AFichero.StartsWith('\\?\') then
    ForceDirectories(TPath.GetDirectoryName(AFichero));
  var S := TFileStream.Create(ParaWindows(AFichero), fmCreate);
  try
    S.WriteBuffer(ABytes, Length(ABytes));
  finally
    S.Free;
  end;
end;

procedure Escribe(const AFichero, ATexto: string; AEnc: TEncoding);
begin
  if AEnc = nil then
    AEnc := TEncoding.UTF8;
  Escribe(AFichero, AEnc.GetBytes(ATexto));
end;

function Ansi: TEncoding;
begin
  Result := TEncoding.ANSI;
end;

{ ---- procesos ---- }

{ Lo que va en la linea de ordenes, y no en el entorno: '--readonly', '-readonly', '/readonly'. }
function EsDeLaOrden(const AQue: string): Boolean;
begin
  Result := AQue.StartsWith('-') or AQue.StartsWith('/');
end;

{ El entorno de un servidor de prueba: el de esta maquina SIN las DELPHI_MCP_* de quien lanza la bateria, con la cache
  de las baterias (no la de produccion), mas lo que la bateria ponga. }
function CacheDelServidor: string;
begin
  Result := TPath.Combine(RaizDeLasBaterias, '_cache_servidor');
end;

function BloqueDeEntorno(const AExtra: array of string): string;
var
  P: PChar;
  L: TStringList;
begin
  L := TStringList.Create;
  try
    P := GetEnvironmentStrings;
    var Q := P;
    while Q^ <> #0 do
    begin
      if not StartsText('DELPHI_MCP_', Q) and not StartsText('NoDefaultCurrentDirectoryInExePath=', Q) then
        L.Add(Q);
      Inc(Q, StrLen(Q) + 1);
    end;
    FreeEnvironmentStrings(P);
    L.Values['LOCALAPPDATA'] := CacheDelServidor;
    ForceDirectories(L.Values['LOCALAPPDATA']);
    for var S in AExtra do
      if not EsDeLaOrden(S) then
        L.Values[S.Split(['='])[0]] := S.Substring(S.IndexOf('=') + 1);
    Result := string.Join(#0, L.ToStringArray) + #0#0;
  finally
    L.Free;
  end;
end;

{ Lo del entorno que va en la linea de ordenes. }
function EnLaOrden(const AEntorno: array of string): string;
begin
  Result := '';
  for var S in AEntorno do
    if EsDeLaOrden(S) then
      Result := Result + ' ' + S;
end;

procedure Arranca(const AOrden, ACarpeta: string; const AEntorno: array of string; AFlags: DWORD;
  AEntrada, ASalida, AErrores: THandle; out AInfo: TProcessInformation);
var
  SI: TStartupInfo;
  Orden, Entorno: string;
  Dir: PChar;
begin
  FillChar(SI, SizeOf(SI), 0);
  SI.cb := SizeOf(SI);
  SI.dwFlags := STARTF_USESTDHANDLES;
  SI.hStdInput := AEntrada;
  SI.hStdOutput := ASalida;
  SI.hStdError := AErrores;
  Orden := AOrden;
  UniqueString(Orden);
  Entorno := BloqueDeEntorno(AEntorno);
  Dir := nil;
  if ACarpeta <> '' then
    Dir := PChar(ACarpeta);
  if not CreateProcess(nil, PChar(Orden), nil, nil, True, AFlags or CREATE_UNICODE_ENVIRONMENT, PChar(Entorno), Dir, SI, AInfo) then
    RaiseLastOSError;
  CloseHandle(AInfo.hThread);
end;

{ Una tuberia en la que solo hereda el hijo su extremo. }
procedure Tuberia(out ALee, AEscribe: THandle; AHijoLee: Boolean);
var
  SA: TSecurityAttributes;
begin
  SA.nLength := SizeOf(SA);
  SA.lpSecurityDescriptor := nil;
  SA.bInheritHandle := True;
  Win32Check(CreatePipe(ALee, AEscribe, @SA, 1 shl 20));
  if AHijoLee then
    SetHandleInformation(AEscribe, HANDLE_FLAG_INHERIT, 0)
  else
    SetHandleInformation(ALee, HANDLE_FLAG_INHERIT, 0);
end;

function TrabajosDelStub(const ALog: string): Integer;
begin
  Result := 0;
  if (ALog <> '') and TFile.Exists(ALog) then
    for var L in TFile.ReadAllLines(ALog, TEncoding.UTF8) do
      if L.Contains('--put=') and L.Contains('.job') then
        Inc(Result);
end;

procedure MataYRecoge(AProceso: THandle; APid, ATid: DWORD);
begin
  // y a que muera su hilo principal: el proceso se senala antes, el hilo contesta unos ms que sigue, y la limpieza lo toma por
  // vivo y no borra nada (medido el 30-dic-2026: a los 15 ms, los cuatro)
  var Hilo := OpenThread(SYNCHRONIZE, False, ATid);
  TerminateProcess(AProceso, 1);
  WaitForSingleObject(AProceso, 10000);
  if Hilo <> 0 then
  begin
    WaitForSingleObject(Hilo, 10000);
    CloseHandle(Hilo);
  end;
  BorraAtomosDeProceso(APid, ATid);
end;

function LeeTodo(ALee: THandle): TBytes;
var
  Trozo: array[0..65535] of Byte;
  N: DWORD;
begin
  Result := nil;
  while ReadFile(ALee, Trozo, SizeOf(Trozo), N, nil) and (N > 0) do
  begin
    var Antes := Length(Result);
    SetLength(Result, Antes + Integer(N));
    Move(Trozo, Result[Antes], N);
  end;
end;

function Corre(const AOrden, ACarpeta: string; const AEntorno: array of string; out ACodigo: DWORD; APlazo: Integer): string;
var
  Lee, Sale: THandle;
  PI: TProcessInformation;
  Guardia: TThread;
  Agotado: Boolean;
begin
  TMonitor.Enter(DeUnoEnUno);
  try
    Tuberia(Lee, Sale, False);
    try
      Arranca(AOrden, ACarpeta, AEntorno, 0, INVALID_HANDLE_VALUE, Sale, Sale, PI);
    finally
      CloseHandle(Sale);
    end;
  finally
    TMonitor.Exit(DeUnoEnUno);
  end;
  Agotado := False;
  Guardia := nil;
  if APlazo > 0 then
  begin
    Guardia := TThread.CreateAnonymousThread(
      procedure
      begin
        if WaitForSingleObject(PI.hProcess, APlazo * 1000) = WAIT_TIMEOUT then
        begin
          Agotado := True;
          MataYRecoge(PI.hProcess, PI.dwProcessId, PI.dwThreadId);
        end;
      end);
    Guardia.FreeOnTerminate := False;
    Guardia.Start;
  end;
  var Bytes := LeeTodo(Lee);
  CloseHandle(Lee);
  WaitForSingleObject(PI.hProcess, INFINITE);
  if Guardia <> nil then
  begin
    Guardia.WaitFor;
    Guardia.Free;
  end;
  GetExitCodeProcess(PI.hProcess, ACodigo);
  CloseHandle(PI.hProcess);
  if Agotado then
    raise EBateria.CreateFmt('no acaba en %d s: %s', [APlazo, AOrden]);
  try
    Result := TEncoding.UTF8.GetString(Bytes);
  except
    on EEncodingError do // mklink y otros escriben en la pagina de la consola
    begin
      var Consola := TEncoding.GetEncoding(GetOEMCP);
      try
        Result := Consola.GetString(Bytes);
      finally
        Consola.Free;
      end;
    end;
  end;
end;

function Junction(const AEnlace, ADestino: string): Boolean;
var
  C: DWORD;
begin
  Corre(Format('cmd /c mklink /J "%s" "%s"', [AEnlace, ADestino]), '', [], C);
  Result := (C = 0) and TDirectory.Exists(AEnlace);
end;

function PuertoLibre: Integer;
var
  S: TSocket;
  A: TSockAddrIn;
  L: Integer;
begin
  S := socket(AF_INET, SOCK_STREAM, 0);
  FillChar(A, SizeOf(A), 0);
  A.sin_family := AF_INET;
  A.sin_addr.S_addr := htonl(INADDR_LOOPBACK);
  bind(S, TSockAddr(A), SizeOf(A));
  L := SizeOf(A);
  getsockname(S, TSockAddr(A), L);
  Result := ntohs(A.sin_port);
  closesocket(S);
end;

function PuertoOcupado(APuerto: Integer): Boolean;
var
  A: TSockAddrIn;
begin
  // con un bind y no con un connect: a un puerto cerrado de esta maquina, Windows tarda dos segundos en decir que no
  var S := socket(AF_INET, SOCK_STREAM, 0);
  FillChar(A, SizeOf(A), 0);
  A.sin_family := AF_INET;
  A.sin_addr.S_addr := htonl(INADDR_LOOPBACK);
  A.sin_port := htons(APuerto);
  Result := bind(S, TSockAddr(A), SizeOf(A)) <> 0;
  closesocket(S);
end;

const
  PUERTO_ADB = 'ANDROID_ADB_SERVER_PORT';

var
  ElAdbEsMio: Boolean = False;

function AdbVivo(APuerto: Integer): Boolean;
begin
  Result := PuertoOcupado(if APuerto > 0 then APuerto else StrToInt(GetEnvironmentVariable(PUERTO_ADB)));
end;

procedure AdbPropio;
begin
  if GetEnvironmentVariable(PUERTO_ADB) <> '' then
    Exit; // el de quien me lanzo, que lo parara
  SetEnvironmentVariable(PUERTO_ADB, PChar(PuertoLibre.ToString));
  SetEnvironmentVariable('ADB_MDNS_AUTO_CONNECT', '0');
  ElAdbEsMio := True;
end;

procedure ParaUnAdb(APuerto: Integer);
var
  A: TSockAddrIn;
  Dice: array[0..3] of AnsiChar;
begin
  // con su propio protocolo: ni se busca el adb.exe ni se mata por nombre
  var Adios: AnsiString := '0009host:kill';
  var S := socket(AF_INET, SOCK_STREAM, 0);
  FillChar(A, SizeOf(A), 0);
  A.sin_family := AF_INET;
  A.sin_addr.S_addr := htonl(INADDR_LOOPBACK);
  A.sin_port := htons(APuerto);
  if connect(S, TSockAddr(A), SizeOf(A)) = 0 then
  begin
    send(S, Adios[1], Length(Adios), 0);
    recv(S, Dice, SizeOf(Dice), 0);
  end;
  closesocket(S);
  var T0 := GetTickCount64;
  while AdbVivo(APuerto) and (GetTickCount64 - T0 < 5000) do
    Sleep(250);
  if AdbVivo(APuerto) then
    Writeln('NOTA: el adb de las baterias sigue vivo en el puerto ', APuerto);
end;

procedure ParaElAdb;
begin
  if ElAdbEsMio and AdbVivo then
    ParaUnAdb(StrToInt(GetEnvironmentVariable(PUERTO_ADB)));
end;

{ ---- lo que dice una respuesta ---- }

function Estropea(const ATexto, AViejo, ANuevo: string): string;
begin
  Result := ATexto.Replace(AViejo, ANuevo);
  if Result = ATexto then
    raise EBateria.Create('un mutante que no cambia nada: ya no esta ' + AViejo);
end;

function Etiqueta(const AConstante: string): string;
begin
  var M := TRegEx.Match(AConstante, MSG_TAG_REGEX);
  if not M.Success then
    raise EBateria.Create('no es un mensaje con su etiqueta: ' + AConstante);
  Result := M.Groups[1].Value;
end;

function Es(const AResp, AConstante: string): Boolean;
begin
  Result := AResp.Contains('[' + Etiqueta(AConstante) + ']') or AResp.Contains('[' + Etiqueta(AConstante) + ' ');
end;

{ LA gramatica de un hueco de Format (System.SysUtils): '%' [indice ':'] ['-'] [ancho] ['.' precision] tipo, y '%%' es un '%'
  suelto. El RTL no la ensena: es propia, y es UNA. }
function TrozosDeFormato(const AFormato: string): TArray<string>;
const
  HUECO = '%(?:%|(?:(?:\d+|\*):)?-?(?:\d+|\*)?(?:\.(?:\d+|\*))?[dDuUeEfFgGnNmMpPsSxX])';
begin
  Result := nil;
  var Actual := '';
  var Desde := 1;
  for var M in TRegEx.Matches(AFormato, HUECO) do
  begin
    Actual := Actual + Copy(AFormato, Desde, M.Index - Desde);
    Desde := M.Index + M.Length;
    if M.Value = '%%' then
      Actual := Actual + '%'
    else
    begin
      Result := Result + [Actual];
      Actual := '';
    end;
  end;
  Result := Result + [Actual + Copy(AFormato, Desde)];
end;

function TrozoDeFormato(const AFormato: string; I: Integer; const AValores: TArray<string>): string;
begin
  var T := TrozosDeFormato(AFormato);
  if I < 0 then
    Inc(I, Length(T));
  if (I < 0) or (I + Length(AValores) > High(T)) then
    raise EBateria.CreateFmt('no tiene el trozo %d con %d huecos detras: %s', [I, Length(AValores), AFormato]);
  Result := T[I];
  for var K := 0 to High(AValores) do
    Result := Result + AValores[K] + T[I + 1 + K];
end;

function PatronDeFormato(const AFormato, AHueco: string): string;
begin
  var T := TrozosDeFormato(AFormato);
  for var K := 0 to High(T) do
    T[K] := TRegEx.Escape(T[K]);
  Result := string.Join(AHueco, T);
end;

function Abre(const AResp, AConstante: string): Boolean;
begin
  var T := AResp;
  if T.TrimLeft.StartsWith('{') then
    T := TJson.De(T)['error'].Txt;
  var M := TRegEx.Match(T, '\A\s*' + MSG_TAG_REGEX);
  Result := M.Success and (M.Groups[1].Value = Etiqueta(AConstante));
end;

{ Lo que declara la etiqueta que ABRE el texto; '' si no abre por una, o si esa no declara nada. }
function Declara(const AResp: string): string;
begin
  Result := '';
  var M := TRegEx.Match(AResp, '^\s*' + MSG_TAG_REGEX);
  if M.Success and (M.Groups.Count > 2) then
    Result := M.Groups[2].Value;
end;

function Resultado(const AResp: string): string;
begin
  if (AResp = SIN_RESPUESTA) or AResp.StartsWith(SIN_CONTENIDO) or AResp.StartsWith(ERROR_RPC) then
    Exit(NO_ANSWER);
  if not AResp.TrimLeft.StartsWith('{') then
    Exit(Declara(AResp));
  Result := '';
  var V := TJSONObject.ParseJSONValue(AResp);
  try
    if not (V is TJSONObject) then
      Exit;
    var E := TJSONObject(V).GetValue('error');
    if (E = nil) or (E is TJSONNull) or (E is TJSONFalse) then
      Exit;
    if not (E is TJSONString) then
      Exit('INVALID_PARAM');
    if E.Value.Trim <> '' then
    begin
      Result := Declara(E.Value);
      if Result = '' then
        Result := 'INVALID_PARAM';
    end;
  finally
    V.Free;
  end;
end;

function Fallo(const AResp: string): Boolean;
begin
  Result := Resultado(AResp) <> '';
end;

function Rechazado(const AResp: string): Boolean;
begin
  Result := MatchStr(Resultado(AResp), ['DENIED', 'NOT_FOUND', 'INVALID_PARAM']);
end;

function Tras(const AResp, AMarca: string): string;
begin
  var P := AResp.IndexOf(AMarca);
  if P < 0 then
    Exit('');
  Result := AResp.Substring(P + AMarca.Length);
end;

function RutasDeAciertos(const AResp: string): TArray<string>;
begin
  Result := nil;
  var V := TJSONObject.ParseJSONValue(AResp);
  try
    var Carpetas: TJSONArray;
    if (V = nil) or not V.TryGetValue<TJSONArray>('folders', Carpetas) then
      Exit;
    for var C in Carpetas do
      for var F in C.GetValue<TJSONArray>('files') do
        for var H in F.GetValue<TJSONArray>('hits') do
        begin
          if (H.FindValue('path') <> nil) or (H.FindValue('dir') <> nil) then
            raise EBateria.Create('un acierto trae su propia ruta, que el organizador quita: ' + H.ToJSON);
          Result := Result + [C.GetValue<string>('dir') + '\' + F.GetValue<string>('name')];
        end;
  finally
    V.Free;
  end;
end;

function IdDeChangeset(const AResp: string): string;
begin
  Result := TRegEx.Match(AResp, '\b\d{6}-\d+(?:-[0-9A-F]+)?\b').Value;
end;

{ ---- listas ---- }

procedure Pon(var ALista: TArray<string>; const AValor: string);
begin
  if not MatchStr(AValor, ALista) then
    ALista := ALista + [AValor];
end;

function Menos(const A, B: TArray<string>): TArray<string>;
begin
  Result := nil;
  for var S in A do
    if not MatchStr(S, B) then
      Pon(Result, S);
  TArray.Sort<string>(Result, TComparer<string>.Construct(CompareStr));
end;

function Iguales(const A, B: TArray<string>): Boolean;
begin
  Result := Length(A) = Length(B);
  for var I := 0 to High(A) do
    Result := Result and (A[I] = B[I]);
end;

function Mismos(const A, B: TArray<string>): Boolean;
begin
  Result := (Menos(A, B) = nil) and (Menos(B, A) = nil);
end;

function Junta(const A: TArray<string>; AMaximo: Integer): string;
begin
  Result := string.Join(' || ', Copy(A, 0, AMaximo));
  if Length(A) > AMaximo then
    Result := Format('%d: %s ...', [Length(A), Result]);
end;

{ ---- TJson ---- }

type
  TDuena = class(TInterfacedObject)
  strict private
    FValor: TJSONValue;
  public
    constructor Create(AValor: TJSONValue);
    destructor Destroy; override;
  end;

constructor TDuena.Create(AValor: TJSONValue);
begin
  inherited Create;
  FValor := AValor;
end;

destructor TDuena.Destroy;
begin
  FValor.Free;
  inherited;
end;

class function TJson.De(const ATexto: string): TJson;
begin
  Result.FValor := TJSONObject.ParseJSONValue(ATexto);
  Result.FDuena := TDuena.Create(Result.FValor);
end;

class function TJson.Cargado(const ATexto: string): TJson;
begin
  Result := De(ATexto);
  if Result.FValor = nil then
    raise EBateria.Create('no es JSON: ' + Copy(ATexto, 1, 300));
end;

function TJson.Trozo(const ARuta: string): TJson;
begin
  Result.FDuena := FDuena;
  Result.FValor := nil;
  // una clave que lleva puntos (una ruta, Font.Size) es una clave antes que un camino
  if FValor is TJSONObject then
    Result.FValor := TJSONObject(FValor).GetValue(ARuta);
  if (FValor <> nil) and (Result.FValor = nil) then
    Result.FValor := FValor.FindValue(ARuta);
end;

function TJson.Hay: Boolean;
begin
  Result := (FValor <> nil) and not (FValor is TJSONNull);
end;

function TJson.EsTexto: Boolean;
begin
  Result := (FValor is TJSONString) and not (FValor is TJSONNumber);
end;

function TJson.EsEntero: Boolean;
begin
  Result := (FValor is TJSONNumber) and TRegEx.IsMatch(FValor.Value, '^-?\d+$');
end;

function TJson.EsLista: Boolean;
begin
  Result := FValor is TJSONArray;
end;

function TJson.EsObjeto: Boolean;
begin
  Result := FValor is TJSONObject;
end;

function TJson.Copia: TJSONValue;
begin
  if FValor = nil then
    Result := TJSONNull.Create
  else
    Result := FValor.Clone as TJSONValue;
end;

function TJson.Algo: Boolean;
begin
  if FValor is TJSONArray then
    Result := TJSONArray(FValor).Count > 0
  else if FValor is TJSONObject then
    Result := TJSONObject(FValor).Count > 0
  else if FValor is TJSONNumber then
    Result := TJSONNumber(FValor).AsDouble <> 0
  else
    Result := Hay and not (FValor is TJSONFalse) and (FValor.Value <> '');
end;

function TJson.Txt: string;
begin
  Result := '';
  if Hay then
    if (FValor is TJSONObject) or (FValor is TJSONArray) then
      // los acentos, tal cual: 'año' se busca como 'año', no como a\u00F1o
      Result := FValor.ToJSON([TJSONAncestor.TJSONOutputOption.EncodeBelow32])
    else
      Result := FValor.Value;
end;

function TJson.Num(ASiNoEsta: Integer): Integer;
begin
  if TryStrToInt(Txt, Result) then
    Exit;
  Result := ASiNoEsta;
  // un 1.0 es un 1
  if FValor is TJSONNumber then
  begin
    var Suyo := TJSONNumber(FValor).AsDouble;
    if (Frac(Suyo) = 0) and (Abs(Suyo) < MaxInt) then
      Result := Trunc(Suyo);
  end;
end;

function TJson.Vacia: Boolean;
begin
  Result := (FValor is TJSONArray) and (TJSONArray(FValor).Count = 0);
end;

function TJson.No: Boolean;
begin
  Result := FValor is TJSONFalse;
end;

function TJson.Si: Boolean;
begin
  Result := FValor is TJSONTrue;
end;

function TJson.Lista: TArray<TJson>;
begin
  Result := nil;
  if FValor is TJSONArray then
    for var V in TJSONArray(FValor) do
    begin
      var J: TJson;
      J.FDuena := FDuena;
      J.FValor := V;
      Result := Result + [J];
    end;
end;

function TJson.Debe(const ARuta: string): TJson;
begin
  Result := Trozo(ARuta);
  if Result.FValor = nil then
    raise EBateria.CreateFmt('no trae %s: %s', [ARuta, Copy(Txt, 1, 300)]);
end;

function TJson.Trae(const AQue: string): Boolean;
begin
  if (FValor is TJSONObject) or (FValor is TJSONArray) then
    Result := MatchStr(AQue, Textos)
  else
    Result := Txt.Contains(AQue);
end;

function TJson.TextosDe(const ACampos: TArray<string>): TArray<string>;
begin
  Result := nil;
  if EsLista then // la lista misma: los de cada uno
    for var J in Lista do
      Result := Result + J.TextosDe(ACampos)
  else if Length(ACampos) = 1 then
  begin
    // de lo que no esta, ninguno: un '' suelto contaba por uno, y "hay entre uno y tres" salia verde sin respuesta (29-dic-2026)
    if EsObjeto then
      Result := [Trozo(ACampos[0]).Txt];
  end
  else
    for var J in Trozo(ACampos[0]).Lista do
      Result := Result + J.TextosDe(Copy(ACampos, 1, MaxInt));
end;

function TJson.Hondo(const ACampos: TArray<string>): TArray<TJson>;
begin
  Result := nil;
  if EsLista then
  begin
    for var J in Lista do
      Result := Result + J.Hondo(ACampos);
    Exit;
  end;
  Result := Trozo(ACampos[0]).Lista;
  for var I := 1 to High(ACampos) do
  begin
    var Abajo: TArray<TJson> := nil;
    for var J in Result do
      Abajo := Abajo + J[ACampos[I]].Lista;
    Result := Abajo;
  end;
end;

function TJson.Valores: TArray<TJson>;
begin
  Result := nil;
  for var Clave in Textos do
    Result := Result + [Trozo(Clave)];
end;

function TJson.Textos: TArray<string>;
begin
  Result := nil;
  if FValor is TJSONObject then
    for var P in TJSONObject(FValor) do
      Result := Result + [P.JsonString.Value]
  else
    for var J in Lista do
      Result := Result + [J.Txt];
end;

{ ---- la maquina ---- }

var
  Permitidos: TArray<string>;

procedure PermiteDeploy(const ADproj: string);
begin
  Permitidos := Permitidos + [ADproj.ToLower];
end;

{ Un delphi_build con Deploy por un perfil (no Android, que va por adb) cuyo paso de despliegue CORRIO es un fallo de la
  bateria que lo pidio sin declararlo: ninguna despliega de verdad en una maquina. }
procedure CableDelDeploy(const ATool, AParams, AResp: string);
begin
  if ATool <> 'delphi_build' then
    Exit;
  var A := TJson.De(AParams)['arguments'];
  if not A['target'].Txt.ToLower.Contains('deploy') or A['platform'].Txt.ToLower.StartsWith('android') or
    MatchStr(A['project'].Txt.ToLower, Permitidos) then
    Exit;
  var J := TJson.De(AResp);
  // con perfil: el paquete de la Store tambien pasa por esa tarea, con el nombre vacio y sin salir de aqui
  if J['profile'].Algo and (AResp.Contains('CodeGear.Deployment.targets(') or J['success'].Si) then
    Check('W26 un Deploy de bateria no llega al paclient del IDE (NoCompila): ' + ExtractFileName(A['project'].Txt), False,
      Copy(AResp, 1, 300));
end;

function RutaReal(const ARuta: string): string;
begin
  Result := TRegEx.Replace(ARuta, '(?<![a-z])srv([a-z]):', '$1:', [roIgnoreCase]); // tambien dentro de un texto
end;

function InstalacionActiva(ACliente: TCliente): TJson;
begin
  var R := ACliente.Call('delphi_installs', []);
  // sin una respuesta de verdad no es "no hay instalacion": con un servidor que no contesta, "aqui no se mide" salia sin rojas
  Exige(TJson.De(R)['installs'].EsLista, 'delphi_installs: ' + Copy(R, 1, 200));
  for var I in TJson.De(R)['installs'].Lista do
    if I['active'].Si then
      Exit(I);
  Result := TJson.De('{}');
end;

function RaizDelIde(ACliente: TCliente): string;
begin
  Result := ExcludeTrailingPathDelimiter(RutaReal(InstalacionActiva(ACliente)['rootdir'].Txt));
end;

function VariableDeRsvars(ACliente: TCliente; const ANombre: string): string;
begin
  Result := '';
  var F := RaizDelIde(ACliente) + '\bin\rsvars.bat';
  if not TFile.Exists(F) then
    Exit;
  var M := TRegEx.Match(TFile.ReadAllText(F, Ansi), '(?im)^\s*@?SET\s+' + TRegEx.Escape(ANombre) + '=(.*)$');
  if M.Success then
    Result := M.Groups[1].Value.Trim;
end;

{ ---- el cliente ---- }

{ Un valor de una lista de argumentos, en JSON. Una lista o un objeto, ya hechos, valen como valor. }
function ValorJson(const V: TVarRec): TJSONValue;
begin
  case V.VType of
    vtInteger: Result := TJSONNumber.Create(V.VInteger);
    vtInt64: Result := TJSONNumber.Create(V.VInt64^);
    vtExtended: Result := TJSONNumber.Create(V.VExtended^);
    vtBoolean: Result := TJSONBool.Create(V.VBoolean);
    vtUnicodeString: Result := TJSONString.Create(string(V.VUnicodeString));
    vtWideChar: Result := TJSONString.Create(V.VWideChar);
    vtObject: Result := V.VObject as TJSONValue;
  else
    raise EBateria.CreateFmt('un argumento de un tipo que no conozco (%d)', [V.VType]);
  end;
end;

function ClaveDe(const V: TVarRec): string;
begin
  if V.VType = vtWideChar then
    Exit(V.VWideChar);
  if V.VType <> vtUnicodeString then
    raise EBateria.Create('la clave de un argumento no es un texto');
  Result := string(V.VUnicodeString);
end;

function Argumentos(const A: array of const): TJSONObject;
begin
  Result := TJSONObject.Create;
  for var I := 0 to Length(A) div 2 - 1 do
    Result.AddPair(ClaveDe(A[2 * I]), ValorJson(A[2 * I + 1]));
end;

{ El JSON de un servidor, con el rigor de los clientes de verdad: el lector de Delphi traga los caracteres de control
  sueltos y el BOM, que Python y JavaScript niegan (medido el 28-dic-2026). }
function LeeJson(const ATexto: string): TJSONObject;
begin
  for var C in ATexto do
    if (C < ' ') or (C = #$FEFF) then
      raise EBateria.CreateFmt('el servidor manda un JSON que un cliente no lee: lleva un caracter %d suelto', [Ord(C)]);
  var V := TJSONObject.ParseJSONValue(ATexto);
  if V is TJSONObject then
    Exit(TJSONObject(V));
  V.Free;
  raise EBateria.Create('el servidor manda algo que no es JSON: ' + Copy(ATexto, 1, 200));
end;

function TCliente.Peticion(AId: Integer; const AMetodo: string; AParams: TJSONObject): string;
begin
  var O := Argumentos(['jsonrpc', '2.0', 'method', AMetodo]);
  try
    if AId > 0 then
      O.AddPair('id', TJSONNumber.Create(AId));
    if AParams <> nil then
      O.AddPair('params', AParams);
    Result := O.ToJSON;
  finally
    O.Free;
  end;
end;

function TCliente.Presentacion(const ANombre, AProtocolo: string): TJSONObject;
begin
  Result := Argumentos(['protocolVersion', IfThen(AProtocolo = '', PROTOCOLO, AProtocolo), 'capabilities', TJSONObject.Create,
    'clientInfo', Argumentos(['name', ANombre, 'version', '1'])]);
end;

function SinChecksDe(const ASalida: string): Boolean;
begin
  Result := TRegEx.IsMatch(ASalida, '^' + SIN_CHECKS + ' ', [roMultiLine]);
end;

function RespuestaFingida: string;
begin
  var Modo := GetEnvironmentVariable('BATERIAS_FINGE');
  Result := '';
  if Modo = 'mudo' then
    Result := SIN_RESPUESTA
  else if Modo = 'niega' then
    Result := '[GUARD-999 DENIED] no.'
  else if Modo = 'vacio' then
    Result := '{"ok":true}'
  else if Modo <> '' then
    raise EBateria.Create('BATERIAS_FINGE: mudo, niega o vacio');
end;

procedure TCliente.DiceSer(const ANombre: string);
begin
  Saluda(ANombre, '');
end;

procedure TCliente.Saluda(const ANombre, AProtocolo: string);
begin
  var T0 := GetTickCount64;
  var M := Pide('initialize', Presentacion(ANombre, AProtocolo), 0);
  ApuntaLlamada('initialize', GetTickCount64 - T0);
  FInicio := RespuestaFingida;
  if (FInicio = '') and (M <> nil) then
    FInicio := M.ToJSON([]);
  M.Free;
end;

function TCliente.Entera(const AMetodo: string; AParams: TJSONObject; APlazo: Integer): string;
begin
  Result := RespuestaFingida;
  if Result <> '' then
  begin
    AParams.Free;
    Exit;
  end;
  // Pide se queda con los parametros: lo que se pide se mira antes
  var Que := AMetodo;
  var Tool := '';
  if (AParams <> nil) and AParams.TryGetValue<string>('name', Tool) then
    Que := QuePide(Tool, AParams.GetValue('arguments') as TJSONObject);
  var T0 := GetTickCount64;
  var M := Pide(AMetodo, AParams, APlazo);
  ApuntaLlamada(Que, GetTickCount64 - T0);
  if M <> nil then
    Result := M.ToJSON;
  M.Free;
end;

function TCliente.Call(const ATool: string; const AArgs: array of const; APlazo: Integer): string;
begin
  Result := Call(ATool, Argumentos(AArgs), APlazo);
end;

function TCliente.Call(const ATool: string; AArgs: TJSONObject; APlazo: Integer): string;
var
  Que: string;

  function Una(const AParams: string): string;
  begin
    var Fingido := RespuestaFingida;
    if Fingido <> '' then
      Exit(Fingido);
    var T := GetTickCount64;
    var M := Pide('tools/call', TJSONObject.ParseJSONValue(AParams) as TJSONObject, APlazo);
    ApuntaLlamada(Que, GetTickCount64 - T);
    if M = nil then
      Exit(SIN_RESPUESTA);
    try
      var E := M.GetValue('error');
      if E <> nil then
        Exit(ERROR_RPC + Copy(E.ToJSON, 1, 300));
      if not M.TryGetValue<string>('result.content[0].text', Result) then
        Exit(SIN_CONTENIDO);
      if Result.Contains('"inlineScale"') and not M.ToJSON.Contains('"type":"image"') then
        Check('una respuesta que dice que la imagen viaja en ella la lleva', False, Result);
    finally
      M.Free;
    end;
  end;

begin
  if APlazo = 0 then
    APlazo := FPlazo;
  Que := QuePide(ATool, AArgs);
  var P := Argumentos(['name', ATool, 'arguments', AArgs]);
  var Params := P.ToJSON;
  P.Free;
  var Mandados := (if ATool = 'delphi_desktop' then TrabajosDelStub(FStubLog) else 0);
  var T0 := GetTickCount64;
  var N := 0;
  repeat
    Result := Una(Params);
    // solo si ABRE la respuesta: la nego entera y no hizo nada, lo unico seguro de repetir
    if not Result.TrimLeft.StartsWith('[' + Etiqueta(SR_DESIGNER_GENERANDOSE_FMT)) or (GetTickCount64 - T0 > 240000) then
      Break;
    Inc(N);
    Sleep(2000);
  until False;
  CableDelDeploy(ATool, Params, Result);
  // el cable de los gestos: el que el servidor NIEGA no manda nada al destino. "Y el nodo no corre" lo miraban unos cincuenta checks
  // en la propia negativa, que nunca lo diria. Lo que contesta el nodo ([NODE-...) ya corrio, y no cuenta; ni lo que no llego al
  // destino (RUN-010): el servidor lo dejo pasar y lo pidio
  if (ATool = 'delphi_desktop') and (TrabajosDelStub(FStubLog) > Mandados) and
    MatchStr(Resultado(Result), ['DENIED', 'INVALID_PARAM']) and not Result.Contains('[NODE-') and not Es(Result, SR_REMOTERUN_PUT_FMT) then
    Check('una llamada de delphi_desktop que se niega no manda nada al destino: ' + TJson.De(Params)['arguments']['command'].Txt, False,
      Copy(Result, 1, 300));
  if MatchStr(Resultado(Result), [NO_ANSWER, 'INTERNAL']) then
  begin
    TMonitor.Enter(DeUnoEnUno); // tambien desde los hilos de una bateria
    Rotas := Rotas + [ATool + ': ' + Copy(Result, 1, 120)];
    TMonitor.Exit(DeUnoEnUno);
  end;
  if N > 0 then
    Writeln(Format('NOTA: la tabla del disenador se estaba generando: %d reintentos, %d s', [N, (GetTickCount64 - T0) div 1000]));
end;

{ TStdio }

{ Lo que ese entorno dice de una variable: la ultima vez que sale; '', si no sale. }
function DelEntorno(const AEntorno: TArray<string>; const AClave: string): string;
begin
  Result := '';
  for var E in AEntorno do
    if E.StartsWith(AClave + '=', True) then
      Result := E.Substring(Length(AClave) + 1);
end;

{ Un fichero que hereda el proceso que se va a lanzar, para lo que escriba; sin el, el NUL de Windows, como en un cliente de verdad: a un servidor de
  antes de la 1.8, sin salida de errores, lo mataba la primera linea de su log. Quien lo abre lo cierra, dentro de DeUnoEnUno: el que naciera a la
  vez se lo quedaria tambien. }
function FicheroDeSalida(const AFichero: string): THandle;
var
  Hereda: TSecurityAttributes;
begin
  Hereda.nLength := SizeOf(Hereda);
  Hereda.lpSecurityDescriptor := nil;
  Hereda.bInheritHandle := True;
  Result := CreateFile(PChar(IfThen(AFichero = '', 'NUL', AFichero)), GENERIC_WRITE, FILE_SHARE_READ, @Hereda, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0);
  Exige(Result <> INVALID_HANDLE_VALUE, 'no se puede escribir ' + AFichero);
end;

constructor TStdio.Create(const AExe: string; const AEntorno: array of string; const ANombre: string; APlazo: Integer;
  const ACarpeta, AProtocolo, AErrores: string);
var
  EntradaHijo, SalidaHijo: THandle;
  PI: TProcessInformation;
begin
  inherited Create;
  FPlazo := APlazo;
  FRid := 10;
  var Entorno: TArray<string> := nil;
  for var E in AEntorno do
    Entorno := Entorno + [E];
  FStubLog := DelEntorno(Entorno, 'MCP_STUB_LOG');
  if (FStubLog = '') and (DelEntorno(Entorno, 'DELPHI_MCP_PACLIENT') <> '') then
  begin
    FStubLog := ExtractFilePath(AExe) + 'paclient-stub.log';
    Entorno := Entorno + ['MCP_STUB_LOG=' + FStubLog];
  end;
  FLineas := TThreadedQueue<string>.Create(10000, INFINITE, 1000);
  TMonitor.Enter(DeUnoEnUno);
  try
    Tuberia(EntradaHijo, FEntrada, True);
    Tuberia(FSalida, SalidaHijo, False);
    var Errores := FicheroDeSalida(AErrores);
    try
      Arranca('"' + AExe + '"' + EnLaOrden(Entorno), ACarpeta, Entorno, 0, EntradaHijo, SalidaHijo, Errores, PI);
    finally
      CloseHandle(EntradaHijo);
      CloseHandle(SalidaHijo);
      CloseHandle(Errores);
    end;
  finally
    TMonitor.Exit(DeUnoEnUno);
  end;
  FProceso := PI.hProcess;
  FPid := PI.dwProcessId;
  FTid := PI.dwThreadId;
  FHilo := TThread.CreateAnonymousThread(Lee);
  FHilo.FreeOnTerminate := False;
  FHilo.Start;
  if ANombre = SIN_SALUDO then
    Exit;
  Saluda(ANombre, AProtocolo);
  Manda(Peticion(0, 'notifications/initialized', nil));
end;

function TStdio.Cruda(const ALinea: string; AId, APlazo: Integer): string;
var
  Avisos: TArray<string>;
begin
  Di(ALinea);
  Result := Espera(AId, APlazo, Avisos);
end;

procedure TStdio.Di(const ALinea: string);
begin
  Manda(ALinea);
end;

function TStdio.Espera(AId, APlazo: Integer; out AAvisos: TArray<string>): string;
var
  Linea: string;
begin
  AAvisos := nil;
  var T0 := GetTickCount64;
  while GetTickCount64 - T0 < UInt64(APlazo) * 1000 do
    if FLineas.PopItem(Linea) = wrSignaled then
    begin
      var M := TJson.De(Linea);
      if M['id'].Num = AId then
        Exit(Linea);
      if M['method'].Txt = 'notifications/progress' then
        AAvisos := AAvisos + [Linea];
    end
    else if FCallado then
      Break;
  Result := '';
end;

function TStdio.HastaLa(AId, APlazo: Integer): TArray<string>;
var
  Linea: string;
begin
  Result := nil;
  var T0 := GetTickCount64;
  while GetTickCount64 - T0 < UInt64(APlazo) * 1000 do
    if FLineas.PopItem(Linea) = wrSignaled then
    begin
      var Suyo := TJson.De(Linea)['id'].Txt;
      Result := Result + [Suyo];
      if Suyo = AId.ToString then
        Exit;
    end
    else if FCallado then
      Break;
end;

{ Ya se le ha pedido que pare. El que no se va en su plazo, se mata. }
procedure EsperaQueSalga(AProceso: THandle; APid, ATid: DWORD);
var
  Codigo: DWORD;
begin
  if WaitForSingleObject(AProceso, PLAZO_PARADA * 1000) = WAIT_OBJECT_0 then
  begin
    GetExitCodeProcess(AProceso, Codigo);
    UltimaParada := Integer(Codigo);
  end
  else
  begin
    MataYRecoge(AProceso, APid, ATid);
    UltimaParada := -1;
  end;
end;

destructor TStdio.Destroy;
begin
  CloseHandle(FEntrada);
  if FProceso <> 0 then
    EsperaQueSalga(FProceso, FPid, FTid);
  if FHilo <> nil then
    FHilo.WaitFor;
  FHilo.Free;
  CloseHandle(FSalida);
  CloseHandle(FProceso);
  FLineas.Free;
  inherited;
end;

procedure TStdio.Lee;
var
  Trozo: array[0..65535] of Byte;
  N: DWORD;
  Resto: TBytes;
begin
  while ReadFile(FSalida, Trozo, SizeOf(Trozo), N, nil) and (N > 0) do
  begin
    var Ini := 0;
    for var I := 0 to Integer(N) - 1 do
      if Trozo[I] = 10 then
      begin
        var Antes := Length(Resto);
        SetLength(Resto, Antes + I - Ini);
        Move(Trozo[Ini], PByte(Resto)[Antes], I - Ini);
        if Length(Resto) > 0 then
          FLineas.PushItem(TEncoding.UTF8.GetString(Resto).TrimRight([#13]));
        Resto := nil;
        Ini := I + 1;
      end;
    var Queda := Length(Resto);
    SetLength(Resto, Queda + Integer(N) - Ini);
    Move(Trozo[Ini], PByte(Resto)[Queda], Integer(N) - Ini);
  end;
  FCallado := True;
end;

procedure TStdio.Manda(const ATexto: string);
var
  N: DWORD;
begin
  var B := TEncoding.UTF8.GetBytes(ATexto + #10);
  Win32Check(WriteFile(FEntrada, B[0], Length(B), N, nil));
end;

function TStdio.Pide(const AMetodo: string; AParams: TJSONObject; APlazo: Integer): TJSONObject;
var
  Linea: string;
begin
  if APlazo = 0 then
    APlazo := FPlazo;
  Inc(FRid);
  Manda(Peticion(FRid, AMetodo, AParams));
  var T0 := GetTickCount64;
  while GetTickCount64 - T0 < UInt64(APlazo) * 1000 do
    if FLineas.PopItem(Linea) = wrSignaled then
    begin
      Result := LeeJson(Linea);
      if Result.GetValue<Integer>('id', 0) = FRid then
        Exit;
      Result.Free;
    end
    else if FCallado then
      Break; // sin quien conteste no se espera el plazo entero
  Result := nil;
end;

{ TServidorHttp }

constructor TServidorHttp.Create(const AExe: string; APuerto: Integer; const AEntorno: array of string; ADelIni: Boolean;
  const ASalida, ACarpeta: string);
var
  PI: TProcessInformation;
  A: TSockAddrIn;
begin
  inherited Create;
  var Salida := INVALID_HANDLE_VALUE;
  TMonitor.Enter(DeUnoEnUno);
  try
    Salida := FicheroDeSalida(ASalida);
    // su propio grupo: CTRL_BREAK le llega a el y no a la bateria
    Arranca(Format('"%s" --http%s%s', [AExe, IfThen(ADelIni, '', ' ' + APuerto.ToString), EnLaOrden(AEntorno)]), ACarpeta,
      AEntorno, CREATE_NEW_PROCESS_GROUP, INVALID_HANDLE_VALUE, Salida, Salida, PI);
  finally
    if Salida <> INVALID_HANDLE_VALUE then
      CloseHandle(Salida);
    TMonitor.Exit(DeUnoEnUno);
  end;
  FProceso := PI.hProcess;
  FPid := PI.dwProcessId;
  FTid := PI.dwThreadId;
  FillChar(A, SizeOf(A), 0);
  A.sin_family := AF_INET;
  A.sin_addr.S_addr := htonl(INADDR_LOOPBACK);
  A.sin_port := htons(APuerto);
  var T0 := GetTickCount64;
  while (GetTickCount64 - T0 < 30000) and (WaitForSingleObject(FProceso, 0) <> WAIT_OBJECT_0) do
  begin
    var S := socket(AF_INET, SOCK_STREAM, 0);
    var Va := connect(S, TSockAddr(A), SizeOf(A)) = 0;
    closesocket(S);
    if Va then
    begin
      ApuntaLlamada('(arrancar el servidor http)', GetTickCount64 - T0);
      Exit;
    end;
    Sleep(100);
  end;
  raise EBateria.CreateFmt('el servidor no escucha en %d', [APuerto]);
end;

function TServidorHttp.Vivo: Boolean;
begin
  Result := WaitForSingleObject(FProceso, 0) = WAIT_TIMEOUT;
end;

destructor TServidorHttp.Destroy;
begin
  GenerateConsoleCtrlEvent(CTRL_BREAK_EVENT, FPid);
  EsperaQueSalga(FProceso, FPid, FTid);
  CloseHandle(FProceso);
  inherited;
end;

{ TCharla }

constructor TCharla.Create(const AOrden, ACarpeta: string);
var
  EntradaHijo, SalidaHijo: THandle;
  PI: TProcessInformation;
begin
  inherited Create;
  TMonitor.Enter(DeUnoEnUno);
  try
    Tuberia(EntradaHijo, FEntrada, True);
    Tuberia(FSalida, SalidaHijo, False);
    // con una salida de errores que no existe, el que escribe en ella sale con codigo 1 (medido con el ayudante, 28-dic-2026)
    var Nada := FicheroDeSalida('NUL');
    try
      Arranca(AOrden, ACarpeta, [], CREATE_NO_WINDOW, EntradaHijo, SalidaHijo, Nada, PI);
    finally
      CloseHandle(Nada);
      CloseHandle(EntradaHijo);
      CloseHandle(SalidaHijo);
    end;
  finally
    TMonitor.Exit(DeUnoEnUno);
  end;
  FProceso := PI.hProcess;
  FPid := PI.dwProcessId;
  FTid := PI.dwThreadId;
end;

destructor TCharla.Destroy;
begin
  Calla;
  if FProceso <> 0 then
  begin
    if WaitForSingleObject(FProceso, 0) = WAIT_TIMEOUT then
      MataYRecoge(FProceso, FPid, FTid);
    CloseHandle(FProceso);
  end;
  if FSalida <> 0 then
    CloseHandle(FSalida);
  inherited;
end;

procedure TCharla.Calla;
begin
  if FEntrada <> 0 then
    CloseHandle(FEntrada);
  FEntrada := 0;
end;

procedure TCharla.Di(const ATexto: string);
var
  N: DWORD;
begin
  var B := TEncoding.UTF8.GetBytes(ATexto);
  if not WriteFile(FEntrada, B[0], Length(B), N, nil) then
    RaiseLastOSError;
end;

function TCharla.Linea(out ALinea: string; APlazo: Integer): Boolean;
var
  Hay, N: DWORD;
begin
  var T0 := GetTickCount64;
  repeat
    for var I := 0 to High(FResto) do
      if FResto[I] = 10 then
      begin
        ALinea := TEncoding.UTF8.GetString(Copy(FResto, 0, I)).TrimRight([#13]);
        FResto := Copy(FResto, I + 1, MaxInt);
        Exit(True);
      end;
    var Salio := WaitForSingleObject(FProceso, 0) = WAIT_OBJECT_0;
    Hay := 0;
    PeekNamedPipe(FSalida, nil, 0, nil, @Hay, nil);
    if Hay > 0 then
    begin
      var Trozo: TBytes;
      SetLength(Trozo, Hay);
      Win32Check(ReadFile(FSalida, Trozo[0], Hay, N, nil));
      FResto := FResto + Copy(Trozo, 0, N);
    end
    else if Salio then
    begin
      ALinea := TEncoding.UTF8.GetString(FResto);
      FResto := nil;
      Exit(ALinea <> '');
    end
    else
      Sleep(20);
  until GetTickCount64 - T0 > UInt64(APlazo) * 1000;
  raise EBateria.CreateFmt('no contesta en %d s', [APlazo]);
end;

function TCharla.Espera(APlazo: Integer): Integer;
var
  Codigo: DWORD;
begin
  Result := -1;
  if (WaitForSingleObject(FProceso, APlazo * 1000) = WAIT_OBJECT_0) and GetExitCodeProcess(FProceso, Codigo) then
    Result := Integer(Codigo);
end;

{ THttp }

constructor THttp.Create(APuerto: Integer; const AToken, ANombre: string; APlazo: Integer);
var
  Estado: Integer;
begin
  inherited Create;
  FUrl := Format('http://127.0.0.1:%d/mcp', [APuerto]);
  FToken := AToken;
  FPlazo := APlazo;
  FRid := 100;
  Saluda(ANombre, '');
  Post(Peticion(0, 'notifications/initialized', nil), 0, Estado);
end;

function THttp.Post(const ACuerpo: string; APlazo: Integer; out AEstado: Integer): string;
var
  C: THTTPClient;
  Cabeceras: TNetHeaders;
begin
  if APlazo = 0 then
    APlazo := FPlazo;
  Cabeceras := [TNetHeader.Create('Content-Type', 'application/json'),
    TNetHeader.Create('Accept', 'application/json, text/event-stream'), TNetHeader.Create('Authorization', 'Bearer ' + FToken)];
  if FSesion <> '' then
    Cabeceras := Cabeceras + [TNetHeader.Create('Mcp-Session-Id', FSesion)];
  C := THTTPClient.Create;
  var Cuerpo := TStringStream.Create(ACuerpo, TEncoding.UTF8);
  try
    C.ResponseTimeout := APlazo * 1000;
    var R := C.Post(FUrl, Cuerpo, nil, Cabeceras);
    AEstado := R.StatusCode;
    if FSesion = '' then
      FSesion := R.HeaderValue['Mcp-Session-Id'];
    Result := R.ContentAsString(TEncoding.UTF8);
  finally
    Cuerpo.Free;
    C.Free;
  end;
end;

function THttp.ComoOtro(const ANombre: string): THttp;
begin
  Result := THttp.Create(StrToInt(FUrl.Split([':'])[2].Split(['/'])[0]), FToken, ANombre, FPlazo);
end;

function MensajesDe(const ACrudo: string): TArray<string>;
begin
  Result := nil;
  if ACrudo.TrimLeft.StartsWith('{') then
    Result := [ACrudo.Trim]
  else
    for var L in ACrudo.Split([#10]) do
      if L.StartsWith('data:') and (L.Substring(5).Trim <> '') then
        Result := Result + [L.Substring(5).Trim];
end;

function THttp.Pide(const AMetodo: string; AParams: TJSONObject; APlazo: Integer): TJSONObject;
var
  Estado: Integer;
begin
  var Id := AtomicIncrement(FRid); // el suyo: dos llamadas a la vez por el mismo cliente (ALaVez)
  var Crudo := Post(Peticion(Id, AMetodo, AParams), APlazo, Estado);
  for var T in MensajesDe(Crudo) do
  begin
    Result := LeeJson(T);
    if Result.GetValue<Integer>('id', 0) = Id then
      Exit;
    Result.Free;
  end;
  Result := nil;
  if Estado >= 400 then
    Result := Argumentos(['error', Argumentos(['httpStatus', Estado, 'body', Copy(Crudo, 1, 300)])]);
end;

function EnParalelo(ACuantas, APuerto: Integer; const AToken: string; APregunta: TPregunta; APlazo: Integer): TArray<string>;
var
  Sale: TArray<string>;
  Siguiente: Integer;

  function UnHilo(ANumero: Integer): TThread;
  begin
    Result := TThread.CreateAnonymousThread(
      procedure
      begin
        var C: THttp := nil;
        try
          var I := TInterlocked.Increment(Siguiente) - 1;
          while I < ACuantas do
          begin
            try
              if C = nil then
                C := THttp.Create(APuerto, AToken, Format('paralelo-%d', [ANumero]), APlazo);
              Sale[I] := APregunta(C, I);
            except
              on E: Exception do
                Sale[I] := 'EXCEPCION ' + E.ClassName + ': ' + E.Message;
            end;
            I := TInterlocked.Increment(Siguiente) - 1;
          end;
        finally
          C.Free;
        end;
      end);
    Result.FreeOnTerminate := False;
  end;

var
  Hilos: TArray<TThread>;
begin
  SetLength(Sale, ACuantas);
  Siguiente := 0;
  for var K := 1 to EnsureRange(2 * CPUCount, 2, 8) do
    Hilos := Hilos + [UnHilo(K)];
  for var H in Hilos do
    H.Start;
  for var H in Hilos do
  begin
    H.WaitFor;
    H.Free;
  end;
  Result := Sale;
end;

function EsperaInfo(ACliente: TCliente; const AArgs: array of const; const AQuiere: string; ATope: Integer): string;
begin
  var T0 := GetTickCount64;
  repeat
    Result := ACliente.Call('delphi_designer', AArgs, 120);
    if Result.Contains(AQuiere) or not Es(Result, SR_DESIGNER_GENERANDOSE_FMT) then
      Exit;
    Sleep(2000);
  until GetTickCount64 - T0 > UInt64(ATope) * 1000;
end;

var
  Winsock: TWSAData;

initialization
  if WSAStartup($0202, Winsock) <> 0 then
    raise EBateria.Create('no hay Winsock');
  Fichas := TList<TFichaDeBateria>.Create;
  DeUnoEnUno := TObject.Create;

finalization
  Fichas.Free;
  DeUnoEnUno.Free;

end.
