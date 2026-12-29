from c1 import prog, uni
CASOS = []
def caso(n, f, en, nuevo, **k):
    CASOS.append(dict(n=n, f=f, en=en, nuevo=nuevo, **k))
def uno(n, u, en, nuevo, cuerpo='  Writeln(Dame);', **k):
    caso(n, {'App/P.dpr': prog("U in 'U.pas'", cuerpo), 'App/U.pas': u}, ('App/U.pas',) + en, nuevo, **k)
SD = {'App/P.dpr': prog("UA in 'UA.pas', UB in '..\\Otra\\UB.pas'", '  Writeln(Dame, Suma);'),
  'App/UA.pas': uni('UA', 'function Suma: Integer;', 'function Suma: Integer;\nbegin\n  Result := 3;\nend;\n'),
  'Otra/UB.pas': uni('UB', 'function Dame: Integer;', 'function Dame: Integer;\nbegin\n  Result := Suma;\nend;\n', '', 'UA')}
caso('sin_dproj', SD, ('App/UA.pas', 'function Suma', 'Suma'), 'Total', sin_dproj=True, ver=1)
caso('sin_dproj_dpr', SD, ('App/P.dpr', 'Writeln(Dame, Suma', 'Suma'), 'Total', sin_dproj=True, ver=1)
import arnes as banco
def main_fuera(n, en, mas=''):
    f = dict(SD)
    f2 = {'Proy/P.dproj': banco.DPROJ % ('A0000000-0000-0000-0001-000000000001', '..\\App\\P.dpr', 'None', '.', '', '        <DCCReference Include="..\\App\\UA.pas"/>\r\n        <DCCReference Include="..\\Otra\\UB.pas"/>\r\n', 'Application', '..\\App\\P.dpr')}
    caso(n, f, en, 'Total', sin_dproj=True, f2=f2, ver=1)
main_fuera('main_en_otra_carpeta', ('App/UA.pas', 'function Suma', 'Suma'))
main_fuera('main_en_otra_carpeta_dpr', ('App/P.dpr', 'Writeln(Dame, Suma', 'Suma'))
main_fuera('main_en_otra_carpeta_ub', ('Otra/UB.pas', 'Result := Suma', 'Suma'))
# cuerpos mal cerrados
uno('ifdef_begin_doble', uni('U', 'function Dame: Integer;', '''procedure Uno;
{$IFDEF NUNCA}
var X: Integer;
begin
  X := 1;
{$ELSE}
begin
{$ENDIF}
end;

var
  Cuenta: Integer = 3;

procedure Dos;
begin
  Inc(Cuenta);
end;

function Dame: Integer;
begin
  Uno; Dos;
  Result := Cuenta;
end;
'''), ('Cuenta: Integer = 3', 'Cuenta'), 'Total', ver=1)
uno('ifdef_end_doble', uni('U', 'function Dame: Integer;', '''procedure Uno;
begin
  if ParamCount > 9 then
{$IFDEF NUNCA}
  begin
{$ENDIF}
    Writeln;
{$IFDEF NUNCA}
  end;
{$ENDIF}
end;

var
  Cuenta: Integer = 3;

function Dame: Integer;
begin
  Uno;
  Result := Cuenta;
end;
'''), ('Cuenta: Integer = 3', 'Cuenta'), 'Total', ver=1)
# una local con el nombre nuevo escrito solo en una rutina anidada de un .inc
caso('local_en_inc', {'App/P.dpr': prog("U in 'U.pas'", '  Writeln(Dame);'),
  'App/cuerpo.inc': '  Result := Suma * 2;\n',
  'App/U.pas': uni('U', 'function Dame: Integer;', 'function Dame: Integer;\nvar\n  Suma: Integer;\nbegin\n  Suma := 4;\n  {$I cuerpo.inc}\nend;\n')},
  ('App/U.pas', 'Suma: Integer', 'Suma'), 'Total', ver=1)
# un parametro con el cuerpo en un .inc
caso('param_en_inc', {'App/P.dpr': prog("U in 'U.pas'", '  Writeln(Dame(3));'),
  'App/cuerpo.inc': '  Result := Nivel * 2;\n',
  'App/U.pas': uni('U', 'function Dame(Nivel: Integer): Integer;', 'function Dame(Nivel: Integer): Integer;\nbegin\n  {$I cuerpo.inc}\nend;\n')},
  ('App/U.pas', 'function Dame(Nivel', 'Nivel'), 'Grado', ver=1)
# una local nombrada en una cadena de formato/asm? y una local que pasa a taparse con un miembro en un with
uno('local_a_nombre_usado_por_with', uni('U', 'function Dame: Integer;', "function Dame: Integer;\nvar\n  L: TStringList;\n  Cuantos: Integer;\nbegin\n  L := TStringList.Create;\n  L.Add('a');\n  Cuantos := 40;\n  with L do\n    Cuantos := Cuantos + 1;\n  Result := Cuantos;\nend;\n", 'System.Classes'), ('Cuantos: Integer', 'Cuantos'), 'Tag', ver=1)
