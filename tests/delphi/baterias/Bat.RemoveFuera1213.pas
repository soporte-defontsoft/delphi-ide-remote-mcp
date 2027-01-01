unit Bat.RemoveFuera1213;

{ remove-unit / remove-searchpath quitan una entrada que apunta FUERA (1.21.3).
  Hasta la 1.21.2 la ruta de un remove-* de delphi_config la juzgaba la jaula
  como si la tool fuera a leerla (el suelo generico de [RutaDelServidor] y la
  propia tool): una <DCCReference> o un search path que apuntan fuera de lo
  legible se negaban con GUARD-002, que es justo lo que BUILD-050 pide quitar
  para poder compilar (medido el 21-oct-2026 con un proyecto real copiado al
  NAS: 29 referencias absolutas a la carpeta de componentes de OTRA maquina).
  Desde la 1.21.3 esa ruta es lo que el proyecto DICE ([NombreSiComando]): ni
  se lee ni se escribe, el nucleo no la abre si esta fuera, y la entrada se va
  del .dpr y del .dproj; add-unit sigue pidiendo un .pas legible.

    R0  fixture: el proyecto lista una unidad de FUERA (uses in '...' +
        DCCReference): el build la niega por el in de su .dpr, que se juzga
        antes que el .dproj (BUILD-061; V14 de la 1.23 - era BUILD-050, la
        DCCReference: el in no lo juzgaba nadie)
    R1  remove-unit con esa ruta (existe, fuera): QUITADA (CFG-125), fuera del
        .dpr y del .dproj, el fichero de fuera intacto y su contenido sin citar
    R2  ...y el build compila
    R3  remove-unit con una ruta de fuera que NO existe: quitada por su nombre
    R3b ...y con la entrada UNC tal como la escribe el proyecto (\\192.0.2.1, que no existe): quitada; la
        pasada de UNC ajenos de la entrada la negaba (GUARD-002) aunque el suelo no la juzga (P3/A3 del
        revisor del paisaje de la 1.35, ROJA contra 78a0b9d2)
    R4  un search path de fuera: BUILD-050; remove-searchpath lo quita y el
        build compila
    R5  control: add-unit con una ruta de fuera sigue negado (el suelo juzga lo
        que SI se lee)
    R6  un DeployFile de fuera (el .dproj y el .deployproj, como deja un
        proyecto copiado de otra maquina): BUILD-050 dice remove-deployfile, y
        remove-deployfile lo quita de los dos sin leer el fichero; el build
        compila (informe de fable, 6-nov-2026: GUARD-002, y el .dproj solo lo
        escribe delphi_config)

  R1, R3 y R4 (el remove) son ROJAS contra 1.21.2 (pasar su exe como argumento);
  R6, contra 1.28.0.

  De tests\python\test_remove_fuera_1213.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  SECRETO = 'SECRETO_REMOVE_FUERA';

type
  TRemoveFuera1213 = class(TPrueba)
  strict private
    LA_BASE: string;
    function Sha(const Path: string): string;
    function LeeUno(const Path: string): string;
    procedure Guarda(const Path: string; const ElTexto: string);
    procedure Fixture(out ASale1: string; out ASale2: string; out ASale3: string; const Nombre: string);
    procedure ListaUnidad(const Dpr: string; const Dproj: string; const Nombre: string; const Ruta: string);
    function Build(const Dproj: string): string;
    function Compila(const R: string): Boolean;
    function Detalle(const R: string): string;
  public
    procedure Mide; override;
  end;

function TRemoveFuera1213.Sha(const Path: string): string;
begin
  Exit(HuellaDe(Path));
end;

function TRemoveFuera1213.LeeUno(const Path: string): string;
begin
  Exit(TextoUtf8(Path));
end;

procedure TRemoveFuera1213.Guarda(const Path: string; const ElTexto: string);
begin
  EscribeCrudo(Path, #$EF#$BB#$BF + AUtf8(ElTexto));
end;

procedure TRemoveFuera1213.Fixture(out ASale1: string; out ASale2: string; out ASale3: string; const Nombre: string);
begin
  var Dir := LA_BASE + '\' + Nombre;
  var R := Llama('delphi_create', ['kind', 'project-console', 'name', 'Fixture', 'dir', Dir]);
  Check(Nombre + ': fixture creada', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  ASale1 := Dir;
  ASale2 := Dir + '\Fixture.dpr';
  ASale3 := Dir + '\Fixture.dproj';
end;

{ El proyecto lista la unidad por esa ruta, como lo escribe el IDE: uses in '...' + DCCReference. }
procedure TRemoveFuera1213.ListaUnidad(const Dpr: string; const Dproj: string; const Nombre: string; const Ruta: string);
begin
  var Src := LeeUno(Dpr);
  var Src2 := TRegEx.Create('(\buses\s*\r?\n)').Replace(Src, '$1  ' + Nombre + ' in ''' + Ruta.Replace('\', '\\').Replace('$', '$$') + ''','#13#10, 1);
  Check('fixture: el .dpr tenia un uses donde listar ' + Nombre, Src2 <> Src, Copy(Src, 1, 200));
  Guarda(Dpr, Src2);
  var Xml := LeeUno(Dproj);
  Guarda(Dproj, StringReplace(Xml, '<ItemGroup>', Format('<ItemGroup>'#13#10'        <DCCReference Include="%s"/>', [Ruta]),
    []));
end;

function TRemoveFuera1213.Build(const Dproj: string): string;
begin
  Result := Llama('delphi_build', ['project', Dproj, 'platform', 'Win64', 'config', 'Debug'], 600);
end;

function TRemoveFuera1213.Compila(const R: string): Boolean;
begin
  Result := TJson.De(R)['success'].Si;
end;

function TRemoveFuera1213.Detalle(const R: string): string;
begin
  var J := TJson.De(R);
  Result := Copy(IfThen(J['errors'].Algo, J['errors'].Txt, IfThen(J['error'].Algo, J['error'].Txt, Copy(R, 1, 300))), 1, 400);
end;

procedure TRemoveFuera1213.Mide;
begin
  LA_BASE := Larga(OtraCarpeta('remove-fuera'));
  // hermana de BASE: fuera de la jaula
  var Fuera := Larga(OtraCarpeta('remove-fuera-victima'));
  Arranca(['DELPHI_MCP_ROOTS=' + LA_BASE], 600);
  var Unidad := 'unit %s;'#13#10#13#10'interface'#13#10#13#10'procedure ' + SECRETO +
    ';'#13#10#13#10'implementation'#13#10#13#10'procedure ' + SECRETO + ';'#13#10'begin'#13#10'end;'#13#10#13#10'end.'#13#10;
  // R0/R1/R2: una unidad de fuera listada por el proyecto
  var Victima := Fuera + '\UFuera.pas';
  Guarda(Victima, Format(Unidad, ['UFuera']));
  var Antes := Sha(Victima);
  var Dir: string;
  var Dpr: string;
  var Dproj: string;
  Fixture(Dir, Dpr, Dproj, 'r1');
  ListaUnidad(Dpr, Dproj, 'UFuera', Victima);
  var R := Build(Dproj);
  Check('R0 el proyecto lista una unidad de FUERA: el build la niega por el in del .dpr (BUILD-061)', Rechazado(R) and
    Es(R, SR_BUILD_IN_FUERA_FMT) and R.Contains('UFuera'), Copy(R, 1, 300));
  R := Llama('delphi_config', ['project', Dproj, 'command', 'remove-unit', 'path', Victima]);
  Check('R1 remove-unit con la ruta de fuera: QUITADA (CFG-125), no GUARD-002', not Fallo(R) and
    Es(R, SN_UNIT_REMOVED_FUERA_FMT), Copy(R, 1, 300));
  Check('R1 ...fuera del .dpr y del .dproj', not LeeUno(Dpr).Contains('UFuera') and not LeeUno(Dproj).Contains('UFuera'),
    Copy(LeeUno(Dpr), 1, 300));
  Check('R1 ...el fichero de fuera intacto y su contenido sin citar', (Sha(Victima) = Antes) and not R.Contains(SECRETO),
    Copy(R, 1, 300));
  R := Build(Dproj);
  Check('R2 ...y el build compila', Compila(R), Detalle(R));
  // R3: una ruta de fuera que no existe
  Fixture(Dir, Dpr, Dproj, 'r3');
  var Fantasma := Fuera + '\NoEsta\UOtra.pas';
  ListaUnidad(Dpr, Dproj, 'UOtra', Fantasma);
  R := Llama('delphi_config', ['project', Dproj, 'command', 'remove-unit', 'path', Fantasma]);
  Check('R3 remove-unit con una ruta de fuera que no existe: quitada por su nombre (CFG-125)', not Fallo(R) and
    Es(R, SN_UNIT_REMOVED_FUERA_FMT) and not LeeUno(Dpr).Contains('UOtra') and not LeeUno(Dproj).Contains('UOtra'),
    Copy(R, 1, 300));
  // R3b: la entrada UNC, tal como la escribe el proyecto (P3/A3 del revisor del paisaje de la 1.35)
  Fixture(Dir, Dpr, Dproj, 'r3b');
  var Unc := '\\192.0.2.1\s\UOtraUnc.pas';
  ListaUnidad(Dpr, Dproj, 'UOtraUnc', Unc);
  R := Llama('delphi_config', ['project', Dproj, 'command', 'remove-unit', 'path', Unc]);
  Check('R3b remove-unit con la entrada UNC tal como la escribe el proyecto: quitada (CFG-125), no la negativa de UNC ' +
      'ajeno de la entrada (ROJA contra 78a0b9d2: GUARD-002, y el suelo no la juzga)', not Fallo(R) and
    Es(R, SN_UNIT_REMOVED_FUERA_FMT) and not LeeUno(Dpr).Contains('UOtraUnc') and not LeeUno(Dproj).Contains('UOtraUnc'),
    Copy(R, 1, 300));
  // R4: un search path de fuera
  Fixture(Dir, Dpr, Dproj, 'r4');
  var Xml := LeeUno(Dproj);
  var Grupo := '<PropertyGroup Condition="''$(Base)''!=''''">';
  Check('R4 fixture: el .dproj tiene el grupo base', Xml.Contains(Grupo), Copy(Xml, 1, 400));
  Guarda(Dproj, StringReplace(Xml, Grupo, Grupo + #13#10'        <DCC_UnitSearchPath>' + Fuera +
    ';$(DCC_UnitSearchPath)</DCC_UnitSearchPath>', []));
  R := Build(Dproj);
  Check('R4 un search path de FUERA: BUILD-050', Rechazado(R) and Es(R, SR_BUILD_LECTURA_FUERA_FMT), Copy(R, 1, 300));
  R := Llama('delphi_config', ['project', Dproj, 'command', 'remove-searchpath', 'path', Fuera]);
  // (revisor de baterias de la 1.27) `not mc.rechazado` dejaba pasar un INTERNAL: QUITADO es su CFG de exito
  Check('R4 remove-searchpath con esa ruta: QUITADO, no GUARD-002', Abre(R, SN_CONFIG_PATH_REMOVED_FMT) and
    not LeeUno(Dproj).ToLower.Contains(Fuera.ToLower), Copy(R, 1, 300));
  R := Build(Dproj);
  Check('R4 ...y el build compila', Compila(R), Detalle(R));
  // R5: control, add-unit de fuera sigue negado
  R := Llama('delphi_config', ['project', Dproj, 'command', 'add-unit', 'path', Victima]);
  // (revisor de baterias de la 1.27) negado POR LA JAULA (GUARD-002): `mc.rechazado` lo cumplia cualquier negativa de add-unit
  // (un parametro, el proyecto)
  Check('R5 control: add-unit con una ruta de fuera sigue negado (lo que SI se lee)', Abre(R, SR_JAIL_FMT) and
    not LeeUno(Dpr).Contains('UFuera'), Copy(R, 1, 300));
  // R6: un DeployFile de fuera
  Fixture(Dir, Dpr, Dproj, 'r6');
  Guarda(Dir + '\dentro.txt', 'se despliega'#13#10);
  R := Llama('delphi_config', ['project', Dproj, 'command', 'add-deployfile', 'platform', 'Win64', 'path', 'dentro.txt']);
  Check('R6 fixture: add-deployfile de un fichero de dentro', Abre(R, SN_CONFIG_DEPLOY_ADDED_FMT), Copy(R, 1, 300));
  var Libfuera := Fuera + '\libfuera.so';
  Guarda(Libfuera, SECRETO + #13#10);
  Antes := Sha(Libfuera);
  var Manifiesto := ChangeFileExt(Dproj, '') + '.deployproj';
  Xml := LeeUno(Dproj);
  var Man := LeeUno(Manifiesto);
  Check('R6 fixture: la entrada esta en el .dproj y en el .deployproj', Xml.Contains('LocalName="dentro.txt"') and
    Man.Contains('Include="dentro.txt"'), Copy(Man, 1, 400));
  // como queda un proyecto copiado de otra maquina: la entrada apunta a SU disco
  Guarda(Dproj, Xml.Replace('LocalName="dentro.txt"', Format('LocalName="%s"', [Libfuera])));
  Guarda(Manifiesto, Man.Replace('Include="dentro.txt"', Format('Include="%s"', [Libfuera])));
  R := Build(Dproj);
  Check('R6 el build lo niega (BUILD-050) y dice como quitarlo: remove-deployfile', Rechazado(R) and
    Es(R, SR_BUILD_LECTURA_FUERA_FMT) and R.Contains('remove-deployfile'), Copy(R, 1, 400));
  R := Llama('delphi_config', ['project', Dproj, 'command', 'remove-deployfile', 'platform', 'Win64', 'path', Libfuera]);
  Check('R6 remove-deployfile con esa ruta: QUITADO (no GUARD-002), del .dproj y del .deployproj',
    Es(R, SN_CONFIG_DEPLOY_REMOVED_FMT) and not LeeUno(Dproj).Contains('libfuera') and
    not LeeUno(Manifiesto).Contains('libfuera'), Copy(R, 1, 400));
  Check('R6 ...el fichero de fuera intacto y su contenido sin citar', (Sha(Libfuera) = Antes) and not R.Contains(SECRETO),
    Copy(R, 1, 300));
  R := Build(Dproj);
  Check('R6 ...y el build compila', Compila(R), Detalle(R));
end;

initialization
  Apunta('remove_fuera_1213', 'remove fuera 1213', TRemoveFuera1213);

end.
