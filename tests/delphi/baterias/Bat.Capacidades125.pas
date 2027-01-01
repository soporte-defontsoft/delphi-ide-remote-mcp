unit Bat.Capacidades125;

{ Las capacidades de la 1.25, una por una, de punta a punta por el protocolo.

  V39: delphi_docs search pagina como las demas listas.
  V44: delphi_search con contexto alrededor de cada acierto y con ficheros que se dejan fuera, por el
  mismo juez de mascaras que el paseo.
  V42: delphi_desktop con el PAServer caido, sin parametro nuevo: paclient se rinde solo y --timeout no lo acorta
  (medido: 21 s contra una IP que no contesta, con y sin el), asi que lo que sobraba era lo nuestro: subir el nodo
  despues de saber que no hay conexion, y retener a los demas perfiles mientras tanto. Contra paclient_stub, sin red.
  V45: delphi_git por campos: format name-only, log grep, add/commit/fetch action, clone branch. La enmienda de un
  commit que un remoto ya tiene se niega.
  V46: los nombres que un agente manda a delphi_build (friccion de Hermes del 22-oct): configuration y command, por la
  tabla de alias de siempre, sin coste en el contrato.
  V41: delphi_changeset stage con ops: varias operaciones en una llamada, todas o ninguna, y cada una por la misma
  puerta que una suelta (una ruta de dentro de ops no tiene otra).
  V12: delphi_build da los hints en su lista, sin gastar de mas: nada en quiet, sin repetirlos en la cola, con tope y
  cuenta.
  V132b: delphi_rename_symbol niega si una unidad que no escribe cambiaria de destino en silencio: la que usa las dos,
  con la renombrada DESPUES (medido con dcc: gana la ultima del uses, y las de implementation van despues), una global
  del interface. Ni un metodo, ni una rutina solo de implementation, ni una declaracion local, ni un nombre calificado.
  V224 (visto en vivo al probar V132b): de una llamada a una rutina con la cabecera en VARIAS lineas, el motor contesta una
  linea interior de la cabecera, que no la nombra: definition apuntaba ahi, references la rechazaba y rename se bloqueaba.
  V190b: delphi_definition dice que hay en el destino (name y text), sin otra llamada a delphi_read.
  V40: una local de nombre comun se puede renombrar: su alcance es su rutina (cada I de otra rutina la bloqueaba como
  homonimo, y el tope de candidatos se gastaba en todo el proyecto).

  De tests\python\test_capacidades_125.py. }

interface

implementation

uses
  Bat.Web, System.JSON, System.SysUtils, Bat.Ide, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  TOKEN = 'capacidades-125';

type
  TCapacidades125 = class(TPrueba)
  strict private
    DPR: string;
    Limpio: string;
    LM: string;
    LOG: string;
    Port: Integer;
    Proy: string;
    Repo_: string;
    RN: string;
    Scratch: string;
    Uloc: string;
    Upatch: string;
    Uusa: string;
    function Cliente_(const Nombre: string): TCliente;
    function Status(const C: TCliente; const Perfil: string): string;
    procedure Caido(const Perfil, Que: string);
    function Peticiones(const Perfil: string): TArray<string>;
    function Git(const Cmd: string; const Kw: array of const): string;
    function ElCrudo(const Args: TArray<string>; Cwd: string = ''): string;
    procedure Guarda(const Nombre: string; const ElTexto: string);
    function Cs(const Comando: string; const Kw: array of const): string;
    function Nuevo: string;
    procedure ConRutinas(N: Integer);
    function Compila(const Verbosidad: string): TJson;
    procedure Unidad(const Nombre: string; const DeInt: string = ''; const UsesInt: string = ''; const UsesImp: string = ''; const Cuerpo: string = '');
    function Renombra(const Ident: string; const Nuevo: string = 'Sumar'; const Modo: string = 'preview'): TJson;
    procedure Fuente(const Nombre: string; const ElTexto: string);
    procedure Donde(out ASale1: Integer; out ASale2: Integer; const Ruta: string; const Trozo: string; const Nombre: string);
    function Definicion(const Ruta: string; const Trozo: string; const Nombre: string): TJson;
    function RenombraLocal(const Trozo: string; const Nombre: string; const Nuevo: string; const Modo: string = 'preview'): TJson;
    procedure DondeEn(out ASale1: Integer; out ASale2: Integer; const Ruta: string; const Trozo: string; const Nombre: string);
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TCapacidades125.SitioDelExe: string;
begin
  Result := '';
end;

{ El primer acierto de ese fichero en una respuesta de delphi_search; y los ficheros que los tienen, en orden. }
function HitDe(const AResp: TJson; const ANombre: string): TJson;
begin
  for var F in DeCadaGrupo(AResp) do
    if F['name'].Txt = ANombre then
      Exit(F['hits'].Debe('[0]'));
  Result := TJson.De('');
end;

function ConHits(const AResp: TJson): string;
begin
  var Todo: TArray<string> := nil;
  for var F in DeCadaGrupo(AResp) do
    Todo := Todo + [F['name'].Txt];
  Result := string.Join(' ', Ordena(Todo));
end;

function TCapacidades125.Cliente_(const Nombre: string): TCliente;
begin
  var C: TCliente := Cliente(Port, TOKEN, 120);
  C := OtraSesion(C, Nombre);
  Result := C;
end;

function TCapacidades125.Status(const C: TCliente; const Perfil: string): string;
begin
  Result := C.Call('delphi_desktop', ['command', 'status', 'profile', Perfil], 120);
end;

procedure TCapacidades125.Caido(const Perfil, Que: string);
begin
  EscribeDos(Scratch + '\' + '_caido_' + Perfil, Que);
end;

function TCapacidades125.Peticiones(const Perfil: string): TArray<string>;
begin
  Exit(LosQue(Lineas(TextoUtf8(LOG)), function(const X: string): Boolean
    begin
      Result := X.EndsWith(' ' + Perfil);
    end));
end;

function TCapacidades125.Git(const Cmd: string; const Kw: array of const): string;
begin
  Result := Llama('delphi_git', Une(['repo', Repo_, 'command', Cmd], Kw));
end;

function TCapacidades125.ElCrudo(const Args: TArray<string>; Cwd: string = ''): string;
begin
  if Cwd = '' then
    Cwd := Repo_;
  Result := Ejecuta(['git'] + Args, Cwd).Texto.Trim;
end;

procedure TCapacidades125.Guarda(const Nombre: string; const ElTexto: string);
begin
  EscribeDos(Repo_ + '\' + Nombre, ElTexto);
end;

function TCapacidades125.Cs(const Comando: string; const Kw: array of const): string;
begin
  Result := Llama('delphi_changeset', Une(['command', Comando], Kw));
end;

function TCapacidades125.Nuevo: string;
begin
  Result := IdDeChangeset(Cs('begin', []));
end;

procedure TCapacidades125.ConRutinas(N: Integer);
begin
  var Rutinas := string.Join('', CadaNumero(0, N - 1, function(I: Integer): string
begin
  Result := Format('procedure P%d;'#13#10'var'#13#10'  X: Integer;'#13#10'begin'#13#10'  X := %d;'#13#10'end;'#13#10#13#10,
    [I, I]);
end));
  Escribe(DPR, StringReplace(Limpio, 'begin', Rutinas + 'begin', []), Ansi);
end;

function TCapacidades125.Compila(const Verbosidad: string): TJson;
begin
  Result := TJson.De(Llama('delphi_build', ['project', Proy, 'platform', 'Win64', 'config', 'Debug', 'verbosity', Verbosidad],
    180));
end;

procedure TCapacidades125.Unidad(const Nombre: string; const DeInt: string = ''; const UsesInt: string = ''; const UsesImp: string = ''; const Cuerpo: string = '');
begin
  Escribe(RN + '\' + Nombre + '.pas', Format('unit ' +
      '%s;'#13#10#13#10'interface'#13#10#13#10'%s%s'#13#10'implementation'#13#10#13#10'%s%s'#13#10'end.'#13#10,
    [Nombre, IfThen((UsesInt <> ''), Format('uses'#13#10'  %s;'#13#10#13#10, [UsesInt]), ''), DeInt,
    IfThen((UsesImp <> ''), Format('uses'#13#10'  %s;'#13#10#13#10, [UsesImp]), ''), Cuerpo]), Ansi);
end;

function TCapacidades125.Renombra(const Ident: string; const Nuevo: string = 'Sumar'; const Modo: string = 'preview'): TJson;
begin
  var LasLineas := DeAnsi(Crudo(Upatch)).Split([#13#10]);
  var I := IndiceDe(LasLineas, function(const L: string): Boolean
    begin
      Result := L.Contains(Ident) and (L.Contains('procedure') or L.Contains('TC.'));
end);
  Result := TJson.De(Llama('delphi_rename_symbol',
    ['path', Upatch, 'line', I, 'character', LasLineas[I].IndexOf(Ident) + 1, 'newname', Nuevo, 'mode', Modo], 240));
end;

procedure TCapacidades125.Fuente(const Nombre: string; const ElTexto: string);
begin
  Escribe(LM + '\' + Nombre, ElTexto.Replace(#10, #13#10), Ansi);
end;

procedure TCapacidades125.Donde(out ASale1: Integer; out ASale2: Integer; const Ruta: string; const Trozo: string; const Nombre: string);
begin
  var LsLeido := DeAnsi(Crudo(Ruta)).Split([#13#10]);
  var I := IndiceDe(LsLeido, function(const L: string): Boolean
    begin
      Result := L.Contains(Trozo);
end);
  ASale1 := I;
  ASale2 := LsLeido[I].IndexOf(Nombre) + 1;
end;

function TCapacidades125.Definicion(const Ruta: string; const Trozo: string; const Nombre: string): TJson;
begin
  var I: Integer;
  var C: Integer;
  Donde(I, C, Ruta, Trozo, Nombre);
  Result := TJson.De(Llama('delphi_definition', ['path', IfThen((Ruta = Uusa), Uusa, Ruta), 'line', I, 'character', C], 120));
end;

function TCapacidades125.RenombraLocal(const Trozo: string; const Nombre: string; const Nuevo: string; const Modo: string = 'preview'): TJson;
begin
  var I: Integer;
  var C: Integer;
  DondeEn(I, C, Uloc, Trozo, Nombre);
  Result := TJson.De(Llama('delphi_rename_symbol', ['path', Uloc, 'line', I, 'character', C, 'newname', Nuevo, 'mode', Modo],
    240));
end;

procedure TCapacidades125.DondeEn(out ASale1: Integer; out ASale2: Integer; const Ruta: string; const Trozo: string; const Nombre: string);
begin
  // en el primer caracter: con un nombre de una letra, uno mas cae fuera de el
  var LsLeido := DeAnsi(Crudo(Ruta)).Split([#13#10]);
  var I := IndiceDe(LsLeido, function(const L: string): Boolean
    begin
      Result := L.Contains(Trozo);
end);
  ASale1 := I;
  ASale2 := LsLeido[I].IndexOf(Trozo) + Trozo.IndexOf(Nombre);
end;

{ La primera linea que empieza asi, desde esa (0-based); -1 si no hay. }
function EmpiezaEn(const ALineas: TArray<string>; const AEmpieza: string; ADesde: Integer = 0): Integer;
begin
  for Result := ADesde to High(ALineas) do
    if ALineas[Result].StartsWith(AEmpieza) then
      Exit;
  Result := -1;
end;

procedure TCapacidades125.Mide;
var
  DERdpr: string;
  Ad: string;
  B: TJson;
  C: TJson;
  DLeido: string;
  DeA: string;
  DeB: string;
  ElFinal: string;
  Host: string;
begin
  var Raiz := Base + '\raiz';
  CreaCarpeta(Raiz);
  Escribe(Raiz + '\UNo.pas', 'unit UNo;'#13#10'// uno'#13#10'// dos'#13#10'// AGUJA'#13#10'// cuatro'#13#10'// ' +
      'cinco'#13#10'end.'#13#10);
  Escribe(Raiz + '\UDos_test.pas', 'unit UDos_test;'#13#10'// AGUJA'#13#10'end.'#13#10);
  Escribe(Raiz + '\Vieja.pas', 'unit Vieja;'#13#10'// AGUJA'#13#10'end.'#13#10);
  Arranca(['DELPHI_MCP_ROOTS=' + Raiz, 'DELPHI_MCP_GIT_REMOTES=127.0.0.1']);
  // V39 - delphi_docs search
  var T := Llama('delphi_docs', ['command', 'search', 'query', 'TStringList', 'limit', 3]);
  if Es(T, SR_DOCS_SIN_AYUDA_FMT) then
    Writeln('NOTA: sin ayuda instalada: V39 no se mide aqui')
  else
  begin
    var A := TJson.Cargado(T);
    Check('V39 search da su pagina: total, shown, hasMore y nextOffset', (A['shown'].Num = 3) and A['hasMore'].Si and
      (A['nextOffset'].Num = 3) and (A['total'].Num(0) > 3), Copy(T, 1, 300));
    var T2 := Llama('delphi_docs', ['command', 'search', 'query', 'TStringList', 'limit', 3, 'offset', A['nextOffset'].Num(3)]);
    if T2.StartsWith('{') then
      B := TJson.Cargado(T2)
    else
      B := TJson.De('{}');
    var IdsA := Cada(A['results'].Lista, function(const R: TJson): string
    begin
      Result := R.Debe('id').Txt;
end);
    var IdsB := Cada(B['results'].Lista, function(const R: TJson): string
    begin
      Result := R.Debe('id').Txt;
end);
    Check('V39 la pagina siguiente trae otras, sin repetir', (Length(IdsB) = 3) and
      (Comunes(Menos(IdsA, nil), Menos(IdsB, nil)) = nil), Copy(T2, 1, 300));
    Check('V39 y dice su offset', B['offset'].Num = 3, Copy(T2, 1, 200));
    var T3 := Llama('delphi_docs', ['command', 'search', 'query', 'TStringList', 'offset', 100000]);
    if T3.StartsWith('{') then
      C := TJson.Cargado(T3)
    else
      C := TJson.De('{}');
    Check('V39 un offset mas alla del final: lista vacia, hasMore false', C['results'].Vacia and C['hasMore'].No,
      Copy(T3, 1, 200));
    var T4 := Llama('delphi_docs', ['command', 'search', 'query', 'TStringList', 'limit', 99]);
    // el tope, no 'como mucho': <= 25 pasaba con limit ignorado (10 por defecto) o con 0 (revisor de baterias de la 1.27). Con
    // mas de 25 resultados, 25 justos
    var D4 := TJson.Cargado(T4);
    Check('V39 limit sigue con su tope de 25', (D4['total'].Num(0) > 25) and (D4['shown'].Num = 25), Copy(T4, 1, 200));
  end;
  // V44 - delphi_search: contexto
  var D := TJson.Cargado(Llama('delphi_search', ['root', Raiz + '\UNo.pas', 'query', 'AGUJA', 'context', 2]));
  var H := HitDe(D, 'UNo.pas');
  Check('V44 context: las dos de antes y las dos de despues, tal cual', Iguales(H['before'].Textos, ['// uno', '// dos']) and
    Iguales(H['after'].Textos, ['// cuatro', '// cinco']) and (H['text'].Txt = '// AGUJA'), D.Txt);
  Check('V44 y el acierto sigue en su sitio', (H['line'].Num = 4) and (H['line0'].Num = 3), H.Txt);
  D := TJson.Cargado(Llama('delphi_search', ['root', Raiz + '\UNo.pas', 'query', 'unit UNo', 'context', 3]));
  H := HitDe(D, 'UNo.pas');
  Check('V44 context en la primera linea: before vacio', H['before'].Vacia and (Length(H['after'].Lista) = 3), H.Txt);
  // el tope de VERDAD: 12 lineas antes del acierto. Con AGUJA en la linea 4 solo habia 3, y len == 3 pasaba con cualquier tope
  // (revisor de baterias de la 1.27). Se planta y se quita aqui: las de abajo cuentan los ficheros de RAIZ
  var Larga_ := Raiz + '\ULarga.pas';
  var Doce := '';
  for var I := 0 to 11 do
    Doce := Doce + Format('// l%d'#13#10, [I]);
  Escribe(Larga_, 'unit ULarga;'#13#10 + Doce + '// TOPEHIT'#13#10'end.'#13#10, Ansi);
  D := TJson.Cargado(Llama('delphi_search', ['root', Larga_, 'query', 'TOPEHIT', 'context', 500]));
  Borra(Larga_);
  Check('V44 context tiene su tope (10, el que dice su esquema)',
    Length(HitDe(D, 'ULarga.pas')['before'].Lista) = 10, D.Txt);
  D := TJson.Cargado(Llama('delphi_search', ['root', Raiz + '\UNo.pas', 'query', 'AGUJA']));
  Check('V44 sin context, ni before ni after', HitDe(D, 'UNo.pas').Trae('line') and
    not HitDe(D, 'UNo.pas').Trae('before') and not HitDe(D, 'UNo.pas').Trae('after'), D.Txt);
  // V44 - delphi_search: exclude
  D := TJson.Cargado(Llama('delphi_search', ['root', Raiz, 'query', 'AGUJA']));
  Check('V44 sin exclude, los tres', ConHits(D) = 'UDos_test.pas UNo.pas Vieja.pas', D.Txt);
  D := TJson.Cargado(Llama('delphi_search', ['root', Raiz, 'query', 'AGUJA', 'exclude', '*_test.pas;Vie*.pas']));
  Check('V44 exclude deja fuera lo suyo y lo cuenta', (ConHits(D) = 'UNo.pas') and
    (D['excluded'].Num = 2) and (D['filesScanned'].Num = 1), D.Txt);
  T := Llama('delphi_search', ['root', Raiz, 'query', 'AGUJA', 'exclude', '..\*.pas']);
  Check('V44 exclude que no es una mascara: su negativa', Es(T, SR_WS_PATTERN_DEBE_SER_MASCARA_FMT), Copy(T, 1, 200));
  T := Llama('delphi_search', ['root', Raiz + '\UNo.pas', 'query', 'AGUJA', 'exclude', '*.pas']);
  Check('V44 exclude con UN fichero por raiz: SEARCH-010', Es(T, SR_SEARCH_EXCLUDE_CON_FICHERO_FMT), Copy(T, 1, 200));
  D := TJson.Cargado(Llama('delphi_search', ['root', Raiz, 'query', 'AGUJA', 'exclude', '*.pas', 'pattern', '*.pas']));
  Check('V44 todo fuera: no dice que la mascara no casa', (D['excluded'].Num = 3) and not D.Trae('maskNote'), D.Txt);
  // V45 - delphi_git por campos
  Repo_ := Raiz + '\g';
  CreaCarpeta(Repo_ + '\sub');
  Git('init', []);
  Git('config', ['name', 'user.name', 'message', 'Bateria']);
  Git('config', ['name', 'user.email', 'message', 'bateria@example.com']);
  Guarda('a.txt', 'uno'#10);
  Guarda('sub\b.txt', 'uno'#10);
  Git('add', ['paths', Lista(['.'])]);
  Git('commit', ['message', 'Primero con AGUJA']);
  Guarda('a.txt', 'dos'#10);
  Git('add', ['paths', Lista(['a.txt'])]);
  Git('commit', ['message', 'Segundo']);
  // format name-only
  Guarda('a.txt', 'tres'#10);
  T := Git('diff', ['format', 'name-only']);
  Check('V45 diff format=name-only: los nombres, sin el cambio', T.Contains('a.txt') and not T.Contains('@@') and
    not T.Contains('tres'), Copy(T, 1, 300));
  T := Git('diff', ['format', 'xx']);
  Check('V45 un format que no va lo dice, name-only incluido', Es(T, SR_GIT_FORMATO_FMT) and T.Contains('name-only'),
    Copy(T, 1, 200));
  // log grep
  T := Git('log', ['grep', 'aguja']);
  Check('V45 log grep: por el mensaje, sin distinguir mayusculas', T.Contains('Primero con AGUJA') and
    not T.Contains('Segundo'), Copy(T, 1, 300));
  T := Git('log', ['grep', 'AG.JA']);
  // git contesto (exit=0): "no sale Primero" pasaba tambien con la orden negada (revisor de baterias de la 1.27)
  Check('V45 log grep es texto, no una expresion', LlegoAGit(T) and not Fallo(T) and not T.Contains('Primero'),
    Copy(T, 1, 300));
  T := Git('log', ['grep', 'x" --output=fuera.txt "']);
  Check('V45 log grep con comillas sigue siendo un solo argumento', LlegoAGit(T) and not Fallo(T) and
    not Existe(Repo_ + '\fuera.txt'), Copy(T, 1, 300));
  T := Git('status', ['grep', 'x']);
  Check('V45 grep no va con otro comando', Es(T, SR_GIT_NO_VA_CON_COMANDO_FMT), Copy(T, 1, 200));
  // add action=update
  Guarda('nuevo.txt', 'x'#10);
  T := Git('add', []);
  Check('V45 add sin paths ni action sigue pidiendo paths', Es(T, SR_GIT_ADD_NEEDS_PATHS), Copy(T, 1, 200));
  T := Git('add', ['action', 'xx']);
  Check('V45 add con otra action: GIT-085', Es(T, SR_GIT_ACTION_NO_VA_FMT) and T.Contains('update'), Copy(T, 1, 200));
  T := Git('add', ['action', 'update']);
  var St := ElCrudo(['status', '--porcelain']);
  Check('V45 add action=update: lo seguido que cambio, lo nuevo no', St.Contains('M  a.txt') and St.Contains('?? nuevo.txt'),
    Dice([St, Copy(T, 1, 200)]));
  ElCrudo(['reset', '-q']);
  Guarda('sub\b.txt', 'dos'#10);
  T := Llama('delphi_git', ['repo', Repo_ + '\sub', 'command', 'add', 'action', 'update']);
  St := ElCrudo(['status', '--porcelain']);
  Check('V45 add action=update desde una subcarpeta: el repo entero', St.Contains('M  a.txt') and St.Contains('M  sub/b.txt'),
    Dice([St, Copy(T, 1, 200)]));
  ElCrudo(['reset', '-q']);
  ElCrudo(['checkout', '-q', '--', 'sub/b.txt']);
  T := Git('add', ['action', 'update', 'paths', Lista(['a.txt'])]);
  Check('V45 add action=update con paths: solo esos', ElCrudo(['status', '--porcelain']).Contains('M  a.txt'), Copy(T, 1, 200));
  // commit action=amend
  var Antes := ElCrudo(['rev-list', '--count', 'HEAD']);
  T := Git('commit', ['action', 'amend']);
  Check('V45 amend sin message: con lo preparado y el mismo mensaje', (ElCrudo(['rev-list', '--count', 'HEAD']) = Antes) and
    (ElCrudo(['log', '-1', '--format=%s']) = 'Segundo') and (ElCrudo(['show', 'HEAD:a.txt']).Trim = 'tres'),
    Dice([Copy(T, 1, 200), ElCrudo(['log', '-2', '--oneline'])]));
  T := Git('commit', ['action', 'amend', 'message', 'Segundo, corregido']);
  Check('V45 amend con message: lo cambia', (ElCrudo(['rev-list', '--count', 'HEAD']) = Antes) and
    (ElCrudo(['log', '-1', '--format=%s']) = 'Segundo, corregido'), Copy(T, 1, 200));
  T := Git('commit', ['action', 'xx', 'message', 'm']);
  Check('V45 commit con otra action: GIT-085', Es(T, SR_GIT_ACTION_NO_VA_FMT) and T.Contains('amend'), Copy(T, 1, 200));
  T := Git('commit', []);
  Check('V45 commit sin message ni amend sigue pidiendolo', Es(T, SR_GIT_COMMIT_NEEDS_MESSAGE), Copy(T, 1, 200));
  // la enmienda de lo que un remoto ya tiene
  var Cabeza := ElCrudo(['rev-parse', 'HEAD']);
  ElCrudo(['update-ref', 'refs/remotes/origin/main', 'HEAD']);
  T := Git('commit', ['action', 'amend', 'message', 'no']);
  Check('V45 amend de un commit que un remoto tiene: GIT-086, y el commit sigue', Es(T, SR_GIT_AMEND_YA_ENVIADO) and
    (ElCrudo(['rev-parse', 'HEAD']) = Cabeza), Copy(T, 1, 300));
  ElCrudo(['update-ref', '-d', 'refs/remotes/origin/main']);
  // fetch action=prune y clone branch, contra un remoto de verdad
  var Bare := Raiz + '\rem.git';
  ElCrudo(['init', '-q', '--bare', Bare]);
  ElCrudo(['remote', 'add', 'origin', Bare]);
  ElCrudo(['push', '-q', 'origin', 'HEAD:refs/heads/principal', 'HEAD:refs/heads/vieja']);
  T := Git('fetch', ['remote', 'origin']);
  Check('V45 control: fetch trae las ramas', ElCrudo(['branch', '-r']).Contains('origin/vieja'), Copy(T, 1, 200));
  ElCrudo(['update-ref', '-d', 'refs/heads/vieja'], Bare);
  T := Git('fetch', ['remote', 'origin']);
  Check('V45 fetch sin prune la deja', ElCrudo(['branch', '-r']).Contains('origin/vieja'), Copy(T, 1, 200));
  T := Git('fetch', ['remote', 'origin', 'action', 'xx']);
  Check('V45 fetch con otra action: GIT-085', Es(T, SR_GIT_ACTION_NO_VA_FMT) and T.Contains('prune'), Copy(T, 1, 200));
  T := Git('fetch', ['remote', 'origin', 'action', 'prune']);
  var Ramas := ElCrudo(['branch', '-r']);
  Check('V45 fetch action=prune la quita, y la otra sigue', not Ramas.Contains('origin/vieja') and
    Ramas.Contains('origin/principal'), Dice([Copy(T, 1, 200), Ramas]));
  // un refspec de espejo: --prune borraria ramas LOCALES que el remoto no tiene
  ElCrudo(['branch', 'solo-aqui']);
  ElCrudo(['config', '--add', 'remote.origin.fetch', '+refs/heads/*:refs/heads/*']);
  T := Git('fetch', ['remote', 'origin', 'action', 'prune']);
  Check('V45 prune con un refspec que escribe en ramas locales: GIT-087, y la rama sigue', Es(T, SR_GIT_PRUNE_RAMAS_FMT) and
    ElCrudo(['branch']).Contains('solo-aqui'), Dice([Copy(T, 1, 300), ElCrudo(['branch'])]));
  ElCrudo(['config', '--unset', 'remote.origin.fetch', '\+refs/heads/\*:refs/heads/\*']);
  ElCrudo(['update-ref', 'refs/heads/otra', Cabeza], Bare);
  ElCrudo(['update-server-info'], Bare);
  var Web := TWeb.Create(Raiz);
  var URL := Format('http://127.0.0.1:%d/rem.git', [Web.Puerto]);
  var CL := Raiz + '\cl';
  T := Llama('delphi_git', ['repo', CL, 'command', 'clone', 'message', URL, 'branch', 'otra']);
  Check('V45 clone branch: esa rama, con el arbol', Existe(CL + '\a.txt') and
    (ElCrudo(['branch', '--show-current'], CL) = 'otra'), Copy(T, 1, 300));
  var CL2 := Raiz + '\cl2';
  T := Llama('delphi_git', ['repo', CL2, 'command', 'clone', 'message', URL, 'branch', 'no..vale']);
  Check('V45 clone con un nombre que git no admite: su negativa, sin carpeta', Es(T, SR_GIT_NOMBRE_NO_VALE_FMT) and
    not Existe(CL2), Copy(T, 1, 300));
  T := Llama('delphi_git', ['repo', CL2, 'command', 'clone', 'message', URL, 'branch', 'noexiste']);
  Check('V45 clone de una rama que no esta: lo dice git, sin carpeta', T.Contains('noexiste') and not Existe(CL2),
    Copy(T, 1, 300));
  Web.Free;
  // V46 - los nombres que Hermes mando a delphi_build
  T := Llama('delphi_create', ['kind', 'project-console', 'name', 'Alias', 'dir', Raiz + '\alias']);
  var Dproj := Raiz + '\alias\Alias.dproj';
  Check('V46 fixture: el proyecto', Existe(Dproj), Copy(T, 1, 200));
  T := Llama('delphi_build', ['project', Dproj, 'command', 'build', 'configuration', 'Release', 'platform', 'Win64'], 180);
  Check('V46 build con command y configuration: compila, en esa configuracion', TJson.De(T)['success'].Si and
    Existe(Raiz + '\alias\Win64\Release\Alias.exe'), Copy(T, 1, 300));
  T := Llama('delphi_build', ['project', Dproj, 'configuration', 'NoExiste', 'platform', 'Win64'], 60);
  Check('V46 configuration llega a su juez: una que el proyecto no declara se niega', T.Contains('NoExiste') and
    not TJson.De(T)['success'].Si, Copy(T, 1, 300));
  T := Llama('delphi_build', ['project', Dproj, 'configuration', 'Release', 'config', 'Debug'], 60);
  Check('V46 el alias con otro valor que el real: la negativa de siempre', Es(T, SR_ARG_ALIAS_OTRO_VALOR_FMT), Copy(T, 1, 300));
  D := TJson.Cargado(Llama('delphi_list', ['path', Raiz, 'pattern', 'UNo.pas']));
  Check('V46 control: path ya valia en delphi_list', (D['total'].Num(0) >= 1) or D['folders'].Algo, D.Txt);
  // V41 - delphi_changeset stage con ops
  var CS_2 := Raiz + '\cs';
  CreaCarpeta(CS_2);
  var A_2 := CS_2 + '\a.txt';
  var B_2 := CS_2 + '\b.txt';
  var M1 := CS_2 + '\m1.txt';
  var M2 := CS_2 + '\m2.txt';
  var N_2 := CS_2 + '\n.txt';
  for var Ruta in [A_2, B_2, M1] do
  begin
    Escribe(Ruta, 'uno'#13#10'dos'#13#10);
  end;
  var ID := Nuevo;
  T := Cs('stage', ['id', ID, 'ops', Lista([Obj(['kind', 'edit', 'path', A_2, 'old', 'uno', 'new', 'UNO']),
    Obj(['kind', 'edit', 'path', Virtual(B_2), 'old', 'dos', 'new', 'DOS']),
    Obj(['kind', 'create', 'path', N_2, 'content', 'nuevo']), Obj(['kind', 'move', 'path', M1, 'dest', M2])])]);
  Check('V41 ops: las cuatro apiladas, y dice cada una', (Veces(Etiqueta(SN_CHANGESET_STAGED_FMT), T) = 4) and not Fallo(T),
    Copy(T, 1, 400));
  Check('V41 ops: lo que vale para todas, una vez', Veces('MANDATORY', T) = 1, Copy(T, 1, 600));
  var P := Cs('preview', ['id', ID]);
  Check('V41 ops: el preview las ve, con la unidad virtual ya traducida', not Fallo(P), Copy(P, 1, 400));
  T := Cs('commit', ['id', ID]);
  DeA := Crudo(A_2);
  DeB := Crudo(B_2);
  Check('V41 ops: el commit las aplica todas, en su orden', (DeA = 'UNO'#13#10'dos'#13#10) and
    (DeB = 'uno'#13#10'DOS'#13#10) and Existe(N_2) and Existe(M2) and not Existe(M1), Dice([Copy(T, 1, 300), DeA, DeB]));
  // todas o ninguna, y cada una por la puerta de una suelta
  var Fuera := Base + '\fuera-de-la-raiz.txt';
  ID := Nuevo;
  T := Cs('stage', ['id', ID, 'ops', Lista([Obj(['kind', 'edit', 'path', A_2, 'old', 'dos', 'new', 'X']),
    Obj(['kind', 'create', 'path', Fuera, 'content', 'x'])])]);
  Check('V41 una ruta fuera de la jaula dentro de ops: su negativa, la de siempre', Es(T, SR_CHANGESET_OP_NEGADA_FMT) and
    T.Contains('GUARD-'), Copy(T, 1, 300));
  P := Cs('preview', ['id', ID]);
  Check('V41 ...y la que iba delante no se queda apilada', not P.Contains('a.txt'), Copy(P, 1, 300));
  Cs('commit', ['id', ID]);
  Check('V41 ...ni el fichero cambia, ni fuera hay nada', (Crudo(A_2) = DeA) and not Existe(Fuera), Fuera);
  T := Cs('stage', ['id', ID, 'ops', Lista([Obj(['kind', 'edit', 'path', '\\192.0.2.1\s\x.pas', 'old', 'a', 'new', 'b'])])]);
  Check('V41 un UNC ajeno dentro de ops: negado por texto, como uno suelto', Es(T, SR_CHANGESET_OP_NEGADA_FMT) and
    T.Contains('GUARD-'), Copy(T, 1, 300));
  T := Cs('stage', ['id', ID, 'ops', Lista([Obj(['kind', 'edit', 'path', A_2, 'old', 'dos', 'new', 'X', 'noexiste', 1])])]);
  Check('V41 un campo que no existe dentro de una op: SYS-015', Es(T, SR_CHANGESET_OP_NEGADA_FMT) and
    Es(T, SR_SYS_UNKNOWN_PARAM_FMT), Copy(T, 1, 300));
  T := Cs('stage', ['id', ID, 'ops', Lista([Obj(['kind', 'delete', 'path', A_2, 'old', 'dos'])])]);
  Check('V41 lo que no es de su kind, como en una suelta', Es(T, SR_CHANGESET_NO_ES_DE_KIND_FMT), Copy(T, 1, 300));
  for var Campo in ['command', 'id', 'ops'] do
  begin
    var Op := Obj(['kind', 'edit', 'path', A_2]);
    if Campo = 'ops' then
      Op.AddPair('ops', TJSONArray.Create)
    else
      Anade(Op, [Campo, IfThen(Campo = 'id', 'otro', 'commit')]);
    T := Cs('stage', ['id', ID, 'ops', Lista([Op])]);
    Check(Format('V41 una op no lleva %s', [Campo]), Es(T, SR_CHANGESET_OP_CAMPO_FMT), Copy(T, 1, 300));
  end;
  T := Cs('stage', ['id', ID, 'ops', TJSONArray.Create]);
  Check('V41 ops de 0: su negativa', Es(T, SR_CHANGESET_OPS_LISTA_FMT), Copy(T, 1, 300));
  T := Cs('stage', ['id', ID, 'ops', Lista(['texto'])]);
  Check('V41 ops de 1: su negativa', Es(T, SR_CHANGESET_OPS_LISTA_FMT) or Es(T, SR_CHANGESET_OP_NEGADA_FMT), Copy(T, 1, 300));
  var Cincuenta := TJSONArray.Create;
  for var I := 1 to 51 do
    Cincuenta.AddElement(Obj(['kind', 'delete', 'path', A_2]));
  T := Cs('stage', ['id', ID, 'ops', Cincuenta]);
  Check('V41 ops de 51: su negativa', Es(T, SR_CHANGESET_OPS_LISTA_FMT), Copy(T, 1, 300));
  T := Cs('stage', ['id', ID, 'kind', 'edit', 'ops', Lista([Obj(['kind', 'delete', 'path', A_2])])]);
  Check('V41 ops con kind: no se mezclan', Es(T, SR_CHANGESET_NO_VA_CON_COMANDO_FMT), Copy(T, 1, 300));
  T := Cs('preview', ['id', ID, 'ops', Lista([Obj(['kind', 'delete', 'path', A_2])])]);
  Check('V41 ops solo va con stage', Es(T, SR_CHANGESET_NO_VA_CON_COMANDO_FMT), Copy(T, 1, 300));
  Cs('rollback', ['id', ID]);
  // una sola sigue valiendo
  ID := Nuevo;
  T := Cs('stage', ['id', ID, 'kind', 'edit', 'path', A_2, 'old', 'dos', 'new', 'DOS']);
  Check('V41 control: stage suelto sigue igual', not Fallo(T) and Es(T, SN_CHANGESET_STAGED_FMT), Copy(T, 1, 300));
  Cs('rollback', ['id', ID]);
  // V12 - los hints de delphi_build
  Llama('delphi_create', ['kind', 'project-console', 'name', 'Pistas', 'dir', Raiz + '\pistas']);
  DPR := Raiz + '\pistas\Pistas.dpr';
  Proy := Raiz + '\pistas\Pistas.dproj';
  Limpio := DeAnsi(Crudo(DPR));
  var J := Compila('normal');
  var Ajenas := DeLaMaquina(J['hints']);
  Check('V12 sin hints, sin lista', J['success'].Si and (Length(J['hints'].Textos) = Ajenas) and (J.Trae('hints') = (Ajenas > 0)),
    Copy(J.Txt, 1, 300));
  ConRutinas(1);
  J := Compila('normal');
  H := J['hints'];
  var Suyas := LosQue(H.Textos, function(const X: string): Boolean
    begin
      Result := X.Contains('H2077') and X.Contains('Pistas.dpr(');
    end);
  Check('V12 normal: el hint en su lista, con su sitio', (Length(Suyas) = 1) and (Length(H.Lista) = 1 + Ajenas) and
    not J.Trae('hintsTotal'), Copy(J.Txt, 1, 400));
  Check('V12 ...ni entre los warnings ni repetido en la cola',
    not Alguno(J['warnings'].Textos, function(const W: string): Boolean
    begin
      Result := W.Contains('H2077');
end) and not J['outputTail'].Trae('H2077'), Copy(J.Txt, 1, 400));
  J := Compila('quiet');
  Check('V12 quiet: nada, ni lista ni cola', J['success'].Si and not J.Trae('hints') and not J.Txt.Contains('H2077'),
    Copy(J.Txt, 1, 400));
  J := Compila('verbose');
  Check('V12 verbose: tambien en su lista', Alguno(J['hints'].Textos, function(const X: string): Boolean
    begin
      Result := X.Contains('H2077');
end), Copy(J.Txt, 1, 300));
  ConRutinas(60);
  J := Compila('normal');
  H := J['hints'];
  Check('V12 con muchos: su tope y la cuenta de todos', (Length(H.Lista) = 50) and (J['hintsTotal'].Num = 60 + Ajenas),
    Dice([Length(H.Lista), J['hintsTotal'].Txt]));
  Check('V12 ...y los que no caben tampoco van a la cola', not J['outputTail'].Trae('H2077'),
    Copy(IfThen(J['outputTail'].Algo, J['outputTail'].Txt, ''), 1, 300));
  // V132b - la tercera unidad del rename
  RN := Raiz + '\rn';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'Rn', 'dir', RN]);
  var Rdpr := RN + '\Rn.dpr';
  var Pide := 'procedure Pide;'#13#10'begin'#13#10'  Sumar;'#13#10'end;'#13#10;
  Unidad('UCalc', 'procedure Sumar;'#13#10, '', '', 'procedure Sumar;'#13#10'begin'#13#10'end;'#13#10);
  Unidad('UPatch', 'procedure MarcarNuevo;'#13#10#13#10'type'#13#10'  TC = class'#13#10'    procedure Otro;'#13#10'  ' +
      'end;'#13#10, '', '', 'procedure MarcarNuevo;'#13#10'begin'#13#10'end;'#13#10#13#10'procedure ' +
      'Oculto;'#13#10'begin'#13#10'end;'#13#10#13#10'procedure TC.Otro;'#13#10'begin'#13#10'end;'#13#10);
  Unidad('UCambia', '', 'UCalc, UPatch', '', Pide);
  Unidad('UCambiaImp', '', 'UCalc', 'UPatch', Pide);
  Unidad('USeQueda', '', 'UPatch, UCalc', '', Pide);
  Unidad('USeQuedaImp', '', 'UPatch', 'UCalc', Pide);
  Unidad('ULocal', '', 'UCalc, UPatch', '', 'procedure Sumar;'#13#10'begin'#13#10'end;'#13#10#13#10 + Pide);
  Unidad('UCalificada', '', 'UCalc, UPatch', '', 'procedure Pide;'#13#10'begin'#13#10'  UCalc.Sumar;'#13#10'end;'#13#10);
  Unidad('USinOtra', '', 'UPatch', '', 'procedure Pide;'#13#10'begin'#13#10'  UPatch.MarcarNuevo;'#13#10'end;'#13#10);
  DERdpr := TalCual(Rdpr);
  var Nombres_: TArray<string> := ['UCalc', 'UPatch', 'UCambia', 'UCambiaImp', 'USeQueda', 'USeQuedaImp', 'ULocal',
    'UCalificada', 'USinOtra'];
  Escribe(Rdpr, StringReplace(DERdpr, 'uses'#13#10,
    Format('uses'#13#10'  %s,'#13#10, [string.Join(', ', Cada(Nombres_, function(N: string): string
    begin
      Result := Format('%s in ''%s.pas''', [N, N]);
end))]), []));
  Upatch := RN + '\UPatch.pas';
  J := Renombra('MarcarNuevo');
  var Bl := string.Join(' ', J['blockers'].Textos);
  var Cambia := Ordena(Cada(J['retargeted'].Lista, function(const X: TJson): string
    begin
      Result := ExtractFileName(X['path'].Txt);
end));
  Check('V132b una global que tomaria los usos de otra unidad: RENAME-023, con los que cambian de destino',
    J['applicable'].No and Es(Bl, SR_RENAME_CAMBIA_DESTINO_FMT) and Iguales(Cambia, ['UCambia.pas', 'UCambiaImp.pas']),
    Copy(J.Txt, 1, 700));
  Check('V132b ...y dice a donde resuelven hoy', Todos(J['retargeted'].Lista, function(const X: TJson): Boolean
    begin
      Result := X['resolvedTo'].Trae('UCalc');
end) and J['retargeted'].Algo, Copy(J['retargeted'].Txt, 1, 400));
  J := Renombra('Otro');
  Check('V132b un metodo no entra en el ambito de nadie: sin RENAME-023',
    not Es(string.Join(' ', J['blockers'].Textos), SR_RENAME_CAMBIA_DESTINO_FMT) and J['applicable'].Si, Copy(J.Txt, 1, 500));
  J := Renombra('Oculto');
  // aplicable, como el metodo: sin respuesta, "sin RENAME-023" pasaba igual (revisor de baterias de la 1.27)
  Check('V132b una rutina solo de implementation tampoco',
    not Es(string.Join(' ', J['blockers'].Textos), SR_RENAME_CAMBIA_DESTINO_FMT) and J['applicable'].Si, Copy(J.Txt, 1, 500));
  J := Renombra('MarcarNuevo', 'NombreLibre');
  Check('V132b un nombre que nadie usa: aplicable', J['applicable'].Si and not J.Trae('retargeted'), Copy(J.Txt, 1, 500));
  // sin las dos que cambian, el rename es aplicable y compila: los demas siguen con su destino
  for var N in ['UCambia', 'UCambiaImp'] do
    Borra(RN + '\' + N + '.pas');
  DLeido := TalCual(Rdpr);
  Escribe(Rdpr, DLeido.Replace('UCambia in ''UCambia.pas'', UCambiaImp in ''UCambiaImp.pas'', ', ''));
  J := Renombra('MarcarNuevo');
  Check('V132b sin ellas: aplicable', J['applicable'].Si and not J.Trae('retargeted'), Copy(J.Txt, 1, 600));
  J := Renombra('MarcarNuevo', 'Sumar', 'apply');
  B := TJson.De(Llama('delphi_build', ['project', RN + '\Rn.dproj', 'platform', 'Win64', 'config', 'Debug'], 180));
  Check('V132b ...y lo que queda compila (el juez de que no era colision)', B['success'].Si, Copy(B.Txt, 1, 500));
  // V224 - las cabeceras en varias lineas
  LM := Raiz + '\lm';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'Lm', 'dir', LM]);
  Fuente('UDef.pas', '''
    unit UDef;

    interface

    procedure Larga(A: Integer;
      B: Integer;
      C: Integer);

    procedure Corta(A: Integer);

    type
      TK = class
        procedure Met(A: Integer;
          B: Integer);
      end;

    implementation

    procedure Larga(A: Integer;
      B: Integer;
      C: Integer);
    begin
    end;

    procedure Corta(A: Integer);
    begin
    end;

    procedure TK.Met(A: Integer;
      B: Integer);
    begin
    end;

    end.

    ''');
  Fuente('UOtra.pas', '''
    unit UOtra;

    interface

    procedure Larga(A: Integer;
      B: Integer);

    implementation

    procedure Larga(A: Integer;
      B: Integer);
    begin
    end;

    end.

    ''');
  Fuente('UUsa.pas', '''
    unit UUsa;

    interface

    procedure Pide;

    implementation

    uses
      UDef, UOtra;

    procedure Pide;
    var
      K: TK;
    begin
      UDef.Larga(1, 2, 3);
      Corta(1);
      K := TK.Create;
      K.Met(1, 2);
      UOtra.Larga(1, 2);
    end;

    end.

    ''');
  var Ldpr := LM + '\Lm.dpr';
  DLeido := TalCual(Ldpr);
  Escribe(Ldpr, StringReplace(DLeido, 'uses'#13#10,
    'uses'#13#10'  UDef in ''UDef.pas'', UOtra in ''UOtra.pas'', UUsa in ''UUsa.pas'','#13#10, []));
  var Udef := LM + '\UDef.pas';
  Uusa := LM + '\UUsa.pas';
  var LineasDef := DeAnsi(Crudo(Udef)).Split([#13#10]);
  var ImplLarga := EmpiezaEn(LineasDef, 'procedure Larga', 11);
  var ImplMet := EmpiezaEn(LineasDef, 'procedure TK.Met');
  J := Definicion(Uusa, 'UDef.Larga', 'Larga');
  Check('V224 definition de una llamada: la cabecera, no una linea de dentro', (J['line0'].Num = ImplLarga) and
    (J['character0'].Num = 10), J.Txt);
  J := Definicion(Uusa, 'K.Met', 'Met');
  Check('V224 ...tambien de un metodo', (J['line0'].Num = ImplMet) and (J['character0'].Num = 13), J.Txt);
  J := Definicion(Uusa, 'Corta(1)', 'Corta');
  Check('V224 control: una cabecera de una linea, igual que siempre', LineasDef[J['line0'].Num(0)].Contains('Corta'), J.Txt);
  var I: Integer;
  var Col: Integer;
  Donde(I, Col, Udef, 'procedure Larga', 'Larga');
  J := TJson.De(Llama('delphi_references', ['path', Udef, 'line', I, 'character', Col], 240));
  var Textos := J['confirmed'].Txt;
  // el homonimo rechazado, por su clave de verdad: 'rejectedCount' no lo emite el servidor (Lsp.References escribe
  // rejectedHomonyms) y get(..., 1) lo daba siempre por bueno (revisor de baterias de la 1.27)
  Check('V224 references confirma la llamada, y no la de otra unidad', Textos.Contains('UDef.Larga') and
    not Textos.Contains('UOtra.Larga') and (J['rejectedHomonyms'].Num(0) >= 1), Copy(J.Txt, 1, 500));
  Donde(I, Col, Uusa, 'UDef.Larga', 'Larga');
  J := TJson.De(Llama('delphi_rename_symbol', ['path', Uusa, 'line', I, 'character', Col, 'newname', 'LargaNueva'], 240));
  var Rej := J['lookalikes'].Txt;
  Check('V224 rename desde la llamada: la de la otra unidad es homonima, la propia no', not Rej.Contains('UDef.Larga') and
    Rej.Contains('UOtra.Larga') and (J['occurrences'].Num = 3), Copy(J.Txt, 1, 600));
  Donde(I, Col, Udef, 'procedure TK.Met', 'Met');
  J := TJson.De(Llama('delphi_rename_symbol', ['path', Udef, 'line', I, 'character', Col, 'newname', 'MetNuevo'], 240));
  Check('V224 rename de un metodo con la cabecera en dos lineas: aplicable', J['applicable'].Si, Copy(J.Txt, 1, 600));
  J := TJson.De(Llama('delphi_rename_symbol', ['path', Udef, 'line', I, 'character', Col, 'newname', 'MetNuevo', 'mode',
    'apply'], 240));
  B := TJson.De(Llama('delphi_build', ['project', LM + '\Lm.dproj', 'platform', 'Win64', 'config', 'Debug'], 180));
  Check('V224 ...y aplicado compila', B['success'].Si, Copy(B.Txt, 1, 500));
  // V190b - lo que hay en el destino de delphi_definition
  J := Definicion(Uusa, 'Corta(1)', 'Corta');
  Check('V190b definition: name y text del destino', (J['name'].Txt = 'Corta') and
    (J['text'].Txt = 'procedure Corta(A: Integer);'), J.Txt);
  J := Definicion(Uusa, 'UDef.Larga', 'Larga');
  Check('V190b ...en una cabecera de varias lineas, su primera', (J['name'].Txt = 'Larga') and
    (J['text'].Txt = 'procedure Larga(A: Integer;'), J.Txt);
  DLeido := TalCual(Udef);
  Escribe(Udef, StringReplace(DLeido, 'type'#13#10, 'const'#13#10'  RUTA_C = ''D:\x\y.txt'';'#13#10#13#10'type'#13#10, []),
    Ansi);
  DLeido := TalCual(Uusa);
  Escribe(Uusa, StringReplace(DLeido, '  Corta(1);', '  Corta(Length(RUTA_C));', []), Ansi);
  Donde(I, Col, Uusa, 'Length(RUTA_C)', 'RUTA_C');
  J := TJson.De(Llama('delphi_definition', ['path', Uusa, 'line', I, 'character', Col], 120));
  Check('V190b text es el fuente tal cual: una ruta dentro no se enmascara', J['text'].Trae('RUTA_C = ''D:\x\y.txt'''), J.Txt);
  Donde(I, Col, Uusa, 'TK.Create', 'Create');
  J := TJson.De(Llama('delphi_definition', ['path', Uusa, 'line', I, 'character', Col], 120));
  Check('V190b en la biblioteca, tambien (lo que el motor puede ensenar)', J['text'].Trae('Create') and
    (J['name'].Txt = 'Create'), Copy(J.Txt, 1, 300));
  // V40 - una local de nombre comun
  var LC := Raiz + '\lc';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'Lc', 'dir', LC]);
  Escribe(LC + '\UOtro.pas', 'unit UOtro;'#13#10#13#10'interface'#13#10#13#10'procedure ' +
      'Fuera;'#13#10#13#10'implementation'#13#10#13#10'procedure Fuera;'#13#10'var'#13#10'  I: ' +
      'Integer;'#13#10'begin'#13#10'  I := 1;'#13#10 + DupeString('  I := I + 1;'#13#10, 450) + 'end;'#13#10#13#10'end.'#13#10,
    Ansi);
  Uloc := LC + '\ULoc.pas';
  var TextoLOC := 'unit ULoc;'#13#10#13#10'interface'#13#10#13#10'procedure Uno;'#13#10'procedure Dos(I: ' +
      'Integer);'#13#10#13#10'implementation'#13#10#13#10'var'#13#10'  Otro: Integer;'#13#10#13#10'procedure ' +
      'Uno;'#13#10'var'#13#10'  I, J: Integer;'#13#10#13#10'  procedure Dentro;'#13#10'  begin'#13#10'    I := 2; // ' +
      'I'#13#10'  end;'#13#10#13#10'begin'#13#10'  I := 1;'#13#10'  J := I + Length(''I'');'#13#10'  ' +
      'Dentro;'#13#10'end;'#13#10#13#10'procedure Dos(I: Integer);'#13#10'var'#13#10'  J: Integer;'#13#10'begin'#13#10' ' +
      ' J := I;'#13#10'  Otro := J;'#13#10'end;'#13#10#13#10'procedure Tres;'#13#10'var'#13#10'  I: ' +
      'Integer;'#13#10'begin'#13#10'  I := 1;'#13#10'  Otro := I;'#13#10'end;'#13#10#13#10'end.'#13#10;
  Escribe(Uloc, TextoLOC, Ansi);
  DLeido := TalCual(LC + '\Lc.dpr');
  Escribe(LC + '\Lc.dpr', StringReplace(DLeido, 'uses'#13#10,
    'uses'#13#10'  UOtro in ''UOtro.pas'', ULoc in ''ULoc.pas'','#13#10, []));
  J := RenombraLocal('I, J: Integer', 'I', 'Cuenta');
  Check('V40 una local: aplicable, solo en su rutina, con las de la anidada (su declaracion y tres usos)',
    J['applicable'].Si and (J['occurrences'].Num = 4) and (J['filesTouched'].Num = 1), Copy(J.Txt, 1, 700));
  Check('V40 ...y dice su alcance, sin homonimos de otras rutinas ni de otras unidades',
    (J['localTo']['routine'].Txt = 'Uno') and not J.Trae('lookalikes') and (J['filesScanned'].Num = 1), Copy(J.Txt, 1, 500));
  Check('V40 una cadena con su nombre no es para mirarla (RENAME-051): a una local no se llega por ahi; va con las menciones',
    not Es(J['warnings'].Txt, SN_RENAME_STRINGS_FMT) and Es(J['warnings'].Txt, SN_RENAME_MENTIONS_FMT) and
    (J['mentionsCount'].Num(0) >= 1), Copy(J.Txt, 1, 500));
  J := RenombraLocal('I, J: Integer', 'I', 'Otro');
  Check('V40 un nombre libre en su rutina pero usado fuera: aplicable', J['applicable'].Si, Copy(J.Txt, 1, 500));
  J := RenombraLocal('I, J: Integer', 'I', 'J');
  Check('V40 un nombre que ya esta en su rutina: choca', J['applicable'].No and
    Alguno(J['blockers'].Textos, function(const B: string): Boolean
    begin
      Result := Es(B, SR_RENAME_COLLISION_FMT);
end), Copy(J.Txt, 1, 500));
  // desde un USO en el cuerpo: en la cabecera el motor no resuelve un parametro (LSP-003)
  var Ls := DeAnsi(Crudo(Uloc)).Split([#13#10]);
  I := EmpiezaEn(Ls, '  J := I;', EmpiezaEn(Ls, 'procedure Dos', 11) + 1);
  T := Llama('delphi_references', ['path', Uloc, 'line', I, 'character', Ls[I].IndexOf('I')], 240);
  Check('V40 un parametro no es una local: su cabecera vive en dos sitios', (TJson.De(T)['identifier'].Txt = 'I') and
    not T.Contains('localTo'), Copy(T, 1, 500));
  J := RenombraLocal('I, J: Integer', 'I', 'Cuenta', 'apply');
  ElFinal := DeAnsi(Crudo(Uloc));
  Check('V40 apply: la de Uno y la anidada; Dos y Tres como estaban', ElFinal.Contains('Cuenta, J: Integer') and
    ElFinal.Contains('Cuenta := 2; // I') and ElFinal.Contains('Cuenta := 1;') and
    ElFinal.Contains('J := Cuenta + Length(''I'');') and ElFinal.Contains('procedure Dos(I: Integer);') and
    (Veces('  I: Integer;', ElFinal) = 1) and ElFinal.Contains('Otro := I;'), Copy(ElFinal, 1, 700));
  B := TJson.De(Llama('delphi_build', ['project', LC + '\Lc.dproj', 'platform', 'Win64', 'config', 'Debug'], 180));
  Check('V40 ...y compila', B['success'].Si, Copy(B.Txt, 1, 500));
  Cierra(Srv);
  // V42 - delphi_desktop con el PAServer caido
  var SRV_ := Base + '\srv';
  var Exe2 := CopiaExe(SRV_, []);
  // con el nodo de escritorio: el PAServer esta caido, no arranca nada
  NodoJunto(SRV_, NODOS);
  Scratch := Base + '\scratch';
  CreaCarpeta(Scratch);
  // el de la casa (revisor de baterias de la 1.27)
  var Stub := PaclientFalso;
  var RemoterunSUB := CadenaDelFuente('Server/Lsp.RemoteRun.pas', 'REMOTERUN_SUB');
  var RemoterunVER := CadenaDelFuente('Server/Lsp.RemoteRun.pas', 'REMOTERUN_VER_PREFIJO');
  LOG := Base + '\paclient.log';
  for var Perfil in ['caido', 'otro', 'vivo'] do
  begin
    Ad := AppdataPerfil(Base, Perfil, '127.0.0.1');
    Host := '127.0.0.1';
  end;
  EscribeDos(SRV_ + '\settings.ini', Format('[Workspace.Bateria]'#10'Token=%s'#10'Roots=%s'#10'AllowRemoteRun=1'#10'RemoteRunProjects=all'#10'RemoteHosts=%s'#10'DesktopAllowedHosts=%s'#10, [TOKEN, Raiz, Host, Host]));
  Port := PuertoLibre;
  var Proc := ArrancaHttp(Port, ['DELPHI_MCP_ROOTS=' + Raiz, 'DELPHI_MCP_BIND_IP=127.0.0.1', 'APPDATA=' + Ad,
    'DELPHI_MCP_PACLIENT=' + Stub, 'MCP_STUB_SCRATCH=' + Scratch, 'MCP_STUB_LOG=' + LOG], Exe2);
  var Uno: TCliente := Cliente_('v42-uno');
  var Dos: TCliente := Cliente_('v42-dos');
  Caido('caido', '0');
  var R := Status(Uno, 'caido');
  J := TJson.De(R);
  Check('V42 status con el PAServer caido: reachable=false con el motivo, sin error', J['reachable'].No and
    J['hint'].Trae('E0003') and not J.Trae('error'), Copy(R, 1, 300));
  var Pet := Peticiones('caido');
  Check('V42 sin conexion no se intenta subir el nodo: UNA espera de paclient, no dos', (Length(Pet) = 1) and
    Pet[0].StartsWith('--get='), Junta(Pet));
  // sus nombres, del fuente (mc.cadena_del_fuente): a mano no caian si cambiaban
  Check('V42 la carpeta de esa comprobacion no se queda en la casa',
    Ficheros(SRV_ + '\' + TEMPORALES + '\' + RemoterunSUB, RemoterunVER + '*') = nil,
    Junta(Ficheros(SRV_ + '\' + TEMPORALES + '\' + RemoterunSUB, '*')));
  R := Uno.Call('delphi_desktop', ['command', 'tap', 'profile', 'caido', 'x', '1', 'y', '1'], 120);
  Check('V42 un gesto contra ese destino: su negativa, con lo que dijo paclient', Es(R, SR_FETCHTARGET_FAIL_FMT) and
    R.Contains('E0003'), Copy(R, 1, 300));
  // un perfil caido no retiene a otro. Por SUCESOS y no por segundos: el paclient del primero no se rinde hasta que se le
  // suelta, y se pregunta por el otro con ese paclient ya en marcha. Con 6 s fijos salio roja en la puerta de la 1.38.0, un
  // rato en que cada programa tardaba unos 8 s en arrancar y el servidor habia contestado bien
  Caido('caido', 'suelta');
  Caido('otro', '0');
  var FueraLeido: TArray<string> := nil;
  var Hilo := EnHilo(procedure
begin
  FueraLeido := FueraLeido + [Status(Uno, 'caido')];
end);
  var DeAntes := Length(Peticiones('caido'));
  Hilo.Start;
  var Fin := Segundos + 60;
  while (Length(Peticiones('caido')) = DeAntes) and (Segundos < Fin) do
    Sleep(100);
  Check('V42 el paclient del primero esta en marcha', Length(Peticiones('caido')) = DeAntes + 1, Junta(Peticiones('caido')));
  var T0 := Segundos;
  R := Status(Dos, 'otro');
  var Tardo := Segundos - T0;
  // si uno retuviera al otro, este habria esperado a los 45 s del primero
  var Sigue := Hilo.Vivo;
  EscribeDos(Scratch + '\_suelta_caido', 'x');
  Hilo.Espera;
  Check('V42 un perfil caido no retiene a otro: contesta mientras el primero sigue esperando a paclient', Sigue and
    TJson.De(R)['reachable'].No, Dice([Sigue, Tardo, Copy(R, 1, 200)]));
  // el control: un sello que no esta NO es falta de conexion, y el nodo se sube
  EscribeDos(Scratch + '\_sin_trabajos', 'x');
  Status(Uno, 'vivo');
  Pet := Peticiones('vivo');
  var Subidas := LosQue(Pet, function(const X: string): Boolean
    begin
      Result := X.StartsWith('--put=') and X.Contains('McpDesktopNode') and not X.Contains('.job');
end);
  Check('V42 control: sin sello y con conexion, el nodo y su sello se suben', (Length(Subidas) >= 2) and
    Pet[0].StartsWith('--get='), Junta(Pet));
  var Primera := 0;
  for var Vez := 1 to 2 do
  begin
    var Cuantas := 0;
    for var X in Peticiones('vivo') do
      Inc(Cuantas, Ord(X.StartsWith('--get=') and X.Contains('node.ver')));
    if Vez = 1 then
    begin
      Primera := Cuantas;
      Status(Uno, 'vivo');
    end
    else
      Check('V42 control: la comprobacion del nodo sigue siendo una por perfil y proceso', (Cuantas = Primera) and (Primera = 1),
        Junta(Peticiones('vivo')));
  end;
end;

initialization
  Apunta('capacidades_125', 'capacidades 1.25 battery', TCapacidades125);

end.
