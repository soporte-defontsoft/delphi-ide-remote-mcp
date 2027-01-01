unit Bat.GitIgnorado1193;

{ add de un fichero IGNORADO (1.19.3; encontrado el 15-oct midiendo los
  consejos de git que reporto Hermes). La magia :(literal,icase) de H10 (1.19.2)
  cambio lo que dice git: con :(literal), "The following paths are ignored by one
  of your .gitignore files: x.log"; con icase, "fatal: pathspec
  ':(literal,icase)x.log' did not match any files" y no anade nada: el agente
  creia que el fichero no existia. Ahora, si add falla, el servidor pregunta a
  git check-ignore (respeta core.ignorecase y nombra la regla) y lo dice
  (GIT-078). Una regla de fuera del repo (core.excludesFile) es de la casa del
  servidor: se dice de donde es, sin su ruta.

    I1 add ["x.log"]: GIT-078 con la regla y su sitio (.gitignore line 1) (ROJO)
    I2 add ["X.LOG"] (otra mayuscula): GIT-078 lo nombra igual (ROJO)
    I3 add ["logs/y.txt"] (carpeta ignorada): GIT-078 con la regla "logs/" (ROJO)
    I4 add ["w.tmp"] (regla en .git/info/exclude): GIT-078 la nombra, relativa; git
       da su fuente ABSOLUTA y entrecomillada (barras invertidas del --git-dir),
       y la lee LeeRutaDeGit (ROJO)
    I5 add ["g.glob"] (regla en core.excludesFile, fuera): GIT-078 sin la ruta (ROJO)
    I6 add ["c01.txt", "x.log"]: GIT-078 nombra x.log y no c01.txt (ROJO)
    I7 add ["café/z.tmp2"] (regla en café/.gitignore): GIT-078 la nombra con su
       acento. Antes de core.quotePath=false (test_git_acentos_1193) git la daba
       "caf\303\251/.gitignore" y la leia LeeRutaDeGit; ahora llega tal cual (ROJO)
    C1 control: add de uno que no existe: fallo, sin GIT-078
    C2 control: add de un rastreado que casa con un patron: bien, sin GIT-078

  De tests\python\test_git_ignorado_1193.py. }

interface

implementation

uses
  System.SysUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TGitIgnorado1193 = class(TPrueba)
  strict private
    Repo_: string;
    function Git(const Kw: array of const): string;
    procedure Guarda(const Nombre: string; const Datos: string);
    function Nota(const ElTexto: string): string;
  public
    procedure Mide; override;
  end;

function TGitIgnorado1193.Git(const Kw: array of const): string;
begin
  Result := Llama('delphi_git', Une(Kw, ['repo', Repo_]), 120);
end;

procedure TGitIgnorado1193.Guarda(const Nombre: string; const Datos: string);
begin
  EscribeCrudo(Repo_ + '\' + Nombre, Datos);
end;

{ La linea de GIT-078, o '' si no esta. }
function TGitIgnorado1193.Nota(const ElTexto: string): string;
begin
  Result := Primero(Lineas(ElTexto), function(const L: string): Boolean
begin
  Result := Es(L, SN_GIT_ADD_IGNORADO_FMT);
end);
end;

procedure TGitIgnorado1193.Mide;
begin
  Repo_ := Jaula + '\repo';
  var Fuera := Base + '\fuera';
  CreaCarpeta(Repo_ + '\logs');
  CreaCarpeta(Repo_ + '\café');
  CreaCarpeta(Fuera);
  var Excl := Fuera + '\excl-global.txt';
  EscribeCrudo(Excl, '*.glob'#10);
  var Global := Fuera + '\gitconfig-global';
  EscribeDos(Global, Format('[core]'#10#9'excludesFile = %s'#10, [Excl.Replace('\', '/')]));
  Arranca(['GIT_CONFIG_GLOBAL=' + Global], 120);
  Guarda('c01.txt', 'base'#13#10);
  Guarda('t.bak', 'rastreado'#13#10);
  Git(['command', 'init']);
  Git(['command', 'config', 'name', 'user.name', 'message', 'Sonda']);
  Git(['command', 'config', 'name', 'user.email', 'message', 'sonda@example.com']);
  Git(['command', 'add', 'paths', Lista(['.'])]);
  Git(['command', 'commit', 'message', 'base']);
  Guarda('.gitignore', 'x.log'#13#10'logs/'#13#10'*.bak'#13#10);
  Git(['command', 'add', 'paths', Lista(['.gitignore'])]);
  Git(['command', 'commit', 'message', 'reglas']);
  EscribeCrudo(Repo_ + '\.git\info\exclude', Crudo(Repo_ + '\.git\info\exclude') + '*.tmp'#10);
  Guarda('x.log', 'x'#13#10);
  Guarda('logs\y.txt', 'y'#13#10);
  Guarda('w.tmp', 'w'#13#10);
  Guarda('g.glob', 'g'#13#10);
  Guarda('café\.gitignore', '*.tmp2'#13#10);
  Guarda('café\z.tmp2', 'z'#13#10);
  var R := Git(['command', 'add', 'paths', Lista(['x.log'])]);
  var N := Nota(R);
  Check('I1 add ["x.log"]: GIT-078 con la regla y su sitio (.gitignore line 1)', Rechazado(R) and N.Contains('x.log') and
    N.Contains('"x.log"') and N.Contains('.gitignore line 1'), Copy(R, 1, 600));
  R := Git(['command', 'add', 'paths', Lista(['X.LOG'])]);
  N := Nota(R);
  Check('I2 add ["X.LOG"] (otra mayuscula): GIT-078 lo nombra igual', Rechazado(R) and N.Contains('X.LOG') and
    N.Contains('.gitignore line 1'), Copy(R, 1, 600));
  R := Git(['command', 'add', 'paths', Lista(['logs/y.txt'])]);
  N := Nota(R);
  Check('I3 add ["logs/y.txt"] (carpeta ignorada): GIT-078 con la regla "logs/"', Rechazado(R) and
    N.Contains('logs/y.txt') and N.Contains('"logs/"') and N.Contains('.gitignore line 2'), Copy(R, 1, 600));
  R := Git(['command', 'add', 'paths', Lista(['w.tmp'])]);
  N := Nota(R);
  // relativa al arbol, exacta: git la da ABSOLUTA y entrecomillada (bajo el --git-dir que fija el servidor), y sin leerla
  // saldria la ruta de la jaula
  Check('I4 add ["w.tmp"] (regla en .git/info/exclude): GIT-078 la nombra, relativa', Rechazado(R) and
    TRegEx.Match(N, 'w\.tmp \(rule "\*\.tmp", \.git/info/exclude line \d+\)').Success and not N.Contains('jail'),
    Copy(R, 1, 600));
  R := Git(['command', 'add', 'paths', Lista(['g.glob'])]);
  N := Nota(R);
  Check('I5 add ["g.glob"] (regla en core.excludesFile, fuera): GIT-078 sin la ruta', Rechazado(R) and
    N.Contains('g.glob') and N.Contains('"*.glob"') and N.Contains('outside this working tree') and
    not R.Contains('excl-global') and not R.Contains('fuera'), Copy(R, 1, 600));
  Guarda('c01.txt', 'cambio'#13#10);
  R := Git(['command', 'add', 'paths', Lista(['c01.txt', 'x.log'])]);
  N := Nota(R);
  Check('I6 add ["c01.txt", "x.log"]: GIT-078 nombra x.log y no c01.txt', Rechazado(R) and N.Contains('x.log') and
    not N.Contains('c01.txt'), Copy(R, 1, 600));
  R := Git(['command', 'add', 'paths', Lista(['café/z.tmp2'])]);
  N := Nota(R);
  Check('I7 add ["café/z.tmp2"] (regla en café/.gitignore): GIT-078 la nombra con su acento', Rechazado(R) and
    N.Contains('café/z.tmp2') and N.Contains('café/.gitignore line 1'), Copy(R, 1, 600));
  R := Git(['command', 'add', 'paths', Lista(['noexiste.txt'])]);
  Check('C1 control: add de uno que no existe: fallo, sin GIT-078', Rechazado(R) and not Es(R, SN_GIT_ADD_IGNORADO_FMT),
    Copy(R, 1, 600));
  Guarda('t.bak', 'cambio'#13#10);
  R := Git(['command', 'add', 'paths', Lista(['t.bak'])]);
  var St := Git(['command', 'status']);
  Check('C2 control: add de un rastreado que casa con un patron: bien, sin GIT-078', not Fallo(R) and
    not Es(R, SN_GIT_ADD_IGNORADO_FMT) and St.Contains('M  t.bak'), Dice([Copy(R, 1, 300), Copy(St, 1, 300)]));
end;

initialization
  Apunta('git_ignorado_1193', 'git: add de un ignorado dice que lo esta y por que regla 1.19.3', TGitIgnorado1193);

end.
