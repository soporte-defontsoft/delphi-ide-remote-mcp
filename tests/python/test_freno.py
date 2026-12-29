# -*- coding: utf-8 -*-
"""El freno del borrado de las baterias: mc.borra solo borra DENTRO de su carpeta del temporal, y nunca a traves de un enlace.

David, 28-dic-2026: que una bateria o un guion borre "me da mas miedo que una caja de bombas". Y tenia motivo: borra()
borraba cualquier ruta que le dieran.

A las rutas de verdad SOLO se les pregunta al juez (mc.por_que_no_se_borra, que no toca nada): si el freno fallara, una
bateria que mandase borrar la raiz del disco para ver como se niega seria ella el accidente. borra() solo se llama con lo de
esta bateria.

Uso:  python tests/python/test_freno.py
"""
import os
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('freno')
CASA = os.path.dirname(BASE)
no = mc.por_que_no_se_borra


def lee(p):
    with open(p, encoding='utf-8') as f:
        return f.read()


check('F1 la raiz del disco, la carpeta del usuario, la del temporal y la de Windows: no se borran',
      all(no(p) for p in (os.path.splitdrive(BASE)[0] + '\\', os.environ['USERPROFILE'], os.path.dirname(CASA),
                          os.environ['SystemRoot'])))
check('F2 la propia carpeta de todas las baterias, con barra y sin ella: no se borra', no(CASA) and no(CASA + '\\'))
check('F3 una hermana cuyo nombre empieza igual: no es la suya', no(CASA + '-de-otro\\algo') != '')
check('F4 salirse por un camino con puntos: no se borra', no(BASE + '\\..\\..\\algo') and no(BASE + '\\..'))
check('F5 vacia, un blanco, una relativa o una sin unidad: no se borra', no('') and no(' ') and no('algo') and no('\\algo'))
# lo que hay al otro lado de un enlace: la victima es otra carpeta de esta bateria
VICTIMA = mc.carpeta('freno-victima')
INTACTO = os.path.join(VICTIMA, 'intacto.txt')
with open(INTACTO, 'w', encoding='utf-8') as f:
    f.write('intacto')
ENLACE = os.path.join(BASE, 'enlace')
assert mc.junction(ENLACE, VICTIMA), 'el enlace'
check('F6 un fichero al que se llega cruzando un enlace: no se borra, y lo dice',
      'enlace' in no(os.path.join(ENLACE, 'intacto.txt')), no(os.path.join(ENLACE, 'intacto.txt')))
mc.borra(ENLACE)
check('F7 el enlace se quita como enlace: lo de detras sigue', not os.path.lexists(ENLACE) and lee(INTACTO) == 'intacto')
ARBOL = os.path.join(BASE, 'arbol')
os.makedirs(ARBOL)
assert mc.junction(os.path.join(ARBOL, 'enlace'), VICTIMA), 'el enlace de dentro del arbol'
mc.borra(ARBOL)
check('F8 un arbol con un enlace dentro se borra entero, y lo de detras sigue',
      not os.path.exists(ARBOL) and lee(INTACTO) == 'intacto')
SUYA = os.path.join(BASE, 'de verdad')
os.makedirs(SUYA)
check('F9 (control) lo suyo si se puede, tambien por su nombre corto', no(SUYA) == '' and no(mc.corta(SUYA)) == '',
      no(mc.corta(SUYA)))
mc.borra(SUYA)
check('F10 (control) ...y se borra', not os.path.exists(SUYA))
# solo en Python: las que miden contra el NAS u otra unidad, y borran alli lo suyo
OTRO = os.path.splitdrive(BASE)[0] + '\\'
check('F11 fuera, sin decir el motivo: no se borra, aunque el nombre sea de una bateria', no(OTRO + 'bateria-x') != '')
check('F12 fuera, con motivo pero sin nombre de bateria ni su pid: no se borra', no(OTRO + 'proyectos', fuera='x') != '')
check('F13 (control) fuera, con motivo y su pid en el nombre: si', no(OTRO + 'x_%d' % os.getpid(), fuera='x') == '')

mc.borra(VICTIMA)
mc.borra(BASE)
mc.fin('el freno del borrado de las baterias')
