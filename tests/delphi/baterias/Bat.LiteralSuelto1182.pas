unit Bat.LiteralSuelto1182;

{ Medio caracter (un sustituto suelto) en el VALOR de cadena de un form no se
  escribe (1.18.2, punto 4: el sustituto suelto que llega por el JSON). Los
  escritores de texto ya lo negaban (EDIT-078: delphi_edit, textedit, create,
  el preview del changeset), pero designer set y styles set lo pasan a literal
  con TrozosDeLiteral - '#55296', ASCII - y el codificador ya no lo ve: medido en
  produccion el 13-oct, Caption = 'a'#55296'b' en un .dfm y Hint en un .style.
  Ahora la puerta que recibe el valor pregunta a SueltoEnLiteral (EL lector del
  suelto de la casa, SiguienteSuelto) antes de componer: DSGN-146.

    L1 designer set con el suelto en crudo ('a\ud800b'): DSGN-146, intacto
    L2 designer set con el suelto como #55296 dentro del literal: DSGN-146
    L3 el control: un PAR valido (un emoji) se escribe, como el IDE: #55357#56832
    L4 styles set con el suelto: DSGN-146, intacto
    L5 el control de styles: el par valido se escribe
    N1-N4 los NOMBRES (designer set Name, insert, styles StyleName, styles
       clone) con el suelto: no se escriben (los niega su validacion de nombre)

  R8 del revisor del punto 4: un suelto que YA estaba en el valor se negaba igual
  que uno nuevo; los escritores cuentan por valor (SustitutoNuevo) y el literal
  tambien:
    R1 designer set de un Caption que ya era 'a'#55296'b' a 'a'#55296'bc': se
       escribe, con el suelto como estaba (ROJO en produccion: DSGN-146)
    R2 ...y con DOS (uno ya estaba, otro nuevo): DSGN-146 (se cuentan)
    R3 styles set del mismo caso: se escribe (ROJO en produccion)

  De tests\python\test_literal_suelto_1182.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  S_ = #$D800;
  PAR = #$D83D#$DE00;

type
  TLiteralSuelto1182 = class(TPrueba)
  strict private
    DFM: string;
    PAS: string;
    Style: string;
    function Form(const Nombre: string = 'UD'): string;
    function Estilo(const Nombre: string = 'E'): string;
  public
    procedure Mide; override;
  end;

function TLiteralSuelto1182.Form(const Nombre: string = 'UD'): string;
begin
  var D := Jaula + '\' + Nombre + '.dfm';
  EscribeCrudo(D, DFM);
  EscribeCrudo(Jaula + '\' + Nombre + '.pas', PAS.Replace('unit UD;', AUtf8(Format('unit %s;', [Nombre]))));
  Result := D;
end;

function TLiteralSuelto1182.Estilo(const Nombre: string = 'E'): string;
begin
  var P := Jaula + '\' + Nombre + '.style';
  EscribeCrudo(P, Style);
  Result := P;
end;

procedure TLiteralSuelto1182.Mide;
begin
  DFM := 'object FormD: TFormD'#13#10'  object Label1: TLabel'#13#10'    Caption = ''x'''#13#10'  end'#13#10'end'#13#10;
  PAS := 'unit UD;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  Vcl.Forms, Vcl.StdCtrls;'#13#10#13#10'type'#13#10' ' +
      ' TFormD = class(TForm)'#13#10'    Label1: TLabel;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'{$R ' +
      '*.dfm}'#13#10#13#10'end.'#13#10;
  Style := 'object TStyleContainer'#13#10'  object TLayout'#13#10'    StyleName = ''cardstyle'''#13#10'    Hint = ' +
      '''x'''#13#10'  end'#13#10'end'#13#10;
  Arranca([], 120);
  var D := Form('UL1');
  var R := Llama('delphi_designer', ['path', D, 'command', 'set', 'component', 'Label1', 'prop', 'Caption', 'value', '''a' +
    S_ + 'b''']);
  Check('L1 designer set con medio caracter en crudo: DSGN-146 y el form intacto', Abre(R, SR_DSGN_LITERAL_SUELTO_FMT) and
    (Crudo(D) = DFM), Copy(R, 1, 300));
  D := Form('UL2');
  R := Llama('delphi_designer', ['path', D, 'command', 'set', 'component', 'Label1', 'prop', 'Caption', 'value',
    '''a''#55296''b''']);
  Check('L2 designer set con medio caracter como #55296 en el literal: DSGN-146 y el form intacto',
    Abre(R, SR_DSGN_LITERAL_SUELTO_FMT) and (Crudo(D) = DFM), Copy(R, 1, 300));
  D := Form('UL3');
  R := Llama('delphi_designer', ['path', D, 'command', 'set', 'component', 'Label1', 'prop', 'Caption', 'value', '''a' + PAR +
    'b''']);
  Check('L3 el control: un par valido se escribe como el IDE (#55357#56832)', not Fallo(R) and
    Crudo(D).Contains('''a''#55357#56832''b'''), Dice([Copy(R, 1, 200), Crudo(D)]));
  var P := Estilo('L4');
  var Antes := Crudo(P);
  R := Llama('delphi_styles', ['path', P, 'command', 'set', 'style', 'cardstyle', 'prop', 'Hint', 'value', '''a' + S_ + 'b''']);
  Check('L4 styles set con medio caracter: DSGN-146 y el estilo intacto', Abre(R, SR_DSGN_LITERAL_SUELTO_FMT) and
    (Crudo(P) = Antes), Copy(R, 1, 300));
  P := Estilo('L5');
  R := Llama('delphi_styles', ['path', P, 'command', 'set', 'style', 'cardstyle', 'prop', 'Hint', 'value', '''a' + PAR +
    'b''']);
  Check('L5 el control de styles: el par valido se escribe (#55357#56832)', not Fallo(R) and Crudo(P).Contains('#55357#56832'),
    Dice([Copy(R, 1, 200), Crudo(P)]));
  // los NOMBRES: su validacion los niega (SU negativa, no una cualquiera: revisor de baterias, 18-oct-2026); que no se
  // escriban
  D := Form('UN1');
  R := Llama('delphi_designer', ['path', D, 'command', 'set', 'component', 'Label1', 'prop', 'Name', 'value', 'Bot' + S_]);
  Check('N1 designer set Name con medio caracter: negado por su nombre (DSGN-095) y el form intacto',
    Es(R, SR_DESIGNER_NOMBRE_INVALIDO_FMT) and (Crudo(D) = DFM), Copy(R, 1, 300));
  D := Form('UN2');
  R := Llama('delphi_designer', ['path', D, 'command', 'insert', 'classname', 'TButton', 'component', 'Bot' + S_]);
  Check('N2 designer insert con un nombre con medio caracter: negado por su nombre (DSGN-095) y el form intacto',
    Es(R, SR_DESIGNER_NOMBRE_INVALIDO_FMT) and (Crudo(D) = DFM), Copy(R, 1, 300));
  P := Estilo('N3');
  Antes := Crudo(P);
  R := Llama('delphi_styles', ['path', P, 'command', 'set', 'style', 'cardstyle', 'prop', 'StyleName', 'value', '''card' +
    S_ + '''']);
  Check('N3 styles set StyleName con medio caracter: negado por su nombre (STYLE-006) y el estilo intacto',
    Es(R, SR_STYLES_NAME_CHARS_FMT) and (Crudo(P) = Antes), Copy(R, 1, 300));
  var ConSuelto := DFM.Replace('Caption = ''x''', 'Caption = ''a''#55296''b''');
  D := Form('UR1');
  EscribeCrudo(D, ConSuelto);
  R := Llama('delphi_designer', ['path', D, 'command', 'set', 'component', 'Label1', 'prop', 'Caption', 'value',
    '''a''#55296''bc''']);
  Check('R1 designer set de un valor que YA tenia el suelto, cambiando otra letra: se escribe', not Fallo(R) and
    Crudo(D).Contains('''a''#55296''bc'''), Dice([Copy(R, 1, 300), Crudo(D)]));
  EscribeCrudo(D, ConSuelto);
  R := Llama('delphi_designer', ['path', D, 'command', 'set', 'component', 'Label1', 'prop', 'Caption', 'value',
    '''a''#55296#55296''b''']);
  Check('R2 ...con uno que estaba y otro NUEVO: DSGN-146 y el form intacto', Abre(R, SR_DSGN_LITERAL_SUELTO_FMT) and
    (Crudo(D) = ConSuelto), Copy(R, 1, 300));
  P := Estilo('R3');
  EscribeCrudo(P, Style.Replace('Hint = ''x''', 'Hint = ''a''#55296''b'''));
  R := Llama('delphi_styles', ['path', P, 'command', 'set', 'style', 'cardstyle', 'prop', 'Hint', 'value',
    '''a''#55296''bc''']);
  Check('R3 styles set de un valor que YA tenia el suelto: se escribe', not Fallo(R) and
    Crudo(P).Contains('''a''#55296''bc'''), Dice([Copy(R, 1, 300), Crudo(P)]));
  P := Estilo('N4');
  Antes := Crudo(P);
  R := Llama('delphi_styles', ['path', P, 'command', 'clone', 'style', 'cardstyle', 'name', 'otra' + S_]);
  Check('N4 styles clone con un nombre con medio caracter: negado por su nombre (STYLE-006) y el estilo intacto',
    Es(R, SR_STYLES_NAME_CHARS_FMT) and (Crudo(P) = Antes), Copy(R, 1, 300));
end;

initialization
  Apunta('literal_suelto_1182', 'literal sin medio caracter 1182', TLiteralSuelto1182);

end.
