"""1.37.0: lo del disenador que encontro la pasada del paisaje sobre todo src (cierre-1-37-0 del vault), medido el
22-dic-2026 y rojo contra la 1.36.2.

  B1  un evento de un subobjeto (EditLabel.OnClick) es un evento: check-binding ve el que no tiene metodo, y renombrar el
      componente cambia tambien esa linea (se quedaba con el nombre viejo y el form no cargaba)
  B10 un evento DENTRO de un frame en linea sin su metodo: check-binding lo dice (decia clean)
  B2  dos frames heredados con el mismo Edit1: no es un nombre repetido; un repetido de verdad si
  B3  tree nombra lo de dentro de un frame heredado con su ruta (Frame11.Edit1), como get y set
  B4  set en la raiz de una vista FMX (Unit.LgXhdpiPh.fmx): como en su maestro (decia DSGN-082)
  B5  el .dfm de un modulo de datos FMX: to-binary y to-text (decia "a .fmx is always text")

Usage:  python tests/python/test_paisaje_137_forms.py [path-to-DelphiLspMcp.exe]
"""
import os, re
import mcp_cliente as mc
from mcp_cliente import check

BASE = mc.larga(mc.carpeta('paisaje_137_forms'))
J = os.path.join(BASE, 'jail')
os.makedirs(J)
s = mc.Stdio(mc.copia_exe(os.path.join(BASE, 'srv'), con_conversor=True, con_render=True),
             mc.entorno({'DELPHI_MCP_ROOTS': J}), nombre='paisaje-137-forms', t=600)


def w(nombre, texto):
    f = os.path.join(J, nombre)
    mc.escribe_bytes(f, texto.replace('\n', '\r\n').encode('utf-8'))
    return f


def unidad(nombre, usos, clase, dentro='', cuerpo='', rec='{$R *.dfm}'):
    return w(nombre + '.pas', 'unit %s;\ninterface\nuses %s;\ntype\n  %s\n%s  end;\nimplementation\n%s\n%send.\n'
             % (nombre, usos, clase, dentro, rec, cuerpo))


def d(orden, f, **k):
    return s.call('delphi_designer', dict(command=orden, path=f, **k), t=300)


def limpio(r):
    return (mc.como_json(r) or {}).get('clean')


VCL = 'System.Classes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls'
try:
    # B1
    f = w('U1.dfm', 'object Form1: TForm1\n  Left = 0\n  object Button1: TButton\n    Left = 8\n    OnClick = Button1Click\n  end\n'
          '  object LE: TLabeledEdit\n    Left = 8\n    EditLabel.OnClick = Button1Click\n    EditLabel.OnDblClick = NoExiste\n  end\nend\n')
    unidad('U1', VCL, 'TForm1 = class(TForm)', '    Button1: TButton;\n    LE: TLabeledEdit;\n    procedure Button1Click(Sender: TObject);\n',
           "procedure TForm1.Button1Click(Sender: TObject);\nbegin\n  Caption := 'x';\nend;\n")
    r = d('check-binding', f)
    check('B1 EditLabel.OnDblClick sin metodo: check-binding lo nombra (ROJO: clean)', limpio(r) is False and 'NoExiste' in r, r[:400])
    r = d('set', f, component='Button1', prop='Name', value='BtnOk')
    t = mc.lee(f)
    check('B1 renombrar Button1: EditLabel.OnClick sigue al metodo renombrado (ROJO: se quedaba en Button1Click)',
          not mc.fallo(r) and t.count('= BtnOkClick') == 2 and 'Button1Click' not in t, (r[:300], t))

    # B10
    unidad('UF', VCL, 'TFrame1 = class(TFrame)', '    Edit1: TEdit;\n    Button1: TButton;\n')
    w('UF.dfm', 'object Frame1: TFrame1\n  Left = 0\n  Width = 200\n  Height = 100\n  object Edit1: TEdit\n    Left = 8\n  end\n'
      '  object Button1: TButton\n    Left = 8\n    Top = 30\n  end\nend\n')
    F2 = ('object Form2: TForm2\n  Left = 0\n  inline Frame11: TFrame1\n    Left = 8\n    inherited Button1: TButton\n'
          '      OnClick = Frame11Button1Click\n    end\n  end\nend\n')
    f = w('U2.dfm', F2)
    unidad('U2', VCL + ', UF', 'TForm2 = class(TForm)', '    Frame11: TFrame1;\n')
    r = d('check-binding', f)
    check('B10 un evento dentro de un frame sin su metodo: check-binding lo nombra (ROJO: clean)',
          limpio(r) is False and 'Frame11Button1Click' in r, r[:400])
    unidad('U2', VCL + ', UF', 'TForm2 = class(TForm)', '    Frame11: TFrame1;\n    procedure Frame11Button1Click(Sender: TObject);\n',
           'procedure TForm2.Frame11Button1Click(Sender: TObject);\nbegin\nend;\n')
    r = d('check-binding', f)
    check('B10 control: con su metodo en el form, clean', limpio(r) is True, r[:500])

    w('U2.dfm', F2.replace('= Frame11Button1Click', '= nil'))
    r = d('check-binding', f)
    check('B10 control: un evento quitado (OnClick = nil, como lo escribe el IDE) no es un metodo que falte',
          limpio(r) is True, r[:500])

    # B2 y B3
    w('U3.dfm', 'object Form3: TForm3\n  Left = 0\n  ClientHeight = 300\n  ClientWidth = 400\n  inline Frame11: TFrame1\n    Left = 8\n  end\n'
      '  inline Frame12: TFrame1\n    Left = 8\n    Top = 120\n  end\nend\n')
    unidad('U3', VCL + ', UF', 'TForm3 = class(TForm)', '    Frame11: TFrame1;\n    Frame12: TFrame1;\n')
    f = w('U4.dfm', 'inherited Form4: TForm4\n  inherited Frame11: TFrame1\n    inherited Edit1: TEdit\n      Left = 20\n    end\n  end\n'
          '  inherited Frame12: TFrame1\n    inherited Edit1: TEdit\n      Left = 30\n    end\n  end\nend\n')
    unidad('U4', VCL + ', U3', 'TForm4 = class(TForm3)')
    r = d('check-binding', f)
    check('B2 el Edit1 de dos frames heredados no es un nombre repetido (ROJO: duplicateNames, clean false)',
          limpio(r) is True and 'EComponentError' not in r and not mc.como_json(r).get('duplicateNames'), r[:500])
    r = d('tree', f)
    nombres = re.findall(r'"name":"([^"]+)"', r)
    check('B3 tree: Frame11.Edit1 y Frame12.Edit1, como get y set (ROJO: Edit1 dos veces)',
          'Frame11.Edit1' in nombres and 'Frame12.Edit1' in nombres and 'Edit1' not in nombres, nombres)
    f = w('U5.dfm', 'object Form5: TForm5\n  Left = 0\n  object Edit1: TEdit\n    Left = 8\n  end\n  object Edit1: TEdit\n    Left = 9\n  end\nend\n')
    unidad('U5', VCL, 'TForm5 = class(TForm)', '    Edit1: TEdit;\n')
    r = d('check-binding', f)
    check('B2 control: dos object con un nombre si es un repetido', limpio(r) is False and 'EComponentError' in r, r[:400])
    # ...y un object que repite uno heredado, suelto o dentro de un panel (se perdio al arreglar B2)
    w('U6.dfm', 'object Form6: TForm6\n  Left = 0\n  object Panel1: TPanel\n    Left = 8\n    object Edit1: TEdit\n      Left = 8\n    end\n  end\nend\n')
    unidad('U6', VCL + ', Vcl.ExtCtrls', 'TForm6 = class(TForm)', '    Panel1: TPanel;\n    Edit1: TEdit;\n')
    for n, cuerpo in (('U7', '  inherited Edit1: TEdit\n    Left = 9\n  end\n'),
                      ('U8', '  inherited Panel1: TPanel\n    inherited Edit1: TEdit\n      Left = 9\n    end\n  end\n')):
        f = w(n + '.dfm', 'inherited Form%s: TForm%s\n%s  object Edit1: TEdit\n    Left = 30\n  end\nend\n' % (n[1], n[1], cuerpo))
        unidad(n, VCL + ', Vcl.ExtCtrls, U6', 'TForm%s = class(TForm6)' % n[1])
        r = d('check-binding', f)
        check('B2 %s: un object con el nombre de un heredado del form es un repetido (ROJO contra la segunda candidata)' % n,
              limpio(r) is False and 'EComponentError' in r, r[:400])

    # B4
    w('UV.fmx', 'object FormV: TFormV\n  Left = 0\n  Top = 0\n  ClientHeight = 480\n  ClientWidth = 640\n  DesignerMasterStyle = 0\nend\n')
    v = w('UV.LgXhdpiPh.fmx', 'inherited FormV_LgXhdpiPh: TFormV_LgXhdpiPh\n  ClientHeight = 700\n  DesignerMasterStyle = 2\nend\n')
    unidad('UV', 'System.Classes, FMX.Forms, FMX.Types, FMX.Controls', 'TFormV = class(TForm)', rec='{$R *.fmx}\n{$R *.LgXhdpiPh.fmx ANDROID}')
    r = d('set', v, component='FormV_LgXhdpiPh', prop='Caption', value="'x'")
    check('B4 set en la raiz de una vista FMX: escrito (ROJO: DSGN-082)', not mc.fallo(r) and "Caption = 'x'" in mc.lee(v), r[:400])

    # B5
    f = w('UDM.dfm', 'object DM: TDM\n  Height = 100\n  Width = 100\n  object T: TTimer\n    Left = 8\n    Top = 8\n  end\nend\n')
    unidad('UDM', 'System.Classes, FMX.Types', 'TDM = class(TDataModule)', '    T: TTimer;\n', rec="{%CLASSGROUP 'FMX.Controls.TControl'}\n{$R *.dfm}")
    r = d('to-binary', f)
    binario = open(f, 'rb').read()[:1] == b'\xff'
    r2 = d('to-text', f)
    check('B5 el .dfm de un modulo de datos FMX: a binario y de vuelta a texto (ROJO: DSGN-013)',
          not mc.fallo(r) and binario and not mc.fallo(r2) and mc.lee(f).startswith('object DM: TDM'), (r[:250], binario, r2[:250]))
finally:
    s.cierra()

mc.borra(BASE)
mc.fin('1.37.0: el disenador, de la pasada del paisaje sobre todo src')
