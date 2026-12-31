{ El formato de la salida de los renderizadores de forms, en UN sitio: lo
  ESCRIBEN DelphiFormRenderVcl/DelphiFormRenderFmx (FormRender.Comun.Responde)
  y lo LEE el servidor (Lsp.FormRender.LeeRespuestaDeRender). Se incluye dentro de una
  seccion const, como NodeProtocolo.inc. Una linea por clave, 'CLAVE=valor';
  las repetibles (IGNORED, WARNING) salen tantas veces como haga falta; el
  resto una vez. Lo que empieza por '#' es traza (--verbose) y no se lee. }
  FR_PROTOCOL = 'PROTOCOL=';     // PROTOCOL=<FR_PROTOCOLO_VERSION>, lo primero que escribe: un ayudante y un servidor
                                 // de versiones distintas no se entienden, y sin decirlo se leerian mal (V25)
  // Se sube al cambiar una clave de aqui o un argumento del ayudante (test_paisaje lo vigila)
  FR_PROTOCOLO_VERSION = 24; // la 6: --set (B2 de la 1.28); la 7: <pintada> en BOX= (B11); la 8: BYCODE= (C9);
                            // la 9: los VALORES de abajo como constantes (C2-3 de la 1.28; en el cable, los mismos);
                            // la 10: --scale y SCALE= (C2 de la 1.29); la 11: el estilo none y windows
                            // y la fidelidad canvas como constantes (DH4 de la 1.29; en el cable, los mismos);
                            // la 12: los separadores de NONVISUALS= como constantes (B-I18 de la 1.29; en el
                            // cable, los mismos); la 13: --bplsuffix (F1-2 de la 1.29); la 14: los separadores
                            // de los demas valores como constantes (WHEN SEEN de F1 de la 1.29; en el cable, los
                            // mismos); la 15: --new (A16 de la 1.29.1); la 16: --boxes CON --out, las cajas y la
                            // imagen del mismo render (preview component=, D7 de la 1.29.3): un ayudante de la 15
                            // daria las cajas sin la imagen; la 17: REQUIRES= y NOTASKED= con --askeditors (las
                            // unidades que piden los editores de seleccion), PARENTOF=, --textprops y --removed
                            // (insert y delete de la 1.32.0); la 18: --serve, END= y RECYCLE= (el juez vivo, P3 de la
                            // 1.32.0); la 19: --orders, ORDER= de cada componente (el aplanado, P5 de la 1.32.0);
                            // la 20: ALIGNED=, el Align cargado de cada control (B4 del revisor de la 1.32.0); la 21:
                            // ALIGNED= dice en la VCL si es de ventana o grafico (revisor del diff de la 1.32.0, P4);
                            // la 22: --component repetido, ORDER=, UNSTORED=, BYCODE= y PARENTOF= de CADA uno (el
                            // juicio de una tanda de set en UNA carga, F2 de la 1.35): uno de la 21 se quedaba con
                            // el ultimo; la 23: --new y --dropped repetidos, un insert de varios en UNA carga
                            // (insert items=, 1.38), NOTSET=, UNDONE= y --unplaced: uno de la 22 se quedaba con
                            // el ultimo; la 24: PLACED=, COVEREDBY= y NOTSHOWN= (1.41)
  // Los interruptores del ayudante, aqui tambien: los compone el servidor
  // (Lsp.FormRender.ComponeOrdenDeRender) y los lee el ayudante
  // (FormRender.Comun.ParseaArgumentos). Se escribian a mano en los dos lados
  // (R6 del revisor del paisaje de la 1.27); la 5 no cambia ninguno
  FR_ARG_PATH = '--path';
  FR_ARG_OUT = '--out';
  FR_ARG_STYLE = '--style';
  FR_ARG_COMPONENT = '--component';
  FR_ARG_BDS = '--bds';
  FR_ARG_BDSROOT = '--bdsroot';
  // --bplsuffix 370: el sufijo de los paquetes de ESA instalacion, el que mide el servidor del
  // dcc32<sufijo>.dll de su bin (Lsp.Discovery.SufijoDelCompilador). El ayudante lo deducia del
  // numero de --bds, y solo coincide desde Delphi 13: el 12 es BDS 23.0 y sus paquetes, 290 (F1-2)
  FR_ARG_BPLSUFFIX = '--bplsuffix';
  FR_ARG_KNOWNFILE = '--knownfile';
  FR_ARG_PACKAGES = '--packages';
  FR_ARG_FIDELITY = '--fidelity';
  FR_ARG_ROOT = '--root';
  FR_ARG_STATE = '--state';
  // --set Componente.Propiedad=Valor (repetible), con --writeback: lo que puso el
  // agente, aplicado sobre el form YA CARGADO antes de escribirlo, como el IDE lo
  // pone en el componente desde el Inspector (B2 de la 1.28)
  FR_ARG_SET = '--set';
  FR_ARG_NONVISUAL = '--nonvisual';
  FR_ARG_WRITEBACK = '--writeback';
  // --dropped <Nombre>, con --writeback: el que se acaba de soltar. --new y --dropped, repetidos,
  // son un insert de varios (1.38): --new en el orden en que se piden, y cada uno se suelta
  // (--dropped) y recibe lo suyo (--set) antes del siguiente
  FR_ARG_DROPPED = '--dropped';
  // --new <Nombre>, con --writeback: el que acaba de crear su constructor (insert, no
  // set parent=): lo que el texto no trae lo dio el, a 96 PPI, y el disenador lo
  // escala al soltarlo (A16 de cierre-final-1-29-1)
  FR_ARG_NEW = '--new';
  // --unplaced <Nombre>.place=<ejes> (repetible), con --new: los ejes (FR_EJE_X, FR_EJE_Y) en los que
  // el agente no pidio sitio para uno nuevo; alineado a ese lado, va detras de los que ya hay (1.38).
  // La forma de un --set (PuestaDeRuta)
  FR_ARG_UNPLACED = '--unplaced';
  FR_SIN_SITIO = 'place';
  FR_EJE_X = 'X';
  FR_EJE_Y = 'Y';
  FR_EJE_NINGUNO = '-';
  // --askeditors on, con --writeback y --component: pregunta a los editores de seleccion de su
  // clase lo que piden (REQUIRES=, NOTASKED=), y de la de cada otro --component, con su nombre.
  // Lo componen insert y el cambio de clase (D8 de la 1.35), que ponen una clase nueva en el form:
  // es codigo de diseno de terceros, y un set de una propiedad no lo necesita (revisor de la 1.32.0)
  FR_ARG_ASK_EDITORS = '--askeditors';
  // --classgroup <grupo>, con --askeditors: el %CLASSGROUP de la unidad del form, lo que el IDE da
  // por ActiveClassGroup a sus editores. Solo viaja el neutro, la constante (el servidor lo elige: lo
  // que escribe el .pas no va a la linea; revisor de la 1.32.0); sin el, el del marco del ayudante
  FR_ARG_CLASS_GROUP = '--classgroup';
  FR_GRUPO_NEUTRO = 'System.Classes.TPersistent';
  // --textprops <ruta>,<ruta>,..., con --dropped de uno no visual: las propiedades que el agente puso
  // y viajan en el TEXTO del form (una cadena, un bloque), con su ruta como la escribe el form
  // (UpdateOptions.UpdateTableName) y su primer tramo publicado: el ayudante rehace el soltado por su
  // constructor y se las copia del leido, la hoja. Sin ellas se perdian al rehacerlo (cierre de la
  // 1.32.0, L1)
  FR_ARG_TEXT_PROPS = '--textprops';
  // --removed <ruta>, con --writeback: el que el agente BORRA (delete). El ayudante lo libera en el
  // form ya cargado, como lo quita el disenador: al irse avisa a los demas (Notification opRemove) y
  // ellos hacen lo suyo - un boton cuya Action se va se queda su Caption y su Hint, que ya no da la
  // accion, y el vecino alClient de un alTop que se va se realinea -. Lo que escribe es el CON del
  // borrado para LoQueHizoEnOtros (K15 del cierre de la 1.32.0)
  FR_ARG_REMOVED = '--removed';
  FR_ARG_CONVERT = '--convert';
  FR_ARG_UNREADABLE_CLASSES = '--unreadableclasses';
  FR_ARG_BOXES = '--boxes';
  // --orders, con --writeback: ORDER= de CADA componente del form (la raiz por su nombre, lo de dentro
  // de un frame en linea por su ruta), no solo del de --component. El aplanado (P5 de la 1.32.0) coloca
  // ahi lo que el escritor no da de toda la cadena (los eventos: el ayudante no tiene su codigo)
  FR_ARG_ORDERS = '--orders';
  FR_ARG_TIMEOUT = '--timeout';
  FR_ARG_PACKAGES_TIMEOUT = '--packagestimeout';
  FR_ARG_VERBOSE = '--verbose';
  // --serve, SOLO: el JUEZ VIVO (P3 de la 1.32.0). El ayudante prepara su proceso UNA vez (DPI,
  // ventana oculta, guardas, lo estandar) y atiende peticiones por su entrada: una por linea, un
  // array JSON con los argumentos de siempre, y cada respuesta acaba en END=<codigo>. Los paquetes
  // que cargue se quedan cargados. Sin entrada (EOF), sale. Solo para los juicios de una edicion
  // (--writeback): no pintan ni ponen un estilo global. Medido: de cada juicio de un form FMX de
  // 180 KB, el ayudante entero eran 1,0-2,4 s y el form 0,6
  FR_ARG_SERVE = '--serve';
  // --scale <porcentaje>: la escala de pantalla de Windows a la que se pinta (C2 de la 1.29). Lo que
  // hace cada marco con ella es SU juez: la VCL, ScaleForPPI (lo que hace un form al cambiar de
  // monitor, WMDpiChanged, y que no toca un form con Scaled = False); FMX, la escala forzada de la
  // ventana (TWinWindowHandle.SetForcedScaleForForm) y el bitmap a esa escala. Por debajo de 100 no
  // hay: FMX no fuerza menos de 1 y la VCL no escala por debajo de 96 PPI fuera del disenador
  // (cMinVCLPPIValue). Por arriba, lo que deja la escala personalizada de Windows (500 %)
  FR_ARG_SCALE = '--scale';
  FR_ESCALA_MIN = 100;
  FR_ESCALA_MAX = 500;
  FR_ARG_SI = 'on';              // el valor de un interruptor si/no que compone el servidor
  FR_ARG_NO = 'off';
  { Los VALORES de los argumentos y las claves que escriben y leen los dos lados:
    estaban a mano en el servidor y en los renderizadores (C2-3 del revisor del
    paisaje de la 1.28) }
  FR_AUTO = 'auto';              // --root, --fidelity, --packages: lo decide el ayudante
  FR_RAIZ_FORM = 'form';         // --root y ROOT=: una form (o un modulo de datos)
  FR_RAIZ_FRAME = 'frame';       // ...o un frame
  FR_FIDELIDAD_WINDOW = 'window'; // --fidelity y FIDELITY=: la ventana pintada de verdad
  FR_FIDELIDAD_PRINT = 'print';  // ...o por WM_PRINT (la sesion 0, sin escritorio)
  FR_FIDELIDAD_CANVAS = 'canvas'; // ...o el lienzo de FMX: FIDELITY=canvas (<su clase>)
  { --style: los nombres que no son un fichero ni una plataforma del designer;
    estaban a mano en el servidor y en los dos (DH4 del revisor del paisaje de
    la 1.29). Se leen sin mayusculas }
  FR_ESTILO_NINGUNO = 'none';    // sin estilo: el del designer (VCL sin .vsf; FMX, el de Windows)
  FR_ESTILO_WINDOWS = 'windows'; // FMX: el de Windows, sin StyleBook
  FR_PAQUETES_NINGUNO = 'none';  // --packages: sin los paquetes de diseno del IDE
  FR_PAQUETES_TODOS = 'all';     // ...o todos
  FR_CONVIERTE_TEXTO = 'text';   // --convert: a texto
  FR_CONVIERTE_BINARIO = 'binary'; // ...o a binario
  FR_CAPTURE = 'CAPTURE=';       // CAPTURE=<ruta del png> (la misma clave que el nodo de escritorio)
  FR_SIZE = 'SIZE=';             // SIZE=<ancho>x<alto> del png
  FR_DPI = 'DPI=';               // DPI=96: el proceso no es consciente del DPI (la maquina no cuenta; la escala
                                 // del png la dice SCALE=)
  FR_SCALE = 'SCALE=';           // SCALE=<pixeles>/<unidades>: cuantos pixeles del png (y de RECT=) por cuantas
                                 // unidades del fichero. VCL: el PPI del form al pintarlo / el del fichero
                                 // (PixelsPerInch; uno a 120 con un .vsf se pinta a 96: 96/120); FMX, el
                                 // --scale / 100. 100/100 = un pixel por unidad
  FR_ROOT = 'ROOT=';             // ROOT=<Nombre>:<Clase>:<form|frame>
  FR_FIDELITY = 'FIDELITY=';     // FIDELITY=window (pintada real, sesion interactiva) | print (WM_PRINT, sesion 0) | canvas (FMX)
  FR_SESSION = 'SESSION=';       // SESSION=<id de sesion de Windows> (0 = servicio)
  FR_PACKAGES = 'PACKAGES=';     // PACKAGES=<cargados>/<conocidos> de diseno del IDE (0/0 = no hicieron falta)
  FR_PACKAGE_FAILED = 'PACKAGEFAILED='; // PACKAGEFAILED=<bpl>: <por que>, uno por paquete instalado que no se deja cargar
                                 // fuera del IDE (repetible): sus clases salen sustituidas y SI estan instaladas (1.41)
  FR_PHASE = 'PHASE=';           // PHASE=<FR_FASE_*> al empezar y al acabar los paquetes del IDE: de un ayudante que
                                 // el servidor para, su ultima fase dice si se paro cargandolos (1.26)
  FR_FASE_PAQUETES = 'packages';
  FR_FASE_FORM = 'form';
  FR_COMPONENTS = 'COMPONENTS='; // COMPONENTS=<n> leidos de la raiz
  FR_SUBSTITUTED = 'SUBSTITUTED='; // SUBSTITUTED=<TClase,TClase> que no existen en ningun paquete (sustituto rosa con el nombre)
  FR_IGNORED = 'IGNORED=';       // IGNORED=<de quien>|<fichero que leia>|<error que se salto, EN PARTES> (repetible;
                                 // FR_PARTES_SEP; el fichero, el de un frame o un ancestro si fue ahi: 1.26): <de quien> =
                                 // FR_ORIGEN_LECTOR si la excepcion era del lector (EFilerError, EParserError: el
                                 // fichero), o la clase de la excepcion si la lanzo el codigo de un componente al
                                 // crearlo o nombrarlo (IBX sin gds32.dll, un AV de un bpl: no es del fichero, que se
                                 // sepa; corpus 18-oct-2026). La de un SETTER llega envuelta en EReadError: del lector.
                                 // SIN fichero: no fue al leer - lo dijo un padre al soltarsele un control con el form
                                 // ya cargado (FormRender.Vcl.AdoptaLosNuevos; su lector, Lsp.FormRender.EsDeAlSoltarlo)
  FR_ORIGEN_LECTOR = 'reader';   // el <de quien> de un IGNORED= del propio lector
  FR_ORIGEN_FRAME_CICLICO = 'framecycle'; // ...y el de un frame que se contiene a si mismo: es del fichero (RENDER-026)
  FR_NONVISUAL = 'NONVISUAL=';   // NONVISUAL=<n> iconos de no visuales dibujados (solo con --nonvisual on)
  FR_NONVISUALS = 'NONVISUALS='; // NONVISUALS=<Nombre:Clase,...> los no visuales de la raiz, se dibujen o no: el
                                 // agente necesita saber que existen aunque no los vea (David, 7-oct-2026)
  FR_RECT = 'RECT=';             // RECT=<Nombre>=<izq>,<arriba>,<ancho>,<alto> del componente pedido, en pixeles del png
                                 // (a unidades del fichero, con SCALE=)
  FR_COVERED_BY = 'COVEREDBY=';  // COVEREDBY=<ruta>,<ruta>...: lo que se pinta encima del componente pedido y lo tapa
                                 // ENTERO, su hermano o el de uno de los suyos hacia arriba (la VCL; en FMX lo dicen
                                 // las cajas). Sin la clave, algo de el se ve (1.41)
  FR_NOT_SHOWN = 'NOTSHOWN=';    // NOTSHOWN=<ruta>|<estado>: el, o uno de los suyos hacia arriba, no se pinta (una pagina
                                 // que no es la activa), y el --state que lo ensena (la VCL; 1.41)
  FR_ESTADO_SEP = '|';           // ...entre los dos
  FR_STYLE = 'STYLE=';           // STYLE=<que estilo se aplico y de donde>
  FR_WARNING = 'WARNING=';       // WARNING=<aviso> (repetible)
  FR_PARTIAL = 'PARTIAL=';       // PARTIAL=<ancestro o fichero> sin el que se leyo el form (repetible): el
                                 // juez del orden no juzga un form a medias (revisor 6 del 3.11, A2)
  FR_READ = 'READ=';             // READ=<sha256>|<ruta> de un fichero que leyo para cargar el form - un
                                 // ancestro, un frame, el .pas de la cadena - (repetible): el servidor lo
                                 // vuelve a mirar antes de escribir lo juzgado (B5 rev6, 1.18.2)
  FR_WRITTEN = 'WRITTEN=';       // WRITTEN=<una linea del form como lo guarda el IDE> (repetible, con sus
                                 // blancos; --writeback on: el juez del orden, 3.11 de la 1.18.0)
  FR_ALIGNED = 'ALIGNED=';       // ALIGNED=<ruta>=<Align> con --writeback (repetible): el Align de cada control como lo
                                 // tiene su clase CARGADA - tambien el que el form no escribe por ser su valor por
                                 // defecto (un TSplitter alLeft, un TStatusBar alBottom) -; los de ninguno no salen.
                                 // El orden a la vista de los alineados agrupa por el (B4 del revisor de la 1.32.0).
                                 // En la VCL, ALIGNED=<ruta>=<Align>,<FR_ALIGNED_VENTANA|FR_ALIGNED_GRAFICO>: si su
                                 // clase CARGADA desciende de TWinControl; el escritor guarda los graficos delante
                                 // y el servidor coloca por su posicion a uno de un grupo mixto (P4 del revisor del
                                 // diff de la 1.32.0: lo decia la tabla, y una clase sin fuente no contaba)
  FR_ALIGNED_VENTANA = 'window';
  FR_ALIGNED_GRAFICO = 'graphic';
  FR_ORDER = 'ORDER=';           // ORDER=<Nombre>=<prop>,<prop>,... con --writeback y --component (con --orders, uno por componente): las
                                 // propiedades publicadas de SU clase en el orden en que las escribe TWriter
                                 // (GetPropInfos). El servidor coloca ahi lo que el escritor no puede dar:
                                 // lo de UNAPPLIED= y lo que su lector salto (1.22.1)
  FR_UNSTORED = 'UNSTORED=';     // UNSTORED=<Nombre>=<prop>,<prop>,... con --writeback y --component: las
                                 // publicadas que SU clase declara stored False (la constante, como la lee
                                 // TypInfo): TWriter no las escribe nunca por su nombre, y lo que el form
                                 // guarda de ellas va en otras (en FMX, Width y Height van en Size). El
                                 // servidor no las da por "el valor de la clase" (1.22.1)
  FR_BYCODE = 'BYCODE=';         // BYCODE=<Nombre>=<prop>,<prop>,... con UNSTORED=: lo que SU clase (y sus
                                 // subobjetos, por su ruta) define POR CODIGO (DefineProperties) sin con que
                                 // escribirlo - TWriter no lo escribe nunca por su nombre y su lector lo pone
                                 // donde quiere (en FMX, FontColor y Font.Size de un TEdit van a TextSettings).
                                 // El servidor dice donde quedo, no "el valor de la clase" (C9 de la 1.28)
  FR_REQUIRES = 'REQUIRES=';     // REQUIRES=<Nombre>=<unidad>,<unidad>,... con ORDER=: lo que piden por
                                 // RequiresUnits los editores de seleccion registrados para SU clase o una
                                 // antecesora (los tipos de sus eventos). El IDE las pone en el uses al
                                 // soltarlo, ademas de la unidad de su clase: insert las anade (1.32.0)
  FR_NOT_ASKED = 'NOTASKED=';    // NOTASKED=<Nombre>=<editor>:<clase>,... con REQUIRES=: los editores de
                                 // seleccion que no se dejaron preguntar (lanzaron al crearlos o al
                                 // preguntarles), con la clase para la que se registraron (FR_EDITOR_CLASE_SEP)
  FR_PARENT_OF = 'PARENTOF=';    // PARENTOF=<Nombre>=<su padre> con ORDER=, solo si su clase dice HasParent: el
                                 // componente vive DENTRO de otro (GetParentComponent, tras leerlo donde lo pone el
                                 // fichero), vacio si no quedo en ninguno - un TField en un dataset, un enlace de
                                 // LiveBindings en su TBindingsList, un objeto FMX en el form. insert no pone en la
                                 // raiz un no visual cuyo padre no es ella (1.32.0)
  FR_NOT_SET = 'NOTSET=';        // NOTSET=<Componente.Prop> (repetible), con ERROR=: la de un --set que no se dejo
                                 // poner sobre el form cargado, un evento o una referencia a otro modulo (1.38)
  FR_UNDONE = 'UNDONE=';         // UNDONE=<Componente.Prop> (repetible): la de un --set que OTRO --set de despues
                                 // dejo con otro valor (dos TRadioButton marcados, 1.38)
  FR_PLACED = 'PLACED=';         // PLACED=<Componente.Prop> (repetible): el sitio de un --set de uno de varios
                                 // hermanos con el mismo Align, puestos todos a la vez: dice su ORDEN, y el valor
                                 // que queda es el que le da su Align (1.41)
  FR_UNAPPLIED = 'UNAPPLIED=';   // UNAPPLIED=<valor> (repetible): lo que el lector leyo y NO pudo aplicar, el
                                 // nombre del metodo de un evento (no hay codigo) o una referencia a un
                                 // componente que no resolvio en el form (la de otro modulo). El escritor no
                                 // lo escribe, y el servidor conserva esa linea (1.22.1)
  FR_BOX = 'BOX=';               // BOX=<ruta>|<clase>|<ruta del padre>|<x>,<y>,<ancho>,<alto>|<visible 0|1>|<contenido>|
                                 // <fichero>|<ruta en el fichero> (repetible; --boxes): cada control, donde queda de
                                 // verdad, en coordenadas del form (V74, V24); <contenido>, x,y,ancho,alto de donde esta
                                 // si no es su padre (un TTabItem), o vacio; <fichero>, el que lo escribe - el de un
                                 // frame en linea o un ancestro, si es ahi - y su ruta desde la raiz de ese (1.26);
                                 // |<pintada>: x,y,ancho,alto de lo que FMX pinta de su caja (FormRender.Fmx.LoQuePinta:
                                 // lo que dejan los que recortan a sus hijos, por su ClipRect, y el form), vacio en la
                                 // VCL, que no lo mide (B11 de la 1.28)
  FR_UNREADABLE_CLASS = 'UNREADABLECLASS='; // UNREADABLECLASS=<clsid> (repetible; --unreadableclasses): una clase
                                 // COM cuya clave InprocServer32 no se deja leer desde el contenedor
  FR_MS = 'MS=';                 // MS=<carga>,<pintado> en milisegundos
  FR_END = 'END=';               // END=<codigo de salida>: con --serve, el final de UNA respuesta
  FR_RECYCLE = 'RECYCLE=';       // RECYCLE=1, con --serve y antes de END=: la peticion acabo en una excepcion del
                                 // procesador o sin memoria, el proceso puede haber quedado tocado y sale tras ella.
                                 // Lo dice el ayudante, que sabe la clase; un codigo 1 (no cargo todo) no es eso
  FR_ERROR = 'ERROR=';           // ERROR=<motivo>; va con codigo de salida 1 (3 si fue el tiempo limite)
  FR_NOT_LOADED = 'NOTLOADED=';  // NOTLOADED=<clase de la excepcion>|<fichero que leia>|<su mensaje EN PARTES>, antes del ERROR=:
                                 // lo que fallo fue el LECTOR mientras cargaba el form (EFilerError o
                                 // EParserError, lo dice la jerarquia de la RTL): es el contenido del
                                 // fichero, no el ayudante ni un paquete al pintar (DSGN-061 de la 1.20).
                                 // Con --convert, lo que el conversor no convirtio: el contenido (V71)
  FR_LINE = 'LINE=';             // LINE=<n> con --convert, antes del NOTLOADED=: la linea que nombra el error
                                 // del parser, leida con SParseError de ESTE proceso (en su idioma, como
                                 // LecturaEnPartes); 0 si no nombra ninguna
  // un mensaje del lector EN PARTES: <Componente>|<Propiedad>|<Motivo>|<texto tal cual>, partido por el
  // ayudante con EL formato que lo compuso (SPropertyException, en el idioma de ese proceso: el RTL lo
  // traduce por el de Windows, medido el 18-oct-2026); '|||<texto>' si no tiene esa forma. Lo compone
  // FormRender.Partes.LecturaEnPartes y lo lee Lsp.FormRender.PartesDeLectura
  FR_PARTES_SEP = '|';
  // los de NONVISUALS=<Nombre:Clase,...>: entre los no visuales y entre el nombre y la clase de cada uno. Los
  // compone FormRender.Comun.ListaDeNoVisuales y los lee Lsp.FormRender (se escribian a mano en los dos lados)
  FR_NOVISUALES_SEP = ',';
  FR_NOVISUAL_CLASE_SEP = ':';
  // ...el de NOTASKED=, entre el editor y la clase para la que se registro: lo compone
  // FormRender.Comun.UnidadesQuePide y lo lee Lsp.FormRender (revisor de la 1.32.0)
  FR_EDITOR_CLASE_SEP = ':';
  // ...y los de los demas valores, que se escribian a mano en los dos lados (WHEN SEEN de F1 de la 1.29): los
  // escribe FormRender.Comun (Responde*) y los lee Lsp.FormRender.LeeRespuestaDeRender
  FR_CAMPOS_SEP = '|';           // entre los campos de BOX= y de READ=
  FR_BOX_CAMPOS = 9;             // los de BOX=, en ese orden (el lector exige los de su version)
  FR_LISTA_SEP = ',';            // entre los numeros de un rectangulo y de MS=, las clases de SUBSTITUTED= y
                                 // las propiedades de ORDER=, UNSTORED= y BYCODE=
  FR_NOMBRE_SEP = '=';           // entre el componente y lo suyo: RECT=, ORDER=, UNSTORED=, BYCODE=
  FR_RAIZ_SEP = ':';             // entre el nombre, la clase y form|frame de ROOT=
  FR_TAMANO_SEP = 'x';           // entre el ancho y el alto de SIZE=
  FR_RAZON_SEP = '/';            // entre los dos numeros de SCALE= y de PACKAGES=
  FR_RC_OK = 0;
  FR_RC_ERROR = 1;
  FR_RC_USAGE = 2;
  FR_RC_TIMEOUT = 3;
