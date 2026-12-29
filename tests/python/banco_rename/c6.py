from c1 import uni
CASOS = []
def caso(n, f, en, nuevo, **k):
    CASOS.append(dict(n=n, f=f, en=en, nuevo=nuevo, fw='VCL', **k))
def prog(usa, cuerpo):
    return 'program P;\n{$APPTYPE CONSOLE}\nuses Vcl.Forms, System.Classes, System.SysUtils, %s;\nbegin\n  Application.Initialize;\n%s\nend.\n' % (usa, cuerpo)
def form(n, cls, base='TForm', campos='', dentro='', usa='', met='', impl='', objs='', raiz='object'):
    pas = 'unit U%s;\n\ninterface\n\nuses System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls%s;\n\ntype\n  %s = class(%s)\n%s  private\n  public\n%s  end;\n\nvar\n  %s: %s;\n\nimplementation\n\n{$R *.dfm}\n\n%s\nend.\n' % (n, usa and ', ' + usa, cls, base, campos, met, n, cls, impl)
    dfm = '%s %s: %s\n  Left = 0\n  Top = 0\n  Caption = \'%s\'\n  ClientHeight = 100\n  ClientWidth = 200\n%send\n' % (raiz, n, cls, n, objs)
    return pas, dfm
def pon(f, carpeta, n, *a, **k):
    p, d = form(n, 'T' + n, *a, **k)
    f['%s/U%s.pas' % (carpeta, n)] = p
    f['%s/U%s.dfm' % (carpeta, n)] = d
F = {'App/P.dpr': prog("UForm2 in 'UForm2.pas' {Form2}, UHija in 'UHija.pas' {Hija}, UOtro in 'UOtro.pas'", '  Application.CreateForm(TForm2, Form2);\n  Application.CreateForm(THija, Hija);\n  Writeln(Form2.Name, #32, Form2.ClassName, #32, Dato, #32, Hija.Button1.Caption);')}
pon(F, 'App', 'Form2', campos='    Button1: TButton;\n    procedure Button1Click(Sender: TObject);\n', met='    Dato: Integer;\n', impl='procedure TForm2.Button1Click(Sender: TObject);\nbegin\n  Dato := 1;\nend;\n', objs="  object Button1: TButton\n    Left = 1\n    Top = 1\n    Caption = 'uno'\n    OnClick = Button1Click\n  end\n")
pon(F, 'App', 'Hija', base='TForm2', usa='UForm2', raiz='inherited', objs="  inherited Button1: TButton\n    Caption = 'dos'\n  end\n")
F['App/UOtro.pas'] = uni('UOtro', 'function Dato: Integer;', 'function Dato: Integer;\nvar\n  C: TFormClass;\nbegin\n  C := TForm2;\n  Form2.Button1Click(nil);\n  Form2.Button1.Click;\n  Result := Form2.Dato + Length(C.ClassName) - Length(Form2.ClassName);\nend;\n', '', 'Vcl.Forms, UForm2')
caso('raiz_variable', F, ('App/UOtro.pas', 'Form2.Button1Click', 'Form2'), 'Vista', ver=1)
caso('raiz_clase', F, ('App/UForm2.pas', 'TForm2 = class', 'TForm2'), 'TVista', ver=1)
caso('form_manejador', F, ('App/UForm2.pas', 'procedure Button1Click', 'Button1Click'), 'AlPulsar')
caso('form_dato', F, ('App/UForm2.pas', 'Dato: Integer', 'Dato'), 'Caption')
caso('form_dato_tag', F, ('App/UForm2.pas', 'Dato: Integer', 'Dato'), 'Tag')
# la variable del form pasa a taparse con un miembro heredado de una base de otra unidad
G = {'App/P.dpr': prog("UForm2 in 'UForm2.pas' {Form2}, UBaseF in 'UBaseF.pas', UOtro in 'UOtro.pas'", '  Application.CreateForm(TForm2, Form2);\n  Writeln(TOtro.Create.Dame);')}
pon(G, 'App', 'Form2')
G['App/UBaseF.pas'] = uni('UBaseF', 'uses Vcl.Forms;\ntype\n  TBaseF = class\n    Vista: TForm;\n    constructor Create;\n  end;', "constructor TBaseF.Create;\nbegin\n  Vista := TForm.CreateNew(nil);\n  Vista.Caption := 'el otro';\nend;\n")
G['App/UOtro.pas'] = uni('UOtro', 'type\n  TOtro = class(TBaseF)\n    function Dame: string;\n  end;', 'function TOtro.Dame: string;\nbegin\n  Result := Form2.Caption;\nend;\n', 'UBaseF', 'UForm2')
caso('raiz_tapada', G, ('App/UForm2.pas', 'Form2: TForm2', 'Form2'), 'Vista', ver=1)
# ...a una variable global de otra unidad posterior en el uses
H = {'App/P.dpr': prog("UForm2 in 'UForm2.pas' {Form2}, UGl in 'UGl.pas', UOtro in 'UOtro.pas'", '  Application.CreateForm(TForm2, Form2);\n  Vista := TForm.CreateNew(nil);\n  Vista.Caption := #111#116#114#111;\n  Writeln(Dame);')}
pon(H, 'App', 'Form2')
H['App/UGl.pas'] = uni('UGl', 'var\n  Vista: TForm;', '', 'Vcl.Forms')
H['App/UOtro.pas'] = uni('UOtro', 'function Dame: string;', 'function Dame: string;\nbegin\n  Result := Form2.Caption;\nend;\n', '', 'UForm2, UGl')
caso('raiz_tapada_global', H, ('App/UForm2.pas', 'Form2: TForm2', 'Form2'), 'Vista', ver=1)
# global de la unidad del form renombrada a una propiedad del form
I = {'App/P.dpr': prog("UForm2 in 'UForm2.pas' {Form2}", '  Application.CreateForm(TForm2, Form2);\n  Form2.Pon;\n  Writeln(Form2.Width, #32, Ancho);'.replace(', #32, Ancho', ''))}
pon(I, 'App', 'Form2', met='    procedure Pon;\n', impl='var\n  Ancho: Integer;\nprocedure TForm2.Pon;\nbegin\n  Ancho := 777;\nend;\n')
caso('global_a_prop_form', I, ('App/UForm2.pas', 'Ancho: Integer', 'Ancho'), 'Width', ver=1)
