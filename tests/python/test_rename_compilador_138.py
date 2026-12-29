# -*- coding: utf-8 -*-
"""1.38: el rename, con el COMPILADOR de juez y el project group de alcance (David, 24-dic-2026: "si el proyecto es
unico, lo compilo. Si el proyecto pertenece a un project group, compilo el project group. Y si hay algun problema con
el rename que he hecho, pues se quejara. Y lo que pasa en otra carpeta y en otro proyecto, a nosotros nos importa un
bledo. Es que el IDE hace lo mismo").

Antes de escribir se compila el proyecto en su sitio (dcc --lsif: de cada uso, a que declaracion va) y despues de
escribir, otra vez: lo que el compilador dice de nuevo se DICE (compilerFindings, RENAME-043) y nada se deshace.

  C1 uno bueno: aplicado, el compilador lo comprobo (RENAME-044) y el programa escribe lo mismo
  C2 uno que deja de compilar: aplicado, y la respuesta lleva el error del compilador con su fichero y su linea
  C3 uno que compila y hace otra cosa: aplicado, y dice el uso que ahora va a otra declaracion
  C4 un proyecto que ya no compilaba: se renombra como antes y lo dice (RENAME-045); nada del compilador
  C5 nada queda en el proyecto (ni .dcu, ni .exe, ni indice) ni en la casa del servidor
  C6 un include de fuera de las raices: el compilador no se lanza (la puerta del build) y su contenido no sale
  G1 dos proyectos de UN project group que comparten una unidad: se renombra en los dos y se compilan los dos
  G2 los mismos SIN grupo: solo el del fichero; el otro ni se toca ni se mira
  G3 allroots ya no es un parametro del rename
  C7 un campo que se llama como el parametro de un metodo de SU clase: cambia el campo y el parametro se queda en sus
     tres sitios. ROJO en la r13: RENAME-017 por la declaracion del parametro en la cabecera de la implementacion,
     que el motor resuelve a si misma y de la que dcc no apunta nada (el completo de Sonnet, 25-dic-2026)
  S1 una unidad que ningun proyecto compila: se renombra, lo dice (RENAME-040) y la respuesta no habla de "this
     project". ROJO en la r13: traia RENAME-037 (el parcial de Sonnet)
  D1 un metodo que un form ata: se niega (RENAME-019) y el aviso lleva la linea y lo que ata. ROJO en la r13: solo el
     fichero
  M1 un metodo con un tocayo en OTRA clase (una de su unidad a la que nadie llama, y una de otra unidad): se renombra
     y los otros se quedan. ROJO en la r14: RENAME-017 por la cabecera de la implementacion del otro, de la que dcc
     no apunta nada y que el motor resuelve a su declaracion en la clase, no a si misma (el parcial de Fable,
     25-dic-2026: "renaming a method works only while its name is unique among the methods of the project")
  M2 lo mismo con los metodos de dos helpers, usados los dos en UNA linea; M3, con el de una clase anidada y el de la
     de fuera

Uso:  python tests/python/test_rename_compilador_138.py [exe]
"""
import os
import re
import sys
import json
import glob
import mcp_cliente as mc
from mcp_cliente import check

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), 'banco_rename'))
import arnes

BASE = mc.carpeta('rename_compilador_138')
J = os.path.join(BASE, 'jail')
FUERA = os.path.join(BASE, 'fuera')
CASA = os.path.join(BASE, 'casa')
for d in (J, FUERA, CASA):
    os.makedirs(d)
s = mc.Stdio(mc.copia_exe(os.path.join(BASE, 'srv')), mc.entorno({'DELPHI_MCP_ROOTS': J, 'LOCALAPPDATA': CASA}),
             nombre='rename-compilador', t=240)

PROG = "program %s;\n{$APPTYPE CONSOLE}\nuses\n  %s;\nbegin\n%s\nend.\n"
UNI = "unit %s;\ninterface\n%s\nimplementation\n%s\nend.\n"
GRUPO = '''<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
    <PropertyGroup>
        <ProjectGuid>{B0000000-0000-0000-0000-000000000001}</ProjectGuid>
    </PropertyGroup>
    <ItemGroup>
%s    </ItemGroup>
    <ProjectExtensions>
        <Borland.Personality>Default.Personality.12</Borland.Personality>
        <Borland.ProjectType/>
        <BorlandProject>
            <Default.Personality.12/>
        </BorlandProject>
    </ProjectExtensions>
    <Import Project="$(BDS)\\Bin\\CodeGear.Group.Targets" Condition="Exists('$(BDS)\\Bin\\CodeGear.Group.Targets')"/>
</Project>
'''


def proyecto(nombre, ficheros, progs=(('App/P.dpr', []),)):
    """El caso NOMBRE en la jaula: sus ficheros y el .dproj de cada programa. -> su carpeta"""
    base = os.path.join(J, nombre)
    for r, t in ficheros.items():
        arnes.esc(os.path.join(base, *r.split('/')), t.replace('@FUERA@', FUERA))
    for rel, busca in progs:
        arnes.dproj(base, rel, busca)
    return base


def renombra(base, en, nuevo, modo='apply', **mas):
    r = s.call('delphi_rename_symbol', dict(arnes.donde(base, *en), newname=nuevo, mode=modo, **mas), t=200) or ''
    return (mc.como_json(r) or {}), r


def dicen(j):
    return ' | '.join('%s:%s %s' % (os.path.basename(h.get('path', h.get('file', ''))), h.get('line', ''), h.get('says', ''))
                      for h in j.get('compilerFindings', []))


UA = UNI % ('UA', 'function Suma(A, B: Integer): Integer;', 'function Suma(A, B: Integer): Integer;\nbegin\n  Result := A + B;\nend;')
try:
    arnes.DCC = os.path.join(mc.raiz_ide(s.call), 'bin', 'dcc64.exe')
    check('C0 preparacion: el dcc64 de la instalacion activa', os.path.isfile(arnes.DCC), arnes.DCC)

    # ---- C1: uno bueno
    b = proyecto('bueno', {'App/P.dpr': PROG % ('P', "UA in 'UA.pas',\n  UB in 'UB.pas'", '  Writeln(Doble(4));'), 'App/UA.pas': UA,
                           'App/UB.pas': UNI % ('UB', 'function Doble(N: Integer): Integer;', 'uses UA;\nfunction Doble(N: Integer): Integer;\nbegin\n  Result := Suma(N, N);\nend;')})
    antes = arnes.compila(b, 'App/P.dpr', [])[0]
    f0 = arnes.foto(b)
    j, r = renombra(b, ('App/UA.pas', 'function Suma', 'Suma'), 'Total')
    f1 = arnes.foto(b)
    despues = arnes.compila(b, 'App/P.dpr', [])[0]
    check('C1 uno bueno: aplicado, comprobado por el compilador (RENAME-044) y el programa escribe lo mismo',
          j.get('applied') is True and j.get('compilerChecked') is True and mc.es(j.get('compilerNote', ''), 'SN_RENAME_COMPILADO_FMT')
          and not j.get('compilerFindings') and antes == despues == '8', (antes, despues, r[:400]))
    # ---- C5: nada queda (con el de arriba)
    check('C5 en el proyecto solo cambian los ficheros renombrados: ni .dcu, ni .exe, ni indice',
          sorted(f0) == sorted(f1) and sorted(os.path.basename(p) for p in f1 if f0[p] != f1[p]) == ['UA.pas', 'UB.pas'],
          sorted(set(f1) ^ set(f0))[:6])
    # (la carpeta del juez cuelga de la del exe del servidor, <srv>\__delphi-temp\compila: se miraba bajo LOCALAPPDATA,
    # donde nunca escribe, y la comprobacion no podia salir roja - revisores rev5 y rev8 de la 1.38)
    suya = os.path.join(BASE, 'srv', '__delphi-temp', 'compila')
    sobras = glob.glob(os.path.join(suya, '*'))
    check('C5 ...ni en la casa del servidor: su carpeta de compilar existe y queda vacia',
          os.path.isdir(suya) and not sobras, (os.path.isdir(suya), sobras[:4]))

    # ---- C2: deja de compilar (el override de un virtual de la RTL: su nombre lo pone la RTL)
    b = proyecto('roto', {'App/P.dpr': PROG % ('P', "System.SysUtils,\n  UHilo in 'UHilo.pas'", '  with TMiHilo.Create(False) do Writeln(WaitFor);'),
                          'App/UHilo.pas': UNI % ('UHilo', 'uses System.Classes;\ntype\n  TMiHilo = class(TThread)\n  protected\n    procedure Execute; override;\n  end;',
                                                  'procedure TMiHilo.Execute;\nbegin\n  ReturnValue := 7;\nend;')})
    j, r = renombra(b, ('App/UHilo.pas', 'procedure Execute', 'Execute'), 'Ejecuta')
    check('C2 uno que deja de compilar: aplicado, y dice el error del compilador con su fichero y su linea (RENAME-043)',
          j.get('applied') is True and mc.es(j.get('note', ''), 'SN_RENAME_EL_COMPILADOR_FMT') and 'UHilo.pas' in dicen(j) and 'E2137' in dicen(j)
          and all(h.get('line', 0) > 0 for h in j.get('compilerFindings', [{}])), (dicen(j), r[:300]))
    check('C2 ...con solo errores, la nota ofrece cambiar esos sitios o renombrar de vuelta',
          bool(re.search(mc.patron_de_formato('SF_RENAME_SALIDA_DE_ERRORES'), j.get('note', '')))
          and not re.search(mc.patron_de_formato('SF_RENAME_SALIDA_DE_USOS'), j.get('note', '')), j.get('note', '')[:700])
    check('C2 ...y el proyecto, de verdad, ya no compila: lo que dice es cierto',
          'NO COMPILA' in arnes.compila(b, 'App/P.dpr', [])[0])

    # ---- C3: compila y hace otra cosa (el uses decide a quien se llama)
    b = proyecto('captura', {'App/P.dpr': PROG % ('P', "UA in 'UA.pas',\n  UB in 'UB.pas',\n  UC in 'UC.pas'", '  Writeln(Dame);'), 'App/UA.pas': UA,
                             'App/UB.pas': UNI % ('UB', 'function Total(A, B: Integer): Integer;', 'function Total(A, B: Integer): Integer;\nbegin\n  Result := A * B * 100;\nend;'),
                             'App/UC.pas': UNI % ('UC', 'function Dame: Integer;', 'uses UA, UB;\nfunction Dame: Integer;\nbegin\n  Result := Suma(2, 3);\nend;')})
    antes = arnes.compila(b, 'App/P.dpr', [])[0]
    j, r = renombra(b, ('App/UA.pas', 'function Suma', 'Suma'), 'Total')
    despues = arnes.compila(b, 'App/P.dpr', [])[0]
    check('C3 uno que compila y hace otra cosa (5 pasa a 600): aplicado, y dice el uso que ahora va a otra declaracion',
          j.get('applied') is True and (antes, despues) == ('5', '600') and 'went to' in dicen(j) and 'UC.pas' in dicen(j)
          and mc.es(j.get('note', ''), 'SN_RENAME_EL_COMPILADOR_FMT'), (antes, despues, dicen(j), r[:300]))
    # (ROJO en la r14: la nota ofrecia "or rename it back", y la vuelta contestaba verde con el programa en 600)
    check('C3 ...con un uso que cambio de declaracion, la nota NO ofrece renombrar de vuelta: dice que esos sitios se cambian a mano',
          bool(re.search(mc.patron_de_formato('SF_RENAME_SALIDA_DE_USOS'), j.get('note', '')))
          and not re.search(mc.patron_de_formato('SF_RENAME_SALIDA_DE_ERRORES'), j.get('note', '')), j.get('note', '')[:700])
    jv, rv = renombra(b, ('App/UA.pas', 'function Total', 'Total'), 'Suma')
    check('C3 ...y es verdad: la vuelta se aplica, deja el uso de UC.pas como esta, y el programa sigue escribiendo 600',
          jv.get('applied') is True and 'Result := Total(2, 3);' in open(os.path.join(b, 'App', 'UC.pas'), encoding='utf-8-sig').read()
          and arnes.compila(b, 'App/P.dpr', [])[0] == '600', rv[:500])

    # ---- C4: ya no compilaba
    b = proyecto('nocompila', {'App/P.dpr': PROG % ('P', "UA in 'UA.pas',\n  UX in 'UX.pas'", '  Writeln(Suma(1, 2));'), 'App/UA.pas': UA,
                               'App/UX.pas': UNI % ('UX', 'procedure Nada;', 'procedure Nada;\nbegin\n  EstoNoExiste(1);\nend;')})
    j, r = renombra(b, ('App/UA.pas', 'function Suma', 'Suma'), 'Total')
    avisos = ' '.join(j.get('warnings', []))
    check('C4 un proyecto que ya no compilaba: se renombra como antes y lo dice (RENAME-045, con el error que ya tenia)',
          j.get('applied') is True and j.get('compilerChecked') is False and mc.es(avisos, 'SN_RENAME_SIN_COMPILAR_FMT') and 'UX.pas(' in avisos  # (con su nombre de verdad: dcc lo dice en minusculas, y la r14 lo repetia asi)
          and not j.get('compilerFindings'), r[:500])

    # ---- C6: un include de fuera de las raices
    arnes.esc(os.path.join(FUERA, 'secreto.inc'), "const\n  CLAVE = 'SECRETO-48151623';\n")
    b = proyecto('fuera', {'App/P.dpr': PROG % ('P', "UA in 'UA.pas',\n  UI in 'UI.pas'", '  Writeln(Suma(1, 2));'), 'App/UA.pas': UA,
                           'App/UI.pas': UNI % ('UI', '', "{$I '@FUERA@\\secreto.inc'}")})
    j, r = renombra(b, ('App/UA.pas', 'function Suma', 'Suma'), 'Total')
    check('C6 un include de fuera de las raices: el compilador no se lanza (la puerta del build) y lo dice',
          j.get('compilerChecked') is False and mc.es(' '.join(j.get('warnings', [])), 'SN_RENAME_SIN_COMPILAR_FMT'), r[:500])
    check('C6 ...y nada de lo de fuera sale en la respuesta', mc.es(r, 'SN_RENAME_SIN_COMPILAR_FMT') and 'SECRETO' not in r and 'CLAVE' not in r, r[:300])

    # ---- G: dos proyectos que comparten una unidad
    def dos(nombre, con_grupo):
        b = proyecto(nombre, {
            'Comun/UC.pas': UNI % ('UC', 'function Comun(N: Integer): Integer;', 'function Comun(N: Integer): Integer;\nbegin\n  Result := N + 1;\nend;'),
            'Uno/P1.dpr': PROG % ('P1', "UC in '..\\Comun\\UC.pas',\n  U1 in 'U1.pas'", '  Writeln(De1);'),
            'Uno/U1.pas': UNI % ('U1', 'function De1: Integer;', 'uses UC;\nfunction De1: Integer;\nbegin\n  Result := Comun(1);\nend;'),
            'Dos/P2.dpr': PROG % ('P2', "UC in '..\\Comun\\UC.pas',\n  U2 in 'U2.pas'", '  Writeln(De2);'),
            'Dos/U2.pas': UNI % ('U2', 'function De2: Integer;', 'uses UC;\nfunction De2: Integer;\nbegin\n  Result := Comun(20);\nend;')},
            progs=(('Uno/P1.dpr', []), ('Dos/P2.dpr', [])))
        if con_grupo:
            arnes.esc(os.path.join(b, 'Los2.groupproj'), GRUPO % ''.join(
                '        <Projects Include="%s">\n            <Dependencies/>\n        </Projects>\n' % p for p in ('Uno\\P1.dproj', 'Dos\\P2.dproj')))
        return b

    b = dos('con_grupo', True)
    j, r = renombra(b, ('Uno/U1.pas', 'Comun(1)', 'Comun'), 'Compartida')
    u2 = open(os.path.join(b, 'Dos', 'U2.pas'), encoding='utf-8-sig').read()
    c1, c2 = arnes.compila(b, 'Uno/P1.dpr', [])[0], arnes.compila(b, 'Dos/P2.dpr', [])[0]
    check('G1 dos proyectos de UN project group: se renombra en los dos, y los dos siguen compilando',
          j.get('applied') is True and 'Compartida(20)' in u2 and (c1, c2) == ('2', '21'), (c1, c2, r[:400]))
    check('G1 ...y el compilador compilo los dos (RENAME-044 nombra los dos proyectos)',
          j.get('compilerChecked') is True and 'P1.dproj' in j.get('compilerNote', '') and 'P2.dproj' in j.get('compilerNote', ''),
          j.get('compilerNote', '')[:300])

    b = dos('sin_grupo', False)
    antes2 = open(os.path.join(b, 'Dos', 'U2.pas'), 'rb').read()
    j, r = renombra(b, ('Uno/U1.pas', 'Comun(1)', 'Comun'), 'Compartida')
    check('G2 los mismos SIN grupo: se renombra en el del fichero, y el otro proyecto ni se toca',
          j.get('applied') is True and open(os.path.join(b, 'Dos', 'U2.pas'), 'rb').read() == antes2
          and arnes.compila(b, 'Uno/P1.dpr', [])[0] == '2', r[:400])
    check('G2 ...y la respuesta dice su alcance: el proyecto y su grupo, nada mas (RENAME-037)',
          mc.es(j.get('otherProjectsNote', ''), 'SN_RENAME_SOLO_APLICADO') and 'P2' not in j.get('compilerNote', ''), (j.get('otherProjectsNote', ''), j.get('compilerNote', '')))

    # ---- G3: con project group, lo que NINGUNO del grupo compila no es de este rename (rev6 de la 1.38: ROJO contra la
    # version del commit 4b7a3a75, que lo negaba con RENAME-018, RENAME-017 y RENAME-019; sin grupo, y antes de la 1.38, no)
    b_de_g2 = b  # (lo que sigue a este caso es otra vez del de arriba)
    b = proyecto('grupo_y_lo_de_nadie', {
        'Uno/P1.dpr': PROG % ('P1', "UA in 'UA.pas'", '  Writeln(Total(1, 2));'),
        'Uno/UA.pas': UNI % ('UA', 'function Total(A, B: Integer): Integer;', 'function Total(A, B: Integer): Integer;\nbegin\n  Result := A + B;\nend;'),
        # nadie las compila: ni listadas ni en un search path
        'Uno/viejo/UCopia.pas': UNI % ('UCopia', 'function Total(A, B: Integer): Integer;',
                                       'function Total(A, B: Integer): Integer;\nbegin\n  Result := A - B;\nend;\nprocedure X;\nbegin\n  Total(1, 2);\nend;'),
        'Uno/viejo/USuelto.pas': UNI % ('USuelto', 'procedure Y;', 'uses UNoEsta;\nprocedure Y;\nbegin\n  Total(3, 4);\nend;'),
        # el otro del grupo no usa UA, y su form tiene un componente que se llama igual
        'Dos/P2.dpr': "program P2;\nuses\n  Vcl.Forms,\n  UForm in 'UForm.pas' {Form2};\nbegin\n  Application.Initialize;\n  Application.CreateForm(TForm2, Form2);\n  Application.Run;\nend.\n",
        'Dos/UForm.pas': 'unit UForm;\ninterface\nuses\n  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls;\ntype\n  TForm2 = class(TForm)\n    Total: TLabel;\n  end;\nvar\n  Form2: TForm2;\nimplementation\n{$R *.dfm}\nend.\n',
        'Dos/UForm.dfm': "object Form2: TForm2\n  Left = 0\n  Top = 0\n  Caption = 'Dos'\n  ClientHeight = 100\n  ClientWidth = 200\n  object Total: TLabel\n    Left = 8\n    Top = 8\n    Width = 30\n    Height = 15\n    Caption = 'x'\n  end\nend\n"},
        progs=(('Uno/P1.dpr', []),))
    arnes.dproj(b, 'Dos/P2.dpr', [], fw='VCL')
    arnes.esc(os.path.join(b, 'Los2.groupproj'), GRUPO % ''.join(
        '        <Projects Include="%s">\n            <Dependencies/>\n        </Projects>\n' % p for p in ('Uno\\P1.dproj', 'Dos\\P2.dproj')))
    de_nadie = [os.path.join(b, 'Uno', 'viejo', 'UCopia.pas'), os.path.join(b, 'Uno', 'viejo', 'USuelto.pas'), os.path.join(b, 'Dos', 'UForm.dfm')]
    como_estaban = [open(f, 'rb').read() for f in de_nadie]
    j, r = renombra(b, ('Uno/UA.pas', 'function Total', 'Total'), 'Monto')
    check('G3 con grupo: ni dos fuentes que nadie compila ni el form de otro proyecto del grupo (un componente que se llama igual) niegan el rename, ni cambian',
          j.get('applied') is True and not j.get('blockers') and [open(f, 'rb').read() for f in de_nadie] == como_estaban
          and arnes.compila(b, 'Uno/P1.dpr', [])[0] == '3', r[:700])
    check('G3 ...y los dos fuentes van dichos en otherFiles',
          sorted(os.path.basename(x) for x in j.get('otherFiles', [])) == ['UCopia.pas', 'USuelto.pas'], j.get('otherFiles'))
    b = b_de_g2

    # ---- G3: allroots ya no existe en el rename
    j, r = renombra(b, ('Uno/U1.pas', 'Compartida(1)', 'Compartida'), 'OtraVez', modo='preview', allroots=True)
    check('G3 allroots ya no es un parametro del rename: lo dice, y no renombra nada', 'allroots' in r and not j.get('applicable'), r[:300])

    # ---- C7: un campo que se llama como el parametro de un metodo de su clase
    UCAJA = UNI % ('UCaja', 'type\n  TCaja = class\n  private\n    Total: Integer;\n  public\n    procedure Sumar(Total: Integer);\n    function Leer: Integer;\n  end;',
                   'procedure TCaja.Sumar(Total: Integer);\nbegin\n  Self.Total := Self.Total + Total;\nend;\nfunction TCaja.Leer: Integer;\nbegin\n  Result := Total;\nend;')
    b = proyecto('campo', {'App/P.dpr': PROG % ('P', "UCaja in 'UCaja.pas'", '  with TCaja.Create do begin Sumar(3); Sumar(4); Writeln(Leer); end;'), 'App/UCaja.pas': UCAJA})
    antes = arnes.compila(b, 'App/P.dpr', [])[0]
    j, r = renombra(b, ('App/UCaja.pas', '    Total: Integer;', 'Total'), 'Acumulado')
    despues = arnes.compila(b, 'App/P.dpr', [])[0]
    t = open(os.path.join(b, 'App', 'UCaja.pas'), encoding='utf-8-sig').read()
    check('C7 un campo que se llama como el parametro de un metodo de su clase: aplicado, comprobado por el compilador, y el programa escribe lo mismo',
          j.get('applied') is True and j.get('compilerChecked') is True and antes == despues == '7', (antes, despues, r[:600]))
    check('C7 ...el parametro se queda en sus tres sitios (y se listan en lookalikes) y el campo cambia en los suyos',
          'procedure Sumar(Total: Integer);' in t and 'procedure TCaja.Sumar(Total: Integer);' in t
          and 'Self.Acumulado := Self.Acumulado + Total;' in t and 'Acumulado: Integer;' in t and 'Result := Acumulado;' in t
          and r.count('resolvedTo') == 3, (t[:500], r.count('resolvedTo')))

    # ---- M: un metodo con un tocayo en otra clase (lo normal en un proyecto: Load, Save, Clear...)
    UDOS = UNI % ('UDos', 'type\n  TA = class\n  public\n    function Dame: Integer;\n  end;\n  TB = class\n  public\n    function Dame: Integer;\n  end;',
                  'function TA.Dame: Integer;\nbegin\n  Result := 1;\nend;\nfunction TB.Dame: Integer;\nbegin\n  Result := 2;\nend;')
    UOTRA = UNI % ('UOtra', 'type\n  TC = class\n  public\n    function Dame: Integer;\n  end;\n  TFuera = class\n  public\n    type\n      TDentro = class\n      public\n        function Valor: Integer;\n      end;\n    function Valor: Integer;\n  end;\n'
                   '  TTextoHelper = record helper for string\n    function Doble: string;\n  end;\n  TEnteroHelper = record helper for Integer\n    function Doble: Integer;\n  end;',
                   'function TC.Dame: Integer;\nbegin\n  Result := 30;\nend;\nfunction TFuera.TDentro.Valor: Integer;\nbegin\n  Result := 500;\nend;\n'
                   'function TFuera.Valor: Integer;\nbegin\n  Result := 4000;\nend;\nfunction TTextoHelper.Doble: string;\nbegin\n  Result := Self + Self;\nend;\n'
                   'function TEnteroHelper.Doble: Integer;\nbegin\n  Result := Self * 2;\nend;')
    b = proyecto('tocayos', {'App/P.dpr': PROG % ('P', "UDos in 'UDos.pas',\n  UOtra in 'UOtra.pas'",
                                                  "  var S: string := 'ab';\n  var N: Integer := 4;\n"
                                                  "  Writeln(TA.Create.Dame + TC.Create.Dame + TFuera.TDentro.Create.Valor + TFuera.Create.Valor, S.Doble, N.Doble);"),
                             'App/UDos.pas': UDOS, 'App/UOtra.pas': UOTRA})
    antes = arnes.compila(b, 'App/P.dpr', [])[0]
    j, r = renombra(b, ('App/UDos.pas', 'function TA.Dame', 'Dame'), 'Toma')
    j2, r2 = renombra(b, ('App/UOtra.pas', 'function TTextoHelper.Doble', 'Doble'), 'Duplica')
    j3, r3 = renombra(b, ('App/UOtra.pas', 'function TFuera.TDentro.Valor', 'Valor'), 'Cifra')
    despues = arnes.compila(b, 'App/P.dpr', [])[0]
    t1 = open(os.path.join(b, 'App', 'UDos.pas'), encoding='utf-8-sig').read()
    t2 = open(os.path.join(b, 'App', 'UOtra.pas'), encoding='utf-8-sig').read()
    p = open(os.path.join(b, 'App', 'P.dpr'), encoding='utf-8-sig').read()
    check('M1 un metodo con un tocayo en otra clase (una de su unidad que nadie llama, otra de otra unidad): aplicado, comprobado por el compilador, y los otros se quedan',
          j.get('applied') is True and j.get('compilerChecked') is True and 'function TA.Toma: Integer;' in t1 and 'function TB.Dame: Integer;' in t1
          and t1.count('function Dame: Integer;') == 1 and 'function TC.Dame: Integer;' in t2 and 'TA.Create.Toma + TC.Create.Dame' in p, (r[:700], t1[:300]))
    check('M2 el metodo de un helper con un tocayo en otro helper, usados los dos en UNA linea: cambia solo el suyo',
          j2.get('applied') is True and j2.get('compilerChecked') is True and 'function TTextoHelper.Duplica: string;' in t2
          and 'function TEnteroHelper.Doble: Integer;' in t2 and 'S.Duplica, N.Doble' in p, (r2[:700], p[-160:]))
    check('M3 el metodo de una clase anidada con un tocayo en la de fuera: cambia solo el suyo',
          j3.get('applied') is True and j3.get('compilerChecked') is True and 'function TFuera.TDentro.Cifra: Integer;' in t2
          and 'function TFuera.Valor: Integer;' in t2 and 'TFuera.TDentro.Create.Cifra + TFuera.Create.Valor' in p, (r3[:700], p[-160:]))
    check('M ...y el programa escribe lo mismo que antes de los tres renombrados', antes == despues == '4531abab8', (antes, despues))

    # ---- S1: una unidad que ningun proyecto compila
    b = os.path.join(J, 'suelta')
    arnes.esc(os.path.join(b, 'ULibre.pas'), UNI % ('ULibre', 'function Tres(N: Integer): Integer;', 'function Tres(N: Integer): Integer;\nbegin\n  Result := N * 3;\nend;'))
    j, r = renombra(b, ('ULibre.pas', 'function Tres', 'Tres'), 'PorTres')
    check('S1 una unidad suelta: aplicado, lo dice (RENAME-040), y ni RENAME-035 ni RENAME-037: no hay proyecto del que hablar',
          j.get('applied') is True and any(mc.es(w, 'SN_RENAME_SIN_PROYECTO_FMT') for w in j.get('warnings', []))
          and 'otherProjectsNote' not in j and not mc.es(r, 'SN_RENAME_SOLO_APLICADO') and not mc.es(r, 'SN_RENAME_SOLO_SU_PROYECTO'), r[:600])

    # ---- S2: la suelta con un .dproj CERCA que no la compila, y que ademas no compila: ni se compila ese proyecto ni
    # se habla de su error (rev8 de la 1.38: ROJO contra el commit 4b7a3a75 - compilaba entero el proyecto de al lado
    # en cada preview y en cada apply, y RENAME-045 traia el error de un proyecto que no es el suyo)
    b = proyecto('suelta_con_vecino', {
        'App/P.dpr': PROG % ('P', "UA in 'UA.pas'", '  Writeln(Suma(1, 2));'),
        'App/UA.pas': UNI % ('UA', 'function Suma(A, B: Integer): Integer;',
                             'function Suma(A, B: Integer): Integer;\nbegin\n  EstoNoExiste(1);\n  Result := A + B;\nend;'),
        'App/sub/ULibre.pas': UNI % ('ULibre', 'function Tres(N: Integer): Integer;', 'function Tres(N: Integer): Integer;\nbegin\n  Result := N * 3;\nend;')})
    j, r = renombra(b, ('App/sub/ULibre.pas', 'function Tres', 'Tres'), 'PorTres')
    check('S2 una suelta con un proyecto cerca que no la compila (y que no compila): aplicado con RENAME-040, sin juez y sin el error del vecino',
          j.get('applied') is True and any(mc.es(w, 'SN_RENAME_SIN_PROYECTO_FMT') for w in j.get('warnings', []))
          and not mc.es(r, 'SN_RENAME_SIN_COMPILAR_FMT') and 'EstoNoExiste' not in r and 'compilerChecked' not in j, r[:700])

    # ---- S3: la unidad junto a su .dpr, usada sin "in", en un proyecto sin search path (el de delphi_create): ES de
    # su proyecto, que dcc la busca ahi (rev6 de la 1.38: ROJO contra la r14 - LSP-062 en diagnostics, LSP-064 en
    # references con un uso suyo confirmado en el .dpr, y el rename con RENAME-040 y RENAME-044 a la vez)
    d = os.path.join(J, 'junto_al_dpr', 'P')
    s.call('delphi_create', {'kind': 'project-console', 'name': 'P', 'dir': d}, t=120)
    arnes.esc(os.path.join(d, 'UA.pas'), UNI % ('UA', 'function Suma(A, B: Integer): Integer;',
                                                'function Suma(A, B: Integer): Integer;\nbegin\n  Result := A + B;\nend;'))
    arnes.esc(os.path.join(d, 'P.dpr'), 'program P;\n{$APPTYPE CONSOLE}\nuses\n  System.SysUtils,\n  UA;\nbegin\n  Writeln(Suma(1, 2));\nend.\n')
    sin_ruta = '<DCC_UnitSearchPath>' not in open(os.path.join(d, 'P.dproj'), encoding='utf-8-sig', errors='replace').read()
    rd = s.call('delphi_diagnostics', {'path': os.path.join(d, 'UA.pas')}, t=150) or ''
    rr = s.call('delphi_references', dict(arnes.donde(os.path.join(J, 'junto_al_dpr'), 'P/UA.pas', 'function Suma', 'Suma')), t=200) or ''
    j, r = renombra(os.path.join(J, 'junto_al_dpr'), ('P/UA.pas', 'function Suma', 'Suma'), 'Mas')
    check('S3 (el caso es el que es) el .dproj de delphi_create no trae search path', sin_ruta, 'trae uno')
    check('S3 la unidad junto a su .dpr, sin "in": es de su proyecto - ni LSP-062, ni LSP-064, ni RENAME-040 - y el compilador la juzga',
          not mc.es(rd, 'SN_DIAG_PROYECTO_CERCANO') and not mc.es(rr, 'SN_REFS_SIN_PROYECTO') and j.get('applied') is True
          and j.get('compilerChecked') is True and not mc.es(r, 'SN_RENAME_SIN_PROYECTO_FMT'), (rd[:200], rr[-300:], r[:500]))

    # ---- D1: un metodo que un form ata por su nombre
    b = proyecto('form', {'App/P.dpr': PROG % ('P', "UF in 'UF.pas'", '  Writeln(1);'),
                          'App/UF.pas': UNI % ('UF', 'uses System.Classes;\ntype\n  TF = class(TComponent)\n  published\n    procedure Pulsa(Sender: TObject);\n  end;',
                                               'procedure TF.Pulsa(Sender: TObject);\nbegin\nend;'),
                          'App/UF.dfm': 'object F: TF\n  object B: TButton\n    OnClick = Pulsa\n  end\nend\n'})
    j, r = renombra(b, ('App/UF.pas', 'procedure Pulsa', 'Pulsa'), 'Aprieta', modo='preview')
    check('D1 un metodo que un form ata: no aplicable (RENAME-019), y RENAME-005 dice su linea y lo que ata',
          not j.get('applicable') and any(mc.es(x, 'SR_RENAME_DESIGNER_FMT') for x in j.get('blockers', []))
          and any(mc.es(w, 'SN_RENAME_DESIGNER_HIT_FMT') and 'line 3 (OnClick = Pulsa)' in w for w in j.get('warnings', [])), r[:700])
finally:
    s.mata()

mc.borra(BASE)
mc.fin('1.38: el rename con el compilador y el project group')
