unit Bat.DesignerNombres1182;

{ H4 de Hermes (1.18.2, punto 9): las listas de nombres del disenador se
  cortaban a 40 SIN decirlo (MAX_NOMBRES): en un form de 161 componentes la de
  DSGN-078 parecia la entera. Ahora dicen cuantos faltan y donde verlos
  (command=tree), en sus dos usos: los componentes del form y los que caben en
  una referencia.

    M1 set sobre un componente que no existe: DSGN-078 lista 40 y dice
       "... and N more (command=tree ...)" con el N exacto (ROJO en produccion)
    M2 una referencia de otro tipo (FocusControl = una TLabel): la lista de los
       que caben dice tambien cuantos faltan (ROJO en produccion)
    M3 el control: un form con pocos componentes no lleva "more" (guarda)

  De tests\python\test_designer_nombres_1182.py. }

interface

implementation

uses
  System.SysUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  N_EDITS = 45;

type
  TDesignerNombres1182 = class(TPrueba)
  strict private
    function Form(const Nombre: string; N: Integer): string;
    function Faltan(const R: string): Integer;
  public
    procedure Mide; override;
  end;

function TDesignerNombres1182.Form(const Nombre: string; N: Integer): string;
begin
  var Bloques := string.Join('', CadaNumero(1, N, function(I: Integer): string
begin
  Result := Format('  object Edit%d: TEdit'#13#10'    Left = 8'#13#10'    Top = %d'#13#10'    Width = 121'#13#10'    ' +
      'Height = 23'#13#10'    TabOrder = %d'#13#10'  end'#13#10, [I, 8 + I * 4, I - 1]);
end));
  var Dfm := 'object FormM: TFormM'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Caption = ''M'''#13#10'  ClientHeight = ' +
      '400'#13#10'  ClientWidth = 400'#13#10'  object Label1: TLabel'#13#10'    Left = 200'#13#10'    Top = 8'#13#10'   ' +
      ' Width = 30'#13#10'    Height = 15'#13#10'    Caption = ''L'''#13#10'  end'#13#10 + Bloques + 'end'#13#10;
  var Campos := '    Label1: TLabel;'#13#10 + string.Join('', CadaNumero(1, N, function(I: Integer): string
begin
  Result := Format('    Edit%d: TEdit;'#13#10, [I]);
end));
  var Pas := Format('unit %s;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, ' +
      'System.Classes;'#13#10#13#10'type'#13#10'  TFormM = class(TForm)'#13#10'%s  ' +
      'end;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10, [Nombre, Campos]);
  var P := Jaula + '\' + Nombre + '.dfm';
  Escribe(P, Dfm, Ansi);
  Escribe(Jaula + '\' + Nombre + '.pas', Pas, Ansi);
  Result := P;
end;

function TDesignerNombres1182.Faltan(const R: string): Integer;
begin
  var M := TRegEx.Match(R, 'and (\d+) more \(command=tree');
  if M.Success then
    Result := StrToInt(M.Groups[1].Value)
  else
    Result := -1; // no lo dice
end;

procedure TDesignerNombres1182.Mide;
begin
  Arranca([], 240);
  var P := Form('UM1', N_EDITS);
  var R := Llama('delphi_designer', ['path', P, 'command', 'set', 'component', 'NoExiste', 'prop', 'Caption', 'value', 'x'],
    240);
  // el form, Label1 y los Edit
  var Total := 1 + 1 + N_EDITS;
  Check(Format('M1 DSGN-078 en un form de %d: dice "and %d more (command=tree ...)"', [Total, Total - 40]),
    Abre(R, SR_DESIGNER_COMPONENTE_NO_ESTA_FMT) and (Faltan(R) = Total - 40), Cola(R, 300));
  R := Llama('delphi_designer', ['path', P, 'command', 'set', 'component', 'Label1', 'prop', 'FocusControl', 'value',
    'Label1'], 240);
  // la negativa del TIPO de la referencia (DSGN-107), no otra que liste los nombres del form con "and N more" (revisor de
  // baterias, 18-oct-2026)
  Check('M2 la lista de los que caben en la referencia dice tambien cuantos faltan',
    Abre(R, SR_DESIGNER_REFERENCIA_TIPO_FMT) and (Faltan(R) > 0), Cola(R, 300));
  P := Form('UM3', 3);
  R := Llama('delphi_designer', ['path', P, 'command', 'set', 'component', 'NoExiste', 'prop', 'Caption', 'value', 'x'], 240);
  Check('M3 el control: con pocos componentes la lista va entera y sin "more"',
    Abre(R, SR_DESIGNER_COMPONENTE_NO_ESTA_FMT) and (Faltan(R) = -1) and R.Contains('Edit3'), Cola(R, 300));
end;

initialization
  Apunta('designer_nombres_1182', 'designer: listas de nombres sin tope callado 1182 (H4)', TDesignerNombres1182);

end.
