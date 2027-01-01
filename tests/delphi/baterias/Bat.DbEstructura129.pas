unit Bat.DbEstructura129;

{ delphi_db 1.29 (C5, DB-P6): create-table y create-view, en MSSQL y PostgreSQL, solo donde el json de conexiones
  da access create (1.29.1: eran readonly:false +
    allowCreate:true). El SQL de una tabla lo compone EL generador de FireDAC para cada motor
  (GenerateCreateTable, sin goSkipUnsupTypes: un tipo que el motor no tiene lo niega el, no se salta); el de una
  vista es CREATE VIEW <vista> AS SELECT <campos> FROM <tabla>, sin filtros (un WHERE pediria literales y las macros
  de texto de FireDAC dejan el SQL sin cerrar con una comilla: medido el 7-nov-2026 con la sonda MideDdl129). Nunca
  DROP ni ALTER: un nombre que ya existe se niega.

    S1  create-table tipica (clave autoincremental, texto con tamano y obligatorio, decimal, fecha, booleano, memo y
        una columna 'real' - palabra reservada que el generador cita -): la respuesta da el SQL ejecutado, tables la
        lista, fields la lee como la nombra la base, y un insert sin id le da su clave. ROJO contra 166bea8b (no habia
        create-table: DB-006)
    S2  el permiso: con access write DB-023; con access read DB-017 (el de leer manda); un access que no es
        read/write/create = la entrada no se usa (unusable); connections dice el access de cada una
    S3  un nombre que ya es una tabla o una vista: DB-024, nada cambia
    S4  un tipo que el motor no tiene (MSSQL: dtTimeIntervalFull; PG: dtCursorRef): DB-010 con el -353 de FireDAC y
        la tabla no existe (tampoco su otra columna)
    S5  la forma, antes de abrir la base: nombres que no son identificadores (DB-025), un tipo que FireDAC no tiene,
        una clave de entrada desconocida, numeros y si/no de otro tipo, una columna repetida (DB-014), la lista (DB-015),
        un decimal (dtFmtBCD, dtBCD) sin precision o sin escala (DB-014: el generador escribia DECIMAL(64), PG lo
        guardaba sin decimales y MSSQL lo negaba - test completo de Hermes, 10-nov-2026). ROJO contra c11bcc4e
    S6  create-view con fields y sin ellos (todas): rows por la vista lee la fila; filters no va con create-view (DB-020)
    S7  mayusculas: la tabla y la vista nuevas siguen LA regla del generador (PG: en minusculas, como sin comillas;
        MSSQL: tal cual)
    S8  un servidor --readonly niega create-table y create-view en la puerta (READ-002)
    S9  ningun secreto del json en ninguna respuesta

  De tests\python\test_db_estructura_129.py. }

interface

implementation

uses
  System.JSON, System.Generics.Collections, Bat.Db, System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TDbEstructura129 = class(TPruebaDb)
  strict private
    D, Motor: string;
    Antes: TJson; // lo que dice fields de la tabla recien creada
    function Tablas_: TJson;
    function Hay(const AClave, ANombre: string): Boolean;
    function Crea(const ANombre: string; AColumnas: TJSONArray; const ADonde: string = ''): string;
    function Vista_(const AVista: string; const AMas: array of const): string;
    procedure LaTabla;
    procedure SinPermiso;
    procedure LaVista;
    procedure LasMayusculas;
    procedure LasFormas;
  public
    procedure Mide; override;
  end;

const
  TABLA = 't_db129c';
  VISTA = 'v_db129c';
  VISTA_TODA = 'v_db129c_toda';
  RARA = 't_db129c_rara';
  MIXTA = 'TDb129Mixta';
  VISTA_MIXTA = 'VDb129Mixta';
  FORMA = 't_db129c_f'; // la de S5: no se crea nunca (un build sin la negativa del decimal la creaba, y la limpieza la quita)
  NOMBRE = #$00C1'nade '#$0416' O''Brien';
  COLUMNAS = '[{"name": "id", "type": "dtInt32", "key": true, "autoinc": true},' +
    '{"name": "nombre", "type": "dtWideString", "size": 60, "required": true},' +
    '{"name": "importe", "type": "dtFmtBCD", "precision": 10, "scale": 2}, {"name": "alta", "type": "dtDateTime"},' +
    '{"name": "activo", "type": "dtBoolean"}, {"name": "nota", "type": "dtWideMemo"}, {"name": "real", "type": "dtDouble"}]';

function LimpiaMs: string;
begin
  Result := '';
  for var V in [VISTA, VISTA_TODA, VISTA_MIXTA] do
    Result := Result + Format('IF OBJECT_ID(''dbo.%0:s'') IS NOT NULL DROP VIEW dbo.%0:s; ', [V]);
  for var T in [TABLA, RARA, MIXTA, FORMA] do
    Result := Result + Format('IF OBJECT_ID(''dbo.%0:s'') IS NOT NULL DROP TABLE dbo.%0:s; ', [T]);
end;

function LimpiaPg: string;
begin
  Result := Format('DROP VIEW IF EXISTS %s, %s, %s; DROP TABLE IF EXISTS %s, %s, %s, %s;', [VISTA, VISTA_TODA, LowerCase(VISTA_MIXTA), TABLA,
    RARA, LowerCase(MIXTA), FORMA]);
end;

{ Una columna entera con ese nombre. }
function UnaEntera(const ANombre: string = 'id'): TJSONArray;
begin
  Result := Lista([Obj(['name', ANombre, 'type', 'dtInt32'])]);
end;

function LasColumnas: TJSONArray;
begin
  Result := TJSONObject.ParseJSONValue(COLUMNAS) as TJSONArray;
end;

function NombresDeColumnas: TArray<string>;
begin
  Result := Ordena(TJson.De(COLUMNAS).TextosDe(['name']));
end;

function EnMinusculas(const A: TArray<string>): TArray<string>;
begin
  Result := Cada(A, function(S: string): string
    begin
      Result := S.ToLower;
    end);
end;

function TDbEstructura129.Tablas_: TJson;
begin
  Result := DbJ(['command', 'tables', 'db', D]);
end;

{ Esa tabla (o esa vista) esta en la lista de la base. }
function TDbEstructura129.Hay(const AClave, ANombre: string): Boolean;
begin
  var J := Tablas_;
  Exige(J.Hay, 'tables no contesta');
  Result := TArray.IndexOf<string>(EnMinusculas(J[AClave].Textos), ANombre) >= 0;
end;

function TDbEstructura129.Crea(const ANombre: string; AColumnas: TJSONArray; const ADonde: string): string;
begin
  Result := Db(['command', 'create-table', 'db', UnoUOtro(ADonde, D), 'table', ANombre, 'columns', AColumnas]);
end;

function TDbEstructura129.Vista_(const AVista: string; const AMas: array of const): string;
begin
  Result := Db(Une(['command', 'create-view', 'db', D, 'table', TABLA, 'view', AVista], AMas));
end;

procedure TDbEstructura129.LaTabla;
begin
  // ------------------------------------------------------------------ S1
  var R := Crea(TABLA, LasColumnas);
  var J := TJson.De(R);
  Check(Format('S1 %s create-table: la tabla y el SQL que se ejecuto (DB-026). ROJO contra 166bea8b', [Motor]), SameText(J['table'].Txt,
    TABLA) and string.Join(' ', J['sql'].Textos).ToUpper.Contains('CREATE TABLE') and Abre(J['note'].Txt, SN_DB_CREADO), Copy(R, 1, 600));
  Check(Format('S1 %s ...tables la lista', [Motor]), Hay('tables', TABLA), Tablas_.Txt);
  var F := DbJ(['command', 'fields', 'db', D, 'table', TABLA]);
  Antes := F;
  var Campos := PorClave(F['fields'].Lista, 'name');
  Check(Format('S1 %s ...fields: las 7 columnas, id clave, nombre obligatorio de 60, importe 10,2, real citada y creada', [Motor]),
    Iguales(Ordena(EnMinusculas(Campos.Textos)), NombresDeColumnas) and Campos['id']['key'].Si and Campos['nombre']['nullable'].No and
    (Campos['nombre']['length'].Num = 60) and (Campos['importe']['precision'].Num = 10) and (Campos['importe']['scale'].Num = 2) and
    Campos['activo']['nullable'].Si, Copy(F.Txt, 1, 900));
  R := Db(['command', 'insert', 'db', D, 'table', TABLA, 'values', Lista([Obj(['field', 'nombre', 'value', NOMBRE]), Obj(['field', 'importe',
    'value', 12.5]), Obj(['field', 'activo', 'value', True]), Obj(['field', 'real', 'value', 1.25])])]);
  var Fs := DbJ(['command', 'rows', 'db', D, 'table', TABLA, 'fields', Lista(['id', 'nombre', 'importe', 'activo', 'real'])])['rows'];
  Check(Format('S1 %s ...un insert sin id: su clave la pone la base (1) y la fila tal cual (acentos, cirilico, comilla)', [Motor]), Fs.Hay and
    MismoJson(Fs, TJson.De(EnJson(Lista([Obj(['id', 1, 'nombre', NOMBRE, 'importe', 12.5, 'activo', True, 'real', 1.25])])))), Dice([Copy(R,
    1, 300), Fs.Txt]));
end;

procedure TDbEstructura129.SinPermiso;
begin
  // ------------------------------------------------------------------ S2
  var R := Crea('t_db129c_sin', UnaEntera, D + '_sin');
  Check(Format('S2 %s con access write: DB-023 y no existe', [Motor]), Abre(R, SR_DB_SIN_CREAR_FMT) and not Hay('tables', 't_db129c_sin'),
    Copy(R, 1, 300));
  R := Crea('t_db129c_ro', UnaEntera, D + '_ro');
  Check(Format('S2 %s con access read: DB-017 y no existe', [Motor]), Abre(R, SR_DB_SOLO_LECTURA_FMT) and not Hay('tables', 't_db129c_ro'),
    Copy(R, 1, 300));
  // ------------------------------------------------------------------ S3
  R := Crea(TABLA, UnaEntera('otra'));
  var Despues := DbJ(['command', 'fields', 'db', D, 'table', TABLA]);
  Check(Format('S3 %s create-table de una que ya existe: DB-024 y la tabla como estaba', [Motor]), Abre(R, SR_DB_YA_EXISTE_FMT) and
    Antes['fields'].Algo and (Antes.Txt = Despues.Txt), Copy(R, 1, 300));
  R := Vista_(TABLA, []);
  Check(Format('S3 %s create-view con el nombre de una tabla: DB-024', [Motor]), Abre(R, SR_DB_YA_EXISTE_FMT), Copy(R, 1, 300));
  // ------------------------------------------------------------------ S4
  var NoTiene := if Motor = 'mssql' then 'dtTimeIntervalFull' else 'dtCursorRef';
  R := Crea(RARA, Lista([Obj(['name', 'buena', 'type', 'dtInt32']), Obj(['name', 'rara', 'type', NoTiene])]));
  Check(Format('S4 %s un tipo que %s no tiene (%s): DB-010 con el -353 de FireDAC, y la tabla no existe', [Motor, Motor, NoTiene]), Abre(R,
    SR_DB_RESPONDE_FMT) and R.Contains('353') and R.Contains(NoTiene) and not Hay('tables', RARA), Copy(R, 1, 400));
end;

procedure TDbEstructura129.LaVista;
begin
  // ------------------------------------------------------------------ S6
  var R := Vista_(VISTA, ['fields', Lista(['id', 'nombre'])]);
  var J := TJson.De(R);
  Check(Format('S6 %s create-view con fields: la vista, sus campos y su SQL (una lista, como la de create-table)', [Motor]),
    SameText(J['view'].Txt, VISTA) and Iguales(EnMinusculas(J['fields'].Textos), ['id', 'nombre']) and J['sql'].EsLista and
    string.Join(' ', J['sql'].Textos).ToUpper.Contains('CREATE VIEW') and Hay('views', VISTA), Copy(R, 1, 500));
  var Fs := DbJ(['command', 'rows', 'db', D, 'table', VISTA])['rows'];
  Check(Format('S6 %s ...rows por la vista lee la fila', [Motor]), Fs.Hay and MismoJson(Fs, TJson.De(EnJson(Lista([Obj(['id', 1, 'nombre',
    NOMBRE])])))), Fs.Txt);
  R := Vista_(VISTA_TODA, []);
  Check(Format('S6 %s create-view sin fields: todas las columnas', [Motor]), Iguales(Ordena(EnMinusculas(TJson.De(R)['fields'].Textos)),
    NombresDeColumnas), Copy(R, 1, 500));
  R := Vista_('v_db129c_filtro', ['filters', Lista([Obj(['field', 'id', 'op', 'equals', 'value', 1])])]);
  Check(Format('S6 %s create-view con filters: DB-020 y no existe', [Motor]), Abre(R, SR_DB_NO_VA_CON_COMANDO_FMT) and not Hay('views',
    'v_db129c_filtro'), Copy(R, 1, 300));
end;

procedure TDbEstructura129.LasMayusculas;
begin
  // ------------------------------------------------------------------ S7
  var R1 := Crea(MIXTA, UnaEntera('Codigo'));
  var T1 := TJson.De(R1)['table'].Txt;
  var R2 := Db(['command', 'create-view', 'db', D, 'table', UnoUOtro(T1, MIXTA), 'view', VISTA_MIXTA]);
  var T2 := TJson.De(R2)['view'].Txt;
  var E1 := if Motor = 'mssql' then MIXTA else LowerCase(MIXTA);
  var E2 := if Motor = 'mssql' then VISTA_MIXTA else LowerCase(VISTA_MIXTA);
  Check(Format('S7 %s mayusculas: tabla y vista nuevas por LA regla del generador (%s, %s)', [Motor, E1, E2]), (T1 = E1) and (T2 = E2),
    Dice([Copy(R1, 1, 300), Copy(R2, 1, 300)]));
end;

{ S5: lo que se niega por su forma se niega sin abrir la base, que aqui es una que no contesta (TEST-NET). }
procedure TDbEstructura129.LasFormas;
begin
  D := PROYECTO + '/caida';
  // los argumentos (como los escribe Python, que van en el titulo), la constante, su nombre, y lo que tiene que decir
  var Decimal_ := Format(SF_DB_COLUMNA_DECIMAL_FMT, ['dtFmtBCD']);
  var Formas: TArray<TArray<string>> := [
    ['{"table": "t x", "columns": [{"name": "id", "type": "dtInt32"}]}', SR_DB_NOMBRE_NUEVO_FMT, 'SR_DB_NOMBRE_NUEVO_FMT', ''],
    ['{"table": "t;drop", "columns": [{"name": "id", "type": "dtInt32"}]}', SR_DB_NOMBRE_NUEVO_FMT, 'SR_DB_NOMBRE_NUEVO_FMT', ''],
    ['{"table": "t_db129c_f", "columns": [{"name": "a b", "type": "dtInt32"}]}', SR_DB_NOMBRE_NUEVO_FMT, 'SR_DB_NOMBRE_NUEVO_FMT', ''],
    ['{"table": "t_db129c_f", "columns": [{"name": "id", "type": "varchar"}]}', SR_DB_ENTRADA_FMT, 'SR_DB_ENTRADA_FMT',
      Format(SF_DB_COLUMNA_TIPO_FMT, ['varchar'])],
    ['{"table": "t_db129c_f", "columns": [{"name": "id", "type": "dtInt32", "nombre": "x"}]}', SR_DB_ENTRADA_FMT, 'SR_DB_ENTRADA_FMT',
      'nombre'],
    ['{"table": "t_db129c_f", "columns": [{"name": "id", "type": "dtWideString", "size": "50"}]}', SR_DB_ENTRADA_FMT, 'SR_DB_ENTRADA_FMT',
      'size'],
    ['{"table": "t_db129c_f", "columns": [{"name": "id", "type": "dtInt32", "key": "yes"}]}', SR_DB_ENTRADA_FMT, 'SR_DB_ENTRADA_FMT', 'key'],
    ['{"table": "t_db129c_f", "columns": [{"name": "id", "type": "dtInt32"}, {"name": "ID", "type": "dtInt64"}]}', SR_DB_ENTRADA_FMT,
      'SR_DB_ENTRADA_FMT', '"ID"'],
    ['{"table": "t_db129c_f", "columns": [{"type": "dtInt32"}]}', SR_DB_ENTRADA_FMT, 'SR_DB_ENTRADA_FMT', ''],
    ['{"table": "t_db129c_f", "columns": [{"name": "importe", "type": "dtFmtBCD"}]}', SR_DB_ENTRADA_FMT, 'SR_DB_ENTRADA_FMT', Decimal_],
    ['{"table": "t_db129c_f", "columns": [{"name": "importe", "type": "dtBCD", "precision": 10}]}', SR_DB_ENTRADA_FMT, 'SR_DB_ENTRADA_FMT',
      Format(SF_DB_COLUMNA_DECIMAL_FMT, ['dtBCD'])],
    ['{"table": "t_db129c_f", "columns": [{"name": "importe", "type": "dtFmtBCD", "scale": 2}]}', SR_DB_ENTRADA_FMT, 'SR_DB_ENTRADA_FMT',
      Decimal_],
    ['{"table": "t_db129c_f", "columns": []}', SR_DB_LISTA_FMT, 'SR_DB_LISTA_FMT', ''],
    ['{"table": "t_db129c_f", "columns": "no es una lista"}', SR_DB_LISTA_FMT, 'SR_DB_LISTA_FMT', ''],
    ['{"table": "t_db129c_f"}', SR_DB_FALTA_FMT, 'SR_DB_FALTA_FMT', '']];
  var T5 := Segundos;
  for var F in Formas do
  begin
    var R := Db(Con(TJson.De(F[0]), ['command', 'create-table', 'db', D]));
    Check(Format('S5 create-table %s -> %s', [Copy(F[0], 1, 70), F[2]]), Abre(R, F[1]) and ((F[3] = '') or R.Contains(F[3])), Copy(R, 1, 300));
  end;
  var R := Vista_('v x', []);
  Check('S5 create-view con un nombre que no es un identificador: DB-025', Abre(R, SR_DB_NOMBRE_NUEVO_FMT), Copy(R, 1, 300));
  R := Db(['command', 'create-view', 'db', D, 'table', TABLA]);
  Check('S5 create-view sin view: DB-011', Abre(R, SR_DB_FALTA_FMT), Copy(R, 1, 300));
  var Dt := Segundos - T5;
  Check(Format('S5 ...y todas sin abrir la base, que no contesta y tardaria su plazo en cada una (%.1f s las %d)', [Dt, Length(Formas) + 2]),
    Dt < 12);
end;

procedure TDbEstructura129.Mide;
begin
  Prepara;
  Conexiones(Obj(['mssql', Entrada(Ms, ['access', 'create']), 'pg', Entrada(Pg, ['access', 'create']), 'mssql_sin', Entrada(Ms, ['access',
    'write']), 'pg_sin', Entrada(Pg, ['access', 'write']), 'mssql_ro', Entrada(Ms, ['access', 'read']), 'pg_ro', Entrada(Pg, ['access',
    'read']), 'mala', Entrada(Ms, ['access', 'si']), 'caida', Obj(['server', '192.0.2.1', 'database', 'x', 'user', 'x', 'password', 'x',
    'engine', 'MSSQL', 'access', 'create'])]));
  try
    var Medidos := EnLosDos(LimpiaMs, LimpiaPg, 'no responde o no deja limpiar');
    LevantaDb('db-estructura');
    var J := DbJ(['command', 'connections']);
    var Accesos := PorClave(J['databases'].Lista, 'db', 'access');
    Check('S2 connections: el access de cada una (create, write, read)', (Accesos[PROYECTO + '/mssql'].Txt = 'create') and
      (Accesos[PROYECTO + '/pg'].Txt = 'create') and (Accesos[PROYECTO + '/mssql_sin'].Txt = 'write') and
      (Accesos[PROYECTO + '/pg_ro'].Txt = 'read'), Copy(J.Txt, 1, 600));
    Check('S2 un access que no es read/write/create: la entrada no se usa y dice por que', PorClave(J['unusable'].Lista, 'db', 'why')[PROYECTO +
      '/mala'].Txt.Contains(SF_DB_DEF_ACCESO), Copy(J.Txt, 1, 600));
    for var M in Medidos do
    begin
      Motor := M;
      D := PROYECTO + '/' + Motor;
      LaTabla;
      SinPermiso;
      LaVista;
      LasMayusculas;
    end;
    LasFormas;
    Cierra(Srv);
    // ---------------------------------------------------------------------- S8
    LevantaDb('db-estructura-ro', ['--readonly']);
    var R := Crea('t_db129c_ro2', UnaEntera);
    Check('S8 --readonly: create-table negado en la puerta (READ-002)', Abre(R, SR_READ_ONLY_FMT), Copy(R, 1, 300));
    R := Vista_('v_db129c_ro2', []);
    Check('S8 --readonly: create-view negado en la puerta (READ-002)', Abre(R, SR_READ_ONLY_FMT), Copy(R, 1, 300));
    Check(Format('S9 ningun secreto del json en ninguna respuesta (%d respuestas)', [Length(Respuestas)]), Fugas = '',
      'secretos que aparecen: posiciones ' + Fugas);
  finally
    Cierra(Srv);
    SqlMs(LimpiaMs);
    SqlPg(LimpiaPg);
  end;
end;

initialization
  Apunta('db_estructura_129', 'delphi_db 1.29 (create-table y create-view, MSSQL y PG)', TDbEstructura129);

end.
