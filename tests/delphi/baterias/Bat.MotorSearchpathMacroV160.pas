unit Bat.MotorSearchpathMacroV160;

{ V160d (1.23.1): the engine resolves a unit via a msbuild-macro search path,
  like dcc does.

  The build gate expands the reserved msbuild macros (V118) and dcc compiles a
  DCC_UnitSearchPath = $(MSBuildProjectDirectory)\..\sh; but the engine's path
  reader (CleanPathList) expanded only the IDE macros and DROPPED anything still
  carrying $(, so the engine never saw that folder: hover/definition/completion
  gave LSP-029 for a unit that compiles. V118's one reader
  (MacrosReservadasDeMsbuild) now feeds the engine's path reader too; the jail's
  read gate (MotorPuedeEnsenar) still trims anything that lands outside.

    D0 control: hover on a System symbol resolves (the engine IS configured)
    D1 the project compiles (dcc finds the unit via the macro'd search path)
    D2 hover on the unit's routine resolves to its .pas (RED against the build
       before: LSP-029 - pass that exe as the argument)

  De tests\python\test_motor_searchpath_macro_v160.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TMotorSearchpathMacroV160 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TMotorSearchpathMacroV160.Mide;
var
  D: string;
begin
  var SH := Jaula + '\sh';
  var Appdata := Base + '\appdata';
  for D in [Jaula, SH, Appdata] do
    CreaCarpeta(D);
  EscribeDos(SH + '\UCompartida.pas', 'unit UCompartida;'#13#10'interface'#13#10'function FooCompartida(A: Integer): ' +
      'Integer;'#13#10'implementation'#13#10'function FooCompartida(A: Integer): Integer;'#13#10'begin'#13#10'  Result ' +
      ':= A + 1;'#13#10'end;'#13#10'end.'#13#10);
  Arranca(['LOCALAPPDATA=' + Appdata], 600);
  D := Jaula + '\cons';
  Exige(Abre(Llama('delphi_create', ['kind', 'project-console', 'name', 'Consumidor', 'dir', D]),
    SK_CREATE_CREADO_PROYECTO_FMT), 'mc.abre(S.call(''delphi_create'', {''kind'': ''project-console'', ''name'': ' +
        '''Consumidor''');
  var Dproj := D + '\Consumidor.dproj';
  var Dpr := D + '\Consumidor.dpr';
  // anade uses UCompartida + una llamada
  var T := TalCual(Dpr);
  T := StringReplace(T, '  System.SysUtils;', '  System.SysUtils,'#13#10'  UCompartida;', []);
  T := StringReplace(T, '    Writeln(''Consumidor running'');',
    '    Writeln(''Consumidor running'');'#13#10'    Writeln(FooCompartida(41));', []);
  EscribeCrudo(Dpr, AUtf8(#65279 + T));
  // el search path con un macro RESERVADO de msbuild (la puerta lo expande, dcc compila)
  var R := Llama('delphi_config', ['command', 'set-property', 'project', Dproj, 'name', 'DCC_UnitSearchPath', 'value',
    '$(MSBuildProjectDirectory)\..\sh;$(DCC_UnitSearchPath)']);
  Exige(not Fallo(R), Copy(R, 1, 200));
  // las coordenadas (0-based para las tools LSP) de la llamada y de Writeln
  var LasLineas := TextoUtf8(Dpr).Split([#10]);
  var Ll := IndiceDe(LasLineas, function(const L: string): Boolean
begin
  Result := L.Contains('FooCompartida(41)');
end);
  var Ch := LasLineas[Ll].IndexOf('FooCompartida') + 3;
  var Lw := IndiceDe(LasLineas, function(const L: string): Boolean
begin
  Result := L.Contains('Writeln(''Consumidor running'')');
end);
  var Cw := LasLineas[Lw].IndexOf('Writeln') + 2;
  var Hw := Llama('delphi_hover', ['path', Dpr, 'line', Lw, 'character', Cw], 300);
  Check('D0 control: el motor esta configurado (hover de un simbolo de System resuelve)', Hw.Contains('System.pas') or
    Hw.Contains('Writeln'), Copy(Hw, 1, 200));
  var Rb := Llama('delphi_build', ['project', Dproj, 'platform', 'Win32', 'config', 'Debug'], 300);
  Check('D1 el proyecto compila (dcc encuentra la unidad por el search path con macro)', TJson.De(Rb)['success'].Si,
    Copy(Rb, 1, 300));
  var Hov := Llama('delphi_hover', ['path', Dpr, 'line', Ll, 'character', Ch], 300);
  Check('D2 hover resuelve la unidad por un search path con macro de msbuild (como dcc), no LSP-029',
    Hov.Contains('UCompartida'), Copy(Hov, 1, 200));
end;

initialization
  Apunta('motor_searchpath_macro_v160', 'V160d motor search-path macro battery', TMotorSearchpathMacroV160);

end.
