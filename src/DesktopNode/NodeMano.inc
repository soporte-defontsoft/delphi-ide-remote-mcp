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
