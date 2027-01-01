unit Bat.Paisaje.Sueltas;

{ Lo del paisaje que no es "este formato vive en esta casa": lo que toda rutina que hace una cosa tiene que hacer tambien, las
  listas que tienen que decir lo mismo en dos sitios, y la deuda declarada. Cada una con su MUTANTE: el fuente estropeado que
  tiene que cazar. }

interface

uses
  Bat.Paisaje.Buscador;

procedure MideLasSueltas(const AFuentes: TArray<TFuente>);

implementation

uses
  System.SysUtils, System.IOUtils, System.StrUtils, System.RegularExpressions, System.Generics.Collections, System.Hash, Lsp.Texts, Bat.Arnes, Bat.Paisaje.Reglas;

const
  ES_CABECERA = '^(?:class\s+)?(?:function|procedure|constructor|destructor)\s+([\w.]+)';

type
  { Lo que mira unos fuentes y devuelve lo que esta mal en ellos. }
  TMirada = reference to function(const AFuentes: TArray<TFuente>): TArray<string>;

{ Lo que esa mirada dice de UN fuente plantado. }
function EnPlantado(const AFichero, ATexto: string; AMira: TMirada): TArray<string>;
begin
  var F := TFuente.Create(AFichero, ATexto);
  try
    Result := AMira([F]);
  finally
    F.Free;
  end;
end;

function DeNombre(const AFuentes: TArray<TFuente>; const ANombre: string): TFuente;
begin
  for var F in AFuentes do
    if F.Nombre = ANombre then
      Exit(F);
  raise EBateria.Create('no esta entre las fuentes: ' + ANombre);
end;

{ Lo que casa el primer parentesis de ese formato, sin repetir y en orden. }
function Todos(const ATexto, AFormato: string): TArray<string>;
begin
  Result := nil;
  for var M in TRegEx.Matches(ATexto, AFormato) do
    Pon(Result, M.Groups[1].Value);
  Result := Menos(Result, nil);
end;

{ La rutina que contiene la linea N de un fuente: de que linea a que linea (la siguiente cabecera, sin incluirla). }
procedure Rutina(const F: TFuente; N: Integer; out AIni, AFin: Integer);
begin
  AIni := N;
  while (AIni > 0) and not (F.EsCabecera[AIni] and not F.Linea(AIni).StartsWith(' ')) do
    Dec(AIni);
  AFin := N + 1;
  while (AFin <= High(F.EsCabecera)) and not (F.EsCabecera[AFin] and not F.Linea(AFin).StartsWith(' ')) do
    Inc(AFin);
end;

function Lineas(const F: TFuente; AIni, AFin: Integer): string;
begin
  Result := Copy(F.Codigo, F.Inicio[AIni] + 1, F.Inicio[AFin] - F.Inicio[AIni] - 1);
end;

{ ---- una lista del operador (settings.ini o el entorno) la trocea EL lector, EntradasDeLista: eran cinco troceados y tres no
  recortaban ("a, b" dejaba " b", que no casaba nunca). Solo en Lsp.Settings: fuera, un Split de ';' es de otros formatos }
procedure ListasDelOperador(const AFuentes: TArray<TFuente>);
var
  R: TRegla;
  Vacias: TArray<string>;
begin
  R.Nombre := 'una lista del operador troceada a mano';
  R.Formato := '\.Split\(\s*\[\s*''[,;]''';
  var Malas := FueraDeCasa(R, Aciertos(R, [DeNombre(AFuentes, 'Lsp.Settings.pas')]), Vacias);
  Check(Format('la regla "%s": ninguno en Lsp.Settings', [R.Nombre]), Malas = nil, Junta(Malas));
  Malas := EnPlantado('Lsp.Settings.pas', 'unit Lsp.Settings;'#10'implementation'#10'procedure LeeAMano;'#10'begin'#10 +
    '  // X := A.Split(['';'']);'#10'  X := A.Split(['';''], TStringSplitOptions.ExcludeEmpty);'#10'end;'#10'end.'#10,
    function(const A: TArray<TFuente>): TArray<string>
    var
      V: TArray<string>;
    begin
      Result := FueraDeCasa(R, Aciertos(R, A), V);
    end);
  Check(Format('mutante "%s": la copia plantada se caza (y el comentario no)', [R.Nombre]),
    (Length(Malas) = 1) and Malas[0].Contains(':6 '), Junta(Malas));
end;

{ ---- "solo puede encoger": una casa declarada en la que el formato ya no aparece es una puerta abierta para la proxima copia }
procedure CasaSinUso(const AFuentes: TArray<TFuente>);
var
  R: TRegla;
  Vacias: TArray<string>;
begin
  R.Formato := '''zz''';
  for var S in ['ConUso', 'SinUso', 'TCon.Uso'] do
  begin
    var K: TCasa;
    K.Fichero := 'Plantado.pas';
    K.Rutina := S;
    R.Casas := R.Casas + [K];
  end;
  var K: TCasa;
  K.Fichero := 'Otro.pas';
  K.Rutina := '*';
  R.Casas := R.Casas + [K];
  var F := TFuente.Create('Plantado.pas', 'unit Plantado;'#10'implementation'#10'procedure ConUso;'#10'begin'#10'  X := ''zz'';'#10 +
    'end;'#10'procedure SinUso;'#10'begin'#10'  X := ''yy'';'#10'end;'#10'procedure TCon.Uso;'#10'begin'#10'  X := ''zz'';'#10'end;'#10'end.'#10);
  var O := TFuente.Create('Otro.pas', 'unit Otro;'#10'end.'#10);
  try
    FueraDeCasa(R, Aciertos(R, [F, O]), Vacias);
    Check('mutante de la casa sin uso: se cazan la rutina y el fichero sin el formato, y solo esos',
      Mismos(Vacias, ['Plantado.pas/SinUso', 'Otro.pas/*']), Junta(Vacias));
  finally
    F.Free;
    O.Free;
  end;
end;

{ ---- dos sobrecargas de igual aridad que solo difieren en TArray<T> frente a T: DelphiLSP, fuera de un proyecto, no resuelve
  TArray<string> y revienta con la unidad entera (-32603; medido el 8-oct-2026: lo hizo WalkFiles de la 1.13.1 a la 1.17.0).
  Los agentes leen copias sueltas: en nuestras unidades no entra ninguna pareja asi }
function TiposDe(const AParametros: string): TArray<string>;
begin
  Result := nil;
  for var Grupo in AParametros.Split([';']) do
  begin
    var P := Grupo.IndexOf(':');
    if P < 0 then
      Continue;
    var Tipo := TRegEx.Replace(Grupo.Substring(P + 1).Split(['='])[0], '\s+', '').ToLower;
    for var N in TRegEx.Replace(Grupo.Substring(0, P), '(?i)^\s*(?:const|var|out|constref)\s+', '').Split([',']) do
      if N.Trim <> '' then
        Result := Result + [Tipo];
  end;
end;

function ParejasTArray(const AFuentes: TArray<TFuente>): TArray<string>;
const
  RUTINA_RE = '(?is)\b(?:function|procedure)\s+([\w.]+)\s*\(([^()]*)\)\s*(?::\s*[^;]+)?;((?:\s*(?:overload|virtual|override|' +
    'static|inline|stdcall|cdecl|reintroduce|abstract|dynamic|register|safecall|deprecated|platform|experimental)\s*;)*)';

  function SoloCambiaElArray(const A, B: TArray<string>): Boolean;
  begin
    Result := False;
    for var I := 0 to High(A) do
      if A[I] <> B[I] then
      begin
        if (A[I] <> 'tarray<' + B[I] + '>') and (B[I] <> 'tarray<' + A[I] + '>') then
          Exit(False);
        Result := True;
      end;
  end;

begin
  Result := nil;
  for var F in AFuentes do
  begin
    var Firmas := TObjectDictionary<string, TList<TArray<string>>>.Create([doOwnsValues]);
    try
      for var M in TRegEx.Matches(F.Codigo, RUTINA_RE) do
        if (M.Groups.Count > 3) and ContainsText(M.Groups[3].Value, 'overload') then
        begin
          var N := M.Groups[1].Value.Substring(M.Groups[1].Value.LastIndexOf('.') + 1).ToLower;
          if not Firmas.ContainsKey(N) then
            Firmas.Add(N, TList<TArray<string>>.Create);
          var T := TiposDe(M.Groups[2].Value);
          for var Otra in Firmas[N] do
            if (Length(Otra) = Length(T)) and SoloCambiaElArray(Otra, T) then
              Result := Result + [Format('%s %s: %s / %s', [F.Nombre, N, string.Join(',', Otra), string.Join(',', T)])];
          Firmas[N].Add(T);
        end;
    finally
      Firmas.Free;
    end;
  end;
end;

procedure Sobrecargas(const AFuentes: TArray<TFuente>);
begin
  var Malas := EnPlantado('Plantado.pas', 'unit Plantado;'#10'interface'#10 +
    'function WalkFiles(const ADir: string; const AMasks: TArray<string>;'#10'  AConPapelera: Boolean = False): TArray<string>; overload;'#10 +
    'function WalkFiles(const ADir, AMask: string;'#10'  AConPapelera: Boolean = False): TArray<string>; overload;'#10 +
    'function Otra(const A: string; B: Integer): string; overload;'#10'function Otra(const A: TArray<string>): string; overload;'#10 +
    'implementation'#10'end.'#10, ParejasTArray);
  Check('mutante de las sobrecargas TArray<T>/T: la pareja de WalkFiles se caza, la de distinta aridad no',
    (Length(Malas) = 1) and Malas[0].Contains('walkfiles'), Junta(Malas));
  Malas := ParejasTArray(AFuentes);
  Check('ninguna unidad tiene dos sobrecargas de igual aridad que solo difieran en TArray<T> frente a T ' +
    '(DelphiLSP revienta con ellas fuera de un proyecto)', Malas = nil, Junta(Malas));
end;

{ ---- la deuda declarada }

{ La funcion lleva encima un comentario que dice LISTA NEGRA. Mide la declaracion, NO que la lista sea completa. }
function NegraDeclarada(const ATexto, AFuncion: string): Boolean;
begin
  Result := False;
  for var M in TRegEx.Matches(ATexto, '(?m)^function ' + TRegEx.Escape(AFuncion) + '\b') do
  begin
    var Antes := ATexto.Substring(0, M.Index - 1).TrimRight;
    var Ini := Antes.LastIndexOf('{');
    if (Ini >= 0) and Antes.EndsWith('}') and Antes.Substring(Ini).Contains('LISTA NEGRA') then
      Exit(True);
  end;
end;

function ImitaDeclarada(const ATexto, ANombre: string): Boolean;
begin
  Result := TRegEx.IsMatch(ATexto, '\{ LISTA QUE IMITA A UN JUEZ[^}]*\}\s*' + TRegEx.Escape(ANombre));
end;

procedure DeudaDeclarada(const AFuentes: TArray<TFuente>);
const
  NEGRAS: array[0..1] of TCasa = ((Fichero: 'Lsp.Args.pas'; Rutina: 'ShellArgDenied'), (Fichero: 'Lsp.Guard.pas'; Rutina: 'BorradoDenegado'));
  { Una lista que imita a un juez que solo contesta en prosa: se declara, y solo puede encoger. Las platforms de paclient, las
    palabras reservadas de dcc, las frases de adb sin dispositivo y los expertos del IDE; que editores de seleccion se le
    preguntan a una clase; los miembros de TAlign por grupo y la forma de una coleccion que la tabla no tiene; el Align por
    defecto de una clase VCL sin cargarla; y las salidas de dcc (el juez, el dcctask.xml, dentro de una DLL de .NET) }
  IMITAN: array[0..8] of TCasa = ((Fichero: 'Lsp.Dproj.pas'; Rutina: 'PACLIENT_PLATFORMS'), (Fichero: 'Lsp.Pascal.pas'; Rutina: 'RESERVADAS'),
    (Fichero: 'Mcp.Tools.Adb.pas'; Rutina: 'function DeviceGone'), (Fichero: 'FormRender.Comun.pas'; Rutina: 'EXPERTOS'),
    (Fichero: 'FormRender.Comun.pas'; Rutina: 'function UnidadesQuePide'), (Fichero: 'Lsp.DesignerEdit.pas'; Rutina: 'function AlineadoPorPosicion'),
    (Fichero: 'Lsp.DesignerEdit.pas'; Rutina: 'function VaComoBloque'), (Fichero: 'Mcp.Tools.Designer.pas'; Rutina: 'function DefaultAlign'),
    (Fichero: 'Lsp.Dproj.pas'; Rutina: 'BUILD_OUTPUT_TAGS'));
begin
  for var X in IMITAN do
  begin
    var T := DeNombre(AFuentes, X.Fichero).Crudo;
    var Esta := ImitaDeclarada(T, X.Rutina);
    Check(Format('deuda declarada %s %s', [X.Fichero, X.Rutina]), Esta, X.Fichero);
    Check('mutante lista sin declarar ' + X.Rutina, Esta and not ImitaDeclarada(Estropea(T, 'LISTA QUE IMITA A UN JUEZ', 'sin declarar'), X.Rutina));
  end;
  for var X in NEGRAS do
  begin
    var T := DeNombre(AFuentes, X.Fichero).Crudo;
    var Esta := NegraDeclarada(T, X.Rutina);
    Check('deuda declarada ' + X.Fichero + ' ' + X.Rutina, Esta);
    Check('mutante cabecera sin declarar ' + X.Rutina, Esta and not NegraDeclarada(Estropea(T, 'LISTA NEGRA', 'sin declarar'), X.Rutina));
  end;
end;

{ ---- BUILD-083: los codigos de la cadena de Android en red viven en una constante, y la nota los nombra: los mismos, o la nota
  dice otra cosa que el juez }
function CodigosDeLaConstante(const ATexto: string): TArray<string>;
begin
  var M := TRegEx.Match(ATexto, 'CODIGOS_DEL_AZAR_DE_ANDROID_EN_RED\s*:[^=]*=\s*\(([^)]*)\)');
  Result := nil;
  if M.Success then
    Result := Todos(M.Groups[1].Value, '''([^'']+)''');
end;

procedure CodigosDeAndroidEnRed(const AFuentes: TArray<TFuente>);
begin
  var T := DeNombre(AFuentes, 'Lsp.BuildRunner.pas').Crudo;
  var DeLaNota := Todos(SN_BUILD_ANDROID_RED_FMT, '\b(E\d{4}|MSB\d{4})\b');
  var Suyos := CodigosDeLaConstante(T);
  Check(Format('BUILD-083: la nota nombra los codigos de CODIGOS_DEL_AZAR_DE_ANDROID_EN_RED (%d), ni uno mas ni uno menos',
    [Length(Suyos)]), (Length(Suyos) >= 4) and Mismos(Suyos, DeLaNota), Junta(Suyos) + ' / ' + Junta(DeLaNota));
  Check('mutante BUILD-083: un codigo de mas en la constante se caza',
    not Mismos(CodigosDeLaConstante(Estropea(T, '''MSB3061'')', '''MSB3061'', ''E9999'')')), DeLaNota));
end;

{ ---- K10: lo que lee el lector del IDE para una EDICION se apunta en F.LeidoPorElJuez, para mirarlo otra vez antes de escribir.
  BuscaElQueSeToca y ColeccionConLosAnadidos solo niegan: no escriben nada }
function HeredadosSinApuntar(const AFuentes: TArray<TFuente>): TArray<string>;
var
  Ini, Fin: Integer;
begin
  Result := nil;
  var F := AFuentes[0];
  var Vistas: TArray<string> := ['BuscaElQueSeToca', 'ColeccionConLosAnadidos'];
  for var N := 0 to High(F.Rutina) do
    if F.Linea(N).Contains('HeredadoSegunElIde(F.') and not MatchStr(F.Rutina[N], Vistas) then
    begin
      Vistas := Vistas + [F.Rutina[N]];
      Rutina(F, N, Ini, Fin);
      if not TRegEx.IsMatch(Lineas(F, Ini, Fin), '(?m)^.*F\.LeidoPorElJuez.*H\.Leidos') then
        Result := Result + [F.Rutina[N]];
    end;
end;

procedure HeredadosApuntados(const AFuentes: TArray<TFuente>);
begin
  var F := DeNombre(AFuentes, 'Lsp.DesignerEdit.pas');
  var Malas := HeredadosSinApuntar([F]);
  Check('K10: toda rutina que pregunta al lector del IDE por un heredado para una edicion apunta lo que leyo',
    F.Codigo.Contains('HeredadoSegunElIde(F.') and (Malas = nil), Junta(Malas));
  Check('mutante K10: TipoQueNoCasa sin apuntarlo se caza', MatchStr('TipoQueNoCasa', EnPlantado(F.Nombre,
    Estropea(F.Crudo, '        F.LeidoPorElJuez := F.LeidoPorElJuez + H.Leidos;', ''), HeredadosSinApuntar)));
end;

{ ---- lo que matamos, lo limpiamos: un TerminateProcess nuestro deja en la tabla de la sesion los atomos globales del RTL del
  muerto. McpRunJob.dpr es el ayudante de LINUX: alli no hay }
function MatanSinLimpiar(const AFuentes: TArray<TFuente>): TArray<string>;
begin
  Result := nil;
  for var F in AFuentes do
    if (F.Nombre <> 'McpRunJob.dpr') and TRegEx.IsMatch(F.Codigo, '\bTerminate(?:Process|JobObject_?)\s*\(') and
       not TRegEx.IsMatch(F.Codigo, '\bBorraAtomos(?:DeProceso|Propios)\b') then
      Result := Result + [F.Nombre];
end;

{ ---- el entorno de un hijo: CreateProcess* acepta un entorno nil, que hereda el del servidor ENTERO, el token de la consola
  incluido. Toda rutina que lanza da el bloque de EntornoDelHijo, EntornoSinConfiguracion o, en el contenedor,
  EntornoDelContenedor. Fuera: la primitiva y el lanzador del destino }
function LanzanSinEntorno(const AFuentes: TArray<TFuente>): TArray<string>;
var
  Ini, Fin: Integer;
begin
  Result := nil;
  for var F in AFuentes do
    if not MatchStr(F.Nombre, ['Lsp.ProcessLaunch.pas', 'McpRunJob.dpr']) then
      for var N := 0 to High(F.Rutina) do
        if F.Linea(N).Contains('CreateProcess') and not F.EsCabecera[N] and
           TRegEx.IsMatch(F.Linea(N), '\bCreateProcess(?:ConHandles|EnContenedor|W)?\s*\(') then
        begin
          Rutina(F, N, Ini, Fin);
          if not TRegEx.IsMatch(Lineas(F, Ini, Fin), '\bEntorno(?:DelHijo|SinConfiguracion|DelContenedor)\b') then
            Result := Result + [Format('%s:%d (%s)', [F.Nombre, N + 1, F.Rutina[N]])];
        end;
end;

const
  LANZA_EN_CONTENEDOR = '\b(RunCapturedEnContenedor|TProcesoVivo\.Create|CreateProcessEnContenedor)\s*\(';

{ ...y lo que corre en el CONTENEDOR, el codigo del agente: ninguno compone en su llamada el entorno del SERVIDOR. La llamada
  llega hasta SU parentesis de cierre }
function ContenedorConElDelServidor(const AFuentes: TArray<TFuente>): TArray<string>;
begin
  Result := nil;
  for var F in AFuentes do
    for var M in TRegEx.Matches(F.Codigo, LANZA_EN_CONTENEDOR) do
    begin
      var Nivel := 0;
      var Fin := M.Index + M.Length - 1;
      while Fin <= Length(F.Codigo) do
      begin
        if F.Codigo[Fin] = '(' then
          Inc(Nivel)
        else if F.Codigo[Fin] = ')' then
          Dec(Nivel);
        if Nivel = 0 then
          Break;
        Inc(Fin);
      end;
      for var E in TRegEx.Matches(Copy(F.Codigo, M.Index, Fin - M.Index),
        '\b(EntornoSinConfiguracion|EntornoSinLaCuenta|EntornoDelHijo|EntornoDelBuild|LineasDelEntorno|GetEnvironmentStrings)\b') do
        Result := Result + [Format('%s:%d (%s)', [F.Nombre, F.LineaDe(M.Index - 1) + 1, E.Value])];
    end;
end;

{ Las LLAMADAS que lanzan dentro, no las declaraciones: con ellas, las cinco solas ya pasaban. }
function LlamadasAlContenedor(const AFuentes: TArray<TFuente>): Integer;
begin
  Result := 0;
  for var F in AFuentes do
    for var M in TRegEx.Matches(F.Codigo, LANZA_EN_CONTENEDOR) do
      if not F.EsCabecera[F.LineaDe(M.Index - 1)] then
        Inc(Result);
end;

procedure Entornos(const AFuentes: TArray<TFuente>);
const
  { En una linea de CODIGO, la asignacion: una subcadena la cumplia un comentario }
  DE_MSBUILD = '(?m)^\s*var EntornoMsBuild := (\w+)\(EntornoDelBuild\(';
begin
  Check('mutante de lo que matamos: una unidad que mata sin limpiar se caza', Mismos(EnPlantado('Plantado.pas',
    'unit Plantado;'#10'interface'#10'implementation'#10'procedure P;'#10'begin'#10'  TerminateProcess(H, 1);'#10'end;'#10'end.'#10,
    MatanSinLimpiar), ['Plantado.pas']));
  var Malas := MatanSinLimpiar(AFuentes);
  Check('lo que matamos, lo limpiamos: toda unidad con TerminateProcess/TerminateJobObject borra los atomos ' +
    'del RTL del muerto (Lsp.AtomosRtl; la maquina se cayo el 18-oct-2026)', Malas = nil, Junta(Malas));

  Check('mutante del entorno de un hijo: una rutina que lanza sin EntornoDelHijo se caza', Mismos(EnPlantado('Plantado.pas',
    'unit Plantado;'#10'implementation'#10'procedure Lanza;'#10'begin'#10'  CreateProcessConHandles(Cmd, nil, 0, nil, SI, PI);'#10 +
    'end;'#10'end.'#10, LanzanSinEntorno), ['Plantado.pas:5 (Lanza)']));
  Malas := LanzanSinEntorno(AFuentes);
  Check('el entorno de un hijo: toda rutina que lanza con CreateProcess* le da el bloque de EntornoDelHijo ' +
    '(nada de la configuracion del servidor; colaterales de A1 de la 1.27)', Malas = nil, Junta(Malas));

  // msbuild expande los $(VAR) del .dproj del agente: sin las variables de la CUENTA (una volvia al agente en un F2613)
  Check('mutante del entorno de msbuild: un comentario que lo nombra no cuenta, la asignacion si',
    not TRegEx.IsMatch('  // var EntornoMsBuild := EntornoSinLaCuenta(EntornoDelBuild(I, T));'#10, DE_MSBUILD) and
    TRegEx.IsMatch('  var EntornoMsBuild := EntornoSinLaCuenta(EntornoDelBuild(I, T));'#10, DE_MSBUILD));
  var Asignados := Todos(DeNombre(AFuentes, 'Lsp.BuildRunner.pas').Crudo, DE_MSBUILD);
  Check('msbuild sin las variables de la cuenta: su entorno es EntornoSinLaCuenta(EntornoDelBuild(...))',
    Mismos(Asignados, ['EntornoSinLaCuenta']), Junta(Asignados));

  Check('mutante del entorno del contenedor: un lanzamiento dentro con el del servidor se caza', Mismos(EnPlantado('Plantado.pas',
    'unit Plantado;'#10'implementation'#10'procedure Lanza;'#10'begin'#10'  S := RunCapturedEnContenedor(Cmd, Dir, AC, 1000, C, V, phConsola,'#10 +
    '    EntornoSinConfiguracion([''X=1'']));'#10'end;'#10'end.'#10, ContenedorConElDelServidor),
    ['Plantado.pas:5 (EntornoSinConfiguracion)']));
  Malas := ContenedorConElDelServidor(AFuentes);
  var Llamadas := LlamadasAlContenedor(AFuentes);
  Check('el entorno del contenedor: ningun lanzamiento dentro lleva el del servidor (L4 de la revision 3 de la 1.35)',
    (Malas = nil) and (Llamadas >= 5), Junta(Malas) + ' ' + Llamadas.ToString);
end;

{ ---- lo que el build lee se juzga con LUGARES_DEL_BUILD: ni con el juez del MOTOR (que tiene los lugares del IDE) ni con el del
  agente. FuentesBajo pregunta por el agente a proposito: son sugerencias para el }
function JuezAjenoEnElBuild(const AFuentes: TArray<TFuente>): TArray<string>;
begin
  Result := nil;
  for var F in AFuentes do
    if F.Nombre = 'Lsp.BuildRunner.pas' then
      for var M in TRegEx.Matches(F.Codigo, '\bLUGARES_DEL_MOTOR\b|\bReadPathDenied\s*\(') do
      begin
        var N := F.LineaDe(M.Index - 1);
        if F.Rutina[N] <> 'FuentesBajo' then
          Result := Result + [Format('%s:%d (%s) %s', [F.Nombre, N + 1, F.Rutina[N], Copy(F.Linea(N).Trim, 1, 80)])];
      end;
end;

{ ---- la tabla de accesos, completa: una tool registrada que ConstruyeAccesos no nombra. Una FILA es el primer argumento de
  AnadeAcceso, o un nombre de la lista de las enteras de lectura: un literal cualquiera del cuerpo no cuenta }
function ToolsSinAcceso(const AFuentes: TArray<TFuente>): TArray<string>;
var
  Registradas, Declaradas: TArray<string>;
begin
  for var F in AFuentes do
  begin
    Registradas := Registradas + Todos(F.Codigo, 'RegisterTool\(\s*''([a-z_]+)''');
    if F.Nombre = 'Lsp.PuertaDeLaLlamada.pas' then
    begin
      var Cuerpo := TRegEx.Match(F.Codigo, '(?s)procedure ConstruyeAccesos;.*?\nend;').Value;
      Declaradas := Todos(Cuerpo, 'AnadeAcceso\(\s*''((?:delphi|vault)_[a-z_]+)''');
      for var L in TRegEx.Matches(Cuerpo, 'TArray<string>\.Create\(([^)]*)\)\s*do\s*AnadeAcceso\(\s*T\s*,') do
        Declaradas := Declaradas + Todos(L.Groups[1].Value, '''((?:delphi|vault)_[a-z_]+)''');
    end;
  end;
  Result := nil;
  for var T in Registradas do
    if not MatchStr(T, Declaradas) then
      Result := Result + [T];
end;

procedure LoQueJuzgaElServidor(const AFuentes: TArray<TFuente>);
begin
  var Malas := EnPlantado('Lsp.BuildRunner.pas', 'unit X;'#10'implementation'#10'function Puerta: string;'#10'begin'#10 +
    '  Result := LugarDeLecturaDenegado(P, LUGARES_DEL_MOTOR);'#10'end;'#10'end.'#10, JuezAjenoEnElBuild);
  Check('mutante de lo que el build lee: una puerta del build con el juez del motor se caza', Length(Malas) = 1, Junta(Malas));
  Malas := JuezAjenoEnElBuild(AFuentes);
  Check('lo que el build lee se juzga con LUGARES_DEL_BUILD: ni el juez del motor ni el del agente en Lsp.BuildRunner ' +
    '(A9 de la 1.27)', Malas = nil, Junta(Malas));

  var Nueva := TFuente.Create('Plantada.pas', 'initialization'#10'  TMCPRegistry.RegisterTool(''delphi_nueva'', nil);'#10);
  var Tabla := TFuente.Create('Lsp.PuertaDeLaLlamada.pas',
    'procedure ConstruyeAccesos;'#10'begin'#10'  AnadeAcceso(''delphi_vieja'', atLectura, []);'#10'end;'#10);
  try
    Malas := ToolsSinAcceso([Nueva, Tabla]);
    Check('mutante de la tabla de accesos: una tool registrada sin su fila se caza', Mismos(Malas, ['delphi_nueva']), Junta(Malas));
  finally
    Nueva.Free;
    Tabla.Free;
  end;
  Malas := ToolsSinAcceso(AFuentes);
  Check('la tabla de accesos (ConstruyeAccesos) declara TODAS las tools registradas: lo que falta seria de escritura',
    Malas = nil, Junta(Malas));
end;

{ ---- las globales de la orden de msbuild: una global gana a lo escrito en el .dproj, y la puerta no sabe su valor: cada /p: esta
  en GLOBALES_DE_LA_ORDEN. Config y Platform son lo pedido y van aparte }
procedure GlobalesDelBuild(const AFuentes: TArray<TFuente>);
const
  { Los eventos que el build vacia: UN /p: compuesto desde EventosDeBuild; eran cuatro a mano en la orden y otros cuatro en las
    globales, y la lista tenia cinco }
  A_MANO = '/p:(?:Pre|Post)?(?:Build|Link)Event\b';

  function LasQueFaltan(const APasadas, ALista: TArray<string>): TArray<string>;
  begin
    Result := nil;
    for var P in APasadas do
      if not MatchStr(P, ALista + ['Config', 'Platform']) then
        Result := Result + [P];
  end;

  function Compuestas(const ATexto: string): Integer;
  begin
    Result := TRegEx.Matches(ATexto, '/p:%s').Count;
  end;

begin
  var BR := DeNombre(AFuentes, 'Lsp.BuildRunner.pas').Codigo;
  var Pasadas := Todos(BR, '/p:([A-Za-z_]\w*)');
  var Cuantas := 0;
  for var P in Pasadas do
    if not MatchStr(P, ['Config', 'Platform']) then
      Inc(Cuantas);
  var Lista := Todos(TRegEx.Match(BR, '(?s)GLOBALES_DE_LA_ORDEN\s*:\s*TArray<string>\s*=\s*\[(.*?)\]').Value, '''(\w+)''');
  Check('mutante de las globales: un /p:Nuevo= que no esta en la lista se caza', LasQueFaltan(Pasadas + ['Nuevo'], Lista) <> nil);
  Check(Format('las globales del build: cada /p: de la orden de msbuild esta en GLOBALES_DE_LA_ORDEN (%d)', [Cuantas]),
    (Lista <> nil) and (Cuantas >= 3) and (LasQueFaltan(Pasadas, Lista) = nil), Junta(LasQueFaltan(Pasadas, Lista)));

  // las salidas suplidas van por UN '/p:%s' desde su lista, y GlobalesDelBuild la suma: estaban copiadas a mano
  var Suma := TRegEx.Match(BR, '(?s)function GlobalesDelBuild\b.*?\bend;').Value;
  Check('las salidas suplidas: UN /p:%s en la orden y GlobalesDelBuild suma SALIDAS_QUE_SUPLE_EL_BUILD',
    (Compuestas(BR) = 1) and Suma.Contains('SALIDAS_QUE_SUPLE_EL_BUILD'), Compuestas(BR).ToString + ' ' + Suma);
  Check('mutante de las suplidas: un segundo /p:%s compuesto se caza',
    Compuestas(BR + #10'  X := Format('' /p:%s=%s'', [A, B]);') <> 1);

  var Eventos := TRegEx.Matches(BR, 'for var (\w+) in EventosDeBuild do\s+EventArg := EventArg \+ '' /p:'' \+ \1 \+ ''=''').Count;
  Check('los eventos del build: UN /p: desde EventosDeBuild, ninguno a mano, y GlobalesDelBuild los suma',
    (Eventos = 1) and not TRegEx.IsMatch(BR, A_MANO) and Suma.Contains('EventosDeBuild'), Eventos.ToString);
  Check('mutante de los eventos: un /p:PreBuildEvent= escrito a mano se caza',
    TRegEx.IsMatch(BR + #10'  EventArg := '' /p:PreBuildEvent='';', A_MANO));
end;

{ ---- los protocolos con los ayudantes llevan numero: si cambian las claves o los argumentos sin subirlo, un ayudante viejo y un
  servidor nuevo se creen iguales. Cambia: sube la version y pon aqui el numero y la firma que dice el fallo (que trajo cada
  numero, en tests\python\test_paisaje.py). Un campo nuevo en el VALOR de una clave no cambia la firma: ese numero se sube a mano }
const
  NUMERO_DEL_PROTOCOLO = '24';
  FIRMA_DEL_PROTOCOLO = '92139d4cacf2816d';
  NUMERO_DEL_CONVERSOR = '4';
  FIRMA_DEL_CONVERSOR = 'e85d460769852955';
  { y ninguno de los dos lados del conversor escribe sus claves ni sus ordenes a mano }
  CONVERSOR_A_MANO = '''IGNORED''#9|''ERROR: ''|''(?:tobin|totext|defaults|check) ';

function Firma(const AInc, AClave, AVersion, AComun: string): string;
begin
  var Claves: TArray<string> := nil;
  for var C in Todos(AInc, '(?m)^\s*(' + AClave + ');') do
    if not C.StartsWith(AVersion) then
      Claves := Claves + [C];
  Result := THashSHA2.GetHashString(string.Join(#10, Claves + Todos(AComun, 'P = ''(--\w+)'''))).Substring(0, 16);
end;

function FirmaDelProtocolo(const AInc, AComun: string): string;
begin
  Result := Firma(AInc, 'FR_\w+ = (?:''[^'']*''|\d+)', 'FR_PROTOCOLO_VERSION', AComun);
end;

function FirmaDelConversor(const AInc: string): string;
begin
  Result := Firma(AInc, 'SC_\w+ = (?:''[^'']*''(?:#\d+)?|\d+)', 'SC_PROTOCOLO_VERSION', '');
end;

procedure Protocolos(const AFuentes: TArray<TFuente>);

  function Lee(const ASub: string): string;
  begin
    Result := TFile.ReadAllText(Repo + '\src\' + ASub).Replace(#13#10, #10);
  end;

begin
  var Inc := Lee('Render\FormRenderProtocolo.inc');
  var Comun := Lee('Render\FormRender.Comun.pas');
  var Numero := TRegEx.Match(Inc, 'FR_PROTOCOLO_VERSION = (\d+);').Groups[1].Value;
  var Ahora := FirmaDelProtocolo(Inc, Comun);
  Check('el protocolo de los renderizadores: cambio de claves o argumentos, cambio de numero (V25)',
    (Numero = NUMERO_DEL_PROTOCOLO) and (Ahora = FIRMA_DEL_PROTOCOLO), Format('esta (%s, %s)', [Numero, Ahora]));
  Check('mutante del protocolo: una clave nueva cambia la firma', FirmaDelProtocolo(Inc + #10'  FR_NUEVA = ''NUEVA='';', Comun) <> Ahora);
  Check('mutante del protocolo: un argumento nuevo cambia la firma',
    FirmaDelProtocolo(Inc, Comun + #10'  if P = ''--nuevo'' then') <> Ahora);
  Check('mutante del protocolo: el numero solo no cambia la firma',
    FirmaDelProtocolo(Estropea(Inc, 'FR_PROTOCOLO_VERSION = ', 'FR_PROTOCOLO_VERSION = 9'), Comun) = Ahora);

  Inc := Lee('StyleConvert\StyleConvertProtocolo.inc');
  Numero := TRegEx.Match(Inc, 'SC_PROTOCOLO_VERSION = (\d+);').Groups[1].Value;
  Ahora := FirmaDelConversor(Inc);
  Check('el protocolo del conversor de estilos: cambio de claves u ordenes, cambio de numero',
    (Numero = NUMERO_DEL_CONVERSOR) and (Ahora = FIRMA_DEL_CONVERSOR), Format('esta (%s, %s)', [Numero, Ahora]));
  Check('mutante del conversor: una orden nueva cambia la firma', FirmaDelConversor(Inc + #10'  SC_NUEVA = ''nueva'';') <> Ahora);
  for var S in ['StyleConvert\DelphiStyleConvert.dpr', 'Server\Lsp.Styles.pas'] do
  begin
    var M := TRegEx.Match(Lee(S), CONVERSOR_A_MANO);
    Check(Format('%s no escribe a mano las claves ni las ordenes del conversor', [TPath.GetFileName(S)]), not M.Success, M.Value);
  end;
  Check('mutante del conversor: una orden a mano se caza', TRegEx.IsMatch('  A := ''check '' + F;', CONVERSOR_A_MANO));
end;

{ ---- el instalador del servicio es de la RTL (Vcl.SvcMgr) y lee /install con SU juez, Installing: con HasMode('install') se
  aceptaba --install, entraba en RunService y no se instalaba nada, en silencio. Y el modo, por SU nombre, SERVICE_MODE }
procedure InstaladorDelServicio(const AFuentes: TArray<TFuente>);

  function Rama(const ATexto: string): string;
  begin
    var M := TRegEx.Match(ATexto, 'if ([^\n]*) then\s*begin\s*GModoServidor := SERVICE_MODE;');
    Result := '';
    if M.Success then
      Result := M.Groups[1].Value;
  end;

  function Vale(const ARama: string): Boolean;
  begin
    Result := ARama.Contains('Installing') and not ARama.Contains('''install''') and not ARama.Contains('''service''');
  end;

begin
  var R := Rama(DeNombre(AFuentes, 'DelphiLspMcp.dpr').Crudo);
  Check('la rama del servicio pregunta al instalador de la RTL (Installing), no a HasMode(install), y nombra el ' +
    'modo por SERVICE_MODE', Vale(R), R);
  R := Rama('    if HasMode(''service'') or HasMode(''install'') or HasMode(''uninstall'') then'#10'    begin'#10 +
    '      GModoServidor := SERVICE_MODE;');
  Check('mutante del servicio: la rama de antes (HasMode de install) se caza', (R <> '') and not Vale(R), R);
end;

type
  TSuelta = record
    Nombre: string;
    Mide: procedure(const AFuentes: TArray<TFuente>);
  end;

const
  SUELTAS: array[0..10] of TSuelta = (
    (Nombre: 'las listas del operador'; Mide: ListasDelOperador),
    (Nombre: 'la casa sin uso'; Mide: CasaSinUso),
    (Nombre: 'las sobrecargas TArray<T>/T'; Mide: Sobrecargas),
    (Nombre: 'la deuda declarada'; Mide: DeudaDeclarada),
    (Nombre: 'los codigos de Android en red'; Mide: CodigosDeAndroidEnRed),
    (Nombre: 'K10, los heredados que se apuntan'; Mide: HeredadosApuntados),
    (Nombre: 'lo que matamos y lo que lanzamos'; Mide: Entornos),
    (Nombre: 'el juez del build y la tabla de accesos'; Mide: LoQueJuzgaElServidor),
    (Nombre: 'las globales del build'; Mide: GlobalesDelBuild),
    (Nombre: 'los protocolos de los ayudantes'; Mide: Protocolos),
    (Nombre: 'el instalador del servicio'; Mide: InstaladorDelServicio));

procedure MideLasSueltas(const AFuentes: TArray<TFuente>);
begin
  for var S in SUELTAS do
    Tramo(S.Nombre,
      procedure
      begin
        S.Mide(AFuentes);
      end);
end;

end.
