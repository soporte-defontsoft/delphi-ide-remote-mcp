unit Bat.DbClave129;

{ delphi_db (1.29), lo que la pasada en vivo como agente encontro (8-nov-2026, contra bases reales de desarrollo), en
  los DOS motores enlazados (MSSQL y PostgreSQL). Las bases y su arnes, en db_arnes; el juez de cada cosa es la
  tabla que el arnes crea con su SQL.

    K1  fields dice lo que la base pone sola en un insert que no lo da: autoinc en el contador de la clave, default
        en los campos con valor por defecto, y nada en los demas (el agente lo sabia a base de DB-010, uno por
        campo). ROJO contra 0b408580
    K2  un insert sin los campos con defecto: affected 1 y la base pone los suyos (el contador y los defectos que
        fields anuncia).
    K2b (P3 de la 1.29.1) ...y la respuesta trae la fila como quedo (row): la clave que puso la base, los
        defectos. En SQL Server la tabla tiene un trigger que inserta en OTRA con su identidad (desde 1000): la
        clave tiene que ser la de esta fila (lo de SCOPE_IDENTITY y no @@IDENTITY)
    K2c ...y lo que un trigger pone en la PROPIA fila (codigo = 'K-<id>': AFTER INSERT con UPDATE en SQL Server,
        BEFORE INSERT en PostgreSQL) viene en la fila devuelta, como lo ve un dataset de ADO tras su Post (David)
    K4  un null dado a un campo con valor por defecto escribe NULL, no el defecto
    K5  un insert que la base rechaza (un obligatorio sin dar): DB-010 y nada escrito
    K6  update y delete de MAS filas que su max (por defecto 100): DB-028 con cuantas, y nada cambiado (se deshace
        en su transaccion); 100 justas pasan; con max=N, si. ROJO contra 0b408580 (tocaba las 150)
    K7  max con un comando que no es update ni delete: DB-020
    K8  tables de una base sin tablas ni vistas: la nota dice el esquema que miro (DB-029); con tablas, ninguna
        nota. Lo de "sin tablas" lo dice el arnes (si otra bateria dejo las suyas, se dice y no se mide)
    K9  ningun secreto del json en ninguna respuesta
    K10 un insert en una tabla SIN clave primaria que deja un campo a su defecto: se escribe (la base pone el
        defecto), sin row y con la nota DB-031. Con la relectura de P3 FireDAC buscaba la fila por todos sus
        campos, el defecto no casaba y SQL Server contestaba DApt-400 sin escribir nada, donde la 1.29.0 la
        escribia (hallazgo 9 del revisor de la 1.29.1)

  De tests\python\test_db_clave_129.py. }

interface

implementation

uses
  System.JSON, System.Generics.Collections, Bat.Db, System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TDbClave129 = class(TPruebaDb)
  strict private
    D, Motor: string;
    function LasFilas(const ATabla: string; const AMas: array of const): TJson;
    function LaDe(const ANombre: string): TJson;
    function Suma: string;
    procedure LosInserts;
    procedure LosTopes;
    procedure SinClave;
  public
    procedure Mide; override;
  end;

const
  TK = 't_db129k';
  TL = 't_db129k_log';
  TN = 't_db129k_n';
  TS = 't_db129k_s';

function BorraMs: string;
begin
  Result := '';
  for var T in [TK, TL, TN, TS] do
    Result := Result + Format('IF OBJECT_ID(''dbo.%0:s'') IS NOT NULL DROP TABLE dbo.%0:s; ', [T]);
end;

function BorraPg: string;
begin
  Result := Format('DROP TABLE IF EXISTS %0:s, %1:s, %2:s, %3:s; DROP FUNCTION IF EXISTS %0:s_codigo() CASCADE;', [TK, TL, TN, TS]);
end;

function CreaMs: string;
begin
  Result := BorraMs + Format('CREATE TABLE dbo.%1:s (n int IDENTITY(1000,1) PRIMARY KEY, nota nvarchar(20) NULL); ' +
    'CREATE TABLE dbo.%0:s (id int IDENTITY(1,1) PRIMARY KEY, nombre nvarchar(40) NOT NULL, estado int NOT NULL DEFAULT 5, ' +
    'marca nvarchar(10) NULL DEFAULT N''def'', obligado int NOT NULL, codigo nvarchar(20) NULL); ' +
    'CREATE TABLE dbo.%2:s (id int PRIMARY KEY, v int NOT NULL); ' +
    'CREATE TABLE dbo.%3:s (nombre nvarchar(40) NULL, v int NULL DEFAULT 7); ' +
    ';WITH n AS (SELECT 1 AS i UNION ALL SELECT i + 1 FROM n WHERE i < 150) ' +
    'INSERT INTO dbo.%2:s (id, v) SELECT i, 0 FROM n OPTION (MAXRECURSION 200);', [TK, TL, TN, TS]);
end;

{ (CREATE TRIGGER va solo en su lote) }
function DisparadorMs: string;
begin
  Result := Format('CREATE TRIGGER dbo.%0:s_tr ON dbo.%0:s AFTER INSERT AS BEGIN SET NOCOUNT ON; ' +
    'INSERT INTO dbo.%1:s (nota) SELECT N''trigger'' FROM inserted; ' +
    'UPDATE t SET codigo = N''K-'' + CAST(t.id AS nvarchar(10)) FROM dbo.%0:s t JOIN inserted i ON i.id = t.id; END;', [TK, TL]);
end;

function CreaPg: string;
begin
  Result := BorraPg + Format(' CREATE TABLE %0:s (id serial PRIMARY KEY, nombre varchar(40) NOT NULL, estado int NOT NULL DEFAULT 5, ' +
    'marca varchar(10) NULL DEFAULT ''def'', obligado int NOT NULL, codigo varchar(20) NULL);' +
    ' CREATE FUNCTION %0:s_codigo() RETURNS trigger AS $$ BEGIN NEW.codigo := ''K-'' || NEW.id; RETURN NEW; END $$ LANGUAGE plpgsql;' +
    ' CREATE TRIGGER %0:s_tr BEFORE INSERT ON %0:s FOR EACH ROW EXECUTE FUNCTION %0:s_codigo();' +
    ' CREATE TABLE %1:s (id int PRIMARY KEY, v int NOT NULL);' +
    ' CREATE TABLE %2:s (nombre varchar(40), v int DEFAULT 7);' +
    ' INSERT INTO %1:s SELECT g, 0 FROM generate_series(1, 150) g;', [TK, TN, TS]);
end;

function TDbClave129.LasFilas(const ATabla: string; const AMas: array of const): TJson;
begin
  Result := TJson.De(Db(Con(Dic(['command', 'rows', 'db', D, 'table', ATabla, 'order', 'id']), AMas)));
end;

{ La primera fila de la tabla de las claves con ese nombre. }
function TDbClave129.LaDe(const ANombre: string): TJson;
begin
  Result := LasFilas(TK, ['filters', Lista([Obj(['field', 'nombre', 'op', 'equals', 'value', ANombre])])])['rows[0]'];
end;

function TDbClave129.Suma: string;
begin
  Result := DbJ(['command', 'summary', 'db', D, 'table', TN, 'values', Lista([Obj(['field', 'v', 'op', 'sum'])])])['groups[0].sum_v'].Txt;
end;

procedure TDbClave129.LosInserts;
begin
  var J := DbJ(['command', 'tables', 'db', D]);
  Check(Format('K8 %s con tablas, ninguna nota', [Motor]), J['tables'].Trae(TK) and not J['note'].Hay, J.Txt);
  J := DbJ(['command', 'fields', 'db', D, 'table', TK]);
  // cada uno, con lo que es: contador y con defecto
  var Marcas := Cada(J['fields'].Lista, function(const F: TJson): string
    begin
      Result := F['name'].Txt + IfThen(F['autoinc'].Algo, ' autoinc') + IfThen(F['default'].Algo, ' default');
    end);
  Check(Format('K1 %s fields: autoinc en el contador, default en estado y marca, nada en nombre y obligado', [Motor]),
    Iguales(Ordena(Marcas), Ordena(['id autoinc', 'nombre', 'estado default', 'marca default', 'obligado', 'codigo'])), J.Txt);
  var R1 := DbJ(['command', 'insert', 'db', D, 'table', TK, 'values', Lista([PonCampo('nombre', ['uno']), PonCampo('obligado', [7])])]);
  var F1 := LaDe('uno');
  Check(Format('K2 %s insert sin los campos con defecto: affected 1 y la base pone el contador y los defectos', [Motor]),
    (R1['affected'].Num = 1) and F1['id'].EsEntero and (F1['estado'].Num = 5) and (F1['marca'].Txt = 'def'), Dice([R1.Txt, F1.Txt]));
  var Row1 := R1['row'];
  Check(Format('K2b %s ...y la respuesta trae la fila como quedo: su clave (no la del trigger) y los defectos', [Motor]),
    Row1['id'].Hay and (Row1['id'].Txt = F1['id'].Txt) and (Row1['estado'].Num = 5) and (Row1['marca'].Txt = 'def') and
    (Row1['nombre'].Txt = 'uno') and (Row1['obligado'].Num = 7), Dice([Row1.Txt, F1.Txt]));
  Check(Format('K2c %s ...y lo que un trigger pone en la propia fila (codigo) viene en la fila devuelta', [Motor]),
    (F1['codigo'].Txt = 'K-' + F1['id'].Txt) and (Row1['codigo'].Txt = F1['codigo'].Txt), Dice([Row1.Txt, F1.Txt]));
  var R2 := DbJ(['command', 'insert', 'db', D, 'table', TK, 'values', Lista([PonCampo('nombre', ['nulo']), PonCampo('obligado', [1]), PonCampo('marca',
    [Nulo])])]);
  var Fn := LaDe('nulo');
  // (un null que esta: la clave viene, y no dice nada)
  Check(Format('K4 %s un null dado a un campo con defecto escribe NULL, no el defecto (tambien en la fila devuelta)', [Motor]),
    (R2['affected'].Num = 1) and Fn.Trae('marca') and not Fn['marca'].Algo and R2['row'].Trae('marca') and not R2['row']['marca'].Algo,
    Dice([R2.Txt, Fn.Txt]));
  var Antes := LasFilas(TK, [])['total'].Txt;
  var R := Db(['command', 'insert', 'db', D, 'table', TK, 'values', Lista([PonCampo('nombre', ['sin obligado'])])]);
  Check(Format('K5 %s un insert que la base rechaza: DB-010 y nada escrito', [Motor]), Abre(R, SR_DB_RESPONDE_FMT) and (Antes <> '') and
    (LasFilas(TK, [])['total'].Txt = Antes), Copy(R, 1, 300));
end;

procedure TDbClave129.LosTopes;

  function Todas_: TJSONArray;
  begin
    Result := Lista([Obj(['field', 'id', 'op', 'greater', 'value', 0])]);
  end;

  function Update(AValor: Integer; AFiltros: TJSONArray; const AMas: array of const): string;
  begin
    Result := Db(Une(['command', 'update', 'db', D, 'table', TN, 'values', Lista([PonCampo('v', [AValor])]), 'filters', AFiltros], AMas));
  end;

begin
  var R := Update(1, Todas_, []);
  Check(Format('K6 %s update de 150 filas sin max: DB-028 con cuantas y nada cambiado', [Motor]), Abre(R, SR_DB_TOCARIA_FMT) and
    R.Contains('150') and (Suma = '0'), Copy(R, 1, 300));
  R := Update(1, Lista([Obj(['field', 'id', 'op', 'less_or_equal', 'value', 100])]), []);
  Check(Format('K6 %s update de 100 justas (el tope por defecto): pasan', [Motor]), (TJson.De(R)['affected'].Num = 100) and (Suma = '100'),
    Dice([R, Suma]));
  R := Update(2, Todas_, ['max', 150]);
  Check(Format('K6 %s update de 150 con max=150: pasan', [Motor]), (TJson.De(R)['affected'].Num = 150) and (Suma = '300'), Dice([R, Suma]));
  R := Db(['command', 'delete', 'db', D, 'table', TN, 'filters', Todas_]);
  Check(Format('K6 %s delete de 150 sin max: DB-028 y ninguna borrada', [Motor]), Abre(R, SR_DB_TOCARIA_FMT) and
    (LasFilas(TN, [])['total'].Num = 150), Copy(R, 1, 300));
  R := Db(['command', 'delete', 'db', D, 'table', TN, 'filters', Todas_, 'max', 200]);
  Check(Format('K6 %s delete de 150 con max=200: borradas', [Motor]), (TJson.De(R)['affected'].Num = 150) and
    (LasFilas(TN, [])['total'].Num = 0), R);
  R := Db(['command', 'insert', 'db', D, 'table', TK, 'max', 5, 'values', Lista([PonCampo('nombre', ['x']), PonCampo('obligado', [1])])]);
  Check(Format('K7 %s max con insert: DB-020', [Motor]), Abre(R, SR_DB_NO_VA_CON_COMANDO_FMT), Copy(R, 1, 300));
end;

procedure TDbClave129.SinClave;
begin
  var R := DbJ(['command', 'insert', 'db', D, 'table', TS, 'values', Lista([PonCampo('nombre', ['sin clave'])])]);
  var Fs := DbJ(['command', 'rows', 'db', D, 'table', TS])['rows[0]'];
  Check(Format('K10 %s insert en una tabla SIN clave con un defecto sin dar: escrito, sin row y DB-031', [Motor]), (R['affected'].Num = 1) and
    not R['row'].Hay and R['rowNote'].Txt.StartsWith('[DB-031]') and (Fs['nombre'].Txt = 'sin clave') and (Fs['v'].Num = 7), Dice([R.Txt,
    Fs.Txt]));
end;

procedure TDbClave129.Mide;
begin
  Prepara;
  Conexiones(Obj(['mssql', Entrada(Ms, ['access', 'write']), 'pg', Entrada(Pg, ['access', 'write'])]));
  try
    // K8 primero: lo de "sin tablas" lo dice el arnes, que acaba de borrar las suyas
    var Vacias := EnLosDos(BorraMs, BorraPg);
    LevantaDb('db-clave');
    for var M in Vacias do
    begin
      Motor := M;
      var J := DbJ(['command', 'tables', 'db', PROYECTO + '/' + Motor]);
      if J['tables'].Algo or J['views'].Algo then
        Writeln(Format('NOTA K8 %s: la base tiene tablas de otra bateria (%s): no se mide sin ninguna', [Motor, Copy(J['tables'].Txt +
          J['views'].Txt, 1, 100)]))
      else
        Check(Format('K8 %s tables de una base sin tablas ni vistas: la nota dice el esquema que miro (DB-029)', [Motor]),
          J['note'].Txt.StartsWith('[DB-029]') and J['note'].Txt.Contains('"'), J.Txt);
    end;
    var Medidos := EnLosDos(CreaMs, CreaPg, 'no responde o no deja crear ' + TK);
    if (TArray.IndexOf<string>(Medidos, 'mssql') >= 0) and not SqlMs(DisparadorMs) then
      Medidos := Menos(Medidos, ['mssql']);
    for var M in Medidos do
    begin
      Motor := M;
      D := PROYECTO + '/' + Motor;
      LosInserts;
      LosTopes;
      SinClave;
    end;
    Check(Format('K9 ningun secreto del json en ninguna respuesta (%d respuestas)', [Length(Respuestas)]), Fugas = '',
      'secretos que aparecen: posiciones ' + Fugas);
  finally
    Cierra(Srv);
    SqlMs(BorraMs);
    SqlPg(BorraPg);
  end;
end;

initialization
  Apunta('db_clave_129', 'delphi_db 1.29 (clave del insert, defectos, max, esquema vacio; MSSQL y PG)', TDbClave129);

end.
