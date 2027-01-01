unit Bat.DprEntradas1230;

{ Las entradas del uses de un .dpr y sus CreateForm, por UN escritor y UN lector
  (V17-6g de la 1.23).

  Medido en produccion (r1222bj) el 25-oct-2026:
    - add-unit de una unit en una carpeta con apostrofo (David's units) escribia
      in 'David's units\UFicha.pas' sin doblar la comilla: el .dpr no compilaba
      (E2029 + E2052) y la tool decia ADDED;
    - remove-unit de esa entrada leia la ruta hasta la comilla ('David'): dejaba su
      DCCReference en el .dproj y el aviso nombraba "David";
    - con una comilla sin cerrar, el lector de la clausula no veia su ';', y
      reescribirla se llevo el begin y Application.Initialize diciendo REMOVED;
    - un CreateForm partido en dos lineas no se quitaba con su unit.

    D1 add-unit en "David's units": la comilla doblada, y el .dpr compila
    D2 remove-unit de esa: fuera del .dpr Y del .dproj, y el aviso nombra el fichero
    D3 una clausula con una comilla sin cerrar: USES-026, y el .dpr no cambia
    D4 un CreateForm partido en dos lineas se va con su unit, y el .dpr compila
    D5 control: el .dpr de un proyecto nuevo, el de siempre
    D6 remove-unit con el nombre a secas: CFG-036 dice como seguir (Hermes, 1.28.0 previa)

  Rojo contra r1222bj: D1-D4; contra b981920: D6.

  De tests\python\test_dpr_entradas_1230.py. }

interface

implementation

uses
  System.SysUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TDprEntradas1230 = class(TPrueba)
  strict private
    function Cfg(const Kw: array of const): string;
    procedure Guarda(const Ruta: string; const ElTexto: string);
  public
    procedure Mide; override;
  end;

function TDprEntradas1230.Cfg(const Kw: array of const): string;
begin
  Result := Llama('delphi_config', Kw, 300);
end;

procedure TDprEntradas1230.Guarda(const Ruta: string; const ElTexto: string);
begin
  EscribeCrudo(Ruta, 'ï»¿' + AUtf8(ElTexto));
end;

procedure TDprEntradas1230.Mide;
begin
  Arranca([], 300);
  var P := Jaula + '\p';
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'Prj', 'dir', P]);
  var DPR_2 := P + '\Prj.dpr';
  var Dproj := P + '\Prj.dproj';
  var Dpr := TalCual(DPR_2);
  var Original := Dpr;
  Check('D5 control: el .dpr de un proyecto nuevo, el de siempre (su entrada y su CreateForm)',
    Dpr.Contains('UMain in ''UMain.pas'' {FormMain};') and Dpr.Contains('Application.CreateForm(TFormMain, FormMain);'), Dpr);
  // D1, D2
  var DIR := P + '\David''s units';
  Llama('delphi_create', ['kind', 'unit', 'name', 'UFicha', 'dir', DIR]);
  var R := Cfg(['command', 'add-unit', 'project', Dproj, 'path', DIR + '\UFicha.pas']);
  Dpr := TalCual(DPR_2);
  var Err: string;
  var Ok := Construye(Srv, Dproj, Err);
  Check('D1 add-unit en David''s units: la ruta con la comilla doblada, y el .dpr compila',
    Dpr.Contains('UFicha in ''David''''s units\UFicha.pas''') and Ok, Dice([Copy(R, 1, 200), Dpr, Err]));
  R := Cfg(['command', 'remove-unit', 'project', Dproj, 'path', DIR + '\UFicha.pas']);
  // el aviso es el de la unidad quitada con su fichero en disco (CFG-054): un error que citara la ruta tambien traia
  // 'UFicha.pas' (revisor de baterias de la 1.27)
  Check('D2 remove-unit de esa: fuera del .dpr y del .dproj, y el aviso nombra el fichero', Abre(R, SN_UNIT_REMOVED_FMT) and
    not TalCual(DPR_2).Contains('UFicha') and not TalCual(Dproj).Contains('UFicha') and R.Contains('UFicha.pas'),
    Copy(R, 1, 300));
  // D3 desde el .dpr del proyecto nuevo: lo de antes puede haberlo dejado roto
  var Roto := Original.Replace('UMain in ''UMain.pas'' {FormMain};',
    'UMain in ''UMain.pas'' {FormMain},'#13#10'  URota in ''Rota''s.pas'';');
  Exige(Roto <> Original, Original);
  Guarda(DPR_2, Roto);
  R := Cfg(['command', 'remove-unit', 'project', Dproj, 'path', P + '\UMain.pas']);
  Check('D3 una clausula con una comilla sin cerrar: USES-026 y el .dpr no cambia (su begin sigue)', Rechazado(R) and
    Es(R, SR_USES_ENTRADA_ILEGIBLE_FMT) and (TalCual(DPR_2) = Roto), Copy(R, 1, 300));
  Guarda(DPR_2, Original);
  // D4
  Llama('delphi_create', ['kind', 'form-vcl', 'name', 'UFicha2', 'project', DPR_2]);
  Dpr := TalCual(DPR_2);
  var Cf: TArray<TMatch> := nil;
  for var M in TRegEx.Matches(Dpr, 'Application\.CreateForm\((T\w+), (\w+)\);') do
    if M.Groups[1].Value <> 'TFormMain' then
      Cf := Cf + [M];
  if Length(Cf) <> 1 then
    Check('D4 fixture: el form nuevo trae su CreateForm', False, Dpr)
  else
  begin
    Guarda(DPR_2, Dpr.Replace(Cf[0].Value,
      Format('Application.CreateForm(%s,'#13#10'    %s);',
      [Cf[0].Groups[1].Value, Cf[0].Groups[2].Value])));
    R := Cfg(['command', 'remove-unit', 'project', Dproj, 'path', P + '\UFicha2.pas']);
    Dpr := TalCual(DPR_2);
    Ok := Construye(Srv, Dproj, Err);
    Check('D4 un CreateForm partido en dos lineas se va con su unit, y el .dpr compila',
      not Dpr.Contains(Cf[0].Groups[1].Value) and not Dpr.Contains(Cf[0].Groups[2].Value) and
      Dpr.Contains('Application.Run;') and Ok, Dice([Copy(R, 1, 200), Dpr, Err]));
  end;
  // D6 Hermes (Qwen, 1.28.0 previa): view section=units da "unit":"UChapo" y remove-unit con ese nombre contestaba solo
  // '"UChapo" is not a .pas unit.', sin decir que path es su .pas: un turno perdido
  var Antes := TalCual(DPR_2);
  R := Cfg(['command', 'remove-unit', 'project', Dproj, 'path', 'UMain']);
  Check('D6 remove-unit con el nombre a secas: CFG-036 dice que path es su .pas, como lo lista view, y el .dpr no cambia',
    Rechazado(R) and Es(R, SR_UNIT_NOT_PAS_FMT) and R.Contains('section=units') and (TalCual(DPR_2) = Antes), Copy(R, 1, 300));
end;

initialization
  Apunta('dpr_entradas_1230', 'entradas del .dpr 1.23', TDprEntradas1230);

end.
