# -*- coding: utf-8 -*-
"""1.38, la lista de cierre: lo que se sabia y estaba apuntado para "cuando se vea" (David, 23-dic-2026: "tenemos que dejar
la 1.38 ya libres de agujeros conocidos y de cosas conocidas").

  L1 un insert SUELTO con un evento y, ademas, TabOrder, Align o Anchors: se guarda todo lo pedido (ROJO contra la 1.37: el
     evento no se puede poner sobre el form cargado, todo iba al texto, y el TabOrder perdia contra el soltado y los
     Anchors contra el Align). En los dos marcos
  L2 lo mismo con set: un evento junto a un Align y unos Anchors
  L3 una tanda de set con un evento y algo que mueve a otros: en una carga
  L4 VCL: set del alto Y el ancho de un panel alTop con un boton pegado a su derecha: el ancho no se queda, se dice, y el
     boton sigue en su sitio (ROJO contra la 1.37: fuera del panel; lo hace la propia VCL en modo diseno)
  L5 un form heredado y el nombre de un componente de su ancestro que NO tiene campo en la unidad: negado (DSGN-096), con
     insert, con items y con set Name (ROJO contra la 1.37: escrito, y el form ya no se abria)
  L5b ...y al reves (revisor de la 1.38): un insert SIN nombre en el ancestro no pone el que ya usa un form que hereda
     de el - directo, o un nieto listado antes que su padre - (ROJO contra la 1.37: Button1, y el que hereda no se crea)
  L6 dos botones de radio marcados en la misma llamada: del primero se dice que otro lo cambio despues (DSGN-278), no que
     Checked=True es "el valor que ya da su clase" (ROJO antes: DSGN-165). En insert y set items=, y en los dos marcos; lo
     que de verdad es el valor de la clase, y lo que coloca su propio Align, como siempre

Uso:  python tests/python/test_cierre_138.py [ruta-a-DelphiLspMcp.exe]
"""
import atexit
import os
import re
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('cierre_138')
JAIL = os.path.join(BASE, 'jail')
SRV = os.path.join(BASE, 'srv')
os.makedirs(JAIL)
atexit.register(mc.borra, BASE)
EXE = mc.copia_exe(SRV, con_render=True)
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='cierre-138', t=300)
CLIC = 'procedure Clic(Sender: TObject);\nbegin\n  Tag := 1;\nend;'


def d(**kw):
    return s.call('delphi_designer', kw, t=300)


def proyecto(nombre, kind, ext, base=()):
    carpeta = os.path.join(JAIL, nombre)
    s.call('delphi_create', {'kind': kind, 'name': 'App', 'dir': carpeta})
    f = os.path.join(carpeta, 'UMain' + ext)
    r = s.call('delphi_edit', {'path': os.path.join(carpeta, 'UMain.pas'), 'insert': 'metodo', 'inclass': 'TFormMain',
                               'visibility': 'published', 'code': CLIC})
    check('fixture: %s, con el metodo Clic' % nombre, not mc.fallo(r), r[:300])
    for it in base:
        r = d(command='insert', path=f, **it)
        check('fixture: %s en %s' % (it['component'], nombre), not mc.fallo(r), r[:300])
    return f


def bloque(f, nombre):
    """Las lineas propias de NOMBRE en el form: sin las de sus hijos."""
    fuera, dentro, hondo = [], False, 0
    for l in open(f, encoding='utf-8-sig', errors='replace').read().splitlines():
        t = l.strip()
        if not dentro:
            dentro = re.match(r'(object|inherited|inline) %s:' % nombre, t) is not None
            continue
        if re.match(r'(object|inherited|inline) ', t):
            hondo += 1
        elif t == 'end' and hondo:
            hondo -= 1
        elif t == 'end':
            break
        elif not hondo:
            fuera.append(t)
    return fuera


try:
    for _fw, _r in mc.espera_tablas(lambda tool, args, t=120: s.call(tool, args, t=t)):
        check('fixture: tabla del disenador %s lista' % _fw, mc.tabla_lista(_r), _r[:200])

    # ---------------------------------------------------------------------------------- L1
    V = proyecto('Vcl', 'project-vcl', '.dfm', [{'classname': 'TButton', 'component': 'B1', 'props': 'Left=200;Top=200'},
                                                {'classname': 'TButton', 'component': 'B2', 'props': 'Left=200;Top=240'}])
    r = d(command='insert', path=V, classname='TButton', component='Primero',
          props='OnClick=Clic;TabOrder=0;Align=alRight;Anchors=[akTop, akRight];Width=90')
    b = bloque(V, 'Primero')
    check('L1 VCL: insert con un evento, y el TabOrder, el Align, los Anchors y el ancho pedidos, todos escritos (ROJO contra '
          'la 1.37: el TabOrder y los Anchors se perdian)', not mc.fallo(r) and 'OnClick = Clic' in b and 'TabOrder = 0' in b
          and 'Align = alRight' in b and 'Anchors = [akTop, akRight]' in b and 'Width = 90' in b, (b, r[:400]))
    check('L1 ...y los otros dos, detras en el tabulador, sin repetir', 'TabOrder = 1' in bloque(V, 'B1') and
          'TabOrder = 2' in bloque(V, 'B2'), (bloque(V, 'B1'), bloque(V, 'B2')))
    F = proyecto('Fmx', 'project-fmx', '.fmx', [{'classname': 'TButton', 'component': 'B1', 'props': 'Position.X=200;Position.Y=200'},
                                                {'classname': 'TButton', 'component': 'B2', 'props': 'Position.X=200;Position.Y=240'}])
    r = d(command='insert', path=F, classname='TButton', component='Primero',
          props="OnClick=Clic;TabOrder=0;Align=Bottom;Visible=False;Text='x'")
    b = bloque(F, 'Primero')
    check('L1 FMX: insert con un evento y el TabOrder pedido, escrito', not mc.fallo(r) and 'OnClick = Clic' in b
          and 'TabOrder = 0' in b and 'Align = Bottom' in b and 'Visible = False' in b, (b, r[:400]))
    check('L1 FMX: ...alineado de verdad (puesto en su orden, antes de ocultarlo), no en 10,10',
          'Position.Y = 10.000000000000000000' not in b and any(x.startswith('Size.Width = ') for x in b), b)

    # ---------------------------------------------------------------------------------- L2
    r = d(command='set', path=V, component='B2', props='OnClick=Clic;Align=alLeft;Anchors=[akLeft, akBottom]')
    b = bloque(V, 'B2')
    check('L2 VCL: set con un evento, un Align y unos Anchors: los tres (ROJO contra la 1.37: sin los Anchors)',
          not mc.fallo(r) and 'OnClick = Clic' in b and 'Align = alLeft' in b and 'Anchors = [akLeft, akBottom]' in b,
          (b, r[:400]))

    # ---------------------------------------------------------------------------------- L3
    T = proyecto('Tanda', 'project-fmx', '.fmx', [
        {'classname': 'TPanel', 'component': 'Arriba', 'props': 'Align=Top;Size.Height=40'},
        {'classname': 'TPanel', 'component': 'Resto', 'props': 'Align=Client'},
        {'classname': 'TButton', 'component': 'Bot', 'parent': 'Arriba'}])
    p0 = mc.pasadas_del_ayudante(SRV)
    r = d(command='set', path=T, items=[{'component': 'Bot', 'props': 'OnClick=Clic;Tag=3'},
                                        {'component': 'Arriba', 'prop': 'Size.Height', 'value': '60'}])
    n = mc.pasadas_del_ayudante(SRV) - p0
    j = mc.como_json(r) or {}
    # las pasadas del ayudante, no lo que el servidor dice de si mismo: con el evento y sin el, y el form de antes
    check('L3 una tanda de set con un evento y algo que mueve a otros: junta (%d pasadas), y lo movido dicho una vez' % n,
          not mc.fallo(r) and 0 < n <= 3 and mc.es(j.get('note', ''), 'SN_DESIGNER_SET_ITEMS_EN_ORDEN_FMT') and
          any(x.startswith('Resto: ') for x in j.get('othersWritten') or []), (n, r[:700]))
    check('L3 ...con las dos escritas', 'OnClick = Clic' in bloque(T, 'Bot') and 'Tag = 3' in bloque(T, 'Bot') and
          'Size.Height = 60.000000000000000000' in bloque(T, 'Arriba'), (bloque(T, 'Bot'), bloque(T, 'Arriba')))

    # ---------------------------------------------------------------------------------- L4
    A = proyecto('Ancho', 'project-vcl', '.dfm', [
        {'classname': 'TPanel', 'component': 'Cab', 'props': 'Align=alTop;Height=40'},
        {'classname': 'TButton', 'component': 'Der', 'parent': 'Cab', 'props': 'Left=500;Top=8;Anchors=[akTop, akRight]'},
        {'classname': 'TMemo', 'component': 'Resto', 'props': 'Align=alClient'}])
    ancho = next(x for x in bloque(A, 'Cab') if x.startswith('Width = '))
    r = d(command='set', path=A, component='Cab', props='Height=60;Width=800')
    j = mc.como_json(r) or {}
    check('L4 el alto se cambia, el ancho no se queda y el boton de la derecha sigue en su sitio (ROJO contra la 1.37)',
          not mc.fallo(r) and 'Height = 60' in bloque(A, 'Cab') and ancho in bloque(A, 'Cab') and 'Left = 500' in bloque(A, 'Der'),
          (bloque(A, 'Cab'), bloque(A, 'Der'), r[:500]))
    por_prop = {p['prop']: p for p in j.get('props') or []}
    check('L4 ...y la respuesta dice de Width con que valor se quedo, y nada del boton',
          str(por_prop.get('Width', {}).get('storedAs')) == ancho[8:] and 'storedAs' not in por_prop.get('Height', {}) and
          not any(x.startswith('Der:') for x in j.get('othersWritten') or []), r[:700])
    check('L4 ...con el vecino recolocado', any(x.startswith('Resto:') for x in j.get('othersWritten') or []) and
          'Top = 60' in bloque(A, 'Resto'), bloque(A, 'Resto'))

    # ---------------------------------------------------------------------------------- L5
    H = proyecto('Hereda', 'project-vcl', '.dfm', [{'classname': 'TButton', 'component': 'ConCampo'},
                                                   {'classname': 'TButton', 'component': 'SinCampo'}])
    carpeta = os.path.dirname(H)
    pas = open(os.path.join(carpeta, 'UMain.pas'), 'rb').read()
    sin = re.sub(rb'\r?\n *SinCampo: TButton;', b'', pas)
    mc.escribe_bytes(os.path.join(carpeta, 'UMain.pas'), sin)
    check('fixture: SinCampo, en el form y no en la clase', sin != pas and 'SinCampo' in open(H, encoding='utf-8-sig').read())
    mc.escribe_bytes(os.path.join(carpeta, 'UHijo.pas'), '\r\n'.join([
        'unit UHijo;', '', 'interface', '', 'uses', '  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, UMain;', '',
        'type', '  TFormHijo = class(TFormMain)', '  private', '  public', '  end;', '', 'implementation', '', '{$R *.dfm}',
        '', 'end.', '']).encode())
    hijo = os.path.join(carpeta, 'UHijo.dfm')
    mc.escribe_bytes(hijo, '\r\n'.join(['inherited FormHijo: TFormHijo', "  Caption = 'FormHijo'", 'end', '']).encode())
    r = s.call('delphi_config', {'command': 'add-unit', 'project': os.path.join(carpeta, 'App.dproj'), 'path': 'UHijo.pas'})
    check('fixture: el form que hereda, en el proyecto', not mc.fallo(r), r[:300])
    r = d(command='insert', path=hijo, classname='TEdit', component='Propio')
    check('fixture: uno propio, con otro nombre, si', not mc.fallo(r), r[:300])
    def dos():
        return open(hijo, 'rb').read(), open(os.path.join(carpeta, 'UHijo.pas'), 'rb').read()

    antes = dos()
    for nombre in ('ConCampo', 'SinCampo'):
        for que, kw in (('insert', {'command': 'insert', 'classname': 'TEdit', 'component': nombre}),
                        ('items', {'command': 'insert', 'items': [{'classname': 'TEdit', 'component': nombre.upper()},
                                                                  {'classname': 'TLabel'}]}),
                        ('set Name', {'command': 'set', 'component': 'Propio', 'prop': 'Name', 'value': nombre})):
            r = d(path=hijo, **kw)
            check('L5 %s con el nombre %s, de un componente del ancestro: negado, nada escrito' % (que, nombre),
                  mc.es(r, 'SR_DESIGNER_NOMBRE_OCUPADO_FMT') and dos() == antes, r[:300])

    # L5b al reves: el nombre que pone el SERVIDOR en el ancestro no es el de un form que hereda de el. El nieto va en
    # el proyecto ANTES que su padre: su clase entra en la familia en la segunda pasada
    r = d(command='insert', path=hijo, classname='TButton', component='Button1')
    check('fixture: Button1, en el form que hereda', not mc.fallo(r), r[:300])
    for unidad, clase, padre, usa, cuerpo in (
            ('UNieto', 'TFormNieto', 'TFormHijoDos', 'UHijoDos', ['  object Button2: TButton', '    Left = 8', '    Top = 8',
                                                              '    Width = 75', '    Height = 25', '  end']),
            ('UHijoDos', 'TFormHijoDos', 'TFormMain', 'UMain', [])):
        mc.escribe_bytes(os.path.join(carpeta, unidad + '.pas'), '\r\n'.join([
            'unit %s;' % unidad, '', 'interface', '', 'uses', '  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, %s;' % usa,
            '', 'type', '  %s = class(%s)' % (clase, padre)] + (['    Button2: TButton;'] if cuerpo else []) + [
            '  private', '  public', '  end;', '', 'implementation', '', '{$R *.dfm}', '', 'end.', '']).encode())
        mc.escribe_bytes(os.path.join(carpeta, unidad + '.dfm'), '\r\n'.join(
            ['inherited %s: %s' % (clase[1:], clase)] + cuerpo + ['end', '']).encode())
        r = s.call('delphi_config', {'command': 'add-unit', 'project': os.path.join(carpeta, 'App.dproj'), 'path': unidad + '.pas'})
        check('fixture: %s, en el proyecto' % unidad, not mc.fallo(r), r[:300])
    dpr = open(os.path.join(carpeta, 'App.dpr'), encoding='utf-8-sig').read()
    check('fixture: el nieto, listado antes que su padre, y los dos con su form',
          0 < dpr.find('UNieto.pas') < dpr.find('UHijoDos.pas') and '{FormNieto}' in dpr and '{FormHijoDos}' in dpr, dpr[:600])
    r = d(command='insert', path=H, classname='TButton')
    check('L5b insert sin nombre en el ancestro: ni el Button1 del que hereda ni el Button2 del nieto (ROJO: Button1)',
          (mc.como_json(r) or {}).get('inserted') == 'Button3', r[:300])
    r = d(command='insert', path=H, items=[{'classname': 'TButton'}, {'classname': 'TButton'}])
    check('L5b ...y dos en una tanda, los siguientes', (mc.como_json(r) or {}).get('inserted') == ['Button4', 'Button5'], r[:300])

    # ---------------------------------------------------------------------------------- L6
    for marco, kind, ext, marcado, juego in (('VCL', 'project-vcl', '.dfm', 'Checked', ''),
                                             ('FMX', 'project-fmx', '.fmx', 'IsChecked', 'GroupName=g;')):
        R = proyecto('Radio' + marco, kind, ext)
        r = d(command='insert', path=R, items=[
            {'classname': 'TRadioButton', 'component': 'Uno', 'props': juego + '%s=True;Visible=True' % marcado},
            {'classname': 'TRadioButton', 'component': 'Dos', 'props': juego + '%s=True' % marcado}])
        de = {i['inserted']: {p['prop']: p for p in i.get('props') or []} for i in (mc.como_json(r) or {}).get('items') or []}
        uno, dos = de.get('Uno', {}), de.get('Dos', {})
        linea = '%s = True' % marcado
        check('L6 %s insert items=: marcado queda solo el segundo' % marco, not mc.fallo(r) and
              linea not in bloque(R, 'Uno') and linea in bloque(R, 'Dos'), (bloque(R, 'Uno'), bloque(R, 'Dos'), r[:400]))
        check('L6 %s ...y del primero se dice que otro lo cambio despues' % marco,
              mc.es(uno.get(marcado, {}).get('notStored', ''), 'SN_DESIGNER_IDE_LO_CAMBIO_OTRA_FMT'), r[:900])
        check('L6 %s ...del Visible=True, que es el valor de su clase' % marco,
              mc.es(uno.get('Visible', {}).get('notStored', ''), 'SN_DESIGNER_IDE_NO_GUARDA_FMT'), uno)
        check('L6 %s ...y del segundo, nada' % marco, marcado in dos and 'notStored' not in dos[marcado], dos)
        r = d(command='set', path=R, items=[{'component': 'Dos', 'prop': marcado, 'value': 'True'},
                                            {'component': 'Uno', 'prop': marcado, 'value': 'True'},
                                            {'component': 'Dos', 'prop': 'Tag', 'value': '4'}])
        check('L6 %s set items=: el que ya estaba marcado, y otro despues: queda el ultimo, y se dice' % marco,
              not mc.fallo(r) and linea in bloque(R, 'Uno') and linea not in bloque(R, 'Dos') and 'Tag = 4' in bloque(R, 'Dos')
              and mc.es(r, 'SN_DESIGNER_IDE_LO_CAMBIO_OTRA_FMT') and not mc.es(r, 'SN_DESIGNER_IDE_NO_GUARDA_FMT'),
              (bloque(R, 'Uno'), bloque(R, 'Dos'), r[:900]))
        # (dirigido de Hermes de la 1.38: el primero decia tambien "Nothing was written: already loads with what was asked")
        r = d(command='set', path=R, items=[{'component': 'Dos', 'prop': marcado, 'value': 'True'},
                                            {'component': 'Uno', 'prop': marcado, 'value': 'True'}])
        de = {i.get('set'): i for i in (mc.como_json(r) or {}).get('items') or []}
        check('L6 %s ...y el que otro deshace, que queda como estaba: lo cambio otro, y no ademas "ya estaba" (ROJO)' % marco,
              not mc.fallo(r) and mc.es(str(de.get('Dos')), 'SN_DESIGNER_IDE_LO_CAMBIO_OTRA_FMT')
              and not mc.es(str(de.get('Dos')), 'SN_DESIGNER_NADA_CAMBIA_FMT')
              and mc.es(str(de.get('Uno')), 'SN_DESIGNER_NADA_CAMBIA_FMT'), r[:1200])
        # el ancho de uno que coloca su propio Align no lo cambia otro
        r = d(command='insert', path=R, items=[
            {'classname': 'TPanel', 'component': 'P1', 'props': 'Align=%s;Width=50' % ('alTop' if marco == 'VCL' else 'Top')},
            {'classname': 'TPanel', 'component': 'P2', 'props': 'Align=%s' % ('alTop' if marco == 'VCL' else 'Top')}])
        check('L6 %s ...y el ancho de un alineado arriba, por su Align y no por otro' % marco,
              not mc.fallo(r) and mc.es(r, 'SN_DESIGNER_IDE_GUARDA_OTRO_FMT') == (marco == 'VCL')
              and mc.no_es(r, 'SN_DESIGNER_IDE_LO_CAMBIO_OTRA_FMT'), r[:900])
finally:
    s.cierra()
mc.fin('1.38: la lista de cierre')
