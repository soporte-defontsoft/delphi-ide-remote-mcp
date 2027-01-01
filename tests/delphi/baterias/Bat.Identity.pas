unit Bat.Identity;

{ E2E battery for v0.68.0-beta - per-session agent identity.

  The operator asked for two things at once: that each agent purge ITS OWN trash
  without touching another's, and whether agents can be made to identify
  themselves on the handshake and on requests. They are the same question.

  The answer here is two-phase, over HTTP: the SHARED Bearer token is the door;
  then the handshake's clientInfo.name is bound to the Mcp-Session-Id the server
  issues - a secret it generated and the client echoes on every request. So the
  name is fixed at connect time and cannot be re-declared per call: to be taken
  for another agent you would have to steal their session id.

    I1  the mailbox knows who you are without you typing your id
    I2  a trashed item is tagged with who trashed it
    I3  one agent cannot purge another's copy; it can purge its own
    I4  an HTTP session with no name is NOT the operator: it has its own
        identity and cannot purge another agent's copy (V111 of 1.23.1, David:
        "identidad propia"; it was trusted with anyone's trash)
    I5  the operator (stdio with no name) is still trusted with anyone's trash
    I6  a request with NO session at all (no Mcp-Session-Id, no initialize) is
        NOT the operator either: its own identity, so it cannot purge another
        agent's copy - the hole V111 left for a header-less request (V159 of
        1.23.1, measured; server/discover is a real header-less probe, so a 400
        would break it - the fix is its own identity, never the empty one)
    I8  (K4 del cierre de la 1.32.0) una copia SELLADA sin marca de dueno no
        la purga ningun agente, ni el que la borro (FILE-054); el cajon o el dia
        que la tienen no se purgan enteros (FILE-055); la caducidad la quita y el
        operador si puede. La marca va por el escritor atomico (hasta 232): la
        copia de una ruta de 230 a 259 se hacia sin ella y era "de nadie",
        purgable por cualquiera (ROJO contra la 1.31.0). Guardas: lo propio con
        marca se purga, y una copia DIARIA (sin marca por diseno) la sigue
        purgando cualquiera, sola o con su dia
    I9  la papelera que una carpeta tirada entera llevaba DENTRO es de quien la
        tiro: el dueno se buscaba solo hasta esa papelera, y una copia diaria de
        alli la purgaba otro agente (ROJO contra la 1.31.0)
    I10 (guarda) purgar la copia de esa carpeta cuenta lo de OTRO agente de su
        papelera de dentro (FILE-008)
    I11 ...y una copia sellada SIN marca de alli (FILE-055; ROJO contra la
        1.31.0 y contra el primer arreglo de K4, que solo miraba dias y cajones)

  De tests\python\test_identity.py. }

interface

implementation

uses
  System.SysUtils, Lsp.Papelera, Bat.Ide, System.IOUtils, System.StrUtils, Bat.Arnes, Bat.Prueba, Lsp.Texts;

const
  TOKEN = 'bateria-workspace';

type
  TIdentity = class(TPrueba)
  strict private
    Extra: Integer;
    function Trashed(const Name: string): TArray<string>;
    function SinCabecera(const Cli: TCliente; const Name: string; const Args: array of const): string;
    function ConCopiaDe(const Dir: string; const Pref: string; Largo_: Integer): string;
  protected
    function SitioDelExe: string; override;
  public
    procedure Mide; override;
  end;

function TIdentity.SitioDelExe: string;
begin
  Result := '';
end;

function TIdentity.Trashed(const Name: string): TArray<string>;
begin
  Result := Copias(Base, Name, CAJON_BORRADOS);
end;

{ Un tools/call por HTTP SIN la cabecera Mcp-Session-Id y sin initialize (sid=None): el hueco de V159. Devuelve el texto de la tool, como cli.call(). }
function TIdentity.SinCabecera(const Cli: TCliente; const Name: string; const Args: array of const): string;
begin
  Result := LlamaSinSesion(Cli, Name, Obj(Args));
end;

{ carpeta\pref<zzz> cuya copia sellada en el cajon de lo borrado mide <largo> caracteres. }
function TIdentity.ConCopiaDe(const Dir: string; const Pref: string; Largo_: Integer): string;
begin
  var P := Dir + '\' + Pref;
  Result := P + StringOfChar('z', (Largo_ - Extra) - Length(P));
end;

procedure TIdentity.Mide;
begin
  for var Name in ['a.txt', 'b.txt', 'c.txt'] do
    EscribeDos(Base + '\' + Name, Name);
  var Port := PuertoLibre;
  // loopback: sin avisos del firewall
  // v0.98: o workspace o nada - la bateria presenta su token
  EscribeDos(Base + '\settings.ini', Format('[Workspace.Bateria]'#10'Token=%s'#10'Roots=%s'#10, [TOKEN, Base]));
  var Proc := ArrancaHttp(Port, ['DELPHI_MCP_ROOTS=' + Base, 'DELPHI_MCP_BIND_IP=127.0.0.1']);
  // un cliente, una SESION por agente: la identidad va atada al Mcp-Session-Id, y cada llamada dice con cual habla (sid=)
  var Cli := Cliente(Port, TOKEN, 120, 'alice');
  var Alice := Cli;
  var Bob := OtraSesion(Cli, 'bob');
  // sid=None volveria a la ULTIMA sesion del cliente (la de bob): sin dos sesiones distintas de verdad, I3 mediria a bob
  // contra si mismo
  Exige((Alice.Sesion <> '') and (Bob.Sesion <> '') and (Alice.Sesion <> Bob.Sesion), 'alice y bob, cada uno en su sesion');
  // I1
  var R := Alice.Call('delphi_messages', ['command', 'check']);
  Check('I1 el buzon usa tu identidad sin que la teclees', R.Contains('alice'), Copy(R, 1, 150));
  // I2
  Alice.Call('delphi_delete', ['path', Base + '\a.txt']);
  var Ca := Trashed('a.txt');
  Check('I2 la copia lleva marcador de quien la borro', (Ca <> nil) and Existe(MarcaDe(Ca[0])) and
    Texto(MarcaDe(Ca[0])).Trim.EndsWith('alice'), Junta(Ca));
  // I3
  R := Bob.Call('delphi_delete', ['path', Ca[0], 'purge', True]);
  Check('I3 otro agente NO puede purgar tu copia', Rechazado(R) and Es(R, SR_FILE_PURGE_NOT_YOURS_FMT) and
    R.Contains('alice') and Existe(Ca[0]), Copy(R, 1, 200));
  R := Alice.Call('delphi_delete', ['path', Ca[0], 'purge', True]);
  Check('I3 pero tu SI purgas la tuya', Abre(R, SN_FILE_PURGED_FMT) and not Existe(Ca[0]), Copy(R, 1, 150));
  // I4 - una sesion HTTP SIN nombre ya no es el operador (V111 de la 1.23.1): era la identidad vacia y purgaba la papelera de
  // todos; ahora tiene la suya
  Bob.Call('delphi_delete', ['path', Base + '\b.txt']);
  var Cb := Trashed('b.txt');
  // no clientInfo.name
  var Anon := OtraSesion(Cli, '');
  Exige((Anon.Sesion <> '') and not MatchStr(Anon.Sesion, [Alice.Sesion, Bob.Sesion]), 'la que no dice quien es, en la suya');
  R := Anon.Call('delphi_delete', ['path', Cb[0], 'purge', True]);
  Check('I4 una sesion HTTP sin nombre NO purga la copia de otro: tiene su identidad propia', Rechazado(R) and
    Es(R, SR_FILE_PURGE_NOT_YOURS_FMT) and R.Contains('bob') and Existe(Cb[0]), Copy(R, 1, 200));
  // I6 - una peticion HTTP SIN la cabecera Mcp-Session-Id (ni initialize) caia en la identidad VACIA, la del operador, y
  // purgaba la papelera de cualquiera, tambien en produccion (sin confinamiento). Ahora tiene la suya. cb[0] sigue ahi tras I4
  // (denegado).
  R := SinCabecera(Cli, 'delphi_delete', ['path', Cb[0], 'purge', True]);
  Check('I6 una peticion sin Mcp-Session-Id NO es el operador: no purga la copia de bob', Rechazado(R) and
    Es(R, SR_FILE_PURGE_NOT_YOURS_FMT) and R.Contains('bob') and Existe(Cb[0]), Copy(R, 1, 200));
  // I7 - un fichero que se LLAMA como una marca (algo.by) dentro de la carpeta que bob tiro: la purga lo tomaba por una marca
  // huerfana (no hay 'algo' a su lado) y alice lo borraba para siempre sin preguntar de quien es la copia que lo contiene (C5
  // del revisor del paisaje del cierre de la 1.26). La jaula niega CREAR un *.by, pero llega por git, por copy o en un zip:
  // aqui lo planta la bateria
  var Carp := Base + '\carp';
  CreaCarpeta(Carp);
  EscribeDos(Carp + '\algo.by', 'de bob');
  Bob.Call('delphi_delete', ['path', Carp]);
  var Cc := Trashed('carp');
  var Dentro_: string;
  if Cc <> nil then
    Dentro_ := Cc[0] + '\algo.by'
  else
    Dentro_ := '';
  R := Alice.Call('delphi_delete', ['path', Dentro_, 'purge', True]);
  Check('I7 un *.by dentro de la copia de bob no es una marca de alice: no lo purga', Rechazado(R) and
    Es(R, SR_FILE_PURGE_NOT_YOURS_FMT) and R.Contains('bob') and Existe(Dentro_), Dice([Junta(Cc), Copy(R, 1, 200)]));
  // I8 (K4 del cierre de la 1.32.0): una copia SELLADA sin marca de dueno no la purga ningun agente
  var K4 := Larga(Base) + '\k4';
  CreaCarpeta(K4);
  // la forma del sello de TrashStampedName (hhnnsszzz): solo su largo
  var Sello := '-123456789';
  Extra := Length(PAPELERA + '\' + FormatDateTime('yyyymmdd', Date) + '\' + CAJON_BORRADOS +
    '\') + Length(Sello);
  var Larga_ := ConCopiaDe(K4, 'f_', 245);
  EscribeDos(Larga_, 'sin marca');
  EscribeDos(K4 + '\mio.txt', 'de alice');
  Alice.Call('delphi_delete', ['path', K4 + '\mio.txt']);
  R := Alice.Call('delphi_delete', ['path', Larga_]);
  var Cl := Copias(K4, ExtractFileName(Larga_), CAJON_BORRADOS);
  var Cm := Copias(K4, 'mio.txt', CAJON_BORRADOS);
  Check('I8 (la medida de K4) la copia sellada de 245 caracteres se hace SIN su marca de dueno', not Fallo(R) and
    (Length(Cl) = 1) and (Length(Cl[0]) = 245) and not Existe(MarcaDe(Cl[0])),
    Dice([Copy(R, 1, 160), Junta(Cada(Cl, function(C: string): string
begin
  Result := IntToStr(Length(C));
end))]));
  var Sl: string;
  if Cl <> nil then
    Sl := Cl[0]
  else
    Sl := K4 + '\no-hay';
  var Cajon := ExtractFileDir(Sl);
  var Dia := ExtractFileDir(Cajon);
  R := Bob.Call('delphi_delete', ['path', Sl, 'purge', True]);
  Check('I8 una copia sellada SIN marca: otro agente no la purga (FILE-054; ROJO contra la 1.31.0: la purgaba)',
    Rechazado(R) and Es(R, SR_FILE_PURGE_SIN_DUENO_FMT) and Existe(Sl), Copy(R, 1, 200));
  R := Alice.Call('delphi_delete', ['path', Sl, 'purge', True]);
  Check('I8 ...ni el agente que la borro: sin marca nadie sabe que es suya (FILE-054)', Rechazado(R) and
    Es(R, SR_FILE_PURGE_SIN_DUENO_FMT) and Existe(Sl), Copy(R, 1, 200));
  R := Alice.Call('delphi_delete', ['path', Cajon, 'purge', True]);
  Check('I8 el cajon que la tiene no se purga entero (FILE-055), y las dos copias siguen (ROJO: se iban las dos)',
    Rechazado(R) and Es(R, SR_FILE_PURGE_FOLDER_SIN_DUENO_FMT) and Existe(Sl) and (Cm <> nil) and Existe(Cm[0]),
    Copy(R, 1, 200));
  R := Alice.Call('delphi_delete', ['path', Dia, 'purge', True]);
  Check('I8 ...ni la carpeta del dia (FILE-055)', Rechazado(R) and Es(R, SR_FILE_PURGE_FOLDER_SIN_DUENO_FMT) and Existe(Sl),
    Copy(R, 1, 200));
  R := Alice.Call('delphi_delete', ['path', (if (Cm <> nil) then Cm[0] else Sl), 'purge', True]);
  Check('I8 (guarda) la copia propia CON marca se purga', Abre(R, SN_FILE_PURGED_FMT) and (Cm <> nil) and not Existe(Cm[0]),
    Copy(R, 1, 150));
  // una CARPETA cuya copia tampoco cabe con su marca: lo de dentro no lleva marca propia (la busca en la copia)
  var Cf := ConCopiaDe(K4, 'c_', 238);
  CreaCarpeta(Cf);
  EscribeDos(Cf + '\a', 'dentro');
  R := Alice.Call('delphi_delete', ['path', Cf]);
  var Ccf := Copias(K4, ExtractFileName(Cf), CAJON_BORRADOS);
  var DentroF: string;
  if Ccf <> nil then
    DentroF := Ccf[0] + '\a'
  else
    DentroF := K4 + '\no-hay';
  var R2 := Alice.Call('delphi_delete', ['path', DentroF, 'purge', True]);
  Check('I8 lo de DENTRO de una carpeta sellada sin marca tampoco se purga (FILE-054)', not Fallo(R) and (Length(Ccf) = 1) and
    not Existe(MarcaDe(Ccf[0])) and Rechazado(R2) and Es(R2, SR_FILE_PURGE_SIN_DUENO_FMT) and Existe(DentroF),
    Dice([Copy(R, 1, 120), Copy(R2, 1, 200)]));
  // guardas: la copia DIARIA (la de antes del primer cambio del dia) no lleva marca nunca, y la purga cualquiera
  var K4D := Larga(Base) + '\k4d';
  CreaCarpeta(K4D);
  for var N in ['e1.txt', 'e2.txt', 'otro.txt'] do
    EscribeDos(K4D + '\' + N, 'uno'#10);
  Alice.Call('delphi_textedit', ['path', K4D + '\e1.txt', 'old', 'uno', 'new', 'dos']);
  Alice.Call('delphi_textedit', ['path', K4D + '\e2.txt', 'old', 'uno', 'new', 'dos']);
  Alice.Call('delphi_delete', ['path', K4D + '\otro.txt']);
  var DiaD := K4D + '\' + PAPELERA + '\' + FormatDateTime('yyyymmdd', Date);
  var Diaria := DiaD + '\e1.txt';
  var Existia := TFile.Exists(Diaria) and TFile.Exists(DiaD + '\e2.txt');
  R := Bob.Call('delphi_delete', ['path', Diaria, 'purge', True]);
  Check('I8 (guarda) una copia DIARIA (sin marca por diseno) la sigue purgando cualquier agente', Existia and
    Abre(R, SN_FILE_PURGED_FMT) and not Existe(Diaria), Copy(R, 1, 150));
  R := Alice.Call('delphi_delete', ['path', DiaD, 'purge', True]);
  Check('I8 (guarda) el dia con una copia diaria y una sellada propia se purga entero', Abre(R, SN_FILE_PURGED_FMT) and
    not Existe(DiaD), Copy(R, 1, 150));
  // I9: la papelera que una carpeta lleva DENTRO viaja con ella al tirarla entera, y lo de alli es de quien la tiro. El dueno
  // se buscaba hacia arriba hasta la papelera de DENTRO y se paraba alli: una copia diaria de dentro (sin marca, de
  // cualquiera) la purgaba otro agente. Ahora sale con el de la copia que la contiene
  var K9 := Base + '\k9';
  CreaCarpeta(K9);
  EscribeDos(K9 + '\u.txt', 'uno'#10);
  Bob.Call('delphi_textedit', ['path', K9 + '\u.txt', 'old', 'uno', 'new', 'dos']);
  Bob.Call('delphi_delete', ['path', K9]);
  var C9 := Trashed('k9');
  var Interior: string;
  if C9 <> nil then
    Interior := C9[0] + '\' + PAPELERA + '\' + FormatDateTime('yyyymmdd', Date) + '\u.txt'
  else
    Interior := K9 + '\no-hay';
  Existia := TFile.Exists(Interior);
  R := Alice.Call('delphi_delete', ['path', Interior, 'purge', True]);
  Check('I9 la copia diaria de la papelera que viajo DENTRO de la carpeta de bob: alice no la purga (FILE-009)', Existia and
    Rechazado(R) and Es(R, SR_FILE_PURGE_NOT_YOURS_FMT) and R.Contains('bob') and TFile.Exists(Interior),
    Dice([Junta(C9), Existia, Copy(R, 1, 200)]));
  R := Bob.Call('delphi_delete', ['path', Interior, 'purge', True]);
  Check('I9 (guarda) y bob si', Abre(R, SN_FILE_PURGED_FMT) and not Existe(Interior), Copy(R, 1, 150));
  // I10/I11: purgar la copia de una carpeta tirada entera es purgar tambien la papelera que llevaba dentro: lo de otro agente
  // de alli (I10, FILE-008) y una copia sellada sin marca de alli (I11, FILE-055) cuentan
  var K10 := Base + '\k10';
  CreaCarpeta(K10);
  EscribeDos(K10 + '\x.txt', 'de bob');
  Bob.Call('delphi_delete', ['path', K10 + '\x.txt']);
  Alice.Call('delphi_delete', ['path', K10]);
  var C10 := Trashed('k10');
  var Dentro10: TArray<string>;
  if C10 <> nil then
    Dentro10 := Copias(C10[0], 'x.txt', CAJON_BORRADOS)
  else
    Dentro10 := nil;
  if C10 <> nil then
    R := Alice.Call('delphi_delete', ['path', C10[0], 'purge', True])
  else
    R := 'sin copia';
  Check('I10 la copia de una carpeta con una copia de bob en su papelera de dentro: alice no la purga (FILE-008)',
    (Length(Dentro10) = 1) and Rechazado(R) and Es(R, SR_FILE_PURGE_FOLDER_NOT_YOURS_FMT) and R.Contains('bob') and
    Existe(C10[0]), Dice([Junta(Dentro10), Copy(R, 1, 200)]));
  var K11 := Base + '\k11';
  // una copia sellada sin marca CORTA: la de una llamada sin identidad (la de K4, larga, no viaja: GUARD-047)
  var SinId := K11 + '\' + PAPELERA + '\' + FormatDateTime('yyyymmdd', Date) + '\' + CAJON_BORRADOS + '\y.txt-123456789';
  CreaCarpeta(ExtractFileDir(SinId));
  EscribeDos(SinId, 'sin identidad');
  Alice.Call('delphi_delete', ['path', K11]);
  var C11 := Trashed('k11');
  if C11 <> nil then
    R := Alice.Call('delphi_delete', ['path', C11[0], 'purge', True])
  else
    R := 'sin copia';
  Check('I11 ...ni con una copia sellada SIN marca en esa papelera de dentro (FILE-055)', (Length(C11) = 1) and
    Rechazado(R) and Es(R, SR_FILE_PURGE_FOLDER_SIN_DUENO_FMT) and Existe(C11[0]), Dice([Junta(C11), Copy(R, 1, 200)]));
  // I5 - el operador de verdad (stdio, un proceso, sin nombre) si: su propia copia del exe (sin el settings.ini del workspace
  // de arriba) con las mismas raices
  var Stdio := Base + '\stdio';
  Arranca(['DELPHI_MCP_ROOTS=' + Base], 120, '', CopiaExe(Stdio, []), SIN_NOMBRE);
  R := Llama('delphi_delete', ['path', Cb[0], 'purge', True]);
  Check('I5 el operador (stdio sin nombre) purga cualquier copia', Abre(R, SN_FILE_PURGED_FMT) and not Existe(Cb[0]),
    Copy(R, 1, 150));
  R := Llama('delphi_delete', ['path', Sl, 'purge', True]);
  Check('I8 el operador (stdio sin nombre) SI purga la copia sellada sin marca', Abre(R, SN_FILE_PURGED_FMT) and
    not Existe(Sl), Copy(R, 1, 150));
  // su carpeta, con sus copias del exe (revisor de baterias de la 1.27)
end;

initialization
  Apunta('identity', 'identity battery', TIdentity);

end.
