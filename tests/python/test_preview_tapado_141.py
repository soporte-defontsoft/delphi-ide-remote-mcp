# -*- coding: utf-8 -*-
r"""1.41: lo que delphi_designer preview ensena de un control tapado, y lo que dice.

Informe de campo del 30-dic-2026: para ver un boton hubo que apartar a mano tres paneles y un componente no visual. (a) Uno
NO visual de una clase que no esta instalada se pintaba como un control, una caja rosa de 185 x 41 encima de lo que hubiera
en su sitio, con nonvisual=false. (b) state=Panel.Visible=False no cambiaba el dibujo: en diseno la VCL pinta lo oculto. (c)
El recorte de un control tapado ensenaba lo de encima sin decirlo; en FMX si se decia.

  V1 VCL, un no visual de una clase que falta: no se pinta, y va en nonVisual con su clase
  V2 ...con nonvisual=true, su icono en su sitio
  V3 control: un CONTROL de una clase que falta, con su tamano: la caja de siempre
  V4 component= de uno tapado entero: DSGN-285, con quien lo tapa y el state que lo ensena
  V5 ese state: el que tapaba no se pinta, y del de debajo ya no se dice nada
  V6 component= de uno en una pagina que no es la activa: DSGN-286, con el ActivePage que lo ensena; y con el, nada
  V6b ...y en una tarjeta de un TCardPanel, que no publica Visible: el state que dice es su ActiveCard, y con el se ve
  V7 controles, sin nota: uno tapado a medias, una imagen con un rotulo encima, el que tapa, y uno de la pagina activa
  V8 una clase de un paquete INSTALADO que no se deja cargar fuera del IDE (TSQLConnection, dbExpress): si sale sustituida,
     packagesNotLoaded dice que paquetes son y por que (V12: decia solo que no estaba instalado)
  F1 FMX, un no visual de una clase que falta: ni se pinta ni se pierde
  F2 FMX, control: un control de una clase que falta, la caja de siempre
  F3 FMX, control: Visible=False por state no se pinta (ya era asi)

Rojo contra la 1.40.0: V1, V2, V4, V5, V6, V8, F1.

Uso:  python tests/python/test_preview_tapado_141.py [exe]
"""
import os
import re
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('preview_tapado_141')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), con_render=True)
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='preview-tapado-141', t=300)
ROSA, ROJO, GRIS = (255, 192, 192), (255, 0, 0), (128, 128, 128)
FONDO = (240, 240, 240)  # el de los dos forms

VCL = """object FormMain: TFormMain
  Left = 0
  Top = 0
  Caption = 'x'
  ClientHeight = 320
  ClientWidth = 620
  object Debajo: TButton
    Left = 20
    Top = 20
    Width = 100
    Height = 30
    Caption = 'Debajo'
    TabOrder = 0
  end
  object Tapa: TPanel
    Left = 10
    Top = 10
    Width = 200
    Height = 100
    Color = clRed
    ParentBackground = False
    TabOrder = 1
    Visible = False
  end
  object Medio: TButton
    Left = 180
    Top = 60
    Width = 100
    Height = 30
    TabOrder = 2
  end
  object MedioTapado: TButton
    Left = 180
    Top = 95
    Width = 100
    Height = 60
    TabOrder = 3
  end
  object TapaMedio: TPanel
    Left = 230
    Top = 90
    Width = 60
    Height = 70
    TabOrder = 4
  end
  object Paginas: TPageControl
    Left = 300
    Top = 10
    Width = 250
    Height = 150
    ActivePage = Una
    TabOrder = 5
    object Una: TTabSheet
      Caption = 'Una'
      object EnUna: TButton
        Left = 20
        Top = 20
        Width = 75
        Height = 25
        TabOrder = 0
      end
    end
    object Dos: TTabSheet
      Caption = 'Dos'
      ImageIndex = 1
      object EnDos: TButton
        Left = 20
        Top = 20
        Width = 75
        Height = 25
        TabOrder = 0
      end
    end
  end
  object Fondo: TImage
    Left = 20
    Top = 200
    Width = 200
    Height = 80
  end
  object Rotulo: TLabel
    Left = 30
    Top = 210
    Width = 150
    Height = 60
    AutoSize = False
    Caption = 'x'
  end
  object Tarjetas: TCardPanel
    Left = 440
    Top = 180
    Width = 150
    Height = 100
    ActiveCard = Carta1
    TabOrder = 6
    object Carta1: TCard
      Left = 1
      Top = 1
      Width = 148
      Height = 98
      CardIndex = 0
      TabOrder = 0
    end
    object Carta2: TCard
      Left = 1
      Top = 1
      Width = 148
      Height = 98
      CardIndex = 1
      TabOrder = 1
      object EnCarta: TButton
        Left = 20
        Top = 20
        Width = 75
        Height = 25
        TabOrder = 0
      end
    end
  end
  object RaroVisual: TControlRaroXyz
    Left = 300
    Top = 200
    Width = 90
    Height = 40
  end
  object Raro: TNoInstaladoXyz
    Items = <
      item
        Width = 3
      end>
    Left = 15
    Top = 160
  end
end
"""
FMX = """object FormMain: TFormMain
  Left = 0
  Top = 0
  Caption = 'x'
  ClientHeight = 320
  ClientWidth = 620
  object Rojo: TRectangle
    Fill.Color = claRed
    Position.X = 20.000000000000000000
    Position.Y = 20.000000000000000000
    Size.Width = 100.000000000000000000
    Size.Height = 50.000000000000000000
    Size.PlatformDefault = False
  end
  object RaroVisual: TControlRaroXyz
    Position.X = 300.000000000000000000
    Position.Y = 200.000000000000000000
    Size.Width = 90.000000000000000000
    Size.Height = 40.000000000000000000
    Size.PlatformDefault = False
  end
  object Raro: TNoInstaladoXyz
    Left = 15
    Top = 160
  end
end
"""


def proyecto(marco, ext, texto, donde=''):
    """Un proyecto nuevo con ese form: su fichero."""
    d = os.path.join(JAIL, donde or marco)
    r = s.call('delphi_create', {'kind': 'project-' + marco, 'name': 'App', 'dir': d})
    f = os.path.join(d, 'UMain' + ext)
    check('fixture: el proyecto %s nace' % marco, not mc.fallo(r) and os.path.isfile(f), r[:300])
    with open(f, 'w', encoding='ascii', newline='') as h:
        h.write(texto.replace('\n', '\r\n'))
    return f


def preview(form, nombre, **mas):
    """(la respuesta, su pixel(x, y)); sin imagen, un pixel que no es de ningun color."""
    out = os.path.join(JAIL, nombre + '.png')
    r = s.call('delphi_designer', dict(mas, command='preview', path=form, out=out, inline=False), t=300)
    if not os.path.exists(out):
        return mc.como_json(r) or {'error': r}, lambda x, y: (-1, -1, -1)
    return mc.como_json(r) or {}, mc.png_pixeles(out)[2]


def nota(form, componente, **mas):
    j, px = preview(form, 'n_' + componente, component=componente, **mas)
    return str(j.get('componentNote') or '') if px(0, 0) != (-1, -1, -1) else 'SIN IMAGEN: %s' % str(j)[:300]


def los_no_visuales(j):
    return [(x.get('name'), x.get('class')) for x in j.get('nonVisual') or []]


try:
    F = proyecto('vcl', '.dfm', VCL)
    j, px = preview(F, 'entero')
    check('V1 vcl, un no visual de una clase que falta: no se pinta, y va en nonVisual con su clase',
          px(100, 185) not in (ROSA, (-1, -1, -1)) and px(60, 170) != ROSA and
          los_no_visuales(j) == [('Raro', 'TNoInstaladoXyz')], (px(100, 185), px(60, 170), los_no_visuales(j)))
    check('V3 control: un control de una clase que falta, con su tamano: la caja de siempre', px(305, 205) == ROSA, px(305, 205))
    check('V5 (antes) el panel oculto se pinta, como en el disenador', px(60, 100) == ROJO, px(60, 100))
    j, px = preview(F, 'iconos', nonvisual=True)
    check('V2 ...con nonvisual=true, su icono en su sitio', px(15, 160) == GRIS and px(100, 185) != ROSA, (px(15, 160), px(100, 185)))
    n = nota(F, 'Debajo')
    check('V4 component= de uno tapado entero: DSGN-285, con quien lo tapa y el state que lo ensena',
          mc.abre(n, 'SN_DSGN_PREVIEW_TAPADO_VCL_FMT') and 'Tapa is painted' in n and 'state=Tapa.Visible=False' in n, n)
    j, px = preview(F, 'sin_tapa', state='Tapa.Visible=False')
    check('V5 state=Tapa.Visible=False: ya no se pinta, se ve el fondo', px(60, 100) == FONDO, (px(60, 100), str(j)[:200]))
    n = nota(F, 'Debajo', state='Tapa.Visible=False')
    check('V5 ...y del de debajo ya no hay nada que decir', n == '', n)
    n = nota(F, 'EnDos')
    check('V6 uno en una pagina que no es la activa: DSGN-286, con el ActivePage que lo ensena',
          mc.abre(n, 'SN_DSGN_PREVIEW_NO_SE_PINTA_FMT') and 'state=Paginas.ActivePage=Dos' in n, n)
    n = nota(F, 'EnDos', state='Paginas.ActivePage=Dos')
    check('V6 ...y con el, nada', n == '', n)
    n = nota(F, 'EnCarta')
    dice = n.partition('state=')[2].split(' ')[0]
    check('V6b uno en una tarjeta que no es la activa: DSGN-286, con el ActiveCard que lo ensena',
          mc.abre(n, 'SN_DSGN_PREVIEW_NO_SE_PINTA_FMT') and dice == 'Tarjetas.ActiveCard=Carta2', n)
    n = nota(F, 'EnCarta', state=dice)
    check('V6b ...y con el, nada', n == '', n)
    dichas = [nota(F, c) for c in ('MedioTapado', 'Medio', 'Fondo', 'Tapa', 'EnUna')]
    check('V7 controles sin nota: tapado a medias, encima de otro, una imagen con un rotulo, el que tapa, el de la pagina activa',
          dichas == [''] * 5, dichas)
    H = proyecto('vcl', '.dfm', "object FormMain: TFormMain\n  object Con: TSQLConnection\n    Left = 8\n    Top = 8\n  end\nend\n", 'dbx')
    j = preview(H, 'dbx')[0]
    fallidos = [str(x) for x in j.get('packagesNotLoaded') or []]
    check('V8 una clase de un paquete instalado que no carga fuera del IDE: o no sale sustituida, o se dice que paquetes son',
          j.get('components') == 1 and (not j.get('substituted') or
          any(re.match(r'(?i)dcldb\w*\.bpl: \w+', x) for x in fallidos) and
          mc.es(str(j.get('packagesNotLoadedNote')), 'SN_DESIGNER_PAQUETES_FALLIDOS')), str(j)[:900])

    G = proyecto('fmx', '.fmx', FMX)
    j, px = preview(G, 'fmx')
    check('F1 fmx, un no visual de una clase que falta: no se pinta, y va en nonVisual con su clase',
          px(30, 170) not in (ROSA, (-1, -1, -1)) and los_no_visuales(j) == [('Raro', 'TNoInstaladoXyz')],
          (px(30, 170), los_no_visuales(j)))
    check('F2 fmx, control: un control de una clase que falta: la caja de siempre', px(305, 205) == ROSA, px(305, 205))
    check('F3 (antes) el rectangulo rojo', px(60, 40) == ROJO, px(60, 40))
    j, px = preview(G, 'fmx_sin', state='Rojo.Visible=False')
    check('F3 fmx, control: Visible=False por state: no se pinta, se ve el fondo', px(60, 40) == FONDO, px(60, 40))
finally:
    s.cierra()
mc.fin('preview tapado 1.41')
