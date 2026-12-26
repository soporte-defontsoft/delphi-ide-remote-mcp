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
{ El latido de la llamada de este hilo, en marcha o parado (Lsp.Progreso, CorreConLatido) }
procedure LaLlamadaLate(ASi: Boolean);
{ Al acabar CADA llamada (Lsp.Host, CallEnded): todo lo recordado, de todos los
  cajones. }
procedure OlvidaLaLlamada;

implementation

uses
  System.Math,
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
  GLatiendo: Boolean;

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
  Result := (if GLatiendo then Max(ASinLatido, ESPERA_CON_LATIDO_MS) else ASinLatido);
end;

procedure LaLlamadaLate(ASi: Boolean);
begin
  GLatiendo := ASi;
end;

procedure OlvidaLaLlamada;
begin
  TRecordados.Free;
  TRecordados := nil;
  TObjetos.Free;
  TObjetos := nil;
end;

end.
