unit Lsp.Patch;

{ Safe Delphi source editing engine - the port of an internally
  battle-tested tool (30+ measured test rounds against several LLMs, small
  and large). Every gate below exists because a model was measured breaking
  a file through that exact hole. Design rules:

  - Anchor = ONE full existing line (the blanks at either end do not count);
    never substrings, never multi-line anchors, never whole-file rewrites.
  - Encoding is detected (UTF-8 BOM / strict UTF-8 / the machine's ANSI page / UTF-16 by BOM) and preserved;
    a character that does not fit the file's codepage REJECTS the edit with
    the legitimate native-literal alternative spelled out.
  - Atomic writes (tmp + rename), automatic pre-edit backups under
    __delphi-patch\<yyyymmdd>\ next to the file, 2-step restore.
  - Binary designer files (TPF0) and IDE graveyards (__history/__recovery)
    are hard-rejected.
  - After every write the file is re-read from disk and audited: corruption
    marks, high-byte accounting, alien line endings, mojibake signatures,
    'end.' structure, routine-inserted-inside-a-method heuristic. }

interface

uses
  Lsp.PascalDecl, // TCuerpoPas; y EL lector de clases (insert=metodo)
  Lsp.Rutinas,    // ...y las rutinas por su nombre (routine=)
  Lsp.Codificacion;

type
  TPatchArgs = record
    Path: string;
    OldLine: string;      // anchor (one full line)
    NewText: string;      // replacement (may be multi-line)
    HasOld, HasNew: Boolean;
    AtLine: Integer;      // 1-based disambiguation; 0 = unset
    ToLine: Integer;      // 1-based LAST line of the range; 0 = just the anchor
    DeleteLine: Boolean;  // true = remove the anchored line entirely
    Fragment: string;     // modo fragmento: un trozo de la linea AtLine
    Insert: string;       // '', 'rutina-global', 'metodo'
    Code: string;
    ClassName_: string;
    Visibility: string;
    Visible: Boolean;
    Restore: Boolean;
    Confirm: Boolean;
    Ensayo: Boolean;      // todo menos escribir: el preview de un changeset pregunta al motor
  end;

function ExecutePatch(const A: TPatchArgs): string;

{ Sustituye un BLOQUE CONTIGUO de lineas, comparado entero y por contenido
  (sin sangria). Encoding y finales de linea, los del fichero. Vivia dentro de
  delphi_edit y por eso delphi_textedit no podia tener anclas de bloque -
  editar un parrafo largo de documentacion obligaba a pegar el parrafo entero
  como ancla de una linea (medido el 2026-09-20 con TOOLS.md, que tiene
  parrafos de 3 KB en UNA linea). Es generico: solo usa PatchLoadText y
  PatchSaveText.
  AOccurrence: 0 = tiene que ser unico; 1, 2... = esa aparicion.
  AAtLine (1-based, 0 = sin usar): la linea donde empieza el bloque, YA
  resuelta por quien llama. Dentro de una tanda es obligatorio usarla: las
  ocurrencias se resuelven contra el fichero ORIGINAL y se arrastran, porque
  contarlas aqui seria contarlas sobre el fichero ya mutado. }
function ApplyBlockEdit(const APath, AOld, ANew: string;
  AOccurrence: Integer; AAtLine: Integer = 0): string;

{ Las lineas que pone "new": UNA regla para delphi_edit y delphi_textedit,
  de una linea o de bloque. Un salto final es el FIN de la ultima linea (un
  bloque leido de un fichero siempre lo trae: se colaba como linea en
  blanco en medio del codigo, medido 2026-08-25) y se quita; cada salto DE
  MAS es una linea en blanco pedida. Hasta el 26-sep habia tres reglas:
  delphi_edit quitaba uno y con dos dejaba DOS en blanco, delphi_textedit
  no quitaba ninguno, y las anclas de bloque de las dos quitaban TODOS -
  un bloque no podia acabar en linea en blanco y la tool contestaba
  APLICADAS (lo cazaron las baterias al pasarlas al cliente unico). }
function LineasDeNew(const ANew: string): TArray<string>;

{ La negativa de un ancla de UNA linea que no casa con ninguna, con el
  motivo: si el texto esta DENTRO de una linea lo dice (y como cambiar
  solo ese trozo); si no, "no aparece" con la mejor pista (el U+FFFD de
  una lectura rota, o la linea mas parecida). UN texto para
  delphi_edit y delphi_textedit; la linea que falta de un ancla de
  bloque usa la misma pista. AFichero es el nombre a ensenar. }
function AnclaPerdida(const ALines: TArray<string>;
  const AOld, AFichero: string): string;

{ EL rango, validado en un solo sitio.

  "old" ancla la PRIMERA linea y "toline" (1-based, incluida) dice hasta
  donde llega. Devuelve '' y el indice 0-based final en AFin, o el texto de
  rechazo si el rango no tiene sentido. ATarget0 es la linea del ancla ya
  resuelta (0-based) y ATotal cuantas lineas tiene el fichero.

  Vive aqui y no dentro de cada motor porque los motores son DOS -el de
  Pascal (DoEdit) y el de texto plano (DoEditLine)- y las reglas de un rango
  no tienen nada de Pascal. Escribirlas dos veces es como nacieron los tres
  bugs gemelos del 2026-09-20. }
function RangoHasta(const APath: string;
  ATarget0, AToLine, ATotal: Integer; out AFin: Integer): string;

{ EL juicio del end. final de un fuente ANTES de escribirlo (EDIT-133): ''
  si ADespues lo sigue teniendo o AAntes no lo tenia (un .inc, un fichero
  nuevo); si no, la negativa. Los end. del CODIGO, por EL lector
  (Lsp.Pascal.EndsConPunto), como el aviso de despues (EDIT-085). Lo
  preguntan la edicion suelta (DoEdit) sobre lo que va a escribir, y la
  tanda (AplicaTanda) y el changeset sobre lo que queda al acabar: un paso
  intermedio puede quitarlo y el siguiente ponerlo. }
function SinEndFinalDenegado(const APath, AAntes, ADespues: string): string;

{ EL modo fragmento, resuelto en un solo sitio.

  Convierte (fragmento + atline + new) en lo unico que entienden los motores:
  la linea COMPLETA que hay (AOld) y la linea COMPLETA que queda (ANewLine).
  Devuelve '' o el texto de rechazo. No escribe nada y no sabe nada de Pascal:
  despues, el motor de siempre vuelve a casar la linea entera en AtLine antes
  de tocar el disco, asi que la regla del ancla completa no se relaja - solo
  deja de teclearla quien llama. Si el fichero cambia entre medias, el ancla
  ya no casa y la edicion se rechaza.

  Lo llaman las cuatro puertas por las que entra una edicion: delphi_edit,
  delphi_textedit, las tandas (AplicaTanda) y el stage de delphi_changeset.
  AOtros: el nombre del parametro incompatible que venga puesto ('' si
  ninguno), para que la negativa sea la misma en las cuatro. }
function FragmentoALinea(const APath, AFrag, ANew: string; AAtLine: Integer;
  const AOtros: string; out AOld, ANewLine: string): string;

{ Encoding-correct numbered read (also serves the remote file toolset).
  ATail > 0: las ATail ultimas lineas (delphi_read tail, B de la 1.29.3), en
  vez de AFrom..ATo; como mucho las de una llamada, y lo dice READ-014. }
// ARutina: el tramo es el de esa rutina (routine= de delphi_read), y no el de AFrom y ATo
function ReadNumbered(const APath: string; AFrom, ATo: Integer; ATail: Integer = 0;
  const ARutina: string = ''): string;

{ Una posicion a la que nadie podria apuntar: linea o columna negativa, linea
  mas alla del final, columna mas alla de la linea, o fichero que no esta.
  '' cuando la posicion es real.

  Vive AQUI, y no en la unidad de una tool, porque la usan SEIS: definition,
  hover, signature, completion, references y rename_symbol. Estaba en la
  implementation de Mcp.Tools.DelphiLsp, o sea invisible para las otras dos
  unidades, y por eso cuatro validaban y dos no: delphi_completion contestaba
  ok:true con 16.835 candidatos a una columna NEGATIVA, y references lanzaba
  una excepcion cruda en ingles. Duplicarla en cada unidad habria sido repetir
  el fallo; se mueve al sitio donde ya miran todas. }
function PositionOutOfRange(const APath: string; ALine, AChar: Integer): string;
{ Lo que impide preguntar por la posicion ALine:AChar de APath: la puerta de
  lectura (ReadPathDenied: sin ruta, GUARD-018) y PositionOutOfRange (que
  sea un fuente Delphi y que la posicion exista). '' si se puede. EL
  preambulo de las seis tools de posicion: cuatro lo escribian con
  NotDelphiSource delante, que repetia la pregunta del fuente, y dos con la
  puerta a mano (W7 de la auditoria de duplicados del 16-oct; V34 de la
  1.23). delphi_rename_symbol pasa antes la de escritura si escribe. }
function PosicionQueNoSePregunta(const APath: string; ALine, AChar: Integer): string;
{ La columna que se le pregunta al motor de un nombre: AChar, o la siguiente si alli esta el & de un nombre
  escapado (&Type). delphi_search da la posicion de lo que se busco, y con "&Type" es la del &: el motor no
  resuelve nada en el (medido el 26-dic-2026; E11 de la 1.39). La posicion ya paso PosicionQueNoSePregunta }
function ColumnaDelNombre(const APath: string; ALine, AChar: Integer): Integer;

{ Si una linea del fichero ES la de un ancla: LA regla de los motores de
  Pascal y de texto, de sus bloques, de occurrence y del preview del
  changeset (A15 de la 1.23). Los blancos de los DOS extremos no cuentan, ni
  la sangria ni los de detras ("  foo;  " es "foo;"): lo que quita el Trim de
  la RTL, todo lo que es <= ' '. Eran tres reglas: el ancla de una linea de
  Pascal contaba el final exacto, y la de texto y los bloques lo recortaban,
  asi que la misma linea casaba en un bloque y sola no. ATalCual: con los BOM de mas que lleve cada una. }
function LineaEsLaDelAncla(const ALinea, AAncla: string; ATalCual: Boolean = False): Boolean;
{ Las lineas (0-based) donde casa un ancla de UNA linea, por
  LineaEsLaDelAncla. El preview del changeset preguntaba con OTRA regla y
  decia limpio lo que el commit rechazaba (octava revision): UNA pregunta
  para los motores y para su preview. }
function LineasDondeCasaElAncla(const ALines: TArray<string>; const AAncla: string): TArray<Integer>;
{ Donde EMPIEZA un ancla (0-based), de una linea o de bloque: todas sus
  apariciones, en orden, las que cuenta occurrence (las de un bloque, hasta
  500). Estaba escrito dentro de la guarda de sangria; lo pregunta tambien
  la puerta de una tanda, en el fichero de antes (A15). }
function IniciosDelAncla(const ALines: TArray<string>; const AAncla: string): TArray<Integer>;
{ La primera linea (1-based) que sustituye una edicion en ALines, sus lineas de
  antes de aplicarla: la de su desempate (AAtLine) o la unica en que esta su
  ancla; 0 si no se sabe. Con ella mueve ZonaDelCambio lo que viene despues, en
  la tanda de delphi_edit y en el commit de un changeset. }
function LineaQueSustituye(const ALines: TArray<string>; const AAncla: string; AAtLine: Integer): Integer;
{ La linea que edita un ancla de UNA linea entre las que casan (AHits, 0-based,
  de LineasDondeCasaElAncla, al menos una): la unica, o la de atline (AAtLine,
  1-based) si es de ellas. '' y su indice en AIdx; si no, LA negativa de las
  dos tools: repetida sin atline (EDIT-077) o un atline que no es ninguna
  (EDIT-062). delphi_textedit decia lo mismo con otros dos codigos (TEXT-009
  y TEXT-002, A15 de la 1.23). }
function LineaElegida(const AHits: TArray<Integer>; AAtLine: Integer; out AIdx: Integer): string;
{ LA linea de un ancla de UNA linea de ALines, con LAS negativas de las tools:
  si no casa en ninguna (AHits vacio), AnclaPerdida con su pista; si no,
  LineaElegida. '' y su indice (0-based) en AIdx. Lo hacian delphi_edit y
  delphi_textedit, y el preview de un changeset decia 'NOT FOUND' o
  'AMBIGUOUS' de lo mismo, sin las lineas ni la pista (forma 1 del revisor del
  paisaje de la 1.26). AFichero es el nombre a ensenar. }
function LineaDelAncla(const ALines: TArray<string>; const AHits: TArray<Integer>;
  const AOld: string; AAtLine: Integer; const AFichero: string; out AIdx: Integer): string;
{ Borrar una linea EN BLANCO (P3-L9): no tiene texto que copiar como ancla,
  asi que el ancla es la posicion (atline, 1-based) y la condicion de que
  ESA linea este en blanco - lo que casa con un ancla vacia
  (LineaEsLaDelAncla). '' si se puede; si no, la negativa (EDIT-123 con la
  linea citada, EDIT-124 si no existe). AReales: las lineas sin la fantasma
  del salto final, como las cuenta cada motor. }
function LineaEnBlancoDenegada(const ALines: TArray<string>;
  AReales, AAtLine: Integer; const AFichero: string): string;

{ La clase que declara en su unidad el form de ADesigner, la de su raiz
  (AClaseDeLaRaiz) - salvo en una VISTA FMX declarada, cuya raiz es una clase
  que sintetiza el IDE ('inherited ActiveForm_Windows: TActiveForm_Windows',
  como en los Samples) y que no esta en la unidad: la suya es la de la raiz de
  su MAESTRO (<unidad>.fmx), contra la que se cablean sus componentes. Una
  vista se juzgaba contra una clase que no existe: check-binding DSGN-032 e
  insert DSGN-077 (V122 de la 1.23.1, medido). }
function ClaseEnSuUnidad(const ADesigner, AClaseDeLaRaiz: string): string;
{ La entrada a un form: la puerta (la de leer o, con AEscribir, la de escribir),
  que exista y que sea un designer. '' si pasa, o la negativa de la primera que
  no. La escribian cuatro sitios, en el mismo orden (P15 del revisor). }
function EntradaDeFormDenegada(const APath: string; AEscribir: Boolean): string;

{ El fichero es un fuente Delphi que EXISTE (.pas/.dpr/.dpk/.inc): '' si lo
  es; si no, por este orden, carpeta (LSP-016), no esta (LSP-011) o no es
  Pascal (LSP-017). UNA regla para las siete tools del LSP: symbols decia
  "no es un fuente ()" de una carpeta y references mandaba un .txt al motor
  (quinta revision). La jaula va antes y la pone quien llama. }
function NoEsFuenteDelphi(const APath: string): string;

{ LO QUE delphi_edit EDITA, en una puerta: '' si APath es un fuente o un form
  de texto; si no, la negativa (una carpeta, otra extension, un binario, una
  copia de la papelera, de __history o de __recovery). La preguntan una
  edicion (ExecutePatch) y la tanda de delphi_edit A LA ENTRADA, para todas
  sus entradas: la rama de bloque de la tanda (ApplyBlockEdit) no pasa por
  ExecutePatch y escribia un .md (medido el 10-oct-2026). La jaula va antes y
  la pone quien llama. }
function FicheroQueNoEditaDelphiEdit(const APath: string): string;

{ EL motor de tandas, escrito UNA vez.

  Aplica un array JSON de ediciones sobre UN fichero, EN ORDEN y TODO O NADA:
  parsea, pre-resuelve los "occurrence" contra el fichero ORIGINAL y los
  arrastra segun las entradas anteriores anaden o quitan lineas, maneja las
  anclas de bloque, acumula el eco y, si una falla, devuelve el fichero byte a
  byte. Lo unico que NO sabe es como se aplica UNA edicion suelta: eso lo pone
  quien llama, y es la unica linea en la que las dos tools se diferencian.

  Por que existe: esto vivia DUPLICADO en Mcp.Tools.DelphiPatch.ApplyEdits
  (delphi_edit) y en Lsp.TextEdit.TextEditsNucleo (delphi_textedit) - 132 y
  140 lineas con 103 identicas, un 78%. Y lo que cambiaba era cosmetico: el
  tipo del registro de argumentos, la llamada al motor de una edicion, y las
  variables renombradas al castellano (One/Una, Failed/Fallo,
  Snapshot/Copia), que es lo que impedia verlas como gemelas al leerlas.

  El precio de esa duplicacion se pago el 2026-09-20: el bug de "occurrence"
  -recontar sobre el fichero ya mutado, escribir en la linea equivocada y
  contestar OK- habia que arreglarlo DOS veces, y la segunda solo aparecio
  porque la sonda de verificacion uso por casualidad la tool que no se habia
  tocado. Con un solo motor, esta familia entera tiene una sola puerta. }
type
  TAplicaUnaEdicion = reference to function(const AOld, ANew: string;
    AAtLine, AToLine: Integer; ADelete: Boolean): string;

function AplicaTanda(const APath, AEditsJson: string;
  const AAplicaUna: TAplicaUnaEdicion): string;

{ ReadNumbered para el eco de lo que se acaba de escribir: si no se puede
  releer, lo dice en vez de lanzar (la escritura ya se hizo). }
function EcoNumerado(const APath: string; AFrom, ATo: Integer): string;

{ LA regla del eco de un bloque escrito largo, para delphi_edit y
  delphi_textedit: entero hasta ECO_MAX_LINEAS; uno mas largo, sus primeras
  (hasta ACabezaFin) y sus ultimas lineas (desde AColaIni), y entre medias la
  nota (NotaDeEcoRecortado) con cuantas faltan y el delphi_read que las
  ensena. Lo que el agente acaba de mandar no vuelve entero: una sustitucion
  de 323 lineas devolvia 457, 16.798 caracteres (informe de fable, 6-nov; I34
  del cierre). La auditoria (codificacion, saltos, mojibake) sigue mirando el
  fichero entero. True si se recorta; lineas 1-based. }
function RangoDeEco(AFrom, ATo: Integer; out ACabezaFin, AColaIni: Integer): Boolean;
function NotaDeEcoRecortado(const APath: string; ACabezaFin, AColaIni: Integer): string;
{ EcoNumerado de AFrom a ATo con esa regla (el eco de delphi_textedit). }
function EcoDeLoEscrito(const APath: string; AFrom, ATo: Integer): string;

{ Los MODOS de una llamada de delphi_edit / delphi_textedit que no combinan:
  con mas de uno, la negativa (INVALID_PARAM); '' si hay uno o ninguno. Se
  descartaba uno en silencio y se contestaba OK (adduses+removeuses solo
  anadia; edits+old solo aplicaba la tanda; quinta revision). UNA regla para
  las dos tools: cada una dice que modos le llegaron. }
function ModosQueNoCombinan(const AModos: array of string): string;

{ Un "content" de unit que no vale: sin "unit X;", con otro nombre que el
  del fichero, o sin "end." (la negativa; '' si vale). La de delphi_create;
  era UNA regla con la creacion de units de delphi_edit (retirada en la 1.28),
  que creaba Nueva.pas con "unit Otra;" contestando CREATED (quinta revision). }
function ContenidoDeUnitNoValido(const AUnitName, AContent: string): string;

{ AMsg y detras, en su linea, el aviso EDIT-091 de cada comentario de llave
  con otra llave dentro en ANuevo -el fuente ENTERO que el agente acaba de
  escribir en APath-. Para los que escriben un
  fuente ENTERO con el content del agente (delphi_create; tambien la creacion
  de units de delphi_edit, retirada en la 1.28): solo lo auditaban los motores
  de edicion, y una unit nueva
  con el ejemplo de un comentario entre llaves no compilaba sin que nadie lo
  dijera (6-oct-2026, Lsp.Listas: E2065 tres veces). }
function ConAvisosDeLlaves(const AMsg, APath, ANuevo: string): string;

{ Una edicion SUELTA cuyo ancla trae VARIAS lineas es un BLOQUE: la tanda de
  UNA entrada, la que el propio EDIT-001 mandaba escribir. Hermes tropezo con
  esa negativa 14 veces (12 salieron en la llamada siguiente) y Claude dos el
  16-oct: una llamada perdida cada vez, para algo que el motor ya sabia hacer
  (EDIT-001 de la 1.20). Devuelve la tanda en JSON con lo que trae la suelta:
  new (delete = un new vacio: el bloque se quita, como en edits) y atline
  (donde empieza). '' si no es eso - una linea, un fragmento, delete con new -
  y la suelta sigue su camino. Con toline no hay bloque que valga: EDIT-020 en
  ANegativa. Lo usan las dos gemelas, delphi_edit y delphi_textedit. }
function TandaDeUnBloque(const AOld, ANew, AFragment: string; AAtLine, AToLine: Integer;
  ADelete: Boolean; out ANegativa: string): string;
{ El ancla de UNA linea que llego con su salto final (o con lineas en blanco
  detras), cuando hay algo que hacer con ella: borrarla, o un new que poner. Se
  copio la linea de delphi_read con su salto y EDIT-013 la devolvia (a Claude el
  29-nov y a la sesion de Opus en la VM el 30-nov-2026). Con un new vacio y sin
  delete se deja tal cual: lo que se queria era QUITARLA, y eso lo dice EDIT-013
  (D12 de la 1.29.3). Lo preguntan la edicion suelta (TandaDeUnBloque), las
  entradas de una tanda y el stage de un changeset. }
function AnclaDeUnaLineaConSalto(const AOld, ANew: string; ADelete: Boolean): string;
{ Lo hecho en un rango de ACuantas lineas desde la ADesde (base 0) de AFichero:
  borrado o sustituido (SN_RANGE_DELETED_FMT / SN_RANGE_REPLACED_FMT). EL
  compositor de delphi_edit y delphi_textedit: lo escribian los dos gemelos, uno
  con un Format crudo sobre el catalogo (revisor del paisaje de la 1.30) }
function NotaDeRango(ABorra: Boolean; ACuantas, ADesde: Integer; const AFichero: string): string;
{ El SIGNIFICADO de old/new de una edicion suelta o de una entrada de tanda,
  escrito UNA vez (D7 de la auditoria de duplicados, 1.21.4: estaba en los
  dos gemelos y en sus dos tandas, donde ya vivio el bug de occurrence): old
  dado = hay ancla; old dado con new vacio = dejar la linea en blanco
  (legitimo); sin old y con new lo caza la puerta de reescritura entera del
  motor. test_paisaje vigila que nadie lo vuelva a escribir. }
procedure SignificadoDeOldNew(const AOld, ANew: string; out AHasOld, AHasNew: Boolean);
{ LA regla de delete:true, la de las dos gemelas y la de cada entrada de una
  tanda, de una linea o de un bloque: el ancla (old) o, para una linea EN
  BLANCO, su numero (atline), y sin "new": lo que se borra no se sustituye.
  '' si vale. Estaba en ExecutePatch (EDIT-056/057) y en TextEditNucleo con
  otro codigo (TEXT-003) y SIN lo de new: delphi_textedit borraba la linea y
  tiraba new, y en un bloque de una tanda delete no se leia y el bloque pasaba
  a ser new (Fable, revision de la 1.22.2). }
function DeleteDeLineaDenegado(AHasOld: Boolean; const AOld, ANew: string; AAtLine: Integer): string;
{ Con "fragment", lo que NO puede venir en la misma llamada - el primero que
  venga: old, delete, toline, y los modos propios de quien llama (restore,
  insert; create; occurrence en una tanda), ya decididos en
  AModosPropios -, para que FragmentoALinea lo niegue por su nombre. '' si
  nada. La escalera estaba en ExecutePatch, en TextEditNucleo y en la tanda
  (D7). }
function OtroModoConFragmento(AHasOld: Boolean; const AOldLine: string; ADelete: Boolean;
  AToLine: Integer; const AModosPropios: string): string;

implementation

uses
  System.Math,
  System.SysUtils,
  System.Classes,
  System.StrUtils,
  System.IOUtils,
  System.JSON,
  // AplicaTanda: el motor de tandas vive aqui desde 2026-09-20
  System.Generics.Collections,
  System.RegularExpressions,
  Winapi.Windows,
  Lsp.Guard,
  Lsp.Texts,
  MCPServer.Serializer, // MotivoEntero / MotivoBooleano: la regla de un parametro, UNA
  Lsp.DesignerBin,
  Lsp.DesignerForma, // EsDesignerFmx: de que marco es un designer
  Lsp.DesignerBinding,
  Lsp.ProjectUnits,
  Lsp.Pascal, // LlavesAnidadas, VistaPascal: el lexico Pascal de la casa
  Lsp.Regex,
  Lsp.Scaffold,
  Lsp.Casa,
  Lsp.TodoONada,
  Lsp.Args,
  Lsp.Mascara,
  System.Character,
  Lsp.Client,
  Lsp.Listas, // PrincipioDeTexto: EL corte de un texto por la cabeza, sin partir un par
  Lsp.Json, // ListaJson: los edits de una tanda, desenvueltos si llegaron dos veces codificados
  Lsp.Lineas,
  Lsp.Extensiones,
  Lsp.Papelera,       // BackupFile, GuardaContenidoActual: las copias de la jaula
  Lsp.DesignerMetaGen, // NoExisteConFuenteParecida: LSP-011 con lo que el IDE tiene (WS-025)
  Lsp.Deteccion,      // DetectEnc, Measure, Auditoria: EL detector de codificacion y la auditoria de unos bytes
  Lsp.Puertas,        // LeeTexto, PatchSaveText, AtomicWrite, EnterFileEdit: las puertas de leer y escribir
  Lsp.Rutas,          // ClaveDeRuta: si el "from" de una entrada es el mismo fichero
  Lsp.AliasDeLaLlamada, // NotaDeAlias: el rango con el nombre que tecleo el agente (1.31.1)
  Lsp.JuicioDeForms,  // JuicioDeLoEscrito, NotaDeUtf8SinBom, AplazaJuicioDeForm: el juicio de un form
  Lsp.ClausulaUses;

const
  MAX_EDITS = 50; // entradas de una tanda
  { LOS campos de una entrada de "edits": los que la tanda lee y los que
    dice EDIT-012. Estaban escritos dos veces (la comprobacion y el
    mensaje), y las descripciones de delphi_edit y delphi_textedit los
    nombran: test_docs_tokens los saca de EDIT-012 y mira que las dos los
    digan todos (4-oct-2026). }
  CAMPOS_DE_UNA_EDICION: array [0 .. 8] of string = ('old', 'new', 'atline',
    'toline', 'delete', 'occurrence', 'fragment', 'from', 'replace');
  { ...y los de su "from": los que lee ResuelveFrom y dice EDIT-141 }
  CAMPOS_DE_FROM: array [0 .. 2] of string = ('path', 'fromline', 'toline');
  MAX_READ_LINES = 400;
  // las directivas de la CABECERA de una rutina: DIRECTIVAS_DE_RUTINA, del
  // lexico (Lsp.Pascal); aqui habia otra lista, sin noreturn ni unsafe
  // SOURCE_EXTS / DESIGNER_EXTS / PROJECT_EXTS: en Lsp.Extensiones

function EcoNumerado(const APath: string; AFrom, ATo: Integer): string;
begin
  try
    Result := ReadNumbered(APath, AFrom, ATo);
  except
    on E: Exception do
      Result := MsgFmt(SN_EDIT_RELECTURA_FALLIDA_FMT, [MaskDriveText('', E.Message)]);
  end;
end;

const
  // el eco de un bloque escrito: entero hasta aqui; mas largo, cabeza y cola
  ECO_MAX_LINEAS = 40;
  ECO_CABEZA = 15;
  ECO_COLA = 5;

function RangoDeEco(AFrom, ATo: Integer; out ACabezaFin, AColaIni: Integer): Boolean;
begin
  ACabezaFin := ATo;
  AColaIni := ATo + 1;
  Result := ATo - AFrom + 1 > ECO_MAX_LINEAS;
  if Result then
  begin
    ACabezaFin := AFrom + ECO_CABEZA - 1;
    AColaIni := ATo - ECO_COLA + 1;
  end;
end;

function NotaDeEcoRecortado(const APath: string; ACabezaFin, AColaIni: Integer): string;
begin
  // la ruta, enmascarada A MANO: delphi_edit y delphi_textedit estan exentos
  // del filtro de salida (su eco es contenido del disco) y lo que COMPONEN
  // ellos pasa por MaskDriveText (la obligacion de TOOLS_ECO, Lsp.Mascara);
  // medido en vivo el 6-nov: salia la letra real
  Result := MsgFmt(SF_EDIT_ECO_RECORTADO_FMT,
    [AColaIni - ACabezaFin - 1, MaskDriveText('', APath), ACabezaFin + 1, AColaIni - 1]);
end;

function EcoDeLoEscrito(const APath: string; AFrom, ATo: Integer): string;
var
  CabezaFin, ColaIni: Integer;
begin
  if not RangoDeEco(AFrom, ATo, CabezaFin, ColaIni) then
    Exit(EcoNumerado(APath, AFrom, ATo));
  Result := EcoNumerado(APath, AFrom, CabezaFin) + #10 +
    NotaDeEcoRecortado(APath, CabezaFin, ColaIni) + #10 + EcoNumerado(APath, ColaIni, ATo);
end;

function ContenidoDeUnitNoValido(const AUnitName, AContent: string): string;
var
  Nombre: string;
  Ini, Largo: Integer;
begin
  Result := '';
  // la cabecera (EL lector: CabeceraDeUnit) y el end., los del CODIGO: con
  // su regex sobre el texto, un 'unit Vieja;' comentado encima negaba la
  // unit por su nombre y un end. comentado pasaba por el final (revision de
  // la 1.10.0, medido con delphi_create kind=unit content=)
  if not CabeceraDeUnit(AContent, Nombre, Ini, Largo) then
    Result := MsgText(SR_CREATE_CONTENT_NOUNIT)
  else if not MismoIdentificador(Nombre, AUnitName) then // (Lsp.Pascal: tambien la caja de un acento)
    Result := MsgFmt(SR_CREATE_CONTENT_NAME_FMT, [Nombre, AUnitName])
  else if not TieneEndFinal(AContent) then
    Result := MsgText(SR_CREATE_CONTENT_NOEND);
  // ni un salto de verdad y si '\n' escritos: el que llama escapo dos veces, y
  // esa es la causa de lo de arriba (solo si no vale: una unit de una linea con
  // un '\n' en una cadena es una unit)
  if (Result <> '') and (Pos('\n', AContent) > 0) and (AContent.IndexOfAny([#10, #13]) < 0) then
    Result := MsgText(SR_CREATE_CONTENT_SALTOS_ESCRITOS);
end;

function ModosQueNoCombinan(const AModos: array of string): string;
var
  Presentes: TArray<string>;
  M: string;
begin
  Result := '';
  Presentes := [];
  for M in AModos do
    if M <> '' then
      Presentes := Presentes + [M];
  if Length(Presentes) > 1 then
    Result := MsgFmt(SR_EDIT_MODOS_NO_COMBINAN_FMT, [string.Join(' + ', Presentes)]);
end;

function EntradaDeFormDenegada(const APath: string; AEscribir: Boolean): string;
begin
  if AEscribir then
  begin
    Result := WriteTargetDenied(APath);
    // y la de LEER: editar un form es leerlo antes, y su cabecera se mira sin mas
    // puerta (IsBinaryDesignerFile). Con solo la de escribir, un enlace duro a un
    // form de fuera contestaba "binario" o la negativa de leer segun su contenido:
    // el oraculo de F1, que vivia tambien aqui (revisores de la 1.30.1)
    if Result = '' then
      Result := ReadPathDenied(APath);
  end
  else
    Result := ReadPathDenied(APath);
  if Result <> '' then
    Exit;
  if not TFile.Exists(APath) then
    // la pista WS-025 de lo que el IDE tiene, solo a quien LEE el form: a quien
    // escribe (set, insert) le llevaria al fuente del IDE (revisores de la 1.31.1)
    Exit(NoEsFichero(APath, (if AEscribir then MsgFmt(SR_NO_EXISTE_FMT, [APath])
      else NoExisteConFuenteParecida(SR_NO_EXISTE_FMT, APath))));
  if not EsRutaDeDesigner(APath) then
    Result := MsgText(SR_DESIGNER_NOT_FORM);
end;

function LineaEsLaDelAncla(const ALinea, AAncla: string; ATalCual: Boolean): Boolean;
begin
  // la sangria no cuenta a NINGUNO de los dos lados desde el 9-oct-2026 (era
  // "la linea TERMINA en el ancla": la sangria del ancla contaba como minima
  // y una tanda escribio en silencio la linea equivocada); el final tampoco
  // desde A15: contaba en el ancla de una linea de Pascal y no en sus bloques
  // ni en delphi_textedit. Ni los BOM de mas de una linea 1 (EmpiezaPorOtroBom), en NINGUNO de los dos lados: no se
  // ven, y el ancla copiada los trae o no segun quien la copie (revisor de la 1.38)
  Result := ALinea.Trim = AAncla.Trim;
  if not Result and not ATalCual and (EmpiezaPorOtroBom(ALinea) or EmpiezaPorOtroBom(AAncla)) then
    Result := SinBomsDeMas(ALinea).Trim = SinBomsDeMas(AAncla).Trim;
end;

function LineasDondeCasaElAncla(const ALines: TArray<string>;
  const AAncla: string): TArray<Integer>;
var
  I: Integer;
begin
  Result := [];
  // las que son el ancla tal cual; sin ninguna, las que lo son sin sus BOM de mas: con la marca en una linea que no es la
  // primera, un ancla limpia casaba con ella y con la suya, y salia repetida (revisor de la 1.38)
  for I := 0 to High(ALines) do
    if LineaEsLaDelAncla(ALines[I], AAncla, True) then
      Result := Result + [I];
  if Length(Result) = 0 then
    for I := 0 to High(ALines) do
      if LineaEsLaDelAncla(ALines[I], AAncla) then
        Result := Result + [I];
end;

function LineaElegida(const AHits: TArray<Integer>; AAtLine: Integer;
  out AIdx: Integer): string;
var
  I: Integer;
begin
  Result := '';
  AIdx := -1;
  if (AAtLine <= 0) and (Length(AHits) = 1) then
  begin
    AIdx := AHits[0];
    Exit;
  end;
  // un atline que no es el de la unica ocurrencia se niega tambien: se
  // ignoraba y se editaba la otra linea (quinta revision)
  for I in AHits do
    if I + 1 = AAtLine then
      AIdx := I;
  if AIdx >= 0 then
    Exit;
  if AAtLine <= 0 then
    Result := MsgFmt(SR_EDIT_ANCLA_NO_UNICA_FMT, [Length(AHits), ListaDeLineas(AHits)])
  else
    Result := MsgFmt(SR_EDIT_LINEA_ESTA_ESE_ANCLA_FMT, [AAtLine, ListaDeLineas(AHits)]);
end;

{ ...y su lector: si AMsg es la negativa de un ancla sin desempate que aparece
  varias veces, la de una linea (la de arriba) o la de un bloque (EDIT-015, de
  ApplyBlockEdit). La pregunta la tanda, para decir cuando la otra copia la
  escribio una entrada anterior (informes de Fable, 27-nov-2026). }
function EsAnclaQueNoEsUnica(const AMsg: string): Boolean;
begin
  Result := EsMsg(AMsg, SR_EDIT_ANCLA_NO_UNICA_FMT) or EsMsg(AMsg, SR_PATCH_BLOCK_AMBIGUOUS_FMT);
end;

function LineaDelAncla(const ALines: TArray<string>; const AHits: TArray<Integer>;
  const AOld: string; AAtLine: Integer; const AFichero: string; out AIdx: Integer): string;
begin
  AIdx := -1;
  if Length(AHits) = 0 then
    // por que no casa: UN texto, con su pista (AnclaPerdida)
    Exit(AnclaPerdida(ALines, AOld, AFichero));
  Result := LineaElegida(AHits, AAtLine, AIdx);
end;

{ Una linea en un informe: ANumero|texto, cortada si es larga, y diciendolo (V189:
  se cortaba a 90 en silencio y parecia la linea entera). El corte, el de toda
  linea citada (Lsp.Listas.LineaCitada; C15 de la 1.26). }
function EcoDeLinea(ANumero: Integer; const ALinea: string): string;
const
  TOPE_DEL_ECO = 90;
begin
  Result := CitaDeLinea(ANumero, LineaCitada(ALinea, TOPE_DEL_ECO));
end;

function LineaEnBlancoDenegada(const ALines: TArray<string>;
  AReales, AAtLine: Integer; const AFichero: string): string;
begin
  Result := '';
  if (AAtLine < 1) or (AAtLine > AReales) then
    Exit(MsgFmt(SR_EDIT_LINEA_EN_BLANCO_NO_EXISTE_FMT, [AFichero, MsgCuenta(SF_CUENTA_LINEAS, AReales), AAtLine]));
  // la misma pregunta que despues elige la linea: la de la regla del motor
  if not LineaEsLaDelAncla(ALines[AAtLine - 1], '') then
    Exit(MsgFmt(SR_EDIT_LINEA_NO_EN_BLANCO_FMT, [AAtLine, AFichero,
      EcoDeLinea(AAtLine, ALines[AAtLine - 1])]));
end;

{ Una antiguedad en palabras para un agente: "12 min", "3 h 05 min",
  "2 dias". Para la vista previa de restore. }
function EdadLegible(ADias: Double): string;
var
  Mins: Int64;
begin
  Mins := Round(ADias * 24 * 60);
  if Mins < 0 then
    Mins := 0;
  if Mins < 60 then
    Result := MsgFmt(SF_EDIT_EDAD_MIN_FMT, [Mins])
  else if Mins < 24 * 60 then
    Result := MsgFmt(SF_EDIT_EDAD_HORAS_MIN_FMT, [Mins div 60, Mins mod 60])
  else
    Result := MsgCuenta(SF_EDIT_EDAD_DIAS_FMT, Mins div (24 * 60));
end;


{ La pista de por que AOld no es una linea del fichero. ADentro = esta
  contenido en alguna linea (entonces no es que no aparezca: es un trozo). }
function PistaAncla(const ALines: TArray<string>; const AOld: string;
  out ADentro: Boolean): string;
var
  I, Mejor, MejorLen, Tope, K: Integer;
  Objetivo, Lt: string;
begin
  Result := '';
  ADentro := False;
  Objetivo := AOld.Trim;
  if Objetivo = '' then
    Exit;
  // 1. un U+FFFD que ninguna linea tiene: el ancla salio de una lectura que
  // rompio los acentos, y eso es lo que hay que arreglar (A15: se negaba
  // antes de buscar y solo en delphi_edit, asi que una linea que lo lleva de
  // verdad no se podia editar). La misma linea con otros blancos alrededor ya
  // no es una pista: los dos extremos no cuentan (LineaEsLaDelAncla)
  if Pos(#$FFFD, Objetivo) > 0 then
  begin
    var EnElFichero := False;
    for I := 0 to High(ALines) do
      if Pos(#$FFFD, ALines[I]) > 0 then
        EnElFichero := True;
    if not EnElFichero then
      Exit(#10 + MsgText(SN_ANCLA_LLEVA_FFFD));
  end;
  // 2. un TROZO de una o mas lineas (las cinco primeras y el "y N mas", por
  // EL compositor de las listas con tope: Lsp.Texts)
  var Citas := TStringList.Create;
  try
    for I := 0 to High(ALines) do
      if ALines[I].Contains(Objetivo) then
        Citas.Add('  ' + CitaDeLinea(I + 1, ALines[I]));
    if Citas.Count > 0 then
    begin
      ADentro := True;
      Exit(#10 + MsgText(SN_ANCLA_CONTIENEN) + #10 +
        string.Join(#10, ConTopeEnLineas(Citas.ToStringArray, 5, SF_EDIT_PISTA_Y_MAS_FMT)));
    end;
  finally
    Citas.Free;
  end;
  // 3. la linea real que mas se le parece por el principio
  Mejor := -1;
  MejorLen := 0;
  for I := 0 to High(ALines) do
  begin
    Lt := ALines[I].Trim;
    if Lt = '' then
      Continue;
    Tope := Length(Lt);
    if Length(Objetivo) < Tope then
      Tope := Length(Objetivo);
    K := 0;
    while (K < Tope) and (Lt[K + 1] = Objetivo[K + 1]) do
      Inc(K);
    if K > MejorLen then
    begin
      MejorLen := K;
      Mejor := I;
    end;
  end;
  if (Mejor >= 0) and (MejorLen >= 12) then
    Result := #10 + MsgFmt(SN_ANCLA_PARECIDA_FMT, [Mejor + 1]) +
      #10'  ' + CitaDeLinea(Mejor + 1, ALines[Mejor]);
end;

function AnclaPerdida(const ALines: TArray<string>;
  const AOld, AFichero: string): string;
var
  Dentro: Boolean;
  Pista: string;
begin
  Pista := PistaAncla(ALines, AOld, Dentro);
  if Dentro then
    Result := MsgFmt(SR_ANCLA_DENTRO_FMT, [AFichero]) + Pista
  else
    Result := MsgFmt(SR_ANCLA_NO_ESTA_FMT, [AFichero, AOld]) + Pista + #10 +
      MsgText(SN_ANCLA_COPIALA);
end;

{ EL escaneo del bloque, escrito una vez. Devuelve el indice 0-based donde
  empieza la ocurrencia pedida (-1 si no esta) y cuantas hay en total. Lo usan
  ApplyBlockEdit e IniciosDelAncla: escribirlo dos veces era precisamente como
  nacio el bug de "occurrence" que este release arregla. }
function BuscaBloque(const ALines, AOldLines: TArray<string>;
  AOccurrence: Integer; out ACuantas: Integer): Integer;
var
  I, J, Vistas: Integer;
  Ok: Boolean;
begin
  Result := -1;
  ACuantas := 0;
  Vistas := 0;
  for I := 0 to Length(ALines) - Length(AOldLines) do
  begin
    Ok := True;
    for J := 0 to High(AOldLines) do
      if not LineaEsLaDelAncla(ALines[I + J], AOldLines[J]) then
      begin
        Ok := False;
        Break;
      end;
    if Ok then
    begin
      Inc(ACuantas);
      Inc(Vistas);
      if (AOccurrence > 0) and (Vistas = AOccurrence) then
      begin
        Result := I;
        ACuantas := 1;
        Exit;
      end;
      if AOccurrence = 0 then
        Result := I;
    end;
  end;
end;

{ Normaliza un ancla de bloque: sin CRLF y sin la linea vacia final que pone
  el editor de quien llama. }
function LineasDelAncla(const AOld: string): TArray<string>;
begin
  Result := SplitToLines(AOld); // el troceador del motor: un CR suelto es salto
  while (Length(Result) > 1) and (Result[High(Result)].Trim = '') do
    SetLength(Result, Length(Result) - 1);
end;


function LineasDeNew(const ANew: string): TArray<string>;
begin
  // las de delphi_read: el salto final cierra la ultima linea (V87 de la
  // 1.23.1: se troceaba aqui a mano con la misma regla)
  Result := LineasDelTexto(ANew);
  if Length(Result) = 0 then
    Result := [''];  // '' es una linea vacia, no ninguna
end;

// El aviso (no bloquea) para un comentario de llave con otra llave dentro que
// TOCA lo escrito en un fuente Pascal. ATexto: el fichero RESULTANTE entero;
// ADesde: el indice (0-based) de la primera linea escrita y ACuantas cuantas
// (0 = la edicion solo quito: se mira la juntura, la de antes y la de
// despues). Miraba solo el texto nuevo, y una linea escrita en MEDIO de un
// comentario de llaves de varias lineas -con un {$I} citado, o una llave- no
// avisaba: la llave que lo abre estaba en otra linea (medido el 9-oct-2026,
// en la suelta y en la tanda; dcc dio E2029). UN sitio para los dos motores
// de delphi_edit (el de una linea y el de bloque) y para los que crean.
function AvisosDeLlaves(const APath, ATexto: string; ADesde, ACuantas: Integer): TArray<string>;
var
  Fines: TArray<Integer>;
begin
  Result := [];
  if not EsRutaDeFuente(APath) then // (.lpr no llegaba: ExecutePatch lo niega)
    Exit;
  var Desde := ADesde;         // 0-based
  var Hasta := ADesde + ACuantas - 1;
  var Inicios := LlavesAnidadas(ATexto, Fines); // 1-based
  for var K := 0 to High(Inicios) do
    if ACuantas <= 0 then
    begin
      // solo se quito: el que ABARCA la juntura (empieza en la de arriba o
      // antes y acaba en la de abajo o despues), que es el que el borrado
      // pudo formar; uno viejo pegado a ella no (revisor de la noche, B-1)
      if (Inicios[K] - 1 <= ADesde - 1) and (Fines[K] - 1 >= ADesde) then
        Result := Result + [MsgFmt(SN_AVISO_LLAVE_ANIDADA_FMT, [Inicios[K]])];
    end
    else if (Inicios[K] - 1 <= Hasta) and (Fines[K] - 1 >= Desde) then
      Result := Result + [MsgFmt(SN_AVISO_LLAVE_ANIDADA_FMT, [Inicios[K]])];
end;

function ConAvisosDeLlaves(const AMsg, APath, ANuevo: string): string;
begin
  Result := AMsg;
  for var Aviso in AvisosDeLlaves(APath, ANuevo, 0, MaxInt) do
    Result := Result + #10 + Aviso;
end;

{ EL "vaciame el fichero" por la puerta de al lado (EDIT-019): un tramo de la
  primera linea a la ultima de las ATotal reales. Estas tools no reescriben un
  fichero entero; lo preguntan el rango (RangoHasta) y el ancla de bloque
  (ApplyBlockEdit), que lo dejaba pasar: un bloque con todas sus lineas y un
  new lo reescribia (Hermes, completo de la 1.29). AQue: SF_RANGO_TODO o
  SF_BLOQUE_TODO. }
function TodoElFicheroDenegado(AIni0, AFin0, ATotal: Integer; const AQue: string): string;
begin
  Result := '';
  if (AIni0 = 0) and (AFin0 >= ATotal - 1) then
    Result := MsgFmt(SR_RANGE_WHOLE_FMT, [AQue, ATotal]);
end;

function ApplyBlockEdit(const APath, AOld, ANew: string;
  AOccurrence: Integer; AAtLine: Integer): string;
var
  Enc, Text, Eol: string;
  Lines, OldLines, NewLines: TArray<string>;
  I, J, Hit, Count: Integer;
begin
  Text := PatchLoadText(APath, Enc);
  Eol := SaltoDominante(Text); // el de todos (era otra copia de "CRLF si hay alguno")
  Lines := SplitToLines(Text); // un CR suelto es salto (daba EDIT-098 en un
                               // fichero de solo CR; octava revision)
  OldLines := LineasDelAncla(AOld);
  // ...y con un new vacio lo que se queria era QUITAR la linea: se dice como
  // (D12 de la 1.29.3: opencode, 17-nov, lo leyo como "mandala tal cual" y
  // un new vacio solo la deja en blanco)
  if Length(OldLines) < 2 then
    Exit(MsgText(SR_PATCH_BLOCK_SHORT) +
      IfThen(ANew.Trim = '', MsgText(SF_PATCH_BLOCK_SHORT_QUITAR), ''));
  if AAtLine > 0 then
  begin
    // Linea YA resuelta por quien llama. Una tanda la resuelve contra el
    // fichero ORIGINAL y la arrastra segun las entradas anteriores anaden o
    // quitan lineas; volver a contar ocurrencias aqui, sobre el fichero ya
    // mutado, es el bug de "occurrence" por su tercera puerta - la de las
    // anclas de BLOQUE, que se quedo abierta cuando se cerraron las otras
    // dos (2026-09-20). Aqui solo se comprueba que el bloque SIGUE ahi.
    Hit := AAtLine - 1;
    Count := 1;
    if (Hit < 0) or (Hit + Length(OldLines) > Length(Lines)) then
      Hit := -1
    else
      for J := 0 to High(OldLines) do
        if not LineaEsLaDelAncla(Lines[Hit + J], OldLines[J]) then
        begin
          Hit := -1;
          Break;
        end;
  end
  else
    Hit := BuscaBloque(Lines, OldLines, AOccurrence, Count);
  if Hit < 0 then
  begin
    // Y QUE linea del bloque no esta, con la misma pista que un ancla de
    // una linea: "no encuentro el bloque" a secas mandaba a comparar
    // todas a ojo.
    var Falta := '';
    for J := 0 to High(OldLines) do
    begin
      var Esta := False;
      for I := 0 to High(Lines) do
        if LineaEsLaDelAncla(Lines[I], OldLines[J]) then
        begin
          Esta := True;
          Break;
        end;
      if not Esta then
      begin
        var Dentro: Boolean;
        Falta := #10 + MsgFmt(SN_BLOQUE_LINEA_FALTA_FMT, [J + 1, OldLines[J].Trim]) +
          PistaAncla(Lines, OldLines[J], Dentro);
        Break;
      end;
    end;
    Exit(MsgFmt(SR_PATCH_BLOCK_MISSING_FMT,
      [Length(OldLines), OldLines[0].Trim]) + Falta);
  end;
  if Count > 1 then
    Exit(MsgFmt(SR_PATCH_BLOCK_AMBIGUOUS_FMT, [Count, OldLines[0].Trim]));
  // un bloque con TODAS las lineas reales, como el rango de la primera a la
  // ultima: nada se escribe
  Result := TodoElFicheroDenegado(Hit, Hit + Length(OldLines) - 1, CuantasLineasReales(Lines),
    MsgText(SF_BLOQUE_TODO));
  if Result <> '' then
    Exit;
  NewLines := LineasDeNew(ANew);
  // El compositor de todos (CambiaLineasEnSuTexto): las lineas nuevas sobre
  // las del bloque, cada linea de fuera con SU salto y el salto final tal
  // cual. Montado a mano, un bloque que llegaba a la ultima linea de un
  // fichero sin salto final se lo anadia (decima revision), y unido con el
  // dominante un fichero mixto salia entero a ese salto (1.18.2). Un new
  // vacio quita el bloque: no deja una linea en blanco
  var Nuevas := NewLines;
  if (Length(NewLines) = 1) and (NewLines[0] = '') then
    Nuevas := nil;
  var Joined := CambiaLineasEnSuTexto(Text, Hit, Length(OldLines), Nuevas, Eol);
  // Nada cambia (el bloque ya dice eso): no se escribe ni se copia, y se
  // dice, como la edicion de una linea. Reescribia el fichero identico y
  // la tanda contestaba APPLIED (septima revision: la tercera puerta)
  if Joined = Text then
    Exit(MsgFmt(SN_EDIT_SIN_CAMBIOS_FMT, [Hit + 1, TPath.GetFileName(APath)]));
  PatchSaveText(APath, Joined, Enc);
  Result := MsgFmt(SN_PATCH_BLOCK_OK_FMT, [Length(OldLines), Hit + 1]);
  // el fichero que queda, y lo escrito en el: las lineas nuevas desde Hit (un
  // new vacio quita el bloque: solo la juntura)
  var Escritas := Length(Nuevas);
  for var Aviso in AvisosDeLlaves(APath, Joined, Hit, Escritas) do
    Result := Result + #10 + Aviso;
  // (el form lo juzga quien agrupa, una vez, sobre lo que quedo escrito: su
  // unico llamador es AplicaTanda, que siempre aplaza - H6; el juicio que
  // habia aqui era codigo muerto, W11 del revisor de cierre)
end;

function FragmentoALinea(const APath, AFrag, ANew: string; AAtLine: Integer;
  const AOtros: string; out AOld, ANewLine: string): string;
var
  Enc, Linea: string;
  Lines: TArray<string>;
  Veces, P: Integer;
begin
  Result := '';
  AOld := '';
  ANewLine := '';
  if AOtros <> '' then
    Exit(MsgFmt(SR_FRAG_MIXED_FMT, [AOtros]));
  if AAtLine <= 0 then
    Exit(MsgText(SR_FRAG_NEEDS_ATLINE));
  // (un U+FFFD no se niega aqui: el que la linea lleva se cambia como otro
  // caracter, y el de una lectura rota lo dice la negativa de "no esta", E3
  // de A15)
  if AFrag = '' then
    Exit(MsgText(SR_FRAG_EMPTY));
  // el TROZO es de una linea; el "new" puede llevar saltos y parte la linea ahi:
  // es como se anade una linea detras de una de miles de caracteres sin pegarla
  // entera de ancla (sesion de Opus en la VM, 30-nov-2026: un Pendientes.md con
  // filas de tabla larguisimas acabo editado con el Edit local, EDIT-004 x5)
  if TieneSalto(AFrag) then
    Exit(MsgText(SR_FRAG_MULTILINE));
  // new == fragment ya no es un error (EDIT-009): la linea sale igual y el
  // motor lo dice como la edicion suelta, UNCHANGED (EDIT-113)
  // Los rechazos de aqui ENSENAN la linea: que no sea la de un fichero que
  // este token no puede leer. La puerta ya lo mira; esto es el cinturon.
  Result := ReadPathDenied(APath);
  if Result <> '' then
    Exit;
  if not TFile.Exists(APath) then
    Exit(NoEsFichero(APath, MsgFmt(SR_PATCH_EDITS_NOFILE_FMT, [APath])));
  Lines := LineasDelTexto(PatchLoadText(APath, Enc));
  if AAtLine > Length(Lines) then
    Exit(MsgFmt(SR_FRAG_BEYOND_FMT,
      [AAtLine, TPath.GetFileName(APath), Length(Lines)]));
  Linea := Lines[AAtLine - 1];
  Veces := 0;
  P := Pos(AFrag, Linea);
  while P > 0 do
  begin
    Inc(Veces);
    P := Pos(AFrag, Linea, P + 1); // solapadas tambien cuentan: "aa" en "aaa"
  end;
  if Veces = 0 then
    Exit(MsgFmt(SR_FRAG_NOTFOUND_FMT, [AFrag, AAtLine, CitaDeLinea(AAtLine, Linea)]) +
      IfThen(Pos(#$FFFD, AFrag) > 0, #10 + MsgText(SN_ANCLA_LLEVA_FFFD)));
  if Veces > 1 then
    Exit(MsgFmt(SR_FRAG_SEVERAL_FMT, [AFrag, Veces, AAtLine, CitaDeLinea(AAtLine, Linea)]));
  P := Pos(AFrag, Linea);
  AOld := Linea;
  ANewLine := Copy(Linea, 1, P - 1) + ANew +
    Copy(Linea, P + Length(AFrag), MaxInt);
end;

function RangoHasta(const APath: string;
  ATarget0, AToLine, ATotal: Integer; out AFin: Integer): string;
begin
  Result := '';
  AFin := ATarget0;      // sin rango, el ancla es ella sola
  if AToLine <= 0 then
    Exit;
  if AToLine - 1 < ATarget0 then
    Exit(MsgFmt(SR_RANGE_BACKWARDS_FMT, [AToLine, ATarget0 + 1]) + NotaDeAlias(['toline']));
  if AToLine > ATotal then
    Exit(MsgFmt(SR_RANGE_BEYOND_FMT,
      [AToLine, TPath.GetFileName(APath), MsgCuenta(SF_CUENTA_LINEAS, ATotal)]) + NotaDeAlias(['toline']));
  // Un rango de la primera a la ultima es "vaciame el fichero" por otra
  // puerta, y estas tools ya rechazan reescribirlo entero. La puerta de al
  // lado es justo donde se cuelan los agujeros (medido tres veces el
  // 2026-09-20), asi que se cierra aqui, con el mismo criterio.
  Result := TodoElFicheroDenegado(ATarget0, AToLine - 1, ATotal, MsgText(SF_RANGO_TODO));
  if Result <> '' then
    Exit;
  AFin := AToLine - 1;
end;

{ Un campo entero de una entrada de "edits", por la MISMA regla que un
  parametro de la llamada (TMCPSerializer.MotivoEntero): 0 si no viene o es
  null. Se valida antes en el repaso de claves, asi que aqui ya vale. }
function EnteroDeEntrada(O: TJSONObject; const AClave: string): Integer;
var
  V: TJSONValue;
  I64: Int64;
begin
  Result := 0;
  V := O.Values[AClave];
  if (V = nil) or (V is TJSONNull) then
    Exit;
  if TMCPSerializer.MotivoEntero(V, High(Integer), I64) = '' then
    Result := Integer(I64);
end;

{ El booleano de una entrada, por la misma regla (MotivoBooleano). }
function BooleanoDeEntrada(O: TJSONObject; const AClave: string): Boolean;
var
  V: TJSONValue;
begin
  Result := False;
  V := O.Values[AClave];
  if (V = nil) or (V is TJSONNull) then
    Exit;
  if TMCPSerializer.MotivoBooleano(V, Result) <> '' then
    Result := False;
end;

const
  // la sangria de lo que va DEBAJO de una fila de la tanda: las lineas de su
  // negativa y el eco de la linea releida
  SANGRIA_FILA = '     ';

{ Una fila de la tanda que no es un OK: '  N: texto' (la entrada que cayo y
  sus avisos), con los saltos del texto sangrados (ConSalto), no pegados con
  blancos: una cita del disco ('  15|texto') es una linea suya, y el
  enmascarador la deja tal cual (4-oct-2026). Sin salto final: quien la
  escribe pone un #10 (con AppendLine, CRLF en Windows, el eco mezclaba los
  dos; test_round34). Los cuatro sitios de la tanda que la escribian llevaban
  cada uno su forma, y uno la llevaba en el catalogo. }
function FilaDeEntrada(N: Integer; const ATexto: string): string;
begin
  Result := Format('  %d: %s', [N, ConSalto(ATexto, #10 + SANGRIA_FILA)]);
end;

{ La ESTRUCTURA de un fuente despues de escribirlo: '' si sigue en pie, o el
  aviso. EDIT-085: tenia su end. y ya no tiene ninguno. EDIT-086: lo que hay
  detras del PRIMER end. - el final: el compilador no lee mas alla - ha
  cambiado y no esta vacio (un end. pegado a media unidad, codigo escrito
  detras). Los end. son los del CODIGO (un end. comentado contaba, la cuenta
  salia 2 y no se miraba nada: censo del lexico, 2-oct-2026), por EL lector
  (Lsp.Pascal.EndsConPunto: el que iba solo en su linea hacia gritar BROKEN
  STRUCTURE sobre un 'program P; begin end.' que compila, 10-oct-2026). Y
  RELATIVA: lo que ya estaba detras (notas sin comentar) no avisa mientras no
  cambie; avisaba en cada edicion de ese fichero y en una tanda que no
  escribia nada, con la orden de deshacer (revisor 8, 10-oct-2026). La
  pregunta la edicion suelta (DoEdit) sobre lo que acaba de escribir y la
  tanda (AplicaTanda) sobre el fichero ENTERO al acabar: una entrada que abre
  un (* y la siguiente que lo cierra dejaban a mitad de tanda un estado roto
  que el fichero final no tiene (2.5 de la 1.18.0). }
function AvisoDeEstructura(const AAntes, ADespues: string): string;
begin
  Result := '';
  var VistaAntes := CodigoPascal(AAntes);
  var VistaDespues := CodigoPascal(ADespues);
  var EA := EndsConPunto(VistaAntes);
  var ED := EndsConPunto(VistaDespues);
  if Length(EA) = 0 then
    Exit;
  if Length(ED) = 0 then
    Exit(MsgFmt(SN_EDIT_ESTRUCTURA_ROTA_END_FMT, [0]));
  var Detras := Copy(VistaDespues, ED[0].Fin, MaxInt).Trim;
  if (Detras <> '') and (Detras <> Copy(VistaAntes, EA[0].Fin, MaxInt).Trim) then
    Result := MsgText(SN_EDIT_ESTRUCTURA_ROTA_ULTIMA);
end;

function SinEndFinalDenegado(const APath, AAntes, ADespues: string): string;
begin
  Result := '';
  // la misma pregunta que la primera de AvisoDeEstructura, que sigue avisando
  // despues donde nadie niega antes (los insert de delphi_edit, con el juicio
  // aplazado entre sus dos pasos)
  if TieneEndFinal(AAntes) and not TieneEndFinal(ADespues) then
    Result := MsgFmt(SR_EDIT_SIN_END_FINAL_FMT, [TPath.GetFileName(APath)]);
end;

function LineaQueSustituye(const ALines: TArray<string>; const AAncla: string; AAtLine: Integer): Integer;
begin
  if AAtLine > 0 then
    Exit(AAtLine);
  Result := 0;
  if AAncla = '' then
    Exit;
  var Donde := IniciosDelAncla(ALines, AAncla);
  if Length(Donde) = 1 then
    Result := Donde[0] + 1;
end;

function IniciosDelAncla(const ALines: TArray<string>; const AAncla: string): TArray<Integer>;
var
  Ancla: TArray<string>;
  K, Inicio, Cuantas: Integer;
begin
  Ancla := LineasDelAncla(AAncla); // normalizada: sin la linea vacia final
  if Length(Ancla) = 1 then
    Exit(LineasDondeCasaElAncla(ALines, Ancla[0]));
  Result := [];
  K := 1;
  repeat
    Inicio := BuscaBloque(ALines, Ancla, K, Cuantas);
    if Inicio >= 0 then
      Result := Result + [Inicio];
    Inc(K);
  until (Inicio < 0) or (K > 500);
end;

{ La guarda de occurrence (David, 9-oct-2026): con un ancla que TRAE
  sangria, la linea que eligio occurrence -contando sin la sangria- tiene que
  llevar ESA sangria, comparada exacta (un tabulador no son cuatro espacios).
  Si no, la negativa con las candidatas: la de occurrence y las coincidencias
  del MOTOR (la regla de cada tool; en un bloque, sus inicios) que llevan la
  sangria del ancla, cada una con su numero de occurrence, para contestar a la
  primera. Nunca se escribe en la "probable": la sangria como desempate
  callado seria adivinar otra vez. La sangria la dice la primera linea CON
  TEXTO del ancla (una en blanco no lleva). Con una sola coincidencia no hay
  nada que elegir y no salta (como la misma edicion sin occurrence). '' = pasa. }
function GuardaDeSangria(const ALines: TArray<string>; const AAncla: string;
  AEntrada, ANth, ALinea: Integer): string;
var
  Ancla: TArray<string>;
  Inicios: TArray<Integer>;
  Sangria, Lista, Resto: string;
  J, K, N: Integer;
begin
  Result := '';
  if (AAncla = '') or (ALinea < 1) or (ALinea > Length(ALines)) then
    Exit;
  Ancla := LineasDelAncla(AAncla);
  J := 0;
  while (J < High(Ancla)) and (Ancla[J].Trim = '') do
    Inc(J);
  Sangria := '';
  if Ancla[J].Trim <> '' then
    Sangria := LeadingWhite(Ancla[J]);
  if (Sangria = '') or (ALinea - 1 + J > High(ALines)) or
     (LeadingWhite(ALines[ALinea - 1 + J]) = Sangria) then
    Exit;
  // todas las coincidencias del motor, en su orden: el de occurrence (el
  // ancla normalizada: una de una linea que acaba en salto no casaba con
  // nada cruda, y la negativa era la de un bloque corto; revisor propio)
  Inicios := IniciosDelAncla(ALines, AAncla);
  if Length(Inicios) <= 1 then
    Exit;
  // cada una citada por su linea CON TEXTO (la J del ancla): la primera de un
  // bloque que empieza en blanco no orientaba nada; y las que no caben en la
  // lista, con sus K, que si no no se pueden elegir (revisor propio)
  N := 0;
  Lista := '';
  var Restantes: TArray<Integer> := [];
  for K := 0 to High(Inicios) do
    if (Inicios[K] + J <= High(ALines)) and (LeadingWhite(ALines[Inicios[K] + J]) = Sangria) then
    begin
      Inc(N);
      if N <= 5 then
        Lista := Lista + '  ' + MsgFmt(SF_PATCH_SANGRIA_CANDIDATA_FMT,
          [Inicios[K] + J + 1, K + 1, CitaDeLinea(Inicios[K] + J + 1, ALines[Inicios[K] + J])]) + #10
      else
        Restantes := Restantes + [K];
    end;
  // las demas, por EL compositor de una lista de numeros para el agente (ListaDeLineas: de
  // 0-based a 1-based, "4, 6"; aqui estaba su gemelo, P5 de los revisores de la 1.35)
  Resto := ListaDeLineas(Restantes);
  if N > 5 then
    Lista := Lista + MsgFmt(SF_PATCH_SANGRIA_MAS_FMT, [N - 5, Resto]) + #10;
  if N = 0 then
    Lista := MsgText(SF_PATCH_SANGRIA_NINGUNA);
  Result := MsgFmt(SR_PATCH_OCCURRENCE_SANGRIA_FMT, [AEntrada, ANth, ALinea + J,
    '  ' + MsgFmt(SF_PATCH_SANGRIA_CANDIDATA_FMT, [ALinea + J, ANth,
      CitaDeLinea(ALinea + J, ALines[ALinea - 1 + J])]),
    Lista.TrimRight([#10])]);
end;

{ Por que AValor, el de un campo entero de una entrada de lote o de su "from", no
  vale (la regla de un parametro entero, TMCPSerializer.MotivoEntero), o '' si
  vale, falta o es null. UNA regla para los dos sitios que la escribian (revisores
  de la 1.30.1). }
function MotivoDeEnteroDeEntrada(AValor: TJSONValue): string;
begin
  Result := '';
  if (AValor = nil) or (AValor is TJSONNull) then
    Exit;
  var I64: Int64;
  Result := TMCPSerializer.MotivoEntero(AValor, High(Integer), I64);
end;

{ Una entrada de lote con "from" (informes de Fable, 26 y 27-nov-2026: mudar 1.150 y
  932 lineas de una unidad a otra obligaba a reteclearlas, que es justo donde se cuela
  una errata, y la garantia de que nada cambio la ponia un diff fuera del MCP): sus
  lineas fromline..toline de "path", leidas del DISCO por LA puerta de leer - las de
  este mismo fichero, como estaba ANTES del lote (ALineasAntes), para que mover un
  bloque y borrar su sitio vaya en una tanda -, con las sustituciones literales de
  "replace", son su "new"; si la entrada trae "new", van en su linea MARCA_DE_FROM. Deja
  "new" puesto y quita "from" y "replace": lo de despues es el lote de siempre (sus
  puertas, su codificacion, su eco, su vuelta atras). '' y ANota (lo que tomo), o la
  negativa. La ruta de dentro de "edits" no la ve la puerta de la llamada: se juzga
  aqui, y llega con su letra virtual (ExpandDriveValue). }
function ResuelveFrom(AEntrada: TJSONObject; AN: Integer; const APath: string;
  const ALineasAntes: TArray<string>; out ANota: string): string;
var
  F, R: TJSONValue;
  Ruta, Texto, Hechas: string;
  Desde, Hasta: Integer;
  Lineas, Tomadas, Nuevas, Final: TArray<string>;
begin
  Result := '';
  ANota := '';
  F := AEntrada.GetValue('from');
  R := AEntrada.GetValue('replace');
  if F = nil then
  begin
    if R <> nil then
      Result := MsgFmt(SR_PATCH_FROM_REPLACE_FMT, [AN]);
    Exit;
  end;
  if AEntrada.GetValue('fragment') <> nil then
    Exit(MsgFmt(SR_PATCH_FROM_NO_VA_FMT, [AN, 'fragment']));
  if BooleanoDeEntrada(AEntrada, 'delete') then
    Exit(MsgFmt(SR_PATCH_FROM_NO_VA_FMT, [AN, 'delete']));
  if not (F is TJSONObject) then
    Exit(MsgFmt(SR_PATCH_FROM_FORMA_FMT, [AN]));
  // sus claves y sus enteros, por las reglas de la entrada (ClaveQueNoVa y
  // MotivoEntero): un "toLine" o un "toline": "24x" se leian como que no
  // estaban y tomaba UNA linea en silencio (F6 de la 1.30.1, medido en vivo)
  var OtrasAjenas: TArray<string>;
  var Ajena := ClaveQueNoVa(TJSONObject(F), CAMPOS_DE_FROM, OtrasAjenas);
  if Ajena <> '' then
    Exit(MsgFmt(SR_PATCH_FROM_CLAVE_FMT, [AN, Ajena, TambienDesconocidos(OtrasAjenas),
      string.Join(', ', CAMPOS_DE_FROM)]));
  for var Clave in TArray<string>.Create('fromline', 'toline') do
  begin
    var Motivo := MotivoDeEnteroDeEntrada(TJSONObject(F).GetValue(Clave));
    if Motivo <> '' then
      Exit(MsgFmt(SR_PATCH_EDIT_VALOR_FMT, [AN, 'from.' + Clave, Motivo]));
  end;
  Desde := EnteroDeEntrada(TJSONObject(F), 'fromline');
  if not TJSONObject(F).TryGetValue<string>('path', Ruta) or (Desde = 0) then
    Exit(MsgFmt(SR_PATCH_FROM_FORMA_FMT, [AN]));
  // sin toline (o null), una linea. Un 0 ESCRITO es un rango al reves, no un "no
  // vino": EnteroDeEntrada da 0 en los dos casos, y "toline": 0 tomaba UNA linea
  // en silencio, lo que F6 quitaba (revisores de la 1.30.1)
  var VHasta := TJSONObject(F).GetValue('toline');
  if (VHasta = nil) or (VHasta is TJSONNull) then
    Hasta := Desde
  else
    Hasta := EnteroDeEntrada(TJSONObject(F), 'toline');
  Ruta := ExpandDriveValue(Ruta.Trim);
  // completa, por LA pregunta (EsRutaAbsoluta): IsPathRooted daba por buenas \x y X:y,
  // que se resolverian contra el proceso del servidor
  if not EsRutaAbsoluta(Ruta) then
    Exit(MsgFmt(SR_PATCH_FROM_FORMA_FMT, [AN]));
  // del mismo fichero, como estaba antes del lote; de otro, por la puerta de leer
  if (ALineasAntes <> nil) and (ClaveDeRuta(TPath.GetFullPath(Ruta)) = ClaveDeRuta(TPath.GetFullPath(APath))) then
    Lineas := ALineasAntes
  else
    try
      Lineas := LineasDelTexto(LeeTexto(Ruta, [ltJaula]));
    except
      on E: Exception do
        Exit(E.Message);
    end;
  if (Desde < 1) or (Hasta < Desde) or (Hasta > Length(Lineas)) then
    Exit(MsgFmt(SR_PATCH_FROM_RANGO_FMT, [AN, Desde, Hasta, Ruta, Length(Lineas)]));
  Tomadas := Copy(Lineas, Desde - 1, Hasta - Desde + 1);
  Texto := string.Join(#10, Tomadas);
  Hechas := '';
  if R <> nil then
  begin
    if not (R is TJSONArray) then
      Exit(MsgFmt(SR_PATCH_FROM_REPLACE_FMT, [AN]));
    for var Par in TJSONArray(R) do
    begin
      if not (Par is TJSONArray) or (TJSONArray(Par).Count <> 2) or
         not (TJSONArray(Par).Items[0] is TJSONString) or not (TJSONArray(Par).Items[1] is TJSONString) or
         (TJSONArray(Par).Items[0].Value = '') then
        Exit(MsgFmt(SR_PATCH_FROM_REPLACE_FMT, [AN]));
      var Viejo := TJSONArray(Par).Items[0].Value;
      var Nuevo := TJSONArray(Par).Items[1].Value;
      var Veces := 0;
      var P := Texto.IndexOf(Viejo);
      while P >= 0 do
      begin
        Inc(Veces);
        P := Texto.IndexOf(Viejo, P + Length(Viejo));
      end;
      if Veces = 0 then
        Exit(MsgFmt(SR_PATCH_FROM_REPLACE_NADA_FMT, [AN, Viejo, Desde, Hasta, Ruta]));
      Texto := Texto.Replace(Viejo, Nuevo, [rfReplaceAll]);
      if Hechas <> '' then
        Hechas := Hechas + ', ';
      Hechas := Hechas + MsgFmt(SF_PATCH_FROM_UNA_SUSTITUCION_FMT,
        [Viejo, Nuevo, MsgCuenta(SF_CUENTA_VECES, Veces)]);
    end;
  end;
  Nuevas := SplitToLines(Texto); // con la fantasma: una ultima en blanco es una linea
  // con "new", en su linea MARCA_DE_FROM (una, y entera); sin el, las lineas solas
  var NewV := AEntrada.GetValue('new');
  if (NewV is TJSONString) then
  begin
    var DeNew := SplitToLines(NewV.Value);
    // el salto final de un new cierra su ultima linea, no abre otra (LineasDeNew)
    if (Length(DeNew) > 1) and (DeNew[High(DeNew)] = '') then
      SetLength(DeNew, Length(DeNew) - 1);
    var Marcas := 0;
    Final := [];
    for var L in DeNew do
      if L.Trim = MARCA_DE_FROM then
      begin
        Inc(Marcas);
        Final := Final + Nuevas;
      end
      else
        Final := Final + [L];
    if Marcas <> 1 then
      Exit(MsgFmt(SR_PATCH_FROM_SIN_MARCA_FMT, [AN, Marcas]));
  end
  else
    Final := Nuevas;
  // el salto final de un new no es una linea (LineasDeNew): una ultima linea en
  // blanco de lo tomado se dice con otro
  Texto := string.Join(#10, Final);
  if (Length(Final) > 0) and (Final[High(Final)] = '') then
    Texto := Texto + #10;
  AEntrada.RemovePair('new').Free;
  AEntrada.AddPair('new', Texto);
  AEntrada.RemovePair('from').Free;
  AEntrada.RemovePair('replace').Free;
  // la ruta, enmascarada a mano: delphi_edit y delphi_textedit son TOOLS_ECO y su
  // respuesta de exito no pasa por el filtro de salida (Lsp.Mascara); salia la letra real
  ANota := MsgFmt(SN_PATCH_FROM_TOMADAS_FMT, [AN, Desde, Hasta, MaskDriveText('', Ruta),
    MsgCuenta(SF_CUENTA_LINEAS, Hasta - Desde + 1),
    IfThen(Hechas = '', '', MsgFmt(SF_PATCH_FROM_SUSTITUCIONES_FMT, [Hechas]))]);
end;

{ El eco de UNA entrada de una tanda, citado de ALineas (el fichero, con
  AReales lineas de verdad): su primera linea escrita y, si escribio varias,
  hasta cual; la que quito lineas al final, donde; '' sin eco (AIni < 0, o
  fuera del fichero). En un form, en que objeto cayo (V148). Lo componen la
  fila de cada momento y la del fichero final (S4 de la 1.32). }
function EcoDeEntrada(const APath: string; const ALineas: TArray<string>;
  AReales, AIni, AFin: Integer; AQuitada: Boolean): string;
begin
  Result := '';
  if AQuitada then
    Exit(MsgFmt(SF_EDIT_LINEA_QUITADA_FMT, [AIni + 1]));
  if (AIni < 0) or (AIni >= AReales) then
    Exit;
  Result := EcoDeLinea(AIni + 1, ALineas[AIni]);
  if Min(AFin, AReales - 1) > AIni then
    Result := Result + MsgFmt(SF_EDIT_ECO_HASTA_FMT, [Min(AFin, AReales - 1) + 1]);
  if EsRutaDeDesigner(APath) then
  begin
    var Objeto := ObjetoDeLinea(ALineas, AIni);
    if Objeto <> '' then
      Result := Result + MsgFmt(SF_EDIT_EN_OBJETO_FMT, [Objeto]);
  end;
end;

{ LA fila de una entrada de la tanda con su eco detras ('' = sin eco): la
  componen la del momento (AplicaTanda, lo que dice un ROLLBACK) y la final
  (FilasConEcoFinal); el enmascarador cuenta con esta forma (las lineas que
  empiezan por 'N|'). Estaba a mano en los dos (revisor del paisaje de la 1.31.1) }
function FilaConEco(const AFila, AEco: string): string;
begin
  Result := AFila;
  if AEco <> '' then
    Result := Result + '  ->'#10 + SANGRIA_FILA + AEco;
end;

{ Las filas de una tanda APLICADA con el eco de cada entrada citado del
  fichero FINAL, leido una vez (S4 de la 1.32): las lineas que dice son las
  que delphi_read da despues. Si no se relee, AEntonces: las filas con el eco
  de cada momento. }
function FilasConEcoFinal(const APath: string; const AFilas: TArray<string>;
  const AIni, AFin: TArray<Integer>; const AQuitada: TArray<Boolean>;
  const AEntonces: string): string;
var
  Enc: string;
  Fin: TArray<string>;
  Reales: Integer;
  Sb: TStringBuilder;
begin
  try
    Fin := SplitToLines(PatchLoadText(APath, Enc));
  except
    Exit(AEntonces);
  end;
  // la ultima de SplitToLines, vacia, va detras del ultimo salto: no es una linea
  Reales := Length(Fin);
  if (Reales > 0) and (Fin[Reales - 1] = '') then
    Dec(Reales);
  Sb := TStringBuilder.Create;
  try
    for var K := 0 to High(AFilas) do
    begin
      var Eco := EcoDeEntrada(APath, Fin, Reales, AIni[K], AFin[K], AQuitada[K]);
      Sb.Append(FilaConEco(AFilas[K], Eco)).Append(#10);
    end;
    Result := Sb.ToString.TrimRight;
  finally
    Sb.Free;
  end;
end;

function AplicaTanda(const APath, AEditsJson: string;
  const AAplicaUna: TAplicaUnaEdicion): string;
var
  Arr: TJSONArray;
  V: TJSONValue;
  Obj: TJSONObject;
  Foto: TFotoDeFicheros;
  Sb: TStringBuilder;
  Una, Anc, Nue: string;
  N, Fallo, EnLinea: Integer;
  Borra, Aplazado: Boolean;
begin
  Aplazado := False;
  // la lista, desenvuelta si llego codificada dos veces (ListaJson). Lo que no
  // lo sea se rechaza diciendo cuanto llego y como empieza, no solo "no es
  // array", que llevaba al cliente a reenviar lo mismo en bucle.
  Arr := ListaJson(AEditsJson);
  if Arr = nil then
    Exit(MsgFmt(SR_PATCH_EDITS_JSON_FMT,
      [Length(AEditsJson), PrincipioDeTexto(AEditsJson.Trim, 60)]));
  // El cerrojo de escritura para la tanda ENTERA: la rama de bloque escribia
  // sin el, y dos agentes sobre el mismo fichero perdian ediciones con OK
  // (tercera revision, 27-sep-2026, medido en vivo). Recursivo: la edicion
  // suelta que se llama por dentro lo vuelve a tomar sin bloquearse.
  EnterFileEdit;
  try
    if Arr.Count = 0 then
      Exit(MsgText(SR_PATCH_EDITS_EMPTY));
    if Arr.Count > MAX_EDITS then
      Exit(MsgFmt(SR_PATCH_EDITS_TOOMANY_FMT, [MAX_EDITS]));
    if not TFile.Exists(APath) then
      Exit(NoEsFichero(APath, MsgFmt(SR_PATCH_EDITS_NOFILE_FMT, [APath])));
    Foto.Toma([APath]); // la red: el fichero antes de nada
    Sb := TStringBuilder.Create;
    try
      // "occurrence" se resuelve AQUI, UNA VEZ, contra el fichero ORIGINAL, y
      // despues se ARRASTRA segun cada entrada aplicada anade o quita lineas.
      // Recontarlo dentro del bucle, sobre el fichero YA MUTADO, es justo lo
      // contrario de lo que promete la descripcion del parametro ("los
      // numeros de linea SE MUEVEN y occurrence no"): pedir las ocurrencias
      // 1, 2 y 3 dejaba la 2 y la 3 INTERCAMBIADAS, y borrar la 1 y la 2
      // borraba la 1 y la 3 - contestando "OK" a todo. Escribir en el sitio
      // equivocado y decir que fue bien es la peor forma de fallar que tiene
      // una tool de escritura.
      var Ocurr: TArray<Integer>;
      SetLength(Ocurr, Arr.Count);
      // El final de un RANGO es un numero de linea, o sea que se mueve
      // exactamente igual que los demas: se arrastra en el mismo bucle de
      // abajo. Dejarlo fijo seria el bug de "occurrence" otra vez, ahora
      // llevandose por delante lineas que no eran.
      var Hasta: TArray<Integer>;
      SetLength(Hasta, Arr.Count);
      // el fichero de ANTES de la tanda, leido una vez: el de la guarda de
      // sangria y el de las anclas sin desempate (nil si no se puede leer)
      var LineasAntes: TArray<string> := nil;
      try
        var EncG: string;
        LineasAntes := LineasDelTexto(PatchLoadText(APath, EncG));
      except
        LineasAntes := nil;
      end;
      // lo que tomo cada "from", para la respuesta (y EDIT-145: atline y occurrence a la vez)
      var NotasFrom: TArray<string> := [];
      for N := 0 to Arr.Count - 1 do
      begin
        Ocurr[N] := 0;
        Hasta[N] := 0;
        if Arr.Items[N] is TJSONObject then
        begin
          var O2 := TJSONObject(Arr.Items[N]);
          // Un campo que no existe se leia y se tiraba. Se compara SIN ignorar
          // mayusculas a proposito: "Old" tampoco lo lee nadie mas abajo, asi
          // que tampoco puede pasar por bueno (Lsp.Json.ClaveQueNoVa).
          var OtrasAjenas: TArray<string>;
          var Ajena := ClaveQueNoVa(O2, CAMPOS_DE_UNA_EDICION, OtrasAjenas);
          if Ajena <> '' then
            Exit(MsgFmt(SR_PATCH_EDIT_KEY_FMT, [N + 1, Ajena, TambienDesconocidos(OtrasAjenas),
              string.Join(', ', CAMPOS_DE_UNA_EDICION)]));
          for var Par in O2 do
          begin
            // un "new" que llega como objeto se leia como '' y la linea
            // quedaba en blanco contestando OK (tercera revision, medido)
            if MatchStr(Par.JsonString.Value, ['old', 'new', 'fragment']) and
               not (Par.JsonValue is TJSONString) and not (Par.JsonValue is TJSONNull) then
              Exit(MsgFmt(SR_PATCH_EDIT_NO_TEXTO_FMT,
                [N + 1, Par.JsonString.Value]));
            // y los enteros y el booleano, por la regla de un parametro: se
            // leian con un valor por defecto ("delete":"yes" dejaba la linea
            // en blanco, "toline":-1 se ignoraba) contestando OK
            if not (Par.JsonValue is TJSONNull) then
            begin
              var MotivoValor := '';
              if MatchStr(Par.JsonString.Value, ['atline', 'toline', 'occurrence']) then
                MotivoValor := MotivoDeEnteroDeEntrada(Par.JsonValue)
              else if Par.JsonString.Value = 'delete' then
              begin
                var B: Boolean;
                MotivoValor := TMCPSerializer.MotivoBooleano(Par.JsonValue, B);
              end;
              if MotivoValor <> '' then
                Exit(MsgFmt(SR_PATCH_EDIT_VALOR_FMT,
                  [N + 1, Par.JsonString.Value, MotivoValor]));
            end;
          end;
          // "from": lineas del disco como su new, resuelto AQUI y una vez, tras la
          // regla de los tipos; lo de despues ya ve solo un new (informes de Fable, 1.30)
          var NotaFrom: string;
          var MalFrom := ResuelveFrom(O2, N + 1, APath, LineasAntes, NotaFrom);
          if MalFrom <> '' then
            Exit(MalFrom);
          if NotaFrom <> '' then
            NotasFrom := NotasFrom + [NotaFrom];
          Hasta[N] := EnteroDeEntrada(O2, 'toline');
          // un "bloque" que se queda en UNA linea sin su salto final es esa linea,
          // con delete (lo que dice la pista de EDIT-013, que lo mandaba y volvia la
          // misma negativa: revisor del paisaje de la 1.29.3) o con un new que poner
          // (AnclaDeUnaLineaConSalto). Aqui, una vez: lo ven la pasada de las
          // ocurrencias y la de aplicar
          var Old0 := O2.GetValue<string>('old', '');
          var Old1 := AnclaDeUnaLineaConSalto(Old0, O2.GetValue<string>('new', ''),
            BooleanoDeEntrada(O2, 'delete'));
          if Old1 <> Old0 then
          begin
            O2.RemovePair('old').Free;
            O2.AddPair('old', Old1);
          end;
          var Nth := EnteroDeEntrada(O2, 'occurrence');
          // los dos desempates a la vez: manda atline (es explicito: test_round34 B7d/B7f),
          // y se dice; occurrence se callaba (Z2#6 de la 1.35)
          if (Nth > 0) and (EnteroDeEntrada(O2, 'atline') > 0) then
            NotasFrom := NotasFrom + [MsgFmt(SN_PATCH_DOS_DESEMPATES_FMT, [N + 1, EnteroDeEntrada(O2, 'atline')])];
          var Anc2 := O2.GetValue<string>('old', '');
          // occurrence cuenta el TEXTO de un ancla: una linea en blanco no lo
          // tiene, y "aparece 0 veces" enganaba (revisor de la noche, B-3)
          if (Nth > 0) and (Anc2.Trim = '') and (O2.GetValue<string>('fragment', '') = '') then
            Exit(MsgFmt(SR_PATCH_OCURRENCIA_SIN_TEXTO_FMT, [N + 1]));
          if (EnteroDeEntrada(O2, 'atline') = 0) and (Nth > 0) then
          begin
            // Las de BLOQUE tambien: era la tercera puerta del mismo bug y
            // se quedo abierta cuando se cerraron las de una linea.
            // bloque = cualquier salto, un CR suelto tambien (TieneSalto: la
            // misma pregunta que DoEdit; con solo el LF, J12 de la 1.28)
            // por EL lector de las apariciones de un ancla (IniciosDelAncla: de una linea y de
            // bloque), sobre el fichero de ANTES leido una vez (LineasAntes): NthBlockLine y
            // NthOccurrenceLine lo releian en cada entrada y hasta 500 veces en el bucle que
            // cuenta (P4 del revisor del paisaje de la 1.35)
            var Inicios := IniciosDelAncla(LineasAntes, Anc2);
            if Nth <= Length(Inicios) then
              Ocurr[N] := Inicios[Nth - 1] + 1 // 1-based, como atline
            else
              Ocurr[N] := 0;
            // Pedir la ocurrencia 5 de algo que aparece 3 veces devolvia 0,
            // el motor lo leia como "sin desempate" y la edicion caia en la
            // PRIMERA. El parametro que existe para no equivocarse de sitio
            // te llevaba al sitio equivocado, contestando OK.
            if Ocurr[N] = 0 then
            begin
              var Hay := Length(Inicios);
              var Cabeza := PrimerTrozo(Anc2, [#10]).Trim;
              Exit(MsgFmt(SR_PATCH_OCCURRENCE_FMT, [N + 1, Nth,
                PrincipioDeTexto(Cabeza, 60), Hay]));
            end;
            // ...y si el ancla trae sangria, la linea elegida lleva ESA: si no,
            // se dicen las candidatas y no se escribe (la guarda de sangria,
            // David 9-oct-2026; las mismas lineas que cuenta IniciosDelAncla)
            var Guarda := GuardaDeSangria(LineasAntes, Anc2, N + 1, Nth, Ocurr[N]);
            if Guarda <> '' then
              Exit(Guarda);
          end;
          // ...y SIN desempate, el ancla se juzga tambien en el fichero de
          // ANTES de la tanda, el que leyo el agente y donde cuenta
          // occurrence: repetida ahi, la entrada escribia en la que quedase
          // unica cuando le tocaba, contestando OK ("x" en las lineas 4 y 6,
          // la 1 cambia la 6 por occurrence y la 2, sin desempate, caia en la
          // 4: P2 de A15, medido contra r1222af). La que no esta ahi la crea
          // una entrada anterior: se juzga cuando le toque. La primera se
          // juzga en ese mismo fichero, y su negativa es la del motor (EDIT-077,
          // la de un bloque EDIT-015, que dice como desempatar)
          if (N > 0) and (EnteroDeEntrada(O2, 'atline') = 0) and (Nth = 0) and
             (Anc2.Trim <> '') and (O2.GetValue<string>('fragment', '') = '') then
          begin
            var Donde := IniciosDelAncla(LineasAntes, Anc2);
            if Length(Donde) > 1 then
              Exit(MsgFmt(SR_PATCH_ANCLA_REPETIDA_FMT,
                [N + 1, Length(Donde), ListaDeLineas(Donde)]));
          end;
        end;
      end;
      // Dos entradas que apuntan a la MISMA linea. occurrence cuenta sobre el
      // fichero de ANTES de la tanda (por eso no se mueve con las entradas
      // anteriores): pedir "occurrence 1" dos veces, esperando que la segunda
      // sea la siguiente aparicion, deja a la segunda sin ancla a mitad de
      // tanda con un mensaje que no explicaba nada (me paso dos veces el
      // 24-sep-2026 usando el servidor como agente). Se rechaza en la puerta.
      for N := 0 to Arr.Count - 1 do
        for var M := 0 to N - 1 do
          if (Ocurr[N] > 0) and (Ocurr[N] = Ocurr[M]) then
            Exit(MsgFmt(SR_PATCH_OCCURRENCE_DUP_FMT, [M + 1, N + 1, Ocurr[N]]));
      N := 0;
      Fallo := 0;
      var Avisos: TArray<string> := [];
      var SinCambios := 0; // entradas que el motor contesto EDIT-113
      var Causa := ''; // la negativa de la entrada que cayo: da el resultado
      // La ESTRUCTURA (EDIT-085/086) es del fichero entero: la de cada entrada
      // se aparta y se juzga UNA vez al acabar, del original al final
      // (AvisoDeEstructura). Si al final no se puede releer, valen las de
      // las entradas, como antes.
      var DeEstructura: TArray<string> := [];
      // EL ECO de cada entrada se cita del fichero FINAL (S4 de la 1.32): la fila
      // de cada entrada sin su eco y donde escribio - su primera y su ultima
      // linea, 0-based en el fichero tras ESA entrada; -1 sin eco -, arrastradas
      // por las de despues como Ocurr y Hasta. Citado entrada a entrada, el eco
      // de una decia la linea de entonces aunque otra de despues anadiese lineas
      // por encima (EDIT-028 "17|" donde delphi_read daba la 16, test completo de
      // Hermes con qwen4-35b), y una de varias lineas solo ensenaba la primera. Sb
      // sigue con el eco de cada momento: es lo que dice un ROLLBACK, cuyo
      // fichero ya no es el escrito
      var Filas: TArray<string> := [];
      var EcoIni, EcoFin: TArray<Integer>;
      var EcoQuitada: TArray<Boolean>;
      SetLength(EcoIni, Arr.Count);
      SetLength(EcoFin, Arr.Count);
      SetLength(EcoQuitada, Arr.Count);
      for var K := 0 to Arr.Count - 1 do
      begin
        EcoIni[K] := -1;
        EcoFin[K] := -1;
        EcoQuitada[K] := False;
      end;
      var TextoAntes := '';
      try
        var EncAntes: string;
        TextoAntes := PatchLoadText(APath, EncAntes);
      except
        TextoAntes := '';
      end;
      // el juicio del FORM, como el de la estructura, del fichero entero: las
      // entradas no lo hacen, y se hace UNA vez al acabar (H6, abajo). Siempre:
      // un .pas alcanza los forms de su unidad, y a que alcanza lo sabe
      // JuicioDeLoEscrito (una tanda de un .pas juzgaba cada entrada)
      Aplazado := True;
      if Aplazado then
        AplazaJuicioDeForm(True);
      for V in Arr do
      begin
        Inc(N);
        if not (V is TJSONObject) then
        begin
          Fallo := N;
          Sb.Append(FilaDeEntrada(N, MsgText(SF_EDIT_NO_ES_OBJETO))).Append(#10);
          Break;
        end;
        Obj := TJSONObject(V);
        // (si otro proceso cambio el fichero desde la entrada anterior, el escritor no lo pisa y la tanda se
        // deshace: Lsp.Puertas.CambioDesdeLoConocido)
        Anc := Obj.GetValue<string>('old', '');
        Nue := Obj.GetValue<string>('new', '');
        // El antes, para saber DONDE cambio y CUANTO y arrastrar lo pendiente.
        // Se toma para las DOS ramas: antes solo lo hacia la de una linea,
        // porque la de bloque salia por Continue justo encima del arrastre -
        // asi que un bloque que anadia o quitaba lineas NO desplazaba las
        // ocurrencias pendientes. Con las dos ramas juntas el agujero se ve;
        // separadas no se veia.
        var EncTmp: string;
        var AntesL: TArray<string>;
        try
          AntesL := SplitToLines(PatchLoadText(APath, EncTmp));
        except
          AntesL := nil;
        end;
        // Ancla de VARIAS lineas: se sustituye el bloque entero. La regla de
        // "una linea" protege a una edicion suelta, donde un ancla larga es
        // una ocasion larga de equivocarse; dentro de una tanda, donde quien
        // llama sustituye un cuerpo que acaba de copiar, era trabajo puro.
        // MODO FRAGMENTO: la entrada se convierte AQUI, contra el fichero
        // tal como esta en este momento de la tanda, en un ancla de linea
        // completa - y de ahi para abajo es una entrada como las demas.
        var Frag := Obj.GetValue<string>('fragment', '');
        if Frag <> '' then
        begin
          // lo que choca con fragment, por LA escalera (OtroModoConFragmento)
          var Otros := OtroModoConFragmento(Anc <> '', Anc, BooleanoDeEntrada(Obj, 'delete'),
            Hasta[N - 1], IfThen(EnteroDeEntrada(Obj, 'occurrence') > 0, 'occurrence', ''));
          var NueLinea: string;
          var Mal: string;
          // lee el fichero: una excepcion aqui (otro proceso lo tiene) es el
          // fallo de ESTA entrada, con su deshacer; se escapaba sin el
          // (tercera revision, 27-sep-2026)
          try
            Mal := FragmentoALinea(APath, Frag, Nue,
              EnteroDeEntrada(Obj, 'atline'), Otros, Anc, NueLinea);
          except
            on E: Exception do
              Mal := MsgExcepcion(E.ClassName, E.Message);
          end;
          if Mal <> '' then
          begin
            Fallo := N;
            Causa := Mal;
            Sb.Append(FilaDeEntrada(N, Mal)).Append(#10);
            Break;
          end;
          Nue := NueLinea;
        end;
        var EsBloque := TieneSalto(Anc);
        if EsBloque and (Hasta[N - 1] > 0) then
        begin
          Fallo := N;
          Causa := MsgText(SR_RANGE_WITH_BLOCK);
          Sb.Append(FilaDeEntrada(N, MsgText(SR_RANGE_WITH_BLOCK))).Append(#10);
          Break;
        end;
        // Una excepcion es un fallo como otro cualquiera: se saltaba el
        // deshacer y la entrada anterior quedaba escrita - lo mismo que se
        // arreglo en el commit de un changeset y quedo aqui sin arreglar
        // (segunda revision, 27-sep-2026, medido por dos agentes)
        try
          // el atline de la entrada gana, en las dos ramas: el de un BLOQUE no
          // llegaba a ApplyBlockEdit - se ignoraba y, con occurrence, el bloque
          // se contaba sobre el fichero YA mutado (la tercera puerta del bug de
          // occurrence, abierta por atline; revisor propio, 9-oct-2026)
          EnLinea := EnteroDeEntrada(Obj, 'atline');
          if EnLinea = 0 then
            EnLinea := Ocurr[N - 1]; // resuelto arriba y ya desplazado
          Borra := BooleanoDeEntrada(Obj, 'delete');
          if EsBloque then
          begin
            // delete en un bloque, por LA regla de delete: el bloque se va
            // entero y sin new (no se leia, y el bloque pasaba a ser new)
            Una := '';
            if Borra then
              Una := DeleteDeLineaDenegado(True, Anc, Nue, EnLinea);
            if Una = '' then
              Una := ApplyBlockEdit(APath, Anc, Nue,
                EnteroDeEntrada(Obj, 'occurrence'), EnLinea);
          end
          else
          begin
            // el final del rango cuenta como su principio: con atline las dos
            // son lineas del fichero tal como lo dejaron las entradas de antes
            // (atline no se arrastra) y el toline va tal cual lo dio el agente;
            // sin atline, el principio sale del fichero de antes de la tanda y
            // el final se arrastro con el. Con el arrastrado contra un atline
            // tal cual, atline=14 toline=15 tras una insercion de dos lineas
            // borraba hasta la 17 y contestaba APPLIED (revisor de version de
            // la 1.18.0, medido)
            var Fin := Hasta[N - 1];
            if EnteroDeEntrada(Obj, 'atline') > 0 then
              Fin := EnteroDeEntrada(Obj, 'toline');
            Una := AAplicaUna(Anc, Nue, EnLinea, Fin, Borra);
          end;
        except
          on E: Exception do
            Una := MsgExcepcion(E.ClassName, E.Message);
        end;
        // "aparece 2 veces" y en el fichero que leyo el agente aparece UNA: la
        // otra la escribio una entrada anterior de este lote, y la negativa
        // mandaba a releer un fichero donde el ancla es unica (informes de
        // Fable, 27-nov-2026). Se dice y se dice como elegir; no se elige por
        // el: quien quiere editar lo que escribio la anterior caeria en la
        // del original contestando OK
        if EsAnclaQueNoEsUnica(Una) and
           (EnteroDeEntrada(Obj, 'occurrence') = 0) and (EnteroDeEntrada(Obj, 'atline') = 0) and
           (LineasAntes <> nil) then
        begin
          var Donde := IniciosDelAncla(LineasAntes, Anc);
          if Length(Donde) = 1 then
            Una := Una + #10 + MsgFmt(SF_PATCH_OTRA_DE_ESTE_LOTE_FMT, [Donde[0] + 1]);
        end;
        var Eco := '';
        if (AntesL <> nil) and not EsFallo(Una) then
        try
          var DespuesL := SplitToLines(PatchLoadText(APath, EncTmp));
          var Delta := Length(DespuesL) - Length(AntesL);
          // La primera linea que difiere: de ahi para abajo todo se mueve, y
          // ademas es DONDE cayo esta edicion.
          var Cambio := 0;
          while (Cambio < Length(AntesL)) and (Cambio < Length(DespuesL)) and
                (AntesL[Cambio] = DespuesL[Cambio]) do
            Inc(Cambio);
          // lo de DEBAJO de lo cambiado se mueve (la regla de todos,
          // ZonaDelCambio: la primera linea distinta sola no veia una
          // insercion cuya primera linea nueva era la vieja)
          if Delta <> 0 then
          begin
            var Desde, DeltaZ: Integer;
            ZonaDelCambio(AntesL, DespuesL, Desde, DeltaZ, LineaQueSustituye(AntesL, Anc, EnLinea));
            for var K := N to High(Ocurr) do
            begin
              Ocurr[K] := LineaTrasCambio(Ocurr[K], Desde, DeltaZ);
              Hasta[K] := LineaTrasCambio(Hasta[K], Desde, DeltaZ);
            end;
            // ...y los ecos de las de ANTES, que se citan al final (S4)
            for var K := 0 to N - 2 do
              if EcoIni[K] >= 0 then
              begin
                EcoIni[K] := LineaTrasCambio(EcoIni[K] + 1, Desde, DeltaZ) - 1;
                EcoFin[K] := LineaTrasCambio(EcoFin[K] + 1, Desde, DeltaZ) - 1;
              end;
          end;
          // EL ECO DE VERIFICACION, releido del disco. Una edicion suelta lo
          // devuelve desde siempre; una TANDA solo decia "OK: <ancla>", que
          // es lo que PEDISTE, no lo que PASO. Y la propia tool recomienda
          // tandas para refactorizar, que es justo cuando hace mas falta: con
          // el bug de "occurrence" escribiendo en la linea equivocada, un
          // agente no tenia forma de enterarse (medido 2026-09-20). Es una
          // cita del disco (CitaDeLinea), recortada: verificacion, no un ancla
          // para copiar (eso es delphi_read)
          // la ultima de SplitToLines, vacia, es lo que va detras del ultimo
          // salto: no es una linea (delphi_read no la cuenta). Al borrar la
          // ultima linea de un fichero con salto final, el eco citaba ESA
          // como la linea de alli: '3|' (revision de la 1.13.0)
          var Reales := Length(DespuesL);
          if (Reales > 0) and (DespuesL[Reales - 1] = '') then
            Dec(Reales);
          // donde escribio esta entrada: su primera linea distinta y la ultima
          // (lo de debajo es el sufijo comun); o, si quito lineas al final, donde.
          // El eco, por EL compositor del de cada entrada (EcoDeEntrada), el
          // mismo que lo cita del fichero final (S4)
          if Cambio < Reales then
          begin
            var DesdeE, DeltaE: Integer;
            ZonaDelCambio(AntesL, DespuesL, DesdeE, DeltaE, LineaQueSustituye(AntesL, Anc, EnLinea));
            EcoIni[N - 1] := Cambio;
            EcoFin[N - 1] := Max(Cambio, Length(DespuesL) - (Length(AntesL) - DesdeE + 1) - 1);
          end
          else if Delta < 0 then
          begin
            EcoIni[N - 1] := Cambio;
            EcoFin[N - 1] := Cambio;
            EcoQuitada[N - 1] := True;
          end;
          Eco := EcoDeEntrada(APath, DespuesL, Reales, EcoIni[N - 1], EcoFin[N - 1], EcoQuitada[N - 1]);
        except
          // si no se puede releer, mejor no tocar lo pendiente
        end;
        // El motor dice RECHAZADO / error cuando se nego; cualquier otra cosa
        // es una edicion aplicada con su auditoria.
        if EsFallo(Una) then
        begin
          Fallo := N;
          Causa := Una;
          // #10, no AppendLine (CRLF en Windows): el mensaje que lo envuelve
          // separa con #10 y el eco salia con los dos (test_round34, 26-sep)
          Sb.Append(FilaDeEntrada(N, Una)).Append(#10);
          Break;
        end;
        // Los avisos del motor (*** ... ***) no se pierden al resumir la
        // edicion en una linea: en una tanda no llegaban al agente. EL lector
        // de los avisos de una respuesta (AvisosDelMotor), con lo que cada uno
        // lleva debajo
        // (el juicio del form, y su nota de form ancho, no van aqui: se hacen
        // una vez al final, H6)
        for var LA in AvisosDelMotor(Una) do
          if EsMsg(LA, SN_EDIT_ESTRUCTURA_ROTA_END_FMT) or
             EsMsg(LA, SN_EDIT_ESTRUCTURA_ROTA_ULTIMA) then
            DeEstructura := DeEstructura + [FilaDeEntrada(N, LA)]
          else
            Avisos := Avisos + [FilaDeEntrada(N, LA)];
        // lo PEDIDO: en modo fragmento, el fragmento que tecleo el agente (Anc
        // es ya la linea entera del disco que encontro FragmentoALinea, y la
        // fila la mostraba como si la hubiera pedido; revision del 4-oct-2026)
        var Pedido := Anc;
        if Frag <> '' then
          Pedido := Frag;
        if EsMsg(Una, SN_EDIT_SIN_CAMBIOS_FMT) then
        begin
          // no cambio nada: se dice, no se cuenta como OK (sexta revision)
          Inc(SinCambios);
          Una := MsgFmt(SF_EDIT_SIN_CAMBIOS_ANCLA_FMT,
            [N, PrincipioDeTexto(Pedido.Trim, 70)]);
        end
        else if EsBloque then
          Una := MsgFmt(SF_EDIT_OK_BLOQUE_LINEAS_FMT,
            [N, Length(LineasDelAncla(Anc))])
        else
          Una := MsgFmt(SF_EDIT_OK_ANCLA_FMT,
            [N, PrincipioDeTexto(Pedido.Trim, 70)]);
        // EL ECO, en una linea SUYA ('N| texto', la forma de las citas del
        // disco: el enmascarador deja tal cual en una negativa -un ROLLBACK-
        // las lineas que empiezan por 'N|') mientras enmascara la de lo
        // pedido. En la misma fila se enmascaraba entera y '[^\s:]' volvia
        // '[^\srv0:]' (4-oct-2026); partir la fila en el lector abria la
        // excepcion a cualquier texto del agente (revision). Es verificacion,
        // recortada: no es un ancla para copiar, eso es delphi_read.
        // la fila sin su eco, para citarlo al final del fichero final (S4); Sb,
        // con el de este momento (lo que dice un ROLLBACK)
        Filas := Filas + [Una];
        Sb.Append(FilaConEco(Una, Eco)).Append(#10);
      end;
      if Fallo > 0 then
      begin
        // todo o nada; lo que no volvio MANDA (la cabecera decia "todo volvio" y el aviso iba
        // detras: tercera revision), y lo que se dejo de otro va en su nota (Deshaz)
        Result := Foto.Deshaz(MsgConCausa(SR_PATCH_EDITS_ROLLED_FMT, Causa,
          [Fallo, Arr.Count, Sb.ToString.TrimRight]), Sb.ToString.TrimRight);
        Exit;
      end;
      if (Length(DeEstructura) > 0) and (TextoAntes = '') then
        Avisos := Avisos + DeEstructura
      // y en un fuente, sin aviso de ninguna entrada tambien: una de BLOQUE no
      // pregunta por la estructura (ApplyBlockEdit) y una tanda de bloques que
      // dejaba el fichero sin su end. no decia nada (medido el 10-oct-2026)
      else if (Length(DeEstructura) > 0) or ((TextoAntes <> '') and EsRutaDeFuente(APath)) then
      try
        var EncDespues: string;
        var Final := AvisoDeEstructura(TextoAntes, PatchLoadText(APath, EncDespues));
        if Final <> '' then
          Avisos := Avisos + [Final];
      except
        Avisos := Avisos + DeEstructura;
      end;
      // el juicio del FORM (DesignerLint: el parser del IDE, las propiedades, el
      // enlace con su clase y la nota de form ancho, DSGN-121) es del fichero
      // ENTERO: UNA vez, sobre lo que quedo escrito. Cada entrada juzgaba su
      // estado intermedio y un bloque movido en dos pasos daba DSGN-021 de un
      // form que acababa limpio (H6 de Hermes, 1.18.2); la nota de form ancho
      // se perdia en los avisos de las entradas (B1) y va con el
      // ...y solo si se ESCRIBIO: una tanda sin cambios decia EDIT-114 y
      // despues EDIT-084 "edited" o el DSGN-021 de un form que ya estaba roto
      // (W2 del revisor de cierre de la 1.18.2, medido; DoEdit no juzga un
      // EDIT-113)
      // un form que se leia y la tanda deja ilegible para el parser del IDE
      // vuelve entero, byte a byte, como una entrada que falla (B3 de la 1.28):
      // juzgado sobre lo que queda, no entrada a entrada (un paso intermedio
      // puede no leerse; DoEdit no juzga dentro de una tanda). Y un fuente que
      // tenia su end. final y la tanda deja sin ninguno, igual (EDIT-133)
      if (SinCambios < Arr.Count) and
         (EsRutaDeDesigner(APath) or ((TextoAntes <> '') and EsRutaDeFuente(APath))) then
      begin
        var Rompe := '';
        try
          var EncFinal: string;
          var Final := PatchLoadText(APath, EncFinal);
          if EsRutaDeDesigner(APath) then
            Rompe := NegativaDelParser(TPath.GetFileName(APath), TextoAntes, Final, EncFinal, False)
          else
            Rompe := SinEndFinalDenegado(APath, TextoAntes, Final);
        except
          Rompe := ''; // un form que no se relee: lo dice el juicio de abajo
        end;
        if Rompe <> '' then
        begin
          Result := Foto.Deshaz(Rompe, Rompe);
          Exit;
        end;
      end;
      if Aplazado and (SinCambios < Arr.Count) then
      try
        var EncF: string;
        Avisos := Avisos + JuicioDeLoEscrito(APath, PatchLoadText(APath, EncF), EncF, nil, TextoAntes);
      except
        // un form que no se relee no tumba una tanda ya escrita
      end;
      if SinCambios = Arr.Count then
        Result := MsgFmt(SN_PATCH_EDITS_SIN_CAMBIOS_FMT,
          [MsgCuenta(SF_CUENTA_EDICIONES, Arr.Count), TPath.GetFileName(APath)])
      else
        Result := MsgFmt(SN_PATCH_EDITS_OK_FMT,
          [MsgCuenta(SF_CUENTA_EDICIONES, Arr.Count), TPath.GetFileName(APath),
           FilasConEcoFinal(APath, Filas, EcoIni, EcoFin, EcoQuitada, Sb.ToString.TrimRight)]);
      if Length(NotasFrom) > 0 then
        Result := Result + #10 + string.Join(#10, NotasFrom);
      if Length(Avisos) > 0 then
        Result := Result + #10 + string.Join(#10, Avisos);
    finally
      Sb.Free;
    end;
  finally
    if Aplazado then
      AplazaJuicioDeForm(False);
    LeaveFileEdit;
    Arr.Free;
  end;
end;

function NoEsFuenteDelphi(const APath: string): string;
begin
  if not TFile.Exists(APath) then
    Exit(NoEsFichero(APath, NoExisteConFuenteParecida(SR_LSP_NO_FILE_FMT, APath)));
  Result := '';
  if not EsRutaDeFuente(APath) then // la lista de la unit
    Exit(MsgFmt(SR_LSP_NOT_SOURCE_FMT, [TPath.GetFileName(APath)]));
  // ...y que se le pueda NOMBRAR al motor: su uri es UTF-8 y medio caracter
  // (un sustituto suelto, por EL lector) no cabe en ella. Con uno en el
  // nombre de una carpeta el motor contestaba de otra ruta: null en definition
  // y hover, LSP-003 en references, "0 errores" en diagnostics (medido el
  // 14-oct, punto 4 de la 1.18.2). LA negativa, la del nombrador (que ademas
  // la lanza a quien le pida esa uri: W5 del revisor de cierre)
  Result := TLspClient.RutaSinUri(TPath.GetFullPath(APath));
end;

function PositionOutOfRange(const APath: string; ALine, AChar: Integer): string;
var
  Lines: TArray<string>;
  Enc: string;
begin
  Result := '';
  if (ALine < 0) or (AChar < 0) then
    Exit(MsgFmt(SR_LSP_NEGATIVE_FMT, [ALine, AChar]));
  // Una ruta que no esta llegaba al motor y volvia como "Error executing
  // tool: File not found", que en las reglas de este servidor significa "me
  // he roto por dentro" y no era el caso (2026-08-25).
  Result := NoEsFuenteDelphi(APath);
  if Result <> '' then
    Exit;
  try
    Lines := LineasDelTexto(PatchLoadText(APath, Enc)); // como delphi_read
  except
    Exit;
  end;
  if ALine >= Length(Lines) then
    Exit(MsgFmt(SR_LSP_LINE_RANGE_FMT,
      [ALine, TPath.GetFileName(APath), Length(Lines), Length(Lines) - 1]))
  else if AChar > Length(Lines[ALine]) then
    Exit(MsgFmt(SR_LSP_CHAR_RANGE_FMT,
      [AChar, ALine, ALine + 1, Length(Lines[ALine]), ExtractoDeLinea(Lines, ALine + 1)]));
end;

function PosicionQueNoSePregunta(const APath: string; ALine, AChar: Integer): string;
begin
  Result := ReadPathDenied(APath);
  if Result = '' then
    Result := PositionOutOfRange(APath, ALine, AChar);
end;

function ColumnaDelNombre(const APath: string; ALine, AChar: Integer): Integer;
var
  Enc: string;
begin
  Result := AChar;
  try
    var Lineas := LineasDelTexto(PatchLoadText(APath, Enc));
    if (ALine <= High(Lineas)) and (Copy(Lineas[ALine], AChar + 1, 1) = '&') and
       EsIdentificador(Copy(Lineas[ALine], AChar + 2, 1)) then
      Inc(Result);
  except
    // sin leerlo, la que se pide: lo dira el motor
  end;
end;

{ READ-007 entero: que unos bytes no cuadran con su codificacion, con la
  primera linea que no cuadra (la que lleva U+FFFD) y, en un UTF-8, como seria
  esa linea en la otra lectura posible, para que el agente vea las dos y lo
  arregle en el IDE (David, 9-oct-2026). '' si los bytes vuelven iguales.
  ALineas: las del texto leido en K. }
function NotaDeIdaYVuelta(const B: TArray<Byte>; K: TEncKind;
  const ALineas: TArray<string>): string;
var
  I: Integer;
  Otras: TArray<string>;
begin
  Result := '';
  if BytesVuelvenIgual(B, K) then
    Exit;
  Result := MsgFmt(SN_READ_BYTES_NO_VUELVEN_FMT, [EncName(K)]);
  for I := 0 to High(ALineas) do
    if Pos(#$FFFD, ALineas[I]) > 0 then
    begin
      Result := Result + #10'  ' + MsgFmt(SF_READ_PRIMERA_NO_CUADRA_FMT,
        [CitaDeLinea(I + 1, ALineas[I])]);
      if K in [ekUtf8, ekUtf8Bom] then
      begin
        Otras := LineasDelTexto(DecodeBytes(Copy(B, PreambleLen(K), MaxInt), ekAnsi));
        if I <= High(Otras) then
          Result := Result + #10'  ' + MsgFmt(SF_READ_OTRA_LECTURA_FMT,
            [EncName(ekAnsi), CitaDeLinea(I + 1, Otras[I])]);
      end;
      Break;
    end;
  Result := Result + #10;
end;

{ Que APath (AText) no tiene ninguna rutina con cuerpo llamada ANombre entre ACuerpos (READ-016): con
  las lineas donde hay una cabecera de ese nombre, que lo que no se supo delimitar no se niega; y si
  no hay ninguna, con la que se le parece }
function NoHayEsaRutina(const APath, AText, ANombre: string; const ACuerpos: TArray<TCuerpoPas>): string;
const
  TOPE_DE_LINEAS = 10;
begin
  // primero las escritas con la clase pedida, y las que no caben se cuentan: TSemaphore.WaitFor en
  // System.SyncObjs daba las diez primeras WaitFor, y la suya es la decimosexta (revisor de la 1.38)
  var Pedido := NombreDeRutina(ANombre);
  var Donde: TArray<string> := [];
  var Detras: TArray<string> := [];
  for var Cab in CabecerasDelNombre(AText, ANombre) do
  begin
    var Dentro := RutinaDeLaLinea(ACuerpos, Cab.Linea);
    var Una := (if Dentro = '' then IntToStr(Cab.Linea + 1)
      else MsgFmt(SF_READ_RUTINA_DENTRO_DE_FMT, [Cab.Linea + 1, Dentro]));
    if Pedido.Contains('.') and MismoIdentificador(Cab.Escrito, Pedido) then
      Donde := Donde + [Una]
    else
      Detras := Detras + [Una];
  end;
  Donde := Donde + Detras;
  if Length(Donde) > 0 then
  begin
    var Lista := string.Join(', ', Copy(Donde, 0, TOPE_DE_LINEAS));
    if Length(Donde) > TOPE_DE_LINEAS then
      Lista := Lista + MsgFmt(SF_FILE_Y_MAS_FMT, [Length(Donde) - TOPE_DE_LINEAS]);
    Exit(MsgFmt(SR_READ_RUTINA_NO_ESTA_FMT, [TPath.GetFileName(APath), ANombre.Trim,
      MsgFmt(SF_READ_RUTINA_CABECERAS_FMT, [Lista])]));
  end;
  var Nombres: TArray<string> := [];
  var Simples: TArray<string> := [];
  for var C in ACuerpos do
  begin
    Nombres := Nombres + [C.Nombre];
    Simples := Simples + [UltimoTrozo(C.Nombre)];
  end;
  var Quiza := NombreParecido(ANombre.Trim, Nombres);
  if Quiza = '' then
    Quiza := NombreParecido(UltimoTrozo(ANombre.Trim), Simples);
  if Quiza <> '' then
    Quiza := MsgFmt(SF_READ_RUTINA_QUIZA_FMT, [Quiza]);
  Result := MsgFmt(SR_READ_RUTINA_NO_ESTA_FMT, [TPath.GetFileName(APath), ANombre.Trim, Quiza]);
end;

// cada una con sus lineas, como se dicen: las de un nombre de varias y las demas de una leida
function ConSusLineas(const ARutinas: TArray<TCuerpoPas>): string;
const
  TOPE_DE_NOMBRADAS = 20;
begin
  var Cuales: TArray<string> := [];
  for var C in Copy(ARutinas, 0, TOPE_DE_NOMBRADAS) do
    Cuales := Cuales + [MsgFmt(SF_READ_RUTINA_CON_SUS_LINEAS_FMT, [C.Nombre, C.Linea + 1, C.LineaFin + 1])];
  if Length(ARutinas) > TOPE_DE_NOMBRADAS then
    Cuales := Cuales + ['...'];
  Result := string.Join('; ', Cuales);
end;

{ Las lineas (1-based) de la rutina ANombre de AText, el texto de APath; la respuesta si no es UNA:
  no la hay, o son varias y se dice cada una con sus lineas. '' = AFrom y ATo son las suyas, y
  AOtras la nota de los metodos que se llaman igual que la global leida }
function TramoDeRutina(const APath, AText, ANombre: string; out AFrom, ATo: Integer; out AOtras: string): string;
begin
  Result := '';
  AOtras := '';
  AFrom := 0;
  ATo := 0;
  if not EsRutaDeFuente(APath) then
    Exit(MsgFmt(SR_READ_RUTINA_NO_ES_PASCAL_FMT, [TPath.GetFileName(APath)]));
  var Cuerpos := CuerposDelFuente(AText);
  var Suyas := RutinasDelNombre(Cuerpos, ANombre);
  if Length(Suyas) = 0 then
    Exit(NoHayEsaRutina(APath, AText, ANombre, Cuerpos));
  if Length(Suyas) > 1 then
  begin
    // las sobrecargas de UNA rutina se llaman todas igual: el nombre con su clase no las separa, solo sus lineas
    var TodasIgual := True;
    for var C in Suyas do
      TodasIgual := TodasIgual and SameText(C.Nombre, Suyas[0].Nombre);
    Exit(MsgFmt(SR_READ_RUTINA_VARIAS_FMT, [ANombre.Trim, Length(Suyas), TPath.GetFileName(APath),
      ConSusLineas(Suyas), MsgText(if TodasIgual then SF_READ_VARIAS_SOBRECARGAS else SF_READ_VARIAS_POR_SU_CLASE)]));
  end;
  AFrom := Suyas[0].Linea + 1;
  ATo := Suyas[0].LineaFin + 1;
  // sin punto, la global: va la primera de todas las de su nombre
  if not Suyas[0].Nombre.Contains('.') then
  begin
    var Todas := RutinasDelNombre(Cuerpos, ANombre, True);
    if Length(Todas) > 1 then
      AOtras := #10 + MsgFmt(SN_READ_RUTINA_OTRAS_FMT, [Suyas[0].Nombre, ConSusLineas(Copy(Todas, 1, MaxInt))]);
  end;
end;

function ReadNumbered(const APath: string; AFrom, ATo: Integer; ATail: Integer;
  const ARutina: string): string;
var
  B: TBytes;
  K: TEncKind;
  M: TMetrics;
  Text, Eol, Body: string;
  Denied: string;
  Lines: TArray<string>;
  IniL, FinL, I: Integer;
  Sb: TStringBuilder;
  Cut, NotaBin, NotaVuelta, NotaUtf8, NotaCola: string;
begin
  Denied := ReadPathDenied(APath); // reading may enter the library zone
  if Denied <> '' then
    Exit(Denied);
  if not TFile.Exists(APath) then
  begin
    // "No esta" y "no es un fichero" son cosas distintas, y contestar la
    // primera cuando pasa la segunda manda al agente a buscar una ruta que
    // tiene delante: delphi_read sobre la raiz del repo contestaba "no
    // existe" de una carpeta con 20 entradas (medido 2026-09-20). Y el
    // prefijo era "RECHAZADO:", que por la regla 11 de las convenciones
    // significa "no insistas, cambia de camino"; un nombre mal escrito es
    // "corrige y repite", o sea "error:".
    // Por EL juez de "pide un fichero y no lo es" (NoEsFichero, como NoEsFuenteDelphi): estaba
    // a mano, y un fichero con BARRA FINAL decia "no existe" en vez de que una barra final
    // nombra una carpeta (A5 del revisor del paisaje de la 1.35)
    Exit(NoEsFichero(APath, NoExisteConFuenteParecida(SR_LSP_NO_FILE_FMT, APath)));
  end;
  B := TFile.ReadAllBytes(APath);
  // Un .dfm BINARIO se lee al vuelo como texto ("Ver como texto" del IDE,
  // Lsp.DesignerBin) y se dice: un form legacy dejaba ciego al agente
  // (Hermes, 2026-09-24). Editarlo pide to-text; leerlo, no.
  NotaBin := '';
  if EsRutaDeDesigner(APath) and IsBinaryDesignerBytes(B) then
  begin
    NotaBin := DesignerBinaryToText(B, Text);
    if NotaBin <> '' then
      Exit(MsgEnvuelve(SR_RECHAZADO_FMT, NotaBin));
    B := TEncoding.UTF8.GetBytes(Text);
    NotaBin := MsgText(SN_READ_BINARY_DESIGNER) + #10;
  end;
  // Un binario (un exe, un .res, un .bin.style) no es un texto que numerar:
  // 9 MB de mojibake quemaron un contexto para nada (medido 2026-08-24).
  // La regla es LooksBinaryBytes, la misma que delphi_textedit.
  if LooksBinaryBytes(B) then
    Exit(MsgFmt(SR_EDIT_FICHERO_BINARIO_NUL_FMT, [APath]));
  // (un binario leido al vuelo ya es UTF-8 nuestro: el form de texto sin BOM
  // es el que se lee en ANSI)
  K := DetectEnc(B, EsRutaDeDesigner(APath) and (NotaBin = ''));
  Text := DecodeBytes(B, K);
  M := Measure(B);
  // LA etiqueta de esos bytes, una vez para las tres salidas (P6 de la 1.35)
  var Etiqueta := EtiquetaDeCodificacion(K, not HayByteAlto(B));
  // el salto por la regla de todos (SaltoDominante): esta decia LF de un
  // fichero de solo CR, y en empate LF donde la otra decia CRLF (octava)
  // ...y uno sin NINGUN salto no tiene eol: decia CRLF, el que pondria quien
  // escriba (menor del test completo de Hermes con qwen4-35b, 1.32). Por EL
  // nombrador de todos (NombreDelSaltoDe; P1 de la 1.35)
  Eol := NombreDelSaltoDe(Text);
  // El salto final CIERRA la ultima linea, no abre otra: "a\nb\n" son 2
  // lineas, y se ensenaba una tercera vacia que no existe (quinta revision)
  Lines := LineasDelTexto(Text);
  NotaCola := '';
  if ARutina.Trim <> '' then
  begin
    var NoEsUna := TramoDeRutina(APath, Text, ARutina, AFrom, ATo, NotaCola);
    if NoEsUna <> '' then
      Exit(NoEsUna);
  end;
  // el final (tail): las ATail ultimas, como mucho las de una llamada - las
  // ULTIMAS, no las primeras de ese tramo, que es lo que el recorte de abajo
  // dejaria -, y READ-014 lo dice
  if ATail > 0 then
  begin
    AFrom := PrimeraDelFinal(Length(Lines), Min(ATail, MAX_READ_LINES));
    ATo := 0;
    if (ATail > MAX_READ_LINES) and (Length(Lines) > MAX_READ_LINES) then
      NotaCola := #10 + MsgFmt(SN_READ_TAIL_CORTADO_FMT, [ATail, MAX_READ_LINES]);
  end;
  // lo que los escritores no reescribiran (ReescrituraDenegada) se dice al
  // leerlo, con la primera linea que no cuadra y su otra lectura (9-oct-2026)
  NotaVuelta := NotaDeIdaYVuelta(B, K, Lines);
  NotaUtf8 := NotaDeUtf8SinBom(APath, K, B);
  if NotaUtf8 <> '' then
    NotaVuelta := NotaVuelta + NotaUtf8 + #10;
  // Un fichero VACIO se lee: es un exito con cero lineas. Salia EDIT-100
  // INVALID_PARAM ("from=1 is past the end") (quinta revision)
  if (Length(Lines) = 0) and (AFrom <= 1) then
    Exit(NotaBin + NotaVuelta + MsgFmt(SK_EDIT_LECTURA_VACIO_FMT,
      [TPath.GetFileName(APath), Etiqueta, Eol, Auditoria(M)]));
  IniL := AFrom;
  if IniL < 1 then IniL := 1;
  if IniL > Length(Lines) then
    Exit(MsgFmt(SR_EDIT_DESDE_MAS_ALLA_FINAL_FMT,
      [TPath.GetFileName(APath), Etiqueta, Eol, Auditoria(M),
       MsgCuenta(SF_CUENTA_LINEAS, Length(Lines)), IniL]) + NotaDeAlias(['fromline']));
  FinL := ATo;
  if (FinL <= 0) or (FinL > Length(Lines)) then FinL := Length(Lines);
  // A range that runs backwards used to answer with a header and an EMPTY
  // body, which reads as "that stretch of the file is empty" (measured
  // 2026-08-25). It is a typo, and it gets told so.
  if FinL < IniL then
    Exit(MsgFmt(SR_READ_RANGE_FMT, [IniL, ATo, MsgCuenta(SF_CUENTA_LINEAS, Length(Lines))]) +
      NotaDeAlias(['fromline', 'toline']));
  Cut := '';
  if FinL - IniL + 1 > MAX_READ_LINES then
  begin
    FinL := IniL + MAX_READ_LINES - 1;
    if ARutina.Trim <> '' then
      Cut := #10 + MsgFmt(SN_READ_RUTINA_SIGUE_FMT, [ATo, FinL + 1, ATo])
    else
      Cut := #10 + MsgFmt(SN_EDIT_RECORTADO_EN_LINEA_FMT, [FinL, Length(Lines)]);
  end;
  Sb := TStringBuilder.Create;
  try
    for I := IniL to FinL do
      Sb.Append(CitaDeLinea(I, Lines[I - 1])).Append(#10);
    Body := Sb.ToString.TrimRight([#10]);
  finally
    Sb.Free;
  end;
  Result := NotaBin + NotaVuelta + MsgFmt(SK_EDIT_LECTURA_NUMERADA_FMT,
    [TPath.GetFileName(APath), Etiqueta, Eol, Auditoria(M), IniL, FinL,
     Length(Lines), Body, Cut + NotaCola]);
end;

// -------------------------------------------------------------------------
// The edit pipeline (also the primitive that the insert modes call).
// -------------------------------------------------------------------------

function DoEdit(const APath, AOld, ANew: string; AAtLine: Integer;
  AIsDesigner: Boolean; ADelete: Boolean = False;
  AToLine: Integer = 0; AEnsayo: Boolean = False): string; forward;

function FicheroQueNoEditaDelphiEdit(const APath: string): string;
var
  Ext: string;
begin
  // una carpeta decia "extension '' no soportada"
  Result := CarpetaEnVezDeFichero(APath);
  if Result <> '' then
    Exit;
  Ext := LowerCase(TPath.GetExtension(APath));
  Result := ProyectoDenegado(APath);
  if Result <> '' then
    Exit;
  if not EsRutaDeFuente(APath) and not EsRutaDeDesigner(APath) then
    Exit(MsgFmt(SR_EDIT_EXTENSION_SOPORTADA_ESTA_TOOL_FMT, [Ext]));
  if TFile.Exists(APath) then
  begin
    var B: TArray<Byte>;
    // "esto no es texto" es LooksBinaryBytes, la regla de delphi_read y de
    // delphi_textedit, y la pregunta de quien edita es UNA (NoEsTextoParaEditar:
    // sus bytes por la puerta de leer): este motor editaba un .pas con bytes NUL
    // (decima). Un designer binario tiene su negativa propia, que apunta a to-text.
    // Two binary shapes exist (measured with the IDE's own convert.exe):
    // a raw stream starts 'TPF0'; the REAL on-disk binary .dfm/.fmx wraps
    // that stream in a 16-bit resource header whose first byte is $FF
    // (FF 0A 00 + UPPERCASED name + the TPF0 stream at ~offset 19). A text
    // form always begins with object/inherited/inline - never $FF.
    Result := NoEsTextoParaEditar(APath, [ltJaula], EsRutaDeFuente(APath), B);
    if Result <> '' then
      Exit;
    if EsRutaDeDesigner(APath) and IsBinaryDesignerBytes(B) then
      Exit(MsgFmt(SR_EDIT_BINARIO_FIRMA_TPF0_ENVOLTORIO_FMT, [TPath.GetFileName(APath), Ext]));
  end;
  // las copias muertas (la papelera, las del IDE, la marca de dueno, los
  // temporales): la segunda barrera, por LA pregunta de la puerta de escribir
  // y con su codigo. EDIT-065 y EDIT-033 eran el mismo hecho con otro, y no se
  // alcanzaban: la jaula va antes, tambien en una tanda (A10 de la 1.23, medido)
  Result := DeadCopyWriteDenied(APath);
end;

procedure SignificadoDeOldNew(const AOld, ANew: string; out AHasOld, AHasNew: Boolean);
begin
  AHasOld := AOld <> '';
  AHasNew := (ANew <> '') or AHasOld;
end;

function DeleteDeLineaDenegado(AHasOld: Boolean; const AOld, ANew: string; AAtLine: Integer): string;
begin
  Result := '';
  // sin old, solo una linea EN BLANCO por su numero (P3-L9, DoEdit)
  if (not AHasOld or (AOld = '')) and (AAtLine <= 0) then
    Exit(MsgText(SR_EDIT_DELETE_TRUE_NECESITA_OLD));
  if ANew <> '' then
    Exit(MsgText(SR_EDIT_DELETE_TRUE_LLEVA_NEW));
end;

function OtroModoConFragmento(AHasOld: Boolean; const AOldLine: string; ADelete: Boolean;
  AToLine: Integer; const AModosPropios: string): string;
begin
  if AHasOld and (AOldLine <> '') then Result := 'old'
  else if ADelete then Result := 'delete'
  else if AToLine > 0 then Result := 'toline'
  else Result := AModosPropios;
end;

function ExecutePatch(const A: TPatchArgs): string;
var
  Ext: string;
  IsDesigner: Boolean;
  B: TBytes;
  K: TEncKind;
  Text: string;
  Lines, CodeLines: TArray<string>;
  I: Integer;
begin
  // por SU puerta, que cuenta quien lo tiene (EnCerrojoDeEscritura)
  EnterFileEdit;
  try
    try
      Result := WriteTargetDenied(A.Path); // jaula + carpetas muertas, UNA puerta
      if Result <> '' then
        Exit;
      // Las carpetas muertas (la papelera __delphi-patch, los temporales
      // __delphi-temp, el __history del IDE) no se editan. Su gemela
      // delphi_textedit lo comprobaba desde el principio y esta puerta no:
      // editar dentro de __delphi-temp dejaba el trabajo -y su copia- justo
      // donde la purga del arranque lo borra sin avisar (auditoria
      // 2026-09-21: la regla entro en 1 de los 3 guardianes y delphi_edit
      // era el que faltaba).
      // -> ahora dentro de WriteTargetDenied, arriba (25-sep-2026).
      // lo que delphi_edit edita: UNA puerta, la misma de la tanda
      Result := FicheroQueNoEditaDelphiEdit(A.Path);
      if Result <> '' then
        Exit;
      Ext := LowerCase(TPath.GetExtension(A.Path));
      IsDesigner := EsRutaDeDesigner(A.Path);

      // MODO FRAGMENTO: se resuelve a un ancla de linea completa y sigue
      // por el motor de siempre (ver FragmentoALinea).
      if A.Fragment <> '' then
      begin
        // lo que choca con fragment, por LA escalera (OtroModoConFragmento);
        // los modos propios de delphi_edit, decididos aqui
        var Propios := '';
        if A.Restore then Propios := 'restore'
        else if A.Insert <> '' then Propios := 'insert';
        var Otros := OtroModoConFragmento(A.HasOld, A.OldLine, A.DeleteLine, A.ToLine, Propios);
        var LineaVieja, LineaNueva: string;
        Result := FragmentoALinea(A.Path, A.Fragment, A.NewText, A.AtLine,
          Otros, LineaVieja, LineaNueva);
        if Result <> '' then
          Exit;
        Exit(DoEdit(A.Path, LineaVieja, LineaNueva, A.AtLine, IsDesigner,
          False, 0));
      end;

      // "toline" solo significa algo con un ancla: en los modos que no van
      // por lineas se rechaza en vez de tragarselo en silencio.
      if A.ToLine > 0 then
      begin
        if A.Restore then
          Exit(MsgFmt(SR_RANGE_WRONG_MODE_FMT, ['restore']) + NotaDeAlias(['toline']));
        if A.Insert <> '' then
          Exit(MsgFmt(SR_RANGE_WRONG_MODE_FMT, ['insert=' + A.Insert]) + NotaDeAlias(['toline']));
      end;

      if not TFile.Exists(A.Path) then
        Exit(NoEsFichero(A.Path, MsgFmt(SR_PATCH_EDITS_NOFILE_FMT, [A.Path])));

      B := LeeBytes(A.Path, [ltJaula]); // por la de la casa: apunta lo que la tanda supo (H1/D04)
      // (un designer binario ya lo nego la puerta, FicheroQueNoEditaDelphiEdit)

      // (un BOM de UTF-8 con el cuerpo roto se negaba AQUI, EDIT-038, solo para
      // delphi_edit y tambien para restaurarlo; ahora lo pregunta cada
      // escritor - BytesVuelvenIgual - y restore, que copia bytes, lo cura)
      K := DetectEnc(B, IsDesigner);
      Text := DecodeBytes(B, K);

      // ---------- RESTORE (2 steps) ----------
      if A.Restore then
      begin
        // la copia diaria mas reciente, por EL nombrador de la papelera y su
        // lector (componia aqui el nombre a mano: B6 del revisor de la 1.28)
        var Src := UltimaCopiaDiariaDe(A.Path);
        if Src = '' then
          Exit(MsgFmt(SR_EDIT_HAY_COPIA_SOLO_PUEDO_FMT,
            [TPath.GetFileName(A.Path), TrashFolderName]));

        // la copia se LEE por la puerta de leer, y la de antes de restaurar se
        // ESCRIBE por la de escribir, como en BackupFile: un __delphi-patch que
        // fuera un enlace no lleva ni una ni otra fuera (tercera revision)
        var VetoCopia := ReadPathDenied(Src);
        if VetoCopia <> '' then
          Exit(VetoCopia);
        var BkBytes := TFile.ReadAllBytes(Src);
        var NowLines := SplitToLines(Text);
        var BkSet := TDictionary<string, Boolean>.Create;
        var Losses := TStringList.Create;
        try
          for var L in SplitToLines(DecodeSourceBytes(BkBytes, EsRutaDeDesigner(A.Path))) do
            BkSet.AddOrSetValue(L, True);
          for I := 0 to High(NowLines) do
            if (NowLines[I].Trim <> '') and not BkSet.ContainsKey(NowLines[I]) then
              Losses.Add('  ' + CitaDeLinea(I + 1, NowLines[I]));

          if not A.Confirm then
          begin
            var Lista: string;
            if Losses.Count = 0 then
              Lista := MsgText(SF_EDIT_NINGUNA_YA_EN_COPIA)
            else
              // las 25 primeras y el "y N mas", por EL compositor de las
              // listas con tope (Lsp.Texts)
              Lista := string.Join(sLineBreak,
                ConTopeEnLineas(Losses.ToStringArray, 25, SF_EDIT_Y_MAS_FMT)).TrimRight;
            // "desde %s" sale al agente y delphi_edit esta EXENTA del filtro de
            // salida: la mascara va A MANO aqui y en el RESTAURADO de abajo,
            // como en BackupFile (la obligacion de la lista, ver Lsp.Mascara).
            // La copia es la PRIMERA del dia de ese fichero y no sabe de quien
            // es: si otro agente lo edito despues, restaurar se lleva TAMBIEN
            // su trabajo. Decision de David (24-sep-2026): no se hace una copia
            // por agente; se dice la hora de la copia y se avisa de los demas.
            // Deshacer con precision es cosa de git (delphi_git).
            // Un disco que no guarda cuando se hizo: se dice el dia, que si se sabe.
            var ConHora: Boolean;
            var Sello := CuandoSeHizoLaCopia(Src, ConHora);
            var Cuando := if ConHora then
                MsgFmt(SF_EDIT_COPIA_HECHA_HACE_FMT,
                  [FechaParaAgente(Sello, FORMATO_FECHA_HORA_MINUTO), EdadLegible(Now - Sello)])
              else
                MsgFmt(SF_EDIT_COPIA_HECHA_EL_DIA_FMT, [FechaParaAgente(Sello, FORMATO_FECHA)]);
            Exit(MsgFmt(SN_EDIT_RESTAURAR_NADA_HECHO_FMT,
              [TPath.GetFileName(A.Path), MaskDriveText('', Src),
               Cuando, Losses.Count, Lista]));
          end;

          // Antes se componia aqui a mano, con OTRA forma de sello
          // (".antes-restaurar-hhnnss"), y por eso el lector de la papelera no
          // la reconocia: ni salia en delphi_list includetrash ni se podia
          // restaurar como es debido. Ahora el sello lo pone el nombrador y
          // lo que distingue a esta copia es su CAJON, no su nombre.
          // Y el hueco que dejaba: esta copia la hace ahora el mismo helper que
          // todo lo que pisa un fichero entero (GuardaContenidoActual).
          var PreCopy: string;
          try
            PreCopy := GuardaContenidoActual(A.Path, CAJON_ANTES_DE_RESTAURAR);
          except
            on E: Exception do
              if EsFallo(E.Message) then
                Exit(E.Message) // la negativa de la puerta, tal cual
              else
                raise;
          end;
          AtomicWrite(A.Path, BkBytes);
          var NotaRest: string;
          var Releido := RelecturaDe(A.Path, BkBytes, NotaRest);
          Exit(MsgFmt(SK_EDIT_RESTAURADO_DESDE_FMT,
            [TPath.GetFileName(A.Path), MaskDriveText('', Src), Auditoria(Measure(Releido)),
             Losses.Count, MaskDriveText('', PreCopy)]) + IfThen(NotaRest <> '', #10 + NotaRest, ''));
        finally
          BkSet.Free;
          Losses.Free;
        end;
      end;

      // ---------- SEMANTIC INSERT ----------
      if A.Insert <> '' then
      begin
        if IsDesigner then
          Exit(MsgText(SR_EDIT_INSERT_SOLO_FUENTES_PASCAL));
        if (A.Insert <> 'rutina-global') and (A.Insert <> 'metodo') then
          Exit(MsgText(SR_EDIT_INSERT_DEBE_SER_RUTINA));
        if A.Code.Trim = '' then
          Exit(MsgText(SR_EDIT_MODO_INSERT_NECESITA_CODE));
        if TieneEndFinal(A.Code) then
          Exit(MsgText(SR_EDIT_BLOQUE_TRAE_END_SOLO));

        CodeLines := SplitToLines(A.Code.TrimRight);
        // EL lexico (Lsp.Pascal): lo que se busca en el bloque se busca en su
        // vista de CODIGO, linea a linea con CodeLines (mismo largo, mismos
        // saltos). Cada lectura llevaba su trozo de la regla: el // de
        // 'http://x' cortaba la firma y la daba por no cerrada, y un parentesis
        // dentro de un comentario descuadraba la cuenta (EDIT-071 falso, sonda
        // del lexico, 2-oct-2026)
        var CodeVista := SplitToLines(CodigoPascal(A.Code.TrimRight));
        var LastLine := '';
        var NoComment := '';
        for I := High(CodeLines) downto 0 do
          if CodeVista[I].Trim <> '' then
          begin
            LastLine := CodeLines[I].Trim;
            NoComment := CodeVista[I].Trim;
            Break;
          end;
        if not TRegEx.IsMatch(NoComment, PATRON_NO_IDENT_ANTES + 'end\s*;$', [roIgnoreCase]) then
        begin
          if TRegEx.IsMatch(NoComment, PATRON_NO_IDENT_ANTES + 'end$', [roIgnoreCase]) then
            Exit(MsgText(SR_EDIT_BLOQUE_TERMINA_END_SIN));
          Exit(MsgFmt(SR_EDIT_ULTIMA_LINEA_BLOQUE_RUTINA_FMT,
            [PrincipioDeTexto(LastLine, 80)]));
        end;
        // UNA rutina por INSERT: con dos, la primera se declaraba (o se
        // cualificaba) y la segunda entraba tal cual - una global sin declarar
        // en un insert=metodo, fuera del interface con visible=true - y la
        // respuesta decia "las DOS mitades" (Hermes, validacion de la 1.21.1;
        // medido en produccion). Las cuenta EL lector (Lsp.PascalDecl): las
        // anidadas van dentro de la suya
        var RutinasDelCode := RutinasDeUnBloque(A.Code);
        if Length(RutinasDelCode) > 1 then
          Exit(MsgFmt(SR_EDIT_INSERT_UNA_RUTINA_FMT,
            [Length(RutinasDelCode), string.Join(', ', RutinasDelCode)]));

        // La firma puede ocupar VARIAS lineas y venir precedida de un
        // comentario de documentacion (el estilo de la casa lo hace). Se busca
        // la primera linea que ES una firma - saltando blancos y comentarios -
        // y se sigue hasta el ';' que la CIERRA a profundidad de parentesis 0:
        // dentro de los parentesis el ';' solo separa grupos de parametros.
        // Medido en campo (18-sep): quedarse con la primera linea escribia la
        // declaracion TRUNCADA en la clase y, como esa linea acaba en ';', la
        // comprobacion de cierre la daba por buena - E2029 y cascada de
        // "identificador no declarado" lejos del sitio real, con el informe
        // diciendo "las DOS mitades".
        var IFirmaIni := -1;
        for I := 0 to High(CodeVista) do
          if CodeVista[I].Trim <> '' then
          begin
            IFirmaIni := I;
            Break;
          end;
        // Los ATRIBUTOS ([Test], [TestCase('a', '1,2')]) van delante de la
        // firma, en su linea o en la misma; se dejan en la suya para que la
        // firma empiece donde empieza. En un metodo van con la DECLARACION:
        // medido (sonda, 3-oct-2026), en la implementacion compilan sin aviso
        // y la RTTI no los ve - un [Test] alli es un test que DUnitX no corre.
        // El bloque entero se rechazaba (EDIT-070, visto en la VM 13.2).
        var IAtrIni := IFirmaIni;
        if (IFirmaIni >= 0) and CodeVista[IFirmaIni].TrimLeft.StartsWith('[') then
        begin
          var LA := IFirmaIni;
          var CA := 1;
          var ProfCor := 0;
          var Empieza := False;
          while (LA <= High(CodeVista)) and not Empieza and (ProfCor >= 0) do
          begin
            while CA <= Length(CodeVista[LA]) do
            begin
              var Ch := CodeVista[LA][CA];
              if Ch = '[' then
                Inc(ProfCor)
              else if Ch = ']' then
                Dec(ProfCor)
              else if (ProfCor = 0) and not CharInSet(Ch, [' ', #9]) then
              begin
                Empieza := True;
                Break;
              end;
              if ProfCor < 0 then
                Break;
              Inc(CA);
            end;
            if not Empieza then
            begin
              Inc(LA);
              CA := 1;
            end;
          end;
          // sin firma detras (solo atributos, o un corchete que no cierra): la
          // primera linea util sigue siendo el atributo, y EDIT-070 lo dice
          if Empieza then
          begin
            if Copy(CodeVista[LA], 1, CA - 1).Trim <> '' then
            begin
              // [Test] procedure X; -> el atributo en su linea, la firma en la suya
              Insert(Copy(CodeLines[LA], CA, MaxInt), CodeLines, LA + 1);
              Insert(Copy(CodeVista[LA], CA, MaxInt), CodeVista, LA + 1);
              CodeLines[LA] := Copy(CodeLines[LA], 1, CA - 1).TrimRight;
              CodeVista[LA] := Copy(CodeVista[LA], 1, CA - 1).TrimRight;
              Inc(LA);
            end;
            IFirmaIni := LA;
          end;
        end;
        var AtribLineas := TArray<string>.Create();
        for I := IAtrIni to IFirmaIni - 1 do
          if CodeVista[I].Trim <> '' then
            AtribLineas := AtribLineas + [CodeLines[I].Trim];
        var Firma := '';
        var FirmaCodigo := '';
        if IFirmaIni >= 0 then
        begin
          Firma := CodeLines[IFirmaIni].Trim;
          FirmaCodigo := CodeVista[IFirmaIni].Trim;
        end;
        // 'class procedure/function/constructor/destructor': un metodo de
        // clase (se rechazaba con EDIT-070, como si no fuera una firma). El
        // nombre es EL identificador (Lsp.Pascal): con [A-Za-z_]\w* el de un
        // 'procedure Anadir...' escrito con su enye era 'A', y las dos miradas
        // de "ya existe" buscaban una rutina A (censo del 4-oct-2026)
        var MF := TRegEx.Match(FirmaCodigo,
          '^(class\s+)?(' + PatronPalabraDeRutina + ')\s+(' + PATRON_IDENT + ')\s*([.(;:])?', [roIgnoreCase]);
        if not MF.Success then
          Exit(MsgFmt(SR_EDIT_BLOQUE_NO_EMPIEZA_FIRMA_FMT, [PrincipioDeTexto(Firma, 80)]));
        if (MF.Groups[1].Value <> '') and (A.Insert = 'rutina-global') then
          Exit(MsgFmt(SR_EDIT_RUTINA_GLOBAL_DE_CLASE_FMT, [SinMayusculas(MF.Groups[2].Value)]));
        // ...cualificada tambien con una clase GENERICA delante (TGen<T>.Bar): el grupo 4
        // no ve el '.' detras de los <..> y EL lector del bloque si (su nombre lleva la
        // clase); se escribia TGen<T>.TGen<T>.Bar (P3 del cierre de la 1.34)
        if (GrupoDe(MF, 4) = '.') or // un grupo opcional (Lsp.Regex)
           ((Length(RutinasDelCode) = 1) and RutinasDelCode[0].Contains('.')) then
          Exit(MsgText(SR_EDIT_FIRMA_VIENE_CUALIFICADA_CLASE));
        var IFirmaFin := IFirmaIni;
        var PosCierre := 0;
        var FirmaCerrada := False;
        var ProfPar := 0;
        for I := IFirmaIni to High(CodeLines) do
        begin
          var Ln := CodeVista[I]; // sin cadenas ni comentarios: lo que queda cuenta
          var Col := 0;
          for var Ch in Ln do
          begin
            Inc(Col);
            if Ch = '(' then
              Inc(ProfPar)
            else if Ch = ')' then
              Dec(ProfPar)
            else if (Ch = ';') and (ProfPar <= 0) then
            begin
              FirmaCerrada := True;
              PosCierre := Col;
            end;
            if FirmaCerrada then
              Break;
          end;
          IFirmaFin := I;
          if FirmaCerrada then
            Break;
        end;
        if not FirmaCerrada then
          Exit(MsgFmt(SR_EDIT_FIRMA_NO_CIERRA_FMT, [PrincipioDeTexto(Firma, 80)]));
        var FirmaLineas := TArray<string>.Create();
        for I := IFirmaIni to IFirmaFin do
          if I = IFirmaFin then
            FirmaLineas := FirmaLineas + [Copy(CodeLines[I], 1, PosCierre).Trim]
          else
            FirmaLineas := FirmaLineas + [CodeLines[I].Trim];
        // Las DIRECTIVAS detras de la firma (virtual; override; overload;
        // stdcall; static; deprecated 'x'; message WM_X;...). Medido (sonda,
        // 3-oct-2026): en un metodo van SOLO en la declaracion - la
        // implementacion sin ninguna compila, y con 'virtual' es E2070 -; en
        // una rutina global, en las DOS mitades (sin ellas en el interface,
        // E2037). La firma se cortaba en su primer ';': la declaracion salia
        // sin ellas, la implementacion con ellas, y la respuesta decia "las
        // dos mitades".
        var IDirFin := IFirmaFin;
        var PosDirFin := PosCierre;
        var Directivas := '';
        var LD := IFirmaFin;
        var CD := PosCierre + 1;
        while True do
        begin
          // lo siguiente que no es blanco, tambien en las lineas de abajo
          while (LD <= High(CodeVista)) and
                ((CD > Length(CodeVista[LD])) or CharInSet(CodeVista[LD][CD], [' ', #9])) do
            if CD > Length(CodeVista[LD]) then
            begin
              Inc(LD);
              CD := 1;
            end
            else
              Inc(CD);
          if LD > High(CodeVista) then
            Break;
          var MD := TRegEx.Match(Copy(CodeVista[LD], CD, MaxInt), '^' + PATRON_IDENT);
          if not MD.Success or not MatchText(MD.Value, DIRECTIVAS_DE_RUTINA) then
            Break;
          // la directiva llega hasta su ';' (a profundidad de parentesis 0)
          var LFin := LD;
          var CFin := CD;
          var ProfD := 0;
          var Cierra := False;
          while (LFin <= High(CodeVista)) and not Cierra do
          begin
            while CFin <= Length(CodeVista[LFin]) do
            begin
              if CodeVista[LFin][CFin] = '(' then
                Inc(ProfD)
              else if CodeVista[LFin][CFin] = ')' then
                Dec(ProfD)
              else if (CodeVista[LFin][CFin] = ';') and (ProfD <= 0) then
              begin
                Cierra := True;
                Break;
              end;
              Inc(CFin);
            end;
            if not Cierra then
            begin
              Inc(LFin);
              CFin := 1;
            end;
          end;
          if not Cierra then
            Break;
          // su texto ORIGINAL: la cadena de un deprecated 'x' vive ahi
          for var KD := LD to LFin do
          begin
            var Desde := 1;
            if KD = LD then
              Desde := CD;
            var Hasta := Length(CodeLines[KD]);
            if KD = LFin then
              Hasta := CFin;
            Directivas := (Directivas + ' ' + Copy(CodeLines[KD], Desde, Hasta - Desde + 1).Trim).Trim;
          end;
          IDirFin := LFin;
          PosDirFin := CFin;
          LD := LFin;
          CD := CFin + 1;
        end;

        Lines := SplitToLines(Text);
        // la estructura del fichero (uses, cabecera, frontera, la clase, sus
        // secciones, lo que ya esta) se BUSCA en la vista del codigo, alineada
        // con Lines, y se ANCLA en Lines: un 'uses ...;' dentro de un
        // comentario recibia la rutina (INSERT en un .dpr, escrito DENTRO del
        // comentario y contestado como hecho) y un end. comentado negaba la
        // frontera (EDIT-049; sonda del lexico, 2-oct-2026)
        var VistaTexto := CodigoPascal(Text);
        var Codigo := SplitToLines(VistaTexto);

        // A program/library (.dpr) has no interface/implementation: a routine
        // is legal only BETWEEN the uses clause and the main begin..end.
        // Measured in the field (round 2, B3): inserting before 'end.' left
        // the .dpr uncompilable (E2070 + 2xE2029) - the post-write audit sees
        // structure, not grammar, so the placement must be right by design.
        // ...un PROGRAMA: un .dpr que empieza por package es un paquete (dcc lo compila en un .bpl;
        // lo decide la cabecera, EsFuenteDePaquete) y la rutina caia detras de su contains: se
        // trata como un .dpk (P2 del revisor del paisaje de la 1.35, medido en la 1.34.0)
        if (Ext = '.dpr') and not EsFuenteDePaquete(Text) then
        begin
          if A.Insert = 'metodo' then
            Exit(MsgText(SR_EDIT_INSERT_METODO_APLICA_DPR));
          var IAfter := -1;
          // EL lector de la clausula, hasta donde acaba ENTERA: la regex de una
          // linea que empezaba por uses y la primera que acabase en ';' metian
          // la rutina dentro de una rama {$IFDEF} del uses (V220; medido)
          var FinDeUses := FinDelUsesDelPrograma(Text);
          if FinDeUses > 0 then
          begin
            IAfter := LineaDePosicion(VistaTexto, FinDeUses) - 1;
            // con codigo detras en esa linea ('uses A; begin end.') caeria tras
            // el end.: se niega (un {$ENDIF} en la vista del codigo es blanco)
            var Cola := Codigo[IAfter].TrimRight;
            if (Cola <> '') and not Cola.EndsWith(';') then
              IAfter := -1;
          end
          else
          begin
            // detras de la CABECERA, por EL lector (Lsp.Pascal): la queria en
            // una sola linea que acabase en ';' (inventario del 10-oct-2026)
            var Cab: TCabeceraFuente;
            if CabeceraDeFuente(VistaTexto, Cab) and MatchText(Cab.Palabra, ['program', 'library']) then
            begin
              IAfter := LineaDePosicion(VistaTexto, Cab.Fin - 1) - 1;
              // y la linea de su ';' acaba en ';': en un 'program P; begin
              // end.' la rutina caeria detras del end. (se negaba y se niega)
              if not Codigo[IAfter].TrimRight.EndsWith(';') then
                IAfter := -1;
            end;
          end;
          if IAfter = -1 then
            Exit(MsgText(SR_EDIT_ENCUENTRO_FINAL_CABECERA_USES));
          // detras de donde ACABA esa linea: un comentario que se abre en ella
          // y cierra mas abajo se llevaba la rutina DENTRO, contestada como
          // colocada (revision de la 1.10.0, medido)
          IAfter := LineaQueCierra(Lines, IAfter);
          var AnclaDpr := Lines[IAfter];
          var RDpr := DoEdit(A.Path, AnclaDpr,
            AnclaDpr + #10#10 + string.Join(#10, CodeLines), IAfter + 1, False);
          // Si el motor se nego (un caracter que no cabe, la jaula), la
          // respuesta ES esa negativa: envuelta en el "colocada en" salia
          // como exito sin haber escrito nada (revision 27-sep-2026, medido)
          if EsFallo(RDpr) then
            Exit(RDpr);
          var NotaVis := '';
          if A.Visible then
            NotaVis := #10 + MsgText(SF_EDIT_VISIBLE_IGNORADO_PROGRAM);
          Exit(MsgFmt(SK_EDIT_INSERT_RUTINA_DPR_FMT,
            [IAfter + 1, LineaCitada(AnclaDpr), RDpr, NotaVis]));
        end;

        // LA frontera: donde acaban las declaraciones del implementation, por
        // EL lector (Lsp.PascalDecl: initialization, el begin del bloque
        // principal o el end final), si lo que la cierra empieza su linea: con
        // codigo delante en ella ('end; end.') la rutina caeria dentro de lo
        // de delante, y se niega. Si es el end, tiene que ser EL end. final
        // (EndsConPunto, y uno solo: dos son ramas de un IFDEF) - un end que el
        // lector no supo leer no es la frontera. Eran una regex de
        // 'initialization' y otra del end.: una unidad con 'begin ... end.'
        // recibia la rutina DENTRO de ese bloque (revisor 8, 10-oct-2026;
        // medido: E2070)
        var FrontIdx := -1;
        var FoundFront := False;
        var UFront := LeeFuentePascal(Text);
        try
          var PosFront := UFront.FinDeclaraciones;
          if PosFront > 0 then
          begin
            var EndsF := EndsConPunto(VistaTexto);
            var EsEnd := SameText(Copy(VistaTexto, PosFront, 3), 'end');
            FrontIdx := LineaDePosicion(VistaTexto, PosFront) - 1;
            var Atras := PosFront - 1;
            while (Atras >= 1) and not CharInSet(VistaTexto[Atras], [#10, #13]) and (VistaTexto[Atras] <= ' ') do
              Dec(Atras);
            // ...y los 'end.' de DETRAS del final solo cuentan si una directiva
            // puede hacerlos finales (ramas de un IFDEF): dcc no lee nada tras
            // el end. final, y una prosa que decia "end." otra vez negaba el
            // insert (B1 rev8 de la 1.18.2). La directiva, por EL clasificador
            // (ClasesPascal), no por una busqueda de '{$'
            var SoloSuEnd := (Length(EndsF) >= 1) and (EndsF[0].Ini = PosFront);
            if SoloSuEnd and (Length(EndsF) > 1) then
            begin
              var Clases := ClasesPascal(Text);
              for var PosD := PosFront to Length(Text) do
                if Clases[PosD] = cpDirectiva then
                begin
                  SoloSuEnd := False;
                  Break;
                end;
            end;
            FoundFront := ((Atras < 1) or CharInSet(VistaTexto[Atras], [#10, #13])) and
              (not EsEnd or SoloSuEnd);
            // ...y FUERA de todo condicional: una frontera dentro de un {$IFDEF}
            // (un initialization solo de DEBUG) metia la rutina DENTRO del
            // bloque - sin el simbolo, E2065 o una rutina que no existe - y se
            // contestaba que estaba en su sitio (W1 del revisor de cierre de la
            // 1.18.2, medido). Delante del condicional abierto mas externo, si
            // empieza su linea; si no, se niega como cualquier frontera rara
            if FoundFront then
            begin
              var PosIf := PrimerCondicionalAbierto(Copy(Text, 1, PosFront - 1));
              if PosIf > 0 then
              begin
                var AtrasIf := PosIf - 1;
                while (AtrasIf >= 1) and not CharInSet(Text[AtrasIf], [#10, #13]) and (Text[AtrasIf] <= ' ') do
                  Dec(AtrasIf);
                FoundFront := (AtrasIf < 1) or CharInSet(Text[AtrasIf], [#10, #13]);
                FrontIdx := LineaDePosicion(Text, PosIf) - 1;
              end;
            end;
          end;
        finally
          UFront.Free;
        end;
        if not FoundFront then
          Exit(MsgText(SR_EDIT_ENCUENTRO_FRONTERA_FINAL_UNIT));
        var FrontLine := Lines[FrontIdx];

        if A.Insert = 'rutina-global' then
        begin
          // visible=true son DOS escrituras (el cuerpo y la declaracion): si la
          // segunda no se puede, la primera se deshace; salia exito con una
          // nota y la rutina privada (verificacion de la tercera ronda)
          // una rutina con ese nombre que YA esta (global, o la declaracion de
          // un metodo) se AVISA, no se niega: dcc dira si es la misma, y no
          // somos la ninera (David, 23-sep). Se insertaba a ciegas (decima)
          var YaEsta := '';
          var RutinaRe := TRegEx.Create('^\s*' + PatronInicioDeRutina + '\s+' +
            TRegEx.Escape(MF.Groups[3].Value) + '\s*[(;:]', [roIgnoreCase]);
          for I := 0 to High(Codigo) do
            if RutinaRe.IsMatch(Codigo[I]) then
            begin
              YaEsta := #10 + MsgFmt(SN_EDIT_RUTINA_YA_EXISTE_FMT, [MF.Groups[3].Value, I + 1]);
              Break;
            end;
          var FotoVis: TFotoDeFicheros;
          if A.Visible then
            FotoVis.Toma([A.Path]);
          var R := DoEdit(A.Path, FrontLine,
            string.Join(#10, CodeLines) + #10#10 + FrontLine, FrontIdx + 1, False);
          if EsFallo(R) then
            Exit(R);
          var Extra := YaEsta;
          if A.Visible and EsMsg(R, SK_EDIT_ESCRITO_EN_FMT) then
          begin
            // La segunda escritura puede LANZAR (otro proceso coge el fichero
            // tras la primera): sin este try el cuerpo quedaba escrito y la
            // declaracion no, contestando "cierralo y repite" - y repetir
            // duplicaba la rutina (quinta revision, medido 12 de 12)
            var FalloTexto := '';
            var FalloCausa := '';
            try
              // si otro cambio el fichero tras la primera escritura, el escritor no lo pisa (SYS-047)
              // releido por EL lector, que mide la codificacion OTRA VEZ: la
              // primera escritura pudo fijarla (EDIT-080, un fichero que era
              // ASCII puro) y K es la de antes (B7 del revisor de la 1.28)
              var EncVis: string;
              var Crudas := SplitToLines(PatchLoadText(A.Path, EncVis));
              // LA regla de la seccion (FinDeSeccion, la de adduses): la primera vez
              // que la palabra sale entera en el codigo, este donde este en su linea.
              // Se buscaba una linea que solo dijera eso: con 'implementation uses X;'
              // no la habia, y se deshacia el cuerpo (revisor del paisaje de la 1.27, P10).
              // Por lineas, su helper (SeccionEnLineas, el del resumen de
              // delphi_symbols): la linea y la columna se contaban aqui a mano
              var Vista := CodigoPascal(string.Join(#10, Crudas));
              var ImpIdx, ColImp, Nada: Integer;
              if SeccionEnLineas(Vista, 'implementation', ImpIdx, ColImp, Nada) then
              begin
                // lo que la linea lleva delante de la palabra es del interface: se
                // queda en su linea, y la declaracion entre ello y el implementation
                var Delante := Copy(Crudas[ImpIdx], 1, ColImp - 1);
                var DesdeImp := Copy(Crudas[ImpIdx], ColImp, MaxInt);
                var Decl := string.Join(#10, FirmaLineas);
                if not Decl.EndsWith(';') then Decl := Decl + ';';
                if Directivas <> '' then
                  Decl := Decl + ' ' + Directivas;
                // la declaracion, con el juicio del form aplazado: ya lo dijo
                // el cuerpo, y una rutina en el interface no toca el enlace
                // (W7 del revisor de cierre: DSGN-021 dos veces)
                var R2: string;
                AplazaJuicioDeForm(True);
                try
                  // el ancla es LA linea tal cual esta (Implementation, o con
                  // un comentario detras): con el literal no casaba la que la
                  // busqueda encontro, y la declaracion caia y se deshacia el
                  // cuerpo (V202 de la 1.23.1)
                  R2 := DoEdit(A.Path, Crudas[ImpIdx], (if Delante.Trim = '' then Decl + #10#10 + Crudas[ImpIdx]
                    else Delante.TrimRight + #10 + Decl + #10#10 + DesdeImp), ImpIdx + 1, False);
                finally
                  AplazaJuicioDeForm(False);
                end;
                if EsMsg(R2, SK_EDIT_ESCRITO_EN_FMT) then
                  Extra := #10 + MsgFmt(SF_EDIT_VISIBLE_DECLARACION_ANADIDA_FMT, [Decl]) + #10 + R2
                else
                begin
                  FalloCausa := R2;
                  FalloTexto := MsgText(SF_EDIT_VISIBLE_NO_PUDE_ANADIR) + #10 + R2;
                end;
              end
              else
                FalloTexto := MsgText(SF_EDIT_VISIBLE_NO_ENCUENTRO_IMPLEMENTATION);
            except
              on E: Exception do
              begin
                FalloCausa := MsgExcepcion(E.ClassName, E.Message);
                FalloTexto := FalloCausa;
              end;
            end;
            if FalloTexto <> '' then
            begin
              Exit(FotoVis.Deshaz(MsgConCausa(SR_EDIT_VISIBLE_DESHECHO_FMT, FalloCausa, [FalloTexto]), FalloTexto));
            end;
          end;
          Exit(MsgFmt(SK_EDIT_INSERT_RUTINA_ANTES_FMT,
            [FrontIdx + 1, LineaCitada(FrontLine), R, Extra]));
        end;

        // insert = 'metodo'
        if A.ClassName_.Trim = '' then
          Exit(MsgText(SR_EDIT_INSERT_METODO_NECESITA_INCLASS));
        // LA clase, de EL lector de clases (Lsp.PascalDecl): la declarada,
        // con la linea de su nombre, la de su 'end', sus secciones y sus
        // rutinas - las SUYAS, no las de un tipo anidado. Leida por lineas, la
        // primera 'TFoo = class' era una declaracion adelantada, y la de una
        // sin cuerpo ('EMio = class(Exception);') o la de una linea tomaban el
        // 'end;' de la clase siguiente: la declaracion caia dentro de un
        // metodo de otra (E2070); el 'public' de un tipo anidado era el de la
        // clase, y el metodo caia en el anidado (medido el 4-oct-2026)
        var IClase := -1;
        var IFin := -1;
        var SinCuerpo := False;
        var Secciones: TArray<TSeccionPas> := [];
        var RutinasClase: TArray<TMiembroPas> := [];
        // con su contenedor si va anidada y los parametros genericos de cada
        // nivel (TCaja<T>.Foo): sin ellos se escribia TCaja.Foo, que no
        // compila, y la implementacion que ya estaba no se veia (revision de
        // la 1.13.0). Un class helper tambien lleva metodos
        var ClaseCompleta := A.ClassName_;
        var PatronClase := '';
        var Unidad := LeeFuentePascal(Text);
        try
          var Clase := Unidad.Clase(A.ClassName_, [ctClase, ctAyudante]);
          if Clase <> nil then
          begin
            IClase := Clase.Linea;
            IFin := Clase.LineaFin;
            SinCuerpo := Clase.SinCuerpo;
            Secciones := Clase.Secciones;
            RutinasClase := Clase.Rutinas;
            ClaseCompleta := Unidad.NombreDeImplementacion(Clase);
            PatronClase := Unidad.PatronDeImplementacion(Clase);
          end;
        finally
          Unidad.Free;
        end;
        if IClase = -1 then
          Exit(MsgFmt(SR_EDIT_ENCUENTRO_CLASS_FMT, [A.ClassName_, TPath.GetFileName(A.Path)]));
        if SinCuerpo then
          Exit(MsgFmt(SR_EDIT_CLASE_SIN_CUERPO_FMT, [A.ClassName_, IClase + 1, ExtractoDeLinea(Lines, IClase + 1)]));
        if IFin = -1 then
          Exit(MsgFmt(SR_EDIT_ENCUENTRO_END_CIERRE_CLASE_FMT, [A.ClassName_]));
        if IFin <= IClase then
          Exit(MsgFmt(SR_EDIT_CLASE_EN_UNA_LINEA_FMT, [A.ClassName_, IClase + 1, ExtractoDeLinea(Lines, IClase + 1)]));

        // COLISION (campo, hermes 17-sep): la firma de un metodo vive DOS
        // veces (interface + implementation) y la tool escribia las dos a
        // ciegas - si la clase YA declaraba el metodo, la segunda declaracion
        // es E2254/E2537 seguro. Se mira cada mitad por separado y solo se
        // escribe la que falta; entero = rechazo con el camino.
        // La declaracion, entre las rutinas de LA clase (las de un tipo
        // anidado no son suyas: con una linea por rutina de su rango, un
        // metodo del mismo nombre en la anidada "ya estaba"); la
        // implementacion, cualificada con su nombre completo
        var Nombre := MF.Groups[3].Value;
        var IDeclExiste := -1;
        for var R in RutinasClase do
          if MismoIdentificador(R.Nombre, Nombre) then
          begin
            IDeclExiste := R.Linea;
            Break;
          end;
        // la clase por el patron del lector (TFoo y TFoo<T> son dos tipos); el
        // metodo con SUS parametros genericos si los lleva, y blancos alrededor
        // del punto como entre niveles: TFoo.Bar<T>(X: T) no casaba y se
        // escribia una segunda implementacion (E2004; revisor del paisaje de
        // la 1.28, J1)
        var ImplRe := TRegEx.Create('^\s*' + PatronInicioDeRutina + '\s+' +
          PatronClase + '\s*\.\s*' + TRegEx.Escape(Nombre) + '(?:\s*<[^<>;()]*>)?\s*[(;:]', [roIgnoreCase]);
        var IImplExiste := -1;
        for I := 0 to High(Codigo) do
          if ImplRe.IsMatch(Codigo[I]) then
          begin
            IImplExiste := I;
            Break;
          end;
        if (IDeclExiste >= 0) and (IImplExiste >= 0) then
          Exit(MsgFmt(SR_EDIT_EXISTE_ENTERO_DECLARACION_LINEA_FMT,
            [A.ClassName_, Nombre, IDeclExiste + 1, IImplExiste + 1]));
        if IImplExiste >= 0 then
          Exit(MsgFmt(SR_EDIT_EXISTE_IMPLEMENTACION_LINEA_PERO_FMT,
            [A.ClassName_, Nombre, IImplExiste + 1]));

        // Dos escrituras (la declaracion y la implementacion): todo o nada.
        // Si la segunda falla o LANZA, la primera se deshace; quedaba "a
        // medias" y, por la excepcion, ni eso se decia (quinta revision)
        // lo que el bloque traia para la declaracion (atributos, directivas)
        // no se pierde en silencio cuando la declaracion ya estaba
        var NotaCabecera := '';
        if (IDeclExiste >= 0) and ((Length(AtribLineas) > 0) or (Directivas <> '')) then
          NotaCabecera := #10 + MsgFmt(SN_EDIT_CABECERA_NO_ANADIDA_FMT,
            [(string.Join(' ', AtribLineas) + ' ' + Directivas).Trim, IDeclExiste + 1]);
        var FotoMet: TFotoDeFicheros;
        FotoMet.Toma([A.Path]);
        var R1 := '';
        var DeclLinea := '';
        var LineaSeccion := ''; // la palabra de una seccion que se crea, con su salto
        var DeclNota := '';
        var NotaPublished := '';
        var NotaSeccion := ''; // EDIT-143: la seccion que no tenia la clase se creo
        if IDeclExiste >= 0 then
          DeclNota := MsgFmt(SF_EDIT_CLASE_YA_DECLARABA_FMT,
            [Nombre, IDeclExiste + 1])
        else
        begin
        var IDecl := IFin;
        var Vis := SinMayusculas(A.Visibility.Trim);
        if Vis = 'default' then
          Vis := PalabraDeVisibilidad(vpPublicada, False);
        // la palabra, por EL lector de las secciones (Lsp.PascalDecl), y escrita como
        // la escribe el IDE: una que no es una visibilidad ya no puede llegar a ser
        // una seccion nueva
        if Vis <> '' then
        begin
          var VisV: TVisibilidadPas;
          var VisE: Boolean;
          if not VisibilidadDePalabra(Vis, VisV, VisE) then
            Exit(MsgFmt(SR_EDIT_VISIBILIDAD_NO_ES_FMT, [A.Visibility.Trim]));
          Vis := PalabraDeVisibilidad(VisV, VisE);
        end;
        var SeccionNueva := '';
        // Sin visibility, un metodo que el designer pareja YA cablea como
        // evento (OnClick = Nombre) va a published: es lo unico que resuelve
        // el streaming (hermes, 25-sep-2026: cayo en public, build verde,
        // "Invalid property value" al cargar el form en Zorin).
        if Vis = '' then
          for var Dsg in DesignersDeUnidad(A.Path) do
            if DesignerWiresMethodFile(Dsg, Nombre) then
            begin
              Vis := PalabraDeVisibilidad(vpPublicada, False);
              NotaPublished := MsgFmt(SN_PATCH_INSERT_PUBLISHED_BY_EVENT_FMT,
                [TPath.GetFileName(Dsg), Nombre]);
              Break;
            end;
        // las secciones son las de LA clase (Secciones, del lector): su
        // palabra, en orden; la pedida acaba donde empieza la siguiente
        if Vis <> '' then
        begin
          var KVis := -1;
          for var KS := 0 to High(Secciones) do
            if Secciones[KS].Palabra = Vis then
            begin
              KVis := KS;
              Break;
            end;
          if KVis = -1 then
          begin
            // A form class keeps components and event handlers in the
            // IMPLICIT published section right after the class header, with
            // no keyword line. 'published' must land there - the most common
            // VCL case (round 2, C1). But it must go AFTER the last member of
            // that section (after the component fields), never right after the
            // header: a method before a field is E2169 (round 3, C1-bis). The
            // first explicit visibility specifier ends the implicit section.
            // ...y solo en la clase RAIZ de un designer de su unidad (un form,
            // un frame, un modulo: lo dice la cabecera de su designer,
            // DesignerHeaderName): en otra clase esa seccion es PUBLIC si no
            // tiene RTTI, y "published" acababa en public. Ahi la seccion
            // published se CREA, como cualquier otra que falta (C2 de la 1.34;
            // EDIT-144 lo decia despues, medido con clientes Haiku)
            var EsRaiz := False;
            // solo para published; y un designer que no se deja leer (cogido por
            // otro proceso) no tumba el insert: sin saberlo, se crea la seccion,
            // que compila igual (D5 del cierre de la 1.34: se preguntaba en toda
            // seccion que faltaba, y su lectura lanza)
            if Vis = PalabraDeVisibilidad(vpPublicada, False) then
              for var Dsg in DesignersDeUnidad(A.Path) do
              begin
                var DNombre, DClase: string;
                try
                  if TFile.Exists(Dsg) and DesignerHeaderName(Dsg, DNombre, DClase) and
                     MismoIdentificador(DClase, A.ClassName_) then
                  begin
                    EsRaiz := True;
                    Break;
                  end;
                except
                  // ilegible: no se sabe si es su raiz
                end;
              end;
            if (Vis = PalabraDeVisibilidad(vpPublicada, False)) and EsRaiz then
            begin
              if Length(Secciones) > 0 then
                IDecl := Secciones[0].Linea;
              // y la respuesta dice adonde fue y que es esa seccion (EDIT-144)
              NotaSeccion := MsgText(SN_EDIT_SECCION_IMPLICITA);
            end
            else
            begin
              // la seccion que falta se CREA (era EDIT-055, una negativa: C7 del
              // cierre de la 1.32.0): delante de la primera de rango mayor
              // (RangoDeSeccion, el orden en que el IDE las guarda), o al final
              var VisV: TVisibilidadPas;
              var VisE: Boolean;
              VisibilidadDePalabra(Vis, VisV, VisE);
              NotaSeccion := MsgText(SF_EDIT_SECCION_AL_FINAL);
              for var KS := 0 to High(Secciones) do
              begin
                var SV: TVisibilidadPas;
                var SE: Boolean;
                if VisibilidadDePalabra(Secciones[KS].Palabra, SV, SE) and
                   (RangoDeSeccion(SV, SE) > RangoDeSeccion(VisV, VisE)) then
                begin
                  IDecl := Secciones[KS].Linea;
                  NotaSeccion := MsgFmt(SF_EDIT_SECCION_ANTES_DE_FMT, [Secciones[KS].Palabra]);
                  Break;
                end;
              end;
              SeccionNueva := Vis;
              NotaSeccion := MsgFmt(SN_EDIT_SECCION_CREADA_FMT, [A.ClassName_, Vis, NotaSeccion]);
            end;
          end
          else if KVis < High(Secciones) then
            IDecl := Secciones[KVis + 1].Linea;
        end;
        // se escribe detras de la linea IDecl - 1: nunca encima de la cabecera
        // (una palabra de visibilidad en la misma linea que el nombre)
        if IDecl <= IClase then
          IDecl := IClase + 1;
        // la sangria, la del primer miembro (ni una linea en blanco o solo
        // comentario, ni la de una palabra de visibilidad)
        var Sangria := '    ';
        for I := IClase + 1 to IFin - 1 do
        begin
          var TrimL := Codigo[I].Trim;
          var IsSec := False;
          for var S2 in Secciones do
            if S2.Linea = I then
              IsSec := True;
          if (TrimL <> '') and not IsSec then
          begin
            Sangria := LeadingWhite(Lines[I]);
            Break;
          end;
        end;
        // la palabra de la seccion nueva, con la sangria de las que tiene la clase
        // (o la de su cabecera, como la plantilla del IDE: 'private' bajo 'TForm1'),
        // encima de la declaracion; la respuesta cita la declaracion
        if SeccionNueva <> '' then
          LineaSeccion := LeadingWhite(Lines[(if Length(Secciones) > 0 then Secciones[0].Linea else IClase)]) +
            SeccionNueva + #10;
        for var LAtr in AtribLineas do
          DeclLinea := DeclLinea + Sangria + LAtr + #10;
        DeclLinea := DeclLinea + Sangria + FirmaLineas[0];
        for I := 1 to High(FirmaLineas) do
          DeclLinea := DeclLinea + #10 + Sangria + '  ' + FirmaLineas[I];
        if not DeclLinea.EndsWith(';') then DeclLinea := DeclLinea + ';';
        if Directivas <> '' then
          DeclLinea := DeclLinea + ' ' + Directivas;
        var AnclaDecl := Lines[IDecl - 1];
        // la declaracion se escribe con el juicio del form APLAZADO: lo dice
        // la implementacion, que viene siempre detras (y si falla, esta mitad
        // se deshace); con un form ya roto salia DSGN-021 dos veces (W7 del
        // revisor de cierre)
        AplazaJuicioDeForm(True);
        try
          R1 := DoEdit(A.Path, AnclaDecl, AnclaDecl + #10 + LineaSeccion + DeclLinea, IDecl, False);
        finally
          AplazaJuicioDeForm(False);
        end;
        if not EsMsg(R1, SK_EDIT_ESCRITO_EN_FMT) then
          Exit(MsgConCausa(SR_EDIT_INSERT_FALLO_MITAD1_FMT, R1, [A.ClassName_, R1]));
        end;
        // la implementacion, sin los atributos ni las directivas: van en la
        // declaracion (medido: alli la RTTI ve el atributo, y una directiva de
        // metodo en la implementacion es E2070)
        var ImplLineas := TArray<string>.Create();
        var IFirmaImpl := 0;
        for I := 0 to High(CodeLines) do
        begin
          if (I >= IAtrIni) and (I < IFirmaIni) and (CodeVista[I].Trim <> '') then
            Continue; // un atributo
          var LnImpl := CodeLines[I];
          if Directivas <> '' then
          begin
            if (I > IFirmaFin) and (I < IDirFin) then
              Continue; // una linea solo de directivas
            if (I = IFirmaFin) and (I = IDirFin) then
              LnImpl := (Copy(LnImpl, 1, PosCierre) + Copy(LnImpl, PosDirFin + 1, MaxInt)).TrimRight
            else if I = IFirmaFin then
              LnImpl := Copy(LnImpl, 1, PosCierre).TrimRight
            else if I = IDirFin then
            begin
              LnImpl := Copy(LnImpl, PosDirFin + 1, MaxInt);
              if LnImpl.Trim = '' then
                Continue;
            end;
          end;
          if I = IFirmaIni then
            IFirmaImpl := Length(ImplLineas);
          ImplLineas := ImplLineas + [LnImpl];
        end;
        // la clase, detras de la palabra de la rutina que da la vista: una
        // firma con su comentario delante en la misma linea se quedaba sin
        // cualificar
        var MQ := TRegEx.Match(CodeVista[IFirmaIni],
          '\b' + PatronPalabraDeRutina + '\s+', [roIgnoreCase]);
        var FirmaCual := ImplLineas[IFirmaImpl];
        if MQ.Success then
          Insert(ClaseCompleta + '.', FirmaCual, MQ.Index + MQ.Length); // TOuter.TInner si va anidada
        FirmaCual := FirmaCual.Trim;
        ImplLineas[IFirmaImpl] := FirmaCual;
        // la frontera, en SU linea: la declaracion recien escrita la bajo
        // tantas lineas como tiene. Sin numero, un 'end.' dentro de un
        // comentario hacia el ancla doble y se deshacian las dos mitades
        // (revision de la 1.10.0, medido; la rutina-global ya lo llevaba)
        var LineaFront := FrontIdx + 1;
        if IDeclExiste < 0 then
          Inc(LineaFront, Length(LineasDelTexto(LineaSeccion + DeclLinea)));
        var R2 := '';
        try
          // si otro cambio el fichero tras la primera escritura, el escritor no lo pisa (SYS-047)
          R2 := DoEdit(A.Path, FrontLine, string.Join(#10, ImplLineas) + #10#10 + FrontLine, LineaFront, False);
        except
          on E: Exception do
            R2 := MsgExcepcion(E.ClassName, E.Message);
        end;
        if not EsMsg(R2, SK_EDIT_ESCRITO_EN_FMT) then
        begin
          if DeclNota <> '' then
            Exit(MsgConCausa(SR_EDIT_INSERT_FALLO_IMPLEMENTACION_FMT, R2, [R2]));
          Exit(FotoMet.Deshaz(MsgConCausa(SR_EDIT_INSERT_METODO_DESHECHO_FMT, R2, [R2]), R2));
        end;
        if DeclNota <> '' then
          Exit(MsgFmt(SK_EDIT_INSERT_METODO_SOLO_IMPL_FMT,
            [A.ClassName_, DeclNota, LineaCitada(FirmaCual, 70), R2]) + NotaCabecera);
        Exit(MsgFmt(SK_EDIT_INSERT_METODO_DOS_MITADES_FMT,
          [A.ClassName_, IfThen(NotaPublished <> '', #10'  ' + NotaPublished, '') +
           IfThen(NotaSeccion <> '', #10'  ' + NotaSeccion, ''),
           LineaCitada(DeclLinea), R1, LineaCitada(FirmaCual, 70), R2]));
      end;

      // ---------- DELETE LINE ----------
      if A.DeleteLine then
      begin
        Result := DeleteDeLineaDenegado(A.HasOld, A.OldLine, A.NewText, A.AtLine);
        if Result <> '' then
          Exit;
        Exit(DoEdit(A.Path, A.OldLine, '', A.AtLine, IsDesigner, True, A.ToLine));
      end;

      // new without anchor: measured pattern where generic edit tools rewrite
      // the whole file. Explicit rejection, never creative interpretation.
      if (not A.HasOld or (A.OldLine = '')) and A.HasNew then
        Exit(MsgText(SR_EDIT_NEW_SIN_ANCLA));
      if not A.HasOld then
        Exit(MsgText(SR_EDIT_FALTAN_PARAMETROS_MODOS_OLD));
      if not A.HasNew then
        Exit(MsgText(SR_EDIT_HAS_PASADO_OLD_PERO));

      Result := DoEdit(A.Path, A.OldLine, A.NewText, A.AtLine, IsDesigner,
        False, A.ToLine, A.Ensayo);
    except
      on E: Exception do
        Result := MsgExcepcion(E.ClassName, E.Message);
    end;
  finally
    LeaveFileEdit;
  end;
end;

function NotaDeRango(ABorra: Boolean; ACuantas, ADesde: Integer; const AFichero: string): string;
begin
  if ABorra then
    Result := MsgFmt(SN_RANGE_DELETED_FMT, [ACuantas, ADesde + 1, ADesde + ACuantas, AFichero])
  else
    Result := MsgFmt(SN_RANGE_REPLACED_FMT, [ACuantas, ADesde + 1, ADesde + ACuantas, AFichero]);
end;

function AnclaDeUnaLineaConSalto(const AOld, ANew: string; ADelete: Boolean): string;
begin
  Result := AOld;
  if not TieneSalto(AOld) then
    Exit;
  var L := LineasDelAncla(AOld);
  if (Length(L) = 1) and (ADelete or ((ANew.Trim <> '') and (L[0].Trim <> ''))) then
    Result := L[0];
end;

function TandaDeUnBloque(const AOld, ANew, AFragment: string; AAtLine, AToLine: Integer;
  ADelete: Boolean; out ANegativa: string): string;
begin
  Result := '';
  ANegativa := '';
  if not TieneSalto(AOld) or (AFragment <> '') or (ADelete and (ANew <> '')) then
    Exit;
  // una linea con su salto final es una linea: con toline, la primera del rango
  var Old := AnclaDeUnaLineaConSalto(AOld, ANew, ADelete);
  // el bloque dice lo que se cambia, o lo dice el rango: los dos no (como en
  // una entrada de edits)
  if (AToLine > 0) and TieneSalto(Old) then
  begin
    ANegativa := MsgText(SR_RANGE_WITH_BLOCK) + NotaDeAlias(['toline']);
    Exit;
  end;
  var Tanda := TJSONArray.Create;
  try
    var Entrada := TJSONObject.Create;
    Tanda.AddElement(Entrada);
    Entrada.AddPair('old', Old);
    if AToLine > 0 then
      Entrada.AddPair('toline', TJSONNumber.Create(AToLine));
    // el delete viaja: se cambiaba por un new vacio y la entrada no sabia que era
    // un borrado (revisor del paisaje de la 1.29.3)
    if ADelete then
      Entrada.AddPair('delete', TJSONBool.Create(True))
    else
      Entrada.AddPair('new', ANew);
    if AAtLine > 0 then
      Entrada.AddPair('atline', TJSONNumber.Create(AAtLine));
    Result := Tanda.ToJSON;
  finally
    Tanda.Free;
  end;
end;

{ Una linea que es solo estructura (end, begin, un parentesis...) se repite
  legitimamente encima o debajo de otra igual: un form y su ultimo
  componente acaban los dos en "end". El aviso de "ancla repetida" saltaba
  al insertar un objeto al final de un .dfm (revision 27-sep-2026). }
function EsSoloEstructura(const S: string): Boolean;
begin
  Result := MatchText(S.Trim, ['end', 'end;', 'end.', 'begin', 'else', 'try',
    'finally', 'except', ')', ');', 'end)', 'end);']);
end;

{ La salida sin convertir de un caracter que no cabe, en un FUENTE: su
  literal Pascal. Uno del BMP, #$XXXX o ChrW/WideChar; uno de fuera (un
  emoji), su PAR de sustitutos o Char.ConvertFromUtf32, por la RTL: ChrW no
  llega mas alla de $FFFF (r5-L1 de la 1.18.0). }
function SalidaPascalDe(ACodigo: Integer): string;
var
  Par, Alto, Bajo, Hex: string;
begin
  // un sustituto suelto no tiene literal que valga: es medio caracter
  if (ACodigo >= $D800) and (ACodigo <= $DFFF) then
    Exit('');
  Hex := IntToHex(ACodigo, 4);
  if ACodigo <= $FFFF then
    Exit(MsgFmt(SF_EDIT_LITERAL_PASCAL_FMT, [Hex, Hex, Hex, Hex]));
  Par := Char.ConvertFromUtf32(UCS4Char(ACodigo));
  Alto := IntToHex(Ord(Par[1]), 4);
  Bajo := IntToHex(Ord(Par[2]), 4);
  Result := MsgFmt(SF_EDIT_LITERAL_PASCAL_PAR_FMT, [Alto, Bajo, Alto, Bajo, Hex]);
end;

function DoEdit(const APath, AOld, ANew: string; AAtLine: Integer;
  AIsDesigner: Boolean; ADelete: Boolean = False;
  AToLine: Integer = 0; AEnsayo: Boolean = False): string;
var
  B, NewBytes, After: TBytes;
  K: TEncKind;
  Text, Eol: string;
  M, D: TMetrics;
  Lines: TArray<string>;
  Hits: TArray<Integer>;
  I, HitIdx: Integer;
  Replacement: string;
  Warnings: TStringList;

  function HighCount(const S: string): Integer;
  var
    X: Byte;
    KH: TEncKind;
  begin
    Result := 0;
    // The BOM belongs to the FILE, not to any line of text: encoding a text
    // fragment as utf8-bom would smuggle 3 phantom high bytes into the
    // accounting (measured false positive: "expected 0, got 3").
    KH := K;
    if (KH = ekUtf8Bom) or (KH in ENC_ANCHAS) then
      KH := ekUtf8; // sin BOM, y UTF-16/32 en el mismo cuerpo UTF-8 que mide Measure
    try
      for X in EncodeText(S, KH, False) do // medir, no escribir
        if X > 127 then
          Inc(Result);
    except
      Result := -1;
    end;
  end;

begin
  // por la lectura de la casa: dentro del cerrojo apunta la base de la edicion, la que el escritor
  // compara antes de renombrar (D04 de la auditoria diferencial de la 1.36.0)
  B := LeeBytes(APath, [ltJaula]);
  // la regla de ida y vuelta, en el escritor (David, 9-oct-2026): lo que no
  // vuelve igual por su codificacion no se reescribe - cambiaria bytes que
  // nadie toco (un UTF-32 mal formado, un BOM de UTF-8 con el cuerpo roto)
  var NoVuelve := ReescrituraDenegada(APath, B, K);
  if NoVuelve <> '' then
    Exit(NoVuelve);
  Text := DecodeBytes(B, K);
  M := Measure(B);
  Eol := NombreDelSalto(SaltoDominante(Text)); // la regla de todos (el de los avisos de abajo)

  if TieneSalto(AOld) then
    Exit(MsgText(SR_PATCH_ANCHOR_MULTILINE));
  // un ancla vacia solo vale para borrar una linea EN BLANCO por su numero
  // (P3-L9): no hay texto que copiar; lo comprueba LineaEnBlancoDenegada
  // ...y UNA: un rango (toline) sin un ancla de texto no (M-3 del revisor)
  if (AOld.Trim = '') and ADelete and (AToLine > 0) then
    Exit(MsgText(SR_EDIT_RANGO_SIN_OLD) + NotaDeAlias(['toline']));
  var EnBlanco := (AOld.Trim = '') and ADelete and (AAtLine > 0);
  if (AOld.Trim = '') and not EnBlanco then
    Exit(MsgText(SR_EDIT_ANCLA_ESTA_VACIA_SOLO));
  // (un U+FFFD en el ancla no se niega aqui: es la pista de un ancla que no
  // casa, la de AnclaPerdida; negado antes de buscar, una linea que lo lleva
  // de verdad no se podia editar - E3 de A15)

  Lines := SplitToLines(Text);
  if EnBlanco then
  begin
    var NoBlanca := LineaEnBlancoDenegada(Lines, CuantasLineasReales(Lines), AAtLine,
      TPath.GetFileName(APath));
    if NoBlanca <> '' then
      Exit(NoBlanca);
  end;
  Hits := LineasDondeCasaElAncla(Lines, AOld); // la regla del motor
  Warnings := TStringList.Create;
  try
    // cual de ellas, o por que ninguna: LA eleccion de las tools (LineaDelAncla)
    var Eleccion := LineaDelAncla(Lines, Hits, AOld, AAtLine, TPath.GetFileName(APath), HitIdx);
    if Eleccion <> '' then
      Exit(Eleccion);

    // EL RANGO. Con AToLine el ancla deja de ser una linea y pasa a ser la
    // PRIMERA de un tramo que acaba en AToLine, incluida. Las reglas de un
    // rango no tienen nada de Pascal, asi que viven en RangoHasta y de ahi
    // tira tambien el motor de texto plano: una sola puerta.
    var Reales := CuantasLineasReales(Lines); // sin la fantasma del salto final
    var Fin: Integer;
    var MalRango := RangoHasta(APath, HitIdx, AToLine, Reales, Fin);
    if MalRango <> '' then
      Exit(MalRango);
    var Cuantas := Fin - HitIdx + 1;
    // Lo que SALE, para el recuento de bytes altos de mas abajo. Con un rango
    // no es el ancla: son TODAS las lineas que se van. Contar solo el ancla
    // dispararia el aviso de "acentos fuera de cuadro" -que manda PARAR- en
    // cualquier rango que incluyese una linea con acentos.
    var Salido := AOld;
    if Cuantas > 1 then
      Salido := string.Join(#10, Copy(Lines, HitIdx, Cuantas));

    // La sangria que el ancla dejo fuera: LA regla de las dos tools
    // (SangraComoLaLinea). Aqui iba otra: el resto de la linea delante de la
    // PRIMERA linea de new, SIEMPRE - con new ya sangrado salia doble, y las
    // demas lineas de new sin ella (medido el 6-oct-2026: 4 + 4 = 8 espacios).
    // LA regla del salto final, la misma en las dos tools y en los bloques
    // (LineasDeNew): uno es el fin de linea; cada uno de mas, una en blanco.
    Replacement := string.Join(#10, SangraComoLaLinea(Lines[HitIdx], AOld, LineasDeNew(ANew)));
    // Empty replacement (old given + new='') blanks the line - a legitimate
    // edit. Never index Split()[0] on it: '' yields an empty array (measured
    // Access Violation in the field test) - PrimerTrozo, Lsp.Args. Line
    // DELETION is delete:true.
    var NewFirst := PrimerTrozo(Replacement, [#10]);
    // las que ocupan el sitio del tramo; ninguna con delete: se va entero
    // (sin rango, Cuantas = 1)
    var Nuevas: TArray<string> := nil;
    if not ADelete then
    begin
      // un Replacement vacio deja la linea EN BLANCO (borrarla es delete);
      // ''.Split da un array vacio, que el compositor tomaria por borrar.
      // Partido UNA vez: el aviso de duplicada, el eco, las llaves y la
      // insercion en un metodo cuentan de aqui (V88 de la 1.23.1: se partia
      // seis veces, y en dos una linea en blanco escrita contaba cero)
      if Replacement = '' then
        Nuevas := ['']
      else
        Nuevas := Replacement.Split([#10]);
      // An insert that repeats the line above or below is almost always the
      // anchor line sent twice by mistake: it compiles, it is invisible, and
      // it cost an agent eight calls to find and undo (field round 10).
      if not ADelete and (Replacement <> '') then
      begin
        var LastNew := Nuevas[High(Nuevas)];
        if (HitIdx > 0) and (Lines[HitIdx - 1].Trim <> '') and
           not EsSoloEstructura(NewFirst) and
           (Lines[HitIdx - 1].Trim = NewFirst.Trim) then
          Warnings.Add(MsgFmt(SN_EDIT_DUP_ABOVE_FMT, [HitIdx, LineaCitada(NewFirst)]));
        // Con un rango, la linea de debajo esta DENTRO de lo que se va: no
        // es una duplicacion, es material a punto de desaparecer.
        // El numero es el de la linea en el fichero RESULTANTE (el que la
        // respuesta ensena): debajo de todo lo insertado, no del ancla
        if (Cuantas = 1) and (HitIdx < High(Lines)) and (Lines[HitIdx + 1].Trim <> '') and
           not EsSoloEstructura(LastNew) and
           (Lines[HitIdx + 1].Trim = LastNew.Trim) then
          Warnings.Add(MsgFmt(SN_EDIT_DUP_BELOW_FMT,
            [HitIdx + Length(Nuevas) + 1, LineaCitada(LastNew)]));
      end;
    end;

    var Joined: string;
    var EolSep := SaltoDominante(Text); // el mismo salto que dice la cabecera
    // El compositor de todos (CambiaLineasEnSuTexto): el tramo por las
    // nuevas, con EolSep entre ellas - un new de varias lineas no deja LF en
    // un CRLF (regresion de la octava revision, cazada en la novena por
    // EDIT-082) - y cada linea de fuera con SU salto: unidas todas al
    // dominante, un fichero mixto salia entero a ese salto (1.18.2)
    Joined := CambiaLineasEnSuTexto(Text, HitIdx, Cuantas, Nuevas, EolSep);
    // Nada cambia (old == new): no se escribe ni se copia, y se dice.
    // Contestaba WRITTEN con una copia de un fichero identico (quinta
    // revision). La gemela, en Lsp.TextEdit.DoEditLine.
    if Joined = Text then
      Exit(MsgFmt(SN_EDIT_SIN_CAMBIOS_FMT, [HitIdx + 1, TPath.GetFileName(APath)]));

    // el primer caracter no ASCII de un fuente que no tenia codificacion
    // elige la que dcc lee bien (4.1 de la 1.18.0); el resto, la suya. La K
    // nueva vale tambien para el recuento de bytes altos y el eco
    // el origen, ANTES de escribir (despues, la huella ya es la nueva y el
    // fichero de antes pareceria de otro): para EDIT-080, abajo
    var Existia, TeniaCodificacion: Boolean;
    var KOrigen: TEncKind;
    OrigenDeLaLlamada(APath, B, True, Existia, TeniaCodificacion, KOrigen);
    var KLeida := K;
    K := EncAlEscribir(APath, K, B, True, Joined);
    // si esta escritura CAMBIA la codificacion (una tanda que paso de la ANSI a
    // UTF-8 con BOM: la decide lo de antes de la llamada), lo de antes se
    // cuenta en la nueva: un acento de un byte pasaba a dos y EDIT-081 pedia
    // restaurar un fichero bien escrito (medido el 9-oct-2026). Si lo de antes
    // no cabe en K (una entrada anterior puso una Omega y esta la quita), lo
    // que sale tampoco se cuenta en K (HighCount = -1) y EDIT-081 no mira
    if K <> KLeida then
      try
        M := Measure(EncodeText(Text, K));
      except
        on ECaracterNoCabe do
          ;
      end;
    try
      // lo que sustituye: un sustituto suelto que ya estaba se escribe como
      // estaba, si K lo escribe tal cual (EncodeText; revisor de la 1.18.1)
      NewBytes := EncodeText(Joined, K, True, Text);
    except
      on E: ECaracterNoCabe do
      begin
        // la negativa la compone la excepcion; la salida del literal Pascal,
        // solo en un fuente (decima revision)
        if EsRutaDeFuente(APath) then
          Exit(E.Message + SalidaPascalDe(E.Codigo));
        Exit(E.Message);
      end;
    end;

    // ...y lo que se escribe tiene que leerse igual (EDIT-122): el ensayo tambien
    var Cambia := LecturaCambiada(APath, NewBytes, K);
    if Cambia <> '' then
      Exit(Cambia);

    // ENSAYO: hasta aqui todo lo que el motor comprueba; lo que preguntaria el
    // escritor, y nada mas (el preview de un changeset; decima revision)
    if AEnsayo then
      Exit(SustitucionDenegada(APath));
    // un form que se leia y esta edicion deja ilegible para el parser del IDE
    // no se escribe (DSGN-124), como no lo escribe el disenador: se escribia y
    // se avisaba despues (B3 de la 1.28). Dentro de una tanda o un changeset
    // juzga quien agrupa, sobre lo que queda: un paso intermedio puede no leerse
    if AIsDesigner and (GJuicioDeFormAplazado = 0) then
    begin
      var Rompe := NegativaDelParser(TPath.GetFileName(APath), Text, Joined, EncName(K), False);
      if Rompe <> '' then
        Exit(Rompe);
    end;
    // un fuente que tenia su end. final y esta edicion deja sin ninguno no se
    // escribe (EDIT-133): se escribia y lo decia despues EDIT-085, con la orden
    // de deshacer (Hermes, dirigido de la 1.29: una edicion se lo llevo).
    // Como el form de arriba, en una tanda o un changeset juzga quien agrupa
    if not AIsDesigner and (GJuicioDeFormAplazado = 0) then
    begin
      var SinEnd := SinEndFinalDenegado(APath, Text, Joined);
      if SinEnd <> '' then
        Exit(SinEnd);
    end;
    var CopyNote := BackupFile(APath);
    AtomicWrite(APath, NewBytes);

    var NotaRelectura: string;
    After := RelecturaDe(APath, NewBytes, NotaRelectura);
    D := Measure(After);
    var AfterText := DecodeBytes(After, K);
    var AfterLines := LineasDelTexto(AfterText); // el eco sin la fantasma ("6|" de 5)

    var Ctx := MsgText(SF_EDIT_NO_LOCALIZAR_LINEA_NUEVA);
    // El sitio se SABE: la sustitucion empieza justo donde estaba el ancla.
    // Buscar la primera linea del texto nuevo DESDE ARRIBA sacaba otra
    // region entera cuando esa linea es de las que se repiten - un "begin",
    // un "var", un "end;" - y entonces el agente comprobaba su edicion
    // mirando un trozo de fichero que no era el suyo (medido el 2026-09-20:
    // edicion en la linea 19, eco de la 7).
    var Idx := HitIdx;
    if Idx > High(AfterLines) then
      Idx := High(AfterLines);
    // Salvavidas por si algun dia el sitio no cuadra: se busca DESDE ahi
    // hacia abajo, nunca desde el principio.
    if (NewFirst <> '') and (Idx >= 0) and (Idx <= High(AfterLines)) and
       not AfterLines[Idx].Contains(NewFirst) then
      for I := Idx to High(AfterLines) do
        if AfterLines[I].Contains(NewFirst) then
        begin
          Idx := I;
          Break;
        end;
    if Idx >= 0 then
    begin
      var IniC := Idx - 1;
      if IniC < 0 then IniC := 0;
      // La ventana cubre TODO lo escrito, no las dos primeras lineas: una
      // insercion de diez lineas se verificaba viendo tres.
      var FinC := Idx + 2;
      if Replacement <> '' then
        FinC := Idx + Length(Nuevas) + 1;
      if FinC > High(AfterLines) then FinC := High(AfterLines);
      // un bloque largo: cabeza, la nota y cola (LA regla, RangoDeEco)
      var CabezaFin, ColaIni: Integer;
      var Recorta := RangoDeEco(IniC + 1, FinC + 1, CabezaFin, ColaIni);
      var SbC := TStringBuilder.Create;
      try
        for I := IniC to FinC do
          if Recorta and (I + 1 > CabezaFin) and (I + 1 < ColaIni) then
          begin
            if I + 1 = CabezaFin + 1 then
              SbC.Append(NotaDeEcoRecortado(APath, CabezaFin, ColaIni)).Append(#10);
          end
          else
            SbC.Append('  ').Append(CitaDeLinea(I + 1, AfterLines[I])).Append(#10);
        Ctx := SbC.ToString.TrimRight([#10]);
      finally
        SbC.Free;
      end;
    end;

    if D.Corruption > M.Corruption then
      Warnings.Add(MsgText(SN_EDIT_CARACTERES_CORRUPCION));
    // EDIT-080 cuando ESTA escritura eligio la codificacion: el fichero no
    // tenia ninguna antes de la llamada (ni BOM ni byte alto) y esta la fijo
    // o la cambio. Era M.High = 0, y Measure no cuenta el BOM: un UTF-8 con
    // BOM y solo ASCII decia "era ASCII puro" (revisor propio de la 4.1)
    if not TeniaCodificacion and (D.High > 0) and (not HayByteAlto(B) or (K <> KLeida)) then
      Warnings.Add(MsgFmt(SN_EDIT_ERA_ASCII_PURO_FMT, [EncName(K)]));
    var Salen := HighCount(Salido);
    var Entran := HighCount(Replacement);
    if (Salen >= 0) and (Entran >= 0) and (D.High <> M.High - Salen + Entran) then
      Warnings.Add(MsgFmt(SN_EDIT_ACENTOS_FUERA_CUADRO_FMT,
        [M.High - Salen + Entran, D.High]));
    var Ajenos: Boolean;
    if Eol = 'CRLF' then
      Ajenos := D.Loose > M.Loose
    else if Eol = 'CR' then
      Ajenos := D.LF > M.LF
    else
      Ajenos := D.CRLF > M.CRLF;
    if Ajenos then
      Warnings.Add(MsgFmt(SN_EDIT_FINALES_LINEA_AJENOS_FMT, [Eol]));
    var FmNew := MojibakeLines(Replacement);
    if (Length(FmNew) > 0) and (Length(MojibakeLines(AOld)) = 0) then
      Warnings.Add(MsgText(SN_EDIT_FIRMA_MOJIBAKE_NUEVO));
    // en el fichero ESCRITO (AfterText), lo que toca lo escrito: las lineas de
    // Replacement desde HitIdx, o la juntura si la edicion solo quito
    var Escritas := Length(Nuevas); // con delete no hay: la juntura
    for var Aviso in AvisosDeLlaves(APath, AfterText, HitIdx, Escritas) do
      Warnings.Add(Aviso);
    // (dentro de una tanda o un changeset lo hace quien agrupa, una vez: H6).
    // Tambien de un .pas: los forms de su unidad, por su enlace (punto 7)
    if GJuicioDeFormAplazado = 0 then
      for var LintW in JuicioDeLoEscrito(APath, AfterText, EncName(K), nil, Text) do
        Warnings.Add(LintW);

    if not AIsDesigner then
    begin
      var Estructura := AvisoDeEstructura(Text, AfterText);
      if Estructura <> '' then
        Warnings.Add(Estructura);
      // lo que mira, en el CODIGO del fichero escrito: una firma dentro de un
      // comentario, o un comentario con ':=' encima de una de verdad,
      // avisaban de una insercion en un metodo que no habia (revision de la
      // 1.10.0). Y DONDE cayo, por EL lector de rutinas (TUnidadPas): dentro
      // del cuerpo de otra (entre su begin y su end) o detras de las
      // declaraciones (el bloque principal, initialization, tras el end
      // final). Lo decia la linea de ENCIMA, con una lista de sentencias: dos
      // declaraciones seguidas en un interface (la de arriba acaba en ');')
      // avisaban (medido el 18-oct-2026)
      var AfterVista := LineasDelTexto(CodigoPascal(AfterText));
      var Lector: TUnidadPas := nil;
      // las lineas de los cuerpos, de UNA tabla: LineaDePosicion contaba desde el principio
      // por cada cuerpo y cada cabecera insertada (Z2#4 de la 1.35)
      var Inicios: TArray<Integer> := nil;
      try
        for var J := 0 to High(Nuevas) do
        begin
          if (Idx < 0) or (Idx + J > High(AfterVista)) then
            Break;
          if not TRegEx.IsMatch(AfterVista[Idx + J], '^' + PatronInicioDeRutina + '\b', [roIgnoreCase]) then
            Continue;
          if Lector = nil then
          begin
            Lector := LeeFuentePascal(AfterText);
            Inicios := IniciosDeLinea(AfterText);
          end;
          var L := Idx + J; // 0-based, como Linea de un cuerpo
          var Donde := '';
          for var C in Lector.Cuerpos do
          begin
            if (C.CuerpoFin < C.CuerpoIni) or (C.Linea = L) then
              Continue;
            var LIni := LineaEnTabla(Inicios, C.CuerpoIni) - 1;
            var LFin := LineaEnTabla(Inicios, C.CuerpoFin) - 1;
            if (L >= LIni) and (L <= LFin) then
            begin
              Donde := MsgFmt(SF_EDIT_EN_EL_CUERPO_DE_FMT, [C.Nombre, C.Linea + 1, C.LineaFin + 1]);
              Break;
            end;
          end;
          if (Donde = '') and (Lector.FinDeclaraciones > 0) and
             (L > LineaEnTabla(Inicios, Lector.FinDeclaraciones) - 1) then
            Donde := MsgText(SF_EDIT_TRAS_LAS_DECLARACIONES);
          if Donde <> '' then
          begin
            Warnings.Add(MsgFmt(SN_EDIT_POSIBLE_INSERCION_METODO_FMT, [PrincipioDeTexto(Nuevas[J], 60), Donde]));
            Break;
          end;
        end;
      finally
        Lector.Free;
      end;
    end;

    var Accion := MsgFmt(SK_EDIT_ESCRITO_EN_FMT, [TPath.GetFileName(APath)]);
    if Cuantas > 1 then
    begin
      Accion := NotaDeRango(ADelete, Cuantas, HitIdx, TPath.GetFileName(APath));
    end
    else if ADelete then
      Accion := MsgFmt(SK_EDIT_BORRADA_LINEA_FMT,
        [HitIdx + 1, TPath.GetFileName(APath)])
    else if Replacement = '' then
      Accion := MsgFmt(SK_EDIT_BLANQUEADA_LINEA_FMT,
        [HitIdx + 1, TPath.GetFileName(APath)]);
    // la etiqueta y el salto, los de lo que quedo en el disco (After, lo releido), por EL
    // nombrador de delphi_read: uno sin saltos decia CRLF y read none (P1 de la 1.35)
    Result := MsgFmt(SF_EDIT_ECO_ESCRITURA_FMT,
      [Accion, EtiquetaDeCodificacion(K, not HayByteAlto(After)), NombreDelSaltoDe(AfterText), CopyNote,
       AuditoriaAntesYDespues(M, D), Ctx]);
    if Warnings.Count > 0 then
      Result := Result + #10 + Warnings.Text.TrimRight;
    if NotaRelectura <> '' then
      Result := Result + #10 + NotaRelectura;
  finally
    Warnings.Free;
  end;
end;

{ La unidad de un designer para EsDesignerFmx (Lsp.DesignerForma: el marco de
  un .dfm de un modulo de datos lo dice su grupo de clases), por LA puerta de
  leer y con los lugares del propio designer (TextoDeDesigner). '' si no se
  puede: entonces, la extension. Tambien lee el maestro de una vista
  (ClaseEnSuUnidad, Lsp.DesignerBinding): un .fmx, siempre texto (FireMonkey no
  tiene formato binario, DSGN-013), y el detector es el mismo; medido el
  10-dic-2026 al cerrar P8 de los revisores de la 1.33, que suponia un maestro
  binario. }
function TextoDeUnidadDeDesigner(const APas: string): string;
begin
  Result := '';
  try
    if TFile.Exists(APas) then
      Result := LeeTexto(APas, [ltJaula]);
  except
    // negada o ilegible: el marco, por la extension
  end;
end;

function ClaseEnSuUnidad(const ADesigner, AClaseDeLaRaiz: string): string;
var
  Maestro, Clave, Nombre, Clase: string;
begin
  Result := AClaseDeLaRaiz;
  // una vista DECLARADA cuya unidad es la del maestro: un <unidad>.<Vista>.pas
  // propio la hace un form mas
  Maestro := MaestroDeVistaDeclarada(ADesigner);
  if (Maestro = '') or not SameFileName(UnidadDeDesigner(ADesigner), UnidadDeDesigner(Maestro)) then
    Exit;
  // la raiz del maestro, por EL lector de la linea raiz; uno que no se lee
  // (binario, negado) deja la de la vista, y su negativa dice cual falta
  if LineaRaizDeDesigner(SplitToLines(TextoDeUnidadDeDesigner(Maestro)), Clave, Nombre, Clase) and
     (Clase <> '') then
    Result := Clase;
end;

initialization
  GTextoDeUnidad := TextoDeUnidadDeDesigner;

end.
