# -*- coding: utf-8 -*-
"""El nodo de escritorio: una regla y un sitio para lo que hacen sus dos repartos
(N1, N3 y B2 de la revision del paisaje de la 1.30, clasificados el 1-dic-2026 como
"divergencia que se ve").

Mide el FUENTE del nodo (src/DesktopNode), sin lanzarlo: lo que cambia solo se ve en
Linux, con un escritorio y su mapa de teclado, y ninguna bateria de esta maquina
hace gestos en un escritorio real. Lo que el nodo de Windows hace con una tecla lo
mide test_nodo_teclas, en un escritorio aparte.

  N1a la orden tecla se lee en UN sitio (TeclasPedidas), fuera de los dos repartos:
      Windows con su bucle y Linux con el suyo daban NODE-010 y NODE-011 para la
      misma tecla desconocida, y Linux leia '0x1B' como la evdev 27
  N1b esa lectura dice NODE-010 (el catalogo) y los dos repartos la llaman
  N1c la pausa tras un gesto tiene UN nombre (PAUSA_TRAS_EL_GESTO, NodeMano.inc) y
      los dos repartos la usan: eran Sleep(400) y Sleep(800) a mano
  N3a ningun Sleep del nodo lleva un numero a mano: cada pausa, por su nombre
  N3b las pausas de una mano (PAUSA_*, ESPERA_DEL_TOOLTIP_*, SONDEO*_DE_LA_SUBIDA)
      se declaran solo en NodeMano.inc
  B2a ningun Writeln del nodo empieza por un texto a mano con letras: lo que dice,
      por el catalogo (el cgroup salia sin etiqueta)
  B2b ningun motivo (FError) lleva un texto a mano con letras (el [DISPLAY=
      XAUTHORITY=] que llegaba al agente)
  B2c el cgroup es una nota del catalogo y del arranque (NODO_RUTINA)

Usage:  python tests/python/test_nodo_reparto_1320.py [carpeta-de-un-repo]
        (sin ella, este repo; con la de otro checkout, su fuente: la roja)
"""
import glob, os, re, sys
import mcp_cliente as mc
from mcp_cliente import check

REPO = mc.REPO
# run_all le pasa a cada bateria el exe del servidor: solo se toma una CARPETA
# que tenga el fuente del nodo
if len(sys.argv) > 1 and os.path.isdir(os.path.join(sys.argv[1], 'src', 'DesktopNode')):
    REPO = os.path.abspath(sys.argv[1])
NODO = os.path.join(REPO, 'src', 'DesktopNode')
print('fuente del nodo: %s' % NODO)


def lee(nombre):
    with open(os.path.join(NODO, nombre), encoding='utf-8-sig', errors='replace') as f:
        return f.read()


DPR = mc.pascal_sin_comentarios(lee('McpDesktopNode.dpr'))
FUENTES = {os.path.basename(f): mc.pascal_sin_comentarios(lee(os.path.basename(f)))
           for f in glob.glob(os.path.join(NODO, '*.pas')) + glob.glob(os.path.join(NODO, '*.dpr'))
           if os.path.basename(f) != 'Mld.Textos.pas'}
MANO = mc.pascal_sin_comentarios(lee('NodeMano.inc'))
TEXTOS = lee('Mld.Textos.pas')
PROTO = lee('NodeProtocolo.inc')


def cuerpo(fuente, cabecera, hasta):
    """De la cabecera a la siguiente marca: el cuerpo de un reparto."""
    i = fuente.find(cabecera)
    if i < 0:
        return ''
    j = fuente.find(hasta, i + len(cabecera))
    return fuente[i:j if j > 0 else len(fuente)]


WIN = cuerpo(DPR, 'procedure EjecutarWindows;', 'function RecogerCaptura')
LINUX = cuerpo(DPR, 'procedure EjecutarLinux;', '\nbegin\n  try')
check('los dos repartos se encuentran en el dpr', WIN != '' and LINUX != '', (len(WIN), len(LINUX)))


def orden_tecla(reparto):
    """La rama de la orden tecla de un reparto: de su if a la siguiente orden."""
    return cuerpo(reparto, 'Orden = NODO_ORDEN_TECLA', 'NODO_ORDEN_ARRASTRA')


TW, TL = orden_tecla(WIN), orden_tecla(LINUX)
check('la rama tecla de cada reparto se encuentra', TW != '' and TL != '', (len(TW), len(TL)))

# N1a: ni un bucle por los argumentos de la orden dentro de un reparto
bucles = [n for n, t in (('Windows', TW), ('Linux', TL)) if re.search(r'\bfor\b[^;]*\bto\s+Args\b', t)]
check('N1a la orden tecla no se lee a mano en ningun reparto (ni un for ... to Args)', not bucles, bucles)
lectores = re.findall(r'^function\s+TeclasPedidas\b', DPR, re.M)
check('N1a ...sino en UNA funcion del dpr, comun a los dos (TeclasPedidas)', len(lectores) == 1, lectores)

# N1b: la lectura comun dice NODE-010 y la llaman los dos
lectura = cuerpo(DPR, 'function TeclasPedidas', '\nend;')
m = re.search(r"SR_NODE_NO_CONOZCO_TECLA_FMT\s*=\s*'([^']*)'", TEXTOS)
check('N1b la tecla desconocida es un parametro que no vale (INVALID_PARAM) en el catalogo',
      bool(m) and 'INVALID_PARAM' in m.group(1), m.group(1) if m else None)
check('N1b ...y la dice la lectura comun', 'SR_NODE_NO_CONOZCO_TECLA_FMT' in lectura, lectura[:200])
check('N1b ...y ningun reparto la compone por su cuenta',
      'SR_NODE_NO_CONOZCO_TECLA_FMT' not in TW + TL, [n for n, t in (('Windows', TW), ('Linux', TL))
                                                      if 'SR_NODE_NO_CONOZCO_TECLA_FMT' in t])
llaman = [n for n, t in (('Windows', TW), ('Linux', TL)) if 'TeclasPedidas(' in t]
check('N1b los dos repartos leen la orden tecla por ella', llaman == ['Windows', 'Linux'], llaman)
# la lectura de un codigo: solo cifras, nunca StrToIntDef sobre lo que empieza por cifra
check('N1b un codigo se reconoce por SoloCifras (StrToIntDef acepta 0x y $)', 'SoloCifras(' in lectura,
      lectura[:300])

# N1c: la pausa tras el gesto, un nombre en NodeMano.inc y los dos repartos con el
check('N1c PAUSA_TRAS_EL_GESTO se declara en NodeMano.inc', re.search(r'\bPAUSA_TRAS_EL_GESTO\s*=', MANO) is not None)
usan = [n for n, t in (('Windows', WIN), ('Linux', LINUX)) if 'Sleep(PAUSA_TRAS_EL_GESTO)' in t]
check('N1c ...y la usan los dos repartos', usan == ['Windows', 'Linux'], usan)

# N3a: ningun Sleep con un numero a mano en el nodo
a_mano = ['%s: %s' % (n, s) for n, t in FUENTES.items() for s in re.findall(r'\bSleep\(\s*\d+\s*\)', t)]
check('N3a ningun Sleep del nodo lleva un numero a mano', not a_mano, a_mano)

# N3b: las pausas de una mano, declaradas solo en NodeMano.inc
PAUSA = r'\b((?:PAUSA|ESPERA_DEL_TOOLTIP|SONDEOS?_DE_LA_SUBIDA)\w*)\s*='
fuera = ['%s: %s' % (n, d) for n, t in FUENTES.items() for d in re.findall(PAUSA, t)]
check('N3b las pausas de una mano se declaran solo en NodeMano.inc', not fuera, fuera)
for nombre in ('ESPERA_DEL_TOOLTIP_LINUX', 'PAUSA_ENTRE_MOVIMIENTOS', 'PAUSA_BOTON_PULSADO',
               'PAUSA_ENTRE_TECLAS', 'SONDEO_DE_LA_SUBIDA', 'SONDEOS_DE_LA_SUBIDA'):
    check('N3b %s esta en NodeMano.inc' % nombre, re.search(r'\b%s\s*=' % nombre, MANO) is not None)

# B2a: ningun Writeln que empiece por un literal con letras
LIT = r"'(?:[^']|'')*[A-Za-z](?:[^']|'')*'"
writelns = ['%s: %s' % (n, w.strip()[:90]) for n, t in FUENTES.items()
            for w in re.findall(r'\bWriteln\(\s*%s[^;]*' % LIT, t)]
check('B2a ningun Writeln del nodo empieza por un texto a mano: por el catalogo', not writelns, writelns)
# el comprobador sabe fallar
check('B2a ...y el comprobador sabe fallar',
      bool(re.findall(r'\bWriteln\(\s*%s[^;]*' % LIT, "Writeln('  cgroup: ', X);")))

# B2b: ningun motivo (FError) que sea, o al que se pegue, un literal con palabras.
# Un literal como argumento (el nombre de una libreria en un MsgFmt) o un formato
# sin palabras ('%s: %s') no es un texto: solo el que va tras ':=' o tras un '+'


def texto_a_mano(sentencia):
    for m in re.finditer(r"(?::=|\+)\s*'((?:[^']|'')*)'", sentencia):
        # los trozos fijos del literal, por LA gramatica de un especificador (mc)
        fijos = ''.join(mc.trozos_de_formato('literal', formato=m.group(1).replace("''", "'")))
        if re.search(r'[A-Za-z]', fijos):
            return True
    return False


motivos = ['%s: %s' % (n, s.strip()[:110]) for n, t in FUENTES.items()
           for s in re.findall(r'\bFError\s*:=[^;]*', t) if texto_a_mano(s)]
check('B2b ningun motivo (FError) lleva un texto a mano: por el catalogo', not motivos, motivos)
check('B2b ...y el comprobador sabe fallar (y no confunde un formato ni un argumento)',
      texto_a_mano("FError := Diagnostico + ' [DISPLAY=' + X") and
      not texto_a_mano("FError := Format('%s: %s', [A, B])") and
      not texto_a_mano("FError := MsgFmt(SF_X, ['libdbus', E])"))

# B2c: el cgroup, nota del catalogo y del arranque
m = re.search(r"SN_NODE_CGROUP_FMT\s*=\s*'\s*\[(NODE-\d+)\]", TEXTOS)
check('B2c el cgroup es una nota (SN_) con su etiqueta en el catalogo', bool(m), m.group(0) if m else None)
rutina = ''.join(re.findall(r"'([^']*)'", re.search(r'NODO_RUTINA\s*=((?:\s*\'[^\']*\'\s*\+?)+);',
                                                       PROTO).group(1))).split()
check('B2c ...y del arranque (NODO_RUTINA: fuera de la respuesta de un gesto que salio)',
      bool(m) and m.group(1) in rutina, (m.group(1) if m else None, rutina))
check('B2c ...y el dpr la dice por el catalogo', 'SN_NODE_CGROUP_FMT' in LINUX)

mc.fin('el reparto del nodo (N1, N3, B2)')
