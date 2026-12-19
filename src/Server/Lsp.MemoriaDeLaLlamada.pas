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
{ Al acabar CADA llamada (Lsp.Host, CallEnded): todo lo recordado, de todos los
  cajones. }
procedure OlvidaLaLlamada;

implementation

uses
  System.Generics.Collections;

{ Por cajon y clave, en UN diccionario (la llave, Llave). Era un array con busqueda lineal que
  crecia de uno en uno copiandose: O(N^2) con N claves, y desde W18 de la 1.35 cada carpeta que
  lista un recorrido es una (lo que dice Windows de sus mayusculas). Medido por el revisor de
  correccion de la 1.35: delphi_search sobre 6.000 carpetas, 9,0 s contra 4,9 s antes de W18.
  Un objeto en un threadvar es un puntero: se crea al primer recuerdo y lo libera el olvido de
  cada llamada (OlvidaLaLlamada). }
threadvar
  TRecordados: TDictionary<string, TArray<string>>;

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

procedure OlvidaLaLlamada;
begin
  TRecordados.Free;
  TRecordados := nil;
end;

end.
