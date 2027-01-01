unit Bat.SetSinCambio1293;

{ delphi_designer set que no cambia ningun valor pedido no escribe el
  fichero, y lo que reescribe la CARGA del form va aparte de lo que cambia el
  setter (D28 de la 1.29.3).

  Medido en campo el 18-nov-2026 (Hermes, en un proyecto FMX): set HitTest=False en un
  TLabel y en un TLayout, que ya lo eran (DSGN-165), reescribio TabOrder 5->4 y
  Size.Height 228->424, con DSGN-189 diciendo que lo hacia el componente al
  poner la propiedad; el agente lo llamo "residuo cosmetico" y lo deshizo a mano
  (restore + stash). Medido en test-mcp-server (MideD28): un set de Opacity, que
  no toca el tamano, reescribe el mismo Size.Height viejo del Client: lo trae la
  carga (el form realinea), no el setter.

    N1 set de una que no cambia nada (HitTest=False en un TLayout, el valor de su
       clase) en un form con el Size.Height de su Client viejo: el fichero, byte a
       byte, como estaba; la nota de nada escrito (DSGN-202) y el notStored de
       DSGN-165; sin alsoWritten ni loadWritten
    N2 ...y sin copia en la papelera (no se escribio)
    N3 set de varias que no cambia nada (HitTest=False y el Text que ya tiene, en
       un TLabel con TabOrder con huecos): el fichero como estaba, DSGN-202
    N4 set de una que cambia (Opacity=0.5 en el Client): se escribe, y el
       Size.Height que recalcula la carga va en loadWritten con DSGN-203, no en
       alsoWritten
    N5 control (I30): el StyledSettings que FMX quita al poner un FontColor va en
       alsoWritten con DSGN-189, no en loadWritten
    N6 control: set de varias con una que cambia y otra que no: se escribe, sin
       DSGN-202

  De tests\python\test_set_sin_cambio_1293.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  MAIN_PAS = '''
    unit UMain;

    interface

    uses
      System.SysUtils, System.Types, System.UITypes, System.Classes, System.Variants,
      FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.Dialogs, FMX.Layouts,
      FMX.StdCtrls, FMX.Edit, FMX.Controls.Presentation;

    type
      TFormMain = class(TForm)
        lytCab: TLayout;
        lytBarra: TLayout;
        lytPie: TLayout;
        pnlEditor: TPanel;
        lblAntet: TLabel;
        edtBusca: TEdit;
        lblPista: TLabel;
        lytTrabajo: TLayout;
      private
      public
      end;

    var
      FormMain: TFormMain;

    implementation

    {$R *.fmx}

    end.

    ''';
  MAIN_FMX = '''
    object FormMain: TFormMain
      Left = 0
      Top = 0
      Caption = 'FormMain'
      ClientHeight = 480
      ClientWidth = 640
      FormFactor.Width = 320
      FormFactor.Height = 480
      FormFactor.Devices = [Desktop]
      DesignerMasterStyle = 0
      object lytCab: TLayout
        Align = Top
        Size.Width = 640.000000000000000000
        Size.Height = 42.000000000000000000
        Size.PlatformDefault = False
        TabOrder = 0
      end
      object lytBarra: TLayout
        Align = Top
        Position.Y = 42.000000000000000000
        Size.Width = 640.000000000000000000
        Size.Height = 42.000000000000000000
        Size.PlatformDefault = False
        TabOrder = 1
      end
      object lytPie: TLayout
        Align = Bottom
        Position.Y = 438.000000000000000000
        Size.Width = 640.000000000000000000
        Size.Height = 42.000000000000000000
        Size.PlatformDefault = False
        TabOrder = 2
      end
      object pnlEditor: TPanel
        Align = Left
        Position.Y = 84.000000000000000000
        Size.Width = 120.000000000000000000
        Size.Height = 354.000000000000000000
        Size.PlatformDefault = False
        TabOrder = 3
        object lblAntet: TLabel
          Position.X = 10.000000000000000000
          Position.Y = 10.000000000000000000
          Text = 'lblAntet'
          TabOrder = 2
        end
        object edtBusca: TEdit
          Touch.InteractiveGestures = [LongTap, DoubleTap]
          TabOrder = 4
          Position.X = 10.000000000000000000
          Position.Y = 10.000000000000000000
        end
        object lblPista: TLabel
          Position.X = 10.000000000000000000
          Position.Y = 10.000000000000000000
          Text = 'lblPista'
          TabOrder = 5
        end
      end
      object lytTrabajo: TLayout
        Align = Client
        Size.Width = 520.000000000000000000
        Size.Height = 228.000000000000000000
        Size.PlatformDefault = False
        TabOrder = 4
      end
    end

    ''';

type
  TSetSinCambio1293 = class(TPrueba)
  strict private
    function D(const Kw: array of const): string;
    function BytesDe(const Ruta: string): string;
    procedure Guarda(const Ruta: string; const ElTexto: string);
    function EnPapelera(const Dir: string; const Nombre: string): Boolean;
    function LasLineas(const J: TJson; const Campo: string): TArray<string>;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TSetSinCambio1293.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TSetSinCambio1293.D(const Kw: array of const): string;
begin
  Result := Llama('delphi_designer', Kw, 300);
end;

function TSetSinCambio1293.BytesDe(const Ruta: string): string;
begin
  Exit(Crudo(Ruta));
end;

procedure TSetSinCambio1293.Guarda(const Ruta: string; const ElTexto: string);
begin
  EscribeCrudo(Ruta, #$EF#$BB#$BF + AUtf8(ElTexto.Replace(#10, #13#10)));
end;

{ True si la papelera de carpeta (mc.PAPELERA) guarda una copia de nombre. }
function TSetSinCambio1293.EnPapelera(const Dir: string; const Nombre: string): Boolean;
begin
  for var F in Debajo(Dir + '\' + PAPELERA) do
    if ExtractFileName(F) = Nombre then
      Exit(True);
  Result := False;
end;

function TSetSinCambio1293.LasLineas(const J: TJson; const Campo: string): TArray<string>;
begin
  Result := Cada(J[Campo].Textos, function(XLeido: string): string
begin
  Result := XLeido;
end);
end;

procedure TSetSinCambio1293.Mide;
begin
  var FMX := Jaula + '\fmx';
  CreaCarpeta(FMX);
  Arranca([], 300);
  // lo que dejaria un form editado fuera del disenador: el Client con la altura de antes (228; carga con 354) y los TabOrder
  // del panel con huecos (2, 4, 5)
  var Listas := Tablas(Srv);
  Check('fixture: las tablas del disenador estan listas', Todos(Listas, TablaLista), Copy(Junta(Listas), 1, 300));
  Llama('delphi_create', ['kind', 'project-fmx', 'name', 'D28', 'dir', FMX]);
  var F := FMX + '\UMain.fmx';
  Guarda(FMX + '\UMain.pas', MAIN_PAS);
  Guarda(F, MAIN_FMX);
  var Antes := BytesDe(F);
  Check('fixture: el form con el Client viejo y sin copia en la papelera', Antes.Contains('228.000000000000000000') and
    not EnPapelera(FMX, 'UMain.fmx'), Copy(TalCual(F), 1, 200));
  var R := D(['command', 'set', 'path', F, 'component', 'lytTrabajo', 'prop', 'HitTest', 'value', 'False']);
  var J := TJson.De(R);
  Check('N1 set de una que no cambia nada: el fichero como estaba, DSGN-202 y DSGN-165, sin also/load', not Fallo(R) and
    (BytesDe(F) = Antes) and Es(J['note'].Txt, SN_DESIGNER_NADA_CAMBIA_FMT) and
    Es(J['notStored'].Txt, SN_DESIGNER_IDE_NO_GUARDA_FMT) and not J.Trae('alsoWritten') and not J.Trae('loadWritten'),
    Copy(R, 1, 700));
  Check('N2 ...y sin copia en la papelera (no se escribio)', not EnPapelera(FMX, 'UMain.fmx') and
    not Es(R, SN_COPIAS_DE_LA_LLAMADA_FMT), Copy(R, 1, 300));
  // cada caso desde el fixture: un N1 que escribiera dejaria el 228 corregido y N3/N4 pasarian o fallarian por el caso de
  // antes, no por el suyo
  Guarda(F, MAIN_FMX);
  R := D(['command', 'set', 'path', F, 'component', 'lblPista', 'props', 'HitTest=False;Text=''lblPista''']);
  J := TJson.De(R);
  Check('N3 set de varias que no cambia nada: el fichero como estaba, DSGN-202', not Fallo(R) and (BytesDe(F) = Antes) and
    Es(J['note'].Txt, SN_DESIGNER_NADA_CAMBIA_FMT) and not J.Trae('alsoWritten') and not J.Trae('loadWritten'),
    Copy(R, 1, 700));
  Guarda(F, MAIN_FMX);
  R := D(['command', 'set', 'path', F, 'component', 'lytTrabajo', 'prop', 'Opacity', 'value', '0.5']);
  J := TJson.De(R);
  var ElTexto := TalCual(F);
  Check('N4 set que cambia: escrito, y el Size.Height de la carga en loadWritten con DSGN-203, no en alsoWritten',
    not Fallo(R) and ElTexto.Contains('Opacity = 0.5') and
    Alguno(LasLineas(J, 'loadWritten'), function(const XLeido: string): Boolean
begin
  Result := XLeido.StartsWith('Size.Height = ');
end) and not Alguno(LasLineas(J, 'alsoWritten'), function(const XLeido: string): Boolean
begin
  Result := XLeido.StartsWith('Size.Height = ');
end) and Es(J['loadNote'].Txt, SN_DESIGNER_CARGA_TAMBIEN_ESCRIBE_FMT), Copy(R, 1, 700));
  R := D(['command', 'set', 'path', F, 'component', 'lblPista', 'prop', 'TextSettings.FontColor', 'value', 'claRed']);
  J := TJson.De(R);
  Check('N5 control (I30): el StyledSettings del setter en alsoWritten con DSGN-189, no en loadWritten', not Fallo(R) and
    Alguno(LasLineas(J, 'alsoWritten'), function(const XLeido: string): Boolean
begin
  Result := XLeido.StartsWith('StyledSettings = ');
end) and not Alguno(LasLineas(J, 'loadWritten'), function(const XLeido: string): Boolean
begin
  Result := XLeido.StartsWith('StyledSettings = ');
end) and Es(J['alsoNote'].Txt, SN_DESIGNER_IDE_TAMBIEN_ESCRIBE_FMT), Copy(R, 1, 700));
  Antes := BytesDe(F);
  R := D(['command', 'set', 'path', F, 'component', 'edtBusca', 'props', 'HitTest=True;Text=''hola''']);
  J := TJson.De(R);
  Check('N6 control: set de varias con una que cambia y otra que no: escrito, sin DSGN-202', not Fallo(R) and
    (BytesDe(F) <> Antes) and TalCual(F).Contains('Text = ''hola''') and not Es(R, SN_DESIGNER_NADA_CAMBIA_FMT),
    Copy(R, 1, 700));
end;

initialization
  Apunta('set_sin_cambio_1293', 'designer set que no cambia nada no escribe; lo de la carga aparte 1.29.3 (D28)',
    TSetSinCambio1293);

end.
