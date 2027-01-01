unit Bat.Listas1150;

{ El organizador de listas de ficheros (1.15.0).

  Una lista de ficheros en una respuesta va agrupada por carpeta: la carpeta UNA
  vez, completa y con su unidad virtual, y debajo cada fichero por su nombre
  (Lsp.Listas.TListaDeFicheros). La ruta repetida en cada entrada era el 42% de
  una pagina de delphi_list, el 80% del modo dirs y el 30% de delphi_projects
  (medido con el tokenizador de Qwen3.8 el 6-oct-2026); y un modelo pequeno
  compone la ruta de la forma agrupada igual de bien (45/45 contra 44/45).
  David: "centralizamos un organizador de respuestas para files y siempre lo
  usamos" y "si paginamos, las siguientes paginas deben empezar indicando la
  ruta otra vez".

    L1  delphi_list: folders = [(dir, files = [(name, size, modified)])], cada
        carpeta UNA vez en la pagina (su ruta sale una sola vez en el texto) y
        ninguna entrada lleva ruta
    L2  ...el dir es la ruta COMPLETA con su unidad virtual: la de disco al
        deshacerla, ninguna letra real en el texto y ninguna doble mascara
    L3  una pagina se sostiene sola: la que empieza a mitad de una carpeta la
        vuelve a nombrar; recorrer las paginas da los 60 sin repetir
    L4  dirs=true: la carpeta una vez y sus subcarpetas por su nombre
    L5  __pycache__ es compilado (el de Python): el modo ficheros lo esconde y
        lo cuenta como compilacion, igual que el modo dirs; nombrado como root,
        se lista (en vivo el 6-oct-2026: pattern=* lo ensenaba entero)
    L6  delphi_search: folders > files > hits; los aciertos sin ruta y con sus
        dos numeraciones; los 60 y en sus ficheros de disco
    L7  delphi_projects: una carpeta con un .dproj y un .groupproj sale
        agrupada una vez, sin 'project' ni 'dir' por entrada (recorria por
        MASCARA y le llegaban desordenados; un paseo desde el 8.3 de la 1.18.0);
        y el repositorio git UNA vez arriba (repos = [(dir, branch)]), no repo
        y branch en cada proyecto
    L8  ...y una pagina que empieza a mitad de una carpeta (en su .groupproj)
        vuelve a nombrarla
    L9  vault_search por paginas, como su hermana delphi_search: cortaba en el
        maximo con un "(limit reached)" y lo de detras no se alcanzaba; ahora
        dice de cuantos, desde donde y la pagina siguiente, y recorrerla llega
        a todos (contenido y nombres)
    L9b ...y un maxresults por ENCIMA del tope (5000 sobre 510 aciertos) daba 500
        en silencio: la cabecera lo dice, LIST-017, solo si el tope corta (la
        pagina siguiente, que cabe, no) - la nota de TPagina, la de toda lista
    L10 __history y __recovery (las copias muertas del IDE) no salen en list
        (ficheros y dirs) ni en search, y se CUENTAN como compilacion; y
        escribir dentro se niega (GUARD-005). Ninguna bateria lo miraba (David,
        6-oct-2026: "filtramos los __history y __recovery del IDE?")

  Lo de references, rename_symbol, symbols de carpeta, test discover, styles,
  paserver y definition lo miden sus baterias (leen con mc.ficheros y
  mc.aciertos); el sufijo [ruta del .dproj] de cada linea del build, test_round8.

  De tests\python\test_listas_1150.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  XML = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"></Project>'#10;

type
  TListas1150 = class(TPrueba)
  strict private
    procedure Git(const ALeido: TArray<string>);
    function Llama_(const Tool: string; const Args: array of const): string;
    function Misma(const VirtualDir: TJson; const Disco: string): Boolean;
    function DirsDe(const J: TJson; const Campo: string = 'folders'): TArray<string>;
    function Veces_(const Raw: string; const Ruta: TJson): Integer;
    function LasLineas(const T: string): TArray<string>;
  public
    procedure Mide; override;
  end;

procedure TListas1150.Git(const ALeido: TArray<string>);
begin
  Haz(['git', '-c', 'user.email=l7@x', '-c', 'user.name=l7'] + ALeido);
end;

function TListas1150.Llama_(const Tool: string; const Args: array of const): string;
begin
  Result := Llama(Tool, Args);
end;

{ El dir de la respuesta es ESA carpeta de disco (las dos largas: la base de las baterias puede venir en 8.3). }
function TListas1150.Misma(const VirtualDir: TJson; const Disco: string): Boolean;
begin
  Result := (Larga(RutaReal(VirtualDir.Txt)).ToLower = Larga(Disco).ToLower);
end;

function TListas1150.DirsDe(const J: TJson; const Campo: string = 'folders'): TArray<string>;
begin
  Result := Cada(J[Campo].Lista, function(const G: TJson): string
begin
  Result := G['dir'].Txt;
end);
end;

{ Cuantas veces sale una ruta en el texto de la respuesta (en JSON). }
function TListas1150.Veces_(const Raw: string; const Ruta: TJson): Integer;
begin
  Result := Veces(Ruta.Txt.Replace('\', '\\'), Raw);
end;

function TListas1150.LasLineas(const T: string): TArray<string>;
begin
  if T.Contains(#10#10) then
    Result := LosQue(Lineas(EnDos(T, #10#10)[High(EnDos(T, #10#10))]), function(const L: string): Boolean
begin
  Result := (L.Trim <> '');
end)
  else
    Result := nil;
end;

procedure TListas1150.Mide;
var
  I: Integer;
  Rel: string;
begin
  var Arbol := Jaula + '\Arbol';
  var A := Arbol + '\A';
  var B := Arbol + '\B';
  var C := Arbol + '\C';
  var PYC := C + '\__pycache__';
  var Proys := Jaula + '\Proys';
  // C\sub: el control en positivo del modo dirs (una negativa sobre una lista vacia no mide nada; revisor de baterias de la
  // 1.15.0)
  for var D in [A, B, PYC, C + '\sub', Proys + '\A', Proys + '\B'] do
    CreaCarpeta(D);
  var Filas1: TArray<TArray<string>> := [
    [A, 'A'],
    [B, 'B']];
  for var Fila in Filas1 do
  begin
    var Dir := Fila[0];
    var Letra := Fila[1];
    for I := 0 to 29 do
    begin
      EscribeDos(Dir + '\' + Format('U%s%.2d.pas', [Letra, I]),
        Format('unit U%s%.2d;'#10'interface'#10'implementation'#10'// marca listas'#10'end.'#10, [Letra, I]));
    end;
  end;
  EscribeDos(C + '\c.py', 'x = 1'#10);
  EscribeCrudo(PYC + '\c.cpython-314.pyc', StringOfChar(#0, 16));
  for Rel in ['A\Uno.dproj', 'A\Grupo.groupproj', 'B\Dos.dproj'] do
  begin
    EscribeDos(Proys + '\' + Rel, XML);
  end;
  // L10: una carpeta con su unit viva y las copias del IDE al lado
  var Hist := Jaula + '\Hist';
  for Rel in ['UVivo.pas', '__history\UVivo.pas.~1~', '__history\UViejo.pas', '__recovery\UVivo.pas'] do
  begin
    CreaCarpeta(ExtractFileDir(Hist + '\' + Rel));
    EscribeDos(Hist + '\' + Rel, '''
      unit UVivo;
      interface
      implementation
      // marca hist
      end.

      ''');
  end;
  // el control en positivo de L10 dirs
  CreaCarpeta(Hist + '\Vivo');
  // L7: Proys es un repositorio de VERDAD en una rama con barra, y Wt un worktree enlazado suyo (su .git es un FICHERO). La
  // rama la da git (RamaDelRepo, 1.22.2): el lector a mano de .git\HEAD cortaba fix/x en x y en un worktree no daba ninguna
  var WT := Jaula + '\Wt';
  Git(['init', '-q', '-b', 'fix/rama-l7', Proys]);
  Git(['-C', Proys, 'commit', '-q', '--allow-empty', '-m', 'l7']);
  Git(['-C', Proys, 'worktree', 'add', '-q', '-b', 'otra/rama-wt', WT]);
  EscribeDos(WT + '\Tres.dproj', XML);
  // ...y un proyecto suelto cuyo repo esta POR ENCIMA de la jaula (BASE): su rama no se le pregunta a git ni se dice (la
  // puerta de leer va antes de lanzarlo)
  Git(['init', '-q', '-b', 'rama-de-fuera', Base]);
  var Suelto := Jaula + '\Suelto';
  CreaCarpeta(Suelto);
  EscribeDos(Suelto + '\Cuatro.dproj', XML);
  // L9: un vault de 30 notas, FUERA de la jaula (dentro, las tools de ficheros no lo ensenan)
  var Vault := Base + '\vault';
  CreaCarpeta(Vault + '\notas');
  for I := 0 to 29 do
  begin
    Escribe(Vault + '\notas\' + Format('n%.2d.md', [I]), Crlf(Format('# Nota %d'#10#10'marca del vault'#10, [I])));
  end;
  // L9b: una nota de 510 lineas con su marca, en su carpeta (el paseo por nombres de L9 va por n*.md)
  CreaCarpeta(Vault + '\tope');
  Escribe(Vault + '\tope\larga.md', Crlf('# Larga'#10#10 + string.Join('', CadaNumero(0, 509, function(I: Integer): string
begin
  Result := Format('marca del tope %d'#10, [I]);
end))));
  Arranca(['DELPHI_MCP_VAULT_PATH=' + Vault, 'DELPHI_MCP_VAULT_READONLY=1']);
  // L1/L2
  var Raw := Llama_('delphi_list', ['root', Arbol]);
  var J := TJson.De(Raw);
  var Gs := J['folders'];
  Check('L1 delphi_list: dos carpetas (A y B), 30 ficheros cada una, total 60', (J['total'].Num = 60) and
    (Length(Gs.Lista) = 2) and Iguales(Cada(Gs.Lista, function(const G: TJson): string
begin
  Result := IntToStr(Length(G['files'].Lista));
end), [IntToStr(30), IntToStr(30)]), Copy(Raw, 1, 300));
  Check('L1 ...cada carpeta UNA vez: su ruta sale una sola vez en todo el texto', (Length(Gs.Lista) = 2) and
    Todos(Gs.Lista, function(const G: TJson): Boolean
begin
  Result := (Veces_(Raw, G.Debe('dir')) = 1);
end), Junta(Cada(Gs.Lista, function(const G: TJson): string
begin
  Result := IntToStr(Veces_(Raw, G['dir']));
end)));
  var Entradas := Dentro(Gs.Lista, 'files');
  Check('L1 ...y ninguna entrada lleva ruta: name, size y modified', (Entradas <> nil) and
    Todos(Entradas, function(const E: TJson): Boolean
begin
  Result := Mismos(Menos(E.Textos, nil), ['name', 'size', 'modified']);
end), Juntos(Copy(Entradas, 0, 2)));
  Check('L2 el dir es la ruta COMPLETA de la carpeta, con su unidad virtual', (Length(Gs.Lista) = 2) and
    EsVirtualDe(Gs.Lista[0]['dir'].Txt, A) and EsVirtualDe(Gs.Lista[1]['dir'].Txt, B), Junta(DirsDe(J)));
  // (revisor de baterias, 18-oct-2026) EL lector de la fuga: el de aqui no la veia tras un \n escapado en JSON (la n es una
  // letra)
  Check('L2 ...ninguna letra REAL en el texto y ninguna doble mascara', (FugaDeLetra(Raw) = nil) and
    not Raw.ToLower.Contains('srvsrv'), Copy(Raw, 1, 300));
  var Disco := Ordena(Cada(Debajo(A) + Debajo(B), function(P: string): string
begin
  Result := Larga(P).ToLower;
end));
  Check('L2 ...y carpeta + nombre son los 60 ficheros de disco',
    Iguales(Ordena(Cada(DeCadaGrupo(J), function(const E: TJson): string
begin
  Result := Larga(RutaReal(E.Debe('path').Txt)).ToLower;
end)), Disco), IntToStr(Length(DeCadaGrupo(J))));
  // L3
  var P2 := TJson.De(Llama_('delphi_list', ['root', Arbol, 'maxresults', 20, 'offset', 20]));
  var G2 := P2['folders'];
  Check('L3 la pagina que empieza a mitad de A vuelve a nombrar A: 10 de A y 10 de B', (Length(G2.Lista) = 2) and
    Misma(G2.Debe('[0]').Debe('dir'), A) and Misma(G2.Debe('[1]').Debe('dir'), B) and
    Iguales(Cada(G2.Lista, function(const G: TJson): string
begin
  Result := IntToStr(Length(G.Debe('files').Lista));
end), [IntToStr(10), IntToStr(10)]) and (G2.Debe('[0]').Debe('files').Debe('[0]').Debe('name').Txt = 'UA20.pas'),
  Junta(Cada(G2.Lista, function(const G: TJson): string
begin
  Result := Junta([G['dir'].Txt, IntToStr(Length(G['files'].Lista))]);
end)));
  var Vistos: TArray<string> := nil;
  var Ofs := 0;
  var Paginas := 0;
  var Repetidas := False;
  while Paginas < 10 do
  begin
    var Pg := TJson.De(Llama_('delphi_list', ['root', Arbol, 'maxresults', 20, 'offset', Ofs]));
    Inc(Paginas);
    Repetidas := Repetidas or (Length(DirsDe(Pg)) <> Length(Menos(DirsDe(Pg), nil)));
    Vistos := Vistos + Cada(DeCadaGrupo(Pg), function(const E: TJson): string
begin
  Result := E.Debe('path').Txt;
end);
    if not (Pg['hasMore'].Algo) then
      Break;
    Ofs := Pg.Debe('nextOffset').Num;
  end;
  Check('L3 ...recorrer las paginas de 20 da los 60 sin repetir, y ninguna repite carpeta', (Paginas = 3) and
    (Length(Vistos) = 60) and (Length(Menos(Vistos, nil)) = 60) and not Repetidas,
    Dice([Paginas, Length(Vistos), Length(Menos(Vistos, nil)), Repetidas]));
  // L4
  var Jd := TJson.De(Llama_('delphi_list', ['root', Arbol, 'dirs', True]));
  var Gd := Jd['folders'];
  Check('L4 dirs=true: la carpeta una vez y sus subcarpetas por su nombre', (Length(Gd.Lista) = 1) and
    Misma(Gd.Debe('[0]').Debe('dir'), Arbol) and Iguales(Gd.Debe('[0]')['dirs'].Textos, ['A', 'B', 'C']), Jd.Txt);
  // L5
  var Jc := TJson.De(Llama_('delphi_list', ['root', C, 'pattern', '*']));
  Check('L5 __pycache__ en el modo ficheros: no sale, y se cuenta como compilacion',
    Iguales(Cada(DeCadaGrupo(Jc), function(const E: TJson): string
begin
  Result := E.Debe('name').Txt;
end), ['c.py']) and (Jc['hiddenBuildArtifacts'].Num = 1), Jc.Txt);
  var Jcd := TJson.De(Llama_('delphi_list', ['root', C, 'dirs', True]));
  Check('L5 ...y el modo dirs lo cuenta en el MISMO cajon (y ensena la de al lado)',
    Iguales(Cada(DeCadaGrupo(Jcd, 'folders', 'dirs'), function(const E: TJson): string
begin
  Result := E.Debe('name').Txt;
end), ['sub']) and (Jcd['hiddenBuildArtifacts'].Num = 1) and not Jcd.Trae('hiddenToolFolders'), Jcd.Txt);
  // ...y su LIST-003 nombra la carpeta escondida MISMA (A10 llego al modo ficheros y no a este; y nombrar por ExtractFileDir
  // de una carpeta habria dado su padre, la raiz: revisor del paisaje de la 1.29.1)
  var Notad := Jcd['note'];
  // '(here:' tiene que ESTAR: el texto base de LIST-003 ya trae la lista de carpetas de compilacion (con __pycache__), y sin
  // el split devolvia la nota entera y pasaba siempre (medido el 11-nov contra 383ad8a5)
  Check('L5 ...y en el modo dirs LIST-003 nombra la carpeta escondida, no su padre (ROJO: no decia cual)',
    Es(Notad.Txt, SN_HIDDEN_ARTIFACTS_FMT) and Notad.Trae('(here:') and
    (Notad.Txt.Split(['(here:'])[High(Notad.Txt.Split(['(here:']))]).Contains('__pycache__'), Notad.Txt);
  var Jm := TJson.De(Llama_('delphi_list', ['root', C, 'pattern', '*.pyc']));
  Check('L5 ...una mascara que solo casa con lo escondido: lo cuenta (LIST-003) y NO dice que no caso',
    (Jm['total'].Num = 0) and (Jm['hiddenBuildArtifacts'].Num = 1) and not Es(Jm['maskNote'].Txt, SN_LIST_MASK_NO_MATCH_FMT),
    Jm.Txt);
  // A10 de cierre-final-1-29-1 (Hermes, 10-nov-2026): LIST-003 decia "pasa esa carpeta como root" sin decir cual; ahora la
  // nombra, y esa es la que se lista
  var Nota := Jc['note'];
  Check('L5 ...y LIST-003 nombra la carpeta que hay que pasar como root (ROJO: no decia cual)',
    Es(Nota.Txt, SN_HIDDEN_ARTIFACTS_FMT) and Nota.Trae('(here:') and
    (Nota.Txt.Split(['(here:'])[High(Nota.Txt.Split(['(here:']))]).Contains('__pycache__'), Nota.Txt);
  var Jp := TJson.De(Llama_('delphi_list', ['root', PYC, 'pattern', '*']));
  Check('L5 ...nombrado como root, se lista', Iguales(Cada(DeCadaGrupo(Jp), function(const E: TJson): string
begin
  Result := E.Debe('name').Txt;
end), ['c.cpython-314.pyc']), Jp.Txt);
  // 1.20.1: dirs=true en una carpeta SIN subcarpetas y con ficheros contestaba total:0 a secas, y parecia vacia (Flash, ronda
  // 3 del filtro de la 1.20)
  var Jpd := TJson.De(Llama_('delphi_list', ['root', PYC, 'dirs', True]));
  // en singular desde la 1.30 (MsgCuenta)
  Check('L5b dirs=true en una carpeta solo de ficheros: total 0 y LIST-014 dice cuantos ficheros hay',
    (Jpd['total'].Num = 0) and Es(Jpd['filesNote'].Txt, SN_LIST_DIRS_SOLO_FICHEROS_FMT) and Jpd['filesNote'].Trae('1 file:'),
    Jpd.Txt);
  Check('L5b ...y una con subcarpetas no lleva esa nota', not Jd.Trae('filesNote'), Jd.Txt);
  // 1.20.1: search admite un FICHERO como root; si no existe, WS-008 decia "Directory not found" y Flash creyo que no admitia
  // ficheros (17-oct)
  var Jx := Llama_('delphi_search', ['root', Arbol + '\NoEsta\Unidad.pas', 'query', 'x']);
  Check('L5c search con root = un fichero que no existe: WS-008 dice que no existe (ni carpeta ni fichero), no ' +
      '"Directory not found"', Abre(Jx, SR_WS_DIR_NOT_FOUND_FMT) and Jx.Contains('does not exist') and
    not Jx.Contains('Directory'), Copy(Jx, 1, 300));
  // L6
  Raw := Llama_('delphi_search', ['root', Arbol, 'query', 'marca listas', 'maxresults', 100]);
  var Js := TJson.De(Raw);
  Gs := Js['folders'];
  var Hits := Dentro(Dentro(Gs.Lista, 'files'), 'hits');
  Check('L6 delphi_search: folders > files > hits, cada carpeta y cada fichero una vez', (Js['total'].Num = 60) and
    (Length(Gs.Lista) = 2) and Todos(Gs.Lista, function(const G: TJson): Boolean
begin
  Result := (Veces_(Raw, G.Debe('dir')) = 1);
end) and Todos(Gs.Lista, function(const G: TJson): Boolean
begin
  Result := (Length(Cada(G.Debe('files').Lista, function(const F: TJson): string
begin
  Result := F.Debe('name').Txt;
end)) = Length(G.Debe('files').Lista)) and (Length(G.Debe('files').Lista) = 30);
end), Copy(Raw, 1, 300));
  Check('L6 ...los aciertos sin ruta, con line, line0, character0 y text', (Length(Hits) = 60) and
    Todos(Hits, function(const H: TJson): Boolean
begin
  Result := Mismos(Menos(H.Textos, nil), ['line', 'line0', 'character0', 'text']);
end) and Todos(Hits, function(const H: TJson): Boolean
begin
  Result := (H.Debe('line').Num = 4) and (H.Debe('line0').Num = 3) and (H.Debe('character0').Num = 3);
end), Juntos(Copy(Hits, 0, 2)));
  // delphi_search es una tool de ECO: su texto no pasa por el filtro de salida, asi que el dir lo enmascara el organizador o
  // nadie (en list y projects lo tapa ademas el filtro; medido con el mutante, 6-oct-2026)
  Check('L6 ...el dir de search sale con su unidad virtual, sin letra real (lo enmascara el organizador)',
    (Length(Gs.Lista) = 2) and Todos(Gs.Lista, function(const G: TJson): Boolean
begin
  Result := Alguno([A, B], function(const D: string): Boolean
begin
  Result := EsVirtualDe(G.Debe('dir').Txt, D);
end);
end) and (FugaDeLetra(Raw) = nil), Junta(DirsDe(Js)));
  var Ac := Aciertos(Js);
  Check('L6 ...y carpeta + fichero de cada acierto es un fichero de disco que lo contiene', (Length(Ac) = 60) and
    Todos(Ac, function(const ALeido: TJson): Boolean
begin
  Result := Texto(Larga(RutaReal(ALeido.Debe('path').Txt))).Contains('marca listas');
end), Juntos(Copy(Ac, 0, 2)));
  // L7/L8
  var Jpr := TJson.De(Llama_('delphi_projects', ['root', Proys]));
  // la lista conserva su nombre (solo files y dirs pasan a folders)
  var Gp := Jpr['projects'];
  Check('L7 delphi_projects: la carpeta del .dproj y del .groupproj UNA vez, aunque le lleguen desordenados',
    (Length(Gp.Lista) = 2) and Misma(Gp.Debe('[0]').Debe('dir'), Proys + '\A') and
    Misma(Gp.Debe('[1]').Debe('dir'), Proys + '\B') and
    Iguales(Cada(Gp.Debe('[0]').Debe('files').Lista, function(const F: TJson): string
begin
  Result := F.Debe('name').Txt;
end), ['Uno.dproj', 'Grupo.groupproj']) and Iguales(Cada(Gp.Debe('[1]').Debe('files').Lista, function(const F: TJson): string
begin
  Result := F.Debe('name').Txt;
end), ['Dos.dproj']), Junta(Cada(Gp.Lista, function(const G: TJson): string
begin
  Result := Junta([G['dir'].Txt, Junta(G.TextosDe(['files', 'name']))]);
end)));
  Check('L7 ...cada proyecto con su kind y sin project ni dir',
    Todos(Dentro(Gp.Lista, 'files'), function(const F: TJson): Boolean
begin
  Result := F.Trae('kind') and (Comunes(['project', 'dir', 'path'], Menos(F.Textos, nil)) = nil);
end), Gp.Txt);
  var Repos := Jpr['repos'];
  Check('L7 ...el repositorio UNA vez arriba (repos), con su rama; ni repo ni branch en cada proyecto',
    (Length(Repos.Lista) = 1) and Misma(Repos.Debe('[0]').Debe('dir'), Proys) and
    (Repos.Debe('[0]')['branch'].Txt = 'fix/rama-l7') and Gp.Algo and
    not Alguno(Dentro(Gp.Lista, 'files'), function(const F: TJson): Boolean
begin
  Result := (Comunes(['repo', 'branch'], Menos(F.Textos, nil)) <> nil);
end), Dice([Repos.Txt, Gp.Txt]));
  var Jwt := TJson.De(Llama_('delphi_projects', ['root', WT]));
  var Rw := Jwt['repos'];
  Check('L7 ...un worktree enlazado (su .git es un fichero) es su repo, con SU rama entera, preguntada a git (ROJO ' +
      'contra r1222q: el lector a mano no daba ninguna, y cortaba fix/rama-l7 en rama-l7)', (Length(Rw.Lista) = 1) and
    Misma(Rw.Debe('[0]').Debe('dir'), WT) and (Rw.Debe('[0]')['branch'].Txt = 'otra/rama-wt'), Jwt.Txt);
  var Jsu := TJson.De(Llama_('delphi_projects', ['root', Suelto]));
  var Rs := Jsu['repos'];
  Check('L7 ...un repo por ENCIMA de la jaula no se nombra ni su rama (control de jaula; ROJO contra r1222t: nombraba ' +
      'la carpeta de fuera)', not Rs.Algo and not Jsu.Txt.Contains('rama-de-fuera') and Jsu['projects'].Algo, Jsu.Txt);
  // (un paseo: Uno.dproj, Grupo.groupproj, Dos.dproj - el .groupproj es el 2o)
  var Jp3 := TJson.De(Llama_('delphi_projects', ['root', Proys, 'maxresults', 1, 'offset', 1]));
  var G3 := Jp3['projects'];
  Check('L8 ...la pagina que empieza en el .groupproj vuelve a nombrar su carpeta', (Length(G3.Lista) = 1) and
    Misma(G3.Debe('[0]').Debe('dir'), Proys + '\A') and
    Iguales(Cada(G3.Debe('[0]').Debe('files').Lista, function(const F: TJson): string
begin
  Result := F.Debe('name').Txt;
end), ['Grupo.groupproj']), Jp3.Txt);
  // L9 la pagina siguiente, leida con el texto del catalogo (no con la frase)
  var Siguiente := PatronDeFormato(SF_VAULT_SIGUIENTE_FMT, '(\d+)');
  var T1 := Llama_('vault_search', ['target', 'content', 'pattern', 'marca del vault', 'maxresults', 20]);
  Check('L9 vault_search por paginas: 20 de 30 desde 0, y dice la pagina siguiente (offset=20)',
    Abre(T1, SN_VAULT_RESULTADOS_FMT) and (Length(LasLineas(T1)) = 20) and
    T1.Contains(Format(SF_VAULT_PAGINA_FMT, [30, 0])) and T1.Contains(Format(SF_VAULT_SIGUIENTE_FMT, [20])), Copy(T1, 1, 300));
  var T2 := Llama_('vault_search', ['target', 'content', 'pattern', 'marca del vault', 'maxresults', 20, 'offset', 20]);
  Check('L9 ...la siguiente: las 10 que faltan, desde 20 y sin otra pagina', (Length(LasLineas(T2)) = 10) and
    T2.Contains(Format(SF_VAULT_PAGINA_FMT, [30, 20])) and not TRegEx.Match(T2, Siguiente).Success and
    (Comunes(Menos(LasLineas(T1), nil), Menos(LasLineas(T2), nil)) = nil), Copy(T2, 1, 300));
  var T3 := Llama_('vault_search', ['target', 'content', 'pattern', 'marca del vault']);
  Check('L9 ...si cabe en una pagina, ni de cuantos ni siguiente: las 30', (Length(LasLineas(T3)) = 30) and
    not (EnDos(T3, #10)[0]).Contains('offset='), Copy(T3, 1, 200));
  var Vistas: TArray<string> := nil;
  Ofs := 0;
  Paginas := 0;
  while Paginas < 10 do
  begin
    var Tn := Llama_('vault_search', ['target', 'files', 'pattern', 'n*.md', 'maxresults', 7, 'offset', Ofs]);
    Inc(Paginas);
    Vistas := Vistas + LasLineas(Tn);
    var M := TRegEx.Match(Tn, Siguiente);
    if not M.Success then
      Break;
    Ofs := StrToInt(M.Groups[1].Value);
  end;
  Check('L9 ...por nombres igual: paginas de 7 llegan a las 30 notas sin repetir', (Paginas = 5) and (Length(Vistas) = 30) and
    (Length(Menos(Vistas, nil)) = 30), Dice([Paginas, Length(Vistas)]));
  // L9b
  var Tope := Format(SN_LISTAS_TOPE_FMT, [500, 5000]);
  var Tt := Llama_('vault_search', ['target', 'content', 'pattern', 'marca del tope', 'maxresults', 5000]);
  Check('L9b vault_search maxresults=5000 sobre 510: 500 y la cabecera dice el tope (LIST-017)',
    (Length(LasLineas(Tt)) = 500) and (EnDos(Tt, #10#10)[0]).Contains(Tope), Copy(Tt, 1, 400));
  var Tt2 := Llama_('vault_search', ['target', 'content', 'pattern', 'marca del tope', 'maxresults', 5000, 'offset', 500]);
  Check('L9b ...(guarda) la siguiente, que cabe (10): sin nota del tope', (Length(LasLineas(Tt2)) = 10) and
    not Es(Tt2, SN_LISTAS_TOPE_FMT), Copy(Tt2, 1, 300));
  // L10
  var Jh := TJson.De(Llama_('delphi_list', ['root', Hist, 'pattern', '*']));
  Check('L10 list: solo la unit viva; las 3 copias de __history y __recovery, contadas como compilacion',
    Iguales(Cada(DeCadaGrupo(Jh), function(const E: TJson): string
begin
  Result := E.Debe('name').Txt;
end), ['UVivo.pas']) and (Jh['hiddenBuildArtifacts'].Num = 3), Jh.Txt);
  var Jhd := TJson.De(Llama_('delphi_list', ['root', Hist, 'dirs', True]));
  Check('L10 ...dirs=true: ninguna de las dos, y las dos contadas (y la viva de al lado, si)',
    Iguales(Cada(DeCadaGrupo(Jhd, 'folders', 'dirs'), function(const E: TJson): string
begin
  Result := E.Debe('name').Txt;
end), ['Vivo']) and (Jhd['hiddenBuildArtifacts'].Num = 2), Jhd.Txt);
  var Jhs := TJson.De(Llama_('delphi_search', ['root', Hist, 'query', 'marca hist']));
  Check('L10 ...search: el acierto de la viva y no el de las copias (contadas; la .~1~ no es Delphi)',
    Iguales(Cada(Aciertos(Jhs), function(const ALeido: TJson): string
begin
  Result := BoolToStr(ALeido.Debe('path').Txt.ToLower.EndsWith('\hist\uvivo.pas'), True);
end), [BoolToStr(True, True)]) and (Jhs['hiddenBuildArtifacts'].Num = 2), Jhs.Txt);
  // D6 de la 1.29.3 (16-nov): la LIST-003 de SEARCH nombraba la carpeta escondida con la letra REAL del disco: search es de
  // TOOLS_ECO y el filtro de salida no toca lo que compone. La de list pasa por el filtro y ya salia bien; ahora se enmascara
  // donde se compone, y list pasa dos veces: sin doble mascara
  var LosEtiqueta_2: TArray<string> := ['search', 'list'];
  var LosJn2: TArray<TJson> := [Jhs, Jh];
  for var N2 := 0 to 1 do
  begin
    var Etiqueta_ := LosEtiqueta_2[N2];
    var Jn := LosJn2[N2];
    var LaCola := Jn['note'].Txt.Split(['(here:'])[High(Jn['note'].Txt.Split(['(here:']))];
    Check(Format('L10 ...la LIST-003 de %s nombra las copias con su unidad virtual, sin la letra REAL ni doble mascara ' +
        '(ROJO en search: D:\...)', [Etiqueta_]), Jn['note'].Trae('(here:') and LaCola.Contains('__history') and
      LaCola.ToLower.Contains(Virtual(Larga(Hist + '\__history')).ToLower) and (FugaDeLetra(Jn['note'].Txt) = nil) and
      not LaCola.ToLower.Contains('srvsrv'), Jn['note'].Txt);
  end;
  var Negada := Llama_('delphi_textedit', ['path', Hist + '\__recovery\nota.txt', 'create', True, 'content', 'x']);
  Check('L10 ...y escribir dentro se niega (GUARD-005)', Abre(Negada, SR_GUARD_DEAD_IDE) and
    not Existe(Hist + '\__recovery\nota.txt'), Copy(Negada, 1, 200));
  // no se quedaba en la maquina (revisor de baterias de la 1.27)
end;

initialization
  Apunta('listas_1150', 'listas 1.15.0 battery', TListas1150);

end.
