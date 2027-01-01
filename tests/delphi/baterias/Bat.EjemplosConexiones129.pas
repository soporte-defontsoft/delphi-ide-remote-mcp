unit Bat.EjemplosConexiones129;

{ Los ejemplos de conexiones que viajan en el zip (1.29, F5 del cierre): connections\databases\
  db-connections.example.json y connections\apis\api-connections.example.json, la forma real con valores
  inventados. El operador copia uno a su lado sin ".example" y lo rellena; esta bateria hace eso mismo con
  el ejemplo tal cual y lo pasa por EL lector (Lsp.Conexiones, por delphi_db y delphi_api connections), de
  modo que un ejemplo que el servidor no usaria entero, o que se aleja de lo que lee, es un FAIL aqui y no
  una sorpresa del operador. No se conecta a nada: las direcciones son de example.internal / example.com.

    X1 los dos ejemplos son JSON y estan en el repo donde el zip los toma
    X2 delphi_db connections: todas las bases del ejemplo usables (ninguna en unusable), con su motor y su
       access, y el ejemplo ensena los niveles que escriben (write o create)
    X3 delphi_api connections: todas las APIs del ejemplo usables, con sus metodos
    X4 ningun valor del ejemplo que el agente no debe ver sale en las respuestas (servidor, base, usuario,
       contrasena, URL base, credenciales)
    X5 lo que el ejemplo declara son TODAS las claves que el lector lee (una clave nueva del lector sin su
       linea en el ejemplo es un ejemplo que se queda atras), y NINGUNA de las retiradas (CLAVES_RETIRADAS_DB)

  De tests\python\test_ejemplos_conexiones_129.py. }

interface

implementation

uses
  System.StrUtils, System.Generics.Collections, System.SysUtils, System.JSON, System.RegularExpressions, Bat.Arnes, Bat.Prueba;

type
  TEjemplosConexiones129 = class(TPrueba)
  strict private
    EnEjemplo: TArray<string>;
    function Declaradas(const ADe: TJson; const AQue: string; out AProyectos: TArray<string>): TArray<TPair<string, TJson>>;
    procedure Claves(const ADe: TJson);
    function Secretos(const AEntrada: TJson): TArray<string>;
  public
    procedure Mide; override;
  end;

{ 'proyecto/alias' y su entrada, de las que declara un ejemplo. }
function TEjemplosConexiones129.Declaradas(const ADe: TJson; const AQue: string; out AProyectos: TArray<string>): TArray<TPair<string, TJson>>;
begin
  Result := nil;
  AProyectos := Ordena(ADe['projects'].Textos);
  for var P in AProyectos do
    for var Alias in ADe['projects'][P][AQue].Textos do
      Result := Result + [TPair<string, TJson>.Create(P + '/' + Alias, ADe['projects'][P][AQue][Alias])];
end;

procedure TEjemplosConexiones129.Claves(const ADe: TJson);
begin
  if ADe.EsObjeto then
  begin
    EnEjemplo := EnEjemplo + ADe.Textos;
    for var V in ADe.Valores do
      Claves(V);
  end
  else if ADe.EsLista then
    for var V in ADe.Lista do
      Claves(V);
end;

{ Lo que esa entrada lleva y el agente no debe ver. }
function TEjemplosConexiones129.Secretos(const AEntrada: TJson): TArray<string>;
begin
  Result := nil;
  for var K in ['server', 'database', 'user', 'password', 'baseUrl', 'token', 'value'] do
    if AEntrada[K].EsTexto and (AEntrada[K].Txt <> '') then
      Result := Result + [AEntrada[K].Txt];
  var Llaves: TArray<TJson> := [AEntrada['auth']];
  if AEntrada['auth'].EsLista then
    Llaves := AEntrada['auth'].Lista;
  for var A in Llaves do
    for var K in ['user', 'password', 'token', 'value'] do
      if A[K].Algo then
        Result := Result + [A[K].Txt];
end;

procedure TEjemplosConexiones129.Mide;
var
  ProyectosDb, ProyectosApi: TArray<string>;
begin
  var EjDb := Repo + '\connections\databases\db-connections.example.json';
  var EjApi := Repo + '\connections\apis\api-connections.example.json';
  var Db := TJson.De(TextoUtf8(EjDb));
  var Api := TJson.De(TextoUtf8(EjApi));
  Check('X1 los dos ejemplos son JSON y estan donde el zip los toma', Db.EsObjeto and Api.EsObjeto, Dice([Copy(Db.Txt, 1, 200),
    Copy(Api.Txt, 1, 200)]));
  var SRV_ := ExtractFileDir(Exe) + '\connections\';
  CreaCarpeta(SRV_ + 'databases');
  CreaCarpeta(SRV_ + 'apis');
  CopiaFichero(EjDb, SRV_ + 'databases\db-connections.json');
  CopiaFichero(EjApi, SRV_ + 'apis\api-connections.json');
  var LasDb := Declaradas(Db['db-connections'], 'databases', ProyectosDb);
  var LasApi := Declaradas(Api['api-connections'], 'apis', ProyectosApi);
  Arranca(['DELPHI_MCP_DB_PROJECTS=' + string.Join(';', ProyectosDb), 'DELPHI_MCP_API_PROJECTS=' + string.Join(';', ProyectosApi)], 60);
  var R := Llama('delphi_db', ['command', 'connections']);
  var Bases := TJson.De(R)['databases'].Lista;
  var Iguales_ := (LasDb <> nil) and (Length(Bases) = Length(LasDb)) and not TJson.De(R)['unusable'].Algo;
  var Accesos: TArray<string> := nil;
  for var Par in LasDb do
  begin
    var Suya := PorClave(Bases, 'db')[Par.Key];
    Accesos := Accesos + [Par.Value['access'].Txt];
    Iguales_ := Iguales_ and Suya.Hay and (Suya['engine'].Txt = Par.Value['engine'].Txt) and (Suya['access'].Txt = Par.Value['access'].Txt);
  end;
  Check('X2 delphi_db connections: todas las bases del ejemplo usables, con su motor y su access', Iguales_, Copy(R, 1, 600));
  Check('X2 ...y el ejemplo ensena una base que lee y una que escribe y crea', MatchStr('read', Accesos) and MatchStr('create', Accesos),
    Junta(Accesos));
  var R2 := Llama('delphi_api', ['command', 'connections']);
  var Apis := TJson.De(R2)['apis'].Lista;
  Iguales_ := (LasApi <> nil) and (Length(Apis) = Length(LasApi)) and not TJson.De(R2)['unusable'].Algo;
  for var Par in LasApi do
  begin
    var Suya := PorClave(Apis, 'api')[Par.Key];
    Iguales_ := Iguales_ and Suya.Hay and Iguales(Ordena(Suya['methods'].Textos), Ordena(Cada(Par.Value['methods'].Textos,
      function(M: string): string
      begin
        Result := M.ToUpper;
      end)));
  end;
  Check('X3 delphi_api connections: todas las APIs del ejemplo usables, con sus metodos', Iguales_, Copy(R2, 1, 600));
  var LosSecretos: TArray<string> := nil;
  for var Par in LasDb + LasApi do
    LosSecretos := LosSecretos + Secretos(Par.Value);
  var Fuera := LosQue(LosSecretos, function(const S: string): Boolean
    begin
      Result := (R + R2).ToLower.Contains(S.ToLower);
    end);
  Check('X4 ningun valor del ejemplo que el agente no ve sale en las respuestas', (LosSecretos <> nil) and (Fuera = nil), Junta(Fuera));
  // X5: las claves que lee Lsp.Conexiones (Campo / GetValue de un literal), contra las del ejemplo
  var Fuente := TextoUtf8(Repo + '\src\Server\Lsp.Conexiones.pas');
  var Leidas := Menos(Todas(Fuente, '(?:Campo\([A-Za-z]+(?:\([A-Za-z]+\))?, |GetValue\()''([A-Za-z]+)''\)'), nil);
  var Retiradas := Ordena(Menos(Todas(string.Join('', Copy(Todas(Fuente, 'CLAVES_RETIRADAS_DB:[^=]*=\s*\(([^)]*)\)'), 0, 1)),
    '''([A-Za-z]+)'''), nil));
  EnEjemplo := nil;
  Claves(Db);
  Claves(Api);
  Check(Format('X5 el ejemplo declara todas las claves que el lector lee (%d)', [Length(Leidas)]), (Length(Leidas) > 10) and
    (Menos(Leidas, EnEjemplo) = nil), Junta(Menos(Leidas, EnEjemplo)));
  Check(Format('X5 ...y ninguna de las retiradas ([%s])', [string.Join(', ', Cada(Retiradas, function(X: string): string
    begin
      Result := Repr(X);
    end))]), (Retiradas <> nil) and (Comunes(Retiradas, EnEjemplo) = nil), Junta(Comunes(Retiradas, EnEjemplo)));
end;

initialization
  Apunta('ejemplos_conexiones_129', 'los ejemplos de conexiones del zip, por el lector (1.29)', TEjemplosConexiones129, True);

end.
