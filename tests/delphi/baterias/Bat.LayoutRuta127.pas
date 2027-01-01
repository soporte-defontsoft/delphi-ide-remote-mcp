unit Bat.LayoutRuta127;

{ layout VCL nombra cada caja por su RUTA, la del renderizador (revisor del paisaje de la 1.27, R1).

  El recorrido del texto nombraba cada caja por su nombre a secas y el renderizador por su ruta
  (FrameX1.PanelFrame), y se cruzaban por el nombre: lo sobrescrito dentro de un frame en linea salia dos
  veces, y con un homonimo en el form tomaba SU rectangulo. Medido el 3-nov-2026: el PanelFrame de dentro
  de FrameX1 salia con x=20 y=300, las del PanelFrame del form; boxes es lo que el contrato da para colocar
  el siguiente control.

    L1 lo sobrescrito en el frame sale UNA vez, por su ruta, con el rectangulo del renderizador
    L2 el homonimo del form conserva el suyo
    L3 ninguna caja PanelFrame con padre FrameX1 (la del texto, con el nombre a secas)

  De tests\python\test_layout_ruta_127.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba;

{$TEXTBLOCK LF}

const
  FONT = '''
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Segoe UI'
      Font.Style = []
      TextHeight = 15

    ''';

type
  TLayoutRuta127 = class(TPrueba)
  strict private
    J: string;
    function Guarda(const N: string; const T: string): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TLayoutRuta127.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TLayoutRuta127.Guarda(const N: string; const T: string): string;
begin
  EscribeDos(J + '\' + N, T);
  Result := J + '\' + N;
end;

procedure TLayoutRuta127.Mide;
begin
  J := Base + '\jail';
  CreaCarpeta(J);
  Guarda('UFrameX.pas', '''
    unit UFrameX;
    interface
    uses Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, System.Classes, Vcl.Controls;
    type
      TFrameX = class(TFrame)
        EditFrame: TEdit;
        PanelFrame: TPanel;
      end;
    implementation
    {$R *.dfm}
    end.

    ''');
  Guarda('UFrameX.dfm', '''
    object FrameX: TFrameX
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
      end
      object PanelFrame: TPanel
        Left = 8
        Top = 64
        Width = 280
        Height = 41
        TabOrder = 1
      end
    end

    ''');
  Guarda('UConFrame.pas', '''
    unit UConFrame;
    interface
    uses UFrameX, Vcl.Forms, Vcl.ExtCtrls, System.Classes, Vcl.Controls;
    type
      TFormConFrame = class(TForm)
        FrameX1: TFrameX;
        PanelFrame: TPanel;
      end;
    implementation
    {$R *.dfm}
    end.

    ''');
  var F := Guarda('UConFrame.dfm', '''
    object FormConFrame: TFormConFrame
      Left = 0
      Top = 0
      Caption = 'Con frames'
      ClientHeight = 400
      ClientWidth = 340

    ''' + FONT + '''
      inline FrameX1: TFrameX
        Left = 16
        Top = 32
        Width = 300
        Height = 120
        TabOrder = 0
        inherited PanelFrame: TPanel
          Top = 70
        end
      end
      object PanelFrame: TPanel
        Left = 20
        Top = 300
        Width = 100
        Height = 50
        TabOrder = 1
      end
    end

    ''');
  Arranca(['DELPHI_MCP_ROOTS=' + J], 300);
  var R := Llama('delphi_designer', ['command', 'layout', 'path', F], 240);
  var JLeido := TJson.De(R);
  var Cajas := JLeido['boxes'];
  Check('fixture: las cajas las da el renderizador', JLeido['boxesFrom'].Txt = 'renderer', Copy(R, 1, 300));
  // TODAS las cajas del frame con ese nombre, con ruta o sin ella: antes del arreglo eran dos (la del texto por el nombre a
  // secas y la del renderizador como 'lo que el texto no lista'), y mirar solo la de la ruta pasaba igual (revisor de baterias
  // de la 1.27)
  var EnFrame := LosQue(Cajas.Lista, function(const B: TJson): Boolean
begin
  Result := (B['parent'].Txt = 'FrameX1') and B['name'].Txt.EndsWith('PanelFrame');
end);
  Check('L1 lo sobrescrito en el frame, UNA vez y por su ruta, con el rectangulo del renderizador (dentro del frame)',
    (Length(EnFrame) = 1) and (EnFrame[0]['name'].Txt = 'FrameX1.PanelFrame') and (32 < EnFrame[0]['y'].Num) and
    (EnFrame[0]['y'].Num < 152), Cajas.Txt);
  var DelForm := LosQue(Cajas.Lista, function(const B: TJson): Boolean
begin
  Result := (B['name'].Txt = 'PanelFrame');
end);
  Check('L2 el homonimo del form conserva el suyo', (Length(DelForm) = 1) and (DelForm[0]['y'].Num = 300), Juntos(DelForm));
  Check('L3 ninguna caja PanelFrame con padre FrameX1 (el nombre a secas del texto)',
    LosQue(Cajas.Lista, function(const B: TJson): Boolean
begin
  Result := (B['name'].Txt = 'PanelFrame') and (B['parent'].Txt = 'FrameX1');
end) = nil, Cajas.Txt);
end;

initialization
  Apunta('layout_ruta_127', 'layout VCL nombra cada caja por su ruta 1.27 (R1)', TLayoutRuta127);

end.
