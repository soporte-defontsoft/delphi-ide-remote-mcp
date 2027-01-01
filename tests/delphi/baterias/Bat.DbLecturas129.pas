unit Bat.DbLecturas129;

{ delphi_db (1.29), segunda parte: las LECTURAS contra bases reales, en los DOS motores enlazados (MSSQL y
  PostgreSQL), con la misma composicion: tables, fields, rows (filters, fields, order, limit, offset, total)
  y summary (group, values, n). El agente nunca escribe SQL; el servidor compone y FireDAC traduce.

  Las bases: mcp_pruebas en un SQL Server y en el PostgreSQL de la red, las del proyecto
  "mcp-pruebas" del json de produccion (David, 6-nov-2026). Sus credenciales se copian al json de la bateria,
  junto a la copia del exe, y nunca se imprimen. La tabla t_db129 la crea y la borra el arnes.

    L1  tables: la tabla de la bateria, y en PG solo las del esquema de la conexion (no information_schema)
    L2  fields: nombres, tipo de la base, clave y nulos
    L3  rows: total, las filas con sus tipos JSON (entero, decimal exacto, booleano, fecha ISO), binario por
        su tamano y fuera por defecto
    L4  filtros: equals (tambien con el numero como texto: PG no compara entero con texto), contains con
        comodines literales (50%%, a_b, la barra), starts_with, words, greater sobre un decimal, empty, una
        fecha; contains sin mayusculas segun la collation de cada base
    L5  orden, limit y offset: la pagina pedida y el total de siempre
    L6  fields: solo los pedidos
    L7  summary por anyo con suma y n; L8 sin grupo: una fila con los totales
    L9  negativas: tabla, campo, op, valor que no cabe, contains sobre un numero, parte de fecha sobre un no
        fecha, un parametro que no es del comando
    L10 ningun secreto del json en ninguna respuesta
    L11 una base que no responde: DB-007 dentro del plazo (MSSQL tardaba 42 s con LoginTimeout=5)
    L12 una contrasena mala en PG: DB-009, enmascarado
    L13 PG SIN contrasena no conecta: libpq no lee el pgpass de la cuenta (lo leia, medido el 6-nov)
    L14 PG con el servidor por NOMBRE: la negativa no trae la direccion que resolvio libpq ni la de este
        servidor en el pg_hba de la base (salian: '(fe80::...)', CH4 de la 1.29, medido el 7-nov-2026);
        localhost en un puerto cerrado siempre, y el host de PG por su nombre si la red lo resuelve
    L15 PG no toma del ENTORNO del servidor lo que el json no dice (PGSSLMODE, PGSERVICE, PGHOSTADDR,
        PGOPTIONS): CH3 de la 1.29, medido el 7-nov-2026

    L20 summary de una columna ENTERA: la suma que pasa de 2^31-1 y el promedio de 1 y 2, iguales en los dos
        motores (4000000000 y 1.5). SQL Server suma y promedia un int en int: negaba la consulta entera (DB-010)
        y daba 1 (B5 de cierre-final-1-29-1, medido el 10-nov-2026). ROJO en MSSQL contra 2c790b84

  De tests\python\test_db_lecturas_129.py. }

interface

implementation

uses
  Winapi.Windows, Winapi.Winsock2, System.JSON, System.Generics.Collections, Bat.Db, System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TDbLecturas129 = class(TPruebaDb)
  strict private
    D, Motor, NombrePg: string;
    function Filas_(const AMas: array of const): string;
    function Ids(const R: string): string;
    procedure LoBasico;
    procedure LosFiltros;
    procedure LasPaginas;
    procedure LosGrupos;
    procedure LasNegativas;
    procedure SoloEnPg;
  public
    procedure Mide; override;
  end;

const
  TABLA = 't_db129';
  HIJA = 't_db129h';   // (1.29, DB-P4/P5) una clave ajena a la tabla, un indice y una nota de 30.000 caracteres
  LARGO = 30000;
  SUMAS = 't_db129s';  // (L20) una columna entera cuya suma no cabe en un int
  FILAS_SUMAS = '(1, 1, 2000000000), (2, 1, 2000000000), (3, 2, 1), (4, 2, 2)';
  NOMBRES_: TArray<string> = ['Ana 50%', 'ana_b', 'BETO', #$00C1'nade', 'CASA', 'casa\x'];

{ Si es una direccion IP escrita con sus numeros, preguntado a Windows; y las que tiene un nombre: '1.2.3.4'. }
function Resuelve(const AQue: string; ASoloNumeros: Boolean; out ADirecciones: TArray<string>): Boolean;
var
  Pide: TAddrInfoW;
  Salen: PAddrInfoW;
begin
  ADirecciones := nil;
  Pide := Default(TAddrInfoW);
  Pide.ai_family := AF_UNSPEC;
  if ASoloNumeros then
    Pide.ai_flags := 4; // AI_NUMERICHOST
  Result := GetAddrInfoW(PChar(AQue), nil, Pide, Salen) = 0;
  if not Result then
    Exit;
  var S := Salen;
  while S <> nil do
  begin
    if S.ai_family = AF_INET then
      ADirecciones := ADirecciones + [string(AnsiString(inet_ntoa(PSockAddrIn(S.ai_addr).sin_addr)))];
    S := S.ai_next;
  end;
  FreeAddrInfoW(Salen^);
end;

{ El nombre del host de PG si la red lo resuelve y vuelve a su IP ('' si no): el caso real de L14. }
function NombreDelHost(const AIp: string): string;
var
  Datos: TWSAData;
  Suyas: TArray<string>;
begin
  Result := '';
  WSAStartup($0202, Datos);
  try
    var Donde := inet_addr(PAnsiChar(AnsiString(AIp)));
    var Quien := gethostbyaddr(@Donde, SizeOf(Donde), AF_INET);
    if (Quien <> nil) and Resuelve(string(AnsiString(Quien.h_name)), False, Suyas) and (TArray.IndexOf<string>(Suyas, AIp) >= 0) then
      Result := string(AnsiString(Quien.h_name));
  finally
    WSACleanup;
  end;
end;

{ Las direcciones IP que hay en un texto (con su zona %n fuera). }
function Direcciones(const ATexto: string): TArray<string>;
var
  Datos: TWSAData;
  Nada: TArray<string>;
begin
  Result := nil;
  WSAStartup($0202, Datos);
  for var C in Todas(ATexto, '[0-9A-Fa-f.:%]+') do
  begin
    var Sola := EnDos(C.TrimRight(['.', ':']), '%')[0];
    // (un numero suelto tambien lo toma Windows por una direccion: 5432 es 0.0.21.56)
    if (Sola.Contains(':') or (Sola.CountChar('.') = 3)) and Resuelve(Sola, True, Nada) then
      Result := Result + [C];
  end;
  WSACleanup;
end;

{ Las seis filas, con las formas de cada motor. }
function LasSeis(const APrefijo, ASi, ANo: string): string;
begin
  var V: TArray<string> := nil;
  for var I := 0 to High(NOMBRES_) do
    V := V + [Format('(%d, %s''%s'', ''%d-%.2d-01'', %.2f, %s)', [I + 1, APrefijo, NOMBRES_[I], 2024 + I mod 2, I + 1, (I + 1) * 1.5,
      IfThen(Odd(I), ASi, ANo)], TFormatSettings.Invariant)];
  Result := string.Join(', ', V);
end;

function QuitaMs: string;
begin
  Result := '';
  for var T in [HIJA, TABLA, SUMAS] do
    Result := Result + Format('IF OBJECT_ID(''dbo.%0:s'') IS NOT NULL DROP TABLE dbo.%0:s; ', [T]);
end;

function QuitaPg: string;
begin
  Result := Format('DROP TABLE IF EXISTS %s; DROP TABLE IF EXISTS %s; DROP TABLE IF EXISTS %s;', [HIJA, TABLA, SUMAS]);
end;

function CreaMs: string;
begin
  Result := QuitaMs + Format('CREATE TABLE dbo.%0:s (id int PRIMARY KEY, nombre nvarchar(60) NULL, alta datetime2 NULL, ' +
    'importe decimal(10,2) NULL, activo bit NULL, foto varbinary(100) NULL); INSERT INTO dbo.%0:s (id, nombre, alta, importe, activo) ' +
    'VALUES %1:s; UPDATE dbo.%0:s SET foto = 0x010203 WHERE id = 1; ', [TABLA, LasSeis('N', '1', '0')]) +
    Format('CREATE TABLE dbo.%0:s (id int PRIMARY KEY, padre int NULL REFERENCES dbo.%1:s(id), nota nvarchar(max) NULL); ' +
    'CREATE INDEX ix_%0:s_padre ON dbo.%0:s(padre); INSERT INTO dbo.%0:s (id, padre, nota) VALUES (1, 2, ' +
    'REPLICATE(CAST(N''x'' AS nvarchar(max)), %2:d)); ', [HIJA, TABLA, LARGO]) +
    Format('CREATE TABLE dbo.%0:s (id int PRIMARY KEY, g int, v int); INSERT INTO dbo.%0:s (id, g, v) VALUES %1:s;', [SUMAS, FILAS_SUMAS]);
end;

function CreaPg: string;
begin
  Result := QuitaPg + Format(' CREATE TABLE %0:s (id int PRIMARY KEY, nombre varchar(60), alta timestamp, importe numeric(10,2), ' +
    'activo boolean, foto bytea); INSERT INTO %0:s (id, nombre, alta, importe, activo) VALUES %1:s; ' +
    'UPDATE %0:s SET foto = ''\x010203'' WHERE id = 1; ', [TABLA, LasSeis('', 'true', 'false')]) +
    Format('CREATE TABLE %0:s (id int PRIMARY KEY, padre int REFERENCES %1:s(id), nota text); CREATE INDEX ix_%0:s_padre ON %0:s(padre); ' +
    'INSERT INTO %0:s (id, padre, nota) VALUES (1, 2, repeat(''x'', %2:d)); ', [HIJA, TABLA, LARGO]) +
    Format('CREATE TABLE %0:s (id int PRIMARY KEY, g int, v int); INSERT INTO %0:s (id, g, v) VALUES %1:s;', [SUMAS, FILAS_SUMAS]);
end;

{ rows de la tabla, con lo que se le ponga. }
function TDbLecturas129.Filas_(const AMas: array of const): string;
begin
  Result := Db(Con(Dic(['command', 'rows', 'db', D, 'table', TABLA]), AMas));
end;

{ Los id de una respuesta de rows, por su orden: '1 2'. Una que no trae filas lo dice. }
function TDbLecturas129.Ids(const R: string): string;
begin
  var J := TJson.De(R)['rows'];
  Result := IfThen(J.EsLista, string.Join(' ', J.TextosDe(['id'])), '(sin filas)');
end;

procedure TDbLecturas129.LoBasico;
begin
  var R := Db(['command', 'tables', 'db', D]);
  var Tablas_ := TJson.De(R)['tables'];
  Check(Format('L1 %s tables: la de la bateria, y ninguna de information_schema ni pg_catalog', [Motor]), Tablas_.Trae(TABLA) and
    not Alguno(Tablas_.Textos, function(const N: string): Boolean
      begin
        Result := StartsText('pg_', N) or StartsText('_pg_', N) or StartsText('information_schema', N);
      end) and not Tablas_.Trae('columns'), Copy(R, 1, 300));
  R := Db(['command', 'fields', 'db', D, 'table', TABLA]);
  var Campos := PorClave(TJson.De(R)['fields'].Lista, 'name');
  Check(Format('L2 %s fields: los seis, id clave, nombre con su longitud y nulos', [Motor]), Iguales(TJson.De(R)['fields'].TextosDe(['name']),
    ['id', 'nombre', 'alta', 'importe', 'activo', 'foto']) and Campos['id']['key'].Si and Campos['id']['nullable'].No and
    (Campos['nombre']['length'].Num = 60) and (Campos['importe']['scale'].Num = 2), Copy(R, 1, 500));
  R := Filas_(['order', 'id']);
  var J := TJson.De(R);
  var F1 := J['rows[0]'];
  Check(Format('L3 %s rows: total 6, sus tipos JSON, el binario fuera por defecto', [Motor]), (J['total'].Num = 6) and (J['shown'].Num = 6) and
    J['hasMore'].No and F1['id'].EsEntero and (F1['id'].Num = 1) and (F1['nombre'].Txt = 'Ana 50%') and (Flotante(F1['importe'].Txt) = 1.5) and
    not F1['importe'].EsTexto and F1['activo'].No and (F1['alta'].Txt = FechaDe(Motor, '2024-01-01T00:00:00')) and not F1.Trae('foto') and
    Es(J['note'].Txt, SN_DB_ROWS), Copy(R, 1, 600));
  R := Filas_(['fields', Lista(['id', 'foto']), 'filters', Lista([Obj(['field', 'id', 'op', 'equals', 'value', 1])])]);
  Check(Format('L3 %s ...el binario pedido, por su tamano', [Motor]), TJson.De(R)['rows[0].foto'].Txt = '(binary, 3 bytes)', Copy(R, 1, 300));
end;

procedure TDbLecturas129.LosFiltros;

  { Un caso: su titulo, los filtros en JSON y los id que tienen que salir. }
  function ConEsos(const AFiltros: string): string;
  begin
    Result := Filas_(['fields', Lista(['id']), 'order', 'id', 'filters', TJSONObject.ParseJSONValue(AFiltros)]);
  end;

begin
  var Casos: TArray<TArray<string>> := [
    ['equals 3', '[{"field": "id", "op": "equals", "value": 3}]', '3'],
    ['equals "3" (texto: PG no compara entero con texto)', '[{"field": "id", "op": "equals", "value": "3"}]', '3'],
    ['contains "50%" literal', '[{"field": "nombre", "op": "contains", "value": "50%"}]', '1'],
    ['contains "a_b" literal', '[{"field": "nombre", "op": "contains", "value": "a_b"}]', '2'],
    ['contains la barra', '[{"field": "nombre", "op": "contains", "value": "casa\\"}]', '6'],
    ['starts_with "cas"', '[{"field": "nombre", "op": "starts_with", "value": "cas"}]', '5 6'],
    ['words "x casa"', '[{"field": "nombre", "op": "words", "value": "x casa"}]', '6'],
    ['greater importe 4.5', '[{"field": "importe", "op": "greater", "value": 4.5}]', '4 5 6'],
    ['activo equals true', '[{"field": "activo", "op": "equals", "value": true}]', '2 4 6'],
    ['alta >= 2025-01-01', '[{"field": "alta", "op": "greater_or_equal", "value": "2025-01-01"}]', '2 4 6'],
    // una fecha sin zona es la que se escribe: la RTL la tomaba por UTC y la pasaba a hora local (TryISO8601ToDate con
    // AReturnUTC=False; medido el 6-nov-2026: 04:05 se guardaba como 05:05)
    ['alta equals 2025-02-01, sin mover la hora', '[{"field": "alta", "op": "equals", "value": "2025-02-01"}]', '2'],
    // in: uno de una lista (1.38; un informe de campo: 73 textos eran 73 llamadas)
    ['in [2, 4, 99]', '[{"field": "id", "op": "in", "value": [2, 4, 99]}]', '2 4'],
    ['in con el numero como texto, y otro filtro',
      '[{"field": "id", "op": "in", "value": ["2", "3", "4"]}, {"field": "activo", "op": "equals", "value": true}]', '2 4'],
    ['empty foto false', '[{"field": "foto", "op": "empty", "value": false}]', '1'],
    ['dos filtros (AND)', '[{"field": "activo", "op": "equals", "value": "yes"}, {"field": "importe", "op": "less", "value": "7"}]', '2 4']];
  for var C in Casos do
  begin
    var R := ConEsos(C[1]);
    Check(Format('L4 %s %s', [Motor, C[0]]), Ids(R) = C[2], Dice([Ids(R), Copy(R, 1, 300)]));
  end;
  var Muchos := '[' + string.Join(', ', CadaNumero(0, 500, function(I: Integer): string
    begin
      Result := I.ToString;
    end)) + ']';
  Casos := [['una lista vacia', '[]'], ['un valor suelto', '3'], ['un nulo dentro', '[2, null]'], ['uno que no cabe en el campo',
    '[2, "casa"]'], ['mas de 500', Muchos]];
  for var C in Casos do
  begin
    var R := Filas_(['filters', TJSONObject.ParseJSONValue('[{"field": "id", "op": "in", "value": ' + C[1] + '}]')]);
    Check(Format('L4 %s in con %s: se niega con DB-014', [Motor, C[0]]), Es(R, SR_DB_ENTRADA_FMT) and not R.Contains('"rows"'), Copy(R, 1, 300));
  end;
  // una clave que nadie lee en un filtro se IGNORABA (en un update o un delete, tocaba mas filas de las que se pedian): ahora se niega,
  // con todas las que sobran (revisor del paisaje de la 1.30)
  var R := Filas_(['fields', Lista(['id']), 'filters', Lista([Obj(['field', 'id', 'op', 'equals', 'value', 3, 'negate', True, 'or', 1])])]);
  var T := R.Replace('\"', '"');
  Check(Format('L4b %s un filtro con claves que nadie lee: se niega nombrandolas todas', [Motor]), Rechazado(R) and T.Contains('"negate"') and
    T.Contains('"or"') and not T.Contains('"rows"'), Copy(R, 1, 300));
  R := Db(['command', 'summary', 'db', D, 'table', TABLA, 'values', Lista([Obj(['field', 'importe', 'op', 'sum', 'as', 'total'])])]);
  Check(Format('L4b %s un agregado con una clave que nadie lee: se niega', [Motor]), Rechazado(R) and R.Replace('\"', '"').Contains('"as"'),
    Copy(R, 1, 300));
  R := ConEsos('[{"field": "nombre", "op": "contains", "value": "ana"}]');
  // la collation decide: Modern_Spanish_CI_AI no distingue acentos (Anade entra), PG si (medido el 6-nov)
  Check(Format('L4 %s contains "ana" sin mayusculas, con los acentos de su collation', [Motor]), Ids(R) = IfThen(Motor = 'mssql', '1 2 4',
    '1 2'), Dice([Ids(R), Copy(R, 1, 300)]));
end;

procedure TDbLecturas129.LasPaginas;
begin
  var R := Filas_(['fields', Lista(['id']), 'order', 'id', 'filters', Lista([]), 'limit', 2, 'offset', 2]);
  // F1-8 (1.29): la pagina por EL paginador de las listas, como delphi_search o delphi_list
  var J := TJson.De(R);
  Check(Format('L5 %s order id, limit 2, offset 2: [3, 4], total 6, shown 2, hasMore y nextOffset 4', [Motor]), (Ids(R) = '3 4') and
    (J['total'].Num = 6) and (J['shown'].Num = 2) and (J['offset'].Num = 2) and J['hasMore'].Si and (J['nextOffset'].Num = 4), Copy(R, 1, 300));
  R := Filas_(['fields', Lista(['id']), 'order', 'importe desc', 'filters', Lista([]), 'limit', 1]);
  Check(Format('L5 %s order importe desc, limit 1: el 6', [Motor]), Ids(R) = '6', Copy(R, 1, 200));
  R := Filas_(['fields', Lista(['nombre', 'id']), 'limit', 1, 'order', 'id']);
  Check(Format('L6 %s fields: solo los pedidos', [Motor]), MismoJson(TJson.De(R)['rows[0]'], Dic(['nombre', 'Ana 50%', 'id', 1])),
    Copy(R, 1, 300));
  // DB-P1 (1.29): sin order, las filas van por la clave primaria, y con un order que repite valores, la clave desempata: la pagina
  // siguiente no repite ni salta filas. ROJO en PG contra 958be0fe: el UPDATE de la fila 1 la llevo al final del heap y sin ORDER BY salia
  // 2,3,4,5,6,1
  R := Filas_(['fields', Lista(['id']), 'limit', 2, 'offset', 2]);
  Check(Format('L16 %s sin order, limit 2, offset 2: [3, 4] (por la clave primaria)', [Motor]), Ids(R) = '3 4', Copy(R, 1, 300));
  R := Filas_(['fields', Lista(['id']), 'order', 'activo', 'filters', Lista([]), 'limit', 2, 'offset', 1]);
  Check(Format('L16 %s order activo (valores repetidos), limit 2, offset 1: [3, 5] (desempata la clave)', [Motor]), Ids(R) = '3 5',
    Copy(R, 1, 300));
end;

procedure TDbLecturas129.LosGrupos;

  function Resumen(const AMas: array of const): string;
  begin
    Result := Db(Con(Dic(['command', 'summary', 'db', D, 'table', TABLA]), AMas));
  end;

  function SonEsos(const R, AGrupos: string): Boolean;
  begin
    Result := TJson.De(R)['groups'].Hay and MismoJson(TJson.De(R)['groups'], TJson.De(AGrupos));
  end;

begin
  var R := Resumen(['group', Lista(['alta:year']), 'values', Lista([Obj(['field', 'importe', 'op', 'sum'])]), 'order', 'alta:year']);
  Check(Format('L7 %s summary por anyo: suma y n, y total 2 (los grupos, contados por la base)', [Motor]), SonEsos(R,
    '[{"alta:year": 2024, "sum_importe": 13.5, "n": 3}, {"alta:year": 2025, "sum_importe": 18.0, "n": 3}]') and
    (TJson.De(R)['total'].Num = 2) and TJson.De(R)['hasMore'].No, Copy(R, 1, 400));
  // DB-P3: summary pagina con offset, y sus grupos desempatan por sus campos (n empata 3 y 3)
  R := Resumen(['group', Lista(['activo']), 'limit', 1, 'offset', 1]);
  var J := TJson.De(R);
  Check(Format('L17 %s summary con offset 1 y limit 1: el segundo grupo (activo verdadero), su offset y total 2', [Motor]), SonEsos(R,
    '[{"activo": true, "n": 3}]') and (J['offset'].Num = 1) and (J['total'].Num = 2) and J['hasMore'].No, Copy(R, 1, 300));
  J := TJson.De(Resumen(['group', Lista(['activo']), 'limit', 1]));
  Check(Format('L17 %s ...y la primera pagina: hasMore y nextOffset 1', [Motor]), (J['shown'].Num = 1) and J['hasMore'].Si and
    (J['nextOffset'].Num = 1), J.Txt);
  // DB-P5: fields dice las claves ajenas y los indices (del catalogo de la base)
  J := DbJ(['command', 'fields', 'db', D, 'table', HIJA]);
  var Fks := J['foreignKeys'].Lista;
  var DelPadre := False;
  var Primario := False;
  for var I in J['indexes'].Lista do
  begin
    var Suyos := string.Join(' ', I['fields'].Textos);
    DelPadre := DelPadre or (Suyos = 'padre');
    Primario := Primario or ((Suyos = 'id') and I['primary'].Si);
  end;
  Check(Format('L18 %s fields: la clave ajena padre -> %s(id) y los indices (el primario y el de padre)', [Motor, TABLA]),
    (Length(Fks) = 1) and Iguales(Fks[0]['fields'].Textos, ['padre']) and SameText(Fks[0]['references'].Txt, TABLA) and
    Iguales(Fks[0]['referencedFields'].Textos, ['id']) and Primario and DelPadre, J.Txt);
  // DB-P4: un texto largo va cortado y lo dice (la primera fila va siempre: entraba entero)
  R := Db(['command', 'rows', 'db', D, 'table', HIJA, 'fields', Lista(['nota'])]);
  var Nota := TJson.De(R)['rows[0].nota'];
  Check(Format('L19 %s una nota de %d caracteres: {text, length, truncated}, cortada a 20.000', [Motor, LARGO]), Nota.EsObjeto and
    Nota['truncated'].Si and (Nota['length'].Num = LARGO) and (Length(Nota['text'].Txt) = 20000), Copy(Nota.Txt, 1, 200));
  R := Resumen(['values', Lista([Obj(['field', 'importe', 'op', 'max'])]), 'filters', Lista([Obj(['field', 'activo', 'op', 'equals', 'value',
    True])])]);
  Check(Format('L8 %s summary sin grupo: una fila con los totales (total 1)', [Motor]), SonEsos(R, '[{"max_importe": 9.0, "n": 3}]') and
    (TJson.De(R)['total'].Num = 1), Copy(R, 1, 300));
  R := Resumen(['table', SUMAS, 'group', Lista(['g']), 'order', 'g', 'values', Lista([Obj(['field', 'v', 'op', 'sum']), Obj(['field', 'v', 'op',
    'avg']), Obj(['field', 'v', 'op', 'count'])])]);
  Check(Format('L20 %s summary de un int: la suma que no cabe en un int (4000000000) y el promedio de 1 y 2 (1.5)', [Motor]), SonEsos(R,
    '[{"g": 1, "sum_v": 4000000000, "avg_v": 2000000000, "count_v": 2, "n": 2}, ' +
    '{"g": 2, "sum_v": 3, "avg_v": 1.5, "count_v": 2, "n": 2}]'), Copy(R, 1, 400));
end;

procedure TDbLecturas129.LasNegativas;
begin
  var T := '", "table": "' + TABLA + '"';
  // los argumentos como los escribe Python, que van en el titulo
  var Casos: TArray<TArray<string>> := [
    ['{"command": "rows", "db": "' + D + '", "table": "no_existe_129"}', SR_DB_TABLA_FMT, 'SR_DB_TABLA_FMT'],
    ['{"command": "rows", "db": "' + D + T + ', "fields": ["no_existe"]}', SR_DB_CAMPO_FMT, 'SR_DB_CAMPO_FMT'],
    ['{"command": "rows", "db": "' + D + T + ', "filters": [{"field": "id", "op": "like", "value": 1}]}', SR_DB_ENTRADA_FMT,
      'SR_DB_ENTRADA_FMT'],
    ['{"command": "rows", "db": "' + D + T + ', "filters": [{"field": "id", "op": "equals", "value": "abc"}]}', SR_DB_ENTRADA_FMT,
      'SR_DB_ENTRADA_FMT'],
    ['{"command": "rows", "db": "' + D + T + ', "filters": [{"field": "id", "op": "contains", "value": "1"}]}', SR_DB_ENTRADA_FMT,
      'SR_DB_ENTRADA_FMT'],
    ['{"command": "summary", "db": "' + D + T + ', "group": ["nombre:year"]}', SR_DB_PARTE_FMT, 'SR_DB_PARTE_FMT'],
    ['{"command": "rows", "db": "' + D + T + ', "order": "id sideways"}', SR_DB_ORDEN_FMT, 'SR_DB_ORDEN_FMT'],
    ['{"command": "tables", "db": "' + D + T + '}', SR_DB_NO_VA_CON_COMANDO_FMT, 'SR_DB_NO_VA_CON_COMANDO_FMT'],
    ['{"command": "rows", "db": "' + D + '"}', SR_DB_FALTA_FMT, 'SR_DB_FALTA_FMT']];
  for var C in Casos do
  begin
    var R := Db(Con(TJson.De(C[0]), []));
    Check(Format('L9 %s %s -> %s', [Motor, Copy(C[0], 1, 90), C[2]]), Abre(R, C[1]), Copy(R, 1, 300));
  end;
end;

procedure TDbLecturas129.SoloEnPg;
begin
  var R := Db(['command', 'tables', 'db', PROYECTO + '/pg_mala']);
  Check('L12 PG con contrasena mala: DB-009 enmascarado', Abre(R, SR_DB_NO_ABRE_FMT) and R.Contains(PROYECTO + '/pg_mala'), Copy(R, 1, 400));
  R := Db(['command', 'tables', 'db', PROYECTO + '/pg_sin_clave']);
  Check('L13 PG SIN contrasena NO conecta (libpq no lee el pgpass de la cuenta)', Abre(R, SR_DB_NO_ABRE_FMT) and
    not TJson.De(R)['tables'].Hay, Copy(R, 1, 400));
  R := Db(['command', 'tables', 'db', PROYECTO + '/pg_local']);
  Check('L14 PG por nombre (localhost, puerto cerrado): DB-009 sin las direcciones que resolvio libpq', Abre(R, SR_DB_NO_ABRE_FMT) and
    R.Contains(PROYECTO + '/pg_local') and (Direcciones(R) = nil), Dice([Junta(Direcciones(R)), Copy(R, 1, 400)]));
  if NombrePg <> '' then
  begin
    R := Db(['command', 'tables', 'db', PROYECTO + '/pg_nombrado']);
    Check('L14 PG por el nombre de su host: DB-009 sin su direccion ni la de este servidor', Abre(R, SR_DB_NO_ABRE_FMT) and
      (Direcciones(R) = nil), Length(Direcciones(R)).ToString);
  end
  else
    Writeln('NOTA: L14 el host de PG no tiene un nombre que la red resuelva: solo se mide localhost');
  // L15 (CH3 de la 1.29): lo que el json no dice, libpq lo tomaba del ENTORNO del servidor. Un servidor con variables PG* hostiles abre la
  // base como uno sin ellas. ROJO contra 958be0fe: DB-009 (medido: PGSSLMODE=require cambiaba la conexion; PGSERVICE pide un servicio que
  // no existe). 192.0.2.1 es de documentacion: no responde nunca
  var Hostil: TCliente := Arranca(['DELPHI_MCP_DB_PROJECTS=' + PROYECTO, 'PGSSLMODE=require', 'PGSERVICE=no_existe_l15',
    'PGHOSTADDR=192.0.2.1', 'PGOPTIONS=-c search_path=no_existe_l15'], 120, '', '', 'db-hostil');
  R := Hostil.Call('delphi_db', ['command', 'tables', 'db', PROYECTO + '/pg']);
  Respuestas := Respuestas + [R];
  Cierra(Hostil);
  Check('L15 PG con PGSSLMODE, PGSERVICE, PGHOSTADDR y PGOPTIONS en el entorno del servidor: abre como sin ellas (la tabla de la bateria en ' +
    'su esquema)', TJson.De(R)['tables'].Trae(TABLA), Copy(R, 1, 400));
end;

procedure TDbLecturas129.Mide;

  function Esc(const S: string): string;
  begin
    Result := S.Replace('\', '\\').Replace(':', '\:');
  end;

begin
  Prepara;
  NombrePg := NombreDelHost(Pg['server'].Txt);
  var Bases := Obj(['mssql', Entrada(Ms, ['access', 'read']), 'pg', Entrada(Pg, ['access', 'read']), 'caida', Obj(['server', '192.0.2.1',
    'database', 'x', 'user', 'x', 'password', 'x', 'engine', 'MSSQL', 'provider', 'FIREDAC', 'access', 'read']), 'pg_mala', Entrada(Pg,
    ['password', 'clave-mal-129', 'access', 'read']), 'pg_sin_clave', Entrada(Pg, ['password', '', 'access', 'read']), 'pg_local',
    Entrada(Pg, ['server', 'localhost', 'port', '59999', 'access', 'read'])]);
  if NombrePg <> '' then
    Anade(Bases, ['pg_nombrado', Entrada(Pg, ['server', NombrePg, 'database', 'nope_l14', 'access', 'read'])]);
  Conexiones(Bases);
  try
    var Medidos := EnLosDos(CreaMs, CreaPg, 'de la red no responde o no deja crear ' + TABLA);
    // L13 con la amenaza DENTRO: un pgpass con la credencial de PG que libpq encontraria por PGPASSFILE. El entorno de las baterias no
    // llega al pgpass de la cuenta, y L13 pasaba igual contra el mutante sin el passfile (medido el 6-nov-2026): una verde por el motivo
    // equivocado. Se borra con la carpeta
    EscribeCrudo(Base + '\cuenta.pgpass', AUtf8(Format('%s:%s:*:%s:%s'#10, [Esc(Pg['server'].Txt), UnoUOtro(Pg['port'].Txt, '5432'),
      Esc(Pg['user'].Txt), Esc(Pg['password'].Txt)])));
    LevantaDb('db-lecturas', ['PGPASSFILE=' + Base + '\cuenta.pgpass']);
    for var M in Medidos do
    begin
      Motor := M;
      D := PROYECTO + '/' + Motor;
      LoBasico;
      LosFiltros;
      LasPaginas;
      LosGrupos;
      LasNegativas;
    end;
    var T0 := Segundos;
    var R := Db(['command', 'tables', 'db', PROYECTO + '/caida'], 60);
    var Seg := Segundos - T0;
    Check(Format('L11 una base que no responde: DB-007 dentro del plazo (%.1f s)', [Seg]), Abre(R, SR_DB_NO_RESPONDE_FMT) and (Seg < 20),
      Copy(R, 1, 300));
    if TArray.IndexOf<string>(Medidos, 'pg') >= 0 then
      SoloEnPg;
    // el detalle de un fallo dice CUALES (su posicion), nunca el secreto ni un trozo
    Check(Format('L10 ningun secreto del json en ninguna respuesta (%d respuestas)', [Length(Respuestas)]), Fugas = '',
      'secretos que aparecen: posiciones ' + Fugas);
  finally
    Cierra(Srv);
    SqlMs(QuitaMs);
    SqlPg(QuitaPg);
  end;
end;

initialization
  Apunta('db_lecturas_129', 'delphi_db 1.29 (lecturas, MSSQL y PG)', TDbLecturas129);

end.
