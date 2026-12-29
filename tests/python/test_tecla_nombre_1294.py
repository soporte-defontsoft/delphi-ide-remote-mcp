# -*- coding: utf-8 -*-
"""1.29.4 (DK): delphi_desktop key en un destino Linux acepta la tecla por su NOMBRE, y el codigo solo en cifras.

La misma tecla tenia dos contratos: en Windows por nombre (enter, f4) y en Linux por su codigo evdev, que el agente
tenia que saber de memoria (Enter 28) y que no es el de X11 (Enter 36, que en evdev es la J: D22 de la 1.29.3). Desde
la 1.29.4 el nombre vale en los dos; en Linux lo resuelve el nodo con el mapa de teclado del escritorio (el juez), y
un nombre que el mapa no tiene no pulsa nada. El codigo en Linux se leia con StrToIntDef, que acepta signo, $ y x:
'$1B' (el Escape de Windows) pulsaba la evdev 27, la "]".

  K1 el contrato: code, command y modifiers dicen que la tecla va por NOMBRE en los dos destinos, y en Linux tambien
     el codigo evdev (NOT X11)
  K2 Linux: un nombre (enter, Escape, f4, a, shift, k, Super_R, KP_Enter, ISO_Level3_Shift) pasa la puerta y llega a
     buscar el nodo, DESK-021 (ROJO contra la 1.29.3: DESK-014)
  K3 Linux (control): un codigo en cifras (28, 1, 0028) pasa igual
  K4 Linux: lo que no es ni cifras ni nombre se niega con DESK-014 sin llegar al nodo: '$1B' y '+5' (ROJO contra la
     1.29.3: pulsaban la 27 y la 5), '-1', '0', '00', '1a', '_a', 'Super-R', 'a b', 'a;b'
  K5 Windows (control): un nombre sigue pasando, y uno con guion bajo sigue negado (DESK-010): el guion bajo es de
     los nombres XKB de Linux
  K6 Linux con modifiers: code=k modifiers=ctrl pasa la puerta (DESK-021)

Lo que hace el nodo con el nombre (resolverlo con el mapa del escritorio, y no pulsar nada, ni los modificadores, si
no lo tiene) se mide en vivo contra un escritorio Linux: aqui no hay escritorio y no se finge. Sin node\\ junto a la
copia del servidor y con un paclient falso: nada se pulsa en ESTA maquina ni sale de ella.

Uso:  python tests/python/test_tecla_nombre_1294.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import sys
import mcp_cliente as mc
from mcp_cliente import check

exe_src = sys.argv[1] if len(sys.argv) > 1 else None
BASE = mc.carpeta('tecla-nombre-1294')
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=exe_src)
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
LINUX, WIN = 'perfil-linux', 'perfil-win'
APPD, HOST = mc.appdata_perfil(BASE, LINUX, host='192.0.2.1', platform='Linux64')
mc.appdata_perfil(BASE, WIN, host='192.0.2.1', platform='Win64')
env = mc.entorno({'DELPHI_MCP_ROOTS': JAIL, 'APPDATA': APPD, 'DELPHI_MCP_REMOTE_HOSTS': HOST,
                  'DELPHI_MCP_ALLOW_REMOTE_RUN': '1', 'DELPHI_MCP_REMOTE_RUN_PROJECTS': 'all',
                  'DELPHI_MCP_DESKTOP_HOSTS': '*', 'DELPHI_MCP_PACLIENT': mc.paclient_falso('tecla-nombre-1294')})
srv = mc.Stdio(EXE, env, nombre='tecla-nombre-1294', t=180)


def tecla(perfil, code, **extra):
    args = {'command': 'key', 'profile': perfil, 'code': code}
    args.update(extra)
    return srv.call('delphi_desktop', args, t=120)


try:
    tools = (srv.request('tools/list', t=60) or {}).get('result', {}).get('tools', [])
    T = next((t for t in tools if t['name'] == 'delphi_desktop'), {})
    props = T.get('inputSchema', {}).get('properties', {})
    code = props.get('code', {}).get('description', '')
    check('K1 code: el NOMBRE en los dos destinos (la lista entera) y en Linux tambien el evdev, NOT X11',
          'NAME' in code and 'f1..f12, a..z' in code and 'evdev' in code and 'X11' in code
          and 'The other kind is refused' not in code, code)
    cmd = props.get('command', {}).get('description', '')
    check('K1 command: key por su NOMBRE (ya no "Linux code on a Linux target")',
          'key (one key by its NAME' in cmd and 'Linux code on a Linux target' not in cmd, cmd[-400:])
    mods = props.get('modifiers', {}).get('description', '')
    check('K1 modifiers: el ejemplo de Ctrl+K por nombre, el mismo en los dos', 'code=k modifiers=ctrl' in mods
          and 'code=37' not in mods, mods)

    for nombre in ('enter', 'Escape', 'f4', 'a', 'shift', 'k', 'Super_R', 'KP_Enter', 'ISO_Level3_Shift'):
        r = tecla(LINUX, nombre)
        check('K2 Linux code=%s: pasa la puerta y llega a buscar el nodo (DESK-021) (ROJO contra la 1.29.3)' % nombre,
              mc.es(r, 'SR_ADBLINUX_NONODE') and not mc.es(r, 'SR_ADBLINUX_NEEDCODE'), r[:300])

    for cifras in ('28', '1', '0028'):
        r = tecla(LINUX, cifras)
        check('K3 control: Linux code=%s (cifras) sigue pasando (DESK-021)' % cifras,
              mc.es(r, 'SR_ADBLINUX_NONODE') and not mc.es(r, 'SR_ADBLINUX_NEEDCODE'), r[:300])

    for malo in ('$1B', '+5', '-1', '0', '00', '1a', '_a', 'Super-R', 'a b', 'a;b'):
        r = tecla(LINUX, malo)
        check('K4 Linux code=%r: DESK-014, sin llegar al nodo%s' % (
              malo, ' (ROJO contra la 1.29.3: lo leia StrToIntDef)' if malo in ('$1B', '+5') else ''),
              mc.rechazado(r) and mc.es(r, 'SR_ADBLINUX_NEEDCODE') and not mc.es(r, 'SR_ADBLINUX_NONODE'), r[:300])

    r = tecla(WIN, 'enter')
    check('K5 control: Windows code=enter sigue pasando (DESK-021)',
          mc.es(r, 'SR_ADBLINUX_NONODE') and not mc.es(r, 'SR_DESKTOP_NEEDCODE'), r[:300])
    r = tecla(WIN, 'Super_R')
    check('K5 control: Windows code=Super_R sigue negado (DESK-010): el guion bajo es de los nombres XKB',
          mc.rechazado(r) and mc.es(r, 'SR_DESKTOP_NEEDCODE'), r[:300])

    r = tecla(LINUX, 'k', modifiers='ctrl')
    check('K6 Linux code=k modifiers=ctrl: pasa la puerta (DESK-021)',
          mc.es(r, 'SR_ADBLINUX_NONODE') and not mc.es(r, 'SR_ADBLINUX_NEEDCODE'), r[:300])
finally:
    srv.cierra()
    mc.borra(BASE)
mc.fin('la tecla por su nombre tambien en Linux 1.29.4 (DK)')
