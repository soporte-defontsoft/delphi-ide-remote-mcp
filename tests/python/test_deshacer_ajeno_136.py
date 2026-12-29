# -*- coding: utf-8 -*-
"""F09 de la auditoria externa de la 1.35 (GPT Astra 6.3): el deshacer de un changeset devolvia a su foto un
fichero que el lote NO habia escrito - el de un paso que no llego a empezar, o el del paso que fallo porque otro
proceso lo tenia - y se llevaba sin copia lo que ese otro proceso (el IDE guardando) habia escrito, contestando
CHSET-026 "ALL the files are back". Medido en produccion el 20-dic-2026. Ahora el deshacer solo da por suyo lo
que los escritores de la llamada apuntaron (Lsp.Puertas.LoDejadoPorLaLlamada); lo demas se queda y se dice.

El "otro proceso" es un hilo de esta bateria (para el servidor, otro proceso): sujeta b.txt compartiendo solo la
lectura (el preview lo lee; el renombre que lo sustituye rebota) y escribe cuando el commit ya escribio a.txt.

  D1 lote a/b/c; b sujeto; al escribirse a, otro anade una linea a c (cuyo paso nunca empieza): c CONSERVA la
     linea y la respuesta lo dice (ROJO contra la 1.35.0: CHSET-026 y c vuelto a su foto). Desde la 1.37 (P3): el
     lote nunca escribio c, asi que no es un SYS-018 sino CHSET-026 con la nota de lo dejado (SYS-048) nombrando c
  D2 el fichero del PASO QUE FALLA: el que sujeta b lo escribe (cierra, anade, vuelve a sujetar) y lo suelta
     despues; b conserva su linea y la nota de lo dejado lo nombra (ROJO contra la 1.35.0; SYS-018 hasta la 1.37)
  D3 control: b sujeto y nadie escribe nada: lo PROPIO vuelve (a.txt a su foto) con CHSET-026, c intacto
  D4 F10 (decision del 20-dic: PARAR): lote a/x/b; x sujeto 150 ms (el paso 2 espera en sus reintentos) y, al
     escribirse a, otro anade una linea a b: el lote se PARA antes de escribir b (SYS-047), lo suyo se deshace y b
     queda con lo del otro y SIN la edicion del lote (ROJO contra la 1.35.0: COMMIT COMPLETE con las dos mezcladas)
  D5 R1: lote a/x; quien tiene x lo suelta a los 150 ms y le ANADE una linea: el reintento del renombre no la pisa
     (SYS-047; ROJO contra la 1.35.0: COMMIT COMPLETE y la linea de fuera perdida)

Uso:  python tests/python/test_deshacer_ajeno_136.py [exe]
"""
import ctypes
import os
import sys
import threading
import time
from ctypes import wintypes
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('deshacer_ajeno_136')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=sys.argv[1] if len(sys.argv) > 1 else None)

k32 = ctypes.WinDLL('kernel32', use_last_error=True)
k32.CreateFileW.argtypes = [wintypes.LPCWSTR, wintypes.DWORD, wintypes.DWORD, wintypes.LPVOID,
                            wintypes.DWORD, wintypes.DWORD, wintypes.HANDLE]
k32.CreateFileW.restype = wintypes.HANDLE
k32.CloseHandle.argtypes = [wintypes.HANDLE]
GENERIC_READ, FILE_SHARE_READ, OPEN_EXISTING = 0x80000000, 1, 3
INVALIDO = wintypes.HANDLE(-1).value


def sujeta(p):
    """p abierto compartiendo SOLO la lectura: se lee, pero no se sustituye ni se borra."""
    h = k32.CreateFileW(p, GENERIC_READ, FILE_SHARE_READ, None, OPEN_EXISTING, 0x80, None)
    if h in (INVALIDO, None):
        raise OSError('no se pudo sujetar %s: %d' % (p, ctypes.get_last_error()))
    return h


def sello(p):
    try:
        st = os.stat(p)
        return st.st_size, st.st_mtime_ns
    except OSError:
        return None


class Otro(threading.Thread):
    """Sujeta HOLD mientras dura el commit; cuando WATCH cambia (el commit ya escribio el paso 1): anade TEXTO a
    ESCRIBE, o (poke) escribe el propio HOLD a los POKE ms y lo vuelve a sujetar; lo suelta a SUELTA ms."""

    def __init__(self, hold, watch, escribe=None, poke=None, suelta=None, texto=b'GUARDADO EXTERNO\r\n',
                 escribe_al_soltar=False):
        super().__init__(daemon=True)
        self.hold, self.watch, self.escribe, self.poke, self.suelta, self.texto = hold, watch, escribe, poke, suelta, texto
        self.escribe_al_soltar = escribe_al_soltar
        self.h = sujeta(hold)
        self.fin = threading.Event()
        self.disparo = False

    def run(self):
        inicial = sello(self.watch)
        limite = time.perf_counter() + 30
        while not self.fin.is_set() and time.perf_counter() < limite:
            if sello(self.watch) != inicial:
                t0 = time.perf_counter()
                self.disparo = True
                if self.escribe:
                    with open(self.escribe, 'ab') as f:
                        f.write(self.texto)
                if self.poke is not None:
                    while (time.perf_counter() - t0) * 1000 < self.poke:
                        time.sleep(0.001)
                    k32.CloseHandle(self.h)
                    with open(self.hold, 'ab') as f:
                        f.write(self.texto)
                    self.h = sujeta(self.hold)
                if self.suelta is not None:
                    while (time.perf_counter() - t0) * 1000 < self.suelta:
                        time.sleep(0.001)
                    k32.CloseHandle(self.h)
                    self.h = None
                    if self.escribe_al_soltar:  # quien lo tenia lo escribe al soltarlo (R1)
                        with open(self.hold, 'ab') as f:
                            f.write(self.texto)
                break
            time.sleep(0.0005)
        self.fin.wait(30)
        if self.h:
            k32.CloseHandle(self.h)
            self.h = None


srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='deshacer136', t=120)


BASES = {'a': 'alfa', 'b': 'beta', 'c': 'gamma', 'x': 'equis'}


def prepara(carpeta, nombres='abc'):
    d = os.path.join(JAIL, carpeta)
    os.makedirs(d)
    rutas = {}
    for n, base in ((n, BASES[n].encode()) for n in nombres):
        p = os.path.join(d, n + '.txt')
        with open(p, 'wb') as f:
            f.write(base + b' uno\r\n' + base + b' dos\r\n')
        rutas[n] = p
    return rutas


def lote_previsto(r, nombres='abc'):
    t = srv.call('delphi_changeset', {'command': 'begin'})
    cid = t.split('CHANGESET ')[1].split(' ')[0] if 'CHANGESET ' in t else ''
    ops = [{'kind': 'edit', 'path': r[n], 'old': BASES[n] + ' dos', 'new': BASES[n] + ' DOS'} for n in nombres]
    srv.call('delphi_changeset', {'command': 'stage', 'id': cid, 'ops': ops})
    p = srv.call('delphi_changeset', {'command': 'preview', 'id': cid})
    return cid, p


def commit_con(cid, otro):
    otro.start()
    try:
        return srv.call('delphi_changeset', {'command': 'commit', 'id': cid}, t=120)
    finally:
        otro.fin.set()
        otro.join(35)


def lee(p):
    with open(p, 'rb') as f:
        return f.read()


try:
    r = prepara('d1')
    cid, p = lote_previsto(r)
    antes_a = lee(r['a'])
    otro = Otro(r['b'], r['a'], escribe=r['c'])
    res = commit_con(cid, otro)
    c = lee(r['c'])
    check('D1 lo que otro escribio en c (cuyo paso nunca empezo) se QUEDA y lo dice la nota de lo dejado: el lote nunca '
          'lo escribio, CHSET-026 y no SYS-018 (P3; ROJO contra la 1.35.0: CHSET-026 y c devuelto a su foto)',
          otro.disparo and mc.abre(res, 'SR_CHANGESET_ROLLED_BACK_FMT') and mc.dejado_nombra(res, r['c'])
          and c.endswith(b'GUARDADO EXTERNO\r\n') and lee(r['a']) == antes_a, (res[:500], c, otro.disparo))

    r = prepara('d2')
    cid, p = lote_previsto(r)
    otro = Otro(r['b'], r['a'], poke=50, suelta=650)
    res = commit_con(cid, otro)
    b = lee(r['b'])
    check('D2 el fichero del paso QUE FALLA: lo que escribio quien lo tenia se queda y lo dice la nota de lo dejado '
          '(P3; ROJO contra la 1.35.0)', otro.disparo and mc.abre(res, 'SR_CHANGESET_ROLLED_BACK_FMT')
          and mc.dejado_nombra(res, r['b'])
          and b.endswith(b'GUARDADO EXTERNO\r\n'), (res[:500], b, otro.disparo))

    r = prepara('d3')
    cid, p = lote_previsto(r)
    antes = {n: lee(x) for n, x in r.items()}
    otro = Otro(r['b'], r['a'])
    res = commit_con(cid, otro)
    check('D3 control: nadie mas escribe -> lo PROPIO vuelve (a.txt a su foto) con CHSET-026 y nada cambia',
          otro.disparo and mc.abre(res, 'SR_CHANGESET_ROLLED_BACK_FMT')
          and all(lee(x) == antes[n] for n, x in r.items()), (res[:400], otro.disparo))

    r = prepara('d4', 'axb')
    cid, p = lote_previsto(r, 'axb')
    antes_a = lee(r['a'])
    otro = Otro(r['x'], r['a'], escribe=r['b'], suelta=150)
    res = commit_con(cid, otro)
    b = lee(r['b'])
    check('D4 F10: otro escribe b mientras el lote espera en x -> el lote se PARA antes de b (SYS-047), lo suyo vuelve '
          'y b queda como lo dejo el otro, sin la edicion del lote (ROJO contra la 1.35.0: COMMIT COMPLETE mezclado)',
          otro.disparo and mc.es(res, 'SR_CAMBIADO_DURANTE_LA_ESCRITURA_FMT') and lee(r['a']) == antes_a
          and b.endswith(b'GUARDADO EXTERNO\r\n') and b'beta DOS' not in b, (res[:500], b, otro.disparo))

    r = prepara('d5', 'ax')
    cid, p = lote_previsto(r, 'ax')
    antes_a = lee(r['a'])
    otro = Otro(r['x'], r['a'], suelta=150, escribe_al_soltar=True)
    res = commit_con(cid, otro)
    x = lee(r['x'])
    check('D5 R1: quien tenia x lo escribe al soltarlo -> el reintento del renombre NO lo pisa (SYS-047), a vuelve y x '
          'conserva su linea (ROJO contra la 1.35.0: COMMIT COMPLETE y la linea perdida)',
          otro.disparo and mc.es(res, 'SR_CAMBIADO_DURANTE_LA_ESCRITURA_FMT') and lee(r['a']) == antes_a
          and x.endswith(b'GUARDADO EXTERNO\r\n') and b'equis DOS' not in x, (res[:500], x, otro.disparo))
finally:
    srv.mata()
mc.borra(BASE)
mc.fin('el deshacer no se lleva lo que escribio otro proceso (F09 de la auditoria externa de la 1.35)')
