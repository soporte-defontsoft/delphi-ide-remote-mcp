"""1.35 (C1 del campo): delphi_designer set prop=ClassName, un componente con otra clase DE SU LINEA.

Pedido del campo (16-dic-2026): 162 a 263 etiquetas por form de TLabel a una hija suya; hasta hoy delete + insert +
sets, con el riesgo de perder su orden, su TabOrder o sus propiedades. Ahora: su linea del form con la clase nueva,
su campo publicado con su tipo nuevo y la unidad de la clase en el uses (como insert), y su bloque como lo escribe
el IDE para la clase nueva. Solo a lo largo de su LINEA de clases: una que desciende de la suya o una antepasada
(David, 17-dic-2026: "mas seguro, mas claro y menos conflictivo"); para otra clase, insertar la nueva, pasarle los
hijos con set parent= y borrar la vieja, que es lo que dice la negativa (DSGN-268). Al subir, el juez de lo que se
perderia es el lector del IDE (DSGN-256).

  La linea la dice el fuente: TSearchBox = class(TEdit) (Vcl.WinXCtrls), pero TBitBtn = class(TCustomButton) y no
  de TButton (Vcl.Buttons): hermanas, otra linea. Medido el 17-dic-2026 con este build.

  K1 una que desciende (TEdit -> TSearchBox): la linea, el campo y Vcl.WinXCtrls en el uses; check-binding y lint
     limpios; DSGN-257 (ROJO contra la 1.34: ClassName no es una propiedad)
  K2 una de OTRA linea (TButton -> TBitBtn, hermanas bajo TCustomButton): DSGN-268 con su camino, nada escrito
     (ROJO contra 9f869f66: se escribia)
  K2b una antepasada que perderia (un TSearchBox con SearchIndicator -> TEdit): DSGN-256 nombrando
     Entrada.SearchIndicator, nada escrito
  K3 del otro tipo (TEdit -> TTimer): DSGN-260, nada escrito
  K4 la que ya es: DSGN-259, nada escrito; una clase que la tabla no tiene: su negativa, nada escrito
  K5 la raiz: DSGN-085; ClassName en props: DSGN-261
  K6 tanda solo de ClassName: DSGN-266, las dos cambiadas en UNA carga (las pasadas del ayudante, contadas en su log:
     no mas que las de UN cambio suelto, el de K1); tanda mezclada: DSGN-265, nada escrito
  K7 un campo que comparte su declaracion ('A, B: TSearchBox;'), a su antepasada: sale a una suya, el form casa
  K8 (guarda, regla 7) set de una propiedad y el renombrado, como antes
  K9 OTRAS lineas, cada una DSGN-268 y nada escrito: una pagina (TTabSheet) -> TPanel, un TPageControl con su pagina
     -> TPanel, un TPanel con un hijo -> TLabel y -> TPageControl, un TGroupBox con un boton -> TRadioGroup
     (hermanas), un TPopupMenu al que apunta Boton.PopupMenu -> TMainMenu (hermanas bajo TMenu) (ROJO contra
     9f869f66: o se escribian o se negaban por otra regla)
  K10 una tanda con una de otra linea: DSGN-268 nombrandola y nada escrito, tampoco la de su linea
  K12 FMX, la misma linea con un hijo: un TRectangle con un TLabel -> TCalloutRectangle (desciende) se hace y el hijo
     sigue dentro (no hay que moverlo); un TPanel -> TCalloutPanel, tambien; de vuelta a TRectangle, DSGN-256
     nombrando Caja.CalloutWidth (lo que el escritor del IDE guarda de un TCalloutRectangle, medido)
  K13 FMX, otra linea: TRectangle -> TPanel (primas bajo TControl): DSGN-268 (ROJO contra 9f869f66: se hacia)
  K14 un TCustomFrame a su hija TFrame: se hace, como insert pone un TFrame (B2 de la pasada del paisaje; ROJO
      contra 78a0b9d2: DSGN-260)
  K15 insert en un form sin proyecto que hereda de una base de la misma unidad: el nombre de la base no se
      propone (B4; ROJO contra 78a0b9d2)
  K16 (D8) un TFDCustomQuery con su .pas sin las unidades de sus editores -> TFDQuery (su hija): las que piden los
      editores de seleccion de la clase nueva entran en el uses, como las pone el IDE al guardar el form (David lo vio
      en el IDE el 17-dic); insert ya las ponia (ROJO contra 3a30e53c: solo la unidad de la clase)
  K11 lint juzga el TIPO de una referencia: un PopupMenu escrito a mano apuntando a un TMainMenu sale en sus avisos
     (ROJO: CLEAN); el PopupMenu que apunta a un TPopupMenu, limpio (guarda, en el fixture de K9)
"""
import atexit
import glob
import os
import re
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('set_clase_135')
JAIL = os.path.join(BASE, 'jail')
VCL = os.path.join(JAIL, 'vcl')
os.makedirs(VCL)
atexit.register(mc.borra, BASE)  # tambien si algo lanza a mitad (revisor de la 1.35)
SRV = os.path.join(BASE, 'srv')
EXE = mc.copia_exe(SRV, con_render=True)
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='set-clase-135', t=300)


def d(**kw):
    return s.call('delphi_designer', kw, t=300)


def ambos(f):
    return open(f, 'rb').read() + b'\0' + open(f[:-4] + '.pas', 'rb').read()


def limpio(f):
    cb = mc.como_json(d(command='check-binding', path=f)) or {}
    vacio = cb.get('clean') is True and all(not cb.get(k) for k in ('componentsWithoutField', 'eventsWithoutMethod', 'fieldsWithoutComponent',
                                         'duplicateNames'))
    lint = d(command='lint', path=f)
    return vacio and mc.es(lint, 'SN_DESIGNER_LINT_OK_FMT'), (str(cb)[:300], lint[:200])


def otra_linea(r):
    """DSGN-268, con el camino que dice (insertar, set parent= de los hijos, borrar)."""
    return mc.fallo(r) and mc.abre(r, 'SR_DESIGNER_CLASE_OTRA_LINEA_FMT') and 'set parent=' in r


try:
    for _fw, _r in mc.espera_tablas(lambda tool, args, t=120: s.call(tool, args, t=t)):
        check('fixture: tabla del disenador %s lista' % _fw, mc.tabla_lista(_r), _r[:200])
    s.call('delphi_create', {'kind': 'project-vcl', 'name': 'Cl', 'dir': VCL})
    F = (glob.glob(os.path.join(VCL, '*.dfm')) or [''])[0]
    P = F[:-4] + '.pas'
    r = d(command='insert', path=F, items=[
        {'classname': 'TButton', 'component': 'Boton'},
        {'classname': 'TEdit', 'component': 'Entrada', 'props': "Left=120;Text='hola'"},
        {'classname': 'TEdit', 'component': 'Otro', 'props': 'Left=240'},
        {'classname': 'TEdit', 'component': 'Tercero', 'props': 'Top=60'},
        {'classname': 'TPanel', 'component': 'Caja', 'props': 'Left=40;Top=120;Width=200;Height=100'},
        {'classname': 'TEdit', 'component': 'Dentro', 'parent': 'Caja', 'props': 'Left=10;Top=20'}])
    check('fixture: un boton, edits (uno con texto) y un panel con un edit dentro',
          not mc.fallo(r) and 'object Dentro: TEdit' in mc.lee(F), r[:300])

    # K1
    p0 = mc.pasadas_del_ayudante(SRV)
    r = d(command='set', path=F, component='Entrada', prop='ClassName', value='TSearchBox')
    pk1 = mc.pasadas_del_ayudante(SRV) - p0
    j = mc.como_json(r) or {}
    ok_l, info = limpio(F)
    check('K1 una que desciende (TEdit -> TSearchBox): la linea, el campo y Vcl.WinXCtrls en el uses, check-binding y '
          'lint limpios, DSGN-257 (ROJO contra la 1.34)',
          not mc.fallo(r) and 'object Entrada: TSearchBox' in mc.lee(F) and 'Entrada: TSearchBox;' in mc.lee(P)
          and "Text = 'hola'" in mc.lee(F) and 'Vcl.WinXCtrls' in mc.lee(P) and j.get('fieldAt')
          and mc.es(r, 'SN_DESIGNER_CLASE_CAMBIADA_FMT') and ok_l,
          (r[:500], info))

    # K2
    antes = ambos(F)
    r = d(command='set', path=F, component='Boton', prop='ClassName', value='TBitBtn')
    check('K2 una de otra linea (TButton -> TBitBtn, hermanas bajo TCustomButton): DSGN-268 con su camino y nada '
          'escrito (ROJO contra 9f869f66: se escribia)', otra_linea(r) and ambos(F) == antes, r[:500])

    # K2b
    r0 = d(command='set', path=F, component='Entrada', prop='SearchIndicator', value='sbiAudio')
    antes = ambos(F)
    r = d(command='set', path=F, component='Entrada', prop='ClassName', value='TEdit')
    check('K2b una antepasada que perderia (un TSearchBox con SearchIndicator -> TEdit): DSGN-256 nombrando '
          'Entrada.SearchIndicator y nada escrito', not mc.fallo(r0) and mc.fallo(r)
          and mc.abre(r, 'SR_DESIGNER_CLASE_PIERDE_FMT') and 'Entrada.SearchIndicator' in r and ambos(F) == antes,
          (r0[:300], r[:500]))

    # K3
    r = d(command='set', path=F, component='Otro', prop='ClassName', value='TTimer')
    check('K3 del otro tipo (un control a un no visual): DSGN-260 y nada escrito',
          mc.fallo(r) and mc.abre(r, 'SR_DESIGNER_CLASE_OTRO_TIPO_FMT') and ambos(F) == antes, r[:400])

    # K4
    r1 = d(command='set', path=F, component='Otro', prop='ClassName', value='TEdit')
    r2 = d(command='set', path=F, component='Otro', prop='ClassName', value='TNoExisteEstaClase')
    check('K4 la que ya es (DSGN-259) y una que la tabla no tiene (su negativa): nada escrito',
          mc.es(r1, 'SN_DESIGNER_YA_ES_DE_CLASE_FMT') and mc.fallo(r2) and ambos(F) == antes, (r1[:300], r2[:300]))

    # K5
    # la raiz, por la primera linea de su form ('object FormMain: TFormMain')
    raiz = mc.lee(F).splitlines()[0].split()[1].rstrip(':')
    r1 = d(command='set', path=F, component=raiz, prop='ClassName', value='TForm')
    r2 = d(command='set', path=F, component='Otro', props='Text=X;ClassName=TSearchBox')
    check('K5 la raiz (DSGN-085) y ClassName dentro de props (DSGN-261): nada escrito',
          mc.abre(r1, 'SR_DESIGNER_RAIZ_FMT') and mc.abre(r2, 'SR_DESIGNER_PROPS_CLASE_FMT') and ambos(F) == antes,
          (r1[:300], r2[:300]))

    # K6
    p0 = mc.pasadas_del_ayudante(SRV)
    r = d(command='set', path=F, items=[{'component': 'Otro', 'prop': 'ClassName', 'value': 'TSearchBox'},
                                        {'component': 'Tercero', 'prop': 'ClassName', 'value': 'TSearchBox'}])
    pk6 = mc.pasadas_del_ayudante(SRV) - p0
    j = mc.como_json(r) or {}
    antes6 = ambos(F)
    r2 = d(command='set', path=F, items=[{'component': 'Entrada', 'prop': 'ClassName', 'value': 'TEdit'},
                                         {'component': 'Entrada', 'prop': 'Hint', 'value': "'h'"}])
    check('K6 tanda solo de ClassName: las dos en UNA carga (DSGN-266; sus pasadas del ayudante, no mas que las de '
          'un cambio suelto); mezclada con otra propiedad: DSGN-265 y nada escrito',
          not mc.fallo(r) and mc.es(r, 'SN_DESIGNER_CLASES_TANDA_FMT') and j.get('set') == ['Otro', 'Tercero']
          and 'object Otro: TSearchBox' in mc.lee(F) and 'object Tercero: TSearchBox' in mc.lee(F)
          and 1 <= pk6 <= pk1 and mc.abre(r2, 'SR_DESIGNER_SET_ITEMS_CLASES') and ambos(F) == antes6, (r[:500], pk6, pk1, r2[:300]))

    # K7
    pas = mc.lee(P)
    lineas = [l for l in pas.splitlines() if l.strip() in ('Otro: TSearchBox;', 'Tercero: TSearchBox;')]
    r = s.call('delphi_edit', {'path': P, 'edits': [
        {'old': lineas[0].strip(),
         'new': lineas[0][:len(lineas[0]) - len(lineas[0].lstrip())] + 'Otro, Tercero: TSearchBox;'},
        {'old': lineas[1].strip(), 'delete': True}]}) if len(lineas) == 2 else 'sin las dos lineas'
    # sin la declaracion compartida, K7 pasaria por el camino de una propia y la rama de CambiaElCampo con dos
    # nombres quedaria sin recorrer sin que nadie lo viera (revisor de la 1.35)
    check('fixture K7: Otro y Tercero comparten su declaracion', not mc.fallo(r)
          and 'Otro, Tercero: TSearchBox;' in mc.lee(P), r[:300])
    r = d(command='set', path=F, component='Tercero', prop='ClassName', value='TEdit')
    ok_l, info = limpio(F)
    check('K7 un campo que comparte su declaracion, a su antepasada: sale a una suya (Tercero: TEdit;), el otro se '
          'queda, y el form casa con su unidad',
          not mc.fallo(r) and 'Otro: TSearchBox;' in mc.lee(P) and 'Tercero: TEdit;' in mc.lee(P)
          and 'Otro, Tercero' not in mc.lee(P) and ok_l,
          (r[:400], info))

    # K8 (guarda, regla 7)
    r1 = d(command='set', path=F, component='Otro', prop='Text', value="'Vale'")
    r2 = d(command='set', path=F, component='Otro', prop='Name', value='Aceptar')
    check('K8 (guarda) set de una propiedad y el renombrado, como antes',
          not mc.fallo(r1) and "Text = 'Vale'" in mc.lee(F) and not mc.fallo(r2)
          and 'object Aceptar: TSearchBox' in mc.lee(F) and 'Aceptar: TSearchBox' in mc.lee(P), (r1[:300], r2[:300]))

    # K9
    r = d(command='insert', path=F, items=[
        {'classname': 'TPageControl', 'component': 'Pags', 'props': 'Left=300;Top=120'},
        {'classname': 'TTabSheet', 'component': 'Hoja', 'parent': 'Pags'},
        {'classname': 'TGroupBox', 'component': 'Grupo', 'props': 'Left=8;Top=380;Width=150;Height=80'},
        {'classname': 'TButton', 'component': 'EnGrupo', 'parent': 'Grupo', 'props': 'Left=10;Top=20'},
        {'classname': 'TPopupMenu', 'component': 'Menu'}])
    r2 = d(command='set', path=F, component='Boton', prop='PopupMenu', value='Menu')
    lint_bueno = d(command='lint', path=F)
    check('fixture K9: un TPageControl con su pagina, un TGroupBox con un boton y un TPopupMenu al que apunta el '
          'PopupMenu del boton; lint no dice nada de la referencia (guarda de K11)',
          not mc.fallo(r) and not mc.fallo(r2) and 'object Hoja: TTabSheet' in mc.lee(F)
          and 'object EnGrupo: TButton' in mc.lee(F) and 'PopupMenu = Menu' in mc.lee(F)
          and not re.search(mc.patron_de_formato('SF_DSGN_REFERENCIA_TIPO_FMT'), lint_bueno),
          (r[:300], r2[:300], lint_bueno[:300]))
    for que, comp, nueva in (('una pagina (TTabSheet) -> TPanel', 'Hoja', 'TPanel'),
                             ('un TPageControl con su pagina -> TPanel', 'Pags', 'TPanel'),
                             ('un TPanel con un hijo -> TLabel', 'Caja', 'TLabel'),
                             ('un TPanel con un hijo -> TPageControl', 'Caja', 'TPageControl'),
                             ('un TGroupBox con un boton -> TRadioGroup (hermanas)', 'Grupo', 'TRadioGroup'),
                             ('un TPopupMenu al que apunta Boton.PopupMenu -> TMainMenu (hermanas bajo TMenu)',
                              'Menu', 'TMainMenu')):
        antes = ambos(F)
        r = d(command='set', path=F, component=comp, prop='ClassName', value=nueva)
        check('K9 otra linea, %s: DSGN-268 y nada escrito (ROJO contra 9f869f66)' % que,
              otra_linea(r) and ambos(F) == antes, r[:400])

    # K10
    antes = ambos(F)
    r = d(command='set', path=F, items=[{'component': 'Tercero', 'prop': 'ClassName', 'value': 'TSearchBox'},
                                        {'component': 'Boton', 'prop': 'ClassName', 'value': 'TBitBtn'}])
    check('K10 una tanda con una de otra linea: DSGN-268 nombrandola y nada escrito, tampoco la de su linea',
          otra_linea(r) and 'Boton is a TButton' in r and ambos(F) == antes, r[:400])

    # K14 (B2 del revisor del paisaje de la 1.35): "que clase puede ser un componente de un form" estaba dos
    # veces y no decian lo mismo: insert pone un TFrame de la tabla (el lector del IDE lo carga: medido con
    # lint y preview en la 1.34.0) y el cambio de clase lo negaba con DSGN-260 ("no es de un form"). Una regla
    # (insert ya no pone un TCustomFrame: el form no carga con el - "Resource TCustomFrame not found", DSGN-279, de
    # la 1.38 -. El que ya esta en un form, escrito a mano, si se cambia a su hija)
    antes = ambos(F)
    r0 = d(command='insert', path=F, items=[{'classname': 'TCustomFrame', 'component': 'Marco',
                                             'props': 'Left=400;Top=300'}])
    check('K14 insert de un TCustomFrame: negado, que el form no carga con el (DSGN-279), y nada escrito',
          mc.es(r0, 'SR_DESIGNER_NO_CARGA_CON_EL_FMT') and 'TCustomFrame' in r0 and ambos(F) == antes, r0[:400])
    r0 = d(command='insert', path=F, items=[{'classname': 'TFrame', 'component': 'Marco',
                                             'props': 'Left=400;Top=300'}])
    for fichero, de, a in ((F, b'object Marco: TFrame', b'object Marco: TCustomFrame'),
                           (os.path.splitext(F)[0] + '.pas', b'Marco: TFrame;', b'Marco: TCustomFrame;')):
        t = open(fichero, 'rb').read()
        check('fixture: el TFrame de %s, a mano a TCustomFrame' % os.path.basename(fichero), t.count(de) == 1, t[:200])
        mc.escribe_bytes(fichero, t.replace(de, a))
    r = d(command='set', path=F, component='Marco', prop='ClassName', value='TFrame')
    check('K14 un TCustomFrame a su hija TFrame (la que insert pone): se hace, como insert (ROJA contra 78a0b9d2: '
          'DSGN-260)', not mc.fallo(r0) and not mc.fallo(r) and 'object Marco: TFrame' in mc.lee(F), (r0[:300], r[:400]))

    # K15 (B4 del revisor del paisaje de la 1.35): los nombres heredados de un form sin proyecto (sin motor)
    # no seguian una base declarada ANTES en la misma unidad - el juez de la raiz si -: insert proponia el
    # Button1 de la base
    B4 = os.path.join(JAIL, 'b4')
    os.makedirs(B4)
    with open(os.path.join(B4, 'UB4.pas'), 'wb') as h:
        h.write(b'unit UB4;\r\n\r\ninterface\r\n\r\nuses\r\n  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls;\r\n\r\n'
                b'type\r\n  TBase = class(TForm)\r\n    Button1: TButton;\r\n  end;\r\n\r\n  TForm2 = class(TBase)\r\n'
                b'  end;\r\n\r\nvar\r\n  Form2: TForm2;\r\n\r\nimplementation\r\n\r\n{$R *.dfm}\r\n\r\nend.\r\n')
    with open(os.path.join(B4, 'UB4.dfm'), 'wb') as h:
        h.write(b"object Form2: TForm2\r\n  Left = 0\r\n  Top = 0\r\n  Caption = 'Form2'\r\n  ClientHeight = 200\r\n"
                b"  ClientWidth = 300\r\n  TextHeight = 15\r\nend\r\n")
    r = d(command='insert', path=os.path.join(B4, 'UB4.dfm'), classname='TButton')
    check('K15 insert en un form sin proyecto cuya clase hereda de una base de la MISMA unidad con un Button1: '
          'propone Button2 (ROJA contra 78a0b9d2: Button1, el de la base)',
          (mc.como_json(r) or {}).get('inserted') == 'Button2', r[:400])

    # K12, K13 (FMX)
    FMX = os.path.join(JAIL, 'fmx')
    os.makedirs(FMX)
    s.call('delphi_create', {'kind': 'project-fmx', 'name': 'Cf', 'dir': FMX})
    G = (glob.glob(os.path.join(FMX, '*.fmx')) or [''])[0]
    r = d(command='insert', path=G, items=[
        {'classname': 'TRectangle', 'component': 'Caja', 'props': 'Position.X=40;Position.Y=60'},
        {'classname': 'TLabel', 'component': 'Dentro', 'parent': 'Caja'},
        {'classname': 'TPanel', 'component': 'Panel1', 'props': 'Position.X=300;Position.Y=60'},
        {'classname': 'TRectangle', 'component': 'Rect2', 'props': 'Position.X=40;Position.Y=300'},
        {'classname': 'TLabel', 'component': 'Dentro2', 'parent': 'Rect2'}])
    check('fixture K12/K13: dos TRectangle, cada uno con un TLabel dentro, y un TPanel', not mc.fallo(r)
          and 'object Dentro: TLabel' in mc.lee(G) and 'object Dentro2: TLabel' in mc.lee(G), r[:300])
    r = d(command='set', path=G, component='Caja', prop='ClassName', value='TCalloutRectangle')
    t = mc.lee(G)
    check('K12 FMX, la misma linea con un hijo: TRectangle -> TCalloutRectangle se hace, el TLabel sigue dentro y el '
          'campo cambia', not mc.fallo(r) and 'object Caja: TCalloutRectangle' in t
          and re.search(r'object Caja: TCalloutRectangle.*?object Dentro: TLabel', t, re.S) is not None
          and 'Caja: TCalloutRectangle;' in mc.lee(G[:-4] + '.pas'), r[:400])
    r = d(command='set', path=G, component='Panel1', prop='ClassName', value='TCalloutPanel')
    check('K12 ...y un TPanel -> TCalloutPanel, tambien', not mc.fallo(r)
          and 'object Panel1: TCalloutPanel' in mc.lee(G), r[:300])
    antes = ambos(G)
    r = d(command='set', path=G, component='Caja', prop='ClassName', value='TRectangle')
    check('K12 ...de vuelta a su antepasada (TRectangle): DSGN-256 nombrando Caja.CalloutWidth (lo que el escritor '
          'del IDE guarda de un TCalloutRectangle) y nada escrito', mc.fallo(r)
          and mc.abre(r, 'SR_DESIGNER_CLASE_PIERDE_FMT') and 'Caja.CalloutWidth' in r and ambos(G) == antes, r[:400])
    antes = ambos(G)
    r = d(command='set', path=G, component='Rect2', prop='ClassName', value='TPanel')
    check('K13 FMX, otra linea: TRectangle -> TPanel (primas bajo TControl): DSGN-268 y nada escrito (ROJO contra '
          '9f869f66: se hacia)', otra_linea(r) and ambos(G) == antes, r[:400])

    # K16 (D8): las unidades que piden los EDITORES de la clase nueva, como las pone el IDE al guardar
    s.call('delphi_create', {'kind': 'form-vcl', 'name': 'UDatos', 'project': os.path.join(VCL, 'Cl.dpr'),
                             'autocreate': 'no'})
    H = os.path.join(VCL, 'UDatos.dfm')
    HP = H[:-4] + '.pas'
    r0 = d(command='insert', path=H, classname='TFDCustomQuery', component='Consulta')
    # el .pas como uno escrito a mano (o por otra herramienta): de FireDAC, solo la unidad de la clase
    b = open(HP, 'rb').read()
    open(HP, 'wb').write(re.sub(rb',\s*FireDAC\.(?!Comp\.Client\b)[\w.]+', b'', b))
    pas = mc.lee(HP)
    check('fixture K16: un TFDCustomQuery con su .pas sin las unidades de sus editores (solo FireDAC.Comp.Client)',
          not mc.fallo(r0) and 'FireDAC.Comp.Client' in pas and 'FireDAC.DApt' not in pas
          and 'FireDAC.Stan.Async' not in pas, (r0[:300], pas[:600]))
    r = d(command='set', path=H, component='Consulta', prop='ClassName', value='TFDQuery')
    j = mc.como_json(r) or {}
    pas = mc.lee(HP)
    ok_l, info = limpio(H)
    check('K16 a su hija TFDQuery: con la clase, las unidades que piden los editores de seleccion de TFDQuery '
          '(FireDAC.DApt, FireDAC.Stan.Async...: las que el IDE pone al guardar el form) en el uses y en usesAdded; '
          'check-binding y lint limpios (ROJO contra 3a30e53c: solo la clase, que ya estaba)',
          not mc.fallo(r) and 'object Consulta: TFDQuery' in mc.lee(H) and 'FireDAC.DApt' in pas
          and 'FireDAC.Stan.Async' in pas and 'FireDAC.DApt' in (j.get('usesAdded') or '') and ok_l,
          (r[:700], info))

    # K11 (al final: deja el form con una referencia mala, escrita a mano)
    r0 = d(command='insert', path=F, items=[{'classname': 'TMainMenu', 'component': 'Principal'}])
    r = s.call('delphi_edit', {'path': F, 'old': 'object Aceptar: TSearchBox',
                               'new': 'object Aceptar: TSearchBox\n    PopupMenu = Principal'})
    lint = d(command='lint', path=F)
    check('K11 lint juzga el tipo de una referencia: PopupMenu = Principal con Principal un TMainMenu sale en sus avisos '
          '(ROJO: CLEAN)', not mc.fallo(r0) and not mc.fallo(r) and 'PopupMenu = Principal' in mc.lee(F)
          and re.search(mc.patron_de_formato('SF_DSGN_REFERENCIA_TIPO_FMT'), lint) and 'TMainMenu' in lint,
          (r[:300], lint[:600]))
finally:
    s.cierra()

mc.fin('1.35: set prop=ClassName, un componente con otra clase de su linea')
