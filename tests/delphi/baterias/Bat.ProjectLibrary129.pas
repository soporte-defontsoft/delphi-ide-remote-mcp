unit Bat.ProjectLibrary129;

{ 1.29 (A17-2): delphi_create kind=project-library, la DLL como la crea el IDE. Sin ella un agente partia de un
  project-console y cambiaba la cabecera, y el proyecto se quedaba sin GenDll (BUILD-072, test_libreria_sin_gendll_129).
  El juez: un proyecto que el IDE 37.0 acababa de crear (File > New > Other > Delphi > Dynamic-link Library, David,
  8-nov-2026): el .dpr es library + uses System.SysUtils, System.Classes + ($R *.res) + begin end.; el .dproj,
  AppType=Library, FrameworkType=None, GenDll=true en la base, Borland.ProjectType=Application (ni vacio ni Library),
  sin manifiesto, icono, DPI ni ConsoleTarget, y la informacion de version en Win32. Lo nuestro, como en los demas
  tipos: Win32 y Win64 activas (el IDE solo Win32) y sus carpetas de salida.

    P1 kind=project-library: CREATED con el .dpr y el .dproj. ROJO contra 8a2ad91e (CREATE-011)
    P2 el .dpr: library, sin ($APPTYPE), con System.SysUtils y System.Classes, ($R *.res) y begin end.
    P3 el .dproj como el del IDE: AppType, FrameworkType, GenDll en la base, Borland.ProjectType
    P4 ...y sin lo que el IDE no pone a una DLL: manifiesto, icono, DPI, ConsoleTarget
    P5 build Win64: la DLL, sin BUILD-072
    P6 build Win32 (la plataforma del IDE): la DLL
    P7 un kind que no existe: CREATE-011 nombra project-library

  De tests\python\test_project_library_129.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.IOUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  NS = '{http://schemas.microsoft.com/developer/msbuild/2003}';

type
  TProjectLibrary129 = class(TPrueba)
  strict private
    function Build(const Dproj: string; const Plataforma: string): TJson;
  public
    procedure Mide; override;
  end;

{ Los valores del PropertyGroup con esa Condition (None si no esta). }

function TProjectLibrary129.Build(const Dproj: string; const Plataforma: string): TJson;
begin
  Result := TJson.De(Llama('delphi_build', ['project', Dproj, 'platform', Plataforma, 'config', 'Debug', 'target', 'Build'],
    600));
end;

procedure TProjectLibrary129.Mide;
begin
  Arranca;
  var D := Jaula + '\MideDll';
  var R := Llama('delphi_create', ['kind', 'project-library', 'name', 'MideDll', 'dir', D]);
  var DPR := D + '\MideDll.dpr';
  var Dproj_2 := D + '\MideDll.dproj';
  Check('P1 kind=project-library: CREATED con el .dpr y el .dproj. ROJO contra 8a2ad91e (CREATE-011)', not Fallo(R) and
    TFile.Exists(DPR) and TFile.Exists(Dproj_2), Copy(R, 1, 400));
  var DprLeido: string;
  if TFile.Exists(DPR) then
    DprLeido := TalCual(DPR)
  else
    DprLeido := '';
  Check('P2 el .dpr: library, sin {$APPTYPE}, System.SysUtils y System.Classes, {$R *.res} y begin end.',
    DprLeido.StartsWith('library MideDll;') and not DprLeido.ToUpper.Contains('{$APPTYPE') and
    TRegEx.Match(DprLeido, 'uses\s+System\.SysUtils,\s+System\.Classes;').Success and DprLeido.Contains('{$R *.res}') and
    TRegEx.Match(DprLeido, 'begin\s+end\.\s*$').Success, Copy(DprLeido, 1, 600));
  var ElTexto: string;
  if TFile.Exists(Dproj_2) then
    ElTexto := TalCual(Dproj_2)
  else
    ElTexto := '';
  var Principal := (if ElTexto <> '' then GrupoDelDproj(ElTexto, '*') else TJson.De('{}'));
  var LaBase := (if ElTexto <> '' then GrupoDelDproj(ElTexto, '''$(Base)''!=''''') else TJson.De('{}'));
  var Win32 := (if ElTexto <> '' then GrupoDelDproj(ElTexto, '''$(Base_Win32)''!=''''') else TJson.De('{}'));
  var Tipo := TRegEx.Match(ElTexto, '<Borland\.ProjectType>([^<]*)</Borland\.ProjectType>');
  Check('P3 el .dproj como el del IDE: AppType=Library, FrameworkType=None, GenDll=true en la base, ' +
      'Borland.ProjectType=Application, version en Win32', (Principal['AppType'].Txt = 'Library') and
    (Principal['FrameworkType'].Txt = 'None') and (LaBase['GenDll'].Txt = 'true') and Tipo.Success and
    (Tipo.Groups[1].Value = 'Application') and (Win32['VerInfo_IncludeVerInfo'].Txt = 'true'),
    Copy(EnJson(Obj(['principal', Principal.Copia, 'base', LaBase.Copia, 'win32', Win32.Copia, 'tipo',
    (if Tipo.Success then Tipo.Groups[1].Value else '')])), 1, 800));
  Check('P4 ...y sin lo que el IDE no pone a una DLL: manifiesto, icono, DPI, ConsoleTarget', (ElTexto <> '') and
    not TraeAlguna(ElTexto, ['Manifest_File', 'Icon_MainIcon', 'AppDPIAwarenessMode', 'DCC_ConsoleTarget']),
    Copy(ElTexto, 1, 300));
  var J := Build(Dproj_2, 'Win64');
  Check('P5 build Win64: MideDll.dll, sin BUILD-072', J['success'].Si and J['output'].Txt.ToLower.EndsWith('midedll.dll') and
    not Es(J.Txt, SN_BUILD_LIBRERIA_SIN_GENDLL_FMT), Copy(J.Txt, 1, 600));
  J := Build(Dproj_2, 'Win32');
  Check('P6 build Win32 (la plataforma del IDE): MideDll.dll', J['success'].Si and
    J['output'].Txt.ToLower.EndsWith('midedll.dll'), Copy(J.Txt, 1, 600));
  R := Llama('delphi_create', ['kind', 'project-web', 'name', 'NoVa', 'dir', Jaula + '\NoVa']);
  Check('P7 un kind que no existe: CREATE-011 nombra project-library', Es(R, SR_CREATE_PROJECT_KIND) and
    R.Contains('project-library') and not Existe(Jaula + '\NoVa'), Copy(R, 1, 400));
end;

initialization
  Apunta('project_library_129', 'delphi_create kind=project-library (1.29, A17-2)', TProjectLibrary129);

end.
