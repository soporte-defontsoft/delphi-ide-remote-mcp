# -*- coding: utf-8 -*-
r"""1.35, hallado como CLIENTE validando produccion (18-dic-2026): la nota MOVE-023 (lo que cruza el
borde de lo movido y "ahora lleva a otro sitio") nombraba un .dproj RENOMBRADO EN SU CARPETA: "P.dproj
(2 path(s))". Esas dos eran DCC_ExeOutput y DCC_DcuOutput, `.\$(Platform)\$(Config)` como las escribe
el IDE (y nuestro scaffold): desde el mismo sitio llevan al mismo sitio.

CAUSA MEDIDA (leida y reproducida en produccion): Lsp.Mudanzas.RutaReapuntada comparaba TEXTO, no
destino: la ruta recompuesta desde el sitio nuevo (IncludeFor) sale sin el `.\`, no es el texto escrito
y se contaba. Lo mismo con una directiva `{$I .\Defs.inc}` de una unidad renombrada en su carpeta
(DirectivasQueCruzan, el mismo helper). Arreglo: si la ruta escrita, leida desde el sitio nuevo, ya
lleva a donde esta su destino, no hay nada que re-apuntar.

  R1 move P.dproj -> Q.dproj en su carpeta: sin MOVE-023. ROJA contra el build de 023be608.
  R2 move UDef.pas (con {$I .\Defs.inc}) -> UDef2.pas en su carpeta: sin MOVE-023. ROJA igual.
  R3 control: rename P.dpr -> R.dpr en su carpeta (in 'UMain.pas'): sin MOVE-023 (ya iba).
  R4 control (regla 7: lo que ya funcionaba): Q.dproj a sub\: MOVE-023 lo nombra (sus salidas
     relativas llevan ahora a sub\...).
  R5 control: R.dpr a sub\: MOVE-023 lo nombra (UMain.pas se queda fuera).

Uso:  python tests/test_mudanza_en_su_sitio_135.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import sys
import mcp_cliente as mc
from mcp_cliente import check

TITULO = '1.35: MOVE-023 y un renombrado en su carpeta'
exe_src = sys.argv[1] if len(sys.argv) > 1 else None
BASE = mc.carpeta('mudanza-en-su-sitio-135')
APP = os.path.join(BASE, 'app')
SUB = os.path.join(APP, 'sub')

EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=exe_src)
srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': APP}), nombre='su-sitio', t=300)


def nombra(r, fichero):
    """MOVE-023 y, en ella, la ruta entera de fichero - por su forma LARGA, la que escribe el servidor
    (con %TEMP% en 8.3 la de la bateria no casaba: mc.larga)."""
    return mc.es(r, 'SN_REFERENCIAS_CRUZAN_FMT') and mc.larga(fichero).lower() in r.lower()


try:
    r = srv.call('delphi_create', {'kind': 'project-vcl', 'name': 'P', 'dir': APP})
    assert not mc.rechazado(r), r[:400]
    with open(os.path.join(APP, 'P.dproj'), encoding='utf-8-sig') as f:
        assert '.\\$(Platform)\\$(Config)' in f.read(), 'el .dproj nuevo ya no escribe .\\$(Platform)'
    r = srv.call('delphi_create', {'kind': 'include', 'name': 'Defs', 'dir': APP, 'content': '{ nada }'})
    assert not mc.rechazado(r), r[:400]
    r = srv.call('delphi_create', {'kind': 'unit', 'name': 'UDef', 'dir': APP,
                                   'content': 'unit UDef;\r\n\r\ninterface\r\n\r\n{$I .\\Defs.inc}\r\n\r\n'
                                              'implementation\r\n\r\nend.\r\n'})
    assert not mc.rechazado(r), r[:400]

    r = srv.call('delphi_move', {'path': os.path.join(APP, 'P.dproj'), 'dest': os.path.join(APP, 'Q.dproj')})
    check('R1 P.dproj -> Q.dproj en su carpeta: renombrado y SIN MOVE-023 (sus .\\$(Platform) llevan al '
          'mismo sitio)', not mc.fallo(r) and os.path.isfile(os.path.join(APP, 'Q.dproj')) and
          not mc.es(r, 'SN_REFERENCIAS_CRUZAN_FMT'), r[:600])

    r = srv.call('delphi_move', {'path': os.path.join(APP, 'UDef.pas'), 'dest': os.path.join(APP, 'UDef2.pas')})
    check('R2 UDef.pas ({$I .\\Defs.inc}) -> UDef2.pas en su carpeta: SIN MOVE-023',
          not mc.fallo(r) and os.path.isfile(os.path.join(APP, 'UDef2.pas')) and
          not mc.es(r, 'SN_REFERENCIAS_CRUZAN_FMT'), r[:600])

    r = srv.call('delphi_move', {'path': os.path.join(APP, 'P.dpr'), 'dest': os.path.join(APP, 'R.dpr')})
    check('R3 control: P.dpr -> R.dpr en su carpeta: SIN MOVE-023',
          not mc.fallo(r) and os.path.isfile(os.path.join(APP, 'R.dpr')) and
          not mc.es(r, 'SN_REFERENCIAS_CRUZAN_FMT'), r[:600])

    r = srv.call('delphi_move', {'path': os.path.join(APP, 'Q.dproj'), 'dest': os.path.join(SUB, 'Q.dproj')})
    check('R4 control: Q.dproj a sub\\: MOVE-023 lo nombra (sus salidas llevan ahora a sub\\)',
          not mc.fallo(r) and nombra(r, os.path.join(SUB, 'Q.dproj')), r[:600])

    r = srv.call('delphi_move', {'path': os.path.join(APP, 'R.dpr'), 'dest': os.path.join(SUB, 'R.dpr')})
    check('R5 control: R.dpr a sub\\: MOVE-023 lo nombra (UMain.pas se quedo fuera)',
          not mc.fallo(r) and nombra(r, os.path.join(SUB, 'R.dpr')), r[:600])
finally:
    srv.cierra()
    mc.borra(BASE)

mc.fin(TITULO)
