# -*- coding: utf-8 -*-
"""delphi_designer insert de un componente DENTRO de otro que no es un control (E1 de la 1.39).

Tres informes de campo (7, 24 y 26-dic-2026): un TMenuItem en su menu -"el caso mas comun en VCL"-, una animacion FMX en
su control. insert se negaba y habia que escribir a mano el bloque, el campo y el uses. Quien dice si vale es la propia
clase, cargada por el lector del IDE con el bloque donde se pide: en cual ha quedado (HasParent, GetParentComponent). Sin
Left/Top: en los 669 forms de los ejemplos de Delphi, ninguno de los ~1.500 que viven en otro los lleva.

  D1 VCL: un TMenuItem en un TPopupMenu: su bloque dentro, sin Left/Top, su campo y su unidad (ROJO con la 1.38: DSGN-210)
  D2 ...otro detras, y uno dentro de el (un submenu); en un TMainMenu tambien
  D3 el menu y sus opciones en UNA llamada (items=), como lo pidio el informe
  D4 un campo en su consulta (TStringField en un TFDQuery), con su FieldName y su Size
  D5 una accion en su lista, y un boton que la usa
  D6 un enlace de LiveBindings en su TBindingsList
  D7 FMX: una animacion y un efecto en su control, con sus propiedades
  D8 FMX: las Keys de una TFloatKeyAnimation, con set
  D9 FMX: un TMenuItem en un TMainMenu, en un TPopupMenu y en otro TMenuItem
  D10 un data module: un campo en su consulta
  D11 en el menu que hereda un form, que aqui no tenia bloque
  T1 en UNA llamada (items=), lo mismo que de una en una, byte a byte: menus con sus opciones, un campo, acciones, un
     TTimer por medio y controles
  T2 ocho botones con un TTimer por medio: los botones, en dos tandas de una carga y no de uno en uno (ROJO con la 1.38: la
     pieza no visual mandaba la lista entera de una en una)
  M1 set parent= lleva un TMenuItem a otro menu y dentro de otra opcion, con su evento y sus hijos
  M2 ...y se niega, sin escribir, donde su clase no se queda: en un panel, en el form; un TTimer en un menu
  R1 lo que ese padre no toma, negado y nada escrito: un TMenuItem en un panel, un TTimer en un menu, un campo en un menu
  R2 sin parent=, un TMenuItem se sigue negando, y dice parent=
  R3 FMX: un boton en un menu se niega, como siempre
  B1 check-binding limpio en los tres
  B2 los proyectos compilan
  B3 delete se lleva el componente de dentro y su campo

Uso:  python tests/python/test_insert_dentro_139.py [ruta-a-DelphiLspMcp.exe]
"""
import os
import re
import sys
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('insert_dentro_139')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
SRV = os.path.join(BASE, 'srv')
EXE = mc.copia_exe(SRV, src=sys.argv[1] if len(sys.argv) > 1 else None, con_render=True)
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='insert-dentro-139', t=300)


def dis(cmd, form, **kw):
    return s.call('delphi_designer', dict({'command': cmd, 'path': form}, **kw), t=300)


def pon(form, cls, nombre, parent=None, props=None):
    kw = {'classname': cls, 'component': nombre}
    if parent:
        kw['parent'] = parent
    if props:
        kw['props'] = props
    r = dis('insert', form, **kw)
    return r, (mc.como_json(r) or {})


def arbol(form):
    """{nombre: (clase, padre, sus lineas propias)} del form, de su texto."""
    pila, sale = [], {}
    for l in mc.lee(form).splitlines():
        m = re.match(r'^\s*(?:object|inherited|inline) (\w+): (\w+)', l)
        if m:
            sale[m.group(1)] = (m.group(2), pila[-1][0] if pila else '', [])
            pila.append((m.group(1), len(l) - len(l.lstrip())))
        elif pila and l.strip() == 'end' and len(l) - len(l.lstrip()) == pila[-1][1]:
            pila.pop()
        elif pila:
            sale[pila[-1][0]][2].append(l.strip())
    return sale


def esta(form, nombre, cls, padre):
    """Dentro de su padre, con su clase y sin Left ni Top."""
    t = arbol(form).get(nombre)
    return bool(t) and t[0] == cls and t[1] == padre and not [x for x in t[2] if re.match(r'(Left|Top) = ', x)]


def campo(form, nombre, cls):
    return re.search(r'(?m)^\s+%s: %s;' % (nombre, cls), mc.lee(os.path.splitext(form)[0] + '.pas')) is not None


def crea(kind, nombre):
    d = os.path.join(JAIL, nombre)
    s.call('delphi_create', {'kind': kind, 'name': nombre, 'dir': d}, t=120)
    f = [x for x in os.listdir(d) if x.lower().endswith(('.dfm', '.fmx'))]
    return os.path.join(d, nombre + '.dproj'), os.path.join(d, f[0]) if f else ''


try:
    VCL, W = crea('project-vcl', 'Ventana')
    FMX, X = crea('project-fmx', 'Efectos')
    mc.espera_tablas(s.call)

    # ---- VCL
    pon(W, 'TPopupMenu', 'PopupMenu1')
    r, j = pon(W, 'TMenuItem', 'Abrir1', 'PopupMenu1', 'Caption=Abrir')
    check('D1 un TMenuItem en su TPopupMenu: dentro, sin Left/Top, con su campo (ROJO con la 1.38: DSGN-210)',
          esta(W, 'Abrir1', 'TMenuItem', 'PopupMenu1') and campo(W, 'Abrir1', 'TMenuItem')
          and "Caption = 'Abrir'" in arbol(W)['Abrir1'][2] and j.get('parent') == 'PopupMenu1' and j.get('nonVisual') is True,
          (r[:500], arbol(W).get('Abrir1')))
    check('D1 ...y la nota dice donde quedo, no un Left/Top', 'PopupMenu1' in (j.get('note') or '')
          and 'Left/Top' not in (j.get('note') or ''), j.get('note'))
    pon(W, 'TMenuItem', 'Cerrar1', 'PopupMenu1', 'Caption=Cerrar;ShortCut=16471')
    pon(W, 'TMenuItem', 'Reciente1', 'Abrir1', 'Caption=Reciente')
    pon(W, 'TMainMenu', 'MainMenu1')
    r, j = pon(W, 'TMenuItem', 'Archivo1', 'MainMenu1', 'Caption=Archivo')
    nombres = list(arbol(W))
    check('D2 otro detras, uno dentro de otro y uno en un TMainMenu',
          esta(W, 'Cerrar1', 'TMenuItem', 'PopupMenu1') and nombres.index('Cerrar1') > nombres.index('Abrir1')
          and esta(W, 'Reciente1', 'TMenuItem', 'Abrir1') and esta(W, 'Archivo1', 'TMenuItem', 'MainMenu1'),
          (r[:300], {k: v[:2] for k, v in arbol(W).items()}))
    r = dis('insert', W, items=[{'classname': 'TPopupMenu', 'component': 'Menu2'},
                                {'classname': 'TMenuItem', 'component': 'Uno2', 'parent': 'Menu2', 'props': 'Caption=Uno'},
                                {'classname': 'TMenuItem', 'component': 'Raya2', 'parent': 'Menu2', 'props': 'Caption=-'},
                                {'classname': 'TMenuItem', 'component': 'Dos2', 'parent': 'Menu2', 'props': 'Caption=Dos'}])
    t = arbol(W)
    check('D3 el menu y sus tres opciones en una llamada, en su orden', not mc.fallo(r)
          and [n for n in t if t[n][1] == 'Menu2'] == ['Uno2', 'Raya2', 'Dos2']
          and all(campo(W, n, 'TMenuItem') for n in ('Uno2', 'Raya2', 'Dos2')), (r[:500], {k: v[1] for k, v in t.items()}))
    pon(W, 'TFDQuery', 'FDQuery1')
    r, j = pon(W, 'TStringField', 'FDQuery1NOMBRE', 'FDQuery1', 'FieldName=NOMBRE;Size=40')
    check('D4 un campo en su consulta, con su FieldName', esta(W, 'FDQuery1NOMBRE', 'TStringField', 'FDQuery1')
          and "FieldName = 'NOMBRE'" in arbol(W)['FDQuery1NOMBRE'][2] and 'Size = 40' in arbol(W)['FDQuery1NOMBRE'][2]
          and campo(W, 'FDQuery1NOMBRE', 'TStringField'), (r[:500], arbol(W).get('FDQuery1NOMBRE')))
    pon(W, 'TActionList', 'ActionList1')
    r, j = pon(W, 'TAction', 'Guardar1', 'ActionList1', 'Caption=Guardar')
    pon(W, 'TButton', 'Button1')
    r2 = dis('set', W, component='Button1', prop='Action', value='Guardar1')
    check('D5 una accion en su lista, y un boton la usa', esta(W, 'Guardar1', 'TAction', 'ActionList1')
          and 'Action = Guardar1' in arbol(W)['Button1'][2], (r[:400], r2[:300]))
    pon(W, 'TBindingsList', 'BindingsList1')
    r, j = pon(W, 'TLinkControlToField', 'Enlace1', 'BindingsList1')
    check('D6 un enlace de LiveBindings en su lista', esta(W, 'Enlace1', 'TLinkControlToField', 'BindingsList1')
          and campo(W, 'Enlace1', 'TLinkControlToField'), (r[:500], arbol(W).get('Enlace1')))

    # ---- en una llamada
    PIEZAS = [('TPopupMenu', 'MT', None, None)] + [('TMenuItem', 'MT%d' % i, 'MT', 'Caption=Opcion %d' % i) for i in range(1, 6)] + [
        ('TMenuItem', 'MT21', 'MT2', 'Caption=Dentro'), ('TButton', 'BT1', None, 'Caption=Uno;Left=40'), ('TTimer', 'RT', None, 'Interval=500'),
        ('TActionList', 'LT', None, None), ('TAction', 'LT1', 'LT', 'Caption=Una'), ('TAction', 'LT2', 'LT', 'Caption=Otra'),
        ('TButton', 'BT2', None, 'Action=LT1;Left=80'), ('TFDQuery', 'QT', None, None),
        ('TStringField', 'QTA', 'QT', 'FieldName=A;Size=10'), ('TIntegerField', 'QTB', 'QT', 'FieldName=B')]
    otra = {}
    for q in ('Una', 'Todas'):
        _, otra[q] = crea('project-vcl', q)
    for cls, n, padre, props in PIEZAS:
        r, _ = pon(otra['Una'], cls, n, padre, props)
        if mc.fallo(r):
            check('T1 (de una en una) %s' % n, False, r[:300])
    r = dis('insert', otra['Todas'], items=[dict({'classname': c, 'component': n}, **{k: v for k, v in (('parent', p), ('props', o)) if v})
                                            for c, n, p, o in PIEZAS])
    pas = [mc.lee(os.path.splitext(otra[q])[0] + '.pas').replace('Una', 'Todas') for q in ('Una', 'Todas')]
    check('T1 en una llamada, lo mismo que de una en una', not mc.fallo(r) and mc.lee(otra['Una']) == mc.lee(otra['Todas'])
          and pas[0] == pas[1], (r[:400], [(a, b) for a, b in zip(mc.lee(otra['Una']).splitlines(), mc.lee(otra['Todas']).splitlines()) if a != b][:4],
                                 [(a, b) for a, b in zip(pas[0].splitlines(), pas[1].splitlines()) if a != b][:4]))
    botones = [{'classname': 'TButton', 'component': 'C%d' % i, 'props': 'Caption=C%d;Left=%d' % (i, i * 30)} for i in range(8)]
    antes = mc.pasadas_del_ayudante(SRV)
    r = dis('insert', otra['Todas'], items=botones[:4] + [{'classname': 'TTimer', 'component': 'RC'}] + botones[4:])
    cargas = mc.pasadas_del_ayudante(SRV) - antes
    check('T2 ocho botones y un TTimer por medio, en %d cargas del form' % cargas, not mc.fallo(r) and 0 < cargas <= 12, (cargas, r[:300]))

    # ---- mover
    s.call('delphi_edit', {'path': os.path.splitext(W)[0] + '.pas', 'insert': 'metodo', 'visibility': 'published',
                           'inclass': re.search(r'(?m)^\s+(T\w+) = class\(TForm\)', mc.lee(os.path.splitext(W)[0] + '.pas')).group(1),
                           'code': 'procedure Abrir1Click(Sender: TObject);\r\nbegin\r\n  Beep;\r\nend;'}, t=60)
    dis('set', W, component='Abrir1', prop='OnClick', value='Abrir1Click')
    r = dis('set', W, component='Abrir1', parent='Menu2')
    r2 = dis('set', W, component='Uno2', parent='Dos2')
    t = arbol(W)
    check('M1 set parent= lleva una opcion a otro menu, con su evento y su hija, y otra dentro de otra', not mc.fallo(r) and not mc.fallo(r2)
          and t['Abrir1'][1] == 'Menu2' and 'OnClick = Abrir1Click' in t['Abrir1'][2] and t['Reciente1'][1] == 'Abrir1'
          and t['Uno2'][1] == 'Dos2', (r[:400], r2[:300], {k: v[1] for k, v in t.items()}))
    pon(W, 'TPanel', 'Panel0')
    pon(W, 'TTimer', 'Reloj1')
    raiz = next(iter(arbol(W)))
    antes = mc.lee(W)
    rs = [(c, p, dis('set', W, component=c, parent=p)) for c, p in (('Abrir1', 'Panel0'), ('Abrir1', raiz), ('Reloj1', 'Menu2'))]
    check('M2 ...y donde su clase no se queda se niega, y nada escrito', all(mc.rechazado(r) for _, _, r in rs) and mc.lee(W) == antes,
          [(c, p, r[:200]) for c, p, r in rs])

    # ---- lo que se niega
    pon(W, 'TPanel', 'Panel1')
    antes = (mc.lee(W), mc.lee(os.path.splitext(W)[0] + '.pas'))
    casos = [('TMenuItem', 'Panel1'), ('TTimer', 'PopupMenu1'), ('TStringField', 'PopupMenu1'), ('TAction', 'FDQuery1')]
    rs = [(c, p, pon(W, c, 'NoVa', p)[0]) for c, p in casos]
    check('R1 lo que ese padre no toma se niega, y nada escrito', all(mc.rechazado(r) and p in r for _, p, r in rs)
          and (mc.lee(W), mc.lee(os.path.splitext(W)[0] + '.pas')) == antes, [(c, p, r[:220]) for c, p, r in rs])
    r, _ = pon(W, 'TMenuItem', 'NoVa')
    check('R2 sin parent= se niega y dice parent=', mc.abre(r, 'SR_DESIGNER_NO_VISUAL_DENTRO_FMT') and 'parent=' in r
          and mc.lee(W) == antes[0], r[:400])

    # ---- FMX
    pon(X, 'TRectangle', 'Rect1')
    r, j = pon(X, 'TFloatAnimation', 'Anima1', 'Rect1', 'PropertyName=Opacity;Duration=1;StopValue=0.5')
    r2, _ = pon(X, 'TShadowEffect', 'Sombra1', 'Rect1', 'Distance=5')
    check('D7 FMX: una animacion y un efecto en su control', esta(X, 'Anima1', 'TFloatAnimation', 'Rect1')
          and "PropertyName = 'Opacity'" in arbol(X)['Anima1'][2] and esta(X, 'Sombra1', 'TShadowEffect', 'Rect1')
          and campo(X, 'Anima1', 'TFloatAnimation') and campo(X, 'Sombra1', 'TShadowEffect'),
          (r[:400], r2[:300], arbol(X).get('Anima1'), arbol(X).get('Sombra1')))
    pon(X, 'TFloatKeyAnimation', 'Claves1', 'Rect1', 'PropertyName=Opacity')
    r = dis('set', X, component='Claves1', prop='Keys',
            value='<\n  item\n  end\n  item\n    Key = 1.000000000000000000\n    Value = 0.500000000000000000\n  end>')
    check('D8 FMX: las Keys de una TFloatKeyAnimation, con set', esta(X, 'Claves1', 'TFloatKeyAnimation', 'Rect1')
          and not mc.fallo(r) and [x for x in arbol(X)['Claves1'][2] if x.startswith('Value = 0.5')],
          (r[:500], arbol(X).get('Claves1')))
    pon(X, 'TMainMenu', 'MainMenu1')
    pon(X, 'TPopupMenu', 'PopupMenu1')
    rs = [pon(X, 'TMenuItem', n, p, 'Text=' + n)[0] for n, p in (('Archivo1', 'MainMenu1'), ('Abrir1', 'Archivo1'), ('Copiar1', 'PopupMenu1'))]
    t = arbol(X)
    check('D9 FMX: un TMenuItem en un TMainMenu, en otro TMenuItem y en un TPopupMenu',
          [t.get(n, ('', ''))[1] for n in ('Archivo1', 'Abrir1', 'Copiar1')] == ['MainMenu1', 'Archivo1', 'PopupMenu1']
          and all(campo(X, n, 'TMenuItem') for n in ('Archivo1', 'Abrir1', 'Copiar1')), ([r[:300] for r in rs], t.get('Archivo1')))
    antes = mc.lee(X)
    rs = [pon(X, 'TButton', 'NoVa', p)[0] for p in ('MainMenu1', 'PopupMenu1', 'Anima1')]
    check('R3 FMX: un boton en un menu o en una animacion se niega, y nada escrito', all(mc.rechazado(r) for r in rs)
          and mc.lee(X) == antes, [r[:200] for r in rs])

    # ---- un data module y un form que hereda
    s.call('delphi_create', {'kind': 'datamodule', 'name': 'UDatos', 'project': VCL}, t=120)
    M = os.path.join(JAIL, 'Ventana', 'UDatos.dfm')
    pon(M, 'TFDQuery', 'Consulta')
    r, j = pon(M, 'TIntegerField', 'ConsultaID', 'Consulta', 'FieldName=ID')
    check('D10 un campo en la consulta de un data module', esta(M, 'ConsultaID', 'TIntegerField', 'Consulta')
          and campo(M, 'ConsultaID', 'TIntegerField'), (r[:500], arbol(M).get('ConsultaID')))
    clase = re.search(r'(?m)^\s+(T\w+) = class\(TForm\)', mc.lee(os.path.splitext(W)[0] + '.pas')).group(1)
    s.call('delphi_create', {'kind': 'form-vcl', 'name': 'UHija', 'project': VCL, 'ancestor': clase}, t=120)
    H = os.path.join(JAIL, 'Ventana', 'UHija.dfm')
    r, j = pon(H, 'TMenuItem', 'DeLaHija1', 'PopupMenu1', 'Caption=Hija')
    check('D11 en el menu que hereda, que aqui no tenia bloque', esta(H, 'DeLaHija1', 'TMenuItem', 'PopupMenu1')
          and campo(H, 'DeLaHija1', 'TMenuItem'), (r[:500], mc.lee(H)))

    # ---- lo que queda
    rs = [dis('check-binding', f) for f in (W, X, M, H)]
    check('B1 check-binding limpio', all((mc.como_json(r) or {}).get('clean') is True for r in rs), [r[:300] for r in rs])
    b = [s.call('delphi_build', {'project': p, 'platform': 'Win64', 'config': 'Debug'}, t=300) for p in (VCL, FMX)]
    check('B2 los dos proyectos compilan', all(mc.compila(x) for x in b), [x[:500] for x in b])
    r = dis('delete', W, component='Cerrar1')
    check('B3 delete se lleva el de dentro y su campo', 'Cerrar1' not in arbol(W) and not campo(W, 'Cerrar1', 'TMenuItem')
          and 'Abrir1' in arbol(W), r[:300])
finally:
    s.cierra()

mc.fin('insert dentro de otro componente (1.39)')
