# -*- coding: utf-8 -*-
"""1.32 (S4 del test completo de Hermes con qwen4-35b-a3b-ud-q4_k_xl, 5-dic-2026): el eco de cada entrada de un
lote "edits" se cita del fichero FINAL, y una entrada de varias lineas dice hasta cual escribio.

EDIT-028 citaba cada entrada al aplicarla: si una entrada de despues anadia lineas por encima, el eco de la de antes
decia la linea de entonces ("17|..." donde delphi_read daba la 16), y una entrada de varias lineas (un bloque, un
rango con toline) solo ensenaba la primera. La descripcion promete "the REAL lines read back from disk: use them as
evidence". El lote es UNO para delphi_edit y delphi_textedit (Lsp.Patch.AplicaTanda).

  E1 textedit: la entrada 1 (linea 10) y la 2, que mete 3 lineas en la 2: el eco de la 1 es su linea FINAL (13)
  E2 ...y la 2 dice su primera linea y hasta cual escribio (3, through line 5)
  E3 ...y delphi_read de esas lineas dice lo mismo que los ecos (la prueba de que el eco es el del disco)
  E4 delphi_edit (.pas), el mismo lote: el mismo eco final (el lote es uno para las dos tools)
  E5 un rango (atline+toline) sustituido por dos lineas: su eco dice hasta cual
  E6 control: un ROLLBACK sigue diciendo el eco de cada momento y el fichero vuelve entero

  E7 delphi_textedit, UNA edicion que borra la ultima linea: su eco dice que ensena las lineas de alrededor del cambio.
     Decia "Verification" y "Lines 2-2 of 2", y un agente lo leyo como el fichero entero (Mistral, 24-dic-2026)
  E8 delphi_edit, lo mismo con la misma frase (UNA para las dos tools)
  E9 (1.41) una entrada que mete lineas y una de ellas es igual a la que habia detras: hasta cual escribio, y no hasta la vieja

ROJAS contra la 1.31.0: E1, E2, E4, E5. Contra la 1.37.0: E7, E8. Contra la 1.40.0: E9.

Uso:  python tests/python/test_eco_tanda_132.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import re
import sys
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('eco_tanda_132')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
TXT = os.path.join(JAIL, 'lineas.txt')
PAS = os.path.join(JAIL, 'UEco.pas')
LINEAS = ['linea %02d' % i for i in range(1, 13)]
open(TXT, 'w', encoding='utf-8', newline='\r\n').write('\n'.join(LINEAS) + '\n')
open(PAS, 'w', encoding='utf-8', newline='\r\n').write(
    'unit UEco;\n\ninterface\n\nimplementation\n\n' + '\n'.join('// ' + x for x in LINEAS) + '\n\nend.\n')
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=sys.argv[1] if len(sys.argv) > 1 else None)


def eco_de(r, n):
    """La cita 'N|texto' del eco de la entrada n de una respuesta EDIT-028/099 (la linea detras de su fila)."""
    filas = r.splitlines()
    for i, l in enumerate(filas):
        if re.match(r'^\s*%d (OK|unchanged)' % n, l) and i + 1 < len(filas):
            m = re.match(r'^\s*(\d+)\|(.*)$', filas[i + 1])
            if m:
                return int(m.group(1)), m.group(2)
    return None, ''


srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='eco-tanda-132', t=120)
try:
    lote = [{'old': 'linea 10', 'new': 'linea 10 cambiada'},
            {'old': 'linea 02', 'new': 'linea 02\nnueva a\nnueva b\nnueva c'}]
    r = srv.call('delphi_textedit', {'path': TXT, 'edits': lote})
    n1, t1 = eco_de(r, 1)
    n2, t2 = eco_de(r, 2)
    check('E1 textedit: el eco de la entrada 1 es su linea en el fichero FINAL (13, no 10)',
          mc.abre(r, 'SN_PATCH_EDITS_OK_FMT') and n1 == 13 and t1.startswith('linea 10 cambiada'), r[:600])
    check('E2 ...y la 2 dice su primera linea y hasta cual escribio (3, through line 5)',
          n2 == 3 and t2.startswith('nueva a') and '(through line 5)' in t2, (n2, t2))
    leido = srv.call('delphi_read', {'path': TXT, 'fromline': 3, 'toline': 13})
    check('E3 ...y delphi_read de esas lineas dice lo mismo que los ecos',
          '3|nueva a' in leido and '13|linea 10 cambiada' in leido, leido[-400:])

    lote_pas = [{'old': '// linea 10', 'new': '// linea 10 cambiada'},
                {'old': '// linea 02', 'new': '// linea 02\n// nueva a\n// nueva b\n// nueva c'}]
    r = srv.call('delphi_edit', {'path': PAS, 'edits': lote_pas})
    n1, t1 = eco_de(r, 1)
    n2, t2 = eco_de(r, 2)
    # la linea 10 del bloque de comentarios es la 16 del .pas (6 de cabecera); con las 3 nuevas, la 19
    check('E4 delphi_edit (.pas), el mismo lote: el eco de la 1 es su linea final (19) y la 2 dice hasta cual',
          mc.abre(r, 'SN_PATCH_EDITS_OK_FMT') and n1 == 19 and t1.startswith('// linea 10 cambiada')
          and n2 == 9 and '(through line 11)' in t2, r[:600])

    leido = srv.call('delphi_read', {'path': TXT, 'fromline': 7, 'toline': 7})
    r = srv.call('delphi_textedit', {'path': TXT, 'edits': [
        {'old': 'linea 04', 'atline': 7, 'toline': 9, 'new': 'rango X\nrango Y'}]})
    n1, t1 = eco_de(r, 1)
    check('E5 un rango (atline+toline) sustituido por dos lineas: su eco dice hasta cual (7, through line 8)',
          mc.abre(r, 'SN_PATCH_EDITS_OK_FMT') and n1 == 7 and t1.startswith('rango X')
          and '(through line 8)' in t1, (leido[-80:], r[:400]))

    antes = open(TXT, 'rb').read()
    r = srv.call('delphi_textedit', {'path': TXT, 'edits': [
        {'old': 'linea 11', 'new': 'linea 11 bis'}, {'old': 'no existe 132', 'new': 'x'}]})
    n1, t1 = eco_de(r, 1)
    check('E6 control: un ROLLBACK dice el eco de cada momento y el fichero vuelve entero',
          mc.rechazado(r) and n1 is not None and t1.startswith('linea 11 bis')
          and open(TXT, 'rb').read() == antes, r[:500])

    CORTO = os.path.join(JAIL, 'corto.txt')
    open(CORTO, 'w', encoding='utf-8', newline='\n').write('Alpha\nbeta\nGamma\n')
    r = srv.call('delphi_textedit', {'path': CORTO, 'old': 'Gamma', 'delete': True})
    check('E7 textedit borra la ultima linea: el eco dice que son las de alrededor del cambio, y escribe bien',
          mc.abre(r, 'SK_TEXT_OK_BORRADA_LINEA_FMT') and 'The lines around the change' in r and '2|beta' in r
          and open(CORTO, 'rb').read() == b'Alpha\nbeta\n', r[:500])
    r = srv.call('delphi_edit', {'path': PAS, 'old': '// linea 12', 'delete': True})
    check('E8 ...y delphi_edit lo dice con la misma frase',
          'The lines around the change' in r and not mc.fallo(r)
          and '// linea 12' not in open(PAS, encoding='utf-8').read(), r[:500])
    IGUAL = os.path.join(JAIL, 'igual.txt')
    open(IGUAL, 'w', encoding='utf-8', newline='\n').write('uno\ndos\ntres\ncuatro\n')
    r = srv.call('delphi_textedit', {'path': IGUAL, 'edits': [{'old': 'dos', 'new': 'dos\ntres\notra'}]})
    n1, t1 = eco_de(r, 1)
    check('E9 lo que mete acaba en la 4, aunque una de sus lineas sea la que habia detras: el eco no llega a la vieja (la 5)',
          mc.abre(r, 'SN_PATCH_EDITS_OK_FMT') and open(IGUAL, 'rb').read() == b'uno\ndos\ntres\notra\ntres\ncuatro\n' and
          n1 == 4 and t1.startswith('otra') and 'through line 5' not in t1, r[:500])
finally:
    srv.cierra()
    mc.borra(BASE)
mc.fin('el eco de un lote edits se cita del fichero final 1.32 (S4)')
