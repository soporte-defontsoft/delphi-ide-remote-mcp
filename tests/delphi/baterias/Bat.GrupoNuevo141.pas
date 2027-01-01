unit Bat.GrupoNuevo141;

{ 1.41 (C4): un grupo de proyectos nace con delphi_create kind=project-group.

  Ninguna tool lo hacia: dos clientes de prueba tardaron seis llamadas en tener uno, escribiendolo a mano. El juez, un grupo
  que escribio el IDE (un ejemplo de RAD Studio con dos proyectos): con los mismos, el nuestro es igual salvo el GUID.

    G1 add-project sobre un grupo que no esta: dice como nace uno, y no crea nada
    G2 project-group: CREATE-043, vacio; con la extension puesta, el mismo nombre, y no se sobrescribe
    G3 con dos proyectos, igual que el del IDE
    G4 sin ninguno otra vez, y otra vez con ellos: igual que el del IDE
    G5 negativas, sin crear nada: una carpeta relativa, un nombre que no es de fichero, fuera de las raices, content
    G6 uno sin proyectos escrito a mano, con el ItemGroup vacio detras de otra etiqueta: el que entra, dentro, y el XML entero

  De tests\python\test_grupo_nuevo_141.py. }

interface

implementation

uses
  System.SysUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF} // como lee TextoUtf8

const
  DEL_IDE = '''
    <Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
        <PropertyGroup>
            <ProjectGuid>{GUID}</ProjectGuid>
        </PropertyGroup>
        <ItemGroup>
            <Projects Include="Uno\Uno.dproj">
                <Dependencies/>
            </Projects>
            <Projects Include="Dos\Dos.dproj">
                <Dependencies/>
            </Projects>
        </ItemGroup>
        <ProjectExtensions>
            <Borland.Personality>Default.Personality.12</Borland.Personality>
            <Borland.ProjectType/>
            <BorlandProject>
                <Default.Personality/>
            </BorlandProject>
        </ProjectExtensions>
        <Target Name="Uno">
            <MSBuild Projects="Uno\Uno.dproj"/>
        </Target>
        <Target Name="Uno:Clean">
            <MSBuild Projects="Uno\Uno.dproj" Targets="Clean"/>
        </Target>
        <Target Name="Uno:Make">
            <MSBuild Projects="Uno\Uno.dproj" Targets="Make"/>
        </Target>
        <Target Name="Dos">
            <MSBuild Projects="Dos\Dos.dproj"/>
        </Target>
        <Target Name="Dos:Clean">
            <MSBuild Projects="Dos\Dos.dproj" Targets="Clean"/>
        </Target>
        <Target Name="Dos:Make">
            <MSBuild Projects="Dos\Dos.dproj" Targets="Make"/>
        </Target>
        <Target Name="Build">
            <CallTarget Targets="Uno;Dos"/>
        </Target>
        <Target Name="Clean">
            <CallTarget Targets="Uno:Clean;Dos:Clean"/>
        </Target>
        <Target Name="Make">
            <CallTarget Targets="Uno:Make;Dos:Make"/>
        </Target>
        <Import Project="$(BDS)\Bin\CodeGear.Group.Targets" Condition="Exists('$(BDS)\Bin\CodeGear.Group.Targets')"/>
    </Project>

    ''';
  LOS_DOS: array [0 .. 1] of string = ('Uno', 'Dos');

type
  TGrupoNuevo141 = class(TPrueba)
  strict private
    FGrupo: string;
    function Cfg(const AComando: string; const APath: string = ''): string;
    function Crea(const ANombre, ADir: string; const AContent: string = ''): string;
    function ComoElDelIde: Boolean;
    function ConLosDos(const AComando: string; var ADicho: string): Boolean;
    function SinProyectos: Boolean;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TGrupoNuevo141.SitioDelExe: string;
begin
  Result := 'srv';
end;

function TGrupoNuevo141.Cfg(const AComando, APath: string): string;
begin
  if APath = '' then
    Result := Llama('delphi_config', ['command', AComando, 'project', FGrupo])
  else
    Result := Llama('delphi_config', ['command', AComando, 'project', FGrupo, 'path', APath]);
end;

function TGrupoNuevo141.Crea(const ANombre, ADir, AContent: string): string;
begin
  if AContent = '' then
    Result := Llama('delphi_create', ['kind', 'project-group', 'name', ANombre, 'dir', ADir])
  else
    Result := Llama('delphi_create', ['kind', 'project-group', 'name', ANombre, 'dir', ADir, 'content', AContent]);
end;

function TGrupoNuevo141.ComoElDelIde: Boolean;
begin
  Result := TRegEx.Replace(TextoUtf8(FGrupo), '<ProjectGuid>\{[0-9A-F-]{36}\}', '<ProjectGuid>{GUID}') = DEL_IDE;
end;

{ Esa orden, con cada uno de los dos: si ninguna falla, con lo que dijeron en ADicho. }
function TGrupoNuevo141.ConLosDos(const AComando: string; var ADicho: string): Boolean;
begin
  Result := True;
  for var N in LOS_DOS do
  begin
    var R := Cfg(AComando, Format('%0:s\%0:s.dproj', [N]));
    Result := Result and not Fallo(R);
    ADicho := ADicho + Copy(R, 1, 200) + ' ';
  end;
end;

function TGrupoNuevo141.SinProyectos: Boolean;
begin
  var V := TJson.De(Cfg('view'))['projects'];
  Result := V.EsLista and (Length(V.Lista) = 0);
end;

procedure TGrupoNuevo141.Mide;
begin
  Arranca;
  FGrupo := Jaula + '\Todo-junto.groupproj';
  for var N in LOS_DOS do
  begin
    var R := Llama('delphi_create', ['kind', 'project-console', 'name', N, 'dir', Jaula + '\' + N]);
    Check(Format('fixture: el proyecto %s nace', [N]), not Fallo(R), Copy(R, 1, 300));
  end;
  var R := Cfg('add-project', 'Uno\Uno.dproj');
  Check('G1 add-project sobre un grupo que no esta: CFG-094 con como nace uno, y no crea nada',
    Abre(R, SR_CFG_NO_EXISTE_PROYECTO_FMT) and R.Contains('delphi_create kind=project-group') and not Existe(FGrupo), Copy(R, 1, 500));
  R := Crea('Todo-junto', Jaula);
  Check('G2 project-group: CREATE-043, y un grupo vacio', Abre(R, SK_CREATE_GRUPO_FMT) and Existe(FGrupo) and SinProyectos,
    Copy(R, 1, 300));
  var Antes := Crudo(FGrupo);
  R := Crea('Todo-junto.groupproj', Jaula);
  Check('G2 ...otra vez, con la extension puesta: CREATE-027, y el que habia sigue',
    Abre(R, SR_CREATE_YA_EXISTE_SOBREESCRIBE_FMT) and (Crudo(FGrupo) = Antes), Copy(R, 1, 300));
  var Dicho := '';
  var Bien := ConLosDos('add-project', Dicho);
  Check('G3 con dos proyectos, igual que el que escribe el IDE', Bien and ComoElDelIde, Dicho);
  Dicho := '';
  Bien := ConLosDos('remove-project', Dicho) and SinProyectos;
  Bien := ConLosDos('add-project', Dicho) and Bien;
  Check('G4 sin ninguno otra vez, y otra vez con ellos: igual que el del IDE', Bien and ComoElDelIde, Dicho);
  var Habia := Length(Ficheros(Jaula, '*'));
  R := Crea('Otro', 'sub');
  var R2 := Crea('a\b', Jaula);
  var R3 := Crea('Otro', Base);
  var R4 := Crea('Otro', Jaula, 'x');
  Check('G5 negativas: carpeta relativa, un nombre que no es de fichero, fuera de las raices y content: cada una la suya, y nada creado',
    Abre(R, SR_CREATE_SUELTO_DIR) and Abre(R2, SR_CREATE_SUELTO_NOMBRE_FMT) and Abre(R3, SR_JAIL_FMT) and
    Abre(R4, SR_CREATE_NO_VA_CON_KIND_FMT) and (Length(Ficheros(Jaula, '*')) = Habia) and not Existe(Base + '\Otro.groupproj'),
    Dice([Copy(R, 1, 200), Copy(R2, 1, 200), Copy(R3, 1, 200), Copy(R4, 1, 200)]));
  EscribeCrudo(FGrupo, StringReplace(Antes, '    </PropertyGroup>'#13#10, '    </PropertyGroup><ItemGroup/>'#13#10, []));
  R := Cfg('add-project', 'Uno\Uno.dproj');
  Check('G6 un ItemGroup vacio detras de otra etiqueta: el proyecto entra y el fichero sigue siendo XML', not Fallo(R) and
    Crudo(FGrupo).Contains('</PropertyGroup>'#13#10'    <ItemGroup>') and Crudo(FGrupo).Contains('<Projects Include="Uno\Uno.dproj">'),
    Copy(R, 1, 300) + ' ' + Copy(Crudo(FGrupo), 1, 500));
end;

initialization
  Apunta('grupo_nuevo_141', 'grupo nuevo 1.41', TGrupoNuevo141);

end.
