unit Bat.XmlFamilia1201;

{ 1.20.1 - the project XML family on one parse (Lsp.Dproj): what an agent
  sees change, one check per line of the CHANGELOG. Each F1..F7 is RED
  against 7a3733d (the binary before the family moved onto the core: run this
  battery with that exe as argument) and green now; F8 guards the hole the
  review of the diff found in the new core before any commit.

    F1  add-platform finds a platform written in single quotes: it flips it,
        it does not add a second one
    F2  a platform inside a comment is not declared: remove-platform says so
        and writes nothing
    F3  set-version changes FileVersion only as a key of VerInfo_Keys, not the
        same text inside a build event
    F4  add-deployfile adds the manifest's <Import> to a .dproj whose
        CodeGear.Delphi.Targets import has its Condition first
    F5  remove-unit takes out a DCCReference written in single quotes
    F6  moving a folder sees a path in a single-quoted attribute, and not one
        inside a comment: since V19 (1.23) a move re-points nothing and the note
        COUNTS them (MOVE-023: one path, the attribute; it used to rewrite it)
    F7  add-project appends to the group's aggregate target written "build",
        not a second "Build"
    F8  a build event behind an unclosed tag inside a comment is still seen:
        the build skips it (it does not run)

  De tests\python\test_xml_familia_1201.py. }

interface

implementation

uses
  System.SysUtils, System.IOUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  BLOQUE = '<VerInfo_MajorVer>1</VerInfo_MajorVer>'#13#10'        ' +
      '<VerInfo_Keys>FileVersion=1.0.0.0;ProductVersion=1.0.0.0</VerInfo_Keys>'#13#10'        <PostBuildEvent>echo ' +
      'FileVersion=1.0.0.0</PostBuildEvent>'#13#10'        ';

type
  TXmlFamilia1201 = class(TPrueba)
  strict private
    function Proyecto(const Nombre: string; const Dir: string = ''): string;
    function Reescribe(const Fichero: string; const Cambio: TFunc<string, string>): string;
    function Config(const Dproj: string; const Kw: array of const): string;
    function AnclaCondicionDelante(X: string): string;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TXmlFamilia1201.SitioDelExe: string;
begin
  Result := '';
end;

function TXmlFamilia1201.Proyecto(const Nombre: string; const Dir: string = ''): string;
begin
  var D := IfThen(Dir <> '', Dir, Base + '\' + Nombre);
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', Nombre, 'dir', D]);
  Check(Format('%s creado', [Nombre]), Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  Result := D + '\' + Nombre + '.dproj';
end;

function TXmlFamilia1201.Reescribe(const Fichero: string; const Cambio: TFunc<string, string>): string;
begin
  var B := Crudo(Fichero);
  var Bom := B.StartsWith('ï»¿');
  var X := SinMarca(DeUtf8(B));
  var Y := Cambio(X);
  Exige(Y <> X, 'el cambio no cambio nada: la fixture no mide');
  EscribeCrudo(Fichero, IfThen(Bom, 'ï»¿', '') + AUtf8(Y));
  Result := Y;
end;

function TXmlFamilia1201.Config(const Dproj: string; const Kw: array of const): string;
begin
  Result := Llama('delphi_config', Une(Kw, ['project', Dproj]));
end;

function TXmlFamilia1201.AnclaCondicionDelante(X: string): string;
begin
  X := TRegEx.Replace(X, '[ \t]*<Import[^>]*\.deployproj[^>]*/>\r?\n', '');
  Result := TRegEx.Replace(X, '<Import Project="(\$\(BDS\)\\Bin\\CodeGear\.Delphi\.Targets)" Condition="([^"]*)"\s*/>',
    '<Import Condition="$2" Project="$1"/>');
end;

procedure TXmlFamilia1201.Mide;
begin
  Arranca(['DELPHI_MCP_ROOTS=' + Base], 600);
  // F1 una plataforma en comillas simples
  var P1 := Proyecto('Fam1');
  Reescribe(P1, function(X: string): string
begin
  Result := TRegEx.Replace(X, '<Platform value="Win64">\w+</Platform>', '<Platform value=''Win64''>False</Platform>');
end);
  var R := Config(P1, ['command', 'add-platform', 'platform', 'Win64']);
  var X := TalCual(P1);
  Check('F1 add-platform la encuentra y la habilita (CFG: ya estaba declarada)',
    Abre(R, SN_CFG_HABILITADA_PLATAFORMA_ESTABA_DECLARAD_FMT), Copy(R, 1, 300));
  Check('F1 ...en su sitio: UNA sola Win64 en el bloque, y activa', (Length(Todas(X, '<Platform value=.Win64.>')) = 1) and
    X.Contains('<Platform value=''Win64''>True</Platform>'), Junta(Todas(X, '<Platform value=.Win64.>\w*</Platform>')));
  // F2 una plataforma dentro de un comentario
  var P2 := Proyecto('Fam2');
  X := Reescribe(P2, function(X: string): string
begin
  Result := StringReplace(X, '<Platforms>', '<Platforms>'#13#10'            <!-- <Platform value="OSX64">True</Platform> -->',
    []);
end);
  R := Config(P2, ['command', 'remove-platform', 'platform', 'OSX64']);
  Check('F2 remove-platform: la comentada no esta declarada', Abre(R, SN_CFG_PLATAFORMA_ESTA_DECLARADA_PROYECTO_FMT),
    Copy(R, 1, 300));
  Check('F2 ...y no se escribe nada (el comentario sigue diciendo True)', TalCual(P2) = X, '');
  // F3 set-version y un evento que dice FileVersion=
  var P3 := Proyecto('Fam3');
  Reescribe(P3, function(X: string): string
begin
  Result := TRegEx.Create('(<PropertyGroup Condition=\"''\$\(Base\)''!=''''\">\s*)').Replace(X, '${1}' +
    BLOQUE.Replace('\', '\\'), 1);
end);
  R := Config(P3, ['command', 'set-version', 'version', '2.3.4.5']);
  X := TalCual(P3);
  Check('F3 set-version contesta', Abre(R, SN_CONFIG_VERSION_OK_FMT), Copy(R, 1, 300));
  Check('F3 la clave de VerInfo_Keys cambia', X.Contains('FileVersion=2.3.4.5;ProductVersion=2.3.4.5</VerInfo_Keys>'),
    Junta(Todas(X, '<VerInfo_Keys>.*?</VerInfo_Keys>')));
  Check('F3 ...y el evento de build NO', X.Contains('<PostBuildEvent>echo FileVersion=1.0.0.0</PostBuildEvent>'),
    Junta(Todas(X, '<PostBuildEvent>.*?</PostBuildEvent>')));
  // F4 el ancla del Deploy con la Condition delante
  var P4 := Proyecto('Fam4');
  X := Reescribe(P4, AnclaCondicionDelante);
  Check('F4 la fixture: el ancla con la Condition delante y sin el Import del manifiesto',
    TRegEx.Match(X, '<Import Condition="[^"]*" Project="\$\(BDS\)\\Bin\\CodeGear\.Delphi\.Targets"').Success and
    not X.ToLower.Contains('.deployproj'), '');
  var DEP := ExtractFileDir(P4) + '\Fam4.deployproj';
  if Existe(DEP) then
    Borra(DEP);
  var Dato := ExtractFileDir(P4) + '\dato.txt';
  EscribeDos(Dato, 'x');
  // la plataforma, declarada como el IDE: no se escribe para una que el proyecto no tiene (A14 de la 1.23)
  Config(P4, ['command', 'add-platform', 'platform', 'Linux64']);
  R := Config(P4, ['command', 'add-deployfile', 'platform', 'Linux64', 'path', Dato]);
  X := TalCual(P4);
  Check('F4 add-deployfile contesta', Abre(R, SN_CONFIG_DEPLOY_ADDED_FMT), Copy(R, 1, 300));
  Check('F4 ...y el .dproj importa ya el manifiesto (sin el, el Deploy cae en MSB4057)',
    TRegEx.Match(X, '<Import Project="\$\(MSBuildProjectName\)\.deployproj"').Success, Junta(Todas(X, '<Import[^>]*>')));
  // F5 un DCCReference en comillas simples
  var P5 := Proyecto('Fam5');
  var U5 := ExtractFileDir(P5) + '\UFam5.pas';
  Escribe(U5, 'unit UFam5;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10);
  R := Config(P5, ['command', 'add-unit', 'path', U5]);
  Reescribe(P5, function(X: string): string
begin
  Result := X.Replace('<DCCReference Include="UFam5.pas"/>', '<DCCReference Include=''UFam5.pas''/>');
end);
  R := Config(P5, ['command', 'remove-unit', 'path', U5]);
  X := TalCual(P5);
  Check('F5 remove-unit contesta', R.Contains('UFam5') and not Es(R, SN_UNIT_ABSENT_FMT), Copy(R, 1, 300));
  Check('F5 ...y el DCCReference en comillas simples se va del .dproj', not X.Contains('UFam5'),
    Junta(Todas(X, '<DCCReference[^>]*>')));
  // F6 la mudanza: un atributo en comillas simples y un comentario
  var D6 := Base + '\f6';
  var P6 := Proyecto('Fam6', D6 + '\P');
  CreaCarpeta(D6 + '\shared');
  EscribeDos(D6 + '\shared\R.rc', '// rc'#13#10);
  Reescribe(P6, function(X: string): string
begin
  Result := StringReplace(X, '    <ItemGroup>', '    <!-- ' +
      '<PropertyGroup><DCC_IncludePath>..\shared</DCC_IncludePath></PropertyGroup> -->'#13#10'    <ItemGroup>'#13#10'   ' +
      '     <RcCompile Include=''..\shared\R.rc''><Form>R.res</Form></RcCompile>', []);
end);
  var Antes6 := Crudo(P6);
  R := Llama('delphi_move', ['path', D6 + '\P', 'dest', D6 + '\sub\P']);
  var P6N := D6 + '\sub\P\Fam6.dproj';
  Check('F6 la carpeta se mueve, con el .dproj byte a byte', TFile.Exists(P6N) and (Crudo(P6N) = Antes6), Copy(R, 1, 300));
  Check('F6 la nota cuenta UNA ruta: la del atributo en comillas simples, no la del comentario',
    Es(R, SN_REFERENCIAS_CRUZAN_FMT) and R.Contains(Format('Fam6.dproj (1 %s)', [SF_CRUZA_RUTAS])), Cola(R, 500));
  // F7 el agregado del grupo escrito "build"
  var D7 := Base + '\f7';
  var A7 := Proyecto('Fam7a', D7 + '\a');
  var B7 := Proyecto('Fam7b', D7 + '\b');
  var G7 := D7 + '\Grupo.groupproj';
  Escribe(G7, '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10'    <ItemGroup>'#13#10'     ' +
      '   <Projects Include="a\Fam7a.dproj">'#13#10'            <Dependencies/>'#13#10'        </Projects>'#13#10'    ' +
      '</ItemGroup>'#13#10'    <Target Name="Fam7a">'#13#10'        <MSBuild Projects="a\Fam7a.dproj"/>'#13#10'    ' +
      '</Target>'#13#10'    <Target Name="build">'#13#10'        <CallTarget Targets="Fam7a"/>'#13#10'    ' +
      '</Target>'#13#10'</Project>'#13#10);
  R := Config(G7, ['command', 'add-project', 'path', B7]);
  X := TalCual(G7);
  var Builds := Todas(X, '(?i)' + '<Target Name="build"');
  Check('F7 add-project contesta', Abre(R, SN_GRUPO_ANADIDO_FMT), Copy(R, 1, 300));
  Check('F7 ...un solo agregado build (msbuild no distingue mayusculas), con los dos', (Length(Builds) = 1) and
    X.Contains('<CallTarget Targets="Fam7a;Fam7b"/>'), Dice([Junta(Builds), Junta(Todas(X, '<CallTarget[^>]*>'))]));
  // F8 un evento detras de una etiqueta sin cerrar en un comentario
  var P8 := Proyecto('Fam8');
  var Marca := ExtractFileDir(P8) + '\marca.txt';
  Reescribe(P8, function(X: string): string
begin
  Result := StringReplace(X, '    <ItemGroup>', '    <!-- <PostBuildEvent> -->'#13#10'    ' +
      '<PropertyGroup><PostBuildEvent>copy /y "$(MSBuildProjectFullPath)" ' +
      '"$(MSBuildProjectDirectory)\marca.txt"</PostBuildEvent></PropertyGroup>'#13#10'    <ItemGroup>', []);
end);
  var Sale := Llama('delphi_build', ['project', P8, 'platform', 'Win64', 'config', 'Debug'], 600);
  var J := TJson.De(Sale);
  Check('F8 compila', J['success'].Si, Copy(Sale, 1, 300));
  Check('F8 el evento escondido se ve: el build lo SALTA y lo dice',
    not MatchStr(J['buildEventsSkipped'].Txt, ['', BoolToStr(False, True), Junta(nil)]), Copy(Sale, 1, 400));
  Check('F8 ...y no se ejecuta (sin marca)', not Existe(Marca), Marca);
  Cierra(Srv);
end;

initialization
  Apunta('xml_familia_1201', 'xml-familia-1201 battery', TXmlFamilia1201);

end.
