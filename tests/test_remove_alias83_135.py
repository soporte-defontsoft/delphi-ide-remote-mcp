# -*- coding: utf-8 -*-
r"""1.35, hallado al pasar baterias sin el TEMP largo (18-dic-2026): un remove-* de delphi_config con el
ALIAS 8.3 de lo que add-* escribio en largo no encontraba su entrada. remove-deployfile decia CFG-031 y
remove-searchpath CFG-022 de una entrada que estaba (test_contratos_1222 DF7/DF9, test_v012, test_round8
#19, test_auditoria_1201 D4f y test_mudanza X7b, con %TEMP% en 8.3).

CAUSA MEDIDA: desde P3/A3 de la 1.35 la entrada (AlargaRutas) no alargaba NINGUN path de un remove-*
- es lo que el proyecto DICE, y alargarlo abria SMB hacia un UNC ajeno -, y lo de dentro contaba con
la forma larga: SameDeployFile y EsEntradaPedida comparaban TEXTO con lo que add-* escribio en largo,
y remove-unit sacaba el nombre de la unit del alias (UALIAS~1). La 1.34.0 pasa esas baterias con el
TEMP corto; 023be608 no. Arreglo: (1) la entrada deja sin alargar solo la que no se toca
(RutaSinTocarElDisco: un UNC ajeno o un prefijo de dispositivo); (2) UN juez para los search path y
las entradas de despliegue, MismoSitioEscrito (Mcp.Tools.Config): igual escrita o, las dos completas y
sin macros, igual por NormPath, como MismoInclude - una entrada ESCRITA en 8.3 sigue casando.

Las rutas 8.3 se piden a Windows (mc.corta), no al TEMP: la bateria mide lo mismo con el TEMP largo.

  D1 add-deployfile con la ruta larga y remove-deployfile con su alias 8.3: fuera del .dproj y del
     .deployproj (CFG-030). ROJA contra 023be608: CFG-031.
  S1 add-searchpath con la larga y remove-searchpath con su alias: quitada (CFG-021). ROJA: CFG-022.
  S2 remove-searchpath paths=[alias de A, LibZ]: REMOVED 1 y "Not in it" nombra solo LibZ, B se queda.
     ROJA: CFG-022 de las dos.
  S3 una entrada ESCRITA en 8.3 en el .dproj (como la deja otra herramienta) y add-searchpath de su
     forma larga: CFG-020, ya estaba, y el .dproj igual. ROJA contra 023be608: se anadia otra vez.
  S4 control (P3/A3, lo que ya funcionaba): remove-searchpath con el 8.3 tal como esta escrito la quita.
  S5 ...y con la forma larga tambien.
  U1 remove-unit con el alias 8.3 de una unidad listada en largo: fuera del .dpr y del .dproj. ROJA
     contra 023be608: "REMOVED unit UALIAS~1" y la unidad seguia listada.
  U2 la barrera de P3/A3: remove-unit de una entrada UNC ajena con un '~' (\\192.0.2.1\s\ABCDEF~1\...),
     tal como la escribe el proyecto: quitada y sin esperar a SMB (alargarla iria a ese host).

Si el volumen no da nombres 8.3, no se mide (NOTA).

Uso:  python tests/test_remove_alias83_135.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import re
import sys
import time
import mcp_cliente as mc
from mcp_cliente import check

TITULO = '1.35: un remove-* de delphi_config con el alias 8.3 de su entrada'
exe_src = sys.argv[1] if len(sys.argv) > 1 else None
BASE = mc.larga(mc.carpeta('remove-alias83-135'))
APP = os.path.join(BASE, 'app')
LIBA = os.path.join(APP, 'Biblioteca Larga A')
LIBB = os.path.join(APP, 'Biblioteca Larga B')
DATOS = os.path.join(APP, 'Datos Del Despliegue', 'fichero de datos.txt')
UDIR = os.path.join(APP, 'Unidades Del Proyecto')
UPAS = os.path.join(UDIR, 'UAliasLarga.pas')


def lee(path):
    with open(path, encoding='utf-8-sig') as f:
        return f.read()


def escribe(path, texto):
    with open(path, 'w', encoding='utf-8-sig', newline='') as f:
        f.write(texto)


for d in (LIBA, LIBB, os.path.dirname(DATOS), UDIR):
    os.makedirs(d, exist_ok=True)
with open(DATOS, 'w') as f:
    f.write('dato\n')
with open(UPAS, 'w', newline='') as f:
    f.write('unit UAliasLarga;\r\n\r\ninterface\r\n\r\nimplementation\r\n\r\nend.\r\n')
CORTAS = {p: mc.corta(p) for p in (LIBA, LIBB, DATOS, UPAS)}
SIN_83 = [p for p, c in CORTAS.items() if not c or c.lower() == p.lower()]

if SIN_83:
    mc.borra(BASE)
    mc.fin(TITULO, sin_checks='el volumen no da nombres 8.3 a %s: no hay alias que medir' % SIN_83[0])
    sys.exit(0)

EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=exe_src)
srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': APP}), nombre='alias83-135', t=300)
try:
    r = srv.call('delphi_create', {'kind': 'project-vcl', 'name': 'Pa', 'dir': APP})
    assert not mc.rechazado(r), r[:400]
    DPROJ = os.path.join(APP, 'Pa.dproj')
    DPR = os.path.join(APP, 'Pa.dpr')
    MANI = os.path.join(APP, 'Pa.deployproj')

    # --- D1 ---
    r = srv.call('delphi_config', {'project': DPROJ, 'command': 'add-deployfile', 'platform': 'Win64',
                                   'path': DATOS}, 240)
    assert mc.es(r, 'SN_CONFIG_DEPLOY_ADDED_FMT'), r[:400]
    assert 'fichero de datos.txt' in lee(DPROJ) and 'fichero de datos.txt' in lee(MANI)
    r = srv.call('delphi_config', {'project': DPROJ, 'command': 'remove-deployfile', 'platform': 'Win64',
                                   'path': CORTAS[DATOS]}, 240)
    check('D1 remove-deployfile con el alias 8.3 (%s) de la entrada escrita en largo: fuera del .dproj y del '
          '.deployproj (ROJA contra 023be608: CFG-031)' % os.path.basename(CORTAS[DATOS]),
          mc.es(r, 'SN_CONFIG_DEPLOY_REMOVED_FMT') and 'fichero de datos.txt' not in lee(DPROJ)
          and 'fichero de datos.txt' not in lee(MANI), r[:400])

    # --- S1 ---
    r = srv.call('delphi_config', {'project': DPROJ, 'command': 'add-searchpath', 'path': LIBA})
    assert mc.es(r, 'SN_CONFIG_PATH_ADDED_FMT') and 'Biblioteca Larga A' in lee(DPROJ), r[:400]
    r = srv.call('delphi_config', {'project': DPROJ, 'command': 'remove-searchpath', 'path': CORTAS[LIBA]})
    check('S1 remove-searchpath con el alias 8.3 de la carpeta escrita en largo: quitada (ROJA: CFG-022)',
          mc.es(r, 'SN_CONFIG_PATH_REMOVED_FMT') and 'Biblioteca Larga A' not in lee(DPROJ), r[:400])

    # --- S2 ---
    r = srv.call('delphi_config', {'project': DPROJ, 'command': 'add-searchpath', 'paths': [LIBA, LIBB]})
    assert mc.es(r, 'SN_CONFIG_PATHS_ADDED_FMT'), r[:400]
    r = srv.call('delphi_config', {'project': DPROJ, 'command': 'remove-searchpath',
                                   'paths': [CORTAS[LIBA], 'LibZ']})
    resto = r.split('Not in it')[-1] if 'Not in it' in r else ''
    t = lee(DPROJ)
    check('S2 remove-searchpath paths=[alias de A, LibZ]: REMOVED 1, "Not in it" nombra solo LibZ, B se queda '
          '(ROJA: CFG-022 de las dos)',
          mc.es(r, 'SN_CONFIG_PATHS_REMOVED_FMT') and 'REMOVED 1' in r and 'LibZ' in resto
          and os.path.basename(CORTAS[LIBA]).lower() not in resto.lower()
          and 'Biblioteca Larga A' not in t and 'Biblioteca Larga B' in t, r[:400])

    # --- S3: la entrada de B escrita en 8.3, como la deja otra herramienta ---
    def planta_b_corta():
        t = lee(DPROJ)
        if LIBB not in t:
            r = srv.call('delphi_config', {'project': DPROJ, 'command': 'add-searchpath', 'path': LIBB})
            assert mc.es(r, 'SN_CONFIG_PATH_ADDED_FMT'), r[:400]
            t = lee(DPROJ)
        assert t.count(LIBB) == 1, t[-1500:]
        escribe(DPROJ, t.replace(LIBB, CORTAS[LIBB]))
        assert CORTAS[LIBB] in lee(DPROJ) and 'Biblioteca Larga B' not in lee(DPROJ)

    planta_b_corta()
    antes = open(DPROJ, 'rb').read()
    r = srv.call('delphi_config', {'project': DPROJ, 'command': 'add-searchpath', 'path': LIBB})
    check('S3 add-searchpath de la forma larga de una entrada escrita en 8.3: CFG-020, ya estaba, y el .dproj '
          'igual (ROJA contra 023be608: se anadia otra vez)',
          mc.es(r, 'SN_CONFIG_PATH_PRESENT_FMT') and open(DPROJ, 'rb').read() == antes, r[:400])

    # --- S4: control P3/A3, el 8.3 tal como esta escrito ---
    r = srv.call('delphi_config', {'project': DPROJ, 'command': 'remove-searchpath', 'path': CORTAS[LIBB]})
    check('S4 control: remove-searchpath con el 8.3 tal como lo escribe el proyecto: quitada',
          mc.es(r, 'SN_CONFIG_PATH_REMOVED_FMT') and CORTAS[LIBB] not in lee(DPROJ), r[:400])

    # --- S5: la entrada en 8.3 y el agente con la larga ---
    planta_b_corta()
    r = srv.call('delphi_config', {'project': DPROJ, 'command': 'remove-searchpath', 'path': LIBB})
    check('S5 ...y con la forma larga de esa entrada en 8.3: quitada',
          mc.es(r, 'SN_CONFIG_PATH_REMOVED_FMT') and CORTAS[LIBB] not in lee(DPROJ), r[:400])

    # --- U1: control, remove-unit ya comparaba por la forma larga (MismoInclude) ---
    r = srv.call('delphi_config', {'project': DPROJ, 'command': 'add-unit', 'path': UPAS})
    assert not mc.rechazado(r) and 'UAliasLarga' in lee(DPR), r[:400]
    r = srv.call('delphi_config', {'project': DPROJ, 'command': 'remove-unit', 'path': CORTAS[UPAS]})
    check('U1 remove-unit con el alias 8.3 de una unidad listada en largo: fuera del .dpr y del .dproj (ROJA '
          'contra 023be608: "REMOVED unit UALIAS~1" y seguia listada)',
          not mc.rechazado(r) and 'UAliasLarga' not in lee(DPR) and 'UAliasLarga' not in lee(DPROJ), r[:400])

    # --- U2: la barrera de P3/A3 sigue: un UNC ajeno con '~' no se alarga (seria SMB hacia ese host) ---
    # un host que ninguna bateria ha usado, y la tabla TCP en vez del reloj: Windows recuerda uno que fallo y contesta al
    # momento, sin red (revisor de baterias de la 1.38)
    host = mc.host_testnet_nuevo()
    unc = r'\\%s\s\ABCDEF~1\UOtraUnc.pas' % host
    src = lee(DPR)
    src2 = re.sub(r'(\buses\s*\r?\n)', lambda m: m.group(1) + "  UOtraUnc in '%s',\r\n" % unc, src, count=1)
    assert src2 != src, src[:300]
    escribe(DPR, src2)
    escribe(DPROJ, lee(DPROJ).replace('<ItemGroup>', '<ItemGroup>\r\n        <DCCReference Include="%s"/>' % unc, 1))
    r, red = mc.red_durante(host, lambda: srv.call('delphi_config', {'project': DPROJ, 'command': 'remove-unit', 'path': unc}))
    check('U2 remove-unit de una entrada UNC ajena con "~", tal como la escribe el proyecto: quitada (CFG-125) '
          'y sin conectar con su host',
          mc.es(r, 'SN_UNIT_REMOVED_FUERA_FMT') and 'UOtraUnc' not in lee(DPR) and 'UOtraUnc' not in lee(DPROJ)
          and not red, (red, r[:400]))
finally:
    srv.cierra()
    mc.borra(BASE)

mc.fin(TITULO)
