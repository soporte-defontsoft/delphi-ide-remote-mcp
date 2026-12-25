# -*- coding: utf-8 -*-
"""E2E battery for v0.47.0-beta - delphi_paserver command=remote-run: running
a program ON THE TARGET through PAServer's file transport (paclient has no
exec operation) sin NADA instalado alli: PAServer ARRANCA lo que se le sube.
Desde 1.0.16 eso es el lanzador nativo (src/RunJob) y un fichero .job: un
solo camino para Linux y Windows, sin shell.

PAServer is NOT needed: paclient.exe is replaced by tests/paclient_stub.py
(DELPHI_MCP_PACLIENT), which copies to a local folder playing the scratch dir
and RUNS the real launcher (its Win64 build, the same source as the ELF a
Linux gets). The server looks the launcher up in node\\ next to its own exe,
so the battery runs a COPY of the server from its temp folder with node\\
beside it - the build output stays untouched.

Usage:  python tests/test_remoterun.py [path-to-DelphiLspMcp.exe]
"""
import json, subprocess, time, os, sys, shutil
import mcp_cliente as mc
from mcp_cliente import check

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, '..'))
BASE = mc.carpeta('remoterun')
# the server under test: a copy with node\\ (the launchers) beside it
SERVERDIR = os.path.join(BASE, 'server')
EXE = mc.copia_exe(SERVERDIR)
RUNJOB_EXE = mc.nodo_junto(SERVERDIR)
SCRATCH = os.path.join(BASE, 'scratch'); os.makedirs(SCRATCH)
# Cuanto espera el stub a que el trabajo remate antes de devolver el control
# (sin el fichero, 20 s). Va por FICHERO: el stub hereda el entorno del
# servidor, no el de la bateria, y el os.environ que se ponia aqui despues de
# arrancarlo no le llegaba nunca (medido 2026-09-26).
ESPERA = os.path.join(SCRATCH, '_espera')

# the deploy folder the server derives: <windows user>-<profile>/<Project>/
PROFILE = 'perfil'
PROJNAME = 'Saluda'
# the runner's root IS the profile scratch folder (that is where _mcp-runner
# lives), so a deploy sits at <scratch>/<Project>/ - measured end to end
# against a real PAServer 2026-08-25
DEPLOY = os.path.join(SCRATCH, PROJNAME)
os.makedirs(DEPLOY)
# la salida y el pid de los trabajos, en su HERMANA (W16 de la 1.35: un deploy reescribe la del proyecto)
JOBS = DEPLOY + '.jobs'
# the "deployed binary": a real native executable (python itself, copied), so
# the runner's ELF/PE check passes; it prints and exits 7 through a wrapper
APP = os.path.join(DEPLOY, PROJNAME + '.exe')
shutil.copy(sys.executable, APP)
SCRIPT = os.path.join(DEPLOY, 'run.py')
open(SCRIPT, 'w', encoding='utf-8').write(
    'import sys, ctypes\nprint("hola desde el target, args=", sys.argv[1:])\n'
    'print("modo=%d" % ctypes.windll.kernel32.GetErrorMode())\nsys.exit(7)\n')
# a script sitting in the same folder: must be REFUSED (not a native binary)
# the project on THIS server (remote-run takes the .dproj, not a path)
PRJDIR = os.path.join(BASE, 'proj'); os.makedirs(PRJDIR)
DPROJ = os.path.join(PRJDIR, PROJNAME + '.dproj')
open(DPROJ, 'w', encoding='utf-8').write('<Project/>')
# su .deployproj lista, para Win64, los dos ficheros con los que se miden las barreras del LANZADOR (uno que no
# esta en el destino y un script): desde la 1.22.2 exe= solo vale lo que el proyecto despliega (PAS-063, antes)
open(os.path.join(PRJDIR, PROJNAME + '.deployproj'), 'w', encoding='utf-8').write(
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">\n'
    '    <ItemGroup Condition="\'$(Platform)\'==\'Win64\'">\n'
    + ''.join('        <DeployFile Include="%s"><RemoteDir>Saluda\\</RemoteDir><RemoteName>%s</RemoteName>'
              '<DeployClass>File</DeployClass></DeployFile>\n' % (n, n) for n in ('noexiste.exe', 'run.py', '@kill',
                                                                             'Eco.exe')) +
    '    </ItemGroup>\n'
    # A4 del revisor del paisaje de la 1.27: para Linux64 despliega Eco (en un destino Linux, eco es OTRO fichero)
    '    <ItemGroup Condition="\'$(Platform)\'==\'Linux64\'">\n'
    '        <DeployFile Include="Eco"><RemoteDir>Saluda\\</RemoteDir><RemoteName>Eco</RemoteName>'
    '<DeployClass>File</DeployClass></DeployFile>\n'
    '    </ItemGroup>\n</Project>\n')

# paclient stub: a .cmd that calls python on the stub script
STUB = mc.paclient_falso('remoterun')  # fuera de la jaula: desde la 1.27 no se lanza de donde la sesion escribe


env = mc.entorno()
env['DELPHI_MCP_ROOTS'] = BASE
env['DELPHI_MCP_PACLIENT'] = STUB
env['MCP_STUB_SCRATCH'] = SCRATCH
env['MCP_STUB_RUNJOB_EXE'] = RUNJOB_EXE   # el gemelo Win64 del lanzador que corre el stub
env['DELPHI_MCP_ALLOW_REMOTE_RUN'] = '1'   # v0.48.1: remote execution is opt-in
# v0.98: lista vacia = NADA (fail closed); desde la 1.22.2 la entrada es la RUTA del .dproj (un nombre no autoriza)
env['DELPHI_MCP_REMOTE_RUN_PROJECTS'] = DPROJ
env['DELPHI_MCP_DESKTOP_HOSTS'] = '*'
# APPDATA de prueba con el perfil FALSO (mc.appdata_perfil, un solo sitio): los
# hijos (el stub de paclient, msbuild) lo heredan; la puerta ProfileHostDenido
# (fail-closed desde 1.15.1) encuentra 'perfil' con host 127.0.0.1, y ese host
# es del perfil FALSO -de ninguno real-, lo que el control positivo comprueba.
_ad, _host = mc.appdata_perfil(BASE, PROFILE, '127.0.0.1')
env['APPDATA'] = _ad
env['DELPHI_MCP_REMOTE_HOSTS'] = _host
# A4 del revisor del paisaje de la 1.27: un perfil Linux64 en el MISMO APPDATA de prueba (y el mismo host), para
# los nombres en un destino que distingue mayusculas
PERFIL_LINUX = 'perfil-linux'
mc.appdata_perfil(BASE, PERFIL_LINUX, '127.0.0.1', platform='Linux64')
srv = mc.Stdio(EXE, env, nombre='rr')
call = srv.call

# ---- the opt-in switch (a server without AllowRemoteRun) ----
env_off = dict(env); env_off.pop('DELPHI_MCP_ALLOW_REMOTE_RUN', None)
srv_off = mc.Stdio(EXE, env_off, nombre='off')
call_off = srv_off.call

# 1) needs name+exe
r = call('delphi_paserver', {'command': 'remote-run'})
check('sin name/exe rechazado', mc.rechazado(r) and mc.es(r, 'SR_PASERVER_RUN_NEEDS'), r[:150])
# 2) A4 de la 1.27: la lista negra de metacaracteres de shell se quito (no hay shell: el .job va al argv del
# lanzador; abajo, A4, llegan literales). Lo que el fichero de trabajo NO lleva es un salto de linea dentro de
# un argumento: se cambiaba en silencio por un espacio; ahora RUN-026, sin lanzar nada
r = call('delphi_paserver', {'command': 'remote-run', 'name': PROFILE, 'project': DPROJ, 'args': '"uno\ndos" tres'})
check('A4 un salto de linea dentro de un argumento: RUN-026, sin lanzar nada',
      mc.rechazado(r) and mc.es(r, 'SR_RUN_ARG_SALTO_FMT'), r[:250])

# 2b) revisor del paisaje de la 1.27: el paclient que tocaria esta en una carpeta donde la sesion escribe (aqui
# su raiz): no se lanza, y lo dice (RUN-027) - antes decia que la instalacion no trae paclient
_dentro = os.path.join(BASE, 'paclient-dentro.cmd')
# (revisor de baterias de la 1.27) un paclient INERTE que deja una marca si alguien lo lanza: el check miraba
# solo el codigo, y una puerta que dijera RUN-027 DESPUES de lanzarlo seguia verde
_marca = os.path.join(BASE, 'paclient-dentro.lanzado')
open(_dentro, 'w', newline='').write('@echo lanzado> "%s"\r\n' % _marca)
env_dentro = dict(env); env_dentro['DELPHI_MCP_PACLIENT'] = _dentro
srv_dentro = mc.Stdio(EXE, env_dentro, nombre='pac-dentro')
try:
    r = srv_dentro.call('delphi_paserver', {'command': 'remote-run', 'name': PROFILE, 'project': DPROJ,
                                            'exe': PROJNAME + '.exe', 'timeoutms': 20000})
finally:
    srv_dentro.cierra()
check('RUN-027 un paclient en una carpeta de la jaula no se lanza, y se dice',
      mc.es(r, 'SR_PACLIENT_DONDE_ESCRIBE_FMT') and not os.path.exists(_marca), (r[:300], os.path.exists(_marca)))

# 3) happy path
# exe=<nombre simple> de la MISMA carpeta de despliegue (en Linux el binario
# no lleva extension y basta project; aqui el "binario" es un .exe de Windows)
r = call('delphi_paserver', {'command': 'remote-run', 'name': PROFILE, 'project': DPROJ,
                             'exe': PROJNAME + '.exe',
                             'args': '"%s" uno dos' % SCRIPT.replace(chr(92), '/'),
                             'timeoutms': 30000}, t=180)
j = json.loads(r) if r.startswith('{') else {}
check('exitCode del programa (7)', j.get('exitCode') == 7, r[:300])
check('output capturado', 'hola desde el target' in (j.get('output') or ''), r[:300])
# 3b) J18 del revisor del paisaje de la 1.28: sin exe=, el binario por EL nombrador (NombreDelBinario, con el
# OutputExt del proyecto); era el nombre del proyecto a secas y en Windows el lanzador adivinaba el .exe. El
# .exe se aparta mientras tanto: con el build de antes, "Saluda" -> Saluda.exe no esta y no corre nada
APARTE = APP + '.aparte'
BIN = os.path.join(DEPLOY, PROJNAME + '.bin')
open(DPROJ, 'w', encoding='utf-8').write('<Project><PropertyGroup><OutputExt>bin</OutputExt></PropertyGroup></Project>')
shutil.copy(APP, BIN)
os.rename(APP, APARTE)
try:
    # (con nombres propios: los checks de mas abajo leen la r y la j del camino feliz; con la r de aqui el
    # del modo sin cuadro pasaba por casualidad con el build nuevo y caia con el viejo, medido el 7-nov-2026)
    r18 = call('delphi_paserver', {'command': 'remote-run', 'name': PROFILE, 'project': DPROJ,
                                   'args': '"%s" uno dos' % SCRIPT.replace(chr(92), '/'), 'timeoutms': 30000}, t=180)
finally:
    os.rename(APARTE, APP)
    os.remove(BIN)
    open(DPROJ, 'w', encoding='utf-8').write('<Project/>')
j18 = json.loads(r18) if r18.startswith('{') else {}
check('J18 sin exe=: corre <proyecto>.<OutputExt> (Saluda.bin), no el nombre a secas',
      j18.get('exitCode') == 7 and 'hola desde el target' in (j18.get('output') or ''), r18[:300])
# Control POSITIVO: con RemoteHosts a OTRO host, remote-run al MISMO perfil se
# deniega NOMBRANDO 127.0.0.1 - el host del perfil FALSO. Prueba que la puerta
# leyo ESTE perfil (del APPDATA de prueba), no el real (donde 'perfil' no
# existe), y que compara el host del perfil contra RemoteHosts.
env_otro = dict(env); env_otro['DELPHI_MCP_REMOTE_HOSTS'] = '10.1.2.3'
srv_otro = mc.Stdio(EXE, env_otro, nombre='otrohost')
try:
    ro = srv_otro.call('delphi_paserver', {'command': 'remote-run', 'name': PROFILE, 'project': DPROJ,
                                           'exe': PROJNAME + '.exe', 'timeoutms': 20000})
    check('control positivo: la puerta leyo el perfil FALSO (deniega nombrando su 127.0.0.1)',
          mc.es(ro, 'SR_PASERVER_HOST_DENIED_FMT') and '127.0.0.1' in ro, ro[:300])
finally:
    srv_otro.mata()
# 1.7.11: el programa nace en modo SIN cuadro de error aunque el lanzador no
# lo tenga: se lo fija el. En un destino el lanzador nace de PAServer, que
# corre en modo 0 (medido contra uno de verdad); aqui nace del anfitrion de WMI
# (asi lo arranca el stub, para sacarlo del Job del servidor). Primero se MIDE
# con que modo nace lo que crea WMI en esta maquina: si trajese la mascara, el
# check de debajo pasaria heredando y no mediria nada.
TESTIGO = os.path.join(BASE, 'testigo.py')
T_OUT = os.path.join(BASE, 'testigo.txt')
open(TESTIGO, 'w', encoding='utf-8').write(
    'import ctypes, sys\nopen(sys.argv[1], "w").write(str(ctypes.windll.kernel32.GetErrorMode()))\n')
subprocess.run(['powershell', '-NoProfile', '-NonInteractive', '-Command',
                "$r = Invoke-CimMethod -ClassName Win32_Process -MethodName Create -Arguments "
                "@{CommandLine='\"%s\" \"%s\" \"%s\"'}; exit $r.ReturnValue" % (sys.executable, TESTIGO, T_OUT)],
               capture_output=True, timeout=60)
for _ in range(200):
    if os.path.exists(T_OUT) and os.path.getsize(T_OUT):
        break
    time.sleep(0.1)
_wmi = int(open(T_OUT).read()) if os.path.exists(T_OUT) and os.path.getsize(T_OUT) else None
check('(preparacion) lo que crea el anfitrion de WMI -de el nace el lanzador en esta bateria- NO trae la mascara '
      '0x2 del modo sin cuadro', _wmi is not None and _wmi & 2 == 0,
      'modo=%s (None = WMI no lanzo el testigo en 20 s: sin saber con que modo nace el lanzador, el check de '
      'debajo no mide)' % _wmi)
# ...y lo dice el propio programa, con GetErrorMode
_modo = [int(l.split('=')[1]) for l in (j.get('output') or '').splitlines() if l.startswith('modo=')]
check('el programa lanzado en el destino corre en modo SIN cuadro de error (mascara 0x2), con el lanzador nacido '
      'en un modo sin ella', _modo != [] and _modo[0] & 2 == 2, 'modo=%s | %s' % (_modo, r[:200]))
check('note explica el mecanismo', mc.es(j.get('note'), 'SN_REMOTERUN_NOTE'), r[:200])
# v1.0.16: el lanzador cuenta el entorno grafico y el servidor lo traduce. El
# que corre aqui es el de Windows, que dice en que SESION corre (la 0, de los
# servicios, no tiene escritorio); y la linea ___ENV= que lo trae nunca llega
# al output del programa.
check('graphicalEnv: el resultado dice en que sesion de Windows corrio el programa',
      mc.es(j.get('graphicalEnv'), 'SN_REMOTERUN_ENV_WIN_FMT') or mc.es(j.get('graphicalEnv'), 'SN_REMOTERUN_ENV_WIN0'), r[:300])
check('graphicalEnv: la linea ___ENV= no se cuela en el output', '___ENV' not in (j.get('output') or ''), r[:300])
# v0.85: two agents firing in the same millisecond used to collide on a
# timestamp-only jobId; now it carries a GUID fragment
import re as _re
check('jobId lleva fragmento GUID (timestamp-only colisionaba)',
      bool(_re.fullmatch(mc.SELLO_UNICO_PATRON, j.get('jobId') or '')),
      j.get('jobId'))
# 3b) CADA argumento llega al programa TAL CUAL, como argv. Hasta 1.0.15 iban
# por un /bin/sh y el filtro de metacaracteres lo ponia quien llama (medido
# contra un Fedora el 2026-09-21: un texto con parentesis rompio la sintaxis
# del guion). Desde 1.0.16 no hay shell: van del .job al argv del lanzador.
# Aqui se mide el punto unico: parentesis, asterisco, almohadilla, virgulilla
# y comilla simple tienen que llegar LITERALES, y las comillas dobles siguen
# agrupando.
r = call('delphi_paserver', {'command': 'remote-run', 'name': PROFILE, 'project': DPROJ,
                             'exe': PROJNAME + '.exe',
                             'args': '"%s" (a) * #b ~ it\'s "dos palabras"' % SCRIPT.replace(chr(92), '/'),
                             'timeoutms': 30000}, t=180)
j = json.loads(r) if r.startswith('{') else {}
out = j.get('output') or ''
check('argumentos blindados: ( ) * # ~ y la comilla simple llegan literales',
      all(x in out for x in ("'(a)'", "'*'", "'#b'", "'~'", '"it\'s"')), r[:400])
check('...y las comillas dobles siguen agrupando un argumento con espacios',
      "'dos palabras'" in out, r[:400])
# C (revisor del paisaje de la 1.26): el lanzador de un destino Windows componia la linea con las reglas del CRT
# de C (EnComillas), y un programa Delphi la lee con ParamStr, que no tiene escapes: una barra final se doblaba.
# Una comilla no la puede recibir: se niega antes de lanzar. Con un eco Delphi de verdad (el de arriba es Python,
# que lee como el CRT y no lo podia ver)
ECODIR = os.path.join(BASE, 'eco')
call('delphi_create', {'kind': 'project-console', 'name': 'Eco', 'dir': ECODIR})
with open(os.path.join(ECODIR, 'Eco.dpr'), 'w', encoding='utf-8', newline='') as f:
    f.write("program Eco;\r\n\r\n{$APPTYPE CONSOLE}\r\n\r\nvar\r\n  I: Integer;\r\n\r\nbegin\r\n"
            "  for I := 1 to ParamCount do\r\n    Writeln('[' + ParamStr(I) + ']');\r\nend.\r\n")
rb = call('delphi_build', {'project': os.path.join(ECODIR, 'Eco.dproj'), 'platform': 'Win64', 'config': 'Release'}, t=300)
jb = json.loads(rb) if rb.startswith('{') else {}
check('C fixture: el eco Delphi compila', jb.get('success') is True, rb[:300])
if jb.get('success') is True:
    shutil.copy(os.path.join(ECODIR, 'Win64', 'Release', 'Eco.exe'), os.path.join(DEPLOY, 'Eco.exe'))
r = call('delphi_paserver', {'command': 'remote-run', 'name': PROFILE, 'project': DPROJ, 'exe': 'Eco.exe',
                             'args': '"una carpeta\\\\" fin', 'timeoutms': 30000}, t=180)
out = (json.loads(r) if r.startswith('{') else {}).get('output') or ''
check('C una barra final en un argumento con espacios llega a un programa Delphi tal cual, no doblada',
      '[una carpeta\\]' in out and '[fin]' in out, r[:400])
r = call('delphi_paserver', {'command': 'remote-run', 'name': PROFILE, 'project': DPROJ, 'exe': 'Eco.exe',
                             'args': '"di \\"hola\\""', 'timeoutms': 30000}, t=180)
check('C ...y un argumento con una comilla, que un programa Delphi no puede recibir, se niega sin lanzar nada',
      mc.rechazado(r) and mc.es(r, 'SR_RUN_ARG_COMILLA_FMT'), r[:400])
# B7 del revisor del paisaje de la 1.27: RUN-025 dice CUAL no llega (CaracterQueNoLlega), como TEST-037, PAS-019 y
# DSGN-065 (ROJA contra c582da0: no lo decia)
check('C RUN-025 nombra el caracter que no llega (U+0022)', 'U+0022' in r, r[:400])
# ...por SU juez, el de LlegaAParamStr: un tabulador si llega al programa del agente, asi que con uno delante de la
# comilla se nombra la comilla (con el juez de los valores de la casa saldria U+0009)
r = call('delphi_paserver', {'command': 'remote-run', 'name': PROFILE, 'project': DPROJ, 'exe': 'Eco.exe',
                             'args': '"a\tb \\"c\\""', 'timeoutms': 30000}, t=180)
check('C RUN-025 con un tabulador y una comilla nombra la comilla, no el tabulador (que si llega)',
      mc.es(r, 'SR_RUN_ARG_COMILLA_FMT') and 'U+0022' in r and 'U+0009' not in r, r[:400])
# C7 (revisor del paisaje del cierre de la 1.26): un argumento VACIO tampoco lo recibe: GetParamStr se salta un "" y
# los de detras se corren uno (medido en System.pas, y con este eco contra p127n: 'a "" b' llegaba [a][b])
r = call('delphi_paserver', {'command': 'remote-run', 'name': PROFILE, 'project': DPROJ, 'exe': 'Eco.exe',
                             'args': 'a "" b', 'timeoutms': 30000}, t=180)
check('C7 ...ni un argumento vacio, que ParamStr se salta y corre los de detras: se niega sin lanzar nada',
      mc.rechazado(r) and mc.es(r, 'SR_RUN_ARG_COMILLA_FMT'), r[:400])
check('C7 RUN-025 dice que ese argumento va vacio (B7; ROJA contra c582da0)',
      mc.catalogo()['SF_RUN_ARG_VACIO'] in r, r[:400])
# A4 de la 1.27 (decision de David: quitar la lista negra de shell de run): sin shell en ningun sitio, lo que
# un shell leeria llega LITERAL al programa (ROJA contra la 1.26.1: SR_SHELL_META_FMT)
r = call('delphi_paserver', {'command': 'remote-run', 'name': PROFILE, 'project': DPROJ, 'exe': 'Eco.exe',
                             'args': 'a;b "c | d" e&f $HOME `x` <y> 1>2', 'timeoutms': 30000}, t=180)
out = (json.loads(r) if r.startswith('{') else {}).get('output') or ''
check('A4 ; | & $ ` < > llegan literales a un programa Delphi: no hay shell que los lea',
      all(x in out for x in ('[a;b]', '[c | d]', '[e&f]', '[$HOME]', '[`x`]', '[<y>]', '[1>2]')), r[:400])
# 4) exe fuera de la scratch -> runnerError
r = call('delphi_paserver', {'command': 'remote-run', 'name': PROFILE, 'project': DPROJ, 'exe': '..\\..\\fuera.exe', 'timeoutms': 20000})
j = json.loads(r) if r.startswith('{') else {}
check('exe con separadores rechazado por el server', mc.rechazado(r) and mc.es(r, 'SR_PASERVER_RUN_EXENAME'), r[:250])
# V196 de la 1.23.1: un fichero DESPLEGADO llamado "@kill" (el .deployproj lo lista) no es la orden de matar
# del lanzador: iba en la linea del binario del .job y mataba un trabajo de la carpeta sin TrabajoNuestro
r = call('delphi_paserver', {'command': 'remote-run', 'name': PROFILE, 'project': DPROJ, 'exe': '@kill',
                             'args': '20260101-000000-abcd', 'timeoutms': 20000}, t=180)
check('V196 exe=@kill desplegado: negado como orden del lanzador (RUN-024), nada corre',
      mc.rechazado(r) and mc.es(r, 'SR_PASERVER_RUN_EXE_RESERVADO_FMT'), r[:250])
# V197: un perfil o un dispositivo que empieza por "-" iria SOLO en la linea de paclient / adb
r = call('delphi_paserver', {'command': 'test-connection', 'name': '-x'})
check('V197 perfil "-x": negado por su forma (PAS-015)', mc.rechazado(r) and mc.es(r, 'SR_PASERVER_NAME_FMT'), r[:250])
r = call('delphi_adb', {'command': 'devices', 'device': '-x'})
check('V197 dispositivo "-x": negado por su forma, antes de la lista', mc.rechazado(r) and mc.es(r, 'SR_ADB_TARGET_FMT'), r[:250])
# 5) exe inexistente -> runnerError
r = call('delphi_paserver', {'command': 'remote-run', 'name': PROFILE, 'project': DPROJ, 'exe': 'noexiste.exe', 'timeoutms': 20000}, t=180)
j = json.loads(r) if r.startswith('{') else {}
# la negativa del lanzador va en "error" (salia en "output" de un exito)
check('exe inexistente en target', mc.abre(j.get('error', ''), 'SR_JOB_NO_EXISTE_FMT'), r[:250])

# 5b) un SCRIPT de la misma carpeta de despliegue: rechazado (no es nativo)
r = call('delphi_paserver', {'command': 'remote-run', 'name': PROFILE, 'project': DPROJ,
                             'exe': 'run.py', 'timeoutms': 20000}, t=180)
j = json.loads(r) if r.startswith('{') else {}
check('script en la carpeta de deploy rechazado (solo binario nativo)',
      mc.abre(j.get('error', ''), 'SR_JOB_NO_EJECUTABLE_NATIVO_FMT'), r[:300])
# 5c) proyecto inexistente
r = call('delphi_paserver', {'command': 'remote-run', 'name': PROFILE,
                             'project': os.path.join(PRJDIR, 'NoHay.dproj')})
check('proyecto inexistente rechazado', mc.rechazado(r) and mc.es(r, 'SR_PASERVER_RUN_NOPROJ_FMT'), r[:200])
# 5c2) la CARPETA del proyecto: el LSP-016 nombra su .dproj (1.33, banco de descripciones: el modelo pasaba la
# carpeta y gastaba turnos buscando el .dproj); y <carpeta>.dproj, que no existe, lo nombra en su carpeta
EN_ELLA = mc.trozo_de_formato('SF_LSP_IS_FOLDER_EN_ELLA_FMT', 0).strip()
EN_SU_CARPETA = mc.trozo_de_formato('SF_NO_EXISTE_EN_SU_CARPETA_FMT', 0).strip()
r = call('delphi_paserver', {'command': 'remote-run', 'name': PROFILE, 'project': PRJDIR})
check('5c2 la carpeta del proyecto: LSP-016 que nombra su .dproj',
      mc.abre(r, 'SR_LSP_IS_FOLDER_FMT') and EN_ELLA in r and PROJNAME + '.dproj' in r, r[:300])
r = call('delphi_paserver', {'command': 'remote-run', 'name': PROFILE, 'project': PRJDIR + '.dproj'})
check('5c2 ...y <carpeta>.dproj, que no existe: NOT_FOUND con el .dproj de esa carpeta',
      mc.abre(r, 'SR_PASERVER_RUN_NOPROJ_FMT') and EN_SU_CARPETA in r and PROJNAME + '.dproj' in r, r[:300])
# 5d) proyecto fuera de la jaula
r = call('delphi_paserver', {'command': 'remote-run', 'name': PROFILE,
                             'project': 'C:\\Windows\\x.dproj'})
check('proyecto fuera de la jaula rechazado', mc.rechazado(r) and mc.es(r, 'SR_JAIL_FMT'), r[:200])

# 6) un programa que NO termina: sigue vivo y devuelve su salida PARCIAL.
# Es el cambio de fondo al retirar el runner (19-sep-2026): antes se mataba
# al expirar el plazo y te quedabas sin proceso Y sin resultado; una
# aplicacion con ventana esta justo para quedarse.
LENTO = os.path.join(DEPLOY, 'lento.py')
PROGRAMA_LENTO = [
    'import sys, time',
    'print("arrancando", flush=True)',
    'time.sleep(30)',
]
open(LENTO, 'w', encoding='utf-8').write(chr(10).join(PROGRAMA_LENTO))
open(ESPERA, 'w').write('3')   # el stub no espera a que remate
r = call('delphi_paserver', {'command': 'remote-run', 'name': PROFILE,
                             'project': DPROJ, 'exe': PROJNAME + '.exe',
                             'args': 'lento.py', 'timeoutms': 4000}, t=180)
j = json.loads(r) if r.startswith('{') else {}
check('no termina: stillRunning en vez de matarlo', j.get('stillRunning') is True, r[:300])
check('no termina: devuelve la salida PARCIAL', 'arrancando' in (j.get('output') or ''), r[:300])
check('no termina: lo dice sin hablar de errores', mc.es(j.get('stillRunningNote'), 'SN_REMOTERUN_TIMEOUT_FMT'), r[:300])
# 1.5.0: la salida de un programa que SIGUE vivo se queda en el target, y lo
# que escriba despues se lee con command=output (antes se borraba al volver:
# el AV de una app real tras el login solo se veia en el journal de Zorin).
job6 = j.get('jobId') or ''
OUT6 = os.path.join(JOBS, job6 + '.out')
check('no termina: su salida SE QUEDA en el target para leerla despues', os.path.isfile(OUT6),
      os.listdir(JOBS) if os.path.isdir(JOBS) else os.listdir(DEPLOY))
# 1.29.4 (fila 13 de la revision de mensajes): UNA nota con la plantilla de output y kill y el .dproj de verdad;
# killNote, outputNote y la nota de RUN-017 ya no van
_nota = j.get('stillRunningNote') or ''
check('no termina: UNA nota dice como leerla y pararla, con su job y su .dproj (ROJO contra la 1.29.3)',
      'command=output' in _nota and 'command=kill' in _nota and job6 in _nota and PROJNAME + '.dproj' in _nota
      and 'outputNote' not in j and 'killNote' not in j and 'note' not in j, r[:700])
r = call('delphi_paserver', {'command': 'output', 'name': PROFILE, 'project': DPROJ, 'job': job6}, t=120)
jo = json.loads(r) if r.startswith('{') else {}
check('output con el programa vivo: lo que lleva, stillRunning=true, y la salida sigue alli',
      jo.get('stillRunning') is True and 'arrancando' in (jo.get('output') or '') and os.path.isfile(OUT6), r[:300])
os.remove(ESPERA)

# 6b) kill: el trabajo vivo se mata por su .pid; y SIN .pid (un deploy fallido
# borra la carpeta antes de rendirse en el vigia, medido 2026-09-23 en
# una maquina de la red con dos GUI huerfanas) el vigia lleva el pid en su NOMBRE
# (<job>.wait.<pid>.exe) y kill lo saca de ahi. El stub corre el lanzador
# REAL de Windows, asi que esto mide el binario que viaja en node\.
job6 = j.get('jobId')
r = call('delphi_paserver', {'command': 'kill', 'name': PROFILE, 'project': DPROJ, 'job': job6}, t=180)
j = json.loads(r) if r.startswith('{') else {}
check("kill: mata el trabajo vivo por su .pid", j.get('killed') is True and mc.es(j.get('output'), 'SK_JOB_TERMINADO_EL_TRABAJO_FMT') and '.pid' in (j.get('output') or ''), r[:900])
r = call('delphi_paserver', {'command': 'kill', 'name': PROFILE, 'project': DPROJ, 'job': job6}, t=180)
j = json.loads(r) if r.startswith('{') else {}
check('kill: repetido, ya no hay trabajo (killed=false, sin error)', j.get('killed') is False and mc.es(j.get('output'), 'SN_JOB_NINGUN_TRABAJO_VIVO_FMT'), r[:300])
# revisor del paisaje de la 1.29.3: el ayudante que mata (@kill) es trabajo del SERVIDOR, nadie tiene su id
# (AGuardaSiSigue=False). Su jobId salia en la respuesta de kill junto a job, y la lista de los que valen (D32) lo
# daba como un trabajo de este proyecto: medido, tras un kill la lista acababa en el id del ayudante
check('kill: la respuesta no da el id del ayudante que mata, solo job (el matado) (ROJO sin el arreglo)',
      'jobId' not in j and 'killNote' not in j and 'outputNote' not in j and j.get('job') == job6, r[:400])
r = call('delphi_paserver', {'command': 'output', 'name': PROFILE, 'project': DPROJ,
                             'job': mc.TRABAJO_AJENO}, t=120)
_lista = _re.search(mc.patron_de_formato('SF_REMOTERUN_TRABAJOS_FMT'), mc.como_json(r).get('error', ''))
check('kill: tras dos kill, la lista de los que valen acaba en el matado, sin los ayudantes (ROJO sin el arreglo)',
      _lista is not None and _lista.group(1).split(', ')[-1] == job6, r[:600])
# el vigia remata la salida del matado con su ___RC: output la lee entera y la borra
dl = time.time() + 20
while True:
    r = call('delphi_paserver', {'command': 'output', 'name': PROFILE, 'project': DPROJ, 'job': job6}, t=120)
    jo = json.loads(r) if r.startswith('{') else {}
    if jo.get('stillRunning') is not True or time.time() > dl:
        break
    time.sleep(1)
check('output tras kill: terminado, con su codigo y lo que escribio',
      jo.get('stillRunning') is False and 'exitCode' in jo and 'arrancando' in (jo.get('output') or ''), r[:300])
check('output leido entero: la salida se BORRA del target (como el buzon)', not os.path.exists(OUT6), os.listdir(JOBS))
r = call('delphi_paserver', {'command': 'output', 'name': PROFILE, 'project': DPROJ, 'job': job6}, t=120)
jo = json.loads(r) if r.startswith('{') else {}
check('output otra vez: ya no hay nada, y lo dice', jo.get('success') is False and mc.es(jo.get('error'), 'SR_REMOTERUN_NO_OUTPUT_FMT'), r[:300])
r = call('delphi_paserver', {'command': 'output', 'name': PROFILE, 'project': DPROJ, 'job': '..\\x'})
check('output: un job que no es un id de este servidor se rechaza', mc.rechazado(mc.como_json(r).get('error', '')) and mc.es(r, 'SR_REMOTERUN_BADJOB'), r[:200])
r = call('delphi_paserver', {'command': 'output', 'name': PROFILE, 'project': DPROJ})
check('output sin job: RECHAZADO, y dice que le falta', mc.rechazado(r) and mc.es(r, 'SR_PASERVER_JOB_NEEDS_FMT') and 'output' in r, r[:200])

# 6c) EL caso: un programa que escribe DESPUES de que vuelva su remote-run y
# termina con un codigo. Antes eso se escribia en un fichero ya borrado.
TARDE = os.path.join(DEPLOY, 'tarde.py')
open(TARDE, 'w', encoding='utf-8').write(
    'import sys, time\nprint("antes del plazo", flush=True)\ntime.sleep(25)\n'
    'print("DESPUES-DEL-PLAZO", flush=True)\nsys.exit(3)\n')
r = call('delphi_paserver', {'command': 'remote-run', 'name': PROFILE, 'project': DPROJ,
                             'exe': PROJNAME + '.exe', 'args': 'tarde.py', 'timeoutms': 2000}, t=180)
j = json.loads(r) if r.startswith('{') else {}
job6c = j.get('jobId') or ''
check('tarde: vuelve vivo, con lo de antes del plazo y nada de despues',
      j.get('stillRunning') is True and 'antes del plazo' in (j.get('output') or '')
      and 'DESPUES' not in (j.get('output') or ''), r[:300])
dl = time.time() + 45
while True:
    time.sleep(2)
    r = call('delphi_paserver', {'command': 'output', 'name': PROFILE, 'project': DPROJ, 'job': job6c}, t=120)
    jo = json.loads(r) if r.startswith('{') else {}
    if jo.get('stillRunning') is not True or time.time() > dl:
        break
check('tarde: output trae lo escrito DESPUES del plazo y su codigo de salida (3)',
      jo.get('stillRunning') is False and 'DESPUES-DEL-PLAZO' in (jo.get('output') or '')
      and jo.get('exitCode') == 3, r[:300])
check('tarde: leida entera, borrada', not os.path.exists(os.path.join(JOBS, job6c + '.out')), os.listdir(JOBS))
open(ESPERA, 'w').write('3')
r = call('delphi_paserver', {'command': 'remote-run', 'name': PROFILE, 'project': DPROJ,
                             'exe': PROJNAME + '.exe', 'args': 'lento.py', 'timeoutms': 4000}, t=180)
j = json.loads(r) if r.startswith('{') else {}
os.remove(ESPERA)
job6b = j.get('jobId') or ''
pidf = os.path.join(JOBS, job6b + '.pid')
_vigias = [f for f in os.listdir(DEPLOY) if f.startswith(job6b + '.wait.') and f.endswith('.exe')]
check('vigia con el pid en el nombre (<job>.wait.<pid>.exe) en la del proyecto, y su .pid en la de los trabajos', j.get('stillRunning') is True and os.path.isfile(pidf) and len(_vigias) == 1 and _vigias[0][len(job6b) + 6:-4].isdigit(), (r[:150], os.listdir(DEPLOY)))
# (revisor de baterias, 18-oct-2026) el pid del trabajo, del nombre del vigia:
# "ha muerto" se mide en el PROCESO, no en el .pid que borra la bateria
pid6b = int(_vigias[0][len(job6b) + 6:-4]) if len(_vigias) == 1 and _vigias[0][len(job6b) + 6:-4].isdigit() else 0
check('kill sin .pid (preparacion): el trabajo vive antes del kill', pid6b > 0 and mc.pid_vivo(pid6b), (pid6b, _vigias))
if os.path.isfile(pidf):
    os.remove(pidf)   # lo que hace un deploy fallido antes de rendirse
r = call('delphi_paserver', {'command': 'kill', 'name': PROFILE, 'project': DPROJ, 'job': job6b}, t=180)
j = json.loads(r) if r.startswith('{') else {}
check('kill sin .pid: lo mata por el nombre del vigia', j.get('killed') is True and mc.es(j.get('output'), 'SK_JOB_TERMINADO_EL_TRABAJO_FMT') and mc.catalogo()['SF_JOB_NOMBRE_DEL_VIGIA'] in (j.get('output') or ''), r[:300])
_dl = time.time() + 10
while pid6b and mc.pid_vivo(pid6b) and time.time() < _dl:
    time.sleep(0.2)
check('kill sin .pid: el proceso ha muerto de verdad', pid6b > 0 and not mc.pid_vivo(pid6b), (pid6b, os.listdir(DEPLOY)))

# 7) sin AllowRemoteRun: remote-run RECHAZADO, install-runner permitido
r = call_off('delphi_paserver', {'command': 'remote-run', 'name': PROFILE, 'project': DPROJ})
check('sin AllowRemoteRun: remote-run rechazado', mc.rechazado(r) and mc.es(r, 'SR_PASERVER_RUN_DISABLED') and 'AllowRemoteRun' in r, r[:250])
r = call_off('delphi_paserver', {'command': 'platforms'})
check('sin AllowRemoteRun: el resto del tool intacto',
      isinstance(mc.como_json(r).get('platforms'), list), r[:150])
srv_off.mata()

# 8) RemoteRunProjects: lista blanca de proyectos ejecutables. En el modo
# local la lista llega por el ENTORNO. Aqui se escribia un settings.ini con
# [Workspace] (sin punto), seccion IGNORADA entera desde la v0.98: el check
# pasaba por la lista VACIA (fail closed), no por un proyecto que falta en
# una lista que nombra otros, que es lo que dice (medido 2026-09-26).
env_wl = dict(env); env_wl['DELPHI_MCP_REMOTE_RUN_PROJECTS'] = 'OtroProyecto'
srv_wl = mc.Stdio(EXE, env_wl, nombre='wl')
call_wl = srv_wl.call
r = call_wl('delphi_paserver', {'command': 'remote-run', 'name': PROFILE, 'project': DPROJ})
check('proyecto fuera de RemoteRunProjects rechazado', mc.rechazado(r) and mc.es(r, 'SR_REMOTERUN_PROJECT_DENIED_FMT') and 'RemoteRunProjects' in r, r[:250])
r = call_wl('delphi_workspace', {})
check('LibraryZone=1 por defecto: zona anunciada', 'readableExtra' in r and mc.es(r, 'SN_WS_READONLY_TERRITORY'), r[:200])
srv_wl.mata()

# 9) LibraryZone=0: la lectura se limita a los roots
env_lz = dict(env); env_lz['DELPHI_MCP_LIBRARY_ZONE'] = '0'
srv_lz = mc.Stdio(EXE, env_lz, nombre='lz')
call_lz = srv_lz.call
RTL = os.path.join(mc.raiz_ide(call), 'source', 'rtl', 'sys', 'System.SysUtils.pas')
r = call_lz('delphi_read', {'path': RTL, 'fromline': 1, 'toline': 2})
check('LibraryZone=0: la RTL deja de ser legible', mc.rechazado(r) and mc.es(r, 'SR_JAIL_FMT'), r[:200])
r = call_lz('delphi_workspace', {})
check('LibraryZone=0: se anuncia apagada y sin carpetas', mc.es(r, 'SN_WORKSPACE_LIBZONE_OFF') and '"readableExtra":[]' in r.replace(' ', ''), r[:300])
r = call_lz('delphi_read', {'path': SCRIPT, 'fromline': 1, 'toline': 1})
check('LibraryZone=0: el root sigue legible', not mc.fallo(r), r[:200])
srv_lz.mata()

# 9) un PAServer que no contesta (E0003): DENIED -algo se interpone- y no
#    INTERNAL -el servidor se rompio-, con que mirar (28-sep: tres
#    destinos apagados contestaban INTERNAL, tambien a desktop status)
def trabajos():
    """Los que lista jobs; None si no contesta su lista - una negativa no es "ninguno", y con [] en su lugar el
    check de abajo pasaba tambien con jobs negado (revisor de baterias de la 1.38)"""
    j = mc.como_json(call('delphi_paserver', {'command': 'jobs', 'name': PROFILE, 'project': DPROJ}, t=60)) or {}
    return j.get('jobs') if isinstance(j.get('jobs'), list) else None


SIN = os.path.join(SCRATCH, '_sin_paserver')
de_antes = trabajos()
open(SIN, 'w').write('x')
try:
    r = call('delphi_paserver', {'command': 'remote-run', 'name': PROFILE, 'project': DPROJ,
                                 'exe': PROJNAME + '.exe', 'timeoutms': 20000}, t=180)
finally:
    os.remove(SIN)
j = json.loads(r) if r.startswith('{') else {}
check('PAServer que no contesta: DENIED y que mirar (era INTERNAL)',
      mc.abre(j.get('error', ''), 'SR_REMOTERUN_PUT_FMT') and
      j.get('error', '').startswith('[RUN-010 DENIED]') and 'E0003' in j.get('error', ''),
      r[:300])
# ...y el trabajo que no llego a mandarse no queda en la lista de los que este servidor arranco (ROJO en la r13 de la
# 1.38: jobs lo listaba y su output daba RUN-018 con tres causas que no eran; el completo de Sonnet, 25-dic-2026)
check('PAServer que no contesta: el trabajo que no se mando no queda en jobs',
      de_antes is not None and trabajos() == de_antes, (de_antes, trabajos()))
# ...y desktop status contra ese destino: no alcanzable es SU respuesta (reachable=false, el
# motivo en hint, sin error), como en su gemela test-connection (test completo de Opus de la
# 1.22.0: DENIED)
open(SIN, 'w').write('x')
try:
    r = call('delphi_desktop', {'command': 'status', 'profile': PROFILE, 'project': DPROJ}, t=180)
finally:
    os.remove(SIN)
j = json.loads(r) if r.startswith('{') else {}
check('desktop status contra un PAServer que no contesta: reachable=false con el motivo, sin error',
      j.get('reachable') is False and 'error' not in j and 'E0003' in (j.get('hint') or ''), r[:300])
# desktop type con un salto de linea: salia RUN-026 nombrando un "Argument 3" que el agente nunca mando
# (revisor del paisaje de la 1.28, J10); en la 1.28 DESK-027 "una linea", y desde la 1.29 el salto viaja
# codificado y el nodo lo teclea como Intro: pasa la entrada y sigue hasta el nodo (aqui no hay nodo
# empaquetado: DESK-021, sin teclear nada en ESTA maquina). Lo que no viaja es un NUL: DESK-027, antes de nada
for texto in ('uno\ndos', 'uno\r\ndos\r'):
    r = call('delphi_desktop', {'command': 'type', 'profile': PROFILE, 'text': texto}, t=180)
    check('desktop type con salto %r: no se niega por el salto, llega a buscar el nodo (DESK-021)' % texto,
          mc.es(r, 'SR_ADBLINUX_NONODE') and not mc.es(r, 'SR_DESKTOP_TYPE_NUL') and 'Argument' not in r, r[:300])
r = call('delphi_desktop', {'command': 'type', 'profile': PROFILE, 'text': 'uno' + chr(0) + 'dos'}, t=180)
check('desktop type con un NUL: DESK-027 antes de nada, sin "Argument"',
      mc.es(r, 'SR_DESKTOP_TYPE_NUL') and 'Argument' not in r, r[:300])
# J19 del revisor del paisaje de la 1.28: en un destino Windows una cifra SOLA es su tecla (el nodo la pulsa,
# VK_0..VK_9) y el servidor la negaba; un numero de dos cifras sigue siendo un codigo de otro sistema. Sin nodo
# empaquetado aqui: la cifra llega a buscarlo (DESK-021), sin pulsar nada en ESTA maquina
r = call('delphi_desktop', {'command': 'key', 'profile': PROFILE, 'code': '5'}, t=180)
check('J19 key code=5 en Windows: pasa la validacion y llega a buscar el nodo (era DESK needcode)',
      mc.es(r, 'SR_ADBLINUX_NONODE') and not mc.es(r, 'SR_DESKTOP_NEEDCODE'), r[:300])
r = call('delphi_desktop', {'command': 'key', 'profile': PROFILE, 'code': '28'}, t=180)
check('J19 control: key code=28 en Windows sigue negado (un codigo evdev no es una tecla de Windows)',
      mc.es(r, 'SR_DESKTOP_NEEDCODE'), r[:300])
# R2 del revisor del paisaje de la 1.29: la puerta miraba solo el primer caracter; '+5', '$1B' o '-1' llegaban al
# nodo, que los leia como codigo virtual (el 5, un boton del raton)
for code in ('+5', '$1B', '-1'):
    r = call('delphi_desktop', {'command': 'key', 'profile': PROFILE, 'code': code}, t=180)
    check('R2 key code=%s en Windows: negado (no es una cifra sola ni un nombre)' % code,
          mc.es(r, 'SR_DESKTOP_NEEDCODE'), r[:300])
# R5: un texto de solo blancos se teclea como lo demas (se negaba con DESK-002); aqui llega a buscar el nodo
r = call('delphi_desktop', {'command': 'type', 'profile': PROFILE, 'text': '  '}, t=180)
check('R5 type de solo blancos: no se niega por vacio, llega a buscar el nodo (DESK-021)',
      mc.es(r, 'SR_ADBLINUX_NONODE') and not mc.es(r, 'SR_ADBLINUX_NEEDTEXT'), r[:300])

# ---- 2ab de la 1.18.2 (revisor, R1): una credencial de SOLO LECTURA no
# ejecuta. delphi_desktop screenshot/status con project= corre ESE proyecto en
# el destino (RemoteRun): el revisor lo midio con este montaje - Saluda.exe
# corrio con --readonly y la respuesta traia su salida. project= no es
# lectura: READ-002 a la entrada. El control: remote-run de paserver, negado
# igual con la misma credencial ----
srv_ro = mc.Stdio(EXE, dict(env), nombre='ro', args=('--readonly',))
try:
    r = srv_ro.call('delphi_paserver', {'command': 'remote-run', 'profile': PROFILE, 'project': DPROJ})
    check('ro: control - remote-run de paserver negado a la entrada (READ-002)',
          mc.es(r, 'SR_READ_ONLY_FMT'), r[:200])
    for args in ({'command': 'screenshot'}, {'command': 'status'}, {}):
        args.update({'profile': PROFILE, 'project': DPROJ})
        r = srv_ro.call('delphi_desktop', args, t=180)
        check('ro: desktop %s con project= NO ejecuta el proyecto: READ-002 a la entrada (2ab, R1)'
              % (args.get('command') or 'sin command'),
              mc.es(r, 'SR_READ_ONLY_FMT') and 'project=' in r and 'nodeOutput' not in r, r[:250])
finally:
    srv_ro.mata()

# ---- La identidad de remote-run (Fable, revision de la 1.22.2; David: "si, tiene razon Fable"): kill y output solo
# con un jobId que ESTE servidor emitio para ese perfil y proyecto (valia cualquier id con el alfabeto bueno);
# exe= solo el binario del proyecto o lo que su .deployproj despliega (valia cualquier fichero de la carpeta del
# destino); y el deploy por la MISMA lista que remote-run (un homonimo pisaba la carpeta del permitido) ----
for cmd in ('kill', 'output'):
    r = call('delphi_paserver', {'command': cmd, 'name': PROFILE, 'project': DPROJ,
                                 'job': mc.TRABAJO_AJENO}, t=120)
    check('ID1 %s con un jobId que este servidor no emitio: RUN-021 (ROJO contra r1222m: valia el alfabeto)' % cmd,
          mc.es(r, 'SR_REMOTERUN_JOB_AJENO_FMT'), r[:300])
# ---- D32 de la 1.29.3: RUN-021 y RUN-001 acaban con los trabajos que SI valen para ese perfil y proyecto, los
# ultimos cinco del mas antiguo al mas nuevo (tras compactar, Hermes invento un id y lo repitio con kill; antes
# probo command=jobs y command=list buscando la lista). ROJOS contra el build sin D32: la negativa acababa en
# "Nothing was stopped or read." ----
r = call('delphi_paserver', {'command': 'remote-run', 'name': PROFILE, 'project': DPROJ, 'exe': PROJNAME + '.exe',
                             'args': '"%s"' % SCRIPT.replace(chr(92), '/'), 'timeoutms': 30000}, t=180)
D32_ULTIMO = (json.loads(r) if r.startswith('{') else {}).get('jobId') or ''
check('D32 preparacion: un remote-run de este perfil y proyecto da su jobId', bool(D32_ULTIMO), r[:300])
D32_LISTA = _re.compile(mc.patron_de_formato('SF_REMOTERUN_TRABAJOS_FMT'))
D32_NINGUNO = mc.trozos_de_formato('SF_REMOTERUN_NINGUN_TRABAJO')[0].strip()


def d32_ids(err):
    m = D32_LISTA.search(err)
    return m.group(1).split(', ') if m else []


for cmd in ('kill', 'output'):
    r = call('delphi_paserver', {'command': cmd, 'name': PROFILE, 'project': DPROJ,
                                 'job': mc.TRABAJO_AJENO}, t=120)
    err = mc.como_json(r).get('error', '')
    ids = d32_ids(err)
    check('D32 %s con un id que no dio: RUN-021 y los que SI valen, como mucho cinco y el ultimo el mas nuevo' % cmd,
          mc.es(err, 'SR_REMOTERUN_JOB_AJENO_FMT') and ids[-1:] == [D32_ULTIMO] and len(ids) <= 5
          and ids == sorted(ids) and all(_re.fullmatch(mc.SELLO_UNICO_PATRON, i) for i in ids)
          and mc.TRABAJO_AJENO not in ids, err[:600])
r = call('delphi_paserver', {'command': 'output', 'name': PROFILE, 'project': DPROJ, 'job': '..\\x'})
err = mc.como_json(r).get('error', '')
check('D32 output con un id mal formado: RUN-001 y la misma lista', mc.es(err, 'SR_REMOTERUN_BADJOB')
      and d32_ids(err)[-1:] == [D32_ULTIMO], err[:600])
# ...y kill/output SIN job (PAS-002): Hermes, 18-nov, output con out= y kill sin job (la lista la daba solo el
# primer remote-run)
for cmd in ('kill', 'output'):
    r = call('delphi_paserver', {'command': cmd, 'name': PROFILE, 'project': DPROJ}, t=120)
    check('D32 %s sin job: PAS-002 y la misma lista de los que SI valen' % cmd,
          mc.es(r, 'SR_PASERVER_JOB_NEEDS_FMT') and d32_ids(r)[-1:] == [D32_ULTIMO], r[:600])
# control: el id de ESTE perfil pedido con OTRO perfil del mismo proyecto sigue siendo RUN-021, y la lista de ese
# otro perfil no lo trae (el mismo dueno que juzga TrabajoNuestro: perfil y proyecto)
r = call('delphi_paserver', {'command': 'output', 'name': PERFIL_LINUX, 'project': DPROJ, 'job': D32_ULTIMO}, t=120)
err = mc.como_json(r).get('error', '')
check('D32 control: con otro perfil, RUN-021 y su lista sin el trabajo de este',
      mc.es(err, 'SR_REMOTERUN_JOB_AJENO_FMT') and D32_ULTIMO not in d32_ids(err)
      and (bool(d32_ids(err)) or D32_NINGUNO in err), err[:600])
srv_d32 = mc.Stdio(EXE, dict(env), nombre='d32')
try:
    r = srv_d32.call('delphi_paserver', {'command': 'kill', 'name': PROFILE, 'project': DPROJ, 'job': D32_ULTIMO},
                     t=120)
    err = mc.como_json(r).get('error', '')
    check('D32 un servidor recien arrancado: RUN-021 y que no ha arrancado ninguno (un servidor solo sabe los suyos)',
          mc.es(err, 'SR_REMOTERUN_JOB_AJENO_FMT') and D32_NINGUNO in err and not d32_ids(err), err[:600])
finally:
    srv_d32.mata()
OTRO = os.path.join(DEPLOY, 'otro.exe')
shutil.copy(APP, OTRO)
r = call('delphi_paserver', {'command': 'remote-run', 'name': PROFILE, 'project': DPROJ, 'exe': 'otro.exe',
                             'args': '"%s"' % SCRIPT.replace(chr(92), '/'), 'timeoutms': 30000}, t=180)
check('ID2 exe= de un nativo de la carpeta que el proyecto no despliega: PAS-063 y nada ejecutado (ROJO: corria)',
      mc.es(r, 'SR_PASERVER_RUN_EXE_NO_DESPLEGADO_FMT') and 'hola desde el target' not in r, r[:300])
ODIR = os.path.join(BASE, 'otro')
call('delphi_create', {'kind': 'project-console', 'name': 'Otro', 'dir': ODIR})
r = call('delphi_build', {'project': os.path.join(ODIR, 'Otro.dproj'), 'platform': 'Win64', 'target': 'Deploy',
                          'profile': PROFILE}, t=600)
check('ID3 deploy de un proyecto que RemoteRunProjects no lista: RUN-007, sin compilar ni desplegar (ROJO: el '
      'deploy no miraba la lista)', mc.es(r, 'SR_REMOTERUN_PROJECT_DENIED_FMT') and 'Otro' in r, r[:300])
# D32: la lista de trabajos va DETRAS de la puerta de ejecucion remota; kill sin job de un proyecto que no puede
# ejecutar recibe la puerta (RUN-007) y ninguna lista (antes de D32, PAS-002: la falta del job iba antes)
r = call('delphi_paserver', {'command': 'kill', 'name': PROFILE, 'project': os.path.join(ODIR, 'Otro.dproj')}, t=120)
check('D32 control: kill sin job de un proyecto que no puede ejecutar: la puerta (RUN-007) y sin lista de trabajos',
      mc.es(r, 'SR_REMOTERUN_PROJECT_DENIED_FMT') and not d32_ids(r) and D32_NINGUNO not in r, r[:400])

# ---- ID4, la pieza de los nombres: las entradas de RemoteRunProjects son RUTAS. Un NOMBRE a secas casaba con
# cualquier proyecto de ese nombre y un homonimo de otra carpeta desplegaba encima del permitido; ahora no autoriza
# nada (RUN-022 dice que ruta escribir). La ruta con su .dpr, o sin extension, es el mismo proyecto (el ejemplo del
# settings lo prometia y la ruta se comparaba exacta). Y el nodo de escritorio sigue por su NOMBRE, que es nuestro:
# un McpDesktopNode.dproj del agente no pasa por ese permiso ----
def ejecuta(lista, proyecto):
    e = dict(env); e['DELPHI_MCP_REMOTE_RUN_PROJECTS'] = lista
    s = mc.Stdio(EXE, e, nombre='id4')
    try:
        return s.call('delphi_paserver', {'command': 'remote-run', 'name': PROFILE, 'project': proyecto,
                                          'exe': PROJNAME + '.exe', 'args': '"%s"' % SCRIPT.replace(chr(92), '/'),
                                          'timeoutms': 30000}, t=180)
    finally:
        s.mata()


r = ejecuta(PROJNAME, DPROJ)
check('ID4 una entrada a secas con el nombre del proyecto no autoriza: RUN-022 con la ruta a escribir y nada '
      'ejecutado (ROJO contra r1222o: el nombre bastaba)',
      mc.es(r, 'SR_REMOTERUN_ENTRADA_A_SECAS_FMT') and PROJNAME + '.dproj' in r and 'hola desde el target' not in r,
      r[:300])
HOMO = os.path.join(BASE, 'homonimo'); os.makedirs(HOMO, exist_ok=True)
DHOMO = os.path.join(HOMO, PROJNAME + '.dproj'); open(DHOMO, 'w', encoding='utf-8').write('<Project/>')
r = ejecuta(DPROJ, DHOMO)
check('ID4 un homonimo de otra carpeta, con la lista en la RUTA del permitido: RUN-007 y nada ejecutado',
      mc.es(r, 'SR_REMOTERUN_PROJECT_DENIED_FMT') and 'hola desde el target' not in r, r[:300])
for etiqueta, entrada in (('su .dpr', DPROJ[:-6] + '.dpr'), ('sin extension', DPROJ[:-6])):
    r = ejecuta(entrada, DPROJ)
    check('ID4 la ruta del proyecto por %s es el mismo proyecto: pasa la lista y corre (ROJO: se comparaba exacta)'
          % etiqueta, 'hola desde el target' in r, r[:300])
NODO = os.path.join(BASE, 'nodo'); os.makedirs(NODO, exist_ok=True)
DNODO = os.path.join(NODO, 'McpDesktopNode.dproj'); open(DNODO, 'w', encoding='utf-8').write('<Project/>')
r = ejecuta('McpDesktopNode', DNODO)
check('ID4 un McpDesktopNode.dproj del agente no pasa por el permiso del nodo: RUN-022 (ROJO: el nombre del nodo '
      'autorizaba su homonimo)', mc.es(r, 'SR_REMOTERUN_ENTRADA_A_SECAS_FMT'), r[:300])
# ID5 (quinta ronda de Fable): la lista compara sin extension, y un hermano del .dproj con OTRA (Saluda.txt) casaba con
# el proyecto permitido; lo que autoriza es un proyecto
TXT = os.path.join(PRJDIR, PROJNAME + '.txt')
open(TXT, 'w', encoding='utf-8').write('no soy un proyecto')
r = ejecuta(DPROJ, TXT)
check('ID5 un hermano del .dproj con otra extension (Saluda.txt) no pasa por el proyecto: CFG-033 y nada ejecutado '
      '(ROJO contra r1222t: casaba sin extension)',
      mc.es(r, 'SR_UNIT_PROJECT_EXT_FMT') and 'hola desde el target' not in r, r[:300])
# ID6 (A8 de la depuracion, R12 de Fable): el perfil tecleado con otras mayusculas sigue con SU nombre, el del .profile
# del IDE - el que usa el build al desplegar -; seguia con lo tecleado
r = call('delphi_paserver', {'command': 'remote-run', 'name': PROFILE.upper(), 'project': DPROJ,
                             'exe': PROJNAME + '.exe', 'args': '"%s"' % SCRIPT.replace(chr(92), '/'),
                             'timeoutms': 30000}, t=180)
j = json.loads(r) if r.startswith('{') else {}
check('ID6 profile=%s tecleado sigue como %s, el nombre del IDE (ROJO contra r1222u: seguia con lo tecleado)'
      % (PROFILE.upper(), PROFILE), j.get('profile') == PROFILE and 'hola desde el target' in r, r[:300])

# ---- A4 del revisor del paisaje de la 1.27: el nombre del exe= lo juzga EL juez del destino
# (Lsp.Dproj.MismoNombreEnElDestino), el del sitio del manifiesto. En Linux Tool y tool son dos ficheros: exe=saluda y
# exe=eco pasaban (SameText/MatchText siempre) y se ejecutaba un fichero que el proyecto no despliega ----
# Con el script como argumento: si el juez falla, lo que corre (aqui el gemelo Win64 del lanzador, y NTFS si encuentra
# Saluda.exe por saluda) acaba solo. Sin el, la roja dejo un python esperando su entrada que tenia la carpeta abierta
for exe_l, que in (('saluda', 'el binario del proyecto (Saluda)'), ('eco', 'lo que su .deployproj despliega (Eco)')):
    r = call('delphi_paserver', {'command': 'remote-run', 'name': PERFIL_LINUX, 'project': DPROJ, 'exe': exe_l,
                                 'args': '"%s"' % SCRIPT.replace(chr(92), '/'), 'timeoutms': 20000}, t=180)
    check('A4 exe=%s en un destino Linux, con otras mayusculas que %s: PAS-063, nada ejecutado (ROJA contra '
          'c582da0: pasaba)' % (exe_l, que), mc.es(r, 'SR_PASERVER_RUN_EXE_NO_DESPLEGADO_FMT'), r[:300])
r = call('delphi_paserver', {'command': 'remote-run', 'name': PERFIL_LINUX, 'project': DPROJ, 'exe': 'Eco',
                             'args': '"%s"' % SCRIPT.replace(chr(92), '/'), 'timeoutms': 20000}, t=180)
check('A4 control: exe=Eco, con las mayusculas que despliega, pasa el juez en Linux',
      not mc.es(r, 'SR_PASERVER_RUN_EXE_NO_DESPLEGADO_FMT'), r[:300])
r = call('delphi_paserver', {'command': 'remote-run', 'name': PROFILE, 'project': DPROJ,
                             'exe': PROJNAME.lower() + '.exe', 'args': '"%s"' % SCRIPT.replace(chr(92), '/'),
                             'timeoutms': 30000}, t=180)
check('A4 control: en Windows exe=%s es el mismo fichero que %s.exe (como lo compara NTFS): pasa y corre'
      % (PROJNAME.lower() + '.exe', PROJNAME), 'hola desde el target' in r, r[:300])

# ---- C1/E1 del revisor del paisaje de la 1.35: el juez de exe= nombraba el binario del proyecto con el nombrador de
# NUESTROS binarios (BinarioDelDestino: el nombre + .exe o nada), mientras el exe por defecto usa EL del proyecto
# (NombreDelBinario, con su OutputExt; J18 de la 1.28 arreglo solo ese lado). Con OutputExt=bin en Linux64 el binario
# es Saluda.bin: exe=Saluda pasaba (no se despliega) y exe=Saluda.bin se negaba (es el suyo) ----
open(DPROJ, 'w', encoding='utf-8').write(
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">\n'
    '    <PropertyGroup><OutputExt>bin</OutputExt></PropertyGroup>\n</Project>\n')
try:
    r1 = call('delphi_paserver', {'command': 'remote-run', 'name': PERFIL_LINUX, 'project': DPROJ, 'exe': PROJNAME,
                                  'args': '"%s"' % SCRIPT.replace(chr(92), '/'), 'timeoutms': 20000}, t=180)
    r2 = call('delphi_paserver', {'command': 'remote-run', 'name': PERFIL_LINUX, 'project': DPROJ,
                                  'exe': PROJNAME + '.bin', 'args': '"%s"' % SCRIPT.replace(chr(92), '/'),
                                  'timeoutms': 20000}, t=180)
    check('C1 con OutputExt=bin en Linux64, exe=%s (no es su binario ni se despliega): PAS-063; exe=%s.bin (su binario): '
          'pasa el juez (ROJA contra 78a0b9d2: al reves)' % (PROJNAME, PROJNAME),
          mc.es(r1, 'SR_PASERVER_RUN_EXE_NO_DESPLEGADO_FMT') and mc.no_es(r2, 'SR_PASERVER_RUN_EXE_NO_DESPLEGADO_FMT'),
          (r1[:300], r2[:300]))
finally:
    open(DPROJ, 'w', encoding='utf-8').write('<Project/>')

# ---- D14 de la 1.29.3 (A6): en un destino Linux o macOS, un codigo de 129 a 192 es como el lanzador da un programa
# muerto por una senal (128 + su numero, McpRunJob: Codigo := JOB_RC_SENAL_BASE + (Estado and $7F), NodeProtocolo.inc); el 139 solo no lo decia (Hermes,
# 17-nov, con la salida cortada). Aqui el destino "Linux" es el gemelo Win64 del lanzador con un programa que SALE con
# 139: la nota lo dice con su "a no ser que el programa lo devolviera el mismo" ----
ECO = os.path.join(DEPLOY, 'Eco')
if not os.path.exists(ECO):
    shutil.copy(APP, ECO)
SIG = os.path.join(DEPLOY, 'sale139.py')
open(SIG, 'w', encoding='utf-8').write('import sys\nprint("antes de la senal", flush=True)\nsys.exit(139)\n')
r = call('delphi_paserver', {'command': 'remote-run', 'name': PERFIL_LINUX, 'project': DPROJ, 'exe': 'Eco',
                             'args': '"%s"' % SIG.replace(chr(92), '/'), 'timeoutms': 20000}, t=180)
j = mc.como_json(r)
check('A6 destino Linux, exitCode 139: signalNote RUN-036 con la senal 11 (ROJO sin A6: el codigo solo)',
      j.get('exitCode') == 139 and mc.es(j.get('signalNote') or '', 'SN_REMOTERUN_SENAL_FMT')
      and 'signal 11' in (j.get('signalNote') or ''), r[:400])
r = call('delphi_paserver', {'command': 'remote-run', 'name': PROFILE, 'project': DPROJ, 'exe': PROJNAME + '.exe',
                             'args': '"%s"' % SIG.replace(chr(92), '/'), 'timeoutms': 30000}, t=180)
j = mc.como_json(r)
check('A6 control: el mismo 139 en un destino Windows no lleva signalNote (alli es el codigo del programa)',
      j.get('exitCode') == 139 and 'signalNote' not in j, r[:400])

srv.mata()
mc.fin('remote-run')
