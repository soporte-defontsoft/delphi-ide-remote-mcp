unit Bat.ConfigProperty1220;

{ delphi_config set-property / remove-property / get-property (1.22.0): UNA propiedad
  del .dproj por su nombre, en el grupo del build que digan platform y config, por EL
  escritor de Lsp.Dproj (PonPropiedadDelBuild, el gemelo de EffectiveProperty). Hasta la
  1.21.4 cada comando elegia el grupo a su manera (set-sdk / set-profile solo plataforma,
  add-searchpath el suyo) y en un grupo de configuracion no escribia nadie: el keystore de
  Android que el IDE deja en '$(Cfg_1_Android64)'!='' no tenia tool que lo quitase (un agente
  lo midio el 21-oct-2026 con un keystore fuera de las raices; David: "es correcto que
  rechace, el problema es que no hay tool para quitarlo").

  Fixture: un proyecto de consola (delphi_create) y una carpeta lib\ con una unidad que el
  .dpr usa. El juez de DONDE se escribe es msbuild: un DCC_UnitSearchPath puesto SOLO para
  Win64 Release lo encuentra Release y Debug no (F2613).

    P0  get-property de lo que el proyecto trae (DCC_DcuOutput): el valor efectivo del build
        por defecto y en que grupos esta
    P1  set-property DCC_UnitSearchPath=lib para Win64 Release: CFG-136, y el grupo
        '$(Cfg_2_Win64)'!='' creado con su definidor como lo escribe el IDE, antes de los Import
    P2  msbuild lo lee donde se escribio: Win64 Release compila; Win64 Debug F2613
    P3  get-property para Win64 Release = lib; para Win64 Debug no esta (y dice donde esta);
        remove-searchpath de lib para Win64: CFG-022 (solo cambia el grupo de la plataforma) dice
        en que grupo SI esta y que lo quita remove-property (Hermes, dirigido de la 1.22.0: "no
        esta" le costo dos turnos; ROJA contra rel1220j); y de li (un trozo de lib, no una entrada):
        CFG-022 sin esa pista (la 1.22.0 la daba: comparaba como texto; revisor Opus, H7)
    P4  el mismo valor otra vez: CFG-137 y el .dproj byte a byte
    P5  el keystore: set-property PF_KeyStoreDebug=<fuera> para Android64 Debug (CFG-136, el
        grupo del IDE); un build Win64 Release compila (la puerta juzga el build pedido);
        get-property para Android64 Debug lo da; remove-property: CFG-138 y ya no esta; otra
        vez: CFG-139
    P6  lo que se niega, sin tocar el .dproj: sin name (CFG-130); un nombre que no es
        (CFG-131); la estructura (Cfg_1, Platform: CFG-132); un evento y una opcion libre
        (PreBuildEvent, DCC_AdditionalSwitches: CFG-133); una propiedad por la que importan los
        <Import> del IDE (BDS: CFG-132, la segunda barrera de BUILD-019); set-property sin value (CFG-134);
        un value con salto (CFG-135); una config que no declara (CFG-107); una plataforma que
        no es (BUILD-003); un parametro que no es del comando (value en get-property)
    P7  el .dproj escrito lo carga MSXML6, el juez del IDE (si pywin32 esta; si no, no se mide)

  De tests\python\test_config_property_1220.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TConfigProperty1220 = class(TPrueba)
  strict private
    Xml0: string;
    function Config(const Proyecto: string; const Comando: string; Campos: TJson): string;
    function Build(const Proyecto: string; const ConfigLeido: string = 'Release'): string;
    function Compila(const R: string): Boolean;
    function Detalle(const R: string): string;
    function LeeUno(const Proyecto: string): string;
    function BytesDe(const Ruta: string): string;
    function CargaMsxml(const Ruta: string): Boolean;
    function Clave(const Config: string): string;
  public
    procedure Mide; override;
  end;

function TConfigProperty1220.Config(const Proyecto: string; const Comando: string; Campos: TJson): string;
begin
  Result := Llama('delphi_config', Con(Campos, ['project', Proyecto, 'command', Comando]));
end;

function TConfigProperty1220.Build(const Proyecto: string; const ConfigLeido: string = 'Release'): string;
begin
  Result := Llama('delphi_build', ['project', Proyecto, 'platform', 'Win64', 'config', ConfigLeido], 600);
end;

function TConfigProperty1220.Compila(const R: string): Boolean;
begin
  Result := TJson.De(R)['success'].Si;
end;

function TConfigProperty1220.Detalle(const R: string): string;
begin
  Result := IfThen(TJson.De(R)['firstError'].Algo, TJson.De(R)['firstError'].Txt, Copy(R, 1, 400));
end;

function TConfigProperty1220.LeeUno(const Proyecto: string): string;
begin
  Exit(TextoUtf8(Proyecto));
end;

function TConfigProperty1220.BytesDe(const Ruta: string): string;
begin
  // (revisor de baterias de la 1.27) "byte a byte" es en bytes: lee() decodifica y el modo texto junta los CRLF, asi que un
  // BOM o unos finales cambiados pasaban por iguales
  Exit(Crudo(Ruta));
end;

{ True/False si MSXML6 (el cargador del IDE) carga el fichero; None si no hay pywin32. }
function TConfigProperty1220.CargaMsxml(const Ruta: string): Boolean;
begin
  Result := XmlBienFormado(Ruta);
end;

function TConfigProperty1220.Clave(const Config: string): string;
begin
  var M := TRegEx.Match(Xml0, Format('<BuildConfiguration Include="%s">\s*<Key>([^<]+)</Key>', [Config]));
  Exige(M.Success, 'sin clave de ' + Config);
  Result := M.Groups[1].Value;
end;

procedure TConfigProperty1220.Mide;
var
  Fuente: string;
begin
  // fuera de la raiz del servidor, hermana de BASE
  var Fuera := OtraCarpeta('config-property-fuera');
  Arranca(['DELPHI_MCP_ROOTS=' + Base], 600);
  var Keystore := Fuera + '\x.keystore';
  try
    var Dir := Base + '\fixture';
    var Salida := Llama('delphi_create', ['kind', 'project-console', 'name', 'Fixture', 'dir', Dir]);
    Check('fixture creada (delphi_create)', Abre(Salida, SK_CREATE_CREADO_PROYECTO_FMT), Copy(Salida, 1, 200));
    var Proyecto := Dir + '\Fixture.dproj';
    // las claves de las configuraciones, del propio .dproj (el juez), no supuestas
    Xml0 := LeeUno(Proyecto);
    var CFGDebug := Clave('Debug');
    var CFGRelease := Clave('Release');
    // una unidad que SOLO esta en lib\, y el .dpr la usa
    CreaCarpeta(Dir + '\lib');
    Escribe(Dir + '\lib\Ajena.pas', Crlf('unit Ajena;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10));
    var Dpr := Dir + '\Fixture.dpr';
    Fuente := TextoUtf8(Dpr);
    Exige(Fuente.Contains('uses'), Copy(Fuente, 1, 200));
    EscribeCrudo(Dpr, #$EF#$BB#$BF + AUtf8(StringReplace(Fuente, 'uses', 'uses'#13#10'  Ajena,', [])));
    var R := Config(Proyecto, 'get-property', Dic(['name', 'DCC_DcuOutput']));
    Check('P0 get-property DCC_DcuOutput: CFG-140 con su valor, el build por defecto y donde esta',
      Es(R, SN_CFG_PROPERTY_GET_FMT) and not R.Contains('not set') and R.Contains('Set to ') and R.Contains('by default'),
      Copy(R, 1, 300));
    var Antes := LeeUno(Proyecto);
    R := Config(Proyecto, 'set-property', Dic(['name', 'DCC_UnitSearchPath', 'value', 'lib', 'platform', 'Win64', 'config',
      'Release']));
    Check('P1 set-property DCC_UnitSearchPath=lib para Win64 Release: CFG-136', Es(R, SN_CFG_PROPERTY_PUESTA_FMT) and
      R.Contains(Format('''$(%s_Win64)''!=''''', [CFGRelease])), Copy(R, 1, 300));
    var Xml := LeeUno(Proyecto);
    var Definidor := Format('<PropertyGroup Condition="(''$(Platform)''==''Win64'' and ''$(%s)''==''true'') or ' +
        '''$(%s_Win64)''!=''''">', [CFGRelease, CFGRelease]);
    var Valores := Format('<PropertyGroup Condition="''$(%s_Win64)''!=''''">', [CFGRelease]);
    Check('P1 ...el definidor y el grupo de valores de Cfg_2_Win64, como los escribe el IDE', Xml.Contains(Definidor) and
      Xml.Contains(Valores) and Xml.Contains('<DCC_UnitSearchPath>lib</DCC_UnitSearchPath>'), Copy(Xml, 1, 1500));
    Check('P1 ...definidor antes que valores, los dos antes del primer <Import>',
      (Xml.IndexOf(Definidor) < Xml.IndexOf(Valores)) and (Xml.IndexOf(Valores) < Xml.IndexOf('<Import Project=')),
      Copy(Xml, 1, 1500));
    Check('P1 ...tras los valores de Release (su clave sola), que no tenia ninguno de plataforma',
      Xml.IndexOf(Format('<PropertyGroup Condition="''$(%s)''!=''''">', [CFGRelease])) < Xml.IndexOf(Valores),
      Copy(Xml, 1, 1500));
    R := Build(Proyecto, 'Release');
    Check('P2 msbuild lee el grupo: Win64 Release compila con la unidad de lib\', Compila(R), Detalle(R));
    R := Build(Proyecto, 'Debug');
    Check('P2 ...y Win64 Debug no la encuentra (F2613): el grupo es solo de Release', not Compila(R) and
      R.Contains('Ajena') and R.Contains('F2613'), Copy(R, 1, 400));
    R := Llama('delphi_build', ['project', Proyecto, 'platform', 'Win32', 'config', 'Release'], 600);
    Check('P2 ...ni Win32 Release (F2613): el grupo es solo de Win64 (la otra mitad, tambien por msbuild)', not Compila(R) and
      R.Contains('Ajena') and R.Contains('F2613'), Copy(R, 1, 400));
    R := Config(Proyecto, 'get-property', Dic(['name', 'DCC_UnitSearchPath', 'platform', 'Win64', 'config', 'Release']));
    Check('P3 get-property para Win64 Release = lib', Es(R, SN_CFG_PROPERTY_GET_FMT) and R.Contains('= lib.'), Copy(R, 1, 300));
    R := Config(Proyecto, 'get-property', Dic(['name', 'DCC_UnitSearchPath', 'platform', 'Win64', 'config', 'Debug']));
    Check('P3 ...para Win64 Debug no esta, y dice en que grupo esta', Es(R, SN_CFG_PROPERTY_GET_FMT) and
      R.Contains('not set') and R.Contains(Format('''$(%s_Win64)''!=''''', [CFGRelease])), Copy(R, 1, 300));
    R := Config(Proyecto, 'remove-searchpath', Dic(['path', 'lib', 'platform', 'Win64']));
    Check('P3 ...remove-searchpath de lib para Win64: CFG-022 dice en que grupo esta y que lo quita remove-property',
      Es(R, SN_CONFIG_PATH_ABSENT_FMT) and R.Contains(Format('''$(%s_Win64)''!=''''', [CFGRelease])) and
      R.Contains('remove-property'), Copy(R, 1, 400));
    R := Config(Proyecto, 'remove-searchpath', Dic(['path', 'li', 'platform', 'Win64']));
    Check('P3 ...y de li (un trozo de lib, no una entrada): CFG-022 sin la pista de otro grupo',
      Es(R, SN_CONFIG_PATH_ABSENT_FMT) and not R.Contains('remove-property'), Copy(R, 1, 400));
    var ElCrudo := BytesDe(Proyecto);
    R := Config(Proyecto, 'set-property', Dic(['name', 'DCC_UnitSearchPath', 'value', 'lib', 'platform', 'Win64', 'config',
      'Release']));
    Check('P4 el mismo valor otra vez: CFG-137', Es(R, SN_CFG_PROPERTY_YA_FMT), Copy(R, 1, 300));
    Check('P4 ...y el .dproj byte a byte', (LeeUno(Proyecto) = Xml) and (BytesDe(Proyecto) = ElCrudo));
    // la plataforma, declarada como el IDE: no se escribe para una que el proyecto no tiene (A14 de la 1.23)
    Config(Proyecto, 'add-platform', Dic(['platform', 'Android64']));
    R := Config(Proyecto, 'set-property', Dic(['name', 'PF_KeyStoreDebug', 'value', Keystore, 'platform', 'Android64',
      'config', 'Debug']));
    Check('P5 set-property PF_KeyStoreDebug (de FUERA) para Android64 Debug: CFG-136', Es(R, SN_CFG_PROPERTY_PUESTA_FMT) and
      R.Contains(Format('''$(%s_Android64)''!=''''', [CFGDebug])), Copy(R, 1, 300));
    Xml := LeeUno(Proyecto);
    var DefinidorA := Format('<PropertyGroup Condition="(''$(Platform)''==''Android64'' and ''$(%s)''==''true'') or ' +
        '''$(%s_Android64)''!=''''">', [CFGDebug, CFGDebug]);
    var ValoresA := Format('<PropertyGroup Condition="''$(%s_Android64)''!=''''">', [CFGDebug]);
    Check('P5 ...en el grupo del IDE, con su definidor delante', Xml.Contains(DefinidorA) and Xml.Contains(ValoresA) and
      (Xml.IndexOf(DefinidorA) < Xml.IndexOf(ValoresA)), Copy(Xml, 1, 2000));
    R := Build(Proyecto, 'Release');
    Check('P5 ...un build Win64 Release compila: la puerta juzga el build pedido, no ese grupo', Compila(R), Detalle(R));
    R := Config(Proyecto, 'get-property', Dic(['name', 'PF_KeyStoreDebug', 'platform', 'Android64', 'config', 'Debug']));
    Check('P5 ...get-property para Android64 Debug lo da', Es(R, SN_CFG_PROPERTY_GET_FMT) and R.Contains('x.keystore') and
      not R.Contains('not set'), Copy(R, 1, 300));
    R := Config(Proyecto, 'remove-property', Dic(['name', 'PF_KeyStoreDebug', 'platform', 'Android64', 'config', 'Debug']));
    Check('P5 remove-property: CFG-138 con lo que valia, y que ningun otro grupo la pone',
      Es(R, SN_CFG_PROPERTY_QUITADA_FMT) and R.Contains('x.keystore') and R.Contains('No other group'), Copy(R, 1, 400));
    Check('P5 ...y ya no esta en el .dproj', not LeeUno(Proyecto).Contains('PF_KeyStoreDebug'));
    R := Config(Proyecto, 'remove-property', Dic(['name', 'PF_KeyStoreDebug', 'platform', 'Android64', 'config', 'Debug']));
    Check('P5 ...otra vez: CFG-139, nada que quitar', Es(R, SN_CFG_PROPERTY_NO_ESTABA_FMT), Copy(R, 1, 300));
    // quitarla de UN build y que otro grupo la siga poniendo: con que valor y donde (24-dic-2026, un Haiku no lo supo)
    Config(Proyecto, 'set-property', Dic(['name', 'DCC_MapFile', 'value', '3']));
    Config(Proyecto, 'set-property', Dic(['name', 'DCC_MapFile', 'value', '1', 'platform', 'Win64', 'config', 'Debug']));
    R := Config(Proyecto, 'remove-property', Dic(['name', 'DCC_MapFile', 'platform', 'Win64', 'config', 'Debug']));
    Check('P5b quitada de un build, y otro grupo la pone: dice con que valor y donde', Es(R, SN_CFG_PROPERTY_QUITADA_FMT) and
      R.Contains('still set to 3 in the group where'), Copy(R, 1, 500));
    R := Config(Proyecto, 'remove-property', Dic(['name', 'DCC_MapFile']));
    Check('P5b ...y quitada tambien de ahi, ya ningun grupo', R.Contains('No other group') and
      not LeeUno(Proyecto).Contains('DCC_MapFile'), Copy(R, 1, 500));
    Xml := LeeUno(Proyecto);
    ElCrudo := BytesDe(Proyecto);
    var LosTitulo1: TArray<string> := ['sin name', 'un nombre que no es (a<b)', 'un nombre que empieza por digito',
      'un nombre con punto (MSB5016 en msbuild, medido el 21-oct)',
      'un nombre que msbuild se reserva (MSB4004, medido el 21-oct)', 'la estructura: Cfg_1', 'la estructura: Platform',
      'una propiedad por la que importa el IDE: BDS (BUILD-019 en el build; aqui la segunda barrera)', 'un evento de build',
      'una opcion libre', 'sin value', 'un value con salto', 'una config que no declara', 'una plataforma que no es'];
    var LosCampos1: TArray<TJson> := [Dic([]), Dic(['name', 'a<b', 'value', 'x']), Dic(['name', '1x', 'value', 'x']),
      Dic(['name', 'Foo.Bar', 'value', 'x']), Dic(['name', 'MSBuildProjectName', 'value', 'x']),
      Dic(['name', 'Cfg_1', 'value', 'true']), Dic(['name', 'Platform', 'value', 'Win64']), Dic(['name', 'BDS', 'value', Dir]),
      Dic(['name', 'PreBuildEvent', 'value', 'calc.exe']), Dic(['name', 'DCC_AdditionalSwitches', 'value', '-x']),
      Dic(['name', 'PF_X']), Dic(['name', 'PF_X', 'value', 'a'#10'b']), Dic(['name', 'PF_X', 'value', 'x', 'config', 'Nope']),
      Dic(['name', 'PF_X', 'value', 'x', 'platform', 'Foo'])];
    var LosCodigo1: TArray<string> := [SR_CFG_NEED_NAME, SR_CFG_NAME_NO_ES_PROPIEDAD_FMT, SR_CFG_NAME_NO_ES_PROPIEDAD_FMT,
      SR_CFG_NAME_NO_ES_PROPIEDAD_FMT, SR_CFG_NAME_ES_ESTRUCTURA_FMT, SR_CFG_NAME_ES_ESTRUCTURA_FMT,
      SR_CFG_NAME_ES_ESTRUCTURA_FMT, SR_CFG_NAME_ES_ESTRUCTURA_FMT, SR_CFG_NAME_ES_TEXTO_LIBRE_FMT,
      SR_CFG_NAME_ES_TEXTO_LIBRE_FMT, SR_CFG_NEED_VALUE, SR_CFG_VALUE_CON_CONTROL, SR_TEST_CONFIG_FMT,
      SR_PLATAFORMA_NO_VALIDA_FMT];
    for var N1 := 0 to 13 do
    begin
      var Titulo := LosTitulo1[N1];
      var Campos := LosCampos1[N1];
      var Codigo := LosCodigo1[N1];
      R := Config(Proyecto, 'set-property', Campos);
      Check(Format('P6 set-property %s: %s', [Titulo, Etiqueta(Codigo)]), Rechazado(R) and Es(R, Codigo), Copy(R, 1, 300));
    end;
    R := Config(Proyecto, 'get-property', Dic(['name', 'PF_X', 'value', 'x']));
    Check('P6 value no es de get-property', Rechazado(R) and Es(R, SR_CONFIG_NO_ES_DEL_COMANDO_FMT), Copy(R, 1, 300));
    R := Config(Proyecto, 'remove-property', Dic(['name', 'Base_Win64']));
    Check('P6 remove-property de la estructura: CFG-132', Rechazado(R) and Es(R, SR_CFG_NAME_ES_ESTRUCTURA_FMT),
      Copy(R, 1, 300));
    Check('P6 ...nada de eso toco el .dproj', BytesDe(Proyecto) = ElCrudo);
    var Cargado := CargaMsxml(Proyecto);
    if not Cargado then
    begin
      // NOTA, que run_all lista (revisor de baterias de la 1.27)
      Writeln('NOTA P7 no se mide: sin pywin32 no hay MSXML desde python');
    end
    else
      Check('P7 el .dproj escrito lo carga MSXML6, el cargador del IDE', Cargado, Proyecto);
  finally
    Cierra(Srv);
  end;
end;

initialization
  Apunta('config_property_1220', 'config property 1220', TConfigProperty1220);

end.
