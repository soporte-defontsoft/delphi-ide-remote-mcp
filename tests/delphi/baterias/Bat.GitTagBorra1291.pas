unit Bat.GitTagBorra1291;

{ delphi_git tag action=delete (B1 de cierre-final-1-29-1, 11-nov-2026).

  El ritual del 10-nov tuvo que borrar un tag local por consola: delphi_git no tenia como. Ahora borra uno LOCAL que
  ningun remoto tiene - lo dice ls-remote de cada remoto, por la misma puerta del remoto que el ls-remote del agente -;
  uno que un remoto tiene volveria con el siguiente fetch, y borrar en un remoto no lo hace esta tool.

    B1 un tag solo local: se borra (git ya no lo lista) y la respuesta dice a quien pregunto y como reponerlo (GIT-096)
       (ROJO contra 8c3f8a8c: action no iba con tag)
    B2 un tag que el remoto tiene: GIT-094 nombrando el remoto, y el tag sigue
    B3 un tag que no existe: GIT-093
    B4 otra accion: GIT-092
    B5 delete sin name: GIT-091
    B6 ref con delete: no va con el comando (GIT-034)
    B7 un remoto que no contesta (su carpeta ya no esta): GIT-095 y el tag sigue
    B8 reponerlo con el id que dio git ("was ..."): command=tag name=<tag> ref=<id>

  De tests\python\test_git_tag_borra_1291.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TGitTagBorra1291 = class(TPrueba)
  strict private
    Repo_: string;
    function Git(const Args: array of const): string;
    function Fuera(const A: TArray<string>; const Cwd: string): string;
    function Tags: TArray<string>;
  public
    procedure Mide; override;
  end;

function TGitTagBorra1291.Git(const Args: array of const): string;
begin
  Result := Llama('delphi_git', Une(['repo', Repo_], Args));
end;

{ git de la maquina, para montar el escenario (el remoto es una carpeta de la bateria). }
function TGitTagBorra1291.Fuera(const A: TArray<string>; const Cwd: string): string;
begin
  var R := Ejecuta(['git', '-c', 'user.name=t', '-c', 'user.email=t@example.com'] + A, Cwd);
  Result := R.Texto.Trim;
end;

function TGitTagBorra1291.Tags: TArray<string>;
begin
  Result := Palabras(Fuera(['tag'], Repo_));
end;

procedure TGitTagBorra1291.Mide;
begin
  var SRV_ := Base + '\srv';
  Repo_ := Jaula + '\repo';
  var Origen := Jaula + '\origen.git';
  var Roto := Jaula + '\roto.git';
  CreaCarpeta(SRV_);
  CreaCarpeta(Repo_);
  // 127.0.0.1 en la lista de hosts: B7 necesita un remoto de RED que la puerta deje y que no conteste (el puerto 1)
  Arranca(['DELPHI_MCP_GIT_REMOTES=127.0.0.1']);
  Fuera(['init', '-q'], Repo_);
  EscribeDos(Repo_ + '\a.txt', 'a'#10);
  Fuera(['add', 'a.txt'], Repo_);
  Fuera(['commit', '-q', '-m', 'uno'], Repo_);
  Fuera(['clone', '-q', '--bare', Repo_, Origen], Jaula);
  Fuera(['remote', 'add', 'origin', Origen], Repo_);
  Fuera(['tag', 'solo-aqui'], Repo_);
  Fuera(['tag', 'en-remoto'], Repo_);
  Fuera(['push', '-q', 'origin', 'en-remoto'], Repo_);
  Check('preparacion: dos tags locales, uno de ellos en el remoto',
    (Menos(['solo-aqui', 'en-remoto'], Menos(Tags, nil)) = nil) and
    Fuera(['ls-remote', '--tags', Origen], Jaula).Contains('en-remoto'),
    Dice([Junta(Tags), Fuera(['ls-remote', '--tags', Origen], Jaula)]));
  var ID := Fuera(['rev-parse', 'solo-aqui'], Repo_);
  var R := Git(['command', 'tag', 'action', 'delete', 'name', 'solo-aqui']);
  Check('B1 un tag solo local se borra, y la respuesta dice a quien pregunto y como reponerlo (ROJO: action no iba)',
    not MatchStr('solo-aqui', Tags) and Es(R, SN_GIT_TAG_BORRADO_FMT) and R.Contains('origin') and
    R.Contains('name=solo-aqui'), Copy(R, 1, 400));
  var M := TRegEx.Match(R, '\(was ([0-9a-f]+)\)');
  Check('B1b ...con el id de git ("was ...") que es el del tag borrado', M.Success and ID.StartsWith(M.Groups[1].Value),
    Dice([ID, Copy(R, 1, 300)]));
  R := Git(['command', 'tag', 'action', 'delete', 'name', 'en-remoto']);
  Check('B2 un tag que el remoto tiene: GIT-094 nombrando el remoto, y el tag sigue', Abre(R, SR_GIT_TAG_EN_REMOTO_FMT) and
    R.Contains('"origin"') and MatchStr('en-remoto', Tags), Copy(R, 1, 300));
  R := Git(['command', 'tag', 'action', 'delete', 'name', 'no-existe']);
  Check('B3 un tag que no existe: GIT-093', Abre(R, SR_GIT_TAG_NO_ESTA_FMT) and R.Contains('no-existe'), Copy(R, 1, 300));
  R := Git(['command', 'tag', 'action', 'borrar', 'name', 'en-remoto']);
  Check('B4 otra accion: GIT-092 y nada hecho', Abre(R, SR_GIT_TAG_ACCION_FMT) and MatchStr('en-remoto', Tags),
    Copy(R, 1, 300));
  R := Git(['command', 'tag', 'action', 'delete']);
  Check('B5 delete sin name: GIT-091', Abre(R, SR_GIT_TAG_SIN_NOMBRE_FMT) and R.Contains('action=delete'), Copy(R, 1, 300));
  R := Git(['command', 'tag', 'action', 'delete', 'name', 'en-remoto', 'ref', 'HEAD']);
  Check('B6 ref no va con delete', Abre(R, SR_GIT_NO_VA_CON_COMANDO_FMT) and R.Contains('ref') and MatchStr('en-remoto', Tags),
    Copy(R, 1, 300));
  // un segundo remoto de RED que la puerta deja (127.0.0.1 esta en la lista) y que no contesta (el puerto 1, cerrado: falla al
  // momento): no se sabe si lo tiene
  Fuera(['tag', 'otro-solo'], Repo_);
  Fuera(['remote', 'add', 'roto', 'http://127.0.0.1:1/nada.git'], Repo_);
  R := Git(['command', 'tag', 'action', 'delete', 'name', 'otro-solo']);
  Check('B7 un remoto que no contesta: GIT-095 nombrandolo, y el tag sigue', Abre(R, SR_GIT_TAG_REMOTO_NO_CONTESTA_FMT) and
    R.Contains('"roto"') and MatchStr('otro-solo', Tags), Copy(R, 1, 300));
  Fuera(['remote', 'remove', 'roto'], Repo_);
  // ...y uno de CARPETA que ya no esta: lo niega antes la puerta del remoto, con lo que pidio el agente
  CreaCarpeta(Roto);
  Fuera(['remote', 'add', 'roto', Roto], Repo_);
  Borra(Roto);
  R := Git(['command', 'tag', 'action', 'delete', 'name', 'otro-solo']);
  // dice por que pregunta (1.37)
  Check('B7b la carpeta del remoto ya no esta: la puerta del remoto lo niega nombrando "tag action=delete"', Rechazado(R) and
    R.Contains('tag action=delete') and MatchStr('otro-solo', Tags) and
    R.Contains(TrozoDeFormato(SF_GIT_TAG_PREGUNTA_AL_REMOTO, 0)), Copy(R, 1, 700));
  Fuera(['remote', 'remove', 'roto'], Repo_);
  R := Git(['command', 'tag', 'name', 'solo-aqui', 'ref', ID]);
  Check('B8 reponerlo con el id que dio git: command=tag name=solo-aqui ref=<id>', MatchStr('solo-aqui', Tags) and
    (Fuera(['rev-parse', 'solo-aqui'], Repo_) = ID), Dice([Copy(R, 1, 200), Junta(Tags)]));
end;

initialization
  Apunta('git_tag_borra_1291', 'delphi_git tag action=delete (1.29.1, B1)', TGitTagBorra1291);

end.
