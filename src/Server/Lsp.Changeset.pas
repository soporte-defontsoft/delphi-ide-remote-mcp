unit Lsp.Changeset;

{ Multi-file TRANSACTIONS over the safe-editing engine - the piece the
  single-file engine could not give: when one operation touches five files
  and the fifth fails, files one to four must not stay changed (today the
  project tools can only REPORT a partial change; measured origin:
  FILE-005, retired in 1.23). A changeset makes the whole batch land or none of it.

  Life cycle (delphi_changeset):

    begin                     -> id
    stage (edit/create/delete/move)   accumulates, touches NOTHING
    preview                   -> per-op resolution + a fingerprint (SHA-256)
                                 of every file the batch will touch
    commit                    -> fingerprints re-checked (a file changed since
                                 preview = the whole batch refused), byte
                                 snapshots taken of EVERY file, ops applied in
                                 order; ANY failure restores every snapshot
    rollback                  -> discard the staged batch (before commit)

  Invariants, enforced here and not by prompt:
    - every path vetted against the jail AT STAGE TIME (and again at commit);
    - nothing is written before preview has resolved every anchor;
    - snapshots of all touched files exist before the first byte changes;
    - commit refuses when a file moved under it (FILE_CHANGED, per file);
    - a failed apply restores what IT wrote and says which op failed; a file another
      process changed is left as it is and named (SYS-018), never put back over that
      work (F09 of the external audit of 1.35).

  State is in-memory: a changeset lives in THIS server process, expires after
  30 minutes without use, and at most 8 exist at once. Edits use the same
  contract as delphi_edit (old = ONE full line, unique; new = replacement). }

interface

uses
  System.JSON;

function ChangesetExecute(const ACommand, AId, AKind, APath, ADest,
  AOldLine, ANewText, AContent: string; AAtLine: Integer; AN: Integer = 0;
  const AFragment: string = ''): string;
type
  { Un form que un commit escribio, y su texto de antes del lote ('' si es
    nuevo): el lector lo juzga al volver y dice solo lo que el lote le trae }
  TFormEscrito = record
    Ruta, Antes: string;
  end;

{ Lo mismo, y en AFormsEscritos los forms (y los .style, V173f) que un commit
  aplicado escribio: quien llama les pide el juicio del LECTOR del IDE (a un
  .style, el de FMX: Lsp.TextEdit.NotaDeEstiloFmx) al volver, ya FUERA de
  los cerrojos (Lsp.JuicioDeForms.AvisosDelLector: un proceso de segundos que dentro
  paraba las escrituras de todos; DSGN-061 de la 1.20), con su texto de antes
  (los colores sin alfa que el lote trae, V154 de la 1.23.1). La tool lo usa;
  el rename va por ChangesetExecute: en un form solo escribe NOMBRES (la
  cabecera de la raiz y de los que lo incrustan, y los Form.X; 1.34), nada de
  lo que ese juicio mira, y el lint del commit los juzga igual (check-binding:
  DSGN-021/032, medido en vivo en D8 del cierre de la 1.34). }
function ChangesetExecuteYForms(const ACommand, AId, AKind, APath, ADest,
  AOldLine, ANewText, AContent: string; AAtLine: Integer;
  out AFormsEscritos: TArray<TFormEscrito>; AN: Integer = 0;
  const AFragment: string = ''; const AEol: string = ''): string;

{ Abre un changeset y devuelve su id ('' = ya hay demasiados abiertos). Es lo
  que hace command=begin, expuesto para que otro motor del servidor (el
  rename, desde 1.0.17) apile y confirme por AQUI, con las mismas huellas,
  copias y todo-o-nada, en vez de escribir ficheros por su cuenta. }
function ChangesetBegin: string;

{ "Hay demasiados changesets abiertos", con los numeros de verdad: lo dicen
  dos sitios (begin y el rename) y los numeros viven aqui. }
function MsgChangesetsLlenos: string;

type
  TBajoElCerrojo = reference to function: string;

{ AFunc bajo EL cerrojo de los changesets, para quien toma DESPUES el de
  escritura (EnterFileEdit) y apila filas en un changeset dentro: el orden de
  los dos es este, el del commit (ChangesetExecuteYForms). El renombrado de la
  raiz de un form los tomaba al reves, y con un changeset de otro agente a la
  vez se esperaban el uno al otro para siempre, y detras todas las escrituras
  del servidor (revisor de edicion de la 1.35, leido en los dos sitios). }
function ConElCerrojoDelChangeset(const AFunc: TBajoElCerrojo): string;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  System.DateUtils,
  System.SyncObjs,
  System.Generics.Collections,
  Lsp.Guard,
  Lsp.Patch,
  Lsp.TextEdit,
  Lsp.Texts,
  Lsp.TodoONada,
  Lsp.Casa, // FragmentoUnico: la cola del id, de un GUID
  Lsp.Mascara,
  Lsp.Rutas,
  Lsp.Mudanzas,
  Lsp.Pascal, // SinMayusculas: EL pliegue de lo que no es una ruta
  Lsp.ShaCache,
  Lsp.NetDrives,
  Lsp.DesignerBin,
  Lsp.Lineas,
  Lsp.Extensiones,
  Lsp.Papelera,
  Lsp.Deteccion,
  Lsp.Puertas,
  Lsp.JuicioDeForms,
  Lsp.EnCurso,
  Lsp.Codificacion, // BytesIguales: lo traido por un move, contra lo que se movio
  Lsp.Settings;     // PausaDePrueba: LA costura de las baterias de carreras

type
  TOpKind = (opEdit, opCreate, opDelete, opDeleteLine, opMove);

  TStagedOp = record
    Kind: TOpKind;
    Path: string;      // absolute, jail-vetted
    Dest: string;      // move
    OldLine: string;   // edit: the anchor line
    NewText: string;   // edit: replacement
    AtLine: Integer;   // edit: 1-based disambiguation, 0 = unset
    Content: string;   // create
  end;

  TChangeset = class
    Id: string;
    Ops: TList<TStagedOp>;
    Fingerprints: TDictionary<string, string>; // path -> sha256('' = absent)
    Previewed: Boolean;
    LastUsed: TDateTime;
    constructor Create(const AId: string);
    destructor Destroy; override;
  end;

var
  GLock: TCriticalSection;
  GSets: TObjectDictionary<string, TChangeset>;
  GSeq: Integer = 0;

const
  MAX_SETS = 8;
  TTL_MIN = 30;

function MsgChangesetsLlenos: string;
begin
  Result := MsgFmt(SR_CHANGESET_TOO_MANY_FMT, [MAX_SETS, TTL_MIN]);
end;

constructor TChangeset.Create(const AId: string);
begin
  inherited Create;
  Id := AId;
  Ops := TList<TStagedOp>.Create;
  Fingerprints := TDictionary<string, string>.Create;
  LastUsed := Now;
end;

destructor TChangeset.Destroy;
begin
  Ops.Free;
  Fingerprints.Free;
  inherited;
end;

{ LA huella de una ruta del lote, por LA de un contenido (Lsp.Puertas.HuellaDeOrigen; el sha de
  la casa, V84 de la 1.23.1): la de un fichero y la de la foto del commit (D03), del mismo escritor. }
function FingerprintBytes(const APath: string): string;
begin
  // SIN la cache de fichero de Lsp.ShaCache: esta huella es la que ve un cambio entre
  // preparar y confirmar, y la cache por (fecha, tamano) se tragaria uno del mismo
  // tamano en el mismo tic
  if not TFile.Exists(APath) then
    Exit(HuellaDeOrigen(False, nil));
  Result := HuellaDeOrigen(True, TFile.ReadAllBytes(APath));
end;

procedure Prune;
var
  K: string;
  Dead: TList<string>;
begin
  Dead := TList<string>.Create;
  try
    for K in GSets.Keys do
      if MinutesBetween(Now, GSets[K].LastUsed) > TTL_MIN then
        Dead.Add(K);
    for K in Dead do
      GSets.Remove(K);
  finally
    Dead.Free;
  end;
end;

{ Paths every op will read or write (dest included). }
function TouchedPaths(const C: TChangeset): TArray<string>;
var
  L: TList<string>;
  Op: TStagedOp;
begin
  L := TList<string>.Create;
  try
    for Op in C.Ops do
    begin
      if not L.Contains(Op.Path) then
        L.Add(Op.Path);
      if (Op.Kind = opMove) and not L.Contains(Op.Dest) then
        L.Add(Op.Dest);
    end;
    Result := L.ToArray;
  finally
    L.Free;
  end;
end;

{ La huella (FingerprintBytes) de cada ruta del lote (TouchedPaths), de una vez: lo que
  publica un preview que acaba entero (F01/F02 de la auditoria externa de la 1.35). }
function HuellasDelLote(const C: TChangeset): TArray<TPair<string, string>>;
begin
  Result := nil;
  for var P in TouchedPaths(C) do
    Result := Result + [TPair<string, string>.Create(P, FingerprintBytes(P))];
end;

{ Las rutas de AHuellas que HOY tienen otra huella (o no se dejan leer): lo que cambio
  mientras el preview miraba. }
function RutasQueCambiaron(const AHuellas: TArray<TPair<string, string>>): TArray<string>;
begin
  Result := nil;
  for var H in AHuellas do
    try
      if FingerprintBytes(H.Key) <> H.Value then
        Result := Result + [H.Key];
    except
      Result := Result + [H.Key];
    end;
end;

{ El lote tiene la huella de CADA una de sus rutas, y solo de ellas: el preview que las
  publico acabo entero (F01). }
function HuellasDeTodoElLote(const C: TChangeset): Boolean;
begin
  var Rutas := TouchedPaths(C);
  Result := C.Fingerprints.Count = Length(Rutas);
  if Result then
    for var P in Rutas do
      if not C.Fingerprints.ContainsKey(P) then
        Exit(False);
end;
{ Physical line count, '' when the file is gone (a delete op). }
{ The half of a changeset id that may be shown to anyone: everything before
  the random tail. Seeing it tells you a batch exists; it does not let you
  operate on it. }
function PublicId(const AId: string): string;
var
  P: Integer;
begin
  // la cola es lo que va tras el ULTIMO guion (la compone ChangesetBegin con
  // FragmentoUnico, que no lleva guiones): se tapa siempre, mida lo que mida.
  // Miraba que midiera 8, la longitud de hoy de FragmentoUnico, y si crecia
  // status ensenaba el id entero, la capacidad (WHEN SEEN de F1 de la 1.29)
  P := AId.LastIndexOf('-');
  if P > 0 then
    Result := Copy(AId, 1, P) + '...'
  else
    Result := '...';
end;

{ Las lineas de un fichero como las cuenta delphi_read; ninguna si no esta, ni
  si es un binario (ABinario): delphi_read no numera uno (LooksBinaryBytes, la
  regla de Lsp.Patch y de delphi_textedit), y el informe contaba "-2133 lines"
  de un .res borrado (Haiku, 7-dic-2026) }
function LineasDeFichero(const APath: string; out ABinario: Boolean): TArray<string>;
var
  Enc: string;
begin
  ABinario := False;
  if not TFile.Exists(APath) then
    Exit(nil);
  // UNA lectura por la puerta de la jaula (LeeBytes, la de PatchLoadText), y
  // su texto de esos MISMOS bytes (TextoDeBytes, el decodificador de la puerta)
  var B := LeeBytes(APath, [ltJaula]);
  ABinario := LooksBinaryBytes(B);
  if ABinario then
    Exit(nil);
  Result := LineasDelTexto(TextoDeBytes(B, EsRutaDeDesigner(APath), Enc));
end;

const
  { el nombre de cada kind, UNA vez: lo escribe KindName y lo lee KindDeNombre,
    su inversa. El lector estaba a mano, con un alias 'deleteline' que ni la
    descripcion ni el mensaje de la negativa decian (WHEN SEEN de F1, 1.29) }
  NOMBRES_DE_KIND: array [TOpKind] of string = ('edit', 'create', 'delete', 'delete-line', 'move');

function KindName(K: TOpKind): string;
begin
  Result := NOMBRES_DE_KIND[K];
end;

function KindDeNombre(const ANombre: string; out AKind: TOpKind): Boolean;
begin
  for var K := Low(TOpKind) to High(TOpKind) do
    if NOMBRES_DE_KIND[K] = ANombre then
    begin
      AKind := K;
      Exit(True);
    end;
  Result := False;
end;


{ Como resuelve un ancla el motor que la va a aplicar (la misma pregunta,
  Lsp.Patch.LineasDondeCasaElAncla, y la misma eleccion, LineaDelAncla): ''
  y la linea (1-based) si es una; si no, LA negativa de delphi_edit, con la
  pista o las lineas (era 'NOT FOUND' o 'AMBIGUOUS': forma 1 de la 1.26). El
  preview preguntaba con OTRA regla (exacta en una funcion, recortada en la
  otra) y decia limpio lo que el commit deshacia (octava revision). }
function ResuelveAncla(const AText, ALine: string; AAtLine: Integer;
  const AFichero: string; out ALinea: Integer): string;
var
  Lineas: TArray<string>;
  Idx: Integer;
begin
  ALinea := 0;
  Lineas := LineasDelTexto(AText);
  Result := LineaDelAncla(Lineas, LineasDondeCasaElAncla(Lineas, ALine), ALine, AAtLine,
    AFichero, Idx);
  if Result = '' then
    ALinea := Idx + 1;
end;

{ Whether APath will be there when its turn comes, GIVEN the ops already
  staged. `stage` used to ask the disk, which made the most natural sequence
  of all impossible: delete a unit and create it again in the same batch was
  refused ("ya existe") because the delete had not run yet. A changeset is a
  PLAN, so the plan is what decides; the disk is only its starting point. }
function WillExist(C: TChangeset; const APath: string): Boolean;
var
  Op: TStagedOp;
begin
  Result := TFile.Exists(APath);
  for Op in C.Ops do
  begin
    if SameFileName(Op.Path, APath) then
      case Op.Kind of
        opCreate: Result := True;
        opDelete, opMove: Result := False;
      end;
    if (Op.Kind = opMove) and SameFileName(Op.Dest, APath) then
      Result := True;
  end;
end;

{ El destino de un move que ya ocupa OTRO fichero segun el plan: el mismo con otras
  mayusculas no choca, se renombra, como en delphi_move (MismaEntrada; revisor del
  paisaje de la 1.30). La pregunta del stage y la del preview: estaba dos veces }
function DestinoDelMoveOcupado(C: TChangeset; const AOrigen, ADestino: string): Boolean;
begin
  Result := WillExist(C, ADestino) and not MismaEntrada(AOrigen, ADestino);
end;

{ Donde esta HOY en el disco el fichero que la operacion AIndice va a tocar en
  APath: si un move anterior del lote lo trae de otro sitio, su origen (y el
  origen del origen); '' si nada en el disco lo tiene todavia (lo estrena un
  create del lote). El inverso de WillExist, para ENSAYAR contra el contenido
  real - y su +R, que viaja con el (decima revision). }
function RutaHoy(C: TChangeset; AIndice: Integer; const APath: string): string;
var
  J: Integer;
begin
  Result := APath;
  for J := AIndice - 1 downto 0 do
  begin
    if (C.Ops[J].Kind = opMove) and SameFileName(C.Ops[J].Dest, Result) then
      Result := C.Ops[J].Path
    else if (C.Ops[J].Kind = opCreate) and SameFileName(C.Ops[J].Path, Result) then
      Exit('');
  end;
  if not TFile.Exists(Result) then
    Result := '';
end;

{ Lo que niega un delete-line en la linea que nombra, de las lineas de su
  fichero (como delphi_read): una que no existe, una que no es la de old -
  citada (CitaDeLinea), que el agente la copia: iba entre comillas, a mano, y
  en el JSON del preview salia enmascarada (V70) - o, sin old, una que no esta
  en blanco. '' si se puede borrar. LA regla del commit y del preview, que la
  tenian escrita cada uno }
function DeleteLineDenegado(const ALs: TArray<string>; const Op: TStagedOp): string;
begin
  if (Op.AtLine < 1) or (Op.AtLine > Length(ALs)) then
    Exit(MsgFmt(SF_CHSET_LINEA_NO_EXISTE_FMT,
      [Op.AtLine, TPath.GetFileName(Op.Path), Length(ALs)]));
  // la linea de un delete-line es la de old, por la regla de los motores
  // (LineaEsLaDelAncla): se comparaba exacta (octava revision)
  if Op.OldLine <> '' then
  begin
    if not LineaEsLaDelAncla(ALs[Op.AtLine - 1], Op.OldLine) then
      Exit(MsgFmt(SF_CHSET_LINEA_NO_ESPERADA_FMT,
        [Op.AtLine, CitaDeLinea(Op.AtLine, ALs[Op.AtLine - 1])]));
    Exit('');
  end;
  // sin old, solo una linea EN BLANCO: LA regla de delphi_edit y
  // delphi_textedit (P3-L9; revisor de la noche, M-4: aqui se borraba
  // cualquiera, y nacio para las lineas en blanco)
  Result := LineaEnBlancoDenegada(ALs, Length(ALs), Op.AtLine, TPath.GetFileName(Op.Path));
end;

{ ApplyOne y, en AAvisos (uno por linea), los avisos del motor que la edicion
  dio (los *** de la auditoria: estructura, acentos, una llave dentro de un
  comentario...) y los de llaves del fuente que crea: el commit los descartaba
  con el resultado y no llegaban al agente (revisor de la noche del 10-oct,
  M-6: EDIT-091 desde un changeset salia COMPLETE sin aviso). En ACopia, la
  copia de lo que se lleva un delete: la nota de lo que aun apunta a el (V19). }
function ApplyOneConAvisos(const Op: TStagedOp; out AError, AAvisos, ACopia: string;
  AEnsayo: Boolean = False): Boolean;
var
  A: TPatchArgs;
  T: TTextEditArgs;
  R, Enc: string;
begin
  AError := '';
  AAvisos := '';
  ACopia := '';
  Result := False;
  // La puerta OTRA VEZ al aplicar, para cada operacion: entre stage y
  // commit pasan hasta 30 minutos, y un camino puede haber cambiado (un
  // junction nuevo, las raices). Solo las ediciones lo volvian a mirar
  // (auditoria 25-sep-2026). Se repite lo que DEPENDE DEL DISCO (la jaula sobre
  // la ruta real, la carpeta real de una entrada); lo que se juzga por el TEXTO
  // de la ruta (las carpetas muertas, la ruta larga: WriteTargetDenied al
  // apilar) no cambia entre apilar y aplicar, y no se repite (H3 de Fable).
  // borrar y mover quitan o ponen una ENTRADA: la carpeta real que la contiene
  // (EntradaDenegada); la ruta real del fichero sola dejaba pasar un enlace de
  // vuelta dentro en una carpeta que es una union afuera, y TFile.Delete/Move
  // operaban en la de fuera (revisor 4.8 de la 1.18.0, M2)
  // ...y un borrado, por LA puerta del borrado, la de delphi_delete (S1c)
  if Op.Kind = opDelete then
  begin
    AError := PuertaDelBorrado(Op.Path);
    // ...y la copia que hara en la papelera, tambien al ENSAYAR: una que luego no
    // se podria ni restaurar ni purgar (GUARD-047) la decia el commit con el
    // preview limpio (S1e del cierre de la 1.32.0). TrashPathFor solo compone y
    // juzga, no crea nada; lo que no esta lo dice el borrado
    if (AError = '') and (TFile.Exists(Op.Path) or TDirectory.Exists(Op.Path)) then
      try
        TrashPathFor(Op.Path, CAJON_BORRADOS);
      except
        on E: Exception do
          AError := E.Message;
      end;
  end
  else if Op.Kind = opMove then
    AError := EntradaDenegada(Op.Path)
  else
    AError := EscrituraDenegada(Op.Path);
  if (AError = '') and (Op.Kind = opMove) then
    AError := EntradaDenegada(Op.Dest);
  // ...y LA regla del move, la de delphi_move (MovidoDenegado: los lugares
  // protegidos y la misma unidad REAL): el changeset movia entre volumenes
  // copiando y borrando (revisor del paisaje de la 1.27, medido)
  if (AError = '') and (Op.Kind = opMove) then
    AError := MovidoDenegado(Op.Path, Op.Dest);
  if AError <> '' then
    Exit;
  // ENSAYO (el preview): solo edit y create tienen un motor que ensayar
  if AEnsayo and not (Op.Kind in [opEdit, opCreate]) then
    Exit(True);
  case Op.Kind of
    opEdit:
      begin
        // Delphi sources go through the pascal engine; anything else through
        // the plain-text one - a transaction that could not touch a .md or a
        // .json next to the code would be half a transaction (field
        // 2026-08-24).
        if EsDelMotorPascal(Op.Path) then
        begin
          // old y new con el significado de las tools (SignificadoDeOldNew), no
          // puestos a mano (B4 del revisor del paisaje de la 1.28); y el record
          // a cero por Default, que no pisa strings (B11)
          A := Default(TPatchArgs);
          A.Path := Op.Path;
          A.OldLine := Op.OldLine;
          A.NewText := Op.NewText;
          SignificadoDeOldNew(Op.OldLine, Op.NewText, A.HasOld, A.HasNew);
          A.AtLine := Op.AtLine;
          A.Ensayo := AEnsayo;
          R := ExecutePatch(A);
        end
        else
        begin
          T := Default(TTextEditArgs);
          T.Path := Op.Path;
          T.OldLine := Op.OldLine;
          T.NewText := Op.NewText;
          SignificadoDeOldNew(Op.OldLine, Op.NewText, T.HasOld, T.HasNew);
          T.AtLine := Op.AtLine;
          T.Ensayo := AEnsayo;
          R := ExecuteTextEdit(T);
        end;
        Result := not EsFallo(R);
        if not Result then
          AError := R
        else
          // EL lector de los avisos de una respuesta, con lo que llevan debajo
          // (el juicio de un form no va aqui: lo hace el commit una vez por
          // form, al final, H6)
          for var LA in AvisosDelMotor(R) do
            AnadeLinea(AAvisos, LA);
      end;
    opCreate:
      begin
        // la codificacion en que nace, la de todo el que crea (Lsp.Deteccion.
        // EncDeFicheroNuevo, A21): aqui un .dproj nacia SIN BOM
        Enc := EncDeFicheroNuevo(Op.Path);
        // un form nuevo, en una codificacion que EL parser del IDE lea, la
        // misma regla que delphi_create (Lsp.JuicioDeForms.EncDeFormNuevo; el create
        // de un changeset la saltaba: revisor 3 de la noche, M-3); si no lo
        // lee en ninguna, el commit deshace el lote (NegativaDelParser, sobre
        // lo que quedo: B3 de la 1.28), como delphi_create no lo escribe
        var ErrForm: string;
        var LinForm: Integer;
        var CitaForm: string;
        Enc := EncDeFormNuevo(Op.Path, Op.Content, Enc, ErrForm, LinForm, CitaForm);
        // el ENSAYO codifica el contenido y pregunta la puerta sin escribir ni
        // crear carpetas (decima revision). Si el fichero existe lo decide el
        // PLAN (PlanConflict): en el disco puede seguir hasta que corra el
        // delete anterior del mismo lote
        if AEnsayo then
        begin
          try
            PatchSaveText(Op.Path, Op.Content, Enc, True, True);
          except
            on E: Exception do
            begin
              AError := E.Message;
              Exit;
            end;
          end;
          Exit(True);
        end;
        if TFile.Exists(Op.Path) then
        begin
          AError := MsgFmt(SF_CHSET_YA_EXISTE_FMT, [Op.Path]);
          Exit;
        end;
        CrearCarpeta(TPath.GetDirectoryName(Op.Path));
        PatchSaveText(Op.Path, Op.Content, Enc, False, True);
        Result := True;
        // un fuente entero: las llaves, como las dice delphi_create (EDIT-091)
        AAvisos := ConAvisosDeLlaves('', Op.Path, Op.Content).Trim([#10, #13, ' ']);
        // (lo que diga el parser del IDE del form creado lo dice el commit al
        // juzgar lo escrito, una vez por form - H6; aqui salia DSGN-123 y luego
        // otra vez, W6 del revisor de cierre. ErrForm solo decide la codificacion)
      end;
    opDelete:
      begin
        if not TFile.Exists(Op.Path) then
        begin
          AError := MsgFmt(SF_CHSET_NO_EXISTE_FMT, [Op.Path]);
          Exit;
        end;
        // La foto deshace si el commit falla; si SALE BIEN, el fichero se iba
        // sin copia mientras la respuesta decia que las copias de siempre en
        // __delphi-patch seguian ahi (quinta revision, medido): la copia de
        // antes de tocarlo, como toda tool que escribe
        // la copia del contenido ACTUAL, sellada: la diaria (BackupFile) es
        // la de la primera version del dia y lo de despues se perdia (sexta revision)
        // el atributo de solo lectura se dice antes, como en toda escritura
        // (salia SYS-028 del TFile.Delete; septima revision)
        AError := SoloLecturaDenegado(Op.Path);
        if AError <> '' then
          Exit;
        ACopia := GuardaContenidoActual(Op.Path, CAJON_BORRADOS);
        // ...y no se borra lo que la llamada no conoce: si otro lo guardo desde la foto del commit
        // (antes o despues de la copia), el borrado se llevaria su trabajo (K02 de la auditoria
        // diferencial de la 1.36.2; la pregunta del escritor, Lsp.Puertas.CambioDesdeLoConocido)
        AError := CambioDesdeLoConocido(Op.Path);
        if AError <> '' then
          Exit;
        TFile.Delete(Op.Path);
        // lo que el deshacer puede dar por suyo (Lsp.Puertas.LoDejadoPorLaLlamada)
        ApuntaQuitadoEnLaLlamada(Op.Path);
        Result := True;
      end;
    opDeleteLine:
      begin
        if not TFile.Exists(Op.Path) then
        begin
          AError := MsgFmt(SF_CHSET_NO_EXISTE_FMT, [Op.Path]);
          Exit;
        end;
        // las lineas como delphi_read (sin la fantasma del salto final, y un CR
        // suelto es salto): atline=4 en un fichero de 3 se aceptaba y solo
        // quitaba el salto final, con COMMIT COMPLETE (septima revision)
        var Txt := PatchLoadText(Op.Path, Enc);
        var Eol := SaltoDominante(Txt);
        var Ls := LineasDelTexto(Txt);
        AError := DeleteLineDenegado(Ls, Op);
        if AError <> '' then
          Exit;
        // la linea se va con su salto y las demas con el suyo (el compositor
        // de todos, CambiaLineasEnSuTexto; unidas al dominante, un fichero
        // mixto salia entero a ese salto: 1.18.2). El salto final, el que tenia
        var Nuevo := CambiaLineasEnSuTexto(Txt, Op.AtLine - 1, 1, nil, Eol);
        PatchSaveText(Op.Path, Nuevo, Enc);
        Result := True;
      end;
    opMove:
      begin
        if not TFile.Exists(Op.Path) then
        begin
          AError := MsgFmt(SF_CHSET_NO_EXISTE_FMT, [Op.Path]);
          Exit;
        end;
        // el mismo fichero con otras mayusculas es un RENOMBRADO, como en delphi_move
        // (MismaEntrada, punto 4 de Fable): se negaba (revisor del paisaje de la 1.30)
        if TFile.Exists(Op.Dest) and not MismaEntrada(Op.Path, Op.Dest) then
        begin
          AError := MsgFmt(SF_CHSET_DESTINO_YA_EXISTE_FMT, [Op.Dest]);
          Exit;
        end;
        CrearCarpeta(TPath.GetDirectoryName(Op.Dest));
        // lo que se va a mover, leido ANTES del renombre (por LA puerta de leer): lo unico
        // que el deshacer podra dar por suyo en el destino. Sin leerlo, no se apunta
        var Movido: TArray<Byte>;
        var MovidoLeido := False;
        try
          Movido := LeeBytes(Op.Path, [ltJaula]);
          MovidoLeido := True;
        except
        end;
        // ...y el origen no se mueve si no es el que la llamada conoce: lo que otro guardo en el
        // desde la foto se apuntaria como traido y el deshacer lo dejaria fuera de los dos sitios
        // (K01 de la auditoria diferencial de la 1.36.2; la pregunta del escritor)
        AError := CambioDesdeLoConocido(Op.Path);
        if AError <> '' then
          Exit;
        // un renombre que nunca copia (TFile.Move copia entre volumenes)
        var Codigo: Cardinal;
        if not RenombraConReintentos(Op.Path, Op.Dest, 0, Codigo) then
        begin
          AError := MotivoDeRenombre(Op.Path, Codigo);
          Exit;
        end;
        PausaDePrueba('changeset-move-traido');
        // lo que el deshacer puede dar por suyo (Lsp.Puertas.LoDejadoPorLaLlamada): el
        // origen, quitado; el destino, con lo que se movio. Se apuntaba RELEYENDO el
        // destino: lo que otro guardaba en el entre el renombre y esa lectura pasaba por
        // traido, y el deshacer lo BORRABA contestando "ALL the files are back" (D02 de la
        // auditoria diferencial de la 1.36.0, medido). Ahora lo movido, y solo si el
        // destino sigue siendo eso; si no (o no se deja leer), sin apuntar: el deshacer no
        // lo da por suyo y lo dice en vez de tocarlo
        ApuntaQuitadoEnLaLlamada(Op.Path);
        try
          // (traido, no escrito: lo traido es otro origen de codificacion; por LA puerta de leer)
          if MovidoLeido and BytesIguales(LeeBytes(Op.Dest, [ltJaula]), Movido) then
            ApuntaTraidoEnLaLlamada(Op.Dest, Movido);
        except
        end;
        Result := True;
      end;
  end;
end;

function ApplyOne(const Op: TStagedOp; out AError: string; AEnsayo: Boolean = False): Boolean;
var
  Avisos, Copia: string;
begin
  Result := ApplyOneConAvisos(Op, AError, Avisos, Copia, AEnsayo);
end;

{ Walks the staged operations in order, keeping the virtual state in mind,
  and returns the first contradiction ('' when the plan still holds). }
function PlanConflict(C: TChangeset): string;
var
  I: Integer;
  Op: TStagedOp;
  Sub: TChangeset;

  { La carpeta de un fichero nuevo no puede ser un FICHERO (existente o
    creado antes en la tanda): el preview lo daba por bueno y el commit
    reventaba con el texto del sistema (segunda revision, 27-sep-2026).
    Devuelve la ruta que estorba, o ''. }
  function PadreFichero(const APath: string): string;
  begin
    Result := '';
    for var D in Ancestros(TPath.GetDirectoryName(APath)) do
      if WillExist(Sub, D) then
        Exit(D);
  end;
begin
  Result := '';
  Sub := TChangeset.Create('probe');
  try
    for I := 0 to C.Ops.Count - 1 do
    begin
      Op := C.Ops[I];
      // Una CARPETA donde la operacion pide un fichero: el preview la daba por
      // buena y el commit reventaba con otro motivo (tercera revision)
      Result := CarpetaEnVezDeFichero(Op.Path);
      if (Result = '') and (Op.Kind = opMove) then
        Result := CarpetaEnVezDeFichero(Op.Dest);
      if Result <> '' then
        Exit;
      case Op.Kind of
        opCreate:
          begin
            if WillExist(Sub, Op.Path) then
              Exit(MsgFmt(SR_CHANGESET_VIRT_EXISTS_FMT, [Op.Path]));
            if PadreFichero(Op.Path) <> '' then
              Exit(MsgFmt(SR_CHANGESET_PADRE_FICHERO_FMT, [Op.Path, PadreFichero(Op.Path)]));
          end;
        opEdit, opDeleteLine, opDelete:
          if not WillExist(Sub, Op.Path) then
            Exit(MsgFmt(SR_CHANGESET_VIRT_MISSING_FMT, [Op.Path]));
        opMove:
          begin
            if not WillExist(Sub, Op.Path) then
              Exit(MsgFmt(SR_CHANGESET_VIRT_MISSING_FMT, [Op.Path]));
            if DestinoDelMoveOcupado(Sub, Op.Path, Op.Dest) then
              Exit(MsgFmt(SR_CHANGESET_VIRT_DEST_FMT, [Op.Dest]));
            if PadreFichero(Op.Dest) <> '' then
              Exit(MsgFmt(SR_CHANGESET_PADRE_FICHERO_FMT, [Op.Dest, PadreFichero(Op.Dest)]));
          end;
      end;
      Sub.Ops.Add(Op);
    end;
  finally
    Sub.Free;
  end;
end;

function ConElCerrojoDelChangeset(const AFunc: TBajoElCerrojo): string;
begin
  GLock.Enter;
  try
    Result := AFunc();
  finally
    GLock.Leave;
  end;
end;

function ChangesetBegin: string;
begin
  GLock.Enter;
  try
    Prune;
    if GSets.Count >= MAX_SETS then
      Exit('');
    Inc(GSeq); // Now has ~16 ms granularity: two begins can share it
    // The id is also the CAPABILITY. Nothing bound a changeset to whoever
    // opened it, and `status` printed every open id: anybody holding the
    // token could commit or roll back somebody else's half-built batch
    // (found 2026-08-25 while auditing through MCP). So the id gets a
    // random tail, and status shows only the part before it - enough to
    // see that a batch exists and how big it is, not enough to touch it.
    // La cola, de EL trozo unico de la casa (FragmentoUnico: un GUID de
    // Windows), en mayusculas como era: con Random (un LCG de 32 bits) un id
    // visto daba el estado y los siguientes (medido el 23-oct-2026: el
    // siguiente de otra sesion, acertado; P4 de la revision de Opus 5.5)
    Result := FormatDateTime('hhnnss', Now) + '-' + IntToStr(GSeq) + '-' +
      UpperCase(FragmentoUnico);
    GSets.Add(Result, TChangeset.Create(Result));
  finally
    GLock.Leave;
  end;
end;

{ El texto de APath en la foto del lote, como estaba ANTES de el ('' si no
  estaba): lo que el lote trae a un form se juzga contra el (V143, V154) }
function TextoDeLaFoto(AFoto: TFotoDeFicheros; const APath: string): string;
var
  EncA: string;
begin
  Result := '';
  if AFoto.Antes(APath) <> nil then
    Result := TextoDeBytes(AFoto.Antes(APath), True, EncA);
end;

function ChangesetExecute(const ACommand, AId, AKind, APath, ADest,
  AOldLine, ANewText, AContent: string; AAtLine: Integer; AN: Integer;
  const AFragment: string): string;
var
  Forms: TArray<TFormEscrito>;
begin
  Result := ChangesetExecuteYForms(ACommand, AId, AKind, APath, ADest, AOldLine, ANewText,
    AContent, AAtLine, Forms, AN, AFragment);
end;

function ChangesetExecuteYForms(const ACommand, AId, AKind, APath, ADest,
  AOldLine, ANewText, AContent: string; AAtLine: Integer;
  out AFormsEscritos: TArray<TFormEscrito>; AN: Integer;
  const AFragment: string; const AEol: string): string;
var
  Cmd, Id, Denied, EncName, Text, Err: string;
  C: TChangeset;
  Op: TStagedOp;
  Ret, Obj: TJSONObject;
  Arr: TJSONArray;
  P: string;
  N, I: Integer;
  Foto: TFotoDeFicheros;
  Changed: TList<string>;
  Applied: Boolean;
  OpCount, FileCount, Before, After: Integer;
  Deltas2: TDictionary<string, Integer>;  // el cambio de lineas de cada fichero, para el informe
  SinLineas: TDictionary<string, Boolean>;  // los binarios del lote: el informe no les cuenta lineas
  Audit: TStringBuilder;
  Seen: TStringList;
  AuditText: string;
begin
  AFormsEscritos := [];
  Cmd := SinMayusculas(ACommand.Trim);
  GLock.Enter;
  try
    Prune;

    if Cmd = 'begin' then
    begin
      Id := ChangesetBegin;
      if Id = '' then
        Exit(MsgChangesetsLlenos);
      Exit(MsgFmt(SN_CHANGESET_BEGUN_FMT, [Id]));
    end;

    if Cmd = 'status' then
    begin
      Ret := TJSONObject.Create;
      try
        Arr := TJSONArray.Create;
        Ret.AddPair('changesets', Arr);
        for Id in GSets.Keys do
        begin
          Obj := TJSONObject.Create;
          Arr.AddElement(Obj);
          Obj.AddPair('id', PublicId(Id));
          Obj.AddPair('ops', TJSONNumber.Create(GSets[Id].Ops.Count));
          Obj.AddPair('previewed', TJSONBool.Create(GSets[Id].Previewed));
        end;
        Ret.AddPair('note', MsgText(SN_CHANGESET_STATUS_NOTE));
        Exit(Ret.ToJSON);
      finally
        Ret.Free;
      end;
    end;

    // el COMANDO antes que el id: {} o un comando mal escrito contestaban
    // "ese changeset no existe" (segunda revision, 27-sep-2026)
    if not MatchStr(Cmd, ['stage', 'unstage', 'undo', 'preview', 'commit', 'rollback']) then
      Exit(MsgText(SR_CHANGESET_CMD));
    Id := AId.Trim;
    if Id = '' then
      Exit(MsgText(SR_CHANGESET_NEED_ID));
    if not GSets.TryGetValue(Id, C) then
      Exit(MsgFmt(SR_CHANGESET_UNKNOWN_FMT, [TTL_MIN]));
    C.LastUsed := Now;

    if Cmd = 'rollback' then
    begin
      GSets.Remove(Id);
      Exit(MsgText(SN_CHANGESET_DISCARDED));
    end;

    if Cmd = 'stage' then
    begin
      C.Previewed := False; // a new op invalidates any previous preview
      Op := Default(TStagedOp);
      if not KindDeNombre(AKind, Op.Kind) then
        Exit(MsgText(SR_CHANGESET_KIND));
      // lo que no es de este kind se dice, no se ignora - por la regla de
      // todas las tools de varios modos (Lsp.Guard.ParametroQueNoVa): era
      // una copia propia que no decia lo que el kind toma (octava revision).
      // delete-line toma old: lo compara con su linea. path, el de todos, va
      // en la lista de cada uno: se pegaba delante de la lista ya compuesta y
      // el delete, sin otros, decia "takes path no parameters" (Hermes,
      // dirigido 1.29b)
      var SuyosK, VaConK: string;
      var SobraK := ParametroQueNoVa(KindName(Op.Kind), [
          NOMBRES_DE_KIND[opEdit], 'path old new fragment atline',
          NOMBRES_DE_KIND[opCreate], 'path content eol',
          NOMBRES_DE_KIND[opDelete], 'path',
          NOMBRES_DE_KIND[opDeleteLine], 'path atline old',
          NOMBRES_DE_KIND[opMove], 'path dest'],
        ['content', AContent, '', 'eol', AEol, '', 'old', AOldLine, '', 'new', ANewText, '',
         'fragment', AFragment, '', 'dest', ADest, '',
         'atline', IfThen(AAtLine > 0, IntToStr(AAtLine)), ''], SuyosK, VaConK);
      if SobraK <> '' then
        Exit(MsgFmt(SR_CHANGESET_NO_ES_DE_KIND_FMT, [SobraK, AKind, AKind,
          SuyosK]) + VaConK);
      if APath.Trim = '' then
        Exit(MsgText(SR_CHANGESET_NEED_PATH));
      // Lo que se escribe o se borra, por la puerta de DESTINO (jaula +
      // carpetas muertas), como delphi_edit y delphi_move; el ORIGEN de un
      // move puede salir de una de ellas (restaurar), como en delphi_move.
      if Op.Kind = opMove then
        Denied := PathDenied(APath)
      else
        Denied := WriteTargetDenied(APath);
      // ...y lo que se QUITA o se mueve, por la carpeta real que lo contiene,
      // como lo juzgara el commit (EntradaDenegada; revisor 4.8 de la 1.18.0)
      // (un borrado, por LA puerta del borrado: la de delphi_delete, S1c)
      if (Denied = '') and (Op.Kind = opDelete) then
        Denied := PuertaDelBorrado(APath)
      else if (Denied = '') and (Op.Kind = opMove) then
        Denied := EntradaDenegada(APath);
      if Denied <> '' then
        Exit(Denied);
      // un fichero con separador final nombra una CARPETA (GUARD-025), y una
      // carpeta en su sitio no es un fichero: se dice al apilar, no en el
      // preview (octava revision)
      if Op.Kind in [opEdit, opCreate, opDelete, opDeleteLine] then
      begin
        Denied := CarpetaEnVezDeFichero(APath);
        if Denied <> '' then
          Exit(Denied);
      end;
      Op.Path := TPath.GetFullPath(APath);
      // What the commit is going to refuse, refuse now. A .dproj staged
      // happily, previewed "clean" and then blew up at commit, taking the
      // three good operations of the batch down with it (measured
      // 2026-08-25): a preview that says clean about something the commit
      // will reject is a preview that lies. Lo que niega es EL predicado del
      // escritor (EsRutaDeProyecto): aqui habia otra lista, con el .dpk, que es
      // un fuente y delphi_edit escribe (medido el 18-oct-2026: CHSET-018 decia
      // que el commit lo habria negado)
      // ...y lo que escribe TEXTO -editar, quitar una linea, crear- un proyecto
      // no, por EL juez de las tres puertas; borrarlo o moverlo si, como el
      // operador (C4 del cierre de la 1.26: un create de un .dproj se escribia)
      if Op.Kind in [opEdit, opDeleteLine, opCreate] then
      begin
        Denied := ProyectoDenegado(Op.Path);
        if Denied <> '' then
          Exit(Denied);
      end;
      case Op.Kind of
        opEdit:
          begin
            if (AOldLine = '') and (AFragment = '') then
              Exit(MsgText(SR_CHANGESET_EDIT_NEEDS));
            // un old de VARIAS lineas se apilaba y el preview decia NOT FOUND
            // aconsejando atline (decima revision): lo que el commit va a
            // rechazar (EDIT-001), se rechaza ahora
            // (una linea con su salto final es esa linea: AnclaDeUnaLineaConSalto)
            var Old := AnclaDeUnaLineaConSalto(AOldLine, ANewText, False);
            if TieneSalto(Old) then
              Exit(MsgText(SR_CHANGESET_EDIT_NEEDS));
            Op.OldLine := Old;
            Op.NewText := ANewText;
            Op.AtLine := AAtLine;
            if not WillExist(C, Op.Path) then
              Exit(MsgFmt(SR_CHANGESET_VIRT_MISSING_FMT, [Op.Path]));
            // MODO FRAGMENTO: se resuelve AHORA, al apuntar, en un ancla de
            // linea completa, y la operacion queda como cualquier otra - el
            // preview y el commit no se enteran. Si una operacion anterior
            // del mismo lote cambia esa linea, el ancla no casara y el lote
            // entero se rechaza: todo o nada, como siempre.
            if AFragment <> '' then
            begin
              // los otros modos que lleva, por LA regla de las tools
              // (OtroModoConFragmento; B4 del revisor de la 1.28)
              var Otros := OtroModoConFragmento(AOldLine <> '', AOldLine, False, 0, '');
              var LineaVieja, LineaNueva: string;
              Denied := FragmentoALinea(Op.Path, AFragment, ANewText, AAtLine,
                Otros, LineaVieja, LineaNueva);
              if Denied <> '' then
                Exit(Denied);
              Op.OldLine := LineaVieja;
              Op.NewText := LineaNueva;
            end;
          end;
        opCreate:
          begin
            // delphi_create writes CRLF; a create inside a changeset wrote
            // whatever arrived, so the same source produced a CRLF file one
            // way and an LF one the other (measured 2026-08-25). One project,
            // one convention.
            // Un fuente o un form nace como lo crea delphi_create
            // (CRLF y su salto final); lo demas, como delphi_textedit create: en
            // CRLF y sin anadirle el final (revisor del paisaje de la 1.26, D:
            // un .json o un .txt salian con un salto que nadie escribio)
            // con el eol que se pida, por la regla de los que crean (EolDesconocido,
            // SaltoPedido: la de delphi_textedit create y delphi_create): aqui salia
            // siempre CRLF, sin decirlo y sin eol (Hermes, completo de la 1.29)
            var MalEol := EolDesconocido(AEol);
            if MalEol <> '' then
              Exit(MalEol);
            if EsDelMotorPascal(Op.Path) then
              Op.Content := TextoQueNace(AContent, SaltoPedido(AEol))
            else
              Op.Content := ConSalto(AContent, SaltoPedido(AEol));
            if WillExist(C, Op.Path) then
              Exit(MsgFmt(SR_CHANGESET_VIRT_EXISTS_FMT, [Op.Path]));
          end;
        opDelete:
          begin
            if EsEnlace(SinBarraFinal(Op.Path)) then
              Exit(MsgFmt(SR_CHANGESET_ES_UN_ENLACE_FMT, [Op.Path]));
            if not WillExist(C, Op.Path) then
              Exit(MsgFmt(SR_CHANGESET_VIRT_MISSING_FMT, [Op.Path]));
          end;
        opDeleteLine:
          begin
            // a BLANK line has no usable anchor, so atline decides; old is
            // optional and, when given, must match that line (field
            // 2026-08-24: no way to remove the blank lines a cleanup leaves)
            if not WillExist(C, Op.Path) then
              Exit(MsgFmt(SR_CHANGESET_VIRT_MISSING_FMT, [Op.Path]));
            if AAtLine <= 0 then
              Exit(MsgText(SR_CHANGESET_DELLINE_NEEDS));
            // old, si va, es UNA linea (con su salto final, esa: AnclaDeUnaLineaConSalto)
            var Old := AnclaDeUnaLineaConSalto(AOldLine, '', True);
            if TieneSalto(Old) then
              Exit(MsgText(SR_CHANGESET_DELLINE_NEEDS));
            Op.AtLine := AAtLine;
            Op.OldLine := Old;
          end;
        opMove:
          begin
            if EsEnlace(SinBarraFinal(Op.Path)) then
              Exit(MsgFmt(SR_CHANGESET_ES_UN_ENLACE_FMT, [Op.Path]));
            if ADest.Trim = '' then
              Exit(MsgText(SR_CHANGESET_NEED_DEST));
            Denied := WriteTargetDenied(ADest);
            if Denied <> '' then
              Exit(Denied);
            // LA regla del move ya al apilar (y otra vez al aplicar): la de
            // delphi_move, con la misma unidad REAL (revisor del paisaje de la 1.27)
            Denied := MovidoDenegado(Op.Path, ADest);
            if Denied <> '' then
              Exit(Denied);
            // el destino de un FICHERO no acaba en separador (GUARD-025)
            if TFile.Exists(Op.Path) then
            begin
              Denied := CarpetaEnVezDeFichero(ADest);
              if Denied <> '' then
                Exit(Denied);
            end;
            Op.Dest := TPath.GetFullPath(ADest);
            if not WillExist(C, Op.Path) then
              Exit(MsgFmt(SR_CHANGESET_VIRT_MISSING_FMT, [Op.Path]));
            if DestinoDelMoveOcupado(C, Op.Path, Op.Dest) then
              Exit(MsgFmt(SR_CHANGESET_VIRT_DEST_FMT, [Op.Dest]));
          end;
      end;
      C.Ops.Add(Op);
      Exit(MsgFmt(SN_CHANGESET_STAGED_FMT,
        [KindName(Op.Kind), Op.Path, C.Ops.Count]) + MsgText(SF_CHANGESET_TRAS_STAGED));
    end;

    // Taking one operation back out. Without this, a single mistyped anchor
    // meant rolling back the whole batch and staging everything again
    // (field round 8). n = the number `preview` prints; 0 = the last one.
    if (Cmd = 'unstage') or (Cmd = 'undo') then
    begin
      if C.Ops.Count = 0 then
        Exit(MsgText(SR_CHANGESET_EMPTY));
      N := AN;
      if N = 0 then
        N := C.Ops.Count;
      if (N < 1) or (N > C.Ops.Count) then
        Exit(MsgFmt(SR_CHANGESET_UNSTAGE_N_FMT, [N, C.Ops.Count]));
      Op := C.Ops[N - 1];
      C.Ops.Delete(N - 1);
      C.Previewed := False;
      Exit(MsgFmt(SN_CHANGESET_UNSTAGED_FMT,
        [N, KindName(Op.Kind), Op.Path, C.Ops.Count]));
    end;

    if Cmd = 'preview' then
    begin
      if C.Ops.Count = 0 then
        Exit(MsgText(SR_CHANGESET_EMPTY));
      // el visto bueno es del lote ENTERO o de nada: se apaga al entrar. Un segundo preview
      // que fallaba a medias (un fichero que otro proceso tenia) dejaba el del primero con las
      // huellas a medio rehacer, y el commit comprobaba solo las que quedaban: un delete borro
      // sin FILE_CHANGED un fichero cambiado despues (F01 de la auditoria externa de la 1.35,
      // GPT Astra 6.3; medido)
      C.Previewed := False;
      // ...y las huellas, ANTES de mirar las anclas: lo que el preview ensena es de ESA version
      // si nada cambia mientras mira (lo comprueba al acabar). Se tomaban al final, de otra
      // lectura, y el preview no toma el cerrojo de escritura: el IDE u otro agente podian
      // cambiar el fichero entre las dos (F02)
      var Huellas := HuellasDelLote(C);
      // The plan can stop being valid AFTER an operation was staged - unstage
      // the delete of X and the create of X behind it is suddenly a create
      // over a file that exists. It failed safe (commit refused, byte-exact
      // rollback) but preview had said "clean" (measured 2026-08-25).
      // Re-validate the whole plan here, in order, against the disk.
      Err := PlanConflict(C);
      if Err <> '' then
        Exit(Err);
      Ret := TJSONObject.Create;
      // las lineas (de ANTES del lote) que escribe cada edit y cada delete-line,
      // por fichero: una operacion posterior que ancle en una de ellas caeria
      // sobre lo que la otra dejo, y solo el commit lo veia (Hermes, 15-oct-
      // 2026: preview CHSET-023 limpio, commit CHSET-026 con rollback). La
      // misma regla que la descripcion de la tool promete
      var Escritas := TDictionary<string, Integer>.Create;
      try
        Ret.AddPair('id', Id);
        Arr := TJSONArray.Create;
        Ret.AddPair('operations', Arr);
        N := 0;
        for I := 0 to C.Ops.Count - 1 do
        begin
          Op := C.Ops[I];
          Obj := TJSONObject.Create;
          Arr.AddElement(Obj);
          Obj.AddPair('n', TJSONNumber.Create(I + 1));
          Obj.AddPair('kind', KindName(Op.Kind));
          Obj.AddPair('path', Op.Path);
          // el salto con el que escribira un create: se aplico al apilarlo
          // (SaltoPedido) y el preview no lo decia (P14 de la 1.29.1). Se mide
          // del contenido, con EL nombre de la casa (NombreDelSalto, el del
          // eol= de delphi_read): en minusculas eran dos nombres para lo mismo
          // (Hermes, 9-nov-2026), y el parametro eol los toma en cualquier caja
          if Op.Kind = opCreate then
            Obj.AddPair('eol', NombreDelSaltoDe(Op.Content)); // sin saltos, none (P1 de la 1.35)
          if Op.Kind in [opEdit, opDeleteLine] then
          begin
            // un fichero que un move ANTERIOR del lote trae de otro sitio se
            // ensaya contra el ORIGEN del move: el mismo contenido, y su +R
            // viaja con el (el commit lo rechazaba con SYS-029 tras un preview
            // limpio; decima revision). Uno que un create del lote estrena no
            // tiene contra que ensayar hasta el commit. Por el PLAN tambien
            // cuando la ruta existe en el disco: la que un move deja libre y
            // un create estrena se ensayaba contra el fichero que se fue
            // (revisor de regresiones de la 1.29, C3)
            var Fuente := RutaHoy(C, I, Op.Path);
            if Fuente = '' then
            begin
              Obj.AddPair('anchor', MsgText(SF_CHSET_ANCLA_PENDIENTE));
              Obj.AddPair('note', MsgText(SN_CHANGESET_PREVIEW_VIRTUAL));
              Continue;
            end;
            Op.Path := Fuente; // la copia local; lo apilado no cambia
          end;
          // un fichero +R que la operacion escribe (delete, edit, delete-line):
          // el commit lo rechaza (SYS-029) y deshace la tanda; el preview decia
          // limpio (octava revision el delete, novena los otros dos). Su ancla
          // no se mira: la operacion no puede hacerse
          if (Op.Kind in [opDelete, opEdit, opDeleteLine]) and TFile.Exists(Op.Path) and
             (SoloLecturaDenegado(Op.Path) <> '') then
          begin
            Obj.AddPair('anchor', SoloLecturaDenegado(Op.Path));
            Inc(N);
            Continue;
          end;
          // delete-line: el preview dice lo que el commit va a rechazar (una
          // linea que no existe, o que no es la de old); decia "clean" y el
          // commit deshacia la tanda entera (septima revision)
          if Op.Kind = opDeleteLine then
          begin
            var Ls := LineasDelTexto(PatchLoadText(Op.Path, EncName));
            Obj.AddPair('atline', TJSONNumber.Create(Op.AtLine));
            // lo que el commit va a negar, con su misma regla (M-4)
            var Negado := DeleteLineDenegado(Ls, Op);
            if Negado <> '' then
            begin
              Obj.AddPair('anchor', Negado);
              Inc(N);
            end
            else if Escritas.ContainsKey(ClaveDeLinea(Op.Path, Op.AtLine)) then
            begin
              Obj.AddPair('anchor', MsgFmt(SF_CHSET_LINEA_YA_ESCRITA_FMT,
                [Op.AtLine, Escritas[ClaveDeLinea(Op.Path, Op.AtLine)]]));
              Inc(N);
            end
            else
            begin
              Obj.AddPair('anchor', 'ok');
              Escritas.AddOrSetValue(ClaveDeLinea(Op.Path, Op.AtLine), I + 1);
            end;
          end;
          if Op.Kind = opEdit then
          begin
            Text := PatchLoadText(Op.Path, EncName);
            // The line the anchor landed on. delphi_read numbers lines,
            // delphi_rename_symbol numbers lines, and the changeset was the
            // only one of the three that never showed its own (field round
            // 10) - which is also the earliest warning that an anchor
            // resolved somewhere unexpected.
            var LineaAncla: Integer;
            var NoResuelve := ResuelveAncla(Text, Op.OldLine, Op.AtLine,
              TPath.GetFileName(Op.Path), LineaAncla);
            Obj.AddPair('atline', TJSONNumber.Create(LineaAncla));
            if NoResuelve <> '' then
            begin
              // lo que delphi_edit diria del mismo ancla, con su pista o sus lineas
              Obj.AddPair('anchor', NoResuelve);
              Inc(N);
            end
            // el ENSAYO del motor: todo lo que el commit va a comprobar
            // (codificacion, binario, la puerta, el +R) sin escribir; el
            // preview copiaba tres reglas del commit y le faltaban las
            // demas (decima revision)
            else if Escritas.ContainsKey(ClaveDeLinea(Op.Path, LineaAncla)) then
            begin
              Obj.AddPair('anchor', MsgFmt(SF_CHSET_LINEA_YA_ESCRITA_FMT,
                [LineaAncla, Escritas[ClaveDeLinea(Op.Path, LineaAncla)]]));
              Inc(N);
            end
            else if ApplyOne(Op, Err, True) then
            begin
              Obj.AddPair('anchor', 'ok');
              Escritas.AddOrSetValue(ClaveDeLinea(Op.Path, LineaAncla), I + 1);
            end
            else
            begin
              Obj.AddPair('anchor', Err);
              Inc(N);
            end;
          end;
          // un create: la codificacion de su contenido y la puerta (decima)
          if (Op.Kind = opCreate) and not ApplyOne(Op, Err, True) then
          begin
            Obj.AddPair('anchor', Err);
            Inc(N);
          end;
          // ...y un delete: su puerta y la copia que hara en la papelera. Uno cuya copia
          // no se podria ni restaurar ni purgar se apilaba con el preview limpio y lo
          // decia el commit (GUARD-047; S1e del cierre de la 1.32.0, medido)
          if (Op.Kind = opDelete) and not ApplyOne(Op, Err, True) then
          begin
            Obj.AddPair('anchor', Err);
            Inc(N);
          end;
        end;
        // lo que cambio mientras el preview miraba no queda aprobado: lo que ensena puede ser
        // de otra version (F02)
        var Movidas := RutasQueCambiaron(Huellas);
        if Length(Movidas) > 0 then
        begin
          Ret.AddPair('changedDuringPreview', MsgFmt(SN_CHANGESET_CAMBIO_EN_PREVIEW_FMT,
            [string.Join('; ', Movidas)]));
          Inc(N);
        end;
        // ...y las huellas se publican ENTERAS: son las que el commit compara
        C.Fingerprints.Clear;
        for var H in Huellas do
          C.Fingerprints.AddOrSetValue(H.Key, H.Value);
        // filesCount: 'files' es una LISTA de ficheros en las demas
        // respuestas (el organizador; delphi_test run). Un solo nombre para
        // una cuenta (1.15.0, revisores)
        Ret.AddPair('filesCount', TJSONNumber.Create(C.Fingerprints.Count));
        Ret.AddPair('unresolved', TJSONNumber.Create(N));
        C.Previewed := N = 0;
        if C.Previewed then
          Ret.AddPair('note', MsgText(SN_CHANGESET_PREVIEW_OK))
        else
          Ret.AddPair('note', MsgText(SN_CHANGESET_PREVIEW_BAD));
        Exit(Ret.ToJSON);
      finally
        Escritas.Free;
        Ret.Free;
      end;
    end;

    if Cmd = 'commit' then
    begin
      if C.Ops.Count = 0 then
        Exit(MsgText(SR_CHANGESET_EMPTY));
      // ...con las huellas de TODO el lote: segunda barrera de que el preview acabo entero (F01)
      if not C.Previewed or not HuellasDeTodoElLote(C) then
        Exit(MsgText(SR_CHANGESET_NOT_PREVIEWED));
      // 1. nothing may have moved since the preview
      // Deltas2 is created further down, but the finally below frees it, and
      // the FILE_CHANGED exit above jumps straight there: an uninitialised
      // local was being freed, which is an access violation whenever the
      // stack happens not to hold nil. That is exactly the shape of the crash
      // an auditor hit on the TOCTOU rejection path (2026-08-25) and could
      // not always reproduce. A local is nil because we say so, never by luck.
      Deltas2 := nil;
      SinLineas := nil;
      Changed := TList<string>.Create;
      // El cerrojo de escritura de la huella al deshacer: sin el, lo que otro
      // agente escribia a mitad del commit se lo llevaba la vuelta atras
      // (tercera revision, 27-sep-2026, medido)
      EnterFileEdit;
      try
        // 2. byte snapshots of everything BEFORE the first change - and the preview's
        // fingerprints are checked against THEM, not against a read of their own: a save
        // from outside between that read and the snapshot became the base, and a delete
        // took the version nobody approved (D03 de la auditoria diferencial de la 1.36.0,
        // medido; la papelera lo guardaba). Lo que cambie despues de la foto lo ve Vigila
        Foto.Toma(TouchedPaths(C));
        for P in C.Fingerprints.Keys do
          if HuellaDeOrigen(Foto.Existia(P), Foto.Antes(P)) <> C.Fingerprints[P] then
            Changed.Add(P);
        if Changed.Count > 0 then
          Exit(MsgFmt(SR_CHANGESET_FILE_CHANGED_FMT,
            [string.Join('; ', Changed.ToArray)]));
        // ...ni una operacion larga de otra llamada (un move, un delete, un
        // build) sigue en esas rutas: la puerta no las ve, van en las
        // operaciones y no en los argumentos del commit (R3, hallazgo 2 del
        // revisor de la 1.29.1)
        Err := EscrituraEnCurso(TouchedPaths(C));
        if Err <> '' then
          Exit(Err);
        PausaDePrueba('changeset-commit-foto');
        // 3. apply in order; any failure = restore every snapshot
        Applied := True;
        Err := '';
        N := 0;
        // Earlier operations MOVE the lines later ones pin with atline: the
        // preview resolves against the original text, the commit applies
        // against the mutated one (field 2026-08-24). Every op is rebased
        // by what the previous ones did ABOVE its line in ITS file (the rule
        // of the batch, Lsp.Lineas.ZonaDelCambio): it moved by the change of
        // the WHOLE file, and a change BELOW shifted the line - COMMIT
        // COMPLETE on the wrong line (tenth review)
        Deltas2 := TDictionary<string, Integer>.Create;
        SinLineas := TDictionary<string, Boolean>.Create;
        var Lineas: TArray<Integer>;
        SetLength(Lineas, C.Ops.Count);
        for I := 0 to C.Ops.Count - 1 do
          Lineas[I] := C.Ops[I].AtLine;
        // La identidad de cada fichero a lo largo del lote: un move la lleva de
        // su ruta a la nueva, y lo que se apilo despues sobre la nueva es el
        // MISMO fichero, al que movieron las lineas los pasos de antes del move
        // (EH1 del revisor del paisaje de la 1.29: el atline no seguia al move)
        var Identidad: TArray<string>;
        SetLength(Identidad, C.Ops.Count);
        var Alias := TDictionary<string, string>.Create;
        try
          for I := 0 to C.Ops.Count - 1 do
          begin
            var Suya: string;
            if not Alias.TryGetValue(ClaveDeRuta(C.Ops[I].Path), Suya) then
              Suya := ClaveDeRuta(C.Ops[I].Path);
            Identidad[I] := Suya;
            if C.Ops[I].Kind = opMove then
            begin
              Alias.AddOrSetValue(ClaveDeRuta(C.Ops[I].Dest), Suya);
              // ...y la ruta que deja libre es OTRO fichero desde ahora (un
              // create del mismo lote en ella no es el que se movio: revisor
              // de regresiones de la 1.29)
              Alias.AddOrSetValue(ClaveDeRuta(C.Ops[I].Path), Suya + '|' + IntToStr(I));
            end;
          end;
        finally
          Alias.Free;
        end;
        // los avisos del motor de cada paso, con su fichero (M-6)
        var AvisosTodos := '';
        // lo que el lote movio y lo que borro de verdad, para su nota (V19)
        var Movidos, MovidosA, Borrados, CopiasB: TArray<string>;
        // el juicio de los forms es del lote entero: los pasos no lo hacen, y
        // se hace una vez al final (H6, abajo)
        AplazaJuicioDeForm(True);
        try
          for I := 0 to C.Ops.Count - 1 do
          begin
            Op := C.Ops[I];
            Op.AtLine := Lineas[I];
            // Una excepcion a mitad (una carpeta que no se puede crear, un
            // fichero que alguien tiene abierto) es un fallo como otro
            // cualquiera: se saltaba la restauracion de las copias y lo
            // anterior quedaba aplicado (revision 27-sep-2026, medido)
            var Ok := False;
            try
              // antes de cada paso: lo que otro proceso cambio entre medias no
              // se lo lleva el deshacer (TFotoDeFicheros.Vigila)...
              var Ajeno := '';
              if Foto.Vigila(Op.Path) then
                Ajeno := Op.Path;
              if (Op.Kind = opMove) and Foto.Vigila(Op.Dest) then
                Ajeno := Op.Dest;
              // ...y el lote se PARA antes de escribirlo: este paso se penso contra otra version, y
              // seguir era mezclar los dos trabajos sin que nadie lo viera. Lo suyo se deshace y lo
              // ajeno se queda (F10 de la auditoria externa de la 1.35, invariante 2; seguia hasta
              // COMMIT COMPLETE, medido)
              if Ajeno <> '' then
              begin
                Err := MsgFmt(SR_CAMBIADO_DURANTE_LA_ESCRITURA_FMT, [Ajeno]);
                Applied := False;
                N := I + 1;
                Break;
              end;
              var AntesBin: Boolean;
              var AntesL := LineasDeFichero(Op.Path, AntesBin);
              Before := Length(AntesL);
              var AvisosPaso, CopiaPaso: string;
              Ok := ApplyOneConAvisos(Op, Err, AvisosPaso, CopiaPaso);
              if Ok and (AvisosPaso <> '') then
                for var LA in LineasDelTexto(AvisosPaso) do
                  AnadeLineaDeRuta(AvisosTodos, MaskDriveText('', Op.Path), LA);
              // contar las lineas de DESPUES tambien lee el fichero, y otro
              // proceso lo puede tener: dentro del mismo try, o la excepcion
              // salia sin deshacer nada (tercera revision, medido)
              if Ok then
              begin
                // lo que ESTE paso dejo: lo unico que el deshacer puede
                // dar por suyo (Lsp.TodoONada.TFotoDeFicheros.Anota)
                PausaDePrueba('changeset-anota');
                Foto.Anota(Op.Path);
                if Op.Kind = opMove then
                  Foto.Anota(Op.Dest);
                if Op.Kind = opMove then
                begin
                  Movidos := Movidos + [Op.Path];
                  MovidosA := MovidosA + [Op.Dest];
                end
                else if Op.Kind = opDelete then
                begin
                  // borrarlo y volver a crearlo en el lote es reescribirlo en
                  // su sitio, y vale (test_round8 M1): no es un borrado
                  var Vuelve := False;
                  for var J := I + 1 to C.Ops.Count - 1 do
                    if (C.Ops[J].Kind = opCreate) and SameFileName(C.Ops[J].Path, Op.Path) then
                      Vuelve := True;
                  if not Vuelve then
                  begin
                    Borrados := Borrados + [Op.Path];
                    CopiasB := CopiasB + [CopiaPaso];
                  end;
                end;
                var DespuesBin: Boolean;
                var DespuesL := LineasDeFichero(Op.Path, DespuesBin);
                if AntesBin or DespuesBin then
                  SinLineas.AddOrSetValue(ClaveDeRuta(Op.Path), True);
                After := Length(DespuesL);
                // solo mueve las lineas de los siguientes lo que CAMBIA lineas de
                // un fichero que ya estaba (editar, quitar una): el atline de un
                // fichero que el lote crea cuenta las de lo que se crea, y el
                // create se tomaba por tres lineas metidas delante (medido:
                // delete-line atline=2 iba a la 5, "x.txt has 3"); un delete o
                // un move no cambian las lineas de nadie
                // un move no cambia las lineas de nadie: su origen se quedaba con
                // "-14 lines" y un create despues en esa ruta las restaba
                if (After <> Before) and (Op.Kind <> opMove) then
                begin
                  // (el informe cuenta las de todos, el create tambien)
                  var Acc := 0;
                  Deltas2.TryGetValue(ClaveDeRuta(Op.Path), Acc);
                  Deltas2.AddOrSetValue(ClaveDeRuta(Op.Path), Acc + (After - Before));
                end;
                if (Op.Kind in [opEdit, opDeleteLine]) and (After <> Before) then
                begin
                  // las siguientes de ESTE fichero: solo lo que queda por
                  // debajo de lo que cambio este paso se mueve
                  var Desde, Delta: Integer;
                  ZonaDelCambio(AntesL, DespuesL, Desde, Delta);
                  for var J := I + 1 to C.Ops.Count - 1 do
                    if Identidad[J] = Identidad[I] then
                      Lineas[J] := LineaTrasCambio(Lineas[J], Desde, Delta);
                end;
              end;
            except
              on E: Exception do
              begin
                Ok := False;
                Err := MsgExcepcion(E.ClassName, E.Message);
              end;
            end;
            if not Ok then
            begin
              Applied := False;
              N := I + 1;
              Break;
            end;
          end;
        finally
          AplazaJuicioDeForm(False);
        end;
        // un form que se leia y el lote deja ilegible para el parser del IDE
        // deshace el lote entero, como una operacion que falla: se escribia y
        // se avisaba despues (B3 de la 1.28). Sobre lo que quedo, no paso a paso
        // (un paso intermedio puede no leerse), y por lo que cambia su texto:
        // un move no cambia lo que dice el form. La operacion que se cita es la
        // ULTIMA que lo toco. Y un fuente que tenia su end. final y el lote deja
        // sin ninguno, igual (EDIT-133: DoEdit no lo juzga dentro de un lote)
        if Applied then
        begin
          var Juzgados: TArray<string> := [];
          for var J := C.Ops.Count - 1 downto 0 do
          begin
            var FPath := C.Ops[J].Path;
            if not (C.Ops[J].Kind in [opEdit, opCreate, opDeleteLine]) or
               not (EsRutaDeDesigner(FPath) or EsRutaDeFuente(FPath)) or
               RutaEnLista(FPath, Juzgados) or not TFile.Exists(FPath) or not Foto.Cambio(FPath) then
              Continue;
            Juzgados := Juzgados + [FPath];
            var Rompe := '';
            try
              var EncF: string;
              if EsRutaDeDesigner(FPath) then
                Rompe := NegativaDelParser(TPath.GetFileName(FPath), TextoDeLaFoto(Foto, FPath),
                  PatchLoadText(FPath, EncF), EncF, False)
              else
                Rompe := SinEndFinalDenegado(FPath, TextoDeLaFoto(Foto, FPath), PatchLoadText(FPath, EncF));
            except
              Rompe := ''; // un form que no se relee: lo dice el juicio de abajo
            end;
            if Rompe <> '' then
            begin
              Applied := False;
              Err := Rompe;
              N := J + 1;
              Break;
            end;
          end;
        end;
        // Counts BEFORE dropping the changeset: GSets owns it, so Remove
        // FREES C and reading C.Ops.Count afterwards returned 0 - the
        // commit said "0 operaciones aplicadas" having applied 16 (field
        // report 2026-08-24). Never read a freed object.
        OpCount := C.Ops.Count;
        FileCount := Foto.Cuantos;
        // What actually changed, file by file. delphi_edit has always
        // answered with an audit of its own edit; commit answered with two
        // numbers, so after a 16-operation batch nobody could tell WHICH
        // files moved without going to look (field round 7).
        // Per FILE, not per operation. The delta belongs to the file, and
        // printing it next to every operation that touched it made two edits
        // of one file look like twice the change - and put a "+79" next to a
        // DELETE (measured 2026-08-25). Operations are listed, the numbers
        // are the file's.
        Audit := TStringBuilder.Create;
        Seen := TStringList.Create;
        try
          // cada fichero una vez, por el juez del disco (RutaEnLista): un
          // TStringList sin mayusculas compara con el locale (V105)
          for Op in C.Ops do
          begin
            if not RutaEnLista(Op.Path, Seen.ToStringArray) then
              Seen.Add(Op.Path);
            // ...y el DESTINO de un move: el form que queda en disco es ese,
            // y no se juzgaba (W10 del revisor de cierre)
            if (Op.Kind = opMove) and not RutaEnLista(Op.Dest, Seen.ToStringArray) then
              Seen.Add(Op.Dest);
          end;
          // lo que el lote ESCRIBIO de verdad: solo eso se juzga, y solo eso
          // ya lo juzga su propia vuelta (un paso EDIT-113 juzgaba el form de
          // una unidad que no se toco; W2 del revisor de cierre de la 1.18.2)
          var Escritos: TArray<string> := [];
          for var FPath in Seen do
            if Foto.Cambio(FPath) then
              Escritos := Escritos + [FPath];
          // ...y de ellos, los forms y los .style: el lector y FMX los juzgan al
          // volver, fuera (un .style, por su nota STYLE-055: dentro del cerrojo
          // corria el conversor y su aviso se perdia; V173f de la 1.23.1)
          if Applied then
            for var FPath in Escritos do
              if EsRutaDeDesigner(FPath) or EsRutaDeEstilo(FPath) then
              begin
                var F: TFormEscrito;
                F.Ruta := FPath;
                F.Antes := TextoDeLaFoto(Foto, FPath);
                AFormsEscritos := AFormsEscritos + [F];
              end;
          for var FPath in Seen do
          begin
            var Kinds := '';
            // las lineas se cuentan de un TEXTO cuyo contenido cambio el lote:
            // un move no cambia ninguna (decia "-14 lines" de su origen) y un
            // binario no tiene (un .res borrado, "-2133 lines": Haiku, 7-dic)
            var Cuenta := False;
            for Op in C.Ops do
              if SameFileName(Op.Path, FPath) or ((Op.Kind = opMove) and SameFileName(Op.Dest, FPath)) then
              begin
                Kinds := Kinds + IfThen(Kinds <> '', ' + ', '') + KindName(Op.Kind);
                if Op.Kind <> opMove then
                  Cuenta := True;
              end;
            var D := 0;
            Deltas2.TryGetValue(ClaveDeRuta(FPath), D);
            var Sufijo := '';
            if Cuenta and not SinLineas.ContainsKey(ClaveDeRuta(FPath)) then
              Sufijo := IfThen(D = 0, MsgText(SF_CHSET_MISMO_NUMERO_LINEAS),
                MsgFmt(SF_CHSET_LINEAS_EN_TOTAL_FMT, [IfThen(D > 0, '+', ''), D]));
            Audit.AppendLine(Format('  %s: %s%s', [MaskDriveText('', FPath), Kinds, Sufijo]));
            // el juicio de cada FORM que el lote toco - el suyo, o su unidad:
            // el enlace del form con su clase se rompe tambien desde el .pas -,
            // UNA vez y sobre lo que quedo escrito, con su ruta delante como
            // la linea de arriba (dos Unit1.dfm de dos carpetas: R6). Cada paso
            // juzgaba su estado intermedio: un renombre .dfm + .pas daba
            // DSGN-021 "Fix it before deploying" de un form que acababa limpio
            // (H6 de Hermes, 1.18.2). Lleva la nota de form ancho (DSGN-121)
            // Por EL juicio de lo escrito (JuicioDeLoEscrito): un form que el
            // lote no escribio, alcanzado por su unidad, solo por su enlace y
            // sin la nota EDIT-084 (decia "edited" de el; en vivo tras H6); el
            // que tambien escribio lo juzga su propia vuelta (AOmite)
            if Applied and Foto.Cambio(FPath) then
            try
              var EncF := '';
              var TextoF := '';
              var EsForm := EsRutaDeDesigner(FPath);
              if EsForm then
                TextoF := PatchLoadText(FPath, EncF);
              // ...y del form, lo que el lote le TRAE: como estaba en la foto
              // (la nota de los StyleLookup, V143 de la 1.23.1)
              var TextoAntes := '';
              if EsForm then
                TextoAntes := TextoDeLaFoto(Foto, FPath);
              for var LJ in JuicioDeLoEscrito(FPath, TextoF, EncF, Escritos, TextoAntes) do
                AnadeLinea(AvisosTodos, '  ' + IfThen(EsForm, MaskDriveText('', FPath) + ': ', '') + LJ);
            except
              // un form que no se relee no tumba un lote ya escrito
            end;
          end;
          AuditText := Audit.ToString.TrimRight;
        finally
          Seen.Free;
          Audit.Free;
        end;
        if not Applied then
        begin
          // el deshacer no lanza (Lsp.TodoONada.TFotoDeFicheros): el changeset
          // se cierra SIEMPRE; antes una restauracion que fallaba lo dejaba
          // abierto, ocupando uno de los huecos durante 30 minutos
          var Volvio: Boolean;
          Result := Foto.Deshaz(MsgConCausa(SR_CHANGESET_ROLLED_BACK_FMT, Err, [N, OpCount, Err]), Err, Volvio);
          // ...y las copias que el lote dejo en la papelera, si todo volvio: son
          // de algo que no paso (S1b). Si algo no volvio, se quedan: pueden ser
          // lo unico que queda de ello
          if Volvio then
            QuitaCopiasDeLaLlamada;
          GSets.Remove(Id);
          Exit;
        end;
        GSets.Remove(Id);
        // lo que el lote saco de la papelera deja su marca fuera, como
        // delphi_move (S1a): ahora, que el lote ya no se deshace
        SueltaMarcasDeLoRestaurado(Movidos);
        // nada cambio en disco (ediciones que ya decian lo que dice el
        // fichero): se dice, sin prometer copias que no hay
        // (un move cambia siempre algo, el nombre: uno a sus otras mayusculas deja el
        // contenido igual en la "misma" ruta y salia UNCHANGED; revisor de la 1.30)
        if (Foto.Cambiados = 0) and (Length(Movidos) = 0) then
          Exit(MsgFmt(SN_CHANGESET_SIN_CAMBIOS_FMT, [MsgCuenta(SF_CUENTA_OPERACIONES, OpCount)]));
        Result := MsgFmt(SN_CHANGESET_COMMITTED_FMT, [MsgCuenta(SF_CUENTA_OPERACIONES, OpCount),
          MsgCuenta(SF_CUENTA_FICHEROS, FileCount), AuditText]);
        if AvisosTodos <> '' then
          Result := Result + #10 + MsgFmt(SN_CHANGESET_AVISOS_FMT, [AvisosTodos]);
        // como delphi_move y delphi_delete (V19): un fichero se mueve o se borra
        // como el operador, y se dice el par partido y lo que aun apunta a el
        Result := Result + NotaDeMudanza(Movidos, MovidosA, mzMueve) +
          NotaDeMudanza(Borrados, CopiasB, mzBorra);
        Exit;
      finally
        LeaveFileEdit;
        Changed.Free;
        Deltas2.Free; // nil-safe: TObject.Free checks Self
        SinLineas.Free;
      end;
    end;

    Result := MsgText(SR_CHANGESET_CMD);
  finally
    GLock.Leave;
  end;
end;

initialization
  GLock := TCriticalSection.Create;
  GSets := TObjectDictionary<string, TChangeset>.Create([doOwnsValues]);

finalization
  GSets.Free;
  GLock.Free;

end.
