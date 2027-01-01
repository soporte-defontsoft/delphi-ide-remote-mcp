unit Bat.DbNombres129;

{ delphi_db 1.29 (CH13, CH14, CH15 del revisor del paisaje): los nombres que un agente da y los que compone el
  servidor, en MSSQL y PostgreSQL.

    (Contra 166bea8b: 5 de 10 en rojo, N1, N3 y N5; N3 contestaba ("n":5,"n":2).)
    N1  CH13 order de un campo con un espacio en el nombre ("Fecha Alta desc"): se ordena por el. Partir por
        espacios lo negaba con DB-016. ROJO contra 166bea8b
    N2  ...y un espacio que no es de un campo sigue siendo la forma de order: 'id sideways' es DB-016 (lo de antes)
    N3  CH15 summary agrupando por un campo llamado n: la cuenta tambien es n, dos claves iguales en cada grupo ->
        DB-027 la nombra. ROJO contra 166bea8b (contestaba con la clave repetida)
    N4  ...un summary sin choque (grupo, sum_n y n) contesta como siempre (control)
    N5  CH15 una entrada del fichero de conexiones con el separador en su nombre (mal/alias): no se usa, y dice por
        que (a/b + c y a + b/c eran el mismo nombre). ROJO contra 166bea8b
    N6  CH14 el contrato dice los topes del codigo: limit (rows, summary y el maximo) son PAGINA_DB_ROWS,
        PAGINA_DB_SUMMARY y TOPE_DB de Lsp.Texts, los que pasa Mcp.Tools.Db a PaginaDe (desde F1-8 de la 1.29
        el texto se compone con ellos y viven alli: antes eran LIMITE_*_DB de Mcp.Tools.Db)

  De tests\python\test_db_nombres_129.py. }

interface

implementation

uses
  Bat.Db, System.SysUtils, Bat.Ide, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TDbNombres129 = class(TPruebaDb)
  strict private
    procedure PorMotor(const AMotor: string);
  public
    procedure Mide; override;
  end;

const
  TABLA = 't_db129n';
  FILAS = '(1, ''2026-01-10'', 5, ''a''), (2, ''2026-03-01'', 7, ''b''), (3, ''2026-02-15'', 5, ''a'')';

procedure TDbNombres129.PorMotor(const AMotor: string);
begin
  var D := PROYECTO + '/' + AMotor;
  var R := Db(['command', 'rows', 'db', D, 'table', TABLA, 'order', 'Fecha Alta desc']);
  Check(Format('N1 %s: order por un campo con un espacio ("Fecha Alta desc"). ROJO contra 166bea8b', [AMotor]),
    Junta(TJson.De(R)['rows'].TextosDe(['id'])) = Junta(['2', '3', '1']), Copy(R, 1, 400));
  R := Db(['command', 'rows', 'db', D, 'table', TABLA, 'order', 'id sideways']);
  Check(Format('N2 %s: un espacio que no es de un campo, la forma de order (DB-016), como antes', [AMotor]), Abre(R, SR_DB_ORDEN_FMT),
    Copy(R, 1, 300));
  R := Db(['command', 'summary', 'db', D, 'table', TABLA, 'group', Lista(['n'])]);
  Check(Format('N3 %s: agrupar por un campo n choca con la cuenta n: DB-027 la nombra. ROJO contra 166bea8b', [AMotor]), Abre(R,
    SR_DB_ETIQUETA_REPETIDA_FMT) and R.Contains('"n"'), Copy(R, 1, 300));
  R := Db(['command', 'summary', 'db', D, 'table', TABLA, 'group', Lista(['grupo']), 'values', Lista([Obj(['field', 'n', 'op', 'sum'])])]);
  var Grupos := Ordena(Cada(TJson.De(R)['groups'].Lista, function(const G: TJson): string
    begin
      Result := G['grupo'].Txt + ' ' + G['sum_n'].Txt + ' ' + G['n'].Txt;
    end));
  Check(Format('N4 %s: sin choque (grupo, sum_n, n), como siempre', [AMotor]), not Fallo(R) and Iguales(Grupos, ['a 10 2', 'b 7 1']),
    Copy(R, 1, 400));
end;

procedure TDbNombres129.Mide;
begin
  Prepara;
  Conexiones(Obj(['mssql', Entrada(Ms, ['access', 'read']), 'pg', Entrada(Pg, ['access', 'read']), 'mal/alias', Entrada(Ms, ['access',
    'read'])]));
  try
    var Medidos := EnLosDos(Format('IF OBJECT_ID(''dbo.%0:s'') IS NOT NULL DROP TABLE dbo.%0:s; CREATE TABLE dbo.%0:s (id int PRIMARY KEY, ' +
      '[Fecha Alta] date, n int, grupo nvarchar(10)); INSERT INTO dbo.%0:s VALUES %1:s;', [TABLA, FILAS]),
      Format('DROP TABLE IF EXISTS %0:s; CREATE TABLE %0:s (id int PRIMARY KEY, "Fecha Alta" date, n int, grupo varchar(10)); ' +
      'INSERT INTO %0:s VALUES %1:s;', [TABLA, FILAS]));
    LevantaDb('db-nombres');
    for var M in Medidos do
      PorMotor(M);
    var J := DbJ(['command', 'connections']);
    Check('N5 una entrada con el separador en su nombre: no se usa y dice por que. ROJO contra 166bea8b', PorClave(J['unusable'].Lista, 'db',
      'why')[PROYECTO + '/mal/alias'].Txt = Format(SF_CONEXIONES_NOMBRE_FMT, ['/']), Copy(J['unusable'].Txt, 1, 400));
    var Topes := Cada(['PAGINA_DB_ROWS', 'PAGINA_DB_SUMMARY', 'TOPE_DB'], function(N: string): string
      begin
        Result := CadenaDelFuente('Server/Lsp.Texts.pas', N);
      end);
    var DbPas := FuenteEntero('Server/Mcp.Tools.Db.pas');
    Check(Format('N6 el contrato de limit dice los topes del codigo ([%s]), los que rows y summary pasan a PaginaDe', [string.Join(', ',
      Topes)]), Iguales(Todas(SP_DB_LIMIT, '\d+'), Topes) and DbPas.Contains('PAGINA_DB_ROWS, TOPE_DB)') and
      DbPas.Contains('PAGINA_DB_SUMMARY, TOPE_DB)'), SP_DB_LIMIT);
  finally
    Cierra(Srv);
    SqlMs(Format('IF OBJECT_ID(''dbo.%0:s'') IS NOT NULL DROP TABLE dbo.%0:s;', [TABLA]));
    SqlPg(Format('DROP TABLE IF EXISTS %s;', [TABLA]));
  end;
end;

initialization
  Apunta('db_nombres_129', 'delphi_db 1.29 (nombres: order con espacios, etiquetas de summary, entradas)', TDbNombres129);

end.
