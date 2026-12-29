# -*- coding: utf-8 -*-
"""La PUERTA DE ESCRIBIR (bloque de las puertas de la 1.18.0, P3): lo que el
servidor escribe en SUS lugares - la casa: los informes, las caches - pasa por
Lsp.Puertas.EscribeTexto, que pregunta el lugar por su forma larga y sin enlaces
en el camino. Cada caso planta una UNION hacia una victima de FUERA de las
raices: la victima tiene que salir intacta (CLAUDE.md, "Nothing outside the
workspace").

R1 un informe de un agente cuya carpeta (reports\\<workspace>\\<agente>) es una union:
   GUARD-034 ANTES de crear nada, y nada en la victima. El lugar MISMO
   (reports\\) puede ser una union - es decision del operador, como mover la
   cache a otro disco -; lo que no, un enlace DENTRO. (Desde este entorno,
   crear un fichero NUEVO por una union da ERROR_FILE_EXISTS, medido el
   9-oct-2026: la reserva del nombre del binario viejo no llegaba a escribir
   detras; el rojo contra el viejo es que no decia GUARD-034.)
C1 la cache de las tablas del disenador (designer\\) que es una union: la
   generacion falla con su motivo (DSGN-053 con el GUARD-034) y nada en la
   victima (hasta 4f10790 las tablas se escribian detras).
R2 el control: sin la union, el informe se escribe entero, en UTF-8 con BOM.
W3 (S9 del 7-dic-2026) delphi_upload por la union de W1, offset=0: la negativa de
   la puerta de "sustituir un fichero" de los demas escritores (SustitucionDenegada,
   GUARD-037), y nada cambia detras. upload componia su puerta a mano: la negativa
   salia tarde, de la papelera (GUARD-001 envuelto en el fallo de la copia). ROJA
   contra la 1.31.0
W4 (S9b del cierre de la 1.32.0) delphi_package con outfile por esa union: la negativa de colocar antes de
   empaquetar; su intermedio nacia en la carpeta REAL (la victima) y solo la colocacion lo negaba.
W3b lo mismo con offset>0: sin copia de por medio, upload escribia a traves de la
   union (el enlace de vuelta llevaba los bytes al fichero de la raiz). ROJA contra
   la 1.31.0
W2c (A1 del revisor del paisaje de la 1.35) la forma de W2 con una UNION de vuelta y la ruta con BARRA
   FINAL: move y delete negados y la victima sigue con su union (ROJA contra 78a0b9d2 y la 1.34.0: el
   move sacaba la union de la victima); sin la barra, GUARD-038 (control)

Uso:  python tests/python/test_puerta_escribir.py [ruta-de-DelphiLspMcp.exe]
"""
import base64
import os
import threading
import time
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('puerta-escribir')
VICTIMA = mc.carpeta('puerta-escribir-victima')  # FUERA de la raiz del servidor
LOCAL = mc.carpeta('puerta-escribir-local')      # su LOCALAPPDATA: su cache, solo suya
RAIZ_SRV = os.path.join(BASE, 'raiz')
os.makedirs(RAIZ_SRV, exist_ok=True)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'))
SRVDIR = os.path.dirname(EXE)
env = mc.entorno({'DELPHI_MCP_ROOTS': RAIZ_SRV, 'LOCALAPPDATA': LOCAL})


def detras():
    """Lo que haya llegado a la victima."""
    return [os.path.join(r, f) for r, _, fs in os.walk(VICTIMA) for f in fs]


AGENTE = 'por-union'
union_r = mc.buzon(os.path.join(SRVDIR, mc.INFORMES), AGENTE)  # el del proceso local
os.makedirs(os.path.dirname(union_r), exist_ok=True)
union_d = mc.cache_servidor('designer', LOCAL)
os.makedirs(os.path.dirname(union_d), exist_ok=True)
check('R0 la union de reports\\<workspace>\\<agente> se planta', mc.junction(union_r, VICTIMA), union_r)
check('C0 la union de la cache del disenador se planta', mc.junction(union_d, VICTIMA), union_d)
srv = mc.Stdio(EXE, env, nombre='puerta-escribir')
try:
    r = srv.call('delphi_report', {'message': 'por la union', 'kind': 'bug', 'agent': AGENTE})
    check('R1 un informe cuya carpeta es una union: GUARD-034, y nada detras',
          mc.es(r, 'SR_GUARD_FUERA_DE_LUGARES_FMT') and not detras(), (detras(), r[:300]))

    r = mc.espera_info(srv.call, {'command': 'info', 'classname': 'TButton', 'framework': 'vcl'},
                       lambda x: mc.es(x, 'SR_DESIGNER_TABLA_FALLO_FMT'))
    check('C1 la cache de tablas que es una union: la generacion falla con su motivo, y nada detras',
          mc.es(r, 'SR_DESIGNER_TABLA_FALLO_FMT') and mc.es(r, 'SR_GUARD_FUERA_DE_LUGARES_FMT') and not detras(), (detras(), r[:300]))

    # P4-a de la 1.18.0: el ESCRITOR de la jaula juzga tambien DONDE nace su
    # temporal (la carpeta real + el nombre, RutaDelEnlace). Una carpeta de la raiz
    # que es una union a la victima, con un ENLACE DE FICHERO dentro que vuelve a
    # la raiz: la ruta real del fichero esta dentro y pasaba, el temporal nacia en
    # la victima y el renombre dejaba alli lo escrito. Un enlace de fichero pide
    # el privilegio o el modo desarrollador: sin el, no se mide (NOTA)
    _real = os.path.join(RAIZ_SRV, 'real')
    os.makedirs(_real, exist_ok=True)
    _u = os.path.join(_real, 'U.pas')
    open(_u, 'wb').write(b'unit U;\r\ninterface\r\nimplementation\r\nend.\r\n')
    _v = os.path.join(VICTIMA, 'v')
    os.makedirs(_v, exist_ok=True)
    _j = os.path.join(RAIZ_SRV, 'j')
    try:
        os.symlink(_u, os.path.join(_v, 'U.pas'))
        _hay_enlace = True
    except OSError:
        _hay_enlace = False
    _hay_union = _hay_enlace and mc.junction(_j, _v)
    if _hay_union:
        r = srv.call('delphi_edit', {'path': os.path.join(_j, 'U.pas'), 'old': 'interface',
                                     'new': 'interface // por la union'})
        check('W1 un fichero de la raiz por una union afuera con un enlace de vuelta: GUARD-037 y la victima '
              'sigue con su enlace', mc.abre(r, 'SR_SUSTITUCION_CARPETA_REAL_FMT') and
              os.path.islink(os.path.join(_v, 'U.pas')) and
              b'por la union' not in open(_u, 'rb').read(), r[:300])
        # W3/W3b (S9): delphi_upload por la MISMA union, con offset=0 (sustituye) y con offset>0 (continua
        # el fichero): la puerta de "sustituir" de los demas escritores, antes de copiar ni abrir nada
        _antes_u = open(_u, 'rb').read()
        _sube = base64.b64encode(b'SUBIDO POR LA UNION').decode()
        # offset>0 en el FINAL del fichero, el de continuar una subida: uno dentro se niega por otra cosa (UPLOAD-001)
        for _et, _off in (('W3 offset=0', 0), ('W3b offset>0', len(_antes_u))):
            r = srv.call('delphi_upload', {'path': os.path.join(_j, 'U.pas'), 'offset': _off, 'chunkbase64': _sube})
            check('%s: delphi_upload de un fichero de la raiz por una union afuera con un enlace de vuelta da la '
                  'negativa de SustitucionDenegada (%s), y nada cambia: ni el fichero de la raiz ni la victima. '
                  'ROJA contra la 1.31.0' % (_et, mc.id_de('SR_SUSTITUCION_CARPETA_REAL_FMT')),
                  mc.abre(r, 'SR_SUSTITUCION_CARPETA_REAL_FMT') and open(_u, 'rb').read() == _antes_u and
                  os.path.islink(os.path.join(_v, 'U.pas')) and os.listdir(_v) == ['U.pas'], r[:300])
        # W4 (S9b del cierre de la 1.32.0): delphi_package con outfile= por la MISMA union, a un .zip de la raiz
        # (un enlace de fichero de vuelta). Su intermedio nace en la carpeta REAL del destino - la victima - y
        # solo la colocacion final preguntaba la puerta de sustituir: el zip se armaba FUERA de las raices. Ahora
        # la pregunta de colocar va antes de empaquetar (ColocacionDenegada)
        _zip = os.path.join(_real, 'P.zip')
        open(_zip, 'wb').write(b'PK\x05\x06' + b'\x00' * 18)
        # un paquete que tarde en armarse (bytes que no se comprimen): mientras dura la llamada se mira la
        # victima, y lo que aparezca en ella aunque luego se quite es una escritura FUERA de las raices
        _pk = os.path.join(RAIZ_SRV, 'pk')
        os.makedirs(_pk, exist_ok=True)
        for _i in range(150):
            open(os.path.join(_pk, 'a%03d.bin' % _i), 'wb').write(os.urandom(40000))
        try:
            os.symlink(_zip, os.path.join(_v, 'P.zip'))
            _antes_z = open(_zip, 'rb').read()
            _visto, _fin = set(), threading.Event()

            def _vigila():
                while not _fin.is_set():
                    try:
                        _visto.update(os.listdir(_v))
                    except OSError:
                        pass
                    time.sleep(0.002)
            _hilo = threading.Thread(target=_vigila, daemon=True)
            _hilo.start()
            r = srv.call('delphi_package', {'dir': _pk, 'outfile': os.path.join(_j, 'P.zip')}, t=300)
            _fin.set()
            _hilo.join()
            check('W4 delphi_package con outfile por una union afuera con un enlace de vuelta: la negativa de '
                  'colocar ANTES de empaquetar (GUARD-001 de la carpeta), el zip de la raiz igual y NADA en la '
                  'victima en ningun momento (ROJA contra la 1.32.0 de antes: su intermedio nacia en ella)',
                  mc.rechazado(r) and (mc.abre(r, 'SR_JAIL_LINK_FMT') or mc.abre(r, 'SR_SUSTITUCION_CARPETA_REAL_FMT'))
                  and open(_zip, 'rb').read() == _antes_z and _visto <= {'P.zip', 'U.pas'}
                  and sorted(os.listdir(_v)) == ['P.zip', 'U.pas'], (r[:200], sorted(_visto)))
        finally:
            if os.path.lexists(os.path.join(_v, 'P.zip')):
                os.remove(os.path.join(_v, 'P.zip'))  # el enlace, no lo de detras
        mc.borra(_j)
    elif not _hay_enlace:
        print('NOTA W1 (P4-a) no se mide: esta cuenta no puede crear un enlace de FICHERO (privilegio o '
              'modo desarrollador); el caso lo cierra Lsp.Guard.SustitucionDenegada con RutaDelEnlace')
    else:
        check('W1 la union de la prueba se planta', False, _j)
    for _f in (os.path.join(_v, 'U.pas'),):
        if os.path.lexists(_f):
            os.remove(_f)  # el enlace, no lo de detras

    # W2 (revisor 4.8 de la 1.18.0, M2): borrar y mover QUITAN una entrada de su
    # carpeta. La forma de W1 - la carpeta j es una union a la victima con un
    # ENLACE DE FICHERO de vuelta a la raiz -: la ruta real del fichero esta
    # dentro y pasaba, y delete, move y el delete de un changeset quitaban el
    # enlace de la carpeta de FUERA. Ahora GUARD-038 y la victima sigue con su
    # enlace. Sin el privilegio de crear el enlace, no se mide (NOTA)
    _e = os.path.join(_real, 'E.txt')
    open(_e, 'w').write('dentro')
    _ve = os.path.join(_v, 'E.txt')
    try:
        os.symlink(_e, _ve)
        _hay_e = True
    except OSError:
        _hay_e = False
    if _hay_e and mc.junction(_j, _v):
        _por = os.path.join(_j, 'E.txt')
        r1 = srv.call('delphi_delete', {'path': _por})
        r2 = srv.call('delphi_move', {'path': _por, 'dest': os.path.join(RAIZ_SRV, 'movido.txt')})
        _cid = mc.id_changeset(srv.call('delphi_changeset', {'command': 'begin'}))
        rs = srv.call('delphi_changeset', {'command': 'stage', 'id': _cid, 'kind': 'delete', 'path': _por})
        check('W2 delete, move y el delete de un changeset por una union afuera con un enlace de vuelta: '
              'GUARD-038 y la victima sigue con su enlace',
              all(mc.es(x, 'SR_ENTRADA_CARPETA_REAL_FMT') for x in (r1, r2, rs))
              and os.path.islink(_ve) and os.path.exists(_e), (r1[:200], r2[:200], rs[:200]))
        mc.borra(_j)
    elif not _hay_e:
        print('NOTA W2 (M2 de 4.8) no se mide: esta cuenta no puede crear un enlace de FICHERO (privilegio o '
              'modo desarrollador); lo cierra Lsp.Guard.EntradaDenegada con RutaDelEnlace')
    else:
        check('W2 la union de la prueba se planta', False, _j)
    if os.path.lexists(_ve):
        os.remove(_ve)  # el enlace, no lo de detras

    # W2c (A1 del revisor del paisaje de la 1.35, MEDIDO tambien en la 1.34.0): la forma de W2 con un enlace
    # de CARPETA de vuelta (una union: sin privilegio) y la ruta con BARRA FINAL. RutaDelEnlace tomaba la
    # carpeta de 'j\L\' como 'j\L' y juzgaba el DESTINO de L (dentro): delphi_move sacaba L de la victima
    _w = os.path.join(RAIZ_SRV, 'W')
    os.makedirs(_w, exist_ok=True)
    open(os.path.join(_w, 'w.txt'), 'w').write('dentro')
    _vl = os.path.join(_v, 'L')
    _movido = os.path.join(RAIZ_SRV, 'movido-l')
    if mc.junction(_vl, _w) and mc.junction(_j, _v):
        r1 = srv.call('delphi_move', {'path': os.path.join(_j, 'L') + '\\', 'dest': _movido})
        r2 = srv.call('delphi_delete', {'path': os.path.join(_j, 'L') + '\\'})
        r3 = srv.call('delphi_move', {'path': os.path.join(_j, 'L'), 'dest': _movido})
        check('W2c move y delete de una union de vuelta por una union afuera, con BARRA FINAL: negados y la '
              'victima sigue con su union (ROJA contra 78a0b9d2 y la 1.34.0: el move la sacaba); sin la barra, '
              'GUARD-038 (control)',
              mc.es(r1, 'SR_ENTRADA_CARPETA_REAL_FMT') and mc.rechazado(r2)
              and mc.es(r3, 'SR_ENTRADA_CARPETA_REAL_FMT') and os.path.lexists(_vl)
              and not os.path.lexists(_movido) and os.path.exists(os.path.join(_w, 'w.txt')),
              (r1[:200], r2[:200], r3[:200]))
        mc.borra(_j)
    else:
        check('W2c las uniones de la prueba se plantan', False, (_vl, _j))
    for _p in (_movido, _vl):
        if os.path.lexists(_p):
            os.rmdir(_p)  # la union, no lo de detras

    # el control: la misma escritura sin la union
    mc.borra(union_r)
    r = srv.call('delphi_report', {'message': 'sin union: acentuación', 'kind': 'bug', 'title': 'control',
                                   'agent': AGENTE})
    escritos = [os.path.join(union_r, f) for f in os.listdir(union_r)] if os.path.isdir(union_r) else []
    cuerpo = open(escritos[0], 'rb').read() if len(escritos) == 1 else b''
    check('R2 sin la union, el informe se escribe entero en UTF-8 con BOM',
          len(escritos) == 1 and cuerpo.startswith(b'\xef\xbb\xbf') and
          'acentuación' in cuerpo.decode('utf-8-sig'), (r[:200], escritos))
finally:
    srv.cierra()
    # las uniones como uniones: lo de detras no se toca
    mc.borra(union_r)
    mc.borra(union_d)
    mc.borra(BASE)
    mc.borra(LOCAL)
    mc.borra(VICTIMA)
# W2: ...y una RAIZ declarada por una union (decision del operador, como mover la
# cache a otro disco) se sigue escribiendo: la pregunta de P4-a compara la ruta
# REAL de la carpeta con la ruta real de cada raiz. Su primera version la pasaba
# por la puerta de TEXTO, que la compara con la raiz DECLARADA, y negaba todo
# (GUARD-002, medido el 10-oct-2026 con la sonda: crear y editar). El crear, que
# este entorno deja hacer por una union (P3-L4), es el que la mide
BASE2 = mc.carpeta('puerta-escribir-raiz-union')
_t2 = os.path.join(BASE2, 'destino')
_j2 = os.path.join(BASE2, 'raiz-union')
os.makedirs(_t2)
check('W2 la union de la raiz se planta', mc.junction(_j2, _t2), _j2)
srv2 = mc.Stdio(mc.copia_exe(os.path.join(BASE2, 'srv')), mc.entorno({'DELPHI_MCP_ROOTS': _j2}),
                nombre='puerta-escribir-raiz-union')
try:
    r = srv2.call('delphi_textedit', {'path': os.path.join(_j2, 'nota.txt'), 'create': True, 'content': 'hola'})
    check('W2 en una raiz declarada por una union se crea un fichero (no GUARD-002)',
          not mc.fallo(r) and os.path.exists(os.path.join(_t2, 'nota.txt')), r[:300])
finally:
    srv2.cierra()
    if os.path.isdir(_j2):
        os.rmdir(_j2)  # la union como union
    mc.borra(BASE2)
mc.fin('puerta de escribir')
