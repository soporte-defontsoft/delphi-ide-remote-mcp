unit Bat.BuscadorEnlaces1311;

{ Quien busca los proyectos que listan una unidad vuelve a cruzar los enlaces que se LEEN (K5, 1.31.1).

  En la 1.30 los sitios donde se buscaba (SitiosDeProyectos) eran cada carpeta de la subida y sus subcarpetas que la
  puerta de lectura dejaba leer: un junction de la jaula entraba. La 1.31.0 paso esa busqueda por EL recorredor de la
  mudanza (Lsp.Mudanzas.FicherosBajo), que no cruza un enlace nunca -tampoco si la raiz del recorrido lo es- porque la
  mudanza ESCRIBE. Quien solo lee (ProyectosDeLaSubida: ProjectsUsingUnit y WorkspacePackagesWithUnit) cruza ahora un
  enlace si lo de detras se lee (EnlaceLegible, la regla de quien recorre un arbol), con los ciclos cortados por la ruta
  real; la mudanza y fix-references siguen sin cruzar ninguno.

    E1 (guarda) insert de un frame del proyecto en un form nombrado por su ruta real: entra
    E2 insert del frame en un form alcanzado por un junction de la jaula: la carpeta del form ES el enlace y el .dpr
       esta a su lado; el frame solo lo encuentra el .dpr (FrameDelProyecto), y el form queda escrito. ROJO contra 1.31.0
    E3 la sugerencia de paquetes de un build (W1033): el .dpk detras de un junction de la jaula se sugiere. ROJO contra
       1.31.0
    M1 (control) ...y el de detras de un junction a FUERA de las raices ni se sugiere ni se nombra (medida M1)
    C1 un junction que vuelve a la raiz del recorrido no se recorre: el .dpk sale por su enlace, no por el ciclo
    M2 (guarda) la mudanza, que ESCRIBE, sigue sin cruzar un junction de la jaula: la nota de un move no nombra el
       .dpr de detras que lista la unidad movida, y ese .dpr queda byte a byte
    V  la victima de fuera, intacta

  De tests\python\test_buscador_enlaces_1311.py. }

interface

implementation

uses
  System.SysUtils, Winapi.Windows, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  TBuscadorEnlaces1311 = class(TPrueba)
  strict private
    Enlaces: TArray<string>;
    procedure Guarda(const Ruta: string; const ElTexto: string; Bom: Boolean = False);
    function LeeUno(const Partes: TArray<string>): string;
    function Enlace(const Link: string; const Target: string): Boolean;
    function Crea(const A: array of const): string;
    function CopiaPor(const Enl, Detras: string): Boolean;
  protected
    function Ayudantes: TArray<string>; override;
  public
    procedure Mide; override;
  end;

function TBuscadorEnlaces1311.Ayudantes: TArray<string>;
begin
  Result := RENDERIZADORES;
end;

procedure TBuscadorEnlaces1311.Guarda(const Ruta: string; const ElTexto: string; Bom: Boolean = False);
begin
  CreaCarpeta(ExtractFileDir(Ruta));
  EscribeCrudo(Ruta, IfThen(Bom, #$EF#$BB#$BF, '') + AUtf8(ElTexto.Replace(#10, #13#10)));
end;

function TBuscadorEnlaces1311.LeeUno(const Partes: TArray<string>): string;
begin
  Result := TextoUtf8(string.Join('\', Partes));
end;

function TBuscadorEnlaces1311.Enlace(const Link: string; const Target: string): Boolean;
begin
  var Ok := Junction(Link, Target);
  if Ok then
    Enlaces := Enlaces + [Link];
  Result := Ok;
end;

function TBuscadorEnlaces1311.Crea(const A: array of const): string;
begin
  Result := Llama('delphi_create', A, 120);
end;

{ Windows, sin servidor: un fichero copiado por el junction Enl; Detras, la carpeta a la que lleva (se borra por ella). }
function TBuscadorEnlaces1311.CopiaPor(const Enl, Detras: string): Boolean;
begin
  var A := Enl + '\sonda_a.txt';
  var B := Enl + '\sonda_b.txt';
  try
    try
      EscribeCrudo(A, '');
      Exit(CopyFile(PChar(A), PChar(B), True));
    except
      Exit(False);
    end;
  finally
    for var F in [Detras + '\sonda_a.txt', Detras + '\sonda_b.txt'] do
    begin
      if Existe(F) then
        Borra(F);
    end;
  end;
end;

procedure TBuscadorEnlaces1311.Mide;
begin
  // la raiz donde trabaja el agente
  var Mine := Base + '\mio';
  // otra raiz de la sesion: lo de detras de los junctions de la jaula
  var Otra := Base + '\otra';
  // junto a las raices, NO dentro
  var Victima := Base + '\victima';
  for var D in [Mine, Otra, Victima] do
    CreaCarpeta(D);
  // la victima: un .dpk que contiene UComun
  Guarda(Victima + '\PkgVictima.dpk', '''
    package PkgVictima;
    requires
      rtl;
    contains
      UComun in 'UComun.pas';
    end.

    ''');
  var Antes := DicDe(Nombres(Victima), function(N: string): string
begin
  Result := Crudo(Victima + '\' + N);
end);
  Arranca(['DELPHI_MCP_ROOTS=' + Mine + ';' + Otra], 400);
  Enlaces := nil;
  // E1/E2: el frame que solo conoce el .dpr, desde un form alcanzado por un junction
  var APP := Otra + '\app';
  var R := Crea(['kind', 'project-vcl', 'name', 'App', 'dir', APP]);
  Check('fixture: proyecto VCL en la otra raiz', not Fallo(R), Copy(R, 1, 200));
  var Dproj := APP + '\App.dproj';
  R := Crea(['kind', 'frame-vcl', 'name', 'UFr', 'project', Dproj, 'formname', 'Frame1', 'dir', 'frames']);
  Check('fixture: un frame en su subcarpeta', not Fallo(R), Copy(R, 1, 200));
  R := Crea(['kind', 'form-vcl', 'name', 'UReal', 'project', Dproj, 'formname', 'FormReal']);
  Check('fixture: un form junto al .dpr', not Fallo(R), Copy(R, 1, 200));
  R := Crea(['kind', 'form-vcl', 'name', 'UEnlace', 'project', Dproj, 'formname', 'FormEnlace']);
  Check('fixture: otro form junto al .dpr', not Fallo(R), Copy(R, 1, 200));
  var ENL_2 := Mine + '\enlace';
  Check('fixture: junction de la jaula (mio\enlace) a la carpeta del proyecto', Enlace(ENL_2, APP));
  // el insert necesita la tabla VCL del disenador, y la cache de las baterias empieza vacia (run_all la barre): sin esperarla,
  // E1 caia en DSGN-051 cuando ninguna bateria anterior la habia dejado hecha (medido el 8-dic-2026 con la cache vacia: la
  // tabla acabo a los ~32 s, la espera del servidor es de 30)
  R := EsperaInfo(Srv, ['command', 'info', 'classname', 'TButton'], '');
  Check('fixture: la tabla VCL del disenador, lista', TablaLista(R), Copy(R, 1, 200));
  R := Llama('delphi_designer', ['command', 'insert', 'path', APP + '\UReal.dfm', 'classname', 'TFrame1'], 240);
  Check('E1 (guarda) insert del frame en un form por su ruta real: entra', not Fallo(R) and
    LeeUno([APP, 'UReal.dfm']).Contains('inline Frame11: TFrame1'), Copy(R, 1, 400));
  R := Llama('delphi_designer', ['command', 'insert', 'path', ENL_2 + '\UEnlace.dfm', 'classname', 'TFrame1'], 240);
  // la clase del frame la da el .dpr de al lado (FrameDelProyecto) y no sale DSGN-015; y el form queda ESCRITO por el
  // junction. "Este archivo ya existe" (SYS-006) salia aqui desde la 1.34 y se tomaba por un limite del servidor: es de
  // Windows. A lo que cuelga de la aplicacion de escritorio de Claude (un paquete MSIX), CopyFile por un junction de dentro de
  // AppData le contesta ERROR_FILE_EXISTS de un destino que no existe; el mismo guion, lanzado desde fuera de ella, copia (M06
  // de la auditoria de la 1.37, medido el 23-dic-2026). Donde Windows no copia no se mide, y se dice
  if CopiaPor(ENL_2, APP) then
    Check('E2 insert del frame en un form alcanzado por un junction de la jaula: el .dpr de al lado lo encuentra (sin ' +
        'DSGN-015: ROJO contra 1.31.0) y el form queda escrito', not Fallo(R) and
      LeeUno([APP, 'UEnlace.dfm']).Contains('inline Frame11: TFrame1'), Copy(R, 1, 400))
  else
  begin
    Check('E2 insert del frame en un form alcanzado por un junction de la jaula: el .dpr de al lado lo encuentra, sin ' +
        'DSGN-015 (ROJO contra 1.31.0)', Es(R, SR_SYS_TOOL_FAILED_FMT), Copy(R, 1, 400));
    Writeln('NOTA: E2 no mide que el form se escriba por el junction: aqui Windows no deja ni copiar un fichero por el ' +
        '(TEMP dentro de AppData y un proceso de la aplicacion de escritorio)');
  end;
  // E3/M1/C1: la sugerencia de paquetes de un build (WorkspacePackagesWithUnit)
  var PKA := Mine + '\pkgA';
  R := Crea(['kind', 'project-package', 'dir', PKA, 'name', 'PkgA']);
  Check('fixture: paquete A creado', Abre(R, SK_CREATE_CREADO_PROYECTO_FMT), Copy(R, 1, 200));
  var Comun := Mine + '\comun';
  Guarda(Comun + '\UComun.pas', '''
    unit UComun;
    interface
    function Comun: Integer;
    implementation
    function Comun: Integer;
    begin
      Result := 1;
    end;
    end.

    ''');
  R := Crea(['kind', 'unit', 'name', 'UA', 'project', PKA + '\PkgA.dpk', 'content',
    'unit UA;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  UComun;'#13#10#13#10'function A: ' +
        'Integer;'#13#10#13#10'implementation'#13#10#13#10'function A: Integer;'#13#10'begin'#13#10'  Result := ' +
        'Comun;'#13#10'end;'#13#10#13#10'end.'#13#10]);
  Check('fixture: la unit A usa UComun', Abre(R, SK_CREATE_CREADA_UNIT_LINEAS_FMT), Copy(R, 1, 200));
  R := Llama('delphi_config', ['project', PKA + '\PkgA.dproj', 'command', 'add-searchpath', 'path', Comun]);
  Check('fixture: search path a comun', Abre(R, SN_CONFIG_PATH_ADDED_FMT), Copy(R, 1, 200));
  // el .dpk que contiene UComun, en la OTRA raiz: solo se llega a el desde mio por un junction
  Guarda(Otra + '\pkgs\PkgB.dpk', '''
    package PkgB;
    requires
      rtl;
    contains
      UComun in 'UComun.pas';
    end.

    ''', True);
  Check('fixture: junction de la jaula (mio\enlaceB) a la carpeta del .dpk de la otra raiz',
    Enlace(Mine + '\enlaceB', Otra + '\pkgs'));
  Check('fixture: junction (mio\enlaceV) a la victima de fuera', Enlace(Mine + '\enlaceV', Victima));
  Check('fixture: junction (mio\ciclo) a la propia raiz', Enlace(Mine + '\ciclo', Mine));
  R := Llama('delphi_build', ['project', PKA + '\PkgA.dproj', 'config', 'Debug', 'target', 'Build'], 600);
  var J := TJson.De(R);
  var Sug := J['requiresSuggested'];
  var Nota := IfThen(J['requiresWorkspaceNote'].Algo, J['requiresWorkspaceNote'].Txt, '');
  Check('fixture: UComun entra implicita (W1033)', J['implicitImports'].Trae('UComun'), Copy(R, 1, 400));
  Check('E3 el .dpk detras de un junction de la jaula se sugiere (ROJO contra 1.31.0)', Sug.Trae('PkgB'),
    Dice([Sug.Txt, Nota]));
  Check('M1 (control) el de detras de un junction a fuera ni se sugiere ni se nombra', not R.Contains('PkgVictima'),
    Copy(R, 1, 500));
  Check('C1 el junction que vuelve a la raiz no se recorre: PkgB sale una vez, por su enlace y no por el ciclo',
    (Veces('PkgB.dpk', Nota) = 1) and Nota.Contains('enlaceB') and not Nota.Contains('ciclo'), Nota);
  // M2: la mudanza (FicherosBajo con ceNoCruza) no cruza el junction aunque lo de detras se lea
  Guarda(Mine + '\mov\UMov.pas', '''
    unit UMov;
    interface
    implementation
    end.

    ''');
  var Lado := Otra + '\lado\Lado.dpr';
  Guarda(Lado, '''
    program Lado;
    uses
      UMov in '..\..\mio\mov\UMov.pas';
    begin
    end.

    ''');
  var LadoAntes := Crudo(Lado);
  Check('fixture: junction de la jaula (mio\enlaceL) a la carpeta de un .dpr que lista mio\mov\UMov.pas',
    Enlace(Mine + '\enlaceL', Otra + '\lado'));
  R := Llama('delphi_move', ['path', Mine + '\mov\UMov.pas', 'dest', Mine + '\mov\UMov2.pas'], 120);
  Check('M2 (guarda) la mudanza sigue sin cruzar un junction: movida, la nota no nombra Lado.dpr y el .dpr igual',
    Abre(R, SK_MOVE_MOVIDO_FMT) and not R.Contains('Lado.dpr') and (Crudo(Lado) = LadoAntes), Copy(R, 1, 500));
  Check('V la victima de fuera, intacta: sus ficheros y sus bytes', Iguales(Nombres(Victima), Ordena(Antes.Textos)) and
    Todos(Antes.Textos, function(const N: string): Boolean
begin
  Result := (Crudo(Victima + '\' + N) = Antes.Debe(N).Txt);
end), Junta(Nombres(Victima)));
  // los enlaces primero: el borrado de la carpeta no debe entrar por ellos
  for var L in Enlaces do
  begin
    if EsEnlace(L) then
      QuitaCarpeta(L);
  end;
end;

initialization
  Apunta('buscador_enlaces_1311', 'K5: quien busca los proyectos de una unidad cruza los enlaces que se leen',
    TBuscadorEnlaces1311);

end.
