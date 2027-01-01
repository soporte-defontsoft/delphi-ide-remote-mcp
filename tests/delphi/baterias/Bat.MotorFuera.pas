unit Bat.MotorFuera;

{ Lo que el MOTOR dice de fuera de las raices (P2 de las puertas, 1.18.0).

  DelphiLSP lee por el search path del proyecto lo que ninguna tool deja leer:
  medido el 9-oct-2026 contra el motor en crudo, completion daba el nombre Y EL
  VALOR de una constante de una unit de fuera, hover su firma y su ruta,
  signature la firma entera y definition la ruta; y una variable declarada
  DENTRO con un tipo de fuera listaba en `G.` los miembros de fuera en un
  fichero que ni usa esa unit (los elementos de completion no dicen de donde
  vienen: label, kind, detail, sortText). David: "recortar y negar",
  coherente con LSP-014 de references:

    F1-F4  un proyecto cuyo search path apunta FUERA de la raiz: definition,
           hover, completion y signature no sueltan nada de alli (los ajustes
           del motor ya no llevan esa carpeta), y lo dicen (LSP-037)
    F3b    el caso que tumbo el tool a tool: G declarada DENTRO con un tipo de
           fuera, y `G.` en un fichero que NO usa la unit de fuera (los
           elementos de completion no dicen de donde vienen)
    F5     diagnostics lo dice tambien (por eso la unit no se encuentra)
    F6     el MISMO proyecto con un .delphilsp.json del IDE al lado que nombra
           esa carpeta: no se toma (se fabrica el recortado)
    F7     un proyecto cuyo .dpr nombra una unit de fuera con ruta (in '...'):
           definition y hover se niegan por la ubicacion (LSP-038), completion
           y signature por el proyecto (LSP-039)
           y references por la definicion de fuera (LSP-014); F7b, con una
           entrada del .dpr que no se deja juzgar, LSP-039 sigue saltando
    F8     controles, con la zona de biblioteca APAGADA: un simbolo de dentro y
           uno de la RTL siguen contestando (el IDE no es "fuera"); F8b, una unit
           de la Library Path fuera de la instalacion; F8c, kind=declaration de
           una rutina de la RTL (lo que abre el motor, con los lugares del motor);
           F8d, references de esa rutina (el juez de "fuera" es el de LSP-038)
    F9     lo que trae un include de FUERA (revisor de la 1.38; tambien en la 1.37):
           completion daba el VALOR de su constante, desde la unidad que incluye y
           desde la que la USA. completion, signature y symbols se niegan (LSP-065),
           en cada forma de escribir la directiva y en un fuente UTF-16; hover,
           definition y diagnostics no sueltan nada; F9z, un include de DENTRO
           sigue contestando

  Mutantes: los ajustes sin recortar (F1-F5 rojos), los del IDE tomados
  igual (F6), sin la negativa por ubicacion o por proyecto (F7), sin la zona
  de biblioteca en los lugares del IDE para leer (F8, hover de Length), AbreEn con
  la jaula (F8c), references juzgando con la jaula (F8d: el binario de antes lo
  negaba con LSP-014), sin la puerta de includes (F9: el binario de antes de la 1.38
  da el valor), un filtro previo que solo mire la I mayuscula tras la llave (F9 de las
  formas en minuscula, con parentesis y UTF-16). RoutineIdentCol leyendo por la jaula es GUARDA: con la columna 0
  el motor da la misma declaracion (medido con IntToStr y con TStringList.Add).

  De tests\python\test_motor_fuera.py. }

interface

implementation

uses
  System.SysUtils, System.NetEncoding, Bat.Ide, System.JSON, System.IOUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  DPROJ = '''
    <?xml version="1.0" encoding="utf-8"?>
    <Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
      <PropertyGroup>
        <ProjectGuid>{%(guid)s}</ProjectGuid>
        <ProjectVersion>20.3</ProjectVersion>
        <FrameworkType>None</FrameworkType>
        <MainSource>%(nombre)s.dpr</MainSource>
        <Base>True</Base>
        <Config Condition="'$(Config)'==''">Debug</Config>
        <Platform Condition="'$(Platform)'==''">Win32</Platform>
        <TargetedPlatforms>1</TargetedPlatforms>
        <AppType>Console</AppType>
      </PropertyGroup>
      <PropertyGroup Condition="'$(Config)'=='Base' or '$(Base)'!=''">
        <Base>true</Base>
      </PropertyGroup>
      <PropertyGroup Condition="'$(Base)'!=''">
        <DCC_UnitSearchPath>%(busqueda)s$(DCC_UnitSearchPath)</DCC_UnitSearchPath>
        <DCC_Namespace>System;Winapi;$(DCC_Namespace)</DCC_Namespace>
      </PropertyGroup>
      <ItemGroup>
        <DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>
        %(refs)s
        <BuildConfiguration Include="Base"><Key>Base</Key></BuildConfiguration>
        <BuildConfiguration Include="Debug"><Key>Cfg_1</Key><CfgParent>Base</CfgParent></BuildConfiguration>
      </ItemGroup>
      <ProjectExtensions>
        <Borland.Personality>Delphi.Personality.12</Borland.Personality>
        <Borland.ProjectType>Application</Borland.ProjectType>
        <BorlandProject><Delphi.Personality><Source><Source Name="MainSource">%(nombre)s.dpr</Source></Source></Delphi.Personality>
        <Platforms><Platform value="Win32">True</Platform></Platforms></BorlandProject>
      </ProjectExtensions>
      <Import Project="$(BDS)\Bin\CodeGear.Delphi.Targets" Condition="Exists('$(BDS)\Bin\CodeGear.Delphi.Targets')"/>
    </Project>

    ''';
  UDENTRO = '''
    unit UDentro;
    interface
    uses System.SysUtils, UFuera;
    function Usa: Integer;
    implementation
    function Usa: Integer;
    begin
      Result := Length('x');
      Result := DesdeFuera(1, SECRETO_DE_FUERA);
      Des
    end;
    end.

    ''';
  UDENTRO2 = '''
    unit UDentro2;
    interface
    uses UFuera2;
    function Usa2: Integer;
    implementation
    function Usa2: Integer;
    begin
      Result := DesdeFuera2(1);
      Des
    end;
    end.

    ''';
  UUSAINC = '''
    unit UUsaInc;
    interface
    uses UInc;
    procedure Pon;
    implementation
    procedure Pon;
    begin
      Writeln(CLA);
      Writeln(CLAVE_DE_FUERA);
    end;
    end.

    ''';
  SECRETO = '..\..\fuera\secreto.inc';
  UINC_PUENTE = '''
    unit UInc;
    interface
    const
      {$I puente.inc}
    implementation
    end.

    ''';

type
  TMotorFuera = class(TPrueba)
  strict private
    Fugas_2: TArray<string>;
    Raiz: string;
    procedure Guarda(const Ruta: string; const ElTexto: string);
    function Proyecto(const Nombre: string; const Guid: string; const Busqueda: string; const Unidad: string; const ElTexto: string; const DprUses: string; const Refs: string): string;
    function Uri(const Path: string): string;
    function Motor(const Tool: string; const Args: array of const; Tope: Integer = 180): string;
    function Fugas(const R: string): TArray<string>;
    function Contesta(const R: string): Boolean;
    function Sitio(const R: string): TArray<string>;
  public
    procedure Mide; override;
  end;

procedure TMotorFuera.Guarda(const Ruta: string; const ElTexto: string);
begin
  CreaCarpeta(ExtractFileDir(Ruta));
  Escribe(Ruta, ElTexto.Replace(#10, #13#10));
end;

function TMotorFuera.Proyecto(const Nombre: string; const Guid: string; const Busqueda: string; const Unidad: string; const ElTexto: string; const DprUses: string; const Refs: string): string;
begin
  var P := Raiz + '\' + Nombre;
  Guarda(P + '\' + Unidad + '.pas', ElTexto);
  Guarda(P + '\' + Nombre + '.dpr', Format('program %s;'#10'{$APPTYPE CONSOLE}'#10'uses'#10'%s;'#10'begin'#10'end.'#10,
    [Nombre, DprUses]));
  Guarda(P + '\' + Nombre + '.dproj', DPROJ.Replace('%(guid)s', Guid).Replace('%(nombre)s', Nombre).Replace('%(busqueda)s',
    Busqueda).Replace('%(refs)s', Refs));
  Result := P;
end;

function TMotorFuera.Uri(const Path: string): string;
begin
  Result := 'file:///' + Path.Replace('\', '/').Replace(':', '%3A');
end;

{ La llamada, repetida mientras el motor diga que aun indexa (LSP-025). }
function TMotorFuera.Motor(const Tool: string; const Args: array of const; Tope: Integer = 180): string;
begin
  var T0 := Segundos;
  var R: string := '';
  while Segundos - T0 < Tope do
  begin
    R := Llama(Tool, Args, 120);
    if not Es(R, SR_LSP_WARMING) then
      Exit(R);
    Sleep(3000);
  end;
  Result := R;
end;

function TMotorFuera.Fugas(const R: string): TArray<string>;
begin
  Result := LosQue(Fugas_2, function(const F: string): Boolean
begin
  Result := R.Contains(F);
end);
end;

function TMotorFuera.Contesta(const R: string): Boolean;
begin
  Result := (R <> '') and not SinRespuesta(R) and not Es(R, SR_LSP_WARMING);
end;

function TMotorFuera.Sitio(const R: string): TArray<string>;
begin
  var M := TRegEx.Match(IfThen(R <> '', R, ''), '"path":"([^"]*)","line":\d+,"line0":(\d+)');
  if M.Success then
    Result := [M.Groups[1].Value, IntToStr(StrToInt(M.Groups[2].Value))]
  else
    Result := ['', IntToStr(-1)];
end;

procedure TMotorFuera.Mide;
var
  UU: string;
  Forma: string;
begin
  // su LOCALAPPDATA: la cache de ajustes del motor, solo suya. F6 y F8b toman los que el servidor fabrico para P1 (el ultimo
  // Proy-*) y en la compartida otra bateria con un proyecto Proy podia dejar el suyo (revisor de version de la 1.18.0)
  var Local := OtraCarpeta('motorfuera-local');
  Raiz := Base + '\raiz';
  // junto a la raiz, NO dentro
  var Fuera := Base + '\fuera';
  for var D in [Raiz, Fuera] do
    CreaCarpeta(D);
  Guarda(Fuera + '\UFuera.pas', '''
    unit UFuera;
    interface
    const
      SECRETO_DE_FUERA = 'texto que no deberia salir';
    function DesdeFuera(A: Integer; const B: string): Integer;
    type
      TFuera = class
        ValorDeFuera: Integer;
        procedure MetodoDeFuera(X: Integer);
      end;
    implementation
    function DesdeFuera(A: Integer; const B: string): Integer;
    begin
      Result := 42;
    end;
    procedure TFuera.MetodoDeFuera(X: Integer);
    begin
    end;
    end.

    ''');
  Guarda(Fuera + '\UFuera2.pas', '''
    unit UFuera2;
    interface
    const
      OTRO_SECRETO = 'tampoco deberia salir';
    function DesdeFuera2(A: Integer): Integer;
    implementation
    function DesdeFuera2(A: Integer): Integer;
    begin
      Result := A;
    end;
    end.

    ''');
  // la linea 9 (0-based 8) llama a DesdeFuera; la 10 empieza a escribir "Des"
  var P1 := Proyecto('Proy', '11111111-2222-3333-4444-555555555501', '..\..\fuera;', 'UDentro', UDENTRO,
    '  UDentro in ''UDentro.pas''', '<DCCReference Include="UDentro.pas"/>');
  // el mismo, con los ajustes del IDE al lado nombrando la carpeta de fuera
  var P3 := Proyecto('ProyIde', '11111111-2222-3333-4444-555555555503', '..\..\fuera;', 'UDentro', UDENTRO,
    '  UDentro in ''UDentro.pas''', '<DCCReference Include="UDentro.pas"/>');
  // el .dpr nombra la unit de fuera con ruta; el search path, limpio
  var P2 := Proyecto('Proy2', '11111111-2222-3333-4444-555555555502', '', 'UDentro2', UDENTRO2,
    '  UFuera2 in ''..\..\fuera\UFuera2.pas'','#10'  UDentro2 in ''UDentro2.pas''',
    '<DCCReference Include="..\..\fuera\UFuera2.pas"/>'#10'    <DCCReference Include="UDentro2.pas"/>');
  // F7b: el mismo, con una entrada del .dpr cuya ruta no se deja juzgar ('|' no vale en una ruta): un solo try para toda la
  // lista la vaciaba y LSP-039 no saltaba por UFuera2 (revisor de P2a, PA-M1)
  var Udentro4 := UDENTRO2.Replace('UDentro2', 'UDentro4').Replace('Usa2', 'Usa4');
  var P4 := Proyecto('Proy4', '11111111-2222-3333-4444-555555555504', '', 'UDentro4', Udentro4,
    '  UMala in ''a|b.pas'','#10'  UFuera2 in ''..\..\fuera\UFuera2.pas'','#10'  UDentro4 in ''UDentro4.pas''',
    '<DCCReference Include="..\..\fuera\UFuera2.pas"/>'#10'    <DCCReference Include="UDentro4.pas"/>');
  // F9: un include de FUERA, una forma de escribirlo por proyecto (la negativa sale antes de arrancar el motor)
  Guarda(Fuera + '\secreto.inc', '  CLAVE_DE_FUERA = ''valor de include que no deberia salir'';'#10);
  var Directivas: TArray<TArray<string>> := [['llave', Format('{$I %s}', [SECRETO])], ['minuscula', Format('{$i %s}', [SECRETO])],
    ['parentesis', Format('(*$i %s*)', [SECRETO])], ['INCLUDE', Format('{$INCLUDE %s}', [SECRETO])],
    ['IncLuDe', Format('{$IncLuDe %s}', [SECRETO])], ['comillas', Format('{$I ''%s''}', [SECRETO])],
    ['utf-16', Format('{$I %s}', [SECRETO])], ['anidado', '{$I puente.inc}']];
  var Pinc := TJson.De('{}');
  for var Num := 0 to High(Directivas) do
  begin
    var Suya := Proyecto(Format('ProyInc%d', [Num]), Format('11111111-2222-3333-4444-5555555555%.2d', [10 + Num]), '', 'UInc',
      Format('unit UInc;'#10'interface'#10'const'#10'  %s'#10'implementation'#10'end.'#10, [Directivas[Num][1]]),
      '  UInc in ''UInc.pas'','#10'  UUsaInc in ''UUsaInc.pas''',
      '<DCCReference Include="UInc.pas"/>'#10'    <DCCReference Include="UUsaInc.pas"/>');
    Pinc := Mas(Pinc, [Directivas[Num][0], Suya]);
    Guarda(Suya + '\UUsaInc.pas', UUSAINC);
  end;
  // (en UTF-16 los bytes de la directiva no van seguidos: no se puede descartar sin leerlo)
  EscribeCrudo(Pinc['utf-16'].Txt + '\UInc.pas', #$00FF#$00FE + AUtf16(
    Format('unit UInc;'#13#10'interface'#13#10'const'#13#10'  {$I %s}'#13#10'implementation'#13#10'end.'#13#10, [SECRETO])));

  // (el include de dentro que trae el de fuera)
  Guarda(Pinc['anidado'].Txt + '\puente.inc', Format('  {$I %s}'#10, [SECRETO]));
  // F9z, el control: un include de DENTRO
  var Pdentro := Proyecto('ProyIncDentro', '11111111-2222-3333-4444-555555555530', '', 'UInc', '''
    unit UInc;
    interface
    const
      {$I dentro.inc}
    implementation
    end.

    ''', '  UInc in ''UInc.pas'','#10'  UUsaInc in ''UUsaInc.pas''', '<DCCReference Include="UInc.pas"/>'#10'    <DCCReference Include="UUsaInc.pas"/>');
  Guarda(Pdentro + '\dentro.inc', '  CLAVE_DE_DENTRO = ''valor de dentro'';'#10);
  Guarda(Pdentro + '\UUsaInc.pas', UUSAINC.Replace('CLAVE_DE_FUERA', 'CLAVE_DE_DENTRO'));
  // F9b: el include que trae el de fuera NO esta junto a la unidad: en la carpeta del proyecto (la unidad, en una subcarpeta)
  // y en una carpeta de su search path. symbols lo buscaba solo junto a la unidad, y el arbol salia con lo de fuera (rev7 de
  // la 1.38, medido: ROJO contra d2cf0e4f)
  var PuenteAFuera := Format('  {$I ''%s''}'#10, [Fuera + '\secreto.inc']);
  var Psub := Proyecto('ProyIncSub', '11111111-2222-3333-4444-555555555550', '', 'UUsaInc', UUSAINC, '  UInc in ''sub\UInc.pas'','#10'  UUsaInc in ''UUsaInc.pas''', '<DCCReference Include="sub\UInc.pas"/>'#10'    <DCCReference Include="UUsaInc.pas"/>');
  Guarda(Psub + '\sub\UInc.pas', UINC_PUENTE);
  Guarda(Psub + '\puente.inc', PuenteAFuera);
  var Pbus := Proyecto('ProyIncBusca', '11111111-2222-3333-4444-555555555551', '..\libinc;', 'UInc', UINC_PUENTE,
    '  UInc in ''UInc.pas'','#10'  UUsaInc in ''UUsaInc.pas''',
    '<DCCReference Include="UInc.pas"/>'#10'    <DCCReference Include="UUsaInc.pas"/>');
  Guarda(Pbus + '\UUsaInc.pas', UUSAINC);
  Guarda(Raiz + '\libinc\puente.inc', PuenteAFuera);
  // F10: el campo de una clase GENERICA de fuera, por una instancia: definition calla (el motor no lo resuelve) y hover daba
  // su firma (revisor de la 1.38; la r12, igual)
  Guarda(Fuera + '\UFueraG.pas', '''
    unit UFueraG;
    interface
    type
      TPilaF<T> = class
      public
        FCampoSecreto: Integer;
        FTope: T;
      end;
    implementation
    end.

    ''');
  var Pgen := Proyecto('ProyGen', '11111111-2222-3333-4444-555555555540', '', 'UDentroG2', '''
    unit UDentroG2;
    interface
    uses UFueraG;
    procedure Mira;
    implementation
    procedure Mira;
    var
      P: TPilaF<Integer>;
    begin
      P := nil;
      if P.FTope = 0 then
        Exit;
    end;
    end.

    ''', '  UFueraG in ''..\..\fuera\UFueraG.pas'','#10'  UDentroG2 in ''UDentroG2.pas''', '<DCCReference Include="..\..\fuera\UFueraG.pas"/>'#10'    <DCCReference Include="UDentroG2.pas"/>');
  // un intermedio de un escritor de ajustes que murio a medias y uno de uno vivo: la purga de los ajustes no los veia
  // (empiezan por '.'; V17 de la 1.23)
  var Viejo, Fresco: string;
  PlantaIntermedios(Local + '\DelphiLspMcp\configs', Viejo, Fresco);
  // la zona de biblioteca APAGADA: la RTL no es de la jaula, y aun asi el motor tiene que poder hablar de ella (F8)
  Arranca(['DELPHI_MCP_ROOTS=' + Raiz, 'DELPHI_MCP_LIBRARY_ZONE=0', 'LOCALAPPDATA=' + Local], 240);
  var CfgsIde := P3 + '\ProyIde.delphilsp.json';
  Fugas_2 := ['UFuera.pas', 'UFuera2.pas', 'texto que no deberia salir', 'tampoco deberia salir', 'DesdeFuera(A', 'DesdeFuera2(A', 'UFuera.DesdeFuera', 'UFuera2.DesdeFuera2', 'ValorDeFuera', 'MetodoDeFuera', 'valor de include que no deberia salir'];
  // F3b: G declarada DENTRO (UDentroG usa UFuera) y `G.` en UUsaG, que solo usa UDentroG
  Guarda(P1 + '\UDentroG.pas', '''
    unit UDentroG;
    interface
    uses UFuera;
    var
      G: TFuera;
    implementation
    end.

    ''');
  var UG := P1 + '\UUsaG.pas';
  Guarda(UG, '''
    unit UUsaG;
    interface
    uses UDentroG;
    implementation
    procedure P;
    begin
      G.
    end;
    end.

    ''');
  // que CONTESTO: un timeout, un error de transporte o un LSP-025 tras el tope no sueltan nada tampoco, y los checks de solo
  // ausencia pasaban con ellos (revisor de version de la 1.18.0)
  var U1 := P1 + '\UDentro.pas';
  // F8 primero (calienta el motor): lo de dentro y la RTL contestan
  var R := Motor('delphi_definition', ['path', U1, 'line', 5, 'character', 10]);
  // una negativa tambien la nombra (revisor de baterias de la 1.27)
  Check('F8 definition de un simbolo de DENTRO: contesta con su ruta', not Fallo(R) and R.Contains('UDentro.pas') and
    not Es(R, SR_LSP_DEF_FUERA_FMT), Copy(R, 1, 300));
  Check('F0 al fabricar los ajustes, la purga quita el intermedio de un escritor muerto y deja el de uno vivo',
    not Existe(Viejo) and Existe(Fresco), Junta(Nombres(ExtractFileDir(Viejo))));
  R := Motor('delphi_hover', ['path', U1, 'line', 7, 'character', 13]);
  Check('F8 hover de Length (la RTL, zona de biblioteca APAGADA): contesta su firma', not Fallo(R) and
    R.Contains('Length') and not Es(R, SR_LSP_DEF_FUERA_FMT), Copy(R, 1, 300));
  R := Motor('delphi_definition', ['path', U1, 'line', 8, 'character', 14]);
  Check('F1 definition de un simbolo de una unit del search path de FUERA: nada de alli, y la nota LSP-037',
    (Fugas(R) = nil) and Es(R, SN_LSP_RECORTE_FMT), Dice([Junta(Fugas(R)), Copy(R, 1, 300)]));
  R := Motor('delphi_hover', ['path', U1, 'line', 8, 'character', 14]);
  Check('F2 hover: ni su firma ni su ruta, y lo dice (LSP-037)', Contesta(R) and Es(R, SN_LSP_RECORTE_FMT) and
    (Fugas(R) = nil), Dice([Junta(Fugas(R)), Copy(R, 1, 300)]));
  R := Motor('delphi_completion', ['path', U1, 'line', 9, 'character', 5]);
  Check('F3 completion: ni sus nombres ni el VALOR de su constante, y lo dice (LSP-037)', Contesta(R) and
    Es(R, SN_LSP_RECORTE_FMT) and (Fugas(R) = nil) and not R.Contains('SECRETO_DE_FUERA') and not R.Contains('"DesdeFuera"'),
    Dice([Junta(Fugas(R)), Copy(R, 1, 400)]));
  R := Motor('delphi_signature', ['path', U1, 'line', 8, 'character', 23]);
  Check('F4 signature: ni su firma, y lo dice (LSP-037)', Contesta(R) and Es(R, SN_LSP_RECORTE_FMT) and (Fugas(R) = nil),
    Dice([Junta(Fugas(R)), Copy(R, 1, 300)]));
  R := Motor('delphi_completion', ['path', UG, 'line', 6, 'character', 4, 'trigger', '.']);
  Check('F3b completion de `G.` (G de dentro, tipo de fuera, el fichero no usa la unit): ni un miembro de fuera',
    Contesta(R) and Es(R, SN_LSP_RECORTE_FMT) and (Fugas(R) = nil), Dice([Junta(Fugas(R)), Copy(R, 1, 300)]));
  R := Llama('delphi_diagnostics', ['path', U1], 120);
  for var X := 0 to 19 do
  begin
    if not Es(R, SN_LSP_HINT_HOVER_USAGES) and not R.Contains('in progress') then
      Break;
    Sleep(3000);
    R := Llama('delphi_diagnostics', ['path', U1], 120);
  end;
  Check('F5 diagnostics: dice por que esa unit no se encuentra (LSP-037)', Es(R, SN_LSP_RECORTE_FMT) and (Fugas(R) = nil),
    Copy(R, 1, 400));
  // F8b: una unit de la Library Search Path FUERA de la instalacion (componentes, GetIt), con la zona APAGADA: el motor puede
  // hablar de ella (ltBiblioteca: la instalacion ya es del IDE y no mide esto). Sus carpetas, las de los ajustes que el
  // servidor fabrico para P1; la instalacion, la de sus fuentes
  var Cdir := Local + '\DelphiLspMcp\configs';
  // los ultimos que fabrico para ese proyecto
  var Fab := '';
  for var F in Nombres(Cdir) do
    if F.StartsWith('Proy-') and ((Fab = '') or (TFile.GetLastWriteTime(Cdir + '\' + F) >= TFile.GetLastWriteTime(Cdir + '\' + Fab))) then
      Fab := F;
  var St := TJson.Cargado(SinMarca(TextoUtf8(Cdir + '\' + Fab))).Debe('settings');
  var Rutas := Cada(St.Debe('browsingPaths').Textos, function(U_: string): string
begin
  Result := TNetEncoding.URL.Decode(U_.Substring(Length('file:///')), []).Replace('/', '\');
end);
  // la instalacion, por quien la sabe (delphi_installs): la deducia de la primera browsingPath, que era
  // <inst>\source\rtl\common con la lista a mano de antes de la 1.20.2; con el Browsing Path del IDE la primera es OCX\Servers
  // y la unidad elegida salia de la instalacion (revisor de baterias, 18-oct-2026)
  var Inst := RaizDelIde(Srv) + '\';
  Check('F8b preparacion: la carpeta de la instalacion activa (delphi_installs)', TDirectory.Exists(Inst), Inst);
  var Unidad: string := '';
  for var D in Rutas do
  begin
    if D.ToLower.StartsWith(Inst.ToLower) or not TDirectory.Exists(D) then
      Continue;
    var Pas := Ordena(LosQue(Nombres(D), function(const F: string): Boolean
begin
  Result := F.ToLower.EndsWith('.pas');
end));
    if Pas <> nil then
    begin
      Unidad := ChangeFileExt(Pas[0], '');
      Break;
    end;
  end;
  if Unidad <> '' then
  begin
    var UB := P1 + '\UBib.pas';
    Guarda(UB, Format('unit UBib;'#10'interface'#10'uses %s;'#10'implementation'#10'end.'#10, [Unidad]));
    R := Motor('delphi_definition', ['path', UB, 'line', 2, 'character', 6]);
    Check('F8b definition de una unit de la Library Search Path fuera de la instalacion (zona APAGADA): contesta',
      R.ToLower.Contains((Unidad + '.pas').ToLower) and not Es(R, SR_LSP_DEF_FUERA_FMT), Dice([Unidad, Copy(R, 1, 300)]));
  end
  else
    Writeln('NOTA: F8b no se mide: esta maquina no tiene carpetas de la Library Search Path fuera de la instalacion');
  // F8c: kind=declaration de una rutina de la RTL (zona APAGADA): la cadena abre el destino en el motor (AbreEn) y lo lee
  // (RoutineIdentCol) con los lugares del MOTOR, no con la jaula - contestaba GUARD-002 (tambien antes de P2) mientras
  // definition daba esa misma ubicacion
  var UD := P1 + '\UDecl.pas';
  Guarda(UD, '''
    unit UDecl;
    interface
    uses System.SysUtils;
    function F: string;
    implementation
    function F: string;
    begin
      Result := IntToStr(1);
    end;
    end.

    ''');
  var Rdef := Motor('delphi_definition', ['path', UD, 'line', 7, 'character', 14]);
  var Rdec := Motor('delphi_definition', ['path', UD, 'line', 7, 'character', 14, 'kind', 'declaration']);
  // (la respuesta de P1 lleva detras la nota LSP-037: se leen la ruta y la linea del texto, no de un JSON limpio)
  var Par3 := Sitio(Rdef);
  var Pdef := Par3[0];
  var Ldef := Par3[1];
  var Par4 := Sitio(Rdec);
  var Pdec := Par4[0];
  var Ldec := Par4[1];
  Check('F8c definition kind=declaration de una rutina de la RTL (zona APAGADA): la de la interface, antes que su ' +
      'cuerpo (no GUARD-002)', Pdec.EndsWith('System.SysUtils.pas') and (Pdec = Pdef) and (0 <= StrToInt(Ldec)) and (StrToInt(Ldec) < StrToInt(Ldef)),
    Dice([Ldef, Ldec, Copy(Rdef, 1, 150), Copy(Rdec, 1, 300)]));
  // F8d: references de esa misma rutina de la RTL (zona APAGADA): sus usos de DENTRO, no LSP-014 ("fuera" es lo que el motor
  // no puede ensenar: el IDE no lo es)
  var T0 := Segundos;
  while True do
  begin
    R := Llama('delphi_references', ['path', UD, 'line', 7, 'character', 14], 120);
    if not (Es(R, SR_LSP_WARMING) or Es(R, SR_REFS_WARMING_FMT)) or (Segundos - T0 > 180) then
      Break;
    Sleep(3000);
  end;
  // una negativa tambien la nombra (revisor de baterias de la 1.27)
  Check('F8d references de una rutina de la RTL (zona APAGADA): su uso de dentro, no LSP-014', not Fallo(R) and
    not Es(R, SR_REFS_TARGET_OUTSIDE_FMT) and R.Contains('UDecl.pas'), Copy(R, 1, 300));
  // F6: unos ajustes "del IDE" al lado, que FUNCIONAN y nombran la carpeta de fuera: los que el servidor fabrico para P1 (de
  // su cache), con ese proyecto y esa carpeta anadida. Unos minimos (sin los prefijos ni la RTL) no compilaban nada y F6
  // pasaba aunque se tomasen (su mutante lo midio)
  var Ide := TJson.Cargado(SinMarca(TextoUtf8(Cdir + '\' + Fab)));
  St := Ide.Debe('settings');
  St := Mas(St, ['project', Uri(P3 + '\ProyIde.dpr')]);
  St := Mas(St, ['dccOptions', StringReplace(St.Debe('dccOptions').Txt, '-U"', Format('-U"%s;', [Fuera]), [])]);
  St := Mas(St, ['browsingPaths', ListaDe(St.Debe('browsingPaths').Textos + [Uri(Fuera)])]);
  Escribe(CfgsIde, Mas(Ide, ['settings', St.Copia]).Txt);
  var U3 := P3 + '\UDentro.pas';
  var R1 := Motor('delphi_hover', ['path', U3, 'line', 8, 'character', 14]);
  var R2 := Motor('delphi_completion', ['path', U3, 'line', 9, 'character', 5]);
  Check('F6 con un .delphilsp.json del IDE que nombra la carpeta de fuera: no se toma (ni hover ni completion sueltan nada)',
    Contesta(R1) and Contesta(R2) and (Fugas(R1) = nil) and (Fugas(R2) = nil) and not R2.Contains('SECRETO_DE_FUERA'),
    Dice([Junta(Fugas(R1)), Junta(Fugas(R2)), Copy(R1, 1, 200)]));
  var U2 := P2 + '\UDentro2.pas';
  R := Motor('delphi_definition', ['path', U2, 'line', 7, 'character', 14]);
  Check('F7 definition de un simbolo de una unit que el .dpr nombra FUERA: LSP-038, sin su ruta',
    Es(R, SR_LSP_DEF_FUERA_FMT) and (Fugas(R) = nil), Copy(R, 1, 300));
  R := Motor('delphi_hover', ['path', U2, 'line', 7, 'character', 14]);
  Check('F7 hover: LSP-038', Es(R, SR_LSP_DEF_FUERA_FMT) and (Fugas(R) = nil), Copy(R, 1, 300));
  R := Motor('delphi_completion', ['path', U2, 'line', 8, 'character', 5]);
  Check('F7 completion: LSP-039 (nombra la unit, que esta en el .dpr del agente)', Es(R, SR_LSP_NOMBRES_FUERA_FMT) and
    R.Contains('UFuera2') and (Fugas(R) = nil), Copy(R, 1, 300));
  R := Motor('delphi_signature', ['path', U2, 'line', 7, 'character', 24]);
  Check('F7 signature: LSP-039', Es(R, SR_LSP_NOMBRES_FUERA_FMT) and (Fugas(R) = nil), Copy(R, 1, 300));
  R := Motor('delphi_completion', ['path', P4 + '\UDentro4.pas', 'line', 8, 'character', 5]);
  Check('F7b completion con una entrada del .dpr que no se deja juzgar: LSP-039 igual (nombra UFuera2)',
    Es(R, SR_LSP_NOMBRES_FUERA_FMT) and R.Contains('UFuera2') and (Fugas(R) = nil), Copy(R, 1, 300));
  R := Motor('delphi_references', ['path', U2, 'line', 7, 'character', 14]);
  // (lo niega LSP-014 antes de leer: la puerta de LoadSourceText, que no dejaria leer el fichero de la definicion, es aqui una
  // GUARDA)
  Check('F7 references: LSP-014, sin nada de la unit de fuera', Es(R, SR_REFS_TARGET_OUTSIDE_FMT) and (Fugas(R) = nil),
    Copy(R, 1, 300));
  // F9: el include de fuera, en cada forma de escribirlo
  var Filas1: TArray<TArray<string>> := [
    ['llave', Format('{$I %s}', [SECRETO])],
    ['minuscula', Format('{$i %s}', [SECRETO])],
    ['parentesis', Format('(*$i %s*)', [SECRETO])],
    ['INCLUDE', Format('{$INCLUDE %s}', [SECRETO])],
    ['IncLuDe', Format('{$IncLuDe %s}', [SECRETO])],
    ['comillas', Format('{$I ''%s''}', [SECRETO])],
    ['utf-16', Format('{$I %s}', [SECRETO])],
    ['anidado', '{$I puente.inc}']];
  for var Fila in Filas1 do
  begin
    Forma := Fila[0];
    var X := Fila[1];
    UU := Pinc[Forma].Txt + '\UUsaInc.pas';
    R := Motor('delphi_completion', ['path', UU, 'line', 7, 'character', 13]);
    Check(Format('F9 completion en la unidad que USA a la que incluye algo de FUERA (%s): LSP-065, sin su valor', [Forma]),
      Es(R, SR_LSP_INCLUDE_FUERA_FMT) and (Fugas(R) = nil), Copy(R, 1, 300));
  end;
  var PI := Pinc['llave'].Txt;
  var UI := PI + '\UInc.pas';
  UU := PI + '\UUsaInc.pas';
  R := Motor('delphi_completion', ['path', UI, 'line', 3, 'character', 2]);
  Check('F9 completion en la unidad que incluye: LSP-065', Es(R, SR_LSP_INCLUDE_FUERA_FMT) and (Fugas(R) = nil),
    Copy(R, 1, 300));
  R := Motor('delphi_signature', ['path', UU, 'line', 8, 'character', 10]);
  Check('F9 signature: LSP-065', Es(R, SR_LSP_INCLUDE_FUERA_FMT) and (Fugas(R) = nil), Copy(R, 1, 300));
  R := Motor('delphi_symbols', ['path', UI, 'mode', 'full']);
  Check('F9 symbols de la unidad que incluye: LSP-065 (lo del include sale en el arbol como suyo)',
    Es(R, SR_LSP_INCLUDE_FUERA_FMT) and (Fugas(R) = nil) and not R.Contains('CLAVE_DE_FUERA'), Copy(R, 1, 300));
  R := Motor('delphi_symbols', ['path', UU, 'mode', 'full']);
  Check('F9 symbols de la que solo la USA: su arbol (Pon), sin nada del include', Contesta(R) and not Fallo(R) and
    R.Contains('"Pon"') and (Fugas(R) = nil), Copy(R, 1, 300));
  // F9b: ...y con el include que lo trae en la carpeta del proyecto, o en una de su search path
  var Filas2: TArray<TArray<string>> := [
    ['en la carpeta del proyecto, y la unidad en una subcarpeta', Psub + '\sub\UInc.pas'],
    ['en una carpeta del search path', Pbus + '\UInc.pas']];
  for var Fila in Filas2 do
  begin
    var Donde := Fila[0];
    var UiLeido := Fila[1];
    R := Motor('delphi_symbols', ['path', UiLeido, 'mode', 'full']);
    Check(Format('F9b symbols con el include que trae el de fuera %s: LSP-065', [Donde]), Es(R, SR_LSP_INCLUDE_FUERA_FMT) and
      (Fugas(R) = nil) and not R.Contains('CLAVE_DE_FUERA'), Copy(R, 1, 300));
  end;
  for var Tool in ['delphi_hover', 'delphi_definition'] do
  begin
    R := Motor(Tool, ['path', UU, 'line', 8, 'character', 12]);
    Check(Format('F9 %s de la constante del include: se niega por su sitio (LSP-038), sin su valor', [Tool.Substring(7)]),
      Es(R, SR_LSP_DEF_FUERA_FMT) and (Fugas(R) = nil), Copy(R, 1, 300));
  end;
  R := Llama('delphi_diagnostics', ['path', UI], 120);
  Check('F9 diagnostics de la unidad que incluye: contesta, sin nada del include', Contesta(R) and (Fugas(R) = nil),
    Copy(R, 1, 300));
  R := Motor('delphi_hover', ['path', Pgen + '\UDentroG2.pas', 'line', 10, 'character', 9]);
  Check('F10 hover del campo de tipo T de una generica de FUERA por una instancia (definition calla): se niega, sin su firma',
    Contesta(R) and Es(R, SR_LSP_NOMBRES_FUERA_FMT) and not R.Contains('TPilaF<'), Copy(R, 1, 300));
  var UZ := Pdentro + '\UUsaInc.pas';
  R := Motor('delphi_completion', ['path', UZ, 'line', 7, 'character', 13]);
  Check('F9z completion con un include de DENTRO: contesta, con la constante que trae', Contesta(R) and not Fallo(R) and
    R.Contains('CLAVE_DE_DENTRO'), Copy(R, 1, 300));
end;

initialization
  Apunta('motor_fuera', 'motor fuera', TMotorFuera);

end.
