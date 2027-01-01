unit Bat.TestNobuildJaulaV160;

{ V160b (1.23.1): delphi_test nobuild=true judges the binary by the jail.

  With a build, SalidaDenegada gates the output folder (a build only writes
  inside the roots). With nobuild=true the binary comes from ResolveBuildOutput,
  which takes any DCC_ExeOutput and resolves it to any folder, with no gate: a
  DCC_ExeOutput pointing OUTSIDE the roots made delphi_test name the binary, date
  it, COPY its folder into the server's house (the container runs on a copy) and
  run it - reading outside the jail, the thing the jail exists to stop. Measured
  2026-10-29 against 06f59ce: binary = <outside>\TP2.exe, sandboxed true.

  Now the binary's folder is judged by the jail's read gate (LugarDeLecturaDenegado
  [ltJaula]), the same judge the <Import> scan uses: outside -> TEST-036, before
  anything is named, copied or run.

    A1  nobuild=true with a DCC_ExeOutput that points OUTSIDE the roots, and a
        binary of the project's name there: refused TEST-036, nothing named/run.
    A1b (K2, 2026-12-07) the same with NO binary there - an outside folder that
        exists without <project>.exe, and one that does not exist: TEST-036 too.
        ResolveBuildOutput looked before judging, so the answer was TEST-036 when
        the file was there and TEST-002 when not: an existence oracle on any
        folder of the machine. RED against 1.31.0 (TEST-002).
    A2  (control) nobuild=true on a binary INSIDE the roots still runs: the fix
        does not break legitimate nobuild.

  The unit root (X:\) is OUTSIDE the jail (X:\proj) and INSIDE the battery
  folder: a subst unit over a temp folder, like test_raiz_unidad, so nothing is
  written outside the battery's own folder.

  De tests\python\test_test_nobuild_jaula_v160.py. }

interface

implementation

uses
  System.SysUtils, System.JSON, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TTestNobuildJaulaV160 = class(TPrueba)
  strict private
    function LeeUno(const P: string): string;
    procedure Guarda(const P: string; const T: string);
  public
    procedure Mide; override;
  end;

function TTestNobuildJaulaV160.LeeUno(const P: string): string;
begin
  Result := TalCual(P);
end;

procedure TTestNobuildJaulaV160.Guarda(const P: string; const T: string);
begin
  EscribeCrudo(P, 'ï»¿' + AUtf8(T));
end;

procedure TTestNobuildJaulaV160.Mide;
var
  Sal: string;
begin
  var UNI := Base + '\unidad';
  CreaCarpeta(UNI);
  var X := MontaUnidad(UNI);
  // la jaula; X:\ (la raiz de la unidad) queda FUERA
  var J := X + '\proj';
  // FUERA de la jaula, dentro de la bateria
  var Fuera := X + '\fuera';
  CreaCarpeta(J);
  CreaCarpeta(Fuera);
  Arranca(['DELPHI_MCP_ROOTS=' + J, 'DELPHI_MCP_ALLOW_TESTS=1'], 600);
  try
    // A2 control: un proyecto de test construido normal, nobuild dentro de la jaula
    var D2 := J + '\ok';
    Exige(Abre(Llama('delphi_create', ['kind', 'project-test', 'name', 'TPok', 'dir', D2]), SK_CREATE_CREADO_PROYECTO_FMT),
      'mc.abre(S.call(''delphi_create'', {''kind'': ''project-test'', ''name'': ''TPok'', ''dir'': ');
    var Pok := D2 + '\TPok.dproj';
    var Rb := Llama('delphi_build', ['project', Pok, 'platform', 'Win32', 'config', 'Debug'], 300);
    Exige(TJson.De(Rb)['success'].Algo, Copy(Rb, 1, 300));
    var R2 := Llama('delphi_test', ['project', Pok, 'platform', 'Win32', 'config', 'Debug', 'nobuild', True], 300);
    var J2 := TJson.De(R2);
    Check('A2 control: nobuild de un binario DENTRO de las raices se corre (no lo frena el juez)', not Fallo(R2) and
      J2['binary'].Algo and J2['sandboxed'].Si and RutaReal(J2['binary'].Txt).ToLower.StartsWith((J + '\').ToLower),
      Copy(R2, 1, 300));
    // A1: nobuild con DCC_ExeOutput FUERA de las raices y un binario alli
    var D1 := J + '\malo';
    Exige(Abre(Llama('delphi_create', ['kind', 'project-test', 'name', 'TP2', 'dir', D1]), SK_CREATE_CREADO_PROYECTO_FMT),
      'mc.abre(S.call(''delphi_create'', {''kind'': ''project-test'', ''name'': ''TP2'', ''dir'': d');
    var P1 := D1 + '\TP2.dproj';
    // un binario inerte FUERA con el nombre del proyecto (un PE real: el exe copiado)
    CopiaFichero(Exe, Fuera + '\TP2.exe');
    // DCC_ExeOutput = la carpeta de FUERA (absoluta); el proyecto NO se construye
    var T := LeeUno(P1);
    // delante del primer Import: la ultima que msbuild lee, la que vale para el build
    var I := T.IndexOf('<Import ');
    T := Copy(T, 1, I) + Format('<PropertyGroup><DCC_ExeOutput>%s</DCC_ExeOutput></PropertyGroup>'#13#10'    ',
      [Fuera.TrimRight(['\'])]) + T.Substring(I);
    Guarda(P1, T);
    var R1 := Llama('delphi_test', ['project', P1, 'platform', 'Win32', 'nobuild', True], 300);
    var J1 := TJson.De(R1);
    Check('A1 nobuild con DCC_ExeOutput fuera de las raices: TEST-036, sin nombrar ni correr el binario de fuera',
      Rechazado(R1) and Es(R1, SR_TEST_BINARY_FUERA_FMT) and not J1['binary'].Hay and not J1['sandboxed'].Hay,
      Copy(R1, 1, 300));
    // A1b (K2): lo mismo SIN binario alli: la respuesta no puede depender de lo que haya fuera
    var D1b := J + '\malo-sin';
    Exige(Abre(Llama('delphi_create', ['kind', 'project-test', 'name', 'TP4', 'dir', D1b]), SK_CREATE_CREADO_PROYECTO_FMT),
      'mc.abre(S.call(''delphi_create'', {''kind'': ''project-test'', ''name'': ''TP4'', ''dir'': d');
    var P1b := D1b + '\TP4.dproj';
    var Base1b := LeeUno(P1b);
    I := Base1b.IndexOf('<Import ');
    var R1b: TArray<string> := nil;
    // una carpeta de fuera que existe sin TP4.exe (alli solo esta TP2.exe), y una que no existe
    var Filas1: TArray<TArray<string>> := [
      ['existe', Fuera],
      ['no existe', Fuera + '\no-existe']];
    for var Fila in Filas1 do
    begin
      var Etiqueta_ := Fila[0];
      Sal := Fila[1];
      Guarda(P1b, Copy(Base1b, 1, I) + Format('<PropertyGroup><DCC_ExeOutput>%s</DCC_ExeOutput></PropertyGroup>'#13#10'    ',
        [Sal.TrimRight(['\'])]) + Base1b.Substring(I));
      R1b := R1b + [Llama('delphi_test', ['project', P1b, 'platform', 'Win32', 'nobuild', True], 300)];
    end;
    Check('A1b nobuild con DCC_ExeOutput fuera de las raices y SIN binario alli (carpeta que existe y que no): TEST-036 ' +
        'tambien, no TEST-002 (un oraculo de existencia). ROJO contra la 1.31.0',
      (Length(R1b) = 2) and Todos(R1b, function(const Una: string): Boolean
      begin
        Result := Rechazado(Una) and Es(Una, SR_TEST_BINARY_FUERA_FMT) and not Es(Una, SR_TEST_NOBINARY_NOBUILD);
      end), Junta(R1b));
    // A3-A5 (V160f, 1.25): una carpeta literal por configuracion
    var D3 := J + '\dos';
    Exige(Abre(Llama('delphi_create', ['kind', 'project-test', 'name', 'TP3', 'dir', D3]), SK_CREATE_CREADO_PROYECTO_FMT),
      'mc.abre(S.call(''delphi_create'', {''kind'': ''project-test'', ''name'': ''TP3'', ''dir'': d');
    var P3 := D3 + '\TP3.dproj';
    var Filas2: TArray<TArray<string>> := [
      ['Debug', 'dbg'],
      ['Release', 'rel']];
    for var Fila in Filas2 do
    begin
      var Cfg := Fila[0];
      Sal := Fila[1];
      var Rc := Llama('delphi_config', ['command', 'set-property', 'project', P3, 'config', Cfg, 'name', 'DCC_ExeOutput',
        'value', Sal]);
      Exige(not Fallo(Rc), Copy(Rc, 1, 300));
    end;
    Rb := Llama('delphi_build', ['project', P3, 'config', 'Debug'], 300);
    Exige(TJson.De(Rb)['success'].Algo, Copy(Rb, 1, 300));
    var R3 := Llama('delphi_test', ['project', P3, 'config', 'Release', 'nobuild', True], 300);
    Check('A3 nobuild de una config sin construir, con el binario de OTRA al lado: no corre el de la otra', Rechazado(R3) and
      Es(R3, SR_TEST_NOBINARY_NOBUILD), Copy(R3, 1, 300));
    Rb := Llama('delphi_build', ['project', P3, 'config', 'Release'], 300);
    Exige(TJson.De(Rb)['success'].Algo, Copy(Rb, 1, 300));
    Rb := Llama('delphi_build', ['project', P3, 'config', 'Debug'], 300);
    Exige(TJson.De(Rb)['success'].Algo, Copy(Rb, 1, 300));
    var R4 := Llama('delphi_test', ['project', P3, 'config', 'Release', 'nobuild', True], 300);
    Check('A4 nobuild de Release con el de Debug mas nuevo: corre el de Release',
      RutaReal(TJson.De(R4)['binary'].Txt).ToLower.EndsWith('\rel\tp3.exe'), Copy(R4, 1, 300));
    var R5 := Llama('delphi_test', ['project', P3, 'config', 'Debug', 'nobuild', True], 300);
    Check('A5 control: nobuild de Debug corre el de Debug',
      RutaReal(TJson.De(R5)['binary'].Txt).ToLower.EndsWith('\dbg\tp3.exe'), Copy(R5, 1, 300));
  finally
    Cierra(Srv);
    DesmontaUnidad(X);
  end;
end;

initialization
  Apunta('test_nobuild_jaula_v160', 'V160b nobuild jail battery', TTestNobuildJaulaV160);

end.
