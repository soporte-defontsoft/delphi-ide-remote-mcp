unit Bat.BuildSalidaProtegida1183;

{ La teoria del revisor del 2s, MEDIDA el 14-oct (1.18.3): la puerta de
  delphi_build juzgaba cada carpeta de salida ENTERA (EscrituraDenegada) y nada
  mas.

    B1 un P.exe que ReadOnlyPaths nombra DENTRO de la carpeta de salida: el
       build lo reescribia (el nombre lo pone el proyecto, que escribe el
       agente) -> BUILD-029 y el P.exe intacto (ROJO en produccion)
    B2 un .dproj con BRCC_OutputDir FUERA de las raices y la version puesta: el
       build escribia alli su P.res, FUERA DEL WORKSPACE -> BUILD-029 y nada
       fuera (ROJO en produccion)
    B3 el .res de version junto al .dproj, en ReadOnlyPaths, con la version
       puesta: se reescribia -> BUILD-029 y el .res intacto (ROJO en produccion)
    B4 control: el mismo proyecto sin nada protegido compila

  De tests\python\test_build_salida_protegida_1183.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TBuildSalidaProtegida1183 = class(TPrueba)
  strict private
    function H(const P: string): string;
    function Lanza(const Solo: string = ''): TCliente;
    procedure ConVersion(const Dproj: string; const Extra: string = '');
    procedure Proyecto(out ASale1: string; out ASale2: string; out ASale3: string; const S: TCliente; const Nombre: string);
  public
    procedure Mide; override;
  end;

function TBuildSalidaProtegida1183.H(const P: string): string;
begin
  if TFile.Exists(P) then
    Result := HuellaDe(P)
  else
    Result := '';
end;

function TBuildSalidaProtegida1183.Lanza(const Solo: string = ''): TCliente;
begin
  var Env: TArray<string> := ['DELPHI_MCP_ROOTS=' + Jaula];
  if Solo <> '' then
    Env := Env + ['DELPHI_MCP_READONLY_PATHS=' + Solo];
  Result := Arranca(Env, 600);
end;

{ La informacion de version en el grupo Base del .dproj (como la escribe el IDE al marcar "Include version information"), y lo que se anada. }
procedure TBuildSalidaProtegida1183.ConVersion(const Dproj: string; const Extra: string = '');
begin
  var X := TextoUtf8(Dproj);
  var M := TRegEx.Match(X, '<PropertyGroup Condition=\"''\$\(Base\)''!=''''\">');
  X := Copy(X, 1, M.Index - 1 + M.Length) + '<VerInfo_IncludeVerInfo>true</VerInfo_IncludeVerInfo><VerInfo_Keys>FileVersion=1.0.0.0;ProductVersion=1.0.0.0</VerInfo_Keys>' + Extra + X.Substring(M.Index - 1 + M.Length);
  Escribe(Dproj, Crlf(X));
end;

procedure TBuildSalidaProtegida1183.Proyecto(out ASale1: string; out ASale2: string; out ASale3: string; const S: TCliente; const Nombre: string);
begin
  var D := Jaula + '\' + Nombre;
  S.Call('delphi_create', ['kind', 'project-console', 'name', Nombre, 'dir', D], 120);
  ASale1 := D;
  ASale2 := D + '\' + Nombre + '.dpr';
  ASale3 := D + '\' + Nombre + '.dproj';
end;

procedure TBuildSalidaProtegida1183.Mide;
begin
  var Fuera := Base + '\fuera';
  CreaCarpeta(Fuera);
  var S: TCliente := Lanza;
  var DA: string;
  var DprA: string;
  var DprojA: string;
  Proyecto(DA, DprA, DprojA, S, 'PA');
  var R := S.Call('delphi_build', ['project', DprA], 600);
  var ExeA := DA + '\Win64\Debug\PA.exe';
  Check('B4 control: el proyecto sin nada protegido compila', R.Contains('"success":true') and TFile.Exists(ExeA),
    Copy(R, 1, 300));
  var DB: string;
  var DprB: string;
  var DprojB: string;
  Proyecto(DB, DprB, DprojB, S, 'PB');
  ConVersion(DprojB, Format('<BRCC_OutputDir>%s\</BRCC_OutputDir>', [Fuera]));
  R := S.Call('delphi_build', ['project', DprB], 600);
  Check('B2 BRCC_OutputDir FUERA de las raices: BUILD-029 y nada escrito fuera', Es(R, SR_BUILD_OUTPUT_DENIED_FMT) and
    R.Contains('BRCC_OutputDir') and (Nombres(Fuera) = nil), Dice([Copy(R, 1, 300), Junta(Nombres(Fuera))]));
  var DC: string;
  var DprC: string;
  var DprojC: string;
  Proyecto(DC, DprC, DprojC, S, 'PC');
  ConVersion(DprojC);
  S.Call('delphi_build', ['project', DprC], 600);
  var ResC := DC + '\PC.res';
  // B1 y B3: con lo que el primer build dejo, protegido
  var Antes := Dic([ExeA, H(ExeA), ResC, H(ResC)]);
  var Filas1: TArray<TArray<string>> := [
    [DA, 'PA'],
    [DC, 'PC']];
  for var Fila in Filas1 do
  begin
    var D := Fila[0];
    var N := Fila[1];
    var Dpr := D + '\' + N + '.dpr';
    var T := TextoUtf8(Dpr).Replace(Format('Writeln(''%s running'');', [N]), Format('Writeln(''%s running 2'');', [N]));
    EscribeCrudo(Dpr, #$EF#$BB#$BF + AUtf8(T));
  end;
  // (la version cambia: el .res de version se rehace)
  var X := TextoUtf8(DprojC).Replace('FileVersion=1.0.0.0', 'FileVersion=2.0.0.0');
  Escribe(DprojC, Crlf(X));
  S := Lanza(string.Join(';', [ExeA, ResC]));
  R := S.Call('delphi_build', ['project', DprA], 600);
  Check('B1 un P.exe de ReadOnlyPaths dentro de la carpeta de salida: BUILD-029 y el exe intacto',
    Es(R, SR_BUILD_OUTPUT_DENIED_FMT) and (H(ExeA) = Antes[ExeA].Txt), Dice([Copy(R, 1, 400), Copy(ExeA, 1, 400)]));
  R := S.Call('delphi_build', ['project', DprC], 600);
  Check('B3 el .res de version junto al .dproj, de solo lectura: BUILD-029 y el .res intacto',
    Es(R, SR_BUILD_OUTPUT_DENIED_FMT) and (H(ResC) = Antes[ResC].Txt) and (Antes[ResC].Txt <> ''),
    Dice([Copy(R, 1, 400), Copy(ResC, 1, 400)]));
end;

initialization
  Apunta('build_salida_protegida_1183', 'salida protegida del build 1183', TBuildSalidaProtegida1183);

end.
