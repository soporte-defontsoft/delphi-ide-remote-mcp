unit Bat.Paisaje137Resto;

{ 1.37.0: lo demas que encontro la pasada del paisaje sobre todo src (cierre-1-37-0 del vault), medido el
  22-dic-2026.

    E5 adb devices y discover con un adb que falla: su fallo, no una lista vacia
    A4 un changeset que falla tras un move que solo cambia mayusculas: el fichero vuelve con su nombre
    A6 delphi_list dirs=true de una carpeta que no se deja listar: GUARD-040, como en el modo de ficheros
    C3 view ensena el SDK que toma el build cuando el IDE no tiene uno por defecto: el unico instalado; con dos, ninguno
    A5 purgar lo mio con un enlace dentro que lleva a la papelera de otro: se purga, y lo de detras ni se toca
    E6 un perfil quitado y vuelto a dar (otra maquina): el nodo de escritorio se vuelve a subir
  (E4, el plazo de git con LFS, se midio a mano: pide una descarga de mas de un minuto)

  De tests\python\test_paisaje_137_resto.py. }

interface

implementation

uses
  Bat.Web, System.SysUtils, Lsp.Papelera, Bat.Ide, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  SDK = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup><Profile_platform>OSXARM64</Profile_platform></PropertyGroup></Project>'#10;

type
  TPaisaje137Resto = class(TPrueba)
  strict private
    LOG: string;
    Perfil_2: string;
    P: string;
    function SdkLeido: TArray<string>;
    function Sube: Boolean;
  public
    procedure Mide; override;
  end;

function TPaisaje137Resto.SdkLeido: TArray<string>;
begin
  var M := TRegEx.Match(Llama('delphi_config', ['command', 'view', 'project', P]), '\{[^{}]*OSXARM64[^{}]*\}');
  Result := Todas((if M.Success then M.Value else ''), '"sdk(?:Source)?":"([^"]*)"');
end;

function TPaisaje137Resto.Sube: Boolean;
begin
  var Antes := Length(Lineas(BytesDe(LOG)));
  Llama('delphi_desktop', ['command', 'status', 'profile', Perfil_2], 180);
  Result := Alguno(Copy(Lineas(BytesDe(LOG)), Antes, MaxInt), function(const X: string): Boolean
begin
  Result := X.Contains('--put') and X.Contains('McpDesktopNode.exe') and not X.Contains('.job');
end);
end;

procedure TPaisaje137Resto.Mide;
begin
  var LA_BASE := Larga(Base);
  var J := LA_BASE + '\jail';
  CreaCarpeta(J);
  // un "servidor de adb" que cuelga a todo el que llama: adb no puede hablar con su demonio
  var Falso := TOyente.Create('FAIL0004nope');
  Arranca(['DELPHI_MCP_ROOTS=' + J, 'DELPHI_MCP_ALLOW_REMOTE_RUN=1', 'DELPHI_MCP_ADB_DEVICES=all',
    'ANDROID_ADB_SERVER_PORT=' + Falso.Puerto.ToString], 300, '', '', 'paisaje-137-resto');
  try
    // E5
    var R := Llama('delphi_adb', ['command', 'devices'], 120);
    if Es(R, SR_ADB_NO_SDK) then
      Writeln('NOTA: E5 no se mide: sin adb en esta maquina')
    else
    begin
      Check('E5 adb devices con un adb que no llega a su servidor: el fallo de adb (ROJO: devices [])',
        (Abre(R, SR_ADB_FALLO_FMT) or Abre(R, SR_ADB_FALLO_SIN_TEXTO_FMT)) and not R.Replace(' ', '').Contains('"devices":[]'),
        Copy(R, 1, 500));
      R := Llama('delphi_adb', ['command', 'discover'], 120);
      Check('E5 ...y discover, que tiene su rama', Abre(R, SR_ADB_FALLO_FMT) or Abre(R, SR_ADB_FALLO_SIN_TEXTO_FMT),
        Copy(R, 1, 500));
    end;
    // A4
    var F := J + '\ufoo.pas';
    EscribeCrudo(F, 'unit ufoo;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
    var X := J + '\x.txt';
    EscribeCrudo(X, 'uno'#13#10);
    var Cid := IdDeChangeset(Llama('delphi_changeset', ['command', 'begin']));
    Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'move', 'path', F, 'dest', J + '\UFoo.pas']);
    Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'edit', 'path', X, 'old', 'uno', 'new', 'dos']);
    P := Llama('delphi_changeset', ['command', 'preview', 'id', Cid]);
    var Preso3 := Cogido(X, True); // leer si: el lote tiene que llegar a escribir
    try
      R := Llama('delphi_changeset', ['command', 'commit', 'id', Cid]);
    finally
      Preso3.Free;
    end;
    var LosNombres := LosQue(Nombres(J), function(const N: string): Boolean
begin
  Result := (N.ToLower = 'ufoo.pas');
end);
    Check('A4 el lote falla tras un move de mayusculas: ufoo.pas vuelve con su nombre (ROJO: se quedaba UFoo.pas)',
      P.Contains('"unresolved":0') and Fallo(R) and Iguales(LosNombres, ['ufoo.pas']),
      Dice([Cola(P, 200), Copy(R, 1, 300), Junta(LosNombres)]));
    // A6
    var C := J + '\cerrada';
    CreaCarpeta(C + '\hija');
    Ilegible(C, True);
    try
      R := Llama('delphi_list', ['root', C, 'dirs', True]);
    finally
      Ilegible(C, False);
    end;
    Check('A6 dirs=true de una carpeta que no se deja listar: GUARD-040 (ROJO: total 0)', Fallo(R) and
      Es(R, SR_GUARD_CARPETA_ILEGIBLE_FMT), Copy(R, 1, 300));
    R := Llama('delphi_list', ['root', C, 'dirs', True]);
    Check('A6 control: listable, su hija', R.Contains('hija') and not Fallo(R), Copy(R, 1, 300));
  finally
    Cierra(Srv);
    Falso.Free;
  end;
  // C3: sin tocar el registro: ninguna plataforma de Apple tiene aqui un Default_ del IDE; si lo tuviera, NOTA
  var C3 := LA_BASE + '\c3';
  CreaCarpeta(C3);
  var Ad := AppdataPerfil(LA_BASE, 'x', '127.0.0.1', 'OSXARM64');
  var Host := '127.0.0.1';
  var Dv := Ad + '\Embarcadero\BDS\' + VersionDelIde;
  Arranca(['DELPHI_MCP_ROOTS=' + C3, 'APPDATA=' + Ad, 'DELPHI_MCP_REMOTE_HOSTS=' + Host], 300, '',
    CopiaExe(LA_BASE + '\srv3', []), 'paisaje-137-sdk');
  P := C3 + '\PSdk\PSdk.dproj';
  Llama('delphi_create', ['kind', 'project-console', 'name', 'PSdk', 'dir', ExtractFileDir(P)], 120);
  Llama('delphi_config', ['command', 'add-platform', 'project', P, 'platform', 'OSXARM64']);
  var Antes := SdkLeido;
  // (si la vista falla o cambia de forma, [] : no es "ya tiene uno", es que no se ve)
  Check('C3 fixture: la vista dice el SDK de OSXARM64 y de donde sale', Length(Antes) = 2, Junta(Antes));
  if (Length(Antes) = 2) and not Iguales(Antes, ['', 'none']) then
    Writeln(Format('NOTA: C3 no se mide: esta maquina ya tiene un SDK para OSXARM64 (%s)', [Junta(Antes)]))
  else
  begin
    EscribeCrudo(Dv + '\mcpvuno.sdk', AUtf8(SDK));
    var Uno := SdkLeido;
    EscribeCrudo(Dv + '\mcpvdos.sdk', AUtf8(SDK));
    Check('C3 view: el unico SDK instalado, el que toma el build (ROJO: none); con dos, ninguno',
      Iguales(Uno, ['mcpvuno.sdk', 'installed']) and Iguales(SdkLeido, ['', 'none']), Dice([Junta(Uno), Junta(SdkLeido)]));
  end;
  // A5
  var A5 := LA_BASE + '\a5';
  var Srv5 := LA_BASE + '\srv5';
  CreaCarpeta(A5);
  var Exe_ := CopiaExe(Srv5, []);
  var Puerto := PuertoLibre;
  EscribeDos(Srv5 + '\settings.ini', Format('[Workspace.Bateria]'#10'Token=bateria-resto'#10'Roots=%s'#10, [A5]));
  ArrancaHttp(Puerto, ['DELPHI_MCP_ROOTS=' + A5, 'DELPHI_MCP_BIND_IP=127.0.0.1'], Exe_);
  var Cli: TCliente := Cliente(Puerto, 'bateria-resto', 120, 'alice');
  var Alice: TCliente := Cli;
  var Bob: TCliente := OtraSesion(Cli, 'bob');
  var DeBob := A5 + '\debob\z.txt';
  var Mia := A5 + '\mia';
  CreaCarpeta(ExtractFileDir(DeBob));
  CreaCarpeta(Mia);
  EscribeCrudo(DeBob, 'de bob');
  Bob.Call('delphi_delete', ['path', DeBob]);
  var Copia := Copias(ExtractFileDir(DeBob), 'z.txt', CAJON_BORRADOS)[0];
  Ejecuta(['cmd', '/c', 'mklink', '/J', Mia + '\enlace', ExtractFileDir(Copia)]);
  Alice.Call('delphi_delete', ['path', Mia]);
  var Tirada := Copias(A5, 'mia', CAJON_BORRADOS)[0];
  var Habia := EstaElNombre(Tirada + '\enlace');
  var R := Alice.Call('delphi_delete', ['path', Tirada, 'purge', True]);
  Check('A5 purgar lo mio con un enlace a la papelera de bob: se purga, y lo de bob sigue (ROJO: FILE-008)', Habia and
    Abre(R, SN_FILE_PURGED_FMT) and not Existe(Tirada) and (Crudo(Copia) = 'de bob'), Dice([Habia, Copy(R, 1, 300)]));
  // E6: el nodo es un fichero cualquiera (el stub no arranca ninguno de escritorio): solo se mira si SUBE. remove-profile
  // borra el asiento del registro de ese nombre, que no existe: no se crea nada en el del IDE
  Perfil_2 := 'mcpvresto137';
  var B6 := LA_BASE + '\e6';
  var Srv6 := B6 + '\srv';
  var Scratch := B6 + '\scratch';
  LOG := B6 + '\paclient.log';
  Exe_ := CopiaExe(Srv6, []);
  var Lanzador := NodoJunto(Srv6);
  EscribeCrudo(Srv6 + '\node\McpDesktopNode.exe', 'no es un nodo');
  CreaCarpeta(Scratch);
  Ad := AppdataPerfil(B6, Perfil_2);
  Host := '127.0.0.1';
  var Perfil := Ad + '\Embarcadero\BDS\' + VersionDelIde + '\' + Perfil_2 + '.profile';
  var Xml := Crudo(Perfil);
  Arranca(['DELPHI_MCP_ROOTS=' + B6, 'DELPHI_MCP_PACLIENT=' + PaclientFalso, 'MCP_STUB_SCRATCH=' + Scratch, 'MCP_STUB_LOG=' +
    LOG, 'MCP_STUB_RUNJOB_EXE=' + Lanzador, 'DELPHI_MCP_ALLOW_REMOTE_RUN=1', 'DELPHI_MCP_REMOTE_RUN_PROJECTS=*',
    'DELPHI_MCP_DESKTOP_HOSTS=*', 'APPDATA=' + Ad, 'DELPHI_MCP_REMOTE_HOSTS=' + Host], 300, '', Exe_, 'paisaje-137-nodo');
  var Primera := Sube;
  var Repetida := Sube;
  Llama('delphi_paserver', ['command', 'remove-profile', 'profile', Perfil_2]);
  var Quitado := not Existe(Perfil);
  for var X in Nombres(Scratch) do
    Borra(Scratch + '\' + X);
  EscribeCrudo(Perfil, Xml);
  Check('E6 el perfil quitado y dado otra vez: el nodo se vuelve a subir (ROJO: se daba por puesto)',
    Iguales([BoolToStr(Primera, True), BoolToStr(Repetida, True), BoolToStr(Quitado, True), BoolToStr(Sube, True)],
    [BoolToStr(True, True), BoolToStr(False, True), BoolToStr(True, True), BoolToStr(True, True)]),
    Dice([Primera, Repetida, Quitado]));
end;

initialization
  Apunta('paisaje_137_resto', '1.37.0: lo demas de la pasada del paisaje sobre todo src', TPaisaje137Resto);

end.
