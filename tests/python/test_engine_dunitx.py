"""The engine's own DUnitX suite (src/LspUnitTests), run THROUGH the server.

The Python batteries are black-box: a non-Delphi client talks to the exe as
shipped. This is the step below: unit tests of the engine's units (the
encoding detector and its inverses, the designer binary shape and the RTL
round trip, the .dproj hazard scan) written in DUnitX, born through
`delphi_create kind=project-test` (24-sep-2026) and executed here by
`delphi_test run`, so the suite is part of the regression and the tool that
runs tests is measured on a real suite every release. Since 1.11.0 that run
is the LOGIC part of the suite (delphi_test's container sees nothing but the
test's own folder), and the whole suite is run directly by the battery.

Usage:  python tests/python/test_engine_dunitx.py [path-to-DelphiLspMcp.exe]
"""
import json, os, re, shutil, subprocess
import mcp_cliente as mc
from mcp_cliente import check

REPO = mc.REPO
SRCDIR = os.path.join(REPO, 'src')
SUITE = os.path.join(SRCDIR, 'UnitTests', 'LspUnitTests.dproj')
BASE = mc.carpeta('engine-dunitx')
EXE = mc.copia_exe(BASE)

# The jail is the whole repo, like the real workspace: the suite lives in src/
# and the engine units it links include files from sibling folders (the
# node key .inc under src/DesktopNode), which a src-only jail refuses -
# measured the day this battery was born. AllowTests comes from the
# environment, the way a workspace would declare it in settings.ini.
env = mc.entorno({'DELPHI_MCP_ROOTS': REPO, 'DELPHI_MCP_ALLOW_TESTS': '1'})
srv = mc.Stdio(EXE, env, nombre='eng', t=900)  # compilar la suite: hasta 900 s
call = srv.call
def J(t):
    try: return json.loads(t)
    except Exception: return {}

check('la suite existe en src/', os.path.isfile(SUITE), SUITE)
j = J(call('delphi_test', {'command': 'discover', 'path': SUITE}))
names = [p.get('path', '') for p in mc.ficheros(j, 'projects')]
check('discover la reconoce como DUnitX', any('LspUnitTests' in n for n in names) and
      all(p.get('framework') == 'DUnitX' for p in mc.ficheros(j, 'projects') if 'LspUnitTests' in p.get('path', '')), str(j)[:300])

# Since 1.11.0 delphi_test runs a test in a Windows container of its own, on
# a copy of its output folder: it sees nothing else (Lsp.Sandbox). Part of
# this suite is not pure logic and cannot run in there - measured 2-oct-2026:
# LspTests.Foto and LspTests.Motor build their fixtures next to the exe and
# ask the jail about them, which only worked because the exe sat inside the
# roots of whoever launched it, and Motor starts the real DelphiLSP engine.
# So the suite is measured twice: the LOGIC part through delphi_test (the tool
# on a real DUnitX suite, every release), and the WHOLE suite run directly by
# this battery - the harness, not the product - with the roots it needs.
# What is NOT in PURAS runs only in the whole suite: Foto and Motor (measured
# above), GitArgs, which has not been measured inside the container yet, and
# Vigia (1.21.4), which writes a probe key of its own under HKCU - and says
# "not measured" where the process cannot write HKCU (the virtual hive of an
# MSIX-launched process; the service with the IDE is the real measure).
# TReclamoDeDaclTests y TReclamoFueraDeLaCasaTests (LspTests.ReclamaArbol, V9
# de la 1.23) NO estan en PURAS: el reclamo de la DACL de una carpeta nacida
# cerrada es una ESCRITURA de seguridad que el contenedor fail-closed no puede
# hacer (el SID lowbox no esta en las ACE heredables de la casa, medido
# 26-oct-2026), y una carpeta nacida cerrada plantada DENTRO del contenedor
# solo la limpia un servidor con V9 (si no, se queda imborrable y tumba el
# arranque de la siguiente pasada). Las dos se miden en la pasada directa, con
# token completo, que limpia lo suyo; el end-to-end por el servidor real lo
# mide test_casa_ilegible_1230.
# TRestauraEnlaceDuroTests (LspTests.RestauraEnlaceDuro, H2 de la 1.23) tampoco
# esta en PURAS: crea una RUTA LARGA -para la rama de reclamo directo de
# TFotoDeFicheros, la unica que escribe una larga en sitio- que no cabe bajo la
# carpeta, ya larga, del contenedor; se mide en la pasada directa.
PURAS = ('LspTests.Pascal,LspTests.Encodings,LspTests.Dproj,LspTests.DesignerBin,'
         'LspTests.Mensajes,LspTests.Rutas,LspTests.Images,LspTests.Docs,'
         'LspTests.Log,LspTests.LetrasDeRed,LspTests.DesignerMetaGen,LspTests.RutasOrdinal,'
         'LspTests.JuezCompilador')
# el plazo del EJECUTABLE, dicho: sin el son los 120 s por defecto del servidor, y la suite crece
raw = call('delphi_test', {'command': 'run', 'project': SUITE, 'platform': 'Win64',
                           'filter': PURAS, 'timeoutms': 300000}, t=900)
j = J(raw)
if not j:
    print('RESPUESTA CRUDA:', raw[:1200])
check('run: compila y corre', j.get('result') in ('pass', 'fail'), str(j)[:500])
check('run: la parte de logica pasa en su contenedor (0 fallos, sandboxed)',
      j.get('result') == 'pass' and j.get('failed') == 0 and j.get('sandboxed') is True, str(j)[:600])
check('run: veredicto por numeros, no por exit code', j.get('verdictFrom') == 'counts', str(j)[:200])
check('run: exitCode 0', j.get('exitCode') == 0, str(j)[:200])
if j.get('failures'):
    print('FALLOS:', json.dumps(j.get('failures'), ensure_ascii=False)[:1500])
# Si ni siquiera se lanzo dentro de la jaula, el error ya esta contado:
# no lanzar luego el binario directamente (TEST-026/0xC0000142, 3-oct-2026).
if j.get('result') not in ('pass', 'fail'):
    srv.cierra()
    mc.borra(BASE)
    mc.fin('engine-dunitx battery')
EN_CONTENEDOR = j.get('total') or 0
# un filter que DUnitX no casa - un comodin: su TNameFilter casa el principio del
# nombre de un fixture o el nombre entero de un test - corre cero tests y sale con
# 0; la respuesta dice lo que casa (TEST-035). Hermes probo '*WritesFile' y
# 'WritesFile' antes del nombre entero (test completo de la 1.21.0). El binario ya
# esta compilado: nobuild
raw = call('delphi_test', {'command': 'run', 'project': SUITE, 'platform': 'Win64', 'nobuild': True,
                           'filter': '*Pascal*', 'timeoutms': 300000}, t=600)
j2 = J(raw)
check('run: un filter con comodin no corre nada, y filterNote dice lo que casa (TEST-035)',
      j2.get('result') == 'no-tests' and mc.es(j2.get('filterNote', ''), 'SN_TEST_FILTRO_SIN_TESTS_FMT')
      and '*Pascal*' in j2.get('filterNote', ''), str(j2)[:500])

# la suite ENTERA, lanzada directamente: el ejecutable que acaba de compilar
# delphi_test - el que dice su "binary", no una ruta escrita aqui: con otra
# configuracion o salida se corria uno viejo -, en su carpeta, con las raices
# que sus pruebas de la jaula usan
EXE_SUITE = mc.real(j.get('binary') or '')
check('run: dice que binario compilo y corrio, y existe', os.path.isfile(EXE_SUITE), str(j.get('binary')))
# ...desde una COPIA en una carpeta HERMANA de su salida (C6 de la 1.29). Desde la salida del repo
# (src\UnitTests\Win64\Debug) Windows niega a la suite el enlace simbolico (1314, LspTests.Huella), el
# perfil del contenedor (E_ACCESSDENIED, LspTests.Motor) y escribir en HKCU (LspTests.Vigia): 21 tests
# salian "no se mide" y contaban como pasados. Medido el 7-nov-2026 con el mismo exe y la misma consola:
# en una carpeta hermana los 21 se miden (573/573, ninguna NOTA); lo decide la carpeta, por una causa
# sin medir (se achacaba a la capa virtual de la app MSIX, y no era: desde la copia la misma consola
# escribe HKCU). Hermana y no en otro sitio: las fuentes de prueba se buscan desde el exe (DesignerMetaGen,
# Dproj) y lo que crea junto a el tiene que caer en la jaula (medido: copiado al scratchpad, 34 fallos).
COPIA = os.path.join(os.path.dirname(os.path.dirname(EXE_SUITE)), 'CopiaDeLaBateria')
mc.borra(COPIA, fuera='la copia de la suite, junto a su exe')
os.makedirs(COPIA)
EXE_COPIA = os.path.join(COPIA, os.path.basename(EXE_SUITE))
shutil.copy2(EXE_SUITE, EXE_COPIA)
try:
    r = subprocess.run([EXE_COPIA], cwd=COPIA, capture_output=True, timeout=300,
                       env=mc.entorno({'DELPHI_MCP_ROOTS': REPO}))
finally:
    # EL borrador de las baterias, con paciencia: medido el 7-nov-2026, la carpeta se suelta 12 s despues
    # de acabar la suite (deja su __delphi-temp dentro; ningun proceso suyo sigue vivo, si el indexador de
    # Windows), y las 20 pasadas por defecto son ~10 s (un rmtree a secas, que calla, la dejo en la salida)
    mc.borra(COPIA, pasadas=120, fuera='la copia de la suite, junto a su exe')
check('la copia de la suite no se queda en la salida del repo', not os.path.exists(COPIA), COPIA)
salida = (r.stdout + r.stderr).decode('utf-8', 'replace')
# lo que la suite NO midio (LspTests.Comun.NoSeMide): para DUnitX cuenta como pasado; aqui se dice y,
# desde la copia, es un FALLO: en esta maquina se mide todo (7-nov-2026)
no_medidos = [_l[len('NOTA '):] for _l in salida.splitlines() if _l.startswith('NOTA no se mide')]
for _l in no_medidos:
    print('NOTA suite entera: ' + _l)
check('suite entera desde la copia hermana: lo que pide un privilegio (enlace, contenedor, HKCU) se MIDE, '
      'ninguna NOTA no se mide (C6)', not no_medidos, no_medidos[:5])


def cuenta(nombre):
    m = re.search(r'Tests %s\s*:\s*(\d+)' % nombre, salida)
    return int(m.group(1)) if m else -1


j = {'total': cuenta('Found'), 'passed': cuenta('Passed'), 'failed': cuenta('Failed'),
     'errored': cuenta('Errored')}
check('suite entera: corre y cuenta', j['total'] > 0, salida[-600:])
check('suite entera: 0 fallos', j['failed'] == 0 and j['errored'] == 0, salida[-1500:])
# con suelo: un filtro que dejase de casar con casi todo seguiria "verde" con 1
MIN_LOGICA = 451  # medido el 25-dic-2026: 451 de 649 corren en el contenedor (el minimo se habia quedado en 192, de cuando eran 208); 1.38: +3 TDondeSeBuscaTests (LspTests.RutasOrdinal) y +5 LspTests.JuezCompilador; 1.23: +4 LspTests.RutasOrdinal (H1, el juez ordinal de rutas contra el disco, sin privilegios: en PURAS); 1.12.1: +1 LaLineaDeUnObjeto (el lector unico de la linea object); medido el 4-oct-2026: +1 lo publicado antes que lo guardado por codigo (segunda revision); +2 de las secciones de delphi_docs (Hermes); el 3-oct: 154 de 208, +6 imports de Dproj; +16 de las tablas del disenador sacadas del fuente (1.12.0, medidas en su contenedor); +6 de su revision (lo que cortaba una unidad, las clases por su identidad, lo guardado por codigo, el lint con una tabla, los ancestros raros, los ayudantes); solo crece, como MIN_TESTS
check('el filtro de delphi_test corrio la parte de logica: %s de %s, al menos %d' % (
      EN_CONTENEDOR, j['total'], MIN_LOGICA),
      0 < EN_CONTENEDOR < j['total'] and EN_CONTENEDOR >= MIN_LOGICA,
      'contenedor=%s entera=%s' % (EN_CONTENEDOR, j['total']))
MIN_TESTS = 649  # 1.38: +3 TDondeSeBuscaTests (LspTests.RutasOrdinal, en PURAS: las carpetas de la Library del IDE solo se recorren por un simbolo que se declara o se usa en una de ellas), +5 LspTests.JuezCompilador (lo que tarda una pasada del juez de un rename: la que no cabe en lo que le queda al cliente no se lanza) y +3 TCrearCarpetaALaVezTests (LspTests.ReclamaArbol: ocho hilos crean a la vez una carpeta de uno y de tres niveles, y un fichero en el camino falla), medido 646 el 25-dic-2026 (el minimo se habia quedado en 613 con 638 en la suite); 1.35: +1 ElAzarDeAndroidPorSuCodigoYSuSitio (FalloAlAzarDeAndroid con lineas escritas: B1 de test_android_red_1301 ya no mide otro codigo de la cadena), medido 613; +1 LasEntradasSonLasDeLaRtl (P2: EntradasDeCarpeta, la proyeccion de EntradasConDatos, contra GetFileSystemEntries), medido 612; +1 TandaPideLoDeCadaComponente (F2: un --component por cada uno al escribir; el lector, lo de cada uno por su nombre), medido 611; el recuento medido el 16-dic-2026 (610, con LosAvisosIgualesVanJuntos, LoLeidoRepetidoSeLeeUnaVez, LaMemoriaDeLaLlamada y LasLineasClasificanComoSusJueces; el minimo se habia quedado en 253 desde la 1.24, revisor de baterias de la 1.35); 1.24: +2 LspTests.ReclamaArbol (RenombraConReintentos: una carpeta con un fichero abierto dentro rebota con 5 y se insiste medio segundo; un destino que existe sale a la primera); 1.23: +2 LspTests.RestauraEnlaceDuro (H2: el reclamo directo de una ruta larga niega un enlace duro, GUARD-043; segunda barrera); +4 LspTests.RutasOrdinal (H1: igualdad, dentro-de y el limite por el DISCO, y que StartsText/SameText no casan con NTFS); +3 LspTests.ReclamaArbol (V9: el reclamo real de la DACL -no nula, SE_DACL_AUTO_INHERITED, sin SE_DACL_PROTECTED, sin Todos explicito-, la union que no toca su destino, y la guarda fuera de la casa); 1.21.4: +9 LspTests.Vigia (the registry key watcher: silent without changes, a value or a subkey signals once, re-armed it keeps watching, a sibling key does not, it outlives the arming thread, a list asks all, released = none; they pass as 'not measured' where HKCU cannot be written); 1.12.1: +1 LaLineaDeUnObjeto (seis regex de la linea object -> una); 1.12.0: +1 LoPublicadoAntesQueLoGuardado (segunda revision: TListBox aceptaba cualquier propiedad); +2 las secciones de delphi_docs que encontro Hermes (UnaSeccionPorSuTituloComoSeLee, LaQueEnvuelveLaPaginaAcabaEnSuPrimerSubtitulo); +6 de la revision de las tablas del disenador (LoQueCortabaLaUnidad, LasClasesPorSuIdentidad, LoQueSeGuardaPorCodigo, ElLintConUnaTabla, LosAncestrosRaros, LosAyudantesDeUnDefineProperties); -3 la nota de build (se va con las tablas compiladas) y +16 LspTests.DesignerMetaGen; +2 GitArgs de la revision Codex, medido 210/210 en la regresion final del 3-oct; +6 imports de Dproj y +1 nombrador git (3-oct-2026); +3 la nota de las tablas del disenador (la misma build calla, sin build calla, otra build lo dice con las dos; 1.11.2); +2 ClaveDeCarpeta: otras mayusculas fuera de A-Z, la barra final (revision de la 1.11.0); +2 los revisores de la 1.10.0 (la directiva sin cerrar entera, la linea acaba donde cierra su comentario); +8 EL lexico Pascal (Lsp.Pascal: dos barras hasta el final, nada de // en una llave, la cadena no pasa de su linea, // tras una cadena con barras, la cadena de varias lineas, el estado entre lineas, la vista con su largo y sus saltos, cada clase en su sitio) (1.10.0); +9 la revision de la 1.10.0 (una palabra de las etiquetas del indice, el id compuesto y leido igual y sin control, la consulta sin comillas ni signos, las entidades y el meta lejano, un .chm cortado no tumba la lectura; y cuatro UNC del enmascarador: una lista de rutas, pegado a una opcion, doblado dos veces, el extendido y el host raro); +12 la ayuda instalada (la lista del IDE, el .chm por dentro, un nombre corto por ayuda) y lo puro de delphi_docs (juego de caracteres, mapa, puntos, pagina a texto, una seccion, la que no esta, la que redirige, el id de un enlace, el de una pagina, el padre por su forma) (1.10.0); +28 las letras de red de los sitios declarados (cual se conecta, desde que mapeo, a que se entra, que se avisa, el plazo y el reintento), la barra final de una raiz que es la unidad entera, la purga con corte de una raiz en red y el barrido de unidades tras un salto de linea de JSON (1.9.0); +19 la forma declarada de lo que contesta y de lo que escribe git en una letra de red (1.8.2); +5 colgado es en vuelo, callado y quieto; quien espera una notificacion lo esta usando; el motor sin uso se para; el colgado se relanza; el que no contesta UNA peticion no esta colgado (1.8.0); +2 retirar otra vez no acorta la espera de shutdown, y un escritor atascado no cuelga la parada (1.7.11); +3 parar un motor ocupado no lo tumba, el que no contesta se para igual y se apunta, y el que acabo mal se apunta (1.7.10); +1 los sin uso y los que se fueron se cierran (1.7.9); +1 el preguntado ilegible no se calla el 30-sep (1.7.8); +11 el motor parado, el lanzamiento, la fabrica, la cache de configuracion y la carpeta que se va el 29-sep (1.7.7); +1 ZonaDelCambio (decima); 14 encodings + 8 designer + 5 dproj on 24-sep-2026; +14 images/frame/capture-out/deletion on 25-sep; git args, mensajes, pascal, foto hasta el 27-sep; +3 buzon del log y +5 nombradores el 28-sep; +3 troceador/ConSalto/motor el 28-sep (novena); only grows
# el total en la linea del check: subir MIN_TESTS sin adivinarlo
check('suite entera: al menos %d tests, todos pasados (hay %s)' % (MIN_TESTS, j.get('total')),
      j.get('total', 0) >= MIN_TESTS and j.get('passed') == j.get('total'), str(j)[:300])
check('suite entera: exitCode 0', r.returncode == 0, salida[-300:])

# (LspTests.Huella, que planta un enlace simbolico, se corria aqui aparte desde una copia: la suite
# entera ya corre desde la suya, C6 de la 1.29)


srv.cierra()  # salida limpia: suelta el exe y la carpeta se puede borrar
mc.borra(BASE)
mc.fin('engine-dunitx battery')
