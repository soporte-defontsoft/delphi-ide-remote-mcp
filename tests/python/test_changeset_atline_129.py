# -*- coding: utf-8 -*-
"""1.29 (EH1 del revisor del paisaje): el commit de un changeset recoloca el atline de cada paso por lo que los
de antes cambiaron por encima en SU fichero. Dos huecos medidos el 7-nov-2026 en vivo:

  C1 un create del mismo lote se tomaba por lineas metidas delante: delete-line atline=2 de un fichero que el
     lote crea iba a la linea 5 ("x.txt has 3") y el lote entero se deshacia
  C2 el atline no seguia a un move: lo apilado sobre el destino de un move no se recolocaba por las ediciones
     de antes del move sobre el origen, y el ancla caia en otra linea

Y uno del 30-dic-2026, medido con la 1.40.0 al usar la tool en este repo: donde cayo un paso se sacaba de comparar el
fichero de antes con el de despues, y lo insertado que acaba como lo que venia detras se tomaba por lo de antes. El paso
siguiente escribia sobre lo que acababa de poner el primero, contestando OK. La misma regla mueve las entradas de "edits":

  C4 changeset: editar la 2 metiendo dos lineas, la primera igual que la 3, y quitar la 3
  C5 edits de delphi_textedit y de delphi_edit: lo mismo, con occurrence y toline
  C6 dos lineas iguales seguidas: quitar una y editar la otra
  C7 un ancla sin atline, unica en el fichero de antes, y un paso anterior del lote que mete otra linea igual: el preview
     decia ready y el commit se negaba (EDIT-077), cuando las anclas son las del fichero de antes (31-dic-2026)

Uso:  python tests/python/test_changeset_atline_129.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import sys
import mcp_cliente as mc
from mcp_cliente import check

exe_src = sys.argv[1] if len(sys.argv) > 1 else None
BASE = mc.carpeta('changeset_atline_129')
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=exe_src)
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='cs129', t=60)


def lote(ops):
    r = srv.call('delphi_changeset', {'command': 'begin'})
    cid = r.split('CHANGESET ')[1].split(' ')[0] if 'CHANGESET ' in r else ''
    srv.call('delphi_changeset', {'command': 'stage', 'id': cid, 'ops': ops})
    srv.call('delphi_changeset', {'command': 'preview', 'id': cid})
    return srv.call('delphi_changeset', {'command': 'commit', 'id': cid})


try:
    X = os.path.join(JAIL, 'x.txt')
    r = lote([{'kind': 'create', 'path': X, 'content': 'uno\r\n\r\ntres\r\n'},
              {'kind': 'delete-line', 'path': X, 'atline': 2}])
    hay = open(X, 'rb').read() if os.path.exists(X) else None
    check('C1 create + delete-line atline=2 del mismo fichero: se aplica en la linea 2 de lo creado. ROJO contra '
          '958be0fe: iba a la 5 y el lote se deshacia', mc.abre(r, 'SN_CHANGESET_COMMITTED_FMT')
          and hay == b'uno\r\ntres\r\n', (r[:240], hay))
    A = os.path.join(JAIL, 'a.txt')
    B = os.path.join(JAIL, 'b.txt')
    open(A, 'wb').write(b'l1\r\nl2\r\nl3\r\nl4\r\n')
    r = lote([{'kind': 'edit', 'path': A, 'old': 'l1', 'new': 'l1\r\nextra'},
              {'kind': 'move', 'path': A, 'dest': B},
              {'kind': 'edit', 'path': B, 'old': 'l3', 'new': 'L3', 'atline': 3}])
    hay = open(B, 'rb').read() if os.path.exists(B) else None
    check('C2 lo apilado sobre el destino de un move se recoloca por lo de antes del move. ROJO contra 958be0fe',
          mc.abre(r, 'SN_CHANGESET_COMMITTED_FMT') and hay == b'l1\r\nextra\r\nl2\r\nL3\r\nl4\r\n', (r[:240], hay))
    # C3 (revisor de regresiones de la 1.29): la ruta que un move deja libre es OTRO fichero; un create del mismo lote
    # en ella no mueve las lineas del que se fue (con la identidad heredada, el atline=5 de D iba a la 4)
    C = os.path.join(JAIL, 'c.txt')
    D = os.path.join(JAIL, 'd.txt')
    open(C, 'wb').write(b'a1\r\na2\r\na3\r\na4\r\na5\r\n')
    r = lote([{'kind': 'move', 'path': C, 'dest': D},
              {'kind': 'create', 'path': C, 'content': 'x1\r\nx2\r\n'},
              {'kind': 'delete-line', 'path': C, 'atline': 1, 'old': 'x1'},
              {'kind': 'delete-line', 'path': D, 'atline': 5, 'old': 'a5'}])
    hay_c = open(C, 'rb').read() if os.path.exists(C) else None
    hay_d = open(D, 'rb').read() if os.path.exists(D) else None
    check('C3 move C->D, create C y quitar una linea de cada uno: cada atline en su fichero',
          mc.abre(r, 'SN_CHANGESET_COMMITTED_FMT') and hay_c == b'x2\r\n' and hay_d == b'a1\r\na2\r\na3\r\na4\r\n',
          (r[:240], hay_c, hay_d))
    # C4
    K = os.path.join(JAIL, 'k.txt')
    open(K, 'wb').write(b'uno\r\ndos\r\nfin\r\ntres\r\n')
    r = lote([{'kind': 'edit', 'path': K, 'old': 'dos', 'new': 'dos\r\nfin\r\notro'},
              {'kind': 'delete-line', 'path': K, 'atline': 3, 'old': 'fin'}])
    hay = open(K, 'rb').read()
    check('C4 lo insertado se parece a lo que venia detras: se quita la linea de antes, no la nueva. ROJO contra 1.40.0',
          mc.abre(r, 'SN_CHANGESET_COMMITTED_FMT') and hay == b'uno\r\ndos\r\nfin\r\notro\r\ntres\r\n', (r[:240], hay))
    # C5
    open(K, 'wb').write(b'uno\r\ndos\r\nfin\r\ntres\r\ncuatro\r\n')
    EDITS = [{'old': 'dos', 'new': 'dos\nfin\notro'}, {'old': 'fin', 'occurrence': 1, 'toline': 4, 'new': 'FIN'}]
    r = srv.call('delphi_textedit', {'path': K, 'edits': EDITS})
    hay = open(K, 'rb').read()
    check('C5 edits de delphi_textedit: el rango empieza en la linea de antes y no se come lo recien escrito. ROJO contra 1.40.0',
          hay == b'uno\r\ndos\r\nfin\r\notro\r\nFIN\r\ncuatro\r\n', (r[:240], hay))
    P = os.path.join(JAIL, 'UTanda.pas')
    CABEZA = b'unit UTanda;\r\n\r\ninterface\r\n\r\nimplementation\r\n\r\nprocedure Uno;\r\nbegin\r\n  try\r\n    Dos;\r\n'
    PIE = b'  end;\r\nend;\r\n\r\nend.\r\n'
    open(P, 'wb').write(CABEZA + b'  except\r\n    Tres;\r\n' + PIE)
    r = srv.call('delphi_edit', {'path': P, 'edits': [{'old': '    Dos;', 'new': '    Dos;\n  except\n    Otro;'},
                                                     {'old': '  except', 'occurrence': 1, 'delete': True}]})
    hay = open(P, 'rb').read()
    check('C5 ...y en delphi_edit, con delete. ROJO contra 1.40.0',
          hay == CABEZA + b'  except\r\n    Otro;\r\n    Tres;\r\n' + PIE, (r[:240], hay[-90:]))
    # C6
    open(K, 'wb').write(b'a\r\nx\r\nx\r\nb\r\n')
    r = lote([{'kind': 'delete-line', 'path': K, 'atline': 2, 'old': 'x'},
              {'kind': 'edit', 'path': K, 'old': 'x', 'new': 'Y', 'atline': 3}])
    hay = open(K, 'rb').read()
    check('C6 dos lineas iguales seguidas, quitar la primera y editar la segunda: cada una la suya. ROJO contra 1.40.0',
          mc.abre(r, 'SN_CHANGESET_COMMITTED_FMT') and hay == b'a\r\nY\r\nb\r\n', (r[:240], hay))
    # C7
    open(K, 'wb').write(b'uno\r\ndos\r\ntres\r\ncuatro\r\n')
    r = lote([{'kind': 'edit', 'path': K, 'old': 'uno', 'new': 'uno\r\ntres'},
              {'kind': 'edit', 'path': K, 'old': 'cuatro', 'new': 'tres\r\ncuatro'},
              {'kind': 'edit', 'path': K, 'old': 'tres', 'new': 'TRES'}])
    hay = open(K, 'rb').read()
    check('C7 un ancla unica en el fichero de antes va a su linea aunque un paso anterior meta otras iguales. ROJO contra 1.40.0',
          mc.abre(r, 'SN_CHANGESET_COMMITTED_FMT') and hay == b'uno\r\ntres\r\ndos\r\nTRES\r\ntres\r\ncuatro\r\n', (r[:240], hay))
    open(P, 'wb').write(CABEZA + b'  except\r\n    Tres;\r\n' + PIE)
    r = lote([{'kind': 'edit', 'path': P, 'old': '    Dos;', 'new': '    Tres;\r\n    Dos;'},
              {'kind': 'edit', 'path': P, 'old': '    Tres;', 'new': '    raise;'}])
    hay = open(P, 'rb').read()
    check('C7 ...y en un fuente de Delphi: el codigo que se copia arriba y se cambia abajo. ROJO contra 1.40.0',
          mc.abre(r, 'SN_CHANGESET_COMMITTED_FMT') and
          hay == CABEZA.replace(b'    Dos;', b'    Tres;\r\n    Dos;') + b'  except\r\n    raise;\r\n' + PIE, (r[:240], hay[-110:]))
finally:
    srv.cierra()
    mc.borra(BASE)
mc.fin('changeset: atline tras create y move (1.29)')
