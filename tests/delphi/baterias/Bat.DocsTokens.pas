unit Bat.DocsTokens;

{ E2E battery for v1.13.0 - what an agent pays in tokens (the token reviewer
  of 4-oct-2026: ~27K fixed per session, tools/list 26.9K of it).

    T1  tools/list stays under its budget: 110.000 characters since 1.38, measured on the WHOLE surface - every
        destination declared and a vault, whose five vault_* used to come on top without anybody counting them (99.995
        without, 105.217 with; David, 23-dic-2026: some agents load every tool, the lazy ones or not, "vamos a hacerlo
        bien y a subirlo a 110"). Before: 100.000 without the vault since 1.33 (David, 10-dic-2026: "bajalo para estar
        alerta"), when a bench of the descriptions against a small local model took it to 96.514 with no loss.
        Before: 120.000 since 1.32.0 (David, 7-dic-2026, when flatten took
        it to 116.219 even written short: "subelo a 120"). Before: 116.000 since 1.32.0 (David, 7-dic-2026, on the
        closing list:
        L2, "a non-visual only goes on the form" was left out of insert's description to fit 115.000; the house
        rule is that what was measured is not cut to fit, the budget goes up). Before: 115.000 since 1.29.3 (David,
        21-nov-2026, on the three capabilities of its point B - delphi_read limit/tail,
        tree component=, delphi_build out=, +474 to 110.461: "subelo, o empezaremos a
        perder detalles que los modelos pequenos necesitan", and then "a 115, y asi
        tendremos un poco de margen"). Before: 110.000 since 1.29 (David,
        6-nov-2026: "tenemos nuevas tools, sube a 110k" - delphi_db and delphi_api;
        measured with every destination declared: 105.389 with delphi_db's first
        command alone, 93.840 with none). Before: 105.000 (105.592 with the
        1.12.1; 100.000 until 1.20.0, which closed at 99.964). Raising it is a
        decision, not an accident: David, 17-oct-2026, "if we can save, we save;
        if we lose quality, 105k" - the 1.20.1 added 1.047 and gave back 767 by
        rewriting shared texts shorter (100.244); the last 244 were what agents
        use (prop's named constants, set-output in every configuration, get-sdk
        "not per project", which test_docs_static keeps). The 1.22.0 closed at
        104.996; the 1.22.1 added 562 (insert/set as the IDE's writer stores
        them, upload's sha256) and gave back 638 by rewriting shared texts
        shorter - the capture's inline and maxwidth, the path of the position
        tools - and its own new ones (104.920). The 1.23.1 reached 105.545 with
        V152 (lint's colorsWithoutAlpha) and gave back 696 in delphi_styles
        alone: its "command" repeated what its description says of each
        command, and the description said twice what an edit leaves (104.849).
    T2  the fields of an "edits" entry - read from EDIT-012, the list the engine
        itself checks (Lsp.Patch.CAMPOS_DE_UNA_EDICION) - are ALL named in the
        long description (delphi_edit) and in the short one (delphi_textedit).
        The copy of 2026-09-20 drifted; the short one exists since 1.13.0.
    T3  delphi_search groups the hits by file: the path once per file.
    T4  delphi_read of a clean file says "audit=clean accents=N", without the
        six counters; of a file with mixed line endings, the counters.
    T5  delphi_edit's echo of a clean file: ONE audit line, no before/after;
        of a file with mixed line endings, before and after.
    T6  the backup path goes once: the second edit of the day says "already
        existed" without the path.
    T7  LIST-009 is one line.
    T8  delphi_symbols of a FOLDER stops at its size cap and NAMES what is left
        out (LSP-034); a small folder has no notShown.
    T9  delphi_symbols mode=full: no selectionRange equal to its range, no
        empty children, no empty detail.
    T10 tools/list is the same, byte for byte, after the other calls and in a
        second process with another client: it is the head of the prompt of a
        client that loads it whole, and a prompt cache reads it all again from
        the first character that changes (measured on 16-oct against Strata).

  De tests\python\test_docs_tokens.py. }

interface

implementation

uses
  System.SysUtils, Lsp.Papelera, Bat.Ide, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  PRESUPUESTO = 110000;

type
  TDocsTokens = class(TPrueba)
  strict private
    Tools: TJson;
    function Prop(const Tool: string; const P: string): TJson;
    function NotaFuera(N: Integer; Nombra: Integer): string;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TDocsTokens.SitioDelExe: string;
begin
  Result := '';
end;

function TDocsTokens.Prop(const Tool: string; const P: string): TJson;
begin
  var T := Primero(Tools.Lista, function(const X: TJson): Boolean
begin
  Result := (X.Debe('name').Txt = Tool);
end);
  Result := T['inputSchema']['properties'][P]['description'];
end;

function TDocsTokens.NotaFuera(N: Integer; Nombra: Integer): string;
begin
  Result := TrozoDeFormato(SN_SYMBOLS_DIGEST_FUERA_FMT, 1, [IntToStr(N), IntToStr(Nombra)]);
end;

procedure TDocsTokens.Mide;
var
  I: Integer;
begin
  // la superficie ENTERA, lo mas que puede cargar un cliente: a donde ir con delphi_adb y delphi_desktop (B10 de la 1.28) y un
  // vault que se escribe (revisor de baterias de la 1.38). Sin una de las dos, T1 mediria de menos
  var Srv_: TCliente := Arranca(['DELPHI_MCP_ROOTS=' + Base] + SuperficieEntera(Base), 180, '', '', 'tokens');
  Tools := TJson.De(Srv_.Entera('tools/list', Obj([]))).Debe('result').Debe('tools');
  var TAM := Length(Tools.Txt);
  Writeln(Format('NOTA: tools/list son %d caracteres (%d tools); quedan %d', [TAM, Length(Tools.Lista), PRESUPUESTO - TAM]));
  Check('T1 tools/list por debajo de su presupuesto (110.000 caracteres)', TAM < PRESUPUESTO, IntToStr(TAM));
  // ...y es la entera: sin una tool, el tope se cumpliria solo
  var Nombres_ := Cada(Tools.Lista, function(const T: TJson): string
begin
  Result := T.Debe('name').Txt;
end);
  Check('T1b ...medido con todas: las vault_*, las de escritorio y las de datos',
    (Length(LosQue(Nombres_, function(const N: string): Boolean
begin
  Result := N.StartsWith('vault_');
end)) = 5) and
    (Menos(['delphi_adb', 'delphi_desktop', 'delphi_db', 'delphi_api'], Nombres_) = nil), Junta(Ordena(Nombres_)));
  // T2: los campos, de la boca del motor
  var TXT := Base + '\campos.txt';
  Escribe(TXT, 'uno'#10'dos'#10);
  var R := Llama('delphi_textedit', ['path', TXT, 'edits', EnJson(Lista([Obj(['zzz', '1'])]))]);
  var M := TRegEx.Match(R, 'fields of an edit are: (.+?) \(all');
  var Campos: TArray<string>;
  if M.Success then
    Campos := Cada(M.Groups[1].Value.Split([',']), function(C: string): string
begin
  Result := C.Trim;
end)
  else
    Campos := nil;
  Check('T2 EDIT-012 dice los campos de una entrada', Length(Campos) >= 7, Copy(R, 1, 300));
  for var Tool in ['delphi_edit', 'delphi_textedit'] do
  begin
    var D := Prop(Tool, 'edits');
    // entre comillas, como los escribe la descripcion: \bnew\b casaba la palabra inglesa en cualquier frase (revision de la
    // 1.13.0)
    var Faltan := LosQue(Campos, function(const C: string): Boolean
begin
  Result := not D.Trae(Format('"%s"', [C]));
end);
    Check(Format('T2 %s.edits nombra todos los campos', [Tool]), (Campos <> nil) and (Faltan = nil), Junta(Faltan));
  end;
  // T2b: el eco de una tanda que borra la ultima linea no tiene la forma de una cita (N|texto): '3| (line removed)' se leia
  // como una linea que decia eso (revision de paisaje de la 1.13.0)
  var Tres := Base + '\tres.txt';
  // (sin salto al final: con el, la que queda detras es una linea vacia y el eco la cita a ella)
  Escribe(Tres, 'uno'#10'dos'#10'tres');
  R := Llama('delphi_textedit', ['path', Tres, 'edits', EnJson(Lista([Obj(['old', 'tres', 'delete', True])]))]);
  Check('T2b el eco de una linea borrada dice (line N removed), no N| (line removed)', R.Contains('(line 3 removed)') and
    not R.Contains('| (line removed)'), Copy(R, 1, 300));
  // ...y CON salto al final igual: lo de detras del ultimo salto no es una linea, y el eco citaba ese hueco como '3|'
  // (revision de la 1.13.0)
  Escribe(Tres, '''
    uno
    dos
    tres

    ''');
  R := Llama('delphi_textedit', ['path', Tres, 'edits', EnJson(Lista([Obj(['old', 'tres', 'delete', True])]))]);
  Check('T2b con salto final: tambien (line 3 removed), no la cita de un hueco', R.Contains('(line 3 removed)') and
    not TRegEx.Match(R, '(?m)^\s*3\|\s*$').Success, Copy(R, 1, 300));
  // T3: la ruta, una vez por fichero
  var PAS := Base + '\Agujas.pas';
  Escribe(PAS, Crlf('''
    unit Agujas;
    interface
    const A1 = 1; // aguja
    const A2 = 2; // aguja
    implementation
    end.

    '''));
  R := Llama('delphi_search', ['root', Base, 'query', '// aguja']);
  var J := TJson.De(R);
  var Fs := DeCadaGrupo(J);
  Check('T3 search agrupa por fichero: un grupo con sus dos aciertos y la ruta una vez', (J['total'].Num = 2) and
    (Length(Fs) = 1) and (Length(Fs[0]['hits'].Lista) = 2) and
    Todos(Fs[0].Debe('hits').Textos, function(const H: string): Boolean
begin
  Result := not H.Contains('path');
end) and (Veces('Agujas.pas', R) = 1), Copy(R, 1, 400));
  // T4: la cabecera de una lectura
  R := Llama('delphi_read', ['path', PAS]);
  Check('T4 read de un fichero limpio: audit=clean, sin los contadores', (Lineas(R)[0]).Contains('audit=clean accents=0') and
    not R.Contains('loneLF='), Lineas(R)[0]);
  var MIX := Base + '\Mezcla.pas';
  EscribeCrudo(MIX, 'unit Mezcla;'#13#10'interface'#10'implementation'#13#10'end.'#13#10);
  R := Llama('delphi_read', ['path', MIX]);
  Check('T4 read de uno con saltos mezclados: los contadores enteros', (Lineas(R)[0]).Contains('loneLF=1') and
    not R.Contains('audit=clean'), Lineas(R)[0]);
  // T5 y T6: el eco de una escritura
  R := Llama('delphi_edit', ['path', PAS, 'old', 'interface', 'new', 'interface // uno']);
  Check('T5 edit de un fichero limpio: una linea de auditoria, sin antes/despues', R.Contains('audit=clean') and
    not R.Contains('before:') and not R.Contains('after:'), Copy(R, 1, 400));
  // 'already existed (the first one of today stays)'
  var YAExistia := SF_EDIT_COPIA_YA_EXISTIA;
  Check('T6 la primera edicion del dia dice donde quedo la copia', R.Contains(PAPELERA) and not R.Contains(YAExistia),
    Copy(R, 1, 400));
  R := Llama('delphi_edit', ['path', PAS, 'old', 'interface // uno', 'new', 'interface // dos']);
  Check('T6 la segunda dice que ya existia, sin repetir la ruta', R.Contains(YAExistia) and not R.Contains(PAPELERA),
    Copy(R, 1, 400));
  R := Llama('delphi_edit', ['path', MIX, 'old', 'implementation', 'new', 'implementation // x']);
  Check('T5 edit de uno con saltos mezclados: antes y despues, con los contadores', R.Contains('before:') and
    R.Contains('after:') and R.Contains('loneLF='), Copy(R, 1, 400));
  // T7
  R := Llama('delphi_list', ['root', Base]);
  var Nota := TJson.De(R)['maskNote'];
  Check('T7 LIST-009 en una linea', Es(Nota.Txt, SN_LIST_DEFAULT_MASK) and (Length(Nota.Lista) < 90), Nota.Txt);
  // T8: el resumen de una carpeta, por tamano
  var Grande := Base + '\grande';
  CreaCarpeta(Grande);
  for I := 0 to 11 do
    Escribe(Grande + '\' + Format('U%.2d.pas', [I]),
      Crlf(Format('unit U%.2d;'#10'interface'#10'const'#10, [I]) +
      string.Join('', CadaNumero(0, 59, function(K: Integer): string
begin
  Result := Format('  CONSTANTE_LARGA_NUMERO_%.3d = %d;'#10, [K, K]);
end)) + 'implementation'#10'end.'#10));
  J := TJson.De(Llama('delphi_symbols', ['path', Grande]));
  var Fuera := J['notShown'];
  Check('T8 una carpeta grande se corta por tamano y NOMBRA lo que falta (LSP-034)', (J['total'].Num = 12) and Fuera.Algo and
    (Length(DeCadaGrupo(J, 'units')) + Length(Fuera.Lista) = 12) and Todos(Fuera.Textos, function(const F: string): Boolean
begin
  Result := F.EndsWith('.pas') and not F.Contains(':');
end) and Es(J['notShownNote'].Txt, SN_SYMBOLS_DIGEST_FUERA_FMT), Copy(J.Txt, 1, 300));
  // lo que dice la nota, por su formato: '...: %d units are not in it, and "notShown" names %d of them (...'
  // (revision de la 1.13.0) notShown tiene tope: la nota dice cuantas nombra, y decia que las nombraba todas
  Check('T8 la nota dice cuantas no entraron y cuantas nombra notShown',
    J['notShownNote'].Trae(NotaFuera(Length(Fuera.Lista), Length(Fuera.Lista))), J['notShownNote'].Txt);
  // ...y con mas de las que nombra (tope 200): las cuenta todas y nombra 200
  var Muchas := Base + '\muchas';
  CreaCarpeta(Muchas);
  for I := 0 to 259 do
    Escribe(Muchas + '\' + Format('M%.3d.pas', [I]),
      Crlf(Format('unit M%.3d;'#10'interface'#10'const'#10, [I]) +
      string.Join('', CadaNumero(0, 39, function(K: Integer): string
begin
  Result := Format('  LARGA_%.3d_%.2d = %d;'#10, [I, K, K]);
end)) + 'implementation'#10'end.'#10));
  J := TJson.De(Llama('delphi_symbols', ['path', Muchas]));
  Nota := J['notShownNote'];
  Fuera := J['notShown'];
  var NoEntran := J['total'].Num(0) - Length(DeCadaGrupo(J, 'units'));
  Check('T8 con mas de 200 fuera: notShown nombra 200 y la nota lo dice (no "todas")', (J['total'].Num = 260) and
    (Length(Fuera.Lista) = 200) and (NoEntran > 200) and Nota.Trae(NotaFuera(NoEntran, 200)), Nota.Txt);
  var Peque := Base + '\peque';
  CreaCarpeta(Peque);
  EscribeDos(Peque + '\P.pas', '''
    unit P;
    interface
    const X = 1;
    implementation
    end.

    ''');
  J := TJson.De(Llama('delphi_symbols', ['path', Peque]));
  Check('T8 una carpeta pequena entra entera, sin notShown', (J['total'].Num = 1) and not J.Trae('notShown') and
    not J.Trae('notShownNote'), Copy(J.Txt, 1, 300));
  // T9: el arbol entero, sin lo que el motor repite - y con lo que NO repite: los children de una clase y el detail de una
  // declaracion se quedan (con dos constantes, quitarlos todos tambien pasaba; revision de la 1.13.0)
  var FAM := Base + '\UFam.pas';
  Escribe(FAM, Crlf('''
    unit UFam;
    interface
    const A1 = 1;
    type
      TCosa = class
      public
        procedure Hola;
      end;
    implementation
    procedure TCosa.Hola;
    begin
    end;
    end.

    '''));
  R := Llama('delphi_symbols', ['path', FAM, 'mode', 'full'], 120);
  Check('T9 mode=full: con rangos, sin selectionRange repetido ni children/detail vacios', R.TrimLeft.StartsWith('[') and
    R.Contains('"range"') and not R.Contains('selectionRange') and not R.Contains('"children":[]') and
    not R.Contains('"detail":""'), Copy(R, 1, 300));
  Check('T9 ...y lo que no esta vacio se queda: los children de la clase, el detail de la declaracion',
    R.Contains('"children":[{"name":"Hola"') and R.Contains('"detail":"declaration"'), Copy(R, 1, 600));
  Writeln('NOTA: T9 no mide que un selectionRange DISTINTO del range se quede: DelphiLSP los da iguales en todos los ' +
      'simbolos (medido el 4-oct-2026, tambien los declaration)');
  // T10: nada vivo en tools/list (ni version, ni fecha, ni rutas, ni el orden): medido el 16-oct-2026 contra Strata, un
  // caracter cambiado en la primera tool = 0 % reutilizado, y la misma lista = 100 %
  var ToolsDespues := TJson.De(Srv_.Entera('tools/list', Obj([]))).Debe('result').Debe('tools');
  var Otro: TCliente := Arranca(['DELPHI_MCP_ROOTS=' + Base] + SuperficieEntera(Base), 180, '', '', 'tokens-otro-cliente');
  var ToolsOtro := TJson.De(Otro.Entera('tools/list', Obj([]))).Debe('result').Debe('tools');
  Cierra(Otro);
  var UNA := Tools.Txt;
  Check('T10 tools/list identico tras las demas llamadas y en otro proceso con otro cliente', (UNA = ToolsDespues.Txt) and
    (ToolsDespues.Txt = ToolsOtro.Txt), Format('%d / %d / %d', [Length(UNA), Length(ToolsDespues.Txt), Length(ToolsOtro.Txt)]));
  Cierra(Srv_);
end;

initialization
  Apunta('docs_tokens', 'docs-tokens battery', TDocsTokens);

end.
