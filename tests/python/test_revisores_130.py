# -*- coding: utf-8 -*-
"""1.30.0: lo que encontraron los tres revisores del paisaje sobre TODO src (30-nov-2026) y entro como arreglo.

  C1 delphi_changeset move de un fichero a su mismo nombre con otras mayusculas: un renombrado, como delphi_move
     (MismaEntrada); se negaba al apilar (CHSET, "ya existe") y al aplicar
  C2 control: un move a un fichero que existe de verdad (otro) sigue negandose
  P1-P3 las cuentas en singular (MsgCuenta): una tanda de UNA edicion ("1 edit"), un changeset de UNA operacion
     sobre UN fichero, una carpeta con UN fichero en delphi_list dirs=true ("1 file"); salian "1 edits"...

Uso:  python tests/python/test_revisores_130.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import sys
import mcp_cliente as mc
from mcp_cliente import check

exe_src = sys.argv[1] if len(sys.argv) > 1 else None
BASE = mc.carpeta('revisores_130')
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=exe_src)
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)


def fichero(nombre, texto):
    ruta = os.path.join(JAIL, nombre)
    open(ruta, 'wb').write(texto.encode('utf-8'))
    return ruta


srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='rev130', t=60)
try:
    # ------------------------------------------------------------ C: changeset move de mayusculas
    uno = fichero('nota.txt', 'uno\r\n')
    cid = mc.id_changeset(srv.call('delphi_changeset', {'command': 'begin'}))
    st = srv.call('delphi_changeset', {'command': 'stage', 'id': cid, 'kind': 'move', 'path': uno,
                                       'dest': os.path.join(JAIL, 'NOTA.txt')})
    srv.call('delphi_changeset', {'command': 'preview', 'id': cid})
    cm = srv.call('delphi_changeset', {'command': 'commit', 'id': cid})
    check('C1 changeset move a sus otras mayusculas: se renombra, como delphi_move (ROJO antes: ya existe)',
          mc.es(cm, 'SN_CHANGESET_COMMITTED_FMT') and 'NOTA.txt' in os.listdir(JAIL) and 'nota.txt' not in os.listdir(JAIL),
          (st[:200], cm[:200], os.listdir(JAIL)))
    otro = fichero('otro.txt', 'otro\r\n')
    fichero('tercero.txt', 'tres\r\n')
    cid = mc.id_changeset(srv.call('delphi_changeset', {'command': 'begin'}))
    st = srv.call('delphi_changeset', {'command': 'stage', 'id': cid, 'kind': 'move', 'path': otro,
                                       'dest': os.path.join(JAIL, 'tercero.txt')})
    check('C2 control: un move a OTRO fichero que existe se sigue negando al apilar',
          mc.rechazado(st) and mc.es(st, 'SR_CHANGESET_VIRT_DEST_FMT'), st[:200])
    srv.call('delphi_changeset', {'command': 'rollback', 'id': cid})

    # ------------------------------------------------------------ P: las cuentas en singular
    pas = fichero('Uno.pas', 'unit Uno;\r\n\r\ninterface\r\n\r\nimplementation\r\n\r\nend.\r\n')
    r = srv.call('delphi_edit', {'path': pas, 'edits': [{'old': 'interface', 'new': 'interface // uno'}]})
    check('P1 una tanda de UNA edicion: "APPLIED 1 edit on" (ROJO antes: 1 edits)', 'APPLIED 1 edit on' in r, r[:200])
    cid = mc.id_changeset(srv.call('delphi_changeset', {'command': 'begin'}))
    srv.call('delphi_changeset', {'command': 'stage', 'id': cid, 'kind': 'edit', 'path': pas,
                                  'old': 'implementation', 'new': 'implementation // uno'})
    srv.call('delphi_changeset', {'command': 'preview', 'id': cid})
    cm = srv.call('delphi_changeset', {'command': 'commit', 'id': cid})
    check('P2 un changeset de UNA operacion: "1 operation applied to 1 file"', '1 operation applied to 1 file.' in cm,
          cm[:200])
    sola = os.path.join(JAIL, 'sola')
    os.makedirs(sola)
    open(os.path.join(sola, 'a.txt'), 'w').write('a')
    r = srv.call('delphi_list', {'root': sola, 'dirs': True})
    check('P3 delphi_list dirs=true sin subcarpetas y con UN fichero: "but 1 file:"', 'but 1 file:' in r, r[:300])
finally:
    srv.cierra()
    mc.borra(BASE)
mc.fin('lo de los revisores del paisaje (1.30)')
