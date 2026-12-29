# -*- coding: utf-8 -*-
"""La papelera y el changeset (1.31.1): lo medido el 7-dic-2026 contra la 1.31.0.

S1a - el move de un changeset que RESTAURA de la papelera dejaba la marca de dueno sola (delphi_move la quitaba):
  A1 restaurar por changeset no deja .by (ROJO contra 1.31.0: COMMIT COMPLETE y deleted\\b.txt-NNN.by sola)
  A2 (guarda) restaurar con delphi_move tampoco (el mismo helper, SueltaMarcasDeLoRestaurado)
  A3 un rollback devuelve la copia CON su .by: la marca se quita solo cuando el lote ya no se deshace

S1b - un lote que se deshace dejaba las copias que habia hecho, y SYS-045 las anunciaba:
  B1 [borrar c.txt, editar US1.pas quitando el end.]: el preview sale limpio, el commit se deshace (EDIT-133) y no
     queda ni c.txt-NNN, ni su .by, ni la copia diaria de US1.pas, ni la nota SYS-045 (ROJO contra 1.31.0)
  B2 (guarda) la copia diaria que YA existia antes de la llamada no es de esta llamada: se queda, con sus bytes
  B3 (guarda) un lote que se confirma deja su copia, con la marca de su dueno

S1c - __history: delphi_delete lo borraba (y dejaba una papelera DENTRO de la carpeta muerta) y el changeset lo
negaba con GUARD-005. UNA puerta del borrado (PuertaDelBorrado, Lsp.Guard):
  C1 delphi_delete de __history\\UUsos.pas.~1~: GUARD-005, el fichero sigue y no nace __history\\__delphi-patch
     (ROJO contra 1.31.0)
  C2 el delete de un changeset del mismo fichero: la MISMA respuesta (GUARD-005)
  C3 con un comodin (__history\\*.~1~): GUARD-005 (ROJO contra 1.31.0)
  C4 a traves de una union a __history: GUARD-005 por las dos vias (delphi_delete ROJO contra 1.31.0)
  C5 (guarda) la carpeta __history ENTERA si se borra: la carpeta misma no es una copia muerta (EnCopiaDelIde)
  C6 (guarda) la purga no es un borrado de lo que nombra el agente: una copia de una papelera DENTRO de un
     __history (la que dejaba el fallo) se purga

S1d - una copia de la papelera nombrada por un enlace que entra en ella no seguia sus reglas:
  D1 delete (la metia en otra papelera) y move (la sacaba sin mirar su dueno, marca huerfana): GUARD-048
     (EntradaDenegada, Lsp.Guard); el delete de un changeset ya daba GUARD-004 por la ruta real. La copia sigue con
     su marca (move ROJO contra la 1.32.0 de antes, medido con una sonda)
Con identidad (HTTP, alice): sin agente no se escribe ninguna marca.

Uso:  python tests/python/test_papelera_restaura_1311.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('papelera_restaura_1311')
JAIL = os.path.join(BASE, 'j')
os.makedirs(JAIL)
JAIL = mc.larga(JAIL)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'))
UNIDAD = 'unit {0};\r\n\r\ninterface\r\n\r\nimplementation\r\n\r\n// uno\r\n\r\nend.\r\n'
HISTORIA = '__history'  # el nombre es del IDE (CARPETA_HISTORIA_DEL_IDE de Lsp.Guard), como en las demas baterias


def escribe(ruta, texto):
    os.makedirs(os.path.dirname(ruta), exist_ok=True)
    with open(ruta, 'wb') as h:
        h.write(texto.encode('ascii'))


def de_alice(copia):
    """La copia lleva la marca de dueno de alice."""
    m = mc.marca_dueno(copia)
    return os.path.isfile(m) and open(m, encoding='utf-8-sig').read().strip().endswith('alice')


def marcas_en(carpeta):
    """Las marcas de dueno de la papelera de <carpeta>."""
    pap = os.path.join(carpeta, mc.PAPELERA)
    return [os.path.join(r, f) for r, _, fs in os.walk(pap) for f in fs if mc.es_marca_dueno(f)]


def diaria(ruta):
    """La copia diaria de <ruta> de hoy (CopiaDiariaDe: <carpeta>\\__delphi-patch\\<dia>\\<nombre>)."""
    return os.path.join(os.path.dirname(ruta), mc.PAPELERA, mc.dia_de_papelera(), os.path.basename(ruta))


SRV = os.path.dirname(EXE)
PUERTO = mc.puerto_libre()
TOKEN = 'papelera-restaura-1311-0123456789'
open(os.path.join(SRV, 'settings.ini'), 'w').write('[Workspace.R]\nToken=%s\nRoots=%s\n' % (TOKEN, JAIL))
proc = mc.lanza_http(EXE, PUERTO, mc.entorno({'DELPHI_MCP_BIND_IP': '127.0.0.1'}))
try:
    cli = mc.Http(PUERTO, TOKEN, t=120)
    ALICE = cli.session('alice')

    def call(tool, args):
        return cli.call(tool, args, sid=ALICE)

    def lote(ops):
        """begin + stage + preview + commit: (preview, commit)."""
        cid = mc.id_changeset(call('delphi_changeset', {'command': 'begin'}))
        call('delphi_changeset', {'command': 'stage', 'id': cid, 'ops': ops})
        p = call('delphi_changeset', {'command': 'preview', 'id': cid})
        return p, call('delphi_changeset', {'command': 'commit', 'id': cid})

    # ---------------------------------------------------------------- S1a
    a1 = os.path.join(JAIL, 'a1')
    b = os.path.join(a1, 'b.txt')
    escribe(b, 'b\r\n')
    call('delphi_delete', {'path': b})
    cb = mc.copias(a1, 'b.txt', 'CAJON_BORRADOS')
    marca_antes = bool(cb) and de_alice(cb[0])
    _, r = lote([{'kind': 'move', 'path': cb[0] if cb else '', 'dest': b}])
    check('A1 restaurar por changeset: COMMIT COMPLETE y la marca de la copia no se queda sola',
          marca_antes and mc.abre(r, 'SN_CHANGESET_COMMITTED_FMT') and os.path.isfile(b) and
          not os.path.exists(cb[0]) and not marcas_en(a1), (marca_antes, marcas_en(a1), r[:300]))

    a2 = os.path.join(JAIL, 'a2')
    b2 = os.path.join(a2, 'b2.txt')
    escribe(b2, 'b2\r\n')
    call('delphi_delete', {'path': b2})
    cb2 = mc.copias(a2, 'b2.txt', 'CAJON_BORRADOS')
    r = call('delphi_move', {'path': cb2[0] if cb2 else '', 'dest': b2})
    check('A2 (guarda) restaurar con delphi_move: la marca no se queda sola',
          bool(cb2) and not mc.fallo(r) and os.path.isfile(b2) and not marcas_en(a2), (marcas_en(a2), r[:300]))

    a3 = os.path.join(JAIL, 'a3')
    b3 = os.path.join(a3, 'b3.txt')
    u3 = os.path.join(a3, 'U3.pas')
    escribe(b3, 'b3\r\n')
    escribe(u3, UNIDAD.format('U3'))
    call('delphi_delete', {'path': b3})
    cb3 = mc.copias(a3, 'b3.txt', 'CAJON_BORRADOS')
    p, r = lote([{'kind': 'move', 'path': cb3[0] if cb3 else '', 'dest': b3},
                 {'kind': 'edit', 'path': u3, 'old': 'end.', 'new': ''}])
    check('A3 un rollback devuelve la copia de la papelera CON su marca',
          bool(cb3) and mc.fallo(r) and not os.path.exists(b3) and os.path.isfile(cb3[0]) and de_alice(cb3[0]),
          (p[:200], r[:300]))

    # ---------------------------------------------------------------- S1b
    b1 = os.path.join(JAIL, 'b1')
    c = os.path.join(b1, 'c.txt')
    us1 = os.path.join(b1, 'US1.pas')
    escribe(c, 'c\r\n')
    escribe(us1, UNIDAD.format('US1'))
    p, r = lote([{'kind': 'delete', 'path': c}, {'kind': 'edit', 'path': us1, 'old': 'end.', 'new': ''}])
    check('B1 preparacion: el preview sale limpio y el commit se deshace (EDIT-133)',
          not mc.fallo(p) and mc.fallo(r) and mc.es(r, 'SR_CHANGESET_ROLLED_BACK_FMT'), (p[:200], r[:300]))
    check('B1 el lote deshecho no deja copias: ni c.txt-NNN, ni su .by, ni la diaria de US1.pas, ni SYS-045',
          os.path.isfile(c) and not mc.copias(b1, 'c.txt') and not marcas_en(b1) and
          not os.path.exists(diaria(us1)) and not mc.es(r, 'SN_COPIAS_DE_LA_LLAMADA_FMT'),
          (mc.copias(b1, 'c.txt'), marcas_en(b1), os.path.exists(diaria(us1)), r[-300:]))
    check('B1 ...ni las carpetas que se crearon para ellas',
          not os.path.exists(os.path.join(b1, mc.PAPELERA)), os.listdir(b1))

    b2d = os.path.join(JAIL, 'b2')
    d = os.path.join(b2d, 'd.txt')
    us2 = os.path.join(b2d, 'US2.pas')
    escribe(d, 'd\r\n')
    escribe(us2, UNIDAD.format('US2'))
    r0 = call('delphi_edit', {'path': us2, 'old': '// uno', 'new': '// dos'})
    antes = open(diaria(us2), 'rb').read() if os.path.isfile(diaria(us2)) else None
    p, r = lote([{'kind': 'delete', 'path': d}, {'kind': 'edit', 'path': us2, 'old': 'end.', 'new': ''}])
    despues = open(diaria(us2), 'rb').read() if os.path.isfile(diaria(us2)) else None
    check('B2 (guarda) la copia diaria que ya existia antes de la llamada se queda, con sus bytes',
          antes is not None and mc.fallo(r) and despues == antes and os.path.isfile(d), (r0[:150], r[:200]))
    check('B2 ...y la de d.txt, que hizo esta llamada, no', not mc.copias(b2d, 'd.txt'), mc.copias(b2d, 'd.txt'))

    b3d = os.path.join(JAIL, 'b3')
    e = os.path.join(b3d, 'e.txt')
    escribe(e, 'e\r\n')
    _, r = lote([{'kind': 'delete', 'path': e}])
    ce = mc.copias(b3d, 'e.txt', 'CAJON_BORRADOS')
    check('B3 (guarda) un lote que se confirma deja su copia, con la marca de su dueno',
          mc.abre(r, 'SN_CHANGESET_COMMITTED_FMT') and not os.path.exists(e) and len(ce) == 1 and de_alice(ce[0]),
          r[:300])

    # ---------------------------------------------------------------- S1c
    c1 = os.path.join(JAIL, 'c1')
    hist = os.path.join(c1, HISTORIA)
    v1 = os.path.join(hist, 'UUsos.pas.~1~')
    escribe(v1, UNIDAD.format('UUsos'))
    r_del = call('delphi_delete', {'path': v1})
    check('C1 delphi_delete de __history\\UUsos.pas.~1~: GUARD-005, sigue, y no nace una papelera dentro',
          mc.rechazado(r_del) and mc.abre(r_del, 'SR_GUARD_DEAD_IDE') and os.path.isfile(v1) and
          not os.path.exists(os.path.join(hist, mc.PAPELERA)), r_del[:300])
    cid = mc.id_changeset(call('delphi_changeset', {'command': 'begin'}))
    r_cs = call('delphi_changeset', {'command': 'stage', 'id': cid, 'kind': 'delete', 'path': v1})
    call('delphi_changeset', {'command': 'rollback', 'id': cid})
    check('C2 el delete de un changeset del mismo fichero: la MISMA respuesta (GUARD-005)',
          mc.rechazado(r_cs) and mc.abre(r_cs, 'SR_GUARD_DEAD_IDE') and mc.abre(r_del, 'SR_GUARD_DEAD_IDE'),
          (r_del[:120], r_cs[:120]))
    # cada via con el fichero en su sitio: contra la 1.31.0 el C1 ya lo habia borrado
    if not os.path.isfile(v1):
        escribe(v1, UNIDAD.format('UUsos'))
    r = call('delphi_delete', {'path': os.path.join(hist, '*.~1~')})
    check('C3 con un comodin en __history: GUARD-005 y sigue',
          mc.rechazado(r) and mc.es(r, 'SR_GUARD_DEAD_IDE') and os.path.isfile(v1) and
          not os.path.exists(os.path.join(hist, mc.PAPELERA)), r[:300])
    union = os.path.join(JAIL, 'hj')
    if mc.junction(union, hist):
        por_union = os.path.join(union, 'UUsos.pas.~1~')
        if not os.path.isfile(v1):
            escribe(v1, UNIDAD.format('UUsos'))
        r = call('delphi_delete', {'path': por_union})
        cid = mc.id_changeset(call('delphi_changeset', {'command': 'begin'}))
        r2 = call('delphi_changeset', {'command': 'stage', 'id': cid, 'kind': 'delete', 'path': por_union})
        call('delphi_changeset', {'command': 'rollback', 'id': cid})
        check('C4 a traves de una union a __history: GUARD-005 por las dos vias y sigue',
              mc.abre(r, 'SR_GUARD_DEAD_IDE') and mc.abre(r2, 'SR_GUARD_DEAD_IDE') and os.path.isfile(v1) and
              not os.path.exists(os.path.join(JAIL, mc.PAPELERA)), (r[:200], r2[:200]))
        os.rmdir(union)  # el enlace, no lo de detras
    else:
        check('C4 fixture: la union a __history', False, 'mklink /J fallo')

    c5 = os.path.join(JAIL, 'c5')
    hist5 = os.path.join(c5, HISTORIA)
    escribe(os.path.join(hist5, 'U5.pas.~1~'), UNIDAD.format('U5'))
    r = call('delphi_delete', {'path': hist5})
    check('C5 (guarda) la carpeta __history entera si va a la papelera',
          not mc.fallo(r) and not os.path.exists(hist5) and len(mc.copias(c5, HISTORIA, 'CAJON_BORRADOS')) == 1,
          r[:300])

    vieja = os.path.join(hist, mc.PAPELERA, mc.dia_de_papelera(), mc.CAJON_BORRADOS, 'UUsos.pas.~2~-123456789')
    escribe(vieja, 'vieja\r\n')
    # con la marca de este agente (la de su copia de C5, que escribio el servidor): una copia sellada sin marca no
    # la purga ningun agente (K4 del cierre de la 1.32.0), y C6 mide la puerta del borrado, no eso
    reales5 = mc.copias(c5, HISTORIA, 'CAJON_BORRADOS')
    if reales5:
        mc.marca_como(reales5[0], vieja)
    r = call('delphi_delete', {'path': vieja, 'purge': True})
    check('C6 (guarda) una copia de una papelera dentro de __history se purga',
          not mc.fallo(r) and not os.path.exists(vieja), r[:300])

    # ---------------------------------------------------------------- S1d
    d1 = os.path.join(JAIL, 'd1')
    dfile = os.path.join(d1, 'd.txt')
    escribe(dfile, 'd\r\n')
    call('delphi_delete', {'path': dfile})
    cd = mc.copias(d1, 'd.txt', 'CAJON_BORRADOS')
    lnk = os.path.join(JAIL, 'dj')
    if cd and mc.junction(lnk, os.path.dirname(cd[0])):
        por_enlace = os.path.join(lnk, os.path.basename(cd[0]))
        r = call('delphi_delete', {'path': por_enlace})
        r2 = call('delphi_move', {'path': por_enlace, 'dest': os.path.join(JAIL, 'd2.txt')})
        cid = mc.id_changeset(call('delphi_changeset', {'command': 'begin'}))
        r3 = call('delphi_changeset', {'command': 'stage', 'id': cid, 'kind': 'delete', 'path': por_enlace})
        call('delphi_changeset', {'command': 'rollback', 'id': cid})
        # el changeset ya lo negaba: su puerta de destino (WriteTargetDenied) mira la papelera tambien por la ruta
        # REAL (V112 de la 1.23.1), y dice lo mismo que por su texto (GUARD-004)
        check('D1 (S1d) una copia de la papelera nombrada por un enlace que entra en ella: delete y move dan '
              'GUARD-048 (ROJO contra la 1.32.0 de antes: move la sacaba sin mirar su dueno y dejaba la marca sola), '
              'el delete de un changeset GUARD-004 como siempre, y la copia sigue con su marca',
              mc.abre(r, 'SR_ENTRADA_PAPELERA_POR_ENLACE_FMT') and
              mc.abre(r2, 'SR_ENTRADA_PAPELERA_POR_ENLACE_FMT') and mc.abre(r3, 'SR_GUARD_DEAD_TRASH') and
              os.path.exists(cd[0]) and de_alice(cd[0]) and not os.path.exists(os.path.join(JAIL, 'd2.txt')),
              (r3[:300], r[:120], r2[:120]))
        os.rmdir(lnk)  # el enlace, no lo de detras
    else:
        check('D1 fixture: la copia y la union a su cajon', False, cd)
finally:
    proc.kill()

mc.borra(BASE)
mc.fin('1.31.1: la papelera y el changeset (S1a, S1b, S1c)')
