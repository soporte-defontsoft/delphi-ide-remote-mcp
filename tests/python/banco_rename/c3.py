from c1 import prog, uni
from c2 import CAB, UNI
CASOS = []
def caso(n, f, en, nuevo, **k):
    CASOS.append(dict(n=n, f=f, en=en, nuevo=nuevo, **k))
caso('param_a_result', {'App/P.dpr': prog("UR in 'UR.pas'", '  Writeln(F(3));'),
  'App/UR.pas': uni('UR', 'function F(N: Integer): Integer;', 'function F(N: Integer): Integer;\nbegin\n  F := N;\nend;\n')},
  ('App/UR.pas', 'function F(N', 'N'), 'Result')
caso('cabecera_partida_impl', CAB, ('App/UH.pas', 'function TS.Pon(A', 'B'), 'Medio', ver=1)
UNI2 = dict(UNI); UNI2['App/P.dpr'] = prog('UUso', '  Writeln(G);')
caso('unidad_sin_in_uses', UNI2, ('App/UUso.pas', 'uses UCalc', 'UCalc'), 'UCuentas', ver=1)
caso('unidad_sin_in_cualif', UNI2, ('App/UUso.pas', 'UCalc.Suma', 'UCalc'), 'UCuentas', ver=1)
caso('nombre_programa', {'App/P.dpr': 'program P;\n{$APPTYPE CONSOLE}\nvar P2: Integer;\nbegin\n  P.P2 := 3;\n  Writeln(P.P2);\nend.\n'}, ('App/P.dpr', 'P.P2 := 3', 'P'), 'Otro', ver=1)
ITF = {'App/P.dpr': prog("UFoo in 'UFoo.pas', UImpl", '  var F: IFoo := TImpl.Create;\n  F.Pinta;'),
  'App/UFoo.pas': uni('UFoo', 'type\n  IFoo = interface\n    procedure Pinta;\n  end;', ''),
  'Lib/UBase.pas': uni('UBase', 'type\n  TBase = class(TInterfacedObject)\n    procedure Pinta;\n  end;', 'procedure TBase.Pinta;\nbegin\n  Writeln(1);\nend;\n'),
  'Lib/UImpl.pas': uni('UImpl', 'type\n  TImpl = class(TBase, IFoo)\n  end;', '', 'UFoo, UBase')}
caso('itf_base_desde_uso', ITF, ('App/P.dpr', 'F.Pinta', 'Pinta'), 'Dibuja', busca=['..\\Lib', '.'], ver=1)
# clase que implementa una interfaz de otro sitio y nadie la llama por la interfaz desde el .dpr
ITF3 = {'App/P.dpr': prog("UImpl in 'UImpl.pas', URegistro", '  Corre(TImpl.Create);'),
  'App/UImpl.pas': uni('UImpl', 'type\n  TImpl = class(TInterfacedObject, IFoo)\n    procedure Pinta;\n  end;', 'procedure TImpl.Pinta;\nbegin\n  Writeln(1);\nend;\n', 'UFoo'),
  'Lib/UFoo.pas': uni('UFoo', 'type\n  IFoo = interface\n    procedure Pinta;\n  end;', ''),
  'Lib/URegistro.pas': uni('URegistro', 'procedure Corre(const F: IFoo);', 'procedure Corre(const F: IFoo);\nbegin\n  F.Pinta;\nend;\n', 'UFoo')}
caso('itf_sp_nadie', ITF3, ('App/UImpl.pas', 'procedure Pinta', 'Pinta'), 'Dibuja', busca=['..\\Lib'], ver=1)
# interfaz implementada por una clase de OTRO proyecto, allroots
ITA = {'App/P.dpr': prog("UFoo in '..\\Comun\\UFoo.pas'", '  var F: IFoo := nil;\n  if F <> nil then F.Pinta;\n  Writeln(1);'),
  'Dos/P2.dpr': prog("UFoo in '..\\Comun\\UFoo.pas', UImpl in 'UImpl.pas'", '  var F: IFoo := TImpl.Create;\n  F.Pinta;').replace('program P;', 'program P2;'),
  'Dos/UImpl.pas': ITF3['App/UImpl.pas'], 'Comun/UFoo.pas': ITF3['Lib/UFoo.pas']}
caso('itf_allroots', ITA, ('App/P.dpr', 'F.Pinta', 'Pinta'), 'Dibuja', progs=[('App/P.dpr', []), ('Dos/P2.dpr', [])], allroots=True, ver=1)
# propiedad vuelta a publicar en una hija
PR = {'App/P.dpr': prog("UB1 in 'UB1.pas', UH1", '  var H := THija.Create;\n  H.Pon;\n  Writeln(H.Valor);'),
  'App/UB1.pas': uni('UB1', 'type\n  TBase = class\n  private\n    FValor: Integer;\n  protected\n    property Valor: Integer read FValor write FValor;\n  end;', ''),
  'Lib/UMed.pas': uni('UMed', 'type\n  TMed = class(TBase)\n  end;', '', 'UB1'),
  'Lib/UH1.pas': uni('UH1', 'type\n  THija = class(TMed)\n    procedure Pon;\n  published\n    property Valor;\n  end;', 'procedure THija.Pon;\nbegin\n  Valor := 9;\nend;\n', 'UMed')}
caso('prop_republicada', PR, ('App/UB1.pas', 'property Valor', 'Valor'), 'Importe', busca=['..\\Lib', '.'], ver=1)
PR2 = dict(PR); PR2['App/UB1.pas'] = PR['App/UB1.pas'].replace("  end;", "    procedure Cero;\n  end;").replace('implementation\n\n', 'implementation\n\nprocedure TBase.Cero;\nbegin\n  Valor := 0;\nend;\n')
PR2['App/P.dpr'] = prog("UB1 in 'UB1.pas', UH1", '  var H := THija.Create;\n  H.Pon;\n  Writeln(H.Dame);')
PR2['Lib/UH1.pas'] = uni('UH1', 'type\n  THija = class(TMed)\n    procedure Pon;\n    function Dame: Integer;\n  published\n    property Valor;\n  end;', 'procedure THija.Pon;\nbegin\n  Valor := 9;\nend;\nfunction THija.Dame: Integer;\nbegin\n  Result := Valor;\nend;\n', 'UMed')
caso('prop_republicada_sp', PR2, ('App/UB1.pas', 'property Valor', 'Valor'), 'Importe', busca=['..\\Lib', '.'], ver=1)
# for-in
caso('forin', {'App/P.dpr': prog("UE in 'UE.pas'", '  for var X in TCol.Create do Write(X);'),
  'App/UE.pas': uni('UE', 'type\n  TEnu = class\n    N: Integer;\n    function MoveNext: Boolean;\n    function Dame: Integer;\n    property Current: Integer read Dame;\n  end;\n  TCol = class\n    function GetEnumerator: TEnu;\n  end;', 'function TEnu.MoveNext: Boolean;\nbegin\n  Inc(N);\n  Result := N < 4;\nend;\nfunction TEnu.Dame: Integer;\nbegin\n  Result := N;\nend;\nfunction TCol.GetEnumerator: TEnu;\nbegin\n  Result := TEnu.Create;\nend;\n')},
  ('App/UE.pas', 'property Current', 'Current'), 'Actual')
# DLL
caso('exports', {'App/P.dpr': 'library P;\nuses UD in \'UD.pas\';\nexports Suma;\nbegin\nend.\n', 'App/UD.pas': uni('UD', 'function Suma(A, B: Integer): Integer; stdcall;', 'function Suma(A, B: Integer): Integer; stdcall;\nbegin\n  Result := A + B;\nend;\n')},
  ('App/UD.pas', 'function Suma', 'Suma'), 'Total', ver=1)
# with
caso('with_captura', {'App/P.dpr': prog("UT in 'UT.pas', UW in 'UW.pas'", '  Writeln(Prueba);'),
  'App/UT.pas': uni('UT', 'type\n  TCaja = record\n    Total: Integer;\n  end;\nvar\n  Caja: TCaja;', ''),
  'App/UW.pas': uni('UW', 'function Prueba: Integer;', 'function Prueba: Integer;\nvar\n  Suma: Integer;\nbegin\n  Suma := 3;\n  with Caja do\n    Suma := Suma + 1;\n  Result := Suma;\nend;\n', '', 'UT')},
  ('App/UW.pas', 'Suma: Integer', 'Suma'), 'Total')
# helper
caso('helper_tapa', {'App/P.dpr': prog("UT in 'UT.pas', UHe in 'UHe.pas', UW in 'UW.pas'", '  Writeln(Prueba);'),
  'App/UT.pas': uni('UT', 'type\n  TCaja = class\n    function Suma: Integer;\n  end;', 'function TCaja.Suma: Integer;\nbegin\n  Result := 3;\nend;\n'),
  'App/UHe.pas': uni('UHe', 'type\n  TCajaHelper = class helper for TCaja\n    function Total: Integer;\n  end;', 'function TCajaHelper.Total: Integer;\nbegin\n  Result := 700;\nend;\n', 'UT'),
  'App/UW.pas': uni('UW', 'function Prueba: Integer;', 'function Prueba: Integer;\nbegin\n  Result := TCaja.Create.Suma;\nend;\n', '', 'UT, UHe')},
  ('App/UT.pas', 'function Suma', 'Suma'), 'Total')
# una hija declara el nombre nuevo como metodo virtual/override de otro
caso('miembro_choca_hija', {'App/P.dpr': prog("UB in 'UB.pas', UH in 'UH.pas'", '  Writeln(THija.Create.Total(2));'),
  'App/UB.pas': uni('UB', 'type\n  TBase = class\n    function Suma: Integer; virtual;\n  end;', 'function TBase.Suma: Integer;\nbegin\n  Result := 3;\nend;\n'),
  'App/UH.pas': uni('UH', 'type\n  TMed = class(TBase)\n    function Total(A: Integer): Integer;\n  end;\n  THija = class(TMed)\n  end;', 'function TMed.Total(A: Integer): Integer;\nbegin\n  Result := A;\nend;\n', 'UB')},
  ('App/UB.pas', 'function Suma', 'Suma'), 'Total')
# .inc compartido
INC = {'App/P.dpr': prog("U1 in 'U1.pas', U2 in 'U2.pas'", '  Suma1;\n  Suma2; Suma2;\n  Writeln(Dame1, Dame2);'),
  'App/comun.inc': 'begin\n  Inc(Cuenta);\nend;\n'}
for k in '12':
    INC['App/U%s.pas' % k] = uni('U' + k, 'procedure Suma%s;\nfunction Dame%s: Integer;' % (k, k), 'var\n  Cuenta: Integer;\nprocedure Suma%s;\n{$I comun.inc}\nfunction Dame%s: Integer;\nbegin\n  Result := Cuenta;\nend;\n' % (k, k))
caso('inc_compartido', INC, ('App/U1.pas', 'Cuenta: Integer', 'Cuenta'), 'Total', ver=1)
# IFDEF
caso('ifdef_mitad', {'App/P.dpr': prog("UI in 'UI.pas'", '  Writeln(Dame);'),
  'App/UI.pas': uni('UI', 'function Dame: Integer;', 'var\n  Cuenta: Integer = 3;\nfunction Dame: Integer;\nbegin\n{$IFDEF NUNCA}\n  Result := Cuenta * 2;\n{$ELSE}\n  Result := Cuenta;\n{$ENDIF}\nend;\n')},
  ('App/UI.pas', 'Cuenta: Integer', 'Cuenta'), 'Total', ver=1)
caso('ifdef_dos_decl', {'App/P.dpr': prog("UI in 'UI.pas'", '  Writeln(Dame);'),
  'App/UI.pas': uni('UI', 'function Dame: Integer;', 'type\n  TCaja = record\n{$IFDEF NUNCA}\n    Cuenta: Int64;\n{$ELSE}\n    Cuenta: Integer;\n{$ENDIF}\n  end;\nfunction Dame: Integer;\nvar\n  C: TCaja;\nbegin\n  C.Cuenta := 3;\n  Result := C.Cuenta;\nend;\n')},
  ('App/UI.pas', 'Cuenta: Integer', 'Cuenta'), 'Total', ver=1)
