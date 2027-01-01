unit Bat.LibreriaSinGendll129;

{ 1.29 (A17, medido al medir A1): un proyecto que pasa a library por las tools -un project-console con la cabecera
  cambiada; hasta la 1.29 delphi_create no tenia libreria, hoy kind=project-library: test_project_library_129- se
  queda sin GenDll, y dcc deja la DLL con nombre de ejecutable
  (MideLib.exe; medido el 7-nov-2026). delphi_build lo dice junto al binario (BUILD-072) y como se arregla.

    L1 cabecera library sin GenDll: el build deja MideLib.exe y lo dice. ROJO contra 4891b190
    L2 ...con GenDll=true, lo que dice la nota: deja MideLib.dll y ya no lo dice
    L3 control: un programa de consola sin tocar no lleva la nota

  De tests\python\test_libreria_sin_gendll_129.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TLibreriaSinGendll129 = class(TPrueba)
  strict private
    procedure Crea(out ASale1: string; out ASale2: string; const Nombre: string);
    function Build(const Dproj: string): TJson;
  public
    procedure Mide; override;
  end;

procedure TLibreriaSinGendll129.Crea(out ASale1: string; out ASale2: string; const Nombre: string);
begin
  var D := Jaula + '\' + Nombre;
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', Nombre, 'dir', D]);
  Check(Format('preparacion: %s creado', [Nombre]), not Fallo(R), Copy(R, 1, 300));
  ASale1 := D + '\' + Nombre + '.dproj';
  ASale2 := D + '\' + Nombre + '.dpr';
end;

function TLibreriaSinGendll129.Build(const Dproj: string): TJson;
begin
  Result := TJson.De(Llama('delphi_build', ['project', Dproj, 'platform', 'Win64', 'config', 'Debug', 'target', 'Build'], 600));
end;

procedure TLibreriaSinGendll129.Mide;
begin
  Arranca([], 120);
  var LIB: string;
  var Libdpr: string;
  Crea(LIB, Libdpr, 'MideLib');
  var R := Llama('delphi_edit', ['path', Libdpr, 'edits',
    Lista([Obj(['old', 'program MideLib;', 'new', 'library MideLib;']), Obj(['old', '{$APPTYPE CONSOLE}', 'delete', True])])]);
  Check('preparacion: la cabecera es library', not Fallo(R) and TalCual(Libdpr).Contains('library MideLib;'), Copy(R, 1, 300));
  var J := Build(LIB);
  Check('L1 library sin GenDll: deja MideLib.exe y lo dice (BUILD-072). ROJO contra 4891b190', J['success'].Si and
    J['output'].Txt.ToLower.EndsWith('midelib.exe') and Abre(J['outputNote'].Txt, SN_BUILD_LIBRERIA_SIN_GENDLL_FMT),
    Copy(J.Txt, 1, 600));
  R := Llama('delphi_config', ['command', 'set-property', 'project', LIB, 'name', 'GenDll', 'value', 'true']);
  Check('preparacion: GenDll=true', not Fallo(R), Copy(R, 1, 300));
  J := Build(LIB);
  Check('L2 con GenDll=true deja MideLib.dll y ya no lo dice', J['success'].Si and
    J['output'].Txt.ToLower.EndsWith('midelib.dll') and not Es(J.Txt, SN_BUILD_LIBRERIA_SIN_GENDLL_FMT), Copy(J.Txt, 1, 600));
  var CON: string;
  var Nada1: string;
  Crea(CON, Nada1, 'MideCon');
  J := Build(CON);
  Check('L3 control: una consola sin tocar no lleva la nota', J['success'].Si and
    J['output'].Txt.ToLower.EndsWith('midecon.exe') and not J.Trae('outputNote'), Copy(J.Txt, 1, 600));
end;

initialization
  Apunta('libreria_sin_gendll_129', 'libreria sin GenDll (1.29, A17)', TLibreriaSinGendll129);

end.
