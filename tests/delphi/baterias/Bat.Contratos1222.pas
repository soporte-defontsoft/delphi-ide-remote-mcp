unit Bat.Contratos1222;

{ Lo que una tool prometia y no hacia (1.22.2; Opus 5.5 en Hermes sobre la 1.22.1, 22/23-oct-2026).

  delphi_move dice "What it could not re-point is named" y callaba lo que el build lee por una propiedad del
  documento ($(My-Path), que puede ser cualquier cosa y no se re-apunta) o escrito absoluto: tras mover la carpeta,
  F2613 sin pista. Ahora MOVE-021 lo nombra, con el valor expandido como lo lee msbuild (el expansor de la puerta).

    M1 un proyecto con My-Path=lib y DCC_UnitSearchPath=$(My-Path): mover lib a lib2 nombra My-Path en MOVE-021
       (ROJO contra la 1.22.1: callaba)
    M1b ...y es lo que rompe: el build da F2613 hasta que set-property My-Path=lib2, y entonces compila
    M2 control: una ruta relativa ESCRITA (lib3) no se reescribe: la cuenta MOVE-023, y no sale tambien en
       MOVE-021 aunque el .dproj tenga propiedades y una absoluta (V19: salia en las dos)
    M3 una ruta absoluta del DCC_IncludePath a lo movido: nombrada (ROJO igual)
    M4 control: mover una carpeta Data no nombra el DCC_Namespace (Data.Win no es una ruta que lea el build)
    M5 control: el proyecto entero renombrado en el mismo nivel: su $(Comun)=..\comun sigue llegando, nada que decir
    M6 ...y un nivel mas adentro: $(Comun)=..\comun ya no llega, nombrado (ROJO igual)

  delphi_config set-property cambia un valor EN SU SITIO, y uno con $(X) podia quedar encima de la definicion de X:
  msbuild lee el .dproj de arriba abajo y lo lee vacio (F2613), sin aviso. Ahora CFG-136 lo dice.
    P1 DCC_UnitSearchPath=lib, luego My-Path=lib (al final), luego DCC_UnitSearchPath=$(My-Path) en su sitio:
       CFG-136 dice que msbuild lee $(My-Path) vacio ahi (ROJO contra la 1.22.1: callaba)
    P1b ...y es verdad: el build da F2613
    P2 control: una propiedad NUEVA con $(My-Path) va al final, debajo de My-Path: sin nota
    P3 remove-property y set-property otra vez (lo que dice la nota): sin nota, y compila

  delphi_designer con un frame en linea: preview nombraba un componente del frame por su ruta (Frame11.Edit1, como el
  cargador, FindNestedComponent) y get/set no; DSGN-078 no listaba los del frame y mandaba a editarlos en el fichero
  del frame, cuando el IDE los cambia en el form, en su bloque inherited.
    F1 get Frame11.Edit1: su bloque inherited (ROJO contra la 1.22.1: DSGN not found)
    F2 set Frame11.Edit1 Text: escrito en su bloque inherited, dentro del inline (ROJO igual)
    F3 un nombre que no esta: DSGN-078 lista Frame11.Edit1 por su ruta y no manda a editarlo en el frame (ROJO)
    F4 control: delete Frame11.Edit1 se niega (es del frame) y el fichero no cambia
    F5 control: Frame11.Nada (no esta en el form) y Button1.Edit1 (Button1 no es un frame): DSGN-078
    F6 Edit1 a secas cuando solo esta en el frame: get y set (DSGN-078, una desde A16) dicen que no esta y nombran
       Frame11.Edit1, nada escrito (ROJO contra r1222g: get daba el del frame y set lo cambiaba; Opus en Hermes)
    F7 con un Edit1 propio en el form: set Frame11.Edit1 cambia el del frame (ROJO contra r1222g: cambiaba el del
       form - set volvia a buscar por el Name a secas, medido)
    F8 get Edit1: el del form (ROJO: el del frame, el primero del fichero)
    F9 set Edit1: el del form, y el del frame se queda
    L1 delphi_list con la raiz dentro de una papelera: todas sus entradas son copias (ROJO contra r1222g: las del dia
       contaban como vivas, LIST-008; Opus en Hermes)
    K2 delphi_create con un parametro de otro kind: CREATE-035 nombra los kinds de verdad (ROJO contra r1222h:
       "goes with: form", que no es un kind; Opus en Hermes)
    DF1-DF8 delphi_config add-deployfile como el Deployment Manager del IDE (medido con David el 23-oct-2026): la
       entrada en el .dproj (seccion Deployment: LocalName relativa por IncludeFor, la config activa, Class File, su
       Platform con RemoteName y Overwrite; .\sub\ con remotedir; en el orden ordinal del IDE) y UNA en el
       .deployproj de esa config (sin Required, RemoteDir <Proyecto>\sub\); compila; CFG-029 sin escribir; una
       config que no declara, negada; view lee el .dproj; remove-deployfile de los dos (ROJO contra r1222i: solo
       escribia el .deployproj, Debug y Release, y la vista lo leia de el)
    DF9-DF12 (Fable, revision de la 1.22.2; ROJOS contra r1222k): el grupo de una plataforma que remove deja vacio
       queda auto-cerrado como lo escribe el IDE, y el siguiente add lo llena (se quitaba); deployFilesOnlyInManifest
       solo con los ficheros anadidos (clase File; nombraba los de otras clases con una nota falsa); sin
       <BorlandProject>, CFG-143 y ni el manifiesto generado ni su Import se quedan (todo o nada); una seccion
       <Deployment/> auto-cerrada se abre con la entrada
    DF13 (V49 de la 1.23, T4 de Fable) un fichero en OTRA unidad (una letra de subst sobre la jaula): la entrada
       absoluta, la unica forma (IncludeFor); el mismo otra vez, CFG-029; y remove la quita de los dos
    CF1 UN juez de la configuracion (ConfigDelBuild) para build, test y config: sin configuraciones declaradas,
       add-deployfile config=Release vale como en el build (ROJO: CFG-116 "(none)"); una que no declara, CFG-107
       tambien en config
    W1 el comodin de las listas blancas es UNO (EsComodinDeLista): GitRemotes=* y AdbAllowedDevices=* valen como
       RemoteHosts=* (ROJO contra r1222m: la lista los negaba; David, 23-oct: "comodin para todas")
    DL1-DL4 LA regla de delete:true (Lsp.Patch.DeleteDeLineaDenegado) en delphi_edit, delphi_textedit y cada bloque de una
       tanda: con new, EDIT-057 y nada escrito (ROJOS contra r1222l: textedit borraba la linea y tiraba new; en un
       bloque delete no se leia y el bloque pasaba a ser new); un bloque con delete y sin new se borra entero
    U1 delphi_config remove-unit con la entrada relativa (Lib\ULibRel.pas), dentro: quitada, sin decir que esta fuera
       de lo legible (ROJO contra r1222h: la juzgaba desde la carpeta del servidor, CFG-125; Opus en Hermes)

  Menores medidos sobre la 1.22.1 (Opus en Hermes y dos agentes de medida, 23-oct-2026), cada uno ROJO contra ella:
    G1 delphi_git en una carpeta sin repo: GIT-082 NOT_FOUND (decia GIT-036 DENIED)
    R1 delphi_read con fromline pasado el final: READ-010 y "fromline=" (decia EDIT-100 y "from=")
    C1 delphi_create form-vcl sin project: CREATE-036 (decia GUARD-018, "no path given")
    C2 delphi_create kind=project-web (un tipo que no hay): CREATE-011 nombra include (lo omitia). Era project-library,
       que desde la 1.29 existe (A17-2)
    D1 un perfil que no existe: PAS-053 es NOT_FOUND (era DENIED)
    B1 BUILD-050 de un %2E%2E escrito: dice tambien como esta ESCRITO (citaba solo el ..)
    B2 un build que compila dice durationMs (no decia cuanto tardo)
    S1 delphi_search con UN fichero por raiz y un pattern que no lo elige: SEARCH-009 (buscaba en el, callando)
    S2 control: con un pattern que SI lo elige, busca
    A1 delphi_adb devices con device (uno permitido): ADB-028 (lo ignoraba en silencio)
    K1 delphi_components con platform y filter: COMP-011 INVALID_PARAM, como las hermanas (contestaba y anadia una nota)
    D2 delphi_definition kind=implementation de un metodo: character0 en el NOMBRE de la cabecera, como declaration
       (ROJO: 0, la columna de "procedure")
    H1 delphi_hover de IntToStr: el enlace del motor como ruta de la casa y linea, no file:///srvc%3A/... (ROJO)
    H1b ...y esa ruta y esa linea las lee delphi_read: es la de IntToStr

  Y uno que encontro esta misma noche el primer tester (23-oct-2026): editar un fichero nombrandolo con OTRAS mayusculas
  lo renombraba (MoveFileEx deja el nombre que se le da): un delphi_edit de Mcp.Tools.ADB.pas dejo asi el
  Mcp.Tools.Adb.pas del repo, y git, que no distingue, no lo ensenaba.
    N1 delphi_edit de UCASO.PAS sobre UCaso.pas: el fichero sigue llamandose UCaso.pas (ROJO contra la 1.22.1)
    N2 ...y delphi_textedit (el mismo escritor) de NOTAS.TXT sobre Notas.txt
    O1 delphi_docs search que cabe en limit: total = los resultados (contaba las candidatas: 5 con 4, ROJO)
    Y1 delphi_symbols de una carpeta: el digest trae 'const X = 1;' en una linea, las constantes con tipo y las
       variables de la interfaz (ROJO: se perdian)

  Y uno de seguridad (P4 de la revision de Opus 5.5, medido el 23-oct-2026): el id de un changeset es una CAPACIDAD
  (quien lo sabe hace commit o rollback del lote de otro) y su cola salia de Random, un LCG de 32 bits: con UN id
  visto se reconstruye el estado y se acierta la cola del siguiente, y status ensena el resto.
    CS1 dos begin seguidos: la cola del segundo NO se predice desde el primero (ROJO contra la 1.22.1: acertaba)

  Y GUARD-002 (Hermes, 22-oct: tres negativas hasta dar con la raiz que se lee):
    J1 con una raiz que no existe y otra de solo lectura, una ruta de fuera: GUARD-002 nombra la de solo lectura
       (marcada) y no la que no existe (ROJO: nombraba la que no existe y callaba la de solo lectura)
    J2 una ruta relativa (GUARD-021) y una con <server> (GUARD-039): nombran las raices con la misma lista (ROJO
       contra r1222k: las componian a mano con todas las de escritura; Fable, revision de la 1.22.2)

  Y las paginas de un TPageControl (Opus en Hermes, 1.22.1; medido el 23-oct-2026: insert no tenia como anadir una):
    T1 insert de un TTabSheet en un TPageControl: dentro de el, y el form carga en preview (ROJO: DSGN-080)
    T2 control: un TButton en esa pagina
    T3 un TTabSheet en el form: DSGN-168 (ROJO: se insertaba, y su ReadState lo deja sin PageControl)
    T4 set parent= de la pagina al form: DSGN-168, nada movido (ROJO igual)
    T5 la nota de la pagina: sin 10,10 (DSGN-169) y con la ActivePage de su control, que el programa suele poner en
       codigo (ROJO contra r1222f: decia "lands at 10,10")
    T6 control: la nota de un TButton sigue con su 10,10 y sin ActivePage

  De tests\python\test_contratos_1222.py. }

interface

implementation

uses
  Bat.Ide, System.SysUtils, Lsp.Papelera, System.IOUtils, System.StrUtils, System.RegularExpressions, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TContratos1222 = class(TPrueba)
  strict private
    Fdfm: string;
    Pproj: string;
    Srv_: TCliente;
    function LeeUno(const P: string): string;
    procedure Planta(const Dproj: string; const Despues: string; const ElTexto: string);
    function Nombrado(const R: string; const Trozos: TArray<string>): Boolean;
    function Pon_(const Nombre: string; const Valor: string): string;
    function Dsg(const Kw: array of const): string;
    function Motor(const Tool: string; const Args: array of const): string;
    function SiguientesDeRandom(const LaCola: string): TArray<string>;
    function Paso(S: Cardinal): Cardinal;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TContratos1222.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

function TContratos1222.LeeUno(const P: string): string;
begin
  Result := TalCual(P);
end;

{ Mete texto en el .dproj detras de la primera linea que contiene tras (como lo dejaria un operador). }
procedure TContratos1222.Planta(const Dproj: string; const Despues: string; const ElTexto: string);
begin
  var Dp := LeeUno(Dproj);
  var I := Dp.IndexOf(Despues);
  var J := Dp.IndexOf(#10, I) + 1;
  EscribeCrudo(Dproj, #$EF#$BB#$BF + AUtf8(Copy(Dp, 1, J) + ElTexto + Dp.Substring(J)));
end;

{ La linea de MOVE-021 de la respuesta lleva todos los trozos. }
function TContratos1222.Nombrado(const R: string; const Trozos: TArray<string>): Boolean;
begin
  for var Linea in R.Replace('\n', #10).Split([#10]) do
  begin
    if Es(Linea, SN_REUBICA_NO_LLEGA_FMT) then
      Exit(TraeTodas(Linea, Trozos));
  end;
  Result := False;
end;

function TContratos1222.Pon_(const Nombre: string; const Valor: string): string;
begin
  Result := Srv_.Call('delphi_config', ['project', Pproj, 'command', 'set-property', 'name', Nombre, 'value', Valor]);
end;

function TContratos1222.Dsg(const Kw: array of const): string;
begin
  var A := Obj(['path', Fdfm]);
  Anade(A, Kw);
  Result := Srv_.Call('delphi_designer', A, 240);
end;

function TContratos1222.Motor(const Tool: string; const Args: array of const): string;
var
  R: string;
begin
  // el motor indexa al arrancar: "todavia no" (LSP warming) se repite
  for var X := 0 to 5 do
  begin
    R := Srv_.Call(Tool, Args, 240);
    if not Es(R, SR_LSP_WARMING) then
      Exit(R);
  end;
  Result := R;
end;

function TContratos1222.SiguientesDeRandom(const LaCola: string): TArray<string>;
begin
  // el Random de Delphi: RandSeed := RandSeed * $08088405 + 1, y Random($10000) son sus 16 bits altos. TODAS las colas
  // siguientes posibles: dos salidas de 16 bits no fijan la semilla (la explican 1,34 'bajos' de media), y con solo el primero
  // el check salia verde contra el LCG 62 de 400 veces (simulado el 4-nov-2026; con todas, 0 de 400)
  var A := Cardinal(StrToInt('$' + Copy(LaCola, 1, 4)));
  var B := Cardinal(StrToInt('$' + LaCola.Substring(4, 4)));
  var Res: TArray<string> := nil;
  for var Bajo: Cardinal := 0 to 65535 do
  begin
    var S2 := Paso((A shl 16) or Bajo);
    if S2 shr 16 = B then
    begin
      var S3 := Paso(S2);
      Res := Res + [Format('%.4x%.4x', [S3 shr 16, Paso(S3) shr 16]).ToUpper];
    end;
  end;
  Result := Res;
end;

function TContratos1222.Paso(S: Cardinal): Cardinal;
begin
  Result := Cardinal((UInt64(S) * 134775813 + 1) and $FFFFFFFF);
end;

procedure TContratos1222.Mide;
var
  Rr: string;
begin
  // preview, y set/insert le preguntan al escritor del IDE
  Srv_ := Arranca([], 600, '', '', 'c1222');
  var App := Jaula + '\app';
  var R := Srv_.Call('delphi_create', ['kind', 'project-console', 'name', 'App', 'dir', App]);
  Check('M0 fixture creada (delphi_create)', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  var Dproj := App + '\App.dproj';
  for var Sub in ['lib', 'lib3', 'inc', 'Data'] do
    CreaCarpeta(App + '\' + Sub);
  EscribeDos(App + '\lib\ULib.pas', '''
    unit ULib;
    interface
    function Doble(X: Integer): Integer;
    implementation
    function Doble(X: Integer): Integer;
    begin
      Result := X * 2;
    end;
    end.

    ''');
  EscribeDos(App + '\inc\comun.inc', '// comun'#10);
  EscribeDos(App + '\Data\datos.txt', 'datos');
  CreaCarpeta(Jaula + '\comun');
  Planta(Dproj, '<DCC_DcuOutput>', Format('        <My-Path>lib</My-Path>'#13#10'        ' +
      '<Comun>..\comun</Comun>'#13#10'        ' +
      '<DCC_UnitSearchPath>$(My-Path);lib3;$(Comun);$(DCC_UnitSearchPath)</DCC_UnitSearchPath>'#13#10'        ' +
      '<DCC_IncludePath>%s;$(DCC_IncludePath)</DCC_IncludePath>'#13#10, [App + '\inc']));
  // el uses a mano: adduses de una unit de la carpeta del proyecto la manda a add-unit (USES-021), y aqui tiene que
  // encontrarse SOLO por el search path
  var Dpr := App + '\App.dpr';
  var T := LeeUno(Dpr);
  EscribeCrudo(Dpr, #$EF#$BB#$BF + AUtf8(StringReplace(T, 'System.SysUtils;', 'System.SysUtils, ULib;', [])));
  Check('M0 ...el .dpr usa ULib, que se encuentra por $(My-Path)', LeeUno(Dpr).Contains('ULib;'), Copy(LeeUno(Dpr), 1, 300));
  R := Srv_.Call('delphi_build', ['project', Dproj, 'platform', 'Win64'], 300);
  Check('M0 ...y compila antes de mover nada', TJson.De(R)['success'].Si, Copy(R, 1, 400));
  R := Srv_.Call('delphi_move', ['path', App + '\lib', 'dest', App + '\lib2']);
  Check('M1 mover lib a lib2: MOVE-021 nombra el DCC_UnitSearchPath que llega por $(My-Path)', not Fallo(R) and
    Nombrado(R, ['App.dproj', 'DCC_UnitSearchPath', '$(My-Path)', 'lib2']), Copy(R, 1, 900));
  Check('M1 ...y la propiedad sigue como estaba: no se reescribe', LeeUno(Dproj).Contains('<My-Path>lib</My-Path>'),
    Copy(LeeUno(Dproj), 1, 300));
  R := Srv_.Call('delphi_build', ['project', Dproj, 'platform', 'Win64'], 300);
  Check('M1b ...es lo que rompe: el build da F2613 por ULib', R.Contains('F2613') and R.Contains('ULib'), Copy(R, 1, 400));
  R := Srv_.Call('delphi_config', ['project', Dproj, 'command', 'set-property', 'name', 'My-Path', 'value', 'lib2']);
  R := Srv_.Call('delphi_build', ['project', Dproj, 'platform', 'Win64'], 300);
  Check('M1b ...y con set-property My-Path=lib2 compila', TJson.De(R)['success'].Si, Copy(R, 1, 400));
  R := Srv_.Call('delphi_move', ['path', App + '\lib3', 'dest', App + '\lib4']);
  Check('M2 control: lib3, escrita, no se reescribe; la cuenta MOVE-023 y MOVE-021 no la nombra',
    Es(R, SN_REFERENCIAS_CRUZAN_FMT) and LeeUno(Dproj).Contains(';lib3;') and not Es(R, SN_REUBICA_NO_LLEGA_FMT),
    Copy(R, 1, 900));
  R := Srv_.Call('delphi_move', ['path', App + '\inc', 'dest', App + '\inc2']);
  Check('M3 una ruta ABSOLUTA del DCC_IncludePath a lo movido: nombrada en MOVE-021',
    Nombrado(R, ['App.dproj', 'DCC_IncludePath', 'inc2']), Copy(R, 1, 900));
  // M3b (V106 de la 1.23.1): una absoluta a una SUBCARPETA de lo movido, escrita con sus alias 8.3, y el move por la forma
  // larga: se juzgaba en la larga y se cortaba el texto crudo por el largo de la otra, y MOVE-021 nombraba la carpeta movida
  // sin su trozo (medido en vivo: "which is now ...\Proj2" sin el \lib) o se perdia. M3 no lo veia: su absoluta ES lo movido,
  // y un trozo vacio sale vacio cortado como sea
  CreaCarpeta(App + '\incb\sub');
  var SubCorta := Corta(App + '\incb\sub');
  Check('M3b ...la fixture: la subcarpeta tiene una forma 8.3 distinta de la larga', SubCorta.Contains('~') and
    (SubCorta <> Larga(SubCorta)), SubCorta);
  Planta(Dproj, '<DCC_DcuOutput>', Format('        <DCC_IncludePath>%s;$(DCC_IncludePath)</DCC_IncludePath>'#13#10,
    [SubCorta]));
  R := Srv_.Call('delphi_move', ['path', Larga(App + '\incb'), 'dest', Larga(App) + '\incb2']);
  Check('M3b una absoluta 8.3 a una SUBCARPETA de lo movido: MOVE-021 la nombra donde esta ahora (incb2\sub)',
    Nombrado(R, ['App.dproj', 'DCC_IncludePath']) and TRegEx.Match(IfThen(R <> '', R, ''), 'incb2\\{1,2}sub').Success,
    Copy(R, 1, 900));
  R := Srv_.Call('delphi_move', ['path', App + '\Data', 'dest', App + '\Data2']);
  Check('M4 control: mover Data no nombra el DCC_Namespace (no es una ruta que lea el build)', not Fallo(R) and
    not Es(R, SN_REUBICA_NO_LLEGA_FMT), Copy(R, 1, 900));
  var App2 := Jaula + '\app2';
  R := Srv_.Call('delphi_move', ['path', App, 'dest', App2]);
  Check('M5 control: el proyecto renombrado en el MISMO nivel: $(Comun)=..\comun sigue llegando', not Fallo(R) and
    not Nombrado(R, ['$(Comun)']), Copy(R, 1, 900));
  R := Srv_.Call('delphi_move', ['path', App2, 'dest', Jaula + '\sub\app2']);
  Check('M6 ...y un nivel mas adentro: $(Comun) ya no llega a comun, nombrado',
    Nombrado(R, ['App.dproj', 'DCC_UnitSearchPath', '$(Comun)', 'comun']), Copy(R, 1, 900));
  var Pdir := Jaula + '\prop';
  R := Srv_.Call('delphi_create', ['kind', 'project-console', 'name', 'Prop', 'dir', Pdir]);
  Check('P0 fixture creada (delphi_create)', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  Pproj := Pdir + '\Prop.dproj';
  CreaCarpeta(Pdir + '\lib');
  EscribeDos(Pdir + '\lib\ULib.pas', '''
    unit ULib;
    interface
    function Doble(X: Integer): Integer;
    implementation
    function Doble(X: Integer): Integer;
    begin
      Result := X * 2;
    end;
    end.

    ''');
  var Pdpr := Pdir + '\Prop.dpr';
  T := LeeUno(Pdpr);
  EscribeCrudo(Pdpr, #$EF#$BB#$BF + AUtf8(StringReplace(T, 'System.SysUtils;', 'System.SysUtils, ULib;', [])));
  var R1 := Pon_('DCC_UnitSearchPath', 'lib');
  var R2 := Pon_('My-Path', 'lib');
  Check('P0 ...DCC_UnitSearchPath=lib y despues My-Path=lib', Es(R1, SN_CFG_PROPERTY_PUESTA_FMT) and
    Es(R2, SN_CFG_PROPERTY_PUESTA_FMT) and not (R1 + R2).Contains('EMPTY'), Dice([Copy(R1, 1, 300), Copy(R2, 1, 300)]));
  var Dp := LeeUno(Pproj);
  Check('P0 ...My-Path queda DEBAJO de DCC_UnitSearchPath', Dp.IndexOf('<DCC_UnitSearchPath>') < Dp.IndexOf('<My-Path>'),
    Copy(Dp, 1, 200));
  R := Pon_('DCC_UnitSearchPath', '$(My-Path)');
  Check('P1 DCC_UnitSearchPath=$(My-Path) en su sitio, encima de My-Path: CFG-136 dice que se lee VACIO',
    Es(R, SN_CFG_PROPERTY_PUESTA_FMT) and R.Contains('reads $(My-Path) EMPTY here'), Copy(R, 1, 600));
  R := Srv_.Call('delphi_build', ['project', Pproj, 'platform', 'Win64'], 300);
  Check('P1b ...y es verdad: el build da F2613 por ULib', R.Contains('F2613') and R.Contains('ULib'), Copy(R, 1, 400));
  R := Pon_('Otra', '$(My-Path)\x');
  Check('P2 control: una propiedad NUEVA con $(My-Path) va al final, debajo: sin nota', Es(R, SN_CFG_PROPERTY_PUESTA_FMT) and
    not R.Contains('EMPTY'), Copy(R, 1, 600));
  var Rq := Srv_.Call('delphi_config', ['project', Pproj, 'command', 'remove-property', 'name', 'DCC_UnitSearchPath']);
  R := Pon_('DCC_UnitSearchPath', '$(My-Path)');
  Check('P3 remove-property y set-property otra vez: sin nota', Es(Rq, SN_CFG_PROPERTY_QUITADA_FMT) and
    Es(R, SN_CFG_PROPERTY_PUESTA_FMT) and not R.Contains('EMPTY'), Dice([Copy(Rq, 1, 300), Copy(R, 1, 600)]));
  R := Srv_.Call('delphi_build', ['project', Pproj, 'platform', 'Win64'], 300);
  Check('P3 ...y compila', TJson.De(R)['success'].Si, Copy(R, 1, 400));
  var Fdir := Jaula + '\frm';
  CreaCarpeta(Fdir);
  EscribeDos(Fdir + '\UFrame1.pas', '''
    unit UFrame1;
    interface
    uses
      Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, System.Classes;
    type
      TFrame1 = class(TFrame)
        Edit1: TEdit;
        Label1: TLabel;
      end;
    implementation
    {$R *.dfm}
    end.

    ''');
  EscribeDos(Fdir + '\UFrame1.dfm', '''
    object Frame1: TFrame1
      Left = 0
      Top = 0
      Width = 200
      Height = 100
      TabOrder = 0
      object Edit1: TEdit
        Left = 8
        Top = 8
        Width = 121
        Height = 23
        TabOrder = 0
        Text = 'Edit1'
      end
      object Label1: TLabel
        Left = 8
        Top = 40
        Width = 34
        Height = 15
        Caption = 'Label1'
      end
    end

    ''');
  EscribeDos(Fdir + '\UForm1.pas', '''
    unit UForm1;
    interface
    uses
      Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, System.Classes, UFrame1;
    type
      TForm1 = class(TForm)
        Frame11: TFrame1;
        Button1: TButton;
      end;
    var
      Form1: TForm1;
    implementation
    {$R *.dfm}
    end.

    ''');
  Fdfm := Fdir + '\UForm1.dfm';
  EscribeDos(Fdfm, '''
    object Form1: TForm1
      Left = 0
      Top = 0
      Caption = 'Form1'
      ClientHeight = 200
      ClientWidth = 300
      inline Frame11: TFrame1
        Left = 8
        Top = 8
        Width = 200
        Height = 100
        TabOrder = 0
        inherited Edit1: TEdit
          Text = 'uno'
        end
      end
      object Button1: TButton
        Left = 8
        Top = 120
        Width = 75
        Height = 25
        Caption = 'Button1'
        TabOrder = 1
      end
    end

    ''');
  R := Dsg(['command', 'get', 'component', 'Frame11.Edit1']);
  Check('F1 get Frame11.Edit1: su bloque inherited, y la cabecera por su ruta', not Fallo(R) and
    R.Contains('Text = ''uno''') and R.StartsWith('Frame11.Edit1 (TEdit)'), Copy(R, 1, 400));
  R := Dsg(['command', 'set', 'component', 'Frame11.Edit1', 'prop', 'Text', 'value', '''dos''']);
  T := LeeUno(Fdfm);
  Check('F2 set Frame11.Edit1 Text: escrito en su bloque inherited, dentro del inline', not Fallo(R) and
    T.Contains('    inherited Edit1: TEdit'#13#10'      Text = ''dos'''#13#10'    end'#13#10'  end'), Copy(R, 1, 400) +
    ' | ' + Copy(T, 1, 600));
  R := Dsg(['command', 'set', 'component', 'Nada', 'prop', 'Caption', 'value', '''x''']);
  Check('F3 un nombre que no esta: DSGN-078 lista Frame11.Edit1 por su ruta y no manda a editarlo alli',
    Es(R, SR_DESIGNER_COMPONENTE_NO_ESTA_FMT) and R.Contains('Frame11.Edit1') and not R.Contains('edit it there') and
    R.Contains('(Frame11.<name>)'), Copy(R, 1, 500));
  var Antes := Crudo(Fdfm);
  R := Dsg(['command', 'delete', 'component', 'Frame11.Edit1']);
  Check('F4 control: delete Frame11.Edit1 se niega (es del frame) y el fichero no cambia',
    Es(R, SR_DESIGNER_DENTRO_DE_INLINE_FMT) and (Crudo(Fdfm) = Antes), Copy(R, 1, 400));
  R1 := Dsg(['command', 'set', 'component', 'Frame11.Nada', 'prop', 'Caption', 'value', '''x''']);
  R2 := Dsg(['command', 'set', 'component', 'Button1.Edit1', 'prop', 'Text', 'value', '''x''']);
  Check('F5 control: Frame11.Nada y Button1.Edit1 (Button1 no es un frame): DSGN-078, nada escrito',
    Es(R1, SR_DESIGNER_COMPONENTE_NO_ESTA_FMT) and Es(R2, SR_DESIGNER_COMPONENTE_NO_ESTA_FMT) and (Crudo(Fdfm) = Antes),
    Dice([Copy(R1, 1, 300), Copy(R2, 1, 300)]));
  // a secas, Edit1 es del form (su FindComponent): el del frame va por su ruta
  R1 := Dsg(['command', 'get', 'component', 'Edit1']);
  R2 := Dsg(['command', 'set', 'component', 'Edit1', 'prop', 'Text', 'value', '''x''']);
  Check('F6 Edit1 a secas, solo en el frame: get y set dicen que no esta y nombran la ruta, nada escrito',
    Es(R1, SR_DESIGNER_COMPONENTE_NO_ESTA_FMT) and R1.Contains('Frame11.Edit1') and
    Es(R2, SR_DESIGNER_COMPONENTE_NO_ESTA_FMT) and R2.Contains('Frame11.Edit1') and (Crudo(Fdfm) = Antes),
    Dice([Copy(R1, 1, 300), Copy(R2, 1, 300)]));
  // ...y con un Edit1 propio en el form, cada uno es el suyo
  T := LeeUno(Fdfm).Replace('    Caption = ''Button1'''#13#10'    TabOrder = 1'#13#10'  end'#13#10,
    '    Caption = ''Button1'''#13#10'    TabOrder = 1'#13#10'  end'#13#10'  object Edit1: TEdit'#13#10'    Left = ' +
        '100'#13#10'    Top = 120'#13#10'    Width = 121'#13#10'    Height = 23'#13#10'    TabOrder = 2'#13#10'    Text ' +
        '= ''propio'''#13#10'  end'#13#10);
  Escribe(Fdfm, T, Ansi);
  var Fpas := Fdir + '\UForm1.pas';
  // leido ANTES de abrir para escribir, que lo vacia
  var P := LeeUno(Fpas);
  Escribe(Fpas, P.Replace('    Button1: TButton;', '    Button1: TButton;'#13#10'    Edit1: TEdit;'), Ansi);
  R := Dsg(['command', 'set', 'component', 'Frame11.Edit1', 'prop', 'Text', 'value', '''tres''']);
  T := LeeUno(Fdfm);
  // el fixture vale: la clase del form sigue en su unidad
  Check('F7 set Frame11.Edit1 con un Edit1 en el form: cambia el del frame y no el del form', not Fallo(R) and
    T.Contains('    inherited Edit1: TEdit'#13#10'      Text = ''tres''') and T.Contains('Text = ''propio''') and
    not Es(R, SN_DESIGNER_BINDING_NOCLASS_FMT), Copy(R, 1, 400) + ' | ' + Copy(T, 1, 900));
  R := Dsg(['command', 'get', 'component', 'Edit1']);
  Check('F8 get Edit1 con uno en el form: el del form', not Fallo(R) and R.Contains('Text = ''propio'''), Copy(R, 1, 400));
  R := Dsg(['command', 'set', 'component', 'Edit1', 'prop', 'Text', 'value', '''cuatro''']);
  T := LeeUno(Fdfm);
  Check('F9 set Edit1: el del form, y el del frame se queda', not Fallo(R) and T.Contains('Text = ''cuatro''') and
    T.Contains('Text = ''tres''') and not T.Contains('''propio'''), Copy(R, 1, 400) + ' | ' + Copy(T, 1, 900));
  // la papelera de esa carpeta (los set de arriba dejan sus copias) como raiz: todas son copias
  R := Srv_.Call('delphi_list', ['root', Fdir + '\' + PAPELERA, 'pattern', '*.*', 'includetrash', True]);
  var J := TJson.De(R);
  Check('L1 list con la raiz DENTRO de la papelera: todas sus entradas son copias, ninguna viva', (J['total'].Num(0) > 0) and
    (J['shownTrash'].Num(0) + J['shownMarkers'].Num(0) = J['total'].Num), Copy(R, 1, 500));
  // remove-unit con la entrada como la lista el proyecto (relativa): desde su .dpr, no desde el servidor
  var Udir := Jaula + '\quita';
  Srv_.Call('delphi_create', ['kind', 'project-vcl', 'name', 'Quita', 'dir', Udir]);
  var Uproj := Udir + '\Quita.dproj';
  R := Srv_.Call('delphi_create', ['kind', 'unit', 'name', 'ULibRel', 'dir', 'Lib', 'project', Uproj]);
  Check('U0 fixture: ULibRel en Lib, en el proyecto', not Fallo(R) and LeeUno(Udir + '\Quita.dpr').Contains('ULibRel'),
    Copy(R, 1, 300));
  R := Srv_.Call('delphi_config', ['project', Uproj, 'command', 'remove-unit', 'path', 'Lib\ULibRel.pas']);
  Check('U1 remove-unit Lib\ULibRel.pas (relativa, dentro): quitada y SIN decir que esta fuera de lo legible',
    Es(R, SN_UNIT_REMOVED_FMT) and not Es(R, SN_UNIT_REMOVED_FUERA_FMT) and R.Contains('Lib\ULibRel.pas is still on disk') and
    not LeeUno(Udir + '\Quita.dpr').Contains('ULibRel'), Copy(R, 1, 400));
  // CREATE-035 nombra los kinds de verdad con los que va el parametro, no la familia ('form' no es un kind)
  R := Srv_.Call('delphi_create', ['kind', 'unit', 'name', 'UFn', 'project', Uproj, 'formname', 'X']);
  Check('K2 formname con kind=unit: CREATE-035 y "goes with" nombra form-vcl...datamodule, no "form"',
    Es(R, SR_CREATE_NO_VA_CON_KIND_FMT) and R.Contains('form-vcl') and R.Contains('datamodule') and
    not DiceQueVaCon(R, 'form'), Copy(R, 1, 400));
  // add-deployfile como el Deployment Manager del IDE: el .dproj (su seccion Deployment) y el .deployproj
  var Ddir := Jaula + '\dep';
  // FMX: DF8 despliega a OSX64, que un proyecto VCL nunca compila (A14 de la 1.23)
  Srv_.Call('delphi_create', ['kind', 'project-fmx', 'name', 'Dep', 'dir', Ddir]);
  Dproj := Ddir + '\Dep.dproj';
  var Dmani := Ddir + '\Dep.deployproj';
  CreaCarpeta(Ddir + '\datos');
  EscribeDos(Ddir + '\datos\datos.txt', 'dato'#10);
  CreaCarpeta(Jaula + '\fuera');
  var Externo := Jaula + '\fuera\externo.txt';
  EscribeDos(Externo, 'externo'#10);
  R := Srv_.Call('delphi_config', ['project', Dproj, 'command', 'add-deployfile', 'platform', 'Win64', 'path', Ddir +
    '\datos\datos.txt'], 240);
  T := LeeUno(Dproj);
  var M: string;
  if Existe(Dmani) then
    M := LeeUno(Dmani)
  else
    M := '';
  var Entrada := M.Substring(M.IndexOf('Include="datos\datos.txt"'));
  Entrada := Copy(Entrada, 1, Entrada.IndexOf('</DeployFile>'));
  Check('DF1 add-deployfile: en el .dproj como el Deployment Manager (relativa, la config activa, Class File, su ' +
      'Platform con RemoteName y Overwrite) y en el .deployproj UNA entrada de esa config, sin Required',
    Es(R, SN_CONFIG_DEPLOY_ADDED_FMT) and T.Contains('<Deployment Version="5">') and
    T.Contains('<DeployFile LocalName="datos\datos.txt" Configuration="Debug" Class="File">') and
    T.Contains('<Platform Name="Win64">') and T.Contains('<RemoteName>datos.txt</RemoteName>') and
    T.Contains('<Overwrite>true</Overwrite>') and Entrada.Contains('Condition="''$(Config)''==''Debug''"') and
    Entrada.Contains('<RemoteDir>Dep\</RemoteDir>') and Entrada.Contains('<DeployClass>File</DeployClass>') and
    not Entrada.Contains('<Required>') and (Veces('Include="datos\datos.txt"', M) = 1), Copy(R, 1, 400) + ' | ' +
    Copy(Entrada, 1, 400));
  R := Srv_.Call('delphi_build', ['project', Dproj, 'platform', 'Win64'], 600);
  Check('DF2 ...y el proyecto compila', TJson.De(R)['success'].Si, Copy(R, 1, 300));
  R := Srv_.Call('delphi_config', ['project', Dproj, 'command', 'add-deployfile', 'platform', 'Win64', 'path', Externo,
    'config', 'Release', 'remotedir', 'assets'], 240);
  T := LeeUno(Dproj);
  M := LeeUno(Dmani);
  Check('DF3 uno de la carpeta HERMANA: ..\ (IncludeFor, como el IDE), Release, .\assets\ en el .dproj y Dep\assets\ en ' +
      'el .deployproj; delante de datos\ (el orden ordinal del IDE)', Es(R, SN_CONFIG_DEPLOY_ADDED_FMT) and
    T.Contains('<DeployFile LocalName="..\fuera\externo.txt" Configuration="Release" Class="File">') and
    T.Contains('<RemoteDir>.\assets\</RemoteDir>') and (0 < T.IndexOf('LocalName="..\fuera')) and
    (T.IndexOf('LocalName="..\fuera') < T.IndexOf('LocalName="datos\')) and M.Contains('Include="..\fuera\externo.txt"') and
    M.Contains('<RemoteDir>Dep\assets\</RemoteDir>'), Copy(R, 1, 400));
  var LosDos: TArray<string> := [Crudo(Dproj), Crudo(Dmani)];
  R := Srv_.Call('delphi_config', ['project', Dproj, 'command', 'add-deployfile', 'platform', 'Win64', 'path', Externo,
    'config', 'Release', 'remotedir', 'assets'], 240);
  Check('DF4 el mismo otra vez: CFG-029 y nada escrito', Es(R, SN_CONFIG_DEPLOY_PRESENT_FMT) and
    Iguales([Crudo(Dproj), Crudo(Dmani)], LosDos), Copy(R, 1, 300));
  R := Srv_.Call('delphi_config', ['project', Dproj, 'command', 'add-deployfile', 'platform', 'Win64', 'path', Externo,
    'config', 'Nada'], 240);
  // (revisor de baterias de la 1.27) rechazado + 'Release' lo cumplia otra negativa que citara la config: es la de
  // ConfigDelBuild (Lsp.Dproj), con la lista de las que declara
  Check('DF5 una config que el proyecto no declara: negada con las que declara, nada escrito', Abre(R, SR_TEST_CONFIG_FMT) and
    R.Contains('Release') and Iguales([Crudo(Dproj), Crudo(Dmani)], LosDos), Copy(R, 1, 300));
  R := Srv_.Call('delphi_config', ['project', Dproj, 'command', 'view', 'section', 'deploy'], 240);
  var Vista := TJson.De(R)['deployFiles']['Win64'];
  Check('DF6 view section=deploy lee el .dproj: la entrada, su config y clase, y donde la deja',
    Vista.Trae('datos\datos.txt (Debug, File) -> Dep\datos.txt') and
    Vista.Trae('..\fuera\externo.txt (Release, File) -> Dep\assets\externo.txt'), Copy(Vista.Txt, 1, 400));
  R := Srv_.Call('delphi_config', ['project', Dproj, 'command', 'remove-deployfile', 'platform', 'Win64', 'path', Ddir +
    '\datos\datos.txt'], 240);
  T := LeeUno(Dproj);
  M := LeeUno(Dmani);
  Check('DF7 remove-deployfile: se va de los dos (1 en el proyecto, 1 en el .deployproj); el otro se queda',
    Es(R, SN_CONFIG_DEPLOY_REMOVED_FMT) and R.Contains('(entries removed: 1 in the project, 1 in its .deployproj)') and
    not T.Contains('datos\datos.txt') and not M.Contains('datos\datos.txt') and T.Contains('externo.txt') and
    M.Contains('externo.txt'), Copy(R, 1, 400));
  // con la forma de un .dproj del IDE (Vivo1221\despliegue, medido): la clase File con su carpeta en OSX64 y la raiz de cada
  // plataforma (ProjectRoot) deciden el destino; la entrada va tras las otras, ante las clases
  var Clases := '                <DeployClass Name="File">'#13#10'                    <Platform Name="OSX64">'#13#10'   ' +
      '                     <RemoteDir>Contents\Resources\StartUp\</RemoteDir>'#13#10'                        ' +
      '<Operation>0</Operation>'#13#10'                    </Platform>'#13#10'                </DeployClass>'#13#10'    ' +
      '            <ProjectRoot Platform="OSX64" Name="$(PROJECTNAME).app"/>'#13#10'                <ProjectRoot ' +
      'Platform="Linux64" Name="$(PROJECTNAME)"/>'#13#10;
  // byte a byte: su codificacion se queda
  var ElCrudo := Crudo(Dproj);
  EscribeCrudo(Dproj, ElCrudo.Replace('            </Deployment>', Clases + '            </Deployment>'));
  // la plataforma, declarada como el IDE: no se escribe para una que el proyecto no tiene
  Srv_.Call('delphi_config', ['project', Dproj, 'command', 'add-platform', 'platform', 'OSX64']);
  R := Srv_.Call('delphi_config', ['project', Dproj, 'command', 'add-deployfile', 'platform', 'OSX64', 'path', Ddir +
    '\datos\datos.txt'], 240);
  T := LeeUno(Dproj);
  M := LeeUno(Dmani);
  Check('DF8 con la clase y la raiz del IDE: OSX64 deja Dep.app\Contents\Resources\StartUp\ (sin RemoteDir en el ' +
      '.dproj), y la entrada va tras las otras y ante las clases', Es(R, SN_CONFIG_DEPLOY_ADDED_FMT) and
    M.Contains('<RemoteDir>Dep.app\Contents\Resources\StartUp\</RemoteDir>') and (0 < T.IndexOf('LocalName="..\fuera')) and
    (T.IndexOf('LocalName="..\fuera') < T.IndexOf('LocalName="datos\datos.txt"')) and
    (T.IndexOf('LocalName="datos\datos.txt"') < T.IndexOf('<DeployClass Name="File">')), Copy(R, 1, 400) + ' | ' +
    Copy(T.Substring(T.IndexOf('<Deployment')), 1, 900));
  // (Fable, revision de la 1.22.2) el grupo de la plataforma que se queda vacio vuelve a ser el del IDE, auto-cerrado, y el
  // siguiente add lo llena: no se quita ni se crea otro al final
  var GrupoW64 := '<ItemGroup Condition="''$(Platform)''==''Win64''"';
  R := Srv_.Call('delphi_config', ['project', Dproj, 'command', 'remove-deployfile', 'platform', 'Win64', 'path', Externo],
    240);
  M := LeeUno(Dmani);
  Check('DF9 remove del ultimo de Win64: su grupo queda como lo escribe el IDE, <ItemGroup .../> (ROJO: se quitaba)',
    Es(R, SN_CONFIG_DEPLOY_REMOVED_FMT) and M.Contains(GrupoW64 + '/>') and (Veces(GrupoW64, M) = 1), Copy(R, 1, 300) +
    ' | ' + Copy(M, 1, 1500));
  R := Srv_.Call('delphi_config', ['project', Dproj, 'command', 'add-deployfile', 'platform', 'Win64', 'path', Externo,
    'config', 'Release', 'remotedir', 'assets'], 240);
  M := LeeUno(Dmani);
  Check('DF9 ...y otro add lo llena: un solo grupo de Win64', Es(R, SN_CONFIG_DEPLOY_ADDED_FMT) and
    M.Contains(GrupoW64 + '>') and (Veces(GrupoW64, M) = 1), Copy(M, 1, 1500));
  // lo que solo esta en el .deployproj: solo los ficheros ANADIDOS (clase File) se pierden al regenerarlo el IDE; lo de las
  // demas clases lo genera el de ellas y no se dice nada de ello
  var Plantado := '        <DeployFile Include="solo\manual.txt" Condition="''$(Config)''==''Debug''">'#13#10'          ' +
      '  <RemoteDir>Dep\</RemoteDir>'#13#10'            <RemoteName>manual.txt</RemoteName>'#13#10'            ' +
      '<DeployClass>File</DeployClass>'#13#10'            <Operation>0</Operation>'#13#10'            ' +
      '<Overwrite>True</Overwrite>'#13#10'        </DeployFile>'#13#10'        <DeployFile ' +
      'Include="$(BDS)\Redist\win64\otra.dll" Condition="''$(Config)''==''Debug''">'#13#10'            ' +
      '<RemoteDir>Dep\</RemoteDir>'#13#10'            <RemoteName>otra.dll</RemoteName>'#13#10'            ' +
      '<DeployClass>DependencyModule</DeployClass>'#13#10'            <Operation>0</Operation>'#13#10'            ' +
      '<Overwrite>True</Overwrite>'#13#10'        </DeployFile>'#13#10;
  ElCrudo := Crudo(Dmani);
  EscribeCrudo(Dmani, StringReplace(ElCrudo, GrupoW64 + '>'#13#10, GrupoW64 + '>'#13#10 + Plantado, []));
  R := Srv_.Call('delphi_config', ['project', Dproj, 'command', 'view', 'section', 'deploy'], 240);
  var Solo := TJson.De(R)['deployFilesOnlyInManifest']['Win64'].Txt;
  Check('DF10 view: deployFilesOnlyInManifest lleva el File plantado y no el de otra clase (ROJO: los dos, con una nota ' +
      'que de la otra clase es falsa)', Solo.Contains('solo\\manual.txt') and not Solo.Contains('otra.dll') and
    Es(R, SN_CONFIG_DEPLOY_SOLO_MANIFIESTO), Copy(Solo, 1, 400));
  // en OTRA unidad no hay forma relativa: la entrada va absoluta, como la escribe el Deployment Manager con un fichero de otra
  // letra (IncludeFor). Una letra de subst sobre una carpeta de la jaula, y RAIZ de un servidor suyo (una letra que no es raiz
  // es de fuera para la jaula: GUARD-002, srv0:); quitada al acabar
  var OtraDir := Jaula + '\otraunidad';
  CreaCarpeta(OtraDir);
  EscribeDos(OtraDir + '\lejano.txt', 'lejano'#10);
  var Letra := LetrasLibres(1)[0];
  var Lejano := Letra + ':\lejano.txt';
  var Puesta := (Ejecuta(['subst', Letra + ':', OtraDir]).Codigo = 0);
  var S13: TCliente := nil;
  try
    Check(Format('DF13 fixture: una letra de subst (%s:) sobre una carpeta de la jaula', [Letra]), Puesta and
      TFile.Exists(Lejano), Letra);
    S13 := Arranca(['DELPHI_MCP_ROOTS=' + Jaula + ';' + Letra + ':\'], 600, '', '', 'c1222-df13');
    R := S13.Call('delphi_config', ['project', Dproj, 'command', 'add-deployfile', 'platform', 'Win64', 'path', Lejano], 240);
    T := LeeUno(Dproj);
    M := LeeUno(Dmani);
    Check('DF13 un fichero en OTRA unidad: la entrada absoluta (no hay forma relativa), en el .dproj y en el .deployproj',
      Es(R, SN_CONFIG_DEPLOY_ADDED_FMT) and T.Contains(Format('<DeployFile LocalName="%s" Configuration="Debug" Class="File">',
      [Lejano])) and (Veces(Format('Include="%s"', [Lejano]), M) = 1), Copy(R, 1, 400));
    LosDos := [Crudo(Dproj), Crudo(Dmani)];
    R := S13.Call('delphi_config', ['project', Dproj, 'command', 'add-deployfile', 'platform', 'Win64', 'path', Lejano], 240);
    Check('DF13 ...el mismo otra vez: CFG-029 y nada escrito', Es(R, SN_CONFIG_DEPLOY_PRESENT_FMT) and
      Iguales([Crudo(Dproj), Crudo(Dmani)], LosDos), Copy(R, 1, 300));
    R := S13.Call('delphi_config', ['project', Dproj, 'command', 'remove-deployfile', 'platform', 'Win64', 'path', Lejano],
      240);
    T := LeeUno(Dproj);
    M := LeeUno(Dmani);
    Check('DF13 ...y remove la quita de los dos', Es(R, SN_CONFIG_DEPLOY_REMOVED_FMT) and not T.Contains(Lejano) and
      not M.Contains(Lejano), Copy(R, 1, 400));
  finally
    if S13 <> nil then
      Cierra(S13);
    Ejecuta(['subst', Letra + ':', '/d']);
  end;
  // sin <BorlandProject> (CFG-143) y SIN .deployproj: el que se genera y su <Import> se van con el fallo
  var D3dir := Jaula + '\dep3';
  Srv_.Call('delphi_create', ['kind', 'project-console', 'name', 'Dep3', 'dir', D3dir]);
  var D3 := D3dir + '\Dep3.dproj';
  T := LeeUno(D3);
  Escribe(D3, TRegEx.Replace(T, '(?s)\s*<BorlandProject>.*</BorlandProject>', ''), Ansi);
  Antes := Crudo(D3);
  EscribeDos(D3dir + '\datos.txt', 'dato'#10);
  R := Srv_.Call('delphi_config', ['project', D3, 'command', 'add-deployfile', 'platform', 'Win64', 'path', D3dir +
    '\datos.txt'], 240);
  Check('DF11 sin <BorlandProject>: CFG-143, y ni manifiesto generado ni su Import (ROJO: se quedaban; todo o nada, Fable)',
    Es(R, SR_CFG_DEPLOY_SIN_BORLANDPROJECT_FMT) and not Existe(D3dir + '\Dep3.deployproj') and (Crudo(D3) = Antes),
    Copy(R, 1, 400));
  // una seccion <Deployment/> vacia y auto-cerrada: se abre con la entrada dentro
  T := LeeUno(D3).Replace('</ProjectExtensions>',
    '    <BorlandProject>'#13#10'            <Deployment Version="5"/>'#13#10'        </BorlandProject>'#13#10'    ' +
        '</ProjectExtensions>');
  Escribe(D3, T, Ansi);
  R := Srv_.Call('delphi_config', ['project', D3, 'command', 'add-deployfile', 'platform', 'Win64', 'path', D3dir +
    '\datos.txt'], 240);
  T := LeeUno(D3);
  Check('DF12 <Deployment Version="5"/> auto-cerrada: se abre con la entrada dentro, una sola seccion',
    Es(R, SN_CONFIG_DEPLOY_ADDED_FMT) and (Veces('<Deployment', T) = 1) and not T.Contains('<Deployment Version="5"/>') and
    T.Contains('<DeployFile LocalName="datos.txt" Configuration="Debug" Class="File">'), Copy(R, 1, 300) + ' | ' +
    Cola(T, 900));
  // UN juez de la configuracion para build, test y config (Fable, revision de la 1.22.2: con un proyecto que no declara
  // ninguna, config negaba lo que build aceptaba, y add-deployfile sin config= tomaba la seleccionada)
  T := LeeUno(D3);
  Escribe(D3, TRegEx.Replace(T, '(?s)\s*<BuildConfiguration Include=.*?</BuildConfiguration>', ''), Ansi);
  R := Srv_.Call('delphi_config', ['project', D3, 'command', 'add-deployfile', 'platform', 'Win64', 'path', D3dir +
    '\datos.txt', 'config', 'Release'], 240);
  R2 := Srv_.Call('delphi_config', ['project', Dproj, 'command', 'set-active', 'config', 'Inventada'], 240);
  Check('CF1 sin configuraciones declaradas, add-deployfile config=Release vale como en build (ROJO: CFG-116 con ' +
      '"(none)"); y una que no declara es CFG-107 tambien en config', Es(R, SN_CONFIG_DEPLOY_ADDED_FMT) and
    Es(R2, SR_TEST_CONFIG_FMT), Dice([Copy(R, 1, 300), Copy(R2, 1, 300)]));
  // ...pero set-active ESCRIBE: en un .dproj sin configuraciones no deja por defecto una que no declara (quinta ronda de
  // Fable: desde d7f03fc escribia la que se tecleara)
  Antes := Crudo(D3);
  R := Srv_.Call('delphi_config', ['project', D3, 'command', 'set-active', 'config', 'Release'], 240);
  Check('CF2 set-active config= en un .dproj sin configuraciones: CFG-145 y el .dproj intacto (ROJO contra r1222t: ' +
      'escribia <Config>Release</Config>)', Es(R, SR_CFG_SET_ACTIVE_SIN_CONFIGS_FMT) and (Crudo(D3) = Antes), Copy(R, 1, 300));
  // LA regla de delete:true en las dos gemelas y en un bloque de una tanda (Fable, revision de la 1.22.2)
  var Notas := Jaula + '\notas.md';
  Escribe(Notas, '# Uso'#13#10'uno'#13#10'dos'#13#10'tres'#13#10);
  Antes := Crudo(Notas);
  R := Srv_.Call('delphi_textedit', ['path', Notas, 'old', '# Uso', 'new', '# Instalacion', 'delete', True]);
  Check('DL1 textedit delete=true con new: EDIT-057 y nada escrito (ROJO: borraba la linea y tiraba new)',
    Es(R, SR_EDIT_DELETE_TRUE_LLEVA_NEW) and (Crudo(Notas) = Antes), Copy(R, 1, 300));
  R := Srv_.Call('delphi_textedit', ['path', Notas, 'edits', Lista([Obj(['old', 'uno'#10'dos', 'new', 'x', 'delete', True])])]);
  Check('DL2 un bloque de una tanda con delete y new: EDIT-057 y nada escrito (ROJO: el bloque pasaba a ser new)',
    Es(R, SR_EDIT_DELETE_TRUE_LLEVA_NEW) and (Crudo(Notas) = Antes), Copy(R, 1, 300));
  R := Srv_.Call('delphi_textedit', ['path', Notas, 'edits', Lista([Obj(['old', 'uno'#10'dos', 'delete', True])])]);
  Check('DL3 control: un bloque con delete y sin new se borra entero', not Fallo(R) and
    (Crudo(Notas) = '# Uso'#13#10'tres'#13#10), Copy(R, 1, 300));
  var Upas := Jaula + '\UBorra.pas';
  Escribe(Upas, 'unit UBorra;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10);
  Antes := Crudo(Upas);
  R := Srv_.Call('delphi_edit', ['path', Upas, 'edits',
    Lista([Obj(['old', 'interface'#10#10'implementation', 'new', 'x', 'delete', True])])]);
  Check('DL4 delphi_edit: el mismo bloque con delete y new, EDIT-057 y nada escrito (ROJO igual)',
    Es(R, SR_EDIT_DELETE_TRUE_LLEVA_NEW) and (Crudo(Upas) = Antes), Copy(R, 1, 300));
  var Plano := Jaula + '\plano';
  CreaCarpeta(Plano);
  R := Srv_.Call('delphi_git', ['repo', Plano, 'command', 'status']);
  Check('G1 git en una carpeta sin repo: GIT-082 NOT_FOUND', Es(R, SR_GIT_NO_ES_REPO_FMT) and (Resultado(R) = 'NOT_FOUND'),
    Copy(R, 1, 300));
  var Cinco := Plano + '\UCinco.pas';
  EscribeDos(Cinco, '''
    unit UCinco;
    interface
    implementation

    end.

    ''');
  R := Srv_.Call('delphi_read', ['path', Cinco, 'fromline', 9]);
  Check('R1 read con fromline pasado el final: READ-010 y fromline=9', Es(R, SR_EDIT_DESDE_MAS_ALLA_FINAL_FMT) and
    R.Contains('fromline=9'), Copy(R, 1, 300));
  R := Srv_.Call('delphi_create', ['kind', 'form-vcl', 'name', 'UFormSuelto', 'dir', Plano]);
  Check('C1 create form-vcl sin project: CREATE-036 (no un GUARD-018 generico)', Es(R, SR_CREATE_FORM_NEED_PROJECT) and
    not Existe(Plano + '\UFormSuelto.pas'), Copy(R, 1, 300));
  R := Srv_.Call('delphi_create', ['kind', 'project-web', 'name', 'Lib', 'dir', Jaula + '\lib1']);
  Check('C2 create project-web: CREATE-011 nombra include, que tambien va suelto', Es(R, SR_CREATE_PROJECT_KIND) and
    R.Contains('include') and not Existe(Jaula + '\lib1'), Copy(R, 1, 400));
  R := Srv_.Call('delphi_build', ['project', Pproj, 'target', 'Build', 'profile', 'noexiste'], 300);
  Check('D1 un perfil que no existe: PAS-053 NOT_FOUND', Es(R, SR_PROFILE_NO_EXISTE_FMT) and (Resultado(R) = 'NOT_FOUND'),
    Copy(R, 1, 300));
  R := Srv_.Call('delphi_build', ['project', Pproj, 'platform', 'Win64'], 300);
  J := TJson.De(R);
  Check('B2 un build que compila dice durationMs', J['success'].Si and J['durationMs'].EsEntero and (J['durationMs'].Num > 0),
    Copy(R, 1, 300));
  R := Pon_('DCC_UnitSearchPath', '%2E%2E\%2E%2E\%2E%2E\%2E%2E\Fuera1222;$(DCC_UnitSearchPath)');
  R := Srv_.Call('delphi_build', ['project', Pproj, 'platform', 'Win64'], 300);
  Check('B1 BUILD-050 de un %2E%2E escrito: lo cita tambien como esta escrito', Es(R, SR_BUILD_LECTURA_FUERA_FMT) and
    R.Contains('written in the project as %2E%2E'), Copy(R, 1, 600));
  R := Srv_.Call('delphi_search', ['root', Cinco, 'query', 'unit', 'pattern', '*.md']);
  Check('S1 search de UN fichero con un pattern que no lo elige: SEARCH-009, nada buscado',
    Es(R, SR_SEARCH_PATTERN_CON_FICHERO_FMT) and not R.Contains('"hits"'), Copy(R, 1, 300));
  R := Srv_.Call('delphi_search', ['root', Cinco, 'query', 'unit', 'pattern', '*.pas']);
  Check('S2 control: con un pattern que SI lo elige, busca', R.Contains('"hits"') and not Fallo(R), Copy(R, 1, 300));
  var Adb: TCliente := Arranca(['DELPHI_MCP_ADB_DEVICES=SERIALX'], 120, '', '', 'c1222adb');
  R := Adb.Call('delphi_adb', ['command', 'devices', 'device', 'SERIALX'], 60);
  Check('A1 adb devices con un device permitido: ADB-028 (no va con devices)', Es(R, SR_ADB_NO_VA_CON_COMANDO_FMT) and
    R.Contains('"device"'), Copy(R, 1, 300));
  // el comodin de las listas blancas, UNO para las cuatro (EsComodinDeLista; David, 23-oct: "comodin para todas"): GitRemotes
  // y AdbAllowedDevices no lo admitian y GitRemotes=* lo negaba todo (censo de Fable, R18)
  var Gdir := Jaula + '\gitw';
  CreaCarpeta(Gdir);
  Ejecuta(['git', 'init', '-q'], Gdir);
  Ejecuta(['git', 'remote', 'add', 'lejos', 'maquina-que-no-existe.invalid:org/repo.git'], Gdir);
  var Com: TCliente := Arranca(['DELPHI_MCP_GIT_REMOTES=*', 'DELPHI_MCP_ADB_DEVICES=*'], 120, '', '', 'c1222comodin');
  R1 := Com.Call('delphi_git', ['repo', Gdir, 'command', 'fetch', 'remote', 'lejos'], 90);
  R2 := Com.Call('delphi_adb', ['command', 'logcat', 'device', 'CUALQUIERA123'], 90);
  // (revisor de baterias de la 1.27) y la orden LLEGO a git: SR_GIT_REMOTE_OFF_FMT tambien cita el host y pasaba (mutante
  // Lsp.Args GitRemoteDenied `if Allowed = ''` -> `if True`) y en positivo: la orden LLEGO a adb (un "not in" solo pasaba con
  // cualquier otra negativa; quinta ronda de Fable)
  Check('W1 GitRemotes=* y AdbAllowedDevices=*: el comodin vale como en RemoteHosts (ROJO: la lista los negaba por su ' +
      'host y su dispositivo)', not Es(R1, SR_GIT_REMOTE_HOST_FMT) and LlegoAGit(R1) and
    R1.Contains('maquina-que-no-existe') and not Es(R2, SR_ADB_ALLOWLIST_FMT) and LlegoAAdb(R2),
    Dice([Copy(R1, 1, 300), Copy(R2, 1, 300)]));
  R := Srv_.Call('delphi_components', ['platform', 'Win64', 'filter', 'algo'], 120);
  Check('K1 components con platform y filter: COMP-011 INVALID_PARAM y sin contestar a medias',
    Es(R, SR_COMPONENTS_NO_VA_CON_MODO_FMT) and (Resultado(R) = 'INVALID_PARAM') and
    not Es(R, SN_COMPONENTS_PLATFORM_HEAD_FMT), Copy(R, 1, 300));
  var Ldir := Jaula + '\lsp';
  R := Srv_.Call('delphi_create', ['kind', 'project-console', 'name', 'Lsp', 'dir', Ldir]);
  var Lproj := Ldir + '\Lsp.dproj';
  R := Srv_.Call('delphi_create', ['kind', 'unit', 'name', 'UFoo', 'project', Lproj, 'content', '''
    unit UFoo;
    interface
    uses System.SysUtils;
    type
      TFoo = class
        procedure Bar;
      end;
    implementation
    procedure TFoo.Bar;
    begin
      Writeln(IntToStr(1));
    end;
    procedure Usa;
    var F: TFoo;
    begin
      F := TFoo.Create;
      F.Bar;
    end;
    end.

    ''']);
  var Ufoo := Ldir + '\UFoo.pas';
  Check('D0 fixture: UFoo en un proyecto', Existe(Ufoo), Copy(R, 1, 200));
  R := Motor('delphi_definition', ['path', Ufoo, 'line', 16, 'character', 4, 'kind', 'implementation']);
  // la ubicacion, por sus campos de la casa (line0/character0, DecorateLocations)
  Check('D2 definition kind=implementation de F.Bar: el cuerpo, con character0 en Bar (15), no 0', R.Contains('"line0":8') and
    R.Contains('"character0":15'), Copy(R, 1, 500));
  Check('D2b ...y su rango es el nombre entero: el end, que el motor da en la 0, detras de el (18; hasta la 1.41, vacio)',
    R.Contains('"end":{"line":8,"character":18}'), Copy(R, 1, 500));
  R := Motor('delphi_hover', ['path', Ufoo, 'line', 10, 'character', 12]);
  Check('H1 hover de IntToStr: el enlace como ruta de la casa y linea, sin file:///', not R.Contains('file:///') and
    R.Contains('System.SysUtils.pas') and R.Contains(', line '), Copy(R, 1, 500));
  var Enlace := TRegEx.Match(R, '\((srv\w:.*?System\.SysUtils\.pas), line (\d+)\)');
  if Enlace.Success then
  begin
    Rr := Srv_.Call('delphi_read', ['path', Enlace.Groups[1].Value, 'fromline', StrToInt(Enlace.Groups[2].Value), 'toline',
      StrToInt(Enlace.Groups[2].Value)]);
  end
  else
    Rr := '(sin ruta en el hover)';
  Check('H1b ...y esa ruta y esa linea las lee delphi_read: la de IntToStr', Rr.Contains('IntToStr'), Copy(Rr, 1, 300));
  EscribeDos(Plano + '\UCaso.pas', '''
    unit UCaso;
    interface
    implementation
    end.

    ''');
  // por la forma LARGA: con un trozo 8.3 en la ruta (el TEMP de esta maquina) la entrada la alarga entera con las mayusculas
  // del disco y no se ve; en D:\ (produccion, sin ~) llegaba tal cual y renombraba (medido)
  var Largo_ := Larga(Plano);
  R := Srv_.Call('delphi_edit', ['path', Largo_ + '\UCASO.PAS', 'old', 'interface', 'new', 'interface'#10'// uno']);
  Check('N1 delphi_edit de UCASO.PAS: escrito, y el fichero sigue llamandose UCaso.pas', not Fallo(R) and
    MatchStr('UCaso.pas', Nombres(Plano)) and LeeUno(Plano + '\UCaso.pas').Contains('// uno'),
    Dice([Copy(R, 1, 200), Junta(LosQue(Nombres(Plano), function(const N: string): Boolean
begin
  Result := (N.ToLower = 'ucaso.pas');
end))]));
  EscribeDos(Plano + '\Notas.txt', 'uno'#10'dos'#10);
  R := Srv_.Call('delphi_textedit', ['path', Largo_ + '\NOTAS.TXT', 'old', 'dos', 'new', 'tres']);
  Check('N2 delphi_textedit de NOTAS.TXT: escrito, y sigue llamandose Notas.txt', not Fallo(R) and
    MatchStr('Notas.txt', Nombres(Plano)), Dice([Copy(R, 1, 200),
    Junta(LosQue(Nombres(Plano), function(const N: string): Boolean
begin
  Result := (N.ToLower = 'notas.txt');
end))]));
  R := Srv_.Call('delphi_docs', ['command', 'search', 'query', 'FormatDateTime', 'limit', 25], 240);
  J := TJson.De(R);
  var Res := J['results'];
  Check('O1 docs search que cabe en limit: total = los resultados que salen', Res.Algo and
    (J['total'].Num = Length(Res.Lista)), Dice([J['total'].Txt, Length(Res.Lista), Copy(R, 1, 300)]));
  var Dig := Jaula + '\dig';
  CreaCarpeta(Dig);
  EscribeDos(Dig + '\UConst2.pas', '''
    unit UConst2;
    interface
    const MAX_UNO = 1;
    const
      TIPADA: Integer = 5;
      NOMBRES: array[0..1] of string = ('a', 'b');
    var
      GContador: Integer;
    implementation
    end.

    ''');
  R := Srv_.Call('delphi_symbols', ['path', Dig], 240);
  Check('Y1 digest de carpeta: const de una linea, constantes con tipo y variables',
    TraeTodas(R, ['MAX_UNO', 'TIPADA', 'NOMBRES', 'GContador']), Copy(R, 1, 600));
  // sin prediccion (ninguna) tambien mide: la cola de un LCG SIEMPRE tiene un 'bajo' que la explica, asi que no encontrarlo ya
  // dice que no es del LCG (Fable lo leyo como vacuo, revision de la 1.22.2). Contra una cola de GUID, que acierte alguna de
  // las 1,34 es un falso rojo de 3 entre 10^10: se acepta
  var LosIds := CadaNumero(0, 1, function(X: Integer): string
begin
  Result := IdDeChangeset(Srv_.Call('delphi_changeset', ['command', 'begin']));
end);
  var Preds: TArray<string>;
  if LosIds[0] <> '' then
    Preds := SiguientesDeRandom(LosIds[0].Substring(LosIds[0].LastIndexOf('-') + 1))
  else
    Preds := nil;
  Check('CS1 la cola del id de un changeset no se predice desde el anterior (era un LCG)', (LosIds[0] <> '') and (LosIds[1] <> '') and
    (Length(LosIds[1].Substring(LosIds[1].LastIndexOf('-') + 1)) = 8) and not MatchStr(LosIds[1].Substring(LosIds[1].LastIndexOf('-') + 1), Preds),
    Dice([Junta(LosIds), Junta(Ordena(Preds))]));
  for var I in LosIds do
  begin
    if I <> '' then
      Srv_.Call('delphi_changeset', ['command', 'rollback', 'id', I]);
  end;
  var Ref := Base + '\ref';
  CreaCarpeta(Ref);
  var NoEsta := Base + '\no-esta';
  var Jg: TCliente := Arranca(['DELPHI_MCP_ROOTS=' + Jaula + ';' + NoEsta, 'DELPHI_MCP_READONLY_ROOTS=' + Ref], 120, '', '',
    'c1222jaula');
  R := Jg.Call('delphi_search', ['root', Base + '\srv', 'query', 'x']);
  Check('J1 GUARD-002 nombra la raiz de solo lectura (marcada) y no la que no existe', Es(R, SR_JAIL_FMT) and
    TRegEx.Match(R, '\\ref\\? \(read-only\)').Success and not R.Contains('no-esta'), Copy(R, 1, 500));
  // ...y las otras dos negativas que nombran las raices, por la MISMA lista (Fable, revision de la 1.22.2: GUARD-021 y
  // GUARD-039 la componian con todas las de escritura)
  R1 := Jg.Call('delphi_read', ['path', 'srv\x.pas']);
  R2 := Jg.Call('delphi_read', ['path', '<server>\x.pas']);
  Check('J2 GUARD-021 y GUARD-039 nombran las raices como GUARD-002 (ROJO: la que no existe, sin la de lectura)',
    Es(R1, SR_GUARD_RUTA_RELATIVA_FMT) and Es(R2, SR_GUARD_CASA_DEL_SERVIDOR_FMT) and
    Todos([R1, R2], function(const XLeido: string): Boolean
begin
  Result := TRegEx.Match(XLeido, '\\ref\\? \(read-only\)').Success and not XLeido.Contains('no-esta');
end), Dice([Copy(R1, 1, 400), Copy(R2, 1, 400)]));
  var Vdir := Jaula + '\pag';
  R := Srv_.Call('delphi_create', ['kind', 'project-vcl', 'name', 'Pag', 'dir', Vdir]);
  var Vdfm := Vdir + '\UMain.dfm';
  R := Srv_.Call('delphi_designer', ['command', 'insert', 'path', Vdfm, 'classname', 'TPageControl'], 240);
  Check('T0 fixture: un TPageControl en el form', not Fallo(R) and LeeUno(Vdfm).Contains('PageControl1'), Copy(R, 1, 300));
  R := Srv_.Call('delphi_designer', ['command', 'insert', 'path', Vdfm, 'classname', 'TTabSheet', 'parent', 'PageControl1'],
    240);
  T := LeeUno(Vdfm);
  // dentro del TPageControl: su bloque es el unico de sangria 2, y la pagina va con la 4, detras de el
  var IPc := T.IndexOf('  object PageControl1: TPageControl');
  Check('T1 insert de un TTabSheet en el TPageControl: dentro de el', not Fallo(R) and (0 <= IPc) and
    (IPc < T.IndexOf('    object TabSheet1: TTabSheet')), Copy(R, 1, 400) + ' | ' + T.Substring(IPc, 400));
  // su nota: una pagina no guarda posicion (nada de 10,10) y dice cual abre (ActivePage, que se pone en codigo)
  Check('T5 la nota de una pagina: sin 10,10 y con la ActivePage de su control', Es(R, SN_DESIGNER_INSERT_SIN_SITIO_NOTE) and
    R.Contains('PageControl1.ActivePage := TabSheet1') and not R.Contains('10,10'), Copy(R, 1, 700));
  R := Srv_.Call('delphi_designer', ['command', 'preview', 'path', Vdfm], 240);
  Check('T1 ...y el form carga (preview)', not Fallo(R) and R.Contains('fidelity'), Copy(R, 1, 300));
  R := Srv_.Call('delphi_designer', ['command', 'insert', 'path', Vdfm, 'classname', 'TButton', 'parent', 'TabSheet1'], 240);
  Check('T2 control: un TButton en la pagina', not Fallo(R), Copy(R, 1, 300));
  Check('T6 control: la de un TButton sigue con su 10,10 y sin ActivePage', Es(R, SN_DESIGNER_INSERT_FMT) and
    R.Contains('10,10') and not R.Contains('ActivePage'), Copy(R, 1, 700));
  R := Srv_.Call('delphi_designer', ['command', 'insert', 'path', Vdfm, 'classname', 'TButton', 'parent', 'TabSheet1', 'props',
    'Left=40;Top=50'], 240);
  Check('T7 con su sitio en props, la nota no dice 10,10 (rondas de Opus)', Es(R, SN_DESIGNER_INSERT_FMT) and
    not R.Contains('10,10') and R.Contains('Top = 50'), Copy(R, 1, 700));
  R := Srv_.Call('delphi_designer', ['command', 'set', 'path', Vdfm, 'component', 'Nada', 'prop', 'Caption', 'value', '''x'''],
    240);
  R2 := Srv_.Call('delphi_designer', ['command', 'get', 'path', Vdfm, 'component', 'Nada'], 240);
  Check('T8 en un form SIN frames, la negativa de set y la de get no hablan de un frame en linea (rondas de Opus)',
    Es(R, SR_DESIGNER_COMPONENTE_NO_ESTA_FMT) and Es(R2, SR_DESIGNER_COMPONENTE_NO_ESTA_FMT) and
    not R.Contains('inline frame') and not R2.Contains('inline frame'), Dice([Copy(R, 1, 300), Copy(R2, 1, 300)]));
  Antes := Crudo(Vdfm);
  R := Srv_.Call('delphi_designer', ['command', 'insert', 'path', Vdfm, 'classname', 'TTabSheet'], 240);
  Check('T3 un TTabSheet en el form: DSGN-168 y nada escrito', Es(R, SR_DESIGNER_PAGINA_FMT) and (Crudo(Vdfm) = Antes),
    Copy(R, 1, 300));
  R := Srv_.Call('delphi_designer', ['command', 'set', 'path', Vdfm, 'component', 'TabSheet1', 'parent', 'FormMain'], 240);
  Check('T4 set parent= de la pagina al form: DSGN-168 y nada movido', Es(R, SR_DESIGNER_PAGINA_FMT) and (Crudo(Vdfm) = Antes),
    Copy(R, 1, 300));
end;

initialization
  Apunta('contratos_1222', 'contratos 1222', TContratos1222);

end.
