unit Bat.PreviewComponente1293;

{ D7 de la 1.29.3 (un agente, 16-nov): delphi_designer preview component=X de un form FMX recortaba la caja de X
  aunque X no se dibujase, y no decia nada. El panel tenia Visible = False (lo abre un boton) y una rejilla con
  Align=Client que va DESPUES se pintaba en su sitio: el agente dio por buena "su card dorada", que era la rejilla. La
  preview es fiel (el IDE tampoco dibuja un oculto: TControl.ShowInDesigner); lo que faltaba era DECIRLO. Ahora las
  cajas del MISMO render (el ayudante da cajas e imagen juntas desde el protocolo 16) y los jueces de layout (OcultoEn,
  PuedeSolaparse, LoPisa) dan componentNote.

    T1 component=pnlOculto (Visible = False): componentNote DSGN-200 lo dice y da el state= que lo pinta, y el recorte
       sale igual (ROJO: sin nota)
    T2 component=pnlTapado, con recTapa DESPUES encima: componentNote DSGN-201 nombra recTapa con su linea (ROJO)
    T3 control: component=pnlLibre: ni nota ni nada nuevo
    T4 control: state=pnlOculto.Visible=True component=pnlOculto: se pinta, sin nota
    T5 layout igual que antes (OcultoEn, PuedeSolaparse y LoPisa salieron de JuzgaCajas): pnlOculto visible false en
       boxes, y pnlTapado y recTapa en overlapping
    T6 un nieto de un oculto (lblDentro dentro de pnlOculto): la nota nombra al PADRE oculto

  De tests\python\test_preview_componente_1293.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  FMX = 'object FormP: TFormP'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Caption = ''P'''#13#10'  ClientHeight = ' +
      '200'#13#10'  ClientWidth = 400'#13#10'  FormFactor.Width = 320'#13#10'  FormFactor.Height = 480'#13#10'  ' +
      'FormFactor.Devices = [Desktop]'#13#10'  DesignerMasterStyle = 0'#13#10'  object pnlOculto: TPanel'#13#10'    ' +
      'Position.X = 10.000000000000000000'#13#10'    Position.Y = 10.000000000000000000'#13#10'    Size.Width = ' +
      '100.000000000000000000'#13#10'    Size.Height = 60.000000000000000000'#13#10'    Size.PlatformDefault = ' +
      'False'#13#10'    Visible = False'#13#10'    TabOrder = 0'#13#10'    object lblDentro: TLabel'#13#10'      ' +
      'Position.X = 5.000000000000000000'#13#10'      Position.Y = 5.000000000000000000'#13#10'      Text = ' +
      '''dentro'''#13#10'      TabOrder = 0'#13#10'    end'#13#10'  end'#13#10'  object pnlTapado: TPanel'#13#10'    ' +
      'Position.X = 130.000000000000000000'#13#10'    Position.Y = 10.000000000000000000'#13#10'    Size.Width = ' +
      '100.000000000000000000'#13#10'    Size.Height = 60.000000000000000000'#13#10'    Size.PlatformDefault = ' +
      'False'#13#10'    TabOrder = 1'#13#10'  end'#13#10'  object pnlLibre: TPanel'#13#10'    Position.X = ' +
      '260.000000000000000000'#13#10'    Position.Y = 10.000000000000000000'#13#10'    Size.Width = ' +
      '100.000000000000000000'#13#10'    Size.Height = 60.000000000000000000'#13#10'    Size.PlatformDefault = ' +
      'False'#13#10'    TabOrder = 2'#13#10'  end'#13#10'  object recTapa: TRectangle'#13#10'    Fill.Color = ' +
      'xFFE04040'#13#10'    Position.X = 120.000000000000000000'#13#10'    Position.Y = 0.000000000000000000'#13#10'    ' +
      'Size.Width = 130.000000000000000000'#13#10'    Size.Height = 90.000000000000000000'#13#10'    ' +
      'Size.PlatformDefault = False'#13#10'  end'#13#10'end'#13#10;
  PAS = 'unit UPrev;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  System.SysUtils, System.Types, System.UITypes, ' +
      'System.Classes,'#13#10'  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.StdCtrls, FMX.Objects, ' +
      'FMX.Controls.Presentation;'#13#10#13#10'type'#13#10'  TFormP = class(TForm)'#13#10'    pnlOculto: ' +
      'TPanel;'#13#10'    lblDentro: TLabel;'#13#10'    pnlTapado: TPanel;'#13#10'    pnlLibre: TPanel;'#13#10'    ' +
      'recTapa: TRectangle;'#13#10'  end;'#13#10#13#10'var'#13#10'  FormP: ' +
      'TFormP;'#13#10#13#10'implementation'#13#10#13#10'{$R *.fmx}'#13#10#13#10'end.'#13#10;

type
  TPreviewComponente1293 = class(TPrueba)
  strict private
    Form: string;
    Va: Integer; // cuantos previews: cada uno, su png
    procedure Preview(out ASale1: string; out ASale2: TJson; out ASale3: string; const Comp: string; const Estado: string = '');
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TPreviewComponente1293.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

procedure TPreviewComponente1293.Preview(out ASale1: string; out ASale2: TJson; out ASale3: string; const Comp: string; const Estado: string = '');
begin
  Inc(Va);
  ASale3 := Jaula + '\' + Format('p%d.png', [Va]);
  var Args := Obj(['command', 'preview', 'path', Form, 'component', Comp, 'inline', 'false', 'out', ASale3]);
  if Estado <> '' then
    Anade(Args, ['state', Estado]);
  var R := Llama('delphi_designer', Args, 300);
  ASale1 := R;
  ASale2 := TJson.De(R);
end;

procedure TPreviewComponente1293.Mide;
begin
  Form := Jaula + '\UPrev.fmx';
  EscribeCrudo(Form, 'ï»¿' + AUtf8(FMX));
  EscribeCrudo(Jaula + '\UPrev.pas', AUtf8(PAS));
  var LineaRectapa := IndexStr('  object recTapa: TRectangle', FMX.Split([#13#10])) + 1;
  var LineaOculto := IndexStr('  object pnlOculto: TPanel', FMX.Split([#13#10])) + 1;
  Arranca([], 300);
  var R: string;
  var J: TJson;
  var Png: string;
  Preview(R, J, Png, 'pnlOculto');
  var Oculto := Png;
  var Nota := J['componentNote'];
  Check('T1 component=pnlOculto (Visible = False): componentNote DSGN-200 con su linea y el state= que lo pinta, y el ' +
      'recorte sale (ROJO: sin nota)', Abre(Nota.Txt, SN_DSGN_PREVIEW_OCULTO_FMT) and
    Nota.Trae('state=pnlOculto.Visible=True') and
    Nota.Trae(TrozoDeFormato(SF_DSGN_EN_LINEA_FMT, 0, [IntToStr(LineaOculto)])) and TFile.Exists(Png),
    Dice([Nota.Txt, Copy(R, 1, 400)]));
  Preview(R, J, Png, 'pnlTapado');
  Nota := J['componentNote'];
  Check('T2 component=pnlTapado, recTapa despues y encima: DSGN-201 nombra recTapa con su linea (ROJO)',
    Abre(Nota.Txt, SN_DSGN_PREVIEW_TAPADO_FMT) and
    Nota.Trae(Format('recTapa (%s)', [TrozoDeFormato(SF_DSGN_EN_LINEA_FMT, 0, [IntToStr(LineaRectapa)])])) and
    Nota.Trae('state=recTapa.Visible=False') and TFile.Exists(Png), Dice([Nota.Txt, Copy(R, 1, 400)]));
  Preview(R, J, Png, 'pnlLibre');
  Check('T3 control: component=pnlLibre, ni nota y el recorte sale', not J.Trae('componentNote') and TFile.Exists(Png),
    Copy(R, 1, 400));
  Preview(R, J, Png, 'pnlOculto', 'pnlOculto.Visible=True');
  // lo pinta: la imagen de T1, con el panel oculto, no es la misma
  Check('T4 control: state=pnlOculto.Visible=True lo pinta (otra imagen que oculto): sin nota',
    not J.Trae('componentNote') and TFile.Exists(Png) and (Crudo(Png) <> Crudo(Oculto)), Copy(R, 1, 400));
  Preview(R, J, Png, 'lblDentro');
  Nota := J['componentNote'];
  Check('T6 un nieto de un oculto: la nota nombra al PADRE oculto, pnlOculto', Abre(Nota.Txt, SN_DSGN_PREVIEW_OCULTO_FMT) and
    Nota.Trae('state=pnlOculto.Visible=True'), Dice([Nota.Txt, Copy(R, 1, 400)]));
  var Rl := Llama('delphi_designer', ['command', 'layout', 'path', Form], 300);
  var Jl := TJson.De(Rl);
  var Cajas := PorClave(Jl['boxes'].Lista, 'name');
  var Solapes := string.Join(' ', Jl['overlapping'].Textos);
  Check('T5 layout igual que antes: pnlOculto visible false, y pnlTapado y recTapa en overlapping',
    Cajas['pnlOculto']['visible'].No and Solapes.Contains('pnlTapado') and Solapes.Contains('recTapa'), Copy(Rl, 1, 900));
end;

initialization
  Apunta('preview_componente_1293', 'preview component= que no es lo que se ve 1.29.3 (D7)', TPreviewComponente1293);

end.
