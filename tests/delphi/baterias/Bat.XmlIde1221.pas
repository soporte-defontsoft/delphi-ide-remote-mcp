unit Bat.XmlIde1221;

{ Todo fichero que el IDE carga como XML (.dproj, .groupproj, .deployproj) lo juzga el parser del IDE (MSXML 6)
  antes de que el servidor lo escriba (1.22.1). La 1.22.0 lo prometia en el CHANGELOG para "el guardado que llama
  todo escritor de un fichero de proyecto", pero el juez vivia en PatchSaveConSuSalto, el de los editores del
  .dproj, y cinco escritores guardaban sin el (revisor Opus de la 1.22.0, H5): add-project / remove-project del
  .groupproj, la mudanza que re-apunta un .dproj o un .groupproj, el .dproj de delphi_create y el create de un
  changeset. Ahora lo pregunta PatchSaveText, el escritor de abajo, por la clase de fichero (Lsp.Extensiones.EsXmlDelIde).

    X0 control: un changeset crea un .deployproj bien formado (commit, y el fichero esta)
    X1 el preview de un changeset que crea un .deployproj que MSXML no carga (R&D sin escapar): CFG-142, con la linea
       (ROJA contra la 1.22.0: preview limpio)
    X2 ...y el commit lo niega: el fichero no existe (ROJA: lo escribia)
    X0-X2 creaban un .dproj hasta que la 1.26 dejo de crearlo por un changeset (EDIT-128 al apilarlo, CI4 de
    test_capacidades_126): X2 pasaba entonces por la negativa del stage, no por MSXML. El manifiesto sigue por el
    mismo juez (EsXmlDelIde).
    X3 add-project sobre un .groupproj con R&D sin escapar: CFG-142 y el grupo byte a byte (ROJA: lo guardaba)

  De tests\python\test_xml_ide_1221.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  DPROJ_BUENO = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10'    ' +
      '<PropertyGroup>'#13#10'        <ProjectGuid>{0B3A6C2E-5D1F-4A7B-9C8D-2E4F6A8B0C1D}</ProjectGuid>'#13#10'    ' +
      '</PropertyGroup>'#13#10'</Project>'#13#10;
  GRUPO_MALO = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10'    ' +
      '<PropertyGroup>'#13#10'        <ProjectGuid>{8CE8EDB2-1C71-4284-B6E5-466F36010B99}</ProjectGuid>'#13#10'        ' +
      '<Description>R&D</Description>'#13#10'    </PropertyGroup>'#13#10'    <ProjectExtensions>'#13#10'        ' +
      '<Borland.Personality>Default.Personality.12</Borland.Personality>'#13#10'        <Borland.ProjectType/>'#13#10'  ' +
      '      <BorlandProject>'#13#10'            <Default.Personality/>'#13#10'        </BorlandProject>'#13#10'    ' +
      '</ProjectExtensions>'#13#10'    <Import Project="$(BDS)\Bin\CodeGear.Group.Targets" ' +
      'Condition="Exists(''$(BDS)\Bin\CodeGear.Group.Targets'')"/>'#13#10'</Project>'#13#10;

type
  TXmlIde1221 = class(TPrueba)
  strict private
    function Cs(const Args: array of const): string;
    function Begin_: string;
  public
    procedure Mide; override;
  end;

function TXmlIde1221.Cs(const Args: array of const): string;
begin
  Result := Llama('delphi_changeset', Args);
end;

function TXmlIde1221.Begin_: string;
begin
  var R := Cs(['command', 'begin']);
  Exige(Abre(R, SN_CHANGESET_BEGUN_FMT), Copy(R, 1, 300));
  Result := IdDeChangeset(R);
end;

procedure TXmlIde1221.Mide;
begin
  Arranca(['DELPHI_MCP_ROOTS=' + Base], 600);
  var DprojMalo := DPROJ_BUENO.Replace('</ProjectGuid>', '</ProjectGuid>'#13#10'        <Description>R&D</Description>');
  var Bueno := Base + '\Bueno.deployproj';
  var Cid := Begin_;
  Cs(['command', 'stage', 'id', Cid, 'kind', 'create', 'path', Bueno, 'content', DPROJ_BUENO]);
  // el commit pide un preview limpio antes (CHSET-016)
  Cs(['command', 'preview', 'id', Cid]);
  var R := Cs(['command', 'commit', 'id', Cid]);
  Check('X0 control: un changeset crea un .deployproj bien formado', Abre(R, SN_CHANGESET_COMMITTED_FMT) and Existe(Bueno),
    Copy(R, 1, 300));
  var Malo := Base + '\Malo.deployproj';
  Cid := Begin_;
  R := Cs(['command', 'stage', 'id', Cid, 'kind', 'create', 'path', Malo, 'content', DprojMalo]);
  Check('fixture: el create del manifiesto se apila (no es la negativa de un proyecto)', not Fallo(R), Copy(R, 1, 300));
  R := Cs(['command', 'preview', 'id', Cid]);
  Check('X1 el preview de crear un .deployproj que MSXML no carga dice CFG-142, con la linea',
    Es(R, SR_PATCH_XML_MAL_FORMADO_FMT) and R.Contains('line 4'), Copy(R, 1, 400));
  R := Cs(['command', 'commit', 'id', Cid]);
  // lo que lo para es CHSET-016 (el preview no salio limpio), no el juez MSXML del escritor: X2 lo dice y lo exige; el juez
  // del escritor lo mide X3 (revisor de baterias de la 1.27: solo miraba que el fichero no existiera)
  Check('X2 ...y el commit, sin un preview limpio, lo niega (CHSET-016): el fichero no existe', Rechazado(R) and
    Abre(R, SR_CHANGESET_NOT_PREVIEWED) and not Existe(Malo), Copy(R, 1, 400));
  R := Llama('delphi_create', ['kind', 'project-console', 'name', 'App', 'dir', Base + '\app']);
  Check('fixture: el proyecto que entra en el grupo (delphi_create)', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  var Grupo := Base + '\Todo.groupproj';
  EscribeCrudo(Grupo, #$EF#$BB#$BF + AUtf8(GRUPO_MALO));
  var Antes := Crudo(Grupo);
  R := Llama('delphi_config', ['project', Grupo, 'command', 'add-project', 'path', Base + '\app\App.dproj']);
  Check('X3 add-project sobre un .groupproj con R&D sin escapar: CFG-142 y el grupo byte a byte',
    Es(R, SR_PATCH_XML_MAL_FORMADO_FMT) and (Crudo(Grupo) = Antes), Copy(R, 1, 400));
end;

initialization
  Apunta('xml_ide_1221', 'juez XML del IDE en todo escritor (1.22.1)', TXmlIde1221);

end.
