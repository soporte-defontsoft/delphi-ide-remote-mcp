# -*- coding: utf-8 -*-
r"""1.41: el disenador no deja escrito un form que ni el IDE abre ni un programa crea.

Cuatro fallos encontrados el 1-ene-2027 con operaciones al azar sobre los ejemplos del IDE y con la paleta entera:

  1. insert le escribia Position.X y Position.Y, que esa clase no publica: "Property Position.X does not exist" al crear
     el form (medido con un programa). La respuesta lo decia en su lint, y lo escribia igual.
  2. El lector del IDE no cargaba lo propuesto (un TargetControl dentro del propio TMultiView), y se tomaba por "no
     contesta": se escribia, con ok y con la frase dentro de una nota de otra cosa. Por seis puertas.
  3. insert de un TActionManager (VCL) no ponia en el uses la unidad de su estilo, que el IDE si pone: el programa
     compilaba y reventaba al crear el form (una violacion de acceso leyendo StyleName).
  4. lint avisaba, y set lo negaba, de una subpropiedad que dos descendientes publican con tipos distintos: cogia el
     primero (EnhancedCode de una respuesta de Indy: un texto en POP3, un objeto en SMTP).

    I1 insert de un TMultiView: sin Position, sin avisos de lint, y el lector del IDE lo carga entero
    I2 control: un TPanel si lleva su sitio
    N1..N5 set parent= de su TargetControl dentro de el, set TargetControl= de uno de dentro, de el mismo, por props y por
       items: DSGN-289 con lo que dijo el lector, y el form y su unidad como estaban
    C1 control: mover ese mismo control a otro sitio se escribe
    C2 control: en un form que YA no cargaba, un set de otra cosa no se niega por ello
    A1 insert de un TActionManager: la unidad de su estilo, en el uses, y el lector del IDE lo carga
    A2 ...y un TActionToolBar suelto, que tambien la necesita
    A3 control: un TActionList no la pide
    T1 un TActionManager con otro estilo de los de Delphi (XP Style): un set de otra cosa lo conserva, y lint limpio; T2
       ...y set StyleName lo pone
    T3 ...con uno que esta instalacion no tiene (Ribbon - Luna): se conserva, y el lint lo dice (DSGN-154). El arreglo
       de A1 traia uno solo, y el lector lo ponia en lugar de cualquier otro, callando (segundo lector de la 1.41)
    E1 insert de un TIdSMTPServer: lo que escribe el IDE pasa el lint; E2 ...y set pone su EnhancedCode.Subject
    E3 control: una subpropiedad que no publica ninguno se sigue negando (DSGN-087)

Rojo contra la 1.40.0: A1, A2, T1 (el lint), E1, E2, I1, N1, N2, N3, N4, N5 (y, por la Position de I1, los que miran si el form carga entero).

Uso:  python tests/python/test_no_se_abriria_141.py [exe]
"""
import os
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('no_se_abriria_141')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), con_render=True)
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='no-se-abriria-141', t=300)
F = os.path.join(JAIL, 'app', 'UMain.fmx')
U = F[:-4] + '.pas'


def disena(orden, **mas):
    return s.call('delphi_designer', dict(mas, command=orden, path=F))


def carga():
    """El lector del IDE carga el form entero: ni se para ni se salta nada."""
    j = mc.como_json(disena('preview'))
    return j.get('fidelity') is not None and not j.get('ignored')


def leidos():
    return open(F, 'rb').read(), open(U, 'rb').read()


def vuelve(a):
    open(F, 'wb').write(a[0])
    open(U, 'wb').write(a[1])


try:
    for fw, r in mc.espera_tablas(lambda tool, args, t=120: s.call(tool, args, t=t)):
        check('fixture: tabla del disenador %s lista' % fw, mc.tabla_lista(r), r[:200])
    r = s.call('delphi_create', {'kind': 'project-fmx', 'name': 'App', 'dir': os.path.join(JAIL, 'app')})
    check('fixture: el proyecto nace', os.path.exists(F), r[:200])
    r = disena('insert', classname='TMultiView', component='Menu')
    j = mc.como_json(r)
    check('I1 insert de un TMultiView: sin la Position que no publica, sin avisos, y el IDE lo carga entero. ROJO contra 1.40.0',
          j.get('inserted') == 'Menu' and not j.get('lint') and b'Position' not in leidos()[0] and carga(), r[:400])
    r = disena('insert', classname='TPanel', component='Panel')
    check('I2 control: un TPanel lleva su sitio', b'Position.X = 10' in leidos()[0] and carga(), r[:300])
    r = disena('insert', items=[{'classname': 'TLayout', 'component': 'Fondo'}, {'classname': 'TLayout', 'component': 'Otro'},
                                {'classname': 'TToolBar', 'component': 'Barra', 'parent': 'Menu'}])
    r += disena('set', component='Menu', prop='TargetControl', value='Fondo')
    SANO = leidos()
    check('fixture: el menu con su TargetControl fuera, y el form carga', b'TargetControl = Fondo' in SANO[0] and carga(), r[:300])
    for letra, que, args in (
            ('N1', 'set parent= de su TargetControl dentro de el', {'component': 'Fondo', 'parent': 'Barra'}),
            ('N2', 'TargetControl = uno de dentro', {'component': 'Menu', 'prop': 'TargetControl', 'value': 'Barra'}),
            ('N3', 'TargetControl = el mismo', {'component': 'Menu', 'prop': 'TargetControl', 'value': 'Menu'}),
            ('N4', 'lo mismo por props', {'component': 'Menu', 'props': 'TargetControl=Barra;Tag=3'}),
            ('N5', '...y por items', {'items': [{'component': 'Menu', 'prop': 'TargetControl', 'value': 'Barra'},
                                                {'component': 'Panel', 'prop': 'Tag', 'value': '3'}]})):
        r = disena('set', **args)
        check('%s %s: DSGN-289 con lo que dijo el lector, y nada escrito. ROJO contra 1.40.0' % (letra, que),
              mc.es(r, 'SR_DESIGNER_YA_NO_SE_ABRIRIA_FMT') and 'TMultiView' in r and leidos() == SANO, r[:500])
        vuelve(SANO)
    r = disena('set', component='Fondo', parent='Otro')
    check('C1 control: el mismo control, a otro sitio: escrito, y carga',
          mc.como_json(r).get('moved') == 'Fondo' and leidos()[0] != SANO[0] and carga(), r[:300])
    vuelve((SANO[0].replace(b'TargetControl = Fondo', b'TargetControl = Barra'), SANO[1]))
    check('fixture: un form que ya no carga', not carga())
    r = disena('set', component='Panel', prop='Tag', value='7')
    check('C2 control: en un form que ya no cargaba, un set de otra cosa se escribe', b'Tag = 7' in leidos()[0], r[:400])
    for letra, clase, pide in (('A1', 'TActionManager', True), ('A2', 'TActionToolBar', True), ('A3 control:', 'TActionList', False)):
        d = os.path.join(JAIL, clase)
        s.call('delphi_create', {'kind': 'project-vcl', 'name': 'App', 'dir': d})
        F = os.path.join(d, 'UMain.dfm')
        U = F[:-4] + '.pas'
        r = disena('insert', classname=clase, component='Uno')
        check('%s insert de un %s: %s, y carga%s' % (letra, clase, 'la unidad de su estilo en el uses' if pide else 'sin ella',
              '. ROJO contra 1.40.0' if pide else ''),
              mc.como_json(r).get('inserted') == 'Uno' and (b'Vcl.PlatformDefaultStyleActnCtrls' in leidos()[1]) == pide and carga(), r[:500])
    d = os.path.join(JAIL, 'estilos')
    s.call('delphi_create', {'kind': 'project-vcl', 'name': 'App', 'dir': d})
    F = os.path.join(d, 'UMain.dfm')
    U = F[:-4] + '.pas'
    disena('insert', classname='TActionManager', component='Acciones')
    con_el = leidos()[0]
    for letra, estilo, suyo in (('T1', 'XP Style', True), ('T3', 'Ribbon - Luna', False)):
        mc.escribe_bytes(F, con_el.replace(b"StyleName = 'Platform Default'", b"StyleName = '%s'" % estilo.encode()))
        habia = estilo.encode() in leidos()[0]
        l = disena('lint')
        r = disena('set', component='Acciones', prop='Left', value='99')
        check("%s un TActionManager con el estilo '%s': set de otra cosa lo conserva" % (letra, estilo), habia
              and b"StyleName = '%s'" % estilo.encode() in leidos()[0] and b'Left = 99' in leidos()[0], r[:500])
        check('%s ...y el lint: %s' % (letra, 'limpio. ROJO contra 1.40.0' if suyo else 'que no esta, sin darlo por bueno'),
              mc.abre(l, 'SN_DESIGNER_LINT_OK_FMT') if suyo else mc.abre(l, 'SN_DESIGNER_LINT_SIN_LECTOR_FMT') and estilo in l, l[:500])
    mc.escribe_bytes(F, con_el)
    r = disena('set', component='Acciones', prop='StyleName', value="'XP Style'")
    check('T2 set StyleName a otro de los de Delphi: escrito', b"StyleName = 'XP Style'" in leidos()[0] and carga(), r[:500])
    r = disena('insert', classname='TIdSMTPServer', component='Correo')
    l = disena('lint')
    check('E1 insert de un TIdSMTPServer: lo que escribe el IDE pasa el lint. ROJO contra 1.40.0',
          mc.como_json(r).get('inserted') == 'Correo' and b'EnhancedCode.Subject = 5' in leidos()[0] and mc.abre(l, 'SN_DESIGNER_LINT_OK_FMT'),
          l[:500])
    r = disena('set', component='Correo', prop='ReplyUnknownCommand.EnhancedCode.Subject', value='7')
    check('E2 ...y set lo cambia. ROJO contra 1.40.0', b'EnhancedCode.Subject = 7' in leidos()[0] and carga(), r[:400])
    r = disena('set', component='Correo', prop='ReplyUnknownCommand.NoExiste', value='7')
    check('E3 control: lo que no publica ninguno, negado', mc.es(r, 'SR_DESIGNER_SET_INVALIDO_FMT'), r[:400])
finally:
    s.cierra()
mc.fin('no se abriria 1.41')
