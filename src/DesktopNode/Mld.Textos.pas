unit Mld.Textos;

{ EL catalogo de mensajes del nodo de escritorio y del lanzador (McpRunJob):
  los dos programas que corren en la maquina DESTINO. No enlazan Lsp.Texts
  (es del servidor y arrastra su logger), asi que tienen el suyo, con las
  mismas reglas (David, 27-sep-2026): una constante por mensaje, la etiqueta
  al PRINCIPIO de su texto (areas NODE y JOB; con el resultado si es un
  rechazo), textos en ingles, y todo sale por MsgText/MsgFmt, el sitio
  unico de salida. test_catalogo vigila los dos catalogos: un id no se repite.
  Las marcas que el SERVIDOR lee de la salida (NodeProtocolo.inc, las
  lineas de ventanas, ___RC=, ___ENV=) no son mensajes y no estan aqui. }

interface

const
  SN_NODE_VENTANAS_FALLO_LISTA_FMT =
    '  [NODE-001] windows: the list failed (%s)';

  SN_NODE_CONTROL_ESCRITORIO_WINDOWS =
    '[NODE-002] McpDesktop - Windows desktop control node';

  SN_NODE_ESCRITORIO_PIXELES_ESCALA_FMT =
    '  [NODE-003] desktop %dx%d pixels, scale %s';

  SN_NODE_VENTANAS_LISTA_CAPTURA =
    '  [NODE-004] windows: the list comes with the screenshot below';

  SR_NODE_NO_PUDE_PULSAR_CAMPO_FMT =
    '  [NODE-005 DENIED] Could not click on the field: %s';

  SK_NODE_ESCRITO_EN_PIXEL_FMT =
    '  [NODE-006] WRITTEN "%s" at pixel (%d,%d) (typed; the focus is NOT ' +
    'verified: check it on the screenshot)';

  SR_NODE_PULSE_BIEN_NO_ESCRIBIR_FMT =
    '  [NODE-007 DENIED] The click worked but I could not type: %s';

  SK_NODE_ESCRITO_TECLEADO_FMT =
    '  [NODE-008] WRITTEN: %s (typed; the focus is NOT verified: check ' +
    'it on the screenshot)';

  SR_NODE_NO_PUDE_ESCRIBIR_FMT =
    '  [NODE-009 DENIED] Could not type: %s';

  { Una tecla que el escritorio no conoce, en los DOS (TeclasPedidas del dpr; Linux
    daba NODE-011 y Windows este: N1 de la 1.31). Lleva [la tecla,
    SF_NODE_TECLA_MOTIVO_FMT o ''] }
  SR_NODE_NO_CONOZCO_TECLA_FMT =
    '  [NODE-010 INVALID_PARAM] Unknown key %s%s';
  SF_NODE_TECLA_MOTIVO_FMT =
    ': %s';

  SR_NODE_NO_ENVIAR_TECLA_FMT =
    '  [NODE-011 DENIED] Could not send the key: %s';

  SK_NODE_ALT_TAB_ENVIADO =
    '  [NODE-012] ALT+TAB sent';

  { Lleva [codigo, con modificadores, que tecla es (SF_NODE_TECLA_ES_FMT o '')] }
  SK_NODE_TECLA_ENVIADA_FMT =
    '  [NODE-044] KEY %s%s sent%s';

  { Lo que da ese codigo solo en el teclado del escritorio (TManos.NombreDeTecla):
    el 18-nov-2026 un agente pulso el 36 creyendo que era Enter y escribio dos J,
    y el eco decia solo "KEY 36 sent" (D22 de la 1.29.3). Lleva [nombre XKB,
    SF_NODE_TECLA_DISTRIBUCION_FMT o ''] }
  SF_NODE_TECLA_ES_FMT =
    ' - on this desktop''s keyboard that code is %s%s';
  SF_NODE_TECLA_DISTRIBUCION_FMT =
    ' (%s)';

  { Una tecla por su NOMBRE que el teclado del escritorio no tiene (TManos.CodigoDeTecla,
    DK de la 1.29.4): no se pulsa nada. Lleva [la distribucion, el nombre] }
  SF_NODE_TECLA_SIN_NOMBRE_FMT =
    'this desktop''s keyboard (%s) has no key named "%s"; nothing was pressed (its evdev ' +
    'code always works)';
  { ...y sin el mapa del escritorio no hay a quien preguntar el nombre }
  SF_NODE_TECLA_SIN_MAPA =
    'the desktop did not give its keyboard map, so a key name cannot be found here; ' +
    'nothing was pressed - send its evdev code (Escape 1, Tab 15, Enter 28)';

  SF_NODE_CON_MODIFICADORES_FMT =
    ' with %d modifier(s)';

  SN_NODE_RESPALDO_FMT =
    '  [NODE-045] FALLBACK: %s';

  SF_NODE_ESTADO_FMT =
    '  STATE: %s';

  SF_NODE_AUSENTE_FMT =
    '     MISSING %s (%s)';

  SR_NODE_NO_ENVIAR_ALT_TAB_FMT =
    '  [NODE-013 DENIED] Could not send Alt+Tab: %s';

  { los ecos de un gesto nombran un pixel del ESCRITORIO: el que midio en una captura
    reducida o en un recorte lo paso el servidor por su frame. Decian "of the screenshot", y
    un agente que midio (852,22) leia (1352,288) de una captura de 500x383 (27-dic-2026) }
  SK_NODE_CLIC_EN_PIXEL_FMT =
    '  [NODE-014] CLICK at pixel (%d,%d) of the desktop';

  SK_NODE_DOBLE_CLIC_EN_PIXEL_FMT =
    '  [NODE-051] DOUBLE CLICK at pixel (%d,%d) of the desktop';

  SR_NODE_NO_PUDE_PULSAR_FMT =
    '  [NODE-015 DENIED] Could not click: %s';

  SK_NODE_ARRASTRADO_FMT =
    '  [NODE-048] DRAGGED from pixel (%d,%d) to (%d,%d) of the desktop ' +
    '(pressed, still %d ms, moved%s and released)';
  SF_NODE_PASANDO_POR_FMT = ' through %d point(s)';

  SR_NODE_NO_PUDE_ARRASTRAR_FMT =
    '  [NODE-049 DENIED] Could not drag: %s';

  { la rueda (D19 de la 1.29.3): las muescas, hacia donde y el punto }
  SK_NODE_RUEDA_FMT =
    '  [NODE-052] WHEEL turned %d notch(es) %s at pixel (%d,%d) of the desktop';

  SF_NODE_RUEDA_ABAJO =
    'down';

  SF_NODE_RUEDA_ARRIBA =
    'up';

  SR_NODE_NO_PUDE_RODAR_FMT =
    '  [NODE-053 DENIED] Could not turn the wheel: %s';

  { el hover (D20 de la 1.29.3): solo se mueve, nada se pulsa }
  SK_NODE_PASA_FMT =
    '  [NODE-054] POINTER moved to pixel (%d,%d) of the desktop (nothing pressed)';

  SR_NODE_NO_PUDE_PASAR_FMT =
    '  [NODE-055 DENIED] Could not move the pointer: %s';

  SF_NODE_RUEDA_FUERA_FMT =
    'the notches must be a whole number from -%d to %d, not 0 ("%s")';

  SR_NODE_EXCEPCION_FMT =
    '[NODE-046 INTERNAL] The node failed: %s: %s';

  SN_NODE_USO_ENUMERA_VENTANAS =
    '  [NODE-016] usage: <x> <y>   click that pixel of the screenshot' +
    sLineBreak +
    '                  altab     switch window with the keyboard' +
    sLineBreak +
    '                  tecla <t> press a key (escape, enter, tab, ' +
    'super...)' +
    sLineBreak +
    '                  texto <t> type that text wherever the focus is' +
    sLineBreak +
    '                  escribe <x> <y> <t>  click there AND type: a ' +
    'single trip' +
    sLineBreak +
    '                  ventanas  list the visible windows with their ' +
    'position';

  SN_NODE_NODO_LISTO =
    '[NODE-017] node ready';

  SN_NODE_NO_RECOGER_CAPTURA_FMT =
    '  [NODE-018] Warning: could not collect the screenshot (%s)';

  SN_NODE_NO_SE_PUDO_ABRIR_FMT =
    '  [NODE-019] %-16s COULD NOT OPEN: %s';

  SN_NODE_ABIERTA_SIMBOLOS_FMT =
    '  [NODE-020] %-16s open, symbols %d/%d';

  SN_NODE_VENTANAS_SIN_OJOS_FMT =
    '  [NODE-021] windows: no X11 eyes (%s)';

  SN_NODE_VENTANAS_NO_ENUMERARLAS_FMT =
    '  [NODE-022] windows: could not enumerate them (%s)';

  SN_NODE_VENTANAS_SIN_CONVERTIR =
    '  [NODE-023] windows: could not read the screenshot size; X11 ' +
    'coordinates not converted';

  SN_NODE_NATIVAS_WAYLAND_NO_SALEN =
    '  [NODE-024] (X11/Xwayland windows: native Wayland windows do not ' +
    'appear in the list)';

  SN_NODE_VENTANAS_FALLO_LISTA_CLASE_FMT =
    '  [NODE-025] windows: the list failed (%s: %s)';

  SN_NODE_CONTROL_ESCRITORIO_LINUX =
    '[NODE-026] McpDesktop - Linux desktop control node';

  SN_NODE_LIBRERIAS_DEL_SISTEMA =
    '[NODE-027] -- 1. system libraries (nothing to install) --';

  SN_NODE_NO_HAY_ESCRITORIO_FMT =
    '[NODE-028] NO desktop to talk to: %s';

  SN_NODE_PANTALLA_ESCALA_CAPTURA =
    '[NODE-029] -- 2. the screen: scale and screenshot --';

  SN_NODE_ESCRITORIO_DICE_ESCALA_FMT =
    '  [NODE-030] The desktop says its scale is %s';

  SN_NODE_NO_LEER_ESCALA_FMT =
    '  [NODE-031] The desktop does not give its scale here (%s): the hands ' +
    'measure it from the screenshot';

  SN_NODE_ESCALA_MEDIDA_FMT =
    '  [NODE-047] The desktop does not say its scale; measured: a screenshot ' +
    '%d px wide over a logical screen %d wide gives %s';

  SN_NODE_LAS_MANOS =
    '[NODE-032] -- 3. the hands --';

  SN_NODE_NO_PREPARAR_CANAL_FMT =
    '  [NODE-033] Could not prepare the channel: %s';

  SN_NODE_NO_ABRIR_CANAL_FMT =
    '  [NODE-034] Could not open the channel: %s';

  SN_NODE_CANAL_NO_LISTO_FMT =
    '  [NODE-035] The channel never became ready: %s';

  SN_NODE_LISTAS_PANTALLA_LOGICA_FMT =
    '  [NODE-036] ready. logical screen %dx%d, scale %s';

  SK_NODE_SUPER_ENVIADO =
    '  [NODE-037] SUPER sent: overview of all the windows';

  SK_NODE_VISTA_KWIN_PEDIDA =
    '  [NODE-050] OVERVIEW asked of KWin by its name (KDE Plasma, where Super ' +
    'opens the launcher): all the windows side by side';

  SR_NODE_NO_ABRIR_VISTA_FMT =
    '  [NODE-038 DENIED] Could not open the overview: %s';

  SK_NODE_ESCRITO_PIXEL_MAPA_FMT =
    '  [NODE-039] WRITTEN "%s" at pixel (%d,%d)  [%s] (typed; the focus ' +
    'is NOT verified: check it on the screenshot)';

  SK_NODE_ESCRITO_TECLEADO_MAPA_FMT =
    '  [NODE-040] WRITTEN: %s  [%s] (typed; the focus is NOT verified: ' +
    'check it on the screenshot)';

  SN_NODE_USO_TECLA_EVDEV =
    '  [NODE-041] usage: <x> <y>   click that pixel of the screenshot' +
    sLineBreak +
    '                  altab     switch window with the keyboard' +
    sLineBreak +
    '                  tecla <k> press a key: its name (enter, Escape, a) or evdev code (28)' +
    sLineBreak +
    '                  texto <t> type that text wherever the focus is' +
    sLineBreak +
    '                  escribe <x> <y> <t>  click there AND type: a ' +
    'single trip' +
    sLineBreak +
    '                  ventanas  show ALL the windows (Super key),' +
    sLineBreak +
    '                            for when they cover each other' +
    sLineBreak +
    '  (to give a window the focus, click its title bar)';

  SN_NODE_NO_SE_USA_MANO =
    '[NODE-042] McpDesktopNode - desktop node of the Delphi IDE Remote ' +
    'MCP.' +
    sLineBreak +
    '  This program is not run by hand: the MCP server launches it, and' +
    sLineBreak +
    '  the server decides (per workspace) whether an agent may see and ' +
    'touch' +
    sLineBreak +
    '  this desktop. Without that call it does nothing.';

  SN_NODE_TODAVIA_NO_TIENE_MANOS =
    '[NODE-043] McpDesktop - this system has no hands in the node yet' +
    sLineBreak +
    '  (today: Linux with GNOME, and Windows; macOS would be next)';

  // JOB-001..004 son el SISTEMA del destino que no deja (fork, la carpeta,
  // arrancar el binario): DENIED, no INTERNAL (sexta revision, la misma
  // regla que RUN-010)
  SR_JOB_FORK_VIGIA_FALLO =
    '[JOB-001 DENIED] Fork of the watcher failed';

  SR_JOB_FORK_PROGRAMA_FALLO =
    '[JOB-002 DENIED] Fork of the program failed';

  SR_JOB_NO_PUDE_ENTRAR_FMT =
    '[JOB-003 DENIED] Could not enter %s: %s';

  SR_JOB_NO_PUDE_ARRANCAR_FMT =
    '[JOB-004 DENIED] Could not start %s: %s';

  SR_JOB_KILL_NECESITA_ID =
    '[JOB-005 INVALID_PARAM] @kill needs the id of one of this server''s ' +
    'jobs.';

  SN_JOB_NINGUN_TRABAJO_VIVO_FMT =
    '[JOB-006] No job %s is alive in this folder: either it already ' +
    'ended, or it was not from this project.';

  SK_JOB_TERMINADO_EL_TRABAJO_FMT =
    '[JOB-007] Job %s terminated (pid %d from %s, %s).';

  SR_JOB_NO_PUDE_MATAR_FMT =
    '[JOB-008 DENIED] Could not kill job %s (pid %d): %s - %s';

  SR_JOB_NO_EXISTE_FMT =
    '[JOB-009 NOT_FOUND] %s does not exist in this project''s deployed ' +
    'folder on the target.';

  SR_JOB_NO_EJECUTABLE_NATIVO_FMT =
    '[JOB-010 DENIED] %s is not a native executable (ELF/PE): only the ' +
    'binary that delphi_build produced is run.';

  { la segunda barrera del lanzador en Windows: un argumento que el ParamStr del
    programa no recibe entero (una comilla, uno vacio); el servidor lo niega
    antes (RUN-025), aqui no se compone sin mirarlo (A4 de la 1.27) }
  SR_JOB_ARG_NO_LLEGA_FMT =
    '[JOB-012 DENIED] Argument %d (%s) would not reach the program whole (a ' +
    'double quote, or an empty one): nothing was run.';

  // Textos que estaban en linea en Mld.DBus.pas (el resto, 27-sep-2026)
  SF_NODE_FALTA_EN_FMT =
    'missing %s in %s (%s)';

  

  SF_NODE_BUS_NO_DEVOLVIO_CONEXION =
    'the bus returned no connection (no DBUS_SESSION_BUS_ADDRESS?)';

  SF_NODE_NO_HAY_CONEXION_BUS =
    'no connection to the bus';

  SF_NODE_RESPUESTA_SIN_ARGUMENTOS =
    'reply without arguments';

  SF_NODE_ESPERABA_ARRAY_CADENAS =
    'an array of strings was expected';

  SF_NODE_ESCRITORIO_NO_RESPONDIO =
    'the desktop did not answer';

  SF_NODE_TERCER_ARGUMENTO_NO_ARRAY =
    'the third argument is not the array of logical monitors';

  SF_NODE_NO_ANADIR_ARGUMENTO =
    'could not add an argument';

  SF_NODE_NO_ABRIR_DICCIONARIO =
    'could not open the dictionary';

  SF_NODE_CREATESESSION_NO_DEVOLVIO_RUTA =
    'CreateSession returned no path';

  SF_NODE_NO_LEER_SESSIONID =
    'could not read SessionId';

  SF_NODE_SCREENCAST_NO_DEVOLVIO_RUTA =
    'ScreenCast.CreateSession returned no path';

  SF_NODE_CONNECTTOEIS_NO_DEVOLVIO_NADA =
    'ConnectToEIS returned nothing';

  SF_NODE_CONNECTTOEIS_DEVOLVIO_TIPO_FMT =
    'ConnectToEIS returned type %d, a descriptor was expected';

  SF_NODE_DESCRIPTOR_NO_VALIDO =
    'the received descriptor is not valid';

  SF_NODE_NO_SUSCRIBIRME_RESPUESTA_FMT =
    'could not subscribe to the reply: %s';

  SF_NODE_PORTAL_SIN_OBJETO_PETICION =
    'the portal returned no request object';

  { el paso del portal que fallo (CreateSession, SelectDevices, Start...) y el error }
  SF_NODE_PASO_DEL_PORTAL_FMT =
    'the portal failed at %s: %s';

  SF_NODE_PORTAL_RECHAZO_CAPTURA_FMT =
    'the portal refused the screenshot (code %d)';

  SF_NODE_RESPUESTA_SIN_DIRECCION =
    'the reply does not carry the file URI';

  SF_NODE_NO_ENTIENDO_DIRECCION_FMT =
    'I do not understand the URI %s';

  SF_NODE_PORTAL_QUEDO_CALLADO_FMT =
    'the portal stayed silent for %d ms: neither a reply nor an error. ' +
    'Most likely it never got to show the screen capture permission ' +
    'dialog (this happens in a remote session or with the screen ' +
    'locked). Ask the operator to grant screen capture ONCE on that ' +
    'machine, sitting in front of the screen; after that this works ' +
    'silently';

  { las manos por el portal de escritorio remoto (Plasma); %d, su codigo:
    1 es que el usuario cancelo, 2 que acabo de otra forma }
  SF_NODE_PORTAL_MANOS_NEGO_FMT =
    'the desktop portal refused remote control (code %d: 1 is the operator ' +
    'denying or closing its permission dialog). Ask the operator to accept ' +
    'the remote control request on that screen, ticking that it should not ' +
    'ask again: the node keeps that permission';

  SF_NODE_PORTAL_MANOS_CALLADO_FMT =
    'the desktop portal stayed silent for %d ms when asked for remote ' +
    'control: most likely its permission dialog is waiting on that screen ' +
    'and nobody accepted it. Ask the operator to accept it ONCE, sitting in ' +
    'front of the screen and ticking that it should not ask again; the node ' +
    'keeps that permission and does not ask any more';

  // Textos que estaban en linea en Mld.Eis.pas (el resto, 27-sep-2026)
  SF_NODE_DESCRIPTOR_INVALIDO =
    'invalid descriptor';

  

  SF_NODE_NO_DEVOLVIO_CONTEXTO =
    'ei_new_sender returned no context';

  SF_NODE_BACKEND_FD_DEVOLVIO_FMT =
    'ei_setup_backend_fd returned %d';

  SF_NODE_DISPOSITIVOS_NO_LISTOS_FMT =
    'the devices did not become ready within %d ms (pointer=%s ' +
    'keyboard=%s)';

  SF_NODE_CANAL_NO_ESTA_LISTO =
    'the channel is not ready';

  SF_NODE_CAE_FUERA_PANTALLA_FMT =
    '(%s,%s) of the desktop falls outside the screen (scale %s, ' +
    'region %dx%d)';

  SF_NODE_TECLADO_TABLA_FIJA =
    'keyboard: fixed table (US)';

  SF_NODE_LIBEI_NO_ENTREGA_MAPA =
    ' - this libei does not provide the keymap';

  SF_NODE_ESCRITORIO_NO_ENTREGO_MAPA =
    ' - the desktop did not provide its keymap';

  SF_NODE_NO_LEER_MAPA_ESCRITORIO =
    ' - could not read the desktop keymap';

  SF_NODE_TECLADO_DEL_ESCRITORIO_FMT =
    'keyboard: the desktop''s own (%s, %d characters)';

  SF_NODE_ESCRITORIO_NO_DIO_TECLADO =
    'the desktop provided no keyboard';

  SF_NODE_ESCRITORIO_NO_DIO_RUEDA =
    'the desktop provided no device with a wheel (scroll)';

  SF_NODE_RUEDA_SIN_REANUDAR =
    'the desktop did not resume its wheel device (scroll): nothing was sent';

  SF_NODE_TECLADO_SIN_TECLA_FMT =
    'the desktop keyboard (%s) has no key that gives the character "%s" ' +
    '(position %d), neither directly nor through a dead key (%d dead ' +
    'keys in the map)';

  SF_NODE_NO_SE_TECLEAR_FMT =
    'I do not know how to type the character "%s" (position %d)';

  // Textos que estaban en linea en Mld.DBus.pas (el resto, 27-sep-2026)
  SF_NODE_NO_CONSTRUIR_MENSAJE =
    'could not build the message';

  SF_NODE_SIN_RESPUESTA =
    'no reply';

  // Textos que estaban en linea en Mld.X11.pas (el resto, 27-sep-2026)
  SF_NODE_NO_PUDE_MIRAR_FMT =
    'could not look into %s: %s';

  SF_NODE_SIN_CONEXION_X11 =
    'no connection to X11';

  SF_NODE_NO_LEER_ARBOL_X11 =
    'could not read the X11 window tree';

  SF_NODE_XWAYLAND_SIN_AUTORIZACION =
    'There is a Wayland session but I cannot find its Xwayland ' +
    'authorization: the session gave none to the user''s systemd manager ' +
    '(XAUTHORITY in systemctl --user show-environment) and there is no ' +
    '.mutter-Xwaylandauth.* either. Ask the operator to open some ' +
    'application in that session, or check that Xwayland is active.';

  SF_NODE_SESION_SIN_CONECTAR =
    'There is a graphical session, but I could not connect to it.';

  // Textos que estaban en linea en Mld.Win.pas (el resto, 27-sep-2026)
  SF_NODE_ESCRITORIO_ENTRADA_NO_ABRIR_FMT =
    'input desktop: could not be opened (%s)';

  SF_NODE_ESCRITORIO_ENTRADA_FMT =
    'input desktop: %s';

  SF_NODE_ESCRITORIO_ENTRADA_SIN_NOMBRE =
    'input desktop: no name';

  SF_NODE_SESION_REMOTA =
    '; remote session';

  SF_NODE_SESION_CONSOLA =
    '; console session';

  SF_NODE_FOCO_EN_FMT =
    '; focus on "%s"';

  SF_NODE_SIN_VENTANA_FOCO =
    '; no window has the focus';

  SF_NODE_NO_ABRIR_CONTEXTO_PANTALLA =
    'could not open the screen context';

  SF_NODE_NO_CREAR_CONTEXTO_MEMORIA =
    'could not create the memory context';

  SF_NODE_NO_RESERVAR_IMAGEN =
    'could not allocate the image';

  SF_NODE_CON_CAPTUREBLT_FMT =
    'with CAPTUREBLT: %s [%d]';

  SF_NODE_COPIA_PANTALLA_FALLO_FMT =
    'the screen copy failed (%s; without it: %s [%d]; %s)';

  SF_NODE_PRINTWINDOW_PORQUE_FMT =
    'PrintWindow window by window, because %s';

  SF_NODE_SISTEMA_ACEPTO_ENTRADAS_FMT =
    'the system accepted %d of %d inputs (%s)';

  { ...y que pedir cuando la entrada se niega en una sesion REMOTA con el
    escritorio de entrada normal (B14 de la 1.28): medido el 6-nov-2026 con
    David, con su ventana de escritorio remoto minimizada la sesion no acepta
    entrada (0 de N, Acceso denegado) y niega la copia de pantalla; restaurada,
    aunque sin foco, las dos van. Y con RemoteDesktop_SuppressWhenMinimized=2
    en el cliente (su host), minimizada TAMBIEN van: el cliente minimizado
    pide a la sesion que deje de pintarse, y ese valor se lo quita (medido el
    mismo dia). }
  SF_NODE_SESION_REMOTA_SIN_PINTAR =
    '. The window of this remote desktop session is most likely MINIMIZED on ' +
    'the operator''s machine: a minimized remote session takes no input (and ' +
    'refuses the screen copy). Ask the operator to restore that window - it ' +
    'may stay behind others - and try again; retrying before that changes ' +
    'nothing. To keep it working while minimized, the operator sets the ' +
    'DWORD RemoteDesktop_SuppressWhenMinimized=2 under ' +
    'HKCU\Software\Microsoft\Terminal Server Client on the machine whose ' +
    'remote desktop window it is, and reopens that connection';
  { ...y la sesion DESCONECTADA (WTSConnectState, el juez de Windows; medido
    el mismo dia: el escritorio de entrada no se deja abrir, 0 de N entradas
    y la copia de pantalla negada). }
  SF_NODE_SESION_REMOTA_DESCONECTADA =
    '. This remote desktop session is DISCONNECTED (nobody is connected to it): ' +
    'it takes no input and refuses the screen copy. Ask the operator to ' +
    'reconnect it and try again; retrying before that changes nothing';
  SF_NODE_SESION_DESCONECTADA =
    ' (disconnected)';

  SF_NODE_PIXEL_FUERA_CAPTURA_FMT =
    'pixel (%d,%d) is outside the desktop (%dx%d)';

  // Textos que estaban en linea en Mld.Teclado.pas (el resto, 27-sep-2026)
  SF_NODE_ESCRITORIO_SIN_MAPA_TECLADO =
    'the desktop provided no keymap';

  SF_NODE_NO_ABRIR_LIBXKBCOMMON_FMT =
    'could not open libxkbcommon.so.0 (%s)';

  SF_NODE_XKB_CONTEXT_NEW_NIL =
    'xkb_context_new returned nil';

  SF_NODE_XKB_NO_ENTENDIO_MAPA =
    'libxkbcommon did not understand the desktop keymap';

  SF_NODE_MAPA_SIN_CARACTERES =
    'the desktop keymap carries no characters';

  // Textos que estaban en linea en Mld.Captura.pas (el resto, 27-sep-2026)
  SF_NODE_NO_ESCRIBIR_PNG_FMT =
    'could not write the PNG to %s';

  // Textos que estaban en linea en Mld.Sesion.pas (el resto, 27-sep-2026)
  SF_NODE_SIN_SESION_GRAFICA_FMT =
    'There is NO open graphical session of user %s on this machine. Ask ' +
    'the operator to log in to the desktop (or open a remote session) as ' +
    'that user and try again: without a desktop there is nothing to see ' +
    'or to click.';

  { Lo dice el nodo (McpDesktopNode.dpr) tras preguntar a login1: con la
    sesion bloqueada el portal contestaba "code 2" a secas y el agente
    reintentaba creyendo roto el nodo (Hermes, 13-oct-2026). }
  SF_NODE_SESION_BLOQUEADA_FMT =
    'The graphical session of user %s on this machine is LOCKED (logind ' +
    'LockedHint): the desktop will neither be captured nor take input ' +
    'until it is unlocked there. Ask the operator to unlock it (or to ' +
    'reconnect their remote session) and try again; retrying before that ' +
    'changes nothing.';

  SF_NODE_LOGIN1_SIN_RUTA_SESION =
    'login1 returned no session object for that session id';

  SF_NODE_LOGIN1_SIN_LOCKEDHINT =
    'login1 did not answer LockedHint with a boolean';

  { Lo dice el nodo cuando Mutter no tiene ningun monitor: la pantalla de
    una sesion remota es su cliente, y se ha ido (medido 14-oct-2026). }
  SF_NODE_SIN_MONITOR_FMT =
    'The desktop of user %s on this machine has NO monitor right now ' +
    '(typically its screen was a remote session that disconnected), so ' +
    'there is nothing to capture and nowhere to click. Ask the operator ' +
    'to reconnect their remote desktop (and unlock it) and try again; ' +
    'retrying before that changes nothing.';

  // Textos que estaban en linea en Mld.Dyn.pas (el resto, 27-sep-2026)
  SF_NODE_LIBRERIA_NO_ABIERTA =
    'the library is not open';

  // Textos que estaban en linea en McpRunJob.dpr (el resto, 27-sep-2026)
  SF_JOB_SIGKILL_NO_ATENDIO =
    'SIGKILL (it did not honor SIGTERM within 3 s)';

  SF_JOB_PID_DE_OTRO_PROGRAMA =
    'that pid now belongs to another program, outside this folder: left ' +
    'untouched';

  SF_JOB_NO_ABRIR_SALIDA_FMT =
    'could not open the output %s';

  SF_JOB_NOMBRE_DEL_VIGIA =
    'the watcher''s name';

  SR_JOB_EXCEPCION_FMT =
    '[JOB-011 INTERNAL] %s: %s';

  // Textos que estaban en linea en Mld.X11.pas (el resto, 27-sep-2026)
  { subir una ventana al frente (orden sube, 1.30): lo hecho [titulo], lo que no
    [titulo, motivo] y la que no esta [lo pedido] }
  SK_NODE_SUBIDA_FMT =
    '  [NODE-056] RAISED "%s": it is in front and has the focus';
  SR_NODE_NO_SUBIDA_FMT =
    '  [NODE-057 DENIED] Could not raise "%s": %s';
  SR_NODE_SIN_VENTANA_FMT =
    '  [NODE-058 NOT_FOUND] No window has "%s" in its title (the list comes with the capture)';
  { subir una ventana al frente (Mld.X11.Subir, Mld.Win.Subir): por que no se pudo }
  SF_NODE_X11_NO_ENVIO =
    'X11 did not take the request to activate it';
  SF_NODE_GESTOR_NO_LA_ACTIVO =
    'it did not come to the front (another window is still the active one)';
  SF_NODE_NO_HAY_LIB_FMT =
    'there is no %s on this machine: %s';

  { Con que identidad corre el nodo en Linux: su cgroup, de donde el portal deduce
    la app-id de una aplicacion sin sandbox (decision 5, 24-sep-2026). Se decia
    sin etiqueta y llegaba asi al agente en un status o un fallo (B2 de la 1.31);
    es del arranque (NODO_RUTINA). Lleva [las lineas de /proc/self/cgroup] }
  SN_NODE_CGROUP_FMT =
    '  [NODE-059] cgroup: %s';

  { Con que ojos mira el nodo de Linux (Q2 de la 1.40): el flujo de pantalla del
    compositor, o el portal y por que [motivo]. Del arranque (NODO_RUTINA) }
  SN_NODE_OJOS_DIRECTOS =
    '  [NODE-060] the screen comes straight from the compositor (PipeWire)';
  SN_NODE_OJOS_DEL_PORTAL_FMT =
    '  [NODE-061] the screen comes through the desktop portal, slower (%s)';
  SF_NODE_VARIOS_MONITORES_FMT =
    '%d monitors: the portal gives them all in one image';
  SF_NODE_SIN_MUTTER =
    'this desktop does not offer GNOME''s screen stream';
  SF_NODE_PIPEWIRE_PASO_FMT =
    'PipeWire: %s failed';
  SF_NODE_PIPEWIRE_CORTADO =
    'the desktop stopped giving its screen';
  SF_NODE_PIPEWIRE_SIN_CUADRO_FMT =
    'PipeWire gave no frame in %d ms';
  SF_NODE_PIPEWIRE_TAMANO_FMT =
    'PipeWire gives %dx%d and the desktop is %dx%d';
  SF_NODE_FLUJO_SIN_NODO_FMT =
    'the desktop did not say its screen stream in %d ms';

function MsgText(const AMsg: string): string;
function MsgFmt(const AMsg: string; const AArgs: array of const): string;
{ Un numero para un mensaje, siempre con PUNTO decimal, sea cual sea la
  configuracion regional del escritorio: en el Fedora en espanol el nodo decia
  "scale 1,25" (sesion de Opus en la VM, 30-nov-2026). Como el servidor, que
  los escribe todos con TFormatSettings.Invariant. }
function NumeroEnTexto(AValor: Double; const AFormato: string = '0.00'): string;

implementation

uses
  System.SysUtils;

function MsgText(const AMsg: string): string;
begin
  Result := AMsg;
end;

{ Si los argumentos no cuadran con los % del mensaje, el mensaje sin
  formatear con el motivo detras: nunca una excepcion en mitad del nodo. }
function MsgFmt(const AMsg: string; const AArgs: array of const): string;
begin
  try
    // Invariant: un numero del catalogo, con punto (como NumeroEnTexto; 1.30)
    Result := Format(MsgText(AMsg), AArgs, TFormatSettings.Invariant);
  except
    on E: Exception do
      Result := MsgText(AMsg) + ' (' + E.Message + ')';
  end;
end;

function NumeroEnTexto(AValor: Double; const AFormato: string): string;
begin
  Result := FormatFloat(AFormato, AValor, TFormatSettings.Invariant);
end;

end.
