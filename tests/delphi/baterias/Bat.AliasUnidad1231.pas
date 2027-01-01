unit Bat.AliasUnidad1231;

{ 1.23.1 (V119) - the engine gets the project's unit aliases. msbuild gives
  dcc $(DCC_UnitAlias) in front of the standard ones (CodeGear.Common.Targets
  105-113, UnitAliases); the engine's settings carried only a fixed list, so a
  unit used by its alias compiled and resolved nothing in the engine. Measured
  on 28-oct-2026 against the build of V117 (b1656de): with DCC_UnitAlias
  Legacy=System.SysUtils, delphi_build compiled "uses Legacy" and hover of
  IntToStr answered LSP-029 null.

    A1 a console with DCC_UnitAlias Legacy=System.SysUtils (set-property, as the
       IDE writes it) and "uses Legacy": hover of IntToStr resolves, and the
       fabricated settings' -A starts with Legacy=System.SysUtils
    A2 control: the same program with "uses System.SysUtils" resolves
    A3 an entry that is not Name=Target with two unit names (here one with a
       space and -U behind it: another option of the engine's line) does not
       reach dccOptions

  A1 is RED against the build before (pass its exe as argument); A2 and A3 are
  green with both (A3 guards the line: the build before did not read the alias).
  A4: the engine (always Windows) carries exactly what the installation's targets
  say (V160i, 1.25: the list was copied by hand; green with both).

  De tests\python\test_alias_unidad_1231.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TAliasUnidad1231 = class(TPrueba)
  strict private
    Appdata: string;
    Columna: Integer;
    Linea: Integer;
    Programa: string;
    procedure Consola(out ASale1: string; out ASale2: string; const Nombre: string; const Uses_: string; const Alias: string);
    function Hover(const Dpr: string): string;
    function Opciones(const Dpr: string): TJson;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TAliasUnidad1231.SitioDelExe: string;
begin
  Result := '';
end;

{ Una consola con su DCC_UnitAlias (set-property) y su .dpr escrito: (.dproj, .dpr). }
procedure TAliasUnidad1231.Consola(out ASale1: string; out ASale2: string; const Nombre: string; const Uses_: string; const Alias: string);
begin
  var D := Base + '\' + Nombre;
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', Nombre, 'dir', D]);
  Check(Format('preparacion: la consola %s', [Nombre]), not Fallo(R), Copy(R, 1, 200));
  var Dproj := D + '\' + Nombre + '.dproj';
  var Dpr := D + '\' + Nombre + '.dpr';
  if Alias <> '' then
  begin
    R := Llama('delphi_config', ['command', 'set-property', 'project', Dproj, 'name', 'DCC_UnitAlias', 'value', Alias +
      ';$(DCC_UnitAlias)']);
    Check(Format('preparacion: DCC_UnitAlias de %s', [Nombre]), not Fallo(R), Copy(R, 1, 200));
  end;
  EscribeCrudo(Dpr, AUtf8(#65279 + Format(Programa, [Nombre, Uses_])));
  ASale1 := Dproj;
  ASale2 := Dpr;
end;

function TAliasUnidad1231.Hover(const Dpr: string): string;
begin
  var R: string := '';
  for var X := 0 to 2 do
  begin
    R := Llama('delphi_hover', ['path', Dpr, 'line', Linea, 'character', Columna], 300);
    if R.Contains('IntToStr') and not Fallo(R) then
      Break;
  end;
  Result := R;
end;

{ El dccOptions de los ajustes que fabrico el servidor para ese .dpr ('' si no hay). }
function TAliasUnidad1231.Opciones(const Dpr: string): TJson;
begin
  var Fab := AjustesFabricados(Dpr, Appdata);
  if Fab <> '' then
    Result := TJson.Cargado(SinMarca(TextoUtf8(Fab))).Debe('settings')['dccOptions']
  else
    Result := TJson.De('');
end;

procedure TAliasUnidad1231.Mide;
begin
  Appdata := Base + '\appdata';
  CreaCarpeta(Appdata);
  Arranca(['DELPHI_MCP_ROOTS=' + Base, 'LOCALAPPDATA=' + Appdata], 600);
  Programa := string.Join(#13#10, ['program %s;', '', '{$APPTYPE CONSOLE}', '', 'uses', '  %s;', '', 'begin',
    '  Writeln(IntToStr(5));', 'end.', '']);
  Linea := IndexStr('  Writeln(IntToStr(5));', Programa.Split([#13#10]));
  Columna := ('  Writeln(IntToStr(5));').IndexOf('IntToStr') + 3;
  // los de siempre, los que dice la instalacion (CodeGear.Common.Targets); que no se copien a mano lo vigila test_paisaje.
  // Leidos antes de A1: su -A lleva los del proyecto DELANTE de estos, y el segundo estaba a mano ('Generics.Collections=')
  var Rf := RaizDelIde(Srv);
  var Targets := TextoUtf8(Rf + '\bin\CodeGear.Common.Targets');
  var Exterior := TRegEx.Match(Targets, '<UnitAliases>([^<]+)</UnitAliases>').Groups[1].Value;
  var Windows := TRegEx.Match(Targets, '<UnitAliases ' +
      'Condition=\"[^\"]*cWin32Platform[^\"]*\">\$\(UnitAliases\);([^<]+)</UnitAliases>').Groups[1].Value;
  var DESiempre := Exterior + ';' + Windows;
  // A1
  var Dproj1: string;
  var Dpr1: string;
  Consola(Dproj1, Dpr1, 'Al', 'Legacy', 'Legacy=System.SysUtils');
  var B := TJson.De(Llama('delphi_build', ['project', Dproj1], 600));
  Check('A1 preparacion: dcc compila uses Legacy con el alias', B['success'].Si, Copy(B.Txt, 1, 300));
  var R := Hover(Dpr1);
  Check('A1 hover de IntToStr con uses Legacy (el alias del proyecto): resuelve', R.Contains('IntToStr') and not Fallo(R) and
    not Es(R, SN_LSP_NULL_NOTE), Copy(R, 1, 300));
  var O := Opciones(Dpr1);
  // (revisor de baterias de la 1.27: lo de detras, de los targets de la instalacion, no a mano)
  Check('A1 los ajustes fabricados: -A con los del proyecto delante',
    TRegEx.Match(O.Txt, ' -A' + TRegEx.Escape('Legacy=System.SysUtils;' + DESiempre) + '(\s|$)').Success, Copy(O.Txt, 1, 300));
  // A2
  var Dproj2: string;
  var Dpr2: string;
  Consola(Dproj2, Dpr2, 'Sin', 'System.SysUtils', '');
  R := Hover(Dpr2);
  Check('A2 control: con uses System.SysUtils, resuelve', R.Contains('IntToStr') and not Fallo(R), Copy(R, 1, 300));
  // A3
  var Dproj3: string;
  var Dpr3: string;
  Consola(Dproj3, Dpr3, 'Mal', 'System.SysUtils', 'Malo=X -UC:/fuera;Bueno=System.SysUtils');
  Hover(Dpr3);
  O := Opciones(Dpr3);
  // ...y el bueno de la misma lista SI llega: sin el, "no llega" pasaba tambien si el servidor dejara de leer DCC_UnitAlias
  // (revisor de baterias de la 1.27)
  Check('A3 un alias que no es Nombre=Destino no llega a la linea del motor (ni su -U)', (O.Txt <> '') and
    not O.Trae('-UC:/fuera') and not O.Trae('Malo=') and O.Trae(' -ABueno=System.SysUtils;'), Copy(O.Txt, 1, 300));
  // A4 (V160i, 1.25) los de siempre (DE_SIEMPRE, leidos arriba de los targets)
  O := Opciones(Dpr2);
  Check('A4 Win32/Win64: -A lleva exactamente lo que dicen los targets',
    TRegEx.Match(O.Txt, ' -A' + TRegEx.Escape(DESiempre) + '(\s|$)').Success, Copy(O.Txt, 1, 300));
  Cierra(Srv);
end;

initialization
  Apunta('alias_unidad_1231', 'alias-unidad-1231 battery', TAliasUnidad1231);

end.
