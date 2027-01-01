unit Bat.AddSearchpathDproj127;

{ delphi_config add-searchpath resuelve una propiedad que el .dproj define, como la puerta del
  build (resto de P9 de la revision de la 1.27; aparcado desde la 1.23). Hasta cfa6113 expandia SOLO
  las macros del IDE/msbuild (MacrosDelProyecto) y negaba con CFG-148 un $(X) que el propio .dproj
  define - set-property MiLib=libs y luego add-searchpath $(MiLib)\comun -, mientras delphi_build SI
  lo resuelve (VeredictosDeElementos / EffectiveProperty). Ahora add-searchpath pregunta lo que vale
  $(X) por EL lector del build (EffectiveProperty, el de get-property: la misma funcion que el punto
  H8), para cada build al que se aplica. El entorno del servidor sigue negado a proposito (A10).

  CAUSA MEDIDA en vivo contra produccion (cfa6113, 4-nov-2026): add-searchpath $(MiLib)\comun -> CFG-148.

  El JUEZ de que el valor resuelto coincide con lo que el build ve es el build mismo (P2): si el
  .dproj con $(MiLib)\comun compila, add-searchpath acepto lo que la puerta resuelve igual.

    P1 add-searchpath $(MiLib)\comun para Win64, con MiLib=libs y libs\comun\ creada: ACEPTADO, y el
       .dproj lleva el valor crudo $(MiLib)\comun. ROJA contra el build sin el arreglo: CFG-148.
    P2 msbuild lo resuelve: Win64 compila con la unidad que SOLO esta en libs\comun (el build ve el
       mismo $(MiLib) que add-searchpath resolvio).
    P3 control: una macro que NADIE define ($(NoDefinidaJamas)\x) sigue negada con CFG-148.
    P4 control (A10): una variable del ENTORNO del servidor ($(MI_VAR_SRV)\x, puesta en su entorno)
       sigue negada con CFG-148 - add-searchpath resuelve el .dproj y el IDE, no la casa del servidor.

  De tests\python\test_add_searchpath_dproj_127.py. }

interface

implementation

uses
  System.SysUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TAddSearchpathDproj127 = class(TPrueba)
  strict private
    function Config(const Proyecto: string; const Comando: string; const Campos: array of const): string;
    function Compila(const R: string): Boolean;
    function LeeUno(const Proyecto: string): string;
  public
    procedure Mide; override;
  end;

function TAddSearchpathDproj127.Config(const Proyecto: string; const Comando: string; const Campos: array of const): string;
begin
  var Args := Obj(['project', Proyecto, 'command', Comando]);
  Anade(Args, Campos);
  Result := Llama('delphi_config', Args);
end;

function TAddSearchpathDproj127.Compila(const R: string): Boolean;
begin
  Result := TJson.De(R)['success'].Si;
end;

function TAddSearchpathDproj127.LeeUno(const Proyecto: string): string;
begin
  Exit(TextoUtf8(Proyecto));
end;

procedure TAddSearchpathDproj127.Mide;
var
  Fuente: string;
  Fuente3: string;
  Fuente5: string;
begin
  // el entorno del servidor lleva una variable propia: add-searchpath NO debe resolverla (A10)
  Arranca(['DELPHI_MCP_ROOTS=' + Base, 'MI_VAR_SRV=libs'], 600);
  var Dir := Base + '\fixture';
  var Salida := Llama('delphi_create', ['kind', 'project-console', 'name', 'Fix', 'dir', Dir]);
  Check('fixture creada (delphi_create)', Abre(Salida, SK_CREATE_CREADO_PROYECTO_FMT), Copy(Salida, 1, 200));
  var Proyecto := Dir + '\Fix.dproj';
  // una unidad que SOLO vive en libs\comun\, y el .dpr la usa
  CreaCarpeta(Dir + '\libs\comun');
  Escribe(Dir + '\libs\comun\Ajena.pas', Crlf('unit Ajena;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10));
  var Dpr := Dir + '\Fix.dpr';
  Fuente := TextoUtf8(Dpr);
  Exige(Fuente.Contains('uses'), Copy(Fuente, 1, 200));
  EscribeCrudo(Dpr, #$EF#$BB#$BF + AUtf8(StringReplace(Fuente, 'uses', 'uses'#13#10'  Ajena,', [])));
  var R := Config(Proyecto, 'set-property', ['name', 'MiLib', 'value', 'libs', 'platform', 'Win64']);
  Check('fixture: set-property MiLib=libs para Win64', Es(R, SN_CFG_PROPERTY_PUESTA_FMT), Copy(R, 1, 300));
  R := Config(Proyecto, 'add-searchpath', ['path', '$(MiLib)\comun', 'platform', 'Win64']);
  Check('P1 add-searchpath $(MiLib)\comun (Win64): aceptado, no CFG-148', Es(R, SN_CONFIG_PATH_ADDED_FMT), Copy(R, 1, 300));
  Check('P1 ...y el .dproj lleva el valor crudo $(MiLib)\comun (la macro, que el build resuelve)',
    LeeUno(Proyecto).Contains('$(MiLib)\comun'), Copy(LeeUno(Proyecto), 1, 1500));
  R := Llama('delphi_build', ['project', Proyecto, 'platform', 'Win64', 'config', 'Release'], 600);
  Check('P2 msbuild resuelve $(MiLib): Win64 compila con la unidad de libs\comun', Compila(R),
    BoolToStr(TJson.De(R)['firstError'].Algo or (Copy(R, 1, 400) <> ''), True));
  R := Config(Proyecto, 'add-searchpath', ['path', '$(NoDefinidaJamas)\x', 'platform', 'Win64']);
  Check('P3 control: una macro que nadie define sigue negada con CFG-148', Rechazado(R) and
    Es(R, SR_CONFIG_PATH_MACRO_DESCONOCIDA_FMT), Copy(R, 1, 300));
  R := Config(Proyecto, 'add-searchpath', ['path', '$(MI_VAR_SRV)\x', 'platform', 'Win64']);
  Check('P4 control (A10): una variable del entorno del servidor sigue negada con CFG-148', Rechazado(R) and
    Es(R, SR_CONFIG_PATH_MACRO_DESCONOCIDA_FMT), Copy(R, 1, 300));
  // C3 del revisor del paisaje de la 1.35: la tabla de add-searchpath (MacrosDelProyecto) no llevaba las dos reservadas que
  // son la ruta del propio .dproj (MSBuildProjectFile/FullPath), y la de la puerta del build si: un search path con
  // $(MSBuildProjectFullPath), que el build expande y compila, se negaba con CFG-148
  R := Config(Proyecto, 'add-searchpath', ['path', '$(MSBuildProjectFullPath)\..\libs\comun', 'platform', 'Win32']);
  Check('C3 add-searchpath $(MSBuildProjectFullPath)\..\libs\comun: aceptado, no CFG-148 (ROJA contra 78a0b9d2)',
    Es(R, SN_CONFIG_PATH_ADDED_FMT) and LeeUno(Proyecto).Contains('$(MSBuildProjectFullPath)\..\libs\comun'), Copy(R, 1, 300));
  // C2 del revisor del paisaje de la 1.35: el lector de las carpetas del search path de delphi_projects, de fix-references y
  // de "que proyectos compilan contra esta carpeta" saltaba toda entrada con $( sin expandirla con la tabla del proyecto:
  // $(MSBuildProjectDirectory)\libs\comun, que el build compila, no salia en compilesAgainst. Su propio proyecto, con la
  // entrada escrita en el .dproj (como la deja el IDE)
  var C2 := Base + '\c2';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'C2', 'dir', C2]);
  CreaCarpeta(C2 + '\libs\comun');
  var C2proj := C2 + '\C2.dproj';
  var Xml := LeeUno(C2proj);
  var Grupo := '<PropertyGroup Condition="''$(Base)''!=''''">';
  EscribeCrudo(C2proj, #$EF#$BB#$BF + AUtf8(StringReplace(Xml, Grupo, Grupo +
    #13#10'        <DCC_UnitSearchPath>$(MSBuildProjectDirectory)\libs\comun;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>', [])));
  var J := TJson.De(Llama('delphi_projects', ['root', C2]));
  var Contra := J.Hondo(['projects', 'files', 'compilesAgainst']);
  Check('C2 delphi_projects: compilesAgainst nombra libs\comun de $(MSBuildProjectDirectory)\libs\comun (ROJA contra ' +
      '78a0b9d2)', Xml.Contains(Grupo) and Alguno(Contra, function(const C: TJson): Boolean
begin
  Result := C.Txt.TrimRight(['\']).ToLower.EndsWith('libs\comun');
end), Copy(J.Txt, 1, 500));
  // P9 punto 1 (revision de la principal): el valor se lee EN EL PUNTO donde add-searchpath escribe (el final del grupo de la
  // plataforma, AnadeAlGrupo), NO el valor final del build. Si una propiedad se define en un grupo POSTERIOR (una config),
  // msbuild lee "" en ese punto.
  var Carpeta2 := Base + '\fix2';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'Fix2', 'dir', Carpeta2]);
  var P2 := Carpeta2 + '\Fix2.dproj';
  // existe: sin el arreglo, add la acepta
  CreaCarpeta(Carpeta2 + '\libs\comun');
  // MiLib SOLO en los grupos de configuracion (Debug y Release), que van DESPUES del grupo base de la plataforma donde add-
  // searchpath escribe
  Config(P2, 'set-property', ['name', 'MiLib', 'value', 'libs', 'config', 'Debug']);
  Config(P2, 'set-property', ['name', 'MiLib', 'value', 'libs', 'config', 'Release']);
  R := Config(P2, 'add-searchpath', ['path', '$(MiLib)\comun', 'platform', 'Win64']);
  Check('P5 (punto 1) MiLib definida solo en grupos de config (despues del de escritura): add-searchpath lo NIEGA, no ' +
      'acepta libs\comun (msbuild lee "" en ese punto; ROJA contra 11d9594, que daba el valor final)', Rechazado(R),
    Copy(R, 1, 300));
  // el arbitro, el build: con DCC_UnitSearchPath=$(MiLib)\comun en el grupo base (donde escribe add) y MiLib en una config
  // (despues), Win64 Debug NO encuentra la unit de libs\comun -el build lee '\comun', MiLib vale "" ahi-, aunque la carpeta
  // exista: el punto de evaluacion es ese
  var Carpeta3 := Base + '\fix3';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'Fix3', 'dir', Carpeta3]);
  var P3 := Carpeta3 + '\Fix3.dproj';
  CreaCarpeta(Carpeta3 + '\libs\comun');
  Escribe(Carpeta3 + '\libs\comun\Ajena.pas', Crlf('unit Ajena;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10));
  var Dpr3 := Carpeta3 + '\Fix3.dpr';
  Fuente3 := TextoUtf8(Dpr3);
  EscribeCrudo(Dpr3, #$EF#$BB#$BF + AUtf8(StringReplace(Fuente3, 'uses', 'uses'#13#10'  Ajena,', [])));
  Config(P3, 'set-property', ['name', 'MiLib', 'value', 'libs', 'config', 'Debug']);
  Config(P3, 'set-property', ['name', 'DCC_UnitSearchPath', 'value', '$(MiLib)\comun', 'platform', 'Win64']);
  R := Llama('delphi_build', ['project', P3, 'platform', 'Win64', 'config', 'Debug'], 600);
  Check('P6 (punto 1, arbitro) la puerta del build (segunda barrera) lee "" en el punto: niega Win64 Debug con ' +
      'BUILD-050 ($(MiLib)\comun = \comun, fuera de la jaula), no compila', not Compila(R) and
    Es(R, SR_BUILD_LECTURA_FUERA_FMT), BoolToStr(TJson.De(R)['firstError'].Algo or (Copy(R, 1, 400) <> ''), True));
  // P9 punto 1b (2a revision de la principal): add-searchpath mete la ruta DENTRO del DCC_UnitSearchPath que YA haya en el
  // grupo (lo normal en un proyecto guardado por el IDE), no al final. Si una propiedad se define en el MISMO grupo DETRAS de
  // ese elemento, msbuild la lee "" ahi. La sonda va donde add escribe (delante del elemento), por la misma funcion compartida
  // TramoDeSearchPath (escritor y sonda no se separan).
  var Carpeta4 := Base + '\fix4';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'Fix4', 'dir', Carpeta4]);
  var P4 := Carpeta4 + '\Fix4.dproj';
  // existe: sin el arreglo, v2 la aceptaba
  CreaCarpeta(Carpeta4 + '\libs\sub');
  // set-property anade cada nueva TRAS las del grupo (medido: conserva el orden de insercion); DCC_UnitSearchPath primero y
  // MiLib despues deja MiLib DETRAS del DCC (detras del elemento donde add mete la ruta)
  Config(P4, 'set-property', ['name', 'DCC_UnitSearchPath', 'value', 'keep', 'platform', 'Win64']);
  Config(P4, 'set-property', ['name', 'MiLib', 'value', 'libs', 'platform', 'Win64']);
  R := Config(P4, 'add-searchpath', ['path', '$(MiLib)\sub', 'platform', 'Win64']);
  Check('P7 (punto 1b) MiLib detras del DCC_UnitSearchPath en el mismo grupo: add-searchpath lo NIEGA (msbuild lee "" ' +
      'donde mete la ruta), no acepta libs\sub; ROJA contra 27d8c82', Rechazado(R), Copy(R, 1, 300));
  // arbitro: con DCC_UnitSearchPath=$(MiLib)\sub DELANTE de MiLib en el grupo, el build lee "" ahi -> \sub -> BUILD-050 (fuera
  // de la jaula), no compila, aunque libs\sub tenga la unit
  var Carpeta5 := Base + '\fix5';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'Fix5', 'dir', Carpeta5]);
  var P5 := Carpeta5 + '\Fix5.dproj';
  CreaCarpeta(Carpeta5 + '\libs\sub');
  Escribe(Carpeta5 + '\libs\sub\Ajena.pas', Crlf('unit Ajena;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10));
  var Dpr5 := Carpeta5 + '\Fix5.dpr';
  Fuente5 := TextoUtf8(Dpr5);
  EscribeCrudo(Dpr5, #$EF#$BB#$BF + AUtf8(StringReplace(Fuente5, 'uses', 'uses'#13#10'  Ajena,', [])));
  Config(P5, 'set-property', ['name', 'DCC_UnitSearchPath', 'value', '$(MiLib)\sub', 'platform', 'Win64']);
  Config(P5, 'set-property', ['name', 'MiLib', 'value', 'libs', 'platform', 'Win64']);
  R := Llama('delphi_build', ['project', P5, 'platform', 'Win64', 'config', 'Debug'], 600);
  Check('P8 (punto 1b, arbitro) DCC_UnitSearchPath=$(MiLib)\sub delante de MiLib en el grupo: el build lee "" ahi -> ' +
      'BUILD-050, no compila aunque libs\sub tenga la unit', not Compila(R) and Es(R, SR_BUILD_LECTURA_FUERA_FMT),
    BoolToStr(TJson.De(R)['firstError'].Algo or (Copy(R, 1, 400) <> ''), True));
end;

initialization
  Apunta('add_searchpath_dproj_127', 'add-searchpath resuelve el .dproj 127 (P9)', TAddSearchpathDproj127);

end.
