unit Bat.GitPapelera1191;

{ delphi_git no mete lo NUESTRO en el repo del agente (1.19.1; Hermes, 15-oct-2026).

  La papelera (__delphi-patch, con las copias de cada fichero y sus marcas .by) y la
  carpeta temporal vieja (__delphi-temp) viven dentro de las raices, junto a lo que
  se edita. El .gitignore que escribe delphi_create las cubre en la carpeta del
  proyecto, pero no en la raiz de un repo que esta por encima ni en una carpeta de
  units sueltas: medido el 15-oct contra 1bdb4d7, `add paths=["."]` metia en el
  indice app/__delphi-patch/<dia>/U.pas, el before-restore y su .by, y status las
  listaba como sin seguimiento. Desde la 1.19.1 status y add las dejan fuera con el
  mecanismo de git (un pathspec de exclusion con los nombres de su nombrador), sin
  tocar el .gitignore del agente.

    P1 fixture: una edicion por la tool deja su papelera en app/ (sin .gitignore)
    P2 status no lista la papelera ni la temporal
    P3 add paths=["."] mete el fichero editado y NADA de la papelera ni de la temporal
    P4 add paths=["app/__delphi-patch"] (nombrada a proposito) no la mete
    P5 lo demas sigue: un fichero nuevo de verdad entra con add "."

  De tests\python\test_git_papelera_1191.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba;

{$TEXTBLOCK LF}

type
  TGitPapelera1191 = class(TPrueba)
  strict private
    Repo_: string;
    function Git(const A: TArray<string>): string;
    function G(const Kw: array of const): string;
  public
    procedure Mide; override;
  end;

function TGitPapelera1191.Git(const A: TArray<string>): string;
begin
  Result := Ejecuta(['git', '-c', 'user.name=t', '-c', 'user.email=t@t'] + A, Repo_).Texto;
end;

function TGitPapelera1191.G(const Kw: array of const): string;
begin
  Result := Llama('delphi_git', Une(['repo', Repo_], Kw));
end;

procedure TGitPapelera1191.Mide;
begin
  Repo_ := Jaula + '\repo';
  var APP := Repo_ + '\app';
  CreaCarpeta(APP);
  Git(['init', '-q', '-b', 'main']);
  var U := APP + '\UApp.pas';
  EscribeDos(U, '''
    unit UApp;
    interface
    implementation
    end.

    ''');
  Git(['add', '.']);
  Git(['commit', '-qm', 'uno']);
  // la temporal de versiones viejas, con algo dentro
  var Temp := Repo_ + '\' + TEMPORALES;
  CreaCarpeta(Temp);
  EscribeDos(Temp + '\resto.txt', 'x');
  Arranca([], 180);
  var R := Llama('delphi_edit', ['path', U, 'old', 'interface', 'new', 'interface // editado']);
  var Papelera_ := APP + '\' + PAPELERA;
  Check('P1 fixture: la edicion deja su papelera en app/ (sin .gitignore)', TDirectory.Exists(Papelera_) and
    (Debajo(Papelera_) <> nil), Copy(R, 1, 200));
  R := G(['command', 'status']);
  Check('P2 status no lista la papelera ni la temporal', R.StartsWith('exit=0') and not R.Contains(PAPELERA) and
    not R.Contains(TEMPORALES) and R.Contains('UApp.pas'), Copy(R, 1, 400));
  R := G(['command', 'add', 'paths', Lista(['.'])]);
  var Indice := Git(['ls-files', '--cached']);
  Check('P3 add "." mete el fichero editado y nada de la papelera ni de la temporal', R.StartsWith('exit=0') and
    not Indice.Contains(PAPELERA) and not Indice.Contains(TEMPORALES) and
    (Git(['diff', '--cached', '--name-only']).Trim = 'app/UApp.pas'), Copy(R, 1, 200) + ' | ' + Indice);
  R := G(['command', 'add', 'paths', Lista(['app/' + PAPELERA])]);
  Indice := Git(['ls-files', '--cached']);
  // y la respuesta es la de GIT (el pathspec excluido): un add que fallaba por cualquier otra cosa dejaba el indice igual
  // (revisor de baterias, 18-oct-2026)
  Check('P4 la papelera nombrada a proposito tampoco entra', LlegoAGit(R) and not Indice.Contains(PAPELERA), Copy(R, 1, 200) +
    ' | ' + Indice);
  EscribeDos(APP + '\nuevo.txt', 'nuevo');
  R := G(['command', 'add', 'paths', Lista(['.'])]);
  Check('P5 un fichero nuevo de verdad entra con add "."', R.StartsWith('exit=0') and
    Git(['ls-files', '--cached']).Contains('app/nuevo.txt'), Copy(R, 1, 200));
end;

initialization
  Apunta('git_papelera_1191', 'git papelera 1.19.1', TGitPapelera1191);

end.
