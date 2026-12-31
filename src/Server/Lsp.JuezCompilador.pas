unit Lsp.JuezCompilador;

{ El COMPILADOR como juez de un rename (1.38).

  El motor (DelphiLSP) calla en muchos usos, y una sola duda niega un rename; y nadie miraba el RESULTADO de uno: de
  148 hechos para romper, 44 se aplicaban y rompian, y 17 de ellos compilaban y hacian otra cosa (medido el
  24-dic-2026, la 1.37 igual). Quien lo sabe es dcc: con --lsif escribe, de cada uso, a que declaracion va.

  SENCILLO, y en su sitio (David, 24-dic-2026: "Compilas el proyecto y si te falta algo por renombrar, pues te van a
  salir toda la lista de lo que te falta"; copiar el proyecto o ponerlo aparte para comprobarlo, nunca):
  - ANTES de escribir se compila el proyecto como esta: su carpeta de trabajo, su fuente principal, y lo que dcc
    escribe, a una carpeta de la casa del servidor. De ahi sale a donde va cada uso: con eso quien renombra resuelve
    lo que el motor no supo decir (DestinosDe).
  - DESPUES de escribir se compila otra vez, igual (Despues): lo que dcc dice de nuevo - un error, un aviso, un uso
    que va a otra declaracion - es la lista de lo que falta por cambiar o de lo que el nombre nuevo rompe. Se
    DICE; nada se deshace (como el IDE: quien renombra arregla lo que el compilador le senala).
  No hay regla nuestra que imite al compilador: dcc lee el proyecto donde esta, las dos veces.

  EL INDICE ES DE ESE TEXTO (David: "que estemos seguros que los indices estan actualizados"): se hace nuevo en cada
  llamada, compilando todo, en una carpeta que nace vacia; ninguno se guarda ni se lee de otro sitio. Cada pasada
  va bajo EL cerrojo de escritura del servidor, como un build, que es lo que es: dcc compila los bytes que la puerta
  juzgo. Entre la una y la otra el cerrojo esta suelto: el motor no trabaja con el cogido, y el changeset toma el
  suyo delante del de escritura.

  POR DONDE COMPILA (David, 25-dic-2026: "hacer un MS Build este unificado en un sitio del proyecto y lo usen todas
  las herramientas que lo necesiten, porque no vamos a estar manteniendo 2 o 3 compiladores distintos"): por
  Lsp.BuildRunner.RunMsBuild, el de delphi_build y delphi_test, como una compilacion APARTE - todo lo que escribe va
  a una carpeta de la casa del servidor, y dcc lleva --lsif -. La misma puerta, la misma plataforma y configuracion,
  las mismas opciones del proyecto y los mismos recursos que su build: lo que delphi_build compila lo compila el
  juez, y lo que no, tampoco. Nada se escribe en el proyecto (medido; salvo el .dres de sus RcItem si no estaba al
  dia, que es suyo). Hasta ese dia lanzaba dcc por su cuenta con la linea del motor (OpcionesDeDcc) y un .res vacio
  hecho aqui: decia "no compilaba" de proyectos que delphi_build compila (una opcion del .dproj, un recurso que
  genera msbuild, una plataforma que no es Windows), no arrancaba con un search path largo (CreateProcess, 206) y
  compilaba el primer MainSource del .dproj, no el de su build (revisores rev5 y rev7 de la 1.38, medido).

  Lo que no ve: otra plataforma, otra configuracion u otra rama de un IFDEF, lo escrito en una cadena o en un form,
  lo de un include (dcc lo apunta a la unidad que lo incluye, con la linea del include), y un proyecto que ya no
  compilaba (Motivo lo dice, y quien llama sigue como sin juez). Y de lo que compila, lo que su indice deja sin
  destino (LeeIndice): una llamada por una interfaz, el campo de una generica por una instancia, la clausula de
  resolucion de un metodo, lo que es del propio compilador. De eso no dice nada, y vale lo que dijo el motor. }

interface

uses
  System.SysUtils,
  System.Generics.Collections;

const
  SIN_DESTINO = -2;

type
  { A donde va un uso: el fichero, la linea (0-based) y la columna (en bytes UTF-8, la de dcc) de su declaracion.
    Path '' = algo que este proyecto no compila desde su fuente (la RTL, un paquete); Linea SIN_DESTINO = a
    ninguna parte (un uso que ya no esta). La columna distingue dos declaraciones de UNA linea (dos records con un
    campo del mismo nombre, una clase y su parametro de tipo): el motor solo da la linea, y dcc la dice. Quien
    compara un antes con un despues no la mira: un nombre mas largo la mueve.
    Nombre: como se llama lo de alli, el ultimo tramo de su nombre en el indice ('' si no lo dice: una local). NO es
    siempre el nombre escrito en el uso: de un ALIAS (type TIdent = Integer) dcc da el tipo de detras, y ese destino no
    dice nada del alias (revisor de la 1.38, medido) }
  TDestinoDeUso = record
    Path: string;
    Linea, Col: Integer;
    Nombre: string;
  end;

  { Lo que dcc ve en el cambio: un error o un aviso NUEVO (Codigo, y su Texto), o un uso que va a otra declaracion
    (Codigo ''; Antes y Ahora). Path '' si no se sabe de que fichero es; Nombre, el suyo como lo dijo dcc }
  THallazgoDeDcc = record
    Path, Nombre: string;
    Linea: Integer; // 0-based; -1 si no la dice
    Codigo, Texto: string;
    Antes, Ahora: TDestinoDeUso;
  end;

  { Un uso, donde lo dice dcc: su fichero, su linea (0-based) y su columna, en bytes UTF-8 como la cuenta el
    (TLspClient.ColumnaDelMotor la pasa a UTF-16 con el texto de la linea) }
  TSitioDeUso = record
    Path: string;
    Linea, ColDeDcc: Integer;
  end;

  { Un uso del indice, con los ficheros por su numero (FRutas); DestDoc -1 = fuera. Col, en bytes UTF-8, como dcc.
    DestNombre, el de su destino por su numero (FNombres); -1 = no lo dice }
  TUsoDeDcc = record
    Doc, Linea, Col, DestDoc, DestLinea, DestCol, DestNombre: Integer;
  end;
  { Un alias que se llama COMO lo que nombra (type TPieza = UA.TPieza;, el de una unidad de fachada): donde se declara,
    su nombre con su unidad, y lo que nombra, como esta escrito }
  TAliasHomonimo = record
    Donde: TDestinoDeUso;
    Nombre, DeQuien: string;
  end;
  TMensajeDeDcc = record
    Nombre, Path: string; // el fichero como lo nombra dcc (sin carpeta, en minusculas) y el de verdad, si se sabe
    Linea: Integer; // 0-based
    Codigo, Texto: string;
  end;
  TCompilado = record
    Codigo: Cardinal;
    Negado: string;   // lo que dijo quien compila al NO lanzarlo (la puerta del build): no hubo compilacion
    Cortado: Boolean; // se le acabo el plazo
    Ms: Int64;
    Mensajes: TArray<TMensajeDeDcc>;
    Usos: TArray<TUsoDeDcc>;
  end;

  { Lo que se sabe de cuanto tarda dcc con un proyecto, por sus pasadas en ESTE proceso }
  TLoQueTarda = record
    Tarda: Int64;     // la ultima que acabo de compilar; 0 = ninguna
    NoAcaboEn: Int64; // el plazo mas largo con el que se corto una desde entonces; 0 = ninguna
  end;

  TJuezCompilador = class
  private
    class var FLoQueTardan: TDictionary<string, TLoQueTarda>; // ClaveDeRuta del .dproj -> lo suyo
    class constructor Create;
    class destructor Destroy;
  private
    FProyecto, FMotivo, FCasa, FCarpetaDcc: string;
    FNoCompilaba: Boolean;
    FAnsi: TDictionary<string, Boolean>;      // ClaveDeRuta -> su fuente es ANSI (EsAnsi)
    FConCodigo: TDictionary<string, Boolean>; // ClaveDeRuta -> trae codigo por un include (TraeCodigoIncluido)
    FDesde: UInt64;
    FDocsDeAntes: Integer;
    FMsDeDespues: Int64;
    FRutas: TList<string>;                   // los ficheros del indice, por numero
    FNumeros: TDictionary<string, Integer>;  // ClaveDeRuta -> su numero
    FNombres: TList<string>;                 // los nombres completos de los simbolos del indice (moniker), por numero
    FPorLinea: TDictionary<Int64, TArray<Integer>>; // de FBase.Usos: (Doc, Linea) -> los suyos
    FAlias: TArray<TAliasHomonimo>;          // los del nombre que se renombra (AnotaAlias)
    FBase: TCompilado;
    function Prepara: string;
    function TopeDeDcc(const AQue: string; out ATopeMs: Integer): string;
    function Corre(ATopeMs: Integer): TCompilado;
    function Mensajes(const ALineas: TArray<string>): TArray<TMensajeDeDcc>;
    function NumeroDe(const ARutaDeDcc: string): Integer;
    function LeeIndice(const AFichero: string): TArray<TUsoDeDcc>;
    function Destino(const AUso: TUsoDeDcc): TDestinoDeUso;
    function DelQueLoLleva(const AUso: TUsoDeDcc; const ANombre: string; var ADestino: TDestinoDeUso): Boolean;
    function AliasDe(const ACompleto: string): TArray<TAliasHomonimo>;
    function LoNuevo(const AAntes, AAhora: TCompilado): TArray<THallazgoDeDcc>;
    function Compara(out ANoSePudo: string): TArray<THallazgoDeDcc>;
    { La de despues: False y el motivo si no hay nada que mirar (no cabe, la niega su puerta, se corto) }
    function CompilaDespues(out AAhora: TCompilado; out ANoSePudo: string): Boolean;
    { El primer error de lo que dijo dcc, con su fichero y su linea }
    function PrimerError(const ADicho: TCompilado): string;
    { Si el fuente APath es ANSI y lleva algo que no es ASCII: dcc cuenta las columnas en los BYTES DEL FICHERO, y
      en uno asi no son los de UTF-8 }
    function EsAnsi(const APath: string): Boolean;
    { La columna de dcc de la columna UTF-16 ACol (0-based) de ALinea, linea de APath }
    function ColumnaDeDcc(const APath, ALinea: string; ACol: Integer): Integer;
    { Si APath, una unidad, trae CODIGO por un include: dcc apunta los usos del include en el documento de la unidad
      con el numero de linea de DENTRO del include, y chocan con las lineas de la unidad (rev5 de la 1.38, medido:
      se escribio la cabecera de un metodo de otra clase porque en su linea y su columna habia, en el include, un
      uso del nuestro). De una asi el indice no dice nada por su posicion: vale lo que dijo el motor }
    function TraeCodigoIncluido(const APath: string): Boolean;
  public
    { Compila el proyecto ADproj como esta, en su sitio. ADesde: el instante en que empezo la llamada que espera
      (Lsp.FormRender.EmpiezaLaEspera; 0 = sin plazo): a la compilacion se le da lo que le queda al cliente. El
      cerrojo de escritura lo toma y lo deja cada pasada, como un build. }
    constructor Create(const ADproj: string; ADesde: UInt64);
    destructor Destroy; override;
    { UNA pasada que se sabe que no cabe en lo que le queda al cliente no se lanza: '' si con AQuedaMs cabe una
      de AProyecto, o si de el no se sabe nada; si no, el motivo (AQue: que pasada). Lo sabe por lo que apunto
      ApuntaPasada: la ultima que acabo tardo mas que eso, o una se corto con ese plazo o con mas - y entonces
      solo se vuelve a intentar con mas del que ya no basto -. Sin esto, en un proyecto cuya compilacion no cabe
      en una llamada CADA rename gastaba el plazo entero del cliente en una pasada que se iba a cortar, y la de
      despues se lanzaba aunque la de antes ya hubiese tardado mas de lo que quedaba }
    class function NoCabeUnaPasada(const AProyecto, AQue: string; AQuedaMs: Int64): string; static;
    { Apunta una pasada de AProyecto: lo que tardo, y si se corto por su plazo. Una que acaba borra lo de las
      cortadas: lo que tarda es lo que se acaba de medir }
    class procedure ApuntaPasada(const AProyecto: string; AMs: Int64; ACortada: Boolean); static;
    { Por que no puede juzgar; '' si puede }
    property Motivo: string read FMotivo;
    { El .dproj que compila }
    property Proyecto: string read FProyecto;
    { Quien lo pidio decide que no juzga (su proyecto no compila lo que cambia): AMotivo pasa a ser el suyo, y
      Despues ya no compila }
    procedure NoJuzga(const AMotivo: string);
    { El proyecto no compilaba como estaba (Motivo, con su primer error): no hay con que comparar, pero si se puede
      decir si compila ahora }
    property NoCompilaba: Boolean read FNoCompilaba;
    { ...y eso: '' y True si compila; con su primer error, si no. ANoSePudo si no se pudo mirar }
    function CompilaAhora(out AError, ANoSePudo: string): Boolean;
    { Las declaraciones a las que va ANombre, escrito en la linea ALinea (0-based) de APath, columna ACol (0-based, UTF-16),
      cuyo texto es ATexto: una; ninguna si el indice no lo tiene (una rama que no se compila, un fichero que no es
      de este proyecto, un include); varias si no se sabe - dcc apunta los usos de un include a la unidad que lo
      incluye, con la linea del include, y dos pueden caer en el mismo sitio (medido); y el de un alias que se llama
      como lo que nombra puede ser de cualquiera de los dos (AnotaAlias, que va antes) -. Y solo las DE ESE NOMBRE: el
      uso de un alias (type TIdent = Integer) dcc lo manda al tipo de detras, y tomarlo por la declaracion del alias
      quitaba de lo que se cambia una fila suya - al tipo de la RTL, "de fuera" - o traia las de otro alias del mismo
      tipo (tercera pasada de revisores de la 1.38, medido; y la matriz del motor, roja en tipo_alias): de ese nombre
      no dice nada, y vale lo que dijo el motor. El de la cabecera de un metodo, por su clase (DelQueLoLleva); y el de
      un tipo con su unidad delante (UHA.TPieza), tambien por donde empieza, que es donde dcc lo apunta }
    function DestinosDe(const APath: string; ALinea, ACol: Integer; const ATexto, ANombre: string): TArray<TDestinoDeUso>;
    procedure AnotaAlias(const APath: string; ALinea, ACol: Integer; const ATexto, ANombre: string);
    { La columna UTF-16 (0-based) de ALinea, linea de APath, que es la columna AColDeDcc del compilador: dcc cuenta
      en los BYTES DEL FICHERO - con una letra acentuada delante, en un fuente ANSI la columna es una menos que en
      el mismo en UTF-8 (medido el 25-dic-2026, rev5 de la 1.38: un uso asi no se encontraba) -. La inversa de la
      que usa DestinosDe: las dos, aqui }
    function ColumnaDeTexto(const APath, ALinea: string; AColDeDcc: Integer): Integer;
    { TODOS los usos que dcc compila y van a una de ADestinos: la lista de quien renombra es la del compilador, no
      solo lo que el motor llego a mirar. Lo de un include sale con el fichero de su unidad y la linea del include:
      quien la use comprueba que en ese sitio esta el nombre }
    function UsosQueVanA(const ADestinos: TArray<TDestinoDeUso>): TArray<TSitioDeUso>;
    { Con el cambio YA ESCRITO: compila otra vez y dice lo que cambia respecto a como estaba; nada = el cambio es
      bueno. ANoSePudo: el motivo si no se pudo juzgar (y entonces no dice nada del cambio) }
    function Despues(out ANoSePudo: string): TArray<THallazgoDeDcc>;
    { Si dcc ha compilado APath: uno de otra plataforma, o que el proyecto no usa, no esta en el indice y nada dice de el }
    function LoCompila(const APath: string): Boolean;
    { Los fuentes que dcc ha compilado (los de LoCompila), tambien los de fuera: el que llama se queda con los suyos }
    function LosQueCompila: TArray<string>;
    { Lo que tardo la pasada de antes, y la de despues }
    function MsDeAntes: Int64;
    function MsDeDespues: Int64;
  end;

implementation

uses
  System.Classes,
  System.Diagnostics,
  System.IOUtils,
  System.StrUtils,
  System.JSON.Readers,
  System.JSON.Types,
  System.RegularExpressions,
  System.JSON,
  Lsp.BuildRunner,   // RunMsBuild (EL lanzador de msbuild), PartesDelMensaje
  Lsp.Casa,          // NuevaCarpetaEnCasa
  Lsp.Client,        // UriToPath, ColumnaAlMotor
  Lsp.Codificacion,  // EncKindOf, BytesEnAnsi, IsAscii: la codificacion que el fuente tiene en disco
  Lsp.Discovery,
  Lsp.Dproj,         // FuentePrincipalDe, CarpetaDelDproj
  Lsp.Extensiones,   // EsDproj
  Lsp.FormRender,    // PlazoDelCliente: el reloj de lo que espera el cliente
  Lsp.Guard,         // BorraArbol, CrearCarpeta
  Lsp.Lineas,
  Lsp.NetDrives,     // SinBarraFinal, ConBarrasDeWindows
  Lsp.Pascal,        // SinMayusculas
  Lsp.ProjectUnits,  // IncludesConCodigo
  Lsp.Puertas,
  Lsp.Rutas,
  Lsp.Texts;

const
  COMPILA_SUB = 'compila'; // lo que escribe dcc, en el temporal del servidor
  EXT_INDICE = '.lsif';
  OPCION_DEL_INDICE = '--lsif'; // la opcion de dcc que escribe el indice
  // un dcc que no acaba (cuatro minutos): no es una espera, es el tope de un proceso colgado cuando nadie espera
  TOPE_DE_DCC_MS = 240000;

constructor TJuezCompilador.Create(const ADproj: string; ADesde: UInt64);
begin
  inherited Create;
  FProyecto := ADproj;
  FDesde := ADesde;
  FRutas := TList<string>.Create;
  FNumeros := TDictionary<string, Integer>.Create;
  FNombres := TList<string>.Create;
  FPorLinea := TDictionary<Int64, TArray<Integer>>.Create;
  FAnsi := TDictionary<string, Boolean>.Create;
  FConCodigo := TDictionary<string, Boolean>.Create;
  try
    FMotivo := Prepara;
  except
    on E: Exception do
      FMotivo := E.Message;
  end;
end;

destructor TJuezCompilador.Destroy;
begin
  if FCasa <> '' then
    try
      BorraArbol(FCasa); // sin cruzar enlaces: ver Lsp.Guard
    except
      // limpiar no tumba la respuesta: lo que quede lo purga el arranque
    end;
  FConCodigo.Free;
  FAnsi.Free;
  FPorLinea.Free;
  FNombres.Free;
  FNumeros.Free;
  FRutas.Free;
  inherited;
end;

procedure TJuezCompilador.NoJuzga(const AMotivo: string);
begin
  if FMotivo = '' then
    FMotivo := AMotivo;
end;


class constructor TJuezCompilador.Create;
begin
  FLoQueTardan := TDictionary<string, TLoQueTarda>.Create;
end;

class destructor TJuezCompilador.Destroy;
begin
  FLoQueTardan.Free;
end;

class procedure TJuezCompilador.ApuntaPasada(const AProyecto: string; AMs: Int64; ACortada: Boolean);
var
  Sabido: TLoQueTarda;
begin
  TMonitor.Enter(FLoQueTardan);
  try
    if not FLoQueTardan.TryGetValue(ClaveDeRuta(AProyecto), Sabido) then
      Sabido := Default(TLoQueTarda);
    if not ACortada then
    begin
      Sabido.Tarda := AMs;
      Sabido.NoAcaboEn := 0;
    end
    else if AMs > Sabido.NoAcaboEn then
      // (una cortada con menos plazo que otra no dice nada nuevo)
      Sabido.NoAcaboEn := AMs;
    FLoQueTardan.AddOrSetValue(ClaveDeRuta(AProyecto), Sabido);
  finally
    TMonitor.Exit(FLoQueTardan);
  end;
end;

class function TJuezCompilador.NoCabeUnaPasada(const AProyecto, AQue: string; AQuedaMs: Int64): string;
var
  Sabido: TLoQueTarda;
  Hay: Boolean;
begin
  Result := '';
  TMonitor.Enter(FLoQueTardan);
  try
    Hay := FLoQueTardan.TryGetValue(ClaveDeRuta(AProyecto), Sabido);
  finally
    TMonitor.Exit(FLoQueTardan);
  end;
  if not Hay then
    Exit;
  if AQuedaMs <= Sabido.NoAcaboEn then
    Result := MsgFmt(SF_JUEZ_NO_CUPO_FMT, [AQue, Sabido.NoAcaboEn div 1000, AQuedaMs div 1000])
  else if AQuedaMs < Sabido.Tarda then
    Result := MsgFmt(SF_JUEZ_NO_CABE_FMT, [AQue, (Sabido.Tarda + 999) div 1000, AQuedaMs div 1000]);
end;

{ Lo que se le da a dcc: lo que le queda al cliente (sin plazo, el tope de un proceso colgado). El motivo si ya no
  le queda nada, o si se sabe que con eso una pasada de este proyecto no cabe (NoCabeUnaPasada): no se lanza }
function TJuezCompilador.TopeDeDcc(const AQue: string; out ATopeMs: Integer): string;
begin
  ATopeMs := TOPE_DE_DCC_MS;
  if FDesde = 0 then
    Exit('');
  var Queda: Integer;
  Result := PlazoDelCliente(FDesde, SF_JUEZ_SIN_TIEMPO_FMT, AQue, Queda);
  if Result = '' then
    Result := NoCabeUnaPasada(FProyecto, AQue, Queda);
  if (Result = '') and (Queda < ATopeMs) then
    ATopeMs := Queda;
end;

{ La puerta del build y el proyecto compilado como esta. '' o el motivo }
function TJuezCompilador.Prepara: string;
begin
  if not EsDproj(FProyecto) or not FileExists(FProyecto) then
    Exit(MsgText(SF_JUEZ_SIN_PROYECTO));
  FCarpetaDcc := SinBarraFinal(CarpetaDelDproj(FProyecto));
  FCasa := NuevaCarpetaEnCasa(COMPILA_SUB);
  CrearCarpeta(FCasa);
  var Tope: Integer;
  Result := TopeDeDcc(MsgText(SF_JUEZ_LA_DE_ANTES), Tope);
  if Result <> '' then
    Exit;
  FBase := Corre(Tope);
  FDocsDeAntes := FRutas.Count;
  // no se lanzo: lo que niega la puerta del build (o lo que le falta a esta maquina para compilar) lo dice quien
  // compila, con las palabras que daria delphi_build
  if FBase.Negado <> '' then
    Exit(MsgFmt(SF_JUEZ_PUERTA_FMT, [FBase.Negado]));
  if FBase.Cortado then
    Exit(MsgFmt(SF_JUEZ_NO_ACABO_FMT, [(FBase.Ms + 999) div 1000]));
  if FBase.Codigo <> 0 then
  begin
    FNoCompilaba := True;
    Exit(MsgFmt(SF_JUEZ_NO_COMPILABA_FMT, [PrimerError(FBase)]));
  end;
  if Length(FBase.Usos) = 0 then
    Exit(MsgText(SF_JUEZ_SIN_INDICE));
end;

function TJuezCompilador.PrimerError(const ADicho: TCompilado): string;
begin
  for var M in ADicho.Mensajes do
    if CharInSet(M.Codigo[1], ['E', 'F']) then
    begin
      // el fichero, con su nombre de verdad: dcc lo dice en minusculas, y es el que el agente pega en la llamada siguiente
      var Fichero := (if M.Path <> '' then TPath.GetFileName(M.Path) else M.Nombre);
      Exit((if Fichero <> '' then Fichero + '(' + IntToStr(M.Linea + 1) + ') ' else '') + M.Codigo + ' ' + M.Texto);
    end;
  Result := '';
end;

{ Una compilacion del proyecto donde esta, por EL lanzador de msbuild (Lsp.BuildRunner.RunMsBuild, el de
  delphi_build), APARTE: todo lo que escribe va a una carpeta de la casa que nace vacia }
function TJuezCompilador.Corre(ATopeMs: Integer): TCompilado;
begin
  Result := Default(TCompilado);
  // (una de descarga dentro de la del juez: BorraArbol la admite, y no se queda hasta el final)
  var Salida := NuevaCarpetaDescarga(FCasa);
  CrearCarpeta(Salida);
  var Reloj := TStopwatch.StartNew;
  var Lineas: TArray<string> := nil;
  var Indice := '';
  var Dijo: TJSONObject := nil;
  var Cola: Int64 := 0; // lo que espero su turno (queuedMs)
  try
    try
      // la plataforma y la configuracion, las de SU build ('': las seleccionadas en el proyecto), sin perfil ni
      // SDK pedidos: un delphi_build sin mas. Lo que su puerta niegue lo lanza, con su motivo
      Dijo := RunMsBuild(FProyecto, '', '', '', '', '', ATopeMs, '', '', '', nil, Salida, OPCION_DEL_INDICE);
      Result.Codigo := Cardinal(Dijo.GetValue<Integer>('exitCode', 1));
      // lo que tardo en COMPILAR, que lo dice quien compila: sin lo que espero su turno detras de otro build. Con
      // el reloj de aqui, la cola contaba como compilacion: un proyecto de 2 s quedaba apuntado como de 60, y ya
      // no se le lanzaba ninguna pasada hasta reiniciar el servicio (segunda pasada de revisores de la 1.38)
      Result.Ms := Dijo.GetValue<Int64>('durationMs', Reloj.ElapsedMilliseconds);
      Cola := Dijo.GetValue<Int64>('queuedMs', 0);
      // lo que dijo, como lo clasifica msbuild: sus errores y sus avisos
      for var Clave in ['errors', 'warnings'] do
        if Dijo.GetValue(Clave) is TJSONArray then
          for var V in TJSONArray(Dijo.GetValue(Clave)) do
            Lineas := Lineas + [V.Value];
      // el indice, por su nombre: el de la fuente principal de ESE build, en la carpeta de salida (no se lista: el
      // listador de la casa de las tools solo ensena lo que la sesion lee, y esta carpeta es del servidor)
      Indice := TPath.Combine(Salida, TPath.GetFileNameWithoutExtension(FuentePrincipalDelBuild(
        TPath.GetFullPath(FProyecto), Dijo.GetValue<string>('platform', ''), Dijo.GetValue<string>('config', ''))) +
        EXT_INDICE);
    except
      on E: Exception do
      begin
        Result.Codigo := 1;
        // (una ruta de la casa del servidor no se ensena: con un $(TEMP) en el search path la puerta la nombraba)
        Result.Negado := E.Message.Replace(FCasa, '$(TEMP)', [rfReplaceAll, rfIgnoreCase]);
      end;
    end;
  finally
    Dijo.Free;
  end;
  if Result.Negado <> '' then
    Result.Ms := Reloj.ElapsedMilliseconds;
  // (cortada: no acabo, y compilando gasto el plazo que le quedaba tras su turno)
  Result.Cortado := (Result.Negado = '') and (Result.Codigo <> 0) and (Result.Ms >= ATopeMs - Cola);
  // lo que tarda este proyecto, para la proxima pasada (NoCabeUnaPasada): la que acabo de compilar, o la que se
  // corto. Una que fallo antes de acabar no dice lo que tarda una entera
  if (Result.Negado = '') and (Result.Cortado or (Result.Codigo = 0)) then
    ApuntaPasada(FProyecto, Result.Ms, Result.Cortado);
  if (Indice <> '') and FileExists(Indice) then
    Result.Usos := LeeIndice(Indice);
  Result.Mensajes := Mensajes(Lineas);
  try
    BorraArbol(Salida);
  except
    // lo que quede se va con la casa
  end;
end;

{ El nombre de un fichero sin su carpeta, sin la RTL: TPath.GetFileName lanza con un caracter que no cabe en una
  ruta, y lo que dice el compilador puede traerlo (P<>.dll: esa excepcion nombraba una carpeta de la casa; rev7 de
  la 1.38) }
function NombreSolo(const ARuta: string): string;
begin
  var Ruta := ConBarrasDeWindows(ARuta);
  Result := Ruta.Substring(Ruta.LastIndexOf('\') + 1);
end;

{ Los errores y los avisos de lo que dijo el compilador (ALineas, como las clasifica msbuild). Los hints no: no
  dicen que algo cambie }
function TJuezCompilador.Mensajes(const ALineas: TArray<string>): TArray<TMensajeDeDcc>;
begin
  Result := [];
  // por EL lector de los mensajes de dcc (Lsp.BuildRunner.PartesDelMensaje): su codigo, su fichero, su linea y su
  // texto; sin fichero si es del programa entero
  for var L in ALineas do
  begin
    var Codigo, Fichero, Texto: string;
    var Numero: Integer;
    if not PartesDelMensaje(L.Trim, Codigo, Fichero, Texto, Numero) or Codigo.StartsWith('H') then
      Continue;
    var N := Default(TMensajeDeDcc);
    N.Linea := Numero - 1;
    N.Codigo := Codigo;
    // (una ruta de la casa del servidor - la carpeta de salida - no se ensena: queda el nombre del fichero)
    N.Texto := Texto;
    var DeLaCasa := TRegEx.Matches(N.Texto, '[^''"\s]*' + TRegEx.Escape(TPath.GetFileName(FCasa)) + '[^''"\s]*',
      [roIgnoreCase]);
    for var K := DeLaCasa.Count - 1 downto 0 do
      N.Texto := Copy(N.Texto, 1, DeLaCasa[K].Index - 1) + NombreSolo(DeLaCasa[K].Value) +
        Copy(N.Texto, DeLaCasa[K].Index + DeLaCasa[K].Length, MaxInt);
    // por su nombre: dcc corta por delante una ruta larga (C3 de la 1.29.2). El fichero de verdad, si solo uno de
    // los que dcc compila se llama asi
    N.Nombre := SinMayusculas(NombreSolo(Fichero));
    var Cuantos := 0;
    if N.Nombre <> '' then
      for var F in FRutas do
        if SameFileName(TPath.GetFileName(F), N.Nombre) then
        begin
          N.Path := F;
          Inc(Cuantos);
        end;
    if Cuantos > 1 then
      N.Path := '';
    Result := Result + [N];
  end;
end;

{ El numero de un fichero del indice. dcc lo nombra desde SU carpeta (../Lib/U.pas) o entero si es de otra unidad }
function TJuezCompilador.NumeroDe(const ARutaDeDcc: string): Integer;
begin
  var Ruta := RutaDesde(FCarpetaDcc, ARutaDeDcc);
  if Ruta = '' then
    Ruta := ARutaDeDcc;
  if not FNumeros.TryGetValue(ClaveDeRuta(Ruta), Result) then
  begin
    Result := FRutas.Add(Ruta);
    FNumeros.Add(ClaveDeRuta(Ruta), Result);
  end;
end;

{ Los usos de un indice LSIF (JSON, un objeto por linea): cada range con su documento (contains) y su declaracion
  (next, textDocument/definition, item). Por EL lector de JSON de la RTL, sin subirlo entero: 53 MB en 0,7 s y 16 MB
  de memoria (medido con el del servidor) }
function TJuezCompilador.LeeIndice(const AFichero: string): TArray<TUsoDeDcc>;
var
  Linea, Col, Doc, Siguiente, Definicion, Sitio: TArray<Integer>; // por el id del vertice; -1 = nada
  MonikerDe, EsImport: TArray<Integer>; // el moniker de un resultSet, y si el de ese id es de un simbolo importado (1)
  NombreDe: TArray<Integer>;            // ...y su nombre (FNombres)
  Extra: TList<TPair<Integer, Integer>>; // (definicion, sitio): de una con mas de un sitio, los de detras
  EnV: TList<Integer>;
  Id, DeV, AV, L, C, Hondo: Integer;
  Clave, Grupo, Etiqueta, Uri, Clase, Moniker: string;

  procedure Pon(var A: TArray<Integer>; I, V: Integer);
  begin
    if I < 0 then
      Exit;
    if I > High(A) then
    begin
      var De := Length(A);
      SetLength(A, (I + 1) * 2);
      for var K := De to High(A) do
        A[K] := -1;
    end;
    A[I] := V;
  end;

  function Lee(const A: TArray<Integer>; I: Integer): Integer;
  begin
    Result := (if (I >= 0) and (I <= High(A)) then A[I] else -1);
  end;

  procedure Apunta;
  begin
    if Etiqueta = 'range' then
    begin
      Pon(Linea, Id, L);
      Pon(Col, Id, C);
    end
    else if Etiqueta = 'document' then
      Pon(Doc, Id, NumeroDe(TLspClient.UriToPath(Uri)))
    else if Etiqueta = 'next' then
      Pon(Siguiente, DeV, AV)
    else if Etiqueta = 'textDocument/definition' then
      Pon(Definicion, DeV, AV)
    else if Etiqueta = 'moniker' then
    begin
      // (el vertice y la arista se llaman igual: la arista lleva de quien sale)
      if DeV >= 0 then
        Pon(MonikerDe, DeV, AV)
      else
      begin
        Pon(EsImport, Id, Ord(Clase = 'import'));
        if Moniker <> '' then
          Pon(NombreDe, Id, FNombres.Add(Moniker));
      end;
    end
    else if Etiqueta = 'contains' then
      for var V in EnV do
        Pon(Doc, V, Lee(Doc, DeV))
    else if Etiqueta = 'item' then
      for var V in EnV do
        if Lee(Sitio, DeV) < 0 then
          Pon(Sitio, DeV, V)
        else
          Extra.Add(TPair<Integer, Integer>.Create(DeV, V));
  end;

begin
  Result := [];
  Extra := TList<TPair<Integer, Integer>>.Create;
  EnV := TList<Integer>.Create;
  var Flujo := AbreParaLeer(AFichero, [ltTemporal]);
  var Texto := TStreamReader.Create(Flujo, TEncoding.UTF8, False, 1 shl 20);
  var J := TJsonTextReader.Create(Texto);
  try
    J.SupportMultipleContent := True;
    Hondo := 0;
    while J.Read do
      case J.TokenType of
        TJsonToken.StartObject:
          begin
            Inc(Hondo);
            if Hondo = 1 then
            begin
              Id := -1;
              DeV := -1;
              AV := -1;
              L := -1;
              C := -1;
              Grupo := '';
              Etiqueta := '';
              Uri := '';
              Clase := '';
              Moniker := '';
              EnV.Clear;
            end
            else
              Grupo := Clave; // start, end, result
          end;
        TJsonToken.EndObject:
          begin
            if Hondo = 1 then
              Apunta;
            Dec(Hondo);
          end;
        TJsonToken.PropertyName:
          Clave := J.Value.AsString;
        TJsonToken.String:
          if Hondo = 1 then
            if Clave = 'label' then
              Etiqueta := J.Value.AsString
            else if Clave = 'uri' then
              Uri := J.Value.AsString
            else if Clave = 'kind' then
              Clase := J.Value.AsString
            else if Clave = 'identifier' then
              Moniker := J.Value.AsString;
        TJsonToken.Integer:
          begin
            var V := Integer(J.Value.AsInt64);
            if Hondo = 1 then
            begin
              if Clave = 'id' then
                Id := V
              else if Clave = 'outV' then
                DeV := V
              else if Clave = 'inV' then
                AV := V
              else if Clave = 'inVs' then
                EnV.Add(V);
            end
            else if (Hondo = 2) and (Grupo = 'start') then
              if Clave = 'line' then
                L := V
              else if Clave = 'character' then
                C := V;
          end;
      end;

    var N := 0;
    SetLength(Result, Length(Linea) + Extra.Count);
    // las DECLARACIONES: los rangos a los que va algun uso
    var EsDeclaracion: TArray<Boolean>;
    SetLength(EsDeclaracion, Length(Linea));
    for var S in Sitio do
      if (S >= 0) and (S <= High(EsDeclaracion)) then
        EsDeclaracion[S] := True;
    for var E in Extra do
      if (E.Value >= 0) and (E.Value <= High(EsDeclaracion)) then
        EsDeclaracion[E.Value] := True;
    var DeExtra := TDictionary<Integer, TArray<Integer>>.Create;
    try
      for var E in Extra do
      begin
        var Ya: TArray<Integer>;
        if not DeExtra.TryGetValue(E.Key, Ya) then
          Ya := nil;
        DeExtra.AddOrSetValue(E.Key, Ya + [E.Value]);
      end;
      for var I := 0 to High(Linea) do
      begin
        if (Linea[I] < 0) or (Lee(Doc, I) < 0) then
          Continue;
        var U: TUsoDeDcc;
        U.Doc := Doc[I];
        U.Linea := Linea[I];
        U.Col := Col[I];
        var Conjunto := Lee(Siguiente, I);
        var D := Lee(Definicion, Conjunto);
        if D < 0 then
          D := Lee(Definicion, I);
        var S := Lee(Sitio, D);
        // A DONDE VA, solo si dcc lo dice. Un rango sin nada detras no es un uso de nada que se sepa: lo son un tipo
        // o una rutina del propio compilador (Integer, Length), una llamada por una interfaz, el campo de una
        // generica por una instancia, la clausula de resolucion de un metodo... y lo que NO SE COMPILA (la otra rama
        // de un IFDEF). Darlo por "de fuera" resolvia como otro simbolo un uso en codigo sin compilar, y el rename se
        // aplicaba dejandolo atras (medido el 25-dic-2026 volcando el indice: P2 de test_por_que_sin_verificar_138
        // y la matriz del motor). Tres cosas dicen algo: una definicion; ser el mismo una DECLARACION a la que van
        // otros usos (va a si mismo); y un simbolo importado (moniker import: el de una unidad que el proyecto no
        // compila desde su fuente), que es "de fuera"
        if S < 0 then
          if EsDeclaracion[I] then
            S := I
          else if Lee(EsImport, Lee(MonikerDe, Conjunto)) <> 1 then
            Continue;
        U.DestDoc := Lee(Doc, S);
        U.DestLinea := (if U.DestDoc >= 0 then Lee(Linea, S) else -1);
        U.DestCol := (if U.DestDoc >= 0 then Lee(Col, S) else -1);
        U.DestNombre := Lee(NombreDe, Lee(MonikerDe, Conjunto));
        if N > High(Result) then
          SetLength(Result, (N + 1) * 2);
        Result[N] := U;
        Inc(N);
        var Mas: TArray<Integer>;
        if DeExtra.TryGetValue(D, Mas) then
          for var X in Mas do
          begin
            U.DestDoc := Lee(Doc, X);
            U.DestLinea := Lee(Linea, X);
            U.DestCol := Lee(Col, X);
            if N > High(Result) then
              SetLength(Result, (N + 1) * 2);
            Result[N] := U;
            Inc(N);
          end;
      end;
    finally
      DeExtra.Free;
    end;
    SetLength(Result, N);
  finally
    J.Free;
    Texto.Free;
    Flujo.Free;
    EnV.Free;
    Extra.Free;
  end;
end;

{ Como se llama el simbolo de un nombre completo del indice, '<proyecto o *>/Unidad.Clase.Miembro': su ultimo tramo, sin
  lo que lleve detras (los parametros de tipo de una generica: TGen`1) }
function NombreDelSimbolo(const ACompleto: string): string;
begin
  Result := UltimoTrozo(ACompleto.Substring(ACompleto.LastIndexOf('/') + 1));
  var Hasta := 0;
  while (Hasta < Length(Result)) and EsCaracterDeIdent(Result[Hasta + 1]) do
    Inc(Hasta);
  SetLength(Result, Hasta);
end;

{ Lo que lleva delante, con sus puntos y sin espacios, el identificador de la columna ACol (0-based) de ALinea: 'Una.Dos'
  de Una.Dos.TPieza; AInicio, la columna donde empieza. '' si no lleva nada, o si algo de delante no es un nombre (el
  '>' de una generica, un parentesis, un comentario): no se sabe donde empieza }
function LoQueLoCalifica(const ALinea: string; ACol: Integer; out AInicio: Integer): string;
var
  K: Integer; // el caracter que se mira (1-based)

  procedure SaltaBlancos;
  begin
    while (K > 0) and CharInSet(ALinea[K], [' ', #9]) do
      Dec(K);
  end;

begin
  Result := '';
  AInicio := -1;
  K := ACol;
  if (K < 1) or (K > Length(ALinea)) then
    Exit;
  while True do
  begin
    if (K > 0) and (ALinea[K] = '&') then
      Dec(K);
    SaltaBlancos;
    if (K < 1) or (ALinea[K] <> '.') then
      Exit;
    Dec(K);
    SaltaBlancos;
    var Inicio := InicioDelIdentificador(ALinea, K);
    if Inicio > K then
      Exit('');
    Result := Copy(ALinea, Inicio, K - Inicio + 1) + IfThen(Result <> '', '.') + Result;
    AInicio := Inicio - 1;
    K := AInicio;
  end;
end;

{ Si ACompleto, un nombre completo del indice, es el que esta escrito AEscrito ('Una.Dos.TPieza'): entero, o sin el
  espacio de nombres que le pone el proyecto (Dos.TPieza) }
function EsElEscrito(const ACompleto, AEscrito: string): Boolean;
begin
  var Suyo := '.' + Cualificador(ACompleto.Substring(ACompleto.LastIndexOf('/') + 1)) + '.' + NombreDelSimbolo(ACompleto);
  Result := (Length(Suyo) > Length(AEscrito)) and
    MismoIdentificador(Suyo.Substring(Length(Suyo) - Length(AEscrito) - 1), '.' + AEscrito);
end;

{ La cabecera de un metodo dcc la apunta ENTERA ('TFoo.Pinta'), desde la columna de su clase, y la manda al metodo; de la
  clase sola no dice nada. Lo dice el nombre completo del metodo ('P/UHomoB.TFoo.Pinta'): si uno de sus tramos de
  delante es ANombre, ADestino es el de ese, a donde van los usos que llevan ese nombre completo. Medido el
  25-dic-2026 volcando el indice (homonimas en dos unidades, genericas con otra del mismo nombre, unidades con
  punto). Sin esto, una clase no se podia renombrar si otra unidad del proyecto tenia una del mismo nombre con un
  metodo: su cabecera se quedaba sin juez (RENAME-017) }
function TJuezCompilador.DelQueLoLleva(const AUso: TUsoDeDcc; const ANombre: string; var ADestino: TDestinoDeUso): Boolean;
begin
  Result := False;
  var Suyo := Cualificador(FNombres[AUso.DestNombre]);
  while (Suyo <> '') and not MismoIdentificador(NombreDelSimbolo(Suyo), ANombre) do
    Suyo := Cualificador(Suyo);
  if Suyo = '' then
    Exit;
  for var U in FBase.Usos do
    if (U.DestNombre >= 0) and (U.DestDoc >= 0) and (FNombres[U.DestNombre] = Suyo) then
    begin
      ADestino := Destino(U);
      Exit(True);
    end;
end;

{ Si un uso es la declaracion de aquello a lo que va }
function EsSuDeclaracion(const AUso: TUsoDeDcc): Boolean;
begin
  Result := (AUso.DestDoc = AUso.Doc) and (AUso.DestLinea = AUso.Linea) and (AUso.DestCol = AUso.Col);
end;

{ Lo que declara ANombre en la columna ACol de la linea ALinea (0-based) de APath, cuyo texto es ATexto - quien renombra
  sabe por el motor que ahi se declara -: si es un alias que se llama COMO lo que nombra (type TPieza = UA.TPieza;, el de una
  unidad de fachada; TStringList = System.Classes.TStringList), se apunta. De esos dcc no distingue los usos: en una declaracion
  (X: TPieza) los manda a lo de DETRAS, con su nombre, que es el mismo - el filtro por el nombre (DestinosDe) no lo ve -, y en
  una expresion (TPieza.Create), al alias (medido el 26-dic-2026 volcando el indice: una clase, un record, un enumerado, una
  interfaz, una generica cerrada y un tipo de Delphi). Sin esto se renombraba a medias y no compilaba (cuarta pasada de
  revisores de la 1.38; la 1.37.0 se negaba). Con otra cosa tras el '=' - class(UA.TPieza), type UA.TPieza, ^UA.TPieza - es
  otro tipo, y dcc no los confunde. Con una directiva en medio (un $IFDEF que elige) no se sabe cual vale: se toma por
  alias, que es lo que no afirma nada }
procedure TJuezCompilador.AnotaAlias(const APath: string; ALinea, ACol: Integer; const ATexto, ANombre: string);
const
  // las unidades (o la clase de fuera) que lleve delante, con sus puntos
  DELANTE = '((?:[^\s=.;<>()^,:]+\s*\.\s*)*)';
begin
  // (un '=' detras, o nada: puede seguir en otra linea. Sin leer el fichero, que son todas las tocayas)
  var Fin := ACol + Length(ANombre);
  var Detras := CodigoPascal(ATexto.Substring(Fin)).TrimLeft;
  if (Detras <> '') and (Detras[1] <> '=') then
    Exit;
  try
    var Enc: string;
    var Texto := PatchLoadText(APath, Enc);
    var Crudas := SplitToLines(Texto);
    var Codigo := SplitToLines(CodigoPascal(Texto));
    var Directivas := SplitToLines(VistaPascal(Texto, [cpDirectiva]));
    if ALinea > High(Codigo) then
      Exit;
    var Suya := Codigo[ALinea].Substring(Fin);
    var Elige := Directivas[ALinea].Substring(Fin);
    var L := ALinea;
    while (Pos(';', Suya) = 0) and (L < High(Codigo)) do
    begin
      Inc(L);
      Suya := Suya + ' ' + Codigo[L];
      Elige := Elige + Directivas[L];
    end;
    Suya := Suya.Split([';'])[0];
    var Nombre := PatronIdentEntero(ANombre) + '(?!\s*\.)';
    var Hay: TArray<string> := [];
    var M := TRegEx.Match(Suya, '^\s*=\s*' + DELANTE + Nombre, [roIgnoreCase]);
    if M.Success then
      Hay := [M.Groups[1].Value]
    else if Suya.TrimLeft.StartsWith('=') and (Elige.Trim <> '') then
      for var Uno in TRegEx.Matches(Suya, DELANTE + Nombre, [roIgnoreCase]) do
        Hay := Hay + [Uno.Groups[1].Value];
    for var Q in Hay do
    begin
      var A: TAliasHomonimo;
      A.Donde.Path := APath;
      A.Donde.Linea := ALinea;
      A.Donde.Col := ColumnaDeDcc(TPath.GetFullPath(APath), Crudas[ALinea], ACol);
      A.Donde.Nombre := ANombre;
      A.Nombre := TPath.GetFileNameWithoutExtension(APath) + '.' + ANombre;
      A.DeQuien := TRegEx.Replace(Q, '[\s&]', '') + ANombre;
      FAlias := FAlias + [A];
    end;
  except
    // uno que no se deja leer: vale lo que diga dcc
  end;
end;

{ Los alias apuntados (AnotaAlias) de lo que se llama ACompleto en el indice, y los de esos alias: de los que dcc podria
  estar hablando cuando lo dice }
function TJuezCompilador.AliasDe(const ACompleto: string): TArray<TAliasHomonimo>;
begin
  Result := nil;
  var Suyo: TArray<Boolean>;
  SetLength(Suyo, Length(FAlias));
  var De: TArray<string> := [ACompleto];
  var N := 0;
  while N <= High(De) do
  begin
    for var K := 0 to High(FAlias) do
      if not Suyo[K] and EsElEscrito(De[N], FAlias[K].DeQuien) then
      begin
        Suyo[K] := True;
        De := De + [FAlias[K].Nombre];
        Result := Result + [FAlias[K]];
      end;
    Inc(N);
  end;
end;

function TJuezCompilador.Destino(const AUso: TUsoDeDcc): TDestinoDeUso;
begin
  Result.Path := (if AUso.DestDoc >= 0 then FRutas[AUso.DestDoc] else '');
  Result.Linea := AUso.DestLinea;
  Result.Col := AUso.DestCol;
  Result.Nombre := (if AUso.DestNombre >= 0 then NombreDelSimbolo(FNombres[AUso.DestNombre]) else '');
end;

function TJuezCompilador.EsAnsi(const APath: string): Boolean;
begin
  var Clave := ClaveDeRuta(APath);
  if FAnsi.TryGetValue(Clave, Result) then
    Exit;
  Result := False;
  try
    var Enc: string;
    var Texto := PatchLoadText(APath, Enc);
    // (uno de solo ASCII cuenta igual de las dos maneras)
    Result := (EncKindOf(Enc) = ekAnsi) and not IsAscii(Texto);
  except
    // uno que no se deja leer: como hasta ahora, en UTF-8
  end;
  FAnsi.Add(Clave, Result);
end;

function TJuezCompilador.ColumnaDeDcc(const APath, ALinea: string; ACol: Integer): Integer;
begin
  if (ACol <= 0) or not EsAnsi(APath) then
    Exit(TLspClient.ColumnaAlMotor(ALinea, ACol));
  // (EL codificador de la casa, con la pagina ANSI que mide la maquina)
  Result := BytesEnAnsi(Copy(ALinea, 1, ACol));
end;

function TJuezCompilador.ColumnaDeTexto(const APath, ALinea: string; AColDeDcc: Integer): Integer;
begin
  if (AColDeDcc <= 0) or not EsAnsi(APath) then
    Exit(TLspClient.ColumnaDelMotor(ALinea, AColDeDcc));
  // los caracteres de delante cuyos bytes, en la pagina ANSI, suman esa columna
  Result := 0;
  var Bytes := 0;
  while (Result < Length(ALinea)) and (Bytes < AColDeDcc) do
  begin
    Inc(Bytes, BytesEnAnsi(ALinea[Result + 1]));
    Inc(Result);
  end;
  // (lo que pasa del final de la linea sigue pasando lo mismo, como ColumnaDelMotor)
  if Bytes < AColDeDcc then
    Inc(Result, AColDeDcc - Bytes);
end;

function TJuezCompilador.TraeCodigoIncluido(const APath: string): Boolean;
begin
  var Clave := ClaveDeRuta(APath);
  if FConCodigo.TryGetValue(Clave, Result) then
    Exit;
  // por EL lector de los includes con codigo (Lsp.ProjectUnits, el del aviso LSP-051 del lint)
  Result := Length(IncludesConCodigo(APath, FProyecto)) > 0;
  FConCodigo.Add(Clave, Result);
end;

function TJuezCompilador.DestinosDe(const APath: string; ALinea, ACol: Integer;
  const ATexto, ANombre: string): TArray<TDestinoDeUso>;
var
  Van: TArray<TDestinoDeUso>;

  procedure Entra(const ADestino: TDestinoDeUso);
  begin
    for var X in Van do
      if (X.Path = ADestino.Path) and (X.Linea = ADestino.Linea) and (X.Col = ADestino.Col) then
        Exit;
    Van := Van + [ADestino];
  end;

begin
  Result := [];
  if (FMotivo <> '') or TraeCodigoIncluido(TPath.GetFullPath(APath)) then
    Exit;
  if FPorLinea.Count = 0 then
    for var I := 0 to High(FBase.Usos) do
    begin
      var K := (Int64(FBase.Usos[I].Doc) shl 32) or Int64(FBase.Usos[I].Linea);
      var Ya: TArray<Integer>;
      if not FPorLinea.TryGetValue(K, Ya) then
        Ya := nil;
      FPorLinea.AddOrSetValue(K, Ya + [I]);
    end;
  // el suyo, si dcc lo compila desde su fuente: lo de un include va apuntado a su unidad, y no se sabe de cual
  var Doc: Integer;
  var Suyos: TArray<Integer>;
  if not FNumeros.TryGetValue(ClaveDeRuta(TPath.GetFullPath(APath)), Doc) or (Doc >= FDocsDeAntes) or
     not FPorLinea.TryGetValue((Int64(Doc) shl 32) or Int64(ALinea), Suyos) then
    Exit;
  var Col := ColumnaDeDcc(TPath.GetFullPath(APath), ATexto, ACol);
  var Inicio: Integer;
  var Delante := LoQueLoCalifica(ATexto, ACol, Inicio);
  for var I in Suyos do
    if FBase.Usos[I].Col = Col then
    begin
      var Va := Destino(FBase.Usos[I]);
      if (Va.Nombre <> '') and not MismoIdentificador(Va.Nombre, ANombre) then
      begin
        if DelQueLoLleva(FBase.Usos[I], ANombre, Va) then
          Entra(Va);
        Continue;
      end;
      // (donde se declara, y lo que no tiene un alias homonimo, es lo que dice dcc)
      var Alias: TArray<TAliasHomonimo> := [];
      if (Va.Nombre <> '') and not EsSuDeclaracion(FBase.Usos[I]) then
        Alias := AliasDe(FNombres[FBase.Usos[I].DestNombre]);
      if (Length(Alias) = 0) or (Delante = '') or EsElEscrito(FNombres[FBase.Usos[I].DestNombre], Delante + '.' + ANombre) then
        Entra(Va);
      for var A in Alias do
        if (Delante = '') or EsElEscrito(A.Nombre, Delante + '.' + ANombre) then
          Entra(A.Donde);
    end;
  // un TIPO con su unidad delante (UHA.TPieza, Una.Dos.TPieza): dcc lo apunta en la columna de su nombre (un parametro, un
  // ancestro) o en la del principio, la de la UNIDAD (todo lo demas), y entonces de su nombre no dice nada. Es el si el
  // nombre completo del indice es lo que esta escrito, entero. Medido el 26-dic-2026 volcando el indice (unas treinta
  // formas de escribirlo; de un tipo anidado, un ^UHA.TReg o el Create de una TPar<string> no dice nada en ningun sitio).
  // Sin esto, dos clases del mismo nombre en dos unidades, distinguidas asi - la manera de distinguirlas -, no se podian
  // renombrar: RENAME-017, tambien en la 1.37.0
  // (o el de un alias homonimo suyo: UB.TPieza, dcc lo manda a UA.TPieza)
  if (Length(Van) = 0) and (Delante <> '') then
  begin
    Col := ColumnaDeDcc(TPath.GetFullPath(APath), ATexto, Inicio);
    for var I in Suyos do
      if (FBase.Usos[I].Col = Col) and (FBase.Usos[I].DestNombre >= 0) then
      begin
        if EsElEscrito(FNombres[FBase.Usos[I].DestNombre], Delante + '.' + ANombre) then
          Entra(Destino(FBase.Usos[I]));
        for var A in AliasDe(FNombres[FBase.Usos[I].DestNombre]) do
          if EsElEscrito(A.Nombre, Delante + '.' + ANombre) then
            Entra(A.Donde);
      end;
  end;
  Result := Van;
end;

{ Lo que AAhora dice y AAntes no: los mensajes nuevos, por su codigo, su fichero y su linea; y, si compila, los usos
  que van a otra declaracion - los que estaban y no estan, con el que hay ahora en su linea - }
function TJuezCompilador.LoNuevo(const AAntes, AAhora: TCompilado): TArray<THallazgoDeDcc>;
type
  // un uso sin su columna: un nombre mas largo mueve los de detras en su linea
  TClave = packed record
    Doc, Linea, DestDoc, DestLinea: Integer;
  end;
var
  Cuenta: TDictionary<TClave, Integer>;

  function ClaveDe(const U: TUsoDeDcc): TClave;
  begin
    Result.Doc := U.Doc;
    Result.Linea := U.Linea;
    Result.DestDoc := U.DestDoc;
    Result.DestLinea := U.DestLinea;
  end;

  function DestinoDe(const C: TClave): TDestinoDeUso;
  begin
    Result.Path := (if C.DestDoc >= 0 then FRutas[C.DestDoc] else '');
    Result.Linea := C.DestLinea;
    Result.Col := -1;
  end;

begin
  Result := [];
  for var M in AAhora.Mensajes do
  begin
    var Estaba := False;
    for var V in AAntes.Mensajes do
      Estaba := Estaba or ((V.Codigo = M.Codigo) and (V.Nombre = M.Nombre) and (V.Linea = M.Linea));
    if Estaba then
      Continue;
    var H := Default(THallazgoDeDcc);
    H.Path := M.Path;
    H.Nombre := M.Nombre;
    H.Linea := M.Linea;
    H.Codigo := M.Codigo;
    H.Texto := M.Texto;
    Result := Result + [H];
  end;
  if AAhora.Codigo <> 0 then
  begin
    // no compila y no dice por que (un dcc cortado, uno que no arranca): tambien es nuevo
    if Length(Result) = 0 then
    begin
      var H := Default(THallazgoDeDcc);
      H.Linea := -1;
      H.Codigo := 'F0000';
      H.Texto := Format('exit code %d', [AAhora.Codigo]);
      Result := [H];
    end;
    Exit;
  end;

  Cuenta := TDictionary<TClave, Integer>.Create;
  try
    var N: Integer;
    for var U in AAntes.Usos do
    begin
      if not Cuenta.TryGetValue(ClaveDe(U), N) then
        N := 0;
      Cuenta.AddOrSetValue(ClaveDe(U), N + 1);
    end;
    for var U in AAhora.Usos do
    begin
      if not Cuenta.TryGetValue(ClaveDe(U), N) then
        N := 0;
      Cuenta.AddOrSetValue(ClaveDe(U), N - 1);
    end;
    var Nuevos: TArray<TClave> := [];
    for var P in Cuenta do
      if P.Value < 0 then
        Nuevos := Nuevos + [P.Key];
    var Dichos: TArray<Integer> := [];
    for var P in Cuenta do
      if P.Value > 0 then
      begin
        var H := Default(THallazgoDeDcc);
        H.Path := FRutas[P.Key.Doc];
        H.Nombre := SinMayusculas(TPath.GetFileName(H.Path));
        H.Linea := P.Key.Linea;
        H.Antes := DestinoDe(P.Key);
        H.Ahora.Linea := SIN_DESTINO;
        for var K := 0 to High(Nuevos) do
          if (Nuevos[K].Doc = P.Key.Doc) and (Nuevos[K].Linea = P.Key.Linea) and
             (TArray.IndexOf<Integer>(Dichos, K) < 0) then
          begin
            H.Ahora := DestinoDe(Nuevos[K]);
            Dichos := Dichos + [K];
            Break;
          end;
        Result := Result + [H];
      end;
    for var K := 0 to High(Nuevos) do
      if TArray.IndexOf<Integer>(Dichos, K) < 0 then
      begin
        var H := Default(THallazgoDeDcc);
        H.Path := FRutas[Nuevos[K].Doc];
        H.Nombre := SinMayusculas(TPath.GetFileName(H.Path));
        H.Linea := Nuevos[K].Linea;
        H.Antes.Linea := SIN_DESTINO;
        H.Ahora := DestinoDe(Nuevos[K]);
        Result := Result + [H];
      end;
  finally
    Cuenta.Free;
  end;
end;

function TJuezCompilador.UsosQueVanA(const ADestinos: TArray<TDestinoDeUso>): TArray<TSitioDeUso>;
var
  Docs, Lineas, Cols: TArray<Integer>;
begin
  Result := [];
  if FMotivo <> '' then
    Exit;
  // (cada destino, por el numero de su fichero: se compara un millon de veces)
  for var D in ADestinos do
  begin
    var N: Integer;
    if (D.Path <> '') and FNumeros.TryGetValue(ClaveDeRuta(D.Path), N) then
    begin
      Docs := Docs + [N];
      Lineas := Lineas + [D.Linea];
      Cols := Cols + [D.Col];
    end;
  end;
  if Length(Docs) = 0 then
    Exit;
  var Lista := TList<TSitioDeUso>.Create;
  try
    for var U in FBase.Usos do
      for var K := 0 to High(Docs) do
        if (U.DestDoc = Docs[K]) and (U.DestLinea = Lineas[K]) and (U.DestCol = Cols[K]) then
        begin
          // (el de una unidad que trae codigo por un include no se sabe de que linea es: TraeCodigoIncluido)
          if TraeCodigoIncluido(FRutas[U.Doc]) then
            Break;
          var S: TSitioDeUso;
          S.Path := FRutas[U.Doc];
          S.Linea := U.Linea;
          S.ColDeDcc := U.Col;
          Lista.Add(S);
          Break;
        end;
    Result := Lista.ToArray;
  finally
    Lista.Free;
  end;
end;

function TJuezCompilador.Despues(out ANoSePudo: string): TArray<THallazgoDeDcc>;
begin
  try
    Result := Compara(ANoSePudo);
  except
    // lo que falle aqui (el disco) es no haber podido juzgar, no un cambio malo
    on E: Exception do
    begin
      Result := [];
      ANoSePudo := E.Message;
    end;
  end;
end;

function TJuezCompilador.CompilaDespues(out AAhora: TCompilado; out ANoSePudo: string): Boolean;
var
  Tope: Integer;
begin
  Result := False;
  // (la de antes acaba de apuntar lo que tarda: si eso ya no cabe en lo que queda, esta no se lanza)
  ANoSePudo := TopeDeDcc(MsgText(SF_JUEZ_LA_DE_DESPUES), Tope);
  if ANoSePudo <> '' then
    Exit;
  // (con su puerta delante otra vez, la del build: lo que dcc abra ahora puede no ser lo que se juzgo antes)
  AAhora := Corre(Tope);
  FMsDeDespues := AAhora.Ms;
  if AAhora.Negado <> '' then
    ANoSePudo := MsgFmt(SF_JUEZ_PUERTA_FMT, [AAhora.Negado])
  // cortado por su plazo: no ha dicho nada del cambio
  else if AAhora.Cortado then
    ANoSePudo := MsgFmt(SF_JUEZ_NO_ACABO_FMT, [(AAhora.Ms + 999) div 1000])
  else
    Result := True;
end;

function TJuezCompilador.Compara(out ANoSePudo: string): TArray<THallazgoDeDcc>;
var
  Ahora: TCompilado;
begin
  Result := [];
  ANoSePudo := FMotivo;
  if (ANoSePudo = '') and CompilaDespues(Ahora, ANoSePudo) then
    Result := LoNuevo(FBase, Ahora);
end;

function TJuezCompilador.CompilaAhora(out AError, ANoSePudo: string): Boolean;
var
  Ahora: TCompilado;
begin
  AError := '';
  Result := False;
  try
    if not CompilaDespues(Ahora, ANoSePudo) then
      Exit;
    Result := Ahora.Codigo = 0;
    if not Result then
      AError := PrimerError(Ahora);
  except
    on E: Exception do
      ANoSePudo := E.Message; // el disco: no haber podido mirar, como en Despues
  end;
end;

function TJuezCompilador.LoCompila(const APath: string): Boolean;
var
  N: Integer;
begin
  Result := (FMotivo = '') and FNumeros.TryGetValue(ClaveDeRuta(TPath.GetFullPath(APath)), N) and (N < FDocsDeAntes);
end;

function TJuezCompilador.LosQueCompila: TArray<string>;
begin
  Result := nil;
  if FMotivo = '' then
    Result := Copy(FRutas.ToArray, 0, FDocsDeAntes);
end;

function TJuezCompilador.MsDeAntes: Int64;
begin
  Result := FBase.Ms;
end;

function TJuezCompilador.MsDeDespues: Int64;
begin
  Result := FMsDeDespues;
end;

end.
