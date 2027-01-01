unit Bat.Mudanza;

{ La mudanza de un proyecto y los grupos de proyectos (1.6.0).

  Lo que paso el 24-sep-2026 reorganizando el repo por las tools: mover el
  servidor un nivel mas adentro lo dejo sin compilar - 16 `in '..\vendor'` del
  .dpr, 16 DCCReference, un ($I) y los search paths -, y el .groupproj de la raiz
  seguia apuntando al sitio viejo, sin una tool que editara un grupo. Aqui:

    G  delphi_config add-project / remove-project en un .groupproj: lo que
       escribe "Add existing project" del IDE (item, tres targets, agregados)
    M  delphi_move de la carpeta de un proyecto un nivel mas adentro, como un
       operador (V19 de la 1.23): NADA se re-apunta y la nota nombra cada
       fichero que cruza el borde, dentro y fuera, con lo que cruza (MOVE-023);
       lo que la nota manda (fix-references, corregir el ($I)) y COMPILA
    C  la copia de una carpeta: tampoco re-apunta, lo dice; un proyecto se
       copia como cualquier carpeta
    F  fix-references: lo movido por fuera de las tools se busca por su nombre;
       una coincidencia se re-apunta, varias se dicen y no se adivina

  De tests\python\test_mudanza.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.IOUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  GRUPO_VACIO = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10'    ' +
      '<PropertyGroup>'#13#10'        <ProjectGuid>{8CE8EDB2-1C71-4284-B6E5-466F36010B99}</ProjectGuid>'#13#10'    ' +
      '</PropertyGroup>'#13#10'    <ProjectExtensions>'#13#10'        ' +
      '<Borland.Personality>Default.Personality.12</Borland.Personality>'#13#10'        <Borland.ProjectType/>'#13#10'  ' +
      '      <BorlandProject>'#13#10'            <Default.Personality/>'#13#10'        </BorlandProject>'#13#10'    ' +
      '</ProjectExtensions>'#13#10'    <Import Project="$(BDS)\Bin\CodeGear.Group.Targets" ' +
      'Condition="Exists(''$(BDS)\Bin\CodeGear.Group.Targets'')"/>'#13#10'</Project>'#13#10;

type
  TMudanza = class(TPrueba)
  strict private
    function Ruta(const P: TArray<string>): string;
    function Leer(const P: TArray<string>): string;
    function BytesDe(const P: TArray<string>): string;
    function Reapuntadas(const R: string): Integer;
    function Cruza(const R: string; const P: TArray<string>): string;
    function Cuenta(const Pares: TArray<string>): string;
    function XmlValido(const P: string): Boolean;
    procedure Guarda(const ElTexto: string; const P: TArray<string>);
    function GrupoConDeps(const Nombre: string): string;
  public
    procedure Mide; override;
  end;

function TMudanza.Ruta(const P: TArray<string>): string;
begin
  Result := Jaula + '\' + string.Join('\', P);
end;

function TMudanza.Leer(const P: TArray<string>): string;
begin
  try
    Exit(TextoUtf8(Ruta(P)));
  except
    Exit(Format('(no existe %s)', [string.Join('\', P)]));
  end;
end;

function TMudanza.BytesDe(const P: TArray<string>): string;
begin
  Result := Crudo(Ruta(P));
end;

{ Cuantas re-apunto fix-references: el primer %d de SN_ARREGLA_FMT, leido en SU mensaje (el de su etiqueta); None si no lo trae. }
function TMudanza.Reapuntadas(const R: string): Integer;
begin
  var M := TRegEx.Match(IfThen(R <> '', R, ''), Format('\[%s\] fix-references of .*?: (\d+) re-pointed,',
    [Etiqueta(SN_ARREGLA_FMT)]));
  if M.Success then
    Result := StrToInt(M.Groups[1].Value)
  else
    Result := -1;
end;

{ Lo que la nota (MOVE-023 / FILE-046) cuenta de un fichero: el parentesis detras de su ruta entera, como la ensena el servidor; None si no lo nombra. }
function TMudanza.Cruza(const R: string; const P: TArray<string>): string;
begin
  var M := TRegEx.Match(IfThen(R <> '', R, ''), TRegEx.Escape(Virtual(Larga(Ruta(P)))) + ' \((.*?)\)(?=; |\. |$)',
    [roIgnoreCase, roSingleLine]);
  if M.Success then
    Result := M.Groups[1].Value
  else
    Result := '';
end;

{ Lo que la nota dice de un fichero, compuesto con los trozos del catalogo: cuenta((1, 'SF_CRUZA_UNITS'), (1, 'SF_CRUZA_DIRECTIVAS')). }
function TMudanza.Cuenta(const Pares: TArray<string>): string;
begin
  Result := string.Join(', ', Pares);
end;

function TMudanza.XmlValido(const P: string): Boolean;
begin
  Result := XmlBienFormado(P);
end;

procedure TMudanza.Guarda(const ElTexto: string; const P: TArray<string>);
begin
  CreaCarpeta(ExtractFileDir(Ruta(P)));
  Escribe(Ruta(P), Crlf(ElTexto));
end;

function TMudanza.GrupoConDeps(const Nombre: string): string;
begin
  var T4 := GRUPO_VACIO.Replace('    <ProjectExtensions>',
    '    <ItemGroup>'#13#10'        <Projects Include="pkg\Pkg4.dproj">'#13#10'            <Dependencies/>'#13#10'      ' +
        '  </Projects>'#13#10'        <Projects Include="app\App4.dproj">'#13#10'            ' +
        '<Dependencies>pkg\Pkg4.dproj</Dependencies>'#13#10'        </Projects>'#13#10'    </ItemGroup>'#13#10'    ' +
        '<ProjectExtensions>');
  T4 := T4.Replace('</Project>', '    <Target Name="Pkg4">'#13#10'        <MSBuild Projects="pkg\Pkg4.dproj"/>'#13#10'  ' +
      '  </Target>'#13#10'    <Target Name="Pkg4:Clean">'#13#10'        <MSBuild Projects="pkg\Pkg4.dproj" ' +
      'Targets="Clean"/>'#13#10'    </Target>'#13#10'    <Target Name="Pkg4:Make">'#13#10'        <MSBuild ' +
      'Projects="pkg\Pkg4.dproj" Targets="Make"/>'#13#10'    </Target>'#13#10'    <Target Name="App4" ' +
      'DependsOnTargets="Pkg4">'#13#10'        <MSBuild Projects="app\App4.dproj"/>'#13#10'    </Target>'#13#10'    ' +
      '<Target Name="App4:Clean" DependsOnTargets="Pkg4:Clean">'#13#10'        <MSBuild Projects="app\App4.dproj" ' +
      'Targets="Clean"/>'#13#10'    </Target>'#13#10'    <Target Name="App4:Make" DependsOnTargets="Pkg4:Make">'#13#10' ' +
      '       <MSBuild Projects="app\App4.dproj" Targets="Make"/>'#13#10'    </Target>'#13#10'    <Target ' +
      'Name="Build">'#13#10'        <CallTarget Targets="Pkg4;App4"/>'#13#10'    </Target>'#13#10'    <Target ' +
      'Name="Clean">'#13#10'        <CallTarget Targets="Pkg4:Clean;App4:Clean"/>'#13#10'    </Target>'#13#10'    ' +
      '<Target Name="Make">'#13#10'        <CallTarget Targets="Pkg4:Make;App4:Make"/>'#13#10'    </Target>'#13#10'</Project>');
  EscribeCrudo(Ruta(['r4', Nombre]), #$EF#$BB#$BF + AUtf8(T4));
  Result := Ruta(['r4', Nombre]);
end;

procedure TMudanza.Mide;
var
  N: string;
  U: string;
begin
  Arranca([], 600);
  // el mundo
  CreaCarpeta(Ruta(['lib']));
  EscribeDos(Ruta(['lib', 'ULib.pas']), '''
    unit ULib;

    interface

    function Doble(X: Integer): Integer;

    implementation

    function Doble(X: Integer): Integer;
    begin
      Result := X * 2;
    end;

    end.

    ''');
  CreaCarpeta(Ruta(['inc']));
  EscribeDos(Ruta(['inc', 'comun.inc']), '// comun'#10);
  var APP := Ruta(['app']);
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', 'App', 'dir', APP]);
  Check('mundo: el proyecto se crea', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  var Dproj := APP + '\App.dproj';
  R := Llama('delphi_create', ['kind', 'unit', 'name', 'UDentro', 'project', Dproj]);
  R := Llama('delphi_config', ['project', Dproj, 'command', 'add-unit', 'path', Ruta(['lib', 'ULib.pas'])]);
  Check('mundo: la unit de FUERA entra como ..\lib', Leer(['app', 'App.dpr']).Contains('''..\lib\ULib.pas'''), Copy(R, 1, 200));
  R := Llama('delphi_edit', ['path', APP + '\App.dpr', 'old', 'program App;', 'new',
    'program App;'#10#10'{$I ..\inc\comun.inc}']);
  // la salida a ..\bin y el search path a ..\lib: se plantan en el .dproj (ninguna tool escribe una salida con ..), como los
  // dejaria un operador
  var Dp := TalCual(Dproj);
  // ...y un estilo VCL propio de FUERA, como lo escribe el IDE (entre comillas por el espacio): el fichero de un Custom_Styles
  // es una ruta que cruza el borde (revision de la 1.35: no estaba entre los sitios de la mudanza)
  CreaCarpeta(Ruta(['estilos']));
  Escribe(Ruta(['estilos', 'Mi Estilo.vsf']), 'ESTILOFALSO'#13#10);
  Dp := StringReplace(Dp, '<DCC_ExeOutput>.\$(Platform)\$(Config)</DCC_ExeOutput>',
    '<DCC_ExeOutput>..\bin\$(Platform)\$(Config)</DCC_ExeOutput><DCC_UnitSearchPath>..\lib;$(DCC_UnitSearchPath)</DCC_UnitSearchPath><Custom_Styles>&quot;Mi Estilo|VCLSTYLE|..\estilos\Mi Estilo.vsf&quot;</Custom_Styles>', []);
  EscribeCrudo(Dproj, #$EF#$BB#$BF + AUtf8(Dp));
  Check('mundo: salida ..\bin y search path ..\lib plantados', Leer(['app', 'App.dproj']).Contains('..\bin\$(Platform)') and
    Leer(['app', 'App.dproj']).Contains('>..\lib;'), Copy(Leer(['app', 'App.dproj']), 1, 100));
  R := Llama('delphi_create', ['kind', 'project-console', 'name', 'Otro', 'dir', Ruta(['otro'])]);
  R := Llama('delphi_create', ['kind', 'project-console', 'name', 'App', 'dir', Ruta(['dup'])]);
  EscribeCrudo(Ruta(['Todo.groupproj']), #$EF#$BB#$BF + AUtf8(GRUPO_VACIO));
  // lo de FUERA que apunta DENTRO de app: un .inc de app incluido por una unit de fuera, y un proyecto HERMANO (ni arriba ni
  // abajo de app) que lista una unit de app y busca en ella
  EscribeDos(APP + '\dentro.inc', '// dentro'#10);
  CreaCarpeta(Ruta(['fuera']));
  EscribeDos(Ruta(['fuera', 'UFuera.pas']), '''
    unit UFuera;

    interface

    {$I ..\app\dentro.inc}

    implementation

    end.

    ''');
  R := Llama('delphi_create', ['kind', 'project-console', 'name', 'Hermano', 'dir', Ruta(['hermano'])]);
  var Hdproj := Ruta(['hermano', 'Hermano.dproj']);
  Llama('delphi_config', ['project', Hdproj, 'command', 'add-unit', 'path', APP + '\UDentro.pas']);
  var Hp := StringReplace(TalCual(Hdproj), '<DCC_ExeOutput>',
    '<DCC_UnitSearchPath>..\app;$(DCC_UnitSearchPath)</DCC_UnitSearchPath><DCC_ExeOutput>', []);
  EscribeCrudo(Hdproj, #$EF#$BB#$BF + AUtf8(Hp));
  var Grupo := Ruta(['Todo.groupproj']);
  // G: grupos
  R := Llama('delphi_config', ['project', Grupo, 'command', 'add-project', 'path', Dproj]);
  var G := Leer(['Todo.groupproj']);
  Check('G1 add-project: el item, los tres targets y los agregados, como el IDE', Abre(R, SN_GRUPO_ANADIDO_FMT) and
    (Veces('<Projects Include="app\App.dproj">', G) = 1) and (Veces('<MSBuild Projects="app\App.dproj"', G) = 3) and
    G.Contains('<Target Name="App:Clean">') and G.Contains('<Target Name="App:Make">') and
    TRegEx.Match(G, '<Target Name="Build">\s*<CallTarget Targets="App"/>').Success and
    TRegEx.Match(G, '<Target Name="Make">\s*<CallTarget Targets="App:Make"/>').Success, Copy(R, 1, 200) + ' | ' +
    Copy(G, 1, 300));
  R := Llama('delphi_config', ['project', Grupo, 'command', 'add-project', 'path', Ruta(['otro', 'Otro.dproj'])]);
  G := Leer(['Todo.groupproj']);
  Check('G1b ...el segundo se suma a la lista y a los agregados', Abre(R, SN_GRUPO_ANADIDO_FMT) and
    TRegEx.Match(G, '<CallTarget Targets="App;Otro"/>').Success and
    TRegEx.Match(G, '<CallTarget Targets="App:Clean;Otro:Clean"/>').Success, Cola(G, 600));
  var Antes := BytesDe(['Todo.groupproj']);
  R := Llama('delphi_config', ['project', Grupo, 'command', 'add-project', 'path', Dproj]);
  Check('G2 anadir el que ya esta: YA estaba, sin tocar el fichero', Es(R, SN_GRUPO_YA_ESTABA_FMT) and
    (BytesDe(['Todo.groupproj']) = Antes), Copy(R, 1, 200));
  R := Llama('delphi_config', ['project', Grupo, 'command', 'add-project', 'path', Ruta(['dup', 'App.dproj'])]);
  // DENIED: la llamada es buena y la misma llamada volvera a fallar (la regla 11 desde la revision del 27-sep); lo que toca es
  // renombrar uno
  Check('G3 otro proyecto con el MISMO nombre: se niega (dos targets App no caben)', (Resultado(R) = 'DENIED') and
    Es(R, SR_GRUPO_TARGET_DUP_FMT) and (BytesDe(['Todo.groupproj']) = Antes), Copy(R, 1, 200));
  R := Llama('delphi_config', ['project', Grupo, 'command', 'remove-project', 'path', Ruta(['otro', 'Otro.dproj'])]);
  G := Leer(['Todo.groupproj']);
  Check('G4 remove-project: fuera el item, sus targets y su nombre en los agregados', Abre(R, SN_GRUPO_QUITADO_FMT) and
    not G.Contains('Otro') and TRegEx.Match(G, '<CallTarget Targets="App"/>').Success and Existe(Ruta(['otro', 'Otro.dproj'])),
    Copy(R, 1, 200) + ' | ' + Cola(G, 400));
  var J := TJson.De(Llama('delphi_config', ['project', Grupo])).Txt;
  Check('G5 view del grupo: lista su proyecto', Iguales(Cada(TJson.De(J)['projects'].Lista, function(const P: TJson): string
begin
  Result := P['include'].Txt;
end), ['app\App.dproj']), Copy(J, 1, 200));
  R := Llama('delphi_config', ['project', Dproj, 'command', 'add-project', 'path', Ruta(['otro', 'Otro.dproj'])]);
  Check('G6 add-project sobre un PROYECTO: rechazado como llamada erronea, es una orden de un grupo',
    (Resultado(R) = 'INVALID_PARAM') and Es(R, SR_GRUPO_SOLO_GRUPO_FMT), Copy(R, 1, 200));
  // G7 un grupo con Build pero SIN Clean ni Make: se anade a Build y se crean los que faltan (eran dos caminos: todos o
  // ninguno)
  var G7P := Ruta(['G7.groupproj']);
  EscribeCrudo(G7P, #$EF#$BB#$BF + AUtf8(GRUPO_VACIO.Replace('</Project>',
    '    <Target Name="Build">'#13#10'        <CallTarget Targets="Otro"/>'#13#10'    </Target>'#13#10'</Project>')));
  R := Llama('delphi_config', ['project', G7P, 'command', 'add-project', 'path', Dproj]);
  var G7 := TextoUtf8(G7P);
  Check('G7 Build existente y Clean/Make que faltan: a la lista de Build, y los otros dos creados',
    Abre(R, SN_GRUPO_ANADIDO_FMT) and G7.Contains('Targets="Otro;App"') and G7.Contains('Targets="App:Clean"') and
    G7.Contains('Targets="App:Make"') and not Es(R, SN_GRUPO_SIN_AGREGADO_FMT), Copy(R, 1, 200) + ' | ' + Cola(G7, 500));
  // G8 (B2 del revisor del paisaje de la 1.29) un proyecto con puntos en el nombre: msbuild no admite un '.' en el nombre de
  // un target y el grupo dejaba de cargar; el IDE escribe Mi_App_Ui (medido en dos .groupproj del IDE: MakerAi.UI.dproj ->
  // MakerAi_UI, MakerAi.RAG.Drivers.dproj -> MakerAi_RAG_Drivers)
  var G8P := Ruta(['G8.groupproj']);
  EscribeCrudo(G8P, #$EF#$BB#$BF + AUtf8(GRUPO_VACIO));
  CreaCarpeta(Ruta(['punto']));
  Escribe(Ruta(['punto', 'Mi.App.Ui.dproj']), Crlf('<Project/>'));
  R := Llama('delphi_config', ['project', G8P, 'command', 'add-project', 'path', Ruta(['punto', 'Mi.App.Ui.dproj'])]);
  var G8 := TextoUtf8(G8P);
  Check('G8 un proyecto con puntos: sus targets como los escribe el IDE (Mi_App_Ui), ninguno con punto',
    Abre(R, SN_GRUPO_ANADIDO_FMT) and G8.Contains('<Target Name="Mi_App_Ui">') and
    G8.Contains('<Target Name="Mi_App_Ui:Make">') and not G8.Contains('Target Name="Mi.App') and
    G8.Contains('Targets="Mi_App_Ui"'), Copy(R, 1, 200) + ' | ' + Cola(G8, 500));
  // M: la mudanza Como un operador (V19 de la 1.23; David, 17-oct-2026): lo nombrado se muda y NADA se re-apunta; la respuesta
  // dice, fichero a fichero y con su ruta entera, lo que cruza el borde (MOVE-023). Hasta la 1.22 este move re-apuntaba todo y
  // el proyecto compilaba solo.
  var FueraAntes := DicDe(['Todo.groupproj', 'fuera\UFuera.pas', 'hermano\Hermano.dpr', 'hermano\Hermano.dproj'], function(P: string): string
begin
  Result := BytesDe([P]);
end);
  var DentroAntes := DicDe(['App.dpr', 'App.dproj'], function(P: string): string
begin
  Result := BytesDe(['app', P]);
end);
  R := Llama('delphi_move', ['path', APP, 'dest', Ruta(['src', 'app'])]);
  var Nuevo := Ruta(['src', 'app']);
  Check('M la carpeta se muda y la respuesta dice lo que cruza el borde (MOVE-023)', Abre(R, SK_MOVE_MOVIDO_FMT) and
    Es(R, SN_REFERENCIAS_CRUZAN_FMT), Copy(R, 1, 400));
  Check('M0 ningun .dproj del barrido sale como ilegible (sin MOVE-024): el estilo del proyecto ' +
      '(Nombre|VCLSTYLE|fichero) hacia lanzar a TPath.IsPathRooted (ROJO contra 499ea361; revisor de correccion de la 1.35)',
    not Es(R, SN_REFERENCIAS_ILEGIBLES_FMT), Copy(R, 1, 900));
  Check('M1 nada se reescribe: el .dpr y el .dproj que se mudaron, y lo de fuera, byte a byte',
    Todos(DentroAntes.Textos, function(const P: string): Boolean
begin
  Result := (BytesDe(['src', 'app', P]) = DentroAntes.Debe(P).Txt);
end) and Todos(FueraAntes.Textos, function(const P: string): Boolean
begin
  Result := (BytesDe([P]) = FueraAntes.Debe(P).Txt);
end), Copy(R, 1, 300));
  Check('M2 DENTRO: el .dpr con su unit de fuera y su {$I}, el .dproj con su salida, su search path y el fichero de su ' +
      'estilo (ROJO: el estilo no se contaba)', (Cruza(R,
    ['src', 'app', 'App.dpr']) = Cuenta(['1 ' + SF_CRUZA_UNITS,
    '1 ' + SF_CRUZA_DIRECTIVAS])) and
    (Cruza(R, ['src', 'app', 'App.dproj']) = Cuenta(['3 ' + SF_CRUZA_RUTAS])), Copy(R, 1, 1200));
  Check('M3 FUERA, con su ruta entera: el grupo (item y tres targets), la unit con un {$I} que apuntaba dentro y el ' +
      'proyecto hermano (su unit y su search path)',
    (Cruza(R, ['Todo.groupproj']) = Cuenta(['4 ' + SF_CRUZA_GRUPOS])) and
    (Cruza(R, ['fuera', 'UFuera.pas']) = Cuenta(['1 ' + SF_CRUZA_DIRECTIVAS])) and
    (Cruza(R, ['hermano', 'Hermano.dpr']) = Cuenta(['1 ' + SF_CRUZA_UNITS])) and
    (Cruza(R, ['hermano', 'Hermano.dproj']) = Cuenta(['1 ' + SF_CRUZA_RUTAS])), Copy(R, 1, 1200));
  Check('M4 lo de dentro que apunta dentro no se nombra: UDentro.pas no cruza nada',
    Cruza(R, ['src', 'app', 'UDentro.pas']) = '', Copy(R, 1, 1200));
  // M5 lo que la nota manda hacer, y compila: fix-references re-apunta la unit de fuera (la encuentra por su nombre) y el {$I}
  // se corrige con delphi_edit
  R := Llama('delphi_config', ['project', Nuevo + '\App.dproj', 'command', 'fix-references']);
  Check('M5 fix-references re-apunta la unit que la nota nombraba, por su nombre', Abre(R, SN_ARREGLA_FMT) and
    (Reapuntadas(R) = 1) and Leer(['src', 'app', 'App.dpr']).Contains('''..\..\lib\ULib.pas''') and
    Leer(['src', 'app', 'App.dproj']).Contains('Include="..\..\lib\ULib.pas"'), Copy(R, 1, 300));
  // el fichero del estilo, como el icono: la nota lo nombra (M2) y fix-references no lo toca (re-apunta units por su nombre);
  // se corrige a mano, como se planto
  Dp := TalCual(Nuevo + '\App.dproj');
  EscribeCrudo(Nuevo + '\App.dproj', #$EF#$BB#$BF +
    AUtf8(StringReplace(Dp, '|..\estilos\Mi Estilo.vsf', '|..\..\estilos\Mi Estilo.vsf', [])));
  Llama('delphi_edit', ['path', Nuevo + '\App.dpr', 'old', '{$I ..\inc\comun.inc}', 'new', '{$I ..\..\inc\comun.inc}']);
  var B := TJson.De(Llama('delphi_build', ['project', Nuevo + '\App.dproj', 'platform', 'Win32'], 600));
  Check('M5b ...y con el {$I} corregido, COMPILA en su sitio nuevo (con la unit de fuera y el .inc)', B['success'].Si,
    Copy(B.Txt, 1, 300));
  // C: la copia Un PROYECTO se copia como cualquier carpeta (V19 de la 1.23: era MOVE-004, "nunca vive en dos sitios", una
  // regla de nuestro flujo de promocion); y una carpeta de units, con sus directivas que salen.
  R := Llama('delphi_move', ['path', Nuevo, 'dest', Ruta(['copia']), 'copy', True]);
  Check('C1 copiar la carpeta de un PROYECTO: COPIADA como cualquier carpeta (V19)', Abre(R, SK_MOVE_COPIADO_FMT) and
    Existe(Ruta(['copia', 'App.dproj'])), Copy(R, 1, 200));
  if TDirectory.Exists(Ruta(['copia'])) then
    Borra(Ruta(['copia']));
  CreaCarpeta(Ruta(['modulos']));
  EscribeDos(Ruta(['modulos', 'UMod.pas']), '''
    unit UMod;

    interface

    {$I ..\inc\comun.inc}

    implementation

    end.

    ''');
  R := Llama('delphi_move', ['path', Ruta(['modulos']), 'dest', Ruta(['src', 'modulos2']), 'copy', True]);
  Check('C2 la copia de una carpeta de units NO re-apunta su {$I}, lo dice (MOVE-023); el original, intacto',
    Abre(R, SK_MOVE_COPIADO_FMT) and (Leer(['src', 'modulos2', 'UMod.pas']) = Leer(['modulos', 'UMod.pas'])) and
    Leer(['modulos', 'UMod.pas']).Contains('{$I ..\inc\comun.inc}') and
    (Cruza(R, ['src', 'modulos2', 'UMod.pas']) = Cuenta(['1 ' + SF_CRUZA_DIRECTIVAS])), Copy(R, 1, 400));
  // F: fix-references
  CreaCarpeta(Ruta(['lib2']));
  // a mano: por fuera
  TFile.Move(Ruta(['lib', 'ULib.pas']), Ruta(['lib2', 'ULib.pas']));
  R := Llama('delphi_config', ['project', Nuevo + '\App.dproj', 'command', 'fix-references']);
  Check('F1 una unit movida por fuera: se encuentra por su nombre y se re-apunta', Abre(R, SN_ARREGLA_FMT) and
    (Reapuntadas(R) = 1) and Leer(['src', 'app', 'App.dpr']).Contains('''..\..\lib2\ULib.pas''') and
    Leer(['src', 'app', 'App.dproj']).Contains('Include="..\..\lib2\ULib.pas"'), Copy(R, 1, 300));
  for var D in ['amb1', 'amb2', 'amb3'] do
    CreaCarpeta(Ruta([D]));
  EscribeDos(Ruta(['amb1', 'UAmb.pas']), '''
    unit UAmb;

    interface

    implementation

    end.

    ''');
  Llama('delphi_config', ['project', Ruta(['dup', 'App.dproj']), 'command', 'add-unit', 'path', Ruta(['amb1', 'UAmb.pas'])]);
  TFile.Move(Ruta(['amb1', 'UAmb.pas']), Ruta(['amb2', 'UAmb.pas']));
  CopiaFichero(Ruta(['amb2', 'UAmb.pas']), Ruta(['amb3', 'UAmb.pas']));
  R := Llama('delphi_config', ['project', Ruta(['dup', 'App.dproj']), 'command', 'fix-references']);
  Check('F2 dos candidatas del mismo nombre: se DICE y no se adivina', Es(R, SN_ARREGLA_VARIOS_FMT) and R.Contains('UAmb') and
    Leer(['dup', 'App.dpr']).Contains('''..\amb1\UAmb.pas'''), Copy(R, 1, 400));
  EscribeCrudo(Ruta(['Fix.groupproj']), #$EF#$BB#$BF +
    AUtf8(GRUPO_VACIO.Replace('    <ProjectExtensions>',
    '    <ItemGroup>'#13#10'        <Projects Include="viejo\Otro.dproj">'#13#10'            <Dependencies/>'#13#10'    ' +
        '    </Projects>'#13#10'    </ItemGroup>'#13#10'    <ProjectExtensions>')));
  R := Llama('delphi_config', ['project', Ruta(['Fix.groupproj']), 'command', 'fix-references']);
  Check('F3 un grupo con un proyecto que ya no esta: se encuentra y se re-apunta', Abre(R, SN_ARREGLA_FMT) and
    (Reapuntadas(R) = 1) and Leer(['Fix.groupproj']).Contains('Include="otro\Otro.dproj"'), Copy(R, 1, 300));
  // X: una ruta con & Nueve sitios escribian rutas en atributos XML a mano, sin escapar: una carpeta R&D dejaba el .dproj (o
  // el grupo) sin ser XML. UN escritor (XmlAtributo) y sus lectores desescapando.
  CreaCarpeta(Ruta(['R&D', 'lib']));
  EscribeDos(Ruta(['R&D', 'lib', 'UAmp.pas']), '''
    unit UAmp;

    interface

    implementation

    end.

    ''');
  var DP_2 := Nuevo + '\App.dproj';
  R := Llama('delphi_config', ['project', DP_2, 'command', 'add-unit', 'path', Ruta(['R&D', 'lib', 'UAmp.pas'])]);
  Check('X1 una unit de una carpeta R&D: el .dproj sigue siendo XML valido', XmlValido(DP_2) and
    Leer(['src', 'app', 'App.dproj']).Contains('R&amp;D') and
    Leer(['src', 'app', 'App.dpr']).Contains('''..\..\R&D\lib\UAmp.pas'''), Copy(R, 1, 200));
  R := Llama('delphi_config', ['project', DP_2, 'command', 'remove-unit', 'path', Ruta(['R&D', 'lib', 'UAmp.pas'])]);
  // QUITADA: que la haya encontrado y quitado, no que nunca llegara a entrar
  Check('X2 ...y remove-unit la vuelve a encontrar (el lector desescapa)', Abre(R, SN_UNIT_REMOVED_FMT) and
    not Leer(['src', 'app', 'App.dproj']).Contains('UAmp') and XmlValido(DP_2), Copy(R, 1, 200));
  R := Llama('delphi_create', ['kind', 'project-console', 'name', 'Rd', 'dir', Ruta(['R&D', 'rd'])]);
  R := Llama('delphi_config', ['project', Grupo, 'command', 'add-project', 'path', Ruta(['R&D', 'rd', 'Rd.dproj'])]);
  J := TJson.De(Llama('delphi_config', ['project', Grupo])).Txt;
  Check('X3 un proyecto de R&D en el grupo: XML valido y view devuelve la ruta entera', XmlValido(Grupo) and
    Alguno(TJson.De(J)['projects'].Lista, function(const P: TJson): Boolean
begin
  Result := (P['include'].Txt = 'R&D\rd\Rd.dproj') and P['exists'].Algo;
end), Copy(R, 1, 200) + ' | ' + Copy(J, 1, 300));
  // X: el TEXTO de un elemento con & Los search paths, las salidas, el deploy y el .profile se escribian a mano como texto de
  // elemento: una mudanza hacia R&D dejaba el .dproj sin ser XML, y los lectores tomaban R&amp;D por el nombre de una carpeta
  // (26-sep-2026). UN escritor (XmlElemento) y lectores desescapando.
  CreaCarpeta(Ruta(['comun']));
  EscribeDos(Ruta(['comun', 'UComun.pas']), '''
    unit UComun;

    interface

    implementation

    end.

    ''');
  R := Llama('delphi_config', ['project', DP_2, 'command', 'add-searchpath', 'path', '..\..\comun']);
  var AntesDp := BytesDe(['src', 'app', 'App.dproj']);
  R := Llama('delphi_move', ['path', Ruta(['comun']), 'dest', Ruta(['R&D', 'comun'])]);
  Check('X4 una carpeta del search path se muda a R&D: el .dproj no se toca y la nota lo nombra',
    Abre(R, SK_MOVE_MOVIDO_FMT) and (BytesDe(['src', 'app', 'App.dproj']) = AntesDp) and
    (Cruza(R, ['src', 'app', 'App.dproj']) = Cuenta(['1 ' + SF_CRUZA_RUTAS])), Copy(R, 1, 400));
  R := Llama('delphi_config', ['project', DP_2, 'command', 'fix-references']);
  Check('X5 fix-references da por perdido ese search path (no hay nombre que buscar)', Es(R, SN_ARREGLA_RUTAS_FMT) and
    R.Contains('..\..\comun'), Copy(R, 1, 400));
  Llama('delphi_config', ['project', DP_2, 'command', 'remove-searchpath', 'path', '..\..\comun']);
  R := Llama('delphi_config', ['project', DP_2, 'command', 'add-searchpath', 'path', '..\..\R&D\comun']);
  J := TJson.De(Llama('delphi_config', ['project', DP_2, 'section', 'searchpaths'])).Txt;
  var Rutas: TArray<string> := nil;
  for var Suyas1 in TJson.De(J)['searchPaths'].Valores do
    Rutas := Rutas + Suyas1.Textos;
  Check('X5b ...re-apuntado con remove/add-searchpath: el .dproj sigue siendo XML (R&amp;D) y view da la ruta',
    XmlValido(DP_2) and Leer(['src', 'app', 'App.dproj']).Contains('R&amp;D\comun') and MatchStr('..\..\R&D\comun', Rutas),
    Copy(R, 1, 200) + ' | ' + Junta(Rutas));
  R := Llama('delphi_config', ['project', DP_2, 'command', 'fix-references']);
  Check('X5c ...y fix-references ya no la da por perdida (su lector desescapa)', Abre(R, SN_ARREGLA_FMT) and
    not R.Contains('R&D') and not R.Contains('R&amp;D') and not R.Contains('..\..\comun'), Copy(R, 1, 300));
  // add-deployfile rechaza & en la ruta (por esa puerta no entra); lo que se prueba es el LECTOR: una entrada con &amp; como
  // la escribe el IDE
  EscribeDos(Nuevo + '\datos.txt', 'x');
  R := Llama('delphi_config', ['project', DP_2, 'command', 'add-deployfile', 'platform', 'Win64', 'path', Nuevo +
    '\datos.txt']);
  var DEP := Nuevo + '\App.deployproj';
  if Existe(DEP) then
  begin
    var DepLeido := TalCual(DEP);
    EscribeCrudo(DEP, #$EF#$BB#$BF + AUtf8(DepLeido.Replace('datos.txt', 'datos&amp;mas.txt')));
  end;
  J := TJson.De(Llama('delphi_config', ['project', DP_2, 'section', 'deploy'])).Txt;
  // (1.22.2: la del .deployproj que el proyecto no lista sale aparte)
  var LasLineas: TArray<string> := nil;
  for var K in ['deployFiles', 'deployFilesOnlyInManifest'] do
    for var Suyas in TJson.De(J)[K].Valores do
      LasLineas := LasLineas + Suyas.Textos;
  Check('X6 una entrada de deploy con &amp; (como la escribe el IDE): view la da entera', Existe(DEP) and XmlValido(DEP) and
    Alguno(LasLineas, function(const L: string): Boolean
begin
  Result := L.Contains('datos&mas.txt') and not L.Contains('&amp;');
end), Copy(R, 1, 200) + ' | ' +
    Copy(Junta(LasLineas), 1, 300));
  // R: la revision del 26-sep Tres revisores independientes encontraron huecos en la mudanza, los grupos y el XML; cada check
  // prueba uno y falla con el codigo de antes.
  var Unit_ := '''
    unit %s;

    interface

    %s

    implementation

    end.

    ''';
  // R1 {$I jedi.inc} que el compilador encuentra por el include path (no esta junto a la unit): ni se toca ni se nombra; la
  // mudanza lo reescribia a ..\jedi.inc (F1026) y la nota no debe gritar por el
  Guarda('// jedi'#10, ['r1', 'incs', 'jedi.inc']);
  Guarda(Format(Unit_, ['UJedi', '{$I jedi.inc}']), ['r1', 'src', 'UJedi.pas']);
  Antes := BytesDe(['r1', 'src', 'UJedi.pas']);
  R := Llama('delphi_move', ['path', Ruta(['r1', 'src', 'UJedi.pas']), 'dest', Ruta(['r1', 'src', 'sub', 'UJedi.pas'])]);
  Check('R1 {$I jedi.inc} resuelto por el include path: ni se reescribe ni la nota lo nombra', Abre(R, SK_MOVE_MOVIDO_FMT) and
    (BytesDe(['r1', 'src', 'sub', 'UJedi.pas']) = Antes) and not Es(R, SN_REFERENCIAS_CRUZAN_FMT), Copy(R, 1, 300));
  // R2 una unit con FORM que listan su proyecto y un HERMANO: con el comodin viajan las dos (V19: el par ya no va solo), nadie
  // se re-apunta y la nota nombra a los dos proyectos
  Llama('delphi_create', ['kind', 'project-vcl', 'name', 'Base2', 'dir', Ruta(['r2', 'app'])]);
  Llama('delphi_create', ['kind', 'form-vcl', 'name', 'UFicha', 'project', Ruta(['r2', 'app', 'Base2.dpr'])]);
  Llama('delphi_create', ['kind', 'project-console', 'name', 'Herm2', 'dir', Ruta(['r2', 'herm'])]);
  var H2 := Ruta(['r2', 'herm', 'Herm2.dproj']);
  Llama('delphi_config', ['project', H2, 'command', 'add-unit', 'path', Ruta(['r2', 'app', 'UFicha.pas'])]);
  var HermAntes := DicDe(['Herm2.dpr', 'Herm2.dproj'], function(P: string): string
begin
  Result := BytesDe(['r2', 'herm', P]);
end);
  R := Llama('delphi_move', ['path', Ruta(['r2', 'app', 'UFicha.*']), 'dest', Ruta(['r2', 'app', 'forms'])]);
  Check('R2 UFicha.* a una carpeta: viajan la unit y su form, el hermano queda byte a byte y la nota nombra a los dos ' +
      'proyectos que la listan', TFile.Exists(Ruta(['r2', 'app', 'forms', 'UFicha.pas'])) and
    TFile.Exists(Ruta(['r2', 'app', 'forms', 'UFicha.dfm'])) and Todos(HermAntes.Textos, function(const P: string): Boolean
begin
  Result := (BytesDe(['r2', 'herm', P]) = HermAntes.Debe(P).Txt);
end) and (Cruza(R, ['r2', 'herm', 'Herm2.dpr']) = Cuenta(['1 ' + SF_CRUZA_UNITS])) and
  (Cruza(R, ['r2', 'app', 'Base2.dpr']) = Cuenta(['1 ' + SF_CRUZA_UNITS])) and
  not Es(R, SN_FILE_PAR_PARTIDO_FMT), Copy(R, 1, 800));
  // R3 lo que la nota manda: fix-references en el hermano la encuentra por su nombre y la re-apunta CON su form (la mudanza
  // iba antes que el .dfm)
  R := Llama('delphi_config', ['project', H2, 'command', 'fix-references']);
  var Linea := LosQue(Leer(['r2', 'herm', 'Herm2.dpr']).Split([#10]), function(const L: string): Boolean
begin
  Result := L.Contains('UFicha in');
end);
  Check('R3 fix-references del hermano: la unit re-apuntada y con su form (.dpr y DCCReference)', Abre(R, SN_ARREGLA_FMT) and
    (Reapuntadas(R) = 1) and (Length(Linea) = 1) and Linea[0].Contains('forms\UFicha.pas''') and Linea[0].Contains('{') and
    Leer(['r2', 'herm', 'Herm2.dproj']).Contains('<Form>'), Junta(Linea) + ' | ' + Copy(R, 1, 300));
  // R4 grupos con DEPENDENCIAS, como las escribe el IDE: DependsOnTargets en los targets del que depende y <Dependencies> en
  // su item
  Llama('delphi_create', ['kind', 'project-console', 'name', 'Pkg4', 'dir', Ruta(['r4', 'pkg'])]);
  Llama('delphi_create', ['kind', 'project-console', 'name', 'App4', 'dir', Ruta(['r4', 'app'])]);
  var GA := GrupoConDeps('A.groupproj');
  var GB := GrupoConDeps('B.groupproj');
  R := Llama('delphi_config', ['project', GA, 'command', 'remove-project', 'path', Ruta(['r4', 'app', 'App4.dproj'])]);
  var GaLeido := TextoUtf8(GA);
  Check('R4a quitar un proyecto CON DependsOnTargets: fuera sus tres targets (la regex los exigia sin nada)',
    Abre(R, SN_GRUPO_QUITADO_FMT) and not GaLeido.Contains('App4') and XmlValido(GA), Copy(R, 1, 200) + ' | ' +
    Cola(GaLeido, 600));
  R := Llama('delphi_config', ['project', GB, 'command', 'remove-project', 'path', Ruta(['r4', 'pkg', 'Pkg4.dproj'])]);
  var GbLeido := TextoUtf8(GB);
  Check('R4b quitar la DEPENDENCIA: fuera de los DependsOnTargets y de las <Dependencies> de los demas',
    Abre(R, SN_GRUPO_QUITADO_FMT) and not GbLeido.Contains('Pkg4') and GbLeido.Contains('<Dependencies/>') and
    GbLeido.Contains('Name="App4">') and XmlValido(GB), Copy(R, 1, 200) + ' | ' + Cola(GbLeido, 700));
  var GC := GrupoConDeps('C.groupproj');
  var GcAntes := BytesDe(['r4', 'C.groupproj']);
  R := Llama('delphi_move', ['path', Ruta(['r4', 'pkg']), 'dest', Ruta(['r4', 'libs', 'pkg'])]);
  Check('R4c mover la carpeta de la dependencia: el grupo que la lista, byte a byte y nombrado (item, tres targets y la ' +
      '<Dependencies> de App4); el que ya no la lista (B), no', (BytesDe(['r4', 'C.groupproj']) = GcAntes) and
    (Cruza(R, ['r4', 'C.groupproj']) = Cuenta(['5 ' + SF_CRUZA_GRUPOS])) and
    (Cruza(R, ['r4', 'A.groupproj']) = Cuenta(['4 ' + SF_CRUZA_GRUPOS])) and
    (Cruza(R, ['r4', 'B.groupproj']) = ''), Copy(R, 1, 900));
  // R5 un proyecto con & en el NOMBRE: add-project escribia Name= y Targets= a mano y el grupo dejaba de ser XML
  CreaCarpeta(Ruta(['r5']));
  EscribeCrudo(Ruta(['r5', 'Rd&x.dproj']), #$EF#$BB#$BF + AUtf8(TalCual(DP_2)));
  var G5 := Ruta(['r5', 'G5.groupproj']);
  EscribeCrudo(G5, #$EF#$BB#$BF + AUtf8(GRUPO_VACIO));
  R := Llama('delphi_config', ['project', G5, 'command', 'add-project', 'path', Ruta(['r5', 'Rd&x.dproj'])]);
  var G5Leido := TextoUtf8(G5);
  Check('R5 add-project de "Rd&x.dproj": el grupo sigue siendo XML (Name="Rd&amp;x")', Abre(R, SN_GRUPO_ANADIDO_FMT) and
    XmlValido(G5) and G5Leido.Contains('Name="Rd&amp;x"'), Copy(R, 1, 200) + ' | ' + Cola(G5Leido, 500));
  R := Llama('delphi_config', ['project', G5, 'command', 'remove-project', 'path', Ruta(['r5', 'Rd&x.dproj'])]);
  Check('R5b ...y remove-project lo quita entero', Abre(R, SN_GRUPO_QUITADO_FMT) and
    not TextoUtf8(G5).Contains('Rd&amp;x') and XmlValido(G5), Copy(R, 1, 200));
  // R6 una directiva SIN comillas que, movida, lleva a una ruta con un espacio: no se reescribe (la mudanza la ponia entre
  // comillas) y la nota la cuenta
  Guarda('// x'#10, ['r6', 'a b', 'x.inc']);
  Guarda(Format(Unit_, ['UEsp', '{$I ..\x.inc}']), ['r6', 'a b', 'src', 'UEsp.pas']);
  Antes := BytesDe(['r6', 'a b', 'src', 'UEsp.pas']);
  R := Llama('delphi_move', ['path', Ruta(['r6', 'a b', 'src', 'UEsp.pas']), 'dest', Ruta(['r6', 'UEsp.pas'])]);
  Check('R6 {$I ..\x.inc} movida adonde su ruta lleva un espacio: igual byte a byte, y la nota la cuenta',
    (BytesDe(['r6', 'UEsp.pas']) = Antes) and (Cruza(R,
    ['r6', 'UEsp.pas']) = Cuenta(['1 ' + SF_CRUZA_DIRECTIVAS])), Copy(R, 1, 400));
  // R7 {$R a.res a.rc}: el .rc (segunda ruta) tambien cruza, y la nota cuenta las dos
  Guarda('', ['r7', 'res', 'a.res']);
  Guarda('', ['r7', 'res', 'a.rc']);
  Guarda(Format(Unit_, ['URes', '{$R ..\res\a.res ..\res\a.rc}']), ['r7', 'src', 'URes.pas']);
  Antes := BytesDe(['r7', 'src', 'URes.pas']);
  R := Llama('delphi_move', ['path', Ruta(['r7', 'src', 'URes.pas']), 'dest', Ruta(['r7', 'src', 'sub', 'URes.pas'])]);
  Check('R7 {$R a.res a.rc}: las DOS rutas contadas, el fichero igual',
    (BytesDe(['r7', 'src', 'sub', 'URes.pas']) = Antes) and
    (Cruza(R, ['r7', 'src', 'sub', 'URes.pas']) = Cuenta(['2 ' + SF_CRUZA_DIRECTIVAS])), Copy(R, 1, 400));
  // R8 (D3) el icono, un fichero desplegado y un .optset importado del .dproj
  Llama('delphi_create', ['kind', 'project-console', 'name', 'App8', 'dir', Ruta(['r8', 'app'])]);
  for var F in ['res\app.ico', 'data\x.db', 'opts\r.optset'] do
    Guarda('', ['r8', F]);
  var D8 := Ruta(['r8', 'app', 'App8.dproj']);
  var D8Leido := TalCual(D8).Replace('</Project>',
    '    <PropertyGroup><Icon_MainIcon>..\res\app.ico</Icon_MainIcon></PropertyGroup>'#13#10'    <ItemGroup><DeployFile ' +
        'LocalName="..\data\x.db" Configuration="Release" Class="File"/></ItemGroup>'#13#10'    <Import ' +
        'Project="..\opts\r.optset" Condition="Exists(''..\opts\r.optset'')"/>'#13#10'</Project>');
  EscribeCrudo(D8, #$EF#$BB#$BF + AUtf8(D8Leido));
  Antes := BytesDe(['r8', 'app', 'App8.dproj']);
  R := Llama('delphi_move', ['path', Ruta(['r8', 'app']), 'dest', Ruta(['r8', 'sub', 'app'])]);
  Check('R8 el icono, el DeployFile y el .optset (su Project y su Exists) del .dproj: contados, el .dproj igual',
    (BytesDe(['r8', 'sub', 'app', 'App8.dproj']) = Antes) and
    (Cruza(R, ['r8', 'sub', 'app', 'App8.dproj']) = Cuenta(['4 ' + SF_CRUZA_RUTAS])), Copy(R, 1, 400));
  // R9 fix-references de un grupo no dice si EXISTE algo fuera de la jaula
  var Fuera9 := Base + '\fuera9';
  CreaCarpeta(Fuera9);
  EscribeDos(Fuera9 + '\Existe.dproj', '<Project/>');
  var G9 := Ruta(['G9.groupproj']);
  EscribeCrudo(G9, #$EF#$BB#$BF + AUtf8(GRUPO_VACIO.Replace('    <ProjectExtensions>',
    '    <ItemGroup>'#13#10'        <Projects Include="..\fuera9\Existe.dproj"/>'#13#10'        <Projects ' +
        'Include="..\fuera9\NoExiste.dproj"/>'#13#10'    </ItemGroup>'#13#10'    <ProjectExtensions>')));
  R := Llama('delphi_config', ['project', G9, 'command', 'fix-references']);
  Check('R9 fix-references de un grupo: de lo de FUERA de la jaula no dice ni si existe', Abre(R, SN_ARREGLA_FMT) and
    not R.Contains('NoExiste') and not R.Contains('Existe.dproj'), Copy(R, 1, 300));
  // R10 las entidades de una lista que la mudanza NO toca quedan byte a byte
  Llama('delphi_create', ['kind', 'project-console', 'name', 'App10', 'dir', Ruta(['r10', 'app'])]);
  CreaCarpeta(Ruta(['r10', 'lib10']));
  var D10 := Ruta(['r10', 'app', 'App10.dproj']);
  var D10Leido := TalCual(D10).Replace('</Project>',
    '    <PropertyGroup><DCC_UnitSearchPath>..\lib10;C:\x&#38;y;$(DCC_UnitSearchPath)</DCC_UnitSearchPath></PropertyGroup>'#13#10'</Project>');
  EscribeCrudo(D10, #$EF#$BB#$BF + AUtf8(D10Leido));
  Antes := BytesDe(['r10', 'app', 'App10.dproj']);
  R := Llama('delphi_move', ['path', Ruta(['r10', 'app']), 'dest', Ruta(['r10', 'sub', 'app'])]);
  Check('R10 una lista con un trozo &#38; absoluto: el .dproj igual, y la nota cuenta solo el relativo',
    (BytesDe(['r10', 'sub', 'app', 'App10.dproj']) = Antes) and
    (Cruza(R, ['r10', 'sub', 'app', 'App10.dproj']) = Cuenta(['1 ' + SF_CRUZA_RUTAS])), Copy(R, 1, 400));
  // R11 mover un JUNCTION a una victima de fuera: lo de detras no se recorre ni se intenta reescribir (antes lo paraba solo el
  // escritor, y lo decia)
  var VIC := Base + '\fuera11';
  CreaCarpeta(VIC + '\victima');
  EscribeDos(VIC + '\x.inc', '// x'#10);
  EscribeDos(VIC + '\victima\UVic.pas', Format(Unit_, ['UVic', '{$I ..\x.inc}']));
  var Antes11 := Crudo(VIC + '\victima\UVic.pas');
  CreaCarpeta(Ruta(['r11']));
  Ejecuta(['cmd', '/c', 'mklink', '/J', Ruta(['r11', 'enlace']), VIC + '\victima']);
  // (revisor de baterias, 18-oct-2026) el enlace EXISTE y la negativa es SUYA: la jaula mide el destino REAL de la ruta, y el
  // de un junction que sale de las raices esta fuera (GUARD-001); con cualquier rechazo, "la victima intacta" pasaba sin haber
  // ejercitado nada. Mover el enlace COMO enlace (lo que haria un operador) es de la 1.20.2
  Check('R11 fixture: el junction hacia la victima de fuera', EsEnlace(Ruta(['r11', 'enlace'])));
  try
    R := Llama('delphi_move', ['path', Ruta(['r11', 'enlace']), 'dest', Ruta(['r11', 'enlace2'])]);
    Check('R11 mover un junction que sale de las raices: negado por el enlace (GUARD-001), sigue donde estaba y la ' +
        'victima intacta', Es(R, SR_JAIL_LINK_FMT) and EsEnlace(Ruta(['r11', 'enlace'])) and
      not EstaElNombre(Ruta(['r11', 'enlace2'])) and (Crudo(VIC + '\victima\UVic.pas') = Antes11), Copy(R, 1, 300));
  finally
    for var Suyo in [Ruta(['r11', 'enlace']), Ruta(['r11', 'enlace2'])] do
    begin
      if EsEnlace(Suyo) then
      begin
        // el ENLACE, nunca lo de detras
        QuitaCarpeta(Suyo);
      end;
    end;
  end;
  // X7 (D2) una carpeta R&D en el search path, por la tool: se rechazaba el & (la razon era el XML, y el escritor ya escapa)
  R := Llama('delphi_config', ['project', DP_2, 'command', 'add-searchpath', 'path', Ruta(['R&D', 'lib'])]);
  J := TJson.De(Llama('delphi_config', ['project', DP_2, 'section', 'searchpaths'])).Txt;
  Rutas := nil;
  for var Suyas2 in TJson.De(J)['searchPaths'].Valores do
    Rutas := Rutas + Suyas2.Textos;
  Check('X7 add-searchpath de una carpeta R&D: aceptado, escapado en el .dproj y view da la ruta',
    Abre(R, SN_CONFIG_PATH_ADDED_FMT) and XmlValido(DP_2) and Alguno(Rutas, function(const P: string): Boolean
begin
  Result := P.EndsWith('R&D\lib');
end), Copy(R, 1, 200) + ' | ' + Junta(Rutas));
  R := Llama('delphi_config', ['project', DP_2, 'command', 'remove-searchpath', 'path', Ruta(['R&D', 'lib'])]);
  Check('X7b ...y remove-searchpath la encuentra y la quita (compara el valor de verdad)',
    Abre(R, SN_CONFIG_PATH_REMOVED_FMT) and not Leer(['src', 'app', 'App.dproj']).Contains('R&amp;D\lib;'), Copy(R, 1, 200));
  // W: el muro del 26-sep Ninguna tool creaba un fuente SUELTO (.pas/.inc) sin darlo de alta en un proyecto, y el lector del
  // uses se paraba en el primer ';': un .dpr con el uses partido en ramas {$IFDEF} (el del nodo de escritorio) no se podia
  // tocar sin que add-unit escribiera en la rama equivocada.
  CreaCarpeta(Ruta(['w']));
  R := Llama('delphi_create', ['kind', 'unit', 'name', 'USola', 'dir', Ruta(['w', 'comun'])]);
  Check('W1 kind=unit SIN proyecto y con dir absoluto: una unit SUELTA, que nadie lista',
    Abre(R, SN_CREATE_UNIT_SUELTA_FMT) and Existe(Ruta(['w', 'comun', 'USola.pas'])) and
    Leer(['w', 'comun', 'USola.pas']).Contains('unit USola;') and not Leer(['src', 'app', 'App.dpr']).Contains('USola'),
    Copy(R, 1, 200));
  R := Llama('delphi_create', ['kind', 'unit', 'name', 'UOtra', 'dir', 'relativa']);
  Check('W1b sin proyecto y con dir RELATIVO: sigue pidiendo el proyecto (o una carpeta absoluta)', Rechazado(R) and
    Es(R, SR_CREATE_UNIT_NEED_PROJECT) and not Existe(Ruta(['relativa'])), Copy(R, 1, 200));
  R := Llama('delphi_create', ['kind', 'include', 'name', 'comun.inc', 'dir', Ruta(['w', 'comun']), 'content',
    '  COMUN = ''x'';'#10]);
  Check('W2 kind=include con su content: un .inc, con CRLF', Abre(R, SN_CREATE_INCLUDE_FMT) and
    BytesDe(['w', 'comun', 'comun.inc']).EndsWith('  COMUN = ''x'';'#13#10), Copy(R, 1, 200));
  R := Llama('delphi_create', ['kind', 'include', 'name', 'comun', 'dir', Ruta(['w', 'comun']), 'content', '// otro']);
  Check('W2b un .inc que ya existe: no se sobreescribe', Rechazado(R) and Es(R, SR_CREATE_YA_EXISTE_SOBREESCRIBE_FMT) and
    Existe(Ruta(['w', 'comun', 'comun.inc'])) and not BytesDe(['w', 'comun', 'comun.inc']).Contains('otro'), Copy(R, 1, 200));
  R := Llama('delphi_create', ['kind', 'include', 'name', 'vacio', 'dir', Ruta(['w', 'comun'])]);
  Check('W2c kind=include sin content: rechazado', Rechazado(R) and Es(R, SR_CREATE_INCLUDE_CONTENT) and
    not Existe(Ruta(['w', 'comun', 'vacio.inc'])), Copy(R, 1, 200));
  // B5 (revisor del paisaje de la 1.29): el nombre de un .inc es un nombre de FICHERO, el que {$I} escribe; se juzgaba como el
  // de una unit y mis-defs o Vcl.Defs se negaban (CREATE-007)
  for N in ['mis-defs', 'Vcl.Defs'] do
  begin
    R := Llama('delphi_create', ['kind', 'include', 'name', N, 'dir', Ruta(['w', 'comun']), 'content', Format('// %s', [N])]);
    Check(Format('W2d B5 kind=include name=%s: creado (se negaba como unit)', [N]), Abre(R, SN_CREATE_INCLUDE_FMT) and
      Existe(Ruta(['w', 'comun', N + '.inc'])), Copy(R, 1, 200));
  end;
  for N in ['sub\x', '..\x', 'x:s'] do
  begin
    R := Llama('delphi_create', ['kind', 'include', 'name', N, 'dir', Ruta(['w', 'comun']), 'content', '// x']);
    Check(Format('W2e B5 kind=include name=%s: negado como nombre de fichero y nada creado', [N]), Rechazado(R) and
      Es(R, SR_CREATE_SUELTO_NOMBRE_FMT) and not Existe(Ruta(['w', 'comun', 'sub'])) and not Existe(Ruta(['w', 'x.inc'])),
      Copy(R, 1, 200));
  end;
  R := Llama('delphi_create', ['kind', 'unit', 'name', 'mi-unit', 'dir', Ruta(['w', 'comun'])]);
  Check('W1c B5 una unit SUELTA sigue juzgando su nombre como unit (CREATE-007)', Rechazado(R) and
    Es(R, SR_CREATE_BADNAME_FMT) and not Existe(Ruta(['w', 'comun', 'mi-unit.pas'])), Copy(R, 1, 200));
  // un .dpr con el uses partido en ramas, como el del nodo (cada rama con su ';')
  Llama('delphi_create', ['kind', 'project-console', 'name', 'Ramas', 'dir', Ruta(['w', 'ramas'])]);
  for U in ['UWin', 'ULin', 'UNueva'] do
    Llama('delphi_create', ['kind', 'unit', 'name', U, 'dir', Ruta(['w', 'ramas'])]);
  Escribe(Ruta(['w', 'ramas', 'Ramas.dpr']), Crlf('''
    program Ramas;

    {$APPTYPE CONSOLE}

    uses
      System.SysUtils,
    {$IFDEF MSWINDOWS}
      UWin in 'UWin.pas';
    {$ELSE}
      ULin in 'ULin.pas';
    {$ENDIF}

    begin
    end.

    '''));
  var Dprr := Ruta(['w', 'ramas', 'Ramas.dproj']);
  var AntesR := BytesDe(['w', 'ramas', 'Ramas.dpr']);
  R := Llama('delphi_config', ['project', Dprr, 'command', 'add-unit', 'path', Ruta(['w', 'ramas', 'UNueva.pas'])]);
  Check('W3 add-unit a un uses partido en ramas: se niega (no sabe en cual) y no toca nada', (Resultado(R) = 'DENIED') and
    Abre(R, SR_USES_EN_RAMAS_FMT) and (BytesDe(['w', 'ramas', 'Ramas.dpr']) = AntesR), Copy(R, 1, 250));
  R := Llama('delphi_config', ['project', Dprr, 'command', 'remove-unit', 'path', Ruta(['w', 'ramas', 'ULin.pas'])]);
  Check('W3b ...y remove-unit tampoco lo reescribe', (Resultado(R) = 'DENIED') and Abre(R, SR_USES_EN_RAMAS_FMT) and
    (BytesDe(['w', 'ramas', 'Ramas.dpr']) = AntesR), Copy(R, 1, 250));
  J := TJson.De(Llama('delphi_config', ['project', Dprr, 'section', 'units'])).Txt;
  var LosNombres := Cada(TJson.De(J)['units'].Lista, function(const U: TJson): string
begin
  Result := U['unit'].Txt;
end);
  Check('W4 la vista lista las units de LAS DOS ramas (se leia solo la primera)', MatchStr('UWin', LosNombres) and
    MatchStr('ULin', LosNombres), Junta(LosNombres));
  // el lector de directivas Cuatro lectores de directivas usaban su regex sobre el texto crudo: una directiva COMENTADA
  // (tambien con //) contaba (David, 27-sep: "incluso //")
  Guarda('// x'#10, ['r12', 'x.inc']);
  Guarda(Format(Unit_, ['UCom', '// {$I ..\viejo.inc}'#10'{$I ..\x.inc}']), ['r12', 'src', 'UCom.pas']);
  Antes := BytesDe(['r12', 'src', 'UCom.pas']);
  R := Llama('delphi_move', ['path', Ruta(['r12', 'src', 'UCom.pas']), 'dest', Ruta(['r12', 'src', 'sub', 'UCom.pas'])]);
  Check('R12 una directiva COMENTADA con // no cuenta; la de verdad si (una), y el fichero igual',
    (BytesDe(['r12', 'src', 'sub', 'UCom.pas']) = Antes) and
    (Cruza(R, ['r12', 'src', 'sub', 'UCom.pas']) = Cuenta(['1 ' + SF_CRUZA_DIRECTIVAS])), Copy(R, 1, 400));
  Llama('delphi_create', ['kind', 'project-console', 'name', 'Plano', 'dir', Ruta(['w', 'plano'])]);
  for U in ['UA', 'UB'] do
    Llama('delphi_create', ['kind', 'unit', 'name', U, 'dir', Ruta(['w', 'plano'])]);
  Escribe(Ruta(['w', 'plano', 'Plano.dpr']), Crlf('''
    program Plano;

    {$APPTYPE CONSOLE}

    uses
      System.SysUtils, // {$IFDEF X} ya no hace falta
      UA in 'UA.pas';

    begin
    end.

    '''));
  R := Llama('delphi_config', ['project', Ruta(['w', 'plano', 'Plano.dproj']), 'command', 'add-unit', 'path',
    Ruta(['w', 'plano', 'UB.pas'])]);
  Check('W5 un // {$IFDEF} COMENTADO dentro del uses no lo parte en ramas: add-unit entra', Abre(R, SN_UNIT_ADDED_FMT) and
    Leer(['w', 'plano', 'Plano.dpr']).Contains('UB in ''UB.pas'''), Copy(R, 1, 250));
  // W6 el AVISO de delphi_edit (David, 27-sep): un comentario de llave que cita una directiva de llave-dolar se cierra en el
  // primer } (no bloquea)
  var UA := Ruta(['w', 'plano', 'UA.pas']);
  R := Llama('delphi_edit', ['path', UA, 'old', 'implementation', 'new', 'implementation'#10#10'{ cita {$IFDEF X} aqui }']);
  Check('W6 delphi_edit avisa de un comentario de llave con otra llave dentro (y lo aplica)',
    Es(R, SN_AVISO_LLAVE_ANIDADA_FMT) and Leer(['w', 'plano', 'UA.pas']).Contains('{$IFDEF X}'), Copy(R, 1, 400));
  R := Llama('delphi_edit', ['path', UA, 'edits',
    EnJson(Lista([Obj(['old', 'interface', 'new', 'interface'#10#10'{ otra {$I x.inc} }'])]))]);
  Check('W6b ...tambien dentro de una TANDA (la tanda se comia los avisos del motor)', Abre(R, SN_PATCH_EDITS_OK_FMT) and
    Es(R, SN_AVISO_LLAVE_ANIDADA_FMT), Copy(R, 1, 400));
  R := Llama('delphi_edit', ['path', UA, 'old', 'interface', 'new', '''
    interface

    // {$IFDEF X}
    (* { dentro *)
    { normal }
    ''']);
  Check('W6c un // o un (* *) con llaves dentro, o un comentario normal: sin aviso', not Es(R, SN_AVISO_LLAVE_ANIDADA_FMT) and
    Abre(R, SK_EDIT_ESCRITO_EN_FMT), Copy(R, 1, 300));
  // W6d el MISMO aviso cuando el fuente ENTERO lo trae el agente (1.15.0): solo lo daban los motores de edicion, y una unit
  // creada con el ejemplo de un comentario entre llaves no compilaba sin que nadie lo dijera (Lsp.Listas, E2065 tres veces,
  // 6-oct-2026)
  var Aviso := SN_AVISO_LLAVE_ANIDADA_FMT;
  var Plano := Ruta(['w', 'plano']);
  R := Llama('delphi_create', ['kind', 'unit', 'name', 'ULlaves', 'dir', Plano, 'content', '''
    unit ULlaves;

    { ejemplo: { x } }

    interface

    implementation

    end.

    ''']);
  Check('W6d delphi_create de una unit con content: el aviso, con su linea (3)', Abre(R, SN_CREATE_UNIT_SUELTA_FMT) and
    R.Contains(Format(Aviso, [3])), Copy(R, 1, 400));
  R := Llama('delphi_create', ['kind', 'include', 'name', 'Llaves', 'dir', Plano, 'content',
    '// cabecera'#10'{ uno { dos } }'#10]);
  Check('W6d ...y de un .inc (linea 2)', Abre(R, SN_CREATE_INCLUDE_FMT) and R.Contains(Format(Aviso, [2])), Copy(R, 1, 400));
  // (era delphi_edit createunit, que salio en la 1.28: el mismo caso con eol=lf, el que solo el tenia)
  R := Llama('delphi_create', ['kind', 'unit', 'name', 'UNueva', 'dir', Plano, 'eol', 'lf', 'content', '''
    unit UNueva;

    interface

    { a { b } }

    implementation

    end.

    ''']);
  Check('W6d ...y una unit en LF con content (linea 5)', Abre(R, SN_CREATE_UNIT_SUELTA_FMT) and R.Contains(Format(Aviso, [5])),
    Copy(R, 1, 400));
  R := Llama('delphi_create', ['kind', 'unit', 'name', 'ULimpia', 'dir', Plano, 'content', '''
    unit ULimpia;

    { normal }

    interface

    implementation

    end.

    ''']);
  Check('W6d (control) una unit con un comentario normal: sin aviso', Abre(R, SN_CREATE_UNIT_SUELTA_FMT) and
    not Es(R, SN_AVISO_LLAVE_ANIDADA_FMT), Copy(R, 1, 300));
end;

initialization
  Apunta('mudanza', 'test_mudanza', TMudanza);

end.
