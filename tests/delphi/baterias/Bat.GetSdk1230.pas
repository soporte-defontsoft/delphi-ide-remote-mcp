unit Bat.GetSdk1230;

{ get-sdk no pisa lo que no trajo, y lo del IDE que toca lo copia antes (V10, 1.23).

  Tres agujeros, medidos leyendo Mcp.Tools.PAServer (24-oct-2026):

    1. La guarda de distro solo actuaba con la ficha del sysroot (mcp-sdk.json)
       y las DOS distros conocidas: con una carpeta sin ficha (del IDE, de antes
       o los restos de un get-sdk que fallo), un /etc/os-release que no se lee o
       una ficha con la distro vacia, paclient bajaba encima.
    2. Un SDK que no trajo get-sdk con el nombre pedido (su .sdk, su asiento en
       el SDK Manager o su carpeta) se pisaba: el .sdk con copia, el asiento sin
       ella, y el sysroot mezclado. reseat-sdk reescribia el asiento de
       cualquier SDK Linux64, tambien los del IDE.
    3. El registro del IDE se tocaba sin copia previa: el asiento de un SDK
       (get-sdk, reseat-sdk, remove-sdk) y el de un perfil (remove-profile).

  Sin PAServer: paclient es tests/python/paclient_stub.py (DELPHI_MCP_PACLIENT), con un
  destino de mentira en su scratch (un /etc/os-release de "mcpvdiez 1", un arbol
  de gcc y un libc.so.6). APPDATA de prueba (mc.appdata_perfil). Lo UNICO de
  fuera que se toca son nombres que no existen: las carpetas mcpvdiez*.sdk de la
  carpeta de SDKs del IDE y los asientos PlatformSDKs\mcpvdiez*.sdk y
  RemoteProfiles\mcpvdiez* (como test_paserver con su perfil), recogidos al
  empezar y al salir. Nunca active=yes: el Default_Linux64 es del operador.

    G1  control: un get-sdk nuevo deja carpeta con la ficha de su distro, .sdk y asiento
    G1b lo que pide al destino y lo que lleva su .sdk es lo del Linux64.defaultsdkpaths del IDE
        (E1 de la 1.29: iba escrito en el servidor; guarda: el de antes hacia lo mismo)
    G2  un asiento que dice otra cosa se exporta ANTES (previousIdeSeatCopy: el .reg de reg.exe)
    G3  control: repetido sin cambios, el asiento ni se copia
    G4  una carpeta sin ficha con algo dentro: NEGADO (PAS-064), nada bajado ni escrito
    G5  un .sdk que no trajo get-sdk con ese nombre: NEGADO, el .sdk byte a byte
    G6  un asiento del SDK Manager con ese nombre: NEGADO, el asiento igual
    G7  una ficha sin distro: NEGADO
    G8  control: una ficha de OTRA distro: PAS-011, la guarda de siempre
    G9  un /etc/os-release que no se lee: NEGADO (PAS-065) sin crear nada
    G10 un pull que falla deja la ficha (reclamada ANTES de bajar) y el reintento entra
    G11 reseat-sdk de un SDK sin ficha: no se asienta (PAS-066); el suyo si
    G12 remove-sdk: el asiento se exporta antes (removedSeatCopy)
    G13 remove-profile: el asiento del perfil se exporta antes (PAS-067)
    G14 sdk= con lo que el formador quitaria: PAS-076, sin crear nada (F1-12 de la 1.29)

  Mutante: produccion (el build sin el arreglo): G2, G4-G7, G9, G10a, G11a, G12
  y G13 rojos.

  De tests\python\test_get_sdk_1230.py. }

interface

implementation

uses
  Winapi.Windows, System.Classes, System.Win.Registry, System.StrUtils, System.SysUtils, System.JSON, Bat.Ide, System.IOUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}


type
  TGetSdk1230 = class(TPrueba)
  strict private
    Ver, Perfiles_, Sdks, Destino, Registro, Copias_: string;
    procedure Planta(const ARel, ADatos: string);
    procedure QuitaElSdk(const ANombre: string);
    procedure RecogeLoSuyo;
    function Asiento(const ASub: string): string;
    procedure PonAsiento(const ASub: string; const AValores: TArray<string>);
    function Seat(const ANombre: string): string;
    function Ficha(const ANombre: string): TJson;
    function DeSuCarpeta(const ANombre: string): string;
    function Marca: Integer;
    function PidioBajar(ADesde: Integer): Boolean;
    function GetSdk(const AMas: array of const): string;
    function TextoReg(const ARuta: string): string;
    function SdkAjeno(const ANombre, ASysroot: string): string;
    function Negado(const R, AConstante: string; ADesde: Integer): Boolean;
    procedure ElBueno;
    procedure LosAjenos;
    procedure LoQueFalla;
    procedure ReasentarYQuitar;
  public
    procedure Mide; override;
  end;

const
  PERFIL = 'mcpvdiez';
  PREFIJO = 'mcpvdiez';   // todo lo que esta bateria crea fuera de su carpeta empieza asi
  DISTRO = 'mcpvdiez1';   // ID=mcpvdiez + VERSION_ID=1, como lo compone get-sdk

{ El destino de mentira: lo que el paclient sirve con --get. }
procedure TGetSdk1230.Planta(const ARel, ADatos: string);
begin
  var P := Destino + '\' + ARel.Replace('/', '\');
  CreaCarpeta(ExtractFileDir(P));
  EscribeCrudo(P, ADatos);
end;

{ La carpeta de un SDK de esta bateria, que esta entre los del IDE y no en el temporal: solo lo que ella o get-sdk pusieron ahi, por su
  nombre, y las carpetas ya vacias. Lo que no conozca se queda, y se dice. }
procedure TGetSdk1230.QuitaElSdk(const ANombre: string);
begin
  Exige(ANombre.StartsWith(PREFIJO) and ANombre.EndsWith('.sdk'), 'no es de esta bateria: ' + ANombre);
  var Suya := Sdks + '\' + ANombre;
  for var F in Debajo(Suya) do
    if MatchText(ExtractFileName(F), ['mcp-sdk.json', 'crtbegin.o', 'libc.so.6', 'os-release']) then
      DeleteFile(PChar(F));
  var Dentro_ := Debajo(Suya, True);
  try
    for var I := High(Dentro_) downto 0 do // las de mas adentro, primero
      if Nombres(Dentro_[I]) = nil then
        QuitaCarpeta(Dentro_[I]);
    QuitaCarpeta(Suya);
  except
    on E: Exception do
      Writeln('NOTA: ' + Suya + ' no ha quedado vacia, y la bateria solo quita lo suyo: ' + Junta(Copy(Debajo(Suya), 0, 5)));
  end;
end;

{ SOLO lo de nombre mcpvdiez*: carpetas de SDK, asientos del IDE y sus copias. }
procedure TGetSdk1230.RecogeLoSuyo;
begin
  for var N in Nombres(Sdks) do
    if N.ToLower.StartsWith(PREFIJO) and N.ToLower.EndsWith('.sdk') then
      QuitaElSdk(N);
  for var Sub in ['PlatformSDKs', 'RemoteProfiles'] do
    for var N in ClavesDelIde(Sub) do
      if N.ToLower.StartsWith(PREFIJO) then
        RegDeleteKey(HKEY_CURRENT_USER, PChar('Software\Embarcadero\BDS\' + Ver + '\' + Sub + '\' + N));
  // la cache de las baterias dura entre corridas
  for var F in Ficheros(Copias_, '*' + PREFIJO + '*') do
    Borra(F);
end;

{ Lo que dice una clave del IDE, entera y en orden ('nombre=valor'); '' si no esta. }
function TGetSdk1230.Asiento(const ASub: string): string;
begin
  Result := '';
  var R := TRegistry.Create(KEY_READ);
  var Suyos := TStringList.Create;
  try
    R.RootKey := HKEY_CURRENT_USER;
    if not R.OpenKeyReadOnly('Software\Embarcadero\BDS\' + Ver + '\' + ASub) then
      Exit;
    Result := '(vacia)';
    R.GetValueNames(Suyos);
    Suyos.Sort;
    for var N in Suyos do
      Result := Result + #10 + N + '=' + (if R.GetDataType(N) = rdInteger then R.ReadInteger(N).ToString else R.ReadString(N));
  finally
    Suyos.Free;
    R.Free;
  end;
end;

{ Un asiento con esos valores ('nombre=valor'; uno que es un numero, REG_DWORD). }
procedure TGetSdk1230.PonAsiento(const ASub: string; const AValores: TArray<string>);
begin
  Exige(ASub.Contains('\' + PREFIJO), 'esa clave no es de esta bateria: ' + ASub);
  var R := TRegistry.Create(KEY_ALL_ACCESS);
  try
    R.RootKey := HKEY_CURRENT_USER;
    Exige(R.OpenKey('Software\Embarcadero\BDS\' + Ver + '\' + ASub, True), 'no se abre ' + ASub);
    for var V in AValores do
    begin
      var Par := EnDos(V, '=');
      if (Par[1] <> '') and SonDigitos(Par[1]) and (Length(Par[1]) <> 2) then
        R.WriteInteger(Par[0], Par[1].ToInteger)
      else
        R.WriteString(Par[0], Par[1]);
    end;
  finally
    R.Free;
  end;
end;

function TGetSdk1230.Seat(const ANombre: string): string;
begin
  Result := Asiento('PlatformSDKs\' + ANombre + '.sdk');
end;

function TGetSdk1230.Ficha(const ANombre: string): TJson;
begin
  Result := TJson.De(TalCual(Sdks + '\' + ANombre + '.sdk\mcp-sdk.json'));
end;

{ Lo que hay debajo, con su contenido: para ver que nada se toco. }
function TGetSdk1230.DeSuCarpeta(const ANombre: string): string;
begin
  Result := '';
  for var F in Debajo(Sdks + '\' + ANombre + '.sdk') do
    Result := Result + F + '=' + HuellaDe(F) + #10;
end;

function TGetSdk1230.Marca: Integer;
begin
  Result := Length(Lineas(TalCual(Registro)));
end;

{ Si paclient recibio un pull de sysroot (--get=/usr/...) desde entonces. }
function TGetSdk1230.PidioBajar(ADesde: Integer): Boolean;
begin
  Result := Alguno(Copy(Lineas(TalCual(Registro)), ADesde), function(const L: string): Boolean
    begin
      Result := L.Contains('--get=/usr/');
    end);
end;

function TGetSdk1230.GetSdk(const AMas: array of const): string;
begin
  Result := Llama('delphi_paserver', Con(Dic(['command', 'get-sdk', 'profile', PERFIL]), AMas), 300);
end;

{ El .reg de reg.exe (UTF-16 con BOM) de una copia que da la respuesta: la casa sale enmascarada (<server-cache>, la cache de las baterias
  aqui). }
function TGetSdk1230.TextoReg(const ARuta: string): string;
begin
  var B := BytesDe(RutaReal(ARuta.Replace('<server-cache>', CacheDelServidor + '\DelphiLspMcp')));
  Result := if B.StartsWith(#$00FF#$00FE) then DeUtf16(B.Substring(2)) else '';
end;

function TGetSdk1230.SdkAjeno(const ANombre, ASysroot: string): string;
begin
  Result := Perfiles_ + '\' + ANombre + '.sdk';
  EscribeCrudo(Result, AUtf8('<?xml version="1.0" encoding="utf-8"?>'#10'<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10 +
    '  <PropertyGroup>'#10'    <Profile_platform>Linux64</Profile_platform>'#10'    <Profile_sysroot>' + ASysroot + '</Profile_sysroot>'#10 +
    '    <Profile_displayname>el del IDE</Profile_displayname>'#10'  </PropertyGroup>'#10'</Project>'#10));
end;

{ Negado con ESE mensaje, y sin bajar nada desde entonces. }
function TGetSdk1230.Negado(const R, AConstante: string; ADesde: Integer): Boolean;
begin
  Result := Rechazado(R) and Es(R, AConstante) and not PidioBajar(ADesde);
end;

procedure TGetSdk1230.ElBueno;
begin
  // --- G1 control ----------------------------------------------------------
  var M0 := Marca;
  var R := GetSdk([]);
  var J := TJson.De(R);
  var Suya := Sdks + '\' + DISTRO + '.sdk';
  var ElSdk := Perfiles_ + '\' + DISTRO + '.sdk';
  Check(Format('G1 control: get-sdk nuevo: %s con la ficha de su distro, su .sdk y su asiento', [DISTRO]), (J['sdk'].Txt = DISTRO + '.sdk') and
    SameText(RutaReal(J['sysroot'].Txt), Suya) and (Ficha(DISTRO)['distro'].Txt = DISTRO) and TFile.Exists(ElSdk) and (Seat(DISTRO) <> '') and
    PidioBajar(M0), Copy(R, 1, 500));
  // --- G1b lo que trae y lo que escribe es lo que dice el IDE (E1 de la 1.29). El juez es el Linux64.defaultsdkpaths de ESTA instalacion,
  // por un parser XML: sus ProfileLibrary (la del gcc, su carpeta de encima entera) son lo que se pide al destino, en su orden; en el .sdk,
  // las que estan (con la version de gcc que llego, 13 en el destino de mentira) y sus cuatro objetos de arranque y de fin
  var DelIde := TextoUtf8(RaizInstalada + '\bin\Linux64.defaultsdkpaths');
  var DelSdk := TextoUtf8(ElSdk);
  var Incluye: TFunc<Variant, string> := function(N: Variant): string
    begin
      Result := AtributoXml(N, 'Include');
    end;
  const LIBRERIAS = '//*[local-name()="ProfileLibrary"]';
  var Libs := Cada(NodosXml(DelIde, LIBRERIAS, Incluye), function(L: string): string
    begin
      Result := StringReplace(L, '$(SDKROOT)', '', []);
    end);
  var Bases := Cada(Libs, function(L: string): string
    begin
      Result := EnDos(L, '/$(GCCVERSION)')[0];
    end);
  var Pedidos := J['pulls'].TextosDe(['dir']);
  var Estan := LosQue(Cada(Libs, function(L: string): string
    begin
      Result := Suya + '\' + L.Replace('$(GCCVERSION)', '13').Trim(['/']).Replace('/', '\');
    end), function(const D: string): Boolean
    begin
      Result := TDirectory.Exists(D);
    end);
  var EnElSdk := Cada(NodosXml(DelSdk, LIBRERIAS, Incluye), function(L: string): string
    begin
      Result := RutaReal(L);
    end);
  var Objetos := True;
  for var T in ['Profile_startupobj', 'Profile_endcodeobj', 'Profile_startupobjS', 'Profile_endcodeobjS'] do
  begin
    var Texto_: TFunc<Variant, string> := function(N: Variant): string
      begin
        Result := N.text;
      end;
    var Dos := Junta(Copy(NodosXml(DelIde, '//*[local-name()="' + T + '"]', Texto_), 0, 1));
    Objetos := Objetos and (Dos <> '') and (Dos = Junta(Copy(NodosXml(DelSdk, '//*[local-name()="' + T + '"]', Texto_), 0, 1)));
  end;
  Check('G1b lo que pide al destino y lo que lleva su .sdk es lo del Linux64.defaultsdkpaths del IDE', (Libs <> nil) and Iguales(Pedidos,
    Bases) and SameText(Junta(EnElSdk), Junta(Estan)) and Objetos, Dice([Junta(Pedidos), Junta(Bases), Junta(EnElSdk), Junta(Estan),
    Objetos]));
  // --- G2 el asiento que dice otra cosa se exporta antes --------------------
  PonAsiento('PlatformSDKs\' + DISTRO + '.sdk', ['SDKDisplayName=tocado a mano por G2']);
  R := GetSdk([]);
  var Reg := TextoReg(TJson.De(R)['previousIdeSeatCopy'].Txt);
  Check('G2 un asiento que dice otra cosa se exporta ANTES de pisarlo (previousIdeSeatCopy, el .reg de reg.exe con lo de antes)',
    Reg.Contains('Windows Registry Editor') and Reg.Contains('tocado a mano por G2') and not Seat(DISTRO).Contains('tocado a mano por G2'),
    Copy(R, 1, 500));
  // --- G3 control: sin cambios, ni se copia ---------------------------------
  R := GetSdk([]);
  Check('G3 control: repetido sin cambios, el asiento ni se reescribe ni se copia', (TJson.De(R)['sdk'].Txt = DISTRO + '.sdk') and
    not R.Contains('previousIdeSeatCopy'), Copy(R, 1, 400));
  // --- G14 (F1-12 de la 1.29): un nombre que el formador cambia se dice. "Ubuntu_24.04" salia "ubuntu2404" en silencio, y el agente pedia
  // luego el build con el suyo
  M0 := Marca;
  R := GetSdk(['sdk', 'Mcpvdiez_X.1']);
  Check('G14 sdk= con lo que no es letra ni cifra: PAS-076 con el nombre que seria, nada bajado ni creado', Negado(R,
    SR_PASERVER_SDK_NOMBRE_FMT, M0) and R.Contains(PREFIJO + 'x1') and not Existe(Sdks + '\' + PREFIJO + 'x1.sdk') and
    (Seat(PREFIJO + 'x1') = ''), Copy(R, 1, 400));
  R := GetSdk(['sdk', UpperCase(PREFIJO + 'e')]);
  Check('G14 control: las mayusculas no cuentan (el IDE no las distingue): se crea en minusculas', TJson.De(R)['sdk'].Txt = PREFIJO + 'e.sdk',
    Copy(R, 1, 400));
end;

procedure TGetSdk1230.LosAjenos;
begin
  // --- G4 carpeta sin ficha con algo dentro ---------------------------------
  var B := PREFIJO + 'b';
  CreaCarpeta(Sdks + '\' + B + '.sdk\usr\lib64');
  EscribeCrudo(Sdks + '\' + B + '.sdk\usr\lib64\libc.so.6', 'la de otra distro');
  var Antes := DeSuCarpeta(B);
  var M0 := Marca;
  var R := GetSdk(['sdk', B]);
  Check('G4 una carpeta sin ficha con algo dentro: NEGADO (PAS-064), sin bajar nada ni escribir .sdk ni asiento', Negado(R,
    SR_PASERVER_SDK_AJENO_FMT, M0) and (DeSuCarpeta(B) = Antes) and not Existe(Perfiles_ + '\' + B + '.sdk') and (Seat(B) = ''), Copy(R, 1,
    400));
  // --- G5 un .sdk que no trajo get-sdk -------------------------------------
  var C := PREFIJO + 'c';
  var FicheroC := SdkAjeno(C, Base + '\sysroot-del-ide');
  Antes := Crudo(FicheroC);
  M0 := Marca;
  R := GetSdk(['sdk', C]);
  Check('G5 un .sdk que no trajo get-sdk con ese nombre: NEGADO, el .sdk byte a byte, sin carpeta ni asiento', Negado(R,
    SR_PASERVER_SDK_AJENO_FMT, M0) and (Crudo(FicheroC) = Antes) and not Existe(Sdks + '\' + C + '.sdk') and (Seat(C) = ''), Copy(R, 1, 400));
  // --- G6 un asiento del SDK Manager ---------------------------------------
  var D := PREFIJO + 'd';
  PonAsiento('PlatformSDKs\' + D + '.sdk', ['SDKName=' + D + '.sdk', 'SDKDisplayName=el del IDE', 'PlatformName=Linux64', 'PathCount=0']);
  Antes := Seat(D);
  M0 := Marca;
  R := GetSdk(['sdk', D]);
  Check('G6 un asiento del SDK Manager que no trajo get-sdk: NEGADO y el asiento igual', Negado(R, SR_PASERVER_SDK_AJENO_FMT, M0) and
    (Antes <> '') and (Seat(D) = Antes) and not Existe(Sdks + '\' + D + '.sdk'), Copy(R, 1, 400));
  // --- G7 una ficha sin distro ---------------------------------------------
  var E := PREFIJO + 'e';
  EscribeCrudo(Sdks + '\' + E + '.sdk\mcp-sdk.json', EnJson(Obj(['sdk', E, 'distro', '', 'profile', PERFIL])));
  Antes := DeSuCarpeta(E);
  M0 := Marca;
  R := GetSdk(['sdk', E]);
  Check(Format('G7 una ficha sin distro: NEGADO (nada dice que sea de %s), sin bajar nada', [DISTRO]), Negado(R, SR_PASERVER_SDK_AJENO_FMT,
    M0) and (DeSuCarpeta(E) = Antes), Copy(R, 1, 400));
  // --- G8 control: una ficha de otra distro ---------------------------------
  var G8 := PREFIJO + 'f';
  CreaCarpeta(Sdks + '\' + G8 + '.sdk');
  EscribeCrudo(Sdks + '\' + G8 + '.sdk\mcp-sdk.json', EnJson(Obj(['sdk', G8, 'distro', 'otradistro9', 'profile', 'otro'])));
  M0 := Marca;
  R := GetSdk(['sdk', G8]);
  Check('G8 control: una ficha de OTRA distro: PAS-011, la guarda de siempre, sin bajar nada', Negado(R, SR_PASERVER_SDK_OTRA_FMT, M0),
    Copy(R, 1, 400));
end;

procedure TGetSdk1230.LoQueFalla;
begin
  // --- G9 un /etc/os-release que no se lee ----------------------------------
  var Osr := Destino + '\etc\os-release';
  TFile.Move(Osr, Osr + '.fuera');
  var M0 := Marca;
  var R := GetSdk([]);
  TFile.Move(Osr + '.fuera', Osr);
  Check('G9 un /etc/os-release que no se lee: NEGADO (PAS-065), sin crear carpeta ni bajar nada', Negado(R, SR_PASERVER_SDK_SIN_DISTRO_FMT,
    M0) and not Existe(Sdks + '\' + PERFIL + '.sdk'), Copy(R, 1, 400));
  // --- G10 un pull que falla deja la ficha; el reintento entra --------------
  var G := PREFIJO + 'g';
  var Gcc := Destino + '\usr\lib\gcc';
  TDirectory.Move(Gcc, Gcc + '.fuera');
  R := GetSdk(['sdk', G]);
  TDirectory.Move(Gcc + '.fuera', Gcc);
  Check('G10a un pull que falla (sin gcc) deja la ficha de su distro, puesta ANTES de bajar, y lo dice (PAS-062)', Es(R,
    SR_PASERVER_SDK_NOGROUP_FMT) and Es(R, SN_PASERVER_SDK_RESTOS_FMT) and (Ficha(G)['distro'].Txt = DISTRO), Copy(R, 1, 400));
  R := GetSdk(['sdk', G]);
  Check('G10b control: el reintento entra en su carpeta (es suya y de su distro)', not Fallo(R) and (TJson.De(R)['sdk'].Txt = G + '.sdk') and
    not TJson.De(R).Trae('error'), Copy(R, 1, 400));
end;

procedure TGetSdk1230.ReasentarYQuitar;
begin
  // --- G11 reseat-sdk solo los que trajo get-sdk ----------------------------
  var H := PREFIJO + 'h';
  CreaCarpeta(Sdks + '\' + H + '.sdk\usr\lib64');
  SdkAjeno(H, Sdks + '\' + H + '.sdk');
  var R := Llama('delphi_paserver', ['command', 'reseat-sdk', 'sdk', H]);
  Check('G11a reseat-sdk de un SDK sin ficha (del IDE): no se asienta y lo dice (PAS-066)', (Seat(H) = '') and Es(R,
    SN_PASERVER_SDK_RESEAT_AJENO_FMT) and TJson.De(R)['seated'].EsLista and not TJson.De(R)['seated'].Trae(H), Copy(R, 1, 400));
  R := Llama('delphi_paserver', ['command', 'reseat-sdk', 'sdk', DISTRO]);
  Check('G11b control: reseat-sdk del que trajo get-sdk: se asienta', TJson.De(R)['seated'].Trae(DISTRO) and (Seat(DISTRO) <> ''), Copy(R, 1,
    400));
  // --- G12 remove-sdk exporta el asiento antes ------------------------------
  R := Llama('delphi_paserver', ['command', 'remove-sdk', 'sdk', DISTRO]);
  var Reg := TextoReg(TJson.De(R)['removedSeatCopy'].Txt);
  Check('G12 remove-sdk: el asiento se exporta ANTES de borrarlo (removedSeatCopy), y se borra', Reg.Contains('Windows Registry Editor') and
    Reg.Contains(DISTRO) and (Seat(DISTRO) = '') and TJson.De(R).Trae('removedCopy'), Copy(R, 1, 400));
  // --- G13 remove-profile exporta el asiento del perfil antes ---------------
  PonAsiento('RemoteProfiles\' + PERFIL, ['Platform=Linux64', 'HostName=127.0.0.1', 'PortNumber=64211', 'Password=00', 'LocalRoot=',
    'PathCount=0']);
  R := Llama('delphi_paserver', ['command', 'remove-profile', 'profile', PERFIL]);
  var Suyas := Ficheros(Copias_, '*-RemoteProfiles-' + PERFIL + '.reg');
  Reg := if Suyas <> nil then TextoReg(Suyas[0]) else '';
  Check('G13 remove-profile: el asiento del perfil se exporta ANTES (PAS-067, con su copia) y se borra', Es(R, SN_PAS_COPIA_DEL_ASIENTO_FMT) and
    (Length(Suyas) = 1) and Reg.Contains('127.0.0.1') and (Asiento('RemoteProfiles\' + PERFIL) = ''), Dice([Junta(Suyas), Copy(R, 1, 400)]));
end;

procedure TGetSdk1230.Mide;
begin
  Destino := Base + '\destino';
  Registro := Base + '\paclient.log';
  Planta('etc/os-release', 'NAME="Mcp V10"'#10'ID=mcpvdiez'#10'VERSION_ID="1"'#10);
  Planta('usr/lib/gcc/x86_64-linux-gnu/13/crtbegin.o', 'crtbegin de mentira');
  Planta('usr/lib/x86_64-linux-gnu/libc.so.6', 'GNU C Library release version 2.39 de mentira');
  var Ad := AppdataPerfil(Base, PERFIL, '127.0.0.1', 'Linux64');
  Arranca(['APPDATA=' + Ad, 'DELPHI_MCP_REMOTE_HOSTS=127.0.0.1', 'DELPHI_MCP_PACLIENT=' + PaclientFalso, 'MCP_STUB_SCRATCH=' + Destino,
    'MCP_STUB_LOG=' + Registro], 300, '', '', 'getsdk1230');
  Ver := VersionDelIde;
  Perfiles_ := Ad + '\Embarcadero\BDS\' + Ver;
  Copias_ := CacheDelServidor + '\DelphiLspMcp\' + CadenaDelFuente('Server/Lsp.Casa.pas', 'IDE_COPIAS_SUB') + '\' + Ver;
  // la carpeta de SDKs del IDE: la de los sysroots que ya tiene (los .sdk de verdad, copiados al APPDATA de prueba), como la pregunta el
  // servidor
  for var S in TJson.De(Llama('delphi_paserver', ['command', 'profiles']))['sdks'].TextosDe(['sysroot']) do
    if (Sdks = '') and S.ToLower.EndsWith('.sdk') then
      Sdks := ExtractFileDir(RutaReal(S));
  if (Ver = '') or (Sdks = '') then
  begin
    Check(Format('la version del IDE (%s) y su carpeta de SDKs (%s) se leen', [Repr(Ver), Repr(Sdks)]), False);
    Exit;
  end;
  RecogeLoSuyo;
  try
    ElBueno;
    LosAjenos;
    LoQueFalla;
    ReasentarYQuitar;
  finally
    Cierra(Srv);
    RecogeLoSuyo;
  end;
  var Quedan := LosQue(Nombres(Sdks) + ClavesDelIde('PlatformSDKs'), function(const N: string): Boolean
    begin
      Result := N.ToLower.StartsWith(PREFIJO);
    end);
  Check('recogido: ni carpetas mcpvdiez* en la de SDKs ni asientos', Quedan = nil, Junta(Quedan));
end;

initialization
  Apunta('get_sdk_1230', 'bateria de get-sdk (V10)', TGetSdk1230);

end.
