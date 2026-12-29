# -*- coding: utf-8 -*-
"""P1 y P2 del revisor del paisaje de la 1.29: un UNC que nombra un .dproj del agente (su search path) no se
toca en disco antes de negarlo. La puerta de leer de varios lugares resolvia el UNC (RealPath) al preguntar a
los lugares del IDE, del vault y de la biblioteca, y delphi_projects miraba si la carpeta existia antes de la
jaula: los dos conectaban por SMB, con la cuenta del servicio, con el host que el agente pusiera. Medido el
7-nov-2026 contra produccion con \\\\192.0.2.1\\s (TEST-NET, no existe): 21 s delphi_projects y 23 s
delphi_diagnostics, frente a 0,02 y 2 s con una ruta local que no existe. La medida es el reloj: el intento SMB
contra una direccion que no contesta tarda lo que tarda Windows en rendirse; sin intento, nada.

Uso: python tests/python/test_unc_sin_tocar_129.py [ruta-al-exe]
"""
import os, sys, time
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('unc_sin_tocar_129')
JAIL = os.path.join(BASE, 'jail')
# un host DISTINTO por tool: Windows recuerda un host que no contesto, y la segunda tool contra el mismo salia
# rapida tambien con el fallo (medido: diagnostics paso con el build de antes tras los 21 s de projects). Y ninguno que
# haya usado otra bateria, y la tabla TCP en vez del reloj: con los dos fijos y un tope de 8 s, la segunda pasada
# salia verde tambien con el fallo (revisor de baterias de la 1.38)
HOSTS = {'unc1': mc.host_testnet_nuevo(), 'unc2': mc.host_testnet_nuevo()}
for d, v in (('unc1', '\\\\%s\\s' % HOSTS['unc1']), ('unc2', '\\\\%s\\s' % HOSTS['unc2']), ('local', 'D:\\NoExisteNada129\\s')):
    os.makedirs(os.path.join(JAIL, d))
    with open(os.path.join(JAIL, d, 'P.dproj'), 'w', newline='\r\n') as f:
        f.write('<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">\n  <PropertyGroup>\n'
                '    <MainSource>P.dpr</MainSource>\n    <DCC_UnitSearchPath>%s</DCC_UnitSearchPath>\n'
                '  </PropertyGroup>\n</Project>\n' % v)
    with open(os.path.join(JAIL, d, 'P.dpr'), 'w', newline='\r\n') as f:
        f.write('program P;\nbegin\nend.\n')
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=sys.argv[1] if len(sys.argv) > 1 else None)
srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='unc129', t=120)
try:
    for tool, unc, args in (('delphi_projects', 'unc1', lambda d: {'root': os.path.join(JAIL, d)}),
                            ('delphi_diagnostics', 'unc2', lambda d: {'path': os.path.join(JAIL, d, 'P.dpr')})):
        control = srv.call(tool, args('local'), 120)
        r, red = mc.red_durante(HOSTS[unc], lambda: srv.call(tool, args(unc), 120))
        check('%s con un UNC en el search path del .dproj: contesta, y no conecta con ese host' % tool,
              # "contesta" es que habla de ese proyecto: un {"ok": true} de quien no lo ha leido tampoco conecta con nadie
              not mc.fallo(control) and 'P.dpr' in control and not mc.fallo(r) and 'P.dpr' in r and not red,
              (red, control[:200], r[:200]))
finally:
    srv.cierra()
mc.borra(BASE)
mc.fin('UNC sin tocar el disco 1.29 (P1, P2)')
