unit Mcp.Tools.Db;

{ delphi_db (1.29): las bases de datos con nombre que define el operador
  (Lsp.Conexiones) y abre a cada workspace con DbAllowedProjects=, por
  OPERACIONES y nunca por SQL: el agente pide, el servidor compone y FireDAC
  traduce a cada motor (David, 6-nov-2026: "el agente no puede escribir sql",
  como las tools de tablas del Centro de IA de la casa; Lsp.BaseDeDatos).

  Primera parte: connections, las bases de ESTA sesion por su nombre
  <proyecto>/<alias>, su motor y si son de solo lectura; las declaradas mal,
  aparte con el porque (un fragmento: un SR_ no va en un campo JSON).
  Segunda: tables, fields, rows y summary, en una transaccion que se
  deshace. Tercera: insert, update y delete, solo donde el json dice
  access write o create (la primera barrera, antes de conectar), y update y delete
  solo con filters (tampoco una lista vacia: tocaria todas las filas).
  Todas, con plazo para la llamada ENTERA (EnLaBase): la base que abre y
  calla a mitad ya no deja a quien llama esperando sin fin (CH11). }

interface

uses
  System.SysUtils,
  MCPServer.Tool.Base,
  MCPServer.Types,
  Lsp.Attributes, // JsonComoTexto: las listas
  Lsp.Texts;

type
  TDelphiDbParams = class
  private
    FCommand, FDb, FTable, FFields, FFilters, FOrder, FGroup, FValues, FColumns, FView: string;
    FLimit, FOffset, FMax: Integer;
  public
    [SchemaDescription(SP_DB_COMMAND)]
    property Command: string read FCommand write FCommand;
    [SchemaDescription(SP_DB_DB)]
    property Db: string read FDb write FDb;
    [SchemaDescription(SP_DB_TABLE)]
    property Table: string read FTable write FTable;
    [SchemaDescription(SP_DB_FIELDS)]
    [JsonComoTexto('string')]
    property Fields: string read FFields write FFields;
    [SchemaDescription(SP_DB_FILTERS)]
    [JsonComoTexto]
    property Filters: string read FFilters write FFilters;
    [SchemaDescription(SP_DB_ORDER)]
    property Order: string read FOrder write FOrder;
    [SchemaDescription(SP_DB_LIMIT)]
    property Limit: Integer read FLimit write FLimit;
    [SchemaDescription(SP_DB_OFFSET)]
    property Offset: Integer read FOffset write FOffset;
    [SchemaDescription(SP_DB_MAX)]
    property Max: Integer read FMax write FMax;
    [SchemaDescription(SP_DB_GROUP)]
    [JsonComoTexto('string')]
    property Group: string read FGroup write FGroup;
    [SchemaDescription(SP_DB_VALUES)]
    [JsonComoTexto]
    property Values: string read FValues write FValues;
    // create-table y create-view (C5 de la 1.29)
    [SchemaDescription(SP_DB_COLUMNS)]
    [JsonComoTexto]
    property Columns: string read FColumns write FColumns;
    [SchemaDescription(SP_DB_VIEW)]
    property View: string read FView write FView;
  end;

  TDelphiDbTool = class(TMCPToolBase<TDelphiDbParams>)
  protected
    function ExecuteWithParams(const Params: TDelphiDbParams): string; override;
  public
    constructor Create; override;
  end;

implementation

uses
  System.JSON, System.StrUtils, System.Variants, System.DateUtils, System.Math,
  System.Classes, // TStrings: el SQL del generador
  // GetEnumValue: el tipo de una columna nueva por su nombre en FireDAC. ANTES
  // de Data.DB: TypInfo tiene su propio ftSingle/ftDouble (TFloatType)
  System.TypInfo,
  Data.DB, Data.FmtBcd,
  FireDAC.Comp.Client,
  MCPServer.Registration,
  Lsp.Pascal, // SinMayusculas: EL pliegue de lo que no es una ruta
  Lsp.Json, // ListaJson, ListaDeTextos: las listas de los parametros
  Lsp.Guard, // ParametroQueNoVa: lo que no es del comando se dice
  Lsp.Settings, // LeeSiNo: LA gramatica del si/no
  Lsp.Conexiones,
  Lsp.Listas, // PrincipioDeTexto: cortar sin partir un par UTF-16
  Lsp.Mascara, // ExpandDriveValue: EL inverso de la mascara de unidades
  Lsp.BaseDeDatos, // TrabajoConLaBase: el plazo de la llamada entera (EnLaBase)
  System.Rtti, // CopiaDeParams: los parametros, campo a campo
  System.SyncObjs, // TInterlocked: la llamada abandonada
  FireDAC.Stan.Intf, FireDAC.Phys.Intf, FireDAC.DatS, // create-table: EL generador de FireDAC
  FireDAC.Stan.Option;

const
  // (las paginas de rows y summary, y su tope: PAGINA_DB_* y TOPE_DB de
  // Lsp.Texts, que componen tambien su texto; F1-8 de la 1.29)
  // lo que cabe en una respuesta de rows o summary (caracteres de su JSON):
  // al menos una fila, y lo que no cabe se dice (truncated) - la leccion de
  // las tools de tablas de la casa: un "cuantos hay" no se trae las filas
  PRESUPUESTO_FILAS_DB = 60000;
  // ...y lo que cabe de UN texto de una celda: la primera fila de una pagina va
  // siempre, y un memo de 1 MB entraba entero en la respuesta (DB-P4 de la
  // 1.29). Un tercio: caben tres asi en una fila sin pasar del presupuesto
  LIMITE_TEXTO_CELDA_DB = PRESUPUESTO_FILAS_DB div 3;
  // las operaciones del agente: listas NUESTRAS (no hay juez; son el
  // contrato de la tool), cada una con lo que compone el servidor
  OPS_DE_FILTRO: array [0 .. 10] of string = ('equals', 'not_equals', 'greater',
    'less', 'greater_or_equal', 'less_or_equal', 'contains', 'starts_with', 'words',
    'empty', 'in');
  // los valores de un op in: cada uno es un parametro, y SQL Server admite 2.100 en una consulta
  TOPE_VALORES_IN_DB = 500;
  OPS_DE_VALOR: array [0 .. 4] of string = ('sum', 'avg', 'min', 'max', 'count');
  PARTES_DE_FECHA: array [0 .. 3] of string = ('year', 'month', 'day', 'hour');
  // la funcion de escape de FireDAC de cada parte: la traduce el a cada motor
  // (YEAR -> DATEPART en MSSQL, TO_CHAR en PG: medido el 6-nov-2026)
  FUNCIONES_DE_PARTE: array [0 .. 3] of string = ('YEAR', 'MONTH', 'DAYOFMONTH', 'HOUR');

type
  TParametroDb = record
    Nombre: string;
    Tipo: TFieldType;
    Valor: Variant;
  end;

  TLlamadaDb = class;

  { Lo que tiene abierto una operacion: la entrada del json, su conexion y la
    llamada que la espera (EnLaBase). }
  TSesionDb = record
    Conexion: TConexionDb;
    Conn: TFDConnection;
    Llamada: TLlamadaDb;
    { EL commit de una operacion: solo si quien la pidio sigue esperando. A
      una llamada vencida ya se le contesto DB-022, y lo que su hilo haga
      despues no se confirma: la operacion la deshace en su finally. }
    procedure Confirma;
  end;

  { Una llamada a una base con el plazo de la llamada ENTERA (EnLaBase): su
    sesion, su copia de los parametros, lo que contesta y si quien la pidio
    se fue (Abandonada, por TInterlocked). La libera quien acabe el ultimo
    (Lsp.ConPlazo), y con ella su conexion y su copia. }
  TLlamadaDb = class
  public
    S: TSesionDb;
    P: TDelphiDbParams;
    Respuesta: string;
    Abandonada: Integer;
    SinConfirmar: Boolean; // Confirma no confirmo: se habia vencido
    destructor Destroy; override;
  end;

  { Lo que hace una orden con la base ya abierta. }
  TOperacionDb = reference to function(const S: TSesionDb; const P: TDelphiDbParams): string;

  { Lo que una orden pide de la base: leer, escribir filas (donde el json dice
    access write o create) o crear tablas y vistas (solo access create; los tres
    niveles de ACCESOS_DB, Lsp.Conexiones). }
  TAccesoDb = (adLee, adEscribe, adCrea);

function EsTexto(T: TFieldType): Boolean;
begin
  Result := T in [ftString, ftWideString, ftMemo, ftWideMemo, ftFixedChar, ftFixedWideChar];
end;

function EsBinario(T: TFieldType): Boolean;
begin
  Result := T in [ftBytes, ftVarBytes, ftBlob, ftGraphic, ftTypedBinary, ftOraBlob, ftStream];
end;

function EsEntero(T: TFieldType): Boolean;
begin
  Result := T in [ftSmallint, ftInteger, ftWord, ftLargeint, ftShortint, ftByte, ftLongWord, ftAutoInc];
end;

function EsNumero(T: TFieldType): Boolean;
begin
  Result := EsEntero(T) or (T in [ftFloat, ftSingle, ftExtended, ftCurrency, ftBCD, ftFMTBcd]);
end;

{ COUNT, como lo pide la base para no quedarse corto: el de SQL Server da un
  int (2^31-1 como mucho) y COUNT_BIG un bigint. El motor, por FireDAC
  (RDBMSKind): no hay escape suyo que lo traduzca (B5 de cierre-final-1-29-1) }
function CuentaDe(const S: TSesionDb): string;
begin
  if S.Conn.RDBMSKind = TFDRDBMSKinds.MSSQL then
    Result := 'COUNT_BIG'
  else
    Result := 'COUNT';
end;

{ El agregado AOp (sum, avg, min, max, count) de la columna ACol, ya citada, de
  tipo ATipo, sin que la base lo desborde ni lo trunque. SQL Server suma y
  promedia una columna entera en su tipo: una suma pasada de 2^31-1 negaba la
  consulta entera (DB-010) y el promedio de 1 y 2 daba 1; PG daba 4000000000 y
  1.5 (medido el 10-nov-2026 en mcp_pruebas, B5 de cierre-final-1-29-1). Una
  entera se suma en BIGINT y se promedia en FLOAT por el escape CONVERT de
  FireDAC, que lo traduce a cada motor (CONVERT(tipo, x) en MSSQL, CAST(x AS
  tipo) en PG) con el nombre del tipo TAL CUAL: DOUBLE no es un tipo en
  ninguno de los dos, FLOAT (8 bytes) si, en los dos (medido). Y se cuenta con
  CuentaDe. }
function AgregadoDe(const S: TSesionDb; const AOp, ACol: string; ATipo: TFieldType): string;
var
  Col: string;
begin
  Col := ACol;
  if EsEntero(ATipo) and SameText(AOp, 'sum') then
    Col := '{fn CONVERT(' + ACol + ', BIGINT)}'
  else if EsEntero(ATipo) and SameText(AOp, 'avg') then
    Col := '{fn CONVERT(' + ACol + ', FLOAT)}';
  if SameText(AOp, 'count') then
    Result := CuentaDe(S) + '(' + Col + ')'
  else
    Result := UpperCase(AOp) + '(' + Col + ')';
end;

function EsFecha(T: TFieldType): Boolean;
begin
  Result := T in [ftDate, ftTime, ftDateTime, ftTimeStamp, ftOraTimeStamp];
end;

{ ...o si la base llama fecha a la columna C aunque su controlador la entregue como texto: el ODBC antiguo de SQL Server
  ("SQL Server", el que trae Windows) da asi los tipos posteriores a el, estos cuatro. La parte la calcula la base, que si
  sabe lo que es. fields decia datetime2 y summary que no era una fecha (completo de la 1.39, en una maquina sin otro
  controlador; medido aqui obligando a FireDAC a usar ese) }
function EsCampoDeFecha(const C: TCampoDb): Boolean;
begin
  Result := EsFecha(C.TipoDeCampo) or MatchText(C.Tipo, ['date', 'time', 'datetime2', 'datetimeoffset']);
end;

{ AValor convertido al tipo de ACampo, con los jueces de la RTL (ISO 8601,
  el BCD y el flotante en la forma invariante) y LA gramatica del si/no; el
  parametro se tipa con el tipo del campo, que PG no compara un entero con un
  texto. False si no cabe. }
function ValorParaCampo(AValor: TJSONValue; const ACampo: TCampoDb; out AVar: Variant): Boolean;
var
  S: string;
  I: Int64;
  D: Double;
  F: TDateTime;
  B: Boolean;
  Bcd: TBcd;
begin
  Result := False;
  AVar := Null;
  if not ((AValor is TJSONBool) or (AValor is TJSONNumber) or (AValor is TJSONString)) then
    Exit;
  S := TextoDeValor(AValor);
  case ACampo.TipoDeCampo of
    ftBoolean:
      begin
        if not LeeSiNo(S, B) then
          Exit;
        AVar := B;
      end;
    ftSmallint, ftInteger, ftWord, ftLargeint, ftShortint, ftByte, ftLongWord, ftAutoInc:
      begin
        if not TryStrToInt64(S, I) then
          Exit;
        AVar := I;
      end;
    ftFloat, ftSingle, ftExtended, ftCurrency:
      begin
        if not TryStrToFloat(S, D, TFormatSettings.Invariant) then
          Exit;
        AVar := D;
      end;
    ftBCD, ftFMTBcd:
      begin
        if not TryStrToBcd(S, Bcd, TFormatSettings.Invariant) then
          Exit;
        AVar := VarFMTBcdCreate(Bcd);
      end;
    ftDate, ftTime, ftDateTime, ftTimeStamp, ftOraTimeStamp:
      begin
        // AReturnUTC=True: una fecha SIN zona queda como se escribe y una con
        // zona pasa a UTC por su desplazamiento. Con False la RTL toma la que
        // no trae zona por UTC y la pasa a la hora local de esta maquina
        // (System.DateUtils.AdjustDateTime; medido el 6-nov-2026: 04:05 se
        // guardaba como 05:05 y un equals de una fecha no encontraba nada)
        if not TryISO8601ToDate(S, F, True) then
          Exit;
        AVar := VarFromDateTime(F);
      end;
  else
    if not EsTexto(ACampo.TipoDeCampo) and (ACampo.TipoDeCampo <> ftGuid) then
      Exit;
    // Lo que la base dice sale por la mascara de unidades (D:\ -> srvd:\), y
    // el agente lo devuelve tal cual: un update escribia srvd:\ en la base y
    // un equals no lo encontraba (CH7 del revisor del paisaje de la 1.29). De
    // vuelta, por EL inverso de la mascara, el de los argumentos de toda
    // llamada: un valor entero que empieza por una unidad servida.
    AVar := ExpandDriveValue(S);
  end;
  Result := True;
end;

{ El valor de F en el JSON de la respuesta: su tipo JSON (numero, booleano,
  null), una fecha en ISO 8601, un decimal exacto, y lo binario dicho por su
  tamano. }
function ValorDeCampo(F: TField): TJSONValue;
begin
  if F.IsNull then
    Exit(TJSONNull.Create);
  case F.DataType of
    ftBoolean:
      Result := TJSONBool.Create(F.AsBoolean);
    ftSmallint, ftInteger, ftWord, ftLargeint, ftShortint, ftByte, ftLongWord, ftAutoInc:
      Result := TJSONNumber.Create(F.AsLargeInt);
    ftFloat, ftSingle, ftExtended, ftCurrency:
      Result := TJSONNumber.Create(F.AsFloat);
    ftBCD, ftFMTBcd:
      Result := TJSONNumber.Create(BcdToStr(F.AsBCD, TFormatSettings.Invariant));
    ftDate:
      Result := TJSONString.Create(FormatDateTime('yyyy"-"mm"-"dd', F.AsDateTime));
    ftTime:
      Result := TJSONString.Create(FormatDateTime('hh":"nn":"ss', F.AsDateTime));
    ftDateTime, ftTimeStamp, ftOraTimeStamp:
      Result := TJSONString.Create(FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss', F.AsDateTime));
  else
    if EsBinario(F.DataType) then
      Result := TJSONString.Create(MsgFmt(SF_DB_BINARIO_FMT, [Length(F.AsBytes)]))
    else
    begin
      var Texto := F.AsWideString;
      if Length(Texto) <= LIMITE_TEXTO_CELDA_DB then
        Exit(TJSONString.Create(Texto));
      // cortado, y dicho: el principio (sin partir un par UTF-16) y lo que mide
      var Cortado := TJSONObject.Create;
      Cortado.AddPair('text', PrincipioDeTexto(Texto, LIMITE_TEXTO_CELDA_DB));
      Cortado.AddPair('length', TJSONNumber.Create(Length(Texto)));
      Cortado.AddPair('truncated', TJSONBool.Create(True));
      Result := Cortado;
    end;
  end;
end;

{ Un texto como patron de LIKE con ESCAPE '\': sus comodines, literales. }
function SinComodines(const S: string): string;
begin
  Result := S.Replace('\', '\\').Replace('%', '\%').Replace('_', '\_');
end;

function OperadorDe(const AOp: string): string;
begin
  case IndexText(AOp, ['equals', 'not_equals', 'greater', 'less', 'greater_or_equal']) of
    0: Result := '=';
    1: Result := '<>';
    2: Result := '>';
    3: Result := '<';
    4: Result := '>=';
  else
    Result := '<=';
  end;
end;

{ La base que nombra ADb, abierta, o la negativa: de la sesion, usable, y la
  conexion con su plazo (Lsp.BaseDeDatos.AbreBase). Para escribir o crear
  (AAcceso), una que el json no declara de solo lectura, y para crear, una a
  la que da access=create: la primera barrera, antes de conectar. }
function AbreLaBase(const ACmd, ADb: string; AAcceso: TAccesoDb; out S: TSesionDb): string;
var
  Por: string;
begin
  S := Default(TSesionDb);
  if ADb.Trim = '' then
    Exit(MsgFmt(SR_DB_FALTA_FMT, [ACmd, 'db']));
  if not ConexionDbDeLaSesion(ADb, S.Conexion, Result) then
    Exit;
  Por := DefectoDeConexion(S.Conexion);
  if Por <> '' then
    Exit(MsgFmt(SR_DB_INUTILIZABLE_FMT, [NombreDeConexion(S.Conexion), Por]));
  if (AAcceso <> adLee) and S.Conexion.SoloLectura then
    Exit(MsgFmt(SR_DB_SOLO_LECTURA_FMT, [NombreDeConexion(S.Conexion), ACmd]));
  if (AAcceso = adCrea) and not S.Conexion.CreaObjetos then
    Exit(MsgFmt(SR_DB_SIN_CREAR_FMT, [NombreDeConexion(S.Conexion), ACmd]));
  Result := AbreBase(S.Conexion, S.Conn);
end;

destructor TLlamadaDb.Destroy;
begin
  S.Conn.Free;
  P.Free;
  inherited;
end;

procedure TSesionDb.Confirma;
begin
  if (Llamada <> nil) and (TInterlocked.CompareExchange(Llamada.Abandonada, 0, 0) <> 0) then
  begin
    Llamada.SinConfirmar := True;
    Abort;
  end;
  Conn.Commit;
end;

{ Una copia de AParams para el hilo de la llamada (EnLaBase): el marco de las
  tools libera la suya al volver, y una llamada vencida sigue leyendo en su
  hilo. Campo a campo por RTTI: un parametro nuevo viaja sin tocar esto. }
function CopiaDeParams(const AParams: TDelphiDbParams): TDelphiDbParams;
var
  Ctx: TRttiContext;
begin
  Result := TDelphiDbParams.Create;
  try
    for var F in Ctx.GetType(TDelphiDbParams).GetFields do
      F.SetValue(Result, F.GetValue(AParams));
  except
    Result.Free;
    raise;
  end;
end;

{ ACmd sobre la base que nombra AParams.Db con plazo para la llamada ENTERA:
  abre en el hilo de quien llama (AbreLaBase: la base de ESTA sesion, con el
  plazo de abrir, DB-007) y corre AOperacion en su hilo con una copia de los
  parametros (Lsp.BaseDeDatos.TrabajoConLaBase, que le pasa la llamada). Si
  la base calla mas de PLAZO_LLAMADA_DB, DB-022: quien pidio se va, lo que el
  hilo haga despues no se confirma (TSesionDb.Confirma) y el hilo libera la
  conexion cuando la base conteste, la red caiga o, en PostgreSQL, el
  servidor salga (Lsp.BaseDeDatos, su finalization). Medido el 7-nov-2026
  con un proxy que calla
  tras abrir (CH11 de la 1.29): sin este plazo, tables no volvia en 240 s.
  Lo que dice la base, como siempre: NegativaDeLaBase. }
function EnLaBase(const ACmd: string; const AParams: TDelphiDbParams; AAcceso: TAccesoDb;
  const AOperacion: TOperacionDb): string;
var
  L: TLlamadaDb;
  Nombre: string;
  Operacion: TOperacionDb;
begin
  L := TLlamadaDb.Create;
  try
    Result := AbreLaBase(ACmd, AParams.Db, AAcceso, L.S);
    if Result = '' then
      L.P := CopiaDeParams(AParams);
  except
    L.Free;
    raise;
  end;
  if Result <> '' then
  begin
    L.Free;
    Exit;
  end;
  L.S.Llamada := L;
  // antes del plazo: vencida, L es del hilo y la libera el
  Nombre := NombreDeConexion(L.S.Conexion);
  Operacion := AOperacion;
  if not TrabajoConLaBase(L.S.Conn,
    procedure
    begin
      try
        L.Respuesta := Operacion(L.S, L.P);
      except
        on E: Exception do
          if L.SinConfirmar then
            L.Respuesta := MsgFmt(SR_DB_CALLA_FMT, [Nombre, PLAZO_LLAMADA_DB])
          else
            L.Respuesta := NegativaDeLaBase(E, L.S.Conexion);
      end;
    end, PLAZO_LLAMADA_DB * 1000,
    // vencida: se anota antes de irse, y Confirma ya no confirma
    procedure
    begin
      TInterlocked.Exchange(L.Abandonada, 1);
    end,
    procedure
    begin
      L.Free;
    end) then
    Exit(MsgFmt(SR_DB_CALLA_FMT, [Nombre, PLAZO_LLAMADA_DB]));
  try
    Result := L.Respuesta;
  finally
    L.Free;
  end;
end;

{ El nombre de ATabla como lo da el catalogo (tablas y vistas); False con la
  negativa. }
function TablaDe(const S: TSesionDb; const ATabla: string; out ACanonica, ANeg: string): Boolean;
begin
  for var T in TablasDeBase(S.Conn, False) + TablasDeBase(S.Conn, True) do
    if SameText(T, ATabla.Trim) then
    begin
      ACanonica := T;
      Exit(True);
    end;
  ANeg := MsgFmt(SR_DB_TABLA_FMT, [ATabla.Trim, NombreDeConexion(S.Conexion)]);
  Result := False;
end;

function CampoDe(const ACampos: TArray<TCampoDb>; const ANombre, ATabla: string;
  out ACampo: TCampoDb; out ANeg: string): Boolean;
begin
  for var C in ACampos do
    if SameText(C.Nombre, ANombre.Trim) then
    begin
      ACampo := C;
      Exit(True);
    end;
  ANeg := MsgFmt(SR_DB_CAMPO_FMT, [ANombre.Trim, ATabla]);
  Result := False;
end;

{ El parametro siguiente de AParams (p1, p2...) con su valor y su tipo; el
  nombre, para la sentencia. Los de values y los de filters comparten la
  numeracion: un update lleva los dos. }
function NuevoParametro(var AParams: TArray<TParametroDb>; const AValor: Variant;
  ATipo: TFieldType): string;
begin
  Result := 'p' + IntToStr(Length(AParams) + 1);
  SetLength(AParams, Length(AParams) + 1);
  AParams[High(AParams)].Nombre := Result;
  AParams[High(AParams)].Tipo := ATipo;
  AParams[High(AParams)].Valor := AValor;
end;

{ La entrada I de una lista de filters o de values (AQue): un objeto con un
  "field" de ACampos; False con la negativa (AForma: como es una entrada).
  AClaves, las que lleva una entrada: una de mas se negaba en columns y no
  aqui, y en un update o un delete un filtro con una clave que nadie lee se
  ignoraba sin avisar (revisor del paisaje de la 1.30; Lsp.Json.ClaveQueNoVa) }
function EntradaConCampo(ALista: TJSONArray; const AQue: string; I: Integer; const AForma: string;
  const AClaves: array of string; const ACampos: TArray<TCampoDb>; const ATabla: string;
  out AObj: TJSONObject; out ACampo: TCampoDb; out ANeg: string): Boolean;
begin
  AObj := nil;
  if not (ALista.Items[I] is TJSONObject) then
  begin
    ANeg := MsgFmt(SR_DB_ENTRADA_FMT, [AQue, I + 1, AForma]);
    Exit(False);
  end;
  AObj := TJSONObject(ALista.Items[I]);
  var OtrasAjenas: TArray<string>;
  var Ajena := ClaveQueNoVa(AObj, AClaves, OtrasAjenas);
  if Ajena <> '' then
  begin
    ANeg := MsgFmt(SR_DB_ENTRADA_FMT, [AQue, I + 1, MsgFmt(SF_DB_COLUMNA_CAMPO_FMT,
      [Ajena, TambienDesconocidos(OtrasAjenas), string.Join(', ', AClaves)])]);
    Exit(False);
  end;
  Result := CampoDe(ACampos, TextoDeValor(AObj.GetValue('field')), ATabla, ACampo, ANeg);
end;

{ El WHERE de AFiltros (filters) y sus parametros, o la negativa. Cada campo
  del catalogo, cada op de la lista, cada valor tipado por su campo: nada de
  lo que escribe el agente viaja como texto a la base. La comparacion de
  texto, la misma en cada motor: el escape fn UCASE de FireDAC a los dos
  lados de un LIKE con ESCAPE (medido en MSSQL y PG el 6-nov-2026);
  mayusculas y acentos, como diga su collation. }
function ClausulaDeFiltros(const S: TSesionDb; const ATabla: string; const ACampos: TArray<TCampoDb>;
  const AFiltros: string; var AParams: TArray<TParametroDb>; out AWhere: string): string;
var
  Lista: TJSONArray;
  Obj: TJSONObject;
  C: TCampoDb;
  Op, Neg, Q, T: string;
  B: Boolean;
  V: Variant;
  I: Integer;

  function Como(const APatron: string): string;
  begin
    Result := '{fn UCASE(' + Q + ')} LIKE {fn UCASE(:' + NuevoParametro(AParams, APatron, ftWideString) +
      ')} ESCAPE ''\''';
  end;

begin
  Result := '';
  AWhere := '';
  if AFiltros.Trim = '' then
    Exit;
  Lista := ListaJson(AFiltros);
  if Lista = nil then
    Exit(MsgFmt(SR_DB_LISTA_FMT, ['filters', MsgText(SF_DB_FILTRO_FORMA)]));
  try
    for I := 0 to Lista.Count - 1 do
    begin
      if not EntradaConCampo(Lista, 'filters', I, MsgText(SF_DB_FILTRO_FORMA), ['field', 'op', 'value'],
        ACampos, ATabla, Obj, C, Neg) then
        Exit(Neg);
      Op := SinMayusculas(TextoDeValor(Obj.GetValue('op')));
      if not MatchText(Op, OPS_DE_FILTRO) then
        Exit(MsgFmt(SR_DB_ENTRADA_FMT, ['filters', I + 1, MsgFmt(SF_DB_FILTRO_OP_FMT, [Op])]));
      Q := CitaNombre(S.Conn, C.Nombre);
      if AWhere <> '' then
        AWhere := AWhere + ' AND ';
      // empty pregunta si es nulo, que vale tambien para un binario
      if Op = 'empty' then
      begin
        if not LeeSiNo(TextoDeValor(Obj.GetValue('value')), B) then
          // (su texto, del catalogo: el de un valor que no cabe anadia la pista de
          // las fechas a un empty; revisor del paisaje de la 1.30)
          Exit(MsgFmt(SR_DB_ENTRADA_FMT, ['filters', I + 1, MsgFmt(SF_DB_COLUMNA_SI_NO_FMT, ['empty'])]));
        AWhere := AWhere + Q + IfThen(B, ' IS NULL', ' IS NOT NULL');
        Continue;
      end;
      if EsBinario(C.TipoDeCampo) then
        Exit(MsgFmt(SR_DB_ENTRADA_FMT, ['filters', I + 1, MsgFmt(SF_DB_FILTRO_BINARIO_FMT, [C.Nombre])]));
      if MatchText(Op, ['contains', 'starts_with', 'words']) then
      begin
        if not EsTexto(C.TipoDeCampo) then
          Exit(MsgFmt(SR_DB_ENTRADA_FMT, ['filters', I + 1, MsgFmt(SF_DB_FILTRO_TEXTO_FMT, [Op, C.Nombre, C.Tipo])]));
        // (una ruta que salio con su unidad virtual se busca con la real: CH7)
        T := ExpandDriveValue(TextoDeValor(Obj.GetValue('value')));
        // sin nada que buscar casaria con TODAS las filas: LIKE '%%', y un
        // update o un delete con ese filtro las tocaba todas pasando la guarda
        // del WHERE (CH6 del revisor del paisaje de la 1.29)
        if T.Trim = '' then
          Exit(MsgFmt(SR_DB_ENTRADA_FMT, ['filters', I + 1, MsgFmt(SF_DB_FILTRO_VACIO_FMT, [Op, C.Nombre])]));
        if Op = 'contains' then
          AWhere := AWhere + Como('%' + SinComodines(T) + '%')
        else if Op = 'starts_with' then
          AWhere := AWhere + Como(SinComodines(T) + '%')
        else
        begin
          var Y := '';
          for var W in T.Split([' '], TStringSplitOptions.ExcludeEmpty) do
            Y := Y + IfThen(Y <> '', ' AND ') + Como('%' + SinComodines(W) + '%');
          if Y = '' then
            Y := Como('%');
          AWhere := AWhere + '(' + Y + ')';
        end;
        Continue;
      end;
      // in: igual a uno de una lista, para comprobar muchos en una llamada (R12 de la 1.38: 73
      // textos eran 73). Vacia no es "ninguno": se dice, que un delete no la lleve a ciegas
      if Op = 'in' then
      begin
        var Valores := Obj.GetValue('value');
        if not (Valores is TJSONArray) or (TJSONArray(Valores).Count = 0) or
           (TJSONArray(Valores).Count > TOPE_VALORES_IN_DB) then
          Exit(MsgFmt(SR_DB_ENTRADA_FMT, ['filters', I + 1, MsgFmt(SF_DB_FILTRO_IN_FMT, [TOPE_VALORES_IN_DB])]));
        var Pares: TArray<string> := [];
        for var Uno in TJSONArray(Valores) do
        begin
          if not ValorParaCampo(Uno, C, V) then
            Exit(MsgFmt(SR_DB_ENTRADA_FMT, ['filters', I + 1, MsgFmt(SF_DB_VALOR_NO_CABE_FMT, [C.Nombre, C.Tipo])]));
          Pares := Pares + [':' + NuevoParametro(AParams, V, C.TipoDeCampo)];
        end;
        AWhere := AWhere + Q + ' IN (' + string.Join(', ', Pares) + ')';
        Continue;
      end;
      if not ValorParaCampo(Obj.GetValue('value'), C, V) then
        Exit(MsgFmt(SR_DB_ENTRADA_FMT, ['filters', I + 1, MsgFmt(SF_DB_VALOR_NO_CABE_FMT, [C.Nombre, C.Tipo])]));
      AWhere := AWhere + Q + ' ' + OperadorDe(Op) + ' :' + NuevoParametro(AParams, V, C.TipoDeCampo);
    end;
  finally
    Lista.Free;
  end;
  if AWhere <> '' then
    AWhere := ' WHERE ' + AWhere;
end;

{ El ORDER BY de AOrden ("campo" o "campo desc", separados por comas): con
  AEtiquetas vacia, campos de ACampos; con ellas (summary), las columnas por
  su posicion, que es lo que todos los motores entienden igual. AUsados: lo que
  ordena, cada uno una vez (el nombre del campo, o su posicion en summary),
  para quien desempata detras sin repetirlo (SQL Server niega una columna dos
  veces en un ORDER BY). }
function ClausulaDeOrden(const S: TSesionDb; const AOrden, ATabla: string;
  const ACampos: TArray<TCampoDb>; const AEtiquetas: TArray<string>; out AOrderBy: string;
  out AUsados: TArray<string>): string;
var
  Partes: TArray<string>;
  C: TCampoDb;
  Neg, Item: string;
  Pos: Integer;
begin
  Result := '';
  AOrderBy := '';
  AUsados := [];
  for var Trozo in AOrden.Split([',']) do
  begin
    // el campo y, si la ultima palabra lo es, su direccion: un campo puede
    // llevar un espacio (SQL Server: [Order Date]) y partir por espacios lo
    // negaba (CH13 del revisor del paisaje de la 1.29)
    var T := Trozo.Trim;
    if T = '' then
      Continue;
    Partes := [T];
    var K := T.LastIndexOf(' ');
    if (K > 0) and MatchText(T.Substring(K + 1), ['asc', 'desc']) then
      Partes := [T.Substring(0, K).Trim, T.Substring(K + 1)];
    // ...y un espacio que no es el de un campo de verdad es la forma de order
    // (DB-016), como antes: 'id sideways'
    if (Length(AEtiquetas) = 0) and Partes[0].Contains(' ') and
       not CampoDe(ACampos, Partes[0], ATabla, C, Neg) then
      Exit(MsgFmt(SR_DB_ORDEN_FMT, [AOrden]));
    if Length(AEtiquetas) > 0 then
    begin
      Pos := IndexText(Partes[0], AEtiquetas);
      if Pos < 0 then
        Exit(MsgFmt(SR_DB_ORDEN_FMT, [AOrden]));
      Item := IntToStr(Pos + 1);
      AUsados := AUsados + [Item];
    end
    else
    begin
      if not CampoDe(ACampos, Partes[0], ATabla, C, Neg) then
        Exit(Neg);
      Item := CitaNombre(S.Conn, C.Nombre);
      AUsados := AUsados + [C.Nombre];
    end;
    if (Length(Partes) = 2) and SameText(Partes[1], 'desc') then
      Item := Item + ' DESC';
    AOrderBy := AOrderBy + IfThen(AOrderBy <> '', ', ') + Item;
  end;
  if AOrderBy <> '' then
    AOrderBy := ' ORDER BY ' + AOrderBy;
end;

procedure PonParametros(Q: TFDQuery; const APars: TArray<TParametroDb>);
begin
  for var P in APars do
  begin
    Q.ParamByName(P.Nombre).DataType := P.Tipo;
    Q.ParamByName(P.Nombre).Value := P.Valor;
  end;
end;

{ La fila ACTUAL de Q como un objeto JSON: cada campo con su valor (ValorDeCampo), con
  la etiqueta de AEtiquetas si la hay para su columna y si no con el nombre del campo.
  La componian a mano las filas de una consulta y la fila insertada (E16 del revisor
  del paisaje de la 1.35). Quien la recibe la libera. }
function FilaEnJson(Q: TFDQuery; const AEtiquetas: TArray<string>): TJSONObject;
begin
  Result := TJSONObject.Create;
  try
    for var K := 0 to Q.FieldCount - 1 do
      if K < Length(AEtiquetas) then
        Result.AddPair(AEtiquetas[K], ValorDeCampo(Q.Fields[K]))
      else
        Result.AddPair(Q.Fields[K].FieldName, ValorDeCampo(Q.Fields[K]));
  except
    Result.Free;
    raise;
  end;
end;

{ Las filas abiertas en Q como el array "rows" de la respuesta, con el
  presupuesto: al menos una, y ATruncado si quedaron fuera. AEtiquetas, los
  nombres de las columnas en el JSON (los del campo si esta vacia). }
function FilasEnJson(Q: TFDQuery; const AEtiquetas: TArray<string>; out ATruncado: Boolean): TJSONArray;
var
  Fila: TJSONObject;
  Usado, Tam: Integer;
begin
  Result := TJSONArray.Create;
  ATruncado := False;
  Usado := 0;
  while not Q.Eof do
  begin
    Fila := FilaEnJson(Q, AEtiquetas);
    Tam := Length(Fila.ToJSON);
    if (Result.Count > 0) and (Usado + Tam > PRESUPUESTO_FILAS_DB) then
    begin
      Fila.Free;
      ATruncado := True;
      Break;
    end;
    Result.AddElement(Fila);
    Inc(Usado, Tam);
    Q.Next;
  end;
end;

function NuevaConsulta(const S: TSesionDb; const ASql: string; const APars: TArray<TParametroDb>): TFDQuery;
begin
  Result := TFDQuery.Create(nil);
  try
    Result.Connection := S.Conn;
    Result.FetchOptions.Unidirectional := True;
    Result.SQL.Text := ASql;
    PonParametros(Result, APars);
  except
    Result.Free;
    raise;
  end;
end;

{ ATabla sin ninguna fila: sus metadatos como los ve FireDAC al abrirla, los
  que usa su generador al insertar. UNA forma de pedirlos (AutosDeTabla,
  InsertaConRelectura). }
function ConsultaSinFilas(const S: TSesionDb; const ATabla: string): TFDQuery;
begin
  Result := NuevaConsulta(S, 'SELECT * FROM ' + CitaNombre(S.Conn, ATabla) + ' WHERE 1 = 0', []);
end;

{ Los campos de ATabla que la base cuenta sola (caAutoInc) como los ve FireDAC
  al abrirla - los metadatos de una consulta sin filas, los que usa su
  generador al insertar -: el catalogo de SQL Server (mkTableFields) no lo
  dice de una columna identity (medido el 8-nov-2026). }
function AutosDeTabla(const S: TSesionDb; const ATabla: string): TArray<string>;
var
  Q: TFDQuery;
begin
  Result := [];
  Q := ConsultaSinFilas(S, ATabla);
  try
    Q.Open;
    for var I := 0 to Q.Table.Columns.Count - 1 do
      if caAutoInc in Q.Table.Columns[I].Attributes then
        Result := Result + [Q.Table.Columns[I].Name];
  finally
    Q.Free;
  end;
end;

function TablesEn(const S: TSesionDb; const P: TDelphiDbParams): string;
var
  R: TJSONObject;
  L: TJSONArray;
  Tablas, Vistas: TArray<string>;
begin
  Tablas := TablasDeBase(S.Conn, False);
  Vistas := TablasDeBase(S.Conn, True);
  R := TJSONObject.Create;
  try
    R.AddPair('db', NombreDeConexion(S.Conexion));
    L := TJSONArray.Create;
    R.AddPair('tables', L);
    for var T in Tablas do
      L.Add(T);
    L := TJSONArray.Create;
    R.AddPair('views', L);
    for var T in Vistas do
      L.Add(T);
    // sin ninguna, el esquema que se miro (un agente no sabia si la base estaba
    // vacia o no la veia); por el enmascarador: en PG puede llamarse como el
    // usuario
    if (Length(Tablas) = 0) and (Length(Vistas) = 0) then
      R.AddPair('note', MsgFmt(SN_DB_SIN_TABLAS_FMT,
        [EnmascaraConexion(S.Conn.CurrentSchema, S.Conexion)]));
    Result := R.ToJSON;
  finally
    R.Free;
  end;
end;

function FieldsEn(const S: TSesionDb; const P: TDelphiDbParams): string;
var
  R, O: TJSONObject;
  L: TJSONArray;
  Tabla, Neg: string;
begin
  if not TablaDe(S, P.Table, Tabla, Neg) then
    Exit(Neg);
  var Autos := AutosDeTabla(S, Tabla);
  R := TJSONObject.Create;
  try
    R.AddPair('db', NombreDeConexion(S.Conexion));
    R.AddPair('table', Tabla);
    L := TJSONArray.Create;
    R.AddPair('fields', L);
    for var C in CamposDeTabla(S.Conn, Tabla) do
    begin
      O := TJSONObject.Create;
      L.AddElement(O);
      O.AddPair('name', C.Nombre);
      O.AddPair('type', C.Tipo);
      if C.Longitud > 0 then
        O.AddPair('length', TJSONNumber.Create(C.Longitud));
      if C.Precision > 0 then
      begin
        O.AddPair('precision', TJSONNumber.Create(C.Precision));
        O.AddPair('scale', TJSONNumber.Create(C.Escala));
      end;
      O.AddPair('nullable', TJSONBool.Create(C.Nulo));
      if C.Clave then
        O.AddPair('key', TJSONBool.Create(True));
      // lo que la base pone sola si un insert no lo da; el contador, tambien
      // como lo ve el generador (SQL Server no lo dice en su catalogo)
      if C.AutoInc or MatchText(C.Nombre, Autos) then
        O.AddPair('autoinc', TJSONBool.Create(True))
      else if C.Defecto then
        O.AddPair('default', TJSONBool.Create(True));
    end;
    // como se relaciona con las demas y por que se busca rapido, del
    // catalogo de la base (DB-P5 de la 1.29)
    L := TJSONArray.Create;
    R.AddPair('foreignKeys', L);
    for var K in ClavesAjenasDeTabla(S.Conn, Tabla) do
    begin
      O := TJSONObject.Create;
      L.AddElement(O);
      O.AddPair('name', K.Nombre);
      O.AddPair('fields', ArrayDeTextos(K.Campos));
      O.AddPair('references', K.Tabla);
      O.AddPair('referencedFields', ArrayDeTextos(K.CamposDeAlla));
    end;
    L := TJSONArray.Create;
    R.AddPair('indexes', L);
    for var Ix in IndicesDeTabla(S.Conn, Tabla) do
    begin
      O := TJSONObject.Create;
      L.AddElement(O);
      O.AddPair('name', Ix.Nombre);
      O.AddPair('fields', ArrayDeTextos(Ix.Campos));
      if Ix.Primario then
        O.AddPair('primary', TJSONBool.Create(True))
      else if Ix.Unico then
        O.AddPair('unique', TJSONBool.Create(True));
    end;
    Result := R.ToJSON;
  finally
    R.Free;
  end;
end;

function Fields(const P: TDelphiDbParams): string;
begin
  if P.Table.Trim = '' then
    Exit(MsgFmt(SR_DB_FALTA_FMT, ['fields', 'table']));
  Result := EnLaBase('fields', P, adLee, FieldsEn);
end;

{ Los campos de ATabla que nombra AFields (fields: una lista de nombres, cada
  uno como lo da el catalogo) o, sin ella, todos (los binarios solo con
  AConBinarios); '' o la negativa. Lo leian rows y create-view (C5 de la
  1.29). }
function CamposElegidos(const ACampos: TArray<TCampoDb>; const AFields, ATabla: string;
  AConBinarios: Boolean; out AElegidos: TArray<TCampoDb>): string;
var
  Nombres: TArray<string>;
  C: TCampoDb;
begin
  Result := '';
  AElegidos := [];
  if AFields.Trim <> '' then
  begin
    if not ListaDeTextos(AFields, Nombres) then
      Exit(MsgFmt(SR_DB_LISTA_FMT, ['fields', 'field names']));
    for var N in Nombres do
    begin
      if not CampoDe(ACampos, N, ATabla, C, Result) then
        Exit;
      AElegidos := AElegidos + [C];
    end;
  end
  else
    for var Cada in ACampos do
      if AConBinarios or not EsBinario(Cada.TipoDeCampo) then
        AElegidos := AElegidos + [Cada];
end;

function RowsEn(const S: TSesionDb; const P: TDelphiDbParams): string;
var
  Campos, Elegidos: TArray<TCampoDb>;
  Pars: TArray<TParametroDb>;
  Tabla, Neg, Where, OrderBy, Cols, Desde: string;
  Ordenados: TArray<string>;
  Q: TFDQuery;
  R: TJSONObject;
  Filas: TJSONArray;
  Total: Int64;
  Pag: TPagina;
  Truncado: Boolean;
begin
  // leer, siempre en una transaccion que se deshace: la segunda barrera
  S.Conn.StartTransaction;
  try
    if not TablaDe(S, P.Table, Tabla, Neg) then
      Exit(Neg);
    Campos := CamposDeTabla(S.Conn, Tabla);
    Result := CamposElegidos(Campos, P.Fields, Tabla, False, Elegidos);
    if Result <> '' then
      Exit;
    Cols := '';
    for var Cada in Elegidos do
      Cols := Cols + IfThen(Cols <> '', ', ') + CitaNombre(S.Conn, Cada.Nombre);
    Pars := [];
    Result := ClausulaDeFiltros(S, Tabla, Campos, P.Filters, Pars, Where);
    if Result <> '' then
      Exit;
    Result := ClausulaDeOrden(S, P.Order, Tabla, Campos, [], OrderBy, Ordenados);
    if Result <> '' then
      Exit;
    // Un orden TOTAL, para que una pagina y la siguiente no repitan ni salten
    // filas: lo pedido y, detras, la clave primaria (sin orden, la clave sola).
    // Sin ORDER BY ningun motor garantiza el mismo orden dos veces, y SQL
    // Server solo pagina en el motor con el (OFFSET...FETCH; sin el, FireDAC
    // pide TOP offset+limit y tira aqui lo de delante: leido en su generador,
    // FireDAC.Phys.MSSQLMeta, GetLimitSelect). DB-P1 de la 1.29. Una tabla
    // sin clave no tiene ese orden: la nota lo dice.
    var Desempate := '';
    var SinClave := True;
    for var K in Campos do
      if K.Clave then
      begin
        SinClave := False;
        if not MatchText(K.Nombre, Ordenados) then
          Desempate := Desempate + ', ' + CitaNombre(S.Conn, K.Nombre);
      end;
    if Desempate <> '' then
      if OrderBy = '' then
        OrderBy := ' ORDER BY ' + Desempate.Substring(2)
      else
        OrderBy := OrderBy + Desempate;
    Desde := ' FROM ' + CitaNombre(S.Conn, Tabla) + Where;
    Q := NuevaConsulta(S, 'SELECT ' + CuentaDe(S) + '(*)' + Desde, Pars);
    try
      Q.Open;
      Total := Q.Fields[0].AsLargeInt;
    finally
      Q.Free;
    end;
    Pag := PaginaDe(P.Offset, P.Limit, PAGINA_DB_ROWS, TOPE_DB);
    Q := NuevaConsulta(S, 'SELECT ' + Cols + Desde + OrderBy, Pars);
    try
      if Pag.Desde > 0 then
        Q.FetchOptions.RecsSkip := Pag.Desde;
      Q.FetchOptions.RecsMax := Pag.Max;
      Q.Open;
      R := TJSONObject.Create;
      try
        R.AddPair('db', NombreDeConexion(S.Conexion));
        R.AddPair('table', Tabla);
        Filas := FilasEnJson(Q, [], Truncado);
        // la pagina por EL paginador de las listas (total, shown, offset,
        // hasMore, nextOffset y la nota del tope): escribia offset, limit y
        // returned a su manera, sin decir si habia mas, y bajaba al tope en
        // silencio (F1-8 de la 1.29). Mas de High(Integer) filas no las cuenta
        // el paginador (la base si: CuentaDe)
        Pag.Total := Min(Total, High(Integer));
        Pag.Mostrados := Filas.Count;
        Pag.Report(R);
        if Truncado then
          R.AddPair('truncated', TJSONBool.Create(True));
        R.AddPair('rows', Filas);
        R.AddPair('note', MsgText(SN_DB_ROWS));
        if SinClave and (Total > Filas.Count) then
          R.AddPair('pagingNote', MsgText(SN_DB_SIN_CLAVE));
        Result := R.ToJSON;
      finally
        R.Free;
      end;
    finally
      Q.Free;
    end;
  finally
    if S.Conn.InTransaction then
      S.Conn.Rollback;
  end;
end;

function Rows(const P: TDelphiDbParams): string;
begin
  if P.Table.Trim = '' then
    Exit(MsgFmt(SR_DB_FALTA_FMT, ['rows', 'table']));
  Result := EnLaBase('rows', P, adLee, RowsEn);
end;

function SummaryEn(const S: TSesionDb; const P: TDelphiDbParams): string;
var
  Campos: TArray<TCampoDb>;
  Pars: TArray<TParametroDb>;
  Grupos, Etiquetas: TArray<string>;
  Tabla, Neg, Where, OrderBy, Sel, GroupBy, Expr, Op: string;
  Ordenados: TArray<string>;
  C: TCampoDb;
  Valores: TJSONArray;
  Obj: TJSONObject;
  Q: TFDQuery;
  R: TJSONObject;
  Filas: TJSONArray;
  Truncado: Boolean;
  I, Parte: Integer;
  Pag: TPagina;
  TotalDeGrupos: Int64;
begin
  S.Conn.StartTransaction;
  try
    if not TablaDe(S, P.Table, Tabla, Neg) then
      Exit(Neg);
    Campos := CamposDeTabla(S.Conn, Tabla);
    Sel := '';
    GroupBy := '';
    Etiquetas := [];
    Grupos := [];
    if (P.Group.Trim <> '') and not ListaDeTextos(P.Group, Grupos) then
      Exit(MsgFmt(SR_DB_LISTA_FMT, ['group', 'field names']));
    for var G in Grupos do
    begin
      var Trozos := G.Trim.Split([':']);
      if (Length(Trozos) > 2) then
        Exit(MsgFmt(SR_DB_PARTE_FMT, [G]));
      if not CampoDe(Campos, Trozos[0], Tabla, C, Neg) then
        Exit(Neg);
      Expr := CitaNombre(S.Conn, C.Nombre);
      if Length(Trozos) = 2 then
      begin
        Parte := IndexText(Trozos[1].Trim, PARTES_DE_FECHA);
        if (Parte < 0) or not EsCampoDeFecha(C) then
          Exit(MsgFmt(SR_DB_PARTE_FMT, [G]));
        Expr := '{fn ' + FUNCIONES_DE_PARTE[Parte] + '(' + Expr + ')}';
        Etiquetas := Etiquetas + [C.Nombre + ':' + PARTES_DE_FECHA[Parte]];
      end
      else
        Etiquetas := Etiquetas + [C.Nombre];
      Sel := Sel + IfThen(Sel <> '', ', ') + Expr;
      GroupBy := GroupBy + IfThen(GroupBy <> '', ', ') + Expr;
    end;
    if P.Values.Trim <> '' then
    begin
      Valores := ListaJson(P.Values);
      if Valores = nil then
        Exit(MsgFmt(SR_DB_LISTA_FMT, ['values', MsgText(SF_DB_AGREGADO_FORMA)]));
      try
        for I := 0 to Valores.Count - 1 do
        begin
          if not EntradaConCampo(Valores, 'values', I, MsgText(SF_DB_AGREGADO_FORMA), ['field', 'op'],
            Campos, Tabla, Obj, C, Neg) then
            Exit(Neg);
          Op := SinMayusculas(TextoDeValor(Obj.GetValue('op')));
          if not MatchText(Op, OPS_DE_VALOR) then
            Exit(MsgFmt(SR_DB_ENTRADA_FMT, ['values', I + 1, MsgText(SF_DB_AGREGADO_FORMA)]));
          if MatchText(Op, ['sum', 'avg']) and not EsNumero(C.TipoDeCampo) then
            Exit(MsgFmt(SR_DB_ENTRADA_FMT, ['values', I + 1, MsgFmt(SF_DB_AGREGADO_NUMERO_FMT, [C.Nombre])]));
          Sel := Sel + IfThen(Sel <> '', ', ') + AgregadoDe(S, Op, CitaNombre(S.Conn, C.Nombre), C.TipoDeCampo);
          Etiquetas := Etiquetas + [Op + '_' + C.Nombre];
        end;
      finally
        Valores.Free;
      end;
    end;
    Sel := Sel + IfThen(Sel <> '', ', ') + CuentaDe(S) + '(*)';
    Etiquetas := Etiquetas + ['n'];
    // cada etiqueta UNA vez: son las claves de cada grupo en la respuesta y lo
    // que nombra order. Un campo agrupado llamado n, o uno sum_x junto a la suma
    // de x, salian dos veces en el mismo objeto (CH15 del revisor de la 1.29)
    for I := 1 to High(Etiquetas) do
      for var J := 0 to I - 1 do
        if SameText(Etiquetas[I], Etiquetas[J]) then
          Exit(MsgFmt(SR_DB_ETIQUETA_REPETIDA_FMT, [Etiquetas[I]]));
    Pars := [];
    Result := ClausulaDeFiltros(S, Tabla, Campos, P.Filters, Pars, Where);
    if Result <> '' then
      Exit;
    Result := ClausulaDeOrden(S, P.Order, Tabla, Campos, Etiquetas, OrderBy, Ordenados);
    if Result <> '' then
      Exit;
    // por defecto, el primer valor (o n) de mayor a menor: "el que mas"
    if (OrderBy = '') and (GroupBy <> '') then
    begin
      var Primero := IntToStr(Min(Length(Grupos) + 1, Length(Etiquetas)));
      OrderBy := ' ORDER BY ' + Primero + ' DESC';
      Ordenados := [Primero];
    end;
    // ...y detras, los grupos: un orden TOTAL, para que una pagina y la
    // siguiente no repitan ni salten grupos (cada grupo es unico; DB-P3 de la
    // 1.29, como el de rows)
    if GroupBy <> '' then
      for I := 1 to Length(Grupos) do
        if not MatchText(IntToStr(I), Ordenados) then
          OrderBy := OrderBy + IfThen(OrderBy = '', ' ORDER BY ', ', ') + IntToStr(I);
    // cuantos grupos hay, para su pagina (si hay mas y desde donde): los
    // cuenta la base, con los mismos filtros; sin grupos el resumen es UNA
    // fila. Cada columna de una tabla derivada lleva nombre: SQL Server no
    // acepta una sin el (F1-8 de la 1.29)
    TotalDeGrupos := 1;
    if GroupBy <> '' then
    begin
      Q := NuevaConsulta(S, 'SELECT ' + CuentaDe(S) + '(*) FROM (SELECT 1 AS k FROM ' + CitaNombre(S.Conn, Tabla) + Where +
        ' GROUP BY ' + GroupBy + ') g', Pars);
      try
        Q.Open;
        TotalDeGrupos := Q.Fields[0].AsLargeInt;
      finally
        Q.Free;
      end;
    end;
    Pag := PaginaDe(P.Offset, P.Limit, PAGINA_DB_SUMMARY, TOPE_DB);
    Q := NuevaConsulta(S, 'SELECT ' + Sel + ' FROM ' + CitaNombre(S.Conn, Tabla) + Where +
      IfThen(GroupBy <> '', ' GROUP BY ' + GroupBy) + OrderBy, Pars);
    try
      if Pag.Desde > 0 then
        Q.FetchOptions.RecsSkip := Pag.Desde;
      Q.FetchOptions.RecsMax := Pag.Max;
      Q.Open;
      R := TJSONObject.Create;
      try
        R.AddPair('db', NombreDeConexion(S.Conexion));
        R.AddPair('table', Tabla);
        Filas := FilasEnJson(Q, Etiquetas, Truncado);
        // EL paginador, como rows
        Pag.Total := Min(TotalDeGrupos, High(Integer));
        Pag.Mostrados := Filas.Count;
        Pag.Report(R);
        if Truncado then
          R.AddPair('truncated', TJSONBool.Create(True));
        R.AddPair('groups', Filas);
        Result := R.ToJSON;
      finally
        R.Free;
      end;
    finally
      Q.Free;
    end;
  finally
    if S.Conn.InTransaction then
      S.Conn.Rollback;
  end;
end;

function Summary(const P: TDelphiDbParams): string;
begin
  if P.Table.Trim = '' then
    Exit(MsgFmt(SR_DB_FALTA_FMT, ['summary', 'table']));
  Result := EnLaBase('summary', P, adLee, SummaryEn);
end;

{ Los values de insert y update (objetos con field y value): las columnas citadas y
  las marcas de sus parametros, cada valor tipado por su campo (null escribe
  NULL; un binario, solo NULL: el JSON no lo trae); o la negativa. }
function ValoresParaEscribir(const S: TSesionDb; const ATabla: string; const ACampos: TArray<TCampoDb>;
  const AValores: string; var AParams: TArray<TParametroDb>; out ACols, AMarcas, ANombres: TArray<string>): string;
var
  Lista: TJSONArray;
  Obj: TJSONObject;
  Valor: TJSONValue;
  C: TCampoDb;
  V: Variant;
  Neg: string;
  I: Integer;
begin
  Result := '';
  ACols := [];
  AMarcas := [];
  ANombres := [];
  Lista := ListaJson(AValores);
  if Lista = nil then
    Exit(MsgFmt(SR_DB_LISTA_FMT, ['values', MsgText(SF_DB_VALOR_FORMA)]));
  try
    for I := 0 to Lista.Count - 1 do
    begin
      if not EntradaConCampo(Lista, 'values', I, MsgText(SF_DB_VALOR_FORMA), ['field', 'value'],
        ACampos, ATabla, Obj, C, Neg) then
        Exit(Neg);
      // values es UNA fila: un campo dos veces se negaba solo en update (lo dice la base) y en insert, que va
      // por un dataset, la segunda asignacion pisaba a la primera sin aviso (Hermes, completo de la 1.32.0,
      // 8-dic-2026). El nombre es el del catalogo, que da EntradaConCampo: exacto, como lo distingue la base
      var Ya := IndexStr(C.Nombre, ANombres);
      if Ya >= 0 then
        Exit(MsgFmt(SR_DB_CAMPO_REPETIDO_FMT, [I + 1, C.Nombre, Ya + 1]));
      Valor := Obj.GetValue('value');
      if Valor = nil then
        Exit(MsgFmt(SR_DB_ENTRADA_FMT, ['values', I + 1, MsgText(SF_DB_VALOR_FORMA)]));
      if Valor is TJSONNull then
        V := Null
      else if EsBinario(C.TipoDeCampo) then
        Exit(MsgFmt(SR_DB_ENTRADA_FMT, ['values', I + 1, MsgFmt(SF_DB_VALOR_BINARIO_FMT, [C.Nombre])]))
      else if not ValorParaCampo(Valor, C, V) then
        Exit(MsgFmt(SR_DB_ENTRADA_FMT, ['values', I + 1, MsgFmt(SF_DB_VALOR_NO_CABE_FMT, [C.Nombre, C.Tipo])]));
      ACols := ACols + [CitaNombre(S.Conn, C.Nombre)];
      ANombres := ANombres + [C.Nombre]; // el campo, para el dataset del insert
      AMarcas := AMarcas + [':' + NuevoParametro(AParams, V, C.TipoDeCampo)];
    end;
  finally
    Lista.Free;
  end;
end;

{ El insert por un dataset de FireDAC (Append/Post): su refresco tras el Post
  (UpdateOptions.RefreshMode) relee DENTRO del mismo INSERT lo que puso la
  base - la clave autoincremental, los automaticos y los predeterminados
  (RETURNING en PostgreSQL, el mismo lote en SQL Server) - y la fila vuelve
  como quedo (P3 de la 1.29.1; David: "despues de cada post se actualizan los
  predeterminados... o automaticos"). Los valores, los de ValoresParaEscribir,
  ya tipados por su campo y en el orden de ANombres.
  El 8-nov este camino se retiro por P4/P6 de test_db_plazo_llamada_129 (el
  hilo no volvia ni con la red de vuelta ni al cerrar el servidor). MEDIDO el
  9-nov: era el PROXY de la bateria, no FireDAC - al vencer el plazo de la
  orden, FireDAC cancela con PQcancel, que abre OTRA conexion y espera a que la
  base la CIERRE; el proxy no pasaba ese cierre al cliente y libpq esperaba
  para siempre. Con el proxy fiel a TCP, y contra una fila bloqueada por otra
  sesion (P7, la base directa), la cancelacion corta la orden y contesta.
  Sin clave primaria no hay con que volver a encontrar la fila: se escribe
  sin releer y devuelve nil (DB-031 lo dice). }
function InsertaConRelectura(const S: TSesionDb; const ATabla: string; const ANombres: TArray<string>;
  const APars: TArray<TParametroDb>): TJSONObject;
var
  Q: TFDQuery;
begin
  Result := nil;
  Q := ConsultaSinFilas(S, ATabla);
  try
    // un dataset que se escribe va y vuelve (NuevaConsulta es de solo ida)
    Q.FetchOptions.Unidirectional := False;
    // un NOT NULL con predeterminado o automatico lo pone la base, no el agente
    Q.UpdateOptions.CheckRequired := False;
    // la fila entera tras el Post: con rmOnDemand ni la clave serial de
    // PostgreSQL ni los predeterminados volvian (medido el 9-nov, K2b)
    Q.UpdateOptions.RefreshMode := rmAll;
    // el INSERT nombra EXACTAMENTE los campos que da el agente - tambien un
    // null, que escribe NULL y no el predeterminado: con los cambiados,
    // FireDAC callaba un null puesto sobre un null (medido el 9-nov, K4) -;
    // los demas no van, y los pone la base (predeterminado o automatico)
    Q.UpdateOptions.UpdateChangedFields := False;
    Q.Open;
    // la fila se vuelve a encontrar por su clave; sin ella FireDAC la buscaba
    // por TODOS sus campos, un predeterminado que el agente no dio no casaba,
    // y SQL Server contestaba DApt-400 sin escribir nada, donde la 1.29.0 la
    // escribia (medido el 9-nov-2026, hallazgo 9 del revisor). La clave, la
    // que FireDAC lee del catalogo (pfInKey); sin ella, sin releer
    var ConClave := False;
    for var K := 0 to Q.FieldCount - 1 do
      if pfInKey in Q.Fields[K].ProviderFlags then
        ConClave := True;
    if not ConClave then
      Q.UpdateOptions.RefreshMode := rmManual;
    for var K := 0 to Q.FieldCount - 1 do
      if IndexText(Q.Fields[K].FieldName, ANombres) < 0 then
        Q.Fields[K].ProviderFlags := Q.Fields[K].ProviderFlags - [pfInUpdate];
    Q.Append;
    for var K := 0 to High(ANombres) do
      Q.FieldByName(ANombres[K]).Value := APars[K].Valor;
    Q.Post;
    if not ConClave then
      Exit;
    Result := FilaEnJson(Q, []);
  finally
    Q.Free;
  end;
end;

{ insert, update y delete (ACmd): solo donde el json no dice access=read (lo
  niega AbreLaBase antes de conectar), y update y delete solo con filters que
  seleccionen algo. La sentencia la compone el servidor como las lecturas
  (nombres del catalogo citados por FireDAC, valores por parametro tipado) y
  va en una transaccion que solo se confirma si la base la acepta. La
  respuesta dice cuantas filas toco; un update o un delete que tocaria mas que
  su max se deshace (DB-028).
  El insert va por InsertaConRelectura y devuelve la fila como quedo (1.29.1). }
function EscribeEn(const ACmd: string; const S: TSesionDb; const P: TDelphiDbParams): string;
var
  Campos: TArray<TCampoDb>;
  Pars: TArray<TParametroDb>;
  Cols, Marcas, Nombres: TArray<string>;
  Tabla, Neg, Where, Sql, Sets: string;
  Q: TFDQuery;
  R, Fila: TJSONObject;
  Tocadas, Tope: Int64;
begin
  Fila := nil;
  S.Conn.StartTransaction;
  try
    if not TablaDe(S, P.Table, Tabla, Neg) then
      Exit(Neg);
    Campos := CamposDeTabla(S.Conn, Tabla);
    Pars := [];
    Cols := [];
    Marcas := [];
    if ACmd <> 'delete' then
    begin
      Result := ValoresParaEscribir(S, Tabla, Campos, P.Values, Pars, Cols, Marcas, Nombres);
      if Result <> '' then
        Exit;
      if Length(Cols) = 0 then
        Exit(MsgFmt(SR_DB_FALTA_FMT, [ACmd, 'values']));
    end;
    Result := ClausulaDeFiltros(S, Tabla, Campos, P.Filters, Pars, Where);
    if Result <> '' then
      Exit;
    // filters = [] no selecciona nada: sin WHERE, update y delete tocarian
    // todas las filas
    if (ACmd <> 'insert') and (Where = '') then
      Exit(MsgFmt(SR_DB_FALTA_FMT, [ACmd, 'filters']));
    if ACmd = 'insert' then
    begin
      Fila := InsertaConRelectura(S, Tabla, Nombres, Pars);
      Tocadas := 1;
    end
    else
    begin
      if ACmd = 'update' then
      begin
        Sets := '';
        for var K := 0 to High(Cols) do
          Sets := Sets + IfThen(Sets <> '', ', ') + Cols[K] + ' = ' + Marcas[K];
        Sql := 'UPDATE ' + CitaNombre(S.Conn, Tabla) + ' SET ' + Sets + Where;
      end
      else
        Sql := 'DELETE FROM ' + CitaNombre(S.Conn, Tabla) + Where;
      Q := NuevaConsulta(S, Sql, Pars);
      try
        Q.ExecSQL;
        Tocadas := Q.RowsAffected;
      finally
        Q.Free;
      end;
    end;
    // mas filas que su max: no se confirma (el finally deshace) y se dice
    // cuantas; un filtro equivocado tocaba miles, y una fila no va a la
    // papelera (la pasada en vivo de la 1.29). El insert, una
    if ACmd <> 'insert' then
    begin
      Tope := P.Max;
      if Tope <= 0 then
        Tope := StrToInt(TOPE_DB_ESCRITURA);
      if Tocadas > Tope then
        Exit(MsgFmt(SR_DB_TOCARIA_FMT, [ACmd, Tocadas, Tope, Tocadas]));
    end;
    // solo si quien la pidio sigue esperando (DB-022)
    S.Confirma;
    R := TJSONObject.Create;
    try
      R.AddPair('db', NombreDeConexion(S.Conexion));
      R.AddPair('table', Tabla);
      R.AddPair('affected', TJSONNumber.Create(Tocadas));
      // la fila nueva como la dejo la base: su clave, sus automaticos y sus
      // predeterminados
      if Fila <> nil then
      begin
        R.AddPair('row', Fila);
        Fila := nil; // ya es de R
      end
      else if ACmd = 'insert' then
        R.AddPair('rowNote', MsgText(SN_DB_SIN_CLAVE_SIN_FILA));
      Result := R.ToJSON;
    finally
      R.Free;
    end;
  finally
    Fila.Free; // la que no llego a la respuesta
    if S.Conn.InTransaction then
      S.Conn.Rollback;
  end;
end;

function Escribe(const ACmd: string; const P: TDelphiDbParams): string;
var
  Cmd: string;
begin
  if P.Table.Trim = '' then
    Exit(MsgFmt(SR_DB_FALTA_FMT, [ACmd, 'table']));
  if (ACmd <> 'delete') and (P.Values.Trim = '') then
    Exit(MsgFmt(SR_DB_FALTA_FMT, [ACmd, 'values']));
  if (ACmd <> 'insert') and (P.Filters.Trim = '') then
    Exit(MsgFmt(SR_DB_FALTA_FMT, [ACmd, 'filters']));
  Cmd := ACmd;
  Result := EnLaBase(ACmd, P, adEscribe,
    function(const S: TSesionDb; const Q: TDelphiDbParams): string
    begin
      Result := EscribeEn(Cmd, S, Q);
    end);
end;

type
  { Una columna de create-table como la pide el agente (C5 de la 1.29); -1 =
    no se pide (queda lo que ponga el generador, y la respuesta lo dice). }
  TColumnaNueva = record
    Nombre: string;
    Tipo: TFDDataType;
    Tamano, Precision, Escala: Integer;
    Requerida, Clave, AutoInc: Boolean;
  end;

const
  { LOS campos de una entrada de columns: los que se leen y los que dice DB-014 }
  CAMPOS_DE_UNA_COLUMNA: array [0 .. 7] of string = ('name', 'type', 'size', 'precision', 'scale',
    'required', 'key', 'autoinc');
  NUMEROS_DE_UNA_COLUMNA: array [0 .. 2] of string = ('size', 'precision', 'scale');
  SI_NO_DE_UNA_COLUMNA: array [0 .. 2] of string = ('required', 'key', 'autoinc');

{ Un nombre NUEVO (tabla, vista, columna; AQue lo dice): EL identificador de
  la casa (Lsp.Pascal.EsIdentificador: letras, digitos y _, sin empezar por un
  digito), porque el servidor lo escribe en el SQL. '' o DB-025. }
function NombreNuevoDenegado(const ANombre, AQue: string): string;
begin
  if EsIdentificador(ANombre) then
    Result := ''
  else
    Result := MsgFmt(SR_DB_NOMBRE_NUEVO_FMT, [ANombre, AQue]);
end;

{ La lista columns de create-table en sus columnas, sin abrir la base: '' o la
  negativa (DB-015 la forma, DB-014 una entrada, DB-025 un nombre). El tipo,
  por su nombre en FireDAC (TFDDataType: dtInt32, dtWideString...) por RTTI:
  si el motor lo tiene lo dice su generador, no una lista nuestra. }
function ColumnasNuevas(const ATexto: string; out AColumnas: TArray<TColumnaNueva>): string;
var
  Lista: TJSONArray;
  Nombres: TArray<string>;

  function Entrada(I: Integer; const APor: string): string;
  begin
    Result := MsgFmt(SR_DB_ENTRADA_FMT, ['columns', I + 1, APor]);
  end;

begin
  Result := '';
  AColumnas := [];
  Nombres := [];
  Lista := ListaJson(ATexto);
  if Lista = nil then
    Exit(MsgFmt(SR_DB_LISTA_FMT, ['columns', MsgText(SF_DB_COLUMNA_FORMA)]));
  try
    if Lista.Count = 0 then
      Exit(MsgFmt(SR_DB_LISTA_FMT, ['columns', MsgText(SF_DB_COLUMNA_FORMA)]));
    SetLength(AColumnas, Lista.Count);
    for var I := 0 to Lista.Count - 1 do
    begin
      if not (Lista.Items[I] is TJSONObject) then
        Exit(Entrada(I, MsgText(SF_DB_COLUMNA_FORMA)));
      var Obj := TJSONObject(Lista.Items[I]);
      var OtrasAjenas: TArray<string>;
      var Ajena := ClaveQueNoVa(Obj, CAMPOS_DE_UNA_COLUMNA, OtrasAjenas);
      if Ajena <> '' then
        Exit(Entrada(I, MsgFmt(SF_DB_COLUMNA_CAMPO_FMT, [Ajena, TambienDesconocidos(OtrasAjenas),
          string.Join(', ', CAMPOS_DE_UNA_COLUMNA)])));
      var C: TColumnaNueva;
      C := Default(TColumnaNueva);
      C.Tamano := -1;
      C.Precision := -1;
      C.Escala := -1;
      // el nombre y el tipo: textos, y los dos hacen falta
      var Nombre := Obj.GetValue('name');
      var Tipo := Obj.GetValue('type');
      if (Nombre = nil) or (Tipo = nil) then
        Exit(Entrada(I, MsgText(SF_DB_COLUMNA_FORMA)));
      if not (Nombre is TJSONString) then
        Exit(Entrada(I, MsgFmt(SF_DB_COLUMNA_TEXTO_FMT, ['name'])));
      if not (Tipo is TJSONString) then
        Exit(Entrada(I, MsgFmt(SF_DB_COLUMNA_TEXTO_FMT, ['type'])));
      C.Nombre := TJSONString(Nombre).Value.Trim;
      Result := NombreNuevoDenegado(C.Nombre, 'column');
      if Result <> '' then
        Exit;
      // dos con el mismo nombre: los motores no distinguen mayusculas en el
      // nombre de una columna sin comillas
      if MatchText(C.Nombre, Nombres) then
        Exit(Entrada(I, MsgFmt(SF_DB_COLUMNA_REPETIDA_FMT, [C.Nombre])));
      Nombres := Nombres + [C.Nombre];
      var Ord := GetEnumValue(TypeInfo(TFDDataType), TJSONString(Tipo).Value.Trim);
      if Ord < 0 then
        Exit(Entrada(I, MsgFmt(SF_DB_COLUMNA_TIPO_FMT, [TJSONString(Tipo).Value])));
      C.Tipo := TFDDataType(Ord);
      // los numeros (enteros, 0 o mas) y los si/no, cada uno de su tipo
      for var Par in Obj do
      begin
        var K := Par.JsonString.Value;
        var N: Integer;
        case IndexStr(K, NUMEROS_DE_UNA_COLUMNA) of
          0, 1, 2:
            begin
              if not (Par.JsonValue is TJSONNumber) or not TryStrToInt(Par.JsonValue.Value, N) or (N < 0) then
                Exit(Entrada(I, MsgFmt(SF_DB_COLUMNA_NUMERO_FMT, [K])));
              case IndexStr(K, NUMEROS_DE_UNA_COLUMNA) of
                0: C.Tamano := N;
                1: C.Precision := N;
              else
                C.Escala := N;
              end;
            end;
        end;
        if MatchStr(K, SI_NO_DE_UNA_COLUMNA) then
        begin
          if not (Par.JsonValue is TJSONBool) then
            Exit(Entrada(I, MsgFmt(SF_DB_COLUMNA_SI_NO_FMT, [K])));
          var B := TJSONBool(Par.JsonValue).AsBoolean;
          case IndexStr(K, SI_NO_DE_UNA_COLUMNA) of
            0: C.Requerida := B;
            1: C.Clave := B;
          else
            C.AutoInc := B;
          end;
        end;
      end;
      { un decimal sin su precision y su escala: el generador escribe
        DECIMAL(64) (o DECIMAL(p), escala 0), y PostgreSQL guarda 12.34 como 12
        en silencio y SQL Server niega el 64 (medido el 10-nov-2026, el test
        completo de Hermes). Ningun juez dice que tipo las pide: politica de la
        casa, los dos BCD de FireDAC (dtCurrency es MONEY, de escala fija) }
      if (C.Tipo in [dtBCD, dtFmtBCD]) and ((C.Precision < 0) or (C.Escala < 0)) then
        Exit(Entrada(I, MsgFmt(SF_DB_COLUMNA_DECIMAL_FMT, [TJSONString(Tipo).Value.Trim])));
      AColumnas[I] := C;
    end;
  finally
    Lista.Free;
  end;
end;

{ create-table (C5 de la 1.29): la tabla NUEVA P.Table con P.Columns. Su SQL
  lo compone EL generador de FireDAC para ese motor
  (IFDPhysCommandGenerator.GenerateCreateTable) SIN goSkipUnsupTypes: con el
  -lo pone TFDTable.CreateTable- una columna de un tipo que el motor no tiene
  se saltaba en silencio; sin el, FireDAC la niega (FD-353, medido el 7-nov-2026
  en MSSQL y PG). Una columna solo cuenta con su nombre de origen y caBase
  (ColumnStorable: sin ellos el generador daba una lista VACIA sin error,
  medido); NOT NULL es quitarle caAllowNull. Sin DROP: un nombre que ya es una
  tabla o una vista se niega antes. Todo en una transaccion (los dos motores la
  tienen para esto, medido), y la respuesta lleva el SQL que se ejecuto. }
function CreaTablaEn(const S: TSesionDb; const P: TDelphiDbParams): string;
var
  Columnas: TArray<TColumnaNueva>;
  T: TFDDatSTable;
  Gen: IFDPhysCommandGenerator;
  Sqls: TStrings;
  Hechas: TArray<string>;
  Tabla, Neg: string;
  R: TJSONObject;
begin
  Result := ColumnasNuevas(P.Columns, Columnas);
  if Result <> '' then
    Exit;
  S.Conn.StartTransaction;
  try
    if TablaDe(S, P.Table, Tabla, Neg) then
      Exit(MsgFmt(SR_DB_YA_EXISTE_FMT, [Tabla, NombreDeConexion(S.Conexion)]));
    T := TFDDatSTable.Create(P.Table.Trim);
    try
      T.SourceName := P.Table.Trim;
      for var C in Columnas do
      begin
        var Col := T.Columns.Add(C.Nombre, C.Tipo);
        Col.SourceName := C.Nombre;
        Col.Attributes := Col.Attributes + [caBase];
        if C.Tamano >= 0 then
          Col.Size := C.Tamano;
        if C.Precision >= 0 then
          Col.Precision := C.Precision;
        if C.Escala >= 0 then
          Col.Scale := C.Escala;
        if C.Requerida then
          Col.Attributes := Col.Attributes - [caAllowNull];
        if C.Clave then
          Col.Options := Col.Options + [coInKey];
        if C.AutoInc then
          Col.Attributes := Col.Attributes + [caAutoInc];
      end;
      S.Conn.ConnectionIntf.CreateCommandGenerator(Gen, nil);
      try
        Gen.Options := S.Conn.OptionsIntf;
        Gen.Table := T;
        Gen.GenOptions := [goBeautify];
        Sqls := Gen.GenerateCreateTable([tpTable .. tpIndexes]);
        try
          Hechas := Sqls.ToStringArray;
        finally
          Sqls.Free;
        end;
      finally
        // antes que la tabla que mira
        Gen := nil;
      end;
    finally
      T.Free;
    end;
    for var Sql in Hechas do
      S.Conn.ExecSQL(Sql);
    // como la nombra el catalogo (en PG, sin comillas, en minusculas)
    if not TablaDe(S, P.Table, Tabla, Neg) then
      Tabla := P.Table.Trim;
    // solo si quien la pidio sigue esperando (DB-022)
    S.Confirma;
    R := TJSONObject.Create;
    try
      R.AddPair('db', NombreDeConexion(S.Conexion));
      R.AddPair('table', Tabla);
      R.AddPair('sql', ArrayDeTextos(Hechas));
      R.AddPair('note', MsgText(SN_DB_CREADO));
      Result := R.ToJSON;
    finally
      R.Free;
    end;
  finally
    if S.Conn.InTransaction then
      S.Conn.Rollback;
  end;
end;

function CreaTabla(const P: TDelphiDbParams): string;
var
  Columnas: TArray<TColumnaNueva>;
begin
  if P.Table.Trim = '' then
    Exit(MsgFmt(SR_DB_FALTA_FMT, ['create-table', 'table']));
  if P.Columns.Trim = '' then
    Exit(MsgFmt(SR_DB_FALTA_FMT, ['create-table', 'columns']));
  // lo que se juzga sin la base, antes de abrirla
  Result := NombreNuevoDenegado(P.Table.Trim, 'table');
  if Result = '' then
    Result := ColumnasNuevas(P.Columns, Columnas);
  if Result = '' then
    Result := EnLaBase('create-table', P, adCrea, CreaTablaEn);
end;

{ create-view (C5 de la 1.29): la vista NUEVA P.View con los campos de
  P.Table (fields; sin ellos, todos): CREATE VIEW <vista> AS SELECT <campos>
  FROM <tabla>, la forma que tienen los dos motores. La tabla y sus campos,
  como los da el catalogo y citados por FireDAC (CitaNombre); la vista, como
  el generador nombra una tabla nueva (NombreNuevoCitado). Sin filters: un
  WHERE pediria sus valores como LITERALES y ningun juez los compone sin
  riesgo (medido el 7-nov-2026: las macros de texto de FireDAC dejan el SQL sin
  cerrar con una comilla en el valor, en MSSQL y en PG). }
function CreaVistaEn(const S: TSesionDb; const P: TDelphiDbParams): string;
var
  Elegidos: TArray<TCampoDb>;
  Nombres: TArray<string>;
  Tabla, Vista, Neg, Cols, Sql: string;
  R: TJSONObject;
begin
  S.Conn.StartTransaction;
  try
    if not TablaDe(S, P.Table, Tabla, Neg) then
      Exit(Neg);
    if TablaDe(S, P.View, Vista, Neg) then
      Exit(MsgFmt(SR_DB_YA_EXISTE_FMT, [Vista, NombreDeConexion(S.Conexion)]));
    Result := CamposElegidos(CamposDeTabla(S.Conn, Tabla), P.Fields, Tabla, True, Elegidos);
    if Result <> '' then
      Exit;
    Cols := '';
    Nombres := [];
    for var C in Elegidos do
    begin
      Cols := Cols + IfThen(Cols <> '', ', ') + CitaNombre(S.Conn, C.Nombre);
      Nombres := Nombres + [C.Nombre];
    end;
    Sql := 'CREATE VIEW ' + NombreNuevoCitado(S.Conn, P.View.Trim) + ' AS SELECT ' + Cols + ' FROM ' +
      CitaNombre(S.Conn, Tabla);
    S.Conn.ExecSQL(Sql);
    if not TablaDe(S, P.View, Vista, Neg) then
      Vista := P.View.Trim;
    // solo si quien la pidio sigue esperando (DB-022)
    S.Confirma;
    R := TJSONObject.Create;
    try
      R.AddPair('db', NombreDeConexion(S.Conexion));
      R.AddPair('view', Vista);
      R.AddPair('table', Tabla);
      R.AddPair('fields', ArrayDeTextos(Nombres));
      // una lista, como la de create-table (su generador puede dar varias)
      R.AddPair('sql', ArrayDeTextos([Sql]));
      R.AddPair('note', MsgText(SN_DB_CREADO));
      Result := R.ToJSON;
    finally
      R.Free;
    end;
  finally
    if S.Conn.InTransaction then
      S.Conn.Rollback;
  end;
end;

function CreaVista(const P: TDelphiDbParams): string;
begin
  if P.Table.Trim = '' then
    Exit(MsgFmt(SR_DB_FALTA_FMT, ['create-view', 'table']));
  if P.View.Trim = '' then
    Exit(MsgFmt(SR_DB_FALTA_FMT, ['create-view', 'view']));
  Result := NombreNuevoDenegado(P.View.Trim, 'view');
  if Result = '' then
    Result := EnLaBase('create-view', P, adCrea, CreaVistaEn);
end;

function Connections: string;
var
  Neg: string;
  Lista: TArray<TConexionDb>;
  R: TJSONObject;
  Bases, Inutiles: TJSONArray;
begin
  Lista := ConexionesDbDeLaSesion(Neg);
  if Neg <> '' then
    Exit(Neg);
  R := TJSONObject.Create;
  try
    R.AddPair('note', MsgText(SN_DB_CONNECTIONS));
    Bases := TJSONArray.Create;
    R.AddPair('databases', Bases);
    Inutiles := nil;
    for var C in Lista do
    begin
      var Por := DefectoDeConexion(C);
      if Por = '' then
      begin
        var B := TJSONObject.Create;
        Bases.AddElement(B);
        B.AddPair('db', NombreDeConexion(C));
        B.AddPair('engine', C.Motor);
        // su nivel, el valor que el lector acepto (read | write | create)
        B.AddPair('access', C.Acceso);
      end
      else
        ApuntaConexionInutil(R, Inutiles, 'db', NombreDeConexion(C), Por);
    end;
    Result := R.ToJSON;
  finally
    R.Free;
  end;
end;

{ TDelphiDbTool }

constructor TDelphiDbTool.Create;
begin
  inherited;
  FName := 'delphi_db';
  FDescription := SD_DB;
end;

function TDelphiDbTool.ExecuteWithParams(const Params: TDelphiDbParams): string;
var
  Cmd, Suyos, VaCon, Sobra: string;
begin
  Cmd := SinMayusculas(Params.Command.Trim);
  if Cmd = '' then
    Cmd := 'connections';
  // lo que no es del comando se dice (Lsp.Guard.ParametroQueNoVa)
  Sobra := ParametroQueNoVa(Cmd, [
      'connections', '',
      'tables', 'db',
      'fields', 'db table',
      'rows', 'db table fields filters order limit offset',
      'summary', 'db table filters group values order limit offset',
      'insert', 'db table values',
      'update', 'db table values filters max',
      'delete', 'db table filters max',
      'create-table', 'db table columns',
      'create-view', 'db table view fields'],
    ['db', Params.Db, '', 'table', Params.Table, '', 'fields', Params.Fields, '',
     'filters', Params.Filters, '', 'order', Params.Order, '',
     'limit', IfThen(Params.Limit <> 0, IntToStr(Params.Limit)), '',
     'offset', IfThen(Params.Offset <> 0, IntToStr(Params.Offset)), '',
     'max', IfThen(Params.Max <> 0, IntToStr(Params.Max)), '',
     'group', Params.Group, '', 'values', Params.Values, '', 'columns', Params.Columns, '',
     'view', Params.View, ''], Suyos, VaCon);
  if Sobra <> '' then
    Exit(MsgFmt(SR_DB_NO_VA_CON_COMANDO_FMT, [Sobra, Cmd, Cmd, Suyos]) + VaCon);
  case IndexText(Cmd, ['connections', 'tables', 'fields', 'rows', 'summary', 'insert', 'update', 'delete',
    'create-table', 'create-view']) of
    0: Result := Connections;
    1: Result := EnLaBase('tables', Params, adLee, TablesEn);
    2: Result := Fields(Params);
    3: Result := Rows(Params);
    4: Result := Summary(Params);
    5, 6, 7: Result := Escribe(Cmd, Params);
    8: Result := CreaTabla(Params);
    9: Result := CreaVista(Params);
  else
    Result := MsgText(SR_DB_COMANDO);
  end;
end;

initialization
  TMCPRegistry.RegisterTool('delphi_db',
    function: IMCPTool begin Result := TDelphiDbTool.Create; end);

end.
