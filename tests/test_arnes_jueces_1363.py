# -*- coding: utf-8 -*-
"""K07, K08 y K09 de la auditoria diferencial de la 1.36.2 (GPT Astra 6.3): los jueces que comparten las baterias de
carreras, con las entradas sinteticas del auditor y SIN servidor. Contra los MISMOS jueces que preguntan las baterias
(mc.lote_preparado, mc.no_volvio_nombra, mc.Pausa, mc.solo_anade), no contra una copia. El rojo se midio el
21-dic-2026 con los de la 1.36.2 y estas entradas: dieron lo mismo que al auditor.

  L1 (K07) control: la operacion apilada y el preview limpio: listo
  L2 sin stage, apilada dos veces, un pendiente (unresolved 1) o un timeout: no
  L3 (K07, el caso del auditor) un preview con "error" que CITA CHSET-023 no esta limpio (ROJO contra la 1.36.2: la
     etiqueta se buscaba en todo el JSON)
  N1 control: d en la lista de un SYS-018 (sola, con otra fila o dentro de un JSON "error"): lo nombra
  N2 b en la lista y d solo en la causa, o un INTERNAL que cita el SYS-018: no
  N3 (K07) red.txt en la lista no es d.txt, ni otra\\d.txt (ROJO contra la 1.36.2: el nombre, por subcadena)
  N4 (K07) sin el separador del catalogo, la lista no se come la causa (ROJO contra la 1.36.2)
  N5 la bateria da la ruta entera: un nombre suelto es un fallo de la BATERIA (ValueError)
  D1 (P3 de la 1.37) control: la nota SYS-048 de lo dejado nombra d (tambien con otra nota detras)
  D2 un SYS-018 que lista d no es la nota de lo dejado, y la nota no es un SYS-018 (no_volvio_nombra)
  D3 red.txt o otra\\d.txt en la nota no son d
  P1 (K08) control: el servidor llega y la accion acaba bien: cumplida, con lo que devolvio
  P2 la accion lanza: no cumplida, y el error dice que
  P3 el servidor no llega: no cumplida
  P4 (K08, el caso del auditor) con la accion aun en curso no esta cumplida, y al acabar si (ROJO contra la 1.36.2:
     cumplida con la accion a medias)
  P5 (K08) la accion pasa de la espera de fin(): fin() lo dice (False y error) y no esta cumplida, tampoco cuando la
     accion acaba despues
  S1 (K09) solo_anade: lo de antes entero y en su orden y solo lineas de las dadas: si; un byte de mas al final, una
     linea que no es de las dadas, una de antes cambiada o una que falta: no (ROJO contra la 1.36.2: M4 aceptaba el
     byte de mas)

El servidor de la costura (Lsp.Settings.PausaDePrueba) se simula como es: abre la marca sin compartir (mc.bloqueado,
lo que ve mc.lo_tiene_el_servidor) y la suelta al aparecer <marca>.sigue.

Uso:  python tests/test_arnes_jueces_1363.py
"""
import json
import os
import threading
import time
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('arnes_jueces_1363')
CAT = mc.catalogo()

# ---------------------------------------------------------------- L: el preview limpio (mc.lote_preparado)
STAGE = CAT['SN_CHANGESET_STAGED_FMT']
LIMPIO = json.dumps({'unresolved': 0, 'note': CAT['SN_CHANGESET_PREVIEW_OK']})
check('L1 (K07) control: la operacion apilada y el preview limpio: listo', mc.lote_preparado(STAGE, LIMPIO, 1),
      LIMPIO[:200])
MALOS = [('sin stage', '', LIMPIO), ('apilada dos veces', STAGE + STAGE, LIMPIO),
         ('un pendiente', STAGE, LIMPIO.replace('"unresolved": 0', '"unresolved": 1')),
         ('timeout', STAGE, mc.SIN_TIMEOUT)]
check('L2 sin stage, apilada dos veces, un pendiente o un timeout: no esta listo',
      not any(mc.lote_preparado(st, pv, 1) for _, st, pv in MALOS),
      [t for t, st, pv in MALOS if mc.lote_preparado(st, pv, 1)])
CITA = json.dumps({'unresolved': 0, 'error': '[SYS-001 INTERNAL] ' + CAT['SN_CHANGESET_PREVIEW_OK']})
check('L3 (K07) un preview con "error" que cita CHSET-023 no esta limpio (ROJO contra la 1.36.2)',
      not mc.lote_preparado(STAGE, CITA, 1), CITA[:200])

# ---------------------------------------------------------------- N: la lista de un SYS-018 (mc.no_volvio_nombra)
C, OTRA = os.path.join(BASE, 'c'), os.path.join(BASE, 'otra')
for d in (C, OTRA):
    os.makedirs(d)
FD, FB, FRED, FOTRA = (os.path.join(C, 'd.txt'), os.path.join(C, 'b.txt'), os.path.join(C, 'red.txt'),
                       os.path.join(OTRA, 'd.txt'))
for f in (FD, FB, FRED, FOTRA):
    mc.escribe_bytes(f, b'x\r\n')
CAUSA = mc.trozo_de_formato('SR_CAMBIADO_DURANTE_LA_ESCRITURA_FMT', 0, mc.virtual(mc.larga(FD)))


def no_volvio(*rutas):
    """Un SYS-018 como lo compone el servidor (Lsp.Texts: una fila por fichero con AnadeLineaDeRuta, en
    SR_FOTO_NO_VOLVIO_FMT, la ruta como la ensena: virtual y larga), con la causa que nombra d."""
    filas = '\n'.join('  %s: %s' % (mc.virtual(mc.larga(r)), CAT['SF_FOTO_CAMBIADO_POR_OTRO']) for r in rutas)
    return mc.trozo_de_formato('SR_FOTO_NO_VOLVIO_FMT', 0, filas, CAUSA)


R1 = no_volvio(FD)
check('N1 control: d en la lista (sola, con otra fila o dentro de un JSON "error"): lo nombra',
      mc.no_volvio_nombra(R1, FD) and mc.no_volvio_nombra(no_volvio(FB, FD), FD)
      and mc.no_volvio_nombra(json.dumps({'error': R1}), FD), R1[:300])
check('N2 b en la lista y d solo en la causa, o un INTERNAL que cita el SYS-018: no lo nombra',
      not mc.no_volvio_nombra(no_volvio(FB), FD) and not mc.no_volvio_nombra('[SYS-001 INTERNAL] ' + R1, FD), '')
check('N3 (K07) red.txt en la lista no es d.txt, ni otra\\d.txt (ROJO contra la 1.36.2)',
      not mc.no_volvio_nombra(no_volvio(FRED), FD) and not mc.no_volvio_nombra(no_volvio(FOTRA), FD), '')
SIN_SEPARADOR = no_volvio(FB).replace(mc.trozo_de_formato('SR_FOTO_NO_VOLVIO_FMT', 1), ' ')
check('N4 (K07) sin el separador del catalogo la lista no se come la causa, que nombra d (ROJO contra la 1.36.2)',
      not mc.no_volvio_nombra(SIN_SEPARADOR, FD) and mc.no_volvio(SIN_SEPARADOR) == (None, None), SIN_SEPARADOR[:300])
try:
    mc.no_volvio_nombra(R1, 'd.txt')
    suelto = 'lo acepto'
except ValueError as e:
    suelto = e
check('N5 un nombre suelto es un fallo de la bateria (ValueError), no un "no lo nombra"',
      isinstance(suelto, ValueError), suelto)

# ---------------------------------------------------------------- D: la nota de lo dejado (mc.dejado_nombra)
def con_dejados(*rutas):
    """Un deshacer completo con la nota de lo dejado detras, como lo compone el servidor (TFotoDeFicheros.Deshaz)."""
    filas = '\n'.join('  %s: %s' % (mc.virtual(mc.larga(r)), CAT['SF_FOTO_NO_LO_ESCRIBIO']) for r in rutas)
    return CAT['SR_CHANGESET_ROLLED_BACK_FMT'] + '\n' + mc.trozo_de_formato('SN_FOTO_DEJADOS_FMT', 0, filas)


NOTA_D = con_dejados(FD)
OTRA_NOTA = NOTA_D + '\n[SYS-045] In the trash, the copies this call took before writing: x'
check('D1 (P3) control: la nota de lo dejado nombra d, tambien con otra nota detras',
      mc.dejado_nombra(NOTA_D, FD) and mc.dejado_nombra(OTRA_NOTA, FD) and mc.dejado_nombra(con_dejados(FB, FD), FD),
      NOTA_D[-300:])
check('D2 un SYS-018 que lista d no es la nota de lo dejado, y la nota no es un SYS-018',
      not mc.dejado_nombra(R1, FD) and not mc.no_volvio_nombra(NOTA_D, FD) and not mc.dejado_nombra(con_dejados(FB), FD), '')
check('D3 red.txt o otra\\d.txt en la nota no son d',
      not mc.dejado_nombra(con_dejados(FRED), FD) and not mc.dejado_nombra(con_dejados(FOTRA), FD), '')

# ---------------------------------------------------------------- P: la pausa (mc.Pausa)
PAUSAS = os.path.join(BASE, 'pausas')
os.makedirs(PAUSAS)


def servidor(p, suelta=20):
    """El lado del servidor de la costura, simulado como es: abre la marca sin compartir y la suelta al aparecer
    <marca>.sigue (o a los suelta segundos). Como el, reintenta si coincide con el instante en que la pausa la mira
    (sin ello, un rojo en la regresion del 22-dic-2026: nadie llegaba)."""
    def corre():
        for _ in range(100):
            try:
                with mc.bloqueado(p.marca):
                    lim = time.perf_counter() + suelta
                    while time.perf_counter() < lim and not os.path.exists(p.sigue):
                        time.sleep(0.005)
                return
            except OSError:
                time.sleep(0.01)
    threading.Thread(target=corre, daemon=True).start()


def llega(p, segundos=10):
    """Espera a que la pausa vea llegar al servidor: fin() antes de eso deja de esperarlo."""
    lim = time.perf_counter() + segundos
    while not p.llego and time.perf_counter() < lim:
        time.sleep(0.005)
    return p.llego


p = mc.Pausa(PAUSAS, 'p1', lambda: b'lo que dejo el otro')
servidor(p)
ok = llega(p) and p.fin()
check('P1 (K08) control: llega y la accion acaba bien: cumplida, con lo que devolvio',
      ok and p.cumplida() and p.resultado == b'lo que dejo el otro', (ok, p.llego, p.hecha, p.error, p.resultado))


def lanza():
    raise RuntimeError('fallo del otro')


p = mc.Pausa(PAUSAS, 'p2', lanza)
servidor(p)
ok = llega(p) and p.fin()
check('P2 la accion lanza: no cumplida, y el error dice que', ok and not p.cumplida() and 'fallo del otro' in (p.error or ''),
      (ok, p.llego, p.hecha, p.error))

p = mc.Pausa(PAUSAS, 'p3', lambda: b'nada')
ok = p.fin()
check('P3 el servidor no llega: no cumplida', ok and not p.llego and not p.cumplida(), (ok, p.llego, p.hecha, p.error))

suelta = threading.Event()
p = mc.Pausa(PAUSAS, 'p4', lambda: suelta.wait(20))
servidor(p)
llego = llega(p)
durante = p.cumplida()
suelta.set()
ok = p.fin()
check('P4 (K08) con la accion aun en curso no esta cumplida, y al acabar si (ROJO contra la 1.36.2)',
      llego and not durante and ok and p.cumplida(), (llego, durante, ok, p.hecha, p.error))

suelta = threading.Event()
p = mc.Pausa(PAUSAS, 'p5', lambda: suelta.wait(20))
servidor(p, suelta=40)
llego = llega(p)
ok = p.fin(espera=0.5)
error, antes = p.error, p.cumplida()
suelta.set()
p.join(30)
check('P5 (K08) la accion pasa de la espera de fin(): fin() lo dice (False y error) y no esta cumplida, tampoco cuando '
      'acaba despues', llego and not ok and bool(error) and not antes and not p.is_alive() and not p.cumplida(),
      (llego, ok, error, antes, p.is_alive(), p.cumplida()))

# ---------------------------------------------------------------- S: un insert que sale bien (mc.solo_anade)
ANTES = b'unit U;\r\n\r\nimplementation\r\n\r\nend.\r\n'
CON = ANTES.replace(b'end.', b'procedure Hola;\r\nbegin\r\nend;\r\n\r\nend.')
LINEAS = {b'procedure Hola;', b'begin', b'end;', b''}
MAL = [('un byte de mas al final', CON + b'!'), ('una linea que no es de las dadas', CON.replace(b'end;', b'end; // otra')),
       ('una de antes cambiada', CON.replace(b'unit U;', b'unit V;')),
       ('una de antes que falta', CON.replace(b'implementation\r\n', b'')), ('sin fichero', None)]
check('S1 (K09) solo_anade: lo de antes entero y en su orden y solo lineas de las dadas; un byte de mas al final, una '
      'linea que no es de las dadas, una de antes cambiada o una que falta, no (ROJO contra la 1.36.2)',
      mc.solo_anade(ANTES, CON, LINEAS) and not any(mc.solo_anade(ANTES, x, LINEAS) for _, x in MAL),
      [t for t, x in MAL if mc.solo_anade(ANTES, x, LINEAS)])

mc.borra(BASE)
mc.fin('los jueces de las baterias de carreras: preview limpio, lista de un SYS-018, pausa e insert (K07, K08 y K09 de '
       'la auditoria diferencial de la 1.36.2)')
