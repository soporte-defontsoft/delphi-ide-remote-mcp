# -*- coding: utf-8 -*-
r"""W3l de la 1.35 (Z3a#4 y Z3a#6 de las revisiones del 17-dic, medidos el 18-dic por un agente con
sondas y relanzados): lo que el juez del IDE escribe en un componente que el gesto toca, y en el que
se mueve.

  D1 (Z3a#4) un TMemo alClient con su bloque escrito a mano en otro orden (Align antes que Top), vecino
     de un panel alTop; `set Panel1 Height=80`: el memo realineado no repite ninguna propiedad y cada
     una de las que othersWritten dice escritas esta en su bloque. ROJA contra el build sin el arreglo:
     `Top` dos veces (la insercion y la sustitucion caian en la misma linea y la segunda pisaba la
     primera), TabOrder dicho y no escrito.
  D2 (Z3a#6) `set PanelC parent=PanelB` de un panel alClient de un padre de 200x100 a uno de 400x300:
     el movido sale con el tamano de su padre nuevo (398x298, lo que escribe el IDE) y sin Explicit*;
     su hijo, 396x296. ROJA: el movido se quedaba 198x98 con sus Explicit* y su hijo mayor que el.
  D3 control: el mismo D1 con el bloque en el orden del IDE: igual que siempre, sin repetidas y Top 80.
  (D1 pide ademas que othersWritten diga algo del memo y que su Top quede en 80: con la lista vacia
  pasaba en vacio; M5 del revisor del paisaje de la ronda de la 1.35)
  D4 (M1 del revisor de correccion de la ronda) line/endLine de set parent= son las del bloque del
     movido como queda escrito: eran las de antes del juez del orden y de lo que hizo en otros.
  D5 (L1 de la misma ronda) othersWritten / othersRemoved no nombran al movido (dicen OTROS,
     DSGN-207): lo suyo va en loadWritten / loadRemoved con DSGN-270.

Uso:  python tests/test_set_mover_juez_135.py [ruta-a-DelphiLspMcp.exe]
"""
import glob
import os
import sys
import mcp_cliente as mc
from mcp_cliente import check

TITULO = '1.35: W3l, el juez en el componente que el gesto toca y en el que se mueve'
exe_src = sys.argv[1] if len(sys.argv) > 1 else None
BASE = mc.carpeta('set-mover-juez-135')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), src=exe_src, con_render=True)
srv = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='juez135', t=300)


def dsg(**kw):
    return srv.call('delphi_designer', kw, t=300)


def proyecto(sub):
    carpeta = os.path.join(JAIL, sub)
    r = srv.call('delphi_create', {'kind': 'project-vcl', 'name': 'P', 'dir': carpeta})
    assert mc.abre(r, 'SK_CREATE_CREADO_PROYECTO_FMT'), r[:300]
    return glob.glob(os.path.join(carpeta, '*.dfm'))[0]


def bloque(texto, nombre):
    """Las lineas del bloque 'object <nombre>:', por su sangria."""
    lineas = texto.splitlines()
    for i, l in enumerate(lineas):
        t = l.strip().split()
        if len(t) > 1 and t[0] in ('object', 'inherited', 'inline') and t[1].rstrip(':') == nombre:
            ind = len(l) - len(l.lstrip())
            out = [l]
            for m in lineas[i + 1:]:
                out.append(m)
                if m.strip() == 'end' and len(m) - len(m.lstrip()) == ind:
                    break
            return out
    return []


def donde(texto, nombre):
    """(primera, ultima) linea 1-based del bloque 'object <nombre>:'."""
    lineas = texto.splitlines()
    for i, l in enumerate(lineas):
        t = l.strip().split()
        if len(t) > 1 and t[0] in ('object', 'inherited', 'inline') and t[1].rstrip(':') == nombre:
            ind = len(l) - len(l.lstrip())
            for k in range(i + 1, len(lineas)):
                if lineas[k].strip() == 'end' and len(lineas[k]) - len(lineas[k].lstrip()) == ind:
                    return i + 1, k + 1
    return None


def propias(lineas):
    """Las propiedades del propio bloque (no las de sus hijos): las de su primer nivel."""
    if not lineas:
        return []
    ind = len(lineas[0]) - len(lineas[0].lstrip()) + 2
    return [l.strip() for l in lineas[1:-1] if len(l) - len(l.lstrip()) == ind and ' = ' in l]


def memo_a_mano(form, props):
    texto = mc.lee(form)
    viejo = '\r\n'.join(bloque(texto, 'Memo1'))
    nuevo = '\r\n'.join(['  object Memo1: TMemo'] + ['    ' + p for p in props] + ['  end'])
    assert viejo in texto, 'no esta el bloque del memo'
    with open(form, 'wb') as f:
        f.write(texto.replace(viejo, nuevo).encode('utf-8'))


try:
    for fw, r in mc.espera_tablas(lambda tool, args, t=120: srv.call(tool, args, t=t)):
        assert mc.tabla_lista(r), (fw, r[:300])

    for etiqueta, orden in (('D1', ['Align = alClient', 'Top = 41', 'Height = 379']),
                            ('D3', ['Left = 0', 'Top = 41', 'Width = 620', 'Height = 379', 'Align = alClient',
                                    'TabOrder = 1'])):
        form = proyecto(etiqueta.lower())
        r = dsg(command='insert', path=form, items=[
            {'classname': 'TPanel', 'component': 'Panel1', 'props': 'Align=alTop;Height=41'},
            {'classname': 'TMemo', 'component': 'Memo1', 'props': 'Align=alClient'}])
        assert not mc.rechazado(r), r[:300]
        memo_a_mano(form, orden)
        r = dsg(command='set', path=form, component='Panel1', prop='Height', value='80')
        j = mc.como_json(r)
        props = propias(bloque(mc.lee(form), 'Memo1'))
        nombres = [p.split(' = ')[0] for p in props]
        repetidas = sorted({n for n in nombres if nombres.count(n) > 1})
        dichas = [w.split(': ', 1)[1] for w in (j.get('othersWritten') or []) if w.startswith('Memo1: ')]
        if etiqueta == 'D1':
            check('D1 un bloque escrito a mano (Align antes que Top) y set Panel1 Height=80: ninguna propiedad '
                  'repetida en el memo realineado', not mc.rechazado(r) and not repetidas, (repetidas, props))
            check('D1 ...y othersWritten dice algo del memo, y cada propiedad que dice escrita esta en su '
                  'bloque, Top = 80 entre ellas', len(dichas) > 0 and all(d in props for d in dichas)
                  and 'Top = 80' in props, (dichas, props))
        else:
            check('D3 control: el bloque en el orden del IDE, igual que siempre: sin repetidas y Top = 80',
                  not mc.rechazado(r) and not repetidas and 'Top = 80' in props, props)

    form = proyecto('d2')
    r = dsg(command='insert', path=form, items=[
        {'classname': 'TPanel', 'component': 'PanelA', 'props': 'Left=0;Top=0;Width=200;Height=100'},
        {'classname': 'TPanel', 'component': 'PanelB', 'props': 'Left=0;Top=150;Width=400;Height=300'},
        {'classname': 'TPanel', 'component': 'PanelC', 'parent': 'PanelA', 'props': 'Align=alClient'},
        {'classname': 'TMemo', 'component': 'Memo1', 'parent': 'PanelC', 'props': 'Align=alClient'}])
    assert not mc.rechazado(r), r[:300]
    r = dsg(command='set', path=form, component='PanelC', parent='PanelB')
    texto = mc.lee(form)
    movido = propias(bloque(texto, 'PanelC'))
    hijo = propias(bloque(texto, 'Memo1'))
    check('D2 set PanelC parent=PanelB (alClient, de 200x100 a 400x300): el movido con el tamano del padre '
          'nuevo, 398x298 como lo escribe el IDE', not mc.rechazado(r) and 'Width = 398' in movido
          and 'Height = 298' in movido, (r[:300], movido))
    check('D2 ...sin sus Explicit* viejos, y su hijo 396x296',
          not any(p.startswith('Explicit') for p in movido) and 'Width = 396' in hijo and 'Height = 296' in hijo,
          (movido, hijo))
    j = mc.como_json(r)
    check('D4 line/endLine de set parent= son las del bloque del movido como queda escrito',
          (j.get('line'), j.get('endLine')) == donde(texto, 'PanelC'), (j.get('line'), j.get('endLine'),
                                                                        donde(texto, 'PanelC')))
    otros = (j.get('othersWritten') or []) + (j.get('othersRemoved') or [])
    suyas = (j.get('loadWritten') or []) + (j.get('loadRemoved') or [])
    check('D5 othersWritten / othersRemoved no nombran al movido; lo suyo va en loadWritten / loadRemoved '
          'con DSGN-270', not any(w.startswith('PanelC: ') for w in otros) and len(suyas) > 0
          and all(w.startswith('PanelC: ') for w in suyas) and mc.abre(j.get('loadNote', ''),
                                                                     'SN_DESIGNER_MOVIDO_CARGA_FMT'),
          (otros, suyas, j.get('loadNote')))
finally:
    srv.cierra()
    mc.borra(BASE)

mc.fin(TITULO)
