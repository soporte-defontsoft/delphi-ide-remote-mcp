# -*- coding: utf-8 -*-
"""1.29.4: los recortes de riesgo bajo de la revision de mensajes a Hermes (23-nov; filas 9, 10 y 16) que ninguna
bateria media. Las notas de remote-run (filas 13 y 15) y la frontera de output (P4) las miden test_remoterun y
test_output_nuevo_1293; los textos, test_catalogo y test_docs_tokens.

  R1 (fila 9) una captura que viaja en linea y se consume (un preview) no lleva inlineImage, inlineBytes ni
     screenshotBytes, y su escala va con 3 decimales: con 15 acabo en el nombre de una tool (ROJO contra la 1.29.3)
  R2 (fila 9, control) con out= el fichero es del agente: screenshotBytes, su tamano, sigue
  R3 (fila 10) dos aciertos de un fichero a menos de 2*context: cada linea UNA vez - lo de entre los dos en el
     after del primero y el before del segundo vacio (ROJO contra la 1.29.3: las repetia)
  R4 (fila 10, control) dos aciertos lejos: before y after enteros
  R5 (fila 16) un solo motivo de ocultos: la nota es su parte sola, sin la cabecera LIST-012 (ROJO contra la
     1.29.3); R6 (control) con dos motivos va la cabecera
  R7 (fila 16) delphi_read: la cabecera corta de las lineas (ROJO contra la 1.29.3)

Uso:  python tests/python/test_recortes_1294.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import sys
import mcp_cliente as mc
from mcp_cliente import check

exe_src = sys.argv[1] if len(sys.argv) > 1 else None
BASE = mc.carpeta('recortes-1294')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=exe_src, con_conversor=True, con_render=True)
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='recortes-1294', t=400)


def escribe(ruta, texto):
    os.makedirs(os.path.dirname(ruta), exist_ok=True)
    open(ruta, 'w', encoding='utf-8', newline='\r\n').write(texto)


try:
    # ---- fila 9: los campos de una captura ----
    tablas = mc.espera_tablas(s.call)
    check('fixture: las tablas del disenador listas', all(mc.tabla_lista(r) for _, r in tablas),
          [r[:160] for _, r in tablas])
    P = os.path.join(JAIL, 'prev')
    os.makedirs(P)
    r = s.call('delphi_create', {'kind': 'project-vcl', 'dir': P, 'name': 'Prev'})
    DFM = os.path.join(P, 'UMain.dfm')
    check('fixture: el proyecto nace', not mc.fallo(r) and os.path.isfile(DFM), r[:200])
    j = mc.como_json(s.call('delphi_designer', {'command': 'preview', 'path': DFM, 'maxwidth': 100}, t=400)) or {}
    escala = str(j.get('inlineScale', ''))
    check('R1 en linea y consumida: sin inlineImage, inlineBytes ni screenshotBytes, y la escala con 3 decimales '
          '(ROJO contra la 1.29.3)',
          j.get('consumed') is True and 'inlineWidth' in j and 'inlineImage' not in j and 'inlineBytes' not in j
          and 'screenshotBytes' not in j and escala != '' and len(escala.split('.')[-1]) <= 3,
          {k: v for k, v in j.items() if 'Note' not in k})
    OUT = os.path.join(JAIL, 'cap.png')
    j = mc.como_json(s.call('delphi_designer', {'command': 'preview', 'path': DFM, 'maxwidth': 100, 'out': OUT},
                            t=400)) or {}
    check('R2 control: con out= el fichero es del agente y screenshotBytes dice su tamano',
          os.path.isfile(OUT) and j.get('screenshotBytes') == os.path.getsize(OUT),
          {k: v for k, v in j.items() if 'Note' not in k})

    # ---- fila 10: el contexto de delphi_search, cada linea una vez ----
    S = os.path.join(JAIL, 'busca')
    texto = ''.join('l%02d%s\n' % (n, ' MARCA' if n in (10, 12, 20, 28) else '') for n in range(1, 41))
    escribe(os.path.join(S, 'Uno.pas'), texto)
    j = mc.como_json(s.call('delphi_search', {'root': S, 'query': 'MARCA', 'context': 3})) or {}
    hits = [h for f in j.get('folders', []) for fi in f.get('files', []) for h in fi.get('hits', [])]
    por_linea = {h.get('line'): h for h in hits}
    h10, h12, h20, h28 = (por_linea.get(n, {}) for n in (10, 12, 20, 28))
    check('R3 dos aciertos cerca: lo de entre los dos en el after del primero, el before del segundo vacio '
          '(ROJO contra la 1.29.3)',
          h10.get('before') == ['l07', 'l08', 'l09'] and h10.get('after') == ['l11'] and h12.get('before') == []
          and h12.get('after') == ['l13', 'l14', 'l15'], hits)
    vistas = []
    for h in hits:
        vistas += h.get('before', []) + [h.get('text', '').split()[0]] + h.get('after', [])
    check('R3 ...y ninguna linea va dos veces en la respuesta', len(vistas) == len(set(vistas)), vistas)
    check('R4 control: dos aciertos lejos, before y after enteros',
          h20.get('before') == ['l17', 'l18', 'l19'] and h20.get('after') == ['l21', 'l22', 'l23']
          and h28.get('before') == ['l25', 'l26', 'l27'] and h28.get('after') == ['l29', 'l30', 'l31'], [h20, h28])

    # ---- fila 16: la nota de lo oculto con un solo motivo ----
    # (el dia de HOY, mc.dia_de_papelera: el recorredor purga al pasar las carpetas de dia de mas de 15 dias
    # -RETENTION_DAYS- y la fija '20261126' desaparecio antes de contarse; run_all del 14-dic-2026, R5 y R6 rojas)
    O1 = os.path.join(JAIL, 'oculto1')
    escribe(os.path.join(O1, 'b.pas'), 'zzz\n')
    escribe(os.path.join(O1, mc.PAPELERA, mc.dia_de_papelera(), 'a.pas'), 'zzz\n')
    j = mc.como_json(s.call('delphi_search', {'root': O1, 'query': 'zzz'})) or {}
    check('R5 un solo motivo (la papelera): la nota es su parte sola, LIST-006, sin LIST-012 (ROJO contra la 1.29.3)',
          j.get('hidden') == 1 and mc.abre(j.get('note', ''), 'SN_HIDDEN_TRASH_FMT')
          and not mc.es(j.get('note', ''), 'SN_HIDDEN_HEAD_FMT'), j)
    O2 = os.path.join(JAIL, 'oculto2')
    escribe(os.path.join(O2, 'b.pas'), 'zzz\n')
    escribe(os.path.join(O2, mc.PAPELERA, mc.dia_de_papelera(), 'a.pas'), 'zzz\n')
    escribe(os.path.join(O2, 'Win32', 'c.pas'), 'zzz\n')
    j = mc.como_json(s.call('delphi_search', {'root': O2, 'query': 'zzz'})) or {}
    check('R6 control: con dos motivos va la cabecera LIST-012 y las dos partes',
          j.get('hidden') == 2 and mc.abre(j.get('note', ''), 'SN_HIDDEN_HEAD_FMT')
          and mc.es(j.get('note', ''), 'SN_HIDDEN_TRASH_FMT') and mc.es(j.get('note', ''), 'SN_HIDDEN_ARTIFACTS_FMT'), j)

    # ---- fila 16: la cabecera de delphi_read ----
    r = s.call('delphi_read', {'path': os.path.join(S, 'Uno.pas'), 'fromline': 1, 'toline': 2})
    check('R7 delphi_read: la cabecera corta (N|text) (ROJO contra la 1.29.3)',
          '(N|text: the anchor is the text after the bar)' in r and 'format number|content' not in r, r[:300])
finally:
    s.cierra()
mc.borra(BASE)
mc.fin('recortes de la revision de mensajes 1.29.4 (filas 9, 10 y 16)')
