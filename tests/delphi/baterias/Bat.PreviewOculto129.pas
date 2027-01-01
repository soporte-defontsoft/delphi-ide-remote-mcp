unit Bat.PreviewOculto129;

{ 1.29 (dirigido de Hermes): el renderizador VCL pinta un control con Visible = False igual en sus dos captores,
  como el disenador del IDE. En diseno la VCL MUESTRA los ocultos (Vcl.Controls: UpdateShowing y AlignControls con
  csDesigning, salvo csNoDesignVisible), y window los pintaba; print, el de un servicio, recorria las ventanas hijas
  por Visible y se los saltaba (medido el 8-nov-2026: el panel oculto rojo en window, blanco en print). Hermes lo vio
  en la VM (window) y aqui, en el servicio (print), no salia: el mismo form daba dos imagenes. print pregunta ahora a
  Showing, el juez de la VCL. FMX no muestra los ocultos en diseno (TControl.ShowInDesigner) y no cambia.

    V1 print: el panel oculto (rojo) se pinta. ROJO contra 28ddda3f (blanco)
    V2 window: lo mismo (lo que ya hacia; el juez de los dos)
    V3 control: el panel visible (azul) en los dos

  De tests\python\test_preview_oculto_129.py. }

interface

implementation

uses
  System.SysUtils, Bat.Maquina, System.Types, Vcl.Graphics, Bat.Arnes, Bat.Prueba;

type
  TPreviewOculto129 = class(TPrueba)
  strict private
    F: string;
    Render: string;
    procedure Pinta(out ASale1: string; out ASale2: string; const Fidelidad: string);
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TPreviewOculto129.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

{ (oculto, visible): el color en el centro de cada panel, o (None, salida) si no hay imagen. }
procedure TPreviewOculto129.Pinta(out ASale1: string; out ASale2: string; const Fidelidad: string);
begin
  var Sale := F + '\' + Fidelidad + '.png';
  var U := Ejecuta([Render, '--path', F + '\UO.dfm', '--out', Sale, '--root', 'form', '--fidelity', Fidelidad, '--style',
    'none', '--timeout', '20000'], F);
  if not Existe(Sale) then
  begin
    ASale1 := '';
    ASale2 := Cola(DeUtf8(U.Texto), 400);
    Exit;
  end;
  var Px := Pixeles(Sale, [Point(60, 45), Point(150, 45)]);
  ASale1 := ColorToString(Px[0]);
  ASale2 := ColorToString(Px[1]);
end;

procedure TPreviewOculto129.Mide;
begin
  Render := ExtractFileDir(Exe) + '\DelphiFormRenderVcl.exe';
  F := Base + '\form';
  CreaCarpeta(F);
  Escribe(F + '\UO.pas', 'unit UO;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  Vcl.Forms, Vcl.ExtCtrls, ' +
      'Vcl.Controls, System.Classes;'#13#10#13#10'type'#13#10'  TUO = class(TForm)'#13#10'    Rojo: TPanel;'#13#10'    ' +
      'Azul: TPanel;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10);
  Escribe(F + '\UO.dfm', 'object UO: TUO'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  ClientHeight = 100'#13#10'  ' +
      'ClientWidth = 200'#13#10'  Color = clWhite'#13#10'  object Rojo: TPanel'#13#10'    Left = 20'#13#10'    Top = ' +
      '20'#13#10'    Width = 80'#13#10'    Height = 50'#13#10'    Color = clRed'#13#10'    ParentBackground = ' +
      'False'#13#10'    TabOrder = 0'#13#10'    Visible = False'#13#10'  end'#13#10'  object Azul: TPanel'#13#10'    ' +
      'Left = 120'#13#10'    Top = 20'#13#10'    Width = 60'#13#10'    Height = 50'#13#10'    Color = clBlue'#13#10'    ' +
      'ParentBackground = False'#13#10'    TabOrder = 1'#13#10'  end'#13#10'end'#13#10);
  var POculto: string;
  var PVisible: string;
  Pinta(POculto, PVisible, 'print');
  var WOculto: string;
  var WVisible: string;
  Pinta(WOculto, WVisible, 'window');
  Check('V1 print: el panel oculto se pinta, como en el disenador (rojo). ROJO contra 28ddda3f',
    POculto = 'clRed', Dice([POculto, PVisible]));
  Check('V2 window: lo mismo', WOculto = 'clRed', Dice([WOculto, WVisible]));
  Check('V3 control: el panel visible, azul en los dos', (PVisible = 'clBlue') and
    (WVisible = 'clBlue'), Dice([PVisible, WVisible]));
end;

initialization
  Apunta('preview_oculto_129', 'el panel oculto, igual en print y en window (1.29)', TPreviewOculto129);

end.
