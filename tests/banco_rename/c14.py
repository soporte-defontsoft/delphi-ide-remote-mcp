# -*- coding: utf-8 -*-
"""Homonimos que el compilador y el motor cuentan de forma distinta: un alias que se llama COMO su clase (una unidad de
fachada), propiedades y metodos que se llaman como su tipo, variables en linea, clases con su forward (cuarta pasada de
revisores de la 1.38, 26-dic-2026)."""
PROG = "program %s;\n{$APPTYPE CONSOLE}\nuses\n  %s;\n%sbegin\n%s\nend.\n"
UNI = "unit %s;\ninterface\n%s\nimplementation\n%s\nend.\n"
CASOS = {}

# un alias que re-exporta una clase CON SU MISMO NOMBRE (lo corriente en una unidad de fachada)
_ALIAS = {'App/P.dpr': PROG % ('P', "UA in 'UA.pas',\n  UB in 'UB.pas',\n  UC in 'UC.pas'", 'var\n  Pz: UA.TPieza;\n',
                               '  Pz := UA.TPieza.Create;\n  Writeln(Pz.Vale + Cuenta);'),
          'App/UA.pas': UNI % ('UA', 'type\n  TPieza = class\n  public\n    function Vale: Integer;\n  end;',
                               'function TPieza.Vale: Integer;\nbegin\n  Result := 7;\nend;'),
          'App/UB.pas': UNI % ('UB', 'uses UA;\ntype\n  TPieza = UA.TPieza;', ''),
          'App/UC.pas': UNI % ('UC', 'function Cuenta: Integer;',
                               'uses UB;\nfunction Cuenta: Integer;\nvar\n  X: TPieza;\nbegin\n  X := TPieza.Create;\n  Result := X.Vale;\n  X.Free;\nend;')}
CASOS['alias_c'] = dict(f=_ALIAS, en=('App/UA.pas', 'TPieza = class', 'TPieza'), nuevo='TFicha')
CASOS['alias_a'] = dict(f=_ALIAS, en=('App/UB.pas', 'TPieza = UA.TPieza', 'TPieza'), nuevo='TFicha')
# ...con todas las unidades usando las dos (compila tambien si cambian de mas)
_ALIAS2 = dict(_ALIAS)
_ALIAS2['App/UC.pas'] = _ALIAS['App/UC.pas'].replace('uses UB;', 'uses UA, UB;')
CASOS['alias2_a'] = dict(f=_ALIAS2, en=('App/UB.pas', 'TPieza = UA.TPieza', 'TPieza'), nuevo='TFicha')
CASOS['alias2_c'] = dict(f=_ALIAS2, en=('App/UA.pas', 'TPieza = class', 'TPieza'), nuevo='TFicha')

# un campo, variables en linea del mismo nombre y un with
_ENL = {'App/P.dpr': PROG % ('P', "UF in 'UF.pas'", '', '  Writeln(Fuera);'),
        'App/UF.pas': UNI % ('UF', 'type\n  TCaja = class\n  public\n    Niv: Integer;\n    function Haz: Integer;\n  end;\nfunction Fuera: Integer;',
            'function TCaja.Haz: Integer;\nbegin\n  Niv := 1;\n  begin\n    var Niv := 5;\n    Result := Niv;\n  end;\n  Result := Result + Niv;\n'
            '  for var Niv := 1 to 2 do\n    Inc(Result, Niv);\n  Result := Result + Niv;\nend;\n'
            'function Fuera: Integer;\nvar\n  C: TCaja;\nbegin\n  C := TCaja.Create;\n  var Niv := 100;\n  with C do\n    Niv := 3;\n  Result := Niv + C.Haz;\nend;')}
CASOS['enlinea'] = dict(f=_ENL, en=('App/UF.pas', '    Niv: Integer;', 'Niv'), nuevo='Nivel')
# una constante y variables en linea del mismo nombre
_KON = {'App/P.dpr': PROG % ('P', "UK in 'UK.pas'", '', '  Writeln(K);'),
        'App/UK.pas': UNI % ('UK', 'const\n  Tope = 10;\nfunction K: Integer;',
            'function K: Integer;\nbegin\n  Result := Tope;\n  begin\n    var Tope := 5;\n    Result := Result + Tope;\n  end;\n  Result := Result + Tope;\n'
            '  for var Tope := 1 to 2 do\n    Inc(Result, Tope);\n  Result := Result + Tope;\nend;')}
CASOS['konst'] = dict(f=_KON, en=('App/UK.pas', '  Tope = 10;', 'Tope'), nuevo='Maximo')

# el metodo de una interfaz, pedido en su declaracion, que su unidad no usa
_INTF = {'App/P.dpr': PROG % ('P', "UI in 'UI.pas',\n  UImpl in 'UImpl.pas',\n  UUso in 'UUso.pas'", '', '  Writeln(Cuenta);'),
         'App/UI.pas': UNI % ('UI', "type\n  IFoo = interface\n    ['{11111111-2222-3333-4444-555555555557}']\n    function Dame: Integer;\n  end;", ''),
         'App/UImpl.pas': UNI % ('UImpl', 'uses UI;\ntype\n  TImpl = class(TInterfacedObject, IFoo)\n  public\n    function Dame: Integer;\n  end;',
                                 'function TImpl.Dame: Integer;\nbegin\n  Result := 2;\nend;'),
         'App/UUso.pas': UNI % ('UUso', 'function Cuenta: Integer;',
                                'uses UI, UImpl;\nfunction Cuenta: Integer;\nvar\n  I: IFoo;\nbegin\n  I := TImpl.Create;\n  Result := I.Dame;\nend;')}
CASOS['intfdecl'] = dict(f=_INTF, en=('App/UI.pas', '    function Dame: Integer;', 'Dame'), nuevo='Toma')
# una propiedad y su redeclaracion (subir la visibilidad) en una clase hija de otra unidad
_PROP = {'App/P.dpr': PROG % ('P', "UBase in 'UBase.pas',\n  UDer in 'UDer.pas',\n  UUso in 'UUso.pas'", '', '  Writeln(Cuenta);'),
         'App/UBase.pas': UNI % ('UBase', 'type\n  TBase = class\n  private\n    FV: Integer;\n  protected\n    property Valor: Integer read FV write FV;\n  end;', ''),
         'App/UDer.pas': UNI % ('UDer', 'uses UBase;\ntype\n  TDer = class(TBase)\n  public\n    property Valor;\n  end;', ''),
         'App/UUso.pas': UNI % ('UUso', 'function Cuenta: Integer;',
                                'uses UDer;\nfunction Cuenta: Integer;\nvar\n  D: TDer;\nbegin\n  D := TDer.Create;\n  D.Valor := 4;\n  Result := D.Valor;\n  D.Free;\nend;')}
CASOS['prop_base'] = dict(f=_PROP, en=('App/UBase.pas', 'property Valor: Integer', 'Valor'), nuevo='Cifra')
CASOS['prop_redecl'] = dict(f=_PROP, en=('App/UDer.pas', 'property Valor;', 'Valor'), nuevo='Cifra')

# una constante usada ANTES de una variable en linea de su nombre, en el mismo bloque; y en el valor inicial de ella
_K2 = {'App/P.dpr': PROG % ('P', "UK in 'UK.pas'", '', '  Writeln(K1 + K2);'),
       'App/UK.pas': UNI % ('UK', 'const\n  Tope = 10;\nfunction K1: Integer;\nfunction K2: Integer;',
            'function K1: Integer;\nbegin\n  Result := Tope;\n  var Tope := 5;\n  Result := Result + Tope;\nend;\n'
            'function K2: Integer;\nbegin\n  var Tope := Tope + 1;\n  Result := Tope;\nend;')}
CASOS['konst2'] = dict(f=_K2, en=('App/UK.pas', '  Tope = 10;', 'Tope'), nuevo='Maximo')
_F2 = {'App/P.dpr': PROG % ('P', "UF in 'UF.pas'", '', '  with TCaja.Create do Writeln(K1 + K2);'),
       'App/UF.pas': UNI % ('UF', 'type\n  TCaja = class\n  public\n    Tope: Integer;\n    function K1: Integer;\n    function K2: Integer;\n  end;',
            'function TCaja.K1: Integer;\nbegin\n  Tope := 10;\n  Result := Tope;\n  var Tope := 5;\n  Result := Result + Tope;\nend;\n'
            'function TCaja.K2: Integer;\nbegin\n  var Tope := Tope + 1;\n  Result := Tope;\nend;')}
CASOS['campo2'] = dict(f=_F2, en=('App/UF.pas', '    Tope: Integer;', 'Tope'), nuevo='Maximo')

# dos clases del mismo nombre en dos unidades, y muchas formas de nombrarlas
_HO = {'App/P.dpr': PROG % ('P', "UA in 'UA.pas',\n  UB in 'UB.pas',\n  UUso in 'UUso.pas'", '', '  Writeln(Cuenta);'),
       'App/UA.pas': UNI % ('UA', 'type\n  TFoo = class\n  public\n    type TInner = class\n      function Haz: Integer;\n    end;\n    function Vale: Integer; virtual;\n    class function Clase: Integer;\n  end;\n  TFooClass = class of TFoo;',
            'function TFoo.TInner.Haz: Integer;\nbegin\n  Result := 100;\nend;\nfunction TFoo.Vale: Integer;\nbegin\n  Result := 1;\nend;\nclass function TFoo.Clase: Integer;\nbegin\n  Result := 10;\nend;'),
       'App/UB.pas': UNI % ('UB', 'type\n  TFoo = class\n  public\n    function Vale: Integer;\n    class function Clase: Integer;\n  end;',
            'function TFoo.Vale: Integer;\nbegin\n  Result := 2;\nend;\nclass function TFoo.Clase: Integer;\nbegin\n  Result := 20;\nend;'),
       'App/UUso.pas': UNI % ('UUso', 'function Cuenta: Integer;',
            'uses System.SysUtils, System.Generics.Collections, UA, UB;\ntype\n  THelp = class helper for UA.TFoo\n    function Doble: Integer;\n  end;\n'
            'function THelp.Doble: Integer;\nbegin\n  Result := Vale * 2;\nend;\n'
            'function Cuenta: Integer;\nvar\n  A: UA.TFoo;\n  B: UB.TFoo;\n  C: TFoo;\n  L: TList<UA.TFoo>;\n  K: UA.TFooClass;\n  O: TObject;\n  F: TFunc<UA.TFoo, Integer>;\n  I: UA.TFoo.TInner;\nbegin\n'
            '  A := UA.TFoo.Create;\n  B := UB.TFoo.Create;\n  C := TFoo.Create;\n  L := TList<UA.TFoo>.Create;\n  L.Add(A);\n  K := UA.TFoo;\n  O := A;\n  I := UA.TFoo.TInner.Create;\n'
            '  F := function(X: UA.TFoo): Integer begin Result := X.Vale end;\n'
            '  Result := A.Vale + B.Vale + C.Vale + UA.TFoo.Clase + UB.TFoo.Clase + TFoo.Clase + A.Doble + L.Count + K.Clase + I.Haz + F(A);\n'
            '  if O is UA.TFoo then\n    Inc(Result, (O as UA.TFoo).Vale);\n  with UA.TFoo.Create do\n    Inc(Result, Vale);\nend;')}
CASOS['homo_a'] = dict(f=_HO, en=('App/UA.pas', '  TFoo = class', 'TFoo'), nuevo='TBar')
CASOS['homo_b'] = dict(f=_HO, en=('App/UB.pas', '  TFoo = class', 'TFoo'), nuevo='TBar')

_UA = _ALIAS['App/UA.pas']
_UB = _ALIAS['App/UB.pas']
_USA = "uses %s;\nfunction Cuenta: Integer;\nvar\n  X: TPieza;\nbegin\n  X := TPieza.Create;\n  Result := X.Vale;\n  X.Free;\nend;"
# una fachada de DOS capas: UC2 re-exporta lo de UB, que re-exporta lo de UA
_CAPAS = {'App/P.dpr': PROG % ('P', "UA in 'UA.pas',\n  UB in 'UB.pas',\n  UC2 in 'UC2.pas',\n  UD in 'UD.pas'", 'var\n  Pz: UA.TPieza;\n',
                               '  Pz := UA.TPieza.Create;\n  Writeln(Pz.Vale + Cuenta);'),
          'App/UA.pas': _UA, 'App/UB.pas': _UB,
          'App/UC2.pas': UNI % ('UC2', 'uses UB;\ntype\n  TPieza = UB.TPieza;', ''),
          'App/UD.pas': UNI % ('UD', 'function Cuenta: Integer;', _USA % 'UC2')}
CASOS['capas_c'] = dict(f=_CAPAS, en=('App/UA.pas', 'TPieza = class', 'TPieza'), nuevo='TFicha')
CASOS['capas_b'] = dict(f=_CAPAS, en=('App/UB.pas', 'TPieza = UA.TPieza', 'TPieza'), nuevo='TFicha')
CASOS['capas_c2'] = dict(f=_CAPAS, en=('App/UC2.pas', 'TPieza = UB.TPieza', 'TPieza'), nuevo='TFicha')
# DOS alias del mismo tipo, cada uno usado por una unidad
_DOS = {'App/P.dpr': PROG % ('P', "UA in 'UA.pas',\n  UB in 'UB.pas',\n  UB2 in 'UB2.pas',\n  UD in 'UD.pas',\n  UE in 'UE.pas'", 'var\n  Pz: UA.TPieza;\n',
                             '  Pz := UA.TPieza.Create;\n  Writeln(Pz.Vale + UD.Cuenta + UE.Cuenta);'),
        'App/UA.pas': _UA, 'App/UB.pas': _UB, 'App/UB2.pas': _UB.replace('unit UB;', 'unit UB2;'),
        'App/UD.pas': UNI % ('UD', 'function Cuenta: Integer;', _USA % 'UB2'),
        'App/UE.pas': UNI % ('UE', 'function Cuenta: Integer;', _USA % 'UB')}
CASOS['dos_b'] = dict(f=_DOS, en=('App/UB.pas', 'TPieza = UA.TPieza', 'TPieza'), nuevo='TFicha')
CASOS['dos_c'] = dict(f=_DOS, en=('App/UA.pas', 'TPieza = class', 'TPieza'), nuevo='TFicha')
# un alias LOCAL de una rutina
_LOC = {'App/P.dpr': PROG % ('P', "UA in 'UA.pas',\n  UL in 'UL.pas'", 'var\n  Pz: TPieza;\n', '  Pz := TPieza.Create;\n  Writeln(Pz.Vale + Cuenta);'),
        'App/UA.pas': _UA,
        'App/UL.pas': UNI % ('UL', 'function Cuenta: Integer;',
                             'uses UA;\nfunction Cuenta: Integer;\ntype\n  TPieza = UA.TPieza;\nvar\n  X: TPieza;\nbegin\n  X := TPieza.Create;\n  Result := X.Vale;\n  X.Free;\nend;')}
CASOS['local_c'] = dict(f=_LOC, en=('App/UA.pas', 'TPieza = class', 'TPieza'), nuevo='TFicha')
CASOS['local_a'] = dict(f=_LOC, en=('App/UL.pas', 'TPieza = UA.TPieza', 'TPieza'), nuevo='TFicha')
# un alias DENTRO de otra clase
_ANI = {'App/P.dpr': PROG % ('P', "UA in 'UA.pas',\n  UN in 'UN.pas'", 'var\n  Pz: TPieza;\n', '  Pz := TPieza.Create;\n  Writeln(Pz.Vale + TFuera.Create.Haz);'),
        'App/UA.pas': _UA,
        'App/UN.pas': UNI % ('UN', 'uses UA;\ntype\n  TFuera = class\n  public\n    type\n      TPieza = UA.TPieza;\n  public\n    function Haz: Integer;\n  end;',
                             'function TFuera.Haz: Integer;\nvar\n  X: TPieza;\nbegin\n  X := TPieza.Create;\n  Result := X.Vale;\n  X.Free;\nend;')}
CASOS['anid_c'] = dict(f=_ANI, en=('App/UA.pas', 'TPieza = class', 'TPieza'), nuevo='TFicha')
CASOS['anid_a'] = dict(f=_ANI, en=('App/UN.pas', 'TPieza = UA.TPieza', 'TPieza'), nuevo='TFicha')
# una generica y, en su misma unidad, el alias sin parametros de una de sus formas cerradas
_GEN = {'App/P.dpr': PROG % ('P', "UG in 'UG.pas',\n  UU in 'UU.pas'", '', '  Writeln(Cuenta);'),
        'App/UG.pas': UNI % ('UG', 'type\n  TLista<T> = class\n  public\n    function N: Integer;\n  end;\n  TLista = TLista<Integer>;',
                             'function TLista<T>.N: Integer;\nbegin\n  Result := 3;\nend;'),
        'App/UU.pas': UNI % ('UU', 'function Cuenta: Integer;',
                             'uses UG;\nfunction Cuenta: Integer;\nvar\n  A: TLista;\n  B: TLista<string>;\nbegin\n  A := TLista.Create;\n  B := TLista<string>.Create;\n  Result := A.N + B.N;\nend;')}
CASOS['gen_g'] = dict(f=_GEN, en=('App/UG.pas', 'TLista<T> = class', 'TLista'), nuevo='TSerie')
CASOS['gen_a'] = dict(f=_GEN, en=('App/UG.pas', 'TLista = TLista<Integer>', 'TLista'), nuevo='TSerie')
# un project group: P1 compila la fachada; P2 no (usa la clase a pelo)
_GRU = {'Comun/UA.pas': _UA, 'Comun/UB.pas': _UB,
        'Uno/UC.pas': UNI % ('UC', 'function Cuenta: Integer;', _USA % 'UB'),
        'Dos/UD.pas': UNI % ('UD', 'function Cuenta: Integer;', _USA % 'UA'),
        'Uno/P1.dpr': PROG % ('P1', "UA in '..\\Comun\\UA.pas',\n  UB in '..\\Comun\\UB.pas',\n  UC in 'UC.pas'", '', '  Writeln(Cuenta);'),
        'Dos/P2.dpr': PROG % ('P2', "UA in '..\\Comun\\UA.pas',\n  UD in 'UD.pas'", '', '  Writeln(Cuenta);')}
CASOS['grupo_c'] = dict(f=_GRU, progs=[('Uno/P1.dpr', []), ('Dos/P2.dpr', [])], grupo=True, en=('Comun/UA.pas', 'TPieza = class', 'TPieza'), nuevo='TFicha')
CASOS['grupo_a'] = dict(f=_GRU, progs=[('Uno/P1.dpr', []), ('Dos/P2.dpr', [])], grupo=True, en=('Comun/UB.pas', 'TPieza = UA.TPieza', 'TPieza'), nuevo='TFicha')
# un tipo, su alias homonimo y un MIEMBRO que se llama igual (una propiedad Estado de tipo Estado)
_MIE = {'App/P.dpr': PROG % ('P', "UA in 'UA.pas',\n  UB in 'UB.pas',\n  UM in 'UM.pas'", '', '  Writeln(Cuenta);'),
        'App/UA.pas': UNI % ('UA', 'type\n  Estado = (Parado, Activo);', ''),
        'App/UB.pas': UNI % ('UB', 'uses UA;\ntype\n  Estado = UA.Estado;', ''),
        'App/UM.pas': UNI % ('UM', 'uses UB;\ntype\n  TCosa = class\n  private\n    FEstado: Estado;\n  public\n    property Estado: Estado read FEstado write FEstado;\n  end;\nfunction Cuenta: Integer;',
                             'function Cuenta: Integer;\nvar\n  C: TCosa;\n  E: UB.Estado;\nbegin\n  C := TCosa.Create;\n  E := UB.Estado(1);\n  C.Estado := E;\n  Result := Ord(C.Estado) + Ord(High(UB.Estado));\nend;')}
CASOS['miem_t'] = dict(f=_MIE, en=('App/UA.pas', 'Estado = (Parado', 'Estado'), nuevo='Marcha')
CASOS['miem_a'] = dict(f=_MIE, en=('App/UB.pas', 'Estado = UA.Estado', 'Estado'), nuevo='Marcha')
CASOS['miem_p'] = dict(f=_MIE, en=('App/UM.pas', 'property Estado', 'Estado'), nuevo='Marcha')
# el alias escrito con una directiva o un comentario en medio, y en dos lineas
_RARO = dict(_ALIAS)
_RARO['App/UB.pas'] = UNI % ('UB', 'uses UA;\ntype\n  TPieza = {$IFDEF NUNCA}Integer{$ELSE}UA.TPieza{$ENDIF};', '')
CASOS['raro_a'] = dict(f=_RARO, en=('App/UB.pas', 'TPieza = {$IFDEF', 'TPieza'), nuevo='TFicha')
CASOS['raro_c'] = dict(f=_RARO, en=('App/UA.pas', 'TPieza = class', 'TPieza'), nuevo='TFicha')

# el alias LOCAL que desambigua: la unidad usa UA y UZ, las dos con un record TPieza; sin el alias, TPieza es el de UZ
_REC = lambda u, n: UNI % (u, 'type\n  TPieza = record\n    function Vale: Integer;\n  end;', 'function TPieza.Vale: Integer;\nbegin\n  Result := %d;\nend;' % n)
_LZ = {'App/P.dpr': PROG % ('P', "UA in 'UA.pas',\n  UZ in 'UZ.pas',\n  UL in 'UL.pas'", '', '  Writeln(Cuenta);'),
       'App/UA.pas': _REC('UA', 7), 'App/UZ.pas': _REC('UZ', 9),
       'App/UL.pas': UNI % ('UL', 'function Cuenta: Integer;',
                            'uses UA, UZ;\nfunction Cuenta: Integer;\ntype\n  TPieza = UA.TPieza;\nvar\n  X: TPieza;\nbegin\n  Result := X.Vale;\nend;')}
CASOS['local_z'] = dict(f=_LZ, en=('App/UL.pas', 'TPieza = UA.TPieza', 'TPieza'), nuevo='TFicha')
_CLS = lambda u, n: UNI % (u, 'type\n  TPieza = class\n    class function Clase: Integer; static;\n  end;', 'class function TPieza.Clase: Integer;\nbegin\n  Result := %d;\nend;' % n)
_LY = {'App/P.dpr': PROG % ('P', "UA in 'UA.pas',\n  UZ in 'UZ.pas',\n  UL in 'UL.pas'", '', '  Writeln(Cuenta);'),
       'App/UA.pas': _CLS('UA', 7), 'App/UZ.pas': _CLS('UZ', 9),
       'App/UL.pas': UNI % ('UL', 'function Cuenta: Integer;',
                            'uses UA, UZ;\nfunction Cuenta: Integer;\ntype\n  TPieza = UA.TPieza;\nvar\n  X: TPieza;\nbegin\n  X := nil;\n  Result := X.Clase + TPieza.Clase;\nend;')}
CASOS['local_y'] = dict(f=_LY, en=('App/UL.pas', 'TPieza = UA.TPieza', 'TPieza'), nuevo='TFicha')

# un metodo generico con un parametro por defecto tras un tipo generico: '<T>(... IComparer<T> = nil)' (DeclaraConIgual)
_GP = {'App/P.dpr': PROG % ('P', "UG in 'UG.pas'", '', '  Writeln(Cuenta);'),
       'App/UG.pas': UNI % ('UG', 'uses System.SysUtils;\ntype\n  TCosa = class\n  public\n    function Cuenta<T>(const Datos: TArray<T> = nil): Integer;\n  end;\nfunction Cuenta: Integer;',
            'function TCosa.Cuenta<T>(const Datos: TArray<T>): Integer;\nbegin\n  Result := Length(Datos) + 5;\nend;\n'
            'function Cuenta: Integer;\nvar\n  C: TCosa;\nbegin\n  C := TCosa.Create;\n  Result := C.Cuenta<Integer>([1, 2]) + C.Cuenta<string>;\nend;')}
CASOS['genpar'] = dict(f=_GP, en=('App/UG.pas', 'function Cuenta<T>(const', 'Cuenta'), nuevo='Total')
# ...y una rutina generica suelta no existe en Delphi; el mismo metodo SIN el valor por defecto, de control
_GP0 = dict(_GP)
_GP0['App/UG.pas'] = _GP['App/UG.pas'].replace('TArray<T> = nil)', 'TArray<T>)').replace(' + C.Cuenta<string>', ' + C.Cuenta<string>(nil)')
CASOS['genpar0'] = dict(f=_GP0, en=('App/UG.pas', 'function Cuenta<T>(const', 'Cuenta'), nuevo='Total')
# una clase con forward, y su declaracion entera en una linea que la nombra otra vez
_FW = {'App/P.dpr': PROG % ('P', "UN in 'UN.pas'", '', '  Writeln(Cuenta);'),
       'App/UN.pas': UNI % ('UN', 'type\n  TNodo = class;\n  TEnlace = record\n    Sig: TNodo;\n  end;\n  TNodo = class(TObject) public Hijo: TNodo; function Vale: Integer; end;\nfunction Cuenta: Integer;',
            'function TNodo.Vale: Integer;\nbegin\n  Result := 4;\nend;\nfunction Cuenta: Integer;\nvar\n  N: TNodo;\n  E: TEnlace;\nbegin\n  N := TNodo.Create;\n  N.Hijo := TNodo.Create;\n  E.Sig := N.Hijo;\n  Result := N.Vale + E.Sig.Vale;\nend;')}
CASOS['fw_entera'] = dict(f=_FW, en=('App/UN.pas', 'TNodo = class(TObject)', 'TNodo'), nuevo='TRama')
CASOS['fw_forward'] = dict(f=_FW, en=('App/UN.pas', 'TNodo = class;', 'TNodo'), nuevo='TRama')
# un METODO y una FUNCION que se llaman como su tipo (function Estado: Estado)
_ME = {'App/P.dpr': PROG % ('P', "UA in 'UA.pas',\n  UM in 'UM.pas'", '', '  Writeln(Cuenta);'),
       'App/UA.pas': UNI % ('UA', 'type\n  Estado = (Parado, Activo);', ''),
       'App/UM.pas': UNI % ('UM', 'uses UA;\ntype\n  TCosa = class\n  public\n    function Estado: Estado;\n  end;\nfunction Cuenta: Integer;',
                            'function TCosa.Estado: Estado;\nbegin\n  Result := Activo;\nend;\nfunction Cuenta: Integer;\nvar\n  C: TCosa;\n  E: UA.Estado;\nbegin\n  C := TCosa.Create;\n  E := C.Estado;\n  Result := Ord(E) + Ord(C.Estado);\nend;')}
CASOS['met_tipo'] = dict(f=_ME, en=('App/UM.pas', '    function Estado: Estado;', 'Estado'), nuevo='Marcha')
# un alias DENTRO de una clase, nombrado desde fuera con su clase delante
_AN2 = dict(_ANI)
_AN2['App/P.dpr'] = PROG % ('P', "UA in 'UA.pas',\n  UN in 'UN.pas'", 'var\n  Pz: TPieza;\n  Q: TFuera.TPieza;\n', '  Pz := TPieza.Create;\n  Q := TFuera.TPieza.Create;\n  Writeln(Pz.Vale + Q.Vale + TFuera.Create.Haz);')
CASOS['anid2_c'] = dict(f=_AN2, en=('App/UA.pas', 'TPieza = class', 'TPieza'), nuevo='TFicha')
CASOS['anid2_a'] = dict(f=_AN2, en=('App/UN.pas', 'TPieza = UA.TPieza', 'TPieza'), nuevo='TFicha')
# una constante que re-exporta otra con su nombre, y un enumerado con el suyo
_KA = {'App/P.dpr': PROG % ('P', "UA in 'UA.pas',\n  UB in 'UB.pas',\n  UC in 'UC.pas'", '', '  Writeln(UA.Tope + Cuenta + Ord(UA.Rojo));'),
       'App/UA.pas': UNI % ('UA', 'type\n  TColor = (Verde, Rojo);\nconst\n  Tope = 10;', ''),
       'App/UB.pas': UNI % ('UB', 'uses UA;\nconst\n  Tope = UA.Tope;\n  Rojo = UA.Rojo;', ''),
       'App/UC.pas': UNI % ('UC', 'function Cuenta: Integer;', 'uses UB;\nfunction Cuenta: Integer;\nbegin\n  Result := Tope + Ord(Rojo);\nend;')}
CASOS['kalias_e'] = dict(f=_KA, en=('App/UA.pas', 'TColor = (Verde, Rojo)', 'Rojo'), nuevo='Carmin')
CASOS['kalias_b'] = dict(f=_KA, en=('App/UB.pas', 'Rojo = UA.Rojo', 'Rojo'), nuevo='Carmin')
# una comparacion 'Nombre = Otro.Nombre' en una fila que el motor no resuelve (dentro de un with sobre una generica)
CASOS['genpar_i'] = dict(f=_GP, en=('App/UG.pas', 'function TCosa.Cuenta<T>', 'Cuenta'), nuevo='Total')
_GP0I = dict(_GP0)
CASOS['genpar0_i'] = dict(f=_GP0, en=('App/UG.pas', 'function TCosa.Cuenta<T>', 'Cuenta'), nuevo='Total')
# la forward corriente: la declaracion entera en varias lineas (no se nombra otra vez en la suya)
_FWN = dict(_FW)
_FWN['App/UN.pas'] = _FW['App/UN.pas'].replace('TNodo = class(TObject) public Hijo: TNodo; function Vale: Integer; end;', 'TNodo = class(TObject)\n  public\n    Hijo: TNodo;\n    function Vale: Integer;\n  end;')
CASOS['fwn_entera'] = dict(f=_FWN, en=('App/UN.pas', 'TNodo = class(TObject)', 'TNodo'), nuevo='TRama')
CASOS['fwn_forward'] = dict(f=_FWN, en=('App/UN.pas', 'TNodo = class;', 'TNodo'), nuevo='TRama')
# una clase que se nombra en su propia cabecera (la forma CRTP: class(TBase<TNodo>)), sin forward
_CR = {'App/P.dpr': PROG % ('P', "UN in 'UN.pas'", '', '  Writeln(Cuenta);'),
       'App/UN.pas': UNI % ('UN', 'type\n  TBase<T: class> = class\n  public\n    Otro: T;\n  end;\n  TNodo = class(TBase<TNodo>)\n  public\n    function Vale: Integer;\n  end;\nfunction Cuenta: Integer;',
            'function TNodo.Vale: Integer;\nbegin\n  Result := 4;\nend;\nfunction Cuenta: Integer;\nvar\n  N: TNodo;\nbegin\n  N := TNodo.Create;\n  N.Otro := TNodo.Create;\n  Result := N.Vale + N.Otro.Vale;\nend;')}
CASOS['crtp'] = dict(f=_CR, en=('App/UN.pas', 'TNodo = class(TBase<TNodo>)', 'TNodo'), nuevo='TRama')
CASOS['crtp_uso'] = dict(f=_CR, en=('App/UN.pas', '  N: TNodo;', 'TNodo'), nuevo='TRama')
# ...y con forward (lo corriente cuando dos clases se nombran entre si), la entera en varias lineas
_FC = dict(_CR)
_FC['App/UN.pas'] = _CR['App/UN.pas'].replace('type\n  TBase<T: class> = class', 'type\n  TNodo = class;\n  TPar = record\n    Uno: TNodo;\n  end;\n  TBase<T: class> = class')
CASOS['fw_crtp'] = dict(f=_FC, en=('App/UN.pas', 'TNodo = class(TBase<TNodo>)', 'TNodo'), nuevo='TRama')
CASOS['fw_crtp_uso'] = dict(f=_FC, en=('App/UN.pas', '  N: TNodo;', 'TNodo'), nuevo='TRama')

# (el formato del banco: una lista, cada uno con su nombre)
CASOS = [dict(c, n=n, allroots=c.get('grupo', False)) for n, c in CASOS.items()]
