from c1 import prog, uni
CASOS = []
def caso(n, f, en, nuevo, **k):
    CASOS.append(dict(n=n, f=f, en=en, nuevo=nuevo, **k))
def uno(n, u, en, nuevo, cuerpo='  Writeln(Dame);', **k):
    caso(n, {'App/P.dpr': prog("U in 'U.pas'", cuerpo), 'App/U.pas': u}, ('App/U.pas',) + en, nuevo, **k)
uno('ole_real', uni('U', 'function Dame: Boolean;', "function Dame: Boolean;\nvar\n  FileSpec: string;\n  V: Variant;\nbegin\n  CoInitialize(nil);\n  FileSpec := 'C:\\Windows\\win.ini';\n  V := CreateOleObject('Scripting.FileSystemObject');\n  Result := V.FileExists(FileSpec := FileSpec);\nend;\n", 'System.Variants, System.Win.ComObj, Winapi.ActiveX'), ('FileSpec: string', 'FileSpec'), 'Ruta', ver=1)
# coste: un campo Key propio y 250 P.Key de un diccionario en una unidad larga
relleno = ''.join('procedure Relleno%d(A%d: Integer; const S: string);\nvar\n  L%d: Integer;\nbegin\n  L%d := A%d + Length(S);\n  if L%d > 3 then\n    Writeln(L%d);\nend;\n' % ((k,)*7) for k in range(700))
usos = ''.join('procedure Usa%d;\nbegin\n  for var P in D do\n    Writeln(P.Key, P.Key);\nend;\n' % k for k in range(125))
caso('coste_250', {'App/P.dpr': prog("UM in 'UM.pas', UG in 'UG.pas'", '  Writeln(1);'),
  'App/UM.pas': uni('UM', 'type\n  TMio = class\n    Key: Integer;\n  end;', ''),
  'App/UG.pas': uni('UG', 'var\n  D: TDictionary<string, Integer>;\nprocedure Nada;', relleno + usos + 'procedure Nada;\nbegin\nend;\n', 'System.Generics.Collections')},
  ('App/UM.pas', 'Key: Integer', 'Key'), 'Clave')
