unit Bat.R9Concurrency;

{ E2E battery for the R9 field finding: CONCURRENT vault writes must not lose
  data. Several remote agents sharing one knowledge vault is the server's declared
  architecture, so two of them appending to the SAME note at once is normal. Before
  the fix the read->backup->write was not serialized: both read the same base and
  the last save silently erased the other's addition (each still got an "ANADIDO ...
  copia previa" success), and two backups of one note in the same second collided.

  This drives the --http host with a burst of simultaneous POSTs and checks that
  EVERY reported success actually landed on disk.

  De tests\python\test_r9_concurrency.py. }

interface

implementation

uses
  Bat.Ide, System.SysUtils, System.JSON, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  TOKEN = 'conc-token';
  N_ = 16;

type
  TR9Concurrency = class(TPrueba)
  strict private
    Rid: Integer;
    Donde: string;
    Barrier: IBarrera;
    Barrier2: IBarrera;
    Cli: TCliente;
    Cres: TArray<string>;
    Results: TArray<string>;
    procedure W(const Rel: string; const Text: string);
    function Post(const Payload: array of const): string;
    function ToolText(const Body: string): string;
    function CallTool(const Name: string; const Args: array of const): string;
    procedure AppendWorker(I: Integer);
    procedure CreateWorker(I: Integer);
  public
    procedure Mide; override;
  end;

procedure TR9Concurrency.W(const Rel: string; const Text: string);
begin
  var P := Base + '\' + Rel.Replace('/', '\');
  CreaCarpeta(ExtractFileDir(P));
  EscribeCrudo(P, AUtf8(Text));
end;

function TR9Concurrency.Post(const Payload: array of const): string;
begin
  // sin sesion y JSON a secas, como siempre; un 4xx/5xx vuelve como texto
  Result := RespuestaFingida;
  if Result <> '' then
    Exit;
  var R := PostSuelto(Donde, EnJson(Obj(Payload)), TOKEN, '', 'application/json', 60);
  if R.Codigo < 400 then
    Result := R.Cuerpo
  else
    Result := Format('HTTP%d %s', [R.Codigo, Copy(R.Cuerpo, 1, 150)]);
end;

function TR9Concurrency.ToolText(const Body: string): string;
begin
  if TJson.De(Body)['result'].Hay then
    Result := TextoDe(TJson.De(Body))
  else
    Result := Body;
end;

function TR9Concurrency.CallTool(const Name: string; const Args: array of const): string;
begin
  Result := ToolText(Post(['jsonrpc', '2.0', 'id', AtomicIncrement(Rid), 'method', 'tools/call', 'params',
    Obj(['name', Name, 'arguments', Obj(Args)])]));
end;

procedure TR9Concurrency.AppendWorker(I: Integer);
begin
  // release all at once -> maximum overlap
  Barrier.Espera;
  Results[I] := CallTool('vault_append', ['path', 'conc/base.md', 'content', Format('MARK-%.2d linea concurrente', [I])]);
end;

procedure TR9Concurrency.CreateWorker(I: Integer);
begin
  Barrier2.Espera;
  Cres[I] := CallTool('vault_create', ['path', Format('conc/n%.2d.md', [I]), 'content', Format('# nota %.2d'#10#10'contenido'#10, [I])]);
end;

procedure TR9Concurrency.Mide;
var
  T: IHilo;
begin
  // antes 4477 fijo
  var Port := PuertoLibre;
  // writers firing at once
  var Work := OtraCarpeta('r9-work');
  // minimal governance so the bootstrap is happy, plus the note under attack
  W('AGENTS-VAULT.md', '''
    # Reglas

    1. Carga perezosa.

    ''');
  W('MEMORY.md', '''
    # MEMORY

    - nota de concurrencia

    ''');
  W('conc/base.md', '''
    # Concurrencia

    linea base.

    ''');
  // v0.98: o workspace o nada - la bateria define su workspace en un ini junto a una COPIA del exe (nunca junto al de la
  // build) y entra con su token, que es el mismo TOKEN que ya viajaba en las cabeceras.
  EscribeDos(ExtractFileDir(Exe) + '\settings.ini', Format('[Workspace.Bateria]'#10'Token=%s'#10'Roots=%s'#10'VaultPath=%s'#10'VaultReadOnly=0'#10, [TOKEN, Work, Base]));
  var Env := TJSONObject.Create;
  // Loopback ONLY. Listening on every interface makes Windows Firewall pop its "allow this app?" prompt, and it asks once per
  // program PATH - so a battery that runs the exe from a fresh temp folder asks again on every single run. The tests only ever
  // talk to 127.0.0.1, so there is nothing to expose.
  Anade(Env, ['DELPHI_MCP_BIND_IP', '127.0.0.1']);
  Anade(Env, ['DELPHI_MCP_ROOTS', Work]);
  Anade(Env, ['DELPHI_MCP_VAULT_PATH', Base]);
  Anade(Env, ['DELPHI_MCP_VAULT_READONLY', '0']);
  ArrancaHttp(Port, EntornoDe(Env));
  Cli := Cliente(Port, TOKEN);
  Donde := (Cli as THttp).Url;
  Rid := 100;
  // initialize once (HTTP is stateless per POST; this just proves auth works)
  var Init := Post(['jsonrpc', '2.0', 'id', 1, 'method', 'initialize', 'params',
    Obj(['protocolVersion', '2025-06-18', 'capabilities', Obj([]), 'clientInfo', Obj(['name', 'r9conc', 'version', '1'])])]);
  Check('http: initialize con token', Init.Contains('delphi-lsp-mcp-service'), Copy(Init, 1, 150));
  // burst 1: N simultaneous appends to the SAME note
  SetLength(Results, N_);
  Barrier := Barrera(N_);
  var Threads := EnHilos(N_, procedure(I: Integer)
begin
  AppendWorker(I);
end);
  for T in Threads do
    T.Start;
  for T in Threads do
    T.Espera;
  var OkReports := Length(LosQue(Results, function(const R: string): Boolean
begin
  Result := (R <> '') and Abre(R, SK_VAULT_ANADIDO_COPIA_PREVIA_FMT);
end));
  // una colision es una respuesta de error (su etiqueta), no el texto de la RTL en un idioma
  var Collisions := Length(LosQue(Results, function(const R: string): Boolean
begin
  Result := (R <> '') and Fallo(R);
end));
  var Disk := TextoUtf8(Base + '\conc\base.md');
  var OnDisk := Length(LosQue(CadaNumero(0, N_ - 1, function(I: Integer): string
begin
  Result := Format('MARK-%.2d', [I]);
end), function(const M: string): Boolean
begin
  Result := Disk.Contains(M);
end));
  Check(Format('conc-append: los %d writers reportan exito', [N_]), OkReports = N_, Format('%d/%d ANADIDO', [OkReports, N_]));
  // ninguna colision EN UNA RAFAGA QUE OCURRIO: sin respuestas (timeouts, errores HTTP) tampoco se contaba ninguna
  Check('conc-append: NINGUNA colision de backup (mismo segundo)', (Collisions = 0) and (OkReports = N_),
    Format('%d colisiones, %d/%d ANADIDO', [Collisions, OkReports, N_]));
  Check(Format('conc-append: las %d marcas estan EN DISCO (sin perdida silenciosa)', [N_]), OnDisk = N_,
    Dice([N_, Copy(Disk, 1, 400)]));
  Check('conc-append: exitos reportados == marcas en disco (sin falso exito)', OkReports = OnDisk,
    Format('reportados=%d disco=%d', [OkReports, OnDisk]));
  // burst 2: N simultaneous CREATEs of DISTINCT notes
  SetLength(Cres, N_);
  Barrier2 := Barrera(N_);
  var Threads2 := EnHilos(N_, procedure(I: Integer)
begin
  CreateWorker(I);
end);
  for T in Threads2 do
    T.Start;
  for T in Threads2 do
    T.Espera;
  var Created := Length(LosQue(CadaNumero(0, N_ - 1, function(I: Integer): string
begin
  Result := Base + Format('\conc\n%.2d.md', [I]);
end), function(const F: string): Boolean
begin
  Result := Existe(F);
end));
  var Creport := Length(LosQue(Cres, function(const R: string): Boolean
begin
  Result := (R <> '') and Abre(R, SK_VAULT_CREADA_NOTA_RECUERDA_ENLAZARLA_FMT);
end));
  Check(Format('conc-create: las %d notas distintas existen en disco', [N_]), Created = N_,
    Format('%d/%d creadas', [Created, N_]));
  Check(Format('conc-create: %d exitos reportados (sin choque)', [N_]), Creport = N_, Format('%d/%d CREADA', [Creport, N_]));
  // the empty-note guard still holds under the lock
  var Sale := CallTool('vault_patch', ['path', 'conc/base.md', 'old_text', TextoUtf8(Base + '\conc\base.md'), 'new_text', '']);
  Check('lock: patch que vaciaria la nota sigue RECHAZADO', Rechazado(Sale) and Es(Sale, SR_VAULT_WOULD_EMPTY),
    Copy(Sale, 1, 150));
end;

initialization
  Apunta('r9_concurrency', 'r9 concurrency battery', TR9Concurrency);

end.
