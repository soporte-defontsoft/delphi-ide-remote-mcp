from c1 import prog, uni
CASOS = []
def caso(n, f, en, nuevo, **k):
    CASOS.append(dict(n=n, f=f, en=en, nuevo=nuevo, **k))
def uno(n, u, en, nuevo, cuerpo='  Writeln(Dame);', **k):
    caso(n, {'App/P.dpr': prog("U in 'U.pas'", cuerpo), 'App/U.pas': u}, ('App/U.pas',) + en, nuevo, **k)
IFC = 'function Dame: Integer;\nbegin\n{$IF %s}\n  Result := 100;\n{$ELSE}\n  Result := 1;\n{$IFEND}\nend;\n'
uno('if_const_ge', uni('U', 'const\n  NivelApi = 3;\nfunction Dame: Integer;', IFC % 'NivelApi >= 5'), ('NivelApi = 3', 'NivelApi'), 'NivelDeApi', ver=1)
uno('if_const_lt', uni('U', 'const\n  NivelApi = 3;\nfunction Dame: Integer;', IFC % 'NivelApi < 5'), ('NivelApi = 3', 'NivelApi'), 'NivelDeApi', ver=1)
uno('if_const_eq', uni('U', 'const\n  NivelApi = 3;\nfunction Dame: Integer;', IFC % 'NivelApi = 3'), ('NivelApi = 3', 'NivelApi'), 'NivelDeApi', ver=1)
uno('if_const_bool', uni('U', 'const\n  ConTraza = False;\nfunction Dame: Integer;', IFC % 'ConTraza'), ('ConTraza = False', 'ConTraza'), 'Trazar', ver=1)
uno('if_sizeof', uni('U', 'type\n  TReg = record\n    A: Int64;\n  end;\nfunction Dame: Integer;', IFC % 'SizeOf(TReg) = 8'), ('TReg = record', 'TReg'), 'TRegistro', ver=1)
# metodo publicado buscado por MethodAddress con cadena montada: solo aviso; aqui la cadena entera
uno('cadena_getfield', uni('U', 'type\n  TCaja = class\n    Valor: Integer;\n  end;\nfunction Dame: Integer;', "function Dame: Integer;\nvar\n  C: TCaja;\nbegin\n  C := TCaja.Create;\n  C.Valor := 6;\n  Result := TRttiContext.Create.GetType(TCaja).GetField('Valor').GetValue(C).AsInteger;\nend;\n", '', 'System.Rtti'), ('Valor: Integer', 'Valor'), 'Importe', ver=1)
# global renombrada con otra unidad delante en el uses que tambien la tiene (compila, cambia)
caso('captura_uses_antes', {'App/P.dpr': prog("UA in 'UA.pas', UB in 'UB.pas', UC in 'UC.pas'", '  Writeln(Dame);'),
  'App/UA.pas': uni('UA', 'function Suma(A, B: Integer): Integer;', 'function Suma(A, B: Integer): Integer;\nbegin\n  Result := A + B;\nend;\n'),
  'App/UB.pas': uni('UB', 'function Total(A, B: Integer): Integer;', 'function Total(A, B: Integer): Integer;\nbegin\n  Result := A * B * 100;\nend;\n'),
  'App/UC.pas': uni('UC', 'function Dame: Integer;', 'function Dame: Integer;\nbegin\n  Result := Suma(2, 3);\nend;\n', '', 'UB, UA')},
  ('App/UA.pas', 'function Suma', 'Suma'), 'Total')
# clases con el mismo nombre en dos unidades: la renombrada pasa a llamarse como otra que ya ve el .dpr
caso('captura_en_dpr', {'App/P.dpr': prog("UA in 'UA.pas', UB in 'UB.pas'", '  Writeln(TGato.Create.Voz);'),
  'App/UA.pas': uni('UA', 'type\n  TGato = class\n    function Voz: string;\n  end;', "function TGato.Voz: string;\nbegin\n  Result := 'miau';\nend;\n"),
  'App/UB.pas': uni('UB', 'type\n  TPerro = class\n    function Voz: string;\n  end;', "function TPerro.Voz: string;\nbegin\n  Result := 'guau';\nend;\n")},
  ('App/UA.pas', 'TGato = class', 'TGato'), 'TPerro')
# un metodo que pasa a llamarse como uno heredado de la RTL que usa el propio form/clase en otra unidad
caso('miembro_oculta_rtl', {'App/P.dpr': prog("UA in 'UA.pas', UC in 'UC.pas'", '  Writeln(Dame);'),
  'App/UA.pas': uni('UA', 'type\n  TMiLista = class(TStringList)\n    function Cuantos: Integer;\n  end;', 'function TMiLista.Cuantos: Integer;\nbegin\n  Result := 99;\nend;\n', 'System.Classes'),
  'App/UC.pas': uni('UC', 'function Dame: Integer;', "function Dame: Integer;\nvar\n  L: TMiLista;\nbegin\n  L := TMiLista.Create;\n  L.Add('a');\n  Result := L.Count;\nend;\n", '', 'UA')},
  ('App/UA.pas', 'function Cuantos', 'Cuantos'), 'Count')
