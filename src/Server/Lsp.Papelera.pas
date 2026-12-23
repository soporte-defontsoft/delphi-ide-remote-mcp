unit Lsp.Papelera;

{ LA PAPELERA de la jaula (__delphi-patch): la copia diaria antes de editar
  (BackupFile), el nombrador de las copias selladas y su inversa, sus cajones,
  la copia de lo que se pisa o se borra entero (GuardaContenidoActual) y la
  marca de su dueno. Vivia en Lsp.Patch (V94 de la depuracion de la 1.23, B6
  de la 1.28): se mudo sin cambiar una linea. }

interface

{ Makes a recoverable copy of a file into __delphi-patch\<date>\ before it is
  overwritten (once per file per day). Returns a note / the backup path.
  Exposed so binary writers (delphi_upload) can be non-destructive too. }
function BackupFile(const APath: string): string;
{ La copia DIARIA que BackupFile hace de un fichero (__delphi-patch\<dia>\
  <nombre>, sin sello): el nombrador, para quien tenga que quitarla porque la
  escritura que la dejo se deshizo (el move de una unit que no acaba). }
function CopiaDiariaDe(const APath: string): string;
{ Su lector: la copia diaria MAS RECIENTE de APath, la de la ultima carpeta de
  dia que la tenga, por el mismo nombre; '' si no hay ninguna. La busca
  restore, que componia el nombre a mano (B6 del revisor del paisaje de la
  1.28). }
function UltimaCopiaDiariaDe(const APath: string): string;
{ Cuando se hizo la copia diaria ACopia. AConHora: el disco lo sabe, por la
  fecha de CREACION de la copia (la de modificacion la hereda del original).
  Un disco de red que no la guarda da ahi la de modificacion, y ninguna otra de
  las suyas dice cuando se copio (medido en el NAS, 23-dic-2026: una copia de
  esa tarde, "104 days ago"): entonces lo cierto es el dia, el de la carpeta
  que puso el nombrador. }
function CuandoSeHizoLaCopia(const ACopia: string; out AConHora: Boolean): TDateTime;
{ El nombre ORIGINAL de una copia de la papelera, o '' si ese nombre no lleva
  sello. Solo tiene sentido DENTRO de __delphi-patch.

  delphi_delete aparca los ficheros como "UFicha.pas-215825250": el sello de
  hora va DETRAS de la extension, que es lo que impide que dos borrados del
  mismo fichero se pisen... y lo que rompe a todo el que mire la extension.
  Quita UN sello, el que pone el nombrador: "x-215825250-215841305" vuelve
  como "x-215825250", el nombre que tenia al entrar (quitarlos todos
  devolvia "lote-123456789" como "lote": J13 de la 1.28).

  Medido el 2026-09-20 usando el servidor como cliente: TRES sintomas, UNA
  causa, y cada uno se habria "arreglado" por su lado en el sitio equivocado.
  - delphi_list includetrash=true ensenaba las copias de seguridad y NO lo
    BORRADO, que es justo lo que promete: la mascara *.pas no casa contra
    "UFicha.pas-215825250".
  - restaurar la unit de un formulario dejaba el .dfm dentro de la papelera:
    el camino de "esto es una unit" mira la extension, leia ".pas-215825250" y
    no entraba. Quedaba una unit sin su designer, que el IDE ya no abre.
  - restaurar hacia una copia de la copia DENTRO de la papelera, con el sello
    doblado. }
function TrashOriginalName(const AName: string): string;

{ EL NOMBRADOR de la papelera. Un solo sitio compone, un solo sitio lee, y el
  lector (TrashOriginalName) es la INVERSA de este.

  Por que existe, medido el 2026-09-20 contestando a David: habia TRES sitios
  componiendo rutas dentro de __delphi-patch con TRES convenciones distintas -
  "UFicha.pas-215825250" al borrar, "UMain.pas" a secas al editar, y
  "UMain.pas.antes-restaurar-221530" al restaurar-. El lector solo entendia la
  primera, asi que la copia previa a un restore ni la encontraba
  includetrash (la mascara *.pas-* no casa con ".pas.antes-restaurar-") ni se
  podia restaurar bien. Se habia arreglado el borde y dejado el punto.

  La regla: el sello SIEMPRE es '-hhnnsszzz' detras del nombre completo, y lo
  que distingue una copia de otra es la CARPETA, no el nombre. Asi el lector
  sirve para todas y una copia nueva no puede inventarse una convencion. }

{ El nombre de una copia: el nombre real + el sello. La unica forma. }
function TrashStampedName(const AName: string): string;
{ ...y el COMODIN que casa con las copias de AMascara (*.pas -> *.pas-*): el
  sello va detras del nombre, asi que la mascara sola no las ve. Lo usan quien
  recorre la papelera (WalkFiles) y la llamada que recupera un lote
  (Mcp.Tools.FileOps); lo escribian los dos a mano (V106 de la 1.23.1). }
function MascaraDeCopias(const AMascara: string): string;

const
  { Los CAJONES de la papelera de un dia (TrashDayDir): en que carpeta cae una
    copia sellada. El nombre lo pone TrashStampedName; lo que distingue una
    copia de otra es su cajon, no su nombre. Estaban escritos a mano
    ('deleted' en Mcp.Tools.FileOps, 'before-restore' en el restore). }
  CAJON_BORRADOS = 'deleted';                  // delete, changeset delete, la copia previa de move
  CAJON_ANTES_DE_RESTAURAR = 'before-restore'; // lo que habia antes de un restore
  CAJON_SUSTITUIDOS = 'replaced';              // lo que habia antes de pisar un fichero ENTERO
  CAJON_CORRUPTOS = 'corrupt';                 // la subida que no casa con su sha256 (UPLOAD-011)

{ La ruta de una copia SELLADA de APath en el cajon ACajon de su papelera,
  por la puerta de escribir sobre la ruta REAL (lanza la negativa): un
  __delphi-patch que fuera un enlace se llevaba la copia FUERA de la jaula
  (quinta revision). Vivia en Mcp.Tools.FileOps, donde Lsp.Changeset no la
  alcanzaba, y el restore la escribia aparte, a mano. }
function TrashPathFor(const APath, ACajon: string): string;

{ La copia de APath en la papelera, en ACopia, tiene que quedar AL ALCANCE de
  este servidor: restaurarla y purgarla la recorren, y Windows no le abre una
  ruta de mas de RUTA_MAX_DE_WINDOWS (ni le lista una carpeta cuyo patron de
  listar, PatronDeListar, pase de ahi). La papelera alarga cada ruta (su
  carpeta, el dia, el cajon y el sello: 42 caracteres), y un borrado dejaba
  una copia que ni se restauraba ni se purgaba: la purga avisaba en cada
  arranque y el dia se quedaba (medido el 3-dic-2026: una carpeta de prueba de
  Hermes del 14-nov, de 226 en su sitio y 268 en la papelera; la purga paraba
  en una carpeta de 258). Se mide lo que la copia pedira a Windows: un
  fichero, su ruta; una carpeta, su patron de listar; de una carpeta, cada
  entrada de debajo llevada a la copia (RecorreSinEnlaces: un enlace viaja
  como enlace y no se entra). '' si cabe; si no, GUARD-047. La pregunta
  TrashPathFor, el nombrador de toda copia de la papelera: el borrado, la copia
  previa de un move que mezcla y la de lo que se pisa entero.
  La MARCA de dueno (la copia + '.by') NO se mide aqui, a proposito: va por el
  escritor atomico, hasta RUTA_ESCRIBIBLE_MAX, y una copia de 230 a 259
  caracteres queda sin ella (K4, medido el 7-dic-2026). Medirla aqui (probado
  esa noche) dejaba SIN BORRAR los ficheros de 188 a 217 caracteres, que se
  borraban: peor que el riesgo que quitaba. Y esa copia ya no es "de nadie",
  purgable por cualquier agente: una copia sellada sin marca no la purga
  ningun agente (CopiaSelladaDe, en la purga de delphi_delete) y la quita la
  caducidad (David, 7-dic: la opcion b). }
function CopiaQueNoSeAbriria(const APath, ACopia: string): string;

{ Guarda el contenido ACTUAL de APath (un fichero) sellado en ACajon, con su
  marca de dueno, y devuelve la ruta de la copia ('' si no habia fichero).
  Para todo lo que PISA o BORRA un fichero entero: la copia de BackupFile es
  UNA por fichero y dia -la version previa al primer cambio-, asi que lo
  escrito despues se perdia al sustituirlo o borrarlo (sexta revision, medido:
  changeset delete tras dos ediciones dejo solo la de la manana). Lanza si no
  se puede: pisar sin copia no se hace. }
function GuardaContenidoActual(const APath: string;
  const ACajon: string = CAJON_SUSTITUIDOS): string;

{ Las COPIAS que la llamada en curso HIZO (la diaria de BackupFile, la
  sellada de GuardaContenidoActual), para que su respuesta las NOMBRE: UNA
  nota para todas las tools que escriben, que pone el filtro de salida
  (Lsp.Host). Unas 30 respuestas decian "Backup in __delphi-patch." sin el
  fichero, solo delphi_edit y delphi_textedit daban su ruta, y Hermes fue a
  la papelera unas 520 veces en tres semanas (R6 del revisor del paisaje del
  10-nov-2026). Por hilo, como los origenes de Lsp.Puertas: OlvidaOrigenes las
  vacia al empezar y al acabar la llamada. }
procedure OlvidaCopiasDeLaLlamada(AEnLlamada: Boolean);
{ ...las QUITA, con su marca y las carpetas que se crearon para ellas: las de
  una llamada que se DESHIZO entera (el rollback de un changeset). Son todas
  de esta llamada - una copia diaria que ya existia no se apunta (BackupFile)
  -, y lo que deshizo el rollback ya esta como estaba: dejarlas era anunciar
  como recuperables copias de algo que no paso (S1b, medido el 7-dic-2026:
  un lote [delete c.txt, edit que quita el end.] dejaba c.txt-NNN, su .by y
  la diaria de la unit, y SYS-045 las nombraba). Nunca lanza. }
procedure QuitaCopiasDeLaLlamada;
{ ...y la nota: las copias que siguen en el disco y que ATexto no nombra ya
  (el backup= de delphi_edit), enmascaradas como toda ruta que se ensena; ''
  si no queda ninguna. }
function NotaDeLasCopias(const ATexto: string): string;

{ Deja "<copia>.by" con el agente que la tiro; sin identidad, nada. }
procedure WriteOwnerMarker(const ATrash: string);
{ Lo que SALIO de la papelera (un move que restaura: delphi_move, o el move
  de un changeset que se confirmo) deja su marca de dueno sin nada que
  marcar: fuera. Solo la de cada origen que estaba EN la papelera y ya no
  esta. UNA: delphi_move la quitaba a mano y el changeset no, y su commit
  dejaba deleted\b.txt-NNN.by sola (S1a, medido el 7-dic-2026). Quien llama
  lo hace cuando el movimiento ya no se deshace: un rollback devuelve la copia
  y la copia necesita su marca. Nunca lanza. }
procedure SueltaMarcasDeLoRestaurado(const AOrigenes: TArray<string>);
{ El agente dueno de una copia, '' si no consta. }
function TrashOwner(const APath: string): string;
{ El agente dueno de lo que hay en APath dentro de la papelera: su marca, o
  la de la copia que lo CONTIENE - MoveToTrash marca la carpeta entera, no
  cada fichero de dentro, y otro agente purgaba lo de dentro de una copia
  ajena (V193 de la 1.23.1, medido). '' si nadie la marco. }
function DuenoEnLaPapelera(const APath: string): string;
{ La copia SELLADA que es APath o lo contiene, '' si no esta en una: la lee
  por su SITIO, la inversa del nombrador (TrashPathFor: <papelera>\<dia>\
  <cajon>\<copia>). La copia diaria (<papelera>\<dia>\<nombre>), la carpeta
  de un dia y la de un cajon no lo son. Toda copia sellada lleva la marca de
  quien la hizo (WriteOwnerMarker): una sin ella es de nadie que se sepa (K4
  del cierre de la 1.32.0). }
function CopiaSelladaDe(const APath: string): string;
{ ...y las que hay DEBAJO de APath, en todo su arbol: las de un dia o un
  cajon, y las de la papelera que una carpeta tirada entera llevaba dentro.
  No cruza enlaces. }
function CopiasSelladasBajo(const APath: string): TArray<string>;

implementation

uses
  Lsp.Busqueda,
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  Lsp.Puertas,      // EscribeTexto, LeeTexto: la marca de dueno por las puertas
  Lsp.Codificacion, // ekUtf8
  Lsp.Guard,        // las puertas de escribir, CrearCarpeta, EnPapelera, PurgeOldBackups
  Lsp.Casa,         // TrashDayDir, CarpetaDePapelera, MarcaDeDueno: las carpetas de la casa
  Lsp.Mascara,      // MaskDriveText: la copia que se ensena
  Lsp.Identidad,    // CurrentAgent: el dueno de una copia
  Lsp.NetDrives,    // SinBarraFinal
  Lsp.Rutas,        // RutaTrasladada: donde cae en la copia cada entrada del original
  Lsp.Json,         // TextoEnJson: como viaja la copia en una respuesta JSON
  Lsp.Texts;

threadvar
  // por hilo, como los origenes de Lsp.Puertas: el servidor HTTP atiende
  // varias llamadas a la vez, y fuera de una llamada no se apunta nada
  GCopias: TArray<string>;
  // el primer ancestro que existia de la carpeta de cada copia (uno por
  // copia, en el mismo orden): lo que se creo para ella, para quitarlo con
  // ella (QuitaCopiasDeLaLlamada)
  GAncestrosDeCopias: TArray<string>;
  GCopiasEnLlamada: Boolean;

procedure OlvidaCopiasDeLaLlamada(AEnLlamada: Boolean);
begin
  GCopias := nil;
  GAncestrosDeCopias := nil;
  GCopiasEnLlamada := AEnLlamada;
end;

procedure ApuntaCopia(const ACopia, AAncestro: string);
begin
  if not GCopiasEnLlamada or (ACopia = '') then
    Exit;
  for var C in GCopias do
    if SameFileName(C, ACopia) then
      Exit;
  GCopias := GCopias + [ACopia];
  GAncestrosDeCopias := GAncestrosDeCopias + [AAncestro];
end;

procedure QuitaCopiasDeLaLlamada;
begin
  // al reves de como se hicieron: la carpeta que creo la primera solo se
  // queda vacia cuando se van las de despues
  for var I := High(GCopias) downto 0 do
    QuitaCopiaDeSeguridad(GCopias[I], GAncestrosDeCopias[I]);
end;

procedure SueltaMarcasDeLoRestaurado(const AOrigenes: TArray<string>);
begin
  for var O in AOrigenes do
    if EnPapelera(O) and not (TFile.Exists(O) or TDirectory.Exists(O)) then
      QuitaMarcaDeDueno(O);
end;

function NotaDeLasCopias(const ATexto: string): string;
var
  Nombradas: string;
begin
  Result := '';
  Nombradas := '';
  for var C in GCopias do
  begin
    var Vista := MaskDriveText('', C);
    // la que ya nombra la respuesta (el backup= de delphi_edit y textedit) no
    // se repite; la que una escritura que no acabo quito (Coloca) no se nombra.
    // En una respuesta JSON (el "backup" de delphi_upload) va como la escribe el
    // JSON, con las barras dobladas: salia dos veces (revisor del paisaje de la 1.29.1).
    // El texto llega SIN enmascarar (Lsp.Host enmascara despues): la cruda, tambien
    // como la escribe el JSON - el "quarantined" de UPLOAD-011 salia otra vez en
    // SYS-045, como copia "tomada antes de escribir" (rondas de Hermes de la 1.31.1)
    if ATexto.Contains(Vista) or ATexto.Contains(TextoEnJson(Vista)) or
       ATexto.Contains(C) or ATexto.Contains(TextoEnJson(C)) or not TFile.Exists(C) then
      Continue;
    if Nombradas <> '' then
      Nombradas := Nombradas + ', ';
    Nombradas := Nombradas + Vista;
  end;
  if Nombradas <> '' then
    Result := MsgFmt(SN_COPIAS_DE_LA_LLAMADA_FMT, [Nombradas]);
end;

{ La copia diaria de APath en la carpeta de un dia: EL nombre, el que escribe
  CopiaDiariaDe (hoy) y lee UltimaCopiaDiariaDe (el dia mas reciente). }
function CopiaDiariaEn(const ACarpetaDelDia, APath: string): string;
begin
  Result := TPath.Combine(ACarpetaDelDia, TPath.GetFileName(APath));
end;

function CopiaDiariaDe(const APath: string): string;
begin
  // Esta copia NO lleva sello a proposito: es una por fichero y dia, la
  // version previa al primer cambio del dia. Pero la CARPETA la pone el
  // nombrador, como todas.
  Result := CopiaDiariaEn(TrashDayDir(APath, ''), APath);
end;

function UltimaCopiaDiariaDe(const APath: string): string;
var
  Dir: string;
  Dias: TArray<string>;
begin
  Result := '';
  Dir := CarpetaDePapelera(APath);
  if not TDirectory.Exists(Dir) then
    Exit;
  // los nombres de dia (yyyymmdd) ordenan como las fechas; por EL lister de la
  // puerta, que dice una papelera que Windows no deja listar en vez de darla
  // por vacia (GetDirectories, B2 del cierre de la 1.19.0)
  Dias := EntradasDeCarpeta(Dir);
  TArray.Sort<string>(Dias);
  for var I := High(Dias) downto 0 do
    if EsCarpetaDeDia(TPath.GetFileName(Dias[I])) and TFile.Exists(CopiaDiariaEn(Dias[I], APath)) then
      Exit(CopiaDiariaEn(Dias[I], APath));
end;

function CuandoSeHizoLaCopia(const ACopia: string; out AConHora: Boolean): TDateTime;
begin
  var Dia := DiaDeCarpeta(TPath.GetFileName(TPath.GetDirectoryName(ACopia)));
  Result := TFile.GetCreationTime(ACopia);
  AConHora := (Result <> TFile.GetLastWriteTime(ACopia)) and (Trunc(Result) = Trunc(Dia));
  if not AConHora then
    Result := Dia;
end;

{ LA pregunta de un destino de la papelera (la copia del dia, la de antes de
  sustituir): su carpeta y EL MISMO, por la puerta de escribir sobre la ruta REAL
  (un enlace plantado en su sitio lleva a donde apunte). BackupFile preguntaba solo
  por la carpeta y TrashPathFor por las dos (J1 de los revisores de la 1.33: medido,
  CopyFile no sigue un enlace colgante, pero uno a un fichero de fuera daba "ya
  existia" y la edicion seguia sin copia). }
function DestinoDePapeleraDenegado(const ADestino: string): string;
begin
  Result := EscrituraDenegada(TPath.GetDirectoryName(ADestino));
  if Result = '' then
    Result := EscrituraDenegada(ADestino);
end;

{ Makes the pre-edit copy (once per file per day). Returns a note. }
function BackupFile(const APath: string): string;
var
  Dir, DayDir, Dest, Motivo: string;
begin
  Dir := CarpetaDePapelera(APath);
  Dest := CopiaDiariaDe(APath);
  DayDir := TPath.GetDirectoryName(Dest);
  // Lo que DEVUELVE esta funcion es para ENSENARLO (el "copia=" del eco de
  // delphi_edit, la respuesta de delphi_upload), nunca para volver a abrir
  // el fichero: por eso la ruta sale enmascarada, desde el unico sitio que
  // la compone. delphi_edit esta EXENTO del filtro de salida -su eco es
  // contenido literal del disco-, y esto no es eco: es una ruta NUESTRA, y
  // salia con la letra REAL del servidor. Mismo fallo que el "CREADO" de
  // delphi_textedit, en otro emisor de la misma tool; se me escapo el
  // 2026-09-21 por buscar el identificador en vez del FORMATO, y lo canto
  // la propia tool al cortar un release.
  //
  // OJO A DONDE VA LA MASCARA: solo en lo que SALE. Enmascarar la variable
  // Dest antes de usarla deja el TFile.Exists y el TFile.Copy apuntando a
  // una unidad virtual que no existe en el disco - es decir, se carga la
  // copia de seguridad entera. Escrito aqui porque lo hice al primer
  // intento, el mismo dia.
  // La copia se escribe JUNTO al fichero: el fichero y su carpeta de copias
  // pasan la puerta, esta por la ruta REAL (un __delphi-patch que fuera un
  // junction llevaria la copia a donde apunte).
  // la MISMA pregunta que hara el escritor, con el +R incluido: si se va a
  // negar, que se niegue antes de dejar la copia diaria (decima revision)
  Motivo := SustitucionDenegada(APath);
  if Motivo = '' then
    Motivo := DestinoDePapeleraDenegado(Dest);
  // la copia es LEER el fichero (un enlace duro: GUARD-041). La segunda
  // barrera: quien edita ya lo leyo por la puerta de leer
  if Motivo = '' then
    Motivo := EnlaceDuroIlegible(APath);
  if Motivo <> '' then
    raise Exception.Create(Motivo);
  // la que ya existia la nombro la primera llamada del dia: no se repite
  // (test_docs_tokens T6: la segunda dice "ya existia" sin la ruta)
  if TFile.Exists(Dest) then
    Exit(MsgText(SF_EDIT_COPIA_YA_EXISTIA));
  // lo que se crea para ella, por si la llamada se deshace (QuitaCopiasDeLaLlamada)
  var Ancestro := PrimerAncestroQueExiste(DayDir);
  CrearCarpeta(DayDir);
  // "Existe?" y "copia" no son un solo gesto: dos escrituras del mismo fichero
  // a la vez pasaban las dos por el if y la segunda moria con "Cannot create
  // file ... already exists", RECHAZANDO una edicion perfectamente valida
  // (medido 2026-09-20: era la causa dominante de las ediciones perdidas). La
  // copia ya esta hecha por el otro y vale igual: es la version PREVIA al
  // primer cambio del dia, que es justo lo que promete.
  try
    TFile.Copy(APath, Dest);
  except
    on E: Exception do
      if TFile.Exists(Dest) then
        Exit(MsgText(SF_EDIT_COPIA_YA_EXISTIA))
      else
        raise;
  end;
  ApuntaCopia(Dest, Ancestro);
  PurgeOldBackups(Dir);
  Result := MaskDriveText('', Dest);
end;

function TrashStampedName(const AName: string): string;
begin
  Result := AName + '-' + FormatDateTime('hhnnsszzz', Now);
end;

function MascaraDeCopias(const AMascara: string): string;
begin
  Result := AMascara + '-*';
end;

function TrashPathFor(const APath, ACajon: string): string;
var
  Veto: string;
begin
  Result := TPath.Combine(TrashDayDir(APath, ACajon),
    TrashStampedName(TPath.GetFileName(SinBarraFinal(APath))));
  // Un nombre NUEVO siempre: el sello sale de Now, que avanza a golpes de
  // ~15 ms, y dos sustituciones del mismo fichero en el mismo golpe (to-binary
  // y enseguida to-text) tenian el mismo nombre: la copia no pisa y la segunda
  // operacion fallaba (la puerta 18 lo cazo; septima revision). Se espera al
  // sello siguiente: el formato no cambia y su lector (TrashOriginalName)
  // tampoco.
  var Espera := 0;
  while (TFile.Exists(Result) or TDirectory.Exists(Result)) and (Espera < 100) do
  begin
    Sleep(5);
    Inc(Espera);
    Result := TPath.Combine(TrashDayDir(APath, ACajon),
      TrashStampedName(TPath.GetFileName(SinBarraFinal(APath))));
  end;
  // La papelera es un DESTINO: por la puerta de escribir, sobre la ruta REAL.
  Veto := DestinoDePapeleraDenegado(Result);
  // ...y una copia que luego no se podria ni restaurar ni purgar no se hace
  if Veto = '' then
    Veto := CopiaQueNoSeAbriria(APath, Result);
  if Veto <> '' then
    raise Exception.Create(Veto);
end;

function CopiaQueNoSeAbriria(const APath, ACopia: string): string;
var
  Origen, Copia, Larga, Pedida: string;
  MideEntrada, MideEnlace: TVisitaRuta;
begin
  Origen := SinBarraFinal(APath);
  Copia := SinBarraFinal(ACopia);
  Larga := Copia;
  Pedida := Copia;
  if TDirectory.Exists(Origen) and not EsEnlace(Origen) then
  begin
    Pedida := PatronDeListar(Copia);
    MideEntrada :=
      procedure(const E: string)
      begin
        var D := RutaTrasladada(E, Origen, Copia);
        // si es carpeta se pregunta SOLO cuando podria ser la mas larga: es una
        // pregunta al disco por entrada, y por SMB 10.000 ficheros eran 2 s mas
        // (medido el 3-dic-2026 en N:, contra la 1.30.1)
        if Length(PatronDeListar(D)) <= Length(Pedida) then
          Exit;
        var P := D;
        if TDirectory.Exists(E) then
          P := PatronDeListar(D);
        if Length(P) > Length(Pedida) then
        begin
          Larga := D;
          Pedida := P;
        end;
      end;
    // un enlace viaja como enlace: no se lista, se mide su nombre
    MideEnlace :=
      procedure(const E: string)
      begin
        var D := RutaTrasladada(E, Origen, Copia);
        if Length(D) > Length(Pedida) then
        begin
          Larga := D;
          Pedida := D;
        end;
      end;
    // las ramas que no se dejan listar se saltan: su carpeta ya se midio al
    // listar la de arriba, y borrar no las listaba antes
    RecorreSinEnlaces(Origen, MideEntrada, MideEnlace);
  end;
  Result := '';
  if RutaQueWindowsNoAbre(Pedida) <> '' then
    Result := MsgFmt(SR_PAPELERA_COPIA_NO_SE_ABRE_FMT,
      [APath, Larga, Length(Pedida), RUTA_MAX_DE_WINDOWS]);
end;

procedure WriteOwnerMarker(const ATrash: string);
var
  Who: string;
begin
  Who := CurrentAgent;
  if Who = '' then
    Exit;
  try
    // por LA puerta de escribir, en UTF-8 (un agente ASCII da los mismos
    // bytes de siempre): en ASCII un nombre no ASCII salia con '?' y no
    // casaba con su dueno al purgar (P3-L1 de la 1.18.0); TrashOwner lo lee
    // con el detector
    EscribeTexto(MarcaDeDueno(ATrash), Who, ltJaula, ekUtf8);
  except
    // a missing marker just means "nobody's": never fatal
  end;
end;

function TrashOwner(const APath: string): string;
begin
  Result := '';
  try
    if TFile.Exists(MarcaDeDueno(APath)) then
      Result := LeeTexto(MarcaDeDueno(APath), [ltJaula]).Trim([' ', #9, #13, #10, #$FEFF]);
  except
    Result := '';
  end;
end;

function DuenoEnLaPapelera(const APath: string): string;
var
  A, Padre: string;
  EsLaCarpeta: Boolean;
begin
  Result := TrashOwner(APath);
  A := TPath.GetDirectoryName(SinBarraFinal(APath));
  // hacia arriba mientras se siga DENTRO de la papelera (la carpeta
  // __delphi-patch misma no es una copia de nadie)
  while (Result = '') and (A <> '') and EnPapelera(A, EsLaCarpeta) and not EsLaCarpeta do
  begin
    Result := TrashOwner(A);
    Padre := TPath.GetDirectoryName(A);
    if (Padre = '') or SameFileName(Padre, A) then
      Break;
    A := Padre;
  end;
end;

{ ACarpeta es la carpeta de un dia de una papelera (<papelera>\<yyyymmdd>). }
function EsDiaDePapelera(const ACarpeta: string): Boolean;
begin
  var C := SinBarraFinal(ACarpeta);
  Result := EsCarpetaDeDia(TPath.GetFileName(C)) and
    EsNombreDePapelera(TPath.GetFileName(TPath.GetDirectoryName(C)));
end;

function CopiaSelladaDe(const APath: string): string;
var
  A, Cajon: string;
begin
  Result := '';
  A := SinBarraFinal(APath);
  // hacia arriba: la primera que cuelga de un cajon (Cajon) que cuelga de un
  // dia. Sin parar en una papelera de dentro: la de una carpeta que se tiro
  // entera esta DENTRO de su copia sellada
  while A <> '' do
  begin
    Cajon := TPath.GetDirectoryName(A);
    if (Cajon = '') or SameFileName(Cajon, A) then
      Exit;
    if EsDiaDePapelera(TPath.GetDirectoryName(Cajon)) then
      Exit(A);
    A := Cajon;
  end;
end;

function CopiasSelladasBajo(const APath: string): TArray<string>;
var
  C: string;
  Copias: TArray<string>;
begin
  Result := nil;
  C := SinBarraFinal(APath);
  // un enlace: purgarlo quita el enlace, y lo de detras ni se lista
  if EsEnlace(C) then
    Exit;
  Copias := nil;
  // TODO el arbol, por el recorredor que nunca cruza un enlace (lo de detras
  // de uno no se purga): una carpeta tirada entera lleva su papelera DENTRO, y
  // lo de alli se purga con ella (I11 de test_identity, medido). Una copia
  // sellada cuelga de un cajon de un dia: su abuelo es el dia, el de la
  // diaria es la papelera y el de un cajon tambien. Nombres, sin disco
  RecorreSinEnlaces(C,
    procedure(const E: string)
    begin
      if not EsMarcaDeDueno(E) and
         EsDiaDePapelera(TPath.GetDirectoryName(TPath.GetDirectoryName(E))) then
        Copias := Copias + [E];
    end);
  Result := Copias;
end;

function GuardaContenidoActual(const APath, ACajon: string): string;
begin
  Result := '';
  if not TFile.Exists(APath) then
    Exit;
  // Quien guarda la copia va a PISAR o BORRAR el fichero entero: si tiene
  // el atributo de solo lectura, se dice aqui, antes de copiar nada. Es el
  // sitio de todos (upload, cuarentena, disenador, adb, escritorio,
  // package, changeset delete, restore): package decia "alguien lo tiene
  // abierto, reintenta" y dejaba copia (septima revision, medido)
  var Motivo := SoloLecturaDenegado(APath);
  if Motivo <> '' then
    raise Exception.Create(Motivo);
  // de un temporal no se restaura nada (la regla del borrado): su copia
  // dejaba una papelera DENTRO de la temporal (septima revision)
  if EnTemporal(APath) then
    Exit;
  // ...y la copia es LEER el fichero: un enlace duro con un nombre que la
  // sesion no lee no se copia, y sin copia no se pisa (medido el
  // 20-oct-2026: upload y el .res de styles build metian en la papelera los
  // bytes del fichero de fuera de las raices)
  Motivo := EnlaceDuroIlegible(APath);
  if Motivo <> '' then
    raise Exception.Create(Motivo);
  Result := TrashPathFor(APath, ACajon); // la puerta, o la negativa
  var Ancestro := PrimerAncestroQueExiste(TPath.GetDirectoryName(Result));
  CrearCarpeta(TPath.GetDirectoryName(Result));
  TFile.Copy(APath, Result);
  WriteOwnerMarker(Result);
  ApuntaCopia(Result, Ancestro); // la respuesta la nombra (R6)
end;

function TrashOriginalName(const AName: string): string;
var
  M: TMatch;
begin
  // hhnnsszzz = 9 digitos, y UNO: el que pone el nombrador. Se quitaban en
  // bucle (por las cadenas que dejaba restaurar DENTRO de la papelera) y un
  // fichero llamado lote-123456789 volvia como "lote" (J13 del revisor de la
  // 1.28, medido). Una cadena vuelve con el nombre que tenia al entrar.
  M := TRegEx.Match(AName, '^(.+)-\d{9}$');
  if M.Success then
    Result := M.Groups[1].Value
  else
    Result := '';
end;

end.
