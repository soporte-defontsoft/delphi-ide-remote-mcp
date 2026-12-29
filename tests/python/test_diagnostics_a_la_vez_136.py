# -*- coding: utf-8 -*-
"""F04 de la auditoria externa de la 1.35 (GPT Astra 6.3), medido el 20-dic-2026: dos delphi_diagnostics del
MISMO texto a la vez -> uno contestaba en 0,55 s y el otro "in-progress" a los 40 s (3 de 3), con una nota que dice
que el lint sigue y no es asi. DelphiLSP publica UNA vez por cambio y la notificacion se la llevaba el primero; el
segundo no enviaba nada (el mismo texto: un reintento) y esperaba su plazo entero. Ahora el que la recibe la deja
para los que esperaban ese mismo lint (la misma version del documento).

El servidor corre por HTTP: dos clientes a la vez, con una barrera.

  V1 dos diagnostics del mismo texto a la vez (dos vueltas, texto nuevo en cada una): los DOS con W1036 y H2077,
     ninguno "in-progress", los dos en menos de 20 s (ROJO contra la 1.35.0)
  V2 control: la llamada siguiente, sin cambiar el texto, contesta lo mismo

Uso:  python tests/python/test_diagnostics_a_la_vez_136.py [exe]
"""
import os
import sys
import threading
import time
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('diagnostics_a_la_vez_136')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
SRV = os.path.join(BASE, 'srv')
EXE = mc.copia_exe(SRV, src=sys.argv[1] if len(sys.argv) > 1 else None)
PORT = mc.puerto_libre()
TOKEN = 'test-token-diag-136'
with open(os.path.join(SRV, 'settings.ini'), 'w') as f:
    f.write('[Server]\nPort=%d\nBindIP=127.0.0.1\n\n[Workspace.Op]\nToken=%s\nRoots=%s\n' % (PORT, TOKEN, JAIL))


def unidad(nombre, marca):
    # un W1036 (Sobra sin valor) y un H2077 (Result2 que nadie lee), como test_diagnostics_debajo_1191
    return ('unit %s;\r\n\r\ninterface\r\n\r\nfunction Prueba: Integer;\r\n\r\nimplementation\r\n\r\n'
            'function Prueba: Integer;\r\nvar\r\n  Result2: Integer;\r\n  Sobra: Integer;\r\nbegin\r\n'
            '  Result2 := 7;\r\n  Result := Sobra;\r\nend;\r\n\r\n// %s\r\nend.\r\n' % (nombre, marca))


def cliente(nombre):
    c = mc.Http(PORT, TOKEN, t=300)
    c.session(nombre)
    return c


def bien(r):
    return 'W1036' in r and 'H2077' in r and '"in-progress"' not in r


proc = mc.lanza_http(EXE, None, mc.entorno(), espera_en=PORT)
try:
    c = cliente('diag136')
    d = os.path.join(JAIL, 'P')
    c.call('delphi_create', {'kind': 'project-console', 'name': 'P', 'dir': d}, t=120)
    junto = os.path.join(d, 'UJunto.pas')
    c.call('delphi_create', {'kind': 'unit', 'name': 'UJunto', 'project': os.path.join(d, 'P.dpr'),
                             'content': unidad('UJunto', 'inicio')}, t=120)
    # el motor, en caliente: la primera vez arranca
    for _ in range(6):
        r = c.call('delphi_diagnostics', {'path': junto}, t=240)
        if '"in-progress"' not in r:
            break
    vueltas = []
    for vuelta in range(2):
        with open(junto, 'w', newline='') as f:  # texto nuevo: el primero lanza un lint de verdad
            f.write(unidad('UJunto', 'vuelta %d %f' % (vuelta, time.time())))
        barrera = threading.Barrier(2)
        res = [None, None]

        def uno(i):
            ci = cliente('diag136-%d-%d' % (vuelta, i))
            barrera.wait()
            t0 = time.time()
            r = ci.call('delphi_diagnostics', {'path': junto}, t=240)
            res[i] = (r, time.time() - t0)
        hs = [threading.Thread(target=uno, args=(i,)) for i in (0, 1)]
        for h in hs:
            h.start()
        for h in hs:
            h.join(300)
        vueltas.append(res)
    check('V1 dos diagnostics del mismo texto a la vez: los DOS con sus avisos y en menos de 20 s (ROJO contra la '
          '1.35.0: el segundo, "in-progress" a los 40 s)',
          all(x is not None and bien(x[0]) and x[1] < 20 for res in vueltas for x in res),
          [[(round(x[1], 1), x[0][:160]) if x else None for x in res] for res in vueltas])
    r = c.call('delphi_diagnostics', {'path': junto}, t=240)
    check('V2 control: la llamada siguiente, sin cambiar el texto, contesta lo mismo', bien(r), r[:300])
finally:
    proc.kill()
mc.borra(BASE)
mc.fin('dos diagnostics del mismo texto a la vez contestan los dos (F04 de la auditoria externa de la 1.35)')
