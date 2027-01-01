unit Bat.DesignerNil1182;

{ H1 de Hermes (1.18.2, punto 9): designer set value=nil en una propiedad de
  TEXTO escribia el literal 'nil' (StyleLookup = 'nil' en un FMX; Caption = 'nil'
  aqui). nil, sin comillas, solo vacia una REFERENCIA a otro componente (el IDE
  no escribe una referencia vacia: la linea se quita), y la descripcion decia
  "nil to clear one", que se lee como "quitar la propiedad". Ahora se niega donde
  la propiedad no es una referencia (DSGN-148), con los dos caminos: 'nil' entre
  comillas si es el texto; quitar la linea de la propiedad, delphi_edit.

    N1 set Caption=nil (una cadena): DSGN-148 y el form intacto
       (ROJO en produccion: escribia Caption = 'nil')
    N2 ...lo mismo por props (Caption=nil;Left=8): DSGN-148, nada escrito
       (todo o nada; ROJO en produccion)
    N3 el remedio: Caption='nil' entre comillas escribe el texto (guarda)
    N4 el control: PopupMenu=nil (una referencia) quita la linea (guarda)

  De tests\python\test_designer_nil_1182.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TDesignerNil1182 = class(TPrueba)
  strict private
    DFM: string;
    PAS: string;
    function Form(const Nombre: string): string;
  public
    procedure Mide; override;
  end;

function TDesignerNil1182.Form(const Nombre: string): string;
begin
  var D := Jaula + '\' + Nombre + '.dfm';
  EscribeCrudo(D, DFM);
  EscribeCrudo(Jaula + '\' + Nombre + '.pas', PAS.Replace('unit UN;', AUtf8(Format('unit %s;', [Nombre]))));
  Result := D;
end;

procedure TDesignerNil1182.Mide;
begin
  DFM := 'object FormN: TFormN'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Caption = ''N'''#13#10'  ClientHeight = ' +
      '100'#13#10'  ClientWidth = 200'#13#10'  object Button1: TButton'#13#10'    Left = 8'#13#10'    Top = 8'#13#10'   ' +
      ' Width = 75'#13#10'    Height = 25'#13#10'    Caption = ''x'''#13#10'    PopupMenu = PopupMenu1'#13#10'    ' +
      'TabOrder = 0'#13#10'  end'#13#10'  object PopupMenu1: TPopupMenu'#13#10'    Left = 96'#13#10'    Top = 8'#13#10' ' +
      ' end'#13#10'end'#13#10;
  PAS := 'unit UN;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.Menus, ' +
      'System.Classes;'#13#10#13#10'type'#13#10'  TFormN = class(TForm)'#13#10'    Button1: TButton;'#13#10'    ' +
      'PopupMenu1: TPopupMenu;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10;
  Arranca([], 240);
  var D := Form('UN1');
  var R := Llama('delphi_designer', ['path', D, 'command', 'set', 'component', 'Button1', 'prop', 'Caption', 'value', 'nil'],
    240);
  Check('N1 set Caption=nil en una cadena: DSGN-148 y el form intacto', Abre(R, SR_DESIGNER_SET_NIL_FMT) and (Crudo(D) = DFM),
    Dice([Copy(R, 1, 300), Cola(Crudo(D), 120)]));
  D := Form('UN2');
  R := Llama('delphi_designer', ['path', D, 'command', 'set', 'component', 'Button1', 'props', 'Caption=nil;Left=16'], 240);
  Check('N2 lo mismo por props: DSGN-148 y nada escrito (todo o nada)', Es(R, SR_DESIGNER_SET_NIL_FMT) and Rechazado(R) and
    (Crudo(D) = DFM), Copy(R, 1, 300));
  D := Form('UN3');
  R := Llama('delphi_designer', ['path', D, 'command', 'set', 'component', 'Button1', 'prop', 'Caption', 'value', '''nil'''],
    240);
  Check('N3 el remedio: Caption=''nil'' entre comillas escribe ese texto', not Fallo(R) and
    Crudo(D).Contains('    Caption = ''nil'''#13#10), Copy(R, 1, 300));
  D := Form('UN4');
  R := Llama('delphi_designer', ['path', D, 'command', 'set', 'component', 'Button1', 'prop', 'PopupMenu', 'value', 'nil'],
    240);
  // (revisor de baterias, 18-oct-2026) la LINEA entera: un PopupMenu = nil escrito seguia verde
  Check('N4 el control: PopupMenu=nil (una referencia) quita su linea', not Fallo(R) and not Crudo(D).Contains('PopupMenu ='),
    Copy(R, 1, 300));
end;

initialization
  Apunta('designer_nil_1182', 'designer set nil 1182 (H1)', TDesignerNil1182);

end.
