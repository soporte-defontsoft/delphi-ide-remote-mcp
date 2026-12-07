# -*- coding: utf-8 -*-
"""Una copia de la papelera que el servidor no podria ni restaurar ni purgar no se hace (1.31.0, GUARD-047).

Medido el 3-dic-2026: el exe no declara longPathAware y Windows le abre rutas de hasta 259 caracteres (A24 de
la 1.29); para LISTAR una carpeta le pide su ruta mas '\\*'. La papelera alarga cada ruta (su carpeta, el dia, el
cajon y el sello). Un delphi_delete de una carpeta de prueba de Hermes del 14-nov (226 en su sitio) la dejo en la
papelera con 268, y desde entonces la purga avisaba en cada arranque de produccion que el dia se quedaba
(GUARD-040 en una carpeta de 258): ni se restauraba ni se purgaba.

  P1 (guarda, la frontera) carpeta cuya copia pide 259 a Windows: se borra, se restaura con delphi_move, se borra
     otra vez y la copia se purga
  P2 la misma con 260: GUARD-047, la carpeta intacta y nada en la papelera (ROJO contra 1.30.1: la borraba y la
     purga de su copia no podia)
  P3 un fichero suelto cuya copia tendria 260: GUARD-047, sigue en su sitio (ROJO contra 1.30.1)
  P4 (guarda) el mismo con 259: se borra y su copia la purga el operador. Un agente no: esa copia no lleva marca
     de dueno (la copia + '.by' pasa del tope del escritor atomico) y desde K4 del cierre de la 1.32.0 una copia
     sellada sin marca no la purga ningun agente (FILE-054)
  P5 delphi_move que MEZCLA en una carpeta que existe: la copia previa del origen no cabria (el destino si):
     GUARD-047, origen y destino como estaban, nada en la papelera
  P6 delphi_upload que PISA un fichero entero cuya copia no cabria: GUARD-047, el fichero con su contenido
  P7 (S1e del cierre de la 1.32.0) el delete de un changeset de ese fichero: GUARD-047 ya en el PREVIEW (se apilaba
     con el preview limpio y lo decia el commit)

Uso:  python tests/test_papelera_ruta_larga_1302.py [ruta-a-DelphiLspMcp.exe]
"""
import base64
import os
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('papelera_ruta_larga_1302')
JAIL = os.path.join(BASE, 'j')
os.makedirs(JAIL)
# en su forma LARGA: la que mide el servidor
JAIL = mc.larga(JAIL)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'))
TOPE = 259  # RUTA_MAX_DE_WINDOWS de Lsp.Guard: lo que Windows abre a este proceso (A24 de la 1.29, medido)
SELLO = '-123456789'  # la forma del sello de TrashStampedName (hhnnsszzz): solo su largo


def extra(cajon):
    """Lo que la papelera anade a la ruta de lo que guarda, con los nombres de sus nombradores."""
    return len(os.path.join(mc.PAPELERA, mc.dia_de_papelera(), mc._papelera()[cajon], '')) + len(SELLO)


def carpeta_honda(raiz, nombre, pedida, cajon='CAJON_BORRADOS'):
    """raiz\\nombre con una carpeta honda que tiene dentro un fichero de UNA letra: su copia en la papelera pide
    a Windows exactamente <pedida> caracteres (el fichero y el patron de listar su carpeta miden lo mismo).
    Devuelve (carpeta, fichero honda)."""
    top = os.path.join(raiz, nombre)
    honda = pedida - extra(cajon) - len('\\*')
    d = top
    while len(d) < honda:
        resto = honda - len(d) - 1  # lo que cabe en el nombre de la siguiente carpeta
        seg = min(40, resto)
        if resto - seg == 1:  # no dejar 1: otra carpeta necesita separador y nombre
            seg -= 1
        d = os.path.join(d, 'x' * seg)
    assert len(d) == honda, (len(d), honda)
    os.makedirs(d)
    f = os.path.join(d, 'a')
    with open(f, 'wb') as h:
        h.write(b'hondo\n')
    return top, f


def fichero_de(raiz, pedida, cajon):
    """Un fichero bajo raiz cuya copia en el cajon pide a Windows exactamente <pedida> caracteres."""
    n = pedida - extra(cajon)
    pref = os.path.join(raiz, 'f%d_' % pedida)
    p = pref + 'z' * (n - len(pref))
    assert len(p) == n, (len(p), n)
    with open(p, 'wb') as h:
        h.write(b'original\n')
    return p


def ficheros(carpeta):
    return sorted(os.path.relpath(os.path.join(r, f), carpeta) for r, _, fs in os.walk(carpeta) for f in fs)


srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='papelera-larga', t=120)
try:
    # P1: la frontera, 259
    top1, f1 = carpeta_honda(JAIL, 'c259', TOPE)
    r = srv.call('delphi_delete', {'path': top1})
    copia1 = mc.copias(JAIL, 'c259', 'CAJON_BORRADOS')
    check('P1 (guarda) 259: la carpeta se borra a la papelera',
          not mc.rechazado(r) and not os.path.exists(top1) and len(copia1) == 1, r[:200])
    if copia1:
        r = srv.call('delphi_move', {'path': copia1[0], 'dest': top1})
        check('P1 (guarda) 259: su copia se restaura con delphi_move',
              not mc.rechazado(r) and os.path.isfile(f1), r[:200])
        r = srv.call('delphi_delete', {'path': top1})
        copia1 = mc.copias(JAIL, 'c259', 'CAJON_BORRADOS')
        r = srv.call('delphi_delete', {'path': copia1[0], 'purge': True}) if copia1 else 'sin copia'
        check('P1 (guarda) 259: y su copia se purga',
              not mc.rechazado(r) and not mc.copias(JAIL, 'c259', 'CAJON_BORRADOS'), r[:200])

    # P2: 260
    top2, f2 = carpeta_honda(JAIL, 'c260', TOPE + 1)
    antes = ficheros(top2)
    r = srv.call('delphi_delete', {'path': top2})
    check('P2 260: GUARD-047, la carpeta intacta y nada en la papelera',
          mc.rechazado(r) and mc.es(r, 'SR_PAPELERA_COPIA_NO_SE_ABRE_FMT') and ficheros(top2) == antes and
          not mc.copias(JAIL, 'c260', 'CAJON_BORRADOS'), r[:260])
    check('P2 260: la negativa nombra la ruta mas honda que tendria la copia y lo que pediria a Windows',
          mc.PAPELERA in r and 'c260' in r and str(TOPE + 1) in r and str(TOPE) in r, r[:400])

    # P3 y P4: un fichero suelto
    p260 = fichero_de(JAIL, TOPE + 1, 'CAJON_BORRADOS')
    r = srv.call('delphi_delete', {'path': p260})
    check('P3 un fichero cuya copia pediria 260: GUARD-047 y sigue en su sitio',
          mc.rechazado(r) and mc.es(r, 'SR_PAPELERA_COPIA_NO_SE_ABRE_FMT') and os.path.isfile(p260), r[:260])
    p259 = fichero_de(JAIL, TOPE, 'CAJON_BORRADOS')
    r = srv.call('delphi_delete', {'path': p259})
    copia4 = mc.copias(JAIL, os.path.basename(p259), 'CAJON_BORRADOS')
    r2 = srv.call('delphi_delete', {'path': copia4[0], 'purge': True}) if copia4 else 'sin copia'
    check('P4 (guarda) 259: se borra a la papelera',
          not mc.rechazado(r) and not os.path.exists(p259) and len(copia4) == 1, r[:160])
    check('P4 su copia de 259 va sin marca de dueno (K4): el agente no la purga (FILE-054) y sigue',
          len(copia4) == 1 and not os.path.exists(mc.marca_dueno(copia4[0])) and mc.rechazado(r2) and
          mc.es(r2, 'SR_FILE_PURGE_SIN_DUENO_FMT') and os.path.isfile(copia4[0]), r2[:200])

    # P5: delphi_move que mezcla en una carpeta que existe (la copia previa del origen va a la papelera)
    mov = os.path.join(JAIL, 'mov')
    os.makedirs(mov)
    s5, f5 = carpeta_honda(mov, 's', TOPE + 1)
    t5 = os.path.join(mov, 't')
    os.makedirs(t5)
    with open(os.path.join(t5, 'otro.txt'), 'wb') as h:
        h.write(b'del destino\n')
    antes_s, antes_t = ficheros(s5), ficheros(t5)
    r = srv.call('delphi_move', {'path': s5, 'dest': t5})
    check('P5 move que mezcla: GUARD-047, origen y destino como estaban y nada en la papelera',
          mc.rechazado(r) and mc.es(r, 'SR_PAPELERA_COPIA_NO_SE_ABRE_FMT') and ficheros(s5) == antes_s and
          ficheros(t5) == antes_t and not mc.copias(mov, 's', 'CAJON_BORRADOS'), r[:300])

    # P6: delphi_upload que pisa un fichero entero (su copia va al cajon de lo sustituido)
    sub = os.path.join(JAIL, 'sub')
    os.makedirs(sub)
    p6 = fichero_de(sub, TOPE + 1, 'CAJON_SUSTITUIDOS')
    r = srv.call('delphi_upload', {'path': p6, 'offset': 0,
                                   'chunkbase64': base64.b64encode(b'nuevo\n').decode('ascii')})
    with open(p6, 'rb') as h:
        sigue = h.read() == b'original\n'
    check('P6 upload que pisa: GUARD-047 y el fichero con su contenido',
          mc.rechazado(r) and mc.es(r, 'SR_PAPELERA_COPIA_NO_SE_ABRE_FMT') and sigue, r[:260])

    # P7 (S1e del cierre de la 1.32.0): el delete de un changeset de un fichero cuya copia pediria 260 lo dice el
    # PREVIEW, no solo el commit: se apilaba con el preview limpio y el commit daba GUARD-047
    cs = os.path.join(JAIL, 'cs')
    os.makedirs(cs)
    p7 = fichero_de(cs, TOPE + 1, 'CAJON_BORRADOS')
    cid = mc.id_changeset(srv.call('delphi_changeset', {'command': 'begin'}))
    srv.call('delphi_changeset', {'command': 'stage', 'id': cid, 'kind': 'delete', 'path': p7})
    pv = srv.call('delphi_changeset', {'command': 'preview', 'id': cid})
    srv.call('delphi_changeset', {'command': 'rollback', 'id': cid})
    check('P7 (S1e) el delete de un changeset cuya copia pediria 260: el PREVIEW lo dice (GUARD-047) y el fichero '
          'sigue (ROJO contra la 1.32.0 de antes: preview limpio)',
          mc.es(pv, 'SR_PAPELERA_COPIA_NO_SE_ABRE_FMT') and os.path.isfile(p7), pv[:400])
finally:
    srv.cierra()

# P4 (guarda): el operador (stdio SIN nombre) si purga la copia de 259 - Windows se la abre al servidor
op = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='', t=120)
try:
    r = op.call('delphi_delete', {'path': copia4[0], 'purge': True}) if copia4 else 'sin copia'
    check('P4 (guarda) 259: y el operador la purga: el servidor la alcanza',
          mc.abre(r, 'SN_FILE_PURGED_FMT') and not mc.copias(JAIL, os.path.basename(p259), 'CAJON_BORRADOS'),
          r[:160])
finally:
    op.cierra()

mc.borra(BASE)
mc.fin('1.31.0: la copia de la papelera que no se podria restaurar ni purgar no se hace')
