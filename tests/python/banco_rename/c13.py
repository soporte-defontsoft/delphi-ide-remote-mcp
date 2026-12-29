# -*- coding: utf-8 -*-
"""Unidades SUELTAS, sin proyecto en la jaula (revisor del motor de la 1.38). El programa que las juzga esta FUERA de
la jaula (@BASE@ es la carpeta del caso): el servidor no lo ve, y dcc lo compila."""
from c1 import uni
CASOS = []
def caso(n, f, en, nuevo, **k):
    CASOS.append(dict(n=n, f=f, en=en, nuevo=nuevo, **k))
def juez(n, cuerpo, usa="UTipos in '@BASE@\\App\\UTipos.pas', UUsa in '@BASE@\\App\\UUsa.pas'"):
    return {'../../juez_%s/P.dpr' % n: 'program P;\n{$APPTYPE CONSOLE}\nuses %s;\n%s\nend.\n' % (usa, cuerpo)}

# la local que dentro de un with es el campo de un tipo de la unidad de al lado: sin la carpeta de la unidad en los
# ajustes del motor, el Total del with pasaba por la local y el rename cambiaba lo que hacia, compilando
TIPOS = uni('UTipos', 'type\n  TFicha = class\n    Total: Integer;\n    Nombre: string;\n  end;', '')
caso('suelta_with', dict(juez('suelta_with', 'var\n  F: TFicha;\nbegin\n  F := TFicha.Create;\n  Llena(F);\n  Writeln(F.Total);'), **{
  'App/UTipos.pas': TIPOS,
  'App/UUsa.pas': uni('UUsa', 'procedure Llena(F: TFicha);', "procedure Llena(F: TFicha);\nvar\n  Total: Integer;\nbegin\n  Total := 7;\n  with F do\n  begin\n    Total := 3;\n    Nombre := 'x';\n  end;\n  Writeln(Total);\nend;\n", 'UTipos')}),
  ('App/UUsa.pas', 'Total: Integer', 'Total'), 'Parcial', sin_dproj=True, progs=[('../../juez_suelta_with/P.dpr', [])])

# el uso de algo de la unidad de al lado, dentro de una rutina del compilador (Writeln, Inc): el motor se inventaba
# su declaracion en el primer uso, y el rename se aplicaba a medias (la que lo declara se quedaba con el viejo)
SUMA = uni('UTipos', 'var\n  Conta: Integer;\n\nfunction Suma(A, B: Integer): Integer;', 'function Suma(A, B: Integer): Integer;\nbegin\n  Result := A + B;\nend;\n')
USA = uni('UUsa', 'procedure Uno;\nprocedure Dos;', 'procedure Uno;\nbegin\n  Writeln(Suma(1, 2));\n  Writeln(Suma(3, 4));\nend;\n\nprocedure Dos;\nbegin\n  Inc(Conta);\n  Inc(Conta);\n  Writeln(Suma(5, 6), Conta);\nend;\n', '', 'UTipos')
for n, (aguja, viejo, nuevo) in {'suelta_uso_en_writeln': ('Writeln(Suma(1', 'Suma', 'Sumar'), 'suelta_uso_en_inc': ('Inc(Conta', 'Conta', 'Cuenta')}.items():
    caso(n, dict(juez(n, 'begin\n  Uno;\n  Dos;'), **{'App/UTipos.pas': SUMA, 'App/UUsa.pas': USA}),
         ('App/UUsa.pas', aguja, viejo), nuevo, sin_dproj=True, progs=[('../../juez_%s/P.dpr' % n, [])])
