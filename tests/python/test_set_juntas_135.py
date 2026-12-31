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
  J2 (1.38, R5: cuatro informes de campo en un dia) tanda de tamanos en la que una mueve a otro (el alto de un alTop
     realinea al alClient): tambien en UNA carga (DSGN-277), el vecino en othersWritten de la TANDA, y el fichero igual
     que con los sueltos (ROJO contra la 1.37: DSGN-221 y 2 pasadas por entrada)
  J3 una entrada que no cambia nada y otra que si: juntas, la primera dice que no cambia, y el fichero igual
  J4 (1.38) el mismo componente en dos entradas, como lo mandan los modelos locales: en UNA carga (DSGN-255), y el
     fichero igual que con los sueltos. La MISMA propiedad dos veces, no: una detras de otra, y dice por que
  J5 una negada por la tabla: la negativa de siempre (entrada 2 de 2) y el fichero byte a byte
  J6 (guarda, regla 7) set de una y una tanda de UNA entrada, como antes (DSGN-221 en la de una)
  J7 una cuyo setter escribe MAS en su propio bloque (el Caption largo de un TLabel con AutoSize le cambia el Width):
     la de siempre (DSGN-221), nada en otros, y el fichero igual que con los sueltos - el paso 7 de PoneJuntos, que
     ninguna recorria (en J1 el Caption del rotulo no cambiaba nada; revisor de baterias de la 1.35)
  J8 (1.38) una con texto y algo que mueve a otros: juntas desde la 1.41 si el texto, el solo, no mueve nada (3 pasadas:
     con lo puesto, sin nada y con los textos solos); si mueve, una detras de otra, T3 de test_alineados_141
  J9 (1.38) una nota que se repite va ENTERA la primera vez y despues solo su codigo
  J10 (1.38, revisor) un valor que el form no se queda (el Width de un panel alTop) y que al ponerse mueve a otro (su boton
      de la derecha): el fichero de los sueltos, con el boton en su sitio (la primera version lo dejaba fuera del panel)
  J11 (1.38, revisor) dos Align de la VCL: el fichero de los sueltos, con sus Explicit*
  J12 (1.38, informe de campo del 26-dic) los eventos del propio form (OnCreate) con los de sus botones: sueltos los suyos y
     juntos los demas; con otra propiedad suya, una detras de otra; un metodo que no esta, la negativa de siempre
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


def raiz_del(f):
    """(nombre, clase) del form"""
    return [x.strip() for x in open(f, encoding='utf-8-sig').readline().split(None, 1)[1].split(':')]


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
                                            {'component': 'Uno', 'props': 'Left=110;Top=9'},
                                            {'component': 'Dos', 'prop': 'Width', 'value': '90'}])
    j = mc.como_json(r) or {}
    otros = j.get('othersWritten') or []
    check('J2 una mueve a otro (el alto del alTop realinea al alClient): en UNA carga (DSGN-277, 2 pasadas como mucho), '
          'el vecino en othersWritten de la tanda, y el fichero IDENTICO al de los sueltos (ROJO contra la 1.37)',
          not mc.fallo(r) and mc.es(str(j.get('note')), 'SN_DESIGNER_SET_ITEMS_EN_ORDEN_FMT') and 1 <= pt <= 2
          and any(x.startswith('Cuerpo:') for x in otros) and mc.es(str(j.get('othersNote')), 'SN_DESIGNER_EN_OTROS')
          and not any('othersWritten' in it for it in j.get('items') or [])
          and ft == fs and b'Height = 80' in ft, (r[:700], pt, ps, ft == fs))

    # J3
    r, pt, ft, ps, fs = tanda_y_sueltos(F, [{'component': 'Uno', 'prop': 'Text', 'value': "'uno'"},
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
    j = mc.como_json(r) or {}
    check('J4 el mismo componente en dos entradas: en UNA carga (DSGN-255), UNA vez en items con las dos propiedades, y '
          'el fichero IDENTICO al de los sueltos (ROJO contra la 1.37: DSGN-221)',
          not mc.fallo(r) and mc.es(str(j.get('note')), 'SN_DESIGNER_SET_ITEMS_JUNTAS_FMT') and j.get('set') == ['Uno']
          and [p['prop'] for p in j['items'][0]['props']] == ['Hint', 'Text'] and ft == fs and b"Text = 'b'" in ft,
          (r[:500], ft == fs))
    r, pt, ft, ps, fs = tanda_y_sueltos(F, [{'component': 'Dos', 'prop': 'Width', 'value': '95'},
                                            {'component': 'Dos', 'prop': 'Width', 'value': '97'}])
    j = mc.como_json(r) or {}
    check('J4 ...y la MISMA propiedad dos veces: una detras de otra (DSGN-221), diciendo por que, y queda la segunda',
          not mc.fallo(r) and mc.es(str(j.get('note')), 'SN_DESIGNER_SET_ITEMS_FMT')
          and mc.trozos_de_formato('SF_DESIGNER_TANDA_DOS_VECES')[0] in r and ft == fs and b'Width = 97' in ft, (r[:700], ft == fs))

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

    # J8
    r, pt, ft, ps, fs = tanda_y_sueltos(F, [{'component': 'Uno', 'prop': 'Text', 'value': "'mezcla'"},
                                            {'component': 'Cabecera', 'prop': 'Height', 'value': '70'}])
    j = mc.como_json(r) or {}
    check('J8 un texto que no mueve nada y algo que mueve a otros: juntas (DSGN-277) en 3 pasadas del ayudante como mucho, '
          'y el fichero IDENTICO al de los sueltos (ROJO contra la 1.40.0: DSGN-221)',
          not mc.fallo(r) and mc.es(str(j.get('note')), 'SN_DESIGNER_SET_ITEMS_EN_ORDEN_FMT') and 1 <= pt <= 3
          and ft == fs and b"Text = 'mezcla'" in ft, (r[-700:], pt, ps, ft == fs))

    # J9
    r = d(command='set', path=F, items=[{'component': 'Uno', 'prop': 'TabStop', 'value': 'True'},
                                        {'component': 'Dos', 'prop': 'TabStop', 'value': 'True'},
                                        {'component': 'Boton', 'prop': 'TabStop', 'value': 'True'},
                                        {'component': 'Boton', 'prop': 'Width', 'value': '81'}])
    notas = [p.get('notStored', '') for it in (mc.como_json(r) or {}).get('items') or [] for p in it.get('props') or []
             if p.get('notStored')]
    check('J9 la misma nota en tres entradas: entera la primera vez y despues solo su codigo (ROJO contra la 1.37: tres)',
          len(notas) == 3 and all(mc.es(n, 'SN_DESIGNER_IDE_NO_GUARDA_FMT') for n in notas)
          and len(notas[0]) > 100 and all(len(n) < 60 for n in notas[1:]), (notas, r[:300]))

    # J10
    r = d(command='insert', path=F, classname='TButton', component='Derecha', parent='Cabecera',
          props='Left=300;Top=8;Width=60;Height=22;Anchors=[akTop, akRight]')
    check('J10 (fixture) un boton pegado a la derecha del panel alTop', not mc.fallo(r), r[:300])
    antes = open(F, 'rb').read()
    r, pt, ft, ps, fs = tanda_y_sueltos(F, [{'component': 'Cabecera', 'prop': 'Width', 'value': '900'},
                                            {'component': 'Uno', 'prop': 'Tag', 'value': '2'}])
    j = mc.como_json(r) or {}
    check('J10 un valor que el form no se queda y que mueve a otro: como los sueltos, con el boton en su sitio, y la nota '
          'dice cual', ft == fs and b'Left = 300' in ft and mc.es(str(j.get('note')), 'SN_DESIGNER_SET_ITEMS_FMT')
          and 'Cabecera.Width' in str(j.get('note')), (r[-600:], ft == fs, ft.decode('latin-1')[-1200:]))
    with open(F, 'wb') as h:
        h.write(antes)

    # J11
    r, pt, ft, ps, fs = tanda_y_sueltos(F, [{'component': 'Cuerpo', 'prop': 'Align', 'value': 'alLeft'},
                                            {'component': 'Uno', 'prop': 'Align', 'value': 'alBottom'}])
    check('J11 dos Align de la VCL: el fichero de los sueltos', not mc.fallo(r) and ft == fs and ft != antes, (r[-600:], ft == fs))
    time.sleep(1.1)
    with open(F, 'wb') as h:
        h.write(antes)

    # J12
    for m in ('Abre', 'Ensena', 'Pulsa'):
        r = s.call('delphi_edit', {'path': F[:-4] + '.pas', 'insert': 'metodo', 'inclass': raiz_del(F)[1], 'visibility': 'published',
                                   'code': 'procedure %s(Sender: TObject);\nbegin\n  Tag := 1;\nend;' % m})
        check('fixture: el metodo %s' % m, not mc.fallo(r), r[:300])
    RAIZ = raiz_del(F)[0]
    r, pt, ft, ps, fs = tanda_y_sueltos(F, [{'component': 'Boton', 'prop': 'OnClick', 'value': 'Pulsa'},
                                            {'component': RAIZ, 'prop': 'OnCreate', 'value': 'Abre'},
                                            {'component': 'Uno', 'props': "Text='x';OnChange=Pulsa"},
                                            {'component': 'Dos', 'prop': 'OnChange', 'value': 'Pulsa'},
                                            {'component': RAIZ, 'prop': 'OnShow', 'value': 'Ensena'}])
    j = mc.como_json(r) or {}
    check('J12 los eventos del propio form con los de los demas: juntas (DSGN-255) en 6 pasadas como mucho, cada uno en su sitio '
          'de la respuesta y el fichero de los sueltos (ROJO sin el arreglo: 3 por entrada)',
          not mc.fallo(r) and mc.es(r, 'SN_DESIGNER_SET_ITEMS_JUNTAS_FMT') and 1 <= pt <= 6 and ps >= 10 and ft == fs
          and j.get('set') == ['Boton', RAIZ, 'Uno', 'Dos'] and b'OnShow = Ensena' in ft and b'OnCreate = Abre' in ft,
          (r[:500], pt, ps, ft == fs))
    r, pt, ft, ps, fs = tanda_y_sueltos(F, [{'component': RAIZ, 'props': 'OnShow=nil;Width=700'},
                                            {'component': 'Uno', 'prop': 'Text', 'value': "'y'"}])
    check('J12 (guarda) la raiz con su tamano ademas: una detras de otra, y el fichero de los sueltos', not mc.fallo(r) and
          mc.es(r, 'SN_DESIGNER_SET_ITEMS_FMT') and ft == fs and b'OnShow' not in ft and b"Text = 'y'" in ft, (r[:500], ft == fs))
    con = open(F, 'rb').read()
    r = d(command='set', path=F, items=[{'component': RAIZ, 'prop': 'OnCreate', 'value': 'NoEsta'},
                                        {'component': 'Uno', 'prop': 'Text', 'value': "'z'"}])
    check('J12 (guarda) un metodo que no esta: la negativa de siempre, con su entrada, y nada escrito',
          mc.abre(r, 'SR_DESIGNER_ITEMS_ENTRADA_FMT') and 'NoEsta' in r and open(F, 'rb').read() == con, r[:400])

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
