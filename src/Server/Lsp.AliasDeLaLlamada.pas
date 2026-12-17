unit Lsp.AliasDeLaLlamada;

{ Los ALIAS de la llamada en curso de este hilo: que otros nombres toma su tool
  para cada parametro y cual trajo el agente. Lo apunta la puerta al aplicar LA
  tabla de alias (Lsp.PuertaDeLaLlamada.ApplyArgAliases: la tabla sigue alli,
  y solo alli) y lo leen los que NOMBRAN un parametro en una negativa y no
  pueden usar la puerta: el binder (vendor MCPServer.Serializer) y
  Lsp.Guard.ParametroQueNoVa.

  Por que (S1 y S2 de la 1.32, medidos el 5-dic-2026 en el test completo de
  Hermes con qwen4-35b-a3b-ud-q4_k_xl): pasada la puerta, el alias ya es el
  nombre declarado y nadie sabia que el agente habia escrito otro.
  - delphi_paserver command=profiles name=x contestaba PAS-051 con '"profile"
    does not go with command=profiles': un parametro que el agente no habia
    mandado. Igual en las ~20 negativas de ParametroQueNoVa y en el SYS-016 del
    binder, con los 30 alias.
  - un [Required] que puede llegar por alias ([ConAlias]: root de delphi_list y
    de delphi_search...) no sale en "required" de tools/list (C2 de la 1.29.4),
    y SYS-019 decia que si y mandaba a reconectar: el agente culpo a su cache.

  Por hilo, como los adjuntos de Lsp.InlineImages: las tools son singletons y
  el servidor HTTP atiende varias llamadas a la vez. Lo vacia el final de cada
  llamada (CallEnded, Lsp.Host): un tipo gestionado en un threadvar no se
  libera solo. }

interface

{ La puerta, al empezar a aplicar la tabla: olvida lo de la pasada anterior de
  este hilo. }
procedure EmpiezaAlias;
{ La puerta, por cada fila de la tabla de la tool de la llamada: AAlias tambien
  vale por AReal; ATecleado, el nombre con que la llamada lo trajo, tal cual
  ('' si no lo trajo o si no se aplico). }
procedure AnotaAlias(const AAlias, AReal, ATecleado: string);
{ Al acabar la llamada (Lsp.Host, CallEnded). }
procedure OlvidaAlias;

{ Como escribio el agente AReal en esta llamada: el alias tal cual lo tecleo, o
  '' si vino por su nombre (o no vino). }
function TecleadoComo(const AReal: string): string;
{ El nombre de AReal para una negativa: el que tecleo el agente, o el declarado. }
function NombreComoLlego(const AReal: string): string;
{ ' ("name" is read as "profile" here.)' por cada uno de AReales que llego por
  un alias; '' si ninguno. }
function NotaDeAlias(const AReales: array of string): string;
{ Los otros nombres con que la tool de esta llamada toma AReal, de la tabla; []
  fuera de una llamada o si no tiene. }
function AliasesDe(const AReal: string): TArray<string>;

implementation

uses
  Lsp.JuecesDeArgumentos, // MismoParametro: LA regla con que el binder casa un nombre (NormalizeKey)
  Lsp.Texts;

type
  TAliasAnotado = record
    Alias, Real, Tecleado: string;
  end;

threadvar
  TAnotados: TArray<TAliasAnotado>;

function Mismo(const A, B: string): Boolean;
begin
  Result := MismoParametro(A, B); // EL igualador de la puerta (Lsp.JuecesDeArgumentos: P11 de la 1.35)
end;

procedure EmpiezaAlias;
begin
  TAnotados := nil;
end;

procedure AnotaAlias(const AAlias, AReal, ATecleado: string);
var
  Lista: TArray<TAliasAnotado>;
begin
  Lista := TAnotados;
  SetLength(Lista, Length(Lista) + 1);
  Lista[High(Lista)].Alias := AAlias;
  Lista[High(Lista)].Real := AReal;
  Lista[High(Lista)].Tecleado := ATecleado;
  TAnotados := Lista;
end;

procedure OlvidaAlias;
begin
  TAnotados := nil;
end;

function TecleadoComo(const AReal: string): string;
begin
  for var A in TAnotados do
    if (A.Tecleado <> '') and Mismo(A.Real, AReal) then
      Exit(A.Tecleado);
  Result := '';
end;

function NombreComoLlego(const AReal: string): string;
begin
  Result := TecleadoComo(AReal);
  if Result = '' then
    Result := AReal;
end;

function NotaDeAlias(const AReales: array of string): string;
begin
  Result := '';
  for var R in AReales do
  begin
    var T := TecleadoComo(R);
    if T <> '' then
      Result := Result + MsgFmt(SF_ALIAS_LEIDO_COMO_FMT, [T, R]);
  end;
end;

function AliasesDe(const AReal: string): TArray<string>;
begin
  Result := [];
  for var A in TAnotados do
    if Mismo(A.Real, AReal) then
      Result := Result + [A.Alias];
end;

end.
