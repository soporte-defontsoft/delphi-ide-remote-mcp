# -*- coding: utf-8 -*-
"""1.30.0, de la sesion de Opus en la VM (30-nov-2026): dos fricciones de edicion.

FRAGMENTO CON SALTO. Un Pendientes.md con filas de tabla de miles de caracteres: para anadir una linea
detras de una de ellas el ancla de linea entera es inmanejable, y el modo fragment negaba un salto en "new"
(EDIT-004, cinco veces); acabo editandolo con su Edit local. Ahora "new" puede partir la linea; "fragment"
sigue siendo de UNA linea. Las cuatro puertas del modo (Lsp.Patch.FragmentoALinea): delphi_textedit,
delphi_edit, las tandas y el stage de delphi_changeset.
  R1 textedit: una linea nueva detras de la fila larga; CRLF, y el resto del fichero byte a byte
  R2 delphi_edit en un .pas CP1252: la linea partida, acentos y codificacion intactos
  R3 tanda: la entrada fragment anade dos lineas y la siguiente cae en su sitio
  R4 changeset: stage + preview + commit
  R5 control: un salto en "fragment" sigue siendo EDIT-004, nada escrito

UNA LINEA CON SU SALTO. Copiar la linea de delphi_read con su salto final daba EDIT-013 ("send it as it
is") a dos agentes (29 y 30-nov). Ahora es esa linea, si hay algo que poner (o delete):
  E1 textedit old "X" + LF, new "Y": cambiada
  E2 delphi_edit old "X" + CRLF, new "Y" + LF: cambiada
  E3 control: old "X" + LF con new vacio sigue siendo EDIT-013 con su pista de borrar (D12 de la 1.29.3)
  E4 tanda: una entrada con old "X" + LF
  E5 changeset: stage de old "X" + LF
  E6 old "X" + LF con toline: el rango desde X
  E7 control: un bloque de verdad con toline sigue siendo EDIT-020

Uso:  python tests/python/test_fragmento_salto_130.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import sys
import mcp_cliente as mc
from mcp_cliente import check

exe_src = sys.argv[1] if len(sys.argv) > 1 else None
BASE = mc.carpeta('fragmento_salto_130')
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=exe_src)
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)

FILA = '| Pendiente | ' + 'texto largo de la fila ' * 120 + 'fin de la fila |'
MD_TXT = '# Pendientes\r\n\r\n| Que | Detalle |\r\n|---|---|\r\n' + FILA + '\r\n| Otra | corta |\r\n'
PAS_TXT = ("unit Legado;\r\n\r\ninterface\r\n\r\nconst\r\n  AVISO = 'Atención: el camión lleva 68 cajas';\r\n"
           "\r\nimplementation\r\n\r\nend.\r\n")
NOTA_TXT = 'uno\r\ndos\r\ntres\r\ncuatro\r\n'


def fichero(nombre, texto, cod='utf-8'):
    ruta = os.path.join(JAIL, nombre)
    open(ruta, 'wb').write(texto.encode(cod))
    return ruta


def lee(ruta, cod='utf-8'):
    return open(ruta, 'rb').read().decode(cod)


srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='frag130', t=60)
try:
    # ------------------------------------------------------------ fragmento con salto
    md = fichero('R1.md', MD_TXT)
    r = srv.call('delphi_textedit', {'path': md, 'fragment': 'fin de la fila |',
                                     'new': 'fin de la fila |\n| Nueva | detras |', 'atline': 5})
    check('R1 textedit: una linea nueva detras de la fila larga, CRLF y lo demas igual. ROJO antes: EDIT-004',
          lee(md) == MD_TXT.replace(FILA + '\r\n', FILA + '\r\n| Nueva | detras |\r\n'), (r[:200], lee(md)[-80:]))

    pas = fichero('Legado.pas', PAS_TXT, 'cp1252')
    r = srv.call('delphi_edit', {'path': pas, 'fragment': "lleva 68 cajas';",
                                 'new': "lleva 68 cajas';\n  OTRO = 'señal';", 'atline': 6})
    check('R2 delphi_edit en un .pas CP1252: la linea partida, acentos y codificacion intactos',
          lee(pas, 'cp1252') == PAS_TXT.replace("cajas';\r\n", "cajas';\r\n  OTRO = 'señal';\r\n"),
          (r[:200], lee(pas, 'cp1252')))

    md = fichero('R3.md', MD_TXT)
    r = srv.call('delphi_textedit', {'path': md, 'edits': [
        {'fragment': 'fin de la fila |', 'new': 'fin de la fila |\n| Nueva | 1 |\n| Nueva | 2 |', 'atline': 5},
        {'old': '| Otra | corta |', 'new': '| Otra | cambiada |'}]})
    check('R3 tanda: la entrada fragment anade dos lineas y la siguiente cae en su sitio',
          lee(md) == MD_TXT.replace(FILA + '\r\n| Otra | corta |',
                                    FILA + '\r\n| Nueva | 1 |\r\n| Nueva | 2 |\r\n| Otra | cambiada |'),
          (r[:300], lee(md)[-80:]))

    md = fichero('R4.md', MD_TXT)
    cid = mc.id_changeset(srv.call('delphi_changeset', {'command': 'begin'}))
    st = srv.call('delphi_changeset', {'command': 'stage', 'id': cid, 'kind': 'edit', 'path': md,
                                       'fragment': 'fin de la fila |', 'new': 'fin de la fila |\n| Cs | 1 |',
                                       'atline': 5})
    srv.call('delphi_changeset', {'command': 'preview', 'id': cid})
    cm = srv.call('delphi_changeset', {'command': 'commit', 'id': cid})
    check('R4 changeset: el fragmento con salto se apunta, se ensaya y se escribe',
          mc.es(cm, 'SN_CHANGESET_COMMITTED_FMT') and
          lee(md) == MD_TXT.replace(FILA + '\r\n', FILA + '\r\n| Cs | 1 |\r\n'), (st[:200], cm[:200]))

    md = fichero('R5.md', MD_TXT)
    r = srv.call('delphi_textedit', {'path': md, 'fragment': 'la fila |\r\n| Otra', 'new': 'x', 'atline': 5})
    check('R5 control: un salto en "fragment" sigue siendo EDIT-004, nada escrito',
          mc.rechazado(r) and mc.es(r, 'SR_FRAG_MULTILINE') and lee(md) == MD_TXT, r[:200])

    # ------------------------------------------------------------ una linea con su salto final
    nota = fichero('E1.txt', NOTA_TXT)
    r = srv.call('delphi_textedit', {'path': nota, 'old': 'dos\n', 'new': 'DOS'})
    check('E1 textedit old con su salto final: la linea cambia. ROJO antes: EDIT-013',
          lee(nota) == NOTA_TXT.replace('dos\r\n', 'DOS\r\n'), (r[:200], lee(nota)))

    pas = fichero('E2.pas', PAS_TXT, 'cp1252')
    r = srv.call('delphi_edit', {'path': pas, 'old': 'const\r\n', 'new': 'const // las de siempre\n'})
    check('E2 delphi_edit old con CRLF final y new con LF final: la linea cambia, CP1252 intacto',
          lee(pas, 'cp1252') == PAS_TXT.replace('const\r\n', 'const // las de siempre\r\n'),
          (r[:200], lee(pas, 'cp1252')))

    nota = fichero('E3.txt', NOTA_TXT)
    r = srv.call('delphi_textedit', {'path': nota, 'old': 'dos\n', 'new': ''})
    check('E3 control: con new vacio sigue siendo EDIT-013 con la pista de borrar, nada escrito',
          mc.rechazado(r) and mc.es(r, 'SR_PATCH_BLOCK_SHORT') and mc.catalogo()['SF_PATCH_BLOCK_SHORT_QUITAR'] in r and
          lee(nota) == NOTA_TXT, r[:300])

    nota = fichero('E4.txt', NOTA_TXT)
    r = srv.call('delphi_textedit', {'path': nota, 'edits': [{'old': 'tres\n', 'new': 'TRES'},
                                                            {'old': 'uno', 'new': 'UNO'}]})
    check('E4 tanda: una entrada con old y su salto final',
          lee(nota) == NOTA_TXT.replace('tres', 'TRES').replace('uno', 'UNO'), (r[:300], lee(nota)))

    nota = fichero('E5.txt', NOTA_TXT)
    cid = mc.id_changeset(srv.call('delphi_changeset', {'command': 'begin'}))
    st = srv.call('delphi_changeset', {'command': 'stage', 'id': cid, 'kind': 'edit', 'path': nota,
                                       'old': 'cuatro\r\n', 'new': 'CUATRO'})
    srv.call('delphi_changeset', {'command': 'preview', 'id': cid})
    cm = srv.call('delphi_changeset', {'command': 'commit', 'id': cid})
    check('E5 changeset: stage de una linea con su salto final',
          mc.es(cm, 'SN_CHANGESET_COMMITTED_FMT') and lee(nota) == NOTA_TXT.replace('cuatro', 'CUATRO'),
          (st[:200], cm[:200]))

    nota = fichero('E6.txt', NOTA_TXT)
    r = srv.call('delphi_textedit', {'path': nota, 'old': 'dos\n', 'toline': 3, 'new': 'DOS-TRES'})
    check('E6 old con su salto final y toline: el rango desde esa linea',
          lee(nota) == 'uno\r\nDOS-TRES\r\ncuatro\r\n', (r[:300], lee(nota)))

    nota = fichero('E7.txt', NOTA_TXT)
    r = srv.call('delphi_textedit', {'path': nota, 'old': 'dos\ntres', 'toline': 4, 'new': 'x'})
    check('E7 control: un bloque de verdad con toline sigue siendo EDIT-020, nada escrito',
          mc.rechazado(r) and mc.es(r, 'SR_RANGE_WITH_BLOCK') and lee(nota) == NOTA_TXT, r[:200])
finally:
    srv.cierra()
    mc.borra(BASE)
mc.fin('fragmento con salto y una linea con su salto final (1.30)')
