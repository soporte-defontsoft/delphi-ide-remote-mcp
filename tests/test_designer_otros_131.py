# -*- coding: utf-8 -*-
"""delphi_designer escribe lo que un cambio hace en OTROS componentes, como el IDE (1.31).

Cuatro informes de campo del 3-dic-2026 (un agente FMX, tres pantallas enteras con el disenador):

- set Width de un padre no movia a sus hijos anclados: el IDE aplica lo puesto sobre el form YA cargado y la
  clase hace lo suyo (un hijo con akLeft y akRight crece con su padre; uno con akRight solo, se mueve). El juez ya lo
  hacia asi y escribia el form entero, pero de el solo se tomaba el bloque del tocado. Medido con el ayudante FMX:
  Tarjeta.Width 300 -> 400 lleva Botones (akLeft, akRight) de 276 a 376 y Derecha (akRight) de X 200 a 300.
  Ahora se escribe lo que el juez escribe distinto CON el cambio y SIN el (LoQueHizoEnOtros), en othersWritten.
- insert de un TTabControl con sus TTabItem lo dejaba en TabIndex -1 y el preview no ensenaba ninguna pestana: FMX
  solo activa un TTabItem que entra fuera de la lectura (TTabControl.AddOrInsertObject en csDesigning: activa EL
  SOLTADO, no el primero). El juez suelta ahora el nuevo en su padre como el disenador (FormRender.Fmx).
- set parent= conservaba la sangria vieja de un bloque sangrado a mano fuera de su nivel (un form heredado aplanado
  con delphi_edit): el desplazamiento salia del nivel del bloque, no de su sangria real (reproducido: 18 espacios
  en un padre de nivel 1, donde el IDE escribe 4).
- set de una referencia a un componente del ANCESTRO de una form heredada daba DSGN-098 ("no hay ese componente"):
  set solo miraba el texto propio; el IDE lo ofrece. Ahora pregunta al lector del IDE, que carga la cadena.

  A1 FMX set Width de un padre: el hijo con akLeft+akRight crece con el (ROJO contra 1.30.1)
  A2 ...el hijo con akRight se mueve (ROJO contra 1.30.1)
  A3 ...y la respuesta lo dice: othersWritten y DSGN-207 (ROJO contra 1.30.1)
  A4 (guarda) el hijo sin anclas a la derecha no se toca, ni la form (la raiz)
  A5 (guarda) un set que no cambia el tamano no escribe nada en otros
  V1 VCL set Width de un padre: el hijo anclado a los dos lados crece con el (ROJO contra 1.30.1)
  V2 (revisor del paisaje de la 1.31) VCL a 120 PPI, insert de un alTop junto a un alClient: lo que othersWritten
     escribe del vecino casa con el layout. El SIN de insert era el juez de propiedades, que escala el nuevo al PPI
     y no carga igual que el del orden: escribia Top = 41 con el panel a 51. ROJO contra la 1.31.0 de antes
  V3 (1.32) VCL a 96 PPI, insert de un alTop junto a un alClient: el vecino se escribe realineado, donde lo pone el
     layout (ROJO contra la 1.31: el SIN era el mismo texto ya con el soltado, que realineaba igual)
  V4 ...y la respuesta lo dice en othersWritten
  V5 ...y los Explicit* del vecino se quedan como estaban: una linea que la carga sola pone o quita no es del gesto
  V6 (regla 7, el helper que comparte set) set Height del alTop: el vecino le sigue, sus Explicit* se quedan
  V7 insert de un TLabel alBottom, sin TabOrder: el vecino se realinea tambien (el CON era solo con pestana)
  V8 set parent= del alTop a otro panel: el vecino vuelve arriba
  V9 (revisor 1.31.1) set del alTop junto a un alClient escrito a mano sin Top/Height: recibe los suyos
  V10 (revisor 1.31.1) tanda con un frame del proyecto y un alTop: el alClient se realinea, el frame no recibe nada
  T1 insert items de un TTabControl con dos TTabItem: queda activa la ultima soltada, como en el IDE (ROJO)
  T2 ...y la respuesta del item lo dice en othersWritten (ROJO)
  T3 insert de uno mas en el mismo TTabControl: pasa a ser la activa (ROJO)
  T4 set parent= de un TTabItem a otro TTabControl: pasa a ser la activa de su padre nuevo (ROJO)
  T5 (P9) el bloque de la pestana activa lleva IsSelected = True, y la de antes False (ROJO contra 1.31.0)
  C1 info de una clase con su unidad delante, como la escribe Pascal (FMX.Grid.TColumn): la de esa unidad
     (ROJO contra 1.30.1: DSGN-015; informe de campo, Tee.Grid.Columns.TColumn ambigua)
  C2 (guarda) una que esa unidad no declara: DSGN-015
  C3 (revisor del paisaje de la 1.31) una clase ANIDADA (TGridPanelLayout.TColumnCollection, como la nombra la
     tabla y la pide DSGN-155) se encuentra, y con su unidad delante tambien (C3b): cada punto se prueba como
     frontera unidad/clase contra la tabla. ROJO contra la 1.31.0 de antes del revisor (partia por el ultimo)
  R1 set parent= de un bloque sangrado a mano: queda a la sangria de su nuevo nivel (ROJO contra 1.30.1)
  H1 set de una referencia a un componente del ancestro: se escribe (ROJO contra 1.30.1: DSGN-098)
  H2 (guarda) una que no esta ni en el ancestro: DSGN-098, nada escrito
  H3 una del ancestro de otro tipo: la negativa del TIPO, no la de que no esta (ROJO contra 1.30.1)
  E1 (revisor del paisaje de la 1.31.1, A4) set de una que no es de sitio en un form guardado por el IDE (el
     DBNavigator alBottom con ExplicitLeft = -2 de los Samples): las Explicit* que la carga quita del bloque PROPIO
     salen enteras en loadRemoved con DSGN-203, no mezcladas. El IDE hace lo mismo al guardar (medido en un guardado
     real: quito ExplicitLeft/Top de un panel al cambiarle ImageName): el contrato es D28 de la 1.29.3

Uso:  python tests/test_designer_otros_131.py [ruta-a-DelphiLspMcp.exe]
"""
import glob
import os
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('designer_otros_131')
JAIL = os.path.join(BASE, 'jail')
FMX = os.path.join(JAIL, 'fmx')
VCL = os.path.join(JAIL, 'vcl')
HER = os.path.join(JAIL, 'her')
for c in (FMX, VCL, HER):
    os.makedirs(c)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), con_render=True)
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='designer-otros-131', t=300)


def d(**kw):
    return s.call('delphi_designer', kw, t=300)


def bloque(fichero, nombre):
    """Las lineas del bloque de nombre (su cabecera, lo de dentro y su end), tal cual."""
    lineas = mc.lee(fichero).splitlines()
    for i, l in enumerate(lineas):
        t = l.strip()
        # un frame en linea se escribe 'inline' (V10 mira el bloque de Marco1: revisor de baterias de la 1.31.1)
        if t.startswith(('object ' + nombre + ':', 'inherited ' + nombre + ':', 'inline ' + nombre + ':')):
            sangria = len(l) - len(l.lstrip())
            res = [l]
            for m in lineas[i + 1:]:
                res.append(m)
                if m.strip() == 'end' and len(m) - len(m.lstrip()) == sangria:
                    break
            return res
    return []


def otros(r):
    return (mc.como_json(r) or {}).get('othersWritten') or []


def lee_bom(ruta):
    with open(ruta, encoding='utf-8-sig', newline='') as f:
        return f.read()


def escribe_bom(ruta, texto):
    with open(ruta, 'w', encoding='utf-8-sig', newline='') as f:
        f.write(texto)


try:
    for _fw, _r in mc.espera_tablas(lambda tool, args, t=120: s.call(tool, args, t=t)):
        check('fixture: tabla del disenador %s lista' % _fw, mc.tabla_lista(_r), _r[:200])
    # ---------------------------------------------------------------- FMX: anclas
    s.call('delphi_create', {'kind': 'project-fmx', 'name': 'Ot', 'dir': FMX})
    F = (glob.glob(os.path.join(FMX, '*.fmx')) or [''])[0]
    r = d(command='insert', path=F, items=[
        {'classname': 'TPanel', 'component': 'Tarjeta', 'props': 'Position.X=12;Position.Y=12;Width=300;Height=200'},
        {'classname': 'TPanel', 'component': 'Botones', 'parent': 'Tarjeta',
         'props': 'Position.X=12;Position.Y=150;Width=276;Height=40;Anchors=[akLeft, akTop, akRight]'},
        {'classname': 'TButton', 'component': 'Derecha', 'parent': 'Tarjeta',
         'props': 'Position.X=200;Position.Y=10;Anchors=[akTop, akRight]'},
        {'classname': 'TButton', 'component': 'Quieto', 'parent': 'Tarjeta', 'props': 'Position.X=20;Position.Y=60'}])
    check('fixture: tarjeta con hijos anclados', not mc.fallo(r) and bloque(F, 'Botones'), r[:300])
    cabecera = mc.lee(F).splitlines()[:4]
    r = d(command='set', path=F, component='Tarjeta', prop='Width', value='400')
    check('A1 FMX set Width de un padre: el hijo con akLeft+akRight crece con el (ROJO contra 1.30.1)',
          not mc.fallo(r) and any('Size.Width = 376.0' in l for l in bloque(F, 'Botones')),
          (r[:300], bloque(F, 'Botones')))
    check('A2 ...el hijo con akRight se mueve (ROJO contra 1.30.1)',
          any('Position.X = 300.0' in l for l in bloque(F, 'Derecha')), bloque(F, 'Derecha'))
    o = otros(r)
    check('A3 ...y la respuesta lo dice: othersWritten y DSGN-207 (ROJO contra 1.30.1)',
          any(x.startswith('Botones: Size.Width = 376') for x in o) and
          any(x.startswith('Derecha: Position.X = 300') for x in o) and mc.es(r, 'SN_DESIGNER_EN_OTROS'), r[:600])
    check('A4 (guarda) el hijo sin anclas a la derecha no se toca, ni la form (la raiz)',
          any('Position.X = 20.0' in l for l in bloque(F, 'Quieto')) and not any(x.startswith('Quieto') for x in o)
          and mc.lee(F).splitlines()[:4] == cabecera, (bloque(F, 'Quieto'), o))
    r = d(command='set', path=F, component='Tarjeta', prop='Opacity', value='0.9')
    check('A5 (guarda) un set que no cambia el tamano no escribe nada en otros',
          not mc.fallo(r) and not otros(r), r[:400])

    # ---------------------------------------------------------------- VCL: anclas
    s.call('delphi_create', {'kind': 'project-vcl', 'name': 'Ov', 'dir': VCL})
    V = (glob.glob(os.path.join(VCL, '*.dfm')) or [''])[0]
    r = d(command='insert', path=V, items=[
        {'classname': 'TPanel', 'component': 'PanelV', 'props': 'Left=8;Top=8;Width=300;Height=200'},
        {'classname': 'TPanel', 'component': 'BarraV', 'parent': 'PanelV',
         'props': 'Left=12;Top=150;Width=276;Height=40;Anchors=[akLeft, akTop, akRight]'}])
    check('fixture: panel VCL con hijo anclado', not mc.fallo(r) and bloque(V, 'BarraV'), r[:300])
    r = d(command='set', path=V, component='PanelV', prop='Width', value='400')
    check('V1 VCL set Width de un padre: el hijo anclado a los dos lados crece con el (ROJO contra 1.30.1)',
          not mc.fallo(r) and any(l.strip() == 'Width = 376' for l in bloque(V, 'BarraV')),
          (r[:400], bloque(V, 'BarraV')))
    # V3 (1.32): a 96 PPI, el vecino alClient de un insert alTop se escribe REALINEADO, como lo guarda el IDE. El
    # juez SI realinea; el SIN de insert era el mismo texto YA con el soltado, que realineaba igual, y la
    # diferencia no lo veia: lo dejaba con su Top/Height viejos, 0/420 con el layout a 41/379 (Luna sobre la
    # 1.31; medido el 5/6-dic-2026, sonda_orden). Ahora el SIN es el form de ANTES del gesto. Un form propio: V2
    # cambia el PPI de V
    VA = VCL + '_96'
    s.call('delphi_create', {'kind': 'project-vcl', 'name': 'Oa', 'dir': VA})
    W = (glob.glob(os.path.join(VA, '*.dfm')) or [''])[0]
    r = d(command='insert', path=W, classname='TPanel', component='CuerpoA', props='Align=alClient')
    check('fixture: un TPanel alClient en un form VCL a 96 PPI', not mc.fallo(r) and bloque(W, 'CuerpoA'), r[:300])
    r = d(command='insert', path=W, classname='TPanel', component='CabeceraA', props='Align=alTop;Height=41')
    lay = {b.get('name'): b for b in (mc.como_json(d(command='layout', path=W)) or {}).get('boxes', [])}
    cuerpo = lay.get('CuerpoA', {})
    blo = [l.strip() for l in bloque(W, 'CuerpoA')]
    check('V3 VCL a 96 PPI, insert de un alTop junto a un alClient: el vecino se escribe realineado, donde lo pone '
          'el layout (ROJO contra la 1.31: Top = 0 y Height = 420 con el layout a 41/379)',
          not mc.fallo(r) and cuerpo.get('y') == 41 and ('Top = %s' % cuerpo.get('y')) in blo
          and ('Height = %s' % cuerpo.get('h')) in blo, (blo, cuerpo, r[:300]))
    check('V4 ...y la respuesta lo dice en othersWritten (ROJO contra la 1.31)',
          any(x.startswith('CuerpoA: Top = ') for x in otros(r)), otros(r))
    # V5: sus Explicit* (los de antes de alinearlo, 10/10/185/41 del primer insert) se quedan: el realineado no los
    # toca (csAligning, Vcl.Controls) y el juez los pierde al CARGAR - el SIN tampoco los escribe -. Una linea que la
    # carga sola pone o quita no es del gesto: salia la mitad del fichero y la mitad del juez (10/0/185/420)
    explicitos = ['ExplicitLeft = 10', 'ExplicitTop = 10', 'ExplicitWidth = 185', 'ExplicitHeight = 41']
    check('V5 ...y sus Explicit* se quedan como estaban, sin mezclar los del juez (ROJO contra el SIN de antes sin '
          'la regla de presencia: ExplicitTop = 0, ExplicitHeight = 420)',
          [l for l in blo if l.startswith('Explicit')] == explicitos and
          not any(x.startswith('CuerpoA: Explicit') for x in otros(r)), (blo, otros(r)))
    # V6 (regla 7: la regla de presencia vive en el helper que comparte set desde la 1.31): set del alto del alTop
    r = d(command='set', path=W, component='CabeceraA', prop='Height', value='61')
    lay = {b.get('name'): b for b in (mc.como_json(d(command='layout', path=W)) or {}).get('boxes', [])}
    cuerpo = lay.get('CuerpoA', {})
    blo = [l.strip() for l in bloque(W, 'CuerpoA')]
    check('V6 set Height del alTop: el vecino alClient le sigue y sus Explicit* se quedan (ROJO la mezcla contra el '
          'build sin la regla de presencia)',
          not mc.fallo(r) and cuerpo.get('y') == 61 and 'Top = 61' in blo and ('Height = %s' % cuerpo.get('h')) in blo
          and [l for l in blo if l.startswith('Explicit')] == explicitos, (blo, cuerpo, otros(r), r[:300]))
    # V7: un control SIN pestana (un TLabel alBottom): el juez del orden no lo suelta con --dropped y el CON no
    # se guardaba (solo con pestana: con el SIN de antes no habia diferencia que buscar)
    r = d(command='insert', path=W, classname='TLabel', component='PieA', props='Align=alBottom')
    lay = {b.get('name'): b for b in (mc.como_json(d(command='layout', path=W)) or {}).get('boxes', [])}
    cuerpo = lay.get('CuerpoA', {})
    blo = [l.strip() for l in bloque(W, 'CuerpoA')]
    check('V7 insert de un TLabel alBottom (sin TabOrder): el vecino alClient se escribe donde lo pone el layout '
          '(ROJO contra el CON solo con pestana)',
          not mc.fallo(r) and cuerpo.get('h', 0) < 359 and ('Height = %s' % cuerpo.get('h')) in blo
          and any(x.startswith('CuerpoA: Height = ') for x in otros(r)), (blo, cuerpo, otros(r), r[:300]))
    # V8: set parent= del alTop a otro panel: lo que deja en su padre viejo se realinea (CuerpoA vuelve arriba)
    r = d(command='insert', path=W, classname='TPanel', component='CajaA')
    check('fixture: un panel suelto para llevarle el alTop', not mc.fallo(r) and bloque(W, 'CajaA'), r[:300])
    r = d(command='set', path=W, component='CabeceraA', parent='CajaA')
    lay = {b.get('name'): b for b in (mc.como_json(d(command='layout', path=W)) or {}).get('boxes', [])}
    cuerpo = lay.get('CuerpoA', {})
    blo = [l.strip() for l in bloque(W, 'CuerpoA')]
    check('V8 set parent= del alTop a otro panel: el vecino alClient vuelve arriba, donde lo pone el layout (ROJO '
          'contra la 1.31: el SIN era el mismo texto movido)',
          not mc.fallo(r) and cuerpo.get('y') == 0 and 'Top = 0' in blo and ('Height = %s' % cuerpo.get('h')) in blo
          and any(x.startswith('CuerpoA: Top = 0') for x in otros(r)), (blo, cuerpo, otros(r), r[:300]))

    # V9 (revisor del paisaje de la 1.31.1): un alClient escrito a mano SIN Top ni Height. La regla de presencia
    # cortaba las dos direcciones, y la carga le PONE esas lineas: en un set de su vecino ya no recibia las suyas
    # (el IDE si las escribe). Solo corta lo que la carga QUITA (los Explicit* de V5)
    VM = VCL + '_mano'
    s.call('delphi_create', {'kind': 'project-vcl', 'name': 'Om', 'dir': VM})
    M = (glob.glob(os.path.join(VM, '*.dfm')) or [''])[0]
    d(command='insert', path=M, classname='TPanel', component='CuerpoM', props='Align=alClient')
    r = d(command='insert', path=M, classname='TPanel', component='CabM', props='Align=alTop;Height=41')
    lineas = lee_bom(M).split('\r\n')
    i0 = next(n for n, l in enumerate(lineas) if l.strip() == 'object CuerpoM: TPanel')
    i1 = next(n for n in range(i0, len(lineas)) if lineas[n].strip() == 'end')
    lineas = lineas[:i0] + [l for l in lineas[i0:i1] if not l.strip().startswith(('Top =', 'Height ='))] + lineas[i1:]
    escribe_bom(M, '\r\n'.join(lineas))
    check('fixture: CuerpoM alClient sin Top ni Height en el fichero', not mc.fallo(r) and not any(
        l.strip().startswith(('Top =', 'Height =')) for l in bloque(M, 'CuerpoM')), bloque(M, 'CuerpoM'))
    r = d(command='set', path=M, component='CabM', prop='Height', value='61')
    blo = [l.strip() for l in bloque(M, 'CuerpoM')]
    # el alto, el que da el layout (como V6), no un numero escrito aqui
    altoM = {b.get('name'): b for b in (mc.como_json(d(command='layout', path=M)) or {}).get('boxes', [])}.get(
        'CuerpoM', {}).get('h')
    check('V9 set Height del alTop junto a un alClient escrito a mano sin Top/Height: el vecino recibe los suyos '
          '(ROJO contra 958e79e2: la regla de presencia cortaba tambien lo que la carga pone)',
          not mc.fallo(r) and 'Top = 61' in blo and altoM and ('Height = %s' % altoM) in blo
          and any(x.startswith('CuerpoM: Top = 61') for x in otros(r)), (blo, otros(r), r[:300]))

    # V10 (revisor del paisaje de la 1.31.1): en una TANDA, un frame del proyecto y despues un alTop. El CON del
    # alTop (juez de propiedades) leia la unidad del DISCO, sin el uses del frame del item de antes: cargaba un
    # sustituto y escribia en el frame lo suyo (Caption = 'TMarco', Color, ParentBackground), y no realineaba al
    # alClient. Ahora lee la unidad como quedara, como el juez del orden (medido, sonda_tanda_frame)
    VF = VCL + '_frame'
    s.call('delphi_create', {'kind': 'project-vcl', 'name': 'Ofr', 'dir': VF})
    DPF = (glob.glob(os.path.join(VF, '*.dproj')) or [''])[0]
    # el form del proyecto, ANTES de que el frame traiga el suyo
    T = (glob.glob(os.path.join(VF, '*.dfm')) or [''])[0]
    s.call('delphi_create', {'kind': 'frame-vcl', 'name': 'UMarco', 'formname': 'Marco', 'project': DPF})
    r = d(command='insert', path=T, classname='TPanel', component='CuerpoT', props='Align=alClient')
    check('fixture: un alClient y un frame del proyecto', not mc.fallo(r) and bloque(T, 'CuerpoT'), r[:300])
    r = d(command='insert', path=T, items=[{'classname': 'TMarco', 'component': 'Marco1'},
                                          {'classname': 'TPanel', 'component': 'CabT', 'props': 'Align=alTop;Height=41'}])
    items = (mc.como_json(r) or {}).get('items') or []
    o2 = (items[1].get('othersWritten') or []) if len(items) == 2 else []
    marco = [l.strip() for l in (bloque(T, 'Marco1') or [])]
    check('V10 tanda con un frame del proyecto y un alTop: el alClient se realinea y el frame no recibe nada, ni en '
          'othersWritten ni en el fichero (ROJO contra 958e79e2: Marco1: Caption = TMarco, Color...)',
          not mc.fallo(r) and any(x.startswith('CuerpoT: Top = 41') for x in o2)
          and not any(x.startswith('Marco1:') for x in o2) and marco and marco[0].startswith('inline Marco1:')
          and not any(l.startswith(('Caption =', 'Color =', 'ParentBackground =')) for l in marco), (o2, marco, r[:300]))

    # V2: en insert, lo que se escribe en otros sale de comparar el form soltado con EL MISMO leido sin soltar.
    # Se comparaba con el juez de propiedades, que escala el nuevo al PPI del form: a 120 PPI un alTop de 51
    # dejaba escrito su vecino alClient a 41 (el alto sin escalar), y el layout lo ponia en 51 (revisor del
    # paisaje de la 1.31; medido, sonda_insert_ppi)
    lineas = lee_bom(V).split('\r\n')
    k = next(n for n, l in enumerate(lineas) if l.strip().startswith('Caption ='))
    lineas.insert(k + 1, '  PixelsPerInch = 120')
    escribe_bom(V, '\r\n'.join(lineas))
    r = d(command='insert', path=V, classname='TMemo', component='MemoV', props='Align=alClient')
    check('fixture: un TMemo alClient en el form VCL a 120 PPI', not mc.fallo(r) and bloque(V, 'MemoV'), r[:300])
    r = d(command='insert', path=V, classname='TPanel', component='BandaV', props='Align=alTop')
    o = otros(r)
    lay = {b.get('name'): b for b in (mc.como_json(d(command='layout', path=V)) or {}).get('boxes', [])}
    memo = lay.get('MemoV', {})
    malos = [x for x in o if (x.startswith('MemoV: Top = ') and x.split('= ')[1] != str(memo.get('y'))) or
             (x.startswith('MemoV: Height = ') and x.split('= ')[1] != str(memo.get('h')))]
    check('V2 VCL a 120 PPI, insert de un alTop junto a un alClient: lo que othersWritten escribe del vecino casa '
          'con donde el layout lo pone (ROJO contra la 1.31.0 de antes del revisor: Top = 41 con el panel a 51)',
          not mc.fallo(r) and memo and not malos and any(x.startswith('MemoV: Top = ') for x in o), (o, memo, r[:300]))

    # ---------------------------------------------------------------- FMX: la pestana activa
    r = d(command='insert', path=F, items=[
        {'classname': 'TTabControl', 'component': 'Pest',
         'props': 'Position.X=330;Position.Y=12;Width=280;Height=200'},
        {'classname': 'TTabItem', 'component': 'TabA', 'parent': 'Pest'},
        {'classname': 'TTabItem', 'component': 'TabB', 'parent': 'Pest'}])
    check('T1 insert items de un TTabControl con dos TTabItem: activa la ultima soltada, como el IDE (ROJO)',
          not mc.fallo(r) and any(l.strip() == 'TabIndex = 1' for l in bloque(F, 'Pest')),
          (r[:300], bloque(F, 'Pest')[:12]))
    items = (mc.como_json(r) or {}).get('items') or []
    check('T2 ...y la respuesta del item lo dice en othersWritten (ROJO)',
          len(items) == 3 and any(x.startswith('Pest: TabIndex') for x in items[2].get('othersWritten') or []),
          [i.get('othersWritten') for i in items])
    r = d(command='insert', path=F, classname='TTabItem', component='TabC', parent='Pest')
    check('T3 insert de uno mas en el mismo TTabControl: pasa a ser la activa (ROJO)',
          not mc.fallo(r) and any(l.strip() == 'TabIndex = 2' for l in bloque(F, 'Pest'))
          and any(x.startswith('Pest: TabIndex = 2') for x in otros(r)), (r[:400], bloque(F, 'Pest')[:12]))
    # T5 (P9 de la 1.31, 1.32): el bloque de la activa lleva IsSelected = True, como lo guarda el IDE, y la que
    # deja de serlo, False. Su bloque sale del juez de propiedades, que no la soltaba: ahora la suelta (--dropped)
    check('T5 ...y su bloque dice IsSelected = True, y la de antes False (ROJO contra la 1.31.0: False en las dos)',
          'IsSelected = True' in [l.strip() for l in bloque(F, 'TabC')] and
          'IsSelected = False' in [l.strip() for l in bloque(F, 'TabB')] and
          any(x.startswith('TabB: IsSelected = False') for x in otros(r)), (bloque(F, 'TabC'), bloque(F, 'TabB'), otros(r)))

    r = d(command='insert', path=F, items=[
        {'classname': 'TTabControl', 'component': 'Pest2',
         'props': 'Position.X=330;Position.Y=430;Width=280;Height=200'},
        {'classname': 'TTabItem', 'component': 'TabX', 'parent': 'Pest2'}])
    check('fixture: otro TTabControl con su pestana activa',
          not mc.fallo(r) and any(l.strip() == 'TabIndex = 0' for l in bloque(F, 'Pest2')), r[:300])
    r = d(command='set', path=F, component='TabC', parent='Pest2')
    check('T4 set parent= de un TTabItem a otro TTabControl: pasa a ser la activa de su padre nuevo (ROJO)',
          not mc.fallo(r) and any(l.strip() == 'TabIndex = 1' for l in bloque(F, 'Pest2'))
          and any(x.startswith('Pest2: TabIndex = 1') for x in otros(r)), (r[:400], bloque(F, 'Pest2')[:12]))

    # ---------------------------------------------------------------- una clase con su unidad
    r = d(command='info', classname='FMX.Grid.TColumn', framework='fmx', filter='Header')
    check('C1 info de una clase con su unidad delante, como Pascal: la de esa unidad (ROJO contra 1.30.1)',
          (mc.como_json(r) or {}).get('unit') == 'FMX.Grid' and (mc.como_json(r) or {}).get('class') == 'TColumn',
          r[:300])
    r = d(command='info', classname='FMX.Grid.TNoHay', framework='fmx')
    check('C2 (guarda) una que esa unidad no declara: DSGN-015', mc.abre(r, 'SR_DESIGNER_CLASS_FMT'), r[:300])
    # una ANIDADA tambien lleva punto: la tabla la escribe con su contenedor, y DSGN-155 manda pedirla asi
    # (revisor del paisaje de la 1.31: partir siempre por el ultimo punto la dejo sin encontrar)
    r = d(command='info', classname='TGridPanelLayout.TColumnCollection', framework='fmx')
    check('C3 info de una clase anidada (TGridPanelLayout.TColumnCollection): la encuentra (ROJO contra 1.31.0 '
          'de antes del revisor: DSGN-015)', not mc.fallo(r) and (mc.como_json(r) or {}).get('class'), r[:300])
    r = d(command='info', classname='FMX.Layouts.TGridPanelLayout.TColumnCollection', framework='fmx')
    check('C3b ...y con su unidad delante, la frontera unidad/clase la dice la tabla',
          not mc.fallo(r) and (mc.como_json(r) or {}).get('unit') == 'FMX.Layouts', r[:300])

    # ---------------------------------------------------------------- set parent= y la sangria
    r = d(command='insert', path=F, items=[
        {'classname': 'TPanel', 'component': 'Caja1', 'props': 'Position.X=12;Position.Y=230'},
        {'classname': 'TPanel', 'component': 'Caja2', 'props': 'Position.X=230;Position.Y=230'},
        {'classname': 'TLabel', 'component': 'Hijo', 'parent': 'Caja1'}])
    check('fixture: dos cajas y un hijo', not mc.fallo(r) and bloque(F, 'Hijo'), r[:300])
    texto = lee_bom(F)
    viejo = '\r\n'.join(bloque(F, 'Hijo'))
    texto = texto.replace(viejo, '\r\n'.join(' ' * 14 + l for l in bloque(F, 'Hijo')))
    with open(F, 'w', encoding='utf-8-sig', newline='') as f:
        f.write(texto)
    check('fixture: el bloque de Hijo sangrado a mano a 18', bloque(F, 'Hijo')[0].startswith(' ' * 18 + 'object'),
          bloque(F, 'Hijo')[:2])
    r = d(command='set', path=F, component='Hijo', parent='Caja2')
    b = bloque(F, 'Hijo')
    check('R1 set parent= de un bloque sangrado a mano: a la sangria de su nuevo nivel (ROJO contra 1.30.1)',
          not mc.fallo(r) and b and b[0].startswith('    object Hijo:') and b[1].startswith('      ')
          and not b[1].startswith('       ') and b[-1] == '    end', (r[:300], b[:3], b[-1:]))

    # ---------------------------------------------------------------- una referencia al ancestro
    s.call('delphi_create', {'kind': 'project-vcl', 'name': 'Her', 'dir': HER})
    DPR = os.path.join(HER, 'Her.dpr')
    r = s.call('delphi_create', {'kind': 'form-vcl', 'name': 'UBase', 'project': DPR, 'formname': 'FormBase',
                                 'autocreate': 'no'})
    check('fixture: form base', not mc.fallo(r), r[:200])
    BDFM, BPAS = os.path.join(HER, 'UBase.dfm'), os.path.join(HER, 'UBase.pas')
    dfm = lee_bom(BDFM) if mc.lee(BDFM) else ''
    fin = dfm.rstrip().rfind('end')
    escribe_bom(BDFM, dfm[:fin] + "  object BtnBase: TButton\r\n    Left = 8\r\n    Top = 8\r\n    Width = 75\r\n"
                "    Height = 25\r\n    Caption = 'Base'\r\n    TabOrder = 0\r\n  end\r\n"
                "  object DSFicha: TDataSource\r\n    Left = 120\r\n    Top = 8\r\n  end\r\n" + dfm[fin:])
    pas = lee_bom(BPAS)
    pas = pas.replace('Vcl.Dialogs;', 'Vcl.Dialogs, Vcl.StdCtrls, Data.DB;', 1)
    pas = pas.replace('TFormBase = class(TForm)\r\n',
                      'TFormBase = class(TForm)\r\n    BtnBase: TButton;\r\n    DSFicha: TDataSource;\r\n', 1)
    escribe_bom(BPAS, pas)
    check('fixture: la base trae DSFicha y BtnBase', 'DSFicha: TDataSource;' in pas and 'Data.DB' in pas, pas[:500])
    r = s.call('delphi_create', {'kind': 'form-vcl', 'name': 'UHija', 'project': DPR, 'formname': 'FormHija',
                                 'ancestor': 'TFormBase'})
    HDFM = os.path.join(HER, 'UHija.dfm')
    check('fixture: form hija heredada', not mc.fallo(r) and 'inherited' in mc.lee(HDFM), r[:300])
    r = d(command='insert', path=HDFM, classname='TDBEdit', component='EdNombre')
    check('fixture: un TDBEdit en la hija', not mc.fallo(r) and bloque(HDFM, 'EdNombre'), r[:300])
    r = d(command='set', path=HDFM, component='EdNombre', prop='DataSource', value='DSFicha')
    check('H1 set de una referencia a un componente del ancestro: se escribe (ROJO contra 1.30.1: DSGN-098)',
          not mc.fallo(r) and any(l.strip() == 'DataSource = DSFicha' for l in bloque(HDFM, 'EdNombre')),
          (r[:300], bloque(HDFM, 'EdNombre')))
    antes = mc.lee(HDFM)
    r = d(command='set', path=HDFM, component='EdNombre', prop='DataSource', value='NoHay')
    check('H2 (guarda) una que no esta ni en el ancestro: DSGN-098, nada escrito',
          mc.abre(r, 'SR_DESIGNER_REFERENCIA_NO_ESTA_FMT') and mc.lee(HDFM) == antes, r[:300])
    r = d(command='set', path=HDFM, component='EdNombre', prop='DataSource', value='BtnBase')
    check('H3 una del ancestro de otro tipo: la negativa del TIPO, no la de que no esta (ROJO contra 1.30.1)',
          mc.abre(r, 'SR_DESIGNER_REFERENCIA_TIPO_FMT') and mc.lee(HDFM) == antes, r[:300])

    # E1: un form de los Samples, guardado por el IDE; sin ellos instalados, no se mide (y se dice)
    # los Samples cuelgan del BDSCOMMONDIR que pone el rsvars.bat del IDE (como test_designer_corpus)
    MUESTRA = os.path.join(mc.variable_de_rsvars(s.call, 'BDSCOMMONDIR'), 'Samples', 'Object Pascal',
                           r'RTL\Tethering\BDShoppingList\VCL\Unit2.dfm')
    if os.path.isfile(MUESTRA):
        EXP = os.path.join(JAIL, 'explicit')
        os.makedirs(EXP)
        EDFM = os.path.join(EXP, 'Unit2.dfm')
        open(EDFM, 'wb').write(open(MUESTRA, 'rb').read())
        open(EDFM[:-4] + '.pas', 'wb').write(open(MUESTRA[:-4] + '.pas', 'rb').read())
        antes = [l.strip() for l in bloque(EDFM, 'DBNavigator1')]
        r = d(command='set', path=EDFM, component='DBNavigator1', prop='Hint', value="'x'")
        j = mc.como_json(r) or {}
        despues = [l.strip() for l in bloque(EDFM, 'DBNavigator1')]
        check('E1 set Hint del DBNavigator alBottom de un form del IDE: sus Explicit* de la carga, enteras en loadRemoved '
              'con DSGN-203, y el bloque sin ninguna',
              'ExplicitLeft = -2' in antes and not mc.fallo(r) and "Hint = 'x'" in despues
              and not any(l.startswith('Explicit') for l in despues)
              and sorted(j.get('loadRemoved') or []) == sorted(l.split(' =')[0] for l in antes if l.startswith('Explicit'))
              and mc.es(str(j.get('loadNote', '')), 'SN_DESIGNER_CARGA_TAMBIEN_ESCRIBE_FMT'), (r[:400], antes, despues))
    else:
        # NOTA al principio de la linea: run_all la recoge (no se pierde en silencio)
        print('NOTA E1 sin medir: no estan los Samples del IDE (%s)' % MUESTRA)
finally:
    s.cierra()

mc.borra(BASE)
mc.fin('1.31: el disenador escribe lo que un cambio hace en otros componentes')
