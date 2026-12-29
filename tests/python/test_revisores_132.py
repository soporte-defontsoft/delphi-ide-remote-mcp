# -*- coding: utf-8 -*-
"""1.32.0: lo que encontraron los revisores de la candidata en las ediciones del disenador y de styles, medido.

  R1 (B1) set del Height de un alTop PROPIO de una form heredada: el vecino alClient heredado se realinea y su
     bloque inherited recibe solo lo que cambia, no todo lo del ancestro (Align, Lines.Strings, TabOrder) - K13 lo
     escribia entero con lo plano del juez (ROJO contra la candidata de antes)
  R2 (B3) set del Width de un TButtonGroup: el OnClick de su item se queda (el juez no lo aplica y su escritor
     escribia el item sin el) (ROJO)
  R3 (B8) set items: uno heredado con nil en una referencia que no tiene (nada que quitar) y otro que si cambia: no
     se escribe un bloque inherited vacio del primero (ROJO)
  R3b ...y uno heredado puesto al valor que ya hereda de su ancestro: no cambia nada y no se le escribe bloque (el
     IDE no lo escribe, y ese valor dejaba de llegarle del ancestro; salio al medir R3) (ROJO)
  R4 (B2) set items: el segundo item se carga con lo que dejo el primero (un boton anclado a la derecha de un panel
     que el primero estiro acaba donde lo dejan los dos, no 100 de mas) (ROJO)
  R5 (C2) un Caption de varias lineas que empieza por (: la negativa de cualquier valor de varias lineas (ROJO)
  R6 (B10) props con una lista que lleva un ; entre comillas: no se parte (ROJO)
  R7 (B6) set de una coleccion entera: sus items no salen como lo que el IDE escribio ademas (ROJO)
  R8 (C5) styles insert: las propiedades de la parte nueva en el orden de su escritor, no al reves (ROJO)
"""
import io, os
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('revisores_132')
JAIL = os.path.join(BASE, 'jail')
P = os.path.join(JAIL, 'Forms')
os.makedirs(P)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), con_render=True, con_conversor=True)
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='revisores-132', t=300)

USES = '  System.Classes, Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls'
CABECERA = ("  Left = 0\n  Top = 0\n  Caption = '%s'\n  ClientHeight = 400\n  ClientWidth = 500\n  Color = clBtnFace\n"
            "  Font.Charset = DEFAULT_CHARSET\n  Font.Color = clWindowText\n  Font.Height = -12\n  Font.Name = 'Segoe UI'\n"
            "  Font.Style = []\n  TextHeight = 15\n")


def escribe(nombre, texto):
    io.open(os.path.join(P, nombre), 'w', encoding='utf-8-sig', newline='\r\n').write(texto)


def unidad(nombre, clase, ancestro, cuerpo, usos=USES, impl=''):
    escribe(nombre + '.pas', 'unit %s;\n\ninterface\n\nuses\n%s;\n\ntype\n  %s = class(%s)\n%s  end;\n\nvar\n  %s: %s;\n\n'
            'implementation\n\n{$R *.dfm}\n\n%send.\n' % (nombre, usos, clase, ancestro, cuerpo, clase[1:], clase, impl))


# R1, R3: una base con un alTop, un alClient con lista y un boton; la hija le pone color al memo y un alTop propio
unidad('UBase', 'TFBase', 'TForm', '    Panel1: TPanel;\n    Memo1: TMemo;\n    Button1: TButton;\n')
escribe('UBase.dfm', "object FBase: TFBase\n" + CABECERA % 'Base' +
        "  object Panel1: TPanel\n    Left = 0\n    Top = 0\n    Width = 500\n    Height = 50\n    Align = alTop\n"
        "    TabOrder = 0\n  end\n  object Memo1: TMemo\n    Left = 0\n    Top = 50\n    Width = 500\n    Height = 350\n"
        "    Align = alClient\n    Lines.Strings = (\n      'uno'\n      'dos')\n    TabOrder = 1\n  end\n"
        "  object Button1: TButton\n    Left = 400\n    Top = 360\n    Width = 75\n    Height = 25\n"
        "    Caption = 'Uno'\n    TabOrder = 2\n  end\nend\n")
unidad('UHijo', 'TFHijo', 'TFBase', '    Panel2: TPanel;\n', USES + ', UBase')
escribe('UHijo.dfm', "inherited FHijo: TFHijo\n  Caption = 'Hijo'\n  TextHeight = 15\n"
        "  inherited Memo1: TMemo\n    Top = 90\n    Height = 310\n    Color = clYellow\n  end\n"
        "  object Panel2: TPanel\n    Left = 0\n    Top = 50\n    Width = 500\n    Height = 40\n    Align = alTop\n"
        "    TabOrder = 3\n  end\nend\n")
HIJO = os.path.join(P, 'UHijo.dfm')

# R2: un TButtonGroup con un item que tiene su OnClick
unidad('UGrupo', 'TFGrupo', 'TForm', '    ButtonGroup1: TButtonGroup;\n    procedure BotonA(Sender: TObject);\n',
       USES + ', Vcl.ButtonGroup', 'procedure TFGrupo.BotonA(Sender: TObject);\nbegin\nend;\n\n')
escribe('UGrupo.dfm', "object FGrupo: TFGrupo\n" + CABECERA % 'Grupo' +
        "  object ButtonGroup1: TButtonGroup\n    Left = 8\n    Top = 8\n    Width = 120\n    Height = 200\n"
        "    Items = <\n      item\n        Caption = 'A'\n        OnClick = BotonA\n      end>\n    TabOrder = 0\n  end\nend\n")
GRUPO = os.path.join(P, 'UGrupo.dfm')

# R4-R7: paneles anclados, un memo y una barra de estado
unidad('UVar', 'TFVar', 'TForm', '    PanelA: TPanel;\n    PanelB: TPanel;\n    Button9: TButton;\n    Memo2: TMemo;\n'
       '    StatusBar1: TStatusBar;\n', USES + ', Vcl.ComCtrls')
escribe('UVar.dfm', "object FVar: TFVar\n" + CABECERA % 'Var' +
        "  object PanelA: TPanel\n    Left = 8\n    Top = 8\n    Width = 300\n    Height = 120\n    Caption = 'A'\n"
        "    TabOrder = 0\n    object PanelB: TPanel\n      Left = 10\n      Top = 10\n      Width = 280\n      Height = 80\n"
        "      Anchors = [akLeft, akTop, akRight]\n      TabOrder = 0\n      object Button9: TButton\n        Left = 200\n"
        "        Top = 10\n        Width = 75\n        Height = 25\n        Anchors = [akTop, akRight]\n        Caption = 'B'\n"
        "        TabOrder = 0\n      end\n    end\n  end\n  object Memo2: TMemo\n    Left = 8\n    Top = 150\n    Width = 150\n"
        "    Height = 80\n    TabOrder = 1\n  end\n  object StatusBar1: TStatusBar\n    Left = 0\n    Top = 381\n    Width = 500\n"
        "    Height = 19\n    Panels = <>\n  end\nend\n")
VAR = os.path.join(P, 'UVar.dfm')

ST = os.path.join(JAIL, 'Styles')
os.makedirs(ST)
ESTILO = os.path.join(ST, 'R.style')
io.open(ESTILO, 'w', encoding='utf-8', newline='\r\n').write(
    "object TStyleContainer\n  object TLayout\n    StyleName = 'b'\n    object TRectangle\n      StyleName = 'f'\n"
    "    end\n  end\nend\n")


def d(**kw):
    kw.setdefault('command', 'set')
    return s.call('delphi_designer', kw, t=300)


def lineas(f):
    return [l.strip() for l in mc.lee(f).splitlines()]


def bloque(f, cabecera):
    """Las lineas propias del bloque que abre cabecera (sin las de sus hijos)."""
    L = lineas(f)
    if cabecera not in L:
        return None
    i, prof, res = L.index(cabecera) + 1, 0, []
    while i < len(L):
        l = L[i]
        # un hijo o un item de una coleccion abren un nivel; su end (o end> del ultimo item) lo cierra
        if l.startswith(('object ', 'inherited ', 'inline ')) or l == 'item':
            prof += 1
        elif l in ('end', 'end>'):
            if prof == 0:
                break
            prof -= 1
        elif prof == 0:
            res.append(l)
        i += 1
    return res


try:
    listas = mc.espera_tablas(lambda tool, args, t=120: s.call(tool, args, t=t))
    check('fixture: las tablas del disenador estan listas', all(mc.tabla_lista(r) for _, r in listas), str(listas)[:300])

    # R1
    r = d(path=HIJO, component='Panel2', prop='Height', value='60')
    m = bloque(HIJO, 'inherited Memo1: TMemo') or []
    check('R1 (B1) el vecino heredado realineado recibe solo lo que cambia, no lo del ancestro (ROJO)',
          not mc.fallo(r) and 'Top = 110' in m and 'Height = 290' in m and 'Color = clYellow' in m and not any(x.startswith(('Align', 'Lines.Strings', 'TabOrder',
                                                                                 "'uno'")) for x in m),
          (r[:300], m))

    # R2
    r = d(path=GRUPO, component='ButtonGroup1', prop='Width', value='140')
    t = mc.lee(GRUPO)
    check('R2 (B3) el OnClick del item de la coleccion se queda (ROJO)',
          not mc.fallo(r) and 'OnClick = BotonA' in t and 'Width = 140' in t, (r[:300], t))

    # R3
    r = d(path=HIJO, items=[{'component': 'Button1', 'prop': 'PopupMenu', 'value': 'nil'},
                            {'component': 'Panel2', 'prop': 'Height', 'value': '70'}])
    t = mc.lee(HIJO)
    check('R3 (B8) un item heredado sin nada que quitar no deja un inherited vacio (ROJO)',
          not mc.fallo(r) and 'inherited Button1' not in t and 'Height = 70' in t, (r[:300], t[-700:]))
    r = d(path=HIJO, items=[{'component': 'Button1', 'prop': 'Caption', 'value': "'Uno'"},
                            {'component': 'Panel2', 'prop': 'Height', 'value': '75'}])
    t = mc.lee(HIJO)
    check('R3b un heredado puesto al valor de su ancestro no recibe bloque (ROJO)',
          not mc.fallo(r) and 'inherited Button1' not in t and 'Height = 75' in t, (r[:300], t[-700:]))

    # R4
    r = d(path=VAR, items=[{'component': 'PanelA', 'prop': 'Width', 'value': '400'},
                           {'component': 'PanelB', 'prop': 'Width', 'value': '300'}])
    b9 = bloque(VAR, 'object Button9: TButton') or []
    check('R4 (B2) el segundo item se carga con lo que dejo el primero: Button9 en 220 (200 +100 -80) (ROJO)',
          not mc.fallo(r) and 'Left = 220' in b9, (r[:400], b9))

    # R5
    antes = open(VAR, 'rb').read()
    r = d(path=VAR, component='PanelA', prop='Caption', value='(a\nb)')
    check('R5 (C2) un Caption de varias lineas que empieza por ( se niega y nada se escribe (ROJO)',
          mc.abre(r, 'SR_DESIGNER_SET_VALOR_LINEA') and open(VAR, 'rb').read() == antes, r[:300])

    # R6
    r = d(path=VAR, component='Memo2', props="Lines.Strings=('a;b' 'c');Width=200")
    m2 = bloque(VAR, 'object Memo2: TMemo') or []
    check('R6 (B10) props con una lista que lleva ; entre comillas: no se parte (ROJO)',
          not mc.fallo(r) and "'a;b'" in m2 and 'Width = 200' in m2, (r[:300], m2))

    # R7
    r = d(path=VAR, component='StatusBar1', prop='Panels', value='<\n  item\n    Width = 50\n  end>')
    check('R7 (B6) set de una coleccion entera: sus items no son "lo que el IDE escribio ademas" (ROJO)',
          not mc.fallo(r) and 'Panels[' not in r and 'Panels = <' in lineas(VAR) and 'Width = 50' in lineas(VAR), r[:400])

    # R8
    r = s.call('delphi_styles', {'command': 'insert', 'path': ESTILO, 'style': 'b', 'child': 'f',
                                 'classname': 'TRectangle', 'name': 'r', 'props': 'Align=Top;Fill.Color=xFF112233'},
               t=300)
    L = lineas(ESTILO)
    ia = next((i for i, l in enumerate(L) if l.startswith('Align = ')), -1)
    ifl = next((i for i, l in enumerate(L) if l.startswith('Fill.Color = ')), -1)
    check('R8 (C5) styles insert: las propiedades en el orden de su escritor (Align antes que Fill), no al reves '
          '(ROJO)', not mc.fallo(r) and 0 <= ia < ifl, (r[:300], L))
finally:
    s.cierra()

mc.borra(BASE)
mc.fin('1.32.0: lo que encontraron los revisores de la candidata, medido')
