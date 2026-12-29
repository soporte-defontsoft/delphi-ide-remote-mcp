"""1.37.0: lo demas que encontro la pasada del paisaje sobre todo src (cierre-1-37-0 del vault), medido el
22-dic-2026.

  E5 adb devices y discover con un adb que falla: su fallo, no una lista vacia
  A4 un changeset que falla tras un move que solo cambia mayusculas: el fichero vuelve con su nombre
  A6 delphi_list dirs=true de una carpeta que no se deja listar: GUARD-040, como en el modo de ficheros
  C3 view ensena el SDK que toma el build cuando el IDE no tiene uno por defecto: el unico instalado; con dos, ninguno
  A5 purgar lo mio con un enlace dentro que lleva a la papelera de otro: se purga, y lo de detras ni se toca
  E6 un perfil quitado y vuelto a dar (otra maquina): el nodo de escritorio se vuelve a subir
(E4, el plazo de git con LFS, se midio a mano: pide una descarga de mas de un minuto)

Usage:  python tests/python/test_paisaje_137_resto.py [path-to-DelphiLspMcp.exe]
"""
import os, re, shutil, socket, subprocess, threading
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.larga(mc.carpeta('paisaje_137_resto'))
J = os.path.join(BASE, 'jail')
os.makedirs(J)

# un "servidor de adb" que cuelga a todo el que llama: adb no puede hablar con su demonio
falso = socket.socket()
falso.bind(('127.0.0.1', 0))
falso.listen(20)


def cuelga():
    while True:
        try:
            c, _ = falso.accept()
            c.sendall(b'FAIL0004nope')
            c.close()
        except OSError:
            return


threading.Thread(target=cuelga, daemon=True).start()
s = mc.Stdio(mc.copia_exe(os.path.join(BASE, 'srv')), mc.entorno({
    'DELPHI_MCP_ROOTS': J, 'DELPHI_MCP_ALLOW_REMOTE_RUN': '1', 'DELPHI_MCP_ADB_DEVICES': 'all',
    'ANDROID_ADB_SERVER_PORT': str(falso.getsockname()[1])}),
    nombre='paisaje-137-resto', t=300)
try:
    # E5
    r = s.call('delphi_adb', {'command': 'devices'}, t=120)
    if mc.es(r, 'SR_ADB_NO_SDK'):
        print('NOTA: E5 no se mide: sin adb en esta maquina')
    else:
        check('E5 adb devices con un adb que no llega a su servidor: el fallo de adb (ROJO: devices [])',
              (mc.abre(r, 'SR_ADB_FALLO_FMT') or mc.abre(r, 'SR_ADB_FALLO_SIN_TEXTO_FMT'))
              and '"devices":[]' not in r.replace(' ', ''), r[:500])
        r = s.call('delphi_adb', {'command': 'discover'}, t=120)
        check('E5 ...y discover, que tiene su rama', mc.abre(r, 'SR_ADB_FALLO_FMT') or mc.abre(r, 'SR_ADB_FALLO_SIN_TEXTO_FMT'),
              r[:500])

    # A4
    f = os.path.join(J, 'ufoo.pas')
    mc.escribe_bytes(f, b'unit ufoo;\r\ninterface\r\nimplementation\r\nend.\r\n')
    x = os.path.join(J, 'x.txt')
    mc.escribe_bytes(x, b'uno\r\n')
    cid = mc.id_changeset(s.call('delphi_changeset', {'command': 'begin'}))
    s.call('delphi_changeset', {'command': 'stage', 'id': cid, 'kind': 'move', 'path': f, 'dest': os.path.join(J, 'UFoo.pas')})
    s.call('delphi_changeset', {'command': 'stage', 'id': cid, 'kind': 'edit', 'path': x, 'old': 'uno', 'new': 'dos'})
    p = s.call('delphi_changeset', {'command': 'preview', 'id': cid})
    with mc.bloqueado(x, lectura=True):
        r = s.call('delphi_changeset', {'command': 'commit', 'id': cid})
    nombres = [n for n in os.listdir(J) if n.lower() == 'ufoo.pas']
    check('A4 el lote falla tras un move de mayusculas: ufoo.pas vuelve con su nombre (ROJO: se quedaba UFoo.pas)',
          '"unresolved":0' in p and mc.fallo(r) and nombres == ['ufoo.pas'], (p[-200:], r[:300], nombres))

    # A6
    c = os.path.join(J, 'cerrada')
    os.makedirs(os.path.join(c, 'hija'))
    with mc.ilegible(c):
        r = s.call('delphi_list', {'root': c, 'dirs': True})
    check('A6 dirs=true de una carpeta que no se deja listar: GUARD-040 (ROJO: total 0)',
          mc.fallo(r) and mc.es(r, 'SR_GUARD_CARPETA_ILEGIBLE_FMT'), r[:300])
    r = s.call('delphi_list', {'root': c, 'dirs': True})
    check('A6 control: listable, su hija', 'hija' in r and not mc.fallo(r), r[:300])
finally:
    s.cierra()
    falso.close()

# C3: sin tocar el registro: ninguna plataforma de Apple tiene aqui un Default_ del IDE; si lo tuviera, NOTA
C3 = os.path.join(BASE, 'c3')
os.makedirs(C3)
ad, host = mc.appdata_perfil(BASE, 'x', platform='OSXARM64')
dv = os.path.join(ad, 'Embarcadero', 'BDS', mc.version_activa())
SDK = ('<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup><Profile_platform>OSXARM64'
       '</Profile_platform></PropertyGroup></Project>\n')
s = mc.Stdio(mc.copia_exe(os.path.join(BASE, 'srv3')), mc.entorno({
    'DELPHI_MCP_ROOTS': C3, 'APPDATA': ad, 'DELPHI_MCP_REMOTE_HOSTS': host}), nombre='paisaje-137-sdk', t=300)
try:
    p = os.path.join(C3, 'PSdk', 'PSdk.dproj')
    s.call('delphi_create', {'kind': 'project-console', 'name': 'PSdk', 'dir': os.path.dirname(p)}, t=120)
    s.call('delphi_config', {'command': 'add-platform', 'project': p, 'platform': 'OSXARM64'})

    def sdk():
        m = re.search(r'\{[^{}]*OSXARM64[^{}]*\}', s.call('delphi_config', {'command': 'view', 'project': p}))
        return re.findall(r'"sdk(?:Source)?":"([^"]*)"', m.group(0) if m else '')
    antes = sdk()
    # (si la vista falla o cambia de forma, [] : no es "ya tiene uno", es que no se ve)
    check('C3 fixture: la vista dice el SDK de OSXARM64 y de donde sale', len(antes) == 2, antes)
    if len(antes) == 2 and antes != ['', 'none']:
        print('NOTA: C3 no se mide: esta maquina ya tiene un SDK para OSXARM64 (%s)' % antes)
    else:
        mc.escribe_bytes(os.path.join(dv, 'mcpvuno.sdk'), SDK.encode())
        uno = sdk()
        mc.escribe_bytes(os.path.join(dv, 'mcpvdos.sdk'), SDK.encode())
        check('C3 view: el unico SDK instalado, el que toma el build (ROJO: none); con dos, ninguno',
              uno == ['mcpvuno.sdk', 'installed'] and sdk() == ['', 'none'], (uno, sdk()))
finally:
    s.cierra()

# A5
A5, SRV5 = os.path.join(BASE, 'a5'), os.path.join(BASE, 'srv5')
os.makedirs(A5)
exe, puerto = mc.copia_exe(SRV5), mc.puerto_libre()
with open(os.path.join(SRV5, 'settings.ini'), 'w') as f:
    f.write('[Workspace.Bateria]\nToken=bateria-resto\nRoots=%s\n' % A5)
proc = mc.lanza_http(exe, puerto, mc.entorno({'DELPHI_MCP_ROOTS': A5, 'DELPHI_MCP_BIND_IP': '127.0.0.1'}))
try:
    cli = mc.Http(puerto, 'bateria-resto')
    alice, bob = cli.session('alice'), cli.session('bob')
    de_bob, mia = os.path.join(A5, 'debob', 'z.txt'), os.path.join(A5, 'mia')
    os.makedirs(os.path.dirname(de_bob))
    os.makedirs(mia)
    mc.escribe_bytes(de_bob, b'de bob')
    cli.call('delphi_delete', {'path': de_bob}, sid=bob)
    copia = mc.copias(os.path.dirname(de_bob), 'z.txt', 'CAJON_BORRADOS')[0]
    subprocess.run(['cmd', '/c', 'mklink', '/J', os.path.join(mia, 'enlace'), os.path.dirname(copia)], capture_output=True)
    cli.call('delphi_delete', {'path': mia}, sid=alice)
    tirada = mc.copias(A5, 'mia', 'CAJON_BORRADOS')[0]
    habia = os.path.lexists(os.path.join(tirada, 'enlace'))
    r = cli.call('delphi_delete', {'path': tirada, 'purge': True}, sid=alice)
    check('A5 purgar lo mio con un enlace a la papelera de bob: se purga, y lo de bob sigue (ROJO: FILE-008)',
          habia and mc.abre(r, 'SN_FILE_PURGED_FMT') and not os.path.exists(tirada) and mc.bytes_de(copia) == b'de bob',
          (habia, r[:300]))
finally:
    proc.kill()

# E6: el nodo es un fichero cualquiera (el stub no arranca ninguno de escritorio): solo se mira si SUBE. remove-profile
# borra el asiento del registro de ese nombre, que no existe: no se crea nada en el del IDE
PERFIL, B6 = 'mcpvresto137', os.path.join(BASE, 'e6')
SRV6, SCRATCH, LOG = os.path.join(B6, 'srv'), os.path.join(B6, 'scratch'), os.path.join(B6, 'paclient.log')
exe = mc.copia_exe(SRV6)
lanzador = mc.nodo_junto(SRV6)
mc.escribe_bytes(os.path.join(SRV6, 'node', 'McpDesktopNode.exe'), b'no es un nodo')
os.makedirs(SCRATCH)
ad, host = mc.appdata_perfil(B6, PERFIL)
perfil = os.path.join(ad, 'Embarcadero', 'BDS', mc.version_activa(), PERFIL + '.profile')
xml = mc.bytes_de(perfil)
s = mc.Stdio(exe, mc.entorno({
    'DELPHI_MCP_ROOTS': B6, 'DELPHI_MCP_PACLIENT': mc.paclient_falso('paisaje_137_resto'), 'MCP_STUB_SCRATCH': SCRATCH,
    'MCP_STUB_LOG': LOG, 'MCP_STUB_RUNJOB_EXE': lanzador, 'DELPHI_MCP_ALLOW_REMOTE_RUN': '1',
    'DELPHI_MCP_REMOTE_RUN_PROJECTS': '*', 'DELPHI_MCP_DESKTOP_HOSTS': '*', 'APPDATA': ad,
    'DELPHI_MCP_REMOTE_HOSTS': host}), nombre='paisaje-137-nodo', t=300)
try:
    def sube():
        antes = len((mc.bytes_de(LOG) or b'').splitlines())
        s.call('delphi_desktop', {'command': 'status', 'profile': PERFIL}, t=180)
        return any(b'--put' in x and b'McpDesktopNode.exe' in x and b'.job' not in x
                   for x in (mc.bytes_de(LOG) or b'').splitlines()[antes:])
    primera, repetida = sube(), sube()
    s.call('delphi_paserver', {'command': 'remove-profile', 'profile': PERFIL})
    quitado = not os.path.exists(perfil)
    for x in os.listdir(SCRATCH):
        shutil.rmtree(os.path.join(SCRATCH, x), ignore_errors=True)
    mc.escribe_bytes(perfil, xml)
    check('E6 el perfil quitado y dado otra vez: el nodo se vuelve a subir (ROJO: se daba por puesto)',
          (primera, repetida, quitado, sube()) == (True, False, True, True), (primera, repetida, quitado))
finally:
    s.cierra()

mc.borra(BASE)
mc.fin('1.37.0: lo demas de la pasada del paisaje sobre todo src')
