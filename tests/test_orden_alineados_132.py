"""1.32.0 (P6 del cierre): set before= / after= / index= de un control ALINEADO por su posicion lo pone ahi
tambien a la vista.

Medido el 7-dic-2026 (y en un informe de campo): tres TButton Align=Right en un TLayout; set index=3 del primero
movia su bloque y el layout no cambiaba - entre los alineados del mismo grupo el orden lo da su posicion (FMX.Types
AlignObjects/InsertBefore; la VCL igual), no el fichero -, y la respuesta decia que se coloco. Ahora las claves de
todo el grupo se empatan en la propuesta, el empate lo deshace el orden del fichero, el juez de la carga escribe
donde quedan y sus cajas lo comprueban.

  A1 FMX, tres Align=Right: set index=3 del primero y a la vista quedan en el orden del fichero (ROJO contra la
     1.31: el layout no cambiaba)
  A2 ...y la respuesta lo dice: alignedOrder de izquierda a derecha y DSGN-222
  A3 FMX, tres Align=Top: set before= del ultimo delante del primero, arriba del todo a la vista
  A4 VCL, tres alLeft: set after= y a la vista, de izquierda a derecha, el orden del fichero
  A5 (guarda, regla 7) dos sin alinear: el orden del fichero como antes, sin alignedOrder
  A6 VCL, un TStatusBar entre dos alBottom: su Align es el DEFECTO de su clase y el form no lo escribe; el grupo lo
     cuenta igual (el Align de la clase cargada, ALIGNED=) y a la vista queda donde el fichero (B4 del revisor de la
     1.32.0; ROJO contra la candidata anterior: el grupo salia sin el). Un TSplitter no vale aqui: es grafico, y la
     VCL lo guarda siempre delante de los de ventana (DSGN-136, medido)
"""
import glob
import os
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('orden_alineados_132')
JAIL = os.path.join(BASE, 'jail')
FMX = os.path.join(JAIL, 'fmx')
VCL = os.path.join(JAIL, 'vcl')
for c in (FMX, VCL):
    os.makedirs(c)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), con_render=True)
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='orden-alineados-132', t=300)


def d(**kw):
    return s.call('delphi_designer', kw, t=300)


def a_la_vista(path, nombres, eje):
    """Los nombres, ordenados por su sitio en el layout (eje 'x' o 'y')."""
    cajas = {b.get('name'): b for b in (mc.como_json(d(command='layout', path=path)) or {}).get('boxes', [])}
    return [n for n in sorted(nombres, key=lambda n: cajas.get(n, {}).get(eje, 10 ** 6))]


def en_fichero(path, nombres):
    t = mc.lee(path)
    return sorted(nombres, key=lambda n: t.find('object %s:' % n))


try:
    for _fw, _r in mc.espera_tablas(lambda tool, args, t=120: s.call(tool, args, t=t)):
        check('fixture: tabla del disenador %s lista' % _fw, mc.tabla_lista(_r), _r[:200])
    s.call('delphi_create', {'kind': 'project-fmx', 'name': 'Al', 'dir': FMX})
    F = (glob.glob(os.path.join(FMX, '*.fmx')) or [''])[0]
    r = d(command='insert', path=F, items=[
        {'classname': 'TLayout', 'component': 'Barra', 'props': 'Align=Top;Height=50'},
        {'classname': 'TButton', 'component': 'B1', 'parent': 'Barra', 'props': 'Align=Right'},
        {'classname': 'TButton', 'component': 'B2', 'parent': 'Barra', 'props': 'Align=Right'},
        {'classname': 'TButton', 'component': 'B3', 'parent': 'Barra', 'props': 'Align=Right'},
        {'classname': 'TLayout', 'component': 'T1', 'props': 'Align=Top;Height=30'},
        {'classname': 'TLayout', 'component': 'T2', 'props': 'Align=Top;Height=30'},
        {'classname': 'TLayout', 'component': 'T3', 'props': 'Align=Top;Height=30'}])
    B = ['B1', 'B2', 'B3']
    check('fixture FMX: tres Align=Right que a la vista NO estan en el orden del fichero (el insert pone cada nuevo '
          'a la izquierda)', not mc.fallo(r) and a_la_vista(F, B, 'x') != en_fichero(F, B),
          (r[:200], a_la_vista(F, B, 'x'), en_fichero(F, B)))

    # A1 / A2
    r = d(command='set', path=F, component='B1', index=3)
    j = mc.como_json(r) or {}
    check('A1 FMX Align=Right: set index=3 del primero y a la vista, de izquierda a derecha, el orden del fichero '
          '(ROJO contra la 1.31: el layout no cambiaba)',
          not mc.fallo(r) and en_fichero(F, B) == ['B2', 'B3', 'B1'] and a_la_vista(F, B, 'x') == ['B2', 'B3', 'B1'],
          (r[:400], a_la_vista(F, B, 'x'), en_fichero(F, B)))
    check('A2 ...y la respuesta lo dice: alignedOrder de izquierda a derecha y DSGN-222',
          j.get('alignedOrder') == ['B2', 'B3', 'B1'] and mc.es(str(j.get('alignedNote', '')), 'SN_DESIGNER_ORDEN_ALINEADO_FMT'),
          r[:500])

    # A3
    T = ['T1', 'T2', 'T3']
    r = d(command='set', path=F, component='T3', before='T1')
    check('A3 FMX Align=Top: set before= del ultimo delante del primero, y a la vista arriba del todo',
          not mc.fallo(r) and a_la_vista(F, T, 'y')[0] == 'T3' and a_la_vista(F, T, 'y') == en_fichero(F, T),
          (r[:400], a_la_vista(F, T, 'y'), en_fichero(F, T)))

    # A4
    s.call('delphi_create', {'kind': 'project-vcl', 'name': 'Av', 'dir': VCL})
    V = (glob.glob(os.path.join(VCL, '*.dfm')) or [''])[0]
    P = ['P1', 'P2', 'P3']
    r = d(command='insert', path=V, items=[{'classname': 'TPanel', 'component': n, 'props': 'Align=alLeft;Width=60'}
                                           for n in P])
    antes_vista = a_la_vista(V, P, 'x')
    r = d(command='set', path=V, component='P1', after='P3')
    check('A4 VCL alLeft: set after= del primero detras del ultimo, y a la vista de izquierda a derecha el orden del '
          'fichero',
          not mc.fallo(r) and en_fichero(V, P) == ['P2', 'P3', 'P1'] and a_la_vista(V, P, 'x') == ['P2', 'P3', 'P1'],
          (r[:400], antes_vista, a_la_vista(V, P, 'x'), en_fichero(V, P)))

    # A5 (guarda)
    r = d(command='insert', path=V, items=[{'classname': 'TButton', 'component': 'S1', 'props': 'Left=300;Top=10'},
                                           {'classname': 'TButton', 'component': 'S2', 'props': 'Left=300;Top=60'}])
    r = d(command='set', path=V, component='S2', before='S1')
    j = mc.como_json(r) or {}
    check('A5 (guarda) dos sin alinear: el orden del fichero como antes (DSGN-142), sin alignedOrder',
          not mc.fallo(r) and en_fichero(V, ['S1', 'S2']) == ['S2', 'S1'] and 'alignedOrder' not in j
          and mc.es(str(j.get('note', '')), 'SN_DESIGNER_ORDEN_NOTA'), r[:400])

    # A6
    r = d(command='insert', path=V, items=[{'classname': 'TPanel', 'component': 'D1', 'props': 'Align=alBottom;Height=30'},
                                           {'classname': 'TPanel', 'component': 'D2', 'props': 'Align=alBottom;Height=30'},
                                           {'classname': 'TStatusBar', 'component': 'SB'}])
    t = mc.lee(V)
    bloque = t.split('object SB: TStatusBar')[1].split('end')[0] if 'object SB:' in t else ''
    check('fixture: un TStatusBar insertado, sin linea Align (alBottom es el defecto de su clase)',
          not mc.fallo(r) and bloque != '' and 'Align' not in bloque, (r[:300], bloque))
    r = d(command='set', path=V, component='SB', after='D1')
    j = mc.como_json(r) or {}
    G = ['D1', 'SB', 'D2']
    check('A6 VCL: el TStatusBar (alBottom por defecto) cuenta en el grupo: alignedOrder lo lleva y a la vista, de '
          'arriba abajo, queda donde el fichero (ROJO contra la candidata anterior)',
          not mc.fallo(r) and j.get('alignedOrder') == G and en_fichero(V, G) == G and a_la_vista(V, G, 'y') == G,
          (r[:500], en_fichero(V, G), a_la_vista(V, G, 'y')))
finally:
    s.cierra()

mc.borra(BASE)
mc.fin('1.32.0: el orden de los alineados, tambien a la vista')
