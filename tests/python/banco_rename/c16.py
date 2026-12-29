# -*- coding: utf-8 -*-
"""Formas de resolver un nombre que no estaban en la matriz del motor ni aqui: identificadores con &, unidades que se tapan entre
la interfaz y la implementacion, propiedades de una generica, ayudantes de un alias, modificadores de una propiedad, enumerados
anidados, metodos como valor. Los TITULOS salieron de las pruebas de un analizador de Delphi de codigo abierto (SonarDelphi); el
codigo es nuestro."""
from c14 import PROG, UNI
CASOS = {}
def pon(n, us, var, cuerpo, en, nuevo='Nuevo', **unidades):
    f = {'App/%s.pas' % k: v for k, v in unidades.items()}
    f['App/P.dpr'] = PROG % ('P', ',\n  '.join("%s in '%s.pas'" % (u, u) for u in us.split()), var, cuerpo)
    CASOS[n] = dict(f=f, en=en, nuevo=nuevo)
U = UNI
# identificadores con &
ua = U % ('UA', 'type\n  TCosa = class\n    &Type: Integer;\n    function &Begin: Integer;\n  end;', 'function TCosa.&Begin: Integer;\nbegin\n  Result := &Type + Self.&Type;\nend;')
c = '  C := TCosa.Create;\n  C.&Type := 3;\n  Writeln(C.&Begin + C.&Type);'
pon('amp_campo', 'UA', 'var\n  C: TCosa;\n', c, ('App/UA.pas', '    &Type: Integer', 'Type'), UA=ua)
pon('amp_metodo', 'UA', 'var\n  C: TCosa;\n', c, ('App/UA.pas', 'function &Begin: Integer;\n'.strip(), 'Begin'), UA=ua)
pon('amp_campo_uso', 'UA', 'var\n  C: TCosa;\n', c, ('App/P.dpr', 'C.&Type := 3', 'Type'), UA=ua)
# la unidad de la implementacion tapa a la de la interfaz
p = lambda u, n: U % (u, 'type\n  TPieza = class\n    class function Vale: Integer;\n  end;', 'class function TPieza.Vale: Integer;\nbegin\n  Result := %d;\nend;' % n)
uc = U % ('UC', 'uses UA;\ntype\n  TRef = class of TPieza;\nfunction Cuenta(R: TRef): Integer;', 'uses UB;\nfunction Cuenta(R: TRef): Integer;\nbegin\n  Result := R.Vale * 10 + TPieza.Vale;\nend;')
for n, k in (('tapa_impl_a', 'UA'), ('tapa_impl_b', 'UB')):
    pon(n, 'UA UB UC', '', '  Writeln(Cuenta(UA.TPieza));', ('App/%s.pas' % k, 'TPieza = class', 'TPieza'), UA=p('UA', 1), UB=p('UB', 2), UC=uc)
# un tipo propio tapa al importado
ud = U % ('UD', 'uses UA;\ntype\n  TPieza = class\n    class function Vale: Integer;\n  end;\nfunction Cuenta: Integer;', 'class function TPieza.Vale: Integer;\nbegin\n  Result := 5;\nend;\nfunction Cuenta: Integer;\nbegin\n  Result := TPieza.Vale * 10 + UA.TPieza.Vale;\nend;')
for n, k in (('tapa_propio_a', 'UA'), ('tapa_propio_d', 'UD')):
    pon(n, 'UA UD', '', '  Writeln(Cuenta);', ('App/%s.pas' % k, 'TPieza = class', 'TPieza'), UA=p('UA', 1), UD=ud)
# inherited con su nombre y sin el, y por una referencia de clase
ue = U % ('UE', 'type\n  TBase = class\n    constructor Crea(A: Integer); virtual;\n    function Pinta: Integer; virtual;\n  end;\n  TBaseClase = class of TBase;\n  THija = class(TBase)\n    constructor Crea(A: Integer); override;\n    function Pinta: Integer; override;\n  end;',
          'var\n  G: Integer;\nconstructor TBase.Crea(A: Integer);\nbegin\n  G := A;\nend;\nfunction TBase.Pinta: Integer;\nbegin\n  Result := G;\nend;\nconstructor THija.Crea(A: Integer);\nbegin\n  inherited Crea(A + 1);\nend;\nfunction THija.Pinta: Integer;\nbegin\n  Result := inherited Pinta * 2;\nend;')
v = 'var\n  K: TBaseClase;\n'; c = '  K := THija;\n  Writeln(K.Crea(3).Pinta);'
pon('heredado', 'UE', v, c, ('App/UE.pas', 'function Pinta: Integer; virtual', 'Pinta'), UE=ue)
pon('constructor_virtual', 'UE', v, c, ('App/UE.pas', 'constructor Crea(A: Integer); virtual', 'Crea'), UE=ue)
pon('metaclase', 'UE', v, c, ('App/UE.pas', 'TBase = class\n'.strip(), 'TBase'), UE=ue)
# propiedades de una generica
uf = U % ('UF', 'type\n  TCaja<T> = class\n  private\n    FV: T;\n    function Lee(I: Integer): T;\n  public\n    property Valor: T read FV write FV;\n    property Cosas[I: Integer]: T read Lee; default;\n  end;', 'function TCaja<T>.Lee(I: Integer): T;\nbegin\n  Result := FV;\nend;')
v = 'var\n  C: TCaja<Integer>;\n  S: TCaja<string>;\n'; c = "  C := TCaja<Integer>.Create;\n  S := TCaja<string>.Create;\n  C.Valor := 4;\n  S.Valor := 'x';\n  Writeln(S.Valor, C.Valor + C[0] + C.Cosas[1]);"
pon('gen_prop', 'UF', v, c, ('App/UF.pas', 'property Valor', 'Valor'), UF=uf)
pon('gen_defecto', 'UF', v, c, ('App/UF.pas', 'property Cosas', 'Cosas'), UF=uf)
pon('gen_lector', 'UF', v, c, ('App/UF.pas', 'function Lee', 'Lee'), UF=uf)
pon('gen_clase', 'UF', v, c, ('App/UF.pas', 'TCaja<T> = class', 'TCaja'), UF=uf)
# ayudante de un alias
ug = U % ('UG', 'type\n  TNum = Integer;\n  TAyuda = record helper for TNum\n    function Doble: TNum;\n  end;', 'function TAyuda.Doble: TNum;\nbegin\n  Result := Self * 2;\nend;')
for n, a, i in (('ayuda_metodo', 'function Doble: TNum;', 'Doble'), ('ayuda_alias', 'TNum = Integer', 'TNum'), ('ayuda_tipo', 'TAyuda = record', 'TAyuda')):
    pon(n, 'UG', 'var\n  N: TNum;\n', '  N := 4;\n  Writeln(N.Doble + (N + 1).Doble);', ('App/UG.pas', a, i), UG=ug)
# los modificadores de una propiedad
uh = U % ('UH', 'type\n  TCosa = class\n  private\n    FA: array[0..1] of Integer;\n    FT: Integer;\n    function Lee(K: Integer): Integer;\n    procedure Pon(K: Integer; V: Integer);\n    function Guarda: Boolean;\n  published\n    property Uno: Integer index 0 read Lee write Pon default 3;\n    property Dos: Integer index 1 read Lee write Pon;\n    property Tres: Integer read FT write FT stored Guarda;\n  end;',
          'function TCosa.Lee(K: Integer): Integer;\nbegin\n  Result := FA[K];\nend;\nprocedure TCosa.Pon(K: Integer; V: Integer);\nbegin\n  FA[K] := V;\nend;\nfunction TCosa.Guarda: Boolean;\nbegin\n  Result := True;\nend;')
for n, a, i in (('prop_stored', 'function Guarda: Boolean;', 'Guarda'), ('prop_lector', 'function Lee(K', 'Lee'), ('prop_escritor', 'procedure Pon(K', 'Pon')):
    pon(n, 'UH', 'var\n  C: TCosa;\n', '  C := TCosa.Create;\n  C.Uno := 2;\n  C.Dos := 5;\n  Writeln(C.Uno + C.Dos);', ('App/UH.pas', a, i), UH=uh)
# enumerado anidado, con y sin SCOPEDENUMS
ui = U % ('UI', 'type\n  TCosa = class\n  public type\n    TModo = (Alto, Bajo);\n    {$SCOPEDENUMS ON}\n    TOtro = (Alto, Bajo);\n    {$SCOPEDENUMS OFF}\n  public\n    M: TModo;\n    O: TOtro;\n  end;', '')
c = '  C := TCosa.Create;\n  C.M := TCosa.TModo.Bajo;\n  C.O := TCosa.TOtro.Bajo;\n  if C.M = TCosa.TModo.Bajo then\n    Writeln(Ord(C.O) + Ord(C.M));'
pon('enum_anidado', 'UI', 'var\n  C: TCosa;\n', c, ('App/UI.pas', 'TModo = (', 'Bajo'), UI=ui)
pon('enum_scoped', 'UI', 'var\n  C: TCosa;\n', c, ('App/UI.pas', 'TOtro = (', 'Bajo'), UI=ui)
pon('enum_anidado_uso', 'UI', 'var\n  C: TCosa;\n', c, ('App/P.dpr', 'C.M := TCosa.TModo.Bajo', 'Bajo'), UI=ui)
pon('enum_scoped_uso', 'UI', 'var\n  C: TCosa;\n', c, ('App/P.dpr', 'C.O := TCosa.TOtro.Bajo', 'Bajo'), UI=ui)
# un metodo como valor, y con una rutina global de su nombre
uj = U % ('UJ', 'type\n  TFun = function(A: Integer): Integer of object;\n  TCosa = class\n    function Suma(A: Integer): Integer;\n    function Usa: Integer;\n  end;\nfunction Suma(A: Integer): Integer;', 'function Suma(A: Integer): Integer;\nbegin\n  Result := A + 100;\nend;\nfunction TCosa.Suma(A: Integer): Integer;\nbegin\n  Result := A + 1;\nend;\nfunction TCosa.Usa: Integer;\nvar\n  F: TFun;\nbegin\n  F := Suma;\n  Result := F(1) + UJ.Suma(1) + Suma(2);\nend;')
c = '  C := TCosa.Create;\n  Writeln(C.Usa + Suma(3));'
pon('metodo_valor', 'UJ', 'var\n  C: TCosa;\n', c, ('App/UJ.pas', '    function Suma', 'Suma'), UJ=uj)
pon('global_valor', 'UJ', 'var\n  C: TCosa;\n', c, ('App/UJ.pas', 'function Suma(A: Integer): Integer;\n'.strip(), 'Suma'), UJ=uj)
# atributos en capas, usados en su forma corta ([Marca]): el rename no los cambia, la clase los pierde y el programa los cuenta. DICHO
uk = U % ('UK', 'type\n  MarcaAttribute = class(TCustomAttribute)\n    constructor Create(A: Integer = 0);\n  end;\n  OtraAttribute = class(TCustomAttribute)\n  end;\n  [Marca, Otra]\n  [Marca(2)]\n  TCosa = class\n    [Marca(3)] F: Integer;\n  end;\nfunction Cuantos: Integer;',
          'uses System.Rtti;\nconstructor MarcaAttribute.Create(A: Integer);\nbegin\nend;\nfunction Cuantos: Integer;\nbegin\n  Result := Length(TRttiContext.Create.GetType(TCosa).GetAttributes);\nend;')
pon('atributo_capas', 'UK', '', '  Writeln(Cuantos);', ('App/UK.pas', 'MarcaAttribute = class', 'MarcaAttribute'), nuevo='SelloAttribute', UK=uk)

# (el formato del banco: una lista, cada uno con su nombre)
CASOS = [dict(c, n=n, allroots=c.get('grupo', False)) for n, c in CASOS.items()]
