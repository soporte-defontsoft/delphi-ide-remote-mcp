"""1.32.0 (P2 del cierre): delphi_designer set con items - varios componentes en UNA escritura, todo o nada.

Medido en un informe de campo (3-dic-2026): unas 50 llamadas para colocar un tiquet, un set por componente. set
toma ahora items: una lista de {component, prop, value} o {component, props}, cada uno juzgado como un set suelto
(PoneEnMemoria, el de set de una y de props) sobre lo que deja el anterior; una negativa de cualquiera y no se
escribe ninguno.

  S1 dos componentes en una llamada: los dos escritos, el vecino alClient realineado por el segundo, la respuesta
     con set=[...], items y DSGN-221 (ROJO contra la 1.31: items no va con set)
  S2 todo o nada: la segunda entrada no vale y el fichero sigue como estaba, byte a byte (DSGN-196, entrada 2)
  S3 items con un component suelto: DSGN-219
  S4 entradas sin su forma: sin component, con prop y props a la vez, un Name: DSGN-220, sin escribir nada
  S5 una entrada que no cambia nada y otra que si: se escribe la segunda; la primera lo dice (nota, o previous = value)
  S6 (guarda, regla 7) set de una propiedad y set con props siguen como antes (sus respuestas, su escritura)
"""
import glob
import os
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('set_items_132')
JAIL = os.path.join(BASE, 'jail')
VCL = os.path.join(JAIL, 'vcl')
os.makedirs(VCL)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), con_render=True)
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='set-items-132', t=300)


def d(**kw):
    return s.call('delphi_designer', kw, t=300)


def bloque(fichero, nombre):
    lineas = mc.lee(fichero).splitlines()
    for i, l in enumerate(lineas):
        if l.strip().startswith('object ' + nombre + ':'):
            sangria = len(l) - len(l.lstrip())
            res = [l.strip()]
            for m in lineas[i + 1:]:
                res.append(m.strip())
                if m.strip() == 'end' and len(m) - len(m.lstrip()) == sangria:
                    break
            return res
    return []


try:
    for _fw, _r in mc.espera_tablas(lambda tool, args, t=120: s.call(tool, args, t=t)):
        check('fixture: tabla del disenador %s lista' % _fw, mc.tabla_lista(_r), _r[:200])
    s.call('delphi_create', {'kind': 'project-vcl', 'name': 'Si', 'dir': VCL})
    F = (glob.glob(os.path.join(VCL, '*.dfm')) or [''])[0]
    r = d(command='insert', path=F, items=[
        {'classname': 'TPanel', 'component': 'Cabecera', 'props': 'Align=alTop;Height=41'},
        {'classname': 'TMemo', 'component': 'Cuerpo', 'props': 'Align=alClient'},
        {'classname': 'TButton', 'component': 'Boton', 'parent': 'Cabecera'}])
    check('fixture: un alTop con un boton dentro y un alClient', not mc.fallo(r) and bloque(F, 'Boton'), r[:300])

    # S1
    r = d(command='set', path=F, items=[{'component': 'Boton', 'prop': 'Caption', 'value': "'Aceptar'"},
                                        {'component': 'Cabecera', 'props': 'Height=80;Caption=Cab'}])
    j = mc.como_json(r) or {}
    items = j.get('items') or []
    otros = j.get('othersWritten') or []  # de la lista entera: el Caption no mueve nada y van juntas (V32 de la 1.41)
    check('S1 set items de dos componentes: los dos escritos en una llamada, el vecino alClient realineado por el '
          'segundo y la respuesta con set, items y DSGN-277 (ROJO contra la 1.31: items no va con set)',
          not mc.fallo(r) and "Caption = 'Aceptar'" in bloque(F, 'Boton') and 'Height = 80' in bloque(F, 'Cabecera')
          and "Caption = 'Cab'" in bloque(F, 'Cabecera') and 'Top = 80' in bloque(F, 'Cuerpo')
          and j.get('set') == ['Boton', 'Cabecera'] and len(items) == 2
          and any(x.startswith('Cuerpo: Top = 80') for x in otros) and mc.es(r, 'SN_DESIGNER_SET_ITEMS_EN_ORDEN_FMT'),
          (r[:600], bloque(F, 'Cuerpo')))

    # S2
    antes = open(F, 'rb').read()
    r = d(command='set', path=F, items=[{'component': 'Boton', 'prop': 'Caption', 'value': "'Otro'"},
                                        {'component': 'Cabecera', 'prop': 'Height', 'value': 'alto'}])
    check('S2 todo o nada: la segunda entrada no vale y el form sigue como estaba, byte a byte (DSGN-196, entrada 2)',
          mc.fallo(r) and mc.es(r, 'SR_DESIGNER_ITEMS_ENTRADA_FMT') and 'entry 2 of 2' in r
          and open(F, 'rb').read() == antes, r[:400])

    # S3
    r = d(command='set', path=F, component='Boton', items=[{'component': 'Boton', 'prop': 'Caption', 'value': "'X'"}])
    check('S3 items con un component suelto: DSGN-219 y nada escrito',
          mc.abre(r, 'SR_DESIGNER_SET_ITEMS_Y_SUELTO') and open(F, 'rb').read() == antes, r[:300])

    # S4
    malas = {
        'sin component': [{'prop': 'Caption', 'value': "'X'"}],
        'prop y props': [{'component': 'Boton', 'prop': 'Caption', 'value': "'X'", 'props': 'Width=90'}],
        'un Name': [{'component': 'Boton', 'prop': 'Name', 'value': 'Otro'}],
    }
    respuestas = {k: d(command='set', path=F, items=v) for k, v in malas.items()}
    check('S4 entradas sin su forma (sin component, prop y props a la vez, un renombre): DSGN-220 y nada escrito',
          all(mc.abre(v, 'SR_DESIGNER_SET_ITEMS_ENTRADA_FMT') for v in respuestas.values())
          and open(F, 'rb').read() == antes, {k: v[:160] for k, v in respuestas.items()})

    # S5
    r = d(command='set', path=F, items=[{'component': 'Boton', 'prop': 'Caption', 'value': "'Aceptar'"},
                                        {'component': 'Boton', 'prop': 'Width', 'value': '90'}])
    j = mc.como_json(r) or {}
    # (desde la 1.38 las entradas del MISMO componente se juzgan y se contestan juntas: una por componente)
    props = {p.get('prop'): p for i in j.get('items') or [] for p in i.get('props') or []}
    check('S5 una entrada que no cambia nada y otra que si, del mismo: se escribe la segunda, y la primera dice que ya '
          'estaba (previous = value)',
          not mc.fallo(r) and 'Width = 90' in bloque(F, 'Boton') and len(j.get('items') or []) == 1
          and props.get('Caption', {}).get('previous') == props.get('Caption', {}).get('value') == "'Aceptar'"
          and props.get('Width', {}).get('previous') == '75', r[:500])
    r = d(command='set', path=F, items=[{'component': 'Boton', 'prop': 'Caption', 'value': "'Aceptar'"},
                                        {'component': 'Cabecera', 'prop': 'Caption', 'value': "'Cab2'"}])
    items = (mc.como_json(r) or {}).get('items') or []
    check('S5 ...de dos componentes: cada uno el suyo, y el que no cambia lo dice con su nota',
          len(items) == 2 and mc.es(str(items[0].get('note', '')), 'SN_DESIGNER_NADA_CAMBIA_FMT') and
          "Caption = 'Cab2'" in bloque(F, 'Cabecera'), r[:500])

    # S6 (guarda, regla 7): los dos sets de siempre
    r1 = d(command='set', path=F, component='Boton', prop='Hint', value="'h'")
    r2 = d(command='set', path=F, component='Boton', props="Left=12;Top=9")
    j1 = mc.como_json(r1) or {}
    j2 = mc.como_json(r2) or {}
    check('S6 (guarda) set de una propiedad y set con props, como antes: sus respuestas y su escritura',
          not mc.fallo(r1) and j1.get('set') == 'Boton.Hint' and j1.get('line', 0) > 0 and "Hint = 'h'" in bloque(F, 'Boton')
          and not mc.fallo(r2) and j2.get('set') == 'Boton' and len(j2.get('props') or []) == 2
          and 'Left = 12' in bloque(F, 'Boton') and 'Top = 9' in bloque(F, 'Boton'), (r1[:300], r2[:300]))
finally:
    s.cierra()

mc.borra(BASE)
mc.fin('1.32.0: set con items, varios componentes en una escritura')
