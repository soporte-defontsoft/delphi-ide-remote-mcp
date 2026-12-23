# -*- coding: utf-8 -*-
"""1.30.1 (K2, informe de fable del 2-dic: "que el servidor lo diga en vez de un volcado de pila de MSBuild/Java"):
BUILD-083. Un Deploy de Android con el proyecto en una unidad de red falla AL AZAR en la cadena de RAD Studio (E2312
NoSuchFileException ...\\assets, MSB4018 CopyFiles / WriteLinesToFileIfChanged; medido: 2 a 6 de cada 9 en el NAS, 0
de 5 en un disco local). La respuesta lo dice cuando TODOS los errores los da un fichero de la instalacion
(<RootDir>\\bin) con uno de esos codigos (CODIGOS_DEL_AZAR_DE_ANDROID_EN_RED), y el proyecto esta en una unidad de
red (EsRutaDeRed).

Solo con DELPHI_MCP_TEST_NETDIR (una carpeta de una unidad de red conectada, como test_letras_red y test_git_jaula);
sin ella, una nota y nada que medir.

  B1 un fallo DE VERDAD de la misma cadena en la red (un fichero de despliegue REQUERIDO que ya no esta: "Required
     local file ... not found. Deployment failed.", de CodeGear.Deployment.targets de la instalacion, sin codigo)
     no lleva la nota: es el proyecto, no el azar (medido: con la primera forma del reconocedor, que solo miraba de
     donde venian los errores, salia "it is not your project"). Hasta la 1.34.0 era un fichero NO requerido y daba
     E0004; hoy la cadena lo da por aviso y lo salta ("Local file ... not found. Skipping deployment.": medido el
     17-dic-2026 en disco local y en el NAS, con los binarios de la 1.30.1, la 1.33.0 y la 1.34.0), y solo falla
     por uno que falta si su entrada lo pide (Required, lo que lleva el binario del propio proyecto)
  B2 un error del codigo (E2003) en un Deploy en la red tampoco
  B3 6 Deploys de un FMX nuevo en la red: el que falla con los codigos del azar lleva BUILD-083, y el que sale
     no. ROJO contra produccion de antes (sin la nota) si alguno falla
  B4 (K2 MEDIDO el 3-dic-2026: lo que parecia azar es CONCURRENCIA - OTRO Deploy de Android a la vez en el mismo
     recurso, 19 de 20 mal; de uno en uno, 0 de 20) dos servidores, un FMX cada uno, tres Deploys a la vez: alguno
     cae en la cadena rota, y cada uno que cae (E0009 Cannot create file, E0018 Unable to delete directory, E2312,
     MSB4018) lleva BUILD-083. ROJO contra la 1.30.1: E0009 y E0018, los que mas salen, no estaban en su lista y
     salian sin la nota. La mitad positiva ya no espera a la suerte: se provoca
  Cualquier Deploy de la red puede caer en el azar, tambien los de B1 y B2 (medido en la primera pasada: el de B1
  dio MSB4018 WriteLinesToFileIfChanged en vez del E0004, y llevo la nota): se juzga como tal y se repite hasta ver
  el fallo que se mide

Uso:  python tests/test_android_red_1301.py [ruta-a-DelphiLspMcp.exe]
"""
import atexit
import os
import re
import shutil
import threading
import mcp_cliente as mc
from mcp_cliente import check

NETDIR = os.environ.get('DELPHI_MCP_TEST_NETDIR', '').strip().rstrip('\\')
if not NETDIR:
    print('NOTA: sin DELPHI_MCP_TEST_NETDIR (una carpeta de una unidad de red conectada) no se mide BUILD-083')
    mc.fin('1.30.1: BUILD-083, el azar de Android en una unidad de red',
           sin_checks='sin DELPHI_MCP_TEST_NETDIR no hay unidad de red en la que medir BUILD-083')
    raise SystemExit(0)

BASE = mc.carpeta('android_red_1301')
# una carpeta por pasada: la de la pasada anterior (la roja) puede seguir sin poder borrarse un rato - medido el
# 2-dic: tras un Deploy de Android en el NAS, su Android64\Debug vacia dio "Device or resource busy" sin ningun
# proceso de la cadena vivo en esta maquina
RED = os.path.join(NETDIR, 'android_red_1301_%d' % os.getpid())
os.makedirs(RED)


RED2 = RED + '_b'  # la del segundo servidor de B4


def limpia():
    mc.borra(BASE)
    for r in (RED, RED2):
        shutil.rmtree(r, ignore_errors=True)
        if os.path.exists(r):
            print('NOTA: %s no se ha podido borrar entera (la red la retiene): borrala a mano' % r)


atexit.register(limpia)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'))
S = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': RED}), nombre='android-red-1301', t=900)


def proyecto(nombre, srv=None, red=None):
    srv = srv or S
    d = os.path.join(red or RED, nombre)
    r = srv.call('delphi_create', {'kind': 'project-fmx', 'name': nombre, 'dir': d})
    check('preparacion: el FMX %s en la red' % nombre, not mc.fallo(r), r[:200])
    dproj = os.path.join(d, nombre + '.dproj')
    r = srv.call('delphi_config', {'command': 'add-platform', 'project': dproj, 'platform': 'Android64'})
    check('preparacion: Android64 en %s' % nombre, not mc.fallo(r), r[:200])
    return dproj


def deploy(dproj, srv=None):
    return mc.como_json((srv or S).call('delphi_build', {'project': dproj, 'platform': 'Android64',
                                                         'target': 'Deploy'}, 900)) or {}


def nota(j):
    return mc.es(j.get('networkDriveNote', ''), 'SN_BUILD_ANDROID_RED_FMT')


AZAR = [0]  # los fallos al azar vistos en toda la bateria: cualquier Deploy de la red puede dar uno


# los codigos de K2, de SU casa (CODIGOS_DEL_AZAR_DE_ANDROID_EN_RED, Lsp.BuildRunner): era una copia a mano
# (cierre de la 1.32.0, K9: test_paisaje vigila que la nota diga los mismos)
_m = re.search(r"CODIGOS_DEL_AZAR_DE_ANDROID_EN_RED\s*:[^=]*=\s*\(([^)]*)\)",
               mc.lee(os.path.join(mc.REPO, 'src', 'Server', 'Lsp.BuildRunner.pas')))
CODIGOS_K2 = tuple(re.findall(r"'([^']+)'", _m.group(1))) if _m else ()


def del_azar(j):
    """Si el Deploy fallo con la cadena rota de K2 (todos sus errores con uno de sus codigos)."""
    errores = j.get('errors', [])
    return j.get('success') is False and bool(errores) and all(any(c in e for c in CODIGOS_K2) for e in errores)


def deploy_hasta(dproj, codigo, etiqueta, vueltas=4):
    """El Deploy hasta que falle con ESE codigo (el fallo de verdad que se mide); uno que cae en el azar de la cadena
    se juzga como tal (lleva BUILD-083: la mitad positiva) y se repite."""
    j = {}
    for _ in range(vueltas):
        j = deploy(dproj)
        if del_azar(j):
            AZAR[0] += 1
            check('%s: un Deploy que cayo en la cadena rota (los codigos de K2) lleva BUILD-083' % etiqueta,
                  nota(j), str(j)[:600])
            continue
        break
    check('preparacion %s: el Deploy falla con %s' % (etiqueta, codigo),
          j.get('success') is False and any(codigo in e for e in j.get('errors', [])),
          # sin errores, la respuesta entera: "[]" no decia que habia vuelto (puerta de la 1.34.0)
          str(j.get('errors') or j)[:600])
    return j


try:
    # ------------------------------------------------------------------ B1
    P1 = proyecto('Rb1')
    DATO = os.path.join(os.path.dirname(P1), 'dato.txt')
    with open(DATO, 'w') as f:
        f.write('x')
    r = S.call('delphi_config', {'command': 'add-deployfile', 'project': P1, 'platform': 'Android64', 'path': DATO})
    check('preparacion B1: el fichero de despliegue', not mc.fallo(r), r[:200])
    # REQUERIDO: la cadena solo falla por un fichero que falta si su entrada lo pide (CodeGear.Deployment.targets:
    # sin Required, un aviso y lo salta). add-deployfile escribe lo que el Deployment Manager del IDE, que no lo
    # pide: se le pone en el .deployproj, lo que msbuild despliega
    DEPLOYPROJ = os.path.splitext(P1)[0] + '.deployproj'
    with open(DEPLOYPROJ, 'rb') as f:
        dp = f.read()
    entrada = re.search(rb'<DeployFile Include="dato\.txt"[^>]*>', dp)
    check('preparacion B1: la entrada del fichero en el .deployproj', entrada is not None, dp[-600:])
    if entrada is not None:  # sin ella, el Deploy de abajo no falla por el fichero y su check lo dice
        salto = b'\r\n' if b'\r\n' in dp else b'\n'
        with open(DEPLOYPROJ, 'wb') as f:
            f.write(dp[:entrada.end()] + salto + b'            <Required>True</Required>' + dp[entrada.end():])
    os.remove(DATO)
    j = deploy_hasta(P1, 'Required local file', 'B1')
    check('B1 ...el fallo lo da la cadena: un fichero de la instalacion (CodeGear.Deployment.targets), no el proyecto',
          any('CodeGear.Deployment.targets' in e for e in j.get('errors', [])), j.get('errors'))
    check('B1 el fallo de verdad de la cadena en la red (el fichero requerido que falta) NO lleva BUILD-083: es el '
          'proyecto, no el azar', not nota(j), j.get('networkDriveNote'))

    # ------------------------------------------------------------------ B2
    P2 = proyecto('Rb2')
    DPR = os.path.splitext(P2)[0] + '.dpr'
    with open(DPR, 'rb') as f:
        fuente = f.read()
    with open(DPR, 'wb') as f:
        f.write(fuente.replace(b'begin', b'begin\r\n  NoExisteEnNingunSitio;', 1))
    j = deploy_hasta(P2, 'E2003', 'B2')
    check('B2 ...un error del codigo en un Deploy en la red tampoco', not nota(j), j.get('networkDriveNote'))

    # ------------------------------------------------------------------ B3
    P3 = proyecto('Rb3')
    for vuelta in range(6):
        j = deploy(P3)
        if j.get('success') is True:
            check('B3 vuelta %d: sale, y sin BUILD-083' % (vuelta + 1), not nota(j), j.get('networkDriveNote'))
            continue
        errores = j.get('errors', [])
        print('  B3 vuelta %d fallo: %s' % (vuelta + 1, ' | '.join(e[-160:] for e in errores[:2])))
        if not del_azar(j):
            check('B3 vuelta %d: sale, o cae en la cadena; no con otra cosa' % (vuelta + 1), False, str(j)[:600])
        if del_azar(j):
            AZAR[0] += 1
            check('B3 vuelta %d: el fallo de la cadena (los codigos de K2) lleva BUILD-083. ROJO contra produccion de antes'
                  % (vuelta + 1), nota(j), str(j)[:600])
    print('B3: %d Deploy(s) cayeron en la cadena rota, y cada uno se juzgo' % AZAR[0])

    # ------------------------------------------------------------------ B4
    # K2 MEDIDO: OTRO Deploy de Android a la vez en el mismo recurso rompe la cadena. Dos servidores, tres Deploys a
    # la vez cada uno: se provoca (medido 19 de 20, y 6/6 + 5/6 en la sonda de recuperacion)
    os.makedirs(RED2)
    S2 = mc.Stdio(mc.copia_exe(os.path.join(BASE, 'srv2')), mc.entorno({'DELPHI_MCP_ROOTS': RED2}),
                  nombre='android-red-1301-b', t=900)
    try:
        P4 = proyecto('Rb4')
        P4b = proyecto('Rb4b', S2, RED2)
        # el primero de cada uno, solo (compila: asi los de la carrera son los del paquete)
        deploy(P4)
        deploy(P4b, S2)
        res = []

        def serie(srv, dproj):
            for _ in range(3):
                res.append(deploy(dproj, srv))

        hilos = [threading.Thread(target=serie, args=(S, P4)), threading.Thread(target=serie, args=(S2, P4b))]
        for h in hilos:
            h.start()
        for h in hilos:
            h.join()
        rotos = [j for j in res if del_azar(j)]
        otros = [j for j in res if j.get('success') is False and not del_azar(j)]
        print('B4: %d de %d Deploys a la vez cayeron en la cadena rota; %d fallaron con otra cosa'
              % (len(rotos), len(res), len(otros)))
        check('B4 ninguno falla con otra cosa ni se queda sin respuesta', not otros and all('success' in j for j in res),
              [str(j)[:200] for j in otros] or res)
        check('B4 dos Deploys de Android a la vez en el mismo recurso rompen la cadena: alguno cae (medido 19 de 20)',
              bool(rotos), [j.get('errors', [])[:1] for j in res])
        check('B4 ...y CADA uno que cae (E0009/E0018/E2312/MSB4018) lleva BUILD-083. ROJO contra la 1.30.1 (E0009 y '
              'E0018 salian sin nota)', rotos and all(nota(j) for j in rotos),
              [str(j.get('errors', [])[:1])[:200] for j in rotos if not nota(j)])
        # el trozo fijo de la nota tras la carpeta: la causa medida (otro Deploy a la vez) y cuanto esperar
        cuerpo = mc.trozo_de_formato('SN_BUILD_ANDROID_RED_FMT', 1)
        check('B4 ...y la nota dice la causa medida (otro Deploy de Android a la vez) y cuanto esperar',
              'ANOTHER Android Deploy' in cuerpo and '50 to 80 seconds' in cuerpo
              and all(cuerpo in j.get('networkDriveNote', '') for j in rotos),
              [j.get('networkDriveNote', '')[:200] for j in rotos[:1]])
    finally:
        S2.cierra()
finally:
    S.cierra()
mc.fin('1.30.1: BUILD-083, el azar de Android en una unidad de red')
