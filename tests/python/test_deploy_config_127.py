# -*- coding: utf-8 -*-
r"""C de la 1.27: lo que el proyecto despliega con otra configuracion, y el manifiesto que se genera en Linux.

Medido el 3-nov-2026 contra el Zorin, como agente: add-deployfile de un fichero de datos sin config= lo
anade a la configuracion activa (Debug), como el Deployment Manager del IDE, que anade a una sola; un
Deploy de Release despues no lo llevo y la respuesta no decia nada (la app enseno "SIN DATOS"). Y
BUILD-005 decia que una app GUI necesita el manifiesto rico del IDE: para Linux64 el IDE escribe el
mismo, el binario (el .deployproj de un FMX suyo), y una FMX corrio con el.

Un perfil falso con el paclient de verdad: msbuild compila, llega al Deploy y falla. El aviso es de lo
que despliega esa configuracion, no de como acabo, asi que va tambien con un Deploy que falla; el camino
bueno se midio en vivo. Ese paclient no lee el APPDATA de la bateria y va a localhost:64211 (medido el
18-dic-2026, W26 de la 1.35): Datos llega a el solo tras medir que ahi no escucha nadie
(mc.paclient_del_ide_sin_destino: D8 mide su E0003); Solo y SinCfg no compilan (mc.no_compila: miden el
manifiesto y la nota, que el servidor hace antes de msbuild).

  D1 add-deployfile sin config= dice que es solo de esa configuracion
  D2 un Deploy de Release con el fichero solo en Debug lo dice (deployNotThisConfig), y falla en msbuild
  D3 un Deploy de Debug no dice nada
  D4 con el fichero tambien en Release, nada
  D5 el manifiesto que se genera en Linux dice lo medido (BUILD-067), no BUILD-005
  D6 (revisor del paisaje de la 1.27) un proyecto SIN configuraciones declaradas, desplegado en Debug y luego en
     Prod: el manifiesto gana el binario de Prod (ROJA: EnsurePlatformOutputEntries salia con CUALQUIER
     ProjectOutput de la plataforma, y el Deploy de Prod no enviaba el binario)
  D7 la salida de Debug con una Condition propia que no se sabe leer (Exists(...)) no es "de todas": el
     Deploy de Debug le pone la suya (ROJA sin ConfigIlegible en EnsurePlatformOutputEntries, que salia sin
     anadir nada; el arreglo no tenia un check que cayera sin el: revisor de baterias de la 1.27)
  D8 (1.29.3, D36) el E0003 de la conexion que falla: cada error una vez en errors[] y sin BUILD-074 (ROJA: tiene la
     forma de un mensaje de dcc y MensajesSinClasificar lo tomaba por uno cortado, aunque msbuild lo clasifico)

Uso:  python tests/python/test_deploy_config_127.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import re
import sys
import xml.etree.ElementTree as ET
import mcp_cliente as mc
from mcp_cliente import check

exe_src = sys.argv[1] if len(sys.argv) > 1 else None
BASE = mc.carpeta('deploy-config-127')
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=exe_src)
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
PERFIL = 'mcp-c127-%d' % os.getpid()
APPD, HOST = mc.appdata_perfil(BASE, PERFIL, host='192.0.2.1', platform='Linux64')
P1 = os.path.join(JAIL, 'Datos', 'Datos.dproj')
P2 = os.path.join(JAIL, 'Solo', 'Solo.dproj')
P3 = os.path.join(JAIL, 'SinCfg', 'SinCfg.dproj')
env = mc.entorno({'DELPHI_MCP_ROOTS': JAIL, 'APPDATA': APPD, 'DELPHI_MCP_REMOTE_HOSTS': HOST,
                  'DELPHI_MCP_ALLOW_REMOTE_RUN': '1', 'DELPHI_MCP_REMOTE_RUN_PROJECTS': ';'.join((P1, P2, P3))})
srv = mc.Stdio(EXE, env, nombre='deploy-config-127', t=600)


def deploy(proyecto, config):
    t = srv.call('delphi_build', {'project': proyecto, 'platform': 'Linux64', 'config': config,
                                  'target': 'Deploy', 'profile': PERFIL}, t=600)
    return t, mc.como_json(t) or {}


def salidas_del_manifiesto(texto, plataforma):
    """Las DeployFile de clase ProjectOutput del grupo de esa plataforma de un .deployproj, como
    (Condition, Include): la Condition de la entrada, o la de su grupo si no lleva."""
    def nombre(e):
        return e.tag.rsplit('}', 1)[-1]  # sin el espacio de nombres de msbuild
    res = []
    for g in ET.fromstring(texto).iter():
        cg = g.get('Condition') or ''
        if nombre(g) != 'ItemGroup' or "'$(Platform)'=='%s'" % plataforma not in cg:
            continue
        for e in g:
            clase = [(c.text or '').strip() for c in e if nombre(c) == 'DeployClass']
            if nombre(e) == 'DeployFile' and clase == ['ProjectOutput']:
                res.append(((e.get('Condition') or cg).strip(), e.get('Include') or ''))
    return res


try:
    for p in (P1, P2, P3):
        srv.call('delphi_create', {'kind': 'project-console', 'dir': os.path.dirname(p),
                                   'name': os.path.splitext(os.path.basename(p))[0]})
        srv.call('delphi_config', {'command': 'add-platform', 'platform': 'Linux64', 'project': p})
    mc.no_compila(P2)
    mc.no_compila(P3)
    if not mc.paclient_del_ide_sin_destino(P1, 'D8 mide el E0003 del paclient real'):
        mc.no_compila(P1)
    with open(os.path.join(JAIL, 'Datos', 'datos.txt'), 'w', encoding='utf-8') as f:
        f.write('datos\n')

    t = srv.call('delphi_config', {'command': 'add-deployfile', 'platform': 'Linux64', 'path': 'datos.txt',
                                   'project': P1})
    # ", configuration %s only" de su formato, con la configuracion que toma (Debug)
    solo_debug = mc.trozo_de_formato('SN_CONFIG_DEPLOY_ADDED_FMT', 1, 'Debug')
    check('D1 add-deployfile sin config= dice que es solo de esa configuracion',
          mc.abre(t, 'SN_CONFIG_DEPLOY_ADDED_FMT') and solo_debug in t, (solo_debug, t[:400]))

    t, r = deploy(P1, 'Release')
    # y falla en msbuild, no antes: una puerta que lo negara antes no compondria la respuesta del build
    check('D2 fixture: el Deploy llega a msbuild y falla alli', r.get('success') is False and bool(r.get('errors')),
          t[:600])
    nota = r.get('deployNotThisConfig', '')
    check('D2 un Deploy de Release dice que datos.txt solo va en Debug',
          mc.es(nota, 'SN_BUILD_DEPLOY_OTRAS_CONFIGS_FMT') and 'datos.txt (Debug)' in nota and 'config=Release' in nota,
          t[:900])
    check('D2 el binario de Debug no cuenta: va al mismo sitio que el de Release', 'Datos (' not in nota, nota)

    t, r = deploy(P1, 'Debug')
    # un `not in` sobre una negativa que no es JSON ({}) pasaria sin medir nada (revisor del paisaje de la 1.27)
    check('D3 fixture: el Deploy de Debug llega a msbuild', r.get('success') is False and bool(r.get('errors')), t[:600])
    check('D3 un Deploy de Debug no dice nada', 'deployNotThisConfig' not in r, r.get('deployNotThisConfig'))
    # D8 (1.29.3, D36; Hermes con Gemma, 21-nov): el E0003 de la conexion (de CodeGear.Deployment.targets) tiene la
    # forma de un mensaje de dcc ("Error: E0003 ...") pero msbuild SI lo clasifico (esta en errors.log): no es un
    # mensaje cortado de dcc, y no va dos veces
    errs = r.get('errors') or []
    check('D8 fixture: el Deploy falla en la conexion con E0003 de CodeGear.Deployment.targets',
          any('E0003' in e and 'Deployment.targets' in e for e in errs), errs[:4])
    check('D8 cada error del Deploy una sola vez en errors[] (ROJO sin el arreglo: dos copias)',
          len(errs) == len(set(errs)), errs[:6])
    check('D8 sin BUILD-074: no son mensajes de dcc que msbuild no clasifico (ROJO sin el arreglo)',
          'cutMessagesNote' not in r, r.get('cutMessagesNote'))

    t = srv.call('delphi_config', {'command': 'add-deployfile', 'platform': 'Linux64', 'path': 'datos.txt',
                                   'config': 'Release', 'project': P1})
    check('D4 fixture: anadido tambien a Release', 'configuration Release only' in t, t[:300])
    t, r = deploy(P1, 'Release')
    check('D4 fixture: el Deploy de Release llega a msbuild', r.get('success') is False and bool(r.get('errors')), t[:600])
    check('D4 con el fichero en las dos, nada', 'deployNotThisConfig' not in r, r.get('deployNotThisConfig'))

    # D6: sin configuraciones declaradas (como CF1 de test_contratos_1222): el build acepta cualquiera
    with open(P3, encoding='utf-8-sig') as f:
        t3 = f.read()
    with open(P3, 'w', encoding='utf-8-sig', newline='') as f:
        f.write(re.sub(r'(?s)\s*<BuildConfiguration Include=.*?</BuildConfiguration>', '', t3))
    t, r = deploy(P3, 'Debug')
    check('D6 fixture: el Deploy de Debug llega a msbuild', r.get('success') is False and bool(r.get('errors')), t[:600])
    t, r = deploy(P3, 'Prod')
    check('D6 fixture: el Deploy de Prod llega a msbuild', r.get('success') is False and bool(r.get('errors')), t[:600])
    with open(os.path.splitext(P3)[0] + '.deployproj', encoding='utf-8-sig') as f:
        man3 = f.read()
    # por el XML y no por el texto: las dos cadenas sueltas las daba ya la salida de Debug (ProjectOutput)
    # con cualquier 'Prod' en otro sitio. Una DeployFile de clase ProjectOutput del grupo de Linux64 cuya
    # Condition es la de Prod (la suya, o la de su grupo: como las lee EntradasDelManifiesto), y su
    # Include, de la salida de Prod
    salidas3 = salidas_del_manifiesto(man3, 'Linux64')
    check('D6 el manifiesto gana el binario de Prod (una configuracion sin su entrada de salida)',
          any(c in ("'$(Config)'=='Prod'", "'$(Platform)'=='Linux64' And '$(Config)'=='Prod'")
              and 'Prod' in re.split(r'[\\/]', inc) for c, inc in salidas3), (salidas3, man3[-900:]))

    t, r = deploy(P2, 'Debug')
    man = r.get('deployManifest', '')
    check('D5 el manifiesto que se genera en Linux dice lo medido (BUILD-067), no BUILD-005',
          mc.es(man, 'SN_BUILD_MANIFEST_NEW_LINUX') and not mc.es(man, 'SN_BUILD_MANIFEST_NEW'), t[:900])

    MAN2 = os.path.splitext(P2)[0] + '.deployproj'
    with open(MAN2, encoding='utf-8-sig', newline='') as f:
        man2 = f.read()
    SUYA = 'Condition="\'$(Config)\'==\'Debug\'"'
    ilegible = man2.replace(SUYA, 'Condition="Exists(\'x\')"')
    check('D7 fixture: la salida de Debug llevaba su Condition y ahora una que no se sabe leer',
          SUYA in man2 and SUYA not in ilegible and 'ProjectOutput' in man2, man2[-900:])
    with open(MAN2, 'w', encoding='utf-8-sig', newline='') as f:
        f.write(ilegible)
    t, r = deploy(P2, 'Debug')
    check('D7 fixture: el Deploy de Debug llega a msbuild', r.get('success') is False and bool(r.get('errors')), t[:600])
    with open(MAN2, encoding='utf-8-sig', newline='') as f:
        man2b = f.read()
    check('D7 una salida con una Condition que no se sabe leer no tapa la de Debug: el Deploy la anade',
          SUYA in man2b and 'Exists(\'x\')' in man2b, man2b[-1200:])
finally:
    srv.cierra()

mc.recoge_huellas()
mc.borra(BASE)
mc.fin('lo que despliega otra configuracion y el manifiesto de Linux 1.27 (C)')
