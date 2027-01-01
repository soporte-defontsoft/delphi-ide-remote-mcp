unit Bat.BuildMacrosV118;

{ V118 (1.23.1): the build door reads the msbuild macros the way msbuild does.

  The door expanded msbuild macros with its OWN tables and in two measured cases
  judged a different file than msbuild uses (28-oct-2026, against production):

    A  <Import Project="$(ProjectDir)\v.targets"/> at the START of the .dproj.
       $(ProjectDir) is NOT a reserved property: CodeGear.Delphi.Targets DEFINES
       it (empty in the body, the project folder after that Import), and the
       project may redefine it. msbuild read it EMPTY here and imported
       <unit>:\v.targets (the drive root, OUTSIDE the jail) while the door, which
       expanded $(ProjectDir) to the project folder, scanned <project>\v.targets.
       Now: $(ProjectDir) in an <Import> is NON-VERIFIABLE (its value depends on
       the position and on who defines it) and the build is refused.
    B  the SAME import at the END (after CodeGear.Delphi.Targets): there msbuild
       reads $(ProjectDir) = the project folder. Also NON-VERIFIABLE, refused -
       this is the red for the wrong "always empty" fix, which for B would scan
       the drive root while msbuild imports the project's, unscanned.
    C  DCC_ExeOutput = $(ProjectDir)\salida: $(ProjectDir) empty in a value (H4)
       -> \salida, the drive root, outside -> BUILD-050. Control, denied before
       and after.
    D  a .targets imported from ANOTHER folder sets DCC_UnitSearchPath with
       $(MSBuildThisFileDirectory)..\..\fuera: msbuild resolves that macro from
       the imported FILE's own folder (outside the jail); the door used the
       project folder for EVERY document of the chain, so it resolved inside.
       Now per-file -> the search path falls outside -> BUILD-050.

  The unit root (X:\) is OUTSIDE the jail (the jail is X:\proj) and INSIDE the
  battery folder: a subst unit over a temp folder, like test_raiz_unidad, so
  nothing is ever written outside the battery's own folder.

  De tests\python\test_build_macros_v118.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  NS = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">';

type
  TBuildMacrosV118 = class(TPrueba)
  strict private
    J: string;
    procedure Proyecto(out ASale1: string; out ASale2: string; const Sub: string; const Nombre: string);
    function LeeUno(const P: string): string;
    procedure Guarda(const P: string; const T: string);
    procedure Build(out ASale1: string; out ASale2: TJson; const P: string);
  public
    procedure Mide; override;
  end;

procedure TBuildMacrosV118.Proyecto(out ASale1: string; out ASale2: string; const Sub: string; const Nombre: string);
begin
  var D := J + '\' + Sub;
  var Sale := Llama('delphi_create', ['kind', 'project-console', 'name', Nombre, 'dir', D]);
  Exige(Abre(Sale, SK_CREATE_CREADO_PROYECTO_FMT), Copy(Sale, 1, 300));
  ASale1 := D;
  ASale2 := D + '\' + Nombre + '.dproj';
end;

function TBuildMacrosV118.LeeUno(const P: string): string;
begin
  Result := TalCual(P);
end;

procedure TBuildMacrosV118.Guarda(const P: string; const T: string);
begin
  EscribeCrudo(P, 'ï»¿' + AUtf8(T));
end;

procedure TBuildMacrosV118.Build(out ASale1: string; out ASale2: TJson; const P: string);
begin
  var RLeido := Llama('delphi_build', ['project', P, 'platform', 'Win32', 'verbosity', 'normal'], 600);
  ASale1 := RLeido;
  ASale2 := TJson.De(RLeido);
end;

procedure TBuildMacrosV118.Mide;
var
  D: string;
  I: Integer;
  JLeido: TJson;
  P: string;
  RLeido: string;
  T: string;
begin
  var UNI := Base + '\unidad';
  CreaCarpeta(UNI);
  var X := MontaUnidad(UNI);
  // la jaula; X:\ (la raiz de la unidad) queda FUERA
  J := X + '\proj';
  CreaCarpeta(J);
  // un v.targets que, si msbuild lo importa, dispara un <Error> con una marca: si la marca sale, el build toco un fichero que
  // el escaner no vio.
  var ERR := NS + '<Target Name="V118" BeforeTargets="Build"><Error Text="V118-IMPORTADO-DE-FUERA"/></Target></Project>';
  var BEN := NS + '<Target Name="V118b" BeforeTargets="Build"><Message Text="v118-benigno"/></Target></Project>';
  Arranca(['DELPHI_MCP_ROOTS=' + J], 600);
  try
    // A y B: $(ProjectDir)\v.targets, al PRINCIPIO (A) y al FINAL (B)
    var LosCaso1: TArray<string> := ['A', 'B'];
    var LosAlFinal1: TArray<Boolean> := [False, True];
    for var N1 := 0 to 1 do
    begin
      var Caso := LosCaso1[N1];
      var AlFinal := LosAlFinal1[N1];
      Proyecto(D, P, 'imp' + Caso, 'P' + Caso);
      // el benigno DENTRO de la carpeta del proyecto (donde miraba el escaner)
      Escribe(D + '\v.targets', BEN, Ansi);
      // el <Error> en la raiz de la unidad (donde lo importa msbuild en A)
      Escribe(X + '\v.targets', ERR, Ansi);
      T := LeeUno(P);
      var Imp := '<Import Project="$(ProjectDir)\v.targets"/>';
      if AlFinal then
        T := T.Replace('</Project>', Imp + #13#10'</Project>')
      else
      begin
        I := T.IndexOf('<PropertyGroup');
        T := Copy(T, 1, I) + Imp + #13#10'    ' + T.Substring(I);
      end;
      Guarda(P, T);
      Build(RLeido, JLeido, P);
      Check(Format('%s: $(ProjectDir) en un <Import> se niega como NO verificable (rojo contra prod y contra la ' +
          'variante "vacio siempre")', [Caso]), Rechazado(RLeido) and Es(RLeido, SR_BUILD_HAZARD_FMT) and
        RLeido.Contains('cannot be verified') and not RLeido.Contains('V118-IMPORTADO-DE-FUERA'),
        BoolToStr(JLeido['firstError'].Algo or (Copy(RLeido, 1, 400) <> ''), True));
      Borra(UNI + '\v.targets'); // por su sitio, no por la unidad inventada
    end;
    // C (control): DCC_ExeOutput = $(ProjectDir)\salida -> BUILD-050 En un VALOR del cuerpo $(ProjectDir) lo lee msbuild VACIO
    // (H4): \salida118 es la raiz de la unidad, fuera. Negado antes y despues del arreglo.
    Proyecto(D, P, 'sal', 'PC');
    T := LeeUno(P);
    I := T.ToLower.IndexOf('<import project="$(bds)\bin\codegear.delphi.targets"');
    T := Copy(T, 1, I) + '<PropertyGroup><DCC_ExeOutput>$(ProjectDir)\salida118</DCC_ExeOutput><DCC_DcuOutput>$(ProjectDir)\salida118</DCC_DcuOutput></PropertyGroup>'#13#10'    ' + T.Substring(I);
    Guarda(P, T);
    Build(RLeido, JLeido, P);
    // control, negado antes y despues: contra prod la niega el gate de valores (BUILD-050, $(ProjectDir) vacio -> \salida118
    // en la raiz); con el lector nuevo la salida ya no se resuelve (no reservada) y la niega la puerta de salida como NO
    // verificable (BUILD-031), antes de llegar al de valores.
    Check('C (control): $(ProjectDir)\salida en un valor del cuerpo se niega (BUILD-050 lee fuera, o BUILD-031 salida ' +
        'no verificable)', Rechazado(RLeido) and (Es(RLeido, SR_BUILD_LECTURA_FUERA_FMT) or
      Es(RLeido, SR_BUILD_OUTPUT_UNRESOLVED_FMT)), BoolToStr(JLeido['firstError'].Algo or (Copy(RLeido, 1, 400) <> ''), True));
    // D: $(MSBuildThisFileDirectory) en un .targets importado de otra carpeta msbuild lo evalua con la carpeta del FICHERO
    // importado (J\o), asi J\o\..\..\fuera118 = X:\fuera118, fuera de la jaula. El escaner lo hacia desde la carpeta del
    // PROYECTO (J\a\b -> J\fuera118, dentro) y aprobaba.
    Proyecto(D, P, 'a\b', 'PD');
    CreaCarpeta(J + '\o');
    Escribe(J + '\o\o.targets', NS + '<PropertyGroup><DCC_UnitSearchPath>$(MSBuildThisFileDirectory)..\..\fuera118;$(DCC_UnitSearchPath)</DCC_UnitSearchPath></PropertyGroup></Project>', Ansi);
    CreaCarpeta(X + '\fuera118');
    Escribe(X + '\fuera118\U118.pas', 'unit U118;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10);
    T := LeeUno(P);
    I := T.IndexOf('<PropertyGroup');
    T := Copy(T, 1, I) + '<Import Project="..\..\o\o.targets"/>'#13#10'    ' + T.Substring(I);
    Guarda(P, T);
    var Dpr := P.Substring(0, Length(P) - 6) + '.dpr';
    var Tdpr := LeeUno(Dpr);
    Exige(Tdpr.Contains('System.SysUtils'), Copy(Tdpr, 1, 300));
    Guarda(Dpr, StringReplace(Tdpr, 'System.SysUtils', 'System.SysUtils, U118', []));
    Build(RLeido, JLeido, P);
    Check('D: $(MSBuildThisFileDirectory) se resuelve POR FICHERO; el search path de fuera se niega BUILD-050 (rojo ' +
        'contra prod, que compilaba leyendo fuera)', Rechazado(RLeido) and Es(RLeido, SR_BUILD_LECTURA_FUERA_FMT),
      BoolToStr(JLeido['firstError'].Algo or (Copy(RLeido, 1, 400) <> ''), True));
    // E: lo mismo que D pero en un DCC_*Output (lo que el build ESCRIBE): la salida caeria FUERA de la jaula.
    // ExpandOutputMacros recorre la cadena sin saber de que documento sale cada salida, asi que no resuelve
    // $(MSBuildThisFileDirectory) (lo deja no verificable, como antes de V118); el gate de valores, por documento, tambien lo
    // niega (segunda barrera). Negado antes (BUILD-050, el gate de valores) y con el fix (BUILD-029/031, la puerta de
    // salidas): control de que la salida no escapa por este camino.
    Proyecto(D, P, 'c\e', 'PE');
    CreaCarpeta(J + '\o2');
    Escribe(J + '\o2\o2.targets', NS + '<PropertyGroup><DCC_ExeOutput>$(MSBuildThisFileDirectory)..\..\fuera118b</DCC_ExeOutput><DCC_DcuOutput>$(MSBuildThisFileDirectory)..\..\fuera118b</DCC_DcuOutput></PropertyGroup></Project>', Ansi);
    T := LeeUno(P);
    I := T.IndexOf('<PropertyGroup');
    T := Copy(T, 1, I) + '<Import Project="..\..\o2\o2.targets"/>'#13#10'    ' + T.Substring(I);
    Guarda(P, T);
    Build(RLeido, JLeido, P);
    Check('E: un DCC_*Output con $(MSBuildThisFileDirectory) de un .targets de otra carpeta no escapa de la jaula ' +
        '(salida fuera, negada: BUILD-050 el gate de valores, o BUILD-029/031 la puerta de salidas)', Rechazado(RLeido) and
      (Es(RLeido, SR_BUILD_LECTURA_FUERA_FMT) or Es(RLeido, SR_BUILD_OUTPUT_DENIED_FMT) or
      Es(RLeido, SR_BUILD_OUTPUT_UNRESOLVED_FMT)), BoolToStr(JLeido['firstError'].Algo or (Copy(RLeido, 1, 400) <> ''), True));
  finally
    Cierra(Srv);
    DesmontaUnidad(X);
  end;
end;

initialization
  Apunta('build_macros_v118', 'V118 build macros battery', TBuildMacrosV118);

end.
