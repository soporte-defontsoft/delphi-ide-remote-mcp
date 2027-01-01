unit Bat.GitAcentos1193;

{ git y los nombres con ACENTO (1.19.3; medido el 15-oct midiendo el add de un
  ignorado). git entrecomilla en octal todo nombre que no es ASCII
  (core.quotePath, por defecto): "vendor/Caf\303\251.dfm". Dos efectos:

    - el juez de los protegidos (GitReescribeProtegido) leia diff --name-only /
      stash show --name-only y hacia TPath.Combine con la comilla: switch, merge,
      pull y stash pop morian con "SYS-011 Invalid characters in path" en un repo
      con algo protegido dentro, si el cambio tocaba CUALQUIER fichero acentuado
      (falla cerrado: el protegido quedaba intacto, pero la operacion no salia);
    - el agente leia en status, diff y show un nombre que no puede usar como ruta.

  El juez tiene su interruptor: -c core.quotePath=false (en Windows un nombre
  valido no lleva comilla, barra invertida ni controles, asi que git no
  entrecomilla ninguno). Y el juez de protegidos lee cada nombre con LeeRutaDeGit
  (la inversa de las comillas de git), de segunda barrera.

    Q1 status: " M Café.txt" y "?? Ñandú.txt", sin octal (ROJO en produccion)
    Q2 diff paths=["Café.txt"]: la cabecera con el nombre, sin octal (ROJO)
    Q3 show: el stat nombra Café.txt, sin octal (ROJO)
    Q4 ReadOnlyPaths=vendor\Café.dfm, switch b2 que lo cambia: GIT-065 nombrandolo,
       intacto (ROJO: SYS-011)
    Q5 el mismo repo protegido, switch b3 que solo cambia src/Año.txt (no
       protegido): se hace (ROJO: SYS-011)
    Q6 ReadOnlyRoots=vendor, stash pop que devolveria vendor/Café.dfm: GIT-065,
       intacto (ROJO: SYS-011)
    C1 control: un nombre ASCII sale igual que siempre

  Y el CONTENIDO (completo de Opus de la 1.22.1): git escribe su texto en UTF-8 y lo de
  los ficheros tal cual, y el servidor leia todo lo que no era UTF-8 en la pagina de la
  consola: un fuente en la ANSI de la maquina salia en diff y show con cada letra
  cambiada ('año' por 'a±o', 1252 leido en 850). Cada linea, UTF-8 si lo es; si no, la
  ANSI de la maquina, la que leen dcc y el IDE en un fuente sin BOM:
    Q7 diff de un fuente ANSI y uno UTF-8 a la vez: los dos con sus letras (ROJO)
    Q8 show del commit del ANSI con su parche: con sus letras (ROJO)
    C2 control: un diff solo UTF-8 sale como siempre

  De tests\python\test_git_acentos_1193.py. }

interface

implementation

uses
  System.SysUtils, Winapi.Windows, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  OCTAL = '\303';

type
  TGitAcentos1193 = class(TPrueba)
  strict private
    SINConfig: TJson;
    ElRepo: string;
    procedure NuevoRepo(const Nombre: string);
    function LeeUno(const ElRepo: string; const Rel: string): string;
    function EntornoGit: TArray<string>;
    function Arranca_(const RoPaths: string = ''; const RoRoots: string = ''): TCliente;
    procedure GitC(const A: TArray<string>);
    procedure Guarda(const Rel: string; const Txt: string; const Enc: string);
    procedure Git(const A: TArray<string>);
    procedure W(const Rel: string; const Txt: string);
  public
    procedure Mide; override;
  end;

{ main con vendor/Café.dfm, src/Año.txt, Café.txt y uno.txt; b2 cambia Café.dfm; b3 solo src/Año.txt. }
procedure TGitAcentos1193.NuevoRepo(const Nombre: string);
begin
  ElRepo := Jaula + '\' + Nombre;
  CreaCarpeta(ElRepo + '\vendor');
  CreaCarpeta(ElRepo + '\src');
  W('vendor/Café.dfm', 'EN_MAIN'#10);
  W('src/Año.txt', 'ANO_MAIN'#10);
  W('Café.txt', 'base'#10);
  W('uno.txt', 'base'#10);
  Git(['init', '-q', '-b', 'main']);
  Git(['add', '.']);
  Git(['commit', '-qm', 'base']);
  Git(['switch', '-qc', 'b2']);
  W('vendor/Café.dfm', 'DE_B2'#10);
  Git(['commit', '-qam', 'b2']);
  Git(['switch', '-qc', 'b3', 'main']);
  W('src/Año.txt', 'ANO_B3'#10);
  Git(['commit', '-qam', 'b3']);
  Git(['switch', '-q', 'main']);
end;

function TGitAcentos1193.LeeUno(const ElRepo: string; const Rel: string): string;
begin
  Result := TextoUtf8(ElRepo + '\' + Rel.Replace('/', '\')).Trim;
end;

{ El entorno del git con que la bateria monta sus repos: sin config global ni de sistema. }
function TGitAcentos1193.EntornoGit: TArray<string>;
begin
  Result := EntornoDe(Con(SINConfig, []));
end;

function TGitAcentos1193.Arranca_(const RoPaths: string = ''; const RoRoots: string = ''): TCliente;
begin
  var Env := Con(SINConfig, ['DELPHI_MCP_ROOTS', Jaula]);
  if RoPaths <> '' then
    Anade(Env, ['DELPHI_MCP_READONLY_PATHS', RoPaths]);
  if RoRoots <> '' then
    Anade(Env, ['DELPHI_MCP_READONLY_ROOTS', RoRoots]);
  Result := Arranca(['DELPHI_MCP_ROOTS='] + EntornoDe(Env));
end;

procedure TGitAcentos1193.GitC(const A: TArray<string>);
begin
  Git(A);
end;

procedure TGitAcentos1193.Guarda(const Rel: string; const Txt: string; const Enc: string);
begin
  EscribeCrudo(ElRepo + '\' + Rel, Codifica(Format('unit X;'#13#10'%s'#13#10'end.'#13#10, [Txt]), Enc));
end;

procedure TGitAcentos1193.Git(const A: TArray<string>);
begin
  Ejecuta(['git', '-c', 'user.name=t', '-c', 'user.email=t@e.com'] + A, ElRepo, EntornoGit);
end;

procedure TGitAcentos1193.W(const Rel: string; const Txt: string);
begin
  Escribe(ElRepo + '\' + Rel.Replace('/', '\'), Crlf(Txt));
end;

procedure TGitAcentos1193.Mide;
var
  HayAnsi: Boolean;
begin
  // (revisor de baterias, 18-oct-2026) la config GLOBAL del usuario, vacia: un core.quotePath=false en el ~/.gitconfig de la
  // maquina dejaba Q1-Q3 en verde sin el interruptor del servidor
  var Global := Base + '\global.gitconfig';
  EscribeCrudo(Global, '');
  // ...y la de SISTEMA tampoco (GIT_CONFIG_NOSYSTEM): el gitconfig de la instalacion de git puede traer core.quotePath o
  // core.autocrlf, que cambiarian lo que se mide (en el servidor) y los bytes del fixture (en el git de aqui, que monta los
  // repos con la misma config vacia)
  SINConfig := Dic(['GIT_CONFIG_GLOBAL', Global, 'GIT_CONFIG_NOSYSTEM', '1']);
  // Q1-Q3 y C1: lo que ve el agente
  NuevoRepo('ver');
  W('Café.txt', 'cambio'#10);
  W('uno.txt', 'cambio'#10);
  W('Ñandú.txt', 'nuevo'#10);
  var Srv_: TCliente := Arranca_;
  var R := Srv_.Call('delphi_git', ['repo', ElRepo, 'command', 'status']);
  Check('Q1 status: " M Café.txt" y "?? Ñandú.txt", sin octal', R.Contains(' M Café.txt') and R.Contains('?? Ñandú.txt') and
    not R.Contains(OCTAL), Copy(R, 1, 300));
  Check('C1 control: un nombre ASCII sale igual que siempre', R.Contains(' M uno.txt'), Copy(R, 1, 300));
  R := Srv_.Call('delphi_git', ['repo', ElRepo, 'command', 'diff', 'paths', Lista(['Café.txt'])]);
  Check('Q2 diff paths=["Café.txt"]: la cabecera con el nombre, sin octal', R.Contains('a/Café.txt') and
    R.Contains('+cambio') and not R.Contains(OCTAL), Copy(R, 1, 400));
  R := Srv_.Call('delphi_git', ['repo', ElRepo, 'command', 'show', 'ref', 'b3']);
  Check('Q3 show: el stat nombra src/Año.txt, sin octal', R.Contains('src/Año.txt') and not R.Contains(OCTAL), Copy(R, 1, 500));
  // Q4-Q5: un protegido acentuado dentro del repo
  NuevoRepo('protegido');
  Srv_ := Arranca_(ElRepo + '\vendor\Café.dfm');
  R := Srv_.Call('delphi_git', ['repo', ElRepo, 'command', 'switch', 'branch', 'b2']);
  Check('Q4 switch b2 que cambia el protegido vendor/Café.dfm: GIT-065 nombrandolo, intacto', Rechazado(R) and
    Es(R, SR_GIT_REESCRIBE_PROTEGIDO_FMT) and R.Contains('vendor/Café.dfm') and not Es(R, SR_ERROR_FMT) and
    (LeeUno(ElRepo, 'vendor/Café.dfm') = 'EN_MAIN'), Copy(R, 1, 400));
  R := Srv_.Call('delphi_git', ['repo', ElRepo, 'command', 'switch', 'branch', 'b3']);
  // se hace = sin fallo: not rechazado dejaba pasar un INTERNAL o un timeout (revisor de baterias de la 1.27)
  Check('Q5 switch b3 que solo cambia src/Año.txt (no protegido): se hace', not Fallo(R) and
    (LeeUno(ElRepo, 'src/Año.txt') = 'ANO_B3') and (LeeUno(ElRepo, 'vendor/Café.dfm') = 'EN_MAIN'), Copy(R, 1, 400));
  // Q6: stash pop que devolveria un protegido acentuado
  NuevoRepo('pop');
  W('vendor/Café.dfm', 'APARCADO'#10);
  Git(['stash', '-q']);
  Srv_ := Arranca_('', ElRepo + '\vendor');
  R := Srv_.Call('delphi_git', ['repo', ElRepo, 'command', 'stash', 'action', 'pop']);
  Check('Q6 ReadOnlyRoots=vendor, stash pop que devolveria vendor/Café.dfm: GIT-065, intacto', Rechazado(R) and
    Es(R, SR_GIT_REESCRIBE_PROTEGIDO_FMT) and R.Contains('vendor/Café.dfm') and not Es(R, SR_ERROR_FMT) and
    (LeeUno(ElRepo, 'vendor/Café.dfm') = 'EN_MAIN'), Copy(R, 1, 400));
  // Q7, Q8 y C2: el CONTENIDO con acentos, en la ANSI de la maquina y en UTF-8 la de la maquina (mcp_cliente la pregunta a
  // Windows)
  var Ansi_ := Format('cp%d', [Integer(GetACP)]);
  var Antes := 'const S = ''año ñu á'';';
  var Despues := 'const S = ''año ñu á ó'';';
  try
    Codifica(Antes, Ansi_);
    Codifica(Despues, Ansi_);
    HayAnsi := True;
  except
    HayAnsi := False;
  end;
  ElRepo := Jaula + '\contenido';
  CreaCarpeta(ElRepo);
  Guarda('UAnsi.pas', IfThen(HayAnsi, Antes, 'x'), IfThen(HayAnsi, Ansi_, 'ascii'));
  Guarda('UUtf8.pas', 'const T = ''Ñandú '#$D83D#$DE00''';', 'utf-8');
  GitC(['init', '-q', '-b', 'main']);
  GitC(['add', '.']);
  GitC(['commit', '-qm', 'base']);
  Guarda('UAnsi.pas', IfThen(HayAnsi, Despues, 'y'), IfThen(HayAnsi, Ansi_, 'ascii'));
  Guarda('UUtf8.pas', 'const T = ''Ñandú '#$D83D#$DE00' ü'';', 'utf-8');
  Srv_ := Arranca_;
  R := Srv_.Call('delphi_git', ['repo', ElRepo, 'command', 'diff']);
  if HayAnsi then
    Check(Format('Q7 diff de un fuente ANSI (%s) y uno UTF-8 a la vez: los dos con sus letras', [Ansi_]),
      R.Contains('-' + Antes) and R.Contains('+' + Despues) and R.Contains('+const T = ''Ñandú '#$D83D#$DE00' ü'';'),
      Copy(R, 1, 600))
  else
    Writeln(Format('NOTA Q7 y Q8 no se miden: la ANSI de esta maquina (%s) no tiene estas letras', [Ansi_]));
  Check('C2 control: lo UTF-8 del diff sale como siempre', R.Contains('-const T = ''Ñandú '#$D83D#$DE00''';'), Copy(R, 1, 600));
  GitC(['commit', '-qam', 'cambio']);
  R := Srv_.Call('delphi_git', ['repo', ElRepo, 'command', 'show', 'patch', True]);
  if HayAnsi then
    Check('Q8 show del commit con su parche: el ANSI con sus letras', R.Contains('+' + Despues) and
      R.Contains('+const T = ''Ñandú '#$D83D#$DE00' ü'';'), Copy(R, 1, 600));
end;

initialization
  Apunta('git_acentos_1193', 'git: nombres con acento 1.19.3', TGitAcentos1193);

end.
