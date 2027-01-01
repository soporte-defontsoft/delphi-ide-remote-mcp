unit Bat.GitMayusculas1192;

{ H10 de la 1.19.2 (de H4-01 de Hermes sobre la 1.19.1, "git status contradice a
  stash/diff"; medido el 15-oct): una ruta de "paths" con OTRA MAYUSCULA que la del
  repo daba un limpio falso. Con c01.txt modificado, `status paths=["C01.TXT"]`
  contestaba "## master" y `diff` GIT-001 "NOTHING has changed": RutasDeGit componia
  :(literal)<ruta>, que distingue mayusculas, en un repo con core.ignorecase=true
  sobre un disco que no las distingue. Ahora, cuando GIT dice que el repo no las
  distingue (core.ignorecase), las rutas van con la magia icase (:(literal,icase)),
  medida con git 2.53 en status, diff, add, stash, fichero y carpeta.

    K1 status paths=["C01.TXT"]: " M c01.txt" (ROJO en produccion)
    K2 diff paths=["C01.TXT"]: el cambio de c01.txt, no GIT-001 (ROJO)
    K3 log paths=["C01.TXT"]: el commit que lo creo (ROJO)
    K4 add paths=["C01.TXT"] lo prepara y restore paths=["C01.TXT"] lo deshace (ROJO)
    K5 stash push paths=["SUB"] (la carpeta, en otra mayuscula): aparta Sub/Dos.txt
       (ROJO); y pop lo devuelve
    C1 control: con la mayuscula exacta, status lo ve igual

  De tests\python\test_git_mayusculas_1192.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TGitMayusculas1192 = class(TPrueba)
  strict private
    Repo_: string;
    function Git(const Kw: array of const): string;
  public
    procedure Mide; override;
  end;

function TGitMayusculas1192.Git(const Kw: array of const): string;
begin
  Result := Llama('delphi_git', Une(Kw, ['repo', Repo_]), 120);
end;

procedure TGitMayusculas1192.Mide;
begin
  Repo_ := Jaula + '\repo';
  CreaCarpeta(Repo_ + '\Sub');
  Arranca([], 120);
  EscribeCrudo(Repo_ + '\c01.txt', 'uno'#13#10);
  EscribeCrudo(Repo_ + '\Sub\Dos.txt', 'dos'#13#10);
  Git(['command', 'init']);
  Git(['command', 'config', 'name', 'user.name', 'message', 'Sonda']);
  Git(['command', 'config', 'name', 'user.email', 'message', 'sonda@example.com']);
  Git(['command', 'add', 'paths', Lista(['.'])]);
  Git(['command', 'commit', 'message', 'base']);
  EscribeCrudo(Repo_ + '\c01.txt', 'cambio'#13#10);
  EscribeCrudo(Repo_ + '\Sub\Dos.txt', 'otro'#13#10);
  var R := Git(['command', 'status', 'paths', Lista(['c01.txt'])]);
  Check('C1 control: con la mayuscula exacta, status ve c01.txt', R.Contains(' M c01.txt'), Copy(R, 1, 200));
  R := Git(['command', 'status', 'paths', Lista(['C01.TXT'])]);
  Check('K1 status paths=["C01.TXT"]: " M c01.txt", no un limpio falso', R.Contains(' M c01.txt'), Copy(R, 1, 200));
  R := Git(['command', 'diff', 'paths', Lista(['C01.TXT'])]);
  Check('K2 diff paths=["C01.TXT"]: el cambio, no GIT-001', R.Contains('cambio') and not Es(R, SN_GIT_DIFF_CLEAN),
    Copy(R, 1, 300));
  R := Git(['command', 'log', 'paths', Lista(['C01.TXT'])]);
  Check('K3 log paths=["C01.TXT"]: el commit que lo creo', R.Contains('base'), Copy(R, 1, 200));
  var A := Git(['command', 'add', 'paths', Lista(['C01.TXT'])]);
  var St := Git(['command', 'status']);
  Git(['command', 'restore', 'paths', Lista(['C01.TXT'])]);
  var St2 := Git(['command', 'status']);
  Check('K4 add paths=["C01.TXT"] lo prepara y restore lo deshace', St.Contains('M  c01.txt') and
    St2.Contains(' M c01.txt') and not St2.Contains('M  c01.txt'),
    Dice([Copy(A, 1, 200), Copy(St, 1, 200), Copy(St2, 1, 200)]));
  R := Git(['command', 'stash', 'paths', Lista(['SUB']), 'message', 'carpeta']);
  var Apartado := Crudo(Repo_ + '\Sub\Dos.txt');
  var P := Git(['command', 'stash', 'action', 'pop']);
  Check('K5 stash push paths=["SUB"] aparta Sub/Dos.txt y pop lo devuelve', not Fallo(R) and (Apartado = 'dos'#13#10) and
    (Crudo(Repo_ + '\Sub\Dos.txt') = 'otro'#13#10), Dice([Copy(R, 1, 300), Copy(P, 1, 200)]));
end;

initialization
  Apunta('git_mayusculas_1192', 'git: rutas con otra mayuscula 1.19.2 (H10)', TGitMayusculas1192);

end.
