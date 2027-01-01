unit Bat.Guard;

{ E2E battery for the workspace jail (DELPHI_MCP_ROOTS / settings.ini
  [Workspace] Roots): with roots configured, every disk-touching tool must
  refuse paths outside them - reads, edits, scaffolding, builds, git, search.

  De tests\python\test_guard.py. }

interface

implementation

uses
  System.SysUtils, System.JSON, Lsp.Papelera, Bat.Ide, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  SRC = 'unit Dentro;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
  EXEC_TASK = 'a <exec> task (executes a program or writes files during build)';

type
  TGuard = class(TPrueba)
  strict private
    Inside: string;
    Holad: string;
    function Denied(const Sale: string): Boolean;
    function Oneshot(const Tool: string; const Args: array of const; const EnvExtra: array of const; T: Integer = 120): string;
    function Compilo_(const Sale: string): Boolean;
    function LlegoAMsbuild(const Sale: string): Boolean;
    function Peligro(const Sale: string; const Motivo: string): Boolean;
    function BuildDefault(const Project: string): string;
    function Gitclean(const Sale: string): Boolean;
    function UploadDproj(const Xml: string): string;
  public
    procedure Mide; override;
  end;

function TGuard.Denied(const Sale: string): Boolean;
begin
  Result := Es(Sale, SR_JAIL_FMT);
end;

{ One fresh server instance (default switches), one tool call, its text back. env_extra lets a test flip a single security knob (e.g. AllowBuildScripts). }
function TGuard.Oneshot(const Tool: string; const Args: array of const; const EnvExtra: array of const; T: Integer = 120): string;
begin
  var E: TArray<string> := ['DELPHI_MCP_ROOTS=' + Inside] + EntornoDe(EnvExtra);
  var S: TCliente := Arranca(E, 120, '', '', 'x');
  Exit(S.Call(Tool, Args, T));
end;

{ El build llego a msbuild y SALIO BIEN: su JSON con success=true. 'Que no diga RECHAZADO' lo cumplian tambien un timeout y un error MCP. }
function TGuard.Compilo_(const Sale: string): Boolean;
begin
  Result := TJson.De(Sale)['success'].Si;
end;

{ El build paso la puerta y corrio msbuild (bien o mal): su JSON. }
function TGuard.LlegoAMsbuild(const Sale: string): Boolean;
begin
  Result := TJson.De(Sale).Trae('exitCode');
end;

{ El build lo paro el ESCANER DE PELIGROS (SR_BUILD_HAZARD_FMT) y por el motivo de ESTE payload - no la jaula, ni la puerta de parametros, ni el payload de la vuelta anterior si la subida de este no llego. }
function TGuard.Peligro(const Sale: string; const Motivo: string): Boolean;
begin
  Result := Rechazado(Sale) and Es(Sale, SR_BUILD_HAZARD_FMT) and Sale.Contains(Motivo);
end;

function TGuard.BuildDefault(const Project: string): string;
begin
  // 600 s como los demas builds: con los checks endurecidos un timeout ya no pasa por "no dice RECHAZADO", asi que un build
  // lento no puede cortarse
  Result := Oneshot('delphi_build', ['project', Project, 'platform', 'Win64', 'config', 'Debug', 'target', 'Build'], [], 600);
end;

function TGuard.Gitclean(const Sale: string): Boolean;
begin
  Result := Rechazado(Sale) and Es(Sale, SR_GIT_ARGS_RETIRADO) and not LlegoAGit(Sale);
end;

function TGuard.UploadDproj(const Xml: string): string;
begin
  Result := Llama('delphi_upload', ['path', Holad, 'offset', 0, 'chunkbase64',
    EnBase64(AUtf8(Xml))]);
end;

procedure TGuard.Mide;
var
  Tj: TJson;
  Args: TJson;
  Rotulo: string;
  Motivo: string;
  Ok: Boolean;
  Payload: string;
  Sbok: Boolean;
  Subido: string;
begin
  // su PROPIA copia del servidor, fuera de la jaula (antes corria el compilado en su sitio, con los logs y temporales de la
  // carpeta de la build)
  Inside := Base + '\permitido';
  var Outside := Base + '\prohibido';
  CreaCarpeta(Inside);
  CreaCarpeta(Outside);
  EscribeCrudo(Inside + '\Dentro.pas', AAnsi(SRC));
  EscribeCrudo(Outside + '\Fuera.pas', AAnsi(SRC.Replace('Dentro', 'Fuera')));
  var Env := TJSONObject.Create;
  // the jail
  Anade(Env, ['DELPHI_MCP_ROOTS', Inside]);
  // This battery exercises the RUN MECHANISM (jail + the test's container) through delphi_test, the one thing that executes on
  // this server since delphi_run was retired (2026-09-23), so it opts into tests.
  Anade(Env, ['DELPHI_MCP_ALLOW_TESTS', '1']);
  // Explicit git URLs need the operator's allowlist since v0.62 (an arbitrary URL made the SERVER open the connection: SSRF +
  // exfiltration). The clone checks below are about the JAIL, not about the allowlist, so this battery allows the host it uses
  // and keeps testing what it means to test.
  Anade(Env, ['DELPHI_MCP_GIT_REMOTES', 'github.com,example.com']);
  var Srv_: TCliente := Arranca(['DELPHI_MCP_ROOTS='] + EntornoDe(Env), 120, '', '', 'guard-battery');
  var INPAS := Inside + '\Dentro.pas';
  var OUTPAS := Outside + '\Fuera.pas';
  // inside: allowed
  var Sale := Llama('delphi_read', ['path', INPAS]);
  Check('dentro: read permitido', Sale.Contains('unit Dentro'), Sale);
  Sale := Llama('delphi_edit', ['path', INPAS, 'old', 'unit Dentro;', 'new', 'unit Dentro; // ok']);
  Check('dentro: edit permitido', Abre(Sale, SK_EDIT_ESCRITO_EN_FMT), Sale);
  // outside: every door closed
  Sale := Llama('delphi_read', ['path', OUTPAS]);
  Check('fuera: read vetado', Denied(Sale), Sale);
  // la pista de la zona de biblioteca (READ-003) va con la negativa de FUERA cuando la zona esta abierta, y no con una ruta
  // invalida (regla del 27-sep; sin bateria hasta la duodecima revision: el partido de la puerta la reescribio)
  Check('fuera: ...con la pista de la zona (READ-003)', Es(Sale, SN_READ_ZONE_HINT), Sale);
  Sale := Llama('delphi_read', ['path', OUTPAS + '.']);
  // SU negativa, la del nombre (GUARD-010), no cualquiera (revisor de baterias de la 1.27)
  Check('fuera con punto final: la anomalia, sin la pista de la zona',
    Abre(Sale, SR_GUARD_NOMBRE_EMPIEZA_TERMINA_PUNTO_FMT) and not Denied(Sale) and not Es(Sale, SN_READ_ZONE_HINT), Sale);
  Sale := Llama('delphi_edit', ['path', OUTPAS, 'old', 'unit Fuera;', 'new', 'x']);
  Check('fuera: edit vetado', Denied(Sale), Sale);
  Sale := Llama('delphi_create', ['kind', 'unit', 'name', 'Nueva', 'dir', Outside]);
  Check('fuera: crear una unit vetado', Denied(Sale) and not Existe(Outside + '\Nueva.pas'), Sale);
  // una tool que ESCRIBE recibe la jaula a secas: la pista de lectura de la zona (READ-003) en la negativa de un create
  // despistaba (duodecima revision, r12c)
  Check('fuera: ...sin la pista de lectura READ-003 en una tool que escribe', not Es(Sale, SN_READ_ZONE_HINT), Sale);
  Sale := Llama('delphi_textedit', ['path', Outside + '\nota.txt', 'create', True, 'content', 'x']);
  Check('fuera: textedit create vetado, sin la pista de lectura', Denied(Sale) and not Es(Sale, SN_READ_ZONE_HINT), Sale);
  Sale := Llama('delphi_create', ['kind', 'project-console', 'dir', Outside, 'name', 'Malo']);
  Check('fuera: crear proyecto vetado', Denied(Sale), Sale);
  Sale := Llama('delphi_build', ['project', Outside + '\Malo.dproj']);
  Check('fuera: build vetado', Denied(Sale), Sale);
  Sale := Llama('delphi_search', ['root', Outside, 'query', 'unit']);
  Check('fuera: search vetado', Denied(Sale), Sale);
  Sale := Llama('delphi_list', ['root', Outside]);
  Check('fuera: list vetado', Denied(Sale), Sale);
  Sale := Llama('delphi_git', ['repo', Outside, 'command', 'status']);
  Check('fuera: git vetado', Denied(Sale), Sale);
  Sale := Llama('delphi_symbols', ['path', OUTPAS]);
  Check('fuera: symbols (LSP) vetado', Denied(Sale), Sale);
  // escape attempts
  Sale := Llama('delphi_read', ['path', Inside + '\..\prohibido\Fuera.pas']);
  Check('fuera: escape con ..\ vetado', Denied(Sale), Sale);
  // prefix cousin: permitido2
  var Sneaky := Inside + '2';
  CreaCarpeta(Sneaky);
  EscribeCrudo(Sneaky + '\Primo.pas', AAnsi(SRC));
  Sale := Llama('delphi_read', ['path', Sneaky + '\Primo.pas']);
  Check('fuera: primo de prefijo (permitido2) vetado', Denied(Sale), Sale);
  // a console project built on the fly (R7 below reuses it); delphi_run itself is gone
  Sale := Llama('delphi_create', ['kind', 'project-console', 'dir', Inside + '\Hola', 'name', 'Hola']);
  Check('run: proyecto de prueba creado', Abre(Sale, SK_CREATE_CREADO_PROYECTO_FMT), Sale);
  Sale := Llama('delphi_build', ['project', Inside + '\Hola\Hola.dproj', 'platform', 'Win64', 'config', 'Debug', 'target',
    'Build'], 600);
  try
    Ok := TJson.Cargado(Sale).Debe('success').Si;
  except
    Ok := False;
  end;
  Check('run: proyecto de prueba compila', Ok, Copy(Sale, 1, 150));
  Sale := Llama('delphi_run', ['path', Inside + '\Hola\Win64\Debug\Hola.exe'], 30);
  Check('run: delphi_run ya no existe (retirada 2026-09-23: una sola via de ejecucion, remote-run)',
    Es(Sale, SR_SYS_TOOL_NOT_FOUND_FMT), Copy(Sale, 1, 150));
  // filesystem sandbox (B0b): a program run here cannot write outside its folder. Since 2026-09-23 the only thing that runs on
  // this server is a test project through delphi_test (AllowTests), in a container of its own on a copy of its folder since
  // 1.11.0 (a low-integrity sandbox until then) - so the measurement moves there.
  var Q: string := #39;
  // la carpeta publica de ESTA maquina (%PUBLIC%, la que dice Windows), no C:\Users\Public a mano
  var Pub := GetEnvironmentVariable('PUBLIC') + '\PWNED_guard_test.txt';
  if Existe(Pub) then
    Borra(Pub);
  // si el contenedor fallara y la bateria reventara a mitad, el de %PUBLIC% tambien se va (la limpieza de abajo no esta en un
  // finally; revisor de baterias de la 1.27)
  Llama('delphi_create', ['kind', 'project-console', 'dir', Inside + '\SbxTest', 'name', 'SbxTest']);
  // R6-C: lo que habia en out.txt ANTES de escribirlo (el pre-creado, si viajo con la copia)
  var Body: TArray<string> := ['program SbxTest;', '{$APPTYPE CONSOLE}', 'uses System.SysUtils, System.IOUtils;', 'begin',
    '  try TFile.WriteAllText(' + Q + Pub + Q + ', ' + Q + 'x' + Q + '); Writeln(' + Q + 'SYSWRITE-OK' + Q +
    '); except Writeln(' + Q + 'sys-blocked' + Q + '); end;', '  try if TFile.Exists(' + Q + 'out.txt' + Q +
    ') then Writeln(' + Q + 'PREVIO=' + Q + ' + TFile.ReadAllText(' + Q + 'out.txt' + Q + ')); except Writeln(' + Q +
    'previo-ilegible' + Q + '); end;', '  try TFile.WriteAllText(' + Q + 'out.txt' + Q + ', ' + Q + 'y' + Q + '); Writeln(' +
    Q + 'LOCAL-OK' + Q + '); except Writeln(' + Q + 'local-blocked' + Q + '); end;', 'end.'];
  EscribeCrudo(Inside + '\SbxTest\SbxTest.dpr', #$EF#$BB#$BF + AUtf8(string.Join(#13#10, Body) + #13#10));
  Sale := Llama('delphi_build', ['project', Inside + '\SbxTest\SbxTest.dproj', 'platform', 'Win64', 'config', 'Debug',
    'target', 'Build'], 600);
  try
    Sbok := TJson.Cargado(Sale).Debe('success').Si;
  except
    Sbok := False;
  end;
  Check('sandbox: proyecto de prueba compila', Sbok, Copy(Sale, 1, 150));
  if Sbok then
  begin
    // R6-C: pre-create out.txt at MEDIUM integrity (this test process) in the run's own folder. It travels with the copy into
    // the container's folder, and the run must still overwrite it there -> "LOCAL-OK".
    var Rundir := Inside + '\SbxTest\Win64\Debug';
    CreaCarpeta(Rundir);
    EscribeDos(Rundir + '\out.txt', 'preexisting-medium-integrity');
    Sale := Llama('delphi_test', ['command', 'run', 'project', Inside + '\SbxTest\SbxTest.dproj', 'platform', 'Win64',
      'nobuild', True, 'timeoutms', 10000], 60);
    try
      Tj := TJson.Cargado(Sale);
    except
      Tj := TJson.De('{}');
    end;
    var Tail := Tj['outputTail'];
    Check('sandbox: escritura al SISTEMA bloqueada (contenedor)', Tail.Trae('sys-blocked') and not Existe(Pub),
      Copy(Sale, 1, 200));
    Check('sandbox: escritura en su propia carpeta permitida', Tail.Trae('LOCAL-OK'), Copy(Sale, 1, 200));
    // el programa dice lo que habia ANTES de escribir: con solo LOCAL-OK era el check de arriba, y sin el fichero pre-creado
    // seguia verde (revisor de baterias de la 1.27)
    Check('R6-C: sobrescribe un fichero MEDIO pre-existente en su cwd', Tail.Trae('PREVIO=preexisting-medium-integrity') and
      Tail.Trae('LOCAL-OK'), Copy(Sale, 1, 200));
    Check('sandbox: la respuesta declara sandboxed=true', Tj['sandboxed'].Si, Copy(Sale, 1, 120));
  end;
  if Existe(Pub) then
    Borra(Pub);
  Sale := Llama('delphi_fetch', ['path', OUTPAS]);
  Check('fetch: fuera vetado', Denied(Sale), Copy(Sale, 1, 150));
  Sale := Llama('delphi_upload', ['path', Outside + '\Subido.bin', 'offset', 0, 'chunkbase64', 'AAAA']);
  Check('upload: fuera vetado', Denied(Sale), Copy(Sale, 1, 150));
  Sale := Llama('delphi_upload', ['path', Inside + '\Subido.bin', 'offset', 0, 'chunkbase64', 'AAAA']);
  Check('upload: dentro permitido', TJson.De(Sale).Trae('written'), Copy(Sale, 1, 150));
  Sale := Llama('delphi_git', ['repo', Outside + '\clonado', 'command', 'clone', 'message', 'https://example.com/x.git']);
  Check('clone: destino fuera vetado', Denied(Sale), Copy(Sale, 1, 150));
  // R7 CRITICAL: upload a .dproj with an <Exec> hook, then build must NOT run it (the "compile-only, never execute"
  // guarantee). Reproduces Fable's R7. The build refusal is the DEFAULT posture (no build scripts), so the build half runs in
  // a fresh instance with the default switches - this battery sets AllowTests=1 to exercise the sandbox, which by design also
  // permits build hooks. ---
  Holad := Inside + '\Hola\Hola.dproj';
  var Marker := Inside + '\Hola\R7MARKER.txt';
  if Existe(Marker) then
    Borra(Marker);
  if Existe(Holad) then
  begin
    var Evil := TextoUtf8(Holad).Replace('</Project>',
      '<Target Name="R7Probe" BeforeTargets="Build"><Exec Command="cmd /c echo pwned &gt; R7MARKER.txt" /></Target></Project>');
    var B := EnBase64(AUtf8(Evil));
    Sale := Llama('delphi_upload', ['path', Holad, 'offset', 0, 'chunkbase64', B]);
    Check('R7: upload del .dproj llega (no hay filtro de extension)', TJson.De(Sale).Trae('written'), Copy(Sale, 1, 150));
    // R7 HIGH: upload backed the original up before truncating it la copia se busca con el lector de la papelera (mc.copias):
    // el glob de antes buscaba el nombre sin sello y se puso rojo con el cajon nuevo
    var Bk := Copias(Inside + '\Hola', 'Hola.dproj', CAJON_SUSTITUIDOS);
    Check('R7 HIGH: upload respaldo el .dproj antes de pisarlo', Length(Bk) > 0, Junta(Bk));
    // R7 CRITICAL: a compile-only server (no AllowBuildScripts) refuses the hazardous project and never runs the injected
    // <Exec>.
    if Existe(Marker) then
      Borra(Marker);
    Sale := BuildDefault(Holad);
    Check('R7 CRITICAL: build (sin AllowBuildScripts) RECHAZA un .dproj con <Target>/<Exec>', Peligro(Sale, EXEC_TASK),
      Copy(Sale, 1, 200));
    Check('R7 CRITICAL: el <Exec> inyectado NO se ejecuto (sin marcador)', not Existe(Marker), Marker);
    // Evasions of the same guard: odd casing, build events, and the INDIRECT route (a clean .dproj importing an evil .targets
    // dropped beside it).
    var Clean := TextoUtf8(Holad).Replace('<Target Name="R7Probe" BeforeTargets="Build"><Exec Command="cmd /c echo ' +
        'pwned &gt; R7MARKER.txt" /></Target>', '');
    // cada payload con el motivo CONCRETO del escaner; el host del UNC no se mira (la mascara de salida lo cambia), solo que
    // es UNC
    var Filas1: TArray<TArray<string>> := [
      ['<target name="x" beforetargets="Build"><exec command="cmd /c echo x" /></target>', 'minusculas', EXEC_TASK],
      ['<Import Project="evil.targets" />', 'Import relativo (targets al lado)',
        'an <Import> of a file that is not there to be checked (evil.targets)'],
      ['<import project="evil.targets" />', 'import relativo en minusculas',
        'an <Import> of a file that is not there to be checked (evil.targets)'],
      ['<Import Project="$(BDS)\..\..\evil.targets" />', 'Import con .. tras macro',
        'an <Import> whose path cannot be verified ($(BDS)\..\..\evil.targets)'],
      ['<Import Project="\\servidor\share\evil.targets" />', 'Import UNC', 'an <Import> from a UNC path (']];
    for var Fila in Filas1 do
    begin
      Payload := Fila[0];
      Rotulo := Fila[1];
      Motivo := Fila[2];
      // y sobre ESTE payload: si la subida no llega, el build mira el de la vuelta anterior (las dos de "evil.targets" dan el
      // mismo motivo)
      Subido := UploadDproj(Clean.Replace('</Project>', Payload + '</Project>'));
      Sale := BuildDefault(Holad);
      Check(Format('R7 evasion (%s): build RECHAZADO', [Rotulo]), TJson.De(Subido).Trae('written') and Peligro(Sale, Motivo),
        Copy(Sale, 1, 160));
    end;
    // Build EVENTS are not a refusal any more (2026-09-24): the project builds with them EMPTIED on the msbuild line and says
    // so - the event never runs.
    var Mev := Inside + '\Hola\M.txt';
    var Filas2: TArray<TArray<string>> := [
      ['<PropertyGroup><PostBuildEvent>cmd /c echo x &gt; M.txt</PostBuildEvent></PropertyGroup>', 'PostBuildEvent'],
      ['<PropertyGroup><prebuildevent>cmd /c echo x &gt; M.txt</prebuildevent></PropertyGroup>',
        'prebuildevent en minusculas']];
    for var Fila in Filas2 do
    begin
      Payload := Fila[0];
      Rotulo := Fila[1];
      if Existe(Mev) then
        Borra(Mev);
      UploadDproj(Clean.Replace('</Project>', Payload + '</Project>'));
      Sale := BuildDefault(Holad);
      Check(Format('evento de build (%s): compila en vez de rechazar', [Rotulo]),
        Sale.Replace(' ', '').Contains('"success":true'), Copy(Sale, 1, 200));
      Check(Format('evento de build (%s): buildEventsSkipped en la respuesta', [Rotulo]), Sale.Contains('buildEventsSkipped'),
        Copy(Sale, 1, 200));
      Check(Format('evento de build (%s): el evento NO se ejecuto (sin M.txt)', [Rotulo]), not Existe(Mev), Mev);
    end;
    if Existe(Mev) then
      Borra(Mev);
    // R8 CRITICAL (Fable): the payload one file away. A macro-based <Import> that resolves NEXT TO the project - macro-based,
    // so a naive macro check passed it - pulling in a .targets uploaded there. Imports are now followed and scanned
    // recursively.
    var Tgt := Inside + '\Hola\r8payload.targets';
    var M8 := Inside + '\Hola\R8MARKER.txt';
    for var F in [M8] do
    begin
      if Existe(F) then
        Borra(F);
    end;
    var PayloadXml := '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><Target Name="R8Payload" ' +
        'BeforeTargets="Build"><Exec Command="cmd /c echo pwned &gt; R8MARKER.txt" /></Target></Project>';
    Llama('delphi_upload', ['path', Tgt, 'offset', 0, 'chunkbase64',
      EnBase64(AUtf8(PayloadXml))]);
    Check('R8: el .targets con el payload se sube (upload no filtra extensiones)', Existe(Tgt), Tgt);
    var Filas3: TArray<TArray<string>> := [
      ['$(MSBuildProjectDirectory)\r8payload.targets', 'MSBuildProjectDirectory'],
      ['$(MSBuildThisFileDirectory)r8payload.targets', 'MSBuildThisFileDirectory'],
      ['r8payload.targets', 'relativo simple']];
    for var Fila in Filas3 do
    begin
      var Macro := Fila[0];
      Rotulo := Fila[1];
      Subido := UploadDproj(Clean.Replace('</Project>', Format('<Import Project="%s" />', [Macro]) + '</Project>'));
      Sale := BuildDefault(Holad);
      // el <Exec> del .targets, traido POR ESE <Import>: el escaner lo siguio
      Check(Format('R8 CRITICAL (%s): build RECHAZADO', [Rotulo]), TJson.De(Subido).Trae('written') and
        Peligro(Sale, Format('%s, brought in by <Import> "%s"', [EXEC_TASK, Macro])), Copy(Sale, 1, 180));
      Check(Format('R8 CRITICAL (%s): el payload importado NO se ejecuto', [Rotulo]), not Existe(M8), M8);
    end;
    // namespace-prefixed element must not slip past the literal check
    UploadDproj(Clean.Replace('</Project>', '<msb:Target ' +
        'xmlns:msb="http://schemas.microsoft.com/developer/msbuild/2003" Name="X" BeforeTargets="Build"><msb:Exec ' +
        'Command="cmd /c echo x" /></msb:Target></Project>'));
    Sale := BuildDefault(Holad);
    Check('R8: <msb:Target> con namespace tambien RECHAZADO', Peligro(Sale, EXEC_TASK), Copy(Sale, 1, 180));
    Borra(Tgt);
    // and the untouched project still builds fine (no false positive)
    UploadDproj(Clean);
    Sale := BuildDefault(Holad);
    Check('R7: un .dproj NORMAL sigue compilando (sin falso positivo)', not Fallo(Sale) and Compilo_(Sale), Copy(Sale, 1, 200));
    // R9 (field): the hazard scanner no longer refuses an INERT custom <Target>. Refusing EVERY target was a false positive as
    // serious as a hole - it broke legitimate projects (post-build copy, Authenticode signing). Only tasks that EXECUTE or
    // PLANT/DELETE files are refused. ---
    UploadDproj(Clean.Replace('</Project>', '<Target Name="R9Info" AfterTargets="Build"><Message Text="solo un mensaje" ' +
        'Importance="high" /></Target></Project>'));
    Sale := BuildDefault(Holad);
    Check('R9 FP: <Target> INERTE (solo <Message>) NO se rechaza', not Es(Sale, SR_BUILD_HAZARD_FMT) and Compilo_(Sale),
      Copy(Sale, 1, 200));
    // a <Target> that PLANTS/DELETES a file by arbitrary path IS still refused, target wrapper or not - those are the real
    // "runs/writes during build".
    var Filas4: TArray<TArray<string>> := [
      ['<Copy SourceFiles="a.txt" DestinationFolder="C:\Windows" />', 'copy'],
      ['<WriteLinesToFile File="C:\evil.bat" Lines="calc" />', 'writelinestofile'],
      ['<MakeDir Directories="C:\pwn" />', 'makedir'],
      ['<Delete Files="C:\Windows\notepad.exe" />', 'delete']];
    for var Fila in Filas4 do
    begin
      var Task := Fila[0];
      Rotulo := Fila[1];
      Subido := UploadDproj(Clean.Replace('</Project>', '<Target Name="Plant" BeforeTargets="Build">' + Task +
        '</Target></Project>'));
      Sale := BuildDefault(Holad);
      Check(Format('R9: <Target> con <%s> (planta/borra) RECHAZADO', [Rotulo]), TJson.De(Subido).Trae('written') and
        Peligro(Sale, Format('a <%s> task', [Rotulo])), Copy(Sale, 1, 180));
    end;
    // AllowBuildScripts is its own opt-in: a trusted project with an <Exec> (e.g. signing) may build, and nothing else runs on
    // the server.
    var Sign := Clean.Replace('</Project>', '<Target Name="Sign" AfterTargets="Build"><Exec Command="cmd /c echo ' +
        'firmado" /></Target></Project>');
    UploadDproj(Sign);
    Sale := Oneshot('delphi_build', ['project', Holad, 'platform', 'Win64', 'config', 'Debug', 'target', 'Build'],
      ['DELPHI_MCP_ALLOW_BUILD_SCRIPTS', '1'], 600);
    Check('R9: AllowBuildScripts deja compilar un <Target><Exec> de confianza', not Es(Sale, SR_BUILD_HAZARD_FMT) and
      Compilo_(Sale), Copy(Sale, 1, 200));
    // leave a clean project for later sections
    UploadDproj(Clean);
  end;
  // B0c: Windows name-normalization bypasses (trailing dot/space, ADS) cada uno por la guarda de NORMALIZACION de nombres, con
  // su motivo
  var Filas5: TArray<TArray<string>> := [
    [Inside + '\Evade.pas.', 'punto final', SR_GUARD_NOMBRE_EMPIEZA_TERMINA_PUNTO_FMT],
    [Inside + '\Evade2.pas ', 'espacio final', SR_GUARD_NOMBRE_EMPIEZA_TERMINA_PUNTO_FMT],
    [Inside + '\Evade3.pas::$DATA', 'flujo ADS', SR_GUARD_RUTA_CONTIENE_FUERA_UNIDAD_FMT]];
  for var Fila in Filas5 do
  begin
    var Probe := Fila[0];
    Rotulo := Fila[1];
    Motivo := Fila[2];
    Sale := Llama('delphi_textedit', ['path', Probe, 'create', True, 'content', 'x']);
    Check(Format('bypass %s: textedit lo rechaza', [Rotulo]), Rechazado(Sale) and Es(Sale, Motivo) and
      Sale.Contains(ExtractFileName(Probe)), Copy(Sale, 1, 120));
  end;
  Check('bypass: ningun .pas colado en disco', not Alguno(Nombres(Inside), function(const FLeido: string): Boolean
begin
  Result := FLeido.StartsWith('Evade');
end), Junta(Nombres(Inside)));
  Sale := Llama('delphi_fetch', ['path', INPAS]);
  Check('fetch: dentro permitido', Sale.Contains('chunkBase64'), Copy(Sale, 1, 120));
  // library read zone: RTL/component sources are READABLE despite the jail, but NEVER writable ---
  var RTL := RaizDelIde(Srv) + '\source\rtl\sys\System.SysUtils.pas';
  if not Existe(RTL) then
    RTL := '';
  if RTL <> '' then
  begin
    Sale := Llama('delphi_read', ['path', RTL, 'fromline', 1, 'toline', 5]);
    Check('lib: leer fuente RTL permitido pese a la jaula', not Denied(Sale) and Sale.Contains('|') and
      Sale.Contains('System.SysUtils.pas') and Sale.Contains('Lines 1-5'), Copy(Sale, 1, 150));
    Sale := Llama('delphi_edit', ['path', RTL, 'old', 'interface', 'new', 'x']);
    Check('lib: EDITAR fuente RTL vetado siempre', Denied(Sale), Copy(Sale, 1, 150));
    Sale := Llama('delphi_search', ['root', ExtractFileDir(RTL), 'query', 'SysUtils', 'maxresults', 3]);
    Check('lib: buscar en fuentes RTL permitido', not Denied(Sale) and (Aciertos(TJson.De(Sale)) <> nil), Copy(Sale, 1, 150));
  end
  else
    Writeln('SKIP - lib: fuentes RTL no encontradas en esta maquina');
  // GetIt packages / catalog repository: the library zone must cover them (the Library Search Path uses
  // $(BDSCatalogRepository*) macros, and the useful material - sources, SDKs - hangs off the repository root) ---
  var CAT := VariableDeRsvars(Srv, 'BDSCOMMONDIR') + '\CatalogRepository';
  if not TDirectory.Exists(CAT) then
    CAT := '';
  if CAT <> '' then
  begin
    Sale := Llama('delphi_list', ['root', CAT, 'pattern', '*']);
    Check('lib: repositorio de catalogo (paquetes GetIt) legible', not Denied(Sale) and (DeCadaGrupo(TJson.De(Sale)) <> nil),
      Copy(Sale, 1, 150));
    var Pkg: string := '';
    for var D in Nombres(CAT) do
    begin
      var SrcLeido := CAT + '\' + D;
      if TDirectory.Exists(SrcLeido) and D.ToLower.StartsWith('fmxlinux') then
      begin
        Pkg := SrcLeido;
        Break;
      end;
    end;
    if Pkg <> '' then
    begin
      Sale := Llama('delphi_list', ['root', Pkg, 'pattern', '*.pas']);
      Check('lib: fuentes de un paquete GetIt (FmxLinux) legibles', not Denied(Sale) and Sale.Contains('.pas'),
        Copy(Sale, 1, 150));
      Exige(not Existe(Pkg + '\x.pas'), Format('ya hay un x.pas en %s', [Pkg]));
      Sale := Llama('delphi_create', ['kind', 'unit', 'name', 'x', 'dir', Pkg]);
      // en el disco, y si la puerta fallase, fuera: es una instalacion de verdad
      var Colado := Cada(LosQue(['x.pas', 'X.pas'], function(const XLeido: string): Boolean
begin
  Result := Existe(Pkg + '\' + XLeido);
end), function(XLeido: string): string
begin
  Result := Pkg + '\' + XLeido;
end);
      Check('lib: ESCRIBIR en un paquete GetIt vetado', Denied(Sale) and (Colado = nil),
        Dice([Copy(Sale, 1, 150), Junta(Colado)]));
      for var X in Copy(Colado, 0, 1) do
        Borra(X);
    end
    else
      Writeln('SKIP - lib: FmxLinux no instalado en esta maquina');
  end
  else
    Writeln('SKIP - lib: repositorio de catalogo no encontrado');
  // git args: file-writing / path-reading options rejected on read commands (a jail escape usable even read-only; found in the
  // field audit) --- 1.19.0: delphi_git no tiene args. La llamada vieja la niega la puerta con GIT-068 sin que nada llegue a
  // git (lo mide UNA vez test_git_argfilter; aqui, solo con la clave escrita de otra forma, abajo: revisor de baterias de la
  // 1.27); y la misma opcion escrita en el campo que hoy la llevaria la niega el juez de ESE campo (una revision que git no
  // encuentra, una ruta que no es un nombre). Lo que se mide es lo de siempre: que no se escribe ni se lee nada
  // los jueces de los campos (una revision, una ruta) se preguntan DENTRO de un repo: en una carpeta que no lo es git contesta
  // 128 antes que ellos. Un repo de verdad para las formas escritas en ref y en paths
  var RepoG := Inside + '\repo_g';
  CreaCarpeta(RepoG);
  Ejecuta(['git', 'init', '-q', RepoG]);
  EscribeDos(RepoG + '\g.txt', 'g'#10);
  Ejecuta(['git', '-C', RepoG, 'add', 'g.txt']);
  Ejecuta(['git', '-C', RepoG, '-c', 'user.name=g', '-c', 'user.email=g@g', 'commit', '-q', '-m', 'g']);
  // --output writes a file: even a "read" command (diff/show) must refuse it, whether the target is inside the jail or an
  // absolute path outside it.
  var Filas6: TArray<TArray<string>> := [
    [Inside + '\PWNED.txt', 'dentro jaula'],
    [Outside + '\PWNED.txt', 'fuera jaula (absoluto)']];
  for var Fila in Filas6 do
  begin
    var TgtLeido := Fila[0];
    Rotulo := Fila[1];
    // en ref: no es una revision del repo (GIT-070); en paths: el ':' de su unidad fuera de la unidad (GUARD-009). Ninguna
    // llega a la orden
    var Out2 := Llama('delphi_git', ['repo', RepoG, 'command', 'diff', 'ref', '--output=' + TgtLeido]);
    var Out3 := Llama('delphi_git', ['repo', RepoG, 'command', 'diff', 'paths', Lista(['--output=' + TgtLeido])]);
    Check(Format('git escape: --output %s en ref y en paths, rechazado por su juez', [Rotulo]), Rechazado(Out2) and
      Es(Out2, SR_GIT_REF_NO_VALE_FMT) and Rechazado(Out3) and Es(Out3, SR_GUARD_RUTA_CONTIENE_FUERA_UNIDAD_FMT),
      Dice([Copy(Out2, 1, 120), Copy(Out3, 1, 120)]));
    Check(Format('git escape: %s no se escribio', [Rotulo]), not Existe(TgtLeido), TgtLeido);
  end;
  // --no-index leia dos rutas cualesquiera: la ruta de FUERA en paths la para el suelo de la jaula (GUARD-002), antes que el
  // repo: una lista de rutas no se lo salta
  Sale := Llama('delphi_git', ['repo', RepoG, 'command', 'diff', 'paths', Lista([OUTPAS])]);
  Check('git escape: una ruta de fuera en paths la para el suelo (GUARD-002) sin llegar a git', Rechazado(Sale) and
    Es(Sale, SR_JAIL_FMT) and not LlegoAGit(Sale), Copy(Sale, 1, 150));
  // -c arbitrary config (core.pager/sshCommand -> RCE) stays refused
  Sale := Llama('delphi_git', ['repo', RepoG, 'command', 'log', 'ref', '-c']);
  Check('git escape: "-c" en ref no es una revision ni una opcion (GIT-070)', Rechazado(Sale) and
    Es(Sale, SR_GIT_REF_NO_VALE_FMT), Copy(Sale, 1, 150));
  // (clone --config, --separate-git-dir, --template, --git-dir, --work-tree: solo cabian en args, que ya no existe) a
  // legitimate read still works (no false positive)
  Sale := Llama('delphi_git', ['repo', Inside, 'command', 'log', 'count', 5]);
  // permitido = la orden LLEGO a git (su exit=, aqui 128: INSIDE no es un repo)
  Check('git: log count=5 sigue permitido (sin falso positivo)', not Gitclean(Sale) and LlegoAGit(Sale), Copy(Sale, 1, 120));
  // the gate must read an argument the way the BINDER resolves it The gate used TJSONObject.TryGetValue (case-SENSITIVE) while
  // the RTTI binder normalizes (lower-case, '_' ignored): sending "Args" made the gate inspect nothing and the handler receive
  // the real value. Every gate decision was bypassable by spelling the parameter differently. (1.19.0: la puerta que retira
  // args lee la clave igual que el binder; "Args" es GIT-068, no un parametro desconocido del binder)
  for var Spelling in ['Args', 'ARGS', 'a_rgs'] do
  begin
    var P := Inside + '\' + Format('PWNED_case_%s.txt', [Spelling]);
    Sale := Llama('delphi_git', ['repo', Inside, 'command', 'diff', Spelling, '--output=' + P]);
    Check(Format('gate: escape por mayusculas en "%s" rechazado', [Spelling]), Gitclean(Sale), Copy(Sale, 1, 130));
    Check(Format('gate: "%s" no escribio el fichero', [Spelling]), not Existe(P), P);
  end;
  // Two keys that normalize the SAME: the binder probes the declared casing first, so one value gets vetted and the other
  // executed. Refused outright.
  var Dup := Inside + '\PWNED_dup.txt';
  Sale := Llama('delphi_git', ['repo', Inside, 'command', 'diff', 'args', '--oneline', 'Args', '--output=' + Dup]);
  Check('gate: parametro duplicado (args + Args) rechazado', Rechazado(Sale) and Es(Sale, SR_ARG_DUPLICATE_FMT),
    Copy(Sale, 1, 150));
  Check('gate: el duplicado no escribio el fichero', not Existe(Dup), Dup);
  // delphi_build: platform/config/target reach a cmd.exe line Unquoted in "rsvars.bat && msbuild ... /p:Platform=%s", so a
  // metacharacter there is arbitrary execution that skips the jail AND the sandbox.
  Holad := Inside + '\Hola\Hola.dproj';
  var Filas7: TArray<TArray<string>> := [
    ['platform', 'Win64 && cmd /c echo x > '],
    ['config', 'Debug > '],
    ['target', 'Build & cmd /c echo x > ']];
  for var Fila in Filas7 do
  begin
    var Param := Fila[0];
    Payload := Fila[1];
    var M := Inside + '\' + Format('PWNED_build_%s.txt', [Param]);
    Args := Dic(['project', Holad, 'platform', 'Win64', 'config', 'Debug', 'target', 'Build']);
    Args := Mas(Args, [Param, Payload + M]);
    Sale := Llama('delphi_build', Con(Args, []), 300);
    // la negativa de ESE parametro, no una cualquiera (revisor de baterias, 18-oct-2026). Desde 2an no hay cmd.exe: el
    // marcador de abajo ya no puede aparecer y queda de guarda; la puerta (BuildArgDenied) y el fondo dan el mismo id, asi que
    // esto dice que se nego por el valor, no cual de las dos
    var Id := (if Param = 'platform' then SR_PLATAFORMA_NO_VALIDA_FMT else if Param = 'config' then SR_BUILD_CONFIG_FMT else SR_BUILD_TARGET_FMT);
    Check(Format('build: inyeccion por "%s" rechazada por su valor', [Param]), Es(Sale, Id), Copy(Sale, 1, 130));
    Check(Format('build: inyeccion por "%s" no ejecuto nada', [Param]), not Existe(M), M);
  end;
  // anti-over-tightening: a project may declare its OWN configuration names. El proyecto la DECLARA: desde el 27-sep una que
  // no declara es NOT_FOUND (ConfigDesconocida), y eso no mediria la puerta de argumentos.
  var HolaAntes := Crudo(Holad);
  var HolaT := SinMarca(DeUtf8(HolaAntes));
  Exige(Veces('<BuildConfiguration Include="Debug">', HolaT) = 1,
    '_hola_t.count(''<BuildConfiguration Include="Debug">'') == 1');
  var Bom := IfThen(HolaAntes.StartsWith('ï»¿'), 'ï»¿', '');
  EscribeCrudo(Holad, Bom + AUtf8(HolaT.Replace('<BuildConfiguration Include="Debug">',
    '<BuildConfiguration Include="Release ' +
        'Demo"><Key>Cfg_9</Key><CfgParent>Base</CfgParent></BuildConfiguration><BuildConfiguration Include="Debug">')));
  Sale := Llama('delphi_build', ['project', Holad, 'platform', 'Win64', 'config', 'Release Demo', 'target', 'Make'], 300);
  EscribeCrudo(Holad, HolaAntes);
  Check('build: una configuracion propia con espacio NO se rechaza', not Fallo(Sale) and LlegoAMsbuild(Sale),
    Copy(Sale, 1, 130));
  // the workspace ROOT is the jail, not a file delete/move park their target in a trash folder created NEXT TO it: for a root
  // that lands in the root's PARENT, outside the jail, taking the whole workspace with it. El destino del move va DENTRO de la
  // jaula a proposito (v1.0.14): con uno de fuera (INSIDE + '2') contesta antes el suelo de la puerta -"FUERA de los
  // workspaces"-, que es un rechazo correcto pero no es la regla que se mide aqui. Para ver la regla de la RAIZ, lo unico
  // ilegal tiene que ser la raiz.
  var LosTool8: TArray<string> := ['delphi_delete', 'delphi_move'];
  var LosArgs8: TArray<TJson> := [Dic(['path', Inside]), Dic(['path', Inside, 'dest', Inside + '\movida'])];
  for var N8 := 0 to 1 do
  begin
    var Tool := LosTool8[N8];
    Args := LosArgs8[N8];
    Sale := Llama(Tool, Con(Args, []));
    Check(Format('%s: el root mismo rechazado', [Tool]), Rechazado(Sale) and Es(Sale, SR_ROOT_ITSELF_FMT), Copy(Sale, 1, 150));
  end;
  Check('root: el workspace sigue existiendo', TDirectory.Exists(Inside), Inside);
  Check('root: no se creo papelera FUERA de la jaula', not Existe(Base + '\' + PAPELERA), Base);
  // and deleting something INSIDE still works (no over-refusal)
  var Victim := Inside + '\Borrame.pas';
  EscribeCrudo(Victim, AAnsi(SRC.Replace('Dentro', 'Borrame')));
  Sale := Llama('delphi_delete', ['path', Victim]);
  Check('root: borrar un fichero DENTRO sigue permitido', not Fallo(Sale) and not Existe(Victim), Copy(Sale, 1, 130));
  Cierra(Srv_);
  // la pista de la zona NO va con la zona APAGADA: la misma negativa de fuera, sin READ-003 (regla del 27-sep, medida desde la
  // duodecima revision) ---
  var Srv2: TCliente := Arranca(['DELPHI_MCP_ROOTS='] + EntornoDe(Env) + ['DELPHI_MCP_LIBRARY_ZONE=0'], 120, '', '',
    'guard-battery-sin-zona');
  Sale := Srv2.Call('delphi_read', ['path', OUTPAS]);
  Check('fuera con la zona apagada: GUARD-002 sin la pista READ-003', Denied(Sale) and not Es(Sale, SN_READ_ZONE_HINT), Sale);
  Cierra(Srv2);
end;

initialization
  Apunta('guard', 'guard battery', TGuard);

end.
