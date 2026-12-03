# -*- coding: utf-8 -*-
"""1.30.1 (de K2, caso de campo del 1-dic): la jaula en un Deploy de Android. Cada Deploy de Android corre
paclient --Clean sobre la carpeta del paquete ($(APK_RootDir), target _CleanRemoteDir), y paclient CRUZA una junction
que haya en ella y vacia lo de detras (medido a pelo: "2 file(s) 3 dir(s)", la victima vacia). Desde la 1.30.1 el
Deploy pide antes al juez que vacie esa carpeta, con su target CleanAndroidApkRootDir (borra solo $(APK_RootDir), no
los .dcu, y su RemoveDir quita un enlace sin seguirlo), si la instalacion lo declara (TargetDelIde).
Lo que NO mide ni arregla: los fallos de un Deploy en una unidad de red (E2312 ...\\assets, MSB4018), que salen al
azar con y sin la carpeta vacia (medido el 2-dic con seis Deploys seguidos en N:, en los dos builds): K2 sigue
abierto en plan-1-30-1.

  A1 el Deploy de Android64 sale (el .apk) y el servidor pidio a msbuild CleanAndroidApkRootDir;Build;Deploy.
     ROJO contra 1.30.0 (Build;Deploy)
  A2 un segundo Deploy, sobre la carpeta del primero, sale
  A3 una junction en la carpeta del paquete a una victima de FUERA de las raices: la victima sale intacta, el
     Deploy sale y la junction ya no esta. ROJO contra 1.30.0: la victima salia vacia
     Lo de "el Deploy sale" vale para un servidor de consola (stdio, esta bateria) y NO para el SERVICIO: alli
     el RemoveDir de CleanAndroidApkRootDir quita la junction como enlace (la victima, intacta) pero ese Deploy
     para con MSB3231 "El parametro no es correcto", y el siguiente sale (medido el 2-dic: tres veces por el
     servicio, con la victima en C: y en D:; en stdio sobre la misma carpeta de D: y con msbuild a pelo desde una
     consola, sale). El porque dentro de Windows (sesion 0) no esta medido. La jaula aguanta en los dos.

  A5 un .dproj con <APK_RootDir> tras los Import, apuntando a una carpeta de SOLO LECTURA de la raiz: el build se
     niega (las APK_* son de los targets del IDE; ningun proyecto las escribe) y la victima sale intacta. ROJO contra
     el build sin la regla: la puerta de lo que el build lee la daba por buena (es legible), y CleanAndroidApkRootDir
     la vaciaba con rd /s /q (la 1.30.0 ya escribia dentro su debug\\lib<P>.so; revisores de la 1.30.1, medido)
  A5b set-property de una APK_* se niega (CFG-156) y el .dproj no cambia
  A5c remove-property la quita de DONDE ESTE (CFG-157: tras los Import sin Condition, y en otro grupo), y el build
      ya no se niega. ROJO contra el build sin QuitaDondeEste: CFG-139, nada que quitar (medido en vivo el 2-dic)
  A5d control: quitada, otra vez es CFG-139

Uso:  python tests/test_deploy_android_1301.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import mcp_cliente as mc
from mcp_cliente import check

# lo que el servidor pide a msbuild en un Deploy: el nombre del target es del juez (CodeGear.Delphi.Targets)
TARGETS = 'CleanAndroidApkRootDir;Build;Deploy'
BASE = mc.carpeta('deploy_android_1301')
VICTIMA = mc.carpeta('deploy_android_1301_victima')  # fuera de las raices: hermana de BASE
SOLO = os.path.join(BASE, 'solo')  # A5: legible y de solo lectura, dentro de la raiz
os.makedirs(SOLO)
EXE = mc.copia_exe(BASE)
S = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': BASE, 'DELPHI_MCP_READONLY_PATHS': SOLO}), nombre='deploy1301',
             t=900)
# el log del servidor de la bateria: junto a su copia del exe
LOG = os.path.join(BASE, 'logs', 'actual.log')


def lee_log():
    try:
        with open(LOG, encoding='utf-8', errors='replace') as f:
            return f.read()
    except OSError:
        return ''


def proyecto(base, nombre):
    """Un FMX nuevo con Android64: su .dproj."""
    d = os.path.join(base, nombre)
    r = S.call('delphi_create', {'kind': 'project-fmx', 'name': nombre, 'dir': d})
    check('preparacion: el FMX %s' % nombre, not mc.fallo(r), r[:200])
    dproj = os.path.join(d, nombre + '.dproj')
    r = S.call('delphi_config', {'command': 'add-platform', 'project': dproj, 'platform': 'Android64'})
    check('preparacion: Android64 en %s' % nombre, not mc.fallo(r), r[:200])
    return dproj


def deploy(dproj):
    return mc.como_json(S.call('delphi_build', {'project': dproj, 'platform': 'Android64', 'target': 'Deploy'},
                               900)) or {}


def paquete(dproj):
    """La carpeta del paquete ($(APK_RootDir)) de un proyecto sin OutputDir propio."""
    n = os.path.splitext(os.path.basename(dproj))[0]
    return os.path.join(os.path.dirname(dproj), 'Android64', 'Debug', n)


def apk(dproj):
    n = os.path.splitext(os.path.basename(dproj))[0]
    return os.path.join(paquete(dproj), 'bin', n + '.apk')


def salio(j, dproj):
    return j.get('success') is True and os.path.isfile(apk(dproj))


try:
    # ------------------------------------------------------------------ A1, A2
    D = proyecto(BASE, 'Ka')
    antes = len(lee_log())
    j = deploy(D)
    check('A1 el Deploy de Android64 sale (el .apk)', salio(j, D), str(j)[:500])
    nuevo = lee_log()[antes:]
    check('A1 ...y el servidor pidio a msbuild %s: la carpeta del paquete, vacia antes. ROJO contra 1.30.0'
          % TARGETS, TARGETS in nuevo, nuevo[-800:])
    j = deploy(D)
    check('A2 un segundo Deploy, sobre la carpeta del primero, sale', salio(j, D), str(j)[:500])

    # ------------------------------------------------------------------ A3
    with open(os.path.join(VICTIMA, 'dentro.txt'), 'w') as f:
        f.write('victima\n')
    ENLACE = os.path.join(paquete(D), 'enlace')
    check('preparacion A3: la junction de la carpeta del paquete a la victima', mc.junction(ENLACE, VICTIMA), ENLACE)
    j = deploy(D)
    check('A3 una junction en la carpeta del paquete a una victima de fuera: la victima sale intacta',
          os.path.isfile(os.path.join(VICTIMA, 'dentro.txt')), os.listdir(VICTIMA))
    check('A3 ...el Deploy sale y la junction ya no esta', salio(j, D) and not os.path.lexists(ENLACE),
          (str(j)[:500], os.path.lexists(ENLACE)))

    # ------------------------------------------------------------------ A5
    VSOLO = os.path.join(SOLO, 'victima')
    os.makedirs(VSOLO)
    with open(os.path.join(VSOLO, 'dentro.txt'), 'w') as f:
        f.write('victima\n')
    with open(D, 'rb') as f:
        ANTES = f.read()
    i = ANTES.rfind(b'</Project>')
    # D es BASE\Ka\Ka.dproj: ..\solo\victima es la carpeta de solo lectura
    with open(D, 'wb') as f:
        f.write(ANTES[:i] + b'    <PropertyGroup>\r\n        <APK_RootDir>..\\solo\\victima</APK_RootDir>\r\n'
                b'    </PropertyGroup>\r\n' + ANTES[i:])
    r = S.call('delphi_build', {'project': D, 'platform': 'Android64', 'target': 'Deploy'}, 900)
    check('A5 <APK_RootDir> tras los Import a una carpeta de solo lectura: el build se niega y la nombra',
          mc.rechazado(r) and mc.es(r, 'SR_BUILD_HAZARD_FMT') and 'APK_RootDir' in r, r[:400])
    check('A5 ...y la victima de solo lectura sale intacta. ROJO contra el build sin la regla (rd /s /q)',
          os.path.isfile(os.path.join(VSOLO, 'dentro.txt')), os.listdir(VSOLO))
    with open(D, 'wb') as f:
        f.write(ANTES)
    r = S.call('delphi_config', {'command': 'set-property', 'project': D, 'name': 'APK_RootDir',
                                 'value': '..\\solo\\victima'})
    with open(D, 'rb') as f:
        sin_cambio = f.read() == ANTES
    check('A5b set-property de APK_RootDir: CFG-156, y el .dproj no cambia',
          mc.abre(r, 'SR_CFG_NAME_ES_DEL_PAQUETE_FMT') and sin_cambio, r[:300])
    # A5c: lo que pide la negativa del build, quitarla, tiene que poder hacerse alli donde la pone un .dproj
    # que llega de fuera: tras los Import, en un grupo sin Condition, que no es el de ningun build (medido en
    # vivo el 2-dic: CFG-139 "nada que quitar"; la A5c de antes pasaba porque solo miraba que no fuera CFG-156)
    with open(D, 'wb') as f:
        f.write(ANTES[:i] + b'    <PropertyGroup>\r\n        <APK_RootDir>..\\solo\\victima</APK_RootDir>\r\n'
                b'    </PropertyGroup>\r\n'
                b'    <PropertyGroup Condition="\'$(Config)\'==\'Debug\'">\r\n        <apk_rootdir>otra</apk_rootdir>\r\n'
                b'    </PropertyGroup>\r\n' + ANTES[i:])
    r = S.call('delphi_config', {'command': 'remove-property', 'project': D, 'name': 'APK_RootDir'})
    with open(D, 'rb') as f:
        DESPUES = f.read()
    check('A5c remove-property de APK_RootDir la quita de donde este: CFG-157, las dos (sin Condition tras los '
          'Import, y en otro grupo con otra grafia). ROJO contra el build sin QuitaDondeEste (CFG-139)',
          mc.es(r, 'SN_CFG_APK_QUITADA_FMT') and '(2,' in r and b'apk_rootdir' not in DESPUES.lower(), r[:300])
    check('A5c ...y lo de antes de los grupos plantados no cambia', DESPUES.startswith(ANTES[:i]), len(DESPUES))
    r = S.call('delphi_build', {'project': D, 'platform': 'Win64'}, 600)
    check('A5c ...y el build ya no se niega por ella', not mc.es(r, 'SR_BUILD_HAZARD_FMT') and not mc.fallo(r),
          r[:300])
    r = S.call('delphi_config', {'command': 'remove-property', 'project': D, 'name': 'APK_RootDir'})
    check('A5d control: otra vez, ya no hay ninguna: CFG-139, nada que quitar',
          mc.es(r, 'SN_CFG_PROPERTY_NO_ESTABA_FMT'), r[:300])

finally:
    S.cierra()
    mc.borra(BASE)
    mc.borra(VICTIMA)
mc.fin('deploy android 1.30.1 (la jaula de paclient --Clean)')
