unit Bat.Hermanas1230;

{ La carpeta que nombra quien llama y que no es una, una regla (W1, A17 de la 1.23).

  delphi_list, delphi_projects y delphi_package toman una CARPETA. Con un fichero:
  list decia LIST-002 nombrandose a si misma, package decia el mismo LIST-002 con
  el nombre de list, y projects contestaba PROJ-003, "no existe... no hay nada
  alli", de un fichero que estaba alli (medido contra r1222ai). Ahora las tres
  pasan por Mcp.Tools.Workspace.CarpetaQueNoEs.

    H1 delphi_projects con un fichero: LIST-002 con su nombre (ROJO hasta la 1.23:
       PROJ-003)
    H2 delphi_package con un fichero: LIST-002 con SU nombre (ROJO hasta la 1.23:
       nombraba a delphi_list)
    H3 (guarda) delphi_list con un fichero: LIST-002 con el suyo
    H4 (guarda) lo que no existe sigue siendo lo de cada una: list y package
       WS-008, projects PROJ-003

  De tests\python\test_hermanas_1230.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  THermanas1230 = class(TPrueba)
  strict private
    Recorre: string;
    function EsFichero(const R: string; const Tool: string): Boolean;
  public
    procedure Mide; override;
  end;

function THermanas1230.EsFichero(const R: string; const Tool: string): Boolean;
begin
  Result := Es(R, SR_LIST_IS_FILE_FMT) and R.Contains(Tool + Recorre);
end;

procedure THermanas1230.Mide;
begin
  var Fich := Jaula + '\Proyecto.dproj';
  Escribe(Fich, Crlf('<Project/>'#10));
  var Nada := Jaula + '\no-existe';
  // '%s walks folders' de LIST-002, por su formato: el nombre de la tool y lo que va tras el
  Recorre := TrozoDeFormato(SR_LIST_IS_FILE_FMT, 2).Split(['.'])[0];
  Arranca([], 120);
  var R1 := Llama('delphi_projects', ['root', Fich]);
  Check('H1 delphi_projects con un fichero: LIST-002 con su nombre, no "no existe"', EsFichero(R1, 'delphi_projects') and
    not Es(R1, SR_PROJECTS_NO_ROOT_FMT), Copy(R1, 1, 300));
  var R2 := Llama('delphi_package', ['dir', Fich]);
  Check('H2 delphi_package con un fichero: LIST-002 con SU nombre', EsFichero(R2, 'delphi_package') and
    not R2.Contains('delphi_list'), Copy(R2, 1, 300));
  var R3 := Llama('delphi_list', ['root', Fich]);
  Check('H3 (guarda) delphi_list con un fichero: LIST-002 con el suyo', EsFichero(R3, 'delphi_list'), Copy(R3, 1, 300));
  var R4: TArray<string> := [Llama('delphi_list', ['root', Nada]), Llama('delphi_package', ['dir', Nada]),
    Llama('delphi_projects', ['root', Nada])];
  Check('H4 (guarda) lo que no existe: list y package WS-008, projects PROJ-003', Es(R4[0], SR_WS_DIR_NOT_FOUND_FMT) and
    Es(R4[1], SR_WS_DIR_NOT_FOUND_FMT) and Es(R4[2], SR_PROJECTS_NO_ROOT_FMT), Junta(Cada(R4, function(R: string): string
begin
  Result := Copy(R, 1, 120);
end)));
end;

initialization
  Apunta('hermanas_1230', 'la carpeta que no es una, W1 de A17 de la 1.23', THermanas1230);

end.
