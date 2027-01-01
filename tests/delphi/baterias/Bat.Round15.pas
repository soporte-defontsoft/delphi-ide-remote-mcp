unit Bat.Round15;

{ E2E battery for v0.76.0-beta - hermes' release audit, P0 + supplement.

  Two dangers and one wall, all measured by hermes on the live runtime:

    - builds were NOT serialized: Indy serves each request on its own thread and
      two concurrent delphi_build/delphi_test calls entered MSBuild at once,
      colliding DCUs, outputs and .deployproj. Now a global queue: one msbuild
      at a time, and a queued call reports queuedMs + queuedNote.
    - delphi_search had maxresults but no offset: a truncated search was a wall,
      the next page was unreachable. Now offset + hasMore + nextOffset.
    (- TLspSession.Instance could double-create on two first concurrent LSP
      calls; fixed lock-free with CompareExchange - covered by code review, the
      race window is too narrow for a deterministic E2E check.)

    E1  search pagination: pages don't overlap, walk reaches total, tail page ok
    E2  two concurrent builds both succeed and one waited in queue (queuedMs)

  De tests\python\test_round15.py. }

interface

implementation

uses
  System.SysUtils, System.JSON, Bat.Ide, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  TOKEN = 'bateria-workspace';

type
  TRound15 = class(TPrueba)
  strict private
    Cli: TCliente;
    Gate: IBarrera;
    Results: TJSONObject;
    Alicia, Roberto: TCliente;
    procedure Build(const Agent: string; Suya: TCliente; const Proj: TJson);
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TRound15.SitioDelExe: string;
begin
  Result := '';
end;

procedure TRound15.Build(const Agent: string; Suya: TCliente; const Proj: TJson);
begin
  Gate.Espera;
  Anade(Results, [Agent, Suya.Call('delphi_build', ['project', Proj.Copia, 'platform', 'Win64', 'config', 'Debug'])]);
end;

procedure TRound15.Mide;
var
  I: Integer;
begin
  var Port := PuertoLibre;
  // loopback: sin avisos del firewall
  // v0.98: o workspace o nada - la bateria presenta su token
  EscribeDos(Base + '\settings.ini', Format('[Workspace.Bateria]'#10'Token=%s'#10'Roots=%s'#10, [TOKEN, Base]));
  var Proc := ArrancaHttp(Port, ['DELPHI_MCP_ROOTS=' + Base, 'DELPHI_MCP_BIND_IP=127.0.0.1']);
  // un cliente (seguro entre hilos) y una SESION por agente: cada llamada dice con cual habla (sid=). Hasta 420 s por llamada:
  // compilan.
  Cli := Cliente(Port, TOKEN, 420, 'round15');
  var Sid: TCliente := Cli;
  // E1: search pagination
  var Sub := Base + '\srch';
  CreaCarpeta(Sub);
  var Lines: TArray<string> := nil;
  for I := 0 to 9 do
  begin
    Lines := Lines + [Format('  NeedleXyz := %d;', [I])];
    Lines := Lines + ['  Other := 0;'];
  end;
  EscribeDos(Sub + '\many.pas', '''
    unit many;
    interface
    implementation
    procedure X;
    begin

    ''' + string.Join(#10, Lines) + #10'end;'#10'end.'#10);
  var R1 := TJson.Cargado(Sid.Call('delphi_search', ['root', Sub, 'query', 'NeedleXyz', 'maxresults', 3]));
  Check('E1 page 1: total=10 shown=3 hasMore nextOffset=3', (R1['total'].Num = 10) and (R1['shown'].Num = 3) and
    R1['hasMore'].Si and (R1['nextOffset'].Num = 3), R1.Txt);
  var R2 := TJson.Cargado(Sid.Call('delphi_search', ['root', Sub, 'query', 'NeedleXyz', 'maxresults', 3, 'offset', 3]));
  var L1 := Cada(Aciertos(R1), function(const H: TJson): string
begin
  Result := H.Debe('line').Txt;
end);
  var L2 := Cada(Aciertos(R2), function(const H: TJson): string
begin
  Result := H.Debe('line').Txt;
end);
  Check('E1 page 2 continues, no overlap', (R2['offset'].Num = 3) and (L2 <> nil) and
    (Comunes(Menos(L1, nil), Menos(L2, nil)) = nil) and (StrToInt(L2[0]) > StrToInt(L1[High(L1)])),
    Dice([Junta(L1), Junta(L2)]));
  var Seen: TArray<string> := nil;
  var Ofs := 0;
  while True do
  begin
    var Rp := TJson.Cargado(Sid.Call('delphi_search', ['root', Sub, 'query', 'NeedleXyz', 'maxresults', 4, 'offset', Ofs]));
    Seen := Seen + Cada(Aciertos(Rp), function(const H: TJson): string
begin
  Result := H.Debe('line').Txt;
end);
    if not (Rp['hasMore'].Algo) then
      Break;
    Ofs := Rp.Debe('nextOffset').Num;
  end;
  Check('E1 walking pages reaches every hit exactly once', (Length(Seen) = 10) and (Length(Menos(Seen, nil)) = 10),
    Junta(Seen));
  var Rt := TJson.Cargado(Sid.Call('delphi_search', ['root', Sub, 'query', 'NeedleXyz', 'offset', 99]));
  Check('E1 offset past the end: shown 0, hasMore false', (Rt['shown'].Num = 0) and Rt['hasMore'].No, Rt.Txt);
  // E2: concurrent builds are serialized
  for var Name in ['BQa', 'BQb'] do
  begin
    var R := Sid.Call('delphi_create', ['kind', 'project-console', 'name', Name, 'dir', Base]);
    Check(Format('E2 scaffold %s', [Name]), Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), R);
  end;
  var Dprojs := DicDe(['BQa', 'BQb'], function(N: string): string
begin
  Result := Ficheros(Base, N + '.dproj', True)[0];
end);
  // Fatten both projects so each build takes SECONDS, not sub-second: warm builds of the bare scaffold were so fast that OS
  // scheduling skew under load could finish one before the other's request landed - flaky. With ~100k generated lines per
  // project, overlap (and a queue wait well over the 500ms reporting floor) is guaranteed by construction.
  for var N in ['BQa', 'BQb'] do
  begin
    var Dpr := Dprojs.Debe(N).Txt.Substring(0, Length(Dprojs.Debe(N).Txt) - 6) + '.dpr';
    var Folder := ExtractFileDir(Dpr);
    var Body: TArray<string> := [Format('unit Gordo%s;', [N]), 'interface', 'implementation'];
    for I := 0 to 2499 do
      Body := Body + [Format('procedure P%d;', [I]), 'var A: Integer;', 'begin', Format('  A := %d;', [I]),
        '  if A > 0 then A := A - 1;', '  if A < 0 then A := 0;', 'end;'];
    Body := Body + ['end.'];
    EscribeDos(Folder + '\' + Format('Gordo%s.pas', [N]), string.Join(#10, Body) + #10);
    var S := TextoUtf8(Dpr);
    S := StringReplace(S, 'uses', Format('uses'#10'  Gordo%s,', [N]), []);
    Escribe(Dpr, Crlf(S));
  end;
  Results := TJSONObject.Create;
  // sessions OUTSIDE the threads and a barrier right before the call, so both builds truly hit the server together (session
  // setup used to skew the start enough for the fast one to finish first - flaky on a busy box)
  Alicia := OtraSesion(Cli, 'alice');
  Roberto := OtraSesion(Cli, 'bob');
  // sid=None volveria a la ULTIMA sesion del cliente: dos distintas de verdad
  Exige((Alicia as THttp).Sesion <> (Roberto as THttp).Sesion, 'las dos sesiones son la misma');
  Gate := Barrera(2);
  var T1 := EnHilo(procedure
begin
  Build('alice', Alicia, Dprojs.Debe('BQa'));
end);
  var T2 := EnHilo(procedure
begin
  Build('bob', Roberto, Dprojs.Debe('BQb'));
end);
  T1.Start;
  T2.Start;
  T1.Espera(400);
  T2.Espera(400);
  var Ra := TJson.Cargado(Results.GetValue<string>('alice', '{}'));
  var Rb := TJson.Cargado(Results.GetValue<string>('bob', '{}'));
  Check('E2 both concurrent builds succeed', Ra['success'].Si and Rb['success'].Si,
    Dice([Ra['firstError'].Txt, Rb['firstError'].Txt]));
  var Queued := LosQue([Ra.Txt, Rb.Txt], function(const R: string): Boolean
begin
  Result := R.Contains('queuedMs');
end);
  Check('E2 exactly one of them waited in the queue (queuedMs >= 500)', (Length(Queued) = 1) and
    (TJson.De(Queued[0])['queuedMs'].Num >= 500), Dice([Ra['queuedMs'].Txt, Rb['queuedMs'].Txt]));
  Check('E2 the queued one explains itself (queuedNote)', (Queued <> nil) and
    Es(TJson.De(Queued[0])['queuedNote'].Txt, SN_BUILD_QUEUED),
    (if (Queued <> nil) then TJson.De(Queued[0])['queuedNote'].Txt else ''));
end;

initialization
  Apunta('round15', 'round-15 battery', TRound15);

end.
