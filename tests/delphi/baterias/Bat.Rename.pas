unit Bat.Rename;

{ E2E battery - delphi_rename_symbol (preview and apply since 1.0.17), and
  since 1.7.8 the engine's freshness across files: a unit edited on disk is
  refreshed in the engine before any question, from whichever file it comes.

  The adopted rule as tests: applicable=true ONLY with zero unverified
  references, no designer hits, no string-literal hits, no collision, and a
  definition inside the workspace. Everything else = applicable=false with
  the reasons, and NOTHING written.

  De tests\python\test_rename.py. }

interface

implementation

uses
  System.SysUtils, System.RegularExpressions, System.JSON, Lsp.Papelera, Bat.Ide, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TRename = class(TPrueba)
  strict private
    Ucalc: string;
    function J(const T: string): TJson;
    function ShaAll: TJSONObject;
    function LineaDe(const P: TJson; const N: TJson): string;
    function LasLineas(const P: string): TArray<string>;
    function LineaDeLeido(const JLeido: TJson): TJson;
    procedure ImplHoy(out ASale1: Integer; out ASale2: Integer);
  protected
    function SitioDelExe: string; override;
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TRename.SitioDelExe: string;
begin
  Result := '';
end;

function TRename.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TRename.J(const T: string): TJson;
begin
  try
    Exit(TJson.Cargado(T));
  except
    Exit(TJson.De('{}'));
  end;
end;

function TRename.ShaAll: TJSONObject;
begin
  var Sale := TJSONObject.Create;
  for var Ruta in Debajo(Base) do
  begin
    var P := Ruta;
    if P.EndsWith('.pas') or P.EndsWith('.dpr') or P.EndsWith('.dfm') then
      Anade(Sale, [P, HuellaDe(P)]);
  end;
  Result := Sale;
end;

{ La linea n (1-based) del fichero de disco, tal cual. }
function TRename.LineaDe(const P: TJson; const N: TJson): string;
begin
  Exit(Cada(TalCual(RutaReal(P.Txt)).Split([#10]), function(L: string): string
begin
  Result := L.TrimRight([#13]);
end)[N.Num - 1]);
end;

function TRename.LasLineas(const P: string): TArray<string>;
begin
  Result := TextoUtf8(P).Replace(#13#10, #10).Split([#10]);
end;

function TRename.LineaDeLeido(const JLeido: TJson): TJson;
begin
  Result := JLeido['range']['start']['line'];
end;

procedure TRename.ImplHoy(out ASale1: Integer; out ASale2: Integer);
begin
  var Ls := LasLineas(Ucalc);
  ASale1 := IndiceDe(Ls, function(const L: string): Boolean
begin
  Result := L.StartsWith('function Duplica(');
end);
  ASale2 := IndicesDe(Ls, function(const L: string): Boolean
begin
  Result := L.StartsWith('function Duplica(');
end)[1];
end;

procedure TRename.Mide;
begin
  // EH5: un .dfm binario lo convierte el ayudante de 32 bits (V71)
  Arranca(['DELPHI_MCP_ROOTS=' + Base], 300);
  // fixture project
  var PRJ := Base + '\Ren';
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', 'Ren', 'dir', PRJ]);
  Exige(Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), R);
  Llama('delphi_create', ['kind', 'unit', 'name', 'UCalc', 'project', PRJ + '\Ren.dpr']);
  Ucalc := PRJ + '\UCalc.pas';
  EscribeCrudo(Ucalc, #$EF#$BB#$BF + AUtf8(Crlf('''
    unit UCalc;

    interface

    function Doble(A: Integer): Integer;
    function ConCadena(A: Integer): Integer;
    function Existente(A: Integer): Integer;

    implementation

    function Doble(A: Integer): Integer;
    begin
      { it's what Doble's for }
      Result := A * 2;
    end;

    function ConCadena(A: Integer): Integer;
    begin
      // la cadena ES su nombre, como un FindComponent (la prosa ya no bloquea: 1.33)
      if 'ConCadena' <> '' then;
      Result := A;
    end;

    function Existente(A: Integer): Integer;
    begin
      Result := Doble(A) + 1;
    end;

    end.

    ''')));
  var DPR := PRJ + '\Ren.dpr';
  var S := TextoUtf8(DPR);
  EscribeCrudo(DPR, #$EF#$BB#$BF + AUtf8(StringReplace(S, 'begin', 'begin'#10'  Writeln(Doble(3));', [])));
  var Before := ShaAll;
  // UCalc 0-based: line 4 'function Doble(...)' -> col 9 1. happy path: applicable
  R := Llama('delphi_rename_symbol', ['path', Ucalc, 'line', 4, 'character', 9, 'newname', 'Duplica']);
  var JLeido := J(R);
  Check('preview aplicable (Doble -> Duplica)', JLeido['applicable'].Si, Copy(R, 1, 400));
  // filesTouched: 'files' es, en toda la casa, la lista de una carpeta (1.15.0)
  Check('ocurrencias >= 2 y ficheros >= 2 (filesTouched; files ya no es un numero)', (JLeido['occurrences'].Num(0) >= 2) and
    (JLeido['filesTouched'].Num(0) >= 2) and not JLeido.Trae('files'), Copy(R, 1, 300));
  // ('path' lo pone el lector, no el servidor: medirlo no media nada)
  Check('changes con line y text', (Aciertos(JLeido, 'changes') <> nil) and
    Todos(Aciertos(JLeido, 'changes'), function(const C: TJson): Boolean
begin
  Result := C.Trae('text') and C.Trae('line');
end), Copy(JLeido['changes'].Txt, 1, 250));
  // field 2026-08-25: 'changes' omitia la CABECERA DE LA IMPLEMENTACION (la linea que el propio campo definition señala), y un
  // agente que aplicara solo lo listado rompia la unit (E2065 Unsatisfied forward declaration)
  var Def := JLeido['definition'];
  var Chg := Aciertos(JLeido, 'changes');
  // la convencion de la casa (1.15.0): line 1-based, line0 y character0 las del motor, text la linea TAL CUAL (el ancla); ni
  // anchor, ni character, ni line1
  Check('changes: line y line0, character0 y text = la linea de disco tal cual; sin anchor/character/line1', (Chg <> nil) and
    Todos(Chg, function(const C: TJson): Boolean
begin
  Result := (C['line0'].Num = C['line'].Num(0) - 1) and C.Trae('character0') and
    (C['text'].Txt = LineaDe(C.Debe('path'), C.Debe('line'))) and
    (Comunes(['anchor', 'character', 'line1'], Menos(C.Textos, nil)) = nil);
end) and (Def['line0'].Num = Def['line'].Num(0) - 1) and not Def.Trae('line1'), Copy(Juntos(Chg), 1, 400));
  Check('changes INCLUYE la linea de la definicion', Alguno(Chg, function(const C: TJson): Boolean
begin
  Result := (C['line'].Txt = Def['line'].Txt) and (C['path'].Txt = Def['path'].Txt);
end), Format('definition=%s changes=%s', [Def.Txt, Junta(Cada(Chg, function(const C: TJson): string
begin
  Result := Junta([Cola(C['path'].Txt, 20), C['line'].Txt]);
end))]));
  // cada carpeta y cada fichero UNA vez: la fila de la definicion se anade al FINAL y su fichero ya salio con los usos
  // (revisor de baterias de la 1.15.0)
  Check('changes: cada carpeta y cada fichero una vez (la fila de la definicion va con los de su fichero)',
    UnaVez(JLeido, 'changes'), Copy(JLeido['changes'].Txt, 1, 400));
  if not Alguno(Chg, function(const C: TJson): Boolean
begin
  Result := (C['kind'].Txt = 'definition');
end) then
    Writeln('NOTA: el motor devolvio la definicion entre los usos (sin fila kind=definition): la unicidad de changes no ' +
        've una entrada desordenada');
  // los nombres de delphi_references: unverifiedCount la cuenta, unverified la lista
  Check('cero sin confirmar (unverifiedCount; la lista, unverified, no sale vacia)', (JLeido['unverifiedCount'].Num = 0) and
    not JLeido.Trae('unverified') and not JLeido.Trae('unverifiedRefs'), Copy(R, 1, 200));
  // el '{ it''s what Doble''s for }' del fixture: las comillas de dentro de un comentario no abren una cadena (1.10.0, el
  // lexico de la casa; antes "'s what Doble'" contaba como un literal que lo nombraba y bloqueaba)
  Check('un apostrofo dentro de un comentario no es un literal con el nombre', JLeido['applicable'].Si and
    not Es(JLeido['warnings'].Txt, SN_RENAME_STRINGS_FMT), Copy(JLeido['warnings'].Txt, 1, 300));
  // 2. invalid ident / reserved
  R := Llama('delphi_rename_symbol', ['path', Ucalc, 'line', 4, 'character', 9, 'newname', '9mal']);
  JLeido := J(R);
  // y es un FALLO (INVALID_PARAM en "error"): salia como un exito con blockers
  Check('identificador invalido bloquea', JLeido['applicable'].No and
    Alguno(JLeido['blockers'].Textos, function(const B: string): Boolean
begin
  Result := Es(B, SR_RENAME_BAD_IDENT_FMT);
end) and (Resultado(R) = 'INVALID_PARAM'), Copy(JLeido.Txt, 1, 250));
  R := Llama('delphi_rename_symbol', ['path', Ucalc, 'line', 4, 'character', 9, 'newname', 'begin']);
  JLeido := J(R);
  Check('palabra reservada bloquea', JLeido['applicable'].No and
    Alguno(JLeido['blockers'].Textos, function(const B: string): Boolean
begin
  Result := Es(B, SR_RENAME_RESERVED_FMT);
end) and (Resultado(R) = 'INVALID_PARAM'), Copy(JLeido.Txt, 1, 250));
  // 3. string literal hit: renaming ConCadena
  JLeido := J(Llama('delphi_rename_symbol', ['path', Ucalc, 'line', 5, 'character', 9, 'newname', 'OtraCosa']));
  Check('un literal que ES el nombre: aplicable, y RENAME-051 lo pone para mirar (hasta la 1.41 bloqueaba)',
    JLeido['applicable'].Si and Es(JLeido['warnings'].Txt, SN_RENAME_STRINGS_FMT), Copy(JLeido.Txt, 1, 400));
  // 4. collision: rename Doble -> Existente (word already there)
  JLeido := J(Llama('delphi_rename_symbol', ['path', Ucalc, 'line', 4, 'character', 9, 'newname', 'Existente']));
  Check('colision con nombre existente bloquea', JLeido['applicable'].No and
    Alguno(JLeido['blockers'].Textos, function(const B: string): Boolean
begin
  Result := Es(B, SR_RENAME_COLLISION_FMT);
end), Copy(JLeido.Txt, 1, 300));
  // ...y dice lo que mira: solo los ficheros que escribe (V132a de la 1.23.1: lo decia como si mirase todo el proyecto, y una
  // unidad que no escribe y usa los dos nombres no se mira)
  var Col := SR_RENAME_COLLISION_FMT;
  Check('...y dice que solo mira los ficheros que escribe (V132a)',
    Alguno(JLeido['blockers'].Textos, function(const B: string): Boolean
begin
  Result := B.Contains(Col.Substring(Col.IndexOf('times in ')));
end), Copy(JLeido['blockers'].Txt, 1, 400));
  // 5. designer hit: a dfm mentioning the identifier
  var DFM := PRJ + '\UCalc.dfm';
  Escribe(DFM, Crlf('''
    object F: TF
      OnClick = Doble
    end

    '''));
  JLeido := J(Llama('delphi_rename_symbol', ['path', Ucalc, 'line', 4, 'character', 9, 'newname', 'Duplica']));
  Check('mencion en designer bloquea', JLeido['applicable'].No and
    Alguno(JLeido['blockers'].Textos, function(const B: string): Boolean
begin
  Result := Es(B, SR_RENAME_DESIGNER_FMT);
end), Copy(JLeido.Txt, 1, 400));
  // ...y RENAME-019 nombra la via de un COMPONENTE (designer set prop=Name): solo decia "el IDE lo repara a mano" y un agente
  // no la encontraba (perfil opus-5 de Hermes, 19-oct-2026). Rojo contra la 1.21.0
  Check('RENAME-019 nombra delphi_designer set prop=Name para un componente del form',
    Alguno(JLeido['blockers'].Textos, function(const B: string): Boolean
begin
  Result := Es(B, SR_RENAME_DESIGNER_FMT) and B.Contains('delphi_designer command=set prop=Name');
end), Copy(JLeido['blockers'].Txt, 1, 400));
  // ...y delphi_references, su hermana, LISTA ese uso del form ("designer", LSP-048): rename lo veia y bloqueaba y references
  // no lo decia, y quien media el impacto con references contaba de menos (Sonnet, validacion de la 1.21.1). Rojo contra la
  // 1.21.0
  JLeido := J(Llama('delphi_references', ['path', Ucalc, 'line', 4, 'character', 9]));
  var Dsg := Aciertos(JLeido, 'designer');
  Check('references lista el uso del form (designer) con su linea, y lo explica (LSP-048)',
    Alguno(Dsg, function(const H: TJson): Boolean
begin
  Result := H['text'].Trae('OnClick = Doble') and (H['line'].Num = 2);
end) and Es(IfThen(JLeido['designerNote'].Algo, JLeido['designerNote'].Txt, ''), SN_REFS_DESIGNER_FMT),
  Copy(JLeido.Txt, 1, 400));
  Borra(DFM);
  JLeido := J(Llama('delphi_references', ['path', Ucalc, 'line', 4, 'character', 9]));
  // (revisor de baterias de la 1.27) `'designer' not in j` pasaba con j={} si references fallaba: la respuesta tiene que ser
  // la de references, con sus usos confirmados
  Check('...y sin el form, references no trae designer', (Length(Aciertos(JLeido, 'confirmed')) > 0) and
    not JLeido.Trae('designer'), Copy(JLeido.Txt, 1, 300));
  // EH5 (revisor del paisaje de la 1.29): un .dfm BINARIO se leia como texto. Sus usos salian con los bytes del binario por
  // texto ('\x07OnClick\x07\x05Doble') y una linea sin sentido, o no salian si el byte de al lado era una letra. Se lee por EL
  // lector de un designer: el texto y la linea son los de to-text. El mismo form de arriba, en binario: TPF0, la clase y el
  // nombre, OnClick como identificador (vaIdent, 7), fin de propiedades y de hijos.
  EscribeCrudo(DFM, 'TPF0'#2'TF'#1'F'#7'OnClick'#7#5'Doble'#0#0);
  JLeido := J(Llama('delphi_references', ['path', Ucalc, 'line', 4, 'character', 9]));
  Dsg := Aciertos(JLeido, 'designer');
  Check('EH5 references en un .dfm BINARIO: el uso con el texto y la linea de to-text (salian los bytes)',
    Alguno(Dsg, function(const H: TJson): Boolean
begin
  Result := (H['text'].Txt.Trim = 'OnClick = Doble') and (H['line'].Num = 2);
end), Copy(JLeido.Txt, 1, 400));
  JLeido := J(Llama('delphi_rename_symbol', ['path', Ucalc, 'line', 4, 'character', 9, 'newname', 'Duplica']));
  Check('EH5 ...y rename sigue bloqueando por el (RENAME-019)', JLeido['applicable'].No and
    Alguno(JLeido['blockers'].Textos, function(const B: string): Boolean
begin
  Result := Es(B, SR_RENAME_DESIGNER_FMT);
end), Copy(JLeido.Txt, 1, 400));
  Borra(DFM);
  // 6. RTL symbol refused (definition outside the jail): IntToStr usage
  S := StringReplace(TextoUtf8(Ucalc), 'uses', 'uses', []);
  EscribeCrudo(Ucalc, #$EF#$BB#$BF + AUtf8(StringReplace(StringReplace(S,
    'function Existente(A: Integer): Integer;'#10'begin'#10'  Result := Doble(A) + 1;',
    'function Existente(A: Integer): Integer;'#10'begin'#10'  Result := Doble(A) + Length(System.SysUtils.IntToStr(A));', []),
    'implementation', 'implementation'#10#10'uses System.SysUtils;', [])));
  // find IntToStr position dynamically
  var Lines := TextoUtf8(Ucalc).Replace(#13#10, #10).Split([#10]);
  var Li := IndiceDe(Lines, function(const L: string): Boolean
begin
  Result := L.Contains('IntToStr');
end);
  var Co := Lines[Li].IndexOf('IntToStr') + 2;
  JLeido := J(Llama('delphi_rename_symbol', ['path', Ucalc, 'line', Li, 'character', Co, 'newname', 'MiIntToStr']));
  Check('simbolo de la RTL bloqueado (definicion fuera del workspace)', JLeido['applicable'].No and
    Alguno(JLeido['blockers'].Textos, function(const B: string): Boolean
begin
  Result := Es(B, SR_RENAME_LIBRARY);
end), Copy(JLeido.Txt, 1, 400));
  // 7. mode=apply on a NON applicable rename: nothing written (Existente is already there). Until 1.0.17 apply was
  // refused outright.
  var MID := ShaAll;
  JLeido := J(Llama('delphi_rename_symbol', ['path', Ucalc, 'line', 4, 'character', 9, 'newname', 'Existente', 'mode',
    'apply']));
  Check('apply sobre un rename NO aplicable: applied=false y los blockers', JLeido['applied'].No and
    JLeido['applicable'].No and JLeido['blockers'].Algo, Copy(JLeido.Txt, 1, 300));
  Check('...y no escribio NADA', ShaAll.ToJSON = MID.ToJSON, 'algo cambio en el disco');
  // note: fixture edits in step 6 changed UCalc deliberately; verify the TOOL wrote nothing so far
  var After := ShaAll;
  var ToolTouched := LosQue(TJson.De(Before.ToJSON).Textos, function(const P: string): Boolean
begin
  Result := (After.GetValue(P) <> nil) and (Before.GetValue(P).Value <> After.GetValue(P).Value) and not P.Contains('UCalc.pas');
end);
  Check('la tool no escribio NADA hasta aqui (solo el fixture cambio a proposito)', ToolTouched = nil, Junta(ToolTouched));
  // 8. mode=apply on an applicable rename: Doble -> Duplica lands in BOTH files (UCalc.pas: declaration, implementation
  // header, a call; Ren.dpr: a call), through the changeset engine, and the project still builds.
  JLeido := J(Llama('delphi_rename_symbol', ['path', Ucalc, 'line', 4, 'character', 9, 'newname', 'Duplica', 'mode', 'apply']));
  Check('apply aplicable: applied=true con el commit del changeset', JLeido['applied'].Si and
    Abre(JLeido['commit'].Txt, SN_CHANGESET_COMMITTED_FMT), Copy(JLeido.Txt, 1, 400));
  Check('apply: una edicion por linea tocada (4: decl, impl, uso, dpr)', JLeido['editsApplied'].Num = 4,
    JLeido['editsApplied'].Txt);
  var Uc := TextoUtf8(Ucalc);
  var Dp := TextoUtf8(DPR);
  Check('apply: Doble ya no existe como palabra en Ren.dpr, y en UCalc.pas solo en el comentario',
    (TRegEx.Matches(Uc, '\bDoble\b.*').Count = 1) and Uc.Contains('what Doble''s for }') and not TRegEx.IsMatch(Dp, '\bDoble\b'),
    Dice([Copy(Uc, 1, 200), Copy(Dp, 1, 200)]));
  Check('apply: Duplica esta en la declaracion, la implementacion y los dos usos', (Veces('Duplica', Uc) = 3) and
    (Veces('Duplica', Dp) = 1), Dice([Veces('Duplica', Uc), Veces('Duplica', Dp)]));
  Check('apply: la copia previa esta en __delphi-patch', TDirectory.Exists(PRJ + '\' + PAPELERA), Junta(Nombres(PRJ)));
  R := Llama('delphi_build', ['project', PRJ + '\Ren.dproj'], 600);
  Check('apply: el proyecto COMPILA despues del rename', R.Replace(' ', '').Contains('"success":true'), Copy(R, 1, 300));
  // desde la 1.38 la nota NO manda recompilar: el compilador acaba de compilar el proyecto (el juez del rename), y la
  // respuesta lo dice (compilerChecked). Mandaba un delphi_build que ya estaba hecho (test de cliente de Fable, 25-dic-2026)
  Check('apply: la nota no manda recompilar lo que el compilador acaba de compilar, y la respuesta lo dice',
    not JLeido['note'].Trae('delphi_build') and JLeido['compilerChecked'].Si,
    Dice([JLeido['compilerChecked'].Txt, JLeido['note'].Txt]));
  // 9. La unidad cambia en DISCO mientras el motor la tiene abierta y se pregunta desde OTRO fichero (Hermes, 2026-09-30,
  // RENAME-017). El motor no vuelve a mirar el disco de un documento abierto, y el servidor solo le mandaba el fichero por el
  // que se preguntaba: medido, definition desde el .dpr contestaba la linea VIEJA mientras nadie preguntara DENTRO de la
  // unidad (25 s, sin tope), y el preview resolvia el destino con la unidad vieja y validaba las ocurrencias con la nueva:
  // negado como parecido, y aplicable al segundo intento sin tocar nada. Hoy el servidor pone al dia TODOS los documentos
  // abiertos de ese motor antes de contestar. Primero UNA pregunta dentro de UCalc: la deja abierta en el motor CON el texto
  // de despues del rename del punto 8 (segundo revisor de la 1.7.8: sin esto el motor la tenia con 'Doble', y el mutante
  // fallaba por 'Duplica sin declarar', no por la linea vieja que se quiere medir). Luego una linea mas encima de la
  // implementacion de Duplica, escrita a pelo, y se pregunta SOLO desde el .dpr.
  var LsUc := LasLineas(Ucalc);
  var Decl := IndiceDe(LsUc, function(const L: string): Boolean
begin
  Result := L.StartsWith('function Duplica(');
end);
  var Impl0 := IndicesDe(LsUc, function(const L: string): Boolean
begin
  Result := L.StartsWith('function Duplica(');
end)[1];
  JLeido := J(Llama('delphi_definition', ['path', Ucalc, 'line', Decl, 'character', 11]));
  Check('UCalc abierta en el motor y al dia (definition dentro de ella, decl -> impl)',
    JLeido['range']['start']['line'].Num = Impl0, Dice([Copy(JLeido.Txt, 1, 200), Impl0]));
  // la edicion a pelo: una linea mas encima de la implementacion, la FIRMA con un parametro mas (S3: hover desde el .dpr) y
  // una llamada mas en el .dpr (S4: references desde el .dpr)
  Uc := TextoUtf8(Ucalc);
  EscribeCrudo(Ucalc, #$EF#$BB#$BF + AUtf8(StringReplace(Uc, 'implementation'#10,
    'implementation'#10'// una linea mas: la implementacion baja una'#10, []).Replace('function Duplica(A: Integer): Integer;',
    'function Duplica(A: Integer; B: Integer = 0): Integer;')));
  Dp := TextoUtf8(DPR);
  EscribeCrudo(DPR, #$EF#$BB#$BF + AUtf8(StringReplace(Dp, 'Writeln(Duplica(3));',
    'Writeln(Duplica(3));'#10'  Writeln(Duplica(4));', [])));
  LsUc := LasLineas(Ucalc);
  var LsDp := LasLineas(DPR);
  var Impl := IndicesDe(LsUc, function(const L: string): Boolean
begin
  Result := L.StartsWith('function Duplica(');
end)[1];
  var Ld := IndiceDe(LsDp, function(const L: string): Boolean
begin
  Result := L.Contains('Duplica(3)');
end);
  var Cd := LsDp[Ld].IndexOf('Duplica') + 2;
  // El ORDEN importa (segundo revisor de la 1.7.9): hover y definition desde el .dpr no abren UCalc, asi que son las que miden
  // el refresco; el preview la refresca el solo al validar sus candidatos, y lo que venga detras ya la encuentra al dia sin
  // necesidad del arreglo. Por eso hover va LO PRIMERO, y references, que va detras del preview, solo cuenta.
  var H := Llama('delphi_hover', ['path', DPR, 'line', Ld, 'character', Cd]);
  Check('unidad editada en disco: hover desde el .dpr, la PRIMERA pregunta, ve la firma de HOY (B: Integer)',
    H.Contains('B: Integer'), Copy(H, 1, 200));
  JLeido := J(Llama('delphi_definition', ['path', DPR, 'line', Ld, 'character', Cd]));
  Check('unidad editada en disco: definition desde el .dpr contesta la linea de HOY, no la que tenia el motor',
    (JLeido['range']['start']['line'].Num = Impl) and JLeido['path'].Txt.EndsWith('UCalc.pas'),
    Dice([Copy(JLeido.Txt, 1, 200), Impl]));
  // la ruta una vez: el uri file:/// repetia el path entero (1.15.0, el organizador)
  Check('definition: path y line (la 1-based de la casa), sin uri ni line1', not JLeido.Trae('uri') and
    not JLeido.Trae('line1') and (JLeido['line'].Num = Impl + 1), Copy(JLeido.Txt, 1, 200));
  // ...y line0/character0 como un acierto, para encadenar sin cuentas (revisor de contrato de la 1.15.0): las del range del
  // motor
  var St := JLeido['range']['start'];
  Check('definition: line0 y character0 como un acierto (las del range)', (JLeido['line0'].Num = Impl) and
    (JLeido['line0'].Txt = St['line'].Txt) and (JLeido['character0'].Txt = St['character'].Txt) and JLeido.Trae('character0'),
    Copy(JLeido.Txt, 1, 200));
  JLeido := J(Llama('delphi_rename_symbol', ['path', DPR, 'line', Ld, 'character', Cd, 'newname', 'Triplica']));
  Check('unidad editada en disco: el PRIMER preview desde el .dpr es aplicable (era RENAME-017 hasta la 1.7.7)',
    JLeido['applicable'].Si and not (JLeido['blockers'].Algo) and (JLeido['definition']['line'].Num = Impl + 1),
    Copy(JLeido.Txt, 1, 400));
  JLeido := J(Llama('delphi_references', ['path', DPR, 'line', Ld, 'character', Cd]));
  Check('references desde el .dpr cuenta las cinco (decl, impl, Existente y las dos llamadas del .dpr)',
    (Length(Aciertos(JLeido, 'confirmed')) = 5) and not (JLeido['unverified'].Algo), Copy(JLeido.Txt, 1, 300));
  Check('references: cada carpeta y cada fichero una vez en confirmed', UnaVez(JLeido, 'confirmed'),
    Copy(JLeido['confirmed'].Txt, 1, 400));
  var Conf := Aciertos(JLeido, 'confirmed');
  Check('references: la convencion de rename y search (line 1-based, line0, character0, text tal cual)',
    (Length(Conf) = 5) and Todos(Conf, function(const C: TJson): Boolean
begin
  Result := (C['line0'].Num = C['line'].Num(0) - 1) and C.Trae('character0') and
    (C['text'].Txt = LineaDe(C.Debe('path'), C.Debe('line'))) and
    (Comunes(['anchor', 'character', 'line1'], Menos(C.Textos, nil)) = nil);
end) and (JLeido['definition']['line0'].Num = JLeido['definition']['line'].Num(0) - 1), Copy(Juntos(Conf), 1, 400));
  // 10. El motor del LINTER cruza unidades igual: con UCalc abierta en el (un diagnostics), una funcion NUEVA en UCalc y su
  // llamada en el .dpr, escritas a pelo, y el diagnostics del .dpr no puede inventarse un E2003 con la UCalc que el linter
  // tenia.
  var D0 := J(Llama('delphi_diagnostics', ['path', Ucalc], 120));
  Check('linter: UCalc limpia antes de tocar nada', D0['errors'].Num = 0, Copy(D0.Txt, 1, 200));
  Uc := TextoUtf8(Ucalc);
  Uc := StringReplace(Uc, 'function ConCadena(A: Integer): Integer;'#10,
    'function ConCadena(A: Integer): Integer;'#10'function Cuadruple(A: Integer): Integer;'#10, []);
  Uc := StringReplace(Uc, #10'end.', #10'function Cuadruple(A: Integer): Integer;'#10'begin'#10'  Result := A * ' +
      '4;'#10'end;'#10#10'end.', []);
  EscribeCrudo(Ucalc, #$EF#$BB#$BF + AUtf8(Uc));
  Dp := TextoUtf8(DPR);
  EscribeCrudo(DPR, #$EF#$BB#$BF + AUtf8(StringReplace(Dp, 'Writeln(Duplica(3));',
    'Writeln(Duplica(3));'#10'  Writeln(Cuadruple(3));', [])));
  var D1 := J(Llama('delphi_diagnostics', ['path', DPR], 120));
  Check('linter: el .dpr que llama a una funcion RECIEN escrita en UCalc no da E2003 (la UCalc del linter era la vieja)',
    D1['errors'].Num = 0, Copy(D1.Txt, 1, 300));
  // y el control: una llamada a algo que NO existe en ninguna parte si da UN error, o sea que el linter del .dpr mira de
  // verdad a traves de las unidades
  Dp := TextoUtf8(DPR);
  EscribeCrudo(DPR, #$EF#$BB#$BF + AUtf8(StringReplace(Dp, 'Writeln(Cuadruple(3));',
    'Writeln(Cuadruple(3));'#10'  Writeln(Quintuple(3));', [])));
  var D2 := J(Llama('delphi_diagnostics', ['path', DPR], 120));
  Check('linter (control): una funcion que no existe si da exactamente un E2003', (D2['errors'].Num = 1) and
    D2['diagnostics'].Txt.Contains('E2003'), Copy(D2.Txt, 1, 300));
  // 'line', la 1-based de la casa (era line1): la de disco, y el range la 0-based
  var Dg := D2['diagnostics'].Debe('[0]');
  var Lq := IndicesDe(Lineas(TextoUtf8(DPR)), function(const L: string): Boolean
begin
  Result := L.Contains('Quintuple');
end);
  // sin lo que no dice nada: source (siempre DelphiLSP) y tags vacio iban en CADA diagnostico (censo de respuestas de la
  // 1.15.0)
  Check('diagnostics: sin source ni tags vacios, y con lo que importa (code, message, severity)', Dg.Algo and
    (Comunes(['source', 'tags'], Menos(Dg.Textos, nil)) = nil) and (Dg['code'].Txt = 'E2003') and Dg['message'].Algo and
    (Dg['severity'].Num = 1), Dg.Txt);
  Check('diagnostics: line es la linea 1-based de disco del E2003 (y el range, la 0-based)', (Lq <> nil) and
    (Dg['line'].Num = Lq[0] + 1) and (Dg['range']['start']['line'].Num = Lq[0]) and not Dg.Trae('line1'), Dice([Dg.Txt, Lq]));
  // 11. FANTASMA: la unidad se BORRA del disco con el motor teniendola abierta (lo esta desde el punto 9). Hasta la 1.7.8
  // definition, hover y references desde el .dpr seguian apuntando a UCalc.pas:N, un fichero que no existia (medido
  // 30-sep-2026). Hoy el refresco la cierra (didClose): el motor no tiene nada ahi; y si el fichero vuelve con otro texto, se
  // abre de nuevo y contesta la linea de hoy.
  // La precondicion y el control, medidos y no heredados de los puntos 9 y 10 (segundo revisor de la 1.7.9): una pregunta
  // DENTRO de UCalc la deja abierta en el motor, y desde el .dpr la pregunta SI resuelve hacia ella. Sin esto, un null despues
  // de borrarla no dice nada.
  ImplHoy(Decl, Impl);
  var J1 := J(Llama('delphi_definition', ['path', Ucalc, 'line', Decl, 'character', 11]));
  var J2 := J(Llama('delphi_definition', ['path', DPR, 'line', Ld, 'character', Cd]));
  Check('fantasma (control): antes de borrarla, UCalc abierta en el motor y definition desde el .dpr apunta a ella',
    (LineaDeLeido(J1).Num = Impl) and (LineaDeLeido(J2).Num = Impl) and J2['path'].Txt.EndsWith('UCalc.pas'),
    Dice([Copy(J1.Txt, 1, 120), Copy(J2.Txt, 1, 120), Impl]));
  var UcBytes := Crudo(Ucalc);
  Borra(Ucalc);
  R := Llama('delphi_definition', ['path', DPR, 'line', Ld, 'character', Cd]);
  Check('fantasma: borrada UCalc.pas, definition desde el .dpr contesta LSP-029 (no un fichero que no existe, ni otro fallo)',
    Abre(R, SN_LSP_NULL_NOTE), Copy(R, 1, 200));
  R := Llama('delphi_references', ['path', DPR, 'line', Ld, 'character', Cd]);
  Check('fantasma: y references desde el .dpr, LSP-003', Abre(R, SR_REFS_NO_DEFINITION_FMT), Copy(R, 1, 200));
  var Vuelta := StringReplace(UcBytes, 'implementation'#10, 'implementation'#10'// vuelta'#10, []);
  Exige(Vuelta <> UcBytes, 'la vuelta tiene que traer otro texto');
  EscribeCrudo(Ucalc, Vuelta);
  ImplHoy(Decl, Impl);
  JLeido := J(Llama('delphi_definition', ['path', DPR, 'line', Ld, 'character', Cd]));
  Check('fantasma: el fichero vuelve con otro texto y definition desde el .dpr da la linea de HOY',
    (LineaDeLeido(JLeido).Num = Impl) and JLeido['path'].Txt.EndsWith('UCalc.pas'), Dice([Copy(JLeido.Txt, 1, 200), Impl]));
  // reabierta (una pregunta dentro: el documento vuelve a nacer en la version 1) y editada otra vez: el motor tiene que
  // aceptar ese cambio tras reabrir
  JLeido := J(Llama('delphi_definition', ['path', Ucalc, 'line', Decl, 'character', 11]));
  EscribeCrudo(Ucalc, StringReplace(Vuelta, '// vuelta'#10, '// vuelta'#10'// y otra'#10, []));
  var Decl2: Integer;
  var Impl2: Integer;
  ImplHoy(Decl2, Impl2);
  J2 := J(Llama('delphi_definition', ['path', DPR, 'line', Ld, 'character', Cd]));
  Check('fantasma: reabierta y editada otra vez, definition desde el .dpr da la linea de HOY',
    (LineaDeLeido(JLeido).Num = Impl) and (Impl2 = Impl + 1) and (LineaDeLeido(J2).Num = Impl2),
    Dice([Copy(JLeido.Txt, 1, 120), Copy(J2.Txt, 1, 120), Impl2]));
  // 12. Los comentarios no son el simbolo (revisor de codigo de la 1.10.0, medido con una sonda; la regla del rename de una
  // unit: solo el codigo, David 2-oct-2026): el nombre NUEVO escrito solo en un comentario no es una colision, el '// see Foo'
  // de la linea de una llamada no se renombra, un 'X.Foo' de un comentario no hace cualificada la cabecera, y la columna del
  // cuerpo para ir a la declaracion se busca en su codigo (con '{ el cuerpo }' delante caia dentro del comentario). Los dos
  // ultimos son GUARDAS: DelphiLSP contesta la declaracion desde cualquier columna de la cabecera, tambien con '{ TCosa }'
  // delante (medido contra el exe de antes), y el aviso de cabecera cualificada solo sale cuando la definicion no vino entre
  // las referencias, que aqui viene (verdes sin su arreglo en la mutacion)
  var COM := Base + '\Com';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'PCom', 'dir', COM]);
  Llama('delphi_create', ['kind', 'unit', 'name', 'UCom', 'project', COM + '\PCom.dpr', 'content',
    'unit UCom;'#13#10#13#10'interface'#13#10#13#10'procedure Foo(A: ' +
        'Integer);'#13#10#13#10'implementation'#13#10#13#10'{ el cuerpo } procedure Foo(A: Integer); // no es ' +
        'X.Foo'#13#10'begin'#13#10'end;'#13#10#13#10'procedure Usa;'#13#10'begin'#13#10'  Foo(1); // see Foo'#13#10'  ' +
        '// Bar es el nombre que tendra'#13#10'end;'#13#10#13#10'end.'#13#10]);
  var Ucom := COM + '\UCom.pas';
  JLeido := J(Llama('delphi_definition', ['path', Ucom, 'line', 14, 'character', 3, 'kind', 'declaration']));
  Check('declaration desde una llamada: llega a la de la interfaz aunque el cuerpo lleve un comentario delante',
    LineaDeLeido(JLeido).Num = 4, Copy(JLeido.Txt, 1, 300));
  JLeido := J(Llama('delphi_rename_symbol', ['path', Ucom, 'line', 4, 'character', 10, 'newname', 'Bar']));
  Check('un X.Foo dentro de un comentario no hace cualificada la cabecera',
    not Alguno(JLeido['warnings'].Textos, function(const W: string): Boolean
begin
  Result := Es(W, SN_RENAME_QUALIFIED_FMT);
end), Copy(JLeido['warnings'].Txt, 1, 300));
  Check('el nombre nuevo escrito solo en un comentario no es una colision', JLeido['applicable'].Si and
    not Alguno(JLeido['blockers'].Textos, function(const B: string): Boolean
begin
  Result := Es(B, SR_RENAME_COLLISION_FMT);
end), Copy(JLeido.Txt, 1, 400));
  JLeido := J(Llama('delphi_rename_symbol', ['path', Ucom, 'line', 4, 'character', 10, 'newname', 'Bar', 'mode', 'apply']));
  Uc := TextoUtf8(Ucom);
  Check('apply: el comentario de la linea de una llamada se queda como estaba', JLeido['applied'].Si and
    Uc.Replace(#13#10, #10).Contains('  Bar(1); // see Foo'#10) and (Veces('Bar(A: Integer);', Uc) = 2), Uc);
  // ...y la tool lo DICE asi: su descripcion y la nota del apply contaban la regla de antes (1.10.1: hallado probando la
  // 1.10.0 en la VM de Delphi 13.2, el rename hacia lo nuevo y su propia respuesta describia lo viejo). Las frases retiradas,
  // por su texto: es el contrato que lee un agente
  var Tl := TJson.De(Srv.Entera('tools/list'));
  var Desc := Primero(Tl['result']['tools'].Lista, function(const X: TJson): Boolean
begin
  Result := (X['name'].Txt = 'delphi_rename_symbol');
end)['description'];
  Check('la descripcion y la nota no prometen renombrar un comentario en ninguna linea', Desc.Algo and
    not Desc.Trae('renamed only on the') and not JLeido['note'].Trae('on ANOTHER line') and
    Abre(JLeido['note'].Txt, SN_RENAME_APPLIED_NOTE), Dice([Cola(Desc.Txt, 200), JLeido['note'].Txt]));
  // un fichero del alcance que no se deja leer (cogido por otro proceso; aqui, abierto sin compartir): references lo DICE en
  // "unreadable" y rename no se aplica (tumbaba la llamada entera; residual de P1-L2, 10-oct-2026)
  var Otra := COM + '\UOtraCom.pas';
  Escribe(Otra, Crlf('''
    unit UOtraCom;

    interface

    implementation

    end.

    '''));
  // GENERIC_READ, sin compartir
  var HLeido := Cogido(Otra);
  try
    JLeido := J(Llama('delphi_references', ['path', Ucom, 'line', 4, 'character', 10]));
    Check('references: un fichero del alcance que no se deja leer se DICE (unreadable, LSP-040) y no tumba la llamada',
      Alguno(JLeido['unreadable'].Textos, function(const P: string): Boolean
begin
  Result := P.ToLower.EndsWith('uotracom.pas');
end) and Es(JLeido['unreadableNote'].Txt, SN_REFS_ILEGIBLES_FMT), Copy(JLeido.Txt, 1, 400));
    JLeido := J(Llama('delphi_rename_symbol', ['path', Ucom, 'line', 4, 'character', 10, 'newname', 'Baz']));
    Check('rename: con un fichero del alcance sin leer NO es aplicable (RENAME-022)', JLeido['applicable'].No and
      Alguno(JLeido['blockers'].Textos, function(const B: string): Boolean
begin
  Result := Es(B, SR_RENAME_ILEGIBLES_FMT);
end), Copy(JLeido.Txt, 1, 400));
  finally
    HLeido.Free;
  end;
  // ...y un DESIGNER de la raiz cogido igual: rename lo lee para ver si lo nombra (revisor 7, M3)
  var Dsgc := COM + '\UDsgCom.dfm';
  EscribeCrudo(Dsgc, 'object FormDsg: TFormDsg'#13#10'end'#13#10);
  HLeido := Cogido(Dsgc);
  try
    JLeido := J(Llama('delphi_rename_symbol', ['path', Ucom, 'line', 4, 'character', 10, 'newname', 'Baz']));
    Check('rename: un .dfm de la raiz sin leer tampoco tumba la llamada: no aplicable (RENAME-022) y en unreadable',
      JLeido['applicable'].No and Alguno(JLeido['blockers'].Textos, function(const B: string): Boolean
begin
  Result := Es(B, SR_RENAME_ILEGIBLES_FMT);
end) and Alguno(JLeido['unreadable'].Textos, function(const P: string): Boolean
begin
  Result := P.ToLower.EndsWith('udsgcom.dfm');
end), Copy(JLeido.Txt, 1, 400));
  finally
    HLeido.Free;
  end;
  Cierra(Srv);
end;

initialization
  Apunta('rename', 'rename battery', TRename);

end.
