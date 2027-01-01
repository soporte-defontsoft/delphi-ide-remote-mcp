unit Bat.Confine;

{ E2E battery for v0.75.0-beta - optional per-agent write confinement.

  sweep10 found that the jail is per-ROOT, not per-agent: any agent could write
  into another agent's folder inside a shared workspace. The operator asked for an
  OPTIONAL confined mode (off by default): with it on, an identified agent may
  WRITE only inside <root>\<its-name>\... or a folder the operator marked shared;
  reading the whole tree stays open, and a caller with no identity (stdio, the
  operator's console) is unconfined - the same rule the recoverable trash uses.

    C0  OFF by default: nothing changes, an agent writes anywhere in the jail
    C1  ON: an agent writes inside its own folder
    C2  ON: an agent CANNOT write into another agent's folder
    C3  ON: a folder the operator marked shared is writable by anyone
    C4  ON: writing loose at the root is refused
    C5  ON: reading is NOT confined - the whole tree is readable
    C6  ON: a caller with no identity is not confined (stdio path)
    C8  ON: nor through a junction from its own folder to another agent's
        (V113 of 1.23.1: the confinement judged the text, the jail the real path)
    C9  ON: an HTTP session with no name, or one the sanitizer empties (Cyrillic,
        '...'), is confined under its OWN identity (V111 of 1.23.1: it was '',
        the operator's)
    C10 ON: a request with NO session at all (no Mcp-Session-Id, no initialize)
        is confined too, under its own identity - not the operator (V159 of
        1.23.1: the hole V111 left for a header-less request)

  De tests\python\test_confine.py. }

interface

implementation

uses
  System.SysUtils, Bat.Ide, System.IOUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  TOKEN = 'bateria-workspace';

type
  TConfine = class(TPrueba)
  strict private
    procedure Start(out ASale1: string; out ASale2: TCliente; out ASale3: TServidorHttp; Confine: Boolean);
    function Crea(const Cli: TCliente; const Path: string): Boolean;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TConfine.SitioDelExe: string;
begin
  Result := '';
end;

procedure TConfine.Start(out ASale1: string; out ASale2: TCliente; out ASale3: TServidorHttp; Confine: Boolean);
begin
  // cada modo, en su carpeta
  var Donde := Base + (if Confine then '\on' else '\off');
  var Exe_ := CopiaExe(Donde, []);
  for var A in ['alice', 'bob', 'shared'] do
    CreaCarpeta(Donde + '\' + A);
  EscribeDos(Donde + '\bob\b.pas', 'unit b;'#10);
  var Port := PuertoLibre;
  // v0.98: o workspace o nada - el confinamiento se declara EN el workspace
  EscribeDos(Donde + '\settings.ini', Format('[Workspace.Bateria]'#10'Token=%s'#10'Roots=%s'#10, [TOKEN, Donde]) +
    (if Confine then 'AgentConfinement=1'#10'SharedFolders=shared'#10 else ''));
  // loopback: sin avisos del firewall
  ASale3 := ArrancaHttp(Port, ['DELPHI_MCP_ROOTS=' + Donde, 'DELPHI_MCP_BIND_IP=127.0.0.1'], Exe_);
  ASale1 := Donde;
  ASale2 := Cliente(Port, TOKEN);
end;

{ delphi_textedit create de 'x' en path: True solo si la tool dice CREADO de ESE fichero y el fichero esta en disco con ese contenido (antes valia cualquier respuesta sin RECHAZADO: un timeout o un error pasaban). }
function TConfine.Crea(const Cli: TCliente; const Path: string): Boolean;
begin
  var R := Cli.Call('delphi_textedit', ['path', Path, 'create', True, 'content', 'x']);
  Result := Abre(R, SK_TEXT_CREADO_ENCODING_FINALES_FMT) and R.Contains(ExtractFileName(Path)) and TFile.Exists(Path) and
    (TextoUtf8(Path) = 'x');
end;

procedure TConfine.Mide;
var
  Hay: Boolean;
begin
  // OFF by default
  var Donde: string;
  var A: TCliente;
  var Proc: TServidorHttp;
  Start(Donde, A, Proc, False);
  A := OtraSesion(A, 'alice');
  Check('C0 OFF por defecto: un agente escribe donde sea del jail', Crea(A, Donde + '\bob\off.txt'));
  // ON
  Start(Donde, A, Proc, True);
  A := OtraSesion(A, 'alice');
  Check('C1 ON: escribe en su propia carpeta', Crea(A, Donde + '\alice\n.txt'));
  var R := A.Call('delphi_textedit', ['path', Donde + '\bob\hack.txt', 'create', True, 'content', 'x']);
  Check('C2 ON: NO escribe en la carpeta de otro agente', Rechazado(R) and Es(R, SR_AGENT_CONFINED_FMT) and
    not Existe(Donde + '\bob\hack.txt'), R);
  Check('C3 ON: una carpeta compartida es escribible', Crea(A, Donde + '\shared\s.txt'));
  R := A.Call('delphi_textedit', ['path', Donde + '\loose.txt', 'create', True, 'content', 'x']);
  Check('C4 ON: escribir suelto en la raiz se rechaza', Rechazado(R) and Es(R, SR_AGENT_CONFINED_FMT) and
    not Existe(Donde + '\loose.txt'), R);
  R := A.Call('delphi_read', ['path', Donde + '\bob\b.pas']);
  // el contenido de verdad, en el formato numero|linea del read
  Check('C5 ON: leer NO esta confinado (lee el arbol entero)', R.Contains('1|unit b;'), R);
  // Las capturas son NUESTRAS y viven en la casa del servidor, no en el workspace (2af de la 1.18.2: hasta la 1.18.1 vivian en
  // el __delphi-temp de la raiz, y aqui se media que el confinamiento no impidiera consumirlas). Un png con su forma plantado
  // en el workspace NO es nuestro: el agente lo lee como cualquier fichero de su jaula y no se borra. La entrega y el consumo
  // de las nuestras, con un agente confinado tambien, los mide test_captura_puertas_1182 (C1-C2, F1, E3-E4)
  var CAP := Donde + '\' + TEMPORALES + '\alice\desktop\cap.png';
  CreaCarpeta(ExtractFileDir(CAP));
  var PNG := #$0089'PNG'#13#10#26#10 + StringOfChar('0', 64);
  EscribeCrudo(CAP, PNG);
  R := A.Call('delphi_fetch', ['path', CAP, 'offset', 0]);
  // (revisor de baterias de la 1.27) la clave consumedOnServer no la emite nadie (delphi_fetch no consume: Mcp.Tools.Workspace
  // no compone 'consumed') y `.get(...) is not True` pasaba con {}. Lo que mide "se lee" es el trozo entero con SUS bytes; "no
  // se borra", que el fichero siga en disco
  var J := TJson.De(R);
  Check('C7 ON: un png con forma de captura en el workspace se lee, pero no es nuestro y no se borra', not Fallo(R) and
    (J['bytes'].Num = Length(PNG)) and (J['chunkBase64'].Txt = EnBase64(PNG)) and Existe(CAP),
    Copy(R, 1, 300));
  // V113 de la 1.23.1: el confinamiento por la ruta REAL. alice\lnk, una union a la carpeta de bob, dejaba a alice escribir en
  // ella (medido)
  var LNK := Donde + '\alice\lnk';
  Check('C8 (preparacion) la union de la carpeta de alice a la de bob', Junction(LNK, Donde + '\bob'), LNK);
  try
    R := A.Call('delphi_textedit', ['path', LNK + '\por-enlace.txt', 'create', True, 'content', 'x']);
    Check('C8 ON: por una union de SU carpeta a la de otro agente, tampoco escribe', Rechazado(R) and
      Es(R, SR_AGENT_CONFINED_FMT) and not Existe(Donde + '\bob\por-enlace.txt'), Copy(R, 1, 300));
  finally
    if TDirectory.Exists(LNK) then
    begin
      // quita el ENLACE, no lo de detras
      QuitaCarpeta(LNK);
    end;
  end;
  // V111 de la 1.23.1: una sesion HTTP sin nombre, o con uno que el saneado deja vacio, era la identidad VACIA, la del
  // operador: sin confinar (medido). Ahora tiene la SUYA, y el confinamiento la nombra
  // un nombre que el saneado vacia
  var Cirilico := #$0425#$0435#$0440#$043C#$0435#$0441;
  for var Nombre in [Cirilico, '...', ''] do
  begin
    var C := OtraSesion(A, Nombre);
    var FLeido := Donde + '\bob\' + Format('v111-%d.txt', [Length(Nombre)]);
    R := C.Call('delphi_textedit', ['path', FLeido, 'create', True, 'content', 'x']);
    Check(Format('C9 ON: una sesion HTTP llamada %s tampoco escribe en la carpeta de bob, con su identidad propia',
      [Repr(Nombre)]), Es(R, SR_AGENT_CONFINED_FMT) and R.Contains('session-') and not Existe(FLeido), Copy(R, 1, 300));
  end;
  // C10 (V159 de la 1.23.1): una peticion HTTP SIN la cabecera Mcp-Session-Id (ni initialize) caia en la identidad VACIA, la
  // del operador: SIN confinar. Ahora tiene la suya y el confinamiento la nombra. (La misma identidad que en produccion cierra
  // la purga de la papelera de otro: test_identity I6.)
  R := LlamaSinSesion(A, 'delphi_textedit', Obj(['path', Donde + '\bob\nohdr.txt', 'create', True, 'content', 'x']));
  Check('C10 ON: una peticion sin Mcp-Session-Id tampoco escribe en la carpeta de bob (identidad propia, no el operador)',
    Es(R, SR_AGENT_CONFINED_FMT) and R.Contains('session-') and not Existe(Donde + '\bob\nohdr.txt'), Copy(R, 1, 300));
  // C11 (J1 del cierre de la 1.34, teoria de un revisor): alice\j es una union a bob\k, y bob\k\f.txt un symlink de vuelta a
  // alice\t.txt; si la ruta real siguiera los dos, seria de alice y el renombre caeria en bob\k. MEDIDO el 15-dic: NO se
  // reproduce - la real que juzga PathDenied no cruza el symlink del final y el confinamiento ya lo niega -, asi que no se
  // toco el codigo. Se queda de guardian
  var BK := Donde + '\bob\k';
  CreaCarpeta(BK);
  var AT_ := Donde + '\alice\t.txt';
  EscribeDos(AT_, 'uno'#10);
  var BF := BK + '\f.txt';
  var J1 := Donde + '\alice\j';
  try
    Exige(Symlink(BF, AT_), 'el enlace simbolico');
    Hay := True;
  except
    on E: Exception do
    begin
      Hay := False;
      Writeln(Format('NOTA: C11 sin medir: no se pudo crear el symlink (%s): el modo de desarrollador de Windows', [E]));
    end;
  end;
  var Union := Hay and Junction(J1, BK);
  if Hay and not Union then
    Check('C11 fixture: la union a la carpeta de bob', False);
  if Union then
  begin
    try
      R := A.Call('delphi_textedit', ['path', J1 + '\f.txt', 'old', 'uno', 'new', 'dos']);
      Check('C11 ON: por una union a la carpeta de bob con un symlink de vuelta a la suya, alice no sustituye nada en ' +
          'la carpeta de bob (guardian: el symlink de bob seguiria siendo un symlink)', Es(R, SR_AGENT_CONFINED_FMT) and
        EsEnlace(BF) and (Texto(AT_) = 'uno'#10), Copy(R, 1, 300));
    finally
      // quita la UNION, no lo de detras
      QuitaCarpeta(J1);
    end;
  end;
  var Suelta := Base + '\stdio';
  // ON, but stdio has no identity: unconfined carpeta fija, ver el comentario de start(): la raiz temporal es compartida
  CreaCarpeta(Suelta + '\bob');
  // clientInfo.name vacio: la sesion NO tiene identidad
  Arranca(['DELPHI_MCP_ROOTS=' + Suelta, 'DELPHI_MCP_AGENT_CONFINEMENT=1'], 120, '', '', SIN_NOMBRE);
  var Ok6 := Crea(Srv, Suelta + '\bob\stdio.txt');
  Cierra(Srv);
  Check('C6 ON: una sesion sin identidad (stdio/operador) no esta confinada', Ok6);
  // (revisor de baterias, 18-oct-2026) el control: el MISMO entorno con identidad SI confina - si el confinamiento ni se
  // encendia, C6 pasaba igual
  Arranca(['DELPHI_MCP_ROOTS=' + Suelta, 'DELPHI_MCP_AGENT_CONFINEMENT=1'], 120, '', '', 'alice');
  var R6 := Llama('delphi_textedit', ['path', Suelta + '\bob\alice.txt', 'create', True, 'content', 'x']);
  Cierra(Srv);
  Check('C6b control: con identidad (alice), escribir en la carpeta de bob se niega (el confinamiento esta encendido)',
    Es(R6, SR_AGENT_CONFINED_FMT) and not Existe(Suelta + '\bob\alice.txt'), Copy(R6, 1, 300));
  var Acento := Base + '\acento';
  // C11 una carpeta compartida se compara como NTFS compara sus nombres: SharedFolders=COMUN con su U acentuada en mayuscula y
  // la carpeta en disco en minuscula son la MISMA carpeta (SameText solo plegaba ASCII y la negaba; revisor del paisaje de la
  // 1.26, 16)
  var Comun := 'com' + #250 + 'n';
  CreaCarpeta(Acento + '\' + Comun);
  Arranca(['DELPHI_MCP_ROOTS=' + Acento, 'DELPHI_MCP_AGENT_CONFINEMENT=1', 'DELPHI_MCP_SHARED_FOLDERS=' + Comun.ToUpper], 120,
    '', '', 'alice');
  var Ok11 := Crea(Srv, Acento + '\' + Comun + '\compartido.txt');
  Cierra(Srv);
  Check('C11 SharedFolders con una letra no ASCII en otra mayuscula que en disco: es la carpeta compartida, se escribe', Ok11);
end;

initialization
  Apunta('confine', 'confine battery', TConfine);

end.
