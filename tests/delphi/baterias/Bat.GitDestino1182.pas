unit Bat.GitDestino1182;

{ El DESTINO de delphi_git worktree add no puede CONTENER un lugar protegido
  (1.18.2, 2v). worktree add hace un checkout que escribe el arbol en la carpeta
  nueva; un ReadOnlyPaths que nombra un fichero de DENTRO de esa carpeta se
  escribia (exit 0, el fichero escrito; 3.er emisor de la regla del 2r). Ahora
  ProtegidoDenegado(Destino, True) lo niega ANTES con MOVE-020 y no escribe nada.

    V1 ReadOnlyPaths nombra <wt>\U.dfm: worktree add da MOVE-020 y <wt>\U.dfm NO
       se escribe (ni la carpeta nace con ese fichero)
    V2 el control: sin ese ReadOnlyPaths, worktree add funciona y escribe el arbol
       (si no, V1 no mide nada)

    V3 lo mismo con clone, de un repositorio servido aqui (TWebDeRepo): MOVE-020,
       y ni la carpeta
    V4 su control: sin ese ReadOnlyPaths, clone escribe el arbol

  De tests\python\test_git_destino_1182.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Bat.Web, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TGitDestino1182 = class(TPrueba)
  strict private
    Repo_: string;
    procedure Git(const A: TArray<string>);
    function Arranca(const RoLeido: string = ''): TCliente;
  public
    procedure Mide; override;
  end;

procedure TGitDestino1182.Git(const A: TArray<string>);
begin
  Ejecuta(['git', '-c', 'user.name=t', '-c', 'user.email=t@e.com'] + A, Repo_);
end;

function TGitDestino1182.Arranca(const RoLeido: string = ''): TCliente;
begin
  var Env := Obj(['DELPHI_MCP_ROOTS', Jaula, 'DELPHI_MCP_GIT_REMOTES', '127.0.0.1']);
  if RoLeido <> '' then
    Anade(Env, ['DELPHI_MCP_READONLY_PATHS', RoLeido]);
  Result := inherited Arranca(EntornoDe(Env), 120);
end;

procedure TGitDestino1182.Mide;
begin
  Repo_ := Jaula + '\repo';
  CreaCarpeta(Repo_);
  EscribeDos(Repo_ + '\U.dfm', '''
    object U: TForm
      Caption = 'U'
    end

    ''');
  EscribeDos(Repo_ + '\a.txt', 'a'#10);
  Git(['init', '-q', '-b', 'main']);
  Git(['add', '.']);
  Git(['commit', '-qm', 'base']);
  Git(['switch', '-qc', 'otra']);
  EscribeDos(Repo_ + '\U.dfm', '''
    object U: TForm
      Caption = 'OTRA'
    end

    ''');
  Git(['add', '.']);
  Git(['commit', '-qm', 'otra']);
  Git(['switch', '-q', 'main']);
  // V1: ReadOnlyPaths dentro del destino del worktree
  var WT1 := Jaula + '\wt1';
  var RO := WT1 + '\U.dfm';
  var Srv_: TCliente := Arranca(RO);
  // 1.19.0: sin args; el subcomando va en action
  var R := Srv_.Call('delphi_git', ['repo', Repo_, 'command', 'worktree', 'action', 'add', 'path', WT1, 'ref', 'otra']);
  Check('V1 worktree add cuyo destino CONTIENE un ReadOnlyPaths: MOVE-020 y no escribe el fichero',
    Abre(R, SR_MUDANZA_DESTINO_PROTEGIDO_FMT) and not Existe(RO), Dice([Copy(R, 1, 260), Existe(RO)]));
  // V2: control, sin el ReadOnlyPaths
  var WT2 := Jaula + '\wt2';
  Srv_ := Arranca;
  R := Srv_.Call('delphi_git', ['repo', Repo_, 'command', 'worktree', 'action', 'add', 'path', WT2, 'ref', 'otra']);
  Check('V2 el control: sin ReadOnlyPaths, worktree add escribe el arbol', not Fallo(R) and TFile.Exists(WT2 + '\U.dfm'),
    Copy(R, 1, 260));
  // V3 y V4: clone, la otra orden que escribe un arbol donde se le dice
  var Web := TWebDeRepo.Create(Repo_, Base);
  try
    var CL3 := Jaula + '\cl3';
    Srv_ := Arranca(CL3 + '\U.dfm');
    R := Srv_.Call('delphi_git', ['repo', CL3, 'command', 'clone', 'message', Web.Url]);
    Check('V3 clone cuyo destino CONTIENE un ReadOnlyPaths: MOVE-020 y no escribe nada', Abre(R, SR_MUDANZA_DESTINO_PROTEGIDO_FMT) and
      not Existe(CL3), Dice([Copy(R, 1, 260), Existe(CL3)]));
    var CL4 := Jaula + '\cl4';
    Srv_ := Arranca;
    R := Srv_.Call('delphi_git', ['repo', CL4, 'command', 'clone', 'message', Web.Url]);
    Check('V4 el control: sin ReadOnlyPaths, clone escribe el arbol', not Fallo(R) and TFile.Exists(CL4 + '\U.dfm'), Copy(R, 1, 260));
  finally
    Web.Free;
  end;
end;

initialization
  Apunta('git_destino_1182', 'git destino protegido 1182', TGitDestino1182);

end.
