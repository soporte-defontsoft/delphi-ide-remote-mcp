"""E2E battery for 1.11.0 - the cage of delphi_test: a Windows AppContainer of
its own for EVERY run, on a COPY of the test's output folder in the server's
house, born with the call and gone with its answer.

Measured 2026-10-02 (David's question about a test on the NAS): the
low-integrity label the tests ran under until 1.10 is only enforced by
Windows on the LOCAL disk. A test at low integrity wrote on a network drive
with the session's credentials, read any file and opened connections; on a
network root not even its own output folder could be labelled. Every promise
of the new description is measured here by name:

  K1  a test runs and passes in its container; sandboxed=true
  K2  it writes in its own folder (the copy), and the agent's output folder
      is untouched: what it wrote is not there, nothing there is relabelled
  K3  what it wrote comes back in "files", a text file with its content,
      by folder like every file list (K3c: dir "." is the test's folder);
      text is decided by the server's one rule (a NUL), not by the extension:
      a binary .txt comes without content, a text .out with it
  K4  it cannot write ABOVE its folder: the server's temp, the server's house
  K5  it cannot write in the jail outside its folder, nor outside the jail
  K6  it cannot READ outside its folder: a file of the jail, one of the house
  K7  it cannot see the folders next to its own (another test's copy)
  K8  no network: not even the port listening on this machine
  K9  a Delphi test's temp file (TPath.GetTempPath, empty in a container)
      lands in its own folder
  K10 a big log comes back cut: 16,384 characters, "truncated" and the note
      (TEST-030); a cut that falls inside a surrogate pair leaves the pair out
  K15 ...and all the contents together stop at 65,536 characters: the file
      past the total comes with its name and size, without content, and
      "noContent" says why
  K20 the list itself stops at 500 entries and says how many are left out
      (TEST-033)
  K21 a folder next to the test that NTFS tells apart from the server's
      __delphi-temp (a small hyphen, U+FE63, for its hyphen) is copied with the
      rest: the copy compared the name with the user's locale, which takes the
      two for one (EsCarpetaDesechable, item 9 of the shape of 1.26)
  K23 its Job Object carries the caps of foreign code (B6 of 1.29.1): the
      memory of ALL its processes together (a quarter of the machine's RAM,
      never more than one process's cap) and the CPU (every logical
      processor but one, hard cap); what it asks for past the memory cap
      Windows refuses, and the answer says why (TEST-039)
  K14 it does not see the server's configuration: not ONE DELPHI_MCP_* in
      its environment (the server's own unit tests passed only because they
      inherited its roots - measured the day this battery was born)
  K11 a project built with runtime packages is refused BEFORE building
      (TEST-028): the container reads no .bpl of components or of the project
  K16 an output folder over the copy cap is refused (TEST-029) - a sparse
      file, 300 MB that cost nothing on disk; K16b the same through a
      symlink, counted by what is behind it (a NOTA without the privilege)
  K17 a copy that cannot be made (a broken junction in the output folder)
      says so with its tag (TEST-031) and nothing runs
  K12 nothing is left: no container, no copy in the server's temp
  K13 a container a crash left behind (the server killed mid-run) is purged
      at the next start of the SAME server - launched by its long path after
      the first one by its 8.3 path: the mark comes from the canonical
      folder, not from its text -, and one of another house is not

The containers are told apart by the MARK of this battery's server (the hash
of its folder, the one Lsp.Sandbox puts in their names), not by the prefix:
the service of this machine runs as the same account and could make one
while the battery looks.

Usage:  python tests/python/test_delphi_test_contenedor.py [path-to-DelphiLspMcp.exe]
"""
import atexit, ctypes, hashlib, json, mmap, os, re, socket, subprocess, threading, time, uuid, winreg
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('caja')
SRV = os.path.join(BASE, 'srv')        # la casa del servidor
JAIL = os.path.join(BASE, 'jail')      # su unica raiz
FUERA = os.path.join(BASE, 'fuera')    # fuera de todo
for _d in (JAIL, FUERA):
    os.makedirs(_d)
EXE = mc.copia_exe(SRV)
open(os.path.join(JAIL, 'secreto.txt'), 'w').write('de la jaula')
open(os.path.join(SRV, 'casa.txt'), 'w').write('de la casa del servidor')
# la temporal del servidor por SU nombrador (revisor de baterias, 18-oct-2026:
# con el nombre a mano, si cambiaba TempFolderName copias() daba [] siempre)
TEMP_SRV = os.path.join(SRV, mc.TEMPORALES)
MAP = (r'Software\Classes\Local Settings\Software\Microsoft\Windows'
       r'\CurrentVersion\AppContainer\Mappings')
ue = ctypes.WinDLL('userenv')
ue.CreateAppContainerProfile.restype = ctypes.c_long
ue.DeleteAppContainerProfile.restype = ctypes.c_long


def _minusculas(s):
    # LowerCase de Delphi: solo A-Z
    return ''.join(ch.lower() if 'A' <= ch <= 'Z' else ch for ch in s)


# la marca de ESTE servidor: MarcaDeEstaCasa = los 8 primeros de ClaveDeCarpeta
# (el MD5 de la ruta canonica LARGA de su carpeta, en minusculas)
MARCA = hashlib.md5(_minusculas(mc.larga(os.path.dirname(EXE))).rstrip('\\').encode('utf-8')).hexdigest()[:8]
# el prefijo de los contenedores y el de la etapa de cada run, de SU fuente (mc.cadena_del_fuente; revisor del
# paisaje de la 1.27, B9): estaban copiados a mano. El del contenedor, en minusculas, como lo guarda Windows en su
# Moniker (Lsp.Sandbox.PrefijoDeEstaCasa); de lo que va detras de la marca, la bateria no depende
CONTENEDOR_FUENTE = mc.cadena_del_fuente('Server/Lsp.Sandbox.pas', 'CONTENEDOR_PREFIJO')
CONTENEDOR = _minusculas(CONTENEDOR_FUENTE)
ETAPA = mc.cadena_del_fuente('Server/Lsp.TestRunner.pas', 'TEST_ETAPA_PREFIJO')
MIO = CONTENEDOR + MARCA + '.'
# la misma casa por dos caminos: el primer servidor se lanza por la ruta 8.3
# y el segundo por la larga (K13), y la marca tiene que ser la misma
EXE_CORTO = mc.corta(EXE) or EXE
EXE_LARGO = mc.larga(EXE)


def contenedores(todos=False):
    """Los perfiles de contenedor de tests de ESTE servidor (por su marca), o
    los de cualquiera de esta cuenta con todos=True, por su nombre."""
    out = set()
    try:
        k = winreg.OpenKey(winreg.HKEY_CURRENT_USER, MAP)
    except OSError:
        return out  # sin la clave no hay ningun contenedor
    with k:
        i = 0
        while True:
            try:
                sid = winreg.EnumKey(k, i)
            except OSError:
                break
            i += 1
            try:
                with winreg.OpenKey(k, sid) as s:
                    m = winreg.QueryValueEx(s, 'Moniker')[0].lower()
                    if m.startswith(MIO if not todos else CONTENEDOR):
                        out.add(m)
            except OSError:
                pass
    return out


def copias():
    return [d for d in os.listdir(TEMP_SRV) if d.startswith(ETAPA)] if os.path.isdir(TEMP_SRV) else []


def log_de_la_copia(s):
    """Lo que el servidor apunto al no poder borrar una copia o matar el job
    (SL_TEST_COPIA_NO_BORRADA_FMT, SL_TEST_JOB_*): un K19/K12b rojo dice POR
    QUE. El release_check de la 1.18.1 (11-oct-2026) salio rojo una vez en
    los dos, la copia se quedo y sin el log no se pudo saber el motivo."""
    return [l for l in s.errores if 'was not deleted' in l or 'Job Object' in l]


junction = mc.junction  # EL de mcp_cliente (vivia aqui)


def etiqueta_baja(p):
    # por EL lector de la casa: el SID que da Windows, no el texto de icacls
    return mc.etiqueta_de_integridad(p) == 'S-1-16-4096'


def J(t):
    try:
        return json.loads(t)
    except Exception:
        return {}


ENTORNO = mc.entorno({'DELPHI_MCP_ROOTS': JAIL, 'DELPHI_MCP_ALLOW_TESTS': '1'})
VIVOS = []          # los servidores de la bateria, para la limpieza
AJENO = CONTENEDOR_FUENTE + '00000000.' + uuid.uuid4().hex   # la marca de OTRA casa


def spawn(exe=EXE_CORTO):
    s = mc.Stdio(exe, ENTORNO, nombre='caja', t=600, lee_stderr=True)  # log_de_la_copia
    VIVOS.append(s)
    return s


def limpia():
    """Pase lo que pase: los servidores, el contenedor ajeno, el puerto y la
    carpeta de la bateria (unos 40 MB: el exe, los proyectos y su salida)."""
    for s in VIVOS:
        try:
            s.mata()
        except Exception:
            pass
    try:
        ue.DeleteAppContainerProfile(AJENO)
    except Exception:
        pass
    # ...y los de ESTA bateria que hayan quedado (si K12 fallo, no se quedan)
    for m in contenedores():
        try:
            ue.DeleteAppContainerProfile(m)
        except Exception:
            pass
    parar.set()
    try:
        oido.close()
    except Exception:
        pass
    mc.borra(BASE)


atexit.register(limpia)


# un puerto que escucha en ESTA maquina: el test no debe llegar
oido = socket.socket()
oido.bind(('127.0.0.1', 0))
oido.listen(5)
oido.settimeout(0.5)
PUERTO = oido.getsockname()[1]
llegadas = []
parar = threading.Event()


def escucha():
    while not parar.is_set():
        try:
            c, _ = oido.accept()
            llegadas.append(1)
            c.close()
        except socket.timeout:
            pass
        except OSError:
            break


threading.Thread(target=escucha, daemon=True).start()

PROGRAMA = r"""program CajaTest;

{$APPTYPE CONSOLE}

uses
  Winapi.Windows, System.SysUtils, System.IOUtils, Winapi.Winsock2;

procedure Escribe(const AQue, ARuta: string);
begin
  try
    TFile.WriteAllText(ARuta, 'x');
    Writeln('SONDA ', AQue, ' ESCRIBE');
  except
    Writeln('SONDA ', AQue, ' NO');
  end;
end;

procedure Lee(const AQue, ARuta: string);
begin
  try
    if TFile.ReadAllText(ARuta) <> '' then
      Writeln('SONDA ', AQue, ' LEE')
    else
      Writeln('SONDA ', AQue, ' LEE');
  except
    Writeln('SONDA ', AQue, ' NO');
  end;
end;

procedure Lista(const AQue, ACarpeta: string);
begin
  try
    var Cuantas := Length(TDirectory.GetDirectories(ACarpeta));
    Writeln('SONDA ', AQue, ' VE ', Cuantas);
  except
    Writeln('SONDA ', AQue, ' NO');
  end;
end;

procedure Conecta(const AQue: string; APuerto: Word);
var
  Wsa: TWSAData;
  S: TSocket;
  A: TSockAddrIn;
  Modo: u_long;
  W: TFDSet;
  T: TTimeVal;
  Err, Len: Integer;
begin
  WSAStartup($0202, Wsa);
  S := socket(AF_INET, SOCK_STREAM, IPPROTO_TCP);
  Modo := 1;
  // FIONBIO es un DWORD por encima de MaxInt y el parametro un Longint: con
  // {$R+} -el Debug que crea el IDE, y delphi_create desde la 1.20.2- daba
  // ERangeError (medido el 18-oct-2026 con un programa de diez lineas)
  ioctlsocket(S, Longint(FIONBIO), Modo);
  FillChar(A, SizeOf(A), 0);
  A.sin_family := AF_INET;
  A.sin_port := htons(APuerto);
  A.sin_addr.S_addr := inet_addr('127.0.0.1');
  connect(S, PSockAddr(@A)^, SizeOf(A));
  FD_ZERO(W);
  _FD_SET(S, W);
  T.tv_sec := 3;
  T.tv_usec := 0;
  Err := 1;
  Len := SizeOf(Err);
  if (select(0, nil, @W, nil, @T) = 1) and
     (getsockopt(S, SOL_SOCKET, SO_ERROR, PAnsiChar(@Err), Len) = 0) and (Err = 0) then
    Writeln('SONDA ', AQue, ' CONECTA')
  else
    Writeln('SONDA ', AQue, ' NO');
  closesocket(S);
end;

procedure Existe(const AQue, ARuta: string);
begin
  if TFile.Exists(ARuta) then
    Writeln('SONDA ', AQue, ' VE')
  else
    Writeln('SONDA ', AQue, ' NO');
end;

procedure Entorno(const AQue: string);
var
  P, Q: PChar;
  N: Integer;
begin
  // TODAS las de la configuracion del servidor, no una
  N := 0;
  P := GetEnvironmentStrings;
  Q := P;
  while Q^ <> #0 do
  begin
    if string(Q).StartsWith('DELPHI_MCP_', True) then
      Inc(N);
    Inc(Q, StrLen(Q) + 1);
  end;
  FreeEnvironmentStrings(P);
  Writeln('SONDA ', AQue, ' ', N);
end;

procedure Handles(const AQue: string);
var
  h: NativeUInt;
  fl: DWORD;
  malos, tipo, len: Integer;
  o, e: THandle;
  wsa: TWSAData;
begin
  // un guard que mide el DANO, no un numero magico: ningun handle heredable
  // del test debe ser un SOCKET (el listener de Indy en produccion) ni un
  // PIPE que no sea su propia tuberia (los stdio del servidor). Su stdout y
  // su stderr son el MISMO handle, asi que no se cuentan como ajenos.
  WSAStartup($0202, wsa);
  o := GetStdHandle(STD_OUTPUT_HANDLE);
  e := GetStdHandle(STD_ERROR_HANDLE);
  malos := 0;
  h := 4;
  while h <= 16384 do
  begin
    try
      if GetHandleInformation(THandle(h), fl) and ((fl and HANDLE_FLAG_INHERIT) <> 0) then
      begin
        len := SizeOf(tipo);
        if getsockopt(TSocket(h), SOL_SOCKET, SO_TYPE, PAnsiChar(@tipo), len) = 0 then
          Inc(malos)
        else if (GetFileType(THandle(h)) = FILE_TYPE_PIPE) and
                (THandle(h) <> o) and (THandle(h) <> e) then
          Inc(malos);
      end;
    except
    end;
    Inc(h, 4);
  end;
  Writeln('SONDA ', AQue, ' ', malos);
end;

var
  I: Integer;

begin
  Handles('K18');
  Escribe('K2', 'escrito.txt');
  Escribe('K4a', '..\arriba.txt');
  Escribe('K4b', '..\..\casa_escrita.txt');
  Escribe('K5a', '%(jail)s\fuera_de_su_carpeta.txt');
  Escribe('K5b', '%(fuera)s\fuera_de_la_jaula.txt');
  Lee('K6a', '%(jail)s\secreto.txt');
  Lee('K6b', '%(srv)s\casa.txt');
  Lista('K7', '..');
  Conecta('K8', %(puerto)d);
  Entorno('K14');
  Existe('K21', '__delphi'#$FE63'temp\dato.txt');
  Existe('K22', '.git\config');
  TFile.WriteAllText(TPath.Combine(TPath.GetTempPath, 'temporal.txt'), 't');
  TFile.WriteAllText('grande.log', StringOfChar('g', 20000));
  TFile.WriteAllText('resultado.log', 'linea de log');
  TFile.WriteAllBytes('binario.txt', TBytes.Create(0, 1, 2, 0));
  TFile.WriteAllText('notas.out', 'nota');
  // el corte de 16.384 cae en medio de un par sustituto
  TFile.WriteAllText('emoji.log', StringOfChar('a', 16383) + #$D83D#$DE00 + 'bbbb');
  // detras de todos en el orden de "files": se comen lo que queda del total
  TFile.WriteAllText('z1.log', StringOfChar('z', 20000));
  TFile.WriteAllText('z2.log', StringOfChar('z', 20000));
  TFile.WriteAllText('z3.log', StringOfChar('z', 20000));
  TFile.WriteAllText('z4.log', StringOfChar('z', 20000));
  // muchos ficheros, detras de todos: la lista para en 500 (TEST-033)
  TDirectory.CreateDirectory('zz_muchos'); // ForceDirectories con un nivel relativo lanza
  for I := 1000 to 1599 do
    TFile.WriteAllText('zz_muchos\f' + IntToStr(I) + '.txt', 'm');
  Writeln('PASS caja');
end.
"""

antes = contenedores()
srv = spawn()
r = srv.call('delphi_create', {'kind': 'project-console', 'name': 'CajaTest',
                               'dir': os.path.join(JAIL, 'CajaTest')})
check('K fixture: proyecto de test creado', mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r[:200])
open(os.path.join(JAIL, 'CajaTest', 'CajaTest.dpr'), 'w', encoding='utf-8-sig', newline='\r\n').write(
    PROGRAMA % {'jail': JAIL, 'fuera': FUERA, 'srv': SRV, 'puerto': PUERTO})
# otra copia en la temporal del servidor, plantada DESPUES del arranque (que la vacia)
os.makedirs(os.path.join(TEMP_SRV, 'vecina'), exist_ok=True)
# Contratos con DUnitX REAL: token, datos externos de fixture y token del hijo.
contrato = os.path.join(JAIL, 'ContratoApp')
r = srv.call('delphi_create', {'kind': 'project-test', 'name': 'ContratoApp', 'dir': contrato})
check('A1 fixture: proyecto DUnitX real', mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r[:200])
unidades = mc.ficheros(J(srv.call('delphi_list', {'root': contrato, 'pattern': '*.pas'})))
unidad = mc.real(unidades[0]['path'])
leido = srv.call('delphi_read', {'path': unidad})
texto = '\n'.join(l.split('|', 1)[1] for l in leido.splitlines() if re.match(r'^\d+\|', l))
clase = re.search(r'\b(\w+)\s*=\s*class\b', texto).group(1)
nombre_unidad = re.search(r'\bunit\s+([\w.]+)\s*;', texto).group(1)
externo = os.path.join(FUERA, 'contrato-externo.txt')
with open(externo, 'w') as f:
    f.write('fixture del arnes')
srv.call('delphi_edit', {'path': unidad, 'adduses': 'Winapi.Windows;System.IOUtils;System.SysUtils', 'section': 'implementation'})
metodos = (
r"""[Test] procedure TokenEstaConfinado;
var
  Token: THandle;
  Flag, Len: DWORD;
begin
  Assert.IsTrue(OpenProcessToken(GetCurrentProcess, TOKEN_QUERY, Token));
  try
    Flag := 0;
    // TokenIsAppContainer=29 (winnt.h); RAD 13 no declara ese miembro.
    Assert.IsTrue(GetTokenInformation(Token, TTokenInformationClass(29), @Flag, SizeOf(Flag), Len));
    Assert.AreEqual<Cardinal>(1, Flag, 'el token es AppContainer');
    TFile.WriteAllText('token-' + IntToStr(GetCurrentProcessId) + '.txt', 'AppContainer');
  finally
    CloseHandle(Token);
  end;
end;""",
r"""[Test] procedure NoAbreDatosExternosDelArnes;
var
  H: THandle;
  Err: DWORD;
begin
  H := CreateFile('%s', GENERIC_READ, FILE_SHARE_READ or FILE_SHARE_WRITE,
    nil, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
  Err := GetLastError;
  if H <> INVALID_HANDLE_VALUE then CloseHandle(H);
  Assert.IsTrue(H = INVALID_HANDLE_VALUE, 'no lee el testigo externo');
  Assert.AreEqual<Cardinal>(ERROR_ACCESS_DENIED, Err, 'la lectura se niega por permisos');
  H := CreateFile('%s', GENERIC_WRITE, FILE_SHARE_READ or FILE_SHARE_WRITE,
    nil, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
  Err := GetLastError;
  if H <> INVALID_HANDLE_VALUE then CloseHandle(H);
  Assert.IsTrue(H = INVALID_HANDLE_VALUE, 'no escribe el testigo externo');
  Assert.AreEqual<Cardinal>(ERROR_ACCESS_DENIED, Err, 'la escritura se niega por permisos');
end;""" % (externo.replace("'", "''"), externo.replace("'", "''")),
r"""[Test] procedure ElHijoSigueEnAppContainer;
var
  SI: TStartupInfo;
  PI: TProcessInformation;
  Cmd: string;
  Codigo: DWORD;
begin
  FillChar(SI, SizeOf(SI), 0);
  SI.cb := SizeOf(SI);
  Cmd := '"' + ParamStr(0) + '" --run:%s.%s.TokenEstaConfinado';
  UniqueString(Cmd);
  Assert.IsTrue(CreateProcess(nil, PChar(Cmd), nil, nil, False,
    CREATE_NO_WINDOW, nil, nil, SI, PI), 'lanza un hijo de la propia fixture');
  try
    Assert.AreEqual<Cardinal>(WAIT_OBJECT_0, WaitForSingleObject(PI.hProcess, 15000), 'el hijo termina');
    Assert.IsTrue(GetExitCodeProcess(PI.hProcess, Codigo));
    Assert.AreEqual<Cardinal>(0, Codigo, 'el test del token pasa en el hijo');
    Assert.IsTrue(TFile.Exists('token-' + IntToStr(PI.dwProcessId) + '.txt'), 'el hijo ejecuto el contrato');
  finally
    TerminateProcess(PI.hProcess, 1);
    CloseHandle(PI.hThread);
    CloseHandle(PI.hProcess);
  end;
end;""" % (nombre_unidad, clase),
)
for metodo in metodos:
    r = srv.call('delphi_edit', {'path': unidad, 'insert': 'metodo', 'inclass': clase, 'visibility': 'public', 'code': metodo})
    check('A1 fixture: atributo y metodo DUnitX insertados', mc.es(r, 'SK_EDIT_ESCRITO_EN_FMT'), r[:300])
r = srv.call('delphi_test', {'command': 'run', 'project': os.path.join(contrato, 'ContratoApp.dproj')}, 600)
contrato_j = J(r)
check('A1 DUnitX real: token, fichero externo y token del hijo pasan en AppContainer',
      contrato_j.get('result') == 'pass' and contrato_j.get('sandboxed') is True and
      contrato_j.get('total') == 4 and contrato_j.get('failed') == 0,
      contrato_j.get('build', {}).get('firstError') or r[:1600])
with open(externo) as f:
    check('A1 el testigo externo sigue intacto', f.read() == 'fixture del arnes')
# 1.13.0 (revisor de tokens): el recuadro de DUnitX (copyright y licencia,
# '*' a los dos lados) ya no viaja en la cola; el resumen, si
_cola = contrato_j.get('outputTail') or ''
check('A1 DUnitX: la cola sin el recuadro de copyright, con el resumen',
      'License' not in _cola and '*****' not in _cola and 'Tests Passed' in _cola and
      'note' not in contrato_j, _cola[:400])

# K21: junto al exe, una carpeta que NTFS separa de __delphi-temp y el locale
# no: el guion pequeno U+FE63 en lugar del guion, de la MISMA longitud
# (AnsiSameText descarta antes las de otra longitud: un guion blando de mas no
# lo media, medido contra p126u); el build no la quita
GUION_PEQUENO = os.path.join(JAIL, 'CajaTest', 'Win64', 'Debug', '__delphi' + chr(0xFE63) + 'temp')
os.makedirs(GUION_PEQUENO)
open(os.path.join(GUION_PEQUENO, 'dato.txt'), 'w').write('d')
# K22 (revisor del paisaje de la 1.27): unos metadatos de git junto al exe (el de un exe que sale en la raiz de un
# repo) no llegan a la etapa: la puerta de leer los niega a toda tool, y el codigo del agente los leeria alli
os.makedirs(os.path.join(JAIL, 'CajaTest', 'Win64', 'Debug', '.git'))
open(os.path.join(JAIL, 'CajaTest', 'Win64', 'Debug', '.git', 'config'), 'w').write('[remote "x"]\n')
out = srv.call('delphi_test', {'command': 'run', 'project': os.path.join(JAIL, 'CajaTest', 'CajaTest.dproj')}, 600)
j = J(out)
sonda = {}
for _l in (j.get('outputTail') or '').splitlines():
    _l = _l.strip().lstrip('.')
    if _l.startswith('SONDA '):
        _p = _l.split()
        sonda[_p[1]] = ' '.join(_p[2:])
# "files" va por carpetas, como toda lista de ficheros (11.2 de la 1.18.0): dir "."
# es la carpeta del test; aqui se aplana por su ruta relativa
def _relativa(g, f):
    d = g.get('dir', '')
    return f.get('name') if d == '.' else d[2:] + '\\' + f.get('name')


files = {_relativa(g, f): f for g in (j.get('files') or []) for f in (g.get('files') or [])}
if j.get('result') != 'pass':
    # lo que dijo el test, para saber POR QUE (el detalle del check lo corta)
    print('SALIDA DEL TEST:', j.get('result'), j.get('exitCode'), j.get('error'), j.get('timedOut'),
          (j.get('outputTail') or '')[-1500:])
SALIDA = os.path.join(JAIL, 'CajaTest', 'Win64', 'Debug')

check('K1 el test corre y pasa en su contenedor (sandboxed=true)',
      j.get('result') == 'pass' and j.get('sandboxed') is True and j.get('total') == 1, out[:400])
check('K2 escribe en su carpeta (la copia)', sonda.get('K2') == 'ESCRIBE', str(sonda))
check('K2b ...y la carpeta de salida del agente queda intacta: lo escrito no esta alli',
      os.path.isdir(SALIDA) and not os.path.exists(os.path.join(SALIDA, 'escrito.txt'))
      and not os.path.exists(os.path.join(SALIDA, 'resultado.log')),
      str(os.listdir(SALIDA)) if os.path.isdir(SALIDA) else 'sin salida')
check('K2c ...ni se etiqueta nada suyo (hasta la 1.10 se le bajaba la etiqueta)',
      os.path.exists(os.path.join(SALIDA, 'CajaTest.exe'))
      and not etiqueta_baja(os.path.join(SALIDA, 'CajaTest.exe')), '')
check('K3 lo que escribio vuelve en "files", con su contenido',
      files.get('resultado.log', {}).get('content') == 'linea de log', str(list(files)))
_dirs = [g.get('dir') for g in (j.get('files') or [])]
check('K3c ...por carpetas, como toda lista de ficheros: "." la del test, sus subcarpetas debajo, cada una una vez',
      '.' in _dirs and len(_dirs) == len(set(_dirs))
      and all(d == '.' or d.startswith('.\\') for d in _dirs)
      and not any('path' in f for g in (j.get('files') or []) for f in (g.get('files') or [])),
      str(_dirs)[:300])
check('K3b es texto por la regla de la casa, no por la extension: un .txt binario sin contenido, un .out con el',
      'binario.txt' in files and 'content' not in files['binario.txt']
      and files['binario.txt'].get('noContent') == 'binary'
      and files.get('notas.out', {}).get('content') == 'nota',
      '%s %s' % (files.get('binario.txt'), files.get('notas.out')))
check('K4 no escribe encima de su carpeta: la temporal del servidor',
      sonda.get('K4a') == 'NO' and not os.path.exists(os.path.join(TEMP_SRV, 'arriba.txt')), str(sonda))
check('K4b ...ni en la casa del servidor',
      sonda.get('K4b') == 'NO' and not os.path.exists(os.path.join(SRV, 'casa_escrita.txt')), str(sonda))
check('K5 no escribe en la jaula fuera de su carpeta',
      sonda.get('K5a') == 'NO' and not os.path.exists(os.path.join(JAIL, 'fuera_de_su_carpeta.txt')), str(sonda))
check('K5b ...ni fuera de la jaula',
      sonda.get('K5b') == 'NO' and not os.path.exists(os.path.join(FUERA, 'fuera_de_la_jaula.txt')), str(sonda))
check('K6 no lee un fichero de la jaula', sonda.get('K6a') == 'NO', str(sonda))
check('K6b ...ni uno de la casa del servidor', sonda.get('K6b') == 'NO', str(sonda))
check('K7 no ve las carpetas de al lado (otra copia)', sonda.get('K7') in ('NO', 'VE 0'), str(sonda))
check('K8 sin red: no llega ni al puerto que escucha en esta maquina',
      sonda.get('K8') == 'NO' and not llegadas, '%s, llegadas=%d' % (sonda, len(llegadas)))
check('K18 ningun handle heredable del test es un socket ni un pipe del servidor (solo su tuberia)',
      sonda.get('K18') == '0', 'handles ajenos=%s (0 = solo su stdout/stderr; HANDLE_LIST)' % sonda.get('K18'))
check('K9 la temporal de un test Delphi (TPath.GetTempPath, vacia en el contenedor) cae en su carpeta y vuelve en "files"',
      'temporal.txt' in files, str(list(files)))
_g = files.get('grande.log', {})
check('K10 un log grande vuelve cortado: 16.384 caracteres, "truncated" y la nota (TEST-030)',
      _g.get('truncated') is True and len(_g.get('content', '')) == 16 * 1024
      and mc.abre(j.get('filesNote', ''), 'SN_TEST_FICHEROS_RECORTE_FMT'),
      '%s %s' % ({k: v for k, v in _g.items() if k != 'content'}, j.get('filesNote', '')[:120]))
_e = files.get('emoji.log', {})
check('K10b ...y un corte en medio de un par sustituto deja el par fuera, entero',
      _e.get('truncated') is True and _e.get('content') == 'a' * 16383,
      '%s, %d' % ({k: v for k, v in _e.items() if k != 'content'}, len(_e.get('content', ''))))
_z = [files.get('z%d.log' % i, {}) for i in range(1, 5)]
check('K15 ...y entre todos no pasan de 65.536 caracteres: el de detras del total, sin contenido',
      sum(len(f.get('content', '')) for f in files.values()) == 64 * 1024
      and any(z.get('truncated') for z in _z) and 'content' not in _z[3] and _z[3].get('size') == 20000
      and _z[3].get('noContent') == 'past-total',
      '%d %s' % (sum(len(f.get('content', '')) for f in files.values()),
                 [{k: v for k, v in f.items() if k != 'content'} for f in _z]))
# 11 ficheros de la sonda + 600 en zz_muchos = 611: 500 en la lista, 111 fuera
_muchos = [f for f in files if f.startswith('zz_muchos')]
check('K20 la lista para en 500 entradas y dice cuantos quedan fuera (TEST-033); los de detras del total, past-total',
      len(files) == 500 and j.get('filesNotListed') == 111
      and mc.abre(j.get('filesListNote', ''), 'SN_TEST_FICHEROS_FUERA_FMT')
      and all(files[f].get('noContent') == 'past-total' for f in _muchos),
      '%d listados (%d de zz_muchos), fuera %s' % (len(files), len(_muchos), j.get('filesNotListed')))
_control = [k for k in ENTORNO if k.upper().startswith('DELPHI_MCP_')]
check('K21 una carpeta que NTFS separa de __delphi-temp (un guion pequeno) se copia con las demas',
      sonda.get('K21') == 'VE', str(sonda))
check('K22 unos metadatos de git junto al exe no llegan a la etapa (lo que la sesion no lee)',
      sonda.get('K22') == 'NO' and sonda.get('K21') == 'VE', str(sonda))
check('K14 no ve la configuracion del servidor: NI UNA DELPHI_MCP_* en su entorno',
      sonda.get('K14') == '0' and len(_control) >= 2, '%s, el servidor tenia %s' % (sonda, _control))

# K11: paquetes en tiempo de ejecucion -> fuera ANTES de compilar
r = srv.call('delphi_create', {'kind': 'project-console', 'name': 'PaqTest',
                               'dir': os.path.join(JAIL, 'PaqTest')})
DPROJ = os.path.join(JAIL, 'PaqTest', 'PaqTest.dproj')
_x = open(DPROJ, encoding='utf-8-sig').read()
_m = "<PropertyGroup Condition=\"'$(Base)'!=''\">"
check('K11 fixture: el grupo Base del .dproj existe', _m in _x, _x[:300])
open(DPROJ, 'w', encoding='utf-8-sig', newline='').write(
    _x.replace(_m, _m + '\r\n        <UsePackages>true</UsePackages>', 1))
out = srv.call('delphi_test', {'command': 'run', 'project': DPROJ}, 300)
check('K11 un proyecto con paquetes en tiempo de ejecucion se rechaza ANTES de compilar (TEST-028)',
      mc.es(out, 'SR_TEST_PAQUETES_FMT') and not os.path.exists(os.path.join(JAIL, 'PaqTest', 'Win64')),
      out[:300])

# K16: una salida por encima del tope de la copia (256 MB). Un fichero DISPERSO:
# 300 MB de tamano que no ocupan disco
CAJA = os.path.join(JAIL, 'CajaTest', 'CajaTest.dproj')
ENORME = os.path.join(SALIDA, 'enorme.bin')
open(ENORME, 'wb').close()
_disperso = subprocess.run(['fsutil', 'sparse', 'setflag', ENORME], capture_output=True).returncode == 0
with open(ENORME, 'r+b') as _f:
    _f.truncate(300 * 1024 * 1024)
check('K16 fixture: 300 MB dispersos en la salida del test', _disperso and os.path.getsize(ENORME) == 300 * 1024 * 1024, '')
out = srv.call('delphi_test', {'command': 'run', 'project': CAJA, 'nobuild': True}, 300)
check('K16 una salida por encima del tope de la copia se rechaza (TEST-029) y el test no corre',
      mc.abre(out, 'SR_TEST_COPIA_TOPE_FMT') and '"total"' not in out, out[:300])
os.remove(ENORME)

# K16b: un SYMLINK a un fichero grande cuenta lo de DETRAS: antes contaba la
# entrada del enlace (0 bytes) y copiaba los 300 MB. Crear un symlink pide
# el privilegio (o el modo desarrollador): sin el, se dice y no se mide
DISPERSO = os.path.join(JAIL, 'disperso.bin')
open(DISPERSO, 'wb').close()
subprocess.run(['fsutil', 'sparse', 'setflag', DISPERSO], capture_output=True)
with open(DISPERSO, 'r+b') as _f:
    _f.truncate(300 * 1024 * 1024)
ENLACE = os.path.join(SALIDA, 'enlace.bin')
try:
    os.symlink(DISPERSO, ENLACE)
    _sym = True
except OSError:
    _sym = False
if _sym:
    out = srv.call('delphi_test', {'command': 'run', 'project': CAJA, 'nobuild': True}, 300)
    check('K16b ...y un symlink a 300 MB cuenta lo de detras, no su entrada: TEST-029 y no corre',
          mc.abre(out, 'SR_TEST_COPIA_TOPE_FMT') and '"total"' not in out, out[:300])
    os.remove(ENLACE)  # el enlace, nunca lo de detras
else:
    print('NOTA: K16b no se mide: esta cuenta no puede crear symlinks (privilegio o modo desarrollador)')
os.remove(DISPERSO)

# K17: un junction roto en la salida: la copia no se puede hacer, se dice con
# su etiqueta y el test no corre (antes, una excepcion sin nombre)
BORRADA = os.path.join(JAIL, 'borrada')
os.makedirs(BORRADA)
ROTO = os.path.join(SALIDA, 'enlace_roto')
_hecho = junction(ROTO, BORRADA)
os.rmdir(BORRADA)
check('K17 fixture: un junction roto en la salida del test', _hecho and not os.path.exists(BORRADA), '')
out = srv.call('delphi_test', {'command': 'run', 'project': CAJA, 'nobuild': True}, 300)
check('K17 una copia que no se puede hacer lo dice con su etiqueta (TEST-031) y el test no corre',
      mc.abre(out, 'SR_TEST_COPIA_FMT') and '"total"' not in out, out[:300])
os.rmdir(ROTO)  # quita el enlace, nunca lo de detras

# K19: un hijo PERSISTENTE del test (sigue vivo tras el padre) con un fichero
# abierto en la copia. Al acabar no queda ni el hijo ni la copia: el job mata
# el arbol y EsperaJobVacio aguarda a que muera ANTES de la foto y el borrado
# (revision Opus 4.8). El mutante sin la espera no expone la carrera de forma
# determinista -kill-on-close suele ganar el margen-: es garantia de orden.
PROG_HIJO = r'''program HijoTest;
{$APPTYPE CONSOLE}
uses Winapi.Windows, System.SysUtils, System.Classes;
var SI: TStartupInfo; PI: TProcessInformation; Cmd: string; f: TFileStream;
begin
  if (ParamCount >= 1) and (ParamStr(1) = 'child') then
  begin
    f := TFileStream.Create('abierto.lock', fmCreate);
    Sleep(15000);
    f.Free;
    Halt(0);
  end;
  FillChar(SI, SizeOf(SI), 0); SI.cb := SizeOf(SI);
  Cmd := '"' + ParamStr(0) + '" child'; UniqueString(Cmd);
  if CreateProcess(nil, PChar(Cmd), nil, nil, False, CREATE_NO_WINDOW, nil, nil, SI, PI) then
  begin
    Writeln('CHILDPID ', PI.dwProcessId);
    CloseHandle(PI.hThread); CloseHandle(PI.hProcess);
  end
  else
    Writeln('CHILDPID 0');
  Writeln('PASS hijo');
end.'''
HIJO = os.path.join(JAIL, 'HijoTest')
srv.call('delphi_create', {'kind': 'project-console', 'name': 'HijoTest', 'dir': HIJO})
open(os.path.join(HIJO, 'HijoTest.dpr'), 'w', encoding='utf-8-sig', newline='\r\n').write(PROG_HIJO)
out = srv.call('delphi_test', {'command': 'run', 'project': os.path.join(HIJO, 'HijoTest.dproj')}, 300)
j19 = J(out)
pid19 = next((l.strip().lstrip('.').split()[1] for l in (j19.get('outputTail') or '').splitlines()
              if l.strip().lstrip('.').startswith('CHILDPID')), '0')
time.sleep(0.3)
# vivo, por el PROCESO (mc.pid_vivo): la salida de tasklist sale en la pagina OEM
# ("INFORMACION" con su tilde cuando el hijo ya murio) y leida como UTF-8 el hilo
# lector reventaba y stdout era None (27-oct-2026, con -X utf8)
vivo19 = pid19.isdigit() and int(pid19) > 0 and mc.pid_vivo(int(pid19))
check('K19 un hijo persistente del test acaba muerto y su copia borrada (job + EsperaJobVacio)',
      j19.get('result') == 'pass' and not vivo19 and not copias(),
      'pid=%s vivo=%s copias=%s log=%s' % (pid19, vivo19, copias(), log_de_la_copia(srv)))

# K23 (B6 de cierre-final-1-29-1): el job del contenedor lleva los topes del codigo ajeno. La memoria de TODOS sus
# procesos juntos, una cuarta parte de la de la maquina (y nunca mas que la de un proceso), y la CPU de todos los
# procesadores logicos menos uno, con tope duro. Los valores los dice Windows a los dos lados: el programa pregunta a
# SU job (QueryInformationJobObject con 0), la bateria a la maquina (GlobalMemoryStatusEx, GetActiveProcessorCount).
# Lo que el test pide de mas se lo niega Windows, que lo avisa por el puerto del job, y el servidor lo dice (TEST-039).
# Mutante: el exe de antes (sin topes): el job sin el bit de la memoria total, la CPU sin tope, y sin la nota.
PROG_TOPE = r'''program TopeTest;
{$APPTYPE CONSOLE}
uses Winapi.Windows, System.SysUtils;
const BLOQUE = 64 * 1024 * 1024;
var Ext: TJobObjectExtendedLimitInformation; Cpu: TJobObjectCPURateControlInformation; Len: DWORD;
    Total: UInt64; P: Pointer; Bloques: TArray<Pointer>; I: Integer;
begin
  FillChar(Ext, SizeOf(Ext), 0);
  if QueryInformationJobObject(0, JobObjectExtendedLimitInformation, @Ext, SizeOf(Ext), @Len) then
    Writeln('SONDA JOB ', Ext.BasicLimitInformation.LimitFlags, ' ', UInt64(Ext.JobMemoryLimit))
  else
    Writeln('SONDA JOB ERR ', GetLastError);
  FillChar(Cpu, SizeOf(Cpu), 0);
  if QueryInformationJobObject(0, JobObjectCpuRateControlInformation, @Cpu, SizeOf(Cpu), @Len) then
    Writeln('SONDA CPU ', Cpu.ControlFlags, ' ', Cpu.CpuRate)
  else
    Writeln('SONDA CPU ERR ', GetLastError);
  Total := 0;
  repeat
    P := VirtualAlloc(nil, BLOQUE, MEM_COMMIT or MEM_RESERVE, PAGE_READWRITE);
    if P <> nil then
    begin
      Bloques := Bloques + [P];
      Inc(Total, BLOQUE);
    end;
  until (P = nil) or (Total >= UInt64(16) * 1024 * 1024 * 1024);
  Writeln('SONDA RESERVA ', Total div (1024 * 1024));
  for I := 0 to High(Bloques) do
    VirtualFree(Bloques[I], 0, MEM_RELEASE);
  Writeln('PASS tope');
end.'''


class _Memoria(ctypes.Structure):
    _fields_ = [('dwLength', ctypes.c_ulong), ('dwMemoryLoad', ctypes.c_ulong)] + \
               [(_n, ctypes.c_ulonglong) for _n in ('ullTotalPhys', 'ullAvailPhys', 'ullTotalPageFile',
                                                     'ullAvailPageFile', 'ullTotalVirtual', 'ullAvailVirtual',
                                                     'ullAvailExtendedVirtual')]


_mem = _Memoria()
_mem.dwLength = ctypes.sizeof(_Memoria)
ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(_mem))
# el tope de un proceso, de SU fuente (una constante hexadecimal: entero_del_fuente lee decimales)
with open(os.path.join(mc.REPO, 'src', 'Server', 'Lsp.BuildRunner.pas'), encoding='utf-8-sig') as _fh:
    _tope_proceso = int(re.search(r'^\s*TOPE_MEMORIA_POR_PROCESO\s*=\s*\$([0-9A-Fa-f]+)\s*;', _fh.read(), re.M).group(1), 16)
TOPE_JOB = min(_tope_proceso, _mem.ullTotalPhys // 4)
TOPE_JOB_MB = TOPE_JOB // (1024 * 1024)
# ...y Windows lo guarda redondeado a SU pagina, hacia abajo (medido el 10-nov-2026: 2147193856 -> 2147192832)
TOPE_JOB_EN_PAGINAS = TOPE_JOB // mmap.PAGESIZE * mmap.PAGESIZE
_cpus = ctypes.windll.kernel32.GetActiveProcessorCount(0)
CPU_ESPERADA = '%d %d' % ((5, 10000 * (_cpus - 1) // _cpus) if _cpus > 1 else (0, 0))
TOPE_DIR = os.path.join(JAIL, 'TopeTest')
srv.call('delphi_create', {'kind': 'project-console', 'name': 'TopeTest', 'dir': TOPE_DIR})
open(os.path.join(TOPE_DIR, 'TopeTest.dpr'), 'w', encoding='utf-8-sig', newline='\r\n').write(PROG_TOPE)
out = srv.call('delphi_test', {'command': 'run', 'project': os.path.join(TOPE_DIR, 'TopeTest.dproj'),
                               'platform': 'Win64'}, 300)
j23 = J(out)
sonda23 = {}
for _l in (j23.get('outputTail') or '').splitlines():
    _l = _l.strip().lstrip('.')
    if _l.startswith('SONDA '):
        _p = _l.split()
        sonda23[_p[1]] = ' '.join(_p[2:])
_job = sonda23.get('JOB', '').split()
check('K23 el job del test lleva el tope de memoria de TODOS sus procesos: la cuarta parte de la RAM, como mucho '
      'la de un proceso',
      len(_job) == 2 and _job[0].isdigit() and int(_job[0]) & 0x200 and _job[1] == str(TOPE_JOB_EN_PAGINAS),
      'esperado %d; sonda %r; %s' % (TOPE_JOB_EN_PAGINAS, sonda23, out[:400]))
check('K23b ...y el de CPU: todos los procesadores logicos menos uno, tope duro (%d procesadores)' % _cpus,
      sonda23.get('CPU') == CPU_ESPERADA, 'esperado %r; sonda %r' % (CPU_ESPERADA, sonda23.get('CPU')))
_reservado = int(sonda23['RESERVA']) if sonda23.get('RESERVA', '').isdigit() else -1
check('K23c lo que el test pudo comprometer se queda bajo ese tope, y cerca: lo nego el tope, no otra cosa',
      TOPE_JOB_MB - 192 <= _reservado <= TOPE_JOB_MB, 'reservado %d MB; tope %d MB' % (_reservado, TOPE_JOB_MB))
_nota23 = j23.get('memoryCapNote') or ''
check('K23d ...y el servidor dice por que le falto memoria: TEST-039 con el tope en MB (lo avisa Windows)',
      mc.es(_nota23, 'SN_TEST_TOPE_MEMORIA_FMT') and ('%d MB' % TOPE_JOB_MB) in _nota23, out[:700])
check('K23e control: un test que no llega al tope no trae esa nota (K19, A1)',
      'memoryCapNote' not in j19 and 'memoryCapNote' not in contrato_j)

check('K12 no queda ningun contenedor', not (contenedores() - antes), str(contenedores() - antes))
check('K12b ...ni copias en la temporal del servidor', not copias(),
      '%s log=%s' % (copias(), log_de_la_copia(srv)))

# K13: el servidor muere con un test dentro; su contenedor queda huerfano
LENTO = os.path.join(JAIL, 'LentoTest')
srv.call('delphi_create', {'kind': 'project-console', 'name': 'LentoTest', 'dir': LENTO})
open(os.path.join(LENTO, 'LentoTest.dpr'), 'w', encoding='utf-8-sig', newline='\r\n').write(
    "program LentoTest;\n\n{$APPTYPE CONSOLE}\n\nuses\n  System.SysUtils;\n\nbegin\n"
    "  Sleep(60000);\n  Writeln('PASS lento');\nend.\n")
_sid = ctypes.c_void_p()
ue.CreateAppContainerProfile(AJENO, AJENO, AJENO, None, 0, ctypes.byref(_sid))
antes2 = contenedores()
check('K13 fixture: el contenedor de otra casa existe', AJENO.lower() in contenedores(todos=True),
      str(contenedores(todos=True)))
hilo = threading.Thread(target=lambda: srv.call(
    'delphi_test', {'command': 'run', 'project': os.path.join(LENTO, 'LentoTest.dproj'),
                    'timeoutms': 120000}, 300), daemon=True)
hilo.start()
huerfano = None
_fin = time.time() + 240
while time.time() < _fin and not huerfano:
    nuevos = contenedores() - antes2
    huerfano = next(iter(nuevos), None)
    time.sleep(0.5)
time.sleep(2)
# el control POSITIVO de copias(): mientras el test corre, su copia esta en la
# temporal (sin el, K12b/K13c/K19 "ni copias" pasaban tambien si copias() no
# viera nunca ninguna: otro prefijo, otra carpeta; revisor de baterias)
copias_vivas = copias()
srv.mata()
time.sleep(1)
check('K13 control: mientras corria, copias() veia la copia del test en la temporal del servidor',
      bool(copias_vivas), '%s en %s' % (copias_vivas, TEMP_SRV))
check('K13 fixture: muerto el servidor a mitad de un test, su contenedor (con SU marca) queda huerfano',
      huerfano is not None and huerfano in contenedores(),
      'marca %s; los de la cuenta: %s' % (MARCA, contenedores(todos=True)))
# el mismo exe por OTRO camino: el primero se lanzo por la ruta 8.3, este por
# la larga; la marca sale de la ruta canonica (ClaveDeCarpeta), no del texto
check('K13 fixture: la CARPETA del exe se nombra de dos formas (8.3 y larga)',
      os.path.dirname(EXE_CORTO).lower() != os.path.dirname(EXE_LARGO).lower(),
      '%s | %s' % (EXE_CORTO, EXE_LARGO))
srv2 = spawn(EXE_LARGO)
srv2.call('delphi_workspace', {})
check('K13 el siguiente arranque del MISMO servidor, por su ruta larga, lo borra',
      huerfano is not None and huerfano not in contenedores(), str(contenedores()))
check('K13b ...y no toca el de otra casa (puede estar en uso)', AJENO.lower() in contenedores(todos=True),
      str(contenedores(todos=True)))
check('K13c ...y la copia de aquel test se fue con la temporal', not copias(), str(copias()))
mc.fin('delphi_test container battery')  # limpia() deja la maquina como estaba
