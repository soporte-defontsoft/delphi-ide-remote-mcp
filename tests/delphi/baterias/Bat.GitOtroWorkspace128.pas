unit Bat.GitOtroWorkspace128;

{ El programa del operador vive donde NINGUN agente escribe (C31 de la 1.28: la (8) del revisor de
  correccion de la 1.27). ProgramaFueraDelAgente (Lsp.Guard), el juez de git, msbuild, adb, paclient,
  brcc32 y DelphiLSP.exe tomados del PATH o de una ruta escrita, preguntaba la jaula de ESCRITURA de la
  sesion que llama: un git.exe en una carpeta del PATH dentro de la raiz de OTRO workspace no era "de
  este agente" y se lanzaba - con la cuenta del servicio, y plantado por el agente del otro workspace.
  Sonda INERTE, la de test_git_por_ruta_119: whoami.exe renombrado a git.exe. Si corre, la respuesta
  LLEGA a git (exit=...); el git de verdad no se lanza y se dice GIT-050.

    G1 el agente de B, en cuya raiz esta el git plantado: GIT-050, la sonda no corre (R4 de la 119)
    G2 el agente de A, con OTRA raiz: GIT-050 tambien, la sonda no corre - ROJA contra d3cce37
    G3 testigo: con el git de verdad en el PATH (fuera de toda raiz) A contesta git de verdad: la regla
       no niega git a quien lo tiene donde nadie escribe

  De tests\python\test_git_otro_workspace_128.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TGitOtroWorkspace128 = class(TPrueba)
  strict private
    RaizA: string;
    RaizB: string;
    Repo_: string;
    TA: string;
    TB: string;
    procedure Git(const A: TArray<string>);
    procedure Servidor(out ASale1: TServidorHttp; out ASale2: Integer; const Nombre: string; const Path: string);
    function Cliente(Puerto: Integer; const Token: string; const Agente: string): TCliente;
  public
    procedure Mide; override;
  end;

procedure TGitOtroWorkspace128.Git(const A: TArray<string>);
begin
  Ejecuta(['git'] + A, Repo_);
end;

{ Un servidor HTTP con los dos workspaces y ESE PATH (el del operador: lo hereda el proceso). }
procedure TGitOtroWorkspace128.Servidor(out ASale1: TServidorHttp; out ASale2: Integer; const Nombre: string; const Path: string);
begin
  var Dir := Base + '\' + Nombre;
  var Exe_ := CopiaExe(Dir, []);
  EscribeDos(Dir + '\settings.ini', Format('[Workspace.A]'#10'Token=%s'#10'Roots=%s'#10#10'[Workspace.B]'#10'Token=%s'#10'Roots=%s'#10,
    [TA, RaizA, TB, RaizB]));
  var Puerto := PuertoLibre;
  var Proc := ArrancaHttp(Puerto, ['DELPHI_MCP_BIND_IP=127.0.0.1', 'PATH=' + Path], Exe_);
  ASale1 := Proc;
  ASale2 := Puerto;
end;

function TGitOtroWorkspace128.Cliente(Puerto: Integer; const Token: string; const Agente: string): TCliente;
begin
  var C: TCliente := inherited Cliente(Puerto, Token, 120, Agente);
  Result := C;
end;

procedure TGitOtroWorkspace128.Mide;
begin
  RaizA := Base + '\raiz-a';
  RaizB := Base + '\raiz-b';
  Repo_ := RaizA + '\repo';
  // una carpeta del PATH del servidor DENTRO de la raiz de B
  var BINB := RaizB + '\bin';
  for var D in [Repo_, BINB] do
    CreaCarpeta(D);
  var Whoami := GetEnvironmentVariable('SystemRoot') + '\System32\whoami.exe';
  CopiaFichero(Whoami, BINB + '\git.exe');
  Git(['init', '-q', '-b', 'main']);
  Git(['config', 'user.name', 'Bateria']);
  Git(['config', 'user.email', 'b@x']);
  EscribeDos(Repo_ + '\a.txt', 'uno'#10);
  Git(['add', 'a.txt']);
  Git(['commit', '-q', '-m', 'primero']);
  TA := 'git-otro-ws-a';
  TB := 'git-otro-ws-b';
  var SINGIT := string.Join(';', LosQue(GetEnvironmentVariable('PATH').Split([';']), function(const P: string): Boolean
begin
  Result := (P <> '') and not TFile.Exists(P + '\git.exe');
end));
  var CONGIT := GetEnvironmentVariable('PATH');
  var Proc: TServidorHttp;
  var Puerto: Integer;
  Servidor(Proc, Puerto, 'srv-plantado', BINB + ';' + SINGIT);
  var Rb := Cliente(Puerto, TB, 'agente-b').Call('delphi_git', ['repo', RaizB, 'command', 'status']);
  Check('G1 el agente de B, con el git plantado en su raiz: GIT-050, la sonda no corre', Es(Rb, SR_GIT_NO_HAY_GIT_FMT) and
    not LlegoAGit(Rb), Copy(Rb, 1, 200));
  var Ra := Cliente(Puerto, TA, 'agente-a').Call('delphi_git', ['repo', Repo_, 'command', 'status']);
  Check('G2 el agente de A, con OTRA raiz: el git de la raiz de B tampoco es del operador (GIT-050, la sonda no corre)',
    Es(Ra, SR_GIT_NO_HAY_GIT_FMT) and not LlegoAGit(Ra), Copy(Ra, 1, 200));
  Servidor(Proc, Puerto, 'srv-de-verdad', CONGIT);
  Ra := Cliente(Puerto, TA, 'agente-a').Call('delphi_git', ['repo', Repo_, 'command', 'status']);
  Check('G3 testigo: el git de verdad, fuera de toda raiz, contesta a A', LlegoAGit(Ra) and Ra.Contains('## main') and
    not Fallo(Ra), Copy(Ra, 1, 200));
end;

initialization
  Apunta('git_otro_workspace_128', 'git del operador fuera de toda raiz 1.28 (C31)', TGitOtroWorkspace128);

end.
