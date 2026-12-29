from c1 import prog, uni
import os
CASOS = []
def caso(n, f, en, nuevo, **k):
    CASOS.append(dict(n=n, f=f, en=en, nuevo=nuevo, **k))
def fam(n, medio):
    caso(n, {'App/P.dpr': prog("UB in 'UB.pas', UMed, UHija", '  var B: TBase := TBase(Nueva);\n  B.Pinta;'),
     'App/UB.pas': uni('UB', 'type\n  TBase = class\n    procedure Pinta; virtual;\n  end;', 'procedure TBase.Pinta;\nbegin\n  Write(1);\nend;\n'),
     'Lib/UMed.pas': uni('UMed', 'type\n' + medio, '', 'UB'),
     'Lib/UHija.pas': uni('UHija', 'type\n  THija = class(TMed)\n    procedure Pinta; override;\n  end;\nfunction Nueva: TObject;', 'procedure THija.Pinta;\nbegin\n  Write(2);\nend;\nfunction Nueva: TObject;\nbegin\n  Result := THija.Create;\nend;\n', 'UMed')},
     ('App/UB.pas', 'procedure Pinta', 'Pinta'), 'Dibuja', busca=['..\\Lib', '.'], ver=1)
fam('fam2_control', '  TMed = class(TBase)\n  end;')
fam('fam2_alias', '  TOtraBase = TBase;\n  TMed = class(TOtraBase)\n  end;')
fam('fam2_anidada', '  TCaja = class\n  public type\n    TDentro = class(TBase)\n    end;\n  end;\n  TMed = class(TCaja.TDentro)\n  end;')
fam('fam2_partida', '  TMed = class(\n    TBase)\n  end;')
# una unidad de FUERA de la jaula que usa el simbolo (el .dpr la nombra con su ruta)
def fuera(s, base, *a): pass
caso('uso_fuera_jaula', {'App/P.dpr': prog("UA in 'UA.pas', UFuera in '..\\..\\..\\fuera\\UFuera.pas'", '  Writeln(Dame);'),
  'App/UA.pas': uni('UA', 'function Suma: Integer;', 'function Suma: Integer;\nbegin\n  Result := 3;\nend;\n'),
  '../../fuera/UFuera.pas': uni('UFuera', 'function Dame: Integer;', 'function Dame: Integer;\nbegin\n  Result := Suma;\nend;\n', '', 'UA')},
  ('App/UA.pas', 'function Suma', 'Suma'), 'Total', ver=1)
# ...y en un search path de fuera
caso('uso_fuera_sp', {'App/P.dpr': prog("UA in 'UA.pas', UFuera2", '  Writeln(Dame);'),
  'App/UA.pas': uni('UA', 'function Suma: Integer;', 'function Suma: Integer;\nbegin\n  Result := 3;\nend;\n'),
  '../../fuera2/UFuera2.pas': uni('UFuera2', 'function Dame: Integer;', 'function Dame: Integer;\nbegin\n  Result := Suma;\nend;\n', '', 'UA')},
  ('App/UA.pas', 'function Suma', 'Suma'), 'Total', busca=['..\\..\\..\\fuera2', '.'], ver=1)
# un incluido con otra extension
caso('inc_otra_ext', {'App/P.dpr': prog("UA in 'UA.pas'", '  Writeln(Dame);'),
  'App/tabla.def': '  Result := Cuenta + 1;\n',
  'App/UA.pas': uni('UA', 'var\n  Cuenta: Integer = 5;\nfunction Dame: Integer;', 'function Dame: Integer;\nbegin\n  {$I tabla.def}\nend;\n')},
  ('App/UA.pas', 'Cuenta: Integer', 'Cuenta'), 'Total', ver=1)
# un incluido en otra carpeta (la de include path / subcarpeta)
caso('inc_subcarpeta', {'App/P.dpr': prog("UA in 'UA.pas'", '  Writeln(Dame);'),
  'Otra/tabla.inc': '  Result := Cuenta + 1;\n',
  'App/UA.pas': uni('UA', 'var\n  Cuenta: Integer = 5;\nfunction Dame: Integer;', 'function Dame: Integer;\nbegin\n  {$I ..\\Otra\\tabla.inc}\nend;\n')},
  ('App/UA.pas', 'Cuenta: Integer', 'Cuenta'), 'Total', ver=1)
# dos proyectos en la misma carpeta que comparten unidad; se pide desde la unidad
DOS = {'App/P.dpr': prog("UA in 'UA.pas'", '  Writeln(Suma);'), 'App/P2.dpr': prog("UA in 'UA.pas', UB2 in 'UB2.pas'", '  Writeln(Suma + Otra);').replace('program P;', 'program P2;'),
  'App/UB2.pas': uni('UB2', 'function Otra: Integer;', 'function Otra: Integer;\nbegin\n  Result := Suma;\nend;\n', '', 'UA'),
  'App/UA.pas': uni('UA', 'function Suma: Integer;', 'function Suma: Integer;\nbegin\n  Result := 3;\nend;\n')}
caso('dos_en_carpeta', DOS, ('App/UA.pas', 'function Suma', 'Suma'), 'Total', progs=[('App/P.dpr', []), ('App/P2.dpr', [])], ver=1)
caso('dos_en_carpeta_all', DOS, ('App/UA.pas', 'function Suma', 'Suma'), 'Total', progs=[('App/P.dpr', []), ('App/P2.dpr', [])], allroots=True, ver=1)
# propiedad de un ancestro de la RTL redeclarada
caso('prop_rtl', {'App/P.dpr': prog("UA in 'UA.pas'", '  Writeln(TMi.Create(nil).Tag);'),
  'App/UA.pas': uni('UA', 'type\n  TMi = class(TComponent)\n  public\n    procedure Pon;\n  published\n    property Tag default 5;\n  end;', 'procedure TMi.Pon;\nbegin\n  Tag := 1;\nend;\n', 'System.Classes')},
  ('App/UA.pas', 'property Tag', 'Tag'), 'Marca', ver=1)
# override de Destroy / constructor virtual / ToString
caso('ovr_tostring', {'App/P.dpr': prog("UA in 'UA.pas'", '  var O: TObject := TMi.Create;\n  Writeln(O.ToString);'),
  'App/UA.pas': uni('UA', 'type\n  TMi = class\n    function ToString: string; override;\n  end;', "function TMi.ToString: string;\nbegin\n  Result := 'mio';\nend;\n")},
  ('App/UA.pas', 'function ToString', 'ToString'), 'Texto', ver=1)
caso('metodo_mensaje_rtl_noovr', {'App/P.dpr': prog("UA in 'UA.pas'", '  var O: TObject := TMi.Create;\n  Writeln(O.GetHashCode);'),
  'App/UA.pas': uni('UA', 'type\n  TMi = class\n    function GetHashCode: Integer; override;\n  end;', "function TMi.GetHashCode: Integer;\nbegin\n  Result := 42;\nend;\n")},
  ('App/UA.pas', 'function TMi.GetHashCode', 'GetHashCode'), 'Codigo', ver=1)
# ANSI con acentos en la linea
def ansi(base):
    pass
# nombre nuevo = palabra que ya existe en el alcance por uses de la RTL en el fichero que se escribe (clase)
caso('clase_a_nombre_rtl', {'App/P.dpr': prog("UA in 'UA.pas', UC in 'UC.pas'", '  Writeln(Dame);'),
  'App/UA.pas': uni('UA', 'type\n  TMiLista = class\n    function Count: Integer;\n  end;', 'function TMiLista.Count: Integer;\nbegin\n  Result := 77;\nend;\n'),
  'App/UC.pas': uni('UC', 'function Dame: Integer;', 'function Dame: Integer;\nbegin\n  Result := TMiLista.Create.Count;\nend;\n', '', 'UA, System.Classes')},
  ('App/UA.pas', 'TMiLista = class', 'TMiLista'), 'TStringList')
caso('clase_a_tlist', {'App/P.dpr': prog("UA in 'UA.pas', UC in 'UC.pas'", '  Writeln(Dame);'),
  'App/UA.pas': uni('UA', 'type\n  TMiLista = class\n    Cuantos: Integer;\n  end;', ''),
  'App/UC.pas': uni('UC', 'function Dame: Integer;', 'function Dame: Integer;\nvar\n  L: TMiLista;\nbegin\n  L := TMiLista.Create;\n  Result := L.Cuantos;\nend;\n', '', 'UA, System.Classes')},
  ('App/UA.pas', 'TMiLista = class', 'TMiLista'), 'TList')
