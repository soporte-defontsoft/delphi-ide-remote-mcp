unit Bat.BuildImports;

{ Contrato E2E de imports: se analizan todos los atributos XML y archivos locales.
  Las fixtures contienen Exec con Command vacio: incluso el binario antiguo
  solo puede llegar a un error de validacion de MSBuild, sin ejecutar un comando.
  El rechazo debe venir del escaner y nombrar la tarea, no de otro error.

  De tests\python\test_build_imports.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TBuildImports = class(TPrueba)
  strict private
    Proyecto: string;
    XmlCond: string;
    XmlEsc: string;
    procedure ConImport(const Linea: string);
    procedure ConImportEsc(const Linea: string);
  public
    procedure Mide; override;
  end;

procedure TBuildImports.ConImport(const Linea: string);
begin
  EscribeCrudo(Proyecto, #$EF#$BB#$BF + AUtf8(XmlCond.Replace('</Project>', Linea + '</Project>')));
end;

procedure TBuildImports.ConImportEsc(const Linea: string);
begin
  EscribeCrudo(Proyecto, #$EF#$BB#$BF + AUtf8(XmlEsc.Replace('</Project>', Linea + '</Project>')));
end;

procedure TBuildImports.Mide;
var
  Dir: string;
  Forma: string;
  R: string;
  Salida: string;
  Xml: string;
begin
  // FUERA de la raiz del servidor (DELPHI_MCP_ROOTS = BASE), hermana de BASE
  var Fuera := OtraCarpeta('build-imports-fuera');
  Arranca(['DELPHI_MCP_ROOTS=' + Base], 600);
  try
    var Filas1: TArray<TArray<string>> := [
      ['simples', '<Import Project=''%s''/>', 'fixture.targets'],
      ['espacios', '<Import Project = "%s"/>', 'fixture.targets'],
      ['entidad', '<Import Project="%s"/>', 'R&D.targets'],
      ['tabuladores', '<Import Project'#9'='#9'"%s"/>', 'fixture.targets'],
      ['deploy', '<Import Project="%s"/>', 'fixture.deployproj'],
      ['usertools', '<Import Project="%s"/>', 'fixture-usertools.proj.targets']];
    for var Fila in Filas1 do
    begin
      var Nombre := Fila[0];
      Forma := Fila[1];
      var Importado := Fila[2];
      Dir := Base + '\' + Nombre;
      Salida := Llama('delphi_create', ['kind', 'project-console', 'name', 'Fixture', 'dir', Dir]);
      Check(Nombre + ': fixture creada', Abre(Salida, SK_CREATE_CREADO_PROYECTO_FMT), Copy(Salida, 1, 200));
      Proyecto := Dir + '\Fixture.dproj';
      Xml := TextoUtf8(Proyecto);
      Xml := Xml.Replace('</Project>', Format(Forma, [EscapaXml(Importado).Replace('"', '&quot;')]) + '</Project>');
      EscribeCrudo(Proyecto, #$EF#$BB#$BF + AUtf8(Xml));
      var Destino := Dir + '\' + Importado;
      Escribe(Destino, Crlf('<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><Target ' +
          'Name="Fixture" BeforeTargets="Build"><Message Text="fixture"/></Target></Project>'));
      R := Llama('delphi_build', ['project', Proyecto, 'platform', 'Win64'], 600);
      Check(Nombre + ': control inocuo compila', TJson.De(R)['success'].Si,
        IfThen(TJson.De(R)['firstError'].Algo, TJson.De(R)['firstError'].Txt, Copy(R, 1, 400)));
      Escribe(Destino, Crlf('<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><Target ' +
          'Name="Fixture" BeforeTargets="Build"><Exec Command=""/></Target></Project>'));
      R := Llama('delphi_build', ['project', Proyecto, 'platform', 'Win64'], 600);
      Check(Nombre + ': escaner rechaza la tarea del import', Rechazado(R) and Es(R, SR_BUILD_HAZARD_FMT) and
        R.Contains('a <exec> task'), Copy(R, 1, 400));
    end;
    // BUILD-017 (17-oct y 19-oct-2026): el Import que el IDE escribe para el manifiesto de despliegue lleva
    // Condition="Exists(<el mismo>)"; sin el fichero msbuild no lo importa, y se negaba TODO proyecto recien creado en el IDE
    // hasta su primer despliegue (y el worktree de un repo que ignora el .deployproj). Rojo contra la 1.21.0. Solo ESA forma,
    // literal.
    var IDEDEP := '<Import Project="$(MSBuildProjectName).deployproj" ' +
        'Condition="Exists(''$(MSBuildProjectName).deployproj'')"/>';
    Dir := Base + '\cond';
    Salida := Llama('delphi_create', ['kind', 'project-console', 'name', 'Fixture', 'dir', Dir]);
    Check('cond: fixture creada', Abre(Salida, SK_CREATE_CREADO_PROYECTO_FMT), Copy(Salida, 1, 200));
    Proyecto := Dir + '\Fixture.dproj';
    XmlCond := TextoUtf8(Proyecto);
    ConImport(IDEDEP);
    R := Llama('delphi_build', ['project', Proyecto, 'platform', 'Win64'], 600);
    Check('cond: el Import del IDE con Exists de si mismo y SIN el .deployproj compila (era BUILD-017)',
      TJson.De(R)['success'].Si, IfThen(TJson.De(R)['firstError'].Algo, TJson.De(R)['firstError'].Txt, Copy(R, 1, 400)));
    // con el fichero, se lee y se escanea como cualquier otro: un Exec dentro se niega
    var Dep := Dir + '\Fixture.deployproj';
    Escribe(Dep, Crlf('<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><Target Name="Fixture" ' +
        'BeforeTargets="Build"><Exec Command=""/></Target></Project>'));
    R := Llama('delphi_build', ['project', Proyecto, 'platform', 'Win64'], 600);
    Check('cond: ...y CON el .deployproj se escanea: un <Exec> dentro se niega', Rechazado(R) and
      Es(R, SR_BUILD_HAZARD_FMT) and R.Contains('a <exec> task'), Copy(R, 1, 400));
    Borra(Dep);
    // otra condicion (Exists de OTRO fichero) no se evalua aqui: sigue negado
    ConImport('<Import Project="cond.targets" Condition="Exists(''otro.targets'')"/>');
    R := Llama('delphi_build', ['project', Proyecto, 'platform', 'Win64'], 600);
    Check('cond: un Import que falta con la condicion de OTRO fichero sigue negado (BUILD-017)', Rechazado(R) and
      Es(R, SR_BUILD_HAZARD_FMT) and R.Contains('not there to be checked (cond.targets)'), Copy(R, 1, 400));
    // V1 (1.23): un LocalCommand/RemoteCommand de un DeployFile es una linea de ordenes LIBRE que el Deploy entrega a un
    // ejecutor (local, o el destino por PAServer). HazardScan los niega si no estan vacios; los que genera el servidor van
    // vacios (plantilla). ROJO contra el build sin el arreglo.
    ConImport(IDEDEP);
    var DEPH := '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><ItemGroup><DeployFile ' +
        'Include="Fixture.exe">';
    var DEPT := '</DeployFile></ItemGroup></Project>';
    for var Tag in ['LocalCommand', 'RemoteCommand'] do
    begin
      Escribe(Dep, Crlf(DEPH + Format('<%s>cmd /c echo marca</%s>', [Tag, Tag]) + DEPT));
      R := Llama('delphi_build', ['project', Proyecto, 'platform', 'Win64'], 600);
      Check(Format('cond: un <%s> no vacio de un DeployFile se niega (V1)', [Tag]), Rechazado(R) and
        Es(R, SR_BUILD_HAZARD_FMT) and R.Contains(Tag), Copy(R, 1, 400));
    end;
    // guarda: los comandos VACIOS (lo que genera el servidor) NO se niegan
    Escribe(Dep, Crlf(DEPH + '<LocalCommand/><RemoteCommand/>' + DEPT));
    R := Llama('delphi_build', ['project', Proyecto, 'platform', 'Win64'], 600);
    Check('cond: un DeployFile con LocalCommand/RemoteCommand VACIOS compila (V1 guarda)', TJson.De(R)['success'].Si,
      IfThen(TJson.De(R)['firstError'].Algo, TJson.De(R)['firstError'].Txt, Copy(R, 1, 400)));
    Borra(Dep);
    // A25 (1.23): el deny de un <Import> UNC pasa por los jueces EsUnc / EsPrefijoDeDispositivo, SIN estrecharse: un UNC (dos
    // barras) o un prefijo de dispositivo/NT se niegan igual que antes; una letra no cae por aqui. Rojo contra un mutante que
    // solo mirase EsUnc (dejaria pasar el prefijo). barra invertida sin teclearla (evita escapes en el anclaje)
    var Bs: string := #92;
    for Forma in [DupeString(Bs, 2) + 'host' + Bs + 'x.targets', '//host/x.targets', DupeString(Bs, 2) + '?' + Bs + 'UNC' +
      Bs + 'host' + Bs + 'x.targets', DupeString(Bs, 2) + '.' + Bs + 'x.targets'] do
    begin
      ConImport(Format('<Import Project="%s"/>', [Forma]));
      R := Llama('delphi_build', ['project', Proyecto, 'platform', 'Win64'], 600);
      Check(Format('cond: un <Import> %s se niega como UNC (A25, no se debilita)', [Repr(Forma)]), Rechazado(R) and
        Es(R, SR_BUILD_HAZARD_FMT) and R.Contains('an <Import> from a UNC path'), Copy(R, 1, 400));
    end;
    // una letra FUERA de las raices NO cae por el deny UNC (se niega por 'fuera'). Un fichero que EXISTE fuera (FUERA, hermana
    // de BASE), y su negativa afirmada: C:\fuera\x.targets no existia (otra negativa, la de que no esta) y solo se miraba que
    // no saliera la del UNC, que tambien pasaba con un error (revisor de baterias de la 1.27)
    var Letra := Fuera + '\a25.targets';
    Escribe(Letra, Crlf('<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"/>'));
    ConImport(Format('<Import Project="%s"/>', [EscapaXml(Letra).Replace('"', '&quot;')]));
    R := Llama('delphi_build', ['project', Proyecto, 'platform', 'Win64'], 600);
    Check('cond: un <Import> con letra no cae por el deny UNC (A25): se niega por ser de fuera', Rechazado(R) and
      Es(R, SR_BUILD_HAZARD_FMT) and R.Contains(TrozoDeFormato(SF_CFG_HAZARD_IMPORT_FUERA_FMT, 0)) and
      not R.Contains(TrozoDeFormato(SF_CFG_HAZARD_IMPORT_UNC_FMT, 0)), Copy(R, 1, 400));
    // Un Import de un fichero FUERA de las raices, INOCUO a proposito: la puerta de leer no lo deja leer (bloque de las
    // puertas de la 1.18.0) y el build lo cargaria de alli. Hasta 22c83e1 el escaner lo leia, lo veia limpio y msbuild lo
    // cargaba de fuera: este check, contra ese binario, compila.
    Dir := Base + '\fuera';
    Salida := Llama('delphi_create', ['kind', 'project-console', 'name', 'Fixture', 'dir', Dir]);
    Check('fuera: fixture creada', Abre(Salida, SK_CREATE_CREADO_PROYECTO_FMT), Copy(Salida, 1, 200));
    Proyecto := Dir + '\Fixture.dproj';
    var Externo := Fuera + '\externo.targets';
    Escribe(Externo, Crlf('<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><Target Name="Fixture" ' +
        'BeforeTargets="Build"><Message Text="fixture"/></Target></Project>'));
    Xml := TextoUtf8(Proyecto);
    Xml := Xml.Replace('</Project>', Format('<Import Project="%s"/></Project>', [EscapaXml(Externo).Replace('"', '&quot;')]));
    EscribeCrudo(Proyecto, #$EF#$BB#$BF + AUtf8(Xml));
    R := Llama('delphi_build', ['project', Proyecto, 'platform', 'Win64'], 600);
    Check('fuera: un Import de fuera de las raices se rechaza aunque sea inocuo (no se lee)', Rechazado(R) and
      Es(R, SR_BUILD_HAZARD_FMT) and R.Contains('outside the workspace'), Copy(R, 1, 400));
    // el control: el mismo Import, con el fichero DENTRO de la raiz, compila
    var Dentro := Dir + '\externo.targets';
    Escribe(Dentro, Crlf('<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><Target Name="Fixture" ' +
        'BeforeTargets="Build"><Message Text="fixture"/></Target></Project>'));
    EscribeCrudo(Proyecto, #$EF#$BB#$BF + AUtf8(Xml.Replace(EscapaXml(Externo).Replace('"', '&quot;'), EscapaXml(Dentro).Replace('"', '&quot;'))));
    R := Llama('delphi_build', ['project', Proyecto, 'platform', 'Win64'], 600);
    Check('fuera: ...y el mismo Import con el fichero dentro de la raiz compila', TJson.De(R)['success'].Si,
      IfThen(TJson.De(R)['firstError'].Algo, TJson.De(R)['firstError'].Txt, Copy(R, 1, 400)));
    // A39 (1.23): un <Import> ANIDADO que usa $(MSBuildProjectDirectory) / $(ProjectDir) / $(MSBuildProjectName). msbuild los
    // fija al PROYECTO que compila (constantes en toda la cadena, medido con el oraculo de msbuild); el escaner los expandia
    // con el fichero que IMPORTA, asi que resolvia y escaneaba OTRO fichero que el que msbuild importa. Exploit: un benigno
    // donde miraba el escaner (carpeta del .targets anidado) y el hazard donde lo importa msbuild (carpeta del proyecto). ROJO
    // contra produccion (sin A39).
    Dir := Base + '\a39';
    Salida := Llama('delphi_create', ['kind', 'project-console', 'name', 'Fixture', 'dir', Dir]);
    Check('a39: fixture creada', Abre(Salida, SK_CREATE_CREADO_PROYECTO_FMT), Copy(Salida, 1, 200));
    Proyecto := Dir + '\Fixture.dproj';
    var Sub := Dir + '\sub';
    CreaCarpeta(Sub);
    var NS := '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">';
    // el .targets anidado importa via $(MSBuildProjectDirectory): msbuild -> la carpeta del PROYECTO (carpeta\evil.targets);
    // el escaner con el bug -> la del fichero que importa (carpeta\sub\evil.targets)
    Escribe(Sub + '\mid.targets', Crlf(NS + '<Import Project="$(MSBuildProjectDirectory)\evil.targets"/></Project>'));
    // donde lo importa msbuild: el HAZARD (un <Exec>)
    Escribe(Dir + '\evil.targets', Crlf(NS + '<Target Name="X" BeforeTargets="Build"><Exec Command=""/></Target></Project>'));
    // donde miraba el escaner con el bug: INOCUO (sin tarea que ejecute)
    Escribe(Sub + '\evil.targets', Crlf(NS + '<Target Name="Y" BeforeTargets="Build"><Message Text="ok"/></Target></Project>'));
    Xml := TextoUtf8(Proyecto);
    EscribeCrudo(Proyecto, #$EF#$BB#$BF + AUtf8(Xml.Replace('</Project>', '<Import Project="sub\mid.targets"/></Project>')));
    R := Llama('delphi_build', ['project', Proyecto, 'platform', 'Win64'], 600);
    Check('a39: el <Exec> del fichero que msbuild importa via $(MSBuildProjectDirectory) se escanea y se niega (rojo ' +
        'sin el fix)', Rechazado(R) and Es(R, SR_BUILD_HAZARD_FMT) and R.Contains('a <exec> task'), Copy(R, 1, 400));
    // E1/E2 (revisor de la jaula del cierre de la 1.26): msbuild DESESCAPA la ruta de un <Import> (medido el 3-nov-2026 con
    // msbuild: sub\%2E%2E\c.targets importa c.targets, tambien bajo su Exists) y la puerta juzgaba lo escrito. E1: con el
    // Exists de si mismo, el fichero "no estaba" para la puerta y se saltaba sin leerlo, como el del manifiesto del IDE. E2:
    // una ruta "del IDE" con %2E%2E no llevaba '..' y se fiaba sin leerla. ROJAS en vivo contra produccion p127y (E1 compilo
    // importando el fichero sin escanear; E2 importo uno de C:\Windows)
    Dir := Base + '\escape';
    Salida := Llama('delphi_create', ['kind', 'project-console', 'name', 'Fixture', 'dir', Dir]);
    Check('escape: fixture creada', Abre(Salida, SK_CREATE_CREADO_PROYECTO_FMT), Copy(Salida, 1, 200));
    Proyecto := Dir + '\Fixture.dproj';
    CreaCarpeta(Dir + '\sub');
    Escribe(Dir + '\evil.targets', Crlf(NS + '<Target Name="X" BeforeTargets="Build"><Exec Command=""/></Target></Project>'));
    XmlEsc := TextoUtf8(Proyecto);
    ConImportEsc('<Import Project="sub\%2E%2E\evil.targets" Condition="Exists(''sub\%2E%2E\evil.targets'')"/>');
    R := Llama('delphi_build', ['project', Proyecto, 'platform', 'Win64'], 600);
    Check('E1 un <Import> con %2E%2E y el Exists de si mismo se resuelve como msbuild: se lee y su <Exec> se niega',
      Rechazado(R) and Es(R, SR_BUILD_HAZARD_FMT) and R.Contains('a <exec> task'), Copy(R, 1, 400));
    // E2: hacia FUERA (hermana de BASE, en la unidad del IDE) por una ruta que empieza como las del IDE; los '..' de mas se
    // quedan en la raiz de la unidad
    Escribe(Fuera + '\escapado.targets', Crlf(NS +
      '<Target Name="X" BeforeTargets="Build"><Exec Command=""/></Target></Project>'));
    var HaciaFuera := ((Fuera + '\escapado.targets').Substring(Length(ExtractFileDrive(Fuera +
      '\escapado.targets')))).TrimLeft(['?']);
    ConImportEsc(Format('<Import Project="$(BDS)\Bin\CodeGear.x%s\%s"/>', [DupeString('\%2E%2E', 16), EscapaXml(HaciaFuera)]));
    R := Llama('delphi_build', ['project', Proyecto, 'platform', 'Win64'], 600);
    Check('E2 un <Import> que empieza como los del IDE y lleva %2E%2E no se fia sin leerlo: se niega', Rechazado(R) and
      Es(R, SR_BUILD_HAZARD_FMT), Copy(R, 1, 400));
  finally
    Cierra(Srv);
  end;
end;

initialization
  Apunta('build_imports', 'contrato de imports de build', TBuildImports);

end.
