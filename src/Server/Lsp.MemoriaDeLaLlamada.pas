unit Lsp.MemoriaDeLaLlamada;

{ Lo que UNA llamada recuerda mientras dura: lo que cuesta saber (recorrer las
  raices, leer los .dproj, los forms de otra carpeta que necesita un form) y se
  pregunta varias veces en la misma llamada. Por CAJONES con nombre (cada unidad
  el suyo, una constante) y dentro de cada uno por una clave (la de una ruta,
  ClaveDeRuta), una lista de textos.

  Por hilo, como los alias de la llamada (Lsp.AliasDeLaLlamada): las tools son
  singletons y el servidor HTTP atiende varias llamadas a la vez. Nunca entre
  llamadas: lo que una sesion lee no lo lee otra, y lo nuevo en el disco se veria
  tarde. Lo vacia el final de CADA llamada (CallEnded, Lsp.Host) con UN olvido:
  un tipo gestionado en un threadvar no se libera solo.

  Por que (D6 del revisor del paisaje del cierre de la 1.34): eran dos memorias
  con la misma forma, cada una con su threadvar, su busqueda, su alta y su
  olvido, y cada olvido apuntado a mano en CallEnded (los forms lejanos de
  Lsp.FormRender y los proyectos que compilan contra una carpeta de
  Lsp.References). La siguiente es un cajon nuevo, no otra copia ni otra linea
  en CallEnded que se pueda olvidar. }

interface

{ Lo recordado en esta llamada para AClave del cajon ACajon, en AValor (una
  copia: quien la recibe puede cambiarla). False, y AValor vacio, si no hay. }
function RecordadoEnLaLlamada(const ACajon, AClave: string; out AValor: TArray<string>): Boolean;
{ Recuerda AValor (una copia) para AClave del cajon ACajon hasta que acabe la
  llamada; lo que hubiera para esa clave se sustituye. }
procedure RecuerdaEnLaLlamada(const ACajon, AClave: string; const AValor: TArray<string>);
{ Lo mismo para lo que no son textos (un form ya clasificado, Lsp.DesignerBin.LineasDeForm): UN objeto por cajon, por
  su interfaz, que lo libera el olvido. nil si no hay. El que lo guarda decide cuanto cabe en el. }
function ObjetoDeLaLlamada(const ACajon: string): IInterface;
procedure GuardaObjetoDeLaLlamada(const ACajon: string; const AObjeto: IInterface);

type
  { Por donde va UNA llamada larga (M2 de la 1.39: "7 of 18" y no solo los segundos). Lo pone el hilo de la tool
    (VaPor) y lo leen el de sus latidos y quien pregunta por su tarea: lo comparten los tres y muere con el ultimo }
  IPorDonde = interface
    procedure Pon(const ATexto: string);
    function Dice: string;
  end;

const
  { Lo que una llamada CON latidos puede tardar: menos que los 300 s con que Hermes corta pase lo que pase }
  ESPERA_CON_LATIDO_MS = 240000;

{ Lo que el cliente de la llamada de ESTE hilo espera su respuesta. Con latidos en marcha (pidio el progreso),
  ESPERA_CON_LATIDO_MS; sin ellos ASinLatido, lo de siempre: hay clientes antiguos que se rinden al minuto. Lo
  decide lo que pide CADA llamada, nunca que cliente es. Hasta la 1.38 todos tenian lo de los antiguos, tambien los
  que esperaban (David, 26-dic-2026: "que demos compatibilidad con los antiguos no quiere decir que perdamos
  funcionalidades de los modernos"; ese dia, cinco ediciones de formularios rendidas a los 50 s con un cliente que
  aguanta 300 y al que los latidos le reinician la cuenta).
  Aqui y no en Lsp.Progreso, que lleva detras una tool: pedirla desde Lsp.FormRender cambiaba el orden en que
  arrancan las unidades, y la tool se registraba antes de que existiera el log (LspUnitTests, access violation al
  arrancar; medido con la pila) }
function EsperaDelCliente(ASinLatido: Integer): Integer;
{ Lo que la llamada de ESTE hilo espero su turno de escribir (Lsp.Puertas.EnterFileEdit): otra escribia, o compilaba
  (msbuild corre con ese cerrojo cogido). Cuenta en lo que espera su cliente, pero no es lo que tarda lo que ella
  hace, y se dice (Lsp.FormRender.EsperoDemasiado): una edicion del disenador detras de un Deploy de otra sesion,
  273 s, contestaba que el form tardaba en juzgarse (informe de campo, 1-ene-2027). EsperoSuTurno, los ms desde
  ADesde (GetTickCount64); se olvida con la llamada }
procedure HaEsperadoSuTurno(AMs: UInt64);
function EsperoSuTurno(ADesde: UInt64): Int64;
{ El latido de la llamada de este hilo, en marcha con su por donde va o parado, nil (Lsp.Progreso, CorreConLatido) }
procedure LaLlamadaLate(const APorDonde: IPorDonde);
function NuevoPorDonde: IPorDonde;
{ Por donde va la llamada de ESTE hilo: un trozo corto en ingles (SF_VA_*, Lsp.Texts) que sale en su siguiente aviso y
  en el estado de su tarea, hasta el proximo; '' = nada que decir. Sin latido, o desde un hilo que no es el de la
  llamada, no hace nada: se llama sin preguntar. Sin rutas: un aviso no pasa por el filtro de salida }
procedure VaPor(const ATexto: string);
{ Al acabar CADA llamada (Lsp.Host, CallEnded): todo lo recordado, de todos los
  cajones. }
procedure OlvidaLaLlamada;

implementation

uses
  System.Math,
  System.Classes,     // TThread.GetTickCount64
  System.SyncObjs,
  System.Generics.Collections;

{ Por cajon y clave, en UN diccionario (la llave, Llave). Era un array con busqueda lineal que
  crecia de uno en uno copiandose: O(N^2) con N claves, y desde W18 de la 1.35 cada carpeta que
  lista un recorrido es una (lo que dice Windows de sus mayusculas). Medido por el revisor de
  correccion de la 1.35: delphi_search sobre 6.000 carpetas, 9,0 s contra 4,9 s antes de W18.
  Un objeto en un threadvar es un puntero: se crea al primer recuerdo y lo libera el olvido de
  cada llamada (OlvidaLaLlamada). }
threadvar
  TRecordados: TDictionary<string, TArray<string>>;
  TObjetos: TDictionary<string, IInterface>;
  GPorDonde: IPorDonde; // nil = sin latido; lo quita LaLlamadaLate(nil) al acabar la llamada
  TEsperas: TArray<TPair<UInt64, UInt64>>; // cuando acabo cada espera, y cuanto duro

// la llave de un recuerdo: el cajon y la clave, exactos (como se comparaban)
function Llave(const ACajon, AClave: string): string;
begin
  Result := ACajon + #0 + AClave;
end;

function RecordadoEnLaLlamada(const ACajon, AClave: string; out AValor: TArray<string>): Boolean;
var
  Valor: TArray<string>;
begin
  AValor := nil;
  Result := (TRecordados <> nil) and TRecordados.TryGetValue(Llave(ACajon, AClave), Valor);
  if Result then
    AValor := Copy(Valor);
end;

procedure RecuerdaEnLaLlamada(const ACajon, AClave: string; const AValor: TArray<string>);
begin
  if TRecordados = nil then
    TRecordados := TDictionary<string, TArray<string>>.Create;
  TRecordados.AddOrSetValue(Llave(ACajon, AClave), Copy(AValor));
end;

function ObjetoDeLaLlamada(const ACajon: string): IInterface;
begin
  Result := nil;
  if TObjetos <> nil then
    TObjetos.TryGetValue(ACajon, Result);
end;

procedure GuardaObjetoDeLaLlamada(const ACajon: string; const AObjeto: IInterface);
begin
  if TObjetos = nil then
    TObjetos := TDictionary<string, IInterface>.Create;
  TObjetos.AddOrSetValue(ACajon, AObjeto);
end;

function EsperaDelCliente(ASinLatido: Integer): Integer;
begin
  Result := (if GPorDonde <> nil then Max(ASinLatido, ESPERA_CON_LATIDO_MS) else ASinLatido);
end;

procedure HaEsperadoSuTurno(AMs: UInt64);
begin
  TEsperas := TEsperas + [TPair<UInt64, UInt64>.Create(TThread.GetTickCount64, AMs)];
end;

function EsperoSuTurno(ADesde: UInt64): Int64;
begin
  Result := 0;
  for var E in TEsperas do
    if E.Key > ADesde then
      // (una que empezo antes de ADesde cuenta solo desde el)
      Inc(Result, Int64(Min(E.Value, E.Key - ADesde)));
end;

type
  TPorDonde = class(TInterfacedObject, IPorDonde)
  private
    FCerrojo: TCriticalSection;
    FTexto: string;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Pon(const ATexto: string);
    function Dice: string;
  end;

constructor TPorDonde.Create;
begin
  inherited;
  FCerrojo := TCriticalSection.Create;
end;

destructor TPorDonde.Destroy;
begin
  FCerrojo.Free;
  inherited;
end;

procedure TPorDonde.Pon(const ATexto: string);
begin
  FCerrojo.Enter;
  try
    FTexto := ATexto;
  finally
    FCerrojo.Leave;
  end;
end;

function TPorDonde.Dice: string;
begin
  FCerrojo.Enter;
  try
    Result := FTexto;
  finally
    FCerrojo.Leave;
  end;
end;

function NuevoPorDonde: IPorDonde;
begin
  Result := TPorDonde.Create;
end;

procedure VaPor(const ATexto: string);
begin
  if GPorDonde <> nil then
    GPorDonde.Pon(ATexto);
end;

procedure LaLlamadaLate(const APorDonde: IPorDonde);
begin
  GPorDonde := APorDonde;
end;

procedure OlvidaLaLlamada;
begin
  TRecordados.Free;
  TRecordados := nil;
  TObjetos.Free;
  TObjetos := nil;
  TEsperas := nil;
end;

end.
