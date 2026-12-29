# -*- coding: utf-8 -*-
"""delphi_designer command=preview (1.17.0, RenderForm): un PNG de lo que
ensena el designer del IDE, dibujado por los renderizadores de src/Render
(DelphiFormRenderVcl/Fmx) que el servidor lanza a su lado.

Las cobayas son las del sandbox de RenderForm (hechas a mano para medir el
renderizador, 7-oct-2026), escritas aqui en la jaula de la bateria: una form
con no visuales, una heredada, frames inline VCL y FMX. Lo que se pinta se
comprueba POR PIXEL (mc.png_pixeles): el tamano de un PNG no dice si se pinto.
Los casos son los de su bateria DUnitX (RenderTests, 20/20 lanzando los exes
a mano) pasados por el servidor; las cobayas privadas no (estan fuera de
las raices a proposito), y el tiempo limite tampoco: el servidor no deja
pedir uno corto (lo dice una NOTA).

  P1  la form entera: raiz, componentes, nonVisual listado sin dibujar,
      fidelity, el PNG en out= con su tamano y el color del panel
  P2  component: el recorte (componentRect, el frame con su origen, el PNG
      del tamano del componente) y el componente que no existe (DSGN-066)
  P3  state: un estado de vista que se ve (el color del panel) y el que
      nombra un componente que no existe (RENDER-011, del ayudante tal cual);
      sin propiedad detras del punto, la forma (RENDER-006), nunca un AV
  P4  una form heredada: el color que pone la hija, no el de la base
  P5  frames inline VCL: el fichero del frame y los inherited de cada uno; un
      componente dentro de un frame por su ruta (component= y state=); el
      .dfm binario del IDE; form o frame por el lector de clases del servidor
  P6  FMX: frames inline por pixel, fidelity canvas, el estilo de una
      plataforma del designer y la que no existe (RENDER-017)
  P7  nonvisual=true dibuja el icono donde lo guarda el dfm
  P7c/P7d (R1 de la revision del preview, 7-dic-2026) la caja de un no visual
      (component=) es la de su icono Y su nombre, medido en el canvas que lo
      pinta: en VCL y en FMX cubre el nombre tal como se pinto en la imagen
      entera. Era la del icono, 28 de ancho, y cortaba el nombre ("ctionLis")
  P8  una clase que ningun paquete registra: substituted y su nota
  P8b un paquete de diseno con 'wizard' en el nombre no es un experto: TJvWizard (JVCL,
      donde esta instalado) se registra y no sale sustituido (V17 de la 1.23; rojo
      contra r1222bj)
  P9  entrega: inline (imagen en la respuesta, temporal consumido) y out=
      que ya existe (lo de antes, sellado en la papelera)
  P10 rechazos antes de lanzar nada: una comilla que intentaba colar otro
      interruptor (y el fichero de fuera NO aparece), estilo de plataforma en
      VCL, estilo relativo, estilo y form fuera de la jaula, framework que no
      casa, out= con otra extension, parametro que no va con preview
  P11 sin los renderizadores junto al exe: DSGN-060
  P12 un estilo .vsf: la form VCL sale fuera de modo diseno con ese estilo
  P13 lo que el lector se salta (el Ignore del IDE), VCL y FMX: ignored como
      objetos con componente, propiedad, motivo y linea, y la nota DSGN-114;
      la form buena (P1) no trae ni lo uno ni la otra

Uso:  python tests/python/test_designer_preview.py [ruta-a-DelphiLspMcp.exe]
"""
import atexit, glob, json, os, shutil
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('designer_preview')
# se borra AUNQUE la bateria caiga a medias (revision de la 1.17.0)
atexit.register(mc.borra, BASE)
JAIL = os.path.join(BASE, 'jail')
FUERA = os.path.join(BASE, 'fuera')
OUT = os.path.join(JAIL, 'out')
for d in (JAIL, FUERA, OUT):
    os.makedirs(d, exist_ok=True)


def escribe(nombre, texto, carpeta=JAIL):
    ruta = os.path.join(carpeta, nombre)
    with open(ruta, 'w', encoding='utf-8', newline='\r\n') as f:
        f.write(texto)
    return ruta


def J(t):
    try:
        return json.loads(t)
    except Exception:
        return {}


FONT = """  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -12
  Font.Name = 'Segoe UI'
  Font.Style = []
  PixelsPerInch = 96
  TextHeight = 15
"""

PRUEBA = escribe('Prueba.dfm', """object FormPrueba: TFormPrueba
  Left = 0
  Top = 0
  Caption = 'Prueba'
  ClientHeight = 200
  ClientWidth = 400
""" + FONT + """  object Label1: TLabel
    Left = 16
    Top = 16
    Width = 60
    Height = 15
    Caption = 'Nombre'
  end
  object Edit1: TEdit
    Left = 16
    Top = 36
    Width = 200
    Height = 23
    TabOrder = 0
    Text = 'Texto de prueba'
  end
  object Panel1: TPanel
    Left = 16
    Top = 140
    Width = 344
    Height = 41
    Caption = ''
    Color = clSkyBlue
    ParentBackground = False
    TabOrder = 1
  end
  object Timer1: TTimer
    Left = 300
    Top = 60
  end
  object ActionList1: TActionList
    Left = 340
    Top = 60
  end
end
""")

# 3.6 de la 1.18.0 (Hermes, medido): un no visual SIN Left/Top (DesignInfo 0)
# ni se dibujaba ni se listaba; un item de menu, que vive DENTRO del suyo, no
# se lista
SINSITIO = escribe('SinSitio.dfm', """object FormSinSitio: TFormSinSitio
  Left = 0
  Top = 0
  Caption = 'Sin sitio'
  ClientHeight = 200
  ClientWidth = 400
""" + FONT + """  object Timer1: TTimer
  end
  object MainMenu1: TMainMenu
    Left = 300
    Top = 60
    object Archivo1: TMenuItem
      Caption = 'Archivo'
    end
  end
end
""")

escribe('UBase.pas', """unit UBase;
interface
uses Vcl.Forms, Vcl.ExtCtrls, Vcl.StdCtrls, System.Classes, Vcl.Controls;
type
  TFormBase = class(TForm)
    PanelCabecera: TPanel;
    BotonAceptar: TButton;
  end;
implementation
{$R *.dfm}
end.
""")
escribe('UBase.dfm', """object FormBase: TFormBase
  Left = 0
  Top = 0
  Caption = 'Base'
  ClientHeight = 240
  ClientWidth = 420
""" + FONT + """  object PanelCabecera: TPanel
    Left = 0
    Top = 0
    Width = 420
    Height = 41
    Align = alTop
    Caption = ''
    Color = clSkyBlue
    ParentBackground = False
    TabOrder = 0
  end
  object BotonAceptar: TButton
    Left = 320
    Top = 200
    Width = 90
    Height = 25
    Caption = 'Aceptar'
    TabOrder = 1
  end
end
""")
escribe('UHija.pas', """unit UHija;
interface
uses UBase, Vcl.Forms, Vcl.ExtCtrls, Vcl.StdCtrls, System.Classes, Vcl.Controls;
type
  TFormHija = class(TFormBase)
    EditHija: TEdit;
  end;
implementation
{$R *.dfm}
end.
""")
HIJA = escribe('UHija.dfm', """inherited FormHija: TFormHija
  Caption = 'Hija'
  ClientHeight = 300
  inherited PanelCabecera: TPanel
    Color = clMoneyGreen
  end
  object EditHija: TEdit
    Left = 16
    Top = 96
    Width = 200
    Height = 23
    TabOrder = 2
    Text = 'solo en la hija'
  end
end
""")

escribe('UFrameX.pas', """unit UFrameX;
interface
uses Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, System.Classes, Vcl.Controls;
type
  TFrameX = class(TFrame)
    EditFrame: TEdit;
    LabelFrame: TLabel;
    PanelFrame: TPanel;
    TimerFrame: TTimer;
  end;
implementation
{$R *.dfm}
end.
""")
escribe('UFrameX.dfm', """object FrameX: TFrameX
  Left = 0
  Top = 0
  Width = 300
  Height = 120
  TabOrder = 0
  object EditFrame: TEdit
    Left = 8
    Top = 32
    Width = 200
    Height = 23
    TabOrder = 0
    Text = 'texto del frame'
  end
  object LabelFrame: TLabel
    Left = 220
    Top = 36
    Width = 8
    Height = 15
    Caption = 'L'
  end
  object PanelFrame: TPanel
    Left = 8
    Top = 64
    Width = 280
    Height = 41
    Caption = ''
    Color = clSkyBlue
    ParentBackground = False
    TabOrder = 1
  end
  object TimerFrame: TTimer
    Left = 250
    Top = 8
  end
end
""")
escribe('UConFrame.pas', """unit UConFrame;
interface
uses UFrameX, Vcl.Forms, Vcl.StdCtrls, System.Classes, Vcl.Controls;
type
  TFormConFrame = class(TForm)
    FrameX1: TFrameX;
    FrameX2: TFrameX;
  end;
implementation
{$R *.dfm}
end.
""")
CONFRAME = escribe('UConFrame.dfm', """object FormConFrame: TFormConFrame
  Left = 0
  Top = 0
  Caption = 'Con frames'
  ClientHeight = 300
  ClientWidth = 340
""" + FONT + """  inline FrameX1: TFrameX
    Left = 16
    Top = 32
    Width = 300
    Height = 120
    TabOrder = 0
  end
  inline FrameX2: TFrameX
    Left = 16
    Top = 168
    Width = 300
    Height = 120
    TabOrder = 1
    inherited PanelFrame: TPanel
      Color = clYellow
    end
  end
end
""")

escribe('FrameF.pas', """unit FrameF;
interface
uses System.Classes, FMX.Forms, FMX.StdCtrls, FMX.Edit, FMX.Objects, FMX.Types, FMX.Controls;
type
  TFrameF = class(TFrame)
    EditF: TEdit;
    RectF: TRectangle;
  end;
implementation
{$R *.fmx}
end.
""")
escribe('FrameF.fmx', """object FrameF: TFrameF
  Size.Width = 300.000000000000000000
  Size.Height = 120.000000000000000000
  Size.PlatformDefault = False
  object EditF: TEdit
    Position.X = 8.000000000000000000
    Position.Y = 32.000000000000000000
    Size.Width = 200.000000000000000000
    Size.Height = 22.000000000000000000
    Size.PlatformDefault = False
    Text = 'texto del frame'
  end
  object RectF: TRectangle
    Position.X = 8.000000000000000000
    Position.Y = 64.000000000000000000
    Size.Width = 280.000000000000000000
    Size.Height = 40.000000000000000000
    Size.PlatformDefault = False
    Fill.Color = xFFC0E0FF
  end
end
""")
escribe('ConFrameF.pas', """unit ConFrameF;
interface
uses System.Classes, FMX.Forms, FMX.StdCtrls, FMX.Types, FMX.Controls, FrameF;
type
  TFormConFrameF = class(TForm)
    FrameF1: TFrameF;
    FrameF2: TFrameF;
  end;
implementation
{$R *.fmx}
end.
""")
CONFRAMEF = escribe('ConFrameF.fmx', """object FormConFrameF: TFormConFrameF
  Left = 0
  Top = 0
  Caption = 'Con frames FMX'
  ClientHeight = 300
  ClientWidth = 340
  FormFactor.Width = 320
  FormFactor.Height = 480
  FormFactor.Devices = [Desktop]
  DesignerMasterStyle = 0
  inline FrameF1: TFrameF
    Position.X = 16.000000000000000000
    Position.Y = 32.000000000000000000
  end
  inline FrameF2: TFrameF
    Position.X = 16.000000000000000000
    Position.Y = 168.000000000000000000
    inherited RectF: TRectangle
      Fill.Color = xFFFFFF80
    end
  end
end
""")

# P8b: la clase de un paquete de diseno con 'wizard' en el nombre (JVCL)
ASISTENTE = escribe('Asistente.dfm', """object FormAsistente: TFormAsistente
  Left = 0
  Top = 0
  Caption = 'Asistente'
  ClientHeight = 200
  ClientWidth = 300
""" + FONT + """  object JvWizard1: TJvWizard
    Left = 0
    Top = 0
    Width = 300
    Height = 200
  end
end
""")

INVENTADA = escribe('Inventada.dfm', """object FormInventada: TFormInventada
  Left = 0
  Top = 0
  Caption = 'Inventada'
  ClientHeight = 120
  ClientWidth = 300
""" + FONT + """  object Raro: TClaseQueNoExisteEnNingunPaquete
    Left = 16
    Top = 16
    Width = 200
    Height = 60
  end
end
""")
# lo que el lector se salta (el Ignore del IDE): un TColor que no es una
# constante y un Width que no es un numero; y en FMX un TAlphaColor que su
# IdentTo no carga (David, 7-oct-2026: la red de seguridad de set y lint)
MALA = escribe('Mala.dfm', """object FormMala: TFormMala
  Left = 0
  Top = 0
  Caption = 'Mala'
  ClientHeight = 120
  ClientWidth = 300
""" + FONT + """  object Panel1: TPanel
    Left = 16
    Top = 16
    Width = 120
    Height = 40
    Color = Rojo
    TabOrder = 0
  end
  object Button1: TButton
    Left = 150
    Top = 16
    Width = abc
    Height = 25
    Caption = 'Ok'
    TabOrder = 1
  end
end
""")
MALAF = escribe('MalaF.fmx', """object FormMalaF: TFormMalaF
  Left = 0
  Top = 0
  Caption = 'Mala FMX'
  ClientHeight = 120
  ClientWidth = 300
  FormFactor.Width = 320
  FormFactor.Height = 480
  FormFactor.Devices = [Desktop]
  DesignerMasterStyle = 0
  object RectM: TRectangle
    Position.X = 8.000000000000000000
    Position.Y = 8.000000000000000000
    Size.Width = 100.000000000000000000
    Size.Height = 40.000000000000000000
    Size.PlatformDefault = False
    Fill.Color = Rojo
  end
end
""")
# 1.20.1: un StyleBook con un item VACIO, lo que dejo Hermes en RetoFMX
SBVACIO = escribe('SBVacio.fmx', """object FormSBVacio: TFormSBVacio
  Left = 0
  Top = 0
  Caption = 'SB vacio'
  ClientHeight = 120
  ClientWidth = 300
  FormFactor.Width = 320
  FormFactor.Height = 480
  FormFactor.Devices = [Desktop]
  StyleBook = StyleBook1
  DesignerMasterStyle = 0
  object StyleBook1: TStyleBook
    Styles = <
      item
      end>
    Left = 40
    Top = 40
  end
end
""")


def linea_de(ruta, texto):
    """La linea (1-based) de ruta que es texto, sin su sangria."""
    for n, l in enumerate(open(ruta, encoding='utf-8').read().splitlines(), 1):
        if l.strip() == texto:
            return n
    return 0


FORM_FUERA = escribe('Fuera.dfm', open(PRUEBA, encoding='utf-8').read(), FUERA)

# R1 (revision del preview, 7-dic-2026): un no visual de nombre largo, solo en su form (su nombre no pisa el de
# otro), en VCL y en FMX
LARGO = 'ActionListConNombreLargo1'
NOVIS = escribe('NoVis.dfm', """object FormNoVis: TFormNoVis
  Left = 0
  Top = 0
  Caption = 'NoVis'
  ClientHeight = 200
  ClientWidth = 400
""" + FONT + """  object %s: TActionList
    Left = 200
    Top = 60
  end
end
""" % LARGO)
NOVISF = escribe('NoVisF.fmx', """object FormNoVisF: TFormNoVisF
  Left = 0
  Top = 0
  Caption = 'NoVisF'
  ClientHeight = 200
  ClientWidth = 400
  FormFactor.Width = 320
  FormFactor.Height = 480
  FormFactor.Devices = [Desktop]
  DesignerMasterStyle = 0
  object %s: TActionList
    Left = 200
    Top = 60
  end
end
""" % LARGO)

CIELO = (166, 202, 240)     # clSkyBlue = $F0CAA6
VERDE = (192, 220, 192)     # clMoneyGreen = $C0DCC0
AMARILLO = (255, 255, 0)    # clYellow
ROJO = (255, 0, 0)          # TColor 255


def cerca(p, q, tol=3):
    return p is not None and all(abs(a - b) <= tol for a, b in zip(p, q))


def pixel_de(png, x, y):
    try:
        _, _, px = mc.png_pixeles(png)
        return px(x, y)
    except Exception as e:
        return None


def png(nombre):
    return os.path.join(OUT, nombre)


def rect_de(r):
    """componentRect de una respuesta como (x, y, w, h), o None."""
    try:
        return tuple(int(v) for v in J(r).get('componentRect', '').split(','))
    except Exception:
        return None


def nombre_pintado(ruta, x, y, lado=28):
    """(xmin, xmax) de lo PINTADO bajo el icono de un no visual en x,y (la imagen entera, a 1 pixel por
    unidad): los pixeles oscuros de la franja de su nombre. El juez es lo que pinto el renderizador, no una
    cuenta de la bateria (R1 de la revision del preview, 7-dic-2026)."""
    try:
        ancho, alto, px = mc.png_pixeles(ruta)
    except Exception:
        return None
    xs = [i for i in range(max(0, x - 100), min(ancho, x + lado + 100))
          for j in range(y + lado, min(alto, y + lado + 20)) if sum(px(i, j)[:3]) < 300]
    return (min(xs), max(xs)) if xs else None


EXE = mc.copia_exe(os.path.join(BASE, 'srv'), con_render=True)
# P3b mira el esquema de delphi_desktop y delphi_adb: se anuncian con un destino declarado (B10 de la 1.28)
srv = mc.Stdio(EXE, mc.entorno(dict({'DELPHI_MCP_ROOTS': JAIL}, **mc.DESTINOS_DECLARADOS)), nombre='preview', t=180)
call = srv.call


def preview(**kw):
    a = {'command': 'preview'}
    a.update(kw)
    return call('delphi_designer', a, t=180)


try:
    # ------------------------------------------------------------------ P1
    r = preview(path=PRUEBA, out=png('p1.png'), inline='false')
    j = J(r)
    raiz = j.get('root') or {}
    check('P1 la form entera: su raiz, sus componentes y el framework',
          raiz.get('name') == 'FormPrueba' and raiz.get('kind') == 'form' and
          j.get('framework') == 'vcl' and j.get('components') == 5, r[:400])
    check('P1 una form estandar no carga ningun paquete del IDE (packages 0/0)',
          j.get('packages') == '0/0' and 'substituted' not in j and 'ignored' not in j and
          'ignoredNote' not in j, r[:400])
    nv = sorted((x.get('name'), x.get('class')) for x in j.get('nonVisual') or [])
    check('P1 nonVisual lista los no visuales SIN dibujarlos (por defecto)',
          nv == [('ActionList1', 'TActionList'), ('Timer1', 'TTimer')] and
          j.get('nonVisualDrawn') is False and mc.es(j.get('nonVisualNote', ''), 'SN_DESIGNER_NO_VISUALES_OCULTOS'),
          r[:500])
    check('P1 fidelity dice como se pinto (window en una sesion con escritorio, print en un servicio)',
          j.get('fidelity') in ('window', 'print') and
          (j.get('fidelity') != 'print' or mc.es(j.get('fidelityNote', ''), 'SN_DESIGNER_FIDELIDAD_PRINT')),
          j.get('fidelity'))
    ancho, alto, _ = mc.png_pixeles(png('p1.png')) if os.path.exists(png('p1.png')) else (0, 0, None)
    check('P1 el PNG cae en out= con el tamano del cliente de la form (400x200)',
          (ancho, alto) == (400, 200), (ancho, alto))
    check('P1 ...y lo PINTADO es la form: el panel con su color (por pixel)',
          cerca(pixel_de(png('p1.png'), 30, 150), CIELO), pixel_de(png('p1.png'), 30, 150))
    # ------------------------------------------------------------------ P1u
    # (A28 de la 1.23) un form de TEXTO en UTF-16 o UTF-32 no lo carga el IDE (su
    # disenador: "Invalid stream format", medido el 24-oct-2026): se niega antes
    # de lanzar el renderizador, con la salida. El UTF-16 se dibujaba convertido
    _FU = "object FormAncha: TForm\r\n  Caption = 'c\u00f3digo'\r\n  ClientHeight = 50\r\n  ClientWidth = 80\r\nend\r\n"
    _u16 = os.path.join(JAIL, 'FormU16.dfm')
    open(_u16, 'wb').write(b'\xff\xfe' + _FU.encode('utf-16-le'))
    # (variables propias: los checks de P1 que siguen leen r y j de P1)
    _ru = preview(path=_u16)
    _ju = J(_ru)
    check('P1u un form UTF-16 se niega antes de lanzar el renderizador (DSGN-122), con la salida',
          mc.rechazado(_ru) and mc.abre(_ru, 'SR_DSGN_FORM_ANCHO_NO_CARGA_FMT') and 'command=to-text' in _ru,
          _ru[:500])
    _u32 = os.path.join(JAIL, 'FormU32.dfm')
    open(_u32, 'wb').write(b'\xff\xfe\x00\x00' + _FU.encode('utf-32-le'))
    _ru = preview(path=_u32)
    check('P1u ...uno UTF-32 tambien (DSGN-122), no con un error de sintaxis',
          mc.rechazado(_ru) and mc.abre(_ru, 'SR_DSGN_FORM_ANCHO_NO_CARGA_FMT'), _ru[:400])
    # (revisor de baterias, 18-oct-2026) "sin la nota" sobre un preview en
    # error pasaba: que se dibuje (su raiz) y no la lleve
    _ra = J(preview(path=PRUEBA))
    check('P1u ...y P1, ANSI, se dibuja y no lleva la nota',
          bool((_ra.get('root') or {}).get('name')) and 'encodingNote' not in _ra, str(_ra)[:300])
    check('P1 el frame de una imagen sin recorte empieza en 0,0',
          j.get('frame') == '400x200@400x200+0+0', j.get('frame'))

    # ------------------------------------------------------------------ P2
    r = preview(path=PRUEBA, component='Panel1', out=png('p2.png'), inline='false')
    j = J(r)
    check('P2 component: componentRect en coordenadas de la form y el frame con su origen',
          j.get('componentRect') == '16,140,344,41' and j.get('frame') == '344x41@344x41+16+140' and
          j.get('croppedFrom') == '400x200', r[:500])
    a2 = mc.png_pixeles(png('p2.png'))[:2] if os.path.exists(png('p2.png')) else None
    check('P2 ...el PNG es el del componente, recortado por el servidor, y del color del panel',
          a2 == (344, 41) and cerca(pixel_de(png('p2.png'), 10, 10), CIELO), (a2, pixel_de(png('p2.png'), 10, 10)))
    r = preview(path=PRUEBA, component='NoHayTal')
    check('P2 un componente que no esta: DSGN-066, sin imagen',
          mc.abre(r, 'SR_DESIGNER_PREVIEW_SIN_COMPONENTE_FMT'), r[:300])

    # ------------------------------------------------------------------ P3
    r = preview(path=PRUEBA, state='Panel1.Color=255;Edit1.Text=cambiado', out=png('p3.png'), inline='false')
    check('P3 state: el estado de vista se ve en la imagen (el panel en rojo)',
          cerca(pixel_de(png('p3.png'), 30, 150), ROJO), (r[:200], pixel_de(png('p3.png'), 30, 150)))
    check('P3 ...y nunca se escribe en el fichero',
          'clSkyBlue' in open(PRUEBA, encoding='utf-8').read(), 'el .dfm cambio')
    # 3.5 de la 1.18.0 (Hermes, medido): un entero con nombre (clRed en un
    # TColor) salia DSGN-061; se lee como lo lee TReader (FindIdentToInt)
    r = preview(path=PRUEBA, state='Panel1.Color=clRed', out=png('p3c.png'), inline='false')
    check('P3 state con el nombre de una constante (clRed): se lee como la RTL y pinta el panel en rojo',
          not mc.fallo(r) and cerca(pixel_de(png('p3c.png'), 30, 150), ROJO),
          (r[:200], pixel_de(png('p3c.png'), 30, 150)))
    # revisor 2 de la noche, M-A: una comilla que no EMPIEZA el valor es una
    # letra (con el lector que respetaba comillas, It's se tragaba el resto de
    # la lista y el panel no cambiaba); un valor entre comillas es un literal
    # del form y llega su texto; uno sin cerrar se dice antes de lanzar nada
    r = preview(path=PRUEBA, state="Edit1.Text=It's;Panel1.Color=255", out=png('p3a.png'), inline='false')
    check("P3 state con un apostrofo en un valor sin comillas (It's): el estado de detras tambien llega",
          not mc.fallo(r) and cerca(pixel_de(png('p3a.png'), 30, 150), ROJO),
          (r[:200], pixel_de(png('p3a.png'), 30, 150)))
    r = preview(path=PRUEBA, state="Edit1.Text='a;b';Panel1.Color=255", out=png('p3q.png'), inline='false')
    check("P3 ...un literal entre comillas con un ';' dentro es UN estado, y el de detras llega",
          not mc.fallo(r) and cerca(pixel_de(png('p3q.png'), 30, 150), ROJO),
          (r[:200], pixel_de(png('p3q.png'), 30, 150)))
    r = preview(path=PRUEBA, state="Edit1.Text='abierta;Panel1.Color=255")
    check('P3 ...y uno que se abre y no se cierra: DSGN-134, sin lanzar el renderizador',
          mc.abre(r, 'SR_DESIGNER_COMILLA_SIN_CERRAR_FMT'), r[:300])
    r = preview(path=PRUEBA, state='NoHayTal.Caption=x')
    check('P3 un estado de un componente que no existe: el RENDER-011 del ayudante, tal cual',
          mc.abre(r, 'SR_RENDER_ESTADO_SIN_COMPONENTE_FMT') and mc.outcome(r) == 'NOT_FOUND', r[:300])
    r = preview(path=PRUEBA, state='Edit1.NoExisteTal=1')
    check('P3 ...y el de una propiedad que la clase no publica: RENDER-012',
          mc.abre(r, 'SR_RENDER_ESTADO_NO_PUBLICA_FMT') and 'NoExisteTal' in r, r[:300])
    # ...y en la RAIZ nombra la clase que escribe el fichero, no la nuestra: decia
    # "TFormOculta does not publish" (Hermes, test completo de la 1.21.0)
    _cab = open(PRUEBA, encoding='utf-8-sig', errors='replace').readline().split()
    r = preview(path=PRUEBA, state='%s.NoExisteTal=1' % _cab[1].rstrip(':'))
    check('P3 ...en la raiz, RENDER-012 nombra la clase del fichero (%s), nunca la del renderizador' % _cab[2],
          mc.abre(r, 'SR_RENDER_ESTADO_NO_PUBLICA_FMT') and _cab[2] in r and 'TFormOculta' not in r, r[:300])
    # (18-oct-2026) sin propiedad detras del ultimo punto: ObjetoDeRuta leia
    # fuera del array y el ayudante caia con un EAccessViolation (auditoria de
    # los Split; medido en vivo)
    for forma in ('Edit1.=x', 'Edit1. =x'):
        r = preview(path=PRUEBA, state=forma)
        check('P3 ...un estado sin propiedad (%s): RENDER-006, la forma, sin AV' % forma,
              mc.abre(r, 'SR_RENDER_ESTADO_FORMA_FMT') and 'Access violation' not in r, r[:300])
    # 6.5 de la 1.18.0 (David, 9-oct-2026): inline es Boolean en el esquema de
    # las tres tools que capturan, true si no llega; el texto 'true'/'false'
    # se sigue leyendo (un cliente con el esquema de antes). Era un string en
    # la misma tool que nonvisual, y el puente de Hermes valido mal el bool
    lista = ((srv.request('tools/list') or {}).get('result') or {}).get('tools', [])
    tipos = {x['name']: x.get('inputSchema', {}).get('properties', {}).get('inline', {}).get('type')
             for x in lista if x['name'] in ('delphi_designer', 'delphi_desktop', 'delphi_adb')}
    check('P3b inline es boolean en el esquema de delphi_designer, delphi_desktop y delphi_adb',
          len(tipos) == 3 and set(tipos.values()) == {'boolean'}, tipos)
    sin, falso, texto = preview(path=PRUEBA), preview(path=PRUEBA, inline=False), preview(path=PRUEBA, inline='false')
    # por stdio no hay enlace de descarga: false (booleano o texto) se LEE como
    # false y, sin out=, se niega antes de dibujar (CAPT-012, 2ai de la
    # 1.18.2); con out=, la imagen va a ese fichero y no a la respuesta
    fichero = preview(path=PRUEBA, inline='false', out=png('p3b.png'))
    check('P3b ...sin inline la imagen viaja en la respuesta; con false, booleano o texto, va a un fichero',
          'inlineScale' in J(sin) and mc.es(falso, 'SR_CAPTURE_SIN_SALIDA') and
          mc.es(texto, 'SR_CAPTURE_SIN_SALIDA') and 'inlineScale' not in J(fichero) and
          os.path.exists(png('p3b.png')), (sorted(J(sin))[:8], falso[:160], texto[:160], fichero[:160]))
    # ...y el texto que no es true ni false se niega, no se adivina
    cero, no = preview(path=PRUEBA, inline='0'), preview(path=PRUEBA, inline='no')
    check('P3b ...inline="0" o "no" se niega (SYS-016), no se toma por false',
          mc.es(cero, 'SR_SYS_PARAM_VALUE_FMT') and mc.es(no, 'SR_SYS_PARAM_VALUE_FMT'), (cero[:200], no[:200]))

    # ------------------------------------------------------------------ P4
    r = preview(path=HIJA, out=png('p4.png'), inline='false')
    j = J(r)
    check('P4 una form heredada: la raiz es la hija y trae los componentes de la base',
          (j.get('root') or {}).get('name') == 'FormHija' and j.get('components') == 3 and
          'ignored' not in j, r[:400])
    check('P4 ...el panel con el color que pone la HIJA, no el de la base',
          cerca(pixel_de(png('p4.png'), 200, 20), VERDE), pixel_de(png('p4.png'), 200, 20))

    # ------------------------------------------------------------------ P5
    r = preview(path=CONFRAME, out=png('p5.png'), inline='false')
    j = J(r)
    check('P5 frames inline VCL: el del fichero del frame en el primero',
          cerca(pixel_de(png('p5.png'), 16 + 8 + 10, 32 + 64 + 10), CIELO),
          (r[:200], pixel_de(png('p5.png'), 34, 106)))
    check('P5 ...y el inherited del segundo aplicado encima, sin nada ignorado',
          cerca(pixel_de(png('p5.png'), 16 + 8 + 10, 168 + 64 + 10), AMARILLO) and 'ignored' not in j,
          (pixel_de(png('p5.png'), 34, 242), j.get('ignored')))
    r = preview(path=os.path.join(JAIL, 'UFrameX.dfm'), out=png('p5b.png'), inline='false')
    j = J(r)
    check('P5 un frame suelto: frame por su .pas, dibujado en una form de su tamano',
          (j.get('root') or {}).get('kind') == 'frame' and os.path.exists(png('p5b.png')) and
          mc.png_pixeles(png('p5b.png'))[:2] == (300, 120), r[:300])
    # un componente DENTRO de un frame en linea, por su ruta (como la RTL lee
    # una referencia): no se encontraba (DSGN-066; revision de la 1.17.0)
    r = preview(path=CONFRAME, component='FrameX2.PanelFrame', out=png('p5c.png'), inline='false')
    check('P5 component=FrameX2.PanelFrame: el panel del segundo frame, en coordenadas de la form',
          J(r).get('componentRect') == '24,232,280,41' and cerca(pixel_de(png('p5c.png'), 10, 10), AMARILLO),
          (r[:300], pixel_de(png('p5c.png'), 10, 10)))
    r = preview(path=CONFRAME, state='FrameX1.PanelFrame.Color=255', out=png('p5d.png'), inline='false')
    check('P5 state=FrameX1.PanelFrame.Color: el estado llega al panel del primer frame',
          cerca(pixel_de(png('p5d.png'), 34, 106), ROJO), (r[:300], pixel_de(png('p5d.png'), 34, 106)))
    # el no visual de un frame metido no se dibuja nunca (el designer no lo
    # ensena): su "rect" era un trozo de form cualquiera (segunda revision)
    r = preview(path=CONFRAME, component='FrameX1.TimerFrame', nonvisual=True, out=png('p5g.png'), inline='false')
    check('P5 component= de un no visual de un frame: DSGN-066, que dice que solo se dibujan los de la form',
          mc.abre(r, 'SR_DESIGNER_PREVIEW_SIN_COMPONENTE_FMT') and 'nonvisual=true' in r, r[:300])
    # en un frame suelto, el estado con el nombre de la raiz delante (como
    # FrameX1.PanelFrame en la form) llega al panel (segunda revision)
    r = preview(path=os.path.join(JAIL, 'UFrameX.dfm'), state='FrameX.PanelFrame.Color=255', out=png('p5h.png'),
                inline='false')
    check('P5 un frame suelto, state=FrameX.PanelFrame.Color: con la raiz delante tambien llega',
          cerca(pixel_de(png('p5h.png'), 18, 74), ROJO), (r[:300], pixel_de(png('p5h.png'), 18, 74)))
    # 7.1 de la 1.18.0 (sin prueba desde la segunda revision de la 1.17.0): el
    # VALOR de una propiedad de clase tambien se lee por su ruta, como la RTL
    # lee una referencia (ComponenteDeRuta): el TEdit de dentro del frame
    r = preview(path=CONFRAME, state='FrameX1.LabelFrame.FocusControl=FrameX1.EditFrame')
    # ("se aplica" no se ve en la imagen: FocusControl no pinta nada; lo que se
    # mide es que el referido se ENCUENTRA, frente a la negativa de abajo)
    check('P5 state con una referencia por su ruta (FrameX1.EditFrame): se encuentra (sin negativa, se dibuja)',
          not mc.fallo(r) and not mc.fallo(r) and J(r).get('root'), r[:300])
    r = preview(path=CONFRAME, state='FrameX1.LabelFrame.FocusControl=FrameX1.NoHayTal')
    check('P5 ...y una ruta que no nombra nada: RENDER, con el valor',
          mc.abre(r, 'SR_RENDER_ESTADO_SIN_REFERIDO_FMT') and 'FrameX1.NoHayTal' in r, r[:300])
    # el .dfm BINARIO que escribe el IDE (cabecera de recurso): el ayudante se
    # la saltaba mal ("Invalid stream format", medido en vivo; revision de la
    # 1.17.0). La form y su frame, los dos binarios
    BIN = os.path.join(JAIL, 'bin')
    os.makedirs(BIN, exist_ok=True)
    for f in ('UFrameX.pas', 'UFrameX.dfm', 'UConFrame.pas', 'UConFrame.dfm'):
        shutil.copy(os.path.join(JAIL, f), os.path.join(BIN, f))
    for f in ('UFrameX.dfm', 'UConFrame.dfm'):
        call('delphi_designer', {'command': 'to-binary', 'path': os.path.join(BIN, f)})
    binarios = all(open(os.path.join(BIN, f), 'rb').read(3) == b'\xff\x0a\x00' for f in ('UFrameX.dfm', 'UConFrame.dfm'))
    r = preview(path=os.path.join(BIN, 'UConFrame.dfm'), out=png('p5e.png'), inline='false')
    check('P5 un .dfm binario del IDE (y su frame binario): se dibuja igual, el inherited aplicado',
          binarios and cerca(pixel_de(png('p5e.png'), 34, 106), CIELO) and
          cerca(pixel_de(png('p5e.png'), 34, 242), AMARILLO), (binarios, r[:300]))
    # form o frame lo decide EL lector de clases del servidor (--root): una
    # linea comentada engana a la regex del ayudante, no a el
    escribe('UFrameAbs.pas', """unit UFrameAbs;
interface
uses Vcl.Forms;
type
  // TFrameAbs = class(TForm) era antes
  TFrameAbs = class abstract(TFrame)
  end;
implementation
{$R *.dfm}
end.
""")
    escribe('UFrameAbs.dfm', """object FrameAbs: TFrameAbs
  Left = 0
  Top = 0
  Width = 200
  Height = 80
  TabOrder = 0
end
""")
    r = preview(path=os.path.join(JAIL, 'UFrameAbs.dfm'), out=png('p5f.png'), inline='false')
    check('P5 un frame "class abstract(TFrame)" con una linea comentada que dice TForm: frame (lo dice el servidor)',
          (J(r).get('root') or {}).get('kind') == 'frame' and os.path.exists(png('p5f.png')) and
          mc.png_pixeles(png('p5f.png'))[:2] == (200, 80), r[:300])

    # ------------------------------------------------------------------ P6
    r = preview(path=CONFRAMEF, out=png('p6.png'), inline='false')
    j = J(r)
    check('P6 FMX: framework fmx, fidelity canvas',
          j.get('framework') == 'fmx' and str(j.get('fidelity', '')).startswith('canvas'), r[:300])
    check('P6 FMX inline por pixel: el rectangulo del frame en el primero...',
          cerca(pixel_de(png('p6.png'), 16 + 8 + 10, 32 + 64 + 10), (192, 224, 255)),
          pixel_de(png('p6.png'), 34, 106))
    check('P6 ...y el del inherited en el segundo',
          cerca(pixel_de(png('p6.png'), 16 + 8 + 10, 168 + 64 + 10), (255, 255, 128)),
          pixel_de(png('p6.png'), 34, 242))
    check('P6 ...sin nada ignorado', 'ignored' not in j, j.get('ignored'))
    # 1.20.1: el state sigue una ruta con punto como prop y set (Flash, ronda
    # del filtro de la 1.20: Font.Size y TextSettings.FontColor salian RENDER-012)
    r = preview(path=CONFRAMEF, state='FrameF1.RectF.Fill.Color=claRed', out=png('p6s.png'), inline='false')
    check('P6 state con una ruta con punto (FrameF1.RectF.Fill.Color): el rectangulo del primero en rojo',
          not mc.fallo(r) and cerca(pixel_de(png('p6s.png'), 34, 106), ROJO), (r[:200], pixel_de(png('p6s.png'), 34, 106)))
    r = preview(path=CONFRAMEF, state='FrameF1.RectF.Fill.Colr=claRed')
    check('P6 ...un tramo que el objeto no publica: RENDER-012 con la clase del objeto (TBrush)',
          mc.abre(r, 'SR_RENDER_ESTADO_NO_PUBLICA_FMT') and 'TBrush' in r and 'Colr' in r, r[:300])
    r = preview(path=CONFRAMEF, state='FrameF1.RectF.PopupMenu.Algo=1')
    check('P6 ...y una referencia a un componente no se cruza: RENDER-021',
          mc.abre(r, 'SR_RENDER_ESTADO_REFERENCIA_FMT'), r[:300])
    r = preview(path=CONFRAMEF, component='FrameF2', out=png('p6c.png'), inline='false')
    check('P6 FMX component: el rect del frame metido, en coordenadas de la form',
          J(r).get('componentRect') == '16,168,300,120', r[:400])
    r = preview(path=CONFRAMEF, component='FrameF2.RectF', out=png('p6r.png'), inline='false')
    check('P6 FMX component= de un hijo de frame (FrameF2.RectF): su rect en coordenadas de la form',
          J(r).get('componentRect') == '24,232,280,40', r[:400])
    r = preview(path=os.path.join(JAIL, 'FrameF.fmx'))
    check('P6 un frame FMX suelto: frame por su .pas',
          (J(r).get('root') or {}).get('kind') == 'frame', r[:300])
    r = preview(path=CONFRAMEF, style='android', out=png('p6a.png'), inline='false')
    check('P6 style con una plataforma del designer (android): STYLE lo dice, solo para esta imagen, '
          'y que la form no lleva StyleBook (1.20.1)',
          'ANDROIDSTYLE' in str(J(r).get('style', '')) and 'for this image only' in str(J(r).get('style', '')) and
          'no StyleBook' in str(J(r).get('style', '')), r[:300])
    # 1.20.1: un StyleBook con un item vacio contaba "(1 items)" y Hermes tomo
    # dos previews con style= por el aspecto del exe (RetoFMX, 17-oct)
    r = preview(path=SBVACIO)
    check('P6 un StyleBook con un item vacio: STYLE dice EMPTY (lo que vera la app), no "(1 items)"',
          'EMPTY' in str(J(r).get('style', '')) and '(1 items)' not in str(J(r).get('style', '')), r[:400])
    r = preview(path=SBVACIO, style='android')
    check('P6 ...y con style=, la coletilla: solo esta imagen, la form lleva un StyleBook vacio',
          'for this image only' in str(J(r).get('style', '')) and
          'EMPTY StyleBook StyleBook1' in str(J(r).get('style', '')), r[:400])
    r = preview(path=CONFRAMEF, style='none')
    check('P6 style none: el estilo por defecto de Windows, como el designer',
          str(J(r).get('style', '')).startswith('none'), r[:300])
    r = preview(path=CONFRAMEF, style='plataformainventada')
    check('P6 una plataforma que no existe: el RENDER-017 del ayudante con la lista',
          mc.abre(r, 'SR_RENDER_ESTILO_DESCONOCIDO_FMT') and 'android' in r, r[:300])

    # ------------------------------------------------------------------ P7
    preview(path=PRUEBA, out=png('p7off.png'), inline='false')
    r = preview(path=PRUEBA, nonvisual=True, out=png('p7on.png'), inline='false')
    off, on = pixel_de(png('p7off.png'), 300, 60), pixel_de(png('p7on.png'), 300, 60)
    check('P7 nonvisual=true dibuja el icono en el Left/Top que guarda el dfm (y sin el, fondo)',
          J(r).get('nonVisualDrawn') is True and on is not None and off is not None and on != off,
          (on, off))
    # recortar a un no visual: solo si esta dibujado; sin nonvisual=true su
    # "rect" era un trozo de form (segunda revision de la 1.17.0)
    r = preview(path=PRUEBA, component='Timer1', out=png('p7c.png'), inline='false')
    check('P7 component=Timer1 sin nonvisual: DSGN-066 (no esta en la imagen), no un recorte cualquiera',
          mc.abre(r, 'SR_DESIGNER_PREVIEW_SIN_COMPONENTE_FMT'), r[:300])
    r = preview(path=PRUEBA, component='Timer1', nonvisual=True, out=png('p7d.png'), inline='false')
    c = rect_de(r)
    check('P7 ...con nonvisual=true, su caja con el recuadro de su icono en su Left/Top',
          c is not None and c[1] == 60 and c[0] <= 300 <= c[0] + c[2] - 28, r[:300])
    # R1 (revision del preview, 7-dic-2026): la caja de un no visual es la de su icono Y la de su nombre, MEDIDO
    # en el canvas que lo pinta; era la del icono (28 de ancho, el alto a mano) y el recorte cortaba el nombre
    # ("ctionLis")
    r = preview(path=PRUEBA, component='ActionList1', nonvisual=True, out=png('p7e.png'), inline='false')
    c = rect_de(r)
    check('P7c VCL component=ActionList1 nonvisual=true: su caja, mas ancha que el icono (28). ROJO contra e109b1cd',
          c is not None and c[2] > 28 and c[1] == 60 and c[0] <= 340 <= c[0] + c[2] - 28, r[:300])
    for clave, ruta in (('VCL', NOVIS), ('FMX', NOVISF)):
        entera = png('p7n%s.png' % clave)
        preview(path=ruta, nonvisual=True, out=entera, inline='false')
        r = preview(path=ruta, component=LARGO, nonvisual=True, out=png('p7r%s.png' % clave), inline='false')
        c, n = rect_de(r), nombre_pintado(entera, 200, 60)
        check('P7d %s: la caja de %s cubre su icono y su nombre tal como se PINTO en la imagen entera (%s). '
              'ROJO contra e109b1cd' % (clave, LARGO, n),
              c is not None and n is not None and c[0] <= n[0] and n[1] < c[0] + c[2] and c[1] == 60 and
              c[0] <= 200 and c[0] + c[2] >= 228 and c[3] > 28, (c, n, r[:300]))
    # 3.6: sin Left/Top se lista y se dibuja en 0,0 (como el IDE); un item de
    # menu (vive DENTRO de su menu) no se lista; nonVisualDrawn dice lo dibujado
    preview(path=SINSITIO, out=png('p7boff.png'), inline='false')
    r = preview(path=SINSITIO, nonvisual=True, out=png('p7b.png'), inline='false')
    j = J(r)
    nv = sorted((x.get('name'), x.get('class')) for x in j.get('nonVisual') or [])
    on, off = pixel_de(png('p7b.png'), 12, 12), pixel_de(png('p7boff.png'), 12, 12)
    check('P7b un no visual SIN Left/Top: listado y dibujado en 0,0; el item de menu no se lista',
          nv == [('MainMenu1', 'TMainMenu'), ('Timer1', 'TTimer')] and j.get('nonVisualDrawn') is True and
          on is not None and off is not None and on != off, (nv, j.get('nonVisualDrawn'), on, off))

    # ------------------------------------------------------------------ P8
    r = preview(path=INVENTADA)
    j = J(r)
    check('P8 una clase que ningun paquete registra: substituted y su nota',
          j.get('substituted') == ['TClaseQueNoExisteEnNingunPaquete'] and
          mc.es(j.get('substitutedNote', ''), 'SN_DESIGNER_SUSTITUIDAS'), r[:500])
    check('P8 ...despues de buscarla en los paquetes del IDE (packages ya no es 0/0)',
          str(j.get('packages', '0/0')).split('/')[0] not in ('', '0'), j.get('packages'))
    # la lista de expertos del renderizador saltaba todo bpl con 'wizard', y con
    # el el paquete de diseno de TJvWizard: el form salia con cajas rosas y la
    # nota decia que el paquete no estaba instalado. Solo donde JVCL lo esta
    if 'JvWizardsDesign' in call('delphi_components', {'filter': 'JvWizardsDesign'}):
        r = preview(path=ASISTENTE)
        j = J(r)
        check('P8b TJvWizard (JvWizardsDesign, wizard en el nombre): registrado, no sustituido',
              not mc.fallo(r) and 'TJvWizard' not in (j.get('substituted') or []), r[:500])
    else:
        mc.imprime('SKIP P8b: JVCL (JvWizardsDesign) no esta instalado en este RAD Studio')

    # ------------------------------------------------------------------ P13
    # lo que el lector se salta, como objetos que guian: componente,
    # propiedad, motivo de TReader y su LINEA (la pone el servidor), y la nota
    # de que el form no abre hasta arreglarlas (David, 7-oct-2026)
    r = preview(path=MALA)
    j = J(r)
    ig = sorted((x.get('component'), x.get('property'), x.get('line'), x.get('reason'))
                for x in j.get('ignored') or [])
    check('P13 VCL: Color = Rojo y Width = abc salen en ignored con su componente, propiedad, motivo y linea',
          [x[:3] for x in ig] == [('Button1', 'Width', linea_de(MALA, 'Width = abc')),
                                  ('Panel1', 'Color', linea_de(MALA, 'Color = Rojo'))]
          # el motivo es el texto del RTL en el idioma de sus recursos: que lo lleve, no cual
          and all(x[3] for x in ig), (ig, r[:500]))
    check('P13 ...con la nota DSGN-114 (no abrira hasta arreglarlas: set), y el resto dibujado',
          mc.es(j.get('ignoredNote', ''), 'SN_DESIGNER_PREVIEW_IGNORADAS') and j.get('components') == 2, r[:500])
    r = preview(path=MALAF)
    j = J(r)
    ig = [(x.get('component'), x.get('property'), x.get('line')) for x in j.get('ignored') or []]
    check('P13 FMX: un TAlphaColor que su IdentTo no carga (Fill.Color = Rojo), con su linea, y la nota',
          ig == [('RectM', 'Fill.Color', linea_de(MALAF, 'Fill.Color = Rojo'))] and
          mc.es(j.get('ignoredNote', ''), 'SN_DESIGNER_PREVIEW_IGNORADAS'), (ig, r[:500]))

    # ------------------------------------------------------------------ P9
    # lo que se mide es que ESTA llamada no deje ninguno en NUESTRA casa de
    # capturas: la temporal del servidor (2af de la 1.18.2)
    capturas = os.path.join(mc.casa_de_capturas(os.path.join(BASE, 'srv')), '**', 'designer', '*.png')
    antes = set(glob.glob(capturas, recursive=True))
    r = preview(path=PRUEBA)
    j = J(r)
    sueltos = sorted(set(glob.glob(capturas, recursive=True)) - antes)
    check('P9 inline (por defecto): la imagen viaja en la respuesta y su temporal se consume',
          'inlineScale' in j and j.get('consumed') is True and 'screenshot' not in j and
          mc.es(j.get('inlineNote', ''), 'SN_DESIGNER_INLINE_NOTE_FMT') and
          mc.es(j.get('frameNote', ''), 'SN_DESIGNER_FRAME_NOTE'), r[:600])
    # ...y viaja de verdad: el bloque de imagen que ve el agente, no lo que el JSON dice de ella (y mc.texto lo mira en
    # cada respuesta que lo dice)
    fotos = mc.imagenes(srv.call_msg('delphi_designer', {'command': 'preview', 'path': PRUEBA}, 300))
    check('P9 ...en su bloque de imagen: un PNG de 400 de ancho', len(fotos) == 1 and fotos[0][:8] == b'\x89PNG\r\n\x1a\n'
          and int.from_bytes(fotos[0][16:20], 'big') == 400, [f[:24] for f in fotos])
    # 1.20.1: la cola de la nota dice que pasa con EL fichero (con out= decia
    # "Its temp file was consumed" de uno que se quedaba: Hermes lo volvio a
    # pedir por fetch y curl, informe 20261016-234036)
    check('P9 ...y la nota dice que lo consumido es el temporal del servidor, no la imagen (CAPT-016)',
          mc.es(j.get('inlineNote', ''), 'SN_CAPTURE_TEMPORAL_CONSUMIDO') and
          not mc.es(j.get('inlineNote', ''), 'SN_CAPTURE_OUT_SE_QUEDA'), j.get('inlineNote'))
    # 1.20.1: maxwidth es el ancho MAXIMO (la descripcion decia "the width the
    # image is scaled to" y Flash espero que una de 400 subiera a 1280)
    jm = J(preview(path=PRUEBA, maxwidth=1280))
    check('P9 maxwidth mayor que la captura: viaja a su tamano, nunca ampliada (inlineScale 1)',
          jm.get('inlineWidth') == 400 and jm.get('inlineScale') == 1, jm)
    r = preview(path=PRUEBA, out=png('p9out.png'))
    j = J(r)
    check('P9 con out= e inline: la imagen viaja, el fichero se queda y la nota lo dice (CAPT-017, nada de consumido)',
          'inlineScale' in j and os.path.exists(png('p9out.png')) and
          mc.es(j.get('inlineNote', ''), 'SN_DESIGNER_INLINE_NOTE_FMT') and
          mc.es(j.get('inlineNote', ''), 'SN_CAPTURE_OUT_SE_QUEDA') and
          not mc.es(j.get('inlineNote', ''), 'SN_CAPTURE_TEMPORAL_CONSUMIDO'), r[:600])
    # 'antes' no vacio: el glob ve la carpeta de capturas (el de P8 esta ahi);
    # con la ruta mal, los dos conjuntos vacios pasaban (revision de la 1.17.0)
    # la carpeta de capturas del disenador existe (se dibujo en ella): con la
    # ruta mal, un glob vacio pasaria igual. Antes lo probaba la captura que P8
    # dejaba con inline=false; por stdio ya no queda ninguna (2ai)
    carpetas = glob.glob(os.path.join(mc.casa_de_capturas(os.path.join(BASE, 'srv')), '**', 'designer'),
                         recursive=True)
    check('P9 ...y no deja PNG en la carpeta de capturas del diseñador (que el glob ve: existe)',
          bool(carpetas) and not sueltos, (carpetas, sueltos))
    escribe('existente.png', 'contenido de antes', OUT)
    r = preview(path=PRUEBA, out=png('existente.png'), inline='false')
    sellada = glob.glob(os.path.join(JAIL, '**', mc.PAPELERA, '**', 'existente.png*'), recursive=True)
    check('P9 out= sobre un fichero que ya estaba: lo de antes, sellado en la papelera',
          bool(sellada) and mc.png_pixeles(png('existente.png'))[:2] == (400, 200), (r[:200], sellada))

    # ------------------------------------------------------------------ P10
    victima = os.path.join(FUERA, 'colado.png')
    r = preview(path=PRUEBA, state='Edit1.Text=a" --out "' + victima)
    check('P10 una comilla en un valor (colaba otro --out): DSGN-065 y nada se lanza',
          mc.abre(r, 'SR_DESIGNER_VALOR_CON_COMILLAS_FMT') and not os.path.exists(victima),
          (r[:300], os.path.exists(victima)))
    # B7 del revisor del paisaje de la 1.27: y dice CUAL no llega, como TEST-037 (ROJA contra c582da0)
    check('P10 DSGN-065 nombra el caracter que no llega (U+0022)', 'U+0022' in r, r[:300])
    r = preview(path=PRUEBA, style='android')
    check('P10 un estilo de plataforma en una form VCL: DSGN-072',
          mc.abre(r, 'SR_DESIGNER_STYLE_VCL_FMT'), r[:300])
    r = preview(path=PRUEBA, style='estilos\\Carbon.vsf')
    check('P10 un estilo por ruta relativa: DSGN-073 (no se resuelve contra nada)',
          mc.abre(r, 'SR_DESIGNER_STYLE_NOMBRE_FMT'), r[:300])
    escribe('Fuera.vsf', 'no es un estilo', FUERA)
    r = preview(path=PRUEBA, style=os.path.join(FUERA, 'Fuera.vsf'))
    check('P10 un estilo fuera de la jaula: la puerta de lectura', mc.es(r, 'SR_JAIL_FMT'), r[:300])
    r = preview(path=FORM_FUERA)
    check('P10 una form fuera de la jaula: la puerta de lectura', mc.es(r, 'SR_JAIL_FMT'), r[:300])
    r = preview(path=PRUEBA, framework='fmx')
    check('P10 framework que no casa con el fichero: DSGN-074',
          mc.abre(r, 'SR_DESIGNER_FW_NO_CASA_FMT'), r[:300])
    r = preview(path=PRUEBA, out=png('mal.jpg'))
    check('P10 out= con otra extension: la regla de toda captura',
          mc.abre(r, 'SR_CAPTURE_EXT_FMT') and not os.path.exists(png('mal.jpg')), r[:300])
    r = preview(path=PRUEBA, classname='TButton')
    check('P10 un parametro que no va con preview: DSGN-047',
          mc.abre(r, 'SR_DESIGNER_NO_VA_CON_COMANDO_FMT'), r[:300])
    r = call('delphi_designer', {'command': 'tree', 'path': PRUEBA, 'state': 'Edit1.Text=x'})
    check('P10 ...ni los de preview con otro comando', mc.abre(r, 'SR_DESIGNER_NO_VA_CON_COMANDO_FMT'), r[:300])

    # ------------------------------------------------------------------ P12
    # un .vsf del IDE (Redist\styles\vcl): se copia a la jaula, que es donde
    # la bateria sabe que se puede leer
    vsf = sorted(glob.glob(os.path.join(mc.raiz_ide(call), 'Redist', 'styles', 'vcl', '*.vsf')))
    if vsf:
        estilo = shutil.copy(vsf[0], os.path.join(JAIL, 'Estilo.vsf'))
        r = preview(path=PRUEBA, style=estilo, out=png('p12.png'), inline='false')
        check('P12 un .vsf: la form VCL fuera de modo diseno, y STYLE lo dice',
              'not in design mode' in str(J(r).get('style', '')) and os.path.exists(png('p12.png')), r[:400])
        check('P12 ...y el estilo se ve: el fondo ya no es el de la form sin estilo',
              not cerca(pixel_de(png('p12.png'), 380, 10), pixel_de(png('p1.png'), 380, 10), 0),
              (pixel_de(png('p12.png'), 380, 10), pixel_de(png('p1.png'), 380, 10)))
    else:
        print('NOTA P12: no hay ningun .vsf en Redist\\styles\\vcl de este RAD Studio: no se mide el estilo VCL')
finally:
    try:
        srv.mata()
    except Exception:
        pass

# ---------------------------------------------------------------------- P11
EXE2 = mc.copia_exe(os.path.join(BASE, 'srv_sin'), con_render=False)
srv2 = mc.Stdio(EXE2, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='preview_sin', t=120)
try:
    r = srv2.call('delphi_designer', {'command': 'preview', 'path': PRUEBA})
    check('P11 sin los renderizadores junto al exe: DSGN-060 con el nombre del que falta',
          mc.abre(r, 'SR_DESIGNER_SIN_RENDER_FMT') and 'DelphiFormRenderVcl.exe' in r, r[:300])
    # el ANTES del 2ai (revisor): por stdio, inline=false sin out= se niega
    # antes de intentar dibujar - aqui, antes de echar en falta el
    # renderizador (CAPT-012 y no DSGN-060)
    r = srv2.call('delphi_designer', {'command': 'preview', 'path': PRUEBA, 'inline': False})
    check('P11b ...e inline=false sin out= por stdio: CAPT-012 ANTES de intentar dibujar (2ai)',
          mc.abre(r, 'SR_CAPTURE_SIN_SALIDA') and not mc.es(r, 'SR_DESIGNER_SIN_RENDER_FMT'), r[:300])
finally:
    try:
        srv2.mata()
    except Exception:
        pass

print('NOTA el tiempo limite (RENDER-007 / DSGN-062) no se mide aqui: el servidor no deja pedir uno corto; '
      'lo midio la bateria DUnitX del ayudante (rc 3)')
# un hermano .dfm/.pas que sea un ENLACE de fichero (el ayudante no lo lee: FormRender.Comun.EsEnlace) lo mide
# test_render_enlaces_118, que fabrica sus symlinks (C21 del cierre de la 1.28: era una NOTA incondicional)
mc.borra(BASE)
mc.fin('designer preview')
