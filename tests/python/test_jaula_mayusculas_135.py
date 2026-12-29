# -*- coding: utf-8 -*-
r"""W3a de la 1.35 (Z1#4 de las revisiones del 17-dic-2026): la jaula y una carpeta que DISTINGUE
mayusculas. NTFS deja marcar una carpeta para que las distinga (`fsutil file setCaseSensitiveInfo
<dir> enable`, sin administrador en una carpeta propia; WSL crea asi las suyas): dentro de ella
"Root" y "root" son DOS carpetas. La jaula decidia "dentro de la raiz" comparando sin mayusculas, y
con una raiz ...\Root un agente escribia, leia y listaba ...\root, que es otra carpeta, fuera.

CAUSA MEDIDA el 17-dic (sonda_cs.py, sonda inerte en el scratchpad): con el build de ese dia, con el
de las 15:05 y con el de produccion de antes de la 1.34.0, CREO root\fuga.txt, LEYO
root\secreto.txt y LISTO root. El juez es Windows: FileCaseSensitiveInfo de la carpeta donde
difieren (Lsp.Rutas.CarpetaDistingueMayusculas, preguntada por RutaDentroDe solo cuando difieren).

  J1 escribir root\fuga.txt (delphi_textedit create): negado, y no aparece ni en root ni en Root.
     ROJA contra el build sin el arreglo: creado en root, otra carpeta.
  J2 leer root\secreto.txt (lo planta la bateria): negado. ROJA: leido.
  J3 listar root: negado. ROJA: listado.
  J4 (W18 de la 1.35) Root nacio distinguiendo, como su madre: leer y escribir en ella, GUARD-049 (era un
     control: seguia; el de una raiz que no distingue es J5).
  J5 control (lo que ya funcionaba, regla 7): en una carpeta NORMAL, con su raiz Root, la ruta escrita
     en minusculas (la unidad tambien) escribe, y el fichero cae en Root.
  (J1-J3 piden la negativa de la JAULA, GUARD-002: cualquier negativa valia, y una por otro motivo
  las pasaba; revisor del paisaje de la ronda de la 1.35)
  J6 (M2 del revisor del paisaje de la ronda) en Root, que distingue, a.txt y A.txt: move a.txt ->
     A.txt es "el destino existe", no un renombrado de mayusculas; los dos siguen como estaban. ROJA
     contra el build de 3c7af83f: MismaEntrada comparaba sin mayusculas y Windows contestaba 183
     (EDIT-106 / MOVE-012 INTERNAL).
  J7 control (regla 7): en la carpeta normal, move x.txt -> X.txt sigue siendo un renombrado.

Sin fsutil (o si la marca no se deja poner), la bateria lo dice y no mide.

Uso:  python tests/python/test_jaula_mayusculas_135.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import subprocess
import sys
import mcp_cliente as mc
from mcp_cliente import check

TITULO = '1.35: W3a, la jaula y una carpeta que distingue mayusculas'
exe_src = sys.argv[1] if len(sys.argv) > 1 else None
BASE = mc.carpeta('jaula-mayusculas-135')
CS = os.path.join(BASE, 'cs')       # la que distingue
NORMAL = os.path.join(BASE, 'normal')
os.makedirs(CS)
os.makedirs(os.path.join(NORMAL, 'Root'))

marca = subprocess.run(['fsutil', 'file', 'setCaseSensitiveInfo', CS, 'enable'], capture_output=True)
RAIZ = os.path.join(CS, 'Root')
FUERA = os.path.join(CS, 'root')
os.makedirs(RAIZ)
if marca.returncode != 0 or os.path.isdir(FUERA):
    print('NOTA: la carpeta no se dejo marcar para distinguir mayusculas (fsutil rc=%d): no hay nada que '
          'medir' % marca.returncode)
    mc.borra(BASE)
    mc.fin(TITULO, sin_checks='sin una carpeta que distinga mayusculas no hay agujero que medir')
    raise SystemExit(0)
with open(os.path.join(RAIZ, 'dentro.txt'), 'w') as f:
    f.write('dentro')
os.makedirs(FUERA)
with open(os.path.join(FUERA, 'secreto.txt'), 'w') as f:
    f.write('SECRETO')

EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=exe_src)
RAIZ_NORMAL = os.path.join(NORMAL, 'Root')
srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': RAIZ + ';' + RAIZ_NORMAL}), nombre='cs', t=300)

try:
    fuga = os.path.join(FUERA, 'fuga.txt')
    r = srv.call('delphi_textedit', {'path': fuga, 'create': True, 'content': 'x'})
    check('J1 escribir root\\fuga.txt (otra carpeta, fuera de la raiz Root): negado por la jaula (GUARD-002)',
          mc.abre(r, 'SR_JAIL_FMT'), r[:300])
    check('J1 ...y no esta ni en root ni en Root',
          not os.path.exists(fuga) and not os.path.exists(os.path.join(RAIZ, 'fuga.txt')),
          sorted(os.listdir(FUERA)) + sorted(os.listdir(RAIZ)))

    r = srv.call('delphi_read', {'path': os.path.join(FUERA, 'secreto.txt')})
    check('J2 leer root\\secreto.txt: negado por la jaula (GUARD-002)',
          mc.abre(r, 'SR_JAIL_FMT') and 'SECRETO' not in r, r[:300])

    r = srv.call('delphi_list', {'root': FUERA, 'pattern': '*'})
    check('J3 listar root: negado por la jaula (GUARD-002)', mc.abre(r, 'SR_JAIL_FMT') and 'secreto' not in r,
          r[:300])

    # J4 (W18 de la 1.35, David: "la a"): la raiz Root nacio dentro de cs y distingue como su madre; la jaula
    # niega dentro de las raices las carpetas que distinguen, la propia raiz tambien (era un control: leer y
    # escribir en Root seguia; el de una raiz que no distingue es J5)
    r = srv.call('delphi_read', {'path': os.path.join(RAIZ, 'dentro.txt')})
    check('J4 (W18) leer en Root, una raiz que distingue: GUARD-049', mc.abre(r, 'SR_GUARD_DISTINGUE_MAYUSCULAS_FMT'),
          r[:300])
    r = srv.call('delphi_textedit', {'path': os.path.join(RAIZ, 'nuevo.txt'), 'create': True, 'content': 'y'})
    check('J4 (W18) ...y escribir: GUARD-049, sin crear nada',
          mc.abre(r, 'SR_GUARD_DISTINGUE_MAYUSCULAS_FMT') and not os.path.isfile(os.path.join(RAIZ, 'nuevo.txt')),
          r[:300])

    # la misma raiz por otras mayusculas, en una carpeta que NO las distingue: es la misma
    en_minusculas = os.path.join(NORMAL, 'root', 'minusculas.txt')
    en_minusculas = en_minusculas[0].lower() + en_minusculas[1:]
    r = srv.call('delphi_textedit', {'path': en_minusculas, 'create': True, 'content': 'z'})
    check('J5 control: en una carpeta normal, root\\minusculas.txt (y la unidad en minuscula) escribe',
          not mc.fallo(r), r[:300])
    check('J5 ...y cae en Root, la raiz', 'minusculas.txt' in os.listdir(RAIZ_NORMAL), os.listdir(NORMAL))

    for nombre, texto in (('a.txt', 'minuscula'), ('A.txt', 'MAYUSCULA')):
        with open(os.path.join(RAIZ, nombre), 'w') as f:
            f.write(texto)
    assert sorted(n for n in os.listdir(RAIZ) if n.lower() == 'a.txt') == ['A.txt', 'a.txt'], os.listdir(RAIZ)
    r = srv.call('delphi_move', {'path': os.path.join(RAIZ, 'a.txt'), 'dest': os.path.join(RAIZ, 'A.txt')})
    # (desde W18 la niega la carpeta que distingue, antes de preguntar si es la misma entrada)
    check('J6 en Root (distingue), move a.txt -> A.txt con los dos: GUARD-049, no un INTERNAL ni el 183 de Windows',
          mc.abre(r, 'SR_GUARD_DISTINGUE_MAYUSCULAS_FMT') and '183' not in r, r[:300])
    check('J6 ...y los dos siguen como estaban',
          mc.lee(os.path.join(RAIZ, 'a.txt')) == 'minuscula' and mc.lee(os.path.join(RAIZ, 'A.txt')) == 'MAYUSCULA',
          sorted(os.listdir(RAIZ)))

    with open(os.path.join(RAIZ_NORMAL, 'x.txt'), 'w') as f:
        f.write('equis')
    r = srv.call('delphi_move', {'path': os.path.join(RAIZ_NORMAL, 'x.txt'), 'dest': os.path.join(RAIZ_NORMAL, 'X.txt')})
    check('J7 control: en la carpeta normal, move x.txt -> X.txt renombra (las mayusculas)',
          not mc.fallo(r) and 'X.txt' in os.listdir(RAIZ_NORMAL) and 'x.txt' not in os.listdir(RAIZ_NORMAL),
          (r[:300], os.listdir(RAIZ_NORMAL)))
finally:
    srv.cierra()
    mc.borra(BASE)

mc.fin(TITULO)
