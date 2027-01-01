unit Bat.UploadNotaProyecto1213;

{ delphi_upload sobre un fichero de proyecto dice que el build lo juzga (1.21.3).
  upload es el canal que escribe un .dproj crudo, a proposito (edit y textedit lo
  niegan con EDIT-128), y quien lo juzga es delphi_build, haya llegado como haya
  llegado. Hasta la 1.21.2 no decia nada (deep-test de Hermes: "upload lo
  bordea"); ahora la respuesta lleva projectNote (UPLOAD-014) para la familia del
  proyecto: .dproj, .groupproj, .dpr, .dpk. Un .txt no la lleva.

    U1 upload de un .dproj (sus mismos bytes): projectNote con UPLOAD-014
    U2 upload de un .dpk nuevo: projectNote
    U3 upload de un .dpr (el del proyecto, sus mismos bytes): projectNote
    U4 control: un .txt no lleva projectNote
    U5 y el .dproj resubido sigue compilando (los bytes eran los suyos)

  U1-U3 son ROJAS contra 1.21.2 (pasar su exe como argumento).

  De tests\python\test_upload_nota_proyecto_1213.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TUploadNotaProyecto1213 = class(TPrueba)
  strict private
    function Sube(const Path: string; const Datos: string): string;
    function Nota(const R: string): Boolean;
  public
    procedure Mide; override;
  end;

function TUploadNotaProyecto1213.Sube(const Path: string; const Datos: string): string;
begin
  Result := Llama('delphi_upload', ['path', Path, 'offset', 0, 'chunkbase64', DeUtf8(EnBase64(Datos))]);
end;

function TUploadNotaProyecto1213.Nota(const R: string): Boolean;
begin
  Result := Es(TJson.De(R)['projectNote'].Txt, SN_UPLOAD_FICHERO_DE_PROYECTO);
end;

procedure TUploadNotaProyecto1213.Mide;
var
  BytesDpr: string;
  Dproj: string;
begin
  Arranca(['DELPHI_MCP_ROOTS=' + Base], 600);
  var Dir := Base + '\fixture';
  var Salida := Llama('delphi_create', ['kind', 'project-console', 'name', 'Fixture', 'dir', Dir]);
  Check('fixture creada', Abre(Salida, SK_CREATE_CREADO_PROYECTO_FMT), Copy(Salida, 1, 200));
  var Proyecto := Dir + '\Fixture.dproj';
  Dproj := Crudo(Proyecto);
  var R := Sube(Proyecto, Dproj);
  Check('U1 upload de un .dproj: projectNote UPLOAD-014 (el build lo juzga)', Nota(R), Copy(R, 1, 300));
  R := Sube(Dir + '\Paquete.dpk', 'package Paquete;'#13#10'{$R *.res}'#13#10'requires rtl;'#13#10'end.'#13#10);
  Check('U2 upload de un .dpk: projectNote', Nota(R), Copy(R, 1, 300));
  var Dpr := Dir + '\Fixture.dpr';
  BytesDpr := Crudo(Dpr);
  // con el fichero ya CERRADO: subirlo con mi handle abierto daba SYS-027
  R := Sube(Dpr, BytesDpr);
  Check('U3 upload de un .dpr: projectNote', Nota(R), Copy(R, 1, 300));
  R := Sube(Dir + '\notas.txt', 'hola'#13#10);
  Check('U4 control: un .txt no lleva projectNote', TJson.De(R).Trae('written') and not TJson.De(R).Trae('projectNote'),
    Copy(R, 1, 300));
  R := Llama('delphi_build', ['project', Proyecto, 'platform', 'Win64'], 600);
  Check('U5 el .dproj resubido con sus bytes sigue compilando', TJson.De(R)['success'].Si,
    BoolToStr(TJson.De(R)['firstError'].Algo or (Copy(R, 1, 400) <> ''), True));
end;

initialization
  Apunta('upload_nota_proyecto_1213', 'upload dice que el build juzga un fichero de proyecto 1213', TUploadNotaProyecto1213);

end.
