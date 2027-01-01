unit Bat.RevisoresTanda3133;

{ 1.33 - lo que los revisores del paisaje encontraron, tercera tanda (cierre-1-33-0 del vault):

    P5 el marco (FrameworkType) y el tipo de aplicacion (AppType) de un .dproj los lee el juez de msbuild para
       el build por defecto (EffectiveProperty): se tomaba el PRIMERO del texto, tambien el de un grupo que no se
       aplica. ROJA contra el build sin el: el summary de delphi_config decia FMX de un proyecto VCL
    P8 (FALSADA, control) el revisor suponia el maestro de una vista en binario, leido como un .pas. Medido el
       10-dic-2026 contra el build de antes: un .fmx no tiene formato binario (to-binary lo niega, DSGN-013) y
       el lector es el mismo detector. Queda el control: la vista se juzga contra la clase del maestro y con
       sus componentes (un campo del maestro no es un campo sin objeto). Verde con los dos builds
    P7 las cinco plantillas de la unit de un designer nuevo, ya por UN compositor (UnidadDeDesignerNuevo): salen
       byte a byte como las escribia cada una a mano. Verde con los dos builds: es el control de que unirlas no
       cambio nada

  De tests\python\test_revisores_tanda3_133.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  USES_VCL = '  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Variants,'#13#10'  System.Classes, ' +
      'Vcl.Graphics, Vcl.Controls, Vcl.Forms, Vcl.Dialogs';
  USES_FMX_FORM = '  System.SysUtils, System.Types, System.UITypes, System.Classes, System.Variants,'#13#10'  ' +
      'FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.Dialogs';
  USES_FMX_FRAME = '  System.SysUtils, System.Types, System.UITypes, System.Classes, System.Variants,'#13#10'  ' +
      'FMX.Types, FMX.Graphics, FMX.Controls, FMX.Forms, FMX.Dialogs, FMX.StdCtrls';

type
  TRevisoresTanda3133 = class(TPrueba)
  strict private
    function LeeUno(const Ruta: string): string;
    procedure Guarda(const Ruta: string; const ElTexto: string);
    function Esperada(const Unidad: string; const Nombre: string; const Uses_: string; const LaBase: string; ConVar: Boolean; const Directivas: string; const Ext: string): string;
    procedure LosNombres(out ASale1: string; out ASale2: string; const ElTexto: string);
  protected
    function SitioDelExe: string; override;
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TRevisoresTanda3133.SitioDelExe: string;
begin
  Result := '';
end;

function TRevisoresTanda3133.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TRevisoresTanda3133.LeeUno(const Ruta: string): string;
begin
  Result := TalCual(Ruta);
end;

procedure TRevisoresTanda3133.Guarda(const Ruta: string; const ElTexto: string);
begin
  EscribeCrudo(Ruta, 'ï»¿' + AUtf8(ElTexto));
end;

{ La plantilla como la escribia cada funcion a mano hasta la 1.32 (Lsp.Scaffold). }
function TRevisoresTanda3133.Esperada(const Unidad: string; const Nombre: string; const Uses_: string; const LaBase: string; ConVar: Boolean; const Directivas: string; const Ext: string): string;
begin
  Result := Format('unit %s;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'%s;'#13#10#13#10'type'#13#10'  T%s = ' +
      'class(%s)'#13#10'  private'#13#10'  public'#13#10'  end;'#13#10#13#10, [Unidad, Uses_, Nombre, LaBase]) +
    IfThen(ConVar, Format('var'#13#10'  %s: T%s;'#13#10#13#10, [Nombre, Nombre]), '') + 'implementation'#13#10#13#10 +
    IfThen((Directivas <> ''), Directivas + #13#10#13#10, '') + Format('{$R *%s}'#13#10#13#10'end.'#13#10, [Ext]);
end;

procedure TRevisoresTanda3133.LosNombres(out ASale1: string; out ASale2: string; const ElTexto: string);
begin
  var U := TRegEx.Match(ElTexto, '\A' + 'unit (\w+);');
  var C := TRegEx.Match(ElTexto, '^  T(\w+) = class\(', [roMultiLine]);
  ASale1 := (if U.Success then U.Groups[1].Value else '');
  ASale2 := (if C.Success then C.Groups[1].Value else '');
end;

procedure TRevisoresTanda3133.Mide;
var
  Marco: string;
begin
  Arranca(['DELPHI_MCP_ROOTS=' + Base], 600);
  // P5
  var D5 := Base + '\p5';
  var R := Llama('delphi_create', ['kind', 'project-vcl', 'name', 'Marco', 'dir', D5]);
  Check('preparacion P5: el proyecto VCL', not Fallo(R), Copy(R, 1, 200));
  var Dproj := D5 + '\Marco.dproj';
  var X := TalCual(Dproj);
  // un grupo que NO se aplica (una configuracion que no existe) con otro marco, delante del de verdad
  var I := X.IndexOf('<PropertyGroup');
  Check('preparacion P5: el .dproj tiene su primer PropertyGroup y dice VCL', (I > 0) and
    X.Contains('<FrameworkType>VCL</FrameworkType>'), Copy(X, 1, 300));
  X := Copy(X, 1, I) + '<PropertyGroup Condition="''$(Config)''==''NoExisteNunca''">'#13#10'        ' +
      '<FrameworkType>FMX</FrameworkType>'#13#10'        <AppType>Console</AppType>'#13#10'    </PropertyGroup>'#13#10'    ' +
    X.Substring(I);
  EscribeCrudo(Dproj, 'ï»¿' + AUtf8(X));
  var J := TJson.De(Llama('delphi_config', ['project', Dproj]));
  Check('P5 el summary dice el marco que fija msbuild (VCL), no el primero del texto (FMX)', J['frameworkType'].Txt = 'VCL',
    Copy(J.Txt, 1, 300));
  Check('P5 ...y el tipo de aplicacion, igual (Application, no el Console del grupo que no se aplica)',
    J['appType'].Txt = 'Application', Copy(J.Txt, 1, 300));
  // P8
  var D8 := Base + '\p8';
  R := Llama('delphi_create', ['kind', 'project-fmx', 'name', 'Vis', 'dir', D8]);
  Check('preparacion P8: el FMX', not Fallo(R), Copy(R, 1, 200));
  var PAS := D8 + '\UMain.pas';
  var Maestro := D8 + '\UMain.fmx';
  var Vista := D8 + '\UMain.Windows.fmx';
  R := Llama('delphi_designer', ['command', 'insert', 'path', Maestro, 'classname', 'TButton', 'component', 'Boton1']);
  Check('preparacion P8: un boton en el maestro, con su campo en TFormMain', not Fallo(R) and
    LeeUno(PAS).Contains('Boton1: TButton;'), Copy(R, 1, 200));
  var T := LeeUno(PAS);
  Guarda(PAS, StringReplace(T, '{$R *.fmx}', '{$R *.fmx}'#13#10'{$R *.Windows.fmx MSWINDOWS}', []));
  Guarda(Vista, 'inherited FormMain_Windows: TFormMain_Windows'#13#10'  DesignerMasterStyle = 0'#13#10'end'#13#10);
  R := Llama('delphi_designer', ['command', 'to-binary', 'path', Maestro]);
  Check('P8 el maestro de una vista no puede estar en binario: un .fmx es siempre texto (DSGN-013)', Rechazado(R) and
    Abre(R, SR_DESIGNER_FMX_ALWAYS_TEXT) and (Copy(Crudo(Maestro), 1, 4) <> 'TPF0'), Copy(R, 1, 200));
  J := TJson.De(Llama('delphi_designer', ['command', 'check-binding', 'path', Vista]));
  Check('P8 check-binding de la vista: la clase del maestro (TFormMain)', J['class'].Txt = 'TFormMain', Copy(J.Txt, 1, 300));
  Check('P8 ...y el campo del boton del maestro no sale como un campo sin objeto; limpia', J['clean'].Si and
    not J.Txt.Contains('Boton1'), Copy(J.Txt, 1, 400));
  // P7
  var D7 := Base + '\p7';
  for Marco in ['vcl', 'fmx'] do
  begin
    R := Llama('delphi_create', ['kind', Format('project-%s', [Marco]), 'name', Format('P7%s', [Marco]), 'dir', D7 + '\' +
      Marco]);
    Check(Format('preparacion P7: el proyecto %s', [Marco]), not Fallo(R), Copy(R, 1, 200));
  end;
  var LosMarco1: TArray<string> := ['vcl', 'fmx', 'vcl', 'fmx', 'vcl', 'fmx'];
  var LosKind1: TArray<string> := ['form-vcl', 'form-fmx', 'frame-vcl', 'frame-fmx', 'datamodule', 'datamodule'];
  var LosUnidad1: TArray<string> := ['UFormaV', 'UFormaF', 'UMarcoV', 'UMarcoF', 'UDatosV', 'UDatosF'];
  var LosUses_1: TArray<string> := [USES_VCL, USES_FMX_FORM, USES_VCL, USES_FMX_FRAME, '  System.SysUtils, System.Classes',
    '  System.SysUtils, System.Classes'];
  var LosLaBase1: TArray<string> := ['TForm', 'TForm', 'TFrame', 'TFrame', 'TDataModule', 'TDataModule'];
  var LosConVar1: TArray<Boolean> := [True, True, False, False, True, True];
  var LosDirectivas1: TArray<string> := ['', '', '', '', '{%CLASSGROUP ''Vcl.Controls.TControl''}',
    '{%CLASSGROUP ''FMX.Controls.TControl''}'];
  var LosExt1: TArray<string> := ['.dfm', '.fmx', '.dfm', '.fmx', '.dfm', '.dfm'];
  for var N1 := 0 to 5 do
  begin
    Marco := LosMarco1[N1];
    var Kind := LosKind1[N1];
    var Unidad := LosUnidad1[N1];
    var Uses_ := LosUses_1[N1];
    var LaBase := LosLaBase1[N1];
    var ConVar := LosConVar1[N1];
    var Directivas := LosDirectivas1[N1];
    var Ext := LosExt1[N1];
    var Proyecto := D7 + '\' + Marco + '\' + Format('P7%s.dproj', [Marco]);
    R := Llama('delphi_create', ['kind', Kind, 'name', Unidad, 'project', Proyecto]);
    var Ruta := D7 + '\' + Marco + '\' + Unidad + '.pas';
    var ElTexto: string;
    if TFile.Exists(Ruta) then
      ElTexto := Crudo(Ruta)
    else
      ElTexto := '';
    var U: string;
    var N: string;
    LosNombres(U, N, SinMarca(DeUtf8(ElTexto)));
    var Bom := IfThen(ElTexto.StartsWith('ï»¿'), 'ï»¿', '');
    var Quiere := Bom + AUtf8(Esperada(U, N, Uses_, LaBase, ConVar, Directivas, Ext));
    Check(Format('P7 %s %s: la unit sale byte a byte como la plantilla de antes', [Kind, Marco]), not Fallo(R) and
      (U = Unidad) and (N <> '') and (ElTexto = Quiere), Dice([Copy(R, 1, 200), Copy(ElTexto, 1, 400), Copy(Quiere, 1, 400)]));
  end;
  Cierra(Srv);
end;

initialization
  Apunta('revisores_tanda3_133', 'revisores tanda 3 de la 1.33 (P5, P7; P8 falsada)', TRevisoresTanda3133);

end.
