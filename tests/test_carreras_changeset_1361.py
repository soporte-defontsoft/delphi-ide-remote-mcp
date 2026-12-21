# -*- coding: utf-8 -*-
"""D02 y D03 de la auditoria diferencial de la 1.36.0 (GPT Astra 6.3), medidos el 21-dic-2026 con un mutante de
medida: dos carreras con OTRO escritor (el IDE guardando) dentro del commit de un changeset. Solo se reproducen
parando el servidor en un punto exacto: por LA costura de prueba (Lsp.Settings.PausaDePrueba, David 21-dic). Con
DELPHI_MCP_TEST_PAUSES = una carpeta, el servidor para en <punto> si alli esta el fichero <punto>: lo abre sin
compartir mientras espera (asi se sabe que llego) y sigue al aparecer <punto>.sigue. En la pausa, esta bateria
(para el servidor, otro proceso) escribe.

  Desde la 1.37 (P3), lo que el lote NUNCA apunto como suyo y otro cambio no es un SYS-018: no queda nada del lote en
  ello, y lo dice CHSET-026 con la nota de lo dejado (SYS-048). Asi C1, C4, C8, C8c y C9; C3, C6, C7 y C8b siguen
  en SYS-018 (el lote si lo habia escrito, y lo del otro va encima).

  C1 (D02) move a->d + edit de b, con b sujeto (el paso 2 falla sin tocar b). En la pausa tras el renombre
     (changeset-move-traido) otro guarda d: el deshacer NO lo borra, lo dice (la nota de lo dejado) nombrando d y a vuelve
     (ROJO contra la 1.36.0 con la costura: CHSET-026 y d borrado sin copia; lo traido era una RELECTURA de d)
  C2 control de C1, sin pausa: CHSET-026, a vuelve y no queda d
  C3 control de C1: la pausa ANTES de anotar el paso (changeset-anota) y otro guarda d: se queda y se dice (SYS-018)
  C4 (D03) delete de a (V0), aprobado. En la pausa tras comprobar las huellas (changeset-commit-foto) otro guarda
     V1: no se borra, se dice (SYS-018 nombrando a, con SYS-047 como causa) y V1 se queda (ROJO contra la 1.36.0
     con la costura: COMMIT COMPLETE y V1 a la papelera; la foto era una segunda lectura, no los bytes comprobados)
  C5 control de C4, sin pausa: el delete entra (COMMIT COMPLETE)
  C6 (el control de D02 que pidio el auditor: dos pasos sobre la misma ruta) edit de la linea 1 de f, edit de la
     linea 3 de f y edit de b sujeto. En la pausa antes de anotar el PRIMER paso (changeset-anota) otro guarda un
     marcador en la linea 2: el commit se para antes de escribir f otra vez y el marcador se queda, se diga (SYS-018)
     (ROJO contra la 1.36.0 con la costura: CHSET-026 "ALL the files are back" y el marcador PERDIDO; Anota releia
     el fichero y daba por nuestro lo que otro guardo). Medida la causa: con la misma escritura DESPUES de anotar,
     el tag ya paraba (SYS-047) y lo conservaba
  C7 lo mismo sin el paso que falla: no acaba en COMMIT COMPLETE con la mezcla sin decirlo (ROJO: COMMIT COMPLETE)
  C8 (E01 de la auditoria diferencial de la 1.36.1) move a->d, delete d y edit de b sujeto. En la pausa tras el
     renombre (changeset-move-traido) otro guarda d: el move no lo apunta como suyo (lo de C1), pero la anotacion del
     paso lo daba por nuestro (ldNoLoToco: la llamada no lo habia escrito) y el delete se lo llevaba. Se para antes
     del delete, lo dice (SYS-018) nombrando d, d se queda y a vuelve (ROJO contra la 1.36.1: CHSET-026 "ALL the
     files are back" y lo guardado perdido, su copia purgada con las de la llamada)
  C8b control de C8: la pausa antes de anotar el move (changeset-anota), que ya lo apunto: como C3
  C8c C8 sin el paso que falla: tampoco se borra d (ROJO contra la 1.36.1: COMMIT COMPLETE y lo guardado a la papelera)
  C8d control de C8 sin pausa: CHSET-026, a vuelve y no queda d
  C9 (la variante sin borrado) move a->d y edit de d anclada en su linea 1. En la pausa tras el renombre otro cambia
     la linea 2 de d: se para, lo dice (SYS-018) nombrando d, d es el del otro y a vuelve (ROJO contra la 1.36.1:
     COMMIT COMPLETE con las dos ediciones mezcladas)
  C9c control de C9 sin pausa: COMMIT COMPLETE con la linea 1 cambiada

Los checks miden la respuesta y los ficheros ENTEROS, y que la pausa llego sin error (E03 de la auditoria diferencial
de la 1.36.1: un "(timeout)" pasaba C1, y C6/C7 no miraban la linea 3); un SYS-018 nombra el fichero, por su ruta
entera, en SU lista y no en la causa (mc.no_volvio_nombra); lote() exige cada operacion apilada y el preview limpio
(mc.lote_preparado); la pausa, que la accion ACABO (mc.Pausa.cumplida). Los tres jueces, con las entradas del
auditor, en test_arnes_jueces_1363 (K07 y K08 de la auditoria diferencial de la 1.36.2).

El rojo de C1-C7 se mide contra el exe de la 1.36.0 con la MISMA costura en los mismos sitios (el mutante de medida,
fuera del repo); el de C8-C9, contra el de la 1.36.1, que ya la traia. Contra un exe sin ella, ninguna pausa llega y
los checks lo dicen.

Uso:  python tests/test_carreras_changeset_1361.py [exe]
"""
import os
import sys
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('carreras_changeset_1361')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
PAUSAS = os.path.join(BASE, 'pausas')  # fuera de la jaula: el agente no la ve
os.makedirs(PAUSAS)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=sys.argv[1] if len(sys.argv) > 1 else None)
srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL, 'DELPHI_MCP_TEST_PAUSES': PAUSAS}), nombre='carreras-1361',
               t=120)
lee, escribe = mc.bytes_de, mc.escribe_bytes  # None si no existe; los bytes tal cual, como guarda otro proceso


def lote(ops):
    """begin, stage y preview: el id, si quedo listo (mc.lote_preparado: cada operacion apilada y el preview limpio)
    y lo que dijeron. Una roja dice asi si fallo el commit o la preparacion (E03 de la auditoria diferencial de la
    1.36.1)."""
    cid = mc.id_changeset(srv.call('delphi_changeset', {'command': 'begin'}))
    st = srv.call('delphi_changeset', {'command': 'stage', 'id': cid, 'ops': ops})
    pv = srv.call('delphi_changeset', {'command': 'preview', 'id': cid})
    return cid, mc.lote_preparado(st, pv, len(ops)), (st[:300], pv[:300])


def commit(cid, pausa=None, sujeto=None):
    """El commit, con la pausa ya armada y, con sujeto, ese fichero abierto compartiendo SOLO la lectura (como
    test_deshacer_ajeno_136): se lee, no se sustituye, y el paso que lo escribe falla."""
    try:
        if sujeto:
            with mc.bloqueado(sujeto, lectura=True):
                return srv.call('delphi_changeset', {'command': 'commit', 'id': cid}, t=120)
        return srv.call('delphi_changeset', {'command': 'commit', 'id': cid}, t=120)
    finally:
        if pausa:
            pausa.fin()


def pausa(punto, accion):
    return mc.Pausa(PAUSAS, punto, accion) if punto else None


def carpeta(nombre):
    d = os.path.join(JAIL, nombre)
    os.makedirs(d)
    return d


A0 = b'alfa uno\r\nalfa dos\r\n'
EXTERNO = b'GUARDADO EXTERNO EN d\r\n'
BORRA_D = [{'kind': 'delete'}]
EDITA_D = [{'kind': 'edit', 'old': 'alfa uno', 'new': 'alfa UNO'}]


def guarda_d(dd):
    escribe(dd, EXTERNO)


def marca_d(dd):
    escribe(dd, lee(dd).replace(b'alfa dos', b'MARCA EXTERNA'))


def move_y(nombre, punto, accion, ops_d, falla=True):
    """C1-C3, C8, C9: move a->d, las ops_d sobre d y, con falla, un edit de b sujeto (el ultimo paso falla sin tocar
    b); con punto, en su pausa otro hace accion(d)."""
    d = carpeta(nombre)
    a, b, dd = os.path.join(d, 'a.txt'), os.path.join(d, 'b.txt'), os.path.join(d, 'd.txt')
    escribe(a, A0)
    escribe(b, b'beta uno\r\nbeta dos\r\n')
    ops = [{'kind': 'move', 'path': a, 'dest': dd}] + [dict(o, path=dd) for o in ops_d]
    if falla:
        ops.append({'kind': 'edit', 'path': b, 'old': 'beta dos', 'new': 'beta DOS'})
    cid, listo, prep = lote(ops)
    p = pausa(punto, lambda: accion(dd))
    r = commit(cid, p, b if falla else None)
    return r, p, listo, lee(a), lee(dd), prep


def se_queda_d(nombre, r, p, listo, a, dd, dejado, quedo=EXTERNO):
    """Se para y lo dice nombrando d (el de la carpeta nombre), d es lo que dejo el otro y a vuelve. Lo dice SYS-018
    si el lote habia apuntado d como suyo (lo traido) y otro lo cambio despues; si nunca lo apunto (dejado), no queda
    nada suyo en d: CHSET-026 con la nota de lo dejado (SYS-048), no SYS-018 (P3 de la 1.37)."""
    d = os.path.join(JAIL, nombre, 'd.txt')
    if dejado:
        dicho = mc.abre(r, 'SR_CHANGESET_ROLLED_BACK_FMT') and mc.dejado_nombra(r, d)
    else:
        dicho = mc.no_volvio_nombra(r, d)
    return listo and p.cumplida() and dicho and dd == quedo and a == A0


try:
    r, p, listo, a, dd, prep = move_y('c1', 'changeset-move-traido', guarda_d, [])
    check('C1 D02: otro guarda d tras el renombre y antes de apuntarlo: el deshacer no lo borra, lo dice (SYS-018) '
          'nombrando d y a vuelve (ROJO contra la 1.36.0 con la costura: CHSET-026 y d borrado sin copia)',
          se_queda_d('c1', r, p, listo, a, dd, True), (dd, a, p.llego, p.error, r[:600], prep))
    r, p, listo, a, dd, prep = move_y('c2', None, None, [])
    check('C2 control: sin pausa, CHSET-026, a vuelve y no queda d', listo and mc.abre(r, 'SR_CHANGESET_ROLLED_BACK_FMT')
          and a == A0 and dd is None, (a, dd, r[:400], prep))
    r, p, listo, a, dd, prep = move_y('c3', 'changeset-anota', guarda_d, [])
    check('C3 control: otro guarda d antes de anotar el paso: se queda y se dice (SYS-018)',
          se_queda_d('c3', r, p, listo, a, dd, False), (dd, a, p.llego, p.error, r[:600], prep))

    for nombre, punto in (('c4', 'changeset-commit-foto'), ('c5', None)):
        d = carpeta(nombre)
        a = os.path.join(d, 'a.txt')
        escribe(a, b'V0 uno\r\nV0 dos\r\n')
        cid, listo, prep = lote([{'kind': 'delete', 'path': a}])
        p = pausa(punto, lambda: escribe(a, b'V1 GUARDADO EXTERNO\r\n'))
        r = commit(cid, p)
        if punto:
            check('C4 D03: otro guarda V1 tras comprobar las huellas del preview: el delete no se lleva V1 sin aprobarlo: '
                  'CHSET-026 con SYS-047 como causa y la nota de lo dejado nombrando a (el lote nunca lo toco: P3; hasta '
                  'la 1.37, SYS-018), y V1 se queda (ROJO contra la 1.36.0 con la costura: COMMIT COMPLETE y V1 a la '
                  'papelera)',
                  listo and p.cumplida() and mc.abre(r, 'SR_CHANGESET_ROLLED_BACK_FMT') and mc.dejado_nombra(r, a)
                  and mc.es(r, 'SR_CAMBIADO_DURANTE_LA_ESCRITURA_FMT')
                  and lee(a) == b'V1 GUARDADO EXTERNO\r\n', (lee(a), p.llego, p.error, r[:600], prep))
        else:
            check('C5 control: sin pausa, el delete entra (COMMIT COMPLETE)',
                  listo and mc.abre(r, 'SN_CHANGESET_COMMITTED_FMT') and lee(a) is None, (lee(a), r[:300], prep))

    for nombre, falla in (('c6', True), ('c7', False)):
        d = carpeta(nombre)
        f, b = os.path.join(d, 'f.txt'), os.path.join(d, 'b.txt')
        escribe(f, b'linea uno\r\nlinea dos\r\nlinea tres\r\n')
        escribe(b, b'beta uno\r\nbeta dos\r\n')
        ops = [{'kind': 'edit', 'path': f, 'old': 'linea uno', 'new': 'linea UNO'},
               {'kind': 'edit', 'path': f, 'old': 'linea tres', 'new': 'linea TRES'}]
        if falla:
            ops.append({'kind': 'edit', 'path': b, 'old': 'beta dos', 'new': 'beta DOS'})
        cid, listo, prep = lote(ops)
        p = pausa('changeset-anota', lambda: escribe(f, lee(f).replace(b'linea dos', b'MARCA EXTERNA')))
        r = commit(cid, p, b if falla else None)
        check('%s dos pasos sobre f y otro guarda entre el primero y su anotacion%s: se para, lo dice (SYS-018) '
              'nombrando f, y f es el primer paso con la marca, la linea 3 sin tocar (ROJO contra la 1.36.0 con la '
              'costura: %s)' % (nombre.upper(), ' (y un paso que falla)' if falla else '',
                                'CHSET-026 y el marcador perdido' if falla else 'COMMIT COMPLETE con la mezcla'),
              listo and p.cumplida() and mc.no_volvio_nombra(r, f) and lee(f) == b'linea UNO\r\nMARCA EXTERNA\r\nlinea tres\r\n',
              (lee(f), p.llego, p.error, r[:600], prep))

    r, p, listo, a, dd, prep = move_y('c8', 'changeset-move-traido', guarda_d, BORRA_D)
    check('C8 E01: move a->d, delete d y un paso que falla; otro guarda d tras el renombre y antes de apuntarlo: el '
          'delete no se lo lleva: lo dice (SYS-018) nombrando d, d se queda y a vuelve (ROJO contra la 1.36.1: '
          'CHSET-026 y lo guardado perdido, su copia purgada con las de la llamada)',
          se_queda_d('c8', r, p, listo, a, dd, True), (dd, a, p.llego, p.error, r[:600], prep))
    r, p, listo, a, dd, prep = move_y('c8b', 'changeset-anota', guarda_d, BORRA_D)
    check('C8b control: lo mismo con la pausa antes de anotar el move, que ya lo apunto: SYS-018, d se queda y a vuelve',
          se_queda_d('c8b', r, p, listo, a, dd, False), (dd, a, p.llego, p.error, r[:600], prep))
    r, p, listo, a, dd, prep = move_y('c8c', 'changeset-move-traido', guarda_d, BORRA_D, falla=False)
    check('C8c C8 sin el paso que falla: tampoco se borra d: SYS-018, d se queda y a vuelve (ROJO contra la 1.36.1: '
          'COMMIT COMPLETE y lo guardado a la papelera)',
          se_queda_d('c8c', r, p, listo, a, dd, True), (dd, a, p.llego, p.error, r[:600], prep))
    r, p, listo, a, dd, prep = move_y('c8d', None, None, BORRA_D)
    check('C8d control: sin pausa, CHSET-026, a vuelve y no queda d', listo and mc.abre(r, 'SR_CHANGESET_ROLLED_BACK_FMT')
          and a == A0 and dd is None, (a, dd, r[:400], prep))
    r, p, listo, a, dd, prep = move_y('c9', 'changeset-move-traido', marca_d, EDITA_D, falla=False)
    check('C9 E01 sin borrado: move a->d y edit de d en su linea 1; otro cambia la linea 2 de d tras el renombre: se '
          'para, lo dice (SYS-018) nombrando d, d es el del otro y a vuelve (ROJO contra la 1.36.1: COMMIT COMPLETE '
          'con la mezcla)', se_queda_d('c9', r, p, listo, a, dd, True, b'alfa uno\r\nMARCA EXTERNA\r\n'),
          (dd, a, p.llego, p.error, r[:600], prep))
    r, p, listo, a, dd, prep = move_y('c9c', None, None, EDITA_D, falla=False)
    check('C9c control: sin pausa, COMMIT COMPLETE con la linea 1 cambiada',
          listo and mc.abre(r, 'SN_CHANGESET_COMMITTED_FMT') and dd == b'alfa UNO\r\nalfa dos\r\n' and a is None,
          (a, dd, r[:400], prep))
finally:
    srv.cierra()
mc.borra(BASE)
mc.fin('carreras con otro escritor dentro del commit de un changeset (D02/D03 de la auditoria diferencial de la 1.36.0, '
       'E01/E03 de la de la 1.36.1)')
