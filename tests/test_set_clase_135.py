"""1.35 (C1 del campo): delphi_designer set prop=ClassName, un componente con otra clase.

Pedido del campo (16-dic-2026): 162 a 263 etiquetas por form de TLabel a una hija suya; hasta hoy delete + insert +
sets, con el riesgo de perder su orden, su TabOrder o sus propiedades. Ahora: su linea del form con la clase nueva,
su campo publicado con su tipo nuevo y la unidad de la clase en el uses (como insert), y su bloque como lo escribe
el IDE para la clase nueva. El juez de lo que se perderia es el lector del IDE: lo que salta con la clase nueva y no
saltaba con la vieja; entonces nada escrito y la lista. En tanda (items solo de ClassName), UNA carga del form.

  K1 una que desciende (TButton -> TBitBtn): la linea, el campo y Vcl.Buttons en el uses; check-binding y lint
     limpios; DSGN-257 (ROJO contra la 1.34: ClassName no es una propiedad)
  K2 una que no desciende y perderia (TEdit con Text -> TMemo): DSGN-256 nombrando Text, nada escrito (byte a byte)
  K3 del otro tipo (TButton -> TTimer): DSGN-260, nada escrito
  K4 la que ya es: DSGN-259, nada escrito; una clase que la tabla no tiene: su negativa, nada escrito
  K5 la raiz: DSGN-085; ClassName en props: DSGN-261
  K6 tanda solo de ClassName: DSGN-266, las dos cambiadas en UNA carga (las pasadas del ayudante, contadas en su log:
     no mas que las de UN cambio suelto, el de K1); tanda mezclada: DSGN-265, nada escrito
  K7 un campo que comparte su declaracion ('A, B: TButton;'): sale a una suya, el form compila (check-binding)
  K8 (guarda, regla 7) set de una propiedad y el renombrado, como antes
  K9 una pagina (TTabSheet) dentro de su TPageControl hecha TPanel: DSGN-080 (el control de paginas solo guarda
     paginas), nada escrito (ROJO contra el build anterior: se escribia y el escritor del IDE ya no la escribia)
  K10 un TPopupMenu al que apunta el PopupMenu de un boton, hecho TMainMenu: DSGN-107 nombrando Boton.PopupMenu,
     nada escrito (ROJO: se escribia y lint decia CLEAN); sin la referencia (nil), el mismo cambio se hace
  K12 (4D1 de la ronda 4) un TPageControl hecho TPanel con su TTabSheet dentro, suelto y en tanda: DSGN-168 (la
     pagina no tendria control de paginas; set parent= lo niega igual), nada escrito (ROJO contra el build anterior:
     se escribia)
  K13 un TPanel con un boton hecho TPageControl: DSGN-080 (un control de paginas solo guarda sus paginas: el IDE
     perderia el boton al guardar), nada escrito (ROJO: se escribia)
  K14 (guarda, D1 de la revision 3) en UNA tanda, Marco TPanel -> TPageControl y su hijo -> TTabSheet: el padre se
     juzga con su clase NUEVA, y la tanda se HACE (las dos clases nuevas escritas)
  K15 (guarda, ronda 5) un TGroupBox con un boton hecho TRadioGroup: se escribe con el boton dentro, como antes (el
     IDE lo guarda asi); el juicio hacia abajo es solo de paginas (ROJO contra a50256e5: DSGN-080)
  K11 lint juzga el TIPO de una referencia, por el mismo juez que set: el PopupMenu escrito a mano apuntando al
     TMainMenu sale en sus avisos (ROJO: CLEAN); el PopupMenu que apunta a un TPopupMenu, limpio (guarda)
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
    vacio = all(not cb.get(k) for k in ('componentsWithoutField', 'eventsWithoutMethod', 'fieldsWithoutComponent',
                                         'duplicateNames'))
    lint = d(command='lint', path=f)
    return vacio and mc.es(lint, 'SN_DESIGNER_LINT_OK_FMT'), (str(cb)[:300], lint[:200])


try:
    for _fw, _r in mc.espera_tablas(lambda tool, args, t=120: s.call(tool, args, t=t)):
        check('fixture: tabla del disenador %s lista' % _fw, mc.tabla_lista(_r), _r[:200])
    s.call('delphi_create', {'kind': 'project-vcl', 'name': 'Cl', 'dir': VCL})
    F = (glob.glob(os.path.join(VCL, '*.dfm')) or [''])[0]
    P = F[:-4] + '.pas'
    r = d(command='insert', path=F, items=[
        {'classname': 'TButton', 'component': 'Boton'},
        {'classname': 'TEdit', 'component': 'Entrada', 'props': "Left=120;Text='hola'"},
        {'classname': 'TButton', 'component': 'Otro', 'props': 'Left=240'},
        {'classname': 'TButton', 'component': 'Tercero', 'props': 'Top=60'},
        {'classname': 'TPanel', 'component': 'Caja', 'props': 'Left=40;Top=120;Width=200;Height=100'},
        {'classname': 'TEdit', 'component': 'Dentro', 'parent': 'Caja', 'props': 'Left=10;Top=20'}])
    check('fixture: botones, un edit con texto y un panel con un edit dentro',
          not mc.fallo(r) and 'object Dentro: TEdit' in mc.lee(F), r[:300])

    # K1
    p0 = mc.pasadas_del_ayudante(SRV)
    r = d(command='set', path=F, component='Boton', prop='ClassName', value='TBitBtn')
    pk1 = mc.pasadas_del_ayudante(SRV) - p0
    j = mc.como_json(r) or {}
    ok_l, info = limpio(F)
    check('K1 una que desciende (TButton -> TBitBtn): la linea, el campo y Vcl.Buttons en el uses, check-binding y lint '
          'limpios, DSGN-257 (ROJO contra la 1.34)',
          not mc.fallo(r) and 'object Boton: TBitBtn' in mc.lee(F) and 'Boton: TBitBtn;' in mc.lee(P)
          and 'Vcl.Buttons' in mc.lee(P) and j.get('fieldAt') and mc.es(r, 'SN_DESIGNER_CLASE_CAMBIADA_FMT') and ok_l,
          (r[:500], info))

    # K2
    antes = ambos(F)
    r = d(command='set', path=F, component='Entrada', prop='ClassName', value='TMemo')
    check('K2 una que no desciende y perderia (TEdit con Text -> TMemo): DSGN-256 nombrando Text y nada escrito',
          mc.fallo(r) and mc.abre(r, 'SR_DESIGNER_CLASE_PIERDE_FMT') and 'Entrada.Text' in r and ambos(F) == antes,
          r[:500])

    # K3
    r = d(command='set', path=F, component='Otro', prop='ClassName', value='TTimer')
    check('K3 del otro tipo (un control a un no visual): DSGN-260 y nada escrito',
          mc.fallo(r) and mc.abre(r, 'SR_DESIGNER_CLASE_OTRO_TIPO_FMT') and ambos(F) == antes, r[:400])

    # K4
    r1 = d(command='set', path=F, component='Otro', prop='ClassName', value='TButton')
    r2 = d(command='set', path=F, component='Otro', prop='ClassName', value='TNoExisteEstaClase')
    check('K4 la que ya es (DSGN-259) y una que la tabla no tiene (su negativa): nada escrito',
          mc.es(r1, 'SN_DESIGNER_YA_ES_DE_CLASE_FMT') and mc.fallo(r2) and ambos(F) == antes, (r1[:300], r2[:300]))

    # K5
    # la raiz, por la primera linea de su form ('object FormMain: TFormMain')
    raiz = mc.lee(F).splitlines()[0].split()[1].rstrip(':')
    r1 = d(command='set', path=F, component=raiz, prop='ClassName', value='TForm')
    r2 = d(command='set', path=F, component='Otro', props='Caption=X;ClassName=TBitBtn')
    check('K5 la raiz (DSGN-085) y ClassName dentro de props (DSGN-261): nada escrito',
          mc.abre(r1, 'SR_DESIGNER_RAIZ_FMT') and mc.abre(r2, 'SR_DESIGNER_PROPS_CLASE_FMT') and ambos(F) == antes,
          (r1[:300], r2[:300]))

    # K6
    p0 = mc.pasadas_del_ayudante(SRV)
    r = d(command='set', path=F, items=[{'component': 'Otro', 'prop': 'ClassName', 'value': 'TBitBtn'},
                                        {'component': 'Tercero', 'prop': 'ClassName', 'value': 'TBitBtn'}])
    pk6 = mc.pasadas_del_ayudante(SRV) - p0
    j = mc.como_json(r) or {}
    r2 = d(command='set', path=F, items=[{'component': 'Entrada', 'prop': 'ClassName', 'value': 'TEdit'},
                                         {'component': 'Entrada', 'prop': 'Hint', 'value': "'h'"}])
    check('K6 tanda solo de ClassName: las dos en UNA carga (DSGN-266; sus pasadas del ayudante, no mas que las de '
          'un cambio suelto); mezclada con otra propiedad: DSGN-265',
          not mc.fallo(r) and mc.es(r, 'SN_DESIGNER_CLASES_TANDA_FMT') and j.get('set') == ['Otro', 'Tercero']
          and 'object Otro: TBitBtn' in mc.lee(F) and 'object Tercero: TBitBtn' in mc.lee(F)
          and 1 <= pk6 <= pk1 and mc.abre(r2, 'SR_DESIGNER_SET_ITEMS_CLASES'), (r[:500], pk6, pk1, r2[:300]))

    # K7
    pas = mc.lee(P)
    lineas = [l for l in pas.splitlines() if l.strip() in ('Otro: TBitBtn;', 'Tercero: TBitBtn;')]
    r = s.call('delphi_edit', {'path': P, 'edits': [
        {'old': lineas[0].strip(), 'new': lineas[0][:len(lineas[0]) - len(lineas[0].lstrip())] + 'Otro, Tercero: TBitBtn;'},
        {'old': lineas[1].strip(), 'delete': True}]}) if len(lineas) == 2 else 'sin las dos lineas'
    # sin la declaracion compartida, K7 pasaria por el camino de una propia y la rama de CambiaElCampo con dos
    # nombres quedaria sin recorrer sin que nadie lo viera (revisor de la 1.35)
    check('fixture K7: Otro y Tercero comparten su declaracion', not mc.fallo(r)
          and 'Otro, Tercero: TBitBtn;' in mc.lee(P), r[:300])
    r = d(command='set', path=F, component='Tercero', prop='ClassName', value='TButton')
    ok_l, info = limpio(F)
    check('K7 un campo que comparte su declaracion: sale a una suya (Tercero: TButton;), el otro se queda, y el form '
          'casa con su unidad',
          not mc.fallo(r) and 'Otro: TBitBtn;' in mc.lee(P) and 'Tercero: TButton;' in mc.lee(P)
          and 'Otro, Tercero' not in mc.lee(P) and ok_l,
          (r[:400], info))

    # K9
    r = d(command='insert', path=F, items=[
        {'classname': 'TPageControl', 'component': 'Pags', 'props': 'Left=300;Top=120'},
        {'classname': 'TTabSheet', 'component': 'Hoja', 'parent': 'Pags'}])
    check('fixture K9: un TPageControl con una pagina', not mc.fallo(r) and 'object Hoja: TTabSheet' in mc.lee(F),
          r[:300])
    antes = ambos(F)
    r = d(command='set', path=F, component='Hoja', prop='ClassName', value='TPanel')
    check('K9 una pagina dentro de su TPageControl hecha TPanel: DSGN-080 (solo guarda paginas) y nada escrito',
          mc.fallo(r) and mc.abre(r, 'SR_DESIGNER_PADRE_VCL_FMT') and ambos(F) == antes, r[:400])

    # K10
    r = d(command='insert', path=F, items=[{'classname': 'TPopupMenu', 'component': 'Menu'}])
    r2 = d(command='set', path=F, component='Boton', prop='PopupMenu', value='Menu')
    lint_bueno = d(command='lint', path=F)
    check('fixture K10: un TPopupMenu y el PopupMenu del boton apuntandole; lint no dice nada de la referencia '
          '(guarda de K11)', not mc.fallo(r) and not mc.fallo(r2) and 'PopupMenu = Menu' in mc.lee(F)
          and not re.search(mc.patron_de_formato('SF_DSGN_REFERENCIA_TIPO_FMT'), lint_bueno),
          (r[:300], r2[:300], lint_bueno[:300]))
    antes = ambos(F)
    r = d(command='set', path=F, component='Menu', prop='ClassName', value='TMainMenu')
    check('K10 un TPopupMenu al que apunta Boton.PopupMenu, hecho TMainMenu: DSGN-107 nombrando Boton.PopupMenu y '
          'nada escrito', mc.fallo(r) and mc.abre(r, 'SR_DESIGNER_REFERENCIA_TIPO_FMT') and 'Boton.PopupMenu' in r
          and ambos(F) == antes, r[:400])
    r1 = d(command='set', path=F, component='Boton', prop='PopupMenu', value='nil')
    r2 = d(command='set', path=F, component='Menu', prop='ClassName', value='TMainMenu')
    check('K10 (guarda) sin la referencia, el mismo cambio se hace',
          not mc.fallo(r1) and not mc.fallo(r2) and 'object Menu: TMainMenu' in mc.lee(F), (r1[:300], r2[:300]))

    # medida (sin juicio de exito): un contenedor con un hijo a una clase que no puede tenerlo
    r = d(command='set', path=F, component='Caja', prop='ClassName', value='TLabel')
    print('NOTA: medido, un TPanel con un hijo -> TLabel dice: %s' % r[:400].replace('\n', ' '))
    # ...y en FMX, un TLayout con un hijo -> TLabel (en FMX todo control puede tener hijos: se mide)
    FMX = os.path.join(JAIL, 'fmx')
    os.makedirs(FMX)
    s.call('delphi_create', {'kind': 'project-fmx', 'name': 'Cf', 'dir': FMX})
    G = (glob.glob(os.path.join(FMX, '*.fmx')) or [''])[0]
    d(command='insert', path=G, items=[{'classname': 'TLayout', 'component': 'Caja', 'props': 'Position.X=40;Position.Y=60'},
                                        {'classname': 'TButton', 'component': 'Dentro', 'parent': 'Caja'}])
    r = d(command='set', path=G, component='Caja', prop='ClassName', value='TLabel')
    print('NOTA: medido, un TLayout FMX con un hijo -> TLabel dice: %s' % r[:400].replace('\n', ' '))

    # K8 (guarda, regla 7)
    r1 = d(command='set', path=F, component='Otro', prop='Caption', value="'Vale'")
    r2 = d(command='set', path=F, component='Otro', prop='Name', value='Aceptar')
    check('K8 (guarda) set de una propiedad y el renombrado, como antes',
          not mc.fallo(r1) and "Caption = 'Vale'" in mc.lee(F) and not mc.fallo(r2)
          and 'object Aceptar: TBitBtn' in mc.lee(F) and 'Aceptar: TBitBtn' in mc.lee(P), (r1[:300], r2[:300]))

    # K12-K14: un control de paginas con su pagina, un panel con un boton y un marco con una forma; sin ActivePage ni
    # los Caption de los paneles (si no, DSGN-256 lo pararia antes: se perderian)
    r = d(command='insert', path=F, items=[
        {'classname': 'TPageControl', 'component': 'PCx', 'props': 'Left=8;Top=240;Width=200;Height=120'},
        {'classname': 'TTabSheet', 'component': 'Pgx', 'parent': 'PCx'},
        {'classname': 'TButton', 'component': 'Bx', 'parent': 'Pgx'},
        {'classname': 'TPanel', 'component': 'Px', 'props': 'Left=220;Top=240;Width=150;Height=100'},
        {'classname': 'TButton', 'component': 'By', 'parent': 'Px'},
        {'classname': 'TPanel', 'component': 'Marco', 'props': 'Left=380;Top=240;Width=150;Height=100'},
        {'classname': 'TShape', 'component': 'Forma', 'parent': 'Marco'}])
    t = open(F, 'rb').read()
    t = (t.replace(b'    ActivePage = Pgx\r\n', b'').replace(b"    Caption = 'Px'\r\n", b'')
         .replace(b"    Caption = 'Marco'\r\n", b''))
    open(F, 'wb').write(t)
    check('fixture K12-K14: PCx > Pgx > Bx, Px > By y Marco > Forma, sin ActivePage ni los Caption de los paneles',
          not mc.fallo(r) and b'ActivePage = Pgx' not in t and b"'Px'" not in t and b"'Marco'" not in t
          and b'object Pgx: TTabSheet' in t, r[:300])
    for k, kw in (('K12 suelto', dict(component='PCx', prop='ClassName', value='TPanel')),
                  ('K12 en tanda', dict(items=[{'component': 'PCx', 'prop': 'ClassName', 'value': 'TPanel'}]))):
        antes = ambos(F)
        r = d(command='set', path=F, **kw)
        check('%s: un TPageControl hecho TPanel con su TTabSheet dentro: DSGN-168 y nada escrito (ROJO contra el build '
              'anterior)' % k, mc.fallo(r) and mc.abre(r, 'SR_DESIGNER_PAGINA_FMT') and ambos(F) == antes, r[:400])
    antes = ambos(F)
    r = d(command='set', path=F, component='Px', prop='ClassName', value='TPageControl')
    check('K13 un TPanel con un boton hecho TPageControl: DSGN-080 nombrando al hijo que no cabe (By) y nada escrito '
          '(ROJO contra el build anterior)',
          mc.fallo(r) and mc.abre(r, 'SR_DESIGNER_PADRE_VCL_FMT') and 'By (TButton)' in r and ambos(F) == antes,
          r[:400])
    r = d(command='set', path=F, items=[{'component': 'Marco', 'prop': 'ClassName', 'value': 'TPageControl'},
                                        {'component': 'Forma', 'prop': 'ClassName', 'value': 'TTabSheet'}])
    print('NOTA: medido, la tanda Marco -> TPageControl + Forma -> TTabSheet dice: %s' % r[:300].replace('\n', ' '))
    t = mc.lee(F)
    check('K14 (guarda) Marco -> TPageControl y su hijo -> TTabSheet en UNA tanda: se hace (el padre, con su clase '
          'nueva)', not mc.fallo(r) and 'object Marco: TPageControl' in t and 'object Forma: TTabSheet' in t, r[:400])
    # K15
    r = d(command='insert', path=F, items=[
        {'classname': 'TGroupBox', 'component': 'Grupo', 'props': 'Left=8;Top=380;Width=150;Height=80'},
        {'classname': 'TButton', 'component': 'EnGrupo', 'parent': 'Grupo', 'props': 'Left=10;Top=20'}])
    r = d(command='set', path=F, component='Grupo', prop='ClassName', value='TRadioGroup')
    t = mc.lee(F)
    check('K15 (guarda) un TGroupBox con un boton hecho TRadioGroup: se escribe con el boton dentro (ROJO contra '
          'a50256e5: DSGN-080)', not mc.fallo(r) and 'object Grupo: TRadioGroup' in t
          and re.search(r'object Grupo: TRadioGroup.*?object EnGrupo: TButton', t, re.S) is not None, r[:400])

    # K11 (al final: deja el form con una referencia mala, escrita a mano)
    r = s.call('delphi_edit', {'path': F, 'old': 'object Boton: TBitBtn',
                               'new': 'object Boton: TBitBtn\n    PopupMenu = Menu'})
    lint = d(command='lint', path=F)
    check('K11 lint juzga el tipo de una referencia: PopupMenu = Menu con Menu un TMainMenu sale en sus avisos '
          '(ROJO: CLEAN)', not mc.fallo(r) and 'PopupMenu = Menu' in mc.lee(F)
          and re.search(mc.patron_de_formato('SF_DSGN_REFERENCIA_TIPO_FMT'), lint) and 'TMainMenu' in lint,
          (r[:300], lint[:600]))
finally:
    s.cierra()

mc.fin('1.35: set prop=ClassName, un componente con otra clase')
