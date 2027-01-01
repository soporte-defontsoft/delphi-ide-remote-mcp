unit Bat.BuildDprojTruncado1214;

{ Un .dproj a medias no se compila: BUILD-055 (1.21.4). Hermes (21-oct-2026) subio un .dproj
  por trozos, lo corto antes del final y el build contesto BUILD-046 "plataforma no habilitada":
  el bloque <Platforms> va al final del fichero, y sin el todo parece no declarado. Ahora el build
  dice que el fichero no cierra su <Project> y como reponerlo, antes de juzgar nada.

    B1  el proyecto entero compila (control)
    B2  el .dproj cortado al 60%: BUILD-055, nada compilado, y la negativa dice como reponerlo
    B3  repuesto byte a byte: compila otra vez
    B4  cortado por un delphi_upload offset=0 (deja una copia del entero): BUILD-055 dice COMO
        reponerla (delphi_delete + delphi_move sin copy=true), y siguiendo el mensaje queda byte
        a byte y compila (Hermes, dirigido de la 1.22.0: "Restore the copy from __delphi-patch"
        no decia con que tool; ROJA contra rel1220j en el mensaje)

  B2 es ROJA contra 1.21.3: segun donde corte el fichero, BUILD-046 (Hermes: sin el bloque
  <Platforms>, que va al final) o BUILD-017 "XML that cannot be followed" (aqui, al 60%: un
  PropertyGroup sin cerrar), ninguno dice que el fichero esta a medias ni como reponerlo.

  De tests\python\test_build_dproj_truncado_1214.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TBuildDprojTruncado1214 = class(TPrueba)
  public
    procedure Mide; override;
  end;

procedure TBuildDprojTruncado1214.Mide;
var
  Entero: string;
begin
  Arranca(['DELPHI_MCP_ROOTS=' + Base], 600);
  var Dir := Base + '\p';
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', 'Fixture', 'dir', Dir]);
  Check('fixture creada', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  var Dproj := Dir + '\Fixture.dproj';
  Entero := Crudo(Dproj);
  var J := TJson.De(Llama('delphi_build', ['project', Dproj, 'platform', 'Win64', 'config', 'Release'], 600));
  Check('B1 control: el proyecto entero compila', J['success'].Si, Copy(J.Txt, 1, 300));
  EscribeCrudo(Dproj, Copy(Entero, 1, Trunc(Length(Entero) * 0.6)));
  R := Llama('delphi_build', ['project', Dproj, 'platform', 'Win64', 'config', 'Release'], 600);
  Check('B2 el .dproj cortado al 60%: BUILD-055 y como reponerlo', Rechazado(R) and Es(R, SR_BUILD_DPROJ_INCOMPLETO_FMT) and
    R.Contains(PAPELERA), Copy(R, 1, 400));
  EscribeCrudo(Dproj, Entero);
  J := TJson.De(Llama('delphi_build', ['project', Dproj, 'platform', 'Win64', 'config', 'Release'], 600));
  Check('B3 repuesto byte a byte: compila otra vez', J['success'].Si, Copy(J.Txt, 1, 300));
  var Corto := EnBase64(Copy(Entero, 1, Trunc(Length(Entero) * 0.6)));
  var Copia := TJson.De(Llama('delphi_upload', ['path', Dproj, 'offset', 0, 'chunkbase64', Corto]))['backup'];
  Check('B4 un upload offset=0 a medias deja la copia del entero', Copia.Txt <> '', Copia.Txt);
  R := Llama('delphi_build', ['project', Dproj, 'platform', 'Win64', 'config', 'Release'], 600);
  Check('B4 ...BUILD-055 dice como reponerla: delphi_delete y delphi_move sin copy=true', Rechazado(R) and
    Es(R, SR_BUILD_DPROJ_INCOMPLETO_FMT) and R.Contains('delphi_delete') and R.Contains('delphi_move'), Copy(R, 1, 500));
  var R1 := Llama('delphi_delete', ['path', Dproj]);
  var R2 := Llama('delphi_move', ['path', Copia.Txt, 'dest', Dproj]);
  var Repuesto: string := '';
  if Existe(Dproj) then
  begin
    Repuesto := Crudo(Dproj);
  end;
  Check('B4 ...siguiendo el mensaje queda byte a byte', Repuesto = Entero,
    Format('%s | %s', [Copy(R1, 1, 150), Copy(R2, 1, 150)]));
  J := TJson.De(Llama('delphi_build', ['project', Dproj, 'platform', 'Win64', 'config', 'Release'], 600));
  Check('B4 ...y compila', J['success'].Si, Copy(J.Txt, 1, 300));
end;

initialization
  Apunta('build_dproj_truncado_1214', 'build dproj truncado 1214', TBuildDprojTruncado1214);

end.
