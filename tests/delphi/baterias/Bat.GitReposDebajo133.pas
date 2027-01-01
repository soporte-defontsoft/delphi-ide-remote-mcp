unit Bat.GitReposDebajo133;

{ E2E battery for 1.33 - GIT-082 names the repositories BELOW the folder before suggesting init.

  Measured in the description bench (9-dic-2026, qwen4-35b-a3b-nvfp4, 2 of 3 attempts): asked to commit in
  <root>\Facturas, the model ran status on <root>, got GIT-082 "command=init makes one there" and initialised a
  NEW repository above the one it was looking for. Now GIT-082 lists the folders right below that ARE
  repositories (Mcp.Tools.Git.ReposDebajo: TieneGit, readable, without crossing a link) and says to pass one as
  repo; init/clone only when there is none.

    G1 status on a folder with two repos below: GIT-082 NOT_FOUND, both named (as srvX:, never the real drive),
       repo= the first, and "init would make a NEW repository here"
    G2 ...and nothing was created: the parent still has no .git
    G3 control: a folder with no repo below says init/clone, as before (what already worked)
    G4 a junction to a repo is not listed: it is not crossed

  De tests\python\test_git_repos_debajo_133.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TGitReposDebajo133 = class(TPrueba)
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TGitReposDebajo133.SitioDelExe: string;
begin
  Result := '';
end;

procedure TGitReposDebajo133.Mide;
var
  R: string;
begin
  var Raiz := Base + '\raiz';
  var Padre := Raiz + '\padre';
  var Vacia := Raiz + '\vacia';
  // un repo al que solo se llega por un junction dentro de PADRE
  var Otro := Raiz + '\otro';
  for var D in [Padre + '\Ventas', Padre + '\Almacen', Padre + '\docs', Vacia, Otro] do
    CreaCarpeta(D);
  // los fragmentos SF_ no llevan etiqueta: se reconocen por su texto del catalogo (como E168 de test_resultados)
  var Debajo := TrozoDeFormato(SF_GIT_REPOS_DEBAJO_FMT, 0).Trim;
  var Init := SF_GIT_NO_ES_REPO_INIT.Trim;
  Arranca(['DELPHI_MCP_ROOTS=' + Raiz], 120);
  for var ElRepo in [Padre + '\Ventas', Padre + '\Almacen', Otro] do
  begin
    R := Llama('delphi_git', ['command', 'init', 'repo', ElRepo]);
    Check(Format('preparacion: git init de %s', [ExtractFileName(ElRepo)]), not Fallo(R), Copy(R, 1, 200));
  end;
  Check('preparacion: un junction a un repo dentro de la carpeta padre', Junction(Padre + '\enlace', Otro), '');
  R := Llama('delphi_git', ['command', 'status', 'repo', Padre]);
  // la letra de verdad: no puede salir
  var LaReal := Copy(Padre, 1, 2);
  Check('G1 status en una carpeta con dos repos debajo: GIT-082 los nombra y sugiere repo= el primero',
    Abre(R, SR_GIT_NO_ES_REPO_FMT) and (Resultado(R) = 'NOT_FOUND') and R.Contains(Debajo) and R.Contains('Almacen') and
    R.Contains('Ventas') and R.Contains('repo=') and (R.IndexOf('Almacen') < R.IndexOf('Ventas')) and
    R.Contains('NEW repository here') and not R.Contains(Init), Copy(R, 1, 500));
  Check('G1 ...con las rutas como las ve el agente (srvX:), nunca la letra real',
    R.Contains(Format('srv%s:', [Copy(LaReal, 1, 1).ToLower])) and (FugaDeLetra(R) = nil), Copy(R, 1, 500));
  Check('G2 ...y nada se creo: la carpeta padre sigue sin .git', not Existe(Padre + '\.git'), Junta(Nombres(Padre)));
  Check('G4 el junction a un repo no se nombra (no se cruza)', not R.Contains('enlace'), Copy(R, 1, 500));
  R := Llama('delphi_git', ['command', 'status', 'repo', Vacia]);
  Check('G3 control: una carpeta sin repos debajo dice init/clone, como antes', Abre(R, SR_GIT_NO_ES_REPO_FMT) and
    R.Contains(Init) and R.Contains('not a git repository') and not R.Contains(Debajo), Copy(R, 1, 400));
end;

initialization
  Apunta('git_repos_debajo_133', 'GIT-082 names the repositories below before init 1.33', TGitReposDebajo133);

end.
