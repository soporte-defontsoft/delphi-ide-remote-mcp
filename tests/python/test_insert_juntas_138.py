# -*- coding: utf-8 -*-
"""1.38: un insert items= se juzga en UNA carga del form, no en tres por pieza. Informe de campo (22 y 23-dic-2026): una
ficha FMX de 620 piezas, y con 240 ya puestas solo cabian 4 por llamada (217 piezas en 1.346 s; DSGN-254 con mas, sin
escribir nada). Medido aqui en un .fmx de 240 piezas: 3 pasadas del ayudante por pieza, y la que pregunta a los editores
del IDE pesa como las otras dos. Ahora 4 o 5 por tanda, tenga las piezas que tenga, y el resultado es el de los sueltos.

  T1 FMX, una ficha de 11 piezas - un contenedor nuevo con los suyos dentro, Align, textos, un TTabControl con dos
     pestanas, un TRectangle (sin tabulador) por medio y un TabOrder del agente -: 5 pasadas como mucho, y el .fmx y el
     .pas IGUALES, byte a byte, que los de los mismos insert sueltos (ROJO contra la 1.37: 3 por pieza). La primera
     version dejaba seleccionada la primera pestana y corria el tabulador: los de despues ya estaban dentro
  T2 VCL, en un form a 120 PPI: cada pieza nueva, tambien la de dentro de otra, con el tamano escalado del disenador, y
     los ficheros iguales que los de los sueltos (la primera version no escalaba la de dentro)
  T3 una que mueve a otros de FUERA de la tanda (un alTop junto a un alClient): en una carga, el vecino recolocado como
     con los sueltos, y la respuesta lo dice una vez, de la tanda (othersWritten)
  T4 con una no visual en la tanda: de una en una, como siempre, y el resultado el de los sueltos
  T5 los nombres que pone el IDE (sin component=), como los de los sueltos
  T6 una entrada negada en una tanda que iba junta: la negativa de siempre dice cual, y nada escrito
  Del revisor independiente de esto mismo (23-dic-2026), y de repetir sus casos:
  T7 VCL, las clases que NACEN alineadas (TToolBar, TStatusBar, TSplitter) entre las que reciben su Align: el splitter
     entre el arbol y las paginas, y las barras y el tabulador como con los sueltos (la primera version dejaba el
     splitter en el borde del form)
  T8 VCL, dos barras nuevas bajo un panel: el orden de los sueltos, que sale de su Top al entrar
  T9 VCL, dos paginas nuevas con algo anclado a la derecha en cada una: la que no se ve guarda tambien su DesignSize (con
     0,0, su contenido crece de mas al ejecutarse)
  T10 un evento en la tanda: sigue yendo junta (el ayudante dice cual no pudo poner y va en el texto); mandaba 60
     botones de uno en uno, y DSGN-254 no decia por que
  T11 un insert SUELTO de una clase que declaran dos unidades, con el uses en ramas: negado como siempre (USES-001), no
     un campo sin su unidad
  T12 (prueba de cliente con Haiku) cinco filas alineadas arriba o a la izquierda, sin dar su posicion: a la vista, en el
     orden en que se piden, sueltas y en tanda, en los dos marcos, tambien con un evento. Quedaban 1 5 4 3 2: cada una
     entraba en 10,10, delante de todas menos la primera (ROJO contra la 1.37). La que da su posicion va donde dice
  T17 (informe de campo, 26-dic-2026: 18 controles, dos veces DSGN-254) un form que YA tenia uno de una clase sin
     paquete: la tanda va junta, igual que los sueltos, y solo los hijos de SU padre llevan la nota de que no se sabe
     donde los deja el IDE (ROJO sin el arreglo: de una en una, 61 pasadas con aquellos 18, y sin decir por que)
  T18 lo de T17 con un evento y otro form en la carpeta: el ayudante dice que un evento no se pone sobre el form ya
     cargado, y no se relanza sin los vecinos (ROJO sin el arreglo: dos pasadas mas, que no podian servir)

Uso:  python tests/python/test_insert_juntas_138.py [ruta-a-DelphiLspMcp.exe]
"""
import atexit
import os
import re
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('insert_juntas_138')
JAIL = os.path.join(BASE, 'jail')
SRV = os.path.join(BASE, 'srv')
os.makedirs(JAIL)
atexit.register(mc.borra, BASE)
EXE = mc.copia_exe(SRV, con_render=True)
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='insert-juntas-138', t=300)
MAX_PASADAS = 5


def insert(form, **kw):
    return s.call('delphi_designer', dict(kw, command='insert', path=form), t=300)


def gemelos(nombre, kind, ext, base=()):
    """Dos proyectos iguales, con lo de BASE ya puesto: (form de los sueltos, form de la tanda)."""
    fs = []
    for k in ('S', 'T'):
        d = os.path.join(JAIL, nombre + k)
        s.call('delphi_create', {'kind': kind, 'name': 'App', 'dir': d})
        f = os.path.join(d, 'UMain' + ext)
        for it in base:
            r = insert(f, **it)
            check('fixture: %s en %s' % (it['component'], nombre + k), not mc.fallo(r), r[:200])
        fs.append(f)
    return fs


def lee(f):
    return open(f, 'rb').read(), open(os.path.splitext(f)[0] + '.pas', 'rb').read()


def pasadas():
    return mc.pasadas_del_ayudante(SRV)


def primera(a, b):
    """La primera linea distinta de dos ficheros, con las de alrededor."""
    A, B = a.splitlines(), b.splitlines()
    i = next((k for k in range(min(len(A), len(B))) if A[k] != B[k]), min(len(A), len(B)))
    return A[max(0, i - 3):i + 3], B[max(0, i - 3):i + 3]


def sin_explicit(b):
    """Sin las Explicit* de la VCL: los limites que tenia uno antes de alinearse, que cada carga recalcula."""
    return re.sub(rb'\r?\n *Explicit\w+ = [^\r\n]*', b'', b)


def compara(que, sueltos, tanda, items, juntas=True, limpia=lambda b: b):
    """Los sueltos en SUELTOS y la tanda en TANDA: la respuesta de la tanda, y las dos comprobaciones de siempre."""
    for it in items:
        r = insert(sueltos, **it)
        check('fixture: %s, suelto' % it.get('component', it['classname']), not mc.fallo(r), r[:200])
    p0 = pasadas()
    r = insert(tanda, items=items)
    n = pasadas() - p0
    if juntas:
        check('%s: %d piezas en %d pasadas del ayudante como mucho (ROJO contra la 1.37: 3 por pieza)'
              % (que, len(items), MAX_PASADAS), not mc.fallo(r) and 0 < n <= MAX_PASADAS, (n, r[:300]))
    else:
        check('%s: de una en una, como siempre (mas de %d pasadas)' % (que, MAX_PASADAS),
              not mc.fallo(r) and n > MAX_PASADAS, (n, r[:300]))
    a, b = lee(sueltos), lee(tanda)
    check('%s: el form IGUAL que el de los sueltos%s' % (que, '' if limpia is sin_explicit else ', byte a byte'),
          limpia(a[0]) == limpia(b[0]), primera(limpia(a[0]), limpia(b[0])))
    check('%s: ...y su .pas (los campos y las unidades, en su orden)' % que, a[1] == b[1], (len(a[1]), len(b[1])))
    return r


try:
    for _fw, _r in mc.espera_tablas(lambda tool, args, t=120: s.call(tool, args, t=t)):
        check('fixture: tabla del disenador %s lista' % _fw, mc.tabla_lista(_r), _r[:200])

    # ---------------------------------------------------------------------------------- T1
    F1, F2 = gemelos('Ficha', 'project-fmx', '.fmx', [{'classname': 'TButton', 'component': 'Viejo'}])
    r = compara('T1 FMX', F1, F2, [
        {'classname': 'TRectangle', 'component': 'Ficha', 'props': 'Position.X=20;Position.Y=60;Size.Width=320;'
                                                                   'Size.Height=240;Fill.Color=xFFF0F0F0'},
        {'classname': 'TLayout', 'component': 'Cabecera', 'parent': 'Ficha', 'props': 'Align=Top;Size.Height=32'},
        {'classname': 'TLabel', 'component': 'Titulo', 'parent': 'Cabecera', 'props': "Align=Client;Text='Titulo'"},
        {'classname': 'TButton', 'component': 'Cerrar', 'parent': 'Cabecera', 'props': "Align=Right;Text='X'"},
        {'classname': 'TTabControl', 'component': 'Hojas', 'parent': 'Ficha', 'props': 'Align=Client'},
        {'classname': 'TTabItem', 'component': 'HojaUno', 'parent': 'Hojas', 'props': "Text='Uno'"},
        {'classname': 'TTabItem', 'component': 'HojaDos', 'parent': 'Hojas', 'props': "Text='Dos'"},
        {'classname': 'TEdit', 'component': 'Nombre', 'parent': 'HojaUno', 'props': 'Position.X=16;Position.Y=16'},
        {'classname': 'TRectangle', 'component': 'Raya', 'props': 'Align=Bottom;Size.Height=4'},
        {'classname': 'TEdit', 'component': 'Primero', 'props': "TabOrder=0;Text='p'"},
        {'classname': 'TSwitch', 'component': 'Ultimo'}])
    t = lee(F2)[0].decode('utf-8-sig', 'replace')
    dos = t[t.find('object HojaDos'):]
    check('T1 ...con la ultima pestana soltada seleccionada, como en el IDE',
          re.search(r'IsSelected = True', dos[:dos.find('\n    end') if '\n    end' in dos else 900]) is not None, dos[:500])

    # ---------------------------------------------------------------------------------- T2
    V1, V2 = gemelos('Ppi', 'project-vcl', '.dfm')
    for f in (V1, V2):
        b = open(f, 'rb').read()
        n = re.sub(rb'PixelsPerInch = \d+', b'PixelsPerInch = 120', b)
        if b'PixelsPerInch' not in b:
            n = re.sub(rb'(\r\n)(  TextHeight = \d+)', rb'\1  PixelsPerInch = 120\1\2', b, count=1)
        open(f, 'wb').write(n)
    check('fixture: los dos forms a 120 PPI', b'PixelsPerInch = 120' in lee(V1)[0] and b'PixelsPerInch = 120' in lee(V2)[0])
    compara('T2 VCL a 120 PPI', V1, V2, [
        {'classname': 'TPanel', 'component': 'Panel', 'props': 'Left=20;Top=30;Width=400;Height=200'},
        {'classname': 'TBevel', 'component': 'Marco', 'parent': 'Panel', 'props': 'Left=10;Top=10'},
        {'classname': 'TButton', 'component': 'Aceptar', 'parent': 'Panel', 'props': "Caption='Aceptar'"},
        {'classname': 'TLabel', 'component': 'Rotulo', 'parent': 'Panel', 'props': "Left=30;Caption='Rotulo'"},
        {'classname': 'TEdit', 'component': 'Dato'}])
    check('T2 ...y el boton de dentro del panel nuevo, a la escala del form (94 de ancho, no 75)',
          re.search(rb'object Aceptar: TButton(?:(?!object ).)*?Width = 94', lee(V2)[0], re.S) is not None,
          lee(V2)[0].decode('latin-1')[-900:])

    # ---------------------------------------------------------------------------------- T3
    W1, W2 = gemelos('Vecino', 'project-vcl', '.dfm', [
        {'classname': 'TMemo', 'component': 'Cuerpo', 'props': 'Align=alClient'}])
    r = compara('T3 una que mueve a otro de fuera', W1, W2, [
        {'classname': 'TPanel', 'component': 'Arriba', 'props': 'Align=alTop;Height=41'},
        {'classname': 'TButton', 'component': 'Buscar', 'parent': 'Arriba', 'props': "Left=8;Top=8;Caption='Buscar'"}])
    j = mc.como_json(r) or {}
    check('T3 ...la respuesta lo dice UNA vez, de la tanda (othersWritten con Cuerpo)',
          any('Cuerpo' in x for x in j.get('othersWritten') or []) and
          not any('othersWritten' in x for x in j.get('items') or []), r[:700])

    # ---------------------------------------------------------------------------------- T4
    X1, X2 = gemelos('NoVisual', 'project-vcl', '.dfm')
    compara('T4 con una no visual', X1, X2, [
        {'classname': 'TButton', 'component': 'Uno'},
        {'classname': 'TTimer', 'component': 'Reloj'},
        {'classname': 'TEdit', 'component': 'Dos'}], juntas=False)

    # ---------------------------------------------------------------------------------- T5
    Y1, Y2 = gemelos('SinNombre', 'project-fmx', '.fmx')
    r = compara('T5 sin component=', Y1, Y2, [
        {'classname': 'TButton'}, {'classname': 'TButton'}, {'classname': 'TLabel'}])
    check('T5 ...con los nombres del IDE', (mc.como_json(r) or {}).get('inserted') == ['Button1', 'Button2', 'Label1'], r[:300])

    # ---------------------------------------------------------------------------------- T6
    antes = lee(Y2)
    r = insert(Y2, items=[{'classname': 'TButton', 'component': 'Bueno'},
                          {'classname': 'TLabel', 'component': 'Malo', 'props': 'Align=NoExiste'}])
    check('T6 una entrada negada: dice cual, y nada escrito',
          mc.es(r, 'SR_DESIGNER_ITEMS_ENTRADA_FMT') and 'entry 2 of 2' in r and lee(Y2) == antes, r[:400])

    # ---------------------------------------------------------------------------------- T7, T8, T9
    A1, A2 = gemelos('Alineadas', 'project-vcl', '.dfm')
    compara('T7 clases que nacen alineadas', A1, A2, [
        {'classname': 'TToolBar', 'component': 'Barra'},
        {'classname': 'TStatusBar', 'component': 'Estado'},
        {'classname': 'TTreeView', 'component': 'Arbol', 'props': 'Align=alLeft;Width=150'},
        {'classname': 'TSplitter', 'component': 'Separa'},
        {'classname': 'TPageControl', 'component': 'Hojas', 'props': 'Align=alClient'},
        {'classname': 'TButton', 'component': 'Uno', 'props': 'Left=200;Top=60'}], limpia=sin_explicit)
    B1, B2 = gemelos('Barras', 'project-vcl', '.dfm', [
        {'classname': 'TPanel', 'component': 'Arriba', 'props': 'Align=alTop;Height=26'}])
    compara('T8 dos barras nuevas bajo un panel', B1, B2, [
        {'classname': 'TToolBar', 'component': 'Barra1', 'props': 'Height=50'},
        {'classname': 'TToolBar', 'component': 'Barra2', 'props': 'Height=86'}], limpia=sin_explicit)
    P1, P2 = gemelos('Paginas', 'project-vcl', '.dfm')
    compara('T9 dos paginas con algo anclado', P1, P2, [
        {'classname': 'TPageControl', 'component': 'Hojas', 'props': 'Align=alClient'},
        {'classname': 'TTabSheet', 'component': 'Hoja1', 'parent': 'Hojas', 'props': "Caption='Uno'"},
        {'classname': 'TEdit', 'component': 'Dato', 'parent': 'Hoja1',
         'props': 'Left=8;Top=8;Width=200;Anchors=[akLeft, akTop, akRight]'},
        {'classname': 'TTabSheet', 'component': 'Hoja2', 'parent': 'Hojas', 'props': "Caption='Dos'"},
        {'classname': 'TMemo', 'component': 'Notas', 'parent': 'Hoja2',
         'props': 'Left=8;Top=8;Width=200;Height=90;Anchors=[akLeft, akTop, akRight, akBottom]'}])

    # ---------------------------------------------------------------------------------- T10
    for nombre, kind, ext, clase in (('EventosVcl', 'project-vcl', '.dfm', 'TButton'),
                                     ('EventosFmx', 'project-fmx', '.fmx', 'TButton')):
        E1, E2 = gemelos(nombre, kind, ext)
        for f in (E1, E2):
            r = s.call('delphi_edit', {'path': os.path.splitext(f)[0] + '.pas', 'insert': 'metodo', 'inclass': 'TFormMain',
                                       'visibility': 'published', 'code': 'procedure Clic(Sender: TObject);\nbegin\n  Tag := 1;\nend;'})
            check('fixture: el metodo Clic en %s' % nombre, not mc.fallo(r), r[:300])
        MAX_PASADAS += 1  # la del evento: el juicio, y otra vez con el en el texto
        compara('T10 con un evento, %s' % nombre, E1, E2, [
            {'classname': clase, 'component': 'Bot'},
            {'classname': clase, 'component': 'Bot1', 'props': "OnClick=Clic"},
            {'classname': clase, 'component': 'Bot2'},
            {'classname': clase, 'component': 'Bot3', 'props': "OnClick=Clic"},
            {'classname': 'TEdit', 'component': 'Dato'}])
        MAX_PASADAS -= 1
        check('T10 ...con su linea escrita (%s)' % nombre, lee(E2)[0].count(b'OnClick = Clic') == 2)

    # ---------------------------------------------------------------------------------- T11
    U1, _ = gemelos('Ramas', 'project-vcl', '.dfm')
    pas = os.path.splitext(U1)[0] + '.pas'
    t = open(pas, 'rb').read()
    n = re.sub(rb'(interface\s+)uses\s+[^;]*;', rb'\1uses\r\n{$IFDEF RARO}\r\n  Winapi.Windows, System.Classes, Vcl.Controls, '
               rb'Vcl.Forms, Vcl.StdCtrls;\r\n{$ELSE}\r\n  Winapi.Windows, System.Classes, Vcl.Controls, Vcl.Forms;\r\n{$ENDIF}',
               t, count=1)
    open(pas, 'wb').write(n)
    check('fixture: el uses de la interfaz, en ramas', n != t and b'{$ELSE}' in n)
    antes = lee(U1)
    r = insert(U1, classname='Vcl.ComCtrls.TMonthCalendar', component='Mes')
    check('T11 insert suelto de una clase que declaran dos unidades, con el uses en ramas: negado, nada escrito (con el '
          'nombre corto escribia el campo sin su unidad)', mc.fallo(r) and mc.es(r, 'SR_USES_EN_RAMAS_FMT') and lee(U1) == antes,
          r[:400])

    # ---------------------------------------------------------------------------------- T12
    def a_la_vista(form, eje):
        cajas = (mc.como_json(s.call('delphi_designer', {'command': 'layout', 'path': form}, t=300)) or {}).get('boxes') or []
        return [q['name'] for q in sorted(cajas, key=lambda q: q[eje]) if q['name'].startswith('Fila')]

    for marco, kind, ext, lados in (('Fmx', 'project-fmx', '.fmx', (('Top', 'y', 'Size.Height=30'), ('Left', 'x', 'Size.Width=30'),
                                                                    ('TopCenter', 'y', 'Size.Height=30'), ('LeftBottom', 'x', 'Size.Width=30'))),
                                    ('Vcl', 'project-vcl', '.dfm', (('alTop', 'y', 'Height=30'), ('alLeft', 'x', 'Width=30')))):
        for lado, eje, tamano in lados:
            O1, O2 = gemelos('Orden' + marco + lado, kind, ext)
            filas = [{'classname': 'TPanel', 'component': 'Fila%d' % i, 'props': 'Align=%s;%s' % (lado, tamano)}
                     for i in range(1, 6)]
            quiere = ['Fila%d' % i for i in range(1, 6)]
            for it in filas:
                insert(O1, **it)
            r = insert(O2, items=filas)
            check('T12 %s %s: cinco sueltas, en su orden (ROJO contra la 1.37: 1 5 4 3 2)' % (marco, lado),
                  a_la_vista(O1, eje) == quiere, a_la_vista(O1, eje))
            check('T12 %s %s: ...y en tanda' % (marco, lado), not mc.fallo(r) and a_la_vista(O2, eje) == quiere, r[:300])
        if ext == '.fmx':
            # FMX ordena juntos Top, TopLeft, TopCenter y TopRight (FMX.Types, AlignObjects)
            O1, _ = gemelos('Mezcla' + marco, kind, ext)
            for i, lado in enumerate(('Top', 'TopCenter', 'TopLeft', 'Top', 'TopRight'), 1):
                insert(O1, classname='TPanel', component='Fila%d' % i, props='Align=%s;Size.Height=30' % lado)
            check('T12b Fmx: cinco de los que FMX apila juntos arriba, en su orden (ROJO en la r12: su lista eran tres nombres)',
                  a_la_vista(O1, 'y') == ['Fila%d' % i for i in range(1, 6)], a_la_vista(O1, 'y'))
        donde = ('Position.Y=1' if ext == '.fmx' else 'Top=1') + ';Align=' + ('Top' if ext == '.fmx' else 'alTop')
        O1, _ = gemelos('Sitio' + marco, kind, ext, [
            {'classname': 'TPanel', 'component': 'Fila1', 'props': donde.split(';')[1]},
            {'classname': 'TPanel', 'component': 'Fila2', 'props': donde.split(';')[1]}])
        insert(O1, classname='TPanel', component='Fila3', props=donde)
        check('T12 %s: la que da su posicion, donde dice (tras la primera)' % marco,
              a_la_vista(O1, 'y') == ['Fila1', 'Fila3', 'Fila2'], a_la_vista(O1, 'y'))
        s.call('delphi_edit', {'path': os.path.splitext(O1)[0] + '.pas', 'insert': 'metodo', 'inclass': 'TFormMain',
                               'visibility': 'published', 'code': 'procedure Clic(Sender: TObject);\nbegin\n  Tag := 1;\nend;'})
        r = insert(O1, classname='TPanel', component='Fila4', props=donde.split(';')[1] + ';OnClick=Clic')
        check('T12 %s: una suelta con un evento, tambien la ultima' % marco,
              not mc.fallo(r) and a_la_vista(O1, 'y') == ['Fila1', 'Fila3', 'Fila2', 'Fila4'], (a_la_vista(O1, 'y'), r[:200]))

    # T13 VCL, una tanda con un TabOrder pedido: el que se pidio, como en los sueltos (revisor de la 1.38: regresion
    # contra la 1.37, en tanda el tercero se quedaba con el 0)
    V1, V2 = gemelos('Orden', 'project-vcl', '.dfm')
    its = [{'classname': 'TEdit', 'component': 'E1'}, {'classname': 'TEdit', 'component': 'E2'},
           {'classname': 'TEdit', 'component': 'E3', 'props': 'TabOrder=1'}, {'classname': 'TButton', 'component': 'B4'}]
    for it in its:
        insert(V1, **it)
    r = insert(V2, items=its)

    def orden(f):
        t = open(f, encoding='utf-8-sig', errors='replace').read()
        return {n: (re.search(r'object %s: \w+\r?\n(?:(?!  object |  end\b).*\r?\n)*?\s*TabOrder = (\d+)' % n, t) or
                    [None, None])[1] for n in ('E1', 'E2', 'E3', 'B4')}
    check('T13 Vcl: el TabOrder pedido en una tanda es el de los sueltos, y el suyo (ROJO sin el arreglo: a 0)',
          not mc.fallo(r) and orden(V2) == orden(V1) and orden(V2)['E3'] == '1', (orden(V1), orden(V2), r[:200]))

    # T14 VCL, un padre que guarda a sus hijos en una COLECCION: el hijo entra en ella, como al soltarlo en el
    # disenador (revisor de la 1.38; la 1.37, igual: ControlCollection = <>, y el IDE lo quitaba al guardar). Con un
    # boton, con uno grafico y con uno que trae su TabOrder (esos dos no van "soltados" al juez del orden)
    def coleccion(f):
        t = open(f, encoding='utf-8-sig', errors='replace').read()
        m = re.search(r'ControlCollection = <(.*?)>', t, re.S)
        return re.findall(r'Control = (\w+)', m.group(1)) if m else None
    for cls in ('TGridPanel', 'TRelativePanel', 'TStackPanel'):
        C1, C2 = gemelos('Col' + cls, 'project-vcl', '.dfm', [{'classname': cls, 'component': 'G1', 'props': 'Width=300;Height=200'}])
        its = [{'classname': 'TButton', 'component': 'B1', 'parent': 'G1'}, {'classname': 'TLabel', 'component': 'L2', 'parent': 'G1'},
               {'classname': 'TEdit', 'component': 'E3', 'parent': 'G1', 'props': 'TabOrder=0'}]
        r = compara('T14 %s' % cls, C1, C2, its, limpia=sin_explicit)
        # (el orden dentro de la coleccion lo pone cada clase: un TStackPanel, las de ventana antes)
        check('T14 %s: los tres, en la coleccion de su padre, sueltos y en tanda (ROJO sin el arreglo: vacia)' % cls,
              sorted(coleccion(C1) or []) == ['B1', 'E3', 'L2'] and coleccion(C2) == coleccion(C1), (coleccion(C1), coleccion(C2)))
        check('T14 %s: ...y sin la nota de "no se pudo preguntar el orden"' % cls,
              (mc.como_json(r) or {}).get('inserted') == ['B1', 'L2', 'E3'] and not mc.es(r, 'SN_DESIGNER_ULTIMO_SIN_JUEZ_FMT')
              and not mc.es(r, 'SN_DESIGNER_PROPIEDADES_SIN_JUEZ_FMT'), r[:400])
        # ...y el que ya estaba en el form y se mueve dentro (set parent=): tambien es soltarlo
        for n, c in (('B8', 'TButton'), ('L9', 'TLabel')):
            r = insert(C1, classname=c, component=n)
            check('fixture: %s en el form de %s' % (n, cls), not mc.fallo(r), r[:200])
            r = s.call('delphi_designer', {'command': 'set', 'path': C1, 'component': n, 'parent': 'G1'}, t=300)
            check('T14 %s: %s movido dentro con set parent=, tambien en la coleccion' % (cls, n),
                  not mc.fallo(r) and n in (coleccion(C1) or []), (coleccion(C1), r[:300]))
        # ...y el que SALE de el (set parent= al form): su padre viejo deja de nombrarlo en su coleccion. Se quedaba su
        # elemento, el IDE guardaba el control dos veces y lo guardado ya no se leia (rev8 de la 1.38, medido: ROJO
        # contra d2cf0e4f). Con un boton y con uno grafico, que no va "soltado" al juez del orden
        raiz = re.match(r'object (\w+):', open(C1, encoding='utf-8-sig').read()).group(1)
        for n in ('B8', 'L9'):
            r = s.call('delphi_designer', {'command': 'set', 'path': C1, 'component': n, 'parent': raiz}, t=300)
            check('T14 %s: %s sacado con set parent=: su padre viejo ya no lo nombra en su coleccion' % (cls, n),
                  (mc.como_json(r) or {}).get('moved') == n and n not in (coleccion(C1) or []), (coleccion(C1), r[:300]))
        check('T14 %s: ...y los tres que se quedan siguen en ella' % cls, sorted(coleccion(C1) or []) == ['B1', 'E3', 'L2'], coleccion(C1))

    # T14b FMX: en un TGridPanelLayout cada hijo recibe su celda tambien SUELTO: el que no tiene tabulador (un TText,
    # un TRectangle) no entraba en su padre como lo mete el disenador y se quedaba sin ella; en tanda, todos
    G1f, G2f = gemelos('ColFmx', 'project-fmx', '.fmx', [
        {'classname': 'TGridPanelLayout', 'component': 'GL', 'props': 'Size.Width=300;Size.Height=200'}])
    its = [{'classname': 'TText', 'component': 'T1', 'parent': 'GL'}, {'classname': 'TRectangle', 'component': 'R1', 'parent': 'GL'},
           {'classname': 'TButton', 'component': 'B1', 'parent': 'GL'}]
    compara('T14b Fmx TGridPanelLayout', G1f, G2f, its)
    check('T14b Fmx: los tres con su celda, sueltos y en tanda (ROJO sin el arreglo: suelto, solo el boton)',
          coleccion(G1f) == ['T1', 'R1', 'B1'] and coleccion(G2f) == ['T1', 'R1', 'B1'], (coleccion(G1f), coleccion(G2f)))

    # T15 un control que su padre NO admite: el form no cargaria con el (lo dice la VCL, al leerlo o al soltarlo), y
    # no se escribe (revisor de la 1.38; la 1.37, igual: se escribia y contestaba ok)
    K1, _ = gemelos('NoCabe', 'project-vcl', '.dfm', [
        {'classname': 'TCategoryPanelGroup', 'component': 'G1'},
        {'classname': 'TGridPanel', 'component': 'Fija', 'props': 'ExpandStyle=emFixedSize;Top=220'}])
    for n in range(1, 5):
        r = insert(K1, classname='TButton', component='Celda%d' % n, parent='Fija')
        check('fixture: la celda %d de una rejilla fija de 2 x 2' % n, not mc.fallo(r), r[:300])
    antes = lee(K1)
    r = insert(K1, classname='TButton', component='B1', parent='G1')
    check('T15 un TButton en un TCategoryPanelGroup: negado con lo que dice el cargador (DSGN-279), nada escrito',
          mc.fallo(r) and mc.es(r, 'SR_DESIGNER_NO_CARGA_CON_EL_FMT') and 'CategoryPanel' in r and lee(K1) == antes, r[:400])
    r = insert(K1, items=[{'classname': 'TButton', 'component': 'B1', 'parent': 'G1'}, {'classname': 'TButton', 'component': 'B2'}])
    check('T15 ...y en una tanda: negada entera, nada escrito', mc.fallo(r) and lee(K1) == antes, r[:400])
    r = insert(K1, classname='TButton', component='Quinta', parent='Fija')
    # (DSGN-280: con el escrito el form SI carga, y el IDE lo quita al guardar. Decia DSGN-279, "a program would fail
    # when it creates the form", que no es verdad ahi - rev8 de la 1.38, medido)
    check('T15 el quinto en una rejilla FIJA de cuatro celdas: negado con lo que dice la VCL al soltarlo (DSGN-280), nada escrito',
          mc.fallo(r) and mc.es(r, 'SR_DESIGNER_PADRE_NO_LO_QUIERE_FMT') and 'fixed size' in r and lee(K1) == antes, r[:400])
    # ...y por la otra puerta que mete un control en un padre, set parent= (rev8 de la 1.38: ROJO contra d2cf0e4f - se
    # escribia y contestaba ok; en el grupo de categorias el form dejaba de cargar)
    r = insert(K1, classname='TButton', component='Suelto', props='Left=300;Top=10')
    check('fixture: un boton suelto en el form', not mc.fallo(r), r[:300])
    antes = lee(K1)
    for padre, mensaje, que in (('G1', 'SR_DESIGNER_NO_CARGA_CON_EL_FMT', 'un TCategoryPanelGroup (DSGN-279)'),
                                ('Fija', 'SR_DESIGNER_PADRE_NO_LO_QUIERE_FMT', 'la rejilla fija y llena (DSGN-280)')):
        r = s.call('delphi_designer', {'command': 'set', 'path': K1, 'component': 'Suelto', 'parent': padre}, t=300)
        check('T15 set parent= a %s: negado, nada escrito' % que, mc.fallo(r) and mc.es(r, mensaje) and lee(K1) == antes, r[:400])
    # ...y sacar uno de una rejilla cuando el juez del orden no contesta (un TTimer escrito a mano dentro de un panel):
    # negado (DSGN-281). ROJO contra 96523b8a: se movia por el texto y la rejilla lo seguia teniendo en su coleccion -
    # dos padres, y lo que guardaba el IDE ya no se leia (rev11 de la 1.38). El que no esta en ninguna se mueve igual
    for nuevo in ({'classname': 'TPanel', 'component': 'Destino', 'props': 'Left=300;Top=60'}, {'classname': 'TTimer', 'component': 'Reloj'}):
        r = insert(K1, **nuevo)
        check('fixture: %s' % nuevo['component'], not mc.fallo(r), r[:300])
    ls = open(K1, encoding='utf-8-sig', newline='').read().split('\r\n')
    ini = next(i for i, l in enumerate(ls) if l.strip().startswith('object Reloj:'))
    fin = next(i for i in range(ini, len(ls)) if ls[i].strip() == 'end')
    bloque = ls[ini:fin + 1]
    del ls[ini:fin + 1]
    p = next(i for i, l in enumerate(ls) if l.strip().startswith('object Destino:'))
    pfin = next(i for i in range(p, len(ls)) if ls[i] == '  end')
    ls[pfin:pfin] = ['  ' + l for l in bloque]
    open(K1, 'w', encoding='ascii', newline='').write('\r\n'.join(ls))
    antes = lee(K1)
    r = s.call('delphi_designer', {'command': 'set', 'path': K1, 'component': 'Celda1', 'parent': 'Destino'}, t=300)
    check('T15 sacar un boton de una rejilla sin el juez del orden: negado (DSGN-281), nada escrito',
          mc.fallo(r) and mc.es(r, 'SR_DESIGNER_SIGUE_EN_SU_PADRE_FMT') and lee(K1) == antes, r[:500])
    r = s.call('delphi_designer', {'command': 'set', 'path': K1, 'component': 'Suelto', 'parent': 'Destino'}, t=300)
    check('T15 (guarda) ...y uno que no esta en ninguna coleccion se mueve, con su nota (DSGN-145)',
          (mc.como_json(r) or {}).get('moved') == 'Suelto' and mc.es(r, 'SN_DESIGNER_ULTIMO_SIN_JUEZ_FMT'), r[:500])

    # T16 FRAMES alineados arriba sin dar su posicion, entre dos paneles: a la vista, en el orden en que se piden,
    # sueltos y en tanda, en los dos marcos (revisor de la 1.38; la 1.37, igual: en la VCL salian 1 4 3 2 5 y en FMX
    # el ultimo panel por medio). Un frame solo pasa por el juez del orden, y su bloque se escribia en 10,10
    for marco, kind, ext, lado, sitio in (('Vcl', 'vcl', '.dfm', 'alTop', 'Top=1'), ('Fmx', 'fmx', '.fmx', 'Top', 'Position.Y=1')):
        M1, M2 = gemelos('Marcos' + marco, 'project-' + kind, ext)
        for f in (M1, M2):
            r = s.call('delphi_create', {'kind': 'frame-' + kind, 'name': 'UFr',
                                         'project': os.path.join(os.path.dirname(f), 'App.dproj')})
            check('fixture: un frame en el proyecto de %s' % os.path.basename(os.path.dirname(f)), not mc.fallo(r), r[:200])
        filas = [{'classname': 'TPanel' if i in (1, 5) else 'TFrameUFr', 'component': 'Fila%d' % i, 'props': 'Align=' + lado}
                 for i in range(1, 6)]
        quiere = ['Fila%d' % i for i in range(1, 6)]
        for it in filas:
            r = insert(M1, **it)
            check('fixture: %s, suelto en %s' % (it['component'], marco), not mc.fallo(r), r[:200])
        r = insert(M2, items=filas)
        check('T16 %s: un panel, tres frames y otro panel alineados arriba, sueltos, en su orden (ROJO sin el arreglo)' % marco,
              a_la_vista(M1, 'y') == quiere, a_la_vista(M1, 'y'))
        check('T16 %s: ...y en tanda' % marco, not mc.fallo(r) and a_la_vista(M2, 'y') == quiere, (a_la_vista(M2, 'y'), r[:300]))
        r = insert(M1, classname='TFrameUFr', component='Fila6', props='%s;Align=%s' % (sitio, lado))
        check('T16 %s: el frame que da su posicion, donde dice (tras la primera)' % marco,
              not mc.fallo(r) and a_la_vista(M1, 'y') == ['Fila1', 'Fila6'] + quiere[1:], (a_la_vista(M1, 'y'), r[:200]))

    # T17 un componente de una clase que ningun paquete carga, en el form de antes, en los dos marcos
    for marco, kind, ext in (('Vcl', 'vcl', '.dfm'), ('Fmx', 'fmx', '.fmx')):
        R1, R2 = gemelos('Raro' + marco, 'project-' + kind, ext, [{'classname': 'TButton', 'component': 'Viejo'}])
        for f in (R1, R2):
            ls = open(f, encoding='utf-8-sig', newline='').read().split('\r\n')
            fin = max(i for i, l in enumerate(ls) if l == 'end')
            ls[fin:fin] = ['  object Raro1: TClaseSinPaquete', '    Left = 300', '    Top = 200', '  end']
            open(f, 'w', encoding='ascii', newline='').write('\r\n'.join(ls))
        r = compara('T17 %s, con uno de una clase sin paquete' % marco, R1, R2, [
            {'classname': 'TPanel', 'component': 'Caja', 'props': 'Width=300;Height=200'},
            {'classname': 'TLabel', 'component': 'Rotulo', 'parent': 'Caja'},
            {'classname': 'TEdit', 'component': 'Dato', 'parent': 'Caja', 'props': 'TabOrder=0'},
            {'classname': 'TLabel', 'component': 'Suelto1'},
            {'classname': 'TButton', 'component': 'Suelto2'},
            {'classname': 'TEdit', 'component': 'Otro', 'parent': 'Caja'}])
        notas = {i.get('inserted'): i.get('orderNote', '') for i in (mc.como_json(r) or {}).get('items', [])}
        check('T17 %s: ...los del form, con su nota; los de dentro de Caja, sin ella' % marco,
              sorted(n for n, t in notas.items() if t) == ['Caja', 'Suelto1', 'Suelto2'] and
              mc.es(notas['Caja'], 'SN_DESIGNER_ULTIMO_SIN_JUEZ_FMT') and mc.es(notas['Caja'], 'SR_DESIGNER_ORDEN_SIN_CLASE_FMT'),
              notas)

    # T18 lo mismo con otro form en la carpeta (la clase que falta se busca en el) y con un evento
    V1, V2 = gemelos('Vecinos', 'project-vcl', '.dfm', [{'classname': 'TButton', 'component': 'Viejo'}])
    for f in (V1, V2):
        d = os.path.dirname(f)
        r = s.call('delphi_create', {'kind': 'form-vcl', 'name': 'UVecino', 'project': os.path.join(d, 'App.dproj')})
        check('fixture: otro form en la carpeta', not mc.fallo(r), r[:200])
        r = s.call('delphi_edit', {'path': os.path.splitext(f)[0] + '.pas', 'insert': 'metodo', 'inclass': 'TFormMain',
                                   'visibility': 'published', 'code': 'procedure Clic(Sender: TObject);\nbegin\n  Tag := 1;\nend;'})
        check('fixture: el metodo Clic', not mc.fallo(r), r[:300])
        ls = open(f, encoding='utf-8-sig', newline='').read().split('\r\n')
        fin = max(i for i, l in enumerate(ls) if l == 'end')
        ls[fin:fin] = ['  object Raro1: TClaseSinPaquete', '    Left = 300', '    Top = 200', '  end']
        open(f, 'w', encoding='ascii', newline='').write('\r\n'.join(ls))
    MAX_PASADAS += 1  # el juez del orden con los vecinos y sin ellos; el evento, otra; y ni una mas
    compara('T18 con un evento y otro form al lado', V1, V2, [
        {'classname': 'TPanel', 'component': 'Caja', 'props': 'Width=300;Height=200'},
        {'classname': 'TButton', 'component': 'Bot1', 'parent': 'Caja', 'props': 'OnClick=Clic'},
        {'classname': 'TButton', 'component': 'Bot2', 'parent': 'Caja', 'props': 'Left=90;OnClick=Clic'}])
    MAX_PASADAS -= 1
finally:
    s.cierra()
mc.fin('insert juntas 1.38')
