"""1.37.0: lo demas que encontro la pasada del paisaje sobre todo src (cierre-1-37-0 del vault), medido el
22-dic-2026.

  E5 adb devices y discover con un adb que falla: su fallo, no una lista vacia
  A4 un changeset que falla tras un move que solo cambia mayusculas: el fichero vuelve con su nombre
  A6 delphi_list dirs=true de una carpeta que no se deja listar: GUARD-040, como en el modo de ficheros

Usage:  python tests/test_paisaje_137_resto.py [path-to-DelphiLspMcp.exe]
"""
import os, socket, threading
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
              mc.fallo(r) and '"devices":[]' not in r.replace(' ', ''), r[:500])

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

mc.borra(BASE)
mc.fin('1.37.0: lo demas de la pasada del paisaje sobre todo src')
