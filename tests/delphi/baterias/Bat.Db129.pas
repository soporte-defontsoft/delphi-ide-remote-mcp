unit Bat.Db129;

{ delphi_db (1.29), primera parte: las bases de datos con NOMBRE que define el operador en el fichero de
  conexiones de la casa (connections\databases\db-connections.json, junto al exe) y abre a cada workspace con
  DbAllowedProjects= (aqui, el modo local: DELPHI_MCP_DB_PROJECTS). El agente las usa por operaciones, nunca
  por SQL (David, 6-nov-2026), y ve su nombre <proyecto>/<alias>, su motor y si es de solo lectura; nunca el
  servidor, la base real, el usuario ni la contrasena.

    D1 sin proyectos: tools/list no anuncia delphi_db, delphi_help dice su clave, y la llamada DB-002
    D2 con proyectos y sin fichero: DB-001 (no hay fichero)
    D3 un fichero que no es JSON, y uno sin db-connections.projects: DB-001 con su porque
    D4 connections: las del proyecto permitido, con su motor y su access; las declaradas mal, en unusable con
       el porque (sin motor, otro proveedor, motor que el servidor no tiene, access que no es read/write/create,
       y las dos claves de la 1.29.0, readonly/allowCreate, que la 1.29.1 dejo en un access);
       las de un proyecto NO permitido, en ninguna parte
    D5 ...y ningun secreto del json en la respuesta (servidor, base real, usuario, contrasena, puerto)
    D6 el comodin (*) abre todos los proyectos
    D7 un comando que no existe: DB-006
    D8 con proyectos: tools/list anuncia delphi_db y tasks no dice que le falte nada

  De tests\python\test_db_129.py. }

interface

implementation

uses
  System.SysUtils, System.JSON, System.Generics.Collections, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TDb129 = class(TPrueba)
  strict private
    Fichero: string;
    Secretos: TArray<string>;
    function Entrada(const Kw: array of const): TJSONObject;
    procedure EscribeConexiones(const Datos: string);
    function Anunciadas(const Srv_Leido: TCliente): TArray<string>;
    function Servidor(const Proyectos: string; const Nombre: string): TCliente;
  public
    procedure Mide; override;
  end;

function TDb129.Entrada(const Kw: array of const): TJSONObject;
begin
  var E := Obj(['server', Secretos[0] + '\INSTANCIA', 'database', Secretos[1], 'access', 'read', 'user', Secretos[2], 'port',
    Secretos[4], 'engine', 'MSSQL', 'provider', 'FIREDAC', 'password', Secretos[3]]);
  Anade(E, Kw);
  for var I := E.Count - 1 downto 0 do
    if E.Pairs[I].JsonValue is TJSONNull then
      E.RemovePair(E.Pairs[I].JsonString.Value).Free;
  Result := E;
end;

procedure TDb129.EscribeConexiones(const Datos: string);
begin
  CreaCarpeta(ExtractFileDir(Fichero));
  Escribe(Fichero, Datos);
end;

function TDb129.Anunciadas(const Srv_Leido: TCliente): TArray<string>;
begin
  var R := TJson.De(Srv_Leido.Entera('tools/list'));
  Result := Cada(R['result']['tools'].Lista, function(const T: TJson): string
begin
  Result := T.Debe('name').Txt;
end);
end;

function TDb129.Servidor(const Proyectos: string; const Nombre: string): TCliente;
begin
  var Extra: TArray<string> := ['DELPHI_MCP_ROOTS=' + Jaula];
  if Proyectos <> '' then
    Extra := Extra + ['DELPHI_MCP_DB_PROJECTS=' + Proyectos];
  Result := Arranca(Extra, 60, '', '', Nombre);
end;

procedure TDb129.Mide;
begin
  var SRV_ := Base + '\srv';
  Fichero := SRV_ + '\connections\databases\db-connections.json';
  Secretos := ['SERVIDOR-SECRETO-129', 'base_real_129', 'usuario_secreto_129', 'clave-secreta-129', '64129'];
  var Conexiones := Dic(['db-connections', Obj(['projects',
    Obj(['pruebas', Obj(['databases', Obj(['buena', Entrada([]), 'escribe', Entrada(['engine', 'PG', 'access', 'write']),
    'crea', Entrada(['access', 'create']), 'sinmotor', Entrada(['engine', Nulo]), 'otroprov', Entrada(['provider', 'ADO']),
    'motorraro', Entrada(['engine', 'Ora']), 'ro_texto', Entrada(['access', 'yes']), 'viejas',
    Entrada(['access', Nulo, 'readonly', False, 'allowCreate', True])])]), 'ajeno',
    Obj(['databases', Obj(['oculta', Entrada([])])])])])]);
  var Srv_Leido: TCliente := Servidor('', 'sin-proyectos');
  var A := Anunciadas(Srv_Leido);
  var T := Srv_Leido.Call('delphi_help', ['command', 'tasks']);
  var R := Srv_Leido.Call('delphi_db', ['command', 'connections']);
  Check('D1 sin proyectos: tools/list no anuncia delphi_db, tasks dice su clave y la llamada DB-002',
    MatchStr('delphi_help', A) and not MatchStr('delphi_db', A) and T.Contains(SF_HELP_SIN_DESTINO_DB) and
    Abre(R, SR_DB_SIN_PROYECTOS), Dice([Junta(Copy(Ordena(A), 0, 5)), Cola(T, 300), Copy(R, 1, 300)]));
  Srv_Leido := Servidor('pruebas', 'pruebas');
  R := Srv_Leido.Call('delphi_db', ['command', 'connections']);
  Check('D2 con proyectos y sin fichero: DB-001 (no hay fichero)', Abre(R, SR_DB_FICHERO_FMT) and
    R.Contains(SF_CONEXIONES_NO_HAY), Copy(R, 1, 300));
  EscribeConexiones('{ esto no es json');
  R := Srv_Leido.Call('delphi_db', ['command', 'connections']);
  var R2: string := '';
  if Abre(R, SR_DB_FICHERO_FMT) and R.Contains(SF_CONEXIONES_NO_JSON) then
  begin
    EscribeConexiones(EnJson(Obj(['otra-cosa', Obj([])])));
    R2 := Srv_Leido.Call('delphi_db', ['command', 'connections']);
  end;
  Check('D3 un fichero que no es JSON, y uno sin db-connections.projects: DB-001 con su porque',
    Abre(R2, SR_DB_FICHERO_FMT) and R2.Contains(Format(SF_CONEXIONES_SIN_RAIZ_FMT, ['db-connections'])),
    Dice([Copy(R, 1, 200), Copy(R2, 1, 200)]));
  EscribeConexiones(Conexiones.Txt);
  R := Srv_Leido.Call('delphi_db', ['command', 'connections']);
  var J := TJson.De(R);
  var Bases := PorClave(J['databases'].Lista, 'db');
  var Malas := PorClave(J['unusable'].Lista, 'db', 'why');
  Check('D4 connections: las buenas del proyecto permitido, con su motor y su access',
    Mismos(Menos(Bases.Textos, nil), ['pruebas/buena', 'pruebas/escribe', 'pruebas/crea']) and
    (Bases.Debe('pruebas/buena')['engine'].Txt = 'MSSQL') and (Bases.Debe('pruebas/buena')['access'].Txt = 'read') and
    (Bases.Debe('pruebas/escribe')['engine'].Txt = 'PG') and (Bases.Debe('pruebas/escribe')['access'].Txt = 'write') and
    (Bases.Debe('pruebas/crea')['access'].Txt = 'create') and not Alguno(Bases.Valores, function(const B: TJson): Boolean
begin
  Result := B.Trae('readonly') or B.Trae('allowCreate');
end) and Es(J['note'].Txt, SN_DB_CONNECTIONS), Copy(R, 1, 600));
  Check('D4 ...las declaradas mal, en unusable con su porque',
    Mismos(Menos(Malas.Textos, nil), ['pruebas/sinmotor', 'pruebas/otroprov', 'pruebas/motorraro', 'pruebas/ro_texto',
    'pruebas/viejas']) and (Malas.Debe('pruebas/viejas').Txt = SF_DB_DEF_CLAVES_VIEJAS) and
    (Malas.Debe('pruebas/sinmotor').Txt = SF_DB_DEF_SIN_MOTOR) and Malas.Debe('pruebas/otroprov').Trae('ADO') and
    Malas.Debe('pruebas/motorraro').Trae('Ora') and Malas.Debe('pruebas/motorraro').Trae('MSSQL') and
    (Malas.Debe('pruebas/ro_texto').Txt = SF_DB_DEF_ACCESO), Malas.Txt);
  Check('D4 ...las de un proyecto NO permitido, en ninguna parte', not R.Contains('ajeno'), Copy(R, 1, 600));
  Check('D5 ...y ningun secreto del json en la respuesta', LosQue(Secretos, function(const S: string): Boolean
begin
  Result := R.ToLower.Contains(S.ToLower);
end) = nil, Junta(LosQue(Secretos, function(const S: string): Boolean
begin
  Result := R.ToLower.Contains(S.ToLower);
end)));
  R := Srv_Leido.Call('delphi_db', ['command', 'drop']);
  Check('D7 un comando que no existe: DB-006', Abre(R, SR_DB_COMANDO), Copy(R, 1, 300));
  A := Anunciadas(Srv_Leido);
  T := Srv_Leido.Call('delphi_help', ['command', 'tasks']);
  Check('D8 con proyectos: tools/list anuncia delphi_db y tasks no dice que le falte', MatchStr('delphi_db', A) and
    not T.Contains(SF_HELP_SIN_DESTINO_DB), Cola(T, 300));
  Srv_Leido := Servidor('*', 'comodin');
  R := Srv_Leido.Call('delphi_db', ['command', 'connections']);
  var DeTodos := TJson.De(R).TextosDe(['databases', 'db']);
  Check('D6 el comodin (*) abre todos los proyectos', MatchStr('ajeno/oculta', DeTodos) and MatchStr('pruebas/buena', DeTodos),
    Copy(R, 1, 400));
end;

initialization
  Apunta('db_129', 'delphi_db 1.29 (primera parte: connections)', TDb129);

end.
