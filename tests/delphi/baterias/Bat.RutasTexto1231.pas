unit Bat.RutasTexto1231;

{ Dos "dentro de" que quedaron por TEXTO (V81, 1.23.1): IncludeFor, la ruta
  que se escribe en el .dpr, y RelToRoot comparaban rutas con
  .ToLower.StartsWith. Medido el 27-oct: ToLower lleva el signo Kelvin (U+212A) a
  'k', y para NTFS P<Kelvin> y Pk son DOS carpetas - el texto se equivoca hacia
  DENTRO. add-unit escribia "UKa in 'UKa.pas'" de una unidad que vive en Pk junto
  a un .dpr de P<Kelvin>: el build no la encuentra. Las dos funciones las mide
  DUnitX (LspTests.RutasOrdinal); esta bateria, el camino entero por la tool.

    K1 add-unit de una unidad de Pk a un proyecto de P<Kelvin>: la entrada lleva su
       carpeta (..\Pk\UKa.pas), no 'UKa.pas'
    K2 ...y el proyecto compila (la encuentra)

  De tests\python\test_rutas_texto_1231.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba;

type
  TRutasTexto1231 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TRutasTexto1231.Mide;
begin
  Arranca([], 300);
  var Kelvin := Jaula + '\PK';
  var KA := Jaula + '\Pk';
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', 'Kel', 'dir', Kelvin], 120);
  var R2 := Llama('delphi_create', ['kind', 'unit', 'name', 'UKa', 'dir', KA]);
  Check('preparacion: P<Kelvin> y Pk son dos carpetas, el proyecto en una y la unidad en la otra', not Fallo(R) and
    not Fallo(R2) and Iguales(Nombres(Jaula), Ordena(['PK', 'Pk'])),
    Dice([Copy(R, 1, 200), Copy(R2, 1, 200), Junta(Nombres(Jaula))]));
  var DPR := Kelvin + '\Kel.dpr';
  R := Llama('delphi_config', ['project', Kelvin + '\Kel.dproj', 'command', 'add-unit', 'path', KA + '\UKa.pas']);
  var DprLeido := Crudo(DPR);
  Check('K1 add-unit de una unidad de Pk a un .dpr de P<Kelvin>: la entrada lleva su carpeta (era ''UKa.pas'')',
    not Fallo(R) and DprLeido.Contains('UKa in ''..\Pk\UKa.pas'''), Dice([Copy(R, 1, 200), Cola(DprLeido, 200)]));
  R := Llama('delphi_build', ['project', DPR, 'platform', 'Win32', 'config', 'Debug'], 240);
  Check('K2 ...y el proyecto compila: el compilador la encuentra', R.Replace(' ', '').Contains('"success":true'),
    Copy(R, 1, 500));
end;

initialization
  Apunta('rutas_texto_1231', 'dentro de por texto 1.23.1 (V81)', TRutasTexto1231);

end.
