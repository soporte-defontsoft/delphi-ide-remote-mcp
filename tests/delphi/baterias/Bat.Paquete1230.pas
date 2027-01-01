unit Bat.Paquete1230;

{ Un fuente es un paquete por su cabecera, como lo compila dcc (A30 de la 1.23).

  Medido el 24-oct-2026 con dcc64: un .dpr que empieza por 'package' da un .bpl y
  un .dpk que empieza por 'program' da un .exe. Tres sitios lo decidian por la
  extension .dpk (add-requires, el CreateForm de add-unit y la nota de form en un
  proyecto de consola); ahora preguntan Lsp.Pascal.EsFuenteDePaquete.

    K1 add-requires en un paquete escrito en un .dpr: anade el requires (ROJO
       hasta la 1.23: "no es un paquete")
    K2 add-requires en un programa escrito en un .dpk: se niega (ROJO hasta la
       1.23: se aceptaba por la extension)
    K3 (guarda) add-requires en un paquete de los de siempre (.dpk) sigue
       funcionando, y en un programa .dpr se sigue negando

  De tests\python\test_paquete_1230.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TPaquete1230 = class(TPrueba)
  strict private
    function Cruza(const Dir: string; const Nombre: string; const De: string; const A: string): string;
    function NoEsPaquete(const R: string): Boolean;
  public
    procedure Mide; override;
  end;

{ El fuente principal de carpeta/nombre pasa de la extension de a la a, con su contenido y el MainSource del .dproj. }
function TPaquete1230.Cruza(const Dir: string; const Nombre: string; const De: string; const A: string): string;
begin
  var Viejo := Dir + '\' + Nombre + De;
  var ElTexto := Crudo(Viejo);
  EscribeCrudo(Dir + '\' + Nombre + A, ElTexto);
  Borra(Viejo);
  var Dproj := Dir + '\' + Nombre + '.dproj';
  var X := Crudo(Dproj).Replace(AUtf8(Nombre + De), AUtf8(Nombre + A));
  EscribeCrudo(Dproj, X);
  Result := Dir + '\' + Nombre + A;
end;

function TPaquete1230.NoEsPaquete(const R: string): Boolean;
begin
  Result := Rechazado(R) and Es(R, SR_REQUIRES_NOT_PACKAGE_FMT);
end;

procedure TPaquete1230.Mide;
begin
  Arranca([], 300);
  var Filas1: TArray<TArray<string>> := [
    ['project-package', 'PaqDpr'],
    ['project-console', 'ProgDpk'],
    ['project-package', 'PaqDpk'],
    ['project-console', 'ProgDpr']];
  for var Fila in Filas1 do
  begin
    var K := Fila[0];
    var N := Fila[1];
    var R := Llama('delphi_create', ['kind', K, 'name', N, 'dir', Jaula + '\' + N], 120);
    Exige(Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 300));
  end;
  var PaqDpr := Cruza(Jaula + '\PaqDpr', 'PaqDpr', '.dpk', '.dpr');
  var ProgDpk := Cruza(Jaula + '\ProgDpk', 'ProgDpk', '.dpr', '.dpk');
  var R1 := Llama('delphi_config', ['command', 'add-requires', 'project', PaqDpr, 'requires', 'vcl']);
  Check('K1 add-requires en un paquete escrito en un .dpr: anade el requires', not Fallo(R1) and
    TextoUtf8(PaqDpr).Contains('vcl'), Copy(R1, 1, 300));
  var Antes := Crudo(ProgDpk);
  var R2 := Llama('delphi_config', ['command', 'add-requires', 'project', ProgDpk, 'requires', 'vcl']);
  Check('K2 add-requires en un programa escrito en un .dpk: se niega, sin tocarlo', NoEsPaquete(R2) and
    (Crudo(ProgDpk) = Antes), Copy(R2, 1, 300));
  var Dpk := Jaula + '\PaqDpk\PaqDpk.dpk';
  var R3 := Llama('delphi_config', ['command', 'add-requires', 'project', Dpk, 'requires', 'vcl']);
  var R4 := Llama('delphi_config', ['command', 'add-requires', 'project', Jaula + '\ProgDpr\ProgDpr.dpr', 'requires', 'vcl']);
  Check('K3 (guarda) un .dpk de siempre lo admite y un programa .dpr se niega', not Fallo(R3) and
    TextoUtf8(Dpk).Contains('vcl') and NoEsPaquete(R4), Dice([Copy(R3, 1, 200), Copy(R4, 1, 200)]));
end;

initialization
  Apunta('paquete_1230', 'un fuente es un paquete por su cabecera, A30 de la 1.23', TPaquete1230);

end.
