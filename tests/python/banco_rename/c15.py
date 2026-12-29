# -*- coding: utf-8 -*-
"""El alias homonimo, en mas formas: con comentarios y en dos lineas, de un tipo de Delphi, de una generica cerrada, en cadena, y
lo que se le parece y no lo es (class(UA.TPieza), type UA.TPieza)."""
from c14 import PROG, UNI
CASOS = {}
US = "UA in 'UA.pas',\n  UB in 'UB.pas',\n  UC in 'UC.pas'"
UA = UNI % ('UA', 'type\n  TPieza = class\n  public\n    function Vale: Integer;\n  end;', 'function TPieza.Vale: Integer;\nbegin\n  Result := 7;\nend;')
UC = UNI % ('UC', 'uses UB;\ntype\n  THija = class(TPieza)\n    F: TPieza;\n  end;\nfunction Cuenta(P: TPieza): Integer;',
     'function Cuenta(P: TPieza): Integer;\nvar\n  X: TPieza;\n  Y: UB.TPieza;\nbegin\n  X := TPieza.Create;\n  Y := UB.TPieza(X);\n  Result := Y.Vale + Ord(P is TPieza);\n  X.Free;\nend;')
P = PROG % ('P', US, 'var\n  Pz: UA.TPieza;\n', '  Pz := UA.TPieza.Create;\n  Writeln(Pz.Vale + Cuenta(Pz));')
def pon(n, ub, uc=UC, ua=UA, p=P, en=('App/UB.pas', 'TPieza = ', 'TPieza'), **k):
    CASOS[n] = dict(f={'App/P.dpr': p, 'App/UA.pas': ua, 'App/UB.pas': ub, 'App/UC.pas': uc}, en=en, nuevo='TFicha', **k)
UB = UNI % ('UB', 'uses UA;\ntype\n  TPieza = UA.TPieza;', '')
CLASE = ('App/UA.pas', 'TPieza = class', 'TPieza')
pon('ricas_a', UB); pon('ricas_c', UB, en=CLASE)
# el alias en dos lineas y con un comentario
UB2 = UNI % ('UB', 'uses UA;\ntype\n  TPieza = // la de UA\n    {fachada} UA.TPieza;', '')
pon('partido_a', UB2); pon('partido_c', UB2, en=CLASE)
# de un tipo de Delphi
UCR = UNI % ('UC', 'uses UB;\nfunction Cuenta: Integer;', 'function Cuenta: Integer;\nvar\n  L: TStringList;\nbegin\n  L := TStringList.Create;\n  L.Add(\'a\');\n  Result := L.Count;\n  L.Free;\nend;')
pon('rtl_a', UNI % ('UB', 'uses System.Classes;\ntype\n  TStringList = System.Classes.TStringList;', ''), uc=UCR, ua=UNI % ('UA', '', ''),
    p=PROG % ('P', US, '', '  Writeln(Cuenta);'), en=('App/UB.pas', 'TStringList = ', 'TStringList'))
# de una generica cerrada
UAG = UNI % ('UA', 'type\n  TPieza<T> = class\n  public\n    V: T;\n  end;', '')
UCG = UNI % ('UC', 'uses UB;\nfunction Cuenta: Integer;', 'function Cuenta: Integer;\nvar\n  X: TPieza;\nbegin\n  X := TPieza.Create;\n  X.V := 4;\n  Result := X.V;\n  X.Free;\nend;')
UBG = UNI % ('UB', 'uses UA;\ntype\n  TPieza = UA.TPieza<Integer>;', '')
PG = PROG % ('P', US, 'var\n  Pz: UA.TPieza<string>;\n', "  Pz := UA.TPieza<string>.Create;\n  Pz.V := 'a';\n  Writeln(Pz.V, Cuenta);")
pon('gen_a', UBG, uc=UCG, ua=UAG, p=PG); pon('gen_c', UBG, uc=UCG, ua=UAG, p=PG, en=('App/UA.pas', 'TPieza<T> = class', 'TPieza'))
# dos fachadas en cadena
P3 = PROG % ('P', US + ",\n  UD in 'UD.pas'", 'var\n  Pz: UA.TPieza;\n', '  Pz := UA.TPieza.Create;\n  Writeln(Pz.Vale + Cuenta(Pz) + Otra);')
UD = UNI % ('UD', 'uses UB;\ntype\n  TPieza = UB.TPieza;\nfunction Otra: Integer;', 'function Otra: Integer;\nvar\n  Z: TPieza;\nbegin\n  Z := TPieza.Create;\n  Result := Z.Vale;\n  Z.Free;\nend;')
for n, en in (('cadena_a', ('App/UB.pas', 'TPieza = ', 'TPieza')), ('cadena_c', CLASE), ('cadena_d', ('App/UD.pas', 'TPieza = ', 'TPieza'))):
    pon(n, UB, p=P3, en=en); CASOS[n]['f']['App/UD.pas'] = UD
# una clase que HEREDA de la homonima (interposer): NO es un alias, y dcc si las distingue
UBI = UNI % ('UB', 'uses UA;\ntype\n  TPieza = class(UA.TPieza)\n  end;', '')
PB = PROG % ('P', US, 'var\n  Pz: UA.TPieza;\n  Pb: UB.TPieza;\n', '  Pz := UA.TPieza.Create;\n  Pb := UB.TPieza.Create;\n  Writeln(Pz.Vale + Cuenta(Pb));')
pon('hereda_a', UBI, p=PB); pon('hereda_c', UBI, p=PB, en=CLASE)
UBT = UNI % ('UB', 'uses UA;\ntype\n  TPieza = type UA.TPieza;', '')
UCT = UC.replace('  Y := UB.TPieza(X);', '  Y := X;')
PT = PROG % ('P', US, 'var\n  Pz: UA.TPieza;\n', '  Pz := UA.TPieza.Create;\n  Writeln(Pz.Vale + Cuenta(nil));')
UCT = UNI % ('UC', 'uses UB;\nfunction Cuenta(P: TPieza): Integer;', 'function Cuenta(P: TPieza): Integer;\nvar\n  X: TPieza;\nbegin\n  X := P;\n  Result := Ord(X = nil);\nend;')
pon('tipo_a', UBT, uc=UCT, p=PT); pon('tipo_c', UBT, uc=UCT, p=PT, en=CLASE)
# el alias que solo se usa en DECLARACIONES: dcc no apunta ni donde se declara
UCS = UNI % ('UC', 'uses UB;\ntype\n  TCaja = record\n    F: TPieza;\n  end;\nfunction Cuenta(P: TPieza): Integer;', 'function Cuenta(P: TPieza): Integer;\nvar\n  X: TPieza;\n  Y: UB.TPieza;\nbegin\n  X := P;\n  Y := X;\n  Result := Y.Vale;\nend;')
pon('soltipo_a', UB, uc=UCS); pon('soltipo_c', UB, uc=UCS, en=CLASE)
UES = UNI % ('UEst', 'type\n  Estado = (Parado, Andando);\n  TMotor = class\n  private\n    FEstado: Estado;\n  public\n    property Estado: Estado read FEstado write FEstado;\n  end;', '')
CASOS['tipo_igual'] = dict(f={'App/P.dpr': PROG % ('P', "UEst in 'UEst.pas'", 'var\n  M: TMotor;\n  E: Estado;\n', '  M := TMotor.Create;\n  E := Andando;\n  M.Estado := E;\n  Writeln(Ord(M.Estado));'), 'App/UEst.pas': UES}, en=('App/UEst.pas', '    property Estado', 'Estado'), nuevo='Marcha')
CASOS['tipo_igual_t'] = dict(CASOS['tipo_igual'], en=('App/UEst.pas', '  Estado = (', 'Estado'))

# (el formato del banco: una lista, cada uno con su nombre)
CASOS = [dict(c, n=n, allroots=c.get('grupo', False)) for n, c in CASOS.items()]
