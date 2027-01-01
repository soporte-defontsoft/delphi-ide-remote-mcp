unit Bat.JsonNuestro1202;

{ 1.20.2 - the engine's settings are always OURS, made again on every request
  for the configuration and platform the project has SELECTED (what the IDE and
  msbuild build while nobody asks for another), and an engine already running
  gets them again when they change. Measured on 17/18-oct-2026 against 1.20.1:

    M4  the IDE's .delphilsp.json was preferred while it named a project that
        existed: what an agent changed in the .dproj (delphi_config) was not seen
        until somebody opened the IDE - and nobody does on a server
    M5  an engine already running never got new settings: they went to it once,
        when it started
    M9  ours chained every DCC_Define of every configuration (DEBUG and RELEASE
        at once) and lacked FRAMEWORK_<type>: an error under ($IFDEF
        FRAMEWORK_VCL), which dcc reports in every configuration, was invisible,
        and one under ($IFDEF RELEASE) was reported in Debug
    FD  the project of a unit was the first .dproj whose TEXT carried its name: a
        unit its project reaches by search path had none (LSP-035), and with two
        copies side by side the unit of one was linted with the other's project

  The fixture is the IDE's own VCL template (ObjRepos\en\DelphiWin32\SDIApp:
  DEBUG;$(DCC_Define) in Debug, RELEASE in Release, as the IDE writes them), and
  the judge of the defines is msbuild (delphi_build).

    J1 (M4) an IDE settings file next to the project, then add-searchpath:
       diagnostics and definition see the new folder
    J2 (M5) engines already running (agent and linter) see add-searchpath with
       no restart, and the lint of the SAME text is done again
    J3 (M9) diagnostics = the errors msbuild gives for the SELECTED
       configuration (Debug): FRAMEWORK_VCL defined, RELEASE not, and a define
       of the Base group (MIDEF;$(DCC_Define)) next to Debug's own - two groups
       with a value each, the case where $(DCC_Define) is what came before
    J4 delphi_build without config= builds the selected one and says which
    J5 set-active config=Release: the selector changes and nothing else, the
       running linter follows it with the same text, build without config=
       builds Release, view says it; platform= the same (Win64, once enabled)
    J6 set-active refuses what the project does not declare (a configuration, a
       disabled platform) and nothing is written; it needs one of the two
    J7 a copy whose IDE settings name the ORIGINAL: its unit resolves inside the
       copy, with the copy's project
    J8 (FD) two copies side by side: by search path only, and one by search
       path while the other lists it - each unit, its own copy's project; both
       listing it, the same (control)
    J9 a VCL project delphi_create makes is born as the IDE makes one (the
       judge of what the IDE writes: projects David created in the 37.0 IDE,
       18-oct-2026): DEBUG in Debug and RELEASE in Release - msbuild says it,
       and diagnostics follows the selected Debug -, and its exe carries a
       manifest and an icon (the judge: Windows, the resources of the exe)

    J10 (review of 18-oct) the main .dpr of a folder with two .dproj is linted
        with its own; a unit only the SECOND lists, with that one
    J11 the project above that LISTS a unit wins over a demo below that only
        reaches its folder by search path
    J12 a .dproj next to it that neither lists it nor reaches it does not serve
        it: no settings (LSP-035) - the negative case the judge lacked
    J13 build config=Base (CFG-120), config of blanks (the selected one), a
        selected configuration the project does not declare (CFG-121),
        set-active with the value it already has (CFG-119, nothing written),
        and delphi_test discover saying the selected config
    J14 (reading of the own diff, 18-oct) the SAME server sees a second
        project that lists the unit, created beside the first one or in a
        folder below that was already there (the cache kept only the chosen
        one's stamps: RED against the first version of the cache)
    (and in J2/J5: the SAME engines follow the change; J5: the engine's
    dllname and the build follow platform=; J9: the unit paths as the IDE gives
    them to its engine - the Debug DCU Path in front in Debug, not in Release)

  J1-J3, J5-J9 are RED against 1.20.1 (7a2e461, pass its exe as argument); J4
  and the control of J8 are green with both. J10 and J11 are RED against the
  first version of this step (two judges at one level, the main source lost).

  De tests\python\test_json_nuestro_1202.py. }

interface

implementation

uses
  Winapi.Windows, System.SysUtils, Bat.Maquina, Bat.Ide, System.IOUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba,
    Lsp.Texts;

{$TEXTBLOCK LF}

const
  U_EXTRA = 'unit UExtra;'#13#10#13#10'interface'#13#10#13#10'function Triple(A: Integer): ' +
      'Integer;'#13#10#13#10'implementation'#13#10#13#10'function Triple(A: Integer): Integer;'#13#10'begin'#13#10'  ' +
      'Result := A * 3;'#13#10'end;'#13#10#13#10'end.'#13#10;
  U_USA = 'unit UUsa;'#13#10#13#10'interface'#13#10#13#10'function Usa: ' +
      'Integer;'#13#10#13#10'implementation'#13#10#13#10'uses'#13#10'  UExtra;'#13#10#13#10'function Usa: ' +
      'Integer;'#13#10'begin'#13#10'  Result := Triple(2);'#13#10'end;'#13#10#13#10'end.'#13#10;
  BASE_G = '<PropertyGroup Condition="''$(Base)''!=''''">';
  U_SHARED = 'unit UShared;'#13#10#13#10'interface'#13#10#13#10'function Doble(A: Integer): ' +
      'Integer;'#13#10#13#10'implementation'#13#10#13#10'function Doble(A: Integer): Integer;'#13#10'begin'#13#10'  ' +
      'Result := A * 2;'#13#10'end;'#13#10#13#10'end.'#13#10;
  RELEASE9 = '\lib\win64\release';
  UNIDAD14 = '''
    unit %s;
    interface
    procedure P;
    implementation
    procedure P; begin end;
    end.

    ''';

type
  TJsonNuestro1202 = class(TPrueba)
  strict private
    Appdata: string;
    J8: string;
    LineaTriple: Integer;
    S: TCliente;
    SDI_2: string;
    function Servidor: TCliente;
    procedure Guarda(const Ruta: string; const ElTexto: string);
    function Sdi(const Dest: string): string;
    procedure ConUsa(out ASale1: string; out ASale2: string; const Dest: string; const Extra: string);
    function Diag(const Ruta: string): TJson;
    function Errores(const D: TJson): TArray<string>;
    function LineasConError(const D: TJson): string;
    function DefinicionTriple(const Usa: string): string;
    procedure LineasBuild(out ASale1: TJson; out ASale2: string; const Dproj: string; const Config: string = ''; const Platform: string = '');
    function Fabricado(const Dpr: string): string;
    function DeLaCopia(const R: TJson; const Dir: string): Boolean;
    procedure CopiaFd(out ASale1: string; out ASale2: string; const Caso: string; const Version: string; const Como: string);
    function Recurso(const Exe_: string; Tipo: Integer): Boolean;
    function Unidades(const Dpr: string): TArray<string>;
    function Consola(const Nombre: string; const DirLeido: string): string;
    procedure ProyectoDe(out ASale1: string; out ASale2: TJson; const Ruta: string);
    function LosMotores: string;
    function EsUno(const P: string; const Ruta: string): Boolean;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TJsonNuestro1202.SitioDelExe: string;
begin
  Result := '';
end;

function TJsonNuestro1202.Servidor: TCliente;
begin
  Result := Arranca(['DELPHI_MCP_ROOTS=' + Base, 'LOCALAPPDATA=' + Appdata], 600);
end;

procedure TJsonNuestro1202.Guarda(const Ruta: string; const ElTexto: string);
begin
  CreaCarpeta(ExtractFileDir(Ruta));
  EscribeCrudo(Ruta, AUtf8(ElTexto));
end;

{ Una copia de la plantilla del IDE en dest; su .dproj. }
function TJsonNuestro1202.Sdi(const Dest: string): string;
begin
  TDirectory.Copy(SDI_2, Dest);
  Result := Dest + '\SDIAPP.dproj';
end;

{ La plantilla con UUsa en el proyecto (usa UExtra) y UExtra en la carpeta extra, que el proyecto NO alcanza todavia. (dproj, uusa). }
procedure TJsonNuestro1202.ConUsa(out ASale1: string; out ASale2: string; const Dest: string; const Extra: string);
begin
  var Dproj := Sdi(Dest);
  Guarda(Extra + '\UExtra.pas', U_EXTRA);
  var Usa := Dest + '\UUsa.pas';
  Guarda(Usa, U_USA);
  var R := S.Call('delphi_config', ['command', 'add-unit', 'project', Dproj, 'path', Usa]);
  Check(Format('preparacion: UUsa en el proyecto (%s)', [ExtractFileName(ExtractFileDir(Dest + '\'))]), not Fallo(R),
    Copy(R, 1, 200));
  ASale1 := Dproj;
  ASale2 := Usa;
end;

{ delphi_diagnostics, repetido mientras el lint siga en curso: el json. }
function TJsonNuestro1202.Diag(const Ruta: string): TJson;
begin
  var R: string := '';
  for var X := 0 to 7 do
  begin
    R := S.Call('delphi_diagnostics', ['path', Ruta], 300);
    if not R.Contains('"in-progress"') then
      Break;
  end;
  Result := TJson.De(R);
  if not Result.Algo then
    Result := Dic(['crudo', R]);
end;

{ (linea, codigo) de los errores de una respuesta de diagnostics. }
function TJsonNuestro1202.Errores(const D: TJson): TArray<string>;
begin
  Result := nil;
  for var X in D['diagnostics'].Lista do
    if X['severity'].Num = 1 then
      Result := Result + [Format('%4d %s', [X['line'].Num, X['code'].Txt])];
  Result := Ordena(Result);
end;

{ Las lineas, en orden, de los errores de una respuesta de diagnostics: '12 19 33'. }
function TJsonNuestro1202.LineasConError(const D: TJson): string;
begin
  Result := '';
  for var E in Errores(D) do
    Result := (Result + ' ' + E.Substring(0, 4).Trim).Trim;
end;

function TJsonNuestro1202.DefinicionTriple(const Usa: string): string;
begin
  Result := S.Call('delphi_definition', ['path', Usa, 'line', LineaTriple, 'character', 13], 300);
end;

{ delphi_build: (json, lineas con error de UIfdef). }
procedure TJsonNuestro1202.LineasBuild(out ASale1: TJson; out ASale2: string; const Dproj: string; const Config: string = ''; const Platform: string = '');
begin
  var ALeido := Obj(['project', Dproj]);
  if Config <> '' then
    Anade(ALeido, ['config', Config]);
  if Platform <> '' then
    Anade(ALeido, ['platform', Platform]);
  var D := TJson.De(S.Call('delphi_build', ALeido, 600));
  var Lin: TArray<string> := nil;
  for var E in D['errors'].Lista do
    for var M in TRegEx.Matches(E.Txt, 'UIfdef\.pas\((\d+)\)') do
      if not MatchStr(M.Groups[1].Value.PadLeft(4), Lin) then
        Lin := Lin + [M.Groups[1].Value.PadLeft(4)];
  ASale1 := D;
  ASale2 := '';
  for var L in Ordena(Lin) do
    ASale2 := (ASale2 + ' ' + L.Trim).Trim;
end;

{ El .delphilsp.json que fabrico el servidor para ese .dpr: EL lector de mcp_cliente (vivia aqui; V91 de la 1.23.1 lo necesito tambien). }
function TJsonNuestro1202.Fabricado(const Dpr: string): string;
begin
  Result := AjustesFabricados(Dpr, Appdata);
end;

{ True si la ruta que trae la respuesta cae en ESA carpeta (las dos en su forma larga: el servidor escribe la larga y BASE puede venir corta). }
function TJsonNuestro1202.DeLaCopia(const R: TJson; const Dir: string): Boolean;
begin
  Result := RutaReal(R.Txt).Replace('/', '\').ToLower.Contains(Larga(Dir).ToLower + '\');
end;

procedure TJsonNuestro1202.CopiaFd(out ASale1: string; out ASale2: string; const Caso: string; const Version: string; const Como: string);
var
  R: string;
begin
  var RaizLeido := J8 + '\' + Caso + '\' + Version;
  S.Call('delphi_create', ['kind', 'project-console', 'name', 'P', 'dir', RaizLeido + '\codigofuente']);
  var Dproj := RaizLeido + '\codigofuente\P.dproj';
  var Unidad := RaizLeido + '\SharedSource\UShared.pas';
  Guarda(Unidad, U_SHARED);
  if Como = 'unit' then
  begin
    R := S.Call('delphi_config', ['command', 'add-unit', 'project', Dproj, 'path', Unidad]);
  end
  else
    R := S.Call('delphi_config', ['command', 'add-searchpath', 'project', Dproj, 'path', '..\SharedSource']);
  Check(Format('J8 preparacion %s %s (%s)', [Caso, Version, Como]), not Fallo(R), Copy(R, 1, 200));
  ASale1 := Dproj;
  ASale2 := Unidad;
end;

function VioUno(AModulo: HMODULE; ATipo, ANombre: PChar; AHay: LPARAM): BOOL; stdcall;
begin
  PBoolean(AHay)^ := True;
  Result := False;
end;

{ True si el exe lleva un recurso de ese tipo (24 manifiesto, 14 grupo de iconos). }
function TJsonNuestro1202.Recurso(const Exe_: string; Tipo: Integer): Boolean;
begin
  var H := LoadLibraryEx(PChar(Exe_), 0, LOAD_LIBRARY_AS_DATAFILE);
  if H = 0 then
    Exit(False);
  var Hay := False;
  EnumResourceNames(H, MakeIntResource(Tipo), @VioUno, LPARAM(@Hay));
  FreeLibrary(H);
  Result := Hay;
end;

{ Las rutas de unidades (-U) de los ajustes que fabrico el servidor, en minusculas. }
function TJsonNuestro1202.Unidades(const Dpr: string): TArray<string>;
begin
  var Fab := Fabricado(Dpr);
  var O: TJson;
  if Fab <> '' then
    O := TJson.Cargado(SinMarca(TextoUtf8(Fab))).Debe('settings')['dccOptions']
  else
    O := TJson.De('');
  var M := TRegEx.Match(O.Txt, '-U"([^"]*)"');
  if M.Success then
    Result := Cada(M.Groups[1].Value.Split([';']), function(P: string): string
      begin
        Result := P.ToLower;
      end)
  else
    Result := nil;
end;

function TJsonNuestro1202.Consola(const Nombre: string; const DirLeido: string): string;
begin
  var R := S.Call('delphi_create', ['kind', 'project-console', 'name', Nombre, 'dir', DirLeido]);
  Check(Format('preparacion: consola %s', [Nombre]), not Fallo(R), Copy(R, 1, 200));
  Result := DirLeido + '\' + Nombre + '.dproj';
end;

{ El proyecto con el que diagnostics linto esa unidad, en su forma real y larga ('' si no linto: su negativa va en el crudo). }
function AlgunaRelease(const AUnidades: TArray<string>): Boolean;
begin
  for var U in AUnidades do
    if U.EndsWith(RELEASE9) then
      Exit(True);
  Result := False;
end;

procedure TJsonNuestro1202.ProyectoDe(out ASale1: string; out ASale2: TJson; const Ruta: string);
begin
  var D := Diag(Ruta);
  ASale1 := (if D['project'].Algo then Larga(RutaReal(D['project'].Txt)).ToLower else '');
  ASale2 := D;
end;

function TJsonNuestro1202.EsUno(const P: string; const Ruta: string): Boolean;
begin
  Result := (P = Larga(Ruta).ToLower);
end;

{ Los motores vivos de este servidor, por su pid. }
function TJsonNuestro1202.LosMotores: string;
begin
  var Todos: TArray<string> := nil;
  for var Pid in Motores(S) do
    Todos := Todos + [Pid.ToString];
  Result := Junta(Ordena(Todos));
end;

procedure TJsonNuestro1202.Mide;
var
  Que: string;
begin
  Appdata := Base + '\appdata';
  CreaCarpeta(Appdata);
  S := Servidor;
  // la plantilla VCL SDI del IDE, donde delphi_installs dice que esta la instalacion y en el idioma que pone su rsvars.bat
  // (LANGDIR; el 'en' iba a mano), y si no, en el que la traiga
  var Raiz := RaizDelIde(S);
  var Idioma := VariableDeRsvars(S, 'LANGDIR');
  var Sitios: TArray<string> := nil;
  for var Uno in TDirectory.GetDirectories(Raiz + '\ObjRepos') do
    Sitios := Sitios + [Uno + '\DelphiWin32\SDIApp'];
  if Idioma <> '' then
    Sitios := [Raiz + '\ObjRepos\' + Idioma + '\DelphiWin32\SDIApp'] + Sitios;
  SDI_2 := '';
  for var Uno in Sitios do
    if (SDI_2 = '') and TFile.Exists(Uno + '\SDIAPP.dproj') then
      SDI_2 := Uno;
  if SDI_2 = '' then
  begin
    Writeln('NOTA: no se mide: la instalacion no trae la plantilla VCL SDI (ObjRepos\<idioma>\DelphiWin32\SDIApp)');
    Cierra(S);
    NoMide(Format('sin la plantilla SDIApp del IDE en %s', [Raiz]));
  end;
  // sin ella, la bateria lo dice arriba y no mide
  Writeln(Format('  (la plantilla VCL del IDE: %s)', [SDI_2]));
  LineaTriple := IndexStr('  Result := Triple(2);', U_USA.Split([#13#10]));
  var UIfdef := string.Join(#13#10, ['unit UIfdef;', '', 'interface', '', 'procedure Usa;', '', 'implementation', '',
    '{$IFDEF FRAMEWORK_VCL}', 'procedure EnVcl;', 'begin', '  NoExisteVcl;', 'end;', '{$ENDIF}', '', '{$IFDEF DEBUG}',
    'procedure EnDebug;', 'begin', '  NoExisteDebug;', 'end;', '{$ENDIF}', '', '{$IFDEF RELEASE}', 'procedure EnRelease;',
    'begin', '  NoExisteRelease;', 'end;', '{$ENDIF}', '', '{$IFDEF MIDEF}', 'procedure EnMidef;', 'begin', '  NoExisteMidef;',
    'end;', '{$ENDIF}', '', 'procedure Usa;', 'begin', 'end;', '', 'end.', '']);
  var SelectorCFG := '(<Config\s+Condition=\"''\$\(Config\)''==''''\">)([^<]*)(</Config>)';
  var SelectorPlat := '(<Platform\s+Condition=\"''\$\(Platform\)''==''''\">)([^<]*)(</Platform>)';
  // J1 (M4)
  var J1 := Base + '\j1';
  var Dproj1: string;
  var Usa1: string;
  ConUsa(Dproj1, Usa1, J1 + '\app', J1 + '\Extra');
  // el servidor fabrica la suya: esa, junto al proyecto, es "la del IDE"
  Diag(Usa1);
  var Fab := Fabricado(J1 + '\app\SDIAPP.DPR');
  Check('J1 preparacion: la configuracion fabricada de la plantilla', Fab <> '',
    Junta(Nombres(Appdata + '\DelphiLspMcp\configs')));
  if Fab <> '' then
    CopiaFichero(Fab, J1 + '\app\SDIAPP.delphilsp.json');
  Cierra(S);
  // motores nuevos: M4 es el json del IDE, no un motor vivo
  S := Servidor;
  var R := S.Call('delphi_config', ['command', 'add-searchpath', 'project', Dproj1, 'path', '..\Extra']);
  Check('J1 add-searchpath ..\Extra', not Fallo(R), Copy(R, 1, 200));
  var D := Diag(Usa1);
  Check('J1 con un .delphilsp.json del IDE al lado, diagnostics ve el search path nuevo: sin errores', D['errors'].Num = 0,
    Dice([Junta(Errores(D)), Copy(D.Txt, 1, 300)]));
  R := DefinicionTriple(Usa1);
  Check('J1 ...y definition lleva a Extra\UExtra.pas', R.Contains('UExtra.pas') and not Fallo(R), Copy(R, 1, 300));
  // J2 (M5)
  var J2 := Base + '\j2';
  var Dproj2: string;
  var Usa2: string;
  ConUsa(Dproj2, Usa2, J2 + '\app', J2 + '\Extra');
  R := DefinicionTriple(Usa2);
  Check('J2 preparacion: el motor de agente vivo, sin UExtra a la vista', not Fallo(R) and not R.Contains('UExtra.pas'),
    Copy(R, 1, 200));
  D := Diag(Usa2);
  Check('J2 preparacion: el linter vivo da F2063 de UExtra', Junta(Errores(D)).Contains('F2063'),
    Junta(Errores(D)));
  var MotoresJ2 := LosMotores;
  R := S.Call('delphi_config', ['command', 'add-searchpath', 'project', Dproj2, 'path', '..\Extra']);
  Check('J2 add-searchpath con los dos motores vivos', not Fallo(R), Copy(R, 1, 200));
  D := Diag(Usa2);
  Check('J2 el linter vivo lo ve SIN reiniciar, con el mismo texto: sin errores', D['errors'].Num = 0,
    Dice([Junta(Errores(D)), Copy(D.Txt, 1, 300)]));
  R := DefinicionTriple(Usa2);
  Check('J2 ...y el motor de agente vivo tambien: definition -> UExtra.pas', R.Contains('UExtra.pas'), Copy(R, 1, 300));
  Check('J2 ...los MISMOS motores: ninguno nuevo por el cambio de ajustes', (MotoresJ2 <> '') and
    (LosMotores = MotoresJ2), Dice([MotoresJ2, LosMotores]));
  // J3, J4, J5, J6
  var J3 := Base + '\j3';
  var Dproj3 := Sdi(J3);
  var Ifdef := J3 + '\UIfdef.pas';
  Guarda(Ifdef, UIfdef);
  R := S.Call('delphi_config', ['command', 'add-unit', 'project', Dproj3, 'path', Ifdef]);
  Check('J3 preparacion: UIfdef en el proyecto', not Fallo(R), Copy(R, 1, 200));
  // un define del grupo Base, como lo escribe el IDE (lo de antes detras): no hay tool que escriba defines, asi que lo pone la
  // bateria, a mano, en el fixture
  var T3 := SinMarca(DeUtf8(Crudo(Dproj3)));
  Check('J3 preparacion: la plantilla tiene su grupo Base', Veces(BASE_G, T3) = 1, Copy(T3, 1, 200));
  T3 := StringReplace(T3, BASE_G, BASE_G + #13#10'        <DCC_Define>MIDEF;$(DCC_Define)</DCC_Define>', []);
  // con su BOM, como la plantilla
  EscribeCrudo(Dproj3, 'ï»¿' + AUtf8(T3));
  var BDbg: TJson;
  var JuezDbg: string;
  LineasBuild(BDbg, JuezDbg, Dproj3, 'Debug');
  var BRel: TJson;
  var JuezRel: string;
  LineasBuild(BRel, JuezRel, Dproj3, 'Release');
  Check('J3 el juez (msbuild): Debug da las lineas 12, 19 y 33, Release 12, 26 y 33',
    (JuezDbg = '12 19 33') and (JuezRel = '12 26 33'), Dice([JuezDbg, JuezRel, Copy(BDbg.Txt, 1, 300)]));
  D := Diag(Ifdef);
  Check('J3 diagnostics = la configuracion SELECCIONADA (Debug): las lineas de msbuild, FRAMEWORK_VCL incluida',
    LineasConError(D) = JuezDbg, Dice([Junta(Errores(D)), JuezDbg]));
  var BLeido: TJson;
  var Lin: string;
  LineasBuild(BLeido, Lin, Dproj3);
  Check('J4 build sin config= compila la seleccionada (Debug) y lo dice', (BLeido['config'].Txt = 'Debug') and (Lin = JuezDbg),
    Dice([BLeido['config'].Txt, Lin]));
  var MotoresJ5 := LosMotores;
  var Antes := SinMarca(DeUtf8(Crudo(Dproj3)));
  R := S.Call('delphi_config', ['command', 'set-active', 'project', Dproj3, 'config', 'release']);
  var Despues := SinMarca(DeUtf8(Crudo(Dproj3)));
  Check('J5 set-active config=release contesta', not Fallo(R) and R.Contains('Release'), Copy(R, 1, 300));
  Check('J5 ...cambia el selector, con el nombre que declara el proyecto, y nada mas',
    (Despues = TRegEx.Create(SelectorCFG).Replace(Antes, '${1}Release${3}', 1)) and (Despues <> Antes),
    (if TRegEx.Match(Despues, SelectorCFG).Success then TRegEx.Match(Despues, SelectorCFG).Value else Copy(Despues, 1, 300)));
  D := Diag(Ifdef);
  Check('J5 el linter vivo sigue la seleccion con el MISMO texto: las lineas de Release',
    LineasConError(D) = JuezRel, Dice([Junta(Errores(D)), JuezRel]));
  Check('J5 ...con los MISMOS motores', (MotoresJ5 <> '') and (LosMotores = MotoresJ5),
    Dice([MotoresJ5, LosMotores]));
  LineasBuild(BLeido, Lin, Dproj3);
  Check('J5 build sin config= compila ahora Release', (BLeido['config'].Txt = 'Release') and (Lin = JuezRel),
    Dice([BLeido['config'].Txt, Lin]));
  var V := TJson.De(S.Call('delphi_config', ['command', 'view', 'project', Dproj3]));
  Check('J5 view dice la configuracion seleccionada', V['defaultConfig'].Txt = 'Release', Copy(V.Txt, 1, 300));
  R := S.Call('delphi_config', ['command', 'add-platform', 'project', Dproj3, 'platform', 'Win64']);
  Check('J5 preparacion: Win64 activa', not Fallo(R), Copy(R, 1, 200));
  R := S.Call('delphi_config', ['command', 'set-active', 'project', Dproj3, 'platform', 'win64']);
  V := TJson.De(S.Call('delphi_config', ['command', 'view', 'project', Dproj3]));
  var Sel := TRegEx.Match(SinMarca(DeUtf8(Crudo(Dproj3))), SelectorPlat);
  Check('J5 set-active platform=win64: el selector de plataforma, con su grafia', not Fallo(R) and
    (V['defaultPlatform'].Txt = 'Win64') and Sel.Success and (Sel.Groups[2].Value = 'Win64'),
    Dice([Copy(R, 1, 200), V['defaultPlatform'].Txt]));
  // una peticion del motor: los ajustes, hechos otra vez
  Diag(Ifdef);
  var Fab3 := Fabricado(J3 + '\SDIAPP.DPR');
  var Dll3: TJson;
  if Fab3 <> '' then
    Dll3 := TJson.Cargado(SinMarca(TextoUtf8(Fab3))).Debe('settings')['dllname']
  else
    Dll3 := TJson.De('');
  var Nada1: string;
  LineasBuild(BLeido, Nada1, Dproj3);
  Check('J5 ...y la siguen el motor (dcc64 en sus ajustes) y el build sin platform= (Win64)', Dll3.Txt.StartsWith('dcc64') and
    (BLeido['platform'].Txt = 'Win64'), Dice([Dll3.Txt, BLeido['platform'].Txt]));
  // el juez de la configuracion es UNO para build, test y config (ConfigDelBuild, 1.22.2): sus negativas
  var LosArgs1: TArray<string> := ['Inventada', 'Base', ''];
  var LosQue1: TArray<string> := ['una configuracion que no declara', 'Base, que no es una configuracion que se compile',
    'sin config ni platform'];
  var LosCual1: TArray<string> := [Etiqueta(SR_TEST_CONFIG_FMT), Etiqueta(SR_CFG_BASE_NO_SE_COMPILA_FMT),
    Etiqueta(SR_CFG_SET_ACTIVE_NECESITA)];
  for var N1 := 0 to 2 do
  begin
    Que := LosQue1[N1];
    var Cual := LosCual1[N1];
    Antes := Crudo(Dproj3);
    var ALeido := Obj(['command', 'set-active', 'project', Dproj3]);
    if LosArgs1[N1] <> '' then
      Anade(ALeido, ['config', LosArgs1[N1]]);
    R := S.Call('delphi_config', ALeido);
    // la negativa de set-active, no la de un comando o un parametro que no existe
    Check(Format('J6 set-active con %s: negado (%s)', [Que, Cual]), Rechazado(R) and
      not Es(R, SR_CFG_COMMAND_DEBE_SER_FMT) and not Es(R, SR_SYS_UNKNOWN_PARAM_FMT) and MatchStr(Cual, Ids(R)),
      Copy(R, 1, 300));
    Check('J6 ...y no escribio nada', Crudo(Dproj3) = Antes);
  end;
  // la regla del framework, y no la de una plataforma que no declara (la plantilla no declara Linux64: sin CanTarget saldria
  // BUILD-046 y una negativa cualquiera lo daba por bueno; revisor de baterias, 18-oct-2026)
  Antes := Crudo(Dproj3);
  R := S.Call('delphi_config', ['command', 'set-active', 'project', Dproj3, 'platform', 'Linux64']);
  var VCLSolo := TrozoDeFormato(SF_CFG_VCL_SOLO_WINDOWS_FMT, 0);
  Check('J6 set-active con una plataforma que el VCL no puede: negado por la regla del framework',
    Abre(R, SR_RECHAZADO_FMT) and R.Contains(VCLSolo) and R.Contains('Linux64') and
    not Es(R, SR_BUILD_PLATAFORMA_NO_DECLARADA_FMT), Copy(R, 1, 300));
  Check('J6 ...y no escribio nada', Crudo(Dproj3) = Antes);
  R := S.Call('delphi_config', ['command', 'set-active', 'project', Dproj3, 'platform', 'Win32']);
  R := S.Call('delphi_config', ['command', 'remove-platform', 'project', Dproj3, 'platform', 'Win64']);
  Antes := Crudo(Dproj3);
  R := S.Call('delphi_config', ['command', 'set-active', 'project', Dproj3, 'platform', 'Win64']);
  Check('J6 set-active de una plataforma desactivada: negado con la regla del build',
    Es(R, SR_BUILD_PLATAFORMA_NO_DECLARADA_FMT), Copy(R, 1, 300));
  Check('J6 ...y no escribio nada', Crudo(Dproj3) = Antes);
  // J7 (la copia)
  var J7 := Base + '\j7';
  var A := J7 + '\app_1_0';
  var Dproj7: string;
  var Usa7: string;
  ConUsa(Dproj7, Usa7, A, A + '\Extra');
  R := S.Call('delphi_config', ['command', 'add-searchpath', 'project', Dproj7, 'path', 'Extra']);
  Diag(Usa7);
  Fab := Fabricado(A + '\SDIAPP.DPR');
  Check('J7 preparacion: la configuracion fabricada del original', Fab <> '');
  if Fab <> '' then
  begin
    // el del IDE, que nombra el original
    CopiaFichero(Fab, A + '\SDIAPP.delphilsp.json');
  end;
  var B := J7 + '\app_2_0';
  TDirectory.Copy(A, B);
  D := Diag(B + '\UUsa.pas');
  Check('J7 la copia con el json del original: se linta con SU proyecto', DeLaCopia(D['project'], B), D['project'].Txt);
  R := DefinicionTriple(B + '\UUsa.pas');
  Check('J7 ...y definition lleva a SU Extra\UExtra.pas, no al del original', DeLaCopia(TJson.De(R)['path'], B + '\Extra'),
    Copy(R, 1, 300));
  // J8 (FD)
  J8 := Base + '\j8';
  var LosCaso2: TArray<string> := ['b2', 'b3', 'b1'];
  var LosComos2: TArray<TArray<string>> := [['path', 'path'], ['unit', 'path'], ['unit', 'unit']];
  var LosQue2: TArray<string> := ['las dos solo por search path', '1_0 la lista, 2_0 por search path',
    'las dos la listan (control)'];
  for var N2 := 0 to 2 do
  begin
    var Caso := LosCaso2[N2];
    var Comos := LosComos2[N2];
    Que := LosQue2[N2];
    var Sobra5: string;
    var Sobra6: string;
    CopiaFd(Sobra5, Sobra6, Caso, 'a_1_0', Comos[0]);
    var Dproj20: string;
    var Unidad20: string;
    CopiaFd(Dproj20, Unidad20, Caso, 'a_2_0', Comos[1]);
    D := Diag(Unidad20);
    Check(Format('J8 %s: la UShared de 2_0 se linta con el proyecto de 2_0', [Que]),
      DeLaCopia(D['project'], ExtractFileDir(Dproj20)), Dice([D['project'].Txt, Copy(D.Txt, 1, 200)]));
  end;
  // J9 (create como el IDE)
  var J9 := Base + '\j9';
  R := S.Call('delphi_create', ['kind', 'project-vcl', 'name', 'NueVcl', 'dir', J9]);
  Check('J9 preparacion: delphi_create project-vcl', not Fallo(R), Copy(R, 1, 200));
  var Dproj9 := J9 + '\NueVcl.dproj';
  var Ifdef9 := J9 + '\UIfdef.pas';
  Guarda(Ifdef9, UIfdef);
  R := S.Call('delphi_config', ['command', 'add-unit', 'project', Dproj9, 'path', Ifdef9]);
  Check('J9 preparacion: UIfdef en el proyecto nuevo', not Fallo(R), Copy(R, 1, 200));
  var B9d: TJson;
  var Lin9d: string;
  LineasBuild(B9d, Lin9d, Dproj9, 'Debug');
  var B9r: TJson;
  var Lin9r: string;
  LineasBuild(B9r, Lin9r, Dproj9, 'Release');
  Check('J9 un proyecto nuevo define DEBUG en Debug y RELEASE en Release (msbuild: 12+19 y 12+26)',
    (Lin9d = '12 19') and (Lin9r = '12 26'), Dice([Lin9d, Lin9r]));
  D := Diag(Ifdef9);
  Check('J9 ...y diagnostics, la seleccionada (Debug): las mismas lineas', LineasConError(D) = Lin9d,
    Dice([Junta(Errores(D)), Lin9d]));
  // el exe, sin UIfdef (sus errores son a proposito): el del proyecto tal cual nace
  R := S.Call('delphi_config', ['command', 'remove-unit', 'project', Dproj9, 'path', Ifdef9]);
  var B9 := TJson.De(S.Call('delphi_build', ['project', Dproj9, 'config', 'Release'], 600));
  var Exe9 := RutaReal(B9['output'].Txt);
  Check('J9 el exe de un VCL nuevo lleva su manifiesto y su icono, como el del IDE', B9['success'].Si and
    TFile.Exists(Exe9) and Recurso(Exe9, 24) and Recurso(Exe9, 14),
    Dice([B9['success'].Txt, Exe9, TFile.Exists(Exe9) and Recurso(Exe9, 24), TFile.Exists(Exe9) and Recurso(Exe9, 14)]));
  // las rutas de unidades como el IDE se las da a su propio motor (su .delphilsp.json de un proyecto recien creado,
  // 18-oct-2026) y como compila msbuild (CodeGear.Delphi.Targets 132-137): con DCC_DebugDCUs -el Debug que crea el IDE- las de
  // depuracion delante y la biblioteca release detras; en Release, sin las de depuracion
  var U9 := Unidades(J9 + '\NueVcl.dpr');
  Check('J9 rutas de unidades en Debug: las de depuracion delante, la biblioteca release detras', (U9 <> nil) and
    U9[0].EndsWith('\debug') and AlgunaRelease(U9), Junta(Copy(U9, 0, 4)));
  R := S.Call('delphi_config', ['command', 'set-active', 'project', Dproj9, 'config', 'Release']);
  Diag(Ifdef9);
  var U9r := Unidades(J9 + '\NueVcl.dpr');
  Check('J9 ...y en Release, sin las de depuracion', not Fallo(R) and (U9r <> nil) and
    not Junta(U9r).Contains('\lib\win64\debug') and AlgunaRelease(U9r), Dice([Copy(R, 1, 120), Junta(Copy(U9r, 0, 4))]));
  // J10-J12 (el juez de FindDproj) (revisores del 18-oct-2026: el juez nuevo no tenia ningun caso en que un .dproj de cerca NO
  // sirva, y dos regresiones contra el de antes)
  // la carpeta no se llama como ninguno
  var J10 := Base + '\j10\dos';
  var DprA := Consola('A', J10);
  var DprB := Consola('B', J10);
  var P: string;
  ProyectoDe(P, D, J10 + '\B.dpr');
  Check('J10 el .dpr de B, con A.dproj al lado: se linta con B (su fuente principal)', EsUno(P, DprB),
    Dice([P, Copy(D.Txt, 1, 200)]));
  var Ub := J10 + '\UB.pas';
  Guarda(Ub, U_SHARED.Replace('UShared', 'UB'));
  R := S.Call('delphi_config', ['command', 'add-unit', 'project', DprB, 'path', Ub]);
  Check('J10b preparacion: UB en B', not Fallo(R), Copy(R, 1, 200));
  ProyectoDe(P, D, Ub);
  Check('J10b una unidad que solo lista el SEGUNDO de dos .dproj: se linta con ese', EsUno(P, DprB),
    Dice([P, Copy(D.Txt, 1, 200)]));
  var J11 := Base + '\j11\repo';
  var DprApp := Consola('App', J11);
  var Uc := J11 + '\Src\UClientes.pas';
  Guarda(Uc, U_SHARED.Replace('UShared', 'UClientes'));
  R := S.Call('delphi_config', ['command', 'add-unit', 'project', DprApp, 'path', Uc]);
  Check('J11 preparacion: UClientes en App (arriba)', not Fallo(R), Copy(R, 1, 200));
  var DprDemo := Consola('Demo', J11 + '\Src\Demos');
  R := S.Call('delphi_config', ['command', 'add-searchpath', 'project', DprDemo, 'path', '..']);
  Check('J11 preparacion: Demo (abajo) alcanza Src por search path', not Fallo(R), Copy(R, 1, 200));
  ProyectoDe(P, D, Uc);
  Check('J11 el que la LISTA (arriba) gana al que solo la alcanza (abajo)', EsUno(P, DprApp), Dice([P, Copy(D.Txt, 1, 200)]));
  var J12 := Base + '\j12\a';
  Consola('P', J12 + '\codigofuente');
  var Suelta := J12 + '\SharedSource\UShared.pas';
  Guarda(Suelta, U_SHARED);
  ProyectoDe(P, D, Suelta);
  Check('J12 un .dproj de al lado que ni la lista ni la alcanza no la sirve: sin ajustes (LSP-035)', (P = '') and
    Abre(D['crudo'].Txt, SR_LSP_LINT_SIN_AJUSTES_FMT), Dice([P, Copy(D.Txt, 1, 200)]));
  // J13 (lo de la revision)
  var J13 := Base + '\j13';
  var Dpr13 := Consola('C', J13);
  R := S.Call('delphi_build', ['project', Dpr13, 'config', 'Base'], 600);
  Check('J13 build config=Base: su negativa propia (CFG-120), no "no existe"', Abre(R, SR_CFG_BASE_NO_SE_COMPILA_FMT),
    Copy(R, 1, 300));
  var B13 := TJson.De(S.Call('delphi_build', ['project', Dpr13, 'config', '   '], 600));
  Check('J13 build config de blancos: la seleccionada (Debug), no /p:Config=" "', B13['success'].Si and
    (B13['config'].Txt = 'Debug'), Copy(B13.Txt, 1, 300));
  Antes := Crudo(Dpr13);
  R := S.Call('delphi_config', ['command', 'set-active', 'project', Dpr13, 'config', 'Debug']);
  Check('J13 set-active con la que ya es: CFG-119 y no escribe nada', Abre(R, SN_CFG_SET_ACTIVE_YA_FMT) and
    (Crudo(Dpr13) = Antes), Copy(R, 1, 300));
  // una seleccionada que el proyecto no declara: el selector, a mano en el fixture (ninguna tool lo deja asi), con la
  // codificacion que tenga
  var ElCrudo := Crudo(Dpr13);
  var Bom := ElCrudo.StartsWith('ï»¿');
  var T13 := TRegEx.Create(SelectorCFG).Replace(SinMarca(DeUtf8(ElCrudo)), '${1}Staging${3}', 1);
  EscribeCrudo(Dpr13, IfThen(Bom, 'ï»¿', '') + AUtf8(T13));
  R := S.Call('delphi_build', ['project', Dpr13], 600);
  Check('J13 sin config= y una seleccionada que no declara: lo dice (CFG-121)', T13.Contains('Staging') and
    Abre(R, SR_CFG_SELECCIONADA_NO_DECLARADA_FMT) and R.Contains('Staging'), Copy(R, 1, 300));
  var DT := Base + '\j13t';
  R := S.Call('delphi_create', ['kind', 'project-test', 'name', 'PT', 'dir', DT]);
  Check('J13 preparacion: un proyecto de test', not Fallo(R), Copy(R, 1, 200));
  R := S.Call('delphi_config', ['command', 'set-active', 'project', DT + '\PT.dproj', 'config', 'Release']);
  var Pt := LosQue(DeCadaGrupo(TJson.De(S.Call('delphi_test', ['command', 'discover', 'path', DT])), 'projects'),
    function(const P: TJson): Boolean
    begin
  Result := (ExtractFileName(RutaReal(P['path'].Txt)).ToLower = 'pt.dpr');
end);
  Check('J13 delphi_test discover dice la configuracion seleccionada (la que run compila sin config=)', not Fallo(R) and
    (Length(Pt) = 1) and (Pt[0]['config'].Txt = 'Release'), Dice([Copy(R, 1, 120), Length(Pt)]));
  // J14 (la cache de FindDproj) (lectura del diff propio, 18-oct-2026) la respuesta guardada solo llevaba los sellos del
  // ELEGIDO: un segundo proyecto que lista la unidad, creado despues, no se veia hasta reiniciar el servidor (produccion vive
  // dias). Medido: el mismo servidor decia A y uno nuevo B
  var J14 := Base + '\j14\f';
  var Dpr14A := Consola('A', J14);
  var U14 := J14 + '\U14.pas';
  EscribeDos(U14, Format(UNIDAD14, ['U14']));
  ProyectoDe(P, D, U14);
  Check('J14 preparacion: U14 con A, el unico de su carpeta (respuesta que se guarda)', EsUno(P, Dpr14A), D.Txt);
  var Dpr14B := Consola('B', J14);
  R := S.Call('delphi_config', ['project', Dpr14B, 'command', 'add-unit', 'path', U14]);
  Check('J14 preparacion: U14 en B', Abre(R, SN_UNIT_ADDED_FMT), Copy(R, 1, 200));
  ProyectoDe(P, D, U14);
  Check('J14 el MISMO servidor: un segundo .dproj al lado que LISTA la unidad la gana (se sella la carpeta)', EsUno(P, Dpr14B),
    D.Txt);
  // ...y uno que aparece en una subcarpeta que YA estaba: solo lo ve el sello de las carpetas recorridas hacia abajo (la suya
  // no tiene .dproj: el juez baja)
  var J14p := Base + '\j14b\proy';
  var Dpr14P := Consola('P', J14p);
  var G14 := J14p + '\g';
  var Sub14 := G14 + '\sub';
  CreaCarpeta(Sub14);
  var U14b := G14 + '\U14b.pas';
  EscribeDos(U14b, Format(UNIDAD14, ['U14b']));
  ProyectoDe(P, D, U14b);
  Check('J14b preparacion: U14b (sin .dproj en su carpeta) con P, el de encima', EsUno(P, Dpr14P), D.Txt);
  var Dpr14S := Consola('S', Sub14);
  R := S.Call('delphi_config', ['project', Dpr14S, 'command', 'add-unit', 'path', U14b]);
  Check('J14b preparacion: U14b en S', Abre(R, SN_UNIT_ADDED_FMT), Copy(R, 1, 200));
  ProyectoDe(P, D, U14b);
  Check('J14b ...un .dproj que aparece en una subcarpeta que ya estaba y la LISTA la gana (se sellan las de abajo)',
    EsUno(P, Dpr14S), D.Txt);
  Cierra(S);
end;

initialization
  Apunta('json_nuestro_1202', 'json-nuestro-1202 battery', TJsonNuestro1202);

end.
