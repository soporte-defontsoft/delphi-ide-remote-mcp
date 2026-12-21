# -*- coding: utf-8 -*-
"""El gemelo de E01 (auditoria diferencial de la 1.36.1) en los caminos de delphi_edit y delphi_textedit que ANOTAN
entre dos escrituras (TFotoDeFicheros.Anota), 21-dic-2026. La causa de E01, medida con una sonda DUnitX sobre el
codigo de la 1.36.1: Anota solo daba por ajeno lo que el juez de la llamada (Lsp.Puertas.LoDejadoPorLaLlamada) dice
que otro cambio DESPUES de una escritura de la llamada (ldOtroLoCambio). Si la llamada aun no habia escrito esa ruta
(ldNoLoToco) y otro la habia guardado, lo releido pasaba por nuestro: Vigila dejaba pasar el paso siguiente, que
escribia encima, y el deshacer devolvia la foto sobre el guardado ajeno. Sin esa anotacion, Vigila habria comparado
con la foto y parado. Dos caminos de edit llegan a anotar sin haber escrito: una entrada de tanda que no cambia nada
(old == new: UNCHANGED, y la tanda sigue; medido en produccion) e insert=metodo de un metodo que la clase ya
declaraba (solo se escribe la implementacion).

Por LA costura de prueba (mc.Pausa): tanda-anota (AplicaTanda, entre una entrada y su anotacion; sus dos puertas,
delphi_edit y delphi_textedit) e insert-anota (insert=rutina-global visible e insert=metodo, antes de anotar).

  T1 tanda: entrada 1 sin cambio, entrada 2 en la linea 3, entrada 3 que falla. En la pausa tras la entrada 1 otro
     guarda una marca en la linea 2: lo dice nombrando el fichero, y el fichero es el que dejo el otro (ROJO contra
     la 1.36.1 con la costura: EDIT-099 y la marca perdida). Desde la 1.37 (P3): la tanda nunca lo escribio, asi que
     es EDIT-099 con la nota de lo dejado (SYS-048) nombrandolo, no SYS-018
  T2 lo mismo sin la entrada que falla: no acaba APPLIED con la mezcla; se para, lo dice la nota de lo dejado y el
     fichero es el que dejo el otro (ROJO: EDIT-028 con la mezcla)
  T3 control: la entrada 1 ESCRIBE y otro guarda antes de anotarla: ya se paraba (ldOtroLoCambio)
  T4 control: sin pausa, la entrada sin cambio y la de la linea 3: EDIT-028 y la linea 3 cambiada
  T5 control: sin pausa, con la que falla: EDIT-099 y el fichero como estaba
  (T1-T5 por las dos puertas: delphi_textedit con un .txt, delphi_edit con un .pas)
  M1 insert=metodo de uno que la clase YA declaraba: otro guarda antes de anotar: la implementacion no se escribe
     encima (EDIT-073 con SYS-047) y el fichero es el que dejo el otro (ROJO: EDIT-104, la implementacion encima)
  M2 control: insert=metodo nuevo, otro guarda tras escribir la declaracion: SYS-018, lo suyo se queda y la
     implementacion no se escribe
  M3 control: sin pausa, el ya declarado: EDIT-104.  M4 control: sin pausa, el nuevo: EDIT-105
  V1 control: insert=rutina-global visible, otro guarda tras escribir el cuerpo: SYS-018, lo suyo se queda y la
     declaracion no se escribe
  V2 control: sin pausa: EDIT-103, el cuerpo y la declaracion

El rojo se mide contra el exe de la 1.36.1 con la costura de la 1.36.2 (los dos puntos, sin el arreglo de Anota):
contra el del tag, sin ella, ninguna pausa llega y los checks lo dicen.

M2 y V1 comparan el fichero ENTERO con lo que dejo el otro en la pausa (Pausa.resultado), y M3, M4 y V2 que lo de antes
sigue entero y solo se anadieron las lineas del insert (mc.solo_anade): un byte de mas al final pasaba (K09 de la
auditoria diferencial de la 1.36.2).

Uso:  python tests/test_carreras_edit_1362.py [exe]
"""
import os
import sys
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('carreras_edit_1362')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
PAUSAS = os.path.join(BASE, 'pausas')  # fuera de la jaula: el agente no la ve
os.makedirs(PAUSAS)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=sys.argv[1] if len(sys.argv) > 1 else None)
srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL, 'DELPHI_MCP_TEST_PAUSES': PAUSAS}), nombre='carreras-edit-1362',
               t=120)

MARCA = (b'// linea dos', b'// MARCA EXTERNA')  # lo que guarda el otro: la linea 2, sin mover lineas
TANDA = (b'unit UTanda;\r\n\r\ninterface\r\n\r\nimplementation\r\n\r\n'
         b'// linea uno\r\n// linea dos\r\n// linea tres\r\n\r\nend.\r\n')
PUERTAS = (('textedit', 'delphi_textedit', '.txt'), ('edit', 'delphi_edit', '.pas'))
SIN_CAMBIO = {'old': '// linea uno', 'new': '// linea uno'}
ESCRIBE_1 = {'old': '// linea uno', 'new': '// linea UNO'}
LINEA_3 = {'old': '// linea tres', 'new': '// linea TRES'}
FALLA = {'old': '// esto no esta en el fichero', 'new': '// nada'}
CLASE = (b'unit UCuenta;\r\n\r\ninterface\r\n\r\ntype\r\n  TCuenta = class\r\n  public\r\n%s  end;\r\n\r\n'
         b'implementation\r\n\r\n// linea dos\r\n\r\nend.\r\n')
DECLARADO = b'    procedure Suma;\r\n'
METODO = {'insert': 'metodo', 'inclass': 'TCuenta', 'visibility': 'public', 'code': 'procedure Suma;\nbegin\nend;'}
VISIBLE = b'unit UVisible;\r\n\r\ninterface\r\n\r\nimplementation\r\n\r\n// linea dos\r\n\r\nend.\r\n'
RUTINA = {'insert': 'rutina-global', 'visible': True, 'code': 'procedure Hola;\nbegin\nend;'}
IMPL = {b'procedure TCuenta.Suma;', b'begin', b'end;', b''}  # las lineas que anade un insert (mc.solo_anade)
HOLA = {b'procedure Hola;', b'begin', b'end;', b''}


def marca(p):
    """Lo que hace el otro proceso en la pausa: guarda la marca sobre lo que hay en ese momento. Devuelve lo que
    dejo (Pausa.resultado), para compararlo entero al final."""
    datos = mc.bytes_de(p)
    if MARCA[0] not in datos:
        raise AssertionError('sin la linea 2 que marcar: %r' % datos)
    mc.escribe_bytes(p, datos.replace(*MARCA))
    return datos.replace(*MARCA)


def dejado(r, p):
    """Lo dice la nota de lo dejado (SYS-048) nombrando p, y no un SYS-018: la operacion nunca lo escribio y no queda
    nada suyo en el (P3 de la 1.37)."""
    return mc.dejado_nombra(r, p) and not mc.abre(r, 'SR_FOTO_NO_VOLVIO_FMT')


def llama(nombre, fichero, original, punto, herramienta, args):
    """El fichero en su carpeta, la llamada y, con punto, el otro guardando en su pausa."""
    d = os.path.join(JAIL, nombre)
    os.makedirs(d)
    p = os.path.join(d, fichero)
    mc.escribe_bytes(p, original)
    pausa = mc.Pausa(PAUSAS, punto, lambda: marca(p)) if punto else None
    try:
        r = srv.call(herramienta, dict(args, path=p), t=120)
    finally:
        if pausa:
            pausa.fin()
    return r, pausa, mc.bytes_de(p), p


try:
    for clave, herramienta, ext in PUERTAS:
        def tanda(nombre, punto, entradas):
            return llama(nombre + clave, 'f' + ext, TANDA, punto, herramienta, {'edits': entradas})

        r, pausa, f, p = tanda('t1', 'tanda-anota', [SIN_CAMBIO, LINEA_3, FALLA])
        check('T1 %s: entrada sin cambio, otro guarda antes de anotarla y la tercera falla: lo dice (SYS-018) '
              'nombrando el fichero y queda lo del otro (ROJO contra la 1.36.1 con la costura: EDIT-099 y la marca '
              'perdida; P3: la nota de lo dejado, no SYS-018)' % clave, pausa.cumplida() and dejado(r, p)
              and f == TANDA.replace(*MARCA),
              (f, pausa.llego, pausa.error, r[:700]))
        r, pausa, f, p = tanda('t2', 'tanda-anota', [SIN_CAMBIO, LINEA_3])
        check('T2 %s: lo mismo sin la que falla: no acaba APPLIED con la mezcla; se para (SYS-018) y queda lo del '
              'otro (ROJO: EDIT-028 con la mezcla)' % clave,
              pausa.cumplida() and dejado(r, p) and f == TANDA.replace(*MARCA), (f, pausa.llego, pausa.error, r[:700]))
        r, pausa, f, p = tanda('t3', 'tanda-anota', [ESCRIBE_1, LINEA_3])
        check('T3 %s control: la entrada 1 escribe y otro guarda antes de anotarla: se para (SYS-018) y queda lo '
              'del otro' % clave, pausa.cumplida() and mc.no_volvio_nombra(r, p)
              and f == TANDA.replace(b'// linea uno', b'// linea UNO').replace(*MARCA),
              (f, pausa.llego, pausa.error, r[:700]))
        r, pausa, f, p = tanda('t4', None, [SIN_CAMBIO, LINEA_3])
        check('T4 %s control: sin pausa, EDIT-028 y la linea 3 cambiada' % clave,
              mc.abre(r, 'SN_PATCH_EDITS_OK_FMT') and f == TANDA.replace(b'// linea tres', b'// linea TRES'),
              (r[:500], f))
        r, pausa, f, p = tanda('t5', None, [SIN_CAMBIO, LINEA_3, FALLA])
        check('T5 %s control: sin pausa, con la que falla: EDIT-099 y el fichero como estaba' % clave,
              mc.abre(r, 'SR_PATCH_EDITS_ROLLED_FMT') and f == TANDA, (r[:500], f))

    r, pausa, f, p = llama('m1', 'UCuenta.pas', CLASE % DECLARADO, 'insert-anota', 'delphi_edit', METODO)
    check('M1 insert=metodo de uno ya declarado, otro guarda antes de anotar: la implementacion no se escribe encima '
          '(EDIT-073 con SYS-047) y queda lo del otro (ROJO contra la 1.36.1 con la costura: EDIT-104, la '
          'implementacion encima)', pausa.cumplida() and mc.abre(r, 'SR_EDIT_INSERT_FALLO_IMPLEMENTACION_FMT')
          and mc.es(r, 'SR_CAMBIADO_DURANTE_LA_ESCRITURA_FMT') and f == (CLASE % DECLARADO).replace(*MARCA),
          (f, pausa.llego, pausa.error, r[:700]))
    r, pausa, f, p = llama('m2', 'UCuenta.pas', CLASE % b'', 'insert-anota', 'delphi_edit', METODO)
    check('M2 control: insert=metodo nuevo, otro guarda tras la declaracion: SYS-018 nombrando el fichero, lo suyo se '
          'queda y la implementacion no se escribe', pausa.cumplida() and mc.no_volvio_nombra(r, p) and f is not None
          and f == pausa.resultado and MARCA[1] in f and b'procedure Suma;' in f and b'TCuenta.Suma' not in f,
          (f, pausa.llego, pausa.error, r[:700]))
    r, pausa, f, p = llama('m3', 'UCuenta.pas', CLASE % DECLARADO, None, 'delphi_edit', METODO)
    check('M3 control: sin pausa, el ya declarado: EDIT-104 y la implementacion escrita',
          mc.abre(r, 'SK_EDIT_INSERT_METODO_SOLO_IMPL_FMT') and f is not None and b'TCuenta.Suma' in f
          and mc.solo_anade(CLASE % DECLARADO, f, IMPL), (r[:500], f))
    r, pausa, f, p = llama('m4', 'UCuenta.pas', CLASE % b'', None, 'delphi_edit', METODO)
    check('M4 control: sin pausa, el nuevo: EDIT-105 con sus dos mitades',
          mc.abre(r, 'SK_EDIT_INSERT_METODO_DOS_MITADES_FMT') and f is not None and b'procedure Suma;' in f
          and b'TCuenta.Suma' in f and mc.solo_anade(CLASE % b'', f, IMPL | {b'procedure Suma;'}), (r[:500], f))

    r, pausa, f, p = llama('v1', 'UVisible.pas', VISIBLE, 'insert-anota', 'delphi_edit', RUTINA)
    check('V1 control: insert=rutina-global visible, otro guarda tras el cuerpo: SYS-018 nombrando el fichero, lo '
          'suyo se queda y la declaracion no se escribe', pausa.cumplida() and mc.no_volvio_nombra(r, p) and f is not None
          and f == pausa.resultado and MARCA[1] in f and f.count(b'procedure Hola;') == 1
          and f.index(b'procedure Hola;') > f.index(b'implementation'), (f, pausa.llego, pausa.error, r[:700]))
    r, pausa, f, p = llama('v2', 'UVisible.pas', VISIBLE, None, 'delphi_edit', RUTINA)
    check('V2 control: sin pausa, EDIT-103 con el cuerpo y la declaracion',
          mc.abre(r, 'SK_EDIT_INSERT_RUTINA_ANTES_FMT') and f is not None and f.count(b'procedure Hola;') == 2
          and mc.solo_anade(VISIBLE, f, HOLA),
          (r[:500], f))
finally:
    srv.cierra()
mc.borra(BASE)
mc.fin('carreras con otro escritor dentro de las tandas y los insert de delphi_edit (gemelo de E01, 1.36.2)')
