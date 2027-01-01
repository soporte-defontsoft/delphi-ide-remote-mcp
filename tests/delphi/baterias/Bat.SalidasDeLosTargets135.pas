unit Bat.SalidasDeLosTargets135;

{ Ronda 3 de revisores de la 1.35 (revisor de confinamiento, MEDIDO el 19-dic-2026): un target=Clean
  BORRABA lo que un proyecto escribia en <FinalOutput> o <DcpFilename>, rutas que calculan los targets del
  IDE (CodeGear.Delphi.Targets, CleanOutputs: Delete de $(FinalOutput) y $(DCPFileName)) y que la puerta del
  build juzgaba como LECTURA: una raiz de SOLO LECTURA la deja pasar, y la victima desaparecio con el build en
  success. Ahora esas rutas, y las que las componen, no se escriben en un proyecto (BUILD-091; censo: ninguno
  de los 3.329 .dproj de las raices lo hace), y <OutputExt>, que el IDE si deja escribir, es un trozo de nombre.
  Desde W40 (19-dic) los niega ANTES la puerta que sale de los targets (BUILD-097 la ruta que escriben o borran,
  BUILD-098 el trozo de un nombre); BUILD-091/092 se quedan como segunda barrera.

    S1 <FinalOutput> con una victima de una raiz de solo lectura, target=Clean: negado (BUILD-097) y la victima
       sigue ahi (ROJO contra 499ea361: borrada)
    S2 ...lo mismo con <DcpFilename>
    S3 <OutputExt> con separadores y .. : negado (BUILD-098)
    S4 control (regla 7): <OutputExt>cpl</OutputExt>, como los reales, compila

  De tests\python\test_salidas_de_los_targets_135.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TSalidasDeLosTargets135 = class(TPrueba)
  strict private
    procedure Consola(out ASale1: string; out ASale2: string; const Nombre: string; const Prop: string = ''; const Valor: string = '');
  public
    procedure Mide; override;
  end;

{ Un proyecto de consola de delphi_create con prop=valor en un grupo DETRAS de los Import (donde gana a la del target). }
procedure TSalidasDeLosTargets135.Consola(out ASale1: string; out ASale2: string; const Nombre: string; const Prop: string = ''; const Valor: string = '');
begin
  var D := Jaula + '\' + Nombre;
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', Nombre, 'dir', D], 120);
  Exige(Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  var P := D + '\' + Nombre + '.dproj';
  if Prop <> '' then
  begin
    var X := TextoUtf8(P);
    var I := X.LastIndexOf('</Project>');
    X := Copy(X, 1, I) + Format('    <PropertyGroup><%s>%s</%s></PropertyGroup>'#13#10, [Prop, Valor, Prop]) + X.Substring(I);
    EscribeCrudo(P, #$EF#$BB#$BF + AUtf8(X));
  end;
  ASale1 := D;
  ASale2 := P;
end;

procedure TSalidasDeLosTargets135.Mide;
var
  D: string;
  P: string;
  R: string;
begin
  var RO := Base + '\solo_lectura';
  CreaCarpeta(RO);
  Arranca(['DELPHI_MCP_READONLY_ROOTS=' + RO], 300);
  var Filas1: TArray<TArray<string>> := [
    ['S1', 'FinalOutput'],
    ['S2', 'DcpFilename']];
  for var Fila in Filas1 do
  begin
    var Etiqueta_ := Fila[0];
    var Prop := Fila[1];
    var Vic := RO + '\' + Format('victima_%s.exe', [Prop]);
    EscribeDos(Vic, 'NO ME BORRES'#13#10);
    Consola(D, P, 'P' + Prop, Prop, Vic.Replace('&', '&amp;'));
    R := Llama('delphi_build', ['project', P, 'platform', 'Win64', 'target', 'Clean'], 300);
    Check(Format('%s <%s> con una victima de una raiz de solo lectura, target=Clean: negado (BUILD-097) y la victima ' +
        'sigue ahi (ROJO: borrada)', [Etiqueta_, Prop]), Abre(R, SR_BUILD_ESCRITURA_DE_LOS_TARGETS_FMT) and TFile.Exists(Vic),
      Dice([Copy(R, 1, 300), TFile.Exists(Vic)]));
  end;
  Consola(D, P, 'PExt', 'OutputExt', '..\..\solo_lectura\x.exe');
  R := Llama('delphi_build', ['project', P, 'platform', 'Win64', 'target', 'Clean'], 300);
  Check('S3 <OutputExt> con separadores y .. : negado (BUILD-098, un trozo de nombre)', Abre(R, SR_BUILD_TROZO_DE_NOMBRE_FMT),
    Copy(R, 1, 300));
  Consola(D, P, 'PCpl', 'OutputExt', 'cpl');
  R := Llama('delphi_build', ['project', P, 'platform', 'Win64'], 300);
  var J := TJson.De(R);
  Check('S4 control: <OutputExt>cpl</OutputExt>, como los de las raices, compila', J['success'].Si, Copy(R, 1, 300));
end;

initialization
  Apunta('salidas_de_los_targets_135', '1.35 (ronda 3): lo que calculan los targets y borra un Clean no se escribe en ' +
      'un proyecto', TSalidasDeLosTargets135);

end.
