# -*- coding: utf-8 -*-
"""D06, D07 y D12 de la auditoria diferencial de la 1.36.0 (GPT Astra 6.3): lo que release_check --skip-regression mira
antes de reutilizar el log de la ultima regresion completa. Los casos son los del auditor, contra los MISMOS jueces
que pregunta release_check (mc.binarios_sin_probar, mc.inventario_sin_reutilizar), no contra una copia.

  B1 (D06) run_all escribe una linea BINARIO por cada uno de los OCHO binarios del zip (mc.BINARIOS_DEL_ZIP), los
     cuatro de node\\ incluidos, por su ruta en el zip (en la 1.36.0: solo los .exe de la copia limpia, cuatro)
  B2 control: un zip con los bytes de la pasada no tiene nada sin probar
  B3 (D06, la tabla del auditor) cada binario cambiado de uno en uno se echa en falta, los cuatro de node\\ tambien
     (en la 1.36.0 el cotejo recorria el exe y los AYUDANTES: los de node\\ pasaban, medido por el auditor)
  B4 un log con la forma de la 1.36.0 (sin lineas de node\\) no vale para un zip que los lleva
  B5 un ejecutable que no esta en la tabla (MZ o ELF, lo dice su cabecera) no viaja sin linea; un texto, si
  I1 (D07) control: el log de una pasada con el inventario de hoy se puede reutilizar
  I2 (D07, el caso del auditor) una bateria cambiada por otra, mismo numero: no se reutiliza (en la 1.36.0 si: la
     linea INVENTARIO se imprimia y no se consultaba)
  I3 (D07, el cierre del auditor) una bateria EDITADA con su mismo nombre, o el codigo comun (mcp_cliente): no
  I4 un log con la linea INVENTARIO de la 1.36.0 (sin fuentes=): no se reutiliza
  I5 con dos salidas pegadas manda la ULTIMA linea INVENTARIO
  Z1 (D12) un enlace relativo de un .md del zip a algo que no viaja se echa en falta (el README de la 1.36.0 mandaba
     a seis ficheros que solo estan en el repositorio); uno a un miembro o a una carpeta del zip, uno absoluto, un
     ancla y lo de dentro de un bloque de codigo (los ejemplos de docs/VAULT.md), no
  R1 (1.38) una bateria roja deja su carpeta, con otro nombre, y el final de un detalle largo; una verde, nada. La
     regresion del 26-dic-2026 dio un rojo de una vez del que solo quedo una linea cortada a 300 caracteres

Uso:  python tests/python/test_arnes_reutilizar_1361.py [exe]
"""
import glob
import os
import shutil
import subprocess
import sys
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('arnes_reutilizar_1361')
EXE = mc.copia_exe(os.path.join(BASE, 'limpia'), src=sys.argv[1] if len(sys.argv) > 1 else None,
                   con_conversor=True, con_render=True)

pasada = mc.binarios_de_la_pasada(EXE)
lineas = [mc.linea_de_binario(arc, ruta) for arc, ruta in pasada]
NODO = sorted(a for a in mc.BINARIOS_DEL_ZIP if a.startswith('node/'))
check('B1 una linea BINARIO por cada uno de los %d binarios del zip, los %d de node/ incluidos'
      % (len(mc.BINARIOS_DEL_ZIP), len(NODO)),
      len(mc.BINARIOS_DEL_ZIP) == 8 and len(NODO) == 4 and sorted(mc.binarios_del_log('\n'.join(lineas)))
      == sorted(mc.BINARIOS_DEL_ZIP), [a for a, _r in pasada])

salida = 'BATERIAS...\n' + '\n'.join(lineas) + '\n== 1 baterias | 1 checks OK | 0 fallos |\n'
miembros = {}
for arc, ruta in pasada:
    with open(ruta, 'rb') as f:
        miembros[arc] = f.read()
miembros['README.md'] = b'# texto\r\n'
check('B2 control: el zip con los bytes de la pasada no tiene nada sin probar',
      mc.binarios_sin_probar(miembros, salida) == [], mc.binarios_sin_probar(miembros, salida))

for arc in mc.BINARIOS_DEL_ZIP:
    otro = dict(miembros)
    otro[arc] = miembros.get(arc, b'') + b'\0'
    check('B3 %s cambiado tras la pasada: se echa en falta%s' % (arc, ' (pasaba en la 1.36.0)' if arc in NODO else ''),
          mc.binarios_sin_probar(otro, salida) == [arc], mc.binarios_sin_probar(otro, salida))

vieja = '\n'.join(l for l in lineas if not l.split()[1].startswith('node/'))
check('B4 un log de la forma de la 1.36.0 (sin node/) no vale para el zip que los lleva',
      sorted(mc.binarios_sin_probar(miembros, vieja)) == NODO, mc.binarios_sin_probar(miembros, vieja))

for nombre, datos, sale in (('node/Nuevo.exe', b'MZ\x90\x00resto', True), ('node/Nuevo', b'\x7fELF\x02\x01', True),
                            ('docs/nota.txt', b'MZ no es esto, es texto?', True), ('docs/otra.txt', b'texto', False)):
    otro = dict(miembros)
    otro[nombre] = datos
    check('B5 %s (%s): %s' % (nombre, datos[:4], 'se echa en falta, fuera de la tabla' if sale else 'no es ejecutable'),
          mc.binarios_sin_probar(otro, salida) == ([nombre] if sale else []), mc.binarios_sin_probar(otro, salida))

baterias = mc.baterias_de_la_suite()
hoy = mc.linea_de_inventario(baterias)
check('I1 control: el log con el inventario de hoy se reutiliza',
      mc.inventario_sin_reutilizar(salida + hoy + '\n') == '', mc.inventario_sin_reutilizar(salida + hoy + '\n'))

cambiada = baterias[:-1] + [os.path.join(os.path.dirname(baterias[-1]), 'test_zz_otra.py')]
otra = mc.linea_de_inventario(cambiada)
check('I2 una bateria cambiada por otra con el mismo numero: no se reutiliza (en la 1.36.0 si)',
      otra.split()[1] == hoy.split()[1] and mc.inventario_sin_reutilizar(salida + otra + '\n') != '', (otra, hoy))

# los BYTES, en una copia de tests\ (mc.REPO apunta un momento a ella): una bateria editada y el codigo comun
COPIA = os.path.join(BASE, 'repo')
os.makedirs(os.path.join(COPIA, 'tests', 'python'))
for nombre, f in mc.fuentes_de_la_suite():
    os.makedirs(os.path.dirname(os.path.join(COPIA, 'tests', 'python', nombre)), exist_ok=True)
    shutil.copy(f, os.path.join(COPIA, 'tests', 'python', nombre))
REPO = mc.REPO
try:
    mc.REPO = COPIA
    misma = mc.linea_de_inventario(mc.baterias_de_la_suite())
    editadas = []
    # ...y un caso del banco de renombrados, que vive en una carpeta de tests\ (N01 de la auditoria de la 1.38.0: no
    # entraba, y cambiar lo que un caso pide renombrar dejaba reutilizar el log)
    for nombre in (os.path.basename(baterias[0]), 'mcp_cliente.py', 'banco_rename/c2.py'):
        with open(os.path.join(COPIA, 'tests', 'python', nombre), 'ab') as f:
            f.write(b'\n# editada despues de la pasada\n')
        editadas.append(mc.linea_de_inventario(mc.baterias_de_la_suite()))
finally:
    mc.REPO = REPO
check('I3 la copia sin tocar da la misma linea (control), y una bateria editada con su nombre, luego el codigo '
      'comun y luego un caso del banco cambian cada uno fuentes= y no sha256= (no se reutiliza)',
      misma == hoy and len(set([hoy] + editadas)) == 4
      and all(e.split()[3] == hoy.split()[3] and e.split()[4] != hoy.split()[4] for e in editadas),
      (misma == hoy, editadas, hoy))

vieja_inv = 'INVENTARIO %d baterias %s' % (len(baterias), hoy.split()[3])
check('I4 la linea INVENTARIO de la 1.36.0 (sin fuentes=) no se lee como inventario: no se reutiliza',
      mc.inventario_del_log(salida + vieja_inv + '\n') == ''
      and mc.inventario_sin_reutilizar(salida + vieja_inv + '\n') != '', vieja_inv)

check('I5 con dos salidas pegadas manda la ULTIMA linea INVENTARIO',
      mc.inventario_sin_reutilizar(salida + hoy + '\n' + salida + otra + '\n') != ''
      and mc.inventario_sin_reutilizar(salida + otra + '\n' + salida + hoy + '\n') == '', '')

zip_md = {
    'README.md': (b'[a](src/DesktopNode/README.md) y [b](docs/T.md#uso) y [c](https://github.com/x/y/blob/main/src/README.md)'
                  b' y [d](#ancla)\r\n```markdown\r\n- [e](conventions/delphi.md)\r\n```\r\n[f](MCP-delphi.groupproj)\r\n'),
    'docs/T.md': b'[g](../node/README.md) [h](../examples/vault/)\n',
    'node/README.md': b'(sources: [i](../src/RunJob))\n',
    'examples/vault/MEMORY.md': b'',
}
check('Z1 (D12) los enlaces relativos que no llegan a un miembro del zip, y solo esos',
      mc.enlaces_que_no_llegan(zip_md) == ['README.md:1 -> src/DesktopNode/README.md', 'README.md:5 -> MCP-delphi.groupproj',
                                           'node/README.md:1 -> ../src/RunJob'], mc.enlaces_que_no_llegan(zip_md))

MINI = '''import sys
sys.path.insert(0, %r)
import mcp_cliente as mc
b = mc.carpeta('mini')
open(b + '/servidor.log', 'w').close()
mc.check('uno', sys.argv[1] == 'verde', 'z' * 3000 + 'EL FINAL')
if sys.argv[2] == 'antes':
    mc.borra(b)
try:
    mc.fin('mini')
finally:
    mc.borra(b)
''' % mc.HERE
T = os.path.join(BASE, 'temp')
os.makedirs(T)
quedo = {}
for color, borra in (('verde', 'antes'), ('verde', 'en el finally de fin'), ('roja', 'antes'), ('roja', 'en el finally de fin')):
    mc.borra(os.path.join(T, 'delphi-mcp-tests'))
    p = subprocess.run([sys.executable, '-c', MINI, color, borra], capture_output=True, text=True,
                       stdin=subprocess.DEVNULL, env=dict(os.environ, TEMP=T, TMP=T), timeout=120)
    quedo[color, borra] = (p.returncode, 'EL FINAL' in p.stdout, 'NOTA' in p.stdout,
                           sorted(os.path.relpath(x, T) for x in glob.glob(os.path.join(T, '**', '*.log'), recursive=True)))
LA_SUYA = os.path.join('delphi-mcp-tests', 'roja_mini', 'servidor.log')
check('R1 una bateria roja deja su carpeta apartada y el final de un detalle largo; una verde, nada (tampoco si la '
      'borra en el finally de la salida de fin)',
      quedo == {(c, b): (0, False, False, []) if c == 'verde' else (1, True, True, [LA_SUYA]) for c, b in quedo}
      and len(quedo) == 4, (quedo, p.stderr))

mc.borra(BASE)
mc.fin('lo que mira release_check antes de reutilizar una regresion o publicar un zip (D06, D07 y D12 de la auditoria '
       'diferencial de la 1.36.0)')
