# -*- coding: utf-8 -*-
"""EL cliente de las baterias: preparar su carpeta, arrancar el servidor,
hablarle MCP (stdio o HTTP) y contar los checks.

Hasta el 26-sep-2026 cada bateria llevaba su propia copia: 82 check(), 71
call() -como mucho tres iguales-, 40 send()/recv() y 33 rpc(). Y 34 de las 37
que arrancan un servidor HTTP dormian un plazo FIJO (2,3-3 s) en vez de
esperar al puerto: con la maquina cargada, la puerta de release salio roja
por eso (test_round20, 26-sep). Un arreglo en una copia no llegaba a las
demas; aqui vive una vez.

No es una bateria (no empieza por test_): run_all no la ejecuta.
"""
import atexit
import base64
import ctypes
import glob
import hashlib
import posixpath
import json, os, queue, re, shutil, signal, socket, stat, subprocess, sys, tempfile, threading, time
import urllib.error, urllib.parse, urllib.request
import string, traceback, winreg
import concurrent.futures

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, '..', '..'))  # <repo>\tests\python: la dice este, y nadie mas la calcula
EXE_COMPILADO = os.path.join(REPO, 'src', 'Server', 'Compiled', 'Win64', 'Release', 'DelphiLspMcp.exe')
# La raiz temporal que comparten todas las baterias (run_all la barre).
RAIZ = os.path.join(tempfile.gettempdir(), 'delphi-mcp-tests')
# el LOCALAPPDATA de los servidores de prueba (entorno): su cache, no la de
# produccion. Bajo RAIZ, que run_all vacia al empezar
CACHE_BATERIAS = os.path.join(RAIZ, '_cache_servidor')
PROTOCOLO = '2025-06-18'
# El protocolo sin handshake ni sesiones (V60 de la 1.25): cada peticion lleva su version,
# sus capacidades y su nombre en _meta, y por HTTP repite version, metodo y nombre en cabeceras.
PROTOCOLO_MODERNO = '2026-07-28'
META_VERSION = 'io.modelcontextprotocol/protocolVersion'
META_CLIENTE = 'io.modelcontextprotocol/clientInfo'
META_CAPACIDADES = 'io.modelcontextprotocol/clientCapabilities'
META_SERVIDOR = 'io.modelcontextprotocol/serverInfo'


def params_modernos(params=None, nombre='bateria', version=PROTOCOLO_MODERNO, capacidades=True):
    """Los params de una peticion moderna, con su _meta. nombre=None no se presenta;
    version=None o capacidades=False dejan fuera ese campo (lo que falta se niega)."""
    p = dict(params or {})
    meta = {}
    if version is not None:
        meta[META_VERSION] = version
    if capacidades:
        meta[META_CAPACIDADES] = {}
    if nombre is not None:
        meta[META_CLIENTE] = {'name': nombre, 'version': '1'}
    p['_meta'] = meta
    return p


# ---------------------------------------------------------------- carpeta

def exe_origen():
    """El exe bajo prueba: el primer argumento de la bateria, o el compilado."""
    return sys.argv[1] if len(sys.argv) > 1 else EXE_COMPILADO


def corta(ruta):
    """El alias 8.3 de una ruta que existe ('' si no lo hay). Uno para todas
    las baterias: estaba escrito a mano tres veces (28-sep-2026)."""
    buf = ctypes.create_unicode_buffer(1024)
    n = ctypes.windll.kernel32.GetShortPathNameW(ruta, buf, 1024)
    return buf.value if n else ''


def larga(ruta):
    """La inversa de corta(): la forma LARGA de una ruta que existe (la misma
    si no se puede). Es la que escribe el servidor desde que la entrada alarga
    las rutas de los argumentos (sexta revision)."""
    buf = ctypes.create_unicode_buffer(1024)
    n = ctypes.windll.kernel32.GetLongPathNameW(ruta, buf, 1024)
    return buf.value if n else ruta


def nombres_del_usuario():
    """Como sale en disco el usuario de Windows que pasa la bateria: su nombre,
    el de su carpeta de perfil y el alias 8.3 de esta (el de un %TEMP% corto),
    en minusculas, como bytes UTF-8 y UTF-16. Lo dice Windows, no una lista
    (David, 3-nov-2026: estaba en comentarios, en tests y en los ELF del zip).
    Lo usan test_docs_static (lo versionado) y release_check (el zip)."""
    perfil = os.environ.get('USERPROFILE', '')
    n = {os.environ.get('USERNAME', ''), os.path.basename(perfil),
         os.path.basename(corta(perfil)) if perfil else ''}
    n = sorted(x.lower() for x in n if x)
    return [x.encode('utf-8') for x in n] + [x.encode('utf-16-le') for x in n]


def virtual(ruta):
    """Como ENSENA el servidor una ruta suya: 'D:\\x' -> 'srvd:\\x' (el
    enmascarador de salida). La compone esta funcion y la lee real(), su
    inversa: estaba a mano en cinco baterias (28-sep-2026)."""
    if len(ruta) >= 2 and ruta[1] == ':':
        return 'srv' + ruta[0].lower() + ruta[1:]
    return ruta


def real(texto):
    """La inversa de virtual(), tambien DENTRO de un texto: 'srvd:\\x' ->
    'd:\\x', para cualquier unidad (la de a mano solo entendia la c)."""
    return re.sub(r'(?i)(?<![a-z])srv([a-z]):', r'\1:', texto)


def es_virtual(ruta):
    """True si la ruta viaja como la ensena el servidor ('srvd:\\x'): la que real() lee y
    virtual() vuelve a escribir igual. Para cuando la bateria no sabe la ruta entera; si la
    sabe, compara con virtual(larga(...)). Ocho baterias la miraban a mano por su 'srv'
    (revisor del paisaje de la 1.29.3), y dos la deshacian a mano."""
    return bool(ruta) and real(ruta) != ruta and virtual(real(ruta)) == ruta


def es_virtual_de(ruta, disco):
    """True si RUTA, como la ensena el servidor, es DISCO: viaja virtual (es_virtual) y nombra
    esa misma ruta, las dos largas. El servidor no siempre la ensena larga: una raiz o su exe
    salen como se los dieron, y la base de las baterias es 8.3 (medido el 26-nov-2026 en
    mascara_casa_1182: virtual(larga(raiz)) no casaba con la raiz que lista delphi_workspace)."""
    return es_virtual(ruta) and os.path.normcase(larga(real(ruta))) == os.path.normcase(larga(disco))


def fuga_de_letra(texto, letras=None, con_separador=True):
    """Las apariciones de una unidad REAL en un texto: [] si no se escapa
    ninguna. EL lector de la casa (revisor de baterias, 18-oct-2026: siete
    baterias con el suyo, y cada uno con su ceguera: solo la mayuscula, solo
    tras una comilla, ciego tras un \\n escapado en JSON...).
    letras: la o las que se buscan ('C', 'z:', ['d', 'e']); sin ellas,
    cualquiera. La forma virtual (srvX:) no cuenta. Cuenta la letra sola o
    tras algo que no es letra ni digito, o tras un escape de JSON (\\n \\r \\t
    \\"), en mayuscula o minuscula; detras, los dos puntos y una barra (\\ o /,
    tambien escapadas en JSON o en URL, o los dos puntos en URL: %3A) o, con
    con_separador=False, los dos puntos solos (el motivo de una raiz: "drive
    Z: is not connected"; sin letras daria falsos con cualquier 'x:')."""
    low = re.sub(r'srv[a-z]:', '', (texto or '').lower())
    if letras is None:
        cuales = '[a-z]'
    else:
        if isinstance(letras, str):
            letras = [letras]
        cuales = '[' + ''.join(l.strip()[0].lower() for l in letras if l and l.strip()) + ']'
    antes = r'(?:(?<![a-z0-9])|(?<=\\[nrt"]))'
    despues = r'(?::(?:\\|/|%5c|%2f)|%3a)' if con_separador else r'(?::|%3a)'
    return re.findall(antes + cuales + despues, low)


_PAPELERA = {}


def _papelera():
    """Las constantes de la papelera, leidas de sus nombradores en el servidor:
    la carpeta y la marca de dueno de Lsp.Casa (desde el 8-oct-2026), los
    cajones de Lsp.Papelera (de Lsp.Patch hasta B6 de la 1.28). Las baterias no las escriben a mano: tres checks
    buscaban la forma de antes de la sexta revision y se pusieron rojos por
    eso, no por el servidor (28-sep-2026)."""
    if not _PAPELERA:
        for unidad, nombres in (('Lsp.Casa.pas', ('BACKUP_SUB', 'MARCA_DUENO_EXT',
                                                  'BUZON_SIN_WORKSPACE', 'BUZON_PREFIJO_WORKSPACE',
                                                  'IDE_COPIAS_SUB', 'CAPTURAS_SUB', 'DESCARGA_PREFIJO')),
                                ('Lsp.Papelera.pas', ('CAJON_BORRADOS', 'CAJON_ANTES_DE_RESTAURAR',
                                                      'CAJON_SUSTITUIDOS', 'CAJON_CORRUPTOS')),
                                ('Lsp.Puertas.pas', ('TEMPORAL_DE_SUSTITUCION_EXT',)),
                                ('Lsp.FormRender.pas', ('CASAS_DE_JUECES_SUB',))):
            with open(os.path.join(REPO, 'src', 'Server', unidad),
                      encoding='utf-8-sig', errors='replace') as fh:
                t = fh.read()
            for n in nombres:
                _PAPELERA[n] = re.search(r"\b%s\s*=\s*'([^']*)'" % n, t).group(1)
            # y los nombres que la casa compone en una funcion: la carpeta de los
            # temporales (TempFolderName) y la de los informes (CarpetaDeInformes)
            if unidad == 'Lsp.Casa.pas':
                _PAPELERA['TempFolderName'] = re.search(
                    r"function TempFolderName: string;\s*begin\s*Result := '([^']*)'", t).group(1)
                _PAPELERA['CarpetaDeInformes'] = re.search(
                    r"function CarpetaDeInformes: string;\s*begin\s*Result := ServerDir\('([^']*)'\)", t).group(1)
                # ...y la carpeta y la extension de lo recordado de un escritorio, con la forma
                # ENTERA de FicheroDeEscritorioVisto: si cambia, esto revienta y escritorio_visto
                # no compone otra cosa en silencio
                _PAPELERA['FicheroDeEscritorioVisto'] = re.search(
                    r"function FicheroDeEscritorioVisto\(const AWorkspace, APerfil: string\): string;\s*begin\s*"
                    r"Result := ServerCacheDir\(TPath\.Combine\(TPath\.Combine\('([^']*)', "
                    r"CarpetaDeWorkspace\(AWorkspace\)\),\s*NombreSinChoques\(APerfil\) \+ '([^']*)'\)\);", t).groups()
    return _PAPELERA


def dia_de_papelera(t=None):
    """El nombre de la carpeta de un dia de la papelera, como NombreDeDia del
    servidor ('yyyymmdd'; hoy si no se dice otro): las baterias no lo
    componen a mano (revisor de 9a9c4cc, 9-oct-2026)."""
    return time.strftime('%Y%m%d', t or time.localtime())


# EL nombre de la carpeta de la papelera y el del cajon de lo borrado, leidos
# de sus nombradores en el servidor: las baterias no los escriben a mano
# (2.3 de la 1.18.0). Con el
# nombre a mano, una comprobacion de AUSENCIA pasaria en verde si cambiara.
PAPELERA = _papelera()['BACKUP_SUB']
CAJON_BORRADOS = _papelera()['CAJON_BORRADOS']
CAJON_CORRUPTOS = _papelera()['CAJON_CORRUPTOS']
# ...y los de las comprobaciones de AUSENCIA que se escribian a mano (revisor de
# version de la 1.18.0): el intermedio del escritor atomico, la carpeta de los
# temporales, la de las copias del IDE y la de los informes
TEMPORAL_SUSTITUCION_EXT = _papelera()['TEMPORAL_DE_SUSTITUCION_EXT']
TEMPORALES = _papelera()['TempFolderName']
IDE_COPIAS = _papelera()['IDE_COPIAS_SUB']
INFORMES = _papelera()['CarpetaDeInformes']
# ...y el prefijo de la carpeta de cada llamada (NuevaCarpetaDescarga): tres
# baterias lo escribian a mano en sus comprobaciones de que no queda (V22)
DESCARGA_PREFIJO = _papelera()['DESCARGA_PREFIJO']
# ...y la carpeta de las casas de los jueces vivos del disenador (P3 de la 1.32.0): viven lo
# que vive el juez, aparte de las etapas de cada llamada, que si se borran al acabar
CASAS_DE_JUECES = _papelera()['CASAS_DE_JUECES_SUB']


def marca_dueno(copia):
    """La marca de dueno de una copia sellada (MarcaDeDueno del servidor)."""
    return copia + _papelera()['MARCA_DUENO_EXT']


def marca_como(real, plantada):
    """Planta la marca de dueno de una copia <plantada> por la bateria con lo que el SERVIDOR escribio en la de
    <real>, una copia que hizo el mismo agente: la bateria no compone el nombre del agente. Una copia sellada de
    verdad lleva siempre su marca, y sin ella no la purga ningun agente (K4 del cierre de la 1.32.0): un fixture
    de "copia propia" sin marca ya no es propia."""
    with open(marca_dueno(real), 'rb') as f:
        b = f.read()
    with open(marca_dueno(plantada), 'wb') as f:
        f.write(b)


def es_marca_dueno(nombre):
    """La inversa: este fichero es la marca de dueno de una copia."""
    return nombre.lower().endswith(_papelera()['MARCA_DUENO_EXT'].lower())


def copias(carpeta, nombre=None, cajon=None, bajo=False):
    """Las copias SELLADAS de <nombre> en la papelera de <carpeta>, de todos los
    dias, sin sus marcas: el lector de lo que compone TrashPathFor
    (<carpeta>\\__delphi-patch\\<dia>\\<cajon>\\<nombre>-<hhnnsszzz>). cajon
    es el NOMBRE de la constante de Lsp.Papelera (CAJON_BORRADOS,
    CAJON_SUSTITUIDOS, CAJON_ANTES_DE_RESTAURAR, CAJON_CORRUPTOS); None,
    todos. nombre None:
    las de cualquier fichero. bajo=True: en TODAS las papeleras bajo carpeta
    (hay una junto a cada carpeta de lo que se tiro)."""
    p = _papelera()
    patron = os.path.join(os.path.join(carpeta, '**') if bajo else carpeta,
                          p['BACKUP_SUB'], '*', p[cajon] if cajon else '*',
                          (glob.escape(nombre) if nombre else '*') + '-*')
    sello = re.compile((re.escape(nombre) if nombre else '.+') + r'-\d{9}$', re.I)
    return sorted(f for f in glob.glob(patron, recursive=bajo)
                  if sello.match(os.path.basename(f)))


def subida_en_dos(ruta, datos, sha256):
    """Los argumentos de un delphi_upload de DOS trozos, con el sha256 final en el
    segundo: la forma en que un sha256 final que no casa con lo YA escrito manda la
    subida a la cuarentena (UPLOAD-011, cajon CAJON_CORRUPTOS). Con el fichero entero
    en UNA llamada el servidor lo comprueba antes de escribir y no escribe nada
    (UPLOAD-015, 1.22.0: test completo de Hermes). datos: 2 bytes o mas."""
    assert len(datos) >= 2, 'una subida en dos necesita 2 bytes o mas'
    m = len(datos) // 2
    return [{'path': ruta, 'offset': 0, 'chunkbase64': base64.b64encode(datos[:m]).decode('ascii')},
            {'path': ruta, 'offset': m, 'chunkbase64': base64.b64encode(datos[m:]).decode('ascii'),
             'sha256': sha256}]


def slug(s):
    """Slug del servidor (Lsp.Casa): letras y cifras ASCII, lo demas un guion,
    40 como mucho, sin guiones en los bordes, en minusculas."""
    r, prev = '', '-'
    for c in s:
        if c.isascii() and c.isalnum():
            r, prev = r + c, c
        elif prev != '-':
            r, prev = r + '-', '-'
        if len(r) >= 40:
            break
    return r.strip('-').lower()


def nombre_sin_choques(nombre):
    """Un nombre como trozo de un nombre de fichero sin que dos distintos coincidan
    (NombreSinChoques del servidor): su slug, y si el slug no lo dice entero, ocho del
    MD5 del nombre en minusculas detras. Era el cuerpo de carpeta_de_workspace; lo
    recordado de un escritorio (escritorio_visto) nombra con el su perfil."""
    s = slug(nombre)
    if s != nombre.lower():
        s = (s + '-' if s else '') + hashlib.md5(nombre.lower().encode('utf-8')).hexdigest()[:8]
    return s


def carpeta_de_workspace(ws=''):
    """La carpeta de un workspace dentro de un buzon (CarpetaDeWorkspace del
    servidor): sin workspace -el proceso local, las baterias en stdio-
    BUZON_SIN_WORKSPACE; si no, BUZON_PREFIJO_WORKSPACE y su nombre sin
    choques (nombre_sin_choques)."""
    if not ws:
        return _papelera()['BUZON_SIN_WORKSPACE']
    return _papelera()['BUZON_PREFIJO_WORKSPACE'] + nombre_sin_choques(ws)


def buzon(raiz, agente='', ws=''):
    """<raiz>\\<workspace>[\\<agente>]: el buzon de BuzonDeMensajes /
    BuzonDeInformes, con raiz la carpeta messages o reports junto al exe. Las
    baterias no componen el buzon a mano: la estructura cambio el 10-oct-2026
    (una carpeta por workspace) y seis lo hacian."""
    b = os.path.join(raiz, carpeta_de_workspace(ws))
    return os.path.join(b, slug(agente)) if slug(agente) else b


def casa_de_capturas(srv_dir, agente='', ws=None):
    """La casa de capturas del servidor de srv_dir (CasaDeCapturas):
    <srv_dir>\\<temporales>\\<capturas>\\<workspace>[\\<agente>], con el buzon de
    siempre. ws=None: la carpeta de capturas ENTERA, la de todos los
    workspaces (para un glob con '**'). Las baterias no la componen a mano:
    seis lo hacian (revisor del 2af de la 1.18.2)."""
    raiz = os.path.join(srv_dir, TEMPORALES, _papelera()['CAPTURAS_SUB'])
    return raiz if ws is None else buzon(raiz, agente, ws)


def cache_servidor(sub='', appdata=None):
    """<LOCALAPPDATA>\\DelphiLspMcp\\<sub>: la cache del servidor (ServerCacheDir).
    Sin appdata, la de las BATERIAS (CACHE_BATERIAS, la que da entorno). El
    compositor de esa ruta: estaba a mano en mcp_cliente y en una bateria."""
    return os.path.join(appdata or CACHE_BATERIAS, 'DelphiLspMcp', sub)


def nombre_de_tabla(version, build, marco, huella, gen):
    """El nombre de una tabla del disenador en su cache, como NombreDeTabla de Lsp.DesignerMetaGen:
    tabla_<version>_<build>_<marco>_<huella>_g<generacion>.txt. Dos baterias lo componian a mano
    (test_designer_tablas, test_tabla_de_antes_1311; revisor de baterias de la 1.31.1)."""
    return 'tabla_%s_%s_%s_%s_g%d.txt' % (version, build, marco, huella, gen)


def patron_de_tablas(version, marco='vcl|fmx'):
    """El lector de nombre_de_tabla (LeeNombreDeTabla): grupos build, marco, huella y generacion."""
    return re.compile(r'^tabla_%s_([\d.]*)_(%s)_([0-9a-f]{12})_g(\d+)\.txt$' % (re.escape(version), marco))


def escritorio_visto(perfil, ws='', appdata=None):
    """Lo recordado del escritorio de un perfil (FicheroDeEscritorioVisto del servidor):
    <cache>\\<carpeta>\\<carpeta del workspace>\\<perfil sin choques><extension>, con la
    carpeta y la extension leidas de esa funcion. Sin ws, el de las baterias en stdio.
    Cuatro baterias lo componian a mano, con el perfil a secas (revisor del paisaje de
    la 1.29.3)."""
    sub, ext = _papelera()['FicheroDeEscritorioVisto']
    return cache_servidor(os.path.join(sub, carpeta_de_workspace(ws), nombre_sin_choques(perfil) + ext), appdata)


def ajustes_fabricados(dpr, appdata=None):
    """El .delphilsp.json que fabrico el servidor para ese .dpr (su cache de
    configuraciones), por la ruta LARGA y entera: la bateria la tiene corta
    (8.3, del %TEMP%) y el servidor la escribe larga; comparar solo la cola
    cruzaba las dos formas en las carpetas cortas (j3, j9 de json_nuestro,
    18-oct-2026). '' si no hay. Vivia en test_json_nuestro_1202: la segunda
    bateria que lo necesito (V91 de la 1.23.1) lo trajo aqui."""
    quiero = os.path.normcase(larga(dpr))
    carpeta = cache_servidor('configs', appdata)
    for f in (os.listdir(carpeta) if os.path.isdir(carpeta) else []):
        p = os.path.join(carpeta, f)
        try:
            proj = json.load(open(p, encoding='utf-8-sig'))['settings']['project']
        except Exception:
            continue
        ruta = (urllib.parse.unquote(urllib.parse.urlparse(proj).path).lstrip('/')
                if proj.startswith('file:') else real(proj))
        if os.path.normcase(larga(ruta)) == quiero:
            return p
    return ''


def planta_intermedios(carpeta):
    """Dos intermedios del escritor atomico ('.<nombre>.<8 hex>' + su extension,
    Lsp.Puertas.TemporalDeSustitucion) en carpeta: uno de hace dos horas (un
    escritor que murio a medias: la purga de la casa lo quita) y uno de ahora
    (uno vivo: se queda). (viejo, fresco). V17 de la 1.23: las purgas de las
    tablas del disenador y de los ajustes del motor no los veian."""
    os.makedirs(carpeta, exist_ok=True)
    viejo = os.path.join(carpeta, '.muerto.txt.0123abcd' + TEMPORAL_SUSTITUCION_EXT)
    fresco = os.path.join(carpeta, '.vivo.txt.89abcdef' + TEMPORAL_SUSTITUCION_EXT)
    for p in (viejo, fresco):
        open(p, 'wb').write(b'x')
    hace = time.time() - 2 * 3600
    os.utime(viejo, (hace, hace))
    return viejo, fresco


def limpia_caches_lsp():
    """Las caches .delphilsp.json de proyectos de las BATERIAS (bajo RAIZ) que
    hayan caido en la cache REAL del usuario (%LOCALAPPDATA%\\DelphiLspMcp\\configs):
    basura de la maquina (131 medidas el 28-sep-2026). Desde el 4-oct-2026 las
    baterias tienen su propia cache (entorno), asi que una aqui es de una
    bateria que no paso por entorno. Solo esas: la cache real es la del
    servicio de produccion, y 'un proyecto que ya no existe' puede ser suyo
    (una letra de red sin montar). Devuelve cuantas quito."""
    from urllib.parse import unquote
    carpeta = cache_servidor('configs', os.environ.get('LOCALAPPDATA', ''))
    if not os.path.isdir(carpeta):
        return 0
    quitadas = 0
    raiz = os.path.normcase(os.path.abspath(RAIZ)) + os.sep  # con separador: no casa delphi-mcp-tests-otro
    for f in glob.glob(os.path.join(carpeta, '*.delphilsp.json')):
        try:
            proyecto = json.load(open(f, encoding='utf-8-sig')).get('settings', {}).get('project', '')
        except Exception:
            continue
        if not proyecto.startswith('file:///'):
            continue
        ruta = unquote(proyecto[len('file:///'):]).replace('/', os.sep)
        if os.path.normcase(os.path.abspath(ruta)).startswith(raiz):
            try:
                os.remove(f)
                quitadas += 1
            except OSError:
                pass
    return quitadas


def hijos_lsp(ppid):
    """Los DelphiLSP.exe cuyo padre es ESE proceso (sus pids). Filtrar por
    padre es obligatorio: en esta maquina suele haber un servidor de produccion
    con los suyos, y contar o matar los de otro seria mucho peor que el bug
    buscado. Estaba en test_tray y se escribio otra vez, distinta y sin tope
    de tiempo, en test_round14 (revision de la 1.7.7): UNA.

    Si la pregunta FALLA, lo dice (RuntimeError): devolvia [] y "no queda
    ningun motor" pasaba sin haber mirado (segunda revision de la 1.7.7)."""
    return hijos_de(ppid, 'DelphiLSP.exe')


def nacio(pid):
    """Cuando nacio ese proceso, en segundos como time.time() (GetProcessTimes). El juez de si dos motores
    vivieron a la vez: tomando muestras con hijos_lsp (un powershell cada una, unas decimas) no se ven dos
    que calientan en menos."""
    import ctypes
    from ctypes import wintypes as wt
    k = ctypes.WinDLL('kernel32', use_last_error=True)
    k.OpenProcess.restype = wt.HANDLE
    k.OpenProcess.argtypes = [wt.DWORD, wt.BOOL, wt.DWORD]
    k.GetProcessTimes.argtypes = [wt.HANDLE] + [ctypes.c_void_p] * 4
    k.CloseHandle.argtypes = [wt.HANDLE]
    h = k.OpenProcess(0x1000, False, pid)  # QUERY_LIMITED_INFORMATION
    if not h:
        raise RuntimeError('no se pudo abrir el proceso %d (error %d)' % (pid, ctypes.get_last_error()))
    try:
        t = [ctypes.c_ulonglong() for _ in range(4)]
        if not k.GetProcessTimes(h, *[ctypes.byref(x) for x in t]):
            raise RuntimeError('GetProcessTimes de %d (error %d)' % (pid, ctypes.get_last_error()))
    finally:
        k.CloseHandle(h)
    return t[0].value / 1e7 - 11644473600  # de 1601 a 1970


def hijos_de(ppid, nombre):
    """Los procesos NOMBRE (el nombre de su exe) cuyo padre es ESE proceso: sus
    pids, ordenados. EL lector de hijos_lsp, para cualquier exe (el programa de
    test que lanza delphi_test, test_delphi_test_servicio). Si la pregunta
    FALLA, RuntimeError (ver hijos_lsp)."""
    p = subprocess.run(
        ['powershell', '-NoProfile', '-Command',
         "$ErrorActionPreference = 'Stop'; "
         "Get-CimInstance Win32_Process -Filter \"Name='%s'\" | "
         "ForEach-Object { \"$($_.ProcessId),$($_.ParentProcessId)\" }" % nombre.replace("'", '')],
        capture_output=True, text=True, timeout=60)
    if p.returncode != 0:
        raise RuntimeError('no se pudo preguntar por los %s (powershell rc=%d): %s'
                           % (nombre, p.returncode, ' '.join(p.stderr.split())[:200]))
    out = p.stdout
    r = []
    for l in out.splitlines():
        p = l.strip().split(',')
        if len(p) == 2 and p[1].isdigit() and int(p[1]) == ppid:
            r.append(int(p[0]))
    return sorted(r)


def cwd_de(pid):
    """El directorio de trabajo REAL de otro proceso, leido de su PEB ('' si
    no se deja leer: ya no esta, o no es nuestro). Es lo que RETIENE una
    carpeta: Windows no deja renombrar ni borrar el directorio de trabajo de
    un proceso vivo, y DelphiLSP hace suyo el de la carpeta del .dpr cuando
    carga la configuracion del proyecto (medido el 29-sep-2026). DelphiLSP es
    de 32 bits; la rama de 64 es para cualquier otro."""
    import ctypes.wintypes as wt
    import struct
    k32 = ctypes.WinDLL('kernel32', use_last_error=True)
    nt = ctypes.WinDLL('ntdll')
    k32.OpenProcess.restype = wt.HANDLE
    k32.OpenProcess.argtypes = [wt.DWORD, wt.BOOL, wt.DWORD]
    k32.ReadProcessMemory.argtypes = [wt.HANDLE, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_size_t,
                                      ctypes.POINTER(ctypes.c_size_t)]
    k32.CloseHandle.argtypes = [wt.HANDLE]
    nt.NtQueryInformationProcess.argtypes = [wt.HANDLE, ctypes.c_int, ctypes.c_void_p, ctypes.c_ulong,
                                             ctypes.c_void_p]

    def leer(h, addr, n):
        buf = ctypes.create_string_buffer(n)
        leidos = ctypes.c_size_t(0)
        if not k32.ReadProcessMemory(h, ctypes.c_void_p(addr), buf, n, ctypes.byref(leidos)):
            raise OSError('ReadProcessMemory %d' % ctypes.get_last_error())
        return buf.raw

    h = k32.OpenProcess(0x0400 | 0x0010, False, pid)   # QUERY_INFORMATION | VM_READ
    if not h:
        return ''
    try:
        peb32 = ctypes.c_void_p(0)
        r = nt.NtQueryInformationProcess(h, 26, ctypes.byref(peb32), ctypes.sizeof(peb32), None)
        if r == 0 and peb32.value:                       # proceso de 32 bits (WOW64)
            pp = struct.unpack('<I', leer(h, peb32.value + 0x10, 4))[0]
            ln, _mx, buf = struct.unpack('<HHI', leer(h, pp + 0x24, 8))
            return leer(h, buf, ln).decode('utf-16-le')

        class PBI(ctypes.Structure):
            _fields_ = [('r1', ctypes.c_void_p), ('peb', ctypes.c_void_p), ('r2', ctypes.c_void_p * 2),
                        ('pid', ctypes.c_void_p), ('r3', ctypes.c_void_p)]
        pbi = PBI()
        nt.NtQueryInformationProcess(h, 0, ctypes.byref(pbi), ctypes.sizeof(pbi), None)
        pp = struct.unpack('<Q', leer(h, pbi.peb + 0x20, 8))[0]
        ln, _mx = struct.unpack('<HH', leer(h, pp + 0x38, 4))
        buf = struct.unpack('<Q', leer(h, pp + 0x40, 8))[0]
        return leer(h, buf, ln).decode('utf-16-le')
    except Exception:
        return ''
    finally:
        k32.CloseHandle(h)


def motores_en(ppid, carpeta):
    """Los motores de ESE servidor que RETIENEN la carpeta: su directorio de
    trabajo es ella o esta dentro (por la forma larga de las dos rutas: una
    corta frente a una larga dejo vacia la primera matriz de las sondas)."""
    base = os.path.normcase(larga(os.path.abspath(carpeta))).rstrip('\\') + '\\'
    r = []
    for pid in hijos_lsp(ppid):
        d = cwd_de(pid)
        if d and (os.path.normcase(larga(d)).rstrip('\\') + '\\').startswith(base):
            r.append(pid)
    return r


def pid_vivo(pid):
    """True si el proceso pid sigue vivo (su codigo de salida es STILL_ACTIVE,
    259); False si ya no existe o acabo. Vivia en test_render_hijos_118 y lo
    necesita test_remoterun (revisor de baterias, 18-oct-2026: "el proceso ha
    muerto" miraba la ausencia de un .pid que borro la propia bateria)."""
    import ctypes
    k = ctypes.WinDLL('kernel32', use_last_error=True)
    k.OpenProcess.argtypes = [ctypes.c_uint32, ctypes.c_int, ctypes.c_uint32]
    k.OpenProcess.restype = ctypes.c_void_p
    k.CloseHandle.argtypes = [ctypes.c_void_p]
    k.GetExitCodeProcess.argtypes = [ctypes.c_void_p, ctypes.POINTER(ctypes.c_uint32)]
    h = k.OpenProcess(0x1000, 0, pid)                     # QUERY_LIMITED_INFORMATION
    if not h:
        err = ctypes.get_last_error()
        if err == 87:                                     # ERROR_INVALID_PARAMETER: no existe
            return False
        raise ctypes.WinError(err)
    try:
        code = ctypes.c_uint32()
        if not k.GetExitCodeProcess(h, ctypes.byref(code)):
            raise ctypes.WinError(ctypes.get_last_error())
        return code.value == 259
    finally:
        k.CloseHandle(h)


def consola(args, **kw):
    """Un programa de CONSOLA de Windows (sc, icacls, cmd /c dir, mklink...) con
    su salida leida en SU pagina, la OEM, y no en UTF-8: con -X utf8 una tilde
    de su texto ("INFORMACION", "Accion") reventaba el hilo lector y stdout
    llegaba None (27-oct-2026: test_service_smoke con sc query, y
    test_delphi_test_contenedor con tasklist). Lo demas, como subprocess.run."""
    return subprocess.run(args, capture_output=True, encoding='oem', errors='replace', **kw)


class EscritorioAparte:
    """Un escritorio de WinSta0 que nadie activa: lo que se lanza en el no se ve en el de quien corre la bateria, ni le
    llega una tecla. Era de test_nodo_teclas; lo necesita test_tray para el cuadro de la bandeja (30-dic-2026)."""

    def __init__(self, nombre):
        from ctypes import wintypes as w
        self.nombre = nombre
        self.u = ctypes.WinDLL('user32', use_last_error=True)
        self.k = ctypes.WinDLL('kernel32', use_last_error=True)
        self.u.CreateDesktopW.restype = w.HANDLE
        self.u.CreateDesktopW.argtypes = [w.LPCWSTR, w.LPCWSTR, ctypes.c_void_p, w.DWORD, w.DWORD, ctypes.c_void_p]
        self.u.CloseDesktop.argtypes = [w.HANDLE]
        self.u.SetThreadDesktop.argtypes = [w.HANDLE]
        self.k.WaitForSingleObject.argtypes = [w.HANDLE, w.DWORD]
        self.k.GetExitCodeProcess.argtypes = [w.HANDLE, ctypes.POINTER(w.DWORD)]
        self.k.CloseHandle.argtypes = [w.HANDLE]
        self.h = self.u.CreateDesktopW(nombre, None, None, 0, 0x10000000, None)  # GENERIC_ALL
        if not self.h:
            raise OSError('CreateDesktop: %d' % ctypes.get_last_error())
        self.procesos = {}

    class Programa:
        """Lo lanzado en el, con lo que las baterias le piden a un Popen."""

        def __init__(self, aparte, pid):
            self.aparte, self.pid = aparte, pid

        def wait(self, segundos):
            """Con que codigo sale; None si no sale en ese plazo."""
            return self.aparte.espera(self.pid, segundos)

        def poll(self):
            return self.wait(0)

    def lanza(self, orden, carpeta, env=None):
        """El Programa lanzado en el; con env, ese entorno y no el de la bateria."""
        from ctypes import wintypes as w

        class SI(ctypes.Structure):
            _fields_ = [('cb', w.DWORD), ('lpReserved', w.LPWSTR), ('lpDesktop', w.LPWSTR), ('lpTitle', w.LPWSTR)] + [
                (n, w.DWORD) for n in ('dwX', 'dwY', 'dwXSize', 'dwYSize', 'dwXCountChars', 'dwYCountChars',
                                       'dwFillAttribute', 'dwFlags')] + [
                ('wShowWindow', w.WORD), ('cbReserved2', w.WORD), ('lpReserved2', ctypes.c_void_p),
                ('hStdInput', w.HANDLE), ('hStdOutput', w.HANDLE), ('hStdError', w.HANDLE)]

        class PI(ctypes.Structure):
            _fields_ = [('hProcess', w.HANDLE), ('hThread', w.HANDLE), ('dwProcessId', w.DWORD), ('dwThreadId', w.DWORD)]
        self.k.CreateProcessW.argtypes = [w.LPCWSTR, w.LPWSTR, ctypes.c_void_p, ctypes.c_void_p, w.BOOL, w.DWORD,
                                          ctypes.c_void_p, w.LPCWSTR, ctypes.POINTER(SI), ctypes.POINTER(PI)]
        si = SI()
        si.cb = ctypes.sizeof(si)
        si.lpDesktop = 'WinSta0\\' + self.nombre
        pi = PI()
        bloque, extra = None, 0
        if env is not None:
            bloque = ctypes.create_unicode_buffer(''.join('%s=%s\0' % kv for kv in sorted(env.items())) + '\0')
            extra = 0x400  # CREATE_UNICODE_ENVIRONMENT
        if not self.k.CreateProcessW(None, ctypes.create_unicode_buffer(orden), None, None, False,
                                     0x08000000 | extra, bloque, carpeta, ctypes.byref(si), ctypes.byref(pi)):
            raise OSError('CreateProcess: %d' % ctypes.get_last_error())
        self.k.CloseHandle(pi.hThread)
        self.procesos[pi.dwProcessId] = pi.hProcess
        return self.Programa(self, pi.dwProcessId)

    def espera(self, pid, segundos):
        from ctypes import wintypes as w
        if self.k.WaitForSingleObject(self.procesos[pid], int(segundos * 1000)) != 0:
            return None
        rc = w.DWORD()
        self.k.GetExitCodeProcess(self.procesos[pid], ctypes.byref(rc))
        return rc.value

    def cuadro(self, pid, segundos):
        """El cuadro de dialogo de Windows (un MessageBox) que ese proceso abra en ese plazo: su texto, y se cierra como
        con la X. '' si no abre ninguno. En un hilo suyo, que es quien pasa al escritorio aparte."""
        from ctypes import wintypes as w
        import threading
        dicho = []

        def mira():
            u = self.u
            CADA = ctypes.WINFUNCTYPE(w.BOOL, w.HWND, w.LPARAM)
            u.EnumDesktopWindows.argtypes = [w.HANDLE, CADA, w.LPARAM]
            u.EnumChildWindows.argtypes = [w.HWND, CADA, w.LPARAM]
            u.GetWindowThreadProcessId.argtypes = [w.HWND, ctypes.POINTER(w.DWORD)]
            u.GetClassNameW.argtypes = [w.HWND, w.LPWSTR, ctypes.c_int]
            u.SendMessageTimeoutW.argtypes = [w.HWND, w.UINT, w.WPARAM, ctypes.c_void_p, w.UINT, w.UINT, ctypes.c_void_p]
            u.PostMessageW.argtypes = [w.HWND, w.UINT, w.WPARAM, w.LPARAM]
            if not u.SetThreadDesktop(self.h):
                dicho.append('SetThreadDesktop: %d' % ctypes.get_last_error())
                return
            hasta = time.time() + segundos
            while time.time() < hasta:
                vistos = []

                def una(h, _):
                    suyo = w.DWORD()
                    u.GetWindowThreadProcessId(h, ctypes.byref(suyo))
                    clase = ctypes.create_unicode_buffer(64)
                    u.GetClassNameW(h, clase, 64)
                    if suyo.value == pid and clase.value == '#32770':
                        vistos.append(h)
                    return True
                u.EnumDesktopWindows(self.h, CADA(una), 0)
                if vistos:
                    textos = []

                    def hijo(h, _):
                        b = ctypes.create_unicode_buffer(4096)
                        u.SendMessageTimeoutW(h, 0x0D, 4096, b, 2, 2000, None)  # WM_GETTEXT, SMTO_ABORTIFHUNG
                        textos.append(b.value)
                        return True
                    u.EnumChildWindows(vistos[0], CADA(hijo), 0)
                    u.PostMessageW(vistos[0], 0x10, 0, 0)  # WM_CLOSE
                    dicho.append('\n'.join(x for x in textos if x))
                    return
                time.sleep(0.1)
        h = threading.Thread(target=mira)
        h.start()
        h.join()
        return dicho[0] if dicho else ''

    def cierra(self):
        for pid, h in self.procesos.items():
            if self.k.WaitForSingleObject(h, 0) != 0:
                subprocess.run(['taskkill', '/PID', str(pid), '/T', '/F'], capture_output=True)
            self.k.CloseHandle(h)
        self.procesos = {}
        self.u.CloseDesktop(self.h)


def memoria_pico(pid):
    """Los bytes PRIVADOS que el proceso pid ha llegado a tener (PeakPagefileUsage
    de GetProcessMemoryInfo): lo que mide si un servidor leyo entero algo que
    no debia (test_cola_salida_1231, V80 de la 1.23.1)."""
    import ctypes
    from ctypes import wintypes

    class _Cuentas(ctypes.Structure):
        _fields_ = [('cb', wintypes.DWORD), ('PageFaultCount', wintypes.DWORD)] + [
            (n, ctypes.c_size_t) for n in (
                'PeakWorkingSetSize', 'WorkingSetSize', 'QuotaPeakPagedPoolUsage', 'QuotaPagedPoolUsage',
                'QuotaPeakNonPagedPoolUsage', 'QuotaNonPagedPoolUsage', 'PagefileUsage', 'PeakPagefileUsage')]
    k = ctypes.WinDLL('kernel32', use_last_error=True)
    k.OpenProcess.argtypes = [ctypes.c_uint32, ctypes.c_int, ctypes.c_uint32]
    k.OpenProcess.restype = ctypes.c_void_p
    k.CloseHandle.argtypes = [ctypes.c_void_p]
    p = ctypes.WinDLL('psapi', use_last_error=True)
    p.GetProcessMemoryInfo.argtypes = [ctypes.c_void_p, ctypes.c_void_p, ctypes.c_uint32]
    h = k.OpenProcess(0x1000 | 0x0010, 0, pid)            # QUERY_LIMITED_INFORMATION | VM_READ
    if not h:
        raise ctypes.WinError(ctypes.get_last_error())
    try:
        c = _Cuentas()
        c.cb = ctypes.sizeof(c)
        if not p.GetProcessMemoryInfo(h, ctypes.byref(c), c.cb):
            raise ctypes.WinError(ctypes.get_last_error())
        return c.PeakPagefileUsage
    finally:
        k.CloseHandle(h)


def etiqueta_de_integridad(ruta):
    """El SID de la etiqueta de integridad de ruta, preguntado a WINDOWS (su
    SACL, GetNamedSecurityInfo): 'S-1-16-4096' Low, 'S-1-16-8192' Medium...;
    None si no lleva etiqueta explicita (la de por defecto, Medium). Dos
    baterias leian el texto de icacls en ingles o en castellano: en otro
    idioma no la veian nunca (revisor de baterias, 18-oct-2026)."""
    import ctypes
    from ctypes import wintypes as wt
    adv = ctypes.WinDLL('advapi32', use_last_error=True)
    k = ctypes.WinDLL('kernel32')
    adv.GetNamedSecurityInfoW.argtypes = [wt.LPCWSTR, ctypes.c_int, wt.DWORD, ctypes.c_void_p, ctypes.c_void_p,
                                          ctypes.c_void_p, ctypes.POINTER(ctypes.c_void_p),
                                          ctypes.POINTER(ctypes.c_void_p)]
    adv.GetNamedSecurityInfoW.restype = wt.DWORD
    adv.GetAce.argtypes = [ctypes.c_void_p, wt.DWORD, ctypes.POINTER(ctypes.c_void_p)]
    adv.ConvertSidToStringSidW.argtypes = [ctypes.c_void_p, ctypes.POINTER(wt.LPWSTR)]
    k.LocalFree.argtypes = [ctypes.c_void_p]
    sacl, sd = ctypes.c_void_p(), ctypes.c_void_p()
    # SE_FILE_OBJECT = 1, LABEL_SECURITY_INFORMATION = 0x10 (se lee sin privilegios)
    err = adv.GetNamedSecurityInfoW(ruta, 1, 0x10, None, None, None, ctypes.byref(sacl), ctypes.byref(sd))
    if err:
        raise ctypes.WinError(err)
    try:
        if not sacl.value:
            return None
        cuantos = ctypes.c_ushort.from_address(sacl.value + 4).value     # ACL.AceCount
        for i in range(cuantos):
            ace = ctypes.c_void_p()
            if not adv.GetAce(sacl, i, ctypes.byref(ace)):
                continue
            if ctypes.c_ubyte.from_address(ace.value).value != 0x11:     # SYSTEM_MANDATORY_LABEL_ACE
                continue
            texto = wt.LPWSTR()
            if adv.ConvertSidToStringSidW(ace.value + 8, ctypes.byref(texto)):   # header(4) + mask(4)
                try:
                    return texto.value
                finally:
                    k.LocalFree(texto)
        return None
    finally:
        k.LocalFree(sd)


def suspende(pid):
    """Suspende un proceso: sigue vivo y deja de leer, de contestar y de gastar
    CPU. Asi se ve un motor COLGADO. Andamio, no lo que se mide. Estaba en
    test_lsp_paralelo y lo necesita tambien test_motor_vida: UNA."""
    import ctypes
    k32 = ctypes.windll.kernel32
    k32.OpenProcess.restype = ctypes.c_void_p
    h = k32.OpenProcess(0x0800, False, pid)              # PROCESS_SUSPEND_RESUME
    if not h:
        return False
    rc = ctypes.windll.ntdll.NtSuspendProcess(ctypes.c_void_p(h))
    k32.CloseHandle(ctypes.c_void_p(h))
    return rc == 0


def reanuda(pid):
    """La inversa de suspende."""
    import ctypes
    k32 = ctypes.windll.kernel32
    k32.OpenProcess.restype = ctypes.c_void_p
    h = k32.OpenProcess(0x0800, False, pid)              # PROCESS_SUSPEND_RESUME
    if not h:
        return False
    rc = ctypes.windll.ntdll.NtResumeProcess(ctypes.c_void_p(h))
    k32.CloseHandle(ctypes.c_void_p(h))
    return rc == 0


def foto_de_procesos():
    """{pid: (pid del padre, nombre del exe)} de lo que corre AHORA (la foto de Toolhelp): sin powershell, en
    milisegundos. Vivia dentro de renderizador_hijo_de; la segunda pregunta fue la de VigiaDeAjenos."""
    from ctypes import wintypes as w

    class PE32(ctypes.Structure):
        _fields_ = [('dwSize', w.DWORD), ('cntUsage', w.DWORD), ('th32ProcessID', w.DWORD),
                    ('th32DefaultHeapID', ctypes.c_size_t), ('th32ModuleID', w.DWORD), ('cntThreads', w.DWORD),
                    ('th32ParentProcessID', w.DWORD), ('pcPriClassBase', ctypes.c_long), ('dwFlags', w.DWORD),
                    ('szExeFile', ctypes.c_wchar * 260)]

    k32 = ctypes.WinDLL('kernel32', use_last_error=True)
    k32.CreateToolhelp32Snapshot.restype = w.HANDLE
    k32.Process32FirstW.argtypes = k32.Process32NextW.argtypes = [w.HANDLE, ctypes.POINTER(PE32)]
    k32.CloseHandle.argtypes = [w.HANDLE]
    snap = k32.CreateToolhelp32Snapshot(0x2, 0)                  # TH32CS_SNAPPROCESS
    pe = PE32()
    pe.dwSize = ctypes.sizeof(PE32)
    foto = {}
    ok = k32.Process32FirstW(snap, ctypes.byref(pe))
    while ok:
        foto[pe.th32ProcessID] = (pe.th32ParentProcessID, pe.szExeFile)
        ok = k32.Process32NextW(snap, ctypes.byref(pe))
    k32.CloseHandle(snap)
    return foto


def renderizador_hijo_de(pid_padre, nombre='delphiformrendervcl.exe', excluir=()):
    """El pid del renderizador que lanzo ESE servidor (0 si aun no hay), salvo los de
    excluir. Sin powershell: un renderizador vive un segundo. Estaba en
    test_hijo_sin_finalizar_1212. Desde el juez vivo (P3 de la 1.32.0) un ayudante de una
    llamada ANTERIOR puede seguir vivo, libre: el que atiende ESTA llamada es uno que no
    estaba al empezarla - excluir = renderizadores_hijos_de(...) tomados antes."""
    for pid, (padre, exe) in foto_de_procesos().items():
        if padre == pid_padre and exe.lower() == nombre and pid not in excluir:
            return pid
    return 0


def renderizadores_hijos_de(pid_padre, nombre='delphiformrendervcl.exe'):
    """Todos los renderizadores vivos de ESE servidor (sus pids): los que hay ANTES de una
    llamada, para que renderizador_hijo_de encuentre el que la atiende."""
    vistos = []
    while True:
        p = renderizador_hijo_de(pid_padre, nombre, vistos)
        if not p:
            return vistos
        vistos.append(p)


def es_esta_maquina(host):
    """El "host" que dice un servidor lanzado AQUI es el nombre de esta
    maquina (el NetBIOS, el de %COMPUTERNAME%, que es el que da
    GetComputerName). Vacio no vale. Estaba escrito tres veces."""
    return bool(host) and host.lower() == os.environ.get('COMPUTERNAME', '').lower()


PREFIJO_ROJA = 'roja_'


def sin_credenciales(carpeta_):
    """La credencial de las bases de prueba no se queda en la carpeta de una bateria que sale roja o que se corta: el
    json de conexiones que puso junto a su servidor. run_all lo quitaba de <raiz>\\db_x, pero desde la 1.38 la roja ya
    se llama roja_db_x cuando llega (29-dic-2026: seis copias en el temporal)"""
    for sitio in ('srv', ''):
        f = os.path.join(carpeta_, sitio, 'connections', 'databases', 'db-connections.json')
        if os.path.isfile(f) and not por_que_no_se_borra(f):
            os.remove(f)


def _aparta_la_roja(ruta):
    """Si RUTA es la carpeta de esta bateria (la de carpeta()) y ya ha fallado algo, pasa a llamarse
    <raiz temporal>\\roja_<nombre> en vez de borrarse, y lo dice: dentro va el log de su servidor, con la respuesta
    entera. 466 baterias borran la suya al acabar, tambien rojas: de un rojo de una vez en la regresion del
    26-dic-2026 solo quedo una linea cortada, y no se pudo saber que habia contestado el servidor. La de una pasada
    anterior se quita; run_all barre la raiz al empezar. False si no es el caso, o si no se deja mover. El sys.exit(0)
    de fin() no es un fallo: 11 baterias verdes borran la suya en el finally de esa salida"""
    padre, nombre = os.path.split(os.path.abspath(ruta))
    en_curso = sys.exc_info()[1]
    roja = F or (en_curso.code if isinstance(en_curso, SystemExit) else en_curso is not None)
    if not roja or nombre.startswith(PREFIJO_ROJA) \
            or os.path.normcase(padre) != os.path.normcase(os.path.abspath(RAIZ)):
        return False
    guardada = os.path.join(padre, PREFIJO_ROJA + nombre)
    borra(guardada)
    for _ in range(10):  # un proceso que acaba de salir suelta lo suyo un momento despues (carpeta)
        try:
            os.rename(ruta, guardada)
        except OSError:
            time.sleep(0.5)
        else:
            sin_credenciales(guardada)
            imprime('NOTA: con un rojo, su carpeta se queda en %s' % guardada)
            return True
    return False


def por_que_no_se_borra(ruta, fuera=''):
    """'' si las baterias pueden borrar esa ruta; si no, por que no. Solo mira: no toca nada. Solo lo de DENTRO de
    RAIZ, y sin cruzar un enlace para llegar. borra() borraba cualquier ruta que le dieran (David, 28-dic-2026: "me
    da mas miedo que una caja de bombas"). fuera: el motivo de quien borra algo SUYO en otro sitio (el NAS, otra
    unidad); ahi el nombre tiene que decir de quien es: 'bateria', o el pid de esta."""
    pelada = str(ruta or '').replace('\\\\?\\', '')
    if not pelada.strip():
        return 'la ruta viene vacia'
    if not os.path.splitdrive(pelada)[0]:
        return 'no dice en que unidad esta'

    def entera(p):
        # sin puntos, y en su forma larga: C:\Users\ABCDEF~1 es la misma carpeta que la de verdad. Lo que no
        # existe no tiene forma larga: la de lo que lo contiene
        hay, queda = os.path.abspath(p), ''
        while not os.path.lexists(hay) and os.path.dirname(hay) != hay:
            hay, queda = os.path.dirname(hay), '\\' + os.path.basename(hay) + queda
        return os.path.normcase(larga(hay).rstrip('\\') + queda)
    suya, casa = entera(pelada), entera(RAIZ)
    if not suya.startswith(casa + '\\'):
        nombre = os.path.basename(suya)
        if fuera and ('bateria' in nombre or str(os.getpid()) in nombre):
            return ''
        return 'no esta dentro de %s%s' % (RAIZ, ', y su nombre no dice que sea de esta bateria' if fuera else '')
    encima = os.path.dirname(suya)
    while len(encima) >= len(casa):
        if os.path.isjunction(encima) or os.path.islink(encima):
            return 'se llega a ella cruzando el enlace %s' % encima
        encima = os.path.dirname(encima)
    return ''


def borra(ruta, pasadas=20, fuera=''):
    """EL borrado de las baterias: pregunta antes a por_que_no_se_borra, y si no se puede, RuntimeError.
    Borra un arbol aunque tenga ficheros de SOLO LECTURA (los objetos de un
    .git los son): rmtree con ignore_errors los dejaba ahi, y la pasada
    siguiente de la bateria reventaba en makedirs (medido 2026-09-26 en
    test_v012, 148 objetos). Un enlace se quita como enlace, nunca lo de detras.
    La carpeta de una bateria ROJA no se borra: se aparta (_aparta_la_roja)."""
    pega = por_que_no_se_borra(ruta, fuera)
    if pega:
        raise RuntimeError('NO SE BORRA %s: %s' % (ruta, pega))
    if os.path.isjunction(ruta) or os.path.islink(ruta):
        if os.path.isdir(ruta):
            os.rmdir(ruta)
        else:
            os.remove(ruta)
        return
    if not os.path.exists(ruta) or _aparta_la_roja(ruta):
        return

    def quita_ro(func, p, _exc):
        try:
            os.chmod(p, stat.S_IWRITE)
            func(p)
        except OSError:
            pass
    # unas pasadas: un proceso que acaba de morir (el servidor, un
    # renderizador suyo) suelta sus ficheros un poco despues, y una sola
    # pasada dejaba el arbol a medias en %TEMP% (segunda revision de la 1.17.0). pasadas: cada una con
    # medio segundo; quien sabe que su arbol tarda mas en soltarse pide mas (la copia de la suite
    # DUnitX: 12 s tras acabar, medido el 7-nov-2026)
    for i in range(pasadas):
        shutil.rmtree(ruta, onexc=quita_ro)
        if not os.path.exists(ruta):
            return
        if i == 0:
            # un deny de ilegible() que viajo con su carpeta (la operacion la
            # movio): fuera en todo el arbol, o rmtree no entra nunca
            subprocess.run(['icacls', ruta, '/remove:d', os.environ.get('USERNAME', ''), '/t', '/c', '/q'],
                           capture_output=True)
        time.sleep(0.5)


import contextlib


@contextlib.contextmanager
def solo_lectura(ruta):
    """Pone el atributo +R a un fichero mientras dura el bloque y lo quita al
    salir, aunque el fichero ya no este: el finally con os.chmod() reventaba la
    bateria (FileNotFoundError) justo cuando volvia el fallo que vigilaba
    (E134 contra la octava; decima revision). Un fichero que la operacion
    movio o copio se destapa por su ruta nueva con el segundo argumento de
    solo_lectura_quita, o borra() lo quita igual."""
    os.chmod(ruta, stat.S_IREAD)
    try:
        yield ruta
    finally:
        solo_lectura_quita(ruta)


@contextlib.contextmanager
def ilegible(ruta):
    """La CARPETA no se deja listar mientras dura el bloque: un deny de
    "leer datos / listar" (RD) para el usuario que corre la bateria, que es el
    del servidor que lanza, sin herencia. Al salir se quita el deny; si la
    operacion la movio, lo quita borra() en el arbol que la contenga."""
    yo = os.environ.get('USERNAME', '')
    subprocess.run(['icacls', ruta, '/deny', yo + ':(RD)'], capture_output=True, check=True)
    try:
        yield ruta
    finally:
        if os.path.exists(ruta):
            subprocess.run(['icacls', ruta, '/remove:d', yo], capture_output=True)


def solo_lectura_quita(*rutas):
    """Quita el +R de cada ruta que exista (nunca lanza)."""
    for r in rutas:
        try:
            if os.path.exists(r):
                os.chmod(r, stat.S_IREAD | stat.S_IWRITE)
        except OSError:
            pass


_k32 = None


@contextlib.contextmanager
def bloqueado(ruta, lectura=False):
    """Otro proceso "tiene" el fichero mientras dura el bloque: abierto con
    CreateFileW sin compartir (lectura=False: ni leer) o compartiendo solo la
    lectura (lectura=True: leer si, mover o escribir no). Estaba escrito 13
    veces con los numeros a mano (0x80000000, 3, 0x80)."""
    global _k32
    if _k32 is None:
        from ctypes import wintypes
        _k32 = ctypes.WinDLL('kernel32', use_last_error=True)
        _k32.CreateFileW.argtypes = [wintypes.LPCWSTR, wintypes.DWORD, wintypes.DWORD, wintypes.LPVOID,
                                     wintypes.DWORD, wintypes.DWORD, wintypes.HANDLE]
        _k32.CreateFileW.restype = wintypes.HANDLE
    GENERIC_READ, FILE_SHARE_READ, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL = 0x80000000, 1, 3, 0x80
    h = _k32.CreateFileW(ruta, GENERIC_READ, FILE_SHARE_READ if lectura else 0, None,
                         OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, None)
    if h in (None, 0, -1, 0xFFFFFFFFFFFFFFFF):
        raise OSError('no se pudo abrir sin compartir: %s' % ruta)
    try:
        yield h
    finally:
        _k32.CloseHandle(h)


def bytes_de(p):
    """Los bytes de un fichero; None si no existe (borrado no es vacio). Lo escribian a mano mas de 150
    baterias (lee / escribe / bytes_de, contado el 21-dic-2026): las nuevas lo toman de aqui, las otras siguen con
    su copia."""
    if not os.path.exists(p):
        return None
    with open(p, 'rb') as f:
        return f.read()


def escribe_bytes(p, datos):
    """Esos bytes tal cual, sin traducir saltos: lo que guarda otro proceso (el IDE, otro agente)."""
    with open(p, 'wb') as f:
        f.write(datos)


# donde busca el RTL de Delphi el idioma de un exe (System.pas,
# GetLocaleOverride): un valor por exe, con su ruta LARGA
LOCALES_RTL = r'Software\Embarcadero\Locales'


@contextlib.contextmanager
def idioma_rtl(exe, idioma):
    """El RTL de Delphi de ESE exe habla otro idioma mientras dura el bloque
    ('DE', 'FR', 'JA': los rtl370.de/.fr/.ja que instala el IDE junto a
    rtl370.bpl), y se quita al salir. Un Windows es-ES no tiene ES y lee en
    ingles; uno aleman, en aleman (medido el 18-oct-2026 con el ayudante FMX:
    "Fehler beim Lesen von EditRight.FontColor").

    Es el UNICO sitio donde una bateria escribe en el HKCU real (test_paisaje lo
    vigila): no hay otro canal (el RTL lo lee de ahi, GetLocaleOverride), un
    valor por exe con la ruta de la COPIA de la bateria - nunca la del IDE ni la
    de bds.exe -, y se quita al salir. Al entrar, los que dejo una bateria que
    murio a medias: bajo RAIZ y con el exe ya borrado."""
    nombre = larga(exe)
    raiz = os.path.normcase(larga(RAIZ)) + os.sep
    with winreg.CreateKey(winreg.HKEY_CURRENT_USER, LOCALES_RTL) as k:
        huerfanos, i = [], 0
        while True:
            try:
                valor = winreg.EnumValue(k, i)[0]
            except OSError:
                break
            if os.path.normcase(valor).startswith(raiz) and not os.path.exists(valor):
                huerfanos.append(valor)
            i += 1
    if huerfanos:
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, LOCALES_RTL, 0, winreg.KEY_SET_VALUE) as k:
            for valor in huerfanos:
                winreg.DeleteValue(k, valor)
    with winreg.CreateKey(winreg.HKEY_CURRENT_USER, LOCALES_RTL) as k:
        winreg.SetValueEx(k, nombre, 0, winreg.REG_SZ, idioma)
    try:
        yield nombre
    finally:
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, LOCALES_RTL, 0, winreg.KEY_SET_VALUE) as k:
            winreg.DeleteValue(k, nombre)


def valor_del_ide(subclave, nombre, bds=None):
    """EL lector de la configuracion por usuario del IDE, como la lee el servidor
    (Lsp.Discovery.IdeConfigValue): el valor NOMBRE ('' = el por defecto) de
    HKCU\\Software\\Embarcadero\\BDS\\<ver>\\<subclave> ('' = la de la version). Sin
    bds, la version activa (version_activa). '' si no esta o no es texto. La
    clave del IDE estaba compuesta a mano en raiz_del_ide y en varias baterias."""
    ruta = 'Software\\Embarcadero\\BDS\\%s' % (bds or version_activa()) + ('\\' + subclave if subclave else '')
    try:
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, ruta) as k:
            valor, tipo = winreg.QueryValueEx(k, nombre)
    except OSError:
        return ''
    return valor if tipo in (winreg.REG_SZ, winreg.REG_EXPAND_SZ) else ''


def raiz_del_ide(bds=None):
    """La carpeta del IDE sin la barra final, leida del registro: lo que el
    servidor le dice al renderizador con --bdsroot. Sin bds, la de la version
    activa (version_activa). '' sin esa instalacion."""
    return valor_del_ide('', 'RootDir', bds).rstrip('\\')


def ide_prefiere_utf8(bds=None):
    """True si el IDE de esta maquina crea los fuentes en UTF-8 (con BOM): su
    Editor\\DefaultFileFilter nombra el filtro utf8toutf8. EL juez del servidor
    (Lsp.Discovery.IdeDefaultUtf8, NewFileEncName): con False crea en ANSI, sin
    BOM. Dos baterias daban el BOM por hecho, como en el IDE de David."""
    return 'utf8toutf8' in valor_del_ide('Editor', 'DefaultFileFilter', bds).lower()


def sufijo_del_ide(raiz=None):
    """Los tres digitos que llevan los paquetes de ESTA instalacion ('370': dclstd370.bpl,
    paclientcore370.bpl), del compilador que HAY en su bin (dcc32<NNN>.dll), por la misma
    regla del servidor (Lsp.Discovery.SufijoDelCompilador). Sin raiz, la del IDE activo.
    '' si no hay ninguno."""
    for f in sorted(glob.glob(os.path.join(raiz or raiz_del_ide(), 'bin', 'dcc32*.dll'))):
        n = os.path.basename(f).lower()
        if len(n) == 12 and n[5:8].isdigit():
            return n[5:8]
    return ''


def juez_en_idioma(render, form, idioma=None, bds=None):
    """Lo que dice el renderizador RENDER, lanzado a mano y con su RTL en ese
    idioma, al cargar FORM como lo juzga el servidor. A mano: el idioma de un
    exe se elige en HKCU (idioma_rtl), que dentro del contenedor no se lee y
    alli no llegaria; dentro habla el de Windows (V65 de la 1.24). Sin idioma,
    el que le da Windows, sin elegirlo: el mismo con el que el servidor lo
    lanza, el juez de lo que el lector le dice a una puerta."""
    bds = bds or version_activa()
    with idioma_rtl(render, idioma) if idioma else contextlib.nullcontext():
        p = subprocess.run([render, '--path', form, '--writeback', 'on', '--timeout', '120000', '--bds', bds,
                            '--bdsroot', raiz_del_ide(bds)], capture_output=True, timeout=240,
                           cwd=os.path.dirname(form))
    return p.stdout.decode('utf-8', 'replace')


def rtl_tiene_idioma(idioma, raiz=None):
    """True si el RTL de la instalacion trae los recursos de ese idioma ('DE'): el
    rtl<sufijo>.de que instala el IDE junto a su rtl<sufijo>.bpl, en su bin, el que
    carga el RTL de un exe al que se le pide ese idioma (idioma_rtl). Sin el no hay
    ese idioma que medir: el RTL habla el de su base. El sufijo, el de la instalacion
    (sufijo_del_ide); sin raiz, la del IDE activo. Estaba copiado en dos baterias."""
    raiz = raiz or raiz_del_ide()
    sufijo = sufijo_del_ide(raiz)
    return bool(sufijo) and os.path.isfile(os.path.join(raiz, 'bin', 'rtl%s.%s' % (sufijo, idioma.lower())))


def lo_que_dijo_el_lector(salida, componente, propiedad):
    """(motivo, mensaje) de lo que el lector del IDE dijo de componente.propiedad en la
    salida de un renderizador (juez_en_idioma): su linea NOTLOADED= o IGNORED=, partida
    por EL formato del protocolo, leido de FormRenderProtocolo.inc (<cabeza>|<fichero>|
    <Name>|<ruta>|<motivo>|<mensaje>: lo compone FormRender.Comun.EnCabezaYPartes y lo lee
    Lsp.FormRender.DeCabezaYPartes), en el idioma de SU RTL. ('', '') si no la hay. Dos
    baterias lo partian a mano por '|Edit1|FontColor|'."""
    rel = 'Render/FormRenderProtocolo.inc'
    claves = (cadena_del_fuente(rel, 'FR_NOT_LOADED'), cadena_del_fuente(rel, 'FR_IGNORED'))
    sep = cadena_del_fuente(rel, 'FR_PARTES_SEP')
    for linea in (salida or '').splitlines():
        clave = next((c for c in claves if linea.startswith(c)), None)
        partes = linea[len(clave):].split(sep, 5) if clave else []
        if len(partes) == 6 and partes[2] == componente and partes[3] == propiedad:
            return partes[4], partes[5]
    return '', ''


def carpeta(nombre):
    """<raiz temporal>\\<nombre>, vacia: lo que dejo una pasada anterior no
    puede sostener a esta. Si no se puede vaciar, lo dice (no sigue encima)."""
    base = os.path.join(RAIZ, nombre)
    # Unos intentos: en Windows un proceso que acaba de salir (git, el propio
    # servidor) suelta sus handles con un momento de retraso.
    for _ in range(10):
        borra(base)
        if not os.path.exists(base):
            break
        time.sleep(0.5)
    if os.path.exists(base):
        raise RuntimeError('no puedo vaciar %s (algo lo tiene abierto?)' % base)
    os.makedirs(base)
    return base


def fuera_de_la_jaula(nombre):
    """<raiz temporal>\\<nombre>-fuera, vacia: una carpeta para lo que el servidor LANZA por su ruta (un paclient
    o un adb de mentira) que no esta en ninguna jaula, aunque la bateria tenga la raiz en su carpeta entera.
    Desde la 1.27 un programa en una carpeta donde la sesion escribe no se lanza (ProgramaFueraDelAgente:
    ADB-035, RUN-027). Se quita al salir la bateria."""
    import atexit
    d = carpeta(nombre + '-fuera')
    atexit.register(borra, d)
    return d


def paclient_falso(nombre):
    """El paclient de mentira (tests/python/paclient_stub.py, por un .cmd) fuera de la jaula (fuera_de_la_jaula):
    estaba escrito a mano en cinco baterias, y tres lo dejaban dentro de su raiz."""
    stub = os.path.join(fuera_de_la_jaula(nombre), 'paclient.cmd')
    with open(stub, 'w', newline='') as f:
        f.write('@echo off\r\npython "%s" %%*\r\n' % os.path.join(HERE, 'paclient_stub.py'))
    return stub


CONVERSOR = 'DelphiStyleConvert.exe'
# Win32, como el IDE: su escritor de texto es el del IDE (los flotantes con 18 decimales; V141 de la 1.23.1)
CONVERSOR_COMPILADO = os.path.join(REPO, 'src', 'StyleConvert', 'Compiled', 'Win32', 'Release', CONVERSOR)
# Los renderizadores de forms de delphi_designer preview (1.17.0): Win32, junto
# al servidor como el conversor. UNA tabla de ayudantes -> donde se compilan,
# para run_all (la copia limpia) y copia_exe (la de cada bateria).
RENDERIZADORES = ('DelphiFormRenderVcl.exe', 'DelphiFormRenderFmx.exe')
AYUDANTES = {CONVERSOR: CONVERSOR_COMPILADO}
AYUDANTES.update({r: os.path.join(REPO, 'src', 'Render', 'Win32', 'Release', r) for r in RENDERIZADORES})
# Lo que compila cada binario que viaja: sus carpetas y, del servidor, los .inc de protocolo que
# incluye de las de sus ayudantes. Un binario mas viejo que sus fuentes es el de un build fallido, y
# las baterias probaban el codigo de ayer (27-sep-2026). UNA tabla para release_check y run_all: la
# frescura del servidor no veia esos .inc, y el conversor no tenia ninguna (revisor de baterias de la 1.27)
def _de_otra_carpeta(*rel_dpr):
    """Lo que un .dpr compila de OTRA carpeta, como lo lee dcc: cada unidad que nombra con su
    ruta (in '...'), por su mascara, y los .inc de esas carpetas (los incluye una de ellas). El
    juez es el .dpr: la tabla de abajo lo imitaba a mano y no veia que el conversor compila
    Lsp.DesignerForma, Lsp.Pascal y FormRender.Partes, ni los renderizadores sus seis de
    src/Server (8-nov-2026)."""
    partes = []
    dpr = os.path.join(REPO, *rel_dpr)
    carpeta = os.path.normcase(os.path.dirname(dpr))
    with open(dpr, encoding='utf-8-sig', errors='replace') as f:
        texto = f.read()
    for rel in re.findall(r"\bin\s+'([^']+)'", texto):
        full = os.path.normpath(os.path.join(os.path.dirname(dpr), rel))
        if os.path.normcase(os.path.dirname(full)) == carpeta:
            continue
        p = os.path.relpath(full, REPO).split(os.sep)
        for mascara in (os.path.splitext(p[-1])[0] + '.*', '*.inc'):
            t = tuple(p[:-1] + [mascara])
            if t not in partes:
                partes.append(t)
    return tuple(partes)


FUENTES_DE = {
    EXE_COMPILADO: (('src', 'Server'), ('vendor', 'src'), ('src', 'Render', '*.inc'),
                    ('src', 'DesktopNode', '*.inc'), ('src', 'StyleConvert', '*.inc')),
    CONVERSOR_COMPILADO: (('src', 'StyleConvert'),) + _de_otra_carpeta('src', 'StyleConvert', 'DelphiStyleConvert.dpr'),
}
# ...y los cuatro de node\\, tambien lo que su .dpr compila de otra carpeta: llevaban solo la suya, y el lanzador
# compila Lsp.NombresDeTrabajo, Lsp.ProcessLaunch y cuatro unidades del nodo (revisor de baterias de la 1.38)
FUENTES_DE.update({os.path.join(REPO, 'node', n + ext): (('src', c),) + _de_otra_carpeta('src', c, n + '.dpr')
                   for n, c in (('McpDesktopNode', 'DesktopNode'), ('McpRunJob', 'RunJob')) for ext in ('', '.exe')})
FUENTES_DE.update({AYUDANTES[r]: (('src', 'Render'),) + _de_otra_carpeta('src', 'Render', os.path.splitext(r)[0] + '.dpr')
                   for r in RENDERIZADORES})


def fuente_mas_nueva(*partes):
    """La fecha del fuente mas nuevo de una carpeta del repo (sin lo compilado, la papelera, el
    historial del IDE ni la bateria manual de src/Render), o de los ficheros de una mascara
    ('src', 'Render', '*.inc'). Estaba en release_check."""
    ruta = os.path.join(REPO, *partes)
    if '*' in partes[-1]:
        return max([os.path.getmtime(f) for f in glob.glob(ruta)] or [0.0])
    t = 0.0
    for root, dirs, files in os.walk(ruta):
        dirs[:] = [d for d in dirs if d not in ('Win64', 'Win32', 'Linux64', 'Compiled', PAPELERA, '__history', 'Pruebas')]
        for f in files:
            # ...y lo que el compilador mete en el binario: un form (UTrayMain.dfm) y un .rc (revisor del arnes
            # de la 1.35: un cambio solo en el .dfm dejaba "binario rancio" en verde con el exe viejo)
            if f.lower().endswith(('.pas', '.dpr', '.inc', '.dproj', '.dfm', '.fmx', '.rc')):
                t = max(t, os.path.getmtime(os.path.join(root, f)))
    return t


def binario_rancio(binario):
    """'' si el binario (una clave de FUENTES_DE) existe y no es mas viejo que sus fuentes; si
    no, por que."""
    if not os.path.exists(binario):
        return 'no existe: %s' % binario
    viejas = ['/'.join(p) for p in FUENTES_DE[binario] if fuente_mas_nueva(*p) > os.path.getmtime(binario)]
    return ('%s es mas viejo que %s (un build fallido?)' % (os.path.basename(binario), ', '.join(viejas))
            if viejas else '')


def copia_exe(dest_dir, src=None, con_conversor=False, con_render=False):
    """Copia el servidor a dest_dir y devuelve la ruta de la copia: cada
    bateria corre el suyo, con su settings.ini, sus logs y su __delphi-temp.
    con_conversor: delphi_styles necesita DelphiStyleConvert.exe AL LADO del
    servidor; va el que acompane al exe bajo prueba (run_all lo pone junto a
    su copia limpia) o, si no lo trae, el compilado de src/StyleConvert.
    con_render: los dos renderizadores de delphi_designer preview, igual."""
    os.makedirs(dest_dir, exist_ok=True)
    origen = src or exe_origen()
    exe = os.path.join(dest_dir, 'DelphiLspMcp.exe')
    shutil.copy(origen, exe)
    # el de junto al exe solo con OTRO build (run_all, un mutante): junto al compilado, uno que
    # alguien dejo ahi tapaba al recien compilado (30-oct-2026; revisor de baterias de la 1.27)
    otro_build = os.path.normcase(os.path.abspath(origen)) != os.path.normcase(EXE_COMPILADO)
    for nombre in ((CONVERSOR,) if con_conversor else ()) + (RENDERIZADORES if con_render else ()):
        junto = os.path.join(os.path.dirname(os.path.abspath(origen)), nombre)
        shutil.copy(junto if otro_build and os.path.exists(junto) else AYUDANTES[nombre],
                    os.path.join(dest_dir, nombre))
    return exe


LANZADORES = ('McpRunJob', 'McpRunJob.exe')
NODOS = LANZADORES + ('McpDesktopNode', 'McpDesktopNode.exe')


def binario_del_nodo(nombre, origen=None):
    """La ruta de un binario de node\\ (NODOS) del build bajo prueba: el de junto al exe si es OTRO build y lo
    trae (como copia_exe con sus ayudantes), si no el que monta BuildGroup en node\\ del repo. Un rojo contra un
    build viejo con el lanzador de HOY no mide nada: W16 de la 1.35 cambio a la vez el servidor y el lanzador.
    origen: el exe bajo prueba (por defecto el de la bateria); run_all pasa su copia limpia."""
    origen = origen or exe_origen()
    junto = os.path.join(os.path.dirname(os.path.abspath(origen)), 'node', nombre)
    otro_build = os.path.normcase(os.path.abspath(origen)) != os.path.normcase(EXE_COMPILADO)
    return junto if otro_build and os.path.exists(junto) else os.path.join(REPO, 'node', nombre)


def nodo_junto(dest_dir, nodos=LANZADORES):
    """node\\ junto a la copia del servidor de una bateria (el servidor busca ahi los lanzadores de remote-run y
    los nodos de escritorio), con los binarios NODOS del build bajo prueba (binario_del_nodo). Por defecto SOLO
    los lanzadores: sin el nodo de escritorio, un gesto por un perfil se queda en DESK-021; con el, el stub lo
    arranca en el escritorio REAL de esta maquina. Medido el 18-dic-2026 con la primera version, que copiaba los
    cuatro: los "type" de test_remoterun, cuya proteccion era esa ausencia, teclearon en la ventana con el foco y
    enviaron mensajes. Quien necesita el nodo de escritorio lo pide (nodos=NODOS) y dice como no mueve nada.
    Devuelve la ruta del lanzador Win64, el gemelo que corre paclient_stub (MCP_STUB_RUNJOB_EXE). Lo copiaban a
    mano 25 baterias, siempre del repo (fila W25 del cierre de la 1.35)."""
    node = os.path.join(dest_dir, 'node')
    os.makedirs(node, exist_ok=True)
    for nombre in nodos:
        de, a = binario_del_nodo(nombre), os.path.join(node, nombre)
        # junto al MISMO exe bajo prueba, el binario ya es ese: copiarlo sobre si mismo es un error
        if os.path.normcase(os.path.abspath(de)) != os.path.normcase(os.path.abspath(a)):
            shutil.copy(de, a)
    return os.path.join(node, 'McpRunJob.exe')


# Los BINARIOS que viajan en el zip, por su ruta DENTRO del zip -> donde se compilan. UNA tabla para las filas de
# binarios del zip de release_check (CONTENT) y para las lineas BINARIO de run_all: la comparacion de
# --skip-regression recorria el exe y los AYUDANTES, 4 de los 8, y los cuatro de node\ entraban en el zip sin linea
# ninguna (D06 de la auditoria diferencial de la 1.36.0, GPT Astra 6.3, medido). El zip los escribia de su propia
# lista (revisor del paisaje de la 1.36.1). La ruta de uno de node\ en el zip, UNA vez: EN_NODE
EN_NODE = 'node/'
BINARIOS_DEL_ZIP = {'DelphiLspMcp.exe': EXE_COMPILADO}
BINARIOS_DEL_ZIP.update(AYUDANTES)
BINARIOS_DEL_ZIP.update({EN_NODE + n: os.path.join(REPO, 'node', n) for n in NODOS})


def binarios_de_la_pasada(exe):
    """[(ruta en el zip, fichero)] de los binarios que usan las baterias corridas con ESE exe: el exe, los ayudantes
    de su lado (run_all los copia junto a su copia limpia; copia_exe los toma de ahi) y los de node\\ como los
    resuelve binario_del_nodo. Solo los que existen: el que falta no tiene linea y release_check lo echa en falta."""
    junto = os.path.dirname(os.path.abspath(exe))
    rutas = {}
    for arc in BINARIOS_DEL_ZIP:
        if arc.startswith(EN_NODE):
            rutas[arc] = binario_del_nodo(arc[len(EN_NODE):], exe)
        else:
            rutas[arc] = exe if arc == 'DelphiLspMcp.exe' else os.path.join(junto, arc)
    return [(arc, rutas[arc]) for arc in BINARIOS_DEL_ZIP if os.path.exists(rutas[arc])]


# W26 de la 1.35 (medido el 18-dic-2026): el Deploy de msbuild despliega con su tarea PAClient, el paclient
# REAL del IDE, que no lee el APPDATA de la bateria (appdata_perfil): no encuentra el perfil falso y prueba
# localhost:64211; con un PAServer en esta maquina, desplegaria alli. test_deploy_adb lo hacia en 10 Deploys.
# Lo que pasa la puerta de un Deploy de bateria se para antes, en el compilador (no_compila), y el cable de
# las dos call (cable_del_deploy) lo dice en la bateria que llegue al paso de despliegue.
NO_COMPILA = 'NoCompilaEnLaBateria'
PASO_DE_DESPLIEGUE = 'CodeGear.Deployment.targets('
# el puerto al que va el paclient del IDE con un perfil que no encuentra (localhost; medido el 18-dic-2026)
PUERTO_DEL_PACLIENT_SIN_PERFIL = 64211
_PACLIENT_DEL_IDE_PERMITIDO = set()


def no_compila(dproj):
    """El proyecto ADPROJ, sin compilar: su .dpr, un programa con un identificador que no existe (NO_COMPILA,
    lo que dira el error). Para una bateria que pide un Deploy por un perfil y mide lo que el servidor hace
    ANTES de msbuild (la puerta, el manifiesto): msbuild se para en el compilador, antes de su paso de
    despliegue."""
    nombre = os.path.splitext(os.path.basename(dproj))[0]
    with open(os.path.join(os.path.dirname(dproj), nombre + '.dpr'), 'w', encoding='utf-8') as f:
        f.write('program %s;\n\n{$APPTYPE CONSOLE}\n\nbegin\n  %s;\nend.\n' % (nombre, NO_COMPILA))
    return NO_COMPILA


def carpeta_distingue(carpeta):
    """Lo que dice Windows de CARPETA: si distingue mayusculas (FileCaseSensitiveInfo, la clase 23, con un
    handle de acceso 0, como Lsp.Rutas.MayusculasDeCarpeta). False si no se deja abrir."""
    k = ctypes.WinDLL('kernel32', use_last_error=True)
    k.CreateFileW.restype = ctypes.c_void_p
    k.CreateFileW.argtypes = [ctypes.c_wchar_p, ctypes.c_uint32, ctypes.c_uint32, ctypes.c_void_p,
                              ctypes.c_uint32, ctypes.c_uint32, ctypes.c_void_p]
    k.GetFileInformationByHandleEx.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_void_p, ctypes.c_uint32]
    k.CloseHandle.argtypes = [ctypes.c_void_p]
    h = k.CreateFileW(carpeta, 0, 7, None, 3, 0x02000000, None)   # OPEN_EXISTING, BACKUP_SEMANTICS
    if h is None or h == ctypes.c_void_p(-1).value:
        return False
    try:
        flags = ctypes.c_uint32(0)
        return bool(k.GetFileInformationByHandleEx(h, 23, ctypes.byref(flags), 4)) and bool(flags.value & 1)
    finally:
        k.CloseHandle(h)


def distingue_mayusculas(carpeta, si=True):
    """Marca (o desmarca) CARPETA para que distinga mayusculas (NTFS por carpeta: fsutil file
    setCaseSensitiveInfo, sin administrador en una carpeta propia; sus hijas nacen igual) y devuelve si Windows
    dice ahora lo pedido, LEIDO de vuelta (carpeta_distingue): fsutil sale con 0 aunque no la marque, por
    ejemplo en una carpeta que ya tiene algo dentro (medido el 18-dic-2026: la primera bateria de W18 daba por
    marcada una que no lo estaba). Se marca VACIA."""
    subprocess.run(['fsutil', 'file', 'setCaseSensitiveInfo', carpeta, 'enable' if si else 'disable'],
                   capture_output=True)
    return carpeta_distingue(carpeta) == si


def paclient_del_ide_sin_destino(dproj, motivo):
    """Para la bateria que NECESITA lo que contesta el paclient REAL del IDE al fallar (W26 de la 1.35): con un
    perfil que no esta en la carpeta real va a localhost:PUERTO_DEL_PACLIENT_SIN_PERFIL. Antes de su Deploy se
    mide que ahi no escucha nadie (ni en IPv4 ni en IPv6), y solo entonces el cable deja pasar ESE proyecto, por
    su MOTIVO. Con algo escuchando, FAIL y False: la bateria no debe desplegar (no_compila)."""
    for familia, host in ((socket.AF_INET, '127.0.0.1'), (socket.AF_INET6, '::1')):
        s = socket.socket(familia, socket.SOCK_STREAM)
        s.settimeout(1)
        try:
            escucha = s.connect_ex((host, PUERTO_DEL_PACLIENT_SIN_PERFIL)) == 0
        except OSError:
            escucha = False
        finally:
            s.close()
        if escucha:
            check('W26 nada escucha en %s:%d, donde iria el paclient del IDE de %s (%s)'
                  % (host, PUERTO_DEL_PACLIENT_SIN_PERFIL, os.path.basename(dproj), motivo), False,
                  'un PAServer en esta maquina: la bateria no despliega alli')
            return False
    _PACLIENT_DEL_IDE_PERMITIDO.add(os.path.normcase(os.path.abspath(dproj)))
    return True


def cable_del_deploy(name, args, r):
    """El cable trampa de W26, en las dos call: un delphi_build con Deploy por un perfil a una plataforma de
    PAServer (no Android, que va por adb) cuyo paso de despliegue de msbuild CORRIO -su paclient fallo, o
    desplego- es un FAIL de la bateria que lo pidio, con su proyecto. Devuelve r tal cual."""
    a = args if isinstance(args, dict) else {}   # una bateria prueba tambien argumentos que no lo son
    if name == 'delphi_build' and 'deploy' in str(a.get('target', '')).lower() and \
            os.path.normcase(os.path.abspath(str(a.get('project', '')))) not in _PACLIENT_DEL_IDE_PERMITIDO and \
            not str(a.get('platform', '')).lower().startswith('android'):
        j = como_json(r) if isinstance(r, str) and r.lstrip().startswith('{') else {}
        # CON perfil: el paquete de la Store (BT_BuildType=AppStore) tambien pasa por la tarea PAClient del
        # IDE, con ProfileName vacio y en local (UWPMakeAppx, CodeGear.Deployment.targets): no va a ninguna
        # maquina (medido el 18-dic-2026 con test_evidente_1230)
        if j.get('profile') and (PASO_DE_DESPLIEGUE in (r or '') or j.get('success') is True):
            check('W26 un Deploy de bateria no llega al paclient del IDE (mc.no_compila): %s'
                  % os.path.basename(str(a.get('project', ''))), False, (r or '')[:300])
    return r


def trabajos_del_stub(log):
    """Cuantos trabajos se le han subido al paclient de mentira (los --put de un .job de su registro, MCP_STUB_LOG): lo
    que un gesto o un remote-run manda al destino."""
    try:
        with open(log, encoding='utf-8', errors='replace') as f:
            return sum(1 for l in f if '--put=' in l and '.job' in l)
    except OSError:
        return 0


def corrio_negada(args, r, trabajos):
    """El cable de los gestos: una llamada de delphi_desktop que el servidor NIEGA no manda nada al destino. "Y el nodo no
    corre" lo miraban unos cincuenta checks en la propia negativa, que nunca lo diria: un gesto hecho y despues negado
    pasaba (revisor de baterias de la 1.38). Lo que contesta el nodo ([NODE-...) ya corrio, y no cuenta; ni lo que no
    llego al destino (RUN-010): el servidor lo dejo pasar y lo pidio."""
    if trabajos > 0 and resultado(r) in ('DENIED', 'INVALID_PARAM') and '[NODE-' not in r and not es(r, 'SR_REMOTERUN_PUT_FMT'):
        check('una llamada de delphi_desktop que se niega no manda nada al destino: %s'
              % (args if isinstance(args, dict) else {}).get('command', ''), False, (trabajos, r[:300]))


# las llamadas de esta bateria que se quedaron sin respuesta o acabaron en un error interno del servidor
_ROTAS = []


def tras_la_llamada(name, args, r):
    """Lo que se mira de CADA respuesta de una tool, en las dos call: el cable del deploy, y las que no son ni un si
    ni una negativa (sin respuesta, INTERNAL). `not rechazado(r)`, `not es(r, X)` y `'x' not in r` las dan por buenas,
    y un servidor que revienta contaba como "aceptado" (revisores de baterias de la 1.38: 236 checks solo niegan). fin
    las dice. Devuelve r tal cual."""
    que = resultado(r) if isinstance(r, str) or r is None else ''
    if que in (NO_ANSWER, 'INTERNAL'):
        _ROTAS.append('%s %s: %s' % (name, que, ' '.join(str(r or '').split())[:120]))
    return cable_del_deploy(name, args, r)


# ---------------------------------------------------------------- arranque

def puerto_libre():
    s = socket.socket()
    s.bind(('127.0.0.1', 0))
    p = s.getsockname()[1]
    s.close()
    return p


def servidor_http_de_mentira(puerto, manejador):
    """Un ThreadingHTTPServer en 127.0.0.1:<puerto> para una API de mentira de una bateria, en su
    hilo: el cliente HTTP del servidor cierra la conexion keep-alive con un reset al acabar (y al
    pararlo), y eso es ruido, no un fallo: lo demas se imprime como siempre. Estaba en
    test_api_sesion_130 y lo necesito test_api_login_por_api_135 (a la segunda, aqui). Se para con
    .shutdown(). Quedan siete baterias con su ThreadingHTTPServer propio (api_129, capacidades_125,
    cierre_127, git_config_cerrado, git_lfs_118, git_lfs_sistema_118, git_programas): sirven otra
    cosa (TLS, git, un eco) y pasan a este cuando se toquen, no antes (revisor del paisaje de la
    ronda de la 1.35)."""
    import http.server

    class _Callado(http.server.ThreadingHTTPServer):
        daemon_threads = True

        def handle_error(self, request, client_address):
            if not isinstance(sys.exc_info()[1], ConnectionResetError):
                super().handle_error(request, client_address)

    srv = _Callado(('127.0.0.1', puerto), manejador)
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    return srv


def repo_por_http(repo, carpeta):
    """Un repositorio de git servido en 127.0.0.1, para clonarlo sin salir a Internet: su copia sin arbol de trabajo,
    en <carpeta>\\rem.git. Devuelve (el servidor, que se para con .shutdown(), y la URL que se clona); el servidor bajo
    prueba lleva ese host en sus GitRemotes."""
    import functools
    import http.server
    bare = os.path.join(carpeta, 'rem.git')
    for orden in (['git', 'clone', '-q', '--bare', repo, bare], ['git', '-C', bare, 'update-server-info']):
        subprocess.run(orden, check=True, capture_output=True, stdin=subprocess.DEVNULL)

    class _Ficheros(http.server.SimpleHTTPRequestHandler):
        def log_message(self, *a):
            pass
    srv = servidor_http_de_mentira(0, functools.partial(_Ficheros, directory=carpeta))
    return srv, 'http://127.0.0.1:%d/rem.git' % srv.server_port


def letras_libres(cuantas):
    """Letras que no son una unidad de esta sesion ni un mapeo persistente de
    la cuenta: para el servidor, letras que no existen y que no puede conectar.
    Una copia: estaba igual en test_letras_red y test_raiz_unidad, y la tercera
    bateria que la necesitaba (test_paredes_1131) la trajo aqui."""
    mapa = ctypes.windll.kernel32.GetLogicalDrives()
    libres = []
    for i, letra in reversed(list(enumerate(string.ascii_uppercase))):
        if i < 2 or mapa & (1 << i):
            continue
        try:
            winreg.CloseKey(winreg.OpenKey(winreg.HKEY_CURRENT_USER, 'Network\\' + letra))
            continue
        except OSError:
            pass
        libres.append(letra)
        if len(libres) == cuantas:
            break
    return libres


def unidades_fijas():
    """La otra cara de letras_libres: las letras ('C', 'D'...) de las unidades de
    disco FIJAS que existen en esta sesion, como las dice Windows (GetLogicalDrives
    y GetDriveTypeW = DRIVE_FIXED). Una bateria que necesita OTRA unidad que de
    verdad exista la toma de aqui, no da por hecho C: o D:."""
    mapa = ctypes.windll.kernel32.GetLogicalDrives()
    return [letra for i, letra in enumerate(string.ascii_uppercase)
            if mapa & (1 << i) and ctypes.windll.kernel32.GetDriveTypeW(letra + ':\\') == 3]


def carpeta_dada(variable):
    """La carpeta que se da a las baterias en esa variable, creada si falta (borrarla entera entre dos pasadas no
    apaga lo que se mide en ella); '' sin variable, o si no se puede crear."""
    dada = os.environ.get(variable, '').strip().rstrip('\\')
    try:
        if dada:
            os.makedirs(dada, exist_ok=True)
    except OSError:
        return ''
    return dada


def en_otro_disco(nombre):
    """<casa>\\<nombre>-<pid>, sin crear, en un disco FIJO que no es el del temporal; '' si no lo hay. La casa es la
    que diga DELPHI_MCP_TEST_DISKDIR o, sin ella, delphi-mcp-tests en ese disco, que se quita al salir si queda
    vacia. UN sitio: cuatro baterias dejaban la suya donde queria cada una (la raiz del disco, el sandbox, el repo),
    y luego nadie sabia de quien era (David, 29-dic-2026). La quita quien la crea, con borra(..., fuera=...)."""
    la_del_temporal = os.path.splitdrive(larga(tempfile.gettempdir()))[0].upper()
    casa = carpeta_dada('DELPHI_MCP_TEST_DISKDIR')
    if not casa:
        otra = next((l + ':' for l in unidades_fijas() if l + ':' != la_del_temporal), '')
        if not otra:
            return ''
        casa = otra + '\\' + os.path.basename(RAIZ)

        def quita_vacia():
            with contextlib.suppress(OSError):
                os.rmdir(casa)
        atexit.register(quita_vacia)
    letra = os.path.splitdrive(casa)[0].upper()
    if letra == la_del_temporal or letra[:1] not in unidades_fijas():
        raise RuntimeError('DELPHI_MCP_TEST_DISKDIR (%s) no esta en otro disco fijo que el del temporal' % casa)
    return os.path.join(casa, '%s-%d' % (nombre, os.getpid()))


def espera_puerto(puerto, proc=None, segundos=30):
    """True en cuanto 127.0.0.1:puerto acepta conexiones; False si se agota
    el plazo o si proc (el servidor) muere antes. Sustituye al sleep fijo."""
    fin = time.time() + segundos
    while time.time() < fin:
        if proc is not None and proc.poll() is not None:
            return False
        try:
            with socket.create_connection(('127.0.0.1', puerto), timeout=0.5):
                return True
        except OSError:
            time.sleep(0.1)
    return False


def host_testnet_nuevo():
    """Una IP de documentacion (TEST-NET, nadie contesta) que ninguna bateria ha usado en
    las ultimas 24 h. Windows RECUERDA un host de SMB que fallo y el siguiente acceso falla
    al momento, sin red: con el mismo host cada vez, "no toco la red" pasaba tambien
    tocandola. Las reservas se reciclan al dia (la memoria de Windows es de minutos): sin
    reciclar, a cinco por pasada se agotaban (revisor de version de la 1.18.0). Vivia en
    test_render_unc_118 y test_resultados la necesito (E84, E132)."""
    carpeta = os.path.join(tempfile.gettempdir(), 'delphi-mcp-testnet-reservado')
    os.makedirs(carpeta, exist_ok=True)
    limite = time.time() - 24 * 3600
    for f in os.listdir(carpeta):
        p = os.path.join(carpeta, f)
        try:
            if os.path.getmtime(p) < limite:
                os.remove(p)
        except OSError:
            pass
    for red in ('198.51.100.', '203.0.113.', '192.0.2.'):
        for n in range(1, 255):
            ip = red + str(n)
            if ip in ('198.51.100.7', '203.0.113.211'):
                continue
            try:
                fd = os.open(os.path.join(carpeta, ip), os.O_CREAT | os.O_EXCL | os.O_WRONLY)
            except FileExistsError:
                continue
            os.close(fd)
            return ip
    raise RuntimeError('TEST-NET agotado: no se reutiliza un host cacheado')


def conexiones_a(host):
    """Las conexiones TCP hacia HOST que Windows tiene ahora en su tabla (netstat -n):
    sus lineas. Las de CUALQUIER proceso: las de SMB son del redirector del sistema, no del
    servidor. RuntimeError si netstat no contesta."""
    p = subprocess.run(['netstat', '-n', '-p', 'TCP'], capture_output=True, text=True, timeout=60)
    if p.returncode != 0:
        raise RuntimeError('netstat rc=%d: %s' % (p.returncode, ' '.join(p.stderr.split())[:200]))
    return [' '.join(l.split()) for l in p.stdout.splitlines() if (' %s:' % host) in l]


def red_durante(host, fn):
    """(lo que devuelve fn(), [las conexiones hacia HOST vistas MIENTRAS fn corria y justo
    despues]). "No toca la red" se mide por lo que pasa en la tabla TCP y no por lo que
    tarda: un acceso de SMB a un host que no contesta deja su SYN_SENT a :445 los 21 s que
    espera (medido el 4-nov-2026), y un plazo de 2-5 s fallaba con la maquina cargada. Con
    un host de host_testnet_nuevo: uno recordado falla sin SYN."""
    vistas, fallos, fin = [], [], threading.Event()

    def mira():
        while True:
            ultima = fin.is_set()   # la ultima mirada empieza DESPUES de acabar fn
            try:
                vistas.extend(conexiones_a(host))
            except Exception as e:
                fallos.append(e)
                return
            if ultima:
                return

    hilo = threading.Thread(target=mira, daemon=True)
    hilo.start()
    try:
        r = fn()
    finally:
        fin.set()
        hilo.join(120)
    if fallos:
        raise RuntimeError('no se pudo mirar la tabla TCP: %s' % fallos[0])
    return r, sorted(set(vistas))


class ServidorHttp(subprocess.Popen):
    """Un servidor HTTP de bateria se PARA, no se mata. El exe lleva VCL
    (la bandeja y el servicio) y registra atomos globales al arrancar que
    solo borra su finalizacion: matado con TerminateProcess los deja en la
    tabla de la sesion (16384 para todos los procesos) para siempre. Medido
    el 18-oct-2026: 3.894 servidores de bateria matados con proc.kill() (81
    sitios en tests/) la llenaron, y con la tabla llena Windows no arranca
    NINGUN proceso (0xC0000142): 195 baterias rojas y la maquina de David
    caida. kill() y terminate() aqui son CTRL_BREAK, que el servidor atiende
    (DelphiLspMcp.dpr ConsoleCtrl -> ShutdownEvent: para el HTTP y finaliza);
    el kill de verdad, solo si no sale en 15 s. Los 81 sitios no cambian:
    siguen llamando a proc.kill(), que ahora para. Un servidor lanzado SIN
    consola (CREATE_NO_WINDOW, DETACHED_PROCESS: lanza_http lo apunta en
    sin_consola) no recibe el CTRL_BREAK: se mata y se recoge sin esperar
    (medido el 19-oct-2026 con test_handles_heredados)."""
    PLAZO_PARADA = 15
    sin_consola = False

    def kill(self):
        if self.poll() is None and not self.sin_consola:
            try:
                self.send_signal(signal.CTRL_BREAK_EVENT)
                self.wait(self.PLAZO_PARADA)
                return
            except (OSError, ValueError, subprocess.TimeoutExpired):
                pass
        mata_y_recoge(self)

    terminate = kill


def lanza_http(exe, puerto=None, env=None, args=(), segundos=30, espera=True, **popen):
    """Arranca exe --http [puerto] y ESPERA a que escuche. Sin puerto, el que
    diga su settings.ini: entonces hay que pasar el que se espera en
    'espera_en'. Devuelve el proceso (ServidorHttp: su kill() lo PARA); si no
    llega a escuchar, lo mata y lanza RuntimeError con el motivo (la bateria
    lo ve, no un sleep mudo). espera=False: lo devuelve en cuanto existe, para
    la bateria que lo apunta ANTES de esperar (y espera ella, con
    espera_puerto): el lanzamiento y la parada son los de aqui igual."""
    espera_en = popen.pop('espera_en', puerto)
    cmd = [exe, '--http'] + ([str(puerto)] if puerto is not None else []) + list(args)
    popen.setdefault('stdout', subprocess.DEVNULL)
    popen.setdefault('stderr', subprocess.DEVNULL)
    # su propio grupo de procesos: CTRL_BREAK le llega a el y no a la bateria
    popen['creationflags'] = popen.get('creationflags', 0) | subprocess.CREATE_NEW_PROCESS_GROUP
    proc = ServidorHttp(cmd, env=env, **popen)
    proc.sin_consola = bool(popen['creationflags'] & (subprocess.CREATE_NO_WINDOW | subprocess.DETACHED_PROCESS))
    if not espera:
        return proc
    if not espera_puerto(espera_en, proc, segundos):
        murio = proc.poll()
        try:
            proc.kill()
        except Exception:
            pass
        raise RuntimeError('el servidor no escucha en %s tras %d s (%s)' % (
            espera_en, segundos, 'murio con %s' % murio if murio is not None else 'sigue sin abrir'))
    return proc


# ---------------------------------------------------------------- contador

P = F = 0


def imprime(linea):
    """Una linea a la consola, tambien si no cabe en su pagina: un detalle con
    un caracter de fuera (un 日本 con la salida redirigida en CP1252, una o con
    tilde en una 1251) reventaba la bateria justo en la linea que tenia que
    contar, y lo de despues no se veia (E148 contra la novena)."""
    try:
        print(linea)
    except UnicodeEncodeError:
        print(linea.encode('ascii', 'backslashreplace').decode('ascii'))


# un detalle de 300 caracteres perdia lo que hacia falta: un rename dice lo que lo niega al FINAL de su respuesta
TOPE_DEL_DETALLE = 6000


def check(name, ok, detail=''):
    """PASS/FAIL con el formato que cuenta run_all (una linea por check)."""
    global P, F
    if ok:
        P += 1
        imprime('  PASS %s' % name)
    else:
        F += 1
        # en UNA linea: un detalle con saltos partiria el FAIL, y una linea suya
        # que empezara por PASS/FAIL le cambiaria la cuenta a run_all
        imprime('  FAIL %s | %s' % (name, ' '.join(str(detail).splitlines())[:TOPE_DEL_DETALLE]))
    return ok


# ------------------------------------------------------------------- adb
# Una llamada a delphi_adb arranca el servidor de adb (su daemon) y adb lo
# deja vivo al acabar. A un usuario le conviene; una bateria no deja
# procesos en la maquina (26-sep-2026: un adb.exe vivo desde el dia
# anterior, con el padre ya muerto). Y el de la maquina no se toca: las
# baterias tienen el SUYO, en un puerto libre que heredan sus servidores, y
# que no se conecta solo a los aparatos emparejados. Con el de todos (5037),
# uno que encendiera otro - el IDE, un agente, David con la tablet - mientras
# corria una bateria se tomaba por suyo y se paraba: la tablet se caia y
# volvia cada diez segundos (27-dic-2026). run_all importa esto y lo pasa a
# todas: uno para la pasada. Se habla con el propio protocolo de adb
# (host:kill): ni se busca el adb.exe ni se matan procesos por nombre.
if not os.environ.get('ANDROID_ADB_SERVER_PORT'):
    os.environ['ANDROID_ADB_SERVER_PORT'] = str(puerto_libre())
    os.environ['ADB_MDNS_AUTO_CONNECT'] = '0'
ADB_PUERTO = int(os.environ['ANDROID_ADB_SERVER_PORT'])
SUITE = 'MCP_BATERIAS_SUITE'  # lo pone run_all: la suite limpia al final
# V52 (25-oct-2026): una bateria NUNCA despliega lo suyo (el nodo, un proyecto) en un destino REAL -el Zorin
# de David, un PAServer de verdad- salvo que quien la corre lo pida con esta variable a '1'. Dos veces una
# bateria con un perfil real empujo SU nodo al Zorin, y produccion, que mira el sello una vez por sesion,
# siguio con el nodo ajeno sin saberlo
DESTINO_REAL = 'MCP_BATERIAS_DESTINO_REAL'


def destino_real_pedido():
    """True si quien corre la bateria pide medir contra un destino real (DESTINO_REAL=1)."""
    return os.environ.get(DESTINO_REAL, '') == '1'


def adb_vivo(puerto=None):
    """True si hay un servidor de adb escuchando en ese puerto; sin el, en el de las baterias."""
    try:
        with socket.create_connection(('127.0.0.1', puerto or ADB_PUERTO), timeout=0.5):
            return True
    except OSError:
        return False


def adb_para(puerto=None):
    """Para el servidor de adb (host:kill) y espera a que suelte el puerto; sin puerto, el de las baterias."""
    try:
        with socket.create_connection(('127.0.0.1', puerto or ADB_PUERTO), timeout=2) as s:
            s.sendall(b'0009host:kill')
            s.recv(4)
    except OSError:
        pass
    for _ in range(20):
        if not adb_vivo(puerto):
            return True
        time.sleep(0.25)
    return False


ADB_ANTES = adb_vivo()  # al importar = al empezar la bateria


def _para_adb_propio():
    """Suelta (fuera de run_all), el adb que arranco ESTA bateria se para al
    salir, pase por fin o reviente antes: una que lanzaba una excepcion antes
    de fin dejaba vivo su adb (revision del 26-sep-2026). Dentro de run_all
    lo para la suite, una vez al final."""
    if not ADB_ANTES and not os.environ.get(SUITE) and adb_vivo():
        adb_para()


atexit.register(_para_adb_propio)


# La marca de una bateria que en ESTA maquina no tiene nada que medir (sin
# el servicio instalado, sin el SDK) y lo dice: fin(sin_checks=) la escribe
# y run_all la lee. Sin ella, 0 checks es ROJO (26-sep-2026: una bateria
# que no media nada salia verde, con rc 0).
SIN_CHECKS = 'SIN CHECKS:'
# El encabezado con que run_all lista las verdes que midieron mucho menos que en la suite entera anterior, y que
# release_check busca en su salida para no dar por buena una regresion asi (L7 de la revision 3 de la 1.35): UNO
MIDIERON_MENOS = '--- VERDES QUE MIDIERON MUCHO MENOS'
# ...y el de las de la suite entera ANTERIOR que esta no corrio (borrada, renombrada, un descubrimiento que fallo):
# la base se rehacia con las presentes y se olvidaban sin aviso, aunque el borrado tuviera su commit (F18 de la
# auditoria externa de la 1.35, GPT Astra 6.3). run_all la escribe y conserva su linea en la base; release_check no
# publica con ella. Una baja legitima se acepta quitando su linea de .tiempos_run_all.json, como una bajada
NO_CORRIERON = '--- BATERIAS DE LA SUITE ANTERIOR QUE NO CORRIERON'
# ...y que no hay con que comparar: las dos de arriba callaban igual que con todo bien (revisor de la 1.38)
SIN_SUITE_ANTERIOR = '--- SIN LA SUITE ENTERA ANTERIOR CON QUE COMPARAR'
# Los BYTES que probo una regresion (A16 de la auditoria externa de la 1.35): el vinculo entre el log y el zip era
# la fecha del exe. run_all escribe una linea por binario que copia y release_check --skip-regression la compara
# con lo que empaqueta. EL formato, con su escritor y su lector
_BINARIO = re.compile(r'^BINARIO (\S+) sha256=([0-9a-f]{64})$', re.M)


def linea_de_binario(nombre, ruta):
    """La linea de un binario que prueba la regresion: su nombre y el sha256 de sus bytes."""
    with open(ruta, 'rb') as f:
        return 'BINARIO %s sha256=%s' % (nombre, hashlib.sha256(f.read()).hexdigest())


def binarios_del_log(texto):
    """{nombre: sha256} de las lineas de linea_de_binario en una salida de run_all."""
    return dict(_BINARIO.findall(texto or ''))


def es_ejecutable(datos):
    """Lo dice su cabecera, no su extension: MZ (Windows) o ELF (los de Linux de node\\ no tienen ninguna)."""
    return datos[:2] == b'MZ' or datos[:4] == b'\x7fELF'


def binarios_sin_probar(miembros, salida):
    """Lo de un zip ({ruta en el zip: bytes}) que la regresion de 'salida' (su log) no probo: cada binario de
    BINARIOS_DEL_ZIP que falta o cuyos bytes no son los de su linea BINARIO, y cada ejecutable que no esta en la
    tabla (uno nuevo viajaria sin linea). Vacio: el zip lleva los bytes probados (D06 de la 1.36.0)."""
    probados = binarios_del_log(salida)
    malos = [arc for arc in BINARIOS_DEL_ZIP
             if arc not in miembros or probados.get(arc) != hashlib.sha256(miembros[arc]).hexdigest()]
    return malos + sorted(n for n, d in miembros.items() if n not in BINARIOS_DEL_ZIP and es_ejecutable(d))


# Un enlace RELATIVO de un .md: [texto](destino), sin esquema (http:, mailto:) ni solo ancla. Gramatica propia, y no
# hay juez a mano (el parser de Markdown de GitHub): solo enlaces en linea, fuera de los bloques de codigo con valla.
# Sus limites, declarados (revisor del paisaje de la 1.36.1): un enlace con titulo [a](x "t") o entre <x> no se
# comprueba, el codigo SANGRADO no se excluye y una valla se cierra con cualquiera de las dos (``` o ~~~); lo
# que no reconoce lo deja pasar, lo que reconoce de mas lo niega
_ENLACE_MD = re.compile(r'\]\(([^)\s]+)\)')
_VALLA_MD = re.compile(r'^\s*(```|~~~)')


def enlaces_que_no_llegan(miembros):
    """['<md>:<linea> -> <destino>'] de los enlaces relativos de los .md de un zip ({ruta: bytes}) que no llevan a
    un miembro ni a una carpeta del zip: el README mandaba a seis ficheros que solo estan en el repositorio (D12 de
    la auditoria diferencial de la 1.36.0, medido abriendo el zip). Lo de dentro de un bloque de codigo es texto."""
    nombres = set(miembros)
    carpetas = set()
    for n in nombres:
        while '/' in n:
            n = n.rsplit('/', 1)[0]
            carpetas.add(n)
    rotos = []
    for n in sorted(nombres):
        if not n.lower().endswith('.md'):
            continue
        en_codigo = False
        for i, linea in enumerate(miembros[n].decode('utf-8', 'replace').splitlines(), 1):
            if _VALLA_MD.match(linea):
                en_codigo = not en_codigo
                continue
            if en_codigo:
                continue
            for m in _ENLACE_MD.finditer(linea):
                destino = m.group(1).split('#')[0]
                if not destino or re.match(r'^[a-z][a-z0-9+.-]*:', destino, re.I):
                    continue
                t = posixpath.normpath(posixpath.join(posixpath.dirname(n), destino)).rstrip('/')
                if t not in nombres and t not in carpetas:
                    rotos.append('%s:%d -> %s' % (n, i, m.group(1)))
    return rotos


# ...y LAS BATERIAS que corrio (F18 de la 1.35 / D07 de la auditoria diferencial de la 1.36.0): run_all imprimia su
# inventario y release_check --skip-regression no lo miraba; con una bateria cambiada por otra (mismo numero) o
# editada despues de la pasada, reutilizaba el log igual (medido). Los nombres y los BYTES de cada .py de tests\
# (las baterias y el codigo comun: mcp_cliente, los stubs, run_all). EL formato, con su escritor y su lector
_INVENTARIO = re.compile(r'^INVENTARIO (\d+) baterias sha256=([0-9a-f]{64}) fuentes=([0-9a-f]{64})$', re.M)


def carpeta_de_la_suite():
    """Donde viven las baterias de Python y su codigo comun."""
    return os.path.join(REPO, 'tests', 'python')


def baterias_de_la_suite():
    """Las baterias de una suite entera, en el orden en que las corre run_all."""
    return sorted(glob.glob(os.path.join(carpeta_de_la_suite(), 'test_*.py')))


def fuentes_de_la_suite():
    """[(ruta relativa a tests/python con '/', ruta)] de cada .py de ella y de SUS CARPETAS (el banco de renombrados es de la
    1.38: con solo el primer nivel, cambiar uno de sus casos dejaba el inventario igual; N01 de la auditoria de la
    1.38.0), sin la papelera ni los temporales."""
    base = carpeta_de_la_suite()
    todas = []
    for d, ds, fs in os.walk(base):
        ds[:] = [x for x in ds if x not in (PAPELERA, TEMPORALES, '__pycache__')]
        todas += [(os.path.relpath(os.path.join(d, f), base).replace(os.sep, '/'), os.path.join(d, f)) for f in fs if f.endswith('.py')]
    return sorted(todas)


def linea_de_inventario(baterias):
    """La linea INVENTARIO de una pasada: cuantas, el sha256 de sus nombres (el de siempre) y el de los BYTES de cada
    .py de tests\\ con su nombre (una bateria editada con el mismo nombre, el codigo comun o un caso del banco,
    cambian este)."""
    nombres = hashlib.sha256('\n'.join(os.path.basename(b) for b in baterias).encode()).hexdigest()
    h = hashlib.sha256()
    for nombre, f in fuentes_de_la_suite():
        with open(f, 'rb') as fh:
            datos = fh.read()
        h.update(nombre.encode() + b'\0' + hashlib.sha256(datos).digest())
    return 'INVENTARIO %d baterias sha256=%s fuentes=%s' % (len(baterias), nombres, h.hexdigest())


def inventario_del_log(texto):
    """La ULTIMA linea INVENTARIO de una salida de run_all, como la escribe linea_de_inventario ('' si no hay)."""
    m = list(_INVENTARIO.finditer(texto or ''))
    return m[-1].group(0) if m else ''


def inventario_sin_reutilizar(salida):
    """'' si la pasada de 'salida' (un log de run_all) corrio LAS baterias de hoy, con sus bytes y los del codigo
    comun; si no, por que. Lo pregunta release_check --skip-regression antes de reutilizar un log (D07)."""
    log, hoy = inventario_del_log(salida), linea_de_inventario(baterias_de_la_suite())
    return '' if log == hoy else 'last full run: %s / today: %s' % (log or 'no INVENTARIO line', hoy)


def sin_checks_de(salida):
    """EL lector de la marca que escribe fin(sin_checks=...): una LINEA que
    empieza por SIN_CHECKS. Se buscaba en cualquier parte de la salida, y una
    respuesta de tool que la citase habria dado por buena una bateria vacia."""
    return any(l.startswith(SIN_CHECKS) for l in salida.splitlines())


def fin(titulo, sin_checks=None):
    """El recuento de la bateria y su codigo de salida: 1 si fallo algo, y
    tambien si no midio NADA - salvo que diga por que en sin_checks.
    Suelta, para el adb que ella arranco; dentro de run_all eso lo hace la
    suite, una vez al final, para no parar el que otra esta usando."""
    global F
    # llamada desde un finally con una excepcion en curso, el sys.exit de abajo la
    # SUSTITUIA: salia rc 0 sin traza y con los checks que faltaban sin hacer (seis
    # baterias, medido por el revisor de baterias de la 1.27). La excepcion es un FAIL
    en_curso = sys.exc_info()
    if en_curso[0] is not None and not issubclass(en_curso[0], SystemExit):
        F += 1
        imprime('  FAIL %s: excepcion a mitad de la bateria | %s: %s' % (titulo, en_curso[0].__name__,
                                                                     ' '.join(str(en_curso[1]).splitlines())[:300]))
        traceback.print_exception(*en_curso)
    recoge_huellas()
    if _ROTAS:
        imprime('NOTA %d llamada(s) sin respuesta o con un error interno: %s' % (len(_ROTAS), ' || '.join(_ROTAS[:3])))
    # el motivo de un salto se dice SIEMPRE que se da: con checks ya contados (un autocontrol antes de saber si hay
    # algo que medir) se callaba, y la bateria que salto lo que venia a medir salia verde sin decirlo (E02 de la
    # auditoria diferencial de la 1.36.1: test_clase_homonima_136 sin TeeGrid)
    if sin_checks:
        print('%s %s' % (SIN_CHECKS, sin_checks))
    elif P == 0 and F == 0:
        F += 1
        print('  FAIL %s: 0 checks - una bateria que no mide nada no sale '
              'verde (si aqui no hay nada que medir, fin(sin_checks=motivo))' % titulo)
    print()
    print('== %s: %d PASS / %d FAIL ==' % (titulo, P, F))
    sys.exit(1 if F else 0)


# ------------------------------------------------------------ la pagina ANSI
# LA pagina ANSI de esta maquina, preguntada a Windows: en la que el servidor
# lee y escribe un fuente sin BOM (Lsp.Codificacion.PaginaAnsi). Tres
# baterias la preguntaban cada una por su cuenta.
ANSI = ctypes.windll.kernel32.GetACP()


def en_la_1252(que):
    """True si esta maquina lee en la 1252. Si no, dice que QUE no se mide
    (SKIP, que run_all lista): sus bytes o lo que espera son de la 1252 y en
    otra pagina daria un rojo falso (r5-L4). Las otras paginas las miden los
    DUnitX (UsaPaginaAnsi). Medido el 24-oct-2026 con una copia del exe en la
    1251 (activeCodePage en su manifiesto): 44 checks de 13 baterias."""
    if ANSI == 1252:
        return True
    imprime('SKIP %s: sus bytes o lo que espera son de la pagina 1252, y esta maquina lee en la %d'
            % (que, ANSI))
    return False


def check_1252(name, ok, detail=''):
    """check() de lo que solo vale en la 1252 (en_la_1252)."""
    return check(name, ok, detail) if en_la_1252(name) else True


def bateria_de_la_1252(titulo):
    """Al empezar una bateria cuyos fixtures y lo que espera son de la 1252 de
    punta a punta (partirla check a check dejaba verdes vacios: un ancla que
    no casa da otra negativa, y "sin el consejo" pasaba igual): en otra pagina
    lo dice y sale sin checks."""
    if not en_la_1252(titulo):
        fin(titulo, sin_checks='sus fixtures y lo que espera son de la pagina 1252')


# ---------------------------------------------------------------- respuestas

# Lo que texto() pone cuando NO hay respuesta: lo escribe texto() y lo lee
# resultado(), que lo cuenta como fallo (antes lo daba por exito: un check
# "no fallo" pasaba con el servidor caido; revision 27-sep-2026)
SIN_TIMEOUT = '(timeout)'
SIN_RPC = 'MCPERROR '
SIN_CONTENIDO = '(no content)'
NO_ANSWER = 'NO_ANSWER'


def imagenes(msg):
    """Las imagenes de una respuesta entera (la de call_msg): los bytes de cada bloque type=image de su content, que
    es lo que ve el agente. texto() da solo el primero de texto (revisor de baterias de la 1.38)."""
    return [base64.b64decode(b.get('data') or '') for b in ((msg or {}).get('result') or {}).get('content') or []
            if b.get('type') == 'image' and b.get('mimeType', '').startswith('image/')]


def texto(msg, respaldo_json=False):
    """El texto de una respuesta de tools/call: content[0].text; 'MCPERROR
    <error>' si el JSON-RPC trae error; '(timeout)' si no llego. Sin texto:
    '(no content)', o el mensaje entero en JSON (recortado) con respaldo_json,
    que es lo que varias baterias ensenaban en el detalle de un FAIL."""
    if msg is None:
        return SIN_TIMEOUT
    if 'error' in msg:
        return SIN_RPC + json.dumps(msg['error'])[:300]
    c = (msg.get('result') or {}).get('content') or []
    if c and 'text' in c[0]:
        # el cable de las capturas: una respuesta que dice que su imagen viaja (inlineScale) la lleva. Ninguna
        # bateria miraba el bloque, solo lo que la respuesta dice de el: es el fallo del 20-sep, "ok" sin el contenido
        if '"inlineScale"' in c[0]['text'] and not imagenes(msg):
            check('una respuesta que dice que la imagen viaja en ella la lleva', False, c[0]['text'])
        return c[0]['text']
    # con respaldo_json el detalle va DETRAS de la marca: sin_respuesta la
    # sigue reconociendo (era una cuarta forma que nadie leia)
    return SIN_CONTENIDO + ' ' + json.dumps(msg)[:400] if respaldo_json else SIN_CONTENIDO


def sin_respuesta(t):
    """True si t es lo que texto() pone cuando no hubo respuesta."""
    t = t or ''
    return t == SIN_TIMEOUT or t.startswith(SIN_CONTENIDO) or t.startswith(SIN_RPC)


# delphi_adb y delphi_desktop se anuncian solo donde se declara A DONDE ir (B10 de la 1.28): una bateria
# que mide la superficie ENTERA los declara, con nombres que no existen en ninguna parte (nunca se llega a
# ellos). En el entorno del modo local, y en la seccion [Workspace.*] de un settings.ini (lineas del ini)
# (y delphi_db y delphi_api, desde la 1.29, solo donde se nombra un proyecto: DbAllowedProjects,
# ApiAllowedProjects)
def superficie_entera(base, entorno):
    """ENTORNO mas lo que hace que el servidor anuncie TODAS sus tools: los destinos (delphi_adb, delphi_desktop) y un
    vault que se escribe (las vault_*), en una carpeta de BASE. Cada bateria que mide "la superficie entera" la
    componia a mano y sin el vault (revisor de baterias de la 1.38)."""
    v = os.path.join(base, 'vault-entera')
    os.makedirs(v, exist_ok=True)
    with open(os.path.join(v, 'MEMORY.md'), 'w', encoding='utf-8') as f:
        f.write('# Indice\n')
    return dict(entorno, DELPHI_MCP_VAULT_PATH=v, DELPHI_MCP_VAULT_READONLY='0', **DESTINOS_DECLARADOS)


DESTINOS_DECLARADOS = {'DELPHI_MCP_ADB_DEVICES': 'baterias-sin-dispositivo',
                       'DELPHI_MCP_DESKTOP_VIEW_HOSTS': 'baterias-sin-host',
                       'DELPHI_MCP_DB_PROJECTS': 'baterias-sin-proyecto',
                       'DELPHI_MCP_API_PROJECTS': 'baterias-sin-proyecto'}
DESTINOS_DECLARADOS_INI = ('AdbAllowedDevices=baterias-sin-dispositivo\nDesktopViewHosts=baterias-sin-host\n'
                           'DbAllowedProjects=baterias-sin-proyecto\nApiAllowedProjects=baterias-sin-proyecto\n')


def entorno(extra=None):
    """El entorno de un servidor de prueba: el de esta maquina SIN las
    DELPHI_MCP_* de quien lanza la bateria -una jaula, un token o una lista
    heredados cambiaban lo que se mide sin que la bateria lo supiera-, mas lo
    que la bateria ponga en extra."""
    env = {k: v for k, v in os.environ.items() if not k.upper().startswith('DELPHI_MCP_')}
    # ...ni lo que el arnes de Claude pone y el servicio NO tiene (medido el
    # 13-oct-2026, ni de usuario ni de maquina): NoDefaultCurrentDirectoryInExePath
    # le quita a cmd la busqueda en su carpeta actual, y con ella heredada la
    # sonda del msbuild.bat plantado (2an de la 1.18.2) salio NEGATIVA contra
    # una produccion que si lo ejecutaba
    env = {k: v for k, v in env.items() if k.upper() != 'NODEFAULTCURRENTDIRECTORYINEXEPATH'}
    # La cache del servidor (ServerCacheDir: tablas del disenador, configs del
    # LSP, el estilo de Windows) es la de las BATERIAS, no la de produccion:
    # con la del usuario, un servidor de prueba (otra huella, otra generacion)
    # PURGABA las tablas del servicio, que tenia que regenerarlas (medido el
    # 4-oct-2026: sus g4 desaparecieron tras una pasada y volvieron a las
    # 11:07), y una bateria pasaba apoyada en las tablas que dejo otra. Bajo
    # RAIZ: run_all la vacia al empezar, y la primera que la necesita la espera
    # (espera_info). Una bateria que mide la cache la pone suya en extra.
    env['LOCALAPPDATA'] = CACHE_BATERIAS
    os.makedirs(env['LOCALAPPDATA'], exist_ok=True)
    env.update(extra or {})
    return env


def host_de_perfil(nombre):
    """El host de un perfil REAL del IDE, leido de su .profile (solo esa clave:
    el fichero lleva la contrasena del PAServer). Una direccion de la red no se
    escribe en una bateria: el repo es publico."""
    p = os.path.join(os.environ['APPDATA'], 'Embarcadero', 'BDS', version_activa(), nombre + '.profile')
    with open(p, encoding='utf-8-sig') as f:
        m = re.search(r'<Profile_host>([^<]+)</Profile_host>', f.read())
    return m.group(1) if m else ''


def appdata_perfil(base, nombre='x', host='127.0.0.1', platform='Win64', por_defecto=False):
    """Un %APPDATA% de PRUEBA para un servidor de bateria, con un perfil FALSO.
    Copia del real los ficheros de config que HEREDAN los hijos (paclient,
    msbuild): los .sdk y .proj de cada BDS\\<ver> -copiar es solo leer-, y
    planta <nombre>.profile con host propio. Los .profile reales NO se copian:
    llevan la contrasena del PAServer, y ninguna bateria los necesita.
    por_defecto=True escribe ademas <DefaultProfile> de esa plataforma en la
    copia de EnvOptions.proj: el perfil que msbuild usa cuando nadie le da
    uno (lo que el IDE llama perfil por defecto). Devuelve (appdata_dir,
    host): el primero a env['APPDATA'], el segundo a DELPHI_MCP_REMOTE_HOSTS.
    Desde 1.15.1 la puerta ProfileHostDenido FALLA CERRADO: un perfil de
    bateria tiene que EXISTIR y tener un host permitido para pasar.
    OJO: confina al SERVIDOR (y a msbuild), no al paclient REAL: paclient
    --local escribe y busca los perfiles en la carpeta real diga lo que diga
    APPDATA (medido 9-oct-2026). Lo que no deba llegar a un paclient de verdad
    va contra uno FALSO (DELPHI_MCP_PACLIENT), como test_paserver."""
    import shutil
    ad = os.path.join(base, 'appdata')
    real = os.path.join(os.environ.get('APPDATA', ''), 'Embarcadero', 'BDS')
    xml = ('<?xml version="1.0" encoding="utf-8"?>\n'
           '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003" DefaultTargets="">\n'
           '  <PropertyGroup>\n'
           '    <Profile_platform>%s</Profile_platform>\n'
           '    <Profile_host>%s</Profile_host>\n'
           '    <Profile_port>64211</Profile_port>\n'
           '    <Profile_password>00</Profile_password>\n'
           '  </PropertyGroup>\n'
           '</Project>\n' % (platform, host))
    for ver in (os.listdir(real) if os.path.isdir(real) else []):
        sv = os.path.join(real, ver)
        if not os.path.isdir(sv):
            continue
        dv = os.path.join(ad, 'Embarcadero', 'BDS', ver)
        os.makedirs(dv, exist_ok=True)
        for f in os.listdir(sv):
            if f.lower().endswith(('.proj', '.sdk')):
                try:
                    shutil.copy(os.path.join(sv, f), os.path.join(dv, f))
                except Exception:
                    pass
        open(os.path.join(dv, nombre + '.profile'), 'w', encoding='utf-8').write(xml)
        env_opts = os.path.join(dv, 'EnvOptions.proj')
        if por_defecto and os.path.isfile(env_opts):
            t = open(env_opts, encoding='utf-8-sig').read()
            grupo = '<PropertyGroup Condition="\'$(Platform)\'==\'%s\'">' % platform
            assert grupo in t, 'EnvOptions.proj sin el grupo de ' + platform
            t = t.replace(grupo, grupo + '\n        <DefaultProfile>%s</DefaultProfile>' % nombre, 1)
            open(env_opts, 'w', encoding='utf-8').write(t)
    _huella_de_perfil(nombre)
    return ad, host


# paclient deja una carpeta VACIA con el nombre del perfil en la de SDKs del IDE al usarlo
# (Mcp.Tools.PAServer, medido el 22-sep-2026) y no mira el APPDATA falso: las baterias la dejaban en
# Documents\Embarcadero\Studio\SDKs de la maquina (A7 de la 1.27). La de un perfil de bateria que NO
# estaba antes, y vacia, se recoge en fin(); la que ya estaba no se toca.
_HUELLAS = []


def carpeta_sdks():
    """La carpeta de SDKs del IDE activo, en el orden del servidor (Lsp.Discovery.IdeSdksDir):
    la BDSPLATFORMSDKSDIR que el operador redefine en las Environment Variables del IDE
    (valor_del_ide; sus $(X) del entorno, resueltos), y si no la redefine o queda un $( sin
    resolver, el default: Documents\\Embarcadero\\Studio\\SDKs de este usuario, preguntado a
    Windows (CSIDL_PERSONAL). Solo leia el default, y con la carpeta redefinida paclient dejaba
    la huella en otra. (El paso intermedio del servidor, la carpeta de un SDK ya registrado,
    coincide con estas dos mientras nadie mueva un SDK a mano.)"""
    redefinida = re.sub(r'\$\((\w+)\)', lambda m: os.environ.get(m.group(1), m.group(0)),
                        valor_del_ide('Environment Variables', 'BDSPLATFORMSDKSDIR'))
    if redefinida and '$(' not in redefinida:
        return redefinida.rstrip('\\')
    buf = ctypes.create_unicode_buffer(260)
    ctypes.windll.shell32.SHGetFolderPathW(None, 5, None, 0, buf)
    return os.path.join(buf.value, 'Embarcadero', 'Studio', 'SDKs')


def _huella_de_perfil(nombre):
    p = os.path.join(carpeta_sdks(), nombre)
    _HUELLAS.append((p, os.path.lexists(p)))


def recoge_huellas():
    """Quita las carpetas VACIAS que paclient dejo para los perfiles de esta bateria y que no estaban."""
    for p, estaba in _HUELLAS:
        if estaba or os.path.islink(p) or os.path.isjunction(p) or not os.path.isdir(p):
            continue
        try:
            if not os.listdir(p):
                os.rmdir(p)
        except OSError:
            pass


# Las etiquetas de los mensajes del catalogo (Lsp.Texts.MSG_TAG_REGEX, decision
# de David 27-sep-2026): [AREA-NNN] o [AREA-NNN RESULTADO] al PRINCIPIO de cada
# mensaje. Las baterias reconocen un mensaje por su id, no por su frase, asi
# el texto se puede traducir sin romperlas. test_catalogo vigila que este
# patron sea el mismo que el del servidor.
ETIQUETA = re.compile(r'\[([A-Z]{2,6}-\d{3})(?: (DENIED|NOT_FOUND|INVALID_PARAM|INTERNAL))?\]')


def ids(t):
    """Los ids de las etiquetas que trae un texto, en orden."""
    return [m.group(1) for m in ETIQUETA.finditer(t or '')]


def tiene(t, msg_id):
    """True si el texto trae el mensaje con ese id ('CFG-007')."""
    return msg_id in ids(t)


def instalacion_activa(call):
    """La instalacion de Delphi que usa el servidor bajo prueba, como la dice su
    delphi_installs (que la lee del registro): {} si no hay ninguna. Estaba a
    mano en seis baterias, y otras cinco componian Program Files (r5-L4)."""
    return next((i for i in (como_json(call('delphi_installs', {})) or {}).get('installs', [])
                 if i.get('active')), {})


_VERSION_ACTIVA = []


def version_activa():
    """La version de la instalacion que usa el servidor ('37.0'), preguntada UNA vez por
    bateria a un servidor de prueba (delphi_installs, instalacion_activa): para quien la
    necesita antes de arrancar el suyo o sin servidor. '37.0' iba a mano por defecto en
    raiz_del_ide, juez_en_idioma y host_de_perfil (P5 del revisor del paisaje de la 1.27,
    que solo se habia hecho en las baterias). '' si no hay instalacion."""
    if not _VERSION_ACTIVA:
        base = carpeta('version-activa-%d' % os.getpid())
        s = Stdio(copia_exe(base), entorno({'DELPHI_MCP_ROOTS': base}), nombre='version-activa', t=120)
        try:
            _VERSION_ACTIVA.append(str(instalacion_activa(s.call).get('version', '')))
        finally:
            s.cierra()
        borra(base)
    return _VERSION_ACTIVA[0]


def raiz_de_instalacion(inst):
    """La carpeta de una instalacion de delphi_installs, real y sin barra final."""
    return real(inst.get('rootdir', '')).rstrip('\\')


def raiz_ide(call):
    """La carpeta de la instalacion activa ('' si no hay)."""
    return raiz_de_instalacion(instalacion_activa(call))


def variable_de_rsvars(call, nombre):
    """Lo que el rsvars.bat de la instalacion activa pone en una variable
    (BDSCOMMONDIR, de la que cuelga el CatalogRepository): el fichero del IDE,
    el mismo que lee el servidor. '' si no la pone."""
    try:
        with open(os.path.join(raiz_ide(call), 'bin', 'rsvars.bat'), encoding='mbcs', errors='replace') as fh:
            texto = fh.read()
    except OSError:
        return ''
    m = re.search(r'(?im)^\s*@?SET\s+%s=(.*)$' % re.escape(nombre), texto)
    return m.group(1).strip() if m else ''


def sdk_por_defecto(call, plataforma):
    """El SDK que el IDE de ESTA maquina tiene por defecto para una plataforma ('zorin18',
    sin el .sdk): el que usa un build que no nombra ninguno. Lo dice el servidor
    (delphi_paserver profiles, ideSdkDefaults: 'Linux64 = zorin18.sdk', del registro del
    IDE). '' si no tiene ninguno: entonces esa plataforma no se compila aqui y la bateria
    lo dice (NOTA). Tres baterias llevaban zorin18 a mano."""
    # el servidor siempre lo trae, aunque sea sin ninguno: si falta, no ha contestado, y "aqui no hay SDK" seria
    # una excusa suya (KeyError, y la bateria sale roja)
    for d in (como_json(call('delphi_paserver', {'command': 'profiles'})) or {})['ideSdkDefaults']:
        p, igual, sdk = str(d).partition('=')
        if igual and p.strip().lower() == plataforma.lower():
            sdk = sdk.strip()
            return sdk[:-4] if sdk.lower().endswith('.sdk') else sdk
    return ''


_CAPACIDADES = {}


def capacidades():
    """docs/CAPABILITIES.json, el manifiesto que scripts/gen-capabilities.py genera del
    tools/list vivo (test_docs_consistency vigila que diga lo mismo que el servidor): el
    censo de tools (toolNames), las condicionales (optionalToolNames) y el acceso de cada
    una. Leido una vez por bateria. Dos baterias contaban las tools a mano."""
    if not _CAPACIDADES:
        with open(os.path.join(REPO, 'docs', 'CAPABILITIES.json'), encoding='utf-8') as fh:
            _CAPACIDADES.update(json.load(fh))
    return _CAPACIDADES


def a_la_vez(call, primera, segunda, retraso=0.5):
    """La llamada PRIMERA, (tool, args[, plazo]), en un hilo y, RETRASO segundos
    despues, la SEGUNDA, por el MISMO servidor: el call de un Http (por stdio
    serian dos procesos, cada uno con su cerrojo). Para medir que una no
    espera a la otra. ((respuesta, segundos) de la primera, (respuesta,
    segundos) de la segunda, y si la primera seguia cuando volvio la segunda).
    Estaba en test_lector_cerrojo_120 y lo pidio test_designer_tablas."""
    res = {}

    def lanza():
        t0 = time.time()
        res['r'] = call(*primera)
        res['t'] = time.time() - t0
    hilo = threading.Thread(target=lanza)
    hilo.start()
    time.sleep(retraso)
    t0 = time.time()
    r = call(*segunda)
    t = time.time() - t0
    seguia = hilo.is_alive()
    hilo.join(600)
    return (res.get('r', ''), res.get('t', 0)), (r, t), seguia


def espera_tablas(call, tope=240):
    """Las tablas del disenador VCL y FMX, listas: [(marco, respuesta)]. Para
    las baterias que validan contra ellas (el bloque estaba escrito igual en
    dos). Quien llama comprueba: tabla_lista(r)."""
    return [(fw, espera_info(call, {'command': 'info', 'classname': cls, 'framework': fw}, tope=tope))
            for fw, cls in (('vcl', 'TButton'), ('fmx', 'TLabel'))]


def tabla_lista(r):
    """La respuesta de espera_info / espera_tablas dice que la tabla del
    disenador esta lista: ni se esta generando ni ha fallado. Estaba escrito
    igual en diecisiete baterias, con el id a mano (V56). Y trae la clase por la que se
    pregunta: un "no falla" a secas lo cumple tambien un servidor que no ha hecho nada."""
    return not es(r, 'SR_DESIGNER_GENERANDOSE_FMT') and not fallo(r) and '"class"' in r


def build_ok(call, dproj, platform='Win64', config='Debug'):
    """delphi_build de un proyecto (Build; Win64 Debug si no se dice): (exito,
    errores). Estaba escrito en tres baterias."""
    out = call('delphi_build', {"project": dproj, "platform": platform,
                                "config": config, "target": "Build"}, 600)
    d = como_json(out)
    if not d:
        return False, out[:300]
    return d.get('success') is True, json.dumps(d.get('errors'))[:300]


def variante_del_renderizador(call, jail, fw, cambios=(), unidades=(), etiqueta=''):
    """Una variante de PRUEBA del renderizador de forms fw ('Vcl' o 'Fmx'), hecha y compilada POR EL SERVIDOR,
    como la haria un agente: sus fuentes se copian a <jail>\\variante<fw><etiqueta>\\Render (y las del servidor que su .dpr
    nombra por ..\\Server, a ...\\Server); cada cambio (fichero, linea de antes, linea de despues) entra con
    delphi_edit, que lo niega si esa linea no esta UNA vez -la variante no se hace a ciegas sobre un fuente que
    cambio-; cada unidad de src\\Render\\Pruebas entra al proyecto con delphi_config add-unit; y delphi_build lo
    compila en Win32 Release, como BuildGroup. La ruta del exe; AssertionError con la respuesta si un paso no
    salio. I10 de la 1.29: las baterias de render que miden lo que el producto no enlaza salian sin checks
    porque nadie compilaba su variante."""
    nombre = 'DelphiFormRender' + fw
    src = os.path.join(REPO, 'src', 'Render')
    base = os.path.join(jail, 'variante' + fw + etiqueta)
    dst = os.path.join(base, 'Render')
    os.makedirs(os.path.join(dst, 'Pruebas'))
    os.makedirs(os.path.join(base, 'Server'))
    for f in os.listdir(src):
        if os.path.splitext(f)[1].lower() in ('.pas', '.inc') or f.startswith(nombre + '.'):
            shutil.copy(os.path.join(src, f), dst)
    dpr = open(os.path.join(src, nombre + '.dpr'), encoding='latin-1').read()
    for rel in re.findall(r"in '\.\.\\Server\\([^']+)'", dpr):
        shutil.copy(os.path.join(REPO, 'src', 'Server', rel), os.path.join(base, 'Server'))
    for f, antes, despues in cambios:
        r = call('delphi_edit', {'path': os.path.join(dst, f), 'old': antes, 'new': despues})
        assert not fallo(r), 'cambio en %s: %s' % (f, r[:400])
    dproj = os.path.join(dst, nombre + '.dproj')
    for u in unidades:
        shutil.copy(os.path.join(src, 'Pruebas', u), os.path.join(dst, 'Pruebas'))
        r = call('delphi_config', {'command': 'add-unit', 'project': dproj, 'path': os.path.join(dst, 'Pruebas', u)})
        assert not fallo(r), 'add-unit %s: %s' % (u, r[:400])
    ok, err = build_ok(call, dproj, 'Win32', 'Release')
    assert ok, 'build de la variante: %s' % err
    exe = os.path.join(dst, 'Win32', 'Release', nombre + '.exe')
    assert os.path.isfile(exe), 'sin el exe de la variante: %s' % exe
    return exe


def lee(p):
    """El texto de un fichero (utf-8 con o sin BOM); '' si no existe: un check
    rojo, no una bateria que se cae."""
    if not os.path.exists(p):
        return ''
    return open(p, 'rb').read().decode('utf-8-sig')


def version_del_exe(exe):
    """El FILEVERSION del recurso de version de un binario ('' si no lo lleva, o si no esta)."""
    v = ctypes.windll.version
    n = v.GetFileVersionInfoSizeW(exe, None)
    if not n:
        return ''
    buf = ctypes.create_string_buffer(n)
    v.GetFileVersionInfoW(exe, 0, n, buf)
    p, l = ctypes.c_void_p(), ctypes.c_uint()
    if not v.VerQueryValueW(buf, '\\', ctypes.byref(p), ctypes.byref(l)):
        return ''
    ms, ls = ctypes.cast(p, ctypes.POINTER(ctypes.c_uint32))[2:4]
    return '%d.%d.%d.%d' % (ms >> 16, ms & 0xffff, ls >> 16, ls & 0xffff)


# Un .groupproj sin proyectos, como lo deja el IDE: ninguna tool crea un grupo. Estaba escrito a mano en
# test_config_relativa_131, test_mudanza y test_xml_ide_1221; test_config_relativa_131 y test_texto_de_ruta_129
# (K8 del cierre de la 1.31) lo toman de aqui, las otras dos siguen con su copia
GRUPO_VACIO = (
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">\r\n'
    '    <PropertyGroup>\r\n'
    '        <ProjectGuid>{8CE8EDB2-1C71-4284-B6E5-466F36010B99}</ProjectGuid>\r\n'
    '    </PropertyGroup>\r\n'
    '    <ProjectExtensions>\r\n'
    '        <Borland.Personality>Default.Personality.12</Borland.Personality>\r\n'
    '        <Borland.ProjectType/>\r\n'
    '        <BorlandProject>\r\n'
    '            <Default.Personality/>\r\n'
    '        </BorlandProject>\r\n'
    '    </ProjectExtensions>\r\n'
    '    <Import Project="$(BDS)\\Bin\\CodeGear.Group.Targets" '
    'Condition="Exists(\'$(BDS)\\Bin\\CodeGear.Group.Targets\')"/>\r\n'
    '</Project>\r\n')


def escribe_grupo_vacio(p):
    """Escribe en p un .groupproj sin proyectos (GRUPO_VACIO, utf-8 con BOM, como el IDE)."""
    with open(p, 'w', encoding='utf-8-sig', newline='') as f:
        f.write(GRUPO_VACIO)


def agrupa(call, grupo, dprojs):
    """El project group GRUPO (un .groupproj nuevo) con cada .dproj de DPROJS, anadido por la tool que escribe lo que
    el IDE (delphi_config add-project). Desde la 1.38 es el alcance de un rename: su proyecto y los de su grupo
    (hasta la 1.37, allroots=true buscaba en todas las raices). Devuelve la ultima respuesta."""
    escribe_grupo_vacio(grupo)
    r = ''
    for d in dprojs:
        r = call('delphi_config', {'command': 'add-project', 'project': grupo, 'path': d})
    return r



def clave_de_config(dproj_xml, config):
    """La clave (Cfg_N) con la que un .dproj nombra una configuracion: se lee de
    su <BuildConfiguration>, nunca se supone (desde la 1.20.2 delphi_create
    numera como el IDE, Debug Cfg_1 y Release Cfg_2: antes al reves, y una
    bateria que tenia Cfg_2 por Debug se puso roja). '?' si no la declara.
    Estaba en test_auditoria_1201; test_escritor_guardado la necesitaba."""
    m = re.search(r'<BuildConfiguration\s+Include="%s">\s*<Key>(\w+)</Key>' % re.escape(config), dproj_xml)
    return m.group(1) if m else '?'


def espera_info(call, args, cond=lambda r: False, tope=240):
    """delphi_designer con args (info o prop), repetido mientras diga DSGN-051:
    la tabla del disenador se genera en segundo plano la primera vez (tras
    instalar, actualizar o subir su generacion) y info espera un rato y, si no
    ha acabado, lo dice. Para tambien en cuanto cond(respuesta). Una bateria
    que valida contra las tablas las pide con esto antes: test_delphi_patch
    solo pasaba si otra le habia dejado la cache caliente (4-oct-2026, al subir
    GENERACION_TABLAS). Vivia en test_designer_tablas."""
    return mientras_se_genera(lambda: call('delphi_designer', args, t=120), es, cond, tope)


def mientras_se_genera(llama, en=None, cond=lambda r: False, tope=240):
    """llama() -el texto de una tool- otra vez mientras diga que la tabla del
    disenador se esta generando (DSGN-051, "prueba dentro de un minuto"), como
    haria un agente; para tambien en cuanto cond(respuesta). en: como se
    reconoce. Por defecto abre: DSGN-051 ABRE la respuesta = la tool la nego
    entera y no hizo nada, lo unico seguro de repetir en una escritura (repetida
    tras escribir, escribiria dos veces); es (en cualquier sitio), solo para una
    lectura (espera_info). Lo usan las dos call del arnes: 64 baterias pedian al
    disenador sin esperar a la tabla y caian en DSGN-051 con la cache vacia
    (run_all la barre; la tabla tarda ~32 s y el servidor espera 30: medido el
    8-dic-2026), y cinco se habian arreglado una a una (A2 de la 1.34)."""
    global _TOPE_DE_TABLA_AGOTADO
    en = en or abre
    t0, r = time.time(), llama()
    n = 0
    while not _TOPE_DE_TABLA_AGOTADO and not cond(r) and en(r, 'SR_DESIGNER_GENERANDOSE_FMT') and \
            time.time() - t0 < tope:
        time.sleep(2)
        n += 1
        r = llama()
    # (B5 del revisor de baterias de la 1.34) la espera se DICE: la repeticion muda escondia que la tabla
    # pasara de ~32 s a ~200 s, lo que sufriria un agente; y agotado el tope una vez, la bateria no lo paga
    # en cada llamada (65 baterias acababan en "FAIL plazo" sin sus lineas)
    if n:
        if not cond(r) and en(r, 'SR_DESIGNER_GENERANDOSE_FMT'):
            _TOPE_DE_TABLA_AGOTADO = True
        print('NOTA: la tabla del disenador se estaba generando: %d reintentos, %.0f s%s'
              % (n, time.time() - t0, ' (tope agotado: no se repite mas en esta bateria)'
                 if _TOPE_DE_TABLA_AGOTADO else ''))
    return r


_TOPE_DE_TABLA_AGOTADO = False


def outcome(t):
    """El resultado que declara el mensaje que ABRE el texto: el de la
    etiqueta con la que EMPIEZA; '' si no empieza por una o si esa no declara
    ninguno. El mismo criterio que MsgOutcome del servidor."""
    m = ETIQUETA.match((t or '').lstrip())
    return (m.group(2) or '') if m else ''

def _fin_literal(t, i):
    """Posicion tras el literal Pascal que empieza en t[i] == "'" ('' dentro)."""
    i += 1
    while True:
        if t[i] == "'" and t[i + 1:i + 2] == "'":
            i += 2
        elif t[i] == "'":
            return i + 1
        else:
            i += 1


def constantes(t):
    """{NOMBRE: texto} de las constantes de cadena de un catalogo Pascal, con
    un tokenizador: literales ('' dentro), #nn y #$hh, y comentarios //, { } y
    (* *) solo FUERA de los literales. El lector de antes quitaba los { } con
    una regex y se comia los de DENTRO de un texto ({$I %s.inc}, {old,new}):
    29 textos mal leidos y uno entero perdido, que test_catalogo no vigilaba
    (medido 27-sep-2026). Una referencia a otra constante del mismo catalogo
    (SL_MARCA_AVISO + '...') se resuelve; sLineBreak es CRLF. EL lector del
    catalogo para las baterias (test_catalogo lo usa tambien)."""
    crudo = {}
    for m in re.finditer(r'^  ([A-Z][A-Z0-9_]*)\s*=', t, re.M):
        antes = t[:m.start()]
        if antes.rfind('{') > antes.rfind('}'):
            continue                      # dentro de un comentario { }
        i, toks = m.end(), []
        while True:
            c = t[i]
            if c == "'":
                j = _fin_literal(t, i)
                toks.append(('s', t[i + 1:j - 1].replace("''", "'"))); i = j
            elif c == '#':
                n = re.match(r'#(\$[0-9A-Fa-f]+|\d+)', t[i:])
                v = n.group(1)
                toks.append(('s', chr(int(v[1:], 16) if v.startswith('$') else int(v)))); i += n.end()
            elif t.startswith('//', i):
                i = t.index('\n', i)
            elif c == '{':
                i = t.index('}', i) + 1
            elif t.startswith('(*', i):
                i = t.index('*)', i) + 2
            elif c.isalpha() or c == '_':
                n = re.match(r'[A-Za-z_]\w*', t[i:])
                toks.append(('r', n.group(0))); i += n.end()
            elif c == ';':
                break
            else:
                i += 1
        if any(k == 's' for k, _ in toks):
            crudo.setdefault(m.group(1), toks)
    out = {}

    def texto(nombre, pila=()):
        if nombre in out:
            return out[nombre]
        partes = []
        for k, v in crudo[nombre]:
            if k == 's':
                partes.append(v)
            elif v == 'sLineBreak':
                partes.append('\r\n')
            elif v in crudo and v not in pila:
                partes.append(texto(v, pila + (nombre,)))
        out[nombre] = ''.join(partes)
        return out[nombre]

    for nombre in crudo:
        texto(nombre)
    return out


_CATALOGO = {}


def catalogo():
    """{NOMBRE: texto} de Lsp.Texts, de Mld.Textos (el del nodo y el
    lanzador) y de FormRender.Textos (los renderizadores de forms), leidos
    una vez por bateria."""
    if not _CATALOGO:
        for rel in (('src', 'Server', 'Lsp.Texts.pas'), ('src', 'DesktopNode', 'Mld.Textos.pas'),
                    ('src', 'Render', 'FormRender.Textos.pas')):
            with open(os.path.join(REPO, *rel), encoding='utf-8-sig') as fh:
                for n, tx in constantes(fh.read()).items():
                    _CATALOGO.setdefault(n, tx)
    return _CATALOGO


def entero_del_fuente(rel, nombre):
    """La constante entera NOMBRE (NOMBRE = 123;) de un fuente del servidor, rel desde
    src ('Server/Lsp.FormRender.pas'): un plazo o un tope que una bateria mide se lee
    del fuente, no se copia (revisor de baterias de la 1.27: test_juez_plazo_127 llevaba
    50 y 15 a mano). Una que no esta es un fallo de la BATERIA. Lee tambien la tipada
    (LspSweepMs: Cardinal = 2000;) y un producto de enteros (LspHungMs: UInt64 = 20 * 1000;),
    las dos formas en que el fuente escribe un plazo; nada mas: otra forma no se adivina."""
    with open(os.path.join(REPO, 'src', *rel.split('/')), encoding='utf-8-sig') as fh:
        m = re.search(r'^\s*%s\s*(?::\s*[\w.]+\s*)?=\s*(\d+(?:\s*\*\s*\d+)*)\s*;' % re.escape(nombre),
                      fh.read(), re.M | re.I)
    if not m:
        raise RuntimeError('la constante %s no esta en %s' % (nombre, rel))
    valor = 1
    for factor in m.group(1).split('*'):
        valor *= int(factor)
    return valor


def cadena_del_fuente(rel, nombre):
    """La constante de TEXTO NOMBRE de un fuente del servidor, rel desde src, por EL lector de
    constantes Pascal (constantes): el gemelo de entero_del_fuente para un nombre de carpeta o
    un prefijo que una bateria busca (revisor de baterias de la 1.27: capacidades_125 V42
    llevaba 'remoterun' a mano). Una que no esta es un fallo de la BATERIA."""
    with open(os.path.join(REPO, 'src', *rel.split('/')), encoding='utf-8-sig') as fh:
        v = constantes(fh.read()).get(nombre)
    if v is None:
        raise RuntimeError('la constante %s no esta en %s' % (nombre, rel))
    return v


# el proyecto con el que el lint pregunta al motor (PROYECTO_DE_LINT, Lsp.ConfigFabricator), sin su
# extension: dos comprobaciones de AUSENCIA lo escribian a mano (B8 del revisor de baterias de la 1.34)
PROYECTO_DE_LINT = os.path.splitext(cadena_del_fuente('Server/Lsp.ConfigFabricator.pas', 'PROYECTO_DE_LINT'))[0]


# EL patron del sello de una operacion (SelloUnico: el id de un trabajo de remote-run, el nombre de
# una captura), leido de su lector en el servidor (SELLO_UNICO_PATRON, Lsp.Casa): test_remoterun lo
# llevaba a mano dos veces (revisor del paisaje de la 1.29.3)
SELLO_UNICO_PATRON = cadena_del_fuente('Server/Lsp.Casa.pas', 'SELLO_UNICO_PATRON')
# un id de trabajo con la forma buena que ningun servidor emitio (31-dic-2099): lo que se niega por
# AJENO (RUN-021), no por mal formado. Estaba a mano en tres baterias; si la forma del sello cambia,
# revienta aqui y no en una negativa que pasaria por la razon equivocada (RUN-001, mal formado)
TRABAJO_AJENO = '20991231-235959999-deadbeef'
if not re.fullmatch(SELLO_UNICO_PATRON, TRABAJO_AJENO):
    raise RuntimeError('TRABAJO_AJENO (%s) ya no tiene la forma de SELLO_UNICO_PATRON (%s)'
                       % (TRABAJO_AJENO, SELLO_UNICO_PATRON))


def id_de(nombre):
    """El id de la etiqueta de una constante del catalogo ('EDIT-007'). Una
    constante que no existe o no lleva etiqueta es un fallo de la BATERIA."""
    ids_ = ids(catalogo().get(nombre, ''))
    if not ids_:
        raise KeyError('%s: no esta en el catalogo o no lleva etiqueta' % nombre)
    return ids_[0]


# LA gramatica de un especificador de Format de Delphi (System.SysUtils): '%' [indice ':'] ['-']
# [ancho] ['.' precision] tipo, y '%%' es un '%' suelto. Juez no hay desde una bateria (Format
# vive en el RTL compilado): gramatica PROPIA, UNA, la de la ayuda de Format. Las baterias
# cortaban los formatos del catalogo a mano por su '%s' o su '%d', cada una a su manera, y el
# mismo trozo estaba en tres (revisor de baterias de la 1.27)
_ESPECIFICADOR = re.compile(r'%(?:%|(?:(?:\d+|\*):)?-?(?:\d+|\*)?(?:\.(?:\d+|\*))?[dDuUeEfFgGnNmMpPsSxX])')


def trozos_de_formato(nombre, formato=None):
    """Los trozos FIJOS de la constante NOMBRE del catalogo (catalogo), los que quedan entre
    sus especificadores de Format ('%s', '%d', '%.8X', '%0:s'; '%%' queda como el '%' que
    escribe), por la gramatica de _ESPECIFICADOR: 'a %s b %d c' -> ['a ', ' b ', ' c'], uno
    mas que huecos. Con formato, el de una constante que no es del catalogo (la de otro
    fuente, cadena_del_fuente), y nombre solo la nombra. Una constante que no esta es un
    fallo de la BATERIA (KeyError)."""
    texto = catalogo()[nombre] if formato is None else formato
    trozos, actual, i = [], '', 0
    for m in _ESPECIFICADOR.finditer(texto):
        actual += texto[i:m.start()]
        if m.group(0) == '%%':
            actual += '%'
        else:
            trozos.append(actual)
            actual = ''
        i = m.end()
    return trozos + [actual + texto[i:]]


def trozo_de_formato(nombre, i, *valores, formato=None):
    """El trozo fijo i (desde 0; negativo, desde el final) de la constante NOMBRE del catalogo
    (trozos_de_formato, y su formato=) y, con valores, el tramo que sigue con ellos en sus
    huecos, uno por hueco en el orden en que salen (un %0:s repetido se da dos veces):
    (NOMBRE, 1, 'Debug') = trozo 1 + 'Debug' + trozo 2. Un valor va como str(), lo que escriben
    %s y %d; el de otro especificador (%.8X) lo da la bateria ya escrito. Un trozo que no
    esta es un fallo de la BATERIA (IndexError)."""
    t = trozos_de_formato(nombre, formato)
    j = i + len(t) if i < 0 else i
    if j < 0 or j + len(valores) >= len(t):
        raise IndexError('%s: no tiene el trozo %d con %d hueco(s) detras' % (nombre, i, len(valores)))
    return t[j] + ''.join(str(v) + t[j + 1 + k] for k, v in enumerate(valores))


def patron_de_formato(nombre, hueco=r'(.*?)', formato=None):
    """La regex (sin compilar) que casa con un mensaje de la constante NOMBRE del catalogo
    (o de su formato=, trozos_de_formato): sus trozos fijos escapados y HUECO en cada
    especificador. Las baterias la componian a mano con re.escape y un replace('%s', ...)."""
    return hueco.join(re.escape(t) for t in trozos_de_formato(nombre, formato))


def registro_del_servidor(suya):
    """Todo lo que lleva dicho en su registro el servidor de esa carpeta (o la de sus logs), por su orden: los
    bloques cerrados y el vivo. Cada 2.000 lineas actual.log pasa a llamarse por su sello, y hasta el volcado
    siguiente no hay otro: leido a mano, a media prueba no estaba (lsp_paralelo, el 30-dic-2026), o lo que se
    buscaba se habia ido ya con el bloque. '' si no hay ninguno."""
    def hay():
        # sin la extension: '<sello>' va antes que '<sello>-2', y 'actual' detras de todos
        return sorted(os.path.join(raiz, f)[:-4] for raiz, _, ficheros in os.walk(suya) for f in ficheros
                      if f.lower().endswith('.log'))

    # si gira entre que se listan y se leen, otra vez: el vivo ya no esta, o es otro y el bloque nuevo no se leyo
    for _ in range(20):
        suyos, txt = hay(), ''
        try:
            for f in suyos:
                with open(f + '.log', encoding='utf-8', errors='replace') as h:
                    txt += h.read()
            if hay() == suyos:
                return txt
        except OSError:
            time.sleep(0.05)
    raise RuntimeError('el registro del servidor no se deja leer entero: %s' % suya)


def pasadas_del_ayudante(srv):
    """Las pasadas del ayudante del IDE que lleva el log del servidor cuya copia vive en SRV (las lineas de
    SL_RENDER_TIEMPOS_FMT, una por pasada), cuando el log ya no crece: el registrador escribe un poco despues de
    la respuesta, y contado al volver la llamada daba 0 pasadas a una tanda que hizo 2 (medido el 16-dic-2026:
    J1 de test_set_juntas_135 verde o roja segun ese retraso). Era de esa bateria; la de set_clase la necesita
    tambien (revisor de la 1.35)."""
    patron = re.compile(patron_de_formato('SL_RENDER_TIEMPOS_FMT'))

    def cuenta():
        return sum(1 for linea in registro_del_servidor(srv).splitlines() if patron.search(linea))

    n, quietas = cuenta(), 0
    for _ in range(40):
        time.sleep(0.25)
        m = cuenta()
        quietas = quietas + 1 if m == n else 0
        n = m
        if quietas >= 4:
            break
    return n


# los dos formatos con que el servidor dice con que va lo enviado que sobra (el AVaCon de
# Lsp.Guard.ParametroQueNoVa): uno suelto, '"x" goes with: ...', o varios, 'What you sent
# (x, y) goes with: ...'
VA_CON = ('SF_PARAMETRO_VA_CON_FMT', 'SF_LO_ENVIADO_VA_CON_FMT')


def dice_que_va_con(t, modos):
    """True si t dice que lo enviado que sobra va con MODOS ('dirs=false'), por cualquiera de
    los dos formatos de VA_CON (su tramo desde ' goes with: '). Dos baterias leian a mano
    'goes with: x.' (contratos_1221 L3, contratos_1222 K2)."""
    return any(trozo_de_formato(n, 1, modos) in t for n in VA_CON)


def pascal_sin_comentarios(src):
    """El fuente Pascal SIN comentarios ({ }, (* *), //), respetando los
    literales: una llave o dos barras DENTRO de una cadena no abren nada.
    Quitarlos con una regex se comia '{...}' de un literal JSON (medido en
    test_catalogo el 27-sep: un uso sin helper desaparecia del recuento)."""
    out, i, n = [], 0, len(src)
    while i < n:
        c = src[i]
        if c == "'":
            j = i + 1
            while j < n:
                if src[j] == "'" and src[j + 1:j + 2] == "'":
                    j += 2
                elif src[j] == "'" or src[j] == '\n':
                    break
                else:
                    j += 1
            out.append(src[i:j + 1])
            i = j + 1
        elif c == '{':
            j = src.find('}', i)
            i = n if j < 0 else j + 1
        elif src.startswith('(*', i):
            j = src.find('*)', i + 2)
            i = n if j < 0 else j + 2
        elif src.startswith('//', i):
            j = src.find('\n', i)
            i = n if j < 0 else j
        else:
            out.append(c)
            i += 1
    return ''.join(out)


def png_pixeles(ruta):
    """(ancho, alto, pixel) de un PNG de 8 bits RGB o RGBA sin entrelazar (lo
    que escriben la VCL y FMX); pixel(x, y) -> (r, g, b). Sin PIL: zlib y los
    cinco filtros del estandar. Para las baterias que miran DENTRO de una
    captura (delphi_designer preview, 1.17.0): el tamano no dice si se pinto."""
    import zlib, struct
    datos = open(ruta, 'rb').read()
    if datos[:8] != b'\x89PNG\r\n\x1a\n':
        raise ValueError('no es un PNG: %s' % ruta)
    i, idat, ancho, alto, prof, color, entrelazado = 8, b'', 0, 0, 0, 0, 0
    while i < len(datos):
        n, tipo = struct.unpack('>I4s', datos[i:i + 8])
        cuerpo = datos[i + 8:i + 8 + n]
        if tipo == b'IHDR':
            ancho, alto, prof, color, _, _, entrelazado = struct.unpack('>IIBBBBB', cuerpo)
        elif tipo == b'IDAT':
            idat += cuerpo
        i += 12 + n
    if prof != 8 or color not in (2, 6) or entrelazado:
        raise ValueError('PNG no soportado (profundidad %d, color %d, entrelazado %d)' % (prof, color, entrelazado))
    bpp = 3 if color == 2 else 4
    crudo, fila = zlib.decompress(idat), ancho * bpp
    filas, prev, p = [], bytearray(fila), 0
    for _ in range(alto):
        filtro, linea = crudo[p], bytearray(crudo[p + 1:p + 1 + fila])
        p += 1 + fila
        for x in range(fila):
            a = linea[x - bpp] if x >= bpp else 0
            b = prev[x]
            c = prev[x - bpp] if x >= bpp else 0
            if filtro == 1:
                linea[x] = (linea[x] + a) & 255
            elif filtro == 2:
                linea[x] = (linea[x] + b) & 255
            elif filtro == 3:
                linea[x] = (linea[x] + (a + b) // 2) & 255
            elif filtro == 4:
                pa, pb, pc = abs(b - c), abs(a - c), abs(a + b - 2 * c)
                linea[x] = (linea[x] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
        filas.append(linea)
        prev = linea

    def pixel(x, y):
        return tuple(filas[y][x * bpp:x * bpp + 3])
    return ancho, alto, pixel


def es(t, nombre):
    """True si el texto trae el mensaje de esa constante, en cualquier sitio:
    es('...', 'SR_ANCLA_NO_ESTA_FMT'). Como HasMsg del servidor."""
    return id_de(nombre) in ids(t)


def _mensaje(t):
    """El texto que lleva el mensaje de una respuesta: en una JSON, su campo "error"; si no, ella misma."""
    t = t or ''
    if t.lstrip().startswith('{'):
        err = como_json(t).get('error')
        t = err if isinstance(err, str) else ''
    return t


def abre(t, nombre):
    """True si el mensaje que ABRE el texto es el de esa constante: su
    etiqueta es lo primero (tras los blancos), como EsMsg del servidor. En
    una respuesta JSON, el que abre su campo "error". Antes valia la primera
    etiqueta EN CUALQUIER SITIO: un eco o un JSON que la citara abria."""
    m = ETIQUETA.match(_mensaje(t).lstrip())
    return bool(m) and m.group(1) == id_de(nombre)


def _filas_de_lista(lista):
    """[(ruta, motivo)] de una lista de rutas como la compone el servidor (Lsp.Texts.AnadeLineaDeRuta: dos
    blancos, la ruta, ': ' y el motivo). La ruta acaba en el primer ': ': en Windows un nombre no lleva ':', y el
    de la unidad va seguido de '\\'. La leen SYS-018 y la nota de lo dejado (SYS-048)."""
    filas = []
    for linea in (lista or '').split('\n'):
        if linea.startswith('  ') and ': ' in linea:
            ruta, _, motivo = linea[2:].partition(': ')
            filas.append((ruta, motivo))
    return filas


def _misma_ruta(ruta, fichero):
    """La RUTA de una fila, como la ensena el servidor (real; la carpeta larga, porque el fichero puede no
    estar ya), es FICHERO, la ruta entera que la bateria le dio. Un nombre suelto es un fallo de la BATERIA."""
    if not os.path.isabs(fichero):
        raise ValueError('la ruta entera del fichero, no %r' % fichero)

    def clave(r):
        return os.path.normcase(larga(os.path.dirname(r))), os.path.normcase(os.path.basename(r))
    return clave(real(ruta)) == clave(fichero)


def dejados_filas(t):
    """Las filas de la nota SYS-048 (SN_FOTO_DEJADOS_FMT) de t: las rutas que la operacion NUNCA escribio y otro
    cambio, que el deshacer deja como estan y nombra aparte de un SYS-018 (P3; Lsp.TodoONada,
    TFotoDeFicheros.Deshaz). [] si t no la trae. La nota va DETRAS del mensaje (no lo abre); sus filas, desde su
    cabecera del catalogo hasta la primera linea que no es una fila."""
    t = _mensaje(t)
    cabeza = trozo_de_formato('SN_FOTO_DEJADOS_FMT', 0)
    i = t.find(cabeza)
    if i < 0:
        return []
    lineas = []
    for linea in t[i + len(cabeza):].split('\n'):
        if not linea.startswith('  '):
            break
        lineas.append(linea)
    return _filas_de_lista('\n'.join(lineas))


def dejado_nombra(t, fichero):
    """True si la nota SYS-048 de t nombra FICHERO (su ruta entera) como dejado tal como lo dejo otro: la operacion
    no lo escribio y no queda nada suyo en el (P3 de la 1.37). Por la ruta de cada fila, no el nombre por
    subcadena: red.txt pasaba por d.txt (K07 de la auditoria diferencial de la 1.36.2)."""
    return any(_misma_ruta(ruta, fichero) for ruta, _ in dejados_filas(t))


def parte_por_nota(t, nombre):
    """(antes, nota): la respuesta partida por la etiqueta de esa constante. Lo de
    antes es lo que la llamada dijo; la nota, desde su etiqueta hasta el final ('' si
    no la trae). Para medir el cuerpo sin la nota que el filtro de salida le pega
    (SYS-045 nombra las copias de la papelera, y su ruta repite el nombre del
    fichero: test_round10 B6 contaba dos 'Delta.txt' el 11-nov-2026)."""
    t = t or ''
    i = t.find('[%s]' % id_de(nombre))
    return (t, '') if i < 0 else (t[:i], t[i:])


def frontera_de_salida(output):
    """El "output" de delphi_paserver (remote-run, output) partido por la frontera de lo
    nuevo (RUN-034, SN_REMOTERUN_LO_NUEVO_FMT; P4 de la 1.29.4: va DENTRO de output):
    (lineas de antes, la frontera, lineas de despues); frontera '' si no la trae. Las
    lineas del programa son antes + despues: la frontera no es suya, y contada con ellas
    pasa del tope (test_cola_salida_1231 C5 vio 401 el 26-nov-2026)."""
    ls = (output or '').splitlines()
    for i, l in enumerate(ls):
        if abre(l, 'SN_REMOTERUN_LO_NUEVO_FMT'):
            return ls[:i], l, ls[i + 1:]
    return ls, '', []


def de_mentira(call, carpeta, nombre, cuerpo):
    """Un ayudante de mentira: un programa de consola con ese cuerpo (entre begin y end.), creado en
    carpeta\\nombre y compilado por el servidor de la bateria (call). Su exe. Estaba dentro de
    test_capacidades_126; la segunda que lo necesita es test_informes_fable_130 (un adb que apunta su
    linea de ordenes)."""
    d = os.path.join(carpeta, nombre)
    call('delphi_create', {'kind': 'project-console', 'name': nombre, 'dir': d})
    with open(os.path.join(d, nombre + '.dpr'), 'w', newline='') as f:
        f.write(('program %s;\n\n{$APPTYPE CONSOLE}\n\nuses\n  Winapi.Windows, System.SysUtils, System.IOUtils;\n\n'
                 'begin\n%send.\n' % (nombre, cuerpo)).replace('\n', '\r\n'))
    j = como_json(call('delphi_build', {'project': os.path.join(d, nombre + '.dproj'), 'platform': 'Win64',
                                         'config': 'Release'}, t=120)) or {}
    check('fixture: el ayudante de mentira %s compila' % nombre, j.get('success') is True, str(j)[:300])
    return os.path.join(d, 'Win64', 'Release', nombre + '.exe')


def rama_de_la_captura(tamano, antes=''):
    """La rama (else if) del cuerpo de un adb de mentira (de_mentira; A, sus argumentos) que contesta a la
    captura de delphi_adb: lo que mide la pantalla y, detras, los bytes de base.png, que esta junto a el. antes:
    Pascal que se corre con esos bytes en B, para fallar o cambiarlos. Era un fichero alli, su pull, su rm y las
    dos de wm, a mano en tres baterias."""
    return ("  else if (Length(A) >= 2) and (A[0] = 'exec-out') and A[1].StartsWith('screencap -p') then\n"
            "  begin\n"
            "    var B := TFile.ReadAllBytes(TPath.Combine(ExtractFilePath(ParamStr(0)), 'base.png'));\n" + antes +
            "    Write('Physical size: " + tamano + "'#10'Physical density: 160'#10);\n"
            "    Flush(Output);\n"
            "    FileWrite(GetStdHandle(STD_OUTPUT_HANDLE), B[0], Length(B));\n"
            "  end\n")


def apunta_adb(appd, adb):
    """El SDK de Android de un APPDATA de prueba (appdata_perfil) dice que su adb es ese: FindAdb lee
    SDKAdbPath de los .sdk. Estaba dentro de test_capacidades_126."""
    con = 0
    for raiz, _, ficheros in os.walk(appd):
        for f in ficheros:
            if f.lower().endswith('.sdk'):
                p = os.path.join(raiz, f)
                t = open(p, encoding='utf-8-sig').read()
                if '<SDKAdbPath>' in t:
                    con += 1
                    open(p, 'w', encoding='utf-8').write(
                        re.sub(r'<SDKAdbPath>[^<]*</SDKAdbPath>', lambda m: '<SDKAdbPath>%s</SDKAdbPath>' % adb, t))
    if con == 0:
        for v in os.listdir(os.path.join(appd, 'Embarcadero', 'BDS')):
            open(os.path.join(appd, 'Embarcadero', 'BDS', v, 'AdbFalso.sdk'), 'w', encoding='utf-8').write(
                '<Project><PropertyGroup><SDKAdbPath>%s</SDKAdbPath></PropertyGroup></Project>\n' % adb)


def argv_de_windows(linea):
    """La linea de ordenes cruda de un programa troceada como la trocea WINDOWS (CommandLineToArgvW, el
    juez del CRT): lo que recibe un programa C como adb.exe. Para medir que un argumento compuesto por
    el servidor (EnComillas) llega entero, sin imitar las reglas del CRT."""
    n = ctypes.c_int(0)
    f = ctypes.windll.shell32.CommandLineToArgvW
    f.restype = ctypes.POINTER(ctypes.c_wchar_p)
    p = f(ctypes.c_wchar_p(linea), ctypes.byref(n))
    try:
        return [p[i] for i in range(n.value)]
    finally:
        ctypes.windll.kernel32.LocalFree(p)


def resultado(t):
    """El resultado de una respuesta como lo decide el servidor: el que
    declara la etiqueta que la abre; y si es un objeto JSON, el de su campo
    "error" (su etiqueta, o INVALID_PARAM si no la lleva), como
    OutcomeDelTexto y ErrorDelObjeto de ToolsManager: null, false o ausente
    es que no hay error; otra cosa que no sea texto, un error sin etiqueta.
    Un JSON de exito no declara nada. Sin respuesta: NO_ANSWER."""
    t = t or ''
    if sin_respuesta(t):
        return NO_ANSWER
    if t.lstrip().startswith('{'):
        err = como_json(t).get('error')
        if err is None or err is False:
            return ''
        if isinstance(err, str):
            return (outcome(err) or 'INVALID_PARAM') if err.strip() else ''
        return 'INVALID_PARAM'
    return outcome(t)

def id_changeset(t):
    """El id de un changeset por su FORMA - hhnnss-secuencia[-secreto], la que
    compone Lsp.Changeset.ChangesetBegin -, nunca por la palabra que ocupe en
    la frase (con la etiqueta delante, split()[1] cogia otra cosa: siete
    baterias lo tenian copiado). El secreto es opcional para que una bateria
    pueda comprobar que existe. '' si no hay ninguno."""
    m = re.search(r'\b\d{6}-\d+(?:-[0-9A-F]+)?\b', t or '')
    return m.group(0) if m else ''


def llego_a_adb(t):
    """True si la orden LLEGO a adb (y adb contesto, bien o mal): no la paro
    la puerta, ni fue un timeout. Desde el 27-sep un dispositivo que no esta
    o un adb que acaba con error son FALLOS con su etiqueta (SR_ADB_GONE_FMT,
    SR_ADB_FALLO_FMT); antes salian como exito con una nota. Estaba copiado
    a mano en dos baterias. Desde la 1.23 (V63), tambien un connect o un am
    start que adb dio por buenos (exit 0) y sus palabras dicen que no."""
    return (abre(t, 'SR_ADB_GONE_FMT') or abre(t, 'SR_ADB_FALLO_FMT') or abre(t, 'SR_ADB_CONNECT_FALLO_FMT')
            or abre(t, 'SR_ADB_RUN_FALLO_FMT') or not fallo(t))


def llego_a_git(t):
    """True si la orden LLEGO a git (y git contesto, bien o mal): no la paro
    la puerta. Un exit<>0 es un fallo con su etiqueta (SR_GIT_EXIT_FMT) desde
    el 27-sep-2026; antes "exit=N" salia como exito y las baterias lo
    miraban con startswith('exit=')."""
    # ...y una carpeta que no es un repo, desde la 1.22.2 su propio NOT_FOUND: tambien lo dijo git (rev-parse)
    return (t or '').startswith('exit=') or abre(t, 'SR_GIT_EXIT_FMT') or abre(t, 'SR_GIT_NO_ES_REPO_FMT')


def arbol_limpio(t):
    """True si la respuesta de delphi_git status dice arbol LIMPIO: git
    contesto con exit=0 y tras la linea de la rama ("## ...", status sale en
    --porcelain=v1 -b desde la 1.19.0) no hay ni un fichero. Un status con
    " M x" tambien sale con exit=0 (revisor de baterias, 18-oct-2026: "el
    clone queda limpio" miraba solo eso)."""
    lineas = (t or '').splitlines()
    return (bool(lineas) and lineas[0].strip() == 'exit=0' and
            all(not l.strip() or l.startswith('## ') for l in lineas[1:]))


def rechazado(t):
    """Una negativa: DENIED, NOT_FOUND o INVALID_PARAM - como EsRechazo del
    servidor (antes solo las dos primeras: el lector de las baterias no era
    el del servidor). Sin respuesta no es una negativa: es un fallo."""
    return resultado(t) in ('DENIED', 'NOT_FOUND', 'INVALID_PARAM')


def fallo(t):
    """Cualquier resultado de error, INTERNAL y NO_ANSWER incluidos."""
    return resultado(t) != ''


def no_es(r, nombre):
    """La respuesta r es una respuesta de verdad y NO trae ese mensaje: `not es(r, X)` a secas lo cumple una vacia, un
    timeout o un error interno (revisores de baterias de la 1.38). Para un control, mejor aun lo que SI sale."""
    return resultado(r) not in (NO_ANSWER, 'INTERNAL') and not es(r, nombre)


def compila(r):
    """La respuesta de un delphi_build que COMPILO: success=true. Uno que no compila contesta success=false con sus
    errors y sin "error", y `not fallo(r)` lo daba por bueno (revisor de baterias de la 1.38; habia unas 38 copias de
    esta pregunta, cada una a su manera)."""
    return como_json(r).get('success') is True


def de_la_maquina(hints):
    """De los hints de un build, cuantos son de la maquina y no del proyecto: el
    compilador da una H2675 por cada carpeta del Library path que no existe, a
    cualquier proyecto (visto en la 13.2, 30-dic-2026)."""
    return sum('H2675' in x for x in hints or [])


def como_json(t):
    """El texto de una tool como objeto; {} si no lo es."""
    try:
        v = json.loads(t, strict=False)
        return v if isinstance(v, dict) else {}
    except Exception:
        return {}


def junction(link, target):
    """Un junction (mklink /J, sin privilegios); True si el enlace quedo. Lo
    escribian a mano varias baterias (el plantado de un enlace a una victima
    de fuera de las raices: CLAUDE.md, 'Nothing outside the workspace')."""
    r = subprocess.run(['cmd', '/c', 'mklink', '/J', link, target], capture_output=True)
    return r.returncode == 0 and os.path.isdir(link)


def junction_nt(link, destino_nt):
    """Un junction con su destino escrito en forma NT tal cual
    (\\??\\UNC\\host\\share\\..., que mklink /J no deja escribir: pide un volumen
    local), por FSCTL_SET_REPARSE_POINT: el plantado de un enlace que Windows
    no seguiria. True si el enlace quedo. Lo escribia a mano una sonda del
    revisor de cierre de la 1.18.2 (J2)."""
    import struct
    from ctypes import wintypes as wt
    k = ctypes.WinDLL('kernel32', use_last_error=True)
    k.CreateFileW.restype = wt.HANDLE
    k.CreateFileW.argtypes = [wt.LPCWSTR, wt.DWORD, wt.DWORD, ctypes.c_void_p, wt.DWORD, wt.DWORD, wt.HANDLE]
    k.DeviceIoControl.argtypes = [wt.HANDLE, wt.DWORD, ctypes.c_void_p, wt.DWORD, ctypes.c_void_p, wt.DWORD,
                                  ctypes.POINTER(wt.DWORD), ctypes.c_void_p]
    k.CloseHandle.argtypes = [wt.HANDLE]
    os.makedirs(link)
    # GENERIC_WRITE, OPEN_EXISTING, FILE_FLAG_OPEN_REPARSE_POINT | FILE_FLAG_BACKUP_SEMANTICS
    h = k.CreateFileW(link, 0x40000000, 0, None, 3, 0x00200000 | 0x02000000, None)
    if h is None or h == wt.HANDLE(-1).value:
        return False
    try:
        s = destino_nt.encode('utf-16-le')
        datos = struct.pack('<HHHH', 0, len(s), len(s) + 2, 0) + s + b'\0\0' + b'\0\0'
        buf = struct.pack('<IHH', 0xA0000003, len(datos), 0) + datos  # IO_REPARSE_TAG_MOUNT_POINT
        ret = wt.DWORD(0)
        ok = k.DeviceIoControl(h, 0x000900A4, buf, len(buf), None, 0, ctypes.byref(ret), None)
    finally:
        k.CloseHandle(h)
    return bool(ok) and os.path.lexists(link)


def junta(carpeta, nombre):
    """La ruta de un nombre en su carpeta, como la compondria un agente.
    Una carpeta que acaba en ':' (una unidad sin su barra: para Windows es
    la carpeta ACTUAL de esa unidad) no se arregla aqui: es la regresion que
    vigila test_raiz_unidad (GUARD-021), y poner la barra por el servidor la
    tapaba (revisor de baterias de la 1.15.0). Se dice."""
    if carpeta.endswith(':'):
        raise AssertionError('dir de una unidad SIN barra (la carpeta actual para Windows): %r' % carpeta)
    return carpeta + nombre if carpeta.endswith('\\') else carpeta + '\\' + nombre


def ficheros(t, campo='folders', hijos='files'):
    """EL lector de una lista de ficheros del servidor (su organizador,
    Lsp.Listas.TListaDeFicheros, 1.15.0): folders = [{dir, files = [{name,
    ...}]}], la carpeta una vez. Devuelve las entradas planas, cada una con
    su 'path' (dir + name) y sus campos; las de una lista de nombres sueltos
    (dirs = ["c000", ...]) salen como {'path', 'name'}. Las baterias leen
    la forma por aqui, nunca a mano: si cambia, cambia en un sitio. t: el
    texto de la tool o su JSON ya leido.
    ESTRICTO con la forma: un grupo sin dir o sin su lista, o una entrada que
    ya trae su propia ruta (path/dir, que el organizador quita), es un
    AssertionError y la bateria sale roja. Aplanando a ciegas, el path del
    lector pisaba el que el servidor siguiera mandando y ninguna bateria lo
    veia (revisor de baterias de la 1.15.0, con dos mutantes que pasaban)."""
    j = como_json(t) if isinstance(t, str) else (t or {})
    out = []
    for g in j.get(campo) or []:
        if not isinstance(g, dict) or 'dir' not in g or not isinstance(g.get(hijos), list):
            raise AssertionError('%s: un grupo sin la forma {dir, %s = [...]}: %r' % (campo, hijos, g))
        for e in g[hijos]:
            if isinstance(e, str):
                out.append({'path': junta(g['dir'], e), 'name': e})
            else:
                if 'path' in e or 'dir' in e:
                    raise AssertionError('%s: una entrada trae su propia ruta, que el organizador '
                                         'quita: %r' % (campo, e))
                out.append(dict(e, path=junta(g['dir'], e.get('name', ''))))
    return out


def unicos(t, campo='folders', hijos='files'):
    """True si la lista agrupada nombra cada carpeta UNA vez y, dentro de
    cada una, cada fichero una vez: la promesa del organizador. Aplanando
    con ficheros() o aciertos() un fichero repetido no se ve (revisor de
    baterias de la 1.15.0: rename anade la fila de la definicion al final)."""
    j = como_json(t) if isinstance(t, str) else (t or {})
    grupos = j.get(campo) or []
    dirs = [g.get('dir', '').lower() for g in grupos]
    if len(dirs) != len(set(dirs)):
        return False
    for g in grupos:
        nombres = [(e if isinstance(e, str) else e.get('name', '')).lower() for e in g.get(hijos) or []]
        if len(nombres) != len(set(nombres)):
            return False
    return True


def aciertos(t, campo='folders'):
    """Los aciertos de una lista agrupada por carpeta y fichero (folders =
    [{dir, files = [{name, hits}]}]), planos y cada uno con su path: los de
    delphi_search (por fichero desde la 1.13.0), y desde la 1.15.0 tambien
    los usos de delphi_references (campo confirmed, unverified, mentions,
    rejected) y los cambios de delphi_rename_symbol (changes, unverified,
    lookalikes). EL lector de esa forma para las baterias, encima de
    ficheros(). t: el texto de la tool o su JSON ya leido. Igual de estricto:
    un acierto con su propia ruta es un AssertionError."""
    out = []
    for f in ficheros(t, campo):
        for h in f.get('hits', []):
            if 'path' in h or 'dir' in h:
                raise AssertionError('%s: un acierto trae su propia ruta, que el organizador '
                                     'quita: %r' % (campo, h))
            out.append(dict(h, path=f['path']))
    return out


# ---------------------------------------------------------------- stdio

class Stdio:
    """Un servidor en modo terminal stdio, como lo lanza un cliente local.

    args: argumentos del exe (--readonly...). t: el plazo por defecto de cada
    peticion de ESTE cliente. protocolo: el protocolVersion que se presenta.
    lee_stderr: el log del servidor (stderr en modo terminal) se recoge en
    self.errores -una tuberia que nadie lee acaba bloqueando al servidor-;
    entero solo tras cierra(), que espera al hilo que lo lee.
    respaldo_json: ver texto(). self.init es la respuesta del initialize."""

    def __init__(self, exe, env=None, nombre='bateria', cwd=None, stderr=subprocess.DEVNULL,
                 inicializa=True, args=(), t=120, protocolo=None, lee_stderr=False,
                 respaldo_json=False):
        self.t = t
        self.protocolo = protocolo or PROTOCOLO
        self.respaldo_json = respaldo_json
        self.errores = []
        # con un paclient de mentira, su registro (MCP_STUB_LOG): lo que se le pidio de verdad (corrio_negada)
        if env and env.get('DELPHI_MCP_PACLIENT') and not env.get('MCP_STUB_LOG'):
            env = dict(env, MCP_STUB_LOG=os.path.join(os.path.dirname(os.path.abspath(exe)), 'paclient-stub.log'))
        self.stub_log = (env or {}).get('MCP_STUB_LOG')
        self.p = subprocess.Popen([exe] + list(args), env=env, cwd=cwd, stdin=subprocess.PIPE,
                                  stdout=subprocess.PIPE,
                                  stderr=subprocess.PIPE if lee_stderr else stderr,
                                  text=True, encoding='utf-8', errors='replace')
        self.q = queue.Queue()
        self.rid = 10
        self._lock = threading.Lock()
        self.init = None
        threading.Thread(target=self._lee, daemon=True).start()
        self._hilo_err = None
        if lee_stderr:
            self._hilo_err = threading.Thread(target=self._lee_stderr, daemon=True)
            self._hilo_err.start()
        if inicializa:
            self.inicializa(nombre)

    def _lee(self):
        for line in self.p.stdout:
            line = line.strip()
            if line:
                self.q.put(line)

    def _lee_stderr(self):
        for line in self.p.stderr:
            self.errores.append(line.rstrip('\r\n'))

    def send(self, o):
        self.p.stdin.write((o if isinstance(o, str) else json.dumps(o)) + '\n')
        self.p.stdin.flush()

    def recv(self, rid, t=None):
        dl = time.time() + (self.t if t is None else t)
        while time.time() < dl:
            try:
                line = self.q.get(timeout=1)
            except queue.Empty:
                continue
            try:
                m = json.loads(line)
            except Exception:
                continue
            if m.get('id') == rid:
                return m
        return None

    def moderna(self, method, params=None, nombre='bateria', version=PROTOCOLO_MODERNO, capacidades=True, t=None):
        """Una peticion del protocolo moderno por stdio: el mensaje de respuesta."""
        return self.request(method, params_modernos(params, nombre, version, capacidades), t)

    def inicializa(self, nombre='bateria', capacidades=None):
        self.send({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {
            "protocolVersion": self.protocolo, "capabilities": capacidades or {},
            "clientInfo": {"name": nombre, "version": "1"}}})
        self.init = self.recv(1)
        self.send({"jsonrpc": "2.0", "method": "notifications/initialized"})
        return self.init

    def request(self, method, params=None, t=None):
        """Una peticion cualquiera; devuelve el mensaje de respuesta o None.
        Cada peticion lleva y espera SU id; pero la cola es una, asi que para
        rafagas desde varios hilos, un Stdio por hilo."""
        with self._lock:
            self.rid += 1
            rid = self.rid
        o = {"jsonrpc": "2.0", "id": rid, "method": method}
        if params is not None:
            o['params'] = params
        self.send(o)
        return self.recv(rid, t)

    def call_msg(self, name, args, t=None):
        return self.request('tools/call', {"name": name, "arguments": args}, t)

    def call(self, name, args, t=None):
        """El texto de la tool (ver texto()); si la nego porque la tabla del
        disenador se esta generando, otra vez (mientras_se_genera)."""
        if name == 'delphi_desktop' and self.stub_log:
            antes = trabajos_del_stub(self.stub_log)
            r = tras_la_llamada(name, args, texto(self.call_msg(name, args, t), self.respaldo_json))
            corrio_negada(args, r, trabajos_del_stub(self.stub_log) - antes)
            return r
        return tras_la_llamada(name, args, mientras_se_genera(lambda: texto(self.call_msg(name, args, t),
                                                                             self.respaldo_json)))

    def cierra(self, t=20):
        """Fin de stdin = el cliente se fue: salida LIMPIA; si no sale, se mata
        y se recoge lo que deje (mata_y_recoge)."""
        try:
            self.p.stdin.close()
        except Exception:
            pass
        try:
            self.p.wait(t)
        except subprocess.TimeoutExpired:
            mata_y_recoge(self.p)
        if self._hilo_err:
            # el stderr ENTERO antes de que la bateria lo lea: con carga el hilo
            # iba por detras del initialize y un check leyo [] (run_all del
            # 7-oct-2026, test_readonly_rutas_83)
            self._hilo_err.join(10)

    def mata(self):
        """Como cierra: un servidor de bateria se PARA (fin de stdin), no se
        mata - matado con kill() dejaba sus 3 atomos globales (medido el
        19-oct-2026 en designer y preview: ver ServidorHttp); el kill, solo si
        no sale en 15 s, y entonces se recoge lo que deja. Y a que muera: el
        borrado de su carpeta justo detras (el atexit de una bateria) fallaba
        con el exe aun abierto (segunda revision de la 1.17.0). Los 62 sitios
        de tests/ que llaman a mata() no cambian."""
        try:
            self.cierra(15)
        except Exception:
            pass


# ---------------------------------------------------------------- http

ACCEPT_STREAMABLE = 'application/json, text/event-stream'


def post(url, body, token=None, sid=None, accept=ACCEPT_STREAMABLE, t=120, cabeceras=None):
    """POST crudo a url: (status, cabeceras, texto). Un 4xx/5xx NO lanza: es
    una respuesta mas que la bateria mira. accept es lo que pide un cliente
    streamable-HTTP; una bateria que prueba el JSON a secas pasa el suyo."""
    h = {'Content-Type': 'application/json', 'Accept': accept}
    if token:
        h['Authorization'] = 'Bearer ' + token
    if sid:
        h['Mcp-Session-Id'] = sid
    if cabeceras:
        h.update(cabeceras)
    data = body if isinstance(body, (bytes, str)) else json.dumps(body)
    if isinstance(data, str):
        data = data.encode('utf-8')
    req = urllib.request.Request(url, data=data, headers=h, method='POST')
    try:
        with urllib.request.urlopen(req, timeout=t) as r:
            return r.status, r.headers, r.read().decode('utf-8', 'replace')
    except urllib.error.HTTPError as e:
        return e.code, e.headers, e.read().decode('utf-8', 'replace')


# El sid por defecto de una llamada: la sesion PROPIA del cliente. Un sid
# vacio pasado a proposito (el session() de otro agente que fallo) no cae en
# silencio a la ultima sesion de este cliente -esa llamada hablaria como otro
# agente-: lanza. Visto al pasar test_identity/test_round15 (26-sep).
PROPIA = object()


class Http:
    """Cliente Streamable HTTP contra http://127.0.0.1:<puerto>/mcp.

    t: plazo por defecto de cada peticion de ESTE cliente. protocolo: el
    protocolVersion que se presenta. respaldo_json: ver texto(). self.init
    es la respuesta del initialize (session()). sid=... en una llamada usa
    otra sesion solo para esa llamada."""

    def __init__(self, puerto, token=None, ruta='/mcp', host='127.0.0.1', t=120,
                 protocolo=None, respaldo_json=False):
        self.url = 'http://%s:%d%s' % (host, puerto, ruta)
        self.token = token
        self.sid = None
        self.rid = 100
        self.t = t
        self.protocolo = protocolo or PROTOCOLO
        self.respaldo_json = respaldo_json
        self.init = None
        self._lock = threading.Lock()

    def _sid(self, sid):
        if sid is PROPIA:
            return self.sid
        if not sid:
            raise RuntimeError('sid vacio: el session() de ese agente no dio sesion')
        return sid

    def post(self, body, sid=PROPIA, token=None, t=None, cabeceras=None, accept=ACCEPT_STREAMABLE):
        """POST crudo a este servidor (ver post()); el token y la sesion de
        este cliente salvo que se pasen otros."""
        return post(self.url, body, self.token if token is None else token,
                    self._sid(sid), accept, self.t if t is None else t, cabeceras)

    @staticmethod
    def mensajes(raw):
        """Los mensajes JSON-RPC de una respuesta (SSE 'data:' o JSON suelto)."""
        msgs = []
        for l in raw.splitlines():
            if l.startswith('data:'):
                try:
                    msgs.append(json.loads(l[5:].strip()))
                except Exception:
                    pass
        if not msgs:
            try:
                v = json.loads(raw)
                msgs = v if isinstance(v, list) else [v]
            except Exception:
                pass
        return msgs

    def rpc(self, body, sid=PROPIA, t=None):
        """(mensajes, session-id) como las baterias de siempre."""
        st, h, raw = self.post(body, sid, t=t)
        return self.mensajes(raw), (h.get('Mcp-Session-Id') if h else None)

    def session(self, nombre='bateria', capacidades=None):
        """initialize + initialized; deja el session-id puesto y lo devuelve
        (la respuesta del initialize queda en self.init)."""
        self.sid = None
        msgs, sid = self.rpc({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {
            "protocolVersion": self.protocolo, "capabilities": capacidades or {},
            "clientInfo": {"name": nombre, "version": "1"}}})
        self.init = next((m for m in msgs if m.get('id') == 1), None)
        self.sid = sid
        self.rpc({"jsonrpc": "2.0", "method": "notifications/initialized"})
        return sid

    def request(self, method, params=None, t=None, sid=PROPIA):
        """Seguro entre hilos: cada peticion lleva y busca SU id."""
        with self._lock:
            self.rid += 1
            rid = self.rid
        o = {"jsonrpc": "2.0", "id": rid, "method": method}
        if params is not None:
            o['params'] = params
        st, _, raw = self.post(o, sid=sid, t=t)
        for m in self.mensajes(raw):
            if m.get('id') == rid:
                return m
        # un 4xx/5xx sin respuesta JSON-RPC (el 401 de un token que no vale, o
        # el de un workspace CERRADO) no es un timeout: se dice lo que contesto.
        # Salia '(timeout)' al instante y una bateria pasaba apoyada en eso (V1
        # de test_sitio_virtual_1182; J7 del revisor de cierre de la 1.18.2)
        if isinstance(st, int) and st >= 400:
            return {'error': {'httpStatus': st, 'body': raw[:300]}}
        return None

    def moderna(self, method, params=None, nombre='bateria', version=PROTOCOLO_MODERNO, capacidades=True,
                sin=(), cabeceras=None, sid=None, t=None):
        """Una peticion del protocolo moderno, sin sesion: (status, cabeceras, mensaje).
        sin: las cabeceras que no se mandan; cabeceras: las que se cambian o se anaden."""
        with self._lock:
            self.rid += 1
            rid = self.rid
        p = params_modernos(params, nombre, version, capacidades)
        h = {'MCP-Protocol-Version': version or PROTOCOLO_MODERNO, 'Mcp-Method': method}
        destino = p.get('name', p.get('uri'))
        if method in ('tools/call', 'resources/read', 'prompts/get') and destino:
            h['Mcp-Name'] = destino
        h.update(cabeceras or {})
        for c in sin:
            h.pop(c, None)
        st, hs, raw = post(self.url, {'jsonrpc': '2.0', 'id': rid, 'method': method, 'params': p}, self.token,
                           sid, ACCEPT_STREAMABLE, self.t if t is None else t, h)
        return st, hs, next((m for m in self.mensajes(raw) if m.get('id') == rid), None)

    def call_msg(self, name, args, t=None, sid=PROPIA):
        return self.request('tools/call', {"name": name, "arguments": args}, t, sid)

    def call(self, name, args, t=None, sid=PROPIA):
        return tras_la_llamada(name, args, mientras_se_genera(lambda: texto(self.call_msg(name, args, t, sid),
                                                                             self.respaldo_json)))

    def toolnames(self, sid=PROPIA):
        m = self.request('tools/list', sid=sid)
        return {x['name'] for x in ((m or {}).get('result') or {}).get('tools', [])}


# ---------------------------------------------------------------- atomos

# La forma de los atomos del RTL de Delphi en la tabla global de la sesion
# (Lsp.AtomosRtl es su casa en el servidor; esta es la del arnes, para MEDIR):
# Vcl.Controls 'Delphi<pid>' y 'ControlOfs<HInstance><tid>', Vcl.Dialogs
# 'WndProcPtr<HInstance><tid>', FMX.Platform.Win 'FIREMONKEY<pid>_<tid>'. Un
# proceso muerto sin finalizar los deja; llena la tabla (16384), Windows no
# arranca ningun proceso mas (0xC0000142; medido el 18-oct-2026).
_ATOMO_RTL = re.compile(r'^(?:(ControlOfs|WndProcPtr)[0-9A-F]+?([0-9A-F]{8})|(FIREMONKEY)([0-9A-F]{8})_([0-9A-F]{8})|(Delphi)([0-9A-F]{8}))$')


def _vivo(abre, derecho, ident, codigo_de):
    """vivo = existe Y no ha terminado (un muerto EXISTE mientras alguien tenga
    un handle, y su id no se reutiliza mientras exista: Lsp.AtomosRtl igual)"""
    h = abre(derecho, False, ident)
    if h:
        c = ctypes.c_uint32(0)
        vivo = bool(codigo_de(h, ctypes.byref(c))) and c.value == 259  # STILL_ACTIVE
        ctypes.windll.kernel32.CloseHandle(h)
        return vivo
    return ctypes.get_last_error() != 87  # 87 = no hay nada con ese id; otro error = lo hay


def atomos_rtl():
    """Los atomos del RTL que hay ahora en la tabla global: [(nombre, vivo)],
    vivo = su hilo o su proceso existen (un id reutilizado cuenta como vivo)."""
    k32 = ctypes.WinDLL('kernel32', use_last_error=True)
    k32.GlobalGetAtomNameW.argtypes = [ctypes.c_uint16, ctypes.c_wchar_p, ctypes.c_int]
    k32.OpenThread.restype = k32.OpenProcess.restype = ctypes.c_void_p
    k32.GetExitCodeThread.argtypes = k32.GetExitCodeProcess.argtypes = [ctypes.c_void_p, ctypes.POINTER(ctypes.c_uint32)]
    buf = ctypes.create_unicode_buffer(512)
    res = []
    for a in range(0xC000, 0x10000):
        if not k32.GlobalGetAtomNameW(a, buf, 512):
            continue
        m = _ATOMO_RTL.match(buf.value)
        if not m:
            continue
        if m.group(1):
            vivo = _vivo(k32.OpenThread, 0x0800, int(m.group(2), 16), k32.GetExitCodeThread)
        elif m.group(3):
            vivo = (_vivo(k32.OpenProcess, 0x1000, int(m.group(4), 16), k32.GetExitCodeProcess) or
                    _vivo(k32.OpenThread, 0x0800, int(m.group(5), 16), k32.GetExitCodeThread))
        else:
            vivo = _vivo(k32.OpenProcess, 0x1000, int(m.group(7), 16), k32.GetExitCodeProcess)
        res.append((buf.value, vivo))
    return res


def atomos_rtl_nombres():
    """Los nombres de los atomos del RTL que hay ahora: la foto de ANTES."""
    return {n for n, _v in atomos_rtl()}


def atomos_rtl_dejados(antes):
    """Los atomos del RTL de procesos muertos que NO estaban en la foto de
    antes: lo que dejo lo que corrio entre medias (una suite, una bateria).
    Por nombres nuevos y no por la cuenta: un atomo viejo cuyo id reutilizado
    era de un hilo vivo pasa a 'muerto' en cuanto ese hilo acaba, y la cuenta
    subia sin fuga ninguna (medido el 19-oct-2026, con restos en la tabla)."""
    return [n for n, vivo in atomos_rtl() if not vivo and n not in antes]


class VigiaDeAjenos:
    """QUIEN deja cada atomo del RTL mientras corre una suite: lo suyo (lo que desciende de RAIZ) o un programa de
    FUERA. La tabla es de toda la sesion de Windows, y la puerta de la 1.37 salio roja dos veces con 0 fallos por
    programas VCL de otros: el IDE al cerrarse (deja 5, tambien cerrado bien) y los de otra sesion que compilaba y
    mataba pruebas suyas (22-dic-2026).

    Se mira en VIVO, cada CADA segundos: el atomo, su proceso (por el pid de su nombre o el de su hilo) y de quien
    desciende. Lo que habia al empezar y no es RAIZ es de fuera; uno nuevo, de quien sea su padre. En la DUDA es
    nuestro: un padre que no se vio, o un proceso que nacio y murio entre dos miradas (con su atomo ya huerfano), se
    cuenta como de la suite. Solo se perdona lo que se vio."""

    def __init__(self, raiz=None, cada=0.3):
        self.raiz = raiz or os.getpid()
        self.cada = cada
        self.ajeno = {}      # pid -> True | False (lo ultimo que se supo de ese pid)
        self.de_fuera = {}   # atomo -> nombre del exe de fuera que lo tenia
        self._foto = {}
        self._fin = threading.Event()
        self._mira(primera=True)
        self._hilo = threading.Thread(target=self._corre, daemon=True)
        self._hilo.start()

    def _corre(self):
        while not self._fin.wait(self.cada):
            try:
                self._mira()
            except Exception:
                pass  # una mirada perdida solo hace que se perdone menos

    def _es_ajeno(self, pid, foto, primera):
        if pid == self.raiz:
            return False
        padre = foto[pid][0]
        if primera:
            # la cadena hasta la raiz, en la misma foto (y sin dar vueltas: un ppid puede ser de otro)
            vistos = set()
            while padre in foto and padre not in vistos:
                if padre == self.raiz:
                    return False
                vistos.add(padre)
                padre = foto[padre][0]
            return True
        # (el padre, por lo ULTIMO que se supo de el, aunque haya muerto; sin saberlo, nuestro)
        return False if padre == self.raiz else self.ajeno.get(padre, False)

    def _mira(self, primera=False):
        foto = foto_de_procesos()
        # los padres antes que los hijos: en una mirada pueden haber nacido los dos
        nuevos = [p for p in foto if p not in self._foto]
        while nuevos:
            listos = [p for p in nuevos if primera or foto[p][0] not in nuevos or foto[p][0] == p] or nuevos
            for p in listos:
                self.ajeno[p] = self._es_ajeno(p, foto, primera)
            nuevos = [p for p in nuevos if p not in listos]
        self._foto = foto
        for n, vivo in atomos_rtl():
            pid = vivo and _dueno_del_atomo(n)
            if pid and pid in foto:
                if self.ajeno.get(pid):
                    self.de_fuera[n] = foto[pid][1]
                else:
                    self.de_fuera.pop(n, None)

    def solo_nuestros(self, atomos):
        """Los de ATOMOS que no se vio que fueran de fuera."""
        return [n for n in atomos if n not in self.de_fuera]

    def para(self):
        self._fin.set()
        self._hilo.join(5)


def _dueno_del_atomo(nombre):
    """El pid del proceso que tiene ese atomo del RTL: el de su nombre, o el de su hilo (0 si ya no hay)."""
    m = _ATOMO_RTL.match(nombre)
    if not m or m.group(3) or m.group(6):
        return int((m.group(4) or m.group(7)), 16) if m else 0
    k32 = ctypes.WinDLL('kernel32', use_last_error=True)
    k32.OpenThread.restype = ctypes.c_void_p
    k32.GetProcessIdOfThread.argtypes = k32.CloseHandle.argtypes = [ctypes.c_void_p]
    h = k32.OpenThread(0x0800, False, int(m.group(2), 16))  # THREAD_QUERY_LIMITED_INFORMATION
    if not h:
        return 0
    try:
        return k32.GetProcessIdOfThread(h)
    finally:
        k32.CloseHandle(h)


def es_atomo_de(nombre, pid, tid):
    """True si el atomo del RTL NOMBRE es del proceso pid de hilo principal tid: por su
    nombre exacto (Delphi<pid>, FIREMONKEY<pid>_ de fmx<nnn>.bpl) o, los de ControlOfs/
    WndProcPtr<HInstance><tid>, por el tid del final. LA regla del arnes, la de
    Lsp.AtomosRtl (Borra) en el servidor: atomos_rtl_recoge la usa, y estaba copiada en
    test_hijo_sin_finalizar_1212."""
    m = _ATOMO_RTL.match(nombre)
    return bool(m) and (nombre == 'Delphi%08X' % pid or nombre.startswith('FIREMONKEY%08X_' % pid) or
                        (bool(m.group(1)) and bool(tid) and m.group(2) == '%08X' % tid))


def atomos_rtl_recoge(pid, tid):
    """Lo que matamos, lo limpiamos, tambien el arnes (Lsp.AtomosRtl lo hace
    en el servidor): los atomos del RTL que dejo un proceso MUERTO de pid y
    hilo principal tid - por su nombre exacto (Delphi<pid>, FIREMONKEY<pid>_)
    o por el tid del final (ControlOfs/WndProcPtr<HInstance><tid>) -, y solo
    si ese proceso y ese hilo han terminado (existir no basta): un id
    reutilizado por un vivo se respeta. Cuantos borro."""
    k32 = ctypes.WinDLL('kernel32', use_last_error=True)
    k32.OpenThread.restype = k32.OpenProcess.restype = ctypes.c_void_p
    k32.GetExitCodeThread.argtypes = k32.GetExitCodeProcess.argtypes = [ctypes.c_void_p, ctypes.POINTER(ctypes.c_uint32)]
    k32.GlobalFindAtomW.argtypes = [ctypes.c_wchar_p]
    if _vivo(k32.OpenProcess, 0x1000, pid, k32.GetExitCodeProcess):
        return 0
    if tid and _vivo(k32.OpenThread, 0x0800, tid, k32.GetExitCodeThread):
        return 0
    borrados = 0
    for nombre, _v in atomos_rtl():
        if not es_atomo_de(nombre, pid, tid):
            continue
        a = k32.GlobalFindAtomW(nombre)
        # GlobalDeleteAtom devuelve 0 si quito una referencia (dos muertos con la
        # misma cadena son dos referencias) y el atomo si no
        while a and k32.GlobalDeleteAtom(a) == 0:
            borrados += 1
            a = k32.GlobalFindAtomW(nombre)
    return borrados


def mata_y_recoge(p, t=15):
    """El kill de verdad de un servidor de bateria que no ha salido solo, y lo
    que deja: su hilo principal se mide ANTES (muerto ya no se ve), se espera
    a que mueran los dos y se recogen sus atomos del RTL (atomos_rtl_recoge). El
    hilo tambien: el proceso se senala antes, y unos ms el hilo contesta que
    sigue y no se recogia nada (medido el 30-dic-2026)."""
    if p.poll() is not None:
        return
    tid = hilo_principal(p.pid)
    k32 = ctypes.WinDLL('kernel32', use_last_error=True)
    k32.OpenThread.restype = ctypes.c_void_p
    k32.WaitForSingleObject.argtypes = [ctypes.c_void_p, ctypes.c_uint32]
    k32.CloseHandle.argtypes = [ctypes.c_void_p]
    hilo = k32.OpenThread(0x00100000, False, tid) if tid else None  # SYNCHRONIZE
    try:
        # el kill de Popen, el de VERDAD: el de ServidorHttp es la parada suave,
        # que vuelve aqui si no sale, y sin consola (el CTRL_BREAK no le llega)
        # se llamaban el uno al otro 15 s por vuelta: test_handles_heredados
        # colgo el release_check 52 minutos (medido el 19-oct-2026)
        subprocess.Popen.kill(p)
        p.wait(t)
        if hilo:
            k32.WaitForSingleObject(hilo, 10000)
    except Exception:
        pass
    if hilo:
        k32.CloseHandle(hilo)
    atomos_rtl_recoge(p.pid, tid)


def hilo_principal(pid):
    """El id del hilo principal de un proceso vivo (el primero de los suyos en
    la foto de Toolhelp), o 0: el que llevan sus atomos del RTL."""
    k32 = ctypes.WinDLL('kernel32', use_last_error=True)

    class THREADENTRY32(ctypes.Structure):
        _fields_ = [('dwSize', ctypes.c_uint32), ('cntUsage', ctypes.c_uint32), ('th32ThreadID', ctypes.c_uint32),
                    ('th32OwnerProcessID', ctypes.c_uint32), ('tpBasePri', ctypes.c_int32),
                    ('tpDeltaPri', ctypes.c_int32), ('dwFlags', ctypes.c_uint32)]
    k32.CreateToolhelp32Snapshot.restype = ctypes.c_void_p
    k32.Thread32First.argtypes = k32.Thread32Next.argtypes = [ctypes.c_void_p, ctypes.POINTER(THREADENTRY32)]
    snap = k32.CreateToolhelp32Snapshot(0x4, 0)  # TH32CS_SNAPTHREAD
    if not snap or snap == ctypes.c_void_p(-1).value:
        return 0
    try:
        e = THREADENTRY32()
        e.dwSize = ctypes.sizeof(e)
        ok = k32.Thread32First(snap, ctypes.byref(e))
        while ok:
            if e.th32OwnerProcessID == pid:
                return e.th32ThreadID
            ok = k32.Thread32Next(snap, ctypes.byref(e))
    finally:
        k32.CloseHandle(snap)
    return 0


# ---------------------------------------------------------------- escritorio

class VigilanteDeEscritorio:
    """Lo que un renderizador deja ver en el escritorio del servidor, que
    ninguna bateria miraba (produccion es un servicio sin escritorio y las
    baterias leen respuestas): cada 100 ms, las ventanas VISIBLES de los
    DelphiFormRender* que son de aplicacion (WS_EX_APPWINDOW: salen en la
    barra), sus cuadros de dialogo (clase #32770: un MessageBox modal que
    ademas los deja colgados hasta el plazo) y si uno tiene el primer plano
    (roba el foco). Medido el 18/19-oct-2026 en el escritorio de David
    durante el corpus: siete "Delphiformrenderfmx" en la barra, cuadros de
    FireDAC y el foco perdido; solo lo vio una persona delante del monitor."""

    def __init__(self):
        self.ventanas = self.cuadros = self.foco = self.muestras = 0
        self.detalles = {}  # hwnd -> quien era (resumen)
        self._parar = False
        self._hilo = None

    def arranca(self):
        self._hilo = threading.Thread(target=self._vigila, daemon=True)
        self._hilo.start()
        return self

    def para(self):
        self._parar = True
        if self._hilo:
            self._hilo.join(2)
        return self

    def resumen(self):
        """Las cuentas y, de cada ventana vista, quien era: exe, clase, titulo,
        estilo extendido, el hilo que la creo y si es el principal. El release
        check del 19-oct-2026 vio 2 muestras con ventana en la barra que ni el
        corpus solo ni con carga reprodujeron: la siguiente se explica sola."""
        return 'ventanas de aplicacion visibles %d, cuadros %d, muestras con el foco %d (de %d)%s' % (
            self.ventanas, self.cuadros, self.foco, self.muestras,
            ''.join('\n    %s' % d for d in list(self.detalles.values())[:6]))

    def _vigila(self):
        u32 = ctypes.WinDLL('user32', use_last_error=True)
        k32 = ctypes.WinDLL('kernel32', use_last_error=True)
        PROC = ctypes.WINFUNCTYPE(ctypes.c_int, ctypes.c_void_p, ctypes.c_void_p)
        u32.EnumWindows.argtypes = [PROC, ctypes.c_void_p]
        u32.GetWindowThreadProcessId.argtypes = [ctypes.c_void_p, ctypes.POINTER(ctypes.c_uint32)]
        u32.GetForegroundWindow.restype = ctypes.c_void_p
        u32.IsWindowVisible.argtypes = u32.GetWindowTextLengthW.argtypes = [ctypes.c_void_p]
        u32.GetClassNameW.argtypes = [ctypes.c_void_p, ctypes.c_wchar_p, ctypes.c_int]
        u32.GetWindowLongW.argtypes = [ctypes.c_void_p, ctypes.c_int]
        k32.OpenProcess.restype = ctypes.c_void_p
        k32.QueryFullProcessImageNameW.argtypes = [ctypes.c_void_p, ctypes.c_uint32, ctypes.c_wchar_p,
                                                   ctypes.POINTER(ctypes.c_uint32)]
        u32.GetWindowTextW.argtypes = [ctypes.c_void_p, ctypes.c_wchar_p, ctypes.c_int]

        def apunta(hwnd, pid, tid, cls):
            if hwnd in self.detalles:
                return
            tit = ctypes.create_unicode_buffer(128)
            u32.GetWindowTextW(hwnd, tit, 128)
            self.detalles[hwnd] = dict(
                muestra=self.muestras, exe=nombre_de(pid), pid=pid, clase=cls, titulo=tit.value, hilo=tid,
                es_principal=(tid == hilo_principal(pid)),
                ex='%08X' % (u32.GetWindowLongW(hwnd, -20) & 0xFFFFFFFF))

        def nombre_de(pid):
            # El exe se pregunta CADA vez, nunca por una cache por pid: Windows
            # reutiliza los pid, y el nombre de un renderizador muerto se le
            # colgaba al proceso que heredaba su numero. Release check del
            # 31-oct-2026: MuestrasEstilos.exe (un FMX ajeno, en marcha dos
            # minutos con el pid de un renderizador anterior) conto 1087
            # muestras como ventana del renderizador; lo delato su titulo, que
            # CreateAppHandle compone con el nombre del exe. Solo se pregunta
            # por las ventanas VISIBLES y por la del primer plano: pocas.
            n = ''
            h = k32.OpenProcess(0x1000, False, pid)
            if h:
                b = ctypes.create_unicode_buffer(1024)
                s = ctypes.c_uint32(1024)
                if k32.QueryFullProcessImageNameW(h, 0, b, ctypes.byref(s)):
                    n = os.path.basename(b.value)
                k32.CloseHandle(h)
            return n

        def de_render(pid):
            return nombre_de(pid).lower().startswith('delphiformrender')

        def cb(hwnd, _lp):
            pid = ctypes.c_uint32()
            tid = u32.GetWindowThreadProcessId(hwnd, ctypes.byref(pid))
            if u32.IsWindowVisible(hwnd) and de_render(pid.value):
                cls = ctypes.create_unicode_buffer(64)
                u32.GetClassNameW(hwnd, cls, 64)
                if cls.value == '#32770':
                    self.cuadros += 1
                    apunta(hwnd, pid.value, tid, cls.value)
                elif u32.GetWindowLongW(hwnd, -20) & 0x40000:
                    self.ventanas += 1
                    apunta(hwnd, pid.value, tid, cls.value)
            return 1
        f = PROC(cb)
        while not self._parar:
            u32.EnumWindows(f, None)
            fg = ctypes.c_uint32()
            u32.GetWindowThreadProcessId(u32.GetForegroundWindow(), ctypes.byref(fg))
            if de_render(fg.value):
                self.foco += 1
            self.muestras += 1
            time.sleep(0.1)


def en_paralelo(puerto, token, tool, lista, hilos=None, t=120, nombre='paralelo'):
    """UNA tool sobre muchos argumentos a la vez, por HTTP: un cliente y una
    sesion por hilo, las respuestas (su texto) en el orden de la lista; una
    llamada que revienta (un plazo vencido) vuelve como 'EXCEPCION ...' en su
    sitio, no tumba las demas: la bateria la cuenta como no contestada. hilos:
    por defecto el doble de nucleos, hasta 8 - el lint de un form espera sobre
    todo a que arranque su renderizador (medido el 18-oct-2026 con 96 forms de
    los Samples: 8 hilos en 4 nucleos, 3,1 veces lo de en serie y las mismas
    respuestas)."""
    locales = threading.local()

    def una(args):
        c = getattr(locales, 'c', None)
        if c is None:
            c = locales.c = Http(puerto, token, t=max(t, 120))
            c.session('%s-%d' % (nombre, threading.get_ident()))
        try:
            return c.call(tool, args, t)
        except Exception as e:
            return 'EXCEPCION en %s: %r' % (tool, e)

    if hilos is None:
        hilos = max(2, min(8, 2 * (os.cpu_count() or 1)))
    with concurrent.futures.ThreadPoolExecutor(hilos) as ex:
        return list(ex.map(una, lista))
