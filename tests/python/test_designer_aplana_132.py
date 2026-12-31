# -*- coding: utf-8 -*-
"""1.32.0 (P5 del cierre): delphi_designer flatten - una form heredada pasa a ser una form sin ancestro.

Un informe de campo (3-dic-2026): para quitar y rehacer lo que una form hereda, un agente la aplano a mano
(inherited -> object con lo efectivo, y la clase madre en el .pas), porque el disenador niega lo heredado (DSGN-084).
flatten lo hace con los jueces de siempre: el form lo escribe el escritor del IDE cargado con toda su cadena (plano:
todo object, lo efectivo); lo que ese escritor no aplica (los eventos, sin codigo en el ayudante) lo coloca el
servidor en el orden de su escritor (ORDER= de cada componente, protocolo 19); la clase pasa a descender de la base
de la form mas alta de la cadena (la cadena, por el motor) y declara los componentes que heredaba, con sus unidades
en el uses. Un manejador que solo tiene un ancestro se perderia: se niega y se dice cual.

  F1 un manejador del ancestro que la hija no declara: la negativa lo nombra y nada se escribe (ROJO contra la
     1.31: flatten no existe)
  F2 con el manejador declarado en la hija: el form plano - object, sin inherited, lo heredado con lo efectivo
     (Button1.Left de la hija, Edit1.Text del padre) y los eventos de las dos (OnClick del padre y el de la hija),
     cada uno en su sitio del orden del escritor (ROJO)
  F3 la unidad: la clase desciende de TForm, declara Panel1, Button1 y Edit1, y Vcl.ExtCtrls entra en el uses
     (el TPanel solo lo usaba el padre) (ROJO)
  F4 el form plano lo carga el lector del IDE y casa con su clase: lint CLEAN y check-binding sin avisos
  F5 el proyecto compila (dcc es el juez del .pas)
  F6 una form que no hereda: la negativa (nada que aplanar), nada escrito
  F7 (guarda, regla 7) el padre sigue igual: flatten no toca los ficheros de la cadena
  F9 las interfaces de la clase que se quita, dichas en notCarried (V31 de la 1.41)
"""
import os
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.carpeta('designer_aplana_132')
JAIL = os.path.join(BASE, 'jail')
os.makedirs(JAIL)
EXE = mc.copia_exe(os.path.join(BASE, 'srv'), con_render=True, con_conversor=True)
s = mc.Stdio(EXE, mc.entorno({'DELPHI_MCP_ROOTS': JAIL}), nombre='aplana-132', t=300)
P = os.path.join(JAIL, 'p')


def escribe(nombre, texto):
    # como los guarda el IDE: UTF-8 con BOM y CRLF
    with open(os.path.join(P, nombre), 'w', encoding='utf-8-sig', newline='\r\n') as f:
        f.write(texto)


PADRE_PAS = ('unit UPadre;\n\ninterface\n\nuses\n  Winapi.Windows, System.SysUtils, System.Classes, Vcl.Graphics, '
             'Vcl.Controls,\n  Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls;\n\ntype\n  TFPadre = class(TForm)\n'
             '    Panel1: TPanel;\n    Button1: TButton;\n    Edit1: TEdit;\n'
             '    procedure Button1Click(Sender: TObject);\n  private\n  public\n    procedure Saluda; virtual;\n'
             '  end;\n\n'
             # la variable de la form: add-unit pone su Application.CreateForm en el .dpr
             'var\n  FPadre: TFPadre;\n\nimplementation\n\n'
             '{$R *.dfm}\n\nprocedure TFPadre.Button1Click(Sender: TObject);\nbegin\n  Edit1.Text := \'padre\';\nend;\n\n'
             'procedure TFPadre.Saluda;\nbegin\nend;\n\nend.\n')
PADRE_DFM = ("object FPadre: TFPadre\n  Left = 150\n  Top = 90\n  Caption = 'Padre'\n  ClientHeight = 300\n"
             "  ClientWidth = 400\n  Color = clBtnFace\n  Font.Charset = DEFAULT_CHARSET\n  Font.Color = clWindowText\n"
             "  Font.Height = -12\n  Font.Name = 'Segoe UI'\n  Font.Style = []\n  TextHeight = 15\n"
             "  object Panel1: TPanel\n    Left = 8\n    Top = 8\n    Width = 300\n    Height = 80\n    TabOrder = 0\n"
             "    object Button1: TButton\n      Left = 8\n      Top = 8\n      Width = 75\n      Height = 25\n"
             "      Caption = 'Uno'\n      TabOrder = 0\n      OnClick = Button1Click\n    end\n  end\n"
             "  object Edit1: TEdit\n    Left = 8\n    Top = 100\n    Width = 121\n    Height = 23\n    TabOrder = 1\n"
             "    Text = 'Edit1'\n  end\nend\n")


def hija_pas(con_manejador):
    decl = '    procedure Button1Click(Sender: TObject);\n' if con_manejador else ''
    cuerpo = ('procedure TFHija.Button1Click(Sender: TObject);\nbegin\n  Edit1.Text := \'hija\';\nend;\n\n'
              if con_manejador else '')
    return ('unit UHija;\n\ninterface\n\nuses\n  Winapi.Windows, System.SysUtils, System.Classes, Vcl.Graphics, '
            'Vcl.Controls,\n  Vcl.Forms, Vcl.StdCtrls, UPadre;\n\ntype\n  TFHija = class(TFPadre)\n'
            '    Label1: TLabel;\n%s    procedure Label1Click(Sender: TObject);\n  private\n  public\n  end;\n\n'
            'var\n  FHija: TFHija;\n\nimplementation\n\n{$R *.dfm}\n\n%s'
            'procedure TFHija.Label1Click(Sender: TObject);\nbegin\n  Caption := \'x\';\nend;\n\nend.\n'
            % (decl, cuerpo))


HIJA_DFM = ("inherited FHija: TFHija\n  Left = 300\n  Caption = 'Hija'\n  TextHeight = 15\n  inherited Panel1: TPanel\n"
            "    inherited Button1: TButton\n      Left = 100\n    end\n  end\n"
            "  object Label1: TLabel\n    Left = 8\n    Top = 140\n    Width = 34\n    Height = 15\n"
            "    Caption = 'Label1'\n    OnClick = Label1Click\n  end\nend\n")


def bytes_de(*fs):
    return [open(f, 'rb').read() for f in fs]


try:
    listas = mc.espera_tablas(lambda tool, args, t=120: s.call(tool, args, t=t))
    check('fixture: las tablas del disenador estan listas', all(mc.tabla_lista(r) for _, r in listas), str(listas)[:300])
    r = s.call('delphi_create', {'kind': 'project-vcl', 'name': 'P5', 'dir': P}, t=120)
    check('fixture: el proyecto P5', not mc.fallo(r), r[:200])
    DPROJ = os.path.join(P, 'P5.dproj')
    escribe('UPadre.pas', PADRE_PAS)
    escribe('UPadre.dfm', PADRE_DFM)
    escribe('UHija.pas', hija_pas(False))
    escribe('UHija.dfm', HIJA_DFM)
    for u in ('UPadre.pas', 'UHija.pas'):
        r = s.call('delphi_config', {'command': 'add-unit', 'project': DPROJ, 'path': os.path.join(P, u)}, t=120)
        check('fixture: %s en el proyecto' % u, not mc.fallo(r), r[:200])
    HDFM, HPAS = os.path.join(P, 'UHija.dfm'), os.path.join(P, 'UHija.pas')
    PDFM, PPAS = os.path.join(P, 'UPadre.dfm'), os.path.join(P, 'UPadre.pas')
    padre_antes = bytes_de(PDFM, PPAS)

    # F1
    antes = bytes_de(HDFM, HPAS)
    r = s.call('delphi_designer', {'command': 'flatten', 'path': HDFM}, t=300)
    check('F1 un manejador que solo tiene el ancestro: la negativa lo nombra y nada se escribe (ROJO contra la 1.31)',
          mc.abre(r, 'SR_DESIGNER_APLANA_MANEJADORES_FMT') and 'Button1Click' in r and 'TFPadre' in r
          and bytes_de(HDFM, HPAS) == antes, r[:400])

    # F2
    escribe('UHija.pas', hija_pas(True))
    r = s.call('delphi_designer', {'command': 'flatten', 'path': HDFM}, t=300)
    dfm = mc.lee(HDFM)
    L = [l.strip() for l in dfm.splitlines()]

    def bloque(nombre):
        i = next((k for k, l in enumerate(L) if l.startswith('object %s:' % nombre)), -1)
        if i < 0:
            return []
        j = i + 1
        while j < len(L) and not (L[j] == 'end' or L[j].startswith('object ')):
            j += 1
        return L[i + 1:j]

    b1, e1, l1 = bloque('Button1'), bloque('Edit1'), bloque('Label1')
    raiz = L[1:next((k for k, l in enumerate(L) if l.startswith('object ') and k > 0), len(L))]
    check('F2 el form plano: object, sin inherited, lo heredado con lo efectivo (la raiz: el Left de la hija y el Top '
          'del padre, de la cadena; B5 del revisor) y los eventos de las dos en su sitio (ROJO)',
          not mc.fallo(r) and L[0] == 'object FHija: TFHija' and not any(l.startswith('inherited ') for l in L)
          and 'Left = 300' in raiz and 'Top = 90' in raiz
          and "Caption = 'Hija'" in L and 'Left = 100' in b1 and "Caption = 'Uno'" in b1
          and 'OnClick = Button1Click' in b1 and b1.index('TabOrder = 0') < b1.index('OnClick = Button1Click')
          and "Text = 'Edit1'" in e1 and 'OnClick = Label1Click' in l1, (r[:500], dfm))

    # F3
    pas = mc.lee(HPAS)
    jf = mc.como_json(r) or {}
    check('F3 la unidad: desciende de TForm, declara lo heredado y Vcl.ExtCtrls entra en el uses; la respuesta los '
          'nombra sin la sangria de la unidad (ROJO)',
          jf.get('fieldsAdded') == ['Panel1: TPanel;', 'Button1: TButton;', 'Edit1: TEdit;'] and
          # lo que el padre declara ademas (Saluda) se queda atras, y la nota lo explica (el cliente Haiku de la
          # 1.32.0 buscaba la lista que la nota nombraba vacia)
          jf.get('notCarried') == ['TFPadre.Saluda'] and 'notCarried:' in jf.get('note', '') and
          'TFHija = class(TForm)' in pas and 'Panel1: TPanel;' in pas and 'Button1: TButton;' in pas
          and 'Edit1: TEdit;' in pas and 'Vcl.ExtCtrls' in pas.split('implementation')[0]
          and 'Label1: TLabel;' in pas and 'procedure Button1Click(Sender: TObject);' in pas, (r[:400], pas))

    # F4
    rl = s.call('delphi_designer', {'command': 'lint', 'path': HDFM}, t=300)
    rb = s.call('delphi_designer', {'command': 'check-binding', 'path': HDFM}, t=120)
    # (sobre el form YA plano: el de antes tambien carga y casa, y pasaria por casualidad)
    plano = [l.strip() for l in mc.lee(HDFM).splitlines()][:1] == ['object FHija: TFHija']
    check('F4 el lector del IDE carga el form plano y casa con su clase: lint CLEAN y check-binding sin avisos',
          plano and mc.es(rl, 'SN_DESIGNER_LINT_OK_FMT') and not mc.fallo(rb)
          and (mc.como_json(rb) or {}).get('clean') is True,
          (rl[:400], rb[:400]))

    # F5
    r = s.call('delphi_build', {'project': DPROJ, 'platform': 'Win32', 'config': 'Debug'}, 600)
    j = mc.como_json(r) or {}
    check('F5 el proyecto compila con la unidad aplanada (dcc la juzga)',
          # success, no ok: ok es de la llamada y viene true con el build fallido (pasaba por casualidad: la
          # prueba en vivo dio E2003 de un FPadre que el fixture no declaraba)
          plano and 'TFHija = class(TForm)' in mc.lee(HPAS) and j.get('success') is True,
          r[:600])

    # F6
    antes = bytes_de(PDFM, PPAS)
    r = s.call('delphi_designer', {'command': 'flatten', 'path': PDFM}, t=300)
    check('F6 una form que no hereda: la negativa, nada escrito',
          mc.abre(r, 'SR_DESIGNER_APLANA_NO_HEREDA_FMT') and bytes_de(PDFM, PPAS) == antes, r[:300])

    # F7
    check('F7 (guarda) el padre sigue igual: flatten no toca la cadena', bytes_de(PDFM, PPAS) == padre_antes)

    # F8: otra hija, con su manejador y un override de un virtual del padre (fuera del build de F5)
    escribe('UHija2.pas', 'unit UHija2;\n\ninterface\n\nuses\n  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, '
            'UPadre;\n\ntype\n  TFHija2 = class(TFPadre)\n    procedure Button1Click(Sender: TObject);\n  public\n'
            '    procedure Saluda; override;\n  end;\n\nimplementation\n\n{$R *.dfm}\n\n'
            'procedure TFHija2.Button1Click(Sender: TObject);\nbegin\nend;\n\nprocedure TFHija2.Saluda;\nbegin\nend;\n\n'
            'end.\n')
    escribe('UHija2.dfm', "inherited FHija2: TFHija2\n  Caption = 'Hija2'\n  TextHeight = 15\nend\n")
    r = s.call('delphi_config', {'command': 'add-unit', 'project': DPROJ, 'path': os.path.join(P, 'UHija2.pas')},
               t=120)
    r = s.call('delphi_designer', {'command': 'flatten', 'path': os.path.join(P, 'UHija2.dfm')}, t=300)
    nc = (mc.como_json(r) or {}).get('notCarried') or []
    check('F8 un override de un virtual del padre: notCarried lo dice, el compilador lo pedira (B7 del revisor) (ROJO)',
          not mc.fallo(r) and any(x.startswith('TFPadre.Saluda (TFHija2 overrides it') for x in nc), (r[:500], nc))

    # F9 (V31 de la 1.41, informe de campo): las interfaces de la clase que se quita; compila igual, y Supports falla
    # al ejecutar. La que la hija nombra en su lista sigue con ella
    escribe('UPadre3.pas', 'unit UPadre3;\n\ninterface\n\nuses\n  System.Classes, Vcl.Controls, Vcl.Forms;\n\ntype\n'
            '  IUno = interface\n  end;\n\n  IDos = interface\n  end;\n\n  ICon<T, U> = interface\n  end;\n\n'
            '  TFPadre3 = class(TForm, IUno, UPadre3.IDos, ICon<Integer, string>)\n  end;\n\nimplementation\n\n'
            '{$R *.dfm}\n\nend.\n')
    escribe('UPadre3.dfm', "object FPadre3: TFPadre3\n  Caption = 'Padre3'\n  TextHeight = 15\nend\n")
    escribe('UHija3.pas', 'unit UHija3;\n\ninterface\n\nuses\n  System.Classes, Vcl.Controls, Vcl.Forms, UPadre3;\n\n'
            'type\n  TFHija3 = class(TFPadre3, IUno)\n  end;\n\nimplementation\n\n{$R *.dfm}\n\nend.\n')
    escribe('UHija3.dfm', "inherited FHija3: TFHija3\n  Caption = 'Hija3'\n  TextHeight = 15\nend\n")
    for u in ('UPadre3.pas', 'UHija3.pas'):
        r = s.call('delphi_config', {'command': 'add-unit', 'project': DPROJ, 'path': os.path.join(P, u)}, t=120)
    r = s.call('delphi_designer', {'command': 'flatten', 'path': os.path.join(P, 'UHija3.dfm')}, t=300)
    nc = (mc.como_json(r) or {}).get('notCarried') or []
    check('F9 las interfaces de la clase que se quita: notCarried las nombra, menos la que la hija lleva en su lista '
          '(ROJO con la 1.40.0)', not mc.fallo(r) and
          [x.split(' (')[0] for x in nc] == ['TFPadre3: interface UPadre3.IDos', 'TFPadre3: interface ICon'] and
          all('Supports' in x for x in nc), (r[:500], nc))
finally:
    s.cierra()

mc.borra(BASE)
mc.fin('1.32.0: delphi_designer flatten')
