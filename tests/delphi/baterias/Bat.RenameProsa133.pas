unit Bat.RenameProsa133;

{ E2E battery for 1.33 - a string that IS a code name is told apart from prose that names it. Until 1.41 it blocked the
  rename (RENAME-020); since then it does not, and RENAME-051 puts it before the agent, with its line.

  Field report (an agent on a real FMX project, 9-dic-2026): renaming a routine was refused (RENAME-020)
  by the text of an exception that named the routine ('<Routine>: %s ...'), and the agent renamed 4 files by hand.
  Measured in that project (103 files): 24 such messages blocked the rename of 19 routines. The blocker is for what
  code looks up BY NAME at run time (FindComponent, MethodAddress, RTTI, FindType); now a string blocks when it IS a
  code name - one or several, dotted, separated by , ; or |, with an optional () - and one segment is the symbol
  (Lsp.Pascal.CadenaQueNombra); prose only warns (RENAME-007). The blocker names unit:line of each string: it said
  how many, not where.

    P1 prose in another unit ('Saluda: %s no ...'): applicable=true, RENAME-007 warns, no RENAME-051
    P2 the name alone ('Saluda'): RENAME-051 naming UOtra.pas:4, where the string is, and RENAME-007 does not count it
    P3 qualified ('UComun.Saluda'), P4 a list ('Saluda;Despide'), P5 an expression ('Owner.Saluda()'): RENAME-051 too
    P6 delphi_references: nameStringsCount / nameStrings with its line; stringMentionsCount still counts them all,
       prose included (what it said before)
    P7 apply with prose only: the code is renamed and the message keeps the old name, as a comment does
    P8 the name alone on the line that CLOSES a ( comment of two lines with an apostrophe inside: RENAME-051 too,
       naming UOtra.pas:5 - lexed alone, that line opened a false string at the apostrophe and the real one came out
       as code (D2 of the 1.33 reviewers; RED against the build of 10-dec 14:12)

  De tests\python\test_rename_prosa_133.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TRenameProsa133 = class(TPrueba)
  strict private
    Comun: string;
    Otra: string;
    procedure Guarda(const Ruta: string; const ElTexto: string);
    procedure OtraCon(const Cadena: string);
    function Renombra(const Modo: string = 'preview'): TJson;
  public
    procedure Mide; override;
  end;

procedure TRenameProsa133.Guarda(const Ruta: string; const ElTexto: string);
begin
  Escribe(Ruta, Crlf(ElTexto));
end;

procedure TRenameProsa133.OtraCon(const Cadena: string);
begin
  // la cadena va en la linea 4 (1-based) de UOtra
  Guarda(Otra, Format('unit UOtra;'#10'interface'#10'const'#10'  NOMBRE = ''%s'';'#10'implementation'#10'end.'#10, [Cadena]));
end;

function TRenameProsa133.Renombra(const Modo: string = 'preview'): TJson;
begin
  Result := TJson.De(Llama('delphi_rename_symbol',
    ['path', Comun, 'line', 2, 'character', 12, 'newname', 'Saludar', 'mode', Modo], 300));
end;

procedure TRenameProsa133.Mide;
begin
  Arranca([], 300);
  var D := Jaula + '\p';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'P', 'dir', D]);
  var Dproj := D + '\P.dproj';
  Comun := D + '\UComun.pas';
  var Uso := D + '\UsoZ.pas';
  Otra := D + '\UOtra.pas';
  Guarda(Comun, '''
    unit UComun;
    interface
    procedure Saluda;
    procedure Despide;
    implementation
    procedure Saluda;
    begin
    end;
    procedure Despide;
    begin
    end;
    end.

    ''');
  Guarda(Uso, '''
    unit UsoZ;
    interface
    procedure Llama;
    implementation
    uses UComun;
    procedure Llama;
    begin
      Saluda;
      Despide;
    end;
    end.

    ''');
  OtraCon('Saluda: %s no tiene ventana propia');
  for var U in [Uso, Comun, Otra] do
    Llama('delphi_config', ['command', 'add-unit', 'project', Dproj, 'path', U]);
  Llama('delphi_hover', ['path', Uso, 'line', 7, 'character', 4], 300);
  var J := Renombra;
  Check('P1 prosa en otra unidad: applicable=true, el aviso RENAME-007 y ningun RENAME-051', J['applicable'].Si and
    MatchStr('RENAME-007', Ids(string.Join(' ', J['warnings'].Textos))) and
    not Es(string.Join(' ', J['warnings'].Textos), SN_RENAME_STRINGS_FMT), Copy(J.Txt, 1, 600));
  var R := TJson.De(Llama('delphi_references', ['path', Comun, 'line', 2, 'character', 12], 300));
  Check('P6 references de la prosa: stringMentionsCount=1 (como antes) y sin nameStrings',
    (R['stringMentionsCount'].Num = 1) and not R.Trae('nameStringsCount') and not R.Trae('nameStrings'), Copy(R.Txt, 1, 600));
  OtraCon('Saluda');
  J := Renombra;
  var Dicho := string.Join(' ', J['warnings'].Textos);
  Check('P2 el nombre solo: RENAME-051 dice donde (UOtra.pas:4), y RENAME-007 no lo cuenta otra vez', J['applicable'].Si and
    Es(Dicho, SN_RENAME_STRINGS_FMT) and Dicho.Contains('UOtra.pas:4') and not Es(Dicho, SN_RENAME_MENTIONS_FMT), Copy(Dicho, 1, 600));
  R := TJson.De(Llama('delphi_references', ['path', Comun, 'line', 2, 'character', 12], 300));
  var Nom := R['nameStrings'];
  Check('P6 references: nameStringsCount=1 con su linea, y stringMentionsCount=1', (R['nameStringsCount'].Num = 1) and
    (Nom.Debe('[0]')['line'].Num = 4) and (R['stringMentionsCount'].Num = 1), Copy(R.Txt, 1, 600));
  var Filas1: TArray<TArray<string>> := [
    ['P3 cualificado', 'UComun.Saluda'],
    ['P4 una lista', 'Saluda;Despide'],
    ['P5 una expresion', 'Owner.Saluda()']];
  for var Fila in Filas1 do
  begin
    var Etiqueta_ := Fila[0];
    var Cadena := Fila[1];
    OtraCon(Cadena);
    J := Renombra;
    Check(Format('%s (''%s''): RENAME-051', [Etiqueta_, Cadena]), J['applicable'].Si and
      Es(string.Join(' ', J['warnings'].Textos), SN_RENAME_STRINGS_FMT), Copy(J.Txt, 1, 500));
  end;
  Guarda(Otra, '''
    unit UOtra;
    interface
    implementation
    { ver Saluda
      it's below } const NOMBRE = 'Saluda';
    end.

    ''');
  J := Renombra;
  Dicho := string.Join(' ', J['warnings'].Textos);
  Check('P8 el nombre solo en la linea que cierra un comentario { con apostrofo: RENAME-051 en UOtra.pas:5 (ROJO contra ' +
      'el build de las 14:12)', J['applicable'].Si and Es(Dicho, SN_RENAME_STRINGS_FMT) and Dicho.Contains('UOtra.pas:5'),
    Copy(J.Txt, 1, 600));
  OtraCon('Saluda: %s no tiene ventana propia');
  J := Renombra('apply');
  var Cod := TextoUtf8(Comun);
  var Txt := TextoUtf8(Otra);
  Check('P7 apply con solo prosa: el codigo cambia y el mensaje se queda con el nombre viejo', J['applied'].Si and
    Cod.Contains('procedure Saludar;') and Txt.Contains('Saluda: %s'), Copy(J.Txt, 1, 500));
end;

initialization
  Apunta('rename_prosa_133', 'a string that IS a code name, not prose 1.33', TRenameProsa133);

end.
