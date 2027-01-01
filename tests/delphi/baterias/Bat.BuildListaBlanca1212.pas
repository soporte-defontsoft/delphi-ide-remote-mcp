unit Bat.BuildListaBlanca1212;

{ El build en LISTA BLANCA (1.21.2). Hasta la 1.21.1 la puerta del build era
  una lista negra de 21 tareas de MSBuild: lo que la lista no conocia, compilaba;
  y lo que el build LEE por lo que el proyecto escribe (el icono, el manifiesto,
  los search paths, un .rc, un DCCReference) no lo juzgaba nadie (hallazgo de la
  1.20.1: un RcCompile y un Manifest_File de fuera acababan en el .res y el exe).
  Fixtures INERTES: lo negado no llega a msbuild y, si llegara, no ejecutaria
  nada (un <Foo/>, un <Touch Files=""/>, un icono, un .rc, un .pas vacio).

    W1  un elemento desconocido bajo <Project> se niega por su nombre y su padre
    W2  dentro de un <Target>: un elemento desconocido, y una tarea conocida
        nombrada como tarea (a <touch> task)
    W3  un <Target> INERTE (Message, ItemGroup, CallTarget) compila
    W4  un elemento desconocido dentro de un COMENTARIO no se niega (msbuild no
        lo ve: la lista blanca es fiel al juez)
    W5  XML que no se puede seguir (un cierre que no casa) se niega diciendolo
    W6  Icon_MainIcon de FUERA de las raices: BUILD-050; el mismo icono DENTRO
        (relativo) compila
    W7  Manifest_File de fuera: BUILD-050
    W8  DCC_UnitSearchPath de fuera: absoluto, relativo con .., y uno que NO
        existe (se juzga la ruta, no si existe: nada de oraculos)
    W9  DCC_UnitSearchPath dentro (lib;$(DCC_UnitSearchPath)) compila
    W10 RcCompile cuyo .rc nombra un fichero de fuera: BUILD-052 (con la
        negativa del lector del .rc dentro); el .rc que nombra uno de dentro compila;
        un RcItem (un .gif RCDATA, un FICHERO, no un guion) de dentro compila y uno
        de fuera es BUILD-050 por su ruta (1.21.3: se leia como guion y citaba sus
        bytes, BUILD-052 con basura)
    W11 DCC_AdditionalSwitches no vacio: negado; con AllowBuildScripts compila
    W12 un ENLACE DURO en el arbol del proyecto a un fichero de fuera: BUILD-053;
        uno entre dos ficheros de dentro compila (donde Windows lista los
        nombres; donde no - el %TEMP% de la app MSIX, error 50 - se niega
        cerrado, y se dice)
    W13 DCCReference de fuera: BUILD-050, tambien dentro de una lista (a;b)
    W14 lo que no es una ruta (VerInfo_Keys, un define, un texto con ':', una
        URL) no se juzga: compila; un flujo alternativo (f.ico:s) se juzga por
        su fichero: el de fuera, BUILD-050

    W15 (1.38, informe de campo) DCC_DependencyCheckOutputName, que traen los
        .dproj de un Delphi viejo y ningun target del IDE de ahora nombra, con
        una ruta de fuera: compila (se negaba, "a path the build READS"); si el
        proyecto la usa en un search path, BUILD-050; y otra que tampoco lee
        nadie pero que no es de las candidatas, negada como siempre
    W16 (1.39) una propiedad puesta DENTRO de un <Target>: la puerta no sabe lo que
        vale y la daba por vacia. Con dos trozos de dentro que juntos salen de las
        raices dcc compilaba una unidad de FUERA (medido, tambien con la 1.37.0), y
        con la de W15 escrita con una entidad, otra vez (solo la 1.38.0). Y el
        <Output> de una tarea, por lo mismo (el icono pasaba). BUILD-017

  W1, W2 (foo), W5, W6, W7, W8, W10, W11, W12 y W13 son ROJAS contra 1.21.1
  (pasar su exe como argumento).

  De tests\python\test_build_lista_blanca_1212.py. }

interface

implementation

uses
  Bat.Maquina, System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

const
  N_ = 0;

type
  TBuildListaBlanca1212 = class(TPrueba)
  strict private
    Srv_: TCliente;
    function Attr(const V: string): string;
    procedure Fixture(out ASale1: string; out ASale2: string; out ASale3: string; const Nombre: string);
    procedure Guarda(const Proyecto: string; const Xml: string; const Payload: string);
    function Build(const Proyecto: string; const Servidor: TCliente = nil): string;
    function Compila(const R: string): Boolean;
    function Detalle(const R: string): string;
    function Peligro(const R: string; const Motivo: string): Boolean;
    function FaltaLaAjena(const R: string): Boolean;
    function LecturaFuera(const R: string; const Elemento: string): Boolean;
  public
    procedure Mide; override;
  end;

function TBuildListaBlanca1212.Attr(const V: string): string;
begin
  Result := EscapaXml(V).Replace('"', '&quot;');
end;


{ Un proyecto de consola nuevo (delphi_create) en su carpeta: (carpeta, .dproj, xml). }
procedure TBuildListaBlanca1212.Fixture(out ASale1: string; out ASale2: string; out ASale3: string; const Nombre: string);
var
  Xml: string;
begin
  var Dir := Base + '\' + Nombre;
  var Salida := Srv_.Call('delphi_create', ['kind', 'project-console', 'name', 'Fixture', 'dir', Dir]);
  Check(Nombre + ': fixture creada', Abre(Salida, SK_CREATE_CREADO_PROYECTO_FMT), Copy(Salida, 1, 200));
  var Proyecto := Dir + '\Fixture.dproj';
  Xml := TextoUtf8(Proyecto);
  ASale1 := Dir;
  ASale2 := Proyecto;
  ASale3 := Xml;
end;

procedure TBuildListaBlanca1212.Guarda(const Proyecto: string; const Xml: string; const Payload: string);
begin
  EscribeCrudo(Proyecto, #$EF#$BB#$BF + AUtf8(Xml.Replace('</Project>', Payload + '</Project>')));
end;

function TBuildListaBlanca1212.Build(const Proyecto: string; const Servidor: TCliente = nil): string;
begin
  Result := (if Servidor <> nil then Servidor else Srv_).Call('delphi_build', ['project', Proyecto, 'platform', 'Win64'], 600);
end;

function TBuildListaBlanca1212.Compila(const R: string): Boolean;
begin
  Result := TJson.De(R)['success'].Si;
end;

function TBuildListaBlanca1212.Detalle(const R: string): string;
begin
  Result := IfThen(TJson.De(R)['firstError'].Algo, TJson.De(R)['firstError'].Txt, Copy(R, 1, 400));
end;

function TBuildListaBlanca1212.Peligro(const R: string; const Motivo: string): Boolean;
begin
  Result := Rechazado(R) and Es(R, SR_BUILD_HAZARD_FMT) and R.Contains(Motivo);
end;

{ El build corrio y dcc no encontro la unidad de fuera (W16). }
function TBuildListaBlanca1212.FaltaLaAjena(const R: string): Boolean;
begin
  Result := TJson.De(R)['success'].No and Detalle(R).Contains('Unit ''UAjenaW16'' not found');
end;

function TBuildListaBlanca1212.LecturaFuera(const R: string; const Elemento: string): Boolean;
begin
  Result := Rechazado(R) and Es(R, SR_BUILD_LECTURA_FUERA_FMT) and R.Contains(Format('<%s>', [Elemento]));
end;

procedure TBuildListaBlanca1212.Mide;
var
  Fuente: string;
begin
  // FUERA de la raiz del servidor (DELPHI_MCP_ROOTS = BASE), hermana de BASE
  var Fuera := OtraCarpeta('build-lista-blanca-fuera');
  Srv_ := Arranca(['DELPHI_MCP_ROOTS=' + Base], 600);
  var IDEIcono := RaizDelIde(Srv_) + '\bin\delphi_PROJECTICON.ico';
  try
    // W1-W5: la estructura
    var Dir: string;
    var Proyecto: string;
    var Xml: string;
    Fixture(Dir, Proyecto, Xml, 'estructura');
    var R := Build(Proyecto);
    Check('W0 control: el proyecto recien creado compila', Compila(R), Detalle(R));
    Guarda(Proyecto, Xml, '<Foo/>');
    R := Build(Proyecto);
    Check('W1 un <Foo/> bajo <Project> se niega por su nombre y su padre', Peligro(R, 'a <foo> element inside <project>'),
      Copy(R, 1, 300));
    Guarda(Proyecto, Xml, '<Target Name="T" AfterTargets="Build"><ItemGroup/><Foo/></Target>');
    R := Build(Proyecto);
    Check('W2 un <Foo/> dentro de un <Target> se niega', Peligro(R, 'a <foo> element inside <target>'), Copy(R, 1, 300));
    Guarda(Proyecto, Xml, '<Target Name="T" AfterTargets="Build"><Touch Files=""/></Target>');
    R := Build(Proyecto);
    Check('W2 una tarea conocida se nombra como tarea (a <touch> task)', Peligro(R, 'a <touch> task'), Copy(R, 1, 300));
    Guarda(Proyecto, Xml, '<Target Name="T" AfterTargets="Build"><Message Text="inerte" ' +
        'Importance="high"/><ItemGroup><LbItem Include="x"/></ItemGroup><CallTarget Targets="T2"/></Target><Target ' +
        'Name="T2"><Message Text="dos"/></Target>');
    R := Build(Proyecto);
    Check('W3 un <Target> INERTE (Message, ItemGroup, CallTarget) compila', Compila(R), Detalle(R));
    Guarda(Proyecto, Xml, '<!-- <Foo/> <Target><Bar/></Target> -->');
    R := Build(Proyecto);
    Check('W4 un elemento desconocido dentro de un comentario no se niega (msbuild no lo ve)', Compila(R), Detalle(R));
    Guarda(Proyecto, Xml, '<PropertyGroup><X>1</PropertyGroup>');
    R := Build(Proyecto);
    Check('W5 XML que no se puede seguir se niega diciendo que cierra que',
      Peligro(R, 'XML that cannot be followed (</propertygroup> closes <x>)'), Copy(R, 1, 300));
    // W6-W9, W13, W14: lo que el build lee
    Fixture(Dir, Proyecto, Xml, 'lecturas');
    var IconoFuera := Fuera + '\icono.ico';
    CopiaFichero(IDEIcono, IconoFuera);
    Guarda(Proyecto, Xml, Format('<PropertyGroup><Icon_MainIcon>%s</Icon_MainIcon></PropertyGroup>', [EscapaXml(IconoFuera)]));
    R := Build(Proyecto);
    Check('W6 Icon_MainIcon de FUERA de las raices: BUILD-050 nombrando el elemento', LecturaFuera(R, 'Icon_MainIcon'),
      Copy(R, 1, 300));
    CopiaFichero(IDEIcono, Dir + '\icono.ico');
    Guarda(Proyecto, Xml, '<PropertyGroup><Icon_MainIcon>icono.ico</Icon_MainIcon></PropertyGroup>');
    R := Build(Proyecto);
    Check('W6 el mismo icono DENTRO (relativo al proyecto) compila', Compila(R), Detalle(R));
    var Manifiesto := Fuera + '\app.manifest';
    Escribe(Manifiesto, Crlf('<assembly/>'));
    Guarda(Proyecto, Xml, Format('<PropertyGroup><Manifest_File>%s</Manifest_File></PropertyGroup>', [EscapaXml(Manifiesto)]));
    R := Build(Proyecto);
    Check('W7 Manifest_File de fuera: BUILD-050', LecturaFuera(R, 'Manifest_File'), Copy(R, 1, 300));
    var Filas1: TArray<TArray<string>> := [
      [Fuera, 'absoluto'],
      ['..\..\' + ExtractFileName(Fuera), 'relativo con ..'],
      ['C:\no-existe-1212\lib', 'que no existe']];
    for var Fila in Filas1 do
    begin
      var Valor := Fila[0];
      var Rotulo := Fila[1];
      Guarda(Proyecto, Xml, Format('<PropertyGroup><DCC_UnitSearchPath>%s;$(DCC_UnitSearchPath)</DCC_UnitSearchPath></PropertyGroup>', [EscapaXml(Valor)]));
      R := Build(Proyecto);
      Check(Format('W8 DCC_UnitSearchPath de fuera (%s): BUILD-050', [Rotulo]), LecturaFuera(R, 'DCC_UnitSearchPath'),
        Copy(R, 1, 300));
    end;
    CreaCarpeta(Dir + '\lib');
    Guarda(Proyecto, Xml, '<PropertyGroup><DCC_UnitSearchPath>lib;$(DCC_UnitSearchPath)</DCC_UnitSearchPath></PropertyGroup>');
    R := Build(Proyecto);
    Check('W9 DCC_UnitSearchPath dentro (lib;$(DCC_UnitSearchPath)) compila', Compila(R), Detalle(R));
    var Ajena := Fuera + '\Ajena.pas';
    Escribe(Ajena, Crlf('unit Ajena;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10));
    Guarda(Proyecto, Xml, Format('<ItemGroup><DCCReference Include="%s"/></ItemGroup>', [Attr(Ajena)]));
    R := Build(Proyecto);
    Check('W13 DCCReference de fuera: BUILD-050', LecturaFuera(R, 'DCCReference'), Copy(R, 1, 300));
    // un Include es una LISTA para msbuild: el segundo de la lista tambien se juzga
    Guarda(Proyecto, Xml, Format('<ItemGroup><DCCReference Include="Fixture.dpr;%s"/></ItemGroup>', [Attr(Ajena)]));
    R := Build(Proyecto);
    Check('W13 ...y dentro de una lista (dentro.dpr;fuera.pas) tambien', LecturaFuera(R, 'DCCReference'), Copy(R, 1, 300));
    Guarda(Proyecto, Xml, '<PropertyGroup><VerInfo_Keys>CompanyName=;FileDescription=$(MSBuildProjectName);Comments=D:\no\es\ruta</VerInfo_Keys><DCC_Define>LB1212;$(DCC_Define)</DCC_Define><LbTexto>Version: 1.0 (c) Acme</LbTexto><LbUrl>https://example.invalid/x</LbUrl></PropertyGroup>');
    R := Build(Proyecto);
    Check('W14 lo que no es una ruta (VerInfo_Keys, un define, un texto con :, una URL) no se juzga: compila', Compila(R),
      Detalle(R));
    // un flujo alternativo (f:s) se juzga por SU fichero: el de fuera, negado
    Guarda(Proyecto, Xml, Format('<PropertyGroup><Icon_MainIcon>%s:flujo</Icon_MainIcon></PropertyGroup>',
      [EscapaXml(IconoFuera)]));
    R := Build(Proyecto);
    Check('W14 un flujo alternativo de un fichero de fuera (icono.ico:flujo): BUILD-050', LecturaFuera(R, 'Icon_MainIcon'),
      Copy(R, 1, 300));
    // W10: el .rc de un RcCompile
    Fixture(Dir, Proyecto, Xml, 'recursos');
    var Secreto := Fuera + '\secreto.txt';
    Escribe(Secreto, Crlf('SECRETO-LB-1212'#10));
    var Rc := Dir + '\recursos.rc';
    Escribe(Rc, Crlf(Format('DATOS RCDATA "%s"'#13#10, [Secreto])));
    Guarda(Proyecto, Xml, '<ItemGroup><RcCompile Include="recursos.rc"><Form>recursos.res</Form></RcCompile></ItemGroup>');
    R := Build(Proyecto);
    Check('W10 el .rc de un RcCompile que nombra un fichero de fuera: BUILD-052 con la negativa del lector', Rechazado(R) and
      Es(R, SR_BUILD_RC_FMT) and Es(R, SR_STYLES_RC_OUTSIDE_FMT), Copy(R, 1, 400));
    Check('W10 ...y el .res no nacio', not Existe(Dir + '\recursos.res'));
    Escribe(Dir + '\dentro.txt', Crlf('dentro'#10));
    Escribe(Rc, Crlf('DATOS RCDATA "dentro.txt"'#13#10));
    R := Build(Proyecto);
    Check('W10 el .rc que nombra uno de dentro compila', Compila(R), Detalle(R));
    // un RcItem es un FICHERO de recurso (RCDATA), no un guion: se juzga por su ruta y no se lee como texto (1.21.3; en 1.21.2
    // salia BUILD-052 con sus bytes)
    EscribeCrudo(Dir + '\dentro.gif', 'GIF89a' + string.Join('', CadaNumero(1, 199, function(N: Integer): string
begin
  Result := Chr(N);
end)));
    Guarda(Proyecto, Xml, '<ItemGroup><RcItem ' +
        'Include="dentro.gif"><ResourceType>RCDATA</ResourceType><ResourceId>dentro</ResourceId></RcItem></ItemGroup>');
    R := Build(Proyecto);
    Check('W10 un RcItem binario de DENTRO (un .gif RCDATA) compila: es un fichero, no un guion', Compila(R), Detalle(R));
    Guarda(Proyecto, Xml, Format('<ItemGroup><RcItem ' +
        'Include="%s"><ResourceType>RCDATA</ResourceType><ResourceId>fuera</ResourceId></RcItem></ItemGroup>',
      [Attr(Secreto)]));
    R := Build(Proyecto);
    Check('W10 un RcItem de FUERA: BUILD-050 por su ruta', LecturaFuera(R, 'RcItem'), Copy(R, 1, 300));
    // W12: un enlace duro en el arbol
    Fixture(Dir, Proyecto, Xml, 'enlace');
    Guarda(Proyecto, Xml, '');
    var Enlace := Dir + '\Ajena.pas';
    EnlaceDuro(Enlace, Ajena);
    R := Build(Proyecto);
    Check('W12 un enlace duro del arbol a un fichero de fuera: BUILD-053', Rechazado(R) and
      Es(R, SR_BUILD_ENLACE_DURO_FMT) and R.Contains('Ajena.pas'), Copy(R, 1, 300));
    Borra(Enlace);
    var Propio := Dir + '\Propia.pas';
    Escribe(Propio, Crlf('unit Propia;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10));
    EnlaceDuro(Dir + '\Propia2.pas', Propio);
    R := Build(Proyecto);
    if ListaSusNombres(Propio) then
      Check('W12 un enlace duro entre dos ficheros de DENTRO compila', Compila(R), Detalle(R))
    else
      Check('W12 donde Windows no lista los nombres (error 50) el enlace de dentro se niega cerrado (GUARD-042)',
        Rechazado(R) and Es(R, SR_BUILD_ENLACE_DURO_FMT), Copy(R, 1, 300));
    // W15: la propiedad de un Delphi viejo que nadie lee
    var Vieja := 'DCC_DependencyCheckOutputName';
    var BinIde := RaizDelIde(Srv_) + '\bin';
    var Targets := LosQue(Nombres(BinIde), function(const F: string): Boolean
begin
  Result := F.ToLower.EndsWith('.targets');
end);
    Check('W15 fixture: ningun .targets de este IDE la nombra (si uno la nombra, la puerta tiene que juzgarla)',
      (Length(Targets) > 3) and not Alguno(Targets, function(const F: string): Boolean
begin
  Result := TextoUtf8(BinIde + '\' + F).ToLower.Contains(Vieja.ToLower);
end), Junta(Targets));
    Fixture(Dir, Proyecto, Xml, 'vieja');
    var FueraExe := Fuera + '\Fixture.exe';
    Guarda(Proyecto, Xml, Format('<PropertyGroup><%s>%s</%s></PropertyGroup>', [Vieja, FueraExe, Vieja]));
    R := Build(Proyecto);
    Check('W15 con una ruta de fuera compila (ROJO sin el arreglo: BUILD-050)', Compila(R), Detalle(R));
    Check('W15 ...y nada se escribe alli', not Existe(FueraExe), Junta(Nombres(Fuera)));
    Guarda(Proyecto, Xml, Format('<PropertyGroup><%s>%s</%s><DCC_UnitSearchPath>$(%s)</DCC_UnitSearchPath></PropertyGroup>',
      [Vieja, Fuera, Vieja, Vieja]));
    R := Build(Proyecto);
    Check('W15 si el proyecto la usa en un search path, negada', Rechazado(R) and Es(R, SR_BUILD_LECTURA_FUERA_FMT),
      Copy(R, 1, 300));
    Guarda(Proyecto, Xml, Format('<PropertyGroup><DCC_OtraQueNadieLee>%s</DCC_OtraQueNadieLee></PropertyGroup>', [FueraExe]));
    R := Build(Proyecto);
    Check('W15 otra que no es de las candidatas, negada como siempre', LecturaFuera(R, 'DCC_OtraQueNadieLee'), Copy(R, 1, 300));
    // W16: una propiedad puesta mientras el build corre
    Fixture(Dir, Proyecto, Xml, 'en-target');
    Escribe(Fuera + '\UAjenaW16.pas', Crlf('''
      unit UAjenaW16;
      interface
      implementation
      end.

      '''));
    var Dpr := Proyecto.Substring(0, Length(Proyecto) - Length('.dproj')) + '.dpr';
    Fuente := TextoUtf8(Dpr);
    Check('W16 fixture: la uses del .dpr', Fuente.Contains('System.SysUtils;'), Copy(Fuente, 1, 200));
    EscribeCrudo(Dpr, #$EF#$BB#$BF + AUtf8(StringReplace(Fuente, 'System.SysUtils;', 'System.SysUtils, UAjenaW16;', [])));
    // desde la carpeta del proyecto cada trozo cae dentro de BASE; juntos, en FUERA
    var Trozos := Format('<LbA>..\</LbA><LbB>..\%s</LbB>', [ExtractFileName(Fuera)]);
    var EnTarget := '<Target Name="LbMio" BeforeTargets="_PasCoreCompile"><PropertyGroup>%s</PropertyGroup></Target>';
    var LeeUno := '<UnitSearchPath>%s;$(UnitSearchPath)</UnitSearchPath>';
    Guarda(Proyecto, Xml, '');
    R := Build(Proyecto);
    Check('W16 control: la unidad solo esta fuera, y sin nada dcc no la encuentra', FaltaLaAjena(R), Copy(R, 1, 300));
    Guarda(Proyecto, Xml, Format('<PropertyGroup>%s<DCC_UnitSearchPath>$(LbA)$(LbB);$(DCC_UnitSearchPath)</DCC_UnitSearchPath></PropertyGroup>', [Trozos]));
    R := Build(Proyecto);
    Check('W16 control: los dos trozos en la raiz, BUILD-050', LecturaFuera(R, 'DCC_UnitSearchPath'), Copy(R, 1, 300));
    Guarda(Proyecto, Xml, Format(EnTarget, [Trozos + Format(LeeUno, ['$(LbA)$(LbB)'])]));
    R := Build(Proyecto);
    Check('W16 los dos trozos dentro de un <Target>: BUILD-017 con la salida (ROJO con 1.37.0 y 1.38.0: compilaba la de ' +
        'fuera)', Peligro(R, 'a <PropertyGroup> inside a <Target>') and R.Contains('under <Project>'), Copy(R, 1, 400));
    Guarda(Proyecto, Xml, Format(EnTarget, [Format('<%s>%s</%s>', [Vieja, Fuera, Vieja]) +
      Format(LeeUno, [Format('$&#40;%s)', [Vieja])])]));
    R := Build(Proyecto);
    Check('W16 la de W15 leida con una entidad: BUILD-017 (ROJO con 1.38.0: compilaba la de fuera)',
      Peligro(R, 'a <PropertyGroup> inside a <Target>'), Copy(R, 1, 400));
    Guarda(Proyecto, Xml, Format('<PropertyGroup><%s>%s</%s><DCC_UnitSearchPath>$&#40;%s);$(DCC_UnitSearchPath)</DCC_UnitSearchPath></PropertyGroup>', [Vieja, Fuera, Vieja, Vieja]));
    R := Build(Proyecto);
    Check('W16 ...y en la raiz se juzga por lo que vale: BUILD-050', LecturaFuera(R, 'DCC_UnitSearchPath'), Copy(R, 1, 300));
    Guarda(Proyecto, Xml, Format('<Target Name="LbDa" Returns="%s"/><Target Name="LbMio" ' +
        'BeforeTargets="CoreBuild"><CallTarget Targets="LbDa"><Output TaskParameter="TargetOutputs" ' +
        'PropertyName="Icon_MainIcon"/></CallTarget></Target>', [Attr(Fuera + '\ajeno.ico')]));
    R := Build(Proyecto);
    Check('W16 el <Output> de un <CallTarget>, a una propiedad que no llega a ninguna orden: BUILD-017 (ROJO: pasaba la ' +
        'puerta)', Peligro(R, 'a <Output> inside a <Target>') and R.Contains('under <Project>'), Copy(R, 1, 400));
    Guarda(Proyecto, Xml, '<Target Name="LbDa"><Message Text="lb"/></Target><Target Name="LbMio" ' +
        'BeforeTargets="CoreBuild"><CallTarget Targets="LbDa"/></Target>');
    R := Build(Proyecto);
    Check('W16 control: un <CallTarget> sin <Output> sigue entrando (lo que falta es la unidad, no la puerta)',
      FaltaLaAjena(R), Copy(R, 1, 300));
    // W11: opciones libres (el servidor de confianza, aparte, al final)
    Fixture(Dir, Proyecto, Xml, 'opciones');
    Guarda(Proyecto, Xml, '<PropertyGroup><DCC_AdditionalSwitches>-$O+</DCC_AdditionalSwitches></PropertyGroup>');
    R := Build(Proyecto);
    Check('W11 DCC_AdditionalSwitches no vacio se niega sin AllowBuildScripts',
      Peligro(R, 'a non-empty <DCC_AdditionalSwitches>'), Copy(R, 1, 300));
    Cierra(Srv_);
    Srv_ := nil;
    var Confiado: TCliente := Arranca(['DELPHI_MCP_ROOTS=' + Base, 'DELPHI_MCP_ALLOW_BUILD_SCRIPTS=1'], 600);
    R := Build(Proyecto, Confiado);
    Check('W11 ...y con AllowBuildScripts compila', Compila(R), Detalle(R));
  finally
    if Srv_ <> nil then
      Cierra(Srv_);
  end;
end;

initialization
  Apunta('build_lista_blanca_1212', 'build en lista blanca 1212', TBuildListaBlanca1212);

end.
