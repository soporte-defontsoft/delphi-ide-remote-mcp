unit Bat.GitRepoEntero118;

{ Repositorio entero: move/papelera/restore; metadatos siguen cerrados.
  Incluye RepoOf interno y prioridad de proyecto al copiar una referencia.
  Mutantes: ProtegidoDenegado sin permiso de arbol; omitir juez de enlaces;
  RepoOf sin permiso git; CopiaDenegada metadatos antes del proyecto.

  De tests\python\test_git_repo_entero_118.py. }

interface

implementation

uses
  System.SysUtils, Lsp.Papelera, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TGitRepoEntero118 = class(TPrueba)
  strict private
    function Snap(const Root: string): string;
    function ElRepo(const Path: string): string;
  public
    procedure Mide; override;
  end;

function TGitRepoEntero118.Snap(const Root: string): string;
begin
  Result := string.Join(#10, Cada(Debajo(Root), function(F: string): string
    begin
      Result := F.Substring(Length(Root) + 1) + '=' + HuellaDe(F);
    end));
end;

function TGitRepoEntero118.ElRepo(const Path: string): string;
begin
  CreaCarpeta(Path);
  Haz(['git', 'init', '-q', '-b', 'DUMMY-branch', Path]);
  EscribeDos(Path + '\DUMMY.txt', 'DUMMY'#10);
  EscribeDos(Path + '\DUMMY.dproj', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"/>');
  Result := Path;
end;

procedure TGitRepoEntero118.Mide;
var
  Link: string;
begin
  var REF := Base + '\reference';
  var OUT_ := Base + '\DUMMY-outside';
  for var D in [Jaula, REF, OUT_] do
    CreaCarpeta(D);
  var R := ElRepo(Jaula + '\repo');
  var Reference := ElRepo(REF + '\repo');
  var Src := Snap(R);
  var RefBefore := Snap(Reference);
  var Outside := OUT_ + '\metadata';
  CreaCarpeta(Outside);
  EscribeDos(Outside + '\DUMMY.txt', 'DUMMY no tocar');
  var OutsideBefore := Snap(OUT_);
  Arranca(['DELPHI_MCP_READONLY_ROOTS=' + REF], 60);
  var Sale := Llama('delphi_projects', ['root', Jaula]);
  var Repos := TJson.De(Sale)['repos'];
  Check('lector interno HEAD conserva repo y rama', (Length(Repos.Lista) = 1) and
    (Repos.Debe('[0]')['branch'].Txt = 'DUMMY-branch'), Copy(Sale, 1, 400));
  
  var Tool := 'delphi_read';
  Sale := Llama(Tool, ['path', R + '\.git\HEAD']);
  Check(Tool + ' no obtiene permiso del lector interno', Es(Sale, SR_GUARD_GIT_METADATA_FMT), Copy(Sale, 1, 300));
  Check(Tool + ' HEAD intacto', Snap(R) = Src);
  Tool := 'delphi_textedit';
  Sale := Llama(Tool, ['path', R + '\.git\HEAD', 'old', 'ref: refs/heads/DUMMY-branch', 'new', 'DUMMY']);
  Check(Tool + ' no obtiene permiso del lector interno', Es(Sale, SR_GUARD_GIT_METADATA_FMT), Copy(Sale, 1, 300));
  Check(Tool + ' HEAD intacto', Snap(R) = Src);
  var Dest := Jaula + '\moved';
  Sale := Llama('delphi_move', ['path', R, 'dest', Dest]);
  Check('move repo entero permitido', Es(Sale, SK_MOVE_MOVIDO_FMT) and TDirectory.Exists(Dest), Copy(Sale, 1, 350));
  Check('move viaja byte a byte', TDirectory.Exists(Dest) and (Snap(Dest) = Src));
  var Actual := IfThen(TDirectory.Exists(Dest), Dest, R);
  Sale := Llama('delphi_delete', ['path', Actual]);
  Check('repo entero va a papelera', Es(Sale, SK_FILE_BORRADO_PAPELERA_FMT) and not Existe(Actual), Copy(Sale, 1, 350));
  var Copies := Copias(Jaula, ExtractFileName(Actual), CAJON_BORRADOS);
  Check('papelera contiene el repo intacto', (Length(Copies) = 1) and (Snap(Copies[0]) = Src), Junta(Copies));
  if Length(Copies) = 1 then
  begin
    Sale := Llama('delphi_move', ['path', Copies[0], 'dest', Actual]);
    Check('repo se devuelve desde papelera', Es(Sale, SK_MOVE_MOVIDO_FMT) and TDirectory.Exists(Actual), Copy(Sale, 1, 350));
    Check('repo restaurado byte a byte', TDirectory.Exists(Actual) and (Snap(Actual) = Src));
  end
  else
    Check('repo se devuelve desde papelera', False);
  // Arbol sin proyecto: copiar sus metadatos se sigue negando.
  var Plain := Jaula + '\plain';
  CreaCarpeta(Plain + '\.git');
  EscribeDos(Plain + '\.git\DUMMY', 'DUMMY');
  var Before := Snap(Plain);
  var Copied := Jaula + '\copy';
  Sale := Llama('delphi_move', ['path', Plain, 'dest', Copied, 'copy', True]);
  Check('copy del arbol con .git sigue negado', Es(Sale, SR_GUARD_GIT_METADATA_FMT) and not Existe(Copied), Copy(Sale, 1, 300));
  Check('copy no altera fuente', Snap(Plain) = Before);
  for var Nested in [False, True] do
  begin
    var Tree := Jaula + '\' + 'linked-' + BoolToStr(Nested, True);
    CreaCarpeta(Tree);
    if Nested then
    begin
      CreaCarpeta(Tree + '\.git');
      Link := Tree + '\.git\DUMMY';
    end
    else
      Link := Tree + '\.git';
    Check('fixture enlace metadata exterior ' + BoolToStr(Nested, True), Junction(Link, Outside));
    var DestLink := Tree + '-moved';
    Sale := Llama('delphi_move', ['path', Tree, 'dest', DestLink]);
    Check('move niega enlace exterior ' + BoolToStr(Nested, True), Es(Sale, SR_GUARD_GIT_METADATA_FMT) and
      not Existe(DestLink), Copy(Sale, 1, 300));
    Sale := Llama('delphi_delete', ['path', IfThen(TDirectory.Exists(Tree), Tree, DestLink)]);
    Check('delete niega enlace exterior ' + BoolToStr(Nested, True), Es(Sale, SR_GUARD_GIT_METADATA_FMT), Copy(Sale, 1, 300));
    Check('destino exterior intacto ' + BoolToStr(Nested, True), Snap(OUT_) = OutsideBefore);
  end;
  Sale := Llama('delphi_move', ['path', Reference, 'dest', Jaula + '\reference-copy', 'copy', True]);
  // V19 de la 1.23: un repo se copia entero con su git cuando su git esta dentro (era MOVE-004)
  Check('copy del repo de referencia entero: COPIADO con su git', Es(Sale, SK_MOVE_COPIADO_FMT) and
    TFile.Exists(Jaula + '\reference-copy\.git\HEAD'), Copy(Sale, 1, 350));
  Check('referencia intacta', Snap(Reference) = RefBefore);
  Recoge;
  Check('BASE borrada con exe', not Existe(Base));
end;

initialization
  Apunta('git_repo_entero_118', 'git repo entero 118', TGitRepoEntero118);

end.
