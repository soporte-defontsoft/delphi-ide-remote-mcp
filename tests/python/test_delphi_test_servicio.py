"""E2E battery: delphi_test must run even when the server sits on a window
desktop that does NOT grant AppContainers access - the condition of a Windows
SERVICE (session 0), where the service window station/desktop lacks the ALL
APPLICATION PACKAGES ACE that the interactive WinSta0\\Default has.

The normal batteries start the server in THIS interactive session, so they
never reproduce it: 1.11.0 shipped with delphi_test broken from the service
(exit 0xC0000142, STATUS_DLL_INIT_FAILED, because the container's user32 could
not connect to the session-0 desktop) and NO battery caught it - only the live
test against the real service did. This battery is that guard: it launches the
server on a freshly created RESTRICTED desktop (built WITHOUT the AC ACE) and
runs a real DUnitX test through it, and a real form render (S14-S16), which
needs more of that desktop than a test does.

With the 1.11.1 fix (Lsp.Sandbox.ConcedeAPaquetes grants the AC ACE to the
server's window station and desktop before launching) the test runs and stays
confined. The mutant that removes the grant (skip Lsp.Sandbox.ConcedeAPaquetes before launching; muta_111.py is gone)
makes this battery red with 0xC0000142 - which also proves the desktop is
genuinely restricted (it does not pass for the wrong reason).

Usage:  python tests/python/test_delphi_test_servicio.py [path-to-DelphiLspMcp.exe]
"""
import ctypes, ctypes.wintypes as w, json, os, re, subprocess, threading, time
import mcp_cliente as mc
from mcp_cliente import check

STATUS_DLL_INIT_FAILED = 0xC0000142
TOKEN = 'srv-token-123'
PORT = mc.puerto_libre()
BASE = mc.carpeta('servicio')
SRV = os.path.join(BASE, 'srv')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
EXE = mc.copia_exe(SRV, con_render=True)
with open(os.path.join(SRV, 'settings.ini'), 'w') as f:
    f.write('[Server]\nPort=%d\nBindIP=127.0.0.1\n\n' % PORT +
            '[Workspace.Srv]\nToken=%s\nRoots=%s\nAllowTests=1\n'
            % (TOKEN, JAIL))

k32 = ctypes.WinDLL('kernel32', use_last_error=True)
u32 = ctypes.WinDLL('user32', use_last_error=True)
adv = ctypes.WinDLL('advapi32', use_last_error=True)


class STARTUPINFOW(ctypes.Structure):
    _fields_ = [('cb', w.DWORD), ('lpReserved', w.LPWSTR), ('lpDesktop', w.LPWSTR),
                ('lpTitle', w.LPWSTR), ('dwX', w.DWORD), ('dwY', w.DWORD),
                ('dwXSize', w.DWORD), ('dwYSize', w.DWORD), ('dwXCountChars', w.DWORD),
                ('dwYCountChars', w.DWORD), ('dwFillAttribute', w.DWORD), ('dwFlags', w.DWORD),
                ('wShowWindow', w.WORD), ('cbReserved2', w.WORD), ('lpReserved2', ctypes.c_void_p),
                ('hStdInput', w.HANDLE), ('hStdOutput', w.HANDLE), ('hStdError', w.HANDLE)]


class PROCESS_INFORMATION(ctypes.Structure):
    _fields_ = [('hProcess', w.HANDLE), ('hThread', w.HANDLE),
                ('dwProcessId', w.DWORD), ('dwThreadId', w.DWORD)]


class SECURITY_ATTRIBUTES(ctypes.Structure):
    _fields_ = [('nLength', w.DWORD), ('lpSecurityDescriptor', ctypes.c_void_p),
                ('bInheritHandle', w.BOOL)]


u32.CreateDesktopW.restype = w.HANDLE
u32.CreateDesktopW.argtypes = [w.LPCWSTR, w.LPCWSTR, ctypes.c_void_p, w.DWORD, w.DWORD, ctypes.c_void_p]
k32.CreateProcessW.argtypes = [w.LPCWSTR, w.LPWSTR, ctypes.c_void_p, ctypes.c_void_p, w.BOOL,
                               w.DWORD, ctypes.c_void_p, w.LPCWSTR, ctypes.c_void_p,
                               ctypes.POINTER(PROCESS_INFORMATION)]
CREATE_NO_WINDOW = 0x08000000
CREATE_UNICODE_ENVIRONMENT = 0x00000400
DESK_ACCESS = 0x000F01FF
WINSTA_ACCESS = 0x000F037F
WINSTA_TEST_ACCESS = 0x20020  # READ_CONTROL y atomos globales, ambos necesarios.
u32.GetProcessWindowStation.restype = w.HANDLE
u32.CreateWindowStationW.restype = w.HANDLE
u32.CreateWindowStationW.argtypes = [w.LPCWSTR, w.DWORD, w.DWORD, ctypes.c_void_p]
u32.SetProcessWindowStation.argtypes = [w.HANDLE]
u32.CloseWindowStation.argtypes = [w.HANDLE]
u32.CloseDesktop.argtypes = [w.HANDLE]


def mi_sid():
    out = subprocess.run(['whoami', '/user', '/fo', 'csv', '/nh'],
                         capture_output=True, text=True).stdout.strip()
    return out.strip('"').split('","')[-1].strip('"')


# escritorio RESTRINGIDO en WinSta0: SYSTEM, administradores y yo con control
# total, pero SIN la ACE de ALL APPLICATION PACKAGES (AC) -> como la sesion 0
SDDL = 'D:(A;;GA;;;SY)(A;;GA;;;BA)(A;;GA;;;%s)' % mi_sid()
# Medir derechos en ESTE escritorio privado antes de acotar el fuente:
# una ACE ya presente hace que el servidor conserve su mascara.
# (revisor de baterias, 18-oct-2026) 'none' = SIN la ACE de AC, la sesion 0
# desnuda: un valor vacio no se puede pedir (en Windows una variable vacia no
# existe). Medido ese dia: S1-S8 pasan igual con 0x1 y con none
MASCARA_FIXTURE = os.environ.get('DELPHI_MCP_TEST_DESKTOP_MASK', '0x1')
if MASCARA_FIXTURE.lower() == 'none':
    MASCARA_FIXTURE = ''
if MASCARA_FIXTURE:
    SDDL += '(A;;%s;;;AC)' % MASCARA_FIXTURE
DESK = 'dmcp_srv_%d' % os.getpid()
sd = ctypes.c_void_p()
if not adv.ConvertStringSecurityDescriptorToSecurityDescriptorW(SDDL, 1, ctypes.byref(sd), None):
    raise OSError('SDDL: %d' % ctypes.get_last_error())
sa = SECURITY_ATTRIBUTES(ctypes.sizeof(SECURITY_ATTRIBUTES), sd.value, False)
# Estacion tambien PRIVADA: no tocar la DACL de WinSta0 del usuario.
STATION = 'WinSta0'
hstation = None
# (revisor de baterias, 18-oct-2026) sin ella S9-S13 no corrian y nadie lo decia
if os.environ.get('DELPHI_MCP_TEST_PRIVATE_STATION') != '1':
    print('NOTA: S9-S13 (la estacion) no se miden: piden DELPHI_MCP_TEST_PRIVATE_STATION=1 y un token de administrador')
if os.environ.get('DELPHI_MCP_TEST_PRIVATE_STATION') == '1':
    STATION = 'dmcp_wsta_%d' % os.getpid()
    MASCARA_ESTACION = os.environ.get('DELPHI_MCP_TEST_STATION_MASK', '')
    sddl_station = 'D:(A;;GA;;;SY)(A;;GA;;;BA)(A;;GA;;;%s)' % mi_sid()
    if MASCARA_ESTACION:
        sddl_station += '(A;;%s;;;AC)' % MASCARA_ESTACION
    sd_station = ctypes.c_void_p()
    if not adv.ConvertStringSecurityDescriptorToSecurityDescriptorW(sddl_station, 1, ctypes.byref(sd_station), None):
        raise OSError('SDDL station: %d' % ctypes.get_last_error())
    sa_station = SECURITY_ATTRIBUTES(ctypes.sizeof(SECURITY_ATTRIBUTES), sd_station.value, False)
    # Este modo exige ejecutar la bateria con un token de administrador.
    # Nombre propio y CREATE_ONLY: nunca abrir ni modificar una estacion existente.
    hstation = u32.CreateWindowStationW(STATION, 1, WINSTA_ACCESS, ctypes.byref(sa_station))
    if not hstation:
        raise OSError('CreateWindowStation: %d' % ctypes.get_last_error())
    u32.GetUserObjectInformationW.argtypes = [w.HANDLE, w.DWORD, ctypes.c_void_p, w.DWORD, ctypes.POINTER(w.DWORD)]
    station_name = ctypes.create_unicode_buffer(256)
    station_bytes = w.DWORD()
    if not u32.GetUserObjectInformationW(hstation, 2, station_name, ctypes.sizeof(station_name), ctypes.byref(station_bytes)):
        raise OSError('GetUserObjectInformation station: %d' % ctypes.get_last_error())
    STATION = station_name.value
    anterior = u32.GetProcessWindowStation()
    if not u32.SetProcessWindowStation(hstation):
        raise OSError('SetProcessWindowStation: %d' % ctypes.get_last_error())
    try:
        hdesk = u32.CreateDesktopW(DESK, None, None, 0, DESK_ACCESS, ctypes.byref(sa))
    finally:
        u32.SetProcessWindowStation(anterior)
else:
    hdesk = u32.CreateDesktopW(DESK, None, None, 0, DESK_ACCESS, ctypes.byref(sa))
if not hdesk:
    raise OSError('CreateDesktop: %d' % ctypes.get_last_error())

pi = PROCESS_INFORMATION()
si = STARTUPINFOW()
si.cb = ctypes.sizeof(si)
si.lpDesktop = STATION + '\\' + DESK
env = mc.entorno()
envblock = ''.join('%s=%s\0' % (k, v) for k, v in env.items()) + '\0'
cmd = ctypes.create_unicode_buffer('"%s" --http' % EXE)
ok = k32.CreateProcessW(None, cmd, None, None, False,
                        CREATE_NO_WINDOW | CREATE_UNICODE_ENVIRONMENT,
                        ctypes.create_unicode_buffer(envblock), SRV, ctypes.byref(si), ctypes.byref(pi))
if not ok:
    raise OSError('CreateProcess del servidor: %d' % ctypes.get_last_error())


def foto_permisos(hobj):
    u32.GetUserObjectSecurity.argtypes = [w.HANDLE, ctypes.POINTER(w.DWORD), ctypes.c_void_p, w.DWORD, ctypes.POINTER(w.DWORD)]
    adv.GetSecurityDescriptorDacl.argtypes = [ctypes.c_void_p, ctypes.POINTER(w.BOOL), ctypes.POINTER(ctypes.c_void_p), ctypes.POINTER(w.BOOL)]
    adv.GetAce.argtypes = [ctypes.c_void_p, w.DWORD, ctypes.POINTER(ctypes.c_void_p)]
    adv.ConvertSidToStringSidW.argtypes = [ctypes.c_void_p, ctypes.POINTER(ctypes.c_wchar_p)]
    k32.LocalFree.argtypes = [ctypes.c_void_p]
    si = w.DWORD(4)
    needed = w.DWORD()
    u32.GetUserObjectSecurity(hobj, ctypes.byref(si), None, 0, ctypes.byref(needed))
    # el DACL puede crecer entre la pregunta del tamano y la lectura: el test que corre le pone su ACE, y
    # esta foto se toma cada 20 ms justo para verla. Con el tamano nuevo, otra vez (WinError 122 en el
    # run_all del 6-dic-2026: la bateria roja sin un check fallido, por su propia sonda)
    while True:
        buf = ctypes.create_string_buffer(needed.value)
        if u32.GetUserObjectSecurity(hobj, ctypes.byref(si), buf, len(buf), ctypes.byref(needed)):
            break
        if ctypes.get_last_error() != 122:
            raise ctypes.WinError(ctypes.get_last_error())
    hay = w.BOOL(); defecto = w.BOOL(); dacl = ctypes.c_void_p()
    if not adv.GetSecurityDescriptorDacl(buf, ctypes.byref(hay), ctypes.byref(dacl), ctypes.byref(defecto)):
        raise ctypes.WinError(ctypes.get_last_error())
    if not hay.value or not dacl.value:
        return {'aces': None, 'permitidos': []}
    count = ctypes.c_ushort.from_address(dacl.value + 4).value
    result = {'aces': [], 'permitidos': []}
    for i in range(count):
        ace = ctypes.c_void_p()
        if not adv.GetAce(dacl, i, ctypes.byref(ace)):
            raise ctypes.WinError(ctypes.get_last_error())
        size = ctypes.c_ushort.from_address(ace.value + 2).value
        result['aces'].append(ctypes.string_at(ace.value, size).hex())
        if ctypes.c_ubyte.from_address(ace.value).value != 0:
            continue
        sid = ctypes.c_wchar_p()
        if not adv.ConvertSidToStringSidW(ace.value + 8, ctypes.byref(sid)):
            raise ctypes.WinError(ctypes.get_last_error())
        try:
            result['permitidos'].append((sid.value, w.DWORD.from_address(ace.value + 4).value))
        finally:
            k32.LocalFree(ctypes.cast(sid, ctypes.c_void_p))
    return result


def permisos_nuevos(hobj, antes):
    return [x for x in foto_permisos(hobj)['permitidos'] if x not in antes['permitidos']]


def permisos_estacion_esperados(escritorio, necesarios):
    return sorted((sid, WINSTA_TEST_ACCESS) for sid, _ in escritorio) if necesarios else []


def J(t):
    try:
        return json.loads(t)
    except Exception:
        return {}


# La SENAL con que la bateria suelta cada ejecucion del test (eran un Sleep(4000) en el test y 1,5 s de
# espera antes del segundo: con la maquina cargada el segundo podia no llegar a solaparse, y S5/S6 no
# median nada). El test espera, con tope de 120 s, a que aparezca go-<su pid> en esta carpeta, que su
# contenedor puede leer: lectura para ALL APPLICATION PACKAGES (S-1-15-2-1) y nada mas
SENAL = os.path.join(BASE, 'senal')
os.makedirs(SENAL)
_g = subprocess.run(['icacls', SENAL, '/grant', '*S-1-15-2-1:(OI)(CI)(RX)'], capture_output=True, text=True)
if _g.returncode != 0:
    raise OSError('icacls de la carpeta de la senal: %s' % ' '.join((_g.stdout + _g.stderr).split()))


def tests_vivos(minimo, hilo, tope=120):
    """Los pids de los SrvTest.exe hijos del servidor (mc.hijos_de), en cuanto hay MINIMO; antes, al
    tope o si la llamada de HILO ya acabo."""
    fin = time.monotonic() + tope
    while True:
        vivos = mc.hijos_de(pi.dwProcessId, 'SrvTest.exe')
        if len(vivos) >= minimo or time.monotonic() > fin or not hilo.is_alive():
            return vivos
        time.sleep(0.1)


def suelta(*pids):
    """La senal de esos tests: acaban en cuanto la ven."""
    for p in pids:
        open(os.path.join(SENAL, 'go-%d' % p), 'w').close()


try:
    check('fixture: el servidor arranca en el escritorio restringido (sesion 0 simulada)',
          mc.espera_puerto(PORT, None, 30), 'no escucho en %d' % PORT)
    cli = mc.Http(PORT, TOKEN, t=900)
    cli.session('servicio')

    r = cli.call('delphi_create', {'kind': 'project-test', 'name': 'SrvTest',
                                   'dir': os.path.join(JAIL, 'SrvTest')})
    check('fixture: proyecto de test DUnitX creado', mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r[:200])

    unidades = mc.ficheros(J(cli.call('delphi_list', {'root': os.path.join(JAIL, 'SrvTest'), 'pattern': '*.pas'})))
    unidad = mc.real(unidades[0]['path'])
    leido = cli.call('delphi_read', {'path': unidad})
    texto = '\n'.join(l.split('|', 1)[1] for l in leido.splitlines() if re.match(r'^\d+\|', l))
    clase = re.search(r'\b(\w+)\s*=\s*class\b', texto).group(1)
    cli.call('delphi_edit', {'path': unidad, 'adduses': 'Winapi.Windows', 'section': 'implementation'})
    cli.call('delphi_edit', {'path': unidad, 'adduses': 'System.SysUtils', 'section': 'implementation'})
    r = cli.call('delphi_edit', {'path': unidad, 'insert': 'metodo', 'inclass': clase, 'code': (
        '[Test] procedure MantieneLaEjecucion;\nvar\n  T0: UInt64;\nbegin\n'
        '  T0 := Winapi.Windows.GetTickCount64;\n'
        "  while not System.SysUtils.FileExists('%s' + System.SysUtils.IntToStr(Winapi.Windows.GetCurrentProcessId)) and\n"
        '    (Winapi.Windows.GetTickCount64 - T0 < 120000) do\n'
        '    Winapi.Windows.Sleep(20);\nend;') % os.path.join(SENAL, 'go-').replace("'", "''")})
    check('fixture: test DUnitX mantiene viva la ejecucion hasta que la bateria lo suelta (su senal)',
          mc.es(r, 'SK_EDIT_ESCRITO_EN_FMT'), r[:300])
    antes = foto_permisos(hdesk)
    antes_estacion = foto_permisos(hstation) if hstation else None
    requiere_sid_estacion = bool(hstation) and not any(
        sid == 'S-1-15-2-1' and mascara & WINSTA_TEST_ACCESS == WINSTA_TEST_ACCESS
        for sid, mascara in antes_estacion['permitidos'])
    respuesta = []
    def ejecuta():
        respuesta.append(cli.call('delphi_test', {'command': 'run',
                                  'project': os.path.join(JAIL, 'SrvTest', 'SrvTest.dproj')}, 900))
    trabajo = threading.Thread(target=ejecuta, daemon=True)
    trabajo.start()
    durante = antes
    limite = time.monotonic() + 120
    while trabajo.is_alive() and time.monotonic() < limite:
        durante = foto_permisos(hdesk)
        if durante['aces'] != antes['aces']:
            break
        time.sleep(.02)
    nuevos = [x for x in durante['permitidos'] if x not in antes['permitidos']]
    check('S3 durante el test, solo SU SID recibe 0x81 en el escritorio',
          len(nuevos) == 1 and nuevos[0][0].startswith('S-1-15-2-') and
          nuevos[0][0] != 'S-1-15-2-1' and nuevos[0][1] == 0x81, str(nuevos))
    if hstation:
        durante_estacion = permisos_nuevos(hstation, antes_estacion)
        check('S9 estacion: solo los SID necesarios reciben el minimo 0x20020',
              sorted(durante_estacion) == permisos_estacion_esperados(nuevos, requiere_sid_estacion),
              str(durante_estacion))
    # medido con el test aun vivo (espera su senal): ahora se le suelta
    vivos = tests_vivos(1, trabajo)
    check('fixture: el test vivo, por su pid (lo suelta la bateria)', len(vivos) == 1, vivos)
    suelta(*vivos)
    trabajo.join(900)
    out = respuesta[0] if respuesta else 'sin respuesta del test'
    j = J(out)
    ec = j.get('exitCode')
    # la regresion EXACTA: el contenedor no pasaba del init de user32
    check('S1 delphi_test NO muere en 0xC0000142 desde un escritorio de sesion 0',
          (ec & 0xFFFFFFFF) != STATUS_DLL_INIT_FAILED if isinstance(ec, int) else bool(j.get('result')),
          'exitCode=%s result=%s' % (ec, j.get('result')))
    check('S2 el test corre y pasa en su contenedor (sandboxed, exit 0)',
          j.get('result') == 'pass' and j.get('sandboxed') is True and ec == 0,
          out[:400])
    despues = foto_permisos(hdesk)
    check('S4 al terminar quedan exactamente las ACE de antes', despues['aces'] == antes['aces'], str(despues['permitidos']))
    if hstation:
        check('S10 estacion: al terminar queda su ACL original',
              foto_permisos(hstation)['aces'] == antes_estacion['aces'])

    # Dos ejecuciones reales comparten el escritorio pero tienen SID distintos.
    cli2 = mc.Http(PORT, TOKEN, t=900)
    cli2.session('servicio-paralelo')
    salidas = [[], []]
    def simultaneo(cliente, indice):
        salidas[indice].append(cliente.call('delphi_test', {
            'command': 'run', 'project': os.path.join(JAIL, 'SrvTest', 'SrvTest.dproj'),
            'nobuild': True}, 900))
    primero = threading.Thread(target=simultaneo, args=(cli, 0), daemon=True)
    segundo = threading.Thread(target=simultaneo, args=(cli2, 1), daemon=True)
    primero.start()
    limite = time.monotonic() + 30
    inicial = []
    while primero.is_alive() and time.monotonic() < limite:
        inicial = permisos_nuevos(hdesk, antes)
        if inicial: break
        time.sleep(.01)
    inicial_estacion = permisos_nuevos(hstation, antes_estacion) if hstation else []
    # el primero sigue vivo hasta que se le suelte: el segundo se solapa siempre (antes, 1,5 s de espera
    # y un test de 4 s, con la carga de la maquina en medio)
    p1 = tests_vivos(1, primero)
    segundo.start()
    ambos = []
    limite = time.monotonic() + 30
    while primero.is_alive() and segundo.is_alive() and time.monotonic() < limite:
        ambos = permisos_nuevos(hdesk, antes)
        if len(ambos) == 2: break
        time.sleep(.01)
    ambos_pids = tests_vivos(2, segundo)
    check('fixture: los dos tests vivos, por su pid (el primero, el de antes)',
          len(p1) == 1 and len(ambos_pids) == 2 and p1[0] in ambos_pids, (p1, ambos_pids))
    check('S5 dos tests vivos reciben dos SID propios con 0x81',
          len(inicial) == 1 and len(ambos) == 2 and len({x[0] for x in ambos}) == 2 and
          all(x[0].startswith('S-1-15-2-') and x[0] != 'S-1-15-2-1' and x[1] == 0x81 for x in ambos), str(ambos))
    if hstation:
        ambos_estacion = permisos_nuevos(hstation, antes_estacion)
        check('S11 estacion: solapamiento conserva solo los SID necesarios con 0x20020',
              sorted(ambos_estacion) == permisos_estacion_esperados(ambos, requiere_sid_estacion),
              str(ambos_estacion))
    # se suelta SOLO el primero: el segundo, retenido, sigue vivo cuando el primero acaba (S6)
    suelta(*p1)
    primero.join(900)
    restante = permisos_nuevos(hdesk, antes)
    check('S6 terminar uno retira solo SU permiso y conserva el del otro vivo',
          segundo.is_alive() and len(restante) == 1 and restante == [x for x in ambos if x not in inicial], str(restante))
    if hstation:
        restante_estacion = permisos_nuevos(hstation, antes_estacion)
        check('S12 estacion: terminar uno retira solo SU permiso',
              segundo.is_alive() and sorted(restante_estacion) ==
              sorted(x for x in ambos_estacion if x not in inicial_estacion), str(restante_estacion))
    suelta(*[p for p in ambos_pids if p not in p1])
    segundo.join(900)
    resultados = [J(x[0]) if x else {} for x in salidas]
    check('S7 ambos tests pasan dentro de su AppContainer',
          all(x.get('result') == 'pass' and x.get('sandboxed') is True and x.get('exitCode') == 0 for x in resultados), str(resultados)[:500])
    despues = foto_permisos(hdesk)
    check('S8 el solapamiento tampoco deja ACE nuevas', despues['aces'] == antes['aces'], str(despues['permitidos']))
    if hstation:
        check('S13 estacion: el solapamiento devuelve su ACL original',
              foto_permisos(hstation)['aces'] == antes_estacion['aces'])

    # El ayudante del render, en su contenedor desde este escritorio (V65 de la 1.24): sus
    # ventanas piden mas que delphi_test (ConVentanas), y las baterias en sesion interactiva no
    # lo veian: el primer preview por el servicio respondio SYS-028. El form lleva ADO: tambien
    # la pregunta de la caja de paquetes pasa por aqui.
    FORM_DIR = os.path.join(JAIL, 'Form')
    os.makedirs(FORM_DIR)
    with open(os.path.join(FORM_DIR, 'UAdo.pas'), 'wb') as f:
        f.write(b'unit UAdo;\r\n\r\ninterface\r\n\r\nuses\r\n  System.Classes, Vcl.Forms, Vcl.StdCtrls, Vcl.Controls, Data.DB, Data.Win.ADODB;\r\n\r\n'
                b'type\r\n  TFormAdo = class(TForm)\r\n    Boton: TButton;\r\n    Query: TADOQuery;\r\n  end;\r\n\r\n'
                b'implementation\r\n\r\n{$R *.dfm}\r\n\r\nend.\r\n')
    FORM = os.path.join(FORM_DIR, 'UAdo.dfm')
    with open(FORM, 'wb') as f:
        f.write(b"object FormAdo: TFormAdo\r\n  Left = 0\r\n  Top = 0\r\n  Caption = 'A'\r\n  ClientHeight = 200\r\n  ClientWidth = 300\r\n"
                b"  object Boton: TButton\r\n    Left = 8\r\n    Top = 8\r\n    Width = 75\r\n    Height = 25\r\n    Caption = 'B'\r\n    TabOrder = 0\r\n  end\r\n"
                b'  object Query: TADOQuery\r\n    Parameters = <>\r\n    Left = 200\r\n    Top = 16\r\n  end\r\nend\r\n')
    PNG = os.path.join(FORM_DIR, 'o.png')
    antes_render = foto_permisos(hdesk)
    r = cli.call('delphi_designer', {'command': 'preview', 'path': FORM, 'out': PNG}, 240)
    j = J(r)
    check('S14 el render dibuja desde un escritorio de sesion 0, en su contenedor', os.path.exists(PNG) and j.get('components') == 2, r[:500])
    check('S15 ...y no se deja por el camino un componente de ADO', bool(j) and not j.get('ignored'), r[:500])
    check('S16 al terminar el render quedan las ACE de antes', foto_permisos(hdesk)['aces'] == antes_render['aces'],
          str(foto_permisos(hdesk)['permitidos']))
finally:
    try:
        k32.TerminateProcess(pi.hProcess, 0)
        # a que muera, el hilo tambien (Lsp.AtomosRtl: el proceso se senala antes)
        k32.WaitForSingleObject(pi.hProcess, 10000)
        k32.WaitForSingleObject(pi.hThread, 10000)
    except Exception:
        pass
    try:
        k32.CloseHandle(pi.hThread); k32.CloseHandle(pi.hProcess)
    except Exception:
        pass
    # sin consola no se le puede PARAR (CTRL_BREAK): lo que deja matado, recogido
    # (sus atomos globales del RTL; 19-oct-2026)
    mc.atomos_rtl_recoge(pi.dwProcessId, pi.dwThreadId)
    u32.CloseDesktop(hdesk)
    if hstation:
        u32.CloseWindowStation(hstation)
    time.sleep(0.5)
    mc.borra(BASE)
mc.fin('delphi_test service-desktop battery')
