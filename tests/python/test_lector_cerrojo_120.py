# -*- coding: utf-8 -*-
"""El juicio del LECTOR del IDE tras escribir un form (DSGN-061 de la 1.20) va
FUERA del cerrojo de escritura del servidor (EnterFileEdit, uno por proceso).

El lector es un proceso que carga el form como el designer: un form real con
paquetes de diseno tarda de 1 a 5 segundos (medido el 16-oct-2026 con una
Sample de RAD Studio: 112 de 153 paquetes). La primera version lo pedia desde
DesignerLint, que corre DENTRO del cerrojo de delphi_edit: una escritura de
OTRO agente, en otro fichero, esperaba a que acabara. Es lo que ya paso con el
juez del orden del disenador (revisor 5 de la noche, A3). Ahora lo piden las
tools al volver (Lsp.JuicioDeForms.AvisosDelLector).

  K1 A edita un form y su lector se queda PARADO (suspendido, andamio); B
     escribe entonces un .txt en la misma jaula: B acaba, con A aun sin
     contestar (con el lector dentro del cerrojo, B esperaba a A)
  K2 y A trae el juicio del lector igual (lo pidio, fuera): el form carga, sin
     EDIT-127

Media con un lector lento de verdad, el de una Sample de 2,5 MB. En cuanto el
servidor fue mas rapido (0,81 s, el 30-dic-2026) no se distinguia esperar de no
esperar y salia SIN_CHECKS; parado, la secuencia la pone la bateria. Sin la
Sample sale SIN_CHECKS, no en falso verde.

Uso:  python tests/python/test_lector_cerrojo_120.py [ruta-al-exe]
"""
import atexit
import os
import shutil
import threading
import time
import mcp_cliente as mc
from mcp_cliente import check

TOKEN = 'lector-cerrojo-token'
B_ESPERA = 15      # lo que se espera a B con el lector de A parado: el servidor da a A un minuto

WORK = mc.carpeta('lector-cerrojo-120')
atexit.register(mc.borra, WORK)
JAIL = os.path.join(WORK, 'jaula')
os.makedirs(JAIL)
EXE = mc.copia_exe(WORK, con_render=True)
with open(os.path.join(WORK, 'settings.ini'), 'w') as f:
    f.write('[Workspace.Bateria]\nToken=%s\nRoots=%s\n' % (TOKEN, JAIL))
PORT = mc.puerto_libre()
proc = mc.lanza_http(EXE, PORT, mc.entorno({'DELPHI_MCP_BIND_IP': '127.0.0.1'}))
cli = mc.Http(PORT, TOKEN, t=300)   # seguro entre hilos
try:
    cli.session('lector-cerrojo')
    # la Sample de RAD Studio de 2,5 MB con paquetes de diseno (LiveBindings, DB), donde la deja
    # el IDE: su BDSCOMMONDIR (r5-L4: se componia a mano, con la 37.0 escrita)
    SAMPLE = os.path.join(mc.variable_de_rsvars(cli.call, 'BDSCOMMONDIR'), 'Samples', 'Object Pascal',
                          'LiveBindings', 'bindgridlink', 'vcl')
except Exception:
    proc.kill()
    raise
if not os.path.isfile(os.path.join(SAMPLE, 'GridLinkFormUnit1.dfm')):
    proc.kill()
    mc.fin('el lector fuera del cerrojo 120',
           sin_checks='no esta la Sample de RAD Studio (bindgridlink\\vcl): no hay form pesado que medir')
for ext in ('.pas', '.dfm'):
    shutil.copy(os.path.join(SAMPLE, 'GridLinkFormUnit1' + ext), JAIL)
open(os.path.join(JAIL, 'notas.txt'), 'wb').write(b'uno\r\ndos\r\n')
try:
    for fw, r in mc.espera_tablas(cli.call):
        check('K0 la tabla %s esta lista' % fw, mc.tabla_lista(r), r[:200])
    dfm = os.path.join(JAIL, 'GridLinkFormUnit1.dfm')
    txt = os.path.join(JAIL, 'notas.txt')
    # el lector en caliente (la primera carga de los paquetes, fria, no cuenta)
    cli.call('delphi_designer', {'path': dfm, 'command': 'lint'}, t=300)

    # A edita, y sus ayudantes - el juez vivo que dejo el lint, o uno nuevo - se paran en cuanto se ven
    res, parados = {}, []

    def llama(quien, tool, args):
        res[quien] = cli.call(tool, args, t=300)

    def escrito():
        return b'Left = 153' in open(dfm, 'rb').read()

    def para_los_que_haya():
        for p in mc.renderizadores_hijos_de(proc.pid):
            if p not in parados and mc.suspende(p):
                parados.append(p)

    para_los_que_haya()
    a = threading.Thread(target=llama, args=('a', 'delphi_edit', {'path': dfm, 'old': '    Left = 152', 'new': '    Left = 153'}))
    b = threading.Thread(target=llama, args=('b', 'delphi_textedit', {'path': txt, 'old': 'dos', 'new': 'tres'}))
    try:
        a.start()
        fin = time.monotonic() + 30
        while a.is_alive() and not escrito() and time.monotonic() < fin:
            para_los_que_haya()
            time.sleep(0.01)
        # escrito: lo que le queda a A es su lector
        a_escribio = escrito()
        b.start()
        fin = time.monotonic() + B_ESPERA
        while b.is_alive() and time.monotonic() < fin:
            para_los_que_haya()
            time.sleep(0.01)
        b_acabo, a_seguia = not b.is_alive(), a.is_alive()
    finally:
        for p in parados:
            mc.reanuda(p)
    a.join(120)
    b.join(120)
    check('K1 preparacion: A escribio (Left = 153) y su lector se quedo parado', a_escribio and parados,
          (a_escribio, parados, res.get('a', '')[:200]))
    check('K1 B (otro fichero) no espera al lector de A: acaba y escribe con A aun sin contestar',
          b_acabo and a_seguia and not mc.fallo(res.get('b', '')) and b'tres' in open(txt, 'rb').read(),
          ('B acabo=%s, A seguia=%s' % (b_acabo, a_seguia), res.get('b', '')[:200]))
    check('K2 A escribio y trae el juicio del lector (el form carga: sin EDIT-127)',
          'a' in res and not mc.fallo(res['a']) and not mc.es(res['a'], 'SN_EDIT_AVISO_LECTOR_FMT')
          and not mc.es(res['a'], 'SN_EDIT_LECTOR_SIN_CONFIRMAR_FMT') and escrito(), res.get('a', '')[-400:])
    # (revisor de baterias de la 1.27) el control de K2: en el MISMO form, un valor que el lector no carga
    # (Left de DataSource1, que TComponent guarda por codigo y las tablas no juzgan) SI trae EDIT-127; sin
    # el, "sin EDIT-127" pasaba tambien con un lector que nadie pedia
    r = cli.call('delphi_edit', {'path': dfm, 'old': '    Left = 153', 'new': "    Left = 'x'"}, t=300)
    check('K2 control: con un valor que el lector no carga, el mismo edit SI trae EDIT-127',
          not mc.fallo(r) and mc.es(r, 'SN_EDIT_AVISO_LECTOR_FMT'), r[-400:])
finally:
    try:
        proc.kill()
    except Exception:
        pass

mc.fin('el lector fuera del cerrojo 120')
