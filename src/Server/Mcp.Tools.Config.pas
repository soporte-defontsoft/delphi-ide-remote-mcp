unit Mcp.Tools.Config;

{ delphi_config: see and manage a project's build configurations and target
  platforms - the "which configuration do I want to build" question.

  - view (read-only): framework (VCL/FMX/console), configurations (Debug,
    Release, custom), and every platform with whether it is enabled, whether
    THIS project can target it (VCL is Windows-only), and whether it needs a
    remote PAServer profile.
  - add-platform (read-write): enable a platform in the .dproj <Platforms>
    block - a CURATED edit that touches only that block, never the rest of the
    MSBuild structure. Refuses a platform the framework cannot target.

  Reads the .dproj through the shared Lsp.Dproj parser (no second parser) and
  writes it through Lsp.Puertas (encoding-preserving, atomic, auto-backup). }

interface

uses
  System.SysUtils,
  MCPServer.Tool.Base,
  MCPServer.Types,
  Lsp.Texts,
  Lsp.Attributes;  // [RutaDelServidor]: que parametro es una ruta NUESTRA

// (el command y el section por defecto, CFG_COMANDO_POR_DEFECTO y
// CFG_SECTION_POR_DEFECTO: en Lsp.Texts, que compone tambien su texto)

type
  TDelphiConfigParams = class
  private
    FProject: string;
    FCommand: string;
    FPlatform: string;
    FSdk: string;
    FProfile: string;
    FOutput: string;
    FPath: string;
    FPaths: string;
    FRemoteDir: string;
    FSection: string;
    FVersion: string;
    FInclude: Boolean;
    FRequires: string;
    FConfig: string;
    FName: string;
    FValue: string;
    FAutoCreate: string;
  public
    [SchemaDescription(SP_CFG_PROJECT)]
    [Required]
    [RutaDelServidor]
    property Project: string read FProject write FProject;
    [SchemaDescription(SP_CFG_COMMAND)]
    [SchemaDefault(CFG_COMANDO_POR_DEFECTO)]
    property Command: string read FCommand write FCommand;
    [SchemaDescription(SP_CFG_PLATFORM)]
    property Platform: string read FPlatform write FPlatform;
    [SchemaDescription(SP_CONFIG_SDK)]
    property Sdk: string read FSdk write FSdk;
    [SchemaDescription(SP_CONFIG_PROFILE)]
    property Profile: string read FProfile write FProfile;
    // Ruta NUESTRA en sus tres usos: add-unit la pasa por PathDenied, y
    // search/deploy por ReadPathDenied (que ya perdona la zona de
    // biblioteca, su destino legitimo). Se quedo sin marca en la primera
    // pasada y el censo salio 37+2 cuando es 39+2 (auditoria 2026-09-21).
    [SchemaDescription(SP_CONFIG_PATH)]
    [RutaDelServidor]
    [RutaRelativa] // relativa al proyecto, o una macro del IDE ($(BDS)...)
    // ...y en los remove-* es la ENTRADA que se quita, tal como la lista el
    // proyecto: ni se lee ni se escribe, asi que el suelo no la juzga (una de
    // fuera, que BUILD-050 pide quitar, se quita; 21-oct-2026). remove-deployfile
    // tambien: se quedo fuera de la lista y un DeployFile de la maquina del autor
    // no se podia quitar del .dproj, que solo escribe delphi_config (informe de
    // fable, 6-nov-2026)
    [NombreSiComando('remove-unit,remove-searchpath,remove-project,remove-deployfile,remove-resource,remove-jar')]
    property Path: string read FPath write FPath;
    // VARIAS carpetas de add/remove-searchpath en una llamada (1.21.4), una
    // LISTA como paths de delphi_git: la jaula juzga cada una, y en
    // remove-searchpath son las entradas que se quitan, como path
    [SchemaDescription(SP_CONFIG_PATHS)]
    [JsonComoTexto('string')]
    [RutaDelServidor]
    [RutaRelativa]
    [NombreSiComando('remove-searchpath')]
    property Paths: string read FPaths write FPaths;
    [SchemaDescription(SP_CONFIG_SECTION)]
    [SchemaDefault(CFG_SECTION_POR_DEFECTO)]
    property Section: string read FSection write FSection;
    // SIN marca, y es una de las dos unicas excepciones de todo el contrato:
    // esta carpeta esta EN LA MAQUINA DESTINO. Comprobarla contra nuestra
    // jaula seria rechazar una llamada correcta.
    [SchemaDescription(SP_CONFIG_REMOTEDIR)]
    property RemoteDir: string read FRemoteDir write FRemoteDir;
    [SchemaDescription(SP_CONFIG_VERSION)]
    property Version: string read FVersion write FVersion;
    [SchemaDescription(SP_CONFIG_INCLUDE)]
    property Include: Boolean read FInclude write FInclude;
    [SchemaDescription(SP_CFG_OUTPUT)]
    property Output: string read FOutput write FOutput;
    [SchemaDescription(SP_CFG_REQUIRES)]
    property Requires: string read FRequires write FRequires;
    [SchemaDescription(SP_CFG_CONFIG)]
    property Config: string read FConfig write FConfig;
    // set-property / remove-property / get-property (1.22.0): UNA propiedad
    // del .dproj por su nombre, en el grupo del build que digan platform y
    // config. El nombre solo elige (lo que no es una opcion se niega) y el
    // valor lo juzga la puerta del build cuando ese build lo lea
    [SchemaDescription(SP_CFG_NAME)]
    property Name: string read FName write FName;
    [SchemaDescription(SP_CFG_VALUE)]
    property Value: string read FValue write FValue;
    // add-unit de un form o un data module: si el proyecto lo crea al arrancar
    // (el autocreate de delphi_create; informe de un agente del 7-nov-2026)
    [SchemaDescription(SP_CFG_AUTOCREATE)]
    property AutoCreate: string read FAutoCreate write FAutoCreate;
  end;

  TDelphiConfigTool = class(TMCPToolBase<TDelphiConfigParams>)
  protected
    function ExecuteWithParams(const Params: TDelphiConfigParams): string; override;
  public
    constructor Create; override;
  end;

implementation

uses
  System.JSON,
  System.IOUtils,
  System.StrUtils,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  MCPServer.Registration,
  Lsp.Guard,
  Lsp.Discovery,
  Lsp.Dproj,
  Lsp.BuildRunner,
  Lsp.ProjectUnits,
  Lsp.JuicioDeForms,
  Lsp.Regex,
  Lsp.TodoONada,
  Lsp.Rutas,
  Lsp.Json,          // ListaDeTextos: paths es una LISTA, como en delphi_git
  Lsp.DesignerMeta,  // MetaTable: la tabla que juzga la raiz de un add-unit
  Lsp.DesignerForma, // DesignersDeUnidad, EsDesignerFmx: de que marco es
  Lsp.Pascal,        // SinMayusculas: EL pliegue de lo que no es una ruta
  Lsp.NetDrives,
  Lsp.Lineas,
  Lsp.Extensiones,
  Lsp.Puertas,
  Lsp.Mudanzas,
  Lsp.JuecesDeArgumentos,
  Lsp.PuertaDeLaLlamada,
  Lsp.Settings,
  Lsp.Scaffold;

constructor TDelphiConfigTool.Create;
begin
  inherited;
  FName := 'delphi_config';
  FDescription := SD_CFG_CONFIG;
end;

procedure AddSearchPathsView(const AXml: string; AReturn: TJSONObject); forward;
procedure AddDeployFilesView(const ADproj: string; AReturn: TJSONObject); forward;

{ Un Deploy de APlatform necesita un perfil de PAServer: las que despliegan por
  el (Android no: su .apk lo instala delphi_adb; y view decia
  needsProfileForDeploy=true con "Android takes no profile" al lado). Windows
  TAMBIEN: lo dice el juez, el target del IDE al que espera todo Deploy
  (_VerifyProfile de CodeGear.Profiles.Targets: perfil para todo menos Android y
  el paquete AppStore de Windows), y lo media BUILD-058 - que mandaba a
  set-profile mientras set-profile lo negaba para Win64 (CFG-012) y view decia
  false (medido el 30-nov-2026 desplegando un Win64 al Windows de una VM). UNA
  regla: la leen view y set-profile. }
function PlatformNeedsProfile(const APlatform: string): Boolean;
begin
  Result := SistemaDelPAServer(APlatform) <> spDesconocido;
end;

{ Lo que es un .groupproj: sus proyectos (<Projects Include>), por el lector
  de atributos de la casa (Lsp.Dproj.AllTagAttr), con la ruta absoluta y si
  esta - solo si la sesion puede leer ahi: de fuera no se dice ni que
  existe. }
function ViewGroup(const AGroup: string): string;
var
  O, E: TJSONObject;
  Arr: TJSONArray;
  Lista: TArray<string>;
  Incl, Abs: string;
  Faltan: Integer;
begin
  try
    Lista := ProyectosDeGrupo(AGroup); // EL lector de grupos (Lsp.Mudanzas)
  except
    on E: Exception do
      Exit(MsgEnvuelve(SR_CONFIG_GROUP_READ_FMT, E.Message, [AGroup, E.Message]));
  end;
  Faltan := 0;
  O := TJSONObject.Create;
  try
    O.AddPair('group', AGroup);
    Arr := TJSONArray.Create;
    O.AddPair('projects', Arr);
    for Incl in Lista do
    begin
      E := TJSONObject.Create;
      Arr.Add(E);
      E.AddPair('include', Incl);
      // por EL lector de lo que lista un grupo, desde su carpeta ('' si no se
      // resuelve: "\x" y "X:y" se resolvian contra el PROCESO del servidor)
      Abs := RutaDeInclude(AGroup, Incl);
      if (Abs <> '') and (ReadPathDenied(Abs) = '') then
      begin
        E.AddPair('path', Abs);
        E.AddPair('exists', TJSONBool.Create(TFile.Exists(Abs)));
        if not TFile.Exists(Abs) then
          Inc(Faltan);
      end
      else
        E.AddPair('outsideWorkspace', TJSONBool.Create(True));
    end;
    O.AddPair('note', MsgFmt(SN_CONFIG_GROUP_VIEW_FMT, [Arr.Count, Faltan]));
    Result := O.ToJSON;
  finally
    O.Free;
  end;
end;

const
  // los cuatro numeros del VERSIONINFO de Windows, en su orden
  ETIQUETAS_DE_VERSION: array[0..3] of string = ('VerInfo_MajorVer', 'VerInfo_MinorVer', 'VerInfo_Release',
    'VerInfo_Build');

{ Lo que es numero al principio de un valor de version (los digitos y puntos):
  lo que cambiaba FileVersion=[\d.]*. }
function PrefijoDeVersion(const AValor: string): string;
var
  N: Integer;
begin
  N := 0;
  while (N < Length(AValor)) and CharInSet(AValor[N + 1], ['0'..'9', '.']) do
    Inc(N);
  Result := Copy(AValor, 1, N);
end;

{ Cuantos caracteres del valor de AClave son su numero (PrefijoDeVersion). }
function Numerico(const AXml: string; const AClave: TClaveDeVersion): Integer;
begin
  Result := Length(PrefijoDeVersion(Copy(AXml, AClave.Ini, AClave.Fin - AClave.Ini)));
end;

{ Si dos claves de AXml son del mismo <VerInfo_Keys>: entre una y otra no se cierra ninguno }
function MismaLista(const AXml: string; const AUna, AOtra: TClaveDeVersion): Boolean;
begin
  Result := not Copy(AXml, (if AUna.Ini < AOtra.Ini then AUna.Ini else AOtra.Ini),
    Abs(AUna.Ini - AOtra.Ini)).Contains('<');
end;

{ Si el proyecto mete la version en sus binarios en alguna configuracion. }
function IncluyeVersion(const AXml: string): Boolean;
begin
  for var T in TramosDeEtiqueta(AXml, 'VerInfo_IncludeVerInfo') do
    if EsVerdadDeMsbuild(ValorDeTramo(AXml, T).Trim) then // como msbuild (A33)
      Exit(True);
  Result := False;
end;

type
  { La version de un build del proyecto donde la dejan el IDE y set-version:
    los cuatro numeros del VERSIONINFO ('' si no los escribe: el IDE no los
    pone mientras es 1.0.0.0) y la parte numerica de la clave FileVersion, de
    la que el build saca la del binario ('' si no hay); Incluida, si su binario
    la lleva; Otras, las FileVersion que llevan los otros builds }
  TVersionDelProyecto = record
    Numeros, Clave: string;
    Incluida: Boolean;
    Otras: TArray<string>;
  end;

{ EL lector de la version: lo que habia, para set-version, y lo que ensena view
  (Hermes, dirigido de la 1.26: no se veia sin abrir el .dproj). La del build
  APlat/ACfg, como la evalua msbuild (EffectiveProperty): era el primer valor de
  cada etiqueta en el fichero, que podia ser de otro build, y 102 de 2739 .dproj
  reales (los nuestros y los Samples) ensenaban otra version que la que el build
  por defecto mete en el binario (C16 de la 1.26). }
function VersionDelProyecto(const AXml, APlat, ACfg: string): TVersionDelProyecto;
begin
  Result := Default(TVersionDelProyecto);
  if EffectiveProperty(AXml, ETIQUETAS_DE_VERSION[0], APlat, ACfg) <> '' then
    for var I := 0 to 3 do
    begin
      var V := EffectiveProperty(AXml, ETIQUETAS_DE_VERSION[I], APlat, ACfg);
      Result.Numeros := Result.Numeros + IfThen(I > 0, '.') + (if V <> '' then V else '0');
    end;
  // la clave FileVersion de ese build, en su VerInfo_Keys efectivo
  var Clave: string;
  if ClaveDeVersionDelBuild(AXml, 'FileVersion', APlat, ACfg, Clave) then
    Result.Clave := PrefijoDeVersion(Clave);
  Result.Incluida := EsVerdadDeMsbuild(EffectiveProperty(AXml, 'VerInfo_IncludeVerInfo', APlat, ACfg));
  // y las que llevan los otros builds: cada FileVersion escrita en el fichero
  for var C in ClavesDeVersion(AXml) do
    if SameText(C.Nombre, 'FileVersion') and (Numerico(AXml, C) > 0) then
    begin
      var V := Copy(AXml, C.Ini, Numerico(AXml, C));
      if (V <> Result.Clave) and not MatchStr(V, Result.Otras) then
        Result.Otras := Result.Otras + [V];
    end;
end;

{ msbuild cuenta la version (VerInfo_AutoIncVersion, su tarea IncrementBuildNumber) en el grupo de la configuracion y la
  plataforma que compila, y el binario la saca de la clave FileVersion del VerInfo_Keys de ese grupo. Sin las dos claves
  empieza en 1, y la version baja; con solo VerInfo_Build sube el contador y el binario sale siempre igual (medido en el
  binario: el aviso de las candidatas r1 a r3 de la 1.39 mandaba poner solo esa). Escribe la que falte, o las dos, en el
  grupo de APlat/ACfg, como las dejan msbuild y los proyectos reales (12 de 13), desde la version que lleva ese build, o
  desde su VerInfo_Build si ya tenia uno. Contesta desde cual cuenta; '' = nada que poner: el grupo ya lleva las dos, o
  ese build no tiene una FileVersion de cuatro numeros (Android, iOS) }
function SiembraLaCuenta(var AXml: string; const APlat, ACfg: string): string;
var
  Nuevo, SuBuild, SusClaves: string;
  Falta: TFaltaDeGrupo;
begin
  Result := '';
  var Partes := VersionDelProyecto(AXml, APlat, ACfg).Clave.Split(['.']);
  if Length(Partes) <> 4 then
    Exit;
  // lo que ya lleva ESE grupo (quitarlo de una copia dice lo que habia, y no crea el grupo). Solo lo que le falta: con
  // sus claves y sin contador, la forma del proyecto del informe, se daba por hecho y la version bajaba (segundo lector
  // de la r5)
  Nuevo := AXml;
  if not PonPropiedadDelBuild(Nuevo, ETIQUETAS_DE_VERSION[3], '', APlat, ACfg, True, SuBuild, Falta) or
     not PonPropiedadDelBuild(Nuevo, 'VerInfo_Keys', '', APlat, ACfg, True, SusClaves, Falta) then
    Exit;
  var ConContador := StrToIntDef(SuBuild, -1) >= 0;
  if ConContador and (SusClaves <> '') then
    Exit;
  if ConContador then
    Partes[3] := SuBuild;
  Nuevo := AXml;
  if not ConContador and
     not PonPropiedadDelBuild(Nuevo, ETIQUETAS_DE_VERSION[3], Partes[3], APlat, ACfg, False, SuBuild, Falta) then
    Exit;
  if SusClaves = '' then
  begin
    var Claves := EffectiveProperty(AXml, 'VerInfo_Keys', APlat, ACfg).Split([';']);
    for var I := 0 to High(Claves) do
    begin
      var Igual := Pos('=', Claves[I]);
      if (Igual > 1) and SameText(Copy(Claves[I], 1, Igual - 1).Trim, 'FileVersion') then
        Claves[I] := Copy(Claves[I], 1, Igual) + string.Join('.', Partes);
    end;
    if not PonPropiedadDelBuild(Nuevo, 'VerInfo_Keys', string.Join(';', Claves), APlat, ACfg, False, SusClaves, Falta) then
      Exit;
  end;
  AXml := Nuevo;
  Result := string.Join('.', Partes);
end;

function ViewConfig(const ADproj, ASection: string): string;
var
  Info: TDprojInfo;
  Return: TJSONObject;
  Cfgs, Plats, Remotos: TJSONArray;
  C, Reason: string;
  P: TDprojPlatform;
  Obj: TJSONObject;
  Sec, Xml: string;
  Rad: TRadStudioInfo;
  RadVisto: Boolean;

  { Con que SDK y que PAServer compila y despliega ESA plataforma, y de donde
    sale cada cosa. Faltaba: view ensenaba el default del IDE y los perfiles
    globales, y el agente tenia que deducir lo que el proyecto fija (prueba
    de campo de hermes, 2026-09-21). Inversa de set-sdk / set-profile. }
  procedure PonDestino(AObj: TJSONObject; const APlat: string);
  var
    V, Cfg: string;
  begin
    if Xml = '' then
      Xml := LeeTexto(ADproj, [ltJaula]);
    if not RadVisto then
    begin
      Rad := DiscoverRadStudio;
      RadVisto := True;
    end;
    // lo que lee el build por defecto de esa plataforma (la config que el
    // proyecto compila por defecto), con el lector del build
    Cfg := InfoDeDproj(Xml).ConfigPorDefecto;
    // el SDK que declara el proyecto, con el nombre que manda el build: el de la lista del IDE
    // que elige EL elector (SdkDelIde), y si no hay tal, dicho - el build lo niega, tambien en
    // una de Windows (BUILD-020; 5L9 de la revision de la 1.35, LC5 de la 1.38: salia el texto del
    // .dproj como si valiera, y de una de Windows nada). Sin declarar, solo de las que no se
    // compilan aqui (una de Windows no tiene; el perfil si, abajo: tambien despliega por PAServer)
    // valores CORTOS (project | ide-default | none): cinco destinos con la explicacion repetida
    // en cada uno hacian del resumen un tocho; va UNA vez, en remoteTargetsNote
    V := EffectiveProperty(Xml, 'PlatformSDK', APlat, Cfg);
    if V <> '' then
    begin
      var Suyo := SdkDelIde(Rad.Version, APlat, V);
      AObj.AddPair('sdk', (if Suyo <> '' then Suyo else V));
      AObj.AddPair('sdkSource', (if Suyo <> '' then 'project' else 'project-not-installed'));
    end
    else if not IsLocalPlatform(APlat) then
    begin
      var EsElDelIde: Boolean;
      V := SdkQueTomaElBuild(Rad.Version, APlat, EsElDelIde);
      AObj.AddPair('sdk', V);
      if EsElDelIde then
        AObj.AddPair('sdkSource', 'ide-default')
      else if V <> '' then
        AObj.AddPair('sdkSource', 'installed')
      else
        AObj.AddPair('sdkSource', 'none');
    end;
    // el PAServer solo existe en las plataformas que despliegan por el:
    // Android va por adb y no tiene perfil que fijar
    if SistemaDelPAServer(APlat) = spDesconocido then
      Exit;
    // el del proyecto (el que lee msbuild), o el que el IDE tiene para la
    // plataforma: UNO para todos sus proyectos, el que ensena su Project
    // Manager (decia none teniendolo; medido en el IDE con David, 24-oct-2026)
    V := EffectiveProperty(Xml, 'Profile', APlat, Cfg);
    if V <> '' then
    begin
      AObj.AddPair('profile', V);
      AObj.AddPair('profileSource', 'project');
    end
    else
    begin
      V := PerfilPorDefectoDelIde(Rad.Version, APlat);
      AObj.AddPair('profile', V);
      if V <> '' then
        AObj.AddPair('profileSource', 'ide-default')
      else
        AObj.AddPair('profileSource', 'none');
    end;
  end;

begin
  Xml := '';
  RadVisto := False;
  Sec := SinMayusculas(ASection.Trim);
  if Sec = '' then
    Sec := CFG_SECTION_POR_DEFECTO;
  if not MatchText(Sec, ['summary', 'platforms', 'searchpaths', 'deploy',
    'units', 'all']) then
    Exit(MsgText(SR_CFG_SECTION_DEBE_SER_SUMMARY));
  // A bare .dpr with no .dproj beside it: the units CAN be read (they are in
  // the .dpr itself) but the framework, the platforms and the configurations
  // cannot - they live in the .dproj. Answering with all of them empty plus
  // a cheerful crossPlatform "yes" was an answer shaped like knowledge that
  // was not (field round 8). Say what is readable, and say what is not.
  // (su .dpk, un paquete sin .dproj, igual: se leia como un .dproj; octava
  // pasada de Fable)
  if EsFuentePrincipal(ADproj) then
  begin
    Return := TJSONObject.Create;
    try
      Return.AddPair('project', ADproj);
      Return.AddPair('hasDproj', TJSONBool.Create(False));
      AddUnitsView(ADproj, Return);
      Return.AddPair('note', MsgText(SN_CONFIG_DPR_ONLY));
      Exit(Return.ToJSON);
    finally
      Return.Free;
    end;
  end;
  Info := ReadDproj(ADproj);
  // si declara alguna plataforma remota: las notas de SDK y destinos son de esas
  var HayRemotas := False;
  for P in Info.Platforms do
    if not IsLocalPlatform(P.Name) then
      HayRemotas := True;
  Return := TJSONObject.Create;
  try
    Return.AddPair('project', ADproj);
    if (Sec = 'summary') or (Sec = 'all') then
    begin
      Return.AddPair('frameworkType', Info.FrameworkType);
      Return.AddPair('appType', Info.AppType);
      if SameText(Info.FrameworkType, FRAMEWORK_TYPE_VCL) then
        Return.AddPair('crossPlatform', MsgText(SF_CFG_NO_VCL_WINDOWS_ONLY))
      else
        Return.AddPair('crossPlatform', MsgText(SF_CFG_YES_FMX_CONSOLE_TARGET));
      // la version: la del binario es la de la clave FileVersion; si los numeros
      // dicen otra cosa, se dice (es lo que descuadra subirla a mano)
      if Xml = '' then
        Xml := LeeTexto(ADproj, [ltJaula]);
      var Ver := VersionDelProyecto(Xml, Info.PlataformaPorDefecto, Info.ConfigPorDefecto);
      if Ver.Clave <> '' then
        Return.AddPair('version', Ver.Clave)
      else if Ver.Numeros <> '' then
        Return.AddPair('version', Ver.Numeros);
      if (Ver.Clave <> '') and (Ver.Numeros <> '') and (Ver.Numeros <> Ver.Clave) then
        Return.AddPair('versionMismatch', MsgFmt(SF_CFG_EN_NUMEROS_Y_CLAVES_FMT, [Ver.Numeros, Ver.Clave]));
      if (Ver.Clave <> '') or (Ver.Numeros <> '') then
        Return.AddPair('versionIncluded', TJSONBool.Create(Ver.Incluida));
      if Length(Ver.Otras) > 0 then
        Return.AddPair('versionElsewhere', MsgFmt(SF_CFG_VERSION_EN_OTROS_FMT, [string.Join(', ', Ver.Otras)]));
    end;
    if (Sec = 'summary') or (Sec = 'all') or (Sec = 'platforms') then
    begin
      Cfgs := TJSONArray.Create;
      Return.AddPair('configurations', Cfgs);
      for C in Info.Configs do
        Cfgs.Add(C);
      // la que delphi_build y delphi_test compilan sin platform=, con el MISMO
      // lector: no habia forma de saberla sin compilar (Hermes, validacion de
      // la 1.16.0); y la configuracion, igual (set-active las cambia)
      Return.AddPair('defaultPlatform', Info.PlataformaPorDefecto);
      Return.AddPair('defaultConfig', Info.ConfigPorDefecto);
    end;
    if (Sec = 'all') or (Sec = 'platforms') then
    begin
      Plats := TJSONArray.Create;
      Return.AddPair('platforms', Plats);
      for P in Info.Platforms do
      begin
        Obj := TJSONObject.Create;
        Plats.AddElement(Obj);
        Obj.AddPair('name', P.Name);
        Obj.AddPair('enabled', TJSONBool.Create(P.Enabled));
        Obj.AddPair('canTarget', TJSONBool.Create(Info.CanTarget(P.Name, Reason)));
        if not Info.CanTarget(P.Name, Reason) then
          Obj.AddPair('reason', Reason);
        // One flag asked two questions and small models heard "a Build
        // needs a profile" (hermes' blind eval, 2026-08-26): building for a
        // remote platform is LOCAL against the SDK; the profile is only for
        // shipping. Two names, two questions.
        Obj.AddPair('needsSDKForBuild', TJSONBool.Create(not IsLocalPlatform(P.Name)));
        Obj.AddPair('needsProfileForDeploy', TJSONBool.Create(PlatformNeedsProfile(P.Name)));
        // tambien las de Windows: su perfil (set-profile lo fija desde la 1.30)
        PonDestino(Obj, P.Name);
      end;
      // la nota de los destinos remotos, solo si hay alguno (un VCL de Windows
      // la llevaba sin ninguno: Hermes, 10-nov-2026)
      if HayRemotas then
        Return.AddPair('remoteTargetsNote', MsgText(SN_CONFIG_REMOTE_NOTE));
    end
    else if Sec = 'summary' then
    begin
      // enabled platforms by name; state and reasons are one section= away
      Plats := TJSONArray.Create;
      Return.AddPair('platformsEnabled', Plats);
      var Disabled := 0;
      for P in Info.Platforms do
        if P.Enabled then
          Plats.Add(P.Name)
        else
          Inc(Disabled);
      if Disabled > 0 then
        Return.AddPair('platformsDisabled', TJSONNumber.Create(Disabled));
      // las remotas ACTIVAS, con su SDK y su PAServer: es lo que decide con
      // que se compila y a donde se despliega, y no estaba en ningun sitio
      Remotos := TJSONArray.Create;
      Return.AddPair('remoteTargets', Remotos);
      for P in Info.Platforms do
        if P.Enabled and not IsLocalPlatform(P.Name) then
        begin
          Obj := TJSONObject.Create;
          Remotos.AddElement(Obj);
          Obj.AddPair('platform', P.Name);
          PonDestino(Obj, P.Name);
        end;
      if Remotos.Count > 0 then
        Return.AddPair('remoteTargetsNote', MsgText(SN_CONFIG_REMOTE_NOTE));
    end;
    if (Sec = 'all') or (Sec = 'searchpaths') then
      AddSearchPathsView(LeeTexto(ADproj, [ltJaula]), Return);
    if (Sec = 'all') or (Sec = 'deploy') then
      AddDeployFilesView(ADproj, Return);
    if (Sec = 'all') or (Sec = 'units') then
      AddUnitsView(ADproj, Return);
    if Sec = 'summary' then
    begin
      // Counts only - the detail of each area is one section= away. The old
      // all-in-one view measured 11.7k chars on a real project (hermes,
      // release audit 2026-08-26): it drowned small models before they had
      // done anything with it.
      var Tmp := TJSONObject.Create;
      try
        AddSearchPathsView(LeeTexto(ADproj, [ltJaula]), Tmp);
        AddDeployFilesView(ADproj, Tmp);
        AddUnitsView(ADproj, Tmp);
        var Counts := TJSONObject.Create;
        Return.AddPair('counts', Counts);
        var N := 0;
        var SPObj := Tmp.GetValue('searchPaths');
        if SPObj is TJSONObject then
          for var Pair in TJSONObject(SPObj) do
            if Pair.JsonValue is TJSONArray then
              N := N + TJSONArray(Pair.JsonValue).Count;
        Counts.AddPair('searchPaths', TJSONNumber.Create(N));
        N := 0;
        var DFObj := Tmp.GetValue('deployFiles');
        if DFObj is TJSONObject then
          for var Pair in TJSONObject(DFObj) do
            if Pair.JsonValue is TJSONArray then
              N := N + TJSONArray(Pair.JsonValue).Count;
        Counts.AddPair('deployFiles', TJSONNumber.Create(N));
        N := 0;
        var UArr := Tmp.GetValue('units');
        if UArr is TJSONArray then
          N := TJSONArray(UArr).Count;
        Counts.AddPair('units', TJSONNumber.Create(N));
      finally
        Tmp.Free;
      end;
      Return.AddPair('sections', MsgText(SN_CONFIG_SECTIONS));
    end;
    // como se compila; lo del SDK y el perfil, solo si el proyecto declara una
    // plataforma remota (CFG-073 hablaba de Linux, Android y macOS a un VCL de
    // Windows: Hermes, 10-nov-2026)
    if (Sec = 'summary') or (Sec = 'all') or (Sec = 'platforms') then
      Return.AddPair('note', MsgText(SN_CFG_BUILD_DELPHI_BUILD_PROJECT) +
        IfThen(HayRemotas, MsgText(SF_CFG_BUILD_REMOTAS)));
    Result := Return.ToJSON;
  finally
    Return.Free;
  end;
end;

{ LA plataforma de un comando de config: un nombre de Delphi (CanonicalPlatform,
  la lista blanca que cierra la inyeccion de XML en el .dproj) o LA negativa
  de toda tool (NegativaDePlataforma): eran cuatro textos para el mismo hecho
  segun el comando, y un quinto en el build (K2 de A14, 1.23). Quien ESCRIBE para
  una plataforma pregunta ademas al juez del build si el proyecto la declara
  (PlataformaNoDeclarada): add-searchpath, set-sdk, set-profile y
  add-deployfile escribian para una que el proyecto no declara, y set-sdk
  contestaba "The project will compile Linux64" en un proyecto solo de
  Windows (K1, medido el 23-oct-2026). Una declarada y desactivada vale para
  configurarla (ADesactivadaVale); quitar lo escrito no lo pregunta. }
function PlataformaDelComando(const ARaw: string; out APlataforma: string): string;
begin
  // por LA pregunta de toda tool (Lsp.Dproj.PlataformaPedida: C7 de la 1.35)
  Result := PlataformaPedida(ARaw, APlataforma);
end;

function AddPlatform(const ADproj, ARawPlatform: string): string;
var
  Info: TDprojInfo;
  Reason, Enc, Xml, Indent, APlatform: string;
  P: TDprojPlatform;
  Bloque: TTramoXml;
begin
  if ARawPlatform.Trim = '' then
    Exit(MsgText(SR_CFG_ADD_PLATFORM_NECESITA_PLATFORM));
  // WHITELIST: a platform name is a fixed, known token. Rejecting anything
  // else makes it impossible to inject XML into the .dproj through this
  // parameter (measured RCE via a crafted <Import> - field round 5, R5-B).
  Result := PlataformaDelComando(ARawPlatform, APlatform);
  if Result <> '' then
    Exit;
  Info := ReadDproj(ADproj);
  if Info.FrameworkType = '' then
    Exit(MsgText(SR_CFG_PUEDO_LEER_FRAMEWORK_DPROJ));
  if not Info.CanTarget(APlatform, Reason) then
    Exit(MsgEnvuelve(SR_RECHAZADO_FMT, Reason));
  for P in Info.Platforms do
    if SameText(P.Name, APlatform) then
    begin
      if P.Enabled then
        Exit(MsgFmt(SN_CFG_PLATAFORMA_ESTA_HABILITADA_PROYECTO_FMT, [APlatform, APlatform]));
      Break;
    end;

  Xml := PatchLoadText(ADproj, Enc);
  // Enable an existing-but-disabled platform: flip its value to True, en su
  // sitio (EL lector del bloque: era un Pos de '<Platform value="X">' con las
  // comillas dobles y el value el primero)
  for var D in PlataformasDelBloque(Xml) do
    if SameText(D.Nombre, APlatform) then
    begin
      Xml := Copy(Xml, 1, D.Tramo.Ini - 1) + 'True' + Copy(Xml, D.Tramo.Fin, MaxInt);
      PatchSaveConSuSalto(ADproj, Xml, Enc);
      Exit(MsgFmt(SN_CFG_HABILITADA_PLATAFORMA_ESTABA_DECLARAD_FMT, [APlatform]));
    end;

  // Insert a new <Platform value="X">True</Platform> before </Platforms>,
  // copying the indentation of the existing entries.
  if not BloqueDePlataformas(Xml, Bloque) then
    Exit(MsgText(SR_CFG_NO_ENCUENTRO_BLOQUE_PLATFORMS));
  // la sangria (solo el blanco) de la linea de </Platforms>, y la entrada
  // nueva JUSTO delante de </Platforms>. Con </Platforms> lo primero de su
  // linea (lo normal) sale igual que antes; con otra etiqueta delante en esa
  // linea (un .dproj editado a mano) se copiaba esa etiqueta como sangria y
  // la entrada nueva podia quedar fuera del bloque (revisor de la 1.15.0)
  Indent := SangriaDeLaLineaEn(Xml, Bloque.Fin);
  Xml := Copy(Xml, 1, Bloque.Fin - 1) + '    ' +
    XmlPlataformaDelBloque(APlatform, True) + sLineBreak + Indent +
    Copy(Xml, Bloque.Fin, MaxInt);
  PatchSaveConSuSalto(ADproj, Xml, Enc);
  Result := MsgFmt(SK_CFG_ANADIDA_PLATAFORMA_DPROJ_FMT, [APlatform, APlatform]);
end;

{ Disable a platform (flip its <Platform value="X">True</Platform> to False).
  Reversible and non-destructive - the safe inverse of add-platform. }
function RemovePlatform(const ADproj, ARawPlatform: string): string;
var
  Enc, Xml, APlatform: string;
  Plats: TArray<TPlataformaDelBloque>;
  Activas: Integer;
begin
  Result := PlataformaDelComando(ARawPlatform, APlatform);
  if Result <> '' then
    Exit;
  Xml := PatchLoadText(ADproj, Enc);
  // EL lector del bloque, el de ReadDproj y add-platform: eran un Pos de
  // '<Platform value="X">' y una regex para contar las activas
  Plats := PlataformasDelBloque(Xml);
  Activas := 0;
  for var D in Plats do
    if D.Activa then
      Inc(Activas);
  for var D in Plats do
    if SameText(D.Nombre, APlatform) then
    begin
      // Idempotence, like add-platform already had: repeating the call used to
      // answer "DESHABILITADA" again and take a backup of a no-op, filling the
      // trash with identical copies of an unchanged .dproj (field round 8).
      if not D.Activa then
        Exit(MsgFmt(SN_CONFIG_PLAT_ALREADY_FMT, [APlatform]));
      // ...and never leave a project with nothing to build for. Three calls in a
      // row used to disable every platform, and the next delphi_build compiled
      // anyway without a word, so nothing ever pointed back here.
      if Activas <= 1 then
        Exit(MsgFmt(SR_CONFIG_PLAT_LAST_FMT, [APlatform]));
      Xml := Copy(Xml, 1, D.Tramo.Ini - 1) + 'False' + Copy(Xml, D.Tramo.Fin, MaxInt);
      PatchSaveConSuSalto(ADproj, Xml, Enc); // backs up the .dproj to __delphi-patch first
      Exit(MsgFmt(SN_CFG_DESHABILITADA_PLATAFORMA_QUEDA_DECLAR_FMT, [APlatform]));
    end;
  Result := MsgFmt(SN_CFG_PLATAFORMA_ESTA_DECLARADA_PROYECTO_FMT, [APlatform]);
end;

{ ValidOutputFolder (la regla de "carpeta relativa al proyecto, apta para
  escribirse en un .dproj") vive ahora en Lsp.Dproj: delphi_create necesita
  la misma para sus subcarpetas, y una regla asi no se escribe dos veces. }
{ "valor in the group X" / "valor in a group with no condition": la pieza de
  LoQueHabia (set-output) y de DondeEsta (get-property). }
function ValorEnGrupo(const AValor, AGrupo: string): string;
var
  Valor: string;
begin
  Valor := IfThen(AValor = '', MsgText(SF_CFG_SIN_DEFINIR), AValor);
  if AGrupo.Trim = '' then
    Result := MsgFmt(SF_CFG_VALOR_EN_GRUPO_SIN_CONDICION_FMT, [Valor])
  else
    Result := MsgFmt(SF_CFG_VALOR_EN_GRUPO_FMT, [Valor, AGrupo]);
end;

{ El "before" de CFG-081: el valor que tenia; si estaba en mas de un grupo, o
  en uno que no es el base, cada uno con su grupo - una config con su propia
  carpeta que set-output ha reescrito se dice, no se calla. }
function LoQueHabia(const ACambios: TArray<TValorReescrito>): string;
var
  Trozos: TArray<string>;
begin
  if Length(ACambios) = 0 then
    Exit(MsgText(SF_CFG_SIN_DEFINIR));
  if (Length(ACambios) = 1) and ACambios[0].EnBase and (ACambios[0].Antes <> '') then
    Exit(ACambios[0].Antes);
  Trozos := [];
  for var C in ACambios do
    Trozos := Trozos + [ValorEnGrupo(C.Antes, C.Grupo)];
  Result := string.Join('; ', Trozos);
end;

{ La palabra que devuelve un valor a lo de por defecto (quita el SDK o el
  perfil fijados, la carpeta de salida propia): none, default o reset, LAS
  mismas en los tres comandos. Eran none/default en set-sdk y set-profile y
  default/reset en set-output (S31, A37 de la 1.23). }
function EsPalabraQueQuita(const S: string): Boolean;
begin
  Result := MatchText(S.Trim, ['none', 'default', 'reset']);
end;

{ Put every build artifact of the project under one folder (default Compiled),
  matching the common RAD Studio convention:
    DCC_ExeOutput = .\<folder>\$(Platform)\$(Config)
    DCC_DcuOutput = .\<folder>\Dcu\$(Platform)\$(Config)
  in the base PropertyGroup AND in every group that sets its own
  (FijaPropiedadParaTodos); the .dproj is backed up. }
function SetOutput(const ADproj, ARawFolder: string): string;
var
  Enc, Xml, Clean, ExeInner, DcuInner: string;
  Exes, Dcus, Otras: TArray<TValorReescrito>;
  Restore: Boolean;
begin
  Restore := EsPalabraQueQuita(ARawFolder);
  if Restore then
  begin
    Clean := MsgText(SF_CFG_RAD_STUDIO_DEFAULT);
    ExeInner := IDE_OUTPUT_DEFAULT; // lo que escribe el IDE en un proyecto nuevo (un literal, Lsp.Dproj)
    DcuInner := SALIDA_DCU_POR_DEFECTO; // la de la casa, la de delphi_create (no la del IDE: Lsp.Dproj)
  end
  else
  begin
    if ARawFolder.Trim = '' then
      Clean := 'Compiled' // sensible default
    else if not ValidOutputFolder(ARawFolder, Clean) then
      // NOT echoing what was sent: whatever comes back goes through the
        // drive mask, so writing C:\Temp\Salida got answered about
        // "srvc:\Temp\Salida" and read like a different error entirely
        // (field round 8). Say the RULE instead of the value.
      Exit(MsgText(SR_CONFIG_OUTPUT_INVALID));
    ExeInner := '.\' + Clean + '\$(Platform)\$(Config)';
    DcuInner := '.\' + Clean + '\Dcu\$(Platform)\$(Config)';
  end;

  Xml := PatchLoadText(ADproj, Enc);
  // TODAS las que haya, en el grupo que sea: una config con su propia carpeta
  // se quedaba con ella y la respuesta decia lo contrario (D4, 1.20.1). La
  // Dcu primero: cada una que falte se escribe al principio del grupo base, y
  // asi la Exe queda delante, como antes. Si una falla no se guarda nada.
  if not FijaPropiedadParaTodos(Xml, 'DCC_DcuOutput', DcuInner, Dcus) or
     not FijaPropiedadParaTodos(Xml, 'DCC_ExeOutput', ExeInner, Exes) then
    Exit(MsgText(SR_CFG_NO_ENCUENTRO_PROPERTYGROUP_BASE));
  // el .bpl y el .dcp de un paquete van a SUS carpetas si el proyecto las declara (las plantillas de la
  // casa si); se quedaban en la de antes contestando que los binarios se habian movido (C4 de
  // cierre-1-37-0, medido). Sin declarar no se anaden: el build les da la del exe
  var DePaquete := '';
  for var Prop in TArray<string>.Create('DCC_BplOutput', 'DCC_DcpOutput') do
    if Length(TramosDeEtiqueta(Xml, Prop)) > 0 then
    begin
      if not FijaPropiedadParaTodos(Xml, Prop, ExeInner, Otras) then
        Exit(MsgText(SR_CFG_NO_ENCUENTRO_PROPERTYGROUP_BASE));
      DePaquete := DePaquete + sLineBreak + MsgFmt(SF_CFG_SALIDA_DE_PAQUETE_FMT, [Prop, ExeInner, LoQueHabia(Otras)]);
    end;

  PatchSaveConSuSalto(ADproj, Xml, Enc); // backs up the .dproj to __delphi-patch first
  Result := MsgFmt(SN_CFG_SALIDA_BINARIOS_FIJADA_AHORA_FMT,
    [Clean, sLineBreak, ExeInner, LoQueHabia(Exes),
     sLineBreak, DcuInner, LoQueHabia(Dcus) + DePaquete, sLineBreak]);
end;

{ ---- unit search paths ---------------------------------------------------
  The IDE's Project Options > Search path, per platform. Field 2026-08-21: a
  real FMX app (41 units) built for Linux64 except ONE unit - the installed
  component's folder was registered in the IDE's library path for Win/Android
  only, and a platform added to a project inherits no search path from the
  others. The .dproj had NO DCC_UnitSearchPath and NO Base_Linux64 groups at
  all (add-platform only touches <Platforms>), so the edit must create the
  platform's property groups exactly as the IDE lays them out:

    <PropertyGroup Condition="('$(Platform)'=='X' and '$(Base)'=='true') or '$(Base_X)'!=''">
        <Base_X>true</Base_X>   <CfgParent>Base</CfgParent>   <Base>true</Base>
    </PropertyGroup>                                 (the DEFINER, after its siblings)
    <PropertyGroup Condition="'$(Base_X)'!=''">
        <DCC_UnitSearchPath>path;$(DCC_UnitSearchPath)</DCC_UnitSearchPath>
    </PropertyGroup>                                 (the VALUES, after the Base values)

  MSBuild evaluates property groups in order, which is why the definer sits
  before the values and the values after the base values (so the macro
  $(DCC_UnitSearchPath) picks up the base list). Paths are vetted like any
  read: they must resolve (macros expanded with the IDE's own environment
  table) inside the workspace roots or the read-only library zone, and exist. }

{ Las Condition de los grupos (GroupCondition, DefinerCondition), el grupo de
  un build (GrupoDelBuild; AseguraGrupoDelBuild lo crea con su definidor como
  lo crea el IDE si falta) y EL escritor de una propiedad de un build
  (PonPropiedadDelBuild) viven en Lsp.Dproj: EL analisis del .dproj, el mismo
  que lee el build. Aqui eran un buscador del grupo letra a letra y otro de
  la etiqueta exacta (D4 de la auditoria de la 1.20.1), y luego
  EnsurePlatformGroups (solo plataforma) y PonPropiedadDePlataforma (set-sdk /
  set-profile), con add-searchpath eligiendo el grupo por su cuenta; en un
  grupo de configuracion no escribia nadie (unificacion de la 1.22.0). }

{ La pareja de un build con nombre ("Win64 Debug"; una mitad sola, ella):
  UN compositor, el de las respuestas y el de la vista de los search paths. }
function ParejaDelBuild(const APlatform, AConfig: string): string;
begin
  Result := (APlatform + ' ' + AConfig).Trim;
end;

{ El nombre de un build en las respuestas: la base, una plataforma, una
  configuracion o la pareja. }
function NombreDelBuild(const APlatform, AConfig: string): string;
begin
  if (APlatform = '') and (AConfig = '') then
    Result := MsgText(SF_CFG_TODAS_PLATAFORMAS_BASE)
  else if AConfig = '' then
    Result := APlatform
  else if APlatform = '' then
    Result := MsgFmt(SF_CFG_BUILD_CONFIG_FMT, [AConfig])
  else
    Result := ParejaDelBuild(APlatform, AConfig);
end;

{ La negativa de un build sin grupo de valores (AseguraGrupoDelBuild), con
  lo que le falta. }
function MensajeDeFalta(AFalta: TFaltaDeGrupo; const AXml, APlatform, AConfig, ATag: string): string;
begin
  case AFalta of
    fgConfigNoDeclarada:
      Result := MsgFmt(SR_TEST_CONFIG_FMT,
        [AConfig, ONinguno(string.Join(', ', InfoDeDproj(AXml).Compilables))]);
    fgSinDefinidor:
      Result := MsgFmt(SR_CFG_SIN_DEFINIDOR_FMT, [NombreDelBuild(APlatform, AConfig)]);
    fgSinGrupoBase:
      Result := MsgText(SR_CFG_NO_ENCUENTRO_PROPERTYGROUP_BASE);
    fgInconsistente:
      Result := MsgFmt(SR_CFG_QUEDO_INCONSISTENTE_FMT, [ATag]);
    fgClaveInvalida:
      Result := MsgFmt(SR_CFG_CLAVE_INVALIDA_FMT, [ClaveDelBuild(AXml, AConfig), AConfig]);
  else
    Result := '';
  end;
end;

{ Las rutas de una lista ESCRITA en el .dproj (con sus entidades: el ';' de
  un &amp; no separa), sin blancos ni vacias. Cada una sigue escrita:
  XmlUnescape da su valor. }
function SplitPaths(const AList: string): TArray<string>;
begin
  Result := Recortados(TrozosEscritos(AList));
end;

{ Los caracteres que no caben en una ruta de delphi_config: los de control,
  el ';' (separa listas) y < > " | &, los de una linea de ordenes. Eran
  tres copias del mismo veto (search path, fichero desplegado y su
  carpeta remota). Un & en una ruta que SOLO acaba en el XML del .dproj
  (un search path) ya no rompe nada desde que el escritor escapa
  (XmlElemento): ahi se admite, y una carpeta R&D se puede anadir. Lo que
  VIAJA al destino (el fichero desplegado y su carpeta remota) lo sigue
  vetando: ese camino hasta PAServer no esta medido (David, 26-sep-2026). }
function CaracterVetado(const ARaw: string; AAdmiteAmpersand: Boolean;
  const AMas: TSysCharSet = []): Boolean;
var
  C: Char;
begin
  Result := False;
  for C in ARaw do
    if (Ord(C) < 32) or CharInSet(C, ['<', '>', '"', ';', '|'] + AMas) or
       ((C = '&') and not AAdmiteAmpersand) then
      Exit(True);
end;

const
  // lo que cabe en el TEXTO de una ruta de delphi_config, tal como la escribe el
  // agente (con sus macros sin expandir): una ruta del proyecto o un fichero
  // desplegado, y la carpeta remota del destino
  TEXTO_MAX_DE_RUTA = 400;
  TEXTO_MAX_DE_CARPETA_REMOTA = 200;

{ EL juez del texto de una ruta de delphi_config: su largo y sus caracteres
  (CaracterVetado). Eran tres copias del par -search path, fichero desplegado
  y su carpeta remota-, cada una con su tope escrito a mano (B21 de la 1.29). }
function TextoDeRutaVetado(const ARaw: string; AMax: Integer; AAdmiteAmpersand: Boolean;
  const AMas: TSysCharSet = []): Boolean;
begin
  Result := (Length(ARaw) > AMax) or CaracterVetado(ARaw, AAdmiteAmpersand, AMas);
end;

{ Una ruta que el agente da en "path" RELATIVA a la carpeta del proyecto, o
  completa: su forma completa en AFull, o la negativa (AEco es lo que el
  agente escribio, para el texto). Estaba escrita a mano tres veces -search
  path, add-deployfile, remove-deployfile- con TPath.IsPathRooted, que da por
  completas "\x", "/x" y "C:x" y las resolvia contra la unidad del PROCESO:
  ni la carpeta del proyecto ni una que el agente nombrase (CFG-109). }
function RutaEnLaCarpeta(const ACarpeta, AValor, AEco: string;
  out AFull: string): string;
var
  P: string;
begin
  AFull := '';
  Result := '';
  P := AValor.Trim;
  // lo que el agente escribe a medias se le niega con su motivo (escrito
  // asi, el build lo leeria desde la unidad del proyecto, no desde la que
  // el agente cree); lo demas, por EL resolutor desde la carpeta
  if EsRutaAMedias(P) then
    Exit(MsgFmt(SR_CONFIG_PATH_A_MEDIAS_FMT, [AEco.Trim]));
  AFull := RutaDesde(ACarpeta, P);
  if AFull = '' then
    Exit(MsgFmt(SR_CONFIG_PATH_MACRO_FMT, [AEco.Trim]));
end;

{ Una ruta que ENTRA en el proyecto o en el grupo (add-unit, add-project,
  add-deployfile): el juez de su texto (TextoDeRutaVetado: un ';' son dos
  items para msbuild) y despues EL resolutor desde la carpeta
  (RutaEnLaCarpeta). add-unit y add-project iban al resolutor sin el juez y
  escribian <DCCReference Include="..\x;y\U.pas"/> (K8 del cierre de la
  1.31, medido en produccion). Lo que se QUITA (remove-unit, remove-project,
  remove-deployfile) no pasa por aqui: la entrada se quita tal como esta
  listada, con un ';' tambien. AAdmiteAmpersand: lo que solo acaba en el
  proyecto lo admite (el escritor escapa); lo que viaja al destino, no. }
function RutaQueEntra(const ACarpeta, ARaw: string; AAdmiteAmpersand: Boolean;
  out AFull: string): string;
begin
  AFull := '';
  if TextoDeRutaVetado(ARaw, TEXTO_MAX_DE_RUTA, AAdmiteAmpersand) then
    Exit(MsgText(SR_CONFIG_PATH_CHARS));
  Result := RutaEnLaCarpeta(ACarpeta, ARaw, ARaw, AFull);
end;

{ EL sitio donde add-searchpath pone una ruta en el grupo G: el DCC_UnitSearchPath
  que ya hay -el escritor antepone la ruta DENTRO de su valor (Tramo.Ini); la sonda
  de la puerta pone un elemento igual JUSTO DELANTE (Tramo.Abre), para leer lo que
  msbuild fija en ese punto- o ninguno (al final del grupo, AnadeAlGrupo). UNA
  funcion para que el escritor (AddSearchPath) y la sonda (SearchPathDenied) no se
  separen en donde va la ruta. }
function TramoDeSearchPath(const AXml: string; const AGrupo: TGrupoXml; out ATramo: TTramoXml): Boolean;
var
  Tramos: TArray<TTramoXml>;
begin
  Tramos := TramosEnGrupo(AXml, 'DCC_UnitSearchPath', AGrupo);
  Result := Length(Tramos) > 0;
  if Result then
    ATramo := Tramos[0];
end;

{ Vets a search path the way every read is vetted: expand the macros with
  THE build's table (MacrosDelProyecto), resolve relative to the project,
  then the read jail (roots + library zone) and existence. $(Platform) and
  $(Config) are those of EVERY build the path applies to - APlat, or every
  platform the project compiles, by every configuration it compiles: the
  jail holds for all of them and one of them has to exist (lib\$(Config) was
  CFG-017 even with lib\Debug there, and lib\$(Platform) without platform=;
  A2 de la 1.27). Returns '' when fine, else the refusal. AShow is the
  resolved path for messages (the first one that exists). }
function SearchPathDenied(const ADproj, APlat, ARaw: string; out AShow: string): string;
const
  SONDA = '__McpSondaRuta';
var
  Proyecto: TDprojInfo;
  Vars: TStringList;
  Plats, Cfgs, Rutas: TArray<string>;
  Expanded, Full, Xml, Enc, Mal, Resuelto: string;
  Elementos: TArray<TElementoXml>;
  Expandidos, Dudosos: TArray<string>;
  Veredictos: TArray<TVeredicto>;
  G: TGrupoXml;
  Falta: TFaltaDeGrupo;
  IdxSonda: Integer;
  TramoSP: TTramoXml;
begin
  AShow := '';
  if ARaw.Trim = '' then
    Exit(MsgText(SR_CONFIG_NEED_PATH));
  if TextoDeRutaVetado(ARaw, TEXTO_MAX_DE_RUTA, True) then
    Exit(MsgText(SR_CONFIG_PATH_CHARS));
  Plats := [''];
  Cfgs := [''];
  Rutas := nil;
  IdxSonda := -1;
  Vars := TStringList.Create;
  try
    if ARaw.Contains('$(') then
    begin
      // los builds a los que se aplica: la plataforma del comando, o las que
      // compila el proyecto (el grupo base), por cada configuracion que compila
      Proyecto := ReadDproj(ADproj);
      Proyecto.SusBuilds(Plats, Cfgs);
      if APlat <> '' then
        Plats := [APlat];
      // EL lector de la tabla del IDE/msbuild, la del build (V205; A2 de la 1.27)
      MacrosDelProyecto(DiscoverRadStudio, ADproj, '', '', Vars);
      // y lo que el .dproj define, por EL MISMO juez que la puerta y EN EL PUNTO
      // donde el build lo lee: se compone en memoria el .dproj tal como
      // add-searchpath lo va a escribir -una sonda con el valor crudo al FINAL del
      // grupo (AnadeAlGrupo, donde add pone el DCC_UnitSearchPath; el grupo lo
      // asegura AseguraGrupoDelBuild, el mismo de add)- y en
      // cada build se lee el Expandidos de ESA sonda (VeredictosDeElementos, la
      // funcion de H8). Asi $(MiLib) vale lo que msbuild fija en ESE punto (una
      // definicion de mas abajo vale '', no su valor final; punto 1), una propiedad
      // del .dproj gana a una variable de entorno pero no a una reservada (el Busca
      // de la puerta; punto 2) y es UNA evaluacion por build (punto 3). El entorno
      // del servidor sigue negado a proposito (A10 de la 1.27)
      Xml := PatchLoadText(ADproj, Enc);
      if AseguraGrupoDelBuild(Xml, APlat, '', G, Falta) then
      begin
        // donde add antepone la ruta: un elemento igual DELANTE del DCC_UnitSearchPath
        // que ya hay (su valor se lee en ese punto), o al final del grupo si no hay
        if TramoDeSearchPath(Xml, G, TramoSP) then
          Xml := Copy(Xml, 1, TramoSP.Abre - 1) + XmlElemento(SONDA, ARaw.Trim) + Copy(Xml, TramoSP.Abre, MaxInt)
        else
          AnadeAlGrupo(Xml, G, XmlElemento(SONDA, ARaw.Trim));
      end;
      Elementos := ElementosDe(Xml, Mal);
      for var I := 0 to High(Elementos) do
        if SameText(Elementos[I].Nombre, SONDA) then
        begin
          IdxSonda := I;
          Break;
        end;
    end;
    for var P in Plats do
      for var C in Cfgs do
      begin
        Vars.Values['Platform'] := P;
        Vars.Values['Config'] := C;
        // la sonda resuelta en su punto por EL juez de la puerta (las propiedades
        // del documento, como msbuild las fija ahi); el IDE/reservadas, despues
        Resuelto := ARaw.Trim;
        if IdxSonda >= 0 then
        begin
          Veredictos := VeredictosDeElementos(Xml, P, C, Elementos, [], [], Expandidos, Dudosos);
          Resuelto := Expandidos[IdxSonda];
        end;
        Expanded := ExpandeMacros(Resuelto, Vars.ToStringArray);
        if Expanded.Contains('$(') then
          Exit(MsgFmt(SR_CONFIG_PATH_MACRO_DESCONOCIDA_FMT, [ARaw.Trim]));
        // como msbuild, que expande y DESPUES desescapa (EL desescapador,
        // Lsp.Dproj): %2E%2E es .., y CFG-018 decia que no existia una carpeta que
        // el build si lee (Opus sobre la 1.22.2, w). La jaula, la existencia y los
        // caracteres, sobre lo que leera el build: un %3B es un ';' que parte la lista
        Expanded := DesescapaDeMsbuild(Expanded);
        if CaracterVetado(Expanded, True) then
          Exit(MsgText(SR_CONFIG_PATH_CHARS));
        Result := RutaEnLaCarpeta(TPath.GetDirectoryName(ADproj), Expanded, ARaw, Full);
        if Result <> '' then
          Exit;
        Result := ReadPathDenied(Full);
        if Result <> '' then
          Exit;
        if not RutaEnLista(Full, Rutas) then
          Rutas := Rutas + [Full];
      end;
  finally
    Vars.Free;
  end;
  for var R in Rutas do
    if TDirectory.Exists(R) then
    begin
      AShow := R;
      Exit;
    end;
  AShow := Rutas[0];
  // una carpeta por cada build al que se aplica: se nombran todas, basta una
  if Length(Rutas) > 1 then
    Result := MsgFmt(SR_CONFIG_PATH_MISSING_VARIAS_FMT, [ARaw.Trim, String.Join(', ', Rutas)])
  else
    Result := MsgFmt(SR_CONFIG_PATH_MISSING_FMT, [AShow]);
end;

{ Las carpetas de add/remove-searchpath: path (una) y paths (una LISTA, como
  en delphi_git), juntas; '' = bien, si no el rechazo (1.21.4: la copia de un
  proyecto real pedia 19 llamadas de add-searchpath platform=Win64, una por
  carpeta de un componente). }
function RutasDeSearchPath(const P: TDelphiConfigParams; out ARutas: TArray<string>): string;
begin
  Result := '';
  if not ListaDeTextos(P.Paths, ARutas) then
    Exit(MsgText(SR_CONFIG_PATHS_NO_ES_LISTA));
  if P.Path.Trim <> '' then
    ARutas := [P.Path] + ARutas;
end;

{ Si dos rutas ESCRITAS (una entrada del proyecto y la que nombra el agente)
  llevan al mismo sitio: iguales escritas (Lsp.Rutas.MismaRutaEscrita) o, las
  dos completas y sin macros, iguales por LA forma de comparar (NormPath: la
  larga, sin tocar un UNC ajeno; solo va al disco con un '~'). Desde la 1.35
  la entrada no alarga el path de un remove-* (P3/A3: es lo que el proyecto
  DICE), y lo que add-* escribio en largo no casaba con su alias 8.3:
  remove-deployfile y remove-searchpath decian CFG-031/CFG-022 de una
  entrada que estaba (medido el 18-dic-2026: rojo contra 023be608, verde en
  la 1.34.0). EL juez de los search path (add y remove) y de las entradas
  de despliegue (SameDeployFile). }
function MismoSitioEscrito(const A, B: string): Boolean;
begin
  Result := MismaRutaEscrita(A, B);
  if Result or A.Contains('$(') or B.Contains('$(') or not EsRutaAbsoluta(A.Trim) or
     not EsRutaAbsoluta(B.Trim) then
    Exit;
  try
    Result := NormPath(A.Trim) = NormPath(B.Trim);
  except
    Result := False; // una que Windows no normaliza no es la otra
  end;
end;

{ add-searchpath con una o VARIAS carpetas: cada una se juzga ANTES de tocar
  nada y es todo o nada; las que ya estaban se dicen; UNA escritura del
  .dproj, delante de lo que habia, como la de una. Con una sola, lo de siempre
  (CFG-019/020). }
function AddSearchPath(const ADproj, ARawPlatform: string;
  const ARawPaths: TArray<string>): string;
var
  Enc, Xml, Plat, Etiqueta, Compila, Crudo, P: string;
  Shows, Actuales, Nuevos, YaEstaban: TArray<string>;
  G: TGrupoXml;
  TramoSP: TTramoXml;
  HaySP: Boolean;
  VS: Integer;
  Falta: TFaltaDeGrupo;

  // ya listada en el proyecto, o repetida en la misma llamada; la misma
  // carpeta escrita de otra forma (N:\\X y N:\X) tambien: EL juez de
  // remove-searchpath (MismoSitioEscrito), que se repetia aqui con SameFileName
  function Listada(const APath: string): Boolean;
  begin
    for var A in Actuales do
      if MismoSitioEscrito(XmlUnescape(A), APath) then
        Exit(True);
    Result := RutaEnLista(APath, Nuevos);
  end;

begin
  Plat := '';
  if ARawPlatform.Trim <> '' then
  begin
    Result := PlataformaDelComando(ARawPlatform, Plat);
    if Result = '' then
      Result := PlataformaNoDeclarada(ReadDproj(ADproj), Plat, True);
    if Result <> '' then
      Exit;
  end;
  if Length(ARawPaths) = 0 then
    Exit(MsgText(SR_CONFIG_NEED_PATH));
  // todas juzgadas antes de tocar nada: todo o nada
  SetLength(Shows, Length(ARawPaths));
  for var I := 0 to High(ARawPaths) do
  begin
    Result := SearchPathDenied(ADproj, Plat, ARawPaths[I], Shows[I]);
    if Result <> '' then
    begin
      if Length(ARawPaths) > 1 then
        Result := Result + ' ' + MsgFmt(SN_CONFIG_PATHS_NADA_FMT, [Length(ARawPaths)]);
      Exit;
    end;
  end;
  Etiqueta := NombreDelBuild(Plat, '');

  Xml := PatchLoadText(ADproj, Enc);
  // el grupo de valores de esa plataforma (o la base), creado con su
  // definidor como lo crea el IDE si falta (EL creador, Lsp.Dproj)
  if not AseguraGrupoDelBuild(Xml, Plat, '', G, Falta) then
    Exit(MensajeDeFalta(Falta, Xml, Plat, '', 'DCC_UnitSearchPath'));
  HaySP := TramoDeSearchPath(Xml, G, TramoSP);
  Actuales := nil;
  if HaySP then
    Actuales := SplitPaths(Copy(Xml, TramoSP.Ini, TramoSP.Fin - TramoSP.Ini));
  Nuevos := nil;
  YaEstaban := nil;
  for var R in ARawPaths do
  begin
    P := R.Trim;
    if Listada(P) then
      YaEstaban := YaEstaban + [P]
    else
      Nuevos := Nuevos + [P];
  end;
  if Length(Nuevos) = 0 then
  begin
    // todas estaban: lo de siempre, una linea por carpeta
    Result := '';
    for P in YaEstaban do
      AnadeLinea(Result, MsgFmt(SN_CONFIG_PATH_PRESENT_FMT, [P, Etiqueta]));
    Exit;
  end;
  Crudo := string.Join(';', Nuevos) + ';';
  if HaySP then
  begin
    VS := TramoSP.Ini;
    Xml := Copy(Xml, 1, VS - 1) + XmlEscape(Crudo) + Copy(Xml, VS, MaxInt);
  end
  else
    // al FINAL del grupo, como la pone el IDE (Lsp.Dproj.AnadeAlGrupo); la
    // ponia al principio. (XmlElemento escapa el valor: aqui va crudo)
    AnadeAlGrupo(Xml, G, XmlElemento('DCC_UnitSearchPath', Crudo + '$(DCC_UnitSearchPath)'));
  PatchSaveConSuSalto(ADproj, Xml, Enc); // backs up the .dproj to __delphi-patch first
  // en el grupo base, la que el proyecto compila sin platform= (era Win64 a
  // fuego: el build que se proponia no era el del proyecto)
  Compila := IfThen(Plat = '', InfoDeDproj(Xml).PlataformaPorDefecto, Plat);
  if Length(ARawPaths) = 1 then
    Result := MsgFmt(SN_CONFIG_PATH_ADDED_FMT, [Nuevos[0], Etiqueta, Shows[0], Compila])
  else
    Result := MsgFmt(SN_CONFIG_PATHS_ADDED_FMT, [Length(Nuevos), Etiqueta,
      string.Join(', ', Nuevos), IfThen(Length(YaEstaban) = 0, '',
      MsgFmt(SF_CONFIG_PATHS_YA_ESTABAN_FMT, [string.Join(', ', YaEstaban)])), Compila]);
end;

function DondeEsta(const AXml, ATag: string; const ASoloCon: TArray<string> = nil): string; forward;

{ La entrada de un search path del proyecto es una de las carpetas pedidas:
  como la escribio el agente, sin el escape del XML. LA regla de
  remove-searchpath, y la de los grupos que nombra CFG-022 (DondeEsta). }
function EsEntradaPedida(const AEntrada: string; const APedidas: TArray<string>): Boolean;
begin
  for var R in APedidas do
    // la igualdad de rutas del sistema (la de add-searchpath): SameText solo
    // junta la A..Z, y una entrada con una letra no ASCII en otra caja no se
    // quitaba (V206 de la 1.23.1); y la misma carpeta escrita con las barras
    // dobles no se encontraba (CFG-022; Hermes, completo de la 1.30.0)
    // ...y su alias 8.3 (MismoSitioEscrito: 1.35)
    if MismoSitioEscrito(XmlUnescape(AEntrada), R.Trim) then
      Exit(True);
  Result := False;
end;

{ remove-searchpath con una o VARIAS: las que no estaban se dicen; UNA
  escritura. Con una sola, lo de siempre (CFG-021/022). }
function RemoveSearchPath(const ADproj, ARawPlatform: string;
  const ARawPaths: TArray<string>): string;
var
  Enc, Xml, Plat, Etiqueta, Rest, P: string;
  Quitadas, NoEstaban: TArray<string>;
  G: TGrupoXml;
  Tramos: TArray<TTramoXml>;
  Keep: TList<string>;

  // la entrada del proyecto es una de las pedidas
  function Pedida(const AEntrada: string): Boolean;
  begin
    Result := EsEntradaPedida(AEntrada, ARawPaths);
  end;

begin
  Plat := '';
  if ARawPlatform.Trim <> '' then
  begin
    Result := PlataformaDelComando(ARawPlatform, Plat);
    if Result <> '' then
      Exit;
  end;
  if Length(ARawPaths) = 0 then
    Exit(MsgText(SR_CONFIG_NEED_PATH));
  for var R in ARawPaths do
    if R.Trim = '' then
      Exit(MsgText(SR_CONFIG_NEED_PATH));
  Etiqueta := NombreDelBuild(Plat, '');
  Xml := PatchLoadText(ADproj, Enc);
  Tramos := [];
  if GrupoDelBuild(Xml, Plat, '', G) then // EL lector del grupo (Lsp.Dproj)
    Tramos := TramosEnGrupo(Xml, 'DCC_UnitSearchPath', G);
  Quitadas := nil;
  NoEstaban := nil;
  Keep := TList<string>.Create;
  try
    if Length(Tramos) > 0 then
      for P in SplitPaths(Copy(Xml, Tramos[0].Ini, Tramos[0].Fin - Tramos[0].Ini)) do
        if Pedida(P) then
          Quitadas := Quitadas + [XmlUnescape(P)]
        else
          Keep.Add(P);
    // la que no casa con ninguna quitada, por EL juez (Pedida): por su texto,
    // una 8.3 ya quitada salia tambien en "no estaban"
    for var R in ARawPaths do
    begin
      var Estaba := False;
      for var Q in Quitadas do
        Estaba := Estaba or MismoSitioEscrito(Q, R.Trim);
      if not Estaba and not RutaEnLista(R.Trim, NoEstaban) then
        NoEstaban := NoEstaban + [R.Trim];
    end;
    if Length(Quitadas) = 0 then
    begin
      // ninguna estaba: lo de siempre, una linea por carpeta; y si alguna esta
      // en el search path de OTRO grupo (el de una configuracion, que escribe
      // set-property con config=), donde y con que se quita: este comando solo
      // cambia el de la plataforma (Hermes, dirigido de la 1.22.0: "no esta"
      // le costo dos turnos)
      Result := '';
      for P in NoEstaban do
        AnadeLinea(Result, MsgFmt(SN_CONFIG_PATH_ABSENT_FMT, [P, Etiqueta]));
      // ...una ENTRADA de ese search path, con la regla con la que se quita
      // (Pedida): como texto, lib casaba con lib2 o con C:\x\lib\y (revisor
      // Opus de la 1.22.0, H7). Aqui ninguna estaba: las pedidas son NoEstaban.
      // Y se nombran SOLO los grupos que la tienen: salian todos los que tienen
      // search path, el de la plataforma pedida incluido, y el mensaje parecia
      // decir que alli si estaba (dirigido de Opus de la 1.22.1)
      var Donde := DondeEsta(Xml, 'DCC_UnitSearchPath', NoEstaban);
      if Donde <> '' then
        Result := Result + MsgFmt(SF_CONFIG_PATH_EN_OTRO_GRUPO_FMT, [Donde]);
      Exit;
    end;
    Rest := string.Join(';', Keep.ToArray);
  finally
    Keep.Free;
  end;
  if (Rest = '') or SameText(Rest, '$(DCC_UnitSearchPath)') then
    // nothing of ours left: drop the whole element, its line included
    QuitaConSuLinea(Xml, Tramos[0].Abre, Tramos[0].Cierra)
  else
    Xml := Copy(Xml, 1, Tramos[0].Ini - 1) + Rest + Copy(Xml, Tramos[0].Fin, MaxInt);
  PatchSaveConSuSalto(ADproj, Xml, Enc);
  if Length(ARawPaths) = 1 then
    Result := MsgFmt(SN_CONFIG_PATH_REMOVED_FMT, [ARawPaths[0].Trim, Etiqueta])
  else
    Result := MsgFmt(SN_CONFIG_PATHS_REMOVED_FMT, [Length(Quitadas), Etiqueta,
      string.Join(', ', Quitadas), IfThen(Length(NoEstaban) = 0, '',
      MsgFmt(SF_CONFIG_PATHS_NO_ESTABAN_FMT, [string.Join(', ', NoEstaban)]))]);
end;

{ view: the search paths per group, as the .dproj states them (macros kept). }
procedure AddSearchPathsView(const AXml: string; AReturn: TJSONObject);
var
  Obj: TJSONObject;
  Arr: TJSONArray;
  Name, P, Plat, Cfg: string;
  Tramos: TArray<TTramoXml>;
  Any: Boolean;
begin
  Obj := TJSONObject.Create;
  Any := False;
  for var G in GruposDePropiedades(AXml) do
  begin
    // cada grupo de valores de un build, por EL lector inverso de Lsp.Dproj
    // (BuildDelGrupo): la base, una plataforma y, desde la 1.22.0, tambien una
    // configuracion ("Debug") o la pareja ("Win64 Debug"), donde escribe
    // set-property (era una regex propia; luego solo base y plataformas)
    if not BuildDelGrupo(AXml, G.Condicion, Plat, Cfg) then
      Continue;
    if (Plat = '') and (Cfg = '') then
      Name := 'base'
    else
      Name := ParejaDelBuild(Plat, Cfg);
    Tramos := TramosEnGrupo(AXml, 'DCC_UnitSearchPath', G);
    if Length(Tramos) = 0 then
      Continue;
    Arr := TJSONArray.Create;
    for P in SplitPaths(Copy(AXml, Tramos[0].Ini, Tramos[0].Fin - Tramos[0].Ini)) do
      Arr.Add(XmlUnescape(P));
    Obj.AddPair(Name, Arr);
    Any := True;
  end;
  AReturn.AddPair('searchPaths', Obj);
  if not Any then
    AReturn.AddPair('searchPathsNote', MsgText(SN_CONFIG_NO_PATHS));
end;

{ ---- deployment files ---------------------------------------------------
  The IDE's Deployment Manager, per platform: files that must travel with
  the binary - the native library a component loads at runtime (field
  2026-08-22: OBR for FireMonkey is STATIC on Android/iOS but a runtime
  libzbar.so on Linux / .dylib on macOS, and the project's .deployproj had
  no Linux64 entries because it had never been deployed there).

  Como el IDE (medido con David el 23-oct-2026; la seccion Deployment, en
  Lsp.Dproj): el Deployment Manager escribe el fichero en el .dproj - una
  <DeployFile> de UNA configuracion, la del desplegable, con su <Platform> -
  y de ahi GENERA el IDE el .deployproj al desplegar, que es lo que lee
  msbuild. add-deployfile escribe los dos, todo o nada: el .dproj para que
  el IDE no lo pierda al regenerar el manifiesto, el .deployproj para que
  delphi_build target=Deploy lo lleve ya. Solo escribia el .deployproj (Debug
  y Release, absoluta fuera de la carpeta del proyecto, un grupo nuevo por
  llamada) y el IDE lo perdia. Un proyecto sin manifiesto recibe antes el
  estandar (EnsureDeployManifest). El fichero se juzga como cualquier
  lectura: workspace o zona de biblioteca, y tiene que existir. }

const
  // la clase del Deployment Manager para un fichero que se anade a mano
  CLASE_FICHERO = 'File';

function DeployProjPath(const ADproj: string): string;
begin
  Result := ManifiestoDe(ADproj); // EL compositor (Lsp.Extensiones)
end;

{ La carpeta de la entrada en el .dproj, en la forma del Deployment Manager
  (.\sub\): la pedida o, sin ella, '' (la de su clase, que no se escribe),
  salvo un .so en Android, que va a la carpeta de librerias del apk. }
function RemoteDirDeLaEntrada(const ARaw, APlatform, AFile: string): string;
begin
  Result := ConBarrasDeWindows(ARaw.Trim);
  if Result = '' then
  begin
    if SameText(TPath.GetExtension(AFile), '.so') and (CarpetaDeLibreriasDelApk(APlatform) <> '') then
      Result := '.\' + CarpetaDeLibreriasDelApk(APlatform);
    Exit;
  end;
  while Result.StartsWith('.\') do
    Result := Result.Substring(2);
  if (Result = '') or (Result = '.') then
    Exit('.\');
  Result := '.\' + IncludeTrailingPathDelimiter(Result);
end;

{ '' = fine; else the refusal. AFull receives the resolved file. }
function DeployFileDenied(const ADproj, ARaw: string; out AFull: string): string;
var
  P: string;
begin
  AFull := '';
  if ARaw.Trim = '' then
    Exit(MsgText(SR_CONFIG_DEPLOY_NEED_PATH));
  Result := RutaQueEntra(TPath.GetDirectoryName(ADproj), ARaw, False, P);
  if Result <> '' then
    Exit;
  AFull := P;
  Result := ReadPathDenied(P);
  if Result <> '' then
    Exit;
  if TDirectory.Exists(P) then
    Exit(MsgFmt(SR_CONFIG_DEPLOY_NOT_FILE_FMT, [P]));
  if not TFile.Exists(P) then
    Exit(NoEsFichero(P, MsgFmt(SR_CONFIG_DEPLOY_MISSING_FMT, [P])));
end;

function RemoteDirDenied(const ARaw: string): string;
begin
  Result := '';
  if TextoDeRutaVetado(ARaw, TEXTO_MAX_DE_CARPETA_REMOTA, False, [':']) then
    Exit(MsgText(SR_CONFIG_REMOTEDIR_CHARS));
  if ARaw.Contains('..') or ARaw.StartsWith('\') or ARaw.StartsWith('/') then
    Exit(MsgText(SR_CONFIG_REMOTEDIR_CHARS));
end;

{ Resolve a .deployproj Include (or a .dproj LocalName) the way the IDE reads
  it: relative entries hang off the project folder - por EL lector de lo que
  escribe IncludeFor (RutaDeInclude). Without this, remove-deployfile could
  not find the very entries the server itself had generated (they are
  relative), and add-deployfile could add a second copy of a file already
  there under the other spelling (field round 8). }
function SameDeployFile(const AInclude, AProyecto, AFullPath: string): Boolean;
begin
  if AInclude.Trim = '' then
    Exit(False);
  // la que no se resuelve se compara como esta escrita
  var Full := RutaDeInclude(AProyecto, AInclude.Trim);
  if Full = '' then
    Exit(SameFileName(AInclude, AFullPath));
  // por EL juez de las rutas escritas: su alias 8.3 tambien (1.35)
  Result := MismoSitioEscrito(Full, AFullPath);
end;

{ Every DeployFile element of the manifest whose Include matches AFile
  (case-insensitive) inside an ItemGroup of APlatform: their spans. AConfig:
  only those of that configuration - its Condition, the entry's or its
  group's; one that names none applies to all ('' = all). }
function FindDeployEntries(const AXml, APlatform, AFile, AProyecto, AConfig: string): TArray<TPair<Integer, Integer>>;
begin
  // the enclosing ItemGroup decides the platform, and each entry is matched
  // by its Include - por EL analisis: era una regex con el Include primero y
  // "el ultimo <itemgroup antes", y un <DeployFile .../> vacio se comia la
  // entrada siguiente hasta su </DeployFile>
  Result := [];
  for var E in EntradasDelManifiesto(AXml) do
  begin
    var T := E.Tramo;
    if not SameText(E.Plataforma, APlatform) or
       not SameDeployFile(AtributoDeTramo(AXml, T, 'DeployFile', 'Include'), AProyecto, AFile) then
      Continue;
    // la configuracion de la entrada, por EL lector (Lsp.Dproj); una de
    // Condition ilegible no es de la que se pide (revisor del paisaje de la 1.27)
    if (AConfig <> '') and (E.ConfigIlegible or ((E.Config <> '') and not SameText(E.Config, AConfig))) then
      Continue;
    Result := Result + [TPair<Integer, Integer>.Create(T.Abre, T.Cierra - T.Abre)];
  end;
end;

function AddDeployFile(const ADproj, ARawPlatform, ARawPath, ARawRemoteDir, ARawConfig: string): string;
var
  Plat, Full, RemoteDir, DeployProj, DprojXml, Cfg: string;
  Generated: Boolean;
begin
  Result := PlataformaDelComando(ARawPlatform, Plat);
  if Result = '' then
    Result := PlataformaNoDeclarada(ReadDproj(ADproj), Plat, True);
  if Result <> '' then
    Exit;
  Result := DeployFileDenied(ADproj, ARawPath, Full);
  if Result <> '' then
    Exit;
  if ARawRemoteDir.Trim <> '' then
  begin
    Result := RemoteDirDenied(ARawRemoteDir.Trim);
    if Result <> '' then
      Exit;
  end;
  RemoteDir := RemoteDirDeLaEntrada(ARawRemoteDir, Plat, Full);
  // la configuracion: una que el proyecto declara; sin ella, la activa (el
  // Deployment Manager anade a la del desplegable, a una sola: con "All
  // configurations" no deja)
  DprojXml := LeeTexto(ADproj, [ltJaula]);
  Result := ConfigDelBuild(InfoDeDproj(DprojXml), ARawConfig, Cfg);
  if Result <> '' then
    Exit;

  // los dos ficheros, TODO O NADA - el manifiesto que se genera y su <Import>
  // en el .dproj tambien: se escribian antes y se quedaban si fallaba lo
  // demas (Fable, revision de la 1.22.2). Cada uno por el juez XML del IDE
  // (PatchSaveText)
  DeployProj := DeployProjPath(ADproj);
  Generated := False;
  Result := FicherosTodoONada([ADproj, DeployProj],
    function: string
    var
      Info: TRadStudioInfo;
      Enc, EncDproj, Xml, Dproj, DprojNuevo, LocalName, Destino, Nombre: string;
      EnElProyecto, EnElManifiesto: Boolean;
    begin
      // sin manifiesto, el estandar (con el binario) ANTES de leer el .dproj
      // para escribirlo: le anade su <Import>
      if not TFile.Exists(DeployProj) then
      begin
        Info := DiscoverRadStudio;
        if not Info.Found then
          Exit(MsgText(SR_SIN_RAD_STUDIO));
        try
          EnsureDeployManifest(ADproj, Plat, Info.RootDir, Generated);
        except
          on E: Exception do
            Exit(MsgEnvuelve(SR_CFG_NO_PUDE_GENERAR_MANIFIESTO_FMT, E.Message));
        end;
        if not TFile.Exists(DeployProj) then
          Exit(NoEsFichero(DeployProj, MsgFmt(SR_CFG_NO_EXISTE_NO_PUDO_GENERAR_FMT, [DeployProj])));
      end;
      Dproj := PatchLoadText(ADproj, EncDproj);
      Xml := PatchLoadText(DeployProj, Enc);
      // la entrada como la escribe el IDE: relativa a la carpeta del proyecto
      // (tambien con ..\), absoluta solo desde otra unidad - EL nombrador
      // (IncludeFor); era relativa solo DENTRO de la carpeta
      LocalName := IncludeFor(ADproj, Full);
      Nombre := TPath.GetFileName(Full);
      EnElProyecto := False;
      for var D in DesplieguesDelProyecto(Dproj) do
        if SameText(D.Plataforma, Plat) and SameText(D.Config, Cfg) and
           SameDeployFile(D.LocalName, ADproj, Full) then
          EnElProyecto := True;
      EnElManifiesto := Length(FindDeployEntries(Xml, Plat, Full, ADproj, Cfg)) > 0;
      if EnElProyecto and EnElManifiesto then
        Exit(MsgFmt(SN_CONFIG_DEPLOY_PRESENT_FMT, [Full, Plat, Cfg]));
      // en el .dproj, la del Deployment Manager (Lsp.Dproj)
      DprojNuevo := Dproj;
      if not EnElProyecto and
         not ConDespliegueDelProyecto(Dproj, LocalName, Cfg, CLASE_FICHERO, Plat, RemoteDir, Nombre,
           DprojNuevo) then
        Exit(MsgFmt(SR_CFG_DEPLOY_SIN_BORLANDPROJECT_FMT, [TPath.GetFileName(ADproj)]));
      // en el .deployproj, como la genera el IDE de esa: su destino, por el
      // compositor que lee la raiz y la clase del proyecto, y en el grupo de
      // su plataforma (creaba un grupo nuevo en cada llamada)
      Destino := DestinoDeDespliegue(DprojNuevo, TPath.GetFileNameWithoutExtension(ADproj), Plat,
        CLASE_FICHERO, RemoteDir);
      if not EnElManifiesto then
      begin
        Xml := ConEntradasEnSuGrupo(Xml, Plat,
          XmlDeployFile(LocalName, Cfg, Destino, Nombre, CLASE_FICHERO, 0, False));
        if Xml = '' then
          Exit(MsgText(SR_CFG_DEPLOYPROJ_SIN_CIERRE_PROJECT));
      end;
      if not EnElProyecto then
        PatchSaveConSuSalto(ADproj, DprojNuevo, EncDproj);
      if not EnElManifiesto then
        PatchSaveConSuSalto(DeployProj, Xml, Enc); // __delphi-patch copy first
      Result := MsgFmt(SN_CONFIG_DEPLOY_ADDED_FMT,
        [Plat, Cfg, Full, Destino, Nombre,
         IfThen(Generated, MsgText(SF_CONFIG_DEPLOY_GENERATED) + ' ', ''), Plat]);
    end);
end;

function RemoveDeployFile(const ADproj, ARawPlatform, ARawPath, ARawConfig: string): string;
var
  Plat, Full, DeployProj, Enc, EncDproj, Xml, DprojXml, Cfg: string;
  Spans, DelProyecto: TArray<TPair<Integer, Integer>>;
  I: Integer;
begin
  Result := PlataformaDelComando(ARawPlatform, Plat);
  if Result <> '' then
    Exit;
  if ARawPath.Trim = '' then
    Exit(MsgText(SR_CONFIG_DEPLOY_NEED_PATH));
  Result := RutaEnLaCarpeta(TPath.GetDirectoryName(ADproj), ARawPath, ARawPath, Full);
  if Result <> '' then
    Exit;
  DprojXml := PatchLoadText(ADproj, EncDproj);
  Cfg := '';
  if ARawConfig.Trim <> '' then
  begin
    Result := ConfigDelBuild(InfoDeDproj(DprojXml), ARawConfig, Cfg);
    if Result <> '' then
      Exit;
  end;
  // en el .dproj: la <Platform> de cada entrada suya, o la entrada entera si
  // era su unica plataforma de verdad
  DelProyecto := [];
  for var D in DesplieguesDelProyecto(DprojXml) do
    if SameText(D.Plataforma, Plat) and ((Cfg = '') or SameText(D.Config, Cfg)) and
       SameDeployFile(D.LocalName, ADproj, Full) then
      if D.Plataformas = 1 then
        DelProyecto := DelProyecto + [TPair<Integer, Integer>.Create(D.Entrada.Abre, D.Entrada.Cierra)]
      else
        DelProyecto := DelProyecto + [TPair<Integer, Integer>.Create(D.Plat.Abre, D.Plat.Cierra)];
  // en el .deployproj, sus entradas de esa plataforma (y config)
  DeployProj := DeployProjPath(ADproj);
  Spans := [];
  if TFile.Exists(DeployProj) then
  begin
    Xml := PatchLoadText(DeployProj, Enc);
    Spans := FindDeployEntries(Xml, Plat, Full, ADproj, Cfg);
  end;
  if (Length(DelProyecto) = 0) and (Length(Spans) = 0) then
    Exit(MsgFmt(SN_CONFIG_DEPLOY_ABSENT_FMT, [Full, Plat]));
  // del final al principio, que los tramos de delante sigan valiendo; cada
  // uno con su linea
  for I := High(DelProyecto) downto 0 do
    QuitaConSuLinea(DprojXml, DelProyecto[I].Key, DelProyecto[I].Value);
  for I := High(Spans) downto 0 do
    QuitaConSuLinea(Xml, Spans[I].Key, Spans[I].Key + Spans[I].Value);
  // el grupo de la plataforma, '$(Platform)'=='X', que se queda sin nada
  // vuelve a ser el vacio que el IDE escribe para cada plataforma (<ItemGroup
  // .../>, el que add llena): se quitaba, y el siguiente add creaba uno al
  // final (Fable, revision de la 1.22.2) - del ultimo al primero, que los de
  // delante sigan en su sitio
  if Length(Spans) > 0 then
  begin
    var Cond := DeployGroupCondition(Plat);
    var Grupos := GruposDe(Xml, 'ItemGroup');
    for var K := High(Grupos) downto 0 do
      if (CondicionNormalizada(Grupos[K].Condicion) = CondicionNormalizada(Cond)) and
         (Copy(Xml, Grupos[K].Ini, Grupos[K].Fin - Grupos[K].Ini).Trim = '') then
        Xml := Copy(Xml, 1, Grupos[K].Abre - 1) + XmlGrupoDeDespliegue(Cond, '') +
          Copy(Xml, Grupos[K].Cierra, MaxInt);
  end;
  // los dos, todo o nada
  Result := FicherosTodoONada([ADproj, DeployProj],
    function: string
    begin
      if Length(DelProyecto) > 0 then
        PatchSaveConSuSalto(ADproj, DprojXml, EncDproj);
      if Length(Spans) > 0 then
        PatchSaveConSuSalto(DeployProj, Xml, Enc);
      Result := '';
    end);
  if Result <> '' then
    Exit;
  Result := MsgFmt(SN_CONFIG_DEPLOY_REMOVED_FMT, [Full, Plat, Length(DelProyecto), Length(Spans)]);
end;

{ view: los ficheros que despliega el proyecto por plataforma, de su seccion
  Deployment - lo que lee el IDE para generar el .deployproj (se leian del
  .deployproj, que el IDE regenera): la entrada, su configuracion y clase, y
  donde la deja en el destino (el compositor del .deployproj). Y aparte, los
  ficheros ANADIDOS (la clase File del Deployment Manager, la que escribe
  add-deployfile) que el .deployproj despliega y el proyecto no lista: msbuild
  los lleva y el IDE los pierde al regenerarlo. Lo de las demas clases (la
  salida, lo de Android, los modulos del IDE) lo genera el IDE de ellas y no
  se dice nada (CFG-144 lo decia de todo; Fable, revision de la 1.22.2). }
procedure AddDeployFilesView(const ADproj: string; AReturn: TJSONObject);
var
  Xml: string;
  Obj, Solo: TJSONObject;

  procedure Pon(AObj: TJSONObject; const APlat, ALinea: string);
  begin
    if AObj.GetValue(APlat) = nil then
      AObj.AddPair(APlat, TJSONArray.Create);
    var A := AObj.GetValue(APlat) as TJSONArray;
    for var V in A do
      if SameText(V.Value, ALinea) then
        Exit;
    A.Add(ALinea);
  end;

  function Listada(const AInclude, APlat: string; const AEntradas: TArray<TDespliegueDelProyecto>): Boolean;
  begin
    Result := False;
    for var D in AEntradas do
      if SameText(D.Plataforma, APlat) then
      begin
        // la que no se resuelve se compara como esta escrita
        var Full := RutaDeInclude(ADproj, D.LocalName);
        if Full = '' then
        begin
          if SameFileName(AInclude, D.LocalName) then // la de SameDeployFile (V206)
            Exit(True);
        end
        else if SameDeployFile(AInclude, ADproj, Full) then
          Exit(True);
      end;
  end;

begin
  Xml := LeeTexto(ADproj, [ltJaula]);
  var Entradas := DesplieguesDelProyecto(Xml);
  if Length(Entradas) = 0 then
    AReturn.AddPair('deployFilesNote', MsgText(SN_CONFIG_NO_DEPLOYPROJ))
  else
  begin
    Obj := TJSONObject.Create;
    for var D in Entradas do
    begin
      var Que := D.Clase;
      if D.Config <> '' then
        Que := D.Config + ', ' + Que;
      Pon(Obj, D.Plataforma, D.LocalName + ' (' + Que + ') -> ' +
        DestinoDeDespliegue(Xml, TPath.GetFileNameWithoutExtension(ADproj), D.Plataforma, D.Clase,
          D.RemoteDir) + D.RemoteName);
    end;
    AReturn.AddPair('deployFiles', Obj);
  end;
  var Manifiesto := DeployProjPath(ADproj);
  if not TFile.Exists(Manifiesto) then
    Exit;
  // el ItemGroup decide la plataforma y cada DeployFile dice su Include, por
  // EL analisis; un DeployFile sin <RemoteDir> deja el destino vacio
  var M := LeeTexto(Manifiesto, [ltJaula]);
  Solo := TJSONObject.Create;
  for var E in EntradasDelManifiesto(M) do
  begin
    if (E.Plataforma = '') or not SameText(ValorDentro(M, 'DeployClass', E.Tramo), CLASE_FICHERO) then
      Continue;
    var Include := AtributoDeTramo(M, E.Tramo, 'DeployFile', 'Include');
    if not Listada(Include, E.Plataforma, Entradas) then
      Pon(Solo, E.Plataforma, Include + ' -> ' + ValorDentro(M, 'RemoteDir', E.Tramo));
  end;
  if Solo.Count = 0 then
    Solo.Free
  else
  begin
    AReturn.AddPair('deployFilesOnlyInManifest', Solo);
    AReturn.AddPair('deployFilesOnlyInManifestNote', MsgText(SN_CONFIG_DEPLOY_SOLO_MANIFIESTO));
  end;
end;

{ ---- el SDK del proyecto -------------------------------------------------
  En Delphi se registran tantos SDK como haga falta (uno por maquina destino,
  desde 2026-09-20) y **es el PROYECTO el que elige** cual usa - la propiedad
  PlatformSDK, que es la que lee CodeGear.Profiles.Targets. El "por defecto"
  de cada plataforma existe (la entrada en negrita del SDK Manager) pero es un
  ultimo recurso. El servidor ya RESPETABA lo que dijera el proyecto; esto es
  lo que faltaba para poder decirlo. }
{ La VERSION del proyecto: los cuatro numeros del VERSIONINFO de Windows
  (VerInfo_MajorVer/MinorVer/Release/Build) y las claves FileVersion y
  ProductVersion de VerInfo_Keys. Son sitios distintos que tienen que decir lo
  mismo, y el gate de release los compara uno a uno: descuadrarlos es el fallo
  clasico de subir una version a mano.

  Por que CURADA y no por ancla: las dos tools de edicion vetan el .dproj a
  proposito, y con razon - es XML con grupos de propiedades repetidos por
  plataforma y configuracion, donde un ancla como "la linea que dice
  <VerInfo_MinorVer>0</...>" acierta en el grupo equivocado sin avisar. Lo que
  faltaba no era permiso: era la operacion que sabe QUE esta tocando, igual
  que set-sdk. Medido el 2026-09-20: subir de version era lo UNICO del ritual
  de release que obligaba a salir del MCP.

  Lo que NO toca: Android (versionCode/versionName) e iOS (CFBundleVersion).
  Esa numeracion es otra cosa - versionCode es un entero que solo puede subir
  y una tienda lo rechaza si baja -, asi que cambiarla de rebote seria una
  sorpresa, no un favor. }
function SetVersion(const ADproj, ARawVersion: string; AIncluir: Boolean): string;
var
  Enc, Xml, Pedida, Sufijo, Cuatro, AntesNum, AntesKey, Nota, Eol: string;
  Partes: TArray<string>;
  N: array [0 .. 3] of Integer;
  I: Integer;
  Previo: string;
  SinNumeros: Boolean;

  { Si alguna de AClaves es una FileVersion que empieza en [ADesde, AHasta). }
  function ConFileVersion(const AClaves: TArray<TClaveDeVersion>; ADesde, AHasta: Integer): Boolean;
  begin
    for var C in AClaves do
      if SameText(C.Nombre, 'FileVersion') and (C.Ini >= ADesde) and (C.Ini < AHasta) then
        Exit(True);
    Result := False;
  end;

  { Los grupos de AXml que llevan la version (su VerInfo_Keys con una FileVersion),
    del ultimo al primero - quien los reescribe no mueve los de delante -, y en
    AClavesDe ese VerInfo_Keys de cada uno. Los recorrian a mano los numeros y
    include (C15 del revisor del paisaje de la 1.35). }
  function GruposConVersion(const AXml: string; out AClavesDe: TArray<TTramoXml>): TArray<TGrupoXml>;
  begin
    Result := [];
    AClavesDe := [];
    var Claves := ClavesDeVersion(AXml);
    var Grupos := GruposDePropiedades(AXml);
    for var G := High(Grupos) downto 0 do
      for var T in TramosEnGrupo(AXml, 'VerInfo_Keys', Grupos[G]) do
        if ConFileVersion(Claves, T.Ini, T.Fin) then
        begin
          Result := Result + [Grupos[G]];
          AClavesDe := AClavesDe + [T];
          Break;
        end;
  end;

begin
  Pedida := ARawVersion.Trim;
  if Pedida = '' then
    Exit(MsgText(SR_CONFIG_VERSION_VACIA));
  Sufijo := '';
  I := Pedida.IndexOf('-');
  if I > 0 then
  begin
    Sufijo := Pedida.Substring(I);
    Pedida := Pedida.Substring(0, I);
  end;
  Partes := Pedida.Split(['.']);
  if (Length(Partes) < 2) or (Length(Partes) > 4) then
    Exit(MsgFmt(SR_CONFIG_VERSION_FORMATO_FMT, [ARawVersion.Trim]));
  for I := 0 to 3 do
    N[I] := 0;
  for I := 0 to High(Partes) do
    if not TryStrToInt(Partes[I].Trim, N[I]) or (N[I] < 0) or (N[I] > 65535) then
      Exit(MsgFmt(SR_CONFIG_VERSION_FORMATO_FMT, [ARawVersion.Trim]));
  Cuatro := Format('%d.%d.%d.%d', [N[0], N[1], N[2], N[3]]);

  Xml := PatchLoadText(ADproj, Enc);
  // por EL analisis del .dproj (los numeros, sus tramos; las claves,
  // ClavesDeVersion): eran siete regex, y las de las claves buscaban
  // FileVersion= en TODO el texto, un evento de build incluido.
  // La version del binario la saca el build de la clave FileVersion (la
  // tarea CreateRcFile; medido el 17-oct-2026: con los numeros a 2.3.4.5 y la
  // clave a 9.8.7.6 el exe sale 9.8.7.6), y los numeros VerInfo_MajorVer...
  // el IDE solo los escribe cuando dejan de ser 1.0.0.0: exigirlos dejaba
  // fuera todo proyecto nuevo del IDE y 284 de los 296 .dproj de los Samples
  // de la 37.0 con la version incluida (Hermes, dirigido de la 1.20.1).
  SinNumeros := Length(TramosDeEtiqueta(Xml, ETIQUETAS_DE_VERSION[0])) = 0;
  var Claves0 := ClavesDeVersion(Xml);
  // lo que habia, por EL lector de la version (la del build por defecto,
  // como la ensena view): abajo se dice, y aqui decide la negativa
  var InfoV := InfoDeDproj(Xml);
  var Antes := VersionDelProyecto(Xml, InfoV.PlataformaPorDefecto, InfoV.ConfigPorDefecto);
  if SinNumeros and not ConFileVersion(Claves0, 1, MaxInt) then
  begin
    // ...pero si el build SI ve una, esta escrita de una forma que este
    // escritor no reescribe (CDATA, comentario, una entidad en el nombre): se
    // dice eso, no que no la hay (A3 de la 1.27)
    if Antes.Clave <> '' then
      Exit(MsgFmt(SR_CONFIG_VERSION_CLAVE_NO_REESCRIBIBLE_FMT, [Antes.Clave]));
    Exit(MsgText(SR_CONFIG_VERSION_SIN_VERINFO));
  end;
  Eol := SaltoDominante(Xml); // el salto del fichero, la regla de todos

  // Lo que habia, para poder decirlo, por EL lector de la version (el de view):
  // los numeros por un lado y la clave por otro, que es donde se ve si estaban
  // descuadrados
  AntesNum := Antes.Numeros;
  AntesKey := ONinguno(Antes.Clave);
  // sin numeros en ESE build (los lleva el grupo de otro), lo que tenia es lo
  // que dice la clave, como abajo sin ninguno en el fichero: decia "was  in the
  // numbers" (H3c; revisor de correccion del cierre de la 1.26)
  if AntesNum = '' then
    AntesNum := AntesKey;

  // Sin numeros (un proyecto que nadie subio de 1.0.0.0) lo que tenia es lo
  // que decia la clave, y los cuatro entran en cada grupo que la lleva,
  // delante de su VerInfo_Keys: juntos, como los deja el IDE al subir la
  // version (el .dproj de este servidor, en Base) y como escribe su propia
  // tarea de autoincremento (VerInfo_Build y VerInfo_Keys en un grupo). Del
  // ultimo grupo al primero, para que los de delante no se muevan.
  if SinNumeros then
  begin
    AntesNum := AntesKey;
    var ConV: TArray<TTramoXml>;
    var Grupos := GruposConVersion(Xml, ConV);
    for var G := 0 to High(Grupos) do
    begin
      var T := ConV[G];
      var Nuevos := '';
      for I := 0 to 3 do
        if Length(TramosEnGrupo(Xml, ETIQUETAS_DE_VERSION[I], Grupos[G])) = 0 then
          Nuevos := Nuevos + XmlElemento(ETIQUETAS_DE_VERSION[I], N[I].ToString) + Eol +
            SangriaDeLaLineaEn(Xml, T.Abre);
      Xml := Copy(Xml, 1, T.Abre - 1) + Nuevos + Copy(Xml, T.Abre, MaxInt);
    end;
  end;

  // Los numeros: se sustituyen donde ya estan (en TODOS los grupos que los
  // lleven) y el que falte entra justo detras del anterior de la serie, que
  // es como los escribe el IDE. De la ultima a la primera, para que las de
  // delante no se muevan.
  Previo := '';
  for I := 0 to 3 do
  begin
    var Ts := TramosDeEtiqueta(Xml, ETIQUETAS_DE_VERSION[I]);
    if Length(Ts) > 0 then
      for var K := High(Ts) downto 0 do
        Xml := Copy(Xml, 1, Ts[K].Ini - 1) + XmlEscape(N[I].ToString) + Copy(Xml, Ts[K].Fin, MaxInt)
    else if Previo <> '' then
    begin
      var Ps := TramosDeEtiqueta(Xml, Previo);
      for var K := High(Ps) downto 0 do
        Xml := Copy(Xml, 1, Ps[K].Cierra - 1) + Eol + SangriaDeLaLineaEn(Xml, Ps[K].Abre) +
          XmlElemento(ETIQUETAS_DE_VERSION[I], N[I].ToString) + Copy(Xml, Ps[K].Cierra, MaxInt);
    end;
    Previo := ETIQUETAS_DE_VERSION[I];
  end;

  // Y las claves de texto, solo donde ya existen: las de Android e iOS no
  // llevan FileVersion ni ProductVersion, asi que no las roza. Se cambia la
  // parte numerica del valor, en su sitio.
  // La ProductVersion con menos de los cuatro numeros que escribe el IDE la puso alguien: es la version comercial. Se
  // escribia la entera encima (un 3.1 paso a 3.1.0.10 en todos los grupos de un proyecto, y ninguna tool la
  // devolvia; informe de campo del 26-dic-2026). Si iba con la del fichero, sigue con ella y con sus numeros
  // (3.1 -> 3.2); si decia otra cosa, se queda. Y lo que no decia lo mismo que FileVersion, se dice
  var Claves := ClavesDeVersion(Xml);
  var XmlDeAntes := Xml;
  var DelProducto: TArray<string> := [];
  for var K := High(Claves) downto 0 do
    if MatchText(Claves[K].Nombre, ['FileVersion', 'ProductVersion']) then
    begin
      var Nueva := Cuatro;
      if SameText(Claves[K].Nombre, 'ProductVersion') then
      begin
        var Tenia := Copy(XmlDeAntes, Claves[K].Ini, Numerico(XmlDeAntes, Claves[K]));
        var DelFichero := '';
        for var C in Claves do
          if SameText(C.Nombre, 'FileVersion') and MismaLista(XmlDeAntes, C, Claves[K]) then
            DelFichero := Copy(XmlDeAntes, C.Ini, Numerico(XmlDeAntes, C));
        var Suyos := Length(Tenia.Split(['.']));
        if (Tenia <> '') and (Suyos < 4) then
          if (DelFichero + '.').StartsWith(Tenia + '.') then
            Nueva := string.Join('.', Copy(Cuatro.Split(['.']), 0, Suyos))
          else
            Nueva := Tenia;
        var Dicho := Tenia + ' -> ' + Nueva;
        if (Tenia <> DelFichero) and (IndexStr(Dicho, DelProducto) < 0) then
          DelProducto := DelProducto + [Dicho];
      end;
      Xml := Copy(Xml, 1, Claves[K].Ini - 1) + Nueva +
        Copy(Xml, Claves[K].Ini + Numerico(Xml, Claves[K]), MaxInt);
    end;

  // include=true: lo que escribe la casilla "Include version information"
  // del IDE, en cada grupo que lleva la version (el de la clave FileVersion):
  // VerInfo_IncludeVerInfo a true donde ya esta y, donde no, delante de los
  // numeros del grupo o de su VerInfo_Keys, como lo deja el IDE (el .dproj de
  // este servidor, en Base). Android e iOS no llevan FileVersion: no se rozan.
  // Del ultimo grupo al primero, para que los de delante no se muevan.
  var Incluidos := 0;
  if AIncluir then
  begin
    var ConV: TArray<TTramoXml>;
    var Grupos := GruposConVersion(Xml, ConV);
    for var G := 0 to High(Grupos) do
    begin
      var Ya := TramosEnGrupo(Xml, 'VerInfo_IncludeVerInfo', Grupos[G]);
      if Length(Ya) > 0 then
        for var K := High(Ya) downto 0 do
          Xml := Copy(Xml, 1, Ya[K].Ini - 1) + 'true' + Copy(Xml, Ya[K].Fin, MaxInt)
      else
      begin
        var Delante := ConV[G].Abre;
        for var M in TramosEnGrupo(Xml, ETIQUETAS_DE_VERSION[0], Grupos[G]) do
          if M.Abre < Delante then
            Delante := M.Abre;
        Xml := Copy(Xml, 1, Delante - 1) + XmlElemento('VerInfo_IncludeVerInfo', 'true') + Eol +
          SangriaDeLaLineaEn(Xml, Delante) + Copy(Xml, Delante, MaxInt);
      end;
      Inc(Incluidos);
    end;
  end;

  // Lo que el build va a leer, por el juez (el lector de view, como msbuild):
  // si su clave FileVersion no dice la version nueva, este escritor no la pudo
  // reescribir en su sitio (un CDATA, un comentario, una entidad en el nombre)
  // y el binario saldria con la vieja mientras la respuesta decia OK. Nada se
  // escribe (A3 de la 1.27)
  // ...en CADA build que compila el proyecto, no solo en el de por defecto: con
  // la clave de otro grupo en un CDATA contestaba OK y ese build salia con la
  // version vieja (V17; revisor del paisaje del parche 1.26.1)
  var PlatsV, CfgsV: TArray<string>;
  InfoV.SusBuilds(PlatsV, CfgsV);
  for var P in PlatsV do
    for var C in CfgsV do
    begin
      var Despues := VersionDelProyecto(Xml, P, C);
      if (Despues.Clave <> '') and (Despues.Clave <> Cuatro) then
        Exit(MsgFmt(SR_CONFIG_VERSION_CLAVE_NO_REESCRIBIBLE_FMT, [Despues.Clave]));
    end;
  PatchSaveConSuSalto(ADproj, Xml, Enc);
  Nota := '';
  if Length(DelProducto) > 0 then
    Nota := Eol + MsgFmt(SF_CFG_VERSION_DEL_PRODUCTO_FMT, [string.Join('; ', DelProducto)]);
  if Sufijo <> '' then
    Nota := Nota + Eol + MsgFmt(SF_CFG_SUFIJO_NO_VA_DPROJ_FMT, [Sufijo]);
  if Incluidos > 0 then
    Nota := Nota + Eol + MsgFmt(SF_CFG_VERSION_INCLUIDA_FMT, [Incluidos])
  else if not IncluyeVersion(Xml) then
    Nota := Nota + Eol + MsgText(SF_CFG_VERSION_NO_INCLUIDA);
  Result := MsgFmt(SN_CONFIG_VERSION_OK_FMT,
    [Cuatro, IfThen(AntesNum = AntesKey, AntesNum,
     MsgFmt(SF_CFG_EN_NUMEROS_Y_CLAVES_FMT, [AntesNum, AntesKey])), Nota]);
end;

function SetSdk(const ADproj, ARawPlatform, ARawSdk: string): string;
var
  APlatform, Sdk, Enc, Xml, Antes, Disponibles: string;
  Info: TRadStudioInfo;
  Quitar: Boolean;
  Falta: TFaltaDeGrupo;
begin
  Result := PlataformaDelComando(ARawPlatform, APlatform);
  if Result <> '' then
    Exit;
  // la regla de su gemela set-profile: Win64 contestaba "Registered for
  // Win64: ." (quinta revision)
  if IsLocalPlatform(APlatform) then
    Exit(MsgFmt(SR_CONFIG_SDK_LOCAL_FMT, [APlatform]));
  Info := DiscoverRadStudio;
  if not Info.Found then
    Exit(MsgText(SR_SIN_RAD_STUDIO));
  Disponibles := ONinguno(string.Join(', ', SdksDePlataforma(Info.Version, APlatform)));

  Sdk := ARawSdk.Trim;
  // sin sdk quitaba el que el proyecto tuviera fijado contestando exito: para
  // quitarlo esta "none" (tercera revision, 27-sep-2026)
  if Sdk = '' then
    Exit(MsgFmt(SR_CFG_NEED_SDK_FMT, [APlatform, Disponibles]));
  Quitar := EsPalabraQueQuita(Sdk);
  if not Quitar then
  begin
    // No basta con que exista: CADA .sdk declara SU plataforma (por eso el
    // dialogo del IDE empieza preguntandola y la lista sale agrupada), asi
    // que un SDK de Android no puede acabar puesto en Linux64. Uno de esa
    // lista y con SU nombre, que es el que se escribe en el .dproj: EL
    // elector, el del build (escribia la grafia tecleada: V203 de la 1.23.1)
    var Elegido := SdkDelIde(Info.Version, APlatform, Sdk);
    if Elegido = '' then
      Exit(MsgFmt(SR_CONFIG_SDK_NOEXISTE_FMT, [NombreDeSdk(Sdk), APlatform, Disponibles]));
    Sdk := Elegido;
    // ...para una plataforma que el proyecto compila (PlataformaDelComando)
    Result := PlataformaNoDeclarada(ReadDproj(ADproj), APlatform, True);
    if Result <> '' then
      Exit;
  end;

  Xml := PatchLoadText(ADproj, Enc);
  // EL escritor de una propiedad de un build (Lsp.Dproj): el grupo de
  // valores de la plataforma, creado como lo crea el IDE si falta
  if not PonPropiedadDelBuild(Xml, 'PlatformSDK', Sdk, APlatform, '', Quitar, Antes, Falta) then
    Exit(MensajeDeFalta(Falta, Xml, APlatform, '', 'PlatformSDK'));

  PatchSaveConSuSalto(ADproj, Xml, Enc);
  if Quitar then
    Result := MsgFmt(SN_CONFIG_SDK_QUITADO_FMT,
      [APlatform, ONinguno(Antes), Disponibles])
  else
    Result := MsgFmt(SN_CONFIG_SDK_PUESTO_FMT,
      [APlatform, Sdk, ONinguno(Antes)]);
end;

{ El PAServer del proyecto. La mitad gemela de set-sdk: en el IDE, "anadir a
  un proyecto" es dar de alta a la vez la conexion (el perfil) y el SDK que ya
  existen. msbuild lo lee igual - $(Profile) sale del proyecto si lo declara y
  del activo de la plataforma si no -, asi que se escribe en el mismo sitio:
  el PropertyGroup de esa plataforma. }
function SetProfile(const ADproj, ARawPlatform, ARawProfile: string): string;
var
  APlatform, Perfil, Enc, Xml, Antes, Disponibles: string;
  Info: TRadStudioInfo;
  Quitar: Boolean;
  Falta: TFaltaDeGrupo;
begin
  Result := PlataformaDelComando(ARawPlatform, APlatform);
  if Result <> '' then
    Exit;
  // Android no despliega por PAServer: lo aceptaba, decia "will deploy and
  // run Android64 through profile zorin-desktop", el primer Deploy fallaba
  // E8712 y los siguientes decian "Deployed through profile" con el .apk
  // aqui (medido el 18-oct-2026). Win32/Win64 SI llevan perfil (el juez del
  // IDE lo pide a su Deploy): se negaban con CFG-012 mientras BUILD-058 mandaba
  // aqui (30-nov-2026). LA regla, la de view (PlatformNeedsProfile); que el
  // perfil sea de Windows lo juzga PerfilQueNoSirve, abajo
  if not PlatformNeedsProfile(APlatform) then
    Exit(MsgFmt(SR_CONFIG_PROFILE_SIN_PASERVER_FMT, [APlatform]));
  Info := DiscoverRadStudio;
  if not Info.Found then
    Exit(MsgText(SR_SIN_RAD_STUDIO));
  // EL lector de la lista de perfiles (Lsp.Discovery.PerfilesDelIde)
  Disponibles := ONinguno(string.Join(', ', PerfilesDelIde(Info.Version))); // nunca "Registered: ."

  Perfil := ARawProfile.Trim;
  if Perfil = '' then
    Exit(MsgFmt(SR_CFG_NEED_PROFILE_FMT, [APlatform, Disponibles]));
  Quitar := EsPalabraQueQuita(Perfil);
  if not Quitar then
  begin
    if BadProfileName(Perfil) then // la regla de la puerta de build y paserver
      Exit(MsgFmt(SR_PASERVER_NAME_FMT, [Perfil]));
    // uno de la lista, con SU nombre: es el que se escribe en el .dproj (2an)
    var Elegido := PerfilDelIde(Info.Version, Perfil);
    if Elegido = '' then
      Exit(MsgFmt(SR_CONFIG_PROFILE_NOEXISTE_FMT, [Perfil, Disponibles]));
    Perfil := Elegido;
    // la gemela de set-sdk: cada .profile declara SU plataforma, y uno de
    // Windows no despliega un Linux64 (lo aceptaba, medido el 18-oct-2026)
    Result := PerfilQueNoSirve(Info.Version, Perfil, APlatform);
    // ...para una plataforma que el proyecto despliega (PlataformaDelComando)
    if Result = '' then
      Result := PlataformaNoDeclarada(ReadDproj(ADproj), APlatform, True);
    if Result <> '' then
      Exit;
  end;

  Xml := PatchLoadText(ADproj, Enc);
  // EL escritor de una propiedad de un build (Lsp.Dproj), como set-sdk
  if not PonPropiedadDelBuild(Xml, 'Profile', Perfil, APlatform, '', Quitar, Antes, Falta) then
    Exit(MensajeDeFalta(Falta, Xml, APlatform, '', 'Profile'));

  PatchSaveConSuSalto(ADproj, Xml, Enc);
  // el que el IDE tiene para la plataforma, UNO para todos sus proyectos:
  // lo que ensena su Project Manager, no este (medido con David, 24-oct-2026)
  var DelIde := ONinguno(PerfilPorDefectoDelIde(Info.Version, APlatform));
  if Quitar then
    Result := MsgFmt(SN_CONFIG_PROFILE_QUITADO_FMT,
      [APlatform, ONinguno(Antes), DelIde, Disponibles])
  else
    Result := MsgFmt(SN_CONFIG_PROFILE_PUESTO_FMT,
      [APlatform, Perfil, ONinguno(Antes), DelIde]);
end;

{ La pareja que el proyecto compila mientras nadie pide otra: sus dos
  SELECTORES (<Config Condition="'$(Config)'==''"> y el de Platform, los que
  lee Lsp.Dproj.SelectorDe), lo que deja "Activate" en el Project Manager del
  IDE. Solo lo que el proyecto declara - una configuracion suya que se
  compila (Base no) y una plataforma que tiene activa y su framework puede -,
  con el nombre que el proyecto le da. Todo o nada: con las dos, una que no
  vale no deja escrita la otra. Lo leen delphi_build y delphi_test sin config
  ni platform, el IDE y los ajustes del motor (Lsp.ConfigFabricator). }
function SetActive(const ADproj, ARawConfig, ARawPlatform: string): string;
type
  TCambio = record
    Tag, Valor, Antes: string;
    Tramo: TTramoXml;
  end;
var
  Info: TDprojInfo;
  Enc, Xml, Razon, Hecho, Ya: string;
  Cambios, Quedan: TArray<TCambio>;
  C: TCambio;

  function Pon(const ATag, AValor: string): string;
  var
    X: TCambio;
  begin
    Result := '';
    if not SelectorDe(Xml, ATag, X.Tramo) then
      Exit(MsgFmt(SR_CFG_SET_ACTIVE_SIN_SELECTOR_FMT, [TPath.GetFileName(ADproj), ATag]));
    X.Tag := ATag;
    X.Valor := AValor;
    X.Antes := ValorDeTramo(Xml, X.Tramo).Trim;
    Cambios := Cambios + [X];
  end;

begin
  if (ARawConfig.Trim = '') and (ARawPlatform.Trim = '') then
    Exit(MsgText(SR_CFG_SET_ACTIVE_NECESITA));
  Xml := PatchLoadText(ADproj, Enc);
  Info := InfoDeDproj(Xml);
  Cambios := nil;
  if ARawConfig.Trim <> '' then
  begin
    // una que declara, con SU nombre: lo que teclea el agente solo elige
    // (ConfigDelBuild, EL juez de build, test y config)
    var Cfg: string;
    Result := ConfigDelBuild(Info, ARawConfig, Cfg);
    if Result <> '' then
      Exit;
    // ...que declara: con la lista vacia el juez acepta cualquier nombre, como
    // msbuild al compilar, pero aqui se ESCRIBE (quinta ronda de Fable)
    if Length(Info.Configs) = 0 then
      Exit(MsgFmt(SR_CFG_SET_ACTIVE_SIN_CONFIGS_FMT, [TPath.GetFileName(ADproj)]));
    Result := Pon('Config', Cfg);
    if Result <> '' then
      Exit;
  end;
  if ARawPlatform.Trim <> '' then
  begin
    // las reglas del build: la que su framework puede y el proyecto tiene activa
    var Plat: string;
    Result := PlataformaDelComando(ARawPlatform, Plat);
    if Result <> '' then
      Exit;
    if not Info.CanTarget(Plat, Razon) then
      Exit(MsgEnvuelve(SR_RECHAZADO_FMT, Razon));
    Result := PlataformaNoDeclarada(Info, Plat);
    if Result <> '' then
      Exit;
    Result := Pon('Platform', Plat);
    if Result <> '' then
      Exit;
  end;
  // lo que ya era: no se escribe, ni copia (como CFG-020, la carpeta que ya
  // estaba en el search path; revision del 18-oct-2026)
  Ya := '';
  Quedan := nil;
  for C in Cambios do
    if C.Antes = C.Valor then
      Ya := IfThen(Ya = '', '', Ya + ', ') + MsgFmt(SF_CFG_SET_ACTIVE_ACTUAL_FMT, [LowerCase(C.Tag), C.Valor])
    else
      Quedan := Quedan + [C];
  if Length(Quedan) = 0 then
    Exit(MsgFmt(SN_CFG_SET_ACTIVE_YA_FMT, [TPath.GetFileName(ADproj), Ya]));
  Cambios := Quedan;
  // del ultimo al primero: las posiciones de los de delante siguen valiendo
  if (Length(Cambios) = 2) and (Cambios[0].Tramo.Ini < Cambios[1].Tramo.Ini) then
  begin
    C := Cambios[0];
    Cambios[0] := Cambios[1];
    Cambios[1] := C;
  end;
  Hecho := '';
  for C in Cambios do
  begin
    Xml := Copy(Xml, 1, C.Tramo.Ini - 1) + XmlEscape(C.Valor) + Copy(Xml, C.Tramo.Fin, MaxInt);
    Hecho := MsgFmt(SF_CFG_SET_ACTIVE_PIEZA_FMT, [LowerCase(C.Tag), C.Valor, ONinguno(C.Antes)]) +
      IfThen(Hecho = '', '', ', ' + Hecho);
  end;
  PatchSaveConSuSalto(ADproj, Xml, Enc); // backs up the .dproj to __delphi-patch first
  Result := MsgFmt(SN_CFG_SET_ACTIVE_FMT, [TPath.GetFileName(ADproj), Hecho, PlataformasQueCorrenAqui]);
end;

{ ---- set-property / remove-property / get-property (1.22.0) -------------
  UNA propiedad del .dproj por su nombre, en el grupo del build que digan
  platform y config (sin ninguno, la base), por EL escritor de Lsp.Dproj
  (PonPropiedadDelBuild): la casa del keystore de Android (PF_KeyStoreDebug,
  PF_AliasKeyDebug... en '$(Cfg_1_Android64)'!='') y de lo que venga - un
  agente con un keystore de fuera de las raices no tenia tool que lo quitase
  ni re-apuntase (21-oct-2026). El nombre lo teclea el agente, pero solo
  elige: lo que es estructura del .dproj (los selectores, las claves y sus
  banderas) tiene su comando o no se toca, y un evento de build o una opcion
  libre es texto que este servidor nunca pasa a un programa (el build los
  vacia o los niega). El VALOR no se juzga aqui: lo juzga la puerta del build
  cuando ESE build lo lea (BUILD-050), como lo que entra por delphi_upload. }

{ Lo que no es una opcion sino la ESTRUCTURA del .dproj: los selectores
  (Config, Platform: set-active), las claves de los builds que declara ESTE
  proyecto y sus banderas de plataforma (ClavesDelProyecto, el juez: Base y
  Cfg_N o como se llamen, y Base_X / Cfg_N_X; era un StartsWith('Cfg_') que
  imitaba al juez y dejaba pasar una clave renombrada), CfgParent, lo que
  identifica el proyecto (ProjectGuid, ProjectVersion, MainSource,
  FrameworkType, AppType, ProjectType, TargetedPlatforms), las propiedades
  por las que los <Import> del IDE resuelven lo que cargan (BDS, APPDATA...:
  el build las niega con BUILD-019; aqui, la segunda barrera) y los nombres
  que msbuild se reserva (MSBuild*: MSB4004 al escribir MSBuildProjectName
  en un PropertyGroup, medido el 21-oct-2026). }
function EsClaveDeEstructura(const AXml, ANombre: string): Boolean;
begin
  Result := MatchText(ANombre, ['Config', 'Platform', 'CfgParent', 'ProjectGuid',
    'ProjectVersion', 'MainSource', 'FrameworkType', 'AppType', 'ProjectType',
    'TargetedPlatforms']) or EsPropiedadReservadaDelIde(ANombre) or
    StartsText('MSBuild', ANombre);
  if Result then
    Exit;
  for var K in ClavesDelProyecto(AXml) do
    if SameText(ANombre, K) or ANombre.StartsWith(K + '_', True) then
      Exit(True);
end;

{ En que grupos del .dproj esta <ATag> y con que valor, en orden de
  documento, como lo cuenta set-output (ValorEnGrupo); '' si en ninguno. Con
  ASoloCon, una lista de rutas (un search path), solo los grupos donde una de
  sus entradas es una de esas (EsEntradaPedida). }
function DondeEsta(const AXml, ATag: string; const ASoloCon: TArray<string> = nil): string;
var
  Trozos: TArray<string>;

  function LaLleva(const AValor: string): Boolean;
  begin
    for var E in SplitPaths(AValor) do
      if EsEntradaPedida(E, ASoloCon) then
        Exit(True);
    Result := False;
  end;

begin
  Trozos := [];
  for var G in GruposDePropiedades(AXml) do
    for var T in TramosEnGrupo(AXml, ATag, G, True) do
      if (ASoloCon = nil) or LaLleva(Copy(AXml, T.Ini, T.Fin - T.Ini)) then
        Trozos := Trozos + [ValorEnGrupo(ValorDeTramo(AXml, T), G.Condicion)];
  Result := string.Join('; ', Trozos);
end;

{ ...como coletilla de una respuesta (" Set to ..."), o nada. }
function EnOtrosGrupos(const AXml, ATag: string): string;
begin
  Result := DondeEsta(AXml, ATag);
  if Result <> '' then
    Result := MsgFmt(SF_CFG_PROPERTY_DONDE_FMT, [Result]);
end;

{ Cuantos grupos del .dproj ponen <ATag>: los de DondeEsta, contados. }
function GruposQueLaPonen(const AXml, ATag: string): Integer;
begin
  Result := 0;
  for var G in GruposDePropiedades(AXml) do
    Inc(Result, Length(TramosEnGrupo(AXml, ATag, G, True)));
end;

{ El build que nombran platform y config de la llamada: la plataforma
  canonica y la configuracion con el nombre que declara el proyecto ('' =
  sin esa mitad); la negativa si no valen. }
function BuildDeLaLlamada(const AXml, ARawPlatform, ARawConfig: string;
  AEscribe: Boolean; out APlatform, AConfig: string): string;
begin
  Result := '';
  APlatform := '';
  AConfig := '';
  if ARawPlatform.Trim <> '' then
  begin
    Result := PlataformaDelComando(ARawPlatform, APlatform);
    // escribir, solo para una que el proyecto declara (leer o quitar, si)
    if (Result = '') and AEscribe then
      Result := PlataformaNoDeclarada(InfoDeDproj(AXml), APlatform, True);
    if Result <> '' then
      Exit;
  end;
  if ARawConfig.Trim <> '' then
    Result := ConfigDelBuild(InfoDeDproj(AXml), ARawConfig, AConfig);
end;

const
  // la marca con que SetProperty pregunta si el sitio que escribe es el que
  // msbuild lee: sin $( y sin ;, nada la expande ni la trocea
  VALOR_SONDA_DEL_SITIO = 'mcp-sonda-del-sitio';

function SetProperty(const ADproj, ARawName, ARawValue, ARawPlatform, ARawConfig: string;
  AQuitar: Boolean): string;
var
  Nombre, Valor, Enc, Xml, Original, Plat, Cfg, Antes, Donde, Grupo, Leido, Pisada: string;
  Falta: TFaltaDeGrupo;
begin
  Nombre := ARawName.Trim;
  if Nombre = '' then
    Exit(MsgText(SR_CFG_NEED_NAME));
  if not EsNombreDeEtiqueta(Nombre) then
    Exit(MsgFmt(SR_CFG_NAME_NO_ES_PROPIEDAD_FMT, [Nombre]));
  Xml := PatchLoadText(ADproj, Enc);
  if EsClaveDeEstructura(Xml, Nombre) then
    Exit(MsgFmt(SR_CFG_NAME_ES_ESTRUCTURA_FMT, [Nombre]));
  // un evento o una opcion libre no se PONE (su texto nunca llega a un programa aqui), pero se
  // QUITA, de donde este, como una APK_* de abajo: el build la niega (BUILD-017; vacia, BUILD-093)
  // y era CFG-133 tambien al quitarla: el agente no tenia salida (revisor del diff de la 1.35)
  if EsTextoLibreDelBuild(Nombre) then
  begin
    if not AQuitar then
      Exit(MsgFmt(SR_CFG_NAME_ES_TEXTO_LIBRE_FMT, [Nombre]));
    var Libres: TArray<string>;
    if QuitaDondeEste(Xml, Nombre, Libres) then
    begin
      PatchSaveConSuSalto(ADproj, Xml, Enc); // backs up the .dproj to __delphi-patch first
      Exit(MsgFmt(SN_CFG_TEXTO_LIBRE_QUITADO_FMT, [Nombre, Length(Libres), ONinguno(string.Join('; ', Libres))]));
    end;
  end;
  // una APK_* se puede QUITAR (es lo que pide la negativa del build), no poner;
  // y se quita de DONDE ESTE, como el build la niega donde este: la peligrosa
  // va en un grupo sin Condition tras los Import, que no es el de ningun build
  // (2-dic-2026, medido en vivo: CFG-139 "nada que quitar")
  if EsDelPaqueteDeAndroid(Nombre) then
  begin
    if not AQuitar then
      Exit(MsgFmt(SR_CFG_NAME_ES_DEL_PAQUETE_FMT, [Nombre]));
    var Valores: TArray<string>;
    if QuitaDondeEste(Xml, Nombre, Valores) then
    begin
      PatchSaveConSuSalto(ADproj, Xml, Enc); // backs up the .dproj to __delphi-patch first
      Exit(MsgFmt(SN_CFG_APK_QUITADA_FMT, [Nombre, Length(Valores), ONinguno(string.Join('; ', Valores))]));
    end;
  end;
  // una CLAVE de VerInfo_Keys no se pone como propiedad: la informacion de version sale
  // de las claves, y un <FileVersion> suelto no lo lee nada (medido en los .targets de la
  // 37.0; ProductVersion es ahi la version de RAD Studio) mientras la respuesta decia que
  // el IDE lo respeta. Quitarla si: limpia la que se escribiera antes (2-dic-2026)
  if not AQuitar and EsClaveDeVersion(Xml, Nombre) then
    Exit(MsgFmt(SR_CFG_NAME_ES_CLAVE_DE_VERSION_FMT, [Nombre]));
  Valor := ARawValue.Trim;
  if not AQuitar then
  begin
    if Valor = '' then
      Exit(MsgText(SR_CFG_NEED_VALUE));
    for var C in Valor do
      if Ord(C) < 32 then
        Exit(MsgText(SR_CFG_VALUE_CON_CONTROL));
  end;
  Result := BuildDeLaLlamada(Xml, ARawPlatform, ARawConfig, not AQuitar, Plat, Cfg);
  if Result <> '' then
    Exit;
  Original := Xml;
  if not PonPropiedadDelBuild(Xml, Nombre, Valor, Plat, Cfg, AQuitar, Antes, Falta) then
    Exit(MensajeDeFalta(Falta, Xml, Plat, Cfg, Nombre));
  Donde := NombreDelBuild(Plat, Cfg);
  Grupo := GroupCondition(Plat, ClaveDelBuild(Xml, Cfg)); // el nombrador, para decirlo
  if AQuitar then
  begin
    // sin platform ni config (todas las plataformas), tambien de donde ningun platform= ni config=
    // llega: un grupo sin la Condition de un build del IDE, o con su propia Condition; el build la
    // lee de ahi y CFG-139 decia "a group with no condition" sin salida (revisor del diff de la 1.35)
    var Generales := '';
    var DeNingunBuild: TArray<string>;
    if (Plat = '') and (Cfg = '') and QuitaDondeNingunBuildLlega(Xml, Nombre, DeNingunBuild) then
      Generales := MsgFmt(SF_CFG_QUITADA_DONDE_NINGUN_BUILD_FMT,
        [Length(DeNingunBuild), string.Join('; ', DeNingunBuild)]);
    if Xml = Original then
      Exit(MsgFmt(SN_CFG_PROPERTY_NO_ESTABA_FMT, [Nombre, Donde, Grupo, EnOtrosGrupos(Xml, Nombre)]));
    PatchSaveConSuSalto(ADproj, Xml, Enc); // backs up the .dproj to __delphi-patch first
    var Quedan := DondeEsta(Xml, Nombre); // lo que queda, dicho: aun en otros grupos, o en ninguno
    Exit(MsgFmt(SN_CFG_PROPERTY_QUITADA_FMT,
      [Nombre, Donde, Grupo, ONinguno(Antes),
       if Quedan <> '' then MsgFmt(SF_CFG_PROPERTY_SIGUE_FMT, [Quedan]) else MsgText(SF_CFG_PROPERTY_EN_NINGUNO_MAS)]) +
      Generales);
  end;
  // con el build entero nombrado, lo que msbuild lee para el: se escribe en
  // el ULTIMO grupo con esa Condition, pero un elemento con SU Condition en
  // ese grupo, o un grupo de otra forma mas abajo, gana; se dice (revisor D,
  // 21-oct-2026). Si gana el SITIO que se escribe se pregunta con una marca en
  // ese sitio, que nada expande: comparar el valor con lo leido, ya expandido,
  // daba pisada falsa con cualquier $(X) dentro (.\$(Platform)\bin; revisor
  // del paisaje de la 1.28, J3)
  Pisada := '';
  if (Plat <> '') and (Cfg <> '') then
  begin
    var Sonda := Original;
    var AntesSonda: string;
    var FaltaSonda: TFaltaDeGrupo;
    if PonPropiedadDelBuild(Sonda, Nombre, VALOR_SONDA_DEL_SITIO, Plat, Cfg, False, AntesSonda, FaltaSonda) and
       (EffectiveProperty(Sonda, Nombre, Plat, Cfg) <> VALOR_SONDA_DEL_SITIO) then
    begin
      Leido := EffectiveProperty(Xml, Nombre, Plat, Cfg);
      Pisada := MsgFmt(SF_CFG_PROPERTY_PISADA_FMT, [ONinguno(Leido)]);
    end;
  end;
  // sin el build entero (todas las plataformas, o todas las configuraciones de
  // una): un grupo mas concreto que ya la pone gana para sus builds, como en el
  // IDE, y la respuesta lo dice. Decia "for all platforms" y el build de Win64
  // Release seguia leyendo la de su grupo (A15 de la 1.29, medido)
  if ((Plat = '') or (Cfg = '')) and (GruposQueLaPonen(Xml, Nombre) > 1) then
    Pisada := Pisada + MsgFmt(SF_CFG_PROPERTY_OTROS_GRUPOS_FMT, [DondeEsta(Xml, Nombre)]);
  // un $(X) del valor que queda ENCIMA de la definicion de X: msbuild lo lee
  // vacio ahi (de arriba abajo; F2613 sin aviso, Opus en Hermes 22-oct-2026).
  // En el build pedido, o en el que el proyecto hace por defecto
  var Info := InfoDeDproj(Xml);
  var Vacias := UsadasAntesDeDefinirse(Xml, Nombre, Valor,
    IfThen(Plat <> '', Plat, Info.PlataformaPorDefecto), IfThen(Cfg <> '', Cfg, Info.ConfigPorDefecto));
  if Length(Vacias) > 0 then
  begin
    for var I := 0 to High(Vacias) do
      Vacias[I] := '$(' + Vacias[I] + ')';
    Pisada := Pisada + MsgFmt(SF_CFG_PROPERTY_ANTES_DE_DEFINIR_FMT, [string.Join(', ', Vacias), Nombre]);
  end;
  // el autoincremento cuenta en el grupo de cada build, y desde 1 si no lleva sus claves (informe de campo del
  // 26-dic-2026; E7 de la 1.39): con el build entero nombrado van con el; sin nombrarlo no se escribe en el grupo de
  // ninguno, y se nombran los que bajarian: todos sus builds, que el de por defecto puede contar ya y otro no (segundo
  // lector de la r5). Una version que acaba en 0 no baja: nada que avisar
  if SameText(Nombre, 'VerInfo_AutoIncVersion') and SameText(Valor, 'true') then
    if (Plat <> '') and (Cfg <> '') then
    begin
      var Desde := SiembraLaCuenta(Xml, Plat, Cfg);
      if Desde <> '' then
        Pisada := Pisada + MsgFmt(SF_CFG_AUTOINC_SIEMBRA_FMT, [Desde]);
      var Lleva := VersionDelProyecto(Xml, Plat, Cfg);
      if (Lleva.Clave <> '') and not Lleva.Incluida then
        Pisada := Pisada + MsgText(SF_CFG_AUTOINC_NO_INCLUIDA);
    end
    else
    begin
      const TOPE_DE_BUILDS = 6;
      var Plats, Cfgs, Bajan: TArray<string>;
      Info.SusBuilds(Plats, Cfgs);
      if Plat <> '' then
        Plats := [Plat];
      if Cfg <> '' then
        Cfgs := [Cfg];
      Bajan := [];
      for var P in Plats do
        for var C in Cfgs do
        begin
          var Copia := Xml;
          var Lleva := SiembraLaCuenta(Copia, P, C);
          if (Lleva <> '') and not Lleva.EndsWith('.0') then
            Bajan := Bajan + [NombreDelBuild(P, C) + ' (' + Lleva + ')'];
        end;
      if Length(Bajan) > 0 then
        Pisada := Pisada + MsgFmt(SF_CFG_AUTOINC_SIN_GRUPO_FMT, [string.Join(', ', Copy(Bajan, 0, TOPE_DE_BUILDS)) +
          IfThen(Length(Bajan) > TOPE_DE_BUILDS, MsgFmt(SF_FILE_Y_MAS_FMT, [Length(Bajan) - TOPE_DE_BUILDS]))]);
    end;
  // lo que ya era no se escribe, ni copia (como set-active)
  if Xml = Original then
    Exit(MsgFmt(SN_CFG_PROPERTY_YA_FMT, [Nombre, Valor, Donde, Grupo]) + Pisada);
  PatchSaveConSuSalto(ADproj, Xml, Enc); // backs up the .dproj to __delphi-patch first
  Result := MsgFmt(SN_CFG_PROPERTY_PUESTA_FMT, [Nombre, Valor, Donde, Grupo, ONinguno(Antes)]) + Pisada;
end;

function GetProperty(const ADproj, ARawName, ARawPlatform, ARawConfig: string): string;
var
  Nombre, Enc, Xml, Plat, Cfg, Valor, Donde: string;
  Info: TDprojInfo;
begin
  Nombre := ARawName.Trim;
  if Nombre = '' then
    Exit(MsgText(SR_CFG_NEED_NAME));
  if not EsNombreDeEtiqueta(Nombre) then
    Exit(MsgFmt(SR_CFG_NAME_NO_ES_PROPIEDAD_FMT, [Nombre]));
  Xml := PatchLoadText(ADproj, Enc);
  Result := BuildDeLaLlamada(Xml, ARawPlatform, ARawConfig, False, Plat, Cfg);
  if Result <> '' then
    Exit;
  // el build que se lee: el pedido y, sin pedirlo, el que el proyecto
  // compila por defecto (lo que hace delphi_build sin platform= / config=)
  Info := InfoDeDproj(Xml);
  // lo que no se pidio: el build por defecto entero, o solo su mitad
  if (Plat = '') and (Cfg = '') then
    Donde := MsgText(SF_CFG_BUILD_POR_DEFECTO)
  else if Plat = '' then
    Donde := MsgText(SF_CFG_BUILD_PLATAFORMA_POR_DEFECTO)
  else if Cfg = '' then
    Donde := MsgText(SF_CFG_BUILD_CONFIG_POR_DEFECTO)
  else
    Donde := '';
  Plat := PlataformaDelBuild(Plat, Info);
  if Cfg = '' then
    Cfg := Info.ConfigPorDefecto;
  // EL juez de una propiedad por grupos (EffectiveProperty, el del build)
  Valor := EffectiveProperty(Xml, Nombre, Plat, Cfg);
  // una CLAVE de VerInfo_Keys (FileVersion, CompanyName...) no es una propiedad: se dice
  // la de ese build, que es lo que lleva el binario. Decia "not set" de la version que
  // set-version acababa de escribir (Hermes, test completo de la 1.30.1, medido)
  var Clave: string;
  var EsClave := ClaveDeVersionDelBuild(Xml, Nombre, Plat, Cfg, Clave);
  var Tambien := '';
  if Valor = '' then
    Valor := IfThen(EsClave, MsgFmt(SF_CFG_PROPERTY_ES_CLAVE_FMT, [Nombre, Clave]),
      MsgText(SF_CFG_PROPERTY_SIN_VALOR))
  else if EsClave then
    Tambien := MsgFmt(SF_CFG_PROPERTY_TAMBIEN_CLAVE_FMT, [Nombre, Clave]);
  Result := MsgFmt(SN_CFG_PROPERTY_GET_FMT, [Nombre, Plat, Cfg, Donde, Valor, EnOtrosGrupos(Xml, Nombre)]) +
    Tambien;
end;

{ save-as (C1 de la 1.29): el "Save Project As" del IDE, medido el 7-nov-2026
  con tres copias - COPIA, no renombra: el fuente principal nuevo con su
  cabecera (TextoConNombreDeCabecera) y el .dproj nuevo como lo deja el IDE
  (DprojConOtroNombre), en la carpeta del proyecto, los dos o ninguno y sin
  pisar nada. El viejo se queda; el .res lo hace el primer build y el
  .deployproj no se copia (su carpeta remota lleva el nombre viejo). Un
  agente se quedaba sin camino: MainSource es estructura (CFG-132) y
  delphi_textedit no escribe un .dproj (informe del 7-nov). }
function GuardaComo(const ADproj, ANombre: string): string;
var
  Dir, Viejo, Nuevo, Main, MainNuevo, DprojNuevo, Texto, TextoNuevo, EncMain, Xml, EncXml: string;
begin
  Nuevo := ANombre.Trim;
  if Nuevo = '' then
    Exit(MsgText(SR_CFG_SAVE_AS_SIN_NOMBRE));
  Result := NombreDeProyectoNuevoDenegado(Nuevo);
  if Result <> '' then
    Exit;
  Dir := CarpetaDelDproj(ADproj);
  Viejo := TPath.GetFileNameWithoutExtension(ADproj);
  Xml := PatchLoadText(ADproj, EncXml);
  // el <MainSource> del nombre viejo, por EL lector (P4 de los revisores de la 1.33)
  var MainEscrito := MainSourceConNombre(Xml, Viejo);
  Main := RutaDesde(Dir, MainEscrito);
  if (MainEscrito = '') or not TFile.Exists(Main) then
    Exit(MsgFmt(SR_CFG_SAVE_AS_SIN_FUENTE_FMT, [TPath.GetFileName(ADproj), MainEscrito]));
  MainNuevo := TPath.Combine(Dir, Nuevo + TPath.GetExtension(Main));
  DprojNuevo := DprojDe(MainNuevo);
  // nunca se pisa: ni el fuente ni el proyecto de ese nombre, de ninguna clase
  // (por EL juez de delphi_create, Lsp.Scaffold.ProyectoQueYaExiste)
  Result := ProyectoQueYaExiste(Dir, Nuevo, TPath.GetExtension(Main));
  if Result <> '' then
    Exit;
  Result := WriteTargetDenied(MainNuevo);
  if Result = '' then
    Result := WriteTargetDenied(DprojNuevo);
  if Result <> '' then
    Exit;
  Texto := PatchLoadText(Main, EncMain);
  if not TextoConNombreDeCabecera(Texto, Nuevo, TextoNuevo) then
    Exit(MsgFmt(SR_CFG_SAVE_AS_SIN_CABECERA_FMT, [TPath.GetFileName(Main)]));
  var XmlNuevo := DprojConOtroNombre(Xml, Dir, Viejo, Nuevo);
  Result := FicherosTodoONada([MainNuevo, DprojNuevo],
    function: string
    begin
      // como sus origenes: su codificacion y sus saltos de linea
      PatchSaveText(MainNuevo, TextoNuevo, EncMain, False, True);
      PatchSaveText(DprojNuevo, XmlNuevo, EncXml, False, True);
      Result := '';
    end);
  if Result <> '' then
    Exit;
  Result := MsgFmt(SN_CFG_SAVE_AS_FMT, [TPath.GetFileName(MainNuevo), TPath.GetFileName(DprojNuevo),
    TPath.GetFileName(Main), TPath.GetFileName(ADproj)]);
end;

{ Los parametros de CADA comando, ademas de project y command. Uno que no es
  del comando se dice: set-output con path=".\bin" contestaba "puesto en
  Compiled" (su valor por defecto) ignorando lo que se pidio (sexta revision).
  En UNA tabla: el comando que se anada lleva su fila, y nada mas. La regla
  es la de todas las tools de varios modos (Lsp.Guard.ParametroQueNoVa); el
  section por defecto no cuenta como enviado (septima revision). }
const
  { los comandos de delphi_config con sus parametros: EL juez de cuales hay (la negativa de uno
    que no lo es, CFG-084, se compone de aqui: era una tercera lista a mano y no tenia los de
    W24) y de que parametros lleva cada uno (ParametroQueSobra) }
  COMANDOS_DE_CONFIG: array [0 .. 51] of string = (
    'view', 'section',
    'add-platform', 'platform sdk profile',
    'remove-platform', 'platform',
    'set-output', 'output',
    'add-searchpath', 'platform path paths',
    'remove-searchpath', 'platform path paths',
    'add-deployfile', 'platform path remotedir config',
    'remove-deployfile', 'platform path config',
    'set-version', 'version include',
    'set-sdk', 'platform sdk',
    'set-profile', 'platform profile',
    'set-active', 'config platform',
    'set-property', 'name value platform config',
    'remove-property', 'name platform config',
    'get-property', 'name platform config',
    'add-requires', 'requires',
    'add-unit', 'path paths autocreate',
    'remove-unit', 'path',
    'add-resource', 'path name value',
    'remove-resource', 'path',
    'add-jar', 'path',
    'remove-jar', 'path',
    'fix-references', '',
    'save-as', 'name',
    'add-project', 'path',
    'remove-project', 'path');


function ParametroQueSobra(const ACmd: string; const P: TDelphiConfigParams;
  out ASuyos, AVaCon: string): string;
begin
  Result := ParametroQueNoVa(IfThen(ACmd = '', CFG_COMANDO_POR_DEFECTO, ACmd), COMANDOS_DE_CONFIG,
    ['platform', P.Platform, '', 'sdk', P.Sdk, '', 'profile', P.Profile, '',
     'path', P.Path, '', 'paths', P.Paths, '', 'section', P.Section, CFG_SECTION_POR_DEFECTO,
     'remotedir', P.RemoteDir, '', 'version', P.Version, '',
     'include', IfThen(P.Include, 'true'), '',
     'output', P.Output, '', 'requires', P.Requires, '',
     'config', P.Config, '', 'name', P.Name, '', 'value', P.Value, '',
     'autocreate', P.AutoCreate, ''], ASuyos, AVaCon);
end;

function TDelphiConfigTool.ExecuteWithParams(const Params: TDelphiConfigParams): string;
var
  Cmd, Proj, Sibling: string;
  Rutas: TArray<string>;
begin
  if Params.Project.Trim = '' then
    Exit(MsgText(SR_CFG_DELPHI_CONFIG_NECESITA_PROJECT));
  Cmd := SinMayusculas(Params.Command.Trim);
  // un parametro que no es de este comando se dice, no se ignora
  var Suyos, VaCon: string;
  var Sobra := ParametroQueSobra(Cmd, Params, Suyos, VaCon);
  if Sobra <> '' then
    Exit(MsgFmt(SR_CONFIG_NO_ES_DEL_COMANDO_FMT, [Sobra, IfThen(Cmd = '', CFG_COMANDO_POR_DEFECTO, Cmd),
      IfThen(Cmd = '', CFG_COMANDO_POR_DEFECTO, Cmd), ONinguno(Suyos)]) + VaCon);
  // view y get-property solo LEEN el .dproj (y valen en un proyecto de
  // REFERENCIA); todo lo demas lo escribe y pasa por la puerta de escritura.
  // Que comando lee lo dice LA tabla de accesos, la de la credencial de solo
  // lectura (ComandoQueLee): esta tenia su lista al lado (B6 de la 1.23)
  if ComandoQueLee('delphi_config', Cmd) then
    Result := ReadPathDenied(Params.Project)
  else
    Result := WriteTargetDenied(Params.Project);
  if Result <> '' then
    Exit;
  // la carpeta del proyecto en vez de su .dproj: el LSP-016 nombra los de dentro
  Result := CarpetaEnVezDeFichero(Params.Project, PROJECT_EXTS);
  if Result <> '' then
    Exit;
  if not TFile.Exists(Params.Project) then
  begin
    Result := NoEsFichero(Params.Project, MsgFmt(SR_CFG_NO_EXISTE_PROYECTO_FMT, [Params.Project]), PROJECT_EXTS);
    // un GRUPO que no esta, al anadirle un proyecto: como nace uno. CFG-094 lo trataba como un proyecto mal
    // escrito, y los dos tests de cliente de la 1.38 tardaron seis llamadas en tener un grupo
    if SameText(Cmd, 'add-project') and EsGrupoDeProyectos(Params.Project) then
      Result := Result + MsgText(SF_GRUPO_COMO_NACE);
    Exit;
  end;
  // Arriving with the .dpr in hand is the common case - delphi_create's own
  // schema says its "project" takes ".dpr (or .dproj)". `view` used to answer
  // for it anyway, with an empty framework, no platforms, no configurations
  // and a cheerful crossPlatform "yes": an answer shaped like knowledge that
  // was not (field round 8). Configuration lives in the .dproj, so resolve
  // the sibling - and when there is none, say that instead of inventing.
  Proj := Params.Project;
  // Un GRUPO no es un proyecto: view contestaba como si fuera uno vacio (el
  // mismo "conocimiento inventado" que el .dpr suelto de arriba), y una
  // orden de escritura lo habria tocado como un .dproj (26-sep-2026).
  if EsGrupoDeProyectos(Proj) then
  begin
    if (Cmd = '') or (Cmd = CFG_COMANDO_POR_DEFECTO) then
    begin
      // view de un GRUPO no tiene secciones: section se ignoraba (septima
      // revision). La misma regla, con la fila del grupo
      var SuyosG, VaConG: string;
      var SobraG := ParametroQueNoVa(CFG_COMANDO_POR_DEFECTO, [CFG_COMANDO_POR_DEFECTO, ''],
        ['section', Params.Section, CFG_SECTION_POR_DEFECTO], SuyosG, VaConG);
      if SobraG <> '' then
        Exit(MsgFmt(SR_CONFIG_NO_ES_DEL_COMANDO_FMT, [SobraG, 'view (.groupproj)',
          'view (.groupproj)', ONinguno('')]) + VaConG); // no toma ninguno
      Exit(ViewGroup(Proj));
    end;
    // Las de un grupo (1.6.0): add-project y remove-project escriben lo que
    // "Add existing project" del IDE; fix-references re-apunta lo que ya no
    // esta donde dice. El proyecto de "path" solo se NOMBRA.
    if MatchText(Cmd, ['add-project', 'remove-project', 'fix-references']) then
    begin
      if Cmd = 'fix-references' then
        Exit(ArreglaReferencias(Proj));
      if Params.Path.Trim = '' then
        Exit(MsgText(SR_GRUPO_NECESITA_PATH));
      // completa o RELATIVA a la carpeta del grupo, que es como el grupo las
      // lista: por EL resolutor de la tool, como add-unit (las dos llegaban
      // crudas a TPath.GetFullPath, que resuelve contra la carpeta del PROCESO).
      // La que ENTRA, ademas, por el juez de su texto (RutaQueEntra, K8); la
      // que se quita, tal como la lista el grupo
      var RutaProyecto: string;
      if Cmd = 'add-project' then
        Result := RutaQueEntra(TPath.GetDirectoryName(Proj), Params.Path, True, RutaProyecto)
      else
        Result := RutaEnLaCarpeta(TPath.GetDirectoryName(Proj), Params.Path, Params.Path, RutaProyecto);
      if Result <> '' then
        Exit;
      // add-project lee el .dproj que entra; remove-project solo quita la
      // entrada tal como la lista el grupo (uno movido fuera, o que ya no esta)
      if Cmd = 'add-project' then
      begin
        Result := ReadPathDenied(RutaProyecto);
        if Result <> '' then
          Exit;
      end;
      EnterFileEdit;
      try
        if Cmd = 'add-project' then
          Result := AnadeProyectoAGrupo(Proj, RutaProyecto)
        else
          Result := QuitaProyectoDeGrupo(Proj, RutaProyecto);
      finally
        LeaveFileEdit;
      end;
      Exit;
    end;
    Exit(MsgFmt(SR_CONFIG_GROUP_FMT, [TPath.GetFileName(Proj), Cmd]));
  end;
  if EsFuentePrincipal(Proj) then
  begin
    Sibling := DprojDe(Proj);
    if TFile.Exists(Sibling) then
      Proj := Sibling
    else if not MatchText(Cmd, ['', CFG_COMANDO_POR_DEFECTO, 'add-unit', 'remove-unit', 'add-requires']) then
      Exit(MsgFmt(SR_CONFIG_NO_DPROJ_FMT,
        [TPath.GetFileName(Proj), TPath.GetFileName(Sibling)]));
  end;
  // Y lo que no es un proyecto no se lee ni se escribe como si lo fuera.
  if not EsProyectoOSuFuente(Proj) then
    Exit(MsgFmt(SR_CONFIG_NOT_PROJECT_FMT, [TPath.GetFileName(Proj)]));
  if (Cmd = '') or (Cmd = CFG_COMANDO_POR_DEFECTO) then
    Exit(ViewConfig(Proj, Params.Section));
  if Cmd = 'get-property' then
    Exit(GetProperty(Proj, Params.Name, Params.Platform, Params.Config));

  // add-unit: la .pas, completa o RELATIVA a la carpeta del proyecto (como la
  // escribe el propio .dproj y como la toman sus hermanos search path y
  // deploy), por EL resolutor de esta tool (RutaEnLaCarpeta). Pasaba cruda a
  // la puerta, que niega una relativa (GUARD-021), y a TPath.GetFullPath, que
  // la resolvia contra la carpeta del PROCESO (informe de campo del
  // 3-dic-2026: remove-unit la aceptaba y add-unit no). remove-unit, por el
  // MISMO resolutor: la pasaba cruda al nucleo, que no recortaba los blancos
  // (CFG-036 de " ..\X.pas "), quitaba una a medias que add-unit niega
  // (CFG-109) y lanzaba con un caracter que no vale en una ruta (SYS-011,
  // K6 del cierre de la 1.31). La que entra pasa ademas el juez de su texto
  // (RutaQueEntra, K8); la que se quita no: va tal como la lista el proyecto,
  // con un ';' tambien
  var RutaUnidad := '';
  // add-unit: path y paths (una LISTA, W21 de la 1.35), por EL lector de las dos (RutasDeSearchPath)
  // y cada una por el resolutor y el juez de su texto
  var RutasUnidades: TArray<string> := [];
  if Cmd = 'add-unit' then
  begin
    var Pedidas: TArray<string>;
    Result := RutasDeSearchPath(Params, Pedidas);
    if Result <> '' then
      Exit;
    for var Pedida in Pedidas do
    begin
      var Una := '';
      Result := RutaQueEntra(TPath.GetDirectoryName(Proj), Pedida, True, Una);
      if Result <> '' then
        Exit;
      RutasUnidades := RutasUnidades + [Una];
    end;
    if Length(RutasUnidades) > 0 then
      RutaUnidad := RutasUnidades[0];
  end
  else if MatchText(Cmd, ['remove-unit', 'remove-resource', 'remove-jar']) and (Params.Path.Trim <> '') then
  begin
    Result := RutaEnLaCarpeta(TPath.GetDirectoryName(Proj), Params.Path, Params.Path, RutaUnidad);
    if Result <> '' then
      Exit;
  end
  // add-resource (W24) y add-jar: el fichero, como el de add-unit (el resolutor y el juez de su texto)
  else if MatchText(Cmd, ['add-resource', 'add-jar']) and (Params.Path.Trim <> '') then
  begin
    Result := RutaQueEntra(TPath.GetDirectoryName(Proj), Params.Path, True, RutaUnidad);
    if Result <> '' then
      Exit;
  end;

  // add-unit juzga la raiz de un designer contra la tabla de su marco
  // (Lsp.ProjectUnits.JuzgaRaizDeDiseno), y la tabla se espera FUERA del
  // cerrojo, como la del disenador: dentro se paraban todas las ediciones
  // del servidor mientras se generaba. Sin ella, lo que no se sepa se dice
  for var Unidad in RutasUnidades do
    if ReadPathDenied(Unidad) = '' then
      for var D in DesignersDeUnidad(Unidad) do
        if TFile.Exists(D) then
        begin
          var Falta: TFaltaTabla;
          MetaTable(EsDesignerFmx(D), Falta);
          Break;
        end;

  // add-unit y fix-references cogen el cerrojo ELLOS (AddProjectUnit, y
  // RenameProjectUnit por cada unidad re-apuntada), y lo que es la raiz de un
  // designer por su cadena - el motor, si sale de la unidad - lo juzgan antes
  // (PrejuzgaRaiz). Dentro del de la tool se juzgaba con todas las escrituras
  // del servidor paradas (V177 de la 1.23.1, medido: 1,91 s de los 2,33 de un
  // add-unit). fix-references de un grupo ya iba sin el (ArreglaReferencias)
  if Cmd = 'add-unit' then
  begin
    if Length(RutasUnidades) = 0 then
      Exit(MsgText(SR_UNIT_NEED_PATH));
    // la unit solo se NOMBRA y la pregunta es la de LEER (una de una
    // referencia o de vendor va al .dpr propio y no se le escribe nada;
    // duodecima revision, r12a); todas antes de tocar nada
    Result := WriteTargetDenied(Params.Project);
    for var Unidad in RutasUnidades do
      if Result = '' then
        Result := ReadPathDenied(Unidad);
    if Result <> '' then
      Exit;
    // sin decirlo, como el IDE: un form o un data module se crea al arrancar
    var AutoCrea := True;
    if (Params.AutoCreate.Trim <> '') and not LeeSiNo(Params.AutoCreate, AutoCrea) then
      Exit(MsgFmt(SR_CREATE_AUTOCREATE_NO_ES_SINO_FMT, [Params.AutoCreate.Trim]));
    if Length(RutasUnidades) > 1 then
      Exit(AddProjectUnits(Params.Project, RutasUnidades, AutoCrea));
    Exit(AddProjectUnit(Params.Project, RutaUnidad, rdDesconocida, AutoCrea));
  end;
  if Cmd = 'fix-references' then
    Exit(ArreglaReferencias(Params.Project));
  // Resources and Images (W24 de la 1.35): cogen el cerrojo ellos, como add-unit; el fichero que
  // entra se LEE (va dentro del exe) y el proyecto se escribe
  // ...y Libraries (V34 de la 1.41): el .jar entra en el .apk
  if MatchText(Cmd, ['add-resource', 'remove-resource', 'add-jar', 'remove-jar']) then
  begin
    var EsJar := MatchText(Cmd, ['add-jar', 'remove-jar']);
    if RutaUnidad = '' then
      Exit(if EsJar then MsgText(SR_JAR_NEED_PATH) else MsgText(SR_RECURSO_NEED_PATH));
    Result := WriteTargetDenied(Params.Project);
    if (Result = '') and MatchText(Cmd, ['add-resource', 'add-jar']) then
      Result := ReadPathDenied(RutaUnidad);
    if Result <> '' then
      Exit;
    if EsJar then
      Exit(ProjectJar(Params.Project, RutaUnidad, Cmd = 'remove-jar'));
    if Cmd = 'add-resource' then
      Exit(AddProjectResource(Params.Project, RutaUnidad, Params.Name, Params.Value));
    Exit(RemoveProjectResource(Params.Project, RutaUnidad));
  end;
  // ficheros NUEVOS a su lado: el proyecto no se toca (bajo el cerrojo de las
  // ediciones, como ellas)
  if Cmd = 'save-as' then
  begin
    EnterFileEdit;
    try
      Exit(GuardaComo(Proj, Params.Name));
    finally
      LeaveFileEdit;
    end;
  end;

  // Todo lo demas ESCRIBE el .dproj leyendolo, cambiandolo y guardandolo, asi
  // que va bajo el mismo cerrojo que las demas ediciones: dos agentes tocando
  // la configuracion del mismo proyecto a la vez perdian el cambio de uno con
  // exito reportado (medido 2026-09-20, bateria de concurrencia).
  EnterFileEdit;
  try
    if Cmd = 'add-platform' then
    begin
      // Anadir un destino a un proyecto es UN gesto: el dialogo del IDE pide
      // plataforma, perfil y SDK a la vez. Si el agente los trae, se dejan
      // puestos aqui mismo en vez de exigir dos llamadas mas. Y un gesto es
      // TODO O NADA: un SDK o un perfil que no valen dejaban la plataforma
      // anadida con el rechazo detras (medio gesto; visto al endurecer
      // test_sdk el 26-sep, David: "si ya tenemos el rechazo, la quitamos").
      // El .dproj vuelve byte a byte, como una tanda.
      var Foto: TFotoDeFicheros;
      Foto.Toma([Proj]);
      Result := AddPlatform(Proj, Params.Platform);
      if not EsFallo(Result) then
      begin
        var Pega := '';
        // un paso que LANZA es un fallo como el que se devuelve: se saltaba
        // el deshacer y la plataforma quedaba anadida (segunda revision,
        // 27-sep-2026; el grupo que falta ya no lanza: MensajeDeFalta)
        try
          if Params.Sdk.Trim <> '' then
            Pega := SetSdk(Proj, Params.Platform, Params.Sdk);
          if (Params.Profile.Trim <> '') and not EsFallo(Pega) then
            AnadeLinea(Pega, SetProfile(Proj, Params.Platform, Params.Profile));
        except
          on E: Exception do
            Pega := MsgExcepcion(E.ClassName, E.Message);
        end;
        var Rechazo := '';
        for var L in LineasDelTexto(Pega) do
          // EsFallo, no EsRechazo: un INTERNAL (sin RAD Studio para el
          // SDK) dejaba la plataforma anadida sin deshacer (revision
          // 27-sep-2026)
          if EsFallo(L) then
            Rechazo := L;
        if Rechazo <> '' then
        begin
          Result := Foto.Deshaz(Rechazo + ' ' + MsgText(SN_CONFIG_ADDPLATFORM_NADA), Rechazo);
        end
        else if Pega <> '' then
          Result := Result + sLineBreak + Pega;
      end;
    end
    else if Cmd = 'remove-platform' then
      Result := RemovePlatform(Proj, Params.Platform)
    else if Cmd = 'set-output' then
      Result := SetOutput(Proj, Params.Output)
    else if Cmd = 'add-searchpath' then
    begin
      Result := RutasDeSearchPath(Params, Rutas);
      if Result = '' then
        Result := AddSearchPath(Proj, Params.Platform, Rutas);
    end
    else if Cmd = 'remove-searchpath' then
    begin
      Result := RutasDeSearchPath(Params, Rutas);
      if Result = '' then
        Result := RemoveSearchPath(Proj, Params.Platform, Rutas);
    end
    else if Cmd = 'add-deployfile' then
      Result := AddDeployFile(Proj, Params.Platform, Params.Path, Params.RemoteDir, Params.Config)
    else if Cmd = 'remove-deployfile' then
      Result := RemoveDeployFile(Proj, Params.Platform, Params.Path, Params.Config)
    else if Cmd = 'set-version' then
      Result := SetVersion(Proj, Params.Version, Params.Include)
    else if Cmd = 'set-sdk' then
      Result := SetSdk(Proj, Params.Platform, Params.Sdk)
    else if Cmd = 'set-profile' then
      Result := SetProfile(Proj, Params.Platform, Params.Profile)
    else if Cmd = 'set-active' then
      Result := SetActive(Proj, Params.Config, Params.Platform)
    else if (Cmd = 'set-property') or (Cmd = 'remove-property') then
      Result := SetProperty(Proj, Params.Name, Params.Value, Params.Platform, Params.Config,
        Cmd = 'remove-property')
    else if Cmd = 'add-requires' then
    begin
      Result := WriteTargetDenied(Params.Project);
      if Result = '' then
        Result := AddPackageRequires(Params.Project, Params.Requires);
    end
    else if Cmd = 'remove-unit' then
    begin
      if Params.Path.Trim = '' then
        Exit(MsgText(SR_UNIT_NEED_PATH));
      Result := WriteTargetDenied(Params.Project);
      // la ruta es la ENTRADA que se quita, tal como la lista el proyecto, y
      // no se lee ni se escribe: una de fuera (BUILD-050 pide quitarla) o que
      // ya no existe se quita igual (21-oct-2026; el nucleo no la abre si
      // esta fuera). add-unit y fix-references, arriba, fuera de este cerrojo.
      // Ya resuelta desde la carpeta del proyecto (RutaUnidad, arriba)
      if Result <> '' then
        Exit;
      Result := RemoveProjectUnit(Params.Project, RutaUnidad);
    end
    else if (Cmd = 'add-project') or (Cmd = 'remove-project') then
      Result := MsgFmt(SR_GRUPO_SOLO_GRUPO_FMT, [Cmd, TPath.GetFileName(Proj)])
    else
      Result := MsgFmt(SR_CFG_COMMAND_DEBE_SER_FMT, [ComandosDeLaTabla(COMANDOS_DE_CONFIG)]);
  finally
    LeaveFileEdit;
  end;
end;

initialization
  TMCPRegistry.RegisterTool('delphi_config',
    function: IMCPTool begin Result := TDelphiConfigTool.Create; end);

end.
