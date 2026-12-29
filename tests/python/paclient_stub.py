#!/usr/bin/env python3
"""Stub de paclient.exe para probar remote-run sin PAServer real.

Traduce --put / --get / --Remove a copias sobre una carpeta 'scratch' local
apuntada por MCP_STUB_SCRATCH. Ignora el ProfileName.

Los FLAGS del --put SI cuentan, porque son el mecanismo de ejecucion: PAServer
ARRANCA el fichero subido, sin argumentos, y espera a que termine (medido
2026-09-22 en Zorin, Fedora y Windows: flag 3 arranca un ELF en Linux, flag 5
un PE en Windows). Desde 1.0.16 lo que sube el servidor es siempre el
LANZADOR nativo (src/RunJob, McpRunJob) como run-<trabajo>, junto a un
fichero run-<trabajo>.job con el binario, la salida y un argumento por
linea. No hay shell en ningun sitio.

El stub lo imita ARRANCANDO EL LANZADOR DE VERDAD: con flag 5 corre el PE tal
cual; con flag 3 le llega el ELF de Linux, que aqui no puede correr, asi que
ejecuta en su lugar el gemelo Win64 (MCP_STUB_RUNJOB_EXE: la misma fuente
compilada para Windows) con el mismo nombre run-<trabajo>.exe, para que el
lanzador encuentre su .job. Asi la bateria prueba el lanzador real (su
comprobacion de binario nativo, su ___ENV=, su argv, su centinela ___RC=) y
no una reimplementacion nuestra de lo que creemos que hace.

En la carpeta del nodo de un Linux el lanzador RESIDE (Q2 de la 1.40) y lo que se
sube como run-<trabajo> es un guion de una linea que lo llama: aqui, sin /bin/sh, se
lee a quien llama y se corre su gemelo Win64 con el mismo argumento. Si el residente
no esta en la carpeta, no corre nada y sale con 1, como alli (medido: el 127 del sh).
"""
import os, shutil, subprocess, sys, time

# PAServer corre en modo de error 0 y lo que arranca lo hereda (medido el
# 30-sep-2026 contra uno de verdad: un programa lanzado por remote-run decia
# modo 0). Aqui el lanzador nace del anfitrion de WMI (ver arranca()), no de
# este proceso, y trae SU modo, que no lleva la mascara sin cuadro:
# test_remoterun lo mide antes de afirmar nada. Esto es para el camino de
# reserva (sin WMI, lanzado directo): este stub nace del corredor del servidor,
# que ya le fija el modo sin cuadro, y el lanzador lo heredaria
if os.name == 'nt':
    import ctypes
    ctypes.windll.kernel32.SetErrorMode(0)

SCRATCH = os.environ['MCP_STUB_SCRATCH']


def rel(p):
    # una ruta ABSOLUTA del destino (/etc/os-release, la de get-sdk) cae tambien
    # dentro de la scratch: os.path.join con '\\etc' se iba a la raiz del disco
    return os.path.join(SCRATCH, p.lstrip('/').replace('/', os.sep))


# quien quiera saber que se le pidio (MCP_STUB_LOG): una linea por llamada
if os.environ.get('MCP_STUB_LOG'):
    with open(os.environ['MCP_STUB_LOG'], 'a', encoding='utf-8') as _log:
        _log.write(' '.join(sys.argv[1:]) + '\n')


def ejecutar(lanzador, argumento=''):
    """Lo que hace PAServer con un flag 3/5: arrancar el fichero y esperar.

    OJO con una trampa del banco de pruebas, que costo un rato: el servidor
    lanza paclient dentro de un Job Object con KILL_ON_JOB_CLOSE, asi que TODO
    lo que cuelgue de esta llamada muere cuando la llamada termina -- incluido
    el programa y el vigia que el lanzador deja en segundo plano. En la
    realidad eso no pasa, porque el trabajo corre en la OTRA maquina, fuera de
    cualquier job; aqui si. Por eso el stub espera a que el trabajo remate su
    centinela antes de devolver el control: es la unica forma de que el
    proceso siga vivo el tiempo suficiente.

    La espera tiene tope (<scratch>/_espera, 20 s si no esta): agotarla deja el
    fichero a medias, que es justo lo que necesita el caso "sigue corriendo".
    """
    d = os.path.dirname(lanzador)
    # la salida del trabajo, donde la escribe el lanzador: desde la 1.35 (W16) en
    # la HERMANA de su carpeta, <carpeta>.jobs (Lsp.NombresDeTrabajo.
    # CarpetaDeLosTrabajos); un lanzador anterior, en la suya (el rojo contra un
    # build viejo con SU lanzador)
    carpetas = (d, d.rstrip('\\/') + '.jobs')

    def salidas():
        # una que se borra mientras se mira (output la lee y la borra) no cuenta
        r = {}
        for c in carpetas:
            try:
                for f in os.listdir(c):
                    if f.endswith('.out'):
                        r[os.path.join(c, f)] = os.path.getmtime(os.path.join(c, f))
            except OSError:
                pass
        return r
    antes = salidas()
    # 2026-09-23: el lanzador se arranca FUERA del Job Object del servidor, a
    # traves de WMI (Win32_Process.Create lo crea el proveedor de WMI, no este
    # proceso), para que el programa y su vigia SOBREVIVAN a la vuelta de
    # paclient como en la realidad. Sin esto no habia forma de medir kill
    # contra un proceso vivo: al llegar el kill el pid ya estaba muerto
    # (OpenProcess -> "El parametro no es correcto"). Si WMI no esta, se
    # vuelve a la ejecucion directa (el caso "sigue corriendo" sigue valiendo).
    cmd = ['powershell', '-NoProfile', '-NonInteractive', '-Command',
           "$r = Invoke-CimMethod -ClassName Win32_Process -MethodName Create "
           "-Arguments @{CommandLine='\"%s\"%s'; CurrentDirectory='%s'}; exit $r.ReturnValue"
           % (lanzador.replace("'", "''"), ' \"%s\"' % argumento.replace("'", "''") if argumento else '',
              d.replace("'", "''"))]
    try:
        rc = subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                            timeout=60).returncode
    except Exception:
        rc = -1
    if rc != 0:
        subprocess.run([lanzador] + ([argumento] if argumento else []), cwd=d,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                       timeout=120)
    # La espera la pone la bateria en <scratch>/_espera: este proceso hereda
    # el entorno del SERVIDOR, no el de la bateria, y una variable fijada
    # despues de arrancar el servidor no le llegaba (26-sep-2026: el caso
    # "sigue corriendo" pasaba por los 20 s de siempre, no por los 3 pedidos).
    f_espera = os.path.join(SCRATCH, '_espera')
    if os.path.exists(f_espera):
        tope = float(open(f_espera).read().strip())
    else:
        tope = float(os.environ.get('MCP_STUB_ESPERA', '20'))
    fin = time.time() + tope
    while time.time() < fin:
        for f, cuando in salidas().items():
            if antes.get(f) == cuando:
                continue
            try:
                if '___RC=' in open(f, encoding='utf-8', errors='replace').read():
                    return
            except OSError:
                pass
        time.sleep(0.2)


def sin_conexion():
    print('Platform Assistant Client  Version 37.1.10.6')
    print('Connecting to 192.0.2.1 on port 64211... ')
    print("Error: E0003 Connection to '192.0.2.1' on port 64211 failed")
    sys.exit(1)


# Un PAServer que no contesta, como lo cuenta paclient de verdad (medido el
# 2026-09-28 contra tres destinos apagados): la bateria lo pide con este
# fichero en la scratch.
if os.path.exists(os.path.join(SCRATCH, '_sin_paserver')):
    sin_conexion()
# El mismo, para UN perfil y tardando lo que diga el fichero: paclient tarda en
# rendirse (21 s contra una IP que no contesta, medido el 31-oct-2026). Con 'suelta' no se rinde hasta que la
# bateria deja <scratch>/_suelta_<perfil>, o a los 45 s
_caido = os.path.join(SCRATCH, '_caido_' + sys.argv[-1])
if os.path.exists(_caido):
    _tarda = open(_caido).read()
    if _tarda == 'suelta':
        _fin = time.time() + 45
        while time.time() < _fin and not os.path.exists(os.path.join(SCRATCH, '_suelta_' + sys.argv[-1])):
            time.sleep(0.1)
    else:
        time.sleep(float(_tarda or 0))
    sin_conexion()
# Un destino que recibe ficheros pero donde nada arranca: lo que se mide es lo
# que se sube, sin correr el nodo en esta maquina
if os.path.exists(os.path.join(SCRATCH, '_sin_trabajos')) and any(
        a.startswith('--put=') and '.job' in a for a in sys.argv[1:]):
    sin_conexion()

def nodo_de_escritorio_sin_permiso(d, lanzador):
    """SEGUNDA BARRERA (David, 18-dic-2026): el trabajo que va a arrancar este lanzador es el nodo de
    escritorio (la primera linea de su .job, el binario; el servidor sube el .job en su propio put, antes) y
    la bateria no lo pidio. Lo que arranca el stub corre en el escritorio REAL de esta maquina: ese dia los
    type de test_remoterun teclearon en la ventana con el foco y ENVIARON mensajes, porque su proteccion era
    que el nodo no estuviera en su node\\ y un ayudante del arnes lo puso. Ahora hace falta pedirlo:
    <scratch>/_nodo_de_escritorio."""
    if os.path.exists(os.path.join(SCRATCH, '_nodo_de_escritorio')):
        return False
    base = lanzador[:-4] if lanzador.lower().endswith('.exe') else lanzador
    try:
        with open(os.path.join(d, base + '.job'), encoding='utf-8', errors='replace') as fh:
            binario = fh.readline().strip()
    except OSError:
        return False
    return os.path.basename(binario.replace('\\', '/')).lower().startswith('mcpdesktopnode')


def niega_el_nodo_de_escritorio(lanzador):
    """Y no se calla: quien espera su salida la esperaria hasta su plazo (por el guion del residente salia con 0 y
    delphi_desktop aguardaba 60 s; test_macos_sin_binarios_1293, 27-dic-2026)."""
    try:
        os.remove(lanzador)
    except OSError:
        pass
    sys.stderr.write('stub: el nodo de escritorio arrancaria en el escritorio REAL de esta '
                     'maquina; la bateria que lo necesite pone _nodo_de_escritorio en la '
                     'carpeta del stub y dice por que no mueve nada\n')
    sin_conexion()


for arg in sys.argv[1:]:
    if arg.startswith('--put='):
        spec = arg[len('--put='):]
        for one in spec.split(';'):
            parts = one.split(',')
            src = parts[0]
            destdir = parts[1] if len(parts) > 1 else ''
            flag = parts[2] if len(parts) > 2 else '0'
            destname = parts[3] if len(parts) > 3 else os.path.basename(src)
            d = rel(destdir)
            os.makedirs(d, exist_ok=True)
            destino = os.path.join(d, destname)
            shutil.copy(src, destino)
            with open(destino, 'rb') as fh:
                cabeza = fh.read(4)
            # un nodo de mentira para un Linux es un PE: Windows no lo arranca sin su extension
            if flag == '1' and cabeza[:2] == b'MZ' and not destname.lower().endswith('.exe'):
                os.replace(destino, destino + '.exe')
            if flag == '5' and cabeza == b'exec':
                # el guion del residente: a quien llama, junto a el, y con su propio nombre
                residente = os.path.join(d, 'McpRunJob')
                if not os.path.isfile(residente):
                    print('%s: 1: exec: %s: not found' % (destname, residente))
                    sys.exit(1)
                if nodo_de_escritorio_sin_permiso(d, destname):
                    niega_el_nodo_de_escritorio(destino)
                shutil.copy(os.environ['MCP_STUB_RUNJOB_EXE'], residente + '.exe')
                ejecutar(residente + '.exe', destino)
                if os.path.exists(os.path.join(SCRATCH, '_corta_al_volver')):
                    os.remove(os.path.join(SCRATCH, '_corta_al_volver'))
                    print('Error: la conexion se corto (stub)')
                    sys.exit(1)
                continue
            if flag in ('3', '5'):
                if nodo_de_escritorio_sin_permiso(d, destname):
                    niega_el_nodo_de_escritorio(destino)
                # PAServer arranca el fichero. El ELF de Linux (flag 3) no
                # corre aqui: en su lugar, el gemelo Win64 del lanzador con
                # el MISMO nombre + .exe, para que encuentre su .job
                corrido = destino
                with open(destino, 'rb') as fh:
                    es_elf = fh.read(4) == b'\x7fELF'
                if es_elf:
                    gemelo = os.environ.get('MCP_STUB_RUNJOB_EXE', '')
                    if not os.path.isfile(gemelo):
                        sys.stderr.write('stub: MCP_STUB_RUNJOB_EXE no apunta al '
                                         'lanzador Win64 (McpRunJob.exe)\n')
                        sys.exit(2)
                    corrido = destino + '.exe'
                    shutil.copy(gemelo, corrido)
                ejecutar(corrido)
                # PAServer no deja el fichero arrancado
                for f in {destino, corrido}:
                    try:
                        os.remove(f)
                    except OSError:
                        pass
    elif arg.startswith('--get='):
        spec = arg[len('--get='):]
        for one in spec.split(';'):
            parts = one.split(',')
            destdir = parts[1] if len(parts) > 1 else '.'
            # lo de get-sdk: un arbol (<base>/**/*) o los ficheros de una carpeta
            # (<base>/*), recreados bajo destdir, con el recuento que imprime
            # paclient ("Total file(s) copied: N file(s)  B bytes"); una base que
            # el destino no tiene sale con 1, como una variante de distro ausente
            if parts[0].endswith('/**/*') or parts[0].endswith('/*'):
                recursivo = parts[0].endswith('/**/*')
                base = rel(parts[0][:-len('/**/*')] if recursivo else parts[0][:-len('/*')])
                if not os.path.isdir(base):
                    sys.exit(1)
                n = b = 0
                for raiz, dirs, fichs in os.walk(base):
                    if not recursivo:
                        dirs[:] = []
                    d = os.path.join(destdir, os.path.relpath(raiz, base))
                    for f in fichs:
                        os.makedirs(d, exist_ok=True)
                        shutil.copy(os.path.join(raiz, f), os.path.join(d, f))
                        n += 1
                        b += os.path.getsize(os.path.join(raiz, f))
                print('Total file(s) copied: %d file(s)  %d bytes' % (n, b))
                continue
            src = rel(parts[0])
            if not os.path.isfile(src):
                # el paclient de verdad dice "0 file(s)" y sale con 0, y trae los demas que se
                # le pidieran (medido contra el Zorin el 27-dic-2026; aqui salia con 1)
                continue
            os.makedirs(destdir, exist_ok=True)
            shutil.copy(src, os.path.join(destdir, os.path.basename(src)))
    elif arg.startswith('--Remove='):
        spec = arg[len('--Remove='):]
        for one in spec.split(';'):
            # paclient admite comodines (el servidor barre *.wait*.exe); un
            # fichero en uso (el vigia de un programa vivo) se queda, como alli
            import glob as _glob
            for p in (_glob.glob(rel(one)) if '*' in one else [rel(one)]):
                try:
                    if os.path.isfile(p):
                        os.remove(p)
                except OSError:
                    pass
sys.exit(0)
