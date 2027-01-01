unit Bat.DbPlazoLlamada129;

{ delphi_db (1.29, CH11): el plazo de la llamada ENTERA. Una base que abre y despues calla (la red que se queda
  muda: ni contesta ni cierra) dejaba la llamada sin volver: medido el 7-nov-2026 con un proxy que calla tras el
  mensaje K de la conexion, tables no volvia en 240 s. Las ordenes de la conexion de FireDAC (BEGIN, COMMIT,
  ROLLBACK, DEALLOCATE) y el parse de un comando no llevan el CmdExecTimeout de las de un comando, y cuando este
  salta, la cancelacion de libpq vuelve por la misma conexion callada. El proxy (db_arnes.ProxyPg) calla en el
  mensaje que se le dice.

    P0 control, por el proxy sin cortar: tables contesta, y un insert a tiempo se confirma (se lee directo)
    P1 tables con el proxy callado en el cursor del catalogo: DB-022 en los segundos que dice, no mas.
       ROJO contra 040e36bb (no vuelve)
    P2 ...y mientras su hilo sigue esperando a la base, el servidor contesta otra llamada al momento
    P3 rows callado en el BEGIN (una orden de la conexion, sin plazo de comando): DB-022
    P4 insert callado en su INSERT: DB-022; despues la red vuelve (suelta), el INSERT llega a la base y el hilo
       acaba, y la fila NO esta: lo que el hilo hace despues de contestar no se confirma (TSesionDb.Confirma).
       ROJO con el mutante que confirma con S.Conn.Commit
    P0b/P4b (P3 de la 1.29.1: el insert va por un dataset de FireDAC y devuelve la fila como quedo): en una tabla
       serial devuelve su clave; callado en su INSERT (el que relee con RETURNING), lo mismo que P4
    P7 el caso REAL de un ERP: otra sesion retiene la fila y el insert espera a su bloqueo; el plazo de la orden
       de FireDAC cancela (PQcancel, por otra conexion), la base, que SI tiene la orden, la corta y contesta: un
       error de la base a los ~30 s, sin DB-022, y la conexion sigue sirviendo. Lo que el agujero negro del proxy
       (que se traga la orden y deja vivo el TCP) no deja ver
    P5 ningun secreto del json en ninguna respuesta
    P6 con hilos todavia esperando a la base callada, el servidor sale LIMPIO al cerrarle stdin (rc 0): les cierra
       el socket (Lsp.BaseDeDatos, DespiertaLasAbandonadas). ROJO sin ello (medido con cdb): FireDAC cierra su
       conexion al destruir su gestor con el cerrojo tomado y el hilo despierto no puede soltarla (interbloqueo), o
       usa lo ya liberado (0xC0000005). Solo PostgreSQL: el ODBC de SQL Server no da el socket (limite declarado)

  De tests\python\test_db_plazo_llamada_129.py. }

interface

implementation

uses
  System.StrUtils, Bat.Db, Bat.Maquina, System.SysUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  TABLA = 't_db129p';
  TABLA_S = 't_db129ps'; // con serial: el insert relee su clave (P0b, P4b)
  LA_DIRECTA = PROYECTO + '/pg';
  POR_EL_PROXY = PROYECTO + '/pgx';
  CON_ESCRITURA = PROYECTO + '/pgw';

type
  TDbPlazoLlamada129 = class(TPruebaDb)
  strict private
    Px: TProxyPg;
    Tardo: Double;
    function Pide(const AArgs: array of const; APlazo: Integer = 0): string;
    function ATiempo(const R: string): Boolean;
    function Inserta(const ADonde, ATabla: string; const AValores: array of const): string;
    function Ids(const ATabla: string = TABLA): string;
    function Tablas_(const ADonde: string; out R: string): Boolean;
    function VuelveLaRed(ATramo: TTramo): Boolean;
    function DondeCallo: string;
    procedure LosCallados;
    procedure ElBloqueo;
  public
    procedure Mide; override;
  end;

{ Lo que contesta, y cuanto tarda; una que no vuelve en su plazo no trae respuesta (el rojo). }
function TDbPlazoLlamada129.Pide(const AArgs: array of const; APlazo: Integer): string;
begin
  var T0 := Segundos;
  Result := Db(AArgs, APlazo);
  Tardo := Segundos - T0;
end;

{ DB-022 y en su plazo -los segundos que dice, que son los del servidor-: ni antes (no corto lo que iba bien) ni mucho despues. }
function TDbPlazoLlamada129.ATiempo(const R: string): Boolean;
begin
  var M := TRegEx.Match(R, 'within (\d+) seconds');
  Result := Abre(R, SR_DB_CALLA_FMT) and M.Success;
  if Result then
  begin
    var N := M.Groups[1].Value.ToInteger;
    Result := (N - 1 <= Tardo) and (Tardo <= N + 15);
  end;
end;

function TDbPlazoLlamada129.Inserta(const ADonde, ATabla: string; const AValores: array of const): string;
begin
  Result := Pide(['command', 'insert', 'db', ADonde, 'table', ATabla, 'values', Lista(AValores)]);
end;

{ Los id de la tabla, leidos por la base directa (sin el proxy): '1 2'. Lo que no es una lista de filas lo dice. }
function TDbPlazoLlamada129.Ids(const ATabla: string): string;
begin
  var J := DbJ(['command', 'rows', 'db', LA_DIRECTA, 'table', ATabla, 'order', 'id']);
  Result := IfThen(J['rows'].EsLista, string.Join(' ', J['rows'].TextosDe(['id'])), '(sin filas)');
end;

function TDbPlazoLlamada129.Tablas_(const ADonde: string; out R: string): Boolean;
begin
  R := Pide(['command', 'tables', 'db', ADonde], 30);
  Result := TJson.De(R)['tables'].Trae(TABLA);
end;

function TDbPlazoLlamada129.DondeCallo: string;
begin
  Result := if Px.Callada <> nil then Px.Callada.Orden else 'no callo';
end;

{ Vuelta la red, el hilo acaba y cierra su conexion. }
function TDbPlazoLlamada129.VuelveLaRed(ATramo: TTramo): Boolean;
begin
  ATramo.Suelta;
  var Hasta := Segundos + 30;
  while not ATramo.Cerrada and (Segundos < Hasta) do
    Sleep(500);
  Result := ATramo.Cerrada;
end;

function CallaEn(const ATipos, ATexto: string): TCallaEn;
begin
  Result := function(const ATipo, ASql: string): Boolean
    begin
      Result := ATipos.Contains(ATipo) and ASql.TrimLeft.ToUpper.StartsWith(ATexto);
    end;
end;

procedure TDbPlazoLlamada129.LosCallados;
var
  R: string;
begin
  // P0
  Check('P0 por el proxy sin cortar, tables contesta', Tablas_(POR_EL_PROXY, R), Copy(R, 1, 300));
  R := Inserta(POR_EL_PROXY, TABLA, [Obj(['field', 'id', 'value', 1]), Obj(['field', 'nombre', 'value', 'uno'])]);
  Check('P0 ...y un insert a tiempo se confirma', (TJson.De(R)['affected'].Num = 1) and (Ids = '1'), Copy(R, 1, 300));
  R := Inserta(POR_EL_PROXY, TABLA_S, [Obj(['field', 'nombre', 'value', 'uno'])]);
  var Fila := TJson.De(R)['row'];
  var IdsS := Ids(TABLA_S);
  Check('P0b en una tabla serial el insert devuelve la fila con la clave que puso la base', Fila['id'].EsEntero and
    (Fila['nombre'].Txt = 'uno') and (IdsS = Fila['id'].Txt), Dice([Copy(R, 1, 300), IdsS]));
  // P1
  Px.Arma(CallaEn('P', 'DECLARE'));
  R := Pide(['command', 'tables', 'db', POR_EL_PROXY]);
  var Tardo1 := Tardo;
  Check('preparacion P1: el proxy callo en el cursor del catalogo', DondeCallo.Contains('DECLARE'), DondeCallo);
  Check('P1 tables con la base callada: DB-022 en los segundos que dice. ROJO contra 040e36bb', ATiempo(R), Format('%.1f s: %s', [Tardo1,
    Copy(R, 1, 300)]));
  // P2
  Check('P2 con ese hilo esperando a la base, otra llamada contesta al momento', Tablas_(LA_DIRECTA, R) and (Tardo < 10),
    Format('%.1f s: %s', [Tardo, Copy(R, 1, 300)]));
  // P3
  Px.Arma(CallaEn('Q', 'BEGIN'));
  R := Pide(['command', 'rows', 'db', POR_EL_PROXY, 'table', TABLA]);
  Check('preparacion P3: el proxy callo en el BEGIN', DondeCallo.Contains('BEGIN'), DondeCallo);
  Check('P3 rows callado en el BEGIN (sin plazo de comando): DB-022 en su plazo', ATiempo(R), Format('%.1f s: %s', [Tardo, Copy(R, 1, 300)]));
  // P4
  Px.Arma(CallaEn('P', 'INSERT'));
  R := Inserta(POR_EL_PROXY, TABLA, [Obj(['field', 'id', 'value', 2]), Obj(['field', 'nombre', 'value', 'dos'])]);
  var T4 := Px.Callada;
  Check('preparacion P4: el proxy callo en el INSERT', DondeCallo.Contains('INSERT'), DondeCallo);
  Check('P4 insert callado: DB-022 en su plazo', ATiempo(R), Format('%.1f s: %s', [Tardo, Copy(R, 1, 300)]));
  if T4 <> nil then
  begin
    Check('preparacion P4: vuelta la red, el hilo acabo y cerro su conexion', VuelveLaRed(T4), 'sigue abierta a los 30 s');
    var Quedan := Ids;
    Check('P4 ...y la fila no esta: despues de contestar no se confirma nada. ROJO con el mutante de Commit', Quedan = '1', 'ids=' + Quedan);
  end;
  // P4b: el INSERT del dataset que relee (RETURNING); se calla en el mensaje que lo lleve, sea P o Q
  Px.Arma(CallaEn('PQ', 'INSERT'));
  R := Inserta(POR_EL_PROXY, TABLA_S, [Obj(['field', 'nombre', 'value', 'callado'])]);
  T4 := Px.Callada;
  Check('preparacion P4b: el proxy callo en el INSERT de la tabla serial', DondeCallo.Contains('INSERT'), DondeCallo);
  Check('P4b insert que relee, callado: DB-022 en su plazo', ATiempo(R), Format('%.1f s: %s', [Tardo, Copy(R, 1, 300)]));
  if T4 <> nil then
  begin
    Check('P4b vuelta la red, el hilo acabo y cerro su conexion', VuelveLaRed(T4), 'sigue abierta a los 30 s');
    var Quedan := Ids(TABLA_S);
    Check('P4b ...y la fila no esta', Quedan = IdsS, Quedan);
  end;
end;

{ P7: el bloqueo de otra sesion de la base. }
procedure TDbPlazoLlamada129.ElBloqueo;
var
  R: string;
begin
  var Bloqueo := SqlPgFondo(Format('BEGIN; INSERT INTO %s (id, nombre) VALUES (70, ''retenida''); SELECT pg_sleep(50); ROLLBACK;', [TABLA]));
  if Bloqueo = nil then
  begin
    Writeln('NOTA P7: sin psql no se retiene el bloqueo: no se mide');
    Exit;
  end;
  try
    Sleep(3000); // que tome el bloqueo de la clave 70
    R := Inserta(CON_ESCRITURA, TABLA, [Obj(['field', 'id', 'value', 70]), Obj(['field', 'nombre', 'value', 'espera'])]);
    Check('P7 un insert que espera a un bloqueo: el plazo de la orden lo cancela y contesta la base, sin DB-022', (25 <= Tardo) and
      (Tardo < 45) and Abre(R, SR_DB_RESPONDE_FMT), Format('%.1f s: %s', [Tardo, Copy(R, 1, 300)]));
    Check('P7 ...y la base sigue sirviendo al momento', Tablas_(CON_ESCRITURA, R) and (Tardo < 10), Format('%.1f s: %s', [Tardo, Copy(R, 1,
      200)]));
  finally
    Bloqueo.Free;
  end;
end;

procedure TDbPlazoLlamada129.Mide;
begin
  Prepara;
  Px := TProxyPg.Create(Pg['server'].Txt, StrToIntDef(Pg['port'].Txt, 5432));
  try
    Conexiones(Obj(['pg', Entrada(Pg, ['access', 'read']), 'pgx', Entrada(Pg, ['server', '127.0.0.1', 'port', Px.Puerto, 'access', 'write']),
      // P7: la base DIRECTA y con escritura, sin el proxy (su cancelacion va por otra conexion a la base)
      'pgw', Entrada(Pg, ['access', 'write'])]));
    if not SqlPg(Format('DROP TABLE IF EXISTS %0:s, %1:s; CREATE TABLE %0:s (id int PRIMARY KEY, nombre varchar(60)); ' +
      'CREATE TABLE %1:s (id serial PRIMARY KEY, nombre varchar(60));', [TABLA, TABLA_S])) then
      NoMide('el PostgreSQL de pruebas no responde o no deja crear ' + TABLA);
    try
      LevantaDb('db-plazo', nil, 150);
      LosCallados;
      ElBloqueo;
      // P5
      Check('P5 ningun secreto del json en ninguna respuesta', Fugas = '', 'posiciones ' + Fugas);
      // P6
      var T0 := Segundos;
      Cierra(Srv);
      var Dt := Segundos - T0;
      Check('P6 con hilos esperando a la base callada, el servidor sale limpio al cerrarle stdin', (UltimaParada = 0) and (Dt < 15),
        Format('rc=%d en %.1f s', [UltimaParada, Dt]));
    finally
      Cierra(Srv);
      SqlPg(Format('DROP TABLE IF EXISTS %s, %s;', [TABLA, TABLA_S]));
    end;
  finally
    Px.Free;
  end;
end;

initialization
  Apunta('db_plazo_llamada_129', 'delphi_db 1.29: el plazo de la llamada entera (CH11)', TDbPlazoLlamada129);

end.
