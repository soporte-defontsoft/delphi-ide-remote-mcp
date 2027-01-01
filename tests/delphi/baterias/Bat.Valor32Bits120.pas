unit Bat.Valor32Bits120;

{ DSGN-093 de la 1.20 (Hermes, hermes-120 del 16-oct, paso A5): un color ARGB escrito
  a mano, TextSettings.FontColor = $FF00A152, no cabe en los 32 bits CON SIGNO que lee
  el cargador (ReadInteger), y el mensaje solo decia el tope: Hermes tardo 6 llamadas
  en salir (optimo 3) y acabo escribiendo -16735918. Los mismos 32 bits caben de otra
  forma, CALCULADA: con su signo, y en la forma x+hexadecimal que el IdentTo de su tipo
  lee (FormasAbiertas de la tabla; es como escriben los forms del IDE: xFF414141).

    T1 set $FF00A152 en un TAlphaColor: DSGN-093 con xFF00A152 y -16735918
       (ROJO en produccion: solo el tope)
    T2 lo que propone entra: set xFF00A152 se escribe
    T3 un Integer sin forma x (Width de un TLabel VCL): solo con su signo, -16
    T4 el lint de un FMX escrito a mano con $FF00A152 dice lo mismo
    T5 control: lo que no cabe ni en 32 bits sin signo no propone nada

  De tests\python\test_valor_32_bits_120.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  FMX2 = 'object FormF: TFormF'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Caption = ''F'''#13#10'  ClientHeight = ' +
      '480'#13#10'  ClientWidth = 640'#13#10'  FormFactor.Width = 320'#13#10'  FormFactor.Height = 480'#13#10'  ' +
      'FormFactor.Devices = [Desktop]'#13#10'  DesignerMasterStyle = 0'#13#10'  object Edit1: TEdit'#13#10'    ' +
      'Position.X = 10.000000000000000000'#13#10'    Position.Y = 40.000000000000000000'#13#10'{edit}    TabOrder = ' +
      '0'#13#10'  end'#13#10'end'#13#10;
  PAS_FMX = 'unit {u};'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  System.SysUtils, System.Types, System.UITypes, ' +
      'System.Classes, System.Variants,'#13#10'  FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.Dialogs, ' +
      'FMX.Edit, FMX.Controls.Presentation;'#13#10#13#10'type'#13#10'  TFormF = class(TForm)'#13#10'    Edit1: ' +
      'TEdit;'#13#10'  end;'#13#10#13#10'var'#13#10'  FormF: TFormF;'#13#10#13#10'implementation'#13#10#13#10'{$R ' +
      '*.fmx}'#13#10#13#10'end.'#13#10;
  VCL2 = 'object FormV: TFormV'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Caption = ''V'''#13#10'  ClientHeight = ' +
      '200'#13#10'  ClientWidth = 300'#13#10'  object Label1: TLabel'#13#10'    Left = 8'#13#10'    Top = 8'#13#10'    ' +
      'Width = 30'#13#10'    Height = 15'#13#10'    Caption = ''Label1'''#13#10'  end'#13#10'end'#13#10;
  PAS_VCL = 'unit {u};'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  System.SysUtils, System.Classes, Vcl.Controls, ' +
      'Vcl.Forms, Vcl.StdCtrls;'#13#10#13#10'type'#13#10'  TFormV = class(TForm)'#13#10'    Label1: TLabel;'#13#10'  ' +
      'end;'#13#10#13#10'var'#13#10'  FormV: TFormV;'#13#10#13#10'implementation'#13#10#13#10'{$R ' +
      '*.dfm}'#13#10#13#10'end.'#13#10;

type
  TValor32Bits120 = class(TPrueba)
  strict private
    function Fmx(const Nombre: string; const Edit: string = ''): string;
    function Vcl(const Nombre: string): string;
    function Plano(const R: string): string;
  public
    procedure Mide; override;
  end;

function TValor32Bits120.Fmx(const Nombre: string; const Edit: string = ''): string;
begin
  var P := Jaula + '\' + Nombre + '.fmx';
  EscribeCrudo(P, 'ï»¿' + AUtf8(FMX2.Replace('{edit}', Edit)));
  EscribeCrudo(Jaula + '\' + Nombre + '.pas', AUtf8(PAS_FMX.Replace('{u}', Nombre)));
  Result := P;
end;

function TValor32Bits120.Vcl(const Nombre: string): string;
begin
  var P := Jaula + '\' + Nombre + '.dfm';
  EscribeCrudo(P, VCL2);
  EscribeCrudo(Jaula + '\' + Nombre + '.pas', PAS_VCL.Replace('{u}', Nombre));
  Result := P;
end;

function TValor32Bits120.Plano(const R: string): string;
begin
  Result := R.Replace('\"', '"');
end;

procedure TValor32Bits120.Mide;
var
  R: string;
begin
  // lo que DSGN-093 propone, por sus formatos del catalogo: con la forma x que lee su lector, o solo con su signo
  var MismosHEX := SF_DESIGNER_MISMOS_32_BITS_HEX_FMT;
  var Mismos_ := SF_DESIGNER_MISMOS_32_BITS_FMT;
  Arranca([], 240);
  for var Fw in ['vcl', 'fmx'] do
  begin
    R := EsperaTabla(Srv, Fw);
    Check(Format('T0 la tabla %s esta lista', [Fw]), TablaLista(R), Copy(R, 1, 200));
  end;
  var Pf := Fmx('UF');
  var Pv := Vcl('UV');
  R := Plano(Llama('delphi_designer', ['path', Pf, 'command', 'set', 'component', 'Edit1', 'prop', 'TextSettings.FontColor',
    'value', '$FF00A152']));
  Check('T1 $FF00A152 en un TAlphaColor: DSGN-093 con xFF00A152 y -16735918', Es(R, SR_DESIGNER_SET_TIPO_FMT) and
    R.Contains(Format(MismosHEX, ['xFF00A152', -16735918])), Copy(R, 1, 600));
  R := Plano(Llama('delphi_designer', ['path', Pf, 'command', 'set', 'component', 'Edit1', 'prop', 'TextSettings.FontColor',
    'value', 'xFF00A152']));
  Check('T2 lo que propone entra: xFF00A152 se escribe', not Fallo(R) and
    TalCual(Pf).Contains('TextSettings.FontColor = xFF00A152'), Copy(R, 1, 600));
  R := Plano(Llama('delphi_designer', ['path', Pv, 'command', 'set', 'component', 'Label1', 'prop', 'Width', 'value',
    '$FFFFFFF0']));
  Check('T3 un Integer sin forma x: solo con su signo, -16', Es(R, SR_DESIGNER_SET_TIPO_FMT) and
    R.Contains(Format(Mismos_, [-16])) and not R.Contains(TrozoDeFormato(SF_DESIGNER_MISMOS_32_BITS_HEX_FMT, 1)),
    Copy(R, 1, 600));
  var P4 := Fmx('UF4', '    TextSettings.FontColor = $FF00A152'#13#10);
  R := Plano(Llama('delphi_designer', ['path', P4, 'command', 'lint'], 240));
  Check('T4 el lint de un FMX a mano con $FF00A152 propone xFF00A152 y -16735918', R.Contains('xFF00A152') and
    R.Contains('-16735918'), Copy(R, 1, 900));
  R := Plano(Llama('delphi_designer', ['path', Pv, 'command', 'set', 'component', 'Label1', 'prop', 'Width', 'value',
    '-2147483649']));
  Check('T5 control: lo que no cabe ni sin signo no propone nada', Es(R, SR_DESIGNER_SET_TIPO_FMT) and
    not R.Contains(TrozoDeFormato(SF_DESIGNER_MISMOS_32_BITS_FMT, 0).TrimLeft([';', ' '])), Copy(R, 1, 600));
end;

initialization
  Apunta('valor_32_bits_120', 'los mismos 32 bits de un valor que no cabe con signo 120 (DSGN-093)', TValor32Bits120);

end.
