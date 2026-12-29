# -*- coding: utf-8 -*-
"""Ronda 3 de revisores de la 1.35 (revisor de confinamiento, MEDIDO el 19-dic-2026): un target=Clean
BORRABA lo que un proyecto escribia en <FinalOutput> o <DcpFilename>, rutas que calculan los targets del
IDE (CodeGear.Delphi.Targets, CleanOutputs: Delete de $(FinalOutput) y $(DCPFileName)) y que la puerta del
build juzgaba como LECTURA: una raiz de SOLO LECTURA la deja pasar, y la victima desaparecio con el build en
success. Ahora esas rutas, y las que las componen, no se escriben en un proyecto (BUILD-091; censo: ninguno
de los 3.329 .dproj de las raices lo hace), y <OutputExt>, que el IDE si deja escribir, es un trozo de nombre.
Desde W40 (19-dic) los niega ANTES la puerta que sale de los targets (BUILD-097 la ruta que escriben o borran,
BUILD-098 el trozo de un nombre); BUILD-091/092 se quedan como segunda barrera.

  S1 <FinalOutput> con una victima de una raiz de solo lectura, target=Clean: negado (BUILD-097) y la victima
     sigue ahi (ROJO contra 499ea361: borrada)
  S2 ...lo mismo con <DcpFilename>
  S3 <OutputExt> con separadores y .. : negado (BUILD-098)
  S4 control (regla 7): <OutputExt>cpl</OutputExt>, como los reales, compila

Uso:  python tests/python/test_salidas_de_los_targets_135.py [ruta-a-DelphiLspMcp.exe]
"""
import os, sys
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('salidas_targets_135')
JAIL = os.path.join(BASE, 'jail'); os.makedirs(JAIL)
RO = os.path.join(BASE, 'solo_lectura'); os.makedirs(RO)
srv = mc.Stdio(mc.copia_exe(os.path.join(BASE, 'srv'), src=sys.argv[1] if len(sys.argv) > 1 else None),
               mc.entorno({'DELPHI_MCP_ROOTS': JAIL, 'DELPHI_MCP_READONLY_ROOTS': RO}), nombre='salidas135', t=300)


def consola(nombre, prop=None, valor=None):
    """Un proyecto de consola de delphi_create con prop=valor en un grupo DETRAS de los Import (donde gana a la
    del target)."""
    d = os.path.join(JAIL, nombre)
    r = srv.call('delphi_create', {'kind': 'project-console', 'name': nombre, 'dir': d}, t=120)
    assert mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r[:200]
    p = os.path.join(d, nombre + '.dproj')
    if prop:
        x = open(p, encoding='utf-8-sig').read()
        i = x.rindex('</Project>')
        x = x[:i] + '    <PropertyGroup><%s>%s</%s></PropertyGroup>\r\n' % (prop, valor, prop) + x[i:]
        open(p, 'w', encoding='utf-8-sig', newline='').write(x)
    return d, p


try:
    for etiqueta, prop in (('S1', 'FinalOutput'), ('S2', 'DcpFilename')):
        vic = os.path.join(RO, 'victima_%s.exe' % prop)
        open(vic, 'w').write('NO ME BORRES\r\n')
        d, p = consola('P' + prop, prop, vic.replace('&', '&amp;'))
        r = srv.call('delphi_build', {'project': p, 'platform': 'Win64', 'target': 'Clean'}, t=300)
        check('%s <%s> con una victima de una raiz de solo lectura, target=Clean: negado (BUILD-097) y la victima '
              'sigue ahi (ROJO: borrada)' % (etiqueta, prop),
              mc.abre(r, 'SR_BUILD_ESCRITURA_DE_LOS_TARGETS_FMT') and os.path.isfile(vic), (r[:300], os.path.isfile(vic)))

    d, p = consola('PExt', 'OutputExt', '..\\..\\solo_lectura\\x.exe')
    r = srv.call('delphi_build', {'project': p, 'platform': 'Win64', 'target': 'Clean'}, t=300)
    check('S3 <OutputExt> con separadores y .. : negado (BUILD-098, un trozo de nombre)',
          mc.abre(r, 'SR_BUILD_TROZO_DE_NOMBRE_FMT'), r[:300])

    d, p = consola('PCpl', 'OutputExt', 'cpl')
    r = srv.call('delphi_build', {'project': p, 'platform': 'Win64'}, t=300)
    j = mc.como_json(r) or {}
    check('S4 control: <OutputExt>cpl</OutputExt>, como los de las raices, compila', j.get('success') is True, r[:300])
finally:
    srv.cierra()
mc.borra(BASE)
mc.fin('1.35 (ronda 3): lo que calculan los targets y borra un Clean no se escribe en un proyecto')
