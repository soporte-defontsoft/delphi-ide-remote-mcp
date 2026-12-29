def prog(usa, cuerpo, pre=''):
    return 'program P;\n{$APPTYPE CONSOLE}\nuses %s;\n%sbegin\n%s\nend.\n' % (usa, pre, cuerpo)
def uni(n, i, m, usa_i='', usa_m=''):
    return 'unit %s;\n\ninterface\n\n%s%s\n\nimplementation\n\n%s%s\nend.\n' % (n, usa_i and 'uses %s;\n\n' % usa_i, i, usa_m and 'uses %s;\n\n' % usa_m, m)
CASOS = []
def caso(n, f, en, nuevo, **k):
    CASOS.append(dict(n=n, f=f, en=en, nuevo=nuevo, **k))

# --- override de un virtual de la RTL
caso('ovr_rtl', {'App/P.dpr': prog("System.SysUtils, UHilo in 'UHilo.pas'", '  with TMiHilo.Create(False) do Writeln(WaitFor);'),
  'App/UHilo.pas': uni('UHilo', 'type\n  TMiHilo = class(TThread)\n  protected\n    procedure Execute; override;\n  end;', 'procedure TMiHilo.Execute;\nbegin\n  ReturnValue := 7;\nend;\n', 'System.Classes')},
  ('App/UHilo.pas', 'procedure Execute', 'Execute'), 'Ejecuta')
# --- implementa una interfaz de la RTL
caso('itf_rtl', {'App/P.dpr': prog("System.Generics.Defaults, System.Generics.Collections, UComp in 'UComp.pas'", '  var L := TList<Integer>.Create(TMiComp.Create as IComparer<Integer>);\n  L.AddRange([1, 3, 2]); L.Sort;\n  Writeln(L[0]);'),
  'App/UComp.pas': uni('UComp', 'type\n  TMiComp = class(TInterfacedObject, IComparer<Integer>)\n    function Compare(const Left, Right: Integer): Integer;\n  end;', 'function TMiComp.Compare(const Left, Right: Integer): Integer;\nbegin\n  Result := Right - Left;\nend;\n', 'System.Generics.Defaults')},
  ('App/UComp.pas', 'function Compare', 'Compare'), 'Compara')
# --- clase que implementa una interfaz de una carpeta del search path (que no nombra su unidad)
caso('itf_searchpath_clase', {'App/P.dpr': prog("UFoo, UImpl in 'UImpl.pas'", '  var F: IFoo := TImpl.Create;\n  F.Pinta;'),
  'App/UImpl.pas': uni('UImpl', 'type\n  TImpl = class(TInterfacedObject, IFoo)\n    procedure Pinta;\n  end;', 'procedure TImpl.Pinta;\nbegin\n  Writeln(1);\nend;\n', 'UFoo'),
  'Lib/UFoo.pas': uni('UFoo', 'type\n  IFoo = interface\n    procedure Pinta;\n  end;', '')},
  ('App/UImpl.pas', 'procedure Pinta', 'Pinta'), 'Dibuja', busca=['..\\Lib'])
# --- ... y renombrar el metodo de la interfaz, cuyo implementador esta en una base que no la nombra
caso('itf_searchpath_base', {'App/P.dpr': prog("UFoo in 'UFoo.pas', UImpl", '  var F: IFoo := TImpl.Create;\n  F.Pinta;'),
  'App/UFoo.pas': uni('UFoo', 'type\n  IFoo = interface\n    procedure Pinta;\n  end;', ''),
  'Lib/UBase.pas': uni('UBase', 'type\n  TBase = class(TInterfacedObject)\n    procedure Pinta;\n  end;', 'procedure TBase.Pinta;\nbegin\n  Writeln(1);\nend;\n'),
  'Lib/UImpl.pas': uni('UImpl', 'type\n  TImpl = class(TBase, IFoo)\n  end;', '', 'UFoo, UBase')},
  ('App/UFoo.pas', 'procedure Pinta', 'Pinta'), 'Dibuja', busca=['..\\Lib', '.'])
# --- control: lo mismo todo en la carpeta del proyecto
caso('itf_misma_carpeta', {'App/P.dpr': prog("UFoo in 'UFoo.pas', UImpl in 'UImpl.pas'", '  var F: IFoo := TImpl.Create;\n  F.Pinta;'),
  'App/UImpl.pas': uni('UImpl', 'type\n  TImpl = class(TInterfacedObject, IFoo)\n    procedure Pinta;\n  end;', 'procedure TImpl.Pinta;\nbegin\n  Writeln(1);\nend;\n', 'UFoo'),
  'App/UFoo.pas': uni('UFoo', 'type\n  IFoo = interface\n    procedure Pinta;\n  end;', '')},
  ('App/UImpl.pas', 'procedure Pinta', 'Pinta'), 'Dibuja')
# --- el uso renombrado lo captura otra unidad del uses que ya tiene ese nombre
caso('captura_uses', {'App/P.dpr': prog("UA in 'UA.pas', UB in 'UB.pas', UC in 'UC.pas'", '  Writeln(Dame);'),
  'App/UA.pas': uni('UA', 'function Suma(A, B: Integer): Integer;', 'function Suma(A, B: Integer): Integer;\nbegin\n  Result := A + B;\nend;\n'),
  'App/UB.pas': uni('UB', 'function Total(A, B: Integer): Integer;', 'function Total(A, B: Integer): Integer;\nbegin\n  Result := A * B * 100;\nend;\n'),
  'App/UC.pas': uni('UC', 'function Dame: Integer;', 'function Dame: Integer;\nbegin\n  Result := Suma(2, 3);\nend;\n', '', 'UA, UB')},
  ('App/UA.pas', 'function Suma', 'Suma'), 'Total')
# --- ...y una de la RTL
caso('captura_uses_rtl', {'App/P.dpr': prog("UA in 'UA.pas', UC in 'UC.pas'", '  Writeln(Dame);'),
  'App/UA.pas': uni('UA', 'function Redondea(const X: Double): Integer;', 'function Redondea(const X: Double): Integer;\nbegin\n  Result := Round(X) * 1000;\nend;\n'),
  'App/UC.pas': uni('UC', 'function Dame: Integer;', 'function Dame: Integer;\nbegin\n  Result := Redondea(2.2);\nend;\n', '', 'UA, System.Math')},
  ('App/UA.pas', 'function Redondea', 'Redondea'), 'Ceil')
# --- un miembro nuevo tapa en una hija de otra unidad una global que ella usa
caso('miembro_tapa_global', {'App/P.dpr': prog("UBase in 'UBase.pas', UGlob in 'UGlob.pas', UHija in 'UHija.pas'", '  Writeln(THija.Create.Cuenta);'),
  'App/UBase.pas': uni('UBase', 'type\n  TBase = class\n    function Valor: Integer;\n  end;', 'function TBase.Valor: Integer;\nbegin\n  Result := 1;\nend;\n'),
  'App/UGlob.pas': uni('UGlob', 'function Total: Integer;', 'function Total: Integer;\nbegin\n  Result := 500;\nend;\n'),
  'App/UHija.pas': uni('UHija', 'type\n  THija = class(TBase)\n    function Cuenta: Integer;\n  end;', 'function THija.Cuenta: Integer;\nbegin\n  Result := Total;\nend;\n', 'UBase, UGlob')},
  ('App/UBase.pas', 'function Valor', 'Valor'), 'Total')
# --- ...una de la RTL: deja de compilar
caso('miembro_tapa_copy', {'App/P.dpr': prog("UBase in 'UBase.pas', UHija in 'UHija.pas'", "  Writeln(THija.Create.Corta('abcdef'));"),
  'App/UBase.pas': uni('UBase', 'type\n  TBase = class\n    procedure Duplica;\n  end;', 'procedure TBase.Duplica;\nbegin\nend;\n'),
  'App/UHija.pas': uni('UHija', 'type\n  THija = class(TBase)\n    function Corta(const S: string): string;\n  end;', 'function THija.Corta(const S: string): string;\nbegin\n  Result := Copy(S, 2, 3);\nend;\n', 'UBase')},
  ('App/UBase.pas', 'procedure Duplica', 'Duplica'), 'Copy')
# --- la global renombrada la captura un miembro heredado que esta en otra unidad
caso('heredado_captura', {'App/P.dpr': prog("UGlob in 'UGlob.pas', UBase in 'UBase.pas', UHija in 'UHija.pas'", '  Writeln(THija.Create.Cuenta);'),
  'App/UBase.pas': uni('UBase', 'type\n  TBase = class\n    function Total: Integer;\n  end;', 'function TBase.Total: Integer;\nbegin\n  Result := 1;\nend;\n'),
  'App/UGlob.pas': uni('UGlob', 'function Suma: Integer;', 'function Suma: Integer;\nbegin\n  Result := 500;\nend;\n'),
  'App/UHija.pas': uni('UHija', 'type\n  THija = class(TBase)\n    function Cuenta: Integer;\n  end;', 'function THija.Cuenta: Integer;\nbegin\n  Result := Suma;\nend;\n', 'UBase, UGlob')},
  ('App/UGlob.pas', 'function Suma', 'Suma'), 'Total')
# --- un valor de enumerado que pasa a taparse con una constante de otra unidad que usa una tercera
caso('enum_tapa_const', {'App/P.dpr': prog("UK in 'UK.pas', UE in 'UE.pas', UC in 'UC.pas'", '  Writeln(Dame);'),
  'App/UK.pas': uni('UK', 'const\n  Rojo = 5;', ''),
  'App/UE.pas': uni('UE', 'type\n  TColores = (coVerde, coRojo);', ''),
  'App/UC.pas': uni('UC', 'function Dame: Integer;', 'function Dame: Integer;\nbegin\n  Result := Ord(Rojo);\nend;\n', '', 'UK, UE')},
  ('App/UE.pas', 'coRojo', 'coRojo'), 'Rojo')
# --- importada de una DLL sin name
caso('external', {'App/P.dpr': prog("UImp in 'UImp.pas'", '  Writeln(GetCurrentProcessId > 0);'),
  'App/UImp.pas': uni('UImp', "function GetCurrentProcessId: Cardinal; stdcall;", "function GetCurrentProcessId; external 'kernel32.dll';\n")},
  ('App/UImp.pas', 'function GetCurrentProcessId: Cardinal', 'GetCurrentProcessId'), 'IdDelProceso')
