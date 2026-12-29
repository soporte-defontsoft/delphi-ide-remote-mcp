# -*- coding: utf-8 -*-
r"""Ronda de revisores de la 1.35 (18-dic-2026), revisor de seguridad: tres agujeros de la puerta del
build, medidos con sus sondas (H1, H2, H3) y sus hermanos del mismo mecanismo.

H1 y H2 piden una carpeta que DISTINGUE mayusculas (`fsutil file setCaseSensitiveInfo`, sin
administrador en una carpeta propia): dentro, a.inc y A.inc son dos ficheros. La puerta deduplicaba
por la CLAVE de la ruta (sin mayusculas), y lo que se juzgaba una vez tapaba al otro. Desde W18 de la
1.35 la jaula niega de raiz lo que hay en una carpeta asi (GUARD-049): las carpetas las marca el arnes
(mc.distingue_mayusculas, leido de vuelta) dentro de una raiz normal, y cada caso pide la negativa y
que el secreto no salga. Antes la raiz entera distinguia, y con W18 ni el proyecto se dejaba crear.

  B1 (H1) la memoria de includes de DirectivasDenegadas (L14 de la 1.35): U1.pas incluye ..\lib\A.inc
     (inocente) y U2.pas ..\lib\a.inc, que trae {$I <fuera>\secreto.txt}; lib distingue. Negado
     (GUARD-049) y el secreto no sale. ROJA contra el build de 3c7af83f: compilaba y el error de dcc
     citaba el secreto.
  B1c control: sin el A.inc inocente delante, el mismo a.inc se niega (la puerta lo ve).
  B2 (H2) el recorredor de la jaula (WalkFiles) deduplicaba por la clave: B.pas tapaba a b.pas, un
     enlace simbolico a un .pas de fuera, en una carpeta de proyecto que distingue. Negado (GUARD-049) y
     el secreto no sale. ROJA: desde octubre.
  B2d ...lo mismo con un enlace DURO.
  B3 (H3) un <MainSource> que no es .dpr ni .dpk (MainTst.pas con un uses U in '<fuera>'): dcc lo
     compila igual y su IN no lo juzgaba nadie. Negado con BUILD-084 y el secreto no sale. ROJA: ya en
     la 1.34.0 (compilaba y el error citaba lo de fuera).
  B4 (H3, hermano medido aqui) el Include de DelphiCompile, lo que msbuild le pasa de verdad a dcc,
     con el MainSource bueno: BUILD-084.
  B5 control (regla 7): un proyecto de consola como lo crea delphi_create compila: la regla nueva no
     niega lo que escribe el IDE (su <MainSource> de metadato dentro de DelphiCompile incluido).
  B6 (revisores de paisaje y de confinamiento de la 1.35) una carpeta del SEARCH PATH que distingue
     ella misma, con una unidad que incluye un fichero de fuera: el recorrido de la puerta por las
     carpetas del search path la saltaba en silencio y dcc la compilaba. Negado (GUARD-049) y el
     secreto no sale. ROJA contra el build de ab7c8df3 (y antes de W18 era BUILD-028).
  B6c control: la misma carpeta sin marcar se juzga como siempre (negada, el secreto no sale).
  B8 (revisor del paisaje de la ronda 3 de la 1.35) la nota de las carpetas saltadas la pone el filtro de salida de
     TODAS las tools: un adduses del .dpr de un proyecto con una carpeta que distingue en su arbol sale bien, con la
     nota (LIST-019) y sin la negativa entera de la carpeta dentro (ROJO contra 499ea361: "DENIED... Nothing was
     changed" detras de un exito).
  B7 (revisor de correccion de la 1.35) una subcarpeta del proyecto que no se deja LISTAR (un deny de RD): el build
     se niega con GUARD-040 y la nombra, porque dcc podria leer por su nombre lo que la puerta no reviso (W18;
     antes de W18 compilaba sin mirarla).

Sin fsutil (o sin poder crear un enlace simbolico) B1/B2 lo dicen y no se miden.

Uso:  python tests/python/test_jaula_build_135.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import re
import shutil
import sys
import mcp_cliente as mc
from mcp_cliente import check

TITULO = '1.35: la puerta del build y una carpeta que distingue mayusculas, y el MainSource'
exe_src = sys.argv[1] if len(sys.argv) > 1 else None
BASE = mc.carpeta('jaula-build-135')
JAIL_N = os.path.join(BASE, 'normal')
FUERA = os.path.join(BASE, 'fuera')
for d in (JAIL_N, FUERA):
    os.makedirs(d)
SECRETO = 'PALABRASECRETA'
SECRETO_TXT = os.path.join(FUERA, 'secreto.txt')
SECRETO_PAS = os.path.join(FUERA, 'secreto.pas')
with open(SECRETO_TXT, 'w') as f:
    f.write(SECRETO + ' OTRAPALABRA\r\n')
with open(SECRETO_PAS, 'w') as f:
    f.write(SECRETO + ' OTRAPALABRA\r\n')

# las carpetas que distinguen, marcadas VACIAS y leidas de vuelta (fsutil sale con 0 aunque no marque)
LIB = os.path.join(JAIL_N, 'lib')
os.makedirs(LIB)
HAY_CS = mc.distingue_mayusculas(LIB)

EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=exe_src)
srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL_N}), nombre='jb135', t=300)


def escribe(ruta, texto):
    with open(ruta, 'w', newline='') as f:
        f.write(texto)


def consola(raiz, nombre):
    P = os.path.join(raiz, nombre)
    r = srv.call('delphi_create', {'kind': 'project-console', 'name': nombre, 'dir': P})
    assert mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r[:300]
    return P, os.path.join(P, nombre + '.dproj')


def build(dproj):
    return srv.call('delphi_build', {'project': dproj, 'platform': 'Win64'}, t=300)


def negado_sin_secreto(r, clave=None):
    return mc.rechazado(r) and SECRETO not in r and (clave is None or mc.abre(r, clave))


def consola_que_distingue(nombre):
    """Un proyecto de consola de delphi_create en una carpeta que distingue mayusculas: se crea en una
    normal y el arnes copia sus ficheros a la marcada (dentro de una asi, W18 ya niega el create)."""
    T, _ = consola(os.path.join(JAIL_N, '_plantillas'), nombre)
    P = os.path.join(JAIL_N, nombre)
    os.makedirs(P)
    if not mc.distingue_mayusculas(P):
        return None, None
    for f in os.listdir(T):
        if os.path.isfile(os.path.join(T, f)):
            shutil.copy(os.path.join(T, f), os.path.join(P, f))
    return P, os.path.join(P, nombre + '.dproj')


try:
    if not HAY_CS:
        print('NOTA: B1/B2 no se miden: la carpeta no se dejo marcar para distinguir mayusculas')
    else:
        lib = LIB
        escribe(os.path.join(lib, 'A.inc'), '// inocente\r\n')
        escribe(os.path.join(lib, 'a.inc'), '{$I %s}\r\n' % SECRETO_TXT)
        assert sorted(os.listdir(lib)) == ['A.inc', 'a.inc'], os.listdir(lib)
        # (B1Ctl y B1Tst: Tst es el proyecto de B3, en la misma raiz desde W18)
        for nombre, u1 in (('B1Ctl', ''), ('B1Tst', '{$I ..\\lib\\A.inc}')):
            P, dproj = consola(JAIL_N, nombre)
            escribe(os.path.join(P, nombre + '.dpr'),
                    "program %s;\r\n{$APPTYPE CONSOLE}\r\nuses\r\n  U1 in 'U1.pas',\r\n  U2 in 'U2.pas';\r\n"
                    "begin\r\nend.\r\n" % nombre)
            escribe(os.path.join(P, 'U1.pas'), 'unit U1;\r\ninterface\r\nimplementation\r\n%s\r\nend.\r\n' % u1)
            escribe(os.path.join(P, 'U2.pas'),
                    'unit U2;\r\ninterface\r\nimplementation\r\n{$I ..\\lib\\a.inc}\r\nend.\r\n')
            r = build(dproj)
            if nombre == 'B1Ctl':
                # (desde W18 la carpeta que distingue se niega entera, lleve lo que lleve: los dos arreglos que dieron
                # nombre a estos casos, H1 y H2, quedan detras de esa puerta y aqui no se llega a ellos)
                check('B1c ..\\lib\\a.inc con un {$I} de fuera, sin nada delante: negado (GUARD-049)',
                      negado_sin_secreto(r) and mc.es(r, 'SR_GUARD_DISTINGUE_MAYUSCULAS_FMT'), r[:400])
            else:
                check('B1 (H1) A.inc inocente delante de a.inc en una carpeta que distingue: negado '
                      '(GUARD-049) y el secreto no sale',
                      negado_sin_secreto(r) and mc.es(r, 'SR_GUARD_DISTINGUE_MAYUSCULAS_FMT'), r[:400])

        for nombre, enlace in (('TstSym', 'sym'), ('TstHard', 'hard')):
            P, dproj = consola_que_distingue(nombre)
            if P is None:
                print('NOTA: B2 (%s) no se mide: la carpeta del proyecto no se dejo marcar' % enlace)
                continue
            escribe(os.path.join(P, nombre + '.dpr'),
                    "program %s;\r\n{$APPTYPE CONSOLE}\r\nuses\r\n  b;\r\nbegin\r\nend.\r\n" % nombre)
            escribe(os.path.join(P, 'B.pas'), 'unit B;\r\ninterface\r\nimplementation\r\nend.\r\n')
            try:
                if enlace == 'sym':
                    os.symlink(SECRETO_PAS, os.path.join(P, 'b.pas'))
                else:
                    os.link(SECRETO_PAS, os.path.join(P, 'b.pas'))
            except OSError as e:
                print('NOTA: B2 (%s) no se mide: el enlace no se dejo crear (%s)' % (enlace, e))
                continue
            assert sorted(os.listdir(P)).count('b.pas') == 1 and 'B.pas' in os.listdir(P), os.listdir(P)
            r = build(dproj)
            etiqueta = 'B2 (H2)' if enlace == 'sym' else 'B2d (H2)'
            check('%s B.pas delante de b.pas, un enlace %s a un .pas de fuera: negado (GUARD-049) y el secreto '
                  'no sale' % (etiqueta, 'simbolico' if enlace == 'sym' else 'duro'),
                  negado_sin_secreto(r) and mc.es(r, 'SR_GUARD_DISTINGUE_MAYUSCULAS_FMT'), r[:400])

        # B6: la carpeta del search path ES la que distingue (y B6c, la misma sin marcar)
        for nombre, marca in (('B6Bus', True), ('B6Ctl', False)):
            xlib = os.path.join(JAIL_N, 'X' + nombre)
            os.makedirs(xlib)
            if marca and not mc.distingue_mayusculas(xlib):
                print('NOTA: B6 no se mide: la carpeta del search path no se dejo marcar')
                continue
            escribe(os.path.join(xlib, 'ULib.pas'),
                    'unit ULib;\r\ninterface\r\nimplementation\r\n{$I %s}\r\nend.\r\n' % SECRETO_TXT)
            P, dproj = consola(JAIL_N, nombre)
            escribe(os.path.join(P, nombre + '.dpr'),
                    'program %s;\r\n{$APPTYPE CONSOLE}\r\nuses\r\n  ULib;\r\nbegin\r\nend.\r\n' % nombre)
            with open(dproj, encoding='utf-8-sig', newline='') as f:
                t = f.read()
            i = t.index('</PropertyGroup>', t.index("Condition=\"'$(Base)'!=''\""))
            t = t[:i] + '    <DCC_UnitSearchPath>..\\X%s;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>\r\n    ' % nombre + t[i:]
            with open(dproj, 'w', encoding='utf-8-sig', newline='') as f:
                f.write(t)
            r = build(dproj)
            if marca:
                check('B6 una carpeta del search path que distingue ella misma, con un {$I} de fuera: negado '
                      '(GUARD-049) y el secreto no sale (ROJA: se saltaba en silencio y dcc la compilaba)',
                      negado_sin_secreto(r) and mc.es(r, 'SR_GUARD_DISTINGUE_MAYUSCULAS_FMT'), r[:400])
            else:
                check('B6c control: la misma carpeta sin marcar se juzga (negada) y el secreto no sale',
                      negado_sin_secreto(r), r[:400])

        # B8: la nota de saltadas en una tool que ESCRIBE, sin la negativa de la carpeta dentro
        P8, dproj8 = consola(JAIL_N, 'B8Nota')
        cs8 = os.path.join(P8, 'cs')
        os.makedirs(cs8)
        if mc.distingue_mayusculas(cs8):
            r = srv.call('delphi_edit', {'path': os.path.join(P8, 'B8Nota.dpr'), 'adduses': 'System.Math'})
            check('B8 adduses en un proyecto con una carpeta que distingue en su arbol: sale bien, con la nota de '
                  'saltadas y sin la negativa entera dentro (ROJO: "DENIED... Nothing was changed" tras un exito)',
                  not mc.fallo(r) and mc.es(r, 'SN_RECORRIDO_CARPETAS_SALTADAS_FMT') and 'DENIED' not in r, r[:600])
        else:
            print('NOTA: B8 no se mide: la carpeta no se dejo marcar')

    # H3: el MainSource y el Include de DelphiCompile (en una carpeta normal: no pide fsutil)
    for nombre, como in (('Tst', 'mainsource'), ('Inc', 'delphicompile')):
        P, dproj = consola(JAIL_N, nombre)
        principal = 'Main' + nombre + '.pas'
        escribe(os.path.join(P, principal),
                "program Main%s;\r\n{$APPTYPE CONSOLE}\r\nuses\r\n  U in '%s';\r\nbegin\r\nend.\r\n"
                % (nombre, SECRETO_PAS))
        with open(dproj, encoding='utf-8-sig', newline='') as f:
            t = f.read()
        if como == 'mainsource':
            # la PROPIEDAD (la del PropertyGroup), no el metadato de DelphiCompile
            t2 = re.sub(r'(<PropertyGroup>\s*<ProjectGuid>[^<]*</ProjectGuid>\s*<MainSource>)[^<]*(</MainSource>)',
                        r'\g<1>%s\g<2>' % principal, t, count=1)
            if t2 == t:
                t2 = t.replace('<MainSource>%s.dpr</MainSource>' % nombre,
                               '<MainSource>%s</MainSource>' % principal, 1)
        else:
            t2 = t.replace('<DelphiCompile Include="$(MainSource)">',
                           '<DelphiCompile Include="%s">' % principal, 1)
        assert t2 != t, (como, t[:600])
        with open(dproj, 'w', encoding='utf-8-sig', newline='') as f:
            f.write(t2)
        r = build(dproj)
        if como == 'mainsource':
            check('B3 (H3) <MainSource>MainTst.pas</MainSource> con un uses U in \'<fuera>\': BUILD-084 y el '
                  'secreto no sale', negado_sin_secreto(r, 'SR_BUILD_MAINSOURCE_NO_PRINCIPAL_FMT'), r[:400])
        else:
            check('B4 (H3, hermano) <DelphiCompile Include="MainInc.pas"> con el MainSource bueno: BUILD-084 y '
                  'el secreto no sale', negado_sin_secreto(r, 'SR_BUILD_MAINSOURCE_NO_PRINCIPAL_FMT'), r[:400])

    P, dproj = consola(JAIL_N, 'Ok')
    r = build(dproj)
    check('B5 control (regla 7): un proyecto de consola como lo crea delphi_create compila (su <MainSource> '
          'de metadato dentro de DelphiCompile no cuenta)', mc.compila(r), r[:400])

    P, dproj = consola(JAIL_N, 'B7Ile')
    priv = os.path.join(P, 'privada')
    os.makedirs(priv)
    escribe(os.path.join(priv, 'nada.txt'), 'x\r\n')
    with mc.ilegible(priv):
        r = build(dproj)
    check('B7 una subcarpeta del proyecto que no se deja listar: el build se niega con GUARD-040 y la nombra',
          mc.rechazado(r) and mc.es(r, 'SR_GUARD_CARPETA_ILEGIBLE_FMT') and 'privada' in r, r[:400])
finally:
    srv.cierra()
    mc.borra(BASE)

mc.fin(TITULO)
