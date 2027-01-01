unit Bat.FolderLeavesDocs1214;

{ Borrar una carpeta suelta el motor que tiene un documento abierto bajo ella (1.21.4).
  Medido el 19-oct-2026 en el NAS: una unidad en x\Units gobernada por el .dproj de ARRIBA
  (la carpeta que el motor retiene es la del proyecto, no la borrada) -> delphi_delete de
  Units no soltaba el motor, su handle dejaba la carpeta "borrandose" en el recurso SMB y
  el padre no se vaciaba hasta que el motor se paraba solo. En NTFS no queda fantasma,
  pero el motor tampoco se soltaba (medido por proceso).

    F1  hover en la unidad de x\Units y en otro proyecto: un motor por proyecto
    F2  delphi_delete de x\Units: va a la papelera y el motor que tenia la unidad
        abierta se para (queda solo el del otro proyecto)
    F3  control: el motor del otro proyecto, sin documentos bajo la carpeta, sigue vivo

  F2 es ROJA contra 1.21.3 (pasar su exe como argumento).

  De tests\python\test_folder_leaves_docs_1214.py. }

interface

implementation

uses
  System.SysUtils, Bat.Maquina, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TFolderLeavesDocs1214 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TFolderLeavesDocs1214.Mide;
begin
  Arranca(['DELPHI_MCP_ROOTS=' + Base], 300);
  var P := Base + '\P';
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', 'Arriba', 'dir', P]);
  Check('fixture: proyecto Arriba', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  R := Llama('delphi_create', ['kind', 'unit', 'name', 'USuelta', 'project', P + '\Arriba.dpr', 'dir', 'x\Units']);
  Check('fixture: unidad en x\Units, gobernada por el .dproj de arriba', not Fallo(R), Copy(R, 1, 200));
  var Unidad := P + '\x\Units\USuelta.pas';
  var Q := Base + '\Q';
  R := Llama('delphi_create', ['kind', 'project-console', 'name', 'Otro', 'dir', Q]);
  Check('fixture: proyecto Otro (control)', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  Llama('delphi_hover', ['path', Unidad, 'line', 0, 'character', 5], 240);
  Llama('delphi_hover', ['path', Q + '\Otro.dpr', 'line', 0, 'character', 8], 240);
  var Antes := Motores(Srv);
  // CUAL es cual, por su carpeta de trabajo (el motor se pone en la del .dpr de su proyecto): contar 2 y luego 1 pasaba aunque
  // se parara el de Otro y quedara el de Arriba (revisor de baterias de la 1.27)
  var DeP := MotoresEn(Srv, P);
  var DeQ := MotoresEn(Srv, Q);
  Check('F1 los hover arrancan los motores: uno por proyecto, cada uno en el suyo', (Length(Antes) = 2) and
    (Length(DeP) = 1) and (Length(DeQ) = 1), Dice([Pids(Antes), Pids(DeP), Pids(DeQ)]));
  R := Llama('delphi_delete', ['path', P + '\x\Units']);
  Check('F2 delete de x\Units: va a la papelera', Es(R, SK_FILE_BORRADO_PAPELERA_FMT), Copy(R, 1, 200));
  // por si la parada no es al instante
  var FinEspera := Segundos + 10;
  while (MotoresEn(Srv, P) <> nil) and (Segundos < FinEspera) do
    Sleep(200);
  Check('F2 ...y el motor que tenia la unidad abierta (el de Arriba) se para', (DeP <> nil) and (MotoresEn(Srv, P) = nil),
    Dice([Pids(DeP), Pids(Motores(Srv))]));
  Check('F3 control: el motor de Otro sigue vivo, el mismo', (DeQ <> nil) and (Pids(MotoresEn(Srv, Q)) = Pids(DeQ)),
    Dice([Pids(DeQ), Pids(MotoresEn(Srv, Q))]));
end;

initialization
  Apunta('folder_leaves_docs_1214', 'folder leaves docs 1214', TFolderLeavesDocs1214);

end.
