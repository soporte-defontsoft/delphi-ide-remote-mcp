unit Bat.StylesLintPasJaulaV173j;

{ V173j (1.23.1): delphi_styles lint lee el designer de un .pas por la puerta de leer.

  El lint recorre el proyecto y cada .fmx/.pas pasa por la puerta (ReadPathDenied) antes de
  leerse: uno que niega se salta. Pero el codigo de una unidad (StyleLookup := '...') pregunta a
  SU designer si toma sus estilos de un StyleBook (V153), y ese designer se leia sin preguntar
  antes y sin try: un UMain.fmx que es un enlace duro (la puerta lo niega, GUARD-042) hacia saltar
  la negativa del lector como excepcion y el lint de TODO el proyecto salia GUARD-042 (medido
  contra 9aeba62; sin el StyleLookup en el codigo, el mismo proyecto daba su lint). Oraculo no
  habia: el lector pasa por la puerta. Ahora un designer que la puerta niega, o que no se deja
  leer, no se lee: su codigo no se juzga y la form va aparte, como una cuyo StyleBook no se lee.

    J0 preparacion: los dos enlaces duros a fuera se pudieron crear
    J3 el lint contesta (no GUARD-042 del proyecto entero) (ROJA contra 9aeba62)
    J1 la respuesta para UMain es la MISMA con el enlace a un form de fuera sin StyleBook que con
       uno con StyleBook (guarda: no depende de lo de fuera)
    J2 ...y es la de un form que no se lee: 'nada' no se da por falta, la form va aparte (ROJA)
    C1 (control) un UMain.fmx de VERDAD (sin enlace) y sin StyleBook: 'nada' sale sin estilo

  De tests\python\test_styles_lint_pas_jaula_v173j.py. }

interface

implementation

uses
  Winapi.Windows, System.SysUtils, Bat.Arnes, Bat.Prueba;

type
  TStylesLintPasJaulaV173j = class(TPrueba)
  strict private
    STY: string;
    function Enlace(const Nuevo: string; const Existente: string): Boolean;
    procedure Veredicto(out ASale1: TArray<string>; out ASale2: string);
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TStylesLintPasJaulaV173j.Ayudantes: TArray<string>;
begin
  Result := [CONVERSOR];
end;

function TStylesLintPasJaulaV173j.Enlace(const Nuevo: string; const Existente: string): Boolean;
begin
  Result := CreateHardLink(PChar(Nuevo), PChar(Existente), nil);
end;

{ ('nada' dado por falta, UMain aparte) de un lint del proyecto }
procedure TStylesLintPasJaulaV173j.Veredicto(out ASale1: TArray<string>; out ASale2: string);
begin
  var R := Llama('delphi_styles', ['command', 'lint', 'path', STY], 180);
  var J := TJson.De(R);
  var Falta := J['lookupsWithoutStyle'].Txt.Contains('nada');
  var Aparte := J['formsWithAStyleBook'].Txt.Contains('UMain');
  ASale1 := [BoolToStr(Falta, True), BoolToStr(Aparte, True)];
  ASale2 := R;
end;

procedure TStylesLintPasJaulaV173j.Mide;
begin
  var Fuera := OtraCarpeta('styles_lint_pas_v173j-fuera');
  var Proj := Jaula + '\proj';
  STY := Proj + '\Styles';
  CreaCarpeta(STY);
  CreaCarpeta(Fuera);
  Escribe(STY + '\Tema.style', 'object TStyleContainer'#13#10'  object TRectangle'#13#10'    StyleName = ' +
      '''cardstyle'''#13#10'  end'#13#10'end'#13#10);
  Escribe(Proj + '\UMain.pas', 'unit UMain;'#13#10'interface'#13#10'uses FMX.Forms, FMX.StdCtrls;'#13#10'type'#13#10'  ' +
      'TFormMain = class(TForm)'#13#10'    Button1: TButton;'#13#10'    procedure Pon;'#13#10'  ' +
      'end;'#13#10'implementation'#13#10'{$R *.fmx}'#13#10'procedure TFormMain.Pon;'#13#10'begin'#13#10'  ' +
      'Button1.StyleLookup := ''nada'';'#13#10'end;'#13#10'end.'#13#10);
  var SIN := Fuera + '\sin.fmx';
  var CON_ := Fuera + '\con.fmx';
  Escribe(SIN, 'object FormMain: TFormMain'#13#10'  Caption = ''x'''#13#10'end'#13#10);
  Escribe(CON_, 'object FormMain: TFormMain'#13#10'  StyleBook = StyleBook1'#13#10'  object StyleBook1: ' +
      'TStyleBook'#13#10'  end'#13#10'end'#13#10);
  var FMX := Proj + '\UMain.fmx';
  Arranca([], 180);
  try
    var OkSin := Enlace(FMX, SIN);
    var VSin: TArray<string>;
    var RSin: string;
    Veredicto(VSin, RSin);
    // quita ESTE nombre (el enlace); el de fuera queda
    Borra(FMX);
    var OkCon := Enlace(FMX, CON_);
    var VCon: TArray<string>;
    var RCon: string;
    Veredicto(VCon, RCon);
    Borra(FMX);
    Check('J0 preparacion: los dos enlaces duros a fuera se pudieron crear', OkSin and OkCon);
    Check('J3 el lint del proyecto contesta: un designer que la puerta niega no lo tumba entero', not Fallo(RSin) and
      not Fallo(RCon) and RSin.Contains('stylesDir'), Dice([Copy(RSin, 1, 300), Copy(RCon, 1, 300)]));
    Check('J1 la respuesta para UMain no depende de lo que hay en el form de fuera', Iguales(VSin, VCon),
      Dice([Junta(VSin), Junta(VCon), Copy(RSin, 1, 400), Copy(RCon, 1, 400)]));
    Check('J2 ...y es la de un form que no se lee: nada no es una falta, la form va aparte',
      Iguales(VSin, [BoolToStr(False, True), BoolToStr(True, True)]) and
      Iguales(VCon, [BoolToStr(False, True), BoolToStr(True, True)]), Dice([Junta(VSin), Junta(VCon)]));
    // C1 control: un UMain.fmx de verdad, sin StyleBook: el codigo se juzga
    Escribe(FMX, 'object FormMain: TFormMain'#13#10'  Caption = ''x'''#13#10'end'#13#10);
    var VReal: TArray<string>;
    var RReal: string;
    Veredicto(VReal, RReal);
    Check('C1 (control) un UMain.fmx de verdad sin StyleBook: nada sale sin estilo',
      Iguales(VReal, [BoolToStr(True, True), BoolToStr(False, True)]), Dice([Junta(VReal), Copy(RReal, 1, 400)]));
  finally
    Cierra(Srv);
  end;
end;

initialization
  Apunta('styles_lint_pas_jaula_v173j', 'V173j styles lint: el designer de un .pas por la puerta', TStylesLintPasJaulaV173j);

end.
