"""1.35 (F2 del campo): una tanda de set con items se juzga en UNA carga del form si da lo mismo.

Informe de campo (16-dic-2026, servidor 1.34.0): 380 controles con la misma propiedad de texto en 10 .fmx, a 13 s
por entrada en la VM y tandas de 2. Medido aqui en un frame de 747 componentes: cada entrada costaba 2 pasadas del
ayudante del IDE (el juicio con lo puesto y el de sin), el 85-90 % de la llamada. Ahora PoneJuntos juzga la tanda
entera con UNA pasada con lo puesto y, si hace falta, otra sin; y solo vale si da LO MISMO que una detras de otra,
lo que se mide y no se supone: nada en otros componentes, nada del setter en su bloque ademas de lo puesto. Si no,
la de siempre, una detras de otra.

El juez de "lo mismo" en esta bateria: la MISMA tanda hecha con sets sueltos, uno detras de otro, desde el mismo
fichero, deja el fichero IDENTICO byte a byte.

  J1 tanda de componentes independientes: DSGN-255 (juntas), 2 pasadas del ayudante como mucho (los sueltos, 2 cada
     uno), y el fichero igual que con los sueltos (ROJO contra la 1.34: DSGN-221 y 2 pasadas por entrada)
  J2 tanda en la que una mueve a otro (el alto de un alTop realinea al alClient): la de siempre (DSGN-221), el vecino
     en othersWritten, y el fichero igual que con los sueltos
  J3 una entrada que no cambia nada y otra que si: juntas, la primera dice que no cambia, y el fichero igual
  J4 el mismo componente dos veces: la de siempre (DSGN-221), el segundo sobre lo que dejo el primero
  J5 una negada por la tabla: la negativa de siempre (entrada 2 de 2) y el fichero byte a byte
  J6 (guarda, regla 7) set de una y una tanda de UNA entrada, como antes (DSGN-221 en la de una)
  J7 una cuyo setter escribe MAS en su propio bloque (el Caption largo de un TLabel con AutoSize le cambia el Width):
     la de siempre (DSGN-221), nada en otros, y el fichero igual que con los sueltos - el paso 7 de PoneJuntos, que
     ninguna recorria (en J1 el Caption del rotulo no cambiaba nada; revisor de baterias de la 1.35)
"""
import atexit
import glob
import os
import time
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('set_juntas_135')
JAIL = os.path.join(BASE, 'jail')
VCL = os.path.join(JAIL, 'vcl')
SRV = os.path.join(BASE, 'srv')
os.makedirs(VCL)
atexit.register(mc.borra, BASE)  # tambien si algo lanza a mitad (revisor de la 1.35)
EXE = mc.copia_exe(SRV, con_render=True)
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='set-juntas-135', t=300)


def d(**kw):
    return s.call('delphi_designer', kw, t=300)


def pasadas():
    return mc.pasadas_del_ayudante(SRV)


def tanda_y_sueltos(f, items):
    """La tanda por items y la MISMA con sets sueltos, cada una desde el mismo fichero: (respuesta de la tanda,
    pasadas de la tanda, fichero tras la tanda, pasadas de los sueltos, fichero tras los sueltos)."""
    inicio = open(f, 'rb').read()
    p0 = pasadas()
    r = d(command='set', path=f, items=items)
    p1 = pasadas()
    tras_tanda = open(f, 'rb').read()
    # el fichero de antes, con OTRA marca de tiempo que la que recuerda el servidor
    time.sleep(1.1)
    with open(f, 'wb') as h:
        h.write(inicio)
    for e in items:
        if 'props' in e:
            d(command='set', path=f, component=e['component'], props=e['props'])
        else:
            d(command='set', path=f, component=e['component'], prop=e['prop'], value=e['value'])
    p2 = pasadas()
    tras_sueltos = open(f, 'rb').read()
    return r, p1 - p0, tras_tanda, p2 - p1, tras_sueltos


try:
    for _fw, _r in mc.espera_tablas(lambda tool, args, t=120: s.call(tool, args, t=t)):
        check('fixture: tabla del disenador %s lista' % _fw, mc.tabla_lista(_r), _r[:200])
    s.call('delphi_create', {'kind': 'project-vcl', 'name': 'Ju', 'dir': VCL})
    F = (glob.glob(os.path.join(VCL, '*.dfm')) or [''])[0]
    r = d(command='insert', path=F, items=[
        {'classname': 'TPanel', 'component': 'Cabecera', 'props': 'Align=alTop;Height=41'},
        {'classname': 'TMemo', 'component': 'Cuerpo', 'props': 'Align=alClient'},
        {'classname': 'TButton', 'component': 'Boton', 'parent': 'Cabecera'},
        {'classname': 'TEdit', 'component': 'Uno', 'parent': 'Cabecera', 'props': 'Left=100'},
        {'classname': 'TEdit', 'component': 'Dos', 'parent': 'Cabecera', 'props': 'Left=240'},
        {'classname': 'TLabel', 'component': 'Rotulo', 'parent': 'Cabecera', 'props': 'Left=380'}])
    check('fixture: un alTop con un boton, dos edits y un rotulo dentro, y un alClient',
          not mc.fallo(r) and 'object Rotulo: TLabel' in mc.lee(F), r[:300])

    # J1
    r, pt, ft, ps, fs = tanda_y_sueltos(F, [{'component': 'Uno', 'prop': 'Text', 'value': "'uno'"},
                                            {'component': 'Dos', 'prop': 'Hint', 'value': "'dos'"},
                                            {'component': 'Rotulo', 'prop': 'Caption', 'value': "'Rotulo'"},
                                            {'component': 'Boton', 'props': "Caption='Ok';Hint='h'"}])
    check('J1 tanda de componentes independientes: juntas (DSGN-255) en 2 pasadas del ayudante como mucho (los '
          'sueltos, 2 cada uno), y el fichero IDENTICO al de los sueltos (ROJO contra la 1.34: DSGN-221, 2 por entrada)',
          not mc.fallo(r) and mc.es(r, 'SN_DESIGNER_SET_ITEMS_JUNTAS_FMT') and 1 <= pt <= 2 and ps >= 4 * 2
          and ft == fs and b"Text = 'uno'" in ft, (r[:400], pt, ps, ft == fs))

    # J2
    r, pt, ft, ps, fs = tanda_y_sueltos(F, [{'component': 'Cabecera', 'prop': 'Height', 'value': '80'},
                                            {'component': 'Uno', 'prop': 'Text', 'value': "'otro'"}])
    j = mc.como_json(r) or {}
    otros = ((j.get('items') or [{}])[0].get('othersWritten') or [])
    check('J2 una mueve a otro (el alto del alTop realinea al alClient): la de siempre (DSGN-221), el vecino en '
          'othersWritten, y el fichero IDENTICO al de los sueltos',
          not mc.fallo(r) and mc.es(r, 'SN_DESIGNER_SET_ITEMS_FMT') and any(x.startswith('Cuerpo:') for x in otros)
          and ft == fs and b'Height = 80' in ft, (r[:500], ft == fs))

    # J3
    r, pt, ft, ps, fs = tanda_y_sueltos(F, [{'component': 'Uno', 'prop': 'Text', 'value': "'otro'"},
                                            {'component': 'Dos', 'prop': 'Text', 'value': "'tres'"}])
    j = mc.como_json(r) or {}
    items = j.get('items') or []
    check('J3 una que no cambia nada y otra que si: juntas, la primera dice que no cambia, y el fichero IDENTICO',
          not mc.fallo(r) and mc.es(r, 'SN_DESIGNER_SET_ITEMS_JUNTAS_FMT') and len(items) == 2
          and mc.es(str(items[0].get('note', '')), 'SN_DESIGNER_NADA_CAMBIA_FMT') and ft == fs
          and b"Text = 'tres'" in ft, (r[:500], ft == fs))

    # J4
    r, pt, ft, ps, fs = tanda_y_sueltos(F, [{'component': 'Uno', 'prop': 'Hint', 'value': "'a'"},
                                            {'component': 'Uno', 'prop': 'Text', 'value': "'b'"}])
    check('J4 el mismo componente dos veces: la de siempre (DSGN-221) y el fichero IDENTICO al de los sueltos',
          not mc.fallo(r) and mc.es(r, 'SN_DESIGNER_SET_ITEMS_FMT') and ft == fs and b"Text = 'b'" in ft,
          (r[:400], ft == fs))

    # J5
    antes = open(F, 'rb').read()
    r = d(command='set', path=F, items=[{'component': 'Uno', 'prop': 'Text', 'value': "'x'"},
                                        {'component': 'Dos', 'prop': 'NoExisteEsta', 'value': '1'}])
    check('J5 una negada por la tabla: la negativa de siempre (entrada 2 de 2) y el fichero byte a byte',
          mc.fallo(r) and mc.abre(r, 'SR_DESIGNER_ITEMS_ENTRADA_FMT')
          # (desde el primer numero: la etiqueta del trozo 0 dice DENIED y la del servidor, la de su clase)
          and '2' + mc.trozo_de_formato('SR_DESIGNER_ITEMS_ENTRADA_FMT', 1, 2) in r
          and open(F, 'rb').read() == antes, r[:400])

    # J7
    r, pt, ft, ps, fs = tanda_y_sueltos(F, [{'component': 'Rotulo', 'prop': 'Caption',
                                             'value': "'Un rotulo bastante mas largo que el de antes'"},
                                            {'component': 'Uno', 'prop': 'Hint', 'value': "'j7'"}])
    j = mc.como_json(r) or {}
    otros = [x for it in (j.get('items') or []) for x in (it.get('othersWritten') or [])]
    check('J7 una cuyo setter escribe mas en su bloque (el Width de un TLabel con AutoSize): la de siempre '
          '(DSGN-221), nada en otros, y el fichero IDENTICO al de los sueltos',
          not mc.fallo(r) and mc.es(r, 'SN_DESIGNER_SET_ITEMS_FMT') and not otros and ft == fs
          and b'Un rotulo bastante' in ft, (r[:600], ft == fs))

    # J6 (guarda, regla 7)
    r1 = d(command='set', path=F, component='Uno', prop='Hint', value="'g'")
    r2 = d(command='set', path=F, items=[{'component': 'Dos', 'prop': 'Hint', 'value': "'g2'"}])
    j1 = mc.como_json(r1) or {}
    check('J6 (guarda) set de una propiedad y una tanda de UNA entrada, como antes (la de una, DSGN-221)',
          not mc.fallo(r1) and j1.get('set') == 'Uno.Hint' and not mc.fallo(r2)
          and mc.es(r2, 'SN_DESIGNER_SET_ITEMS_FMT') and b"Hint = 'g2'" in open(F, 'rb').read(), (r1[:300], r2[:300]))
finally:
    s.cierra()

mc.fin('1.35: una tanda de set juzgada en UNA carga, si da lo mismo')
