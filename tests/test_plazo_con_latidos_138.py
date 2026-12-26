# -*- coding: utf-8 -*-
"""1.38: lo que espera un cliente lo dice SU llamada, y lo que esta en marcha lo dice a las demas.

Una edicion del disenador se rendia a los 50 s con cualquier cliente, por los antiguos que se van al minuto; los de ahora
piden el progreso (_meta.progressToken), reciben un latido cada 15 s y aguantan cuatro minutos o mas. El 26-dic-2026,
cinco ediciones rendidas en una manana con un cliente que aguanta 300 s (David: "que demos compatibilidad con los
antiguos no quiere decir que perdamos funcionalidades de los modernos"). Lsp.MemoriaDeLaLlamada.EsperaDelCliente lo decide por
llamada. Y con llamadas de minutos, y un cliente que las pasa a segundo plano, otra edicion - del mismo agente - puede
llegar a mitad: el disenador y el rename se apuntan en Lsp.EnCurso, como un build.

  P1 SIN progressToken, una tanda que tarda mas de 50 s: DSGN-254 antes del minuto y nada escrito (lo de siempre)
  P2 la MISMA tanda CON progressToken: se escribe entera, pasados los 50 s (ROJO sin el arreglo)
  P3 CON progressToken y el form colgado al cargar: DSGN-185 al agotarse UNA carga (el minuto de un preview), no a los
     cuatro minutos, y nada escrito
  P4 mientras P2 sigue, otra llamada: editar la unidad de ese form, SYS-043; un set del form, SYS-043; leerlo contesta y
     lleva SYS-044; y al acabar, la edicion pasa (ROJO sin el arreglo: se escribia, y P2 tiraba lo juzgado)
  P5 mientras un rename apply sigue, una edicion de su fichero: SYS-043 (ROJO sin el arreglo)

La lentitud, medida y no esperada: los ayudantes que pintan corren unas centesimas de cada dos segundos (mc.suspende).

Uso:  python tests/test_plazo_con_latidos_138.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import threading
import time
import mcp_cliente as mc
from mcp_cliente import check

SIN_LATIDO = mc.entero_del_fuente('Server/Lsp.FormRender.pas', 'ESPERA_DEL_CLIENTE_MS') / 1000
UNA_CARGA = mc.entero_del_fuente('Server/Lsp.FormRender.pas', 'RENDER_TIEMPO_MS') / 1000
CON_LATIDO = mc.entero_del_fuente('Server/Lsp.MemoriaDeLaLlamada.pas', 'ESPERA_CON_LATIDO_MS') / 1000
TOKEN = 'plazo-con-latidos-138-0123456789'
BASE = mc.carpeta('plazo_con_latidos_138')
# una no visual manda la tanda de una en una: muchas cargas, y ninguna larga
TANDA = [{'classname': 'TTimer', 'component': 'Reloj'}] + [
    {'classname': 'TButton', 'component': 'Boton%d' % i, 'props': 'Left=%d;Top=%d' % (10 + 90 * (i % 4), 10 + 40 * (i // 4))}
    for i in range(1, 15)]


PARADO = 2.0  # de cada vuelta de frena


class Servidor:
    """Un servidor por HTTP con un proyecto VCL y sus ayudantes, y sus llamadas del protocolo moderno."""

    def __init__(self, nombre):
        self.jail = os.path.join(BASE, nombre)
        srv = os.path.join(BASE, 'srv_' + nombre)
        os.makedirs(self.jail)
        exe = mc.copia_exe(srv, con_render=True)
        with open(os.path.join(srv, 'settings.ini'), 'w') as f:
            f.write('[Workspace.P]\nToken=%s\nRoots=%s\n' % (TOKEN, self.jail))
        self.puerto = mc.puerto_libre()
        self.proc = mc.lanza_http(exe, self.puerto, env=mc.entorno({'DELPHI_MCP_BIND_IP': '127.0.0.1'}))
        self.cli = mc.Http(self.puerto, token=TOKEN, t=300)
        self.rid = 0

    def llama(self, tool, args, latido=False, agente='agente-a'):
        self.rid += 1
        rid = '%s-%d' % (agente, self.rid)
        p = mc.params_modernos({'name': tool, 'arguments': args}, agente)
        if latido:
            p['_meta']['progressToken'] = rid
        cab = {'MCP-Protocol-Version': mc.PROTOCOLO_MODERNO, 'Mcp-Method': 'tools/call', 'Mcp-Name': tool}
        st, hs, raw = mc.post(self.cli.url, {'jsonrpc': '2.0', 'id': rid, 'method': 'tools/call', 'params': p}, TOKEN, None,
                              mc.ACCEPT_STREAMABLE, 300, cab)
        return mc.texto(next((m for m in mc.Http.mensajes(raw) if m.get('id') == rid), None))

    def prepara(self):
        for _fw, r in mc.espera_tablas(lambda tool, args, t=120: self.llama(tool, args)):
            check('fixture: tabla del disenador %s lista' % _fw, mc.tabla_lista(r), r[:200])
        d = os.path.join(self.jail, 'App')
        r = self.llama('delphi_create', {'kind': 'project-vcl', 'name': 'App', 'dir': d})
        self.dfm = os.path.join(d, 'UMain.dfm')
        self.pas = os.path.join(d, 'UMain.pas')
        # una tanda pequena antes: la caja de paquetes hecha y el juez vivo
        r = self.llama('delphi_designer', {'command': 'insert', 'path': self.dfm, 'classname': 'TLabel', 'component': 'Viejo'})
        check('fixture: el proyecto y un primer control (%s)' % os.path.basename(self.jail), not mc.fallo(r), r[:200])

    def inserta(self, latido):
        """La TANDA con los ayudantes frenados: (respuesta, segundos)."""
        t0 = time.time()
        r = self.llama('delphi_designer', {'command': 'insert', 'path': self.dfm, 'items': TANDA}, latido)
        return r, time.time() - t0

    def frena(self, acaba, parado):
        """Los ayudantes de este servidor, los que haya en cada momento: PARADO segundos parados de cada (PARADO + 0,025)."""
        while not acaba.is_set():
            suyos = [p for p in mc.renderizadores_hijos_de(self.proc.pid) if mc.suspende(p)]
            acaba.wait(parado)
            for p in suyos:
                mc.reanuda(p)
            time.sleep(0.025)


def lee(f):
    with open(f, 'rb') as h:
        return h.read()


def p1(s):
    acaba = threading.Event()
    antes = lee(s.dfm), lee(s.pas)
    threading.Thread(target=s.frena, args=(acaba, PARADO), daemon=True).start()
    try:
        r, dt = s.inserta(False)
    finally:
        acaba.set()
    check('P1 sin progressToken: DSGN-254 entre %.0f s y el minuto y medio, y nada escrito' % SIN_LATIDO,
          mc.es(r, 'SR_DESIGNER_LOTE_SIN_TIEMPO_FMT') and SIN_LATIDO <= dt < 90 and (lee(s.dfm), lee(s.pas)) == antes,
          ('%.1f s' % dt, r[:300]))


def p2(s):
    acaba = threading.Event()
    res = {}
    threading.Thread(target=s.frena, args=(acaba, PARADO), daemon=True).start()
    hilo = threading.Thread(target=lambda: res.setdefault('r', s.inserta(True)))
    try:
        hilo.start()
        time.sleep(5)
        antes = lee(s.dfm), lee(s.pas)
        re_ = s.llama('delphi_edit', {'path': s.pas, 'adduses': 'System.DateUtils'}, agente='agente-b')
        rs = s.llama('delphi_designer', {'command': 'set', 'path': s.dfm, 'component': 'Viejo', 'prop': 'Caption',
                                         'value': 'otro'}, agente='agente-b')
        rl = s.llama('delphi_read', {'path': s.dfm, 'toline': 3}, agente='agente-b')
        nueva = os.path.join(os.path.dirname(s.dfm), 'UDeOtro.pas')
        rc = s.llama('delphi_create', {'kind': 'unit', 'name': 'UDeOtro', 'dir': os.path.dirname(s.dfm)}, agente='agente-b')
        check('fixture: la tanda seguia en marcha', hilo.is_alive(), res)
        check('P4 una unidad nueva en la carpeta de ese form, si (revisor de la 1.38; ROJO en 7c8eadcc: SYS-043)',
              not mc.fallo(rc) and os.path.isfile(nueva), rc[:300])
        for tool, args in (('delphi_delete', {}), ('delphi_move', {'dest': os.path.dirname(s.dfm) + 'Otra'})):
            rb = s.llama(tool, dict(args, path=os.path.dirname(s.dfm)), agente='agente-b')
            check('P4 %s de la carpeta entera: SYS-043, y sigue ahi (revisor de la 1.38; ROJO en b6ae1e23: la edicion acababa en '
                  'SYS-006 INTERNAL)' % tool, mc.es(rb, 'SR_SYS_OPERACION_EN_CURSO_FMT') and os.path.isfile(s.dfm), rb[:300])
        check('P4 editar la unidad de un form que se esta editando: SYS-043 y nada cambia',
              mc.es(re_, 'SR_SYS_OPERACION_EN_CURSO_FMT') and (lee(s.dfm), lee(s.pas)) == antes, re_[:300])
        check('P4 ...un set de ese form: SYS-043', mc.es(rs, 'SR_SYS_OPERACION_EN_CURSO_FMT'), rs[:300])
        check('P4 ...leerlo contesta y lleva SYS-044', mc.es(rl, 'SN_SYS_OPERACION_EN_CURSO_FMT') and 'object' in rl, rl[-400:])
        hilo.join(300)
    finally:
        acaba.set()
    r, dt = res.get('r', ('', 0))
    check('P2 con progressToken la misma tanda se escribe entera, pasados los %.0f s (ROJO sin el arreglo)' % SIN_LATIDO,
          (mc.como_json(r) or {}).get('inserted') == [i['component'] for i in TANDA] and SIN_LATIDO < dt < CON_LATIDO and
          b'object Boton14: TButton' in lee(s.dfm), ('%.1f s' % dt, r[:300]))
    r = s.llama('delphi_edit', {'path': s.pas, 'adduses': 'System.DateUtils'}, agente='agente-b')
    check('P4 ...y al acabar, la edicion pasa', not mc.fallo(r) and b'System.DateUtils' in lee(s.pas), r[:300])


def p3(s):
    acaba = threading.Event()
    antes = lee(s.dfm), lee(s.pas)
    threading.Thread(target=s.frena, args=(acaba, 600), daemon=True).start()
    time.sleep(0.5)
    try:
        t0 = time.time()
        r = s.llama('delphi_designer', {'command': 'insert', 'path': s.dfm, 'classname': 'TButton', 'component': 'B'}, True)
        dt = time.time() - t0
    finally:
        acaba.set()
    check('P3 con progressToken y el form colgado al cargar: DSGN-185 tras una carga (menos de %.0f s, no %.0f), nada escrito'
          % (UNA_CARGA + 15, CON_LATIDO),
          mc.es(r, 'SR_DESIGNER_JUEZ_TARDO_FMT') and dt < UNA_CARGA + 15 and (lee(s.dfm), lee(s.pas)) == antes,
          ('%.1f s' % dt, r[:300]))


def p5(s):
    r = s.llama('delphi_edit', {'path': s.pas, 'insert': 'rutina-global', 'visible': True,
                                'code': 'function Cuenta: Integer;\nbegin\n  Result := 1;\nend;'})
    check('fixture: una funcion que renombrar', not mc.fallo(r), r[:200])
    linea = next(i for i, l in enumerate(open(s.pas, encoding='utf-8-sig').read().split('\n')) if l.startswith('function Cuenta'))
    res = {}
    hilo = threading.Thread(target=lambda: res.setdefault('r', s.llama('delphi_rename_symbol', {
        'path': s.pas, 'line': linea, 'character': 9, 'newname': 'Cuantos', 'mode': 'apply'}, True)))
    hilo.start()
    visto, n = '', 0
    # un ancla que no existe: negada tambien si la dejan pasar, y no escribe nada
    while hilo.is_alive() and not visto:
        r = s.llama('delphi_edit', {'path': s.pas, 'old': 'esta linea no existe', 'new': 'x'}, agente='agente-b')
        n += 1
        if mc.es(r, 'SR_SYS_OPERACION_EN_CURSO_FMT'):
            visto = r
        time.sleep(0.05)
    hilo.join(300)
    check('P5 editar el fichero de un rename apply en marcha: SYS-043 (ROJO sin el arreglo)',
          'delphi_rename_symbol' in visto, (n, r[:200], str(res.get('r'))[:300]))
    check('P5 ...y el rename acaba bien', not mc.fallo(res.get('r', '')) and lee(s.pas).count(b'function Cuantos: Integer;') == 2,
          str(res.get('r'))[:2000])


servidores = []
try:
    casos = [(p1, 'antiguo'), (p2, 'moderno'), (p3, 'colgado')]
    for _f, n in casos:
        s = Servidor(n)
        servidores.append(s)
        s.prepara()
    hilos = [threading.Thread(target=f, args=(s,)) for (f, _n), s in zip(casos, servidores)]
    for h in hilos:
        h.start()
    for h in hilos:
        h.join()
    p5(servidores[1])
finally:
    for s in servidores:
        for p in mc.renderizadores_hijos_de(s.proc.pid):
            mc.reanuda(p)
        s.proc.kill()
    mc.borra(BASE)
mc.fin('plazo con latidos 1.38')
