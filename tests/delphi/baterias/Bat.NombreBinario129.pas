unit Bat.NombreBinario129;

{ 1.29 (B1 del revisor del paisaje): el NOMBRE del binario que deja un build, como lo deja dcc. El nombrador
  (Lsp.Dproj.NombreDelBinario) solo sabia del programa: probaba <proyecto> con cada extension de la plataforma, y
  una libreria o un paquete con sufijo salian SIN output (medido el 7-nov-2026 en produccion c166: libMideLib.so,
  MidePaquete370.bpl y bplMidePaquete370.so). La clase la dice la cabecera del fuente, el prefijo, el sufijo y la
  version sus directivas de nombre (AUTO = el sufijo del compilador de la instalacion), y las extensiones y los
  prefijos de cada plataforma, la tabla de CodeGear.Common.Targets.

    N1 control: un programa Win64 da <proyecto>.exe
    N2 libreria Win64 (GenDll) da Lib.dll
    N3 libreria Linux64 da libLib.so. ROJO contra 166bea8b: sin output
    N4 paquete Win64 con LIBSUFFIX AUTO da Paq370.bpl (el sufijo del compilador). ROJO contra 166bea8b
    N5 paquete Linux64 da bplPaq370.so. ROJO contra 166bea8b
    N6 paquete Win64 con un LIBSUFFIX literal ('abc') da Paqabc.bpl
    (N3 y N5 necesitan un SDK de Linux64 por defecto en el IDE; sin el, NOTA)

  De tests\python\test_nombre_binario_129.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.IOUtils, Bat.Arnes, Bat.Prueba;

type
  TNombreBinario129 = class(TPrueba)
  strict private
    procedure Salida(out ASale1: string; out ASale2: TJson; out ASale3: string; const Dproj: string; const Plat: string; const Sdk: string = '');
    procedure Reescribe(const Path: string; const Viejo: string; const Nuevo: string);
  public
    procedure Mide; override;
  end;

procedure TNombreBinario129.Salida(out ASale1: string; out ASale2: TJson; out ASale3: string; const Dproj: string; const Plat: string; const Sdk: string = '');
begin
  var Args := Obj(['project', Dproj, 'platform', Plat]);
  if Sdk <> '' then
    Anade(Args, ['sdk', Sdk]);
  var R := Llama('delphi_build', Args, 900);
  var J := TJson.De(R);
  ASale1 := ExtractFileName(J['output'].Txt);
  ASale2 := J['success'];
  ASale3 := R;
end;

procedure TNombreBinario129.Reescribe(const Path: string; const Viejo: string; const Nuevo: string);
begin
  var T := TextoUtf8(Path);
  Exige(T.Contains(Viejo), Dice([Path, Viejo]));
  EscribeCrudo(Path, #$EF#$BB#$BF + AUtf8(StringReplace(T, Viejo, Nuevo, [])));
end;

procedure TNombreBinario129.Mide;
begin
  Arranca([], 900);
  var SDK_2 := SdkPorDefecto(Srv, 'Linux64');
  // N1: el control, un programa
  Llama('delphi_create', ['kind', 'project-console', 'name', 'Prog', 'dir', Jaula + '\Prog']);
  var Nombre: string;
  var Ok: TJson;
  var R: string;
  Salida(Nombre, Ok, R, Jaula + '\Prog\Prog.dproj', 'Win64');
  Check('N1 control: un programa Win64 da Prog.exe', Ok.Algo and (Nombre = 'Prog.exe'), Dice([Nombre, Copy(R, 1, 200)]));
  // una libreria: la consola pasa a library y el .dproj declara GenDll, como el IDE
  var LIB := Jaula + '\Lib';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'Lib', 'dir', LIB]);
  var DPR := LIB + '\Lib.dpr';
  EscribeCrudo(DPR, #$EF#$BB#$BF + AUtf8('library Lib;'#13#10#13#10'{$R *.res}'#13#10#13#10'function Suma(A, B: ' +
      'Integer): Integer; stdcall;'#13#10'begin'#13#10'  Result := A + B;'#13#10'end;'#13#10#13#10'exports'#13#10'  ' +
      'Suma;'#13#10#13#10'begin'#13#10'end.'#13#10));
  var Ldproj := LIB + '\Lib.dproj';
  Llama('delphi_config', ['command', 'set-property', 'project', Ldproj, 'name', 'GenDll', 'value', 'true']);
  Salida(Nombre, Ok, R, Ldproj, 'Win64');
  Check('N2 libreria Win64 da Lib.dll', Ok.Algo and (Nombre = 'Lib.dll'), Dice([Nombre, Copy(R, 1, 200)]));
  // un paquete con el sufijo de la instalacion
  var PAQ := Jaula + '\Paq';
  Llama('delphi_create', ['kind', 'project-package', 'name', 'Paq', 'dir', PAQ]);
  var DPK := PAQ + '\Paq.dpk';
  Reescribe(DPK, '{$IMPLICITBUILD ON}', '{$IMPLICITBUILD ON}'#13#10'{$LIBSUFFIX AUTO}');
  var Pdproj := PAQ + '\Paq.dproj';
  Salida(Nombre, Ok, R, Pdproj, 'Win64');
  // el del IDE activo (370 en la 13.1): a mano, con otra version salia roja sin fallar nada
  var SUF := SufijoDelIde;
  var HaySuyo := TFile.Exists(PAQ + '\Win64\Debug\' + Format('Paq%s.bpl', [SUF]));
  Check(Format('N4 paquete Win64 con LIBSUFFIX AUTO da Paq%s.bpl, el que deja dcc. ROJO contra 166bea8b: sin output', [SUF]),
    (SUF <> '') and Ok.Algo and HaySuyo and (Nombre = Format('Paq%s.bpl', [SUF])), Dice([Nombre, HaySuyo, Copy(R, 1, 200)]));
  if SDK_2 = '' then
    Writeln('NOTA N3 y N5 no se miden: el IDE de esta maquina no tiene SDK por defecto para Linux64')
  else
  begin
    Llama('delphi_config', ['command', 'add-platform', 'project', Ldproj, 'platform', 'Linux64']);
    Salida(Nombre, Ok, R, Ldproj, 'Linux64', SDK_2);
    Check('N3 libreria Linux64 da libLib.so. ROJO contra 166bea8b: sin output', Ok.Algo and (Nombre = 'libLib.so'),
      Dice([Nombre, Copy(R, 1, 200)]));
    Llama('delphi_config', ['command', 'add-platform', 'project', Pdproj, 'platform', 'Linux64']);
    Salida(Nombre, Ok, R, Pdproj, 'Linux64', SDK_2);
    Check(Format('N5 paquete Linux64 da bplPaq%s.so. ROJO contra 166bea8b: sin output', [SUF]), Ok.Algo and
      (Nombre = Format('bplPaq%s.so', [SUF])), Dice([Nombre, Copy(R, 1, 200)]));
  end;
  // N6: un sufijo literal, por EL lector de literales
  Reescribe(DPK, '{$LIBSUFFIX AUTO}', '{$LIBSUFFIX ''abc''}');
  Salida(Nombre, Ok, R, Pdproj, 'Win64');
  Check('N6 paquete Win64 con LIBSUFFIX ''abc'' da Paqabc.bpl', Ok.Algo and (Nombre = 'Paqabc.bpl') and
    TFile.Exists(PAQ + '\Win64\Debug\Paqabc.bpl'), Dice([Nombre, Copy(R, 1, 200)]));
end;

initialization
  Apunta('nombre_binario_129', 'el nombre del binario de una libreria o un paquete (1.29)', TNombreBinario129);

end.
