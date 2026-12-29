# -*- coding: utf-8 -*-
"""M1 de la 1.39: las tareas del protocolo 2026-07-28 (la extension io.modelcontextprotocol/tasks).

Una llamada que pasa de TaskSeconds se contesta con una tarea A QUIEN LAS OFRECE EN ESA PETICION; el trabajo sigue y el
resultado se recoge con tasks/get. A los demas, lo de siempre (David, 26-dic-2026: "tenemos que mantener la
retrocompatibilidad con clientes que no"). La llamada larga es un test-connection contra el paclient de mentira de la
casa, que no se rinde hasta que la bateria lo suelta: lo que se mide son sucesos, no segundos.

  D1 server/discover anuncia la extension; D2 con TaskSeconds=0, no
  T1 la llamada larga vuelve con la herramienta AUN en marcha: una tarea con todos sus campos, tras los latidos, y la
     conexion se cierra
  T2 tasks/get en marcha: working, con SYS-040 y la herramienta; T3 al acabar: completed, con la respuesta entera
  T4 un taskId inventado, y el de OTRO workspace: -32602 y SYS-051, la misma negativa
  T5 tasks/get de quien no ofrece la extension en esa peticion: -32021 con lo que falta
  T6 tasks/cancel: contesta en vacio, la tarea dice que corre hasta el final (SYS-053) y su respuesta va al buzon
  T7 una llamada corta de quien las ofrece: la respuesta de siempre
  T8 delphi_desktop no se hace tarea: cada gesto depende del anterior
  R  la misma llamada larga, de quien no las ofrece: su respuesta entera, y ninguna tarea
     R1 protocolo nuevo sin la extension (Hermes, opencode)  R2 con sesion (el protocolo de antes), aunque la nombre
     R3 ofreciendolas pero aceptando solo JSON               R4 por stdio, ofreciendolas
     R5 ofreciendolas, con TaskSeconds=0

Uso:  python tests/python/test_tareas_139.py [ruta-a-DelphiLspMcp.exe]
"""
import glob
import http.client
import json
import os
import re
import threading
import time

import mcp_cliente as mc
from mcp_cliente import check

EXTENSION = 'io.modelcontextprotocol/tasks'
OFRECE = {'extensions': {EXTENSION: {}}}
BASE = mc.carpeta('tareas-139')
JAIL, OTRA = os.path.join(BASE, 'jail'), os.path.join(BASE, 'otra')
SCRATCH = os.path.join(BASE, 'scratch')
for c in (JAIL, OTRA, SCRATCH):
    os.makedirs(c)
SRV = os.path.join(BASE, 'srv')
EXE = mc.copia_exe(SRV)
mc.nodo_junto(SRV, mc.NODOS)   # con el nodo de escritorio (T8): el PAServer no contesta, no arranca nada
STUB = mc.paclient_falso('tareas_139')
LOG = os.path.join(BASE, 'paclient.log')
AD, HOST = mc.appdata_perfil(BASE, 'lento', '127.0.0.1')
TOKEN, TOKEN2 = 'tareas-139-uno', 'tareas-139-dos'
with open(os.path.join(SRV, 'settings.ini'), 'w') as f:
    for w, tok, raiz in (('Uno', TOKEN, JAIL), ('Dos', TOKEN2, OTRA)):
        f.write('[Workspace.%s]\nToken=%s\nRoots=%s\nAllowRemoteRun=1\nRemoteHosts=%s\nDesktopAllowedHosts=%s\n'
                % (w, tok, raiz, HOST, HOST))
LARGA = {'name': 'delphi_paserver', 'arguments': {'command': 'test-connection', 'profile': 'lento'}}
RAPIDA = {'name': 'delphi_installs', 'arguments': {}}


def entorno(tarea='1.5', **mas):
    return mc.entorno(dict({'DELPHI_MCP_BIND_IP': '127.0.0.1', 'APPDATA': AD, 'DELPHI_MCP_PACLIENT': STUB,
                            'MCP_STUB_SCRATCH': SCRATCH, 'MCP_STUB_LOG': LOG, 'DELPHI_MCP_TASK_SECONDS': tarea,
                            'DELPHI_MCP_PROGRESS_SECONDS': '1'}, **mas))


class Cliente:
    """Un cliente del protocolo nuevo: lo que ofrece lo dice en cada peticion, como Claude Code."""
    n = 700

    def __init__(self, puerto, ofrece, token=TOKEN, nombre='tareas', accept=mc.ACCEPT_STREAMABLE):
        self.url, self.ofrece, self.token = 'http://127.0.0.1:%d/mcp' % puerto, ofrece, token
        self.nombre, self.accept = nombre, accept

    def pide(self, metodo, params=None, ofrece=None):
        """(estado, cabeceras, los mensajes de la respuesta, lo que tardo)"""
        Cliente.n += 1
        p = mc.params_modernos(params, self.nombre)
        p['_meta'][mc.META_CAPACIDADES] = self.ofrece if ofrece is None else ofrece
        h = {'MCP-Protocol-Version': mc.PROTOCOLO_MODERNO, 'Mcp-Method': metodo}
        if metodo == 'tools/call':
            p['_meta']['progressToken'] = 'tok-%d' % Cliente.n
            h['Mcp-Name'] = p['name']
        elif 'taskId' in p:
            h['Mcp-Name'] = p['taskId']
        t0 = time.time()
        st, hs, raw = mc.post(self.url, {'jsonrpc': '2.0', 'id': Cliente.n, 'method': metodo, 'params': p}, self.token,
                              None, self.accept, 90, h)
        return st, hs, mc.Http.mensajes(raw), time.time() - t0

    def tarea(self, metodo, tid, ofrece=None):
        return self.pide(metodo, {'taskId': tid}, ofrece)[2][-1]


def retiene():
    """El paclient de mentira no se rinde hasta suelta()."""
    if os.path.exists(os.path.join(SCRATCH, '_suelta_lento')):
        os.remove(os.path.join(SCRATCH, '_suelta_lento'))
    with open(os.path.join(SCRATCH, '_caido_lento'), 'w') as f:
        f.write('suelta')


def suelta():
    with open(os.path.join(SCRATCH, '_suelta_lento'), 'w') as f:
        f.write('x')


def espera_a(que, t=60):
    fin = time.time() + t
    while time.time() < fin:
        v = que()
        if v:
            return v
        time.sleep(0.2)
    return None


def en_marcha():
    """Cuantas veces se ha lanzado el paclient."""
    if not os.path.exists(LOG):
        return 0
    with open(LOG, encoding='utf-8') as f:
        return len(f.read().splitlines())


def es_la_de_siempre(m):
    """La respuesta de un test-connection contra un PAServer que no contesta, y no una tarea."""
    r = (m or {}).get('result') or {}
    return r.get('resultType') in (None, 'complete') and 'taskId' not in r and 'E0003' in mc.texto(m)


def avisos(ms):
    return [m for m in ms if m.get('method') == 'notifications/progress']


def con_la_larga(manda):
    """manda() con la llamada larga retenida, y soltada a los 2,5 s de estar en marcha (pasado TaskSeconds): lo que da."""
    retiene()
    antes, sale = en_marcha(), []
    h = threading.Thread(target=lambda: sale.append(manda()))
    h.start()
    espera_a(lambda: en_marcha() > antes)
    h.join(2.5)
    pronto = not h.is_alive()
    suelta()
    h.join(80)
    return (sale[0] if sale else None), pronto


def conexion_del_stream(puerto, ofrece):
    """(la cabecera Connection de la llamada larga, su respuesta), de un cliente que la mantiene abierta (urllib pide
    cerrarla el)."""
    def manda():
        p = mc.params_modernos(LARGA, 'tareas')
        p['_meta'].update({mc.META_CAPACIDADES: ofrece, 'progressToken': 'tok-c'})
        k = http.client.HTTPConnection('127.0.0.1', puerto, timeout=80)
        k.request('POST', '/mcp', json.dumps({'jsonrpc': '2.0', 'id': 41, 'method': 'tools/call', 'params': p}),
                  {'MCP-Protocol-Version': mc.PROTOCOLO_MODERNO, 'Mcp-Method': 'tools/call', 'Mcp-Name': 'delphi_paserver',
                   'Content-Type': 'application/json', 'Accept': mc.ACCEPT_STREAMABLE, 'Authorization': 'Bearer ' + TOKEN})
        r = k.getresponse()
        ms = mc.Http.mensajes(r.read().decode('utf-8'))
        k.close()
        return (r.getheader('Connection') or '').lower() if avisos(ms) else 'sin stream', ms[-1] if ms else {}
    return con_la_larga(manda)[0]


def acabada(c, tid):
    """tasks/get de esa tarea cuando ya no esta en marcha."""
    return espera_a(lambda: (lambda m: m if (m.get('result') or {}).get('status') != 'working' else None)(c.tarea('tasks/get', tid)))


def servidor(**mas):
    p = mc.puerto_libre()
    return p, mc.lanza_http(EXE, p, entorno(**mas))


proc = None
try:
    PUERTO, proc = servidor()
    c = Cliente(PUERTO, OFRECE)
    st, hs, ms, _ = c.pide('server/discover')
    caps = (ms[-1].get('result') or {}).get('capabilities') or {}
    check('D1 server/discover anuncia las tareas', caps.get('extensions') == {EXTENSION: {}}, str(ms)[:400])

    # ---- T: quien las ofrece
    retiene()
    st, hs, ms, tardo = c.pide('tools/call', LARGA)
    r = ms[-1].get('result') or {}
    tid = r.get('taskId') or ''
    check('T1 la llamada larga vuelve con la herramienta aun en marcha: una tarea (ROJO con la 1.38: no volvia)',
          st == 200 and r.get('resultType') == 'task' and r.get('status') == 'working' and len(tid) == 36
          and not os.path.exists(os.path.join(SCRATCH, '_suelta_lento')), (st, tardo, str(ms[-1])[:400]))
    check('T1 ...con los campos que pide la extension, y su id de peticion',
          all(re.match(r'^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d', str(r.get(k))) for k in ('createdAt', 'lastUpdatedAt'))
          and 'ttlMs' in r and isinstance(r.get('pollIntervalMs'), int) and ms[-1].get('id') == Cliente.n, r)
    check('T1 ...detras de los avisos de progreso, en el mismo stream', avisos(ms) and ms[-1] is not avisos(ms)[-1], len(ms))
    g = c.tarea('tasks/get', tid)
    r = g.get('result') or {}
    check('T2 tasks/get en marcha: working, con lo que lleva y la herramienta',
          r.get('resultType') == 'complete' and r.get('status') == 'working' and 'result' not in r
          and mc.es(r.get('statusMessage', ''), 'SN_SYS_SIGUE_EN_MARCHA_FMT')
          and 'delphi_paserver' in r.get('statusMessage', '')
          # los segundos de la LLAMADA: con Claude Code de verdad volvian a empezar de cero al abrirse la tarea
          and float(re.search(r'\(([\d.]+) s\)', r['statusMessage']).group(1)) >= 1.5, g)
    inventado = c.tarea('tasks/get', '00000000-0000-4000-8000-000000000000')
    ajeno = Cliente(PUERTO, OFRECE, TOKEN2).tarea('tasks/get', tid)
    for q, m in (('un taskId inventado', inventado), ('la tarea de otro workspace', ajeno)):
        e = m.get('error') or {}
        check('T4 %s: -32602 y SYS-051' % q, e.get('code') == -32602 and mc.es(e.get('message', ''), 'SR_SYS_TAREA_NO_EXISTE_FMT'), m)
    e = c.tarea('tasks/get', tid, ofrece={}).get('error') or {}
    check('T5 tasks/get de quien no ofrece la extension en esa peticion: -32021 y lo que falta',
          e.get('code') == -32021 and (e.get('data') or {}).get('requiredCapabilities') == OFRECE
          and mc.es(e.get('message', ''), 'SR_SYS_TAREAS_SIN_OFRECER_FMT'), e)
    suelta()
    g = acabada(c, tid)
    r = (g or {}).get('result') or {}
    check('T3 al acabar: completed, con la respuesta entera dentro',
          r.get('status') == 'completed' and es_la_de_siempre({'result': r.get('result') or {}}), str(g)[:500])
    check('T3 ...y se puede volver a pedir', (c.tarea('tasks/get', tid).get('result') or {}).get('status') == 'completed')

    buzon = os.path.join(SRV, 'messages', 'Workspace.Uno', 'tareas')

    def cartas():
        return sorted(f for f in os.listdir(buzon) if f.endswith('.md')) if os.path.isdir(buzon) else []
    retiene()
    tid = (c.pide('tools/call', LARGA)[2][-1].get('result') or {}).get('taskId') or ''
    m = c.tarea('tasks/cancel', tid)
    r = m.get('result') or {}
    check('T6 tasks/cancel contesta en vacio', r.get('resultType') == 'complete' and 'status' not in r and 'error' not in m, m)
    r = c.tarea('tasks/get', tid).get('result') or {}
    check('T6 ...la tarea dice que corre hasta el final', r.get('status') == 'working'
          and mc.es(r.get('statusMessage', ''), 'SN_SYS_TAREA_SIN_PARAR_FMT'), r)
    suelta()
    espera_a(cartas)
    texto = open(os.path.join(buzon, cartas()[0]), encoding='utf-8-sig').read() if cartas() else ''
    check('T6 ...y su respuesta va al buzon del agente, una vez', len(cartas()) == 1 and 'E0003' in texto
          and mc.es(texto, 'SN_SYS_RESPUESTA_PERDIDA_FMT'), (cartas(), texto[:300]))
    for f in cartas():
        os.remove(os.path.join(buzon, f))

    con, m = conexion_del_stream(PUERTO, OFRECE)
    tid = (m.get('result') or {}).get('taskId') or ''
    acabada(c, tid)  # la misma llamada, con la otra aun en marcha, se niega (SYS-042)
    sin_, m = conexion_del_stream(PUERTO, {})
    check('T1 ...y su conexion no se reutiliza (la herramienta sigue en ella); la de quien no las ofrece, como siempre',
          tid and con == 'close' and es_la_de_siempre(m) and sin_ in ('', 'keep-alive'), (tid, con, sin_, str(m)[:200]))

    st, hs, ms, _ = c.pide('tools/call', RAPIDA)
    st0, hs0, ms0, _ = Cliente(PUERTO, {}).pide('tools/call', RAPIDA)
    check('T7 una llamada corta de quien las ofrece: la misma respuesta que la de quien no, en JSON',
          st == st0 == 200 and 'application/json' in hs.get('Content-Type', '') and ms[-1].get('result') == ms0[-1].get('result')
          and 'result' in ms[-1], (st, dict(hs), str(ms)[:200]))
    escritorio = {'name': 'delphi_desktop', 'arguments': {'command': 'status', 'profile': 'lento'}}
    sale, pronto = con_la_larga(lambda: c.pide('tools/call', escritorio))
    check('T8 delphi_desktop no se hace tarea aunque se alargue', sale and not pronto and es_la_de_siempre(sale[2][-1]),
          (pronto, str(sale)[:400]))

    # ---- R: quien no las ofrece oye lo de siempre
    sin = Cliente(PUERTO, {})
    sale, pronto = con_la_larga(lambda: sin.pide('tools/call', LARGA))
    check('R1 protocolo nuevo sin la extension: espera, con sus avisos, y su respuesta entera al final',
          sale and not pronto and es_la_de_siempre(sale[2][-1]) and len(avisos(sale[2])) >= 2, (pronto, str(sale)[:400]))
    ses = mc.Http(PUERTO, token=TOKEN, t=90)
    ses.session('tareas-sesion')
    con_meta = dict(LARGA, _meta={'progressToken': 'tok-s', mc.META_CAPACIDADES: OFRECE})
    sale, pronto = con_la_larga(lambda: ses.post({'jsonrpc': '2.0', 'id': 31, 'method': 'tools/call', 'params': con_meta}))
    ms = mc.Http.mensajes(sale[2]) if sale else []
    check('R2 un cliente con sesion (el protocolo de antes), aunque nombre la extension: su respuesta entera',
          ms and not pronto and es_la_de_siempre(ms[-1]) and ms[-1].get('id') == 31, (pronto, str(sale)[:400]))
    st, hs, raw = ses.post({'jsonrpc': '2.0', 'id': 32, 'method': 'tasks/get', 'params': {'taskId': tid}})
    check('R2 ...y tasks/get no existe para el: -32601',
          ((mc.Http.mensajes(raw) or [{}])[-1].get('error') or {}).get('code') == -32601, raw[:300])
    solo_json = Cliente(PUERTO, OFRECE, accept='application/json')
    sale, pronto = con_la_larga(lambda: solo_json.pide('tools/call', LARGA))
    check('R3 ofreciendolas pero aceptando solo JSON: su respuesta entera',
          sale and not pronto and es_la_de_siempre(sale[2][-1]) and 'application/json' in sale[1].get('Content-Type', ''),
          (pronto, str(sale)[:400]))
    proc.kill()
    proc = None

    s = mc.Stdio(EXE, entorno(DELPHI_MCP_TOKEN=TOKEN), nombre='tareas-stdio', t=90)
    try:
        p = mc.params_modernos(LARGA, 'tareas')
        p['_meta'][mc.META_CAPACIDADES] = OFRECE
        sale, pronto = con_la_larga(lambda: s.request('tools/call', p, 80))
        check('R4 por stdio, ofreciendolas: su respuesta entera', not pronto and es_la_de_siempre(sale), (pronto, str(sale)[:400]))
        todas = glob.glob(os.path.join(SRV, 'messages', '**', '*.md'), recursive=True)
        check('R  a ninguno de estos se le dejo nada en el buzon, sea cual sea su nombre', not todas, todas)
    finally:
        s.cierra()

    PUERTO, proc = servidor(tarea='0')
    c = Cliente(PUERTO, OFRECE)
    caps = (c.pide('server/discover')[2][-1].get('result') or {}).get('capabilities') or {}
    check('D2 con TaskSeconds=0 no se anuncian', caps and 'extensions' not in caps, caps)
    sale, pronto = con_la_larga(lambda: c.pide('tools/call', LARGA))
    check('R5 con TaskSeconds=0, ofreciendolas: su respuesta entera', sale and not pronto and es_la_de_siempre(sale[2][-1]),
          (pronto, str(sale)[:400]))
finally:
    suelta()
    if proc:
        proc.kill()

mc.borra(BASE)
mc.fin('las tareas de una llamada larga (1.39)')
