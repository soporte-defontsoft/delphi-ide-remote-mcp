unit Bat.Cierre127;

{ Los textos que dejaron luna y Qwen en la pasada de Hermes de la 1.27 (4-nov-2026), cada uno
  contra lo que el texto afirma:

    K1 build target=Clean dice que limpio (BUILD-069, cleanNote): el agente lo averiguaba con
       delphi_list. ROJA contra c582da0 (sin la nota).
    K2 arbitro (msbuild): lo que BUILD-069 afirma es verdad - tras un set-output, Clean borra el exe de
       la carpeta declarada (Compiled\Win64\Debug) y deja el de la carpeta de antes (Win64\Debug).
    K3 STYLE-008 dice que un .style de texto se puede escribir (delphi_textedit create=true, object
       TStyleContainer): solo decia "exportalo del Bitmap Style Designer". ROJA contra c582da0.
    K4 RENAME-019 al renombrar la VARIABLE global del form: el texto no dice "published member" (no lo
       es) y dice que el form se ata por su Name. ROJA contra c582da0. Desde la 1.34 (C4) no se niega:
       la variable que lleva el Name del form renombra el form entero (RENAME-030, el preview).
    K5 la cache del estilo por defecto lleva la huella del conversor que la produjo (R15 del revisor del
       paisaje): una cache vieja sin clave (win10-default.style) con un StyleName falso NO se cree - el
       lint dice que ese lookup no tiene estilo - y se borra; la nueva vive en estilos\defecto-*.style.
       ROJA contra c582da0 (se creia la plantada y el lookup falso salia como estandar). El nombre de
       la cache, del fuente (NombreDeCacheDelEstilo y su inversa en Lsp.Styles), no copiado aqui.
    K7 la purga de las caches viejas del estilo no depende de la jaula de quien llama: un servidor
       cuyas raices NO contienen su casa (su LOCALAPPDATA fuera) no purgaba nada - recorria su cache
       con WalkFiles, que empieza por la jaula del agente (ReadPathDenied) -; lo ajeno se queda.
       ROJA contra el build de las 20:03 del 4-nov (R15 sin el arreglo: la plantada seguia).
    K6 un clone fallido no deja su carpeta, NUNCA (V45 de test_capacidades_125, intermitente): quitar la
       carpeta vacia que creo la llamada rebotaba con 32 (algo la tiene abierta un instante) y se
       quedaba. Medido: de 1 a 10 de 40 se quedaban, todas se podian quitar un segundo despues. Aqui, 20
       clones fallidos y ninguna carpeta. ROJA contra c582da0 cuando rebota (intermitente: la tasa
       cambia de una tanda a otra).

  TEST-037 nombrando el caracter va en test_capacidades_126 (A4b), junto a sus checks.

  De tests\python\test_cierre_127.py. }

interface

implementation

uses
  System.SysUtils, System.StrUtils, Bat.Ide, System.IOUtils, System.RegularExpressions, Bat.Web, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  ESTILOS_PAS = 'Server/Lsp.Styles.pas';

type
  TCierre127 = class(TPrueba)
  strict private
    CacheEXT: string;
    CachePrefijo: string;
    CacheSUB: string;
    Origen: string;
    function CachesDelEstilo(const Lad: string): TArray<string>;
    function Compila(const R: string): Boolean;
    function ElCrudo(const A: TArray<string>; Cwd: string = ''): TSalida;
  public
    procedure Mide; override;
  end;

{ Las caches del estilo por defecto en la casa de un LOCALAPPDATA: lo que LeeNombreDeCacheDelEstilo toma por suyo (el prefijo, una huella no vacia y la extension). }
function TCierre127.CachesDelEstilo(const Lad: string): TArray<string>;
begin
  var D := Lad + '\DelphiLspMcp\' + CacheSUB;
  var P := CachePrefijo.ToLower;
  var E := CacheEXT.ToLower;
  Result := Ordena(LosQue((if TDirectory.Exists(D) then Nombres(D) else nil), function(const N: string): Boolean
begin
  Result := N.ToLower.StartsWith(P) and N.ToLower.EndsWith(E) and (Length(N) > Length(P) + Length(E));
end));
end;

function TCierre127.Compila(const R: string): Boolean;
begin
  Result := TJson.De(R)['success'].Si;
end;

function TCierre127.ElCrudo(const A: TArray<string>; Cwd: string = ''): TSalida;
begin
  if Cwd = '' then
    Cwd := Origen;
  Result := Ejecuta(['git'] + A, Cwd);
end;

procedure TCierre127.Mide;
var
  F: string;
  I: Integer;
begin
  var Srv_: TCliente := Arranca(['DELPHI_MCP_ROOTS=' + Base], 600, '', '', 'cierre');
  // EL nombre de la cache del estilo por defecto, del fuente: su carpeta, su prefijo y su extension (NombreDeCacheDelEstilo /
  // LeeNombreDeCacheDelEstilo) y la vieja sin clave, que solo se purga
  CacheSUB := CadenaDelFuente(ESTILOS_PAS, 'CACHE_ESTILOS_SUB');
  CachePrefijo := CadenaDelFuente(ESTILOS_PAS, 'PREFIJO_CACHE_ESTILO');
  CacheEXT := CadenaDelFuente(ESTILOS_PAS, 'EXT_CACHE_ESTILO');
  var CacheSINClave := CadenaDelFuente(ESTILOS_PAS, 'CACHE_ESTILO_SIN_CLAVE');
  // K1/K2: Clean, contra msbuild
  var Dir := Base + '\limpia';
  var Salida := Srv_.Call('delphi_create', ['kind', 'project-console', 'name', 'Limpia', 'dir', Dir]);
  Check('fixture creada (delphi_create)', Abre(Salida, SK_CREATE_CREADO_PROYECTO_FMT), Copy(Salida, 1, 200));
  var Proyecto := Dir + '\Limpia.dproj';
  var R := Srv_.Call('delphi_build', ['project', Proyecto, 'platform', 'Win64', 'config', 'Debug'], 600);
  Check('fixture: compila en la carpeta del IDE (Win64\Debug)', Compila(R), Copy(R, 1, 300));
  var Viejo := Dir + '\Win64\Debug\Limpia.exe';
  R := Srv_.Call('delphi_config', ['project', Proyecto, 'command', 'set-output', 'output', 'Compiled']);
  Check('fixture: set-output Compiled', not Fallo(R), Copy(R, 1, 300));
  R := Srv_.Call('delphi_build', ['project', Proyecto, 'platform', 'Win64', 'config', 'Debug'], 600);
  var Nuevo := Dir + '\Compiled\Win64\Debug\Limpia.exe';
  Check('fixture: compila en la carpeta declarada (Compiled) y la de antes sigue', Compila(R) and TFile.Exists(Nuevo) and
    TFile.Exists(Viejo), Copy(R, 1, 300));
  R := Srv_.Call('delphi_build', ['project', Proyecto, 'platform', 'Win64', 'config', 'Debug', 'target', 'Clean'], 600);
  Check('K1 Clean dice que limpio y que no (BUILD-069, cleanNote)', Compila(R) and Es(R, SN_BUILD_CLEAN_NOTE) and
    TJson.De(R).Trae('cleanNote'), Copy(R, 1, 400));
  Check('K2 arbitro: Clean borro el exe de la carpeta declarada y dejo el de la carpeta de antes', not TFile.Exists(Nuevo) and
    TFile.Exists(Viejo), Dice([TFile.Exists(Nuevo), TFile.Exists(Viejo)]));
  // K3: STYLE-008 dice como escribir uno
  var Estilos := Base + '\estilos';
  CreaCarpeta(Estilos);
  Escribe(Estilos + '\a.rc', Crlf('// a'#13#10));
  R := Srv_.Call('delphi_styles', ['command', 'lint', 'path', Estilos]);
  Check('K3 STYLE-008 en una carpeta sin .style de texto, y dice que se puede escribir uno', Es(R, SR_STYLES_NO_TEXT_FMT) and
    R.Contains('delphi_textedit create=true') and R.Contains('TStyleContainer'), Copy(R, 1, 400));
  // K5: la cache del estilo por defecto, con la huella del conversor (otro servidor, su LOCALAPPDATA)
  var Lad := Base + '\lad';
  var Vieja := Lad + '\DelphiLspMcp\' + CacheSINClave;
  CreaCarpeta(ExtractFileDir(Vieja));
  Escribe(Vieja, Crlf('object TStyleContainer'#13#10'  object TLayout'#13#10'    StyleName = ''falsoestilo'''#13#10'  ' +
      'end'#13#10'end'#13#10));
  var K5 := Base + '\k5';
  CreaCarpeta(K5 + '\Est');
  Escribe(K5 + '\Est\Bat.style', Crlf('object TStyleContainer'#13#10'  object TLayout'#13#10'    StyleName = ' +
      '''cardstyle'''#13#10'  end'#13#10'end'#13#10));
  Escribe(K5 + '\Form1.fmx', Crlf('object Form1: TForm1'#13#10'  Left = 0'#13#10'  Top = 0'#13#10'  object Button1: ' +
      'TButton'#13#10'    StyleLookup = ''falsoestilo'''#13#10'  end'#13#10'end'#13#10));
  // con el conversor al lado: sin el no hay estilo por defecto (ni juez), y K5 pasaba por eso
  var Exe5 := CopiaExe(Base + '\srv5', [CONVERSOR]);
  var Otro: TCliente := Arranca(['DELPHI_MCP_ROOTS=' + Base, 'LOCALAPPDATA=' + Lad], 600, '', Exe5, 'cierre5');
  R := Otro.Call('delphi_styles', ['command', 'lint', 'path', K5 + '\Est', 'project', K5], 300);
  Check('K5 control: el lint tiene el estilo por defecto de la plataforma (hay juez)', not Fallo(R) and
    not Es(R, SN_STYLES_NO_DEFAULTS_FMT), Copy(R, 1, 400));
  var SinEstilo := TJson.De(R)['lookupsWithoutStyle'].Txt;
  Check('K5 la cache vieja sin clave no se cree: falsoestilo sale sin estilo en el lint', SinEstilo.Contains('falsoestilo'),
    Copy(R, 1, 500));
  var Nuevas := CachesDelEstilo(Lad);
  Check('K5 ...la vieja se borra y la nueva lleva la huella del conversor (estilos\defecto-*.style)', not Existe(Vieja) and
    (Length(Nuevas) = 1), Dice([Existe(Vieja), Junta(Nuevas)]));
  // K7: la purga, con raices que NO contienen la casa del servidor (su LOCALAPPDATA fuera de ellas)
  var Lad7 := Base + '\lad7';
  var K7 := Base + '\k7';
  var Estilos7 := Lad7 + '\DelphiLspMcp\' + CacheSUB;
  CreaCarpeta(Estilos7);
  var Plantada := Estilos7 + '\' + CachePrefijo + '0-0' + CacheEXT;
  var Ajena := Estilos7 + '\' + 'ajena' + CacheEXT;
  for F in [Plantada, Ajena] do
    Escribe(F, Crlf('object TStyleContainer'#13#10'end'#13#10));
  TDirectory.Copy(K5, K7);
  var Exe7 := CopiaExe(Base + '\srv7', [CONVERSOR]);
  Otro := Arranca(['DELPHI_MCP_ROOTS=' + K7, 'LOCALAPPDATA=' + Lad7], 600, '', Exe7, 'cierre7');
  R := Otro.Call('delphi_styles', ['command', 'lint', 'path', K7 + '\Est', 'project', K7], 300);
  Check('K7 control: con raices que no contienen su casa, el lint tiene el estilo por defecto (hay juez)', not Fallo(R) and
    not Es(R, SN_STYLES_NO_DEFAULTS_FMT), Copy(R, 1, 400));
  var Quedan7 := CachesDelEstilo(Lad7);
  Check('K7 la cache vieja se purga aunque la casa no este en las raices; lo ajeno se queda', not Existe(Plantada) and
    Existe(Ajena) and (Length(Quedan7) = 1), Dice([Existe(Plantada), Existe(Ajena), Junta(Quedan7)]));
  // K6: un clone fallido no deja su carpeta (otro servidor: los remotos de 127.0.0.1)
  var GitBase := Base + '\git';
  Origen := GitBase + '\g';
  CreaCarpeta(Origen);
  ElCrudo(['init', '-q', '-b', 'principal']);
  EscribeDos(Origen + '\a.txt', 'uno'#10);
  ElCrudo(['add', '.']);
  ElCrudo(['-c', 'user.name=x', '-c', 'user.email=x@x', 'commit', '-q', '-m', 'uno']);
  var Web := TWebDeRepo.Create(Origen, GitBase);
  var Gsrv: TCliente := Arranca(['DELPHI_MCP_ROOTS=' + Base, 'DELPHI_MCP_GIT_REMOTES=127.0.0.1'], 600, '', '', 'cierre6');
  var Quedan: TArray<string> := nil;
  var Negados := 0;
  try
    for I := 0 to 19 do
    begin
      var Destino := GitBase + '\' + Format('cl%d', [I]);
      var T := Gsrv.Call('delphi_git', ['repo', Destino, 'command', 'clone', 'message', Web.Url, 'branch', 'noexiste']);
      if T.Contains('noexiste') then
        Inc(Negados);
      if Existe(Destino) then
        Quedan := Quedan + [IntToStr(I)];
    end;
  finally
    Cierra(Gsrv);
    Web.Free;
  end;
  Check('K6 fixture: los 20 clones los niega git (rama que no esta)', Negados = 20, Negados.ToString);
  Check('K6 un clone fallido no deja su carpeta: ninguna de 20 (V45)', Quedan = nil, Junta(Quedan));
  // K4: RENAME-019 de la variable global del form
  var Vcl := Base + '\vcl';
  Salida := Srv_.Call('delphi_create', ['kind', 'project-vcl', 'name', 'Forma', 'dir', Vcl]);
  Check('fixture: proyecto VCL creado', Abre(Salida, SK_CREATE_CREADO_PROYECTO_FMT), Copy(Salida, 1, 200));
  var Unidad: string := '';
  var Linea0 := 0;
  var Col0 := 0;
  for var Pas in Ficheros(Vcl, '*.pas') do
  begin
    var Todos1 := Lineas(TextoUtf8(Pas));
    for I := 0 to High(Todos1) do
    begin
      var ElTexto := Todos1[I];
      var M := TRegEx.Match(ElTexto, '\A' + '^(\s+)(\w+): T\w+;$');
      if M.Success and TFile.Exists(Pas.Substring(0, Length(Pas) - 4) + '.dfm') then
      begin
        Unidad := Pas;
        Linea0 := I;
        Col0 := Length(M.Groups[1].Value);
      end;
    end;
  end;
  Check('fixture: la variable global del form, en su unidad', Unidad <> '', Junta(Nombres(Vcl)));
  if Unidad <> '' then
  begin
    R := Srv_.Call('delphi_rename_symbol', ['path', Unidad, 'line', Linea0, 'character', Col0, 'newname', 'Principal'], 300);
    var Forma := TJson.De(R)['form'];
    Check('K4 la variable del form es el form (1.34: se renombra entero, RENAME-030), no un "published member"',
      Es(R, SN_RENAME_RAIZ_NOTE) and (Forma['newName'].Txt = 'Principal') and (Forma['newVariable'].Txt = 'Principal') and
      not R.Contains('published member'), Copy(R, 1, 600));
  end;
end;

initialization
  Apunta('cierre_127', 'cierre de la 1.27: textos de la pasada de Hermes', TCierre127);

end.
