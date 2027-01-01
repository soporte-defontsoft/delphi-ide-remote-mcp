unit Bat.DesignerPreview;

{ delphi_designer command=preview (1.17.0, RenderForm): un PNG de lo que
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

  De tests\python\test_designer_preview.py. }

interface

implementation

uses
  Bat.Maquina, Vcl.Graphics, System.Types, Winapi.Windows, System.SysUtils, Lsp.Papelera, Bat.Ide, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts, FormRender.Textos;

{$TEXTBLOCK LF}

const
  FONT = '''
      Color = clBtnFace
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clWindowText
      Font.Height = -12
      Font.Name = 'Segoe UI'
      Font.Style = []
      PixelsPerInch = 96
      TextHeight = 15

    ''';
  LA_LARGO = 'ActionListConNombreLargo1';

type
  TDesignerPreview = class(TPrueba)
  strict private
    OUT_: string;
    function Guarda(const Nombre: string; const ElTexto: string; Dir: string = ''): string;
    function J(const T: string): TJson;
    function LineaDe(const Ruta: string; const ElTexto: string): Integer;
    function Png(const Nombre: string): string;
    function Preview(const Kw: array of const): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TDesignerPreview.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TDesignerPreview.Guarda(const Nombre: string; const ElTexto: string; Dir: string = ''): string;
begin
  if Dir = '' then
    Dir := Jaula;
  var Ruta := Dir + '\' + Nombre;
  Escribe(Ruta, Crlf(ElTexto));
  Result := Ruta;
end;

function TDesignerPreview.J(const T: string): TJson;
begin
  try
    Exit(TJson.Cargado(T));
  except
    Exit(TJson.De('{}'));
  end;
end;

{ La linea (1-based) de ruta que es texto, sin su sangria. }
function TDesignerPreview.LineaDe(const Ruta: string; const ElTexto: string): Integer;
begin
  Result := 1;
  for var L in Lineas(TextoUtf8(Ruta)) do
    if L.Trim = ElTexto then
      Exit
    else
      Inc(Result);
  Result := 0;
end;

function TDesignerPreview.Png(const Nombre: string): string;
begin
  Result := OUT_ + '\' + Nombre;
end;

{ componentRect de una respuesta: X, Y, ancho y alto; nil si no la trae. }
function RectDe(const R: string): TArray<Integer>;
begin
  Result := nil;
  var Partes := TJson.De(R)['componentRect'].Txt.Split([',']);
  if Length(Partes) = 4 then
    for var V in Partes do
      Result := Result + [StrToIntDef(V, -1)];
end;

{ (xmin, xmax) de lo PINTADO bajo el icono de un no visual en X,Y (la imagen entera, a 1 pixel por unidad): los pixeles oscuros de la franja de su
  nombre. El juez es lo que pinto el renderizador, no una medida nuestra. (-1, -1) si no hay nada. }
function NombrePintado(const ARuta: string; X, Y: Integer): TPoint;
const
  LADO = 28;
begin
  Result := Point(-1, -1);
  for var P in PixelesOscuros(ARuta) do
    if (P.Y >= Y + LADO) and (P.Y < Y + LADO + 20) and (P.X >= X - 100) and (P.X < X + LADO + 100) then
    begin
      if (Result.X < 0) or (P.X < Result.X) then
        Result.X := P.X;
      if P.X > Result.Y then
        Result.Y := P.X;
    end;
end;

{ Cada uno de una lista de objetos, con esos campos: 'uno|otro'. En orden. }
function ConSusCampos(const ALista: TJson; const ACampos: TArray<string>): string;
begin
  var Todo: TArray<string> := nil;
  for var X in ALista.Lista do
  begin
    var Linea := '';
    for var Campo in ACampos do
      Linea := Linea + X[Campo].Txt + '|';
    Todo := Todo + [Linea];
  end;
  Result := string.Join(' ', Ordena(Todo));
end;

function TDesignerPreview.Preview(const Kw: array of const): string;
begin
  var A := Obj(['command', 'preview']);
  Anade(A, Kw);
  Result := Llama('delphi_designer', A, 180);
end;

procedure TDesignerPreview.Mide;
var
  F: string;
begin
  // se borra AUNQUE la bateria caiga a medias (revision de la 1.17.0)
  var Fuera := Base + '\fuera';
  OUT_ := Jaula + '\out';
  for var D in [Jaula, Fuera, OUT_] do
    CreaCarpeta(D);
  var Prueba := Guarda('Prueba.dfm', '''
    object FormPrueba: TFormPrueba
      Left = 0
      Top = 0
      Caption = 'Prueba'
      ClientHeight = 200
      ClientWidth = 400

    ''' + FONT + '''
      object Label1: TLabel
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

    ''');
  // 3.6 de la 1.18.0 (Hermes, medido): un no visual SIN Left/Top (DesignInfo 0) ni se dibujaba ni se listaba; un item de menu,
  // que vive DENTRO del suyo, no se lista
  var Sinsitio := Guarda('SinSitio.dfm', '''
    object FormSinSitio: TFormSinSitio
      Left = 0
      Top = 0
      Caption = 'Sin sitio'
      ClientHeight = 200
      ClientWidth = 400

    ''' + FONT + '''
      object Timer1: TTimer
      end
      object MainMenu1: TMainMenu
        Left = 300
        Top = 60
        object Archivo1: TMenuItem
          Caption = 'Archivo'
        end
      end
    end

    ''');
  Guarda('UBase.pas', '''
    unit UBase;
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

    ''');
  Guarda('UBase.dfm', '''
    object FormBase: TFormBase
      Left = 0
      Top = 0
      Caption = 'Base'
      ClientHeight = 240
      ClientWidth = 420

    ''' + FONT + '''
      object PanelCabecera: TPanel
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

    ''');
  Guarda('UHija.pas', '''
    unit UHija;
    interface
    uses UBase, Vcl.Forms, Vcl.ExtCtrls, Vcl.StdCtrls, System.Classes, Vcl.Controls;
    type
      TFormHija = class(TFormBase)
        EditHija: TEdit;
      end;
    implementation
    {$R *.dfm}
    end.

    ''');
  var Hija := Guarda('UHija.dfm', '''
    inherited FormHija: TFormHija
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

    ''');
  Guarda('UFrameX.pas', '''
    unit UFrameX;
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

    ''');
  Guarda('UConFrame.pas', '''
    unit UConFrame;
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

    ''');
  var Conframe := Guarda('UConFrame.dfm', '''
    object FormConFrame: TFormConFrame
      Left = 0
      Top = 0
      Caption = 'Con frames'
      ClientHeight = 300
      ClientWidth = 340

    ''' + FONT + '''
      inline FrameX1: TFrameX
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

    ''');
  Guarda('FrameF.pas', '''
    unit FrameF;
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

    ''');
  Guarda('FrameF.fmx', '''
    object FrameF: TFrameF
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

    ''');
  Guarda('ConFrameF.pas', '''
    unit ConFrameF;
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

    ''');
  var Conframef := Guarda('ConFrameF.fmx', '''
    object FormConFrameF: TFormConFrameF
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

    ''');
  // P8b: la clase de un paquete de diseno con 'wizard' en el nombre (JVCL)
  var Asistente := Guarda('Asistente.dfm', '''
    object FormAsistente: TFormAsistente
      Left = 0
      Top = 0
      Caption = 'Asistente'
      ClientHeight = 200
      ClientWidth = 300

    ''' + FONT + '''
      object JvWizard1: TJvWizard
        Left = 0
        Top = 0
        Width = 300
        Height = 200
      end
    end

    ''');
  var Inventada := Guarda('Inventada.dfm', '''
    object FormInventada: TFormInventada
      Left = 0
      Top = 0
      Caption = 'Inventada'
      ClientHeight = 120
      ClientWidth = 300

    ''' + FONT + '''
      object Raro: TClaseQueNoExisteEnNingunPaquete
        Left = 16
        Top = 16
        Width = 200
        Height = 60
      end
    end

    ''');
  // lo que el lector se salta (el Ignore del IDE): un TColor que no es una constante y un Width que no es un numero; y en FMX
  // un TAlphaColor que su IdentTo no carga (David, 7-oct-2026: la red de seguridad de set y lint)
  var Mala := Guarda('Mala.dfm', '''
    object FormMala: TFormMala
      Left = 0
      Top = 0
      Caption = 'Mala'
      ClientHeight = 120
      ClientWidth = 300

    ''' + FONT + '''
      object Panel1: TPanel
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

    ''');
  var Malaf := Guarda('MalaF.fmx', '''
    object FormMalaF: TFormMalaF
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

    ''');
  // 1.20.1: un StyleBook con un item VACIO, lo que dejo Hermes en RetoFMX
  var Sbvacio := Guarda('SBVacio.fmx', '''
    object FormSBVacio: TFormSBVacio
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

    ''');
  var FormFuera := Guarda('Fuera.dfm', TextoUtf8(Prueba), Fuera);
  // R1 (revision del preview, 7-dic-2026): un no visual de nombre largo, solo en su form (su nombre no pisa el de otro), en
  // VCL y en FMX
  var Novis := Guarda('NoVis.dfm', '''
    object FormNoVis: TFormNoVis
      Left = 0
      Top = 0
      Caption = 'NoVis'
      ClientHeight = 200
      ClientWidth = 400

    ''' + FONT + Format('  object %s: TActionList'#10'    Left = 200'#10'    Top = 60'#10'  end'#10'end'#10, [LA_LARGO]));
  var Novisf := Guarda('NoVisF.fmx', Format('object FormNoVisF: TFormNoVisF'#10'  Left = 0'#10'  Top = 0'#10'  Caption ' +
      '= ''NoVisF'''#10'  ClientHeight = 200'#10'  ClientWidth = 400'#10'  FormFactor.Width = 320'#10'  ' +
      'FormFactor.Height = 480'#10'  FormFactor.Devices = [Desktop]'#10'  DesignerMasterStyle = 0'#10'  object %s: ' +
      'TActionList'#10'    Left = 200'#10'    Top = 60'#10'  end'#10'end'#10, [LA_LARGO]));
  // clMoneyGreen = $C0DCC0
  // clYellow
  // TColor 255
  // P3b mira el esquema de delphi_desktop y delphi_adb: se anuncian con un destino declarado (B10 de la 1.28)
  var Srv_: TCliente := Arranca(DestinosDeclarados, 180, '', '', 'preview');
  // P1
  var R := Preview(['path', Prueba, 'out', Png('p1.png'), 'inline', 'false']);
  var JLeido := J(R);
  var Raiz := JLeido['root'];
  Check('P1 la form entera: su raiz, sus componentes y el framework', (Raiz['name'].Txt = 'FormPrueba') and
    (Raiz['kind'].Txt = 'form') and (JLeido['framework'].Txt = 'vcl') and (JLeido['components'].Num = 5), Copy(R, 1, 400));
  Check('P1 una form estandar no carga ningun paquete del IDE (packages 0/0)', (JLeido['packages'].Txt = '0/0') and
    not JLeido.Trae('substituted') and not JLeido.Trae('ignored') and not JLeido.Trae('ignoredNote'), Copy(R, 1, 400));
  var Nv := ConSusCampos(JLeido['nonVisual'], ['name', 'class']);
  Check('P1 nonVisual lista los no visuales SIN dibujarlos (por defecto)',
    (Nv = 'ActionList1|TActionList| Timer1|TTimer|') and JLeido['nonVisualDrawn'].No and
    Es(JLeido['nonVisualNote'].Txt, SN_DESIGNER_NO_VISUALES_OCULTOS), Copy(R, 1, 500));
  Check('P1 fidelity dice como se pinto (window en una sesion con escritorio, print en un servicio)',
    MatchStr(JLeido['fidelity'].Txt, ['window', 'print']) and
    ((JLeido['fidelity'].Txt <> 'print') or Es(JLeido['fidelityNote'].Txt, SN_DESIGNER_FIDELIDAD_PRINT)),
    JLeido['fidelity'].Txt);
  Check('P1 el PNG cae en out= con el tamano del cliente de la form (400x200)', MedidaDelPng(BytesDe(Png('p1.png'))) = '400x200',
    MedidaDelPng(BytesDe(Png('p1.png'))));
  Check('P1 ...y lo PINTADO es la form: el panel con su color (por pixel)', EsColor(Png('p1.png'), 30, 150, clSkyBlue),
    ColorEn(Png('p1.png'), 30, 150));
  // P1u (A28 de la 1.23) un form de TEXTO en UTF-16 o UTF-32 no lo carga el IDE (su disenador: "Invalid stream format", medido
  // el 24-oct-2026): se niega antes de lanzar el renderizador, con la salida. El UTF-16 se dibujaba convertido
  var FU := 'object FormAncha: TForm'#13#10'  Caption = ''código'''#13#10'  ClientHeight = 50'#13#10'  ClientWidth = ' +
      '80'#13#10'end'#13#10;
  var U16 := Jaula + '\FormU16.dfm';
  EscribeCrudo(U16, 'ÿþ' + AUtf16(FU));
  // (variables propias: los checks de P1 que siguen leen r y j de P1)
  var Ru := Preview(['path', U16]);
  var Ju := J(Ru);
  Check('P1u un form UTF-16 se niega antes de lanzar el renderizador (DSGN-122), con la salida', Rechazado(Ru) and
    Abre(Ru, SR_DSGN_FORM_ANCHO_NO_CARGA_FMT) and Ru.Contains('command=to-text'), Copy(Ru, 1, 500));
  var U32 := Jaula + '\FormU32.dfm';
  EscribeCrudo(U32, 'ÿþ'#0#0 + Codifica(FU, 'utf-32-le'));
  Ru := Preview(['path', U32]);
  Check('P1u ...uno UTF-32 tambien (DSGN-122), no con un error de sintaxis', Rechazado(Ru) and
    Abre(Ru, SR_DSGN_FORM_ANCHO_NO_CARGA_FMT), Copy(Ru, 1, 400));
  // (revisor de baterias, 18-oct-2026) "sin la nota" sobre un preview en error pasaba: que se dibuje (su raiz) y no la lleve
  var Ra := J(Preview(['path', Prueba]));
  Check('P1u ...y P1, ANSI, se dibuja y no lleva la nota', Ra['root']['name'].Algo and not Ra.Trae('encodingNote'),
    Copy(Ra.Txt, 1, 300));
  Check('P1 el frame de una imagen sin recorte empieza en 0,0', JLeido['frame'].Txt = '400x200@400x200+0+0',
    JLeido['frame'].Txt);
  // P2
  R := Preview(['path', Prueba, 'component', 'Panel1', 'out', Png('p2.png'), 'inline', 'false']);
  JLeido := J(R);
  Check('P2 component: componentRect en coordenadas de la form y el frame con su origen',
    (JLeido['componentRect'].Txt = '16,140,344,41') and (JLeido['frame'].Txt = '344x41@344x41+16+140') and
    (JLeido['croppedFrom'].Txt = '400x200'), Copy(R, 1, 500));
  Check('P2 ...el PNG es el del componente, recortado por el servidor, y del color del panel',
    (MedidaDelPng(BytesDe(Png('p2.png'))) = '344x41') and EsColor(Png('p2.png'), 10, 10, clSkyBlue),
    Dice([MedidaDelPng(BytesDe(Png('p2.png'))), ColorEn(Png('p2.png'), 10, 10)]));
  R := Preview(['path', Prueba, 'component', 'NoHayTal']);
  Check('P2 un componente que no esta: DSGN-066, sin imagen', Abre(R, SR_DESIGNER_PREVIEW_SIN_COMPONENTE_FMT), Copy(R, 1, 300));
  // P3
  R := Preview(['path', Prueba, 'state', 'Panel1.Color=255;Edit1.Text=cambiado', 'out', Png('p3.png'), 'inline', 'false']);
  Check('P3 state: el estado de vista se ve en la imagen (el panel en rojo)', EsColor(Png('p3.png'), 30, 150, clRed),
    Dice([Copy(R, 1, 200), ColorEn(Png('p3.png'), 30, 150)]));
  Check('P3 ...y nunca se escribe en el fichero', TextoUtf8(Prueba).Contains('clSkyBlue'), 'el .dfm cambio');
  // 3.5 de la 1.18.0 (Hermes, medido): un entero con nombre (clRed en un TColor) salia DSGN-061; se lee como lo lee TReader
  // (FindIdentToInt)
  R := Preview(['path', Prueba, 'state', 'Panel1.Color=clRed', 'out', Png('p3c.png'), 'inline', 'false']);
  Check('P3 state con el nombre de una constante (clRed): se lee como la RTL y pinta el panel en rojo', not Fallo(R) and
    EsColor(Png('p3c.png'), 30, 150, clRed), Dice([Copy(R, 1, 200), ColorEn(Png('p3c.png'), 30, 150)]));
  // revisor 2 de la noche, M-A: una comilla que no EMPIEZA el valor es una letra (con el lector que respetaba comillas, It's
  // se tragaba el resto de la lista y el panel no cambiaba); un valor entre comillas es un literal del form y llega su texto;
  // uno sin cerrar se dice antes de lanzar nada
  R := Preview(['path', Prueba, 'state', 'Edit1.Text=It''s;Panel1.Color=255', 'out', Png('p3a.png'), 'inline', 'false']);
  Check('P3 state con un apostrofo en un valor sin comillas (It''s): el estado de detras tambien llega', not Fallo(R) and
    EsColor(Png('p3a.png'), 30, 150, clRed), Dice([Copy(R, 1, 200), ColorEn(Png('p3a.png'), 30, 150)]));
  R := Preview(['path', Prueba, 'state', 'Edit1.Text=''a;b'';Panel1.Color=255', 'out', Png('p3q.png'), 'inline', 'false']);
  Check('P3 ...un literal entre comillas con un '';'' dentro es UN estado, y el de detras llega', not Fallo(R) and
    EsColor(Png('p3q.png'), 30, 150, clRed), Dice([Copy(R, 1, 200), ColorEn(Png('p3q.png'), 30, 150)]));
  R := Preview(['path', Prueba, 'state', 'Edit1.Text=''abierta;Panel1.Color=255']);
  Check('P3 ...y uno que se abre y no se cierra: DSGN-134, sin lanzar el renderizador',
    Abre(R, SR_DESIGNER_COMILLA_SIN_CERRAR_FMT), Copy(R, 1, 300));
  R := Preview(['path', Prueba, 'state', 'NoHayTal.Caption=x']);
  Check('P3 un estado de un componente que no existe: el RENDER-011 del ayudante, tal cual',
    Abre(R, SR_RENDER_ESTADO_SIN_COMPONENTE_FMT) and (Resultado(R) = 'NOT_FOUND'), Copy(R, 1, 300));
  R := Preview(['path', Prueba, 'state', 'Edit1.NoExisteTal=1']);
  Check('P3 ...y el de una propiedad que la clase no publica: RENDER-012', Abre(R, SR_RENDER_ESTADO_NO_PUBLICA_FMT) and
    R.Contains('NoExisteTal'), Copy(R, 1, 300));
  // ...y en la RAIZ nombra la clase que escribe el fichero, no la nuestra: decia "TFormOculta does not publish" (Hermes, test
  // completo de la 1.21.0)
  var Cab := Palabras(Lineas(TextoUtf8(Prueba))[0]);
  R := Preview(['path', Prueba, 'state', Format('%s.NoExisteTal=1', [Cab[1].TrimRight([':'])])]);
  Check(Format('P3 ...en la raiz, RENDER-012 nombra la clase del fichero (%s), nunca la del renderizador', [Cab[2]]),
    Abre(R, SR_RENDER_ESTADO_NO_PUBLICA_FMT) and R.Contains(Cab[2]) and not R.Contains('TFormOculta'), Copy(R, 1, 300));
  // (18-oct-2026) sin propiedad detras del ultimo punto: ObjetoDeRuta leia fuera del array y el ayudante caia con un
  // EAccessViolation (auditoria de los Split; medido en vivo)
  for var Forma in ['Edit1.=x', 'Edit1. =x'] do
  begin
    R := Preview(['path', Prueba, 'state', Forma]);
    Check(Format('P3 ...un estado sin propiedad (%s): RENDER-006, la forma, sin AV', [Forma]),
      Abre(R, SR_RENDER_ESTADO_FORMA_FMT) and not R.Contains('Access violation'), Copy(R, 1, 300));
  end;
  // 6.5 de la 1.18.0 (David, 9-oct-2026): inline es Boolean en el esquema de las tres tools que capturan, true si no llega; el
  // texto 'true'/'false' se sigue leyendo (un cliente con el esquema de antes). Era un string en la misma tool que nonvisual,
  // y el puente de Hermes valido mal el bool
  var LaLista := TJson.De(Srv_.Entera('tools/list'))['result']['tools'];
  var Booleanos := 0;
  var Tipos := '';
  for var X in LaLista.Lista do
    if MatchStr(X['name'].Txt, ['delphi_designer', 'delphi_desktop', 'delphi_adb']) then
    begin
      var Tipo := X['inputSchema']['properties']['inline']['type'].Txt;
      Tipos := Tipos + X['name'].Txt + '=' + Tipo + ' ';
      Inc(Booleanos, Ord(Tipo = 'boolean'));
    end;
  Check('P3b inline es boolean en el esquema de delphi_designer, delphi_desktop y delphi_adb', Booleanos = 3, Tipos);
  var Sin := Preview(['path', Prueba]);
  var Falso := Preview(['path', Prueba, 'inline', False]);
  var ElTexto := Preview(['path', Prueba, 'inline', 'false']);
  // por stdio no hay enlace de descarga: false (booleano o texto) se LEE como false y, sin out=, se niega antes de dibujar
  // (CAPT-012, 2ai de la 1.18.2); con out=, la imagen va a ese fichero y no a la respuesta
  var Fichero := Preview(['path', Prueba, 'inline', 'false', 'out', Png('p3b.png')]);
  Check('P3b ...sin inline la imagen viaja en la respuesta; con false, booleano o texto, va a un fichero',
    J(Sin).Trae('inlineScale') and Es(Falso, SR_CAPTURE_SIN_SALIDA) and Es(ElTexto, SR_CAPTURE_SIN_SALIDA) and
    not J(Fichero).Trae('inlineScale') and Existe(Png('p3b.png')),
    Dice([Junta(Copy(Ordena(J(Sin).Textos), 0, 8)), Copy(Falso, 1, 160), Copy(ElTexto, 1, 160), Copy(Fichero, 1, 160)]));
  // ...y el texto que no es true ni false se niega, no se adivina
  var Cero := Preview(['path', Prueba, 'inline', '0']);
  var No := Preview(['path', Prueba, 'inline', 'no']);
  Check('P3b ...inline="0" o "no" se niega (SYS-016), no se toma por false', Es(Cero, SR_SYS_PARAM_VALUE_FMT) and
    Es(No, SR_SYS_PARAM_VALUE_FMT), Dice([Copy(Cero, 1, 200), Copy(No, 1, 200)]));
  // P4
  R := Preview(['path', Hija, 'out', Png('p4.png'), 'inline', 'false']);
  JLeido := J(R);
  Check('P4 una form heredada: la raiz es la hija y trae los componentes de la base',
    (JLeido['root']['name'].Txt = 'FormHija') and (JLeido['components'].Num = 3) and not JLeido.Trae('ignored'),
    Copy(R, 1, 400));
  Check('P4 ...el panel con el color que pone la HIJA, no el de la base', EsColor(Png('p4.png'), 200, 20, clMoneyGreen),
    ColorEn(Png('p4.png'), 200, 20));
  // P5
  R := Preview(['path', Conframe, 'out', Png('p5.png'), 'inline', 'false']);
  JLeido := J(R);
  Check('P5 frames inline VCL: el del fichero del frame en el primero',
    EsColor(Png('p5.png'), 16 + 8 + 10, 32 + 64 + 10, clSkyBlue), Dice([Copy(R, 1, 200), ColorEn(Png('p5.png'), 34, 106)]));
  Check('P5 ...y el inherited del segundo aplicado encima, sin nada ignorado',
    EsColor(Png('p5.png'), 16 + 8 + 10, 168 + 64 + 10, clYellow) and not JLeido.Trae('ignored'),
    Dice([ColorEn(Png('p5.png'), 34, 242), JLeido['ignored'].Txt]));
  R := Preview(['path', Jaula + '\UFrameX.dfm', 'out', Png('p5b.png'), 'inline', 'false']);
  JLeido := J(R);
  Check('P5 un frame suelto: frame por su .pas, dibujado en una form de su tamano', (JLeido['root']['kind'].Txt = 'frame') and
    Existe(Png('p5b.png')) and (MedidaDelPng(BytesDe(Png('p5b.png'))) = '300x120'), Copy(R, 1, 300));
  // un componente DENTRO de un frame en linea, por su ruta (como la RTL lee una referencia): no se encontraba (DSGN-066;
  // revision de la 1.17.0)
  R := Preview(['path', Conframe, 'component', 'FrameX2.PanelFrame', 'out', Png('p5c.png'), 'inline', 'false']);
  Check('P5 component=FrameX2.PanelFrame: el panel del segundo frame, en coordenadas de la form',
    (J(R)['componentRect'].Txt = '24,232,280,41') and EsColor(Png('p5c.png'), 10, 10, clYellow),
    Dice([Copy(R, 1, 300), ColorEn(Png('p5c.png'), 10, 10)]));
  R := Preview(['path', Conframe, 'state', 'FrameX1.PanelFrame.Color=255', 'out', Png('p5d.png'), 'inline', 'false']);
  Check('P5 state=FrameX1.PanelFrame.Color: el estado llega al panel del primer frame',
    EsColor(Png('p5d.png'), 34, 106, clRed), Dice([Copy(R, 1, 300), ColorEn(Png('p5d.png'), 34, 106)]));
  // el no visual de un frame metido no se dibuja nunca (el designer no lo ensena): su "rect" era un trozo de form cualquiera
  // (segunda revision)
  R := Preview(['path', Conframe, 'component', 'FrameX1.TimerFrame', 'nonvisual', True, 'out', Png('p5g.png'), 'inline',
    'false']);
  Check('P5 component= de un no visual de un frame: DSGN-066, que dice que solo se dibujan los de la form',
    Abre(R, SR_DESIGNER_PREVIEW_SIN_COMPONENTE_FMT) and R.Contains('nonvisual=true'), Copy(R, 1, 300));
  // en un frame suelto, el estado con el nombre de la raiz delante (como FrameX1.PanelFrame en la form) llega al panel
  // (segunda revision)
  R := Preview(['path', Jaula + '\UFrameX.dfm', 'state', 'FrameX.PanelFrame.Color=255', 'out', Png('p5h.png'), 'inline',
    'false']);
  Check('P5 un frame suelto, state=FrameX.PanelFrame.Color: con la raiz delante tambien llega',
    EsColor(Png('p5h.png'), 18, 74, clRed), Dice([Copy(R, 1, 300), ColorEn(Png('p5h.png'), 18, 74)]));
  // 7.1 de la 1.18.0 (sin prueba desde la segunda revision de la 1.17.0): el VALOR de una propiedad de clase tambien se lee
  // por su ruta, como la RTL lee una referencia (ComponenteDeRuta): el TEdit de dentro del frame
  R := Preview(['path', Conframe, 'state', 'FrameX1.LabelFrame.FocusControl=FrameX1.EditFrame']);
  // ("se aplica" no se ve en la imagen: FocusControl no pinta nada; lo que se mide es que el referido se ENCUENTRA, frente a
  // la negativa de abajo)
  Check('P5 state con una referencia por su ruta (FrameX1.EditFrame): se encuentra (sin negativa, se dibuja)',
    not Fallo(R) and not Fallo(R) and J(R)['root'].Algo, Copy(R, 1, 300));
  R := Preview(['path', Conframe, 'state', 'FrameX1.LabelFrame.FocusControl=FrameX1.NoHayTal']);
  Check('P5 ...y una ruta que no nombra nada: RENDER, con el valor', Abre(R, SR_RENDER_ESTADO_SIN_REFERIDO_FMT) and
    R.Contains('FrameX1.NoHayTal'), Copy(R, 1, 300));
  // el .dfm BINARIO que escribe el IDE (cabecera de recurso): el ayudante se la saltaba mal ("Invalid stream format", medido
  // en vivo; revision de la 1.17.0). La form y su frame, los dos binarios
  var BIN := Jaula + '\bin';
  CreaCarpeta(BIN);
  for F in ['UFrameX.pas', 'UFrameX.dfm', 'UConFrame.pas', 'UConFrame.dfm'] do
    CopiaFichero(Jaula + '\' + F, BIN + '\' + F);
  for F in ['UFrameX.dfm', 'UConFrame.dfm'] do
    Llama('delphi_designer', ['command', 'to-binary', 'path', BIN + '\' + F]);
  var Binarios := Crudo(BIN + '\UFrameX.dfm').StartsWith(#$00FF#10#0) and Crudo(BIN + '\UConFrame.dfm').StartsWith(#$00FF#10#0);
  R := Preview(['path', BIN + '\UConFrame.dfm', 'out', Png('p5e.png'), 'inline', 'false']);
  Check('P5 un .dfm binario del IDE (y su frame binario): se dibuja igual, el inherited aplicado', Binarios and
    EsColor(Png('p5e.png'), 34, 106, clSkyBlue) and EsColor(Png('p5e.png'), 34, 242, clYellow),
    Dice([Binarios, Copy(R, 1, 300)]));
  // form o frame lo decide EL lector de clases del servidor (--root): una linea comentada engana a la regex del ayudante, no a
  // el
  Guarda('UFrameAbs.pas', '''
    unit UFrameAbs;
    interface
    uses Vcl.Forms;
    type
      // TFrameAbs = class(TForm) era antes
      TFrameAbs = class abstract(TFrame)
      end;
    implementation
    {$R *.dfm}
    end.

    ''');
  Guarda('UFrameAbs.dfm', '''
    object FrameAbs: TFrameAbs
      Left = 0
      Top = 0
      Width = 200
      Height = 80
      TabOrder = 0
    end

    ''');
  R := Preview(['path', Jaula + '\UFrameAbs.dfm', 'out', Png('p5f.png'), 'inline', 'false']);
  Check('P5 un frame "class abstract(TFrame)" con una linea comentada que dice TForm: frame (lo dice el servidor)',
    (J(R)['root']['kind'].Txt = 'frame') and Existe(Png('p5f.png')) and
    (MedidaDelPng(BytesDe(Png('p5f.png'))) = '200x80'), Copy(R, 1, 300));
  // P6
  R := Preview(['path', Conframef, 'out', Png('p6.png'), 'inline', 'false']);
  JLeido := J(R);
  Check('P6 FMX: framework fmx, fidelity canvas', (JLeido['framework'].Txt = 'fmx') and
    JLeido['fidelity'].Txt.StartsWith('canvas'), Copy(R, 1, 300));
  Check('P6 FMX inline por pixel: el rectangulo del frame en el primero...',
    EsColor(Png('p6.png'), 16 + 8 + 10, 32 + 64 + 10, RGB(192, 224, 255)),
    ColorEn(Png('p6.png'), 34, 106));
  Check('P6 ...y el del inherited en el segundo',
    EsColor(Png('p6.png'), 16 + 8 + 10, 168 + 64 + 10, RGB(255, 255, 128)),
    ColorEn(Png('p6.png'), 34, 242));
  Check('P6 ...sin nada ignorado', not JLeido.Trae('ignored'), JLeido['ignored'].Txt);
  // 1.20.1: el state sigue una ruta con punto como prop y set (Flash, ronda del filtro de la 1.20: Font.Size y
  // TextSettings.FontColor salian RENDER-012)
  R := Preview(['path', Conframef, 'state', 'FrameF1.RectF.Fill.Color=claRed', 'out', Png('p6s.png'), 'inline', 'false']);
  Check('P6 state con una ruta con punto (FrameF1.RectF.Fill.Color): el rectangulo del primero en rojo', not Fallo(R) and
    EsColor(Png('p6s.png'), 34, 106, clRed), Dice([Copy(R, 1, 200), ColorEn(Png('p6s.png'), 34, 106)]));
  R := Preview(['path', Conframef, 'state', 'FrameF1.RectF.Fill.Colr=claRed']);
  Check('P6 ...un tramo que el objeto no publica: RENDER-012 con la clase del objeto (TBrush)',
    Abre(R, SR_RENDER_ESTADO_NO_PUBLICA_FMT) and R.Contains('TBrush') and R.Contains('Colr'), Copy(R, 1, 300));
  R := Preview(['path', Conframef, 'state', 'FrameF1.RectF.PopupMenu.Algo=1']);
  Check('P6 ...y una referencia a un componente no se cruza: RENDER-021', Abre(R, SR_RENDER_ESTADO_REFERENCIA_FMT),
    Copy(R, 1, 300));
  R := Preview(['path', Conframef, 'component', 'FrameF2', 'out', Png('p6c.png'), 'inline', 'false']);
  Check('P6 FMX component: el rect del frame metido, en coordenadas de la form', J(R)['componentRect'].Txt = '16,168,300,120',
    Copy(R, 1, 400));
  R := Preview(['path', Conframef, 'component', 'FrameF2.RectF', 'out', Png('p6r.png'), 'inline', 'false']);
  Check('P6 FMX component= de un hijo de frame (FrameF2.RectF): su rect en coordenadas de la form',
    J(R)['componentRect'].Txt = '24,232,280,40', Copy(R, 1, 400));
  R := Preview(['path', Jaula + '\FrameF.fmx']);
  Check('P6 un frame FMX suelto: frame por su .pas', J(R)['root']['kind'].Txt = 'frame', Copy(R, 1, 300));
  R := Preview(['path', Conframef, 'style', 'android', 'out', Png('p6a.png'), 'inline', 'false']);
  Check('P6 style con una plataforma del designer (android): STYLE lo dice, solo para esta imagen, y que la form no ' +
      'lleva StyleBook (1.20.1)', (J(R)['style'].Txt).Contains('ANDROIDSTYLE') and
    (J(R)['style'].Txt).Contains('for this image only') and (J(R)['style'].Txt).Contains('no StyleBook'), Copy(R, 1, 300));
  // 1.20.1: un StyleBook con un item vacio contaba "(1 items)" y Hermes tomo dos previews con style= por el aspecto del exe
  // (RetoFMX, 17-oct)
  R := Preview(['path', Sbvacio]);
  Check('P6 un StyleBook con un item vacio: STYLE dice EMPTY (lo que vera la app), no "(1 items)"',
    (J(R)['style'].Txt).Contains('EMPTY') and not (J(R)['style'].Txt).Contains('(1 items)'), Copy(R, 1, 400));
  R := Preview(['path', Sbvacio, 'style', 'android']);
  Check('P6 ...y con style=, la coletilla: solo esta imagen, la form lleva un StyleBook vacio',
    (J(R)['style'].Txt).Contains('for this image only') and (J(R)['style'].Txt).Contains('EMPTY StyleBook StyleBook1'),
    Copy(R, 1, 400));
  R := Preview(['path', Conframef, 'style', 'none']);
  Check('P6 style none: el estilo por defecto de Windows, como el designer', (J(R)['style'].Txt).StartsWith('none'),
    Copy(R, 1, 300));
  R := Preview(['path', Conframef, 'style', 'plataformainventada']);
  Check('P6 una plataforma que no existe: el RENDER-017 del ayudante con la lista',
    Abre(R, SR_RENDER_ESTILO_DESCONOCIDO_FMT) and R.Contains('android'), Copy(R, 1, 300));
  // P7
  Preview(['path', Prueba, 'out', Png('p7off.png'), 'inline', 'false']);
  R := Preview(['path', Prueba, 'nonvisual', True, 'out', Png('p7on.png'), 'inline', 'false']);
  var Off := ColorEn(Png('p7off.png'), 300, 60);
  var Va := ColorEn(Png('p7on.png'), 300, 60);
  Check('P7 nonvisual=true dibuja el icono en el Left/Top que guarda el dfm (y sin el, fondo)', J(R)['nonVisualDrawn'].Si and
    (Va <> '') and (Off <> '') and (Va <> Off), Dice([Va, Off]));
  // recortar a un no visual: solo si esta dibujado; sin nonvisual=true su "rect" era un trozo de form (segunda revision de la
  // 1.17.0)
  R := Preview(['path', Prueba, 'component', 'Timer1', 'out', Png('p7c.png'), 'inline', 'false']);
  Check('P7 component=Timer1 sin nonvisual: DSGN-066 (no esta en la imagen), no un recorte cualquiera',
    Abre(R, SR_DESIGNER_PREVIEW_SIN_COMPONENTE_FMT), Copy(R, 1, 300));
  R := Preview(['path', Prueba, 'component', 'Timer1', 'nonvisual', True, 'out', Png('p7d.png'), 'inline', 'false']);
  var C := RectDe(R);
  Check('P7 ...con nonvisual=true, su caja con el recuadro de su icono en su Left/Top', (C <> nil) and (C[1] = 60) and
    (C[0] <= 300) and (300 <= (C[0] + C[2]) - 28), Copy(R, 1, 300));
  // R1 (revision del preview, 7-dic-2026): la caja de un no visual es la de su icono Y la de su nombre, MEDIDO en el canvas
  // que lo pinta; era la del icono (28 de ancho, el alto a mano) y el recorte cortaba el nombre ("ctionLis")
  R := Preview(['path', Prueba, 'component', 'ActionList1', 'nonvisual', True, 'out', Png('p7e.png'), 'inline', 'false']);
  C := RectDe(R);
  Check('P7c VCL component=ActionList1 nonvisual=true: su caja, mas ancha que el icono (28). ROJO contra e109b1cd',
    (C <> nil) and (C[2] > 28) and (C[1] = 60) and (C[0] <= 340) and (340 <= (C[0] + C[2]) - 28), Copy(R, 1, 300));
  var Filas1: TArray<TArray<string>> := [
    ['VCL', Novis],
    ['FMX', Novisf]];
  for var Fila in Filas1 do
  begin
    var Clave := Fila[0];
    var Ruta := Fila[1];
    var Entera := Png(Format('p7n%s.png', [Clave]));
    Preview(['path', Ruta, 'nonvisual', True, 'out', Entera, 'inline', 'false']);
    R := Preview(['path', Ruta, 'component', LA_LARGO, 'nonvisual', True, 'out', Png(Format('p7r%s.png', [Clave])), 'inline',
      'false']);
    C := RectDe(R);
    var N := NombrePintado(Entera, 200, 60);
    Check(Format('P7d %s: la caja de %s cubre su icono y su nombre tal como se PINTO en la imagen entera (%s). ROJO ' +
        'contra e109b1cd', [Clave, LA_LARGO, Format('(%d, %d)', [N.X, N.Y])]), (C <> nil) and (N.X >= 0) and (C[0] <= N.X) and (N.Y < C[0] + C[2]) and (C[1] = 60) and (C[0] <= 200) and (C[0] + C[2] >= 228) and (C[3] > 28),
      Dice([J(R)['componentRect'].Txt, N.X, N.Y, Copy(R, 1, 300)]));
  end;
  // 3.6: sin Left/Top se lista y se dibuja en 0,0 (como el IDE); un item de menu (vive DENTRO de su menu) no se lista;
  // nonVisualDrawn dice lo dibujado
  Preview(['path', Sinsitio, 'out', Png('p7boff.png'), 'inline', 'false']);
  R := Preview(['path', Sinsitio, 'nonvisual', True, 'out', Png('p7b.png'), 'inline', 'false']);
  JLeido := J(R);
  Nv := ConSusCampos(JLeido['nonVisual'], ['name', 'class']);
  Va := ColorEn(Png('p7b.png'), 12, 12);
  Off := ColorEn(Png('p7boff.png'), 12, 12);
  Check('P7b un no visual SIN Left/Top: listado y dibujado en 0,0; el item de menu no se lista',
    (Nv = 'MainMenu1|TMainMenu| Timer1|TTimer|') and JLeido['nonVisualDrawn'].Si and
    (Va <> '') and (Off <> '') and (Va <> Off), Dice([Nv, JLeido['nonVisualDrawn'].Txt, Va, Off]));
  // P8
  R := Preview(['path', Inventada]);
  JLeido := J(R);
  Check('P8 una clase que ningun paquete registra: substituted y su nota',
    Iguales(JLeido['substituted'].Textos, ['TClaseQueNoExisteEnNingunPaquete']) and
    Es(JLeido['substitutedNote'].Txt, SN_DESIGNER_SUSTITUIDAS), Copy(R, 1, 500));
  Check('P8 ...despues de buscarla en los paquetes del IDE (packages ya no es 0/0)',
    not MatchStr(JLeido['packages'].Txt.Split(['/'])[0], ['', '0']), JLeido['packages'].Txt);
  // la lista de expertos del renderizador saltaba todo bpl con 'wizard', y con el el paquete de diseno de TJvWizard: el form
  // salia con cajas rosas y la nota decia que el paquete no estaba instalado. Solo donde JVCL lo esta
  if Llama('delphi_components', ['filter', 'JvWizardsDesign']).Contains('JvWizardsDesign') then
  begin
    R := Preview(['path', Asistente]);
    JLeido := J(R);
    Check('P8b TJvWizard (JvWizardsDesign, wizard en el nombre): registrado, no sustituido', not Fallo(R) and
      not JLeido['substituted'].Trae('TJvWizard'), Copy(R, 1, 500));
  end
  else
    Writeln('SKIP P8b: JVCL (JvWizardsDesign) no esta instalado en este RAD Studio');
  // P13 lo que el lector se salta, como objetos que guian: componente, propiedad, motivo de TReader y su LINEA (la pone el
  // servidor), y la nota de que el form no abre hasta arreglarlas (David, 7-oct-2026)
  R := Preview(['path', Mala]);
  JLeido := J(R);
  var Ig := ConSusCampos(JLeido['ignored'], ['component', 'property', 'line']);
  var ConMotivo := 0;
  for var X in JLeido['ignored'].Lista do
    Inc(ConMotivo, Ord(X['reason'].Txt <> ''));
  // el motivo es el texto del RTL en el idioma de sus recursos: que lo lleve, no cual
  Check('P13 VCL: Color = Rojo y Width = abc salen en ignored con su componente, propiedad, motivo y linea',
    (Ig = Format('Button1|Width|%d| Panel1|Color|%d|', [LineaDe(Mala, 'Width = abc'), LineaDe(Mala, 'Color = Rojo')])) and (ConMotivo = 2),
    Dice([Ig, Copy(R, 1, 500)]));
  Check('P13 ...con la nota DSGN-114 (no abrira hasta arreglarlas: set), y el resto dibujado',
    Es(JLeido['ignoredNote'].Txt, SN_DESIGNER_PREVIEW_IGNORADAS) and (JLeido['components'].Num = 2), Copy(R, 1, 500));
  R := Preview(['path', Malaf]);
  JLeido := J(R);
  Ig := ConSusCampos(JLeido['ignored'], ['component', 'property', 'line']);
  Check('P13 FMX: un TAlphaColor que su IdentTo no carga (Fill.Color = Rojo), con su linea, y la nota',
    (Ig = Format('RectM|Fill.Color|%d|', [LineaDe(Malaf, 'Fill.Color = Rojo')])) and
    Es(JLeido['ignoredNote'].Txt, SN_DESIGNER_PREVIEW_IGNORADAS), Dice([Ig, Copy(R, 1, 500)]));
  // P9 lo que se mide es que ESTA llamada no deje ninguno en NUESTRA casa de capturas: la temporal del servidor (2af de la
  // 1.18.2)
  var Capturas := CasaDeCapturas(Base + '\srv');
  var Antes := Ficheros(Capturas, '*.png', True);
  R := Preview(['path', Prueba]);
  JLeido := J(R);
  var Sueltos := Menos(Ficheros(Capturas, '*.png', True), Antes);
  Check('P9 inline (por defecto): la imagen viaja en la respuesta y su temporal se consume', JLeido.Trae('inlineScale') and
    JLeido['consumed'].Si and not JLeido.Trae('screenshot') and Es(JLeido['inlineNote'].Txt, SN_DESIGNER_INLINE_NOTE_FMT) and
    Es(JLeido['frameNote'].Txt, SN_DESIGNER_FRAME_NOTE), Copy(R, 1, 600));
  // ...y viaja de verdad: el bloque de imagen que ve el agente, no lo que el JSON dice de ella (y mc.texto lo mira en cada
  // respuesta que lo dice)
  var Fotos := Imagenes(Mensaje('delphi_designer', Obj(['command', 'preview', 'path', Prueba]), 300));
  Check('P9 ...en su bloque de imagen: un PNG de 400 de ancho', (Length(Fotos) = 1) and
    MedidaDelPng(Fotos[0]).StartsWith('400x'), Dice([Length(Fotos)]));
  // 1.20.1: la cola de la nota dice que pasa con EL fichero (con out= decia "Its temp file was consumed" de uno que se
  // quedaba: Hermes lo volvio a pedir por fetch y curl, informe 20261016-234036)
  Check('P9 ...y la nota dice que lo consumido es el temporal del servidor, no la imagen (CAPT-016)',
    Es(JLeido['inlineNote'].Txt, SN_CAPTURE_TEMPORAL_CONSUMIDO) and not Es(JLeido['inlineNote'].Txt, SN_CAPTURE_OUT_SE_QUEDA),
    JLeido['inlineNote'].Txt);
  // 1.20.1: maxwidth es el ancho MAXIMO (la descripcion decia "the width the image is scaled to" y Flash espero que una de 400
  // subiera a 1280)
  var Jm := J(Preview(['path', Prueba, 'maxwidth', 1280]));
  Check('P9 maxwidth mayor que la captura: viaja a su tamano, nunca ampliada (inlineScale 1)',
    (Jm['inlineWidth'].Num = 400) and (Abs(Flotante(Jm['inlineScale'].Txt) - 1) < 0.0001), Jm.Txt);
  R := Preview(['path', Prueba, 'out', Png('p9out.png')]);
  JLeido := J(R);
  Check('P9 con out= e inline: la imagen viaja, el fichero se queda y la nota lo dice (CAPT-017, nada de consumido)',
    JLeido.Trae('inlineScale') and Existe(Png('p9out.png')) and Es(JLeido['inlineNote'].Txt, SN_DESIGNER_INLINE_NOTE_FMT) and
    Es(JLeido['inlineNote'].Txt, SN_CAPTURE_OUT_SE_QUEDA) and not Es(JLeido['inlineNote'].Txt, SN_CAPTURE_TEMPORAL_CONSUMIDO),
    Copy(R, 1, 600));
  // 'antes' no vacio: el glob ve la carpeta de capturas (el de P8 esta ahi); con la ruta mal, los dos conjuntos vacios pasaban
  // (revision de la 1.17.0) la carpeta de capturas del disenador existe (se dibujo en ella): con la ruta mal, un glob vacio
  // pasaria igual. Antes lo probaba la captura que P8 dejaba con inline=false; por stdio ya no queda ninguna (2ai)
  var Carpetas := LosQue(Debajo(Capturas, True), function(const D: string): Boolean
    begin
      Result := ExtractFileName(D) = 'designer';
    end);
  Check('P9 ...y no deja PNG en la carpeta de capturas del diseñador (que el glob ve: existe)', (Carpetas <> nil) and
    (Sueltos = nil), Dice([Junta(Carpetas), Junta(Sueltos)]));
  Guarda('existente.png', 'contenido de antes', OUT_);
  R := Preview(['path', Prueba, 'out', Png('existente.png'), 'inline', 'false']);
  var Sellada := LosQue(Ficheros(Jaula, 'existente.png*', True), function(const F: string): Boolean
    begin
      Result := F.Contains('\' + PAPELERA + '\');
    end);
  Check('P9 out= sobre un fichero que ya estaba: lo de antes, sellado en la papelera', (Sellada <> nil) and
    (MedidaDelPng(BytesDe(Png('existente.png'))) = '400x200'),
    Dice([Copy(R, 1, 200), Junta(Sellada)]));
  // P10
  var Victima := Fuera + '\colado.png';
  R := Preview(['path', Prueba, 'state', 'Edit1.Text=a" --out "' + Victima]);
  Check('P10 una comilla en un valor (colaba otro --out): DSGN-065 y nada se lanza',
    Abre(R, SR_DESIGNER_VALOR_CON_COMILLAS_FMT) and not Existe(Victima), Dice([Copy(R, 1, 300), Existe(Victima)]));
  // B7 del revisor del paisaje de la 1.27: y dice CUAL no llega, como TEST-037 (ROJA contra c582da0)
  Check('P10 DSGN-065 nombra el caracter que no llega (U+0022)', R.Contains('U+0022'), Copy(R, 1, 300));
  R := Preview(['path', Prueba, 'style', 'android']);
  Check('P10 un estilo de plataforma en una form VCL: DSGN-072', Abre(R, SR_DESIGNER_STYLE_VCL_FMT), Copy(R, 1, 300));
  R := Preview(['path', Prueba, 'style', 'estilos\Carbon.vsf']);
  Check('P10 un estilo por ruta relativa: DSGN-073 (no se resuelve contra nada)', Abre(R, SR_DESIGNER_STYLE_NOMBRE_FMT),
    Copy(R, 1, 300));
  Guarda('Fuera.vsf', 'no es un estilo', Fuera);
  R := Preview(['path', Prueba, 'style', Fuera + '\Fuera.vsf']);
  Check('P10 un estilo fuera de la jaula: la puerta de lectura', Es(R, SR_JAIL_FMT), Copy(R, 1, 300));
  R := Preview(['path', FormFuera]);
  Check('P10 una form fuera de la jaula: la puerta de lectura', Es(R, SR_JAIL_FMT), Copy(R, 1, 300));
  R := Preview(['path', Prueba, 'framework', 'fmx']);
  Check('P10 framework que no casa con el fichero: DSGN-074', Abre(R, SR_DESIGNER_FW_NO_CASA_FMT), Copy(R, 1, 300));
  R := Preview(['path', Prueba, 'out', Png('mal.jpg')]);
  Check('P10 out= con otra extension: la regla de toda captura', Abre(R, SR_CAPTURE_EXT_FMT) and not Existe(Png('mal.jpg')),
    Copy(R, 1, 300));
  R := Preview(['path', Prueba, 'classname', 'TButton']);
  Check('P10 un parametro que no va con preview: DSGN-047', Abre(R, SR_DESIGNER_NO_VA_CON_COMANDO_FMT), Copy(R, 1, 300));
  R := Llama('delphi_designer', ['command', 'tree', 'path', Prueba, 'state', 'Edit1.Text=x']);
  Check('P10 ...ni los de preview con otro comando', Abre(R, SR_DESIGNER_NO_VA_CON_COMANDO_FMT), Copy(R, 1, 300));
  // P12 un .vsf del IDE (Redist\styles\vcl): se copia a la jaula, que es donde la bateria sabe que se puede leer
  var Vsf := Ordena(Ficheros(RaizDelIde(Srv) + '\Redist\styles\vcl', '*.vsf'));
  if Vsf <> nil then
  begin
    var Estilo := Jaula + '\Estilo.vsf';
    CopiaFichero(Vsf[0], Estilo);
    R := Preview(['path', Prueba, 'style', Estilo, 'out', Png('p12.png'), 'inline', 'false']);
    Check('P12 un .vsf: la form VCL fuera de modo diseno, y STYLE lo dice',
      (J(R)['style'].Txt).Contains('not in design mode') and Existe(Png('p12.png')), Copy(R, 1, 400));
    Check('P12 ...y el estilo se ve: el fondo ya no es el de la form sin estilo',
      (ColorEn(Png('p12.png'), 380, 10) <> '') and (ColorEn(Png('p12.png'), 380, 10) <> ColorEn(Png('p1.png'), 380, 10)),
      Dice([ColorEn(Png('p12.png'), 380, 10), ColorEn(Png('p1.png'), 380, 10)]));
  end
  else
    Writeln('NOTA P12: no hay ningun .vsf en Redist\styles\vcl de este RAD Studio: no se mide el estilo VCL');
  // P11
  var Exe2 := CopiaExe(Base + '\srv_sin', []);
  var Srv2: TCliente := Arranca([], 120, '', Exe2, 'preview_sin');
  R := Srv2.Call('delphi_designer', ['command', 'preview', 'path', Prueba]);
  Check('P11 sin los renderizadores junto al exe: DSGN-060 con el nombre del que falta',
    Abre(R, SR_DESIGNER_SIN_RENDER_FMT) and R.Contains('DelphiFormRenderVcl.exe'), Copy(R, 1, 300));
  // el ANTES del 2ai (revisor): por stdio, inline=false sin out= se niega antes de intentar dibujar - aqui, antes de echar en
  // falta el renderizador (CAPT-012 y no DSGN-060)
  R := Srv2.Call('delphi_designer', ['command', 'preview', 'path', Prueba, 'inline', False]);
  Check('P11b ...e inline=false sin out= por stdio: CAPT-012 ANTES de intentar dibujar (2ai)',
    Abre(R, SR_CAPTURE_SIN_SALIDA) and not Es(R, SR_DESIGNER_SIN_RENDER_FMT), Copy(R, 1, 300));
  Writeln('NOTA el tiempo limite (RENDER-007 / DSGN-062) no se mide aqui: el servidor no deja pedir uno corto; lo midio ' +
      'la bateria DUnitX del ayudante (rc 3)');
  // un hermano .dfm/.pas que sea un ENLACE de fichero (el ayudante no lo lee: FormRender.Comun.EsEnlace) lo mide
  // test_render_enlaces_118, que fabrica sus symlinks (C21 del cierre de la 1.28: era una NOTA incondicional)
end;

initialization
  Apunta('designer_preview', 'designer preview', TDesignerPreview);

end.
