unit Bat.UncSinTocar129;

{ P1 y P2 del revisor del paisaje de la 1.29: un UNC que nombra un .dproj del agente (su search path) no se
  toca en disco antes de negarlo. La puerta de leer de varios lugares resolvia el UNC (RealPath) al preguntar a
  los lugares del IDE, del vault y de la biblioteca, y delphi_projects miraba si la carpeta existia antes de la
  jaula: los dos conectaban por SMB, con la cuenta del servicio, con el host que el agente pusiera. Medido el
  7-nov-2026 contra produccion con \\192.0.2.1\s (TEST-NET, no existe): 21 s delphi_projects y 23 s
  delphi_diagnostics, frente a 0,02 y 2 s con una ruta local que no existe. La medida es el reloj: el intento SMB
  contra una direccion que no contesta tarda lo que tarda Windows en rendirse; sin intento, nada.

  De tests\python\test_unc_sin_tocar_129.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, Bat.Arnes, Bat.Prueba;

{$TEXTBLOCK LF}

type
  TUncSinTocar129 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TUncSinTocar129.Mide;
var
  D: string;
begin
  // un host DISTINTO por tool: Windows recuerda un host que no contesto, y la segunda tool contra el mismo salia rapida
  // tambien con el fallo (medido: diagnostics paso con el build de antes tras los 21 s de projects). Y ninguno que haya usado
  // otra bateria, y la tabla TCP en vez del reloj: con los dos fijos y un tope de 8 s, la segunda pasada salia verde tambien
  // con el fallo (revisor de baterias de la 1.38)
  var Hosts := Dic(['unc1', HostTestnetNuevo, 'unc2', HostTestnetNuevo]);
  var Filas1: TArray<TArray<string>> := [
    ['unc1', Format('\\%s\s', [Hosts.Debe('unc1').Txt])],
    ['unc2', Format('\\%s\s', [Hosts.Debe('unc2').Txt])],
    ['local', 'D:\NoExisteNada129\s']];
  for var Fila in Filas1 do
  begin
    D := Fila[0];
    var V := Fila[1];
    CreaCarpeta(Jaula + '\' + D);
    EscribeDos(Jaula + '\' + D + '\P.dproj', Format('<Project ' +
        'xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10'  <PropertyGroup>'#10'    ' +
        '<MainSource>P.dpr</MainSource>'#10'    <DCC_UnitSearchPath>%s</DCC_UnitSearchPath>'#10'  ' +
        '</PropertyGroup>'#10'</Project>'#10, [V]));
    EscribeDos(Jaula + '\' + D + '\P.dpr', '''
      program P;
      begin
      end.

      ''');
  end;
  Arranca;
  var Filas2: TArray<TArray<string>> := [
    ['delphi_projects', 'unc1', 'root', ''],
    ['delphi_diagnostics', 'unc2', 'path', '\P.dpr']];
  for var Fila2 in Filas2 do
  begin
    var Tool := Fila2[0];
    var Control := Llama(Tool, [Fila2[2], Jaula + '\local' + Fila2[3]], 120);
    var R := '';
    var Red := RedDurante(Hosts[Fila2[1]].Txt,
      procedure
      begin
        R := Llama(Tool, [Fila2[2], Jaula + '\' + Fila2[1] + Fila2[3]], 120);
      end);
    // "contesta" es que habla de ese proyecto: un {"ok": true} de un servidor que no lo ha leido tampoco conecta con nadie
    Check(Format('%s con un UNC en el search path del .dproj: contesta, y no conecta con ese host', [Tool]), not Fallo(Control) and
      Control.Contains('P.dpr') and not Fallo(R) and R.Contains('P.dpr') and (Red = nil), Dice([Junta(Red), Copy(Control, 1, 200), Copy(R, 1, 200)]));
  end;
end;

initialization
  Apunta('unc_sin_tocar_129', 'UNC sin tocar el disco 1.29 (P1, P2)', TUncSinTocar129);

end.
