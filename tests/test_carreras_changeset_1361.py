# -*- coding: utf-8 -*-
"""D02 y D03 de la auditoria diferencial de la 1.36.0 (GPT Astra 6.3), medidos el 21-dic-2026 con un mutante de
medida: dos carreras con OTRO escritor (el IDE guardando) dentro del commit de un changeset. Solo se reproducen
parando el servidor en un punto exacto: por LA costura de prueba (Lsp.Settings.PausaDePrueba, David 21-dic). Con
DELPHI_MCP_TEST_PAUSES = una carpeta, el servidor para en <punto> si alli esta el fichero <punto>: lo abre sin
compartir mientras espera (asi se sabe que llego) y sigue al aparecer <punto>.sigue. En la pausa, esta bateria
(para el servidor, otro proceso) escribe.

  C1 (D02) move a->d + edit de b, con b sujeto (el paso 2 falla sin tocar b). En la pausa tras el renombre
     (changeset-move-traido) otro guarda d: el deshacer NO lo borra, no dice "ALL the files are back" y a vuelve
     (ROJO contra la 1.36.0 con la costura: CHSET-026 y d borrado sin copia; lo traido era una RELECTURA de d)
  C2 control de C1, sin pausa: CHSET-026, a vuelve y no queda d
  C3 control de C1: la pausa ANTES de anotar el paso (changeset-anota) y otro guarda d: se queda y se dice (SYS-018)
  C4 (D03) delete de a (V0), aprobado. En la pausa tras comprobar las huellas (changeset-commit-foto) otro guarda
     V1: no se borra, se dice (SYS-047) y V1 se queda (ROJO contra la 1.36.0 con la costura: COMMIT COMPLETE y V1
     a la papelera; la foto era una segunda lectura, no los bytes comprobados)
  C5 control de C4, sin pausa: el delete entra (COMMIT COMPLETE)
  C6 (el control de D02 que pidio el auditor: dos pasos sobre la misma ruta) edit de la linea 1 de f, edit de la
     linea 3 de f y edit de b sujeto. En la pausa antes de anotar el PRIMER paso (changeset-anota) otro guarda un
     marcador en la linea 2: el commit se para antes de escribir f otra vez y el marcador se queda, se diga (SYS-018)
     (ROJO contra la 1.36.0 con la costura: CHSET-026 "ALL the files are back" y el marcador PERDIDO; Anota releia
     el fichero y daba por nuestro lo que otro guardo). Medida la causa: con la misma escritura DESPUES de anotar,
     el tag ya paraba (SYS-047) y lo conservaba
  C7 lo mismo sin el paso que falla: no acaba en COMMIT COMPLETE con la mezcla sin decirlo (ROJO: COMMIT COMPLETE)

El rojo se mide contra el exe de la 1.36.0 con la MISMA costura en los mismos sitios (el mutante de medida, fuera
del repo): contra el del tag sin ella, ninguna pausa llega y los checks lo dicen.

Uso:  python tests/test_carreras_changeset_1361.py [exe]
"""
import ctypes
import os
import sys
import threading
import time
from ctypes import wintypes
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

k32 = ctypes.WinDLL('kernel32', use_last_error=True)
k32.CreateFileW.argtypes = [wintypes.LPCWSTR, wintypes.DWORD, wintypes.DWORD, wintypes.LPVOID,
                            wintypes.DWORD, wintypes.DWORD, wintypes.HANDLE]
k32.CreateFileW.restype = wintypes.HANDLE
k32.CloseHandle.argtypes = [wintypes.HANDLE]
INVALIDO = wintypes.HANDLE(-1).value


def sujeta(p):
    """p abierto compartiendo SOLO la lectura (como test_deshacer_ajeno_136): se lee, no se sustituye."""
    h = k32.CreateFileW(p, 0x80000000, 1, None, 3, 0x80, None)
    if h in (INVALIDO, None):
        raise OSError('no se pudo sujetar %s: %d' % (p, ctypes.get_last_error()))
    return h


def lo_tiene_el_servidor(p):
    try:
        with open(p, 'rb'):
            return False
    except PermissionError:
        return True
    except FileNotFoundError:
        return False


class Pausa(threading.Thread):
    """Arma la pausa <punto>; cuando el servidor llega, hace accion() y le dice que siga."""

    def __init__(self, punto, accion):
        super().__init__(daemon=True)
        self.marca = os.path.join(PAUSAS, punto)
        self.sigue = self.marca + '.sigue'
        self.accion, self.llego, self.error, self.acabo = accion, False, None, threading.Event()
        if os.path.exists(self.sigue):
            os.remove(self.sigue)
        open(self.marca, 'wb').close()
        self.start()

    def run(self):
        lim = time.perf_counter() + 60
        while time.perf_counter() < lim and not self.acabo.is_set():
            if lo_tiene_el_servidor(self.marca):
                self.llego = True
                break
            time.sleep(0.005)
        try:
            if self.llego:
                self.accion()
        except Exception as e:
            self.error = repr(e)
        finally:
            open(self.sigue, 'wb').close()
            lim = time.perf_counter() + 30
            while time.perf_counter() < lim:
                try:
                    os.remove(self.marca)
                    break
                except FileNotFoundError:
                    break
                except PermissionError:
                    time.sleep(0.01)
            if os.path.exists(self.sigue):
                os.remove(self.sigue)

    def fin(self):
        self.acabo.set()
        self.join(60)


def lee(p):
    if not os.path.exists(p):
        return None
    with open(p, 'rb') as f:
        return f.read()


def escribe(p, datos):
    with open(p, 'wb') as f:
        f.write(datos)


def lote(ops):
    t = srv.call('delphi_changeset', {'command': 'begin'})
    cid = t.split('CHANGESET ')[1].split(' ')[0] if 'CHANGESET ' in t else ''
    srv.call('delphi_changeset', {'command': 'stage', 'id': cid, 'ops': ops})
    pv = srv.call('delphi_changeset', {'command': 'preview', 'id': cid})
    return cid, pv


def carpeta(nombre):
    d = os.path.join(JAIL, nombre)
    os.makedirs(d)
    return d


A0 = b'alfa uno\r\nalfa dos\r\n'
EXTERNO = b'GUARDADO EXTERNO EN d\r\n'


def move_y_falla(nombre, punto):
    """C1-C3: move a->d + edit de b sujeto; con punto, en su pausa otro guarda d."""
    d = carpeta(nombre)
    a, b, dd = os.path.join(d, 'a.txt'), os.path.join(d, 'b.txt'), os.path.join(d, 'd.txt')
    escribe(a, A0)
    escribe(b, b'beta uno\r\nbeta dos\r\n')
    cid, pv = lote([{'kind': 'move', 'path': a, 'dest': dd},
                    {'kind': 'edit', 'path': b, 'old': 'beta dos', 'new': 'beta DOS'}])
    h = sujeta(b)
    pausa = Pausa(punto, lambda: escribe(dd, EXTERNO)) if punto else None
    try:
        r = srv.call('delphi_changeset', {'command': 'commit', 'id': cid}, t=120)
    finally:
        k32.CloseHandle(h)
        if pausa:
            pausa.fin()
    return r, pausa, lee(a), lee(dd), pv


try:
    r, p, a, dd, pv = move_y_falla('c1', 'changeset-move-traido')
    check('C1 D02: otro guarda d tras el renombre y antes de apuntarlo: el deshacer no lo borra ni dice "ALL the files '
          'are back", y a vuelve (ROJO contra la 1.36.0 con la costura: CHSET-026 y d borrado sin copia)',
          p.llego and p.error is None and not mc.es(r, 'SR_CHANGESET_ROLLED_BACK_FMT') and dd == EXTERNO and a == A0,
          (p.llego, p.error, r[:500], a, dd, pv[:200]))
    r, p, a, dd, pv = move_y_falla('c2', None)
    check('C2 control: sin pausa, CHSET-026, a vuelve y no queda d', mc.es(r, 'SR_CHANGESET_ROLLED_BACK_FMT')
          and a == A0 and dd is None, (r[:400], a, dd))
    r, p, a, dd, pv = move_y_falla('c3', 'changeset-anota')
    check('C3 control: otro guarda d antes de anotar el paso: se queda y se dice (SYS-018)',
          p.llego and mc.es(r, 'SR_FOTO_NO_VOLVIO_FMT') and dd == EXTERNO and a == A0, (p.llego, r[:500], a, dd))

    for nombre, punto in (('c4', 'changeset-commit-foto'), ('c5', None)):
        d = carpeta(nombre)
        a = os.path.join(d, 'a.txt')
        escribe(a, b'V0 uno\r\nV0 dos\r\n')
        cid, pv = lote([{'kind': 'delete', 'path': a}])
        pausa = Pausa(punto, lambda: escribe(a, b'V1 GUARDADO EXTERNO\r\n')) if punto else None
        try:
            r = srv.call('delphi_changeset', {'command': 'commit', 'id': cid}, t=120)
        finally:
            if pausa:
                pausa.fin()
        if punto:
            check('C4 D03: otro guarda V1 tras comprobar las huellas del preview: el delete no se lleva V1 sin aprobarlo '
                  '(SYS-047) y V1 se queda (ROJO contra la 1.36.0 con la costura: COMMIT COMPLETE y V1 a la papelera)',
                  pausa.llego and mc.es(r, 'SR_CAMBIADO_DURANTE_LA_ESCRITURA_FMT')
                  and lee(a) == b'V1 GUARDADO EXTERNO\r\n', (pausa.llego, r[:500], lee(a)))
        else:
            check('C5 control: sin pausa, el delete entra (COMMIT COMPLETE)',
                  mc.es(r, 'SN_CHANGESET_COMMITTED_FMT') and lee(a) is None, (r[:300], lee(a)))

    for nombre, falla in (('c6', True), ('c7', False)):
        d = carpeta(nombre)
        f, b = os.path.join(d, 'f.txt'), os.path.join(d, 'b.txt')
        escribe(f, b'linea uno\r\nlinea dos\r\nlinea tres\r\n')
        escribe(b, b'beta uno\r\nbeta dos\r\n')
        ops = [{'kind': 'edit', 'path': f, 'old': 'linea uno', 'new': 'linea UNO'},
               {'kind': 'edit', 'path': f, 'old': 'linea tres', 'new': 'linea TRES'}]
        if falla:
            ops.append({'kind': 'edit', 'path': b, 'old': 'beta dos', 'new': 'beta DOS'})
        cid, pv = lote(ops)
        h = sujeta(b) if falla else None
        pausa = Pausa('changeset-anota', lambda: escribe(f, lee(f).replace(b'linea dos', b'MARCA EXTERNA')))
        try:
            r = srv.call('delphi_changeset', {'command': 'commit', 'id': cid}, t=120)
        finally:
            if h:
                k32.CloseHandle(h)
            pausa.fin()
        check('%s dos pasos sobre f y otro guarda entre el primero y su anotacion%s: se para y se dice (SYS-018), y el '
              'marcador se queda (ROJO contra la 1.36.0 con la costura: %s)'
              % (nombre.upper(), ' (y un paso que falla)' if falla else '',
                 'CHSET-026 y el marcador perdido' if falla else 'COMMIT COMPLETE con la mezcla'),
              pausa.llego and mc.es(r, 'SR_FOTO_NO_VOLVIO_FMT') and b'MARCA EXTERNA' in (lee(f) or b''),
              (pausa.llego, r[:500], lee(f)))
finally:
    srv.cierra()
mc.borra(BASE)
mc.fin('carreras con otro escritor dentro del commit de un changeset (D02/D03 de la auditoria diferencial de la 1.36.0)')
