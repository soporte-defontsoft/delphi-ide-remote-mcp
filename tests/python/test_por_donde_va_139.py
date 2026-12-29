# -*- coding: utf-8 -*-
"""Por donde va una llamada larga, en sus avisos y en el estado de su tarea (M2 de la 1.39).

Un aviso de progreso decia solo la herramienta y los segundos: "delphi_build is still running (45 s)". Quien espera no
sabia si su compilacion esperaba detras de otra, si ya eran las pruebas las que corrian o cuanto le quedaba a un lote.
Ahora la herramienta lo dice en una linea (Lsp.MemoriaDeLaLlamada.VaPor) y sale detras de los segundos.

  V1 delphi_build: que proyecto compila, con su configuracion y su plataforma
  V2 dos a la vez: el segundo dice que espera a otro, y despues que compila el suyo
  V3 delphi_test: primero la compilacion y despues que las pruebas corren, con su corte
  V4 ...y en el estado de su tarea (tasks/get), lo mismo
  V5 delphi_references: por que aparicion va, de cuantas, siempre hacia delante
  V6 delphi_designer insert de uno en uno (una pieza no visual por medio): por que entrada va
  V7 delphi_designer set de uno en uno (la misma propiedad dos veces): por que entrada va
  V8 ninguno de esos avisos lleva una ruta: no pasan por el filtro de salida
  N1 una herramienta que no dice nada: el aviso de siempre, sin coma detras de los segundos

Uso:  python tests/python/test_por_donde_va_139.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import re
import threading
import time
import mcp_cliente as mc
from mcp_cliente import check

TITULO = 'por donde va una llamada larga (1.39)'
EXTENSION = 'io.modelcontextprotocol/tasks'
OFRECE = {'extensions': {EXTENSION: {}}}
TOKEN = 'por-donde-va-0123456789abcdef'

BASE = mc.carpeta('por_donde_va_139')
JAIL = os.path.join(BASE, 'jail')
SRV = os.path.join(BASE, 'srv')
SCRATCH = os.path.join(BASE, 'scratch')
for c in (JAIL, SCRATCH):
    os.makedirs(c)
EXE = mc.copia_exe(SRV, con_render=True)
with open(os.path.join(SRV, 'settings.ini'), 'w', encoding='utf-8') as f:
    f.write('[Workspace.V]\nToken=%s\nRoots=%s\nAllowTests=1\n' % (TOKEN, JAIL))


def va(t):
    """Lo que un aviso dice detras de los segundos ('' = nada)."""
    m = re.search(r'\([\d.]+ s(?:, (.*?))?\);', t)
    return (m.group(1) or '') if m else '(sin forma) ' + t


class Cliente:
    n = 300

    def __init__(self, puerto, ofrece=None):
        self.url, self.ofrece = 'http://127.0.0.1:%d/mcp' % puerto, ofrece or {}

    def pide(self, metodo, params):
        Cliente.n += 1
        rid = Cliente.n
        p = mc.params_modernos(params, 'por-donde')
        p['_meta'][mc.META_CAPACIDADES] = self.ofrece
        h = {'MCP-Protocol-Version': mc.PROTOCOLO_MODERNO, 'Mcp-Method': metodo, 'Mcp-Name': p.get('name') or p.get('taskId')}
        if metodo == 'tools/call':
            p['_meta']['progressToken'] = 'tok-%d' % rid
        return mc.Http.mensajes(mc.post(self.url, {'jsonrpc': '2.0', 'id': rid, 'method': metodo, 'params': p}, TOKEN, None,
                                        mc.ACCEPT_STREAMABLE, 300, h)[2])

    def llama(self, name, args):
        """(lo que dijo cada aviso de por donde iba, sin repetir seguidos; la respuesta)"""
        ms = self.pide('tools/call', {'name': name, 'arguments': args})
        dichos = []
        for m in ms:
            if m.get('method') == 'notifications/progress':
                AVISOS.append(m['params']['message'])
                d = va(m['params']['message'])
                if not dichos or dichos[-1] != d:
                    dichos.append(d)
        return dichos, mc.texto(ms[-1]) if ms else ''

    def call(self, name, args, t=None):  # t: el que pasan las ayudas del arnes; el de pide sobra
        return self.llama(name, args)[1]


def dice(nombre, *valores):
    """El texto exacto de un SF_VA_* con esos valores."""
    return mc.trozo_de_formato(nombre, 0, *valores)


def cuentas(dichos, nombre):
    """Los (por cual, de cuantas) de los avisos de ese texto."""
    p = re.compile('^' + mc.patron_de_formato(nombre, r'(\d+)') + '$')
    return [tuple(int(x) for x in m.groups()) for m in (p.match(d) for d in dichos) if m]


AVISOS = []
proc = None
try:
    puerto = mc.puerto_libre()
    proc = mc.lanza_http(EXE, puerto, env=mc.entorno({
        'DELPHI_MCP_BIND_IP': '127.0.0.1', 'DELPHI_MCP_PROGRESS_SECONDS': '0.1', 'DELPHI_MCP_TASK_SECONDS': '1'}))
    c = Cliente(puerto)
    call = c.call

    def crea(kind, nombre):
        r = call('delphi_create', {'kind': kind, 'name': nombre, 'dir': os.path.join(JAIL, nombre)})
        return os.path.join(JAIL, nombre, nombre + '.dproj'), r

    # ---- V1, V2: un build, y dos a la vez
    uno, r1 = crea('project-console', 'Uno')
    dos, r2 = crea('project-console', 'Dos')
    dichos, r = c.llama('delphi_build', {'project': uno, 'platform': 'Win64', 'config': 'Debug'})
    COMPILA = dice('SF_VA_COMPILA_FMT', 'Uno.dproj', 'Debug', 'Win64')
    check('V1 delphi_build dice que compila (ROJO con la 1.38: solo los segundos)',
          COMPILA in dichos and mc.compila(r), (dichos, r[:300], r1[:200]))
    sale = {}

    def lanza(q, p):
        sale[q] = Cliente(puerto).llama('delphi_build', {'project': p, 'platform': 'Win64', 'config': 'Release'})
    hs = [threading.Thread(target=lanza, args=a) for a in (('Uno', uno), ('Dos', dos))]
    for h in hs:
        h.start()
    for h in hs:
        h.join()
    COLA = dice('SF_VA_EN_COLA')
    esperaron = [q for q in sale if COLA in sale[q][0]]
    check('V2 dos a la vez: uno dice que espera a otro, y luego que compila el suyo',
          len(esperaron) == 1 and all(mc.compila(sale[q][1]) for q in sale)
          and dice('SF_VA_COMPILA_FMT', esperaron[0] + '.dproj', 'Release', 'Win64')
          in sale[esperaron[0]][0][sale[esperaron[0]][0].index(COLA):],
          {q: (sale[q][0], sale[q][1][:150]) for q in sale})

    # ---- V3, V4: las pruebas, con un test de 4 s
    pruebas, r = crea('project-test', 'Pruebas')
    unidad = [os.path.join(JAIL, 'Pruebas', f) for f in os.listdir(os.path.join(JAIL, 'Pruebas')) if f.endswith('.pas')][0]
    src = open(unidad, encoding='utf-8-sig').read()
    lento = re.sub(r'(?is)(implementation.*?\bbegin\b)', lambda m: m.group(1) + '\r\n  Sleep(4000);', src, count=1)
    if not re.search(r'(?i)System\.SysUtils', lento):
        lento = re.sub(r'(?i)(implementation\s)', r'\1\r\nuses\r\n  System.SysUtils;\r\n', lento, count=1)
    with open(unidad, 'w', encoding='utf-8', newline='') as f:
        f.write(lento.replace('\r\n', '\n').replace('\n', '\r\n'))
    ARGS = {'command': 'run', 'project': pruebas, 'platform': 'Win64', 'config': 'Debug', 'timeoutms': 60000}
    CORRE = dice('SF_VA_CORRE_TESTS_FMT', 60)
    dichos, r = c.llama('delphi_test', ARGS)
    COMPILA = dice('SF_VA_COMPILA_FMT', 'Pruebas.dproj', 'Debug', 'Win64')
    check('V3 delphi_test: primero compila y despues dice que las pruebas corren, con su corte',
          '"result":"pass"' in r and COMPILA in dichos and CORRE in dichos[dichos.index(COMPILA):], (dichos, r[:400]))
    t = Cliente(puerto, OFRECE)
    m = t.pide('tools/call', {'name': 'delphi_test', 'arguments': dict(ARGS, nobuild=True)})[-1].get('result') or {}
    tid, estados, g = m.get('taskId') or '', [], {}
    fin = time.time() + 60
    while tid and time.time() < fin:
        g = t.pide('tasks/get', {'taskId': tid})[-1].get('result') or {}
        if g.get('status') != 'working':
            break
        estados.append(va(g.get('statusMessage', '')))
        AVISOS.append(g.get('statusMessage', ''))
        time.sleep(0.3)
    check('V4 ...y el estado de su tarea dice lo mismo', tid and CORRE in estados and g.get('status') == 'completed',
          (m, estados[:5], str(g)[:200]))

    # ---- V5: las apariciones de un nombre, una a una por el motor
    d = os.path.dirname(uno)
    usos = ''.join('procedure P%d;\r\nbegin\r\n%send;\r\n\r\n' % (k, '  Marca(1);\r\n' * 40) for k in range(6))
    for nombre, texto in (
            ('UMarca', 'unit UMarca;\r\n\r\ninterface\r\n\r\nprocedure Marca(A: Integer);\r\n\r\nimplementation\r\n\r\n'
                       'procedure Marca(A: Integer);\r\nbegin\r\nend;\r\n\r\nend.\r\n'),
            ('UUsa', 'unit UUsa;\r\n\r\ninterface\r\n\r\nimplementation\r\n\r\nuses\r\n  UMarca;\r\n\r\n' + usos + 'end.\r\n')):
        r = call('delphi_create', {'kind': 'unit', 'name': nombre, 'project': uno, 'content': texto})
    dichos, r = c.llama('delphi_references', {'path': os.path.join(d, 'UMarca.pas'), 'line': 4, 'character': 10})
    van = cuentas(dichos, 'SF_VA_USO_FMT')
    check('V5 delphi_references: por que aparicion va, de cuantas, siempre hacia delante',
          len(van) >= 2 and all(b[0] > a[0] and a[1] == b[1] for a, b in zip(van, van[1:])) and van[0][1] >= 240,
          (van[:6], dichos[:4], r[:300]))

    # ---- V6, V7: los lotes del disenador que van de uno en uno
    vcl, r = crea('project-vcl', 'Ventana')
    form = [os.path.join(os.path.dirname(vcl), f) for f in os.listdir(os.path.dirname(vcl)) if f.lower().endswith('.dfm')][0]
    mc.espera_tablas(call)
    piezas = [{'classname': 'TButton', 'component': 'B1'}, {'classname': 'TTimer', 'component': 'T1'},
              {'classname': 'TButton', 'component': 'B2'}]
    dichos, r = c.llama('delphi_designer', {'command': 'insert', 'path': form, 'items': piezas})
    van = cuentas(dichos, 'SF_VA_ENTRADA_FMT')
    check('V6 insert de uno en uno: por que entrada va, de 3', '"inserted"' in r and van and van == sorted(van)
          and {b for _, b in van} == {3} and van[-1][0] >= 2, (van, dichos, r[:300]))
    lote = [{'component': 'B1', 'prop': 'Caption', 'value': v} for v in ('Uno', 'Dos', 'Tres')]
    dichos, r = c.llama('delphi_designer', {'command': 'set', 'path': form, 'items': lote})
    van = cuentas(dichos, 'SF_VA_ENTRADA_FMT')
    check('V7 set de uno en uno: por que entrada va, de 3', not mc.fallo(r) and van and van == sorted(van)
          and {b for _, b in van} == {3} and van[-1][0] >= 2 and "Caption = 'Tres'" in mc.lee(form), (van, dichos, r[:300]))

    check('V8 ningun aviso lleva una ruta', len(AVISOS) > 20 and not [a for a in AVISOS if '\\' in a or ':/' in a],
          [a for a in AVISOS if '\\' in a][:3])

    # ---- N1: quien no dice nada. La creacion de un proyecto acaba antes; una lista de instalaciones, no siempre: se
    # toma de todo lo oido, que lleva llamadas de las dos clases
    mudos = [a for a in AVISOS if va(a) == '']
    check('N1 sin nada que decir, el aviso de siempre', all(mc.es(a, 'SN_SYS_SIGUE_EN_MARCHA_FMT') for a in AVISOS)
          and mudos and all(re.search(r'\([\d.]+ s\);', a) for a in mudos), mudos[:3])
finally:
    if proc:
        proc.kill()

mc.fin(TITULO)
