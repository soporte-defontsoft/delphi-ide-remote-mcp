unit Bat.Ronda16Menores;

{ E2E battery for v1.13.0 - the minors of review round 16 that were left
  "untouched" since 1.7.x, each measured before the fix (4-oct-2026):

    R1  a .delphilsp.json next to a project that is not a JSON object (an
        array, a "settings" that is text, a number) answered SYS-006 INTERNAL
        "Invalid class typecast" in EVERY tool of the engine. Since 1.20.2 the
        IDE's settings file is never read, so it cannot break anything: what is
        measured now is that, with one planted, the engine answers and lints
        with the project's .dproj (review of 18-oct-2026: the old check passed
        whatever ObjetoJson did, nothing opened that file any more)
    R2  delphi_references opened each candidate with AcquireFor, which looks
        for the CANDIDATE's engine: a unit shared by two projects started the
        engine of the other one (the first .dproj naming it) just to warm it,
        and the question went to the usual engine anyway - two engines where
        one was needed. Now the candidate is opened in the engine that is asked
        (TLspSession.AbreEn)
    R3  the settings cache decided by a .dproj, with no IDE settings file at
        the time, stayed valid while the .dproj did not change: a
        <project>.delphilsp.json the IDE writes later was never taken. Since
        1.20.2 the IDE's settings file is never taken at all (the engine runs
        with ours, made from the .dproj: test_json_nuestro_1202), so the one
        that appears later starts no other engine
    R4  delphi_definition kind=declaration chained to the target file with
        AcquireFor too - the twin of R2: a declaration in a shared unit
        started another engine and overwrote the settings of the answer
        with the other one's (an LSP-021 note that was false). Now it asks
        the same engine (review of 1.13.0)

  Measured and NOT reproduced, so no code change: the "two millisecond windows"
  of a transient FILE-036 (0 of 15 hover-then-delete, 0 of 12 with three
  threads hovering on the folder being deleted, 2379 hovers). The git minors
  of that round belong to the git jail.

  De tests\python\test_ronda16_menores.py. }

interface

implementation

uses
  System.SysUtils, Bat.Maquina, Bat.Ide, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TRonda16Menores = class(TPrueba)
  strict private
    function Motores: Integer;
    procedure Proyecto(out ASale1: string; out ASale2: string; const Nombre: string; const Dir: string);
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TRonda16Menores.SitioDelExe: string;
begin
  Result := '';
end;

{ Los motores DelphiLSP vivos de ESTE servidor (hijos de su proceso). }
function TRonda16Menores.Motores: Integer;
begin
  var Sale := Ejecuta(['powershell', '-NoProfile', '-Command',
    Format('(Get-CimInstance Win32_Process -Filter "ParentProcessId=%d and Name=''DelphiLSP.exe''" | Measure-Object).Count',
    [TStdio(Srv).Pid])]).Texto.Trim;
  if SonDigitos(Sale) then
    Result := StrToInt(Sale)
  else
    Result := -1;
end;

procedure TRonda16Menores.Proyecto(out ASale1: string; out ASale2: string; const Nombre: string; const Dir: string);
begin
  Llama('delphi_create', ['kind', 'project-console', 'name', Nombre, 'dir', Dir]);
  ASale1 := Dir + '\' + Nombre + '.dpr';
  ASale2 := Dir + '\' + Nombre + '.dproj';
end;

procedure TRonda16Menores.Mide;
var
  Dpr: string;
  R: string;
begin
  var Appdata := Base + '\appdata';
  CreaCarpeta(Appdata);
  Arranca(['DELPHI_MCP_ROOTS=' + Base, 'LOCALAPPDATA=' + Appdata], 300);
  // R1: un .delphilsp.json que no es un objeto
  var Filas1: TArray<TArray<string>> := [
    ['array', '[]'],
    ['settings_texto', '{"settings": "x"}'],
    ['numero', '42']];
  for var Fila in Filas1 do
  begin
    var Nombre := Fila[0];
    var Cuerpo := Fila[1];
    var Dproj: string;
    Proyecto(Dpr, Dproj, 'P', Base + '\' + 'r1_' + Nombre);
    EscribeDos(ExtractFileDir(Dpr) + '\P.delphilsp.json', Cuerpo);
    R := Llama('delphi_hover', ['path', Dpr, 'line', 0, 'character', 9], 300);
    // y contesta: no vale cualquier otro fallo (un timeout, otro INTERNAL)
    Check(Format('R1 un .delphilsp.json %s no es un INTERNAL: el hover contesta', [Nombre]),
      not Es(R, SR_SYS_TOOL_FAILED_FMT) and not R.Contains('typecast') and not Fallo(R) and (Es(R, SN_LSP_NULL_NOTE) or R.Contains('contents')), Copy(R, 1, 200));
    var D1 := TJson.De(Llama('delphi_diagnostics', ['path', Dpr], 300));
    Check('R1 ...y se linta con el .dproj del proyecto, no con ese json',
      Larga(RutaReal(D1['project'].Txt)).ToLower = Larga(Dproj).ToLower, Copy(D1.Txt, 1, 200));
  end;
  // R2: references no arranca el motor de otro proyecto para calentar un candidato
  var Comun := Base + '\r2\comun';
  CreaCarpeta(Comun);
  EscribeDos(Comun + '\UComun.pas', '''
    unit UComun;
    interface
    procedure Saluda;
    implementation
    procedure Saluda;
    begin
    end;
    end.

    ''');
  // B sale antes al buscar el .dproj de la comun
  var Filas2: TArray<TArray<string>> := [
    ['Z', 'UsoZ'],
    ['B', 'UsoB']];
  for var Fila in Filas2 do
  begin
    var Prj := Fila[0];
    var Uso := Fila[1];
    var D := Base + '\r2\' + Prj;
    var Nada0: string;
    var Dproj: string;
    Proyecto(Nada0, Dproj, 'P' + Prj, D);
    EscribeDos(D + '\' + Uso + '.pas', Format('unit %s;'#10'interface'#10'procedure Llama;'#10'implementation'#10'uses ' +
        'UComun;'#10'procedure Llama;'#10'begin'#10'  Saluda;'#10'end;'#10'end.'#10, [Uso]));
    for var U in [D + '\' + Uso + '.pas', Comun + '\UComun.pas'] do
    begin
      R := Llama('delphi_config', ['command', 'add-unit', 'project', Dproj, 'path', U]);
      Check(Format('R2 preparacion: %s en %s', [ExtractFileName(U), ExtractFileName(Dproj)]), not Fallo(R), Copy(R, 1, 200));
    end;
  end;
  var UsoZ := Base + '\r2\Z\UsoZ.pas';
  Llama('delphi_hover', ['path', UsoZ, 'line', 7, 'character', 4], 300);
  var Antes := Motores;
  // (desde la 1.37 references ve tambien el uso del otro proyecto que lista la comun, y lo juzga su motor: la guarda la mide
  // el rename, que se queda en el nuestro)
  var J := TJson.De(Llama('delphi_rename_symbol', ['path', UsoZ, 'line', 7, 'character', 4, 'newname', 'Hola'], 300));
  Check('R2 rename confirma la llamada y las dos lineas de la comun', (J['occurrences'].Num = 3) and J['applicable'].Si,
    Copy(J.Txt, 1, 300));
  Check(Format('R2 ...sin arrancar el motor del otro proyecto (%d -> %d)', [Antes, Motores]), (Antes >= 1) and
    (Motores = Antes), Dice([Antes, Motores]));
  // R4: declaration va al motor que pregunta, no arranca el de la comun
  Antes := Motores;
  R := Llama('delphi_definition', ['path', UsoZ, 'line', 7, 'character', 4, 'kind', 'declaration'], 300);
  Check('R4 declaration de una rutina de la unidad compartida: la encuentra', R.Contains('UComun') and not Fallo(R),
    Copy(R, 1, 300));
  Check(Format('R4 ...sin arrancar otro motor (%d -> %d) ni una nota LSP-021 falsa', [Antes, Motores]), (Antes >= 1) and
    (Motores = Antes) and not Es(R, SN_LSP_NO_SETTINGS_WARNING), Dice([Antes, Motores, Copy(R, 1, 300)]));
  // la premisa de R2 y R4, DESPUES (un diagnostics arranca un linter): el motor de la comun es el de PB, no el de PZ que
  // pregunta; con el de PZ los mutantes (AcquireFor) no arrancaban ninguno y los dos seguian verdes
  var D2 := TJson.De(Llama('delphi_diagnostics', ['path', Comun + '\UComun.pas'], 300));
  Check('R2/R4 premisa: la comun se sirve con OTRO proyecto (PB), no con el que pregunta (PZ)',
    ExtractFileName(RutaReal(D2['project'].Txt)).ToLower = 'pb.dproj', Copy(D2.Txt, 1, 200));
  // R3: el .delphilsp.json que el IDE escribe DESPUES no se toma (1.20.2: el del IDE no se toma nunca; hasta entonces si, y
  // arrancaba otro motor). Con su propio nombre: los settings fabricados se llaman <proyecto>-<hash>-..., y los tres P de R1
  // casaban con el mismo glob (revision de la 1.13.0); se buscan por el proyecto que nombran, con el lector de mcp_cliente, no
  // por un nombre compuesto a mano
  var Nada3: string;
  Proyecto(Dpr, Nada3, 'PTres', Base + '\r3');
  Llama('delphi_hover', ['path', Dpr, 'line', 0, 'character', 9], 300);
  Antes := Motores;
  var Fab := LosQue([AjustesFabricados(Dpr, Appdata)], function(const F: string): Boolean
begin
  Result := (F <> '');
end);
  Check('R3 preparacion: los settings fabricados de PTres, y solo esos', Length(Fab) = 1, Junta(Fab));
  if Fab <> nil then
  begin
    // el del IDE al lado del proyecto: el mismo motor sigue con los nuestros
    CopiaFichero(Fab[0], Base + '\r3\PTres.delphilsp.json');
    Sleep(1000);
    Llama('delphi_hover', ['path', Dpr, 'line', 0, 'character', 9], 300);
    Check(Format('R3 el del IDE que aparece despues NO se toma: ningun motor mas (%d -> %d)', [Antes, Motores]),
      (Antes >= 1) and (Motores = Antes), Dice([Antes, Motores]));
  end;
  Cierra(Srv);
end;

initialization
  Apunta('ronda16_menores', 'ronda16-menores battery', TRonda16Menores);

end.
