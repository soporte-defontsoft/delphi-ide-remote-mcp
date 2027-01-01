unit Bat.AddUnitPaths135;

{ W21 de la 1.35 (W5 de vigilar, medido el 12-nov-2026: 26 llamadas en serie preparando un proyecto del
  dataset, una por unidad; dos en paralelo se pisarian el .dpr y el .dproj): add-unit toma `paths`, una LISTA,
  como add-searchpath - cada una juzgada como path, todo o nada, bajo UN cerrojo (Lsp.ProjectUnits.AddProjectUnits,
  ProyectoTodoONada).

    P1 add-unit paths=[UA, UB, UC]: las tres al uses del .dpr y al .dproj en UNA llamada (ROJO contra b3855afd:
       paths no iba con add-unit)
    P2 una de la lista no existe: ninguna entra, el .dpr y el .dproj quedan byte a byte, y lo dice (CFG-166)
    P3 path y paths juntos: las dos
    P4 un .rc en la lista con un .pas (W20): los dos, cada uno a su manera
    P5 paths que no es una lista: negado, nada cambia

  De tests\python\test_add_unit_paths_135.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  PROY = 'Paths135';

type
  TAddUnitPaths135 = class(TPrueba)
  strict private
    DIR: string;
    function LeeUno(const P: string): string;
    function ElTexto(const P: string): string;
    function Unidad(const Nombre: string): string;
  public
    procedure Mide; override;
  end;

function TAddUnitPaths135.LeeUno(const P: string): string;
begin
  Exit(Crudo(P));
end;

function TAddUnitPaths135.ElTexto(const P: string): string;
begin
  Result := TalCual(P);
end;

function TAddUnitPaths135.Unidad(const Nombre: string): string;
begin
  var P := DIR + '\' + Nombre + '.pas';
  Escribe(P, Crlf(Format('unit %s;'#10#10'interface'#10#10'implementation'#10#10'end.'#10, [Nombre])));
  Result := P;
end;

procedure TAddUnitPaths135.Mide;
begin
  DIR := Jaula + '\' + PROY;
  var DPR := DIR + '\' + PROY + '.dpr';
  var Dproj := DIR + '\' + PROY + '.dproj';
  Arranca;
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', PROY, 'dir', DIR]);
  Check('(preparacion) el proyecto nace', TFile.Exists(DPR) and TFile.Exists(Dproj), Copy(R, 1, 200));
  var UA := Unidad('UA');
  var UB := Unidad('UB');
  var UC := Unidad('UC');
  R := Llama('delphi_config', ['command', 'add-unit', 'project', Dproj, 'paths', Lista([UA, UB, UC])]);
  var D := ElTexto(DPR);
  var X := ElTexto(Dproj);
  Check('P1 add-unit paths=[UA, UB, UC]: las tres al uses y al .dproj en UNA llamada (ROJO contra b3855afd)',
    Todos(['UA', 'UB', 'UC'], function(const N: string): Boolean
begin
  Result := D.Contains(Format('%s in ''%s.pas''', [N, N])) and X.Contains(Format('%s.pas', [N]));
end), Copy(R, 1, 400));
  var UD := Unidad('UD');
  var UE := Unidad('UE');
  var AntesDpr := LeeUno(DPR);
  var AntesDproj := LeeUno(Dproj);
  R := Llama('delphi_config', ['command', 'add-unit', 'project', Dproj, 'paths', Lista([UD, DIR + '\NoEsta.pas', UE])]);
  Check('P2 una que no existe: ninguna entra, todo como estaba, y lo dice (CFG-166)', (LeeUno(DPR) = AntesDpr) and
    (LeeUno(Dproj) = AntesDproj) and Es(R, SN_UNIT_PATHS_NADA_FMT), Copy(R, 1, 400));
  R := Llama('delphi_config', ['command', 'add-unit', 'project', Dproj, 'path', UD, 'paths', Lista([UE])]);
  D := ElTexto(DPR);
  Check('P3 path y paths juntos: las dos', D.Contains('UD in ''UD.pas''') and D.Contains('UE in ''UE.pas'''), Copy(R, 1, 400));
  var RC := DIR + '\Datos.rc';
  EscribeDos(RC, '''
    STRINGTABLE
    {
      1, "x"
    }

    ''');
  var UF := Unidad('UF');
  R := Llama('delphi_config', ['command', 'add-unit', 'project', Dproj, 'paths', Lista([RC, UF])]);
  D := ElTexto(DPR);
  X := ElTexto(Dproj);
  Check('P4 un .rc y un .pas en la lista: cada uno a su manera (la directiva y el RcCompile; el uses)',
    D.Contains('{$R ''Datos.res'' ''Datos.rc''}') and X.Contains('<RcCompile Include="Datos.rc">') and
    D.Contains('UF in ''UF.pas'''), Copy(R, 1, 400));
  AntesDpr := LeeUno(DPR);
  AntesDproj := LeeUno(Dproj);
  R := Llama('delphi_config', ['command', 'add-unit', 'project', Dproj, 'paths', UA]);
  Check('P5 paths que no es una lista: negado, nada cambia', Rechazado(R) and Es(R, SR_CONFIG_PATHS_NO_ES_LISTA) and
    (LeeUno(DPR) = AntesDpr) and (LeeUno(Dproj) = AntesDproj), Copy(R, 1, 300));
end;

initialization
  Apunta('add_unit_paths_135', 'add-unit con paths (W21 de la 1.35)', TAddUnitPaths135);

end.
