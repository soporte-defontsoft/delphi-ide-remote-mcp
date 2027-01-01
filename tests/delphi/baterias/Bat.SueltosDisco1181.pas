unit Bat.SueltosDisco1181;

{ Un sustituto SUELTO que YA esta en el disco (1.18.1, revisor de version).

  La 1.18.1 niega en todo escritor medio caracter del texto NUEVO (EncodeText
  estricto). Pero el juez de la ida y vuelta (BytesVuelvenIgual) y la
  escritura del fichero entero codificaban tambien lo que ya estaba: un UTF-16
  con un D800 suelto en una linea que nadie toca dejo de editarse por ningun
  escritor (EDIT-038), y delphi_move lo movia sin poder reescribir su cabecera
  (MOVE-016), cuando la 1.18.0 lo editaba conservando sus bytes. Solo en
  UTF-16: el lector de los demas nunca da un suelto (lee U+FFFD).

    S1  delphi_read de un UTF-16 con un suelto: sin READ-007; delphi_edit de
        OTRA linea: se escribe y el fichero queda byte a byte igual salvo esa
        linea
    S2  ...y lo mismo con delphi_textedit, adduses y una tanda (edits)
    S3  el changeset aplica un edit en ese fichero
    S4  delphi_move de la unit: llega byte a byte (desde V19 de la 1.23 un move no
        reescribe la cabecera; antes la reescribia, y con el suelto daba MOVE-016),
        y su cabecera se edita despues con delphi_edit, con el suelto en su sitio
    S5  designer set en un .dfm UTF-16 con un suelto en el Caption: desde A28
        de la 1.23 el disenador no edita un form que el IDE no carga (DSGN-122),
        y to-text, que si lo lee, niega el suelto (DSGN-147); el fichero, intacto.
        (Antes: se escribia, y el juez del orden - set before=, insert - daba
        EDIT-078 con su copia temporal estricta; revisor propio de la 1.18.1)
    S6  el texto NUEVO sigue negandose: un segundo suelto igual, y uno
        distinto, EDIT-078 sin escribir nada
    S7  control: un UTF-8 con BOM y una secuencia CESU (se lee U+FFFD) sigue
        siendo EDIT-038, sin escribir

  De tests\python\test_sueltos_disco_1181.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  D800 = #$D800;

type
  TSueltosDisco1181 = class(TPrueba)
  strict private
    function U16(const ElTexto: string): string;
    function De16(const B: string): string;
    procedure Guarda(const Ruta: string; const B: string);
    function LeeUno(const Ruta: string): string;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TSueltosDisco1181.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

{ UTF-16 LE con BOM y CRLF; un sustituto suelto del texto va tal cual. }
function TSueltosDisco1181.U16(const ElTexto: string): string;
begin
  Result := 'ÿþ' + AUtf16(ElTexto.Replace(#10, #13#10));
end;

function TSueltosDisco1181.De16(const B: string): string;
begin
  Result := (DeUtf16(B.Substring(2))).Replace(#13#10, #10);
end;

procedure TSueltosDisco1181.Guarda(const Ruta: string; const B: string);
begin
  EscribeCrudo(Ruta, B);
end;

function TSueltosDisco1181.LeeUno(const Ruta: string): string;
begin
  Exit(Crudo(Ruta));
end;

procedure TSueltosDisco1181.Mide;
begin
  Arranca([], 400);
  var Unit_ := 'unit U16;'#10#10'interface'#10#10'// suelto: ' + D800 + '''
     aqui
    const A = 1;

    implementation

    end.

    ''';
  // S1
  var U := Jaula + '\U16.pas';
  Guarda(U, U16(Unit_));
  var R := Llama('delphi_read', ['path', U]);
  Check('S1 delphi_read de un UTF-16 con un suelto: sin READ-007 (sus bytes vuelven iguales)', not Fallo(R) and
    not Es(R, SN_READ_BYTES_NO_VUELVEN_FMT), Copy(R, 1, 300));
  R := Llama('delphi_edit', ['path', U, 'old', 'const A = 1;', 'new', 'const A = 2;']);
  Check('S1 delphi_edit de OTRA linea: se escribe, y el fichero es el mismo salvo esa linea (el suelto, en sus bytes)',
    not Fallo(R) and (LeeUno(U) = U16(Unit_.Replace('A = 1', 'A = 2'))), Copy(R, 1, 300));
  // S2
  var T := Jaula + '\notas.txt';
  var TXT := 'uno ' + D800 + #10'dos'#10;
  Guarda(T, U16(TXT));
  R := Llama('delphi_textedit', ['path', T, 'old', 'dos', 'new', 'tres']);
  Check('S2 delphi_textedit de otra linea: se escribe y el suelto se queda', not Fallo(R) and
    (LeeUno(T) = U16(TXT.Replace('dos', 'tres'))), Copy(R, 1, 300));
  R := Llama('delphi_edit', ['path', U, 'adduses', 'System.SysUtils', 'section', 'interface']);
  var TLeido := De16(LeeUno(U));
  Check('S2 ...adduses en esa unit, y el suelto se queda', not Fallo(R) and TLeido.Contains('System.SysUtils') and
    TLeido.Contains('// suelto: ' + D800 + ' aqui'), Copy(R, 1, 300));
  R := Llama('delphi_edit', ['path', U, 'edits', Lista([Obj(['old', 'const A = 2;', 'new', 'const A = 3;'])])]);
  TLeido := De16(LeeUno(U));
  Check('S2 ...y una tanda (edits)', not Fallo(R) and TLeido.Contains('A = 3') and
    TLeido.Contains('// suelto: ' + D800 + ' aqui'), Copy(R, 1, 300));
  // S3
  var Cid := IdDeChangeset(Llama('delphi_changeset', ['command', 'begin']));
  Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', U, 'old', 'const A = 3;', 'new',
    'const A = 4;']);
  var P := Llama('delphi_changeset', ['command', 'preview', 'id', Cid]);
  var C := Llama('delphi_changeset', ['command', 'commit', 'id', Cid]);
  TLeido := De16(LeeUno(U));
  Check('S3 el changeset aplica un edit en ese fichero, y el suelto se queda', Abre(C, SN_CHANGESET_COMMITTED_FMT) and
    TLeido.Contains('A = 4') and TLeido.Contains(D800), Format('%s | %s', [Copy(P, 1, 200), Copy(C, 1, 200)]));
  // S4
  var DOS := Jaula + '\Dos16.pas';
  var Antes := LeeUno(U);
  R := Llama('delphi_move', ['path', U, 'dest', DOS]);
  Check('S4 delphi_move de la unit: llega byte a byte, con el suelto', not Fallo(R) and Existe(DOS) and (LeeUno(DOS) = Antes),
    Copy(R, 1, 300));
  R := Llama('delphi_edit', ['path', DOS, 'old', 'unit U16;', 'new', 'unit Dos16;']);
  if Existe(DOS) then
    TLeido := De16(LeeUno(DOS))
  else
    TLeido := '';
  Check('S4 ...y su cabecera se edita: unit Dos16 y el suelto se queda', not Fallo(R) and TLeido.StartsWith('unit Dos16;') and
    TLeido.Contains(D800), Copy(R, 1, 300));
  // S5
  var F := Jaula + '\F16.dfm';
  var Form := '''
    object Form1: TForm1
      Left = 0
      Top = 0
      Caption = 'ab
    ''' + D800 + '''
    cd'
      ClientHeight = 200
      ClientWidth = 300
      object Label0: TLabel
        Left = 8
        Top = 8
        Caption = 'cero'
      end
      object Label1: TLabel
        Left = 8
        Top = 30
        Caption = 'uno'
      end
    end

    ''';
  Guarda(F, U16(Form));
  Escribe(Jaula + '\F16.pas', Crlf('''
    unit F16;

    interface

    uses
      Vcl.Forms, Vcl.StdCtrls, Vcl.Controls, System.Classes;

    type
      TForm1 = class(TForm)
        Label0: TLabel;
        Label1: TLabel;
      end;

    var
      Form1: TForm1;

    implementation

    {$R *.dfm}

    end.

    '''));
  R := Llama('delphi_designer', ['command', 'set', 'path', F, 'component', 'Form1', 'prop', 'Left', 'value', '10'], 400);
  Check('S5 designer set en un .dfm UTF-16 con un suelto en el Caption: DSGN-122 (el IDE no lo carga) y el fichero ' +
      'intacto, el suelto incluido', Abre(R, SR_DSGN_FORM_ANCHO_NO_CARGA_FMT) and (LeeUno(F) = U16(Form)), Copy(R, 1, 400));
  R := Llama('delphi_designer', ['command', 'to-text', 'path', F], 400);
  Check('S5 ...y to-text, que si lo convierte: DSGN-147 por el suelto y el fichero intacto',
    Abre(R, SR_DSGN_FORM_SUELTO_BINARIO_FMT) and R.Contains('D800') and (LeeUno(F) = U16(Form)), Copy(R, 1, 400));
  // S6
  Antes := LeeUno(DOS);
  var R1 := Llama('delphi_edit', ['path', DOS, 'old', 'const A = 4;', 'new', 'const A = 5; // ' + D800]);
  var R2 := Llama('delphi_edit', ['path', DOS, 'old', 'const A = 4;', 'new', 'const A = 5; // '#$DC00]);
  Check('S6 el texto NUEVO sigue negandose: otro suelto igual y uno distinto, EDIT-078 sin escribir',
    Abre(R1, SR_EDIT_CARACTERES_NO_CABEN_FMT) and Abre(R2, SR_EDIT_CARACTERES_NO_CABEN_FMT) and (LeeUno(DOS) = Antes),
    Format('%s | %s', [Copy(R1, 1, 200), Copy(R2, 1, 200)]));
  // S7
  var C8 := Jaula + '\Cesu.pas';
  var Cesu := 'ï»¿unit Cesu;'#13#10#13#10'interface'#13#10#13#10'// í '#$0080#13#10'const A = ' +
      '1;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
  Guarda(C8, Cesu);
  R := Llama('delphi_edit', ['path', C8, 'old', 'const A = 1;', 'new', 'const A = 2;']);
  Check('S7 control: un UTF-8 con BOM y una secuencia CESU sigue siendo EDIT-038, sin escribir',
    Abre(R, SR_EDIT_BYTES_NO_VUELVEN_FMT) and (LeeUno(C8) = Cesu), Copy(R, 1, 300));
  // sys.exit: la carpeta se borra en el finally
end;

initialization
  Apunta('sueltos_disco_1181', 'sueltos en disco 1181 battery', TSueltosDisco1181);

end.
