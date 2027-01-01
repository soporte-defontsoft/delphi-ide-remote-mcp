unit Bat.Paisaje137Forms;

{ 1.37.0: lo del disenador que encontro la pasada del paisaje sobre todo src (cierre-1-37-0 del vault), medido el
  22-dic-2026 y rojo contra la 1.36.2.

    B1  un evento de un subobjeto (EditLabel.OnClick) es un evento: check-binding ve el que no tiene metodo, y renombrar el
        componente cambia tambien esa linea (se quedaba con el nombre viejo y el form no cargaba)
    B10 un evento DENTRO de un frame en linea sin su metodo: check-binding lo dice (decia clean)
    B2  dos frames heredados con el mismo Edit1: no es un nombre repetido; un repetido de verdad si
    B3  tree nombra lo de dentro de un frame heredado con su ruta (Frame11.Edit1), como get y set
    B4  set en la raiz de una vista FMX (Unit.LgXhdpiPh.fmx): como en su maestro (decia DSGN-082)
    B5  el .dfm de un modulo de datos FMX: to-binary y to-text (decia "a .fmx is always text")

  De tests\python\test_paisaje_137_forms.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba;

{$TEXTBLOCK LF}

const
  VCL = 'System.Classes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls';

type
  TPaisaje137Forms = class(TPrueba)
  strict private
    J: string;
    function W(const Nombre: string; const ElTexto: string): string;
    function Unidad(const Nombre: string; const Usos: string; const Clase: string; const Dentro: string = ''; const Cuerpo: string = ''; const Rec: string = '{$R *.dfm}'): string;
    function D(const Orden: string; const F: string; const K: array of const): string;
    function Limpio(const R: string): TJson;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TPaisaje137Forms.Ayudantes: TArray<string>;
begin
  Result := [CONVERSOR] + RENDERIZADORES;
end;

function TPaisaje137Forms.W(const Nombre: string; const ElTexto: string): string;
begin
  var F := J + '\' + Nombre;
  EscribeCrudo(F, AUtf8(ElTexto.Replace(#10, #13#10)));
  Result := F;
end;

function TPaisaje137Forms.Unidad(const Nombre: string; const Usos: string; const Clase: string; const Dentro: string = ''; const Cuerpo: string = ''; const Rec: string = '{$R *.dfm}'): string;
begin
  Result := W(Nombre + '.pas', Format('unit %s;'#10'interface'#10'uses %s;'#10'type'#10'  %s'#10'%s  ' +
      'end;'#10'implementation'#10'%s'#10'%send.'#10, [Nombre, Usos, Clase, Dentro, Rec, Cuerpo]));
end;

function TPaisaje137Forms.D(const Orden: string; const F: string; const K: array of const): string;
begin
  Result := Llama('delphi_designer', Une(['command', Orden, 'path', F], K), 300);
end;

function TPaisaje137Forms.Limpio(const R: string): TJson;
begin
  Result := TJson.De(R)['clean'];
end;

procedure TPaisaje137Forms.Mide;
begin
  var LA_BASE := Larga(Base);
  J := LA_BASE + '\jail';
  CreaCarpeta(J);
  Arranca(['DELPHI_MCP_ROOTS=' + J], 600);
  // B1
  var F := W('U1.dfm', '''
    object Form1: TForm1
      Left = 0
      object Button1: TButton
        Left = 8
        OnClick = Button1Click
      end
      object LE: TLabeledEdit
        Left = 8
        EditLabel.OnClick = Button1Click
        EditLabel.OnDblClick = NoExiste
      end
    end

    ''');
  Unidad('U1', VCL, 'TForm1 = class(TForm)', '''
        Button1: TButton;
        LE: TLabeledEdit;
        procedure Button1Click(Sender: TObject);

    ''', '''
    procedure TForm1.Button1Click(Sender: TObject);
    begin
      Caption := 'x';
    end;

    ''');
  var R := D('check-binding', F, []);
  Check('B1 EditLabel.OnDblClick sin metodo: check-binding lo nombra (ROJO: clean)', Limpio(R).No and
    R.Contains('NoExiste'), Copy(R, 1, 400));
  R := D('set', F, ['component', 'Button1', 'prop', 'Name', 'value', 'BtnOk']);
  var T := TalCual(F);
  Check('B1 renombrar Button1: EditLabel.OnClick sigue al metodo renombrado (ROJO: se quedaba en Button1Click)',
    not Fallo(R) and (Veces('= BtnOkClick', T) = 2) and not T.Contains('Button1Click'), Dice([Copy(R, 1, 300), T]));
  // B10
  Unidad('UF', VCL, 'TFrame1 = class(TFrame)', '    Edit1: TEdit;'#10'    Button1: TButton;'#10);
  W('UF.dfm', '''
    object Frame1: TFrame1
      Left = 0
      Width = 200
      Height = 100
      object Edit1: TEdit
        Left = 8
      end
      object Button1: TButton
        Left = 8
        Top = 30
      end
    end

    ''');
  var F2 := '''
    object Form2: TForm2
      Left = 0
      inline Frame11: TFrame1
        Left = 8
        inherited Button1: TButton
          OnClick = Frame11Button1Click
        end
      end
    end

    ''';
  F := W('U2.dfm', F2);
  Unidad('U2', VCL + ', UF', 'TForm2 = class(TForm)', '    Frame11: TFrame1;'#10);
  R := D('check-binding', F, []);
  Check('B10 un evento dentro de un frame sin su metodo: check-binding lo nombra (ROJO: clean)', Limpio(R).No and
    R.Contains('Frame11Button1Click'), Copy(R, 1, 400));
  Unidad('U2', VCL + ', UF', 'TForm2 = class(TForm)', '    Frame11: TFrame1;'#10'    procedure Frame11Button1Click(Sender: TObject);'#10, '''
    procedure TForm2.Frame11Button1Click(Sender: TObject);
    begin
    end;

    ''');
  R := D('check-binding', F, []);
  Check('B10 control: con su metodo en el form, clean', Limpio(R).Si, Copy(R, 1, 500));
  W('U2.dfm', F2.Replace('= Frame11Button1Click', '= nil'));
  R := D('check-binding', F, []);
  Check('B10 control: un evento quitado (OnClick = nil, como lo escribe el IDE) no es un metodo que falte', Limpio(R).Si,
    Copy(R, 1, 500));
  // B2 y B3
  W('U3.dfm', '''
    object Form3: TForm3
      Left = 0
      ClientHeight = 300
      ClientWidth = 400
      inline Frame11: TFrame1
        Left = 8
      end
      inline Frame12: TFrame1
        Left = 8
        Top = 120
      end
    end

    ''');
  Unidad('U3', VCL + ', UF', 'TForm3 = class(TForm)', '    Frame11: TFrame1;'#10'    Frame12: TFrame1;'#10);
  F := W('U4.dfm', '''
    inherited Form4: TForm4
      inherited Frame11: TFrame1
        inherited Edit1: TEdit
          Left = 20
        end
      end
      inherited Frame12: TFrame1
        inherited Edit1: TEdit
          Left = 30
        end
      end
    end

    ''');
  Unidad('U4', VCL + ', U3', 'TForm4 = class(TForm3)');
  R := D('check-binding', F, []);
  Check('B2 el Edit1 de dos frames heredados no es un nombre repetido (ROJO: duplicateNames, clean false)', Limpio(R).Si and
    not R.Contains('EComponentError') and not (TJson.De(R)['duplicateNames'].Algo), Copy(R, 1, 500));
  R := D('tree', F, []);
  var LosNombres := Todas(R, '"name":"([^"]+)"');
  Check('B3 tree: Frame11.Edit1 y Frame12.Edit1, como get y set (ROJO: Edit1 dos veces)',
    MatchStr('Frame11.Edit1', LosNombres) and MatchStr('Frame12.Edit1', LosNombres) and not MatchStr('Edit1', LosNombres),
    Junta(LosNombres));
  F := W('U5.dfm', '''
    object Form5: TForm5
      Left = 0
      object Edit1: TEdit
        Left = 8
      end
      object Edit1: TEdit
        Left = 9
      end
    end

    ''');
  Unidad('U5', VCL, 'TForm5 = class(TForm)', '    Edit1: TEdit;'#10);
  R := D('check-binding', F, []);
  Check('B2 control: dos object con un nombre si es un repetido', Limpio(R).No and R.Contains('EComponentError'),
    Copy(R, 1, 400));
  // ...y un object que repite uno heredado, suelto o dentro de un panel (se perdio al arreglar B2)
  W('U6.dfm', '''
    object Form6: TForm6
      Left = 0
      object Panel1: TPanel
        Left = 8
        object Edit1: TEdit
          Left = 8
        end
      end
    end

    ''');
  Unidad('U6', VCL + ', Vcl.ExtCtrls', 'TForm6 = class(TForm)', '    Panel1: TPanel;'#10'    Edit1: TEdit;'#10);
  var Filas1: TArray<TArray<string>> := [
    ['U7', '''
      inherited Edit1: TEdit
        Left = 9
      end

    '''],
    ['U8', '''
      inherited Panel1: TPanel
        inherited Edit1: TEdit
          Left = 9
        end
      end

    ''']];
  for var Fila in Filas1 do
  begin
    var N := Fila[0];
    var Cuerpo := Fila[1];
    F := W(N + '.dfm', Format('inherited Form%s: TForm%s'#10'%s  object Edit1: TEdit'#10'    Left = 30'#10'  end'#10'end'#10,
      [Copy(N, 2, 1), Copy(N, 2, 1), Cuerpo]));
    Unidad(N, VCL + ', Vcl.ExtCtrls, U6', Format('TForm%s = class(TForm6)', [Copy(N, 2, 1)]));
    R := D('check-binding', F, []);
    Check(Format('B2 %s: un object con el nombre de un heredado del form es un repetido (ROJO contra la segunda candidata)',
      [N]), Limpio(R).No and R.Contains('EComponentError'), Copy(R, 1, 400));
  end;
  // B4
  W('UV.fmx', '''
    object FormV: TFormV
      Left = 0
      Top = 0
      ClientHeight = 480
      ClientWidth = 640
      DesignerMasterStyle = 0
    end

    ''');
  var V := W('UV.LgXhdpiPh.fmx', '''
    inherited FormV_LgXhdpiPh: TFormV_LgXhdpiPh
      ClientHeight = 700
      DesignerMasterStyle = 2
    end

    ''');
  Unidad('UV', 'System.Classes, FMX.Forms, FMX.Types, FMX.Controls', 'TFormV = class(TForm)', '', '',
    '{$R *.fmx}'#10'{$R *.LgXhdpiPh.fmx ANDROID}');
  R := D('set', V, ['component', 'FormV_LgXhdpiPh', 'prop', 'Caption', 'value', '''x''']);
  Check('B4 set en la raiz de una vista FMX: escrito (ROJO: DSGN-082)', not Fallo(R) and
    TalCual(V).Contains('Caption = ''x'''), Copy(R, 1, 400));
  // B5
  F := W('UDM.dfm', '''
    object DM: TDM
      Height = 100
      Width = 100
      object T: TTimer
        Left = 8
        Top = 8
      end
    end

    ''');
  Unidad('UDM', 'System.Classes, FMX.Types', 'TDM = class(TDataModule)', '    T: TTimer;'#10, '',
    '{%CLASSGROUP ''FMX.Controls.TControl''}'#10'{$R *.dfm}');
  R := D('to-binary', F, []);
  var Binario := (Copy(Crudo(F), 1, 1) = 'ÿ');
  var R2 := D('to-text', F, []);
  Check('B5 el .dfm de un modulo de datos FMX: a binario y de vuelta a texto (ROJO: DSGN-013)', not Fallo(R) and Binario and
    not Fallo(R2) and TalCual(F).StartsWith('object DM: TDM'), Dice([Copy(R, 1, 250), Binario, Copy(R2, 1, 250)]));
end;

initialization
  Apunta('paisaje_137_forms', '1.37.0: el disenador, de la pasada del paisaje sobre todo src', TPaisaje137Forms);

end.
