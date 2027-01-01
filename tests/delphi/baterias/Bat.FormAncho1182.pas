unit Bat.FormAncho1182;

{ Un form de TEXTO en UTF-16 o UTF-32: dcc no lo compila (RLINK32, E2161,
  medido el 9-oct-2026) y el IDE NO lo carga ("Invalid stream format", medido
  el 24-oct-2026; decia que lo abria: A28 de la 1.23): DSGN-121. Lo decian lint y los
  escritores del disenador (insert/set/delete) y preview; delphi_edit, su tanda
  (edits) y el changeset escriben el mismo form y lo callaban (1.18.2, punto 4,
  B1; medido en produccion el 13-oct: delphi_edit sobre un .dfm UTF-16 escribia
  sin la nota y designer set la daba). Ahora la nota tiene UN compositor
  (Lsp.DesignerBin.NotaDeFormAncho) y la dice tambien el juicio del form de los
  escritores genericos (Lsp.JuicioDeForms.DesignerLint).

    W1 delphi_edit sobre un .dfm UTF-16 LE: escribe y dice DSGN-121
    W2 ...su tanda (edits): igual
    W3 delphi_changeset que edita el .dfm: igual
    W4 delphi_edit sobre un .dfm UTF-32 LE: igual
    W5 el control: delphi_edit sobre un .dfm UTF-8 con BOM no la dice
    W6 designer set: desde A28 de la 1.23 lo niega (DSGN-122) y no escribe

  Y lo del revisor propio del punto 4 (13-oct):
    W7 una tanda que deja el parser quejandose (una cadena sin cerrar) dice la
       nota UNA vez: cada entrada la traia tras su *** (R5). Desde H6 (el juicio
       del form, una vez al final) el aviso del parser sale una vez tambien
    W8 un changeset que edita dos Unit1.dfm de dos carpetas da DOS notas, cada
       una en la linea de su ruta: se deduplicaba por el nombre (R6)
    W9 el gemelo de W7 en el changeset: dos pasos sobre un UTF-16, la nota UNA
       vez (R5, su lado del changeset; con H6, el juicio tambien)

  De tests\python\test_form_ancho_1182.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  FORM = 'object FormW: TFormW'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  Caption = ''Ancho'''#13#10'  ClientHeight = ' +
      '100'#13#10'  ClientWidth = 200'#13#10'end'#13#10;
  PAS = 'unit {u};'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  Vcl.Forms;'#13#10#13#10'type'#13#10'  TFormW = ' +
      'class(TForm)'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'{{$R *.dfm}}'#13#10#13#10'end.'#13#10;

type
  TFormAncho1182 = class(TPrueba)
  strict private
    function Par(const Nombre: string; const CodLeido: string): string;
    function LeeUno(const P: string; const CodLeido: string): string;
  public
    procedure Mide; override;
  end;

{ La marca con la que empieza el fichero en esa codificacion, y como la llama Codifica. }
function Marca(const ACod: string): string;
begin
  if ACod = 'utf16' then
    Exit(#$FF#$FE);
  if ACod = 'utf32' then
    Exit(#$FF#$FE#0#0);
  Exige(ACod = 'utf8bom', 'una codificacion que no conozco: ' + ACod);
  Result := #$EF#$BB#$BF;
end;

function Pagina(const ACod: string): string;
begin
  if ACod = 'utf16' then
    Exit('utf-16-le');
  if ACod = 'utf32' then
    Exit('utf-32-le');
  Exige(ACod = 'utf8bom', 'una codificacion que no conozco: ' + ACod);
  Result := 'utf-8';
end;

function TFormAncho1182.Par(const Nombre: string; const CodLeido: string): string;
begin
  var Bom := Marca(CodLeido);
  EscribeCrudo(Jaula + '\' + Nombre + '.pas', Rellena(PAS, ['u', Nombre]));
  var P := Jaula + '\' + Nombre + '.dfm';
  EscribeCrudo(P, Bom + Codifica(FORM, Pagina(CodLeido)));
  Result := P;
end;

function TFormAncho1182.LeeUno(const P: string; const CodLeido: string): string;
begin
  var Bom := Marca(CodLeido);
  Result := Descodifica(Crudo(P).Substring(Length(Bom)), Pagina(CodLeido));
end;

procedure TFormAncho1182.Mide;
begin
  Arranca([], 120);
  // exito es no fallar: not mc.rechazado dejaba pasar un INTERNAL despues de escribir (revisor de baterias de la 1.27)
  var P := Par('UW1', 'utf16');
  var R := Llama('delphi_edit', ['path', P, 'old', '  Caption = ''Ancho''', 'new', '  Caption = ''Ancho1''']);
  Check('W1 delphi_edit sobre un .dfm UTF-16: escribe y dice DSGN-121', not Fallo(R) and
    LeeUno(P, 'utf16').Contains('''Ancho1''') and Es(R, SN_DSGN_FORM_ANCHO_FMT), Copy(R, 1, 400));
  P := Par('UW2', 'utf16');
  R := Llama('delphi_edit', ['path', P, 'edits',
    Lista([Obj(['old', '  Caption = ''Ancho''', 'new', '  Caption = ''Ancho2''']),
    Obj(['old', '  Left = 0', 'new', '  Left = 4'])])]);
  Check('W2 la tanda (edits) sobre un .dfm UTF-16: escribe y dice DSGN-121, una vez', not Fallo(R) and
    LeeUno(P, 'utf16').Contains('''Ancho2''') and Es(R, SN_DSGN_FORM_ANCHO_FMT) and (Veces('UW2.dfm is a text form', R) = 1),
    Copy(R, 1, 400));
  P := Par('UW3', 'utf16');
  var Cid := IdDeChangeset(Llama('delphi_changeset', ['command', 'begin']));
  Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', P, 'old', '  Caption = ''Ancho''', 'new',
    '  Caption = ''Ancho3''']);
  Llama('delphi_changeset', ['command', 'preview', 'id', Cid]);
  R := Llama('delphi_changeset', ['command', 'commit', 'id', Cid]);
  Check('W3 delphi_changeset que edita un .dfm UTF-16: escribe y dice DSGN-121, una vez', not Fallo(R) and
    LeeUno(P, 'utf16').Contains('''Ancho3''') and Es(R, SN_DSGN_FORM_ANCHO_FMT) and (Veces('UW3.dfm is a text form', R) = 1),
    Copy(R, 1, 400));
  P := Par('UW4', 'utf32');
  R := Llama('delphi_edit', ['path', P, 'old', '  Caption = ''Ancho''', 'new', '  Caption = ''Ancho4''']);
  Check('W4 delphi_edit sobre un .dfm UTF-32: escribe y dice DSGN-121', not Fallo(R) and
    LeeUno(P, 'utf32').Contains('''Ancho4''') and Es(R, SN_DSGN_FORM_ANCHO_FMT), Copy(R, 1, 400));
  P := Par('UW5', 'utf8bom');
  R := Llama('delphi_edit', ['path', P, 'old', '  Caption = ''Ancho''', 'new', '  Caption = ''Ancho5''']);
  Check('W5 el control: delphi_edit sobre un .dfm UTF-8 con BOM NO dice DSGN-121', not Fallo(R) and
    LeeUno(P, 'utf8bom').Contains('''Ancho5''') and not Es(R, SN_DSGN_FORM_ANCHO_FMT), Copy(R, 1, 400));
  P := Par('UW6', 'utf16');
  R := Llama('delphi_designer', ['path', P, 'command', 'set', 'component', 'FormW', 'prop', 'Caption', 'value', '''Ancho6''']);
  Check('W6 designer set sobre un .dfm UTF-16: DSGN-122 (el IDE no lo carga) y no escribe',
    Abre(R, SR_DSGN_FORM_ANCHO_NO_CARGA_FMT) and not LeeUno(P, 'utf16').Contains('''Ancho6'''), Copy(R, 1, 400));
  // W7 la tanda con avisos *** en cada entrada: la nota una vez
  P := Par('UW7', 'utf16');
  R := Llama('delphi_edit', ['path', P, 'edits',
    Lista([Obj(['old', '  Caption = ''Ancho''', 'new', '  Caption = ''Ancho7']),
    Obj(['old', '  Left = 0', 'new', '  Left = 4']), Obj(['old', '  Top = 0', 'new', '  Top = 4'])])]);
  Check('W7 una tanda de 3 entradas con avisos *** (el parser) sobre un .dfm UTF-16: la nota UNA vez', not Fallo(R) and
    LeeUno(P, 'utf16').Contains('''Ancho7') and (Veces('***', R) >= 1) and (Veces('UW7.dfm is a text form', R) = 1),
    Dice([Veces('***', R), Veces('UW7.dfm is a text form', R), Copy(R, 1, 600)]));
  // W8 dos forms con el mismo nombre en dos carpetas, en un changeset: dos notas
  var Ps: TArray<string> := nil;
  for var Sub in ['a', 'b'] do
  begin
    var D := Jaula + '\' + Sub;
    CreaCarpeta(D);
    var Bom := Marca('utf16');
    EscribeCrudo(D + '\Unit1.pas', Rellena(PAS, ['u', 'Unit1']));
    Ps := Ps + [D + '\Unit1.dfm'];
    EscribeCrudo(Ps[High(Ps)], Bom + Codifica(FORM, Pagina('utf16')));
  end;
  Cid := IdDeChangeset(Llama('delphi_changeset', ['command', 'begin']));
  for var I := 0 to High(Ps) do
  begin
    Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', Ps[I], 'old', '  Caption = ''Ancho''', 'new',
      Format('  Caption = ''Ancho8%d''', [I])]);
  end;
  Llama('delphi_changeset', ['command', 'preview', 'id', Cid]);
  R := Llama('delphi_changeset', ['command', 'commit', 'id', Cid]);
  Check('W8 un changeset con a\Unit1.dfm y b\Unit1.dfm (UTF-16): DOS notas, una por carpeta', not Fallo(R) and
    (Veces('Unit1.dfm is a text form', R) = 2) and Todos(TArray<string>.Create('a', 'b'), function(const Sub: string): Boolean
begin
  Result := Alguno(R.Split([#10]), function(const L: string): Boolean
begin
  Result := L.Contains(Sub + '\Unit1.dfm: ') and L.Contains('is a text form');
end);
end), Copy(R, 1, 800));
  // W9 el changeset con avisos *** en sus pasos: la nota una vez
  P := Par('UW9', 'utf16');
  Cid := IdDeChangeset(Llama('delphi_changeset', ['command', 'begin']));
  Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', P, 'old', '  Caption = ''Ancho''', 'new',
    '  Caption = ''Ancho9']);
  Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', P, 'old', '  Left = 0', 'new',
    '  Left = 9']);
  Llama('delphi_changeset', ['command', 'preview', 'id', Cid]);
  R := Llama('delphi_changeset', ['command', 'commit', 'id', Cid]);
  Check('W9 un changeset de 2 pasos con avisos *** (el parser) sobre un .dfm UTF-16: la nota UNA vez', not Fallo(R) and
    LeeUno(P, 'utf16').Contains('''Ancho9') and (Veces('***', R) >= 1) and (Veces('UW9.dfm is a text form', R) = 1),
    Dice([Veces('***', R), Veces('UW9.dfm is a text form', R), Copy(R, 1, 800)]));
end;

initialization
  Apunta('form_ancho_1182', 'form ancho DSGN-121 1182', TFormAncho1182);

end.
