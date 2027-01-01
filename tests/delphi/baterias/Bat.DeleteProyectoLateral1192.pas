unit Bat.DeleteProyectoLateral1192;

{ H5-02 de Hermes (1.19.2, medido el 15-oct): delphi_delete de una unidad que
  lista un .dpr de una carpeta HERMANA (app\P.dpr lista '..\scratch\UDef.pas')
  contestaba FILE-002 "no .dpr listed it" y dejaba el .dpr colgando de la unidad
  borrada (proyecto roto hasta editarlo a mano). El buscador de "que proyectos
  listan esta unidad" (ProjectsUsingUnit, el de delete y move) solo SUBIA por las
  carpetas; el de los paquetes (WorkspacePackagesWithUnit) ya miraba ademas las
  subcarpetas inmediatas de cada nivel. Ahora los dos recorren los mismos sitios.
  Desde V19 (1.23) delete y move no re-apuntan nada, como el operador: la nota
  (FILE-046, MOVE-023) recorre desde el borde de lo que se puede escribir, y tiene
  que NOMBRAR el .dpr de la carpeta hermana, sin tocarlo.

    D1 delete de scratch\UDef.pas: FILE-046 nombra app\P.dpr con su ruta entera
       (ROJO en produccion: FILE-035, y el .dpr reescrito)
    D2 ...y el .dpr sigue igual byte a byte
    D3 una unidad dos niveles abajo (lib\core\UDeep.pas): igual
    M1 move scratch\UMov.pas -> scratch\UMov2.pas: MOVE-023 nombra app\P.dpr (ROJO)
    M2 ...y el .dpr sigue igual
    C1 control: una unidad junto al .dpr, igual

  De tests\python\test_delete_proyecto_lateral_1192.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TDeleteProyectoLateral1192 = class(TPrueba)
  strict private
    function DprTexto(const Ruta: string): string;
    function DprBytes(const Ruta: string): string;
    function Nombra(const R: string; const P: string): Boolean;
  public
    procedure Mide; override;
  end;

function TDeleteProyectoLateral1192.DprTexto(const Ruta: string): string;
begin
  Result := TextoUtf8(Ruta);
end;

function TDeleteProyectoLateral1192.DprBytes(const Ruta: string): string;
begin
  Exit(Crudo(Ruta));
end;

function TDeleteProyectoLateral1192.Nombra(const R: string; const P: string): Boolean;
begin
  Result := R.ToLower.Contains(Virtual(Larga(P)).ToLower);
end;

procedure TDeleteProyectoLateral1192.Mide;
var
  R: string;
begin
  // (revisor de baterias de la 1.27) "igual" es byte a byte: el texto decodificado (utf-8-sig, modo texto) no ve un BOM
  // quitado ni unos CRLF cambiados
  Arranca([], 300);
  var App := Jaula + '\app';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'P', 'dir', App], 120);
  var Dpr := App + '\P.dpr';
  var Scratch := Jaula + '\scratch';
  var Core := Jaula + '\lib\core';
  var Filas1: TArray<TArray<string>> := [
    ['UDef', Scratch],
    ['UMov', Scratch],
    ['UDeep', Core],
    ['UJunto', App]];
  for var Fila in Filas1 do
  begin
    var Nombre := Fila[0];
    var Dir := Fila[1];
    Llama('delphi_create', ['kind', 'unit', 'name', Nombre, 'dir', Dir], 120);
    R := Llama('delphi_config', ['command', 'add-unit', 'project', Dpr, 'path', Dir + '\' + Nombre + '.pas'], 120);
    Exige(Es(R, SN_UNIT_ADDED_FMT), R);
  end;
  Exige(DprTexto(Dpr).Contains('UDef in ''..\scratch\UDef.pas'''), DprTexto(Dpr));
  var Antes := DprBytes(Dpr);
  R := Llama('delphi_delete', ['path', Scratch + '\UDef.pas'], 120);
  Check('D1 delete de una unidad listada por el .dpr de una carpeta HERMANA: FILE-046 nombra P.dpr',
    Abre(R, SK_FILE_BORRADO_PAPELERA_FMT) and Es(R, SN_REFERENCIAS_A_LO_BORRADO_FMT) and Nombra(R, Dpr), Copy(R, 1, 700));
  Check('D2 ...y el .dpr sigue igual (nada se re-apunta)', DprBytes(Dpr) = Antes, DprTexto(Dpr));
  R := Llama('delphi_delete', ['path', Core + '\UDeep.pas'], 120);
  Check('D3 una unidad dos niveles abajo (lib\core), listada por app\P.dpr: FILE-046 lo nombra, el .dpr igual',
    Es(R, SN_REFERENCIAS_A_LO_BORRADO_FMT) and Nombra(R, Dpr) and (DprBytes(Dpr) = Antes), Copy(R, 1, 700));
  R := Llama('delphi_move', ['path', Scratch + '\UMov.pas', 'dest', Scratch + '\UMov2.pas'], 120);
  Check('M1 move de una unidad listada por el .dpr hermano: MOVE-023 nombra P.dpr', Abre(R, SK_MOVE_MOVIDO_FMT) and
    Es(R, SN_REFERENCIAS_CRUZAN_FMT) and Nombra(R, Dpr), Copy(R, 1, 700));
  Check('M2 ...y el .dpr sigue igual', DprBytes(Dpr) = Antes, DprTexto(Dpr));
  R := Llama('delphi_delete', ['path', App + '\UJunto.pas'], 120);
  Check('C1 control: la unidad junto al .dpr: FILE-046 lo nombra y el .dpr igual', Es(R, SN_REFERENCIAS_A_LO_BORRADO_FMT) and
    Nombra(R, Dpr) and (DprBytes(Dpr) = Antes), Copy(R, 1, 500));
end;

initialization
  Apunta('delete_proyecto_lateral_1192', 'delete/move: la nota nombra el .dpr de una carpeta hermana (H5-02 de la ' +
      '1.19.2, V19)', TDeleteProyectoLateral1192);

end.
