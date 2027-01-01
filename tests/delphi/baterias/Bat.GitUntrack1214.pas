unit Bat.GitUntrack1214;

{ delphi_git untrack: rm --cached (1.21.4). Quitar del INDICE lo que git sigue sin
  borrarlo del disco: dos .res regenerados por msbuild obligaron a la consola el 14-oct-2026
  y Hermes choco con la falta de rm/reset el 28-sep. Como restore, el arbol de trabajo no
  se toca nunca; --quiet y la nota GIT-081 dicen lo que viene despues.

    U1  untrack paths=[x.res]: exit=0, GIT-081, el fichero sigue en disco y status lo
        da como borrado del indice ('D  x.res')
    U2  commit: el fichero sigue en disco y git lo ve como no seguido ('?? x.res')
    U3  untrack de una carpeta entera (-r): sus ficheros fuera del indice, en disco
    U4  untrack sin paths: GIT-080 (no adivina)
    U5  untrack de un fichero que git no sigue: git lo dice (exit<>0), nada cambia
    U6  untrack de una ruta fuera del repo: rechazada (la de siempre)
    U7  untrack de un comodin: rechazado (un comodin no es un nombre)
    U8  el contenido de los ficheros, byte a byte, de principio a fin

  U1 a U7 son ROJAS contra 1.21.3 (untrack no existia: GIT-034).

  De tests\python\test_git_untrack_1214.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TGitUntrack1214 = class(TPrueba)
  strict private
    RepoT: string;
    function Git(const Args: array of const): string;
    procedure Guarda(const Rel: string; const Datos: string);
    function LeeUno(const Rel: string): string;
  public
    procedure Mide; override;
  end;

function TGitUntrack1214.Git(const Args: array of const): string;
begin
  Result := Llama('delphi_git', Une(['repo', RepoT], Args));
end;

procedure TGitUntrack1214.Guarda(const Rel: string; const Datos: string);
begin
  EscribeCrudo(RepoT + '\' + Rel, Datos);
end;

function TGitUntrack1214.LeeUno(const Rel: string): string;
begin
  Exit(Crudo(RepoT + '\' + Rel));
end;

procedure TGitUntrack1214.Mide;
begin
  RepoT := Base + '\repo';
  CreaCarpeta(RepoT + '\build');
  Arranca(['DELPHI_MCP_ROOTS=' + Base]);
  Git(['command', 'init']);
  Git(['command', 'config', 'name', 'user.name', 'message', 'Probe Bot']);
  Git(['command', 'config', 'name', 'user.email', 'message', 'probe@example.com']);
  var RES := #0#0'res-bytes'#1;
  Guarda('a.txt', 'uno'#10);
  Guarda('x.res', RES);
  Guarda('build/b1.dcu', 'dcu1');
  Guarda('build/b2.dcu', 'dcu2');
  Git(['command', 'add', 'paths', Lista(['.'])]);
  var R := Git(['command', 'commit', 'message', 'inicial']);
  Check('fixture: commit inicial con a.txt, x.res y build/', R.Contains('exit=0'), Copy(R, 1, 150));
  R := Git(['command', 'untrack', 'paths', Lista(['x.res'])]);
  var St := Git(['command', 'status']);
  Check('U1 untrack paths=[x.res]: exit=0 y la nota GIT-081', R.Contains('exit=0') and Es(R, SN_GIT_UNTRACK_SOLO_INDICE),
    Copy(R, 1, 300));
  Check('U1 ...el fichero sigue en disco, byte a byte, y status lo da como borrado del indice', (LeeUno('x.res') = RES) and
    St.Contains('D  x.res'), Copy(St, 1, 200));
  R := Git(['command', 'commit', 'message', 'x.res fuera del indice']);
  St := Git(['command', 'status']);
  Check('U2 commit: x.res sigue en disco y git ya no lo sigue (?? x.res)', R.Contains('exit=0') and
    (LeeUno('x.res') = RES) and St.Contains('?? x.res'), Dice([Copy(R, 1, 100), Copy(St, 1, 200)]));
  R := Git(['command', 'untrack', 'paths', Lista(['build'])]);
  St := Git(['command', 'status']);
  Check('U3 untrack de una carpeta (-r): sus ficheros fuera del indice y en disco', R.Contains('exit=0') and
    St.Contains('D  build/b1.dcu') and St.Contains('D  build/b2.dcu') and (LeeUno('build/b1.dcu') = 'dcu1') and
    (LeeUno('build/b2.dcu') = 'dcu2'), Copy(St, 1, 300));
  Git(['command', 'commit', 'message', 'build fuera']);
  R := Git(['command', 'untrack']);
  Check('U4 untrack sin paths: GIT-080', Rechazado(R) and Es(R, SR_GIT_UNTRACK_NEEDS_PATHS), Copy(R, 1, 200));
  var St0 := Git(['command', 'status']);
  R := Git(['command', 'untrack', 'paths', Lista(['x.res'])]);
  St := Git(['command', 'status']);
  Check('U5 untrack de un fichero que git ya no sigue: git lo dice (exit<>0) y nada cambia', Abre(R, SR_GIT_EXIT_FMT) and
    (St = St0) and (LeeUno('x.res') = RES), Copy(R, 1, 200));
  R := Git(['command', 'untrack', 'paths', Lista(['../fuera.txt'])]);
  Check('U6 untrack de una ruta fuera del repo: rechazada', Rechazado(R) and Es(R, SR_GIT_STASH_RUTA_FMT), Copy(R, 1, 200));
  R := Git(['command', 'untrack', 'paths', Lista(['*.txt'])]);
  Check('U7 untrack de un comodin: rechazado', Rechazado(R) and Es(R, SR_GUARD_COMODIN_FMT), Copy(R, 1, 200));
  Check('U8 a.txt intacto de principio a fin', LeeUno('a.txt') = 'uno'#10);
end;

initialization
  Apunta('git_untrack_1214', 'git untrack 1214', TGitUntrack1214);

end.
