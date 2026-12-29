# -*- coding: utf-8 -*-
"""1.29.4 (DP): toda respuesta de un Deploy dice con que perfil fue y de donde salio, tambien cuando falla.

Un agente desplego 8 veces sin profile= y las 8 fallaron con E0003 contra el host del perfil que el IDE tiene por
defecto para Linux64; ninguna respuesta decia que perfil uso ni de donde salio (profile y profileSource solo iban
con el exito), y en 4 la llamada siguiente volvio a ir sin profile (15-22 nov 2026). Un perfil falso con el
paclient de verdad: msbuild compila, llega al Deploy y falla en la conexion. Ese paclient no lee el APPDATA de la
bateria y va a localhost:64211 (medido el 18-dic-2026, W26 de la 1.35): antes se mide que ahi no escucha nadie
(mc.paclient_del_ide_sin_destino); si escucha, el proyecto no compila y P1/P2 caen con el motivo dicho.

  P1 Deploy SIN profile= de un proyecto con su <Profile> (set-profile): falla en la conexion y dice profile=<el
     suyo>, profileSource=project y, en profileNote, de donde salio y los perfiles de Linux64 (ROJO contra la 1.29.3)
  P2 Deploy CON profile=: falla igual y dice profile=<ese> y profileSource=call, sin profileNote (lo nombro el agente)
  P3 control: un Build, que no despliega, no lleva profile ni profileSource

Uso:  python tests/python/test_deploy_perfil_1294.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import sys
import mcp_cliente as mc
from mcp_cliente import check

exe_src = sys.argv[1] if len(sys.argv) > 1 else None
BASE = mc.carpeta('deploy-perfil-1294')
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=exe_src)
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
PERFIL = 'mcp-dp1294-%d' % os.getpid()
APPD, HOST = mc.appdata_perfil(BASE, PERFIL, host='192.0.2.1', platform='Linux64')
P = os.path.join(JAIL, 'Perfil', 'Perfil.dproj')
env = mc.entorno({'DELPHI_MCP_ROOTS': JAIL, 'APPDATA': APPD, 'DELPHI_MCP_REMOTE_HOSTS': HOST,
                  'DELPHI_MCP_ALLOW_REMOTE_RUN': '1', 'DELPHI_MCP_REMOTE_RUN_PROJECTS': P})
srv = mc.Stdio(EXE, env, nombre='deploy-perfil-1294', t=600)


def build(**extra):
    args = {'project': P, 'platform': 'Linux64', 'config': 'Debug'}
    args.update(extra)
    t = srv.call('delphi_build', args, t=600)
    return t, mc.como_json(t) or {}


def fallo_de_conexion(r):
    return r.get('success') is False and any('E0003' in e for e in (r.get('errors') or []))


try:
    srv.call('delphi_create', {'kind': 'project-console', 'dir': os.path.dirname(P), 'name': 'Perfil'})
    srv.call('delphi_config', {'command': 'add-platform', 'platform': 'Linux64', 'project': P})
    if not mc.paclient_del_ide_sin_destino(P, 'P1/P2 miden el fallo de conexion del caso de campo'):
        mc.no_compila(P)
    t = srv.call('delphi_config', {'command': 'set-profile', 'platform': 'Linux64', 'profile': PERFIL,
                                   'project': P})
    check('fixture: el proyecto lleva su perfil (set-profile)', not mc.fallo(t), t[:300])

    t, r = build(target='Deploy')
    check('P1 fixture: el Deploy sin profile= llega a msbuild y falla en la conexion (E0003)', fallo_de_conexion(r),
          t[:600])
    nota = r.get('profileNote') or ''
    # el fragmento de donde salio, compuesto como lo compone el servidor (un SF_ no lleva etiqueta)
    de_donde = mc.catalogo()['SF_BUILD_PERFIL_DEL_PROYECTO_FMT'] % (PERFIL, 'Linux64')
    check('P1 dice el perfil y de donde salio: profile=%s, profileSource=project (ROJO contra la 1.29.3)' % PERFIL,
          r.get('profile') == PERFIL and r.get('profileSource') == 'project', (r.get('profile'), r.get('profileSource')))
    check('P1 ...y profileNote: que lo puso el proyecto (set-profile) y los perfiles de Linux64',
          mc.es(nota, 'SN_BUILD_DEPLOY_PERFIL_SIN_RESPUESTA_FMT') and de_donde in nota and
          'Linux64: ' in nota and PERFIL in nota.split('Linux64: ', 1)[-1], nota[:500])

    t, r = build(target='Deploy', profile=PERFIL)
    check('P2 fixture: el Deploy con profile= falla igual en la conexion', fallo_de_conexion(r), t[:600])
    check('P2 profile=%s, profileSource=call, y sin profileNote: lo nombro el agente' % PERFIL,
          r.get('profile') == PERFIL and r.get('profileSource') == 'call' and 'profileNote' not in r,
          (r.get('profile'), r.get('profileSource'), r.get('profileNote')))

    t, r = build(target='Build')
    check('P3 control: un Build no lleva profile ni profileSource', bool(r) and 'profile' not in r and
          'profileSource' not in r, t[:400])
finally:
    srv.cierra()
    mc.borra(BASE)
mc.fin('el perfil de un Deploy, tambien cuando falla 1.29.4 (DP)')
