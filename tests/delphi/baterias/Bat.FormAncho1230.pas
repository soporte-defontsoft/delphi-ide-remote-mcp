unit Bat.FormAncho1230;

{ Un form de TEXTO en UTF-16 o UTF-32 NO lo carga el IDE (A28 de la 1.23).

  Medido con el juez el 24-oct-2026 (David, en el IDE): el editor deja GUARDAR
  un .dfm en UTF-16 LE, UTF-16 BE o UTF-32, y al reabrirlo el disenador dice
  "Error creating form in Unit2.dfm: Invalid stream format"; dcc lo niega
  (E2161). La RTL lo dice por construccion (System.Classes): TestStreamFormat
  toma un $FF inicial por binario y FE FF / 00 00 FE FF por desconocido, y
  TParser niega todo BOM que no sea el de UTF-8. El servidor IMITABA al juez:
  convertia el form (UTF-16 a UTF-8, UTF-32 a UTF-16) ANTES de preguntar al
  parser, y asi lint daba CLEAN, preview lo dibujaba, los escritores escribian
  y DSGN-121 decia "The IDE opens it". Ahora el parser recibe los bytes tal
  cual y la respuesta dice la causa y la salida: command=to-text, que lo deja
  como lo escribe el IDE (David, 24-oct: un form asi ya no se abre en el IDE).

    L  lint de un form ancho (los cuatro): no CLEAN, con la salida
    P  preview: negado, sin PNG, con la salida
    S  set en UTF-16 LE / I insert en UTF-16 BE / D delete en UTF-32 LE: negados
       y el .dfm y el .pas intactos
    B  to-binary de un form ancho: negado con la salida, intacto
    T  to-text de un form ancho: el texto que escribe el IDE (ASCII, el acento
       como #243), sin BOM ancho, con copia; lint CLEAN despues; la unit (en
       UTF-8 con BOM, como la guarda el IDE) byte a byte igual
    T2 (guarda) to-text de un form UTF-8 con BOM: "ya es texto"
    T3 to-text de un UTF-16 con medio caracter: DSGN-147 y el form intacto
    T4 to-text de un .fmx en UTF-16: tambien se convierte (DSGN-013 lo negaba:
       "a .fmx is always text", y la salida de DSGN-122 era un muro)
    E  delphi_edit de un form UTF-16 LE: escribe (es el editor de texto) y la
       nota dice la salida, no "The IDE opens it"
    A1 preview de una hija UTF-8 con el ANCESTRO en UTF-32: nombra UBase.dfm
       como el que el IDE no carga, no "no form file"
    A2 lo mismo con el ancestro en UTF-16 LE (produccion lo dibujaba con el)
    A3 insert en esa hija (ancestro UTF-32): la nota nombra UBase.dfm
    G  (guardas) UTF-8 con BOM y ANSI: lint CLEAN, preview dibuja, set escribe,
       to-binary convierte

  De tests\python\test_form_ancho_1230.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  SALIDA = 'command=to-text';
  FORM_2 = 'object FormA: TFormA'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Caption = ''Configuración'''#13#10'  ' +
      'ClientHeight = 100'#13#10'  ClientWidth = 200'#13#10'  object Button1: TButton'#13#10'    Left = 8'#13#10'    ' +
      'Top = 8'#13#10'    Width = 75'#13#10'    Height = 25'#13#10'    Caption = ''Button1'''#13#10'    TabOrder = ' +
      '0'#13#10'  end'#13#10'end'#13#10;
  LA_USES = '  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls';

type
  TFormAncho1230 = class(TPrueba)
  strict private
    BaseDFM: string;
    HijaDFM: string;
    procedure Unidad(const D: string; const Nombre: string; const Clase: string; const Campos: string = '    Button1: ' +
        'TButton;'#13#10; const Ancestro: string = 'TForm'; const MasUses: string = '');
    function Form(const D: string; const Nombre: string; const Contenido: string): string;
    function Ancho(const D: string; const Nombre: string; const Bom: string; const Codec: string; const ElTexto: string = FORM_2): string;
    function BytesDe(const P: string): string;
    function Dsg(const A: array of const): string;
    function Pngs(const D: string): TArray<string>;
    function Familia(const D: string; const Bom: string; const Codec: string): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TFormAncho1230.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

procedure TFormAncho1230.Unidad(const D: string; const Nombre: string; const Clase: string; const Campos: string = '    ' +
    'Button1: TButton;'#13#10; const Ancestro: string = 'TForm'; const MasUses: string = '');
begin
  EscribeCrudo(D + '\' + Nombre + '.pas', Format('unit ' +
      '%s;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'%s%s;'#13#10#13#10'type'#13#10'  %s = class(%s)'#13#10'%s  ' +
      'end;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10,
    [Nombre, LA_USES, MasUses, Clase, Ancestro, Campos]));
end;

function TFormAncho1230.Form(const D: string; const Nombre: string; const Contenido: string): string;
begin
  CreaCarpeta(D);
  var P := D + '\' + Nombre + '.dfm';
  EscribeCrudo(P, Contenido);
  Unidad(D, Nombre, 'TFormA');
  Result := P;
end;

function TFormAncho1230.Ancho(const D: string; const Nombre: string; const Bom: string; const Codec: string; const ElTexto: string = FORM_2): string;
begin
  Result := Form(D, Nombre, Bom + Codifica(ElTexto, Codec));
end;

function TFormAncho1230.BytesDe(const P: string): string;
begin
  Result := Crudo(P);
end;

function TFormAncho1230.Dsg(const A: array of const): string;
begin
  Result := Llama('delphi_designer', A, 300);
end;

function TFormAncho1230.Pngs(const D: string): TArray<string>;
begin
  if TDirectory.Exists(D) then
    Result := LosQue(Nombres(D), function(const F: string): Boolean
begin
  Result := F.ToLower.EndsWith('.png');
end)
  else
    Result := nil;
end;

function TFormAncho1230.Familia(const D: string; const Bom: string; const Codec: string): string;
begin
  CreaCarpeta(D);
  EscribeCrudo(D + '\UBase.dfm', Bom + Codifica(BaseDFM, Codec));
  Unidad(D, 'UBase', 'TFormBase', '    Panel1: TPanel;'#13#10'    Button1: TButton;'#13#10'    Button2: TButton;'#13#10);
  var H := D + '\UHija.dfm';
  EscribeCrudo(H, HijaDFM);
  Unidad(D, 'UHija', 'TFormHija', '', 'TFormBase', ', UBase');
  Result := H;
end;

procedure TFormAncho1230.Mide;
var
  Antes: string;
  AntesPas: string;
  B: string;
  Bom: string;
  Codec: string;
  D: string;
  Enc: string;
  Etiqueta_: string;
  H: string;
  Sale: string;
  P: string;
  Pas: string;
  R: string;
begin
  Arranca([], 600);
  var Filas1: TArray<TArray<string>> := [
    ['utf16le', 'ÿþ', 'utf-16-le'],
    ['utf16be', 'þÿ', 'utf-16-be'],
    ['utf32le', 'ÿþ'#0#0, 'utf-32-le'],
    ['utf32be', #0#0'þÿ', 'utf-32-be']];
  for var Fila in Filas1 do
  begin
    Enc := Fila[0];
    Bom := Fila[1];
    Codec := Fila[2];
    D := Jaula + '\' + Enc;
    P := Ancho(D, 'U' + Enc, Bom, Codec);
    R := Dsg(['command', 'lint', 'path', P]);
    Check(Format('L %s: lint no da CLEAN y dice la salida (%s)', [Enc, SALIDA]), not Es(R, SN_DESIGNER_LINT_OK_FMT) and
      R.Contains(SALIDA), Copy(R, 1, 400));
    Sale := D + '\png';
    CreaCarpeta(Sale);
    R := Dsg(['command', 'preview', 'path', P, 'out', Sale + '\']);
    Check(Format('P %s: preview negado, sin PNG, con la salida', [Enc]), Rechazado(R) and (Pngs(Sale) = nil) and
      R.Contains(SALIDA), Copy(R, 1, 400));
    Antes := BytesDe(P);
    R := Dsg(['command', 'to-binary', 'path', P]);
    Check(Format('B %s: to-binary negado con la salida, el form intacto', [Enc]), Rechazado(R) and R.Contains(SALIDA) and
      (BytesDe(P) = Antes), Copy(R, 1, 400));
  end;
  // S, I, D: los escritores del disenador no escriben un form que el IDE no carga
  for var Caso in ['S set', 'I insert', 'D delete'] do
  begin
    var I := IndexStr(Caso, ['S set', 'I insert', 'D delete']);
    Enc := Filas1[I][0];
    D := Jaula + '\escribe_' + Enc;
    P := Ancho(D, 'UE' + Enc, Filas1[I][1], Filas1[I][2]);
    Pas := ChangeFileExt(P, '.pas');
    Antes := BytesDe(P);
    AntesPas := BytesDe(Pas);
    case I of
      0: R := Dsg(['path', P, 'command', 'set', 'component', 'Button1', 'prop', 'Left', 'value', '20']);
      1: R := Dsg(['path', P, 'command', 'insert', 'classname', 'TButton', 'component', 'Button2']);
      2: R := Dsg(['path', P, 'command', 'delete', 'component', 'Button1']);
    end;
    Check(Format('%s en %s: negado con la salida; el .dfm y el .pas intactos', [Caso, Enc]), Rechazado(R) and
      R.Contains(SALIDA) and (BytesDe(P) = Antes) and (BytesDe(Pas) = AntesPas), Copy(R, 1, 400));
  end;
  // T: to-text de un form ancho = el texto que escribe el IDE
  var Filas2: TArray<TArray<string>> := [
    ['utf16le', 'ÿþ', 'utf-16-le'],
    ['utf16be', 'þÿ', 'utf-16-be'],
    ['utf32le', 'ÿþ'#0#0, 'utf-32-le'],
    ['utf32be', #0#0'þÿ', 'utf-32-be']];
  for var Fila in Filas2 do
  begin
    Enc := Fila[0];
    Bom := Fila[1];
    Codec := Fila[2];
    D := Jaula + '\' + 'totext_' + Enc;
    P := Ancho(D, 'UT' + Enc, Bom, Codec);
    Pas := P.Substring(0, Length(P) - 4) + '.pas';
    // leido ANTES: open('wb') lo vacia
    var SinBom := BytesDe(Pas);
    // la unit en UTF-8 con BOM, como la guarda el IDE
    EscribeCrudo(Pas, 'ï»¿' + SinBom);
    AntesPas := BytesDe(Pas);
    R := Dsg(['command', 'to-text', 'path', P]);
    B := BytesDe(P);
    var SinBomAncho := not (B.StartsWith('ÿþ') or B.StartsWith('þÿ') or B.StartsWith(#0#0'þÿ'));
    var ElTexto := SinMarca(DeUtf8(B));
    Check(Format('T %s: to-text lo deja como lo escribe el IDE (sin BOM ancho, el acento como #243, Button1 dentro)', [Enc]),
      not Fallo(R) and SinBomAncho and ElTexto.Contains('Caption = ''Configuraci''#243''n''') and
      ElTexto.Contains('object Button1: TButton') and (Veces(#13#10, ElTexto) = Veces(#10, ElTexto)),
      Dice([Copy(R, 1, 300), Copy(B, 1, 80)]));
    var R2 := Dsg(['command', 'lint', 'path', P]);
    Check(Format('T %s: ...y lint lo da por CLEAN despues', [Enc]), Es(R2, SN_DESIGNER_LINT_OK_FMT), Copy(R2, 1, 300));
    Check(Format('T %s: ...y la unit (UTF-8 con BOM) no se toca: byte a byte igual', [Enc]), BytesDe(Pas) = AntesPas, '');
  end;
  D := Jaula + '\totext_utf8';
  P := Form(D, 'UT8', 'ï»¿' + AUtf8(FORM_2));
  R := Dsg(['command', 'to-text', 'path', P]);
  Check('T2 (guarda) to-text de un form UTF-8 con BOM: ya es texto, nada cambia', Abre(R, SN_DESIGNER_ALREADY_FMT),
    Copy(R, 1, 300));
  D := Jaula + '\totext_suelto';
  P := Ancho(D, 'UTS', 'ÿþ', 'utf-16-le', FORM_2.Replace('''Button1''', '''Bot'#$D800'n'''));
  Antes := BytesDe(P);
  R := Dsg(['command', 'to-text', 'path', P]);
  Check('T3 to-text de un UTF-16 con medio caracter: DSGN-147 y el form intacto', Rechazado(R) and
    Es(R, SR_DSGN_FORM_SUELTO_BINARIO_FMT) and (BytesDe(P) = Antes), Copy(R, 1, 300));
  D := Jaula + '\totext_fmx';
  CreaCarpeta(D);
  var FMX := D + '\UF.fmx';
  EscribeCrudo(FMX, 'ÿþ' + AUtf16('object FormF: TFormF'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  ClientHeight = ' +
      '200'#13#10'  ClientWidth = 300'#13#10'  FormFactor.Width = 320'#13#10'  FormFactor.Height = 480'#13#10'  ' +
      'FormFactor.Devices = [Desktop]'#13#10'  DesignerMasterStyle = 0'#13#10'  object Button1: TButton'#13#10'    ' +
      'Position.X = 8.000000000000000000'#13#10'    Position.Y = 8.000000000000000000'#13#10'    TabOrder = 0'#13#10'   ' +
      ' Text = ''Botón'''#13#10'  end'#13#10'end'#13#10));
  R := Dsg(['command', 'to-text', 'path', FMX]);
  B := BytesDe(FMX);
  Check('T4 to-text de un .fmx en UTF-16: se convierte al texto del IDE (sin BOM ancho, el acento como #243)',
    not Fallo(R) and not B.StartsWith('ÿþ') and B.Contains('Text = ''Bot''#243''n''') and
    B.Contains('object Button1: TButton'), Dice([Copy(R, 1, 300), Copy(B, 1, 60)]));
  R := Dsg(['command', 'to-binary', 'path', FMX]);
  Check('T4 ...y to-binary de un .fmx sigue negado: FireMonkey no tiene binario (DSGN-013)',
    Abre(R, SR_DESIGNER_FMX_ALWAYS_TEXT), Copy(R, 1, 300));
  // E: delphi_edit es el editor de texto: escribe, y la nota dice la salida
  D := Jaula + '\edit';
  P := Ancho(D, 'UED', 'ÿþ', 'utf-16-le');
  R := Llama('delphi_edit', ['path', P, 'old', '    Caption = ''Button1''', 'new', '    Caption = ''Boton1''']);
  B := BytesDe(P);
  Check('E delphi_edit en un form UTF-16 LE: escribe en UTF-16 LE y la nota dice la salida, no "The IDE opens it"',
    not Fallo(R) and B.StartsWith('ÿþ') and DeUtf16(B.Substring(2)).Contains('''Boton1''') and R.Contains(SALIDA) and
    not R.Contains('The IDE opens it'), Copy(R, 1, 500));
  // A: una hija en UTF-8 cuyo ANCESTRO esta en un form ancho
  BaseDFM := 'object FormBase: TFormBase'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Caption = ''Base'''#13#10'  ' +
      'ClientHeight = 200'#13#10'  ClientWidth = 300'#13#10'  object Panel1: TPanel'#13#10'    Left = 8'#13#10'    Top ' +
      '= 8'#13#10'    Width = 200'#13#10'    Height = 150'#13#10'    TabOrder = 0'#13#10'    object Button1: ' +
      'TButton'#13#10'      Left = 8'#13#10'      Top = 8'#13#10'      TabOrder = 0'#13#10'    end'#13#10'    object ' +
      'Button2: TButton'#13#10'      Left = 8'#13#10'      Top = 40'#13#10'      TabOrder = 1'#13#10'    end'#13#10'  ' +
      'end'#13#10'end'#13#10;
  HijaDFM := 'inherited FormHija: TFormHija'#13#10'  Caption = ''Hija'''#13#10'  inherited Panel1: TPanel'#13#10'    ' +
      'inherited Button1: TButton'#13#10'    end'#13#10'  end'#13#10'end'#13#10;
  for var Caso in ['A1', 'A2'] do
  begin
    var I := (if Caso = 'A1' then 2 else 0);
    Enc := Filas1[I][0];
    D := Jaula + '\familia_' + Enc;
    H := Familia(D, Filas1[I][1], Filas1[I][2]);
    Sale := D + '\png';
    CreaCarpeta(Sale);
    R := Dsg(['command', 'preview', 'path', H, 'out', Sale + '\']);
    Check(Format('%s preview de una hija UTF-8 con el ancestro en %s: nombra UBase.dfm como el que el IDE no carga, con la ' +
        'salida', [Caso, Enc]), R.Contains('UBase.dfm') and R.Contains(SALIDA), Copy(R, 1, 600));
  end;
  D := Jaula + '\familia_inserta';
  H := Familia(D, Filas1[2][1], Filas1[2][2]);
  R := Dsg(['command', 'insert', 'path', H, 'classname', 'TButton', 'component', 'Button9', 'parent', 'Panel1']);
  Check('A3 insert en una hija con el ancestro en UTF-32: la respuesta nombra UBase.dfm con la salida, no "no form file"',
    R.Contains('UBase.dfm') and R.Contains(SALIDA) and not R.Contains('has no form file'), Copy(R, 1, 700));
  // G: guardas, lo que el IDE si carga sigue igual
  var Filas3: TArray<TArray<string>> := [
    ['UTF-8 con BOM', 'ï»¿' + AUtf8(FORM_2)],
    ['ANSI', AAnsi(FORM_2)]];
  for var Fila in Filas3 do
  begin
    Etiqueta_ := Fila[0];
    var Contenido := Fila[1];
    D := Jaula + '\' + 'guarda_' + (Palabras(Etiqueta_)[0]).Replace('-', '');
    P := Form(D, 'UG', Contenido);
    R := Dsg(['command', 'lint', 'path', P]);
    Check(Format('G %s: lint CLEAN', [Etiqueta_]), Es(R, SN_DESIGNER_LINT_OK_FMT), Copy(R, 1, 300));
    Sale := D + '\png';
    CreaCarpeta(Sale);
    R := Dsg(['command', 'preview', 'path', P, 'out', Sale + '\']);
    Check(Format('G %s: preview dibuja', [Etiqueta_]), not Fallo(R) and (Length(Pngs(Sale)) = 1), Copy(R, 1, 300));
    R := Dsg(['command', 'set', 'path', P, 'component', 'Button1', 'prop', 'Left', 'value', '20']);
    Check(Format('G %s: set escribe', [Etiqueta_]), not Fallo(R) and BytesDe(P).Contains('Left = 20'), Copy(R, 1, 300));
    R := Dsg(['command', 'to-binary', 'path', P]);
    Check(Format('G %s: to-binary convierte', [Etiqueta_]), not Fallo(R) and (Copy(BytesDe(P), 1, 1) = 'ÿ'), Copy(R, 1, 300));
  end;
end;

initialization
  Apunta('form_ancho_1230', 'un form de texto ancho no lo carga el IDE: la causa y la salida, A28 de la 1.23', TFormAncho1230);

end.
