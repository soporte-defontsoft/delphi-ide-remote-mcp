unit Bat.ConexionViva141;

{ 1.41: un form con una conexion abierta en diseno (Connected = True) o un conjunto de datos abierto (Active = True).

  El segundo lector de la 1.41 (1-ene-2027): el ayudante del disenador corre sin red desde la 1.24, la conexion no se abria
  nunca, la VCL y FireDAC se tragan ese fallo en diseno, y el escritor ya no da la linea. Quien tocaba otra cosa de ese
  componente (mover su icono) se la quitaba al form, con "the form loads the same with or without them: nothing to undo"; el
  programa dejaba de conectar sin que nada lo dijera. Y cada orden del disenador sobre ese form intentaba conectar hasta
  agotar el plazo: 50 segundos. Ya no lo intenta, y lo que dice el fichero se queda.

      K1 mover una TFDConnection, un TFDQuery y una TADOConnection: Connected y Active, donde estaban
      K2 ...sin esperar a ninguna base: las tres ordenes en menos de 20 s
      K3 quitarla a proposito (Connected=False, Active=False) la quita; K4 y ponerla la pone, tambien en un lote y al insertar
      K5 tocar otro componente, o el form, no las toca
      K6 control: un TClientDataSet con sus datos dentro del form se sigue abriendo: Active = True lo escribe el escritor
      K7 flatten de un form heredado: la conexion abierta del ancestro, en el aplanado
      K8 en FMX, K1
      K9 control: un TClientDataSet CERRADO con un agregado activo (Active = True dentro de un item): cerrado sigue
      K10 control: Active=True de uno que no se puede abrir por otra causa (sin datos ni consulta): no se escribe
      K11 un modulo con 100 consultas cerradas: un set no tarda por ellas
      K12 un TADOQuery con su propia ConnectionString, abierto: se queda, y sin esperar
          (de la tercera lectura; K9 a K11, rojas contra la r4)
      K13 connected y active en minusculas, como los admite Pascal: cierran, abren una sola vez con su nombre, y se quedan
          (de la cuarta; roja contra la r5)

  Rojo contra la 1.40.0: K1, K2, K4, K7, K8 y K12 (despacio: cada orden agota su plazo).

  De tests\python\test_conexion_viva_141.py. }

interface

implementation

uses
  System.SysUtils, System.JSON, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba;

type
  TConexionViva141 = class(TPrueba)
  strict private
    FForm: string;
    function Disena(const AOrden: string; const AMas: array of const): string;
    function Suyo(const ANombre: string): string;
    function Abierta(ACual: Integer): Boolean;
  protected
    function SitioDelExe: string; override;
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

const
  TRES: array [0 .. 2, 0 .. 2] of string = (('Con', 'TFDConnection', 'Connected'), ('Consulta', 'TFDQuery', 'Active'),
    ('Ado', 'TADOConnection', 'Connected'));

function TConexionViva141.SitioDelExe: string;
begin
  Result := 'srv';
end;

function TConexionViva141.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TConexionViva141.Disena(const AOrden: string; const AMas: array of const): string;
begin
  var A := Obj(['command', AOrden, 'path', FForm]);
  Anade(A, AMas);
  Result := Llama('delphi_designer', A, 300);
end;

{ El bloque de un componente del form, tal cual; '' si no esta. }
function TConexionViva141.Suyo(const ANombre: string): string;
begin
  Result := TRegEx.Match(Crudo(FForm), '(?ms)^( *)object ' + ANombre + ': .*?^\1end\r?$').Value;
end;

{ Si esa de las TRES lleva en el form su linea de abierta. }
function TConexionViva141.Abierta(ACual: Integer): Boolean;
begin
  Result := Suyo(TRES[ACual, 0]).Contains('    ' + TRES[ACual, 2] + ' = True');
end;

{ El form con la conexion, la consulta y la de ADO abiertas, contra un servidor que no existe. }
function ConEllas(const ATexto: string): string;
begin
  Result := ATexto.Replace('  object Con: TFDConnection'#13#10, '  object Con: TFDConnection'#13#10'    Params.Strings = ('#13#10 +
    '      ''DriverID=MSSQL'''#13#10'      ''Server=nohay.invalid'')'#13#10'    Connected = True'#13#10);
  Result := Result.Replace('  object Consulta: TFDQuery'#13#10, '  object Consulta: TFDQuery'#13#10'    Active = True'#13#10);
  Result := Result.Replace('  object Ado: TADOConnection'#13#10, '  object Ado: TADOConnection'#13#10'    Connected = True'#13#10 +
    '    ConnectionString = ''Provider=MSOLEDBSQL;Data Source=nohay.invalid'''#13#10);
end;

procedure TConexionViva141.Mide;
begin
  Arranca([], 300);
  for var Marco in ['vcl', 'fmx'] do
  begin
    var Tabla := EsperaTabla(Srv, Marco);
    Check(Format('fixture: tabla del disenador %s lista', [Marco]), TablaLista(Tabla), Copy(Tabla, 1, 200));
  end;
  var Dir := Jaula + '\app';
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'App', 'dir', Dir]);
  FForm := Dir + '\UMain.dfm';
  var R := Disena('insert', ['items', Lista([Obj(['classname', 'TFDConnection', 'component', 'Con']),
    Obj(['classname', 'TFDQuery', 'component', 'Consulta']), Obj(['classname', 'TADOConnection', 'component', 'Ado']),
    Obj(['classname', 'TTimer', 'component', 'Reloj']), Obj(['classname', 'TClientDataSet', 'component', 'Cds'])])]);
  Disena('set', ['component', 'Consulta', 'prop', 'Connection', 'value', 'Con']);
  var Cerradas := Crudo(FForm);
  var Vivas := ConEllas(Cerradas);
  EscribeCrudo(FForm, Vivas);
  Check('fixture: las tres, abiertas en el fichero', Abierta(0) and Abierta(1) and Abierta(2), Copy(R, 1, 300));

  var T := Segundos;
  for var I := 0 to High(TRES) do
  begin
    R := Disena('set', ['component', TRES[I, 0], 'prop', 'Left', 'value', '99']);
    Check(Format('K1 mover %s: su %s = True, donde estaba. ROJO contra 1.40.0', [TRES[I, 0], TRES[I, 2]]), Abierta(I) and
      Suyo(TRES[I, 0]).Contains('Left = 99') and not R.Contains('"loadRemoved"'), Copy(R, 1, 400));
  end;
  T := Segundos - T;
  Check(Format('K2 ...las tres sin esperar a ninguna base (%.1f s). ROJO contra 1.40.0', [T]), T < 20);
  Check('K1 ...y cada una en su orden: detras de los Params y delante de Left',
    TRegEx.IsMatch(Suyo('Con'), 'nohay\.invalid''\)\s+Connected = True\s+Left = 99'), Suyo('Con'));
  for var I := 0 to 1 do
  begin
    R := Disena('set', ['component', TRES[I, 0], 'prop', TRES[I, 2], 'value', 'False']);
    Check(Format('K3 %s.%s = False a proposito: la linea se va', [TRES[I, 0], TRES[I, 2]]), (Suyo(TRES[I, 0]) <> '') and
      not Suyo(TRES[I, 0]).Contains(TRES[I, 2] + ' ='), Copy(R, 1, 400));
  end;

  EscribeCrudo(FForm, Cerradas);
  R := Disena('set', ['component', 'Con', 'prop', 'Connected', 'value', 'True']);
  Check('K4 Con.Connected = True: escrita. ROJO contra 1.40.0', Abierta(0), Copy(R, 1, 400));
  R := Disena('set', ['items', Lista([Obj(['component', 'Con', 'props', 'Connected=True;LoginPrompt=False']),
    Obj(['component', 'Consulta', 'prop', 'Active', 'value', 'True'])])]);
  Check('K4 ...y en un lote, las dos', Abierta(0) and Abierta(1) and Suyo('Con').Contains('LoginPrompt = False'), Copy(R, 1, 400));
  R := Disena('insert', ['classname', 'TFDConnection', 'component', 'Otra', 'props', 'Connected=True']);
  Check('K4 ...y al insertarla', Suyo('Otra').Contains('Connected = True'), Copy(R, 1, 400));

  EscribeCrudo(FForm, Vivas);
  var Bloques := Suyo('Con') + Suyo('Consulta') + Suyo('Ado');
  R := Disena('set', ['component', 'Reloj', 'prop', 'Interval', 'value', '50']) +
    Disena('set', ['component', 'FormMain', 'prop', 'Width', 'value', '800']);
  Check('K5 tocar otro componente, o el form, no las toca', (Bloques = Suyo('Con') + Suyo('Consulta') + Suyo('Ado')) and
    Crudo(FForm).Contains('Interval = 50'), Copy(R, 1, 400));

  Disena('set', ['component', 'Cds', 'prop', 'FieldDefs', 'value', '< item Name = ''Num'' DataType = ftInteger end >']);
  EscribeCrudo(FForm, Crudo(FForm).Replace('  object Cds: TClientDataSet'#13#10, '  object Cds: TClientDataSet'#13#10'    Active = True'#13#10));
  R := Disena('set', ['component', 'Cds', 'prop', 'Tag', 'value', '4']);
  Check('K6 control: un TClientDataSet abierto lo sigue estando', Suyo('Cds').Contains('Active = True') and Suyo('Cds').Contains('Tag = 4'),
    Copy(R, 1, 400));

  EscribeCrudo(FForm, Cerradas.Replace('  object Cds: TClientDataSet'#13#10'    Aggregates = <>', '  object Cds: TClientDataSet'#13#10 +
    '    Aggregates = <'#13#10'      item'#13#10'        Active = True'#13#10'        AggregateName = ''Suma'''#13#10 +
    '        Visible = False'#13#10'      end>'));
  R := Disena('set', ['component', 'Cds', 'prop', 'Left', 'value', '99']);
  Check('K9 control: un TClientDataSet cerrado con un agregado activo sigue cerrado', Suyo('Cds').Contains('Left = 99') and
    Suyo('Cds').Contains('        Active = True') and not Suyo('Cds').Contains(#13#10'    Active = True'), Suyo('Cds') + Copy(R, 1, 300));
  for var N in ['Cds', 'Consulta'] do
  begin
    EscribeCrudo(FForm, Cerradas.Replace('    Connection = Con'#13#10, ''));
    R := Disena('set', ['component', N, 'prop', 'Active', 'value', 'True']);
    Check(Format('K10 control: %s.Active = True, y no hay que abrir: no se escribe', [N]), (Suyo(N) <> '') and not Suyo(N).Contains('Active = '),
      Copy(R, 1, 400));
  end;
  var Campos := '';
  for var K := 0 to 89 do
    Campos := Campos + (if K > 0 then #13#10'      ' else '') + Format('''select campo%d from tabla''', [K]);
  var Muchas := '';
  for var I := 0 to 99 do
    Muchas := Muchas + Format('  object Q%d: TFDQuery'#13#10'    Connection = Con'#13#10'    SQL.Strings = ('#13#10'      %s)'#13#10 +
      '    Left = %d'#13#10'    Top = 300'#13#10'  end'#13#10, [I, Campos, I * 4]);
  EscribeCrudo(FForm, Cerradas.Substring(0, Cerradas.LastIndexOf('end')) + Muchas + 'end'#13#10);
  Disena('set', ['component', 'Reloj', 'prop', 'Interval', 'value', '60']);
  T := Segundos;
  R := Disena('set', ['component', 'Reloj', 'prop', 'Interval', 'value', '70']);
  T := Segundos - T;
  Check(Format('K11 con 100 consultas cerradas (%d lineas), un set: %.1f s', [Length(Lineas(Crudo(FForm))), T]),
    Crudo(FForm).Contains('Interval = 70') and (T < 6), Copy(R, 1, 300));
  for var I := 0 to 1 do
  begin
    var Prop := TRES[I, 2];
    EscribeCrudo(FForm, Vivas);
    R := Disena('set', ['component', TRES[I, 0], 'prop', LowerCase(Prop), 'value', 'False']);
    var Cierra := not TRegEx.IsMatch(Suyo(TRES[I, 0]), '(?im)^    ' + Prop + ' =');
    EscribeCrudo(FForm, Cerradas.Replace('  object Con: TFDConnection'#13#10, '  object Con: TFDConnection'#13#10'    Params.Strings = ('#13#10 +
      '      ''DriverID=MSSQL'')'#13#10));
    Disena('set', ['component', TRES[I, 0], 'prop', LowerCase(Prop), 'value', 'True']);
    Disena('set', ['component', TRES[I, 0], 'prop', 'Left', 'value', '99']);
    Check(Format('K13 %s.%s en minusculas: False la quita, y True la pone una vez, con su nombre, y se queda', [TRES[I, 0], Prop]), Cierra and
      Abierta(I) and (TRegEx.Matches(Suyo(TRES[I, 0]), '(?im)^    ' + Prop + ' =').Count = 1) and Suyo(TRES[I, 0]).Contains('Left = 99'),
      Copy(R, 1, 300) + Suyo(TRES[I, 0]));
  end;
  EscribeCrudo(FForm, Cerradas);
  Disena('insert', ['classname', 'TADOQuery', 'component', 'Suelta']);
  EscribeCrudo(FForm, Crudo(FForm).Replace('  object Suelta: TADOQuery'#13#10, '  object Suelta: TADOQuery'#13#10'    Active = True'#13#10 +
    '    ConnectionString = ''Provider=SQLOLEDB.1;Data Source=10.255.255.1'''#13#10).Replace('    Parameters = <>',
    '    Parameters = <>'#13#10'    SQL.Strings = ('#13#10'      ''select 1'')'));
  T := Segundos;
  R := Disena('set', ['component', 'Suelta', 'prop', 'Left', 'value', '99']);
  T := Segundos - T;
  Check(Format('K12 un TADOQuery con su propia conexion, abierto: se queda, y sin esperar (%.1f s). ROJO contra 1.40.0', [T]),
    Suyo('Suelta').Contains('    Active = True') and Suyo('Suelta').Contains('Left = 99') and (T < 10), Suyo('Suelta') + Copy(R, 1, 300));

  // K7: la conexion la pone el ancestro
  EscribeCrudo(FForm, Vivas);
  Llama('delphi_create', ['kind', 'form-vcl', 'name', 'UHija', 'project', Dir + '\App.dproj', 'ancestor', 'TFormMain']);
  FForm := Dir + '\UHija.dfm';
  R := Disena('flatten', []);
  Check('K7 flatten de un form heredado: las del ancestro, abiertas. ROJO contra 1.40.0', Abierta(0) and Abierta(1) and Abierta(2),
    Copy(R, 1, 400));

  Dir := Jaula + '\fmx';
  Llama('delphi_create', ['kind', 'project-fmx', 'name', 'App', 'dir', Dir]);
  FForm := Dir + '\UMain.fmx';
  Disena('insert', ['items', Lista([Obj(['classname', 'TFDConnection', 'component', 'Con']),
    Obj(['classname', 'TFDQuery', 'component', 'Consulta'])])]);
  Disena('set', ['component', 'Consulta', 'prop', 'Connection', 'value', 'Con']);
  EscribeCrudo(FForm, ConEllas(Crudo(FForm)));
  for var I := 0 to 1 do
  begin
    R := Disena('set', ['component', TRES[I, 0], 'prop', 'Left', 'value', '99']);
    Check(Format('K8 en FMX, mover %s: su %s = True, donde estaba. ROJO contra 1.40.0', [TRES[I, 0], TRES[I, 2]]), Abierta(I) and
      Suyo(TRES[I, 0]).Contains('Left = 99'), Copy(R, 1, 400));
  end;
end;

initialization
  Apunta('conexion_viva_141', 'conexion viva 1.41', TConexionViva141);

end.
