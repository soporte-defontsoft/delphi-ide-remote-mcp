from c1 import prog, uni
CASOS = []
def caso(n, f, en, nuevo, **k):
    CASOS.append(dict(n=n, f=f, en=en, nuevo=nuevo, **k))
def uno(n, u, en, nuevo, cuerpo='  Writeln(Dame);', **k):
    caso(n, {'App/P.dpr': prog("U in 'U.pas'", cuerpo), 'App/U.pas': u}, ('App/U.pas',) + en, nuevo, **k)
uno('operador', uni('U', 'type\n  TPto = record\n    X: Integer;\n    class operator Add(const A, B: TPto): TPto;\n  end;\nfunction Dame: Integer;', 'class operator TPto.Add(const A, B: TPto): TPto;\nbegin\n  Result.X := A.X + B.X;\nend;\nfunction Dame: Integer;\nvar\n  P: TPto;\nbegin\n  P.X := 2;\n  P := P + P;\n  Result := P.X;\nend;\n'), ('class operator Add', 'Add'), 'Suma')
caso('external_dpr', {'App/P.dpr': "program P;\n{$APPTYPE CONSOLE}\nfunction GetCurrentThreadId: Cardinal; stdcall; external 'kernel32.dll';\nbegin\n  Writeln(GetCurrentThreadId > 0);\nend.\n"}, ('App/P.dpr', 'function GetCurrentThreadId', 'GetCurrentThreadId'), 'IdHilo')
uno('external_impl', uni('U', 'function Dame: Boolean;', "function GetCurrentThreadId: Cardinal; stdcall; external 'kernel32.dll';\nfunction Dame: Boolean;\nbegin\n  Result := GetCurrentThreadId > 0;\nend;\n"), ('function GetCurrentThreadId', 'GetCurrentThreadId'), 'IdHilo')
uno('external_name', uni('U', 'function IdHilo: Cardinal; stdcall;\nfunction Dame: Boolean;', "function IdHilo; external 'kernel32.dll' name 'GetCurrentThreadId';\nfunction Dame: Boolean;\nbegin\n  Result := IdHilo > 0;\nend;\n"), ('function IdHilo: Cardinal', 'IdHilo'), 'ElHilo')
# nombres en directivas
uno('if_const', uni('U', 'const\n  Version = 5;\nfunction Dame: Integer;', 'function Dame: Integer;\nbegin\n{$IF Version >= 5}\n  Result := 100;\n{$ELSE}\n  Result := 1;\n{$IFEND}\nend;\n'), ('Version = 5', 'Version'), 'Nivel', ver=1)
caso('if_declared', {'App/P.dpr': prog("UA in 'UA.pas', UB in 'UB.pas'", '  Writeln(Dame);'),
  'App/UA.pas': uni('UA', 'const\n  ConRapido = True;', ''),
  'App/UB.pas': uni('UB', 'function Dame: Integer;', 'function Dame: Integer;\nbegin\n{$IF Declared(ConRapido)}\n  Result := 100;\n{$ELSE}\n  Result := 1;\n{$IFEND}\nend;\n', '', 'UA')}, ('App/UA.pas', 'ConRapido', 'ConRapido'), 'ConLento', ver=1)
caso('if_otra_unidad', {'App/P.dpr': prog("UA in 'UA.pas', UB in 'UB.pas'", '  Writeln(Dame);'),
  'App/UA.pas': uni('UA', 'const\n  NivelApi = 7;', ''),
  'App/UB.pas': uni('UB', 'function Dame: Integer;', 'function Dame: Integer;\nbegin\n{$IF NivelApi > 5}\n  Result := 100;\n{$ELSE}\n  Result := 1;\n{$IFEND}\nend;\n', '', 'UA')}, ('App/UA.pas', 'NivelApi', 'NivelApi'), 'NivelDeApi', ver=1)
uno('externalsym', uni('U', 'const\n  MI_CONST = 5;\n  {$EXTERNALSYM MI_CONST}\nfunction Dame: Integer;', 'function Dame: Integer;\nbegin\n  Result := MI_CONST;\nend;\n'), ('MI_CONST = 5', 'MI_CONST'), 'OTRA', ver=1)
# unidad con puntos
UNP = {'App/P.dpr': prog('Uso', '  Writeln(G);'), 'App/App.Datos.pas': uni('App.Datos', 'function Suma: Integer;', 'function Suma: Integer;\nbegin\n  Result := 4;\nend;\n'),
  'App/Uso.pas': uni('Uso', 'function G: Integer;', 'function G: Integer;\nbegin\n  Result := Suma;\nend;\n', '', 'App.Datos')}
caso('unidad_puntos', UNP, ('App/Uso.pas', 'uses App.Datos', 'Datos'), 'Cosas', ver=1)
caso('unidad_puntos_unit', UNP, ('App/App.Datos.pas', 'unit App.Datos', 'Datos'), 'Cosas', ver=1)
UNS = {'App/P.dpr': prog('UUso2', '  Writeln(G);'), 'App/UCalc.pas': uni('UCalc', 'function Suma: Integer;', 'function Suma: Integer;\nbegin\n  Result := 4;\nend;\n'),
  'App/UUso2.pas': uni('UUso2', 'function G: Integer;', 'function G: Integer;\nbegin\n  Result := Suma;\nend;\n', '', 'UCalc')}
caso('unidad_unit_sin_in', UNS, ('App/UCalc.pas', 'unit UCalc', 'UCalc'), 'UCuentas', ver=1)
# TPair propio en otra unidad que la que itera: la que itera usa las dos
caso('tpair_en_su_unidad', {'App/P.dpr': prog("UPar in 'UPar.pas'", '  Writeln(Cuenta);'),
  'App/UPar.pas': '''unit UPar;

interface

uses System.Generics.Collections;

type
  TNodo = class
    Valor: Integer;
  end;
  TPair = record
    Key, Value: string;
  end;

function Cuenta: string;

implementation

function Cuenta: string;
var
  Mio: TPair;
begin
  Mio.Key := 'a';
  Result := Mio.Key;
  var D := TDictionary<string, Integer>.Create;
  try
    D.Add('b', 1);
    for var P in D do
      Result := Result + P.Key;
  finally
    D.Free;
  end;
end;

end.
'''}, ('App/UPar.pas', 'Key, Value: string', 'Key'), 'Clave', ver=1)
# el campo de una generica de otra unidad por instancia, sin tocayo: se renombra?
caso('generico_solo', {'App/P.dpr': prog("UGen in 'UGen.pas', UU in 'UU.pas'", '  Writeln(Dame);'),
  'App/UGen.pas': uni('UGen', 'type\n  TCaja<T> = class\n    Item: T;\n    function Doble: T;\n  end;', 'function TCaja<T>.Doble: T;\nbegin\n  Result := Item;\nend;\n'),
  'App/UU.pas': uni('UU', 'function Dame: Integer;', 'function Dame: Integer;\nvar\n  C: TCaja<Integer>;\nbegin\n  C := TCaja<Integer>.Create;\n  C.Item := 4;\n  Result := C.Doble + C.Item;\nend;\n', '', 'UGen')},
  ('App/UGen.pas', 'Item: T', 'Item'), 'Dato', ver=1)
# JSON por RTTI
uno('json_campo', uni('U', 'type\n  TCli = class\n  private\n    FNombre: string;\n  public\n    property Nombre: string read FNombre write FNombre;\n  end;\nfunction Dame: string;', "function Dame: string;\nvar\n  C: TCli;\nbegin\n  C := TCli.Create;\n  C.Nombre := 'x';\n  Result := TJson.ObjectToJsonString(C);\nend;\n", '', 'REST.Json'), ('FNombre: string', 'FNombre'), 'FTitulo', ver=1)
