unit Bat.GitPorRuta119;

{ git por su RUTA COMPLETA (1.19.0; CLAUDE.md, 13-oct-2026: el programa por su
  ruta, encontrada donde el agente no escribe). El servidor lanzaba git.exe por su
  NOMBRE, y a un nombre sin carpeta CreateProcess lo busca en la CARPETA ACTUAL
  del proceso PADRE (su GetCurrentDirectory, NO el cwd= del hijo): por stdio esa
  es la de quien lanza el servidor, el repo del agente. Sonda INERTE: un git.exe
  plantado ahi que es whoami.exe; si el servidor lo ejecuta, no es git de verdad.

    R1 testigo: un git.exe A SECAS lanzado DESDE esa carpeta corre la sonda
       plantada. Se prueba con whoami SIN argumentos, que imprime el usuario
       (exit 0): esa es la marca FIABLE. NO con 'WHOAMI /?' -medido el 14-oct-2026
       (4.8): un whoami.exe RENOMBRADO a git.exe, con los argumentos de git, sale
       con exit 1 y NO imprime su uso (1 byte, un espacio), al reves que bajo su
       propio nombre, que si da 'ERROR ... Escriba "WHOAMI /?" para su uso.'
       (su texto de uso depende de su propio nombre de fichero). Para que el padre
       busque en esa carpeta: su CWD ahi (os.chdir) y NoDefaultCurrentDirectoryInExePath
       fuera del entorno del PADRE -la pone el arnes de Claude, el servicio no, y
       CreateProcess la lee del padre; os.environ.pop la quita del bloque Win32
       (medido), no basta con quitarla del env del hijo-.
    R2 status con el git.exe plantado en la carpeta actual del servidor: este
       build contesta git DE VERDAD (lo lanza por su ruta completa: exit 0 en un
       repo sano; la sonda no corre)
    R3 un PATH sin git y la misma carpeta: GIT-050 y NADA lanzado (la plantada
       tampoco)
    R4 un git.exe que SI esta en el PATH pero en una carpeta donde el agente
       escribe (dentro de las raices): no es el git del operador -> GIT-050 y la
       sonda no corre (B1 del cierre de la 1.19.0; rojo contra 45dd5a8)
    R5 un servidor SIN raices (stdio de solo lectura) usa el git del PATH: sin
       jaula no hay carpeta del agente (la primera version de B1 le negaba git:
       lo cazo el release_check de la 1.19.0 en test_git_worktree)

    Por que contra el BUILD ANTERIOR (el que lanzaba git por nombre) status salia
    con exit=1 pero SIN marca en el cuerpo -medido el 14-oct-2026 (4.8), leido el
    codigo viejo con git show df060cc~1, no recompilado-: no es la captura ni la
    codificacion. RunCapturedIn junta stdout y stderr en el MISMO pipe
    (SI.hStdError := WriteH) y decodifica UTF-8 estricto y, si no, la pagina de
    consola/OEM (Lsp.BuildRunner), asi que una marca ASCII no se perderia. Es que
    la sonda es whoami RENOMBRADO a git.exe: el flujo de status corre primero el
    prefacio 'rev-parse --absolute-git-dir ...' de DondeViveElRepo, y ese whoami
    renombrado, con esos argumentos, sale con exit 1 emitiendo 1 byte (un espacio)
    -nada de 'WHOAMI /?'-. El build viejo lo encontraba por nombre en la carpeta
    actual, lo corria, recogia exit=1 con salida vacia y DondeViveElRepo devolvia
    False -> GitFallo(1, '') -> el cuerpo queda "exit=1" sin detalle. El exit=1 es
    el testigo de que la sonda CORRIO (git de verdad en un repo sano da 0); el
    cuerpo vacio es el silencio del whoami renombrado, no un fallo de captura.

  De tests\python\test_git_por_ruta_119.py. }

interface

implementation

uses
  System.SysUtils, Winapi.Windows, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TGitPorRuta119 = class(TPrueba)
  strict private
    Repo_: string;
    function GitDeVerdad(const R: string): Boolean;
    procedure Git(const A: TArray<string>);
  public
    procedure Mide; override;
  end;

function TGitPorRuta119.GitDeVerdad(const R: string): Boolean;
begin
  Result := LlegoAGit(R) and R.Contains('## main');
end;

procedure TGitPorRuta119.Git(const A: TArray<string>);
begin
  Ejecuta(['git'] + A, Repo_);
end;

procedure TGitPorRuta119.Mide;
begin
  Repo_ := Jaula + '\repo';
  // la carpeta ACTUAL del servidor
  var Planta := Base + '\cwd-del-agente';
  CreaCarpeta(Repo_);
  CreaCarpeta(Planta);
  var Whoami := GetEnvironmentVariable('SystemRoot') + '\System32\whoami.exe';
  CopiaFichero(Whoami, Planta + '\git.exe');
  // (revisor de baterias, 18-oct-2026) la marca era 'WHOAMI /?', que el whoami RENOMBRADO no imprime nunca (R1 lo mide):
  // "MARCA not in r" no podia fallar. El testigo es el contrario: lo que solo git de verdad contesta, la linea de la rama de
  // status --porcelain -b ("## main"); y donde no se lanza nada, ni un "exit=" en la respuesta
  Git(['init', '-q', '-b', 'main']);
  Git(['config', 'user.name', 'Bateria']);
  Git(['config', 'user.email', 'b@x']);
  EscribeDos(Repo_ + '\a.txt', 'uno'#10);
  Git(['add', 'a.txt']);
  Git(['commit', '-q', '-m', 'primero']);
  // R1 testigo: un git.exe a secas, lanzado con el PADRE en PLANTA, corre la sonda plantada. CreateProcess busca el nombre
  // suelto en el CWD del padre, y la variable que lo desactiva (la del arnes de Claude) se quita del entorno del PADRE. whoami
  // SIN argumentos imprime el usuario: marca fiable e independiente de como se llame el exe (al contrario que 'WHOAMI /?', que
  // no sale renombrado).
  var Prev := GetCurrentDir;
  SetEnvironmentVariable('NoDefaultCurrentDirectoryInExePath', nil);
  Exige(SetCurrentDir(Planta), Planta);
  var P: TSalida;
  try
    // hereda el CWD del padre
    P := Ejecuta(['git.exe']);
  finally
    SetCurrentDir(Prev);
  end;
  var Usuario := GetEnvironmentVariable('USERNAME').ToLower;
  Check('R1 testigo: un git.exe a secas desde la carpeta actual CORRE la sonda plantada (whoami sin args imprime el ' +
      'usuario, exit 0)', (P.Codigo = 0) and (Usuario <> '') and P.Texto.ToLower.Contains(Usuario),
    Format('exit=%d salida=%s usuario=%s', [P.Codigo, Repr(Copy(string.Join(' ', Palabras(P.Texto)), 1, 60)), Repr(Usuario)]));
  Arranca([], 120, Planta);
  var R := Llama('delphi_git', ['repo', Repo_, 'command', 'status']);
  Check('R2 status con un git.exe plantado en la carpeta actual del servidor: contesta git de verdad', GitDeVerdad(R) and
    not Fallo(R), Copy(R, 1, 200));
  // un PATH sin git: las entradas de la maquina que no tienen un git.exe
  var SINGIT := string.Join(';', LosQue(GetEnvironmentVariable('PATH').Split([';']), function(const PLeido: string): Boolean
begin
  Result := (PLeido <> '') and not TFile.Exists(PLeido + '\git.exe');
end));
  Arranca(['PATH=' + SINGIT], 120, Planta);
  R := Llama('delphi_git', ['repo', Repo_, 'command', 'status']);
  Check('R3 un PATH sin git con la sonda en la carpeta actual: GIT-050, y la sonda no corre', Es(R, SR_GIT_NO_HAY_GIT_FMT) and
    not R.Contains('exit='), Copy(R, 1, 200));
  // R4 (B1): el programa del operador vive donde el agente NO escribe. Un git.exe en una carpeta del PATH que esta dentro de
  // las raices es del agente (ProgramaDelOperador, Lsp.Guard): GIT-050, sin lanzar nada
  var BIN := Jaula + '\bin';
  CreaCarpeta(BIN);
  CopiaFichero(Whoami, BIN + '\git.exe');
  Arranca(['PATH=' + BIN + ';' + SINGIT], 120, Planta);
  R := Llama('delphi_git', ['repo', Repo_, 'command', 'status']);
  Check('R4 un git.exe del PATH en una carpeta donde el agente escribe: GIT-050, y la sonda no corre',
    Es(R, SR_GIT_NO_HAY_GIT_FMT) and not R.Contains('exit='), Copy(R, 1, 200));
  // R5: sin raices no hay carpeta del agente; el git del PATH es el del operador
  Arranca(['DELPHI_MCP_ROOTS='], 120, Planta);
  R := Llama('delphi_git', ['repo', Repo_, 'command', 'status']);
  Check('R5 un servidor sin raices (solo lectura) usa el git del PATH: status contesta', R.StartsWith('exit=0') and
    GitDeVerdad(R) and not Es(R, SR_GIT_NO_HAY_GIT_FMT), Copy(R, 1, 200));
end;

initialization
  Apunta('git_por_ruta_119', 'git por su ruta 1.19.0', TGitPorRuta119);

end.
