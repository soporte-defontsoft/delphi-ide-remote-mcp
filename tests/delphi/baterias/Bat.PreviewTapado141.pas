unit Bat.PreviewTapado141;

{ 1.41: lo que delphi_designer preview ensena de un control tapado, y lo que dice.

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

  De tests\python\test_preview_tapado_141.py. }

interface

implementation

uses
  System.SysUtils, System.RegularExpressions, System.UITypes, Bat.Arnes, Bat.Prueba, Bat.Maquina, Lsp.Texts;

{$TEXTBLOCK CRLF}

const
  ROSA = TColor($C0C0FF);
  ROJO = TColor($0000FF);
  GRIS = TColor($808080);
  FONDO = TColor($F0F0F0); // el de los dos forms
  EL_VCL = '''
    object FormMain: TFormMain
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

    ''';
  EL_FMX = '''
    object FormMain: TFormMain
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

    ''';

type
  TPreviewTapado141 = class(TPrueba)
  strict private
    FForm, FPng: string;
    procedure Proyecto(const AMarco, AExt, ATexto: string; const ADonde: string = '');
    function Preview(const ANombre: string; const AMas: array of const): TJson;
    function Nota(const AComponente: string; const AEstado: string = ''): string;
    function NoVisuales(const J: TJson): string;
    function Hay(X, Y: Integer; AColor: TColor): Boolean;
    function NoHay(X, Y: Integer; AColor: TColor): Boolean;
    procedure LaVcl;
    procedure LosPaquetes;
    procedure LaFmx;
  protected
    function SitioDelExe: string; override;
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TPreviewTapado141.SitioDelExe: string;
begin
  Result := 'srv';
end;

function TPreviewTapado141.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

{ Un proyecto nuevo con ese form. }
procedure TPreviewTapado141.Proyecto(const AMarco, AExt, ATexto, ADonde: string);
begin
  var Donde := Jaula + '\' + (if ADonde <> '' then ADonde else AMarco);
  var R := Llama('delphi_create', ['kind', 'project-' + AMarco, 'name', 'App', 'dir', Donde]);
  FForm := Donde + '\UMain' + AExt;
  Check(Format('fixture: el proyecto %s nace', [AMarco]), not Fallo(R) and Existe(FForm), Copy(R, 1, 300));
  EscribeCrudo(FForm, ATexto);
end;

{ La respuesta; la imagen, en FPng. }
function TPreviewTapado141.Preview(const ANombre: string; const AMas: array of const): TJson;
begin
  FPng := Jaula + '\' + ANombre + '.png';
  var A := Obj(['command', 'preview', 'path', FForm, 'out', FPng, 'inline', False]);
  Anade(A, AMas);
  Result := TJson.De(Llama('delphi_designer', A, 300));
end;

function TPreviewTapado141.Nota(const AComponente, AEstado: string): string;
begin
  if AEstado = '' then
    Result := Preview('n_' + AComponente, ['component', AComponente])['componentNote'].Txt
  else
    Result := Preview('n_' + AComponente, ['component', AComponente, 'state', AEstado])['componentNote'].Txt;
end;

function TPreviewTapado141.NoVisuales(const J: TJson): string;
begin
  Result := '';
  for var X in J['nonVisual'].Lista do
    Result := Result + X['name'].Txt + ':' + X['class'].Txt + ' ';
end;

function TPreviewTapado141.Hay(X, Y: Integer; AColor: TColor): Boolean;
begin
  Result := Existe(FPng) and EsColor(FPng, X, Y, AColor, 0);
end;

{ Con imagen, que sin ella no hay nada que decir. }
function TPreviewTapado141.NoHay(X, Y: Integer; AColor: TColor): Boolean;
begin
  Result := Existe(FPng) and not EsColor(FPng, X, Y, AColor, 0);
end;

procedure TPreviewTapado141.LaVcl;
begin
  Proyecto('vcl', '.dfm', EL_VCL);
  var J := Preview('entero', []);
  Check('V1 vcl, un no visual de una clase que falta: no se pinta, y va en nonVisual con su clase',
    NoHay(100, 185, ROSA) and NoHay(60, 170, ROSA) and (NoVisuales(J) = 'Raro:TNoInstaladoXyz '), NoVisuales(J) + Copy(J.Txt, 1, 300));
  Check('V3 control: un control de una clase que falta, con su tamano: la caja de siempre', Hay(305, 205, ROSA), FPng);
  Check('V5 (antes) el panel oculto se pinta, como en el disenador', Hay(60, 100, ROJO), FPng);
  J := Preview('iconos', ['nonvisual', True]);
  Check('V2 ...con nonvisual=true, su icono en su sitio', Hay(15, 160, GRIS) and NoHay(100, 185, ROSA), Copy(J.Txt, 1, 300));
  var N := Nota('Debajo');
  Check('V4 component= de uno tapado entero: DSGN-285, con quien lo tapa y el state que lo ensena',
    Abre(N, SN_DSGN_PREVIEW_TAPADO_VCL_FMT) and N.Contains('Tapa is painted') and N.Contains('state=Tapa.Visible=False'), N);
  J := Preview('sin_tapa', ['state', 'Tapa.Visible=False']);
  Check('V5 state=Tapa.Visible=False: ya no se pinta, se ve el fondo', Hay(60, 100, FONDO), Copy(J.Txt, 1, 300));
  N := Nota('Debajo', 'Tapa.Visible=False');
  Check('V5 ...y del de debajo ya no hay nada que decir', (N = '') and Existe(FPng), N);
  N := Nota('EnDos');
  Check('V6 uno en una pagina que no es la activa: DSGN-286, con el ActivePage que lo ensena',
    Abre(N, SN_DSGN_PREVIEW_NO_SE_PINTA_FMT) and N.Contains('state=Paginas.ActivePage=Dos'), N);
  N := Nota('EnDos', 'Paginas.ActivePage=Dos');
  Check('V6 ...y con el, nada', (N = '') and Existe(FPng), N);
  N := Nota('EnCarta');
  Check('V6b uno en una tarjeta que no es la activa: DSGN-286, con el ActiveCard que lo ensena',
    Abre(N, SN_DSGN_PREVIEW_NO_SE_PINTA_FMT) and N.Contains('state=Tarjetas.ActiveCard=Carta2 '), N);
  N := Nota('EnCarta', 'Tarjetas.ActiveCard=Carta2');
  Check('V6b ...y con el, nada', (N = '') and Existe(FPng), N);
  var Dichas := '';
  for var C in ['MedioTapado', 'Medio', 'Fondo', 'Tapa', 'EnUna'] do
  begin
    Dichas := Dichas + Nota(C);
    if not Existe(FPng) then
      Dichas := Dichas + C + ' sin imagen ';
  end;
  Check('V7 controles sin nota: tapado a medias, encima de otro, una imagen con un rotulo, el que tapa, el de la pagina activa',
    Dichas = '', Dichas);
end;

procedure TPreviewTapado141.LosPaquetes;
begin
  Proyecto('vcl', '.dfm', 'object FormMain: TFormMain'#13#10'  object Con: TSQLConnection'#13#10'    Left = 8'#13#10 +
    '    Top = 8'#13#10'  end'#13#10'end'#13#10, 'dbx');
  var J := Preview('dbx', []);
  var EsDeDatos := False;
  for var X in J['packagesNotLoaded'].Lista do
    EsDeDatos := EsDeDatos or TRegEx.IsMatch(X.Txt, '(?i)^dcldb\w*\.bpl: \w+');
  Check('V8 una clase de un paquete instalado que no carga fuera del IDE: o no sale sustituida, o se dice que paquetes son',
    (J['components'].Num = 1) and ((Length(J['substituted'].Lista) = 0) or
    EsDeDatos and Es(J['packagesNotLoadedNote'].Txt, SN_DESIGNER_PAQUETES_FALLIDOS)), Copy(J.Txt, 1, 900));
end;

procedure TPreviewTapado141.LaFmx;
begin
  Proyecto('fmx', '.fmx', EL_FMX);
  var J := Preview('fmx', []);
  Check('F1 fmx, un no visual de una clase que falta: no se pinta, y va en nonVisual con su clase',
    NoHay(30, 170, ROSA) and (NoVisuales(J) = 'Raro:TNoInstaladoXyz '), NoVisuales(J) + Copy(J.Txt, 1, 300));
  Check('F2 fmx, control: un control de una clase que falta: la caja de siempre', Hay(305, 205, ROSA), FPng);
  Check('F3 (antes) el rectangulo rojo', Hay(60, 40, ROJO), FPng);
  J := Preview('fmx_sin', ['state', 'Rojo.Visible=False']);
  Check('F3 fmx, control: Visible=False por state: no se pinta, se ve el fondo', Hay(60, 40, FONDO), Copy(J.Txt, 1, 300));
end;

procedure TPreviewTapado141.Mide;
begin
  Arranca([], 300);
  LaVcl;
  LosPaquetes;
  LaFmx;
end;

initialization
  Apunta('preview_tapado_141', 'preview tapado 1.41', TPreviewTapado141);

end.
