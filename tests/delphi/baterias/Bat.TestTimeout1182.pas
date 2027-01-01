unit Bat.TestTimeout1182;

{ H3 de Hermes (1.18.2, punto 9): con timeoutms=1 (nobuild) delphi_test
  contestaba exitCode 0 y la nota TEST-008 afirmaba "That is why exitCode comes
  as 1" - un texto fijo que decia un valor que el campo de al lado desmentia. Al
  matar el proceso, su codigo es el del proceso muerto, no un veredicto de los
  tests: la nota ya no afirma ninguno.

    T1 un run cortado por tiempo: result=timeout y timedOut=true (guarda), con
       un test que DUERME mas que el plazo: el exe de la plantilla tarda ~54 ms,
       y con timeoutms=1 el corte dependia de si acababa antes del primer sondeo
       de 50 ms de RunCore (la intermitencia de run_all del 16 y el 23-oct-2026)
    T2 ...y la nota no afirma un exitCode que el campo contradiga (ROJO en
       produccion: "comes as 1" con exitCode 0)
    T3 un run dado por cortado fue MATADO: su exitCode no es el 0 de uno que
       acabo solo (ROJO hasta la 1.23: con timeoutms=1 el exe de la plantilla
       acababa solo mientras se vaciaba su salida y salia result=timeout con
       exitCode 0, 10 de 10 medidos el 23-oct-2026)

  De tests\python\test_test_timeout_1182.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TTestTimeout1182 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TTestTimeout1182.Mide;
var
  J: TJson;
begin
  var Skip: string := '';
  Arranca(['DELPHI_MCP_ALLOW_TESTS=1'], 600);
  var D := Jaula + '\CortaTests';
  Llama('delphi_create', ['kind', 'project-test', 'name', 'CortaTests', 'dir', D]);
  var Dproj := D + '\CortaTests.dproj';
  var R := Llama('delphi_test', ['command', 'run', 'project', Dproj], 600);
  if not R.Replace(' ', '').Contains('"result":"pass"') then
  begin
    // (revisor de baterias, 18-oct-2026) SIN CHECKS solo sin RAD Studio: con el, un proyecto de test recien creado que no
    // compila o no pasa es ROJO (hoy cambio su plantilla: UsingDelphiRTL, $(DUnitX), los grupos de Debug)
    if R.Contains(SE_BUILD_RAD_STUDIO_INSTALLATION_DISCOVERED) then
      Skip := Format('no hay RAD Studio en esta maquina: %s', [Copy(R, 1, 200)])
    else
      Check('T0 el proyecto de test que crea delphi_create compila y pasa', False, Copy(R, 1, 300));
  end
  else
  begin
    // T3: el exe de la plantilla, rapido, con un plazo que vence antes de que acabe o mientras se vacia su salida: cortado =
    // matado, nunca un 0
    var Vistos: TArray<string> := nil;
    for var X := 0 to 4 do
    begin
      R := Llama('delphi_test', ['command', 'run', 'project', Dproj, 'nobuild', True, 'timeoutms', 1], 120);
      try
        J := TJson.Cargado(R);
      except
        J := TJson.De('{}');
      end;
      Vistos := Vistos + [J['result'].Txt + '|' + J['exitCode'].Txt];
    end;
    // al menos UN corte de los cinco: con los cinco en pass, el all() de los cortados era all([]) y T3 pasaba sin medir nada
    // (revisor de baterias de la 1.27; medido el 23-oct: 10 de 10 cortados con timeoutms=1)
    Check('T3 un run dado por cortado fue matado: su exitCode no es el 0 de uno que acabo solo',
      Todos(Vistos, function(const V: string): Boolean
      begin
        Result := MatchStr(EnDos(V, '|')[0], ['pass', 'timeout']);
      end) and
      Alguno(Vistos, function(const V: string): Boolean
      begin
        Result := V.StartsWith('timeout|');
      end) and
      Todos(Vistos, function(const V: string): Boolean
      begin
        Result := not V.StartsWith('timeout|') or not MatchStr(EnDos(V, '|')[1], ['', '0']);
      end), Junta(Vistos));
    // T1/T2: un test que duerme 8 s y un plazo de 2 s, sin carrera
    var Unidad := LosQue(Nombres(D), function(const F: string): Boolean
begin
  Result := F.ToLower.EndsWith('.pas');
end)[0];
    Unidad := D + '\' + Unidad;
    var Leido := Llama('delphi_read', ['path', Unidad]);
    var ElTexto := string.Join(#10, Cada(LosQue(Lineas(Leido), function(const L: string): Boolean
begin
  Result := TRegEx.Match(L, '\A' + '^\d+\|').Success;
end), function(L: string): string
begin
  Result := EnDos(L, '|')[1];
end));
    var Clase := TRegEx.Match(ElTexto, '\b(\w+)\s*=\s*class\b').Groups[1].Value;
    Llama('delphi_edit', ['path', Unidad, 'adduses', 'Winapi.Windows', 'section', 'implementation']);
    R := Llama('delphi_edit', ['path', Unidad, 'insert', 'metodo', 'inclass', Clase, 'code', '''
      [Test] procedure Duerme;
      begin
        Winapi.Windows.Sleep(8000);
      end;
      ''']);
    Check('fixture: un test que duerme 8 s', Es(R, SK_EDIT_ESCRITO_EN_FMT), Copy(R, 1, 300));
    R := Llama('delphi_build', ['project', Dproj], 600);
    Check('fixture: el proyecto con el test lento compila', R.Replace(' ', '').Contains('"success":true'), Copy(R, 1, 300));
    R := Llama('delphi_test', ['command', 'run', 'project', Dproj, 'nobuild', True, 'timeoutms', 2000], 120);
    try
      J := TJson.Cargado(R);
    except
      J := TJson.De('{}');
    end;
    Check('T1 un run cortado por tiempo: result=timeout y timedOut=true', (J['result'].Txt = 'timeout') and
      J['timedOut'].Si and (J['exitCode'].Num <> 0),
      Copy(R, 1, 600));
    var Nota := J['timeoutNote'];
    var M := TRegEx.Match(Nota.Txt, 'exitCode comes as (\d+)');
    // la nota EXISTE (por su constante): con timeoutNote renombrado, m era None y pasaba siempre
    Check('T2 la nota no afirma un exitCode que el campo contradiga', Es(Nota.Txt, SN_TEST_TIMEOUT_NOTE) and
      (not M.Success or (StrToInt(M.Groups[1].Value) = J['exitCode'].Num)), Dice([J['exitCode'].Txt, Copy(Nota.Txt, 1, 160)]));
  end;
  if Skip <> '' then
    NoMide(Skip);
end;

initialization
  Apunta('test_timeout_1182', 'delphi_test cortado por tiempo 1182 (H3)', TTestTimeout1182);

end.
