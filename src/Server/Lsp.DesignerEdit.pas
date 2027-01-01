unit Lsp.DesignerEdit;

{ delphi_designer insert / set / delete: editar un form (.dfm/.fmx) y su
  unidad como lo haria el IDE, y solo lo BASICO (David, 4-oct-2026: "no
  queremos construir un IDE completo, solo ayudar a los agentes"). El
  criterio de lo basico: que el componente SE VEA al abrir el form en el IDE
  y al ejecutar. Y la idea de fondo, suya: una puerta nuestra donde lo que se
  pide se controla contra la realidad del proyecto y del Delphi instalado
  ANTES de escribir.

    insert  un control VISUAL nuevo, hijo de su padre donde lo deja el IDE (el form por
            defecto), en 10,10, con su texto (su Name) si la clase lo tiene,
            su TabOrder, su campo publicado en la clase del form y su unidad
            en el uses; sus propiedades, como las guarda el escritor del IDE
            (el tamano de su constructor en VCL: ConLasPropiedadesDelIde).
    set     UNA propiedad, juzgada contra las tablas (JuzgaPropiedad, el juez
            del lint) ANTES de escribir, y escrita con las del componente como
            las guarda el escritor del IDE; parent= mueve el bloque entero a
            otro contenedor; Name renombra (el form, sus referencias y el campo).
    delete  el componente con su subarbol, las referencias a el desde el
            form, su campo y sus manejadores VACIOS exclusivos. Nunca deja
            codigo huerfano como el IDE (David, 7-oct-2026): un metodo propio
            CON cuerpo lo niega, y el agente limpia primero.

  UN analizador de impacto para delete y para set de Name: renombrar es,
  para el codigo, quitar un nombre y poner otro. Lo que USA el componente
  desde otros metodos es cosa del compilador: se lista y no bloquea ("no
  somos la ninera"). El form y su unidad se escriben juntos, todo o nada
  (Lsp.TodoONada.FicherosTodoONada). }

interface

uses
  Lsp.Styles,
  Lsp.DesignerMeta;    // la tabla del framework y su juez (JuzgaPropiedad); el analizador la recibe

type
  { Un campo publicado de la clase del form que es de un componente que se
    va (o que cambia de nombre). }
  TCampoPropio = record
    Nombre: string;
    Ini, Fin: Integer;  // 0-based en la unidad: la declaracion
    Todos: Integer;     // cuantos campos declara esa declaracion ('A, B: TButton;' = 2)
    Solo: Boolean;      // en sus lineas no hay nada mas de la clase (LineasSoloSuyas)
    Limpia: Boolean;    // ni una directiva ni un comentario que siga fuera de ellas (LineasLimpias)
    IniDeLaLista: Integer; // la linea del PRIMER nombre de su declaracion (SacaNombreDeSuDeclaracion)
  end;

  { Un metodo de la clase del form que es "del componente": lo ata un evento
    de su subarbol, o lleva su nombre (Button1Click, ValidaButton1). }
  TMetodoPropio = record
    Nombre: string;
    Atado: string;       // 'Button1.OnClick' si lo ata uno del subarbol; '' si no
    PorNombre: Boolean;  // lleva el nombre del componente
    Compartido: string;  // '' = exclusivo; si no, quien mas lo usa (no se toca ni bloquea)
    ConCuerpo: Boolean;  // su implementacion hace algo: codigo, un comentario o declaraciones
    DeclIni, DeclFin: Integer;  // 0-based en la unidad: la declaracion en la clase
    ImplIni, ImplFin: Integer;  // 0-based: la implementacion entera; -1 = no tiene
    EnSusLineas: Boolean;       // la declaracion y la implementacion ocupan sus lineas solas
    Linea: Integer;      // 1-based, la que se ensena (la implementacion, o la declaracion)
    SeBorra: Boolean;    // lo quita el delete (vacio y exclusivo)
    Sobrecargado: Boolean; // hay mas de uno con su nombre: no se sabe de cual se habla
    Nuevo: string;       // el nombre que le da el renombrado, como el IDE; '' = se queda
  end;

  { Si la propiedad AProp de AObj guarda un componente: lo sabe la tabla del
    framework. Sin juez (nil) o sin saberlo, si: manda el nombre. }
  TJuezDeReferencia = reference to function(AObj: TStyleObj; const AProp: string): Boolean;

  TImpacto = record
    Componente, Clase: string;
    Nombres: TArray<string>;       // el componente y los de su subarbol con nombre
    Referencias: TArray<Integer>;  // 0-based: lineas del form, fuera del subarbol, que lo nombran
    Campos: TArray<TCampoPropio>;
    Metodos: TArray<TMetodoPropio>;
    Usos: TArray<string>;          // 'Unit1.pas:42: Button1.Caption := ...'
    Nota: string;                  // por que no se miro la unidad (la clase no esta en ella)
    // el renombrado: la propiedad de texto que siguio al nombre (Caption, Text) y su
    // linea del form, 1-based; '' = ninguna (lo cambiaba sin decirlo: Haiku, 15-dic)
    TextoQueSigue: string;
    LineaTexto: Integer;
  end;

{ EL analizador de impacto: lo que el componente AObj (con su subarbol, o
  solo el si ASoloEl) ata en el form y en su unidad. APasTexto vacio = solo
  el form. Lo usan delete y set de Name. AJuez: que lineas del form son
  referencias (Align = Client en FMX no nombra a un componente Client).
  ATabla, la del marco: que lineas son eventos (EventoDeObjeto: el AfterOpen
  de un TDataSet no empieza por On); sin ella, el nombre. }
function AnalizaImpacto(ADoc: TStyleDoc; AObj: TStyleObj; ASoloEl: Boolean;
  const APasTexto, APasNombre: string; AJuez: TJuezDeReferencia = nil; ATabla: TMetaTable = nil): TImpacto;

{ LA respuesta a un form sin objeto (DSGN-014), o '' si lo tiene: la de los que lo
  abren para editar (AbreFormNucleo) y para leer (LoadDoc de delphi_designer). Un
  .dfm vacio daba DSGN-014 en get y set, DSGN-031 - la de check-binding - en layout y
  root null en tree (S14 del cierre de la 1.32.0) }
function FormSinObjeto(ADoc: TStyleDoc): string;

{ El delete sobre los TEXTOS: '' y el form y la unidad como quedan, o la
  negativa (un metodo propio con cuerpo). AImp, el impacto, con SeBorra
  puesto en los metodos que se van. }
function PlanDeBorrado(ADoc: TStyleDoc; AObj: TStyleObj;
  const APasTexto, APasNombre: string; out AImp: TImpacto;
  out ADfm, APas: string; AJuez: TJuezDeReferencia = nil; ATabla: TMetaTable = nil): string;

{ El renombrado sobre los TEXTOS (ANuevo ya validado): la cabecera del objeto,
  las lineas del form que lo nombran (AImp.Referencias) y su campo; y su
  texto si era su nombre: ATextos, las propiedades donde su clase lo pone al
  nombrarse (PropiedadesDeTexto; [] = no lo hace). }
function PlanDeRenombre(ADoc: TStyleDoc; AObj: TStyleObj;
  const ANuevo, APasTexto, APasNombre: string; const ATextos: TArray<string>;
  out AImp: TImpacto; out ADfm, APas: string; AJuez: TJuezDeReferencia = nil;
  ATabla: TMetaTable = nil): string;

{ Los comandos. Cada uno devuelve el JSON de lo hecho, o la negativa sin
  haber escrito nada. La jaula de escritura la piden ellos. El cerrojo de
  escritura (EnterFileEdit): insert, set (todas sus formas) y delete lo cogen
  ellos, solo para leer y para escribir, con el juicio fuera
  (AbreFormParaJuzgar; V173c de la 1.23.1, y delete en la 1.28, J9). }
// AProps (3.10 de la 1.18.0): 'Prop=valor;...' - las propiedades iniciales de
// insert, o varias de set de una vez; todo o nada, cada una juzgada como set
function InsertaComponente(const APath, AClase, AComponente, AParent: string;
  const AProps: string = ''): string;
// AItems (C4 de la 1.29): varios insert en UNA escritura, todo o nada, cada uno
// como uno suelto (sus jueces) sobre lo que deja el anterior: [{classname,
// component, parent, props}, ...]
function InsertaVarios(const APath, AItems: string): string;
// AItems de set (P2 de la 1.32.0): varios componentes en UNA escritura, todo o nada,
// cada uno juzgado como un set suelto sobre lo que deja el anterior: una lista de
// objetos con component y prop/value, o component y props; con append (C1 de la 1.34)
// los items de value se anaden al final de la coleccion
function PoneVarios(const APath, AItems: string): string;
// ABefore / AAfter / AIndex (3.11 de la 1.18.0): el orden del componente entre
// sus hermanos, si el IDE lo guarda ahi (AIndex 1 = el primero; -1 = no se pide)
function CambiaPropiedad(const APath, AComponente, AProp, AValor, AParent: string;
  const AProps: string = ''; const ABefore: string = ''; const AAfter: string = '';
  AIndex: Integer = -1; AAnade: Boolean = False): string;
function BorraComponente(const APath, AComponente: string): string;
// flatten (P5 de la 1.32.0): la form heredada APath pasa a ser una form sin ancestro,
// con lo efectivo de su cadena, y su clase a descender de la base de la mas alta
function AplanaForm(const APath: string): string;

{ Si el form de ADoc tiene frames en linea, la frase que dice como se nombra
  uno de dentro: las rutas de los que se llaman ANombre, si los hay; si no,
  la forma, con el primer frame; '' si no tiene ninguno: la de las negativas
  de 'no esta' de get, set y delete. }
function PistaDeFrames(ADoc: TStyleDoc; const ANombre: string = ''): string;
{ LA negativa de un componente que no esta en el form de ADoc (DSGN-078): sus
  nombres y la pista de sus frames en linea, la de get y la de los comandos que
  escriben. get decia otra, sin los nombres (DSGN-017; A16 de la 1.23).
  AFichero = el nombre del form a ensenar. }
function ComponenteQueNoEsta(ADoc: TStyleDoc; const ANombre, AFichero: string): string;
{ get de ANombre, que el form de ADoc (el fichero ADfm) no tiene: si el lector
  del IDE lo carga del ANCESTRO, que aqui no tiene bloque y sus lineas como
  lo carga (DSGN-172); '' si no llega del ancestro o no se pudo preguntar, y
  entonces la negativa es la de que no esta. Decia DSGN-078 (A16-G1). }
function HeredadoParaGet(ADoc: TStyleDoc; const ADfm, ANombre: string): string;

{ Los inherited de ADoc que son frames puestos en linea en un ancestro, como
  los escribe el lector del IDE (inline, en el form entero): marcados en ADoc
  (TStyleDoc.MarcaFramesHeredados), para que lo de dentro se nombre por su
  ruta (Frame11.Edit1) y no sea del form. Solo pregunta al juez si ADoc tiene
  inherited de dentro (un form heredado). True si marco alguno (A2 de la
  1.29: el texto dice inherited Frame11, y get de Frame11.Edit1 daba DSGN-078). }
function MarcaFramesSegunElIde(ADoc: TStyleDoc; const ADfm: string; ADesde: UInt64 = 0): Boolean;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  System.Math,
  System.JSON,
  System.RegularExpressions,
  System.Character,
  System.Generics.Collections,
  Lsp.Texts,
  Lsp.Guard,           // WriteTargetDenied
  Lsp.Mascara,         // CitaDeLinea y ContenidoTalCual: el texto del form, tal cual en la respuesta
  Lsp.Patch,           // ClaseEnSuUnidad, EntradaDeFormDenegada
  Lsp.Codificacion,    // EncKindOf/EncName: la codificacion de la unidad
  Lsp.Deteccion,       // EmpiezaPorOtroBom
  Lsp.Pascal,          // EL identificador, CodigoPascal, LineaDePosicion
  Lsp.PascalDecl,      // EL lector de clases: campos, rutinas y cuerpos
  Lsp.DesignerBin,     // el literal de cadena, el flotante, las lineas del form
  Lsp.DesignerForma,   // la linea de objeto y su compositor
  Lsp.Herencia,        // LA cadena de ancestros por el motor (los componentes heredados)
  Lsp.DesignerMetaGen, // la unidad de una clase (UnidadDeIdDeTipo)
  Lsp.DesignerBinding, // EL lector de la linea de evento; los avisos del binding
  Lsp.ProjectUnits,    // UsesConUnidades: el uses de la unidad
  Lsp.TodoONada,       // FicherosTodoONada
  Lsp.FormRender,      // ComoLoEscribeElIde: el juez del orden entre hermanos (3.11)
  Lsp.MemoriaDeLaLlamada, // EsperaDelCliente: lo que aguanta el cliente de esta llamada
  Lsp.Args,
  Winapi.Windows,
  Lsp.Listas,          // ExtractoDeLinea: la cita de una linea en una respuesta
  Lsp.ProcessLaunch,
  Lsp.Lineas,          // los troceadores
  Lsp.Puertas,         // PatchLoadText/PatchSaveText
  Lsp.JuicioDeForms,
  Lsp.Json,
  Lsp.Rename; // RenombraRaiz: la raiz se renombra entera, por EL motor del rename

const
  // (las identidades de la tabla, ID_VCL_CONTROL y las demas: Lsp.DesignerMeta)
  // (donde cae un control nuevo, INSERT_X e INSERT_Y: Lsp.DesignerForma, con el ayudante)
  MAX_USOS = 30;
  MAX_NOMBRES = 40;
  // (lo que espera un cliente, su plazo y su reloj: Lsp.FormRender.PlazoDelCliente)
  // (que valor toma cada tipo lo dice la tabla, leido del fuente: la base
  // de un tipo 'o' y las constantes de un entero, BaseQueNoCasa; aqui habia
  // tres listas de nombres de tipos a mano, que dejaban pasar un TColor
  // 'hola' o un TCursor 3.5: medido en vivo el 7-oct-2026)

type
  { Lo que dice el juez de propiedades del componente que insert suelta (con
    --askeditors, 1.32.0): lo llena ConLasPropiedadesDelIde solo cuando se lo pide el
    insert, y lo lee el insert. El cambio de clase compone uno por clase nueva con lo de su
    tanda (D8 de la 1.35): lo que lee ConLasUnidadesQuePide }
  TDelSoltado = record
    // REQUIRES= y NOTASKED=: lo que piden sus editores de seleccion (las unidades que el
    // IDE pone en el uses al soltarlo) y los que no se dejaron preguntar (sus nombres)
    UnidadesQuePide, EditoresSinPreguntar: TArray<string>;
    SePregunto: Boolean;           // se le llamo con sus editores (un bloque heredado o inline, no)
    EditoresPreguntados: Boolean;  // contesto CON sus editores (si no, se le pregunto sin ellos)
    ConocioLaClase: Boolean;       // contesto, con su clase cargada (no un sustituto)
    // PARENTOF=: su clase dice que vive DENTRO de otro (HasParent) y en cual quedo ('' =
    // en ninguno): un TField, un TMenuItem no van en la raiz
    ViveDentro: Boolean;
    SuPadre: string;
    // el form, leido por el juez, salio escrito SIN el (su padre no lo escribe), y lo que su lector salto sin
    // decir de quien era (su Texto, '' si nada): con ello el form no carga. Un TButton en un TCategoryPanelGroup (1.38)
    SinEscribir: Boolean;
    SaltoSinDueno: TIgnorada;
    PorQueNo: string;              // por que no se juzgo (el motivo), si no se juzgo
  end;

  { El form ENTERO como lo escribio un juez y lo que ese juez no pudo aplicar al
    cargarlo, que no escribe y el servidor conserva del fichero
    (LaConservaDelFichero). Juntos: el CON de LoQueHizoEnOtros decide con los dos
    (K13 de la 1.32.0: sin lo segundo, un vecino realineado perdia su OnChange) }
  TEscritoPorElJuez = record
    Lineas: TArray<string>;
    NoAplicado: TNoAplicadoPorElJuez;
    Deshechas: TArray<string>; // Componente.Prop que otra puesta de la misma llamada cambio despues (UNDONE=)
  end;

  { Los documentos leidos de un texto en UNA escritura del form (W27 de la 1.35): el mismo
    texto, el mismo documento, leido una vez. Una tanda de set items= (PoneJuntos) leia, por
    cada entrada, el form de antes del gesto, la respuesta del juez y el form ya puesto, IGUALES
    entrada tras entrada (medido: 1.000 componentes y 40 entradas, 323 lecturas de ~12 ms, el
    56 % de la llamada; 200 eran repetidas). Se guardan los ULTIMOS pocos, por su texto, y de
    ellos solo se LEE: nadie los cambia ni los libera (DocLeido). Y la unidad del form, igual
    (PasLeido): una tanda de insert de 18 piezas la leia 187 veces, ~10 ms cada una (1.38) }
  ILeidosDelForm = interface
    function Doc(const ATexto: string): TStyleDoc;
    function Pas(const ATexto: string): TUnidadPas;
  end;

  TFormEnEdicion = record
    Dfm, Pas, DfmNombre, PasNombre, Marco: string;
    // los documentos ya leidos de esta escritura (W27): nil = cada lectura, uno nuevo
    Leidos: ILeidosDelForm;
    JuzgandoDesde: UInt64; // AbreFormParaJuzgar: desde cuando se juzga esta edicion (EmpiezaLaEspera, JuezQueTardo)
    FrameCiclico: string;  // JuezDelOrden: lo que dijo el lector si el form propuesto cierra un ciclo de frames
    EsFmx, HayPas: Boolean;
    Doc: TStyleDoc;
    PasTexto, PasEnc: string;
    // el form como se leyo al abrirlo: la nota de los StyleLookup de tras la
    // edicion dice solo los que ella trae (V143 de la 1.23.1)
    TextoAntes: string;
    // ...y el form antes del gesto EN CURSO (PoneEnMemoria): en una tanda (items), lo que
    // dejaron los anteriores; '' = TextoAntes. El valor que el Inspector cambia es el que
    // el componente tiene AHORA, y un item lo cargaba con el de abrir el form (B2 del
    // revisor de la 1.32.0: un hijo anclado de un panel que estiro el item anterior)
    AntesDelGesto: string;
    // el Align cargado de cada control (ALIGNED=) del ultimo juicio del orden
    // (JuezDelOrden), y si contesto: el orden a la vista de los alineados agrupa por el
    // (ColocaAlineados) - el texto no dice el Align que es el defecto de su clase (B4)
    AlineadosCargados: TArray<TAlineadoCargado>;
    DijoAlineados: Boolean;
    Tabla: TMetaTable;
    // la nota de que Tabla es la de ANTES de un cambio en el fuente (DSGN-205):
    // la dice una clase que no esta (ClaseQueNoEsta), como info y prop (1.31)
    TablaAnterior: string;
    // lo que leyo el juez para cargar el form - ancestros, frames, el .pas de
    // la cadena -, con su huella (READ=): CambioDesdeQueSeJuzgo lo vuelve a
    // mirar antes de escribir (B5 rev6 de la 1.18.2)
    LeidoPorElJuez: TArray<TLeidoPorElJuez>;
    // el form ENTERO como lo escribio el juez (1.31: LoQueHizoEnOtros): con lo
    // puesto (la ultima ConLasPropiedadesDelIde), sin lo puesto
    // (ComoLoCargaSinLoPuesto) y con el soltado como lo suelta el disenador
    // (DondeLoDejaElIde: --dropped si tiene pestana); vacio si el juez no contesto
    EscritoConLoPuesto, EscritoSinLoPuesto, EscritoDelSoltado: TEscritoPorElJuez;
    // EL juez de "es la misma unidad" con los ambitos de su proyecto (ResolutorDeUnidades), UNO
    // para toda una tanda de insert (InsertaVarios): lee el .dproj y lista sus carpetas, y por la
    // red, tres veces por pieza, era mas que las cargas del form (6 de 12 s con 21 piezas, 1.38)
    Resolutor: TResolutorDeUnidades;
    HayResolutor: Boolean;
    // los componentes de los forms que heredan de este (NombresDeLosQueHeredan), leidos una vez
    // por llamada: los de una tanda sin nombres no releen el proyecto por pieza
    DeLosQueHeredan: TArray<string>;
    HayDeLosQueHeredan: Boolean;
    // del componente que suelta un insert, lo que dice de el el juez de propiedades
    // (sus editores de seleccion, si vive dentro de otro; 1.32.0)
    DelSoltado: TDelSoltado;
    // ...y lo mismo del juez del ORDEN (DondeLoDejaElIde), el unico por el que pasa set parent=: lo que salto sin
    // dueno cuando leyo el form y no escribio al que se coloca (su Texto, '' si nada)
    SaltoDelOrden: TIgnorada;
    // ...y por que no contesto ('' = contesto)
    SinJuezDelOrden: string;
  end;

  { Lo que la respuesta dice de UNA propiedad puesta (PonEnMemoria) }
  TValorPuesto = record
    Prop, Valor, Antes, Aviso: string;
    HabiaAntes, Comillas, Quitada, NadaQueQuitar: Boolean;
    // la tabla la acepto SIN hoja de tipo (la guarda la clase por codigo):
    // su valor lo juzga el cargador (CargaLoPuesto, H2 de Hermes, 1.18.2)
    SinJuez: Boolean;
    // lo que guarda el escritor del IDE (ConLasPropiedadesDelIde, 1.22.1):
    // nada, si es el valor que ya da la clase, u otro valor, si el componente
    // lo cambia al cargarse
    NoGuardada: Boolean;
    GuardadaComo: string;
    // ...porque lo cambio otra cosa que puso la misma llamada, no el componente ni su clase
    // (DSGN-278, LC3 de la 1.38)
    Deshecha: Boolean;
    // una stored False de su clase: lo que el IDE escribe por ella (DSGN-167)
    // y la primera de esas propiedades, para su linea
    GuardadaEnOtras: Boolean;
    GuardadaEn, GuardadaEnProp: string;
    // ...y TODAS ellas: lo que storedIn ya dice no se repite en alsoWritten (el Width y el Height de un form
    // en una llamada daban el ClientWidth como escrito "ademas" y el ClientHeight no: solo se miraba la primera;
    // el completo de Fable sobre la r14 de la 1.38, 25-dic-2026)
    GuardadaEnProps: TArray<string>;
    // ...porque su clase solo la LEE, por codigo, sin escritor (BYCODE=), no
    // porque la declare stored False: la nota dice cual (C9 de la 1.28)
    GuardadaPorCodigo: Boolean;
  end;

  { Una propiedad compuesta aqui que el escritor del IDE guarda con otro valor:
    el suyo (ConLasPropiedadesDelIde, 1.22.1) }
  TGuardadaComo = record
    Prop, Valor: string;
    // una stored False de su clase, que el IDE no guarda por su nombre: Valor
    // son las lineas que escribe por ella y Donde la primera de sus propiedades
    EnOtras: Boolean;
    Donde: string;
    Dondes: TArray<string>; // todas sus propiedades
    // ...y es de las que su clase define por codigo sin escritor (BYCODE=)
    PorCodigo: Boolean;
  end;

  { Una tanda de set juzgada en UNA carga del form (F2 de la 1.35), para
    ConLasPropiedadesDelIde: con Componer, solo compone lo que se le daria al juez de UN
    componente y no le pregunta - Texto, el form con lo puesto lo ultimo que lee su
    cargador; AlJuez y Sueltas, lo de una linea sobre el objeto ya cargado (AlJuez = ''
    si no hay) -; sin el, usa Juicio, el de la tanda entera, en vez de preguntar }
  TJuicioDeLaTanda = record
    Componer: Boolean;
    Texto, AlJuez: string;
    Sueltas: TArray<string>;
    // con Componer, las que no van sueltas aunque sean de una linea (Componente.Prop): las que el
    // ayudante dijo que no se dejan poner sobre el form cargado (InsertaJuntos, 1.38)
    EnElTexto: TArray<string>;
    Juicio: TRespuestaRender;
  end;
  PJuicioDeLaTanda = ^TJuicioDeLaTanda;

{ ---- el form ---- }

procedure RecogeNombres(O: TStyleObj; L: TStringList; AConRutas: Boolean = False);
begin
  // la ruta por SU compositor (TStyleObj.Ruta, la inversa de ObjetoDeNombre):
  // aqui se componia otra vez con un prefijo (Fable, revision de la 1.22.2)
  if O.ObjName <> '' then
    L.Add(IfThen(AConRutas, O.Ruta, O.ObjName));
  // lo de dentro de un frame en linea es del frame: sus nombres no son del
  // form, que puede tener su propio Edit1 (el delete del frame se llevaba el
  // campo y las referencias del Edit1 del form: revision de la 1.17.0). Con
  // AConRutas van con su RUTA desde el form (Frame11.Edit1, la que toman set
  // y get, ObjetoDeNombre): el form los cambia en su bloque inherited
  if O.EsFrameIncrustado and not AConRutas then
    Exit;
  for var K in O.Children do
    RecogeNombres(K, L, AConRutas);
end;


function NombreDe(O: TStyleObj): string;
begin
  if O = nil then
    Exit('?');
  // su ruta si es de un frame en linea (Frame11.Edit1): con ella se le vuelve
  // a buscar, y el Edit1 del form no se toma por el (1.22.2). EL de TStyleObj
  Result := O.Nombrado;
end;

// el objeto mas de dentro que contiene la linea ALinea (1-based)
function ObjetoEnLinea(O: TStyleObj; ALinea: Integer): TStyleObj;
begin
  Result := nil;
  if (ALinea < O.StartLine) or (ALinea > O.EndLine) then
    Exit;
  Result := O;
  for var K in O.Children do
  begin
    var D := ObjetoEnLinea(K, ALinea);
    if D <> nil then
      Exit(D);
  end;
end;

// el frame en linea (inline) que contiene a O, el de mas fuera; nil si ninguno.
// Lo de dentro de un frame es del .dfm del frame
function InlineQueLoContiene(O: TStyleObj): TStyleObj;
begin
  Result := nil;
  var P := O.Parent;
  while P <> nil do
  begin
    if P.EsFrameIncrustado then
      Result := P;
    P := P.Parent;
  end;
end;

// O es AAncestro o esta dentro de el
function EsDescendiente(O, AAncestro: TStyleObj): Boolean;
begin
  while O <> nil do
  begin
    if O = AAncestro then
      Exit(True);
    O := O.Parent;
  end;
  Result := False;
end;

{ El componente que nombra el agente: el del FORM por su Name, sin bajar a
  lo de dentro de un frame en linea, que es del frame y va por su ruta
  (Frame11.Edit1). EL lector, TStyleDoc.ObjetoDeNombre: aqui vivia su gemelo
  para el form (ObjetoDelForm) y get buscaba con el otro, y con un Edit1 en
  el form y otro en el frame get daba el del frame y set cambiaba el del
  form (1.22.2, Opus en Hermes). nil si no esta. }
function ObjetoPorNombre(ADoc: TStyleDoc; const ANombre: string): TStyleObj;
begin
  Result := ADoc.ObjetoDeNombre(ANombre);
end;

{ La linea AI del form nombra a uno de ANombres como VALOR de una propiedad
  que guarda un componente (FocusControl = Label1, DataSource = DataSource1,
  Control = Button1 en un item de una coleccion), o a uno de dentro de el
  por su ruta (Frame11.Edit1: el cargador resuelve el nombre desde el form,
  tambien dentro del bloque de un frame en linea, FindNestedComponent).
  Una linea de evento no, ni un trozo de una cadena; ni una propiedad que la
  tabla sabe que no guarda un componente: en FMX un enumerado va sin
  prefijo, y Align = Client no nombra a un componente Client (se borraba en
  un delete y se reescribia en un renombrado: revision de la 1.17.0). De un
  item de una coleccion no se sabe la clase: manda el nombre. }
// AEvento: EL lector de una linea de evento ya compilado (RegexDeLineaDeEvento), una vez por
// recorrido: se compilaba en cada linea (D2 de la revision 3 de la 1.35)
function ReferenciaDeLinea(const AEvento: TRegEx; ADoc: TStyleDoc; const AForm: TArray<TLineaForm>; AI: Integer;
  ANombres: TStringList; AJuez: TJuezDeReferencia; out ANombre: string): Boolean;
var
  Ev, Met, V, Cabeza: string;
begin
  Result := False;
  ANombre := '';
  // un evento por su nombre: lo que sabe la tabla lo dice AJuez abajo (un
  // evento no guarda un componente)
  if (AForm[AI].Clase <> clfPropiedad) or EventoDeObjeto(AEvento, nil, '', ADoc.Lines[AI], Ev, Met) then
    Exit;
  V := AForm[AI].Valor;
  if not EsIdentificador(V, True) then
    Exit;
  Cabeza := V;
  if Pos('.', V) > 0 then
    Cabeza := Copy(V, 1, Pos('.', V) - 1);
  for var S in ANombres do
    if MismoIdentificador(S, Cabeza) then
    begin
      ANombre := S;
      Break;
    end;
  if ANombre = '' then
    Exit;
  if Assigned(AJuez) and (AForm[AI].Coleccion = 0) then
  begin
    var Dueno := ObjetoEnLinea(ADoc.Root, AI + 1);
    if (Dueno <> nil) and not AJuez(Dueno, AForm[AI].Prop) then
    begin
      ANombre := '';
      Exit;
    end;
  end;
  Result := True;
end;

{ AMetodo lleva en su identificador el Name de uno de ASub (Button1Click,
  ValidaButton1): entero - con un digito pegado detras no, si el nombre
  acaba en digito (Edit1 no es de Edit10Change) - y sin ser trozo de OTRO
  nombre del form que tambien esta (CreditEdit1 contiene Edit1). El nombre,
  o '' si no lleva ninguno. }
function NombreEnMetodo(const AMetodo: string; ASub, ATodos: TStringList): string;
type
  TTramo = record
    Ini, Fin: Integer;
    Nombre: string;
  end;
var
  Bajo, N: string;
  P, Detras: Integer;
  Tramos: TList<TTramo>;
  T: TTramo;
begin
  Result := '';
  Bajo := ClaveDeIdentificador(AMetodo);
  Tramos := TList<TTramo>.Create;
  try
    for var S in ATodos do
    begin
      N := ClaveDeIdentificador(S);
      if N = '' then
        Continue;
      P := Pos(N, Bajo);
      while P > 0 do
      begin
        Detras := P + Length(N);
        // por sus bordes de palabra, como escribe el IDE (EsPalabraDelNombre:
        // Ok no es de Lookup ni de OkayClick, que se borraban vacios con el:
        // revision de la 1.17.0; Edit1 no es de Edit10Change)
        if EsPalabraDelNombre(AMetodo, P, Length(N)) then
        begin
          T.Ini := P;
          T.Fin := Detras - 1;
          T.Nombre := S;
          Tramos.Add(T);
        end;
        P := Pos(N, Bajo, P + 1);
      end;
    end;
    for var A in Tramos do
    begin
      if not IdentificadorEnLista(A.Nombre, ASub.ToStringArray) then
        Continue;
      var Cubierto := False;
      for var B in Tramos do
        if (B.Fin - B.Ini > A.Fin - A.Ini) and (B.Ini <= A.Ini) and (B.Fin >= A.Fin) then
        begin
          Cubierto := True;
          Break;
        end;
      if not Cubierto then
        Exit(A.Nombre);
    end;
  finally
    Tramos.Free;
  end;
end;

// lo que hay entre APosIni y APosFin (una rutina) ocupa sus lineas solo: en
// la primera no hay nada delante y en la ultima nada detras
function SoloEnSusLineas(const ATexto: string; APosIni, APosFin: Integer): Boolean;
var
  K: Integer;
begin
  K := APosIni - 1;
  while (K >= 1) and not CharInSet(ATexto[K], [#10, #13]) do
  begin
    if ATexto[K] > ' ' then
      Exit(False);
    Dec(K);
  end;
  K := APosFin + 1;
  while (K <= Length(ATexto)) and not CharInSet(ATexto[K], [#10, #13]) do
  begin
    if ATexto[K] > ' ' then
      Exit(False);
    Inc(K);
  end;
  Result := True;
end;

function Cruza(AIni, AFin, BIni, BFin: Integer): Boolean;
begin
  Result := (AIni <= BFin) and (BIni <= AFin);
end;

{ En las lineas AIni..AFin de la clase no hay nada mas que la declaracion
  que se quita: ni otro miembro (salvo, si es un campo, los de su misma
  declaracion), ni una palabra de visibilidad, ni la cabecera o el end de la
  clase. Quitar lineas enteras se llevaria lo que las comparte (un
  'procedure A; procedure B;' escrito a mano). }
function LineasSoloSuyas(AClase: TTipoPas; AIni, AFin: Integer; ACampo: Boolean;
  const ANombre: string): Boolean;
begin
  Result := False;
  if Cruza(AIni, AFin, AClase.Linea, AClase.Linea) or
     Cruza(AIni, AFin, AClase.LineaFin, AClase.LineaFin) then
    Exit;
  for var S in AClase.Secciones do
    if Cruza(AIni, AFin, S.Linea, S.Linea) then
      Exit;
  for var P in AClase.Propiedades do
    if Cruza(AIni, AFin, P.Linea, P.Linea) then
      Exit;
  for var C in AClase.Campos do
    if Cruza(AIni, AFin, C.LineaIni, C.LineaFin) and not (ACampo and (C.LineaFin = AFin)) then
      Exit;
  for var R in AClase.Rutinas do
    if Cruza(AIni, AFin, R.LineaIni, R.LineaFin) and
       not (not ACampo and MismoIdentificador(R.Nombre, ANombre)) then
      Exit;
  Result := True;
end;

(* En las lineas AIni..AFin (0-based, contadas como LineaDePosicion) de ATexto
  no hay una directiva, ni un comentario de bloque que entre desde antes o
  siga despues: quitarlas enteras dejaria un {$IFDEF} sin su {$ENDIF} o un
  comentario sin cerrar (revision de la 1.17.0). AClases: ClasesPascal. *)
function LineasLimpias(const ATexto: string; const AClases: TArray<TClasePascal>;
  AIni, AFin: Integer): Boolean;
var
  K, L, P0, P1: Integer;
begin
  P0 := 0;
  if AIni = 0 then
    P0 := 1;
  P1 := Length(ATexto) + 1;
  L := 0;
  for K := 1 to Length(ATexto) do
    if EsFinDeLinea(ATexto, K) then
    begin
      if L = AFin then
      begin
        P1 := K;
        Break;
      end;
      Inc(L);
      if L = AIni then
        P0 := K + 1;
    end;
  if P0 = 0 then
    Exit(True);
  for K := P0 to Min(P1, Length(ATexto)) do
    if AClases[K] = cpDirectiva then
      Exit(False);
  if (P0 > 1) and (AClases[P0 - 1] = cpComentario) then
    Exit(False);
  if (P1 <= Length(ATexto)) and (AClases[P1] = cpComentario) then
    Exit(False);
  Result := True;
end;

function Donde(const AFichero: string; ALinea: Integer): string;
begin
  Result := AFichero + ':' + IntToStr(ALinea);
end;

{ Donde nombra el codigo de APasTexto a alguno de ANombres - se lista, no se
  juzga (lo juzga el compilador) -, sin las lineas de AFuera (las de sus
  campos; nil = ninguna) y con el tope de MAX_USOS. Lo pide el analizador
  sobre la unidad de antes, y el borrado sobre la que QUEDA: daba las
  lineas de antes, y quitar el campo por encima las movia (3.8 de la
  1.18.0, Hermes). }
function UsosEnCodigo(const APasTexto, APasNombre: string; const ANombres: TArray<string>;
  AFuera: TDictionary<Integer, Boolean>): TArray<string>;
var
  Usos: TStringList;
  Codigo: string;
  Pas: TArray<string>;
begin
  Usos := TStringList.Create;
  try
    // las mismas posiciones y saltos que el texto, sin comentarios ni cadenas
    Codigo := CodigoPascal(APasTexto);
    Pas := SplitToLines(APasTexto);
    // la linea de cada uso, de UNA tabla (Z2#4 de la 1.35: LineaDePosicion contaba desde el
    // principio por cada aparicion de cada nombre)
    var Inicios := IniciosDeLinea(Codigo);
    for var S in ANombres do
      for var Mt in TRegEx.Matches(Codigo, PatronIdentEntero(S), [roIgnoreCase]) do
      begin
        var L := LineaEnTabla(Inicios, Mt.Index) - 1;
        if ((AFuera <> nil) and AFuera.ContainsKey(L)) or (L > High(Pas)) then
          Continue;
        var Uso := Donde(APasNombre, L + 1) + ': ' + ExtractoDeLinea(Pas, L + 1);
        if Usos.IndexOf(Uso) < 0 then
          Usos.Add(Uso);
      end;
    // el "y N mas", por EL compositor de las listas con tope (Lsp.Texts)
    Result := ConTopeEnLineas(Usos.ToStringArray, MAX_USOS, SF_DESIGNER_USOS_MAS_FMT);
  finally
    Usos.Free;
  end;
end;

{ ---- el analizador ---- }

function AnalizaImpacto(ADoc: TStyleDoc; AObj: TStyleObj; ASoloEl: Boolean;
  const APasTexto, APasNombre: string; AJuez: TJuezDeReferencia = nil; ATabla: TMetaTable = nil): TImpacto;
var
  Sub, Todos, Vistos: TStringList;
  Dentro, Fuera: TDictionary<string, string>;
  Ini, Fin, I, K: Integer;
  Ev, Met, Nom, Quien, Codigo: string;
  Unidad: TUnidadPas;
  Clase: TTipoPas;
  LineasFuera: TDictionary<Integer, Boolean>;
  Form: TArray<TLineaForm>;
  Clases: TArray<TClasePascal>;
  ClasesDelForm: TArray<string>;
begin
  Result := Default(TImpacto);
  Result.Componente := AObj.ObjName;
  Result.Clase := AObj.ClassName_;
  Sub := TStringList.Create;
  Todos := TStringList.Create;
  Vistos := TStringList.Create;
  Dentro := TDictionary<string, string>.Create;
  Fuera := TDictionary<string, string>.Create;
  LineasFuera := TDictionary<Integer, Boolean>.Create;
  try
    if ASoloEl then
      Sub.Add(AObj.ObjName)
    else
      RecogeNombres(AObj, Sub);
    RecogeNombres(ADoc.Root, Todos);
    Result.Nombres := Sub.ToStringArray;
    Ini := AObj.StartLine - 1;
    Fin := AObj.EndLine - 1;
    // el form: los eventos de dentro y de fuera del subarbol, y las lineas
    // de fuera que lo nombran - por EL lector de las lineas: un trozo de una
    // cadena no es una propiedad
    Form := LineasDeForm(ADoc.Lines);
    // que linea es un evento: la tabla, por la clase de su objeto (la raiz,
    // por la que la juzga), como check-binding
    ClasesDelForm := ClasesDeLasLineas(Form, JuezDeLaRaiz(ATabla, Form, UnidadDeDesigner(ADoc.Path), APasTexto));
    var REvento := RegexDeLineaDeEvento; // una vez para todo el form (Z3b#3 de la 1.35)
    for I := 0 to High(ADoc.Lines) do
      if (Form[I].Clase = clfPropiedad) and EventoDeObjeto(REvento, ATabla, ClasesDelForm[I], ADoc.Lines[I], Ev, Met) then
      begin
        var Dueno := ObjetoEnLinea(ADoc.Root, I + 1);
        Quien := NombreDe(Dueno) + '.' + Ev;
        if (I >= Ini) and (I <= Fin) and (not ASoloEl or (Dueno = AObj)) then
          Dentro.TryAdd(ClaveDeIdentificador(Met), Quien)
        else
          Fuera.TryAdd(ClaveDeIdentificador(Met), Quien);
      end
      else if ((I < Ini) or (I > Fin)) and ReferenciaDeLinea(REvento, ADoc, Form, I, Sub, AJuez, Nom) then
        Result.Referencias := Result.Referencias + [I];
    if APasTexto = '' then
      Exit;
    Unidad := LeeFuentePascal(APasTexto);
    try
      // la de su unidad (ClaseEnSuUnidad: la de una vista es la de su maestro)
      Clase := Unidad.Clase(ClaseEnSuUnidad(ADoc.Path, ADoc.Root.ClassName_));
      if Clase = nil then
      begin
        Result.Nota := MsgFmt(SN_DESIGNER_IMPACTO_SIN_CLASE_FMT,
          [ClaseEnSuUnidad(ADoc.Path, ADoc.Root.ClassName_), APasNombre]);
        Exit;
      end;
      // las mismas posiciones y saltos que el texto, sin comentarios ni cadenas
      Codigo := CodigoPascal(APasTexto);
      // ...y sus inicios de linea, una vez: el numero de cada uso de un metodo se contaba desde
      // el principio por cada uno (LOW6 del revisor del paisaje de la 1.35, como Z2#4)
      var InicioDeLinea := IniciosDeLinea(Codigo);
      // y que es cada caracter: una directiva o un comentario que sigue fuera
      // de unas lineas no se quitan con ellas (LineasLimpias)
      Clases := ClasesPascal(APasTexto);
      // los campos publicados de esos nombres
      for K := 0 to High(Clase.Campos) do
      begin
        var C := Clase.Campos[K];
        if C.DeClase or not (C.Visibilidad in [vpDefecto, vpPublicada]) or
           not IdentificadorEnLista(C.Nombre, Sub.ToStringArray) then
          Continue;
        var CP: TCampoPropio;
        CP.Nombre := C.Nombre;
        CP.Ini := C.LineaIni;
        CP.Fin := C.LineaFin;
        CP.Todos := 0;
        CP.IniDeLaLista := C.LineaIni;
        for var C2 in Clase.Campos do
          if C2.LineaFin = C.LineaFin then
          begin
            Inc(CP.Todos);
            CP.IniDeLaLista := Min(CP.IniDeLaLista, C2.LineaIni);
          end;
        CP.Solo := LineasSoloSuyas(Clase, CP.Ini, CP.Fin, True, C.Nombre);
        CP.Limpia := LineasLimpias(APasTexto, Clases, CP.Ini, CP.Fin);
        Result.Campos := Result.Campos + [CP];
        for var L := CP.Ini to CP.Fin do
          LineasFuera.AddOrSetValue(L, True);
      end;
      // los metodos de la clase que son suyos: los ata un evento suyo, o
      // llevan su nombre
      for K := 0 to High(Clase.Rutinas) do
      begin
        var R := Clase.Rutinas[K];
        if R.DeClase or not MatchText(R.Rutina, ['procedure', 'function']) then
          Continue;
        if Vistos.IndexOf(ClaveDeIdentificador(R.Nombre)) >= 0 then
          Continue;
        Vistos.Add(ClaveDeIdentificador(R.Nombre));
        var MP := Default(TMetodoPropio);
        MP.Nombre := R.Nombre;
        Dentro.TryGetValue(ClaveDeIdentificador(R.Nombre), MP.Atado);
        MP.PorNombre := NombreEnMetodo(R.Nombre, Sub, Todos) <> '';
        if (MP.Atado = '') and not MP.PorNombre then
          Continue;
        MP.DeclIni := R.LineaIni;
        MP.DeclFin := R.LineaFin;
        MP.ImplIni := -1;
        MP.ImplFin := -1;
        MP.Linea := R.Linea + 1;
        MP.EnSusLineas := LineasSoloSuyas(Clase, MP.DeclIni, MP.DeclFin, False, R.Nombre) and
          LineasLimpias(APasTexto, Clases, MP.DeclIni, MP.DeclFin);
        var NDecl := 0;
        for var R2 in Clase.Rutinas do
          if MismoIdentificador(R2.Nombre, R.Nombre) then
            Inc(NDecl);
        var Impls: TArray<TCuerpoPas> := [];
        for var C in Unidad.Cuerpos do
          if MismoIdentificador(C.Nombre, Clase.Nombre + '.' + R.Nombre) then
            Impls := Impls + [C];
        // uno sobrecargado ni se toca ni se juzga: no se sabe de cual se habla
        MP.Sobrecargado := (NDecl > 1) or (Length(Impls) > 1);
        if MP.Sobrecargado then
          MP.Compartido := MsgText(SF_DESIGNER_SOBRECARGADO)
        else if Fuera.TryGetValue(ClaveDeIdentificador(R.Nombre), Quien) then
          MP.Compartido := MsgFmt(SF_DESIGNER_LO_ATA_FMT, [Quien]);
        var PosIni := 0;
        var PosFin := -1;
        if Length(Impls) = 1 then
        begin
          var C := Impls[0];
          MP.ImplIni := C.Linea;
          MP.ImplFin := C.LineaFin;
          MP.Linea := C.Linea + 1;
          PosIni := C.PosIni;
          PosFin := C.PosFin;
          // un comentario tambien es contenido: el IDE tampoco borra un
          // manejador comentado - y uno entre la cabecera y el begin tambien
          // (se borraba con el: revision de la 1.17.0)
          MP.ConCuerpo := C.ConLocales or
            (Trim(Copy(APasTexto, C.CuerpoIni, C.CuerpoFin - C.CuerpoIni + 1)) <> '');
          for var P := C.PosIni to Min(C.CuerpoIni, Length(Clases)) - 1 do
            if Clases[P] in [cpComentario, cpLinea, cpDirectiva] then
            begin
              MP.ConCuerpo := True;
              Break;
            end;
          MP.EnSusLineas := MP.EnSusLineas and SoloEnSusLineas(APasTexto, C.PosIni, C.PosFin) and
            LineasLimpias(APasTexto, Clases, C.Linea, C.LineaFin);
        end;
        // usado por otro codigo de la unidad: fuera de su declaracion y de
        // su implementacion
        if MP.Compartido = '' then
          for var Mt in TRegEx.Matches(Codigo, PatronIdentEntero(R.Nombre), [roIgnoreCase]) do
          begin
            var L := LineaEnTabla(InicioDeLinea, Mt.Index) - 1;
            if ((L >= MP.DeclIni) and (L <= MP.DeclFin)) or
               ((Mt.Index >= PosIni) and (Mt.Index <= PosFin)) then
              Continue;
            MP.Compartido := MsgFmt(SF_DESIGNER_LO_USA_FMT, [Donde(APasNombre, L + 1)]);
            Break;
          end;
        Result.Metodos := Result.Metodos + [MP];
      end;
      // donde lo usa el codigo: se lista, no se juzga (el compilador)
      Result.Usos := UsosEnCodigo(APasTexto, APasNombre, Sub.ToStringArray, LineasFuera);
    finally
      Unidad.Free;
    end;
  finally
    LineasFuera.Free;
    Fuera.Free;
    Dentro.Free;
    Vistos.Free;
    Todos.Free;
    Sub.Free;
  end;
end;

{ ---- los planes, sobre los textos ---- }

{ Lo que casa APatron en ACodigo (la vista de codigo de una linea: sin
  comentarios ni cadenas, mismas columnas), cambiado por ANuevo en la linea de
  verdad (ALinea) y en su vista, para que otro cambio en la misma linea se
  busque despues sobre las dos; False si no casa y nada cambia. EL cambio de un
  identificador de una linea del .pas: el borrado de un campo con su coma, el
  renombrado del campo y el de los manejadores lo escribian cada uno (C1-9 del
  revisor del paisaje de la 1.28). }
function CambiaEnLaLinea(var ALinea, ACodigo: string; const APatron, ANuevo: string): Boolean;
var
  M: TMatch;
begin
  M := TRegEx.Match(ACodigo, APatron, [roIgnoreCase]);
  Result := M.Success;
  if not Result then
    Exit;
  ALinea := Copy(ALinea, 1, M.Index - 1) + ANuevo + Copy(ALinea, M.Index + M.Length, MaxInt);
  ACodigo := Copy(ACodigo, 1, M.Index - 1) + ANuevo + Copy(ACodigo, M.Index + M.Length, MaxInt);
end;

function FormSinObjeto(ADoc: TStyleDoc): string;
begin
  if (ADoc = nil) or (ADoc.Root = nil) or (ADoc.Root.ClassName_ = '') then
    Result := MsgText(SR_DESIGNER_EMPTY)
  else
    Result := '';
end;

function SacaNombreDeSuDeclaracion(var ALineas, ACod: TArray<string>; ALinea, AIniDeLaLista: Integer;
  const ANombre: string): Boolean; forward;

function PlanDeBorrado(ADoc: TStyleDoc; AObj: TStyleObj;
  const APasTexto, APasNombre: string; out AImp: TImpacto;
  out ADfm, APas: string; AJuez: TJuezDeReferencia = nil; ATabla: TMetaTable = nil): string;
var
  Bloquean: string;
  N, I, K: Integer;
  Fuera, Quita: TArray<Boolean>;
  Lista: TList<string>;
  PasLineas, PasSaltos, CodLineas: TArray<string>;
  NuevasL, NuevasS: TList<string>;
begin
  Result := '';
  ADfm := '';
  APas := APasTexto;
  AImp := AnalizaImpacto(ADoc, AObj, False, APasTexto, APasNombre, AJuez, ATabla);
  if AImp.Nota <> '' then
    Exit(MsgFmt(SR_DESIGNER_EDIT_SIN_CLASE_FMT, [ClaseEnSuUnidad(ADoc.Path, ADoc.Root.ClassName_), APasNombre]));
  // la puerta: un metodo propio, exclusivo y con cuerpo
  Bloquean := '';
  N := 0;
  for var Mt in AImp.Metodos do
    if (Mt.Compartido = '') and Mt.ConCuerpo then
    begin
      Inc(N);
      Bloquean := Bloquean + MsgFmt(SF_DESIGNER_METODO_LINEA_FMT, [Mt.Nombre,
        Donde(APasNombre, Mt.Linea), IfThen(Mt.Atado <> '', Mt.Atado, MsgText(SF_DESIGNER_POR_SU_NOMBRE))]);
    end;
  if N > 0 then
    Exit(MsgFmt(SR_DESIGNER_DELETE_BLOQUEADO_FMT, [NombreDe(AObj), N, APasNombre, Bloquean]));
  // el form: el bloque entero y las lineas que lo nombran
  SetLength(Fuera, Length(ADoc.Lines));
  for I := AObj.StartLine - 1 to AObj.EndLine - 1 do
    Fuera[I] := True;
  for I in AImp.Referencias do
    Fuera[I] := True;
  Lista := TList<string>.Create;
  try
    for I := 0 to High(ADoc.Lines) do
      if not Fuera[I] then
        Lista.Add(ADoc.Lines[I]);
    ADfm := ADoc.TextoDe(Lista.ToArray);
  finally
    Lista.Free;
  end;
  // la unidad: los campos y los manejadores vacios exclusivos, cada linea
  // que se queda con su salto
  PasLineas := SplitToLinesConSalto(APasTexto, PasSaltos);
  // el mismo texto sin comentarios ni cadenas, con las mismas posiciones:
  // donde se busca un nombre
  CodLineas := SplitToLines(CodigoPascal(APasTexto));
  SetLength(Quita, Length(PasLineas));
  for var C in AImp.Campos do
  begin
    // los de la misma declaracion que tambien se van
    var Iguales := 0;
    var Primera := C.Ini;
    for var C2 in AImp.Campos do
      if C2.Fin = C.Fin then
      begin
        Inc(Iguales);
        Primera := Min(Primera, C2.Ini);
      end;
    if Iguales = C.Todos then
    begin
      // lineas enteras: lo que las comparta se iria con ellas
      if not C.Solo then
        Exit(MsgFmt(SR_DESIGNER_CAMPO_COMPARTIDO_FMT, [C.Nombre, Donde(APasNombre, C.Ini + 1)]));
      if not C.Limpia then
        Exit(MsgFmt(SR_DESIGNER_CAMPO_LINEA_SUCIA_FMT, [C.Nombre, Donde(APasNombre, C.Ini + 1)]));
      for K := Primera to C.Fin do
        Quita[K] := True;
      Continue;
    end;
    // 'A, B: TButton;' y se va uno: su nombre con su coma, o el ultimo de una lista de varias lineas,
    // por EL de su cambio de clase (SacaNombreDeSuDeclaracion; las dos vistas a la vez: otro campo de la
    // misma linea se busca despues); y la linea que se queda sin nada se va, como la deja el IDE
    // (revisor del paisaje A de la ronda 7, medido: el ultimo daba DSGN-099 y el primero dejaba una
    // linea de blancos con su sangria)
    if not SacaNombreDeSuDeclaracion(PasLineas, CodLineas, C.Ini, C.IniDeLaLista, C.Nombre) then
      Exit(MsgFmt(SR_DESIGNER_CAMPO_COMPARTIDO_FMT, [C.Nombre, Donde(APasNombre, C.Ini + 1)]));
    if PasLineas[C.Ini].Trim = '' then
      Quita[C.Ini] := True;
  end;
  for K := 0 to High(AImp.Metodos) do
  begin
    var Mt := AImp.Metodos[K];
    if (Mt.Compartido <> '') or Mt.ConCuerpo then
      Continue;
    // uno que comparte sus lineas con otro codigo se queda (y se dice)
    if not Mt.EnSusLineas then
      Continue;
    AImp.Metodos[K].SeBorra := True;
    if Mt.DeclIni >= 0 then
      for I := Mt.DeclIni to Mt.DeclFin do
        Quita[I] := True;
    if Mt.ImplIni >= 0 then
    begin
      for I := Mt.ImplIni to Mt.ImplFin do
        Quita[I] := True;
      // y la linea en blanco que el IDE le deja delante
      if (Mt.ImplIni > 0) and (Trim(PasLineas[Mt.ImplIni - 1]) = '') then
        Quita[Mt.ImplIni - 1] := True;
    end;
  end;
  NuevasL := TList<string>.Create;
  NuevasS := TList<string>.Create;
  try
    for I := 0 to High(PasLineas) do
      if not Quita[I] then
      begin
        NuevasL.Add(PasLineas[I]);
        NuevasS.Add(PasSaltos[I]);
      end;
    APas := UneConSusSaltos(NuevasL.ToArray, NuevasS.ToArray);
  finally
    NuevasS.Free;
    NuevasL.Free;
  end;
end;

{ El nombre que da el IDE al manejador del evento AEvento de AComponente: su
  Name y el evento sin un On delante, sin mirar mayusculas - la regla de SU
  editor de metodos (DesignEditors.TMethodProperty.GetFormMethodName y
  GetTrimmedEventName, leidos en las fuentes de la ToolsAPI el 24-oct-2026),
  que vive en el IDE y no se le puede preguntar: gramatica nuestra, UNA, con
  su fuente. No juzga si AEvento es un evento: eso ya lo dijo la tabla. (A la
  raiz el IDE la nombra por su clase sin la T: la raiz no se renombra aqui.) }
function NombreDelManejadorDelIde(const AComponente, AEvento: string): string;
begin
  Result := AEvento;
  if (Length(Result) >= 2) and CharInSet(Result[1], ['O', 'o']) and CharInSet(Result[2], ['N', 'n']) then
    Delete(Result, 1, 2);
  Result := AComponente + Result;
end;

function PlanDeRenombre(ADoc: TStyleDoc; AObj: TStyleObj;
  const ANuevo, APasTexto, APasNombre: string; const ATextos: TArray<string>;
  out AImp: TImpacto; out ADfm, APas: string; AJuez: TJuezDeReferencia = nil;
  ATabla: TMetaTable = nil): string;
var
  Lineas, PasLineas, PasSaltos, Nuevas: TArray<string>;
  I, Delta: Integer;
  Nom, Clave, NomObj, ClaseObj, Resto, V, Txt: string;
  Uno: TStringList;
  Form: TArray<TLineaForm>;
begin
  Result := '';
  AImp := AnalizaImpacto(ADoc, AObj, True, APasTexto, APasNombre, AJuez, ATabla);
  // los manejadores que el IDE nombro por el componente - el nombre que da a
  // un evento suyo: Button1 + Click por OnClick - pasan al nombre nuevo, como
  // en el IDE: su declaracion, su cabecera y las lineas del form que los
  // atan; el codigo no se toca (medido en el IDE con David el 24-oct-2026:
  // Button1Click paso a BtnOkClick, Entrando, con nombre propio, se quedo, y
  // la llamada Button1Click(nil) de FormCreate tambien, sin compilar; DSGN-103
  // decia que el IDE no los renombra). Uno sobrecargado no se sabe cual es, y
  // uno cuyo nombre nuevo ya nombra algo de la unidad no se toca
  var CodigoPas := CodigoPascal(APasTexto);
  var HayManejadores := False;
  for var K := 0 to High(AImp.Metodos) do
  begin
    var Mt := AImp.Metodos[K];
    var PEv := Mt.Atado.LastIndexOf('.');
    if (PEv < 0) or Mt.Sobrecargado then
      Continue;
    var Ev := Mt.Atado.Substring(PEv + 1);
    var NuevoM := NombreDelManejadorDelIde(ANuevo, Ev);
    if not MismoIdentificador(Mt.Nombre, NombreDelManejadorDelIde(AObj.ObjName, Ev)) or
       TRegEx.IsMatch(CodigoPas, PatronIdentEntero(NuevoM), [roIgnoreCase]) then
      Continue;
    AImp.Metodos[K].Nuevo := NuevoM;
    HayManejadores := True;
  end;
  Lineas := Copy(ADoc.Lines);
  Form := LineasDeForm(ADoc.Lines);
  // ...en las lineas del form que los atan, del suyo o de otro (si no, el
  // form no carga), por EL lector de eventos, como el analizador
  if HayManejadores then
  begin
    var ClasesDelForm := ClasesDeLasLineas(Form, JuezDeLaRaiz(ATabla, Form, UnidadDeDesigner(ADoc.Path), APasTexto));
    var REvento := RegexDeLineaDeEvento; // una vez para todo el form (Z3b#3 de la 1.35)
    for I := 0 to High(Lineas) do
    begin
      var Ev, Met: string;
      if (Form[I].Clase = clfPropiedad) and EventoDeObjeto(REvento, ATabla, ClasesDelForm[I], ADoc.Lines[I], Ev, Met) then
        for var Mt in AImp.Metodos do
          if (Mt.Nuevo <> '') and MismoIdentificador(Met, Mt.Nombre) then
            Lineas[I] := LineasDePropiedad(LeadingWhite(Lineas[I]), Form[I].Prop, [Mt.Nuevo])[0];
    end;
  end;
  // la cabecera: solo el nombre, por EL lector y EL compositor de esa linea;
  // lo de detras de la clase como esta (un [2]). Aqui habia una regex propia
  I := AObj.StartLine - 1;
  if not LineaDeObjeto(Lineas[I], Clave, NomObj, ClaseObj, Resto) or
     not MismoIdentificador(NomObj, AObj.ObjName) then
    Exit(ComponenteQueNoEsta(ADoc, AObj.ObjName, '?'));
  Lineas[I] := LineaDeObjetoCon(Lineas[I], Clave, ANuevo, ClaseObj, Resto);
  // las lineas del form que lo nombran, de dentro y de fuera de su bloque
  // (las que guardan un componente: AJuez), con el nombre nuevo y lo de
  // detras de su ruta (Frame11.Edit1)
  AImp.Referencias := [];
  Uno := TStringList.Create;
  try
    Uno.Add(AObj.ObjName);
    var REventoDeReferencias := RegexDeLineaDeEvento; // una vez para todo el form (D2)
    for I := 0 to High(Lineas) do
      if (I <> AObj.StartLine - 1) and ReferenciaDeLinea(REventoDeReferencias, ADoc, Form, I, Uno, AJuez, Nom) then
      begin
        V := ANuevo;
        if Pos('.', Form[I].Valor) > 0 then
          V := ANuevo + Copy(Form[I].Valor, Pos('.', Form[I].Valor), MaxInt);
        Lineas[I] := LineasDePropiedad(LeadingWhite(Lineas[I]), Form[I].Prop, [V])[0];
        AImp.Referencias := AImp.Referencias + [I];
      end;
  finally
    Uno.Free;
  end;
  // su texto, si era su nombre, sigue al nombre: lo que hace en el IDE el
  // SetName de las clases que lo hacen (ATextos; el Caption que dejo el
  // insert, el Text de un edit). Leido entero, el de varias lineas tambien,
  // y escrito como el IDE (TrozosDeLiteral); lo ultimo, que cambia el largo. Cual y
  // donde, para la respuesta: las lineas de arriba no cambian de largo
  AImp.TextoQueSigue := '';
  AImp.LineaTexto := 0;
  for var Prop in ATextos do
  begin
    var PIni, PFin: Integer;
    if ADoc.PropLines(AObj, Prop, PIni, PFin) and
       LeeLiteralDeForm(ValorEnteroDe(ADoc.Lines, Form, PIni), Txt) and (Txt = AObj.ObjName) then
    begin
      Nuevas := LineasDePropiedad(LeadingWhite(ADoc.Lines[PIni]), Prop, TrozosDeLiteral(ANuevo));
      Delete(Lineas, PIni, PFin - PIni + 1);
      Insert(Nuevas, Lineas, PIni);
      // las referencias de debajo se mueven con lo que cambio el largo
      Delta := Length(Nuevas) - (PFin - PIni + 1);
      for var R := 0 to High(AImp.Referencias) do
        if AImp.Referencias[R] > PFin then
          Inc(AImp.Referencias[R], Delta);
      AImp.TextoQueSigue := Prop;
      AImp.LineaTexto := PIni + 1;
      Break; // una clase publica su texto como Caption o como Text
    end;
  end;
  ADfm := ADoc.TextoDe(Lineas);
  // el campo: su nombre en su declaracion, nada mas
  APas := APasTexto;
  for var C in AImp.Campos do
    if MismoIdentificador(C.Nombre, AObj.ObjName) then
    begin
      PasLineas := SplitToLinesConSalto(APasTexto, PasSaltos);
      // el nombre en el codigo de su linea, no en un comentario delante
      var CodigoC := SplitToLines(CodigoPascal(APasTexto))[C.Ini];
      if not CambiaEnLaLinea(PasLineas[C.Ini], CodigoC, PatronIdentEntero(AObj.ObjName), ANuevo) then
        Exit(MsgFmt(SR_DESIGNER_CAMPO_COMPARTIDO_FMT, [AObj.ObjName, Donde(APasNombre, C.Ini + 1)]));
      APas := UneConSusSaltos(PasLineas, PasSaltos);
      Break;
    end;
  // los manejadores renombrados: su nombre en su declaracion y en la cabecera
  // de su implementacion (en el codigo de la linea, como el campo), nada mas
  var Viejos: TArray<string> := [];
  for var Mt in AImp.Metodos do
    if Mt.Nuevo <> '' then
    begin
      Viejos := Viejos + [Mt.Nombre];
      PasLineas := SplitToLinesConSalto(APas, PasSaltos);
      var CodigoL := SplitToLines(CodigoPascal(APas));
      var Suyas: TArray<Integer> := [Mt.DeclIni, Mt.ImplIni];
      for var L in Suyas do
        if (L >= 0) and (L <= High(PasLineas)) and (L <= High(CodigoL)) then
          CambiaEnLaLinea(PasLineas[L], CodigoL[L], PatronIdentEntero(Mt.Nombre), Mt.Nuevo);
      APas := UneConSusSaltos(PasLineas, PasSaltos);
    end;
  // ...y el codigo que los llama sigue con el nombre viejo, como en el IDE: se
  // dice con los demas usos (no compila hasta cambiarlo)
  if Length(Viejos) > 0 then
    for var U in UsosEnCodigo(APas, APasNombre, Viejos, nil) do
      if IndexStr(U, AImp.Usos) < 0 then
        AImp.Usos := AImp.Usos + [U];
end;

{ ---- abrir, comprobar y escribir ---- }

{ La tabla de clases del marco de F (la del Delphi activo): '' y F.Tabla, o
  la negativa de por que no hay. Aparte de abrir el form: quien abre CON el
  cerrojo de escritura (AbreFormParaJuzgar) la carga despues, fuera de el -
  la primera vez se genera y tarda, y bloquearia a todos los escritores. }
function PonTabla(var F: TFormEnEdicion): string;
var
  Falta: TFaltaTabla;
begin
  Result := '';
  F.Tabla := MetaTable(F.EsFmx, Falta);
  F.TablaAnterior := Falta.Anterior;
  if F.Tabla = nil then
    Result := Falta.Negativa;
end;

function AbreFormNucleo(const APath: string; ANecesitaPas, ANecesitaTabla: Boolean;
  var F: TFormEnEdicion): string;
var
  Unidad: TUnidadPas;
begin
  Result := EntradaDeFormDenegada(APath, True);
  if Result <> '' then
    Exit;
  F.Dfm := APath;
  F.DfmNombre := TPath.GetFileName(APath);
  F.EsFmx := EsDesignerFmx(APath);
  F.Marco := UpperCase(MarcoDe(F.EsFmx));
  if IsBinaryDesignerFile(APath) then
    Exit(MsgFmt(SR_DESIGNER_EDIT_BINARIO_FMT, [F.DfmNombre]));
  // por lineas como las lee el parser del IDE, o nada: con el '>' de una
  // coleccion en su linea, set escribia un Left nuevo en vez de cambiar el
  // que habia (DSGN-160, 3b del censo de jueces)
  try
    Result := TStyleDoc.Lee(APath, F.Doc);
  except
    on E: Exception do
      Exit(MsgEnvuelve(SR_DESIGNER_ILEGIBLE_FMT, E.Message, [APath, E.Message]));
  end;
  if Result <> '' then
    Exit;
  Result := FormSinObjeto(F.Doc);
  if Result <> '' then
    Exit;
  F.TextoAntes := F.Doc.TextoDe(F.Doc.Leidas);
  // en un form heredado, cuales de sus inherited son frames (lo dice el
  // lector del IDE): lo de dentro va por su ruta (A2 de la 1.29)
  MarcaFramesSegunElIde(F.Doc, APath);
  // su unidad: la del mismo nombre, la que crea el IDE
  F.Pas := UnidadDeDesigner(APath);
  F.PasNombre := TPath.GetFileName(F.Pas);
  if ANecesitaPas then
  begin
    if not TFile.Exists(F.Pas) then
      Exit(MsgFmt(SR_DESIGNER_EDIT_SIN_UNIDAD_FMT, [F.DfmNombre, F.PasNombre]));
    Result := WriteTargetDenied(F.Pas);
    if Result <> '' then
      Exit;
    F.HayPas := True;
  end
  else
    F.HayPas := ExisteYSeLee(F.Pas);
  if F.HayPas then
  begin
    F.PasTexto := PatchLoadText(F.Pas, F.PasEnc);
    if ANecesitaPas then
    begin
      if EmpiezaPorOtroBom(F.PasTexto) then
        Exit(MsgFmt(SR_DESIGNER_UNIDAD_OTRO_BOM_FMT, [F.PasNombre]));
      Unidad := LeeFuentePascal(F.PasTexto);
      try
        if Unidad.Clase(ClaseEnSuUnidad(F.Dfm, F.Doc.Root.ClassName_)) = nil then
          Exit(MsgFmt(SR_DESIGNER_EDIT_SIN_CLASE_FMT, [ClaseEnSuUnidad(F.Dfm, F.Doc.Root.ClassName_), F.PasNombre]));
      finally
        Unidad.Free;
      end;
    end;
  end;
  if ANecesitaTabla then
    Result := PonTabla(F);
end;

function AbreForm(const APath: string; ANecesitaPas, ANecesitaTabla: Boolean;
  out F: TFormEnEdicion): string;
begin
  F := Default(TFormEnEdicion);
  Result := AbreFormNucleo(APath, ANecesitaPas, ANecesitaTabla, F);
  if Result <> '' then
    FreeAndNil(F.Doc);
end;

{ Los nombres de AL separados por comas, hasta MAX_NOMBRES; si hay mas, lo
  dice: cuantos faltan y donde verlos (command=tree). Sin topes callados (H4
  de Hermes, 1.18.2: en un form de 161 componentes la lista de 40 parecia la
  entera). LA forma de las dos listas de nombres del disenador (los del form,
  los que caben en una referencia). }
function NombresConTope(AL: TStringList): string;
begin
  // el "y N mas", por EL compositor de las listas con tope (Lsp.Texts)
  Result := ConTope(AL.ToStringArray, ', ', MAX_NOMBRES, SF_DESIGNER_Y_MAS_NOMBRES_FMT);
end;

function NombresDelForm(ADoc: TStyleDoc): string;
var
  L: TStringList;
begin
  L := TStringList.Create;
  try
    RecogeNombres(ADoc.Root, L, True);
    Result := NombresConTope(L);
  finally
    L.Free;
  end;
end;

function PistaDeFrames(ADoc: TStyleDoc; const ANombre: string): string;
var
  Primero: TStyleObj;
  Rutas: TArray<string>;

  procedure Recorre(O: TStyleObj);
  begin
    if O.EsFrameIncrustado and (Primero = nil) then
      Primero := O;
    if (ANombre <> '') and (InlineQueLoContiene(O) <> nil) and MismoIdentificador(O.ObjName, ANombre) then
      Rutas := Rutas + [O.Ruta];
    for var K in O.Children do
      Recorre(K);
  end;

begin
  Result := '';
  if (ADoc = nil) or (ADoc.Root = nil) then
    Exit;
  Primero := nil;
  Rutas := [];
  Recorre(ADoc.Root);
  if Length(Rutas) > 0 then
    Result := MsgFmt(SF_DESIGNER_ES_DE_SU_FRAME_FMT, [string.Join(', ', Rutas)])
  else if Primero <> nil then
    Result := MsgFmt(SF_DESIGNER_EN_SUS_FRAMES_FMT, [Primero.Ruta]);
end;

function ComponenteQueNoEsta(ADoc: TStyleDoc; const ANombre, AFichero: string): string;
begin
  Result := MsgFmt(SR_DESIGNER_COMPONENTE_NO_ESTA_FMT, [ANombre.Trim, AFichero, NombresDelForm(ADoc),
    PistaDeFrames(ADoc, ANombre.Trim)]);
end;

function BuscaComponente(const F: TFormEnEdicion; const AName: string;
  out AObj: TStyleObj): string;
begin
  Result := '';
  AObj := ObjetoPorNombre(F.Doc, AName.Trim);
  if AObj = nil then
    Result := ComponenteQueNoEsta(F.Doc, AName, F.DfmNombre);
end;

// lo que no se borra, ni se renombra, ni se mueve desde este form
function QueNoSeToca(const F: TFormEnEdicion; AObj: TStyleObj): string;
begin
  Result := '';
  if AObj = F.Doc.Root then
    Exit(MsgFmt(SR_DESIGNER_RAIZ_FMT, [NombreDe(AObj)]));
  // lo de un frame en linea antes que lo heredado: su bloque es un inherited
  // del frame, no del ancestro del form
  var Fr := InlineQueLoContiene(AObj);
  if Fr <> nil then
    Exit(MsgFmt(SR_DESIGNER_DENTRO_DE_INLINE_FMT, [NombreDe(AObj), NombreDe(Fr)]));
  if AObj.Clave = 'inherited' then
    Exit(MsgFmt(SR_DESIGNER_HEREDADO_FMT, [NombreDe(AObj)]));
end;

function ClaseDeJuez(const F: TFormEnEdicion; AObj: TStyleObj; out AClsId: string): string; forward;
// las piezas de set que insert con propiedades usa (3.10): viven con set
function PonEnMemoria(var F: TFormEnEdicion; const ANombre, AProp, AValor: string;
  out AInfo: TValorPuesto): string; forward;
function ParesDeProps(const AProps: string; out AProps_, AValores: TArray<string>): string; forward;
procedure PonValorPuesto(AObj: TJSONObject; const ANombre: string; const AInfo: TValorPuesto); forward;
function CargaLoPuesto(var F: TFormEnEdicion; const ANombre: string;
  const AInfos: array of TValorPuesto; out ANota: string): string; forward;
// EL movimiento de un bloque de form (set parent= y el orden, 3.11)
function ConBloqueMovido(const ALineas, ABloque: TArray<string>; AIni, ALargo: Integer;
  var ADest: Integer): TArray<string>; forward;
// el form abierto para preguntar al juez del orden y escribir despues, y donde
// deja el IDE un bloque nuevo entre sus hermanos (3.11: insert y set parent=)
function AbreFormParaJuzgar(const APath: string; ANecesitaPas, ANecesitaTabla: Boolean;
  out F: TFormEnEdicion; out AAntes, AAntesPas: TArray<Byte>): string; forward;
function JuezQueTardo(const F: TFormEnEdicion): string; forward;
function CambioDesdeQueSeJuzgo(const F: TFormEnEdicion; const AAntes, AAntesPas: TArray<Byte>): string; forward;
function EscribeLoJuzgado(const F: TFormEnEdicion; const AAntes, AAntesPas: TArray<Byte>;
  const ATexto, APas: string; const AEscribe: TFunc<string>): string; forward;
function DondeLoDejaElIde(var F: TFormEnEdicion; const ALineas: TArray<string>;
  const ANomObj, ANomPadre: string; var AIni: Integer; ALargo: Integer; ASinTabOrder: Boolean;
  out ANota: string; out ATabOrder: Integer; const AUnidad: string = '';
  const ASinSitio: string = ''; const AVieneDe: string = ''): TArray<string>; forward;
function SaltoSinDuenoDe(const AIgnoradas: TArray<TIgnorada>): TIgnorada; forward;
// ...sus dos mitades, para una tanda de insert juzgada en UNA carga (InsertaJuntos, 1.38): el
// orden de los hijos en lo que escribio un juez, y el bloque puesto en su sitio
function OrdenDeLosHijos(const R: TRespuestaRender; const ATexto, AEscrito, ANomObj, ANomPadre: string;
  out ANuestro, ASuyo: TArray<string>): string; forward;
function ColocaComoElIde(const F: TFormEnEdicion; const ALineas: TArray<string>; const ANomObj, ANomPadre: string;
  const ASuyo, AAunNo: TArray<string>; var AIni: Integer; ALargo: Integer; out ANota: string): TArray<string>; forward;
// la nota de uno que se queda el ultimo de su padre porque donde lo deja el IDE no se sabe
function NotaDelUltimo(const ANomObj, ANomPadre, AMotivo: string): string; forward;
// lo que se le da al juez de una tanda (set items= e insert items=), compuesto por componentes
function ComponeLaTanda(var F: TFormEnEdicion; const ANombres: TArray<string>; const APuestas: TArray<TArray<string>>;
  out AEnTexto, AAlJuez, ASueltas: TArray<string>; out ADeCadaUno: TArray<TArray<string>>;
  const AEnElTexto: TArray<string> = nil): Boolean; forward;
// la mezcla con lo que guarda el escritor del IDE (1.22.1) la usa
function Resangra(const S: string; ADelta: Integer): string; forward;
function Resangradas(const ALineas: TArray<string>; ADesde, AHasta: Integer;
  const ACabeceraDe, ACabeceraA: string): TArray<string>; forward;

{ ---- lo heredado SIN bloque (A16-G1 de la 1.23) ----

  El IDE escribe en una form heredada SOLO lo que difiere del ancestro: un
  heredado que nadie ha tocado no tiene bloque en el fichero de la hija
  (medido en el IDE el 24-oct-2026: tocando el Caption de la form, ni Button1
  ni Button2 de su Panel1; tocando Button1.Left, inherited Panel1 con
  inherited Button1 dentro y solo su Left). get, set, delete e insert parent=
  de un heredado asi decian DSGN-078 - "no hay ningun Button1" - y el agente
  no tenia camino; preview, que carga los ancestros, si lo encontraba. Lo
  mismo en un frame puesto en linea: el escritor se salta tambien un hijo
  suyo que no difiere del frame (TWriter.WriteData), y DSGN-083 prometia
  poner aqui las propiedades de Marco1.Dentro. }

type
  { Uno de la cadena que falta en el texto, como lo carga el lector del IDE:
    su Name, su ruta (NombreDe: Marco1.Dentro en un frame en linea) y su clase }
  TEslabonHeredado = record
    Nombre, Ruta, Clase: string;
    // la clase la dice el texto de lo leido (un frame: ClaseDeFrameEnLoLeido),
    // no el lector, que lo carga con un sustituto
    ClaseDelTexto: Boolean;
  end;

  { Lo que dice el lector del IDE de un componente que el texto no tiene }
  TLoHeredado = record
    Cadena: TArray<TEslabonHeredado>; // los que faltan, de fuera a dentro, hasta el
    Ancla: string;   // la ruta del primero de sus padres que SI esta (la form, si ninguno)
    Frame: string;   // el frame en linea que lo trae ('' si llega del ancestro de la form)
    Origen: string;  // de donde llega, para los mensajes (DSGN-171/172/173)
    Bloque, Sustituidas: TArray<string>; // sus lineas como lo carga; las clases que no cargo
    Leidos: TArray<TLeidoPorElJuez>;
  end;

{ Las CadenaDesdeLaRaiz de los frames en linea de ADoc, el form ENTERO que
  escribe el lector del IDE (ComoLoEscribeElIde: los del ancestro, inline). }
function FramesDe(ADoc: TStyleDoc): TArray<string>;

  procedure Recorre(O: TStyleObj);
  begin
    if (O.Parent <> nil) and (O.Clave = 'inline') then
      Result := Result + [O.CadenaDesdeLaRaiz];
    for var K in O.Children do
      Recorre(K);
  end;

begin
  Result := [];
  if ADoc.Root <> nil then
    Recorre(ADoc.Root);
end;

function MarcaFramesSegunElIde(ADoc: TStyleDoc; const ADfm: string; ADesde: UInt64): Boolean;
var
  Escrito, ErrorAyudante: string;
  Sustituidas, Avisos, SinLeer: TArray<string>;
  Leidos: TArray<TLeidoPorElJuez>;
  Parada: TIgnorada;

  function HayInheritedDeDentro(O: TStyleObj): Boolean;
  begin
    for var K in O.Children do
      if (K.Clave = 'inherited') or HayInheritedDeDentro(K) then
        Exit(True);
    Result := False;
  end;

begin
  Result := False;
  if (ADoc = nil) or (ADoc.Root = nil) or not HayInheritedDeDentro(ADoc.Root) then
    Exit;
  if ComoLoEscribeElIde(ADfm, ADoc.TextoDe(ADoc.Lines), ADoc.Encoding, Escrito, Sustituidas, Avisos,
    SinLeer, Leidos, ErrorAyudante, Parada, '', '', ADesde) <> '' then
    Exit;
  var Suyo := TStyleDoc.DeTexto(Escrito);
  try
    ADoc.MarcaFramesHeredados(FramesDe(Suyo));
    Result := Length(ADoc.FramesHeredados) > 0;
  finally
    Suyo.Free;
  end;
end;

{ La clase con la que esta escrito el frame en linea de ACadena (su
  CadenaDesdeLaRaiz) en lo que leyo el lector para cargar el form (ALeidos: el
  form, sus ancestros y sus frames): la de su bloque inline en el primero que
  lo tiene. El lector carga un frame del proyecto como TFrame (ninguna unidad
  registra TFrame1: medido el 24-oct y el 7-nov-2026), y el IDE escribe en la
  heredada su clase (inherited Frame11: TFrame1). '' si no esta. }
function ClaseDeFrameEnLoLeido(const ALeidos: TArray<TLeidoPorElJuez>; const ACadena: string): string;

  function Busca(O: TStyleObj): TStyleObj;
  begin
    if (O.Parent <> nil) and (O.Clave = 'inline') and MismoIdentificador(O.CadenaDesdeLaRaiz, ACadena) then
      Exit(O);
    for var K in O.Children do
    begin
      Result := Busca(K);
      if Result <> nil then
        Exit;
    end;
    Result := nil;
  end;

begin
  Result := '';
  for var L in ALeidos do
  begin
    if not (EsDesignerVcl(L.Ruta) or EsDesignerFmx(L.Ruta)) then
      Continue;
    // uno que no se deja leer, o sin objeto, no dice nada
    var Doc := TStyleDoc.LeeONil(L.Ruta);
    try
      if FormSinObjeto(Doc) <> '' then
        Continue;
      var O := Busca(Doc.Root);
      if O <> nil then
        Exit(O.ClassName_);
    finally
      Doc.Free;
    end;
  end;
end;

{ ANombre, que el texto de ADoc no tiene: si el lector del IDE (el juez de
  ComoLoEscribeElIde, que carga el form con sus ancestros y sus frames) lo
  carga, llega del ANCESTRO -o del frame en linea que lo trae- sin bloque
  aqui; AH, lo que dijo. Por la ruta, como lo nombra el agente (NombreDe y su
  inversa, ObjetoPorNombre). False si el juez no lo carga o no se le pudo
  preguntar. ADesde: el de una edicion (ComoLoEscribeElIde). }
function HeredadoSegunElIde(ADoc: TStyleDoc; const ADfm, ANombre: string; out AH: TLoHeredado;
  ADesde: UInt64 = 0): Boolean;
var
  Escrito, ErrorAyudante: string;
  Avisos, SinLeer: TArray<string>;
  Parada: TIgnorada;
  Suyo: TStyleDoc;
  E: TEslabonHeredado;
begin
  Result := False;
  AH := Default(TLoHeredado);
  if (ADoc = nil) or (ADoc.Root = nil) or (ANombre.Trim = '') then
    Exit;
  if ComoLoEscribeElIde(ADfm, ADoc.TextoDe(ADoc.Lines), ADoc.Encoding, Escrito, AH.Sustituidas, Avisos,
    SinLeer, AH.Leidos, ErrorAyudante, Parada, '', '', ADesde) <> '' then
    Exit;
  Suyo := TStyleDoc.DeTexto(Escrito);
  try
    // cuales de sus inherited son frames, como los escribe el lector (inline)
    ADoc.MarcaFramesHeredados(FramesDe(Suyo));
    // la raiz es la form, no algo de un ancestro
    var O := ObjetoPorNombre(Suyo, ANombre.Trim);
    if (O = nil) or (O = Suyo.Root) then
      Exit;
    AH.Bloque := Copy(Suyo.Lines, O.StartLine - 1, O.EndLine - O.StartLine + 1);
    // los que faltan, de dentro a fuera. Uno sin Name no se compone (ni se
    // busca: NombreDe daria su clase). Un frame en linea tambien: el IDE lo
    // escribe en la heredada como inherited (medido el 7-nov-2026), y ADoc ya
    // sabe cuales de sus inherited son frames (arriba) - aqui se salia, y get
    // o set de Frame11 o de Frame11.Edit1 decian DSGN-078 (A18 de la 1.29)
    var P := O;
    while (P <> nil) and (P <> Suyo.Root) do
    begin
      if P.ObjName = '' then
        Exit;
      if ObjetoPorNombre(ADoc, NombreDe(P)) <> nil then
        Break;
      E.Nombre := P.ObjName;
      E.Ruta := NombreDe(P);
      E.Clase := P.ClassName_;
      E.ClaseDelTexto := False;
      // un frame, con la clase con que esta escrito, no la del lector (TFrame)
      if P.Clave = 'inline' then
      begin
        E.Clase := ClaseDeFrameEnLoLeido(AH.Leidos, P.CadenaDesdeLaRaiz);
        if E.Clase = '' then
          Exit;
        E.ClaseDelTexto := True;
      end;
      AH.Cadena := [E] + AH.Cadena;
      P := P.Parent;
    end;
    if P = nil then
      Exit;
    // el primero que esta, de la misma clase de bloque en los dos: un frame en
    // linea en el texto que el juez no escribe como inline no es el mismo
    var EnTexto := ADoc.Root;
    if P <> Suyo.Root then
      EnTexto := ObjetoPorNombre(ADoc, NombreDe(P));
    if (EnTexto = nil) or (EnTexto.EsFrameIncrustado <> P.EsFrameIncrustado) then
      Exit;
    AH.Ancla := NombreDe(EnTexto);
    // de donde llega: el frame, con su clase del texto (el juez lo carga
    // como TFrame, medido el 24-oct)
    AH.Origen := MsgText(SF_DESIGNER_DEL_ANCESTRO);
    var Fr := InlineQueLoContiene(O);
    if Fr <> nil then
    begin
      AH.Frame := NombreDe(Fr);
      var FrTexto := ObjetoPorNombre(ADoc, AH.Frame);
      var ClaseFr := '';
      if FrTexto <> nil then
        ClaseFr := FrTexto.ClassName_
      else
        ClaseFr := ClaseDeFrameEnLoLeido(AH.Leidos, Fr.CadenaDesdeLaRaiz);
      AH.Origen := MsgFmt(SF_DESIGNER_DE_SU_FRAME_FMT, [AH.Frame, IfThen(ClaseFr <> '', ClaseFr, Fr.ClassName_)]);
    end;
    Result := Length(AH.Cadena) > 0;
  finally
    Suyo.Free;
  end;
end;

{ El componente sobre el que se hace lo que NO se hace con un heredado
  (delete, el renombrado, set parent= y el orden de el): si el form no lo
  tiene pero llega del ancestro, la negativa de lo heredado (DSGN-084: se
  borra, se renombra o se mueve en el ancestro), no la de que no esta
  (DSGN-078, que decia de un heredado sin bloque: A16-G1); si lo trae un
  frame en linea, la del frame (DSGN-083), como con su bloque (QueNoSeToca). }
function BuscaElQueSeToca(const F: TFormEnEdicion; const AName: string; out AObj: TStyleObj): string;
var
  H: TLoHeredado;
begin
  Result := BuscaComponente(F, AName, AObj);
  if (Result = '') or not HeredadoSegunElIde(F.Doc, F.Dfm, AName, H, F.JuzgandoDesde) then
    Exit;
  if H.Frame <> '' then
    Result := MsgFmt(SR_DESIGNER_DENTRO_DE_INLINE_FMT, [H.Cadena[High(H.Cadena)].Ruta, H.Frame])
  else
    Result := MsgFmt(SR_DESIGNER_HEREDADO_FMT, [H.Cadena[High(H.Cadena)].Ruta]);
end;

{ El componente en el que se ESCRIBE (set) o dentro del que se pone otro
  (insert parent=, set parent=): si el form no lo tiene pero llega del
  ancestro, primero su bloque inherited y los de los padres que falten, cada
  uno donde lo deja el IDE entre sus hermanos (DondeLoDejaElIde), en memoria
  (F.Doc): lo que escribe el IDE al cambiar algo de un heredado. ANota, los
  bloques escritos (DSGN-171); '' si ya estaba. Si el lector del IDE tampoco
  lo carga, DSGN-078 como siempre. }
{ ...y ACargado: si el bloque se acaba de poner, las lineas del componente como lo carga el
  lector del IDE (lo de su ancestro: TLoHeredado.Bloque); [] si ya estaba. Con ellas set
  sabe que un valor igual al del ancestro no cambia nada, y el IDE no escribe el bloque }
function BuscaOPonHeredadoCon(var F: TFormEnEdicion; const AName: string; out AObj: TStyleObj;
  out ANota: string; out ACargado: TArray<string>): string;
var
  H: TLoHeredado;
  NotaOrden, Notas: string;
  Lineas, Puestos: TArray<string>;
  Ini, Tab: Integer;
begin
  ANota := '';
  ACargado := [];
  Result := BuscaComponente(F, AName, AObj);
  if Result = '' then
    Exit;
  if not HeredadoSegunElIde(F.Doc, F.Dfm, AName, H, F.JuzgandoDesde) then
    Exit; // no esta, tampoco para el lector del IDE
  // lo que leyo, para mirarlo otra vez antes de escribir (B5 rev6)
  F.LeidoPorElJuez := F.LeidoPorElJuez + H.Leidos;
  // una clase que el juez no cargo la escribio su sustituto: ese nombre no
  // es el de la clase de verdad
  for var E in H.Cadena do
    if not E.ClaseDelTexto and (IndexText(E.Clase, H.Sustituidas) >= 0) then
      Exit(MsgFmt(SR_DESIGNER_HEREDADO_SIN_CLASE_FMT, [AName.Trim, H.Origen, E.Clase, E.Nombre]));
  var Padre := ObjetoPorNombre(F.Doc, H.Ancla);
  if Padre = nil then
    Padre := F.Doc.Root;
  Puestos := [];
  Notas := '';
  for var E in H.Cadena do
  begin
    // ultimo hijo de su padre, y de ahi donde lo deja el IDE (como insert);
    // padre e hijo por su ruta, la de dentro de un frame tambien
    var Ind := SangriaDeNivel(Padre.Depth + 1);
    var NomPadre := NombreDe(Padre);
    Lineas := Copy(F.Doc.Lines);
    Ini := Padre.EndLine - 1;
    Insert([Ind + ComponeLineaDeObjeto('inherited', E.Nombre, E.Clase), Ind + 'end'], Lineas, Ini);
    Lineas := DondeLoDejaElIde(F, Lineas, E.Ruta, NomPadre, Ini, 2, False, NotaOrden, Tab);
    if NotaOrden <> '' then
      Notas := Notas + ' ' + NotaOrden;
    F.Doc.SetLines(Lineas);
    F.Doc.Reparsea;
    Puestos := Puestos + [ComponeLineaDeObjeto('inherited', E.Nombre, E.Clase)];
    Padre := ObjetoPorNombre(F.Doc, E.Ruta);
    if Padre = nil then
      Exit(ComponenteQueNoEsta(F.Doc, AName, F.DfmNombre));
  end;
  AObj := Padre;
  Result := '';
  ACargado := H.Bloque;
  ANota := MsgFmt(SN_DESIGNER_BLOQUES_HEREDADOS_FMT, [H.Cadena[High(H.Cadena)].Ruta, H.Origen,
    string.Join(' > ', Puestos)]) + Notas;
end;

function BuscaOPonHeredado(var F: TFormEnEdicion; const AName: string; out AObj: TStyleObj;
  out ANota: string): string;
var
  Cargado: TArray<string>;
begin
  Result := BuscaOPonHeredadoCon(F, AName, AObj, ANota, Cargado);
end;

function HeredadoParaGet(ADoc: TStyleDoc; const ADfm, ANombre: string): string;
var
  H: TLoHeredado;
begin
  Result := '';
  if HeredadoSegunElIde(ADoc, ADfm, ANombre, H) then
    Result := MsgFmt(SN_DESIGNER_HEREDADO_SIN_BLOQUE_FMT, [H.Cadena[High(H.Cadena)].Ruta,
      H.Cadena[High(H.Cadena)].Clase, H.Origen, TPath.GetFileName(ADfm), string.Join(#10, H.Bloque)]);
end;

{ '' si P no es un frame en linea ni esta en uno: lo de dentro es del frame y se edita en su fichero }
function DentroDeUnFrame(P: TStyleObj): string;
begin
  Result := '';
  var Fr := InlineQueLoContiene(P);
  if (Fr = nil) and P.EsFrameIncrustado then
    Fr := P;
  if Fr <> nil then
    Result := MsgFmt(SR_DESIGNER_DENTRO_DE_INLINE_FMT, [NombreDe(P), NombreDe(Fr)]);
end;

{ P puede recibir un control: el form, o en VCL un control con ventana
  (TWinControl por ascendencia: David, 4-oct-2026) y en FMX un control.
  AMueve: lo pregunta set parent= (la salida a mano es mover el bloque; el
  campo y la unidad ya estan), no insert. }
function PadreQueNoVale(const F: TFormEnEdicion; P: TStyleObj; AMueve: Boolean;
  const AHijoId: string): string;
var
  Id: string;
begin
  Result := DentroDeUnFrame(P);
  if Result <> '' then
    Exit;
  // una PAGINA va en un control de paginas y solo en el: TTabSheet.ReadState
  // toma su PageControl del padre que la lee (el cargador del IDE), y en otro
  // se queda sin el; un TPageControl no acepta otros controles
  // (csAcceptsControls, abajo) pero si sus paginas - insert no tenia como
  // anadir una (Opus en Hermes, 1.22.1)
  if not F.EsFmx and (AHijoId <> '') and F.Tabla.Desciende(AHijoId, ID_VCL_TABSHEET) then
  begin
    if (P <> F.Doc.Root) and F.Tabla.ClaseDeNombre(P.ClassName_, Id) and
       F.Tabla.Desciende(Id, ID_VCL_PAGECONTROL) then
      Exit;
    Exit(MsgFmt(SR_DESIGNER_PAGINA_FMT, [NombreDe(P), P.ClassName_]));
  end;
  if P = F.Doc.Root then
  begin
    // la raiz los recibe si es un form o un frame; un data module no (un
    // TButton entraba en un TDataModule: revision de la 1.17.0). Lo que no
    // se sabe de ella no se niega
    if (ClaseDeJuez(F, P, Id) = '') and
       not (F.Tabla.Desciende(Id, IfThen(F.EsFmx, ID_FMX_CONTROL, ID_VCL_WINCONTROL)) or
            (F.EsFmx and F.Tabla.Desciende(Id, ID_FMX_FORMA))) then
      if F.EsFmx then
        Exit(MsgFmt(SR_DESIGNER_PADRE_FMX_FMT, [NombreDe(P), P.ClassName_]))
      else
        Exit(MsgFmt(SR_DESIGNER_PADRE_VCL_FMT, [NombreDe(P), P.ClassName_]));
    Exit;
  end;
  if not F.Tabla.ClaseDeNombre(P.ClassName_, Id) then
    Exit(MsgFmt(SR_DESIGNER_CLASE_SIN_TABLA_FMT, [NombreDe(P), P.ClassName_, F.Marco,
      MsgText(SF_DESIGNER_QUE_CONTENEDOR),
      MsgFmt(SF_DESIGNER_VIA_CONTENEDOR_FMT, [MsgText(IfThen(AMueve, SF_DESIGNER_MOVER_A_MANO,
        SF_DESIGNER_A_MANO))])]));
  if F.EsFmx then
  begin
    // un menu (TMainMenu, TPopupMenu) no es un control, y sus opciones van en el: es quien las toma en
    // su AddObject (FMX.Menus; E1 de la 1.39)
    if not F.Tabla.Desciende(Id, ID_FMX_CONTROL) and
       not ((AHijoId <> '') and F.Tabla.Desciende(AHijoId, ID_FMX_MENUITEM) and
            (F.Tabla.Desciende(Id, ID_FMX_MAINMENU) or F.Tabla.Desciende(Id, ID_FMX_POPUPMENU))) then
      Exit(MsgFmt(SR_DESIGNER_PADRE_FMX_FMT, [NombreDe(P), P.ClassName_]));
  end
  // y que su clase los reciba en el disenador: csAcceptsControls en el
  // ControlStyle de su constructor (un TPageControl no, que solo guarda sus
  // paginas: lo de dentro se perdia al guardar el form en el IDE; un
  // TButton tampoco. Revision de la 1.17.0)
  else if not F.Tabla.Desciende(Id, ID_VCL_WINCONTROL) or not F.Tabla.AceptaControles(Id) then
    Exit(MsgFmt(SR_DESIGNER_PADRE_VCL_FMT, [NombreDe(P), P.ClassName_]));
end;

{ Los componentes que el form HEREDA de ancestros del proyecto (donde esten:
  los localiza el motor, Lsp.Herencia), como pares nombre=clase ancestro:
  TWriter no escribe en el .dfm del heredado un componente sin cambios, ni la
  unidad su campo, asi que ni el form ni la clase los nombran. Definida mas
  abajo. }
function NombresHeredados(const F: TFormEnEdicion; AClase: TTipoPas): TArray<string>; forward;
{ ...y los de los forms que heredan de EL, igual (nombre=clase del que hereda): los del proyecto
  que lista su unidad. Definida mas abajo. }
function NombresDeLosQueHeredan(var F: TFormEnEdicion; AClase: TTipoPas): TArray<string>; forward;

// '' si ANombre esta libre en el form y en su clase; si no, quien lo tiene.
// AYo: el componente que se renombra (su propio nombre y su campo no cuentan).
// AHeredados: NombresHeredados - un nombre del ancestro tambien esta cogido
// (insert en un TForm2 heredado elegia el Button1 de TForm1, y el form
// saltaba EComponentError al crearse: 3.2 de la 1.18.0)
function NombreOcupado(ADoc: TStyleDoc; AClase: TTipoPas; const ANombre: string;
  AYo: TStyleObj; const AHeredados: TArray<string>): string;
begin
  Result := '';
  var O := ObjetoPorNombre(ADoc, ANombre);
  if (O <> nil) and (O <> AYo) then
    Exit(MsgText(SF_DESIGNER_OCUPA_COMPONENTE));
  if AClase = nil then
    Exit;
  if MismoIdentificador(AClase.Nombre, ANombre) then
    Exit(MsgText(SF_DESIGNER_OCUPA_CLASE));
  for var C in AClase.Campos do
    if MismoIdentificador(C.Nombre, ANombre) and
       not ((AYo <> nil) and MismoIdentificador(C.Nombre, AYo.ObjName)) then
      Exit(MsgFmt(SF_DESIGNER_OCUPA_CAMPO_FMT, [AClase.Nombre]));
  for var R in AClase.Rutinas do
    if MismoIdentificador(R.Nombre, ANombre) then
      Exit(MsgFmt(SF_DESIGNER_OCUPA_METODO_FMT, [AClase.Nombre]));
  for var P in AClase.Propiedades do
    if MismoIdentificador(P.Nombre, ANombre) then
      Exit(MsgFmt(SF_DESIGNER_OCUPA_PROPIEDAD_FMT, [AClase.Nombre]));
  for var H in AHeredados do
    if MismoIdentificador(H.Substring(0, H.IndexOf('=')), ANombre) then
      Exit(MsgFmt(SF_DESIGNER_OCUPA_HEREDADO_FMT, [H.Substring(H.IndexOf('=') + 1)]));
end;

// el nombre que pone el IDE: la clase sin su T y el primer numero libre
function NombreLibre(ADoc: TStyleDoc; AClase: TTipoPas; const AClaseComp: string;
  const AHeredados: TArray<string>): string;
var
  Base: string;
  N: Integer;
begin
  Base := AClaseComp;
  if (Length(Base) > 1) and CharInSet(Base[1], ['T', 't']) then
    Base := Copy(Base, 2, MaxInt);
  N := 1;
  repeat
    Result := Base + IntToStr(N);
    Inc(N);
  until NombreOcupado(ADoc, AClase, Result, nil, AHeredados) = '';
end;

{ Si el form y su unidad pueden llevar el nombre de componente ANombre sin
  cambiar su codificacion (DSGN-111, NombreQueElFicheroNoLee), con la unidad
  en la codificacion en que la ESCRIBIRA su escritor (EncAlEscribir), no en
  la que se leyo: una unidad solo ASCII no tiene ninguna y el nombre la elige
  -CP1252 o UTF-8 con BOM, las dos las lee dcc-; se negaba por la preferencia
  del IDE. La preguntan el nombre que se pide (NombreQueNoVale) y el que pone
  el IDE (un insert sin nombre: una clase con una letra no ASCII da un nombre
  con ella, y no pasaba por aqui). Revisor propio de la 4.1, 9-oct-2026. }
function NombreQueLaCodificacionNoLleva(const F: TFormEnEdicion; const ANombre: string): string;
var
  PasEnc, DfmEnc: string;
begin
  // el nombre basta como texto: en una unidad ASCII lo demas cabe en
  // cualquiera, y una con codificacion la conserva sea cual sea
  PasEnc := F.PasEnc;
  if F.HayPas then
    PasEnc := EncName(EncAlEscribir(F.Pas, EncKindOf(F.PasEnc), TFile.ReadAllBytes(F.Pas),
      True, ANombre));
  // ...y el form igual, en la que lo ESCRIBIRA su escritor: uno ASCII sin BOM pasa a
  // UTF-8 con BOM si su parser no lee el nombre en la suya (T6 del cierre de la 1.34).
  // Se le pregunta con el nombre como valor de una linea de un form de sonda
  // (FormDeSonda, LineasDePropiedad): lo que leera alli el parser
  DfmEnc := EncName(EncAlEscribir(F.Dfm, EncKindOf(F.Doc.Encoding), TFile.ReadAllBytes(F.Dfm),
    True, FormDeSonda(LineasDePropiedad(SangriaDeNivel(1), 'P', [ANombre]))));
  Result := NombreQueElFicheroNoLee(ANombre, F.Dfm, DfmEnc, F.Pas, PasEnc);
end;

{ Si un componente puede llamarse ANombre en este form: un identificador,
  no una palabra reservada, y libre (NombreOcupado). Lo preguntan el
  renombrado y el insert con nombre. ALimpio: el nombre sin espacios ni
  comillas (Name = 'BtnOk' es como lo diria un Caption). Y que el form y su
  unidad lo puedan llevar sin cambiar su codificacion (NombreQueElFicheroNoLee:
  un nombre con acento en un .dfm sin BOM lo rompia diciendo OK, segunda
  revision de la 1.17.0). }
function NombreQueNoVale(const F: TFormEnEdicion; AClase: TTipoPas; const ANombre: string;
  AYo: TStyleObj; out ALimpio: string): string;
var
  Motivo: string;
begin
  ALimpio := NombreDeValor(ANombre); // 'Bot'#243'n' es Boton con su acento
  if not EsNombreNuevo(ALimpio) then // la regla entera (Lsp.Pascal, A23)
    Exit(MsgFmt(SR_DESIGNER_NOMBRE_INVALIDO_FMT, [ANombre.Trim]));
  Motivo := NombreOcupado(F.Doc, AClase, ALimpio, AYo, NombresHeredados(F, AClase));
  if Motivo <> '' then
    Exit(MsgFmt(SR_DESIGNER_NOMBRE_OCUPADO_FMT, [ALimpio, Motivo]));
  Result := NombreQueLaCodificacionNoLleva(F, ALimpio);
end;


function Publica(M: TMetaTable; const AClsId, AProp: string): Boolean;
begin
  Result := M.Props.ContainsKey(ClaveProp(AClsId, AProp));
end;

{ EL juez de donde va el texto que sigue al nombre: insert lo escribe con el
  nombre y el renombrado lo cambia si era el nombre. Su clase lo hace si su
  SetName lo hace (TextoSigueAlNombre) y lo publica: en VCL Caption o Text,
  en FMX Text. Sin la clase en la tabla (AClsId ''), como el TControl del
  IDE: cualquiera de las dos. Estaba decidido en dos sitios (revision de la
  1.17.0). }
function PropiedadesDeTexto(M: TMetaTable; AEsFmx: Boolean; const AClsId: string): TArray<string>;
begin
  Result := [];
  if (M = nil) or (AClsId = '') then
  begin
    Result := ['Caption', 'Text'];
    Exit;
  end;
  if not M.TextoSigueAlNombre(AClsId) then
    Exit;
  if not AEsFmx and Publica(M, AClsId, 'Caption') then
    Result := ['Caption']
  else if Publica(M, AClsId, 'Text') then
    Result := ['Text'];
end;

// el TabOrder que lleva AObj en ADoc; -1 si no lleva (o no es un numero)
function TabOrderDe(ADoc: TStyleDoc; AObj: TStyleObj): Integer;
var
  Ini, Fin: Integer;
  P, V: string;
begin
  if not (ADoc.PropLines(AObj, 'TabOrder', Ini, Fin) and LineaDePropiedad(ADoc.Lines[Ini], P, V) and
     TryStrToInt(V, Result)) then
    Result := -1;
end;

// el TabOrder que sigue entre los hijos de APadre QUE ESTAN EN EL TEXTO: el
// de cuando el juez no contesta (los de un ancestro no estan aqui: en un panel
// heredado salia 0; el juez, DondeLoDejaElIde, si los cuenta - punto 7)
function SiguienteTabOrder(ADoc: TStyleDoc; APadre: TStyleObj): Integer;
begin
  Result := 0;
  for var K in APadre.Children do
    Result := Max(Result, TabOrderDe(ADoc, K) + 1);
end;

{ ATexto sin la linea TabOrder PROPIA de ANombre (las de sus hijos se quedan):
  lo que se le pregunta al juez para que el IDE le de la suya - la ultima del
  tabulador de su padre, como al soltarlo en el disenador. Un valor nuestro
  "al final" (32767) lo colocaba la VCL la ultima, pero FMX lo guarda tal
  cual (su TabList rellena hasta ese indice): 32767 escrito y 32768 el
  siguiente, fuera de TTabOrder (D1 del revisor de cierre de la 1.18.2,
  medido con el escritor de los dos marcos). }
function SinSuTabOrder(const ATexto, ANombre: string): string;
var
  Doc: TStyleDoc;
begin
  Result := ATexto;
  Doc := TStyleDoc.DeTexto(ATexto);
  try
    // por EL borrador de una propiedad (DeleteProp: TODAS las veces que esta - el lector se queda
    // con la ultima, y quitar solo esa dejaba otra al juez; B5 del revisor del paisaje de la 1.35)
    var O := ObjetoPorNombre(Doc, ANombre);
    if (O = nil) or not Doc.DeleteProp(O, 'TabOrder') then
      Exit;
    Result := Doc.TextoDe(Doc.Lines);
  finally
    Doc.Free;
  end;
end;

// ALineas con el TabOrder propio de ANombre a AValor: su linea ya esta (la
// cuenta propia que lleva el bloque) y pasa a lo que dijo el juez. Por EL
// escritor de una propiedad (SetProp: en CADA linea si esta mas de una vez, la
// regla de la casa); se cambiaba la ultima y una escrita dos veces a mano
// dejaba la otra con el numero viejo (B5 del revisor del paisaje de la 1.35)
procedure PonSuTabOrder(const F: TFormEnEdicion; var ALineas: TArray<string>; const ANombre: string;
  AValor: Integer);
var
  Doc: TStyleDoc;
  Ini, Fin: Integer;
begin
  Doc := TStyleDoc.DeTexto(F.Doc.TextoDe(ALineas));
  try
    var O := ObjetoPorNombre(Doc, ANombre);
    var Estaba: Boolean;
    if (O <> nil) and Doc.PropLines(O, 'TabOrder', Ini, Fin) and (Ini = Fin) then
    begin
      Doc.SetProp(O, 'TabOrder', IntToStr(AValor), Estaba);
      ALineas := Doc.Lines;
    end;
  finally
    Doc.Free;
  end;
end;

{ Donde va el campo de un componente nuevo: detras del ultimo campo de la
  seccion por defecto (la published de un form, donde los escribe el IDE),
  o detras de la cabecera de la clase si no hay ninguno - siempre delante de
  sus metodos (un campo detras de un metodo no compila, E2169). }
procedure SitioDelCampo(AClase: TTipoPas; const ALineas: TArray<string>;
  out ADetras: Integer; out ASangria: string);
begin
  ADetras := AClase.Linea;
  ASangria := LeadingWhite(ALineas[AClase.Linea]) + '  ';
  var Ultimo := -1;
  for var C in AClase.Campos do
    if (C.Visibilidad = vpDefecto) and not C.DeClase and (C.LineaFin > Ultimo) then
    begin
      Ultimo := C.LineaFin;
      ADetras := C.LineaFin;
      ASangria := LeadingWhite(ALineas[C.LineaIni]);
    end;
end;

// (si una unidad ya esta en un uses lo dice EL juez de dcc,
// Lsp.ProjectUnits.TResolutorDeUnidades: lo usa tambien check-binding, V79)


function BloqueNumerado(const ALineas: TArray<string>; AIni, AFin: Integer): TArray<string>;
begin
  Result := [];
  for var I := AIni to AFin do
    Result := Result + [CitaDeLinea(I + 1, ALineas[I])];
end;

procedure PonLista(AObj: TJSONObject; const AClave: string; const AValores: TArray<string>);
var
  A: TJSONArray;
begin
  if Length(AValores) = 0 then
    Exit;
  A := TJSONArray.Create;
  for var V in AValores do
    A.Add(V);
  AObj.AddPair(AClave, A);
end;

// lo que el lint y el binding dicen del form YA escrito: los avisos que da
// delphi_edit tras escribir un designer
function AvisosDespues(const F: TFormEnEdicion; const ATexto: string): TArray<string>; forward;

{ ...y puestos en la respuesta de un escritor del disenador (la clave 'lint'): la misma linea
  estaba en nueve sitios y el renombrado la olvido (B1 del revisor del paisaje de la 1.35) }
procedure PonAvisosDespues(ARet: TJSONObject; const F: TFormEnEdicion; const ATexto: string);
begin
  PonLista(ARet, 'lint', AvisosDespues(F, ATexto));
end;

function AvisosDespues(const F: TFormEnEdicion; const ATexto: string): TArray<string>;
begin
  // EL lint de un form (Lsp.JuicioDeForms.LintDeForm), sin esperar a una tabla; el
  // parser del IDE lo primero, con o sin tabla (8.10 de la 1.18.0)
  var L := LintDeForm(F.Dfm, ATexto, F.Doc.Encoding, True, 0, False, F.TextoAntes);
  Result := L.Propiedades + L.Enlace;
  if L.Parser <> '' then
    Result := [L.Parser] + Result;
  if L.Falta.Razon <> '' then
    Result := Result + [MsgFmt(SN_DESIGNER_LINT_SIN_TABLA_FMT, [L.Falta.Razon])];
  // ...y de cuando es la tabla que los juzgo, si es la de antes (DSGN-205)
  // (solo con un aviso suyo: aqui no salen las clases que la tabla no tiene, DSGN-058,
  // y la nota sola no diria de que; esas piden la tabla igual, en LintDeForm)
  if (L.TablaAnterior <> '') and (Length(L.Propiedades) + Length(L.Enlace) > 0) then
    Result := Result + [L.TablaAnterior];
  // un StyleLookup que ningun estilo que el form ve define (V75 de la 1.23.1)
  Result := Result + L.Lookups + L.Literales;
end;

// el form y su unidad, todo o nada
function EscribeFormYUnidad(const F: TFormEnEdicion; const ADfm, APas: string;
  AConPas: Boolean): string;
var
  Dfm, DfmEnc, Pas, PasEnc, TxtDfm, TxtPas: string;
  ConPas: Boolean;
  Rutas: TArray<string>;
begin
  Dfm := F.Dfm;
  DfmEnc := F.Doc.Encoding;
  Pas := F.Pas;
  PasEnc := F.PasEnc;
  TxtDfm := ADfm;
  TxtPas := APas;
  ConPas := AConPas;
  // el form, solo si el parser del IDE lo lee: la pregunta de Guarda (9.B)
  Result := F.Doc.JuicioDelParser(ADfm);
  if Result <> '' then
    Exit;
  Rutas := [Dfm];
  if ConPas then
    Rutas := Rutas + [Pas];
  Result := FicherosTodoONada(Rutas,
    function: string
    begin
      PatchSaveText(Dfm, TxtDfm, DfmEnc);
      if ConPas then
        PatchSaveText(Pas, TxtPas, PasEnc);
      Result := '';
    end);
end;

{ Si la linea AProp = AValor de AComp, que el juez de ANoAplicado no escribe, se
  conserva del fichero: su ayudante no pudo aplicarla - el metodo de un evento (alli
  no hay codigo), una referencia que no resolvio (la de otro modulo, la de un
  sustituto) -, o su lector se la salto de ESE componente de ESTE form (ADfm: el
  Edit1 de un frame en linea se llama igual, C9 de la 1.28). El IDE la guarda y su
  juez no la ve (1.22.1). Lo dice el cargador, no una regla nuestra de que es un
  evento. EL juicio del componente del gesto (ConLasPropiedadesDelIde) y de los
  otros que el gesto toca (LoQueHizoEnOtros: K13 de la 1.32.0 le quitaba su
  OnChange a un vecino realineado, medido el 7-dic-2026) }
function LaConservaDelFichero(const ANoAplicado: TNoAplicadoPorElJuez; const ADfm, AComp, AProp,
  AValor: string; const ALineas: TArray<string> = nil): Boolean;
begin
  for var V in ANoAplicado.Valores do
    if SameText(V, AValor) then
      Exit(True);
  // ...o una linea de DENTRO de su valor (ALineas: las de la propiedad en el fichero),
  // si es un bloque: el evento de un item de una coleccion (el OnClick de un item de un
  // TButtonGroup) tampoco lo aplica su cargador, y su escritor escribia el item sin el
  // (B3 del revisor de la 1.32.0). Por EL lector de una linea de propiedad, con su regex
  // compilada una vez por bloque, y solo si hay bloque (Z3b#2 de la 1.35)
  if Length(ANoAplicado.Valores) > 0 then
  begin
    var RProp: TRegEx;
    if Length(ALineas) > 1 then
      RProp := RegexDeLineaDePropiedad;
    for var I := 1 to High(ALineas) do
    begin
      var P, Vi: string;
      if LineaDePropiedadCon(RProp, ALineas[I], P, Vi) then
        for var V in ANoAplicado.Valores do
          if SameText(V, Vi.Trim) then
            Exit(True);
    end;
  end;
  for var Ig in ANoAplicado.Ignoradas do
    if LeidoEnElForm(Ig.Fichero, ADfm) and MismoIdentificador(Ig.Componente, AComp) and
       (MismoIdentificador(Ig.Propiedad, AProp) or MismoIdentificador(Ig.Propiedad, PrimerTrozo(AProp, ['.'])) or
        // ...o la coleccion entera de un item: se salto Actions y lo puesto es Actions[1].PathInfo
        EsDeLaColeccion(AProp, Ig.Propiedad)) then
      Exit(True);
  Result := False;
end;


// el sitio de AProp en el orden de su escritor (ORDER=); MaxInt si no esta (la
// escribe DefineProperties, detras de las publicadas). La de la mezcla con el
// escritor y la del aplanado (P5 de la 1.32.0): estaba anidada en la primera
function EnElOrden(const AOrden: TArray<string>; const AProp: string): Integer;
begin
  for var I := 0 to High(AOrden) do
    // (la de arriba de AProp, Size de Size.Width: PrimerTrozo, el de toda la unidad;
    // aqui habia una gemela, C8 del revisor de la 1.32.0)
    if SameText(AOrden[I], PrimerTrozo(AProp, ['.'])) then
      Exit(I);
  Result := MaxInt;
end;

type
  { Los ultimos MAX_LEIDOS leidos de un texto, por ese texto; el que se usa, el ultimo; al llenarse se va el que
    lleva mas sin usarse. Una llamada tiene vivos a la vez tres como mucho (su form, el de antes del gesto, el del
    juez), los ultimos usados: el que se va nunca es uno de ellos. }
  TUltimosLeidos<T: class> = class
  private const
    MAX_LEIDOS = 6;
  private
    FTextos: TArray<string>;
    FLeidos: TArray<T>;
    FLee: TFunc<string, T>;
  public
    constructor Create(const ALee: TFunc<string, T>);
    destructor Destroy; override;
    function Dame(const ATexto: string): T;
  end;

  { EL de ILeidosDelForm }
  TLeidosDelForm = class(TInterfacedObject, ILeidosDelForm)
  private
    FDocs: TUltimosLeidos<TStyleDoc>;
    FUnidades: TUltimosLeidos<TUnidadPas>;
  public
    constructor Create;
    destructor Destroy; override;
    function Doc(const ATexto: string): TStyleDoc;
    function Pas(const ATexto: string): TUnidadPas;
  end;

constructor TUltimosLeidos<T>.Create(const ALee: TFunc<string, T>);
begin
  inherited Create;
  FLee := ALee;
end;

destructor TUltimosLeidos<T>.Destroy;
begin
  for var L in FLeidos do
    L.Free;
  inherited;
end;

function TUltimosLeidos<T>.Dame(const ATexto: string): T;
begin
  for var I := High(FTextos) downto 0 do
    if FTextos[I] = ATexto then
    begin
      Result := FLeidos[I];
      // al final, el ultimo usado
      Delete(FTextos, I, 1);
      Delete(FLeidos, I, 1);
      FTextos := FTextos + [ATexto];
      FLeidos := FLeidos + [Result];
      Exit;
    end;
  Result := FLee(ATexto);
  if Length(FLeidos) >= MAX_LEIDOS then
  begin
    FLeidos[0].Free;
    Delete(FTextos, 0, 1);
    Delete(FLeidos, 0, 1);
  end;
  FTextos := FTextos + [ATexto];
  FLeidos := FLeidos + [Result];
end;

constructor TLeidosDelForm.Create;
begin
  inherited Create;
  FDocs := TUltimosLeidos<TStyleDoc>.Create(
    function(ATexto: string): TStyleDoc
    begin
      Result := TStyleDoc.DeTexto(ATexto);
    end);
  FUnidades := TUltimosLeidos<TUnidadPas>.Create(
    function(ATexto: string): TUnidadPas
    begin
      Result := LeeFuentePascal(ATexto);
    end);
end;

destructor TLeidosDelForm.Destroy;
begin
  FDocs.Free;
  FUnidades.Free;
  inherited;
end;

function TLeidosDelForm.Doc(const ATexto: string): TStyleDoc;
begin
  Result := FDocs.Dame(ATexto);
end;

function TLeidosDelForm.Pas(const ATexto: string): TUnidadPas;
begin
  Result := FUnidades.Dame(ATexto);
end;

{ El documento de ATexto PARA LEER: de los ya leidos de esta escritura (F.Leidos, W27 de la
  1.35) si los lleva, que se quedan alli; si no, uno nuevo. APropio: lo libera quien llama. }
function DocLeido(const F: TFormEnEdicion; const ATexto: string; out APropio: Boolean): TStyleDoc;
begin
  APropio := F.Leidos = nil;
  if APropio then
    Result := TStyleDoc.DeTexto(ATexto)
  else
    Result := F.Leidos.Doc(ATexto);
end;

{ ...y la unidad de ATexto PARA LEER, igual. }
function PasLeido(const F: TFormEnEdicion; const ATexto: string; out APropio: Boolean): TUnidadPas;
begin
  APropio := F.Leidos = nil;
  if APropio then
    Result := LeeFuentePascal(ATexto)
  else
    Result := F.Leidos.Pas(ATexto);
end;

{ Lo que se le dice al juez de uno nuevo al que APuestas (los nombres de lo que puso el agente) no
  da sitio en X o en Y (Lsp.FormRender.SinSitioPedido; las del sitio, PropsDeSitio de los dos
  marcos y la Position entera de FMX): alineado a ese lado, va detras de los que ya hay (1.38) }
function SinSitioEn(const ANuevo: string; const APuestas: TArray<string>): string;
begin
  var EnX := True;
  var EnY := True;
  for var P in APuestas do
  begin
    if MatchText(P, [PropsDeSitio(False).X, PropsDeSitio(True).X, PrimerTrozo(PropsDeSitio(True).X, ['.'])]) then
      EnX := False;
    if MatchText(P, [PropsDeSitio(False).Y, PropsDeSitio(True).Y, PrimerTrozo(PropsDeSitio(True).Y, ['.'])]) then
      EnY := False;
  end;
  Result := SinSitioPedido(ANuevo, EnX, EnY);
end;

{ ALineas con el SITIO de ANombre, un frame recien soltado, donde lo dejo el juez del orden (F.EscritoDelSoltado: el
  form como lo escribe el IDE con el ya soltado), en el eje en que el agente no le dio sitio (APuestas: lo que puso).
  Su bloque se escribia con el sitio de recien puesto, 10,10, y tres frames alineados arriba salian al reves: al
  cargar el form, cada marco los ordena por su posicion (revisor de la 1.38; la 1.37, igual). El de un control sale
  de su juez de propiedades, que a un frame no lo juzga }
procedure PonSuSitioDelJuez(const F: TFormEnEdicion; var ALineas: TArray<string>; const ANombre: string;
  const APuestas: TArray<string>);
var
  Doc, DocE: TStyleDoc;
begin
  if Length(F.EscritoDelSoltado.Lineas) = 0 then
    Exit;
  Doc := TStyleDoc.DeTexto(F.Doc.TextoDe(ALineas));
  DocE := TStyleDoc.DeTexto(string.Join(#13#10, F.EscritoDelSoltado.Lineas));
  try
    var O := ObjetoPorNombre(Doc, ANombre);
    var OE := ObjetoPorNombre(DocE, ANombre);
    if (O = nil) or (OE = nil) then
      Exit;
    for var Prop in [PropsDeSitio(F.EsFmx).X, PropsDeSitio(F.EsFmx).Y] do
    begin
      // (la puso el agente, ella o su Position entera)
      if MatchText(Prop, APuestas) or MatchText(PrimerTrozo(Prop, ['.']), APuestas) then
        Continue;
      var Hay, Estaba: Boolean;
      var Valor := DocE.ValorDe(OE, Prop, Hay);
      if Hay then
        Doc.SetProp(O, Prop, Valor, Estaba);
    end;
    ALineas := Doc.Lines;
  finally
    DocE.Free;
    Doc.Free;
  end;
end;

{ ALineas -un form con el bloque de ANomObj ya compuesto- con las propiedades
  de ANomObj como las guarda el escritor del IDE (1.22.1, David: "el juez da
  tambien el orden"). Se le pregunta a el (PropiedadesComoLasEscribeElIde: lo
  que escribe TWriter y, de ANomObj, el orden de sus propiedades) y sus lineas
  sustituyen a las nuestras: el tamano que da el constructor, Size.Height y
  Size.PlatformDefault junto a un Size.Width, las Font.* y ParentFont junto a
  un Font.Style, cada una en su sitio (medido con el renderizador en
  --writeback). Lo nuestro que el no puede dar se queda, en su sitio de ese
  orden, y lo dice SU cargador: lo que leyo y no pudo aplicar (UNAPPLIED=: el
  metodo de un evento, que alli no hay codigo; una referencia que no resolvio,
  la de otro modulo) y lo que su lector se salto (IGNORED=). Ninguna regla
  propia de que es un evento o una referencia (David, 22-oct-2026: "hay que
  buscar al juez"). Lo demas nuestro que no escribe es el valor
  que ya da la clase: va en ANoGuarda (DSGN-165) y no se escribe, como no lo
  guardaria el IDE; y la que el escribe con OTRO valor (un Align que la
  coloca, un Date sin la hora, el nombre de un color), en AOtras con el suyo
  (DSGN-166). Sin juez -lo heredado o de un frame en linea (el IDE
  guarda la diferencia con su ancestro), sin respuesta, leido sin un
  ancestro, con su clase sustituida, sin el orden-, ALineas tal cual y ANota
  (DSGN-164) dice por que; la raiz, tal cual y sin nota, salvo lo PUESTO que su
  escritor no guarda (QuitaLoQueLaRaizNoGuarda, 1.33). Lo que
  puso el agente (APuestas) es lo ULTIMO que lee el cargador, como el IDE, que
  pone el valor en el componente ya cargado; y una propiedad que su clase
  declara stored False (UNSTORED=: en FMX, Width y Height van en Size) va en
  AOtras con EnOtras y lo que el escritor escribe por ella (DSGN-167), no en
  ANoGuarda (completo de Opus de la 1.22.1). ANuevo: ANomObj lo acaba de crear
  su constructor (insert): en un .dfm a otro PPI que 96, su tamano y sus margenes
  escalados al del fichero, como los deja el disenador al soltarlo (A16).
  ASoltado: el que se acaba de soltar (insert, si tiene TabOrder - el del agente va
  como lo puesto, tras soltarlo: K11 de la 1.32.0 -, o uno no
  visual, cuya creacion avisa al form: el Menu de un TMainMenu, 1.32.0): el
  juez lo suelta como el disenador y F.EscritoConLoPuesto es el form entero como
  lo deja el insert, el CON de LoQueHizoEnOtros (1.32). AUnidad: la unidad como
  quedara ('' = la del disco), la que lee el juez del orden: en una tanda, un frame
  del proyecto de un item anterior solo lo nombra el uses de la propuesta y, sin
  ella, este juez no cargaba el form (revisor del paisaje de la 1.31.1).
  APreguntaEditores: ademas, lo que piden los editores de seleccion de su clase
  y lo demas que dice del soltado (F.DelSoltado): solo insert, que es quien suelta (1.32.0).
  ATanda: un componente de una tanda juzgada en UNA carga (F2 de la 1.35): con Componer,
  deja en ella lo que se le daria al juez y no le pregunta (ALineas tal cual); sin el, usa
  su Juicio, el de toda la tanda, y de el lo de ESTE componente (su orden, sus stored
  False, lo suyo por codigo), en vez de preguntar. }
function ConLasPropiedadesDelIde(var F: TFormEnEdicion; const ALineas: TArray<string>;
  const ANomObj: string; const APuestas: TArray<string>; out ANota: string;
  out ANoGuarda: TArray<string>; out AOtras: TArray<TGuardadaComo>;
  ANuevo: Boolean = False; const ASoltado: string = ''; const AUnidad: string = '';
  APreguntaEditores: Boolean = False; ATanda: PJuicioDeLaTanda = nil): TArray<string>;
var
  // las de una linea que no van sueltas (Componente.Prop): las que el ayudante no pudo poner
  // sobre el form cargado, un evento o una referencia a otro modulo (NoPuestas; LC1 de la 1.38)
  EnElTexto: TArray<string>;

  // el valor de AProp en el nivel propio de AObj, por EL lector de ADoc: de
  // un literal, su texto (cada escritor parte una cadena larga por su sitio)
  function ValorComparable(ADoc: TStyleDoc; AObj: TStyleObj; const AProp: string): string;
  var
    Hay: Boolean;
  begin
    Result := ADoc.LiteralDe(AObj, AProp);
    if Result = '' then
      Result := ADoc.ValorDe(AObj, AProp, Hay);
  end;


  // ALineas sin sus blancos y ordenadas, para buscar en ellas (EstaLaLinea). Se comparaba cada linea
  // del escritor con todas las nuestras, recortando las dos cada vez: un set en un form con una imagen
  // de 1 MB eran 22 s, y con una de 2,5 se negaba por tiempo (DSGN-185; medido el 30-dic-2026)
  function ParaBuscar(const ALineasDe: TArray<string>): TArray<string>;
  begin
    SetLength(Result, Length(ALineasDe));
    for var I := 0 to High(ALineasDe) do
      Result[I] := ALineasDe[I].Trim;
    TArray.Sort<string>(Result);
  end;

  function EstaLaLinea(const AEnOrden: TArray<string>; const ALinea: string): Boolean;
  var
    I: NativeInt;
  begin
    Result := TArray.BinarySearch<string>(AEnOrden, ALinea.Trim, I);
  end;

  // las lineas ADesde..AHasta de ADoc son las de ARangos, o en blanco (esas
  // las quita el IDE al guardar)
  function SoloPropiedades(ADoc: TStyleDoc; const ARangos: TArray<TRangoDeLineas>;
    ADesde, AHasta: Integer): Boolean;
  begin
    for var I := ADesde to AHasta do
    begin
      var Dentro := False;
      for var Rg in ARangos do
        if (I >= Rg.Ini) and (I <= Rg.Fin) then
          Dentro := True;
      if not Dentro and (ADoc.Lines[I].Trim <> '') then
        Exit(False);
    end;
    Result := True;
  end;

  // ALineas con las propiedades de APuestas al final del bloque de AObj, en su
  // orden; nil si no hay que mover nada o el bloque no es solo propiedades
  function LoPuestoAlFinal(ADoc: TStyleDoc; AObj: TStyleObj): TArray<string>;
  var
    De, A: Integer;
    Antes, Puestas: TArray<string>;
  begin
    Result := nil;
    if Length(APuestas) = 0 then
      Exit;
    var Rangos := ADoc.Propiedades(AObj, De, A);
    if not SoloPropiedades(ADoc, Rangos, De, A) then
      Exit;
    Antes := [];
    Puestas := [];
    for var Rg in Rangos do
      if MatchText(Rg.Prop, APuestas) then
        Puestas := Puestas + Copy(ALineas, Rg.Ini, Rg.Fin - Rg.Ini + 1)
      else
        Antes := Antes + Copy(ALineas, Rg.Ini, Rg.Fin - Rg.Ini + 1);
    if Length(Puestas) = 0 then
      Exit;
    Result := Copy(ALineas, 0, De) + Antes + Puestas + Copy(ALineas, A + 1, MaxInt);
  end;

  // lo puesto que va al objeto YA CARGADO (--set, Lsp.FormRender.JuezDelIde),
  // como lo pone el Inspector del IDE: leido con el form, su componente estaba
  // en csReading y su clase no hacia lo suyo - FMX no sacaba de StyledSettings
  // el color o el tamano puesto, y el estilo lo tapaba (B2 de la 1.28, medido en
  // TTextSettingsInfo.DoTextChanged). ASueltas: Componente.Propiedad=Valor de las
  // de UNA linea con un valor que no es una cadena ni un bloque (los conjuntos,
  // los numeros, los identificadores: lo que el ayudante pone por RTTI) y que
  // viaja en la orden; el resultado, el texto SIN sus lineas ('' si no hay).
  // Lo demas se sigue leyendo con el form
  function AlObjetoCargado(ADoc: TStyleDoc; AObj: TStyleObj; out ASueltas: TArray<string>): string;
  var
    De, A: Integer;
    Fuera: TArray<Integer>;
    Lineas, Sueltas, DeProp: TArray<string>;
  begin
    Result := '';
    ASueltas := [];
    Fuera := [];
    Sueltas := [];
    DeProp := [];
    var IdC := '';
    if (F.Tabla = nil) or not F.Tabla.ClaseDeNombre(AObj.ClassName_, IdC) then
      IdC := '';
    for var Rg in ADoc.Propiedades(AObj, De, A) do
    begin
      if (Rg.Ini <> Rg.Fin) or not MatchText(Rg.Prop, APuestas) then
        Continue;
      if MatchText(ANomObj + '.' + Rg.Prop, EnElTexto) then
        Continue;
      // lo que su clase guarda por codigo sin publicarlo (el Left/Top de uno no visual:
      // su DesignInfo) no se pone por RTTI: se queda en el texto y lo lee su lector. Suelto
      // fallaba, el juicio se repetia con todo en el texto y el no visual no se rehacia
      // (revisor de la 1.32.0)
      // (publicada: su primer tramo, la clave de la tabla; con la ruta entera, Font.Size de
      // una clase con un D de Font.Size no contaba y dejaba de ir por --set: cuarto revisor)
      if (IdC <> '') and F.Tabla.DefinidaPorCodigo(IdC, Rg.Prop) and
         not Publica(F.Tabla, IdC, PrimerTrozo(Rg.Prop, ['.'])) then
        Continue;
      var Hay: Boolean;
      var Valor := ADoc.ValorDe(AObj, Rg.Prop, Hay).Trim;
      // un bloque o una cadena no es un valor suelto: por sus jueces (EsValorDeBloque,
      // EsLiteralDeForm), no por el primer caracter (C1-3 del revisor de la 1.28)
      if not Hay or (Valor = '') or EsValorDeBloque(Valor) or EsLiteralDeForm(Valor) then
        Continue;
      var Puesta := PuestaDeRuta(ANomObj + '.' + Rg.Prop, Valor); // EL compositor (DH7)
      if not ValorDeLaCasaLlega(Puesta) then
        Continue;
      Sueltas := Sueltas + [Puesta];
      DeProp := DeProp + [Rg.Prop];
      Fuera := Fuera + [Rg.Ini];
    end;
    // ...en el orden en que las pidio el agente (APuestas), no en el de las lineas: el
    // Inspector las pone una tras otra, y la clase hace lo suyo con cada una. Una nueva va
    // detras de la cabecera, delante de las que habia, y Align=None;Position.X=296 llegaba
    // al juez al reves: la X con el control aun alineado a la izquierda, que la devolvia a
    // 0, y "notStored" (informe de campo del 15-dic-2026; medido en el ayudante, la X se
    // escribe en el orden pedido y no en el otro)
    for var P in APuestas do
      for var K := 0 to High(DeProp) do
        if SameText(DeProp[K], P) then
        begin
          ASueltas := ASueltas + [Sueltas[K]];
          DeProp[K] := ''; // una vez: la misma propiedad pedida dos veces es una linea
        end;
    if Length(ASueltas) = 0 then
      Exit;
    // ...y en su linea, la que el form TENIA (1.31): el Inspector cambia el valor
    // de un componente cargado CON el suyo de antes, no con el de su clase. Sin
    // ella se cargaba con el de la clase, y lo que depende del valor viejo salia
    // mal: un hijo anclado de un TPanel VCL de 300 a 400 crecia 215 (de los 185
    // de un TPanel nuevo), no 100 (medido el 3-dic-2026; en FMX no se veia: Width
    // se guarda en Size.Width, que se quedaba). Una que no tenia, sin linea: el
    // de su clase ES el de antes
    var Vuelven: TArray<TArray<string>>;
    SetLength(Vuelven, Length(Fuera));
    // el mismo en cada entrada de una tanda: leido una vez (DocLeido, W27)
    var PropioAntes: Boolean;
    var DocAntes := DocLeido(F, IfThen(F.AntesDelGesto <> '', F.AntesDelGesto, F.TextoAntes), PropioAntes);
    try
      var OA := ObjetoPorNombre(DocAntes, ANomObj);
      for var K := 0 to High(Fuera) do
      begin
        var I0, I1: Integer;
        var Prop := '';
        for var Rg in ADoc.Propiedades(AObj, De, A) do
          if Rg.Ini = Fuera[K] then
            Prop := Rg.Prop;
        if (OA <> nil) and (Prop <> '') and DocAntes.PropLines(OA, Prop, I0, I1) then
        begin
          Vuelven[K] := Resangradas(DocAntes.Lines, I0, I1, DocAntes.Lines[I0], ADoc.Lines[Fuera[K]]);
        end;
      end;
    finally
      if PropioAntes then
        DocAntes.Free;
    end;
    Lineas := [];
    for var I := 0 to High(ADoc.Lines) do
    begin
      var Sale := -1;
      for var K := 0 to High(Fuera) do
        if Fuera[K] = I then
          Sale := K;
      if Sale < 0 then
        Lineas := Lineas + [ADoc.Lines[I]]
      else
        Lineas := Lineas + Vuelven[Sale];
    end;
    Result := F.Doc.TextoDe(Lineas);
  end;

  // por que el juicio AJ no vale para las lineas de AObj, de ADoc ('' si vale). EL de un hijo y
  // el de la raiz, el CON y el SIN: contesto entero; con SU clase; y sin un salto sin dueno, que
  // podria ser de AObj: su linea se daria por no guardada y se perderia. La raiz tenia el suyo,
  // que callaba y que ademas no valia si la clase de CUALQUIER hijo no estaba instalada: 12 de los
  // 138 forms VCL de los ejemplos contestaban ok a un set Width que no hacia nada (1.38)
  function PorQueNoVale(const AJ: TRespuestaRender; ADoc: TStyleDoc; AObj: TStyleObj): string;
  begin
    Result := '';
    if AJ.Fallo <> '' then
      Exit(MsgFmt(SF_DESIGNER_IDE_SIN_RESPUESTA_FMT, [MsgCuerpo(AJ.Fallo)]));
    if Length(AJ.SinLeer) > 0 then
      Exit(MsgFmt(SF_DESIGNER_IDE_SIN_ANCESTRO_FMT, [string.Join(', ', AJ.SinLeer)]));
    // la clase de la raiz es la del proyecto, y leerla en la de su marco es lo de siempre; una
    // que no es de nadie en el form es una base suya, solo de codigo, que puede redeclarar un
    // default (D5 de la revision 3 de la 1.35)
    for var S in AJ.Sustituidas do
    begin
      var Suya := False; // de AObj, y no de otro componente
      if AObj.Parent <> nil then
        Suya := MismoIdentificador(S, AObj.ClassName_)
      else
      begin
        Suya := True;
        for var X in ObjetosEnPreorden(ADoc) do
          if MismoIdentificador(S, X.ClassName_) then
            Suya := False;
      end;
      if Suya then
        Exit(MsgFmt(SF_DESIGNER_IDE_SUSTITUIDA_FMT, [S]));
    end;
    for var Ig in AJ.Ignoradas do
      if Ig.Componente = '' then
        Exit(MsgFmt(SF_DESIGNER_IDE_SALTO_SIN_DUENO_FMT, [Ig.Texto]));
  end;

  // LA RAIZ (el form mismo) no pasa por el juicio de un componente - su bloque entero
  // como lo escribe el IDE -: su clase es la del proyecto, que el ayudante sustituye por
  // su ancestro, y sus lineas son las mas tocadas (Caption, el tamano). Se le pregunta
  // solo lo de lo PUESTO (APuestas): si su escritor lo guarda. Lo que no guarda - el
  // valor que la clase ya da - se quita y va en ANoGuarda (DSGN-165), como en un hijo; el
  // resto del bloque no se toca. La que guarda por OTRA (el Width de un form, en su
  // ClientWidth), esa otra, con su valor, y va en AOtras (DSGN-167, storedIn): lo que el
  // escritor escribe distinto con y sin lo puesto. Se quedaba el Width = 800 delante de
  // un ClientWidth = 620, que es el que gana al cargar: "ok" y el form igual (1.38, lo
  // destapo una bateria que miraba la respuesta y no el fichero).
  // Lo que su lector se salto (de la clase del proyecto, que el
  // ancestro no publica): tal cual. Sin un juicio que valga, tambien, y AMotivo dice por que.
  // delphi_report de un proyecto FMX (7-dic-2026): set Quality=SystemDefault la dejaba escrita.
  function QuitaLoQueLaRaizNoGuarda(ADoc: TStyleDoc; AObj: TStyleObj; out AMotivo: string): TArray<string>;
  var
    RR: TRespuestaRender;
    DocR: TStyleDoc;
    Quitada: TArray<Boolean>; // por linea de ALineas: la de lo puesto que no se guarda
    Quitadas: Integer;
    De, A, DeR, AR: Integer;
    PorOtra: TArray<string>;      // las lineas que el escritor guarda en su lugar
    EnSuSitio: TArray<TArray<string>>; // por linea de ALineas: lo que va ahi en vez de ella
    DondeVan: string;
    DondesVan: TArray<string>;    // ...y todas las propiedades de esas lineas

    // las lineas de AProp en ADe, juntas ('' si no la escribe)
    function DiceDe(ADe: TStyleDoc; const AProp: string): string;
    var
      D0, D1: Integer;
    begin
      Result := '';
      if (ADe.Root <> nil) and ADe.PropLines(ADe.Root, AProp, D0, D1) then
        for var K := D0 to D1 do
          Result := Result + ADe.Lines[K].Trim + #10;
    end;

    // el mismo form SIN el cambio, como lo escribe el escritor del IDE; nil si no vale, y APorQue lo dice
    function SinElCambio(out APorQue: string): TStyleDoc;
    begin
      Result := nil;
      var Antes := (if F.AntesDelGesto <> '' then F.AntesDelGesto else F.TextoAntes);
      var RS := PropiedadesComoLasEscribeElIde(F.Dfm, Antes, F.Doc.Encoding, ANomObj, F.JuzgandoDesde, nil,
        False, '', AUnidad);
      F.LeidoPorElJuez := F.LeidoPorElJuez + RS.Leidos;
      APorQue := PorQueNoVale(RS, ADoc, AObj);
      if APorQue = '' then
        Result := TStyleDoc.DeTexto(string.Join(#13#10, RS.Escrito));
    end;

  begin
    Result := ALineas;
    AMotivo := '';
    // (la de un form HEREDADO, tambien: el ayudante la carga tras sus ancestros. Salia sin juzgar y sin
    // decirlo, y set Width=800 dejaba un Width que pierde contra el ClientWidth del ancestro: "ok" y el
    // form igual; revisor de la 1.38, medido)
    var Heredada := SameText(AObj.Clave, 'inherited');
    if not Heredada and not SameText(AObj.Clave, 'object') then
      Exit;
    // SIN nada puesto es el juicio de ComoLoCargaSinLoPuesto, el SIN de LoQueHizoEnOtros: el
    // form como lo escribe el escritor del IDE, tal cual, y nada que quitar. Salia sin juzgar, el
    // SIN llegaba vacio y lo que el tamano de la raiz hizo en sus anclados no se aplicaba nunca
    // (Z3a#1 de la revision de la 1.35, medido con un diagnostico en el log). Lo pide
    // LoQueHizoEnOtros solo si el CON escribe distinto algun otro
    if Length(APuestas) = 0 then
    begin
      RR := PropiedadesComoLasEscribeElIde(F.Dfm, F.Doc.TextoDe(ALineas), F.Doc.Encoding, ANomObj,
        F.JuzgandoDesde, nil, False, '', AUnidad);
      F.LeidoPorElJuez := F.LeidoPorElJuez + RR.Leidos;
      if PorQueNoVale(RR, ADoc, AObj) = '' then
      begin
        F.EscritoConLoPuesto.Lineas := RR.Escrito;
        F.EscritoConLoPuesto.NoAplicado := NoAplicadoPor(RR);
      end;
      Exit;
    end;
    // lo puesto, como en un hijo: lo ULTIMO que lee el cargador (LoPuestoAlFinal) y lo de
    // UNA linea, sobre el form YA CARGADO (AlObjetoCargado, --set), como lo pone el
    // Inspector. Leido con el form donde se inserto -tras la cabecera- lo de detras lo
    // pisaba, y un ClientWidth escrito gana a un Width leido en cualquier orden (VCL lo
    // aplica en Loaded): set Width=800 salia "no guardado" (D4 de los revisores de la
    // 1.33, medido con la bateria). Si el ayudante no puede ponerlo asi, leido con el form
    var AJuzgar := LoPuestoAlFinal(ADoc, AObj);
    if AJuzgar = nil then
      AJuzgar := ALineas;
    var Sueltas: TArray<string> := [];
    RR := Default(TRespuestaRender);
    var DocJ := TStyleDoc.DeTexto(F.Doc.TextoDe(AJuzgar));
    try
      var OJ := ObjetoPorNombre(DocJ, ANomObj);
      // la que no se deja poner (un evento: alli no hay codigo), SOLO esa leida con el form, como en un hijo
      // (LC1 de la 1.38): con todo en el texto, el ClientWidth del fichero ganaba al Width pedido junto a un
      // OnCreate, y se decia que era el valor de su clase (revisor de la 1.38, medido)
      EnElTexto := nil;
      if OJ <> nil then
        for var Vez := 1 to 2 do
        begin
          var AlJuez := AlObjetoCargado(DocJ, OJ, Sueltas);
          if Length(Sueltas) = 0 then
            Break;
          RR := PropiedadesComoLasEscribeElIde(F.Dfm, AlJuez, F.Doc.Encoding, ANomObj, F.JuzgandoDesde, Sueltas,
            False, '', AUnidad);
          if (RR.Error = '') or (Length(RR.NoPuestas) = 0) then
            Break;
          EnElTexto := RR.NoPuestas;
        end;
    finally
      DocJ.Free;
    end;
    if (Length(Sueltas) = 0) or (RR.Error <> '') then
      RR := PropiedadesComoLasEscribeElIde(F.Dfm, F.Doc.TextoDe(AJuzgar), F.Doc.Encoding, ANomObj,
        F.JuzgandoDesde, nil, False, '', AUnidad);
    // lo que leyo, para mirarlo otra vez antes de escribir (B5 rev6), como todo juicio
    // (D5 de los revisores de la 1.33)
    F.LeidoPorElJuez := F.LeidoPorElJuez + RR.Leidos;
    AMotivo := PorQueNoVale(RR, ADoc, AObj);
    if AMotivo <> '' then
      Exit;
    // el form entero, para lo que el cambio hizo en OTROS (LoQueHizoEnOtros), como el de un hijo:
    // el tamano de la raiz puesto en el form cargado mueve a sus anclados y ensancha a sus
    // alineados, y el escritor del IDE los guarda asi (medido con el ayudante: ClientWidth 900 ->
    // 1000, un akRight de Left 500 a 600 y un alTop de Width 900 a 1000); aqui se quedaban como
    // estaban, porque la raiz no lo apuntaba (Z3a#1 de la revision de la 1.35)
    F.EscritoConLoPuesto.Lineas := RR.Escrito;
    F.EscritoConLoPuesto.NoAplicado := NoAplicadoPor(RR);
    F.EscritoConLoPuesto.Deshechas := RR.Deshechas;
    SetLength(Quitada, Length(ALineas));
    Quitadas := 0;
    DocR := TStyleDoc.DeTexto(string.Join(#13#10, RR.Escrito));
    var DocS: TStyleDoc := nil; // SinElCambio, si hace falta
    try
      if DocR.Root = nil then
        Exit;
      var Suyas := DocR.Propiedades(DocR.Root, DeR, AR);
      var Nuestras := ADoc.Propiedades(AObj, De, A);
      for var P in APuestas do
      begin
        // (por el lector de las lineas de una propiedad, que entra en los items: comparada con los
        // nombres del nivel propio, Actions[1].PathInfo no la escribia nunca nadie)
        var I0, I1: Integer;
        if DocR.PropLines(DocR.Root, P, I0, I1) or not ADoc.PropLines(AObj, P, I0, I1) then
          Continue;
        // lo que su cargador no pudo aplicar o su lector se salto (un evento: alli no hay
        // codigo; una referencia de otro modulo) lo guarda el IDE y su juez no lo ve: se
        // conserva, por LA regla de todos los juicios (LaConservaDelFichero). Aqui habia
        // una copia que solo miraba lo saltado: set OnCreate=FormCreate en la raiz se
        // quitaba como "no guardado" (D1 de los revisores de la 1.33)
        var Hay: Boolean;
        if LaConservaDelFichero(NoAplicadoPor(RR), F.Dfm, ANomObj, P, ADoc.ValorDe(AObj, P, Hay),
           Copy(ADoc.Lines, I0, I1 - I0 + 1)) then
          Continue;
        for var K := I0 to I1 do
          if (K >= 0) and (K <= High(Quitada)) then
          begin
            Quitada[K] := True;
            Inc(Quitadas);
          end;
      end;
      if Quitadas = 0 then
        Exit;
      // el ayudante lee un modulo de datos en una form oculta: lo que su escritor dice de la raiz
      // es de esa form (el modulo guarda su Height; ella, un ClientHeight que el no tiene y con el
      // que no carga: 1.38, lo cazo la ultima comprobacion de test_campo_134)
      var Raiz := RaizDeDesigner(F.Dfm);
      if Raiz = rdModulo then
        Exit;
      // en una heredada, lo que no se guarda por ser el valor de la CLASE puede tapar el del ancestro (Color =
      // clBtnFace sobre uno rojo): sin el cambio su escritor escribe esa propiedad, y su linea se queda
      if Heredada then
      begin
        DocS := SinElCambio(AMotivo);
        if (DocS = nil) or (DocS.Root = nil) then
          Exit;
        for var P in APuestas do
        begin
          var I0, I1: Integer;
          if (DiceDe(DocS, P) = '') or not ADoc.PropLines(AObj, P, I0, I1) then
            Continue;
          for var K := I0 to I1 do
            if Quitada[K] then
            begin
              Quitada[K] := False;
              Dec(Quitadas);
            end;
        end;
        if Quitadas = 0 then
          Exit;
      end;
      // lo que el escritor escribe de la raiz y no esta en el nuestro (sin lo que se quita)
      var LasQueQuedan: TArray<string> := nil;
      for var N in Nuestras do
        for var J := N.Ini to N.Fin do
          if not Quitada[J] then
            LasQueQuedan := LasQueQuedan + [ADoc.Lines[J]];
      LasQueQuedan := ParaBuscar(LasQueQuedan);
      var Nuevas: TArray<TRangoDeLineas> := [];
      for var S in Suyas do
      begin
        var Estan := True;
        for var K := S.Ini to S.Fin do
          Estan := Estan and EstaLaLinea(LasQueQuedan, DocR.Lines[K]);
        if not Estan then
          Nuevas := Nuevas + [S];
      end;
      SetLength(EnSuSitio, Length(ALineas));
      if Length(Nuevas) > 0 then
      begin
        // una raiz que no se sabe que es (un TQuickRep) tampoco es la form en la que se lee
        if Raiz = rdDesconocida then
        begin
          AMotivo := MsgFmt(SF_DESIGNER_IDE_SUSTITUIDA_FMT, [AObj.ClassName_]);
          Exit;
        end;
        // las del cambio, contra el mismo form sin el: lo que sale igual es de la carga (el
        // ayudante la carga oculta, y su Top no es el del IDE), y no se toca
        if DocS = nil then
          DocS := SinElCambio(AMotivo);
        if (DocS = nil) or (DocS.Root = nil) then
          Exit;
        for var S in Nuevas do
          if DiceDe(DocR, S.Prop) <> DiceDe(DocS, S.Prop) then
          begin
            // en el sitio de la nuestra; si no la hay, en el de la primera que se quita
            var J0, J1: Integer;
            var En := -1;
            if ADoc.PropLines(AObj, S.Prop, J0, J1) then
            begin
              En := J0;
              for var J := J0 to J1 do
                Quitada[J] := True;
            end
            else
              for var J := High(Quitada) downto 0 do
                if Quitada[J] then
                  En := J;
            EnSuSitio[En] := EnSuSitio[En] + Resangradas(DocR.Lines, S.Ini, S.Fin, DocR.Lines[DocR.Root.StartLine - 1],
              ADoc.Lines[AObj.StartLine - 1]);
            // ...una que tambien se puso, y la cambio otra de la llamada (ClientWidth=700 y
            // despues Width=800): como queda
            if MatchText(S.Prop, APuestas) then
            begin
              var ComoQueda := Default(TGuardadaComo);
              var HayR: Boolean;
              ComoQueda.Prop := S.Prop;
              ComoQueda.Valor := DocR.ValorDe(DocR.Root, S.Prop, HayR);
              AOtras := AOtras + [ComoQueda];
            end;
            for var K := S.Ini to S.Fin do
              PorOtra := PorOtra + [DocR.Lines[K].Trim];
            if DondeVan = '' then
              DondeVan := S.Prop;
            DondesVan := DondesVan + [S.Prop];
          end;
      end;
    finally
      DocR.Free;
      DocS.Free;
    end;
    Result := [];
    for var K := 0 to High(ALineas) do
    begin
      Result := Result + EnSuSitio[K];
      if not Quitada[K] then
        Result := Result + [ALineas[K]];
    end;
    // ...y se dice de cada una, la de un item tambien
    for var P in APuestas do
    begin
      var I0, I1: Integer;
      if not ADoc.PropLines(AObj, P, I0, I1) or not Quitada[I0] then
        Continue;
      var YaDicha := False;
      for var X in AOtras do
        YaDicha := YaDicha or SameText(X.Prop, P);
      if YaDicha then
        Continue;
      // (la que otra de la llamada deshizo no queda en ninguna: DSGN-278 dice por que)
      if (DondeVan = '') or MatchText(ANomObj + '.' + P, RR.Deshechas) then
        ANoGuarda := ANoGuarda + [P]
      else
      begin
        var Otra := Default(TGuardadaComo);
        Otra.Prop := P;
        Otra.EnOtras := True;
        Otra.Donde := DondeVan;
        Otra.Dondes := DondesVan;
        Otra.Valor := string.Join('; ', PorOtra);
        AOtras := AOtras + [Otra];
      end;
    end;
  end;

var
  Doc, DocE: TStyleDoc;
  O, OE: TStyleObj;
  R: TRespuestaRender;
  Nuestras, Suyas: TArray<TRangoDeLineas>;
  Desde, Hasta, DesdeE, HastaE: Integer;
  Bloques: TList<TArray<string>>;
  Puestos: TList<Integer>;
  Motivo: string;
  OrdenSuyo, PorCodigoSuyo, NuncaSuyas: TArray<string>; // los de ANomObj en R (ATanda)
begin
  Result := ALineas;
  ANota := '';
  ANoGuarda := [];
  AOtras := [];
  Motivo := '';
  F.EscritoConLoPuesto := Default(TEscritoPorElJuez);
  // lo del soltado es del juicio que lo pide (insert): otro (set, ComoLoCargaSinLoPuesto)
  // no lo toca
  if APreguntaEditores then
    F.DelSoltado := Default(TDelSoltado);
  var Texto := F.Doc.TextoDe(ALineas);
  // en una tanda, la segunda composicion de cada entrada (AlJuez) lee los MISMOS textos que la
  // primera (EnTexto): leidos una vez (DocLeido, W27). De Doc aqui solo se lee
  var PropioDoc: Boolean;
  Doc := DocLeido(F, Texto, PropioDoc);
  try
    O := ObjetoPorNombre(Doc, ANomObj);
    if O = nil then
      Exit;
    // la raiz: solo lo puesto que su escritor no guarda (ver QuitaLoQueLaRaizNoGuarda)
    if O.Parent = nil then
    begin
      Result := QuitaLoQueLaRaizNoGuarda(Doc, O, Motivo);
      // (se dice como la de un hijo: callaba, y era un ok a algo que podia no hacer nada)
      if Motivo <> '' then
        ANota := MsgFmt(SN_DESIGNER_PROPIEDADES_SIN_JUEZ_FMT, [ANomObj, Motivo]);
      Exit;
    end;
    // lo que puso el agente, lo ULTIMO que lee su cargador: el IDE pone el valor
    // en el componente ya cargado y gana a lo que el fichero decia. Leido
    // arriba, lo de detras lo pisaba: un Width en FMX (stored False, va en Size)
    // con un Size.Width ya escrito se perdia en silencio (completo de Opus de la
    // 1.22.1)
    var Lineas := LoPuestoAlFinal(Doc, O);
    if Lineas <> nil then
    begin
      if PropioDoc then
        Doc.Free;
      Doc := nil;
      Texto := F.Doc.TextoDe(Lineas);
      Doc := DocLeido(F, Texto, PropioDoc);
      O := ObjetoPorNombre(Doc, ANomObj);
      if O = nil then
        Exit;
    end
    else
      Lineas := ALineas;
    if not SameText(O.Clave, 'object') or (InlineQueLoContiene(O) <> nil) then
      Motivo := MsgFmt(SF_DESIGNER_IDE_HEREDADO_FMT, [ANomObj])
    else
    begin
      var Sueltas: TArray<string>;
      EnElTexto := (if ATanda <> nil then ATanda.EnElTexto else nil);
      var AlJuez := AlObjetoCargado(Doc, O, Sueltas);
      // una tanda que se compone: lo de ESTE componente, sin preguntar (F2 de la 1.35)
      if (ATanda <> nil) and ATanda.Componer then
      begin
        ATanda.Texto := Texto;
        ATanda.AlJuez := AlJuez;
        ATanda.Sueltas := Sueltas;
        Exit;
      end;
      // uno no visual se REHACE con su constructor en el juez (--dropped, 1.32.0): lo puesto
      // que viaja en --set va detras sobre el nuevo, y lo que el agente puso y va en el
      // texto (una cadena, un bloque) se lo copia el ayudante del leido (--textprops: su
      // ruta tal cual, si su clase publica su primer tramo). Su Left/Top es su DesignInfo,
      // que pasa con el. Otra cosa que no se copia (algo que su clase guarda por codigo)
      // no se rehace: se perderia y se daria por no guardada. Un control (ANuevo) se
      // suelta siempre: lo suyo es el tabulador
      var IdO := '';
      if (F.Tabla = nil) or not F.Tabla.ClaseDeNombre(O.ClassName_, IdO) then
        IdO := '';
      var LasSueltas: TArray<string> := [];
      for var S in Sueltas do
      begin
        var RutaS, ValorS: string;
        if LeePuestaDeRuta(S, RutaS, ValorS) then
          LasSueltas := LasSueltas + [RutaS.Substring(Length(ANomObj) + 1)];
      end;
      var PorTexto: TArray<string> := [];       // con lo suelto en --set
      var PorTextoTodas: TArray<string> := [];  // todo en el texto (el reintento de abajo)
      var SeRehace := not ANuevo and (IdO <> '');
      if SeRehace then
        for var Rg in Doc.Propiedades(O, Desde, Hasta) do
        begin
          var Arriba := PrimerTrozo(Rg.Prop, ['.']);
          if not Publica(F.Tabla, IdO, Arriba) then
          begin
            if not MatchText(Rg.Prop, ['Left', 'Top']) then
              SeRehace := False;
            Continue;
          end;
          if IndexText(Rg.Prop, PorTextoTodas) < 0 then
            PorTextoTodas := PorTextoTodas + [Rg.Prop];
          if (IndexText(Rg.Prop, LasSueltas) < 0) and (IndexText(Rg.Prop, PorTexto) < 0) then
            PorTexto := PorTexto + [Rg.Prop];
        end;
      var Soltado := (if ANuevo or SeRehace then ASoltado else '');
      if not SeRehace then
      begin
        PorTexto := [];
        PorTextoTodas := [];
      end;
      // el juicio, con las preguntas a sus editores si se piden; si con ellas no contesta
      // (un paquete que no carga, un editor que se cuelga), otra vez sin ellas: se pierden
      // sus unidades, no el bloque como lo guarda el IDE (revisor de la 1.32.0)
      var SinSitio := (if ANuevo then SinSitioEn(ANomObj, APuestas) else '');
      var Pregunta := APreguntaEditores;
      if APreguntaEditores then
        F.DelSoltado.SePregunto := True;
      // ...y una tanda ya juzgada: su juicio, el de todos (lo que leyo lo apunta quien pregunto)
      if ATanda <> nil then
        R := ATanda.Juicio
      else
      for var Vez := 1 to (if APreguntaEditores then 2 else 1) do
      begin
        if Length(Sueltas) > 0 then
        begin
          R := PropiedadesComoLasEscribeElIde(F.Dfm, AlJuez, F.Doc.Encoding, ANomObj, F.JuzgandoDesde, Sueltas,
            ANuevo, Soltado, AUnidad, Pregunta, PorTexto, nil, SinSitio);
          // una que su ayudante no pudo poner sobre el objeto cargado (un evento, una
          // referencia de otro modulo): SOLO esas, leidas con el form, y las demas como antes
          // (LC1 de la 1.38: con todo en el texto, el TabOrder pedido perdia contra el soltado y
          // los Anchors contra el Align)
          if (R.Error <> '') and (Length(R.NoPuestas) > 0) then
          begin
            EnElTexto := R.NoPuestas;
            var LasDemas: TArray<string>;
            var SinEsas := AlObjetoCargado(Doc, O, LasDemas);
            if SinEsas = '' then
              SinEsas := Texto;
            var ConEsas := PorTexto;
            if SeRehace then
              for var N in R.NoPuestas do
                ConEsas := ConEsas + [N.Substring(Length(ANomObj) + 1)];
            R := PropiedadesComoLasEscribeElIde(F.Dfm, SinEsas, F.Doc.Encoding, ANomObj, F.JuzgandoDesde, LasDemas,
              ANuevo, Soltado, AUnidad, Pregunta, ConEsas, nil, SinSitio);
          end;
          // ...y si aun asi no, el juicio de siempre, todo leido con el form. Sin
          // tiempo, JuezDelIde contesta sin lanzar nada
          if R.Error <> '' then
            // (aqui lo puesto viaja en el texto y se leeria antes del escalado: escalado
            // con el, un Width del agente saldria x1,25; sin --new, el tamano a 96; uno no
            // visual rehecho se lleva del leido TODO lo puesto, que va en el texto)
            R := PropiedadesComoLasEscribeElIde(F.Dfm, Texto, F.Doc.Encoding, ANomObj, F.JuzgandoDesde, nil,
              ANuevo and (Length(APuestas) = 0), Soltado, AUnidad, Pregunta, PorTextoTodas, nil, SinSitio);
        end
        else
          R := PropiedadesComoLasEscribeElIde(F.Dfm, Texto, F.Doc.Encoding, ANomObj, F.JuzgandoDesde, nil,
            ANuevo, Soltado, AUnidad, Pregunta, PorTextoTodas, nil, SinSitio);
        // lo que leyo, para mirarlo otra vez antes de escribir (B5 rev6)
        F.LeidoPorElJuez := F.LeidoPorElJuez + R.Leidos;
        if (R.Fallo = '') or not Pregunta then
          Break;
        Pregunta := False;
      end;
      // lo que dice del soltado (insert): sus editores, si vive dentro de otro, si conocio
      // su clase; siempre que contesto, aunque lo de sus propiedades no valga por otro
      // motivo (revisor de la 1.32.0: se tiraba, y la nota decia que no contesto)
      if APreguntaEditores and (R.Fallo = '') then
      begin
        F.DelSoltado.EditoresPreguntados := Pregunta;
        F.DelSoltado.SinEscribir := False;
        F.DelSoltado.SaltoSinDueno := Default(TIgnorada);
        F.DelSoltado.UnidadesQuePide := R.UnidadesQuePide;
        F.DelSoltado.EditoresSinPreguntar := R.EditoresSinPreguntar;
        F.DelSoltado.ViveDentro := R.ViveDentro;
        F.DelSoltado.SuPadre := R.SuPadre;
        F.DelSoltado.ConocioLaClase := Length(R.Orden) > 0;
        // ...en el juicio de una tanda, lo de ESTE (InsertaJuntos: todos controles, 1.38)
        if ATanda <> nil then
        begin
          F.DelSoltado.UnidadesQuePide := DelComponente(R.UnidadesQuePideDe, ANomObj);
          F.DelSoltado.EditoresSinPreguntar := DelComponente(R.EditoresSinPreguntarDe, ANomObj);
          F.DelSoltado.ConocioLaClase := Length(OrdenDelEscritorDe(R, ANomObj)) > 0;
        end;
        for var S in R.Sustituidas do
          if MismoIdentificador(S, O.ClassName_) then
            F.DelSoltado.ConocioLaClase := False;
      end;
      // lo de ESTE componente: el juicio de una tanda trae lo de todos, cada uno con su
      // nombre (F2 de la 1.35); el de uno solo, lo suyo, como siempre
      if ATanda = nil then
      begin
        OrdenSuyo := R.Orden;
        PorCodigoSuyo := R.PorCodigo;
        NuncaSuyas := R.NuncaGuardadas;
      end
      else
      begin
        OrdenSuyo := OrdenDelEscritorDe(R, ANomObj);
        PorCodigoSuyo := DelComponente(R.PorCodigoDe, ANomObj);
        NuncaSuyas := DelComponente(R.NuncaGuardadasDe, ANomObj);
      end;
      Motivo := PorQueNoVale(R, Doc, O);
      if (Motivo = '') and (Length(OrdenSuyo) = 0) then
        Motivo := MsgText(SF_DESIGNER_IDE_SIN_ORDEN);
      // del SOLTADO, cuando el juicio no vale: si el form salio escrito sin el, y lo que su lector salto sin dueno
      if APreguntaEditores and (Motivo <> '') and (R.Fallo = '') and (Length(R.Escrito) > 0) then
      begin
        var DocJ := TStyleDoc.DeTexto(string.Join(#13#10, R.Escrito));
        try
          F.DelSoltado.SinEscribir := ObjetoPorNombre(DocJ, ANomObj) = nil;
        finally
          DocJ.Free;
        end;
        if F.DelSoltado.SinEscribir then
          F.DelSoltado.SaltoSinDueno := SaltoSinDuenoDe(R.Ignoradas);
      end;
    end;
    if Motivo = '' then
    begin
      // el form entero, para lo que el cambio hizo en OTROS (LoQueHizoEnOtros)
      F.EscritoConLoPuesto.Lineas := R.Escrito;
      F.EscritoConLoPuesto.NoAplicado := NoAplicadoPor(R);
      F.EscritoConLoPuesto.Deshechas := R.Deshechas;
      // en una tanda, el juicio de todos: el mismo en cada entrada, leido una vez (DocLeido, W27)
      var PropioE: Boolean;
      DocE := DocLeido(F, string.Join(#13#10, R.Escrito), PropioE);
      Bloques := TList<TArray<string>>.Create;
      Puestos := TList<Integer>.Create;
      try
        OE := ObjetoPorNombre(DocE, ANomObj);
        if OE = nil then
        begin
          Motivo := MsgText(SF_DESIGNER_IDE_NO_LO_ESCRIBE);
          if APreguntaEditores then
            F.DelSoltado.SinEscribir := True;
        end
        else
        begin
          Nuestras := Doc.Propiedades(O, Desde, Hasta);
          Suyas := DocE.Propiedades(OE, DesdeE, HastaE);
          if not SoloPropiedades(Doc, Nuestras, Desde, Hasta) or
             not SoloPropiedades(DocE, Suyas, DesdeE, HastaE) then
            Motivo := MsgText(SF_DESIGNER_IDE_BLOQUE_ILEGIBLE);
        end;
        if Motivo = '' then
        begin
          // lo que el escritor guarda y no estaba tal cual en lo compuesto: lo que
          // escribe por una stored False (el Size.Width de un Width en FMX)
          // (cada una con la propiedad suya: DeCambiada)
          var Cambiadas: TArray<string> := [];
          var DeCambiada: TArray<string> := [];
          var LasNuestras := ParaBuscar(Copy(Doc.Lines, Desde, Hasta - Desde + 1));
          for var S in Suyas do
            for var K := S.Ini to S.Fin do
            begin
              if not EstaLaLinea(LasNuestras, DocE.Lines[K]) then
              begin
                Cambiadas := Cambiadas + [DocE.Lines[K].Trim];
                DeCambiada := DeCambiada + [S.Prop];
              end;
            end;
          // las suyas, con la sangria del fichero; la nuestra si dentro lleva lo que su
          // cargador no aplico (el evento de un item de una coleccion: B3 del revisor de
          // la 1.32.0), que el escribe sin ello
          var NoAplicado := NoAplicadoPor(R);
          var Conservadas: TArray<string> := [];
          for var S in Suyas do
          begin
            var Nuestra := False;
            for var N in Nuestras do
              if SameText(N.Prop, S.Prop) and (N.Fin > N.Ini) then
              begin
                var Hay: Boolean;
                if LaConservaDelFichero(NoAplicado, F.Dfm, ANomObj, N.Prop, Doc.ValorDe(O, N.Prop, Hay),
                   Copy(Doc.Lines, N.Ini, N.Fin - N.Ini + 1)) then
                begin
                  Bloques.Add(Copy(Doc.Lines, N.Ini, N.Fin - N.Ini + 1));
                  Conservadas := Conservadas + [N.Prop];
                  Nuestra := True;
                end;
              end;
            if not Nuestra then
              Bloques.Add(Resangradas(DocE.Lines, S.Ini, S.Fin, DocE.Lines[OE.StartLine - 1],
                Doc.Lines[O.StartLine - 1]));
            Puestos.Add(EnElOrden(OrdenSuyo, S.Prop));
          end;
          // ...y las nuestras que el no da, cada una en su sitio de su orden
          for var N in Nuestras do
          begin
            var Suya := False;
            for var S in Suyas do
              if SameText(S.Prop, N.Prop) then
                Suya := True;
            if Suya then
            begin
              if IndexText(N.Prop, Conservadas) >= 0 then
                Continue;
              var Suyo := ValorComparable(DocE, OE, N.Prop);
              if Suyo <> ValorComparable(Doc, O, N.Prop) then
              begin
                var Otra := Default(TGuardadaComo);
                Otra.Prop := N.Prop;
                Otra.Valor := Suyo;
                AOtras := AOtras + [Otra];
              end;
              Continue;
            end;
            var Puesto := EnElOrden(OrdenSuyo, N.Prop);
            // lo que su cargador no pudo aplicar, por su valor (el metodo, la
            // referencia), o lo que su lector se salto de este componente - de
            // ESTE form: el Edit1 de un frame en linea se llama igual (C9 de la 1.28)
            var Hay: Boolean;
            var Valor := Doc.ValorDe(O, N.Prop, Hay);
            var Queda := LaConservaDelFichero(NoAplicadoPor(R), F.Dfm, ANomObj, N.Prop, Valor);
            if not Queda then
            begin
              // una que su clase no guarda nunca por su nombre (stored False: en
              // FMX, Width y Height van en Size) no es "el valor que ya da la
              // clase": lo que el form guarda de ella es lo que el escritor
              // escribe por ella (completo de Opus de la 1.22.1: DSGN-165 con el
              // Size.Width escrito). La del componente o la de uno de sus
              // subobjetos, por su ruta: TextSettings.Font.Style de FMX la guarda
              // TFont como StyleExt (DefineProperties), y DSGN-165 decia "no se
              // guarda" de lo que el IDE escribio (Fable sobre la 1.22.2, B2)
              // Y lo que la clase define POR CODIGO sin escritor (BYCODE=, su
              // DefineProperties): Font.Size de un TLabel FMX va a
              // TextSettings.Font.Size, y DSGN-165 decia "el valor de la clase"
              // (C9 de la 1.28, medido)
              var DeSuCodigo := MatchText(N.Prop, PorCodigoSuyo);
              if DeSuCodigo or MatchText(N.Prop, NuncaSuyas) or
                 MatchText(PrimerTrozo(N.Prop, ['.']), NuncaSuyas) then
              begin
                // ...en lo que escribe SU dueno: una de un subobjeto la escribe
                // el DefineProperties de ese subobjeto, con su ruta delante; una
                // del componente, cualquiera suya (FMX: Width en Size.Width). La
                // de su codigo la pone SU lector donde quiere, con punto o sin el:
                // cualquiera suya
                var Dueno := '';
                if not DeSuCodigo and (N.Prop.LastIndexOf('.') > 0) then
                  Dueno := N.Prop.Substring(0, N.Prop.LastIndexOf('.') + 1);
                var EnOtras := Default(TGuardadaComo);
                EnOtras.Prop := N.Prop;
                EnOtras.EnOtras := True;
                EnOtras.PorCodigo := DeSuCodigo;
                var Suyas_: TArray<string> := [];
                for var K := 0 to High(Cambiadas) do
                  if (Dueno = '') or DeCambiada[K].StartsWith(Dueno, True) then
                  begin
                    Suyas_ := Suyas_ + [Cambiadas[K]];
                    if EnOtras.Donde = '' then
                      EnOtras.Donde := DeCambiada[K];
                    EnOtras.Dondes := EnOtras.Dondes + [DeCambiada[K]];
                  end;
                // el escritor no escribio nada por ella: es el valor que ya da la
                // clase (DSGN-165; daba storedIn vacio)
                if Length(Suyas_) = 0 then
                  ANoGuarda := ANoGuarda + [N.Prop]
                else
                begin
                  EnOtras.Valor := string.Join('; ', Suyas_);
                  AOtras := AOtras + [EnOtras];
                end;
              end
              else
                ANoGuarda := ANoGuarda + [N.Prop];
              Continue;
            end;
            // detras de las que van antes en el orden, o a la par
            var K := 0;
            while (K < Puestos.Count) and (Puestos[K] <= Puesto) do
              Inc(K);
            Bloques.Insert(K, Copy(Doc.Lines, N.Ini, N.Fin - N.Ini + 1));
            Puestos.Insert(K, Puesto);
          end;
          var Nuevas: TArray<string> := [];
          for var B in Bloques do
            Nuevas := Nuevas + B;
          Result := Copy(Lineas, 0, Desde) + Nuevas + Copy(Lineas, Hasta + 1, MaxInt);
        end;
      finally
        Puestos.Free;
        Bloques.Free;
        if PropioE then
          DocE.Free;
      end;
    end;
    if Motivo <> '' then
    begin
      ANota := MsgFmt(SN_DESIGNER_PROPIEDADES_SIN_JUEZ_FMT, [ANomObj, Motivo]);
      // ...y el motivo a secas, para la negativa de uno no visual (DSGN-211): esta nota
      // dice que se escribe como se compuso, y alli no se escribe nada
      if APreguntaEditores then
        F.DelSoltado.PorQueNo := Motivo;
    end;
  finally
    if PropioDoc then
      Doc.Free;
  end;
end;

// lo que guarda el IDE de una propiedad que puso el agente en ANombre (ANoGuarda y
// AOtras de la ConLasPropiedadesDelIde que acaba de hacer F): la respuesta lo dice (PonValorPuesto)
procedure MarcaLoQueGuarda(const F: TFormEnEdicion; const ANombre: string; var AInfo: TValorPuesto;
  const ANoGuarda: TArray<string>; const AOtras: TArray<TGuardadaComo>);
begin
  if AInfo.Quitada or AInfo.NadaQueQuitar then
    Exit;
  for var P in ANoGuarda do
    if SameText(P, AInfo.Prop) then
      AInfo.NoGuardada := True;
  for var O in AOtras do
    if SameText(O.Prop, AInfo.Prop) then
      if O.EnOtras then
      begin
        AInfo.GuardadaEnOtras := True;
        AInfo.GuardadaEn := O.Valor;
        AInfo.GuardadaEnProp := O.Donde;
        AInfo.GuardadaEnProps := O.Dondes;
        AInfo.GuardadaPorCodigo := O.PorCodigo;
      end
      else
        AInfo.GuardadaComo := O.Valor;
  AInfo.Deshecha := MatchText(ANombre + '.' + AInfo.Prop, F.EscritoConLoPuesto.Deshechas);
end;

// las propiedades que puso el agente (las APuestas de ConLasPropiedadesDelIde)
function PropsDe(const AInfos: TArray<TValorPuesto>): TArray<string>;
begin
  Result := [];
  for var I in AInfos do
    Result := Result + [I.Prop];
end;

{ ---- lo que un cambio hace en OTROS componentes (1.31) ----

  El IDE aplica lo que se cambia sobre el form YA cargado, y las clases hacen lo
  suyo en los demas: un padre que cambia de tamano mueve o estira a sus hijos
  anclados, y un TTabItem soltado en un TTabControl pasa a ser su pestana
  activa. El juez ya lo hacia asi (lo puesto, con el form cargado; el soltado,
  como lo suelta el disenador) y escribia el form ENTERO, pero de el solo se
  tomaba el bloque del componente tocado: un hijo anclado se quedaba con su
  ancho viejo y el TabIndex en -1 (dos informes de campo del 3-dic-2026).
  Medido ese dia con el ayudante FMX: Tarjeta.Width de 300 a 400 lleva a
  Botones (akLeft, akRight) de 276 a 376 y a Derecha (akRight) de X 200 a 300,
  y nada mas cambia respecto a la carga sin lo puesto salvo el Top de la form
  oculta (la raiz, que no entra). }

type
  TCambioEnOtro = record
    Desde, Quita: Integer;  // en el form propuesto: donde, y cuantas lineas sustituye
    Lineas: TArray<string>; // las del juez con la sangria del fichero; nil = quitarla
    Orden: Integer;         // su sitio entre las del juez: dos en el mismo punto
    Ruta, Prop, TextoCon: string;
    EsRaiz: Boolean;        // la del form mismo (AConLaRaiz): se busca por su raiz, no por su nombre
    DelGesto: Boolean;      // el juez la escribe distinta CON y SIN el gesto, y no es lo que la carga sola quita
    // una que ACon no escribe porque su juez no pudo aplicarla (un evento, una referencia
    // que no resolvio): se conserva del fichero (LaConservaDelFichero), nunca se quita
    Conserva: Boolean;
    // tocado, no se escribe entero como lo escribe el juez, solo lo del gesto: su bloque en el fichero es inherited -
    // guarda solo lo que difiere del ancestro, y el juez escribe el form plano (todo lo efectivo de la cadena) -, o su
    // clase no tiene paquete y lo que escribe el juez es de su sustituto
    SoloDelGesto: Boolean;
  end;

{ ALineas, el form propuesto; ACon, el form que escribe el juez CON el gesto;
  ASin, el que escribe SIN el - se pide solo si ACon escribe algo distinto de
  ALineas en otro componente: es otro juez -. Cada propiedad de un componente
  con bloque en ALineas (ni la raiz, ni los de AExcepto, que van por su camino,
  ni lo de dentro de un frame en linea, que es del frame) que ACon escribe
  distinta de ASin - lo que la carga sola reescribe sale igual en los dos - Y
  de ALineas - lo que ya estaba no se cuenta -, y que la carga sola no QUITA (el
  fichero la tiene y ASin no: lo de ACon es de la carga), se pone como la
  escribe ACon, en
  su sitio; la que ACon ya no escribe, se quita. Y de un componente con alguna
  propiedad asi (el gesto lo TOCA), todas las que ACon escribe distintas de
  ALineas, como el IDE guarda el componente entero (K13, medido en el IDE); de
  la raiz, solo las del gesto. Lo que ACon no escribe porque su juez no pudo
  aplicarlo (ACon.NoAplicado: un evento, una referencia que no resolvio) no se
  quita nunca: el IDE lo guarda (LaConservaDelFichero). AEscritas: "Ruta: linea";
  AQuitadas: "Ruta: Prop". Sin ACon o sin ASin, ALineas tal cual. AConLaRaiz:
  tambien las del form mismo, con el mismo juicio (el insert de un no visual: un
  TMainMenu soltado pone el Menu del form, 1.32.0); lo demas no la mira, medido
  solo en ese gesto. En un form HEREDADO, tambien los que llegan del ancestro sin
  bloque en el fichero (ConLosHeredadosSinBloque) }
function LoQueHizoEnOtros(const F: TFormEnEdicion; const ALineas: TArray<string>; const ACon: TEscritoPorElJuez;
  const ASin: TFunc<TArray<string>>; const AExcepto: TArray<string>;
  out AEscritas, AQuitadas: TArray<string>; AConLaRaiz: Boolean = False): TArray<string>;

  // la ULTIMA copia, si un fichero escrito a mano la repite: el lector del form las lee en orden y es la
  // que vale. Se cambiaba la primera, y el form seguia cargando la de despues (L2 de la 1.35, LC5 de la 1.38)
  function RangoDe(const ARangos: TArray<TRangoDeLineas>; const AProp: string; out AR: TRangoDeLineas): Boolean;
  begin
    for var I := High(ARangos) downto 0 do
      if SameText(ARangos[I].Prop, AProp) then
      begin
        AR := ARangos[I];
        Exit(True);
      end;
    Result := False;
  end;

  function TextoDeProp(ADoc: TStyleDoc; const ARangos: TArray<TRangoDeLineas>; const AProp: string): string;
  var
    R: TRangoDeLineas;
  begin
    Result := '';
    if RangoDe(ARangos, AProp, R) then
      for var K := R.Ini to R.Fin do
        Result := Result + ADoc.Lines[K].Trim + #10;
  end;

  // lo que la VCL guarda para el disenador (los limites que se le pidieron a un control, el tamano con que se diseno su
  // contenido) y el IDE NO escribe en el bloque inherited de uno que se movio por otro: medido en ese guardado del IDE
  // (David, 26-dic-2026). El juez escribe el form plano, y ahi salen
  function SoloDelDisenador(const AProp: string): Boolean;
  begin
    Result := MatchText(AProp, ['ExplicitLeft', 'ExplicitTop', 'ExplicitWidth', 'ExplicitHeight', 'DesignSize']);
  end;

var
  DocL, DocC, DocS: TStyleDoc;
  Cambios: TList<TCambioEnOtro>;

  procedure Candidatos(OC: TStyleObj);
  var
    DesdeC, HastaC, DesdeL, HastaL: Integer;
    RLp: TRangoDeLineas;
  begin
    for var H in OC.Children do
      Candidatos(H);
    var EsRaiz := OC = DocC.Root;
    if (EsRaiz and not AConLaRaiz) or (OC.ObjName = '') or (InlineQueLoContiene(OC) <> nil) then
      Exit;
    var Ruta := NombreDe(OC);
    for var X in AExcepto do
      if SameText(X, Ruta) then
        Exit;
    var OL := (if EsRaiz then DocL.Root else ObjetoPorNombre(DocL, Ruta));
    if (OL = nil) or (InlineQueLoContiene(OL) <> nil) then
      Exit;
    var RC := DocC.Propiedades(OC, DesdeC, HastaC);
    var RL := DocL.Propiedades(OL, DesdeL, HastaL);
    // uno de una clase sin paquete: quien contesta por el es su sustituto, y lo que escribe es SUYO (su Caption, su
    // Color): puesto en el fichero, la clase de verdad no lo publica y el form dejaba de cargar (revisor de la 1.38,
    // medido; la 1.37, igual). Del sustituto solo vale lo que el fichero ya tenia y el gesto cambio - su sitio, su
    // tamano, su TabOrder -, y no quita nada
    var Sustituto := MatchText(OL.ClassName_, ACon.NoAplicado.Sustituidas);
    for var I := 0 to High(RC) do
    begin
      if Sustituto and not RangoDe(RL, RC[I].Prop, RLp) then
        Continue;
      var TextoCon := TextoDeProp(DocC, RC, RC[I].Prop);
      if (TextoCon = TextoDeProp(DocL, RL, RC[I].Prop)) or
         (SameText(OL.Clave, 'inherited') and SoloDelDisenador(RC[I].Prop) and not RangoDe(RL, RC[I].Prop, RLp)) then
        Continue;
      var C := Default(TCambioEnOtro);
      C.Ruta := Ruta;
      C.EsRaiz := EsRaiz;
      C.Prop := RC[I].Prop;
      C.TextoCon := TextoCon;
      C.Orden := I;
      C.SoloDelGesto := Sustituto or SameText(OL.Clave, 'inherited');
      // las del juez, con la sangria del fichero (como las del tocado)
      C.Lineas := Resangradas(DocC.Lines, RC[I].Ini, RC[I].Fin, DocC.Lines[OC.StartLine - 1],
        DocL.Lines[OL.StartLine - 1]);
      if RangoDe(RL, C.Prop, RLp) then
      begin
        C.Desde := RLp.Ini;
        C.Quita := RLp.Fin - RLp.Ini + 1;
        // una que dentro lleva lo que su juez no aplico (el evento de un item de una
        // coleccion), que ACon escribe sin ello: se queda la del fichero (B3 del
        // revisor de la 1.32.0)
        var HayL: Boolean;
        C.Conserva := LaConservaDelFichero(ACon.NoAplicado, F.Dfm, Ruta, C.Prop, DocL.ValorDe(OL, C.Prop, HayL),
          Copy(DocL.Lines, RLp.Ini, RLp.Fin - RLp.Ini + 1));
      end
      else
      begin
        // detras de la ultima de las de antes en el juez que el fichero tiene;
        // sin ninguna, la primera del bloque
        C.Desde := DesdeL;
        for var J := 0 to I - 1 do
          if RangoDe(RL, RC[J].Prop, RLp) then
            C.Desde := RLp.Fin + 1;
        C.Quita := 0;
      end;
      Cambios.Add(C);
    end;
    // ...y las que el fichero tiene y el juez ya no escribe (su valor por defecto; o
    // una que no pudo aplicar, que se conserva)
    if not Sustituto then
    for var R in RL do
      if TextoDeProp(DocC, RC, R.Prop) = '' then
      begin
        var C := Default(TCambioEnOtro);
        C.Ruta := Ruta;
        C.EsRaiz := EsRaiz;
        C.Prop := R.Prop;
        C.Desde := R.Ini;
        C.Quita := R.Fin - R.Ini + 1;
        C.Orden := MaxInt; // antes que una que entre en su mismo punto
        C.SoloDelGesto := SameText(OL.Clave, 'inherited');
        var Hay: Boolean;
        C.Conserva := LaConservaDelFichero(ACon.NoAplicado, F.Dfm, Ruta, R.Prop, DocL.ValorDe(OL, R.Prop, Hay),
          Copy(DocL.Lines, R.Ini, R.Fin - R.Ini + 1));
        Cambios.Add(C);
      end;
  end;

  // el form AYa (heredado) con un bloque inherited para cada componente del ancestro que el gesto movio y que en el
  // fichero no tenia ninguno: solo lo que ACon escribe distinto de ASin, dentro de los de sus padres y en el orden del
  // escritor. Es lo que guarda el IDE (David, 26-dic-2026: ClientWidth de 620 a 900 en la hija de un form con un alTop,
  // un alClient y dos botones anclados a la derecha). Se callaba, y el boton se quedaba donde lo tenia el ancestro: al
  // cargar, un ancla no mueve a nadie (medido en el programa: Left 520 donde el IDE guarda 800)
  function ConLosHeredadosSinBloque(const AYa: TArray<string>): TArray<string>;
  type // (lo del disenador, sin el: SoloDelDisenador)
    TBloqueNuevo = record
      Donde: Integer;
      Lineas: TArray<string>;
    end;
  var
    DocR: TStyleDoc;
    Nuevos: TArray<TBloqueNuevo>;

    // el de AH y los de dentro, a la sangria AInd; [] si el gesto no toco a ninguno
    function BloqueDe(AH: TStyleObj; const AInd: string): TArray<string>;
    var
      D1, D2: Integer;
    begin
      Result := [];
      var SuNombre := NombreDe(AH);
      // un frame en linea, no: lo de dentro es suyo; ni una clase sin paquete, que la mueve su sustituto
      if (AH.ObjName = '') or not SameText(AH.Clave, 'object') or MatchText(SuNombre, AExcepto) or
         MatchText(AH.ClassName_, ACon.NoAplicado.Sustituidas) then
        Exit;
      var OS := ObjetoPorNombre(DocS, SuNombre);
      if OS = nil then
        Exit;
      var Suyas: TArray<string> := [];
      var RC := DocC.Propiedades(AH, D1, D2);
      var RS := DocS.Propiedades(OS, D1, D2);
      for var R in RC do
      begin
        var TextoCon := TextoDeProp(DocC, RC, R.Prop);
        if (TextoCon = TextoDeProp(DocS, RS, R.Prop)) or SoloDelDisenador(R.Prop) then
          Continue;
        Suyas := Suyas + Resangradas(DocC.Lines, R.Ini, R.Fin, DocC.Lines[AH.StartLine - 1], AInd + AH.Clave);
        AEscritas := AEscritas + [ContenidoTalCual(SuNombre + ': ' + TextoCon.Trim.Replace(#10, ' '))];
      end;
      var Dentro: TArray<string> := [];
      for var H in AH.Children do
        Dentro := Dentro + BloqueDe(H, AInd + SangriaDeNivel(1));
      if Length(Suyas) + Length(Dentro) > 0 then
        Result := [AInd + ComponeLineaDeObjeto('inherited', AH.ObjName, AH.ClassName_)] + Suyas + Dentro + [AInd + 'end'];
    end;

    // los que faltan entre los hijos de AR (AC en el juez), cada uno detras del que el escritor pone antes
    procedure Mete(AC, AR: TStyleObj);
    begin
      var B: TBloqueNuevo;
      B.Donde := (if AR.Children.Count > 0 then AR.Children[0].StartLine - 1 else AR.EndLine - 1);
      for var H in AC.Children do
      begin
        var HR := ObjetoPorNombre(DocR, NombreDe(H));
        if HR = nil then
        begin
          B.Lineas := BloqueDe(H, SangriaDeNivel(AR.Depth + 1));
          if Length(B.Lineas) > 0 then
            Nuevos := Nuevos + [B];
        end
        else if HR.Parent = AR then
        begin
          B.Donde := HR.EndLine;
          if not HR.EsFrameIncrustado then
            Mete(H, HR);
        end;
      end;
    end;

  begin
    Result := AYa;
    Nuevos := [];
    DocR := TStyleDoc.DeTexto(F.Doc.TextoDe(AYa));
    try
      if DocR.Root <> nil then
        Mete(DocC.Root, DocR.Root);
    finally
      DocR.Free;
    end;
    // (van de arriba abajo: del ultimo al primero no se mueven los de encima)
    for var I := High(Nuevos) downto 0 do
      Result := Copy(Result, 0, Nuevos[I].Donde) + Nuevos[I].Lineas + Copy(Result, Nuevos[I].Donde, MaxInt);
  end;

begin
  Result := ALineas;
  AEscritas := [];
  AQuitadas := [];
  if Length(ACon.Lineas) = 0 then
    Exit;
  DocS := nil;
  DocL := TStyleDoc.DeTexto(F.Doc.TextoDe(ALineas));
  DocC := TStyleDoc.DeTexto(string.Join(#13#10, ACon.Lineas));
  Cambios := TList<TCambioEnOtro>.Create;
  try
    if (DocL.Root = nil) or (DocC.Root = nil) then
      Exit;
    Candidatos(DocC.Root);
    var Heredado := SameText(DocL.Root.Clave, 'inherited');
    if (Cambios.Count = 0) and not Heredado then
      Exit;
    var Sin := ASin();
    if Length(Sin) = 0 then
      Exit;
    DocS := TStyleDoc.DeTexto(string.Join(#13#10, Sin));
    if DocS.Root = nil then
      Exit;
    // Lo que hizo el gesto. Una propiedad es SUYA si el juez la escribe distinta
    // CON y SIN el - lo que escribe igual es de la carga - y no es una linea que
    // la carga SOLA quita (el fichero la tiene y SIN no). La que la carga PONE (un
    // Top que un alClient escrito a mano no lleva) y el gesto cambia si es suya
    // (revisor del paisaje de la 1.31.1).
    // Y un componente que el gesto TOCA se escribe ENTERO como lo escribe el juez,
    // lo que pone, cambia y quita: asi lo guarda el IDE (K13 del cierre de la
    // 1.32.0, MEDIDO en el IDE por David el 7-dic-2026: un set del Height de un
    // alTop; el vecino alClient pasa de ExplicitTop 80 a 41, y de 10/10/185/89 a
    // solo ExplicitTop 41 y ExplicitHeight 379). Al cargar, el IDE pierde los
    // Explicit* del fichero - su explicito pasa a ser lo cargado -, el realineado no
    // lo toca (csAligning) y su escritor pone los que difieren de lo nuevo. La
    // regla de presencia del 6-dic (dejar los del fichero) salia de una teoria sin
    // un guardado del IDE y mezclaba al reves. Uno que el gesto NO toca se queda
    // como esta: lo que solo cambia la carga no es del gesto. La raiz no entra
    // entera: el ayudante la carga oculta y su Top no es el del IDE
    var Tocados := TStringList.Create;
    try
      Tocados.CaseSensitive := False;
      Tocados.Sorted := True;
      Tocados.Duplicates := dupIgnore;
      for var I := Cambios.Count - 1 downto 0 do
      begin
        var OS := (if Cambios[I].EsRaiz then DocS.Root else ObjetoPorNombre(DocS, Cambios[I].Ruta));
        var OL := (if Cambios[I].EsRaiz then DocL.Root else ObjetoPorNombre(DocL, Cambios[I].Ruta));
        var D1, D2: Integer;
        if (OS = nil) or (OL = nil) then
        begin
          Cambios.Delete(I);
          Continue;
        end;
        var TextoSin := TextoDeProp(DocS, DocS.Propiedades(OS, D1, D2), Cambios[I].Prop);
        var TextoFichero := TextoDeProp(DocL, DocL.Propiedades(OL, D1, D2), Cambios[I].Prop);
        var C := Cambios[I];
        C.DelGesto := not ((C.TextoCon = TextoSin) or ((TextoSin = '') and (TextoFichero <> '')));
        Cambios[I] := C;
        if C.DelGesto and not C.EsRaiz then
          Tocados.Add(C.Ruta);
      end;
      // ...y lo que su juez no pudo aplicar no se quita nunca, tocado o no: que ACon no
      // lo escriba no dice nada (un vecino realineado perdia su OnChange: K13 de la
      // 1.32.0, medido el 7-dic-2026)
      // Un bloque INHERITED tocado no se escribe entero: el juez escribe el form plano,
      // y su bloque recibia todo lo del ancestro (Align, Lines, TabOrder...): el IDE
      // guarda ahi solo la diferencia, y lo del ancestro dejaba de llegarle (B1 del
      // revisor de la 1.32.0). De el, solo lo del gesto
      for var I := Cambios.Count - 1 downto 0 do
        if Cambios[I].Conserva or
           (not Cambios[I].DelGesto and (Cambios[I].EsRaiz or Cambios[I].SoloDelGesto or
           (Tocados.IndexOf(Cambios[I].Ruta) < 0))) then
          Cambios.Delete(I);
    finally
      Tocados.Free;
    end;
    // de abajo arriba, para que no se muevan las de encima; en el mismo punto,
    // primero la que sustituye o quita su linea (Quita > 0) y despues las que se
    // insertan, la de despues en el juez primero: una insercion que caia en la
    // misma linea que una sustitucion (la propiedad nueva va tras la ultima
    // anterior que el fichero tiene) se aplicaba antes y la sustitucion la pisaba:
    // la vieja se quedaba y salia DOS veces (Z3a#4 de la 1.35, medido con un
    // bloque con Align antes que Top)
    var Lineas := Copy(ALineas);
    while Cambios.Count > 0 do
    begin
      var M := 0;
      for var I := 1 to Cambios.Count - 1 do
        if (Cambios[I].Desde > Cambios[M].Desde) or
           ((Cambios[I].Desde = Cambios[M].Desde) and
            (((Cambios[I].Quita > 0) and (Cambios[M].Quita = 0)) or
             (((Cambios[I].Quita > 0) = (Cambios[M].Quita > 0)) and (Cambios[I].Orden > Cambios[M].Orden)))) then
          M := I;
      var C := Cambios[M];
      Cambios.Delete(M);
      Lineas := Copy(Lineas, 0, C.Desde) + C.Lineas + Copy(Lineas, C.Desde + C.Quita, MaxInt);
      if C.Lineas = nil then
        AQuitadas := [C.Ruta + ': ' + C.Prop] + AQuitadas
      else
        // lo que dice el form, tal cual, como alsoWritten (un valor con 'a:x salia
        // enmascarado; revisor del paisaje de la 1.31)
        AEscritas := [ContenidoTalCual(C.Ruta + ': ' + C.TextoCon.Trim.Replace(#10, ' '))] + AEscritas;
    end;
    Result := (if Heredado then ConLosHeredadosSinBloque(Lineas) else Lineas);
  finally
    Cambios.Free;
    DocS.Free;
    DocC.Free;
    DocL.Free;
  end;
end;

{ Lo que un cambio escribio en OTROS componentes (LoQueHizoEnOtros), en su
  respuesta: othersWritten, othersRemoved y su nota; nada si no hubo. La
  componen set e insert igual. }
procedure PonEnOtros(AObj: TJSONObject; const AEscritas, AQuitadas: TArray<string>);
begin
  if (Length(AEscritas) = 0) and (Length(AQuitadas) = 0) then
    Exit;
  PonLista(AObj, 'othersWritten', AEscritas);
  PonLista(AObj, 'othersRemoved', AQuitadas);
  AObj.AddPair('othersNote', MsgText(SN_DESIGNER_EN_OTROS));
end;

{ El SIN de un gesto de soltar (insert, set parent=) o de quitar (delete) para LoQueHizoEnOtros: el
  form y la unidad de ANTES del gesto, leidos por el juez de la carga
  (ComoLoEscribeElIde) - lo que no toco el gesto se normaliza igual en los dos
  lados, y la diferencia es lo que hizo; el CON del insert es el juez de
  propiedades, el de set parent= el del orden -;
  corre solo si hay algo que contar. Con copias, no F: corre despues. Estaba
  escrito en los dos (revisor del paisaje de la 1.31: insert comparaba con el juez
  de propiedades, que no carga igual). Hasta la 1.32 era el texto YA con el
  soltado dentro, sin soltarlo: lo que hace su sola presencia salia en los dos
  lados, y un insert alTop dejaba a su vecino alClient con su Top/Height viejos
  (0/420 con el layout a 41/379; Luna sobre la 1.31, medido el 5-dic-2026: el juez
  SI realinea, la diferencia no lo veia). }
{ El form ATexto - con la unidad AUnidad, '' = la del disco - como lo escribe el
  juez de la carga (JuicioDeLaCarga, el de ComoLoEscribeElIde), en lineas, y lo que
  no pudo aplicar al cargarlo; vacio si no contesto, y AFallo dice por que.
  AQuitado: el que se borra, liberado en el form cargado antes de escribirlo
  (delete). ALeidos: lo que leyo. El de SinSoltarlo y el CON del borrado (K15 del
  cierre de la 1.32.0) }
function EscritoPorElJuez(const ADfm, ATexto, AEnc, AUnidad: string; ADesde: UInt64;
  const AQuitado: string; out ALeidos: TArray<TLeidoPorElJuez>; out AFallo: string): TEscritoPorElJuez;
begin
  Result := Default(TEscritoPorElJuez);
  ALeidos := [];
  var R := JuicioDeLaCarga(ADfm, ATexto, AEnc, '', AUnidad, ADesde, AQuitado);
  AFallo := R.Fallo;
  if AFallo <> '' then
    Exit;
  ALeidos := R.Leidos;
  Result.Lineas := SplitToLines(string.Join(#13#10, R.Escrito));
  Result.NoAplicado := NoAplicadoPor(R);
end;

function SinSoltarlo(const ADfm, ATexto, AEnc, AUnidad: string; ADesde: UInt64): TFunc<TArray<string>>;
begin
  Result :=
    function: TArray<string>
    var
      Leidos: TArray<TLeidoPorElJuez>;
      Fallo: string;
    begin
      Result := EscritoPorElJuez(ADfm, ATexto, AEnc, AUnidad, ADesde, '', Leidos, Fallo).Lineas;
    end;
end;

{ ---- insert ---- }

{ El frame de clase AClase que lista el proyecto del form F, otro que el propio: el
  .dpr que lista su unidad dice cual, y su raiz, por su cadena, que es un frame. }
function FrameDelProyecto(const F: TFormEnEdicion; const AClase: string; out AFrame: TFormDelProyecto): Boolean;
var
  Frame: TFormDelProyecto;
  Hallado: Boolean;
begin
  Hallado := False;
  var Dfm := F.Dfm;
  try
    VisitaProyectosDeLaUnidad(F.Pas,
      function(P: string): Boolean
      begin
        for var C in FormsDeLasClases(P, [AClase], ExtractFileExt(Dfm)) do
          if not SameFileName(C.Designer, Dfm) and (RaizDeDesigner(C.Designer) = rdFrame) then
          begin
            Frame := C;
            Hallado := True;
            Exit(False);
          end;
        Result := True;
      end);
  except
    // un proyecto que no se deja leer: como si no estuviera
  end;
  if Hallado then
    AFrame := Frame;
  Result := Hallado;
end;

type
  { Lo que deja un insert EN MEMORIA (InsertaEnMemoria) para su respuesta
    (RespuestaDeInsertado): el insert de uno y el de varios en una escritura
    (items, C4 de la 1.29) la componen igual }
  TInsertado = record
    Nombre, Clase, Padre: string;
    Props: TArray<string>;          // las propiedades iniciales pedidas
    Infos: TArray<TValorPuesto>;    // ...y como quedaron
    UsesAnadida, UsesNota: string;
    NotaOrden, NotaHeredado, NotaLector, NotaIde: string;
    SitioX: string;                 // la propiedad de su sitio (Position.X en FMX); '' en la VCL (Left)
    EsPagina: Boolean;              // una TTabSheet de la VCL: la nota dice cual abre
    EnOtros, QuitadasEnOtros: TArray<string>; // lo que soltarlo hizo en otros (LoQueHizoEnOtros)
    // los editores de seleccion de su clase que no se dejaron preguntar sin el IDE
    // (NOTASKED=): sus unidades no estan en usesAdded, y la nota lo dice (1.32.0)
    NotaEditores: string;
    NoVisual: Boolean;              // uno no visual: su nota dice su Left/Top (1.32.0)
    Dentro: Boolean;                // ...o que vive en otro componente, sin sitio propio (E1 de la 1.39)
  end;

const
  // la distancia entre dos componentes no visuales que pone insert, en su fila
  PASO_NO_VISUAL = 56;

{ El sitio (su DesignInfo: el Left y el Top del bloque) de un componente NO
  visual que insert pone en el form: el IDE lo deja donde se suelta, y aqui no
  hay raton. Regla de la casa, sin juez: el primero libre de la fila de INSERT_Y,
  desde INSERT_X y cada PASO_NO_VISUAL, que no pise el Left/Top de otro hijo del
  form: uno a menos de un paso en las dos direcciones lo ocupa (un icono en 30,10
  tapaba el de 10,10; revisor de la 1.32.0) (1.32.0) }
procedure SitioDeNoVisual(const F: TFormEnEdicion; out AX, AY: Integer);
var
  Ocupados: TList<TPoint>;

  function Ocupado(X, Y: Integer): Boolean;
  begin
    for var P in Ocupados do
      if (Abs(P.X - X) < PASO_NO_VISUAL) and (Abs(P.Y - Y) < PASO_NO_VISUAL) then
        Exit(True);
    Result := False;
  end;

begin
  AY := INSERT_Y;
  Ocupados := TList<TPoint>.Create;
  try
    for var H in F.Doc.Root.Children do
    begin
      var HayL, HayT: Boolean;
      var L := F.Doc.ValorDe(H, 'Left', HayL);
      var T := F.Doc.ValorDe(H, 'Top', HayT);
      // TComponent no escribe un Left o un Top que valgan 0 (su DefineProperties): el
      // que falta, 0. Sin ninguno de los dos: un bloque object de una clase que no es un
      // control (la tabla) es uno no visual en 0,0; un control (FMX va por Position) o
      // un bloque inherited sin su sitio no lo dicen (cuarto revisor: la tabla, no la
      // palabra object sola)
      var IdH: string;
      if HayL or HayT or (SameText(H.Clave, 'object') and F.Tabla.ClaseDeNombre(H.ClassName_, IdH) and
         not F.Tabla.Desciende(IdH, IdDelControl(F.EsFmx))) then
        Ocupados.Add(TPoint.Create(StrToIntDef(L.Trim, 0), StrToIntDef(T.Trim, 0)));
    end;
    AX := INSERT_X;
    while Ocupado(AX, AY) do
      Inc(AX, PASO_NO_VISUAL);
  finally
    Ocupados.Free;
  end;
end;

{ AUnidades en el uses de la INTERFAZ de APas, como las pone el IDE al soltar:
  por EL compositor de un uses (UsesConUnidades) con el juez de dcc
  (ResolutorDeUnidades: la que ya esta, por su nombre o por sus ambitos, no se
  repite). La que esta en el de la implementacion PASA a la interfaz y se dice en
  AH.UsesNota: el IDE la pone alli al guardar el form sin mirar la implementacion,
  y en las dos es E2004 (W12 de la 1.35, medido con David; hasta entonces se decia
  y se quedaba). La de una clausula de implementacion que no se reescribe (ramas)
  se queda, como antes, dicha. Las que entran, en AH.UsesAnadida - las que de
  verdad entraron: dos nombres de una unidad entran y se dicen una vez -.
  APendientes, las que habia que poner. '' o la negativa de la clausula (un uses
  en ramas IFDEF), y entonces APas y AH quedan como llegaron; sin nada que poner,
  la clausula no se toca. La unidad de la clase, las de su cadena y las de sus
  editores de seleccion: eran dos copias y ya no decian lo mismo (revisor de la
  1.32.0) }
function PonEnElUses(const F: TFormEnEdicion; var APas: string; const AUnidades: TArray<string>;
  var AH: TInsertado; out APendientes: TArray<string>): string;
var
  UPas: TUnidadPas;
  Faltan, YaEstan, EnOtra, EnLaImpl, Movidas: TArray<string>;
  Creada: Boolean;
begin
  Result := '';
  APendientes := [];
  EnLaImpl := [];
  var PasAntes := APas;
  var AHAntes := AH;
  var Resolutor := (if F.HayResolutor then F.Resolutor else ResolutorDeUnidades(F.Pas));
  var Propia: Boolean;
  UPas := PasLeido(F, APas, Propia);
  try
    // la que esta en el de la interfaz SOLO dentro de un condicional tampoco esta: el
    // lector de la unidad junta las ramas, y Release no compilaba (P2 de los revisores
    // de la 1.33); la casa lo dice (USES-027) y el insert lo anota
    for var U in AUnidades do
      if (U <> '') and FaltaEnElUsesDeLaInterfaz(APas, UPas.UsesInterface, U, Resolutor) then
      begin
        if Resolutor.EnUses(UPas.UsesImplementation, U) then
          EnLaImpl := EnLaImpl + [U];
        APendientes := APendientes + [U];
      end;
  finally
    if Propia then
      UPas.Free;
  end;
  if Length(APendientes) = 0 then
    Exit;
  // las de la implementacion salen de su clausula por EL nucleo de removeuses
  // (QuitaDeLaClausula); la que no sale (una clausula que no se reescribe, o solo en una
  // rama) se queda alli, dicha, y no se pone
  Movidas := [];
  if Length(EnLaImpl) > 0 then
  begin
    var SinEllas := APas;
    if QuitaDeLaClausula(SinEllas, EnLaImpl, 'implementation', F.PasNombre, Resolutor, Movidas) = '' then
      APas := SinEllas
    else
      Movidas := [];
    for var U in EnLaImpl do
      if not MatchText(U, Movidas) then
      begin
        AH.UsesNota := (AH.UsesNota + ' ' + MsgFmt(SF_DESIGNER_USES_EN_IMPL_FMT, [U, F.PasNombre])).Trim;
        var Quedan: TArray<string> := [];
        for var P in APendientes do
          if not SameText(P, U) then
            Quedan := Quedan + [P];
        APendientes := Quedan;
      end;
  end;
  if Length(APendientes) = 0 then
    Exit;
  Result := UsesConUnidades(APas, APendientes, 'interface', F.PasNombre, Resolutor, Faltan, YaEstan, EnOtra,
    Creada);
  if Result <> '' then
  begin
    // como llegaron: quien la llama deshace o niega, y la nota de movida no seria verdad
    APas := PasAntes;
    AH := AHAntes;
    Exit;
  end;
  if Length(Movidas) > 0 then
    AH.UsesNota := (AH.UsesNota + ' ' + MsgFmt(SN_DESIGNER_USES_MOVIDA_FMT,
      [string.Join(', ', Movidas), F.PasNombre])).Trim;
  if Length(Faltan) > 0 then
    AH.UsesAnadida := AH.UsesAnadida + (if AH.UsesAnadida <> '' then ', ' else '') + string.Join(', ', Faltan);
end;

{ Lo que dicen los editores de seleccion de AClase en un juicio de propiedades
  (AEditores: REQUIRES= y NOTASKED=; el del insert, F.DelSoltado; el de un cambio de
  clase, el de su tanda - D8 de la 1.35 -): sus unidades, en el uses de la interfaz de
  APas (PonEnElUses); y en
  AH.NotaEditores, lo que no se pudo: los editores que no se dejaron preguntar (el
  ayudante les da un IDesigner entero con el form por Root: medido, contestan el de
  FireDAC, el de LiveBindings y el de TDBGrid), las unidades que la clausula no deja
  poner (un uses en ramas: el insert se escribe igual, el campo compila sin ellas;
  antes lo negaba entero, revisor de la 1.32.0), las que no son el nombre de una unidad
  (lo que dice un paquete de terceros no entra sin juzgar en el .pas: EsIdentificador,
  como adduses) y, si no se le pudo preguntar, eso. Nunca niega }
procedure ConLasUnidadesQuePide(const F: TFormEnEdicion; const AEditores: TDelSoltado; const AClase: string;
  var APas: string; var AH: TInsertado);

  procedure Nota(const ATexto: string);
  begin
    AH.NotaEditores := (AH.NotaEditores + ' ' + ATexto).Trim;
  end;

begin
  // sin preguntar (su bloque es de un frame en linea o heredado: el juez de propiedades no
  // lo juzga), nada que decir; preguntado y sin respuesta con sus editores, eso (revisor)
  if not AEditores.SePregunto then
    Exit;
  if not AEditores.EditoresPreguntados then
  begin
    Nota(MsgFmt(SN_DESIGNER_EDITORES_SIN_JUEZ_FMT, [AClase]));
    Exit;
  end;
  var Unidades: TArray<string> := [];
  var NoSonUnidad: TArray<string> := [];
  for var U in AEditores.UnidadesQuePide do
    if EsIdentificador(U, True) then
      Unidades := Unidades + [U]
    else
      NoSonUnidad := NoSonUnidad + [U];
  if Length(NoSonUnidad) > 0 then
    Nota(MsgFmt(SN_DESIGNER_EDITORES_PIDEN_NO_UNIDADES_FMT, [AClase, string.Join(', ', NoSonUnidad)]));
  var Pendientes: TArray<string>;
  var PasAntes := APas;
  var NoCabe := PonEnElUses(F, APas, Unidades, AH, Pendientes);
  if NoCabe <> '' then
  begin
    APas := PasAntes;
    Nota(MsgFmt(SN_DESIGNER_UNIDADES_DE_EDITORES_FUERA_FMT, [string.Join(', ', Pendientes), MsgCuerpo(NoCabe)]));
  end;
  if Length(AEditores.EditoresSinPreguntar) > 0 then
    Nota(MsgFmt(SN_DESIGNER_EDITORES_SIN_PREGUNTAR_FMT, [AClase, string.Join(', ', AEditores.EditoresSinPreguntar)]));
end;

{ Las unidades de la CADENA de la clase AId de la tabla (su identidad) que el IDE pone
  en el uses de la interfaz al guardar el form (TMetaTable.UnidadesQuePoneElIde: W12 de
  la 1.35, medido con David - un TButton trae FMX.Controls.Presentation, un TFDMemTable
  Data.DB y FireDAC.Comp.DataSet -), por PonEnElUses: la que estaba en la implementacion
  pasa a la interfaz. El campo compila sin ellas: si la clausula no las deja poner (un
  uses en ramas), el texto se queda como estaba y AH.UsesNota lo dice; nunca niega, como
  las de los editores (ConLasUnidadesQuePide). Lo de insert, el cambio de clase y flatten }
procedure ConLasUnidadesDeSuCadena(const F: TFormEnEdicion; const AId: string; var APas: string;
  var AH: TInsertado);
var
  Pendientes: TArray<string>;
begin
  if not EsIdDeTipo(AId) then
    Exit;
  var NoCabe := PonEnElUses(F, APas, F.Tabla.UnidadesQuePoneElIde(AId), AH, Pendientes);
  if NoCabe <> '' then
    AH.UsesNota := (AH.UsesNota + ' ' + MsgFmt(SN_DESIGNER_UNIDADES_DE_LA_CADENA_FUERA_FMT,
      [string.Join(', ', Pendientes), MsgCuerpo(NoCabe)])).Trim;
end;

{ EL compositor de la declaracion del campo de un componente en la clase de su form,
  'Nombre: TClase;' (la sangria la pone quien la coloca, SitioDelCampo), y LAS
  unidades que su clase pide en el uses: la de la clase y las que registran su
  presentacion estilada (FMX.Grid.Style), de la tabla; un frame del proyecto, la suya.
  False si ni la tabla ni el proyecto conocen la clase. Los dos de insert y de flatten:
  flatten los copiaba a mano y ya no decian lo mismo (C3 del revisor de la 1.32.0) }
function LineaDeCampo(const ANombre, AClase: string): string;
begin
  Result := ANombre + ': ' + AClase + ';';
end;

{ Si la clase AId de la tabla NO puede ser un componente de un form: lo que no es un
  componente (EsObjetoPropio, LA casa de esa pregunta), la raiz de un disenador (un form
  FMX, un data module) o un objeto 3D de FMX. Lo preguntan insert y el cambio de clase: eran
  dos copias, y el cambio de clase negaba ademas los frames de la tabla, que insert pone y el
  lector del IDE carga (B2 del revisor del paisaje de la 1.35; medido con lint y preview: un
  TFrame y un TForm VCL como hijos cargan) }
function NoEsDeUnForm(const F: TFormEnEdicion; const AId: string): Boolean;
begin
  Result := F.Tabla.EsObjetoPropio(AId) or F.Tabla.Desciende(AId, ID_FMX_FORMA) or
    F.Tabla.Desciende(AId, ID_MODULO_DE_DATOS) or F.Tabla.Desciende(AId, ID_FMX_CONTROL3D);
end;

{ Las unidades de la clase AId de la tabla (su identidad): la suya y las de su
  presentacion estilada - sin ellas el campo no compila o FMX no lo pinta: si la
  clausula no las deja poner, se niega -. Las de su cadena las pone aparte
  ConLasUnidadesDeSuCadena, sin negar (W12 de la 1.35). Por la identidad, no
  por su nombre: con una clase que declaran dos unidades el nombre suelto no la
  encuentra (B15 de la 1.35) }
function UnidadesDeLaClaseDeId(const F: TFormEnEdicion; const AId: string): TArray<string>;
begin
  Result := [];
  if EsIdDeTipo(AId) then
    Result := [F.Tabla.UnidadDe(AId)] + F.Tabla.UnidadesDePresentacion(AId);
end;

function UnidadesDeLaClase(const F: TFormEnEdicion; const AClase: string; out AUnidades: TArray<string>): Boolean;
var
  Id: string;
  Frame: TFormDelProyecto;
begin
  AUnidades := [];
  if F.Tabla.ClaseDeNombre(AClase, Id) then
  begin
    AUnidades := UnidadesDeLaClaseDeId(F, Id);
    Exit(True);
  end;
  Result := FrameDelProyecto(F, AClase, Frame);
  if Result then
    AUnidades := [Frame.Unidad];
end;

type
  { Un insert COMPUESTO (ComponeInsert) y sin preguntar aun al IDE: con lo que lo juzgan
    InsertaEnMemoria (uno) e InsertaJuntos (una tanda en UNA carga, 1.38) }
  TInsertCompuesto = record
    H: TInsertado;                 // su Nombre, su Clase, su Padre y lo del uses
    ClsId: string;                 // la identidad de su clase en la tabla
    Pedida: string;                // ...y como la escribio el agente (puede llevar su unidad)
    EsFrame, ConTab: Boolean;      // un frame del proyecto; una clase que publica TabOrder
    TabDelAgente: Boolean;         // el TabOrder lo dio el agente (props)
    Lineas: TArray<string>;        // el form con su bloque, ultimo hijo de su padre...
    Ini, Largo: Integer;           // ...y donde esta en el
    PasNuevo: string;              // la unidad con su campo y la unidad de su clase
    FormDeAntes, PasDeAntes: string; // el form y la unidad sin el
  end;

{ El campo de ANombre, de clase AClase, en la clase del form de APas, donde lo pone el IDE, y en
  el uses de su interfaz la unidad de su clase (APedida, como la escribio el agente: el nombre
  corto de una que declaran dos unidades no dice cual) y las que registran su presentacion estilada:
  sin ellas el campo no compila o FMX no lo pinta (un TStringGrid sin FMX.Grid.Style: V69), y la
  clausula que no las deja poner niega el insert. "Ya esta", por EL juez de dcc, con los ambitos
  de SU proyecto (V79), en EL compositor del uses de un insert (PonEnElUses) }
function PonSuCampo(const F: TFormEnEdicion; const ANombre, AClase, APedida: string; var APas: string;
  var AH: TInsertado): string;
var
  Detras: Integer;
  Sangria: string;
  Unidades, Pendientes: TArray<string>;
begin
  var Propia: Boolean;
  var UPas := PasLeido(F, APas, Propia);
  try
    SitioDelCampo(UPas.Clase(ClaseEnSuUnidad(F.Dfm, F.Doc.Root.ClassName_)), SplitToLines(APas), Detras, Sangria);
  finally
    if Propia then
      UPas.Free;
  end;
  // la linea del campo, por el compositor de todos: las demas con su salto, la nueva con el dominante
  APas := CambiaLineasEnSuTexto(APas, Detras + 1, 0, [Sangria + LineaDeCampo(ANombre, AClase)], SaltoDominante(APas));
  UnidadesDeLaClase(F, APedida, Unidades);
  Result := PonEnElUses(F, APas, Unidades, AH, Pendientes);
  if Result <> '' then
    Result := Result + MsgFmt(SF_DESIGNER_INSERT_TRAS_USES_FMT, [string.Join(', ', Pendientes)]);
end;

{ UN insert sobre el form ABIERTO F (AbreFormParaJuzgar), EN MEMORIA y con
  todos sus jueces: la clase, el padre (un heredado sin bloque recibe el suyo),
  el nombre, el campo y el uses de la unidad, el bloque como lo deja el IDE (sus
  propiedades por su escritor, su sitio entre los hermanos por el juez del
  orden). F.Doc y F.PasTexto quedan como quedaria todo: el siguiente insert de
  una tanda se aplica sobre ellos (su padre puede ser uno de antes) y la
  escritura sale de ellos. '' y AH, o la negativa (y entonces F no vale para
  escribir). Era el cuerpo de InsertaComponente (C4 de la 1.29) }
function InsertaEnMemoria(var F: TFormEnEdicion; const AClase, AComponente, AParent, AProps: string;
  out AH: TInsertado): string; forward;

{ ...hasta donde se le pregunta al IDE: sus jueces de aqui (la clase, el padre, el nombre, cada
  propiedad por la tabla y, lo que ella no juzga, por el cargador), su bloque y su campo. Lo
  de uno y lo de una tanda (InsertaJuntos) se compone aqui }
function ComponeInsert(var F: TFormEnEdicion; const AClase, AComponente, AParent, AProps: string;
  out AC: TInsertCompuesto): string;
var
  Padre: TStyleObj;
  ClsId, Clase, Nombre, Ind, Texto: string;
  Bloque, DfmLineas: TArray<string>;
  UPas: TUnidadPas;
  Cls: TTipoPas;
  Ini, FinBloque: Integer;
  Props, Valores: TArray<string>;
  Infos: TArray<TValorPuesto>;
  NotaLector: string;
begin
  AC := Default(TInsertCompuesto);
  if AClase.Trim = '' then
    Exit(MsgText(SR_DESIGNER_NEED_CLASS));
  // las propiedades iniciales, lo que se mira sin abrir nada (3.10)
  if AProps.Trim <> '' then
  begin
    Result := ParesDeProps(AProps, Props, Valores);
    if Result <> '' then
      Exit;
  end;
  // un frame en si mismo no llega al juez: FrameDelProyecto busca otro que el propio
  if MismoIdentificador(AClase.Trim, ClaseEnSuUnidad(F.Dfm, F.Doc.Root.ClassName_)) and (RaizDeDesigner(F.Dfm) = rdFrame) then
    Exit(MsgFmt(SR_DESIGNER_INSERT_FRAME_CICLICO_FMT, [AClase.Trim, MsgFmt(SF_DESIGNER_ES_ESTE_FRAME_FMT, [AClase.Trim])]));
  // la clase: de la tabla del Delphi activo, y un control; o un frame de SU proyecto,
  // que la tabla no tiene, con lo que publica un TFrame (V77 de la 1.24)
  var Frame: TFormDelProyecto;
  var EsFrame := not F.Tabla.ClaseDeNombre(AClase.Trim, ClsId) and
    FrameDelProyecto(F, AClase.Trim, Frame) and F.Tabla.ClaseDeNombre(IdDelFrame(F.EsFmx), ClsId);
  if not EsFrame and not F.Tabla.ClaseDeNombre(AClase.Trim, ClsId) then
    Exit(ClaseQueNoEsta(F.Tabla, AClase.Trim, F.Marco, F.TablaAnterior) +
      MsgFmt(SF_DESIGNER_INSERT_SIN_TABLA_FMT, [MsgText(SF_DESIGNER_A_MANO)]));
  Clase := (if EsFrame then Frame.Clase else F.Tabla.Classes[ClsId]);
  // un control, o un componente NO visual (un dataset, un timer, una lista de
  // imagenes: 1.32.0; los de FireDAC se metian a mano, informe de campo): ese va en
  // el form mismo, donde lo deja el IDE caiga donde caiga, sin padre, sin pestana
  // y detras de los demas (lo escribe el ultimo: medido en los Samples, 124 de 128
  // forms VCL). Lo que no es un componente, no; ni la raiz de un disenador (un form
  // FMX, un data module) ni un objeto 3D de FMX (un control para FMX: IControl), que
  // antes de la 1.32.0 ya se negaban (revisor). El que vive DENTRO de otro (un
  // TField en su dataset, un TMenuItem en su menu, una animacion FMX en su control) va donde pide
  // parent=, y si alli se queda lo dice su clase, abajo (PARENTOF=; E1 de la 1.39)
  var NoVisual := not EsFrame and not F.Tabla.Desciende(ClsId, IdDelControl(F.EsFmx));
  // (por LA regla de que clase va en un form: NoEsDeUnForm) uno 3D de FMX va dentro de un
  // TViewport3D o en un form 3D: a mano, como antes; lo demas, su negativa
  if NoVisual and NoEsDeUnForm(F, ClsId) then
    if F.Tabla.Desciende(ClsId, ID_FMX_CONTROL3D) then
      Exit(MsgFmt(SR_DESIGNER_INSERT_3D_FMT, [Clase, MsgText(SF_DESIGNER_A_MANO)]))
    else
      Exit(MsgFmt(SR_DESIGNER_INSERT_NO_VISUAL_FMT, [Clase]));
  // un padre heredado sin bloque recibe el suyo, como en el IDE (A16-G1)
  var NotaHeredado := '';
  if AParent.Trim = '' then
    Padre := F.Doc.Root
  else
  begin
    Result := BuscaOPonHeredado(F, AParent, Padre, NotaHeredado);
    if Result <> '' then
      Exit;
  end;
  var Dentro := NoVisual and (Padre <> F.Doc.Root);
  if Dentro then
  begin
    // (en un frame en linea no: lo suyo es del frame, como un control)
    Result := DentroDeUnFrame(Padre);
    if Result <> '' then
      Exit;
  end;
  if not NoVisual then
  begin
    Result := PadreQueNoVale(F, Padre, False, ClsId);
    if Result <> '' then
      Exit;
  end;
  // la unidad: el nombre libre, el campo y el uses
  var Propia: Boolean;
  UPas := PasLeido(F, F.PasTexto, Propia);
  try
    Cls := UPas.Clase(ClaseEnSuUnidad(F.Dfm, F.Doc.Root.ClassName_));
    // el nombre que se pide, con las reglas del renombrado; si no, el del IDE
    if AComponente.Trim <> '' then
    begin
      Result := NombreQueNoVale(F, Cls, AComponente, nil, Nombre);
      if Result <> '' then
        Exit;
    end
    else
    begin
      // (el nombre lo pone el servidor: tampoco uno que ya use un form que hereda de este)
      Nombre := NombreLibre(F.Doc, Cls, Clase, NombresHeredados(F, Cls) + NombresDeLosQueHeredan(F, Cls));
      Result := NombreQueLaCodificacionNoLleva(F, Nombre);
      if Result <> '' then
        Exit;
    end;
  finally
    if Propia then
      UPas.Free;
  end;
  // su campo y la unidad de su clase: sin ella no hay campo que compile, y se niega
  AC.PasNuevo := F.PasTexto;
  AC.Pedida := AClase.Trim;
  Result := PonSuCampo(F, Nombre, Clase, AC.Pedida, AC.PasNuevo, AC.H);
  if Result <> '' then
    Exit;
  // el bloque, con lo minimo que escribe el IDE, ultimo hijo de su padre (su
  // sitio entre los hermanos lo dice el juez del orden, abajo)
  Ind := SangriaDeNivel(Padre.Depth + 1);
  // sus propiedades, un nivel por debajo: por EL nombrador de la sangria (era
  // Ind + '  ' a mano siete veces; C1-6 del revisor de la 1.28)
  var IndProp := SangriaDeNivel(Padre.Depth + 2);
  // cada linea por sus compositores (Lsp.DesignerBin): la de objeto, la de
  // una propiedad, el literal, el flotante
  Bloque := [Ind + ComponeLineaDeObjeto((if EsFrame then 'inline' else 'object'), Nombre, Clase)];
  // su sitio por LA regla de set y el lint (SitioFmxDeLeftTop): Position.X/Y
  // en un control FMX, Left/Top en la VCL (lo decidia aqui un if propio;
  // C1-7 del revisor de la 1.28). Uno no visual, en VCL y en FMX, guarda Left/Top
  // (su DesignInfo: SitioFmxDeLeftTop no le da Position), en un sitio libre; el que vive dentro de otro,
  // ninguno: de unos 1.500 en los 669 forms de los Samples, ni uno (medido el 27-dic-2026)
  var SitioX := SitioFmxDeLeftTop(F.Tabla, F.EsFmx, ClsId, 'Left');
  var SitioY := SitioFmxDeLeftTop(F.Tabla, F.EsFmx, ClsId, 'Top');
  var PosX := INSERT_X;
  var PosY := INSERT_Y;
  if NoVisual and not Dentro then
    SitioDeNoVisual(F, PosX, PosY);
  // ...y ninguno un control FMX que no publica Position (un TMultiView): se escribia igual, y ni el IDE abria el form
  // ni un programa lo creaba ("Property Position.X does not exist", medido el 1-ene-2027)
  if Dentro or ((SitioX <> '') and not Publica(F.Tabla, ClsId, SitioX.Substring(0, SitioX.IndexOf('.')))) then
    // sin sitio propio
  else if SitioX <> '' then
    Bloque := Bloque + LineasDePropiedad(IndProp, SitioX, [FlotanteFmx(INSERT_X)]) +
      LineasDePropiedad(IndProp, SitioY, [FlotanteFmx(INSERT_Y)])
  else
    Bloque := Bloque + LineasDePropiedad(IndProp, 'Left', [IntToStr(PosX)]) +
      LineasDePropiedad(IndProp, 'Top', [IntToStr(PosY)]);
  // su texto, con su nombre, si su SetName lo hace: EL juez
  // (PropiedadesDeTexto, el mismo del renombrado)
  Texto := '';
  var Textos := PropiedadesDeTexto(F.Tabla, F.EsFmx, ClsId);
  if Length(Textos) = 1 then
    Texto := Textos[0];
  if not F.EsFmx and (Texto <> '') then
    Bloque := Bloque + LineasDePropiedad(IndProp, Texto, TrozosDeLiteral(Nombre));
  // el TabOrder: el ultimo del tabulador de su padre, el que diga el juez
  // (abajo, DondeLoDejaElIde, que le pregunta SIN esta linea); el propio,
  // el que lleva el bloque, si no contesta o si su escritor no lo escribe
  var ConTab := Publica(F.Tabla, ClsId, 'TabOrder');
  if ConTab then
    Bloque := Bloque + LineasDePropiedad(IndProp, 'TabOrder', [IntToStr(SiguienteTabOrder(F.Doc, Padre))]);
  if F.EsFmx and (Texto <> '') then
    Bloque := Bloque + LineasDePropiedad(IndProp, Texto, TrozosDeLiteral(Nombre));
  Bloque := Bloque + [Ind + 'end'];
  // el form y la unidad de ANTES de este insert, el SIN de LoQueHizoEnOtros (abajo):
  // con props, PonEnMemoria deja F.Doc con el bloque ya dentro
  AC.FormDeAntes := F.Doc.TextoDe(F.Doc.Lines);
  AC.PasDeAntes := F.PasTexto;
  DfmLineas := Copy(F.Doc.Lines);
  Ini := Padre.EndLine - 1;
  Insert(Bloque, DfmLineas, Ini);
  FinBloque := Ini + High(Bloque);
  // el nombre del padre AHORA: Reparsea (abajo) libera los objetos leidos
  var NombrePadre := NombreDe(Padre);
  // las propiedades iniciales sobre el bloque nuevo, EN MEMORIA, cada una
  // juzgada como la juzga set (PonEnMemoria) y todo o nada con el resto
  // (3.10 de la 1.18.0: Hermes replicaba un form a golpe de insert + set)
  if Length(Props) > 0 then
  begin
    F.Doc.SetLines(DfmLineas);
    F.Doc.Reparsea;
    SetLength(Infos, Length(Props));
    for var I := 0 to High(Props) do
    begin
      Result := PonEnMemoria(F, Nombre, Props[I], Valores[I], Infos[I]);
      if Result <> '' then
        Exit(MsgFmt(SR_DESIGNER_PROPS_ENTRADA_FMT, [I + 1, Props[I], Result]));
    end;
    DfmLineas := Copy(F.Doc.Lines);
    Result := CargaLoPuesto(F, Nombre, Infos, NotaLector);
    if Result <> '' then
      Exit;
    var Nuevo := ObjetoPorNombre(F.Doc, Nombre);
    if Nuevo <> nil then
      FinBloque := Nuevo.EndLine - 1;
  end;
  // un TabOrder que puso el agente (props) es suyo: el juez lo ve y se queda
  for var P in Props do
    if SameText(P.Trim, 'TabOrder') then
      AC.TabDelAgente := True;
  AC.ClsId := ClsId;
  AC.EsFrame := EsFrame;
  AC.ConTab := ConTab;
  AC.Lineas := DfmLineas;
  AC.Ini := Ini;
  AC.Largo := FinBloque - Ini + 1;
  AC.H.Nombre := Nombre;
  AC.H.Clase := Clase;
  AC.H.NoVisual := NoVisual;
  AC.H.Dentro := Dentro;
  AC.H.Padre := NombrePadre;
  AC.H.Props := Props;
  AC.H.Infos := Infos;
  AC.H.NotaHeredado := NotaHeredado;
  AC.H.NotaLector := NotaLector;
  AC.H.SitioX := SitioX;
  AC.H.EsPagina := not F.EsFmx and F.Tabla.Desciende(ClsId, ID_VCL_TABSHEET);
end;

{ De lo que un juez salto, lo primero que no dice de quien era (Default si nada): con el componente sin escribir,
  lo que dijo su lector o su padre de el }
function SaltoSinDuenoDe(const AIgnoradas: TArray<TIgnorada>): TIgnorada;
begin
  Result := Default(TIgnorada);
  for var Ig in AIgnoradas do
    if Ig.Componente = '' then
      Exit(Ig);
end;

{ Si el lector del IDE ya saltaba ASalto, sin dueno, en el form de ANTES del insert: un ancestro que no carga, un
  recurso que falta - no es del control nuevo. Sin respuesta no se sabe, y no se niega por ello. Una carga mas del
  ayudante, solo cuando el nuevo no salio escrito y su lector salto algo }
function YaLoSaltabaSinEl(const F: TFormEnEdicion; const AFormDeAntes, APasDeAntes, ASalto: string): Boolean;
begin
  var R := JuicioDeLaCarga(F.Dfm, AFormDeAntes, F.Doc.Encoding, '', APasDeAntes, F.JuzgandoDesde);
  if R.Fallo <> '' then
    Exit(True);
  for var Ig in R.Ignoradas do
    if (Ig.Componente = '') and (Ig.Texto = ASalto) then
      Exit(True);
  Result := False;
end;

{ LA pregunta de si un control puede ir en ese padre, para insert y para set parent= (que no la hacia: rev8 de la
  1.38): la negativa si el juez leyo el form con el dentro, no lo escribio y salto algo sin dueno (ASalto) que SIN
  el no saltaba; '' si no. Lo dijo su lector - con el, el form no carga: DSGN-279 - o su padre al soltarselo -
  carga, y el IDE lo quita al guardar: DSGN-280 }
function NoCargaConEl(const F: TFormEnEdicion; const ASalto: TIgnorada; const AFormDeAntes, APasDeAntes, AClase,
  APadre: string): string;
begin
  Result := '';
  if (ASalto.Texto = '') or YaLoSaltabaSinEl(F, AFormDeAntes, APasDeAntes, ASalto.Texto) then
    Exit;
  if EsDeAlSoltarlo(ASalto) then
    Result := MsgFmt(SR_DESIGNER_PADRE_NO_LO_QUIERE_FMT, [AClase, APadre, ASalto.Texto])
  else
    Result := MsgFmt(SR_DESIGNER_NO_CARGA_CON_EL_FMT, [AClase, APadre, ASalto.Texto]);
end;

{ LA pregunta de donde vive uno NO visual, para insert y para set parent=: '' si se queda en
  APadre, por lo que dijo SU clase leida alli por el lector del IDE (ADicho, PARENTOF=). En el form, o DENTRO del que
  se pide y no en otro sitio: un TMenuItem en un panel no queda en ninguno, un TTimer se queda en el form (E1 de la
  1.39; hasta ella, el que vive dentro de otro se negaba siempre) }
function NoViveAhi(const AClase, APadre, ARaiz: string; const ADicho: TDelSoltado): string;
begin
  Result := '';
  if MismoIdentificador(APadre, ARaiz) then
  begin
    if ADicho.ViveDentro and not MismoIdentificador(ADicho.SuPadre, ARaiz) then
      Result := MsgFmt(SR_DESIGNER_NO_VISUAL_DENTRO_FMT, [AClase]);
  end
  else if not ADicho.ViveDentro then
    Result := MsgFmt(SR_DESIGNER_NO_VISUAL_EN_EL_FORM_FMT, [AClase, ARaiz, APadre])
  // (...y escrito por el: su padre es quien lo guarda)
  else if ADicho.SinEscribir or not MismoIdentificador(ADicho.SuPadre, APadre) then
    Result := MsgFmt(SR_DESIGNER_NO_SE_QUEDA_DENTRO_FMT, [AClase, APadre]);
end;

function InsertaEnMemoria(var F: TFormEnEdicion; const AClase, AComponente, AParent, AProps: string;
  out AH: TInsertado): string;
var
  C: TInsertCompuesto;
begin
  AH := Default(TInsertado);
  // el de la entrada anterior de una tanda no vale para esta (LoQueHizoEnOtros)
  F.EscritoDelSoltado := Default(TEscritoPorElJuez);
  Result := ComponeInsert(F, AClase, AComponente, AParent, AProps, C);
  if Result <> '' then
    Exit;
  AH := C.H;
  var PasNuevo := C.PasNuevo;
  var DfmLineas := C.Lineas;
  // donde lo deja el IDE entre sus hermanos, no siempre el ultimo (3.11: el
  // juez del orden; la VCL escribe un TLabel delante de los TButton)
  var TabDelIde: Integer;
  // ...y con la unidad como quedara: un frame del proyecto solo se toma si el uses
  // lo nombra, y en un insert lo nombra la propuesta, no el disco (dirigido de
  // Hermes de la 1.24, punto 2: DSGN-145 en cada frame). Uno no visual tambien: la
  // VCL lo escribe detras de los controles, pero un form FMX escribe primero sus
  // hijos - un TTimer de FMX tiene la form por Parent - y luego los componentes sin
  // padre (TCommonCustomForm.GetChildren): el nuevo no siempre es el ultimo
  // (revisor de la 1.32.0)
  TabDelIde := -1;
  // (un frame, con lo de su sitio: solo pasa por este juez, y sin ello no iba detras de los de su lado)
  DfmLineas := DondeLoDejaElIde(F, DfmLineas, AH.Nombre, AH.Padre, C.Ini, C.Largo, C.ConTab and not C.TabDelAgente,
    AH.NotaOrden, TabDelIde, PasNuevo, (if C.EsFrame then SinSitioEn(AH.Nombre, PropsDe(AH.Infos)) else ''));
  if C.EsFrame and (AH.NotaOrden = '') then
    PonSuSitioDelJuez(F, DfmLineas, AH.Nombre, PropsDe(AH.Infos));
  // solo un frame cierra un ciclo: un control en un form que ya lo tenia no es culpable
  if C.EsFrame and (F.FrameCiclico <> '') then
    Exit(MsgFmt(SR_DESIGNER_INSERT_FRAME_CICLICO_FMT, [AH.Clase, F.FrameCiclico]));
  // el segundo juez, abajo, puede tardar otro tanto: si ya no se va a escribir, ahora
  Result := JuezQueTardo(F);
  if Result <> '' then
    Exit;
  if C.ConTab and not C.TabDelAgente and (TabDelIde >= 0) then
    PonSuTabOrder(F, DfmLineas, AH.Nombre, TabDelIde);
  // sus propiedades como las guarda el escritor del IDE (1.22.1: el tamano
  // del constructor, su orden); el bloque cambia de largo y se vuelve a medir
  var NoGuarda: TArray<string>;
  var Otras: TArray<TGuardadaComo>;
  // ...soltado como el disenador si tiene TabOrder, como el juez del orden
  // (DondeLoDejaElIde): su F.EscritoConLoPuesto es el CON de abajo. Tambien con el
  // TabOrder del agente: viaja como lo puesto (--set) y el ayudante lo pone DESPUES
  // de soltarlo, como el Inspector; sin soltarlo, un TTabItem no pasaba a ser la
  // pestana activa (K11 del cierre de la 1.32.0). Uno no visual, soltado siempre: el
  // juez repite con el form cargado el aviso de su creacion (Notification), y el form
  // hace lo suyo - el Menu de un TMainMenu (1.32.0)
  // Y a sus editores de seleccion, lo que piden (insert es quien suelta)
  DfmLineas := ConLasPropiedadesDelIde(F, DfmLineas, AH.Nombre, PropsDe(AH.Infos), AH.NotaIde, NoGuarda, Otras,
    not AH.NoVisual, (if AH.NoVisual or C.ConTab then AH.Nombre else ''), PasNuevo, True);
  // un control con el que el form, leido por el IDE, NO CARGA: no sale escrito y su lector salto algo sin dueno que
  // SIN el no saltaba (un TButton en un TCategoryPanelGroup, "Only CategoryPanels can be inserted..."; el quinto
  // de una rejilla fija; una clase que no se deja crear). Se escribia igual, con la frase dentro de una nota de
  // orden, y contestaba ok: un programa no creaba ese form (revisor de la 1.38; la 1.37, igual). Lo que el form
  // ya saltaba antes - un ancestro que no carga - no es de el, y sigue por donde iba
  if not AH.NoVisual and not C.EsFrame and F.DelSoltado.SinEscribir then
  begin
    Result := NoCargaConEl(F, F.DelSoltado.SaltoSinDueno, C.FormDeAntes, C.PasDeAntes, AH.Clase, AH.Padre);
    if Result <> '' then
      Exit;
  end;
  // uno no visual, donde vive segun SU clase (NoViveAhi); sin el juez no se sabe, y no se pone
  // (el juicio que no llego a tiempo se dice como tal: en una tanda, su nota de cuantos
  // cupieron; DSGN-211 lo tapaba - revisor de la 1.32.0)
  if AH.NoVisual then
  begin
    Result := JuezQueTardo(F);
    if Result <> '' then
      Exit;
  end;
  if AH.NoVisual then
    if not F.DelSoltado.ConocioLaClase then
      Exit(MsgFmt(SR_DESIGNER_NO_VISUAL_SIN_JUEZ_FMT, [AH.Clase, MsgText(SF_DESIGNER_A_MANO),
        (if F.DelSoltado.PorQueNo <> '' then F.DelSoltado.PorQueNo else MsgText(SF_DESIGNER_IDE_SIN_ORDEN))]))
    else
    begin
      Result := NoViveAhi(AH.Clase, AH.Padre, NombreDe(F.Doc.Root), F.DelSoltado);
      if Result <> '' then
        Exit;
    end;
  // las unidades que piden los editores de seleccion de su clase, como las pone el IDE
  // al soltarlo (RequiresUnits: los tipos de sus eventos; un TDBGrid pide Data.DB), en
  // todo insert; lo que no se pudo, en su nota (1.32.0). Un frame del proyecto no: el
  // juez de propiedades no lo juzga (su bloque inline es del frame) ni se le pregunta,
  // y DSGN-214 diria que no contesto (revisor de la 1.32.0)
  if not C.EsFrame then
    ConLasUnidadesQuePide(F, F.DelSoltado, AH.Clase, PasNuevo, AH);
  // ...y las de su cadena, que el IDE pone al guardar el form (W12 de la 1.35)
  ConLasUnidadesDeSuCadena(F, C.ClsId, PasNuevo, AH);
  for var I := 0 to High(AH.Infos) do
    MarcaLoQueGuarda(F, AH.Nombre, AH.Infos[I], NoGuarda, Otras);
  // ...y lo que soltarlo hizo en OTROS componentes, como en el IDE: un TTabItem
  // en un TTabControl pasa a ser su pestana activa (1.31), el vecino alClient de
  // un alTop se realinea (1.32). CON: el juez de propiedades de arriba, que lo
  // suelta como el disenador con lo puesto por el Inspector (--new lo escala al PPI
  // del form, lo puesto va tras la carga, --dropped si el IDE le da su TabOrder, y
  // la unidad como quedara) - el MISMO que escribe su bloque -; un frame, que ese
  // juez no juzga ni escala, el del orden. Uno no visual no mueve a nadie, pero
  // su creacion avisa al form y a los suyos: con la raiz (un TMainMenu pone el Menu
  // del form; medido en Vcl.Forms, TCustomForm.Notification, 1.32.0), y solo en un
  // form: el ayudante lee un data module en una form oculta, y lo que ella haga
  // (Menu = MainMenu1) no es de un TDataModule (revisor de la 1.32.0). SIN: el form
  // y la unidad de ANTES de este insert (FormDeAntes), otro juez que
  // LoQueHizoEnOtros pide solo si hay algo que contar - el F.Doc de aqui, con props,
  // ya lleva el bloque y realineaba en los dos lados (sonda_orden) -. Medido el
  // 6-dic-2026 a 120 PPI (sonda_ppi): el del orden carga el nuevo sin escalar y
  // dejaba al vecino alClient en 41 con el panel escrito a 51; este, en 51
  DfmLineas := LoQueHizoEnOtros(F, DfmLineas, (if C.EsFrame then F.EscritoDelSoltado else F.EscritoConLoPuesto),
    SinSoltarlo(F.Dfm, C.FormDeAntes, F.Doc.Encoding, C.PasDeAntes, F.JuzgandoDesde),
    [AH.Nombre], AH.EnOtros, AH.QuitadasEnOtros, AH.NoVisual and (RaizDeDesigner(F.Dfm) = rdForm));
  // el form y la unidad como quedarian: de ellos sale la escritura, y sobre
  // ellos se aplica el siguiente de una tanda
  F.Doc.SetLines(DfmLineas);
  F.Doc.Reparsea;
  F.PasTexto := PasNuevo;
end;

{ La respuesta de UN insert ya escrito (AH) con el form como quedo (F.Doc) y la
  unidad (F.PasTexto): donde quedo su bloque y su campo, como guardo su escritor
  lo puesto y su nota; ALint, lo que el lint dice tras la escritura (nil en una
  tanda, que lo dice una vez). Quien llama libera el objeto }
function RespuestaDeInsertado(const F: TFormEnEdicion; const AH: TInsertado;
  const ALint: TArray<string>; AConBloque: Boolean): TJSONObject;
var
  Ini, FinBloque, LineaCampo: Integer;
  ConSitio: Boolean;
  Alineado: string;
  UPas: TUnidadPas;
  Cls: TTipoPas;
begin
  // y si guardo su posicion: sin ella no hay 10,10 que decir (una pagina);
  // y su Align, que lo coloca (V68)
  Ini := 0;
  FinBloque := 0;
  ConSitio := True;
  Alineado := '';
  var Puesto := ObjetoPorNombre(F.Doc, AH.Nombre);
  if Puesto <> nil then
  begin
    Ini := Puesto.StartLine - 1;
    FinBloque := Puesto.EndLine - 1;
    F.Doc.ValorDe(Puesto, IfThen(AH.SitioX <> '', AH.SitioX, 'Left'), ConSitio);
    var HayAlign: Boolean;
    var ValorAlign := F.Doc.ValorDe(Puesto, 'Align', HayAlign);
    if HayAlign then
      Alineado := ValorAlign;
  end;
  // la linea del campo, en la unidad como ha quedado
  LineaCampo := 0;
  var Propia: Boolean;
  UPas := PasLeido(F, F.PasTexto, Propia);
  try
    Cls := UPas.Clase(ClaseEnSuUnidad(F.Dfm, F.Doc.Root.ClassName_));
    if Cls <> nil then
      for var C in Cls.Campos do
        if MismoIdentificador(C.Nombre, AH.Nombre) then
          LineaCampo := C.Linea + 1;
  finally
    if Propia then
      UPas.Free;
  end;
  Result := TJSONObject.Create;
  try
    Result.AddPair('inserted', AH.Nombre);
    Result.AddPair('class', AH.Clase);
    if AH.NoVisual then
      Result.AddPair('nonVisual', TJSONBool.Create(True));
    Result.AddPair('parent', AH.Padre);
    Result.AddPair('file', F.DfmNombre);
    Result.AddPair('line', TJSONNumber.Create(Ini + 1));
    Result.AddPair('endLine', TJSONNumber.Create(FinBloque + 1));
    if AConBloque then
      PonLista(Result, 'block', BloqueNumerado(F.Doc.Lines, Ini, FinBloque));
    if Length(AH.Infos) > 0 then
    begin
      var Lista := TJSONArray.Create;
      Result.AddPair('props', Lista);
      for var I := 0 to High(AH.Infos) do
      begin
        var Una := TJSONObject.Create;
        Lista.AddElement(Una);
        Una.AddPair('prop', AH.Infos[I].Prop);
        // un componente nuevo no tenia nada antes: lo "de antes" era el bloque
        // que compusimos para soltarlo, nunca escrito ni del IDE (Haiku, 7-dic:
        // "previous 1" de un TabOrder que el IDE guarda en 0). Solo set lo dice
        var Info := AH.Infos[I];
        Info.HabiaAntes := False;
        PonValorPuesto(Una, AH.Nombre, Info);
      end;
    end;
    Result.AddPair('field', AH.Nombre + ': ' + AH.Clase);
    Result.AddPair('fieldAt', Donde(F.PasNombre, LineaCampo));
    if AH.UsesAnadida <> '' then
      Result.AddPair('usesAdded', AH.UsesAnadida);
    if AH.UsesNota <> '' then
      Result.AddPair('usesNote', AH.UsesNota);
    // los editores de seleccion que solo contestan dentro del IDE (1.32.0)
    if AH.NotaEditores <> '' then
      Result.AddPair('unitsNote', AH.NotaEditores);
    if ALint <> nil then
      PonLista(Result, 'lint', ALint);
    // la nota, por lo que guardo su escritor; una pagina dice ademas cual abre; uno no
    // visual, en el form y en que Left/Top (lo de 10,10 y TabOrder no es suyo: revisor
    // de la 1.32.0)
    var Nota: string;
    if AH.Dentro then
      Nota := MsgFmt(SN_DESIGNER_INSERT_DENTRO_FMT, [AH.Padre])
    else if AH.NoVisual and (Puesto <> nil) then
    begin
      // (el que no esta escrito vale 0: TComponent no escribe un 0)
      var HayL, HayT: Boolean;
      var L := F.Doc.ValorDe(Puesto, 'Left', HayL).Trim;
      var T := F.Doc.ValorDe(Puesto, 'Top', HayT).Trim;
      Nota := MsgFmt(SN_DESIGNER_INSERT_NO_VISUAL_FMT, [(if L = '' then '0' else L), (if T = '' then '0' else T)]);
    end
    else if ConSitio or (Alineado <> '') then
    begin
      // el 10,10, salvo que props le diera su sitio o que lo coloque su Align
      // (decia 10,10 de un alineado: V68)
      var Sitio := MsgText(SF_DESIGNER_INSERT_EN_10_10);
      for var P in AH.Props do
        if MatchText(P.Trim, [PropsDeSitio(False).X, PropsDeSitio(False).Y, PropsDeSitio(True).X,
           PropsDeSitio(True).Y]) then
          Sitio := '';
      if Alineado <> '' then
        Sitio := MsgFmt(SF_DESIGNER_INSERT_ALINEADO_FMT, [Alineado]);
      Nota := MsgFmt(SN_DESIGNER_INSERT_FMT, [Sitio]);
    end
    else
      Nota := MsgText(SN_DESIGNER_INSERT_SIN_SITIO_NOTE);
    if AH.EsPagina then
      Nota := Nota + MsgFmt(SF_DESIGNER_INSERT_PAGINA_FMT, [AH.Padre, AH.Nombre]);
    // en una tanda la nota general va una vez (DSGN-197); cada uno, lo suyo
    if AConBloque then
      Result.AddPair('note', Nota);
    if AH.NotaOrden <> '' then
      Result.AddPair('orderNote', AH.NotaOrden);
    if AH.NotaHeredado <> '' then
      Result.AddPair('inheritedNote', AH.NotaHeredado);
    if AH.NotaLector <> '' then
      Result.AddPair('readerNote', AH.NotaLector);
    if AH.NotaIde <> '' then
      Result.AddPair('ideNote', AH.NotaIde);
    PonEnOtros(Result, AH.EnOtros, AH.QuitadasEnOtros);
  except
    Result.Free;
    raise;
  end;
end;

function InsertaComponente(const APath, AClase, AComponente, AParent: string;
  const AProps: string): string;
var
  F: TFormEnEdicion;
  H: TInsertado;
  Antes, AntesPas: TArray<Byte>;
begin
  if AClase.Trim = '' then
    Exit(MsgText(SR_DESIGNER_NEED_CLASS));
  // los bytes que se juzgan (el juez del orden, abajo), leidos con el cerrojo
  Result := AbreFormParaJuzgar(APath, True, True, F, Antes, AntesPas);
  if Result <> '' then
    Exit;
  try
    Result := InsertaEnMemoria(F, AClase, AComponente, AParent, AProps, H);
    if Result <> '' then
      Exit;
    // con el cerrojo: el form y la unidad son los que se juzgaron
    var Texto := F.Doc.TextoDe(F.Doc.Lines);
    var Pas := F.PasTexto;
    Result := EscribeLoJuzgado(F, Antes, AntesPas, Texto, Pas,
      function: string
      begin
        Result := EscribeFormYUnidad(F, Texto, Pas, True);
      end);
    if Result <> '' then
      Exit;
    var Ret := RespuestaDeInsertado(F, H, AvisosDespues(F, Texto), True);
    try
      Result := Ret.ToJSON;
    finally
      Ret.Free;
    end;
  finally
    F.Doc.Free;
  end;
end;

type
  { Una entrada de items: lo que toma un insert suelto }
  TEntradaDeInsert = record
    Clase, Componente, Padre, Props: string;
  end;

const
  { LOS campos de una entrada de items: los que se leen y los que dice DSGN-195 }
  CAMPOS_DE_UN_INSERT: array [0 .. 3] of string = ('classname', 'component', 'parent', 'props');

{ La lista de items (el texto de un [JsonComoTexto], por EL lector de una lista:
  Lsp.Json.ListaJson) en sus filas: un texto por campo de ACampos, en su orden ('' el
  que la entrada no trae). '' y AFilas, o DSGN-195 con por que y AQueEs (lo que es la
  lista de ese comando), sin abrir el form. Cada campo, un texto; uno que no existe se
  niega (lo que no se lee no se ignora en silencio, como EDIT-012 en una tanda). EL
  lector de items de insert y de set (P2 de la 1.32.0) }
function EntradasDeItems(const AItems: string; const ACampos: array of string; const AQueEs: string;
  out AFilas: TArray<TArray<string>>): string;
var
  Lista: TJSONArray;
  Campos: TArray<string>;
begin
  Result := '';
  AFilas := [];
  Campos := [];
  for var C in ACampos do
    Campos := Campos + [C];
  Lista := ListaJson(AItems);
  if Lista = nil then
    Exit(MsgFmt(SR_DESIGNER_ITEMS_FORMA_FMT, [MsgText(SF_DESIGNER_ITEMS_NO_LISTA), AQueEs]));
  try
    if Lista.Count = 0 then
      Exit(MsgFmt(SR_DESIGNER_ITEMS_FORMA_FMT, [MsgText(SF_DESIGNER_ITEMS_VACIA), AQueEs]));
    SetLength(AFilas, Lista.Count);
    for var I := 0 to Lista.Count - 1 do
    begin
      if not (Lista.Items[I] is TJSONObject) then
        Exit(MsgFmt(SR_DESIGNER_ITEMS_FORMA_FMT, [MsgFmt(SF_DESIGNER_ITEMS_NO_OBJETO_FMT, [I + 1]), AQueEs]));
      var Obj := TJSONObject(Lista.Items[I]);
      var OtrasAjenas: TArray<string>;
      var Ajena := ClaveQueNoVa(Obj, Campos, OtrasAjenas);
      if Ajena <> '' then
        Exit(MsgFmt(SR_DESIGNER_ITEMS_FORMA_FMT, [MsgFmt(SF_DESIGNER_ITEMS_CAMPO_FMT,
          [I + 1, Ajena, TambienDesconocidos(OtrasAjenas)]), AQueEs]));
      SetLength(AFilas[I], Length(Campos));
      for var Par in Obj do
      begin
        var Clave := Par.JsonString.Value;
        // un booleano JSON llega como lo escribe Delphi (True, False): el append de
        // set (C1 de la 1.34) y el valor de una propiedad booleana
        var Texto: string;
        if Par.JsonValue is TJSONString then
          Texto := TJSONString(Par.JsonValue).Value
        else if Par.JsonValue is TJSONBool then
          Texto := IfThen(TJSONBool(Par.JsonValue).AsBoolean, 'True', 'False')
        else
          Exit(MsgFmt(SR_DESIGNER_ITEMS_FORMA_FMT, [MsgFmt(SF_DESIGNER_ITEMS_NO_TEXTO_FMT, [I + 1, Clave]), AQueEs]));
        var K := IndexStr(Clave, Campos);
        if K >= 0 then
          AFilas[I][K] := Texto;
      end;
    end;
  finally
    Lista.Free;
  end;
end;

{ ...las de insert, en sus entradas }
function EntradasDeInsert(const AItems: string; out AEntradas: TArray<TEntradaDeInsert>): string;
var
  Filas: TArray<TArray<string>>;
begin
  AEntradas := [];
  Result := EntradasDeItems(AItems, CAMPOS_DE_UN_INSERT,
    MsgFmt(SF_DESIGNER_ITEMS_DE_INSERT_FMT, [string.Join(', ', CAMPOS_DE_UN_INSERT)]), Filas);
  if Result <> '' then
    Exit;
  SetLength(AEntradas, Length(Filas));
  for var I := 0 to High(Filas) do
  begin
    AEntradas[I].Clase := Filas[I][0];
    AEntradas[I].Componente := Filas[I][1];
    AEntradas[I].Padre := Filas[I][2];
    AEntradas[I].Props := Filas[I][3];
  end;
end;

{ Las notas de la respuesta de un lote (items), cada una ENTERA la primera vez y despues solo su
  codigo y que es la de arriba: 10 entradas devolvian 3.900 caracteres de 7.100 repetidos (informe
  de campo de la VM, 22-dic-2026; medido igual en un .fmx y en un .dfm). Solo las que no llevan mas
  dato que el nombre, que ya va en los campos de al lado; las demas dicen algo distinto cada vez y
  no se tocan. En la MISMA respuesta, no en la sesion: quien la lee tiene la entera delante }
procedure NotasUnaVez(AItems: TJSONValue);
var
  Dichas: TArray<string>; // los codigos de las que ya salieron enteras

  function SinDatoPropio(const ANota: string): Boolean;
  begin
    Result := EsMsg(ANota, SN_DESIGNER_IDE_NO_GUARDA_FMT) or EsMsg(ANota, SN_DESIGNER_IDE_GUARDA_OTRO_FMT) or
      EsMsg(ANota, SN_DESIGNER_IDE_LO_CAMBIO_OTRA_FMT) or
      EsMsg(ANota, SN_DESIGNER_IDE_TAMBIEN_ESCRIBE_FMT) or EsMsg(ANota, SN_DESIGNER_CARGA_TAMBIEN_ESCRIBE_FMT) or
      EsMsg(ANota, SN_DESIGNER_EN_OTROS);
  end;

  procedure Recorre(V: TJSONValue);
  begin
    if V is TJSONArray then
      for var E in TJSONArray(V) do
        Recorre(E)
    else if V is TJSONObject then
      for var P in TJSONObject(V) do
        if not (P.JsonValue is TJSONString) then
          Recorre(P.JsonValue)
        else if SinDatoPropio(P.JsonValue.Value) then
        begin
          var Codigo := MsgTag(P.JsonValue.Value);
          if IndexStr(Codigo, Dichas) >= 0 then
            P.JsonValue := TJSONString.Create(MsgFmt(SF_NOTA_COMO_ARRIBA_FMT, [Codigo]))
          else
            Dichas := Dichas + [Codigo];
        end;
  end;

begin
  Dichas := [];
  Recorre(AItems);
end;

{ Si AMsg es que la edicion se quedo sin el tiempo de su cliente: juzgandola (DSGN-185) o esperando su
  turno (DSGN-290). No dice nada de lo que se juzgaba, y nadie lo envuelve en un motivo que si lo diga }
function SinTiempoDelCliente(const AMsg: string): Boolean;
begin
  Result := EsMsg(AMsg, SR_DESIGNER_JUEZ_TARDO_FMT) or EsMsg(AMsg, SR_DESIGNER_ESPERO_SU_TURNO_FMT);
end;

{ La negativa de un LOTE de ATotal entradas que se quedo sin el tiempo del cliente
  (AResult, el DSGN-185 de una entrada, con AJuzgadas a tiempo, o del juicio del form
  entero antes de escribirlas, AJuzgadas = ATotal): DSGN-254, con cuantas caben en una
  llamada por lo que costo cada una (la llamada entera a partes iguales entre las
  juzgadas y la que no cupo; caben las que dejan sitio para el juicio final). Otro
  resultado pasa tal cual, tambien el de la cola (DSGN-290: partir la tanda no la acorta). Los dos lotes del disenador (InsertaVarios, PoneVarios),
  dentro y despues del bucle: DSGN-185 decia "repite la llamada", y repetida tardaba
  igual (C7 de la 1.34, informe de campo; en vivo, la primera version decia las dos cosas).
  APorQueNo: por que cada entrada pidio su propia carga (PoneJuntos), para quitarlo y que la
  tanda entre en una (R5 de la 1.38: sin el, el agente buscaba en el form lo que era de su lista).
  ADelForm: ...o que lo pidio, si no es de su lista y no hay entrada que quitar (informe de campo del
  26-dic-2026: 18 controles, dos veces sin tiempo, y nada decia que no era por ninguno de ellos) }
function LoteSinTiempo(const F: TFormEnEdicion; const AResult: string; ATotal, AJuzgadas: Integer;
  const APorQueNo: string = ''; const ADelForm: string = ''): string;
begin
  Result := AResult;
  if (ATotal < 2) or (F.JuzgandoDesde = 0) or not EsMsg(AResult, SR_DESIGNER_JUEZ_TARDO_FMT) then
    Exit;
  var Pasado := LlevaConLoSuyo(F.JuzgandoDesde);
  var Cada: Int64 := Max(Int64(1), Pasado div (AJuzgadas + 1));
  // menos que el lote (que no cupo), y al menos una; si ni una cabe, la salida de
  // DSGN-185: algo en el form espera al cargar (revisores del cierre de la 1.34)
  var Caben: Int64 := Max(Int64(1), Min(Int64(ATotal - 1), (EsperaDelCliente(ESPERA_DEL_CLIENTE_MS) - 2 * Cada) div Cada));
  Result := MsgFmt(SR_DESIGNER_LOTE_SIN_TIEMPO_FMT, [ATotal, F.DfmNombre, AJuzgadas, Pasado div 1000, Caben]);
  if APorQueNo <> '' then
    Result := Result + MsgFmt(SF_DESIGNER_LOTE_DE_UNA_EN_UNA_FMT, [APorQueNo])
  else if ADelForm <> '' then
    Result := Result + MsgFmt(SF_DESIGNER_LOTE_POR_EL_FORM_FMT, [ADelForm])
  else if Caben <= 1 then
    Result := Result + MsgText(SF_DESIGNER_LOTE_UNA_YA_TARDA);
end;

{ Una tanda de insert (AEntradas) juzgada en UNA carga del form y no en tres por pieza (1.38:
  informe de campo, 217 piezas de una ficha FMX en 1.346 s, y tandas de 4 con el form ya en
  240). Cada pieza se compone como la de un insert suelto (ComponeInsert) sobre lo que dejan
  las anteriores, y a cada juez del IDE - el del orden, el de las propiedades con sus editores,
  el form sin nada - se le pregunta UNA vez por todas. El ayudante las suelta en su orden, cada
  una con lo suyo antes de la siguiente (CadaNuevo): lo que hace quien las pone en el IDE.
  AHechos y AEnOtros (lo que la tanda movio fuera de ella) con F como los deja la de siempre;
  False si no vale y quien llama vuelve al form de antes y las juzga una detras de otra, que es
  quien dice las negativas: una pieza que no pasa sus jueces, un frame o uno no visual (cada
  uno con su juicio), un padre heredado que hay que escribir, o un juez que no contesta por
  todas. APorQueNo, el motivo que el agente puede quitar, y ADelForm, lo que dijo el juez que no
  contesto por todas, para el DSGN-254 }
function InsertaJuntos(var F: TFormEnEdicion; const AEntradas: TArray<TEntradaDeInsert>;
  out AHechos: TArray<TInsertado>; out AEnOtros, AQuitadasEnOtros: TArray<string>;
  out APorQueNo, ADelForm: string): Boolean;
var
  Cs: TArray<TInsertCompuesto>;
  Nombres, Sueltan, Lineas, EnTexto, AlJuez, Sueltas, NoGuarda: TArray<string>;
  Puestas, DeCadaUno, Ordenes: TArray<TArray<string>>;
  Otras: TArray<TGuardadaComo>;
  DelSoltado: TArray<TDelSoltado>;
  SinOrden: TArray<Boolean>; // los que se quedan los ultimos de su padre: donde los deja el IDE no se sabe

  // los que se sueltan: los que publican TabOrder; al juez del orden, sin los que ya lo traen (el del
  // agente, o el que se compuso para uno que se queda el ultimo)
  function LosQueSeSueltan(AConElQueTraen: Boolean): TArray<string>;
  begin
    Result := [];
    for var I := 0 to High(Cs) do
      if Cs[I].ConTab and (AConElQueTraen or not (Cs[I].TabDelAgente or SinOrden[I])) then
        Result := Result + [Cs[I].H.Nombre];
  end;

begin
  Result := False;
  AHechos := nil;
  AEnOtros := [];
  AQuitadasEnOtros := [];
  APorQueNo := '';
  ADelForm := '';
  var N := Length(AEntradas);
  var FormDeAntes := F.Doc.TextoDe(F.Doc.Lines);
  var PasDeAntes := F.PasTexto;
  if F.Leidos = nil then
    F.Leidos := TLeidosDelForm.Create;
  // 1. cada una por sus jueces de aqui, sobre lo que dejan las anteriores
  SetLength(Cs, N);
  Nombres := [];
  SetLength(Puestas, N);
  SetLength(SinOrden, N);
  for var I := 0 to N - 1 do
  begin
    if ComponeInsert(F, AEntradas[I].Clase, AEntradas[I].Componente, AEntradas[I].Padre, AEntradas[I].Props,
       Cs[I]) <> '' then
      Exit;
    if Cs[I].EsFrame or Cs[I].H.NoVisual or (Cs[I].H.NotaHeredado <> '') then
    begin
      APorQueNo := MsgFmt(SF_DESIGNER_TANDA_PIEZA_APARTE_FMT, [Cs[I].H.Nombre]);
      Exit;
    end;
    Nombres := Nombres + [Cs[I].H.Nombre];
    Puestas[I] := PropsDe(Cs[I].H.Infos);
    F.Doc.SetLines(Cs[I].Lineas);
    F.Doc.Reparsea;
    F.PasTexto := Cs[I].PasNuevo;
  end;
  // 2. el juez del orden, una vez: donde queda cada una entre sus hermanos y su TabOrder, sin
  // la linea de las que se sueltan (DondeLoDejaElIde, para muchas)
  Lineas := Copy(F.Doc.Lines);
  Sueltan := LosQueSeSueltan(False);
  var Texto := F.Doc.TextoDe(Lineas);
  for var S in Sueltan do
    Texto := SinSuTabOrder(Texto, S);
  var R := JuicioDeVariosNuevos(F.Dfm, Texto, F.Doc.Encoding, Nombres, Sueltan, F.PasTexto, F.JuzgandoDesde, nil,
    False);
  ADelForm := (if R.Fallo <> '' then R.Fallo else R.Error);
  if ADelForm <> '' then
    Exit;
  F.LeidoPorElJuez := F.LeidoPorElJuez + R.Leidos;
  var Escrito := string.Join(#13#10, R.Escrito);
  SetLength(Ordenes, N);
  for var I := 0 to N - 1 do
  begin
    var Nuestro: TArray<string>;
    var PorQue := OrdenDeLosHijos(R, Texto, Escrito, Nombres[I], Cs[I].H.Padre, Nuestro, Ordenes[I]);
    // en su padre hay uno de una clase sin paquete: donde quedaria entre ellos no se sabe, y se queda el ultimo, con
    // el TabOrder que ya lleva y su nota, como uno suelto (DondeLoDejaElIde). Mandaba la tanda ENTERA de una en una:
    // en un form con uno asi, 18 piezas en 61 cargas y no en 4 (informe de campo del 26-dic-2026, medido)
    SinOrden[I] := EsMsg(PorQue, SR_DESIGNER_ORDEN_SIN_CLASE_FMT);
    if SinOrden[I] then
      Cs[I].H.NotaOrden := NotaDelUltimo(Nombres[I], Cs[I].H.Padre, PorQue)
    else if PorQue <> '' then
    begin
      ADelForm := PorQue;
      Exit;
    end;
  end;
  Sueltan := LosQueSeSueltan(False);
  var PropioE: Boolean;
  var DocE := DocLeido(F, Escrito, PropioE);
  try
    for var I := 0 to N - 1 do
    begin
      if SinOrden[I] then
        Continue;
      // su bloque, donde esta AHORA (las anteriores ya se colocaron)
      var Doc := TStyleDoc.DeTexto(F.Doc.TextoDe(Lineas));
      try
        var O := ObjetoPorNombre(Doc, Nombres[I]);
        if O = nil then
          Exit;
        Cs[I].Ini := O.StartLine - 1;
        Cs[I].Largo := O.EndLine - O.StartLine + 1;
      finally
        Doc.Free;
      end;
      Lineas := ColocaComoElIde(F, Lineas, Nombres[I], Cs[I].H.Padre, Ordenes[I], Copy(Nombres, I + 1, MaxInt),
        Cs[I].Ini, Cs[I].Largo, Cs[I].H.NotaOrden);
      if Cs[I].H.NotaOrden <> '' then
      begin
        ADelForm := Cs[I].H.NotaOrden;
        Exit;
      end;
      if Cs[I].ConTab and not Cs[I].TabDelAgente then
      begin
        var OE := ObjetoPorNombre(DocE, Nombres[I]);
        if (OE = nil) or (TabOrderDe(DocE, OE) < 0) then
          Exit;
        PonSuTabOrder(F, Lineas, Nombres[I], TabOrderDe(DocE, OE));
      end;
    end;
  finally
    if PropioE then
      DocE.Free;
  end;
  F.Doc.SetLines(Lineas);
  F.Doc.Reparsea;
  // 3. el de las propiedades (y los editores de sus clases), una vez, con lo puesto de todas;
  // tampoco con la linea TabOrder de las que se sueltan: leida, deja un hueco en el tabulador
  // de FMX cuando la pieza se aparta para meterla en su turno (medido: con un TRectangle por
  // medio y un TabOrder del agente, 4 y 6 donde van 3 y 4)
  // Las que no se dejan poner sobre el form cargado (un evento, una referencia a otro modulo), en
  // el texto y otra vez: las nombra el ayudante, todas en una (NoPuestas); sin eso, un OnClick
  // mandaba 60 botones de uno en uno (revisor de la 1.38). Y si con los editores no contesta, sin
  // ellos, como uno suelto: se pierden sus unidades, y su nota lo dice
  var Tanda := Default(TJuicioDeLaTanda);
  var EnElTexto: TArray<string> := [];
  var ConEditores := True;
  while True do
  begin
    if not ComponeLaTanda(F, Nombres, Puestas, EnTexto, AlJuez, Sueltas, DeCadaUno, EnElTexto) then
      Exit;
    Texto := F.Doc.TextoDe((if Length(Sueltas) > 0 then AlJuez else EnTexto));
    for var S in Sueltan do
      Texto := SinSuTabOrder(Texto, S);
    var SinSitio: TArray<string> := [];
    for var I := 0 to N - 1 do
      SinSitio := SinSitio + [SinSitioEn(Nombres[I], Puestas[I])];
    Tanda.Juicio := JuicioDeVariosNuevos(F.Dfm, Texto, F.Doc.Encoding, Nombres, LosQueSeSueltan(True), F.PasTexto,
      F.JuzgandoDesde, Sueltas, True, ConEditores, SinSitio);
    if (Tanda.Juicio.Fallo = '') and (Tanda.Juicio.Error = '') then
      Break;
    if (Length(Tanda.Juicio.NoPuestas) > 0) and (Length(EnElTexto) = 0) then
      EnElTexto := Tanda.Juicio.NoPuestas
    else if (Tanda.Juicio.Error = '') and ConEditores then
      ConEditores := False
    else
    begin
      ADelForm := (if Tanda.Juicio.Fallo <> '' then Tanda.Juicio.Fallo else Tanda.Juicio.Error);
      Exit;
    end;
  end;
  F.LeidoPorElJuez := F.LeidoPorElJuez + Tanda.Juicio.Leidos;
  // 4. el bloque de cada una como lo guarda el IDE, de ese juicio
  SetLength(DelSoltado, N);
  for var I := 0 to N - 1 do
  begin
    F.Doc.SetLines(ConLasPropiedadesDelIde(F, F.Doc.Lines, Nombres[I], Puestas[I], Cs[I].H.NotaIde, NoGuarda, Otras,
      True, (if Cs[I].ConTab then Nombres[I] else ''), F.PasTexto, True, @Tanda));
    if Cs[I].H.NotaIde <> '' then
    begin
      ADelForm := Cs[I].H.NotaIde;
      Exit;
    end;
    DelSoltado[I] := F.DelSoltado;
    DelSoltado[I].EditoresPreguntados := ConEditores;
    for var K := 0 to High(Cs[I].H.Infos) do
      MarcaLoQueGuarda(F, Nombres[I], Cs[I].H.Infos[K], NoGuarda, Otras);
  end;
  // 5. lo que la tanda hizo en OTROS, contra el form de antes
  F.Doc.SetLines(LoQueHizoEnOtros(F, F.Doc.Lines, F.EscritoConLoPuesto,
    SinSoltarlo(F.Dfm, FormDeAntes, F.Doc.Encoding, PasDeAntes, F.JuzgandoDesde), Nombres, AEnOtros, AQuitadasEnOtros));
  F.Doc.Reparsea;
  // 6. la unidad, en el orden de una detras de otra: el campo de cada una, la unidad de su clase,
  // las de sus editores y las de su cadena
  F.PasTexto := PasDeAntes;
  SetLength(AHechos, N);
  for var I := 0 to N - 1 do
  begin
    AHechos[I] := Cs[I].H;
    AHechos[I].UsesAnadida := '';
    AHechos[I].UsesNota := '';
    if PonSuCampo(F, Nombres[I], AHechos[I].Clase, Cs[I].Pedida, F.PasTexto, AHechos[I]) <> '' then
      Exit;
    ConLasUnidadesQuePide(F, DelSoltado[I], AHechos[I].Clase, F.PasTexto, AHechos[I]);
    ConLasUnidadesDeSuCadena(F, Cs[I].ClsId, F.PasTexto, AHechos[I]);
  end;
  Result := True;
end;

{ Cuantas de AEntradas, desde ADesde, se juzgan juntas en UNA carga: hasta la primera que pide su propio juicio, un
  frame o uno no visual (el ayudante lo rehace por su constructor, y solo a uno). 0: la de ADesde es una de esas, y va
  sola. Hasta la 1.39, una entre los controles mandaba la lista ENTERA de una en una: tres cargas del form por pieza }
function LasQueVanJuntas(const F: TFormEnEdicion; const AEntradas: TArray<TEntradaDeInsert>; ADesde: Integer): Integer;

  function VaSola(const E: TEntradaDeInsert): Boolean;
  var
    Id: string;
  begin
    // (una clase que la tabla no tiene: un frame del proyecto, o una negativa, que la dice el de uno en uno)
    Result := not F.Tabla.ClaseDeNombre(E.Clase.Trim, Id) or not F.Tabla.Desciende(Id, IdDelControl(F.EsFmx));
  end;

begin
  Result := 0;
  while (ADesde + Result <= High(AEntradas)) and not VaSola(AEntradas[ADesde + Result]) do
    Inc(Result);
end;

{ ALista ("Nombre: Prop = valor", lo que un grupo escribio o quito en otros, LoQueHizoEnOtros) sin las de una propiedad
  que nombra AMas: la tocaron despues, y como queda lo dice esa }
function SinLasDe(const ALista, AMas: TArray<string>): TArray<string>;

  function LaClave(const E: string): string;
  begin
    Result := PrimerTrozo(E, ['=']).Trim;
  end;

begin
  Result := [];
  for var E in ALista do
  begin
    var Otra := False;
    for var M in AMas do
      Otra := Otra or SameText(LaClave(E), LaClave(M));
    if not Otra then
      Result := Result + [E];
  end;
end;

function InsertaVarios(const APath, AItems: string): string;
var
  F: TFormEnEdicion;
  Antes, AntesPas: TArray<Byte>;
  Entradas: TArray<TEntradaDeInsert>;
  Hechos: TArray<TInsertado>;
  EnOtros, QuitadasEnOtros: TArray<string>; // de las que fueron juntas
  PorQueNo, DelForm: string;

  // ACuantas desde ADesde en UNA carga (InsertaJuntos, 1.38). False: no vale, y el form vuelve a como estaba
  function Juntas(ADesde, ACuantas: Integer): Boolean;
  var
    DeEstas: TArray<TInsertado>;
    Otros, Quitadas: TArray<string>;
    Porque, Suyo: string;
  begin
    VaPor(MsgFmt(SF_VA_ENTRADAS_FMT, [ADesde + 1, ADesde + ACuantas, Length(Entradas)]));
    var LineasDeAntes := Copy(F.Doc.Lines);
    var PasDeAntes := F.PasTexto;
    Result := InsertaJuntos(F, Copy(Entradas, ADesde, ACuantas), DeEstas, Otros, Quitadas, Porque, Suyo);
    if Result then
    begin
      for var K := 0 to ACuantas - 1 do
        Hechos[ADesde + K] := DeEstas[K];
      EnOtros := SinLasDe(EnOtros, Otros + Quitadas) + Otros;
      QuitadasEnOtros := SinLasDe(QuitadasEnOtros, Otros + Quitadas) + Quitadas;
      Exit;
    end;
    F.Doc.SetLines(LineasDeAntes);
    F.Doc.Reparsea;
    F.PasTexto := PasDeAntes;
    F.EscritoConLoPuesto := Default(TEscritoPorElJuez);
    PorQueNo := (if PorQueNo <> '' then PorQueNo else Porque);
    DelForm := (if DelForm <> '' then DelForm else Suyo);
  end;

  // ...y una detras de otra, sobre el form y la unidad como los deja la anterior (el padre de una puede ser una de
  // antes), cada una con sus jueces: '' o su negativa
  function UnaTrasOtra(ADesde, ACuantas: Integer): string;
  begin
    Result := '';
    for var I := ADesde to ADesde + ACuantas - 1 do
    begin
      VaPor(MsgFmt(SF_VA_ENTRADA_FMT, [I + 1, Length(Entradas)]));
      Result := InsertaEnMemoria(F, Entradas[I].Clase, Entradas[I].Componente, Entradas[I].Padre,
        Entradas[I].Props, Hechos[I]);
      if Result = '' then
      begin
        // (lo suyo en otros va en su entrada)
        EnOtros := SinLasDe(EnOtros, Hechos[I].EnOtros + Hechos[I].QuitadasEnOtros);
        QuitadasEnOtros := SinLasDe(QuitadasEnOtros, Hechos[I].EnOtros + Hechos[I].QuitadasEnOtros);
        Continue;
      end;
      // sin tiempo: cuantos cupieron, para partir la lista
      // (un lote de una: su DSGN-196 de siempre, abajo)
      if SinTiempoDelCliente(Result) and (Length(Entradas) > 1) then
        Exit(LoteSinTiempo(F, Result, Length(Entradas), I, PorQueNo, DelForm));
      Exit(MsgConCausa(SR_DESIGNER_ITEMS_ENTRADA_FMT, Result, [I + 1, Length(Entradas), Entradas[I].Clase, Result]));
    end;
    VaPor('');
  end;

begin
  // la forma de la lista, antes de abrir nada
  Result := EntradasDeInsert(AItems, Entradas);
  if Result <> '' then
    Exit;
  Result := AbreFormParaJuzgar(APath, True, True, F, Antes, AntesPas);
  if Result <> '' then
    Exit;
  try
    // todo o nada: una negativa, o el plazo del cliente agotado, y no se escribe
    F.Resolutor := ResolutorDeUnidades(F.Pas);
    F.HayResolutor := True;
    PorQueNo := '';
    DelForm := '';
    EnOtros := [];
    QuitadasEnOtros := [];
    SetLength(Hechos, Length(Entradas));
    // por grupos, en su orden: los que van juntos y, entre ellos, los que van solos
    var Desde := 0;
    while Desde <= High(Entradas) do
    begin
      var Cuantas := Max(1, LasQueVanJuntas(F, Entradas, Desde));
      if (Cuantas = 1) or not Juntas(Desde, Cuantas) then
      begin
        Result := UnaTrasOtra(Desde, Cuantas);
        if Result <> '' then
          Exit;
      end;
      Inc(Desde, Cuantas);
    end;
    var Texto := F.Doc.TextoDe(F.Doc.Lines);
    var Pas := F.PasTexto;
    Result := EscribeLoJuzgado(F, Antes, AntesPas, Texto, Pas,
      function: string
      begin
        Result := EscribeFormYUnidad(F, Texto, Pas, True);
      end);
    if Result <> '' then
      Exit(LoteSinTiempo(F, Result, Length(Entradas), Length(Entradas)));
    var Ret := TJSONObject.Create;
    try
      var Nombres := TJSONArray.Create;
      Ret.AddPair('inserted', Nombres);
      var Lista := TJSONArray.Create;
      Ret.AddPair('items', Lista);
      for var H in Hechos do
      begin
        Nombres.Add(H.Nombre);
        Lista.AddElement(RespuestaDeInsertado(F, H, nil, False));
      end;
      NotasUnaVez(Lista);
      Ret.AddPair('file', F.DfmNombre);
      PonAvisosDespues(Ret, F, Texto);
      PonEnOtros(Ret, EnOtros, QuitadasEnOtros);
      Ret.AddPair('note', MsgFmt(SN_DESIGNER_ITEMS_FMT, [Length(Hechos), F.DfmNombre, F.PasNombre]));
      Result := Ret.ToJSON;
    finally
      Ret.Free;
    end;
  finally
    F.Doc.Free;
  end;
end;

{ ---- set ---- }

{ Los componentes que escribe el form ADesigner (RecogeNombres: sin lo de dentro de un frame), sin
  la raiz; [] si no se deja leer, y entonces no se sabe: el lector del IDE lo dira al cargar }
function ComponentesDelForm(const ADesigner: string): TArray<string>;
begin
  Result := [];
  var L := TStringList.Create;
  try
    try
      var Doc := TStyleDoc.DeTexto(LeeTexto(ADesigner, [ltJaula]));
      try
        if Doc.Root <> nil then
          for var H in Doc.Root.Children do
            RecogeNombres(H, L);
      finally
        Doc.Free;
      end;
    except
      L.Clear;
    end;
    Result := L.ToStringArray;
  finally
    L.Free;
  end;
end;

function NombresHeredados(const F: TFormEnEdicion; AClase: TTipoPas): TArray<string>;
var
  Cadena: TCadenaPorElMotor;
  Fichero, Id: string;
  Linea, Salto: Integer;
  T: TTipoPas;
begin
  Result := [];
  if (AClase = nil) or not F.HayPas then
    Exit;
  Cadena := nil;
  // la unidad de la que se lee cada eslabon: la del form, y la que diga el motor despues
  var Propia: Boolean;
  var ULocal := PasLeido(F, F.PasTexto, Propia);
  try
    var UActual := ULocal;
    T := AClase;
    Fichero := F.Pas;
    Salto := 0;
    while True do
    begin
      // una clase de la tabla (TForm, un componente instalado) acaba la
      // cadena: sus campos no son componentes del form
      if (UltimoTrozo(T.Ancestro) = '') or F.Tabla.ClaseDeNombreEscrito(T.Ancestro, Id) then
        Break;
      // una base declarada ANTES en la misma unidad, sin motor, por EL paso de la cadena del
      // juez de la raiz (BaseDeLaMismaUnidad): sin proyecto se cortaba aqui y NombreLibre
      // proponia el Button1 de la base (B4 del revisor del paisaje de la 1.35)
      var Local := BaseDeLaMismaUnidad(UActual, T);
      if Local <> nil then
        T := Local
      else
      begin
        // una base del USUARIO: donde esta la dice el MOTOR, no la carpeta del
        // form (dos TBaseForm en la carpeta: elegia el orden de ficheros, y
        // insert daba el Button1 de la base real a un boton nuevo; 15-oct-2026)
        if Cadena = nil then
        begin
          Cadena := CadenaPara(F.Pas);
          if Cadena = nil then
            Break; // sin ajustes de proyecto no hay motor
        end;
        // por EL recorredor (Lsp.Herencia.Siguiente): el tope de saltos es suyo
        Linea := T.Linea;
        if not Cadena.Siguiente(Fichero, Linea, Salto) then
          Break;
        UActual := Cadena.UnidadDe(Fichero);
        T := Cadena.TipoEn(Fichero, Linea);
        if T = nil then
          Break;
      end;
      // sus campos publicados: los componentes de su form
      for var Campo in T.Campos do
        if not Campo.DeClase and (Campo.Visibilidad in [vpDefecto, vpPublicada]) then
          Result := Result + [Campo.Nombre + '=' + T.Nombre];
      // ...y los de su FORM, tengan o no campo: uno sin campo tambien es suyo, y con el nombre
      // repetido el form que hereda ya no se abre ("A component named X already exists", LC4 de
      // la 1.38, medido)
      var SuForm := DesignerDeUnidad(Fichero, F.EsFmx);
      if (SuForm <> '') and not SameFileName(SuForm, F.Dfm) then
        for var N in ComponentesDelForm(SuForm) do
          Result := Result + [N + '=' + T.Nombre];
    end;
  finally
    Cadena.Free;
    if Propia then
      ULocal.Free;
  end;
end;

{ Los componentes de los forms que HEREDAN del de F, para el nombre que pone el SERVIDOR (un insert sin
  component=): el primero libre del ancestro era el Button1 de un form que hereda de el, y ese form dejaba de
  crearse ("A component named Button1 already exists"; revisor de la 1.38, la 1.37 igual). Los del proyecto que
  lista su unidad, el primero que la lista (como FrameDelProyecto); cuales heredan lo dice la unidad de cada uno
  (Lsp.ProjectUnits.FormsQueHeredanDe). Solo aqui: lee las unidades de los forms del proyecto, y con el nombre dado
  el nombre es del agente, como en el IDE (en los registros de produccion del 22 al 24-dic-2026, 24 piezas de 24 lo
  llevaban). Un proyecto que no se deja leer, como si no estuviera }
function NombresDeLosQueHeredan(var F: TFormEnEdicion; AClase: TTipoPas): TArray<string>;
var
  Proyecto: string;
  Nombres: TArray<string>;
begin
  if F.HayDeLosQueHeredan then
    Exit(F.DeLosQueHeredan);
  Nombres := [];
  if (AClase <> nil) and F.HayPas then
  begin
    Proyecto := '';
    var Pas := F.Pas;
    try
      VisitaProyectosDeLaUnidad(Pas,
        function(P: string): Boolean
        begin
          Proyecto := P;
          Result := False;
        end);
      if Proyecto <> '' then
        for var H in FormsQueHeredanDe(Proyecto, AClase.Nombre, ExtractFileExt(F.Dfm), Pas) do
          for var N in ComponentesDelForm(H.Designer) do
            Nombres := Nombres + [N + '=' + H.Clase];
    except
      // un proyecto que no se deja leer: como si no estuviera
    end;
  end;
  F.DeLosQueHeredan := Nombres;
  F.HayDeLosQueHeredan := True;
  Result := Nombres;
end;

{ La clase contra la que se juzga una propiedad: la del componente; la de un
  frame en linea, si no esta en la tabla (es del proyecto), TFrame - medido
  el 7-oct-2026: su tamano en el form se negaba con DSGN-082; la del form,
  por la primera de su cadena que la tabla conoce (TForm, TFrame...): la suya
  propia no, que un TForm1 de una demo se llama igual. }
function ClaseDeJuezYPropias(const F: TFormEnEdicion; AObj: TStyleObj; out AClsId: string;
  out APropias: TArray<TPropiedadDelUsuario>): string;
begin
  Result := '';
  AClsId := '';
  APropias := [];
  if AObj <> F.Doc.Root then
  begin
    if F.Tabla.ClaseDeNombre(AObj.ClassName_, AClsId) then
      Exit;
    if AObj.EsFrameIncrustado and
       F.Tabla.ClaseDeNombre(IdDelFrame(F.EsFmx), AClsId) then
      Exit;
    Exit(MsgFmt(SR_DESIGNER_CLASE_SIN_TABLA_FMT, [NombreDe(AObj), AObj.ClassName_,
      F.Marco, MsgText(SF_DESIGNER_QUE_PROPIEDADES), MsgText(SF_DESIGNER_VIA_LINEA)]));
  end;
  // la raiz, por su cadena de ancestros: EL recorredor que juzga tambien el
  // lint (Lsp.DesignerMeta); lo que publica una clase del usuario de esa
  // cadena, APropias, lo juzga set por su tipo escrito (HojaDelUsuario)
  if F.HayPas then
  begin
    // (la raiz de una vista FMX lleva una clase que su unidad no declara: la del maestro, B4 de la 1.37)
    AClsId := ClaseDeJuezDeRaiz(F.Tabla, F.Pas, F.PasTexto, ClaseEnSuUnidad(F.Dfm, AObj.ClassName_), APropias);
    if AClsId <> '' then
      Exit;
  end;
  Result := MsgFmt(SR_DESIGNER_CLASE_SIN_TABLA_FMT, [NombreDe(AObj), AObj.ClassName_,
    F.Marco, MsgText(SF_DESIGNER_QUE_PROPIEDADES), MsgText(SF_DESIGNER_VIA_LINEA)]);
end;

function ClaseDeJuez(const F: TFormEnEdicion; AObj: TStyleObj; out AClsId: string): string;
var
  Propias: TArray<TPropiedadDelUsuario>;
begin
  Result := ClaseDeJuezYPropias(F, AObj, AClsId, Propias);
end;

// la propiedad casi bien escrita: la mas parecida del primer trozo, si es una
// y la ruta entera existe con ella (Hint.Color por Font.Color decia, y Hint es
// una cadena); y ninguna si es de la otra plataforma, que ya lo dice el juez
// (PistaDelOtroMarco: Action por Caption en un TButton FMX). DSGN-087 de la 1.20
function ParecidaA(M: TMetaTable; const AClsId, AProp: string): string;
var
  Segs, Nombres: TArray<string>;
  Cand: string;
begin
  Result := '';
  Segs := AProp.Split(['.']);
  // ...ni StyleLookup en un objeto sin estilo: la parecida era StyleName, que
  // no aplica ninguna pieza, y la pista del juez ya dice como seguir (D8)
  if (Length(Segs) = 0) or Publica(M, AClsId, Segs[0]) or
     (PistaDelOtroMarco(M, AClsId, AProp) <> '') or (PistaDeEstilo(M, AClsId, AProp) <> '') then
    Exit;
  Nombres := [];
  for var Par in M.Props do
    if Par.Key.StartsWith(ClaveProp(AClsId, '')) and (Par.Value.Kind <> 'm') then
      Nombres := Nombres + [Par.Value.Name];
  Cand := NombreParecido(Segs[0], Nombres);
  if Cand = '' then
    Exit;
  Segs[0] := Cand;
  if not LlegaALaHoja(M, AClsId, string.Join('.', Segs)) then
    Exit;
  Result := MsgFmt(SF_DESIGNER_QUIZAS_FMT, [string.Join('.', Segs)]);
end;

// los componentes del form que si caben en una propiedad de la clase ATipoId
function LosQueCaben(const F: TFormEnEdicion; const ATipoId: string): string;
var
  L: TStringList;

  procedure Mira(O: TStyleObj);
  var
    Id: string;
  begin
    if (O.ObjName <> '') and (ClaseDeJuez(F, O, Id) = '') and F.Tabla.Desciende(Id, ATipoId) then
      L.Add(O.ObjName);
    if O.EsFrameIncrustado then
      Exit; // lo de dentro es del frame
    for var K in O.Children do
      Mira(K);
  end;

begin
  L := TStringList.Create;
  try
    Mira(F.Doc.Root);
    if L.Count = 0 then
      Exit(MsgText(SF_DESIGNER_NO_CABE_NINGUNO));
    Result := MsgFmt(SF_DESIGNER_CABEN_FMT, [NombresConTope(L)]);
  finally
    L.Free;
  end;
end;

{ El valor no es de los que el cargador acepta para la propiedad, por lo que
  sabe la tabla (nunca una lista de nombres): una referencia, un componente
  de este form de su clase o de una que desciende de ella (el DataSource de
  un TDBGrid, un TDataSource; el FocusControl de un TLabel, un TWinControl);
  lo demas, por la base de su tipo (BaseQueNoCasa: un entero o una constante
  suya, un numero, un caracter, una cadena). Los enumerados y los conjuntos
  ya los juzgo JuzgaPropiedad. }
function TipoQueNoCasa(var F: TFormEnEdicion; AObj: TStyleObj;
  const AProp, AValor: string; const AHoja: TPropRec; out AAviso: string): string;
var
  Toma, Parecida, RefId: string;
  Ref: TStyleObj;
begin
  Result := '';
  if AHoja.Kind = 'c' then
  begin
    AAviso := '';
    // un objeto suyo (Font, Lines), no un componente: no toma un valor, sino
    // sus sub-propiedades, o una lista que set no escribe (la guia era la de
    // una referencia: revision de la 1.17.0). LA regla, en la tabla (1.20)
    if F.Tabla.EsObjetoPropio(AHoja.TypeId) then
    begin
      if F.Tabla.Desciende(AHoja.TypeId, ID_CADENAS) then
        Exit(MsgFmt(SR_DESIGNER_SET_LISTA_FMT, [NombreDe(AObj), AProp, AHoja.TypeName, AProp]));
      Exit(MsgFmt(SR_DESIGNER_SET_TIPO_FMT, [NombreDe(AObj), AProp, AHoja.TypeName,
        MsgText(SF_DESIGNER_TOMA_SUBPROPIEDADES), AValor, '']));
    end;
    // nil la quita (PoneValor: el IDE no la escribe)
    if SameText(AValor, 'nil') then
      Exit;
    // un componente de este form (PopupMenu1), o de otro (Form2.ImageList1)
    if EsIdentificador(AValor, False) then
    begin
      Ref := ObjetoPorNombre(F.Doc, AValor);
      var ClaseRef := '';
      var Conocida := False;
      if Ref <> nil then
      begin
        ClaseRef := Ref.ClassName_;
        Conocida := ClaseDeJuez(F, Ref, RefId) = '';
      end
      else
      begin
        // uno que el texto no tiene puede llegar del ANCESTRO de una form o un
        // frame heredados, sin bloque aqui: lo dice el lector del IDE, que
        // carga la cadena (HeredadoSegunElIde, el de get y set de un heredado).
        // DSGN-098 lo negaba y el inspector del IDE lo ofrece (Hermes en su
        // ficha de sucursal; informe de campo del 3-dic-2026)
        var H: TLoHeredado;
        var Hay := HeredadoSegunElIde(F.Doc, F.Dfm, AValor, H, F.JuzgandoDesde);
        // lo que leyo el lector (el ancestro), para mirarlo otra vez antes de escribir,
        // como BuscaOPonHeredado: si al juez de despues no le quedaba tiempo, un cambio
        // en el ancestro entre medias no se veia (K10 del cierre de la 1.32.0)
        F.LeidoPorElJuez := F.LeidoPorElJuez + H.Leidos;
        if not Hay then
          Exit(MsgFmt(SR_DESIGNER_REFERENCIA_NO_ESTA_FMT, [AValor, F.DfmNombre, NombreDe(AObj), AProp]));
        ClaseRef := H.Cadena[High(H.Cadena)].Clase;
        Conocida := F.Tabla.ClaseDeNombre(ClaseRef, RefId);
      end;
      // de su clase o de una hija, por EL juez de una referencia (el del lint tambien); lo que
      // la tabla no conoce no se juzga
      if Conocida and ReferenciaQueNoCabe(F.Tabla, RefId, AHoja) then
        Exit(MsgFmt(SR_DESIGNER_REFERENCIA_TIPO_FMT, [AValor, ClaseRef, NombreDe(AObj),
          AProp, AHoja.TypeName, LosQueCaben(F, AHoja.TypeId)]));
      Exit;
    end;
    if EsIdentificador(AValor, True) then
      Exit;
    Exit(MsgFmt(SR_DESIGNER_SET_TIPO_FMT, [NombreDe(AObj), AProp, AHoja.TypeName,
      MsgText(SF_DESIGNER_TOMA_COMPONENTE), AValor, '']));
  end;
  Toma := BaseQueNoCasa(F.Tabla, AHoja, AValor, AAviso, Parecida);
  if Toma <> '' then
    Result := MsgFmt(SR_DESIGNER_SET_TIPO_FMT, [NombreDe(AObj), AProp, AHoja.TypeName, Toma,
      AValor, Parecida]);
end;

{ El juez de las lineas del form que guardan un componente (AnalizaImpacto):
  la propiedad AProp de AObj por la tabla; lo que no sabe, si. delete y el
  renombrado EXIGEN la tabla al abrir el form (AbreForm), a proposito: sin
  ella, borrar un Client se llevaba el Align = Client de otro (un enumerado),
  y mientras se genera la respuesta dice que se espere (DSGN-051). Sin tabla
  - ningun llamador hoy -, todo nombre seria referencia. }
{ Si la propiedad de AHoja guarda una REFERENCIA a otro componente: un
  componente ('c'), o un tipo 'o' sin base conocida - una interfaz que guarda
  un componente (el Reader de un TFDBatchMove, el Provider de REST) se escribe
  como su nombre y TReader la resuelve igual (segunda revision de la 1.17.0:
  se quedaba al renombrar). LA regla: la usan el juez de las referencias
  (renombrar, borrar) y set, que solo deja vaciar con nil una de estas (H1 de
  Hermes, 1.18.2). }
function HojaDeReferencia(const ATabla: TMetaTable; const AHoja: TPropRec): Boolean;
begin
  Result := (AHoja.Kind = 'c') or
    ((AHoja.Kind = 'o') and not ATabla.Bases.ContainsKey(ClaveDeIdentificador(AHoja.TypeId)));
end;

function JuezDeReferencias(const F: TFormEnEdicion): TJuezDeReferencia;
var
  Fm: TFormEnEdicion;
begin
  Fm := F;
  Result :=
    function(AObj: TStyleObj; const AProp: string): Boolean
    var
      Id: string;
      Hoja: TPropRec;
      Hay: Boolean;
    begin
      Result := True;
      if (Fm.Tabla = nil) or (ClaseDeJuez(Fm, AObj, Id) <> '') then
        Exit;
      JuzgaPropiedad(Fm.Tabla, Id, AProp, '', Hoja, Hay);
      if Hay and (Hoja.Kind <> '?') then
        Result := HojaDeReferencia(Fm.Tabla, Hoja);
    end;
end;

// Un valor que es una lista '( ... )' o una coleccion '< ... >' (el bloque binario,
// el de las llaves, no): va entero, y puede ocupar varias lineas (P4 y C8 de la 1.32.0)
function EsListaOColeccion(const AValor: string): Boolean;
begin
  var V := AValor.Trim;
  Result := V.StartsWith('(') or V.StartsWith('<');
end;

{ Lo que set mira de una propiedad y su valor antes de abrir nada: el nombre,
  que haya valor y que sea de una linea. '' si vale. }
function PropiedadQueNoVa(const AProp, AValor: string): string;
begin
  Result := '';
  // (o la de un item de una coleccion por su clave, Columns[5].Header.Text: C5 de la 1.34)
  if not EsIdentificador(AProp.Trim, True) and not EsClaveDeItem(AProp) then
    Exit(MsgFmt(SR_DESIGNER_SET_PROP_FMT, [AProp]));
  if AValor.Trim = '' then
    Exit(MsgText(SR_DESIGNER_SET_SIN_VALOR));
  // una lista o una coleccion va entera, en varias lineas si hace falta (P4 y C8)
  if (AValor.Contains(#10) or AValor.Contains(#13)) and not EsListaOColeccion(AValor) then
    Exit(MsgText(SR_DESIGNER_SET_VALOR_LINEA));
end;

{ Si AValor (una lista o una coleccion por su forma: EsListaOColeccion) va como el valor
  ENTERO de una lista o de una coleccion, y no como el texto de una cadena sin comillas
  - un Caption=(beta), un Hint=<ninguno>, que set escribe como cadena desde siempre -.
  Lo dice el TIPO de la propiedad, por la tabla: una lista, si es un TStrings o se
  escribe Prop.Strings; una coleccion, si es un TCollection o, sin la tabla (la clase
  no esta: un sustituto), si tiene la forma de una: < item ... > o <> }
// Si AProp es la lista de otra (Consulta.Strings: su ultimo tramo es Strings), y esa otra
function ListaDe(const AProp: string; out ABase: string): Boolean;
begin
  var P := AProp.LastIndexOf('.');
  Result := (P > 0) and SameText(AProp.Substring(P + 1), 'Strings');
  ABase := (if Result then AProp.Substring(0, P) else AProp);
end;

{ LISTA QUE IMITA A UN JUEZ: la FORMA de una coleccion ('<' y un item, o '<>') para una
  clase que la tabla no tiene - el juez del tipo es la tabla y, sin ella, nadie contesta
  sin cargar el form; lo que se escribe lo juzga despues el conversor del IDE (C4 del
  revisor de la 1.32.0; test_paisaje, LISTAS_QUE_IMITAN) }
function VaComoBloque(const F: TFormEnEdicion; const AClsId, AProp, AValor: string): Boolean;
var
  Hoja: TPropRec;
  HayHoja: Boolean;
  Base: string;
begin
  var V := AValor.Trim;
  var Prop := AProp.Trim;
  if V.StartsWith('(') and ListaDe(Prop, Base) then
    Exit(True);
  HayHoja := False;
  if (F.Tabla <> nil) and (AClsId <> '') then
    JuzgaPropiedad(F.Tabla, AClsId, Prop, '', Hoja, HayHoja);
  if HayHoja and (Hoja.Kind <> '?') then
    Exit((V.StartsWith('(') and F.Tabla.Desciende(LowerCase(Hoja.TypeId), ID_CADENAS)) or
      (V.StartsWith('<') and F.Tabla.Desciende(LowerCase(Hoja.TypeId), ID_COLECCION)));
  Result := TRegEx.IsMatch(V, '^<\s*(item\b|>)', [roIgnoreCase]);
end;

{ Una lista '( ... )' (un TStrings: Lines, Items, SQL...) o una coleccion
  '< item ... end >' (Columns...) con su valor ENTERO, como lo escribe el fichero y en
  varias lineas si hace falta (P4 y C8 de la 1.32.0: se negaban, DSGN-091/092, y el
  agente los escribia a mano con delphi_edit; un informe de campo con la Consulta de
  un dataset). El juez de su forma y de como la escribe el IDE es su conversor de
  forms, en el ayudante de 32 bits (ConversionDelIde: comillas, #N, cortes); el de lo
  que vale para su clase, la carga y el escritor, despues, como cualquier set. Una
  lista va en Prop.Strings: con Prop a secas, si la tabla dice que es un TStrings (que
  vaya como bloque lo decide VaComoBloque). AObj, AClsId: el componente y su clase }
function PonBloqueEnMemoria(var F: TFormEnEdicion; AObj: TStyleObj; const AClsId, AProp, AValor: string;
  out AInfo: TValorPuesto): string;
var
  Hoja: TPropRec;
  HayHoja, Habia: Boolean;
  Salida: TArray<Byte>;
  Clase, Mensaje, Base: string;
  Linea, Ini, Fin: Integer;
begin
  AInfo := Default(TValorPuesto);
  var Prop := AProp.Trim;
  var V := AValor.Trim;
  var EsLista := V.StartsWith('(');
  // de que clase es la propiedad: la de arriba en una lista (Consulta de Consulta.Strings)
  if not EsLista or not ListaDe(Prop, Base) then
    Base := Prop;
  HayHoja := False;
  if (F.Tabla <> nil) and (AClsId <> '') then
    JuzgaPropiedad(F.Tabla, AClsId, Base, '', Hoja, HayHoja);
  if HayHoja and (Hoja.Kind <> '?') then
  begin
    var Tipo := LowerCase(Hoja.TypeId);
    if EsLista and not F.Tabla.Desciende(Tipo, ID_CADENAS) then
      Exit(MsgFmt(SR_DESIGNER_SET_BLOQUE_TIPO_FMT, [NombreDe(AObj), Base, Hoja.TypeName,
        MsgText(SF_DESIGNER_UNA_LISTA)]));
    if not EsLista and not F.Tabla.Desciende(Tipo, ID_COLECCION) then
      Exit(MsgFmt(SR_DESIGNER_SET_BLOQUE_TIPO_FMT, [NombreDe(AObj), Base, Hoja.TypeName,
        MsgText(SF_DESIGNER_UNA_COLECCION)]));
    if EsLista then
      Prop := Base + '.Strings';
  end;
  // su forma, por el conversor del IDE: un form de una linea de propiedad, normalizado
  var Mini := FormDeSonda(LineasDePropiedad(SangriaDeNivel(1), Prop, [V]));
  Result := ConversionDelIde(TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(Mini), True, Salida, Clase,
    Mensaje, Linea);
  if Result <> '' then
    Exit;
  if Mensaje <> '' then
    Exit(MsgFmt(SR_DESIGNER_SET_BLOQUE_NO_FMT, [NombreDe(AObj), Prop, Mensaje]));
  // lo de dentro del objeto, sin la sangria de su raiz: la propiedad y su valor
  var Cuerpo: TArray<string> := [];
  for var L in SplitToLines(TEncoding.UTF8.GetString(Salida)) do
    if L.StartsWith(SangriaDeNivel(1)) then
      Cuerpo := Cuerpo + [Copy(L, Length(SangriaDeNivel(1)) + 1, MaxInt)];
  if (Length(Cuerpo) = 0) or not Cuerpo[0].StartsWith(Prop + ' = ', True) then
    Exit(MsgFmt(SR_DESIGNER_SET_BLOQUE_NO_FMT, [NombreDe(AObj), Prop, string.Join(' ', Cuerpo)]));
  // lo que habia, entero
  var Antes := '';
  if F.Doc.PropLines(AObj, Prop, Ini, Fin) then
    for var K := Ini to Fin do
      Antes := Antes + IfThen(Antes <> '', sLineBreak) + F.Doc.Lines[K].Trim;
  F.Doc.SetPropLineas(AObj, Prop, Cuerpo, Habia);
  var Valor := Copy(Cuerpo[0], Length(Prop) + 4, MaxInt);
  for var K := 1 to High(Cuerpo) do
    Valor := Valor + sLineBreak + Cuerpo[K].Trim;
  AInfo.Prop := Prop;
  AInfo.Valor := Valor;
  AInfo.SinJuez := not HayHoja;
  AInfo.Antes := Antes;
  AInfo.HabiaAntes := Habia;
  F.Doc.Reparsea;
end;

{ Una propiedad de un ITEM de una coleccion, por su clave (Columns[5].Header.Text: la
  que compone Lsp.Styles.ClavesConItems y dicen loadWritten y othersWritten), sobre el
  form abierto: la que YA esta escrita en ese item, con el valor como lo escribe el IDE.
  La clase de un item no la sabe la tabla (su ItemClass lo pone la coleccion al
  ejecutar): que el valor es una cadena lo dice el que ya tiene, como en el fichero, y
  lo que vale para su clase lo juzga el cargador del IDE con el form entero (SinJuez:
  CargaLoPuesto), como toda propiedad que la tabla no juzga. C5 de la 1.34, informe de
  campo: siete rotulos de cuatro rejillas se cambiaron con delphi_edit, o con la
  coleccion entera (11 columnas) para una tilde. }
{ LA cadena de un valor de set como la escribe el IDE: ATexto (su texto, sin comillas) en
  trozos (TrozosDeLiteral: los acentos como #N, de 64 en 64), o la negativa de medio
  caracter (SueltoEnLiteral, contra ATextoAntes, el texto que tenia). Y LA EXCEPCION
  DECLARADA de [Contenido] (Lsp.Attributes): lo que se escribe dentro de un fichero no
  se expande, salvo el TEXTO de un valor de value / props, que si empieza por una
  unidad virtual pasa a la ruta real: un literal de ruta en un form tiene que funcionar
  en ejecucion, y el agente ve las rutas como srvd:\ (delphi_list, el eco de set). La
  puerta solo expandia el valor ENTERO: 'srvd:\x' entre comillas o dentro de props
  llegaba tal cual al .dfm (B-9, 10-oct-2026). El coste: un Caption que empiece por
  srvd:\ a proposito se escribe con la letra. Estaba dos veces en PonEnMemoria y la
  tercera iba a ser la de un item (test_paisaje, C5 de la 1.34). }
function CadenaComoLaEscribeElIde(const ATexto, ATextoAntes: string; out ATrozos: TArray<string>): string;
begin
  ATrozos := [];
  var Texto := ExpandDriveValue(ATexto);
  // medio caracter: el literal lo escribe #N y el codificador no lo ve
  Result := SueltoEnLiteral(Texto, ATextoAntes);
  if Result <> '' then
    Exit;
  ATrozos := TrozosDeLiteral(Texto);
end;

function PonEnItemEnMemoria(var F: TFormEnEdicion; AObj: TStyleObj; const AProp, AValor: string;
  out AInfo: TValorPuesto): string;
var
  Ini, Fin: Integer;
  Texto, Antes: string;
  Trozos: TArray<string>;
  Comillas, WasThere: Boolean;
begin
  AInfo := Default(TValorPuesto);
  AInfo.Prop := AProp.Trim;
  if not F.Doc.PropLines(AObj, AInfo.Prop, Ini, Fin) then
    Exit(MsgFmt(SR_DESIGNER_SET_ITEM_NO_ESCRITA_FMT, [NombreDe(AObj), AInfo.Prop]));
  var V := AValor.Trim;
  // lo que tiene (EL lector del valor entero, ValorDe) y lo que se da: un bloque - una
  // lista, una coleccion o un binario de dentro de un item, o uno como valor - va con la
  // coleccion entera (DSGN-252), y se dice antes que lo de las varias lineas
  var Hay: Boolean;
  Antes := F.Doc.ValorDe(AObj, AInfo.Prop, Hay);
  if EsValorDeBloque(Antes) or EsValorDeBloque(V) then
    Exit(MsgFmt(SR_DESIGNER_SET_ITEM_BLOQUE_FMT, [NombreDe(AObj), AInfo.Prop]));
  if V.Contains(#10) or V.Contains(#13) then
    Exit(MsgText(SR_DESIGNER_SET_VALOR_LINEA));
  Comillas := False;
  // una cadena sigue siendo una cadena: un literal del form se lee y se vuelve a
  // escribir como el IDE (TrozosDeLiteral), y lo que no es un literal es el texto (las
  // comillas las pone set), como en PonEnMemoria con una cadena. Que la propiedad es una
  // cadena lo dice aqui el valor que ya tiene: su tipo lo sabria la clase cargada en el
  // ayudante, que no lo cuenta (declarado; lo que no lea lo niega LoQueSaltaEnUnItem)
  if EsLiteralDeForm(Antes) then
  begin
    if not LeeLiteralDeForm(V, Texto) then
    begin
      Texto := AValor;
      Comillas := True;
    end;
    Result := CadenaComoLaEscribeElIde(Texto, F.Doc.LiteralDe(AObj, AInfo.Prop), Trozos);
    if Result <> '' then
      Exit;
    V := string.Join(' ', Trozos);
  end
  // un literal en una que no lo tenia (un Variant con un numero): escrito como el IDE
  // tambien, como PonEnMemoria (se escribia crudo: ni #N ni la ruta real; revisor de
  // correccion del cierre de la 1.34)
  else if LeeLiteralDeForm(V, Texto) then
  begin
    Result := CadenaComoLaEscribeElIde(Texto, '', Trozos);
    if Result <> '' then
      Exit;
    V := string.Join(' ', Trozos);
  end
  else
  begin
    // lo demas, un valor de una linea que el parser del IDE lee (EL juez de la forma)
    if not ValidStyleValue(V) then
      Exit(MsgFmt(SR_DESIGNER_SET_GRAMATICA_FMT, [V]));
    // un EVENTO de un item (el OnClick de un TButtonItem) por EL juez del set de un
    // evento (JuicioDeManejador; la firma, si la tabla la sabe: de un item no) y la linea
    // por EL de check-binding (EventoDeObjeto: sin clase, por su nombre). Su cargador no
    // lo aplica y se escribia un metodo que no existe (B3 de los revisores del cierre de
    // la 1.34, MEDIDO con un TButtonGroup)
    var Ev, Metodo, Esperada: string;
    if EventoDeObjeto(F.Tabla, '', PropDeSuLinea(AInfo.Prop) + ' = ' + V, Ev, Metodo) then
    begin
      // nil quita el enlace, como en un componente (su linea, por DeleteProp con la clave
      // del item): DSGN-088 lo promete, y en un item se negaba "nil is not declared"
      // (visto en vivo en el cierre de la 1.34)
      if SameText(V, 'nil') then
      begin
        WasThere := F.Doc.DeleteProp(AObj, AInfo.Prop);
        AInfo.Valor := V;
        AInfo.Antes := Antes;
        AInfo.HabiaAntes := WasThere;
        AInfo.Quitada := WasThere;
        AInfo.NadaQueQuitar := not WasThere;
        F.Doc.Reparsea;
        Exit;
      end;
      var Motivo := JuicioDeManejador(F.Tabla, '', Metodo,
        MiembrosDeLaCadena(F.PasTexto, ClaseEnSuUnidad(F.Dfm, F.Doc.Root.ClassName_)), Esperada);
      if Motivo <> '' then
        Exit(MsgFmt(SR_DESIGNER_SET_EVENTO_FMT, [NombreDe(AObj), AInfo.Prop, V, Motivo,
          IfThen(Esperada <> '', MsgFmt(SF_MANEJADOR_CON_FIRMA_FMT, [Esperada]))]));
    end;
    Trozos := [V];
  end;
  F.Doc.SetPropTrozos(AObj, AInfo.Prop, Trozos, WasThere);
  AInfo.Valor := V;
  AInfo.SinJuez := True;
  AInfo.Antes := Antes;
  AInfo.HabiaAntes := WasThere;
  AInfo.Comillas := Comillas;
  // las lineas se movieron: el arbol, otra vez (AObj ya no vale)
  F.Doc.Reparsea;
end;

{ UNA propiedad de ANombre sobre el form ABIERTO, sin guardar: lo que set
  juzga antes de escribir y como la escribe (el IDE). '' si se puso, con
  AInfo; si no, la negativa. Despues el arbol se relee (Reparsea): un objeto
  leido antes no vale. La usan set de una propiedad, set de varias (props) e
  insert con propiedades (3.10 de la 1.18.0); estaba dentro de PoneValor. }
function PonEnMemoria(var F: TFormEnEdicion; const ANombre, AProp, AValor: string;
  out AInfo: TValorPuesto): string;
var
  Obj: TStyleObj;
  ClsId, Prop, V, Juicio, Antes, Texto, Aviso: string;
  Trozos: TArray<string>;
  Hoja: TPropRec;
  HayHoja, Comillas, WasThere, Quita: Boolean;
  Propias: TArray<TPropiedadDelUsuario>; // las que publica el usuario en la raiz
  Propia: TPropiedadDelUsuario;
  DelUsuario, Juzgado: Boolean;
  Ini, Fin: Integer;
begin
  AInfo := Default(TValorPuesto);
  Prop := AProp.Trim;
  AInfo.Prop := Prop;
  Result := PropiedadQueNoVa(AProp, AValor);
  if Result <> '' then
    Exit;
  Result := BuscaComponente(F, ANombre, Obj);
  if Result <> '' then
    Exit;
  // la de un item de una coleccion, por su clave: la tabla no sabe su clase (C5)
  if EsClaveDeItem(Prop) then
    Exit(PonEnItemEnMemoria(F, Obj, Prop, AValor, AInfo));
  Result := ClaseDeJuezYPropias(F, Obj, ClsId, Propias);
  if Result <> '' then
    Exit;
  // en FMX Left/Top no colocan un control (son el sitio del icono de un no
  // visual, TComponent.DefineProperties): se escribian, se contestaba bien
  // y no se movia nada (3.7, Hermes). Su sitio es Position.X/Y, por LA regla
  // que tambien pregunta el lint (Lsp.DesignerMeta.SitioFmxDeLeftTop)
  var SitioFmx := SitioFmxDeLeftTop(F.Tabla, F.EsFmx, ClsId, Prop);
  if SitioFmx <> '' then
    Exit(MsgFmt(SR_DESIGNER_FMX_LEFT_TOP_FMT, [NombreDe(Obj), Prop, SitioFmx]));
  // una ruta por una propiedad que en su bloque guarda una referencia
  // (PopupMenu = PopupMenu1): AutoPopup es de PopupMenu1, y el cargador lee
  // la ruta antes de resolver la referencia (3.3 de la 1.18.0, medido:
  // PopupMenu.AutoPopup se escribia en el boton y el form no cargaba)
  var Pre, Ref: string;
  if Prop.Contains('.') and RutaPorReferencia(F.Tabla, ClsId, Prop,
     ReferenciasDeObjeto(LineasDeForm(F.Doc.Lines), Obj.StartLine - 1), Pre, Ref) then
    Exit(MsgFmt(SR_DESIGNER_SET_POR_REFERENCIA_FMT, [NombreDe(Obj), Pre, Ref,
      Copy(Prop, Length(Pre) + 2, MaxInt), Pre, Ref, Ref, Copy(Prop, Length(Pre) + 2, MaxInt)]));
  V := AValor.Trim;
  // una lista o una coleccion: su valor entero, por el conversor del IDE (P4 y C8 de la 1.32.0)
  if EsListaOColeccion(V) and VaComoBloque(F, ClsId, Prop, V) then
    Exit(PonBloqueEnMemoria(F, Obj, ClsId, Prop, V, AInfo));
  // ...y uno de varias lineas que NO va como bloque (su tipo es una cadena: Caption,
  // Hint) es lo que cualquier valor de varias lineas: la negativa. PropiedadQueNoVa lo
  // deja pasar por su forma, ( o <, y se escribia una cadena con un salto dentro (C2
  // del revisor de la 1.32.0)
  if V.Contains(#10) or V.Contains(#13) then
    Exit(MsgText(SR_DESIGNER_SET_VALOR_LINEA));
  // una propiedad que publica una clase del USUARIO en la raiz (TBaseForm.Modo):
  // la tabla no la conoce y se negaba "no existe en TForm"; se juzga por su
  // tipo escrito (HojaDelUsuario) y el resto del juicio sigue con su hoja. Una
  // redeclarada sin tipo (property Caption;) es la del ancestro: la tabla la juzga
  DelUsuario := False;
  Juzgado := False;
  Juicio := '';
  if (Obj = F.Doc.Root) and PropiedadDelUsuarioLlamada(Propias, PrimerTrozo(Prop, ['.']), Propia) and
     (Propia.Tipo <> '') then
  begin
    if Prop.Contains('.') then
      Exit(MsgFmt(SR_DESIGNER_SET_INVALIDO_FMT, [NombreDe(Obj), Prop, V,
        MsgFmt(SF_DESIGNER_RUTA_DEL_USUARIO_FMT, [PrimerTrozo(Prop, ['.']), Propia.Clase,
        TPath.GetFileName(Propia.Fichero)]), '']));
    Juicio := HojaDelUsuario(F.Tabla, Propia, V, Hoja, Juzgado);
    if Juicio <> '' then
      Exit(MsgFmt(SR_DESIGNER_SET_INVALIDO_FMT, [NombreDe(Obj), Prop, V, Juicio, '']));
    HayHoja := True;
    DelUsuario := True;
  end
  else
    Juicio := JuzgaPropiedad(F.Tabla, ClsId, Prop, V, Hoja, HayHoja);
  // un evento se enlaza a un manejador por EL juez de check-binding
  // (JuicioDeManejador: el primer metodo publicado de su nombre en la cadena
  // de la clase del form, de instancia y con la firma del evento) y se
  // escribe su nombre, sin comillas, por la cola de todas; nil quita la
  // linea. Se negaba siempre (DSGN-088), y el agente escribia la linea a
  // mano: C7 de la 1.29
  if HayHoja and (Hoja.Kind = 'm') and not SameText(V, 'nil') then
  begin
    var Esperada: string;
    var Motivo := JuicioDeManejador(F.Tabla, Hoja.TypeId, V,
      MiembrosDeLaCadena(F.PasTexto, ClaseEnSuUnidad(F.Dfm, F.Doc.Root.ClassName_)), Esperada);
    if Motivo <> '' then
      Exit(MsgFmt(SR_DESIGNER_SET_EVENTO_FMT, [NombreDe(Obj), Prop, V, Motivo,
        IfThen(Esperada <> '', MsgFmt(SF_MANEJADOR_CON_FIRMA_FMT, [Esperada]))]));
  end;
  // nil, sin comillas, solo vacia una REFERENCIA a otro componente o un
  // evento (la quita: el IDE no la escribe). En una propiedad que no lo es se
  // escribia como el texto 'nil' (StyleLookup = 'nil': H1 de Hermes, 1.18.2);
  // se dice como se escribe ese texto y como se quita la propiedad. Lo que la
  // tabla no conoce ('?') no se juzga
  if SameText(V, 'nil') and HayHoja and not CharInSet(Hoja.Kind, ['?', 'm']) and
     not HojaDeReferencia(F.Tabla, Hoja) then
    Exit(MsgFmt(SR_DESIGNER_SET_NIL_FMT, [NombreDe(Obj), Prop]));
  // una cadena (o un caracter): un literal del form ('Acci'#243'n', 'a' +
  // 'b') se lee y se vuelve a escribir como el IDE (TrozosDeLiteral: los
  // acentos como #N, en trozos de 64 en las lineas de debajo); lo que no es
  // un literal es el texto, y se le ponen las comillas. Que es una cadena lo
  // dice la base de su tipo, leida del fuente. Un 'Accion' acentuado entre
  // comillas se escribia en crudo, un #hashtag se negaba diciendo que set
  // ponia las comillas, y una cadena de 4.095 caracteres iba en una linea
  // que el IDE no lee (revision de la 1.17.0)
  Comillas := False;
  Trozos := [];
  var Base := '';
  if HayHoja and (Hoja.Kind = 'o') then
    F.Tabla.Bases.TryGetValue(ClaveDeIdentificador(Hoja.TypeId), Base);
  // el texto que la propiedad YA tenia: un sustituto suelto que ya estaba se
  // escribe como estaba (la cuenta por valor de los escritores); se negaba
  // igual que uno nuevo (R8 del revisor del punto 4 de la 1.18.2)
  var TextoAntes := F.Doc.LiteralDe(Obj, Prop);
  if MatchText(Base, [BASE_STRING, BASE_CHAR]) then
  begin
    if not LeeLiteralDeForm(V, Texto) then
    begin
      Texto := AValor;
      Comillas := True;
    end;
    // (EL escritor de la cadena de un valor: CadenaComoLaEscribeElIde)
    Result := CadenaComoLaEscribeElIde(Texto, TextoAntes, Trozos);
    if Result <> '' then
      Exit;
    V := string.Join(' ', Trozos);
    if not DelUsuario then
      Juicio := JuzgaPropiedad(F.Tabla, ClsId, Prop, V, Hoja, HayHoja);
  end
  // un literal en una propiedad que por su tipo no es una cadena (un
  // Variant, o una que la tabla no conoce): escrito como el IDE tambien;
  // iba en crudo (P6 de la segunda revision de la 1.17.0)
  else if LeeLiteralDeForm(V, Texto) then
  begin
    Result := CadenaComoLaEscribeElIde(Texto, TextoAntes, Trozos);
    if Result <> '' then
      Exit;
    V := string.Join(' ', Trozos);
    if not DelUsuario then
      Juicio := JuzgaPropiedad(F.Tabla, ClsId, Prop, V, Hoja, HayHoja);
  end;
  // un valor de una linea: una lista, una coleccion o un bloque binario no
  if not ValidStyleValue(V) or EsValorDeBloque(V) then
    Exit(MsgFmt(SR_DESIGNER_SET_GRAMATICA_FMT, [V]));
  if Juicio <> '' then
    Exit(ConLaTablaDeAntes(MsgFmt(SR_DESIGNER_SET_INVALIDO_FMT, [NombreDe(Obj), Prop, V, Juicio,
      ParecidaA(F.Tabla, ClsId, Prop)]), F.TablaAnterior));
  Aviso := '';
  if HayHoja then
  begin
    Result := TipoQueNoCasa(F, Obj, Prop, V, Hoja, Aviso);
    if Result <> '' then
      Exit;
  end;
  // un numero de coma flotante, escrito como el IDE (FlotanteDeForm): 130
  // en un Position.X es 130.000000000000000000 - nadie lo reescribe despues,
  // el form no pasa por el IDE (David, 7-oct-2026)
  // (y un $hex, que el cargador tambien lee; uno que su tipo no guarda -
  // una Single de 1E39 - no se escribe)
  if (Base = BASE_SINGLE) or (Base = BASE_FLOAT) then
  begin
    var Num: Extended;
    // leido por EL lector de un flotante de form (LeeFlotanteDeForm: el parser
    // del IDE y el $hex), el que usa el ayudante de render: aqui era un
    // TryStrToFloat propio con un entero de reserva (C1-8 del revisor del
    // paisaje de la 1.28). Un sufijo d/s/c no llega: lo niega antes
    // TipoQueNoCasa (DSGN-093, ReadFloat no los toma; medido el 7-nov-2026)
    var EsNum := LeeFlotanteDeForm(V, Num);
    // la gramatica ya paso (TipoQueNoCasa): uno que no se lee es que no cabe
    // (1E400 en un Double se escribia tal cual: segunda revision de la 1.17.0)
    var Tope: Extended := MaxDouble;
    if Base = BASE_SINGLE then
      Tope := MaxSingle;
    if not EsNum or IsNan(Num) or IsInfinite(Num) or (Abs(Num) > Tope) then
      Exit(MsgFmt(SR_DESIGNER_SET_TIPO_FMT, [NombreDe(Obj), Prop, Hoja.TypeName,
        MsgText(SF_DESIGNER_TOMA_NUMERO_QUE_CABE), V, '']));
    V := FlotanteDeForm(Num, Base = BASE_SINGLE);
  end;
  if Length(Trozos) = 0 then
    Trozos := [V];
  // nil en una referencia o en un evento la quita: el IDE no la escribe
  Quita := HayHoja and CharInSet(Hoja.Kind, ['c', 'm']) and SameText(V, 'nil');
  // lo que habia, entero: un bloque de varias lineas no se reescribe con uno
  Antes := '';
  if F.Doc.PropLines(Obj, Prop, Ini, Fin) then
  begin
    Antes := ValorEnteroDe(F.Doc.Lines, LineasDeForm(F.Doc.Lines), Ini);
    if EsValorDeBloque(Antes) then
      Exit(MsgFmt(SR_DESIGNER_SET_BLOQUE_FMT, [NombreDe(Obj), Prop, Ini + 1, Fin + 1, F.DfmNombre]));
  end;
  if Quita then
  begin
    WasThere := F.Doc.DeleteProp(Obj, Prop);
    // no habia linea: nada que quitar ni que guardar (contestaba removed
    // sin haber quitado nada: segunda revision de la 1.17.0)
    AInfo.NadaQueQuitar := not WasThere;
  end
  else
    F.Doc.SetPropTrozos(Obj, Prop, Trozos, WasThere);
  AInfo.Valor := V;
  AInfo.SinJuez := not HayHoja;
  AInfo.Antes := Antes;
  AInfo.HabiaAntes := WasThere;
  AInfo.Comillas := Comillas;
  AInfo.Quitada := Quita and WasThere;
  AInfo.Aviso := Aviso;
  // las lineas se movieron: el arbol, otra vez (Obj ya no vale)
  F.Doc.Reparsea;
end;

{ Lo que la respuesta de set dice de una propiedad puesta, en AObj: un nil
  sobre una referencia que no estaba, la nota DSGN-112 (insert con props lo
  daba como value 'nil' sin decir nada: revisor 2 de la noche, B-3) }
procedure PonValorPuesto(AObj: TJSONObject; const ANombre: string; const AInfo: TValorPuesto);
begin
  if AInfo.NadaQueQuitar then
  begin
    AObj.AddPair('note', MsgFmt(SN_DESIGNER_NADA_QUE_QUITAR_FMT, [ANombre, AInfo.Prop]));
    Exit;
  end;
  // lo que dice el form, tal cual (ContenidoTalCual): salia enmascarado, y
  // 'Contrase'#241'a:' volvia 'Contrase'#241'srv0:' (V70)
  AObj.AddPair('value', ContenidoTalCual(AInfo.Valor));
  if AInfo.HabiaAntes then
    AObj.AddPair('previous', ContenidoTalCual(AInfo.Antes));
  if AInfo.Comillas then
    AObj.AddPair('quoted', TJSONBool.Create(True));
  if AInfo.Quitada then
    AObj.AddPair('removed', TJSONBool.Create(True));
  if AInfo.Aviso <> '' then
    AObj.AddPair('warning', AInfo.Aviso);
  // lo que guarda el escritor del IDE, si no es lo que se dio (1.22.1)
  if AInfo.NoGuardada then
    AObj.AddPair('notStored', (if AInfo.Deshecha then MsgFmt(SN_DESIGNER_IDE_LO_CAMBIO_OTRA_FMT, [AInfo.Prop, ANombre])
      else MsgFmt(SN_DESIGNER_IDE_NO_GUARDA_FMT, [AInfo.Prop, ANombre])))
  else if AInfo.GuardadaEnOtras then
  begin
    // una stored False: lo que el IDE escribe por ella (DSGN-167)
    AObj.AddPair('storedIn', ContenidoTalCual(AInfo.GuardadaEn));
    // la nota remite a los campos: un valor repetido dentro de la frase lo
    // estropeaba el enmascarador, que solo respeta lineas enteras (V103)
    AObj.AddPair('storedNote', MsgFmt(SN_DESIGNER_IDE_GUARDA_EN_OTRAS_FMT, [AInfo.Prop, ANombre,
      MsgText(IfThen(AInfo.GuardadaPorCodigo, SF_DESIGNER_IDE_SOLO_SE_LEE, SF_DESIGNER_IDE_STORED_FALSE)),
      MsgText(IfThen(AInfo.GuardadaEn = '', SF_DESIGNER_IDE_NADA_CAMBIA, SF_DESIGNER_IDE_VER_STOREDIN))]));
  end
  else if AInfo.GuardadaComo <> '' then
  begin
    AObj.AddPair('storedAs', ContenidoTalCual(AInfo.GuardadaComo));
    AObj.AddPair('storedNote', (if AInfo.Deshecha then MsgFmt(SN_DESIGNER_IDE_LO_CAMBIO_OTRA_FMT, [AInfo.Prop, ANombre])
      else MsgFmt(SN_DESIGNER_IDE_GUARDA_OTRO_FMT, [AInfo.Prop, ANombre])));
  end;
end;

{ El valor de AClave en AEn (PropiedadesConItems); False si no esta. Lo
  preguntan lo que el escritor cambio ademas (PonLoQueTambienEscribio) y lo
  puesto que no cambia nada (NadaCambiaLoPuesto). }
function ValorDeClave(const AEn: TArray<TPropiedadConClave>; const AClave: string;
  out AValor: string): Boolean;
begin
  for var P in AEn do
    if MismaClaveDePropiedad(P.Clave, AClave) then
    begin
      AValor := P.Valor;
      Exit(True);
    end;
  AValor := '';
  Result := False;
end;

{ Las propiedades de ANombre en ALineas, de un documento leido de ese texto
  (SetLines no relee el arbol de F.Doc); False si no esta. }
function PropsDeEn(const F: TFormEnEdicion; const ALineas: TArray<string>; const ANombre: string;
  out AProps: TArray<TPropiedadConClave>): Boolean;
begin
  AProps := [];
  // el form ya puesto, el mismo para cada entrada de una tanda: leido una vez (DocLeido, W27)
  var Propio: Boolean;
  var Doc := DocLeido(F, F.Doc.TextoDe(ALineas), Propio);
  try
    var O := ObjetoPorNombre(Doc, ANombre);
    Result := O <> nil;
    if Result then
      AProps := Doc.PropiedadesConItems(O);
  finally
    if Propio then
      Doc.Free;
  end;
end;

{ Las propiedades de ANombre como las escribe el escritor del IDE desde
  ALineas, el form SIN lo puesto: lo que la carga sola reescribe, por el mismo
  camino que lo puesto (ConLasPropiedadesDelIde, sin nada puesto). False si el
  juez no contesto (su nota: sin tiempo, heredado, sin orden...). }
function ComoLoCargaSinLoPuesto(var F: TFormEnEdicion; const ALineas: TArray<string>;
  const ANombre: string; out AProps: TArray<TPropiedadConClave>): Boolean;
var
  Nota: string;
  NoGuarda: TArray<string>;
  Otras: TArray<TGuardadaComo>;
begin
  AProps := [];
  // el form entero SIN lo puesto, aparte: el de CON lo puesto no se pisa
  // (LoQueHizoEnOtros compara los dos)
  var Con := F.EscritoConLoPuesto;
  var Lineas := ConLasPropiedadesDelIde(F, ALineas, ANombre, [], Nota, NoGuarda, Otras);
  F.EscritoSinLoPuesto := F.EscritoConLoPuesto;
  F.EscritoConLoPuesto := Con;
  Result := (Nota = '') and PropsDeEn(F, Lineas, ANombre, AProps);
end;

type
  { Las propiedades de un componente como las escribe el escritor del IDE desde
    el form SIN lo puesto (ComoLoCargaSinLoPuesto); False si no se pudo
    preguntar. }
  TComoCargaSinLoPuesto = reference to function(out AProps: TArray<TPropiedadConClave>): Boolean;
  PFormEnEdicion = ^TFormEnEdicion;

{ ComoLoCargaSinLoPuesto preguntado UNA vez por set, la primera que haga falta:
  la usan lo puesto que no cambia nada y lo que reescribe la carga (un juez mas
  por set solo cuando alguno de los dos tiene algo que mirar). AF, el form del
  llamador, que vive mientras el. }
function SinLoPuestoUnaVez(AF: PFormEnEdicion; const ALineas: TArray<string>;
  const ANombre: string): TComoCargaSinLoPuesto;
var
  Hecha, Hay: Boolean;
  Carga: TArray<TPropiedadConClave>;
begin
  Hecha := False;
  Hay := False;
  Carga := [];
  Result :=
    function(out AProps: TArray<TPropiedadConClave>): Boolean
    begin
      if not Hecha then
      begin
        Hecha := True;
        Hay := ComoLoCargaSinLoPuesto(AF^, ALineas, ANombre, Carga);
      end;
      AProps := Carga;
      Result := Hay;
    end;
end;

{ El form entero SIN lo puesto (F.EscritoSinLoPuesto), por la pregunta de UNA
  vez de su set (SinLoPuestoUnaVez): LoQueHizoEnOtros lo pide solo si le hace
  falta. nil si el juez no contesto. }
function EscritoSinUnaVez(AF: PFormEnEdicion; const ASinLoPuesto: TComoCargaSinLoPuesto): TFunc<TArray<string>>;
begin
  Result :=
    function: TArray<string>
    var
      Carga: TArray<TPropiedadConClave>;
    begin
      Result := nil;
      if ASinLoPuesto(Carga) then
        Result := AF^.EscritoSinLoPuesto.Lineas;
    end;
end;

type
  { El form SIN lo puesto de una tanda juzgada en UNA carga (F2 de la 1.35): UN juicio del
    form de antes de la tanda para todos sus componentes - el texto que ComoLoCargaSinLoPuesto
    le da al juez de cada uno, tal cual -, la primera vez que alguno lo necesita; de cada uno,
    sus propiedades como las escribe el escritor del IDE, y F.EscritoSinLoPuesto, el form
    entero (LoQueHizoEnOtros). Lo pregunta cada uno por SinDeUnoDeLaTanda }
  ISinDeLaTanda = interface
    function Carga(AIdx: Integer; out AProps: TArray<TPropiedadConClave>): Boolean;
    // ...y el juicio entero del form de antes: lo que su lector salto (un cambio de clase
    // compara con el lo que salta con la nueva, C1 de la 1.35)
    function Juicio: TRespuestaRender;
  end;

  TSinDeLaTanda = class(TInterfacedObject, ISinDeLaTanda)
  private
    FF: PFormEnEdicion;
    FLineas, FNombres: TArray<string>;
    FHecha: Boolean;
    FHay: TArray<Boolean>;
    FCargas: TArray<TArray<TPropiedadConClave>>;
    FJuicio: TRespuestaRender;
    procedure Pregunta;
  public
    constructor Create(AF: PFormEnEdicion; const ALineas, ANombres: TArray<string>);
    function Carga(AIdx: Integer; out AProps: TArray<TPropiedadConClave>): Boolean;
    function Juicio: TRespuestaRender;
  end;

constructor TSinDeLaTanda.Create(AF: PFormEnEdicion; const ALineas, ANombres: TArray<string>);
begin
  inherited Create;
  FF := AF;
  FLineas := Copy(ALineas);
  FNombres := Copy(ANombres);
end;

procedure TSinDeLaTanda.Pregunta;
begin
  if not FHecha then
  begin
    FHecha := True;
    SetLength(FHay, Length(FNombres));
    SetLength(FCargas, Length(FNombres));
    // el form de antes tal cual, sin nada suelto: lo que ComoLoCargaSinLoPuesto le da al
    // juez de uno, aqui con todos los de la tanda (AOtros)
    var Tanda := Default(TJuicioDeLaTanda);
    Tanda.Juicio := PropiedadesComoLasEscribeElIde(FF^.Dfm, FF^.Doc.TextoDe(FLineas), FF^.Doc.Encoding,
      FNombres[0], FF^.JuzgandoDesde, nil, False, '', '', False, nil, Copy(FNombres, 1, MaxInt));
    // lo que leyo, para mirarlo otra vez antes de escribir (B5 rev6)
    FF^.LeidoPorElJuez := FF^.LeidoPorElJuez + Tanda.Juicio.Leidos;
    // el CON de la tanda no se pisa (ConLasPropiedadesDelIde lo pone desde el juicio)
    var Con := FF^.EscritoConLoPuesto;
    try
      for var I := 0 to High(FNombres) do
      begin
        var Nota: string;
        var NoGuarda: TArray<string>;
        var Otras: TArray<TGuardadaComo>;
        var Lineas := ConLasPropiedadesDelIde(FF^, FLineas, FNombres[I], [], Nota, NoGuarda, Otras, False, '', '',
          False, @Tanda);
        FHay[I] := (Nota = '') and PropsDeEn(FF^, Lineas, FNombres[I], FCargas[I]);
      end;
      FF^.EscritoSinLoPuesto := Default(TEscritoPorElJuez);
      if Tanda.Juicio.Fallo = '' then
      begin
        FF^.EscritoSinLoPuesto.Lineas := Tanda.Juicio.Escrito;
        FF^.EscritoSinLoPuesto.NoAplicado := NoAplicadoPor(Tanda.Juicio);
      end;
    finally
      FF^.EscritoConLoPuesto := Con;
    end;
    FJuicio := Tanda.Juicio;
  end;
end;

function TSinDeLaTanda.Carga(AIdx: Integer; out AProps: TArray<TPropiedadConClave>): Boolean;
begin
  Pregunta;
  AProps := FCargas[AIdx];
  Result := FHay[AIdx];
end;

function TSinDeLaTanda.Juicio: TRespuestaRender;
begin
  Pregunta;
  Result := FJuicio;
end;

{ La pregunta del componente AIdx de ATanda, con la forma de la de un set suelto
  (TComoCargaSinLoPuesto: NadaCambiaLoPuesto, PonLoQueTambienEscribio, EscritoSinUnaVez) }
function SinDeUnoDeLaTanda(const ATanda: ISinDeLaTanda; AIdx: Integer): TComoCargaSinLoPuesto;
begin
  Result :=
    function(out AProps: TArray<TPropiedadConClave>): Boolean
    begin
      Result := ATanda.Carga(AIdx, AProps);
    end;
end;

{ Las propiedades de ANombre en el form de F vuelven a ser las de AAntes, el form de antes de
  una tanda juzgada en UNA carga: una entrada que no cambia nada (D28 de la 1.29.3) no deja
  nada suyo, como en la de siempre, que vuelve al form de antes de ella. False si no se pudo }
function RestauraSusPropiedades(var F: TFormEnEdicion; const ANombre: string;
  const AAntes: TArray<string>): Boolean;
var
  De, A, DeA, AA: Integer;
begin
  Result := False;
  var DocA := TStyleDoc.DeTexto(F.Doc.TextoDe(AAntes));
  try
    var OA := ObjetoPorNombre(DocA, ANombre);
    F.Doc.Reparsea;
    var O := ObjetoPorNombre(F.Doc, ANombre);
    if (OA = nil) or (O = nil) then
      Exit;
    DocA.Propiedades(OA, DeA, AA);
    F.Doc.Propiedades(O, De, A);
    F.Doc.SetLines(Copy(F.Doc.Lines, 0, De) + Copy(DocA.Lines, DeA, AA - DeA + 1) + Copy(F.Doc.Lines, A + 1, MaxInt));
    F.Doc.Reparsea;
    Result := True;
  finally
    DocA.Free;
  end;
end;

{ Las dos listas dicen lo mismo: las mismas claves con los mismos valores, en
  cualquier orden. }
function MismasPropiedades(const A, B: TArray<TPropiedadConClave>): Boolean;
var
  V: string;
begin
  if Length(A) <> Length(B) then
    Exit(False);
  for var P in A do
    if not ValorDeClave(B, P.Clave, V) or (V <> P.Valor) then
      Exit(False);
  Result := True;
end;

{ Lo puesto no cambia nada (D28 de la 1.29.3): el componente, ya con las lineas
  del escritor del IDE, dice lo mismo que dice ese escritor desde el form SIN lo
  puesto (ASinLoPuesto). Entonces no se escribe: lo que cambiaria respecto al
  fichero es de la CARGA (un TabOrder renumerado, el Size de un control
  alineado) y el form carga igual sin ello. Medido en campo el 18-nov-2026: dos
  set de HitTest=False, que ya lo era, reescribieron TabOrder y Size.Height, y
  el agente los deshizo a mano (restore + stash). Antes, lo barato: si una
  propiedad de APuestas -las pedidas y donde guarda el IDE una stored False-
  cambio respecto al fichero (AAntes), cambia algo y no hace falta el juez. Que
  la suya siga igual no basta: el valor puede ir a OTRA linea (un Left de un
  control alineado: Left queda en lo que da su alineacion y el IDE guarda lo
  pedido como ExplicitLeft; test_designer_ide_1221, S5). Sin juez, se escribe
  como antes. }
{ Si las propiedades APuestas de ANombre en el form de F valen lo mismo que en ACargado, sus
  lineas como lo carga el lector del IDE (lo de su ancestro): un heredado puesto a lo que ya
  hereda no cambia nada }
function IgualQueLoCargado(const F: TFormEnEdicion; const ACargado: TArray<string>; const ANombre: string;
  const APuestas: TArray<string>): Boolean;
var
  Despues: TArray<TPropiedadConClave>;
  VC, VD: string;
begin
  Result := False;
  if (Length(APuestas) = 0) or not PropsDeEn(F, F.Doc.Lines, ANombre, Despues) then
    Exit;
  var DocC := TStyleDoc.DeTexto(string.Join(#13#10, ACargado));
  try
    if DocC.Root = nil then
      Exit;
    var DeLaCarga := DocC.PropiedadesConItems(DocC.Root);
    for var Clave in APuestas do
      if not ValorDeClave(DeLaCarga, Clave, VC) or not ValorDeClave(Despues, Clave, VD) or (VC <> VD) then
        Exit;
  finally
    DocC.Free;
  end;
  Result := True;
end;

function NadaCambiaLoPuesto(const F: TFormEnEdicion; const AAntes: TArray<TPropiedadConClave>;
  const ANombre: string; const APuestas: TArray<string>; const ASinLoPuesto: TComoCargaSinLoPuesto): Boolean;
var
  Despues, Carga: TArray<TPropiedadConClave>;
  VA, VD: string;
begin
  if not PropsDeEn(F, F.Doc.Lines, ANombre, Despues) then
    Exit(False);
  for var Clave in APuestas do
    if (ValorDeClave(AAntes, Clave, VA) <> ValorDeClave(Despues, Clave, VD)) or (VA <> VD) then
      Exit(False);
  // la RAIZ: lo que la carga sola deja en su bloque es lo de antes (QuitaLoQueLaRaizNoGuarda solo
  // toca lo puesto), sin preguntar al juez del SIN, que desde Z3a#1 si juzga y aqui no hace falta
  // (D3 de la revision 3 de la 1.35: un set de la raiz que no cambia nada pagaba un juicio entero)
  var O := ObjetoPorNombre(F.Doc, ANombre);
  if (O <> nil) and (O.Parent = nil) then
    Exit(MismasPropiedades(Despues, AAntes));
  Result := ASinLoPuesto(Carga) and MismasPropiedades(Despues, Carga);
end;

{ Lo que el escritor del IDE cambio en el bloque de ANombre ADEMAS de lo
  puesto (APuestas: las propiedades que pidio el agente y donde guarda una
  stored False, que ya dicen sus campos): lo que esta despues y no estaba, o
  estaba con otro valor (alsoWritten, "Prop = valor"), y lo que estaba y se
  fue (alsoRemoved), con su nota. Lo preguntan set de una y set de varias. El
  StyledSettings que FMX quita al poner un TextSettings no salia en la
  respuesta (dirigido de Hermes de la 1.28, dos rondas; I30 del cierre). Y lo
  que el escritor escribe IGUAL sin lo puesto (ASinLoPuesto, preguntado solo
  si hay algo que contar) es de la CARGA, no del setter: va en loadWritten /
  loadRemoved con su nota (DSGN-203). Iba en alsoWritten con DSGN-189, que lo
  achacaba al setter (D28 de la 1.29.3: un set de Opacity reescribia el
  Size.Height viejo de un Client). Sin respuesta de ASinLoPuesto, todo en
  alsoWritten, como antes. EL clasificador: AEscritas y AQuitadas, lo del setter;
  ADeLaCarga y AQuitadasPorLaCarga, lo de la carga. Lo dice la respuesta
  (PonLoQueTambienEscribio) y lo pregunta la tanda juzgada en UNA carga, que solo vale
  sin nada del setter (F2 de la 1.35) }
procedure LoQueTambienEscribio(const AAntes, ADespues: TArray<TPropiedadConClave>;
  const APuestas: TArray<string>; const ASinLoPuesto: TComoCargaSinLoPuesto;
  out AEscritas, AQuitadas, ADeLaCarga, AQuitadasPorLaCarga: TArray<string>);
var
  Carga: TArray<TPropiedadConClave>;
  Preguntada, HayCarga: Boolean;
  V: string;

  // AClave quedo como la deja la carga sola: el escritor sin lo puesto la
  // escribe igual (APresente: con AValor; si no, tampoco la escribe)
  function EsDeLaCarga(const AClave: string; APresente: Boolean; const AValor: string): Boolean;
  var
    VC: string;
  begin
    if not Preguntada then
    begin
      Preguntada := True;
      HayCarga := Assigned(ASinLoPuesto) and ASinLoPuesto(Carga);
    end;
    if not HayCarga then
      Exit(False);
    Result := (ValorDeClave(Carga, AClave, VC) = APresente) and (VC = AValor);
  end;

  procedure Anade(var ALista: TArray<string>; const AValor: string);
  begin
    ALista := ALista + [AValor];
  end;

  // AClave es de lo puesto: la misma, o un item de la coleccion puesta (Columns[0].Width
  // de Columns, como las da PropiedadesConItems). Un set de una coleccion se contaba
  // como lo que escribio el IDE ademas (B6 del revisor de la 1.32.0)
  function EsPuesta(const AClave: string): Boolean;
  begin
    // (por EL comparador de claves, Lsp.Styles.MismaClaveDePropiedad)
    Result := False;
    for var P in APuestas do
      if MismaClaveDePropiedad(AClave, P) or EsDeLaColeccion(AClave, P) then
        Exit(True);
  end;

begin
  AEscritas := [];
  AQuitadas := [];
  ADeLaCarga := [];
  AQuitadasPorLaCarga := [];
  Preguntada := False;
  HayCarga := False;
  for var P in ADespues do
    if not EsPuesta(P.Clave) and
       (not ValorDeClave(AAntes, P.Clave, V) or (V <> P.Valor)) then
    begin
      if EsDeLaCarga(P.Clave, True, P.Valor) then
        Anade(ADeLaCarga, ContenidoTalCual(P.Clave + ' = ' + P.Valor))
      else
        Anade(AEscritas, ContenidoTalCual(P.Clave + ' = ' + P.Valor));
    end;
  for var P in AAntes do
    if not EsPuesta(P.Clave) and not ValorDeClave(ADespues, P.Clave, V) then
    begin
      if EsDeLaCarga(P.Clave, False, '') then
        Anade(AQuitadasPorLaCarga, P.Clave)
      else
        Anade(AQuitadas, P.Clave);
    end;
end;

{ ...y en la respuesta de ANombre (AObj): alsoWritten / alsoRemoved con su nota (DSGN-189),
  loadWritten / loadRemoved con la suya (DSGN-203), las que tengan algo }
procedure PonLoQueTambienEscribio(AObj: TJSONObject; const ANombre: string;
  const AAntes, ADespues: TArray<TPropiedadConClave>; const APuestas: TArray<string>;
  const ASinLoPuesto: TComoCargaSinLoPuesto);
var
  Escritas, Quitadas, DeLaCarga, QuitadasPorLaCarga: TArray<string>;
begin
  LoQueTambienEscribio(AAntes, ADespues, APuestas, ASinLoPuesto, Escritas, Quitadas, DeLaCarga,
    QuitadasPorLaCarga);
  // (EL que pone una lista en una respuesta, sin nada si no hay: PonLista)
  PonLista(AObj, 'alsoWritten', Escritas);
  PonLista(AObj, 'alsoRemoved', Quitadas);
  if (Length(Escritas) > 0) or (Length(Quitadas) > 0) then
    AObj.AddPair('alsoNote', MsgFmt(SN_DESIGNER_IDE_TAMBIEN_ESCRIBE_FMT, [ANombre]));
  PonLista(AObj, 'loadWritten', DeLaCarga);
  PonLista(AObj, 'loadRemoved', QuitadasPorLaCarga);
  if (Length(DeLaCarga) > 0) or (Length(QuitadasPorLaCarga) > 0) then
    AObj.AddPair('loadNote', MsgFmt(SN_DESIGNER_CARGA_TAMBIEN_ESCRIBE_FMT, [ANombre]));
end;

{ Las propiedades que dicen los campos de lo puesto: las pedidas y donde
  guarda el IDE una stored False (storedIn). }
function PropsPuestas(const AInfos: TArray<TValorPuesto>): TArray<string>;
begin
  Result := [];
  for var I := 0 to High(AInfos) do
  begin
    Result := Result + [AInfos[I].Prop];
    if AInfos[I].GuardadaEnProp <> '' then
      Result := Result + [AInfos[I].GuardadaEnProp];
    Result := Result + AInfos[I].GuardadaEnProps;
  end;
end;

type
  { Lo que set hizo en UN componente, en memoria (PoneEnMemoria): lo que dice su respuesta }
  TPuestoEnUno = record
    Nombre, NotaHeredado, NotaLector, NotaIde: string;
    Infos: TArray<TValorPuesto>;
    PropsAntes: TArray<TPropiedadConClave>;  // lo que decia el componente
    SinLoPuesto: TComoCargaSinLoPuesto;      // el form sin lo puesto, por su juez (perezoso)
    NadaQueQuitar: Boolean;                  // todo era nil sobre referencias que no estan
    NadaCambia: Boolean;                     // lo pedido no cambia nada (D28 de la 1.29.3)
    EnOtros, QuitadasEnOtros: TArray<string>;
    // lo que dice el componente tras SU entrada (HayDespues): en una tanda (items), lo que
    // escriben las entradas siguientes en el mismo componente no es suyo. Se respondia con
    // el form final, y el alsoWritten de un Text traia el Tag de la entrada de detras
    // (dirigido de la 1.35 con Qwen4 por Hermes, medido igual en la 1.34.0)
    PropsDespues: TArray<TPropiedadConClave>;
    HayDespues: Boolean;
  end;

{ La nota de que lo pedido en AP ya estaba (DSGN-202); no si otra de la misma llamada lo deshizo, que
  ya lo dice (DSGN-278): de dos TRadioButton marcados en una tanda, el primero decia las dos cosas, y
  se contradicen (dirigido de Hermes de la 1.38) }
procedure PonNadaCambia(AObj: TJSONObject; const AP: TPuestoEnUno);
begin
  for var I in AP.Infos do
    if I.Deshecha then
      Exit;
  AObj.AddPair('note', MsgFmt(SN_DESIGNER_NADA_CAMBIA_FMT, [AP.Nombre]));
end;

{ Si lo puesto no se quedo y volvio ENTERO al valor de antes (el Width de un panel alTop): se guarda
  con otro valor (GuardadaComo), y es el que tenia }
function VolvioALoDeAntes(const AInfo: TValorPuesto): Boolean;
begin
  Result := (AInfo.GuardadaComo <> '') and AInfo.HabiaAntes and SameText(AInfo.GuardadaComo.Trim, AInfo.Antes.Trim);
end;

{ set de AProps (con sus AValores) de AComponente sobre el form ABIERTO, sin guardar:
  cada una juzgada como set juzga una (PonEnMemoria), lo que guarda de ellas el
  escritor del IDE (ConLasPropiedadesDelIde) y lo que hacen en otros componentes
  (LoQueHizoEnOtros). '' y AP; si no, la negativa, y AFallida la propiedad que la dio
  (-1 si no fue una). Si nada cambia, el form se queda como estaba (lo que la carga
  sola reescribe no se escribe). EL set de una propiedad, de varias (props) y de
  varios componentes (items, P2 de la 1.32.0): estaba dos veces, en PoneValor y
  PoneValores. El arbol queda releido: el siguiente de una tanda lo busca en el }
function PoneEnMemoria(var F: TFormEnEdicion; const AComponente: string; const AProps, AValores: TArray<string>;
  out AP: TPuestoEnUno; out AFallida: Integer): string;
var
  Obj: TStyleObj;
begin
  AP := Default(TPuestoEnUno);
  AFallida := -1;
  // el form antes de nada: si al final no cambia nada, vuelve a esto, SIN el bloque
  // inherited que se le pone abajo - que el IDE no escribe vacio, y en una tanda (items)
  // se escribia con lo de otro item (B8 del revisor de la 1.32.0)
  var LineasDelPrincipio := Copy(F.Doc.Lines);
  // un heredado sin bloque recibe el suyo, como en el IDE (A16-G1)
  var Cargado: TArray<string>;
  Result := BuscaOPonHeredadoCon(F, AComponente, Obj, AP.NotaHeredado, Cargado);
  if Result <> '' then
    Exit;
  AP.Nombre := NombreDe(Obj);
  // lo que decia el componente, para lo que el escritor cambie ademas
  AP.PropsAntes := F.Doc.PropiedadesConItems(Obj);
  // ...y el form sin lo puesto, para lo que la carga sola reescribe (D28)
  var LineasAntes := Copy(F.Doc.Lines);
  F.AntesDelGesto := F.Doc.TextoDe(LineasAntes);
  SetLength(AP.Infos, Length(AProps));
  for var I := 0 to High(AProps) do
  begin
    Result := PonEnMemoria(F, AP.Nombre, AProps[I], AValores[I], AP.Infos[I]);
    if Result <> '' then
    begin
      AFallida := I;
      Exit;
    end;
  end;
  // ninguna cambia nada (solo nil sobre referencias que no estan): no se escribe,
  // y quien llama lo dice (reescribia, con copia en la papelera y el EOL
  // normalizado, y decia OK: revisor 2 de la noche, B-3)
  AP.NadaQueQuitar := True;
  for var Info in AP.Infos do
    if not Info.NadaQueQuitar then
      AP.NadaQueQuitar := False;
  if AP.NadaQueQuitar then
  begin
    F.Doc.SetLines(LineasDelPrincipio);
    F.Doc.Reparsea;
    Exit;
  end;
  Result := CargaLoPuesto(F, AP.Nombre, AP.Infos, AP.NotaLector);
  if Result <> '' then
    Exit;
  // sus propiedades como las guarda el escritor del IDE (1.22.1)
  var NoGuarda: TArray<string>;
  var Otras: TArray<TGuardadaComo>;
  F.Doc.SetLines(ConLasPropiedadesDelIde(F, F.Doc.Lines, AP.Nombre, PropsDe(AP.Infos), AP.NotaIde, NoGuarda, Otras));
  var EscritoCon := F.EscritoConLoPuesto;
  for var I := 0 to High(AP.Infos) do
    MarcaLoQueGuarda(F, AP.Nombre, AP.Infos[I], NoGuarda, Otras);
  // lo pedido no cambia nada: no se escribe (D28 de la 1.29.3), y en una tanda el form
  // se queda como estaba (lo que solo reescribe la carga no es de nadie)
  AP.SinLoPuesto := SinLoPuestoUnaVez(@F, LineasAntes, AP.Nombre);
  AP.NadaCambia := NadaCambiaLoPuesto(F, AP.PropsAntes, AP.Nombre, PropsPuestas(AP.Infos), AP.SinLoPuesto);
  // ...y uno heredado que no tenia bloque: lo que no difiere de su ancestro no cambia nada,
  // y el IDE no le escribe el bloque (se escribia, y ese valor dejaba de llegarle del
  // ancestro; medido en el arreglo de B8 del revisor de la 1.32.0)
  if not AP.NadaCambia and (Length(Cargado) > 0) then
    AP.NadaCambia := IgualQueLoCargado(F, Cargado, AP.Nombre, PropsPuestas(AP.Infos));
  if AP.NadaCambia then
    F.Doc.SetLines(LineasDelPrincipio)
  else
    // ...y lo que el cambio hizo en OTROS componentes, como en el IDE: los
    // hijos anclados de un padre que cambia de tamano (1.31)
    F.Doc.SetLines(LoQueHizoEnOtros(F, F.Doc.Lines, EscritoCon, EscritoSinUnaVez(@F, AP.SinLoPuesto),
      [AP.Nombre], AP.EnOtros, AP.QuitadasEnOtros));
  F.Doc.Reparsea;
  // ...y si de lo pedido algo no se quedo - volvio entero a lo de antes: el Width de un panel
  // alTop - y el cambio movio a otros, otra vez SIN ello: en modo diseno la VCL devuelve el panel
  // a su ancho y deja fuera de el al boton que estaba pegado a su derecha (LC2 de la 1.38, medido
  // con una ventana de verdad: 500 -> 696). Lo demas se queda, y su respuesta dice que esa no
  if not AP.NadaCambia and (Length(AP.EnOtros) + Length(AP.QuitadasEnOtros) > 0) then
  begin
    var Quedan, SusValores: TArray<string>;
    Quedan := [];
    SusValores := [];
    for var I := 0 to High(AP.Infos) do
      if not VolvioALoDeAntes(AP.Infos[I]) then
      begin
        Quedan := Quedan + [AProps[I]];
        SusValores := SusValores + [AValores[I]];
      end;
    if (Length(Quedan) > 0) and (Length(Quedan) < Length(AProps)) then
    begin
      var Todas := AP.Infos;
      F.Doc.SetLines(LineasDelPrincipio);
      F.Doc.Reparsea;
      Result := PoneEnMemoria(F, AComponente, Quedan, SusValores, AP, AFallida);
      if Result <> '' then
        Exit;
      var K := 0;
      for var I := 0 to High(Todas) do
        if not VolvioALoDeAntes(Todas[I]) then
        begin
          Todas[I] := AP.Infos[K];
          Inc(K);
        end;
      AP.Infos := Todas;
      Exit;
    end;
  end;
  if not AP.NadaCambia then
  begin
    Obj := ObjetoPorNombre(F.Doc, AP.Nombre);
    AP.HayDespues := Obj <> nil;
    if AP.HayDespues then
      AP.PropsDespues := F.Doc.PropiedadesConItems(Obj);
  end;
end;

{ Lo que dice la respuesta de UN componente de set (props, items), con el form ya
  escrito (el arbol, el de ahora): sus propiedades, sus notas, lo que el escritor
  cambio ademas y lo que hizo en otros. Quien llama lo libera }
function PuestoEnJson(const F: TFormEnEdicion; const AP: TPuestoEnUno): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('set', AP.Nombre);
  var Lista := TJSONArray.Create;
  Result.AddPair('props', Lista);
  for var Info in AP.Infos do
  begin
    var Una := TJSONObject.Create;
    Lista.AddElement(Una);
    Una.AddPair('prop', Info.Prop);
    PonValorPuesto(Una, AP.Nombre, Info);
  end;
  if AP.NotaHeredado <> '' then
    Result.AddPair('inheritedNote', AP.NotaHeredado);
  if AP.NotaLector <> '' then
    Result.AddPair('readerNote', AP.NotaLector);
  if AP.NotaIde <> '' then
    Result.AddPair('ideNote', AP.NotaIde);
  if AP.NadaCambia then
    PonNadaCambia(Result, AP)
  else
  begin
    // lo de despues de SU entrada (HayDespues); sin el, el form de ahora
    var Obj := ObjetoPorNombre(F.Doc, AP.Nombre);
    if AP.HayDespues then
      PonLoQueTambienEscribio(Result, AP.Nombre, AP.PropsAntes, AP.PropsDespues, PropsPuestas(AP.Infos),
        AP.SinLoPuesto)
    else if Obj <> nil then
      PonLoQueTambienEscribio(Result, AP.Nombre, AP.PropsAntes, F.Doc.PropiedadesConItems(Obj),
        PropsPuestas(AP.Infos), AP.SinLoPuesto);
    PonEnOtros(Result, AP.EnOtros, AP.QuitadasEnOtros);
  end;
end;

{ El valor ENTERO de la coleccion AProp de AComponente con los items de ANuevos
  (una lista < item ... end > con uno o varios) AL FINAL: los que ya tiene, tal
  como estan en el form, y detras los nuevos. Lo demas lo hace set como con la
  coleccion entera: el convertidor y el escritor del IDE la dejan como la guarda
  el IDE, y se juzga entera (C1 de la 1.34: un agente mandaba ~4300 lineas de hex
  de 25 PNG para anadir 2 iconos a un TImageList). '' y AEntero, o la negativa:
  ANuevos no es una lista de items, o el componente hereda la coleccion de su
  ancestro sin escribirla aqui (anadir la sustituiria por los nuevos). }
function ColeccionConLosAnadidos(const F: TFormEnEdicion; const AComponente, AProp, ANuevos: string;
  out AEntero: string): string;
var
  Ini, Fin: Integer;
begin
  Result := '';
  AEntero := '';
  var Nuevos := ANuevos.Trim;
  var DentroNuevos := Copy(Nuevos, 2, Length(Nuevos) - 2).Trim;
  // la forma de una lista de items: la de VaComoBloque sin clase (su gramatica, la
  // UNA declarada; aqui habia otra copia, F2 del cierre de la 1.34) y al menos uno
  if not (Nuevos.StartsWith('<') and Nuevos.EndsWith('>')) or (DentroNuevos = '') or
     not VaComoBloque(F, '', AProp, Nuevos) then
    Exit(MsgFmt(SR_DESIGNER_APPEND_NO_ITEMS_FMT, [AProp]));
  var Obj := ObjetoPorNombre(F.Doc, AComponente.Trim);
  // solo a una COLECCION, por el juez de set (VaComoBloque: la tabla): a una
  // propiedad de texto (Hint) la lista se escribia como su valor, entre comillas.
  // Su clase, la del juez de set (ClaseDeJuez: la raiz por su cadena, un frame
  // como TFrame); por su nombre en la tabla, la de la raiz no estaba y el Hint de
  // un form la tomaba (F2 del cierre de la 1.34)
  if Obj <> nil then
  begin
    var Id := '';
    if ClaseDeJuez(F, Obj, Id) <> '' then
      Id := '';
    if not VaComoBloque(F, Id, AProp, Nuevos) then
      Exit(MsgFmt(SR_DESIGNER_APPEND_NO_COLECCION_FMT, [AProp, AComponente]));
  end;
  if (Obj = nil) or not F.Doc.PropLines(Obj, AProp.Trim, Ini, Fin) then
  begin
    // sin su linea: en un componente heredado, o en la instancia de un frame (su
    // inline), la coleccion es la del ancestro o la del frame, y escribirla aqui con
    // solo los nuevos la sustituiria. Y SIN bloque aqui, el lector del IDE dice si
    // llega de alli (F1 del cierre de la 1.34, MEDIDO: el hijo de un form con dos
    // paneles se quedaba con el nuevo solo, y la respuesta decia que seguian)
    var H: TLoHeredado;
    if ((Obj <> nil) and (SameText(Obj.Clave, 'inherited') or SameText(Obj.Clave, 'inline'))) or
       ((Obj = nil) and HeredadoSegunElIde(F.Doc, F.Dfm, AComponente.Trim, H)) then
      Exit(MsgFmt(SR_DESIGNER_APPEND_HEREDADA_FMT, [AProp, AComponente]));
    AEntero := Nuevos;
    Exit;
  end;
  // 'Prop = <' ... 'end>' (o 'Prop = <>'): el valor, detras del primer '='
  var Texto := string.Join(sLineBreak, Copy(F.Doc.Lines, Ini, Fin - Ini + 1));
  var Existente := Copy(Texto, Pos('=', Texto) + 1, MaxInt).Trim;
  var DentroExistente := '';
  if (Length(Existente) >= 2) and Existente.StartsWith('<') and Existente.EndsWith('>') then
    DentroExistente := Copy(Existente, 2, Length(Existente) - 2).Trim;
  if DentroExistente = '' then
    AEntero := '<' + DentroNuevos + '>'
  else
    AEntero := '<' + DentroExistente + sLineBreak + DentroNuevos + '>';
end;

function PoneValor(const APath, AComponente, AProp, AValor: string; AAnade: Boolean = False): string;
var
  F: TFormEnEdicion;
  Obj: TStyleObj;
  P: TPuestoEnUno;
  LineaN, Ini, Fin, Fallida: Integer;
  Ret: TJSONObject;
  Antes, AntesPas: TArray<Byte>;
begin
  Result := PropiedadQueNoVa(AProp, AValor);
  if Result <> '' then
    Exit;
  // los bytes que se juzgan, leidos con el cerrojo; el juicio (el ayudante del
  // IDE, el motor de la clase raiz) FUERA de el, y el cerrojo otra vez solo
  // para escribir: dentro paraba todas las ediciones del servidor (V173c de la
  // 1.23.1, medido: 87 s con una Sample con paquetes)
  Result := AbreFormParaJuzgar(APath, False, True, F, Antes, AntesPas);
  if Result <> '' then
    Exit;
  try
    // append: la coleccion entera, con los nuevos al final (C1 de la 1.34)
    var Valor := AValor;
    if AAnade then
    begin
      Result := ColeccionConLosAnadidos(F, AComponente, AProp, AValor, Valor);
      if Result <> '' then
        Exit;
    end;
    Result := PoneEnMemoria(F, AComponente, [AProp], [Valor], P, Fallida);
    if Result <> '' then
      Exit;
    var Info := P.Infos[0];
    // la respuesta dice lo anadido: la coleccion entera no viaja (eran miles de
    // lineas de hex)
    if AAnade then
    begin
      Info.Valor := AValor.Trim;
      Info.HabiaAntes := False;
    end;
    if P.NadaQueQuitar then
      Exit(MsgFmt(SN_DESIGNER_NADA_QUE_QUITAR_FMT, [P.Nombre, Info.Prop]));
    if not P.NadaCambia then
    begin
      // con el cerrojo: el form es el que se juzgo
      Result := EscribeLoJuzgado(F, Antes, AntesPas, F.Doc.TextoDe(F.Doc.Lines), '',
        function: string
        begin
          Result := F.Doc.Guarda; // solo si el parser del IDE lee el resultado (9.B)
        end);
      if Result <> '' then
        Exit;
    end;
    // el arbol se releyo al guardar: su linea, la de ahora (sin escribir, ninguna)
    LineaN := 0;
    Obj := nil;
    if not P.NadaCambia then
      Obj := ObjetoPorNombre(F.Doc, P.Nombre);
    if not Info.Quitada and (Obj <> nil) and F.Doc.PropLines(Obj, Info.Prop, Ini, Fin) then
      LineaN := Ini + 1
    // una stored False no tiene su linea: la de lo que el IDE escribe por ella
    else if (Obj <> nil) and (Info.GuardadaEnProp <> '') and
      F.Doc.PropLines(Obj, Info.GuardadaEnProp, Ini, Fin) then
      LineaN := Ini + 1;
    Ret := TJSONObject.Create;
    try
      Ret.AddPair('set', P.Nombre + '.' + Info.Prop);
      PonValorPuesto(Ret, P.Nombre, Info);
      if AAnade then
        Ret.AddPair('appendNote', MsgFmt(SN_DESIGNER_APPEND_FMT, [P.Nombre, Info.Prop]));
      Ret.AddPair('file', F.DfmNombre);
      // sin linea (quitada, o nada escrito), ninguna: decia line 0 (Haiku, 15-dic)
      if LineaN > 0 then
        Ret.AddPair('line', TJSONNumber.Create(LineaN));
      if P.NotaHeredado <> '' then
        Ret.AddPair('inheritedNote', P.NotaHeredado);
      if P.NotaLector <> '' then
        Ret.AddPair('readerNote', P.NotaLector);
      if P.NotaIde <> '' then
        Ret.AddPair('ideNote', P.NotaIde);
      if P.NadaCambia then
        PonNadaCambia(Ret, P)
      else
      begin
        if Obj <> nil then
          PonLoQueTambienEscribio(Ret, P.Nombre, P.PropsAntes, F.Doc.PropiedadesConItems(Obj),
            PropsPuestas(P.Infos), P.SinLoPuesto);
        PonEnOtros(Ret, P.EnOtros, P.QuitadasEnOtros);
        PonAvisosDespues(Ret, F, F.Doc.TextoDe(F.Doc.Lines));
      end;
      Result := Ret.ToJSON;
    finally
      Ret.Free;
    end;
  finally
    F.Doc.Free;
  end;
end;

{ Los pares 'Prop=valor' de una lista de props (TrozosDeEstado: EL lector de
  esa sintaxis), cada uno con lo que set mira antes de abrir nada. '' si
  valen; si no, la negativa con el numero de la entrada. Name no entra (se
  renombra solo: toca la unidad) ni una propiedad dos veces. 'Prop=' sin
  nada detras es el valor VACIO (V73). }
function ParesDeProps(const AProps: string; out AProps_, AValores: TArray<string>): string;
begin
  // los pares, por EL lector de props (Lsp.DesignerBin.ParesDeEstado, el de styles insert
  // tambien), y lo que set mira de cada uno
  Result := ParesDeEstado(AProps, AProps_, AValores);
  if Result <> '' then
    Exit;
  for var I := 0 to High(AProps_) do
  begin
    var Mal := PropiedadQueNoVa(AProps_[I], AValores[I]);
    if Mal <> '' then
      Exit(MsgFmt(SR_DESIGNER_PROPS_ENTRADA_FMT, [I + 1, AProps_[I], Mal]));
    if SameText(AProps_[I], 'Name') then
      Exit(MsgFmt(SR_DESIGNER_PROPS_NAME_FMT, [I + 1]));
    // ...ni la clase, que tambien toca la unidad (C1 de la 1.35)
    if SameText(AProps_[I], 'ClassName') then
      Exit(MsgFmt(SR_DESIGNER_PROPS_CLASE_FMT, [I + 1]));
  end;
end;

{ set de VARIAS propiedades de un componente (props, 3.10 de la 1.18.0): cada
  una juzgada como set juzga una (PonEnMemoria), todas en memoria y una sola
  escritura - todo o nada: si una no vale, no se escribe ninguna y se dice
  cual. }
function PoneValores(const APath, AComponente, AProps: string): string;
var
  F: TFormEnEdicion;
  Props, Valores: TArray<string>;
  P: TPuestoEnUno;
  Fallida: Integer;
  Antes, AntesPas: TArray<Byte>;
begin
  Result := ParesDeProps(AProps, Props, Valores);
  if Result <> '' then
    Exit;
  // como set de una: el juicio FUERA del cerrojo (V173c de la 1.23.1)
  Result := AbreFormParaJuzgar(APath, False, True, F, Antes, AntesPas);
  if Result <> '' then
    Exit;
  try
    Result := PoneEnMemoria(F, AComponente, Props, Valores, P, Fallida);
    if Result <> '' then
    begin
      if Fallida >= 0 then
        Result := MsgFmt(SR_DESIGNER_PROPS_ENTRADA_FMT, [Fallida + 1, Props[Fallida], Result]);
      Exit;
    end;
    if P.NadaQueQuitar then
      Exit(MsgFmt(SN_DESIGNER_NADA_QUE_QUITAR_FMT, [P.Nombre, string.Join(', ', Props)]));
    // nada de lo pedido cambia: no se escribe, como set de una (D28 de la 1.29.3)
    if not P.NadaCambia then
    begin
      // con el cerrojo: el form es el que se juzgo
      Result := EscribeLoJuzgado(F, Antes, AntesPas, F.Doc.TextoDe(F.Doc.Lines), '',
        function: string
        begin
          Result := F.Doc.Guarda; // una escritura, si el parser del IDE la lee (9.B)
        end);
      if Result <> '' then
        Exit;
    end;
    var Ret := PuestoEnJson(F, P);
    try
      Ret.AddPair('file', F.DfmNombre);
      if not P.NadaCambia then
        PonAvisosDespues(Ret, F, F.Doc.TextoDe(F.Doc.Lines));
      Result := Ret.ToJSON;
    finally
      Ret.Free;
    end;
  finally
    F.Doc.Free;
  end;
end;

{ ---- cambiar la clase de un componente (set prop=ClassName, C1 de la 1.35) ---- }

{ La clave de una propiedad que el lector del IDE salto (IGNORED=): su componente, su
  propiedad y por que, como compara Pascal los nombres. EL que dice si es la misma de antes:
  lo que salta un item (LoQueSaltaEnUnItem) y lo que perderia un cambio de clase }
function ClaveDeIgnorada(AI: TIgnorada): string;
begin
  Result := ClaveDeIdentificador(AI.Componente) + #0 + ClaveDeIdentificador(AI.Propiedad) + #0 + AI.Motivo;
end;

{ La caja de ARuta en las del ayudante (BOX=), por su nombre como lo compara Pascal. EL
  buscador: el orden de los alineados y el cambio de clase }
function CajaDeRender(const R: TRespuestaRender; const ARuta: string; out ACaja: TCajaDeRender): Boolean;
begin
  for var C in R.Cajas do
    if MismoIdentificador(C.Ruta, ARuta) then
    begin
      ACaja := C;
      Exit(True);
    end;
  Result := False;
end;

type
  { Lo que un cambio de clase hizo en UN componente (CambiaClasesEnMemoria): lo que dice su
    respuesta (CambioEnJson) }
  TCambioDeClase = record
    Nombre, Vieja, Nueva: string;
    IdNueva: string;                         // su identidad en la tabla (ClaseDeNombre de lo que escribio
                                             // el agente): la que se juzga y cuyas unidades van al uses
    YaLoEra: Boolean;                        // ya era de esa clase (DSGN-259): nada que hacer
    NotaIde, UsesAnadida, UsesNota: string;
    NotaEditores: string;                    // lo que no dijeron los editores de su clase (unitsNote, como insert)
    CampoEn: Integer;                        // 1-based, su campo en la unidad; 0 = no lo declara
    PropsAntes: TArray<TPropiedadConClave>;  // lo que decia su bloque
    SinLoPuesto: TComoCargaSinLoPuesto;      // su bloque en el form de antes, por su juez
  end;

// EL campo de instancia ANombre de ACls (el ultimo que lo declara, como lo lee el lector) y
// cuantos comparten su declaracion (los de su misma LineaFin); False si no lo declara. Lo
// preguntan CambiaElCampo y CambiaLosCampos: estaba copiado (L9)
function CampoDeLaClase(ACls: TTipoPas; const ANombre: string; out ACampo: TMiembroPas;
  out ATodos: Integer): Boolean;
begin
  Result := False;
  ACampo := Default(TMiembroPas);
  ATodos := 0;
  for var C in ACls.Campos do
    if not C.DeClase and MismoIdentificador(C.Nombre, ANombre) then
    begin
      ACampo := C;
      Result := True;
    end;
  if Result then
    for var C in ACls.Campos do
      if C.LineaFin = ACampo.LineaFin then
        Inc(ATodos);
end;

// El tipo de ACampo (de declaracion propia) cambiado a ANueva en su sitio, en la primera de sus
// lineas de ALineas (su lexico, ACod) donde esta: su tipo con su unidad delante si la lleva, lo
// demas de la linea igual; no mueve ninguna linea. False si no estaba asi. De CambiaElCampo y
// CambiaLosCampos (L9)
function CambiaTipoEnSuSitio(var ALineas: TArray<string>; const ACod: TArray<string>;
  const ACampo: TMiembroPas; const ANueva: string): Boolean;
begin
  Result := False;
  if (ACampo.LineaFin >= Length(ALineas)) or (ACampo.LineaFin >= Length(ACod)) then
    Exit;
  var Patron := PatronDeNombreConPuntos(ACampo.Tipo);
  for var L := ACampo.LineaIni to ACampo.LineaFin do
    if CambiaEnLaLinea(ALineas[L], ACod[L], ':\s*' + Patron, ': ' + ANueva) then
      Exit(True);
end;

{ El ULTIMO nombre de una lista de varias lineas ('A,' / 'B : TLabel;'), con otros en ella:
  su coma es la del final de la linea de antes. Sale quitando esa coma y dejando alli lo que
  seguia a su nombre (el tipo y lo de detras, comentario incluido): 'A : TLabel;'. Solo si su
  linea es el nombre y el tipo ("Nombre : Tipo;"); si el tipo va en otra linea, no (False).
  W15b de la 1.35 (informe de campo: 71 nombres en una lista, DSGN-264 con el ultimo) }
function SacaElUltimoDeLaLista(var ALineas, ACod: TArray<string>;
  ALinea, AIniDeLaLista: Integer; const ANombre: string): Boolean;
begin
  Result := False;
  // (AIniDeLaLista: la linea del PRIMER nombre de la lista; la LineaIni de un campo es la de su
  // propio nombre, Lsp.PascalDecl)
  var L := ALinea;
  if (L <= AIniDeLaLista) or (L >= Length(ALineas)) or (L >= Length(ACod)) then
    Exit;
  var M := TRegEx.Match(ACod[L], '^(\s*' + PatronIdentEntero(ANombre) + ')\s*:');
  if not M.Success then
    Exit;
  // la linea de codigo de antes en la lista (se salta la que solo lleva un comentario)
  var K := L - 1;
  while (K > AIniDeLaLista) and (ACod[K].Trim = '') do
    Dec(K);
  var Antes := TrimRight(ACod[K]);
  if (Antes = '') or not Antes.EndsWith(',') then
    Exit;
  // la coma, en la posicion que tiene en el codigo (el lexico guarda las columnas)
  var P := Length(Antes);
  var Resto := Copy(ALineas[L], M.Groups[1].Index + M.Groups[1].Length, MaxInt);
  ALineas[K] := Copy(ALineas[K], 1, P - 1) + TrimRight(Resto) + Copy(ALineas[K], P + 1, MaxInt);
  ALineas[L] := '';
  // ...y en su vista de codigo, igual: otro campo de esas lineas se busca despues sobre las dos (el
  // borrado de varios de una tanda, como CambiaEnLaLinea)
  var RestoCod := Copy(ACod[L], M.Groups[1].Index + M.Groups[1].Length, MaxInt);
  ACod[K] := Copy(ACod[K], 1, P - 1) + TrimRight(RestoCod) + Copy(ACod[K], P + 1, MaxInt);
  ACod[L] := '';
  Result := True;
end;

{ ANombre fuera de una declaracion que comparte con otros: su nombre con su coma ('A, B: TButton;',
  por CambiaEnLaLinea, en sus dos vistas), o el ULTIMO de una lista de varias lineas
  (SacaElUltimoDeLaLista). True si salio. EL de las dos que lo hacen: el borrado de un componente
  (PlanDeBorrado) y su cambio de clase (CambiaElCampo); el arreglo de W15b llego solo al segundo
  (revisor del paisaje A de la ronda 7, medido) }
function SacaNombreDeSuDeclaracion(var ALineas, ACod: TArray<string>; ALinea, AIniDeLaLista: Integer;
  const ANombre: string): Boolean;
begin
  Result := CambiaEnLaLinea(ALineas[ALinea], ACod[ALinea], PatronIdentEntero(ANombre) + '\s*,\s*', '') or
    CambiaEnLaLinea(ALineas[ALinea], ACod[ALinea], '\s*,\s*' + PatronIdentEntero(ANombre), '') or
    SacaElUltimoDeLaLista(ALineas, ACod, ALinea, AIniDeLaLista, ANombre);
end;

{ El campo publicado ANombre de AClaseForm en APas con el tipo ANueva, como lo corrige el
  IDE: en su declaracion si es solo suya ('Label1: TLabel;' -> 'Label1: TNueva;'); si la
  comparte ('A, Label1: TLabel;'), sale de ella - su nombre con su coma, como lo quita
  delete (CambiaEnLaLinea), o el ultimo de una lista de varias lineas (SacaElUltimoDeLaLista) -
  a una suya detras, por EL compositor de un campo (LineaDeCampo); y la linea que se queda sin
  nada (solo su sangria) se va, que el IDE no deja una de blancos (W15b de la 1.35). Sin la
  clase o sin el campo, nada (la respuesta lo dice). '' o por que no se pudo }
function CambiaElCampo(var APas: string; const AClaseForm, ANombre, ANueva, APasNombre: string): string;
var
  U: TUnidadPas;
  Saltos: TArray<string>;
begin
  Result := '';
  var Campo := Default(TMiembroPas);
  var Todos := 0;
  var IniDeLaLista := 0; // la linea del primer nombre de su declaracion (los de su mismo ';')
  U := LeeFuentePascal(APas);
  try
    var Cls := U.Clase(AClaseForm);
    if (Cls = nil) or not CampoDeLaClase(Cls, ANombre, Campo, Todos) then
      Exit;
    IniDeLaLista := Campo.Linea;
    for var C in Cls.Campos do
      if (C.LineaFin = Campo.LineaFin) and (C.Linea < IniDeLaLista) then
        IniDeLaLista := C.Linea;
  finally
    U.Free;
  end;
  var Lineas := SplitToLinesConSalto(APas, Saltos);
  var Cod := SplitToLines(CodigoPascal(APas));
  if (Campo.Tipo <> '') and (Campo.LineaFin < Length(Lineas)) and (Campo.LineaFin < Length(Cod)) then
  begin
    if Todos = 1 then
    begin
      // en su sitio (CambiaTipoEnSuSitio)
      if CambiaTipoEnSuSitio(Lineas, Cod, Campo, ANueva) then
      begin
        APas := UneConSusSaltos(Lineas, Saltos);
        Exit;
      end;
    end
    else
    begin
      var Sangria := LeadingWhite(Lineas[Campo.LineaIni]);
      if SacaNombreDeSuDeclaracion(Lineas, Cod, Campo.Linea, IniDeLaLista, ANombre) then
      begin
        // su declaracion propia va detras de la lista; si su linea se quedo sin nada, se va
        var Detras := Campo.LineaFin + 1;
        if Lineas[Campo.Linea].Trim = '' then
        begin
          Delete(Lineas, Campo.Linea, 1);
          Delete(Saltos, Campo.Linea, 1);
          Dec(Detras);
        end;
        APas := CambiaLineasEnSuTexto(UneConSusSaltos(Lineas, Saltos), Detras, 0,
          [Sangria + LineaDeCampo(ANombre, ANueva)], SaltoDominante(APas));
        Exit;
      end;
    end;
  end;
  Result := MsgFmt(SR_DESIGNER_CLASE_CAMPO_FMT, [ANombre, Donde(APasNombre, Campo.Linea + 1),
    LineaDeCampo(ANombre, ANueva)]);
end;

{ CambiaElCampo de todos los de una tanda de cambios de clase (ANombres[K] a ANuevas[K]): los
  campos de declaracion PROPIA, cada uno en lineas que no son de otro, se cambian en su sitio con
  UNA lectura de la unidad (su clase, su lexico y sus lineas); CambiaElCampo la leia entera por
  cada nombre: 7,4 ms por nombre en una de 13.500 lineas, medido (R1b#1 de la revision de la
  1.35). Los que comparten declaracion o linea, o lo que no salio asi, despues y uno detras de
  otro por CambiaElCampo, que relee lo que dejaron los anteriores: lo mismo que de uno en uno,
  porque un cambio en su sitio no mueve ninguna linea. '' o por que no se pudo }
function CambiaLosCampos(var APas: string; const AClaseForm: string; const ANombres, ANuevas: TArray<string>;
  const APasNombre: string): string;
var
  U: TUnidadPas;
  Saltos: TArray<string>;
  Campos: TArray<TMiembroPas>;
  EnSuSitio: TArray<Boolean>;
begin
  Result := '';
  SetLength(Campos, Length(ANombres));
  SetLength(EnSuSitio, Length(ANombres));
  U := LeeFuentePascal(APas);
  try
    var Cls := U.Clase(AClaseForm);
    // sin la clase, nada (como CambiaElCampo, que tampoco la encontraria)
    if Cls = nil then
      Exit;
    for var K := 0 to High(ANombres) do
    begin
      var Todos: Integer;
      EnSuSitio[K] := CampoDeLaClase(Cls, ANombres[K], Campos[K], Todos) and (Todos = 1) and
        (Campos[K].Tipo <> '');
    end;
  finally
    U.Free;
  end;
  // dos que tocan las mismas lineas: de uno en uno
  for var K := 0 to High(ANombres) do
    for var J := 0 to K - 1 do
      if EnSuSitio[K] and EnSuSitio[J] and (Campos[K].LineaIni <= Campos[J].LineaFin) and
         (Campos[J].LineaIni <= Campos[K].LineaFin) then
      begin
        EnSuSitio[K] := False;
        EnSuSitio[J] := False;
      end;
  var Lineas := SplitToLinesConSalto(APas, Saltos);
  var Cod := SplitToLines(CodigoPascal(APas));
  var Cambiado := False;
  for var K := 0 to High(ANombres) do
    if EnSuSitio[K] then
    begin
      // como CambiaElCampo, por el mismo (CambiaTipoEnSuSitio)
      EnSuSitio[K] := CambiaTipoEnSuSitio(Lineas, Cod, Campos[K], ANuevas[K]);
      if EnSuSitio[K] then
        Cambiado := True;
    end;
  if Cambiado then
    APas := UneConSusSaltos(Lineas, Saltos);
  // ...y si alguno no se puede, la negativa los nombra a TODOS, no al primero (W15b de la 1.35:
  // 47 en listas y nombraba uno). Se sigue probando con los demas: quien llama no escribe nada
  // con una negativa
  var Fallidos: TArray<string> := [];
  for var K := 0 to High(ANombres) do
    if not EnSuSitio[K] then
    begin
      var R := CambiaElCampo(APas, AClaseForm, ANombres[K], ANuevas[K], APasNombre);
      if R <> '' then
      begin
        if Result = '' then
          Result := R;
        Fallidos := Fallidos + [ANombres[K]];
      end;
    end;
  if Length(Fallidos) > 1 then
    Result := MsgFmt(SR_DESIGNER_CLASE_CAMPOS_FMT, [string.Join(', ', Fallidos), APasNombre]);
end;

{ La primera referencia de un objeto del form a uno de ANombres (ya con su clase nueva en F.Doc)
  que la propiedad que la guarda no admite, por EL juez de una referencia de set (TipoQueNoCasa:
  DSGN-107); '' si todas caben. Las que lee EL lector de las referencias de un objeto
  (ReferenciasDeObjeto: su nivel propio, ni las de un item); lo que la tabla no sabe de la clase
  del que apunta no se juzga, como en set. La pregunta el cambio de clase (Z3a#5 de la revision de
  la 1.35). }
function ReferenciaQueYaNoCasa(var F: TFormEnEdicion; const ANombres: TArray<string>): string;
var
  Form: TArray<TLineaForm>;

  function EsUnoDeEllos(const AValor: string): Boolean;
  begin
    for var N in ANombres do
      if MismoIdentificador(N, AValor) then
        Exit(True);
    Result := False;
  end;

  function Mira(O: TStyleObj): string;
  var
    ClsId, Aviso: string;
    Hoja: TPropRec;
    HayHoja: Boolean;
  begin
    Result := '';
    for var R in ReferenciasDeObjeto(Form, O.StartLine - 1) do
      if EsUnoDeEllos(R.Valor) and (ClaseDeJuez(F, O, ClsId) = '') then
      begin
        JuzgaPropiedad(F.Tabla, ClsId, R.Prop, R.Valor, Hoja, HayHoja);
        if HayHoja and (Hoja.Kind = 'c') then
        begin
          Result := TipoQueNoCasa(F, O, R.Prop, R.Valor, Hoja, Aviso);
          if Result <> '' then
            Exit;
        end;
      end;
    for var H in O.Children do
    begin
      Result := Mira(H);
      if Result <> '' then
        Exit;
    end;
  end;

begin
  Form := LineasDeForm(F.Doc.Lines);
  Result := Mira(F.Doc.Root);
end;

{ El cambio de clase de ANombres a AClases sobre el form ABIERTO F (con su unidad), en
  memoria, como lo hace el IDE cuando cambia el texto del form y lo vuelve a abrir: el form
  entero cargado UNA vez con las clases nuevas y escrito por su escritor (C1 de la 1.35: 162 a
  263 etiquetas de un form de campo; dos pasadas del juez por llamada, no dos por cada una).
  Cada uno: que se pueda tocar aqui (ni la raiz, ni heredado, ni de un frame), su clase nueva
  de la tabla (como insert), un control por otro y un no visual por otro. Lo que su lector
  SALTA con las clases nuevas y no saltaba con las viejas se perderia: entonces nada escrito y
  la lista (DSGN-256; no una regla de herencia: lo dice el lector, y de una que desciende no
  salta nada). Solo a lo largo de su linea de clases (DSGN-268, David, 17-dic-2026). Los hijos
  que la clase nueva no puede tener (cargado, ya no estan en el: PARENTOF=) niegan el cambio
  (DSGN-258; con la linea de clases es la segunda barrera: se sacaban fuera). Despues,
  el bloque de cada uno como lo escribe el IDE para su clase nueva, lo que hizo en otros
  (LoQueHizoEnOtros), su campo con su tipo nuevo y su unidad en el uses (CambiaElCampo,
  PonEnElUses). '' y ACambios (uno por entrada, YaLoEra si ya lo era), AEnOtros y
  AQuitadasEnOtros; o la negativa, y F no vale para escribir }
function CambiaClasesEnMemoria(var F: TFormEnEdicion; const ANombres, AClases: TArray<string>;
  out ACambios: TArray<TCambioDeClase>; out AEnOtros, AQuitadasEnOtros: TArray<string>): string;
var
  Obj: TStyleObj;
  Nombres: TArray<string>;   // los que cambian de verdad
  DeQuien: TArray<Integer>;  // de cada uno, su entrada
  NoGuarda: TArray<string>;
  Otras: TArray<TGuardadaComo>;
begin
  Result := '';
  AEnOtros := [];
  AQuitadasEnOtros := [];
  SetLength(ACambios, Length(ANombres));
  var LineasDelPrincipio := Copy(F.Doc.Lines);
  // el valor que tenia cada uno es el de antes del cambio (AlObjetoCargado)
  F.AntesDelGesto := F.Doc.TextoDe(LineasDelPrincipio);
  var Lineas := Copy(F.Doc.Lines);
  var Ctl := IdDelControl(F.EsFmx);
  // 1. cada uno: que se toque aqui, su clase nueva (la tabla, como insert), del mismo tipo
  for var I := 0 to High(ANombres) do
  begin
    Result := BuscaElQueSeToca(F, ANombres[I], Obj);
    if Result = '' then
      Result := QueNoSeToca(F, Obj);
    if Result <> '' then
      Exit;
    var Ca := Default(TCambioDeClase);
    Ca.Nombre := NombreDe(Obj);
    Ca.Vieja := Obj.ClassName_;
    Ca.PropsAntes := F.Doc.PropiedadesConItems(Obj);
    for var J := 0 to I - 1 do
      if MismoIdentificador(ACambios[J].Nombre, Ca.Nombre) then
        Exit(MsgText(SR_DESIGNER_SET_ITEMS_CLASES));
    var IdNueva: string;
    if not F.Tabla.ClaseDeNombre(AClases[I].Trim, IdNueva) then
      Exit(ClaseQueNoEsta(F.Tabla, AClases[I].Trim, F.Marco, F.TablaAnterior));
    Ca.Nueva := F.Tabla.Classes[IdNueva];
    // ...y su identidad: buscarla otra vez por el nombre suelto (Nueva) perdia la unidad que
    // escribio el agente - con una clase que declaran dos unidades (hecho X), ni el juez de
    // paginas ni el uses la encontraban (B15 del revisor del paisaje de la 1.35)
    Ca.IdNueva := IdNueva;
    ACambios[I] := Ca;
    if MismoIdentificador(Ca.Nueva, Ca.Vieja) then
    begin
      // el MISMO nombre corto no es la misma clase si la pedida es de otra unidad: la TColumn de
      // Tee.Grid.Columns sobre una de FMX.Grid contestaba DSGN-259 "ya lo era" (F24 de la
      // auditoria externa de la 1.35, GPT Astra 6.3; medido). La del objeto, por la tabla: si su
      // nombre la dice sola, se compara su identidad; si la declaran dos unidades, no se sabe
      var IdDeAhora: string;
      if F.Tabla.ClaseDeNombre(Ca.Vieja, IdDeAhora) then
      begin
        if IdDeAhora <> IdNueva then
          Exit(MsgFmt(SR_DESIGNER_CLASE_OTRA_LINEA_FMT, [Ca.Nombre, Ca.Vieja, AClases[I].Trim]));
      end
      else if AClases[I].Trim.Contains('.') then
        Exit(MsgFmt(SR_DESIGNER_CLASE_DEL_OBJETO_AMBIGUA_FMT, [Ca.Nombre, Ca.Vieja, AClases[I].Trim]));
      ACambios[I].YaLoEra := True;
      Continue;
    end;
    // del mismo tipo, por la cadena de la tabla (el fuente): un control por otro, un no visual
    // por otro (su sitio en el form no es el mismo); lo que no se tiene asi en un form, nunca
    var EsCtl := F.Tabla.Desciende(IdNueva, Ctl);
    var IdVieja: string;
    var EraCtl := EsCtl;
    if F.Tabla.ClaseDeNombre(Ca.Vieja, IdVieja) then
      EraCtl := F.Tabla.Desciende(IdVieja, Ctl);
    // (por LA regla de insert: NoEsDeUnForm; B2 de la 1.35)
    var DeUnForm := not NoEsDeUnForm(F, IdNueva);
    if not DeUnForm or (EsCtl <> EraCtl) then
      Exit(MsgFmt(SR_DESIGNER_CLASE_OTRO_TIPO_FMT, [Ca.Nombre, Ca.Vieja, Ca.Nueva,
        MsgText(IfThen(EraCtl, SF_DESIGNER_ES_UN_CONTROL, SF_DESIGNER_ES_NO_VISUAL)),
        MsgText(IfThen(not DeUnForm, SF_DESIGNER_NO_ES_DE_UN_FORM,
          IfThen(EsCtl, SF_DESIGNER_ES_UN_CONTROL, SF_DESIGNER_ES_NO_VISUAL)))]));
    // ...y solo a lo largo de su LINEA de clases, por la cadena de la tabla (el fuente): la nueva
    // desciende de la vieja, o la vieja de la nueva (David, 17-dic-2026: "mas seguro, mas claro y
    // menos conflictivo"). Asi la nueva tiene todo lo de la vieja, o es su antepasada y el lector dice
    // que falta (DSGN-256); los casos que dieron hallazgo en cada ronda de la 1.35 (paginas, hijos que
    // no caben, referencias de otro tipo, el TabOrder de una clase que no lo tiene) son todos de
    // clases sin parentesco. Una vieja que la tabla no conoce no deja juzgarlo: tampoco se hace. El
    // camino para otra clase lo dice la negativa: insertar, set parent= de los hijos, borrar
    if (IdVieja = '') or not (F.Tabla.Desciende(IdNueva, IdVieja) or F.Tabla.Desciende(IdVieja, IdNueva)) then
      Exit(MsgFmt(SR_DESIGNER_CLASE_OTRA_LINEA_FMT, [Ca.Nombre, Ca.Vieja, Ca.Nueva]));
    // su linea en el form, con la clase nueva: por EL compositor de la cabecera
    var Clave, Nom, Cls, Resto: string;
    var Ini := Obj.StartLine - 1;
    if LineaDeObjeto(Lineas[Ini], Clave, Nom, Cls, Resto) then
      Lineas[Ini] := LineaDeObjetoCon(Lineas[Ini], Clave, Nom, Ca.Nueva, Resto);
    Nombres := Nombres + [Ca.Nombre];
    DeQuien := DeQuien + [I];
  end;
  if Length(Nombres) = 0 then
    Exit;
  F.Doc.SetLines(Lineas);
  F.Doc.Reparsea;
  // 1a. su padre la tiene que poder tener, por EL juez de insert y set parent= (PadreQueNoVale), con
  // las clases NUEVAS de toda la tanda: uno cuyo padre tambien cambia se juzgaba con la vieja (D1 de la
  // revision 3 de la 1.35, medido: Marco TPanel -> TPageControl con su hijo -> TTabSheet decia que Marco
  // no era un control de paginas). De la clase del hijo solo depende el ser PAGINA (una TTabSheet solo
  // en un control de paginas, y en uno de ellos solo paginas): se pregunta cuando hay una de por medio
  // - la nueva o la vieja es pagina, o su padre (ya con la suya) es un control de paginas que la tabla
  // conoce -; preguntarlo siempre negaba por un contenedor que la tabla no conoce los 263 TLabel del
  // campo. Una TTabSheet hecha TPanel se escribia suelta en su TPageControl, que el IDE no guarda
  // (Z3a#5 de la revision de la 1.35, medido)
  if not F.EsFmx then
    for var K := 0 to High(Nombres) do
    begin
      var O := ObjetoPorNombre(F.Doc, Nombres[K]);
      var IdN := ACambios[DeQuien[K]].IdNueva;
      var IdV, IdP: string;
      if (O = nil) or (O.Parent = nil) or (IdN = '') or not F.Tabla.Desciende(IdN, ID_VCL_CONTROL) then
        Continue;
      var EraPagina := F.Tabla.ClaseDeNombre(ACambios[DeQuien[K]].Vieja, IdV) and
        F.Tabla.Desciende(IdV, ID_VCL_TABSHEET);
      var EnPaginas := F.Tabla.ClaseDeNombre(O.Parent.ClassName_, IdP) and
        F.Tabla.Desciende(IdP, ID_VCL_PAGECONTROL);
      // (cuando CAMBIA el ser pagina, no cuando lo era y lo sigue siendo: una TTabSheet hecha otra
      // pagina dentro de un control de paginas que la tabla no conoce pasaba antes y no se niega
      // ahora; 4D2 de la ronda 4 de la 1.35)
      if (F.Tabla.Desciende(IdN, ID_VCL_TABSHEET) <> EraPagina) or EnPaginas then
      begin
        Result := PadreQueNoVale(F, O.Parent, False, IdN);
        if Result <> '' then
          Exit;
      end;
      // ...y sus HIJOS con la clase nueva de su padre, por el mismo juez: un TPageControl hecho TPanel
      // se escribia con sus TTabSheet dentro (el IDE las carga sin control de paginas: no se ven) y un
      // TPanel hecho TPageControl con su boton dentro (el IDE no lo guarda: un control de paginas
      // solo escribe sus paginas), y set parent= niega los dos (medido: 4D1 de la ronda 4 de la 1.35).
      // Solo los controles: lo de dentro de un no visual (los campos de un dataset, las acciones)
      // no son hijos de la ventana. Y solo con una PAGINA de por medio (el hijo lo es, o el padre
      // es ahora un control de paginas que la tabla conoce), como arriba: el juez entero negaba
      // tambien por csAcceptsControls un TGroupBox con hijos hecho TRadioGroup, que el IDE guarda
      // con ellos (su GetChildren los escribe) y que se escribia (medido: ronda 5 de la 1.35), y un
      // control de paginas de terceros hecho su subclase. Sacarlos fuera en vez de negar es la
      // regla 3 de C1 (David). La negativa nombra al hijo que no cabe
      var EsPaginas := F.Tabla.Desciende(IdN, ID_VCL_PAGECONTROL);
      for var H in O.Children do
      begin
        var IdH: string;
        if (H.ObjName = '') or not F.Tabla.ClaseDeNombre(H.ClassName_, IdH) or
           not F.Tabla.Desciende(IdH, ID_VCL_CONTROL) or
           not (EsPaginas or F.Tabla.Desciende(IdH, ID_VCL_TABSHEET)) then
          Continue;
        Result := PadreQueNoVale(F, O, False, IdH);
        if Result <> '' then
          Exit(Result + MsgFmt(SF_DESIGNER_HIJO_QUE_NO_CABE_FMT, [NombreDe(H), H.ClassName_]));
      end;
    end;
  // 1b. lo que APUNTA a uno de ellos (Panel.PopupMenu = Menu) tiene que poder seguir apuntandole, por
  // EL juez de una referencia de set (TipoQueNoCasa): el lector del IDE no lo dice - asigna la
  // referencia sin mirar su clase (TPropFixup.ResolveReference: SetOrdProp) -, y un TPopupMenu hecho
  // TMainMenu se escribia con el PopupMenu de un panel apuntandole y lint decia CLEAN (Z3a#5 de la
  // revision de la 1.35, medido). De cualquier objeto del form, la raiz tambien (su Menu)
  Result := ReferenciaQueYaNoCasa(F, Nombres);
  if Result <> '' then
    Exit;
  // 2. la unidad: el campo con su tipo nuevo y la unidad de la clase nueva en el uses (las de
  // insert: UnidadesDeLaClase y PonEnElUses, con el juez de dcc)
  if F.HayPas then
  begin
    var Pas := F.PasTexto;
    var ClaseDelForm := ClaseEnSuUnidad(F.Dfm, F.Doc.Root.ClassName_);
    // el uses, UNA vez por clase nueva distinta: la segunda de la misma ya la tiene puesta
    // (o sigue en la implementacion, con la misma nota), y cada PonEnElUses lee la unidad
    // entera (R1b#1 de la 1.35, medido: 60 cambios sobre una unidad de 13.500 lineas
    // costaban ~13 ms por nombre mas que sobre una pequena)
    var ClasesHechas: TArray<string> := [];
    var NotasHechas: TArray<string> := [];
    // los campos, con UNA lectura de la unidad para los de declaracion propia (CambiaLosCampos:
    // cada CambiaElCampo la leia entera, R1b#1 de la 1.35); el uses, despues: un cambio no mueve
    // al otro
    var Nuevas: TArray<string>;
    SetLength(Nuevas, Length(Nombres));
    for var K := 0 to High(Nombres) do
      Nuevas[K] := ACambios[DeQuien[K]].Nueva;
    Result := CambiaLosCampos(Pas, ClaseDelForm, Nombres, Nuevas, F.PasNombre);
    if Result <> '' then
      Exit;
    for var K := 0 to High(Nombres) do
    begin
      var I := DeQuien[K];
      var Hecha := -1;
      for var J := 0 to High(ClasesHechas) do
        if ClasesHechas[J] = ACambios[I].IdNueva then
          Hecha := J;
      if Hecha >= 0 then
      begin
        ACambios[I].UsesNota := NotasHechas[Hecha];
        Continue;
      end;
      var Unidades: TArray<string>;
      Unidades := UnidadesDeLaClaseDeId(F, ACambios[I].IdNueva);
      var AH := Default(TInsertado);
      var Pendientes: TArray<string>;
      Result := PonEnElUses(F, Pas, Unidades, AH, Pendientes);
      if Result <> '' then
        Exit(Result + MsgFmt(SF_DESIGNER_INSERT_TRAS_USES_FMT, [string.Join(', ', Pendientes)]));
      // ...y las de la cadena de la nueva, que el IDE pone al guardar el form (W12 de la 1.35)
      ConLasUnidadesDeSuCadena(F, ACambios[I].IdNueva, Pas, AH);
      ACambios[I].UsesAnadida := AH.UsesAnadida;
      ACambios[I].UsesNota := AH.UsesNota;
      ClasesHechas := ClasesHechas + [ACambios[I].IdNueva];
      NotasHechas := NotasHechas + [AH.UsesNota];
    end;
    F.PasTexto := Pas;
  end;
  // 3. el juez UNA vez para todos: el form con las clases nuevas, cargado y escrito como lo hace
  // el IDE; de cada uno, lo suyo (su orden, sus stored False), y de sus hijos, en que padre
  // quedaron
  var Tanda := Default(TJuicioDeLaTanda);
  var ConEditores := False; // el juicio contesto con los editores de seleccion (el paso 6)
  var Sin: ISinDeLaTanda := TSinDeLaTanda.Create(@F, LineasDelPrincipio, Nombres);
  begin
    var Hijos: TArray<string> := [];
    var DeHijo: TArray<Integer> := [];
    for var K := 0 to High(Nombres) do
    begin
      var O := ObjetoPorNombre(F.Doc, Nombres[K]);
      if O <> nil then
        for var H in O.Children do
          if H.ObjName <> '' then
          begin
            Hijos := Hijos + [NombreDe(H)];
            DeHijo := DeHijo + [K];
          end;
    end;
    var Pedidos := Nombres + Hijos;
    // con las preguntas a los editores de seleccion de las clases nuevas (las unidades que el IDE
    // pone en el uses al guardar el form: el paso 6), si hay unidad donde ponerlas; si con ellas no
    // contesta (un paquete que no carga, un editor que se cuelga), otra vez sin ellas, como insert:
    // se pierden sus unidades, no el cambio (D8 de la 1.35)
    ConEditores := F.HayPas;
    for var Vez := 1 to (if ConEditores then 2 else 1) do
    begin
      Tanda.Juicio := PropiedadesComoLasEscribeElIde(F.Dfm, F.Doc.TextoDe(F.Doc.Lines), F.Doc.Encoding, Pedidos[0],
        F.JuzgandoDesde, nil, False, '', IfThen(F.HayPas, F.PasTexto, ''), ConEditores, nil, Copy(Pedidos, 1, MaxInt));
      // lo que leyo, para mirarlo otra vez antes de escribir (B5 rev6)
      F.LeidoPorElJuez := F.LeidoPorElJuez + Tanda.Juicio.Leidos;
      if (Tanda.Juicio.Fallo = '') or not ConEditores then
        Break;
      ConEditores := False;
    end;
    if Tanda.Juicio.Fallo <> '' then
    begin
      if SinTiempoDelCliente(Tanda.Juicio.Fallo) then
        Exit(Tanda.Juicio.Fallo);
      Exit(MsgFmt(SR_DESIGNER_CLASE_NO_CARGA_FMT, [Nombres[0], ACambios[DeQuien[0]].Nueva,
        IfThen(Tanda.Juicio.Error <> '', Tanda.Juicio.Error, MsgCuerpo(Tanda.Juicio.Fallo))]));
    end;
    // juzgada con otra clase que la suya (su paquete no lo carga el ayudante): no se sabe que
    // perderia, no se escribe
    for var K := 0 to High(Nombres) do
      for var Su in Tanda.Juicio.Sustituidas do
        if MismoIdentificador(Su, ACambios[DeQuien[K]].Nueva) then
          Exit(MsgFmt(SR_DESIGNER_CLASE_NO_CARGA_FMT, [Nombres[K], ACambios[DeQuien[K]].Nueva,
            MsgFmt(SF_DESIGNER_IDE_SUSTITUIDA_FMT, [ACambios[DeQuien[K]].Nueva])]));
    // 4. lo que se perderia: lo que su lector salta ahora y no saltaba con las viejas (el form
    // de antes, UNA pregunta para todos: TSinDeLaTanda), de cualquier componente de este form -
    // una referencia a uno que ya no es de su tipo tambien se pierde -
    var Ahora: TArray<TIgnorada> := [];
    var DeAntes: TArray<TIgnorada> := [];
    for var Ig in Tanda.Juicio.Ignoradas do
      if (Ig.Componente <> '') and LeidoEnElForm(Ig.Fichero, F.Dfm) then
        Ahora := Ahora + [Ig];
    for var Ig in Sin.Juicio.Ignoradas do
      if LeidoEnElForm(Ig.Fichero, F.Dfm) then
        DeAntes := DeAntes + [Ig];
    // (EL de "lo que trae la edicion": TLoQueTraeLaEdicion.Filtra)
    var Perdidas := TLoQueTraeLaEdicion.Filtra<TIgnorada>(Ahora, DeAntes, ClaveDeIgnorada);
    if Length(Perdidas) > 0 then
    begin
      var Lista: TArray<string> := [];
      var Quien := 0;
      for var Pd in Perdidas do
        Lista := Lista + [MsgFmt(SF_DESIGNER_CLASE_PIERDE_PROP_FMT, [Pd.Componente + '.' + Pd.Propiedad, Pd.Motivo])];
      for var K := 0 to High(Nombres) do
        if MismoIdentificador(Perdidas[0].Componente, Nombres[K]) then
          Quien := K;
      Exit(MsgFmt(SR_DESIGNER_CLASE_PIERDE_FMT, [Nombres[Quien], ACambios[DeQuien[Quien]].Nueva,
        ConTope(Lista, '; ', 20)]));
    end;
    // 5. los hijos que la clase nueva no puede tener: cargados, ya no estan en el (PARENTOF=
    // dice otro padre, o ninguno). Niegan el cambio y se nombran (se sacaban fuera, SacaLosHijos:
    // con la linea de clases ya no hace falta, y esto queda de segunda barrera)
    for var K := 0 to High(Nombres) do
    begin
      var Fuera: TArray<string> := [];
      for var J := 0 to High(Hijos) do
        if DeHijo[J] = K then
          for var Pd in Tanda.Juicio.PadresDe do
            if MismoIdentificador(Pd.Componente, Hijos[J]) and
               ((Length(Pd.Props) = 0) or not MismoIdentificador(Pd.Props[0], Nombres[K])) then
              Fuera := Fuera + [Hijos[J]];
      if Length(Fuera) > 0 then
        Exit(MsgFmt(SR_DESIGNER_CLASE_HIJOS_FUERA_FMT, [Nombres[K], ACambios[DeQuien[K]].Nueva,
          string.Join(', ', Fuera)]));
    end;
  end;
  // 6. ...y las unidades que piden los EDITORES de seleccion de cada clase nueva (REQUIRES= de ese
  // juicio): el IDE las pone en el uses al guardar el form, ademas de la de la clase (David lo vio
  // en el IDE el 17-dic). insert las ponia y el cambio de clase no: TFDMemTable pide 8 unidades,
  // TFDQuery 10 (medido: FireDAC.Stan.Async y FireDAC.DApt). UNA vez por clase nueva, en el
  // primero que la toma, como el uses del paso 2; lo que no se pudo, en su nota (D8 de la 1.35)
  if F.HayPas then
  begin
    var Pas := F.PasTexto;
    var Preguntadas: TArray<string> := [];
    for var K := 0 to High(Nombres) do
    begin
      var I := DeQuien[K];
      var Ya := False;
      for var P in Preguntadas do
        if P = ACambios[I].IdNueva then
          Ya := True;
      if Ya then
        Continue;
      Preguntadas := Preguntadas + [ACambios[I].IdNueva];
      var Ed := Default(TDelSoltado);
      Ed.SePregunto := True;
      Ed.EditoresPreguntados := ConEditores;
      Ed.UnidadesQuePide := DelComponente(Tanda.Juicio.UnidadesQuePideDe, Nombres[K]);
      Ed.EditoresSinPreguntar := DelComponente(Tanda.Juicio.EditoresSinPreguntarDe, Nombres[K]);
      // lo del paso 2 delante: PonEnElUses anade a lo que ya dice
      var AH := Default(TInsertado);
      AH.UsesAnadida := ACambios[I].UsesAnadida;
      AH.UsesNota := ACambios[I].UsesNota;
      ConLasUnidadesQuePide(F, Ed, ACambios[I].Nueva, Pas, AH);
      ACambios[I].UsesAnadida := AH.UsesAnadida;
      ACambios[I].UsesNota := AH.UsesNota;
      ACambios[I].NotaEditores := AH.NotaEditores;
    end;
    F.PasTexto := Pas;
  end;
  // 7. el bloque de cada uno como lo escribe el IDE para su clase nueva, de ese juicio
  // (ConLasPropiedadesDelIde, sin nada puesto: lo que la clase ya da no se escribe)
  for var K := 0 to High(Nombres) do
    F.Doc.SetLines(ConLasPropiedadesDelIde(F, F.Doc.Lines, Nombres[K], [], ACambios[DeQuien[K]].NotaIde, NoGuarda,
      Otras, False, '', '', False, @Tanda));
  var EscritoCon := F.EscritoConLoPuesto;
  // 8. ...y lo que hizo en OTROS, como en un set (SIN: el form de antes, ya preguntado)
  var Final := LoQueHizoEnOtros(F, F.Doc.Lines, EscritoCon, EscritoSinUnaVez(@F, SinDeUnoDeLaTanda(Sin, 0)),
    Nombres, AEnOtros, AQuitadasEnOtros);
  F.Doc.SetLines(Final);
  F.Doc.Reparsea;
  for var K := 0 to High(Nombres) do
    ACambios[DeQuien[K]].SinLoPuesto := SinDeUnoDeLaTanda(Sin, K);
  // 9. la linea de su campo, ya escrito, para la respuesta
  if F.HayPas then
  begin
    var U := LeeFuentePascal(F.PasTexto);
    try
      var Cls := U.Clase(ClaseEnSuUnidad(F.Dfm, F.Doc.Root.ClassName_));
      if Cls <> nil then
        for var K := 0 to High(Nombres) do
          for var C in Cls.Campos do
            if not C.DeClase and MismoIdentificador(C.Nombre, Nombres[K]) then
              ACambios[DeQuien[K]].CampoEn := C.Linea + 1;
    finally
      U.Free;
    end;
  end;
end;

{ Lo que dice la respuesta de UN cambio de clase, con el form ya escrito. Quien llama lo libera }
function CambioEnJson(const F: TFormEnEdicion; const ACa: TCambioDeClase): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('classChanged', ACa.Nombre);
  Result.AddPair('from', ACa.Vieja);
  Result.AddPair('to', ACa.Nueva);
  if ACa.YaLoEra then
  begin
    Result.AddPair('note', MsgFmt(SN_DESIGNER_YA_ES_DE_CLASE_FMT, [ACa.Nombre, ACa.Vieja]));
    Exit;
  end;
  var Obj := ObjetoPorNombre(F.Doc, ACa.Nombre);
  if Obj <> nil then
    Result.AddPair('line', TJSONNumber.Create(Obj.StartLine));
  if ACa.CampoEn > 0 then
    Result.AddPair('fieldAt', Donde(F.PasNombre, ACa.CampoEn))
  else if F.HayPas then
    Result.AddPair('fieldNote', MsgFmt(SF_DESIGNER_SIN_CAMPO_FMT, [ACa.Nombre, F.PasNombre]));
  if ACa.UsesAnadida <> '' then
    Result.AddPair('usesAdded', ACa.UsesAnadida);
  if ACa.UsesNota <> '' then
    Result.AddPair('usesNote', ACa.UsesNota);
  if ACa.NotaEditores <> '' then
    Result.AddPair('unitsNote', ACa.NotaEditores);
  if ACa.NotaIde <> '' then
    Result.AddPair('ideNote', ACa.NotaIde);
  if Obj <> nil then
    PonLoQueTambienEscribio(Result, ACa.Nombre, ACa.PropsAntes, F.Doc.PropiedadesConItems(Obj), [], ACa.SinLoPuesto);
  Result.AddPair('note', MsgFmt(SN_DESIGNER_CLASE_CAMBIADA_FMT, [ACa.Nombre, ACa.Nueva, ACa.Vieja, F.PasNombre]));
end;

{ set prop=ClassName de UN componente, o de varios en una tanda de items solo de ClassName
  (cada uno una vez): el form y su unidad abiertos, el cambio en memoria
  (CambiaClasesEnMemoria) y una escritura de los dos, todo o nada }
function CambiaClases(const APath: string; const ANombres, AClases: TArray<string>; ATanda: Boolean): string;
var
  F: TFormEnEdicion;
  Antes, AntesPas: TArray<Byte>;
  Cambios: TArray<TCambioDeClase>;
  EnOtros, Quitadas: TArray<string>;
begin
  // el juicio FUERA del cerrojo, que solo se coge para leer y para escribir (V173c de la 1.23.1)
  Result := AbreFormParaJuzgar(APath, True, True, F, Antes, AntesPas);
  if Result <> '' then
    Exit;
  try
    var PasAntes := F.PasTexto;
    Result := CambiaClasesEnMemoria(F, ANombres, AClases, Cambios, EnOtros, Quitadas);
    if Result <> '' then
      Exit;
    var Cambia := False;
    for var Ca in Cambios do
      if not Ca.YaLoEra then
        Cambia := True;
    if not ATanda and not Cambia then
      Exit(MsgFmt(SN_DESIGNER_YA_ES_DE_CLASE_FMT, [Cambios[0].Nombre, Cambios[0].Vieja]));
    if Cambia then
    begin
      // con el cerrojo: el form y la unidad son los que se juzgaron
      Result := EscribeLoJuzgado(F, Antes, AntesPas, F.Doc.TextoDe(F.Doc.Lines), F.PasTexto,
        function: string
        begin
          Result := EscribeFormYUnidad(F, F.Doc.TextoDe(F.Doc.Lines), F.PasTexto, F.PasTexto <> PasAntes);
        end);
      if Result <> '' then
        Exit;
    end;
    var Ret: TJSONObject;
    if ATanda then
    begin
      Ret := TJSONObject.Create;
      var Nombres := TJSONArray.Create;
      Ret.AddPair('set', Nombres);
      var Lista := TJSONArray.Create;
      Ret.AddPair('items', Lista);
      for var Ca in Cambios do
      begin
        Nombres.Add(Ca.Nombre);
        Lista.AddElement(CambioEnJson(F, Ca));
      end;
    end
    else
      Ret := CambioEnJson(F, Cambios[0]);
    try
      Ret.AddPair('file', F.DfmNombre);
      PonEnOtros(Ret, EnOtros, Quitadas);
      if Cambia then
        PonAvisosDespues(Ret, F, F.Doc.TextoDe(F.Doc.Lines));
      if ATanda then
        Ret.AddPair('note', MsgFmt(SN_DESIGNER_CLASES_TANDA_FMT, [Length(Cambios), F.DfmNombre]));
      Result := Ret.ToJSON;
    finally
      Ret.Free;
    end;
  finally
    F.Doc.Free;
  end;
end;

{ Una tanda de set que PoneJuntos puede intentar: dos o mas entradas, ninguna append (la
  coleccion entera se compone de lo que dejo la anterior) ni un renombre }
function TandaParaJuntar(const AFilas, AProps: TArray<TArray<string>>): Boolean;
begin
  Result := False;
  if Length(AFilas) < 2 then
    Exit;
  for var I := 0 to High(AFilas) do
  begin
    if SameText(AFilas[I][4].Trim, 'True') then
      Exit;
    for var P in AProps[I] do
      if SameText(P.Trim, 'Name') then
        Exit;
  end;
  Result := True;
end;

{ Las propiedades de APuestas (las puestas en AObj, AComponente) que NO van en ASueltas -las que
  el ayudante pone sobre el objeto ya cargado, compuestas por PuestaDeRuta-, como "Componente.Prop":
  se leen con el form. La que su clase guarda por codigo sin publicarla (el Left y el
  Top de uno no visual: el sitio de su icono) no cuenta: ni mueve a nadie ni nadie la mueve.
  Ni las de ASinEfecto (Componente.Prop), las que el ayudante no pudo poner: un evento no hace
  nada en el form, se lea cuando se lea }
function LasQueNoVanSueltas(const F: TFormEnEdicion; AObj: TStyleObj; const AComponente: string;
  const APuestas, ASueltas, ASinEfecto: TArray<string>): TArray<string>;
begin
  Result := [];
  var IdC := '';
  if (AObj = nil) or (F.Tabla = nil) or not F.Tabla.ClaseDeNombre(AObj.ClassName_, IdC) then
    IdC := '';
  for var P in APuestas do
  begin
    var Va := ((IdC <> '') and F.Tabla.DefinidaPorCodigo(IdC, P) and
      not Publica(F.Tabla, IdC, PrimerTrozo(P, ['.']))) or MatchText(AComponente + '.' + P, ASinEfecto);
    var Ruta, Valor: string;
    for var S in ASueltas do
      if LeePuestaDeRuta(S, Ruta, Valor) and SameText(Ruta, AComponente + '.' + P) then
        Va := True;
    if not Va then
      Result := Result + [AComponente + '.' + P];
  end;
end;

{ Si dos forms escritos por el IDE (ACon, ASin) son el mismo quitando las lineas de APuestas (Componente.Prop) }
function SoloCambianSusLineas(const ACon, ASin, APuestas: TArray<string>): Boolean;

  function SinEllas(const AEscrito: TArray<string>): string;
  begin
    var Doc := TStyleDoc.DeTexto(string.Join(#13#10, AEscrito));
    try
      var Fuera: TArray<Boolean>;
      SetLength(Fuera, Length(Doc.Lines));
      for var P in APuestas do
      begin
        var Punto := Pos('.', P);
        var O := ObjetoPorNombre(Doc, Copy(P, 1, Punto - 1));
        var Ini, Fin: Integer;
        if (O <> nil) and Doc.PropLines(O, Copy(P, Punto + 1, MaxInt), Ini, Fin) then
          for var I := Ini to Fin do
            Fuera[I] := True;
      end;
      var Quedan: TArray<string>;
      SetLength(Quedan, Length(Doc.Lines));
      var N := 0;
      for var I := 0 to High(Doc.Lines) do
        if not Fuera[I] then
        begin
          Quedan[N] := Doc.Lines[I];
          Inc(N);
        end;
      SetLength(Quedan, N);
      Result := string.Join(#13#10, Quedan);
    finally
      Doc.Free;
    end;
  end;

begin
  Result := (Length(ACon) > 0) and (Length(ASin) > 0) and (SinEllas(ACon) = SinEllas(ASin));
end;

{ Lo puesto de TODOS los de una tanda para un juez solo, compuesto como lo compone para uno
  (ConLasPropiedadesDelIde con Componer, uno tras otro): AEnTexto, el form con lo de cada uno lo
  ultimo que lee su cargador; AAlJuez y ASueltas, lo de una linea sobre el objeto ya cargado, y
  ADeCadaUno, las sueltas de cada uno. AEnElTexto: Componente.Prop que no van sueltas
  (TJuicioDeLaTanda.EnElTexto). La de set items= y la de insert items= (1.38) }
function ComponeLaTanda(var F: TFormEnEdicion; const ANombres: TArray<string>; const APuestas: TArray<TArray<string>>;
  out AEnTexto, AAlJuez, ASueltas: TArray<string>; out ADeCadaUno: TArray<TArray<string>>;
  const AEnElTexto: TArray<string>): Boolean;
var
  Nota: string;
  NoGuarda: TArray<string>;
  Otras: TArray<TGuardadaComo>;
begin
  Result := False;
  var Tanda := Default(TJuicioDeLaTanda);
  Tanda.Componer := True;
  Tanda.EnElTexto := AEnElTexto;
  AEnTexto := Copy(F.Doc.Lines);
  AAlJuez := Copy(F.Doc.Lines);
  ASueltas := [];
  SetLength(ADeCadaUno, Length(ANombres));
  for var I := 0 to High(ANombres) do
  begin
    Tanda.Texto := '';
    ConLasPropiedadesDelIde(F, AEnTexto, ANombres[I], APuestas[I], Nota, NoGuarda, Otras, False, '', '', False, @Tanda);
    if Tanda.Texto = '' then
      Exit;
    AEnTexto := SplitToLines(Tanda.Texto);
    Tanda.Texto := '';
    ConLasPropiedadesDelIde(F, AAlJuez, ANombres[I], APuestas[I], Nota, NoGuarda, Otras, False, '', '', False, @Tanda);
    if Tanda.Texto = '' then
      Exit;
    if Tanda.AlJuez <> '' then
    begin
      AAlJuez := SplitToLines(Tanda.AlJuez);
      ASueltas := ASueltas + Tanda.Sueltas;
      ADeCadaUno[I] := Tanda.Sueltas;
    end
    else
      AAlJuez := SplitToLines(Tanda.Texto);
  end;
  Result := True;
end;

{ Una tanda de set (ANombres, con sus AProps y AValores) juzgada en UNA carga del form (F2 de la
  1.35): cada entrada por su tabla como un set suelto, y el juez del IDE UNA vez con lo puesto de
  todas y otra sin nada (el form de antes), no dos por entrada - medido en un frame de 747
  componentes, 2 pasadas del ayudante por entrada y el 85-90 % de la llamada (informe de campo:
  13 s por entrada en la VM). Vale solo si da LO MISMO que juzgarlas una detras de otra, y se
  mide, no se supone: cada una un componente con su bloque (ni la raiz, ni heredado, ni de un
  frame en linea, ni dos veces) y lo que escribe el IDE no toca nada mas que lo suyo - nada en
  otros (LoQueHizoEnOtros), y en su bloque nada del setter ademas de lo puesto
  (LoQueTambienEscribio): lo que la carga sola reescribe sale igual de las dos formas -. Sin
  lista de que propiedad mueve a otras (un Align, un tamano): lo dice el juez.
  Y si tocan a otros (R5 de la 1.38: cuatro informes de campo en un dia, 7-10 s por entrada en un
  .fmx de 5.700 lineas y la tanda sin tiempo), tambien vale cuando TODO lo puesto fue al objeto YA
  cargado (Sueltas): el ayudante lo pone uno detras de otro en esa carga, que es lo que hace el
  Inspector del IDE, y lo que movieron se recoge al final, de la tanda entera (AEnOtros,
  AQuitadasEnOtros); AEnOrden: alguna toco mas que lo suyo, y asi se dice. Una cadena o un bloque se lee CON el
  form, antes que lo demas: con uno de esos y algo movido, el orden no es el pedido. Da igual si ELLOS solos no
  tocan nada mas que su linea, y se mide con una carga mas, la de los textos solos (V32 de la 1.41: un
  StyleLookup entre 25 movimientos mandaba las 25 entradas de una en una); si tocan algo, va la de siempre.
  True con APuestos y el form en memoria como los dejaria la de siempre; False si no vale, con el
  porque (APorQueNo, para el DSGN-254 de quien se quede sin tiempo), y quien llama vuelve al form
  de antes y las juzga una detras de otra - una negativa, un juez que no contesta, lo dicen alli,
  como siempre.
  AOrden: las propiedades en el orden en que las pidio la tanda ("indice de ANombres.Prop"), que es
  el que se pone sobre el objeto cargado: un componente en varias entradas llega aqui junto
  (EntradasPorComponente), y sin el las suyas se adelantaban a las de los otros }
function PoneJuntos(var F: TFormEnEdicion; const ANombres, AOrden: TArray<string>;
  const AProps, AValores: TArray<TArray<string>>; out APuestos: TArray<TPuestoEnUno>;
  out AEnOtros, AQuitadasEnOtros: TArray<string>; out AEnOrden: Boolean; out APorQueNo: string): Boolean;
var
  Obj: TStyleObj;
  Nombres: TArray<string>;
  Puestas: TArray<TArray<string>>;
  Nota: string;
  NoGuarda: TArray<string>;
  Otras: TArray<TGuardadaComo>;
begin
  Result := False;
  AEnOtros := [];
  AQuitadasEnOtros := [];
  AEnOrden := False;
  APorQueNo := '';
  var N := Length(ANombres);
  SetLength(APuestos, N);
  SetLength(Nombres, N);
  SetLength(Puestas, N);
  var LineasDelPrincipio := Copy(F.Doc.Lines);
  // el valor que el Inspector cambia es el que tiene el componente: el de antes de la tanda
  F.AntesDelGesto := F.Doc.TextoDe(LineasDelPrincipio);
  // lo que se lee igual en cada entrada (el form de antes, el juicio de todos, el form ya
  // puesto), una vez para la tanda (W27 de la 1.35)
  if F.Leidos = nil then
    F.Leidos := TLeidosDelForm.Create;
  // 1. cada entrada por su tabla (PonEnMemoria), como un set suelto, sin el juez
  for var I := 0 to N - 1 do
  begin
    APuestos[I] := Default(TPuestoEnUno);
    var Cargado: TArray<string>;
    if BuscaOPonHeredadoCon(F, ANombres[I], Obj, APuestos[I].NotaHeredado, Cargado) <> '' then
      Exit;
    if (APuestos[I].NotaHeredado <> '') or (Length(Cargado) > 0) or (Obj.Parent = nil) or
       not SameText(Obj.Clave, 'object') or (InlineQueLoContiene(Obj) <> nil) then
    begin
      APorQueNo := MsgFmt(SF_DESIGNER_TANDA_NO_ES_DEL_FORM_FMT, [ANombres[I]]);
      Exit;
    end;
    APuestos[I].Nombre := NombreDe(Obj);
    Nombres[I] := APuestos[I].Nombre;
    // (el mismo llega junto, EntradasPorComponente; con otro nombre - su ruta -, la de siempre)
    for var J := 0 to I - 1 do
      if MismoIdentificador(Nombres[J], Nombres[I]) then
        Exit;
    APuestos[I].PropsAntes := F.Doc.PropiedadesConItems(Obj);
    SetLength(APuestos[I].Infos, Length(AProps[I]));
    for var K := 0 to High(AProps[I]) do
      if PonEnMemoria(F, APuestos[I].Nombre, AProps[I][K], AValores[I][K], APuestos[I].Infos[K]) <> '' then
        Exit;
    for var Info in APuestos[I].Infos do
      if Info.NadaQueQuitar then
        Exit;
    Puestas[I] := PropsDe(APuestos[I].Infos);
  end;
  // 2. lo que la tabla no juzga (lo de su codigo), por el cargador, como un set suelto
  for var I := 0 to N - 1 do
    if CargaLoPuesto(F, Nombres[I], APuestos[I].Infos, APuestos[I].NotaLector) <> '' then
      Exit;
  // 3. el juez UNA vez, con lo puesto de todos (ComponeLaTanda)
  var Tanda := Default(TJuicioDeLaTanda);
  var EnTexto, AlJuez, Sueltas: TArray<string>;
  var DeCadaUno: TArray<TArray<string>>;
  if not ComponeLaTanda(F, Nombres, Puestas, EnTexto, AlJuez, Sueltas, DeCadaUno) then
    Exit;
  // las propiedades que se leen CON el form, y no sobre el objeto cargado
  var LeidasConElForm: TArray<string> := [];
  var Otros := Copy(Nombres, 1, MaxInt);
  var SinEfecto: TArray<string> := [];
  for var Vez := 1 to 2 do
  begin
    LeidasConElForm := [];
    for var I := 0 to N - 1 do
      LeidasConElForm := LeidasConElForm + LasQueNoVanSueltas(F, ObjetoPorNombre(F.Doc, Nombres[I]), Nombres[I],
        Puestas[I], DeCadaUno[I], SinEfecto);
    // en el orden de la tanda, no por componentes
    var EnSuOrden: TArray<string> := [];
    for var P in AOrden do
    begin
      var Punto := Pos('.', P);
      var DeQuien := Nombres[StrToInt(Copy(P, 1, Punto - 1))] + Copy(P, Punto, MaxInt);
      var Ruta, Valor: string;
      for var S in Sueltas do
        if LeePuestaDeRuta(S, Ruta, Valor) and SameText(Ruta, DeQuien) then
          EnSuOrden := EnSuOrden + [S];
    end;
    if Length(EnSuOrden) = Length(Sueltas) then
      Sueltas := EnSuOrden;
    if Length(Sueltas) > 0 then
      Tanda.Juicio := PropiedadesComoLasEscribeElIde(F.Dfm, F.Doc.TextoDe(AlJuez), F.Doc.Encoding, Nombres[0],
        F.JuzgandoDesde, Sueltas, False, '', '', False, nil, Otros);
    // las que el ayudante no pudo poner (un evento), al texto, y otra vez con las demas (LC1)
    if (Vez = 2) or (Tanda.Juicio.Error = '') or (Length(Tanda.Juicio.NoPuestas) = 0) then
      Break;
    SinEfecto := Tanda.Juicio.NoPuestas;
    if not ComponeLaTanda(F, Nombres, Puestas, EnTexto, AlJuez, Sueltas, DeCadaUno, SinEfecto) then
      Exit;
  end;
  // una que el ayudante no pudo poner sobre el objeto cargado: todo leido con el form, como en uno
  var TodoConElForm := (Length(Sueltas) > 0) and (Tanda.Juicio.Error <> '');
  if TodoConElForm then
    LeidasConElForm := [Nombres[0]];
  if (Length(Sueltas) = 0) or (Tanda.Juicio.Error <> '') then
    Tanda.Juicio := PropiedadesComoLasEscribeElIde(F.Dfm, F.Doc.TextoDe(EnTexto), F.Doc.Encoding, Nombres[0],
      F.JuzgandoDesde, nil, False, '', '', False, nil, Otros);
  // lo que leyo, para mirarlo otra vez antes de escribir (B5 rev6)
  F.LeidoPorElJuez := F.LeidoPorElJuez + Tanda.Juicio.Leidos;
  // 4. lo de cada uno, de ese juicio, como en uno suelto; sin juez para uno, la de siempre
  for var I := 0 to N - 1 do
  begin
    F.Doc.SetLines(ConLasPropiedadesDelIde(F, F.Doc.Lines, Nombres[I], Puestas[I], APuestos[I].NotaIde,
      NoGuarda, Otras, False, '', '', False, @Tanda));
    if APuestos[I].NotaIde <> '' then
      Exit;
    for var K := 0 to High(APuestos[I].Infos) do
      MarcaLoQueGuarda(F, Nombres[I], APuestos[I].Infos[K], NoGuarda, Otras);
  end;
  var EscritoCon := F.EscritoConLoPuesto;
  F.Doc.Reparsea;
  // 5. el form SIN lo puesto, UNA vez para todos y solo si alguno lo necesita; lo pedido que no
  // cambia nada (D28 de la 1.29.3) vuelve a su bloque de antes, como en la de siempre
  var Sin: ISinDeLaTanda := TSinDeLaTanda.Create(@F, LineasDelPrincipio, Nombres);
  for var I := 0 to N - 1 do
  begin
    APuestos[I].SinLoPuesto := SinDeUnoDeLaTanda(Sin, I);
    APuestos[I].NadaCambia := NadaCambiaLoPuesto(F, APuestos[I].PropsAntes, Nombres[I],
      PropsPuestas(APuestos[I].Infos), APuestos[I].SinLoPuesto);
    if APuestos[I].NadaCambia and not RestauraSusPropiedades(F, Nombres[I], LineasDelPrincipio) then
      Exit;
  end;
  // 6. nada en OTROS: lo que el juez escribe distinto con y sin lo puesto, fuera de la tanda
  // ...salvo que todo se pusiera sobre el form cargado, uno detras de otro (R5): entonces lo que
  // movieron es de la tanda
  var Lineas := LoQueHizoEnOtros(F, F.Doc.Lines, EscritoCon, EscritoSinUnaVez(@F, APuestos[0].SinLoPuesto),
    Nombres, AEnOtros, AQuitadasEnOtros);
  AEnOrden := (Length(AEnOtros) > 0) or (Length(AQuitadasEnOtros) > 0);
  F.Doc.SetLines(Lineas);
  F.Doc.Reparsea;
  // 7. ...ni en su bloque nada del setter ademas de lo puesto (lo de la carga sale igual)
  for var I := 0 to N - 1 do
    if not APuestos[I].NadaCambia then
    begin
      Obj := ObjetoPorNombre(F.Doc, Nombres[I]);
      if Obj = nil then
        Exit;
      var Escritas, Quitadas, DeLaCarga, QuitadasPorLaCarga: TArray<string>;
      LoQueTambienEscribio(APuestos[I].PropsAntes, F.Doc.PropiedadesConItems(Obj), PropsPuestas(APuestos[I].Infos),
        APuestos[I].SinLoPuesto, Escritas, Quitadas, DeLaCarga, QuitadasPorLaCarga);
      if (Length(Escritas) > 0) or (Length(Quitadas) > 0) then
        AEnOrden := True;
    end;
  // ...y si se movio algo, lo que se leyo con el form (los textos, los bloques), el solo, no toca nada
  if AEnOrden and (Length(LeidasConElForm) > 0) then
  begin
    var NoTocan := False;
    if not TodoConElForm then
    begin
      var LosTextos := PropiedadesComoLasEscribeElIde(F.Dfm, F.Doc.TextoDe(AlJuez), F.Doc.Encoding, Nombres[0],
        F.JuzgandoDesde, nil, False, '', '', False, nil, Otros);
      F.LeidoPorElJuez := F.LeidoPorElJuez + LosTextos.Leidos;
      NoTocan := (LosTextos.Fallo = '') and (LosTextos.Error = '') and
        SoloCambianSusLineas(LosTextos.Escrito, Sin.Juicio.Escrito, LeidasConElForm);
    end;
    if not NoTocan then
    begin
      APorQueNo := MsgFmt(SF_DESIGNER_TANDA_MEZCLA_FMT, [LeidasConElForm[0]]);
      Exit;
    end;
  end;
  // 8. ...y en la VCL, si movieron algo, ninguna que el form no guarda como se pidio: una detras de otra,
  // esa se deshace con lo que movio, y aqui se quedaba lo que movio (revisor de la 1.38, medido: el Width de
  // un panel alTop no cambiaba y su boton de la derecha se iba 180 pixeles fuera). Ni un Align: sus Explicit*
  // son los limites que tenia, y dependen de lo que dejo la anterior. En FMX da lo mismo de las dos formas
  // (medido: 52 de 52 tandas al azar del revisor y unas 80 sobre forms de ejemplo, byte a byte), y alli
  // pedir el tamano de uno alineado es lo corriente. El sitio de varios hermanos alineados si vale (Colocadas):
  // dice su orden, y una detras de otra es justo lo que los revuelve (V30 de la 1.41)
  if AEnOrden and not EsDesignerFmx(F.Dfm) then
    for var I := 0 to N - 1 do
      for var Info in APuestos[I].Infos do
      begin
        if (Info.GuardadaComo <> '') and not MatchText(Nombres[I] + '.' + Info.Prop, Tanda.Juicio.Colocadas) then
          APorQueNo := MsgFmt(SF_DESIGNER_TANDA_DEVUELTA_FMT, [Nombres[I] + '.' + Info.Prop])
        else if SameText(Info.Prop, 'Align') then
          APorQueNo := MsgFmt(SF_DESIGNER_TANDA_ALIGN_FMT, [Nombres[I]]);
        if APorQueNo <> '' then
          Exit;
      end;
  Result := True;
end;

{ Las entradas de una tanda, UNA por componente: las propiedades de uno que viene en varias, juntas
  y en su orden (12 de las 67 tandas de los modelos locales lo mandan asi, un prop= por entrada;
  medido en el historial de Hermes el 23-dic-2026). AOrden: el de la tanda, para PoneJuntos. False
  si uno pide la MISMA propiedad dos veces: el segundo valor va sobre lo que dejo el primero, y eso
  es una detras de otra }
function EntradasPorComponente(const AComponentes: TArray<string>; const AProps, AValores: TArray<TArray<string>>;
  out ANombres, AOrden: TArray<string>; out APropsDe, AValoresDe: TArray<TArray<string>>): Boolean;
begin
  ANombres := [];
  AOrden := [];
  APropsDe := [];
  AValoresDe := [];
  for var I := 0 to High(AComponentes) do
  begin
    var G := -1;
    for var J := 0 to High(ANombres) do
      if MismoIdentificador(ANombres[J], AComponentes[I]) then
        G := J;
    if G < 0 then
    begin
      ANombres := ANombres + [AComponentes[I]];
      APropsDe := APropsDe + [[]];
      AValoresDe := AValoresDe + [[]];
      G := High(ANombres);
    end;
    for var K := 0 to High(AProps[I]) do
    begin
      if MatchText(AProps[I][K].Trim, APropsDe[G]) then
        Exit(False);
      APropsDe[G] := APropsDe[G] + [AProps[I][K].Trim];
      AValoresDe[G] := AValoresDe[G] + [AValores[I][K]];
      AOrden := AOrden + [G.ToString + '.' + AProps[I][K].Trim];
    end;
  end;
  Result := True;
end;

{ Si todo lo de AProps son eventos de la raiz del form }
function SoloEventosDeLaRaiz(const F: TFormEnEdicion; const AProps: TArray<string>): Boolean;
var
  ClsId: string;
  Propias: TArray<TPropiedadDelUsuario>;
  Hoja: TPropRec;
  Hay: Boolean;
begin
  Result := (Length(AProps) > 0) and (ClaseDeJuezYPropias(F, F.Doc.Root, ClsId, Propias) = '');
  for var P in AProps do
    if Result then
    begin
      JuzgaPropiedad(F.Tabla, ClsId, P.Trim, '', Hoja, Hay);
      Result := Hay and (Hoja.Kind = 'm');
    end;
end;

{ Una tanda de set por componentes (EntradasPorComponente): los eventos del propio form, sueltos y delante, y los demas
  juntos (PoneJuntos). La raiz no va en una tanda junta, que su tamano mueve a los demas; un evento suyo no toca a
  nadie. El OnCreate del form con los OnClick de sus botones, lo que se enlaza al hacerlo, iba de una en una, a 3
  cargas por entrada (informe de campo del 26-dic-2026: 6 eventos, sin tiempo; medido: 18 cargas, ahora 5). Lo que
  contesta, lo de PoneJuntos }
function PoneJuntosConLaRaiz(var F: TFormEnEdicion; ANombres, AOrden: TArray<string>;
  AProps, AValores: TArray<TArray<string>>; out APuestos: TArray<TPuestoEnUno>;
  out AEnOtros, AQuitadasEnOtros: TArray<string>; out AEnOrden: Boolean; out APorQueNo: string): Boolean;
var
  DeLaRaiz: TPuestoEnUno;
  Fallida: Integer;
begin
  var G := -1;
  for var I := 0 to High(ANombres) do
    if MismoIdentificador(ANombres[I], NombreDe(F.Doc.Root)) then
      G := I;
  if (G < 0) or (Length(ANombres) < 2) or not SoloEventosDeLaRaiz(F, AProps[G]) then
    Exit(PoneJuntos(F, ANombres, AOrden, AProps, AValores, APuestos, AEnOtros, AQuitadasEnOtros, AEnOrden, APorQueNo));
  APuestos := nil;
  AEnOtros := [];
  AQuitadasEnOtros := [];
  AEnOrden := False;
  APorQueNo := '';
  // (una negativa la dice la de siempre, con su entrada)
  if (PoneEnMemoria(F, ANombres[G], AProps[G], AValores[G], DeLaRaiz, Fallida) <> '') or DeLaRaiz.NadaQueQuitar then
    Exit(False);
  // el orden de las que quedan, sin las suyas y con los numeros de ahora
  var Orden: TArray<string> := [];
  for var O in AOrden do
  begin
    var Punto := Pos('.', O);
    var N := StrToInt(Copy(O, 1, Punto - 1));
    if N <> G then
      Orden := Orden + [IntToStr(if N > G then N - 1 else N) + Copy(O, Punto, MaxInt)];
  end;
  Delete(ANombres, G, 1);
  Delete(AProps, G, 1);
  Delete(AValores, G, 1);
  Result := PoneJuntos(F, ANombres, Orden, AProps, AValores, APuestos, AEnOtros, AQuitadasEnOtros, AEnOrden, APorQueNo);
  if Result then
    Insert([DeLaRaiz], APuestos, G);
end;

{ set items= (P2 de la 1.32.0): varios componentes en UNA escritura, todo o nada, cada
  uno juzgado como un set suelto (PoneEnMemoria) sobre lo que deja el anterior:
  una lista de objetos con component y prop/value, o component y props. Name (un renombre: toca
  la unidad) y los movimientos (parent, before, after, index) van solos. Un componente
  dos veces vale: el segundo ve lo que dejo el primero, y su respuesta lo de despues }
function PoneVarios(const APath, AItems: string): string;
const
  CAMPOS: array [0 .. 4] of string = ('component', 'prop', 'value', 'props', 'append');
var
  F: TFormEnEdicion;
  Filas: TArray<TArray<string>>;
  Puestos: TArray<TPuestoEnUno>;
  Props, Valores: TArray<TArray<string>>;
  Antes, AntesPas: TArray<Byte>;
begin
  // la forma de la lista y de cada entrada, antes de abrir nada
  Result := EntradasDeItems(AItems, CAMPOS, MsgText(SF_DESIGNER_ITEMS_DE_SET), Filas);
  if Result <> '' then
    Exit;
  SetLength(Props, Length(Filas));
  SetLength(Valores, Length(Filas));
  for var I := 0 to High(Filas) do
  begin
    var Comp := Filas[I][0].Trim;
    var Prop := Filas[I][1];
    var Unas := Filas[I][3];
    // component y una de las dos formas: prop con value, o props
    if (Comp = '') or ((Prop.Trim = '') = (Unas.Trim = '')) or ((Unas.Trim <> '') and (Filas[I][2] <> '')) then
      Exit(MsgFmt(SR_DESIGNER_SET_ITEMS_ENTRADA_FMT, [I + 1, Length(Filas)]));
    // append (C1 de la 1.34): true o false, y solo con prop y value
    var Ap := Filas[I][4].Trim;
    if ((Ap <> '') and not SameText(Ap, 'True') and not SameText(Ap, 'False')) or
       (SameText(Ap, 'True') and (Unas.Trim <> '')) then
      Exit(MsgFmt(SR_DESIGNER_SET_ITEMS_ENTRADA_FMT, [I + 1, Length(Filas)]));
    if Unas.Trim <> '' then
    begin
      Result := ParesDeProps(Unas, Props[I], Valores[I]);
      if Result <> '' then
        Exit(MsgConCausa(SR_DESIGNER_ITEMS_ENTRADA_FMT, Result, [I + 1, Length(Filas), Comp, Result]));
    end
    else
    begin
      if SameText(Prop.Trim, 'Name') then
        Exit(MsgFmt(SR_DESIGNER_SET_ITEMS_ENTRADA_FMT, [I + 1, Length(Filas)]));
      Result := PropiedadQueNoVa(Prop, Filas[I][2]);
      if Result <> '' then
        Exit(MsgConCausa(SR_DESIGNER_ITEMS_ENTRADA_FMT, Result, [I + 1, Length(Filas), Comp, Result]));
      Props[I] := [Prop];
      Valores[I] := [Filas[I][2]];
    end;
  end;
  // la clase (C1 de la 1.35): en una tanda SUYA, toda de ClassName, juzgada como la carga el
  // IDE (CambiaClases); con otras entradas, no: van en otra llamada
  var Clases := 0;
  for var I := 0 to High(Filas) do
    if (Filas[I][3].Trim = '') and SameText(Filas[I][1].Trim, 'ClassName') then
    begin
      if SameText(Filas[I][4].Trim, 'True') then
        Exit(MsgFmt(SR_DESIGNER_SET_ITEMS_ENTRADA_FMT, [I + 1, Length(Filas)]));
      Inc(Clases);
    end;
  if Clases > 0 then
  begin
    if Clases < Length(Filas) then
      Exit(MsgText(SR_DESIGNER_SET_ITEMS_CLASES));
    var Nombres, Nuevas: TArray<string>;
    for var I := 0 to High(Filas) do
    begin
      Nombres := Nombres + [Filas[I][0].Trim];
      Nuevas := Nuevas + [NombreDeValor(Filas[I][2])];
    end;
    Exit(CambiaClases(APath, Nombres, Nuevas, True));
  end;
  // como set de uno: el juicio FUERA del cerrojo (V173c de la 1.23.1)
  Result := AbreFormParaJuzgar(APath, False, True, F, Antes, AntesPas);
  if Result <> '' then
    Exit;
  try
    // uno detras de otro sobre el form como lo deja el anterior, y todo o nada: una
    // negativa, o el plazo del cliente agotado, y no se escribe ninguno
    SetLength(Puestos, Length(Filas));
    var Cambia := False;
    // juntas en UNA carga (F2 de la 1.35), si da lo mismo que una detras de otra - lo mide
    // PoneJuntos -; si no, el form vuelve a como se abrio y la de siempre
    var Juntas := False;
    var EnOtros, QuitadasEnOtros: TArray<string>; // de la tanda entera, si van juntas
    var EnOrden := False;
    var PorQueNo := '';
    if TandaParaJuntar(Filas, Props) then
    begin
      var LineasDeAntes := Copy(F.Doc.Lines);
      var DeCadaEntrada, Nombres, Orden: TArray<string>;
      var PropsDe1, ValoresDe1: TArray<TArray<string>>;
      SetLength(DeCadaEntrada, Length(Filas));
      for var I := 0 to High(Filas) do
        DeCadaEntrada[I] := Filas[I][0].Trim;
      VaPor(MsgFmt(SF_VA_ENTRADAS_FMT, [1, Length(Filas), Length(Filas)]));
      if EntradasPorComponente(DeCadaEntrada, Props, Valores, Nombres, Orden, PropsDe1, ValoresDe1) then
        Juntas := PoneJuntosConLaRaiz(F, Nombres, Orden, PropsDe1, ValoresDe1, Puestos, EnOtros, QuitadasEnOtros, EnOrden,
          PorQueNo)
      else
        PorQueNo := MsgText(SF_DESIGNER_TANDA_DOS_VECES);
      if Juntas then
      begin
        for var P in Puestos do
          if not P.NadaCambia then
            Cambia := True;
      end
      else
      begin
        F.Doc.SetLines(LineasDeAntes);
        F.Doc.Reparsea;
        F.AntesDelGesto := '';
        F.EscritoConLoPuesto := Default(TEscritoPorElJuez);
        F.EscritoSinLoPuesto := Default(TEscritoPorElJuez);
        Puestos := nil;
        SetLength(Puestos, Length(Filas));
      end;
    end;
    if not Juntas then
    for var I := 0 to High(Filas) do
    begin
      var Fallida: Integer;
      VaPor(MsgFmt(SF_VA_ENTRADA_FMT, [I + 1, Length(Filas)]));
      // append: la coleccion entera, con los nuevos al final, sobre lo que deja la anterior
      if SameText(Filas[I][4].Trim, 'True') then
      begin
        var Entero: string;
        Result := ColeccionConLosAnadidos(F, Filas[I][0], Props[I][0], Filas[I][2], Entero);
        if Result <> '' then
          Exit(MsgConCausa(SR_DESIGNER_ITEMS_ENTRADA_FMT, Result, [I + 1, Length(Filas), Filas[I][0].Trim, Result]));
        Valores[I] := [Entero];
      end;
      Result := PoneEnMemoria(F, Filas[I][0].Trim, Props[I], Valores[I], Puestos[I], Fallida);
      if (Result <> '') and (Fallida >= 0) and (Length(Props[I]) > 1) then
        Result := MsgFmt(SR_DESIGNER_PROPS_ENTRADA_FMT, [Fallida + 1, Props[I][Fallida], Result]);
      if Result <> '' then
      begin
        // sin tiempo: cuantos cupieron, para partir la lista
          // (un lote de una: su DSGN-196 de siempre, abajo)
          if SinTiempoDelCliente(Result) and (Length(Filas) > 1) then
            Exit(LoteSinTiempo(F, Result, Length(Filas), I, PorQueNo));
        Exit(MsgConCausa(SR_DESIGNER_ITEMS_ENTRADA_FMT, Result, [I + 1, Length(Filas), Filas[I][0].Trim, Result]));
      end;
      if not Puestos[I].NadaQueQuitar and not Puestos[I].NadaCambia then
        Cambia := True;
    end;
    if Cambia then
    begin
      // con el cerrojo: el form es el que se juzgo
      Result := EscribeLoJuzgado(F, Antes, AntesPas, F.Doc.TextoDe(F.Doc.Lines), '',
        function: string
        begin
          Result := F.Doc.Guarda; // una escritura, si el parser del IDE la lee (9.B)
        end);
      if Result <> '' then
        Exit(LoteSinTiempo(F, Result, Length(Filas), Length(Filas)));
    end;
    // las de append dicen lo anadido: la coleccion entera no viaja
    for var I := 0 to High(Filas) do
      if SameText(Filas[I][4].Trim, 'True') and (Length(Puestos[I].Infos) > 0) then
      begin
        Puestos[I].Infos[0].Valor := Filas[I][2].Trim;
        Puestos[I].Infos[0].HabiaAntes := False;
      end;
    var Ret := TJSONObject.Create;
    try
      var Nombres := TJSONArray.Create;
      Ret.AddPair('set', Nombres);
      var Lista := TJSONArray.Create;
      Ret.AddPair('items', Lista);
      for var P in Puestos do
      begin
        Nombres.Add(P.Nombre);
        if P.NadaQueQuitar then
        begin
          var Nada := TJSONObject.Create;
          Nada.AddPair('set', P.Nombre);
          Nada.AddPair('note', MsgFmt(SN_DESIGNER_NADA_QUE_QUITAR_FMT, [P.Nombre, string.Join(', ', PropsDe(P.Infos))]));
          Lista.AddElement(Nada);
        end
        else
          Lista.AddElement(PuestoEnJson(F, P));
      end;
      NotasUnaVez(Lista);
      Ret.AddPair('file', F.DfmNombre);
      if Cambia then
        PonAvisosDespues(Ret, F, F.Doc.TextoDe(F.Doc.Lines));
      // (juntas: lo dice su nota, que el resultado es el mismo y por que). Los COMPONENTES, no
      // las entradas: dos del mismo eran "Set 2 components" (dirigido de la 1.35 con Qwen4)
      var Componentes: TArray<string> := [];
      for var P in Puestos do
        if not MatchText(P.Nombre, Componentes) then
          Componentes := Componentes + [P.Nombre];
      if Juntas and EnOrden then
      begin
        // lo que movieron, de la tanda y una vez (R5 de la 1.38)
        PonEnOtros(Ret, EnOtros, QuitadasEnOtros);
        Ret.AddPair('note', MsgFmt(SN_DESIGNER_SET_ITEMS_EN_ORDEN_FMT, [Length(Componentes), F.DfmNombre]));
      end
      else if Juntas then
        Ret.AddPair('note', MsgFmt(SN_DESIGNER_SET_ITEMS_JUNTAS_FMT, [Length(Componentes), F.DfmNombre]))
      else
        // (con el porque, si lo hay: la siguiente tanda puede ir en una carga)
        Ret.AddPair('note', MsgFmt(SN_DESIGNER_SET_ITEMS_FMT, [Length(Componentes), F.DfmNombre]) +
          (if PorQueNo <> '' then MsgFmt(SF_DESIGNER_LOTE_DE_UNA_EN_UNA_FMT, [PorQueNo]) else ''));
      Result := Ret.ToJSON;
    finally
      Ret.Free;
    end;
  finally
    F.Doc.Free;
  end;
end;

// quita (ADelta < 0) o pone (ADelta > 0) espacios de sangria a una linea
function Resangra(const S: string; ADelta: Integer): string;
var
  K: Integer;
begin
  if (S = '') or (ADelta = 0) then
    Exit(S);
  if ADelta > 0 then
    Exit(StringOfChar(' ', ADelta) + S);
  K := 0;
  while (K < -ADelta) and (K < Length(S)) and (S[K + 1] = ' ') do
    Inc(K);
  Result := Copy(S, K + 1, MaxInt);
end;

{ Las lineas ADesde..AHasta de ALineas, llevadas de la sangria de su cabecera
  (ACabeceraDe, la linea de ALineas de la que cuelgan) a la de ACabeceraA (la
  del fichero en el que van): lo que el escritor del IDE o el form de antes
  dicen, con la sangria que el fichero TIENE. LA re-sangria de un bloque por su
  cabecera; estaba escrita tres veces (la mezcla con el escritor, el valor de
  antes, los cambios en otros: K12 del paisaje de la 1.32.0). set parent= no
  pasa por aqui: lleva el bloque a la sangria de su NIVEL, a proposito.
  Un fichero sangrado con TABULADORES (el IDE nunca los escribe: los quita al
  guardar) recibe espacios de mas o de menos - LeadingWhite cuenta el
  tabulador como uno y Resangra solo quita espacios. Medido el 7-dic-2026: un
  set en un panel con dos tabs dejo sus lineas a 3 espacios; el form carga
  igual (el parser no mira la sangria). Si se arregla, es aqui. }
function Resangradas(const ALineas: TArray<string>; ADesde, AHasta: Integer;
  const ACabeceraDe, ACabeceraA: string): TArray<string>;
begin
  var Delta := Length(LeadingWhite(ACabeceraA)) - Length(LeadingWhite(ACabeceraDe));
  Result := [];
  for var K := ADesde to AHasta do
    Result := Result + [Resangra(ALineas[K], Delta)];
end;

{ Si AObj nombra a ANombre en una COLECCION suya (el elemento de una rejilla, Control = B1): en sus lineas, no en las
  de sus hijos. Por EL lector de una referencia (ReferenciaDeLinea) }
function LoGuardaEnSuColeccion(ADoc: TStyleDoc; AObj: TStyleObj; const ANombre: string): Boolean;
begin
  Result := False;
  var Form := LineasDeForm(ADoc.Lines);
  var REvento := RegexDeLineaDeEvento;
  var Uno := TStringList.Create;
  try
    Uno.Add(ANombre);
    for var I := AObj.StartLine to AObj.EndLine - 2 do
    begin
      var Nom: string;
      if (Form[I].Coleccion > 0) and ReferenciaDeLinea(REvento, ADoc, Form, I, Uno, nil, Nom) and
         (ObjetoEnLinea(ADoc.Root, I + 1) = AObj) then
        Exit(True);
    end;
  finally
    Uno.Free;
  end;
end;

function MueveComponente(const APath, AComponente, AParent: string): string;
var
  F: TFormEnEdicion;
  Obj, Padre, Viejo: TStyleObj;
  Bloque, Lineas: TArray<string>;
  Delta, I, Ini, Fin, Largo, Dest, Tab, TIni, TFin: Integer;
  ClsId, NomObj, NomViejo, NomPadre, NotaOrden: string;
  ConTab: Boolean;
  Ret: TJSONObject;
  Antes, AntesPas: TArray<Byte>;
begin
  // los bytes que se juzgan (el juez del orden, abajo), leidos con el cerrojo
  Result := AbreFormParaJuzgar(APath, False, True, F, Antes, AntesPas);
  if Result <> '' then
    Exit;
  try
    Result := BuscaElQueSeToca(F, AComponente, Obj);
    if Result <> '' then
      Exit;
    Result := QueNoSeToca(F, Obj);
    if Result <> '' then
      Exit;
    // un padre heredado sin bloque recibe el suyo, como en el IDE (A16-G1);
    // reescribir el form en memoria libera lo leido: el que se mueve, otra vez
    var NomMovido := NombreDe(Obj);
    var NotaHeredado: string;
    Result := BuscaOPonHeredado(F, AParent, Padre, NotaHeredado);
    if Result <> '' then
      Exit;
    if NotaHeredado <> '' then
      Obj := ObjetoPorNombre(F.Doc, NomMovido);
    if EsDescendiente(Padre, Obj) then
      Exit(MsgFmt(SR_DESIGNER_PADRE_CICLO_FMT, [NombreDe(Obj), NombreDe(Padre)]));
    if Padre = Obj.Parent then
      Exit(MsgFmt(SN_DESIGNER_YA_ESTA_FMT, [NombreDe(Obj), NombreDe(Padre)]));
    var IdMovido := '';
    if not F.Tabla.ClaseDeNombre(Obj.ClassName_, IdMovido) then
      IdMovido := '';
    // uno no visual va donde vive segun su clase, y lo dice ella ya movido, abajo (NoViveAhi)
    var NoVisual := (IdMovido <> '') and not F.Tabla.Desciende(IdMovido, IdDelControl(F.EsFmx));
    Result := (if NoVisual then DentroDeUnFrame(Padre) else PadreQueNoVale(F, Padre, True, IdMovido));
    if Result <> '' then
      Exit;
    Viejo := Obj.Parent;
    Ini := Obj.StartLine - 1;
    Fin := Obj.EndLine - 1;
    Largo := Fin - Ini + 1;
    // el bloque entero, con sus hijos, a la sangria de su nuevo nivel, desde la
    // que TIENE (la de su cabecera), no desde la de su nivel: un bloque sangrado
    // a mano fuera de su nivel (un form heredado aplanado con delphi_edit) se
    // quedaba como estaba - a 18 espacios en un padre de nivel 1, donde el IDE
    // lo escribe a 4 (informe de campo del 3-dic-2026, reproducido)
    Delta := Length(SangriaDeNivel(Padre.Depth + 1)) - Length(LeadingWhite(F.Doc.Lines[Ini]));
    Bloque := Copy(F.Doc.Lines, Ini, Largo);
    for I := 0 to High(Bloque) do
      Bloque[I] := Resangra(Bloque[I], Delta);
    // la cabecera SIN su [n]: es la posicion entre los hijos del ancestro del
    // padre VIEJO, y TReader la aplica igual en el nuevo - un 'ButtonX: TButton
    // [0]' llevado a otro padre quedaba el primero de sus hermanos nuevos. El
    // sitio lo decide el juez del orden, abajo (revisor de version de la
    // 1.18.0, medido)
    var ClaveC, NomC, ClaseC, RestoC: string;
    if LineaDeObjeto(Bloque[0], ClaveC, NomC, ClaseC, RestoC) and RestoC.TrimLeft.StartsWith('[') and
       (RestoC.IndexOf(']') >= 0) then
      Bloque[0] := LineaDeObjetoCon(Bloque[0], ClaveC, NomC, ClaseC, Copy(RestoC, RestoC.IndexOf(']') + 2, MaxInt));
    // y el TabOrder en el padre nuevo: el ultimo de su tabulador, el que diga
    // el juez (abajo, que le pregunta SIN esta linea); el propio, si no
    // contesta o si su escritor no lo escribe
    Tab := 0;
    ConTab := (ClaseDeJuez(F, Obj, ClsId) = '') and Publica(F.Tabla, ClsId, 'TabOrder');
    if ConTab then
    begin
      Tab := SiguienteTabOrder(F.Doc, Padre);
      if not F.Doc.PropLines(Obj, 'TabOrder', TIni, TFin) then
        Insert(LineasDePropiedad(SangriaDeNivel(Padre.Depth + 2), 'TabOrder', [IntToStr(Tab)]),
          Bloque, 1);
    end;
    Dest := Padre.EndLine - 1;
    Lineas := ConBloqueMovido(F.Doc.Lines, Bloque, Ini, Largo, Dest);
    // los nombres ANTES de guardar: Guarda relee el arbol y estos objetos se van
    NomObj := NombreDe(Obj);
    NomViejo := NombreDe(Viejo);
    NomPadre := NombreDe(Padre);
    var ClaseMovida := Obj.ClassName_;
    // el suyo, en cada linea TabOrder que tenga (PonSuTabOrder: B5 de la 1.35)
    if ConTab then
      PonSuTabOrder(F, Lineas, NomObj, Tab);
    // donde lo deja el IDE entre sus hermanos nuevos, no siempre el ultimo
    // (3.11: el juez del orden)
    var TabDelIde: Integer;
    Lineas := DondeLoDejaElIde(F, Lineas, NomObj, NomPadre, Dest, Length(Bloque), ConTab, NotaOrden, TabDelIde, '', '',
      NomViejo);
    // en ese padre no puede ir: la pregunta del insert, por la otra puerta. Un TButton llevado a un
    // TCategoryPanelGroup se escribia, contestaba ok y el form dejaba de cargar; llevado a una rejilla fija y
    // llena, quedaba fuera de su coleccion (rev8 de la 1.38, medido). F es aun el form de antes de moverlo
    Result := NoCargaConEl(F, F.SaltoDelOrden, F.Doc.TextoDe(F.Doc.Lines), '', ClaseMovida, NomPadre);
    if Result <> '' then
      Exit;
    if NoVisual then
    begin
      var J := PropiedadesComoLasEscribeElIde(F.Dfm, F.Doc.TextoDe(Lineas), F.Doc.Encoding, NomObj, F.JuzgandoDesde, nil);
      F.LeidoPorElJuez := F.LeidoPorElJuez + J.Leidos;
      var LaConocio := (J.Fallo = '') and (Length(J.Orden) > 0);
      for var S in J.Sustituidas do
        LaConocio := LaConocio and not MismoIdentificador(S, ClaseMovida);
      if LaConocio then
      begin
        var Dicho := Default(TDelSoltado);
        Dicho.ViveDentro := J.ViveDentro;
        Dicho.SuPadre := J.SuPadre;
        Result := NoViveAhi(ClaseMovida, NomPadre, NombreDe(F.Doc.Root), Dicho);
      end
      // sin su juez, la regla de siempre: a un contenedor de controles se mueve, con la nota del orden (revisor de la
      // 1.39: se negaba lo que antes se movia); a otro sitio no se sabe
      else if PadreQueNoVale(F, ObjetoPorNombre(F.Doc, NomPadre), True, IdMovido) <> '' then
        Result := MsgFmt(SR_DESIGNER_NO_VISUAL_SIN_JUEZ_FMT, [ClaseMovida, MsgText(SF_DESIGNER_MOVER_A_MANO),
          (if J.Fallo <> '' then J.Fallo else MsgText(SF_DESIGNER_IDE_SIN_ORDEN))]);
      if Result <> '' then
        Exit;
    end;
    // ...ni SIN juez, si el padre del que sale lo guarda en una coleccion suya: sacarlo de ella lo hace el cargador del
    // IDE al soltarlo en el otro. Se movia por el texto con una nota: quedaba en los dos padres, el IDE lo guardaba
    // dos veces y lo guardado ya no se leia (segunda pasada de revisores de la 1.38, medido: un TTimer escrito a mano
    // dentro de un panel, y el juez del orden no contesta)
    // (en FMX no: alli el elemento se queda en la coleccion del viejo con juez y sin el, y el form carga bien)
    if not F.EsFmx and (F.SinJuezDelOrden <> '') and LoGuardaEnSuColeccion(F.Doc, Viejo, NomObj) then
      Exit(MsgFmt(SR_DESIGNER_SIGUE_EN_SU_PADRE_FMT, [NomObj, NomViejo, F.SinJuezDelOrden]));
    if ConTab and (TabDelIde >= 0) then
    begin
      Tab := TabDelIde;
      PonSuTabOrder(F, Lineas, NomObj, Tab);
    end;
    // ...y lo que soltarlo en su padre nuevo hizo en OTROS componentes, como en el
    // IDE: un TTabItem llevado a otro TTabControl pasa a ser su pestana activa
    // (1.31), y lo que deja en su padre viejo se realinea (1.32). CON: el juez del
    // orden, que lo suelta; SIN: el form de ANTES de moverlo (F aun lo es: SetLines
    // va en EscribeLoJuzgado), otro juez que LoQueHizoEnOtros pide solo si hay algo
    // que contar. Y en EL MISMO: su tamano en el padre nuevo, sus Explicit* y su
    // DesignSize, del mismo juicio. Se excluia, y un alClient movido a un panel mayor
    // quedaba con el tamano del viejo y su hijo mayor que el (Z3a#6 de la 1.35, medido:
    // 198x98 con un hijo de 396x296; el IDE escribe 398x298)
    var EnOtros, QuitadasEnOtros: TArray<string>;
    Lineas := LoQueHizoEnOtros(F, Lineas, F.EscritoDelSoltado,
      SinSoltarlo(F.Dfm, F.Doc.TextoDe(F.Doc.Lines), F.Doc.Encoding, '', F.JuzgandoDesde), [], EnOtros, QuitadasEnOtros);
    // ...lo del MISMO, aparte: othersWritten dice OTROS (DSGN-207), y lo suyo lo recalcula la carga
    // en el padre nuevo (loadWritten / loadRemoved, DSGN-270; L1 del revisor de correccion de la
    // 1.35). Cada entrada es "Nombre: linea" (LoQueHizoEnOtros)
    var DelMovido, QuitadasDelMovido, Otras, QuitadasOtras: TArray<string>;
    for var E in EnOtros do
      if SameText(Copy(E, 1, Length(NomObj) + 2), NomObj + ': ') then
        DelMovido := DelMovido + [E]
      else
        Otras := Otras + [E];
    for var E in QuitadasEnOtros do
      if SameText(Copy(E, 1, Length(NomObj) + 2), NomObj + ': ') then
        QuitadasDelMovido := QuitadasDelMovido + [E]
      else
        QuitadasOtras := QuitadasOtras + [E];
    // con el cerrojo: el form es el que se juzgo
    Result := EscribeLoJuzgado(F, Antes, AntesPas, F.Doc.TextoDe(Lineas), '',
      function: string
      begin
        F.Doc.SetLines(Lineas);
        Result := F.Doc.Guarda; // solo si el parser del IDE lee el resultado (9.B)
      end);
    if Result <> '' then
      Exit;
    Ret := TJSONObject.Create;
    try
      Ret.AddPair('moved', NomObj);
      Ret.AddPair('from', NomViejo);
      Ret.AddPair('to', NomPadre);
      Ret.AddPair('file', F.DfmNombre);
      // donde queda DE VERDAD: el arbol releido al escribir (Guarda). Dest era el sitio de antes
      // del juez del orden y de lo que hizo en otros, que mueven y anaden lineas (M1 del revisor
      // de correccion de la 1.35, medido: 29/53 en un fichero de 47 lineas)
      var Movido := ObjetoPorNombre(F.Doc, NomObj);
      if Movido <> nil then
      begin
        Ret.AddPair('line', TJSONNumber.Create(Movido.StartLine));
        Ret.AddPair('endLine', TJSONNumber.Create(Movido.EndLine));
      end;
      if ConTab then
        Ret.AddPair('tabOrder', TJSONNumber.Create(Tab));
      if NotaOrden <> '' then
        Ret.AddPair('orderNote', NotaOrden);
      if NotaHeredado <> '' then
        Ret.AddPair('inheritedNote', NotaHeredado);
      PonEnOtros(Ret, Otras, QuitadasOtras);
      PonLista(Ret, 'loadWritten', DelMovido);
      PonLista(Ret, 'loadRemoved', QuitadasDelMovido);
      if (Length(DelMovido) > 0) or (Length(QuitadasDelMovido) > 0) then
        Ret.AddPair('loadNote', MsgFmt(SN_DESIGNER_MOVIDO_CARGA_FMT, [NomObj]));
      PonAvisosDespues(Ret, F, F.Doc.TextoDe(F.Doc.Lines));
      Result := Ret.ToJSON;
    finally
      Ret.Free;
    end;
  finally
    F.Doc.Free;
  end;
end;

function RenombraComponente(const APath, AComponente, ANuevo: string): string;
var
  F: TFormEnEdicion;
  Obj: TStyleObj;
  Nuevo, Viejo, Dfm, Pas: string;
  Imp: TImpacto;
  U: TUnidadPas;
  Lista: TArray<string>;
  LineaCampo, Linea: Integer;
  Ret: TJSONObject;
  Antes, AntesPas: TArray<Byte>;
begin
  // la tabla tambien: que lineas del form son referencias (JuezDeReferencias).
  // El nombre libre (los heredados los dice el motor) se juzga FUERA del
  // cerrojo, que solo se coge para leer y para escribir (V173c de la 1.23.1)
  Result := AbreFormParaJuzgar(APath, True, True, F, Antes, AntesPas);
  if Result <> '' then
    Exit;
  try
    Result := BuscaElQueSeToca(F, AComponente, Obj);
    if Result <> '' then
      Exit;
    // la raiz se renombra ENTERA - su clase, su variable y sus usos, en el
    // codigo, en otros forms y en los proyectos - por EL motor del rename
    // (Lsp.Rename.RenombraRaiz, 1.34; era DSGN-085). Escribe por su
    // changeset; el form de aqui solo se ha leido
    // El nombre, como el de un componente (T7 del cierre de la 1.34): EL lector de
    // un nombre dado como valor ('Ajeno2' entre comillas era RENAME-013) y EL juez
    // de su codificacion en este form (DSGN-111)
    if Obj = F.Doc.Root then
    begin
      var Limpio := NombreDeValor(ANuevo);
      Result := NombreQueLaCodificacionNoLleva(F, Limpio);
      if Result <> '' then
        Exit;
      Exit(RespuestaDeRename(RenombraRaiz(UnidadDeDesigner(APath), Limpio, True)));
    end;
    Result := QueNoSeToca(F, Obj);
    if Result <> '' then
      Exit;
    Viejo := Obj.ObjName;
    U := LeeFuentePascal(F.PasTexto);
    try
      Result := NombreQueNoVale(F, U.Clase(ClaseEnSuUnidad(F.Dfm, F.Doc.Root.ClassName_)), ANuevo, Obj, Nuevo);
    finally
      U.Free;
    end;
    if Result <> '' then
      Exit;
    if Nuevo = Viejo then
      Exit(MsgFmt(SN_DESIGNER_YA_SE_LLAMA_FMT, [Viejo]));
    // donde va su texto si sigue al nombre lo dice la tabla, si ya esta (no
    // se espera: renombrar no la necesita); sin ella, como el TControl del IDE
    var Id: string;
    if not F.Tabla.ClaseDeNombre(Obj.ClassName_, Id) then
      Id := '';
    Result := PlanDeRenombre(F.Doc, Obj, Nuevo, F.PasTexto, F.PasNombre,
      PropiedadesDeTexto(F.Tabla, F.EsFmx, Id), Imp, Dfm, Pas, JuezDeReferencias(F), F.Tabla);
    if Result <> '' then
      Exit;
    Linea := Obj.StartLine;
    // con el cerrojo: el form y la unidad son los que se juzgaron
    Result := EscribeLoJuzgado(F, Antes, AntesPas, Dfm, Pas,
      function: string
      begin
        Result := EscribeFormYUnidad(F, Dfm, Pas, Pas <> F.PasTexto);
      end);
    if Result <> '' then
      Exit;
    LineaCampo := 0;
    for var C in Imp.Campos do
      if MismoIdentificador(C.Nombre, Viejo) then
        LineaCampo := C.Ini + 1;
    Ret := TJSONObject.Create;
    try
      Ret.AddPair('renamed', Viejo);
      Ret.AddPair('to', Nuevo);
      Ret.AddPair('file', F.DfmNombre);
      Ret.AddPair('line', TJSONNumber.Create(Linea));
      if LineaCampo > 0 then
        Ret.AddPair('fieldAt', Donde(F.PasNombre, LineaCampo))
      else
        Ret.AddPair('fieldNote', MsgFmt(SF_DESIGNER_SIN_CAMPO_FMT, [Viejo, F.PasNombre]));
      Lista := [];
      for var I in Imp.Referencias do
        Lista := Lista + [Donde(F.DfmNombre, I + 1)];
      PonLista(Ret, 'referencesRenamed', Lista);
      if Imp.TextoQueSigue <> '' then
        Ret.AddPair('textFollowed', Imp.TextoQueSigue + ' (' + Donde(F.DfmNombre, Imp.LineaTexto) + ')');
      // los manejadores que el IDE nombro por el, con el nombre nuevo; los que
      // llevan el viejo y no eran suyos se quedan
      Lista := [];
      for var Mt in Imp.Metodos do
        if Mt.Nuevo <> '' then
          Lista := Lista + [Mt.Nombre + ' -> ' + Mt.Nuevo + ' (' + Donde(F.PasNombre, Mt.Linea) + ')'];
      PonLista(Ret, 'methodsRenamed', Lista);
      Lista := [];
      for var Mt in Imp.Metodos do
        if Mt.PorNombre and (Mt.Nuevo = '') then
          Lista := Lista + [Mt.Nombre + ' (' + Donde(F.PasNombre, Mt.Linea) + ')'];
      PonLista(Ret, 'methodsWithOldName', Lista);
      PonLista(Ret, 'usesInCode', Imp.Usos);
      // lo que el lint dice del form escrito, como todo escritor (B1 de la 1.35: era el unico sin el)
      PonAvisosDespues(Ret, F, Dfm);
      Ret.AddPair('note', MsgText(SN_DESIGNER_RENAME_NOTE));
      Result := Ret.ToJSON;
    finally
      Ret.Free;
    end;
  finally
    F.Doc.Free;
  end;
end;

{ ---- aplanar una form heredada (P5 de la 1.32.0) ---- }

type
  { Una linea de la cadena que el escritor del IDE no da (su cargador no la pudo
    aplicar: un evento, una referencia de otro modulo) y el aplanado lleva al form
    plano: la del fichero mas bajo de la cadena que la tiene }
  TLlevadaAlPlano = record
    Ruta, Prop, Valor: string; // Ruta '' = la raiz
    Lineas: TArray<string>;
    Cabecera: string;          // la linea de su objeto en su fichero (su sangria)
  end;

{ La form heredada APath, aplanada: su form sin ancestro y su clase descendiendo de
  la base de la form mas alta de su cadena. Los jueces de siempre: la cadena la da
  EL motor (Lsp.Herencia); el form lo escribe el escritor del IDE cargado con toda
  ella (plano: TWriter sin ancestro, todo object, lo efectivo); lo que ese escritor
  no da (su cargador no aplica los eventos: alli no hay codigo) lo coloca el
  servidor en el orden de SU escritor (ORDER= de cada componente) y por la regla de
  siempre (LaConservaDelFichero); la clase declara los componentes que heredaba,
  con sus unidades en el uses (PonEnElUses, el de insert), y el lector del IDE
  carga el resultado antes de escribirlo. Un manejador que solo declara una clase
  que se quita se perderia: se niega diciendo cual (lo demas que esas clases
  declaran va en la respuesta: lo juzgara el compilador). Un informe de campo del
  3-dic-2026: un agente lo hizo a mano. }
function AplanaForm(const APath: string): string;
var
  F: TFormEnEdicion;
  Antes, AntesPas: TArray<Byte>;
  UPas: TUnidadPas;
  Cls: TTipoPas;
  Cadena: TCadenaPorElMotor;
  Docs: TObjectList<TStyleDoc>;
  Forms, Unidades, Campos, Perdidos, NoLlevados, Faltan, Pendientes: TArray<string>;
  DeLaCadena: TArray<string>; // las identidades de las clases de los campos nuevos (W12)
  Quitadas: TArray<TTipoPas>;
  Llevadas: TArray<TLlevadaAlPlano>;
  R: TRespuestaRender;
  NoA: TNoAplicadoPorElJuez;
  DocE: TStyleDoc;
  Fichero, Ext, NuevoAncestro, Texto, PasNuevo, Sangria: string;
  Linea, Salto, Detras: Integer;
  AH: TInsertado;

  // la clase de AClases que declara la rutina ANombre; '' si ninguna
  function QuienDeclara(const ANombre: string; const AClases: TArray<TTipoPas>): string;
  begin
    for var T in AClases do
      for var Rt in T.Rutinas do
        if MismoIdentificador(Rt.Nombre, ANombre) then
          Exit(T.Nombre);
    Result := '';
  end;

  // lo que el escritor no da de ADoc (un form de la cadena, AFichero), por la regla
  // de siempre: lo de un fichero mas bajo pisa lo de uno mas alto, y uno que alli
  // tiene un valor que el escritor SI da (otro, o nil) quita el de arriba
  procedure Apunta(ADoc: TStyleDoc; const AFichero: string);

    procedure Recorre(O: TStyleObj);
    var
      De, A: Integer;
      Hay: Boolean;
    begin
      var Ruta := (if O = ADoc.Root then '' else O.Ruta);
      if (O = ADoc.Root) or (O.ObjName <> '') then
        for var Rg in ADoc.Propiedades(O, De, A) do
        begin
          var Valor := ADoc.ValorDe(O, Rg.Prop, Hay);
          var Ix := -1;
          for var I := 0 to High(Llevadas) do
            if SameText(Llevadas[I].Ruta, Ruta) and SameText(Llevadas[I].Prop, Rg.Prop) then
              Ix := I;
          if LaConservaDelFichero(NoA, AFichero, O.ObjName, Rg.Prop, Valor,
             Copy(ADoc.Lines, Rg.Ini, Rg.Fin - Rg.Ini + 1)) then
          begin
            var Ll := Default(TLlevadaAlPlano);
            Ll.Ruta := Ruta;
            Ll.Prop := Rg.Prop;
            Ll.Valor := Valor;
            Ll.Lineas := Copy(ADoc.Lines, Rg.Ini, Rg.Fin - Rg.Ini + 1);
            Ll.Cabecera := ADoc.Lines[O.StartLine - 1];
            if Ix >= 0 then
              Llevadas[Ix] := Ll
            else
              Llevadas := Llevadas + [Ll];
          end
          else if Ix >= 0 then
            Delete(Llevadas, Ix, 1);
        end;
      for var K in O.Children do
        Recorre(K);
    end;

  begin
    if ADoc.Root <> nil then
      Recorre(ADoc.Root);
  end;

  // por que el juicio AR no vale para escribir ('' si vale): el de la cadena y el del form
  // plano con su unidad nueva, la MISMA regla (el segundo miraba menos: C9 del revisor de
  // la 1.32.0)
  function MotivoDelJuicio(const AR: TRespuestaRender): string;
  begin
    Result := '';
    if AR.Fallo <> '' then
      Result := MsgCuerpo(AR.Fallo)
    else if AR.Error <> '' then
      Result := AR.Error
    else if Length(AR.SinLeer) > 0 then
      Result := MsgFmt(SF_DESIGNER_IDE_SIN_ANCESTRO_FMT, [string.Join(', ', AR.SinLeer)])
    else if Length(AR.Sustituidas) > 0 then
      Result := MsgFmt(SF_DESIGNER_IDE_SUSTITUIDA_FMT, [string.Join(', ', AR.Sustituidas)])
    else if AR.Parada.Texto <> '' then
      Result := TextoDeIgnorada(AR.Parada)
    else if Length(AR.Escrito) = 0 then
      Result := MsgText(SF_DESIGNER_IDE_NO_LO_ESCRIBE);
    for var Ig in AR.Ignoradas do
      if (Result = '') and (Ig.Componente = '') then
        Result := MsgFmt(SF_DESIGNER_IDE_SALTO_SIN_DUENO_FMT, [Ig.Texto]);
  end;

  // los componentes del form plano sin campo en la clase, con la unidad de su clase
  function Declara(O: TStyleObj): string;
  begin
    Result := '';
    for var K in O.Children do
    begin
      if K.ObjName <> '' then
      begin
        var Tiene := False;
        for var C in Cls.Campos do
          if MismoIdentificador(C.Nombre, K.ObjName) then
            Tiene := True;
        if not Tiene then
        begin
          // por los de insert: la linea y las unidades de su clase (C3 del revisor)
          Campos := Campos + [LineaDeCampo(K.ObjName, K.ClassName_)];
          var DeSuClase: TArray<string>;
          if not UnidadesDeLaClase(F, K.ClassName_, DeSuClase) then
            Exit(MsgFmt(SR_DESIGNER_APLANA_CLASE_FMT, [K.ClassName_, NombreDe(K)]));
          Unidades := Unidades + DeSuClase;
          var IdK: string;
          if F.Tabla.ClaseDeNombre(K.ClassName_, IdK) then
            DeLaCadena := DeLaCadena + [IdK];
        end;
      end;
      // lo de dentro de un frame en linea es del frame, no un campo del form
      if not K.EsFrameIncrustado then
      begin
        Result := Declara(K);
        if Result <> '' then
          Exit;
      end;
    end;
  end;

begin
  Result := AbreFormParaJuzgar(APath, True, True, F, Antes, AntesPas);
  if Result <> '' then
    Exit;
  UPas := nil;
  Cadena := nil;
  DocE := nil;
  Docs := TObjectList<TStyleDoc>.Create;
  try
    if not SameText(F.Doc.Root.Clave, 'inherited') then
      Exit(MsgFmt(SR_DESIGNER_APLANA_NO_HEREDA_FMT, [F.DfmNombre, F.Doc.Root.Clave]));
    UPas := LeeFuentePascal(F.PasTexto);
    Cls := UPas.Clase(ClaseEnSuUnidad(F.Dfm, F.Doc.Root.ClassName_));
    if (Cls = nil) or (Cls.AncestroLinea < 0) or (Cls.AncestroAridad > 0) then
      Exit(MsgFmt(SR_DESIGNER_APLANA_CABECERA_FMT, [F.Doc.Root.ClassName_, F.PasNombre]));
    // la cadena, por EL motor (Lsp.Herencia), hasta la form mas alta - la que no
    // hereda -: las clases que se quitan y los forms que se leen (los de abajo pisan)
    Cadena := CadenaPara(F.Pas);
    if Cadena = nil then
      Exit(MsgFmt(SR_DESIGNER_APLANA_SIN_MOTOR_FMT, [F.Doc.Root.ClassName_, F.PasNombre]));
    Ext := ExtractFileExt(F.Dfm);
    Fichero := F.Pas;
    Linea := Cls.Linea;
    Salto := 0;
    NuevoAncestro := '';
    Quitadas := [];
    Forms := [];
    while Cadena.Siguiente(Fichero, Linea, Salto) do
    begin
      var T := Cadena.TipoEn(Fichero, Linea);
      if T = nil then
        Break;
      Quitadas := Quitadas + [T];
      // su form, el de su unidad, por EL nombrador de la pareja (DesignersDeUnidad): el
      // primero del marco de este que exista y se pueda leer
      var FormA := '';
      for var D in DesignersDeUnidad(Fichero) do
        if (FormA = '') and SameText(ExtractFileExt(D), Ext) and ExisteYSeLee(D) then
          FormA := D;
      if FormA = '' then
        Continue; // una clase sin form en medio: solo codigo
      var DocA := TStyleDoc.LeeONil(FormA);
      if (DocA = nil) or (DocA.Root = nil) or not MismoIdentificador(DocA.Root.ClassName_, T.Nombre) then
      begin
        DocA.Free;
        Continue;
      end;
      Docs.Insert(0, DocA);
      Forms := [FormA] + Forms;
      if SameText(DocA.Root.Clave, 'object') then
      begin
        NuevoAncestro := T.Ancestro;
        Break;
      end;
    end;
    if NuevoAncestro = '' then
      Exit(MsgFmt(SR_DESIGNER_APLANA_SIN_CADENA_FMT, [F.Doc.Root.ClassName_]));
    // la unidad de la base nueva: la de la tabla o, una del usuario, la que dice el motor
    var IdAnc: string;
    Unidades := [];
    DeLaCadena := [];
    if F.Tabla.ClaseDeNombreEscrito(NuevoAncestro, IdAnc) and EsIdDeTipo(IdAnc) then
      Unidades := [F.Tabla.UnidadDe(IdAnc)]
    else if Cadena.Siguiente(Fichero, Linea, Salto) then
      Unidades := [TPath.GetFileNameWithoutExtension(Fichero)];
    // EL juez: el form cargado con su cadena y escrito por el escritor del IDE (plano),
    // con el orden de cada componente
    R := JuicioDeLaCarga(F.Dfm, F.Doc.TextoDe(F.Doc.Lines), F.Doc.Encoding, '', '', F.JuzgandoDesde, '', True);
    if SinTiempoDelCliente(R.Fallo) then
      Exit(R.Fallo);
    var Motivo := MotivoDelJuicio(R);
    if Motivo <> '' then
      Exit(MsgFmt(SR_DESIGNER_APLANA_SIN_JUEZ_FMT, [F.DfmNombre, Motivo]));
    // ...que leyo los forms de la cadena que dice el motor, no otros
    for var FA in Forms do
    begin
      var Leido := False;
      for var L in R.Leidos do
        if SameFileName(L.Ruta, FA) then
          Leido := True;
      if not Leido then
        Exit(MsgFmt(SR_DESIGNER_APLANA_OTRA_CADENA_FMT, [F.DfmNombre, FA]));
    end;
    F.LeidoPorElJuez := F.LeidoPorElJuez + R.Leidos;
    // el form plano: la raiz por su compositor, con su nombre y su clase
    DocE := TStyleDoc.DeTexto(string.Join(#13#10, R.Escrito));
    if DocE.Root = nil then
      Exit(MsgFmt(SR_DESIGNER_APLANA_SIN_JUEZ_FMT, [F.DfmNombre, MsgText(SF_DESIGNER_IDE_NO_LO_ESCRIBE)]));
    var LE := Copy(DocE.Lines);
    LE[DocE.Root.StartLine - 1] := LineaDeObjetoCon(LE[DocE.Root.StartLine - 1], 'object', F.Doc.Root.ObjName,
      F.Doc.Root.ClassName_, '');
    DocE.SetLines(LE);
    DocE.Reparsea;
    // lo que el escritor no da, de toda la cadena (de arriba abajo: los de abajo pisan)
    NoA := NoAplicadoPor(R);
    Llevadas := [];
    for var I := 0 to Docs.Count - 1 do
      Apunta(Docs[I], Forms[I]);
    Apunta(F.Doc, F.Dfm);
    var LlevadasDelEscritor := Length(Llevadas);
    // ...y el sitio de la raiz, el de la cadena (el fichero mas bajo que lo dice): el
    // ayudante la carga OCULTA, y en FMX su Top no es el del IDE (medido para
    // LoQueHizoEnOtros, que por eso no la reescribe; B5 del revisor de la 1.32.0)
    for var Pr in ['Left', 'Top'] do
    begin
      var Dicho := False;
      for var I := -1 to Docs.Count - 1 do
      begin
        if Dicho then
          Break;
        var D := (if I < 0 then F.Doc else Docs[Docs.Count - 1 - I]);
        var I0, I1: Integer;
        if (D.Root = nil) or not D.PropLines(D.Root, Pr, I0, I1) then
          Continue;
        Dicho := True;
        var Ll := Default(TLlevadaAlPlano);
        Ll.Prop := Pr;
        Ll.Lineas := Copy(D.Lines, I0, I1 - I0 + 1);
        Ll.Cabecera := D.Lines[D.Root.StartLine - 1];
        var Ix := -1;
        for var J := 0 to High(Llevadas) do
          if (Llevadas[J].Ruta = '') and SameText(Llevadas[J].Prop, Pr) then
            Ix := J;
        if Ix >= 0 then
          Llevadas[Ix] := Ll
        else
          Llevadas := Llevadas + [Ll];
      end;
    end;
    // un manejador que solo declara una clase que se quita: se perderia
    Perdidos := [];
    for var Ll in Llevadas do
    begin
      var De := QuienDeclara(Ll.Valor, Quitadas);
      if (De <> '') and (QuienDeclara(Ll.Valor, [Cls]) = '') then
        Perdidos := Perdidos + [MsgFmt(SF_DESIGNER_APLANA_PERDIDO_FMT, [IfThen(Ll.Ruta = '', F.Doc.Root.ObjName,
          Ll.Ruta), Ll.Prop, Ll.Valor, De])];
    end;
    if Length(Perdidos) > 0 then
      Exit(MsgFmt(SR_DESIGNER_APLANA_MANEJADORES_FMT, [Cls.Nombre, string.Join(', ', Perdidos)]));
    // ...y cada una en su sitio del orden de SU escritor: detras de la ultima suya que el
    // escribe antes (las de DefineProperties, sin orden, van detras de las publicadas)
    Faltan := [];
    for var Ll in Llevadas do
    begin
      var O := (if Ll.Ruta = '' then DocE.Root else DocE.ObjetoDeNombre(Ll.Ruta));
      if O = nil then
      begin
        Faltan := Faltan + [Ll.Ruta + '.' + Ll.Prop];
        Continue;
      end;
      var Orden := OrdenDelEscritorDe(R, IfThen(Ll.Ruta = '', DocE.Root.ObjName, Ll.Ruta));
      var Mio := EnElOrden(Orden, Ll.Prop);
      var De, A: Integer;
      var Ya := -1;
      var YaFin := -1;
      var Destino := O.StartLine;
      for var Rg in DocE.Propiedades(O, De, A) do
      begin
        if SameText(Rg.Prop, Ll.Prop) then
        begin
          Ya := Rg.Ini;
          YaFin := Rg.Fin;
        end;
        if EnElOrden(Orden, Rg.Prop) <= Mio then
          Destino := Rg.Fin + 1;
      end;
      LE := Copy(DocE.Lines);
      // la que el escritor ya escribe es un bloque que dentro lleva lo que no aplico (el
      // evento de un item de una coleccion): la del fichero en su sitio (B3 del revisor
      // de la 1.32.0)
      if Ya >= 0 then
      begin
        Delete(LE, Ya, YaFin - Ya + 1);
        Destino := Ya;
      end;
      Insert(Resangradas(Ll.Lineas, 0, High(Ll.Lineas), Ll.Cabecera, LE[O.StartLine - 1]), LE, Destino);
      DocE.SetLines(LE);
      DocE.Reparsea;
    end;
    if Length(Faltan) > 0 then
      Exit(MsgFmt(SR_DESIGNER_APLANA_FALTA_FMT, [F.DfmNombre, string.Join(', ', Faltan)]));
    Texto := F.Doc.TextoDe(DocE.Lines);
    // la unidad: la base nueva en la cabecera, por donde la escribio el agente
    var PasLineas := SplitToLines(F.PasTexto);
    var LA := PasLineas[Cls.AncestroLinea];
    var Fin := Cls.AncestroColumna + Length(UltimoTrozo(Cls.Ancestro));
    var Ini := Fin - Length(Cls.Ancestro);
    if (Ini < 0) or not SameText(Copy(LA, Ini + 1, Length(Cls.Ancestro)), Cls.Ancestro) then
      Exit(MsgFmt(SR_DESIGNER_APLANA_CABECERA_FMT, [Cls.Nombre, F.PasNombre]));
    PasNuevo := CambiaLineasEnSuTexto(F.PasTexto, Cls.AncestroLinea, 1,
      [Copy(LA, 1, Ini) + NuevoAncestro + Copy(LA, Fin + 1, MaxInt)], SaltoDominante(F.PasTexto));
    // ...los campos de lo que heredaba (la cabecera no cambio de lineas: el sitio vale)
    Campos := [];
    Result := Declara(DocE.Root);
    if Result <> '' then
      Exit;
    if Length(Campos) > 0 then
    begin
      // con la sangria de los campos en la unidad; en la respuesta (fieldsAdded), sin ella
      SitioDelCampo(Cls, PasLineas, Detras, Sangria);
      var Sangrados: TArray<string> := [];
      for var C in Campos do
        Sangrados := Sangrados + [Sangria + C];
      PasNuevo := CambiaLineasEnSuTexto(PasNuevo, Detras + 1, 0, Sangrados, SaltoDominante(F.PasTexto));
    end;
    // ...y sus unidades, por EL compositor de las de un insert
    AH := Default(TInsertado);
    Result := PonEnElUses(F, PasNuevo, Unidades, AH, Pendientes);
    if Result <> '' then
      Exit(Result + MsgFmt(SF_DESIGNER_INSERT_TRAS_USES_FMT, [string.Join(', ', Pendientes)]));
    // ...y las de sus cadenas, que el IDE pone al guardar el form (W12 de la 1.35)
    for var IdC in DeLaCadena do
      ConLasUnidadesDeSuCadena(F, IdC, PasNuevo, AH);
    // lo demas que declaraban las clases que se quitan: no viaja (lo juzga el compilador);
    // y una rutina de la clase que es override de una suya: su virtual se va con ellas, y
    // el compilador la negara (B7 del revisor de la 1.32.0). La palabra, en la vista de
    // codigo de su declaracion (sin comentarios ni cadenas: Lsp.Pascal)
    var CodigoPas := SplitToLines(CodigoPascal(F.PasTexto));
    NoLlevados := [];
    for var T in Quitadas do
    begin
      for var C in T.Campos do
        if DocE.ObjetoDeNombre(C.Nombre) = nil then
          NoLlevados := NoLlevados + [T.Nombre + '.' + C.Nombre];
      for var Rt in T.Rutinas do
        if QuienDeclara(Rt.Nombre, [Cls]) = '' then
          NoLlevados := NoLlevados + [T.Nombre + '.' + Rt.Nombre]
        else
          for var Mia in Cls.Rutinas do
            if MismoIdentificador(Mia.Nombre, Rt.Nombre) and (Mia.LineaIni >= 0) and
               (Mia.LineaFin < Length(CodigoPas)) and
               TRegEx.IsMatch(string.Join(' ', Copy(CodigoPas, Mia.LineaIni, Mia.LineaFin - Mia.LineaIni + 1)),
                 '\boverride\b', [roIgnoreCase]) then
              NoLlevados := NoLlevados + [MsgFmt(SF_DESIGNER_APLANA_OVERRIDE_FMT, [T.Nombre, Rt.Nombre, Cls.Nombre])];
      for var Int in T.Interfaces do
      begin
        var Suya := False; // la clase que se aplana la nombra tambien en su lista
        for var Mia in Cls.Interfaces do
          Suya := Suya or MismoIdentificador(UltimoTrozo(Mia), UltimoTrozo(Int));
        if not Suya then
          NoLlevados := NoLlevados + [MsgFmt(SF_DESIGNER_APLANA_INTERFAZ_FMT, [T.Nombre, Int, Cls.Nombre])];
      end;
      for var Pr in T.Propiedades do
        NoLlevados := NoLlevados + [T.Nombre + '.' + Pr.Nombre];
    end;
    // el lector del IDE carga el form plano con su unidad nueva: sin eso, no se escribe
    var R2 := JuicioDeLaCarga(F.Dfm, Texto, F.Doc.Encoding, '', PasNuevo, F.JuzgandoDesde);
    if SinTiempoDelCliente(R2.Fallo) then
      Exit(R2.Fallo);
    Motivo := MotivoDelJuicio(R2);
    if Motivo <> '' then
      Exit(MsgFmt(SR_DESIGNER_APLANA_NO_CARGA_FMT, [F.DfmNombre, Motivo]));
    // ...y lo que leyo, que se vuelve a mirar antes de escribir (CambioDesdeQueSeJuzgo)
    F.LeidoPorElJuez := F.LeidoPorElJuez + R2.Leidos;
    Result := EscribeLoJuzgado(F, Antes, AntesPas, Texto, PasNuevo,
      function: string
      begin
        Result := EscribeFormYUnidad(F, Texto, PasNuevo, True);
      end);
    if Result <> '' then
      Exit;
    var Ret := TJSONObject.Create;
    try
      Ret.AddPair('flattened', F.Doc.Root.ObjName);
      Ret.AddPair('file', F.DfmNombre);
      Ret.AddPair('class', Cls.Nombre);
      Ret.AddPair('was', Cls.Ancestro);
      Ret.AddPair('now', NuevoAncestro);
      PonLista(Ret, 'fieldsAdded', Campos);
      if AH.UsesAnadida <> '' then
        Ret.AddPair('usesAdded', AH.UsesAnadida);
      if AH.UsesNota <> '' then
        Ret.AddPair('usesNote', AH.UsesNota);
      PonLista(Ret, 'notCarried', NoLlevados);
      PonAvisosDespues(Ret, F, Texto);
      Ret.AddPair('note', MsgFmt(SN_DESIGNER_APLANADO_FMT, [F.Doc.Root.ObjName, Cls.Ancestro, NuevoAncestro,
        F.PasNombre, LlevadasDelEscritor]) + IfThen(Length(NoLlevados) > 0, MsgText(SF_DESIGNER_APLANA_NO_LLEVADOS)));
      Result := Ret.ToJSON;
    finally
      Ret.Free;
    end;
  finally
    DocE.Free;
    Docs.Free;
    UPas.Free;
    Cadena.Free;
    F.Doc.Free;
  end;
end;

{ ---- el orden entre hermanos (3.11 de la 1.18.0) ---- }

{ Los nombres de los hijos de ANombre en un texto de form, en su orden (la
  raiz por su nombre tambien): lo que se compara con el juez. El parser de
  siempre (TStyleDoc.DeTexto), sobre la propuesta y sobre lo que escribio
  TWriter. }
{ LA clave de un hijo de APadre en las listas del juez del orden: su Name, o
  -sin nombre- '(unnamed <clase> #n)', n su numero entre los hermanos sin
  nombre de esa clase (SF_DESIGNER_SIN_NOMBRE_FMT; los parentesis no caben en
  un Name). Solo contaban los que tienen nombre, y un orden que el IDE no
  guarda respecto a uno sin nombre se escribia diciendo DSGN-142 (B3 rev6 de
  la 1.18.2). }
// EL compositor de la clave de un hijo sin nombre: la de ClaveDeHijo y la que
// HijosAlineados renumera en lo escrito por el IDE
function ClaveSinNombre(const AClase: string; N: Integer): string;
begin
  Result := MsgFmt(SF_DESIGNER_SIN_NOMBRE_FMT, [AClase, N]);
end;

// ...y su inversa: si un texto ES una de esas claves (y no un Name), leido de
// la MISMA plantilla que la compone: su prefijo hasta el primer %s y su cierre
function EsClaveSinNombre(const S: string): Boolean;
var
  Fmt, Pre: string;
begin
  Fmt := MsgText(SF_DESIGNER_SIN_NOMBRE_FMT);
  Pre := Copy(Fmt, 1, Pos('%s', Fmt) - 1);
  Result := (Pre <> '') and S.Trim.StartsWith(Pre) and S.Trim.EndsWith(Fmt[Length(Fmt)]);
end;

function ClaveDeHijo(APadre, AHijo: TStyleObj): string;
var
  N: Integer;
begin
  if AHijo.ObjName <> '' then
    Exit(AHijo.ObjName);
  N := 0;
  for var H in APadre.Children do
  begin
    if (H.ObjName = '') and MismoIdentificador(H.ClassName_, AHijo.ClassName_) then
      Inc(N);
    if H = AHijo then
      Break;
  end;
  Result := ClaveSinNombre(AHijo.ClassName_, N);
end;

{ Los hijos de ANomPadre en ATexto (ANuestro) y en AEscrito, lo que escribe el
  IDE (ASuyo), por su clave (ClaveDeHijo), con los SIN nombre emparejados por
  clase. El escritor escribe tambien los de un ANCESTRO, que se crean antes:
  si escribe mas sin nombre de una clase que el texto, los primeros son del
  ancestro y no estan en la form - fuera, como los heredados con nombre - y
  los demas se numeran desde ahi. Si escribe MENOS, los que faltan los saca el
  IDE de ese padre (un TTimer metido a mano en un TPanel lo escribe en la
  raiz): no son hermanos que juzgar y salen de las dos listas, como antes del
  B3. Contados cada uno por su lado se descuadraban: '(unnamed TTimer #2)',
  que no estaba en el fichero, un DSGN-136 falso y un DSGN-143 con la causa
  falsa (D3 y D4 del revisor de cierre de la 1.18.2, medidos). }
procedure HijosAlineados(const ATexto, AEscrito, ANomPadre: string; out ANuestro, ASuyo: TArray<string>);

  // el form o uno suyo, por EL lector (ObjetoDeNombre contesta tambien la
  // raiz: aqui, y en los dos de abajo, se miraba antes a mano; Fable, 1.22.2)
  function PadreEn(ADoc: TStyleDoc): TStyleObj;
  begin
    Result := ObjetoPorNombre(ADoc, ANomPadre);
  end;

  function SinNombre(P: TStyleObj; const AClase: string): Integer;
  begin
    Result := 0;
    if P <> nil then
      for var H in P.Children do
        if (H.ObjName = '') and MismoIdentificador(H.ClassName_, AClase) then
          Inc(Result);
  end;

var
  DocN, DocS: TStyleDoc;
  PN, PS: TStyleObj;
  Vistos: TDictionary<string, Integer>; // clase -> los sin nombre que el IDE lleva ya
begin
  ANuestro := [];
  ASuyo := [];
  DocN := TStyleDoc.DeTexto(ATexto);
  DocS := TStyleDoc.DeTexto(AEscrito);
  Vistos := TDictionary<string, Integer>.Create;
  try
    PN := PadreEn(DocN);
    PS := PadreEn(DocS);
    if PN <> nil then
      for var H in PN.Children do
        if (H.ObjName <> '') or (SinNombre(PS, H.ClassName_) >= SinNombre(PN, H.ClassName_)) then
          ANuestro := ANuestro + [ClaveDeHijo(PN, H)];
    if PS <> nil then
      for var H in PS.Children do
        if H.ObjName <> '' then
          ASuyo := ASuyo + [H.ObjName]
        else
        begin
          // los del ancestro van delante: De, cuantos son
          var De := SinNombre(PS, H.ClassName_) - SinNombre(PN, H.ClassName_);
          var N := 0;
          Vistos.TryGetValue(ClaveDeIdentificador(H.ClassName_), N);
          Inc(N);
          Vistos.AddOrSetValue(ClaveDeIdentificador(H.ClassName_), N);
          if (De >= 0) and (N > De) then
            ASuyo := ASuyo + [ClaveSinNombre(H.ClassName_, N - De)];
        end;
  finally
    Vistos.Free;
    DocS.Free;
    DocN.Free;
  end;
end;

{ Si S cambia de lado respecto a ANombre entre AAntes y ADespues (delante en uno, detras en el
  otro): uno que la orden le hace SALTAR. EL predicado de MismaPosicion y de los que cruzo un
  alineado colocado por su posicion (P1 del revisor del diff de la 1.32.0: eran dos copias) }
function CambiaDeLado(const S, ANombre: string; const AAntes, ADespues: TArray<string>): Boolean;
begin
  Result := (IndiceDeIdentificador(S, AAntes) < IndiceDeIdentificador(ANombre, AAntes)) <>
    (IndiceDeIdentificador(S, ADespues) < IndiceDeIdentificador(ANombre, ADespues));
end;

{ El juez guarda a ANombre donde lo pusimos. Con before=/after= (ARef, el
  hermano que nombra el agente): respecto a ARef queda del lado pedido, y
  respecto a CADA hermano que la orden le hace SALTAR (el que estaba delante y
  queda detras, o al reves) del mismo lado en lo escrito; los que no salta no
  son de esta llamada: un fichero que ya no estaba en el orden del IDE lo
  guardaria el IDE a su manera de todas formas (revisor 5 de la noche, M3:
  comparar con todos negaba en falso). Con index= (ARef vacio) la promesa es
  una POSICION: respecto a todos (revisor 6, A1: sin la referencia, un TLabel
  'detras de Button1' lo guardaba el IDE delante, y uno 'en la 2' en la 1).
  Que lo escrito los traiga a todos lo mira quien llama. }
function MismaPosicion(const ANombre, ARef: string; const AOriginal, ANuestro, ASuyo: TArray<string>): Boolean;
var
  PO, PN, PS: Integer;
begin
  // un Name, por EL juez de un identificador (Lsp.Pascal): dcc no distingue la
  // caja de una letra acentuada (E2004, medido el 7-nov-2026); aqui era
  // SameText (B-C4 de la 1.29)
  PO := IndiceDeIdentificador(ANombre, AOriginal);
  PN := IndiceDeIdentificador(ANombre, ANuestro);
  PS := IndiceDeIdentificador(ANombre, ASuyo);
  if (PO < 0) or (PN < 0) or (PS < 0) then
    Exit(False);
  for var S in ANuestro do
    if not MismoIdentificador(S, ANombre) then
    begin
      var Delante := IndiceDeIdentificador(S, ANuestro) < PN;
      if (ARef = '') or MismoIdentificador(S, ARef) or CambiaDeLado(S, ANombre, AOriginal, ANuestro) then
      begin
        var SS := IndiceDeIdentificador(S, ASuyo);
        if (SS < 0) or ((SS < PS) <> Delante) then
          Exit(False);
      end;
    end;
  Result := True;
end;

{ ALineas sin el bloque [AIni, AIni + ALargo) y con ABloque en ADest (un
  indice de ALineas ANTES de quitarlo, fuera del bloque); ADest sale donde
  quedo. EL movimiento de un bloque de form: el de set parent= y el de
  before=/after=/index= (revisor 4 de la noche, B4: estaba dos veces) }
function ConBloqueMovido(const ALineas, ABloque: TArray<string>; AIni, ALargo: Integer;
  var ADest: Integer): TArray<string>;
begin
  Result := Copy(ALineas);
  Delete(Result, AIni, ALargo);
  if ADest > AIni + ALargo - 1 then
    Dec(ADest, ALargo);
  Insert(ABloque, Result, ADest);
end;

{ EL JUEZ DEL ORDEN de los hijos de ANomPadre (3.11 de la 1.18.0): como los
  escribiria el IDE si cargara ATexto (ComoLoEscribeElIde), en ASuyo, y como
  van en ATexto, en ANuestro. '' si contesto por TODOS; si no, por que no se
  sabe, con ANomObj -el que se coloca- en el mensaje: un ancestro sin leer,
  una clase que el ayudante no cargo (el padre o un hermano: su sustituto no
  sabe donde lo dejaria el IDE) o un hijo que no escribio. Estaba dentro de
  set before=/after=/index=, que niega con eso; insert y set parent= dejan el
  componente donde lo dejaria el IDE, o el ultimo si no se sabe. ASoltado: el
  que se acaba de soltar, que el juez deja como el disenador (V72). AEscrito y
  ANoAplicado: el form como lo escribio y lo que no pudo aplicar al cargarlo (el
  CON de LoQueHizoEnOtros), si contesto. }
function JuezDelOrden(var F: TFormEnEdicion; const ATexto, ANomObj, ANomPadre: string;
  out ANuestro, ASuyo: TArray<string>; out AEscrito: string; out ANoAplicado: TNoAplicadoPorElJuez;
  const ASoltado: string = ''; const AUnidad: string = ''; const ASinSitio: string = ''): string;
begin
  ANuestro := [];
  ASuyo := [];
  AEscrito := '';
  ANoAplicado := Default(TNoAplicadoPorElJuez);
  // el juicio de ComoLoEscribeElIde, con lo que no aplico (K13 de la 1.32.0)
  var R := JuicioDeLaCarga(F.Dfm, ATexto, F.Doc.Encoding, ASoltado, AUnidad, F.JuzgandoDesde, '', False, ASinSitio);
  Result := R.Fallo;
  if EsFrameCiclico(R.Parada) then
    F.FrameCiclico := R.Parada.Texto;
  if Result <> '' then
    Exit;
  // lo que leyo, para mirarlo otra vez antes de escribir (B5 rev6)
  F.LeidoPorElJuez := F.LeidoPorElJuez + R.Leidos;
  // lo que escribio el IDE: de ahi sale tambien el TabOrder que le da
  AEscrito := string.Join(#13#10, R.Escrito);
  ANoAplicado := NoAplicadoPor(R);
  // ...y el Align cargado de cada control, para el orden a la vista (B4 del revisor)
  F.AlineadosCargados := R.Alineados;
  F.DijoAlineados := R.DijoAlineados;
  Result := OrdenDeLosHijos(R, ATexto, AEscrito, ANomObj, ANomPadre, ANuestro, ASuyo);
end;

{ ...lo que ese juicio dice de los hijos de ANomPadre: su orden en ATexto y en AEscrito (lo que
  escribio el IDE), o por que no se sabe. Aparte, para una tanda: un juicio, muchos padres (1.38) }
function OrdenDeLosHijos(const R: TRespuestaRender; const ATexto, AEscrito, ANomObj, ANomPadre: string;
  out ANuestro, ASuyo: TArray<string>): string;
var
  Sustituidas, Avisos, SinLeer, Faltan: TArray<string>;
  Doc: TStyleDoc;
  P: TStyleObj;
begin
  Result := '';
  ANuestro := [];
  ASuyo := [];
  Sustituidas := R.Sustituidas;
  Avisos := R.Avisos;
  SinLeer := R.SinLeer;
  // un ancestro que el ayudante no encontro (sin .pas que lo diga o sin
  // fichero en la carpeta): leyo el form SIN el y su orden no es el del IDE,
  // aunque ningun hermano escrito falte (revisor 6 del 3.11, A2: un [n]
  // propio se colocaba sobre la lista sin los heredados)
  if Length(SinLeer) > 0 then
    Exit(MsgFmt(SR_DESIGNER_ORDEN_INCOMPLETO_FMT, [ANomObj, string.Join(', ', SinLeer),
      (if Length(Avisos) > 0 then string.Join('; ', Avisos) else '-')]));
  // un hermano - o el PADRE (revisor 5, M2) - que el ayudante no pudo cargar
  // lo escribe su sustituto, no su clase: donde lo dejaria el IDE no se sabe
  Doc := TStyleDoc.DeTexto(ATexto);
  try
    P := ObjetoPorNombre(Doc, ANomPadre);
    if P <> nil then
      for var S in Sustituidas do
      begin
        if MismoIdentificador(P.ClassName_, S) then
          Exit(MsgFmt(SR_DESIGNER_ORDEN_SIN_CLASE_FMT, [ANomObj, P.ClassName_, ANomPadre]));
        for var H in P.Children do
          if MismoIdentificador(H.ClassName_, S) then
            Exit(MsgFmt(SR_DESIGNER_ORDEN_SIN_CLASE_FMT, [ANomObj, H.ClassName_, NombreDe(H)]));
      end;
  finally
    Doc.Free;
  end;
  HijosAlineados(ATexto, AEscrito, ANomPadre, ANuestro, ASuyo);
  // lo que el juez no escribio no lo cargo (un componente que el lector
  // salto; un ancestro sin leer ya lo dijo PARTIAL= arriba): juzgaria un
  // form a medias (revisor 5 de la noche, A2 y B6)
  Faltan := [];
  for var N in ANuestro do
    if IndiceDeIdentificador(N, ASuyo) < 0 then
      Faltan := Faltan + [N];
  if (Length(ANuestro) = 0) or (Length(Faltan) > 0) then
    Exit(MsgFmt(SR_DESIGNER_ORDEN_INCOMPLETO_FMT, [ANomObj,
      (if Length(Faltan) > 0 then string.Join(', ', Faltan) else ANomPadre),
      (if Length(Avisos) > 0 then string.Join('; ', Avisos) else '-')]));
end;

function NotaDelUltimo(const ANomObj, ANomPadre, AMotivo: string): string;
begin
  Result := MsgFmt(SN_DESIGNER_ULTIMO_SIN_JUEZ_FMT, [ANomObj, ANomPadre, AMotivo.Trim]);
end;

{ ALineas -un form con el bloque de ANomObj, [AIni, AIni + ALargo), como
  ULTIMO hijo de ANomPadre- con ese bloque donde lo deja el IDE entre sus
  hermanos: detras del que el juez escribe justo delante de el (JuezDelOrden;
  la VCL escribe los graficos antes que las ventanas, una form heredada
  coloca por su [n]...). AIni sale donde quedo. Si el juez no contesta, el
  bloque se queda el ultimo, como antes, y ANota lo dice: insert y set
  parent= no se niegan por eso. Era siempre el ultimo, y el IDE lo movia al
  guardar (3.11, el juez para dos llamadores mas). }
function DondeLoDejaElIde(var F: TFormEnEdicion; const ALineas: TArray<string>;
  const ANomObj, ANomPadre: string; var AIni: Integer; ALargo: Integer; ASinTabOrder: Boolean;
  out ANota: string; out ATabOrder: Integer; const AUnidad: string; const ASinSitio: string;
  const AVieneDe: string): TArray<string>;
var
  Nuestro, Suyo: TArray<string>;
  Doc: TStyleDoc;
  Escrito: string;
begin
  Result := ALineas;
  ANota := '';
  ATabOrder := -1;
  // con el motivo del juez: la nota afirmaba "el renderizador no cargo el form"
  // tambien cuando el juez nego otra cosa (DSGN-115...; revisor de version de
  // la 1.18.0)
  // con ASinTabOrder, sin su linea TabOrder: que el IDE le de la suya
  var Texto := F.Doc.TextoDe(ALineas);
  if ASinTabOrder then
    Texto := SinSuTabOrder(Texto, ANomObj);
  // ...y como el que se acaba de soltar: sin su linea, FMX no lo mete en el
  // tabulador de su padre al leerlo y su escritor no le daba ninguno (V72)
  F.EscritoDelSoltado := Default(TEscritoPorElJuez);
  F.SaltoDelOrden := Default(TIgnorada);
  F.SinJuezDelOrden := '';
  var NoAplicado: TNoAplicadoPorElJuez;
  var Motivo := JuezDelOrden(F, Texto, ANomObj, ANomPadre, Nuestro, Suyo, Escrito, NoAplicado,
    (if ASinTabOrder then ANomObj else ''), AUnidad, ASinSitio);
  // el juez lo leyo y su padre no lo escribio: uno que guarda a sus hijos en una coleccion (un TGridPanel, un
  // TStackPanel) solo se queda con el que se le SUELTA, y este no iba soltado (trae su TabOrder, o no tiene). Otra
  // vez, soltandolo: el ayudante se lo vuelve a dar a su padre (AdoptaLosNuevos; revisor de la 1.38)
  if (Motivo <> '') and not ASinTabOrder and (IndiceDeIdentificador(ANomObj, Nuestro) >= 0) and
     (IndiceDeIdentificador(ANomObj, Suyo) < 0) then
    Motivo := JuezDelOrden(F, Texto, ANomObj, ANomPadre, Nuestro, Suyo, Escrito, NoAplicado, ANomObj, AUnidad, ASinSitio);
  // ...o lo escribio TAMBIEN el padre del que viene (set parent=: AVieneDe): uno que guarda a sus hijos en una
  // coleccion lo sigue teniendo en la suya - su elemento sigue en el texto -, y el IDE guardaba el control dos veces;
  // lo guardado ya no se leia (rev8 de la 1.38, medido). Otra vez, soltandolo: el ayudante le dice al viejo que se
  // fue, como la VCL (AdoptaLosNuevos), y lo que eso cambia en el viejo lo trae LoQueHizoEnOtros
  if (Motivo = '') and not ASinTabOrder and (AVieneDe <> '') then
  begin
    var DelViejo, EscritosEnElViejo: TArray<string>;
    HijosAlineados(Texto, Escrito, AVieneDe, DelViejo, EscritosEnElViejo);
    if IndiceDeIdentificador(ANomObj, EscritosEnElViejo) >= 0 then
      Motivo := JuezDelOrden(F, Texto, ANomObj, ANomPadre, Nuestro, Suyo, Escrito, NoAplicado, ANomObj, AUnidad, ASinSitio);
  end;
  if Motivo <> '' then
  begin
    // el juez leyo el form y no lo escribio: lo que su lector - o su padre, al soltarselo - salto sin decir de
    // quien, para quien pregunta si ahi puede ir (NoCargaConEl)
    if (IndiceDeIdentificador(ANomObj, Nuestro) >= 0) and (IndiceDeIdentificador(ANomObj, Suyo) < 0) then
      F.SaltoDelOrden := SaltoSinDuenoDe(NoAplicado.Ignoradas);
    F.SinJuezDelOrden := Motivo.Trim;
    ANota := NotaDelUltimo(ANomObj, ANomPadre, Motivo);
    Exit;
  end;
  // el form entero con el soltado como lo suelta el disenador: lo que set parent=
  // y el insert de un frame hicieron en OTROS (la pestana activa de su
  // TTabControl, el vecino alClient que se realinea) sale de aqui
  // (LoQueHizoEnOtros; el insert de un control, del juez de propiedades, que lo
  // escala). Tambien sin pestana (un TLabel alTop, un TabOrder del agente): hasta
  // la 1.32 el SIN era este mismo texto sin --dropped y sin el no habia diferencia
  // que buscar; con el SIN de antes del gesto, la hay
  F.EscritoDelSoltado.Lineas := SplitToLines(Escrito);
  F.EscritoDelSoltado.NoAplicado := NoAplicado;
  // el TabOrder que el IDE le da: el que escribe su escritor con el form
  // cargado como el disenador, ancestros incluidos (SiguienteTabOrder solo
  // cuenta los del texto: en un panel heredado salia 0; punto 7 de la 1.18.2)
  Doc := TStyleDoc.DeTexto(Escrito);
  try
    var OE := ObjetoPorNombre(Doc, ANomObj);
    if OE <> nil then
      ATabOrder := TabOrderDe(Doc, OE);
  finally
    Doc.Free;
  end;
  Result := ColocaComoElIde(F, ALineas, ANomObj, ANomPadre, Suyo, nil, AIni, ALargo, ANota);
end;

{ ...y su mitad: el bloque de ANomObj en su sitio de ASuyo, el orden de los hijos de ANomPadre como
  los escribe el IDE. AAunNo: los de una tanda que van despues, que aun no estan en el suyo y no
  valen de ancla (InsertaJuntos, 1.38) }
function ColocaComoElIde(const F: TFormEnEdicion; const ALineas: TArray<string>; const ANomObj, ANomPadre: string;
  const ASuyo, AAunNo: TArray<string>; var AIni: Integer; ALargo: Integer; out ANota: string): TArray<string>;
var
  Doc: TStyleDoc;
begin
  Result := ALineas;
  ANota := '';
  // DETRAS del que el IDE escribe justo delante (delante del de detras si es
  // el primero): en un fichero que ya no estaba en el orden del IDE, anclar
  // delante del siguiente lo cambiaba de sitio respecto a los graficos de
  // antes, su z-order (revisor del 17f4edd, M1: LabelB quedaba debajo de
  // LabelA). El ancla, entre los HIJOS del padre en la propuesta: por nombre
  // en todo el form podia caer dentro de un frame inline (revisor, B)
  Doc := TStyleDoc.DeTexto(F.Doc.TextoDe(ALineas));
  try
    var P := ObjetoPorNombre(Doc, ANomPadre);
    if P = nil then
    begin
      ANota := NotaDelUltimo(ANomObj, ANomPadre, MsgFmt(SF_DESIGNER_PADRE_FUERA_DEL_TEXTO_FMT, [ANomPadre]));
      Exit;
    end;
    // el orden del IDE con los hijos que ESTAN en el texto: los del ancestro que
    // la form no toca no se escriben en ella (el juez los ve, el fichero no), y
    // un ancla de esas daba DSGN-145 con el bloque ya en su sitio (revisor de
    // version de la 1.18.0)
    var SuyoP: TArray<string> := [];
    for var N in ASuyo do
      for var H in P.Children do
        if MismoIdentificador(ClaveDeHijo(P, H), N) and (IndiceDeIdentificador(N, AAunNo) < 0) then
        begin
          SuyoP := SuyoP + [N];
          Break;
        end;
    // el hijo, por su clave entre los hermanos: su Name, no su ruta (el de
    // dentro de un frame en linea llega como Marco1.Dentro: A16 de la 1.23)
    var ClaveObj := ANomObj;
    var OP := ObjetoPorNombre(Doc, ANomObj);
    if (OP <> nil) and (OP.Parent = P) then
      ClaveObj := ClaveDeHijo(P, OP);
    var PS := IndiceDeIdentificador(ClaveObj, SuyoP);
    if (PS < 0) or (PS = High(SuyoP)) then
      Exit; // el IDE tambien lo deja el ultimo de los que estan: donde ya esta
    var NomAncla := SuyoP[(if PS > 0 then PS - 1 else 1)];
    var Ancla: TStyleObj := nil;
    for var H in P.Children do
      if MismoIdentificador(ClaveDeHijo(P, H), NomAncla) then
        Ancla := H;
    var Dest := (if PS > 0 then Ancla.EndLine else Ancla.StartLine - 1);
    Result := ConBloqueMovido(ALineas, Copy(ALineas, AIni, ALargo), AIni, ALargo, Dest);
    AIni := Dest;
  finally
    Doc.Free;
  end;
end;

{ El form ABIERTO para juzgarlo y escribirlo despues: el juez del orden corre
  SIN el cerrojo (segundos), y lo que se escribe al final tiene que salir de
  lo mismo. Abrir y leer los bytes CON el cerrojo, y lo parseado sale de ESOS
  bytes: un escritor de fuera (el IDE) entre las dos lecturas haria juzgar
  unos y escribir otros (revisor 6 del 3.11, B1). Con ANecesitaPas, tambien
  los de la unidad. '' y F abierto (lo libera quien llama), o el fallo y F
  sin nada. Antes de escribir, CambioDesdeQueSeJuzgo. Estaba al principio de
  set before=/after=/index=; insert y set parent= preguntan ahora al juez. }
function AbreFormParaJuzgar(const APath: string; ANecesitaPas, ANecesitaTabla: Boolean;
  out F: TFormEnEdicion; out AAntes, AAntesPas: TArray<Byte>): string;
var
  Desde: UInt64;
begin
  Desde := EmpiezaLaEspera;
  F := Default(TFormEnEdicion);
  AAntes := nil;
  AAntesPas := nil;
  EnterFileEdit;
  try
    try
      // la tabla, NO: se carga abajo, fuera del cerrojo (PonTabla)
      Result := AbreForm(APath, ANecesitaPas, False, F);
      if Result = '' then
      begin
        AAntes := LeeBytes(F.Dfm, [ltJaula]);
        var EncAntes: string;
        var LineasAntes := SplitToLines(TextoDeBytes(AAntes, True, EncAntes));
        var Iguales := (EncAntes = F.Doc.Encoding) and (Length(LineasAntes) = Length(F.Doc.Lines));
        for var I := 0 to High(LineasAntes) do
          if Iguales and (LineasAntes[I] <> F.Doc.Lines[I]) then
            Iguales := False;
        // la unidad, por el mismo decodificador que la leyo (PatchLoadText); y
        // el que cambio se NOMBRA, como en CambioDesdeQueSeJuzgo (nombraba
        // siempre el form; revisor de version de la 1.18.1, el gemelo de B3)
        var Cambiado := '';
        if not Iguales then
          Cambiado := F.DfmNombre
        else if ANecesitaPas then
        begin
          AAntesPas := LeeBytes(F.Pas, [ltJaula]);
          var EncPas: string;
          if (TextoDeBytes(AAntesPas, False, EncPas) <> F.PasTexto) or (EncPas <> F.PasEnc) then
            Cambiado := TPath.GetFileName(F.Pas);
        end;
        if Cambiado <> '' then
          Result := MsgFmt(SR_DESIGNER_ORDEN_CAMBIO_FMT, [Cambiado]);
      end;
    except
      FreeAndNil(F.Doc);
      raise;
    end;
  finally
    LeaveFileEdit;
  end;
  F.JuzgandoDesde := Desde;
  if Result = '' then
    Result := EsperoDemasiado(Desde, F.DfmNombre);
  if (Result = '') and ANecesitaTabla then
  try
    Result := PonTabla(F);
  except
    FreeAndNil(F.Doc); // quien llama no lo libera si esto lanza
    raise;
  end;
  if Result <> '' then
    FreeAndNil(F.Doc); // nil si AbreForm fallo; abierto si los bytes no eran los leidos
end;

{ '' si esta edicion lleva juzgandose menos de lo que espera un cliente; si no,
  DSGN-185 y no se escribe. El cliente se rinde al minuto y el servidor no se
  entera: la escritura llegaba despues, y el reintento la duplicaba. Lo que tarda la
  primera vez (las tablas, la caja de paquetes) ya esta listo al repetir. }
function JuezQueTardo(const F: TFormEnEdicion): string;
var
  Queda: Integer;
begin
  // EL plazo del cliente, el mismo que el juez del IDE (Lsp.FormRender.PlazoDelCliente)
  Result := PlazoDelCliente(F.JuzgandoDesde, SR_DESIGNER_JUEZ_TARDO_FMT, F.DfmNombre, Queda);
  // ...o su turno de escribir, ya juzgada: lo que mas se llevo de los dos
  var Cola := EsperoSuTurno(F.JuzgandoDesde);
  if (Result <> '') and (Cola > LlevaConLoSuyo(F.JuzgandoDesde)) then
    Result := MsgFmt(SR_DESIGNER_ESPERO_SU_TURNO_FMT, [F.DfmNombre, Cola div 1000]);
end;

{ CON el cerrojo, justo antes de escribir: '' si el form -y la unidad, si se
  leyo, y lo que leyo el juez para cargarlo (READ=)- son los bytes que se
  juzgaron (AbreFormParaJuzgar, LeidoPorElJuez); si no, DSGN-144
  y no se escribe (revisor 5 de la noche, A3; borrado o renombrado mientras
  se juzgaba: revisor 6 del 3.11, B2). }
function CambioDesdeQueSeJuzgo(const F: TFormEnEdicion; const AAntes, AAntesPas: TArray<Byte>): string;
begin
  Result := JuezQueTardo(F);
  if Result <> '' then
    Exit;
  Result := MsgFmt(SR_DESIGNER_ORDEN_CAMBIO_FMT, [F.DfmNombre]);
  try
    if not BytesIguales(AAntes, LeeBytes(F.Dfm, [ltJaula])) then
      Exit;
    // el que cambio es la unidad: se nombra ELLA (nombraba siempre el form;
    // revisor de version de la 1.18.0, B3)
    Result := MsgFmt(SR_DESIGNER_ORDEN_CAMBIO_FMT, [TPath.GetFileName(F.Pas)]);
    if (AAntesPas <> nil) and not BytesIguales(AAntesPas, LeeBytes(F.Pas, [ltJaula])) then
      Exit;
    // y lo que leyo el juez para cargar el form: un ancestro, un frame, el
    // .pas de la cadena; el que cambio se nombra (B5 rev6 de la 1.18.2)
    var Leido := CambioEnLoLeido(F.LeidoPorElJuez);
    if Leido <> '' then
      Exit(MsgFmt(SR_DESIGNER_ORDEN_CAMBIO_FMT, [Leido]));
  except
    Exit;
  end;
  Result := '';
end;

{ La negativa si lo que se va a escribir (ATexto, con su unidad APas; '' = la del disco) no lo carga el lector del
  IDE y el form como estaba si; '' si no, o si no se sabe. El juez del orden y el de las propiedades ya se lo
  preguntan a ese lector, pero si no podia lo tomaban por "no contesta": se escribia igual, con una nota de otra
  cosa y ok, y ni el IDE abria el form ni un programa lo creaba (un TMultiView con su TargetControl dentro; tandas al
  azar, 1-ene-2027). Uno que ya no cargaba antes no lo niega. En el camino bueno no cuesta nada: solo pregunta si en
  esta llamada el lector no pudo con alguna propuesta }
function NoSeAbriria(const F: TFormEnEdicion; const ATexto, APas: string): string;
begin
  Result := '';
  if not ElLectorNoPudo(F.Dfm) then
    Exit;
  var R := JuicioDeLaCarga(F.Dfm, ATexto, F.Doc.Encoding, '', APas, F.JuzgandoDesde);
  if (R.Fallo <> '') and (R.Error <> '') and
     (JuicioDeLaCarga(F.Dfm, F.TextoAntes, F.Doc.Encoding, '', '', F.JuzgandoDesde).Fallo = '') then
    Result := MsgFmt(SR_DESIGNER_YA_NO_SE_ABRIRIA_FMT, [F.DfmNombre, R.Error]);
end;

{ EL final de toda edicion del disenador que escribe: con el cerrojo de
  escritura, solo comprobar que el form (y la unidad, y lo que leyo el juez)
  son los que se juzgaron (CambioDesdeQueSeJuzgo) y escribir (AEscribe); '' si
  escribio. El juicio, el lento, va ANTES y fuera del cerrojo
  (AbreFormParaJuzgar). Estaba copiado en los siete comandos que escriben, y el
  delete lo tuvo con el juez dentro del cerrojo (J9 de la 1.28; C1-2 del revisor
  del paisaje de la 1.28). }
function EscribeLoJuzgado(const F: TFormEnEdicion; const AAntes, AAntesPas: TArray<Byte>;
  const ATexto, APas: string; const AEscribe: TFunc<string>): string;
begin
  Result := NoSeAbriria(F, ATexto, APas);
  if Result <> '' then
    Exit;
  EnterFileEdit;
  try
    Result := CambioDesdeQueSeJuzgo(F, AAntes, AAntesPas);
    if Result = '' then
      Result := AEscribe();
  finally
    LeaveFileEdit;
  end;
end;

type
  { Como ordena un marco a los controles alineados por su posicion. GRAMATICA PROPIA,
    declarada: la del juez al que no se le pregunta sin cargar el form (FMX.Types
    AlignObjects/InsertBefore y Vcl.Controls TWinControl.AlignControls/InsertBefore,
    leidos el 7-dic-2026): cada grupo se ordena por su clave - arriba, su Top; abajo,
    Top + Height; izquierda, su Left; derecha, Left + Width - y, EMPATADOS, por su orden
    entre hermanos, que es entonces el de arriba abajo y el de izquierda a derecha en
    los cuatro. Lo que sale lo comprueba despues el juez de verdad (CajasDeLaPropuesta) }
  TClaveDeAlineado = (caNinguna, caArriba, caAbajo, caIzquierda, caDerecha);

{ La clave de un Align (el texto del form, FMX o VCL) y su grupo (los Most* van solos;
  Top, TopLeft, TopCenter y TopRight juntos...); caNinguna si no se ordena por posicion }
{ LISTA QUE IMITA A UN JUEZ: los miembros de TAlignLayout (FMX) y de TAlign (VCL) y su
  grupo, leidos de FMX.Types y Vcl.Controls el 7-dic-2026; el juez (AlignObjects) solo
  contesta cargando el form, y lo que sale lo mide despues CajasDeLaPropuesta. Un
  miembro nuevo o renombrado se queda fuera de su grupo: solo puede encoger (C4 del
  revisor de la 1.32.0; test_paisaje, LISTAS_QUE_IMITAN) }
function AlineadoPorPosicion(const AAlign: string; AFmx: Boolean; out AGrupo: string): TClaveDeAlineado;
var
  A: string;
begin
  Result := caNinguna;
  AGrupo := '';
  A := AAlign.Trim;
  if AFmx then
  begin
    if SameText(A, 'MostTop') then
      Result := caArriba
    else if MatchText(A, ['Top', 'TopLeft', 'TopCenter', 'TopRight']) then
    begin
      Result := caArriba;
      A := 'Top';
    end
    else if SameText(A, 'MostBottom') then
      Result := caAbajo
    else if MatchText(A, ['Bottom', 'BottomLeft', 'BottomCenter', 'BottomRight']) then
    begin
      Result := caAbajo;
      A := 'Bottom';
    end
    else if SameText(A, 'MostLeft') then
      Result := caIzquierda
    else if MatchText(A, ['Left', 'LeftTop', 'LeftCenter', 'LeftBottom']) then
    begin
      Result := caIzquierda;
      A := 'Left';
    end
    else if SameText(A, 'MostRight') then
      Result := caDerecha
    else if MatchText(A, ['Right', 'RightTop', 'RightCenter', 'RightBottom']) then
    begin
      Result := caDerecha;
      A := 'Right';
    end;
  end
  else if SameText(A, 'alTop') then
    Result := caArriba
  else if SameText(A, 'alBottom') then
    Result := caAbajo
  else if SameText(A, 'alLeft') then
    Result := caIzquierda
  else if SameText(A, 'alRight') then
    Result := caDerecha;
  if Result <> caNinguna then
    AGrupo := LowerCase(A);
end;

{ P6 de la 1.32.0: before=/after=/index= de un control ALINEADO por su posicion lo
  ponen ahi tambien A LA VISTA. Su sitio entre los alineados igual lo da su posicion,
  no el fichero (medido el 7-dic-2026: tres TButton Align=Right en un TLayout, set
  index=3 del primero y el layout no cambiaba, con la respuesta diciendo que se
  coloco). Las claves de TODOS los del grupo, empatadas en la propuesta (lo deshace el
  orden del fichero: AlineadoPorPosicion), con lo que miden sus cajas; el juez de la
  carga realinea UNA vez y lo que escribe de su sitio se queda; y las cajas de eso
  tienen que salir en el orden del fichero: si no, la negativa con el que dan.
  ALineas: el form con el bloque ya en su sitio del fichero; sale con las posiciones.
  AAncla: el de before=/after= ('' con index=), ADetras: after=, ADonde: como lo dice la
  respuesta (SF_DESIGNER_ORDEN_*). ASinMover: el fichero no cambia (ya estaba en su sitio, o el
  IDE no lo guarda donde se pidio): con un vecino que no es del grupo no hay nada que hacer aqui.
  ASoloPorPosicion: el IDE no guarda el bloque donde se pidio (DSGN-136) y ALineas es el fichero
  como esta: solo se coloca si va por su posicion, y si no, nada (APorPosicion False). AOrden:
  el grupo a la vista (vacio si no hay grupo); ANota: no se pudo medir y se queda el orden del
  fichero, dicho; APorPosicion: se coloco por su posicion }
function ColocaAlineados(var F: TFormEnEdicion; var ALineas: TArray<string>; const ANomObj, AAncla,
  ADonde: string; ADetras, ASinMover, ASoloPorPosicion: Boolean; out AOrden: TArray<string>;
  out ANota: string; out APorPosicion: Boolean): string;
var
  Miembros: TArray<string>;
  Clave: TClaveDeAlineado;
  NomPadre: string;
  PadreEsRaiz: Boolean;

  function CajaDe(const R: TRespuestaRender; const ANombre: string; out ACaja: TCajaDeRender): Boolean;
  begin
    // el nombre como lo compara Pascal (MismoIdentificador: SameText solo plegaba A-Z;
    // F6 de los revisores de la 1.33), por EL buscador de una caja
    Result := CajaDeRender(R, ANombre, ACaja);
  end;

  // la clave de un control, en las coordenadas de su padre
  function ClaveDe(const C, P: TCajaDeRender): Integer;
  begin
    case Clave of
      caArriba: Result := C.Y - P.Y;
      caAbajo: Result := C.Y + C.H - P.Y;
      caIzquierda: Result := C.X - P.X;
    else
      Result := C.X + C.W - P.X;
    end;
  end;

  // el Align de O: el de su clase CARGADA, si el juez del orden lo dijo (el defecto de su
  // clase tambien: un TSplitter alLeft, un TStatusBar alBottom, que el form no escribe;
  // B4 del revisor de la 1.32.0); si no contesto, el del texto, como antes. Un grafico
  // detras de uno de ventana a la vista no se coloca asi: DSGN-239, abajo
  function AlignDe(D: TStyleDoc; O: TStyleObj): string;
  var
    Hay: Boolean;
  begin
    if not F.DijoAlineados then
      Exit(D.ValorDe(O, 'Align', Hay));
    Result := '';
    for var Al in F.AlineadosCargados do
      if MismoIdentificador(Al.Componente, NombreDe(O)) then
        Exit(Al.Align);
  end;

  // si N es un control de VENTANA, por su clase CARGADA (ALIGNED=, el juez del orden); False si
  // no lo dijo, y entonces no cuenta (P4 del revisor del diff de la 1.32.0: lo decia la tabla, y
  // una clase sin fuente no contaba: el grafico saltaba al borde y la respuesta decia colocado)
  function DeVentana(const N: string; out AEsVentana: Boolean): Boolean;
  begin
    for var Al in F.AlineadosCargados do
      if MismoIdentificador(Al.Componente, N) and Al.DijoVentana then
      begin
        AEsVentana := Al.DeVentana;
        Exit(True);
      end;
    Result := False;
  end;

  // en AOrden, un grafico detras de uno de ventana (AGrafico, AVentana); el que se cita, otro que
  // el control si lo hay (se citaba a si mismo, "S ..., and S, a graphic control"; revisor del
  // diff de la 1.32.0). ASinLaPareja: sin la del control y su vecino, la que se pide invertir
  function GraficoTrasVentana(const AOrden: TArray<string>; ASinLaPareja: Boolean;
    out AGrafico, AVentana: string): Boolean;
  var
    Ventanas: TArray<string>;
  begin
    AGrafico := '';
    AVentana := '';
    Ventanas := [];
    for var N in AOrden do
    begin
      var EsVentana: Boolean;
      if not DeVentana(N, EsVentana) then
        Continue;
      if EsVentana then
        Ventanas := Ventanas + [N]
      else
        for var W in Ventanas do
          if not (ASinLaPareja and
                  ((MismoIdentificador(N, ANomObj) and MismoIdentificador(W, AAncla)) or
                   (MismoIdentificador(W, ANomObj) and MismoIdentificador(N, AAncla)))) then
          begin
            if (AGrafico = '') or MismoIdentificador(AGrafico, ANomObj) then
            begin
              AGrafico := N;
              AVentana := W;
            end;
            Break;
          end;
    end;
    Result := AGrafico <> '';
  end;

  // el orden a la vista de los del grupo en R; '' y AOrden, o por que no se sabe
  function OrdenALaVista(const R: TRespuestaRender; out AVista: TArray<string>): Boolean;
  var
    Sitios: TArray<Integer>;
  begin
    AVista := Copy(Miembros);
    SetLength(Sitios, Length(Miembros));
    for var I := 0 to High(Miembros) do
    begin
      var C: TCajaDeRender;
      if not CajaDe(R, Miembros[I], C) then
        Exit(False);
      Sitios[I] := (if Clave in [caArriba, caAbajo] then C.Y else C.X);
    end;
    // por su sitio; empatados, como estan (no deberian empatar)
    for var I := 1 to High(AVista) do
      for var J := I downto 1 do
        if Sitios[J] < Sitios[J - 1] then
        begin
          var T := Sitios[J];
          Sitios[J] := Sitios[J - 1];
          Sitios[J - 1] := T;
          var N := AVista[J];
          AVista[J] := AVista[J - 1];
          AVista[J - 1] := N;
        end;
    Result := True;
  end;

begin
  Result := '';
  AOrden := [];
  ANota := '';
  Miembros := [];
  Clave := caNinguna;
  APorPosicion := False;
  // el grupo: los hermanos alineados como el, en el orden del fichero
  var D := TStyleDoc.DeTexto(F.Doc.TextoDe(ALineas));
  try
    var X := ObjetoPorNombre(D, ANomObj);
    if (X = nil) or (X.Parent = nil) then
      Exit;
    var Grupo: string;
    Clave := AlineadoPorPosicion(AlignDe(D, X), F.EsFmx, Grupo);
    if Clave = caNinguna then
      Exit;
    PadreEsRaiz := X.Parent = D.Root;
    NomPadre := NombreDe(X.Parent);
    for var H in X.Parent.Children do
    begin
      var G: string;
      if (H.ObjName <> '') and (AlineadoPorPosicion(AlignDe(D, H), F.EsFmx, G) <> caNinguna) and
         (G = Grupo) then
        Miembros := Miembros + [NombreDe(H)];
    end;
  finally
    D.Free;
  end;
  if Length(Miembros) < 2 then
    Exit;
  // sin mover nada en el fichero, un vecino de fuera del grupo no dice nada de su orden a la vista:
  // DSGN-141 o DSGN-136, como antes (y no el grupo realineado por una orden que no era suya)
  if ASinMover and (AAncla <> '') and (IndiceDeIdentificador(AAncla, Miembros) < 0) then
    Exit;
  // lo que miden: el tamano de cada uno y el sitio de su padre
  var R := CajasDeLaPropuesta(F.Dfm, F.Doc.TextoDe(ALineas), F.Doc.Encoding, F.JuzgandoDesde);
  var CP := Default(TCajaDeRender);
  var Cajas: TArray<TCajaDeRender>;
  SetLength(Cajas, Length(Miembros));
  var Medidas := R.Fallo = '';
  if Medidas and not PadreEsRaiz then
    Medidas := CajaDe(R, NomPadre, CP);
  for var I := 0 to High(Miembros) do
    if Medidas then
      Medidas := CajaDe(R, Miembros[I], Cajas[I]);
  if not Medidas then
  begin
    ANota := MsgFmt(SN_DESIGNER_ORDEN_ALINEADO_SIN_JUEZ_FMT, [ANomObj,
      (if R.Fallo <> '' then MsgCuerpo(R.Fallo) else string.Join(', ', Miembros))]);
    Exit;
  end;
  // la clave de todos, la del primero: el empate lo deshace el orden del fichero
  var K := ClaveDe(Cajas[0], CP);
  var Prop := (if Clave in [caArriba, caAbajo] then PropsDeSitio(F.EsFmx).Y else PropsDeSitio(F.EsFmx).X);
  // VCL: el escritor guarda los graficos delante de los de ventana (DSGN-136), asi que con el
  // empate de abajo todo grafico del grupo acaba a la vista delante de todo control de ventana.
  // Uno que ya iba detras de uno de ventana daria un salto que nadie pidio - un TSplitter entre
  // dos paneles alLeft acababa en el borde y la respuesta decia DSGN-222 (revisor del diff de la
  // 1.32.0, medido el 8-dic-2026) -. Entonces el control se coloca por su POSICION junto a su
  // before=/after= (su clave, una antes o una despues de la del vecino: lo que hace arrastrarlo)
  // y los demas se quedan donde estan (DSGN-241); con index=, que no nombra vecino, la negativa
  // (DSGN-239), y con un vecino que no es del grupo, DSGN-242. Negarse y dejar el sitio a mano
  // costo a un modelo pequeno dos intentos fallidos de dos (Hermes, dirigido r6). La unica pareja
  // que se pide invertir es la del control y su vecino. Que es grafico lo dice la clase CARGADA
  // (DeVentana); una que el juez no dijo, no cuenta
  var Esperado := Miembros;
  var Grafico := '';
  // el orden a la vista de antes: el de los graficos (abajo) y, en las dos, el de la nota de los
  // que cambian de sitio
  var Vista0: TArray<string> := [];
  if not OrdenALaVista(R, Vista0) then
    Vista0 := [];
  if not F.EsFmx then
  begin
    if Length(Vista0) > 0 then
    begin
      // el orden pedido con before=/after=: el de antes, con el control junto a su vecino
      var Pedido: TArray<string> := [];
      if (AAncla <> '') and (IndiceDeIdentificador(AAncla, Vista0) >= 0) then
        for var N in Vista0 do
          if not MismoIdentificador(N, ANomObj) then
          begin
            if MismoIdentificador(N, AAncla) and not ADetras then
              Pedido := Pedido + [ANomObj];
            Pedido := Pedido + [N];
            if MismoIdentificador(N, AAncla) and ADetras then
              Pedido := Pedido + [ANomObj];
          end;
      // un grafico detras de uno de ventana: en el orden de antes (menos la pareja que se pide
      // invertir) o en el pedido - un TSplitter en el borde que se pide entre dos paneles: el
      // empate lo dejaba en el borde y decia DSGN-136 (revisor del diff de la 1.32.0) -
      var Ventana := '';
      if not GraficoTrasVentana(Vista0, True, Grafico, Ventana) and (Length(Pedido) > 0) then
        GraficoTrasVentana(Pedido, False, Grafico, Ventana);
      if Grafico <> '' then
      begin
        if AAncla = '' then
          Exit(MsgFmt(SR_DESIGNER_ORDEN_ALINEADO_GRAFICO_FMT, [ANomObj, Grafico, Ventana]));
        if Length(Pedido) = 0 then
          Exit(MsgFmt(SR_DESIGNER_ORDEN_ALINEADO_VECINO_FMT, [ANomObj, AAncla, string.Join(', ', Vista0)]));
        Esperado := Pedido;
      end;
    end;
  end;
  // el IDE no guarda el bloque donde se pidio (DSGN-136): solo vale colocarlo por su posicion
  if ASoloPorPosicion and (Grafico = '') then
    Exit;
  // ...y lo que juzga set, la tabla, solo aqui: un control que no se alinea no la pide
  // (B9 del revisor de la 1.32.0); sin ella, su negativa. Despues de lo de arriba, que no
  // la usa: DSGN-136 no espera a la tabla
  if F.Tabla = nil then
  begin
    Result := PonTabla(F);
    if Result <> '' then
      Exit;
  end;
  APorPosicion := Grafico <> '';
  F.Doc.SetLines(ALineas);
  F.Doc.Reparsea;
  for var I := 0 to High(Miembros) do
  begin
    // con un grafico en medio, por su POSICION: cada uno en la que mide su caja - un form con
    // posiciones viejas no las tiene en el texto, y el control se comparaba con ellas (revisor
    // del diff de la 1.32.0) - y el control, una antes o una despues de la de su vecino
    var KI := K;
    if Grafico <> '' then
      if MismoIdentificador(Miembros[I], ANomObj) then
        KI := ClaveDe(Cajas[IndiceDeIdentificador(AAncla, Miembros)], CP) + (if ADetras then 1 else -1)
      else
        KI := ClaveDe(Cajas[I], CP);
    var V := KI;
    case Clave of
      caAbajo: V := KI - Cajas[I].H;
      caDerecha: V := KI - Cajas[I].W;
    end;
    var Info: TValorPuesto;
    Result := PonEnMemoria(F, Miembros[I], Prop, IntToStr(V), Info);
    if Result <> '' then
      Exit;
  end;
  // el juez de la carga: realinea una vez, y lo que escribe de su sitio es lo que se queda
  var C := JuicioDeLaCarga(F.Dfm, F.Doc.TextoDe(F.Doc.Lines), F.Doc.Encoding, '', '', F.JuzgandoDesde);
  if C.Fallo <> '' then
    if Grafico <> '' then
      Exit(MsgFmt(SR_DESIGNER_ORDEN_ALINEADO_POSICION_SIN_JUEZ_FMT, [ANomObj, ADonde, MsgCuerpo(C.Fallo)]))
    else
      Exit(MsgFmt(SR_DESIGNER_ORDEN_ALINEADO_NO_FMT, [ANomObj, MsgCuerpo(C.Fallo), string.Join(', ', Miembros)]));
  var DocC := TStyleDoc.DeTexto(string.Join(#13#10, C.Escrito));
  try
    for var M in Miembros do
    begin
      var OC := ObjetoPorNombre(DocC, M);
      var O := ObjetoPorNombre(F.Doc, M);
      if (OC = nil) or (O = nil) then
        Continue;
      var Hay: Boolean;
      var Valor := DocC.ValorDe(OC, Prop, Hay);
      var Habia: Boolean;
      if Hay then
        F.Doc.SetPropTrozos(O, Prop, [Valor], Habia)
      else
        F.Doc.DeleteProp(O, Prop);
      F.Doc.Reparsea;
    end;
  finally
    DocC.Free;
  end;
  // ...y donde quedan de verdad: en el orden del fichero (con un grafico en medio, en el pedido), o la
  // negativa con el suyo
  var V := CajasDeLaPropuesta(F.Dfm, F.Doc.TextoDe(F.Doc.Lines), F.Doc.Encoding, F.JuzgandoDesde);
  if (V.Fallo <> '') or not OrdenALaVista(V, AOrden) then
  begin
    AOrden := [];
    // por su posicion no cambia el orden del fichero: sin medirlo, nada (DSGN-224 diria que si)
    if Grafico <> '' then
      Exit(MsgFmt(SR_DESIGNER_ORDEN_ALINEADO_POSICION_SIN_JUEZ_FMT, [ANomObj, ADonde,
        (if V.Fallo <> '' then MsgCuerpo(V.Fallo) else string.Join(', ', Miembros))]));
    ANota := MsgFmt(SN_DESIGNER_ORDEN_ALINEADO_SIN_JUEZ_FMT, [ANomObj,
      (if V.Fallo <> '' then MsgCuerpo(V.Fallo) else string.Join(', ', Miembros))]);
    Exit;
  end;
  for var I := 0 to High(Esperado) do
    if not MismoIdentificador(AOrden[I], Esperado[I]) then
      if Grafico <> '' then
        Exit(MsgFmt(SR_DESIGNER_ORDEN_ALINEADO_POSICION_NO_FMT, [ANomObj, ADonde, string.Join(', ', AOrden),
          string.Join(', ', Esperado)]))
      else
        Exit(MsgFmt(SR_DESIGNER_ORDEN_ALINEADO_NO_FMT, [ANomObj, string.Join(', ', AOrden),
          string.Join(', ', Miembros)]));
  var Direccion := MsgText(IfThen(Clave in [caArriba, caAbajo], SF_DESIGNER_DE_ARRIBA_ABAJO,
    SF_DESIGNER_DE_IZQUIERDA_A_DERECHA));
  if Grafico <> '' then
  begin
    // los que cruzo: su lado respecto al control cambio entre el orden de antes y el medido
    // (el grafico cambia de vecino cuando el control pasa por encima: decirlo, no dejarlo a
    // la vista de alignedOrder)
    var Cruzados: TArray<string> := [];
    for var N in Vista0 do
      if not MismoIdentificador(N, ANomObj) and CambiaDeLado(N, ANomObj, Vista0, AOrden) then
        Cruzados := Cruzados + [N];
    ANota := MsgFmt(SN_DESIGNER_ORDEN_ALINEADO_POSICION_FMT, [ANomObj, ADonde, Grafico, Direccion,
      (if Length(Cruzados) = 0 then '' else MsgFmt(SF_DESIGNER_ORDEN_PASA_FMT, [string.Join(', ', Cruzados)]))]);
  end
  else
  begin
    // ...y con el empate, los DEMAS que cambiaron de sitio a la vista para seguir el orden del
    // fichero: los que cambian de puesto Y de orden con otro de ellos - solo de puesto es correrse
    // para hacer sitio, y solo de orden lo dice el otro (tres clientes Haiku de tres no veian en la
    // nota que dos botones Align=Right cambiaban de extremo; uno leyo "P3 cambio" de uno que no se
    // movio; 8-dic-2026)
    var Movidos: TArray<string> := [];
    if Length(Vista0) = Length(AOrden) then
      for var I := 0 to High(AOrden) do
      begin
        var N := AOrden[I];
        if MismoIdentificador(N, ANomObj) or (IndiceDeIdentificador(N, Vista0) = I) then
          Continue;
        for var X in AOrden do
          if not MismoIdentificador(X, ANomObj) and not MismoIdentificador(X, N) and
             CambiaDeLado(X, N, Vista0, AOrden) then
          begin
            Movidos := Movidos + [N];
            Break;
          end;
      end;
    ANota := MsgFmt(SN_DESIGNER_ORDEN_ALINEADO_FMT, [ANomObj, Direccion,
      (if Length(Movidos) = 0 then '' else MsgFmt(SF_DESIGNER_ORDEN_TAMBIEN_FMT, [string.Join(', ', Movidos)]))]);
  end;
  ALineas := Copy(F.Doc.Lines);
end;

{ set before= / after= / index=: el bloque del componente, entero, a su sitio
  nuevo entre sus hermanos, SOLO si el IDE lo guarda ahi - se le pregunta
  (ComoLoEscribeElIde: la propuesta cargada como la carga el designer y
  escrita por TWriter). No hay lista propia de que va delante de que: la
  VCL escribe los graficos antes que las ventanas, un TToolBar en el orden de
  sus botones, una form heredada coloca por su [n], FMX deja al final lo que
  no es TFmxObject... y eso lo dice el juez (norma 6; revisor 4 de la noche,
  M5: la primera version imitaba al juez con una lista y ya se desviaba en
  tres sitios). La sangria no cambia (mismo padre), el TabOrder tampoco. Un
  hermano heredado sin bloque en este form vale de before=/after=: el juez lo
  ve donde lo crea el ancestro (A16 de la 1.23). }
function OrdenaComponente(const APath, AComponente, ABefore, AAfter: string;
  AIndex: Integer): string;
var
  F: TFormEnEdicion;
  Obj, Ref, Padre: TStyleObj;
  Hermanos, Resto: TArray<TStyleObj>;
  Lineas: TArray<string>;
  Ini, Largo, Dest, Pos0, Nuevo, PosEnFichero, EnFichero: Integer;
  NomObj, NomPadre, NomRef, Donde, Texto, NotaHeredado: string;
  Original, Nuestro, Suyo: TArray<string>;
  Antes, AntesPas: TArray<Byte>;
  Ret: TJSONObject;

  // los hijos de Padre por su orden en el texto, y el sitio de Obj entre ellos
  procedure CuentaHermanos;
  begin
    Hermanos := [];
    Original := [];
    for var H in Padre.Children do
    begin
      Hermanos := Hermanos + [H];
      Original := Original + [ClaveDeHijo(Padre, H)];
    end;
    Pos0 := -1;
    Resto := [];
    for var I := 0 to High(Hermanos) do
      if Hermanos[I] = Obj then
        Pos0 := I
      else
        Resto := Resto + [Hermanos[I]];
  end;

begin
  // los bytes que se juzgan, leidos con el cerrojo (el juez corre sin el); sin la tabla,
  // como en la 1.31: solo la pide un alineado (ColocaAlineados), y pedirla siempre negaba
  // reordenar cualquier control sin tabla (B9 del revisor de la 1.32.0)
  Result := AbreFormParaJuzgar(APath, False, False, F, Antes, AntesPas);
  if Result <> '' then
    Exit;
  try
    Result := BuscaElQueSeToca(F, AComponente, Obj);
    if Result <> '' then
      Exit;
    Result := QueNoSeToca(F, Obj);
    if Result <> '' then
      Exit;
    Padre := Obj.Parent;
    NomObj := NombreDe(Obj);
    NomPadre := NombreDe(Padre);
    // el juez pregunta por los hijos de un padre por su NOMBRE: uno sin
    // nombre se buscaba por su clase y salia DSGN-143 "without TPanel" (B3 rev6)
    if Padre.ObjName = '' then
      Exit(MsgFmt(SR_DESIGNER_ORDEN_PADRE_SIN_NOMBRE_FMT, [NomObj, Padre.ClassName_, Padre.StartLine]));
    CuentaHermanos;
    // su sitio en el FICHERO, el que dice DSGN-141: abajo puede entrar en
    // memoria el bloque de un heredado
    PosEnFichero := Pos0;
    EnFichero := Length(Hermanos);
    // ...y el form como esta, para saber al final si no cambia nada (DSGN-141)
    var LineasDelDisco := Copy(F.Doc.Lines);
    // la posicion nueva, contada entre los DEMAS hermanos
    NomRef := '';
    NotaHeredado := '';
    if (ABefore.Trim <> '') or (AAfter.Trim <> '') then
    begin
      // '(unnamed X #n)' es la clave de un hijo SIN Name en las listas del
      // juez (DSGN-136/143), no un Name: before/after no pueden senalarlo, y
      // DSGN-078 lo mandaba a la lista de nombres (D5 de los revisores de cierre)
      if EsClaveSinNombre(ABefore.Trim + AAfter.Trim) then
        Exit(MsgFmt(SR_DESIGNER_ORDEN_REF_SIN_NOMBRE_FMT, [(ABefore + AAfter).Trim, NomObj]));
      // un heredado sin bloque (A16 de la 1.23; decia DSGN-078): su bloque, en
      // memoria y donde lo deja el IDE entre sus hermanos, para que el juez
      // compare con el; no se escribe (abajo)
      Result := BuscaOPonHeredado(F, ABefore.Trim + AAfter.Trim, Ref, NotaHeredado);
      if Result <> '' then
        Exit;
      if NotaHeredado <> '' then
      begin
        // reescribir el form en memoria libera lo leido: el que se ordena, otra vez
        Obj := ObjetoPorNombre(F.Doc, NomObj);
        if Obj = nil then
          Exit(ComponenteQueNoEsta(F.Doc, NomObj, F.DfmNombre));
        Padre := Obj.Parent;
        CuentaHermanos;
      end;
      NomRef := NombreDe(Ref);
      if Ref = Obj then
        Exit(MsgFmt(SR_DESIGNER_ORDEN_SI_MISMO_FMT, [NomObj]));
      if Ref.Parent <> Padre then
        Exit(MsgFmt(SR_DESIGNER_ORDEN_NO_HERMANO_FMT, [NomObj, NomPadre, NomRef,
          (if Ref.Parent = nil then MsgText(SF_DESIGNER_ES_EL_FORM) else NombreDe(Ref.Parent))]));
      Nuevo := 0;
      while Resto[Nuevo] <> Ref do
        Inc(Nuevo);
      if AAfter.Trim <> '' then
      begin
        Inc(Nuevo);
        Donde := MsgFmt(SF_DESIGNER_ORDEN_DETRAS_DE_FMT, [NomRef]);
      end
      else
        Donde := MsgFmt(SF_DESIGNER_ORDEN_DELANTE_DE_FMT, [NomRef]);
    end
    else
    begin
      if (AIndex < 1) or (AIndex > Length(Hermanos)) then
        Exit(MsgFmt(SR_DESIGNER_ORDEN_INDICE_FMT, [AIndex, NomObj, Length(Hermanos), NomPadre,
          Length(Hermanos)]));
      Nuevo := AIndex - 1;
      Donde := MsgFmt(SF_DESIGNER_ORDEN_EN_LA_POSICION_FMT, [AIndex]);
    end;
    // ya en su sitio en el FICHERO: uno alineado puede no estarlo a la vista (medido el 8-dic-2026:
    // tres Align=Right que el insert deja de derecha a izquierda, set B2 after=B1 decia DSGN-141 con
    // B2 a la izquierda de B1; revisor del diff de la 1.32.0), asi que se juzga igual, sin mover
    // nada, y DSGN-141 si tampoco cambia a la vista
    var YaEsta := MsgFmt(SN_DESIGNER_ORDEN_YA_ESTA_FMT, [NomObj, PosEnFichero + 1, EnFichero, NomPadre]);
    var YaEnSuSitio := Nuevo = Pos0;
    if YaEnSuSitio then
      Lineas := Copy(F.Doc.Lines)
    else
    begin
      // el bloque, delante del que ocupara su sitio o detras del ultimo hermano
      Ini := Obj.StartLine - 1;
      Largo := Obj.EndLine - Obj.StartLine + 1;
      if Nuevo < Length(Resto) then
        Dest := Resto[Nuevo].StartLine - 1
      else
        Dest := Resto[High(Resto)].EndLine;
      Lineas := ConBloqueMovido(F.Doc.Lines, Copy(F.Doc.Lines, Ini, Largo), Ini, Largo, Dest);
    end;
    Texto := F.Doc.TextoDe(Lineas);
    // EL JUEZ: el IDE, cargando la propuesta, la guardaria con el ahi?
    var Escrito: string;
    var NoAplicado: TNoAplicadoPorElJuez;
    Result := JuezDelOrden(F, Texto, NomObj, NomPadre, Nuestro, Suyo, Escrito, NoAplicado);
    if Result <> '' then
      if YaEnSuSitio then
        Exit(YaEsta) // como antes: sin el juez no se sabe mas
      else
        Exit(Result + MsgText(SF_DESIGNER_ORDEN_NADA_ESCRITO));
    // ...y si el IDE no lo guarda ahi (DSGN-136), uno alineado de un grupo con graficos se coloca
    // a la vista por su POSICION, con el fichero como esta (medido: set S after=P1 de un TSplitter
    // decia DSGN-136; revisor del diff de la 1.32.0); cualquier otro, la negativa (abajo)
    var SoloPorPosicion := not YaEnSuSitio and not MismaPosicion(NomObj, NomRef, Original, Nuestro, Suyo);
    if SoloPorPosicion then
      Lineas := Copy(F.Doc.Lines);
    // el bloque del heredado que se puso para juzgar no se escribe: el IDE no
    // escribe uno que no difiere del ancestro (TWriter.WriteData), y sin [n]
    // no cambia nada al cargar (TReader.ReadComponent)
    if NotaHeredado <> '' then
    begin
      var D := TStyleDoc.DeTexto(F.Doc.TextoDe(Lineas));
      try
        var R := ObjetoPorNombre(D, NomRef);
        if R <> nil then
          Delete(Lineas, R.StartLine - 1, R.EndLine - R.StartLine + 1);
      finally
        D.Free;
      end;
    end;
    // ...y uno alineado por su posicion, ahi tambien a la vista (P6 de la 1.32.0)
    var OrdenALaVista: TArray<string>;
    var NotaAlineado: string;
    var PorPosicion: Boolean;
    Result := ColocaAlineados(F, Lineas, NomObj, NomRef, Donde, AAfter.Trim <> '',
      YaEnSuSitio or SoloPorPosicion, SoloPorPosicion, OrdenALaVista, NotaAlineado, PorPosicion);
    if Result <> '' then
      Exit;
    if SoloPorPosicion and not PorPosicion then
      Exit(MsgFmt(SR_DESIGNER_ORDEN_EL_IDE_FMT, [NomObj, Donde, NomPadre, string.Join(', ', Suyo)]));
    // nada cambia, ni en el fichero ni a la vista: ya esta - a la vista, si se pidio junto a un
    // alineado de su grupo (decia DSGN-241 "placed" sin cambiar nada; en vivo, 8-dic-2026)
    if (YaEnSuSitio or SoloPorPosicion) and (F.Doc.TextoDe(Lineas) = F.Doc.TextoDe(LineasDelDisco)) then
      if (NomRef <> '') and (Length(OrdenALaVista) > 0) then
        Exit(MsgFmt(SN_DESIGNER_ORDEN_YA_ESTA_A_LA_VISTA_FMT, [NomObj, Donde, string.Join(', ', OrdenALaVista)]))
      else
        Exit(YaEsta);
    // con el cerrojo, solo releer y escribir: el fichero tiene que ser el que
    // se juzgo (revisor 5 de la noche, A3)
    Result := EscribeLoJuzgado(F, Antes, AntesPas, F.Doc.TextoDe(Lineas), '',
      function: string
      begin
        F.Doc.SetLines(Lineas);
        Result := F.Doc.Guarda; // solo si el parser del IDE lee el resultado (9.B)
      end);
    if Result <> '' then
      Exit;
    // su sitio y sus lineas, del arbol releido al guardar: sin el bloque que
    // se puso para juzgar no son los de la propuesta
    Obj := ObjetoPorNombre(F.Doc, NomObj);
    if Obj = nil then
      Exit(ComponenteQueNoEsta(F.Doc, NomObj, F.DfmNombre));
    Ret := TJSONObject.Create;
    try
      Ret.AddPair('ordered', NomObj);
      if ABefore.Trim <> '' then
        Ret.AddPair('before', NomRef)
      else if AAfter.Trim <> '' then
        Ret.AddPair('after', NomRef);
      Ret.AddPair('parent', NomPadre);
      Ret.AddPair('index', TJSONNumber.Create(Obj.Parent.Children.IndexOf(Obj) + 1));
      Ret.AddPair('of', TJSONNumber.Create(Obj.Parent.Children.Count));
      Ret.AddPair('file', F.DfmNombre);
      Ret.AddPair('line', TJSONNumber.Create(Obj.StartLine));
      Ret.AddPair('endLine', TJSONNumber.Create(Obj.EndLine));
      Ret.AddPair('note', MsgText(SN_DESIGNER_ORDEN_NOTA));
      // un alineado: donde queda a la vista con los suyos (P6 de la 1.32.0)
      if Length(OrdenALaVista) > 0 then
        PonLista(Ret, 'alignedOrder', OrdenALaVista);
      if NotaAlineado <> '' then
        Ret.AddPair('alignedNote', NotaAlineado);
      PonAvisosDespues(Ret, F, F.Doc.TextoDe(F.Doc.Lines));
      Result := Ret.ToJSON;
    finally
      Ret.Free;
    end;
  finally
    F.Doc.Free;
  end;
end;

function CambiaPropiedad(const APath, AComponente, AProp, AValor, AParent: string;
  const AProps: string; const ABefore: string; const AAfter: string;
  AIndex: Integer; AAnade: Boolean): string;
begin
  if AComponente.Trim = '' then
    Exit(MsgText(SR_DESIGNER_NEED_COMPONENT));
  // append (C1 de la 1.34): solo con prop y value, una coleccion
  if AAnade then
  begin
    if (ABefore.Trim <> '') or (AAfter.Trim <> '') or (AIndex >= 0) or (AProps.Trim <> '') or
       (AParent.Trim <> '') or (AProp.Trim = '') or SameText(AProp.Trim, 'Name') or (AValor.Trim = '') then
      Exit(MsgText(SR_DESIGNER_APPEND_SOLO));
    Exit(PoneValor(APath, AComponente, AProp, AValor, True));
  end;
  // el orden entre hermanos (3.11 de la 1.18.0): UNO de los tres, solo
  if (ABefore.Trim <> '') or (AAfter.Trim <> '') or (AIndex >= 0) then
  begin
    if (Ord(ABefore.Trim <> '') + Ord(AAfter.Trim <> '') + Ord(AIndex >= 0) > 1) or
       (AProp.Trim <> '') or (AValor.Trim <> '') or (AParent.Trim <> '') or (AProps.Trim <> '') then
      Exit(MsgText(SR_DESIGNER_ORDEN_SOLO));
    Exit(OrdenaComponente(APath, AComponente, ABefore, AAfter, AIndex));
  end;
  // varias de una vez (props, 3.10 de la 1.18.0): sin prop/value ni parent
  if AProps.Trim <> '' then
  begin
    if (AProp.Trim <> '') or (AValor.Trim <> '') or (AParent.Trim <> '') then
      Exit(MsgText(SR_DESIGNER_PROPS_SOLO));
    Exit(PoneValores(APath, AComponente, AProps));
  end;
  if AParent.Trim <> '' then
  begin
    if (AProp.Trim <> '') or (AValor.Trim <> '') then
      Exit(MsgText(SR_DESIGNER_SET_PARENT_SOLO));
    Exit(MueveComponente(APath, AComponente, AParent));
  end;
  if AProp.Trim = '' then
    Exit(MsgText(SR_DESIGNER_NEED_PROP));
  if SameText(AProp.Trim, 'Name') then
  begin
    if AValor.Trim = '' then
      Exit(MsgText(SR_DESIGNER_SET_SIN_VALOR));
    Exit(RenombraComponente(APath, AComponente, AValor));
  end;
  // la clase (C1 de la 1.35): su linea, su campo y su uses, como lo carga el IDE
  if SameText(AProp.Trim, 'ClassName') then
  begin
    if AValor.Trim = '' then
      Exit(MsgText(SR_DESIGNER_SET_SIN_VALOR));
    Exit(CambiaClases(APath, [AComponente], [NombreDeValor(AValor)], False));
  end;
  Result := PoneValor(APath, AComponente, AProp, AValor);
end;

{ ---- delete ---- }

function BorraComponente(const APath, AComponente: string): string;
var
  F: TFormEnEdicion;
  Obj: TStyleObj;
  Imp: TImpacto;
  Dfm, Pas: string;
  Lista: TArray<string>;
  Quedan: TJSONArray;
  Ret: TJSONObject;
  Antes, AntesPas: TArray<Byte>;
begin
  if AComponente.Trim = '' then
    Exit(MsgText(SR_DESIGNER_NEED_COMPONENT));
  // la tabla tambien: que lineas del form son referencias (JuezDeReferencias).
  // Con el protocolo de los demas (AbreFormParaJuzgar): el cerrojo solo para
  // leer y para escribir. delete lo cogia la tool entero, y un nombre que no
  // esta en el texto pregunta al juez del IDE (HeredadoSegunElIde) - con el
  // cerrojo y sin plazo de cliente, todas las escrituras del servidor paradas
  // mientras el ayudante cargaba paquetes (revisor del paisaje de la 1.28, J9;
  // el V173c de set e insert)
  Result := AbreFormParaJuzgar(APath, True, True, F, Antes, AntesPas);
  if Result <> '' then
    Exit;
  try
    Result := BuscaElQueSeToca(F, AComponente, Obj);
    if Result <> '' then
      Exit;
    Result := QueNoSeToca(F, Obj);
    if Result <> '' then
      Exit;
    Result := PlanDeBorrado(F.Doc, Obj, F.PasTexto, F.PasNombre, Imp, Dfm, Pas, JuezDeReferencias(F), F.Tabla);
    if Result <> '' then
      Exit;
    // ...y lo que quitarlo hace en OTROS, como en el IDE: su destructor les avisa y
    // cada clase hace lo suyo. Un boton cuya Action se va se queda el Caption, el Hint
    // y el ImageIndex que le daba, y el IDE los escribe; aqui se quitaba la linea
    // Action = y el boton se quedaba sin texto (K15 del cierre de la 1.32.0, medido).
    // CON: el form cargado con el borrado liberado (--removed); SIN: el mismo sin
    // liberarlo, que LoQueHizoEnOtros pide solo si hay algo que contar. La raiz no:
    // solo se midio en el insert de un no visual. Sin juez se borra como antes, y se dice
    var EnOtros, QuitadasEnOtros: TArray<string>;
    var LeidosCon: TArray<TLeidoPorElJuez>;
    var SinJuez: string;
    var Texto := F.Doc.TextoDe(F.Doc.Lines);
    var Con := EscritoPorElJuez(F.Dfm, Texto, F.Doc.Encoding, '', F.JuzgandoDesde, NombreDe(Obj), LeidosCon,
      SinJuez);
    F.LeidoPorElJuez := F.LeidoPorElJuez + LeidosCon;
    Dfm := F.Doc.TextoDe(LoQueHizoEnOtros(F, SplitToLines(Dfm), Con,
      SinSoltarlo(F.Dfm, Texto, F.Doc.Encoding, '', F.JuzgandoDesde), Imp.Nombres + [NombreDe(Obj)],
      EnOtros, QuitadasEnOtros));
    // con el cerrojo: el form y la unidad son los que se juzgaron
    Result := EscribeLoJuzgado(F, Antes, AntesPas, Dfm, Pas,
      function: string
      begin
        Result := EscribeFormYUnidad(F, Dfm, Pas, Pas <> F.PasTexto);
      end);
    // los usos que quedan, con las lineas de la unidad que QUEDA: el campo
    // y los manejadores que se fueron estaban por encima (3.8, Hermes)
    if (Result = '') and (Imp.Nota = '') and (F.PasTexto <> '') then
      Imp.Usos := UsosEnCodigo(Pas, F.PasNombre, Imp.Nombres, nil);
    if Result <> '' then
      Exit;
    Ret := TJSONObject.Create;
    try
      Ret.AddPair('deleted', NombreDe(Obj));
      Ret.AddPair('class', Obj.ClassName_);
      Ret.AddPair('file', F.DfmNombre);
      Ret.AddPair('line', TJSONNumber.Create(Obj.StartLine));
      Ret.AddPair('endLine', TJSONNumber.Create(Obj.EndLine));
      PonLista(Ret, 'alsoDeleted', Copy(Imp.Nombres, 1, MaxInt));
      Lista := [];
      for var I in Imp.Referencias do
        Lista := Lista + [Donde(F.DfmNombre, I + 1) + ': ' + Trim(F.Doc.Lines[I])];
      PonLista(Ret, 'referencesRemoved', Lista);
      Lista := [];
      for var C in Imp.Campos do
        Lista := Lista + [C.Nombre + ' (' + Donde(F.PasNombre, C.Ini + 1) + ')'];
      PonLista(Ret, 'fieldsRemoved', Lista);
      Lista := [];
      for var Mt in Imp.Metodos do
        if Mt.SeBorra then
          Lista := Lista + [Mt.Nombre + ' (' + Donde(F.PasNombre, Mt.Linea) + ')'];
      PonLista(Ret, 'handlersRemoved', Lista);
      Quedan := nil;
      for var Mt in Imp.Metodos do
        if not Mt.SeBorra then
        begin
          if Quedan = nil then
          begin
            Quedan := TJSONArray.Create;
            Ret.AddPair('handlersKept', Quedan);
          end;
          var Q := TJSONObject.Create;
          Q.AddPair('method', Mt.Nombre);
          Q.AddPair('at', Donde(F.PasNombre, Mt.Linea));
          Q.AddPair('why', IfThen(Mt.Compartido <> '', Mt.Compartido, MsgText(SF_DESIGNER_COMPARTE_LINEAS)));
          Quedan.AddElement(Q);
        end;
      PonLista(Ret, 'usesInCode', Imp.Usos);
      PonEnOtros(Ret, EnOtros, QuitadasEnOtros);
      PonAvisosDespues(Ret, F, Dfm);
      Ret.AddPair('note', MsgText(SN_DESIGNER_DELETE_NOTE));
      if SinJuez <> '' then
        Ret.AddPair('ideNote', MsgFmt(SN_DESIGNER_BORRADO_SIN_JUEZ_FMT, [MsgCuerpo(SinJuez)]));
      Result := Ret.ToJSON;
    finally
      Ret.Free;
    end;
  finally
    F.Doc.Free;
  end;
end;

{ Las propiedades de un ITEM (C5 de la 1.34): el lector del IDE SALTA la que no lee, como
  el Ignore del IDE, y el form carga - CargaLoPuesto no lo ve, y Width = abc en un
  TStatusPanel se escribia (medido por test_campo_134, E8) -. AAhora: lo que salto EL
  juicio de la carga del form propuesto (el de CargaLoPuesto, una sola carga). De ello,
  lo de ESTE form y de lo puesto (su propiedad, la de su linea o su primer tramo); si hay
  algo, el form como se leyo: lo que salta ahora y antes no (EL de "lo que trae la
  edicion", Filtra; un segundo item con el MISMO valor malo se niega igual, medido: E12 -
  contarlos, teoria de los revisores, no cambiaba nada y se quito) lo trae este cambio y
  se niega (DSGN-253, con lo que dijo el lector). '' si no hay
  item, si nada nuevo salta, o si el form como se leyo tampoco cargaba. Solo en las de
  un item: las demas las juzga la tabla antes (DSGN-093) y su camino no cambia. }
function LoQueSaltaEnUnItem(var F: TFormEnEdicion; const ANombre: string;
  const AInfos: array of TValorPuesto; const AAhora: TArray<TIgnorada>): string;
var
  Valores: string;
  Nombres: TArray<string>; // el nombre en su linea de cada una (PropDeSuLinea)
  Saltadas, DeAntes: TArray<TIgnorada>;
begin
  Result := '';
  Valores := '';
  Nombres := [];
  for var I := 0 to High(AInfos) do
    if AInfos[I].SinJuez and EsClaveDeItem(AInfos[I].Prop) then
    begin
      Valores := Valores + (if Valores <> '' then ', ' else '') +
        MsgFmt(SF_DESIGNER_VALOR_PUESTO_FMT, [ANombre, AInfos[I].Prop, AInfos[I].Valor]);
      Nombres := Nombres + [PropDeSuLinea(AInfos[I].Prop)];
    end;
  if Valores = '' then
    Exit;
  Saltadas := [];
  for var Ig in AAhora do
    if LeidoEnElForm(Ig.Fichero, F.Dfm) then
      for var N in Nombres do
        if MismaClaveDePropiedad(Ig.Propiedad, N) or MismaClaveDePropiedad(Ig.Propiedad, PrimerTrozo(N, ['.'])) then
        begin
          Saltadas := Saltadas + [Ig];
          Break;
        end;
  if Length(Saltadas) = 0 then
    Exit;
  var Antes := JuicioDeLaCarga(F.Dfm, F.Doc.TextoDe(F.Doc.Leidas), F.Doc.Encoding, '', '', F.JuzgandoDesde);
  F.LeidoPorElJuez := F.LeidoPorElJuez + Antes.Leidos;
  if Antes.Fallo <> '' then
    Exit;
  DeAntes := [];
  for var Ia in Antes.Ignoradas do
    if LeidoEnElForm(Ia.Fichero, F.Dfm) then
      DeAntes := DeAntes + [Ia];
  // (EL de "lo que trae la edicion": TLoQueTraeLaEdicion.Filtra)
  // (y la clave de una saltada, la de todos: ClaveDeIgnorada)
  var Nuevas := TLoQueTraeLaEdicion.Filtra<TIgnorada>(Saltadas, DeAntes, ClaveDeIgnorada);
  if Length(Nuevas) > 0 then
    Result := MsgFmt(SR_DESIGNER_SET_ITEM_NO_CARGA_FMT, [Valores, Nuevas[0].Componente, Nuevas[0].Propiedad,
      Nuevas[0].Motivo]);
end;

{ EL CARGADOR de verdad (norma 6) para lo que la tabla no juzga: una propiedad
  que la clase guarda POR CODIGO (DefineProperties) se acepta sin hoja de tipo,
  y set la escribia sin saber si se leia (H2 de Hermes, 1.18.2, medido en
  produccion: FontColor = -65536 en un TEdit FMX -> "ok", y el form ya no
  cargaba: EReadError "Invalid property value"). Solo si alguna de AInfos va
  SinJuez: el form tal como quedaria, cargado como lo carga el designer
  (ComoLoEscribeElIde). '' si carga; la negativa si lo que no carga es UNA de
  esas propiedades de ANombre (DSGN-149, por las partes del error que da el
  ayudante en su idioma), o si falla por otra cosa y el form como se leyo SI
  carga (DSGN-158). Si tampoco cargaba antes, o no se pudo preguntar, el
  valor queda sin juzgar: '' y ANota lo dice (DSGN-159; un form que ya no
  cargaba por otra cosa no niega este set). }
function CargaLoPuesto(var F: TFormEnEdicion; const ANombre: string;
  const AInfos: array of TValorPuesto; out ANota: string): string;
var
  Escrito, ErrorAyudante, Valores: string;
  Sustituidas, Avisos, SinLeer: TArray<string>;
  Leidos: TArray<TLeidoPorElJuez>;
  Lectura: TIgnorada;
begin
  Result := '';
  ANota := '';
  Valores := '';
  for var I := 0 to High(AInfos) do
    if AInfos[I].SinJuez then
      Valores := Valores + (if Valores <> '' then ', ' else '') +
        MsgFmt(SF_DESIGNER_VALOR_PUESTO_FMT, [ANombre, AInfos[I].Prop, AInfos[I].Valor]);
  if Valores = '' then
    Exit;
  // EL juicio de la carga, UNA vez (JuicioDeLaCarga): ComoLoEscribeElIde es su proyeccion
  // sin lo que el lector salto, que las de un item necesitan (se cargaba dos veces el
  // mismo form: D1 de los revisores del cierre de la 1.34)
  var R := JuicioDeLaCarga(F.Dfm, F.Doc.TextoDe(F.Doc.Lines), F.Doc.Encoding, '', '', F.JuzgandoDesde);
  var Juicio := R.Fallo;
  ErrorAyudante := R.Error;
  Lectura := R.Parada;
  Leidos := (if Juicio = '' then R.Leidos else nil);
  // lo que leyo, para mirarlo otra vez antes de escribir (B5 rev6)
  F.LeidoPorElJuez := F.LeidoPorElJuez + Leidos;
  // carga: en un item, ademas, que el lector no salte lo puesto (C5)
  if Juicio = '' then
    Exit(LoQueSaltaEnUnItem(F, ANombre, AInfos, R.Ignoradas));
  // el lector NOMBRA uno de estos valores (las partes de su error, que da el
  // ayudante en su idioma): es el
  // ...por su Name a secas, tambien uno de un frame en linea (ANombre es su ruta),
  // y leyendo ESTE form: el de un ancestro o el fichero de un frame se llama
  // igual y no es este valor (C9 de la 1.28, medido: DSGN-149 de un claRed sano)
  var Suyo := ObjetoPorNombre(F.Doc, ANombre);
  if (Suyo <> nil) and LeidoEnElForm(Lectura.Fichero, F.Dfm) and MismoIdentificador(Lectura.Componente, Suyo.ObjName) then
    for var I := 0 to High(AInfos) do
      if AInfos[I].SinJuez and MismoIdentificador(AInfos[I].Prop, Lectura.Propiedad) then
        Exit(MsgFmt(SR_DESIGNER_SET_NO_CARGA_FMT, [ANombre, AInfos[I].Prop, AInfos[I].Valor,
          Lectura.Motivo]));
  // el ayudante no dijo nada (no se le dio el form - un literal que nombra un
  // fichero fuera de la jaula - o no contesto): no se juzgo, y se dice; se
  // escribia sin juzgar y sin decirlo
  if ErrorAyudante = '' then
  begin
    ANota := MsgFmt(SN_DESIGNER_SET_SIN_JUZGAR_FMT, [Valores, MsgCuerpo(Juicio)]);
    Exit;
  end;
  // fallo por otra cosa - otro componente, un error que no es del lector -:
  // el MISMO juez con el form como se leyo, como Guarda con el parser. Si ese
  // carga, lo rompe este cambio; si tampoco, ya no cargaba (y no niega)
  var Motivo := ErrorAyudante;
  var Antes := ComoLoEscribeElIde(F.Dfm, F.Doc.TextoDe(F.Doc.Leidas), F.Doc.Encoding, Escrito, Sustituidas,
    Avisos, SinLeer, Leidos, ErrorAyudante, Lectura, '', '', F.JuzgandoDesde);
  F.LeidoPorElJuez := F.LeidoPorElJuez + Leidos;
  if Antes = '' then
    Exit(MsgFmt(SR_DESIGNER_SET_ROMPE_CARGA_FMT, [Valores, Motivo]));
  ANota := MsgFmt(SN_DESIGNER_SET_SIN_JUZGAR_FMT, [Valores, MsgFmt(SF_DESIGNER_LECTOR_YA_NO_CARGABA_FMT,
    [IfThen(ErrorAyudante <> '', ErrorAyudante, MsgCuerpo(Antes))])]);
end;

end.
