{ El formato de la salida del nodo de escritorio, en UN sitio: lo ESCRIBE el
  nodo (src\DesktopNode) y lo LEE el servidor (Lsp.RemoteRun,
  Mcp.Tools.Desktop). Se incluye dentro de una seccion const, como
  NodeKey.inc. Estaba compuesto a mano en cinco sitios (revision del
  26-sep-2026). }
  NODO_CAPTURA = 'CAPTURE=';           // CAPTURE=<ruta del png>
  { ...que el nodo deja junto a el con ESTE nombre: el servidor lo pide en el mismo
    viaje que la salida, antes de leer la linea (Q2 de la 1.40) }
  NODO_FICHERO_DE_LA_CAPTURA = 'captura.png';
  { ...y el tamano del escritorio cuando la imagen que deja es mas pequena que el (la
    pidio reducida: NODO_OPCION_ANCHO); sin la linea, el de la imagen (Q2 de la 1.40) }
  NODO_TAMANO = 'SCREEN=';             // '  SCREEN=<ancho> <alto>'
  { ...y que trozo es cuando no es entero (NODO_OPCION_TROZO, NODO_OPCION_VENTANA); sin
    la linea, la imagen es el escritorio entero aunque se pidiera un trozo: la ventana no
    esta o cae fuera, y el servidor dice por que }
  NODO_TROZO = 'CROP=';                // '  CROP=<x> <y> <ancho> <alto>'
  NODO_NO_PUDE = 'Could not capture:'; // Could not capture: <motivo>
  { ...y detras, si fue Windows quien dijo que no, SU codigo: el servidor
    juzga por el (ERROR_ACCESS_DENIED = sesion bloqueada o sin escritorio),
    no por la frase, que sale en el idioma del destino (V85 de la 1.23.1) }
  NODO_CODIGO_WIN = 'WINERR=';         // '  WINERR=<codigo de Windows>'
  NODO_VENTANAS = 'visible windows:';  // '  <n> visible windows:' abre la lista
  NODO_VENTANA = 'WINDOW ';             // '  WINDOW x y ancho alto <titulo>'
  { Lo que cambio en la pantalla con el gesto (W23 de la 1.35): el nodo compara la
    captura de antes con la de despues y lo dice detras de la de despues. Sin la
    linea, no se midio (una captura por el respaldo, una que no se lee) }
  NODO_CAMBIO = 'CHANGED=';             // '  CHANGED=<pixeles> x y ancho alto'
  { Lo que el nodo dice en CADA arranque, por su id del catalogo (Mld.Textos,
    todos SN_): cabecera, librerias, escala, "listo". El servidor lo quita de
    la respuesta de un gesto que salio bien (Lsp.RemoteRun.SalidaParaElAgente,
    1.20: ~1.300 caracteres repetidos en cada tap, medido en Hermes). Un
    mensaje nuevo que se diga en cada arranque se anade AQUI; el que no este,
    se ensena (falla contando de mas, nunca de menos). test_catalogo lo vigila. }
  // (NODE-031 y NODE-047: la escala que mide el nodo donde el escritorio no la
  // da, en cada arranque en Plasma, hermanas de NODE-030; R8 de la 1.29; NODE-059,
  // el cgroup del nodo Linux, que se decia sin etiqueta: B2 de la 1.31)
  NODO_RUTINA = 'NODE-002 NODE-003 NODE-004 NODE-017 NODE-020 NODE-024 ' +
    'NODE-026 NODE-027 NODE-029 NODE-030 NODE-031 NODE-032 NODE-036 NODE-047 NODE-059 ' +
    'NODE-060 NODE-061';
  { El uso de consola del nodo (y sus lineas de continuacion): nunca al
    agente. Un agente lo tomo por comandos de la tool (command=tecla, escribe;
    Hermes, 16-oct-2026). }
  NODO_USO = 'NODE-016 NODE-041';
  { Las ORDENES que el servidor le da al nodo: una palabra y lo suyo detras
    (sin palabra, 'x y' es un clic). Las compone Mcp.Tools.Desktop y las leen
    los dos escritorios del nodo, el de Windows y el de Linux: estaban a mano
    en los tres (forma 17 de la 1.26). }
  { Y delante de la orden, COMO quiere el servidor la captura: la reduce el nodo, a lo
    que el agente va a ver, en vez de viajar entera para encogerla aqui (con una foto
    de fondo son 8 MB contra 1; Q2 de la 1.40) }
  NODO_OPCION_ANCHO = '--ancho=';      // --ancho=<pixeles como mucho>
  { ...y, si el agente no dijo cuanto, tampoco mas de esta superficie (AnchoQueCabe) }
  NODO_OPCION_PIXELES = '--pixeles=';  // --pixeles=<ancho por alto, como mucho>
  { ...y el trozo que va a ver (region=, o la ventana de window=): recortarlo aqui era
    traer la pantalla entera para quedarse con 30 KB, 2,4 s contra 0,8 en el Zorin }
  NODO_OPCION_TROZO = '--trozo=';      // --trozo=<x> <y> <ancho> <alto>
  NODO_OPCION_VENTANA = '--ventana=';  // --ventana=<parte de su titulo> (TituloCasa)
  { ...o el trozo en el que el agente midio el gesto (su frame): se le devuelve ESE, y si
    el gesto cambio algo fuera de el, la ventana que lo contiene, y si tambien fuera de
    ella, el escritorio entero. Se le devolvia siempre entero y encogido, y no se leia:
    pedia otra captura tras cada gesto (25 de las 66 llamadas de una sesion, 28-dic-2026) }
  NODO_OPCION_MISMO = '--mismo=';      // --mismo=<x> <y> <ancho> <alto>
  { ...o, de lo que se teclea sin decir sobre que imagen, la ventana que tiene el foco: ahi van
    las teclas. Volvia el escritorio entero, y un modelo que siguio midiendo en el, encogido,
    le dio al boton de al lado (28-dic-2026) }
  NODO_MISMO_FOCO = 'foco';            // --mismo=foco
  { ...y ESE trozo, al ancho de la imagen en la que midio: gasta lo que el eligio y lo que
    midio en una imagen vale en la siguiente. Lo demas, a NODO_OPCION_ANCHO }
  NODO_OPCION_ANCHO_MISMO = '--ancho-mismo='; // --ancho-mismo=<pixeles>
  { Sin orden, el nodo mira el escritorio entero, manos incluidas, y cuenta lo que ve:
    es lo que pide status. mira es la captura sola. }
  NODO_ORDEN_MIRA = 'mira';
  NODO_ORDEN_VENTANAS = 'ventanas';    // ensenar las ventanas
  NODO_ORDEN_ESCRIBE = 'escribe';      // escribe x y <texto>: pulsa y teclea
  NODO_ORDEN_TEXTO = 'texto';          // texto <texto>: teclea donde este el foco
  NODO_ORDEN_TECLA = 'tecla';          // tecla [modificadores] <tecla>
  NODO_ORDEN_ALTAB = 'altab';          // Alt+Tab (desde la consola del nodo)
  { arrastra x1 y1 x2 y2 [espera [x y]...]: pulsa en x1 y1, se queda quieto espera ms
    (sin ella o con 0, PAUSA_BOTON_ABAJO), pasa por cada x y de detras, en orden, y
    suelta en x2 y2 (holdms y via de la tool: A2 de la 1.36) }
  NODO_ORDEN_ARRASTRA = 'arrastra';
  NODO_ORDEN_DOBLE = 'doble';          // doble x y: dos pulsaciones seguidas, el doble clic (C1 de la 1.29.1)
  { rueda x y n: lleva el puntero alli y gira la rueda n muescas, positivo
    hacia abajo y negativo hacia arriba (D19 de la 1.29.3: una lista larga no
    se recorria sin arrastrar el pulgar de su barra). Con su tope, que miran
    los dos lados: el servidor lo dice al negarse y el nodo no pasa de el. }
  NODO_ORDEN_RUEDA = 'rueda';
  NODO_RUEDA_MAX = 50;
  { type en Linux: lo que tarda el nodo en CADA pulsacion (la tecla abajo, su
    pausa, arriba y otra pausa: Mld.Eis.TManos.Escribir; un caracter por tecla
    muerta son dos). Lo miran los dos lados: el nodo hace con el sus pausas y el
    servidor alarga por el texto el plazo del nodo, y topa el texto a lo que cabe
    en el tope de remote-run (F4 de la 1.30.1: con 60 s fijos, ~830 caracteres
    lo pasaban, el cerrojo se soltaba con el nodo tecleando y el "call again"
    lanzaba otro nodo encima) }
  NODO_MS_POR_TECLA = 70;
  { pasa x y: lleva el puntero alli SIN pulsar ni teclear y espera lo que tarda
    un tooltip (D20 de la 1.29.3: el tooltip decia que boton era, y solo se
    veia DESPUES de pulsarlo) }
  NODO_ORDEN_PASA = 'pasa';
  { sube <titulo>: trae al frente la primera ventana de la lista cuyo titulo
    contiene <titulo> (Lsp.TextoDelNodo.TituloCasa, el juez de window=) y le da
    el foco (sesion de Opus en la VM, 30-nov-2026: una ventana de otro tapaba la
    de la app) }
  NODO_ORDEN_SUBE = 'sube';
  { Las teclas por su codigo evdev (linux/input-event-codes.h: una POSICION del
    teclado, la misma en toda distribucion) que nombran los dos lados en Linux:
    los modificadores que manda la tool en "tecla" y las que el nodo pulsa por
    su cuenta (el nivel de un caracter, el salto de type, Alt+Tab, la vista de
    ventanas). Estaban escritas en el servidor y en el nodo (J19 del revisor
    del paisaje de la 1.28). }
  EVDEV_TAB = 15;                      // KEY_TAB
  EVDEV_INTRO = 28;                    // KEY_ENTER: un salto de linea de type
  EVDEV_CTRL = 29;                     // KEY_LEFTCTRL
  EVDEV_MAYUS = 42;                    // KEY_LEFTSHIFT: el nivel 1 de un caracter
  EVDEV_ALT = 56;                      // KEY_LEFTALT
  EVDEV_ALTGR = 100;                   // KEY_RIGHTALT: el nivel 2 (@, #, ~...)
  EVDEV_SUPER = 125;                   // KEY_LEFTMETA
  { Y la salida de un TRABAJO del lanzador (src\RunJob): la escribe
    McpRunJob y la lee Lsp.RemoteRun. Estaban a mano en diecinueve sitios
    del lanzador y dos del servidor (28-sep-2026). }
  JOB_ENV = '___ENV=';                 // la primera: ___ENV=<1|0>|<lo anadido>
  { ...con sus dos campos: si hay entorno grafico y el separador. Estaban a
    mano en el escritor y en el lector (WHEN SEEN de F1 de la 1.29) }
  JOB_ENV_GRAFICO = '1';
  JOB_ENV_SIN_GRAFICO = '0';
  JOB_ENV_SEP = '|';
  { ...y en Windows, lo anadido es la SESION en la que corre el lanzador:
    win:<n>, y la 0 es la de los servicios, sin escritorio. La leia
    Lsp.RemoteRun con un Substring(4) a mano (forma 17 de la 1.26). }
  JOB_ENV_WIN = 'win:';
  JOB_RC = '___RC=';                   // la ultima: ___RC=<codigo de salida>
  { ...y ese codigo cuando una SENAL mato al programa (Linux): la base mas su
    numero, como el shell. La escribe McpRunJob (WTERMSIG) y la lee
    Lsp.RemoteRun.PonSenal (RUN-036, A6 de la 1.29.3); las senales de Linux
    van de 1 a 64 (SIGRTMAX). El 128 estaba a mano en los dos (revisor del
    paisaje de la 1.29.3) }
  JOB_RC_SENAL_BASE = 128;
  JOB_RC_SENAL_MAX = 64;
