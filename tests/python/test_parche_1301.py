# -*- coding: utf-8 -*-
"""1.30.1: los fallos que la medida del 1-dic-2026 dio por reales (plan-1-30-1), los que se ven por stdio.
F3 y F4 (el escritorio) van en test_desktop_1301.

  F1 delphi_textedit sobre un enlace duro a un fichero de FUERA de las raices: la negativa de la puerta de leer
     (GUARD-041) sea el fichero binario o de texto. Leia los bytes ANTES de la puerta, y uno binario contestaba
     TEXT-008: un oraculo de "es binario" sobre un fichero que la sesion no lee (medido en vivo)
  F1d/F1e el mismo oraculo en delphi_designer set (un form) y delphi_styles set (un estilo): pasaban solo la puerta
     de ESCRIBIR y miraban la cabecera a pelo, y uno binario contestaba DSGN/STYLE "binario" (revisores de la 1.30.1)
  F2 el log no lleva el valor de una clave secreta, sea del tipo que sea: un numero, un objeto, una lista, por la
     peticion JSON y por el barrido literal de una que no lo es. Solo se tapaba una cadena, y el binder liga un
     numero o un objeto en un parametro de texto
  F5 delphi_create kind=form-frame-vcl / form-datamodule (no estan en la tabla de kinds): CREATE-034 y nada creado.
     Entraban por el prefijo "form-" y se saltaban la regla de los parametros: content y eol, ignorados. Y con un
     blanco dentro ("form- frame-vcl", "project- vcl"), que la primera forma de F5 dejaba: quien crea lo recorta
     (revisores de la 1.30.1)
  F6 "from" de un lote con una clave que no es suya ("toLine") o un entero que no lo es ("2x"): EDIT-141 / EDIT-110
     y nada escrito, en delphi_textedit y en delphi_edit. Tomaba UNA linea en silencio. Y "toline": 0, que la
     primera forma de F6 leia como "no vino" y volvia a tomar una linea (revisores de la 1.30.1): rango al reves
  F2c el barrido literal pregunta al lector de claves del arbol: pass_word, pass_file y una clave en mayusculas
     con un blanco antes de sus dos puntos se tapan (tenia su propia lista literal), y un salto de linea tras los
     dos puntos tambien (un cuerpo HTTP roto; por stdio no viaja un salto)
  F7 -readonly y /readonly arrancan en solo lectura, y -http PUERTO escucha: solo se leia la grafia con "--"
  F7c y en la BANDEJA (/gui -readonly): solo lo leia el modo terminal, y la bandeja y el servicio arrancaban en
     lectura-escritura sin decir nada aunque la cabecera del .dpr dice "any mode" (revisores de la 1.30.1). El
     servicio no se arranca sin el SCM: comparte la misma linea del bloque principal

Uso:  python tests/python/test_parche_1301.py [ruta-a-DelphiLspMcp.exe]
"""
import atexit
import json
import os
import subprocess
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('parche_1301')
atexit.register(mc.borra, BASE)  # tambien si algo revienta a medias: los enlaces duros no se quedan en %TEMP%
JAIL = os.path.join(BASE, 'jail')    # la unica raiz
FUERA = os.path.join(BASE, 'fuera')  # fuera de toda raiz: las victimas de F1
for _d in (JAIL, FUERA):
    os.makedirs(_d)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'))
ENV = mc.entorno({'DELPHI_MCP_ROOTS': JAIL})


def bytes_de(p):
    with open(p, 'rb') as f:
        return f.read()


def escribe(p, datos):
    with open(p, 'wb') as f:
        f.write(datos)


def corto(t):
    return ' '.join(str(t).split())[:260]


def negativa_de_enlace_duro(t):
    """La puerta de leer sobre un enlace duro: GUARD-041 (tiene un nombre fuera) o GUARD-042 (Windows no lista sus
    nombres: medido en %TEMP%, donde vive esta bateria). Las dos dicen "Nothing was read"."""
    return mc.es(t, 'SR_JAIL_ENLACE_DURO_FMT') or mc.es(t, 'SR_JAIL_ENLACE_DURO_SIN_NOMBRES_FMT')


srv = mc.Stdio(EXE, ENV, nombre='parche-1301', t=300, lee_stderr=True)
try:
    # ------------------------------------------------------------------ F1
    VBIN = os.path.join(FUERA, 'victima.bin')
    VTXT = os.path.join(FUERA, 'victima.txt')
    BIN = b'MZ\x90\x00\x03\x00\x00\x00\x04\x00' + b'\x00' * 64
    TXT = b'victima de texto\r\n'
    escribe(VBIN, BIN)
    escribe(VTXT, TXT)
    EBIN = os.path.join(JAIL, 'enlace-bin.txt')
    ETXT = os.path.join(JAIL, 'enlace-txt.txt')
    os.link(VBIN, EBIN)
    os.link(VTXT, ETXT)
    r = srv.call('delphi_textedit', {'path': EBIN, 'old': 'x', 'new': 'y'})
    check('F1 enlace duro a un BINARIO de fuera: la puerta de leer (GUARD-041/042), no "parece binario" (TEXT-008)',
          negativa_de_enlace_duro(r) and not mc.es(r, 'SR_TEXT_PARECE_BINARIO_FMT'), corto(r))
    r = srv.call('delphi_textedit', {'path': ETXT, 'old': 'victima de texto', 'new': 'y'})
    check('F1b control: enlace duro a un TEXTO de fuera: la misma negativa (GUARD-041/042)',
          negativa_de_enlace_duro(r), corto(r))
    check('F1c control: las dos victimas siguen intactas (ninguna de las dos llamadas escribe)',
          bytes_de(VBIN) == BIN and bytes_de(VTXT) == TXT)
    # F1d: un form; F1e: un estilo. Binario y de texto, la misma negativa
    FBIN = b'TPF0\x06TForm1\x05Form1\x00\x00'
    FTXT = b'object Form1: TForm1\r\nend\r\n'
    SBIN = b'FMX_STYLE' + b'\x00' * 24
    VFB, VFT, VSB = (os.path.join(FUERA, n) for n in ('form-bin.fmx', 'form-txt.fmx', 'estilo.style'))
    escribe(VFB, FBIN)
    escribe(VFT, FTXT)
    escribe(VSB, SBIN)
    for nombre, victima in (('enlace-bin.fmx', VFB), ('enlace-txt.fmx', VFT), ('enlace-bin.style', VSB)):
        os.link(victima, os.path.join(JAIL, nombre))
    for nombre in ('enlace-bin.fmx', 'enlace-txt.fmx'):
        r = srv.call('delphi_designer', {'command': 'set', 'path': os.path.join(JAIL, nombre), 'component': 'Form1',
                                         'prop': 'Caption', 'value': "'x'"})
        check('F1d delphi_designer set sobre %s (enlace duro a un form de fuera): la puerta de leer (GUARD-041/042), '
              'no "form binario"' % nombre,
              negativa_de_enlace_duro(r) and not mc.es(r, 'SR_DESIGNER_EDIT_BINARIO_FMT'), corto(r))
    r = srv.call('delphi_styles', {'command': 'set', 'path': os.path.join(JAIL, 'enlace-bin.style'), 'style': 'x',
                                   'prop': 'Visible', 'value': 'True'})
    check('F1e delphi_styles set sobre un enlace duro a un estilo BINARIO de fuera: la puerta de leer, no '
          '"binary" (STYLE)', negativa_de_enlace_duro(r) and not mc.es(r, 'SR_STYLES_BINARY_FMT'), corto(r))
    check('F1f control: las victimas de F1d y F1e siguen intactas',
          bytes_de(VFB) == FBIN and bytes_de(VFT) == FTXT and bytes_de(VSB) == SBIN)

    # ------------------------------------------------------------------ F5
    PDIR = os.path.join(JAIL, 'ppar')
    r = srv.call('delphi_create', {'kind': 'project-vcl', 'name': 'PPar', 'dir': PDIR}, t=120)
    DPROJ = os.path.join(PDIR, 'PPar.dproj')
    check('F5 preparacion: el proyecto', not mc.fallo(r) and os.path.isfile(DPROJ), corto(r))
    for kind, extra in (('form-frame-vcl', {'content': 'unit x;'}), ('form-frame-fmx', {'eol': 'lf'}),
                        ('form-datamodule', {'content': 'unit x;', 'eol': 'lf'}),
                        ('form- frame-vcl', {'content': 'unit x;'})):
        nombre = 'U' + kind.replace('-', '').replace(' ', '')
        a = {'kind': kind, 'name': nombre, 'project': DPROJ}
        a.update(extra)
        r = srv.call('delphi_create', a, t=120)
        check('F5 kind="%s" (no esta en la tabla): CREATE-034 y nada creado' % kind,
              mc.abre(r, 'SR_CREATE_KIND_DEBE_SER_ALL_FMT') and
              not os.path.exists(os.path.join(PDIR, nombre + '.pas')), corto(r))
    PVCL = os.path.join(JAIL, 'pvcl')
    r = srv.call('delphi_create', {'kind': 'project- vcl', 'name': 'PVcl', 'dir': PVCL, 'content': 'x'}, t=120)
    check('F5d kind="project- vcl" (un blanco dentro): CREATE-034 y nada creado (lo creaba, content ignorado)',
          mc.abre(r, 'SR_CREATE_KIND_DEBE_SER_ALL_FMT') and not os.path.exists(PVCL), corto(r))
    r = srv.call('delphi_create', {'kind': 'frame-xyz', 'name': 'UFrX', 'project': DPROJ}, t=120)
    check('F5e control: un frame- inventado sigue con la negativa de su familia (CREATE-021)',
          mc.abre(r, 'SR_CREATE_KIND_DEBE_SER_FORM'), corto(r))
    r = srv.call('delphi_create', {'kind': 'frame-vcl', 'name': 'UFrSi', 'project': DPROJ, 'content': 'x'}, t=120)
    check('F5b control: frame-vcl con content dice el parametro que no va (CREATE-035)',
          mc.abre(r, 'SR_CREATE_NO_VA_CON_KIND_FMT') and 'content' in r, corto(r))
    r = srv.call('delphi_create', {'kind': 'frame-vcl', 'name': 'UFrSi', 'project': DPROJ}, t=120)
    check('F5c control: frame-vcl a secas crea el frame',
          not mc.fallo(r) and os.path.isfile(os.path.join(PDIR, 'UFrSi.pas')), corto(r))

    # ------------------------------------------------------------------ F6
    F6 = os.path.join(JAIL, 'f6.txt')
    ANTES6 = b'uno\r\ndos\r\ntres\r\ncuatro\r\n'
    escribe(F6, ANTES6)
    r = srv.call('delphi_textedit', {'path': F6, 'edits': [
        {'old': 'cuatro', 'from': {'path': F6, 'fromline': 1, 'toLine': 2}}]})
    check('F6 textedit: "from" con "toLine": EDIT-141 que la nombra, y nada escrito',
          mc.abre(r, 'SR_PATCH_FROM_CLAVE_FMT') and '"toLine"' in r and bytes_de(F6) == ANTES6, corto(r))
    escribe(F6, ANTES6)  # cada caso desde el mismo fichero: un rojo que escribe no arrastra a los demas
    r = srv.call('delphi_textedit', {'path': F6, 'edits': [
        {'old': 'cuatro', 'from': {'path': F6, 'fromline': 1, 'toline': '2x'}}]})
    check('F6b textedit: "from.toline" = "2x": EDIT-110, la regla de un entero, y nada escrito',
          mc.abre(r, 'SR_PATCH_EDIT_VALOR_FMT') and 'from.toline' in r and bytes_de(F6) == ANTES6, corto(r))
    PAS = os.path.join(JAIL, 'U6.pas')
    ANTES_PAS = b'unit U6;\r\n\r\ninterface\r\n\r\nimplementation\r\n\r\nend.\r\n'
    escribe(PAS, ANTES_PAS)
    # "toLine" y no "fromLine": sin fromline ya se negaba en la 1.30.0 (EDIT-134); el silencioso era toLine
    r = srv.call('delphi_edit', {'path': PAS, 'edits': [
        {'old': 'implementation', 'from': {'path': PAS, 'fromline': 3, 'toLine': 3}}]})
    check('F6c delphi_edit: "from" con "toLine": EDIT-141, y nada escrito',
          mc.abre(r, 'SR_PATCH_FROM_CLAVE_FMT') and '"toLine"' in r and bytes_de(PAS) == ANTES_PAS, corto(r))
    escribe(F6, ANTES6)
    r = srv.call('delphi_textedit', {'path': F6, 'edits': [
        {'old': 'cuatro', 'from': {'path': F6, 'fromline': 2, 'toline': 0}}]})
    check('F6f textedit: "toline": 0 es un rango al reves (EDIT-135), no "una linea", y nada escrito',
          mc.abre(r, 'SR_PATCH_FROM_RANGO_FMT') and bytes_de(F6) == ANTES6, (corto(r), bytes_de(F6)))
    # ...y el motivo es la regla del rango, no el tamano del fichero: decia "lines 2 to 0 do not exist: it has 4"
    # (Hermes, rondas 1 y 2 del dirigido de la 1.30.1: "confunde, lo invalido es que 0 no es linea")
    check('F6f ...y su motivo dice la regla (toline nunca antes de fromline), no "no existen". ROJO contra el texto '
          'de antes', 'never before fromline' in r and 'do not exist' not in r, corto(r))
    escribe(F6, ANTES6)
    r = srv.call('delphi_textedit', {'path': F6, 'edits': [
        {'old': 'cuatro', 'from': {'path': F6, 'fromline': 1, 'toline': 2}}]})
    check('F6d control: el "from" bien escrito toma sus dos lineas (EDIT-140)',
          mc.es(r, 'SN_PATCH_FROM_TOMADAS_FMT') and bytes_de(F6) == b'uno\r\ndos\r\ntres\r\nuno\r\ndos\r\n',
          (corto(r), bytes_de(F6)))
    escribe(F6, ANTES6)
    r = srv.call('delphi_textedit', {'path': F6, 'edits': [
        {'old': 'cuatro', 'from': {'path': F6, 'fromline': 2}}]})
    check('F6e control: sin toline, UNA linea, como dice EDIT-134',
          mc.es(r, 'SN_PATCH_FROM_TOMADAS_FMT') and bytes_de(F6) == b'uno\r\ndos\r\ntres\r\ndos\r\n',
          (corto(r), bytes_de(F6)))

    # ------------------------------------------------------------------ F2
    SECRETOS = ('12345678', 'secretoobjf2', 'secretoarrf2', 'secretocadf2', '87654321', 'secretolitf2',
                '13572468', 'secretolitpf2', 'secretoupf2')
    srv.call('delphi_help', {'task': 'marcaf2json', 'password': 12345678, 'token': {'k': 'secretoobjf2'},
                             'passkey': ['secretoarrf2'], 'pass_file': 'secretocadf2'})
    # una linea que no es JSON (sin cerrar): el barrido literal
    srv.send('{"jsonrpc":"2.0","id":4242,"method":"tools/call","params":{"name":"delphi_help","arguments":'
             '{"task":"marcaf2lit","password": 87654321, "token": {"a": "secretolitf2"}, "pass_word": 13572468, '
             '"pass_file": "secretolitpf2", "PassKey" : "secretoupf2"')
    srv.call('delphi_help', {})  # que la linea rota se haya leido antes de cerrar
finally:
    srv.cierra()

vistas = [l for l in srv.errores if 'marcaf2json' in l or 'marcaf2lit' in l]
fugas = [l for l in srv.errores if any(s in l for s in SECRETOS)]
check('F2 las dos peticiones estan en el log (si no, "no hay fuga" no habria mirado nada)',
      any('marcaf2json' in l for l in vistas) and any('marcaf2lit' in l for l in vistas),
      [corto(l) for l in srv.errores if 'Received' in l][-4:])
check('F2b ningun valor secreto en el log: ni el numero, ni el objeto, ni la lista, ni la cadena, ni los del '
      'cuerpo que no es JSON', not fugas, [corto(l) for l in fugas][:3])

# ---------------------------------------------------------------------- F7
for n, interruptor in enumerate(('-readonly', '/readonly', '--readonly')):
    ro = mc.Stdio(EXE, ENV, nombre='parche-1301-ro', args=(interruptor,), t=120)
    try:
        p = os.path.join(JAIL, 'ro-%d.txt' % n)
        r = ro.call('delphi_textedit', {'path': p, 'create': True, 'content': 'x'})
        check('F7 %s: solo lectura (READ-002) y nada creado' % interruptor,
              mc.es(r, 'SR_READ_ONLY_FMT') and not os.path.exists(p), corto(r))
    finally:
        ro.cierra()

# F7c: la bandeja, con su settings.ini (su puerto, su token, la misma jaula), como test_tray
TRAYDIR = os.path.join(BASE, 'srvgui')
EXE_GUI = mc.copia_exe(TRAYDIR)
PUERTO_GUI = mc.puerto_libre()
TOK_GUI = 'parche-1301-gui'
with open(os.path.join(TRAYDIR, 'settings.ini'), 'w') as f:
    f.write('\n'.join(['[Server]', 'Port=%d' % PUERTO_GUI, 'BindIP=127.0.0.1', '',
                       '[Workspace.Parche]', 'Token=%s' % TOK_GUI, 'Roots=%s' % JAIL, '']))
# en un escritorio aparte, como test_tray: su icono no sale en el de quien corre la bateria
APARTE = mc.EscritorioAparte('mcp-bateria-parche')
gui = APARTE.lanza('"%s" /gui -readonly' % EXE_GUI, TRAYDIR, mc.entorno())
TID_GUI = mc.hilo_principal(gui.pid)
try:
    arriba = mc.espera_puerto(PUERTO_GUI, gui, 40)
    check('F7c preparacion: la bandeja con -readonly levanta su puerto (%d)' % PUERTO_GUI, arriba, gui.poll())
    if arriba:
        cg = mc.Http(PUERTO_GUI, TOK_GUI)
        cg.session('parche-1301-gui')
        p = os.path.join(JAIL, 'ro-gui.txt')
        r = json.dumps(cg.call_msg('delphi_textedit', {'path': p, 'create': True, 'content': 'x'}))
        check('F7c la bandeja con -readonly: solo lectura (READ-002) y nada creado (arrancaba en lectura-escritura)',
              mc.es(r, 'SR_READ_ONLY_FMT') and not os.path.exists(p), corto(r))
finally:
    subprocess.run(['taskkill', '/F', '/T', '/PID', str(gui.pid)], capture_output=True, timeout=60)
    try:
        gui.wait(15)
    except Exception:
        pass
    mc.atomos_rtl_recoge(gui.pid, TID_GUI)
    APARTE.cierra()

PUERTO = mc.puerto_libre()
# F2c necesita que el cuerpo llegue al log: sin token, el servidor HTTP contesta 401 ANTES de leerlo (medido el
# 2-dic, sonda_f2c). El token sale del settings.ini de su exe (la variable de entorno no vale), con la misma jaula
TOK_HTTP = 'parche-1301-http'
with open(os.path.join(BASE, 'srv', 'settings.ini'), 'w') as f:
    f.write('\n'.join(['[Server]', 'BindIP=127.0.0.1', '',
                       '[Workspace.ParcheHttp]', 'Token=%s' % TOK_HTTP, 'Roots=%s' % JAIL, '']))
http = mc.ServidorHttp([EXE, '-http', str(PUERTO)], env=mc.entorno(), stdin=subprocess.DEVNULL,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                       creationflags=subprocess.CREATE_NEW_PROCESS_GROUP)
try:
    check('F7b -http %d: escucha en ese puerto (sin "--" arrancaba por stdio y salia)' % PUERTO,
          mc.espera_puerto(PUERTO, http, 30), http.poll())
    # F2c: un cuerpo roto con un salto de linea tras los dos puntos de una clave secreta
    mc.post('http://127.0.0.1:%d/mcp' % PUERTO,
            '{"jsonrpc":"2.0","id":7,"method":"tools/call","params":{"name":"delphi_help",'
            '"arguments":{"task":"marcaf2nl","token":\r\n  "secretonlf2"', token=TOK_HTTP, t=30)
finally:
    http.kill()
LOG_HTTP = os.path.join(BASE, 'srv', 'logs', 'actual.log')
try:
    with open(LOG_HTTP, encoding='utf-8', errors='replace') as f:
        log_http = f.read()
except OSError:
    log_http = ''
check('F2c el cuerpo con el salto de linea esta en el log del servidor HTTP (si no, no se miraria nada)',
      'marcaf2nl' in log_http, LOG_HTTP)
check('F2c ...y su valor secreto no (el salto de linea tras los dos puntos lo dejaba en claro)',
      'secretonlf2' not in log_http, [corto(l) for l in log_http.splitlines() if 'secretonlf2' in l][:2])
mc.fin('1.30.1: textedit tras la puerta, secretos de cualquier tipo, kinds, from, interruptores')
