unit Bat.GitCloneRama129;

{ 1.29 (B9 del revisor del paisaje): la rama de un clone se juzgaba con
  'git -C <primer ancestro que existe> check-ref-format --branch <nombre>'. El
  destino de un clone aun no existe, y la carpeta de encima puede estar dentro de
  un repositorio FUERA de las raices: --branch le pregunta a ESE repo (@(-1) lee
  su reflog). Con '@(-1)' la respuesta del servidor decia si aquel repo tenia una
  rama anterior: un bit de un repo ajeno. Ahora el nombre se juzga como la ref
  entera refs/heads/<nombre>, que git comprueba sin leer ningun repo.

  De tests\python\test_git_clone_rama_129.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  URL = 'https://allowed.example/a.git';

type
  TGitCloneRama129 = class(TPrueba)
  strict private
    function GitFuera(const ElRepo: string; const Args: TArray<string>): TSalida;
    procedure RepoFuera(out ASale1: string; out ASale2: string; const Nombre: string; ConRamaAnterior: Boolean);
    function Clone(const Jaula_: string; const Nombre: string; const Rama: string): string;
  public
    procedure Mide; override;
  end;

{ git a pelo, el del arnes: el repo de FUERA lo monta la bateria, no el servidor. }
function TGitCloneRama129.GitFuera(const ElRepo: string; const Args: TArray<string>): TSalida;
begin
  Result := Ejecuta(['git', '-c', 'user.name=Probe Bot', '-c', 'user.email=probe@example.com', '-C', ElRepo] + Args);
end;

{ Un repo fuera de las raices con una raiz dentro. Con rama anterior, @{-1) resuelve (switch a otra rama y vuelta). }
procedure TGitCloneRama129.RepoFuera(out ASale1: string; out ASale2: string; const Nombre: string; ConRamaAnterior: Boolean);
begin
  var ElRepo := Base + '\' + Nombre;
  CreaCarpeta(ElRepo);
  GitFuera(ElRepo, ['init', '-q', '-b', 'main']);
  EscribeDos(ElRepo + '\a.txt', 'uno'#10);
  GitFuera(ElRepo, ['add', 'a.txt']);
  GitFuera(ElRepo, ['commit', '-q', '-m', 'inicial']);
  if ConRamaAnterior then
  begin
    GitFuera(ElRepo, ['switch', '-q', '-c', 'secreta']);
    GitFuera(ElRepo, ['switch', '-q', 'main']);
  end;
  var Jaula_ := ElRepo + '\jaula';
  CreaCarpeta(Jaula_);
  ASale1 := ElRepo;
  ASale2 := Jaula_;
end;

function TGitCloneRama129.Clone(const Jaula_: string; const Nombre: string; const Rama: string): string;
begin
  Result := Llama('delphi_git', ['repo', Jaula_ + '\' + Nombre, 'command', 'clone', 'message', URL, 'branch', Rama]);
end;

procedure TGitCloneRama129.Mide;
var
  R: string;
  Rama: string;
begin
  var CON: string;
  var JaulaCON: string;
  RepoFuera(CON, JaulaCON, 'fuera-con', True);
  var SIN: string;
  var JaulaSIN: string;
  RepoFuera(SIN, JaulaSIN, 'fuera-sin', False);
  var RFuera := GitFuera(CON, ['rev-parse', '--abbrev-ref', '@{-1}']);
  Check('(control) el repo de fuera SI tiene rama anterior: @{-1} es "secreta"', (RFuera.Codigo = 0) and (RFuera.Texto.Trim = 'secreta'),
    Copy(RFuera.Texto, 1, 200));
  Arranca(['DELPHI_MCP_ROOTS=' + JaulaCON + ';' + JaulaSIN, 'DELPHI_MCP_GIT_REMOTES=allowed.example']);
  var RCon := Clone(JaulaCON, 'c1', '@{-1}');
  var RSin := Clone(JaulaSIN, 'c1', '@{-1}');
  Check('B9: branch=@{-1} se niega como nombre (GIT-071) aunque el repo de FUERA tenga rama anterior',
    Abre(RCon, SR_GIT_NOMBRE_NO_VALE_FMT), Copy(string.Join(' ', Palabras(RCon)), 1, 300));
  Check('...y sin rama anterior, la misma respuesta: el servidor no dice nada del repo de fuera',
    Abre(RSin, SR_GIT_NOMBRE_NO_VALE_FMT), Copy(string.Join(' ', Palabras(RSin)), 1, 300));
  Check('...y la negativa no deja la carpeta del clone', not Existe(JaulaCON + '\c1') and not Existe(JaulaSIN + '\c1'));
  // lo que --branch negaba sigue negado; lo que admitia sigue admitido (git llega a la red y falla en ella)
  for Rama in ['-x', 'a..b', 'x.lock', 'a b', 'rama~1'] do
  begin
    R := Clone(JaulaSIN, 'c2', Rama);
    Check(Format('el nombre %s se sigue negando (GIT-071)', [Repr(Rama)]), Abre(R, SR_GIT_NOMBRE_NO_VALE_FMT),
      Copy(string.Join(' ', Palabras(R)), 1, 240));
  end;
  for Rama in ['main', 'release/1.2', 'rama-' + #241] do
  begin
    R := Clone(JaulaSIN, 'c3', Rama);
    Check(Format('el nombre %s pasa el juez: git llega a la red (el host no existe) y sale con su error', [Repr(Rama)]),
      Abre(R, SR_GIT_EXIT_FMT), Copy(string.Join(' ', Palabras(R)), 1, 240));
  end;
  Cierra(Srv);
end;

initialization
  Apunta('git_clone_rama_129', 'git clone rama 1.29', TGitCloneRama129);

end.
