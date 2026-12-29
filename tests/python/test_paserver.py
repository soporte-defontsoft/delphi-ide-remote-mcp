"""E2E battery for delphi_paserver over MCP stdio - the network half (v0.32).

Covers: the three read commands, the gate's argument vetting (name, host,
port, platform, password), add-profile writing a REAL profile via paclient
--local (password encrypted, never plaintext on disk), test-connection in its
two forms (profile handshake / raw TCP probe), read-only refusal of the write
commands, and the log masker (a password in the request body never reaches
the stderr log).

Usage:  python tests/python/test_paserver.py [path-to-DelphiLspMcp.exe]
Exit code 0 = all green. Creates ONE throwaway profile (mcp-e2e-paserver) in
%APPDATA%\\Embarcadero\\BDS\\<ver>\\ and deletes it at the end. The gate
block runs against a server whose paclient is a FAKE (DELPHI_MCP_PACLIENT)
that only leaves a marker: had the gate failed, its bad names would have
become REAL profiles, and paclient writes to the real profile folder whatever
APPDATA says (measured 9-oct-2026: Location: ...\\Roaming\\...). Point 7.2 of
the 1.18.0 list, the rule of the destructive mutant.
"""
import atexit, json, time, os, re, socket, glob, threading
import mcp_cliente as mc
from mcp_cliente import check

# su carpeta: la jaula (antes era la carpeta tests/ del repo) y su PROPIA
# copia del servidor (antes corria el compilado en su sitio)
BASE = mc.carpeta('paserver')
EXE = mc.copia_exe(os.path.join(BASE, 'srv'))

PROF_NAME = 'mcp-e2e-paserver'
PROF_PASSWORD = 'dummySecretE2E123'
# I1 de la cierre (1.28): un SEGUNDO perfil al mismo host:puerto, para el aviso de duplicado de add-profile (lee
# los perfiles listados por EL lector, LeeCamposDePerfil); real como el primero, y cleanup_profile lo recoge
PROF_DUP = 'mcp-e2e-paserver-dup'
# F1-11 (1.29): un TERCERO, sin puerto, al 64211: el aviso compara el NUMERO (el .profile sin Profile_port es el
# 64211 por defecto, PuertoDelPerfil), no el texto crudo; cleanup_profile tambien lo recoge
PROF_SIN_PUERTO = 'mcp-e2e-paserver-sinpuerto'
# el .profile SIN plataforma del reseat (A4 de la depuracion de la 1.23): vive en un APPDATA de prueba, pero el
# asiento que un build escribiera iria al registro del IDE, y cleanup_profile lo borra
SIN_PLAT = 'mcp-e2e-sinplataforma'
# nothing must be listening here (refused fast = the failure path we want):
# un puerto recien soltado, no uno fijo que otro proceso pueda tener abierto
DEAD_PORT = str(mc.puerto_libre())
# el paclient FALSO del bloque de la puerta: solo deja un centinela y sale con
# 1 (sin perfil, sin red). Si un argumento malo pasara la puerta, se veria
# aqui en vez de nacer un perfil de verdad
CENTINELA = os.path.join(BASE, 'paclient-llamado.txt')
PACLIENT_FALSO = os.path.join(mc.fuera_de_la_jaula('paserver'), 'paclient-falso.cmd')  # fuera de la jaula (1.27)
with open(PACLIENT_FALSO, 'w', newline='') as _f:
    _f.write('@echo off\r\necho llamado>> "%s"\r\nexit /b 1\r\n' % CENTINELA)


def profile_files(nombre=PROF_NAME):
    base = os.path.join(os.environ['APPDATA'], 'Embarcadero', 'BDS')
    return glob.glob(os.path.join(base, '*', nombre + '.profile'))


def profile_seats(nombre=PROF_NAME):
    """Asientos del perfil de prueba en el registro del IDE.

    Desde v0.98 add-profile no solo escribe el .profile: tambien siembra
    RemoteProfiles (la clave de la que el IDE saca SU lista al arrancar). Si
    la bateria no lo borra, cada pasada le deja al operador un perfil
    fantasma en el Connection Profile Manager - medido en vivo el 19-sep.
    """
    import winreg
    base = r'Software\Embarcadero\BDS'
    encontrados = []
    try:
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, base) as k:
            i = 0
            while True:
                try:
                    ver = winreg.EnumKey(k, i)
                except OSError:
                    break
                i += 1
                sub = base + '\\' + ver + '\\RemoteProfiles\\' + nombre
                try:
                    winreg.OpenKey(winreg.HKEY_CURRENT_USER, sub).Close()
                    encontrados.append(sub)
                except OSError:
                    pass
    except OSError:
        pass
    return encontrados


def cleanup_profile():
    import winreg
    for f in profile_files() + profile_files(PROF_DUP) + profile_files(PROF_SIN_PUERTO):
        try:
            os.remove(f)
        except OSError:
            pass
    for sub in profile_seats() + profile_seats(SIN_PLAT) + profile_seats(PROF_DUP) + profile_seats(PROF_SIN_PUERTO):
        try:
            winreg.DeleteKey(winreg.HKEY_CURRENT_USER, sub)
        except OSError:
            pass


def Server(extra_args=(), paclient=None):
    """One stdio MCP server process with its stderr captured (srv.errores)
    for the log checks. paclient: the one it launches (a fake for the gate
    block); None = the real one of the install."""
    # Since v0.64 naming a host by hand (add-profile / the raw probe) needs
    # the operator's allowlist: writing a profile to any host and then
    # "testing" it was a port scanner. This battery exercises the MECHANISM
    # against loopback, so it opts into loopback the way the guard battery
    # opts into execution.
    env = mc.entorno({'DELPHI_MCP_ROOTS': BASE,  # v0.98: sin jaula = solo lectura
                      'DELPHI_MCP_REMOTE_HOSTS': '127.0.0.1,localhost'})
    if paclient:
        env['DELPHI_MCP_PACLIENT'] = paclient
    return mc.Stdio(EXE, env, nombre='paserver-battery', args=extra_args, lee_stderr=True)


cleanup_profile()
# el perfil vive FUERA de su carpeta (APPDATA y el registro del IDE): se
# recoge al salir pase lo que pase, no solo si la bateria llega al final
atexit.register(cleanup_profile)
srv = Server()

# --- the three read commands still answer (regression) ---
out = srv.call('delphi_paserver', {"command": "platforms"})
try:
    d = json.loads(out)
    check('platforms: JSON con lista', isinstance(d.get('platforms'), list), out[:150])
    # la version del Delphi UNA vez arriba: iba en cada plataforma, la misma
    # en las trece (censo de respuestas de la 1.15.0)
    check('platforms: delphiVersion una vez arriba, ninguna plataforma la repite',
          bool(d.get('delphiVersion')) and bool(d.get('platforms'))
          and not any('delphiVersion' in p for p in d['platforms']), out[:200])
except Exception:
    check('platforms: parsea', False, out[:200])

out = srv.call('delphi_paserver', {"command": "packages"})
check('packages: lista el PAServer de Linux', 'LinuxPAServer' in out, out[:200])
_pk = mc.como_json(out)
check('packages: delphiVersion una vez arriba, ningun instalador la repite',
      bool(_pk.get('delphiVersion')) and bool(mc.ficheros(_pk, 'packages'))
      and not any('delphiVersion' in p for p in mc.ficheros(_pk, 'packages')), out[:200])
check('packages: el hint de Linux avisa del bucle de stdin y del passfile',
      mc.es(out, 'SN_PAS_LINUX_FETCH_TAR_FMT') and 'sleep infinity' in out
      and '-password' in out and 'passfile' in out,
      out[:400])

out = srv.call('delphi_paserver', {"command": "profiles"})
try:
    d = json.loads(out)
    check('profiles: JSON con lista', isinstance(d.get('profiles'), list), out[:150])
except Exception:
    check('profiles: parsea', False, out[:200])

# --- dispatcher: unknown command names the new ones ---
out = srv.call('delphi_paserver', {"command": "nonsense"})
check('command invalido: menciona add-profile, test-connection y get-sdk',
      mc.es(out, 'SR_PASERVER_CMD') and 'add-profile' in out
      and 'test-connection' in out and 'get-sdk' in out,
      out[:200])

# --- get-sdk: functional validation (the happy path needs a live PAServer,
# exercised in the field; here the refusal paths and the gate) ---
out = srv.call('delphi_paserver', {"command": "get-sdk"})
check('get-sdk sin name: rechazo con camino',
      mc.abre(out, 'SR_PASERVER_NEED_NAME') and mc.resultado(out) == 'INVALID_PARAM' and
      'command=profiles' in out, out[:250])
out = srv.call('delphi_paserver', {"command": "get-sdk", "name": "no-such-profile"})
check('get-sdk perfil inexistente: rechazado',
      mc.rechazado(out) and mc.es(out, 'SR_PASERVER_NO_PROFILE_FMT') and 'no-such-profile' in out,
      out[:250])

# --- gate vetting (argument filter, BOTH access levels) ---
# contra un servidor con el paclient FALSO: un argumento que pasara la puerta
# llegaria al falso (el centinela), nunca al de verdad
puerta = Server(paclient=PACLIENT_FALSO)
out = puerta.call('delphi_paserver', {"command": "add-profile", "name": "bad name!",
                                   "host": "127.0.0.1", "password": "x"})
check('gate: nombre con espacio/simbolo rechazado',
      mc.rechazado(out) and mc.es(out, 'SR_PASERVER_NAME_FMT'), out[:200])

out = puerta.call('delphi_paserver', {"command": "add-profile", "name": PROF_NAME,
                                   "host": "127.0.0.1; rm -rf /", "password": "x"})
check('gate: host con metacaracteres rechazado',
      mc.rechazado(out) and mc.es(out, 'SR_PASERVER_HOST_FMT') and 'host' in out, out[:200])

out = puerta.call('delphi_paserver', {"command": "add-profile", "name": PROF_NAME,
                                   "host": "127.0.0.1", "port": "99999", "password": "x"})
check('gate: puerto fuera de rango rechazado',
      mc.rechazado(out) and mc.es(out, 'SR_PASERVER_PORT_FMT'), out[:200])

out = puerta.call('delphi_paserver', {"command": "add-profile", "name": PROF_NAME,
                                   "host": "127.0.0.1", "platform": "Commodore64", "password": "x"})
check('gate: plataforma desconocida rechazada',
      mc.rechazado(out) and mc.es(out, 'SR_PASERVER_PLATFORM_FMT') and 'paclient' in out,
      out[:200])

# C4 del cierre (1.28): un caracter que la comparacion del LOCALE iguala a uno ASCII en el mismo sitio (U+02E3,
# la x volada: 'Linu' + U+02E3 + '64'; de 6 a 15 asi por plataforma, medido con CompareString) pasaba la puerta
# (MatchText: AnsiSameText, que iguala las longitudes y luego pregunta al locale) y add-profile no encontraba la
# plataforma (SameText, ordinal): el perfil nacia con la de por defecto en vez de negarse. Un caracter de mas
# (U+00AD, el guion blando) NO pasaba: la RTL compara antes las longitudes (medido). ROJA contra e1d16de: el
# falso se llamaba (el centinela de abajo lo dice tambien)
out = puerta.call('delphi_paserver', {"command": "add-profile", "name": PROF_NAME, "host": "127.0.0.1",
                                   "platform": 'Linu' + chr(0x2E3) + '64', "password": "x"})
check('gate: una plataforma con un caracter que el locale iguala a una letra (U+02E3) se rechaza, no se toma '
      'la de por defecto', mc.rechazado(out) and mc.es(out, 'SR_PASERVER_PLATFORM_FMT'), out[:200])

out = puerta.call('delphi_paserver', {"command": "add-profile", "name": PROF_NAME,
                                   "host": "127.0.0.1", "password": 'has"quote'})
check('gate: password con comillas rechazada',
      mc.rechazado(out) and mc.es(out, 'SR_PASERVER_PASSWORD_FMT') and 'password' in out, out[:200])
# B7 del revisor del paisaje de la 1.27: PAS-019 dice CUAL no llega, como TEST-037 (CaracterQueNoLlega), y la
# contrasena no se repite (ROJA contra c582da0: no lo decia)
check('gate: PAS-019 nombra el caracter (U+0022) y no repite la contrasena',
      'U+0022' in out and 'has"quote' not in out, out[:200])

# --- add-profile: functional validation of required params ---
out = puerta.call('delphi_paserver', {"command": "add-profile", "host": "127.0.0.1",
                                   "password": "x"})
check('add-profile sin profile: pide profile (se llama asi desde la 1.17.0, como en delphi_build)',
      mc.rechazado(out) and mc.es(out, 'SR_PASERVER_NEED_FMT') and '"profile"' in out, out[:200])

out = puerta.call('delphi_paserver', {"command": "add-profile", "name": PROF_NAME,
                                   "host": "127.0.0.1"})
check('add-profile sin password: pide password',
      mc.rechazado(out) and mc.es(out, 'SR_PASERVER_NEED_FMT') and '"password"' in out,
      out[:200])
check('gate: ningun argumento malo llego a paclient (el falso no se llamo)',
      not os.path.exists(CENTINELA), open(CENTINELA).read() if os.path.exists(CENTINELA) else '')
# control: el falso ESTA conectado - con argumentos buenos si se llama (sin
# esto, el check de arriba podria pasar sin medir nada)
out = puerta.call('delphi_paserver', {"command": "add-profile", "name": PROF_NAME,
                                      "host": "127.0.0.1", "port": DEAD_PORT,
                                      "password": "x", "platform": "Linux64"}, t=60)
check('gate (control): con argumentos buenos el paclient falso SI se llama',
      os.path.exists(CENTINELA), out[:200])
# T10 del informe8 de la 1.23 (I19 de la cierre, 1.28): remote-run aceptaba job y no lo leia (solo kill y output lo
# usan): el agente creia haberlo pasado. Ahora PAS-051 dice con que comandos va. ROJA contra 52a9a47 (medida en
# produccion: contestaba del perfil, PAS-053, y el job ni se nombraba)
out = puerta.call('delphi_paserver', {"command": "remote-run", "profile": "no-existe", "job": "123",
                                      "project": os.path.join(BASE, 'NoHay', 'NoHay.dproj')})
check('T10 remote-run con job: PAS-051 (job va con kill y output), no se ignora callado',
      mc.rechazado(out) and mc.es(out, 'SR_PASERVER_NO_VA_CON_COMANDO_FMT') and '"job"' in out, out[:300])
puerta.cierra()

# --- add-profile happy path: real profile written by paclient --local ---
out = srv.call('delphi_paserver', {"command": "add-profile", "name": PROF_NAME,
                                   "host": "127.0.0.1", "port": DEAD_PORT,
                                   "password": PROF_PASSWORD, "platform": "Linux64"},
               t=60)
# With the IDE open on the server, paclient CANNOT save profiles (W0013 with
# exit 0; the server now answers a clear refusal naming bds.exe). A human may
# be working - the whole profile-dependent block degrades to SKIP.
# (revisor de baterias, 18-oct-2026) por SU negativa (PAS-029), no por la
# palabra: cualquier respuesta que nombrara bds.exe saltaba los 9 checks
ide_open = mc.es(out, 'SR_PASERVER_IDE_OPEN')
if ide_open:
    print('SKIP bloque de perfil real: el IDE esta abierto en este servidor '
          '(paclient no puede guardar perfiles; el server lo explica)')
if not ide_open:
    try:
        d = json.loads(out)
        check('add-profile: responde JSON con profile/platform',
              d.get('profile') == PROF_NAME and d.get('platform') == 'Linux64', out[:250])
        check('add-profile: note guia el siguiente paso',
              mc.es(d.get('note', ''), 'SN_PASERVER_PROFILE_OK')
              and 'test-connection' in d.get('note', ''), out[:250])
        # I1 de la cierre (1.28): la contrasena cifrada del perfil que paclient acaba de escribir se lee por EL
        # lector de un perfil listado (LeeCamposDePerfil; se leia a mano) y el asiento del IDE se escribe con ella
        check('I1 add-profile: el asiento del IDE se escribe (ideRegistered, sin ideSeatError)',
              d.get('ideRegistered') is True and 'ideSeatError' not in d, out[:400])
        check('add-profile sin otro perfil a ese host:puerto: sin aviso de duplicado', 'warning' not in d, out[:400])
    except Exception:
        check('add-profile: parsea', False, out[:300])

    files = profile_files()
    check('add-profile: el .profile existe en APPDATA', len(files) == 1, files)
    if files:
        content = open(files[0], encoding='utf-8-sig').read()
        check('add-profile: password CIFRADA (no plaintext)',
              PROF_PASSWORD not in content and 'Profile_password' in content, content[:300])
        check('add-profile: host y puerto en el perfil',
              '127.0.0.1' in content and DEAD_PORT in content, content[:300])

    # --- profiles now lists it ---
    out = srv.call('delphi_paserver', {"command": "profiles"})
    check('profiles: lista el perfil nuevo', PROF_NAME in out, out[:200])

    # I1 de la cierre (1.28): un segundo perfil al MISMO host:puerto se crea, pero avisando de cual ya apunta ahi;
    # los perfiles listados se leen por EL lector (LeeCamposDePerfil; se leian a mano)
    out = srv.call('delphi_paserver', {"command": "add-profile", "name": PROF_DUP,
                                       "host": "127.0.0.1", "port": DEAD_PORT,
                                       "password": "x", "platform": "Linux64"}, t=60)
    d_dup = mc.como_json(out)
    check('I1 add-profile al mismo host:puerto: se crea y avisa del perfil que ya apunta ahi',
          d_dup.get('profile') == PROF_DUP and mc.es(d_dup.get('warning', ''), 'SN_PASERVER_DUP_HOST_FMT')
          and PROF_NAME in d_dup.get('warning', ''), out[:400])
    # F1-11: el .profile de PROF_DUP sin su Profile_port (el IDE lo lee como el 64211) y uno nuevo al 64211. En
    # localhost: en 127.0.0.1:64211 el IDE de esta maquina ya tiene uno de verdad (windows-local, medido el 8-nov), y
    # el aviso lo citaba a el; en localhost no hay ninguno, y el aviso solo puede salir del de la prueba
    _dup = profile_files(PROF_DUP)
    if _dup:
        # por bytes: el resto del fichero (su BOM, sus saltos) se queda como lo escribio paclient
        _b = open(_dup[0], 'rb').read()
        _b = re.sub(rb'[ \t]*<Profile_port>[^<]*</Profile_port>\r?\n?', b'', _b)
        open(_dup[0], 'wb').write(re.sub(rb'<Profile_host>[^<]*</Profile_host>', b'<Profile_host>localhost</Profile_host>', _b))
    out = srv.call('delphi_paserver', {"command": "add-profile", "name": PROF_SIN_PUERTO,
                                       "host": "localhost", "password": "x", "platform": "Linux64"}, t=60)
    d_sp = mc.como_json(out)
    check('F1-11 un perfil sin Profile_port es el 64211: uno nuevo al 64211 avisa de el (comparaba el texto)',
          bool(_dup) and d_sp.get('profile') == PROF_SIN_PUERTO
          and mc.es(d_sp.get('warning', ''), 'SN_PASERVER_DUP_HOST_FMT') and PROF_DUP in d_sp.get('warning', ''),
          (out[:400], _dup))

    # --- test-connection with profile: dead port -> connected false, E0003 ---
    out = srv.call('delphi_paserver', {"command": "test-connection", "name": PROF_NAME}, t=90)
    try:
        d = json.loads(out)
        check('test-connection perfil muerto: connected=false', d.get('connected') is False, out[:250])
        check('test-connection: trae el output de paclient', 'E0003' in d.get('paclientOutput', ''), out[:300])
        # get-sdk con el PAServer apagado: lo dice (DENIED, con E0003) ANTES de
        # crear nada; culpaba a la distro con PAS-030 (sexta revision)
        out2 = srv.call('delphi_paserver', {'command': 'get-sdk', 'name': PROF_NAME}, t=120)
        check('get-sdk con el PAServer apagado: FETCH-004 DENIED con E0003, no la culpa a la distro',
              mc.rechazado(out2) and mc.es(out2, 'SR_FETCHTARGET_FAIL_FMT') and 'E0003' in out2,
              out2[:300])
        # B12c de la 1.28: el porque, MEDIDO - la ruta TCP al host y puerto del perfil. Contestaba
        # connected:false sin codigo ni consejo (Hermes, 5-nov-2026, con el Zorin apagado)
        check('B12c perfil sin ruta: PAS-028 con la ruta medida (tcpReachable false, su host, su puerto y el motivo)',
              mc.es(d.get('note', ''), 'SN_PASERVER_TCP_FAIL') and d.get('tcpReachable') is False
              and d.get('host') == '127.0.0.1' and d.get('port') == DEAD_PORT and d.get('reason')
              # F1-13 (1.29): el bloque de la sonda por SU compositor, el de test-connection sin perfil
              and isinstance(d.get('elapsedMs'), int), out[:400])
        # ...y con la ruta abierta y sin PAServer detras (un oyente que acepta y cierra): lo que nego no
        # es la red, PAS-072
        oyente = socket.socket()
        oyente.bind(('127.0.0.1', int(DEAD_PORT)))
        oyente.listen(5)

        def acepta():
            while True:
                try:
                    c, _ = oyente.accept()
                    c.close()
                except OSError:
                    return
        threading.Thread(target=acepta, daemon=True).start()
        try:
            out3 = srv.call('delphi_paserver', {"command": "test-connection", "name": PROF_NAME}, t=120)
        finally:
            oyente.close()
        d3 = mc.como_json(out3)
        check('B12c perfil con ruta y sin PAServer: connected false, tcpReachable true y PAS-072 (no es la red)',
              d3.get('connected') is False and d3.get('tcpReachable') is True
              and mc.es(d3.get('note', ''), 'SN_PASERVER_PERFIL_RUTA_OK_FMT'), out3[:500])
    except Exception:
        check('test-connection: parsea', False, out[:300])

# --- test-connection with unknown profile ---
out = srv.call('delphi_paserver', {"command": "test-connection", "name": "no-such-profile"})
check('test-connection perfil inexistente: rechazo con camino',
      mc.rechazado(out) and mc.es(out, 'SR_PASERVER_NO_PROFILE_FMT') and 'add-profile' in out,
      out[:250])

# --- raw TCP probe: closed port ---
out = srv.call('delphi_paserver', {"command": "test-connection", "host": "127.0.0.1",
                                   "port": DEAD_PORT}, t=60)
try:
    d = json.loads(out)
    check('probe TCP puerto cerrado: tcpReachable=false', d.get('tcpReachable') is False, out[:250])
    check('probe TCP: note con diagnostico NAT/firewall',
          mc.es(d.get('note', ''), 'SN_PASERVER_TCP_FAIL'), out[:300])
    # un informe, no un fallo de la llamada: salia INVALID_PARAM (sexta revision)
    check('probe TCP puerto cerrado: es un INFORME (sin "error"), con su motivo',
          not mc.fallo(out) and 'error' not in d and d.get('reason'), out[:250])
except Exception:
    check('probe TCP: parsea', False, out[:300])

# --- raw TCP probe: open port (throwaway local listener) ---
lst = socket.socket()
lst.bind(('127.0.0.1', 0))
lst.listen(1)
open_port = str(lst.getsockname()[1])
out = srv.call('delphi_paserver', {"command": "test-connection", "host": "127.0.0.1",
                                   "port": open_port}, t=60)
lst.close()
try:
    d = json.loads(out)
    check('probe TCP puerto abierto: tcpReachable=true', d.get('tcpReachable') is True, out[:250])
    check('V186 la sonda dice que paso porque RemoteHosts deja ese host', 'RemoteHosts' in d.get('note', ''), out[:400])
except Exception:
    check('probe TCP abierto: parsea', False, out[:300])

# B8 del revisor del paisaje de la 1.27: el puerto lo compone el servidor con el NUMERO que juzgo la puerta
# (PuertoDeLaLlamada, y PuertoDePAServer con nombre si no hay); tecleado en hexadecimal la sonda marcaba bien y
# contestaba el texto tecleado (ROJA contra c582da0)
lst = socket.socket()
lst.bind(('127.0.0.1', 0))
lst.listen(1)
num_port = lst.getsockname()[1]
out = srv.call('delphi_paserver', {"command": "test-connection", "host": "127.0.0.1",
                                   "port": '0x%X' % num_port}, t=60)
lst.close()
try:
    d = json.loads(out)
except ValueError:
    d = {}
check('B8 probe TCP con el puerto en hexadecimal: llega y contesta el NUMERO (%d), no lo tecleado' % num_port,
      d.get('tcpReachable') is True and d.get('port') == str(num_port), out[:250])

# --- log masker: the password must NOT appear in the stderr log ---
time.sleep(0.5)
leaked = [l for l in srv.errores if PROF_PASSWORD in l]
masked = [l for l in srv.errores if '"password":"***"' in l.replace(' ', '')]
# "nunca aparece" solo vale si se MIRO la linea que la llevaba: la peticion
# de add-profile con PROF_PASSWORD (la unica con DEAD_PORT y password) tiene
# que estar en el log, enmascarada. Con el log sin leer, leaked salia vacio
# y el check pasaba sin haber visto nada.
vista = [l for l in masked if DEAD_PORT in l]
check('log: la password NUNCA aparece en el log', not leaked and vista,
      leaked[:2] or 'no esta en el log la peticion de add-profile con la password')
check('log: la peticion se loguea enmascarada', len(masked) >= 1,
      [l[:120] for l in srv.errores if 'add-profile' in l][:2])

srv.cierra()

# --- reseat de un .profile SIN plataforma (A4 de la depuracion de la 1.23): se sembraba en el IDE como Linux64, un
# dato que el fichero no dice, cuando remove-sdk ya cierra con una plataforma que no se lee (C5). Ahora no se siembra y
# la respuesta dice por que, en "skipped" como reseat-sdk. APPDATA de prueba con SOLO ese perfil ---
_ad, _ = mc.appdata_perfil(os.path.join(BASE, 'sinplat'), SIN_PLAT, '127.0.0.1', platform='')
sp = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': BASE, 'APPDATA': _ad}), nombre='paserver-sinplat')
out = sp.call('delphi_paserver', {'command': 'reseat'})
sp.cierra()
d = mc.como_json(out)
check('reseat: un .profile sin plataforma no se siembra (era Linux64 inventado) y skipped dice por que',
      SIN_PLAT not in (d.get('seated') or []) and SIN_PLAT in (d.get('skipped') or '')
      and 'platform' in (d.get('skipped') or '') and not profile_seats(SIN_PLAT), out[:300])

# --- read-only process: write commands refused, reads pass ---
ro = Server(('--readonly',))
out = ro.call('delphi_paserver', {"command": "platforms"})
check('readonly: platforms sigue abierto', 'platforms' in out and not mc.fallo(out)
      and isinstance(mc.como_json(out).get('platforms'), list), out[:150])
out = ro.call('delphi_paserver', {"command": "add-profile", "name": PROF_NAME,
                                  "host": "127.0.0.1", "password": "x"})
check('readonly: add-profile rechazado',
      mc.rechazado(out) and mc.es(out, 'SR_READ_ONLY_FMT'), out[:250])
out = ro.call('delphi_paserver', {"command": "test-connection", "host": "127.0.0.1",
                                  "port": DEAD_PORT})
check('readonly: test-connection rechazado',
      mc.rechazado(out) and mc.es(out, 'SR_READ_ONLY_FMT'), out[:250])
out = ro.call('delphi_paserver', {"command": "get-sdk", "name": PROF_NAME})
check('readonly: get-sdk rechazado',
      mc.rechazado(out) and mc.es(out, 'SR_READ_ONLY_FMT'), out[:250])
ro.cierra()

cleanup_profile()
check('cleanup: perfil de prueba eliminado', not profile_files(), profile_files())
check('cleanup: asiento en el IDE eliminado (no ensuciamos la lista del operador)',
      not profile_seats() and not profile_seats(SIN_PLAT), profile_seats() + profile_seats(SIN_PLAT))

mc.fin('paserver battery')
