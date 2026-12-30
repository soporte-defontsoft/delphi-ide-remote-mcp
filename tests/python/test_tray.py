# -*- coding: utf-8 -*-
"""E2E battery for the TRAY host (/gui) - the mode nobody had ever tested.

Las 51 baterias que existian arrancan el exe en modo TERMINAL: 36 por stdio y
13 con --http. El modo bandeja, que es EL QUE CORRE EN PRODUCCION, tenia cero.
Eso significa que las tres diferencias reales del host de bandeja no las
cubria nadie:

  - hace FreeConsole al arrancar: cualquier cosa que escriba en la consola
    despues de eso levanta un error de E/S en un proceso que ya no la tiene
  - corre dentro de un bucle de mensajes VCL, no en un main lineal
  - coge el puerto de settings.ini y solo de ahi (RunTray ignora la linea de
    comandos: CreateHttpServer(0))

  T1  la bandeja levanta el HTTP que dice settings.ini, sin puerto en la
      linea de comandos, y contesta initialize
  T2  el bloque "server" dice la verdad sobre quien contesta: modo bandeja,
      transporte http, y el pid es el del proceso que hemos lanzado
  T3  NO HAY DERIVA entre hosts: el mismo exe con el mismo settings.ini
      sirve exactamente las mismas tools en bandeja y en terminal. El .dpr
      lo promete ("one project cannot drift"); esto lo mide
  T4  FreeConsole no rompe ninguna tool: una tanda representativa contesta,
      incluida una que arranca un hijo DelphiLSP
  T5  cerrar la bandeja A LO BRUTO (taskkill /F, que es como se cierra de
      verdad) no deja hijos DelphiLSP huerfanos
  T6  el host de SERVICIO, en lo unico que se deja medir sin el SCM: el
      proceso SE VA cuando el despachador de servicios vuelve. En produccion
      se quedaba 30 s tras cada parada, hasta que el SCM lo mataba

  T7  una segunda copia con el mismo puerto lo dice en un cuadro y se
      cierra sola; la primera sigue atendiendo

Usage:  python tests/python/test_tray.py [path-to-DelphiLspMcp.exe]
"""
import json
import os
import shutil
import subprocess
import time
import mcp_cliente as mc
from mcp_cliente import check

REPO = mc.REPO
BASE = mc.carpeta('tray')
EXE = mc.copia_exe(BASE)
# Git tiene su propia jaula completa; .git comun de un worktree queda fuera.
GIT_REPO = os.path.join(BASE, 'git-fixture')
subprocess.run(['git', 'init', '-b', 'main', GIT_REPO],
               check=True, capture_output=True)

TOK = 'tray-bat'
PORT_GUI = mc.puerto_libre()
PORT_TERM = mc.puerto_libre()

# La jaula es el repo de verdad: las tools de LSP necesitan un proyecto real
# para tener algo que decir. Esta bateria SOLO LEE - no edita nada aqui -, y el
# repo va de SOLO LECTURA: con escritura sobre el repo vivo, un guardian que
# volviera atras lo tocaria (revisor de baterias de la 1.27, como round31 R1)
open(os.path.join(BASE, 'settings.ini'), 'w').write('\n'.join([
    '[Server]',
    'Port=%d' % PORT_GUI,
    'BindIP=127.0.0.1',        # explicito: nada de pedir permiso al firewall
    '',
    '[Workspace.Bandeja]',
    'Token=%s' % TOK,
    'Roots=%s' % BASE,
    'ReadOnlyRoots=%s' % REPO,
    '',
]))


class NoArranca(Exception):
    """La bandeja no levanto: T1 ya lo ha dicho en rojo y el resto no tiene
    contra quien medir. Antes era un SystemExit a secas: salia con rc=0 y sin
    resumen."""


def contesta(r):
    """Una respuesta de tools/call que es un EXITO: con texto y sin isError
    (un "error: ..." o un "RECHAZADO" en prosa llegan con isError)."""
    res = (r or {}).get('result') or {}
    c = res.get('content') or [{}]
    return 'error' not in (r or {}) and res.get('isError') is not True and bool(c[0].get('text'))


# los DelphiLSP.exe hijos de un proceso: el lector comun (era de aqui)
hijos_lsp = mc.hijos_lsp


def vivo(pid):
    out = subprocess.run(
        ['powershell', '-NoProfile', '-Command',
         "if (Get-Process -Id %d -ErrorAction SilentlyContinue) "
         "{ 'si' } else { 'no' }" % pid],
        capture_output=True, text=True, timeout=30).stdout
    return 'si' in out


# sin las DELPHI_MCP_* de quien lanza la bateria: el puerto, la jaula y el
# token salen de SU settings.ini y de nada mas
# Las dos bandejas (T7 abre otra), en un escritorio aparte: ni su icono ni su cuadro salen en el de quien corre la
# bateria (David, 30-dic-2026: dos iconos iguales en su maquina, y habia que saber de quien era cada uno)
APARTE = mc.EscritorioAparte('mcp-bateria-tray')
gui = APARTE.lanza('"%s" /gui' % EXE, BASE, mc.entorno())
# su hilo principal, medido VIVO: T5 la cierra a lo bruto (es lo que mide) y sus
# atomos globales del RTL se recogen despues (mc.atomos_rtl_recoge; 19-oct-2026)
TID_GUI = mc.hilo_principal(gui.pid)
# el terminal, por EL lanzador del arnes: al final se PARA (no taskkill)
term = mc.lanza_http(EXE, PORT_TERM, mc.entorno(), espera=False)
try:
    # ---------------------------------------------------------------- T1
    # el host de bandeja levanta VCL antes que el HTTP: tarda mas que el
    # terminal. Se espera al PUERTO, no a un sleep a ojo
    arriba = mc.espera_puerto(PORT_GUI, gui, 40)
    check('T1 la bandeja levanta el puerto de settings.ini (%d)' % PORT_GUI,
          arriba, 'no escucha en 40s')
    if not arriba:
        raise NoArranca

    cg = mc.Http(PORT_GUI, TOK)
    cg.session('tray-bat')
    ini = cg.init
    check('T1b initialize contesta',
          bool(ini and ini.get('result', {}).get('serverInfo')), ini)

    # ---------------------------------------------------------------- T2
    r = cg.call_msg('delphi_workspace', {})
    txt = r['result']['content'][0]['text']
    d = json.loads(txt)
    srv = d.get('server') or {}
    check('T2 el bloque server dice modo bandeja (tray)',
          srv.get('mode') == 'tray', srv.get('mode'))
    check('T2b dice transporte http', srv.get('transport') == 'http',
          srv.get('transport'))
    check('T2c el pid es el proceso que hemos lanzado (%d)' % gui.pid,
          srv.get('pid') == gui.pid, '%s vs %s' % (srv.get('pid'), gui.pid))

    # ---------------------------------------------------------------- T3
    mc.espera_puerto(PORT_TERM, term, 30)
    ct = mc.Http(PORT_TERM, TOK)
    ct.session('tray-bat')
    a = cg.request('tools/list')
    b = ct.request('tools/list')
    na = sorted(t['name'] for t in a['result']['tools'])
    nb = sorted(t['name'] for t in b['result']['tools'])
    check('T3 bandeja y terminal sirven las MISMAS tools (%d)' % len(na),
          na == nb, 'solo bandeja: %s | solo terminal: %s' %
          (set(na) - set(nb), set(nb) - set(na)))

    # ---------------------------------------------------------------- T4
    # Sin consola (FreeConsole), cualquier escritura a Output seria un error
    # de E/S. Se ejercitan tools de distinta naturaleza, la ultima de las que
    # levantan el motor LSP.
    tanda = [
        ('delphi_help', {'command': 'tasks'}),
        ('delphi_list', {'root': os.path.join(REPO, 'src')}),
        ('delphi_read', {'path': os.path.join(REPO, 'src', 'Server', 'Lsp.Texts.pas'),
                         'fromline': 1, 'toline': 20}),
        ('delphi_search', {'root': os.path.join(REPO, 'src'),
                           'query': 'SERVER_VERSION'}),
        ('delphi_git', {'repo': GIT_REPO, 'command': 'status'}),
        ('delphi_symbols', {'path': os.path.join(REPO, 'src', 'Server',
                                                 'Lsp.Service.pas')}),
    ]
    for tool, args in tanda:
        try:
            r = cg.call_msg(tool, args)
            t = r['result']['content'][0]['text']
            check('T4 %s contesta sin consola (%d bytes)' % (tool, len(t)),
                  contesta(r), t[:120])
        except Exception as e:
            check('T4 %s contesta sin consola' % tool, False, e)

    try:
        r = cg.call_msg('delphi_diagnostics',
                        {'path': os.path.join(REPO, 'src', 'Server', 'Lsp.Texts.pas')},
                        180)
        t = r['result']['content'][0]['text']
        check('T4b delphi_diagnostics (motor LSP) contesta en bandeja',
              contesta(r), t[:160])
    except Exception as e:
        check('T4b delphi_diagnostics (motor LSP) contesta en bandeja',
              False, e)

    # ---------------------------------------------------------------- T7
    # una segunda copia con el mismo puerto: se quedaba en la bandeja sin atender a nadie, con el motivo en el globo del
    # icono
    SEGUNDA = os.path.join(BASE, 'segunda')
    EXE2 = mc.copia_exe(SEGUNDA)
    shutil.copy(os.path.join(BASE, 'settings.ini'), SEGUNDA)
    otra = APARTE.lanza('"%s" /gui' % EXE2, SEGUNDA, mc.entorno())
    dicho = APARTE.cuadro(otra.pid, 30)
    check('T7 la segunda copia con el mismo puerto (%d) lo dice en un cuadro, con el puerto y lo que hace. ROJO contra '
          '1.40.0: se quedaba callada en la bandeja' % PORT_GUI,
          str(PORT_GUI) in dicho and 'This copy closes now.' in dicho, dicho[:300] or 'ningun cuadro en 30 s')
    rc2 = otra.wait(20)
    check('T7b ...y al cerrarlo se va sola, con codigo 1. ROJO contra 1.40.0', rc2 == 1, 'rc=%s (None = sigue viva)' % rc2)
    check('T7c la primera sigue atendiendo', contesta(cg.call_msg('delphi_workspace', {})))

    # ---------------------------------------------------------------- T5
    hijos = hijos_lsp(gui.pid)
    check('T5 la bandeja tiene hijos DelphiLSP que perder (%d)' % len(hijos),
          len(hijos) > 0,
          'ninguno: T5b no estaria midiendo nada')
    subprocess.run(['taskkill', '/F', '/PID', str(gui.pid)],
                   capture_output=True, timeout=60)
    # se ESPERA a que se vayan (hasta 15 s), no un sleep de 3 a ojo: con la maquina cargada un hijo que
    # tardaba en irse daba un rojo falso (revisor de baterias de la 1.27)
    for _ in range(15):
        vivos = [p for p in hijos if vivo(p)]
        if not vivos:
            break
        time.sleep(1)
    check('T5b cerrada a lo bruto no deja DelphiLSP huerfanos',
          not vivos, 'siguen vivos: %s' % vivos)
except NoArranca:
    pass
finally:
    try:
        subprocess.run(['taskkill', '/F', '/T', '/PID', str(gui.pid)],
                       capture_output=True, timeout=60)
        gui.wait(15)
    except Exception:
        pass
    mc.atomos_rtl_recoge(gui.pid, TID_GUI)
    APARTE.cierra()
    try:
        term.kill()
    except Exception:
        pass

# ---------------------------------------------------------------- T6
# Lanzado a mano, el despachador de servicios falla al instante (no lo lanzo
# el SCM); el hilo de arranque manda entonces WM_QUIT a la ventana de la
# aplicacion de la VCL y el hilo principal tiene que salir de su bucle. El exe
# es de consola y esa aplicacion NO TENIA ventana: el WM_QUIT iba a la cola de
# quien lo mandaba, el principal no salia nunca, y en produccion el proceso
# seguia 30 s tras cada parada, sin pasar por las finalizaciones, hasta que el
# SCM lo mataba (medido el 30-sep-2026: tres despliegues de tres; y esta misma
# copia, lanzada asi, no se iba nunca). Deja una linea en el Visor de eventos
# (la aplicacion de servicio apunta el error del despachador al acabar).
# El tope, por DEBAJO de los 30 s a los que el SCM lo mataba: uno que se fuese a
# los 35 seguiria muriendo sin finalizar en produccion. Y un TESTIGO de que
# corrio la rama de servicio: no escribe nada en stderr (si --service dejase
# de reconocerse, el modo terminal veria el fin de su entrada y saldria tambien
# con 0, pero habiendo escrito su arranque ahi).
t0 = time.time()
svc = subprocess.Popen([EXE, '--service'], env=mc.entorno(), stdin=subprocess.DEVNULL,
                       stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, creationflags=0x08000000)
try:
    _, err = svc.communicate(timeout=20)
    rc = svc.returncode
except subprocess.TimeoutExpired:
    rc = None
    mc.mata_y_recoge(svc)
    _, err = svc.communicate()
check('T6 el host de servicio lanzado sin el SCM se va SOLO (%.1f s): su bucle principal acaba cuando el '
      'despachador de servicios vuelve' % (time.time() - t0), rc == 0 and not err,
      'rc=%s (None = seguia vivo a los 20 s y se le mato), stderr=%r' % (rc, (err or b'')[:160]))

mc.fin('test_tray')
