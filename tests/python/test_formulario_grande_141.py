# -*- coding: utf-8 -*-
r"""1.41: un formulario grande se trabaja sin esperas.

Medido con un formulario de verdad (900 KB, sus iconos) y uno fabricado con una imagen de 2,5 MB, un fondo cualquiera:

  1. El servidor lee la salida de sus hijos mirando el tubo cada poco. El tubo era el de Windows por defecto (4 KB): el
     hijo lo llenaba y se quedaba parado hasta que el servidor volvia a mirar, 50 ms despues. El ayudante del IDE
     devuelve el form entero en CADA carga: de 1,2 a 4,5 s mas por carga, y un insert hace cuatro.
  2. Al recoger lo que escribio el IDE se comparaba cada linea suya con todas las nuestras: con 39.000 lineas, 58 s, y
     el set se negaba por tiempo (DSGN-185). Un form con una imagen asi no se podia retocar.
  3. Cada linea de una respuesta se buscaba en UN texto con todas las citadas, copiandolo entero: un get, 58 s.
  4. Un texto partido en trozos ('a' + 'b', un SVG o un HTML en un Caption) se juntaba copiando lo que ya llevaba en
     cada trozo: el lint de un form de los ejemplos de Skia, 104 s.

  G1 set de una propiedad en el form de 2,5 MB, tres veces: escrito, y el mas rapido en menos de TOPE_S. El mas rapido
     y no la media: una maquina ocupada los retrasa, y ninguna los adelanta.
  G2 ...y en el form, solo lo pedido.
  G3 ...y las cargas del ayudante desde que esta la imagen (la del lint y las de los set), JUNTAS, en menos de CARGAS_S,
     segun el registro del servidor (lo del tubo). La mas rapida no vale: con el tubo viejo una tardaba 1,5 s y otra 8,
     y con la maquina ocupada alguna bajaba del segundo (salio verde contra la 1.40.0, el 30-dic-2026)
  G4 set del Width de un form con un icono de 0,5 MB (Icon.Data): el camino de la raiz, que compara lo del PROPIO form:
     escrito, en menos de TOPE_S
  G5 get de la imagen, en menos de TOPE_S: sin el hexadecimal, que eran 39.000 lineas; en su sitio, DSGN-287 con cuales
     son y cuantos bytes, y las demas con el numero que tienen en el fichero (V25)
  G5b get de un texto de 16.000 lineas: entero, en menos de TOPE_S (lo de 3)
  G6 lint de un form con un texto de 1 MB en trozos: limpio, en menos de TOPE_S
  G7 un programa de una vez (RunCore): delphi_git show de un commit de 6 MB, en menos de TOPE_S

Rojo contra la 1.40.0: G1, G3, G4, G5, G6.

Uso:  python tests/python/test_formulario_grande_141.py [exe]
"""
import os, re, struct, subprocess, time
import mcp_cliente as mc
from mcp_cliente import check

TOPE_S = 5.0
CARGAS_S = 3.0
BASE = mc.carpeta('formulario_grande_141')
JAIL = os.path.join(BASE, 'jail')
SRV = os.path.join(BASE, 'srv')
os.makedirs(JAIL)
EXE = mc.copia_exe(SRV, con_conversor=True, con_render=True)
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='formulario-grande-141', t=300)


def en_lineas(datos):
    """Unos bytes como los escribe el IDE en un .dfm: en hexadecimal, 32 por linea."""
    h = datos.hex().upper()
    return ['      ' + h[i:i + 64] for i in range(0, len(h), 64)]


def icono(cuantas):
    """Un .ico con esas imagenes de 256 x 256 a 32 bits (265 KB cada una)."""
    una = struct.pack('<IiiHHIIiiII', 40, 256, 512, 1, 32, 0, 0, 0, 0, 0, 0) + bytes(range(256)) * 1024 + bytes(8192)
    cabeza = struct.pack('<HHH', 0, 1, cuantas)
    for i in range(cuantas):
        cabeza += struct.pack('<BBBBHHII', 0, 0, 0, 0, 1, 32, len(una), 6 + 16 * cuantas + i * len(una))
    return cabeza + una * cuantas


def imagen(lado):
    """El Picture.Data de un TImage con un mapa de bits de LADO x LADO, en lineas como las del IDE."""
    fila = bytes(i * 7 % 256 for i in range(lado * 3 + -lado * 3 % 4))
    puntos = fila * lado
    bmp = (b'BM' + struct.pack('<IHHI', 54 + len(puntos), 0, 0, 54) +
           struct.pack('<IiiHHIIiiII', 40, lado, lado, 1, 24, 0, len(puntos), 0, 0, 0, 0) + puntos)
    return en_lineas(bytes([7]) + b'TBitmap' + struct.pack('<I', len(bmp)) + bmp)


try:
    for _fw, _r in mc.espera_tablas(lambda tool, args, t=120: s.call(tool, args, t=t)):
        check('fixture: tabla del disenador %s lista' % _fw, mc.tabla_lista(_r), _r[:200])
    r = s.call('delphi_create', {'kind': 'project-vcl', 'name': 'App', 'dir': os.path.join(JAIL, 'grande')})
    F = os.path.join(JAIL, 'grande', 'UMain.dfm')
    check('fixture: el proyecto nace', not mc.fallo(r) and os.path.isfile(F), r[:200])
    r = s.call('delphi_designer', {'command': 'insert', 'path': F, 'classname': 'TImage', 'component': 'Foto'}, t=300)
    check('fixture: la imagen, puesta', not mc.fallo(r), r[:300])
    ls = open(F, encoding='utf-8-sig', newline='').read().split('\r\n')
    fin = ls.index('  end', next(i for i, l in enumerate(ls) if l.startswith('  object Foto')))
    datos = imagen(620)
    datos[-1] += '}'
    ls[fin:fin] = ['    Picture.Data = {'] + datos
    open(F, 'w', encoding='ascii', newline='').write('\r\n'.join(ls))
    check('fixture: un form de mas de 2 MB', os.path.getsize(F) > 2000000, os.path.getsize(F))

    def mide(tool, args):
        t0 = time.monotonic()
        r = s.call(tool, args, t=300)
        return r, time.monotonic() - t0

    mc.pasadas_del_ayudante(SRV)  # el registro, escrito hasta aqui
    ya = len(re.findall(r'helper (\d+) ms', mc.registro_del_servidor(SRV)))
    r = s.call('delphi_designer', {'command': 'lint', 'path': F}, t=300)
    check('fixture: el lector del IDE lo carga', mc.es(r, 'SN_DESIGNER_LINT_OK_FMT'), r[:300])
    antes = open(F, 'rb').read()
    hechos = [mide('delphi_designer', {'command': 'set', 'path': F, 'component': 'Foto', 'prop': 'Hint', 'value': 'v%d' % i})
              for i in range(3)]
    check('G1 set en un form de 2,5 MB: escrito, y el mas rapido de tres en menos de %.0f s' % TOPE_S,
          not any(mc.fallo(r) for r, _ in hechos) and min(d for _, d in hechos) < TOPE_S,
          (['%.1f s' % d for _, d in hechos], hechos[0][0][:300]))
    ahora = open(F, 'rb').read()
    check('G2 ...y en el form, solo el Hint pedido', ahora.replace(b"    Hint = 'v2'\r\n", b'') == antes, (len(antes), len(ahora)))
    mc.pasadas_del_ayudante(SRV)
    ms = [int(x) for x in re.findall(r'helper (\d+) ms', mc.registro_del_servidor(SRV))[ya:]]
    check('G3 ...y las cargas del ayudante, juntas, en menos de %.0f s' % CARGAS_S,
          len(ms) >= 4 and sum(ms) < CARGAS_S * 1000, ms)
    # G4
    s.call('delphi_create', {'kind': 'project-vcl', 'name': 'App', 'dir': os.path.join(JAIL, 'icono')})
    I = os.path.join(JAIL, 'icono', 'UMain.dfm')
    ls = open(I, encoding='utf-8-sig', newline='').read().split('\r\n')
    dibujo = en_lineas(icono(2))
    dibujo[-1] += '}'
    ls[ls.index('end'):ls.index('end')] = ['  Icon.Data = {'] + dibujo
    open(I, 'w', encoding='ascii', newline='').write('\r\n'.join(ls))
    r = s.call('delphi_designer', {'command': 'lint', 'path': I}, t=300)
    check('fixture: el lector del IDE carga el form del icono', mc.es(r, 'SN_DESIGNER_LINT_OK_FMT') and
          os.path.getsize(I) > 1000000, (os.path.getsize(I), r[:300]))
    r, d = mide('delphi_designer', {'command': 'set', 'path': I, 'component': 'FormMain', 'prop': 'Width', 'value': '700'})
    check('G4 set del Width de un form con un icono grande: escrito, en menos de %.0f s' % TOPE_S,
          mc.es(r, 'SN_DESIGNER_IDE_GUARDA_EN_OTRAS_FMT') and d < TOPE_S, ('%.1f s' % d, r[:300]))
    r, d = mide('delphi_designer', {'command': 'get', 'path': F, 'component': 'Foto'})
    ls = open(F, encoding='utf-8-sig').read().split('\n')
    ini, fin = ls.index('    Picture.Data = {') + 2, ls.index(datos[-1]) + 1  # las del hexadecimal, desde 1
    final = ls.index('  end', fin) + 1
    check('G5 get de la imagen: DSGN-287 en lugar del hexadecimal, con sus lineas y sus bytes, y las demas con su numero, '
          'en menos de %.0f s' % TOPE_S,
          'object Foto: TImage' in r and len(r) < 3000 and datos[-1].strip() not in r and
          '%d|    Picture.Data = {\n' % (ini - 1) in r and
          '[DSGN-287] lines %d-%d of the file are not shown: %d bytes' % (ini, fin, sum(len(x.strip().rstrip('}')) for x in datos) // 2) in r
          and r.rstrip().endswith('%d|  end' % final) and d < TOPE_S, ('%.1f s' % d, (ini, fin, final), r[:300], r[-300:]))

    # G6
    r = s.call('delphi_create', {'kind': 'project-vcl', 'name': 'App', 'dir': os.path.join(JAIL, 'texto')})
    T = os.path.join(JAIL, 'texto', 'UMain.dfm')
    r = s.call('delphi_designer', {'command': 'insert', 'path': T, 'classname': 'TLabel', 'component': 'Largo'}, t=300)
    check('fixture: la etiqueta, puesta', not mc.fallo(r), r[:300])
    txt = open(T, encoding='utf-8-sig', newline='').read()
    trozos = ["      '%064d'" % i for i in range(16000)]
    txt = re.sub(r"(  object Largo: TLabel(?:\r\n    (?!Caption)[^\r\n]*)*)(\r\n    Caption = [^\r\n]*)?", lambda m: m[1] +
                 '\r\n    Caption = \r\n' + ' +\r\n'.join(trozos), txt, count=1)
    open(T, 'w', encoding='ascii', newline='').write(txt)
    check('fixture: un form con un texto de 1 MB', os.path.getsize(T) > 1000000, os.path.getsize(T))
    r, d = mide('delphi_designer', {'command': 'lint', 'path': T})
    check('G6 lint de un form con un texto de 1 MB en trozos: limpio, en menos de %.0f s' % TOPE_S,
          mc.es(r, 'SN_DESIGNER_LINT_OK_FMT') and d < TOPE_S, ('%.1f s' % d, r[:300]))
    r, d = mide('delphi_designer', {'command': 'get', 'path': T, 'component': 'Largo'})
    check('G5b get de un texto de 16.000 lineas: entero, en menos de %.0f s' % TOPE_S,
          trozos[0].strip() in r and trozos[-1].strip() in r and d < TOPE_S, ('%.1f s' % d, r[:200], r[-200:]))

    # G7
    REPO = os.path.join(JAIL, 'repo')
    os.makedirs(REPO)
    for a in (['init', '-q'], ['config', 'user.name', 'x'], ['config', 'user.email', 'x@example.com']):
        subprocess.run(['git', '-C', REPO] + a, check=True, capture_output=True)
    with open(os.path.join(REPO, 'grande.txt'), 'w', newline='\n') as h:
        h.writelines('linea %06d de un fichero grande, con su texto de relleno detras\n' % i for i in range(100000))
    subprocess.run(['git', '-C', REPO, 'add', '.'], check=True, capture_output=True)
    subprocess.run(['git', '-C', REPO, '-c', 'commit.gpgsign=false', 'commit', '-q', '-m', 'uno'], check=True, capture_output=True)
    hechos = [mide('delphi_git', {'repo': REPO, 'command': 'show', 'ref': 'HEAD', 'patch': True}) for _ in range(3)]
    check('G7 git show de un commit de 6 MB: contesta con el fichero, y el mas rapido de tres en menos de %.0f s' % TOPE_S,
          all('+linea 000000' in r for r, _ in hechos) and min(d for _, d in hechos) < TOPE_S,
          (['%.1f s' % d for _, d in hechos], hechos[0][0][:300]))
finally:
    s.cierra()
mc.fin('formulario grande 1.41')
