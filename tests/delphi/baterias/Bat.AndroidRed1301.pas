unit Bat.AndroidRed1301;

{ 1.30.1 (K2, informe de fable del 2-dic: "que el servidor lo diga en vez de un volcado de pila de MSBuild/Java"):
  BUILD-083. Un Deploy de Android con el proyecto en una unidad de red falla AL AZAR en la cadena de RAD Studio (E2312
  NoSuchFileException ...\assets, MSB4018 CopyFiles / WriteLinesToFileIfChanged; medido: 2 a 6 de cada 9 en el NAS, 0
  de 5 en un disco local). La respuesta lo dice cuando TODOS los errores los da un fichero de la instalacion
  (<RootDir>\bin) con uno de esos codigos (CODIGOS_DEL_AZAR_DE_ANDROID_EN_RED), y el proyecto esta en una unidad de
  red (EsRutaDeRed).

  Solo con DELPHI_MCP_TEST_NETDIR (una carpeta de una unidad de red conectada, como test_letras_red y test_git_jaula);
  sin ella, una nota y nada que medir.

    B1 un fallo DE VERDAD de la misma cadena en la red (un fichero de despliegue REQUERIDO que ya no esta: "Required
       local file ... not found. Deployment failed.", de CodeGear.Deployment.targets de la instalacion, sin codigo)
       no lleva la nota: es el proyecto, no el azar (medido: con la primera forma del reconocedor, que solo miraba de
       donde venian los errores, salia "it is not your project"). Hasta la 1.34.0 era un fichero NO requerido y daba
       E0004; hoy la cadena lo da por aviso y lo salta ("Local file ... not found. Skipping deployment.": medido el
       17-dic-2026 en disco local y en el NAS, con los binarios de la 1.30.1, la 1.33.0 y la 1.34.0), y solo falla
       por uno que falta si su entrada lo pide (Required, lo que lleva el binario del propio proyecto)
    B2 un error del codigo (E2003) en un Deploy en la red tampoco
    B3 6 Deploys de un FMX nuevo en la red: el que falla con los codigos del azar lleva BUILD-083, y el que sale
       no. ROJO contra produccion de antes (sin la nota) si alguno falla
    B4 (K2 MEDIDO el 3-dic-2026: lo que parecia azar es CONCURRENCIA - OTRO Deploy de Android a la vez en el mismo
       recurso, 19 de 20 mal; de uno en uno, 0 de 20) dos servidores, un FMX cada uno, tres Deploys a la vez: alguno
       cae en la cadena rota, y cada uno que cae (E0009 Cannot create file, E0018 Unable to delete directory, E2312,
       MSB4018) lleva BUILD-083. ROJO contra la 1.30.1: E0009 y E0018, los que mas salen, no estaban en su lista y
       salian sin la nota. La mitad positiva ya no espera a la suerte: se provoca
    Cualquier Deploy de la red puede caer en el azar, tambien los de B1 y B2 (medido en la primera pasada: el de B1
    dio MSB4018 WriteLinesToFileIfChanged en vez del E0004, y llevo la nota): se juzga como tal y se repite hasta ver
    el fallo que se mide

  De tests\python\test_android_red_1301.py. }

interface

implementation

uses
  System.IOUtils, Bat.Ide, System.SysUtils, Winapi.Windows, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

type
  TAndroidRed1301 = class(TPrueba)
  strict private
    Codigos: TArray<string>;
    AlAzar: Integer; // los fallos al azar vistos en toda la bateria: cualquier Deploy de la red puede dar uno
    function Proyecto_(const ANombre: string; AServidor: TCliente; const ARed: string): string;
    function DelAzar(const J: TJson): Boolean;
    function DeployHasta(const ADproj, ACodigo, AEtiqueta: string): TJson;
    procedure DosALaVez(const ARed, ARed2: string);
  public
    procedure Mide; override;
  end;

function TAndroidRed1301.Proyecto_(const ANombre: string; AServidor: TCliente; const ARed: string): string;
begin
  var D := ARed + '\' + ANombre;
  var R := AServidor.Call('delphi_create', ['kind', 'project-fmx', 'name', ANombre, 'dir', D]);
  Check(Format('preparacion: el FMX %s en la red', [ANombre]), not Fallo(R), Copy(R, 1, 200));
  Result := D + '\' + ANombre + '.dproj';
  R := AServidor.Call('delphi_config', ['command', 'add-platform', 'project', Result, 'platform', 'Android64']);
  Check(Format('preparacion: Android64 en %s', [ANombre]), not Fallo(R), Copy(R, 1, 200));
end;

function Deploy(AServidor: TCliente; const ADproj: string): TJson;
begin
  Result := TJson.De(AServidor.Call('delphi_build', ['project', ADproj, 'platform', 'Android64', 'target', 'Deploy'], 900));
end;

function Nota(const J: TJson): Boolean;
begin
  Result := Es(J['networkDriveNote'].Txt, SN_BUILD_ANDROID_RED_FMT);
end;

{ Si el Deploy fallo con la cadena rota de K2: todos sus errores, con uno de sus codigos. }
function TAndroidRed1301.DelAzar(const J: TJson): Boolean;
begin
  Result := J['success'].No and J['errors'].Algo and Todos(J['errors'].Textos, function(const E: string): Boolean
    begin
      Result := TraeAlguna(E, Codigos);
    end);
end;

{ El Deploy hasta que falle con ESE codigo (el fallo de verdad que se mide); uno que cae en el azar de la cadena se juzga como tal (lleva
  BUILD-083: la mitad positiva) y se repite. }
function TAndroidRed1301.DeployHasta(const ADproj, ACodigo, AEtiqueta: string): TJson;
begin
  for var Vuelta := 1 to 4 do
  begin
    Result := Deploy(Srv, ADproj);
    if not DelAzar(Result) then
      Break;
    Inc(AlAzar);
    Check(Format('%s: un Deploy que cayo en la cadena rota (los codigos de K2) lleva BUILD-083', [AEtiqueta]), Nota(Result),
      Copy(Result.Txt, 1, 600));
  end;
  Check(Format('preparacion %s: el Deploy falla con %s', [AEtiqueta, ACodigo]), Result['success'].No and Alguno(Result['errors'].Textos,
    function(const E: string): Boolean
    begin
      Result := E.Contains(ACodigo);
    end), Copy(Result.Txt, 1, 600));
end;

{ K2 MEDIDO: OTRO Deploy de Android a la vez en el mismo recurso rompe la cadena. Dos servidores, tres Deploys a la vez cada uno: se
  provoca (medido 19 de 20, y 6/6 + 5/6 en la sonda de recuperacion). }
procedure TAndroidRed1301.DosALaVez(const ARed, ARed2: string);
begin
  var S1 := Srv;
  var S2: TCliente := Arranca(['DELPHI_MCP_ROOTS=' + ARed2], 900, '', CopiaExe(Base + '\srv2', []), 'android-red-1301-b');
  Srv := S1; // (Arranca la toma por la de la bateria)
  var P4: TArray<string> := [Proyecto_('Rb4', Srv, ARed), Proyecto_('Rb4b', S2, ARed2)];
  // el primero de cada uno, solo (compila: asi los de la carrera son los del paquete)
  Deploy(Srv, P4[0]);
  Deploy(S2, P4[1]);
  var Res: TArray<TJson> := nil;
  var Hilos := EnHilos(2, procedure(I: Integer)
    begin
      for var Vez := 1 to 3 do
      begin
        var J := Deploy(if I = 0 then Srv else S2, P4[I]);
        TMonitor.Enter(Self);
        Res := Res + [J];
        TMonitor.Exit(Self);
      end;
    end);
  for var H in Hilos do
    H.Start;
  for var H in Hilos do
    H.Espera(3600);
  var Rotos := LosQue(Res, function(const J: TJson): Boolean begin Result := DelAzar(J); end);
  var Otros := LosQue(Res, function(const J: TJson): Boolean begin Result := not J['success'].Si and not DelAzar(J); end);
  Writeln(Format('B4: %d de %d Deploys a la vez cayeron en la cadena rota; %d fallaron con otra cosa', [Length(Rotos), Length(Res),
    Length(Otros)]));
  Check('B4 ninguno falla con otra cosa ni se queda sin respuesta', (Otros = nil) and (Length(Res) = 6), Copy(Juntos(Otros), 1, 600));
  Check('B4 dos Deploys de Android a la vez en el mismo recurso rompen la cadena: alguno cae (medido 19 de 20)', Rotos <> nil,
    Copy(Juntos(Res), 1, 600));
  Check('B4 ...y CADA uno que cae (E0009/E0018/E2312/MSB4018) lleva BUILD-083. ROJO contra la 1.30.1 (E0009 y E0018 salian sin nota)',
    (Rotos <> nil) and Todos(Rotos, function(const J: TJson): Boolean begin Result := Nota(J); end), Copy(Juntos(Rotos), 1, 600));
  // el trozo fijo de la nota tras la carpeta: la causa medida (otro Deploy a la vez) y cuanto esperar
  var Cuerpo := TrozoDeFormato(SN_BUILD_ANDROID_RED_FMT, 1);
  Check('B4 ...y la nota dice la causa medida (otro Deploy de Android a la vez) y cuanto esperar', Cuerpo.Contains('ANOTHER Android Deploy') and
    Cuerpo.Contains('50 to 80 seconds') and Todos(Rotos, function(const J: TJson): Boolean
    begin
      Result := J['networkDriveNote'].Txt.Contains(Cuerpo);
    end), Copy(Juntos(Rotos), 1, 300));
  Cierra(S2);
end;

procedure TAndroidRed1301.Mide;
begin
  // una carpeta por pasada: la de la pasada anterior (la roja) puede seguir sin poder borrarse un rato (medido el 2-dic)
  var Red := CarpetaDeRed('android_red_1301');
  if Red = '' then
    NoMide('sin DELPHI_MCP_TEST_NETDIR (una carpeta de una unidad de red conectada) no se mide BUILD-083');
  // los codigos de K2, de SU casa: era una copia a mano (cierre de la 1.32.0, K9)
  var M := TRegEx.Match(FuenteEntero('Server/Lsp.BuildRunner.pas'), 'CODIGOS_DEL_AZAR_DE_ANDROID_EN_RED\s*:[^=]*=\s*\(([^)]*)\)');
  Exige(M.Success, 'Lsp.BuildRunner ya no declara CODIGOS_DEL_AZAR_DE_ANDROID_EN_RED');
  Codigos := Todas(M.Groups[1].Value, '''([^'']+)''');
  var Red2 := CarpetaDeRed('android_red_1301_b'); // la del segundo servidor de B4
  try
    Arranca(['DELPHI_MCP_ROOTS=' + Red], 900, '', '', 'android-red-1301');
    // ------------------------------------------------------------------ B1
    var P1 := Proyecto_('Rb1', Srv, Red);
    var Dato := ExtractFileDir(P1) + '\dato.txt';
    EscribeCrudo(Dato, 'x');
    var R := Llama('delphi_config', ['command', 'add-deployfile', 'project', P1, 'platform', 'Android64', 'path', Dato]);
    Check('preparacion B1: el fichero de despliegue', not Fallo(R), Copy(R, 1, 200));
    // REQUERIDO: la cadena solo falla por un fichero que falta si su entrada lo pide (CodeGear.Deployment.targets: sin Required, un aviso y
    // lo salta). add-deployfile escribe lo que el Deployment Manager del IDE, que no lo pide: se le pone en el .deployproj
    var Deployproj := ChangeFileExt(P1, '.deployproj');
    var Dp := Crudo(Deployproj);
    M := TRegEx.Match(Dp, '<DeployFile Include="dato\.txt"[^>]*>');
    Check('preparacion B1: la entrada del fichero en el .deployproj', M.Success, Cola(Dp, 600));
    if M.Success then // sin ella, el Deploy de abajo no falla por el fichero y su check lo dice
      EscribeCrudo(Deployproj, Dp.Insert(M.Index - 1 + M.Length, #13#10'            <Required>True</Required>'));
    DeleteFile(PChar(Dato));
    var J := DeployHasta(P1, 'Required local file', 'B1');
    Check('B1 ...el fallo lo da la cadena: un fichero de la instalacion (CodeGear.Deployment.targets), no el proyecto',
      Alguno(J['errors'].Textos, function(const E: string): Boolean
      begin
        Result := E.Contains('CodeGear.Deployment.targets');
      end), J['errors'].Txt);
    Check('B1 el fallo de verdad de la cadena en la red (el fichero requerido que falta) NO lleva BUILD-083: es el proyecto, no el azar',
      not Nota(J), J['networkDriveNote'].Txt);
    // ------------------------------------------------------------------ B2
    var P2 := Proyecto_('Rb2', Srv, Red);
    var Dpr := ChangeFileExt(P2, '.dpr');
    EscribeCrudo(Dpr, StringReplace(Crudo(Dpr), 'begin', 'begin'#13#10'  NoExisteEnNingunSitio;', []));
    J := DeployHasta(P2, 'E2003', 'B2');
    Check('B2 ...un error del codigo en un Deploy en la red tampoco', not Nota(J), J['networkDriveNote'].Txt);
    // ------------------------------------------------------------------ B3
    var P3 := Proyecto_('Rb3', Srv, Red);
    for var Vuelta := 1 to 6 do
    begin
      J := Deploy(Srv, P3);
      if J['success'].Si then
        Check(Format('B3 vuelta %d: sale, y sin BUILD-083', [Vuelta]), not Nota(J), J['networkDriveNote'].Txt)
      else if DelAzar(J) then
      begin
        Inc(AlAzar);
        Check(Format('B3 vuelta %d: el fallo de la cadena (los codigos de K2) lleva BUILD-083. ROJO contra produccion de antes', [Vuelta]),
          Nota(J), Copy(J.Txt, 1, 600));
      end
      else
        Check(Format('B3 vuelta %d: sale, o cae en la cadena; no con otra cosa', [Vuelta]), False, Copy(J.Txt, 1, 600));
    end;
    Writeln(Format('B3: %d Deploy(s) cayeron en la cadena rota, y cada uno se juzgo', [AlAzar]));
    DosALaVez(Red, Red2);
  finally
    Cierra(Srv);
  end;
end;

initialization
  Apunta('android_red_1301', '1.30.1: BUILD-083, el azar de Android en una unidad de red', TAndroidRed1301);

end.
