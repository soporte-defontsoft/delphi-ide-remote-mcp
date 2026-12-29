# -*- coding: utf-8 -*-
"""Las operaciones largas en curso: lo que dicen a las demas llamadas (R3 de A22, 1.29.1).

Medido el 7-nov-2026 (opencode): mientras un delphi_move copy seguia en el servidor, delphi_list de su
destino decia WS-008 "does not exist" y repetir un borrado ya hecho SYS-012 NOT_FOUND; el agente lo
repitio encima. Desde la 1.29.1 una llamada LARGA que escribe (Lsp.EnCurso.OPERACIONES_LARGAS) queda
apuntada mientras dura, con sus rutas, y el registro dice a las demas:

  E1 la MISMA llamada (el mismo agente, los mismos argumentos) mientras sigue: SYS-042, nada se hace
  E2 una escritura de OTRO agente sobre su ruta: SYS-043, nada se hace
  E3 una lectura de su ruta: contesta como siempre y lleva SYS-044
  E3b si esa respuesta es JSON, sigue siendolo: la nota va en su campo inProgressNote (ConNota)
  E4 un test de OTRO agente sobre el mismo proyecto: NO se niega (build y test ya esperan su turno
     solos, EN_LA_FILA_DEL_BUILD); corre en su contenedor y pasa. Hasta el 9-nov se negaba con
     SYS-043 y test_delphi_test_servicio (dos agentes, un proyecto) lo cazo
  E5 una escritura en otro sitio: como siempre, sin nota
  E6 al acabar, el registro se suelta: la escritura de E2 ya pasa y la lectura no lleva nota
  E7 y la llamada larga misma contesta lo de siempre (el test pasa)
  E8 las negativas (SYS-042, SYS-043) no llevan la nota SYS-044 (hallazgo 7 del revisor de la 1.29.1)
  E9 el commit de un delphi_changeset sobre su ruta: SYS-043 y nada se mueve; sus rutas van en las
     operaciones, no en los argumentos, y la puerta no las veia (hallazgo 2)
  E10 dos clientes SIN nombre con la misma llamada no son "el mismo agente": la segunda no es SYS-042
     (un test sobre otro espera su turno y corre); hasta el hallazgo 4 lo era

La llamada larga: delphi_test de un proyecto DUnitX de la jaula cuyo test espera 15 s (build + run). Por
HTTP, dos agentes (clientInfo agente-a / agente-b) a la vez.

Uso:  python tests/python/test_en_curso_1291.py [ruta-a-DelphiLspMcp.exe]
"""
import io
import json
import os
import re
import threading
import time
import mcp_cliente as mc
from mcp_cliente import check

TITULO = 'las operaciones largas en curso (1.29.1)'
TOKEN = 'en-curso-1291-0123456789abcdef'
BASE = mc.carpeta('en_curso_1291')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
SRV = os.path.join(BASE, 'srv')
EXE = mc.copia_exe(SRV)
io.open(os.path.join(SRV, 'settings.ini'), 'w', encoding='utf-8').write(
    '[Workspace.P]\nToken=%s\nRoots=%s\nAllowTests=1\n' % (TOKEN, JAIL))
PROY = os.path.join(JAIL, 'Lento')
DPROJ = os.path.join(PROY, 'Lento.dproj')


def texto_de(m):
    # sin respuesta, la marca de mc.texto y no '': una comprobacion solo negativa daba por buena una que no
    # contesto (revisor del arnes de la 1.35)
    return mc.texto(m)


try:
    puerto = mc.puerto_libre()
    proc = mc.lanza_http(EXE, puerto, env=mc.entorno({'DELPHI_MCP_BIND_IP': '127.0.0.1'}))
    try:
        cli = mc.Http(puerto, token=TOKEN, t=300)

        def llama(agente, tool, args):
            st, hs, m = cli.moderna('tools/call', {'name': tool, 'arguments': args}, nombre=agente)
            return texto_de(m)

        r = llama('agente-a', 'delphi_create', {'kind': 'project-test', 'name': 'Lento', 'dir': PROY})
        unidad = os.path.join(PROY, 'ULento.pas')
        fuente = io.open(unidad, encoding='utf-8-sig').read()
        fuente = fuente.replace('DUnitX.TestFramework;', 'System.SysUtils, DUnitX.TestFramework;', 1)
        fuente = fuente.replace("  Assert.AreEqual(4, 2 + 2", "  Sleep(15000);\n  Assert.AreEqual(4, 2 + 2", 1)
        io.open(unidad, 'w', encoding='utf-8-sig', newline='\r\n').write(fuente)

        # E9: el changeset se prepara ANTES de la llamada larga (un stage durante ella lo niega ya la puerta:
        # su path va en los argumentos) y su commit, que solo lleva el id, se intenta DURANTE
        movido = os.path.join(PROY, 'LentoMovido.dproj')
        rb = llama('agente-b', 'delphi_changeset', {'command': 'begin'})
        cid = (re.search(r'CHANGESET (\S+) opened', rb) or [None, ''])[1]
        rs = llama('agente-b', 'delphi_changeset', {'command': 'stage', 'id': cid, 'kind': 'move', 'path': DPROJ,
                                                    'dest': movido})
        rp = llama('agente-b', 'delphi_changeset', {'command': 'preview', 'id': cid})

        largo = {}
        RUN = {'command': 'run', 'project': DPROJ}
        hilo = threading.Thread(target=lambda: largo.setdefault('r', llama('agente-a', 'delphi_test', RUN)))
        hilo.start()
        time.sleep(3)  # ya paso la puerta y esta apuntada (compila y luego espera 15 s)

        r1 = llama('agente-a', 'delphi_test', RUN)
        check('E1 la misma llamada del mismo agente mientras sigue: SYS-042', mc.es(r1, 'SR_SYS_OPERACION_REPETIDA_FMT'),
              r1[:300])
        antes = io.open(DPROJ, encoding='utf-8-sig').read()
        r2 = llama('agente-b', 'delphi_config', {'command': 'set-version', 'project': DPROJ, 'version': '1.2.3.4'})
        check('E2 una escritura de otro agente sobre su ruta: SYS-043 y nada cambia',
              mc.es(r2, 'SR_SYS_OPERACION_EN_CURSO_FMT') and io.open(DPROJ, encoding='utf-8-sig').read() == antes,
              r2[:300])
        r3 = llama('agente-b', 'delphi_read', {'path': DPROJ, 'toline': 2})
        check('E3 una lectura de su ruta contesta y lleva SYS-044',
              mc.es(r3, 'SN_SYS_OPERACION_EN_CURSO_FMT') and '<Project' in r3, r3[-400:])
        # la nota nombra la ruta de la OTRA operacion: enmascarada, como todo lo que sale. delphi_read es una
        # tool de eco y su respuesta no se enmascaraba: salia la letra de verdad (revisores de la jaula y del
        # motor de la 1.35; ROJO contra la 1.34)
        check('E3c ...y su nota no ensena la letra de verdad', not mc.fuga_de_letra(r3),
              (mc.fuga_de_letra(r3), r3[-300:]))
        r3b = llama('agente-b', 'delphi_list', {'root': PROY})
        try:
            j3b = json.loads(r3b)
        except ValueError:
            j3b = {}
        check('E3b una respuesta JSON con la nota sigue siendo JSON, con la nota en inProgressNote',
              mc.es(str(j3b.get('inProgressNote', '')), 'SN_SYS_OPERACION_EN_CURSO_FMT') and bool(j3b.get('folders')),
              r3b[-400:])
        check('E8 las negativas (SYS-042, SYS-043) no llevan la nota SYS-044',
              not mc.es(r1, 'SN_SYS_OPERACION_EN_CURSO_FMT') and not mc.es(r2, 'SN_SYS_OPERACION_EN_CURSO_FMT'),
              (r1[-200:], r2[-200:]))
        r9 = llama('agente-b', 'delphi_changeset', {'command': 'commit', 'id': cid})
        check('E9 el commit de un changeset sobre su ruta: SYS-043 y nada se mueve',
              mc.es(r9, 'SR_SYS_OPERACION_EN_CURSO_FMT') and os.path.isfile(DPROJ) and not os.path.exists(movido),
              (rs[:120], rp[:120], r9[:300]))
        llama('agente-b', 'delphi_changeset', {'command': 'rollback', 'id': cid})
        # (antes que E4, que corre el mismo test de 15 s y espera a que acabe: detras, la larga ya habia acabado y no
        # habia ninguna operacion en curso delante; revisor de baterias de la 1.38)
        r5 = llama('agente-b', 'delphi_textedit', {'path': os.path.join(JAIL, 'otro.txt'), 'create': True,
                                                   'content': 'hola'})
        check('E5 una escritura en otro sitio: como siempre, sin nota',
              hilo.is_alive() and os.path.isfile(os.path.join(JAIL, 'otro.txt')) and not mc.es(r5, 'SN_SYS_OPERACION_EN_CURSO_FMT')
              and not mc.es(r5, 'SR_SYS_OPERACION_EN_CURSO_FMT'), r5[:300])
        # sin compilar, como test_delphi_test_servicio: su build pisaria el .exe que el de agente-a esta
        # ejecutando (eso es cosa del build, F2039), y aqui se mide que el registro no lo niega
        r4 = llama('agente-b', 'delphi_test', dict(RUN, nobuild=True))
        check('E4 un test de otro agente sobre el mismo proyecto no se niega: corre y pasa',
              not mc.es(r4, 'SR_SYS_OPERACION_EN_CURSO_FMT') and not mc.es(r4, 'SR_SYS_OPERACION_REPETIDA_FMT')
              and '"result":"pass"' in r4.replace(' ', ''), r4[:400])

        hilo.join(240)
        r7 = largo.get('r', '')
        check('E7 la llamada larga contesta lo de siempre (el test pasa)', '"result":"pass"' in r7.replace(' ', ''),
              r7[:400])
        DESPUES = os.path.join(PROY, 'despues.txt')
        r6a = llama('agente-b', 'delphi_textedit', {'path': DESPUES, 'create': True, 'content': 'suelto'})
        r6b = llama('agente-b', 'delphi_read', {'path': DPROJ, 'toline': 2})
        check('E6 al acabar se suelta: la escritura en su carpeta PASA (el fichero esta) y la lectura trae el '
              '.dproj sin nota',
              not mc.fallo(r6a) and os.path.isfile(DESPUES) and not mc.es(r6a, 'SR_SYS_OPERACION_EN_CURSO_FMT')
              and '<Project' in r6b and not mc.es(r6b, 'SN_SYS_OPERACION_EN_CURSO_FMT'),
              (r6a[:200], r6b[-200:]))
        RUN_NB = dict(RUN, nobuild=True)
        sin = {}
        hilo2 = threading.Thread(target=lambda: sin.setdefault('r', llama(None, 'delphi_test', RUN_NB)))
        hilo2.start()
        time.sleep(3)
        r10 = llama(None, 'delphi_test', RUN_NB)
        hilo2.join(120)
        check('E10 la misma llamada de dos clientes sin nombre: no es SYS-042, y las dos corren',
              not mc.es(r10, 'SR_SYS_OPERACION_REPETIDA_FMT') and '"result":"pass"' in r10.replace(' ', '')
              and '"result":"pass"' in sin.get('r', '').replace(' ', ''), (r10[:300], sin.get('r', '')[:200]))
    finally:
        proc.kill()
finally:
    mc.borra(BASE)
mc.fin(TITULO)
