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

type
  TRecordado = record
    Cajon, Clave: string;
    Valor: TArray<string>;
  end;

threadvar
  TRecordados: TArray<TRecordado>;

function RecordadoEnLaLlamada(const ACajon, AClave: string; out AValor: TArray<string>): Boolean;
begin
  for var R in TRecordados do
    if (R.Cajon = ACajon) and (R.Clave = AClave) then
    begin
      AValor := Copy(R.Valor);
      Exit(True);
    end;
  AValor := nil;
  Result := False;
end;

procedure RecuerdaEnLaLlamada(const ACajon, AClave: string; const AValor: TArray<string>);
var
  Lista: TArray<TRecordado>;
begin
  Lista := TRecordados;
  for var I := 0 to High(Lista) do
    if (Lista[I].Cajon = ACajon) and (Lista[I].Clave = AClave) then
    begin
      Lista[I].Valor := Copy(AValor);
      TRecordados := Lista;
      Exit;
    end;
  SetLength(Lista, Length(Lista) + 1);
  Lista[High(Lista)].Cajon := ACajon;
  Lista[High(Lista)].Clave := AClave;
  Lista[High(Lista)].Valor := Copy(AValor);
  TRecordados := Lista;
end;

procedure OlvidaLaLlamada;
begin
  TRecordados := nil;
end;

end.
