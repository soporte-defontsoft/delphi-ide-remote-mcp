# -*- coding: utf-8 -*-
"""1.38, la lista de cierre (LC5): las respuestas falsas en vigilancia que son del disenador y de los estilos (las demas,
en test_vigilados_138).

  R1 set RadiusX en un TRectangle: la sugerencia es XRadius (ROJO: ninguna, empataba con YRadius)
  E1 un StyleLookup a una PARTE de un estilo, por su nombre y por 'padre.hijo': FMX los encuentra (TStyleIndexer), y ni
     delphi_designer lint styles= ni delphi_styles lint los dan por no definidos (ROJO: DSGN-192 y lookupsWithoutStyle)
  E2 control: uno que no existe, y 'abuelo.nieto' (el indice solo lleva el padre), si
  L1 un vecino con una propiedad repetida a mano, que un set mueve: la copia que vale, la ultima, es la que se cambia
     (ROJO: la primera, y el form cargaba la vieja)

Uso:  python tests/python/test_vigilados_forms_138.py [ruta-a-DelphiLspMcp.exe]
"""
import atexit
import os
import re
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('vigilados_forms_138')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
atexit.register(mc.borra, BASE)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), con_conversor=True, con_render=True)
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='vigilados-forms-138', t=300)


def d(**kw):
    return s.call('delphi_designer', kw, t=300)


try:
    r = mc.espera_info(lambda tool, args, t=120: s.call(tool, args, t=t),
                       {'command': 'info', 'classname': 'TLabel', 'framework': 'fmx'})
    check('fixture: la tabla del disenador FMX', mc.tabla_lista(r), r[:200])
    app = os.path.join(JAIL, 'App')
    r = s.call('delphi_create', {'kind': 'project-fmx', 'name': 'App', 'dir': app})
    check('fixture: un proyecto FMX', not mc.fallo(r), r[:300])
    F = os.path.join(app, 'UMain.fmx')
    r = d(command='insert', path=F, items=[
        {'classname': 'TRectangle', 'component': 'Arriba', 'props': 'Align=Top;Size.Height=40'},
        {'classname': 'TRectangle', 'component': 'Resto', 'props': 'Align=Client'},
        {'classname': 'TButton', 'component': 'Bot', 'parent': 'Resto'}])
    check('fixture: dos rectangulos y un boton', not mc.fallo(r), r[:300])

    # ---------------------------------------------------------------------------------- R1
    r = d(command='set', path=F, component='Arriba', prop='RadiusX', value='4')
    check('R1 RadiusX: la sugerencia es XRadius (ROJO: ninguna)', mc.fallo(r) and 'XRadius' in r and 'YRadius' not in r, r[:500])
    r = d(command='set', path=F, component='Arriba', prop='Radius', value='4')
    check('R1 control: Radius a secas empata de verdad, sin elegir una', mc.abre(r, 'SR_DESIGNER_SET_INVALIDO_FMT') and not re.search(r'mean .?[XY]Radius', r),
          r[:500])

    # ---------------------------------------------------------------------------------- E1, E2
    estilos = os.path.join(JAIL, 'Styles')
    os.makedirs(estilos)
    st = os.path.join(estilos, 'Mio.style')
    mc.escribe_bytes(st, '\r\n'.join([
        'object TStyleContainer', '  object TLayout', "    StyleName = 'tarjeta'", '    object TRectangle',
        "      StyleName = 'Fondo'", '      object TText', "        StyleName = 'Letra'", '      end', '    end', '  end',
        'end', '']).encode('utf-8'))
    limpio = open(F, 'rb').read()
    cabecera = re.search(rb'object Bot: TButton[^\r\n]*\r\n( *)', limpio)
    casos = (('fondo', True), ('tarjeta.fondo', True), ('fondo.letra', True), ('TARJETA', True), ('tarjeta.letra', False),
             ('fondito', False))
    for nombre, hay in casos:
        mc.escribe_bytes(F, limpio[:cabecera.start(1)] + cabecera.group(1) + ("StyleLookup = '%s'\r\n" % nombre).encode()
                         + limpio[cabecera.start(1):])
        r = d(command='lint', path=F, styles=st)
        r2 = s.call('delphi_styles', {'command': 'lint', 'path': estilos, 'project': os.path.join(app, 'App.dproj')}, t=300)
        faltan = re.findall(r'"lookup": ?"([^"]*)"', r2)
        check('%s lookup %s: designer lint lo da por %s' % ('E1' if hay else 'E2', nombre, 'bueno (ROJO: DSGN-192)' if hay else
              'no definido'), not mc.fallo(r) and (("StyleLookup = '%s'" % nombre) in r) != hay, r[:600])
        check('%s ...y delphi_styles lint, igual' % ('E1' if hay else 'E2'), not mc.fallo(r2) and (nombre in faltan) != hay,
              (faltan, r2[:600]))
    mc.escribe_bytes(F, limpio)

    # ---------------------------------------------------------------------------------- L1
    texto = limpio.decode('utf-8-sig')
    bloque = re.search(r'object Resto: TRectangle.*?object Bot', texto, re.S).group(0)
    y = re.search(r'( *Size\.Height = [^\r\n]*\r\n)', bloque)
    check('fixture: Resto lleva su Size.Height', y is not None, bloque)
    doble = bloque.replace(y.group(1), y.group(1) + y.group(1), 1)
    mc.escribe_bytes(F, (b'\xef\xbb\xbf' if limpio.startswith(b'\xef\xbb\xbf') else b'') + texto.replace(bloque, doble, 1).encode('utf-8'))
    r = d(command='set', path=F, component='Arriba', prop='Size.Height', value='70')
    tras = re.search(r'object Resto: TRectangle.*?object Bot', open(F, encoding='utf-8-sig').read(), re.S).group(0)
    ys = re.findall(r'Size\.Height = ([^\r\n]*)', tras)
    check('L1 el vecino movido: la copia que carga el form (la ultima) lleva el valor nuevo (ROJO: la vieja)',
          not mc.fallo(r) and ys and float(ys[-1]) == 410 and any('Size.Height' in x for x in
          (mc.como_json(r) or {}).get('othersWritten') or []), (ys, r[:600]))
finally:
    s.cierra()
mc.fin('1.38: respuestas falsas en vigilancia, las del disenador')
