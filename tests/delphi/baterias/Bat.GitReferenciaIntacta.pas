unit Bat.GitReferenciaIntacta;

{ Una referencia (ReadOnlyRoots) se lee y NUNCA se escribe, tampoco su .git: las CONSULTAS de delphi_git sobre ella
  dejan su carpeta .git byte a byte como estaba.

  Revisor adversarial del 3-dic-2026: git refresca el indice en segundo plano en una consulta (los bloqueos
  "opcionales") y reescribe .git\index; el servidor no le pasaba --no-optional-locks. Medido contra la 1.30.1 con una
  ReadOnlyRoots de verdad: tras cambiar el mtime de un fichero seguido (mismo contenido), delphi_git status (o diff,
  el primero que llega) reescribia el indice de la referencia. El arreglo son los interruptores del propio git
  (--no-optional-locks para status; diff.autoRefreshIndex=false para el refresco silencioso de diff, que el primero
  no cubre: medido con git 2.53), en EL compositor de la linea (GitLinea, Mcp.Tools.Git), solo donde el repo es una
  referencia.

    G1  cada consulta - status, diff, diff staged, log, show, branch, tag, stash list, worktree list - CONTESTA (no es
        una negativa: una negativa tambien dejaria el .git intacto, por el motivo equivocado) y deja el .git de la
        referencia igual, fichero a fichero; antes de cada una se envejece el stat de un fichero seguido. ROJO contra
        la 1.30.1
    G2  (control) en un repo de la RAIZ, una orden que escribe sigue escribiendo: add + commit crean el commit (los
        interruptores - --no-optional-locks y diff.autoRefreshIndex=false - solo van donde el repo es una referencia)
    G3  (1.31, revisor del paisaje) un worktree ENLAZADO en la raiz cuya carpeta comun es la referencia: status y
        diff contestan y no reescriben su indice (<comun>\worktrees\wt\index, dentro de la referencia). Los
        interruptores se deciden por las carpetas que git toca (FijadoDelRepo: su --git-dir y su arbol), no por la
        que nombra el agente. ROJO contra la 1.31.0 de antes del revisor
    G4  (K1 del 7-dic-2026) una sesion de SOLO LECTURA (--readonly) sobre un repo de la RAIZ: status, diff, diff staged
        y diff name-only CONTESTAN y dejan su .git byte a byte; antes de cada una se envejece el stat de un fichero
        seguido. Mcp.Tools.Git no preguntaba IsReadOnlyNow: status cambiaba el mtime y el sha del indice y name-only
        de un cambio de solo stat contestaba GIT-001 y lo reescribia. ROJO contra la 1.31.0
    G5  (control de K1) con la credencial de ESCRITURA, name-only de un cambio de solo stat en un repo de la raiz
        sigue dando GIT-001: el refresco del indice es del agente y los interruptores no van ahi

  De tests\python\test_git_referencia_intacta.py. }

interface

implementation

uses
  System.SysUtils, System.JSON, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TGitReferenciaIntacta = class(TPrueba)
  strict private
    procedure Git(out ASale1: Integer; out ASale2: string; const Cwd: string; const A: TArray<string>);
    procedure ElRepo(const D: string);
    function Foto(const D: string): TJSONObject;
    procedure Envejece(const D: string);
  public
    procedure Mide; override;
  end;

procedure TGitReferenciaIntacta.Git(out ASale1: Integer; out ASale2: string; const Cwd: string; const A: TArray<string>);
begin
  // el git de la maquina: el andamio, no lo que se mide
  var R := Ejecuta(['git', '-c', 'user.name=t', '-c', 'user.email=t@example.com'] + A, Cwd);
  ASale1 := R.Codigo;
  ASale2 := R.Texto.Trim;
end;

procedure TGitReferenciaIntacta.ElRepo(const D: string);
begin
  CreaCarpeta(D);
  EscribeDos(D + '\U.pas', '''
    unit U;
    interface
    implementation
    end.

    ''');
  var Sobra41: Integer;
  var Sobra42: string;
  Git(Sobra41, Sobra42, D, ['init', '-q', '-b', 'main']);
  var Sobra43: Integer;
  var Sobra44: string;
  Git(Sobra43, Sobra44, D, ['add', '.']);
  var Sobra45: Integer;
  var Sobra46: string;
  Git(Sobra45, Sobra46, D, ['commit', '-qm', 'base']);
  EscribeDos(D + '\V.pas', '''
    unit V;
    interface
    implementation
    end.

    ''');
  var Sobra47: Integer;
  var Sobra48: string;
  Git(Sobra47, Sobra48, D, ['add', '.']);
  var Sobra49: Integer;
  var Sobra50: string;
  Git(Sobra49, Sobra50, D, ['commit', '-qm', 'segundo']);
  var Sobra51: Integer;
  var Sobra52: string;
  Git(Sobra51, Sobra52, D, ['branch', 'otra']);
  var Sobra53: Integer;
  var Sobra54: string;
  Git(Sobra53, Sobra54, D, ['tag', 'v1']);
end;

{ Cada fichero de la carpeta .git con su sha256: lo que hay, y como esta. }
function TGitReferenciaIntacta.Foto(const D: string): TJSONObject;
begin
  var G := D + '\.git';
  var R := TJSONObject.Create;
  for var Ruta in Debajo(G) do
  begin
    var P := Ruta;
    Anade(R, [ExtractRelativePath(G + '\', P), HuellaDe(P)]);
  end;
  Result := R;
end;

procedure TGitReferenciaIntacta.Envejece(const D: string);
begin
  // el mismo contenido, otro mtime: el stat que guarda el indice deja de casar y git quiere refrescarlo
  TFile.SetLastWriteTime(D + '\U.pas', Now + 30 / 86400);
end;

{ Los ficheros que no estan igual en las dos fotos. }
function LoDistinto(AAntes, ADespues: TJSONObject): TArray<string>;
begin
  Result := nil;
  for var P in AAntes do
    if (ADespues.Values[P.JsonString.Value] = nil) or (ADespues.Values[P.JsonString.Value].Value <> P.JsonValue.Value) then
      Result := Result + [P.JsonString.Value];
  for var P in ADespues do
    if AAntes.Values[P.JsonString.Value] = nil then
      Result := Result + [P.JsonString.Value];
end;

procedure TGitReferenciaIntacta.Mide;
var
  Antes: TJSONObject;
  Args: TJson;
  Despues: TJSONObject;
  Etiqueta_: string;
  T: string;
begin
  var Raiz := Base + '\raiz';
  var Propio := Raiz + '\propio';
  var REF := Base + '\referencia';
  CreaCarpeta(Raiz);
  ElRepo(REF);
  ElRepo(Propio);
  // la identidad del repo propio (la del andamio va por -c): el commit de G2 la necesita
  var Sobra37: Integer;
  var Sobra38: string;
  Git(Sobra37, Sobra38, Propio, ['config', 'user.name', 't']);
  var Sobra39: Integer;
  var Sobra40: string;
  Git(Sobra39, Sobra40, Propio, ['config', 'user.email', 't@example.com']);
  var S: TCliente := Arranca(['DELPHI_MCP_ROOTS=' + Raiz, 'DELPHI_MCP_READONLY_ROOTS=' + REF], 120, '', '', 'git-ref');
  var Cambiadas := TJSONObject.Create;
  var Negadas := TJSONObject.Create;
  var LosEtiqueta_1: TArray<string> := ['status', 'diff', 'diff staged', 'log', 'show', 'branch', 'tag', 'stash list',
    'worktree list'];
  var LosArgs1: TArray<TJson> := [Dic(['command', 'status']), Dic(['command', 'diff']),
    Dic(['command', 'diff', 'staged', True]), Dic(['command', 'log']), Dic(['command', 'show', 'ref', 'HEAD']),
    Dic(['command', 'branch']), Dic(['command', 'tag']), Dic(['command', 'stash', 'action', 'list']),
    Dic(['command', 'worktree', 'action', 'list'])];
  for var N1 := 0 to 8 do
  begin
    Etiqueta_ := LosEtiqueta_1[N1];
    Args := LosArgs1[N1];
    Envejece(REF);
    Antes := Foto(REF);
    T := S.Call('delphi_git', Con(Args, ['repo', REF]));
    Despues := Foto(REF);
    if Fallo(T) then
      Anade(Negadas, [Etiqueta_, Copy(T, 1, 160)]);
    if LoDistinto(Antes, Despues) <> nil then
      Anade(Cambiadas, [Etiqueta_, Junta(LoDistinto(Antes, Despues))]);
  end;
  Check('G1 cada consulta de delphi_git en una referencia CONTESTA (no es una negativa)', Negadas.Count = 0, Negadas.ToJSON);
  Check('G1 ...y deja su .git byte a byte como estaba (status, diff, diff staged, log, show, branch, tag, stash list, ' +
      'worktree list). ROJO contra la 1.30.1', Cambiadas.Count = 0, Cambiadas.ToJSON);
  // G2 (control): en un repo de la raiz, lo que escribe sigue escribiendo
  EscribeDos(Propio + '\W.pas', '''
    unit W;
    interface
    implementation
    end.

    ''');
  T := S.Call('delphi_git', ['repo', Propio, 'command', 'add', 'paths', Lista(['W.pas'])]);
  var T2 := S.Call('delphi_git', ['repo', Propio, 'command', 'commit', 'message', 'tercero']);
  var Nada0: Integer;
  var Log: string;
  Git(Nada0, Log, Propio, ['log', '--oneline']);
  Check('G2 (control) en un repo de la raiz add + commit siguen escribiendo: el commit esta', not Fallo(T) and
    not Fallo(T2) and Log.Contains('tercero'), Format('%s | %s | %s', [Copy(T, 1, 120), Copy(T2, 1, 120), Log]));
  // G3: un worktree ENLAZADO en la raiz cuya carpeta comun es la referencia: su indice vive en <comun>\worktrees\wt, DENTRO de
  // la referencia (revisor del paisaje de la 1.31: se preguntaba solo por -C)
  var WT := Raiz + '\wt';
  var C: Integer;
  var O: string;
  Git(C, O, REF, ['worktree', 'add', '-q', WT, 'otra']);
  Check('preparacion G3: un worktree de la referencia en la raiz', (C = 0) and TFile.Exists(WT + '\.git'), O);
  Cambiadas := TJSONObject.Create;
  Negadas := TJSONObject.Create;
  var LosEtiqueta_2: TArray<string> := ['status', 'diff'];
  var LosArgs2: TArray<TJson> := [Dic(['command', 'status']), Dic(['command', 'diff'])];
  for var N2 := 0 to 1 do
  begin
    Etiqueta_ := LosEtiqueta_2[N2];
    Args := LosArgs2[N2];
    Envejece(WT);
    Antes := Foto(REF);
    T := S.Call('delphi_git', Con(Args, ['repo', WT]));
    Despues := Foto(REF);
    if Fallo(T) then
      Anade(Negadas, [Etiqueta_, Copy(T, 1, 160)]);
    if LoDistinto(Antes, Despues) <> nil then
      Anade(Cambiadas, [Etiqueta_, Junta(LoDistinto(Antes, Despues))]);
  end;
  Check('G3 status y diff de un worktree de la raiz cuya comun es una referencia CONTESTAN', Negadas.Count = 0, Negadas.ToJSON);
  Check('G3 ...y no reescriben su indice en la referencia (worktrees\wt\index). ROJO contra la 1.31.0 de antes del revisor',
    Cambiadas.Count = 0, Cambiadas.ToJSON);
  // G5 (control de K1): con la credencial de ESCRITURA el refresco del indice sigue siendo del agente: un cambio de solo stat
  // no sale en name-only (git refresca el indice y no ve diferencias: GIT-001)
  Envejece(Propio);
  T := S.Call('delphi_git', ['repo', Propio, 'command', 'diff', 'format', 'name-only']);
  Check('G5 (control) en escritura, name-only de un cambio de solo stat en un repo de la raiz sigue dando GIT-001',
    Es(T, SN_GIT_DIFF_CLEAN), Copy(T, 1, 200));
  // G4 (K1 del 7-dic-2026): una sesion de SOLO LECTURA tampoco escribe en el .git de un repo de la RAIZ. Mcp.Tools.Git no
  // preguntaba IsReadOnlyNow (InterruptoresDeReferencia solo miraba ReadOnlyRootOf): status cambiaba el mtime y el sha del
  // indice, y diff name-only de un cambio de solo stat contestaba GIT-001 y lo reescribia (medido contra la 1.31.0)
  var RO := Raiz + '\ro';
  ElRepo(RO);
  var SRO: TCliente := Arranca(['DELPHI_MCP_ROOTS=' + Raiz, '--readonly'], 120, '', '', 'git-ref-ro');
  Cambiadas := TJSONObject.Create;
  Negadas := TJSONObject.Create;
  var LosEtiqueta_3: TArray<string> := ['status', 'diff', 'diff staged', 'diff name-only'];
  var LosArgs3: TArray<TJson> := [Dic(['command', 'status']), Dic(['command', 'diff']),
    Dic(['command', 'diff', 'staged', True]), Dic(['command', 'diff', 'format', 'name-only'])];
  for var N3 := 0 to 3 do
  begin
    Etiqueta_ := LosEtiqueta_3[N3];
    Args := LosArgs3[N3];
    Envejece(RO);
    Antes := Foto(RO);
    T := SRO.Call('delphi_git', Con(Args, ['repo', RO]));
    Despues := Foto(RO);
    if Fallo(T) then
      Anade(Negadas, [Etiqueta_, Copy(T, 1, 160)]);
    if LoDistinto(Antes, Despues) <> nil then
      Anade(Cambiadas, [Etiqueta_, Junta(LoDistinto(Antes, Despues))]);
  end;
  Check('G4 en una sesion de solo lectura status, diff, diff staged y name-only de un repo de la raiz CONTESTAN (no es ' +
      'una negativa)', Negadas.Count = 0, Negadas.ToJSON);
  Check('G4 ...y dejan su .git byte a byte como estaba. ROJO contra la 1.31.0', Cambiadas.Count = 0, Cambiadas.ToJSON);
end;

initialization
  Apunta('git_referencia_intacta', 'git: una referencia sale intacta', TGitReferenciaIntacta);

end.
