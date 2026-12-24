from c1 import prog, uni
CASOS = []
def caso(n, f, en, nuevo, **k):
    CASOS.append(dict(n=n, f=f, en=en, nuevo=nuevo, **k))
def uno(n, u, en, nuevo, cuerpo='  Writeln(Dame);', **k):
    caso(n, {'App/P.dpr': prog("U in 'U.pas'", cuerpo), 'App/U.pas': u}, ('App/U.pas',) + en, nuevo, **k)
# manejadores
ONE = uni('U', 'function Dame: string;', '''type
  EA = class(Exception);
function Dame: string;
begin
  Result := '';
  try
    raise EA.Create('uno');
  except
    on E: EArgumentException do Result := E.Message + 'x';
    on E: EA do
    begin
      try
        raise Exception.Create('dos');
      except
        on E: Exception do Result := Result + E.Message;
      end;
      Result := Result + E.Message;
    end;
    on E: Exception do Result := E.ClassName;
  end;
end;
''', '', 'System.SysUtils')
uno('on_e_segundo', ONE, ('on E: EA do', 'E'), 'Fallo', ver=1)
ONE2 = ONE.replace("on E: Exception do Result := Result + E.Message", "on X: Exception do Result := Result + X.Message + E.Message").replace("    on E: EArgumentException do Result := E.Message + 'x';\n", '').replace("    on E: Exception do Result := E.ClassName;\n", '')
uno('on_e_unico', ONE2, ('on E: EA do', 'E'), 'Fallo', ver=1)
uno('on_e_tapa_campo', uni('U', 'type\n  TA = class\n    E: Integer;\n    function Dame: Integer;\n  end;\nfunction Dame: Integer;', '''function TA.Dame: Integer;
begin
  E := 4;
  try
    raise Exception.Create('dos');
  except
    on E: Exception do Result := Length(E.Message);
  end;
  Result := Result + E;
end;
function Dame: Integer;
begin
  Result := TA.Create.Dame;
end;
''', '', 'System.SysUtils'), ('E: Integer;', 'E'), 'Error1', ver=1)
# for var con el mismo nombre
uno('for_var_dos', uni('U', 'function Dame: Integer;', '''function Dame: Integer;
begin
  Result := 0;
  for var I := 1 to 3 do
    Inc(Result, I);
  for var I := 1 to 4 do
    Inc(Result, I * 10);
  for var X in [1, 2] do
    Inc(Result, X);
end;
'''), ('for var I := 1 to 4', 'I'), 'Indice', ver=1)
uno('for_var_uno', uni('U', 'function Dame: Integer;', '''var
  I: Integer = 100;
function Dame: Integer;
begin
  Result := 0;
  for var I := 1 to 3 do
    Inc(Result, I);
  Inc(Result, I);
end;
'''), ('I: Integer = 100', 'I'), 'Indice', ver=1)
# tipos array, propiedades, punteros, procedimientos, class of
TIP = {'App/P.dpr': prog("UT in 'UT.pas', UU in 'UU.pas'", '  Writeln(Dame);'),
 'App/UT.pas': uni('UT', '''type
  TFila = array[0..2] of Integer;
  PNodo = ^TNodo;
  TNodo = record
    Sig: PNodo;
    case Clase: Integer of
      0: (Entero: Integer);
      1: (Bytes: array[0..3] of Byte; Largo: Word);
  end;
  TFn = reference to function(const Nivel: Integer): Integer;
  TGato = class;
  TGatoClass = class of TGato;
  TGato = class
  private class var
    FCuenta: Integer;
  public
    class function Nuevo: TGato;
    class property Cuenta: Integer read FCuenta write FCuenta;
    property Filas[Ind: Integer]: Integer read DameFila; default;
  strict private
    function DameFila(Ind: Integer): Integer;
  end;'''.replace("    property Filas[Ind: Integer]: Integer read DameFila; default;\n  strict private\n    function DameFila(Ind: Integer): Integer;\n", "    function DameFila(Ind: Integer): Integer;\n    property Filas[Ind: Integer]: Integer read DameFila; default;\n"), '''class function TGato.Nuevo: TGato;
begin
  Inc(FCuenta);
  Result := Create;
end;
function TGato.DameFila(Ind: Integer): Integer;
begin
  Result := Ind * 2;
end;
'''),
 'App/UU.pas': uni('UU', 'function Dame: Integer;', '''function Dame: Integer;
var
  F: TFila;
  N: TNodo;
  P: PNodo;
  G: TGato;
  C: TGatoClass;
  Fn: TFn;
begin
  F[1] := 5;
  C := TGato;
  G := C.Nuevo;
  N.Entero := 258;
  P := @N;
  Fn := function(const Nivel: Integer): Integer
    begin
      Result := Nivel + 1;
    end;
  Result := F[1] + P^.Bytes[1] + TGato.Cuenta * 100 + G.Filas[4] + G[3] + Fn(7);
end;
''', '', 'UT')}
for n, ag, i, nu in (('t_array', 'TFila = array', 'TFila', 'TRenglon'), ('t_puntero', 'PNodo = ^', 'PNodo', 'PEslabon'), ('t_nodo', 'TNodo = record', 'TNodo', 'TEslabon'),
   ('t_variante', '(Entero: Integer)', 'Entero', 'Numero'), ('t_variante_bytes', '(Bytes: array', 'Bytes', 'Octetos'), ('t_forward', 'TGato = class;', 'TGato', 'TPerro'),
   ('t_gato', 'TGato = class\n'.strip(), 'TGato', 'TPerro'), ('t_classprop', 'class property Cuenta', 'Cuenta', 'Total'), ('t_defaultprop', 'property Filas', 'Filas', 'Renglones'),
   ('t_getter', 'function DameFila', 'DameFila', 'GetFila'), ('t_tipofn', 'TFn = reference', 'TFn', 'TFuncion')):
    caso(n, TIP, ('App/UT.pas', ag, i), nu)
# clausula de resolucion
RES = uni('U', '''type
  IFoo = interface
    procedure Pinta;
  end;
  TImpl = class(TInterfacedObject, IFoo)
    procedure Dibuja;
    procedure IFoo.Pinta = Dibuja;
  end;
function Dame: Integer;''', '''procedure TImpl.Dibuja;
begin
  Write(1);
end;
function Dame: Integer;
var F: IFoo;
begin
  F := TImpl.Create;
  F.Pinta;
  Result := 2;
end;
''')
uno('resolucion_itf', RES, ('    procedure Pinta;', 'Pinta'), 'Muestra', ver=1)
uno('resolucion_cls', RES, ('    procedure Dibuja;', 'Dibuja'), 'Muestra', ver=1)
# la familia por caminos raros, en carpetas de busqueda que no nombran la unidad de la base
def fam(n, medio, hija="  THija = class(TMed)\n    procedure Pinta; override;\n  end;", base='  TBase = class\n    procedure Pinta; virtual;\n  end;', **k):
    caso(n, {'App/P.dpr': prog("UB in 'UB.pas', UMed, UHija", '  TBase.Create.Pinta;\n  THija.Create.Pinta;'.replace('TBase.', k.pop('llama', 'TBase') + '.')),
     'App/UB.pas': uni('UB', 'type\n' + base, k.pop('impl', 'procedure TBase.Pinta;\nbegin\n  Write(1);\nend;\n')),
     'Lib/UMed.pas': uni('UMed', 'type\n' + medio, '', 'UB'),
     'Lib/UHija.pas': uni('UHija', 'type\n' + hija, 'procedure THija.Pinta;\nbegin\n  Write(2);\nend;\n', 'UMed')},
     ('App/UB.pas', 'procedure Pinta', 'Pinta'), 'Dibuja', busca=['..\\Lib', '.'], ver=1)
fam('fam_normal', '  TMed = class(TBase)\n  end;')
fam('fam_partida', '  TMed = class\n    (TBase)\n  end;')
fam('fam_alias', '  TOtraBase = TBase;\n  TMed = class(TOtraBase)\n  end;')
fam('fam_generica', '  TMed = class(TBase<Integer>)\n  end;', base='  TBase<T> = class\n    procedure Pinta; virtual;\n  end;', impl='procedure TBase<T>.Pinta;\nbegin\n  Write(1);\nend;\n', llama='TBase<string>')
fam('fam_anidada', '  TCaja = class\n  public type\n    TDentro = class(TBase)\n    end;\n  end;\n  TMed = class(TCaja.TDentro)\n  end;')
fam('fam_med_generica', '  TMed<T> = class(TBase)\n  end;', hija='  THija = class(TMed<Integer>)\n    procedure Pinta; override;\n  end;')
# cadena de varias lineas
uno('cadena_multilinea', uni('U', 'function Dame: Integer;', """var
  Valor: Integer = 3;
function Dame: Integer;
const
  T = '''
    esto dice Valor := 'x'
    y Valor otra vez
    ''';
begin
  Result := Valor + Length(T);
end;
"""), ('Valor: Integer', 'Valor'), 'Importe', ver=1)
