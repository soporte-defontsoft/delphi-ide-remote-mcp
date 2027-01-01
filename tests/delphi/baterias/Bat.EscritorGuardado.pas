unit Bat.EscritorGuardado;

{ E2E battery for the guarded writer (2026-09-25, audit of every write).

  The audit found writes that passed a gate on the ARGUMENT and then wrote
  something ELSE. Each check here plants that "something else" outside what the
  session may write and asserts it comes out untouched:

    H1  renaming a unit rewrote every file its .dpr lists - including one
        OUTSIDE the roots (measured live against 1.3.1: rewritten, plus a
        __delphi-patch folder created next to it). Since V19 (1.23) a move
        rewrites nothing at all: the outside file and the reference stay, and
        the note names only what this session can see.
    B   a junction inside a root pointing to a reference declared INSIDE the
        root, or to a ReadOnlyPaths folder, made it writable (the gate compared
        the text path).
    C   fetching a capture-shaped .png deleted it, with only the READ gate
        (a reference that holds one lost it on reading).
    S   the "sdk" argument of delphi_build reached the cmd.exe line unquoted.
    D   delphi_designer to-text/to-binary was in no read-only list.
    O   a build left its output wherever the .dproj said: a DCC_ExeOutput
        outside the roots got App.exe and App.rsm written there (measured
        live 2026-09-25). A folder the project does NOT declare for the
        platform/config being built (the global or its own) is where the IDE
        puts it - next to every source, or its global Bpl/Dcp - and is
        refused too.
    T   delphi_test lowered the integrity label of everything under its
        working folder, across junctions: a file OUTSIDE the roots came out
        labelled Low (measured live 2026-09-25).

  De tests\python\test_escritor_guardado.py. }

interface

implementation

uses
  Bat.Ide, Bat.Maquina, System.RegularExpressions, System.SysUtils, Lsp.Papelera, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

{$TEXTBLOCK LF}

type
  { Lo que se le hace al .dproj X, que vive en D. }
  TCambia = reference to function(X, D: string): string;
  TEscritorGuardado = class(TPrueba)
  strict private
    Mine: string;
    SAL: string;
    Bs: TCliente;
    Nombre: string;
    function Server(const Env: array of const): TCliente;
    function IdChangeset(const Sale: string): string;
    function ProyectoCon(const Nombre: string; const Cambia: TCambia): string;
    function Salida(const Valor: string; const Tag: string = 'DCC_ExeOutput'; const Etiqueta_: string = ''): TCambia;
    function Build(const Dp: string): string;
    function Rechazado_(const Sale: string): Boolean;
    function Compila(const Sale: string): Boolean;
    function Suplidas(const Sale: string): TArray<string>;
    function ConOptset: TCambia;
    function PorJunction: TCambia;
    function Grupo(const X, Cond, Cuerpo: string): string;
    function SoloPara(const Cond: string): TCambia;
    function ConPropiedad(const Nombre: string; const Valor: string = 'algo'): TCambia;
    function EtiquetaBaja(const P: string): Boolean;
  public
    procedure Mide; override;
  end;

function TEscritorGuardado.Server(const Env: array of const): TCliente;
begin
  // sin NINGUNA DELPHI_MCP_* del entorno de quien lanza: solo las de la prueba
  Result := Arranca(['DELPHI_MCP_ROOTS='] + EntornoDe(Env), 180);
end;

function TEscritorGuardado.IdChangeset(const Sale: string): string;
begin
  // el id que abre 'begin', por SU formato (hhnnss-secuencia-8 hex de Lsp.Changeset.ChangesetBegin), no por la palabra que
  // ocupe en la frase
  if Abre(Sale, SN_CHANGESET_BEGUN_FMT) then
    Result := IdDeChangeset(Sale)
  else
    Result := '';
end;

function TEscritorGuardado.ProyectoCon(const Nombre: string; const Cambia: TCambia): string;
begin
  var D := Mine + '\build\' + Nombre;
  Bs.Call('delphi_create', ['kind', 'project-console', 'dir', D, 'name', 'App']);
  var Dp := D + '\App.dproj';
  var X := TextoUtf8(Dp);
  EscribeDos(Dp, Cambia(X, D));
  Result := Dp;
end;

function TEscritorGuardado.Salida(const Valor: string; const Tag: string = 'DCC_ExeOutput'; const Etiqueta_: string = ''): TCambia;
begin
  // TODAS las entradas del tag: el grupo de la config pisa al Base
  Result := function(X, D: string): string
    begin
      var E := UnoUOtro(Etiqueta_, Tag);
      Result := TRegEx.Replace(X, '<' + Tag + '>[^<]*</' + Tag + '>', ('<' + E + '>' + Valor + '</' + E + '>').Replace('$', '$$'));
    end;
end;

function TEscritorGuardado.Build(const Dp: string): string;
begin
  Result := Bs.Call('delphi_build', ['project', Dp, 'platform', 'Win64', 'config', 'Debug'], 600);
end;

function TEscritorGuardado.Rechazado_(const Sale: string): Boolean;
begin
  Result := Rechazado(Sale) and Alguno([SR_BUILD_OUTPUT_DENIED_FMT, SR_BUILD_OUTPUT_UNDECLARED_FMT,
    SR_BUILD_OUTPUT_UNRESOLVED_FMT], function(const C: string): Boolean
begin
  Result := Es(Sale, C);
end);
end;

function TEscritorGuardado.Compila(const Sale: string): Boolean;
begin
  try
    Exit(TJson.Cargado(Sale)['success'].Si);
  except
    Exit(False);
  end;
end;

function TEscritorGuardado.Suplidas(const Sale: string): TArray<string>;
begin
  // las salidas que el proyecto no declara y el build SUPLE (1.21.3, outputSupplied)
  try
    Exit(TJson.Cargado(Sale).TextosDe(['outputSupplied', 'property']));
  except
    Exit(nil);
  end;
end;

function TEscritorGuardado.ConOptset: TCambia;
begin
  Result := function(X, D: string): string
    begin
      EscribeDos(D + '\opciones.optset', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10'  <PropertyGroup>'#10 +
        '    <DCC_DcuOutput>' + SAL + '</DCC_DcuOutput>'#10'  </PropertyGroup>'#10'</Project>'#10);
      Result := X.Replace('</Project>', '    <Import Project="opciones.optset"/>'#10'</Project>');
    end;
end;

function TEscritorGuardado.PorJunction: TCambia;
begin
  Result := function(X, D: string): string
    begin
      Ejecuta(['cmd', '/c', 'mklink', '/J', D + '\aFuera', SAL]);
      Result := Salida('.\aFuera')(X, D);
    end;
end;

function TEscritorGuardado.Grupo(const X, Cond, Cuerpo: string): string;
begin
  // un PropertyGroup con la condicion que escribe el IDE, antes del ItemGroup
  Result := StringReplace(X, '    <ItemGroup>', '    <PropertyGroup Condition="''$(' + Cond + ')''!=''''">'#10'        ' + Cuerpo +
    #10'    </PropertyGroup>'#10'    <ItemGroup>', []);
end;

function TEscritorGuardado.SoloPara(const Cond: string): TCambia;
begin
  // la carpeta de .dcu fuera de la global, solo en el grupo de COND
  Result := function(X, D: string): string
    begin
      Result := Grupo(TRegEx.Replace(X, '\s*<DCC_DcuOutput>[^<]*</DCC_DcuOutput>', ''), Cond,
        '<DCC_DcuOutput>.\$(Platform)\$(Config)\dcu</DCC_DcuOutput>');
    end;
end;

function TEscritorGuardado.ConPropiedad(const Nombre, Valor: string): TCambia;
begin
  Result := function(X, D: string): string
    begin
      Result := X.Replace('</Project>', '  <PropertyGroup>'#10'    <' + Nombre + '>' + Valor + '</' + Nombre +
        '>'#10'  </PropertyGroup>'#10'</Project>');
    end;
end;

function TEscritorGuardado.EtiquetaBaja(const P: string): Boolean;
begin
  // por EL lector de la casa: el SID que da Windows, no el texto de icacls
  Result := EtiquetaDeIntegridad(P) = 'S-1-16-4096';
end;

procedure TEscritorGuardado.Mide;
var
  Intacto: Boolean;
  Ok: Boolean;
begin
  // Su propia copia del servidor, FUERA de toda raiz de la prueba: el modo solo-lectura de D (stdio sin raices) depende de que
  // junto al exe no haya un settings.ini que le de raices, y en su carpeta no lo hay.
  // Roots
  Mine := Base + '\mio';
  // outside everything
  var OUT_ := Base + '\fuera';
  // ReadOnlyRoots, outside
  var REF := Base + '\referencia';
  // ReadOnlyRoots, INSIDE the root
  var Nest := Mine + '\refdentro';
  // ReadOnlyPaths, inside the root
  var ROP := Mine + '\vendor';
  for var D in [Mine, OUT_, REF, Nest, ROP] do
    CreaCarpeta(D);
  EscribeDos(Nest + '\n.txt', 'referencia de dentro');
  EscribeDos(ROP + '\v.txt', 'vendor');
  var Srv_: TCliente := Server(['DELPHI_MCP_ROOTS', Mine, 'DELPHI_MCP_READONLY_ROOTS', REF + ';' + Nest,
    'DELPHI_MCP_READONLY_PATHS', ROP]);
  // H1: renaming a unit does not rewrite a listed file it may not write
  var APP := Mine + '\App';
  var Sale := Llama('delphi_create', ['kind', 'project-console', 'dir', APP, 'name', 'App']);
  Check('fixture: proyecto', Abre(Sale, SK_CREATE_CREADO_PROYECTO_FMT), Copy(Sale, 1, 200));
  Sale := Llama('delphi_create', ['kind', 'unit', 'name', 'UOld', 'project', APP + '\App.dpr']);
  Check('fixture: unit UOld', Abre(Sale, SK_CREATE_CREADA_UNIT_LINEAS_FMT), Copy(Sale, 1, 200));
  var Shared := OUT_ + '\Shared.pas';
  EscribeDos(Shared, '''
    unit Shared;

    interface

    // usa UOld para algo

    implementation

    end.

    ''');
  var Refsh := REF + '\RefShared.pas';
  EscribeDos(Refsh, '''
    unit RefShared;

    interface

    // tambien nombra UOld

    implementation

    end.

    ''');
  var AntesOut := Crudo(Shared);
  var AntesRef := Crudo(Refsh);
  var Dpr := TextoUtf8(APP + '\App.dpr');
  var Linea := (LosQue(Dpr.Split([#10]), function(const L: string): Boolean
begin
  Result := L.Contains('UOld in');
end)[0]).TrimRight([#13]);
  var Nueva := Linea.Substring(0, Length(Linea) - 1) +
    ','#10'  Shared in ''..\..\fuera\Shared.pas'','#10'  RefShared in ''..\..\referencia\RefShared.pas''' +
    Copy(Linea, -1 + 1, 1);
  Sale := Llama('delphi_edit', ['path', APP + '\App.dpr', 'old', Linea, 'new', Nueva]);
  Check('fixture: el .dpr lista un fichero de FUERA y uno de la REFERENCIA', Abre(Sale, SK_EDIT_ESCRITO_EN_FMT),
    Copy(Sale, 1, 200));
  Sale := Llama('delphi_move', ['path', APP + '\UOld.pas', 'dest', APP + '\UNew.pas']);
  Check('H1 rename: MOVIDO', Abre(Sale, SK_MOVE_MOVIDO_FMT), Copy(Sale, 1, 300));
  Check('H1 el fichero de FUERA sigue byte a byte', Crudo(Shared) = AntesOut, Copy(Texto(Shared), 1, 120));
  Check('H1 ...y sin __delphi-patch creado fuera', Iguales(Nombres(OUT_), ['Shared.pas']), Junta(Nombres(OUT_)));
  Check('H1 el fichero de la REFERENCIA sigue byte a byte', Crudo(Refsh) = AntesRef, Copy(Texto(Refsh), 1, 120));
  // desde V19 (1.23) nada se reescribe: la nota nombra el .dpr que la lista y nada de fuera ni de la referencia ('Shared.pas'
  // cubre tambien RefShared.pas)
  Check('H1 la nota nombra el .dpr que la lista (MOVE-023) y nada de fuera ni de la referencia',
    Es(Sale, SN_REFERENCIAS_CRUZAN_FMT) and Sale.Contains('App.dpr') and not Sale.Contains('Shared.pas'), Cola(Sale, 600));
  Check('H1 ...y lo propio tampoco se reescribe: el .dpr sigue nombrando UOld (V19)',
    TextoUtf8(APP + '\App.dpr').Contains('UOld in'), '');
  // B: a junction inside the root does not make a read-only place writable
  Ejecuta(['cmd', '/c', 'mklink', '/J', Mine + '\aNest', Nest]);
  Ejecuta(['cmd', '/c', 'mklink', '/J', Mine + '\aVendor', ROP]);
  Check('fixture: junctions a la referencia de dentro y al vendor', EsEnlace(Mine + '\aNest') and EsEnlace(Mine + '\aVendor'),
    '');
  Sale := Llama('delphi_textedit', ['path', Mine + '\aNest\nuevo.txt', 'create', True, 'content', 'x']);
  Check('B escribir por el junction a la REFERENCIA de dentro: RECHAZADO', Rechazado(Sale) and
    Es(Sale, SR_REFERENCE_ROOT_FMT) and not Existe(Nest + '\nuevo.txt'), Copy(Sale, 1, 200));
  Sale := Llama('delphi_textedit', ['path', Mine + '\aVendor\nuevo.txt', 'create', True, 'content', 'x']);
  Check('B escribir por el junction al VENDOR (ReadOnlyPaths): RECHAZADO', Rechazado(Sale) and
    Es(Sale, SR_READONLY_PATH_FMT) and not Existe(ROP + '\nuevo.txt'), Copy(Sale, 1, 200));
  Sale := Llama('delphi_read', ['path', Mine + '\aNest\n.txt']);
  Check('B leer por el junction a la referencia sigue OK', Sale.Contains('referencia de dentro'), Copy(Sale, 1, 200));
  // C: consuming a capture = deleting: never with only the read gate
  var Capd := REF + '\x\' + TEMPORALES + '\desktop';
  CreaCarpeta(Capd);
  var CAP := Capd + '\captura.png';
  EscribeCrudo(CAP, #$0089'PNG'#13#10#26#10 + StringOfChar('0', 64));
  Sale := Llama('delphi_fetch', ['path', CAP, 'offset', 0]);
  Check('C fetch de una captura en la REFERENCIA: se sirve', Sale.Contains('"chunkBase64"') or Sale.Contains('"download"'),
    Copy(Sale, 1, 200));
  // (desde la 1.18.2 delphi_fetch no consume nada: esto es una guarda de esa regla, no de la puerta de leer que nombraba)
  Check('C ...y NO se borra (delphi_fetch no consume)', Existe(CAP), Copy(Sale, 1, 300));
  // ...y la respuesta no habla de consumo: hasta la 1.7.3 anunciaba consumedOnServer:true de una captura que seguia en disco
  // (duodecima revision), y desde la 1.18.2 (2af) delphi_fetch no consume nada - es para los ficheros del agente; las capturas
  // nuestras se entregan por su enlace
  Check('C ...y la respuesta no habla de consumo', not TJson.De(Sale).Trae('consumedOnServer'), Copy(Sale, 1, 300));
  // S: sdk is a file NAME, never a path or a metacharacter
  Sale := Llama('delphi_build', ['project', APP + '\App.dproj', 'platform', 'Linux64', 'sdk', 'x&y.sdk']);
  Check('S sdk con metacaracter: RECHAZADO por la puerta', Rechazado(Sale) and Es(Sale, SR_BUILD_SDK_NAME_FMT),
    Copy(Sale, 1, 200));
  Sale := Llama('delphi_build', ['project', APP + '\App.dproj', 'platform', 'Linux64', 'sdk', Mine + '\a.sdk']);
  Check('S sdk con carpeta: RECHAZADO', Rechazado(Sale) and Es(Sale, SR_BUILD_SDK_NAME_FMT), Copy(Sale, 1, 200));
  // X: a folder is never copied or moved into itself (it used to recurse)
  var Casa := Mine + '\casa';
  CreaCarpeta(Casa + '\sub');
  EscribeDos(Casa + '\c.txt', 'c');
  Sale := Llama('delphi_move', ['path', Casa, 'dest', Casa + '\sub\copia', 'copy', True]);
  Check('X copy dentro de si misma: RECHAZADO', Rechazado(Sale) and Es(Sale, SR_COPIA_DENTRO_DE_SI_FMT), Copy(Sale, 1, 200));
  Check('X ...y no ha creado nada', not Existe(Casa + '\sub\copia'), Junta(Nombres(Casa + '\sub')));
  Sale := Llama('delphi_move', ['path', Casa, 'dest', Casa + '\sub\movida']);
  Check('X move dentro de si misma: RECHAZADO con el motivo', Rechazado(Sale) and Es(Sale, SR_COPIA_DENTRO_DE_SI_FMT),
    Copy(Sale, 1, 200));
  // P: un proyecto se copia como cualquier fichero o carpeta (V19 de la 1.23: era MOVE-004, "un proyecto nunca vive en dos
  // sitios", una regla de nuestro flujo de promocion)
  Sale := Llama('delphi_move', ['path', APP + '\App.dproj', 'dest', Mine + '\Otra.dproj', 'copy', True]);
  Check('P copy de un .dproj SUELTO: COPIADO (V19)', Abre(Sale, SK_MOVE_COPIADO_FMT) and Existe(Mine + '\Otra.dproj'),
    Copy(Sale, 1, 200));
  if Existe(Mine + '\Otra.dproj') then
    Borra(Mine + '\Otra.dproj');
  var Solodpr := Mine + '\solodpr';
  CreaCarpeta(Solodpr);
  EscribeDos(Solodpr + '\P.dpr', '''
    program P;
    begin
    end.

    ''');
  Sale := Llama('delphi_move', ['path', Solodpr, 'dest', Mine + '\solodpr2', 'copy', True]);
  Check('P copy de una carpeta con solo un .dpr: COPIADA (V19)', Abre(Sale, SK_MOVE_COPIADO_FMT) and
    Existe(Mine + '\solodpr2\P.dpr'), Copy(Sale, 1, 200));
  if TDirectory.Exists(Mine + '\solodpr2') then
    Borra(Mine + '\solodpr2');
  Sale := Llama('delphi_move', ['path', APP + '\UNew.pas', 'dest', Mine + '\UCopia.pas', 'copy', True]);
  Check('P una unit suelta SI se copia', Abre(Sale, SK_MOVE_COPIADO_FMT), Copy(Sale, 1, 200));
  // CS: a changeset asks the gate again when it applies (up to 30 min later)
  var CS := Mine + '\cs';
  CreaCarpeta(CS);
  EscribeDos(CS + '\f.txt', 'igual');
  CreaCarpeta(OUT_ + '\cs');
  EscribeDos(OUT_ + '\cs\f.txt', 'igual');
  Sale := Llama('delphi_changeset', ['command', 'begin']);
  var Cid := IdChangeset(Sale);
  Check('CS begin', Cid <> '', Copy(Sale, 1, 200));
  Sale := Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'delete', 'path', CS + '\f.txt']);
  Check('CS stage', Abre(Sale, SN_CHANGESET_STAGED_FMT), Copy(Sale, 1, 200));
  Sale := Llama('delphi_changeset', ['command', 'preview', 'id', Cid]);
  Check('CS preview', not Fallo(Sale), Copy(Sale, 1, 200));
  // between preview and commit the folder becomes a junction to OUTSIDE (same bytes behind it)
  Renombra(CS, CS + '-aparte');
  var J := Ejecuta(['cmd', '/c', 'mklink', '/J', CS, OUT_ + '\cs']);
  Check('CS el junction existe (si no, lo de abajo no mide nada)', (J.Codigo = 0) and TDirectory.Exists(CS),
    Cola(J.Texto, 200));
  Sale := Llama('delphi_changeset', ['command', 'commit', 'id', Cid]);
  Check('CS commit a traves de un camino que dejo de ser escribible: no borra', Existe(OUT_ + '\cs\f.txt'), Copy(Sale, 1, 300));
  Check('CS ...y lo dice (deshecho)', Abre(Sale, SR_CHANGESET_ROLLED_BACK_FMT), Copy(Sale, 1, 300));
  QuitaCarpeta(CS);
  Renombra(CS + '-aparte', CS);
  // W: the file walker (search, list, projects, the package zip) follows a link only when what is behind it can be READ, and a
  // cycle of links ends
  CreaCarpeta(OUT_ + '\secretos');
  EscribeDos(OUT_ + '\secretos\Secreto.pas', '''
    unit Secreto;
    // MARCA_FUERA_DE_TODO
    end.

    ''');
  CreaCarpeta(REF + '\libro');
  EscribeDos(REF + '\libro\Libro.pas', '''
    unit Libro;
    // MARCA_DE_LA_REFERENCIA
    end.

    ''');
  var BUS := Mine + '\busca';
  CreaCarpeta(BUS + '\bucle');
  EscribeDos(BUS + '\Propio.pas', '''
    unit Propio;
    // MARCA_PROPIA
    end.

    ''');
  Ejecuta(['cmd', '/c', 'mklink', '/J', BUS + '\aFuera', OUT_ + '\secretos']);
  Ejecuta(['cmd', '/c', 'mklink', '/J', BUS + '\aRef', REF + '\libro']);
  Ejecuta(['cmd', '/c', 'mklink', '/J', BUS + '\bucle\aPadre', BUS]);
  Check('fixture: tres junctions (fuera, referencia, ciclo)',
    Todos([BUS + '\aFuera', BUS + '\aRef', BUS + '\bucle\aPadre'], function(const P: string): Boolean
begin
  Result := EsEnlace(P);
end), '');
  var T0 := Segundos;
  Sale := Llama('delphi_search', ['root', BUS, 'query', 'MARCA_']);
  Check('W search termina pese al ciclo', (Segundos - T0 < 60) and not SinRespuesta(Sale), Copy(Sale, 1, 200));
  Check('W search encuentra lo propio', Sale.Contains('MARCA_PROPIA'), Copy(Sale, 1, 300));
  Check('W search encuentra lo de la referencia (se puede leer)', Sale.Contains('MARCA_DE_LA_REFERENCIA'), Copy(Sale, 1, 300));
  Check('W search NO ve lo de fuera por el junction', not Sale.Contains('MARCA_FUERA_DE_TODO'), Copy(Sale, 1, 300));
  Sale := Llama('delphi_package', ['dir', BUS, 'outfile', Mine + '\paquete.zip']);
  var LosNombres: TArray<string>;
  if Existe(Mine + '\paquete.zip') then
    LosNombres := NombresDelZip(Mine + '\paquete.zip')
  else
    LosNombres := nil;
  Check('W package: el zip existe', LosNombres <> nil, Copy(Sale, 1, 200));
  Check('W package: NO empaqueta lo de fuera', not Alguno(LosNombres, function(const N: string): Boolean
begin
  Result := N.Contains('Secreto');
end), Junta(LosNombres));
  // P4 de la segunda revision de la 1.17.0: el zip lo coloca EL escritor de un producto (ColocaProducto). Un destino con el
  // atributo de solo lectura: la causa (SYS-029), el fichero intacto, ninguna copia sellada de lo que no se sustituye y ningun
  // zip en proceso olvidado. Es una GUARDA, no una medida: la 1.17.0 pasaba igual (medido el 9-oct) porque lo negaba al
  // COLOCAR (GuardaContenidoActual mira el atributo), despues de empaquetar entero; ahora package lo dice a la entrada
  // (SoloLecturaDenegado), antes de empaquetar (revisor de P4). Vigila que colocar no lo rompa
  var ZRO := Mine + '\solo.zip';
  EscribeCrudo(ZRO, 'PK-viejo');
  SoloLectura(ZRO, True);
  try
    Sale := Llama('delphi_package', ['dir', BUS, 'outfile', ZRO]);
    Intacto := (Crudo(ZRO) = 'PK-viejo');
  finally
    SoloLectura(ZRO, False);
  end;
  var Sellada := LosQue(Debajo(Mine + '\' + PAPELERA), function(const Ruta: string): Boolean
begin
  Result := ExtractFileName(Ruta).StartsWith('solo');
end);
  var Restos := LosQue(Nombres(Mine), function(const F: string): Boolean
begin
  Result := F.StartsWith('solo.zip.') or F.StartsWith('.solo.zip.');
end);
  Check('P4 package sobre un zip de solo lectura: SYS-029, intacto, sin copia ni restos', Rechazado(Sale) and
    Es(Sale, SR_SOLO_LECTURA_ATRIBUTO_FMT) and Intacto and (Sellada = nil) and (Restos = nil),
    Dice([Copy(Sale, 1, 200), Junta(Sellada), Junta(Restos)]));
  // M: writers ask the DESTINATION gate (jail + dead folders)
  Sale := Llama('delphi_package', ['dir', BUS, 'outfile', Mine + '\' + TEMPORALES + '\p.zip']);
  Check('M package con outfile en una carpeta muerta: RECHAZADO', Rechazado(Sale) and Es(Sale, SR_GUARD_DEAD_TEMP) and
    not Existe(Mine + '\' + TEMPORALES + '\p.zip'), Copy(Sale, 1, 200));
  var Hist := Mine + '\__history';
  CreaCarpeta(Hist);
  EscribeDos(Hist + '\UVieja.pas', '''
    unit UVieja;

    interface

    implementation

    end.

    ''');
  var AntesH := Crudo(Hist + '\UVieja.pas');
  Sale := Llama('delphi_edit', ['path', Hist + '\UVieja.pas', 'adduses', 'SysUtils']);
  Check('M adduses en __history: RECHAZADO', Rechazado(Sale) and Es(Sale, SR_GUARD_DEAD_IDE) and
    (Crudo(Hist + '\UVieja.pas') = AntesH), Copy(Sale, 1, 200));
  Sale := Llama('delphi_changeset', ['command', 'begin']);
  Cid := IdChangeset(Sale);
  Sale := Llama('delphi_changeset', ['command', 'stage', 'id', Cid, 'kind', 'create', 'path', Mine + '\' + PAPELERA +
    '\colado.txt', 'content', 'x']);
  Check('M changeset create dentro de la papelera: RECHAZADO al preparar', Rechazado(Sale) and Es(Sale, SR_GUARD_DEAD_TRASH),
    Copy(Sale, 1, 200));
  Llama('delphi_changeset', ['command', 'rollback', 'id', Cid]);
  // R8 (tercera revision): restore confirm lee la copia y escribe la de antes de restaurar por las puertas; un __delphi-patch
  // que es un enlace hacia fuera no lleva ni la lectura ni la escritura fuera (era seguro solo por casualidad)
  var RS := Mine + '\rest';
  CreaCarpeta(RS);
  var RSV := OUT_ + '\rest-victima';
  // (un dia ya caducado a proposito, el de la casa de test_paisaje: B7 del revisor de baterias de la 1.34)
  CreaCarpeta(RSV + '\20200101');
  EscribeDos(RSV + '\20200101\R.pas', '''
    unit R;
    interface
    implementation
    end.

    ''');
  EscribeDos(RS + '\R.pas', '''
    unit R;
    interface
    // hoy
    implementation
    end.

    ''');
  Ejecuta(['cmd', '/c', 'mklink', '/J', RS + '\' + PAPELERA, RSV]);
  var Victima := Ordena(Cada(Debajo(RSV), function(Ruta2: string): string
begin
  Result := Ruta2;
end));
  var Rpas := Crudo(RS + '\R.pas');
  // (revisor de baterias, 18-oct-2026) la negativa del ENLACE (la puerta de leer sobre la ruta real), no una cualquiera: las
  // dos puertas se tapaban entre si y un NOT_FOUND de la copia tambien valia. Y sin confirm, donde la de leer es la unica
  // barrera: devolvia las perdidas y la hora de la copia de fuera
  var Previa := Llama('delphi_edit', ['path', RS + '\R.pas', 'restore', True]);
  Check('R8 restore SIN confirm con __delphi-patch enlazado fuera: negado por el enlace, nada de la copia de fuera',
    Es(Previa, SR_JAIL_LINK_FMT) and not Previa.Contains('implementation'), Copy(Previa, 1, 200));
  Sale := Llama('delphi_edit', ['path', RS + '\R.pas', 'restore', True, 'confirm', True]);
  Check('R8 restore con __delphi-patch enlazado fuera: RECHAZADO por el enlace, la victima y la unit intactas',
    EsEnlace(RS + '\' + PAPELERA) and Es(Sale, SR_JAIL_LINK_FMT) and
    Iguales(Ordena(Cada(Debajo(RSV), function(Ruta3: string): string
begin
  Result := Ruta3;
end)), Victima) and (Crudo(RS + '\R.pas') = Rpas), Copy(Sale, 1, 200));
  // el ENLACE, nunca su destino
  QuitaCarpeta(RS + '\' + PAPELERA);
  Cierra(Srv_);
  // D: read-only mode (local stdio with no roots) never rewrites a form
  var DFM := Mine + '\Form1.dfm';
  EscribeDos(DFM, '''
    object Form1: TForm1
      Caption = 'x'
    end

    ''');
  var AntesDfm := Crudo(DFM);
  var Ro: TCliente := Server([]);
  Sale := Ro.Call('delphi_designer', ['command', 'to-binary', 'path', DFM]);
  Check('D solo lectura: to-binary RECHAZADO', Rechazado(Sale) and Es(Sale, SR_READ_ONLY_FMT), Copy(Sale, 1, 200));
  Sale := Ro.Call('delphi_designer', ['command', 'tobinary', 'path', DFM]);
  Check('D solo lectura: el alias tobinary tambien', Rechazado(Sale) and Es(Sale, SR_READ_ONLY_FMT), Copy(Sale, 1, 200));
  Check('D el .dfm sigue byte a byte', Crudo(DFM) = AntesDfm, '');
  Sale := Ro.Call('delphi_designer', ['command', 'tree', 'path', DFM]);
  Check('D solo lectura: tree (lee) sigue OK', not Fallo(Sale) and Sale.Contains('Form1'), Copy(Sale, 1, 200));
  Cierra(Ro);
  // V: a link inside the vault does not take a note outside it
  var Vault := Base + '\vault';
  CreaCarpeta(Vault);
  EscribeDos(Vault + '\MEMORY.md', '# MEMORY'#10);
  CreaCarpeta(OUT_ + '\vfuera');
  Ejecuta(['cmd', '/c', 'mklink', '/J', Vault + '\aFuera', OUT_ + '\vfuera']);
  var Vs: TCliente := Server(['DELPHI_MCP_ROOTS', Mine, 'DELPHI_MCP_VAULT_PATH', Vault, 'DELPHI_MCP_VAULT_READONLY', '0']);
  Sale := Vs.Call('vault_create', ['path', 'aFuera/colada.md', 'content', '# x'#10]);
  Check('V vault_create por un junction a fuera: RECHAZADO', Rechazado(Sale) and Es(Sale, SR_VAULT_JAIL) and
    not Existe(OUT_ + '\vfuera\colada.md'), Copy(Sale, 1, 200));
  Sale := Vs.Call('vault_create', ['path', 'propia.md', 'content', '# propia'#10]);
  Check('V una nota normal SI se crea', Existe(Vault + '\propia.md'), Copy(Sale, 1, 200));
  Cierra(Vs);
  // O: a build leaves its output only where the session may write
  Bs := Server(['DELPHI_MCP_ROOTS', Mine, 'DELPHI_MCP_READONLY_ROOTS', REF]);
  SAL := OUT_ + '\salida';
  CreaCarpeta(SAL);
  var LoDeRef := Nombres(REF);
  Sale := Build(ProyectoCon('fuera', Salida(SAL)));
  Check('O DCC_ExeOutput absoluto fuera de las raices: RECHAZADO', Rechazado_(Sale) and Sale.Contains('DCC_ExeOutput'),
    Copy(Sale, 1, 300));
  Sale := Build(ProyectoCon('mayus', Salida(SAL, 'DCC_ExeOutput', 'DCC_EXEOUTPUT')));
  Check('O la misma etiqueta en MAYUSCULAS: RECHAZADO', Rechazado_(Sale), Copy(Sale, 1, 300));
  Sale := Build(ProyectoCon('optset', ConOptset()));
  Check('O la salida declarada en un .optset importado: RECHAZADO', Rechazado_(Sale) and Sale.Contains('DCC_DcuOutput'),
    Copy(Sale, 1, 300));
  Sale := Build(ProyectoCon('macro', Salida('$(NoExiste)\dcu', 'DCC_DcuOutput')));
  Check('O una salida con una macro que no se resuelve: RECHAZADO', Rechazado_(Sale) and Sale.Contains('NoExiste'),
    Copy(Sale, 1, 300));
  var Dpj := ProyectoCon('junction', PorJunction());
  Check('O fixture: junction del proyecto a fuera', EsEnlace(ExtractFileDir(Dpj) + '\aFuera'), '');
  Sale := Build(Dpj);
  Check('O una salida relativa que es un junction a fuera: RECHAZADO (ruta real)', Rechazado_(Sale), Copy(Sale, 1, 300));
  Sale := Build(ProyectoCon('referencia', Salida(REF)));
  Check('O la salida dentro de una referencia de solo lectura: RECHAZADO', Rechazado_(Sale), Copy(Sale, 1, 300));
  // Hasta la 1.21.2 estas dos se rechazaban (BUILD-030); desde la 1.21.3 el build SUPLE esas carpetas dentro del proyecto
  // (outputSupplied) y el resto del bloque sigue igual: nada cae fuera (test_build_salida_suplida_1213 mide el detalle)
  Sale := Build(ProyectoCon('sindcu', function(X, D: string): string
begin
  Result := TRegEx.Replace(X, '\s*<DCC_DcuOutput>[^<]*</DCC_DcuOutput>', '');
end));
  Check('O sin DCC_DcuOutput: el build la SUPLE dentro (outputSupplied) y compila', Compila(Sale) and
    MatchStr('DCC_DcuOutput', Suplidas(Sale)), Copy(Sale, 1, 300));
  Sale := Build(ProyectoCon('paquete', function(X, D: string): string
begin
  Result := TRegEx.Replace(X, '<AppType>[^<]*</AppType>', '<AppType>Package</AppType>');
end));
  Check('O un paquete sin DCC_BplOutput/DCC_DcpOutput: las SUPLE dentro, no se rechaza', not Fallo(Sale) and
    (Menos(['DCC_BplOutput', 'DCC_DcpOutput'], Suplidas(Sale)) = nil), Copy(Sale, 1, 300));
  Sale := Build(ProyectoCon('solowin32', SoloPara('Base_Win32')));
  Check('O DCC_DcuOutput solo para Win32 y el build es Win64: la de Win64 se SUPLE y compila', Compila(Sale) and
    MatchStr('DCC_DcuOutput', Suplidas(Sale)), Copy(Sale, 1, 300));
  Sale := Build(ProyectoCon('anulada', function(X, D: string): string
begin
  Result := Grupo(X, ClaveDeConfig(X, 'Debug'), '<DCC_DcuOutput></DCC_DcuOutput>');
end));
  Check('O la global anulada por una particular VACIA de Debug (su clave, la del .dproj): se SUPLE y compila',
    Compila(Sale) and MatchStr('DCC_DcuOutput', Suplidas(Sale)), Copy(Sale, 1, 300));
  var Dpw := ProyectoCon('solowin64', SoloPara('Base_Win64'));
  Sale := Build(Dpw);
  try
    Ok := TJson.Cargado(Sale)['success'].Si;
  except
    Ok := False;
  end;
  Check('O DCC_DcuOutput solo para Win64 y el build es Win64: SI compila', Ok and
    TDirectory.Exists(ExtractFileDir(Dpw) + '\Win64\Debug\dcu'), Copy(Sale, 1, 300));
  Check('O nada ha caido en la carpeta de fuera', (Nombres(SAL) = nil) and Iguales(Nombres(REF), LoDeRef),
    Dice([Junta(Nombres(SAL)), Junta(Nombres(REF))]));
  var Dpn := ProyectoCon('normal', function(X, D: string): string
begin
  Result := X;
end);
  Sale := Build(Dpn);
  try
    Ok := TJson.Cargado(Sale)['success'].Si;
  except
    Ok := False;
  end;
  Check('O un proyecto normal SI compila, con la salida dentro', Ok and Existe(ExtractFileDir(Dpn) + '\Win64\Debug\App.exe'),
    Copy(Sale, 1, 300));
  // R: a project may not redefine an ENV property the IDE's own <Import>s resolve through. CodeGear.Common.Targets imports
  // $(EnvironmentSettings), $(EnvOptions), $(Profiles), $(GlobalOptionFile) directly; CodeGear.Profiles. Targets (and the
  // UserTools.proj every .dproj imports) resolve their file under
  // $(APPDATA)\Embarcadero\$(BDSAPPDATABASEDIR)\$(ProductVersion). The server trusts those IDE imports without reading them,
  // so a project that DEFINES one of these redirects a trusted import to a file it chose - code loaded at build time with no
  // <Import> visible in the .dproj. Refused before msbuild. PlatformSDK is NOT here: the project legitimately sets it (set-
  // sdk).
  var Reservadas: TArray<string> := ['EnvironmentSettings', 'EnvOptions', 'Profiles', 'GlobalOptionFile', 'APPDATA',
    'BDSAPPDATABASEDIR', 'ProductVersion', 'BDS'];
  for var EsteNombre in Reservadas do
  begin
    Nombre := EsteNombre;
    Sale := Build(ProyectoCon('res-' + Nombre.ToLower, ConPropiedad(Nombre)));
    Check('R redefinir ' + Nombre + ' (reservada del IDE): RECHAZADO antes de msbuild', Rechazado(Sale) and
      Es(Sale, SR_BUILD_RESERVED_PROP_FMT) and Sale.Contains('defines ' + Nombre + ','), Copy(Sale, 1, 300));
  end;
  // PlatformSDK la fija el proyecto (delphi_config set-sdk): esta puerta NO la toca
  Sale := Build(ProyectoCon('res-platformsdk', ConPropiedad('PlatformSDK', 'algo.sdk')));
  Check('R PlatformSDK (legitima del proyecto) NO la rechaza esta puerta', not Es(Sale, SR_BUILD_RESERVED_PROP_FMT) and
    not MatchStr(Resultado(Sale), ['INTERNAL', 'NO_ANSWER']), Copy(Sale, 1, 300));
  // y un proyecto sin ninguna de ellas sigue compilando
  Sale := Build(ProyectoCon('res-limpio', function(X, D: string): string
begin
  Result := X;
end));
  try
    Ok := TJson.Cargado(Sale)['success'].Si;
  except
    Ok := False;
  end;
  Check('R un proyecto sin propiedades reservadas SI compila', Ok, Copy(Sale, 1, 300));
  Cierra(Bs);
  // T: until 1.10 delphi_test lowered the integrity label of its working folder so the confined run could write its own output
  // there, and the walk never crossed a link (measured live 2026-09-25: a junction there lowered the label of a file OUTSIDE
  // the roots). Since 1.11.0 the run is in a container of its own on a COPY of the folder (Lsp.Sandbox): nothing of the
  // agent's is relabelled at all, and a link inside it is not followed into the copy.
  var Ts: TCliente := Server(['DELPHI_MCP_ROOTS', Mine, 'DELPHI_MCP_ALLOW_TESTS', '1']);
  var TV := OUT_ + '\etiqueta';
  CreaCarpeta(TV);
  EscribeDos(TV + '\v.txt', 'fuera');
  var TA := Mine + '\build\contests';
  Ts.Call('delphi_create', ['kind', 'project-console', 'dir', TA, 'name', 'AppTests']);
  Sale := Ts.Call('delphi_build', ['project', TA + '\AppTests.dproj', 'platform', 'Win64', 'config', 'Debug'], 600);
  var TS_2 := TA + '\Win64\Debug';
  Ejecuta(['cmd', '/c', 'mklink', '/J', TS_2 + '\aFuera', TV]);
  Check('T fixture: exe de test y junction en su carpeta', Existe(TS_2 + '\AppTests.exe') and EsEnlace(TS_2 + '\aFuera'),
    Copy(Sale, 1, 200));
  Check('T fixture: la victima empieza con su etiqueta normal', not EtiquetaBaja(TV + '\v.txt'), '');
  // (revisor de baterias, 18-oct-2026) el lector de la etiqueta, con su control POSITIVO: un fichero puesto a Low tiene que
  // leerse Low (en otro idioma de Windows etiqueta_baja daba siempre False)
  var Low := Mine + '\low.txt';
  EscribeDos(Low, 'x');
  Ejecuta(['icacls', Low, '/setintegritylevel', 'l']);
  Check('T control: el lector ve una etiqueta Low puesta a mano', EtiquetaBaja(Low), Low);
  Sale := Ts.Call('delphi_test', ['project', TA + '\AppTests.dproj', 'platform', 'Win64', 'nobuild', True], 300);
  // ...y el run LLEGO (una negativa no corre el contenedor y la etiqueta no baja)
  Check('T delphi_test corrio el test en su contenedor', TJson.De(Sale).Trae('result') and not Fallo(Sale), Copy(Sale, 1, 300));
  Check('T delphi_test: el fichero de FUERA conserva su etiqueta', not EtiquetaBaja(TV + '\v.txt'), Copy(Sale, 1, 200));
  Check('T ...y lo suyo TAMPOCO: la jaula trabaja sobre una copia (1.11)', not EtiquetaBaja(TS_2 + '\AppTests.exe'),
    Copy(Sale, 1, 200));
  Cierra(Ts);
end;

initialization
  Apunta('escritor_guardado', 'escritor-guardado battery', TEscritorGuardado);

end.
