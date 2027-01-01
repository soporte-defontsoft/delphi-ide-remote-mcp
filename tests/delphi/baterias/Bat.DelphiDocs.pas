unit Bat.DelphiDocs;

{ E2E battery for delphi_docs (1.10.0): the RAD Studio help installed with
  Delphi - the .chm files the IDE registers in Help\HtmlHelp1Files, the ones
  F1 opens - searched and read by an agent in small pieces.

    D0  the help this machine has is found: whether there is any is decided
        HERE, from the registry and the disk, not by the server (review of
        1.10.0: a DOCS-001 from a regression made the battery green with
        nothing measured)
    D1  tools/list carries delphi_docs, announced read-only; the task table
        of delphi_help names it and delphi_help tool gives it whole
    D2  search: the right page FIRST for real concepts and classes (measured
        2-oct-2026: first in the 37 tried), an inherited member included;
        limit stops at 25 when there are more
    D3  framework=fmx / vcl puts that framework's page first - also where,
        without it, the other one comes first (TScrollBox: the VCL id is
        shorter)
    D4  a class: text, the source note, its ancestors, and related with its
        member lists; a member list reads one member per line
    D5  a long page: first its introduction and its sections; <id>#<section>
        reads that section alone; walking nextOffset covers the whole page,
        nothing lost and nothing repeated - by its text, not only its lengths
        (the last section read alone is inside the chunks put together)
    D6  a topics page: its parent index is the first of related, not text
    D7  a page that only redirects answers as its destination
    D8  a section that is not there: the note says so, and the introduction
        and the sections come instead
    D9  the help text is not rewritten by the drive masker (TPath.Combine)
    D10 refusals: no query, no id, bad command, bad framework, nothing found;
        ids that are not ids (.., a drive, a leading slash, a NUL) are
        INVALID_PARAM - each a page name (.htm), so the rule it names is the
        one that refuses it -, well-formed ones that are not there NOT_FOUND
    D11 a read-only token reads the help
    D12 one search well under 2 s (measured 0.4-0.7 s)
    D13 (review of 1.10.0) a word of the index markup ('object') finds its
        pages, a quoted concept finds them, one result per page, a redirect
        keeps the section asked for
    D14 a workspace with LibraryZone off reads the help too (David,
        2-oct-2026: it asks for no switch - it opens only the help files the
        IDE registers, and LibraryZone=0 keeps the component SOURCES out)
    D15 the section it echoes goes through the drive mask: the help text is
        exempt, what the agent typed is not (a path of this server in it
        would leave with its real letter; a refusal is masked anyway)
    D16 (Hermes, 4-oct-2026) a section named by its title as the text shows
        it (spaces, another case, an anchor that is not its title with '_')
        is found and answers with its anchor; Description of an API page,
        the only title of its level, stops at its first sub-heading and says
        which follow (it ran to the end of the page: See Also, Code Examples)

  Guards, not proof (green with their fix removed, measured): D1's read-only
  announcement and D11 (a tool missing from the access table reads by
  default), and the cut of a long page's introduction at '##' rather than '#'
  (no real page tells them apart). The '..' ids of D10 were a guard until
  D10 told INVALID_PARAM from NOT_FOUND: measured red in the mutation of
  1.10.0. Not measured here: a help registered with an IDE macro other than
  $(BDS) - every entry of this machine is an absolute path (21, measured).

  Messages are recognised by their catalogue constant, never by their words.
  A machine without the help installed has nothing to measure here: the
  battery says so (fin with sin_checks) - only when the registry and the disk
  agree that there is none (D0).

  De tests\python\test_delphi_docs.py. }

interface

implementation

uses
  Winapi.Windows, System.Classes, System.Win.Registry, System.SysUtils, System.JSON, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;


type
  TDelphiDocs = class(TPrueba)
  strict private
    function Docs(const AArgs: array of const; ACliente: TCliente = nil): string;
    function DocsJ(const AArgs: array of const): TJson;
    procedure SeAnuncia;
    procedure LasBuenasPrimero;
    procedure ElTotal;
    procedure PorMarco;
    procedure UnaClase;
    procedure UnaLarga;
    procedure LasRaras;
    procedure LasNegativas;
    procedure DeOtros(APuerto: Integer);
    procedure LasSecciones;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

const
  TOKEN = 'bateria-docs';
  RO_TOKEN = 'bateria-docs-ro';
  SIN_ZONA = 'bateria-docs-sin-zona';
  LARGA = 'topics:Declarations_and_Statements_(Delphi).htm';
  FORMATEA = 'system:System.SysUtils.FormatDateTime.htm';

function TDelphiDocs.SitioDelExe: string;
begin
  Result := '';
end;

function TDelphiDocs.Docs(const AArgs: array of const; ACliente: TCliente): string;
begin
  Result := (if ACliente <> nil then ACliente else Srv).Call('delphi_docs', AArgs);
end;

function TDelphiDocs.DocsJ(const AArgs: array of const): TJson;
begin
  Result := TJson.De(Docs(AArgs));
end;

{ Los id de los resultados de una busqueda, por su orden. }
function IdsDe(const R: string): TArray<string>;
begin
  Result := TJson.De(R)['results'].TextosDe(['id']);
end;

function PrimeroDe(const A: TArray<string>): string;
begin
  Result := if A <> nil then A[0] else '';
end;

{ Los .chm que el IDE de esa version registra (Help\HtmlHelp1Files, del usuario y de la maquina) y estan en el disco, leidos AQUI y no por
  el servidor: si el servidor dice que no hay ayuda y aqui la hay, es un fallo, no una maquina sin nada que medir. }
function AyudasEnElDisco(const AVersion: string): TArray<string>;
type
  TDonde = record
    Raiz: HKEY;
    Vista: Cardinal;
  end;
const
  DONDE: array[0..2] of TDonde = ((Raiz: HKEY_CURRENT_USER; Vista: 0), (Raiz: HKEY_LOCAL_MACHINE; Vista: KEY_WOW64_32KEY),
    (Raiz: HKEY_LOCAL_MACHINE; Vista: KEY_WOW64_64KEY));
begin
  Result := nil;
  var Bds := '';
  var Datos: TArray<string> := nil;
  for var D in DONDE do
  begin
    var R := TRegistry.Create(KEY_READ or D.Vista);
    var Suyos := TStringList.Create;
    try
      R.RootKey := D.Raiz;
      if R.OpenKeyReadOnly('SOFTWARE\Embarcadero\BDS\' + AVersion) then
      begin
        if (Bds = '') and R.ValueExists('RootDir') then
          Bds := R.ReadString('RootDir');
        R.CloseKey;
      end;
      if R.OpenKeyReadOnly('SOFTWARE\Embarcadero\BDS\' + AVersion + '\Help\HtmlHelp1Files') then
        R.GetValueNames(Suyos);
      for var N in Suyos do
        Datos := Datos + [R.ReadString(N)];
    finally
      Suyos.Free;
      R.Free;
    end;
  end;
  for var F in Datos do
  begin
    var Ruta := F.Replace('$(BDS)', Bds.TrimRight(['\'])).ToLower;
    if not Ruta.Contains('$(') and TFile.Exists(Ruta) then
      Result := Result + [Ruta];
  end;
  Result := SinRepetir(Result);
end;

procedure TDelphiDocs.SeAnuncia;
begin
  // D1
  var T := PorClave(TJson.De(Srv.Entera('tools/list'))['result']['tools'].Lista, 'name')['delphi_docs'];
  Check('D1 tools/list anuncia delphi_docs, de solo lectura', T['annotations']['readOnlyHint'].Si and (T['_meta']['access'].Txt = 'read-only'),
    Copy(T.Txt, 1, 300));
  var R := Llama('delphi_help', ['command', 'tasks']);
  Check('D1 la tabla de delphi_help la cita', Abre(R, SN_HELP_TASKS) and R.Contains('delphi_docs'), Copy(R, 1, 200));
  var J := TJson.De(Llama('delphi_help', ['command', 'tool', 'name', 'docs']));
  Check('D1 delphi_help tool name=docs la da entera', (J['tool'].Txt = 'delphi_docs') and J['parameters']['properties'].Trae('id'),
    Copy(J.Txt, 1, 200));
end;

procedure TDelphiDocs.LasBuenasPrimero;
begin
  // D2
  var Casos: TArray<TArray<string>> := [
    ['FormatDateTime', FORMATEA],
    ['TStringList.Sort', 'system:System.Classes.TStringList.Sort.htm'],
    ['TThread.Synchronize', 'system:System.Classes.TThread.Synchronize.htm'],
    ['TPath.Combine', 'system:System.IOUtils.TPath.Combine.htm'],
    ['TJSONObject', 'system:System.JSON.TJSONObject.htm'],
    ['TFDConnection', 'libraries:FireDAC.Comp.Client.TFDConnection.htm'],
    // un miembro heredado: ExecSQL es de TFDCustomQuery
    ['TFDQuery.ExecSQL', 'libraries:FireDAC.Comp.Client.TFDCustomQuery.ExecSQL.htm'],
    ['FMX.StdCtrls.TButton', 'fmx:FMX.StdCtrls.TButton.htm'],
    ['class helpers', 'topics:Class_and_Record_Helpers_(Delphi).htm'],
    ['anonymous methods', 'topics:Anonymous_Methods_in_Delphi.htm'],
    ['managed records', 'topics:Custom_Managed_Records.htm'],
    // una FIRMA busca su nombre y los argumentos genericos no estan en los titulos (dato de Hermes, dogfooding de la 1.12.0: DOCS-006)
    ['FormatDateTime(const Format: string; DateTime: TDateTime)', FORMATEA],
    ['System.Generics.Collections.TList<T>.Add', 'system:System.Generics-Collections.TList.Add.htm']];
  var Got: TArray<string>;
  for var C in Casos do
  begin
    Got := IdsDe(Docs(['command', 'search', 'query', C[0]]));
    Check(Format('D2 "%s": la pagina buena, la primera', [C[0]]), PrimeroDe(Got) = C[1], Junta(Copy(Got, 0, 3)));
  end;
  Got := IdsDe(Docs(['command', 'search', 'query', 'for in']));
  Check('D2 "for in": la seccion del bucle, la primera', PrimeroDe(Got).StartsWith(LARGA + '#'), Junta(Copy(Got, 0, 3)));
  if Got <> nil then
  begin
    // el indice escribe ..._For_statements y la pagina ..._For_Statements
    var S := DocsJ(['id', Got[0]]);
    Check('D2 ...y ese id lee su seccion, aunque el indice y la pagina no escriban igual el ancla', S['text'].Txt.StartsWith('#') and
      not Es(S['note'].Txt, SN_DOCS_SIN_SECCION_FMT), Copy(S.Txt, 1, 200));
  end;
  Got := IdsDe(Docs(['query', 'TButton', 'limit', 3]));
  Check('D2 sin command, con query: busca; limit=3 da 3 como mucho', (0 < Length(Got)) and (Length(Got) <= 3), Junta(Got));
  var J := DocsJ(['query', 'TButton', 'limit', 100]);
  Check('D2 limit se queda en 25 (habiendo mas)', (Length(J['results'].Lista) = 25) and (J['total'].Num > 25), Dice([
    Length(J['results'].Lista), J['total'].Txt]));
end;

{ D17 (Mistral por Hermes, 24-dic-2026): el total es el mismo en todas las paginas, y lo que sale. Contaba tambien las que solo redirigen a
  otra de la lista: total 5 en la primera y 4 en la segunda (ROJA contra la 1.37.0). El limite justo es un control: con la que redirige al
  final, decia que habia mas y la pagina salia vacia. }
procedure TDelphiDocs.ElTotal;
begin
  var P1 := DocsJ(['query', 'FormatDateTime', 'limit', 3]);
  var P2 := DocsJ(['query', 'FormatDateTime', 'limit', 3, 'offset', 3]);
  var Salen := Length(P1['results'].Lista) + Length(P2['results'].Lista);
  Check('D17 el total es el mismo en las dos paginas, y la suma de lo que sale', (P1['total'].Num = P2['total'].Num) and
    (P2['total'].Num = Salen) and (Salen > 3), Dice([P1['total'].Txt, P2['total'].Txt, Salen]));
  var Justo := DocsJ(['query', 'FormatDateTime', 'limit', P2['total'].Num(4)]);
  Check('D17 ...y con el limite justo no dice que hay mas', Justo['hasMore'].No and (Length(Justo['results'].Lista) = P2['total'].Num),
    SoloEsos(Justo, ['total', 'shown', 'hasMore']));
  // la nota de cada una: un Haiku leyo "over 200, at most that many" como un tope que 1.062 contradecia
  var Una := DocsJ(['query', 'TButton', 'limit', 25]);
  Check('D17 ...la nota de una lista corta es DOCS-008, y la de una larga DOCS-019', Es(P1['note'].Txt, SN_DOCS_BUSQUEDA) and
    (Una['total'].Num > 200) and Es(Una['note'].Txt, SN_DOCS_BUSQUEDA_LARGA), Dice([P1['note'].Txt, Una['total'].Txt, Una['note'].Txt]));
end;

procedure TDelphiDocs.PorMarco;
begin
  // D3
  var Fmx := IdsDe(Docs(['query', 'TButton', 'framework', 'fmx']));
  Check('D3 framework=fmx: la de FMX primero', PrimeroDe(Fmx) = 'fmx:FMX.StdCtrls.TButton.htm', Junta(Copy(Fmx, 0, 3)));
  var Vcl_ := IdsDe(Docs(['query', 'TButton', 'framework', 'VCL']));
  Check('D3 framework=VCL (sin mirar mayusculas): la de VCL primero', PrimeroDe(Vcl_) = 'vcl:Vcl.StdCtrls.TButton.htm', Junta(Copy(Vcl_, 0,
    3)));
  // sin framework, la de VCL va antes que la de FMX (su id es mas corto): aqui el de fmx tiene que hacer algo (con TButton FMX ya iba antes)
  var Sin_ := IdsDe(Docs(['query', 'TScrollBox', 'limit', 5]));
  Fmx := IdsDe(Docs(['query', 'TScrollBox', 'framework', 'fmx', 'limit', 5]));
  var EnVcl := IndexStr('vcl:Vcl.Forms.TScrollBox.htm', Sin_);
  Check('D3 framework=fmx: la de FMX primero, tambien donde sin el va la de VCL antes', (PrimeroDe(Fmx) = 'fmx:FMX.Layouts.TScrollBox.htm') and
    (EnVcl >= 0) and (EnVcl < IndexStr('fmx:FMX.Layouts.TScrollBox.htm', Sin_)), Dice([Junta(Sin_), Junta(Copy(Fmx, 0, 2))]));
end;

procedure TDelphiDocs.UnaClase;
begin
  // D4
  var R := DocsJ(['id', 'vcl:Vcl.StdCtrls.TButton.htm']);
  var Rel := R['related'].TextosDe(['id']);
  Check('D4 sin command, con id: lee; la nota dice de donde sale', Es(R['note'].Txt, SN_DOCS_FUENTE_FMT), Copy(R['note'].Txt, 1, 200));
  Check('D4 los antepasados de la clase, el mas cercano primero', R['text'].Txt.Contains(TrozoDeFormato(SF_DOCS_ANCESTROS_FMT, 0,
    ['Vcl.StdCtrls.TCustomButton'])), Copy(R['text'].Txt, 1, 200));
  Check('D4 related: sus listas de miembros', Length(Comunes(Rel, ['vcl:Vcl.StdCtrls.TButton_Methods.htm',
    'vcl:Vcl.StdCtrls.TButton_Properties.htm', 'vcl:Vcl.StdCtrls.TButton_Events.htm'])) = 3, Junta(Rel));
  var Ls := LosQue(Lineas(DocsJ(['id', 'vcl:Vcl.StdCtrls.TButton_Events.htm'])['text'].Txt), function(const L: string): Boolean
    begin
      Result := L.Trim <> '';
    end);
  Check('D4 una lista de miembros: un miembro por linea, desde la primera', PrimeroDe(Ls).Contains(' | ') and Alguno(Ls,
    function(const L: string): Boolean
    begin
      Result := L.StartsWith('OnClick |');
    end), Junta(Copy(Ls, 0, 3)));
end;

procedure TDelphiDocs.UnaLarga;
begin
  // D5
  var R := DocsJ(['id', LARGA]);
  var Secciones := R['sections'].Textos;
  // A24 de la 1.23: la pagina de un trozo es la de las listas (total, shown, hasMore, nextOffset); antes 'length' y sin hasMore
  var Total := R['total'].Num;
  Check('D5 una pagina larga: primero su entrada, corta, y sus secciones', (Length(Secciones) > 10) and R['text'].Algo and
    (Length(R['text'].Txt) < 2000) and R['nextOffset'].Algo, SoloEsos(R, ['total', 'nextOffset']));
  Check('D5 la pagina del trozo es la de las listas: shown = el trozo, hasMore, sin length (A24)', (R['shown'].Num = Length(R['text'].Txt)) and
    R['hasMore'].Si and not R.Trae('length'), SoloEsos(R, ['total', 'shown', 'hasMore', 'length']));
  Check('D5 la nota dice por donde sigue', Es(R['note'].Txt, SN_DOCS_SIGUE_FMT), Cola(R['note'].Txt, 200));
  if Secciones <> nil then
  begin
    var S := DocsJ(['id', LARGA + '#' + Secciones[0]]);
    Check('D5 <id>#<seccion> da esa seccion sola, con su titulo', S['text'].Txt.StartsWith('#') and (0 < S['total'].Num) and
      (S['total'].Num < Total) and not S.Trae('sections'), Copy(S.Txt, 1, 200));
  end;
  // siguiendo nextOffset hasta el final
  var Trozos: TArray<string> := nil;
  var Seguidos := True;
  var Leidos := 0;
  var Desde := 0;
  var Ultimo: TJson;
  while (Desde >= 0) and (Length(Trozos) < 50) do
  begin
    Ultimo := DocsJ(['id', LARGA, 'offset', Desde]);
    Seguidos := Seguidos and (Ultimo['offset'].Num(0) = Leidos);
    Trozos := Trozos + [Ultimo['text'].Txt];
    Leidos := Leidos + Length(Ultimo['text'].Txt);
    Desde := Ultimo['nextOffset'].Num(-1);
  end;
  Check('D5 el ultimo trozo dice hasMore=false, como una lista (A24)', Ultimo['hasMore'].No, SoloEsos(Ultimo, ['total', 'shown', 'offset',
    'hasMore']));
  Check('D5 siguiendo nextOffset se lee la pagina entera, sin perder ni repetir', Seguidos and (Leidos = Total) and (Length(Trozos) > 2),
    Dice([Leidos, Total, Length(Trozos)]));
  Check('D5 ningun trozo pasa de 8.000 caracteres', (Trozos <> nil) and (Largo(Trozos) <= 8000), Largo(Trozos).ToString);
  // ...y por su TEXTO, no solo por sus largos: un Lee que no mirara el offset daba largos y offsets coherentes con el mismo trozo repetido
  if Secciones <> nil then
  begin
    var Ultima := DocsJ(['id', LARGA + '#' + Secciones[High(Secciones)]])['text'].Txt;
    Check('D5 la ultima seccion, leida sola, esta en los trozos juntos (y no en el primero)', (Ultima <> '') and string.Join('',
      Trozos).Contains(Ultima) and not Trozos[0].Contains(Ultima), Copy(Ultima, 1, 120));
  end;
  var P := DocsJ(['id', LARGA, 'offset', 10000000]);
  Check('D5 un offset pasado el final: vacio, sin error', P.Trae('text') and (P['text'].Txt = '') and not P.Trae('nextOffset'), Copy(P.Txt, 1,
    200));
  // D6
  var Padre := R['related[0]'];
  Check('D6 una pagina de temas: su indice padre, el primero de related', Padre['id'].Txt = 'topics:Fundamental_Syntactic_Elements_Index.htm',
    Padre.Txt);
  Check('D6 ...y no en el texto', Padre['title'].Algo and not R['text'].Txt.Contains(Padre['title'].Txt), Copy(R['text'].Txt, 1, 200));
end;

procedure TDelphiDocs.LasRaras;
begin
  // D7
  var R := DocsJ(['id', 'topics:FormatDateTime.htm']);
  Check('D7 la que solo redirige contesta como su destino', R['id'].Txt = FORMATEA, R['id'].Txt);
  // D8
  R := DocsJ(['id', 'topics:Anonymous_Methods_in_Delphi.htm#NoSuchSection']);
  Check('D8 una seccion que no esta: la nota lo dice', Es(R['note'].Txt, SN_DOCS_SIN_SECCION_FMT), Copy(R['note'].Txt, 1, 200));
  Check('D8 ...y llegan la entrada y las secciones para elegir', (Length(R['sections'].Lista) > 5) and (Length(R['text'].Txt) < 2000),
    Copy(R.Txt, 1, 200));
  // D9
  var T := DocsJ(['id', 'system:System.IOUtils.TPath.Combine.htm#Examples'])['text'].Txt;
  Check('D9 los ejemplos de la ayuda llegan tal cual: sin unidades virtuales', T.Contains('''E:\somewhere\''') and
    T.Contains('''C:\there\file.txt''') and T.Contains('''\there\file.txt''') and not T.Contains('srv'), Copy(T, 1, 300));
end;

procedure TDelphiDocs.LasNegativas;
begin
  // D10. Los argumentos como los ensena Python, que van en el titulo
  var Casos: TArray<TArray<string>> := [
    ['{''command'': ''search''}', SR_DOCS_SIN_CONSULTA, 'SR_DOCS_SIN_CONSULTA'],
    ['{''command'': ''read''}', SR_DOCS_SIN_ID, 'SR_DOCS_SIN_ID'],
    ['{''command'': ''borra'', ''query'': ''x''}', SR_DOCS_CMD, 'SR_DOCS_CMD'],
    ['{''query'': ''TButton'', ''framework'': ''clx''}', SR_DOCS_FRAMEWORK_FMT, 'SR_DOCS_FRAMEWORK_FMT'],
    ['{''query'': ''zzqqxx inexistente''}', SR_DOCS_NADA_FMT, 'SR_DOCS_NADA_FMT']];
  for var C in Casos do
  begin
    var T := Llama('delphi_docs', Con(TJson.De(C[0].Replace('''', '"')), []));
    Check(Format('D10 %s -> %s', [C[0], C[2]]), Abre(T, C[1]), Copy(T, 1, 160));
  end;
  // todos con nombre de pagina (.htm): cada uno lo niega la regla que nombra, no la de la extension
  for var Malo in ['system:../x.htm', 'system:..\..\x.htm', 'system:a/../../x.htm', 'system:C:\Windows\x.htm', 'C:\Windows\x.htm',
    'system:/System.SysUtils.htm', 'system:index.hhk'#0'.htm', 'nada.htm',
    // un tramo vacio: el almacen lo negaba y el juez del id no (A27 de la 1.23)
    'system:a//x.htm'] do
  begin
    var T := Docs(['command', 'read', 'id', Malo]);
    Check(Format('D10 id %s -> no es un id (INVALID_PARAM)', [Repr(Malo)]), Abre(T, SR_DOCS_ID_MAL_FMT), Copy(T, 1, 160));
  end;
  for var Falta in ['nada:X.htm', 'system:NoExiste.htm'] do
  begin
    var T := Docs(['command', 'read', 'id', Falta]);
    Check(Format('D10 id %s -> bien formado, no esta (NOT_FOUND)', [Falta]), Abre(T, SR_DOCS_NO_PAGINA_FMT), Copy(T, 1, 160));
  end;
end;

procedure TDelphiDocs.DeOtros(APuerto: Integer);
begin
  // D11
  var Ro: TCliente := Cliente(APuerto, RO_TOKEN, 120, 'delphi-docs-ro');
  var Got := IdsDe(Docs(['query', 'FormatDateTime'], Ro));
  Check('D11 un token de solo lectura busca', PrimeroDe(Got) = FORMATEA, Junta(Copy(Got, 0, 2)));
  var T := Docs(['id', FORMATEA], Ro);
  Check('D11 ...y lee', not Fallo(T) and TJson.De(T).Trae('text'), Copy(T, 1, 160));
  // D12
  var T0 := Segundos;
  T := Docs(['query', 'TStringList']);
  var Dt := Segundos - T0;
  Check('D12 una busqueda que encuentra, muy por debajo de 2 s', (Dt < 2) and (IdsDe(T) <> nil), Format('%.2f s %s', [Dt, Copy(T, 1, 100)]));
  // D13 (revision de la 1.10.0)
  Got := IdsDe(Docs(['query', 'object', 'limit', 5]));
  Check('D13 una palabra de las etiquetas del indice encuentra sus paginas', MatchStr('topics:Object.htm', Got), Junta(Got));
  Got := IdsDe(Docs(['query', '"class helpers"']));
  Check('D13 un concepto entre comillas, como lo escribe la descripcion', PrimeroDe(Got) = 'topics:Class_and_Record_Helpers_(Delphi).htm',
    Junta(Copy(Got, 0, 2)));
  Got := IdsDe(Docs(['query', 'objects', 'limit', 10]));
  var Paginas := Cada(Got, function(G: string): string
    begin
      Result := G.Split(['#'])[0].ToLower;
    end);
  Check('D13 una pagina, una vez (sus anclas no ocupan mas puestos)', (Length(Paginas) = Length(SinRepetir(Paginas))) and (Length(Got) > 3),
    Junta(Got));
  var R := DocsJ(['id', 'topics:FormatDateTime.htm#Description']);
  Check('D13 la que redirige conserva la seccion pedida', (R['id'].Txt = FORMATEA + '#Description') and
    R['text'].Txt.StartsWith('## Description'), Copy(R.Txt, 1, 200));
  // D14
  var Sz: TCliente := Cliente(APuerto, SIN_ZONA, 120, 'delphi-docs-sin-zona');
  Got := IdsDe(Docs(['query', 'FormatDateTime'], Sz));
  Check('D14 un workspace con la zona de biblioteca apagada tambien lee la ayuda', PrimeroDe(Got) = FORMATEA, Junta(Copy(Got, 0, 2)));
  // D15: la carpeta de la bateria esta en una unidad servida (la suya)
  var Letra := UpperCase(Base[1]);
  R := DocsJ(['id', FORMATEA + '#' + Letra + ':\Windows']);
  Check('D15 la seccion que devuelve (id y nota) va con la unidad virtual, no con la letra real', R['id'].Txt.EndsWith('srv' + Letra.ToLower +
    ':\Windows') and not (R['id'].Txt + R['note'].Txt).Contains(Letra + ':\Windows'), Copy(R.Txt, 1, 300));
end;

procedure TDelphiDocs.LasSecciones;
begin
  // D16 (Hermes, 4-oct-2026)
  var R := DocsJ(['id', 'topics:Class_and_Record_Helpers_(Delphi).htm#Helper Syntax']);
  Check('D16 #<titulo como se lee> (con espacios): esa seccion, y el id con su ancla',
    (R['id'].Txt = 'topics:Class_and_Record_Helpers_(Delphi).htm#Helper_Syntax') and R['text'].Txt.StartsWith('## Helper Syntax') and
    not R['text'].Txt.Contains('Using Helpers') and not Es(R['note'].Txt, SN_DOCS_SIN_SECCION_FMT), Copy(R.Txt, 1, 300));
  R := DocsJ(['id', 'system:System.DynamicArray.htm#assigning, comparing and copying dynamic arrays']);
  Check('D16 un ancla que no es su titulo con _ (.2C por la coma), en minusculas',
    // (la ayuda de la 13.2, de un MediaWiki mas nuevo, deja la coma en el ancla)
    (R['id'].Txt.Replace('.2C', ',') = 'system:System.DynamicArray.htm#Assigning,_comparing_and_copying_dynamic_arrays') and
    R['text'].Txt.StartsWith('### Assigning, comparing and copying'), Copy(R.Txt, 1, 300));
  R := DocsJ(['id', FORMATEA + '#Description']);
  var T := R['text'].Txt;
  Check('D16 Description de la API acaba en su primer subtitulo y dice los que siguen', T.StartsWith('## Description') and
    not T.Contains('See Also') and not T.Contains('Code Examples') and T.Contains('nn |') and Iguales(R['subsections'].Textos, ['See_Also',
    'Code_Examples']) and Es(R['note'].Txt, SN_DOCS_SUBSECCIONES), Cola(R.Txt, 400));
  R := DocsJ(['id', FORMATEA + '#See Also']);
  Check('D16 ...y cada una se lee por su titulo', R['text'].Txt.StartsWith('### See Also') and not R.Trae('subsections'), Copy(R.Txt, 1, 300));
  R := DocsJ(['id', 'topics:Anonymous_Methods_in_Delphi.htm#Anonymous_Methods_Variable_Binding']);
  Check('D16 una de temas con otras de su nivel lleva dentro las suyas, como antes', R['text'].Txt.Contains('### Variable Binding Mechanism') and
    not R.Trae('subsections') and not R['text'].Txt.Contains('## Utility of Anonymous Methods'), Copy(R.Txt, 1, 300));
end;

procedure TDelphiDocs.Mide;
begin
  // la ayuda no pide interruptor: este workspace tiene la zona de biblioteca encendida y el de SIN_ZONA no, y los dos la leen (D14)
  EscribeDos(Base + '\settings.ini', Format('[Server]'#10'BindIP=127.0.0.1'#10#10'[Workspace.Docs]'#10'Token=%s'#10'ReadOnlyToken=%s'#10 +
    'Roots=%s'#10'LibraryZone=1'#10#10'[Workspace.SinZona]'#10'Token=%s'#10'Roots=%s'#10, [TOKEN, RO_TOKEN, Base, SIN_ZONA, Base]));
  var Puerto := PuertoLibre;
  var Proc := ArrancaHttp(Puerto);
  Srv := Cliente(Puerto, TOKEN, 120, 'delphi-docs');
  var Version := TJson.De(Llama('delphi_workspace', []))['activeDelphi'].Txt;
  var EnDisco: TArray<string> := nil;
  if Version <> '' then
    EnDisco := AyudasEnElDisco(Version);
  var Primera := Docs(['command', 'search', 'query', 'FormatDateTime']);
  if Abre(Primera, SR_DOCS_SIN_AYUDA_FMT) and (EnDisco = nil) then
    NoMide('esta maquina no tiene la ayuda de RAD Studio instalada (ni en el registro ni en el disco)');
  // D0. (revisor de baterias de la 1.27) "se encuentra" es una busqueda que contesta con resultados: que no fuera SIN_AYUDA pasaba con
  // cualquier otro error o un timeout
  Check(Format('D0 la ayuda que el IDE registra se encuentra (%d en el disco, mirado sin el servidor)', [Length(EnDisco)]),
    not Fallo(Primera) and (IdsDe(Primera) <> nil), Copy(Primera, 1, 200));
  SeAnuncia;
  LasBuenasPrimero;
  ElTotal;
  PorMarco;
  UnaClase;
  UnaLarga;
  LasRaras;
  LasNegativas;
  DeOtros(Puerto);
  LasSecciones;
  Para(Proc);
end;

initialization
  Apunta('delphi_docs', 'delphi-docs battery', TDelphiDocs);

end.
