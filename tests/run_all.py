"""Run every end-to-end battery against a CLEAN copy of the built server.

Why the copy matters: the server reads a settings.ini sitting next to its
executable, and a dev machine usually has one there (Roots, a Vault). Five
batteries assume a bare server - "no vault configured", "these are the roots I
gave you" - so running them against the build output in place made them fail
for reasons that had nothing to do with the code. Measured 2026-08-25: five
red batteries, zero real bugs. The exe is copied to a scratch folder, alone,
and every battery is pointed at that copy.

Usage:
    python tests/run_all.py [path-to-DelphiLspMcp.exe] [-k substring] [-j N]

-j N runs N batteries at a time (default 1), the longest first, and then, alone and one by one, the ones that share
something of the machine (A_SOLAS). Measured 22-dic-2026: the whole suite takes about two hours in one line and 41-48
minutes in three; it is the same suite and the same verdict - a red one is red, nothing is retried.
"""
import os, sys, glob, hashlib, json, shutil, tempfile, threading, subprocess, time
import mcp_cliente as mc  # borra(): el barrido que puede con lo de solo lectura

# La consola es cp1252, y el error de una bateria puede traer un mensaje de
# Windows en castellano leido con errors='replace' (U+FFFD dentro). Al
# imprimirlo se caia ESTE script, justo cuando explicaba por que una
# bateria salio roja: medido 2026-09-26, test_round20 roja "sin una linea"
# y run_all muerto con UnicodeEncodeError. Lo que no quepa sale como '?'.
sys.stdout.reconfigure(errors='replace')

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, '..'))

args = [a for a in sys.argv[1:]]
only = None
if '-k' in args:
    i = args.index('-k')
    only = args[i + 1]
    del args[i:i + 2]
TANDAS = 1
if '-j' in args:
    i = args.index('-j')
    TANDAS = max(1, int(args[i + 1]))
    del args[i:i + 2]
SRC = args[0] if args else os.path.join(
    REPO, 'src', 'Server', 'Compiled', 'Win64', 'Release', 'DelphiLspMcp.exe')
if not os.path.exists(SRC):
    sys.exit('no encuentro el exe: ' + SRC)

# con el exe compilado, nada mas viejo que sus fuentes: las baterias probarian el codigo de ayer, y
# solo release_check lo miraba (revisor de baterias de la 1.27). Con otro exe (un mutante, el build
# anterior) se prueba ese, a proposito
if not args:
    _rancios = [x for x in (mc.binario_rancio(b) for b in mc.FUENTES_DE) if x]
    if _rancios:
        sys.exit('FALLA: binarios mas viejos que sus fuentes - compila antes (BuildGroup.bat quiet build '
                 'Release):\n  ' + '\n  '.join(_rancios))

RAIZ = mc.RAIZ
CLEAN = os.path.join(RAIZ, '_cleanexe')
# lo mas que puede tardar UNA bateria (las mas largas, unos minutos): pasado, roja
PLAZO_POR_BATERIA_S = 1800
# El adb que arranquen las baterias se para al final, una vez: dentro de la
# suite ninguna lo para por su cuenta (mc.fin mira esta variable).
os.environ[mc.SUITE] = '1'
# Se barre la raiz ENTERA, no solo el exe: cada bateria limpia lo suyo cuando
# acaba bien, pero una que muere a medias deja su carpeta, y la siguiente
# pasada puede apoyarse en ella y salir verde por el motivo equivocado (paso
# dos veces en dos dias). Medido el 2026-09-21: 3,5 GB de restos de ~90
# baterias. Una suite completa empieza y acaba con la raiz vacia.
# Con -k se conservan las carpetas de las baterias (la evidencia de una roja anterior),
# pero NO la cache de los servidores de prueba (su LOCALAPPDATA: la tabla del disenador,
# las del motor): una -k empieza como una suite entera, sin la que dejo otra pasada, o una
# bateria que mide "sin tabla" sale verde apoyada en la de ayer (Z7#3 de la revision de la 1.35)
# _cleanexe PRIMERO, y si no se va se para ahi: es el que dice que hay otra suite en marcha, y barrer
# antes la cache se llevaba la de esa suite (L6 de la revision 3 de la 1.35)
# ...tambien en la suite entera: barrer la raiz primero borraba las baterias y la cache de la otra suite antes de
# ver su _cleanexe (mc.borra insiste veinte pasadas; revisor del paisaje, ronda 4)
# Lo de DENTRO de la raiz, uno a uno, y no la raiz: mc.borra solo quita lo que hay dentro de ella, y pedirsela entera
# dejaba la suite sin arrancar (29-dic-2026)
def de_la_raiz():
    dentro = os.listdir(RAIZ) if os.path.isdir(RAIZ) else []
    return [CLEAN] + [os.path.join(RAIZ, n) for n in dentro if n != os.path.basename(CLEAN)]


_quedan = []
for _b in de_la_raiz() if not only else [CLEAN, mc.CACHE_BATERIAS]:
    mc.borra(_b)
    if os.path.exists(_b):
        _quedan = [_b]
        break
# Si algo sigue ahi despues del rmtree es que OTRA regresion (o una bateria suelta)
# lo tiene cogido (su exe esta en uso). Dos suites a la vez comparten la raiz temporal
# y se pisan, asi que se dice y se para - no se revienta con un traceback de
# makedirs (medido el 2026-09-20: lance dos sin darme cuenta y la segunda
# murio con FileExistsError en esta misma linea, sin explicar nada). Se miraba solo
# _cleanexe: lo demas de la raiz que no se iba seguia ahi en silencio, y la suite
# corria sobre los restos que el barrido existe para quitar (Z7#3)
if _quedan:
    sys.exit('Parece que hay OTRA regresion (o una bateria suelta) en marcha: no puedo vaciar\n  '
             + '\n  '.join(_quedan) + '\nporque algo de dentro esta en uso. Dos a la vez '
             'comparten la carpeta temporal y se pisan.\nEspera a que termine '
             '(o matala) y vuelve a lanzar.')
os.makedirs(CLEAN)
# Lo que las baterias no pueden dejar de mas: atomos globales de procesos VCL/FMX
# muertos sin finalizar (servidores matados, renderizadores por plazo). La tabla
# de la sesion tiene 16384 para todos; llena, Windows no arranca ningun proceso
# (0xC0000142): el 18-oct-2026 cayeron 195 baterias y la maquina entera
atomos_antes = mc.atomos_rtl_nombres()
# ...y los que deja un programa de FUERA mientras corre (el IDE al cerrarse, las pruebas de otra sesion) no son
# suyos: la puerta de la 1.37 salio roja dos veces con 0 fallos (22-dic-2026). Solo se perdona lo que se ve
ajenos = mc.VigiaDeAjenos()
EXE = os.path.join(CLEAN, 'DelphiLspMcp.exe')
shutil.copy(SRC, EXE)
# The helper executables travel WITH the server (delphi_styles needs the
# text<->binary converter beside it, delphi_designer preview the two form
# renderers); settings.ini deliberately does not. La tabla es UNA, en
# mcp_cliente (el Tray.exe era un fosil de agosto).
# Con OTRO exe, los de su lado si los trae, tambien los de node\ (como mc.copia_exe): un mutante de un renderizador
# o del lanzador puesto junto al exe no se probaba, y "sobrevivia" (revisor de baterias de la 1.38)
_al_lado = os.path.dirname(os.path.abspath(SRC)) if args else ''
for helper, _h in mc.AYUDANTES.items():
    _suyo = os.path.join(_al_lado, helper)
    if _al_lado and os.path.exists(_suyo):
        _h = _suyo
    if os.path.exists(_h):
        shutil.copy(_h, os.path.join(CLEAN, helper))
if _al_lado and os.path.isdir(os.path.join(_al_lado, 'node')):
    shutil.copytree(os.path.join(_al_lado, 'node'), os.path.join(CLEAN, 'node'))

batteries = mc.baterias_de_la_suite()
if only:
    batteries = [b for b in batteries if only in os.path.basename(b)]
    # un filtro que no casa con ninguna no es una suite verde: salia rc 0 con "0 baterias" (F19 de la
    # auditoria externa de la 1.35, GPT Astra 6.3)
    if not batteries:
        print('== ninguna bateria casa con -k %s: no se corrio nada ==' % only)
        sys.exit(2)
# los BYTES que prueba esta suite (A16 de la auditoria externa de la 1.35) y su inventario, en la salida: release_check
# --skip-regression compara estas lineas con lo que empaqueta (mc.linea_de_binario / mc.binarios_del_log) y con el
# inventario de HOY (mc.linea_de_inventario / mc.inventario_del_log). Los binarios, por su ruta en el zip y los ocho:
# solo iban los .exe de la copia limpia y los cuatro de node\ no tenian linea (D06/D07 de la auditoria diferencial
# de la 1.36.0)
binarios_al_empezar = [mc.linea_de_binario(_arc, _ruta) for _arc, _ruta in mc.binarios_de_la_pasada(EXE)]
for _l in binarios_al_empezar:
    print(_l)
print(mc.linea_de_inventario(batteries))

rows, total_ok, total_bad, failed = [], 0, 0, []
# lo que una bateria dice que NO midio (NOTA/SKIP): una verde con su nucleo
# saltado no se distinguia de una verde de verdad (revision 27-sep-2026)
notas = []
# QUIEN deja los atomos: la foto de antes y despues de CADA bateria. La cuenta
# global decia cuantos y no de quien: el 24-oct-2026 quedaron 3 de un proceso
# VCL muerto (Delphi00000D54) y ninguna bateria sola los volvia a dejar
atomos_de = []
# ...y los de un proceso que la bateria deja VIVO: si muere durante otra, sus nombres
# ya estaban en la foto de antes de esa otra y no caia en ninguna. Medido el
# 26-nov-2026: 5 atomos de un VCL con paquetes (dos copias de Vcl.Controls) y "ninguna
# bateria". La primera que los dejo vivos, por nombre
vivos_de = {}
# Las que comparten algo de la MAQUINA con las demas, o miden cuanto tarda algo: con -j van al final, a solas. La
# tabla de atomos y los procesos vivos; el adb y su servidor; los asientos del IDE en el registro (los perfiles y los
# SDK) y el paclient; el reloj
A_SOLAS = ('test_atomos', 'test_deploy_adb', 'test_android', 'test_deploy_android', 'test_paquete_android',
           'test_paserver', 'test_get_sdk', 'test_sdks', 'test_db_plazo', 'test_juez_plazo', 'test_lsp_paralelo',
           'test_concurrencia', 'test_r9_concurrency')
_cerrojo = threading.Lock()


def corre(b):
    """Una bateria: su linea, sus notas y lo que dejo."""
    global total_ok, total_bad
    name = os.path.basename(b)[:-3]
    t0 = time.time()
    atomos_b = mc.atomos_rtl_nombres()
    # con un plazo: una bateria colgada colgaba la suite entera (52 minutos una vez;
    # revisor de baterias de la 1.27). Pasado, se para y es roja
    try:
        r = subprocess.run([sys.executable, b, EXE], capture_output=True,
                           text=True, encoding='utf-8', errors='replace', cwd=REPO,
                           timeout=PLAZO_POR_BATERIA_S)
    except subprocess.TimeoutExpired as e:
        def _txt(x):
            return x.decode('utf-8', 'replace') if isinstance(x, bytes) else (x or '')
        r = subprocess.CompletedProcess(e.cmd, 1, _txt(e.stdout),
                                        _txt(e.stderr) + '\nFAIL plazo: la bateria no acabo en %d s y se paro'
                                        % PLAZO_POR_BATERIA_S)
    # con varias a la vez no se sabe de cual son: la cuenta es la del final, la de toda la suite
    # una bateria de bases de datos lleva en su carpeta la credencial de las de pruebas, y la quita al acabar; matada por
    # su plazo no llega (la de una roja, que se conserva, la quita _aparta_la_roja)
    if name.startswith('test_db_'):
        mc.sin_credenciales(os.path.join(RAIZ, name[len('test_'):]))
    dejados_b = ajenos.solo_nuestros(mc.atomos_rtl_dejados(atomos_b)) if TANDAS == 1 else []
    if dejados_b:
        atomos_de.append('%s (%s)' % (name, ', '.join(dejados_b[:3])))
    for n, vivo in mc.atomos_rtl():
        if vivo and n not in atomos_b:
            vivos_de.setdefault(n, name)
    out = (r.stdout or '') + (r.stderr or '')
    ok = sum(1 for line in out.splitlines() if line.lstrip().startswith('PASS'))  # misma regla que FAIL: test_styles indenta sus PASS y contaban 0
    # .lstrip(): test_messages indenta sus FAIL con dos espacios, asi que el
    # recolector no los veia: la bateria salia ROJA y sin una sola linea que
    # dijera por que (medido 2026-09-20, y es justo el pecado que este
    # release se dedica a arreglar en el servidor).
    bad = sum(1 for line in out.splitlines() if line.lstrip().startswith('FAIL'))
    las_notas = ['%s: %s' % (name, line.strip()[:200]) for line in out.splitlines()
              if line.lstrip().startswith(('NOTA', 'SKIP', mc.SIN_CHECKS))]
    # una excepcion en un HILO de la bateria deja rc 0 y su traza solo en stderr: verde, y nadie la veia
    if 'Exception in thread' in out:
        las_notas.append('%s: NOTA una excepcion en un hilo suyo: %s' % (name, next(
            (x.strip()[:160] for x in reversed(out[out.index('Exception in thread'):].splitlines()) if 'Error' in x), '?')))
    roja = None
    # batteries print their own tally; trust rc for the verdict... y una con lineas
    # FAIL es roja aunque salga con 0 (revisor de baterias de la 1.27)
    verdict = 'OK  ' if r.returncode == 0 and bad == 0 else 'FALLA'
    # ...salvo con 0 checks y sin decir por que: una que no mide nada no
    # sale verde, pase por mc.fin o se le olvide (la marca la pone mc.fin)
    if r.returncode == 0 and ok == 0 and bad == 0 and not mc.sin_checks_de(out):
        verdict = 'FALLA'
        bad = 1
        out += '\nFAIL 0 checks: la bateria no midio nada y no dijo por que'
    if verdict == 'FALLA':
        roja = (name, out, r.returncode)
    with _cerrojo:
        if roja:
            failed.append(roja)
        notas.extend(las_notas)
        total_ok += ok
        total_bad += bad
        rows.append((verdict, name, ok, bad, time.time() - t0))
        print('%-6s %-26s %4d ok  %3d fail  %5.1fs' % (verdict, name, ok, bad, time.time() - t0), flush=True)
        # ...y de una roja, sus FAIL ya: con el detalle solo en el resumen habia que esperar a que acabara la suite
        # para saber cual era
        if roja:
            suyas = [x.strip() for x in out.splitlines() if x.lstrip().startswith('FAIL')] or out.splitlines()[-3:]
            for x in suyas[:5]:
                print('       %s' % x[:400], flush=True)


def corre_y_no_se_pierde(b):
    """corre, y si es el ARNES el que falla (Windows no arranca el proceso...) la bateria es roja: en un hilo la
    excepcion lo mataba, la bateria no tenia linea y la suite salia con 0 (revisor de la 1.38, reproducido)."""
    global total_bad
    try:
        corre(b)
    except Exception as e:  # noqa: BLE001 - la que sea es de esta bateria
        name = os.path.basename(b)[:-3]
        with _cerrojo:
            total_bad += 1
            failed.append((name, 'FAIL arnes: la bateria no llego a correr: %r' % e, 1))
            rows.append(('FALLA', name, 0, 1, 0.0))
            print('%-6s %-26s %4d ok  %3d fail  %5.1fs' % ('FALLA', name, 0, 1, 0.0), flush=True)


def en_tandas(cuales):
    """CUALES, TANDAS a la vez, las mas largas primero (lo que tardaron la ultima vez): la ultima en acabar no
    deja a las demas tandas paradas."""
    try:
        with open(os.path.join(HERE, '.tiempos_run_all.json'), encoding='utf-8') as f:
            tardaron = json.load(f)
    except (OSError, ValueError):
        tardaron = {}

    def cuanto(b):
        v = tardaron.get(os.path.basename(b)[:-3])
        return (v.get('s') if isinstance(v, dict) else v) or 60
    cola = sorted(cuales, key=cuanto, reverse=True)

    def hilo():
        while True:
            with _cerrojo:
                if not cola:
                    return
                b = cola.pop(0)
            corre_y_no_se_pierde(b)
    hilos = [threading.Thread(target=hilo) for _ in range(TANDAS)]
    for h in hilos:
        h.start()
    for h in hilos:
        h.join()


solas = [b for b in batteries if TANDAS == 1 or os.path.basename(b).startswith(A_SOLAS)]
if TANDAS > 1:
    en_tandas([b for b in batteries if b not in solas])
for b in solas:
    corre_y_no_se_pierde(b)
# ...y cada una del inventario tiene su linea
_sin_linea = sorted({os.path.basename(b)[:-3] for b in batteries} - {r[1] for r in rows})
if _sin_linea:
    total_bad += len(_sin_linea)
    failed.append(('inventario', 'FAIL sin correr: %s' % ', '.join(_sin_linea), 1))
rows.sort(key=lambda x: x[1])
failed.sort(key=lambda x: x[0])
notas.sort()

print('\n== %d baterias | %d checks OK | %d fallos | %d baterias rojas | %d notas ==' % (
    len(rows), total_ok, total_bad, len(failed), len(notas)))
# Lo que midio la suite entera anterior (TIEMPOS): segundos y checks de cada bateria. El
# formato viejo guardaba solo los segundos
TIEMPOS = os.path.join(HERE, '.tiempos_run_all.json')
try:
    with open(TIEMPOS, encoding='utf-8') as _f:
        antes = json.load(_f)
except (OSError, ValueError):
    antes = {}
if not antes:
    print('\n%s (no hay .tiempos_run_all.json, o no se lee): no se sabe si alguna midio menos o no corrio ---'
          % mc.SIN_SUITE_ANTERIOR)


def de_antes(nombre):
    """(segundos, checks) de la bateria en la suite entera anterior; None lo que no se guardo."""
    v = antes.get(nombre)
    if isinstance(v, (int, float)):
        return v, None
    if isinstance(v, dict):
        return v.get('s'), v.get('ok')
    return None, None


# Una verde que mide MUCHO MENOS que en la suite entera anterior: un salto nuevo (fin con
# sin_checks, o un NOTA que se come su nucleo) se perdia entre las cuarenta notas de siempre
# (Z7#2 de la revision de la 1.35). Va aqui, ANTES de las notas: un cuarto o mas de sus checks
# menos, o ninguno
menos = [(n, de_antes(n)[1], ok) for v, n, ok, _b, _s in rows
         if v.strip() == 'OK' and isinstance(de_antes(n)[1], int) and de_antes(n)[1] > 0
         and (ok == 0 or ok <= de_antes(n)[1] * 0.75)]
if menos:
    print('\n%s que en la suite entera anterior (miralas) ---' % mc.MIDIERON_MENOS)
    for n, a, o in menos:
        print('    %s: %d checks -> %d' % (n, a, o))
# ...y las que midieron ALGO menos, a la vista y sin mas: una que perdia hasta un cuarto no salia en ningun sitio, y
# su cuenta baja pasaba a ser la base (revisor de baterias de la 1.38)
algo_menos = ['%s %d -> %d' % (n, de_antes(n)[1], ok) for v, n, ok, _b, _s in rows
              if v.strip() == 'OK' and isinstance(de_antes(n)[1], int) and de_antes(n)[1] * 0.75 < ok < de_antes(n)[1]]
if algo_menos:
    print('\n--- midieron algun check menos que en la suite entera anterior: %s ---' % ', '.join(algo_menos))
# ...y las de la suite entera anterior que ESTA no corrio: se olvidaban sin aviso, aunque el borrado tuviera su
# commit (F18 de la auditoria externa de la 1.35). Solo en una suite entera: un -k no las corre a proposito
no_corrieron = [] if only else sorted(set(antes) - {n for _v, n, _o, _b, _s in rows})
if no_corrieron:
    print('\n%s (borradas, renombradas o sin descubrir: miralas; una baja legitima se acepta quitando su linea de '
          '.tiempos_run_all.json) ---' % mc.NO_CORRIERON)
    for n in no_corrieron:
        print('    %s' % n)
if notas:
    print('\n--- lo que las baterias dicen que NO midieron (NOTA/SKIP) ---')
    for n in notas:
        print('   ', n)
# Lo que tarda cada bateria contra la suite ENTERA anterior: el corpus paso de
# 100 s a 930 (16-oct) y a 1.830 (18-oct-2026) y nadie lo vio, porque nadie
# compara 233 lineas a mano (auditoria de las baterias, 18-oct). Se guarda lo
# de una suite entera (un -k compara contra ella y no la pisa); una marca de
# menos de 10 s no cuenta, asi que una roja que murio al segundo no avisa luego
saltos = [(n, de_antes(n)[0], s) for _v, n, _o, _b, s in rows
          if isinstance(de_antes(n)[0], (int, float)) and de_antes(n)[0] >= 10
          and s > de_antes(n)[0] * 1.5 and s - de_antes(n)[0] > 30]
if saltos:
    print('\n--- lo que tardo mucho mas que en la suite entera anterior ---')
    for n, a, s in saltos:
        print('    %s: %.0f s -> %.0f s (+%d %%)' % (n, a, s, round((s / a - 1) * 100)))
if not only:
    # (por renombre: uno a medias se leia como "no hay")
    with open(TIEMPOS + '.nuevo', 'w', encoding='utf-8') as _f:
        # los checks de una ROJA no son la base de nada: se queda la de antes (una roja que murio a medias
        # bajaba la base y la siguiente verde no avisaba; L7 de la revision 3 de la 1.35)
        # ...ni los de una verde que midio mucho menos (la de arriba): con ellos de base, la siguiente pasada no
        # avisaba y nadie la habia mirado (revisor del paisaje, ronda 4). Una bajada legitima se acepta quitando su
        # linea de .tiempos_run_all.json
        _menos = {n for n, _a, _o in menos}
        _base = {n: {'s': round(s, 1), 'ok': (o if v.strip() == 'OK' and n not in _menos else de_antes(n)[1])}
                 for v, n, o, _b, s in rows}
        # ...y la linea de las que no corrieron se QUEDA: sin ella, la siguiente suite tampoco las echaria de menos (F18)
        for _n in no_corrieron:
            _base[_n] = antes[_n]
        json.dump(_base, _f, indent=0, sort_keys=True)
    os.replace(TIEMPOS + '.nuevo', TIEMPOS)
for name, out, rc in failed:
    print('\n--- %s (rc=%d) ---' % (name, rc))
    motivo = [line for line in out.splitlines()
              if line.lstrip().startswith('FAIL') or 'Error' in line or 'Traceback' in line]
    for line in motivo:
        # la linea FAIL ENTERA: recortada a 220 caracteres se perdio dos veces
        # la causa del P8 de test_lsp_paralelo (pendientes 1.11.0, punto 5;
        # 3-oct-2026). Lo demas (Error, Traceback), recortado como siempre
        print('   ', line if line.lstrip().startswith('FAIL') else line[:220])
    # Un Traceback dice DONDE en sus lineas "File ..., line N", que el filtro
    # de arriba no ve: salian "Traceback" y el error, sin el sitio. Su bloque
    # entero, el ultimo, hasta 25 lineas (pendientes tras la 1.14.0)
    lineas = out.splitlines()
    tb = [i for i, line in enumerate(lineas) if line.startswith('Traceback')]
    if tb:
        print('    (el ultimo Traceback, entero:)')
        for line in lineas[tb[-1]:tb[-1] + 25]:
            print('   ', line[:220])
    # Roja sin decir por que: se ensena el final. El 26-sep-2026
    # test_readonly_roots salio roja con 57 PASS y 0 FAIL y aqui no quedo
    # ni una linea: una bateria roja tiene que decir por que.
    if not motivo:
        print('    (sin FAIL ni Traceback; sus ultimas lineas:)')
        for line in out.splitlines()[-8:]:
            print('   ', line[:220])
# Los binarios del principio, los mismos al acabar (antes de barrer la copia limpia): los de node\ las baterias
# los toman del repo (mc.binario_del_nodo), y un BuildGroup a media pasada cambiaba los bytes probados sin que la
# linea BINARIO lo supiera
_cambiados = sorted(set(binarios_al_empezar) - {mc.linea_de_binario(_arc, _ruta)
                                                for _arc, _ruta in mc.binarios_de_la_pasada(EXE)})
if _cambiados:
    print('\nFAIL binarios: cambiaron (o desaparecieron) durante la pasada, asi que no se probo UNOS bytes: %s'
          % ', '.join(l.split()[1] for l in _cambiados))
    failed.append(('binarios', '', 0))
# ...ni un adb vivo que no estuviera antes de empezar (mc.ADB_ANTES)...
if not mc.ADB_ANTES and mc.adb_vivo():
    print('NOTA: adb arrancado por las baterias: %s' % (
        'parado' if mc.adb_para() else 'NO se ha podido parar'))
# ...y no se deja nada en el %TEMP% de la maquina. Con rojas se conserva: lo
# que dejo la bateria que fallo es la evidencia.
if not failed:
    for _b in de_la_raiz() if not only else [CLEAN]:
        mc.borra(_b)
        # ...y si algo no se fue, se dice (el barrido era silencioso: Z7#3)
        if os.path.exists(_b):
            print('NOTA: no se pudo quitar %s: algo de dentro sigue en uso' % _b)
    # ...ni caches del LSP de proyectos de baterias en el %LOCALAPPDATA% REAL: las
    # baterias tienen la suya (mc.entorno), asi que una ahi es de una bateria
    # que no paso por entorno (con una roja se conservan: son la evidencia)
    n_caches = mc.limpia_caches_lsp()
    if n_caches:
        print('NOTA: %d caches .delphilsp.json de proyectos de baterias en el %%LOCALAPPDATA%% REAL '
              '(quitadas): alguna bateria no paso por mc.entorno' % n_caches)
ajenos.para()
atomos_todos = mc.atomos_rtl_dejados(atomos_antes)
atomos_dejados = ajenos.solo_nuestros(atomos_todos)
if len(atomos_todos) > len(atomos_dejados):
    print('NOTA: %d atomos del RTL los dejaron programas de FUERA de la suite, vistos mientras vivian (no cuentan): %s'
          % (len(atomos_todos) - len(atomos_dejados),
             ', '.join(sorted({ajenos.de_fuera[n] for n in atomos_todos if n in ajenos.de_fuera}))))
if atomos_dejados:
    print('\nFAIL atomos: las baterias dejaron %d atomos globales del RTL de procesos muertos sin finalizar '
          '(un servidor matado en vez de parado, un renderizador muerto por plazo sin limpiar): '
          'la tabla de la sesion se llena y la maquina deja de arrancar procesos. Los primeros: %s'
          % (len(atomos_dejados), ', '.join(atomos_dejados[:6])))
    # los de cada bateria, y los de un proceso que una dejo vivo y murio despues
    tardios = {}
    for n in atomos_dejados:
        if n in vivos_de:
            tardios.setdefault(vivos_de[n], []).append(n)
    atomos_de += ['%s (lo dejo VIVO al acabar y murio despues: %s)' % (b, ', '.join(ns[:3]))
                  for b, ns in tardios.items()]
    print('    los dejo: %s' % ('; '.join(atomos_de) if atomos_de else
                             'ninguna bateria entre su principio y su final, ni vivo al acabar una'))
    failed.append(('atomos', '', 0))
sys.exit(1 if failed else 0)
