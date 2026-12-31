# -*- coding: utf-8 -*-
r"""1.41 (V34): delphi_config add-jar y remove-jar, un .jar propio en un proyecto de Android.

Lo pidio un informe de campo: en el IDE es Target Platforms > Android > Libraries > Add, un JavaReference del .dproj, y
ninguna orden lo escribia. La forma, la de cuatro ejemplos de Embarcadero (31-dic-2026).

  J1 add-jar: CFG-181, y el JavaReference detras de las unidades, con su Disabled vacio, y nada mas en el .dproj
  J2 otra vez, y con la ruta escrita de otra manera: CFG-182, y el .dproj igual
  J3 un Deploy de Android64: la clase del .jar, en un classes.dex del .apk
  J4 uno que el IDE tiene desmarcado (Disabled a True): add-jar lo marca
  J5 remove-jar: CFG-183, y el .dproj byte a byte como antes; el .jar sigue; y otra vez, CFG-184 (none)
  J6 negativas, sin tocar nada: sin una plataforma Android, lo que no es un .jar, uno que no esta, sin path
  J7 un .jar de fuera de las raices: ni se anade (GUARD-002) ni, escrito a mano en el .dproj, se compila (BUILD-050)

Uso:  python tests/python/test_add_jar_141.py [exe]
"""
import base64
import os
import zipfile
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('add_jar_141')
JAIL = os.path.join(BASE, 'jail')
APP = os.path.join(JAIL, 'App')
FUERA = os.path.join(BASE, 'fuera')
for c in (os.path.join(APP, 'libs'), FUERA):
    os.makedirs(c)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'))
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='add-jar-141', t=900)
# com.ejemplo.hola.Saludo, compilada con javac --release 8 -g:none: aqui no hace falta un JDK para tenerla
CLASE = base64.b64decode(
    'yv66vgAAADQADgoAAgADBwAEDAAFAAYBABBqYXZhL2xhbmcvT2JqZWN0AQAGPGluaXQ+AQADKClWCAAIAQASaG9sYSBkZSBsYSBiYXRlcmlhBw'
    'AKAQAXY29tL2VqZW1wbG8vaG9sYS9TYWx1ZG8BAARDb2RlAQAEaG9sYQEAFCgpTGphdmEvbGFuZy9TdHJpbmc7ACEACQACAAAAAAACAAEABQAG'
    'AAEACwAAABEAAQABAAAABSq3AAGxAAAAAAAJAAwADQABAAsAAAAPAAEAAAAAAAMSB7AAAAAAAAA=')
SUYO = '        <JavaReference Include="libs\\saludo.jar">\r\n            <Disabled/>\r\n        </JavaReference>\r\n'


def jar(ruta):
    with zipfile.ZipFile(ruta, 'w') as z:
        z.writestr('com/ejemplo/hola/Saludo.class', CLASE)
    return ruta


def cfg(command, **k):
    return s.call('delphi_config', dict(k, command=command, project=PROY))


def crudo():
    return open(PROY, 'rb').read().decode('utf-8-sig')


def deploy():
    return s.call('delphi_build', {'project': PROY, 'platform': 'Android64', 'target': 'Deploy'}, 900)


try:
    r = s.call('delphi_create', {'kind': 'project-fmx', 'name': 'App', 'dir': APP})
    PROY = os.path.join(APP, 'App.dproj')
    check('fixture: el proyecto nace', not mc.fallo(r) and os.path.isfile(PROY), r[:300])
    SUJAR = jar(os.path.join(APP, 'libs', 'saludo.jar'))

    # J6, lo de sin Android
    antes = crudo()
    r = cfg('add-jar', path='libs\\saludo.jar')
    check('J6 sin una plataforma Android: CFG-187, y el .dproj igual', mc.abre(r, 'SR_JAR_SIN_ANDROID_FMT') and crudo() == antes, r[:300])
    r = cfg('add-platform', platform='Android64')
    check('fixture: Android64', not mc.fallo(r), r[:300])
    antes = crudo()

    r = cfg('add-jar', path='libs\\saludo.jar')
    t = crudo()
    check('J1 add-jar: CFG-181, y el JavaReference del IDE detras de las unidades, y nada mas',
          mc.abre(r, 'SN_JAR_ADDED_FMT') and '        </DCCReference>\r\n' + SUYO in t and t.replace(SUYO, '', 1) == antes,
          (r[:300], t[t.find('<DCCReference') - 50:][:600]))
    r = [cfg('add-jar', path='libs\\saludo.jar'), cfg('add-jar', path='.\\libs/SALUDO.jar'), cfg('add-jar', path=SUJAR)]
    check('J2 otra vez, y con la ruta escrita de otra manera: CFG-182, y el .dproj igual',
          all(mc.abre(x, 'SN_JAR_PRESENT_FMT') for x in r) and crudo() == t, [x[:200] for x in r])
    otro = os.path.join(APP, 'UMain.pas')
    r = [cfg('add-jar', path=otro), cfg('add-jar', path='libs\\no.jar'), cfg('add-jar'), cfg('remove-jar')]
    check('J6 lo que no es un .jar (CFG-185), uno que no esta (CFG-186) y sin path (CFG-188), y el .dproj igual',
          mc.abre(r[0], 'SR_JAR_NO_ES_JAR_FMT') and mc.abre(r[1], 'SR_JAR_MISSING_FMT') and
          mc.abre(r[2], 'SR_JAR_NEED_PATH') and mc.abre(r[3], 'SR_JAR_NEED_PATH') and crudo() == t, [x[:200] for x in r])

    r = deploy()
    apk = os.path.join(APP, 'Android64', 'Debug', 'App', 'bin', 'App.apk')
    dentro = []
    if os.path.isfile(apk):
        with zipfile.ZipFile(apk) as z:
            dentro = [n for n in z.namelist() if n.endswith('.dex') and b'Lcom/ejemplo/hola/Saludo;' in z.read(n)]
    check('J3 un Deploy de Android64: la clase del .jar, en un classes.dex del .apk',
          (mc.como_json(r) or {}).get('success') is True and len(dentro) == 1, (dentro, r[:500]))

    sin = t.replace(SUYO, SUYO.replace('<Disabled/>', '<Disabled>True</Disabled>'), 1)
    open(PROY, 'wb').write(sin.encode('utf-8-sig'))
    r = cfg('add-jar', path='libs\\saludo.jar')
    check('J4 uno desmarcado en el IDE: add-jar lo marca', sin != t and mc.abre(r, 'SN_JAR_ADDED_FMT') and crudo() == t, r[:300])

    r = cfg('remove-jar', path='libs\\saludo.jar')
    check('J5 remove-jar: CFG-183, el .dproj como antes y el .jar en su sitio',
          mc.abre(r, 'SN_JAR_REMOVED_FMT') and crudo() == antes and os.path.isfile(SUJAR), r[:300])
    r = cfg('remove-jar', path='libs\\saludo.jar')
    check('J5 ...y otra vez: CFG-184, y que no tiene ninguno',
          mc.abre(r, 'SR_JAR_NO_ESTA_FMT') and mc.trozo_de_formato('SF_NINGUNO', 0) in r and crudo() == antes, r[:300])

    ajeno = jar(os.path.join(FUERA, 'ajeno.jar'))
    r = cfg('add-jar', path=ajeno)
    check('J7 uno de fuera de las raices: GUARD-002, y el .dproj igual', mc.abre(r, 'SR_JAIL_FMT') and crudo() == antes,
          r[:300])
    open(PROY, 'wb').write(t.replace('libs\\saludo.jar', ajeno, 1).encode('utf-8-sig'))
    r = deploy()
    check('J7 ...y escrito a mano en el .dproj, no se compila: BUILD-050', mc.es(r, 'SR_BUILD_LECTURA_FUERA_FMT') and
          'JavaReference' in r, r[:400])
finally:
    s.cierra()
mc.fin('add-jar 1.41')
