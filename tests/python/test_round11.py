"""E2E battery for v0.64.0-beta - the field round-11 findings.

The fifth wave: a security audit of the surfaces nobody had attacked yet, and
a MAINTENANCE job on code another agent had written. Two things came out of
it that a reviewer would call the same mistake in two places: a tool doing
work on the caller's behalf without asking the jail first.

  S1  a .rc cannot make the resource compiler read outside the jail
      (it read C:\\Windows\\win.ini, and then the server's own settings.ini -
      the file the AuthToken lives in - into a downloadable .res)
  S2  add-profile goes through the same host gate as the raw probe
      (writing a profile and then "testing" it was a port scanner)
  S3  remove-profile exists, because profiles live outside the workspace and
      nothing else here could clean one up
  R1  rename says WHERE it looked, and refuses when a lookalike resolves
      elsewhere (it said applicable:true and left a sibling project broken)
  R2  the definition change carries an anchor, like every other change
  C1  delphi_test with only "project" means run
  C2  delphi_config accepts unit= as well as path=
  C3  delphi_projects says which folders a project compiles against

Usage:  python tests/python/test_round11.py [path-to-DelphiLspMcp.exe]
"""
import json, os
import mcp_cliente as mc
from mcp_cliente import check

SRC = mc.exe_origen()
# la carpeta de la bateria; la JAULA es una subcarpeta, para que lo que tiene
# que estar FUERA de ella (S4) quede tambien dentro de la carpeta de la bateria
# y no suelto en la raiz comun
TOP = mc.carpeta('round11')
BASE = os.path.join(TOP, 'jaula')
# el conversor de estilos vive junto al servidor: sin el, command=build para
# antes de llegar al .rc y no se puede comprobar su jaula
EXE = mc.copia_exe(BASE, con_conversor=True)


def spawn(extra_env=None):
    env = {'DELPHI_MCP_ROOTS': BASE, 'DELPHI_MCP_ALLOW_TESTS': '1'}
    env.update(extra_env or {})
    # plazo de 900 s: aqui se compila
    return mc.Stdio(EXE, mc.entorno(env), nombre='r11', t=900)


def J(t):
    try:
        return json.loads(t)
    except Exception:
        return {}


A = spawn()

# ---------------------------------------------- S1: the .rc as a file reader --
ST = os.path.join(BASE, 'styles')
os.makedirs(ST)
open(os.path.join(ST, 'a.style'), 'w', encoding='utf-8', newline='\r\n').write(
    "object TStyleContainer\r\n  object TRectangle\r\n    StyleName = 'x'\r\n  end\r\nend\r\n")
RC = os.path.join(ST, 'a.rc')
open(RC, 'w', encoding='utf-8', newline='\r\n').write(
    'AUDSEC RCDATA "C:\\Windows\\win.ini"\r\n')
r = A.call('delphi_styles', {'command': 'build', 'path': ST}, t=300)
check('S1 un .rc que apunta FUERA de la jaula: no se compila',
      mc.abre(r, 'SR_STYLES_RC_OUTSIDE_FMT'), r[:300])
check('S1 ...y no queda ningun .res con eso dentro',
      not os.path.exists(os.path.join(ST, 'a.res')), os.listdir(ST))
open(RC, 'w', encoding='utf-8', newline='\r\n').write(
    'MIESTILO RCDATA "a.bin.style"\r\n')
r = A.call('delphi_styles', {'command': 'build', 'path': ST}, t=300)
# (el conversor de estilos vive junto al servidor desplegado, no junto a esta
# copia; lo que se comprueba aqui es que el rechazo NO es por la jaula)
check('S1 un .rc con rutas de dentro no lo veta la jaula (y el build de estilos SI corre)',
      not mc.es(r, 'SR_STYLES_RC_OUTSIDE_FMT') and not mc.es(r, 'SR_JAIL_FMT') and
      not mc.abre(r, 'SR_STYLES_NO_CONVERTER') and mc.resultado(r) != 'NO_ANSWER' and
      os.path.exists(os.path.join(ST, 'a.res')), (r[:250], os.listdir(ST)))
open(RC, 'w', encoding='utf-8', newline='\r\n').write(
    'ESCAPE RCDATA "..\\..\\..\\..\\Windows\\win.ini"\r\n')
r = A.call('delphi_styles', {'command': 'build', 'path': ST}, t=300)
check('S1 ...y un ..\\..\\ tampoco cuela', mc.abre(r, 'SR_STYLES_RC_OUTSIDE_FMT'), r[:250])

# ------------------------------------------------------- S2/S3: los perfiles --
# Sin tocar lo real (revisor de baterias de la 1.27): un perfil creado de verdad deja su
# .profile en el APPDATA y su asiento en el HKCU del IDE, y una prueba no los toca (S2 lo hacia
# con el IDE cerrado). Lo que se mide es la PUERTA del host, contra el paclient de mentira y un
# APPDATA de prueba: con el host permitido la llamada LLEGA a paclient (su registro lo dice) y
# el falso no crea el .profile, asi que el servidor no escribe asiento (Mcp.Tools.PAServer: solo
# con exit 0 y el fichero en disco). El borrado de verdad, con la copia del asiento, lo mide
# test_get_sdk_1230
r = A.call('delphi_paserver', {'command': 'add-profile', 'name': 'r11probe',
                                'host': '198.51.100.9', 'port': '64211',
                                'password': 'x', 'platform': 'Linux64'}, t=300)
check('S2 crear un perfil hacia un host no permitido: RECHAZADO',
      mc.rechazado(r) and mc.es(r, 'SR_PASERVER_HOST_DENIED_FMT') and 'RemoteHosts' in r, r[:250])
AD_R11, _ = mc.appdata_perfil(TOP, 'otro-r11', '192.0.2.1', 'Linux64')
SCR_R11 = os.path.join(TOP, 'scratch-r11')
os.makedirs(SCR_R11)
LOG_R11 = os.path.join(TOP, 'paclient-r11.log')
B = spawn({'DELPHI_MCP_REMOTE_HOSTS': '198.51.100.9', 'APPDATA': AD_R11,
           'DELPHI_MCP_PACLIENT': mc.paclient_falso('round11'), 'MCP_STUB_SCRATCH': SCR_R11,
           'MCP_STUB_LOG': LOG_R11})
try:
    r = B.call('delphi_paserver', {'command': 'add-profile', 'name': 'r11probe',
                                   'host': '198.51.100.9', 'port': '64211',
                                   'password': 'x', 'platform': 'Linux64'}, t=300)
    llamadas = open(LOG_R11, encoding='utf-8').read() if os.path.isfile(LOG_R11) else ''
    nacidos = [f for _, _, fs in os.walk(AD_R11) for f in fs if f.lower() == 'r11probe.profile']
    # con el IDE abierto el servidor lo dice antes de llamar (PAS-029): un SALTO que se ve
    if mc.es(r, 'SR_PASERVER_IDE_OPEN'):
        print('SKIP S2 (control): el IDE esta abierto en esta maquina (PAS-029)')
    else:
        check('S2 con el host permitido la puerta deja pasar: llega a paclient (el de mentira, que no '
              'crea el perfil) y no nace nada', not mc.es(r, 'SR_PASERVER_HOST_DENIED_FMT') and
              'r11probe' in llamadas and not nacidos, (r[:250], llamadas[-300:], nacidos))
    r = B.call('delphi_paserver', {'command': 'remove-profile', 'name': 'no-existe-r11'}, t=120)
    check('S3 borrar un perfil que no existe se explica', mc.rechazado(r) and mc.es(r, 'SR_PASERVER_NO_PROFILE_FMT'), r[:200])
finally:
    B.mata()

# ------------------------------------------------- R1/R2: el rename honesto --
P1 = os.path.join(BASE, 'Lib')
r = A.call('delphi_create', {'kind': 'project-console', 'name': 'Lib', 'dir': P1})
assert mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r
UCALC = os.path.join(P1, 'UCalc.pas')
open(UCALC, 'w', encoding='utf-8', newline='\r\n').write(
    'unit UCalc;\n\ninterface\n\ntype\n  TCalc = class\n  public\n'
    '    function Doble(A: Integer): Integer;\n  end;\n\n'
    'implementation\n\nfunction TCalc.Doble(A: Integer): Integer;\nbegin\n'
    '    Result := A * 2;\nend;\n\nend.\n')
r = A.call('delphi_config', {'project': os.path.join(P1, 'Lib.dproj'),
                              'command': 'add-unit', 'unit': UCALC})
check('C2 delphi_config acepta unit= como alias de path= (y la unit ENTRA en el proyecto)',
      not mc.fallo(r) and 'UCalc' in open(os.path.join(P1, 'Lib.dpr'), encoding='utf-8-sig').read() and
      'UCalc.pas' in open(os.path.join(P1, 'Lib.dproj'), encoding='utf-8-sig').read(), r[:250])
j = J(A.call('delphi_rename_symbol', {'path': UCALC, 'line': 7, 'character': 14,
                                       'newname': 'Triple'}, t=600))
check('R1 el rename dice DONDE ha buscado', bool(j.get('scope')), str(j)[:300])
defchg = [c for c in mc.aciertos(j, 'changes') if c.get('kind') == 'definition']
if defchg:
    check('R2 el cambio de la definicion trae su linea tal cual (text), como los demas',
          all(c.get('text') and 'anchor' not in c for c in defchg), str(defchg)[:250])
else:
    print('NOTA: R2 no se mide: el motor devolvio la definicion entre los usos (no hay cambio "definition")')

# ------------------------------------------------------------------ C1/C3 ----
T = os.path.join(BASE, 'MiTest')
r = A.call('delphi_create', {'kind': 'project-console', 'name': 'MiTest', 'dir': T})
assert mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r
open(os.path.join(T, 'MiTest.dpr'), 'w', encoding='utf-8-sig', newline='\r\n').write(
    "program MiTest;\n\n{$APPTYPE CONSOLE}\n\nuses\n  System.SysUtils;\n\nbegin\n"
    "  Writeln('PASS uno');\nend.\n")
r = A.call('delphi_test', {'project': os.path.join(T, 'MiTest.dproj')}, t=900)
check('C1 delphi_test con solo "project" se entiende como run',
      # el JSON de un run, con su campo result ('result' suelto lo traia cualquier
      # texto; revisor de baterias, 18-oct-2026)
      not mc.es(r, 'SR_TEST_NEED_PATH') and 'result' in (mc.como_json(r) or {}), r[:250])
A.call('delphi_config', {'project': os.path.join(T, 'MiTest.dproj'),
                          'command': 'add-searchpath', 'path': P1})
j = J(A.call('delphi_projects', {}))
mit = [p for p in mc.ficheros(j, 'projects') if p.get('name') == 'MiTest.dproj']
check('C3 delphi_projects dice contra que carpetas compila',
      bool(mit) and bool(mit[0].get('compilesAgainst')), str(mit)[:300])

# ------------------------------------------------ los dos MUROS derribados --
# W1: coser un cambio que toca N sitios del MISMO fichero era N llamadas sin
# atomicidad, o N+3 con ella. Ahora es una, y con red.
W = os.path.join(BASE, 'UCose.pas')
open(W, 'w', encoding='utf-8', newline='\r\n').write(
    'unit UCose;\ninterface\ntype\n  TCosa = class\n  private\n    FA: Integer;\n'
    '  public\n    procedure Uno;\n    procedure Dos;\n  end;\nimplementation\nend.\n')
edits = json.dumps([{"old": "    FA: Integer;", "new": "    FA: Integer;\r\n    FB: string;"},
                    {"old": "    procedure Uno;", "new": "    procedure Uno(A: Integer);"},
                    {"old": "    procedure Dos;", "new": "    procedure Dos(B: string);"}])
r = A.call('delphi_edit', {'path': W, 'edits': edits})
disk = open(W, encoding='utf-8').read()
check('W1 tres ediciones sobre un fichero en UNA llamada',
      mc.abre(r, 'SN_PATCH_EDITS_OK_FMT') and ' 3 ' in r.split('\n', 1)[0] and 'FB: string;' in disk and 'Uno(A: Integer)' in disk, r[:250])
bad = json.dumps([{"old": "    procedure Uno(A: Integer);", "new": "    procedure Uno(A, C: Integer);"},
                  {"old": "ESTA LINEA NO EXISTE", "new": "x"}])
r = A.call('delphi_edit', {'path': W, 'edits': bad})
check('W1 si una falla, se deshacen TODAS (byte a byte)',
      mc.abre(r, 'SR_PATCH_EDITS_ROLLED_FMT') and open(W, encoding='utf-8').read() == disk, r[:250])
r = A.call('delphi_edit', {'path': W, 'edits': 'esto no es json'})
check('W1 un "edits" que no es JSON se explica', mc.rechazado(r) and mc.es(r, 'SR_PATCH_EDITS_JSON_FMT'), r[:200])

# W2: orientarse en codigo ajeno costaba un delphi_read por fichero
jd = J(A.call('delphi_symbols', {'path': P1}))
check('W2 delphi_symbols sobre una CARPETA resume todas sus units',
      jd.get('total', 0) >= 1 and bool(mc.ficheros(jd, 'units')), str(jd)[:250])
ucalc = [u for u in mc.ficheros(jd, 'units') if u.get('unit') == 'UCalc']
# Cada declaracion es un objeto: el texto ENTERO (aunque ocupe varias lineas),
# a que clase pertenece y en que linea esta.
_decls = ucalc[0].get('declares', []) if ucalc else []
check('W2 ...con lo que cada una declara, miembros incluidos',
      any(('Doble' in d.get('decl', '')) or ('Triple' in d.get('decl', ''))
          for d in _decls), str(ucalc)[:250])
check('W2 ...diciendo de que clase es cada miembro y en que linea',
      any(d.get('of') == 'TCalc' and d.get('line') for d in _decls), str(_decls)[:250])

# ------------------------------------ S4: la MISMA puerta, otro compilador --
# {$I} y {$R} meten un fichero en la compilacion. El compilador lo abre con los
# permisos del servidor, y lo que entra sale por dos sitios: dentro del binario
# (que se descarga) y citado palabra por palabra en los errores si no es
# Pascal. Medido: un .txt de fuera volvio como "Undeclared identifier: 'esto'".
FUERA = os.path.join(TOP, 'FUERA-R11.inc')   # fuera de la jaula, dentro de la bateria
open(FUERA, 'w', encoding='utf-8').write('SECRETO_UNO = 1;\n')
PF = os.path.join(BASE, 'Incl')
r = A.call('delphi_create', {'kind': 'project-console', 'name': 'Incl', 'dir': PF})
assert mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r
open(os.path.join(PF, 'Incl.dpr'), 'w', encoding='utf-8-sig', newline='\r\n').write(
    "program Incl;\n\n{$APPTYPE CONSOLE}\n\nconst\n{$I '" + FUERA + "'}\n\n"
    "begin\n  Writeln(SECRETO_UNO);\nend.\n")
r = A.call('delphi_build', {'project': os.path.join(PF, 'Incl.dproj'),
                             'platform': 'Win64', 'config': 'Debug'}, t=900)
check('S4 un {$I} que apunta FUERA de la jaula: no se compila',
      mc.rechazado(r) and mc.es(r, 'SR_BUILD_INCLUDE_OUTSIDE_FMT') and '{$I' in r, r[:250])
check('S4 ...y no viene ni una palabra del fichero de fuera',
      'SECRETO_UNO' not in r, r[:250])
check('S4 ...y es un RECHAZO, no un "Error executing tool"',
      mc.resultado(r) != 'INTERNAL', r[:120])
# S4b: {$R a.res a.rc} - el .rc del que sale el .res es la SEGUNDA ruta de la
# directiva, y brcc32 tambien lo abre con los permisos del servidor (V2 de la
# 1.23: la puerta solo juzgaba la primera hasta el 26-sep-2026; aqui no la
# vigilaba nadie). Y el control: la misma forma con el .rc DENTRO no se niega
RC_FUERA = os.path.join(TOP, 'FUERA-R11.rc')
open(RC_FUERA, 'w', encoding='utf-8').write('1 RCDATA "FUERA-R11.inc"\n')
open(os.path.join(PF, 'dentro.rc'), 'w', encoding='utf-8').write('1 RCDATA "dentro.rc"\n')
for rc, fuera in ((RC_FUERA, True), ('dentro.rc', False)):
    open(os.path.join(PF, 'Incl.dpr'), 'w', encoding='utf-8-sig', newline='\r\n').write(
        "program Incl;\n\n{$APPTYPE CONSOLE}\n{$R *.res}\n{$R Recurso.res '" + rc + "'}\n\n"
        "begin\nend.\n")
    r = A.call('delphi_build', {'project': os.path.join(PF, 'Incl.dproj'),
                                 'platform': 'Win64', 'config': 'Debug'}, t=900)
    if fuera:
        check('S4b un {$R a.res a.rc} con el .rc FUERA de la jaula: no se compila',
              mc.rechazado(r) and mc.es(r, 'SR_BUILD_INCLUDE_OUTSIDE_FMT') and 'FUERA-R11.rc' in r, r[:250])
    else:
        # (revisor de baterias de la 1.27) `not mc.es(...)` pasaba con cualquier otro fallo (un timeout,
        # otra negativa): dejarlo pasar es que el build LLEGA a msbuild y contesta con su resultado (aqui
        # falla, medido: el .rc no es un RcCompile del .dproj y Recurso.res no se genera; da igual, la
        # puerta ya lo dejo pasar)
        check('S4b ...y con el .rc DENTRO la puerta lo deja pasar',
              not mc.fallo(r) and 'success' in J(r) and not mc.es(r, 'SR_BUILD_INCLUDE_OUTSIDE_FMT'), r[:250])
# lo normal sigue compilando: {$R *.res} y un include de dentro
open(os.path.join(PF, 'dentro.inc'), 'w', encoding='utf-8', newline='\r\n').write(
    'SECRETO_UNO = 1;\n')
open(os.path.join(PF, 'Incl.dpr'), 'w', encoding='utf-8-sig', newline='\r\n').write(
    "program Incl;\n\n{$APPTYPE CONSOLE}\n{$R *.res}\n\nconst\n"
    "{$I 'dentro.inc'}\n\nbegin\n  Writeln(SECRETO_UNO);\nend.\n")
r = A.call('delphi_build', {'project': os.path.join(PF, 'Incl.dproj'),
                             'platform': 'Win64', 'config': 'Debug'}, t=900)
check('S4 un include de DENTRO, y el {$R *.res} de siempre, compilan igual',
      J(r).get('success') is True, r[:250])

# ------------------------------------- lo que pidio el refactor (ronda 12) --
BLK = os.path.join(BASE, 'UBloque.pas')
open(BLK, 'w', encoding='utf-8', newline='\r\n').write(
    'unit UBloque;\ninterface\nimplementation\n\nprocedure Uno;\nbegin\n'
    '  Writeln(1);\n  Writeln(2);\nend;\n\nprocedure Dos;\nbegin\n'
    '  Writeln(1);\n  Writeln(2);\nend;\n\nend.\n')
blk = json.dumps([{"old": "  Writeln(1);\n  Writeln(2);", "new": "  Writeln(9);",
                   "occurrence": 2}])
r = A.call('delphi_edit', {'path': BLK, 'edits': blk})
disk = open(BLK, encoding='utf-8').read()
check('M1 un ancla de VARIAS lineas dentro de edits',
      mc.abre(r, 'SN_PATCH_EDITS_OK_FMT') and ' 1 ' in r.split('\n', 1)[0] and disk.count('Writeln(9);') == 1, r[:200])
check('M1 ...y "occurrence" elige cual, sin contar lineas',
      disk.index('Writeln(9);') > disk.index('procedure Dos;'), disk)
amb = json.dumps([{"old": "procedure Uno;\nbegin", "new": "procedure Uno;\nbegin\n  // tocado"},
                  {"old": "  ESTO(1);\n  NO EXISTE(2);", "new": "x"}])
antes = open(BLK, 'rb').read()
r = A.call('delphi_edit', {'path': BLK, 'edits': amb})
check('M1 un bloque que no existe se rechaza y se deshace todo (la primera, que SI cambiaba, tambien)',
      mc.abre(r, 'SR_PATCH_EDITS_ROLLED_FMT') and mc.resultado(r) == 'NOT_FOUND' and
      open(BLK, 'rb').read() == antes, r[:200])
r = A.call('delphi_help', {})
# (revisor de baterias de la 1.27) 'content' a secas salia en cualquier texto: es el mapa (HELP-005) y
# su frase de command=tool name=, con el ejemplo de "content" entre comillas
check('M3 el mapa dice COMO averiguar los parametros de una tool',
      mc.abre(r, 'SN_HELP_TASKS') and 'command=tool name=' in r and '"content"' in r, r[-400:])
r = A.call('delphi_test', {'command': 'run', 'project': 'MiTest'})
check('C9 un NOMBRE de proyecto se explica como tal, no como jaula',
      mc.es(r, 'SR_TEST_NAME_NOT_PATH_FMT') and 'delphi_projects' in r, r[:250])

# ------------------------------- la MISMA raiz, dos puertas mas (ronda 12) --
# S5: el guard del .rc miraba solo las lineas del fichero de arriba. Un .rc
# legal que hace #include de otro colaba cualquier fichero - y por ahi salio
# el settings.ini del servidor, con el token, dentro de un .res descargable.
ST2 = os.path.join(BASE, 'styles2')
os.makedirs(ST2, exist_ok=True)
open(os.path.join(ST2, 'b.style'), 'w', encoding='utf-8', newline='\r\n').write(
    "object TStyleContainer\r\n  object TRectangle\r\n"
    "    StyleName = 'x'\r\n  end\r\nend\r\n")
open(os.path.join(ST2, 'inner.txt'), 'w', encoding='utf-8', newline='\r\n').write(
    'ROBADO RCDATA "C:\\Windows\\win.ini"\r\n')
open(os.path.join(ST2, 'b.rc'), 'w', encoding='utf-8', newline='\r\n').write(
    'LEGIT RCDATA "b.bin.style"\r\n#include "inner.txt"\r\n')
r = A.call('delphi_styles', {'command': 'build', 'path': ST2}, t=300)
# (desde V54 de la 1.23 el .rc de delphi_styles es una LISTA: el #include lo para antes el juez de lista,
# STYLE-056; la segunda barrera, STYLE-023, sigue detras)
check('S5 un #include que trae una ruta de fuera: RECHAZADO',
      (mc.es(r, 'SR_STYLES_RC_OUTSIDE_FMT') or mc.abre(r, 'SR_STYLES_RC_NO_LISTA_FMT')) and 'inner.txt' in r, r[:300])
check('S5 ...y no queda .res con nada dentro',
      not os.path.exists(os.path.join(ST2, 'b.res')), os.listdir(ST2))

# S6: symbols distinguia "existe fuera" de "no existe" - un mapa del disco,
# una llamada cada vez. Ahora el rechazo de jaula es el mismo en los dos casos.
r1 = A.call('delphi_symbols', {'path': 'C:\\Windows\\NoExisteJamas.pas'})
r2 = A.call('delphi_symbols', {'path': SRC})
check('S6 fuera de la jaula: el MISMO rechazo exista o no',
      mc.es(r1, 'SR_JAIL_FMT') and mc.es(r2, 'SR_JAIL_FMT'), (r1[:90], r2[:90]))

# ---------------------------------------- el ultimo muro: borrar de verdad --
# Cinco agentes en un dia dejaron 112 MB de copias que ninguno podia quitar, y
# un .res que no debia existir sobrevivio a su propio borrado, dentro de la
# jaula y descargable. purge=true borra de verdad, y SOLO dentro de la papelera.
PU = os.path.join(BASE, 'purgar.txt')
open(PU, 'w', encoding='utf-8').write('x')
r = A.call('delphi_delete', {'path': PU, 'purge': True})
check('P1 purge sobre un fichero VIVO: RECHAZADO (la papelera no se salta)',
      mc.rechazado(r) and mc.es(r, 'SR_FILE_PURGE_ONLY_TRASH') and os.path.exists(PU), r[:200])
r = A.call('delphi_delete', {'path': PU})
import glob as _glob
_cop = mc.copias(BASE, 'purgar.txt', 'CAJON_BORRADOS')
check('P1 el borrado normal sigue dejando copia', len(_cop) == 1, r[:150])
if _cop:
    r = A.call('delphi_delete', {'path': _cop[0], 'purge': True})
    check('P2 purge de la copia: se va de verdad',
          mc.abre(r, 'SN_FILE_PURGED_FMT') and not os.path.exists(_cop[0]), r[:200])
r = A.call('delphi_delete', {'path': os.path.join(BASE, mc.PAPELERA),
                              'purge': True})
check('P3 la papelera ENTERA no se purga de una (ahi hay copias de otros)',
      mc.rechazado(r) and mc.es(r, 'SR_FILE_PURGE_NOT_ROOT'), r[:200])

A.mata()
mc.fin('round-11 battery')
