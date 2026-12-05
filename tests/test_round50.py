# -*- coding: utf-8 -*-
"""Round 50: la estructura de carpetas de un proyecto la decide el programador.

Lo que enseno el sandbox el 2026-09-21, en diez minutos de usar las tools como
un agente cualquiera, y que ninguna de las 69 baterias veia:

  D  delphi_create ignoraba "dir" en silencio para todo lo que no fuese un
     proyecto: la unit caia junto al .dpr y la respuesta decia que bien.
  P  el buscador de proyectos de una unit solo subia UN nivel: una unit a tres
     carpetas de su .dpr no tenia proyecto.
  M  mover una CARPETA entera dejaba el .dpr/.dproj apuntando a donde ya no
     habia nada, con respuesta de exito.
  B  borrar una CARPETA entera, lo mismo: el proyecto dejaba de compilar.

Desde V19 (1.23) move y delete son los del operador y no re-apuntan nada: P, M
y B miden la NOTA (el proyecto, a tres carpetas, con la cuenta de lo que lista)
y el camino del agente para arreglarlo - fix-references tras mover, remove-unit
tras borrar -, hasta que compila.

"dir" es una subcarpeta RELATIVA al proyecto y pasa por la misma lista blanca
que set-output (ValidOutputFolder): ni absolutas, ni unidad, ni "..".

(La negativa de "out" de delphi_adb_linux - el "File name is empty" - solo se
puede medir con un nodo Linux vivo; se probo contra el Fedora y no tiene
bateria.)
"""
import os
import time
import mcp_cliente as mc
from mcp_cliente import check


BASE = mc.carpeta('round50')
EXEDIR = os.path.join(BASE, 'srv')
JAIL = os.path.join(BASE, 'jail')
FUERA = os.path.join(BASE, 'fuera')
for d in (EXEDIR, JAIL, FUERA):
    os.makedirs(d)
EXE = mc.copia_exe(EXEDIR)

TOK = 'r50'
PORT = mc.puerto_libre()
open(os.path.join(EXEDIR, 'settings.ini'), 'w').write('\n'.join([
    '[Server]', 'BindIP=127.0.0.1', '',
    '[Workspace.R50]', 'Token=%s' % TOK, 'Roots=%s' % JAIL, '']))
proc = mc.lanza_http(EXE, PORT, mc.entorno())
# sin texto, el mensaje entero en el detalle (como siempre en esta bateria)
cli = mc.Http(PORT, TOK, respaldo_json=True)
cli.session('r50')
call = cli.call


PROY = os.path.join(JAIL, 'Tienda')
DPR = os.path.join(PROY, 'Tienda.dpr')
DPROJ = os.path.join(PROY, 'Tienda.dproj')
SEP = chr(92)


def proyecto():
    return (open(DPR, encoding='utf-8-sig', errors='replace').read(),
            open(DPROJ, encoding='utf-8-sig', errors='replace').read())


def rechazo_dir(r, malo=None):
    """La negativa CONCRETA de la lista blanca de "dir" (ValidOutputFolder),
    que repite la "dir" rechazada: tal cual si es relativa; con unidad, sale
    enmascarada y solo se mira que la nombre."""
    eco = '"dir"="%s"' % malo if malo and not os.path.isabs(malo) else '"dir"="'
    return (mc.rechazado(r) and eco in r
            and mc.es(r, 'SR_CREATE_SUBDIR_REL_FMT'))


def rechazo_jaula(r):
    return mc.rechazado(r) and mc.es(r, 'SR_JAIL_FMT')


def compila():
    b = call('delphi_build', {'project': DPROJ})
    return '"success":true' in b.replace(' ', ''), b[:300]


try:
    r = call('delphi_create', {'kind': 'project-console', 'name': 'Tienda',
                               'dir': PROY})
    check('D0 proyecto creado', mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r[:160])

    # ------------------------------------------------------------------- D
    r = call('delphi_create', {'kind': 'unit', 'name': 'UCliente',
                               'project': DPR,
                               'dir': SEP.join(['Nucleo', 'Modelos', 'Dto']),
                               'content': 'unit UCliente;\r\n\r\ninterface\r\n\r\n'
                               'type\r\n  TCliente = class\r\n  end;\r\n\r\n'
                               'implementation\r\n\r\nend.\r\n'})
    donde = os.path.join(PROY, 'Nucleo', 'Modelos', 'Dto', 'UCliente.pas')
    rel = SEP.join(['Nucleo', 'Modelos', 'Dto', 'UCliente.pas'])
    dpr, dproj = proyecto()
    check('D1 "dir" crea la unit en la subcarpeta, tan honda como se pida',
          os.path.exists(donde) and
          not os.path.exists(os.path.join(PROY, 'UCliente.pas')), r[:200])
    check('D2 ...y la registra con su ruta RELATIVA en el .dpr y en el .dproj',
          rel in dpr and ('Include="%s"' % rel) in dproj, dpr[:300])
    malas = ((SEP.join(['C:', 'Windows', 'Temp']), 'absoluta'),
             (SEP.join(['..', 'fuera']), 'con ..'),
             (SEP.join(['Nucleo', '..', '..', 'x']), 'con .. en medio'),
             ('a"b', 'con comillas (inyeccion en el .dproj)'),
             (FUERA, 'absoluta fuera de la jaula'))
    for malo, nombre in malas:
        r = call('delphi_create', {'kind': 'unit', 'name': 'UMala',
                                   'project': DPR, 'dir': malo})
        # la lista blanca; una absoluta de FUERA la para antes la jaula. Antes
        # valia "RECHAZAD" o un "error" en los 30 primeros caracteres: una
        # negativa por otro motivo, o un error del protocolo, pasaban.
        check('D3 una "dir" %s se rechaza' % nombre,
              rechazo_dir(r, malo) or (os.path.isabs(malo) and rechazo_jaula(r)),
              r[:160])
    hay = [os.path.join(d, f) for d, _, fs in os.walk(BASE) for f in fs
           if f.lower() == 'umala.pas']
    check('D4 ...y ninguna de las cinco ha dejado un UMala.pas en ningun sitio',
          not hay and 'UMala' not in proyecto()[0], hay)
    # Las dos absolutas de D3 estan FUERA de la jaula, asi que las para la
    # jaula y no la regla "sin ruta absoluta" de la lista blanca. Desde la 1.32 una
    # absoluta DENTRO del proyecto es esa carpeta dicha de otra forma y vale su
    # parte relativa (arnes de Hermes con qwen3.8-flash-next, 5-dic-2026: 8 de 92
    # mandaron la carpeta del proyecto entera); esa parte pasa por la MISMA lista
    # blanca, que es lo que esta comprobacion mide: D3c.
    r = call('delphi_create', {'kind': 'unit', 'name': 'UAbsDentro',
                               'project': DPR, 'dir': os.path.join(PROY, 'Abs')})
    check('D3b una "dir" absoluta DENTRO del proyecto se toma por su parte relativa: Abs\\UAbsDentro.pas',
          not mc.rechazado(r) and os.path.isfile(os.path.join(PROY, 'Abs', 'UAbsDentro.pas'))
          and ("in 'Abs%sUAbsDentro.pas'" % SEP) in proyecto()[0], r[:160])
    r = call('delphi_create', {'kind': 'unit', 'name': 'UAbsMala',
                               'project': DPR, 'dir': os.path.join(PROY, 'a+b')})
    check('D3c ...y esa parte relativa pasa por la lista blanca: "a+b" dentro del proyecto se rechaza',
          rechazo_dir(r) and not os.path.exists(os.path.join(PROY, 'a+b')), r[:160])
    r = call('delphi_create', {'kind': 'unit', 'name': 'UProducto',
                               'project': DPR, 'dir': 'Nucleo/Modelos',
                               'content': 'unit UProducto;\r\n\r\ninterface\r\n\r\n'
                               'uses\r\n  UCliente;\r\n\r\ntype\r\n'
                               '  TProducto = class\r\n'
                               '    Comprador: TCliente;\r\n  end;\r\n\r\n'
                               'implementation\r\n\r\nend.\r\n'})
    check('D5 la barra normal tambien vale como separador',
          os.path.exists(os.path.join(PROY, 'Nucleo', 'Modelos',
                                      'UProducto.pas')), r[:200])
    # B6 (revisor del paisaje de la 1.29): una letra de otro alfabeto es una letra; la lista blanca era solo ASCII
    # y "Modulos" con su acento se negaba (CREATE-001). Lo que el XML no admite (U+FFFE) o no se ve (un espacio
    # duro) sigue fuera. D6, detras, compila el proyecto con ellas dentro.
    for carpeta, unit in (('M' + chr(0xF3) + 'dulos', 'UModulo'), (chr(0x41C) + chr(0x43E) + chr(0x434), 'UCirilica')):
        r = call('delphi_create', {'kind': 'unit', 'name': unit, 'project': DPR, 'dir': carpeta})
        dpr, dproj = proyecto()
        check('D5b B6 "dir"=%s: la unit se crea y se registra con su carpeta' % carpeta.encode('unicode_escape').decode(),
              os.path.exists(os.path.join(PROY, carpeta, unit + '.pas')) and
              (carpeta + SEP + unit + '.pas') in dpr and ('Include="%s"' % (carpeta + SEP + unit + '.pas')) in dproj, r[:200])
    for malo in ('a' + chr(0xFFFE) + 'b', 'a' + chr(0xA0) + 'b'):
        r = call('delphi_create', {'kind': 'unit', 'name': 'UMalaB6', 'project': DPR, 'dir': malo})
        check('D5c B6 "dir" con %s: negada por la lista blanca' % malo.encode('unicode_escape').decode(),
              mc.rechazado(r) and mc.es(r, 'SR_CREATE_SUBDIR_REL_FMT') and not os.path.exists(os.path.join(PROY, malo)), r[:160])
    ok, det = compila()
    check('D6 y el proyecto COMPILA con las units repartidas en carpetas',
          ok, det)

    # ------------------------------------------------------------------- P
    dto = os.path.join(PROY, 'Nucleo', 'Modelos', 'Dto')
    antes = proyecto()
    r = call('delphi_move', {'path': os.path.join(dto, 'UCliente.pas'),
                             'dest': os.path.join(dto, 'UClienteDto.pas')})
    check('P1 renombrar una unit a TRES carpetas del .dpr: la nota encuentra su proyecto, sin tocarlo',
          mc.es(r, 'SN_REFERENCIAS_CRUZAN_FMT') and
          ('Tienda.dpr (1 %s)' % mc.catalogo()['SF_CRUZA_UNITS']) in r and proyecto() == antes, r[-500:])
    call('delphi_move', {'path': os.path.join(dto, 'UClienteDto.pas'),
                         'dest': os.path.join(dto, 'UCliente.pas')})
    ok, det = compila()
    check('P2 ...y de vuelta a su nombre, compila', ok, det)

    # ------------------------------------------------------------------- M
    antes = proyecto()
    r = call('delphi_move', {'path': os.path.join(PROY, 'Nucleo'),
                             'dest': os.path.join(PROY, 'Dominio')})
    check('M1 mover una CARPETA: el proyecto sin tocar y la nota con las DOS units que lista',
          proyecto() == antes and mc.es(r, 'SN_REFERENCIAS_CRUZAN_FMT') and
          ('Tienda.dpr (2 %s)' % mc.catalogo()['SF_CRUZA_UNITS']) in r, r[-500:])
    r = call('delphi_config', {'command': 'fix-references', 'project': DPROJ})
    dpr, dproj = proyecto()
    check('M2 ...fix-references las re-apunta por su nombre (.dpr y .dproj)',
          SEP.join(['Dominio', 'Modelos', 'Dto', 'UCliente.pas']) in dpr and
          ('Include="%s"' % SEP.join(['Dominio', 'Modelos', 'UProducto.pas'])) in dproj and
          ('Nucleo' + SEP) not in dpr and ('Nucleo' + SEP) not in dproj, r[:300])
    ok, det = compila()
    check('M3 ...y el proyecto compila', ok, det)

    # ------------------------------------------------------------------- B
    antes = proyecto()
    r = call('delphi_delete', {'path': os.path.join(PROY, 'Dominio')})
    check('B1 borrar una CARPETA: el proyecto sin tocar y la nota (FILE-046) con las DOS units',
          proyecto() == antes and mc.es(r, 'SN_REFERENCIAS_A_LO_BORRADO_FMT') and
          ('Tienda.dpr (2 %s)' % mc.catalogo()['SF_CRUZA_UNITS']) in r, r[-500:])
    for u in (SEP.join(['Dominio', 'Modelos', 'Dto', 'UCliente.pas']), SEP.join(['Dominio', 'Modelos', 'UProducto.pas'])):
        r = call('delphi_config', {'command': 'remove-unit', 'project': DPROJ, 'path': os.path.join(PROY, u)})
    dpr, dproj = proyecto()
    check('B2 ...remove-unit las saca del .dpr y del .dproj',
          'UCliente' not in dpr and 'UProducto' not in dpr and
          'UCliente' not in dproj and 'UProducto' not in dproj, r[:300])
    ok, det = compila()
    check('B3 ...y el proyecto compila', ok, det)
finally:
    try:
        proc.kill()
    except Exception:
        pass
    time.sleep(0.5)
    mc.borra(BASE)

mc.fin('test_round50')
