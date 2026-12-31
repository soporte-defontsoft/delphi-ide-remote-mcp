# -*- coding: utf-8 -*-
r"""1.41: una lista de delphi_designer que coloca hermanos alineados, y una que mezcla textos con movimientos.

Los alineados (informe de campo del 30-dic-2026): nueve botones Align=Left de una barra, cada uno con su Position.X, en UN
insert items=, salian en otro orden, contestando OK. Uno alineado se recoloca con cada sitio que se le pone, y a los de
alrededor con el: el tercero se comparaba con el segundo ya apretado, no con el sitio que pidio. En la VCL, igual, y en
set items= tambien. Ahora se colocan todos a la vez por el sitio pedido, como los ordena la carga de un fichero.

Los textos (informe del 28-dic): un Text o un StyleLookup entre movimientos mandaba la lista ENTERA de una en una, dos
cargas del form por entrada: 25 entradas en un form de 270 controles, 14,8 s, y partida a mano, 2,0. Ahora va junta si
los textos, ellos solos, no tocan nada mas que su linea, y eso se mide.

  A1 FMX, insert de nueve Align=Left con su sitio justo (0, 30, 64...): en el orden pedido, y cada uno en ese sitio
  A2 FMX, insert de cuatro, pedidos del ultimo al primero y con sitios cortos (30, 20, 10, 0): el orden de sus sitios
  A3 FMX, set de los sitios de cuatro que estan en orden, al reves
  A4 FMX, dos Align=Right: el de sitio menor, a la izquierda
  A5 FMX, control: Margins.Left no es un sitio (el orden sigue siendo el de los sitios)
  A6 FMX, insert de dos en una barra que ya tenia tres: el sitio de los de antes cuenta (segundo lector de la 1.41: uno
     viejo acababa entre los dos nuevos)
  A7 FMX, set que cambia el sitio de dos de esos cinco: los otros tres, donde estaban
  A8 FMX, Left, LeftTop y LeftCenter van en la misma fila: tambien en el orden de sus sitios
  B1, B2, B3, B6, B7 como A1, A2, A3, A6 y A7, en la VCL (alLeft, Left)
  B4 VCL, control: el ancho pedido a un alTop no se guarda, y con un boton anclado dentro la lista va de una en una (DSGN-221)
  T1 un Caption y un Left movido, en un panel con un anclado: juntas (DSGN-277), con el texto y el sitio pedidos
  T2 ...y el mismo form, byte a byte, que las mismas entradas de una en una
  T3 control: un Caption que SI mueve (una etiqueta con AutoSize): de una en una (DSGN-221), como siempre

Rojo contra la 1.40.0: A1, A2, A3, A4, A5, A6, A7, A8, B1, B3, B6, B7, T1. (B2, no: alli salia bien de casualidad.)

Uso:  python tests/python/test_alineados_141.py [exe]
"""
import os, re, shutil
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('alineados_141')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), con_render=True)
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='alineados-141', t=300)
SITIOS = [0, 30, 64, 178, 208, 252, 286, 346, 392]
ANCHOS = [30, 34, 114, 30, 44, 34, 60, 46, 50]
FMX = {'marco': 'fmx', 'ext': '.fmx', 'x': 'Position.X', 'ancho': 'Size.Width', 'izq': 'Left', 'arriba': 'Top', 'barra': 'TLayout'}
VCL = {'marco': 'vcl', 'ext': '.dfm', 'x': 'Left', 'ancho': 'Width', 'izq': 'alLeft', 'arriba': 'alTop', 'barra': 'TPanel'}


def disena(orden, form, items):
    return s.call('delphi_designer', {'command': orden, 'path': form, 'items': items}, t=300)


def proyecto(m, nombre):
    """Un proyecto nuevo de ese marco; su form."""
    d = os.path.join(JAIL, nombre)
    r = s.call('delphi_create', {'kind': 'project-' + m['marco'], 'name': 'App', 'dir': d})
    f = os.path.join(d, 'UMain' + m['ext'])
    check('fixture: el proyecto %s nace' % nombre, not mc.fallo(r) and os.path.isfile(f), r[:300])
    return f


def barra(m, nombre):
    return {'classname': m['barra'], 'component': nombre, 'props': 'Align=' + m['arriba']}


def boton(m, nombre, padre, sitio, ancho, align=None):
    return {'classname': 'TButton', 'component': nombre, 'parent': padre,
            'props': 'Align=%s;%s=%d;%s=%d' % (align or m['izq'], m['x'], sitio, m['ancho'], ancho)}


def colocado(m, nombre, padre, sitio, ancho):
    """...con el Align lo ultimo: asi quedaban en su orden tambien en la 1.40."""
    return {'classname': 'TButton', 'component': nombre, 'parent': padre,
            'props': '%s=%d;%s=%d;Align=%s' % (m['x'], sitio, m['ancho'], ancho, m['izq'])}


def sitios(form, nombres, x):
    """El sitio en X de esos componentes, segun el fichero."""
    t = open(form, encoding='utf-8-sig').read()
    out = []
    for n in nombres:
        o = re.search(r'object %s: \w+\r?\n((?:\s+[\w.]+ = [^\r\n]*\r?\n)*)' % n, t)
        v = o and re.search(r'^\s+%s = (-?[\d.]+)' % re.escape(x), o[1], re.M)
        out.append(float(v[1]) if v else None if not o else 0.0)
    return out


def en_orden(form, nombres, x):
    """Si de izquierda a derecha van en ese orden, sin dos en el mismo sitio."""
    v = sitios(form, nombres, x)
    return None not in v and all(a < b for a, b in zip(v, v[1:]))


try:
    for m, p in ((FMX, 'A'), (VCL, 'B')):
        F = proyecto(m, 'de_' + m['marco'])
        nueve = ['b%d' % k for k in range(9)]
        r = disena('insert', F, [barra(m, 'Barra')] + [boton(m, nueve[k], 'Barra', SITIOS[k], ANCHOS[k]) for k in range(9)])
        v = sitios(F, nueve, m['x'])
        # (en la VCL, el borde del panel: un pixel)
        check('%s1 %s, insert de nueve alineados a la izquierda: en el orden de sus sitios, y en ellos' % (p, m['marco']),
              not mc.fallo(r) and en_orden(F, nueve, m['x']) and all(0 <= a - b <= 1 for a, b in zip(v, SITIOS)), (v, r[:300]))
        cortos = ['c%d' % k for k in range(4)]
        r = disena('insert', F, [barra(m, 'Otra')] + [boton(m, cortos[k], 'Otra', 10 * k, 50) for k in (3, 2, 1, 0)])
        check('%s2 %s, insert de cuatro, del ultimo al primero y con sitios cortos: el orden de sus sitios' % (p, m['marco']),
              not mc.fallo(r) and en_orden(F, cortos, m['x']), (sitios(F, cortos, m['x']), r[:300]))
        puestos = ['p%d' % k for k in range(4)]
        r = disena('insert', F, [barra(m, 'Quinta')] + [colocado(m, puestos[k], 'Quinta', 50 * k, 50) for k in range(4)])
        check('fixture: cuatro alineados, en su orden', not mc.fallo(r) and en_orden(F, puestos, m['x']), (sitios(F, puestos, m['x']), r[:300]))
        r = disena('set', F, [{'component': puestos[k], 'prop': m['x'], 'value': str(30 - 10 * k)} for k in range(4)])
        check('%s3 %s, set de sus sitios al reves de como estan: el orden pedido' % (p, m['marco']),
              not mc.fallo(r) and en_orden(F, puestos[::-1], m['x']), (sitios(F, puestos, m['x']), r[:300]))
        cinco = ['v0', 'v1', 'v2', 'n0', 'n1']
        r = disena('insert', F, [barra(m, 'Sexta')] + [colocado(m, cinco[k], 'Sexta', 50 * k, 50) for k in range(3)])
        check('fixture: tres en la barra', not mc.fallo(r) and en_orden(F, cinco[:3], m['x']), (sitios(F, cinco[:3], m['x']), r[:300]))
        r = disena('insert', F, [boton(m, cinco[k], 'Sexta', 50 * k, 50) for k in (3, 4)])
        check('%s6 %s, insert de dos en una barra que ya tenia tres: los cinco, en el orden de sus sitios' % (p, m['marco']),
              not mc.fallo(r) and en_orden(F, cinco, m['x']), (sitios(F, cinco, m['x']), r[:300]))
        r = disena('set', F, [{'component': 'v1', 'prop': m['x'], 'value': '150'}, {'component': 'n0', 'prop': m['x'], 'value': '50'}])
        check('%s7 %s, set que cambia el sitio de dos de los cinco: los otros tres, donde estaban' % (p, m['marco']),
              not mc.fallo(r) and en_orden(F, ['v0', 'n0', 'v2', 'v1', 'n1'], m['x']), (sitios(F, cinco, m['x']), r[:300]))
        if m is FMX:
            fila = ['f%d' % k for k in range(5)]
            r = disena('insert', F, [barra(m, 'Septima')] + [boton(m, fila[k], 'Septima', 40 * k, 40, al)
                                                             for k, al in enumerate(('Left', 'LeftTop', 'Left', 'LeftCenter', 'Left'))])
            check('A8 fmx, Left, LeftTop y LeftCenter en la misma fila: en el orden de sus sitios',
                  not mc.fallo(r) and en_orden(F, fila, m['x']), (sitios(F, fila, m['x']), r[:300]))
            r = disena('insert', F, [barra(m, 'Tercera')] + [boton(m, n, 'Tercera', x, 80, 'Right') for n, x in (('d0', 100), ('d1', 300))])
            check('A4 fmx, dos alineados a la derecha: el de sitio menor, a la izquierda',
                  not mc.fallo(r) and en_orden(F, ['d0', 'd1'], m['x']), (sitios(F, ['d0', 'd1'], m['x']), r[:300]))
            pide = [boton(m, 'e%d' % k, 'Cuarta', 10 * k, 50) for k in range(3)]
            for k in range(3):
                pide[k]['props'] += ';Margins.Left=%d' % (30 - 10 * k)
            r = disena('insert', F, [barra(m, 'Cuarta')] + pide)
            check('A5 fmx, control: Margins.Left no es un sitio',
                  not mc.fallo(r) and en_orden(F, ['e0', 'e1', 'e2'], m['x']) and 'Margins.Left = 30' in open(F, encoding='utf-8-sig').read(),
                  (sitios(F, ['e0', 'e1', 'e2'], m['x']), r[:300]))

    # la VCL: un panel ALTO con un anclado a la derecha dentro
    F = proyecto(VCL, 'mezcla')
    r = disena('insert', F, [
        {'classname': 'TPanel', 'component': 'Alto', 'props': 'Align=alTop;Height=60'},
        {'classname': 'TButton', 'component': 'Anclado', 'parent': 'Alto', 'props': 'Left=400;Top=10;Anchors=[akTop,akRight]'},
        {'classname': 'TPanel', 'component': 'Caja', 'props': 'Left=20;Top=100;Width=300;Height=80'},
        {'classname': 'TButton', 'component': 'Dentro', 'parent': 'Caja', 'props': 'Left=200;Top=10;Anchors=[akTop,akRight]'},
        {'classname': 'TButton', 'component': 'Suelto', 'props': 'Left=20;Top=200'},
        {'classname': 'TLabel', 'component': 'Etiqueta', 'props': 'Left=20;Top=250'}])
    check('fixture: el form de la mezcla', not mc.fallo(r), r[:300])
    r = disena('set', F, [{'component': 'Alto', 'prop': 'Width', 'value': '300'}, {'component': 'Suelto', 'prop': 'Left', 'value': '30'}])
    check('B4 vcl, control: un ancho que su Align no guarda, y uno que se mueve por el: de una en una',
          mc.es(r, 'SN_DESIGNER_SET_ITEMS_FMT') and sitios(F, ['Anclado'], 'Left') == [400.0], (sitios(F, ['Anclado'], 'Left'), r[-700:]))
    G = os.path.join(JAIL, 'mezcla', 'UOtro.dfm')
    shutil.copy(F, G)
    shutil.copy(F[:-4] + '.pas', G[:-4] + '.pas')
    entradas = [{'component': 'Caja', 'prop': 'Width', 'value': '360'}, {'component': 'Suelto', 'prop': 'Caption', 'value': "'Hola'"},
                {'component': 'Suelto', 'prop': 'Left', 'value': '44'}]
    r = disena('set', F, entradas)
    t = open(F, encoding='utf-8-sig').read()
    check('T1 un texto entre movimientos: juntas, con el texto, el sitio y lo que movio el panel',
          mc.es(r, 'SN_DESIGNER_SET_ITEMS_EN_ORDEN_FMT') and "Caption = 'Hola'" in t and
          sitios(F, ['Suelto', 'Dentro'], 'Left') == [44.0, 260.0], (sitios(F, ['Suelto', 'Dentro'], 'Left'), r[-700:]))
    for e in entradas:
        r = s.call('delphi_designer', dict(e, command='set', path=G), t=300)
        check('fixture: %s.%s, suelta' % (e['component'], e['prop']), not mc.fallo(r), r[:300])
    check('T2 ...y el form, byte a byte, el de las mismas entradas de una en una', open(F, 'rb').read() == open(G, 'rb').read(), (F, G))
    r = disena('set', F, [{'component': 'Etiqueta', 'prop': 'Caption', 'value': "'Una etiqueta mucho mas larga'"},
                          {'component': 'Caja', 'prop': 'Width', 'value': '300'}])
    check('T3 control: un texto que mueve (AutoSize): de una en una, y la nota dice cual es',
          mc.es(r, 'SN_DESIGNER_SET_ITEMS_FMT') and 'Etiqueta.Caption' in str((mc.como_json(r) or {}).get('note')) and
          sitios(F, ['Dentro'], 'Left') == [200.0], (sitios(F, ['Dentro'], 'Left'), r[-700:]))
finally:
    s.cierra()
mc.fin('alineados y mezcla 1.41')
