unit Bat.DbEscrituras129;

{ delphi_db (1.29), tercera parte: las ESCRITURAS (insert, update, delete) contra bases reales, en los DOS
  motores enlazados (MSSQL y PostgreSQL), solo donde el json de conexiones dice access write. El agente nunca
  escribe SQL: nombra la tabla y los campos (del catalogo), da los valores (parametros tipados por su campo) y
  los filtros; el servidor compone y FireDAC traduce. Las bases y su arnes, en db_arnes.

    E1  insert: la fila con sus tipos (texto con acento y comodines, fecha y hora, decimal, booleano) y leida
        despues tal cual; affected 1
    E2  insert con numeros como texto y null (tambien en un binario): NULL en la base
    E3  insert de una clave repetida: DB-010 de la base, y nada escrito
    E4  update de una fila por su clave: affected 1, la otra intacta
    E5  update de varias: affected 2
    E6  delete por filtro: affected 1
    E7  update y delete SIN filters, y con filters = [] (sin WHERE tocarian todas): DB-011 y ninguna fila tocada
    E8  una base readonly: insert, update y delete DB-017 y nada escrito; y ANTES de conectar (una readonly
        que no responde contesta al momento, no a los 12 s del plazo)
    E9  values mal: campo que no existe (DB-013, tambien uno con SQL en el nombre), valor que no cabe, binario
        no nulo, entrada sin value (DB-014), values que no es una lista (DB-015), values vacio (DB-011)
    E10 un parametro que no es del comando: insert con filters, delete con values (DB-020)
    E11 un valor con SQL dentro se escribe tal cual (es un parametro) y la tabla sigue ahi
    E12 una credencial de solo lectura (--readonly): insert, update y delete negados en la puerta (READ-002);
        rows si
    E13 ningun secreto del json en ninguna respuesta
    E14 tras usar las bases, el servidor sale LIMPIO al cerrarle stdin (rc 0, al momento): la tabla de
        parametros del driver de MSSQL lanzaba una busqueda de servidores por la red que seguia viva al salir y
        volvia a odbc32.dll ya descargada (0xC0000005 a los 16 s y los atomos del RTL sin borrar; 7-nov-2026)
    E16 values con el MISMO campo dos veces (insert y update): DB-032 y nada escrito. values es UNA fila: el
        insert va por un dataset de FireDAC y la segunda asignacion pisaba a la primera sin aviso (Hermes con
        qwen4-35b-a3b-nvfp4 mando dos filas en un values y la base guardo una, la ultima: completo de la 1.32.0,
        8-dic-2026; ROJO contra la candidata r4)

  De tests\python\test_db_escrituras_129.py. }

interface

implementation

uses
  System.JSON, Bat.Db, System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TDbEscrituras129 = class(TPruebaDb)
  strict private
    D, Motor: string;
    function LasFilas(const AMas: array of const): TJson;
    function Son(const AFilas: TJson; const AEsperado: string): Boolean;
    function Importes: TJson;
    function Ids: string;
    function Escribe_(const ACommand: string; AValores, AFiltros: TJSONArray): string;
    procedure LasBuenas;
    procedure SinFiltro;
    procedure DeSoloLectura;
    procedure LasMalas;
    procedure DeNuevoIguales;
    procedure ConReadonly(const AMedidos: TArray<string>);
  public
    procedure Mide; override;
  end;

const
  TABLA = 't_db129w';
  NOMBRE = #$00C1'nade 50%_x';
  TRAMPA = 'x''); DROP TABLE ' + TABLA + '; --';
  DOS_ENTERAS = '[{"id": 1, "importe": 99.99}, {"id": 2, "importe": 7.5}]';

function Uno: TJSONArray;
begin
  Result := Lista([Obj(['field', 'id', 'op', 'equals', 'value', 1])]);
end;

function TDbEscrituras129.LasFilas(const AMas: array of const): TJson;
begin
  Result := TJson.De(Db(Con(Dic(['command', 'rows', 'db', D, 'table', TABLA, 'order', 'id']), AMas)))['rows'];
end;

{ Las filas son esas, dichas en JSON: 12.0 y 12 valen lo mismo, y un null es un null. }
function TDbEscrituras129.Son(const AFilas: TJson; const AEsperado: string): Boolean;
begin
  Result := AFilas.Hay and MismoJson(AFilas, TJson.De(AEsperado));
end;

function TDbEscrituras129.Importes: TJson;
begin
  Result := LasFilas(['fields', Lista(['id', 'importe'])]);
end;

function TDbEscrituras129.Ids: string;
begin
  Result := string.Join(' ', LasFilas(['fields', Lista(['id'])]).TextosDe(['id']));
end;

{ insert, update o delete, con lo que lleve. }
function TDbEscrituras129.Escribe_(const ACommand: string; AValores, AFiltros: TJSONArray): string;
begin
  var A := Obj(['command', ACommand, 'db', D, 'table', TABLA]);
  if AValores <> nil then
    Anade(A, ['values', AValores]);
  if AFiltros <> nil then
    Anade(A, ['filters', AFiltros]);
  Result := Db(A);
end;

function Afectadas(const R: string): Integer;
begin
  Result := TJson.De(R)['affected'].Num;
end;

procedure TDbEscrituras129.LasBuenas;
begin
  var R := Escribe_('insert', Lista([PonCampo('id', [1]), PonCampo('nombre', [NOMBRE]), PonCampo('alta', ['2025-02-03T04:05:06']), PonCampo('importe', [12.34]),
    PonCampo('activo', [True])]), nil);
  var F := LasFilas([]);
  Check(Format('E1 %s insert: affected 1 y la fila tal cual (acento, comodines, fecha y hora, decimal, booleano)', [Motor]),
    (Afectadas(R) = 1) and Son(F, '[' + EnJson(Obj(['id', 1, 'nombre', NOMBRE, 'alta', FechaDe(Motor, '2025-02-03T04:05:06'), 'importe', 12.34, 'activo',
    True])) + ']'), Dice([Copy(R, 1, 300), F.Txt]));
  R := Escribe_('insert', Lista([PonCampo('id', ['2']), PonCampo('importe', ['7.50']), PonCampo('nombre', [Nulo]), PonCampo('foto', [Nulo])]), nil);
  F := LasFilas(['filters', Lista([Obj(['field', 'id', 'op', 'equals', 'value', 2])])]);
  Check(Format('E2 %s insert con numeros como texto y null (tambien en un binario): NULL en la base', [Motor]), (Afectadas(R) = 1) and
    Son(F, '[{"id": 2, "nombre": null, "alta": null, "importe": 7.5, "activo": null}]'), Dice([Copy(R, 1, 300), F.Txt]));
  R := Escribe_('insert', Lista([PonCampo('id', [1])]), nil);
  // el texto del motor acaba en punto y el mensaje pone el suyo: "exists.. Nothing" (medido en vivo)
  Check(Format('E3 %s insert de una clave repetida: DB-010 sin doble punto, y nada escrito', [Motor]), Abre(R, SR_DB_RESPONDE_FMT) and
    not R.Contains('..') and (Ids = '1 2'), Copy(R, 1, 400));
  R := Escribe_('update', Lista([PonCampo('importe', [99.99])]), Uno);
  F := Importes;
  Check(Format('E4 %s update de una fila por su clave: affected 1, la otra intacta', [Motor]), (Afectadas(R) = 1) and Son(F, DOS_ENTERAS),
    Dice([Copy(R, 1, 300), F.Txt]));
  R := Escribe_('update', Lista([PonCampo('activo', [False]), PonCampo('alta', ['2026-11-06'])]), Lista([Obj(['field', 'id', 'op', 'greater', 'value',
    0])]));
  F := LasFilas(['fields', Lista(['activo', 'alta'])]);
  Check(Format('E5 %s update de varias filas: affected 2', [Motor]), (Afectadas(R) = 2) and Son(F,
    Format('[{"activo": false, "alta": "%0:s"}, {"activo": false, "alta": "%0:s"}]', [FechaDe(Motor, '2026-11-06T00:00:00')])), Dice([Copy(R, 1, 300), F.Txt]));
  // CH7 (1.29): lo que la base dice sale por la mascara de unidades (C:\ -> srvc:\) y el agente lo devuelve tal cual: el update escribia
  // srvc:\ en la base. De vuelta, por EL inverso de la mascara (una unidad servida: la de la jaula). ROJO contra 958be0fe: en la base
  // quedaba srvc:\ y el equals con la real no la encontraba
  var Letra := Jaula[1];
  R := Escribe_('update', Lista([PonCampo('nombre', [Format('srv%s:\ch7\f.txt', [LowerCase(Letra)])])]), Uno);
  var N := DbJ(['command', 'rows', 'db', D, 'table', TABLA, 'order', 'id', 'fields', Lista(['id']), 'filters', Lista([Obj(['field', 'nombre',
    'op', 'equals', 'value', UpperCase(Letra) + ':\ch7\f.txt'])])])['total'].Num;
  Check(Format('E15 %s update con una ruta de su unidad virtual: en la base queda la real', [Motor]), (Afectadas(R) = 1) and (N = 1),
    Dice([Copy(R, 1, 200), N]));
  // (la fila 1 vuelve a su nombre: E11 la mira despues)
  Escribe_('update', Lista([PonCampo('nombre', [NOMBRE])]), Uno);
end;

procedure TDbEscrituras129.SinFiltro;
begin
  // sin filters lo niega la tool antes de conectar; con filters = [] llega la lista vacia (su texto JSON) y lo niega la segunda barrera,
  // la del WHERE vacio: sin ella, la fila 2 se iria
  for var Cmd in ['update', 'delete'] do
    for var ConVacio in [False, True] do
    begin
      var R := Escribe_(Cmd, if Cmd = 'update' then Lista([PonCampo('importe', [0])]) else nil, if ConVacio then Lista([]) else nil);
      var Fs := Importes;
      Check(Format('E7 %s %s %s: DB-011 y ninguna fila tocada', [Motor, Cmd, IfThen(ConVacio, 'con filters = []', 'sin filters')]), Abre(R,
        SR_DB_FALTA_FMT) and Son(Fs, DOS_ENTERAS), Dice([Copy(R, 1, 300), Fs.Txt]));
    end;
  // CH6 del revisor del paisaje de la 1.29: un filtro de texto SIN nada que buscar (contains sin value, words de blancos) casaba con
  // todas las filas no nulas (LIKE '%%') y pasaba la guarda del WHERE: un delete borraba la fila 1 (su nombre no es nulo). Negado antes de
  // tocar nada
  var Filtros: TArray<TJson> := [Dic(['field', 'nombre', 'op', 'contains']), Dic(['field', 'nombre', 'op', 'words', 'value', '  '])];
  for var F in Filtros do
  begin
    var R := Escribe_('delete', nil, ListaJson([F]));
    Check(Format('E7b %s delete con %s sin nada que buscar: negado y ninguna fila tocada', [Motor, F['op'].Txt]), Abre(R, SR_DB_ENTRADA_FMT) and
      (Ids = '1 2'), Dice([Copy(R, 1, 300), Ids]));
  end;
  var R := Escribe_('delete', nil, Lista([Obj(['field', 'id', 'op', 'equals', 'value', 2])]));
  Check(Format('E6 %s delete por filtro: affected 1, queda la otra', [Motor]), (Afectadas(R) = 1) and (Ids = '1'), Copy(R, 1, 300));
end;

{ La misma base, declarada de solo lectura. }
procedure TDbEscrituras129.DeSoloLectura;
begin
  var DeVerdad := D;
  for var Cmd in ['insert', 'update', 'delete'] do
  begin
    D := DeVerdad + '_ro';
    var R := Escribe_(Cmd, if Cmd = 'insert' then Lista([PonCampo('id', [9])]) else if Cmd = 'update' then Lista([PonCampo('importe', [1])]) else nil,
      if Cmd = 'insert' then nil else Uno);
    D := DeVerdad;
    var Fs := Importes;
    Check(Format('E8 %s %s en una base readonly: DB-017 y nada escrito', [Motor, Cmd]), Abre(R, SR_DB_SOLO_LECTURA_FMT) and Son(Fs,
      '[{"id": 1, "importe": 99.99}]'), Dice([Copy(R, 1, 300), Fs.Txt]));
  end;
end;

procedure TDbEscrituras129.LasMalas;
type
  TMala = record
    Valores: TJSONArray;
    Titulo, Codigo, Dice_: string; // el titulo, como lo ensena Python: los dos lenguajes, el mismo
    Constante: string;
  end;

  function Mala(AValores: TJSONArray; const ATitulo, AConstante, ACodigo, ADice: string): TMala;
  begin
    Result.Valores := AValores;
    Result.Titulo := ATitulo;
    Result.Constante := AConstante;
    Result.Codigo := ACodigo;
    Result.Dice_ := ADice;
  end;

begin
  var Malas: TArray<TMala> := [
    Mala(Lista([PonCampo('no_existe', [1])]), '[{''field'': ''no_existe'', ''value'': 1}]', SR_DB_CAMPO_FMT, 'SR_DB_CAMPO_FMT', ''),
    Mala(Lista([PonCampo('nombre) VALUES (5); --', [1])]), '[{''field'': ''nombre) VALUES (5); --'', ''value'': 1}]', SR_DB_CAMPO_FMT,
      'SR_DB_CAMPO_FMT', ''),
    Mala(Lista([PonCampo('id', ['abc'])]), '[{''field'': ''id'', ''value'': ''abc''}]', SR_DB_ENTRADA_FMT, 'SR_DB_ENTRADA_FMT', ''),
    Mala(Lista([PonCampo('id', [5]), PonCampo('foto', ['AQID'])]), '[{''field'': ''id'', ''value'': 5}, {''field'': ''foto'', ''value'': ''AQID''}]',
      SR_DB_ENTRADA_FMT, 'SR_DB_ENTRADA_FMT', Format(SF_DB_VALOR_BINARIO_FMT, ['foto'])),
    Mala(Lista([Obj(['field', 'id'])]), '[{''field'': ''id''}]', SR_DB_ENTRADA_FMT, 'SR_DB_ENTRADA_FMT', SF_DB_VALOR_FORMA),
    Mala(Lista(['id', 5]), '[''id'', 5]', SR_DB_ENTRADA_FMT, 'SR_DB_ENTRADA_FMT', SF_DB_VALOR_FORMA),
    Mala(Lista([]), '[]', SR_DB_FALTA_FMT, 'SR_DB_FALTA_FMT', '')];
  for var M in Malas do
  begin
    var R := Escribe_('insert', M.Valores, nil);
    Check(Format('E9 %s insert values=%s -> %s, nada escrito', [Motor, Copy(M.Titulo, 1, 60), M.Codigo]), Abre(R, M.Constante) and
      ((M.Dice_ = '') or R.Contains(M.Dice_)) and (Ids = '1'), Copy(R, 1, 300));
  end;
  var R1 := Escribe_('insert', Lista([PonCampo('id', [7])]), Uno);
  var R2 := Escribe_('delete', Lista([PonCampo('id', [7])]), Uno);
  Check(Format('E10 %s insert con filters y delete con values: DB-020, nada tocado', [Motor]), Abre(R1, SR_DB_NO_VA_CON_COMANDO_FMT) and
    Abre(R2, SR_DB_NO_VA_CON_COMANDO_FMT) and (Ids = '1'), Dice([Copy(R1, 1, 200), Copy(R2, 1, 200)]));
end;

procedure TDbEscrituras129.DeNuevoIguales;
begin
  var R := Escribe_('insert', Lista([PonCampo('id', [3]), PonCampo('nombre', [TRAMPA])]), nil);
  var Fs := LasFilas(['fields', Lista(['id', 'nombre'])]);
  Check(Format('E11 %s un valor con SQL dentro se escribe tal cual y la tabla sigue ahi', [Motor]), (Afectadas(R) = 1) and Son(Fs,
    EnJson(Lista([Obj(['id', 1, 'nombre', NOMBRE]), Obj(['id', 3, 'nombre', TRAMPA])]))), Dice([Copy(R, 1, 300), Fs.Txt]));
  R := Escribe_('insert', Lista([PonCampo('id', [5]), PonCampo('nombre', ['Ana']), PonCampo('nombre', ['Bruno'])]), nil);
  Check(Format('E16 %s insert con un campo dos veces en values: DB-032 y nada escrito', [Motor]), Abre(R, SR_DB_CAMPO_REPETIDO_FMT) and
    R.Contains('"nombre"') and (Ids = '1 3'), Dice([Copy(R, 1, 300), Ids]));
  R := Escribe_('update', Lista([PonCampo('importe', [1]), PonCampo('importe', [2])]), Uno);
  Fs := Importes;
  Check(Format('E16 %s update con un campo dos veces en values: DB-032 y la fila intacta', [Motor]), Abre(R, SR_DB_CAMPO_REPETIDO_FMT) and
    Son(Fs, '[{"id": 1, "importe": 99.99}, {"id": 3, "importe": null}]'), Dice([Copy(R, 1, 300), Fs.Txt]));
end;

procedure TDbEscrituras129.ConReadonly(const AMedidos: TArray<string>);
begin
  D := PROYECTO + '/' + AMedidos[0];
  LevantaDb('db-escrituras-ro', ['--readonly']);
  for var Cmd in ['insert', 'update', 'delete'] do
  begin
    var R := Escribe_(Cmd, if Cmd = 'insert' then Lista([PonCampo('id', [8])]) else if Cmd = 'update' then Lista([PonCampo('importe', [1])]) else nil,
      if Cmd = 'insert' then nil else Uno);
    Check(Format('E12 --readonly: %s negado en la puerta (READ-002)', [Cmd]), Abre(R, SR_READ_ONLY_FMT), Copy(R, 1, 300));
  end;
  Check('E12 --readonly: rows si, y la tabla como estaba', Ids = '1 3', Ids);
  Cierra(Srv);
end;

procedure TDbEscrituras129.Mide;
begin
  Prepara;
  Conexiones(Obj(['mssql', Entrada(Ms, ['access', 'write']), 'pg', Entrada(Pg, ['access', 'write']), 'mssql_ro', Entrada(Ms, ['access',
    'read']), 'pg_ro', Entrada(Pg, ['access', 'read']), 'ro_caida', Obj(['server', '192.0.2.1', 'database', 'x', 'user', 'x', 'password',
    'x', 'engine', 'MSSQL', 'provider', 'FIREDAC', 'access', 'read'])]));
  try
    var Medidos := EnLosDos(Format('IF OBJECT_ID(''dbo.%0:s'') IS NOT NULL DROP TABLE dbo.%0:s; CREATE TABLE dbo.%0:s (id int PRIMARY KEY, ' +
      'nombre nvarchar(60) NULL, alta datetime2 NULL, importe decimal(10,2) NULL, activo bit NULL, foto varbinary(100) NULL);', [TABLA]),
      Format('DROP TABLE IF EXISTS %0:s; CREATE TABLE %0:s (id int PRIMARY KEY, nombre varchar(60), alta timestamp, importe numeric(10,2), ' +
      'activo boolean, foto bytea);', [TABLA]), 'no responde o no deja crear ' + TABLA);
    LevantaDb('db-escrituras');
    for var M in Medidos do
    begin
      Motor := M;
      D := PROYECTO + '/' + Motor;
      LasBuenas;
      SinFiltro;
      DeSoloLectura;
      LasMalas;
      DeNuevoIguales;
    end;
    var T0 := Segundos;
    var R := Db(['command', 'insert', 'db', PROYECTO + '/ro_caida', 'table', 'x', 'values', Lista([PonCampo('id', [1])])], 60);
    var Seg := Segundos - T0;
    Check(Format('E8 una readonly que no responde: DB-017 al momento, antes de conectar (%.1f s)', [Seg]), Abre(R, SR_DB_SOLO_LECTURA_FMT) and
      (Seg < 5), Copy(R, 1, 300));
    T0 := Segundos;
    Cierra(Srv);
    Seg := Segundos - T0;
    Check(Format('E14 tras usar %s, el servidor sale limpio al cerrarle stdin: rc %d en %.1f s', [UnoUOtro(string.Join(' y ', Medidos),
      'ninguna base'), UltimaParada, Seg]), (UltimaParada = 0) and (Seg < 5));
    if Medidos <> nil then
      ConReadonly(Medidos);
    Check(Format('E13 ningun secreto del json en ninguna respuesta (%d respuestas)', [Length(Respuestas)]), Fugas = '',
      'secretos que aparecen: posiciones ' + Fugas);
  finally
    Cierra(Srv);
    SqlMs(Format('IF OBJECT_ID(''dbo.%0:s'') IS NOT NULL DROP TABLE dbo.%0:s;', [TABLA]));
    SqlPg(Format('DROP TABLE IF EXISTS %s;', [TABLA]));
  end;
end;

initialization
  Apunta('db_escrituras_129', 'delphi_db 1.29 (escrituras, MSSQL y PG)', TDbEscrituras129);

end.
