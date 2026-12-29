"""E2E battery for the remote-deploy half: delphi_build target=Deploy and
the delphi_adb tool (v0.34).

Covers: the gate's vetting of profile/deviceid/address/device (one identifier
rule, both access levels), target=Deploy in the whitelist, the minimal
.deployproj + .dproj import generation for PAServer platforms (and that a
second run never duplicates the import), the Android deploy generation
(full apk staging map, AndroidManifest.template.xml seed, VerInfo fallback
in the .dproj), delphi_adb's read commands answering, its functional
refusals (no address / no apk / bad lines), and the read-only split
(discover/devices/logcat read, connect/disconnect/install write).

The apk itself (signing needs a healthy debug keystore) and the install on
a live device are field-validated, not battery-validated.

The happy deploy path (live PAServer / live device) is exercised in the
field, like the paserver battery does.

Usage:  python tests/python/test_deploy_adb.py [path-to-DelphiLspMcp.exe]
Exit code 0 = all green. Scaffolds into %TEMP%\\delphi-mcp-tests\\deploy-adb.
"""
import glob, json, os, re
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('deploy-adb')
# su PROPIA copia del servidor (antes corria el compilado en su sitio, con
# los logs y temporales de la carpeta de la build)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'))
# perfil FALSO 'mcp-e2e-noprof' (Linux64) en un APPDATA de prueba, host 127.0.0.1
# permitido: la puerta ProfileHostDenido (fail-closed 1.15.1) lo deja pasar, y el
# deploy llega a generar el manifiesto y falla DESPUES en el PAClient (host
# caido), que es lo que la bateria mide. No se despliega a ninguna maquina real.
_ADB_AD, _ADB_HOST = mc.appdata_perfil(BASE, 'mcp-e2e-noprof', '127.0.0.1', 'Linux64')


def Server(extra_args=(), env=None):
    e = {'DELPHI_MCP_ROOTS': BASE, 'APPDATA': _ADB_AD,
         'DELPHI_MCP_REMOTE_HOSTS': _ADB_HOST,  # 1.15.1: perfil FALSO + su host permitido
         # desde la 1.22.2 el deploy por perfil pasa por RemoteRunProjects (RUN-007/RUN-009), y por la RUTA del
         # .dproj (RUN-022): los dos proyectos que esta bateria despliega a Linux64. Sin ella, cuatro checks del
         # deploy salian con RUN-009 desde c871556
         'DELPHI_MCP_REMOTE_RUN_PROJECTS': ';'.join(os.path.join(BASE, n, n + '.dproj')
                                                    for n in ('DeployCli', 'DeployProd', 'DeploySal', 'DeploySinCfg'))}
    e.update(env or {})
    return mc.Stdio(EXE, mc.entorno(e), nombre='deploy-adb-battery', args=extra_args)


def paso_por_adb(out):
    """La orden LLEGO a adb: su 'device not found' vuelve diagnosticado por
    el servidor (SIN CONEXION). Un rechazo, un timeout o un error MCP no lo
    traen - 'que no diga RECHAZADO' lo cumplian tambien esos."""
    return mc.abre(out, 'SR_ADB_GONE_FMT')


def lista_devices(out):
    """La respuesta de devices: un JSON con su lista (vacia aqui)."""
    return isinstance(mc.como_json(out).get('devices'), list)


srv = Server(env={'DELPHI_MCP_ADB_DEVICES': 'ZZZ-NO-EXISTE;127.0.0.1'})

# ====================== delphi_adb: read commands ======================
out = srv.call('delphi_adb', {"command": "devices"}, t=60)
try:
    d = json.loads(out)
    check('adb devices: JSON con lista', isinstance(d.get('devices'), list), out[:200])
    check('adb devices: note guia connect y el deploy por build',
          'connect' in d.get('note', '') and 'delphi_build' in d.get('note', ''),
          out[:300])
    # P7 de la 1.29.1: las columnas de adb van separadas por un tabulador, que salia como \t en el texto
    if d.get('devices'):
        check('adb devices: ninguna linea lleva el tabulador de adb (columnas con dos blancos)',
              not any('\t' in x for x in d['devices']), d['devices'][:3])
    else:
        print('NOTA: adb devices sin dispositivos: lo del tabulador no se mide aqui')
except Exception:
    check('adb devices: parsea', False, out[:250])

out = srv.call('delphi_adb', {"command": "discover"}, t=60)
try:
    d = json.loads(out)
    check('adb discover: JSON con lista discovered',
          isinstance(d.get('discovered'), list), out[:200])
    check('adb discover: note explica el flujo connect / ip:port del developer',
          'connect' in d.get('note', ''), out[:300])
    if d.get('discovered'):
        check('adb discover: ninguna linea lleva el tabulador de adb (columnas con dos blancos)',
              not any('\t' in x for x in d['discovered']), d['discovered'][:3])
    else:
        print('NOTA: adb discover sin anuncios: lo del tabulador no se mide aqui')
except Exception:
    check('adb discover: parsea', False, out[:250])

# logcat answers (with no device attached adb's own error text comes back;
# either way it must NOT be a refusal nor a protocol error)
out = srv.call('delphi_adb', {"command": "logcat", "lines": "50",
                              "device": "ZZZ-NO-EXISTE"}, t=90)
check('adb logcat: responde sin rechazo', paso_por_adb(out), out[:200])

# ====================== delphi_adb: dispatcher + functional refusals ======
out = srv.call('delphi_adb', {"command": "nonsense"})
check('adb command invalido: lista los diez comandos',
      mc.es(out, 'SR_ADB_CMD') and 'discover' in out and 'run' in out
      and 'screenshot' in out and 'tap' in out and 'key' in out, out[:250])

out = srv.call('delphi_adb', {"command": "run", "device": "ZZZ-NO-EXISTE"})
check('adb run sin app: rechazo con el nombre de paquete como camino',
      mc.rechazado(out) and mc.es(out, 'SR_ADB_NEED_APP') and '"app"' in out, out[:250])

out = srv.call('delphi_adb', {"command": "screenshot", "device": "ZZZ-NO-EXISTE"})
# v1.0.14: "out" es opcional en toda la familia de capturas (CaptureTarget);
# sin el, la captura la guarda el servidor y la devuelve. Lo que falle aqui
# sera el dispositivo, que no existe - nunca la falta de "out".
check('adb screenshot sin out: ya no se rechaza por faltar "out"',
      not (mc.rechazado(out) and '"out"' in out) and paso_por_adb(out), out[:250])
out = srv.call('delphi_adb', {"command": "screenshot", "device": "ZZZ-NO-EXISTE",
                              "out": os.path.join(BASE, 'captura.txt')})
check('adb screenshot out sin .png: rechazado',
      mc.rechazado(out) and mc.es(out, 'SR_CAPTURE_EXT_FMT') and '.png' in out,
      out[:200])
out = srv.call('delphi_adb', {"command": "tap", "device": "ZZZ-NO-EXISTE"})
check('adb tap sin x/y: rechazo que guia al screenshot',
      mc.rechazado(out) and mc.es(out, 'SR_ADB_NEED_XY') and 'screenshot' in out, out[:250])
out = srv.call('delphi_adb', {"command": "key", "key": "poweroff",
                              "device": "ZZZ-NO-EXISTE"})
check('adb key fuera de whitelist: rechazada con el vocabulario',
      mc.rechazado(out) and mc.es(out, 'SR_ADB_KEY_FMT') and 'back' in out and 'appswitch' in out, out[:250])

out = srv.call('delphi_adb', {"command": "connect"})
check('adb connect sin address: rechazo con formato ip:puerto',
      mc.rechazado(out) and mc.es(out, 'SR_ADB_NEED_ADDRESS') and 'address' in out, out[:250])

# V63 de la 1.23: adb connect sale con 0 aunque no conecte (medido con adb 37.0.0: "cannot connect to
# 127.0.0.1:1: ... (10061)" y exit 0), y el servidor lo devolvia como EXITO. 127.0.0.1 esta en la lista
# de esta bateria y en su puerto 1 no escucha nadie
out = srv.call('delphi_adb', {"command": "connect", "address": "127.0.0.1:1"}, t=60)
check('adb connect que no conecta: ADB-030 con lo que dijo adb y el emparejamiento de Android 11+ '
      '(ROJO contra r1222bt: salia como exito)',
      mc.abre(out, 'SR_ADB_CONNECT_FALLO_FMT') and '127.0.0.1:1' in out and 'cannot connect' in out
      and 'adb pair' in out, out[:300])

out = srv.call('delphi_adb', {"command": "install", "device": "ZZZ-NO-EXISTE"})
check('adb install sin apk: rechazo con camino (delphi_build)',
      mc.rechazado(out) and mc.es(out, 'SR_ADB_NEED_APK') and 'apk' in out and 'delphi_build' in out, out[:250])

out = srv.call('delphi_adb', {"command": "install", "device": "ZZZ-NO-EXISTE",
                              "apk": os.path.join(BASE, 'no-such.apk')})
check('adb install apk inexistente: error honesto',
      mc.es(out, 'SR_ADB_NO_EXISTE_APK_FMT'), out[:250])

# a lost/absent device must SAY so with the recovery path, never look like
# an empty log (field: the EDA51's wifi adb drops itself after idle)
out = srv.call('delphi_adb', {"command": "logcat", "device": "ZZZ-NO-EXISTE",
                              "lines": "5"}, t=60)
check('adb dispositivo perdido: aviso SIN CONEXION con camino de reconexion',
      mc.abre(out, 'SR_ADB_GONE_FMT') and 'connect' in out and 'discover' in out,
      out[:300])

# clients that type every param send lines=0 for "unset" (hermes' client,
# measured): 0 must mean the default, never a rejection
out = srv.call('delphi_adb', {"command": "logcat", "lines": "0",
                              "device": "ZZZ-NO-EXISTE"}, t=60)
check('adb logcat lines=0: tratado como default (no rechazo de rango)',
      not mc.es(out, 'SR_ADB_LINES_FMT') and mc.abre(out, 'SR_ADB_GONE_FMT'), out[:250])
out = srv.call('delphi_adb', {"command": "logcat", "lines": "99999",
                              "device": "ZZZ-NO-EXISTE"})
check('adb logcat lines=99999: rechazado',
      mc.rechazado(out) and mc.es(out, 'SR_ADB_LINES_FMT'), out[:200])

# logcat out= dumps to a file the agent reads in ranges (field lesson: an
# inline dump of thousands of lines drowned a 200k-context client)
out = srv.call('delphi_adb', {"command": "logcat", "device": "ZZZ-NO-EXISTE",
                              "out": os.path.join(BASE, 'volcado.md')})
check('adb logcat out sin .txt/.log: rechazado', mc.rechazado(out) and mc.es(out, 'SR_ADB_OUT_LOG')
      and '.txt' in out, out[:200])
# lo que EL escritor del out= (ColocaContenido) negaria al colocar se dice a
# la ENTRADA, antes de adb - no tras un logcat de hasta 55 s: una CARPETA con
# nombre de fichero, el atributo de solo lectura y una ruta que con el
# temporal de la sustitucion no cabe (revisor de P4, 9-oct-2026). El
# dispositivo no existe: lo que pase la entrada contesta "no esta"
CARP = os.path.join(BASE, 'carpeta.txt')
os.makedirs(CARP, exist_ok=True)
out = srv.call('delphi_adb', {"command": "logcat", "device": "ZZZ-NO-EXISTE", "out": CARP})
check('adb logcat out= que es una CARPETA: rechazado a la entrada (LSP-x is a folder)',
      mc.rechazado(out) and mc.es(out, 'SR_LSP_IS_FOLDER_FMT'), out[:200])
RO = os.path.join(BASE, 'ro.txt')
open(RO, 'w').write('notas\n')
with mc.solo_lectura(RO):
    out = srv.call('delphi_adb', {"command": "logcat", "device": "ZZZ-NO-EXISTE", "out": RO})
check('adb logcat out= de solo lectura: SYS-029 a la entrada',
      mc.rechazado(out) and mc.es(out, 'SR_SOLO_LECTURA_ATRIBUTO_FMT'), out[:200])
LARGA = os.path.join(BASE, 'L' * (240 - len(BASE) - 1 - 4) + '.txt')
out = srv.call('delphi_adb', {"command": "logcat", "device": "ZZZ-NO-EXISTE", "out": LARGA})
check('adb logcat out= de %d caracteres (no cabe con su temporal): GUARD-028 a la entrada' % len(LARGA),
      mc.rechazado(out) and mc.es(out, 'SR_GUARD_RUTA_LARGA_FMT'), out[:200])
# ...y nunca en una carpeta muerta, tampoco en la temporal vieja de una raiz:
# el logcat la admitia (su excepcion EnTemporal, de cuando era la temporal del
# agente; desde el 2af de la 1.18.2 es un resto que todo otro escritor niega).
# V6 de la 1.23: la pregunta vive en el escritor (ColocacionDenegada). La
# papelera, el control: ya se negaba
for carpeta, msg in ((mc.TEMPORALES, 'SR_GUARD_DEAD_TEMP'), (mc.PAPELERA, 'SR_GUARD_DEAD_TRASH')):
    MUERTA = os.path.join(BASE, carpeta)
    os.makedirs(MUERTA, exist_ok=True)
    out = srv.call('delphi_adb', {"command": "logcat", "device": "ZZZ-NO-EXISTE",
                                  "out": os.path.join(MUERTA, 'volcado.txt')})
    check('adb logcat out= dentro de %s: negado a la entrada' % carpeta,
          mc.rechazado(out) and mc.es(out, msg), out[:200])

# ====================== gate: the device-token rule (both sinks) ==========
out = srv.call('delphi_adb', {"command": "connect", "address": "10.0.0.1:5555; rm -rf /"})
check('gate: address con metacaracteres rechazada',
      mc.rechazado(out) and mc.es(out, 'SR_ADB_TARGET_FMT'), out[:250])

out = srv.call('delphi_adb', {"command": "logcat", "device": "ser ial\"x"})
check('gate: device sucio rechazado TAMBIEN en comando read',
      mc.rechazado(out) and mc.es(out, 'SR_ADB_TARGET_FMT'), out[:250])

out = srv.call('delphi_adb', {"command": "connect", "address": "a" * 65})
check('gate: address de mas de 64 chars rechazada',
      mc.rechazado(out) and mc.es(out, 'SR_ADB_TARGET_FMT'), out[:200])

out = srv.call('delphi_adb', {"command": "run", "app": "com.x; rm -rf /"})
check('gate: app (paquete) con metacaracteres rechazada',
      mc.rechazado(out) and mc.es(out, 'SR_ADB_APP_FMT'), out[:250])

out = srv.call('delphi_adb', {"command": "tap", "x": "100; reboot", "y": "5"})
check('gate: coordenada con metacaracteres rechazada',
      mc.rechazado(out) and mc.es(out, 'SR_ADB_XY_FMT'), out[:250])
out = srv.call('delphi_adb', {"command": "key", "key": "back;reboot"})
check('gate: key con metacaracteres rechazada',
      mc.rechazado(out) and mc.es(out, 'SR_ADB_KEY_FMT'), out[:200])

out = srv.call('delphi_build', {"project": "x.dproj", "platform": "Win64",
                                "profile": "bad name!"})
check('gate build: profile sucio rechazado (misma regla que paserver name)',
      mc.rechazado(out) and mc.es(out, 'SR_PASERVER_NAME_FMT'), out[:250])

out = srv.call('delphi_build', {"project": "x.dproj", "platform": "Win64",
                                "deviceid": "x;y"})
check('gate build: deviceid sucio rechazado (misma regla que adb)',
      mc.rechazado(out) and mc.es(out, 'SR_ADB_TARGET_FMT'), out[:250])
# D6 del revisor del paisaje de la 1.28: deviceid llega a msbuild (/p:DeviceId=) y era texto libre con solo los
# caracteres juzgados; ahora uno de los dispositivos que el workspace permite, como el device de delphi_adb
out = srv.call('delphi_build', {"project": "x.dproj", "platform": "Win64", "deviceid": "SERIAL-AJENO"})
check('gate build: deviceid limpio pero fuera de AdbAllowedDevices, negado (ADB-005, la lista de adb)',
      mc.rechazado(out) and mc.es(out, 'SR_ADB_ALLOWLIST_FMT'), out[:250])
out = srv.call('delphi_build', {"project": "x.dproj", "platform": "Win64", "deviceid": "ZZZ-NO-EXISTE"})
check('gate build: control - un deviceid de la lista pasa la puerta (lo que diga despues es del build)',
      mc.no_es(out, 'SR_ADB_ALLOWLIST_FMT') and not mc.es(out, 'SR_ADB_TARGET_FMT') and 'x.dproj' in out, out[:250])

out = srv.call('delphi_build', {"project": "x.dproj", "platform": "Win64",
                                "target": "Deploy;Evil"})
check('gate build: target compuesto rechazado (whitelist exacta)',
      mc.rechazado(out) and mc.es(out, 'SR_BUILD_TARGET_FMT') and 'target' in out, out[:250])

# ====================== deploy: manifest + import generation ==============
CDIR = os.path.join(BASE, 'DeployCli')
out = srv.call('delphi_create', {"kind": "project-console", "dir": CDIR,
                                 "name": "DeployCli"})
check('create: proyecto console para deploy', mc.abre(out, 'SK_CREATE_CREADO_PROYECTO_FMT'), out[:150])

DPROJ = os.path.join(CDIR, 'DeployCli.dproj')
DEPLOYPROJ = os.path.join(CDIR, 'DeployCli.deployproj')
# 1.16.0: solo se compila una plataforma que el proyecto declara (BUILD-046),
# como en el IDE: Linux64 entra en el proyecto antes de desplegarla
srv.call('delphi_config', {"command": "add-platform", "platform": "Linux64", "project": DPROJ})
# W26 de la 1.35: lo que se mide (el manifiesto, su import) lo hace el servidor ANTES de msbuild; el proyecto
# no compila para que msbuild se pare antes de su paso de despliegue, que lanza el paclient REAL del IDE con el
# perfil falso (prueba localhost:64211). Igual en los otros tres
mc.no_compila(DPROJ)

# Deploy to a PAServer platform with a profile that does not exist: msbuild
# fails (no live PAServer here), but the manifest half must happen BEFORE.
out = srv.call('delphi_build', {"project": DPROJ, "platform": "Linux64",
                                "config": "Debug", "target": "Deploy",
                                "profile": "mcp-e2e-noprof"}, t=600)
check('deploy Linux64: genera el .deployproj minimo',
      os.path.isfile(DEPLOYPROJ), out[:200])
if os.path.isfile(DEPLOYPROJ):
    m = open(DEPLOYPROJ, encoding='utf-8-sig').read()
    # como los escribe el IDE: UTF-8 con BOM (en ASCII, un nombre no ASCII salia
    # con '?'; P3-L1 de la 1.18.0)
    check('deployproj: UTF-8 con UN BOM, como el del IDE',
          open(DEPLOYPROJ, 'rb').read(3) == b'\xef\xbb\xbf' and open(DEPLOYPROJ, 'rb').read(6)[3:] != b'\xef\xbb\xbf',
          open(DEPLOYPROJ, 'rb').read(8))
    check('deployproj: ProjectOutput + Deployment.targets + exec (Operation 1)',
          'ProjectOutput' in m and 'CodeGear.Deployment.targets' in m
          and '<Operation>1</Operation>' in m, m[:300])
    check('deployproj: ambos configs (Debug y Release)',
          "'Debug'" in m and "'Release'" in m, m[:300])
dproj = open(DPROJ, encoding='utf-8-sig').read()
check('dproj: linea de import del deployproj (la que escribe el IDE)',
      'MSBuildProjectName).deployproj' in dproj, dproj[-500:])
n_first = dproj.count('MSBuildProjectName).deployproj')

# second run: import NOT duplicated, existing manifest NOT touched
# (revisor de baterias, 18-oct-2026) el generador es determinista: regenerarlo
# daba los MISMOS bytes y el check no veia que se pisaba. Se le deja una marca
# del operador, como haria el IDE al tocarlo, y tiene que seguir ahi
if os.path.isfile(DEPLOYPROJ):
    _m = open(DEPLOYPROJ, 'rb').read()
    open(DEPLOYPROJ, 'wb').write(_m.replace(b'</Project>', b'<!-- marca del operador -->\r\n</Project>', 1))
before = open(DEPLOYPROJ, 'rb').read() if os.path.isfile(DEPLOYPROJ) else b''
out = srv.call('delphi_build', {"project": DPROJ, "platform": "Linux64",
                                "config": "Debug", "target": "Deploy",
                                "profile": "mcp-e2e-noprof"}, t=600)
dproj2 = open(DPROJ, encoding='utf-8-sig').read()
check('deploy repetido: el import NO se duplica',
      dproj2.count('MSBuildProjectName).deployproj') == n_first,
      'antes=%d ahora=%d' % (n_first, dproj2.count('MSBuildProjectName).deployproj')))
check('deploy repetido: el .deployproj existente NO se toca (la marca del operador sigue)',
      b'marca del operador' in before and open(DEPLOYPROJ, 'rb').read() == before, DEPLOYPROJ)

# ====================== deploy con una configuracion PROPIA ================
# El manifiesto que genera el servidor llevaba 'Debug','Release' a fuego: con
# otra configuracion (Prod) msbuild no desplegaba NADA y decia exito, tras
# limpiar la carpeta del destino (medido el 20-oct-2026 contra el Zorin). Los
# grupos, los de las configuraciones que el proyecto compila. Rojo contra la 1.21.0
PDIR = os.path.join(BASE, 'DeployProd')
out = srv.call('delphi_create', {"kind": "project-console", "dir": PDIR, "name": "DeployProd"})
check('create: proyecto console con una configuracion propia', mc.abre(out, 'SK_CREATE_CREADO_PROYECTO_FMT'), out[:150])
PDPROJ = os.path.join(PDIR, 'DeployProd.dproj')
PDEPLOY = os.path.join(PDIR, 'DeployProd.deployproj')
srv.call('delphi_config', {"command": "add-platform", "platform": "Linux64", "project": PDPROJ})
mc.no_compila(PDPROJ)
# Prod, como la declara el IDE: su BuildConfiguration y su grupo de propiedades
_x = open(PDPROJ, encoding='utf-8-sig').read()
_nl = '\r\n' if '\r\n' in _x else '\n'
_x = _x.replace("    <PropertyGroup Condition=\"'$(Config)'=='Release' or '$(Cfg_2)'!=''\">",
                "    <PropertyGroup Condition=\"'$(Config)'=='Prod' or '$(Cfg_3)'!=''\">" + _nl +
                "        <Cfg_3>true</Cfg_3>" + _nl + "        <CfgParent>Base</CfgParent>" + _nl +
                "        <Base>true</Base>" + _nl + "    </PropertyGroup>" + _nl +
                "    <PropertyGroup Condition=\"'$(Config)'=='Release' or '$(Cfg_2)'!=''\">", 1)
_x = _x.replace('        <BuildConfiguration Include="Release">',
                '        <BuildConfiguration Include="Prod">' + _nl + '            <Key>Cfg_3</Key>' + _nl +
                '            <CfgParent>Base</CfgParent>' + _nl + '        </BuildConfiguration>' + _nl +
                '        <BuildConfiguration Include="Release">', 1)
open(PDPROJ, 'w', encoding='utf-8-sig', newline='').write(_x)
_v = mc.como_json(srv.call('delphi_config', {"command": "view", "project": PDPROJ}))
check('fixture: el proyecto declara Prod', 'Prod' in (_v.get('configurations') or []), _v.get('configurations'))
out = srv.call('delphi_build', {"project": PDPROJ, "platform": "Linux64", "config": "Prod",
                                "target": "Deploy", "profile": "mcp-e2e-noprof"}, t=600)
_m = open(PDEPLOY, encoding='utf-8-sig').read() if os.path.isfile(PDEPLOY) else ''
check('deploy config=Prod: el manifiesto generado lleva el grupo de Prod (y los de Debug y Release)',
      "'Prod'" in _m and "'Debug'" in _m and "'Release'" in _m and 'Linux64\\Prod\\DeployProd' in _m,
      _m[:600] or out[:300])

# A19 de la 1.23: el manifiesto MINIMO de un PAServer toma la carpeta de salida del build (set-output Compiled ->
# Compiled\Linux64\Debug), por el mismo compositor que el de un manifiesto que ya existia; la escribia a mano en
# Linux64\Debug
SDIR = os.path.join(BASE, 'DeploySal')
srv.call('delphi_create', {"kind": "project-console", "dir": SDIR, "name": "DeploySal"})
SDPROJ = os.path.join(SDIR, 'DeploySal.dproj')
srv.call('delphi_config', {"command": "add-platform", "platform": "Linux64", "project": SDPROJ})
mc.no_compila(SDPROJ)
srv.call('delphi_config', {"command": "set-output", "project": SDPROJ, "output": "Compiled"})
out = srv.call('delphi_build', {"project": SDPROJ, "platform": "Linux64", "config": "Debug",
                                "target": "Deploy", "profile": "mcp-e2e-noprof"}, t=600)
_ms = open(os.path.join(SDIR, 'DeploySal.deployproj'), encoding='utf-8-sig').read() \
    if os.path.isfile(os.path.join(SDIR, 'DeploySal.deployproj')) else ''
check('A19 deploy Linux64 con set-output: el manifiesto minimo despliega desde Compiled\\Linux64\\Debug (ROJO contra '
      'r1222ca: Linux64\\Debug)', 'Compiled\\Linux64\\Debug\\DeploySal' in _ms and
      'Include="Linux64\\Debug\\DeploySal"' not in _ms, _ms[:600] or out[:300])

# A35 de la 1.23: un proyecto que NO declara configuraciones compila cualquiera (ConfigDelBuild), y su manifiesto solo
# traia Debug y Release: un Deploy de otra no enviaba nada. Ahora lleva tambien la del build
NDIR = os.path.join(BASE, 'DeploySinCfg')
srv.call('delphi_create', {"kind": "project-console", "dir": NDIR, "name": "DeploySinCfg"})
NDPROJ = os.path.join(NDIR, 'DeploySinCfg.dproj')
srv.call('delphi_config', {"command": "add-platform", "platform": "Linux64", "project": NDPROJ})
mc.no_compila(NDPROJ)
import re as _re
_x = open(NDPROJ, encoding='utf-8-sig').read()
_x = _re.sub(r'\s*<BuildConfiguration Include="[^"]*">.*?</BuildConfiguration>', '', _x, flags=_re.S)
open(NDPROJ, 'w', encoding='utf-8-sig', newline='').write(_x)
# (revisor de baterias de la 1.27) `not (.get(...) or [])` pasaba con {} (un view que fallara): la lista
# configurations la compone view siempre (Mcp.Tools.Config), y tiene que estar VACIA
_rv = srv.call('delphi_config', {"command": "view", "project": NDPROJ})
_v = mc.como_json(_rv)
check('fixture A35: el proyecto no declara configuraciones', not mc.fallo(_rv) and _v.get('configurations') == [],
      _rv[:300])
out = srv.call('delphi_build', {"project": NDPROJ, "platform": "Linux64", "config": "Otra",
                                "target": "Deploy", "profile": "mcp-e2e-noprof"}, t=600)
_mn = open(os.path.join(NDIR, 'DeploySinCfg.deployproj'), encoding='utf-8-sig').read() \
    if os.path.isfile(os.path.join(NDIR, 'DeploySinCfg.deployproj')) else ''
check('A35 deploy config=Otra de un proyecto sin configuraciones: el manifiesto lleva su grupo (y los de siempre) '
      '(ROJO contra r1222ca)', "'Otra'" in _mn and "'Debug'" in _mn and "'Release'" in _mn and
      'Linux64\\Otra\\DeploySinCfg' in _mn, _mn[:600] or out[:300])

# ====================== deploy Android: full staging generation ===========
# con la zona de biblioteca APAGADA (un workspace con nombre que no la declara):
# la semilla de ObjRepos es de la instalacion del IDE y se lee por la puerta con
# el IDE como lugar, no por la jaula; con la zona encendida la jaula ya la dejaba
# leer y su mutante seguia verde (P2 de la 1.18.0)
srv.cierra()
srv = Server(env={'DELPHI_MCP_ADB_DEVICES': 'ZZZ-NO-EXISTE;127.0.0.1', 'DELPHI_MCP_LIBRARY_ZONE': '0'})
FDIR = os.path.join(BASE, 'DeployFmx')
out = srv.call('delphi_create', {"kind": "project-fmx", "dir": FDIR,
                                 "name": "DeployFmx"})
check('create: proyecto FMX para el caso Android', mc.abre(out, 'SK_CREATE_CREADO_PROYECTO_FMT'), out[:150])

# Android64 must be a declared platform for msbuild to compile it
out = srv.call('delphi_config', {"command": "add-platform",
                                 "project": os.path.join(FDIR, 'DeployFmx.dproj'),
                                 "platform": "Android64"})
check('config: Android64 anadida al proyecto FMX',
      mc.abre(out, 'SK_CFG_ANADIDA_PLATAFORMA_DPROJ_FMT'), out[:200])

# the run itself may or may not sign (machine keystore state) - the battery
# asserts the GENERATED artifacts, the apk is field-validated
out = srv.call('delphi_build', {"project": os.path.join(FDIR, 'DeployFmx.dproj'),
                                "platform": "Android64", "config": "Debug",
                                "target": "Deploy"}, t=600)
FDEPLOY = os.path.join(FDIR, 'DeployFmx.deployproj')
check('deploy Android: genera el .deployproj con el mapa de staging completo',
      os.path.isfile(FDEPLOY), out[:250])
# (el D6b de test_deploy_remotehost, que sin perfil ya no llega a msbuild: V15 de la
# 1.23) la respuesta dice target "Deploy", lo que se pidio (1.20.1: decia "Build;Deploy",
# que la entrada niega con BUILD-004), y el Deploy compilo ANTES: un /t:Deploy solo
# reenvia el binario de antes
check('deploy Android: la respuesta dice target "Deploy" (lo que se pidio) y compilo antes (el .so existe)',
      mc.como_json(out).get('target') == 'Deploy' and os.path.isfile(
          os.path.join(FDIR, 'Android64', 'Debug', 'libDeployFmx.so')), out[:300])
if os.path.isfile(FDEPLOY):
    m = open(FDEPLOY, encoding='utf-8-sig').read()
    check('deployproj Android: UTF-8 con UN BOM, como el del IDE',
          open(FDEPLOY, 'rb').read(3) == b'\xef\xbb\xbf' and open(FDEPLOY, 'rb').read(6)[3:] != b'\xef\xbb\xbf',
          open(FDEPLOY, 'rb').read(8))
    check('deployproj Android: manifest + so en arm64-v8a + iconos',
          'ProjectAndroidManifest' in m and 'arm64-v8a' in m
          and 'ic_launcher.png' in m, m[:300])
    # (revisor de baterias, 18-oct-2026) 0 == 0 pasaba sin stubs: si la
    # instalacion los trae, tienen que estar
    _so = os.path.join(mc.raiz_ide(srv.call), 'lib', 'android', 'debug',
                       'armeabi-v7a', 'libnative-activity.so')
    if os.path.isfile(_so):
        check('deployproj Android: los stubs libnative salen de $(BDS), no inventados (y estan)',
              m.count('libnative-activity.so') > 0 and m.count('libnative-activity.so') ==
              m.count('$(BDS)\\lib\\android\\debug\\'), m[:300])
    else:
        print('NOTA: la instalacion no trae libnative-activity.so (%s): los stubs no se miden' % _so)
check('deploy Android: siembra AndroidManifest.template.xml (semilla ObjRepos)',
      os.path.isfile(os.path.join(FDIR, 'AndroidManifest.template.xml')), out[:200])
fdproj = open(os.path.join(FDIR, 'DeployFmx.dproj'), encoding='utf-8-sig').read()
check('dproj Android: fallback VerInfo (package/minSdk) condicionado a vacio',
      'minSdkVersion' in fdproj and "'$(VerInfo_Keys)'==''" in fdproj, fdproj[-600:])
# los numeros, los que trae el paquete de Android del IDE (ponia targetSdkVersion=35 con el IDE en 36)
_bpls = glob.glob(os.path.join(mc.raiz_ide(srv.call), 'bin', 'IDEAndroidPlatform*.bpl'))
if _bpls:
    _sdk = open(_bpls[0], 'rb').read().decode('utf-16-le', 'replace')
    _esperado = '%s;%s' % (re.search(r'minSdkVersion=\d+', _sdk).group(0), re.search(r'targetSdkVersion=\d+', _sdk).group(0))
    check('dproj Android: minSdk y targetSdk, los del paquete de Android del IDE', _esperado in fdproj, _esperado + ' / ' + fdproj[-600:])
else:
    print('NOTA: la instalacion no trae IDEAndroidPlatform*.bpl: los numeros del SDK no se miden')
check('dproj Android: import del deployproj presente',
      'MSBuildProjectName).deployproj' in fdproj, fdproj[-400:])
try:
    d = json.loads(out)
    check('deploy Android: resultado declara el manifiesto generado',
          'deployManifest' in d and 'Android' in d.get('deployManifest', ''),
          out[:300])
except Exception:
    check('deploy Android: resultado parsea', False, out[:300])

# El binario de Android por EL nombrador (R11 de Fable, depuracion de la 1.23): lo que deja el compilador es lib
# delante de lo que compone el build - lib<proyecto>.so, y con OutputExt lib<proyecto>.<ext> (medido el
# 23-oct-2026: libAndExt.mx) -; ResolveBuildOutput solo probaba lib delante de un .so y con OutputExt no daba output
FDPROJ = os.path.join(FDIR, 'DeployFmx.dproj')
out = srv.call('delphi_build', {"project": FDPROJ, "platform": "Android64", "config": "Debug"}, t=600)
check('build Android: output es lib<proyecto>.so',
      (mc.como_json(out).get('output') or '').endswith('\\libDeployFmx.so'), out[:300])
out = srv.call('delphi_config', {"command": "set-property", "project": FDPROJ, "name": "OutputExt", "value": "mx",
                                 "platform": "Android64", "config": "Debug"})
check('config: OutputExt=mx en Android64 Debug', mc.abre(out, 'SN_CFG_PROPERTY_PUESTA_FMT'), out[:200])
out = srv.call('delphi_build', {"project": FDPROJ, "platform": "Android64", "config": "Debug"}, t=600)
check('build Android con OutputExt=mx: output es libDeployFmx.mx, el que deja el compilador (ROJO contra r1222r: '
      'no daba output)', (mc.como_json(out).get('output') or '').endswith('\\libDeployFmx.mx'), out[:300])

# A19 de la 1.23: con set-output Compiled el build de Android lo deja TODO (AndroidManifest.xml, sus .xml de
# recursos, lib<p>.so) en Compiled\Android64\Debug, y el manifiesto generado lo buscaba en Android64\Debug: el Deploy
# fallaba con "Required local file Android64\Debug\AndroidManifest.xml not found" (medido contra r1222ca)
ADIR = os.path.join(BASE, 'DeployAndOut')
srv.call('delphi_create', {"kind": "project-fmx", "dir": ADIR, "name": "DeployAndOut"})
ADPROJ = os.path.join(ADIR, 'DeployAndOut.dproj')
srv.call('delphi_config', {"command": "add-platform", "project": ADPROJ, "platform": "Android64"})
srv.call('delphi_config', {"command": "set-output", "project": ADPROJ, "output": "Compiled"})
out = srv.call('delphi_build', {"project": ADPROJ, "platform": "Android64", "config": "Debug",
                                "target": "Deploy"}, t=600)
_ma = open(os.path.join(ADIR, 'DeployAndOut.deployproj'), encoding='utf-8-sig').read() \
    if os.path.isfile(os.path.join(ADIR, 'DeployAndOut.deployproj')) else ''
check('A19 deploy Android con set-output: el manifiesto toma la carpeta del build y el Deploy encuentra su '
      'AndroidManifest.xml (ROJO contra r1222ca)',
      'Compiled\\Android64\\Debug\\AndroidManifest.xml' in _ma and 'Compiled\\Android64\\Debug\\libDeployAndOut.so' in _ma
      and 'Required local file' not in out, (_ma[:400], out[:300]))  # (en el JSON la comilla va escapada)

# 2ai de la 1.18.2: por stdio no hay enlace de descarga, y una captura con
# inline=false sin out= se quedaba en nuestra casa sin nadie que la recogiera.
# Se niega ANTES de tocar el dispositivo (CAPT-012): sin dispositivo vale
out = srv.call('delphi_adb', {"command": "screenshot", "device": "127.0.0.1", "inline": False})
check('screenshot inline=false sin out= por stdio: CAPT-012 antes de llegar a adb (2ai)',
      mc.rechazado(out) and mc.es(out, 'SR_CAPTURE_SIN_SALIDA') and not paso_por_adb(out), out[:250])

srv.cierra()

# ====================== read-only split ===================================
ro = Server(('--readonly',), env={'DELPHI_MCP_ADB_DEVICES': '127.0.0.1'})
out = ro.call('delphi_adb', {"command": "devices"}, t=60)
check('readonly: devices sigue abierto',
      not mc.es(out, 'SR_READ_ONLY_FMT') and 'devices' in out and lista_devices(out), out[:200])
out = ro.call('delphi_adb', {"command": "logcat", "lines": "20",
                             "device": "127.0.0.1"}, t=90)
check('readonly: logcat sigue abierto (debug del dispositivo es lectura)',
      not mc.es(out, 'SR_READ_ONLY_FMT') and paso_por_adb(out), out[:200])
out = ro.call('delphi_adb', {"command": "connect", "address": "127.0.0.1:5555"})
check('readonly: connect rechazado', mc.rechazado(out) and mc.es(out, 'SR_READ_ONLY_FMT'),
      out[:250])
out = ro.call('delphi_adb', {"command": "disconnect", "address": "127.0.0.1:5555"})
check('readonly: disconnect rechazado', mc.rechazado(out) and mc.es(out, 'SR_READ_ONLY_FMT'),
      out[:250])
out = ro.call('delphi_adb', {"command": "install", "apk": "x.apk",
                             "device": "127.0.0.1"})
check('readonly: install rechazado', mc.rechazado(out) and mc.es(out, 'SR_READ_ONLY_FMT'),
      out[:250])
out = ro.call('delphi_adb', {"command": "run", "app": "com.embarcadero.X",
                             "device": "127.0.0.1"})
check('readonly: run rechazado (ejecutar en el dispositivo es write)',
      mc.rechazado(out) and mc.es(out, 'SR_READ_ONLY_FMT'), out[:250])
out = ro.call('delphi_adb', {"command": "stop", "app": "com.embarcadero.X",
                             "device": "127.0.0.1"})
check('readonly: stop rechazado (V64: parar una app es write)',
      mc.rechazado(out) and mc.es(out, 'SR_READ_ONLY_FMT'), out[:250])
# screenshot sin out= MIRA: la captura es trabajo nuestro, en la casa del
# servidor y no en la jaula (2af), y la juzgan los dispositivos permitidos;
# con out= escribe un fichero de la jaula y se niega a la entrada (2ab de la
# 1.18.2; antes se negaba entero por "escribe la captura", r11a H5)
out = ro.call('delphi_adb', {"command": "screenshot", "device": "127.0.0.1"})
check('readonly: screenshot sin out= pasa la puerta y llega a adb (mirar es lectura, 2ab)',
      not mc.es(out, 'SR_READ_ONLY_FMT') and paso_por_adb(out), out[:250])
out = ro.call('delphi_adb', {"command": "screenshot", "device": "127.0.0.1",
                             "out": os.path.join(BASE, 'ro.png')})
check('readonly: screenshot con out= rechazado a la entrada (escribe en la jaula, 2ab)',
      mc.rechazado(out) and mc.es(out, 'SR_READ_ONLY_FMT') and 'screenshot out=' in out and
      not os.path.exists(os.path.join(BASE, 'ro.png')), out[:250])
out = ro.call('delphi_adb', {"command": "tap", "x": "1", "y": "1",
                             "device": "127.0.0.1"})
check('readonly: tap rechazado', mc.rechazado(out) and mc.es(out, 'SR_READ_ONLY_FMT'),
      out[:250])
out = ro.call('delphi_adb', {"command": "key", "key": "back",
                             "device": "127.0.0.1"})
check('readonly: key rechazada', mc.rechazado(out) and mc.es(out, 'SR_READ_ONLY_FMT'),
      out[:250])
ro.cierra()

# ============== device allowlist (AdbAllowedDevices por workspace) ========
# configured -> ONLY those targets, and every device-addressing command must
# name its device explicitly (an implicit target could be an unlisted one)
al = Server(env={'DELPHI_MCP_ADB_DEVICES': '10.9.9.9;SERIALX'})
out = al.call('delphi_adb', {"command": "devices"}, t=60)
check('allowlist: devices (listar) sigue abierto',
      not mc.es(out, 'SR_ADB_ALLOWLIST_FMT') and 'devices' in out and lista_devices(out), out[:200])
out = al.call('delphi_adb', {"command": "connect", "address": "192.0.2.163:5556"})
check('allowlist: connect a IP fuera de lista rechazado',
      mc.rechazado(out) and mc.es(out, 'SR_ADB_ALLOWLIST_FMT'), out[:250])
out = al.call('delphi_adb', {"command": "disconnect", "address": "10.9.9.9:5555"})
# pasar la puerta = el disconnect llego a adb, que contesta por esa direccion
check('allowlist: address de la lista pasa la puerta (matchea por host)',
      not mc.es(out, 'SR_ADB_ALLOWLIST_FMT') and mc.llego_a_adb(out)
      and '10.9.9.9:5555' in out, out[:200])
out = al.call('delphi_adb', {"command": "run", "app": "com.embarcadero.X"})
check('allowlist: comando sin device explicito rechazado',
      mc.rechazado(out) and mc.es(out, 'SR_ADB_ALLOWLIST_DEVICE') and 'AllowedDevices' in out
      and 'device' in out,
      out[:250])
out = al.call('delphi_adb', {"command": "logcat", "device": "SERIALX", "lines": "5"},
              t=60)
check('allowlist: device serial de la lista pasa la puerta',
      not mc.es(out, 'SR_ADB_ALLOWLIST_FMT') and not mc.es(out, 'SR_READ_ONLY_FMT')
      and paso_por_adb(out), out[:200])
out = al.call('delphi_adb', {"command": "logcat", "device": "SERIAL-OTRO",
                             "lines": "5"})
check('allowlist: device fuera de lista rechazado TAMBIEN en comando read',
      mc.rechazado(out) and mc.es(out, 'SR_ADB_ALLOWLIST_FMT'), out[:250])
al.cierra()

# V223: adb numera un nombre mDNS repetido ("adb-X (2)._adb-tls-connect._tcp") y solo acepta
# ese nombre entero en -s (medido con la tablet: ni sin sufijo ni con el serial). Se nombra
# como lo lista devices y la lista del workspace lo reconoce sin el numero. El nombre llega a
# adb como UN argumento: lo dice su "device '...' not found" con el nombre entero.
NOMBRE_MDNS = 'adb-SERIE-AbCdEf (2)._adb-tls-connect._tcp'
md = Server(env={'DELPHI_MCP_ADB_DEVICES': 'adb-SERIE-AbCdEf._adb-tls-connect._tcp'})
out = md.call('delphi_adb', {"command": "logcat", "device": NOMBRE_MDNS, "lines": "5"}, t=60)
check('V223 un nombre mDNS numerado pasa la puerta y llega entero a adb (ROJA: ADB-018)',
      not mc.es(out, 'SR_ADB_TARGET_FMT') and not mc.es(out, 'SR_ADB_ALLOWLIST_FMT')
      and mc.llego_a_adb(out) and NOMBRE_MDNS in out, out[:300])
out = md.call('delphi_adb', {"command": "logcat", "device": 'adb-SERIE-AbCdEf._adb-tls-connect._tcp', "lines": "5"}, t=60)
check('V223 sin el numero, como siempre: pasa la puerta',
      not mc.es(out, 'SR_ADB_TARGET_FMT') and not mc.es(out, 'SR_ADB_ALLOWLIST_FMT') and mc.llego_a_adb(out), out[:300])
out = md.call('delphi_adb', {"command": "logcat", "device": 'adb-OTRO-AbCdEf (2)._adb-tls-connect._tcp', "lines": "5"})
check('V223 otro nombre numerado, fuera de la lista: rechazado',
      mc.rechazado(out) and mc.es(out, 'SR_ADB_ALLOWLIST_FMT'), out[:300])
for malo in ['adb-SERIE-AbCdEf (2)&calc._adb-tls-connect._tcp', 'adb-SERIE-AbCdEf (a)._adb-tls-connect._tcp',
             'adb-SERIE-AbCdEf ()._adb-tls-connect._tcp', 'adb-SERIE-AbCdEf (2) (3)._adb-tls-connect._tcp',
             'adb-SERIE-AbCdEf  (2)._adb-tls-connect._tcp', 'adb-SERIE-AbCdEf (2)_adb-tls-connect._tcp',
             '-x (2)._adb-tls-connect._tcp', ' (2)._adb-tls-connect._tcp', 'adb-SERIE-AbCdEf (2).x y',
             'adb-SERIE-AbCdEf (2)." -s otro']:
    out = md.call('delphi_adb', {"command": "logcat", "device": malo, "lines": "5"})
    # (revisor de baterias de la 1.27) con `or SR_ADB_ALLOWLIST_FMT` la lista blanca tapaba la gramatica: ninguno
    # esta en la lista, asi que sin BadDeviceName seguia verde. Lo niega la GRAMATICA (ADB-018), antes que la lista
    check('V223 lo que no tiene esa forma sigue negado: %r' % malo,
          mc.abre(out, 'SR_ADB_TARGET_FMT'), out[:300])
out = md.call('delphi_adb', {"command": "logcat", "device": 'adb-SERIE-AbCdEf (2)._adb-tls-connect._tcp' + 'x' * 30, "lines": "5"})
check('V223 el tope de longitud cuenta el nombre entero',
      mc.rechazado(out) and mc.es(out, 'SR_ADB_TARGET_FMT'), out[:300])
out = md.call('delphi_adb', {"command": "connect", "address": NOMBRE_MDNS})
check('V223 address sigue siendo ip:port: el nombre numerado no vale ahi',
      mc.rechazado(out) and mc.es(out, 'SR_ADB_TARGET_FMT'), out[:300])
md.cierra()

# v0.98: SIN lista ya no hay barra libre - ausente = NINGUN dispositivo,
# como toda lista por workspace. El unico fail-open del adb, cerrado.
noal = Server()
out = noal.call('delphi_adb', {"command": "run", "app": "com.embarcadero.X"})
check('sin lista: comando con device implicito RECHAZADO (fail closed)',
      mc.rechazado(out) and mc.es(out, 'SR_ADB_ALLOWLIST_DEVICE') and 'AdbAllowedDevices' in out, out[:250])
out = noal.call('delphi_adb', {"command": "stopp"})
check('un comando que no existe: la negativa lista stop (ADB-001)', mc.es(out, 'SR_ADB_CMD') and '| stop |' in out, out[:300])
out = noal.call('delphi_adb', {"command": "stop", "app": "com.embarcadero.X"})
check('sin lista: stop con device implicito, igual (V64)',
      mc.rechazado(out) and mc.es(out, 'SR_ADB_ALLOWLIST_DEVICE'), out[:250])
out = noal.call('delphi_adb', {"command": "connect", "address": "192.0.2.163:5555"})
check('sin lista: hasta un connect explicito se rechaza (lista vacia = nada)',
      mc.rechazado(out) and mc.es(out, 'SR_ADB_ALLOWLIST_FMT'), out[:250])
out = noal.call('delphi_adb', {"command": "devices"}, t=60)
check('sin lista: listar devices sigue abierto (es solo mirar)',
      not mc.fallo(out) and lista_devices(out), out[:200])
noal.cierra()

mc.fin('deploy-adb battery')
