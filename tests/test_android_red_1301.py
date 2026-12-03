# -*- coding: utf-8 -*-
"""1.30.1 (K2, informe de fable del 2-dic: "que el servidor lo diga en vez de un volcado de pila de MSBuild/Java"):
BUILD-083. Un Deploy de Android con el proyecto en una unidad de red falla AL AZAR en la cadena de RAD Studio (E2312
NoSuchFileException ...\\assets, MSB4018 CopyFiles / WriteLinesToFileIfChanged; medido: 2 a 6 de cada 9 en el NAS, 0
de 5 en un disco local). La respuesta lo dice cuando TODOS los errores los da un fichero de la instalacion
(<RootDir>\\bin) con uno de esos codigos (CODIGOS_DEL_AZAR_DE_ANDROID_EN_RED), y el proyecto esta en una unidad de
red (EsRutaDeRed).

Solo con DELPHI_MCP_TEST_NETDIR (una carpeta de una unidad de red conectada, como test_letras_red y test_git_jaula);
sin ella, una nota y nada que medir.

  B1 un fallo DE VERDAD de la misma cadena en la red (E0004 File does not exist: un fichero de despliegue que ya no
     esta) no lleva la nota: es el proyecto, no el azar (medido: con la primera forma del reconocedor, que solo
     miraba de donde venian los errores, salia "it is not your project")
  B2 un error del codigo (E2003) en un Deploy en la red tampoco
  B3 6 Deploys de un FMX nuevo en la red: el que falla con los codigos del azar lleva BUILD-083, y el que sale
     no. ROJO contra produccion de antes (sin la nota) si alguno falla; si ningun Deploy de la bateria falla asi,
     se dice que la mitad positiva no se ha medido (es el azar de Embarcadero: no se provoca)
  Cualquier Deploy de la red puede caer en el azar, tambien los de B1 y B2 (medido en la primera pasada: el de B1
  dio MSB4018 WriteLinesToFileIfChanged en vez del E0004, y llevo la nota): se juzga como tal y se repite hasta ver
  el fallo que se mide

Uso:  python tests/test_android_red_1301.py [ruta-a-DelphiLspMcp.exe]
"""
import atexit
import os
import shutil
import mcp_cliente as mc
from mcp_cliente import check

NETDIR = os.environ.get('DELPHI_MCP_TEST_NETDIR', '').strip().rstrip('\\')
if not NETDIR:
    print('NOTA: sin DELPHI_MCP_TEST_NETDIR (una carpeta de una unidad de red conectada) no se mide BUILD-083')
    mc.fin('1.30.1: BUILD-083, el azar de Android en una unidad de red')
    raise SystemExit(0)

BASE = mc.carpeta('android_red_1301')
# una carpeta por pasada: la de la pasada anterior (la roja) puede seguir sin poder borrarse un rato - medido el
# 2-dic: tras un Deploy de Android en el NAS, su Android64\Debug vacia dio "Device or resource busy" sin ningun
# proceso de la cadena vivo en esta maquina
RED = os.path.join(NETDIR, 'android_red_1301_%d' % os.getpid())
os.makedirs(RED)


def limpia():
    mc.borra(BASE)
    shutil.rmtree(RED, ignore_errors=True)
    if os.path.exists(RED):
        print('NOTA: %s no se ha podido borrar entera (la red la retiene): borrala a mano' % RED)


atexit.register(limpia)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'))
S = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': RED}), nombre='android-red-1301', t=900)


def proyecto(nombre):
    d = os.path.join(RED, nombre)
    r = S.call('delphi_create', {'kind': 'project-fmx', 'name': nombre, 'dir': d})
    check('preparacion: el FMX %s en la red' % nombre, not mc.fallo(r), r[:200])
    dproj = os.path.join(d, nombre + '.dproj')
    r = S.call('delphi_config', {'command': 'add-platform', 'project': dproj, 'platform': 'Android64'})
    check('preparacion: Android64 en %s' % nombre, not mc.fallo(r), r[:200])
    return dproj


def deploy(dproj):
    return mc.como_json(S.call('delphi_build', {'project': dproj, 'platform': 'Android64', 'target': 'Deploy'},
                               900)) or {}


def nota(j):
    return mc.es(j.get('networkDriveNote', ''), 'SN_BUILD_ANDROID_RED_FMT')


AZAR = [0]  # los fallos al azar vistos en toda la bateria: cualquier Deploy de la red puede dar uno


def del_azar(j):
    """Si el Deploy fallo con el azar de la cadena (todos sus errores E2312 o MSB4018)."""
    errores = j.get('errors', [])
    return j.get('success') is False and bool(errores) and all('E2312' in e or 'MSB4018' in e for e in errores)


def deploy_hasta(dproj, codigo, etiqueta, vueltas=4):
    """El Deploy hasta que falle con ESE codigo (el fallo de verdad que se mide); uno que cae en el azar de la cadena
    se juzga como tal (lleva BUILD-083: la mitad positiva) y se repite."""
    j = {}
    for _ in range(vueltas):
        j = deploy(dproj)
        if del_azar(j):
            AZAR[0] += 1
            check('%s: un Deploy que cayo en el azar de la cadena (E2312/MSB4018) lleva BUILD-083' % etiqueta,
                  nota(j), str(j)[:600])
            continue
        break
    check('preparacion %s: el Deploy falla con %s' % (etiqueta, codigo),
          j.get('success') is False and any(codigo in e for e in j.get('errors', [])), str(j.get('errors'))[:400])
    return j


try:
    # ------------------------------------------------------------------ B1
    P1 = proyecto('Rb1')
    DATO = os.path.join(os.path.dirname(P1), 'dato.txt')
    with open(DATO, 'w') as f:
        f.write('x')
    r = S.call('delphi_config', {'command': 'add-deployfile', 'project': P1, 'platform': 'Android64', 'path': DATO})
    check('preparacion B1: el fichero de despliegue', not mc.fallo(r), r[:200])
    os.remove(DATO)
    j = deploy_hasta(P1, 'E0004', 'B1')
    check('B1 el fallo de verdad de la cadena en la red (E0004, el fichero que falta) NO lleva BUILD-083: es el '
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
        if del_azar(j):
            AZAR[0] += 1
            check('B3 vuelta %d: el fallo al azar (E2312/MSB4018) lleva BUILD-083. ROJO contra produccion de antes'
                  % (vuelta + 1), nota(j), str(j)[:600])
    azar = AZAR[0]
    if not azar:
        print('NOTA B3: ningun Deploy de la bateria fallo con E2312/MSB4018 (el azar de Embarcadero no se provoca): '
              'la mitad positiva de BUILD-083 no se ha medido en esta pasada')
    else:
        print('B3: %d Deploy(s) cayeron en el azar de la cadena, y cada uno se juzgo' % azar)
finally:
    S.cierra()
mc.fin('1.30.1: BUILD-083, el azar de Android en una unidad de red')
