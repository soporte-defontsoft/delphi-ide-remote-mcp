unit Lsp.Attributes;

{ EL DATO QUE FALTABA: que parametro de una tool es una ruta DE ESTE SERVIDOR.

  Los 200 parametros de las 38 tools los decidimos nosotros uno a uno, y nunca
  dejamos escrito lo mas basico de cada ruta: de quien es. En el esquema son
  todos un `string` igual, y la unica forma de distinguirlos era leerse la
  descripcion en prosa. Eso no lo puede hacer el servidor... y tampoco el
  agente, que ve `path` y `exe` sin nada que diga que una esta sujeta a la
  jaula y la otra no.

  Consecuencia medida el 2026-09-21: la decision de comprobar la jaula se
  tomaba a mano en ~60 sitios, de memoria y por quien escribiera la tool. De
  los cinco parametros de "destino que elige quien llama", tres comprobaban y
  dos no - y con el nodo de escritorio real, eso dejo que una llamada
  escribiera una captura del escritorio del operador FUERA de la jaula. No se
  le escapo a nadie: es que no habia donde declararlo.

  POR QUE UN SOLO MARCADOR Y NO UN ENUM. Lo midio David sobre el contrato
  vivo: de los 41 parametros que son rutas, 39 son NUESTRAS y solo DOS son de
  la maquina destino (delphi_paserver.exe y delphi_config.remotedir). El
  primer censo salio 37+2: delphi_config.path se quedo sin marca y sin
  comentario, y delphi_adb_linux.project llevaba una excepcion FALSA ("es
  un nombre") que su propia llamada a PathDenied desmiente. Los encontro
  la auditoria del 21-sep - exactamente la mina que la puerta central
  habria heredado. Con esa
  proporcion no hacen falta categorias: se marca lo nuestro, y lo que no lleva
  marca -las dos remotas, los nombres, el contenido- la puerta ni lo mira.
  Y la puerta ya la LEE (v1.0.14): ArgPathOutsideDenied, en Lsp.Guard, monta
  el mapa de marcas por RTTI desde el registro real de tools y aplica el
  suelo de la jaula a todo argumento marcado que sea una ruta absoluta.
  Ese mapa dio la cifra buena: 42 PARAMETROS vigilados, no 39. Hay 39
  marcas en el fuente, pero la de TDelphiFileParams.path la heredan cuatro
  tools - una marca, cuatro parametros del contrato. El censo de arriba
  contaba marcas. delphi_workspace publica el numero (jailedParams) y
  test_round45 lo fija: un suelo redundante que se vacia no rompe nada, asi
  que tiene que poder VERSE.

  Y POR QUE SE MARCA LO QUE SI ES (inclusion) Y NO LO QUE NO (exclusion): el
  21-sep se intento al reves, reconociendo las rutas por una lista de los
  parametros que llevan contenido. Tumbo un delphi_search con
  query="D:\Proyectos" - una consulta de busqueda que PARECE una ruta. Una
  lista de exclusion vale para REESCRIBIR, donde equivocarse es inocuo; para
  RECHAZAR hay que fallar abierto con lo que no conoces, y eso obliga a marcar
  lo que si.

  Que no se olvide de ponerla en un parametro nuevo lo vigila la bateria
  test_round45: si aparece un parametro cuya descripcion habla de una ruta y
  nadie lo ha clasificado, se pone en rojo. Vigila el contrato VIVO, asi
  que solo ve las tools que su settings.ini registra: por eso su workspace
  declara tambien un vault - sin el, las cinco vault_* (el unico registro
  condicional del repo) eran invisibles y sus 'path' quedaron sin
  clasificar hasta la auditoria del 21-sep. }

interface

type
  { Marca una propiedad de un *Params como una ruta del sistema de ficheros DE
    ESTE SERVIDOR, sujeta por tanto a la jaula del workspace.

    NO se marca: una ruta de la maquina destino (el target de PAServer), un
    NOMBRE que solo parece ruta, una mascara de ficheros, ni nada que lleve
    contenido. }
  RutaDelServidorAttribute = class(TCustomAttribute)
  end;

  { Azucar para escribirlo como los demas: [RutaDelServidor] }
  RutaDelServidor = RutaDelServidorAttribute;

  { Una ruta DEL SERVIDOR con la que la tool se ocupa ELLA de un valor
    RELATIVO: lo resuelve contra una base suya -delphi_config.path (la
    carpeta del proyecto, o una macro del IDE) y delphi_create.dir (una
    subcarpeta del proyecto)- o lo explica -delphi_test.project, donde un
    NOMBRE suelto es lo que da delphi_projects (TEST-005)-. En las demas, la
    puerta de entrada rechaza una relativa, la ultima de sus reglas: se
    resolvia contra la carpeta del PROCESO (quinta revision). }
  RutaRelativaAttribute = class(TCustomAttribute)
  end;

  RutaRelativa = RutaRelativaAttribute;

  { Una ruta DEL SERVIDOR que, con ciertos valores del parametro "command" de
    su tool, es lo que el PROYECTO DICE y no un sitio que la tool lea o
    escriba: la entrada que remove-unit / remove-searchpath / remove-project /
    remove-deployfile quitan de un .dpr, un .dproj, un .deployproj o un
    .groupproj. Con esos comandos el suelo
    de la jaula (ArgPathOutsideDenied) no la juzga -la tool juzga el
    PROYECTO, para escribir, y el nucleo no abre una ruta de fuera-, y sigue
    siendo [RutaDelServidor] para lo demas: la traduccion de las unidades
    virtuales y la forma larga, que es lo que la hace casar con lo escrito en
    el proyecto. Medido el 21-oct-2026: BUILD-050 pedia quitar una
    <DCCReference> de fuera y remove-unit la negaba (GUARD-002) por esa misma
    ruta, que nadie abre. Los comandos, separados por COMA: el censo del
    fuente (test_jaula_generica) lee los atributos de una propiedad hasta
    el primer ';'. }
  NombreSiComandoAttribute = class(TCustomAttribute)
  private
    FComandos: string;
  public
    constructor Create(const AComandos: string);
    property Comandos: string read FComandos;
  end;

  NombreSiComando = NombreSiComandoAttribute;

  { Una ruta DEL SERVIDOR cuyo NOMBRE, el ultimo tramo, puede llevar un
    comodin (* o ?): toma lo que case en su carpeta (V19 de la 1.23; David,
    17-oct-2026: "debemos permitir comodin form1.*"). La lleva el path de
    delphi_move y delphi_delete. Con un comodin en el nombre, la entrada juzga
    y alarga la CARPETA (CarpetaDelComodin, Lsp.Guard) y la tool juzga despues
    cada entrada que case; uno en una carpeta sigue siendo GUARD-024. Sin la
    marca, el suelo de la jaula negaba el comodin antes de llegar a la tool
    (medido el 25-oct-2026: test_mudanza R2, GUARD-024). }
  ComodinEnNombreAttribute = class(TCustomAttribute)
  end;

  ComodinEnNombre = ComodinEnNombreAttribute;

  { Marca un parametro de TEXTO que acepta un JSON (array u objeto) como
    valor: el deserializador se lo pasa como su texto JSON. Sin la marca, un
    array o un objeto donde va un texto es INVALID_PARAM: new=["a","b"] se
    escribia en el .pas tal cual, contestando OK (quinta revision). Lo lleva
    "edits", que es un array por contrato, y el esquema lo publica asi:
    array de objetos (UN lector: TMCPSchemaGenerator.AceptaJsonComoTexto).
    Con un tipo, el de sus elementos: [JsonComoTexto('string')] es una lista
    de textos ("paths" de delphi_git, 1.19.0); sin el, objetos. }
  JsonComoTextoAttribute = class(TCustomAttribute)
  private
    FItems: string;
  public
    constructor Create; overload;
    constructor Create(const AItems: string); overload;
    property Items: string read FItems;
  end;

  JsonComoTexto = JsonComoTextoAttribute;

  { Marca un parametro de TEXTO que es un NUMERO por contrato (una coordenada,
    una cuenta de lineas): el esquema lo publica como number y el
    deserializador acepta el numero y el texto (medido el 10-nov-2026). Como
    string, un cliente que valida contra el esquema negaba 152 antes de
    llamar ("152 is not of type 'string'": Hermes, 9 veces; C3 de
    cierre-final-1-29-1). UN lector: TMCPSchemaGenerator.PublicaComoNumero. }
  NumeroComoTextoAttribute = class(TCustomAttribute)
  private
    FConSigno: Boolean;
  public
    constructor Create; overload;
    { ...con signo ([NumeroComoTexto(CON_SIGNO)]): un numero que va hacia los
      dos lados, sin el minimum 0 de los demas (las muescas de la rueda de
      delphi_desktop, D19 de la 1.29.3: un cliente que valida no mandaba -2) }
    constructor Create(AConSigno: Boolean); overload;
    property ConSigno: Boolean read FConSigno;
  end;

  NumeroComoTexto = NumeroComoTextoAttribute;

const
  CON_SIGNO = True; // [NumeroComoTexto(CON_SIGNO)]: que se lea lo que dice

type

  { Marca un parametro que lleva CONTENIDO. LA REGLA, escrita una vez: lo que
    se escribe DENTRO de un fichero (old/new/content/code de las tools que
    editan, el texto de una nota del vault, los valores del disenador y de
    los estilos) o en un mensaje (de commit, de un informe), o lo que va a
    un programa de OTRA maquina, es contenido, y la expansion de ida de las
    unidades virtuales (ExpandVirtualDrives, Lsp.Mascara) no lo toca: srvd:\
    ahi es texto, y un old tiene que casar con el disco que delphi_read,
    designer get y vault_read ensenan TAL CUAL. Lo que no es ruta ni
    contenido se expande, y da igual. Aqui SI vale marcar la exclusion
    (vease arriba): equivocarse al reescribir no abre la jaula - lo marcado
    [RutaDelServidor] se juzga despues, ya expandido -, aunque si estropea
    lo escrito (un srvd:\ literal en un .dfm, el fallo que cerro esta marca).

    LA EXCEPCION DECLARADA: value, props y state de delphi_designer. El
    disenador expande el TEXTO de cada valor (PonEnMemoria, Lsp.DesignerEdit;
    el state de preview), porque un literal de ruta en un form tiene que
    funcionar en ejecucion y el agente ve las rutas como srvd:\ (delphi_list,
    el eco de set). El coste: un Caption o un Hint que empiece por srvd:\ a
    proposito se escribe con la letra real.

    Las claves 'tool|parametro' de las marcas son la lista declarada de la
    regla (MarcasDeParams, Lsp.Guard, el mismo recorrido que
    [RutaDelServidor]); test_paisaje vigila que la expansion viva en sus
    casas. Era una lista de NOMBRES (PARAMS_CON_CONTENIDO) para todas las
    tools a la vez: no alcanzaba a old_text/new_text de vault_patch ni a
    body/text, los apodos de message en delphi_report, nombraba un 'data'
    que ya no existia, y un value='srvd:\x' entre comillas o dentro de props
    llegaba tal cual al .dfm (B-9 del revisor 2, 10-oct-2026). }
  ContenidoAttribute = class(TCustomAttribute)
  end;

  Contenido = ContenidoAttribute;

  { Un parametro [Required] que tambien puede llegar por un ALIAS (la tabla de
    Lsp.PuertaDeLaLlamada.ApplyArgAliases: path por root en delphi_search y
    delphi_list...). El servidor lo sigue exigiendo - el binder mira [Required]
    DESPUES de aplicar el alias -, pero el esquema no lo publica como
    obligatorio: no sabe decir "root o path", y un cliente que valida el
    esquema cortaba llamadas que el servidor aceptaba (C2 de la 1.29.4: el
    puente de Hermes rechazo 101 llamadas a delphi_search y delphi_list, 42 de
    ellas con path). Lo lee TMCPSchemaGenerator.LlegaPorAlias, y
    test_alias_1294 vigila que todo [Required] con alias lo lleve. }
  ConAliasAttribute = class(TCustomAttribute)
  end;

  ConAlias = ConAliasAttribute;

implementation

constructor JsonComoTextoAttribute.Create;
begin
  inherited Create;
  FItems := 'object';
end;

constructor JsonComoTextoAttribute.Create(const AItems: string);
begin
  inherited Create;
  FItems := AItems;
end;

constructor NumeroComoTextoAttribute.Create;
begin
  inherited Create;
  FConSigno := False;
end;

constructor NumeroComoTextoAttribute.Create(AConSigno: Boolean);
begin
  inherited Create;
  FConSigno := AConSigno;
end;

constructor NombreSiComandoAttribute.Create(const AComandos: string);
begin
  inherited Create;
  FComandos := AComandos;
end;

end.
