{ Las pausas de una mano, las MISMAS en los dos escritorios: las manos de Linux
  (Mld.Eis), las de Windows (Mld.Win) y el reparto de ordenes
  (McpDesktopNode.dpr). Estaban escritas a mano en cada uno (R15 de la 1.29.4):
  una que se cambiara en un lado dejaba al otro gesto distinto sin que nadie lo
  viera. Milisegundos. Se incluye dentro de una seccion const, como
  NodeProtocolo.inc. }
  PAUSA_ANTES_DEL_GESTO = 120;   // con el puntero ya alli, antes del boton o de la rueda
  PAUSA_BOTON_ABAJO = 150;       // arrastre: con el boton abajo, antes de moverse
  PASOS_DEL_ARRASTRE = 20;       // en pasos, como una mano: un salto no empieza un arrastre
  PAUSA_ENTRE_PASOS = 15;
  PAUSA_ANTES_DE_SOLTAR = 100;
  PAUSA_ENTRE_MUESCAS = 40;      // la rueda: una muesca por evento, con su pausa
  PAUSA_ANTES_DE_ESCRIBIR = 250; // type con x,y: tras pulsar el campo, antes de teclear
  { pasa (el hover): entre los cuatro movimientos de PasaComoUnaMano }
  PAUSA_ENTRE_MOVIMIENTOS = 60;
  { ...y lo que espera despues a que salga el tooltip. En Windows se le pregunta
    al sistema (GetDoubleClickTime, lo que tarda el suyo: FMX no le pone otro);
    en Linux no hay a quien: FIJA y declarada, sin medir aun en FMX sobre Linux }
  ESPERA_DEL_TOOLTIP_LINUX = 600;
  { Tras un gesto que se hizo, antes de la captura de DESPUES: lo que se deja al
    escritorio para pintar lo que el gesto cambio. Estaba a mano en los dos repartos
    del dpr (N1 de la 1.31). Distinta por sistema, sin medir el minimo de ninguno:
    en Windows la entrada y la captura son del mismo escritorio (SendInput y GDI);
    en Linux el gesto va por libei al compositor y la captura vuelve por el portal,
    y los dos viajes son suyos. }
  PAUSA_TRAS_EL_GESTO = {$IFDEF MSWINDOWS}400{$ELSE}800{$ENDIF};
  { ...y con los ojos directos de Linux (Mld.PipeWire; Q2 de la 1.40) la captura es del
    instante: el portal tardaba lo suyo en hacerla, y una app que contesta a los 700 ms
    salia con los 800 y dejo de salir. De ahi PAUSA_CON_OJOS_DIRECTOS. Y algo mas si al
    acabarla la pantalla aun se mueve: hasta que lleve quieta PANTALLA_QUIETA, y como
    mucho TOPE_TRAS_EL_GESTO desde el gesto (una captura a medias la toma un modelo
    pequeno por un gesto que no hizo nada). Medido con una app FMX que contesta a los
    0, 450 y 700 ms }
  PAUSA_CON_OJOS_DIRECTOS = 1000;
  PANTALLA_QUIETA = 150;
  TOPE_TRAS_EL_GESTO = 1600;
  { Solo en Linux (Mld.Eis): un boton se mantiene abajo, y entre las dos
    pulsaciones de un doble clic, PAUSA_BOTON_PULSADO; entre las teclas de una
    combinacion, al pulsarlas y al soltarlas, PAUSA_ENTRE_TECLAS. Windows no las
    necesita: manda el gesto entero en UNA llamada a SendInput, que lo deja seguido
    en la cola de entrada y reconoce el doble clic por su intervalo; libei manda
    cada evento en su cuadro al compositor. Por lo mismo, el clic de Windows
    (Mld.Win.Pulsar: mover, abajo y arriba en esa UNA llamada) no lleva
    PAUSA_ANTES_DEL_GESTO; el arrastre y la rueda de Windows, que son varias, si.
    Sin medir el minimo. }
  PAUSA_BOTON_PULSADO = 80;
  PAUSA_ENTRE_TECLAS = 60;
  { raise: cada cuanto se pregunta al juez (la ventana activa, Mld.Win y Mld.X11)
    si la ventana subio, y cuantas veces antes de decir que no }
  SONDEO_DE_LA_SUBIDA = 100;
  SONDEOS_DE_LA_SUBIDA = 15;
