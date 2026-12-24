from c1 import prog, uni
CASOS = []
def caso(n, f, en, nuevo, **k):
    CASOS.append(dict(n=n, f=f, en=en, nuevo=nuevo, **k))
ATR = {'App/P.dpr': prog("System.Rtti, UAtr in 'UAtr.pas', UUsa in 'UUsa.pas'", '  var C := TRttiContext.Create;\n  Writeln(Length(C.GetType(TCosa).GetAttributes));'),
  'App/UAtr.pas': uni('UAtr', 'type\n  TablaAttribute = class(TCustomAttribute)\n  public\n    constructor Create(const S: string);\n  end;', 'constructor TablaAttribute.Create(const S: string);\nbegin\n  inherited Create;\nend;\n'),
  'App/UUsa.pas': uni('UUsa', "type\n  [Tabla('x')]\n  TCosa = class\n  end;", '', 'UAtr')}
caso('atrib_desde_clase', ATR, ('App/UAtr.pas', 'TablaAttribute = class', 'TablaAttribute'), 'EntidadAttribute')
caso('atrib_desde_uso', ATR, ('App/UUsa.pas', "[Tabla('x')", 'Tabla'), 'Entidad', ver=1)
ATR2 = dict(ATR); ATR2['App/UUsa.pas'] = ATR['App/UUsa.pas'].replace("[Tabla('x')]", "[TablaAttribute('x')]")
caso('atrib_nombre_entero', ATR2, ('App/UAtr.pas', 'TablaAttribute = class', 'TablaAttribute'), 'EntidadAttribute')
# --- TPair propio y TPair<K,V> de la RTL (MiembroSegunHover)
caso('generico_tpair', {'App/P.dpr': prog("UPar in 'UPar.pas'", '  Writeln(Suma);'),
  'App/UPar.pas': uni('UPar', 'type\n  TPair = record\n    Key: Integer;\n    Value: Integer;\n  end;\nfunction Suma: Integer;', 'function Suma: Integer;\nvar\n  D: System.Generics.Collections.TDictionary<Integer, Integer>;\n  P: System.Generics.Collections.TPair<Integer, Integer>;\n  M: TPair;\nbegin\n  M.Key := 1;\n  D := System.Generics.Collections.TDictionary<Integer, Integer>.Create;\n  D.Add(2, 3);\n  Result := M.Key;\n  for P in D do\n    Result := Result + P.Key;\n  D.Free;\nend;\n', 'System.Generics.Collections')},
  ('App/UPar.pas', 'Key: Integer;', 'Key'), 'Clave', ver=1)
# --- TLista propia y TLista<T> de otra unidad
GEN = {'App/P.dpr': prog("UGen in 'UGen.pas', ULis in 'ULis.pas'", '  Writeln(Suma);'),
  'App/UGen.pas': uni('UGen', 'type\n  TLista<T> = class\n    Item: T;\n    procedure Pon(const V: T);\n  end;', 'procedure TLista<T>.Pon(const V: T);\nbegin\n  Item := V;\nend;\n'),
  'App/ULis.pas': uni('ULis', 'type\n  TLista = class\n    Item: Integer;\n  end;\nfunction Suma: Integer;', 'function Suma: Integer;\nvar\n  G: TLista<Integer>;\n  L: TLista;\nbegin\n  G := TLista<Integer>.Create;\n  L := TLista.Create;\n  L.Item := 1;\n  G.Pon(5);\n  Result := L.Item + G.Item;\nend;\n', 'UGen')}
caso('generico_lista_propia', GEN, ('App/ULis.pas', 'Item: Integer;', 'Item'), 'Dato', ver=1)
caso('generico_lista_gen', GEN, ('App/UGen.pas', 'Item: T;', 'Item'), 'Dato', ver=1)
# ...y con la generica en una carpeta de busqueda que no nombra la unidad
GEN2 = {'App/P.dpr': prog("ULis in 'ULis.pas'", '  Writeln(Suma);'), 'Lib/UGen.pas': GEN['App/UGen.pas'], 'App/ULis.pas': GEN['App/ULis.pas']}
caso('generico_lista_propia_sp', GEN2, ('App/ULis.pas', 'Item: Integer;', 'Item'), 'Dato', busca=['..\\Lib'], ver=1)
# --- una local a Result
caso('local_a_result', {'App/P.dpr': prog("UR in 'UR.pas'", '  Writeln(F);'),
  'App/UR.pas': uni('UR', 'function F: Integer;', 'function F: Integer;\nvar\n  Res: Integer;\nbegin\n  Res := 5;\n  F := Res;\nend;\n')},
  ('App/UR.pas', 'Res: Integer', 'Res'), 'Result')
caso('param_a_result', {'App/P.dpr': prog("UR in 'UR.pas'", '  Writeln(F(3));'),
  'App/UR.pas': uni('UR', 'function F(N: Integer): Integer;', 'function F(N: Integer): Integer;\nbegin\n  F := N;\nend;\n')},
  ('App/UR.pas', 'function F(N', 'N'), 'Result')
caso('local_a_self', {'App/P.dpr': prog("UR in 'UR.pas'", '  Writeln(TA.Create.F);'),
  'App/UR.pas': uni('UR', 'type\n  TA = class\n    function F: Integer;\n  end;', 'function TA.F: Integer;\nvar\n  Yo: Integer;\nbegin\n  Yo := 5;\n  Result := Yo;\nend;\n')},
  ('App/UR.pas', 'Yo: Integer', 'Yo'), 'Self')
# --- el nombre de una unidad
UNI = {'App/P.dpr': prog("UCalc in 'UCalc.pas', UUso in 'UUso.pas'", '  Writeln(G);'),
  'App/UCalc.pas': uni('UCalc', 'function Suma: Integer;', 'function Suma: Integer;\nbegin\n  Result := 4;\nend;\n'),
  'App/UUso.pas': uni('UUso', 'function G: Integer;', 'function G: Integer;\nbegin\n  Result := UCalc.Suma;\nend;\n', '', 'UCalc')}
caso('unidad_desde_unit', UNI, ('App/UCalc.pas', 'unit UCalc', 'UCalc'), 'UCuentas')
caso('unidad_desde_uses', UNI, ('App/UUso.pas', 'uses UCalc', 'UCalc'), 'UCuentas')
caso('unidad_desde_cualif', UNI, ('App/UUso.pas', 'UCalc.Suma', 'UCalc'), 'UCuentas')
caso('nombre_programa', UNI, ('App/P.dpr', 'program P', 'P'), 'Otro')
# --- IFDEF que descuadra los begin y despues una global de implementation
caso('ifdef_descuadra', {'App/P.dpr': prog("UD in 'UD.pas'", '  Uno;\n  Writeln(Dos);'),
  'App/UD.pas': uni('UD', 'procedure Uno;\nfunction Dos: Integer;', 'procedure Uno;\nbegin\n{$IFDEF WIN32}\n  if ParamCount > 5 then begin\n{$ELSE}\n  if ParamCount > 6 then begin\n{$ENDIF}\n    Writeln(0);\n  end;\nend;\n\nvar\n  Cuenta: Integer = 3;\n\nfunction Dos: Integer;\nbegin\n  Result := Cuenta;\nend;\n\nfunction Tres: Integer;\nbegin\n  Result := Cuenta;\nend;\n\ninitialization\n  Inc(Cuenta);\n')},
  ('App/UD.pas', 'Cuenta: Integer = 3', 'Cuenta'), 'Total', ver=1)
# --- parametros con sobrecargas
SOB = {'App/P.dpr': prog("US in 'US.pas'", "  Writeln(TS.Create.Pon(1), TS.Create.Pon('a'));"),
  'App/US.pas': uni('US', 'type\n  TS = class\n    function Pon(Nivel: Integer): Integer; overload;\n    function Pon(Nivel: string): Integer; overload;\n  end;', 'function TS.Pon(Nivel: Integer): Integer;\nbegin\n  Result := Nivel;\nend;\n\nfunction TS.Pon(Nivel: string): Integer;\nbegin\n  Result := Length(Nivel) * 10;\nend;\n')}
caso('param_sobrecarga1', SOB, ('App/US.pas', 'function Pon(Nivel: Integer)', 'Nivel'), 'Grado', ver=1)
caso('param_sobrecarga2', SOB, ('App/US.pas', 'function TS.Pon(Nivel: string)', 'Nivel'), 'Grado', ver=1)
caso('sobrecarga_una', SOB, ('App/US.pas', 'function Pon(Nivel: Integer)', 'Pon'), 'Mete')
# --- cabecera en varias lineas, partida distinto arriba y abajo
CAB = {'App/P.dpr': prog("UH in 'UH.pas'", '  Writeln(TS.Create.Pon(1, 2, 3));'),
  'App/UH.pas': uni('UH', 'type\n  TS = class\n    function Pon(A: Integer;\n      B,\n      Nivel: Integer): Integer;\n  end;', 'function TS.Pon(A: Integer; B,\n  Nivel: Integer): Integer;\nbegin\n  Result := A + B * 10 + Nivel * 100;\nend;\n')}
caso('cabecera_partida', CAB, ('App/UH.pas', '      Nivel: Integer', 'Nivel'), 'Grado', ver=1)
caso('cabecera_partida_impl', CAB, ('App/UH.pas', 'function TS.Pon(A', 'B'), 'Medio', ver=1)
