unit Bat.Paredes1131;

{ Las paredes de Hermes (1.13.1).

  Los informes nocturnos de Hermes en la VM 13.2 (5-oct-2026) eran, casi todos,
  el mismo golpe: una respuesta que no decia de quien era el arreglo ni que
  podia hacer el agente. Esta bateria mide cada uno.

    W1  una raiz en una letra que NO esta conectada en el servidor: la tool que
        la toque recibe WS-022 DENIED de la puerta de cada llamada - nombra la
        raiz con su unidad virtual, dice que la letra no esta conectada y en que
        raices seguir; la letra real no sale. Antes: WS-008 "Directory not found"
        en cada tool, como si fuera un error de nombre
    W2  ...lo mismo dentro de una referencia (ReadOnlyRoots); y (guarda) escribir
        en ella es DENIED - la regla de solo lectura va antes y lo decide ella;
        sigue verde sin la puerta nueva -, nunca un "no encontrado"
    W3  delphi_workspace lista las que no alcanza (unavailableRoots) con su
        motivo: la letra que no esta conectada y la raiz LOCAL cuya carpeta no
        existe; la que esta no sale
    W4  delphi_projects SIN root salta las raices que no estan, lo dice
        (PROJ-005) y lista los proyectos de las demas. Antes: PROJ-003 de la
        primera que faltaba y ningun proyecto
    W5  (guarda) con root que no existe sigue siendo PROJ-003, y una raiz LOCAL
        cuya carpeta no existe no la niega la puerta (una tool que crea podria
        crearla): delphi_list contesta WS-008 como siempre
    W6  git que no se fia del dueno de la carpeta ("dubious ownership": un NAS,
        un recurso de red): GIT-036 lleva la pista GIT-057, que dice que el
        arreglo es del operador. Tambien cuando falla la JAULA del repo, antes
        de la orden: el status despues de un init que vio Hermes. Se reproduce
        con GIT_TEST_ASSUME_DIFFERENT_OWNER=1 y la config de git de la maquina
        aislada (medido el 5-oct-2026 con git 2.53: la respuesta del NAS)
    W7  (guarda) sin esa variable, el mismo status va bien y sin la pista
    W8  delphi_fetch de un fichero de 1,5 MB contesta SOLO el enlace (FETCH-003,
        sin chunkBase64); con maxbytes=1048576, el trozo. Antes, todo en base64
        hasta 4 MB: un zip de 1,37 MB eran 3,6 millones de caracteres
    W9  los textos que no decian la verdad: la nota de las menciones (LSP-015)
        y la descripcion de delphi_references dicen que una cadena que ES el nombre
        hay que mirarla (RENAME-051; hasta la 1.41 bloqueaba el rename); WS-020, delphi_fetch y su maxbytes dicen 1 MB; region
        y window dicen que no se combinan
    W10 (10-oct-2026, David) las notas de ARRANQUE dicen cada raiz y referencia
        que no se alcanza, con su motivo (la letra ausente, la carpeta local que no
        existe); la que esta no. Antes callaban: una raiz de produccion no existia
        y el arranque no lo dijo

  De tests\python\test_paredes_1131.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  TOKEN = 'pared-1131';

type
  TParedes1131 = class(TPrueba)
  strict private
    Notas: TArray<string>;
    Tools: TJson;
    procedure Lanza(out ASale1: TServidorHttp; out ASale3: TCliente; const Extra: TArray<string>; const Nombre: string);
    function Llama_(const Cli: TCliente; const Tool: string; const Args: array of const): string;
    function Fuga(const ElTexto: string; const Letra: string): Boolean;
    function NoConectada(const Letra: string): string;
    function Dicha(const Raiz: string; const Motivo: string): Boolean;
    function LetraMotivo(const Letra: string): TArray<string>;
    function Desc(const N: string): TJson;
    function Prop(const N: string; const P: string): TJson;
  public
    procedure Mide; override;
  end;

{ Un servidor con este settings.ini, su salida a un FICHERO (por una tuberia que nadie lee se quedaba escribiendo su log) y una sesion. }
procedure TParedes1131.Lanza(out ASale1: TServidorHttp; out ASale3: TCliente; const Extra: TArray<string>; const Nombre: string);
begin
  var Puerto := PuertoLibre;
  ASale1 := ArrancaHttp(Puerto, ['DELPHI_MCP_BIND_IP=127.0.0.1'] + Extra, '', False, Base + '\' + Nombre + '.txt');
  ASale3 := Cliente(Puerto, TOKEN, 120, Nombre);
end;

function TParedes1131.Llama_(const Cli: TCliente; const Tool: string; const Args: array of const): string;
begin
  Result := Cli.Call(Tool, Args, 120);
end;

{ La letra REAL en el texto, con barra detras o sin ella ('x:' dentro de 'srvx:' no cuenta). Con la barra solamente, la primera pasada no vio la letra suelta del motivo, 'drive Z: is not connected'. Por EL lector de la casa (revisor de baterias, 18-oct-2026: era uno de siete). }
function TParedes1131.Fuga(const ElTexto: string; const Letra: string): Boolean;
begin
  Result := (FugaDeLetra(ElTexto, [Letra], False) <> nil);
end;

{ Como dice el motivo que una letra no esta conectada (su unidad virtual). }
function TParedes1131.NoConectada(const Letra: string): string;
begin
  Result := Format(SF_WS_LETRA_NO_CONECTADA_FMT, ['srv' + Letra.ToLower]);
end;

function TParedes1131.Dicha(const Raiz: string; const Motivo: string): Boolean;
begin
  Result := Alguno(Notas, function(const L: string): Boolean
begin
  Result := (L.Contains(Raiz) or L.Contains(Virtual(Raiz))) and L.Contains(Motivo);
end);
end;

function TParedes1131.LetraMotivo(const Letra: string): TArray<string>;
begin
  // el motivo con la letra real o con su unidad virtual, segun enmascare el log
  var F := SF_WS_LETRA_NO_CONECTADA_FMT;
  Result := [Format(F, [Letra]), Format(F, ['srv' + Letra.ToLower])];
end;

function TParedes1131.Desc(const N: string): TJson;
begin
  Result := Tools[N]['description'];
end;

function TParedes1131.Prop(const N: string; const P: string): TJson;
begin
  var Props := Tools[N]['inputSchema']['properties'];
  Result := Props[P]['description'];
end;

procedure TParedes1131.Mide;
var
  Arranque: string;
begin
  var Exedir := Base + '\srv';
  var Proy := Jaula + '\Proy';
  var Repo_ := Jaula + '\repo';
  var Nuevo := Jaula + '\nuevo';
  // raiz LOCAL cuya carpeta no existe
  var LocalNO := Base + '\no-existe';
  for var D in [Exedir, Proy, Repo_, Nuevo] do
    CreaCarpeta(D);
  var Libres := LetrasLibres(2);
  if Length(Libres) < 2 then
  begin
    raise EBateria.Create(Format('esta maquina no tiene dos letras libres: %s', [Junta(Libres)]));
  end;
  var Falta := Libres[0];
  var REF := Libres[1];
  var RaizFalta := Format('%s:\nada', [Falta]);
  var RaizREF := Format('%s:\referencia', [REF]);
  EscribeDos(Proy + '\Pared.dproj', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"/>'#10);
  var Medio := Jaula + '\medio.bin';
  EscribeCrudo(Medio, Azar(1536 * 1024));
  Haz(['git', 'init', '-q', Repo_]);
  EscribeDos(Exedir + '\settings.ini', string.Join(#10,
    ['[Workspace.Pared]', Format('Token=%s', [TOKEN]), Format('Roots=%s;%s;%s', [Jaula, RaizFalta, LocalNO]),
    Format('ReadOnlyRoots=%s', [RaizREF]), DestinosDeclaradosIni]));
  // git sin la config global ni la del sistema de esta maquina: una safe.directory de quien corre la bateria no cambia lo que
  // se mide
  var Gitcfg := Base + '\gitconfig-vacio';
  EscribeCrudo(Gitcfg, '');
  var GITAislado: TArray<string> := ['GIT_CONFIG_GLOBAL=' + Gitcfg, 'GIT_CONFIG_NOSYSTEM=1'];
  var Vfalta := Virtual(RaizFalta);
  var Vref := Virtual(RaizREF);
  var Vjail := Virtual(Jaula);
  var VlocalNO := Virtual(LocalNO);
  var Proc: TServidorHttp;
  var C: TCliente;
  Lanza(Proc, C, GITAislado, 'paredes-normal');
  // W1
  var T := Llama_(C, 'delphi_list', ['root', Vfalta, 'dirs', True]);
  Check('W1 una raiz en una letra no conectada: WS-022 DENIED de la puerta, no WS-008',
    Abre(T, SR_WS_RAIZ_NO_DISPONIBLE_FMT) and (Resultado(T) = 'DENIED'), Copy(T, 1, 300));
  Check('W1 ...nombra la raiz, dice que la letra no esta conectada y en que raiz seguir', T.Contains(Vfalta) and
    T.Contains(NoConectada(Falta)) and T.Contains(Vjail), Copy(T, 1, 400));
  Check('W1 ...y la letra real no sale', not Fuga(T, Falta), Copy(T, 1, 300));
  T := Llama_(C, 'delphi_search', ['root', Vfalta + '\sub', 'query', 'program']);
  Check('W1 ...una ruta DENTRO de esa raiz, en otra tool: la misma negativa', Abre(T, SR_WS_RAIZ_NO_DISPONIBLE_FMT),
    Copy(T, 1, 300));
  T := Llama_(C, 'delphi_textedit', ['path', Vfalta + '\x.txt', 'create', True, 'content', 'x'#10]);
  Check('W1 ...y una que escribe tambien: en una letra que no existe no hay nada que crear',
    Abre(T, SR_WS_RAIZ_NO_DISPONIBLE_FMT), Copy(T, 1, 300));
  // W2
  T := Llama_(C, 'delphi_list', ['root', Vref, 'dirs', True]);
  Check('W2 una referencia en una letra no conectada: WS-022 al leerla', Abre(T, SR_WS_RAIZ_NO_DISPONIBLE_FMT) and
    T.Contains(Vref) and not Fuga(T, REF), Copy(T, 1, 300));
  T := Llama_(C, 'delphi_textedit', ['path', Vref + '\x.txt', 'create', True, 'content', 'x'#10]);
  Check('W2 (guarda) ...y escribir en ella es DENIED (la referencia no se escribe), nunca un "no encontrado"',
    (Resultado(T) = 'DENIED') and not Es(T, SR_WS_DIR_NOT_FOUND_FMT), Copy(T, 1, 300));
  // W3
  var R := TJson.De(C.Entera('tools/call', Obj(['name', 'delphi_workspace', 'arguments', Obj([])]), 120));
  var Sc := R['result']['structuredContent'];
  var Nd := PorClave(Sc['unavailableRoots'].Lista, 'root', 'reason');
  Check('W3 delphi_workspace lista la raiz y la referencia de las letras no conectadas, con su motivo',
    (Nd[Vfalta].Txt = NoConectada(Falta)) and (Nd[Vref].Txt = NoConectada(REF)), Copy(Sc.Txt, 1, 700));
  Check('W3 ...y la raiz LOCAL cuya carpeta no existe', Nd[VlocalNO].Txt = SF_WS_CARPETA_RAIZ_NO_EXISTE, Copy(Nd.Txt, 1, 400));
  Check('W3 ...la que esta no sale, y la nota lo explica (WS-023)', not Nd.Trae(Vjail) and (Length(Nd.Textos) = 3) and
    Es(Sc['unavailableRootsNote'].Txt, SN_WS_RAICES_NO_DISPONIBLES), Copy(Sc.Txt, 1, 700));
  Check('W3 ...sin la letra real de ninguna', not Fuga(Sc.Txt, Falta) and not Fuga(Sc.Txt, REF), Copy(Nd.Txt, 1, 400));
  // W4
  T := Llama_(C, 'delphi_projects', []);
  var Js := TJson.De(T);
  var LosNombres := Cada(DeCadaGrupo(Js, 'projects'), function(const P: TJson): string
begin
  Result := ChangeFileExt(P['name'].Txt, '');
end);
  Check('W4 delphi_projects sin root lista los proyectos de la raiz que esta (antes: PROJ-003 y ninguno)',
    MatchStr('Pared', LosNombres) and not Fallo(T), Copy(T, 1, 400));
  var Nota := Js['skippedRootsNote'];
  Check('W4 ...y dice cuales salto (PROJ-005): las dos letras y la carpeta local',
    Es(Nota.Txt, SN_PROJECTS_RAICES_SALTADAS_FMT) and Nota.Trae(Vfalta) and Nota.Trae(Vref) and Nota.Trae(VlocalNO),
    Copy(Nota.Txt, 1, 400));
  // W5
  T := Llama_(C, 'delphi_projects', ['root', Jaula + '\no-hay']);
  Check('W5 (guarda) con root que no existe sigue siendo PROJ-003', Abre(T, SR_PROJECTS_NO_ROOT_FMT), Copy(T, 1, 300));
  T := Llama_(C, 'delphi_list', ['root', VlocalNO, 'dirs', True]);
  Check('W5 (guarda) una raiz LOCAL cuya carpeta no existe no la niega la puerta: WS-008 de la tool',
    Abre(T, SR_WS_DIR_NOT_FOUND_FMT), Copy(T, 1, 300));
  // W7
  T := Llama_(C, 'delphi_git', ['command', 'status', 'repo', Repo_]);
  Check('W7 (guarda) sin la variable, el status de ese repo va bien y sin la pista GIT-057', T.StartsWith('exit=0') and
    not Es(T, SN_GIT_PISTA_PROPIEDAD_DUDOSA), Copy(T, 1, 300));
  // W8
  T := Llama_(C, 'delphi_fetch', ['path', Medio]);
  Js := TJson.De(T);
  Check('W8 delphi_fetch de 1,5 MB: SOLO el enlace, sin chunkBase64, con FETCH-003', not Js.Trae('chunkBase64') and
    (Js['bytes'].Num = 0) and Js['inline'].No and Js['download'].Txt.StartsWith('/files?path=srv') and
    Es(Js['note'].Txt, SN_FETCH_BIG_FMT), Copy(T, 1, 300));
  Check('W8 ...y una respuesta corta', Length(T) < 4000, IntToStr(Length(T)));
  T := Llama_(C, 'delphi_fetch', ['path', Medio, 'maxbytes', 1048576]);
  Js := TJson.De(T);
  Check('W8 ...con maxbytes=1048576, el trozo en linea (los clientes sin shell)', Js.Trae('chunkBase64') and
    (Js['bytes'].Num = 1048576), Copy(T, 1, 200));
  // W9
  var M := TJson.De(C.Entera('tools/list'));
  Tools := PorClave(M['result']['tools'].Lista, 'name');
  Check('W9 la nota de las menciones (LSP-015) dice que una cadena que ES el nombre hay que mirarla (RENAME-051)',
    SN_REFS_MENTIONS_FMT.Contains(Etiqueta(SN_RENAME_STRINGS_FMT)) and not SN_REFS_MENTIONS_FMT.Contains('do not block'),
    Copy(SN_REFS_MENTIONS_FMT, 1, 300));
  Check('W9 ...y la descripcion de delphi_references (decia "listed but harmless")',
    Desc('delphi_references').Trae(Etiqueta(SN_RENAME_STRINGS_FMT)) and
    not Desc('delphi_references').Trae('listed but harmless'), Copy(Desc('delphi_references').Txt, 1, 400));
  var Fetch := Desc('delphi_fetch').Txt + ' | ' + Prop('delphi_fetch', 'maxbytes').Txt + ' | ' + SN_WS_DOWNLOAD_WITH_FETCH;
  // (la descripcion de la tool ya no lo repite: lo dice su maxbytes, que es donde se decide; 1.38)
  Check('W9 WS-020 y el maxbytes de delphi_fetch dicen el umbral de 1 MB, y ninguno los 4 MB de antes',
    Prop('delphi_fetch', 'maxbytes').Trae('above 1 MB') and SN_WS_DOWNLOAD_WITH_FETCH.Contains('1 MB') and
    not Fetch.Contains('4 MB'), Copy(Fetch, 1, 600));
  // del tools/list VIVO, no de las constantes del catalogo; y solo delphi_desktop tiene region y window (revision del
  // 6-oct-2026)
  Check('W9 region y window de delphi_desktop dicen que no se combinan',
    Prop('delphi_desktop', 'region').Trae('Not with window') and Prop('delphi_desktop', 'window').Trae('Not with region'),
    Cola(Prop('delphi_desktop', 'region').Txt, 200) + ' | ' + Cola(Prop('delphi_desktop', 'window').Txt, 120));
  Para(Proc);
  // W10 las raices y la referencia que no se alcanzan, dichas en las notas de ARRANQUE con su motivo (EL juez,
  // MotivoRaizNoDisponible); la que esta, no. Solo informa: la jaula sigue como esta declarada (W1-W5 lo miden con el mismo
  // servidor)
  Arranque := DeUtf8(Crudo(Base + '\paredes-normal.txt'));
  var Prefijo := TrozoDeFormato(SL_SYS_RAIZ_NO_DISPONIBLE_ARRANQUE_FMT, 0);
  Notas := LosQue(Lineas(Arranque), function(const L: string): Boolean
begin
  Result := L.Contains(Prefijo);
end);
  Check('W10 al arrancar, el log dice la raiz LOCAL cuya carpeta no existe, con su motivo',
    Dicha(LocalNO, SF_WS_CARPETA_RAIZ_NO_EXISTE), IfThen(Copy(string.Join(#10, Notas), 1, 600) <> '',
    Copy(string.Join(#10, Notas), 1, 600), Cola(Arranque, 800)));
  Check('W10 ...y la raiz y la referencia de las letras ausentes, con el suyo',
    Alguno(LetraMotivo(Falta), function(const M: string): Boolean
begin
  Result := Dicha(RaizFalta, M);
end) and Alguno(LetraMotivo(REF), function(const M: string): Boolean
begin
  Result := Dicha(RaizREF, M);
end), IfThen(Copy(string.Join(#10, Notas), 1, 600) <> '', Copy(string.Join(#10, Notas), 1, 600), Cola(Arranque, 800)));
  Check('W10 ...y la que esta no sale: tres notas, una por raiz que no se alcanza', (Length(Notas) = 3) and
    not Alguno(Notas, function(const L: string): Boolean
begin
  Result := L.Contains(Jaula);
end), Copy(string.Join(#10, Notas), 1, 600));
  // W6
  Lanza(Proc, C, GITAislado + ['GIT_TEST_ASSUME_DIFFERENT_OWNER=1'], 'paredes-dueno');
  T := Llama_(C, 'delphi_git', ['command', 'status', 'repo', Repo_]);
  Check('W6 un repo de otra cuenta: GIT-036 con la respuesta de git y la pista GIT-057 (en la JAULA del repo)',
    Abre(T, SR_GIT_EXIT_FMT) and T.Contains('dubious ownership') and Es(T, SN_GIT_PISTA_PROPIEDAD_DUDOSA), Copy(T, 1, 500));
  var T1 := Llama_(C, 'delphi_git', ['command', 'init', 'repo', Nuevo]);
  var T2 := Llama_(C, 'delphi_git', ['command', 'status', 'repo', Nuevo]);
  Check('W6 ...el camino de Hermes: init va bien y el status de despues lleva la pista', T1.StartsWith('exit=0') and
    Es(T2, SN_GIT_PISTA_PROPIEDAD_DUDOSA), Format('%s | %s', [Copy(T1, 1, 200), Copy(T2, 1, 300)]));
  Para(Proc);
  // no se quedaba en la maquina (revisor de baterias de la 1.27)
end;

initialization
  Apunta('paredes_1131', 'paredes 1.13.1 battery', TParedes1131);

end.
