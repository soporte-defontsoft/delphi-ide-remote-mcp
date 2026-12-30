# -*- coding: utf-8 -*-
"""V173a y V173c (1.23.1): ni el motor ni el ayudante del IDE corren con el
cerrojo de escritura del servidor cogido (EnterFileEdit, uno por proceso).

V173a: tras un delphi_edit de un .fmx, el lint que corre DENTRO del cerrojo
(Lsp.JuicioDeForms.DesignerLint) juzgaba la clase raiz por su cadena de ancestros y,
con la base del usuario en otra unidad, arrancaba el motor (Lsp.Herencia):
un textedit de OTRO fichero esperaba (medido contra 13f78f3: 1,86 s de los 2,60
del edit, con el motor frio). La regla "con el cerrojo, sin motor" vivia en
cada llamador (AConMotor) y dos jueces del lint no la pasaban; ahora el lint,
con el cerrojo cogido, veda el motor entero (Lsp.JuicioDeForms.LintDeForm:
VedaElMotor). Quien necesita el motor para decidir lo que escribe (add-unit,
el rename de una unidad) no esta vedado: test_raiz_de_diseno_1202.

V173c: delphi_designer set simple, props y Name juzgaban con el cerrojo de la
tool (el ayudante del IDE, el motor de los heredados); ahora cogen el cerrojo
solo para leer y para escribir (AbreFormParaJuzgar), como insert.

  Q1 (V173a) A edita UMain.fmx (TFormMain = class(TBaseForm), la base en UBase),
     motor FRIO; B, medio segundo despues, escribe un .txt: B no espera a A
  Q2 (V173c) A renombra Button1 (set Name: los heredados los dice el motor),
     motor FRIO; B no espera a A
  Q3 (V173c) A pone Position.X de Button1 (set simple: el ayudante del IDE),
     servidor nuevo; B no espera a A
  Q4 (control) el rename sigue preguntando al motor, ahora FUERA del cerrojo:
     un nombre que la base ya publica (Heredado1) se niega (DSGN-NOMBRE_OCUPADO)
  Q5 (V177) delphi_config add-unit de un data module cuya base esta en OTRA
     unidad (lo que es su raiz lo dice la cadena, por el motor), motor FRIO: B no
     espera a A (medido contra 7d0416d: 1,91 s de 2,33), y se registra como el
     data module que es ({Datos: TDataModule}: test_raiz_de_diseno_1202 P1)
  Q6 (V177) fix-references de ese data module, movido a mano, que el .dproj YA
     registra (su DesignClass: el juez contesta por el registro, sin motor),
     motor FRIO: ni A arranca el motor ni B espera (medido contra el primer
     V177, que lo juzgaba antes por la cadena siempre y con el cerrojo de
     ArreglaReferencias cogido: A 2,34 s, B 1,87; 7d0416d: A 0,13, B 0,02)
  Q7 (V177) el mismo fix-references con la unidad SIN registro de designer en el
     .dproj (el juez va a la cadena, el motor), motor FRIO: B no espera a A, y
     se re-apunta como el data module que es
  Q8 (K5 de la 1.31.1) add-unit de una .pas SIN designer bajo una raiz ANCHA
     (8.420 carpetas en la banda de tres niveles bajo el borde): el registro del
     IDE en los otros proyectos (ProjectsUsingUnit, la subida entera) se buscaba
     dos veces, fuera del cerrojo (PrejuzgaRaiz, que lo tiraba) y DENTRO, para una
     unidad que no lo usa. B escribe otro fichero una y otra vez mientras A dura:
     ninguna B espera a A (ROJO contra 1.31.0)

Cada caso con un servidor recien lanzado (el motor frio es el que tarda), y con
muchas B seguidas mientras A dura (con_muchas_b): se mira la peor. Con una B sola,
medio segundo despues, Q2, Q5 y Q7 dejaron de medir el dia que A bajo del segundo.
Donde lo que tarda es el motor, se comprueba que arranco: sin el no se mide nada.

Uso:  python tests/python/test_cerrojo_motor_v173.py [ruta-al-exe]
"""
import os, sys, threading, time
import mcp_cliente as mc
from mcp_cliente import check

exe_src = sys.argv[1] if len(sys.argv) > 1 else None
TOKEN = 'cerrojo-motor-v173'
B_DELAY = 0.5      # Q6: B entra cuando A ya tiene (o tenia) el cerrojo
RESTO_DE_A = 0.5  # Q6: lo que a A le puede quedar entonces sin que cuente; con el motor dentro del cerrojo eran 1,84 s

WORK = mc.carpeta('cerrojo-motor-v173')
JAIL = os.path.join(WORK, 'jaula')
os.makedirs(JAIL)
EXE = mc.copia_exe(WORK, src=exe_src, con_render=True, con_conversor=True)
with open(os.path.join(WORK, 'settings.ini'), 'w') as f:
    f.write('[Workspace.Bateria]\nToken=%s\nRoots=%s\n' % (TOKEN, JAIL))
TXT = os.path.join(JAIL, 'notas.txt')
P = os.path.join(JAIL, 'Ficha')
PAS = os.path.join(P, 'UMain.pas')
FMX = os.path.join(P, 'UMain.fmx')
# la base del usuario, de solo codigo y en OTRA unidad, con un componente publicado
BASE_PAS = ('unit UBase;\r\n\r\ninterface\r\n\r\nuses\r\n  System.Classes, FMX.Forms, FMX.StdCtrls;\r\n\r\n'
            'type\r\n  TBaseForm = class(TForm)\r\n    Heredado1: TButton;\r\n  end;\r\n\r\n'
            'implementation\r\n\r\nend.\r\n')


def servidor():
    port = mc.puerto_libre()
    proc = mc.lanza_http(EXE, port, mc.entorno({'DELPHI_MCP_BIND_IP': '127.0.0.1'}))
    cli = mc.Http(port, TOKEN, t=300)
    cli.session('cerrojo-motor')
    for fw, r in mc.espera_tablas(cli.call):
        assert mc.tabla_lista(r), (fw, r[:200])
    return proc, cli


def con_muchas_b(a):
    """A por un servidor NUEVO, y mientras dura, escrituras de otro fichero una detras de otra: con algo lento dentro
    del cerrojo, la que entra con el cogido espera casi todo lo que A dura. Antes de A, B sola dos veces: la primera de
    un servidor nuevo tarda por su cuenta. Devuelve (lo que contesto A, lo que tardo, las B, B sola, motores, fallos)."""
    open(TXT, 'wb').write(b'a0\r\nb0\r\n')
    proc, cli = servidor()
    res, tiempos, fallos = {}, [], []

    def una_b(letra, n):
        t = time.time()
        r = cli.call('delphi_textedit', {'path': TXT, 'old': '%s%d' % (letra, n), 'new': '%s%d' % (letra, n + 1)}, 300)
        if mc.fallo(r):
            fallos.append(r[:200])
        return time.time() - t

    def lanza_a():
        t = time.time()
        res['r'] = cli.call(*a)
        res['t'] = time.time() - t
    try:
        solas = [una_b('a', n) for n in range(2)]
        antes = mc.hijos_lsp(proc.pid)
        hilo = threading.Thread(target=lanza_a)
        hilo.start()
        while not tiempos or hilo.is_alive():
            time.sleep(0.02)
            tiempos.append(una_b('b', len(tiempos)))
        hilo.join(600)
        motores = len(set(mc.hijos_lsp(proc.pid)) - set(antes))
    finally:
        proc.kill()
    if ('b%d' % len(tiempos)).encode() not in open(TXT, 'rb').read():
        fallos.append('la ultima B no esta en el fichero')
    return res.get('r', ''), res.get('t', 0), tiempos, solas, motores, fallos


def no_espera(clave, que, a, escrito, con_motor=True):
    """Ninguna B espero a A. escrito(ra) dice si A hizo lo suyo."""
    ra, a_t, bs, solas, motores, fallos = con_muchas_b(a)
    print('  (%s: A tardo %.2f s y arranco %d motores; B sola %s s; %d B a la vez, la peor %.2f s)'
          % (clave, a_t, motores, '/'.join('%.2f' % x for x in solas), len(bs), max(bs)))
    check('%s preparacion: A escribio lo suyo%s, y todas las B tambien'
          % (clave, ' con el motor recien arrancado' if con_motor else ''),
          escrito(ra) and not fallos and (motores > 0 or not con_motor), (motores, ra[:300], fallos[:2]))
    # con el motor o el ayudante DENTRO del cerrojo, la peor espera casi todo lo que A dura (13f78f3: 1,86 s de
    # 2,60); fuera, nada
    check('%s %s: ninguna B (otro fichero) espera ni la mitad de lo que A dura' % (clave, que),
          max(bs) < a_t / 2, (a_t, max(bs), len(bs)))


# --- preparacion: el proyecto, con un servidor que luego se cierra
proc, cli = servidor()
try:
    r = cli.call('delphi_create', {'kind': 'project-fmx', 'name': 'Ficha', 'dir': P})
    assert not mc.fallo(r), r[:300]
    r = cli.call('delphi_create', {'kind': 'unit', 'name': 'UBase', 'project': os.path.join(P, 'Ficha.dproj'),
                                   'content': BASE_PAS})
    assert not mc.fallo(r), r[:300]
    r = cli.call('delphi_edit', {'path': PAS, 'old': '  TFormMain = class(TForm)',
                                 'new': '  TFormMain = class(TBaseForm)'})
    assert not mc.fallo(r), r[:300]
    r = cli.call('delphi_edit', {'path': PAS, 'adduses': 'UBase', 'section': 'interface'})
    assert not mc.fallo(r), r[:300]
    r = cli.call('delphi_designer', {'command': 'insert', 'path': FMX, 'classname': 'TButton',
                                     'component': 'Button1'}, t=300)
    assert not mc.fallo(r), r[:300]
finally:
    proc.kill()

try:
    no_espera('Q1', 'edit de un .fmx con su base en otra unidad (V173a)',
              ('delphi_edit', {'path': FMX, 'old': '    Position.X = 10.000000000000000000',
                               'new': '    Position.X = 11.000000000000000000'}, 300),
              lambda ra: not mc.fallo(ra) and b'Position.X = 11.0' in open(FMX, 'rb').read())
    no_espera('Q2', 'designer set Name (V173c)',
              ('delphi_designer', {'command': 'set', 'path': FMX, 'component': 'Button1', 'prop': 'Name',
                                   'value': 'Boton2'}, 300),
              lambda ra: not mc.fallo(ra) and b'Boton2: TButton' in open(FMX, 'rb').read())
    no_espera('Q3', 'designer set simple (V173c)',
              ('delphi_designer', {'command': 'set', 'path': FMX, 'component': 'Boton2', 'prop': 'Position.X',
                                   'value': '12'}, 300),
              lambda ra: not mc.fallo(ra) and b'Position.X = 12.0' in open(FMX, 'rb').read(), con_motor=False)

    # Q4: el rename sigue preguntando al motor por los heredados (fuera del cerrojo)
    proc, cli = servidor()
    try:
        antes = open(FMX, 'rb').read()
        r = cli.call('delphi_designer', {'command': 'set', 'path': FMX, 'component': 'Boton2', 'prop': 'Name',
                                         'value': 'Heredado1'}, t=300)
    finally:
        proc.kill()
    check('Q4 control: renombrar a un nombre que la base ya publica (Heredado1) se niega y no escribe',
          mc.rechazado(r) and mc.es(r, 'SR_DESIGNER_NOMBRE_OCUPADO_FMT') and open(FMX, 'rb').read() == antes,
          r[:300])

    # Q5 (V177): add-unit, con lo que es su raiz por la cadena (el motor), fuera del cerrojo
    PV = os.path.join(JAIL, 'vcl')
    proc, cli = servidor()
    try:
        r = cli.call('delphi_create', {'kind': 'project-vcl', 'name': 'PRaiz', 'dir': PV})
        assert not mc.fallo(r), r[:300]
    finally:
        proc.kill()
    for nombre, texto in (('UBaseDM.pas', 'unit UBaseDM;\r\n\r\ninterface\r\n\r\nuses\r\n  System.Classes;\r\n\r\n'
                                          'type\r\n  TBaseDM = class(TDataModule)\r\n  end;\r\n\r\nimplementation\r\n\r\n'
                                          '{$R *.dfm}\r\n\r\nend.\r\n'),
                          ('UBaseDM.dfm', 'object BaseDM: TBaseDM\r\n  Height = 150\r\n  Width = 215\r\nend\r\n'),
                          ('UDatos.pas', 'unit UDatos;\r\n\r\ninterface\r\n\r\nuses\r\n  System.Classes, UBaseDM;\r\n\r\n'
                                         'type\r\n  TDatos = class(TBaseDM)\r\n  end;\r\n\r\nvar\r\n  Datos: TDatos;\r\n\r\n'
                                         'implementation\r\n\r\n{$R *.dfm}\r\n\r\nend.\r\n'),
                          ('UDatos.dfm', 'inherited Datos: TDatos\r\nend\r\n')):
        open(os.path.join(PV, nombre), 'wb').write(texto.encode('ascii'))
    DPRV = os.path.join(PV, 'PRaiz.dpr')
    no_espera('Q5', 'add-unit de un data module con su base en otra unidad (V177)',
              ('delphi_config', {'project': os.path.join(PV, 'PRaiz.dproj'), 'command': 'add-unit',
                                 'path': os.path.join(PV, 'UDatos.pas')}, 300),
              lambda ra: not mc.fallo(ra) and
              b"UDatos in 'UDatos.pas' {Datos: TDataModule}" in open(DPRV, 'rb').read())

    # Q6 (V177): fix-references de UDatos movido a mano; el .dproj lo registra (Q5)
    def mueve(de, a):
        os.makedirs(os.path.join(PV, a))
        for ext in ('.pas', '.dfm'):
            os.rename(os.path.join(PV, de, 'UDatos' + ext), os.path.join(PV, a, 'UDatos' + ext))
    DPROJV = os.path.join(PV, 'PRaiz.dproj')
    mueve('', 'Sub')
    check('Q6 preparacion: el .dproj registra UDatos con su DesignClass (el juez contesta por el registro)',
          b'<DesignClass>TDataModule</DesignClass>' in open(DPROJV, 'rb').read())
    TXT6 = os.path.join(JAIL, 'notas6.txt')
    open(TXT6, 'wb').write(b'seis\r\n')
    proc, cli = servidor()
    try:
        # los motores del servidor ANTES de A, por su padre (mc.hijos_lsp): 'sin arrancar el motor' se mide
        # por los procesos, no por lo que tarda A (era A y B por debajo de 1 s)
        motores_antes = mc.hijos_lsp(proc.pid)
        (ra, a_t), (rb, b_t), seguia = mc.a_la_vez(
            cli.call, ('delphi_config', {'project': DPROJV, 'command': 'fix-references'}, 300),
            ('delphi_textedit', {'path': TXT6, 'old': 'seis', 'new': 'siete'}, 300), B_DELAY)
        motores_nuevos = sorted(set(mc.hijos_lsp(proc.pid)) - set(motores_antes))
    finally:
        proc.kill()
    print('  (Q6: A tardo %.2f s; B %.2f s)' % (a_t, b_t))
    check('Q6 fix-references de una unidad registrada: re-apuntada como data module, y B escribio',
          not mc.fallo(ra) and b"UDatos in 'Sub\\UDatos.pas' {Datos: TDataModule}" in open(DPRV, 'rb').read()
          and not mc.fallo(rb), (ra[:300], rb[:200]))
    # B no espero a A: o volvio con A aun en curso, o a A no le quedaba nada que hacer esperar cuando B entro (B_DELAY
    # despues). Con 'ya habia acabado' a secas salio roja en la 13.2: A 0,52 s, B 0,36 (30-dic-2026)
    check('Q6 ...sin arrancar el motor (ningun DelphiLSP nuevo del servidor) y sin que B espere a A',
          not motores_nuevos and (seguia or a_t <= B_DELAY + RESTO_DE_A), (motores_nuevos, a_t, b_t, seguia))

    # Q7 (V177): el mismo, con la unidad SIN registro de designer en el .dproj
    dproj = open(DPROJV, 'rb').read()
    ini = dproj.index(b'<DCCReference Include="Sub\\UDatos.pas">')
    fin = dproj.index(b'</DCCReference>', ini) + len(b'</DCCReference>')
    open(DPROJV, 'wb').write(dproj[:ini] + b'<DCCReference Include="Sub\\UDatos.pas"/>' + dproj[fin:])
    mueve('Sub', 'Sub2')
    no_espera('Q7', 'fix-references de una unidad sin registro de designer (V177)',
              ('delphi_config', {'project': DPROJV, 'command': 'fix-references'}, 300),
              lambda ra: not mc.fallo(ra) and
              b"UDatos in 'Sub2\\UDatos.pas' {Datos: TDataModule}" in open(DPRV, 'rb').read())

    # Q8 (K5 de la 1.31.1): add-unit de una .pas sin designer bajo una raiz ancha. En la 1.31.0 A recorria la subida
    # FUERA del cerrojo y luego DENTRO
    P8 = os.path.join(JAIL, 'q8')
    proc, cli = servidor()
    try:
        r = cli.call('delphi_create', {'kind': 'project-console', 'name': 'P8', 'dir': P8})
        assert not mc.fallo(r), r[:300]
    finally:
        proc.kill()
    open(os.path.join(P8, 'USimple.pas'), 'wb').write(
        b'unit USimple;\r\n\r\ninterface\r\n\r\nimplementation\r\n\r\nend.\r\n')
    # la raiz ancha: 20 x 20 x 20 carpetas en la banda de tres niveles bajo el borde (NIVELES_BAJO_EL_COMUN)
    t0 = time.time()
    for i in range(20):
        for j in range(20):
            for k in range(20):
                os.makedirs(os.path.join(JAIL, 'w%02d' % i, 'x%02d' % j, 'y%02d' % k))
    print('  (Q8: 8.420 carpetas en %.1f s)' % (time.time() - t0))
    ra, a_t, bs, solas, _motores, fallos = con_muchas_b(
        ('delphi_config', {'project': os.path.join(P8, 'P8.dproj'), 'command': 'add-unit',
                           'path': os.path.join(P8, 'USimple.pas')}, 300))
    print('  (Q8: B sola antes de A %s s; A tardo %.2f s; %d B a la vez, la peor %.2f s)'
          % ('/'.join('%.2f' % x for x in solas), a_t, len(bs), max(bs)))
    check('Q8 preparacion: A registro la unidad y todas las B escribieron',
          not mc.fallo(ra) and b"USimple in 'USimple.pas'" in open(os.path.join(P8, 'P8.dpr'), 'rb').read() and
          not fallos, (ra[:300], fallos[:2]))
    # con el recorrido DENTRO del cerrojo, la B que entra con el cogido espera casi todo el recorrido (la mitad de A,
    # que recorria dos veces: medido contra 1.31.0, B sola 0,15 y 0,03 s, A 3,47 y la peor de 12 B 1,51); sin el,
    # una escritura de un .txt, centesimas (con el arreglo: A 0,18 s, la peor B 0,09). El medio segundo de margen es
    # la carga de la maquina, no el cerrojo
    check('Q8 add-unit de una .pas sin designer bajo una raiz ancha: ninguna B (otro fichero) espera a A',
          max(bs) < max(0.5, a_t / 4), (a_t, max(bs), len(bs)))
finally:
    mc.borra(WORK)

mc.fin('el motor y el ayudante fuera del cerrojo V173')
