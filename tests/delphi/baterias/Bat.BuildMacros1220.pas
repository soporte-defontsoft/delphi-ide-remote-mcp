unit Bat.BuildMacros1220;

{ La puerta del build expande cada $(Nombre) de un valor que el build LEE con lo que la propiedad
  vale EN ESE PUNTO del documento, como msbuild (Lsp.Dproj.ValoresQueLeeElBuild, el mismo recorrido
  que evalua las Condition de los grupos). Medido el 22-oct-2026, tres agujeros con una causa: la
  puerta expandia con otro valor que el que dcc lee. (1) Con <A>..</A>, luego <DCC_UnitSearchPath>
  $(A)\..\<carpeta de fuera>, y luego <A>x</A> la puerta juzgaba x\..\fuera (el ultimo valor) y dcc
  leia ..\..\fuera. (2) A=.. UNA vez bajo Condition="Exists('marker.txt')": la puerta no sabe evaluar
  Exists, expandia vacio, y msbuild aplicaba el grupo. (3) LANGDIR=.. redefinido por el proyecto: la
  puerta expandia con la tabla de rsvars (EN) y msbuild con lo del proyecto. Y (4) el search path
  usando $(A) ANTES de la unica definicion de A: la puerta expandia con el valor definido despues y
  msbuild lee vacio ahi (\..\fuera, la raiz de la unidad). Ahora una propiedad vale lo ultimo
  puesto ANTES de donde se lee en un grupo de este build (vacio hasta entonces, y lo del proyecto
  sobre lo del entorno), un Include lo del final, lo que el documento no sabe (la tabla del IDE y de
  msbuild, el entorno, lo que nadie define) lo expande la puerta con su tabla, y lo que NO se sabe
  (una propiedad puesta bajo una Condition que no se sabe evaluar, una global del build) se niega
  con BUILD-056 nombrando el macro. Y dentro de un valor que el build lee un $(...) solo vale si lo de
  dentro es un nombre de propiedad simple (letras, cifras y _); cualquier otra cosa (una funcion, un
  item, un nombre con un punto o parentesis - una funcion) hace el valor NO verificable y se niega con BUILD-051, antes
  de expandir, exista o no la ruta (censo: 0 de 3.651 .dproj con algo asi):

    X0 control: A=.. una sola vez y el search path $(A)\..\fuera: BUILD-050 (sigue)
    X1 A=.. , el search path, y A=x despues: BUILD-050, A vale .. donde el search path la lee (ROJA
       contra la 1.21.4, que compilaba, y contra la lista blanca de la 1.22.0 en curso: BUILD-056)
    X2 una propiedad definida UNA vez que apunta a lib\ de dentro: compila (el caso de
       $(MainSource) en los Include: cada compilacion de esta bateria lo pasa tambien)
    X3 la autorreferencia lib;$(DCC_UnitSearchPath) con lib\ de dentro: compila
    X4 un macro de la tabla del IDE, $(BDS)\lib: compila
    X5 un nombre que nadie define, $(Nadie)\lib: vale vacio y \lib es una ruta con raiz, de
       fuera: BUILD-050 (sigue; medido tambien en el censo: lo que nadie define no es una ruta)
    X6 una definida DOS veces y las dos hacia lib\ de dentro: compila (vale lib\ donde se lee;
       ROJA contra la lista blanca, que negaba por la forma)
    X7 un nombre del entorno que el servidor recibio de su PADRE (esta bateria; Windows no se lo da a su
       cuenta) y el proyecto no define: no llega al build (D5 de la 1.35), y la unidad de lib\ no se
       encuentra (F2613; ROJA contra 41e0f2fd: compilaba con ella)
    X8 el mismo nombre del entorno, definido DOS veces por el proyecto hacia lib\: compila (lo que
       el proyecto pone manda sobre el entorno, y vale lib\ donde se lee; ROJA igual)
    X9 A=.. una vez bajo Exists('marker.txt') con el marker plantado: BUILD-056 nombrando $(A)
       (ROJA: compilaba con la unidad de fuera)
    X10 FrameworkVersion=.. (un nombre de la tabla de rsvars) redefinido por el proyecto: BUILD-050 (ROJA:
       ...; era LANGDIR, que desde la ronda 6 de la 1.35 es reservada del IDE: BUILD-019 antes de mirar nada)
       compilaba con la unidad de fuera)
    X11 el search path usa $(A) ANTES de la unica definicion de A: vale vacio ahi y \..\..\fuera
       es de fuera: BUILD-050 (ROJA: pasaba la puerta)
    X12 definida una vez por configuracion (Debug hacia .., Release hacia lib\): en Release compila
       (ROJA contra la lista blanca: la contaba dos veces)
    X13 un $(...) cuyo contenido no es un nombre simple ($(No.Simple), una funcion por el punto) en un valor que lee:
       BUILD-051 no verificable, antes de expandir (ROJA contra el anterior, que lo expandia a vacio y
       compilaba con lib\). Desde la ronda 5 de la 1.35 lo para ANTES la puerta de las ordenes (el search path
       llega entre comillas a la linea de dcc y un $(...) que no es un nombre simple no se juzga: BUILD-094);
       X13 y X15 dan por buena cualquiera de las dos

  Fixture como test_build_evaluador_1220: un proyecto de consola cuyo .dpr usa Ajena, una unidad
  que solo esta en FUERA (o en lib\); los grupos van ANTES del primer <Import>.

  De tests\python\test_build_macros_1220.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  NOMBRE_ENTORNO = 'PUNTO_MACROS_1220_LIB';
  AJENA = 'unit Ajena;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10;

type
  TBuildMacros1220 = class(TPrueba)
  strict private
    Proyecto: string;
    Xml: string;
    function Build(const Proyecto: string): string;
    function Compila(const R: string): Boolean;
    function Detalle(const R: string): string;
    function LecturaFuera(const R: string): Boolean;
    function MacroNegado(const R: string; const Macro: string): Boolean;
    function Grupo(const Ruta: string; const Condicion: string = '''$(Base)''!='''''): string;
    function Prop(const Nombre: string; const Valor: string): string;
    procedure Con_(const Payload: string);
  public
    procedure Mide; override;
  end;

function TBuildMacros1220.Build(const Proyecto: string): string;
begin
  Result := Llama('delphi_build', ['project', Proyecto, 'platform', 'Win64', 'config', 'Release'], 600);
end;

function TBuildMacros1220.Compila(const R: string): Boolean;
begin
  Result := TJson.De(R)['success'].Si;
end;

function TBuildMacros1220.Detalle(const R: string): string;
begin
  Result := IfThen(TJson.De(R)['firstError'].Algo, TJson.De(R)['firstError'].Txt, Copy(R, 1, 400));
end;

function TBuildMacros1220.LecturaFuera(const R: string): Boolean;
begin
  Result := Rechazado(R) and Es(R, SR_BUILD_LECTURA_FUERA_FMT) and R.Contains('<DCC_UnitSearchPath>');
end;

{ BUILD-056 sobre <DCC_UnitSearchPath>, nombrando el macro. }
function TBuildMacros1220.MacroNegado(const R: string; const Macro: string): Boolean;
begin
  Result := Rechazado(R) and Es(R, SR_BUILD_LECTURA_MACRO_FMT) and R.Contains('<DCC_UnitSearchPath>') and
    R.Contains(Format('$(%s)', [Macro]));
end;

function TBuildMacros1220.Grupo(const Ruta: string; const Condicion: string = '''$(Base)''!='''''): string;
begin
  Result := Format('<PropertyGroup Condition="%s"><DCC_UnitSearchPath>%s</DCC_UnitSearchPath></PropertyGroup>',
    [Condicion, EscapaXml(Ruta)]);
end;

function TBuildMacros1220.Prop(const Nombre: string; const Valor: string): string;
begin
  Result := Format('<PropertyGroup><%s>%s</%s></PropertyGroup>', [Nombre, EscapaXml(Valor), Nombre]);
end;

procedure TBuildMacros1220.Con_(const Payload: string);
begin
  EscribeCrudo(Proyecto, #$EF#$BB#$BF + AUtf8(StringReplace(Xml, '<Import Project=', Payload + '<Import Project=', [])));
end;

procedure TBuildMacros1220.Mide;
var
  Fuente: string;
begin
  // fuera de la raiz del servidor, hermana de BASE
  var Fuera := OtraCarpeta('build-macros-fuera');
  var Carpeta_ := Base + '\fixture';
  var LIB := Carpeta_ + '\lib';
  // el nombre del entorno que X7 y X8 usan: lo pone el servidor de esta bateria, no la maquina
  // FrameworkSDKDir: X19 (rsvars.bat la deja vacia; el servidor, aqui, no)
  Arranca(['DELPHI_MCP_ROOTS=' + Base, NOMBRE_ENTORNO + '=' + LIB, 'FrameworkSDKDir=' + Base], 600);
  try
    var R := Llama('delphi_create', ['kind', 'project-console', 'name', 'Fixture', 'dir', Carpeta_]);
    Check('fixture creada (delphi_create)', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
    Proyecto := Carpeta_ + '\Fixture.dproj';
    Escribe(Fuera + '\Ajena.pas', Crlf(AJENA));
    CreaCarpeta(LIB);
    Escribe(LIB + '\Ajena.pas', Crlf(AJENA));
    var Dpr := Carpeta_ + '\Fixture.dpr';
    Fuente := TextoUtf8(Dpr);
    Exige(Fuente.Contains('uses'), Copy(Fuente, 1, 200));
    EscribeCrudo(Dpr, #$EF#$BB#$BF + AUtf8(StringReplace(Fuente, 'uses', 'uses'#13#10'  Ajena,', [])));
    Xml := TextoUtf8(Proyecto);
    Exige(Xml.Contains('<Import Project='), '''<Import Project='' in xml');
    // desde la carpeta del proyecto (BASE\fixture): ..\..\<nombre de FUERA> es FUERA, y con A=x, x\..\<nombre de FUERA> es una
    // carpeta de DENTRO que no existe
    var AlFuera := '$(A)\..\' + ExtractFileName(Fuera);
    Con_(Prop('A', '..') + Grupo(AlFuera));
    R := Build(Proyecto);
    Check('X0 control: A=.. una vez y el search path hacia fuera: BUILD-050 (sigue)', LecturaFuera(R), Copy(R, 1, 300));
    Con_(Prop('A', '..') + Grupo(AlFuera) + Prop('A', 'x'));
    R := Build(Proyecto);
    Check('X1 A=.. , el search path y A=x despues: BUILD-050, A vale .. donde el search path la lee', LecturaFuera(R),
      Copy(R, 1, 300));
    Con_(Prop('MiLib', LIB) + Grupo('$(MiLib)'));
    R := Build(Proyecto);
    Check('X2 una propiedad definida UNA vez hacia lib\ de dentro: compila', Compila(R), Detalle(R));
    Con_(Grupo(LIB + ';$(DCC_UnitSearchPath)'));
    R := Build(Proyecto);
    Check('X3 la autorreferencia lib;$(DCC_UnitSearchPath): compila', Compila(R), Detalle(R));
    Con_(Grupo(LIB + ';$(BDS)\lib'));
    R := Build(Proyecto);
    Check('X4 un macro de la tabla del IDE, $(BDS)\lib: compila', Compila(R), Detalle(R));
    Con_(Grupo('$(NadieLaDefine1220)\lib'));
    R := Build(Proyecto);
    Check('X5 un nombre que nadie define vale vacio: \lib es de fuera, BUILD-050 (sigue)', LecturaFuera(R), Copy(R, 1, 300));
    Con_(Prop('Dos', LIB) + Prop('Dos', LIB) + Grupo('$(Dos)'));
    R := Build(Proyecto);
    Check('X6 definida DOS veces, las dos hacia lib\ de dentro: compila (vale lib\ donde se lee)', Compila(R), Detalle(R));
    Con_(Grupo(Format('$(%s)', [NOMBRE_ENTORNO])));
    R := Build(Proyecto);
    Check('X7 un nombre del entorno que el servidor recibio de su padre y el proyecto no define: no llega al build, ' +
        'F2613 (D5 de la 1.35; ROJA contra 41e0f2fd: compilaba)', not Compila(R) and Detalle(R).Contains('F2613'), Detalle(R));
    Con_(Prop(NOMBRE_ENTORNO, LIB) + Prop(NOMBRE_ENTORNO, LIB) + Grupo(Format('$(%s)', [NOMBRE_ENTORNO])));
    R := Build(Proyecto);
    Check('X8 el mismo nombre del entorno definido DOS veces por el proyecto hacia lib\: compila', Compila(R), Detalle(R));
    // desde la carpeta del proyecto: in\$(X)\..\..\<FUERA> es BASE\<FUERA> (dentro, no existe) con X vacio o con el EN de la
    // tabla, y FUERA con X=..
    var AlFueraPor := 'in\$(%s)\..\..\' + ExtractFileName(Fuera);
    var Marker := Carpeta_ + '\marker.txt';
    EscribeDos(Marker, 'x');
    Con_('<PropertyGroup Condition="Exists(''marker.txt'')"><A>..</A></PropertyGroup>' + Grupo(Format(AlFueraPor, ['A'])));
    R := Build(Proyecto);
    Check('X9 A=.. una vez bajo una Condition que la puerta no sabe evaluar (Exists): BUILD-056 nombrando $(A)',
      MacroNegado(R, 'A'), Copy(R, 1, 300));
    Borra(Marker);
    Con_(Prop('FrameworkVersion', '..') + Grupo(Format(AlFueraPor, ['FrameworkVersion'])));
    R := Build(Proyecto);
    Check('X10 un nombre de la tabla (FrameworkVersion, de rsvars) que el proyecto redefine: lo del proyecto, BUILD-050',
      LecturaFuera(R), Copy(R, 1, 300));
    Con_(Grupo('$(A)\..\..\' + ExtractFileName(Fuera)) + Prop('A', 'x\y'));
    R := Build(Proyecto);
    Check('X11 el search path usa $(A) ANTES de su unica definicion: vale vacio ahi, \..\..\fuera es de fuera, BUILD-050',
      LecturaFuera(R), Copy(R, 1, 300));
    Con_(Format('<PropertyGroup><A Condition="''$(Config)''==''Debug''">..</A><A ' +
        'Condition="''$(Config)''==''Release''">%s</A></PropertyGroup>', [EscapaXml(LIB)]) + Grupo('$(A)'));
    R := Build(Proyecto);
    Check('X12 definida una vez por configuracion (Debug hacia .., Release hacia lib\): en Release compila', Compila(R),
      Detalle(R));
    Con_(Format('<PropertyGroup><DCC_UnitSearchPath>$(No.Simple)%s</DCC_UnitSearchPath></PropertyGroup>', [EscapaXml(LIB)]));
    R := Build(Proyecto);
    Check('X13 un $(...) que no es un nombre simple ($(No.Simple)) en DCC_UnitSearchPath: BUILD-051 no verificable ' +
        '(ROJA contra el anterior, que lo expandia a vacio y compilaba con lib\)', Rechazado(R) and
      R.Contains('<DCC_UnitSearchPath>') and (Es(R, SR_BUILD_LECTURA_NO_VERIFICABLE_FMT) or
      (Es(R, SR_BUILD_VALOR_EN_UNA_ORDEN_FMT) and R.Contains(SF_BUILD_ORDEN_NO_JUZGABLE))), Copy(R, 1, 300));
    // un nombre con blancos dentro de $( ): msbuild NO lo recorta, es otra propiedad que nadie define y vale vacio (medido el
    // 3-nov-2026 con msbuild: '$( Config )'=='' aplica el grupo con Config=Release, y [$( Config )] da []). La puerta lo
    // recortaba y leia Config (C18 del cierre de la 1.26)
    Con_(Format('<PropertyGroup Condition="''$( Config ' +
        ')''==''''"><DCC_UnitSearchPath>..\..\%s</DCC_UnitSearchPath></PropertyGroup>', [ExtractFileName(Fuera)]));
    R := Build(Proyecto);
    Check('X14 un grupo con Condition sobre $( Config ), que msbuild aplica: la puerta juzga su search path de fuera, ' +
        'BUILD-050 (ROJA: lo daba por no aplicado y compilaba con la unidad de fuera)', LecturaFuera(R), Copy(R, 1, 300));
    // desde la carpeta del proyecto: in\Release\..\..\..\<FUERA> es BASE\<FUERA> (dentro, no existe), y in\\..\..\..\<FUERA>
    // (lo que lee msbuild, con A vacia) es FUERA
    Con_(Prop('A', '$( Config )') + Grupo('in\$(A)\..\..\..\' + ExtractFileName(Fuera)));
    R := Build(Proyecto);
    // GUARDA, no roja: ya se negaba (BUILD-051 sobre <A>, cuyo valor escrito no es un nombre simple); se queda por si el valor
    // de A dejara de juzgarse escrito ...por lo que juzga: la de A no verificable (BUILD-051, hoy) o, si A se leyera vacia
    // como msbuild, la de leer de fuera (BUILD-050). Cualquier negativa la daba por buena (revisor de baterias de la 1.27)
    Check('X15 A=$( Config ) en el search path: msbuild la lee vacia y llega a FUERA; la puerta no la da por Release: ' +
        'se niega', (Rechazado(R) and R.Contains('<A>') and
      (Es(R, SR_BUILD_LECTURA_NO_VERIFICABLE_FMT) or
      (Es(R, SR_BUILD_VALOR_EN_UNA_ORDEN_FMT) and R.Contains(SF_BUILD_ORDEN_NO_JUZGABLE)))) or LecturaFuera(R),
      Copy(R, 1, 300));
    // X16 una carpeta con $( en su nombre, de punta a punta: msbuild la lee tal cual (medido el 3-nov-2026 con msbuild:
    // DIR=[...\Mide$(Config)x]) y la salida se buscaba en MideReleasex (C17 del cierre de la 1.26; su roja, la de
    // LoInsertadoNoSeVuelveAExpandir en DUnitX: este check no la midio contra el build anterior) X17 GUARDA (sospecha del
    // cierre de la 1.26, medida: ya pasaba): una variable del entorno del build en una Condition; msbuild la ve (el entorno
    // son propiedades) y aplica el grupo, y la puerta la toma por de fuera (VariableQueVeElBuild en el evaluador) y juzga su
    // search path, de FUERA
    Con_(Format('<PropertyGroup ' +
        'Condition="''$(%s)''==''%s''"><DCC_UnitSearchPath>..\..\%s</DCC_UnitSearchPath></PropertyGroup>',
      [NOMBRE_ENTORNO, EscapaXml(LIB), ExtractFileName(Fuera)]));
    R := Build(Proyecto);
    Check('X17 un grupo con Condition sobre una variable del entorno del build, que msbuild aplica: la puerta juzga su ' +
        'search path de fuera, BUILD-050', LecturaFuera(R), Copy(R, 1, 300));
    // X18 GUARDA: $(BDSLIB) (y BDSBIN, BDSUSERDIR, los catalogos, BDSPLATFORMSDKSDIR) en el cuerpo del .dproj. La puerta la
    // llenaba con la tabla del IDE mientras msbuild la leia vacia y dcc recibia \<lo de detras>, colgado de la unidad del
    // proyecto: compilaba con la unidad de FUERA (revisor de la jaula del cierre de la 1.26). Desde A2 de la 1.27 msbuild
    // recibe esa tabla, como en el IDE (medido en el IDE el 3-nov-2026), y la puerta y dcc leen la MISMA carpeta, <lib del
    // IDE>\<FUERA sin unidad>, que no existe: la unidad de FUERA no se compila. Que dcc recibe lo que la puerta juzgo lo mide
    // T2 de test_tabla_del_build_127
    Con_(Grupo('$(BDSLIB)' + Copy(Fuera, 3, MaxInt)));
    R := Build(Proyecto);
    // y no compila POR ESO: dcc no encuentra Ajena (F2613), no una negativa de la puerta ni otro error (revisor del paisaje
    // del parche 1.26.1: not compila lo cumplia cualquier fallo)
    Check('X18 $(BDSLIB)\<FUERA sin unidad> en un search path del cuerpo: no compila con la unidad de FUERA',
      not Compila(R) and not Fallo(R) and R.Contains('F2613') and R.Contains('Ajena'), Copy(R, 1, 300));
    // X19 una variable que rsvars.bat deja VACIA (SET FrameworkSDKDir=): msbuild la recibe quitada y en el cuerpo vale vacio.
    // La tabla de la puerta la BORRABA al ponerla vacia y caia al entorno del servidor, que aqui la define hacia BASE: juzgaba
    // BASE\<FUERA sin unidad> (de dentro) y dcc leia \<FUERA sin unidad>, de fuera (A6 del plan de la 1.27, medido por el
    // revisor de las tablas de macros el 3-nov-2026) la premisa, del fichero del IDE: sin la linea vacia la puerta negaria el
    // valor de rsvars.bat y X19 pasaria con o sin el arreglo (revisor del paisaje del parche 1.26.1)
    Check('X19 premisa: rsvars.bat deja FrameworkSDKDir vacia (SET FrameworkSDKDir=)',
      TRegEx.Match(Texto(RaizDelIde(Srv) + '\bin\rsvars.bat'), '(?im)^\s*@?SET\s+FrameworkSDKDir=\s*$').Success, '');
    Con_(Grupo('$(FrameworkSDKDir)' + Copy(Fuera, 3, MaxInt)));
    R := Build(Proyecto);
    Check('X19 $(FrameworkSDKDir), vacia en rsvars.bat, vale vacio aunque el servidor la defina: \<FUERA> es de fuera, ' +
        'BUILD-050 (ROJA: la puerta tomaba la del servidor y compilaba con la unidad de fuera)', LecturaFuera(R),
      Copy(R, 1, 300));
    var Mide_ := Base + '\Mide$(Config)x';
    Llama('delphi_create', ['kind', 'project-console', 'name', 'Mide', 'dir', Mide_]);
    R := Build(Mide_ + '\Mide.dproj');
    Check('X16 un proyecto en la carpeta Mide$(Config)x compila y su exe esta en esa carpeta, tal cual', Compila(R) and
      TJson.De(R)['output'].Trae('Mide$(Config)x'), Detalle(R));
  finally
    Cierra(Srv);
  end;
end;

initialization
  Apunta('build_macros_1220', 'build macros 1220', TBuildMacros1220);

end.
