# -*- coding: utf-8 -*-
"""W17 de la 1.35 (el completo de Qwen4 por Hermes): la nota WS-002 de delphi_workspace
ponia "srvd:, srvc:, ..." de ejemplo y las instrucciones del initialize "(srvd: paths are
its disks)", escritos a mano. En la VM no hay srvd:, y un agente que copiaba el ejemplo
caia en CFG-006. Las dos dicen ahora las unidades que sirve LA SESION, por EL compositor
de esa lista (Lsp.Mascara.UnidadesServidas), el mismo que la da en CFG-006.

El juez de "las que sirve" es ese otro llamador, CFG-006 (la negativa de una unidad que
no se sirve): la bateria no escribe ninguna letra de esta maquina, salvo la de su propia
jaula.

  U1  una sesion con su jaula en la unidad del TEMP, sin zona de biblioteca ni vault:
      las instrucciones nombran esa unidad y ninguna otra (ROJO contra b3855afd: srvd:). La de RAD Studio va tambien
      si es otra: activeDelphiRoot y las rutas del compilador viajan con ella (medido con el TEMP en D:, 1.38)
  U2  la nota WS-002 de esa sesion, igual (ROJO: "srvd:, srvc:, ...")
  U3  las dos listas son la de CFG-006 (un compositor)
  U4  con la zona de biblioteca (lo de siempre): las tres listas, la misma

Uso:  python tests/python/test_unidades_servidas_135.py [exe]
"""
import atexit, os, re
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('unidades135')
atexit.register(mc.borra, BASE)
JAIL = os.path.join(BASE, 'jail'); os.makedirs(JAIL)
SUYA = mc.virtual(os.path.splitdrive(JAIL)[0]).lower()      # la unidad virtual de la jaula: srvc:
INSTR = re.compile(mc.patron_de_formato('SD_SERVER_INSTRUCTIONS_FMT'), re.S)
NOTA = re.compile(mc.patron_de_formato('SN_WORKSPACE_NOTE_FMT'), re.S)
CFG006 = re.compile(mc.patron_de_formato('SR_UNIT_UNKNOWN_FMT'), re.S)


def listas(srv, etiqueta):
    """(instrucciones, nota WS-002, CFG-006): la lista de unidades de cada una, o None."""
    instr = ((srv.init or {}).get('result') or {}).get('instructions', '')
    m = INSTR.match(instr)
    l_instr = m.group(1) if m else None
    ws = mc.como_json(srv.call('delphi_workspace', {}))
    nota = ws.get('note', '')
    # la de la jaula y, si es otra, la de RAD Studio
    global SUYAS
    SUYAS = ', '.join(dict.fromkeys([SUYA] + [u for u in [ws.get('activeDelphiRoot', '').split('\\')[0]] if u]))
    m = NOTA.search(nota)
    l_nota = m.group(1) if m else None
    # una unidad que ninguna sesion sirve: srv0: es el centinela del nombrador
    r = srv.call('delphi_read', {'path': 'srv0:\\x.pas'})
    m = CFG006.search(mc.como_json(r).get('error', '') or r)
    l_cfg = m.group(2) if m else None
    print('  (%s) instrucciones=%r nota=%r cfg006=%r' % (etiqueta, l_instr, l_nota, l_cfg))
    return l_instr, l_nota, l_cfg, instr, nota


srv = mc.Stdio(mc.copia_exe(os.path.join(BASE, 'srv1')),
               mc.entorno({'DELPHI_MCP_ROOTS': JAIL, 'DELPHI_MCP_LIBRARY_ZONE': '0'}), nombre='unidades1')
try:
    l_instr, l_nota, l_cfg, instr, nota = listas(srv, 'sin biblioteca')
    check('(preparacion) sin vault: las instrucciones no traen el suyo', 'vault_read' not in instr, instr[:200])
    check('U1 sin biblioteca ni vault, las instrucciones nombran la unidad de su jaula y ninguna otra '
          '(ROJO contra b3855afd: "srvd: paths are its disks")',
          l_instr == SUYAS, (l_instr, SUYAS, instr[:200]))
    check('U2 ...y la nota WS-002 tambien (ROJO contra b3855afd: "srvd:, srvc:, ...")',
          l_nota == SUYAS, (l_nota, SUYAS, nota[:300]))
    check('U3 las dos son la lista de CFG-006: un compositor', l_instr == l_nota == l_cfg and l_cfg is not None,
          (l_instr, l_nota, l_cfg))
finally:
    srv.mata()

srv = mc.Stdio(mc.copia_exe(os.path.join(BASE, 'srv2')), mc.entorno({'DELPHI_MCP_ROOTS': JAIL}),
               nombre='unidades2')
try:
    l_instr, l_nota, l_cfg, instr, nota = listas(srv, 'con biblioteca')
    check('U4 con la zona de biblioteca, las tres listas son la misma, y llevan la de su jaula',
          l_instr == l_nota == l_cfg and l_cfg is not None and SUYA in l_cfg.split(', '),
          (l_instr, l_nota, l_cfg))
finally:
    srv.mata()
mc.fin('las unidades que sirve la sesion (W17 de la 1.35)')
