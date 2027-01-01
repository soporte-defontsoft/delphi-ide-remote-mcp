unit Lsp.Texts;

{ ALL model-facing text in ONE place: the version string, tool descriptions,
  parameter descriptions, rejections and notices that guide the agent.

  Why centralized: these texts ARE the server's user interface - the model
  only knows what we tell it here. Scattered across units they drift, repeat
  and contradict each other; together they can be reviewed, made consistent
  and tuned without touching any logic.

  Conventions:
  - PURE ASCII, always. Sources are read with the encoding the IDE is
    configured for, and a non-ASCII byte in a literal becomes mojibake in the
    agent's screen when both disagree (measured, field round 2). Write
    "anade", not the accented form.
  - Names: SD_* = tool description, SP_* = parameter description,
    SR_* = refusal or failure, SK_* = success, SN_* = note/warning,
    SF_* = fragment (a piece glued into another text, or one line of a
    listing), SL_* = log line, SE_* = exception text.
  - Every SR_/SK_/SN_ STARTS with its tag: [AREA-NNN] or, for a refusal
    or a failure, [AREA-NNN OUTCOME] (DENIED, NOT_FOUND, INVALID_PARAM,
    INTERNAL - the code structuredContent publishes). The writer of the
    message declares the outcome; nobody reads it from the wording. The
    rest carry no tag. test_catalogo checks all of it.
  - The OUTCOME is what the agent must DO next (rule 11 of delphi_help
    conventions): INVALID_PARAM = the call is malformed (a missing
    parameter, a value of the wrong shape, two that do not combine);
    NOT_FOUND = well formed, but what it names is not there; DENIED = it
    exists, but a rule refuses it or something stands in the way (the same
    call will fail again); INTERNAL = the server broke or a piece of its
    installation is missing. A wrapper that tells a cause takes the
    cause's outcome (MsgConCausa); a caught exception with no outcome is
    INTERNAL (MsgExcepcion); a caller error that travels as an exception is
    raised as a tagged SR_. A failure goes in the answer or in the "error"
    field of a JSON answer - never in another field, where nobody reads it.
  - Every text leaves through MsgText / MsgFmt (MsgEnvuelve for a cause
    inside a wrapper), never written inline in a unit. English only.
  - A rejection says WHAT was refused, WHY, and THE LEGITIMATE WAY to do it.
    An agent that only hears "no" invents a workaround (measured twice in the
    field: build+run and trailing-dot bypasses). }

interface

uses
  System.JSON; // CampoDeTexto

const
  // ---------------------------------------------------------------------
  // Identity
  // ---------------------------------------------------------------------
  SERVER_NAME = 'delphi-lsp-mcp-service';
  { La marca de las notas de arranque que son un AVISO: la llevan las SL_ que
    las anuncian (las de Lsp.Settings, Lsp.NetDrives y Lsp.DesignerMetaGen), la
    pone a las demas ComoAviso y la lee NotaAlLog (Lsp.NetDrives los dos; Lsp.Host
    tenia otra, 'AVISO: ', hasta la 1.29). Una
    constante para los dos lados: al traducir cambia en un sitio. }
  SL_MARCA_AVISO =
    'WARNING';
  { La version que dice el servidor (el handshake, delphi_workspace, delphi_report, la bandeja). Una CANDIDATA lleva la que
    viene y su numero, 1.39.0-r2, y el ritual se lo quita (release_check no deja publicar con el): hasta la 1.39 decia la
    publicada, y el 27-dic-2026 un agente le dijo a David que lo que ya tenia puesto estaba sin desplegar (su informe) }
  SERVER_VERSION = '1.41.0-r6';

  // ---------------------------------------------------------------------
  // Virtual drive units (the path contract with the client)
  // ---------------------------------------------------------------------
  SF_VIRTUAL_DRIVES =
    'Server paths use VIRTUAL drive units - srvd:, srvc:, ... - which only ' +
    'exist inside this MCP: use them verbatim in every path argument and ' +
    'you will receive them back in results. They are NEVER your own local ' +
    'disks.';

  { Un servidor es UN Delphi y sin el suyo NO arranca (David, 5-oct-2026:
    "siempre debe haber uno, por eso es un servidor MCP para Delphi"). La
    fijada que no esta, o que no trae DelphiLSP, no se sustituye por otra.
    Lo lanza Lsp.Discovery.ExigeElDelphiDelServidor desde TMcpHost.Wire, y
    cada host lo cuenta a su manera: el log y un codigo de salida, el visor
    de eventos, la bandeja. La version sale del settings.ini y de nada mas
    (David: "o hay version en el ini o cogemos la mas nueva instalada,
    punto"). %s = la version, %s = las que sirven aqui, cada una con su
    clave. }
  SE_DISC_FIJADA_NO_ESTA_FMT =
    'This server does not start: its settings.ini pins [Server] ' +
    'DelphiVersion=%s, which is not installed on this machine or ships no ' +
    'DelphiLSP - a Delphi MCP server needs its Delphi and never uses ' +
    'another version instead. Usable here: %s.';
  SE_DISC_NINGUNA =
    'This server does not start: no RAD Studio with DelphiLSP is ' +
    'installed on this machine, and a Delphi MCP server needs its Delphi.';
  { Un settings.ini con el BOM de UTF-8 delante de una cabecera de seccion: la
    API de los ini de Windows no ve esa seccion (Lsp.Settings,
    LineaConBomAntesDeSeccion, medido el 6-oct-2026). %s = el fichero, %d =
    la linea. }
  SE_GUARD_INI_BOM_FMT =
    'This server does not start: its settings.ini (%s) has, on line %d, a ' +
    'UTF-8 BOM right before a section header, and the Windows ini reader ' +
    'does not see a header with a BOM in front - that whole section would be ' +
    'lost (for a [Server]: its Port, BindIP and DelphiVersion, so the ' +
    'server would listen on another port and on every network interface). ' +
    'Save the file as UTF-8 without BOM (one BOM at the very start followed ' +
    'by a comment line is harmless).';
  { Un settings.ini en UTF-16 big endian (FE FF) o en UTF-32 (LE o BE): la
    API de los ini de Windows lee UTF-16 little endian con su BOM, pero no
    estos; no veia ninguna seccion y se arrancaba sin ellas, callado (9.2 de
    la 1.18.0; UTF-32 medido el 9-oct-2026). %s = el fichero, %s = su
    codificacion (EncName). }
  SE_GUARD_INI_CODIFICACION_FMT =
    'This server does not start: its settings.ini (%s) is saved as %s ' +
    '(by its BOM), which the Windows ini reader does not read - every ' +
    'section would be lost (the [Server] port and bind IP, and each ' +
    'workspace with its roots and token). Save it as UTF-8 without BOM, or ' +
    'as UTF-16 little endian (what Notepad calls "UTF-16 LE").';
  { Un settings.ini que esta y no se puede leer (abierto en exclusiva por
    otro proceso, sin permiso para la cuenta del servidor): no se lee nada de
    el y se dice al arrancar y en delphi_workspace (David, 9-oct-2026:
    cerrado y nunca callado). %s = el fichero, %s = el motivo del sistema. }
  SL_GUARD_INI_SIN_LEER_FMT =
    'The settings.ini of this server (%s) could not be read (%s): nothing in ' +
    'it is in force - no workspace, so every token is refused and a client ' +
    'started with one admits nothing, and [Server] keeps its defaults (with ' +
    'no workspace token, HTTP binds only to 127.0.0.1 unless ' +
    'DELPHI_MCP_BIND_IP says otherwise). Close whatever holds the file, or ' +
    'give this server''s account read access to it, and restart the server.';
  { Una instalacion que sirve, con su clave, para la negativa. }
  SF_DISC_USABLE_FMT =
    '%s -> [Server] DelphiVersion=%s';
  SF_DISC_NINGUNA_USABLE =
    'none';
  { Al arrancar, TODAS las instalaciones de la maquina, cada una con la
    clave que el operador copiaria a su settings.ini, y cual usa este
    servidor (David, 5-oct-2026: "que se vea la clave que el operador
    deberia usar"). Las compone Lsp.Discovery.NotasDeArranqueDelphi. La
    que no trae DelphiLSP no ofrece clave: no la puede usar nadie. }
  SL_DISC_INSTALACION_FMT =
    'RAD Studio on this machine: %s  ->  [Server] DelphiVersion=%s%s';
  SL_DISC_LA_DEL_SERVIDOR =
    '   <- this server';
  SL_DISC_SIN_DELPHILSP_FMT =
    'RAD Studio on this machine: %s (version %s) ships no DelphiLSP: a ' +
    'server cannot use it.';
  { %s = la version con lo que la instalacion dice de si misma ('37.0 (RAD
    Studio 13, Delphi 13 and C++Builder 13 Update 1)'), %s = por que esa. }
  SL_DISC_USA_FMT =
    'This server uses DelphiVersion=%s, %s. One server, one Delphi: for ' +
    'another version, run another server from its own folder with its ' +
    'own port.';
  SL_DISC_POR_CLAVE =
    'pinned by [Server] DelphiVersion in settings.ini';
  SL_DISC_POR_DEFECTO =
    'the newest with DelphiLSP';
  { El update que declara el operador ([Server] DelphiUpdate): hoy no
    decide nada, es la prevision para lo que traiga uno concreto. }
  SL_DISC_UPDATE_DECLARADO_FMT =
    'Update declared in settings.ini: [Server] DelphiUpdate=%s.';
  SL_DISC_UPDATE_SIN_DECLARAR =
    'No update declared in settings.ini ([Server] DelphiUpdate=13.1, ' +
    '13.2...): none is assumed. The line of each RAD Studio above shows ' +
    'the update its installer recorded.';
  { Primer arranque sin version fijada: la elegida se escribe en su
    settings.ini, y a partir de ahi manda la clave - no cambia sola el dia
    que se instale otro Delphi (David, 5-oct-2026: "si no hay nada en el
    ini, podemos escribirlo con el Delphi escogido y a partir de ahi usar
    la clave"). La escribe Lsp.Settings.FijaDelphiVersionEnElIni. }
  SL_DISC_ESCRITA_FMT =
    'settings.ini had no [Server] DelphiVersion: this server chose the ' +
    'newest with DelphiLSP and wrote it there (DelphiVersion=%s), so it ' +
    'does not change by itself when another RAD Studio is installed. Edit ' +
    'it to use another one.';
  SL_DISC_NO_ESCRITA_FMT =
    SL_MARCA_AVISO + ': settings.ini has no [Server] DelphiVersion and ' +
    'this server could not write the one it chose (DelphiVersion=%s): %s. ' +
    'Add the key by hand, or it may change by itself when another RAD ' +
    'Studio is installed.';
  SF_DISC_NO_SE_LEE =
    'the key did not read back after writing it';
  { [Server] dos veces, o su DelphiVersion dos veces: Windows lee el primero
    y la clave del operador puede estar en el otro; escribirla la taparia
    (Lsp.Settings.FijaDelphiVersionEnElIni, revision del 6-oct-2026). }
  SF_GUARD_SERVER_DOBLE_NO_ESCRIBE =
    'settings.ini has [Server] twice, or DelphiVersion twice in it, and ' +
    'Windows reads only the first one - the version you meant may be in ' +
    'the other, and writing here would hide it for good. Merge them and ' +
    'set [Server] DelphiVersion yourself';
  { Un [Workspace.<nombre>] DelphiVersion= de la 1.13: quien lo tenia
    queria una version, y la mas nueva no se fija por el (David, 6-oct-2026).
    %s = el workspace. }
  SF_GUARD_WS_DELPHIVERSION_NO_ESCRIBE_FMT =
    '[Workspace.%s] still declares DelphiVersion (read until 1.13, ignored ' +
    'now), so that workspace wanted a version - pinning the newest here ' +
    'could be the wrong one. Move the version you mean to [Server] ' +
    'DelphiVersion';
  SN_WORKSPACE_LIBZONE_OFF =
    '[WS-001] The library zone is OFF on this server ([Workspace.<name>] ' +
    'LibraryZone=0): reading is limited to the roots, the same as ' +
    'writing. The sources of the RTL and of the components are NOT ' +
    'readable from here.';

  { las unidades, las de ESTA sesion (Lsp.Mascara.UnidadesServidas): un ejemplo escrito
    a mano (srvd:) no existe en una maquina sin D: (W17 de la 1.35). [la lista] }
  SN_WORKSPACE_NOTE_FMT =
    '[WS-002] These are paths on the REMOTE server that runs Delphi, not ' +
    'your local machine. Its drives travel as VIRTUAL units (this session: ' +
    '%s): use them verbatim in every path argument - ' +
    'they only resolve inside this MCP, never on your disk. Work only ' +
    'inside "roots"; anything outside is refused.';

  // ---------------------------------------------------------------------
  // Listing and build results (a stateless protocol means the agent only
  // knows what each result tells it - so results must leave it ready for
  // the next step, the same way a rejection offers the legitimate path)
  // ---------------------------------------------------------------------
  // No '..' anywhere in this text: results are asserted to carry no
  // traversal residue (R4-C), so even a cosmetic ellipsis is banned here.
  SN_PROJECTS_NO_MATCH_FMT =
    '[PROJ-001] No project has that name ("%s"). There are %d in the ' +
    'workspace; call without "name" to see them (they come in pages).';

  // Una maquina de trabajo tiene MILES de .dproj: sin paginar, la respuesta
  // eran 82 KB y reventaba el limite del cliente, o sea que la tool era
  // inservible sin "root" (medido el 2026-09-20 usando el servidor como
  // agente: 7025 proyectos). Ahora se pagina como delphi_search.
  SN_PROJECTS_PAGE_FMT =
    '[PROJ-002] Here are %d of %d projects. The next page is offset=%d, ' +
    'but to really narrow it down use "name" or a more specific "root".';

  // La version del proyecto. Cuatro sitios del .dproj tienen que decir lo
  // mismo (los numeros del VERSIONINFO y las claves FileVersion y
  // ProductVersion) y el gate de release los compara: por eso es una
  // operacion curada y no una edicion por ancla.
  // El contrato de BuildWithParams.bat, el de la casa: quiet no le pide los
  // warnings a msbuild, asi que no hay recuento que dar. BUILD-001 lo decia
  // en CADA build quiet; desde el 4-oct-2026 lo dice esta descripcion y la
  // respuesta no lleva la clave (nunca un 0 que seria mentira).
  { lo que hace delphi_build sin target ni verbosity, UNA vez: lo componen el
    esquema (SchemaDefault), el texto de su parametro y el codigo. Estaban en
    las tres formas a mano (WHEN SEEN de F1 de la 1.29, como B1) }
  BUILD_TARGET_POR_DEFECTO = 'Build';
  BUILD_VERBOSIDAD_POR_DEFECTO = 'quiet';
  SP_BUILD_VERBOSITY =
    BUILD_VERBOSIDAD_POR_DEFECTO +
    ' (DEFAULT: errors + summary; cheapest "does it still compile"; ' +
    'warnings not requested) | normal (warnings, hints, msbuild ' +
    'milestones) | verbose (everything, whole linker command line; for ' +
    'unclear quiet errors).';

  SR_CONFIG_VERSION_VACIA =
    '[CFG-001 INVALID_PARAM] "version" is missing. Examples: 1.2.3, 1.2.3.0 or ' +
    '1.2.3-beta (the suffix is accepted and ignored for the VERSIONINFO, ' +
    'which is numeric).';

  SR_CONFIG_VERSION_FORMATO_FMT =
    '[CFG-002 INVALID_PARAM] "%s" is not a version. Expected 2 to 4 numbers ' +
    'separated by dots (1.2, 1.2.3, 1.2.3.4), each between 0 and 65535. ' +
    'A suffix like -beta is accepted and ignored for the VERSIONINFO.';

  { Sin la clave FileVersion ni los numeros no hay version que mantener. Decia
    "no VerInfo_MajorVer", que el IDE solo escribe cuando la version deja de
    ser 1.0.0.0: rechazaba todo proyecto nuevo del IDE (Hermes, dirigido de la
    1.20.1). }
  SR_CONFIG_VERSION_SIN_VERINFO =
    '[CFG-003 DENIED] This project has no Windows version information to ' +
    'maintain: no FileVersion key in a VerInfo_Keys (the key the build ' +
    'takes the version of the binary from) and no VerInfo_MajorVer. The ' +
    'IDE writes them when "Include version information" is checked in ' +
    'Project Options > Version Info; once they exist, this tool maintains ' +
    'the version.';

  { ...y la que el build SI lee (EffectiveProperty, el lector de view) en una
    forma que el escritor no reescribe en su sitio: dentro de un CDATA o un
    comentario, o con una entidad XML en el nombre. Decia CFG-003 ("no hay"),
    o escribia los numeros, dejaba la clave y contestaba OK mientras el
    binario salia con la version vieja (A3 de la 1.27). %s = lo que el build
    toma de esa clave. }
  SR_CONFIG_VERSION_CLAVE_NO_REESCRIBIBLE_FMT =
    '[CFG-146 DENIED] Nothing was written: the build takes the version of ' +
    'the binary from its FileVersion key (%s now), and the .dproj writes that ' +
    'key in a form this tool does not rewrite in place - inside a CDATA ' +
    'section or a comment, or with an XML entity in its name. Write that ' +
    'VerInfo_Keys as plain text, as the IDE does, and set the version again.';

  SN_CONFIG_VERSION_OK_FMT =
    '[CFG-004] Project version: %s (was %s). The Windows VERSIONINFO and ' +
    'the FileVersion key now say the same thing, which ' +
    'is exactly where they drift apart when edited by hand, and ProductVersion ' +
    'follows them unless a line below says otherwise. I did NOT ' +
    'touch Android (versionCode/versionName) or iOS (CFBundleVersion): ' +
    'numbering there is different and versionCode can only go up. ' +
    'Previous copy of the .dproj in __delphi-patch.%s';

  { la ProductVersion que no decia lo mismo que FileVersion (SetVersion). %s: 'la de antes -> la de ahora', por ; }
  SF_CFG_VERSION_DEL_PRODUCTO_FMT =
    'ProductVersion did not say the same as FileVersion: %s. One written with fewer than four numbers (a commercial ' +
    '3.1) keeps that many, and stays as it is if it was not the beginning of the file version.';

  SR_PROJECTS_NO_ROOT_FMT =
    '[PROJ-003 NOT_FOUND] The working folder "%s" does not exist on this ' +
    'server. It is not that there are no projects: there is nothing ' +
    'there. See delphi_workspace for the real folders.';
  { Sin "root", una raiz del workspace que no esta se salta y se dice: la
    primera que faltaba cortaba la lista ENTERA con PROJ-003, y el agente
    creyo que esa era la carpeta por defecto (Hermes, 5-oct-2026). }
  SN_PROJECTS_RAICES_SALTADAS_FMT =
    '[PROJ-005] Skipped, because the server cannot reach them right now: ' +
    '%s. The projects listed come from the other roots; delphi_workspace ' +
    'says why (unavailableRoots).';

  { Los ficheros que no se dejaron leer en una busqueda de carpeta: se
    caia la busqueda entera (SYS-027) por uno solo (sexta revision). }
  SN_SEARCH_ILEGIBLES_FMT =
    '[SEARCH-003] %d file(s) could not be read (another process holds ' +
    'them, no permission, or the jail refuses them - a hard link with a ' +
    'name outside your roots, GUARD-041) and were skipped: %s';

  { regex=true y el tope de tamano de delphi_search (muros de la lista del
    4-oct-2026: solo literal, y un fichero se leia entero fuera cual fuera) }
  SR_SEARCH_REGEX_INVALID_FMT =
    '[SEARCH-004 INVALID_PARAM] The query is not a valid regular expression: ' +
    '%s. Nothing was searched.';
  // ...y su %s: lo que dijo PCRE del patron y donde (Lsp.Regex; estaba en linea,
  // revisor del paisaje de la 1.26)
  SF_REGEX_ERROR_EN_FMT =
    '%s (at %d)';

  SR_SEARCH_REGEX_CARA_FMT =
    '[SEARCH-005 INVALID_PARAM] The regular expression gave up on line %d of ' +
    '%s: too much backtracking, or a repeated group too deep for that line ' +
    '(the engine has a step limit and a depth limit). Make it more ' +
    'specific - anchor it, avoid nested repetitions like (a+)+, and write ' +
    'a class instead of a repeated alternative on long lines ([ab]* does ' +
    'what (a|b)* does, with no depth). Nothing more was searched.';

  { Una consulta de varias lineas no casa con nada: la busqueda va linea a
    linea, y daba total 0 sin decir por que - el agente concluia que no habia
    nada parecido y escribia el gemelo, justo lo que el punto 14 de las
    convenciones manda evitar (revision de la 1.13.0). }
  SR_SEARCH_VARIAS_LINEAS =
    '[SEARCH-008 INVALID_PARAM] The query spans several lines, and the ' +
    'search goes line by line: it could match nothing, and "total 0" would ' +
    'not mean the text is not there. Search for ONE characteristic line ' +
    '(the most specific one), then read around the hits. Nothing was ' +
    'searched.';

  SN_SEARCH_GRANDES_FMT =
    '[SEARCH-006] %d file(s) larger than %d MB were not searched: %s';

  { pattern con un FICHERO por raiz: se ignoraba en silencio (1.22.2) }
  SR_SEARCH_EXCLUDE_CON_FICHERO_FMT =
    '[SEARCH-010 INVALID_PARAM] "exclude" leaves files out of a folder, and ' +
    'root is ONE file (%s). Nothing was searched: drop exclude, or give its ' +
    'folder as root.';

  SR_SEARCH_PATTERN_CON_FICHERO_FMT =
    '[SEARCH-009 INVALID_PARAM] "pattern" (%s) picks the files of a folder, ' +
    'and root is ONE file (%s) that it does not pick. Nothing was searched: ' +
    'drop pattern to search that file, or give its folder as root.';

  SR_SEARCH_FICHERO_GRANDE_FMT =
    '[SEARCH-007 INVALID_PARAM] %s is %d MB, more than the %d MB a search ' +
    'reads. Read the part you need with delphi_read (fromline/toline).';

  { una query que es un comodin suelto ('*', '*.fmx'): busca esos caracteres, no
    ficheros; un modelo la mando 6 veces creyendo que listaba (D35 de la 1.29.4). %s =
    la query, dos veces }
  SN_SEARCH_QUERY_COMODIN_FMT =
    '[SEARCH-011] query "%s" is TEXT to find inside the files, so it looks for ' +
    'those characters themselves; to list files by name: delphi_list pattern=%s.';

  SN_SEARCH_MASK_NO_MATCH_FMT =
    '[SEARCH-002] The mask "%s" matched no file here, so nothing was ' +
    'searched: "total 0" does NOT mean the text is not there. pattern ' +
    'takes ONE mask (*.pas) or several separated by ";" (*.pas;*.dfm); ' +
    'without pattern, the Delphi sources are searched.';

  SR_CREATE_SUBDIR_REL_FMT =
    '[CREATE-001 INVALID_PARAM] "dir"="%s" is not valid for creating INSIDE a ' +
    'project. Here "dir" is a SUBFOLDER of the project, relative to it ' +
    'and with as many levels as you want (Domain\Models), or its absolute ' +
    'path when it is inside the project folder: no ".." and only letters, ' +
    'digits, space, dot, hyphen and underscore. An absolute path elsewhere ' +
    'is only for creating a new PROJECT.';
  SR_CREATE_UNIT_NEED_PROJECT =
    '[CREATE-002 INVALID_PARAM] kind=unit needs "project" (the path of the .dpr ' +
    'or .dproj to add the unit to); the folder comes from there, and ' +
    '"dir" is its subfolder. For a STANDALONE unit that no project lists ' +
    'yet: no project, and "dir" = the ABSOLUTE folder to create it in.';
  SR_CREATE_SUELTO_DIR =
    '[CREATE-003 INVALID_PARAM] Without "project", "dir" must be the ABSOLUTE ' +
    'folder in which to create the file (inside your roots).';
  SR_CREATE_SUELTO_NOMBRE_FMT =
    '[CREATE-040 INVALID_PARAM] "%s" is not a file name: a name and nothing ' +
    'else - no folder, drive or stream, and no trailing dot or space. The ' +
    'folder goes in "dir" (or in "project").';
  SN_CREATE_UNIT_SUELTA_FMT =
    '[CREATE-004] CREATED unit %s (%s), %d lines, encoding %s, %s, ' +
    'STANDALONE: no project ' +
    'lists it yet. To put it in one: delphi_config command=add-unit ' +
    '(project = its .dproj, or a .dpr that has none); if ' +
    'its uses is split into {$IFDEF} branches, delphi_edit in the right ' +
    'branch.';
  // Aviso de delphi_edit (no bloquea): un comentario de llave con otra llave
  // dentro. Empieza por *** para que una tanda lo conserve.
  SN_AVISO_LLAVE_ANIDADA_FMT =
    '[EDIT-091] *** WARNING (not blocking): line %d opens a brace ' +
    'comment that has another brace inside. Pascal does not nest braces: ' +
    'the first } closes it and what follows is code, or a real directive ' +
    'if it quotes a brace-dollar one. If you meant to quote it, write ' +
    'the comment with // or with (* *). ***';
  SR_CREATE_INCLUDE_CONTENT =
    '[CREATE-005 INVALID_PARAM] kind=include needs "content": an empty .inc is ' +
    'of no use.';
  SN_CREATE_INCLUDE_FMT =
    '[CREATE-006] CREATED include %s (%s), %d lines, encoding %s, %s. ' +
    'Use it with {$I ' +
    '%s.inc} from the unit that needs it; it is not registered in any ' +
    'project.';
  // Un uses partido en ramas IFDEF (cada rama acaba en su ;): error: y no
  // RECHAZADO, no es politica; es una forma que un escritor no sabe tocar.
  // La clausula reescrita dejaria una coma fuera de su condicional: con unos
  // simbolos no compilaria (removeuses de 'A, B {$IFDEF X}, C{$ENDIF};'
  // dejaba 'A, {$IFDEF X} C{$ENDIF};', E2029 sin X; revisor de version de la
  // 1.18.0). %s = uses / contains.
  SR_USES_RAMA_SIN_LISTA_FMT =
    '[USES-023 DENIED] Rewritten that way, the %s clause would leave a ' +
    'comma outside the conditional ({$IFDEF}...) of the entry it ' +
    'separates, and with some defines it would not compile. Nothing was ' +
    'written. Edit those lines with delphi_edit, keeping each comma inside ' +
    'the conditional of its entry.';

  { una unidad que el uses lleva SOLO dentro de un condicional (UnidadSoloEnCondicional,
    P2 de los revisores de la 1.33): ni esta en todas las configuraciones ni se puede
    poner fuera sin duplicarla en las otras. %s = las unidades, la clausula (su seccion, si la
    hay, y su palabra: Lsp.ProjectUnits.NegativaEnCondicional), el fichero }
  SR_USES_EN_CONDICIONAL_FMT =
    '[USES-027 DENIED] In the %1:s clause of %2:s, only inside a conditional ' +
    '({$IFDEF}, {$IFNDEF}, {$IF}...): %0:s. Each is in some builds and missing in ' +
    'the others, and adding it outside would duplicate it where it is. Move ' +
    'each out of the conditional, or add it to the other branches, with ' +
    'delphi_edit. Nothing was changed.';
  // la clausula ENTERA dentro de un condicional (un IFDEF delante de su uses y su ENDIF
  // detras) y unidades que anadirle (Z2#2 de la revision de la 1.35). %s = la clausula (su
  // seccion, si la hay, y su palabra: ClausulaQueNoAdmiteNuevas), el fichero, las unidades
  SR_USES_CLAUSULA_EN_CONDICIONAL_FMT =
    '[USES-028 DENIED] The %s clause of %s is entirely inside a conditional ' +
    '({$IFDEF}, {$IFNDEF}, {$IF}...), so what is added to it is in some builds ' +
    'and missing in the others: %s. Write it with delphi_edit, inside the ' +
    'conditional or, if that has an {$ELSE}, in that branch. Nothing was changed.';
  SR_USES_EN_RAMAS_FMT =
    '[USES-001 DENIED] The %s clause of %s is split into {$IFDEF} ' +
    'branches (each branch ends with its own ";") and I do not know ' +
    'which one the unit goes in: a unit in one branch only exists on ' +
    'that platform. Add, remove or rename it with delphi_edit in the ' +
    'right branch. Nothing was changed.';

  // Una clausula que no se lee como una lista de entradas: una comilla sin
  // cerrar (la de una ruta con apostrofo que nadie doblo) deja el ';' de la
  // clausula mas abajo, y reescribirla se llevaba el codigo de detras
  // (medido el 25-oct-2026: remove-unit borro el begin y Application.
  // Initialize de un .dpr diciendo REMOVED). %s = uses / contains, el
  // fichero, la entrada
  SR_USES_ENTRADA_ILEGIBLE_FMT =
    '[USES-026 DENIED] The %s clause of %s does not read as a list of ' +
    'units: "%s" is not an entry (a quote left open, or code after a ' +
    'unit), so where the clause ends cannot be told. Nothing was changed: ' +
    'fix that line with delphi_edit.';
  { ...y la que lleva una unidad por rama, sin coma entre ellas (Lsp.ClausulaUses.UnaAUna): esta bien,
    se lee y se compila, pero los escritores de la clausula no saben tocarla (LC7 de la 1.38: decia
    USES-026, "arregla esa linea"). %s = lo mismo }
  SR_USES_ENTRADA_EN_RAMAS_FMT =
    '[USES-030 DENIED] The %s clause of %s has an entry with a unit per branch of a conditional, with ' +
    'no comma between them: "%s". It is right and it compiles, but this operation only rewrites ' +
    'clauses with one unit per entry. Nothing was changed: write the line with delphi_edit (old/new).';

  { Un parametro que no va con el modo (Lsp.Guard.ParametroQueNoVa, como las
    hermanas; era una nota y la tool contestaba igual, 1.22.2) }
  SR_COMPONENTS_NO_VA_CON_MODO_FMT =
    '[COMP-011 INVALID_PARAM] "%s" does not go with %s (it would be ' +
    'ignored): platform= gives the library paths of that platform, a ' +
    'different question from the installed packages. Nothing was done: %s ' +
    'takes %s.';

  SN_REPORT_KIND_FMT =
    #10 +
    '[REPORT-001] (NOTE: "%s" is not one of the kinds I handle, so I ' +
    'filed it as "bug". The valid ones: bug, limitation, suggestion, ' +
    'question.)';
  { Sin title se guarda (es opcional), pero el nombre queda en fecha, hora y
    tipo, y en list no se distingue de los demas: se guardaba sin decirlo
    (P10 de la 1.29.1, Hermes 8-nov) }
  SN_REPORT_SIN_TITULO =
    '[REPORT-015] Saved without a title: its name is only date, time and ' +
    'kind, which is all command=list shows of it. A one-line title= becomes ' +
    'part of the name.';

  { Calentamiento del motor: definition vacia con hover lleno (medido por
    Hermes, 2026-09-22). Es "todavia no", asi que va como error: (corrige y
    repite) y no como RECHAZADO (cambia de rumbo). Y la otra causa, lo que no
    contesta nunca (LO_QUE_EL_MOTOR_NO_DICE). No hay juez que las separe: se
    dicen las dos. (Decia tambien un metodo cuyo cuerpo es solo ";", del 31-oct:
    desde que se le dan los ajustes enteros lo contesta, 96 de 96, 24-dic-2026.) }
  { Lo que DelphiLSP no resuelve nunca, preguntado tambien desde las demas apariciones: medido con el motor a
    pelo el 24-dic-2026 (test_matriz_del_motor_138, SIN_RESPUESTA) y, un nombre escapado, el 27-dic-2026
    (test_fricciones_139, P3). UNA lista para los mensajes que lo dicen }
  LO_QUE_EL_MOTOR_NO_DICE = 'the type parameter (T) of a generic method, a field of type T of a generic class seen ' +
    'through an instance of it (or from another unit), an interface method that a property of that interface reads or writes, ' +
    'a constant declared inside a class asked at its declaration when its own unit does not use it (ask at a use), ' +
    'a use of a name written with & (&Type: it resolves only where it is declared, and delphi_hover not even there), ' +
    'the name of a unit in its own header (ask at a uses clause that names it)';
  // (no se sabe si aun indexa o si no lo dira nunca, y se dicen las dos)
  SR_LSP_WARMING =
    '[LSP-025 DENIED] The engine recognizes the symbol at that ' +
    'position (hover answers) and gives no definition for it. If the ' +
    'project has just been opened it may still be indexing: repeat the ' +
    'same call once, the position is correct. If the ' +
    'answer is the same, the engine never gives it: ' + LO_QUE_EL_MOTOR_NO_DICE +
    '. Its declaration, by name: delphi_symbols filter=<name>.';
  SR_REFS_WARMING_FMT =
    '[LSP-002 DENIED] The engine recognizes "%s" (hover answers) ' +
    'and gives no definition for it. If the project has ' +
    'just been opened it may still be indexing: repeat the same call ' +
    'once, with the same arguments. If the answer is the same, ask at ' +
    'its declaration (delphi_symbols filter=<name>). The engine never ' +
    'gives it for ' + LO_QUE_EL_MOTOR_NO_DICE + '.';
  SN_DEF_DEL_COMPILADOR_FMT =
    ' [LSP-063] [note: "%s" is built into the compiler and no source declares it: the ' +
    'engine points at the top of System.pas.]';

  SR_REFS_NO_DEFINITION_FMT =
    '[LSP-003 NOT_FOUND] The compiler does not resolve "%s" at that ' +
    'position, so there is nothing to anchor the references to. It is ' +
    'almost always because you are pointing at text that is not a ' +
    'symbol: inside a string, in a comment, on a reserved word, or at an ' +
    'identifier of another unit that this project does not compile. ' +
    'Point INSIDE the identifier on a real line of code: lines and ' +
    'columns are 0-BASED here and 1-based in delphi_read, so line N of a ' +
    'read is N-1 here (delphi_symbols filter=<name> gives both). The engine ' +
    'never gives it either for ' + LO_QUE_EL_MOTOR_NO_DICE + '. It can ' +
    'also happen if the project has no usable configuration: ' +
    'delphi_config command=view tells you whether it has one.';

  SR_LSP_LINE_RANGE_FMT =
    '[LSP-004 INVALID_PARAM] Line %d does not exist in %s, which has %d ' +
    'lines. Remember that lines here count from 0 (the last one is %d), ' +
    'while delphi_read numbers them from 1.';

  SR_LSP_CHAR_RANGE_FMT =
    '[LSP-005 INVALID_PARAM] Column %d does not exist on line %d (line %d ' +
    'in delphi_read), which has %d characters: "%s". Columns also count ' +
    'from 0, and you must point INSIDE the identifier.';

  SR_LSP_NEGATIVE_FMT =
    '[LSP-006 INVALID_PARAM] Line %d and column %d: there are no ' +
    'negative positions.';

  { El "path" de las tools de POSICION (definition, hover, completion,
    signature, references, rename_symbol). Estaba heredado de una clase base
    comun con delphi_symbols, asi que las SEIS anunciaban que aceptan una
    CARPETA - cosa que solo hace symbols. Compartir la clase base hizo
    compartir una descripcion que era verdad en una sola de ellas: el olor de
    siempre, pero al reves (medido 2026-09-20 leyendo el esquema de
    delphi_definition). }
  { "exit=0" y NADA mas es indistinguible de una respuesta que se ha roto por
    el camino, y lo primero que hace quien la recibe es repetir la llamada.
    En "diff" el silencio SIGNIFICA algo -no hay cambios-, que es justo lo que
    se estaba preguntando; en otras ordenes significa "fue bien y esta no
    imprime nada". Decirlo cuesta una linea. Medido 2026-09-20 preguntando por
    el diff de un arbol limpio. }
  { Cuatro caracteres, "null", como respuesta entera. Es correcto -el motor no
    ha resuelto nada- y es ilegible: no dice si apuntaste mal, si falta la
    configuracion del proyecto o si ahi de verdad no hay nada que resolver, y
    las tres se arreglan de forma distinta. Una respuesta que no se puede
    leer cuesta una llamada, y a veces tres. }
  SN_LSP_NULL_NOTE =
    '[LSP-029] null - the engine resolved nothing there. It is not an ' +
    'error: it simply has no answer. The four causes, most frequent ' +
    'first: (1) the position does not fall INSIDE an identifier - lines ' +
    'are 0-BASED here and 1-based in delphi_read, so line N of a read is ' +
    'N-1 here; (2) the file has no project configuration and the engine ' +
    'cannot cross units (the warning next to this says so, if it ' +
    'appears); (3) there is a reserved word, a literal or a comment ' +
    'there, and no symbol to resolve; (4) the engine never answers there: ' +
    'Result and Self, ' + LO_QUE_EL_MOTOR_NO_DICE + '. To see what is on ' +
    'that line, delphi_read; to locate a symbol by name, delphi_symbols ' +
    'filter=<name>, which gives you the line already split into 1-based ' +
    'and 0-based.';

  SN_GIT_DIFF_CLEAN =
    '[GIT-001] (no differences: NOTHING has changed compared to what was ' +
    'compared. The command went fine; git prints nothing when there are ' +
    'no changes.)';

  SN_GIT_SILENT_OK_FMT =
    '[GIT-002] git %s: done (git prints nothing on success).';
  { restore acaba en silencio y es SIEMPRE --staged: Hermes (15-oct-2026, sobre
    la 1.19.2) leyo en un stash pop el consejo de git "use git restore to
    discard", llamo a restore y el arbol siguio sucio. Se dice que hizo y como
    se descarta de verdad. }
  SN_GIT_RESTORE_SOLO_INDICE =
    '[GIT-077] restore only took those paths out of the index (the add is ' +
    'undone): the working tree keeps its changes. To discard a file''s ' +
    'changes: command=stash with its paths - they go back to HEAD and the ' +
    'change stays in the stash.';
  { El estado que git imprime POR SU CUENTA no pasa por la exclusion de la
    papelera (V66 de la 1.23.1): stash pop va con --quiet y detras NUESTRO
    estado, el de command=status. %s = ese estado }
  SN_GIT_ESTADO_TRAS_POP_FMT =
    '[GIT-083] The working tree now, as command=status shows it:'#10'%s';
  { ...y un commit sin nada preparado (lo dice git: diff --cached --quiet)
    imprimia ese status con la papelera y "nothing added to commit but
    untracked files present", que invita a anadirla. %s = NUESTRO estado }
  SN_GIT_COMMIT_SIN_NADA_FMT =
    '[GIT-084] Nothing is staged, so nothing was committed: add the files ' +
    'first (command=add with their paths), or give them to commit in ' +
    'paths. The working tree, as command=status shows it:'#10'%s';
  { ...y el commit con paths (1.33) cuyas rutas no cambian respecto a HEAD:
    git sale con 1 e imprime su status, papelera incluida. %s = NUESTRO estado }
  SN_GIT_COMMIT_RUTAS_SIN_CAMBIOS_FMT =
    '[GIT-097] Those paths have no changes against HEAD, so nothing was ' +
    'committed. The working tree, as command=status shows it:'#10'%s';
  { ...y el commit con paths que fallo DESPUES de prepararlas (sin identidad, un
    gancho): se quedan preparadas, y se dice (D6). %s = las rutas }
  SN_GIT_COMMIT_RUTAS_PREPARADAS_FMT =
    '[GIT-100] This call staged %s before the commit failed: they stay staged. ' +
    'command=restore with the same paths unstages them.';
  { untrack acaba en silencio (--quiet) y solo toca el indice: se dice que
    hizo y que viene despues (1.21.4). }
  SN_GIT_UNTRACK_SOLO_INDICE =
    '[GIT-081] untrack only took those paths out of the index: git stops ' +
    'following them, the files stay on disk, and the next commit records ' +
    'their removal. To keep them out for good, list them in .gitignore ' +
    '(command=status shows them as untracked now).';
  { add de un IGNORADO: con :(literal,icase) (H10 de la 1.19.2) git dice
    "pathspec ... did not match any files" y no "paths are ignored", y el
    agente creia que el fichero no existia (medido el 15-oct-2026). Lo dice
    git check-ignore, con su regla; la de fuera del arbol, sin su ruta. }
  SN_GIT_ADD_IGNORADO_FMT =
    '[GIT-078] git ignores %s: add does not stage an ignored path, and this ' +
    'tool has no option to force it. If it belongs in the repository, change ' +
    'that rule; if not, leave it out of "paths". command=status shows what ' +
    'is staged now.';
  SF_GIT_IGNORADO_POR_FMT = '%s (rule "%s", %s line %s)';
  SF_GIT_IGNORADO_FUERA_FMT =
    '%s (rule "%s", from an exclude file of git outside this working tree)';
  { Una CONSULTA vacia (log, tag, branch, stash list...) no es un exito sin
    mas: no hay nada que mostrar (revision de la 1.17.0). }
  SN_GIT_CONSULTA_VACIA_FMT =
    '[GIT-060] (git %s found nothing to show: nothing matches, or there is ' +
    'nothing to list. It finished fine; it is not a lost answer.)';
  { Un log -S/-G vacio: que miran y como comprobar el texto. -S y -G
    distinguen mayusculas y -i las iguala (medido el 7-oct-2026: -Srelease
    126 commits, con -i 185). }
  SN_GIT_PICKAXE_VACIO =
    '[GIT-058] search looks for exactly that text, capitals included, in ' +
    'what each commit adds or removes: no commit does. delphi_search ' +
    'shows where a text is today.';

  SP_LSP_FILE_PATH =
    'ONE Delphi source (.pas/.dpr/.dpk/.inc); a folder: delphi_symbols.';

  SP_SYMBOLS_PATH =
    'A Delphi file (.pas/.dpr/.dpk/.inc): its symbols. A FOLDER: what ' +
    'each unit OFFERS (interface: types, classes, routines, properties, ' +
    'uses), no bodies - ONE call to map code you did not write.';

  { El resumen de una carpeta tenia un tope de 60 UNIDADES y no de tamano:
    src\Server daba 40K de una vez, y lo que no cabia solo decia
    "truncated" (revisor de tokens, 4-oct-2026). %d: el tope en caracteres;
    %d: cuantas no entraron; %d: cuantas nombra notShown (tiene tope: decia
    que las nombraba todas, revision de la 1.13.0). }
  SN_SYMBOLS_DIGEST_FUERA_FMT =
    '[LSP-034] The digest stops at about %d characters: %d units are not ' +
    'in it, and "notShown" names %d of them (relative to the folder). Ask ' +
    'for one of them by its path, or for a subfolder.';

  SN_SYMBOLS_DIGEST_NOTE =
    '[LSP-007] This is the DIGEST: only what each unit declares in its ' +
    'interface, read as text and without the semantic engine. For the ' +
    'detail of one unit (with ranges and nesting) call with the file; to ' +
    'read it whole, delphi_read. If a unit is missing or something looks ' +
    'odd, do not rely on the digest to edit: read the file.';

  { Lo que un contenedor del arbol lleva dentro, detras de su linea: la
    descripcion de delphi_symbols lo promete asi, en ingles ('+N inside'),
    y el arbol lo escribia en castellano y en linea (revisor de tokens del
    4-oct-2026). }
  SF_SYMBOLS_DENTRO_FMT =
    ' (+%d inside)';

  SP_SYMBOLS_MODE =
    'Only for a FILE. summary = skeleton (sections, members, lines; ' +
    'containers say how many they hold) | full = LSP tree with ranges, ' +
    'no repeats. Omitted: full if small, summary if large.';

  SP_SYMBOLS_FILTER =
    'For a file: only symbols whose name contains this ' +
    '(case-insensitive), with line and declaration. Ignores mode. Cheap ' +
    'way to find a method.';

  { Decia "lineas 0-based" y desde v1.0.4-beta los @N son 1-BASED, como los
    de delphi_read: la nota se quedo describiendo el comportamiento viejo.
    Importa porque las tools de LSP (definition, hover, references,
    completion, signature, rename) SI toman 0-based, asi que un agente que se
    creyera la nota apuntaba una linea mas abajo. Ahora se dicen las dos
    cosas, que es lo unico que no se malinterpreta. }
  SN_SYMBOLS_SUMMARY_NOTE =
    '[LSP-008] SUMMARY: each line is the declaration as written in the ' +
    'source; @N is 1-based (delphi_read), the LSP tools take @N-1; (+N ' +
    'inside) = members of a container: filter="name" finds one (line and ' +
    'line0 split), mode="full" gives ranges. Top-level "symbols" live in ' +
    'no section (a .dpr).';

  { El filtro busca por NOMBRE y antes buscaba dentro de la firma renderizada,
    asi que filter="string" sacaba nueve cosas por su TIPO. Al arreglarlo, esa
    llamada pasa a dar cero - y cero sin explicacion se lee como "aqui no hay
    nada". }
  SN_SYMBOLS_FILTER_NONE =
    '[LSP-009] No matches. This searches by symbol NAME, not by type nor ' +
    'by the text of the signature: to search text inside the source use ' +
    'delphi_search, and to see the whole skeleton, mode="summary".';

  SN_SYMBOLS_AUTO_FMT =
    '[LSP-010] The full tree was %d characters, so here is the summary. ' +
    'With mode="full" you get it whole; with filter="name" only what you ' +
    'are looking for.';

  { lo que hace delphi_config sin command y view sin section, UNA vez: el
    esquema, su texto, la regla de "lo que no va" y el codigo. command estaba
    en tres formas y seis sitios de Mcp.Tools.Config; section, otra vez a
    mano en ViewConfig (WHEN SEEN de F1 de la 1.29) }
  CFG_COMANDO_POR_DEFECTO = 'view';
  CFG_SECTION_POR_DEFECTO = 'summary';
  SP_CONFIG_SECTION =
    'view only: ' + CFG_SECTION_POR_DEFECTO +
    ' (default) | platforms (state, reasons) | searchpaths (by group) | ' +
    'deploy (files by platform) | units (all project units) | all ' +
    '(everything, large).';

  SN_CONFIG_SECTIONS =
    '[CFG-005] This is the summary. The detail, by section: ' +
    'section=platforms | searchpaths | deploy | units. section=all ' +
    'brings everything together (large).';

  { Regla 11 de las convenciones: "error:" es "no he podido (no existe, no
    cuadra, falta un parametro): corrige y repite"; "RECHAZADO:" es "te lo he
    denegado a proposito, no insistas". Un fichero que no esta es el ejemplo
    literal de la primera, y este texto llevaba la segunda: al agente que se
    equivocaba de nombre se le decia que se rindiera (medido 2026-09-20).
    delphi_list y delphi_search ya lo hacen bien sobre la misma entrada. }
  { El motor de ese proyecto lo paro el propio servidor: su carpeta se movia
    o se borraba, o git reescribia el arbol (switch, merge, stash, pull de
    otro agente). Quien tenia una peticion en vuelo lo recibe AL INSTANTE, no
    al acabar su plazo de 30 o 60 s (29-sep-2026). Con etiqueta: lo lee un
    agente, que tiene que saber que basta con repetir. Y el motor que se
    acabo SOLO: el servidor lo retira igual, y a quien tenia una peticion en
    vuelo no se le dice que su carpeta se movia (sexta revision). }
  SR_LSP_ENGINE_STOPPED =
    '[LSP-033 DENIED] The LSP engine of that project is not running any ' +
    'more: this server stopped it - its folder was being moved or ' +
    'deleted, git was rewriting the tree (switch, merge, stash, pull), ' +
    'or the engine had stopped answering - or its process had ended by ' +
    'itself. Repeat the request - at the new place if the folder was ' +
    'moved: a new engine starts with it.';

  { Como acabo un motor que este servidor paro, cuando no acabo limpio o no
    contesto a `shutdown` en su plazo (30-sep-2026). Al log del servidor: con
    el modo sin cuadro puesto al motor, Windows ya no apunta su caida en el
    Visor de eventos (medido ese dia), que es donde se encontraron. Sin
    etiqueta: no lo lee un agente. }
  SL_LSP_ENGINE_ENDED_FMT =
    'lsp: ENGINE %s exit=$%x shutdown asked=%s answered=%s';

  { Los motores que para el barrendero de la sesion (30-sep-2026): el COLGADO
    -algo en vuelo y ninguna senal de vida en su plazo- y el que nadie usa. }
  SL_LSP_ENGINE_HUNG_FMT =
    'lsp: ENGINE %s stopped by the server: something in flight and no sign ' +
    'of life (no message, no CPU, no I/O) for %d s, and no answer when asked';

  SL_LSP_ENGINE_IDLE_FMT =
    'lsp: ENGINE %s stopped by the server: not used for %s min';

  { El tope de motores ([Server] MaxEngines, 4-oct-2026): el menos usado de
    los que no trabajan deja sitio al que llega. %s: el motor que se para;
    %d: el tope; %s: el que llega. }
  SL_LSP_ENGINE_LRU_FMT =
    'lsp: ENGINE %s stopped by the server: MaxEngines=%d reached, and it ' +
    'was the least recently used one; it makes room for %s';

  { C32 de la 1.28: el motor fija a que fichero va cada unidad al cargar el
    proyecto y no lo vuelve a mirar (medido a pelo); si el in '...' de la fuente
    principal cambia, se rehace. %s: el motor; %s: la fuente principal. }
  SL_LSP_MAPA_CAMBIO_FMT =
    'lsp: ENGINE %s stopped by the server: the units %s lists by in ''...'' ' +
    'changed, and an engine fixes them when it loads the project; the next ' +
    'request starts another';

  { El servicio sin la ventana que RunService le da a la aplicacion de la
    VCL (30-sep-2026): sin ella el bucle principal no recibe el WM_QUIT del
    marco de servicios y el proceso no se va al parar. }
  SL_SYS_SERVICE_NO_WINDOW =
    'service: the application window could not be created - after a stop ' +
    'this process will not leave by itself, and the system ends it about ' +
    'thirty seconds later';

  { Una carpeta que se esta yendo no arranca motores: el que arrancase
    volveria a retenerla (29-sep-2026). }
  SR_LSP_FOLDER_LEAVING_FMT =
    '[LSP-032 DENIED] "%s" is inside a folder that is being moved, ' +
    'deleted or rewritten by git right now, and no LSP engine is started ' +
    'there. Repeat the request in a moment - at the new place if the ' +
    'folder was moved.';

  { LA salida de una ruta que el agente nombra y no existe: la llevan todos los
    "no existe" de una ruta (los concatenan aqui, en su constante). Solo la decia
    LSP-011: desde la candidata, tras un WS-008 Hermes necesito dos intentos o
    mas la mitad de las veces y tras un LSP-011 casi siempre acerto a la primera
    (A2 de la 1.29.3; C4/W3 de la 1.29.2, ~25 textos con su frase). La regla y su
    comprobacion, en test_ruta_no_existe_1293 }
  SF_RUTA_NO_EXISTE_SALIDA =
    ' Check the name and the folder: delphi_list root=<the folder it should be in> shows what is ' +
    'really there, and delphi_search finds it by content.';

  SR_LSP_NO_FILE_FMT =
    '[LSP-011 NOT_FOUND] %s does not exist.' + SF_RUTA_NO_EXISTE_SALIDA;

  { Un motor sin ajustes de proyecto NO publica diagnosticos: ni de una unidad
    valida ni de un error de sintaxis (medido 2026-10-06: 4,5 min y 80 s en
    "in-progress"; Hermes, la VM 13.2, se fue a los 300 s de su cliente). Se
    dice antes de arrancar un motor para nada. Una unidad que ningun proyecto
    lista pero que vive junto a uno SI se analiza con los de ese proyecto
    (medido el mismo dia: E2029 al momento). }
  SR_LSP_LINT_SIN_AJUSTES_FMT =
    '[LSP-035 NOT_FOUND] %s has no project settings to be linted with: no ' +
    '.dproj serves it - none in its folder or the ones above, and none near ' +
    'that lists it or has its folder in the search path. The engine ' +
    'compiles a unit with the settings of a project and, with none, never ' +
    'answers - nothing was linted. Put it in a project (delphi_config ' +
    'command=add-unit, or add-searchpath to its folder) or create one ' +
    '(delphi_create), and lint it again.';

  { ...y un .inc, que no es una unidad: el motor lo compila DENTRO de la que
    lo incluye, y de el solo no publica nunca (medido el 24-oct-2026: tres
    lineas junto a su .dproj, "in-progress" seis minutos; Fable sobre la
    1.22.2, B5). Se dice antes de arrancar el motor, como LSP-035 }
  SR_LSP_LINT_INCLUDE_FMT =
    '[LSP-051 INVALID_PARAM] %s is an include file: the engine compiles it ' +
    'inside the unit that includes it ({$I}), and on its own it never ' +
    'publishes a lint - nothing was linted. The lint of that unit does not ' +
    'show its errors either: build the project (delphi_build).';

  { La ruta existe, pero es de otro tipo - que no es lo mismo que no existir.
    Medido 2026-09-20: delphi_read sobre la raiz del repo contestaba "no
    existe" de una carpeta con 20 entradas, y el agente se iba a buscar una
    ruta que tenia delante. }
  { El espejo del anterior: delphi_list y delphi_package sobre un README.md
    que existe contestaban "directory not found", conflando "no esta" con "no
    es de ese tipo" igual que delphi_read al reves (medido 2026-09-20). }
  { Una mascara que no casa con NADA y una carpeta vacia contestaban lo
    mismo: total 0 y files vacio (sin llaves aqui: cierran el comentario).
    delphi_symbols presume en su propia
    negativa de haber arreglado justo esto ("antes te devolvia una lista
    vacia, que parecia decir que la unit no tiene nada") y el arreglo no
    habia viajado hasta aqui - medido 2026-09-20 sobre src\, que tiene 55
    fuentes. }
  { delphi_projects escondia las copias de seguridad y los artefactos del IDE
    sin decirlo: apuntarlo a __delphi-patch contestaba total 0 teniendo dos
    .dproj dentro. delphi_list ya contaba lo oculto y te lo ensenaba si
    NOMBRABAS esa carpeta como raiz; el arreglo no habia viajado hasta aqui.
    Lo vio David el 2026-09-20 preguntando si esto deberia leer __delphi-patch
    para declarar proyectos - no debe declararlos, pero si decir que estan. }
  { Dentro de la jaula pero en una carpeta declarada de SOLO LECTURA. No es
    la jaula: la jaula dice "ahi no entras" y esta dice "ahi miras y no
    tocas", asi que el texto tiene que distinguirlo o el agente se pone a
    buscar un problema de roots que no tiene. Nace el 20-sep-2026 para los
    clones de referencia que viven dentro del repo con su propio git. }
  { Un identificador corto (una variable local de una letra) saca cientos de
    homonimos, y volcarlos enteros hizo una respuesta de 78 KB que el cliente
    MCP rechazo ENTERA - el agente no vio ni las referencias buenas. Se listan
    los primeros y se dice cuantos hay. Medido 2026-09-20. }
  { La ruta cae dentro de la jaula por el TEXTO, pero un enlace del camino
    lleva fuera. Merece mensaje propio y no el de la jaula: quien lo lea tiene
    que entender que su ruta no esta mal escrita, que lo que pasa es que esa
    carpeta no es lo que parece. Encontrado el 2026-09-20 por un agente
    auditor: un junction dentro del root apuntando a
    C:\Windows\System32\drivers\etc hacia que delphi_list listara ese sitio y
    delphi_read devolviera el hosts de la maquina - y se podia plantar un
    fichero fuera. Y uno que el servidor no puede seguir (una ACE le quita los
    atributos) tambien: no se sabe adonde lleva (V4 de la 1.23). }
  SR_JAIL_LINK_FMT =
    '[GUARD-001 DENIED] "%s" looks like it is inside the allowed ' +
    'workspaces, but some part of the path is a LINK (junction or ' +
    'symlink) that leads outside them, or one the server is not allowed ' +
    'to follow, and the jail is measured on the real target, not on the ' +
    'name. You did not mistype the path: that folder is not what it looks ' +
    'like. If the link should be allowed, it is the operator who adds its ' +
    'TARGET to Roots= of your [Workspace.<name>] (or, for one the server ' +
    'cannot follow, lets its account read the link).';

  // P4-a de la 1.18.0: la carpeta en la que de verdad se escribiria (por un
  // enlace del camino) no es de escritura; vale para los cuatro motivos
  // (fuera de las raices, referencia, solo lectura, un vault: revisor, B-5)
  SR_SUSTITUCION_CARPETA_REAL_FMT =
    '[GUARD-037 DENIED] "%s": some part of the path is a LINK, and the ' +
    'folder this file really sits in is not one this session writes in ' +
    '(outside the roots, a reference, a read-only folder or a vault). The ' +
    'temporary file and the replace would be born there. Nothing was ' +
    'written.';

  // la hermana de GUARD-037 para quien QUITA o PONE una entrada (borrar,
  // mover): la carpeta real que la contiene (revisor 4.8 de la 1.18.0, M2)
  SR_ENTRADA_CARPETA_REAL_FMT =
    '[GUARD-038 DENIED] "%s": some part of the path is a LINK, and the ' +
    'folder this entry really sits in is not one this session writes in ' +
    '(outside the roots, a reference, a read-only folder or a vault): ' +
    'removing, moving or creating it would happen there. Nothing was done.';

  { ...y la entrada que esta DE VERDAD en la papelera, nombrada por un enlace que
    no lo dice: sus reglas (de quien es la copia, su marca) solo se aplican por su
    ruta alli. Por el enlace, delete la metia en otra papelera y move la sacaba
    dejando su marca huerfana (S1d del cierre de la 1.32.0, medido). %s = la ruta }
  SR_ENTRADA_PAPELERA_POR_ENLACE_FMT =
    '[GUARD-048 DENIED] "%s" reaches into the trash (__delphi-patch) through a ' +
    'LINK. A copy in the trash is restored or purged by its own path there ' +
    '(delphi_list includetrash=true shows it), where whose copy it is can be ' +
    'told. Nothing was done.';

  // la gemela de GUARD-001 para un ENLACE DURO: el mismo fichero con otro
  // nombre que esta sesion no lee (2al-H2, 1.21.1)
  SR_JAIL_ENLACE_DURO_FMT =
    '[GUARD-041 DENIED] "%s" is a hard link: the same file also has a name ' +
    'outside what this session can read, and reading it here would be ' +
    'reading that one. Nothing was read. If you need its content, it is ' +
    'the operator who can copy it into your roots (delphi_report); this ' +
    'name itself you can delete or move.';
  SR_JAIL_ENLACE_DURO_SIN_NOMBRES_FMT =
    '[GUARD-042 DENIED] "%s" has %d names (hard links) and Windows does not ' +
    'list them here, so I cannot tell whether one is outside your roots. ' +
    'Nothing was read.';
  // ...y la de ESCRIBIR dentro de uno: delphi_upload escribe en el fichero
  // (sus trozos se anaden), no pone uno nuevo con un renombre (1.21.1)
  SR_ESCRITURA_EN_ENLACE_DURO_FMT =
    '[GUARD-043 DENIED] "%s" has %d names (a hard link): this tool writes ' +
    'INTO the file, so the bytes would change under every name, and one ' +
    'may be outside your roots. Nothing was written. Delete this name ' +
    'first (delphi_delete moves only this one to the trash; the others are ' +
    'not touched) and write it again.';

  // la gemela de GUARD-001 para la zona de biblioteca (M1 de la 1.18.0)
  SR_JAIL_LINK_BIBLIOTECA_FMT =
    '[GUARD-036 DENIED] "%s" looks like it is inside the IDE''s library ' +
    '(the Library Search Path, read-only), but some part of the path is a ' +
    'LINK (junction or symlink) that leads outside it, and the jail is ' +
    'measured on the real target, not on the name. What is behind that ' +
    'link is not read.';

  { Un virtual y su override no son dos simbolos: son el mismo metodo a dos
    alturas de la jerarquia. Preguntando por el de la base, las llamadas
    reales -que resuelven SIEMPRE a la hija- se iban a la lista de homonimos
    y la respuesta era "no lo llama nadie" sobre un metodo con dos llamadas.
    Un agente actua sobre eso borrando la base de la jerarquia. }
  SN_REFS_FAMILY_NOTE =
    '[LSP-012] Among the confirmed ones, some are marked with ' +
    'via:"override": they do not resolve to THIS method but to one of ' +
    'its inheritance family (the virtual one and whoever overrides it, ' +
    'or the other way round). Those with header:true are that relative''s ' +
    'own declaration or implementation, not a call. The others are calls, ' +
    'counted as its uses on purpose: a ' +
    'call through a variable of the child class always resolves to the ' +
    'child, so asking about the virtual of the base class the answer ' +
    'would have been "nobody calls it" for a method that has calls. If ' +
    'you are going to RENAME, careful: the whole family has to be ' +
    'renamed at once or the override stops overriding.';

  SN_REFS_REJECTED_CAP_FMT =
    '[LSP-013] %d of the %d discarded are listed: a short identifier ' +
    'yields hundreds and the whole answer does not fit in the client. ' +
    'The full count is in rejectedHomonyms; if you need to see them all, ' +
    'ask about a smaller scope (a specific file as path) or use ' +
    'delphi_search wholeword=true, which pages.';

  { El motor contesta una ubicacion SIN carpeta (file:///UEmo.pas): DelphiLSP
    la pierde con un caracter mas alla de U+FFFF en la ruta (un emoji), medido
    en crudo el 14-oct. LSP-038 y LSP-014 decian "de fuera" de una unidad que
    estaba al lado (punto 5 de la 1.18.2). %s = el identificador, el fichero. }
  SR_LSP_MOTOR_SIN_CARPETA_FMT =
    '[LSP-043 NOT_FOUND] The engine answered "%s" in %s WITHOUT its folder: ' +
    'DelphiLSP loses the folder when a path in the project''s tree has a ' +
    'character beyond U+FFFF (an emoji, for one) or half a character - ' +
    'measured, also for the neighbours of such a folder. The unit is not ' +
    'outside this workspace. To use definition, hover and references there, ' +
    'take that character out of the folder''s name.';

  { ...y el lint de un fichero bajo esa ruta sale VACIO: delphi_diagnostics
    decia "0 errors" de un E2003 que estaba en el fichero (M3 de los revisores
    de cierre; medido el 14-oct con el motor solo, el de bin\ que lanza este
    servidor: en una carpeta llana y en una con enye publica el E2003). Se
    dice ANTES de arrancar un motor para nada, como LSP-035. %s = el fichero. }
  SR_LSP_LINT_MOTOR_PIERDE_FMT =
    '[LSP-045 NOT_FOUND] %s cannot be linted: DelphiLSP publishes an EMPTY ' +
    'list for a file under a path that has a character beyond U+FFFF (an ' +
    'emoji, for one) - measured - so "0 errors" there would be false. The ' +
    'unit is not outside this workspace. To lint it, take that character ' +
    'out of the folder''s name (delphi_move renames a folder).';

  { "No lo se" y "se que no" no son lo mismo, y acababan en el mismo saco.
    Un nombre escrito en un comentario o dentro de una cadena no lo resuelve
    el motor -ahi no hay simbolo- igual que no resuelve lo que se quedo sin
    presupuesto de validacion, y las dos cosas caian en "unverified". Como
    delphi_rename_symbol bloquea el rename con UNO solo, documentar un
    identificador dejaba esa tool inservible sobre el. Medido 2026-09-21
    sobre MaskDriveText de este repo: 18 confirmadas, 6 unverified, las SEIS
    comentarios. }
  { El motor puede contestar con un fichero de OTRO sitio. Sin .delphilsp.json
    ni .dproj cerca la unit va SIN CONFIGURAR, y el indice del motor -que
    sobrevive al reinicio del servidor- conserva units del mismo nombre vistas
    en otras sesiones. Medido 2026-09-21: preguntando por un simbolo de la
    jaula A, la definicion resolvia a un fichero de la jaula B de una bateria
    anterior; al borrar ese fichero, caia en el de una tercera. La llamada
    entera moria con un RECHAZADO de jaula que ADEMAS escupia la ruta ajena:
    una respuesta imposible y una fuga en el mismo sitio. El %s es el
    IDENTIFICADOR, nunca la ruta de fuera. Y desde P2 de la 1.18.0 la otra
    causa, la de un proyecto CONFIGURADO: una unit que su .dpr nombra con
    ruta fuera de las raices (la misma que niega LSP-038); el texto decia que
    casi siempre era una unit sin configurar. }
  SR_REFS_TARGET_OUTSIDE_FMT =
    '[LSP-014 DENIED] "%s" resolves to a definition OUTSIDE this ' +
    'workspace, so I do not search for its uses: what I found here would ' +
    'not be uses of that symbol, and telling you nobody uses it would be ' +
    'worse than not answering. Two things cause it: a unit the project''s ' +
    '.dpr names with a path outside the roots (bring that unit into the ' +
    'workspace or take it out of the project), or an UNCONFIGURED unit (no ' +
    '.dproj serves it: none lists it or has its folder in the search path), ' +
    'which the engine resolves against another unit with the same name that ' +
    'it indexed before - then put it in its project (delphi_config add-unit ' +
    'or add-searchpath), so that it gets configured. ' +
    'delphi_definition and delphi_hover deny it the same way (LSP-038).';

  SN_REFS_ILEGIBLES_FMT =
    '[LSP-040] %d file(s) of the scope could not be read (another process ' +
    'holds them, or the gate refused): they are listed in "unreadable" and ' +
    'were NOT scanned, so a reference in them is not here. ' +
    'delphi_rename_symbol refuses while any is listed.';
  { %0:d los que no se preguntaron, %1:d los que si }
  SN_REFS_SIN_JUZGAR_FMT =
    '[LSP-058] %0:d more use(s) of the name were found and NOT checked: only the first %1:d are asked ' +
    'to the engine. The lists here are not complete. delphi_search shows every place by its text.';
  { %0:d los que no se preguntaron, %1:d los ficheros que se abren }
  { por que quedan sin verificar los que SI se preguntaron (R6 de la 1.38). Los dos sitios, medidos el
    23-dic-2026 con 14 formas de uso: with, metodo anonimo, case, indice, @, codigo con errores antes y
    una instruccion suelta dentro de un IFDEF que no se compila SI los contesta }
  SN_REFS_SIN_RESOLVER_FMT =
    '[LSP-060] %d of "unverified": the engine was asked and has no answer for that name there. ' +
    'It has none inside an asm block, in a routine inside an IFDEF this build skips, right ' +
    'before a < in a constant, in an include file (.inc), in a unit its project does not compile, for a ' +
    'name whose unit it ' +
    'does not see, nor for ' + LO_QUE_EL_MOTOR_NO_DICE + '. ' +
    'delphi_definition on one asks it again.';
  { ...y una unidad que ningun proyecto compila: "scope" es su carpeta. Iba pegado a los que quedaban sin verificar;
    sin ninguno (1.38), la respuesta decia "dos usos, sin dudas" con otro en la carpeta de al lado }
  SN_REFS_SIN_PROYECTO =
    '[LSP-064] No project compiles this unit ("project", if there, is only the nearest one), so only "scope" was ' +
    'searched: a use elsewhere is not here. Put it in its project (delphi_config add-unit, or add-searchpath to its folder) ' +
    'and ask again; delphi_search finds the name as text anywhere.';
  { ...y la unidad preguntada o la que declara el simbolo, escrita por otro TAMBIEN durante la repeticion
    (FindDelphiReferences): los usos se leyeron de un texto y el motor los juzgo con otro. Salian los tres de "otro
    simbolo" sin decir nada (la regresion 27 de la 1.38) }
  SN_REFS_SE_MOVIO =
    '[LSP-069] Another call or program wrote the unit asked about, or the one that declares the symbol, while this ' +
    'was being answered, and again while the server repeated it: some of these uses may be of the text before. Ask again.';
  SN_REFS_SIN_ABRIR_FMT =
    '[LSP-059] %0:d of "unverified" were not asked to the engine: this answer opens up to %1:d files. ' +
    'They are in more files than that, not doubtful; delphi_definition on one asks it.';
  { R2 de la 1.35: los proyectos que compilan una unidad no se buscan en las
    raices de otra unidad de DISCO, local o de red (David, 17 y 22-dic-2026).
    Medido con el NAS de segunda raiz: references 0,3 -> 69,5 s; la nota dice
    cuales no se miraron }
  SN_REFS_RAICES_DE_RED_FMT =
    '[LSP-057] %d root(s) on another drive were not searched for projects that compile ' +
    'this unit (only its own drive is): listed in "skippedRoots". A project there that ' +
    'uses it is not seen here; allroots=true searches them too.';
  { B1 de la 1.28: una linea de OTRO proyecto la juzga el motor de su proyecto;
    si ese no contesta, el "es este" del motor del objetivo no basta (en vivo
    el 5-nov: AppTres compilaba su propia copia y se daba su llamada por nuestra) }
  { un uso que solo compila otro proyecto (M02 de la auditoria de la 1.37); %s, ese proyecto }
  SN_REFS_SOLO_DE_OTRO_SIN_JUZGAR_FMT =
    '[LSP-061] Only another project compiles this line (%s), by its search path, and the engine of that ' +
    'project could not be asked or did not answer: it may use the symbol. delphi_definition on it, asked ' +
    'again in a moment, usually tells.';
  { el motor de Delphi se murio al preguntarle por ese uso (Lsp.References.JuzgaYSigue) }
  SN_REFS_EL_MOTOR_MURIO =
    '[LSP-070] The Delphi engine stopped while it was asked about this use (it is not an error of your code). It is ' +
    'not judged here, and the rest was asked to a new one. Look at the line.';
  { ...y los de detras, cuando ya van demasiados }
  SN_REFS_SIN_PREGUNTAR =
    '[LSP-071] Not asked: the Delphi engine had already stopped several times in this answer, with uses before this ' +
    'one. Look at the line.';
  SN_REFS_SU_PROYECTO_NO_CONTESTA_FMT =
    '[LSP-054] This line belongs to another project (%s), and the engine of ' +
    'that project could not be asked or did not answer (it did not start, or ' +
    'the bound of files to open was reached). The engine of the symbol''s ' +
    'project says it is this symbol, but with settings that are not that ' +
    'file''s: that is how a rename broke a sibling project. delphi_definition ' +
    'on the line asks the engine of its own project.';
  { Los usos en los ficheros de diseno: rename los veia y bloqueaba, references
    no los listaba (Sonnet, validacion de la 1.21.1). }
  SN_REFS_DESIGNER_FMT =
    '[LSP-048] The name also appears %d time(s) in the form files (.dfm/.fmx; ' +
    '%d listed in "designer"): a form binds an event handler or a component ' +
    'by NAME (OnClick = Button1Click), which the compiler does not see and ' +
    'the form loader does at run time. Found by text, whole word: look at ' +
    'each one. A rename has to change them too - delphi_rename_symbol ' +
    'refuses while they are there (RENAME-019), but not for one inside a string ' +
    '("inString": a Caption); on a form''s own class or ' +
    'variable it renames the whole form.';

  SN_REFS_MENTIONS_FMT =
    '[LSP-015] The name also appears %d time(s) in COMMENTS or inside ' +
    'strings (%d are listed in "mentions"). They are not references - ' +
    'there is nothing there for the compiler to resolve - so they do not ' +
    'count as "unverified". A COMMENT never blocks delphi_rename_symbol, ' +
    'which renames code, not prose. A STRING LITERAL that IS the name ' +
    '(''X'', ''Unit.TX'', a list ''A;B'') does not block it either, but it is ' +
    'yours to look at (RENAME-051; "nameStrings"): FindComponent, ' +
    'MethodAddress or RTTI find it by name at run time, and a rename would ' +
    'leave it pointing at a name that no longer exists. If you want the ' +
    'comments or the messages to say the new name too, change them by hand ' +
    'with delphi_edit.';

  SR_READONLY_PATH_FMT =
    '[GUARD-012 DENIED] "%s" falls under a READ-ONLY entry of this ' +
    'workspace (%s). It is not the jail: you CAN read there ' +
    '(delphi_read, delphi_search, delphi_symbols...), what you cannot do ' +
    'is write. It is usually third-party code - a vendor, a submodule, a ' +
    'reference clone, or a single file - that is consulted but not ' +
    'touched. If it really has to change, it is the operator who removes ' +
    'it from ReadOnlyPaths= in their [Workspace.<name>]: ask for it with ' +
    'delphi_report and say what for.';

  SN_PROJECTS_HIDDEN_FMT =
    '[PROJ-004] %d folder(s) not looked into: COPIES (backups of this ' +
    'server in __delphi-patch, of the IDE in __history), build output ' +
    'and temporaries, git''s own folder, or the knowledge vault. A project ' +
    'in them is not one you can open. To see the copies or the artifacts, ' +
    'pass that folder as "root".%s';
  { ...y donde se lee el vault, solo si este workspace tiene las tools vault_*
    (ToolHiddenFromList, la de delphi_help): remitia a ellas tambien donde no
    estan (Hermes, completo de la 1.30.0) }
  SF_PROJECTS_VAULT_TOOLS = ' The vault is read with the vault_* tools.';

  SN_LIST_MASK_NO_MATCH_FMT =
    '[LIST-001] The mask "%s" matched nothing, but the folder is NOT ' +
    'empty: its first level alone has %d entries. ONE mask (*.pas) or ' +
    'several separated by ";" (*.pas;*.dfm) are accepted. Without ' +
    'pattern, the Delphi sources and projects are listed.';

  { Un parametro que no va con lo que se lista (Lsp.Guard.ParametroQueNoVa):
    pattern con dirs=true se ignoraba en silencio (test completo de Opus de
    la 1.22.0). %s = el modo COMO SE PIDE (dirs=true): con el valor suelto,
    el "con que va" de ParametroQueNoVa decia "goes with: false" (dirigido de
    Opus de la 1.22.1). }
  SR_LIST_NO_VA_CON_MODO_FMT =
    '[LIST-015 INVALID_PARAM] "%s" does not go with %s (it would be ' +
    'ignored). Nothing was listed: %s takes %s.%s';

  { Lo dicen list, projects y package (Mcp.Tools.Workspace.CarpetaQueNoEs),
    cada una con su nombre: el texto nombraba siempre a delphi_list, y
    projects decia de un fichero que "no existe" (W1, A17 de la 1.23). }
  SR_LIST_IS_FILE_FMT =
    '[LIST-002 INVALID_PARAM] %s is a FILE, not a folder: %s walks ' +
    'folders. To read it use delphi_read, to search INSIDE it delphi_search ' +
    'root=<that file> (it accepts a single file as root); for its folder, ' +
    'pass the folder.';

  SR_LSP_IS_FOLDER_FMT =
    '[LSP-016 INVALID_PARAM] %s is a FOLDER, not a file. To see what it ' +
    'contains use delphi_list root=<that path> (of units, what each one offers: ' +
    'delphi_symbols path=<that path>); to read one of its files, pass its full path.';
  // ...detras, de una tool que pide un fichero de unas extensiones (un PROYECTO)
  // cuando la carpeta lleva alguno: los nombra (Lsp.Guard.CarpetaEnVezDeFichero;
  // banco de descripciones, 9-dic-2026). Un FRAGMENTO, sin etiqueta: el mensaje
  // es el LSP-016 de siempre (un codigo, una constante: test_catalogo C3).
  // %s = sus ficheros
  SF_LSP_IS_FOLDER_EN_ELLA_FMT =
    ' In it: %s.';
  // detras del "no existe" de <carpeta>\X.ext cuando <carpeta>\X lleva ficheros
  // de esas extensiones, el sitio donde el IDE pone un proyecto (NoEsFichero).
  // %s = esos ficheros
  SF_NO_EXISTE_EN_SU_CARPETA_FMT =
    ' In the folder of that name: %s.';

  SR_LSP_NOT_SOURCE_FMT =
    '[LSP-017 INVALID_PARAM] %s is not a Delphi source: the language ' +
    'tools work on .pas, .dpr, .dpk and .inc files.';
  { ...y la ruta no se le puede NOMBRAR al motor: su uri es UTF-8 y medio
    caracter en el nombre de una carpeta no cabe; el motor contestaba de otra
    ruta (null, LSP-003, "0 errores"; medido el 14-oct, 1.18.2). %s = el
    fichero, el sustituto (SF_EDIT_SUSTITUTO_SUELTO_FMT). }
  SR_LSP_RUTA_SIN_URI_FMT =
    '[LSP-044 INVALID_PARAM] The engine cannot be told the path of %s: a ' +
    'folder or file name in it holds what is not a character: %s. A file URI is UTF-8 and cannot ' +
    'carry it, so DelphiLSP would answer about another path. Rename that ' +
    'folder or file.';

  { La descripcion del parametro, compartida por delphi_edit y
    delphi_textedit: lo que hace no depende de si el fichero es Pascal. }
  { El rechazo del ancla de VARIAS lineas en la forma suelta. Mandaba a "una
    llamada por linea", que era verdad en agosto y dejo de serlo dos veces:
    primero cuando "edits" acepto anclas de BLOQUE y despues cuando llego
    "toline". Un agente que se cree la negativa hace cuarenta llamadas para
    algo que es una. Lo mide quien lo sufre: yo tropece con esta misma
    negativa dos dias seguidos usando el servidor como cliente, y las dos
    veces el camino bueno estaba a un parametro de distancia. Una negativa
    que no dice por donde SI se puede es media negativa. }
  SR_PATCH_ANCHOR_MULTILINE =
    '[EDIT-001 INVALID_PARAM] The anchor of a SINGLE edit is ONE line, and this ' +
    'one has several. Nothing was written. What DOES work:'#10 +
    '- Several CONSECUTIVE lines at once: send them in "edits" as ONE ' +
    'entry; there the anchor can be a BLOCK and it is replaced whole.'#10 +
    '- Removing or replacing a RANGE of which you only want to write the ' +
    'first line: "old" = that line and "toline" = the last line of the ' +
    'range.'#10 +
    '- INSERTING: anchor on ONE existing line and in "new" send back ' +
    'that same line together with the new text.';

  { Un texto por concepto en las hermanas que lo tienen (delphi_edit y
    delphi_textedit: delphi_changeset no lleva toline): medido con Qwen3.8 y
    Glimmer el 5-oct-2026 contra el largo de antes, sin perder acierto
    (scratchpad banco_edit). }
  SP_PATCH_TOLINE =
    'RANGE (1-based, inclusive): "old" = FIRST line, range ends here; ' +
    'delete:true removes it all (whole method, without pasting it), ' +
    '"new" replaces it all. Refused: backwards, past the end, whole file.';

  { EL MODO FRAGMENTO (2026-09-21). El ancla de linea completa es la regla
    de la casa y sigue siendolo: existe para que nadie edite de memoria. Pero
    un parrafo de README es UNA linea de 600 caracteres, y cambiar "68" por
    "69" obligaba a pegarla entera byte a byte - el muro que acabo con un
    reemplazo hecho por fuera de la tool. El fragmento no relaja la regla:
    "atline" es OBLIGATORIO y el fragmento tiene que aparecer UNA sola vez
    en esa linea. Un solo texto para las tres tools que lo aceptan. }
  { La puerta HTTP: una sesion que este proceso no emitio, o que caduco por
    inactividad. 404 con motivo, para que el cliente vuelva a hacer
    initialize en vez de trabajar contra un fantasma. }
  SR_SESSION_UNKNOWN =
    '[SYS-007 NOT_FOUND] Session not found: this server does not know ' +
    'that Mcp-Session-Id (it was restarted since, or the session was ' +
    'closed or expired long ago). Send initialize again and use the new ' +
    'session id.';
  SR_SESSION_EXPIRED_FMT =
    '[SYS-008 NOT_FOUND] Session expired: no request on it for more than ' +
    '%s minutes ([Server] SessionTimeoutMinutes). Send initialize again ' +
    'and use the new session id.';
  { La que se cerro para hacer sitio: salia SYS-007 "el servidor se
    reinicio" (octava revision). }
  SR_SESSION_EXPULSADA_FMT =
    '[SYS-033 NOT_FOUND] Session closed to make room: the server keeps ' +
    'at most %d sessions, and this one had gone longest without a ' +
    'request. Send initialize again and use the new session id.';
  { The HTTP gate without a valid token: what the client has to send and
    where the token lives. Said by the 401 body and by the tray when it
    copies the URL (issue #4, 2026-09-27: the URL alone got a bare 401).
    At most 255 characters: it is also the tray's balloon, which Windows
    cuts there. No double quote or backslash: it goes inside JSON as is. }
  SF_TOKEN_NEEDED =
    'Send the header Authorization: Bearer <token>, where <token> is the ' +
    'Token= (or ReadOnlyToken=) of a [Workspace.<name>] section in the ' +
    'settings.ini next to DelphiLspMcp.exe. A browser cannot send it: ' +
    'register the URL in your MCP client with that header.';
  SN_SERVER_INI_CHANGED_FMT =
    '[SYS-001] settings.ini on disk was modified at %s, AFTER this ' +
    'process started at %s: what was edited is NOT loaded. The file is ' +
    'read once at start-up and never reloaded live (a running agent''s ' +
    'jail must not change under it): ask the operator to %s.';
  { ...como se reinicia ESTE proceso, por su modo (server.mode): mandaba a
    sc.exe tambien a un servidor de bandeja (VM, 27-nov-2026) }
  SF_SERVER_REINICIO_SERVICIO =
    'restart the service (sc.exe stop DelphiLspMcp; sc.exe start DelphiLspMcp)';
  SF_SERVER_REINICIO_BANDEJA =
    'quit this server from its tray icon and start it again';
  SF_SERVER_REINICIO_CONSOLA =
    'restart this server process (the MCP client that launched it does)';
  SN_SERVER_LOCALSYSTEM =
    '[SYS-002] This server runs as LocalSystem. RAD Studio keeps its ' +
    'Library Path, registered packages, SDKs and PAServer profiles in ' +
    'the HKCU of the user who owns the IDE, and LocalSystem sees none of ' +
    'them: builds that use an installed component fail with F2613, ' +
    '"profiles" comes back empty and get-sdk lands in the SYSTEM ' +
    'profile. Ask the operator to make the service log on as that user ' +
    '(services.msc, or sc config ... obj=) - see "The service must log ' +
    'on as the user who owns the IDE" in docs/CONFIGURATION.md.';

  SP_PATCH_FRAGMENT =
    'FRAGMENT mode, LONG line: "fragment" = exact piece to change ' +
    '(EXACTLY ONCE in the line), "atline" = its 1-based line ' +
    '(MANDATORY), "new" = replacement; a line break in "new" splits the ' +
    'line (line after a long one: fragment = its end, new = end + line ' +
    'break + new line). INSTEAD of "old"; no other mode.';

  SR_FRAG_NEEDS_ATLINE =
    '[EDIT-002 INVALID_PARAM] "fragment" needs "atline": the number (1-based, ' +
    'the one delphi_read shows) of the line where it is. A fragment is ' +
    'searched for INSIDE one specific line, never across the whole file. ' +
    'Nothing was written.';
  SR_FRAG_MIXED_FMT =
    '[EDIT-003 INVALID_PARAM] "fragment" does not combine with "%s". They are ' +
    'two different ways of saying where: either the whole line in "old" ' +
    '(with delete/toline if needed), or a piece of ONE line with ' +
    'fragment + atline + new.';
  SR_FRAG_MULTILINE =
    '[EDIT-004 INVALID_PARAM] "fragment" is a piece of ONE line and has no ' +
    'line breaks ("new" may: it splits the line there). To change several ' +
    'lines use the whole-line anchor ("old").';
  SR_FRAG_EMPTY =
    '[EDIT-005 INVALID_PARAM] "fragment" is empty. Copy the piece from ' +
    'delphi_read.';
  SR_FRAG_BEYOND_FMT =
    '[EDIT-006 INVALID_PARAM] atline=%d does not exist in %s, which has %d ' +
    'lines.';
  SR_FRAG_NOTFOUND_FMT =
    '[EDIT-007 NOT_FOUND] The fragment |%s| does not appear on line %d (the ' +
    'comparison is case-sensitive). Nothing was written. The real line ' +
    'is:'#10 +
    '  %s'; // la cita, de su compositor (Lsp.Mascara.CitaDeLinea)
  SR_FRAG_SEVERAL_FMT =
    '[EDIT-008 INVALID_PARAM] The fragment |%s| appears %d times on line %d, ' +
    'and I will not guess which one. Nothing was written. Lengthen it ' +
    'with what is next to it until it is unique - or, on a line that repeats ' +
    'itself, anchor the WHOLE line instead: old = the line, new = the line with ' +
    'your change (atline if the line repeats in the file). The real line is:'#10 +
    '  %s'; // la cita, de su compositor (Lsp.Mascara.CitaDeLinea). La salida old/new:
            // en una linea periodica el fragmento unico es casi la linea entera (B6,
            // medido en el cierre de la 1.32.0: unico desde el 89 %)
  // EDIT-009 ("new" igual a "fragment") se retiro el 28-sep: era un ERROR
  // donde la edicion suelta dice una NOTA (EDIT-113, sin cambios); ahora un
  // fragment que no cambia nada va por ese mismo camino.

  { La linea de un "new" donde caen las lineas que trae "from" (una entrada de lote,
    informes de Fable, 1.30): la lee Lsp.Patch.ResuelveFrom y la dicen estos textos }
  MARCA_DE_FROM = '{{from}}';

  SP_PATCH_EDITS =
    'SEVERAL edits, THIS SAME file, one call, ALL OR NOTHING: JSON array ' +
    '[{"old":"...","new":"...","atline":12}, ...] applied IN ORDER. ' +
    'Entry "old": ONE line or a BLOCK of consecutive lines, matched ' +
    'whole. If the anchor appears more than once, break the tie with ' +
    '"occurrence": 1, 2... (better than "atline" inside a batch: line ' +
    'numbers MOVE as earlier entries add or remove lines, and ' +
    '"occurrence" does not: it counts on the file as it was BEFORE the ' +
    'batch, so if one entry changes occurrence 1, the next entry asks ' +
    'for 2, not for 1 again; two entries on the same line are refused). ' +
    '"delete": true removes the line (BLANK line: "atline", no "old"). ' +
    '"toline": <number> makes the anchor a RANGE to that line, ' +
    'inclusive: removed (delete) or replaced by "new"; numbered like its ' +
    'anchor (with "atline": moved numbers; without: BEFORE the batch, ' +
    'shifted automatically); "old" then ONE line, not a block. Entry ' +
    'fails: undone, the answer names it (a file that cannot come back: ' +
    'SYS-018). At most 50 ' +
    'entries per call. LONG line: "fragment" instead of "old": ' +
    '{"fragment":"68","new":"69","atline":12} changes only that piece of ' +
    'line 12. SEVERAL files: delphi_changeset. "edits" is the whole ' +
    'call: no old/new/fragment/delete beside it; atline/toline INSIDE ' +
    'each entry. MOVE code without retyping: "from": ' +
    '{"path":"<file>","fromline":N,"toline":M} instead of "new": those ' +
    'lines from disk (any readable file; this same file as it was BEFORE ' +
    'the batch) are its new text; with "new" too, at its ' + MARCA_DE_FROM +
    ' line (keeps the anchor: "new":"<anchor>\n' + MARCA_DE_FROM +
    '"). "replace": [["TOld.","TNew."]]: literal changes in them, each ' +
    'pair at least once. The answer says what was taken.';

  { "edits" en delphi_textedit: un resumen que se sostiene solo - un
    ToolsOnly= puede dar la hermana sin delphi_edit. En delphi_edit sigue el
    largo: con Glimmer, el corto desempataba peor las anclas repetidas de un
    lote (medido el 5-oct-2026; a Qwen3.8 le iba al reves). fragment y toline
    ya son un solo texto para las tres (SP_PATCH_FRAGMENT, SP_PATCH_TOLINE). }
  SP_PATCH_EDITS_CORTO =
    'SEVERAL edits, THIS SAME file, ONE all-or-nothing call: JSON array ' +
    '[{"old":"...","new":"...","atline":12}, ...] in order. Entry ' +
    'anchor: ONE line or a BLOCK of consecutive lines; "occurrence": N ' +
    'tie-break (counted BEFORE the batch: atline moves, it does not); ' +
    '"delete": true removes (blank line: atline, no old); "toline": ' +
    'anchor = first line of a range; "fragment" + "atline": piece of a ' +
    'long line; "from": {"path","fromline","toline"}: lines from disk as ' +
    'new text (with "new": at its ' + MARCA_DE_FROM +
    ' line); "replace": [["a","b"]]: literal changes in them. Entry ' +
    'fails: undone, the answer names it (a file that cannot come back: ' +
    'SYS-018). At most 50 ' +
    'entries per call. Several files: delphi_changeset.';

  { Los campos de una entrada de tanda se leen a mano, uno a uno, asi que un
    nombre que no existe no daba "Unknown parameter" como en los parametros
    de la tool: se IGNORABA. Una errata ("occurence" con una r, "atlines")
    dejaba la entrada haciendo otra cosa -la de por defecto- y contestando
    OK. Descubierto el 2026-09-20 al medir la bateria del rango contra el
    binario anterior: "toline" entraba sin protestar y no hacia nada. }
  { Pedir la ocurrencia 5 de algo que aparece 3 veces no fallaba: la
    resolucion devolvia 0, el motor lo leia como "sin desempate" y la edicion
    caia en la PRIMERA aparicion. O sea que el parametro que existe para no
    equivocarse de sitio te mandaba justo al sitio equivocado, con un OK. }
  SR_PATCH_OCCURRENCE_DUP_FMT =
    '[EDIT-010 INVALID_PARAM] Entries %d and %d point at the SAME line (%d). ' +
    '"occurrence" counts on the file as it was BEFORE the batch, not on ' +
    'what is left as it goes: if the earlier entry changes occurrence 1, ' +
    'this one has to ask for 2 (or anchor by atline). Nothing was ' +
    'written.';
  { P2 de A15 (1.23): una entrada sin desempate cuya ancla aparece varias
    veces en el fichero de ANTES de la tanda - el que leyo el agente y donde
    cuenta occurrence - se aplicaba en la que quedase unica cuando le tocaba,
    contestando OK. %d = la entrada, %d = cuantas, %s = sus lineas. }
  SR_PATCH_ANCLA_REPETIDA_FMT =
    '[EDIT-130 INVALID_PARAM] Entry %d: its anchor appears %d times in the ' +
    'file as it was BEFORE the batch (lines %s), and the entry says which ' +
    'by neither "occurrence" nor "atline". Earlier entries may leave just ' +
    'one, but I do not guess which you meant. Nothing was written. Add ' +
    '"occurrence": K (it counts that same file).';
  { ...y al reves: unica en el fichero de antes del lote y repetida al tocarle,
    porque una entrada anterior escribio otra copia (EDIT-015 o EDIT-077 de una
    entrada de un lote; informes de Fable, 27-nov-2026). %d = su linea en el
    fichero de antes }
  SF_PATCH_OTRA_DE_ESTE_LOTE_FMT =
    'In the file as it was BEFORE this batch it appears once, at line %d: the ' +
    'other copies were written by earlier entries of this batch. For the one you ' +
    'read, add "occurrence": 1 (it counts that file); for what an earlier entry ' +
    'wrote, lengthen the anchor until it is unique, or change it in that entry.';
  SR_PATCH_OCCURRENCE_FMT =
    '[EDIT-011 INVALID_PARAM] Entry %d asks for occurrence %d of "%s", ' +
    'and there are only %d. Nothing was written. Re-read with ' +
    'delphi_read and count, or lengthen the anchor until it is unique.';
  { Z2#6 de la 1.35 (medido): una entrada con atline Y occurrence escribia en
    atline (a proposito: es explicito, test_round34 B7d/B7f) y occurrence se
    ignoraba SIN DECIRLO; si no apuntaban a la misma linea, el agente creia
    haber editado otra }
  SN_PATCH_DOS_DESEMPATES_FMT =
    '[EDIT-145] Entry %d gave both atline and occurrence: atline (line %d) was ' +
    'used, as it is explicit, and occurrence was not looked at.';
  { La guarda de occurrence (David, 9-oct-2026): un ancla que TRAE sangria y
    la linea que elige occurrence lleva otra. Nunca se escribe en la
    "probable": se dicen las candidatas, citadas (CitaDeLinea) con su numero
    de occurrence (SF_PATCH_SANGRIA_CANDIDATA_FMT), para contestar a la
    primera. El consejo es occurrence y no atline: los numeros son del
    fichero de ANTES de la tanda, occurrence se arrastra con las entradas
    anteriores y atline no (revisor propio). %d = la entrada, %d = la
    ocurrencia pedida, %d = su linea, %s = esa linea, %s = las que casan con
    la sangria del ancla o SF_PATCH_SANGRIA_NINGUNA. }
  SR_PATCH_OCCURRENCE_SANGRIA_FMT =
    '[EDIT-121 INVALID_PARAM] Entry %d: occurrence %d of that anchor is ' +
    'line %d, and its indentation is not the one your anchor carries. ' +
    'Indentation does not count when occurrences are counted, so I do not ' +
    'guess which line you meant. Nothing was written.'#10 +
    'The one occurrence chose:'#10'%s'#10 +
    'The ones indented as your anchor:'#10'%s'#10 +
    'The line numbers are those of the file BEFORE the batch. Send the ' +
    'entry again with "occurrence" set to the K of the one you mean: it ' +
    'counts that same file and follows the lines earlier entries add or ' +
    'remove (atline does not), in a block too.';
  SF_PATCH_SANGRIA_NINGUNA =
    '  (none: no line that matches your anchor carries its indentation - ' +
    'send the anchor with the indentation of the line you mean, or the ' +
    'occurrence of the one above if it is that one)';
  { Las candidatas de EDIT-121 que no caben en la lista, con sus K para poder
    elegirlas: %d = cuantas, %s = sus occurrence separadas por comas. }
  SF_PATCH_SANGRIA_MAS_FMT =
    '  ...and %d more: occurrence %s';
  { Una candidata de EDIT-121 (David, 9-oct-2026: "line N = occurrence K",
    que orienta): %d = su linea, %d = su occurrence, %s = la linea citada. }
  SF_PATCH_SANGRIA_CANDIDATA_FMT =
    'line %d = occurrence %d -> %s';

  SR_PATCH_EDIT_KEY_FMT =
    '[EDIT-012 INVALID_PARAM] Entry %d of "edits" has the field "%s"%s, ' +
    'which does not exist. The fields of an edit are: %s (all ' +
    'lowercase). Nothing was written.';

  SR_PATCH_EDIT_NO_TEXTO_FMT =
    '[EDIT-107 INVALID_PARAM] Entry %d: "%s" must be a text (a JSON ' +
    'string), not an object, an array, a number or a boolean. Nothing ' +
    'was written.';

  SR_EDIT_MODOS_NO_COMBINAN_FMT =
    '[EDIT-111 INVALID_PARAM] These modes do not combine in one call: %s. ' +
    'Nothing was done: send them in separate calls, one mode per call.';

  { Un parametro que no es del modo de la llamada: se ignoraba en silencio
    ("content" sin create / createunit - esta, retirada en la 1.28 -, sexta
    revision; code sin insert,
    eol sin create, atline con edits..., septima: la regla general,
    Lsp.Guard.ParametroQueNoVa). }
  SR_EDIT_NO_VA_CON_MODO_FMT =
    '[EDIT-115 INVALID_PARAM] "%s" does not go with %s (it would be ' +
    'ignored). Nothing was done: %s takes %s.';

  // EDIT-112 (no se pudo escribir la unit nueva de createunit) se retiro en la
  // 1.28 (B10), con la creacion de units de delphi_edit.

  SN_EDIT_SIN_CAMBIOS_FMT =
    '[EDIT-113] UNCHANGED: line %d of %s already says exactly that, so ' +
    'nothing was written and no backup was taken.';

  SR_PATCH_EDIT_VALOR_FMT =
    '[EDIT-110 INVALID_PARAM] Entry %d, "%s": %s Nothing was written (the ' +
    'same rule as the whole-number and true/false parameters of the call).';

  SR_PATCH_BLOCK_SHORT =
    '[EDIT-013 INVALID_PARAM] That multi-line "old" is left with a single line ' +
    'once its final line break is removed. A single line needs nothing ' +
    'special: send it as it is.';
  { ...con un "new" vacio, lo que se queria era quitarla (D12 de la 1.29.3) }
  SF_PATCH_BLOCK_SHORT_QUITAR =
    ' To REMOVE that line (an empty "new" only blanks it): "delete": true in ' +
    'that entry, with the same "old".';

  { Por que no casa un ancla de UNA linea (Lsp.Patch.AnclaPerdida, el
    texto de delphi_edit y de delphi_textedit). Decian cosas distintas de
    la misma regla, y delphi_edit contestaba "no aparece" a un texto que
    estaba DENTRO de una linea (26-sep-2026). }
  SR_ANCLA_DENTRO_FMT =
    '[EDIT-092 INVALID_PARAM] That is not a whole line of %s: it is INSIDE one ' +
    '(below). The anchor ("old") is the COMPLETE line, copied from ' +
    'delphi_read (the indentation may be missing); to change only that ' +
    'piece: fragment=<that text> atline=<its number> and new. Nothing ' +
    'was written.';
  SR_ANCLA_NO_ESTA_FMT =
    '[EDIT-093 NOT_FOUND] The anchor does not appear in %s. Nothing was ' +
    'written.'#10 +
    'Anchor searched for: |%s|';
  SN_ANCLA_COPIALA =
    '[EDIT-014] Copy the literal line from delphi_read (do not rebuild ' +
    'it from memory).';
  // EDIT-094 (la misma linea con otros blancos alrededor) se retiro en la
  // 1.23: los blancos de los dos extremos ya no cuentan (A15, LineaEsLaDelAncla)
  SN_ANCLA_CONTIENEN =
    '[EDIT-095] Lines that CONTAIN it:';
  SN_ANCLA_PARECIDA_FMT =
    '[EDIT-096] The most similar REAL line is %d - compare it character ' +
    'by character:';
  SN_BLOQUE_LINEA_FALTA_FMT =
    '[EDIT-097] Line %d of your block is not WHOLE in the file: "%s".';

  SR_PATCH_BLOCK_MISSING_FMT =
    '[EDIT-098 NOT_FOUND] I cannot find that block of %d lines. The first ' +
    'line I look for is "%s". The block is compared WHOLE and in order ' +
    '(spaces at the ends of each line do not matter, the content does): ' +
    're-read with delphi_read and copy it from there.';

  SR_PATCH_BLOCK_AMBIGUOUS_FMT =
    '[EDIT-015 INVALID_PARAM] That block appears %d times (it starts with ' +
    '"%s"), so I do not know which one you mean. Add "occurrence": 1, ' +
    '2... to that entry, or lengthen the block until it is unique.';

  SN_PATCH_BLOCK_OK_FMT =
    '[EDIT-016] block of %d lines replaced (it started at line %d)';

  { EL RANGO: "old" ancla la PRIMERA linea y "toline" dice hasta donde. Un
    rango mal puesto se lleva codigo por delante sin que se vea en la
    respuesta, asi que las tres formas de ponerlo mal se rechazan antes de
    tocar el disco. }
  SR_RANGE_BACKWARDS_FMT =
    '[EDIT-017 INVALID_PARAM] toline=%d is BEFORE the line of the anchor ' +
    '(%d), so the range is backwards and there is nothing to remove. ' +
    '"old" marks the FIRST line of the range and "toline" the LAST, both ' +
    'included.';

  SR_RANGE_BEYOND_FMT =
    '[EDIT-018 INVALID_PARAM] toline=%d, but %s has %s. Re-read ' +
    'the range with delphi_read and copy the number of the last line ' +
    'that goes.';

  { V146 de la 1.23.1: a quien TRAIA contenido (un form entero en lugar del
    recien creado) solo le decia como borrar; lo que acabo haciendo el agente
    (anclar la ultima linea que se queda) no lo decia nadie. %s = que lo pide
    (SF_RANGO_TODO, SF_BLOQUE_TODO): un ancla de bloque con TODAS las lineas
    era la puerta de al lado (Hermes, completo de la 1.29) }
  SR_RANGE_WHOLE_FMT =
    '[EDIT-019 DENIED] %s (1-%d) takes the WHOLE file. This tool ' +
    'does not empty files, just as it does not rewrite them whole. To ' +
    'REPLACE what is in it, leave at least one line out of it - the ' +
    'last one (in a form, the root''s closing end) - and give in new what ' +
    'goes before it; or anchor that last line alone and give in new the new ' +
    'text followed by that same line. To remove the file, delphi_delete sends it to the trash ' +
    'and it can be recovered.';
  SF_RANGO_TODO = 'That range';
  SF_BLOQUE_TODO = 'That block anchor';

  SR_RANGE_WITH_BLOCK =
    '[EDIT-020 INVALID_PARAM] "toline" does not combine with a ' +
    'MULTI-line anchor: either the block says what is replaced, or the ' +
    'range does. With "toline", "old" is ONE single line, the first of ' +
    'the range.';

  SR_RANGE_WRONG_MODE_FMT =
    '[EDIT-021 INVALID_PARAM] "toline" belongs to the EDIT/DELETE mode ' +
    '(an "old" anchor and how far the range goes) and here you asked for ' +
    '%s, which does not work by lines. I stopped it instead of ignoring ' +
    'it: a parameter swallowed silently is how you end up believing you ' +
    'deleted something that is still there.';

  SN_RANGE_DELETED_FMT =
    '[EDIT-022] DELETED %d lines (from %d to %d) of %s';

  SN_RANGE_REPLACED_FMT =
    '[EDIT-023] REPLACED %d lines (from %d to %d) of %s';

  SR_PATCH_EDITS_JSON_FMT =
    '[EDIT-024 INVALID_PARAM] "edits" must be a JSON array of objects, for ' +
    'example [{"old":"  FList: TList;","new":"  FList: ' +
    'TObjectList<TItem>;"}]. If you send it from a command line, put it ' +
    'in a file and use the @file form, so the console does not mangle ' +
    'it. %d characters arrived, starting with: %s';

  SR_PATCH_EDITS_EMPTY =
    '[EDIT-025 INVALID_PARAM] "edits" is empty. Without operations there is ' +
    'nothing to apply.';

  SR_PATCH_EDITS_TOOMANY_FMT =
    '[EDIT-026 DENIED] Too many edits at once (the limit is %d). If you ' +
    'really have to touch that many lines of the same file, almost ' +
    'certainly what you want is to rewrite it whole: delphi_changeset ' +
    'with delete + create.';

  SR_PATCH_EDITS_NOFILE_FMT =
    '[EDIT-027 NOT_FOUND] %s does not exist.' + SF_RUTA_NO_EXISTE_SALIDA;

  SR_PATCH_EDITS_ROLLED_FMT =
    '[EDIT-099 INVALID_PARAM] ROLLBACK: edit %d of %d failed, and NOTHING of the ' +
    'batch is in the file: whatever the earlier entries had written went back to ' +
    'the version the file had when the batch began. This is what happened:'#10 +
    '%s'#10 +
    'Do what that row says (usually: re-read the file with delphi_read and copy ' +
    'the literal anchor) and send them all again.';

  { Una tanda en la que NINGUNA entrada cambia nada: decia APPLIED y
    prometia una copia que no existia (sexta revision). }
  SN_PATCH_EDITS_SIN_CAMBIOS_FMT =
    '[EDIT-114] UNCHANGED: none of the %s changes %s (each one ' +
    'already says what the file says), so nothing was written and no ' +
    'backup was taken.';

  SN_PATCH_EDITS_OK_FMT =
    '[EDIT-028] APPLIED %s on %s, all or none:'#10 +
    '%s'#10 +
    'Backup: __delphi-patch keeps this file''s first copy of the day (the original).';

  SN_EDIT_DUP_ABOVE_FMT =
    '[EDIT-029] NOTE: line %d (just ABOVE) is identical to the first ' +
    'line you just inserted: "%s". It almost always means you sent the ' +
    'anchor repeated inside "new". It compiles the same and it does not ' +
    'show; look at the file.';

  SN_EDIT_DUP_BELOW_FMT =
    '[EDIT-030] NOTE: line %d (just BELOW) is identical to the last line ' +
    'you just inserted: "%s". It is usually the anchor sent twice inside ' +
    '"new".';

  SR_READ_RANGE_FMT =
    '[READ-001 INVALID_PARAM] The range is backwards (from=%d, to=%d) ' +
    'and the file has %s, so there is nothing to return. Swap the ' +
    'two numbers.';

  { Lo que delphi_list y delphi_search NO ensenan: la cabecera y una parte
    por motivo, solo las que no son cero (THiddenCount.Report, en
    Lsp.References). Cada parte dice que es y como verlo. }
  SN_HIDDEN_HEAD_FMT =
    '[LIST-012] %d entries are not shown here:';
  SN_HIDDEN_ARTIFACTS_FMT =
    '[LIST-003] %d are in build folders (Win32, Win64, Debug, Release, ' +
    'dcu, __history, __recovery, __pycache__): they exist on disk, pass that folder as root to ' +
    'see them or download the output with delphi_package + delphi_fetch';
  { %s = hasta tres de esas carpetas: decia "pasa esa carpeta" sin decir cual
    (A10 de cierre-final-1-29-1; Hermes, 10-nov-2026) }
  SF_HIDDEN_ARTIFACTS_EN_FMT =
    ' (here: %s)';
  SN_HIDDEN_TEMP_FMT =
    '[LIST-004] %d are server temporaries: they never ' +
    'show, not even with includetrash, because nothing is restored from ' +
    'there';
  SN_HIDDEN_GIT_FMT =
    '[LIST-005] %d are git plumbing (.git): look at the repository with ' +
    'delphi_git';
  SN_HIDDEN_TRASH_FMT =
    '[LIST-006] %d are trash copies (__delphi-patch): delphi_list with ' +
    'includetrash=true shows them';
  SN_HIDDEN_FOLDERS_FMT =
    '[LIST-007] %d are folders of other tools (.vs, .github, ' +
    '.idea...), which dirs mode does not show: pass one as root to ' +
    'see inside';
  SN_HIDDEN_VAULT_FMT =
    '[LIST-016] %d are notes of the knowledge vault: vault_read and ' +
    'vault_search show them';

  { Las marcas de dueno (.by) se cuentan aparte: la nota las llamaba
    "live files" (octava revision). }
  SN_LIST_SHOWN_TRASH_FMT =
    '[LIST-008] Of the %d entries, %d are trash copies (__delphi-patch) ' +
    'and %d their owner markers (.by), listed because includetrash=true; ' +
    'the rest are live files.';

  { En cada list sin pattern: corta (revisor de tokens, 4-oct-2026). Saber si
    el filtro escondio algo de verdad costaria otro paseo por el arbol; y un
    filtro que nadie menciona se lee como "no hay nada mas". }
  SN_LIST_DEFAULT_MASK =
    '[LIST-009] Delphi files only (no "pattern"): pattern=* lists ' +
    'everything.';

  { Una lista que no cabe en una pagina: la siguiente, y DONDE esta lo que
    no cabe (byFolder). Cortaba en 500 y lo de detras no se alcanzaba (Hermes,
    5-oct-2026: las 500 primeras eran copias de backups\). }
  SN_LIST_CAPPED_FMT =
    '[LIST-010] Here are %d of %d entries. The next page is offset=%d; ' +
    'byFolder says where most are, and one of those folders as root (or a ' +
    'pattern, *.pas) narrows it down.';

  { El tope de una pagina cuando ES el que corta: se pidio mas de lo que cabe
    y quedan entradas (TPagina.NotaDeTope). Se bajaba al tope en silencio:
    maxresults=5000 daba 500 sin decir por que (Hermes, revision completa de
    la 1.27.0, en delphi_list y delphi_search). Sin nombre de parametro: lo
    usan las tools de maxresults y delphi_docs con limit. }
  SN_LISTAS_TOPE_FMT =
    '[LIST-017] A page holds at most %d entries here, not the %d asked ' +
    'for: the rest comes page by page, with offset.';

  // LIST-011 ("es un fichero", la segunda de delphi_list) se retiro en la
  // 1.23: no se alcanzaba (LIST-002 sale antes) y era el mismo hecho con otro
  // codigo (A17)

  // BUILD-002 (recoger el binario con delphi_package + delphi_fetch) iba en
  // cada build correcto; se retiro el 4-oct-2026: lo dice delphi_package.

  // ---------------------------------------------------------------------
  // Access control
  // ---------------------------------------------------------------------
  SR_READ_ONLY_FMT =
    '[READ-002 DENIED] READ-ONLY access: this credential only looks. The ' +
    'operation "%s" writes or acts (a file, a form, a gesture on a ' +
    'target) and it does not allow that. What each tool ' +
    'allows in this mode is announced by tools/list: annotations.readOnlyHint, ' +
    'and _meta.access with readOnlyCommands (and readOnlyWhen) for the mixed ' +
    'ones. delphi_report is available to tell us about any problem.';
  // la condicion de un comando que solo lee sin ciertos parametros, en el
  // anuncio de la tabla de accesos (readOnlyWhen): %s = 'out= or project='
  // (Lsp.PuertaDeLaLlamada.CondicionSinParametros; 2ab de la 1.18.2)
  SF_ACCESO_SIN_FMT =
    'without %s';

  // The gate used to read an argument with an exact, case-SENSITIVE name while
  // the RTTI binder resolves it ignoring case and "_". Two keys that differ
  // only in those made the gate inspect one value and the tool receive the
  // other. Duplicates are never legitimate - no client emits them - so they
  // are refused instead of guessing which one wins.
  SR_ARG_DUPLICATE_FMT =
    '[GUARD-013 INVALID_PARAM] You sent the parameter "%s" twice (uppercase and ' +
    '"_" do not make it different). Send each parameter ONCE, with the ' +
    'exact name tools/list gives in "inputSchema".';

  // Un alias y su nombre real a la vez con valores distintos: se descartaba
  // el alias en silencio (V93 de la 1.23.1; delphi_search root=A path=B
  // buscaba en A sin decir nada de B). Con el mismo valor sigue valiendo.
  // %s = el alias, %s = el nombre declarado, %s = la tool, %s = el declarado
  SR_ARG_ALIAS_OTRO_VALOR_FMT =
    '[GUARD-045 INVALID_PARAM] "%s" and "%s" are the same parameter of %s, and ' +
    'they came with different values: one would be ignored. Send it once, as ' +
    '"%s" (the name tools/list declares). Nothing was done.';

  { La pista de GUARD-045 para el alias que la pide (A3/A4 de la 1.29.3), en la
    cuarta columna de la tabla de ApplyArgAliases (Lsp.PuertaDeLaLlamada). Medido
    en el state.db de Hermes desde el 12-nov: delphi_search con path=<un fichero>
    y root=<su carpeta> (28), delphi_build con command=build y target=Deploy (12)
    y delphi_list con path=<una mascara> y root=<la carpeta>: el rechazo era
    cierto y no decia que querian. Fragmentos sin etiqueta: van detras. }
  SF_ALIAS_PISTA_SEARCH_ROOT =
    ' To search inside ONE file, send that file alone as root (root takes a ' +
    'folder or one file); to search some files of a folder, keep root and put ' +
    'their mask in pattern.';
  SF_ALIAS_PISTA_LIST_ROOT =
    ' The folder to list goes in root; a mask (*.pas, Main*.fmx) goes in pattern.';
  SF_ALIAS_PISTA_BUILD_TARGET =
    ' delphi_build always builds, and "command" is read as its target - what it ' +
    'does besides: target=Deploy builds and deploys. Send target alone; the ' +
    'PAServer profile goes in profile.';

  { El parametro de una negativa que llego por un alias, nombrado como lo
    tecleo el agente: la nota dice como se leyo (Lsp.AliasDeLaLlamada.NotaDeAlias;
    S2 de la 1.32: PAS-051 nombraba "profile" a quien habia mandado "name").
    %s = lo tecleado, %s = el nombre declarado }
  SF_ALIAS_LEIDO_COMO_FMT =
    ' ("%s" is read as "%s" here.)';

  // delphi_build composed a cmd.exe line (rsvars.bat && msbuild ...) until
  // 2an of 1.18.2 and platform/config/target travelled through it UNQUOTED:
  // a metacharacter there WAS a shell. msbuild runs with no shell now; this
  // refusal stays as the second barrier. delphi_config
  // already armoured the same token for the XML sink; this is its twin mouth.
  SR_PLATAFORMA_NO_VALIDA_FMT =
    '[BUILD-003 INVALID_PARAM] "%s" is not a valid Delphi platform. Valid: ' +
    '%s; the ones a project has, delphi_config command=view lists.';

  SR_BUILD_TARGET_FMT =
    '[BUILD-004 INVALID_PARAM] "%s" is not a valid target. Use Build (full), ' +
    'Make (incremental), Clean or Deploy (builds and deploys: to the ' +
    'PAServer of the profile parameter on Linux/macOS, or packages the ' +
    'app on Android). After changing platform use Build.';

  { ...y si lo que vino en target es una PLATAFORMA (el conjunto cerrado de
    CanonicalPlatform), la pista: "target" se lee como "target platform"
    (Hermes, 5-oct-2026). }
  SF_BUILD_TARGET_ES_PLATAFORMA_FMT =
    ' "%s" is a platform: it goes in platform=%s, and target says what to ' +
    'do with it.';

  SN_BUILD_MANIFEST_NEW =
    '[BUILD-005] No .deployproj existed, so a MINIMAL deployment ' +
    'manifest was generated next to the project (the project output ' +
    'only, exec bit on). GUI apps need the richer manifest the IDE ' +
    'Deployment Manager writes (shared libraries, assets); this one ' +
    'covers console/simple binaries.';

  { ...en Linux, lo medido (C de la 1.27): el IDE escribe para Linux64 lo
    mismo, el binario (el .deployproj de un FMX suyo), y una app FMX corre
    con el en el destino. }
  SN_BUILD_MANIFEST_NEW_LINUX =
    '[BUILD-067] No .deployproj existed, so a deployment manifest was ' +
    'generated next to the project with the project output, exec bit on - ' +
    'what the IDE''s Deployment Manager writes for a Linux app too (an FMX ' +
    'one runs with it). What else it needs on the target (a component''s ' +
    '.so, a data file) goes in with delphi_config add-deployfile.';

  { Lo que el proyecto despliega en la plataforma con OTRA configuracion y
    esta no: add-deployfile anade a una sola, como el IDE (C de la 1.27,
    medido contra el Zorin: un Deploy de Release sin el fichero de Debug, y
    ni una palabra). }
  SN_BUILD_DEPLOY_OTRAS_CONFIGS_FMT =
    '[BUILD-068] What the project deploys on %s with another configuration, ' +
    '%s does not: %s. Each configuration deploys its own list, as in the ' +
    'IDE''s Deployment Manager: delphi_config add-deployfile config=%s adds ' +
    'a file to this one.';

  { Un Build de una plataforma que corre por PAServer: el destino sigue con lo
    ultimo DESPLEGADO (D10 de la 1.29.3, opencode, 17-nov) }
  SN_BUILD_SIN_DESPLEGAR_FMT =
    '[BUILD-076] Built HERE for %s; the target still runs what was last ' +
    'DEPLOYED there, not this build: delphi_build target=Deploy sends it ' +
    'before delphi_paserver remote-run.';

  SN_BUILD_DEPLOYED_FMT =
    '[BUILD-006] Deployed via profile "%s" to %s-%s/%s/ (the target''s PAServer ' +
    'scratch dir), ready to run. Each deploy REWRITES that folder, and what is behind ' +
    'a link in it: keep elsewhere what the app stores beside its binary. Its file list: delphi_config ' +
    'command=view section=deploy (add-deployfile adds); the count: verbosity=verbose.';

  { W1033 en un paquete: units de OTROS paquetes compiladas dentro del
    nuestro. El IDE ensena la lista y pregunta si anadirlos al requires
    (David, 2026-09-23); aqui la lista va en la respuesta y el agente decide. }
  SN_BUILD_REQUIRES_FMT =
    '[BUILD-007] This package compiled %d units of OTHER packages into ' +
    'itself (W1033 implicitly imported): a duplicate of their code, ' +
    'which the IDE would have offered to fix by adding those packages to ' +
    'the requires clause; implicitImports lists the units.%s%s';
  SN_BUILD_REQUIRES_KNOWN_FMT =
    ' [BUILD-008] Their packages, read from the BPLs this install ships: ' +
    '%s. Add them with delphi_config command=add-requires requires="%s" ' +
    'and build again.';
  SN_BUILD_REQUIRES_UNKNOWN_FMT =
    ' [BUILD-009] No BPL of this install declares these units, so their ' +
    'package is not known here (a third-party package outside bin\, or ' +
    'units of your own that belong in contains): %s.';
  { Punto 8 (Hermes 2026-09-23, David 24-sep): units de un .dpk del PROPIO
    workspace. Solo pista: compilar e instalar paquetes no es cosa del server. }
  SN_BUILD_REQUIRES_WORKSPACE_FMT =
    '[BUILD-010] These units belong to packages of YOUR workspace, not ' +
    'to this install: %s. Build that package FIRST (until it compiles ' +
    'there is no .dcp to require), then add-requires it here and build ' +
    'again. Installing a package in the IDE is the operator''s job, never ' +
    'yours.';

  { BUILD-011 se retiro en la 1.29.4 (fila 15 de la revision de mensajes): como se
    cuentan las copias lo dice BUILD-006 }

  { E0017 sobre <job>.wait.exe = el vigia de un remote-run anterior sigue
    vivo porque su programa sigue corriendo en el target. El deploy borra
    la carpeta antes de copiar, asi que ademas puede haberse llevado el .pid
    de ese trabajo. Medido 2026-09-23 (una maquina de la red, GUI viva). }
  SN_BUILD_DEPLOY_LOCKED_FMT =
    '[BUILD-012] The deploy could not rewrite the project folder on the ' +
    'target: msbuild hit E0017 on the watcher of remote-run job %s, ' +
    'which is alive because THAT PROGRAM IS STILL RUNNING there. Stop it ' +
    'first (delphi_paserver command=kill profile=%s project=%s job=%s) and ' +
    'deploy again. Careful: this failed deploy may already have deleted ' +
    'the job''s .pid on the target; if kill then answers JOB-006 (no job ' +
    'alive), close the program on the target by hand (delphi_desktop) ' +
    'before deploying.';

  SN_BUILD_DEPLOY_EMPTY_ENTRY =
    '[BUILD-013] The deployment manifest (the project''s .deployproj) has ' +
    'an entry with an EMPTY local file for this platform (msbuild: Local ' +
    'file "" not found, skipped): a <DeployFile Include=""> written by ' +
    'hand - fix or remove it there. What the project deploys is listed by ' +
    'delphi_config command=view section=deploy.';

  SN_BUILD_MANIFEST_FILLED_FMT =
    '[BUILD-014] The project''s .deployproj did not deploy the project ' +
    'output on %s in every configuration it builds (the IDE writes an ' +
    'empty group for a platform it never deployed; a configuration added ' +
    'later has none): it was added where it was missing, like the IDE''s ' +
    'Deployment Manager would. Extra files (a component''s .so) go in ' +
    'with delphi_config add-deployfile.';

  SR_BUILD_CONFIG_FMT =
    '[BUILD-015 INVALID_PARAM] The configuration "%s" has characters a ' +
    'configuration name cannot have. A configuration is a simple name (letters, ' +
    'digits, space, ".", "_" and "-"): Debug, Release, or whatever your ' +
    'project declares. See the declared ones with delphi_config ' +
    'command=view.';

  // delphi_delete/delphi_move park their target in a trash folder created
  // NEXT TO it. For a ROOT that folder lands in the root's PARENT - a write
  // OUTSIDE the jail - and the whole workspace disappears in one call. The
  // root is the jail, not content.
  SR_ROOT_ITSELF_FMT =
    '[GUARD-014 DENIED] "%s" is a WORKSPACE ROOT (the jail itself), not ' +
    'a working file: deleting or moving it would take the whole project ' +
    'with it and leave the backup OUTSIDE the jail. Delete or move what ' +
    'is INSIDE it (delphi_list shows it to you). Changing the roots is ' +
    'the operator''s job, in settings.ini [Workspace.<name>] Roots.';

  SR_AGENT_CONFINED_FMT =
    '[GUARD-015 DENIED] The server is in confined mode and you (agent ' +
    '"%s") can only WRITE inside your folder <root>\%s\... (or in a ' +
    'shared folder the operator has declared). You can read everything; ' +
    'you can write only what is yours. Create/edit under your folder, or ' +
    'ask the operator to mark that folder as shared.';

  SR_REFERENCE_ROOT_FMT =
    '[GUARD-016 DENIED] "%s" is in a REFERENCE project of this workspace ' +
    '(ReadOnlyRoots: %s). It is read, searched, navigated and its git ' +
    'consulted, but it is not written, not compiled (compiling writes ' +
    'dcu and exe) and not moved: it is there to learn how things are ' +
    'done in-house, not to change it. Your work goes in the roots of ' +
    'delphi_workspace.';

  SN_WORKSPACE_REFERENCE_NOTE =
    '[WS-003] readOnlyRoots are REFERENCE projects: read, search, ' +
    'navigate, git query and fetch work there exactly like in your ' +
    'roots; every write, build, test, move and delete is refused. They ' +
    'are there to learn how things are done in this house, and they win ' +
    'over roots: a folder in both is read-only. delphi_projects lists ' +
    'them with readOnly:true.';

  SR_JAIL_FMT =
    '[GUARD-002 DENIED] "%s" is OUTSIDE the allowed workspaces. This ' +
    'server only operates inside: %s (configured in DELPHI_MCP_ROOTS or ' +
    'settings.ini [Workspace.<name>] Roots; a folder that is only to be ' +
    'read goes in its ReadOnlyRoots).';
  { Una raiz de solo lectura en la lista de GUARD-002 (Lsp.Guard.NegativaDeJaula) }
  SF_JAIL_SOLO_LECTURA_FMT = '%s (read-only)';

  { La ruta de RED de un sitio que el operador declaro con su letra (una
    unidad de red conectada), mandada por un agente. Sigue negada: cada
    sitio vale en la forma en que se declaro. Con el mensaje de la jaula,
    el enmascarador de salida la ensenaba ya traducida a esa letra, y la
    negativa se contradecia: "srvx:\a esta FUERA; solo se trabaja en
    srvx:\" (segundo revisor de la 1.8.2). El %s es la forma declarada:
    sale con su unidad virtual, que es la que el agente puede usar. }
  SR_JAIL_FORMA_DE_RED_FMT =
    '[GUARD-029 DENIED] That is the network path of "%s", a place this ' +
    'server declares by its drive. A place is taken only in the form it ' +
    'was declared in: use that one.';

  { El modo local (un proceso sin workspace activo) cerrado al cargar: por
    que (SF_CIERRE_*). A quien llama se le dice que no es cosa suya. }
  SR_LOCAL_CERRADO_FMT =
    '[GUARD-030 DENIED] This server process admits nothing in its local ' +
    'mode: %s. It does not depend on your call: it is the operator''s to ' +
    'fix, and the startup log of the server names what.';

  SF_CIERRE_PROTECCION =
    'an entry of DELPHI_MCP_READONLY_ROOTS, DELPHI_MCP_READONLY_PATHS or ' +
    'DELPHI_MCP_VAULT_PATH was not loaded, and what it names could be ' +
    'written';

  { Un proceso lanzado con un token (stdio) cuando su settings.ini no se pudo
    leer: el workspace de ese token puede estar en el (revisor propio,
    9-oct-2026). }
  SF_CIERRE_INI_SIN_LEER =
    'it was started with a token, and the settings.ini that says whose ' +
    'workspace it opens could not be read';

  SF_CIERRE_WORKSPACE_FMT =
    'the token it was started with is the one of [Workspace.%s], and that ' +
    'workspace is closed';

  SR_ROOTS_INVALID =
    '[WS-004 DENIED] [Workspace.<name>] Roots is configured but none of ' +
    'its paths is valid (extra quotes, a drive that does not exist...). ' +
    'For safety everything is refused until settings.ini / ' +
    'DELPHI_MCP_ROOTS is fixed.';

  // An unserved "srvz:" used to be expanded to the REAL "Z:\", so the
  // rejection echoed a drive letter of the host - and the outbound mask only
  // covers served letters, so it came back raw. Probing srva: .. srvz: told
  // the client which drives the machine has (field round 10). Unserved units
  // never touch the filesystem now; this says so without naming anything the
  // client cannot already get from delphi_workspace.
  SR_UNIT_UNKNOWN_FMT =
    '[CFG-006 DENIED] "%s" is not a drive of this server. The valid ' +
    'drives are: %s. Ask for the paths with delphi_workspace and use ' +
    'them exactly as the server returns them.';

  // This is a pure DEVELOPMENT/COMPILE server: nothing runs on it except a
  // test project (AllowTests). Running a compiled artifact belongs on a real
  // target through remote-run (delphi_run, execution here, retired 2026-09-23).
  // A build must never EXECUTE code on a compile-only server. If the project
  // carries shell-running / file-planting MSBuild tasks, refuse the build
  // (unless build scripts were opted into) - field round 7: upload could plant
  // a .dproj whose <Target><Exec> ran arbitrary commands at build time. An inert
  // custom <Target> (Message/PropertyGroup only) is NOT refused (field round 9).
  { Wrong KIND of file, which is not the same as a missing one. Until
    2026-09-20 there was no type check at all and the hazard scan below stood
    in for it: CHANGELOG.md was "refused" for an <Exec> task it does not have
    (the word appears in prose describing that very guard) while LICENSE,
    which contains no "exec" anywhere, sailed past and MSBuild was spawned on
    the text of an MIT licence. "error:" and not "RECHAZADO:" on purpose
    (rule 11): nothing was denied, the argument does not fit - correct it and
    repeat. }
  SR_BUILD_NOT_A_PROJECT_FMT =
    '[BUILD-016 INVALID_PARAM] "%s" is not a Delphi project. ' +
    'delphi_build compiles a .dproj, or the .dpr/.dpk next to one. Find the project with ' +
    'delphi_projects, or look at the ones in a folder with delphi_list.';

  { El .dproj no se pudo LEER para comprobar que no ejecuta nada: se
    compilaba igual, con el escaner mirando un texto vacio (sexta revision:
    fallaba ABIERTO). Ahora no se compila. }
  SR_BUILD_DPROJ_ILEGIBLE_FMT =
    '[BUILD-045 DENIED] I could not read %s to check that the build runs ' +
    'nothing (%s), so it is not built. If another process holds it, ' +
    'close it and repeat.';

  { Una plataforma que el proyecto no declara (o tiene desactivada) no se
    compila: lo que compila un agente lo tiene que compilar igual el operador
    en el IDE sin reconfigurar (Lsp.Dproj.PlataformaNoDeclarada). }
  SR_BUILD_PLATAFORMA_NO_DECLARADA_FMT =
    '[BUILD-046 DENIED] %s is not an enabled platform of this project ' +
    '(enabled: %s): the IDE would not build it - nor make it the default - ' +
    'without adding it, and what is done here has to build the same there. ' +
    'delphi_config command=add-platform platform=%s declares it as the IDE ' +
    'does (for a remote one, sdk= and profile= go in the same call).';

  { Un .dproj que no cierra su <Project> (Lsp.Dproj.DprojIncompleto): un
    upload cortado dejaba el bloque <Platforms> fuera y el build decia
    BUILD-046 "plataforma no habilitada" (Hermes, 21-oct-2026; 1.21.4). }
  SR_BUILD_DPROJ_INCOMPLETO_FMT =
    '[BUILD-055 DENIED] %s is incomplete: it does not close its <Project> ' +
    'element (an upload cut short, or an edit left half way), so nothing ' +
    'read from it can be trusted and it is not built. Upload the whole file ' +
    'again from offset=0, or put back the copy an upload left in ' +
    '__delphi-patch (its answer names it in "backup"; delphi_list ' +
    'includetrash=true lists the copies): delphi_delete this file, then ' +
    'delphi_move that copy to its name, without copy=true.';

  SR_BUILD_HAZARD_FMT =
    '[BUILD-017 DENIED] The project contains %s. This server only ' +
    'COMPILES, never executes: a build is approved only when every piece ' +
    'of the project is one a compile-only build understands, and an ' +
    'unknown element, a task that runs a program or writes files, free ' +
    'text for the compiler''s command line or an <Import> it cannot read ' +
    'is not. Compile a .dproj as the IDE writes it (a <Target> that only ' +
    'prints a message IS accepted; a pre/post build ' +
    'event for signing or copying is not refused either: it is compiled ' +
    'without running it and the answer says so). For a trusted project ' +
    'to really run its tasks, the operator enables it with ' +
    '[Workspace.<name>] AllowBuildScripts=1.';
  SN_BUILD_EVENTS_SKIPPED =
    '[BUILD-018] Compiled WITHOUT running the project''s pre/post build ' +
    'events (signing, copies, EurekaLog...): this server only compiles. ' +
    'The binary is good for testing and running while you work; the ' +
    'final, signed version is compiled by the operator outside this ' +
    'server, where those events run. With AllowBuildScripts=1 in the ' +
    'workspace they would run.';
  SN_BUILD_OUTPUT_SUPPLIED =
    '[BUILD-054] The project does not declare where this platform and ' +
    'config put part of what the build writes (outputSupplied names ' +
    'which: the .dcu, .bpl, .dcp or .hpp folder). The IDE would leave those ' +
    'next to each source - a component''s inside its install folder - or ' +
    'in its global Bpl/Dcp folders, outside the project; this build put ' +
    'them in the project''s binary output folder instead (dir), the ' +
    'layout the IDE gives a new project. Nothing was written to the ' +
    '.dproj, and a folder the project does declare is always the one ' +
    'used: delphi_config set-output declares it for good.';

  SR_BUILD_RESERVED_PROP_FMT =
    '[BUILD-019 DENIED] The project (or something it imports) defines ' +
    '%s, a reserved IDE property. The <Import>s of ' +
    'CodeGear.Common.Targets and CodeGear.Profiles.Targets (and the ' +
    'UserTools.proj of every .dproj) resolve the file they load through ' +
    'it, and this server trusts those IDE <Import>s without reading ' +
    'them: redefining it diverts one of them to a file the project ' +
    'chooses, and that way code is loaded and executed during the build ' +
    'WITHOUT a visible <Import> in the .dproj. This server only ' +
    'compiles, never executes: remove that property from the project and ' +
    'from what it imports (delphi_config does not write it). For a ' +
    'trusted project to really run its tasks, the operator enables it ' +
    'with [Workspace.<name>] AllowBuildScripts=1.';

  // ---------------------------------------------------------------------
  // vault_* (knowledge vault: Markdown notes linked with [[wikilinks]])
  // These descriptions ARE the doctrine the agent sees: lazy loading, write
  // in the vault's language, log vs progress discipline, read the write-rules before
  // creating. What can be enforced by code lives in Mcp.Tools.Vault.
  // ---------------------------------------------------------------------
  SD_VAULT_SEARCH =
    'Searches the knowledge vault (Markdown notes linked with ' +
    '[[wikilinks]]). PROTOCOL: when starting a task, first call ' +
    'vault_read WITHOUT path to get the rules and the index; decide from ' +
    'the index descriptions which notes to load with vault_read - lazy ' +
    'loading, never read the vault in bulk.';

  SD_VAULT_READ =
    'Reads a note of the knowledge vault by relative path. WITHOUT path ' +
    'it returns the rules (AGENTS-VAULT.md) + the index (MEMORY.md), or how to ask for the index when both do ' +
    'not fit one answer: do ' +
    'that when starting. The [[wikilinks]] in the content refer to other ' +
    'notes - locate them with vault_search target=files. NOTE: the vault ' +
    'this server serves is the one its operator has exposed (the ' +
    'VaultPath= of YOUR [Workspace.<name>] in settings.ini), which may ' +
    'be a COPY and not the user''s live folder: if something sounds ' +
    'outdated, ask before taking it as good.';

  SD_VAULT_APPEND =
    'Appends content to an existing vault note (log entries, progress ' +
    'updates). Write in the vault''s language (AGENTS-VAULT-WRITE.md says ' +
    'which). Log format: dated entry under the section of the day. In ' +
    'progress.md respect its snapshot structure: live status lines, the ' +
    'history goes in log - do not accumulate; if you close a matter, ' +
    'delete its line with vault_patch instead of adding "done". The ' +
    'server keeps a copy of the original before writing.';

  // "el indice que corresponda" sent agents straight into the governance
  // wall: they read it as MEMORY.md, vault_patch refused it every time, and
  // the note was left created but unlinked (defontsito's field report,
  // 2026-09-11). The instruction now names the ONLY index they can edit
  // (the project's own notes) and spells out the human path for MEMORY.md.
  SD_VAULT_CREATE =
    'Creates a new note in the vault. BEFORE creating: read ' +
    'AGENTS-VAULT-WRITE.md (decision tree of where each thing goes, and ' +
    'templates) and link the note with [[wikilinks]] from the project ' +
    'notes (context.md, log.md, progress.md) - NOT from MEMORY.md: that ' +
    'root index is governance and is always refused; if the note ' +
    'deserves an entry there, ask for it in your answer or in a ' +
    'delphi_report and a person will do it. Write in the vault''s ' +
    'language (AGENTS-VAULT-WRITE.md says which). Do not reorganize ' +
    'folders or move existing notes - that requires a human OK. It never ' +
    'overwrites: if the note exists, it is refused.';

  SD_VAULT_PATCH =
    'Targeted edit of a note: replaces old_text (UNIQUE in the file) ' +
    'with new_text. For striking closed lines of a progress or ' +
    'correcting a fact. To add content use vault_append; for large ' +
    'rewrites, stop and ask the user. The server keeps a copy of the ' +
    'original before writing.';

  { Lo PRIMERO de las instructions del initialize, con vault o sin el: un mapa de
    las tools para el cliente que difiere su carga (Claude Code solo ve nombres
    hasta que pide una) y no sabe por cual empezar (B10 de la 1.28, medido en
    superficie-tools-1-27: 300-500 caracteres). Viaja en CADA prompt: corto. Las
    unidades, las de la sesion (Lsp.Mascara.UnidadesServidas; decia srvd:, W17 de la
    1.35). [la lista] }
  SD_SERVER_INSTRUCTIONS_FMT =
    'Delphi server: read, edit, build, test and deploy Delphi code on THIS ' +
    'machine (its disks: %s). Start with delphi_workspace (your ' +
    'roots) and delphi_help (task -> tool; command=conventions, the house ' +
    'rules). Read: delphi_read, delphi_search, delphi_list, delphi_symbols. ' +
    'Edit by anchor: delphi_edit (Pascal), delphi_textedit (other text), ' +
    'delphi_changeset (several files). Forms: delphi_designer. Build: ' +
    'delphi_build; does it work: delphi_test. Git: delphi_git.';

  // Handed to the model in the initialize response when a vault is configured
  // - unless the vault ships its own VAULT-INSTRUCTIONS.md, which wins. Short
  // on purpose: instructions travel in EVERY prompt of every client, so the
  // heavy doctrine stays behind vault_read (no path).
  SD_VAULT_INSTRUCTIONS =
    'This server gives access to a KNOWLEDGE VAULT: Markdown notes ' +
    'linked with [[wikilinks]] holding the conventions, patterns, ' +
    'decisions and status of each project. PROTOCOL when starting any ' +
    'task: (1) call vault_read WITHOUT path - it returns the vault rules ' +
    'and the note index; (2) identify the project you are working on and ' +
    'load its context.md and its progress.md; (3) the other notes, only ' +
    'on demand when the index says they apply (lazy loading - never read ' +
    'the vault in bulk). If the vault allows writing, read ' +
    'AGENTS-VAULT-WRITE.md first and respect the vault''s language.';

  SD_VAULT_PROMPT =
    'Loads the knowledge vault bootstrap: its rules and the note index. ' +
    'Use it when starting, or to reload the index in the middle of a ' +
    'long session.';

  SF_VAULT_PROMPT_HEADER =
    'These are the rules and the index of this server''s knowledge vault. ' +
    'Work with lazy loading: load only the notes the index says apply to ' +
    'your task, with vault_read.';

  // Decia "este servidor no tiene vault configurado ([Vault] Path)" y las dos
  // mitades eran falsas desde v0.98: el servidor PUEDE tener vault (el de otro
  // workspace) y la clave [Vault] Path ya no existe. Un agente que leyera eso
  // le contaba a su operador algo que no es y lo mandaba a una seccion que no
  // esta (medido el 2026-09-20 con un servidor de dos workspaces, uno con
  // vault y otro sin el).
  SR_VAULT_UNSET =
    '[VAULT-035 DENIED] YOUR workspace declares no knowledge ' +
    'vault. The vault belongs to the ACTIVE workspace: it is declared ' +
    'with VaultPath= in its [Workspace.<name>] section of the server''s ' +
    'settings.ini (and VaultReadOnly=0 if it must also be writable). ' +
    'These tools appearing here only means that SOME workspace of this ' +
    'server has a vault, not that it is yours. If you need it for your ' +
    'work, ask for it with delphi_report.';
  { ...y uno que SI lo declara y cuya carpeta no se alcanza (no existe, o su
    unidad de red no contesta): decia VAULT-035, "no declara vault" (A4 de
    cierre-final-1-29-1, 10-nov-2026). Lsp.Settings.VaultNoDisponible }
  SR_VAULT_INALCANZABLE =
    '[VAULT-043 DENIED] Your workspace declares a knowledge vault, but its ' +
    'folder cannot be reached now (it does not exist, or its drive does not ' +
    'answer). Only the operator can bring it back: tell them with ' +
    'delphi_report. Nothing was read.';

  SR_VAULT_PROMPT_NO_EXISTE_FMT =
    '[VAULT-041 NOT_FOUND] Prompt "%s" does not exist. Prompts come from the ' +
    'knowledge vault of your workspace; prompts/list names the ones there are.';

  // No echo of the offending path on purpose: the outbound filter rewrites
  // server drive letters, so echoing "C:/Windows/win.ini" came back as
  // "srvc:/Windows/win.ini" - something the agent never sent, confusing to
  // debug (field round 8). The rule itself is what the agent needs.
  // The vault is reachable ONLY through the vault_* tools, wherever it lives -
  // including inside a workspace root. Otherwise delphi_edit could rewrite a
  // note behind the vault's back: no automatic backup, and the governance
  // files (rules and index) would stop being protected.
  SR_VAULT_NOT_CODE =
    '[VAULT-002 DENIED] That path belongs to the KNOWLEDGE VAULT, which ' +
    'is not touched with the code tools. Use vault_read / vault_search ' +
    'to consult it (and vault_append / vault_create / vault_patch if ' +
    'this server allows writing to it): that way a backup copy is kept ' +
    'and its rules are respected.';

  SR_VAULT_WOULD_EMPTY =
    '[VAULT-003 DENIED] That replacement would leave the note EMPTY, and ' +
    'deleting knowledge is not an operation of this server (there is no ' +
    'delete and no full rewrite, by design). If the note really has to ' +
    'be removed, tell the user and let a person do it.';

  SR_VAULT_JAIL =
    '[VAULT-004 DENIED] That path leaves the vault. Use a RELATIVE path ' +
    'inside the vault (projects/x/context.md): no drives, no absolute ' +
    'paths and no "..". Locate notes with vault_search target=files.';

  SN_VAULT_MORE_FMT =
    #10 +
    '[VAULT-036] --- Showing lines %d..%d of %d. Ask for the rest with ' +
    'vault_read {offset: %d} (and limit if you want smaller chunks).';

  SR_VAULT_TARGET_FMT =
    '[VAULT-005 INVALID_PARAM] target="%s" does not exist. There are ' +
    'only two: files (searches the NAMES of the notes, with glob: *.md, ' +
    '*delphi*) and content (searches INSIDE the text, with a regular ' +
    'expression). Default: files.';

  SN_VAULT_SHOWN_FMT =
    #10 +
    '[VAULT-037] --- Showing lines %d..%d of %d (to the end).';

  SR_VAULT_PAST_END_FMT =
    '[VAULT-006 INVALID_PARAM] offset %d is past the end: "%s" has %d ' +
    'lines. Ask from offset=1 or from a line that exists.';

  SN_VAULT_BOOTSTRAP =
    '[VAULT-038] # Vault bootstrap: the rules (AGENTS-VAULT.md) and the ' +
    'index (MEMORY.md); when the two do not fit one answer, its last lines say how to ask for the second.'#10 +
    'Lazy loading: use the index to decide which notes to open with ' +
    'vault_read; do not read the whole vault.'#10#10;

  // When rules + index do not fit in one result, the split is between FILES:
  // the first arrives whole and the second is asked for by name. Never half a
  // file - and it mirrors how the vault is read locally, one file per read.
  SN_VAULT_BOOTSTRAP_NEXT_FMT =
    #10 +
    '[VAULT-007] --- Not here: %s, which exists but does not fit together with the above ' +
    'in a single answer. Ask for it whole with vault_read {path: "%s"}.';

  // Decia "en este servidor ([Vault] ReadOnly=1)" y otra vez las dos mitades
  // estaban caducadas: el ajuste es del WORKSPACE y la clave se llama
  // VaultReadOnly. Ademas se daba esta respuesta cuando el workspace NO tenia
  // vault (ver SR_VAULT_UNSET), que es otra cosa.
  SR_VAULT_READONLY =
    '[VAULT-008 DENIED] The vault of YOUR workspace is READ-ONLY ' +
    '(read-only is the default; VaultReadOnly=0 in its ' +
    '[Workspace.<name>] section of the server''s settings.ini opens it ' +
    'for writing). You can consult it with vault_read and vault_search; ' +
    'if you need to write to it, ask for it with delphi_report.';

  SR_VAULT_GOVERNANCE =
    '[VAULT-009 DENIED] AGENTS-VAULT.md, AGENTS-VAULT-WRITE.md, ' +
    'MEMORY.md and VAULT-INSTRUCTIONS.md are the GOVERNANCE files of the ' +
    'vault (its rules, its index and the instructions every client gets on ' +
    'connecting) and are only touched under human supervision. You can read ' +
    'them (vault_read without path). If a new note needs indexing, say ' +
    'so in your answer or file it with delphi_report (command=report) so ' +
    'a person does ' +
    'it; the note you created is valid anyway even if it is not in the ' +
    'index yet.';


  // ---------------------------------------------------------------------
  // delphi_paserver (connection profiles against a live PAServer)
  // The profile file is written by paclient.exe itself (--local), so the
  // format - password encrypted included - is always the IDE's own, never
  // invented here. --passfile was measured and REJECTED for add-profile:
  // it stores the passfile PATH in the profile, leaving the password in
  // plain text on disk forever; --password stores it encrypted inside.
  // ---------------------------------------------------------------------
  { Lo que cada subcomando hace vive en SP_PASERVER_COMMAND; aqui se contaba
    otra vez (revisor de tokens, 4-oct-2026): queda el mapa y lo que solo
    decia este texto. }
  SD_PASERVER =
    'Building for OTHER platforms (Linux, macOS) via PAServer: ' +
    'installers, this server''s connection profiles and SDKs, running ' +
    'what a project deployed on Linux or Windows. Subcommands in ' +
    '"command". First time: packages (installer: download with ' +
    'delphi_fetch, run on the target) -> add-profile -> test-connection ' +
    '-> get-sdk (libraries the linker needs; once per TARGET MACHINE, ' +
    'not per project, again after an OS upgrade there; platforms says if ' +
    'already pulled) -> delphi_build for that platform -> delphi_build ' +
    'target=Deploy -> remote-run. Enabling a platform in a project: ' +
    'delphi_config.';

  SP_PASERVER_COMMAND =
    'platforms (default: targets of this server + profile/SDK status) | ' +
    'packages (PAServer installers for the target) | profiles ' +
    '(connection profiles, SDKs) | reseat (write missing IDE seats of ' +
    'profiles on disk; no PAServer, no password) | add-profile (profile, ' +
    'host, password; optional port, platform. Host must be in the ' +
    'workspace''s RemoteHosts: registering a profile IS declaring where ' +
    'this machine may connect. Existing name refused, never overwritten; ' +
    'also shown in the IDE) | remove-profile (also from the IDE; its ' +
    'file and seat copied first, the answer says where) | ' +
    'test-connection (with profile: full handshake; host+port without ' +
    'profile: raw TCP probe, same host rule) | get-sdk (pulls the ' +
    'sysroot from the PAServer of "profile" into its own folder named ' +
    'after the target distro, for delphi_build AND the IDE SDK Manager; ' +
    'minutes. Never over an SDK it did not bring. Replaced files copied ' +
    'first (10 kept per file); identical ones not rewritten) | ' +
    'reseat-sdk (rewrite the IDE seat of an SDK get-sdk brought; no ' +
    'network; "sdk" names one, none = all) | remove-sdk (its .sdk file ' +
    'and IDE seat, copied first; the sysroot stays on disk, the answer ' +
    'says where) | remote-run (runs what THAT project deployed on the ' +
    'target of "profile", nothing else; returns exit code and output ' +
    '(long: last lines, or all into out); nothing to install, PAServer ' +
    'runs it. On timeout NOT killed: a program with a window stays up; ' +
    'you get partial output and stillRunning=true) | kill (stops a job ' +
    'remote-run left running) | output (what a job wrote, as remote-run ' +
    'gives it: so far while alive; once ended, with exit code, then ' +
    'deleted on the target) | jobs (jobs this server started for that ' +
    'project and profile, newest last: the ids output and kill take)';
  SP_PASERVER_PROJECT =
    'remote-run, kill, output, jobs: the ABSOLUTE path of the .dproj (or ' +
    'its .dpr) whose DEPLOYED program it is (not its name). The server ' +
    'derives its path on the target ' +
    '(<user>-<profile>/<Project>/<Project>, what target=Deploy wrote); ' +
    'nothing else there can run.';
  SP_PASERVER_EXE =
    'remote-run OPTIONAL: a file its .deployproj lists, run instead of ' +
    'its binary. A name, no path.';
  SP_PASERVER_ARGS =
    'remote-run, optional: program arguments, as a command line (double ' +
    'quotes group one). No shell: they arrive as written. No line break; ' +
    'on a Windows target a double quote or an empty argument cannot ' +
    'arrive.';
  { el plazo de remote-run y el de delphi_test run, por defecto y su tope, UNA
    vez: su texto y el codigo (Lsp.Listas.ValorAcotado). Estaban en los dos
    (WHEN SEEN de F1 de la 1.29) }
  PLAZO_REMOTE_RUN = '30000';
  TOPE_REMOTE_RUN = '300000';
  PLAZO_TEST = '120000';
  TOPE_TEST = '600000';
  SP_PASERVER_TIMEOUT =
    'remote-run: max milliseconds to wait (default ' + PLAZO_REMOTE_RUN +
    ', max ' + TOPE_REMOTE_RUN + ')';
  SP_PASERVER_NAME =
    'PAServer connection profile name (letters, digits, "_", "-", "."); ' +
    'the same "profile" as delphi_build and delphi_desktop; add-profile ' +
    'creates it';
  SP_PASERVER_HOST =
    'Target PAServer host or IP (add-profile; test-connection without ' +
    'profile: raw TCP probe)';
  { El puerto en que escucha PAServer si nadie le da otro (paserver -port=N),
    escrito UNA vez: lo componen los textos y lo lee el codigo (PuertoDePAServer,
    Lsp.RemoteRun). Eran seis textos con el numero a mano (B5 de la 1.29); una
    constante de texto, para que un atributo del esquema la pueda componer. }
  PUERTO_DE_PASERVER = '64211';
  SP_PASERVER_PORT =
    'Target PAServer port (add-profile, test-connection). Default: ' +
    PUERTO_DE_PASERVER;
  SP_PASERVER_PASSWORD =
    'add-profile: PAServer password. Used once to create the profile; ' +
    'stored encrypted, never shown back';
  SP_PASERVER_PLATFORM =
    'The profile''s platform, one paclient takes (Linux64, OSX64, ' +
    'Win64...). Default: Linux64';

  { Un parametro que no es del comando (Lsp.Guard.ParametroQueNoVa; decima).
    Solo se nombra el parametro, nunca su valor (password). }
  SR_PASERVER_NO_VA_CON_COMANDO_FMT =
    '[PAS-051 INVALID_PARAM] "%s" does not go with command=%s (it would ' +
    'be ignored). Nothing was done: %s takes %s.';
  // lo que toma un modo sin parametros propios (Lsp.Guard.ParametroQueNoVa)
  SF_MODO_SIN_PARAMETROS =
    'no parameters';
  // con que modos SI va lo que sobraba, de la misma tabla (ParametroQueNoVa;
  // DSGN-047 de la 1.20): el parametro, o todo lo enviado si un modo lo lleva
  SF_PARAMETRO_VA_CON_FMT =
    ' "%s" goes with: %s.';
  SF_LO_ENVIADO_VA_CON_FMT =
    ' What you sent (%s) goes with: %s.';
  { ...y los OTROS que tampoco van, de la misma llamada (ParametroQueNoVa nombraba
    solo el primero, y cada uno costaba otro rechazo: S2 del revisor de la 1.29.3,
    como SYS-015). %s = Citados }
  SF_TAMBIEN_SOBRAN_FMT =
    ' Nor does it take %s.';

  SR_PASERVER_CMD =
    '[PAS-001 INVALID_PARAM] Command must be platforms | packages | ' +
    'profiles | reseat | add-profile | remove-profile | test-connection ' +
    '| get-sdk | reseat-sdk | remove-sdk | remote-run | kill | output | jobs';
  { command=jobs (B-jobs de la 1.29.4): la lista que D32 daba solo en una negativa,
    pedida por su nombre. Medido en Hermes: ~21 llamadas a jobs, list o status que
    daban PAS-001, casi todas lejos de su remote-run o tras compactar }
  SR_PASERVER_JOBS_NEEDS =
    '[PAS-078 INVALID_PARAM] jobs needs "profile" and "project" (the .dproj you ' +
    'ran with remote-run): it lists that project''s jobs on that machine.';
  SN_PASERVER_JOBS_NOTE =
    '[PAS-079] The jobs this server started for this workspace, project and ' +
    'profile since it last started, newest last. command=output with profile, ' +
    'project and job reads one (alive: what it wrote so far; ended: the rest and ' +
    'its exit code, then it is gone); command=kill stops one.';
  { Lo que significa un salto de linea al FINAL de "new", dicho igual en
    delphi_edit, delphi_textedit y delphi_changeset (LineasDeNew, Lsp.Patch). }
  SP_NEW_SALTO_FINAL =
    '. Final line break dropped; each extra one adds a blank line.';
  SP_PASERVER_JOB =
    'kill, output: the "jobId" a remote-run answer gave you. Requires ' +
    'profile and project (same .dproj path): only a job of THAT project ' +
    'on THAT machine, started from this workspace.';
  { Los dos out= que vuelcan texto a un fichero del agente (el logcat de
    delphi_adb y remote-run/output de delphi_paserver), dicho UNA vez: que
    pasa con uno que ya estaba (Lsp.Puertas.Coloca, FrenteAlDestino; R10 del
    revisor del paisaje del 10-nov-2026: ninguno de los dos lo decia; su copia
    en la papelera es la regla de la casa, y decirlo aqui pasaba tools/list de
    su presupuesto, test_docs_tokens T1) y como
    se lee lo escrito (lo repetian SN_REMOTERUN_LOGFILE y SN_ADB_LOGFILE, R8) }
  OUT_DE_UN_VOLCADO_QUE_YA_ESTA =
    ' A file already there is replaced.';
  COMO_SE_LEE_UN_VOLCADO =
    'delphi_read reads it (400 lines a call, tail=N for its end), delphi_search ' +
    'searches it, delphi_fetch downloads it.';
  SP_PASERVER_OUT =
    'remote-run, output: .txt/.log FILE for ALL the program wrote, ' +
    'instead of its last lines.' + OUT_DE_UN_VOLCADO_QUE_YA_ESTA;
  SR_PASERVER_OUT_LOG =
    '[PAS-077 INVALID_PARAM] The "out" of remote-run and output must end ' +
    'in .txt or .log.';
  { out= de delphi_build (B de la 1.29.3), el tercer volcado de la familia: medido
    en el state.db de Hermes desde el 12-nov, los 10 SYS-015 de out querian el
    log ENTERO del build en un .log suyo, como remote-run out=, y 5 iban con
    verbosity=quiet: la respuesta corta y el log en el fichero. Por eso el log es
    un log de fichero de msbuild con su verbosidad (normal; detailed con
    verbose), no la consola, que en quiet no escribe nada en un build limpio. Lo
    juzga y lo coloca lo de los otros dos (VolcadoDenegado, ColocaContenido,
    PonElVolcado) }
  SP_BUILD_OUT =
    '.txt/.log FILE on this server for the whole msbuild log, normal ' +
    'verbosity (detailed with verbose), whatever the answer shows.' +
    OUT_DE_UN_VOLCADO_QUE_YA_ESTA;
  SR_BUILD_OUT_LOG =
    '[BUILD-077 INVALID_PARAM] The "out" of delphi_build must end in .txt or ' +
    '.log. Nothing was built.';
  SN_BUILD_LOGFILE =
    '[BUILD-078] logfile, on the server: this build''s whole msbuild log (normal ' +
    'verbosity; detailed with verbose). ' + COMO_SE_LEE_UN_VOLCADO;
  { ...y cuando msbuild no dejo su log (no llego a arrancar): lo que hay es su
    CONSOLA, a la verbosidad pedida (S4 del revisor de la 1.29.3) }
  SN_BUILD_LOGFILE_CONSOLA =
    '[BUILD-082] logfile, on the server: msbuild left no log of its own, so this ' +
    'is what it said on its CONSOLE, at the verbosity asked. ' + COMO_SE_LEE_UN_VOLCADO;
  { files= de delphi_build (informes de Fable, 27-nov-2026): "avisa algo lo que
    acabo de tocar?" con 81 avisos de siempre de otras unidades, y hints cortados a
    50 de 59; dos agentes recompilaron con out= y buscaron con grep }
  SP_BUILD_FILES =
    'Only warnings and hints of these files: file-name masks separated ' +
    'by ";" (UMain.pas;*.Maestro*.pas), matched against the file each ' +
    'message names. With it, they come at any verbosity, quiet too; ' +
    'errors always whole.';
  SR_PASERVER_JOB_NEEDS_FMT =
    '[PAS-002 INVALID_PARAM] %s needs "profile", "project" (the ' +
    '.dproj of that remote-run) and "job" (the jobId it returned). Only ' +
    'a job this server started for that project on that machine, from ' +
    'this workspace, is touched.';
  SR_REMOTERUN_BADJOB =
    '[RUN-001 INVALID_PARAM] "job" is not a job id of this server ' +
    '(date-time-fragment, as remote-run returns it).';
  { kill/output de un trabajo que este proceso no arranco para ese workspace,
    perfil y proyecto (1.22.2: valia cualquier id con el alfabeto bueno; el
    workspace, revisor del paisaje del diff de la 1.29.3) }
  SR_REMOTERUN_JOB_AJENO_FMT =
    '[RUN-021 NOT_FOUND] Job %s was not started by this server for this ' +
    'workspace, project and profile: kill and output only touch a job ' +
    'remote-run started here, from the same workspace, with the same ' +
    'project and profile. A server knows only ' +
    'the jobs its own process started: after a restart, an older job can ' +
    'only be stopped on the target. Nothing was stopped or read.';
  { Lo que sigue a RUN-021 y a RUN-001: los trabajos que SI son de ese perfil y
    proyecto, el paso siguiente (D32 de la 1.29.3: tras compactar, Hermes
    invento un id, lo repitio con kill, y antes probo command=jobs y
    command=list buscando la lista). %s = los ultimos, del mas antiguo al mas
    nuevo, separados por coma }
  SF_REMOTERUN_TRABAJOS_FMT =
    ' The jobs this server started for this workspace, project and ' +
    'profile, newest last: %s.';
  SF_REMOTERUN_NINGUN_TRABAJO =
    ' Since it last started, this server has started no job for this ' +
    'workspace, project and profile.';
  { Un programa que una senal mato en un destino Linux: el lanzador
    (McpRunJob, WTERMSIG) da 128 + su numero, como el shell, y el codigo solo
    no lo decia (D14 de la 1.29.3: 139 con la salida cortada). [codigo, la base
    (JOB_RC_SENAL_BASE, NodeProtocolo.inc), numero de la senal]; sin tabla de
    nombres: el numero es lo que da el destino }
  SN_REMOTERUN_SENAL_FMT =
    '[RUN-036] exitCode %d on this target is how the launcher reports a ' +
    'program killed by a signal: %d + the signal number, as the shell does - ' +
    'here signal %d (unless the program returned that number itself). Its ' +
    'output ends where the signal stopped it.';
  { RUN-002, RUN-003 y RUN-004 se retiraron en la 1.29.4 (fila 13 de la revision de
    mensajes): la plantilla de kill y output va en RUN-019, y lo que mato kill lo
    dicen JOB-006/007 }
  { [perfil, el .dproj, el trabajo]: la plantilla con el .dproj DE VERDAD, no
    <the same .dproj> (los PAS-002 sin project de Hermes, 1.29.4) }
  SN_REMOTERUN_OUTPUT_ALIVE_FMT =
    '[RUN-005] Still alive. Ask again for more; once it ends: the rest and its ' +
    'exit code, then it is deleted from the target. To stop it: command=kill ' +
    'profile=%s project=%s job=%s.';
  SN_REMOTERUN_OUTPUT_DONE =
    '[RUN-006] Finished: its output and its exit code. Once read, it ' +
    'has been deleted from the target (like a mailbox): asking ' +
    'for it again brings nothing.';
  { Lo NUEVO de un trabajo desde la ultima vez que este workspace lo leyo
    (Lsp.RemoteRun.PonLoNuevo, D18 de la 1.29.3): una LINEA dentro de "output",
    justo antes de lo nuevo (P4 = D34 de la 1.29.4: lo nuevo iba entero otra vez
    en newSinceLastRead). [las lineas nuevas, la hora de la lectura anterior, los
    segundos desde ella]. Caso de campo, 17-nov: un agente no supo a cual de sus
    toques correspondia lo que leia }
  SN_REMOTERUN_LO_NUEVO_FMT =
    '[RUN-034] --- %d new line(s) below, since your last read at %s (%d s ago) ---';
  SN_REMOTERUN_NADA_NUEVO_FMT =
    '[RUN-035] Nothing new since your last read at %s (%d s ago).';
  { La salida de un programa que no cabe en una respuesta: sus ultimas
    lineas (ColaDeSalida, V80 de la 1.23.1). %d = los bytes de su fichero de
    salida en el destino, %d = las lineas que van }
  SN_REMOTERUN_COLA_FMT =
    '[RUN-023] Its output on the target is %d bytes; this answer ' +
    'carries its last %d lines. All of it goes to a file with ' +
    'out=<file.txt> on the remote-run or output that reads it (once read ' +
    'whole, it is deleted from the target).';
  { out= de remote-run y output (RUN-023 de Hermes, 9-nov: su veredicto iba
    en la CABEZA de 412 lineas y la cola se lo llevaba, sin vuelta atras: la
    salida leida se borra del destino). Lo que escribio el programa, entero y
    con sus bytes, en un fichero del agente (Lsp.RemoteRun.GuardaLoDelPrograma) }
  SN_REMOTERUN_LOGFILE =
    '[RUN-028] logfile, on the server: all the program wrote, as written (without ' +
    'the launcher''s lines). ' + COMO_SE_LEE_UN_VOLCADO;
  SN_REMOTERUN_LOGFILE_VIVO =
    '[RUN-029] Still running: output with out= again rewrites it up to now.';
  SN_REMOTERUN_OUT_PENDIENTE =
    '[RUN-030] Its out= file is written by output (what it has by then; all of it ' +
    'once it ends).';
  { Un fallo del LANZADOR (el programa no esta, no es nativo: el "error" de la
    respuesta): del programa no hay nada que escribir. Se escribia el texto
    del lanzador en el out=, y RUN-028 dice "sin las lineas del lanzador" (R5
    del revisor del paisaje del 10-nov-2026). RUN-031 decia "demasiado grande
    para un fichero", que no llego a publicarse: out= ya no tiene tope (R1, R3) }
  SN_REMOTERUN_OUT_SIN_PROGRAMA =
    '[RUN-031] The program did not run (see "error"), so nothing was written ' +
    'to out.';
  { La copia del servidor de la salida traida no se pudo leer: su motivo no
    sale, nombraria la casa del servidor (R4 del revisor del 10-nov-2026). Va
    con RUN-032: la salida se queda en el destino }
  SN_REMOTERUN_OUT_ILEGIBLE =
    '[RUN-033] The output brought from the target could not be read on the ' +
    'server, so nothing was written to out.';
  SN_REMOTERUN_OUT_SE_QUEDA =
    '[RUN-032] Its output stays on the target: output with this job reads it ' +
    'again (with a valid out=, into a file).';
  SR_REMOTERUN_NO_OUTPUT_FMT =
    '[RUN-018 NOT_FOUND] There is no output of job %s on the target: ' +
    'either it was already read (a finished output is deleted ' +
    'when read), or it ended before its remote-run returned (and you ' +
    'already had it in its answer), or that job does not belong to this ' +
    'project on that machine.';

  SR_REMOTERUN_PROJECT_DENIED_FMT =
    '[RUN-007 DENIED] The project "%s" is not in the list of projects ' +
    'this server allows to deploy to and run on a target ([Workspace.<name>] ' +
    'RemoteRunProjects: .dproj paths, or all). Allowed: %s. Only the ' +
    'operator extends that list, ' +
    'in the server''s settings.ini: it is what may run on a target, so no ' +
    'tool changes it - ask the operator.';

  { una entrada a secas con el nombre del proyecto (1.22.2: casaba con
    cualquier proyecto de ese nombre, de cualquier carpeta) }
  SR_REMOTERUN_ENTRADA_A_SECAS_FMT =
    '[RUN-022 DENIED] RemoteRunProjects names "%s" without a path, and a ' +
    'name does not say WHICH project: any project with that name, in any ' +
    'folder, would pass. The entries are .dproj paths: the operator writes ' +
    'this one, %s (with the server''s real drive letter), in ' +
    '[Workspace.<name>] RemoteRunProjects of the server''s settings.ini, or ' +
    'all for every project. Nothing was deployed or run.';

  { Lo que tools/list dice de quien lee y quien escribe: cuando un comando de git
    es de lectura, y lo que dos lecturas dejan fuera del workspace }
  SF_ACCESO_GIT_TAG = 'without name or message (then it lists)';
  SF_ACCESO_GIT_ACTION_LIST = 'with action=list';
  SF_ACCESO_GIT_CONFIG = 'without message (then it reads the value)';
  SF_ACCESO_API_REQUEST = 'with method GET, HEAD or OPTIONS and without out=';
  SF_ACCESO_REPORT_EFECTO = 'writes a report file on the server for the operator';
  SF_ACCESO_MESSAGES_EFECTO = 'command=read consumes (deletes) the message it delivers';

  { %0:s: SF_DESKTOP_VER o SF_DESKTOP_ACTUAR; %1:s: el host del perfil. Era una
    entrada por NOMBRE (McpDesktopNode) en una lista de rutas de proyectos: un
    permiso disfrazado de proyecto (V90, David: "depende que desktop") }
  SR_DESKTOP_HOST_DENIED_FMT =
    '[RUN-020 DENIED] This workspace may not %0:s the desktop of %1:s: that is a ' +
    'permission of its own, per host. The operator grants it in ' +
    '[Workspace.<name>] of the server''s settings.ini: DesktopAllowedHosts=<host> ' +
    'to see and act, DesktopViewHosts=<host> only to see (screenshot, status). ' +
    'McpDesktopNode in RemoteRunProjects no longer grants it. No tool changes ' +
    'those lists - ask the operator.';
  { ...y si a ese host SI llega PAServer (RemoteHosts): lo que se puede hacer alli
    (informes de Fable, 26-nov-2026). %s = el host }
  SF_DESKTOP_REMOTO_SI_FMT =
    ' This workspace may still reach %s through PAServer (RemoteHosts): ' +
    'delphi_build target=Deploy with this profile works, and so does ' +
    'delphi_paserver remote-run of the projects it may run.';
  SF_DESKTOP_VER = 'see';
  SF_DESKTOP_ACTUAR = 'act on';

  SR_PASERVER_RUN_DISABLED =
    '[PAS-003 DENIED] Remote execution is OFF on this server. The ' +
    'operator turns it on with [Workspace.<name>] AllowRemoteRun=1 in ' +
    'the settings.ini next to the executable (or the variable ' +
    'DELPHI_MCP_ALLOW_REMOTE_RUN=1) and restarts the server. Also, only ' +
    'the binary that project deployed is run, and only if the project is ' +
    'in [Workspace.<name>] RemoteRunProjects.';

  SR_PASERVER_RUN_NEEDS =
    '[PAS-004 INVALID_PARAM] remote-run needs "profile" (the PAServer profile) and ' +
    '"project" (the .dproj whose deployed program you want to run). The ' +
    'server derives the path on the target: ' +
    '<user>-<profile>/<Project>/<Project>. Nothing else on the remote ' +
    'machine is run.';

  SR_PASERVER_RUN_NOPROJ_FMT =
    '[PAS-005 NOT_FOUND] The project %s does not exist on this server.' +
    SF_RUTA_NO_EXISTE_SALIDA + ' remote-run runs what that .dproj has ' +
    'deployed (delphi_build target=Deploy).';

  SR_PASERVER_RUN_EXENAME =
    '[PAS-006 INVALID_PARAM] "exe" is optional and, if given, must be a file ' +
    'NAME of that project''s deploy folder (no "/", no "\", no ".." and no ' +
    'line break). ' +
    'By default the project binary is run.';
  { exe= con el prefijo de las ordenes del lanzador (Lsp.NombresDeTrabajo):
    un fichero desplegado "@kill" era la orden de matar (V196 de la 1.23.1). }
  SR_PASERVER_RUN_EXE_RESERVADO_FMT =
    '[RUN-024 DENIED] "exe" %s starts with "@", which is reserved for the ' +
    'launcher''s own orders on the target: it is never run as a program. ' +
    'Rename the file in the project and its deployment. Nothing was run.';
  { un argumento que un programa de un destino Windows no recibe: lo lee con
    ParamStr de Delphi, que no tiene escape para una comilla (System.GetParamStr),
    y llegaba con barras (revisor del paisaje de la 1.26, C); y se salta uno vacio,
    y los de detras se corrian uno (C7 del cierre). %d: cual, %s: el, %s: por que
    (SF_RUN_ARG_LLEVA_FMT o SF_RUN_ARG_VACIO: dice CUAL, como TEST-037; revisor
    del paisaje de la 1.27, B7) }
  SR_RUN_ARG_COMILLA_FMT =
    '[RUN-025 DENIED] Argument %d (%s) cannot reach a program on a Windows ' +
    'target - %s: it reads its command line by the rules of Delphi''s ParamStr, which ' +
    'skips an empty argument (the ones after it move up one), where a double ' +
    'quote only groups and a NUL character ends the line. Pass that value another ' +
    'way (a file the program reads) or without it. Nothing was run.';
  SF_RUN_ARG_LLEVA_FMT = 'it carries %s, a double quote or a NUL character';
  SF_RUN_ARG_VACIO = 'it is empty';
  { un argumento con un salto de linea (o un NUL): cada argumento viaja al
    destino en una linea del fichero de trabajo, y se cambiaba en silencio por un
    espacio (A4 de la 1.27). %d: cual, %s: el }
  SR_RUN_ARG_SALTO_FMT =
    '[RUN-026 DENIED] Argument %d (%s) carries a line break or a NUL character, ' +
    'which no argument can carry to the target: each one travels there on a ' +
    'line of its own. Pass that value another way (a file the program reads) or ' +
    'without it. Nothing was run.';
  { El paclient que tocaria esta donde la sesion escribe (revisor del paisaje
    de la 1.27: se decia "no hay paclient"). }
  SR_PACLIENT_DONDE_ESCRIBE_FMT =
    '[RUN-027 DENIED] The paclient this server would use (%s) is in a folder ' +
    'this session can write, so it is not run: it would run as this server. ' +
    'The operator points it outside the workspace roots.';
  { exe= que el proyecto no despliega en esa plataforma (1.22.2: valia
    cualquier fichero de la carpeta del destino) }
  SR_PASERVER_RUN_EXE_NO_DESPLEGADO_FMT =
    '[PAS-063 INVALID_PARAM] "exe" %s is not a file this project deploys on ' +
    '%s: exe runs the project binary or a file its .deployproj lists for ' +
    'that platform (%s). Nothing was run.';

  SR_REMOTERUN_NO_PACLIENT =
    '[RUN-008 INTERNAL] The RAD Studio this server uses ships no ' +
    'bin\paclient.exe: without it there is no transport to PAServer.';

  SR_REMOTERUN_NOPROJLIST =
    '[RUN-009 DENIED] This workspace does not declare ' +
    'RemoteRunProjects, so it cannot deploy or run ANYTHING on a target (it fails ' +
    'closed: what is not declared does not exist). The operator adds ' +
    'RemoteRunProjects=<path of a .dproj>;<another> to this workspace''s section in ' +
    'settings.ini.';

  SR_REMOTERUN_PUT_FMT =
    '[RUN-010 DENIED] Could not send the job to the target ' +
    '(paclient exit %d): %s. Is PAServer alive? Does the profile point ' +
    'to the right host?';
  SR_REMOTERUN_NO_RUNJOB_FMT =
    '[RUN-011 INTERNAL] The launcher node\%s is missing next to the ' +
    'server. PAServer only starts a binary without arguments: that ' +
    'launcher is what reads the job and runs the program (it ships in ' +
    'the release, node folder: McpRunJob for a Linux, McpRunJob.exe for ' +
    'a Windows).';
  { Un destino de un sistema para el que la distribucion no trae lanzador
    (macOS): le llegaba el ELF de Linux, porque su ejecutable tampoco lleva
    extension (medido con un perfil OSX64 de prueba, revisor del paisaje de la
    1.29.3). Lleva [el perfil, su plataforma] }
  SR_REMOTERUN_SIN_LANZADOR_FMT =
    '[RUN-037 DENIED] remote-run and kill start this server''s launcher on ' +
    'the target, and it is built for Linux and Windows only: profile %s is ' +
    'a %s target. Building and deploying for it are the IDE''s own ' +
    '(delphi_build target=Deploy) and do not need it; the program runs ' +
    'there by hand.';
  SN_REMOTERUN_ENV_WIN_FMT =
    '[RUN-012] Windows: the program runs in interactive session %s of ' +
    'the PAServer user, with a desktop';
  SN_REMOTERUN_ENV_WIN0 =
    '[RUN-013] Windows: PAServer runs as a SERVICE, in session 0, which ' +
    'has no desktop: a program with a window will not be seen or be ' +
    'operable. Start PAServer inside the user''s session (from their ' +
    'desktop)';
  { el caso normal, y no pide nada al agente: va en cada respuesta con entorno (en
    delphi_desktop, en cada gesto), y la frase entera salio 51 veces igual en hora y
    media (Hermes, 24-nov). Lo que el agente tiene que leer son los otros (1.29.4) }
  SN_REMOTERUN_ENV_INHERITED =
    '[RUN-014] inherited from PAServer';
  SN_REMOTERUN_ENV_ADDED_FMT =
    '[RUN-015] the target''s PAServer runs OUTSIDE the graphical session ' +
    '(a service): the script has filled in %s from the open session, so ' +
    'a program with a window starts anyway';
  SN_REMOTERUN_ENV_NONE =
    '[RUN-016] no graphical session on the target: neither DISPLAY nor ' +
    'WAYLAND_DISPLAY, and no X or Wayland socket of the PAServer user. A ' +
    'console program runs anyway; one with a window will die on startup ' +
    '(GTK, exit 134). An open session on the target with the SAME user ' +
    'that runs PAServer is needed';
  SN_REMOTERUN_TIMEOUT_FMT =
    '[RUN-019] Still running after %d s, not killed (a window stays up): "output" ' +
    'is what it wrote so far. With profile=%s project=%s job=%s: command=output ' +
    'reads more (once it ends, the rest and its exit code; then it is deleted from ' +
    'the target), command=kill stops this job only. To let it finish, raise ' +
    'timeoutms; a window is operated with delphi_desktop.';

  SN_REMOTERUN_NOTE =
    '[RUN-017] Run on the target by PAServer: only the NATIVE BINARY that ' +
    'project deployed, in its folder (its signature is checked, not its ' +
    'extension). exitCode and output come from the program.';

  SR_SHELL_META_FMT =
    '[SYS-003 DENIED] The argument contains "%s", a shell metacharacter ' +
    'that would break the command line. Remove it.';

  SR_PASERVER_SDK_PLATFORM_FMT =
    '[PAS-007 DENIED] get-sdk covers the %s platform today and ' +
    'profile "%s" is for %s. For other platforms (macOS needs a real Mac ' +
    'with PAServer) report it with delphi_report: that is the signal to ' +
    'build them.';

  SR_CFG_NEED_SDK_FMT =
    '[CFG-105 INVALID_PARAM] Missing "sdk": the SDK to pin for %s ' +
    '(registered: %s), or "none" to remove the pin. Nothing was written.';

  SR_CFG_NEED_PROFILE_FMT =
    '[CFG-106 INVALID_PARAM] Missing "profile": the PAServer profile to ' +
    'pin for %s (registered: %s), or "none" to remove the pin. Nothing ' +
    'was written.';

  { add-platform con sdk/profile es UN gesto: si una parte se rechaza, el
    .dproj vuelve como estaba (Mcp.Tools.Config). }
  SN_CONFIG_ADDPLATFORM_NADA =
    '[CFG-008] Nothing of it was kept: the platform has NOT been added EITHER ' +
    '(platform, SDK and profile go in a single step; fix it and repeat ' +
    'the whole thing).';
  SR_CONFIG_SDK_NOEXISTE_FMT =
    '[CFG-009 NOT_FOUND] There is no SDK called "%s". Registered for %s: ' +
    '%s. They are brought in with delphi_paserver command=get-sdk (one ' +
    'per target machine, each in its own folder).';

  SN_CONFIG_SDK_PUESTO_FMT =
    '[CFG-010] The project will compile %s with SDK %s (before: %s). It ' +
    'is the PlatformSDK property, the same one the IDE sets in Project ' +
    'Options, so it applies to delphi_build and to compiling from the ' +
    'IDE. Prior copy of the .dproj in __delphi-patch.';

  SN_CONFIG_SDK_QUITADO_FMT =
    '[CFG-011] The project no longer pins an SDK for %s (before: %s): it ' +
    'will go back to using the one the SDK Manager has as default for ' +
    'that platform. Registered: %s.';

  SR_BUILD_SDK_NOEXISTE_FMT =
    '[BUILD-020 NOT_FOUND] I have no SDK called "%s". Registered for this ' +
    'platform: %s. They are brought in with delphi_paserver ' +
    'command=get-sdk (one per target machine, each in its own folder).';

  SR_BUILD_SDK_VARIOS_FMT =
    '[BUILD-021 INVALID_PARAM] There are SEVERAL SDKs for %s and nobody says ' +
    'which one to use: %s. I do not choose - linking against the wrong ' +
    'sysroot gives a binary that dies on the target with "GLIBC_2.xx not ' +
    'found". Pass sdk=<name> in this call, or pin it in the project ' +
    '(PlatformSDK) so you never have to repeat it.';

  SN_BUILD_SDK_PROYECTO_FMT =
    '[BUILD-022] The SDK is set by the project (PlatformSDK=%s); I have ' +
    'not touched it.';

  SN_BUILD_SDK_DEFAULT_FMT =
    '[BUILD-023] I compiled with %s, which is the default SDK for this ' +
    'platform in the IDE SDK Manager. There is more than one (%s): for ' +
    'another, pass sdk=<name> or pin it in the project (PlatformSDK) and ' +
    'you will not have to repeat it.';

  SN_BUILD_SDK_ELEGIDO_FMT =
    '[BUILD-024] I compiled with %s. There is more than one registered ' +
    '(%s): if this is not the one you wanted, pass sdk=<name> or pin it ' +
    'in the project.';

  SN_BUILD_SDK_MEZCLA_FMT =
    '[BUILD-025] WARNING: SDK %s points to a sysroot with TWO distros ' +
    'inside (%s): it has the Debian/Ubuntu tree and the Red Hat/Fedora ' +
    'tree at once, with two libc.so.6 and two gcc trees, and the paths ' +
    'of both go to the linker. What comes out of here compiles, but ' +
    'against a mix nobody chose. Fetch the SDK again with ' +
    'delphi_paserver command=get-sdk (now each machine goes to its own ' +
    'folder).';

  SP_PASERVER_SDK =
    'get-sdk, optional: NAME of the SDK folder to write. Default: target ' +
    'distro, from its /etc/os-release (e.g. fedora44). reseat-sdk: SDK ' +
    'whose IDE seat is rewritten (none = all). remove-sdk: SDK to ' +
    'remove, by name (command=profiles lists them).';

  SP_PASERVER_ACTIVE =
    'get-sdk, optional: "yes" makes it the platform''s ACTIVE SDK (for ' +
    'projects declaring none). Default: untouched; what a project builds ' +
    'with belongs to the project (delphi_config set-sdk) or to you.';

  SR_PASERVER_ACTIVE_NO_ES_SINO_FMT =
    '[PAS-073 INVALID_PARAM] active="%s" is not a yes or a no: it takes yes/no ' +
    '(also true/false, 1/0, on/off), or nothing to leave the active SDK as it is. ' +
    'Nothing was done.';

  SR_PASERVER_SDK_NOFILE_FMT =
    '[PAS-008 NOT_FOUND] I have no SDK called "%s" (delphi_paserver ' +
    'command=profiles lists them). They are brought in with ' +
    'command=get-sdk.';

  { B del bloque de la 1.18.4 (14-oct-2026): remove-sdk quitaba el asiento de
    CUALQUIER SDK por su nombre, tambien los de Android que pone GetIt;
    reseat-sdk ya los saltaba. Solo los de PAServer son cosa de esta tool. }
  SR_PASERVER_SDK_NO_ES_NUESTRO_FMT =
    '[PAS-059 DENIED] "%s" is a %s SDK, not a PAServer one: this tool only ' +
    'removes the %s SDKs that get-sdk brings. The IDE (GetIt, the SDK ' +
    'Manager) owns the others. Nothing was done.';

  { reseat-sdk registraba como sysroot lo que dijera el .sdk, estuviera
    donde estuviera; solo bajo la carpeta de SDKs del IDE. %s = SDK, %s = ruta }
  SN_PASERVER_SDK_RESEAT_FUERA_FMT =
    '[PAS-060] %s not seated: its sysroot (%s) is not under the IDE''s SDK ' +
    'folder, and this tool only registers what lives there.';

  { la ficha del sysroot que no se pudo rehacer al final: se tragaba, y la
    siguiente llamada se quedaba sin la guarda de distro; desde V10 la ficha
    se pone antes de bajar (PAS-069 si no se puede), asi que aqui solo se
    pierden la glibc y el gcc de este pull }
  SN_PASERVER_SDK_FICHA_NO_ESCRITA_FMT =
    '[PAS-061] The SDK record (mcp-sdk.json) could not be updated (%s): it ' +
    'still names the distro of this folder, but not the glibc and gcc of ' +
    'this pull.';

  { un get-sdk que falla a medias deja lo bajado (gigas) donde nadie lo ve }
  SN_PASERVER_SDK_RESTOS_FMT =
    '[PAS-062] What was pulled before failing stays on disk at %s (no .sdk ' +
    'was written): delete that folder yourself if you will not retry.';

  SN_PASERVER_SDK_REMOVED =
    '[PAS-009] Taken out of the way: its .sdk file and its SDK Manager ' +
    'seat (the IDE stops listing it on its next start). The SYSROOT ' +
    'stays ON DISK and it is gigabytes: the path is in ' +
    '"sysrootLeftBehind" and you delete it whenever you want. Deleting ' +
    'folders like that is not a job for a tool.';

  SN_PASERVER_SDK_RESEAT =
    '[PAS-010] SDK Manager seats rewritten from the SDKs already on disk ' +
    '- no network and nothing downloaded again. The IDE reads that list ' +
    'at STARTUP, so it will see them on its next start. If you still do ' +
    'not see them, the server that wrote the seat was not the one you ' +
    'started: relaunch it from your session and repeat.';

  SR_PASERVER_SDK_OTRA_FMT =
    '[PAS-011 DENIED] The SDK "%s" already exists and is for %s; this ' +
    'profile is for %s. I do NOT overlay it: two distros in the same ' +
    'folder leave two libc and two gcc trees, and the linker ends up ' +
    'mixing them without warning. Run get-sdk without "sdk" (it will be ' +
    'called %s) or give me another name.';

  { V10 (24-oct-2026): un SDK que no trajo get-sdk -su carpeta sin ficha, o
    su .sdk o su asiento del SDK Manager- se pisaba con lo que se bajara, y
    una ficha sin distro dejaba bajar encima. %s = SDK, %s = distro }
  SR_PASERVER_SDK_AJENO_FMT =
    '[PAS-064 DENIED] The SDK "%s" already exists and nothing says it is ' +
    'from %s: its folder has no record of the distro get-sdk pulled into ' +
    'it (mcp-sdk.json), so it was made by the IDE, by hand or by an older ' +
    'get-sdk. I do NOT pull on top of it nor overwrite its .sdk or its SDK ' +
    'Manager seat. Give me another name in "sdk".';

  { el nombre de un SDK NUEVO, solo letras y cifras: el formador quitaba en
    silencio lo demas ("Ubuntu_24.04" salia "ubuntu2404") y el build lo buscaba
    como lo escribio el agente (F1-12 de la 1.29). %s = el dado, %s = el que
    seria }
  SR_PASERVER_SDK_NOMBRE_FMT =
    '[PAS-076 INVALID_PARAM] sdk="%s": the name of a NEW SDK takes only ' +
    'letters and digits, as its folder and its .sdk are named. Nothing was ' +
    'created. Pass it as "%s", or another name of letters and digits.';

  { sin la distro del destino no hay carpeta propia: con el os-release sin
    leer se caia al nombre del perfil, se bajaba encima de lo que hubiera y
    la ficha quedaba con la distro vacia (V10). %s = perfil }
  SR_PASERVER_SDK_SIN_DISTRO_FMT =
    '[PAS-065 DENIED] I could not read /etc/os-release from the target of ' +
    'profile "%s", so I do not know which distro it is: every SDK goes to ' +
    'a folder of its own distro, and without it I cannot keep this one ' +
    'apart from another. Nothing was created. Check that the target has ' +
    'that file and its PAServer can read it, then repeat.';

  { la ficha se escribe ANTES de bajar nada: sin ella los restos de un pull
    a medias no dirian de que distro son (V10). %s = carpeta, %s = motivo }
  SR_PASERVER_SDK_SIN_FICHA_FMT =
    '[PAS-069 INTERNAL] The SDK record (mcp-sdk.json) could not be written ' +
    'in %s (%s): without it nothing would say which distro that folder ' +
    'holds, so nothing was pulled.';

  { reseat-sdk solo asienta lo que trajo get-sdk: el asiento de un SDK del
    IDE es suyo y se reescribia con lo nuestro (V10). %s = el .sdk }
  SN_PASERVER_SDK_RESEAT_AJENO_FMT =
    '[PAS-066] %s not seated: its sysroot has no record of a get-sdk ' +
    '(mcp-sdk.json), so it is the IDE''s or older, and its seat belongs to ' +
    'the SDK Manager.';

  SN_PASERVER_SDK_GENERIC_FMT =
    '[PAS-012] This sysroot has glibc %s. The rule to have ONE SINGLE ' +
    'SDK that works for all your Linux machines: ALWAYS compile with the ' +
    'OLDEST glibc in your fleet - a binary linked against an old glibc ' +
    'runs on the new ones, and the other way round it dies with ' +
    '"GLIBC_2.xx not found". delphi_paserver command=profiles lists the ' +
    'glibc of each SDK you have.';

  SN_PASERVER_SDK_MEZCLA_FMT =
    '[PAS-013] WARNING: %s has two distros INSIDE (the Debian/Ubuntu ' +
    'tree and the Red Hat/Fedora tree at once), so it carries two ' +
    'libc.so.6 and two gcc trees, and the paths of both go to the ' +
    'linker. It dates from when get-sdk dumped every target into a ' +
    'single folder. Download them again (now each one goes to its own) ' +
    'and delete this one by hand when you no longer need it.';

  SN_PASERVER_SDK_OK =
    '[PAS-014] SDK provisioned: the target libraries now live on this ' +
    'server, in a folder OF THEIR OWN, and the SDK is registered for ' +
    'msbuild and in the IDE SDK Manager - the same model RAD Studio uses ' +
    'for the Android SDKs: one folder per SDK, and the project says ' +
    'which one it builds with (delphi_build sdk=<name>, or the project''s ' +
    'own PlatformSDK). Note: C++ headers are NOT pulled (this server ' +
    'links Delphi); re-run get-sdk after OS/toolchain upgrades on the ' +
    'target.';

  SR_PASERVER_NAME_FMT =
    '[PAS-015 INVALID_PARAM] "%s" is not valid as a profile name. Use letters, ' +
    'digits, "_", "-" or "." (max 64, not starting with "-", no "." first or ' +
    'last): the name becomes a file <name>.profile on the server.';

  SR_PASERVER_HOST_FMT =
    '[PAS-016 INVALID_PARAM] "%s" is not valid as a host. Use a hostname or an ' +
    'IP (letters, digits, ".", "-" and ":" for IPv6), without spaces or ' +
    'quotes.';

  SR_PASERVER_PORT_FMT =
    '[PAS-017 INVALID_PARAM] "%s" is not a valid port (1-65535). PAServer ' +
    'listens on ' + PUERTO_DE_PASERVER + ' by default.';

  SR_PASERVER_PLATFORM_FMT =
    '[PAS-018 INVALID_PARAM] "%s" is not a paclient platform. Valid: %s.';

  { %s = el caracter que no llega (CaracterQueNoLlega: U+0022), como TEST-037;
    la contrasena no se repite (revisor del paisaje de la 1.27, B7) }
  SR_PASERVER_PASSWORD_FMT =
    '[PAS-019 INVALID_PARAM] The password contains %s, a double quote or a ' +
    'control character, which would break the paclient command line. Set a ' +
    'password without it on the PAServer and call again.';

  SR_PASERVER_NO_PACLIENT =
    '[PAS-020 INTERNAL] The RAD Studio this server uses ships no ' +
    'bin\paclient.exe, which is needed to manage PAServer profiles.';

  SR_PASERVER_NEED_FMT =
    '[PAS-021 INVALID_PARAM] add-profile needs "%s". Parameters: profile (its ' +
    'name), host (IP or hostname of the PAServer), password (the ' +
    'PAServer one); optional port (default ' + PUERTO_DE_PASERVER + ') and platform (default ' +
    'Linux64).';

  SR_PASERVER_NO_PROFILE_FMT =
    '[PAS-022 NOT_FOUND] The profile "%s" does not exist. List the ' +
    'registered ones with command=profiles, or create one with ' +
    'command=add-profile (profile, host, password; optional port and ' +
    'platform). To know only whether there IS A ROUTE to your PAServer, ' +
    'call test-connection with host and port WITHOUT profile (TCP probe, no ' +
    'credentials).';

  SR_PASERVER_NEED_NAME =
    '[PAS-049 INVALID_PARAM] Missing "profile": the PAServer profile ' +
    '(command=profiles lists them).';

  SR_PASERVER_NEED_SDK =
    '[PAS-050 INVALID_PARAM] Missing "sdk": the name of the SDK (its ' +
    '.sdk file, e.g. fedora44).';

  SN_PASERVER_PROFILE_OK =
    '[PAS-023] Profile stored with the password encrypted inside, and ' +
    'REGISTERED in the IDE too (its Connection Profile Manager reads the ' +
    'registry, not the .profile folder - measured 2026-09-19). Verify ' +
    'the link with command=test-connection, then delphi_build with this ' +
    'platform builds against the target PAServer.';
  SR_PASERVER_PROFILE_EXISTS_FMT =
    '[PAS-024 DENIED] A profile "%s" already exists (it points to %s). A ' +
    'credential is not overwritten silently: use it as it is ' +
    '(test-connection profile=%0:s) or remove it first with ' +
    'command=remove-profile.';
  SN_PASERVER_DUP_HOST_FMT =
    '[PAS-025] NOTE: the profile "%s" already points to that same host ' +
    'and port - consider reusing it instead of duplicating profiles.';

  SN_PASERVER_CONNECTED =
    '[PAS-026] PAServer alive and credentials accepted. delphi_build can ' +
    'now target this platform through the profile.';

  SN_PASERVER_TCP_OK =
    '[PAS-027] TCP route open: this server reaches that host:port. This ' +
    'only proves the route - the full PAServer handshake with ' +
    'credentials is test-connection with a profile (add-profile ' +
    'first). It ran because the workspace''s RemoteHosts allows this host: ' +
    'localhost has no exception.';

  SN_PASERVER_TCP_FAIL =
    '[PAS-028] No TCP route from this server to that host:port. Check, ' +
    'in order: the PAServer is running and listening there; if the ' +
    'target is a container or behind NAT, the port is ' +
    'published/forwarded on the reachable host (and then use THAT host ' +
    'ip here); firewalls on both sides allow the port.';

  { test-connection con un perfil que NO conecto, cuando la sonda de la ruta
    (la de test-connection sin perfil) llega al host y puerto del perfil: lo
    que fallo no es la red. Decia connected:false y la salida de paclient,
    sin codigo ni consejo (Hermes, 5-nov-2026, con el Zorin apagado: ese caso
    es PAS-028). %s: el host; %d: el puerto }
  SN_PASERVER_PERFIL_RUTA_OK_FMT =
    '[PAS-072] The route is there: %s:%d answers on TCP, so what refused ' +
    'is the PAServer itself or this profile, not the network - ' +
    'paclientOutput carries paclient''s own error.';

  // ---------------------------------------------------------------------
  // delphi_adb (Android devices hanging off THIS server's machine/network)
  // ---------------------------------------------------------------------
  SR_FETCHTARGET_BADPATH =
    '[FETCH-001 INVALID_PARAM] The file to fetch is named RELATIVE to the ' +
    'folder the project deployed (e.g. "capture.png"). No absolute paths, ' +
    'no "..", and only what a deployed file name takes (no ",", ";", ' +
    'double quote, "%", "*" or "?"): paclient splits its fields at "," and ";".';
  SR_FETCHTARGET_FAIL_FMT =
    '[FETCH-004 DENIED] Could not fetch the file from the target ' +
    '(paclient %d): %s';
  SR_FETCHTARGET_NOFILE_FMT =
    '[FETCH-005 NOT_FOUND] The target did not leave "%s" where expected: ' +
    'did the program that writes it run?';

  SD_ADBLINUX =
    'Desktop of the machine behind a PAServer profile (Linux or Windows ' +
    'target, or this server if PAServer runs in its user session), like ' +
    'adb for Android: SEE and ACT. The server deploys and updates the ' +
    'node doing the work (leave "project" empty). FLOW: ' +
    'command=screenshot (window= for one app; else the whole desktop); ' +
    'measure the pixel on that image; tap that x,y with its frame: the ' +
    'answer shows that window again - the node handles the screen ' +
    'scale. Every capture lists "windows" (title, rectangle in desktop ' +
    'pixels; Linux: only X11/Xwayland ones, every FMX app). A gesture also ' +
    'answers screenChanged, its screen before vs about 1 s after when ' +
    'measured: what the app does later (a save, a query) is not in it yet - ' +
    'screenshot again, never repeat blind a gesture that saves or sends ' +
    '(false: identical captures; else changedPixels and changedBox x,y,w,h, ' +
    'which region= takes; absent: not measured). Requires an ' +
    'open, unlocked graphical session of the user PAServer runs as; ' +
    'command=status says what to ask the operator for.';
  SP_ADBLINUX_COMMAND =
    'screenshot (default: whole desktop, PNG) | tap (press at x,y ' +
    'measured on that screenshot) | double-tap (double click there) | ' +
    'drag (press at x,y, move to tox,toy, release. On a title bar: moves ' +
    'the window. Resize: press 3 px past its right/bottom edge in ' +
    '"windows" (corner x+w+3, y+h+3); inside, the app gets the press) | ' +
    'scroll (wheel at x,y) | hover (pointer to x,y, no press; 1:1 crop ' +
    'around it: tooltips, where a tap would land) | type (write "text"; ' +
    'with x,y it presses there first in one trip (tap + type is two). ' +
    'Keys SENT, focus not checked: read the screenshot each answer ' +
    'brings) | key (one key by its NAME) | raise ("window" to the front, ' +
    'focused: when another covers it, or before typing into it) | ' +
    'overview (what is open - Linux: desktop overview shows every ' +
    'window; Windows: fresh capture, windows list) | status (reachable ' +
    'or not; if not, what to ask for)';
  SP_ADBLINUX_PROFILE =
    'Target machine''s PAServer profile (delphi_paserver command=profiles ' +
    'lists them). Desktop of THAT machine, never yours.';
  SP_ADBLINUX_PROJECT =
    'OPTIONAL, leave empty: the bundled node. A .dproj path only to ' +
    'develop the node (deployed with delphi_build target=Deploy).';
  SP_ADBLINUX_X =
    'every gesture: horizontal pixel measured on this tool''s screenshot ' +
    '(pass its frame too)';
  SP_ADBLINUX_Y =
    'vertical pixel, measured as x';
  SP_DESKTOP_TOX =
    'drag: horizontal release pixel, same screenshot (and frame) as x';
  SP_DESKTOP_TOY =
    'drag: vertical release pixel, as tox';
  { D23 de la 1.29.4: tap clicks=2 tres veces para un doble clic; la negativa decia
    "goes with: scroll" (verdad) y en las tres el gesto siguiente no fue double-tap }
  SP_DESKTOP_CLICKS =
    'scroll: >0 down, <0 up (double click: command=double-tap)';
  { los modificadores de delphi_desktop key, UNA vez: su texto, su negativa y
    el codigo, que los parte por ', ' (WHEN SEEN de F1 de la 1.29) }
  MODIFICADORES = 'ctrl, shift, alt, super';
  SP_ADBLINUX_MODIFIERS =
    'key OPTIONAL: keys held, comma separated - ' + MODIFICADORES +
    ' (Ctrl+K: code=k modifiers=ctrl; Alt+F4: code=f4 modifiers=alt).';
  SR_ADBLINUX_MODIFIERS_BAD_FMT =
    '[DESK-001 INVALID_PARAM] modifiers does not know "%s": the valid ones are ' +
    MODIFICADORES + ' (comma-separated).';
  { Las teclas por su NOMBRE, las que pulsa el nodo, UNA vez: en Windows las
    suyas (Mld.Win.TeclaPorNombre) y en Linux el simbolo XKB del mapa de teclado
    del escritorio (Mld.Teclado.CodigoDe, DK de la 1.29.4). Estaban a mano en el
    parametro y en DESK-010, y ninguno decia las cifras, que el nodo de Windows
    pulsa (F1-10 de la 1.29); en Linux una cifra es un codigo evdev. LspTests.Teclas
    mira que el nodo de Windows sepa cada una (pageup/pagedown/insert, 30-nov-2026) }
  TECLAS_POR_NOMBRE =
    'escape, enter, tab, space, backspace, delete, insert, home, end, pageup, ' +
    'pagedown, up, down, left, right, super, alt, ctrl, shift, f1..f12, a..z';
  TECLAS_DE_WINDOWS = TECLAS_POR_NOMBRE + ' or 0..9';
  SP_ADBLINUX_CODE =
    'key: key NAME - ' + TECLAS_POR_NOMBRE +
    ' (Windows also 0..9; Linux also other XKB names of the desktop''s ' +
    'keyboard). Linux: also an evdev key code (NOT an X11 keycode); ' +
    'there a number is always a code: Escape 1, Tab 15, Enter 28.';
  SP_ADBLINUX_TEXT =
    'type: text to write. Windows: Unicode. Linux: key by key, target''s ' +
    'keyboard layout; a character it cannot compose (emoji) is refused ' +
    'by name. Line break: Enter, once.';
  SR_ADBLINUX_NEEDTEXT =
    '[DESK-002 INVALID_PARAM] type needs "text". If you also pass x and y, it ' +
    'presses there before writing: that is the real gesture, "write this ' +
    'here", and it starts up only once.';
  SR_DESKTOP_TYPE_NUL =
    '[DESK-027 INVALID_PARAM] This text has a NUL character (U+0000), and that does ' +
    'not travel to the target. Send the text without it. Nothing was typed.';
  { el tope de un type (F4 de la 1.30.1): lo que el nodo de Linux teclea dentro del
    tope de remote-run. %d = los caracteres pedidos; %d = el tope; %d = los que teclea
    por segundo (de NODO_MS_POR_TECLA) }
  SR_DESKTOP_TYPE_LARGO_FMT =
    '[DESK-038 INVALID_PARAM] This text has %d characters and one type takes at most ' +
    '%d (a Linux desktop types about %d a second). Send it in pieces, one type each, ' +
    'in order. Nothing was typed.';
  SR_ADBLINUX_NONODE =
    '[DESK-021 INVALID_PARAM] delphi_desktop: neither "project" nor a ' +
    'bundled node for that system. Either the operator leaves the node ' +
    'next to the server (node\McpDesktopNode for a Linux, ' +
    'node\McpDesktopNode.exe for a Windows: the distribution ships both, ' +
    'and then it is deployed and updated by itself), or pass project= ' +
    'with the .dproj of the node deployed via delphi_build target=Deploy.';
  { UNA descripcion para el "out" de toda la familia de capturas, porque es
    UNA regla (CaptureTarget, Lsp.Capturas). Va aqui arriba porque una constante
    se declara antes de su primer uso. }
  SP_CAPTURE_OUT_RULE =
    ' to a FOLDER (existing, or ending in \ - the server names the file) ' +
    'or a FILE with the capture''s real extension; on THIS server, ' +
    'jailed. The image also comes in the answer unless inline=false.';
  SP_ADBLINUX_OUT =
    'save the capture (screenshot, gestures, overview, raise)' + SP_CAPTURE_OUT_RULE;
  { tambien en los gestos (1.29.4): la imagen que vuelve de un gesto, recortada; el
    23,8 % de los gestos con imagen iban seguidos de un screenshot, casi siempre con
    region, para leer un detalle (revision de mensajes del 23-nov). Y como pulsar en el
    recorte, con su frame: la suma a mano (origen + x) fallaba con un recorte mas ancho
    que maxwidth, que viaja escalado, como la de DESK-009 (24-nov) }
  SP_ADBLINUX_REGION =
    'screenshot and every gesture OPTIONAL: "x,y,w,h" in desktop pixels ' +
    '(with frame, of that image); that piece only, full resolution (to ' +
    'read small dialogs). On a gesture (hover too, instead of its ' +
    'pointer crop): crops only the returned capture; the gesture acts at ' +
    'x,y. Leave it out when the frame is of a window or a region: that part ' +
    'comes back anyway. Press on the crop: x,y measured on it + its frame. Not with ' +
    'window: for part of a window, region = its "windows" origin + ' +
    'offset (desktop pixels, no frame). When in doubt (dialogs may open ' +
    'elsewhere), capture the whole desktop.';
  // Lsp.InlineImages: la entrega de una captura, la misma en toda tool que capture.
  // tambien la de un gesto (8.6 de la 1.18.0, Hermes: no sabia que tap la traia)
  // UNA regla y la cabeza de cada tool, que nombra SOLO sus capturas (V47 de la
  // 1.23: la comun nombraba pantalla, gesto y preview en las tres; el tap de
  // delphi_adb no captura y delphi_designer solo dibuja en preview)
  SP_CAPTURE_INLINE_RULE =
    ' comes IN this answer, scaled to maxwidth; no file kept. false = ' +
    'one-use download link (no vision, or to get the bytes); none over ' +
    'stdio: use out=.';
  SP_ADBLINUX_INLINE =
    'Default true: every capture (gestures too)' + SP_CAPTURE_INLINE_RULE;

  { C1 de la 1.29.4: decia "Divide what you measure on it by the answer's inlineScale" a
    las tools con gestos, y CAPT-003, en cada imagen, "never divide or add yourself"; el
    23-nov Hermes leyo la descripcion a las 14:14 y desde las 14:18 mando gestos sin frame
    con coordenadas a mano (69 de 277). La division queda solo en la preview, sin gestos }
  SP_CAPTURE_MAXWIDTH_RULE =
    'Inline only: max image width (0 = 1280); wider captures scaled ' +
    'down, narrower never enlarged';
  SP_ADBLINUX_MAXWIDTH =
    SP_CAPTURE_MAXWIDTH_RULE +
    '. x,y and region measured on it go with its frame: the server ' +
    'converts, never divide yourself.';

  { ...y lo de delphi_desktop sin maxwidth: la superficie es lo que cuesta (1.40) }
  SP_DESKTOP_MAXWIDTH = SP_ADBLINUX_MAXWIDTH +
    ' 0 also keeps a tall one within 1024x768 pixels of area; on a gesture ' +
    'measured on a window or a region, the size of that image.';

  { como pulsar lo dice CAPT-003, que va con toda imagen en linea (frameNote): aqui
    se repetia en cada captura (1.29.4, revision de mensajes del 23-nov) }
  SN_CAPTURE_INLINE_NOTE_FMT =
    '[CAPT-001] The image is IN this answer (scale %s).';

  { La cola de la nota de una imagen en linea, la MISMA para toda tool que
    captura (desktop, adb, preview): lo que pasa con el fichero depende de
    quien lo nombro. Era una frase para los dos casos, y con out= decia "Its
    temp file was consumed" de un fichero que se quedaba: Hermes lo leyo
    como "perdiste la imagen" y la volvio a pedir por fetch y curl (informe
    20261016-234036, Flash por Telegram). }
  SN_CAPTURE_TEMPORAL_CONSUMIDO =
    '[CAPT-016] It is already yours: nothing to fetch (what was consumed ' +
    'is only the server''s temporary file).';

  SN_CAPTURE_OUT_SE_QUEDA =
    '[CAPT-017] It is the same capture as your out= file ("screenshot"), ' +
    'which stays yours.';

  SR_BORRADO_DENEGADO_FMT =
    '[GUARD-017 DENIED] NOT DELETING "%s": %s. The tree deleter only ' +
    'deletes inside a disposable folder of the server (temporaries, ' +
    'trash) or a temporary download of its own, and never a workspace ' +
    'root, the vault, the server folder or a system folder, nor anything ' +
    'that contains them.';

  SR_MUDANZA_PROTEGIDA_FMT =
    '[MOVE-001 DENIED] "%s" is not moved or deleted as a whole: it is or ' +
    'contains %s, which this workspace cannot write. Moving a folder or ' +
    'sending it to the trash takes EVERYTHING inside it. Move or delete ' +
    'separately what is inside that IS yours.';

  { El reves de MOVE-001: el DESTINO de una carpeta que se mueve o se copia
    contendria un lugar protegido (una entrada de ReadOnlyPaths que nombra
    lo que llegaria). 1.18.2, 2r. }
  SR_MUDANZA_DESTINO_PROTEGIDO_FMT =
    '[MOVE-020 DENIED] "%s" cannot be the destination: it is or would ' +
    'contain %s, which this workspace cannot write. What is moved or ' +
    'copied there lands in that place whole - a folder with EVERYTHING ' +
    'inside it. Nothing was changed: ' +
    'choose another destination, or move separately what would not land ' +
    'on it.';

  SN_LUGAR_PROTEGIDO =
    '[MOVE-008] a protected place (a workspace root, a reference ' +
    'project, a read-only folder or a system folder)';

  SR_MUDANZA_OTRA_UNIDAD_FMT =
    '[MOVE-002 DENIED] "%s" and "%s" are on different drives, and a ' +
    'move is a RENAME on its own drive: whole or nothing. Across drives it ' +
    'would have to copy and delete file by file, which is left half-done ' +
    'if something fails, and crosses the links. To take it there: ' +
    'delphi_move copy=true and then delphi_delete of the source.';

  { ...y lo que es un VAULT (de las tools vault_*, de cualquier workspace):
    se copiaba el de OTRO workspace (octava revision). }
  SN_COPY_LINKS_NOT_FOLLOWED_FMT =
    '  [FILE-032] %d item(s) NOT copied: links (a junction, a symlink, a ' +
    'hard link) that lead to something ' +
    'this workspace cannot read (outside its roots, its ReadOnlyRoots and ' +
    'the library zone), or a knowledge vault (it belongs to the vault_* ' +
    'tools): %s. The rest has been ' +
    'copied. If that content is needed, the operator declares it in ' +
    'ReadOnlyRoots.';

  SN_CAPTURE_OUT_TEMP_HINT =
    '[CAPT-002] A capture does not need out: leave it out and the image ' +
    'arrives in the same answer, with no file to collect or pile up. ' +
    'out= is only for saving it in a folder of YOURS in the project.';

  { de delphi_desktop y de delphi_adb: decia "tap", y en las dos vale para todo gesto
    con x,y (revisor del paisaje de la 1.30); y para region desde la 1.33 (David,
    9-dic-2026: recortar lo visto en una imagen reducida obligaba a dividir) }
  SP_CAPTURE_FRAME =
    'any gesture with x,y, and region: "frame" of the screenshot you ' +
    'measured on, verbatim; x,y and region are then pixels of THAT ' +
    'image; the server converts (scale, crop origin). Omitted: x,y in ' +
    'pixels of the whole desktop or device display (region: as region ' +
    'says).';
  { ...y lo que solo hace delphi_desktop: el gesto devuelve lo que el agente miraba (1.40) }
  SP_DESKTOP_FRAME = SP_CAPTURE_FRAME +
    ' Measured on a window or region (key, type: pass it too): the gesture ' +
    'answers with that same part again, no other screenshot needed; if ' +
    'something changed outside it, with the whole desktop. key, or type with no ' +
    'x,y, without it: the window with the focus.';

  SN_CAPTURE_FRAME_NOTE =
    '[CAPT-003] To act on this image: x,y measured ON it + frame=<the frame ' +
    'above>, verbatim. The server converts; never divide or add yourself.';

  SR_CAPTURE_FRAME_BAD_FMT =
    '[CAPT-004 INVALID_PARAM] frame "%s" does not have the shape of the ' +
    'captures (<width>x<height>@<width>x<height>+<x>+<y>, on delphi_desktop ' +
    'with /<width>x<height> of the whole desktop behind it). Copy it ' +
    'EXACTLY from the answer of the capture you measured on; nothing was ' +
    'sent.';

  SR_CAPTURE_FRAME_OUT_FMT =
    '[CAPT-005 INVALID_PARAM] (%s,%s) falls outside the image of that frame ' +
    '(%dx%d). Measure on the image that frame came with, or ask for ' +
    'another capture; nothing was sent.';

  { una region que no cabe en la imagen de su frame (FrameRegion, 1.33): con frame, la
    region se mide en ESA imagen, como x,y }
  SR_CAPTURE_FRAME_REGION_OUT_FMT =
    '[CAPT-018 INVALID_PARAM] region %s does not fit in the image of that frame ' +
    '(%dx%d): with frame, region is measured on THAT image, like x,y. Measure it ' +
    'there, or leave frame out; nothing was sent.';
  { frame sin nada que convertir en una orden sin x,y (FrameSinRegion, D8 de los
    revisores de la 1.33): se ignoraba sin decirlo }
  SR_CAPTURE_FRAME_SIN_REGION =
    '[CAPT-019 INVALID_PARAM] frame converts what was measured on its image, and ' +
    'this command takes no x,y: it goes with region. Pass the region you measured ' +
    'on that image, or leave frame out; nothing was sent.';

  { El camino de un drag (Lsp.InlineImages.CaminoDelArrastre), para delphi_desktop y
    delphi_adb: sus topes, UNA vez, que los dicen sus textos y los mira el codigo }
  ARRASTRE_ESPERA_MAX = '5000';
  ARRASTRE_PUNTOS_MAX = '10';
  SR_CAPTURE_VIA_FMT =
    '[CAPT-020 INVALID_PARAM] via must be "x,y;x,y": the points the drag passes ' +
    'through, in order, at most %s, measured on the same image as x,y. Nothing was sent.';
  SR_CAPTURE_HOLDMS_FMT =
    '[CAPT-021 INVALID_PARAM] holdms must be a whole number of milliseconds, 0 to %s. ' +
    'Nothing was sent.';
  SP_ARRASTRE_VIA =
    'drag optional: points to pass through without releasing, in order: "x,y;x,y" ' +
    '(at most ' + ARRASTRE_PUNTOS_MAX + '), same screenshot (and frame) as x.';
  SP_ARRASTRE_HOLDMS =
    'drag optional: ms still after pressing, before moving (at most ' + ARRASTRE_ESPERA_MAX + '). ';
  SP_ADB_HOLDMS =
    SP_ARRASTRE_HOLDMS + '600 = a long press first, which many apps need to start a drag. Default 0.';
  SP_DESKTOP_HOLDMS =
    SP_ARRASTRE_HOLDMS + 'Default 150.';

  SP_ADBLINUX_WINDOW =
    'screenshot OPTIONAL: part of a window title; crops to the first ' +
    '"windows" entry whose title contains it (case-insensitive); the ' +
    'whole list still comes (dialogs outside the crop show there). ' +
    'Native Wayland windows have no rectangle: use region. Not with ' +
    'region. raise REQUIRED: title part of the window to bring to the ' +
    'front, same matching.';
  SR_ADBLINUX_REGION_OR_WINDOW =
    '[DESK-003 INVALID_PARAM] region and window do not combine: either a ' +
    'rectangle or a window.';
  SR_ADBLINUX_CROP_ONLY_SHOT =
    '[DESK-004 INVALID_PARAM] region goes with command=screenshot and the ' +
    'gestures (it crops the capture that comes back; the gesture acts on ' +
    'the whole desktop), window only with command=screenshot (it crops) and raise ' +
    '(the window it brings to the front). A gesture measured on a window answers with ' +
    'that window again by itself: give the frame of its screenshot. Nothing was sent.';
  { raise (1.30): la ventana que se sube se nombra siempre; sin ella no hay a quien }
  SR_DESKTOP_RAISE_NEEDWINDOW =
    '[DESK-037 INVALID_PARAM] raise needs "window": part of the title of the window ' +
    'to bring to the front, as "windows" lists it in any capture. Nothing was sent.';
  SR_ADBLINUX_REGION_BAD =
    '[DESK-005 INVALID_PARAM] region must be "x,y,w,h" with four integers and ' +
    'w,h > 0, in pixels of the desktop capture.';
  { La lista de ventanas viaja con cada captura (24-sep-2026): estas notas
    dicen que contiene en cada sistema, y en Linux como leer la vista que
    abre command=overview. }
  { "de ESTA captura" se leia como de esta imagen, y no lo es: ni de la escalada ni de
    un recorte; los rectangulos son del escritorio entero (VentanasDeLaSalida). Van
    con screenshot y overview, no con cada gesto (1.29.4, revision del 23-nov) }
  SN_DESKTOP_WINDOWS_WIN =
    '[DESK-006] windows: every visible top-level window, title and ' +
    'rectangle in desktop pixels (what a gesture takes without frame), not ' +
    'this image''s. To crop to one: screenshot window=<part of its title>.';
  SN_DESKTOP_WINDOWS_LINUX =
    '[DESK-007] windows: the X11/Xwayland ones (every FMX app), title and ' +
    'rectangle in desktop pixels (what a gesture takes without frame), not ' +
    'this image''s. Native Wayland ones (terminal, browser) are not listed: ' +
    'use region. To crop to one: screenshot window=<part of its title>.';
  { Super ABRE la vista general, o la CIERRA si ya estaba abierta: el
    segundo overview la cerro y esto decia que estaba abierta (Opus sobre la
    1.22.2, u). Quien lo sabe es GNOME Shell (OverviewActive): eso, a la 1.24 }
  { El escritorio de un perfil cambio de tamano desde la ultima captura que este
    workspace hizo por el (Mcp.Tools.Desktop.NotaDeTamanoDelEscritorio, D17 de la
    1.29.3): antes ancho x alto, ahora ancho x alto. Caso de campo, 17-nov: de
    1920x1080 a 3440x1440 por un escritorio remoto, y un agente siguio con las
    posiciones de antes. Un hecho, no un diagnostico }
  SN_DESKTOP_CAMBIO_DE_TAMANO_FMT =
    '[DESK-030] This desktop was %dx%d at your last capture through this ' +
    'profile and is %dx%d now: positions, frames and regions measured before ' +
    'do not hold. Measure again on this capture (for something small, region= ' +
    'gives it at full size).';
  { Un gesto con el frame de OTRO escritorio (D17 de la 1.29.3): el frame lleva el
    escritorio en que se midio y el de la ultima captura de este workspace por ese
    perfil es otro. ANTES de pulsar, y solo cuando se sabe (los dos). Frame, recordado }
  SR_DESKTOP_FRAME_OTRO_ESCRITORIO_FMT =
    '[DESK-031 INVALID_PARAM] That frame was measured on a %dx%d desktop, and ' +
    'your last capture of this desktop through this profile was %dx%d: the ' +
    'gesture would land somewhere else. Nothing was sent - take a capture and ' +
    'measure on it.';
  { ...y lo que (b) no ve: el escritorio cambio despues de la ultima captura y el
    gesto ya se hizo; su propia captura lo dice. Un hecho. Ahora, el del frame }
  { ...y lo mismo de una region medida con el frame de otro escritorio (D13 de los
    revisores de la 1.33: la nota de despues solo miraba los gestos) }
  SN_DESKTOP_REGION_OTRO_ESCRITORIO_FMT =
    '[DESK-039] This capture is of a %dx%d desktop and the frame its region was ' +
    'measured with is of a %dx%d one: the crop may show another part. Measure on ' +
    'this capture.';
  SN_DESKTOP_GESTO_OTRO_ESCRITORIO_FMT =
    '[DESK-032] The capture of this gesture is %dx%d and the frame it was aimed ' +
    'with is of a %dx%d desktop: the gesture may have landed somewhere else. ' +
    'Measure on this capture before the next one.';
  SN_DESKTOP_OVERVIEW_LINUX =
    '[DESK-008] This capture was taken 0.8 s after asking the desktop for ' +
    'its overview of all the windows (Super on GNOME; KWin''s Overview on ' +
    'KDE Plasma, where Super opens the launcher), which OPENS it - or closes ' +
    'it if it was already open: the image says which. Each desktop draws ' +
    'it its own way (GNOME: every window reduced, its icon below; Plasma: ' +
    'the windows spread out under a row of virtual desktops). Press on one to bring it to the ' +
    'front and leave the overview, or key code=1 (Escape) to close it ' +
    'without choosing. The "windows" list of this answer carries the REAL ' +
    'positions of the windows (the X11 ones), not where the overview ' +
    'draws them: to press one here, measure on the image.';
  SR_ADBLINUX_WINDOW_NOMATCH_FMT =
    '[DESK-022 NOT_FOUND] No visible window has "%s" in its title: look ' +
    'at "windows" in this same answer and repeat with part of one of ' +
    'those titles.';
  { como pulsar lo dice CAPT-003 (frameNote), que va con toda imagen: aqui se repetia, y
    la cuenta a mano "sin frame" (origen + tu x) contradecia su "never divide or add
    yourself" y fallaba con un recorte escalado. Queda lo que solo dice esta nota: lo
    que un recorte no ensena (Hermes, 24-nov; 1.29.4) }
  SN_ADBLINUX_CROP_NOTE_FMT =
    '[DESK-009] A CROP of the desktop from (%d,%d): a dialog that opened ' +
    'outside it is not in this image. When in doubt, capture the whole desktop.';
  { un gesto medido sobre una ventana o una region (su frame): que imagen es la que vuelve,
    y por que a veces es la pantalla entera (1.40) }
  SN_DESKTOP_EL_MISMO_TROZO =
    '[DESK-040] The part you measured on, again (or its window): outside it, at most ' +
    'something small changed.';
  { ...y lo tecleado sin frame: la ventana del foco }
  SN_DESKTOP_VENTANA_DEL_FOCO =
    '[DESK-042] The window that had the focus, where the keys went, or the one in its place ' +
    'now: outside it, at most something small changed.';
  SN_DESKTOP_CAMBIO_FUERA =
    '[DESK-041] Something changed outside the part you measured on, so this is the whole ' +
    'desktop, with its own frame. "windows" lists what is open: screenshot window= shows one.';

  { Dos textos que sobrevivieron a delphi_desktop LOCAL (retirada en 1.0.16):
    los usa la tool por perfil cuando el destino es un Windows. }
  SN_DESKTOP_LOCKED =
    '[DESK-024] The desktop is LOCKED (or the session has no screen): ' +
    'Windows allows neither looking nor touching from here. It is the ' +
    'twin of the "no DISPLAY" of Linux. Ask the operator to unlock the ' +
    'session.';
  { ran=false SIN error: el nodo acabo con un codigo distinto de 0, o seguia vivo al
    plazo de su llamada; lo que hizo antes (la captura) viaja igual. Salia ran:false a
    secas (dirigido final de Hermes de la 1.29.1, tras reiniciar el Fedora) }
  SN_DESKTOP_NODO_CODIGO_FMT =
    '[DESK-028] The node on the target ended with code %d: what it did ' +
    'before that - the capture included - is in this answer.';
  SN_DESKTOP_NODO_SIGUE_FMT =
    '[DESK-029] The node on the target was still running after %d s: what it ' +
    'did before that - the capture included - is in this answer. Look at the ' +
    'capture for something waiting on that screen (a dialog). Before you send ' +
    'a type again, take a screenshot: that node may still be typing it.';
  SR_DESKTOP_NEEDCODE =
    '[DESK-010 INVALID_PARAM] The target is Windows and key needs "code" with ' +
    'the key NAME: ' + TECLAS_DE_WINDOWS + '.';

  SR_ADBLINUX_CMD =
    '[DESK-011 INVALID_PARAM] command must be screenshot, tap, double-tap, ' +
    'drag, scroll, hover, type, key, raise, overview or status. The list of windows ' +
    'is not a command: it comes in "windows" with every capture.';
  { Un parametro que no es del comando (Lsp.Guard.ParametroQueNoVa), como en
    delphi_adb: aqui se ignoraba en silencio, y sin command la llamada es una
    captura - siete key/tap/type de un agente con command FUERA de sus
    argumentos fueron siete capturas (perfil opus-5 de Hermes, 19-oct-2026).
    El ultimo %s es SF_DESKTOP_SIN_COMANDO cuando no llego command. }
  SR_DESKTOP_NO_VA_CON_COMANDO_FMT =
    '[DESK-025 INVALID_PARAM] "%s" does not go with command=%s (it would ' +
    'be ignored). Nothing was done: %s takes %s.%s%s';
  SF_DESKTOP_SIN_COMANDO =
    ' "command" did not arrive, and without it the call is a screenshot ' +
    '(the default): send command=tap, double-tap, drag, scroll, hover, type, key, raise or overview ' +
    'with the gesture.';
  SR_ADBLINUX_NEEDPROFILE =
    '[DESK-012 INVALID_PARAM] "profile" is missing: the PAServer profile of the ' +
    'machine whose desktop you want (delphi_paserver command=profiles ' +
    'lists them).';
  { el %s es el gesto: decia "tap" tambien a un double-tap (y ahora a un hover) }
  SR_DESKTOP_NEEDXY_FMT =
    '[DESK-013 INVALID_PARAM] %s needs x and y, measured on the screenshot ' +
    'that command=screenshot returns.';
  SR_DESKTOP_DRAG_NEEDXY =
    '[DESK-026 INVALID_PARAM] drag needs x,y (where it presses) and tox,toy ' +
    '(where it releases), measured on the screenshot that command=screenshot ' +
    'returns.';
  { el hover (D20 de la 1.29.3): donde quedo el puntero, en pixeles del recorte que viaja }
  SN_DESKTOP_HOVER_FMT =
    '[DESK-034] hover: pointer at (%d,%d) of this crop, nothing pressed. A tooltip shows in ' +
    'the image (it can take a moment: hover again) and, if it is a window, in windows, ' +
    'under the name of the program. To ' +
    'press there: tap with this frame.';
  { ...y con region= el recorte es el que pidio el agente: el puntero puede quedar fuera (1.29.4) }
  SN_DESKTOP_HOVER_FUERA_FMT =
    '[DESK-035] hover: the pointer is at (%d,%d) of the desktop, outside the ' +
    'region you asked for, and nothing was pressed.';
  { ...y un gesto que pulsa con region= puede pulsar FUERA del recorte que vuelve: el agente
    no lo veria (Hermes, 23-nov 18:51: un double-tap con los x,y de un recorte y el frame de
    la imagen entera pulso arriba, y su recorte ensenaba abajo; 1.29.4) }
  SN_DESKTOP_GESTO_FUERA_FMT =
    '[DESK-036] %s acted at (%d,%d) of the desktop, outside the region you asked for: ' +
    'this image does not show that point. x,y go with the frame of the image you measured ' +
    'them on.';
  { la rueda (D19 de la 1.29.3); el %d es el tope del protocolo del nodo, dos veces }
  SR_DESKTOP_SCROLL_NEED_FMT =
    '[DESK-033 INVALID_PARAM] scroll needs x,y (the wheel turns over what is ' +
    'there, measured on the screenshot that command=screenshot returns) and ' +
    'clicks, the notches: a whole number from 1 to %d to go down, -1 to -%d ' +
    'to go up.';
  { ...y en Linux, el nombre o el codigo evdev en CIFRAS (Mcp.Tools.Desktop.TeclaDeLinux) }
  SR_ADBLINUX_NEEDCODE =
    '[DESK-014 INVALID_PARAM] key needs "code": the key NAME (' + TECLAS_POR_NOMBRE +
    ', or another the desktop''s keyboard has) or its evdev code in digits ' +
    '(Escape 1, Tab 15, Enter 28).';
  { Por que una respuesta de delphi_desktop viene SIN captura, cuando toda
    (menos status) la trae en esta misma llamada (Lsp.RemoteRun.
    MotivoSinCaptura). Decia "el nodo no dijo donde dejo la captura": la
    fontaneria, no el motivo (David, 26-sep-2026). }
  SR_DESKTOP_SIN_CAPTURA_FMT =
    '[DESK-023 DENIED] No screenshot: %s.';
  SN_DESKTOP_MOTIVO_SIN_SESION =
    '[DESK-015] the target has no graphical session open (graphicalEnv): ' +
    'open one with the SAME user that runs PAServer and repeat';
  SN_DESKTOP_MOTIVO_DENEGADA =
    '[DESK-016] Windows denies it: the session is locked, disconnected ' +
    'or has no desktop (hint)';
  SN_DESKTOP_MOTIVO_NODO_FMT =
    '[DESK-017] the target could not take it (%s)';
  SN_DESKTOP_MOTIVO_NINGUNO =
    '[DESK-018] the node did not say why; what it printed is in ' +
    'nodeOutput';

  SD_ADB =
    'Android devices on THIS server (USB or wifi adb), for remote ' +
    'development. Subcommands in "command". Android 11+: the operator ' +
    'pairs a wireless device once, before connect. Build the .apk: ' +
    'delphi_build target=Deploy. screenshot, gestures, logcat: eyes and ' +
    'hands on the device, like delphi_desktop on a desktop. Typical ' +
    'flow: discover -> connect -> devices -> delphi_build target=Deploy ' +
    '-> install -> run -> screenshot -> tap -> logcat.';

  { Lo que dura un arrastre de delphi_adb drag, UNA vez: lo dice su descripcion y lo
    hace el codigo (input swipe; medido en una app FMX: 16 movimientos en 300 ms, 60
    en 1000; informes de Fable, 27-nov-2026) }
  ADB_ARRASTRE_MS = '500';
  SP_ADB_COMMAND =
    'discover (devices announcing wireless debugging via mDNS, with ' +
    'ip:port) | devices (attached ones; default) | connect (over the ' +
    'network: address) | disconnect (address) | install (.apk: apk, ' +
    'device) | run (start an installed app: app, device; the IDE''s ' +
    'Deploy and Run) | stop (force-stop what run started: app, device) | ' +
    'logcat (device log, bounded: device; optional filter, lines) | ' +
    'screenshot (screen, in this answer: device; optional out, region) | ' +
    'tap (x, y measured on a screenshot; device) | double-tap (two taps ' +
    'there, one double tap) | drag (press at x,y, move to tox,toy over ' +
    ADB_ARRASTRE_MS +
    ' ms, release) | type (write "text"; with x,y it taps there first, ' +
    'same trip) | key (navigation key: key, device)';
  SP_ADB_ADDRESS =
    'connect/disconnect: device ip:port (from command=discover, or its ' +
    'wireless-debugging screen)';
  SP_ADB_DEVICE =
    'Serial, ip:port or name, as command=devices lists it. REQUIRED for ' +
    'every command touching a device, even if only one is attached: ' +
    'named, never implied. Must be in AdbAllowedDevices.';
  SP_ADB_APK =
    'install: .apk path (inside the workspace)';
  SP_ADB_APP =
    'run, stop: package name (com.embarcadero.MyApp; build and install ' +
    'results state it)';
  SP_ADB_OUT =
    'screenshot, optional: save' + SP_CAPTURE_OUT_RULE +
    ' logcat, optional: .txt/.log FILE for the log, instead of the ' +
    'inline answer.' + OUT_DE_UN_VOLCADO_QUE_YA_ESTA;
  SP_ADB_INLINE =
    'screenshot, default true: the capture' + SP_CAPTURE_INLINE_RULE;
  SP_ADB_X =
    'tap, double-tap, drag, type: X measured on a screenshot (pass its ' +
    'frame too).';
  SP_ADB_Y =
    'Y, measured as x.';
  { los gestos de delphi_desktop en Android (informes de Fable, 27-nov-2026) }
  SP_ADB_TOX =
    'drag: release X, same screenshot (and frame) as x.';
  SP_ADB_TOY =
    'drag: release Y, as tox.';
  SP_ADB_TEXT =
    'type: text for the focused field (with x,y: the field it taps ' +
    'first). Plain ASCII only: an accented letter is refused by name, ' +
    'before anything is typed. Line break: Enter, once; tab: Tab.';
  SP_ADB_REGION =
    'screenshot OPTIONAL: "x,y,w,h" in pixels of the whole screenshot ' +
    '(with frame, of that image); that piece only, full resolution. Tap ' +
    'on the crop: x,y measured on it + its frame.';
  { las teclas de delphi_adb key por su nombre, UNA vez: sus dos textos y el
    codigo (Mcp.Tools.Adb las parte por SEPARADOR_DE_TECLAS_DE_ADB, en el
    orden de sus KEYCODE). Las lineas de un logcat, por defecto y su tope (se
    niega por encima, ADB-021). Y las lineas de una salida que ES la respuesta
    (el logcat, remote-run; Lsp.Listas.LineasDeSalida). Estaban en el texto y
    en el codigo (WHEN SEEN de F1 de la 1.29) }
  TECLAS_DE_ADB = 'back | home | enter | appswitch | wakeup | up | down | left | right | tab';
  SEPARADOR_DE_TECLAS_DE_ADB = ' | ';
  LINEAS_LOGCAT = '300';
  TOPE_LOGCAT = '5000';
  LINEAS_DE_SALIDA = '400';
  SP_ADB_KEY =
    'key: ' + TECLAS_DE_ADB;
  SP_ADB_FILTER =
    'logcat, optional: only lines containing this text (app tag or ' +
    'package)';
  SP_ADB_LINES =
    'logcat: recent lines (default ' + LINEAS_LOGCAT + ', max ' +
    TOPE_LOGCAT + '; 0 = default). An inline answer: newest ' +
    LINEAS_DE_SALIDA +
    ' at most; for more, out=<file.txt>, then read it in ranges.';

  { Un parametro que no es del comando (Lsp.Guard.ParametroQueNoVa; decima). }
  SR_ADB_NO_VA_CON_COMANDO_FMT =
    '[ADB-028 INVALID_PARAM] "%s" does not go with command=%s (it would ' +
    'be ignored). Nothing was done: %s takes %s.';

  SR_ADB_CMD =
    '[ADB-001 INVALID_PARAM] Command must be discover | devices | ' +
    'connect | disconnect | install | run | stop | logcat | screenshot | tap | ' +
    'double-tap | drag | type | key';

  { los gestos y el recorte de la 1.30 (informes de Fable, 27-nov-2026) }
  SR_ADB_TEXTO_FMT =
    '[ADB-039 INVALID_PARAM] text holds %s, which Android''s input cannot type: ' +
    'it types plain ASCII (letters, digits, punctuation, spaces), plus line breaks ' +
    'and tab as keys. An accented letter made it fail and type nothing. Nothing ' +
    'was typed.';
  SR_ADB_REGION_BAD =
    '[ADB-040 INVALID_PARAM] region must be "x,y,w,h" with four integers and w,h ' +
    '> 0, in pixels of the whole screenshot. Nothing was captured.';
  SR_ADB_RECORTE_FMT =
    '[ADB-041 INTERNAL] The screenshot was taken, but cropping or placing it ' +
    'failed: %s';
  SR_ADB_GESTO_NEED_XY_FMT =
    '[ADB-042 INVALID_PARAM] %s needs "x" and "y" (measured on a ' +
    'command=screenshot, with its frame).';
  SR_ADB_DRAG_NEED_TO =
    '[ADB-043 INVALID_PARAM] drag needs "tox" and "toy": where it releases, ' +
    'measured on the same screenshot as x,y.';
  SR_ADB_NEED_TEXT =
    '[ADB-044 INVALID_PARAM] type needs "text": what to write.';
  SK_ADB_DOBLE_TOQUE_FMT =
    '[ADB-045] DOUBLE-TAP at (%d,%d) %s';
  SK_ADB_ARRASTRE_FMT =
    '[ADB-046] DRAG from (%d,%d) to (%d,%d)%s %s';
  SF_ADB_ARRASTRE_QUIETO_FMT = ', still %d ms after pressing';
  SF_ADB_ARRASTRE_PASANDO_FMT = ', through %s';
  { holdms y via van con input motionevent, que un Android viejo no tiene: lo dice el
    propio input ("Unknown command") y sale con 0 }
  SR_ADB_SIN_MOTIONEVENT =
    '[ADB-049 DENIED] The input of this device''s Android has no "motionevent", which a ' +
    'drag with holdms or via needs. Nothing was done: without them, drag works there.';
  SK_ADB_ESCRITO_FMT =
    '[ADB-047] TYPED %s into the field with the focus. Typed means ' +
    'sent: a command=screenshot shows where they landed. %s';
  SK_ADB_ESCRITO_EN_FMT =
    '[ADB-048] TYPED %s after a tap at (%d,%d). Typed means sent: a ' +
    'command=screenshot shows where they landed. %s';

  { El "out" de TODA la familia de capturas (delphi_desktop, delphi_adb_linux,
    delphi_adb): una regla y un texto, en CaptureTarget (Lsp.Capturas). El
    formato lo dice la CAPTURA, no una constante: el dia que un nodo devuelva
    otra cosa que PNG, esto sigue siendo verdad sin tocarlo. }
  { Una captura que no es un PNG, sin out=: en la casa del servidor solo vive
    lo que viaja en la respuesta o por su enlace (2ai-B c de la 1.18.2: la de
    un nodo propio con project= se quedaba sin consumir y su ruta salia). }
  SR_CAPTURE_SOLO_PNG_FMT =
    '[CAPT-013 INVALID_PARAM] The capture is %s, and only a %s travels in ' +
    'the answer or by its link. Give "out" a file of that type, or a ' +
    'folder: the capture is then yours and stays there.';
  SR_CAPTURE_EXT_FMT =
    '[CAPT-006 INVALID_PARAM] The capture is %0:s and "out" names a %1:s file. ' +
    'Name the file %0:s, or pass a FOLDER (one that already exists, or ' +
    'ending in \) and I pick the name. I do not write an image with the ' +
    'extension of another format.';
  { La carpeta donde el servidor deja una captura sin out= (su casa de
    capturas, en su temporal) con un enlace en el camino: se niega en
    CaptureTarget, antes de que el renderizador dibuje, el nodo baje o adb
    deje nada (1.18.2, 2b: el renderizador dibujaba fuera de las raices a
    traves de el, cuando la casa estaba en el workspace). Sin la carpeta: es
    de nuestra casa, y la lleva el log del operador (2af de la 1.18.2). }
  SR_CAPTURE_CASA_ENLACE =
    '[CAPT-010 DENIED] The server''s own capture folder has a link (a ' +
    'junction or a symlink) on its way, and I do not draw, download or crop a ' +
    'capture through a link, wherever it points. Nothing was written. The ' +
    'link is the operator''s to remove (the server log says where); until ' +
    'then this tool cannot capture, with or without out=.';
  SL_CAPTURE_CASA_ENLACE_FMT =
    'CAPT-010: the capture folder %s has a link on its way; no capture is ' +
    'taken, with or without out=, until the operator removes it.';
  { Una captura nuestra sin la ruta /files (stdio) e inline=false: no tiene
    por donde salir y su ruta no se ensena (2af de la 1.18.2). La que se pide
    asi se niega ANTES de capturar (CAPT-012); la que llega a la entrega - la
    de un gesto, que ya se hizo - se consume y se dice (2ai). }
  SN_CAPTURE_SIN_ENLACE =
    '[CAPT-011] This transport (stdio) has no download link: this capture ' +
    'was discarded and nothing stays on the server. Leave inline=true to ' +
    'see it in this answer, or pass out= to keep it as a file.';
  SR_CAPTURE_SIN_SALIDA =
    '[CAPT-012 INVALID_PARAM] This transport (stdio) has no download ' +
    'link, so a capture with inline=false would have nowhere to go. Leave ' +
    'inline=true (the image comes in this answer) or pass out= (a file of ' +
    'yours where it lands). Nothing was captured.';

  SR_ADB_NEED_XY =
    '[ADB-002 INVALID_PARAM] tap needs "x" and "y" (screen pixels; measure them ' +
    'on a command=screenshot).';

  SR_ADB_XY_FMT =
    '[ADB-003 INVALID_PARAM] "%s" is not valid as a screen coordinate (digits ' +
    'only).';

  SR_ADB_KEY_FMT =
    '[ADB-004 INVALID_PARAM] "%s" is not an allowed key. Use ' + TECLAS_DE_ADB + '.';

  { la puerta juzga TODO device y address que llega, use o no la orden el
    suyo: con devices o discover, que no usan ninguno, la salida es quitarlo
    (Opus sobre la 1.22.2, m) }
  SR_ADB_ALLOWLIST_FMT =
    '[ADB-005 DENIED] The device "%s" is not in the allowed list of this ' +
    'workspace (AdbAllowedDevices= in its section of settings.ini; ' +
    'absent = none). Outside that list, nothing. The operator extends it ' +
    'if appropriate. This check judges every device and address given: if ' +
    'the command you called does not use one, leave it out.';

  SR_ADB_ALLOWLIST_DEVICE =
    '[ADB-006 INVALID_PARAM] Devices go by the workspace list ' +
    '(AdbAllowedDevices=): pass "device" explicitly with one from the ' +
    'list (command=devices lists them).';

  SR_ADB_GONE_FMT =
    '[ADB-007 DENIED] NO CONNECTION TO THE DEVICE. adb over wifi drops ' +
    'by itself after a while of inactivity - that is the device, not ' +
    'this server. What to do: retry command=connect to the SAME ip:port ' +
    '(on many devices the port persists); if it does not get in, have ' +
    'the developer re-enable wireless debugging on the device and find ' +
    'the new port with command=discover (Android 11+ randomizes it on ' +
    're-enable). command=devices says what is attached RIGHT NOW.'#10 +
    'adb said:'#10 +
    '%s';

  SR_ADB_FALLO_FMT =
    '[ADB-027 DENIED] exit=%d - adb did not do it; its own answer ' +
    'follows and says why:'#10 +
    '%s';
  { ...y sin una palabra de adb (exit 255 vacio cuando la depuracion inalambrica
    se apago sola: informes de Fable, 27-nov-2026). %d = su codigo }
  SR_ADB_FALLO_SIN_TEXTO_FMT =
    '[ADB-037 DENIED] exit=%d - adb did not do it, and said nothing about why.';
  { ...y lo que dice adb del dispositivo justo despues (get-state). %s = el
    dispositivo, %s = lo que contesto }
  SN_ADB_ESTADO_AHORA_FMT =
    '[ADB-038] Asked right after, adb get-state for %s says: %s. "device" means it ' +
    'is attached and answering, so it was this command that failed: try it again. ' +
    'Anything else means the connection went: command=devices, and command=connect ' +
    'again (wireless debugging may have switched itself off; its port changes).';
  SF_ADB_NADA = 'nothing';
  { la captura que se corto por el camino. %d = los bytes que llegaron }
  SF_ADB_CAPTURA_A_MEDIAS_FMT = 'the picture did not arrive whole (%d bytes of it)';

  { connect: adb sale con 0 aunque no conecte (medido con adb 37.0.0: "cannot
    connect to <ip:port>: ... (10061)"); lo que no conecta lo dicen sus
    palabras (NoLoHizoConCero, V63 de la 1.23). El codigo de emparejamiento
    nunca viaja por la tool: lo teclea el operador. %s = la direccion, %s =
    lo que dijo adb. }
  SR_ADB_CONNECT_FALLO_FMT =
    '[ADB-030 DENIED] connect did not attach %s. On the device, wireless ' +
    'debugging has to be ON and this ip:port the one its screen shows now ' +
    '(command=discover finds it; the port changes every time it is ' +
    're-enabled). Android 11+ also has to be PAIRED with this server once: ' +
    'on the device, Wireless debugging > Pair device with pairing code, and ' +
    'the operator of this server runs adb pair there with the ip:port and ' +
    'the code of THAT dialog (its port is not the one connect takes) - a ' +
    'pairing code never goes through this tool.'#10 +
    'adb said:'#10 +
    '%s';

  // run: am start sale con 0 aunque no arranque nada (medido con adb 37.0.0:
  // "Error type 3" / "Error: Activity class (el componente) does not exist."):
  // lo dicen sus palabras (NoLoHizoConCero, V63 de la 1.23). %s = el paquete,
  // %s = lo que dijo am.
  SR_ADB_RUN_FALLO_FMT =
    '[ADB-031 DENIED] %s is installed but did not start. run launches a ' +
    'Delphi FMX app by its activity (com.embarcadero.firemonkey.' +
    'FMXNativeActivity): an app that is not a Delphi FMX one has none, and ' +
    'the device''s answer says why it did not start.'#10 +
    'adb said:'#10 +
    '%s';

  SR_ADB_OUT_LOG =
    '[ADB-008 INVALID_PARAM] The logcat "out" must end in .txt or .log.';

  SN_ADB_LOGFILE =
    '[ADB-009] The dump is in this file ON THE SERVER. ' + COMO_SE_LEE_UN_VOLCADO;

  SN_ADB_TAIL_FMT =
    '[ADB-010] (logcat: %d lines captured; here are the %d MOST RECENT. ' +
    'For the full dump repeat with out=<file.txt> and read it by ranges ' +
    'with delphi_read, or narrow it with filter.)';

  { Un volcado que adb no acabo (A10 de la 1.29, medido con la tablet: un
    disconnect a mitad dio exit 255 y 3.788 de unas 5.300 lineas, sin una
    palabra de adb): lo que llego no es el log entero }
  SN_ADB_LOGCAT_INCOMPLETO_FMT =
    '[ADB-036] adb ended with exit code %d before finishing the dump: what ' +
    'is here is only what arrived, not the whole log. command=devices says ' +
    'whether the device is still there; then repeat.';
  { ...y el que paramos nosotros por el plazo, que salia como si fuera cosa de adb (cinco informes, del 28 al
    30-dic-2026). adb manda lo viejo primero: lo que falta es lo reciente. Con filter se pide otra vez, solo lo
    ultimo. %d los segundos y las lineas }
  SN_ADB_LOGCAT_LO_ULTIMO_FMT =
    '[ADB-050] The device''s whole log did not arrive in %d s (a slow link), so only its %d most recent ' +
    'lines were searched: a line older than those is not here.';
  SN_ADB_LOGCAT_CORTADO_FMT =
    '[ADB-051] CUT OFF by this server after %d s, with the log still arriving (a slow link): what is here ' +
    'is only what arrived, and the most recent lines are the ones missing. Without filter, a small lines ' +
    'asks the device for its last ones only.';
  SN_ADB_LOGCAT_NO_EN_LO_QUE_LLEGO =
    '[ADB-052] (none of the lines that arrived is one you asked for)';

  SN_ADB_SCREENSHOT =
    '[ADB-011] The device screen comes in this answer (with ' +
    'inline=false, as a download link; over stdio, pass out=). Coordinates ' +
    'measured on it are exactly what command=tap takes: the image is the ' +
    'size of the display in force ("display": physical, override and ' +
    'density from wm size / wm density).';
  SN_ADB_TAP_SCALE_FMT =
    '[ADB-012] CAREFUL: the image is %dx%d but the display ' +
    'in force is %dx%d, and command=tap takes DISPLAY pixels: multiply ' +
    'what you measure on the image by tapScale (x by %s, y by %s) before ' +
    'tapping - or simply pass frame with x,y measured on the image and ' +
    'the server converts.';

  SR_ADB_NEED_APP =
    '[ADB-013 INVALID_PARAM] This command needs "app" (the installed package name, e.g. ' +
    'com.embarcadero.MyApp - the build and install results declare it).';

  SR_ADB_APP_FMT =
    '[ADB-014 INVALID_PARAM] "%s" is not valid as an Android package name. ' +
    'Letters, digits, ".", "_" and "-" (e.g. com.embarcadero.MyApp).';

  { run: el paquete se ELIGE entre los que el dispositivo tiene instalados
    (pm list packages) y a am start va el nombre que da el dispositivo: lo
    tecleado no viaja (V8 de la 1.23). %s = lo pedido. }
  { stop solo para lo que run arranca: una app FMX de Delphi (V64 de la 1.24) }
  SR_ADB_STOP_NO_ES_FMX_FMT =
    '[ADB-033 DENIED] %s was not stopped: stop is for what run starts, a Delphi FMX app, ' +
    'and the device does not launch this one by that activity.';
  SK_ADB_PARADA_FMT =
    '[ADB-034] STOPPED %s. It is the same as Force stop in its settings: nothing of it ' +
    'runs until something starts it (command=run).';

  SR_ADB_APP_NO_INSTALADA_FMT =
    '[ADB-029 NOT_FOUND] "%s" is not installed on that device: its package ' +
    'manager does not list it. Install the .apk with command=install, or name ' +
    'the package as the build and install results declare it.';

  SR_ADB_NO_SDK =
    '[ADB-015 INTERNAL] This server has no Android SDK configured ' +
    '(there is no .sdk with SDKAdbPath). It is installed once with the ' +
    'IDE SDK Manager; after that this tool uses its adb.';

  { ...y el adb que nombra esta en una carpeta donde la sesion escribe
    (revisor del paisaje de la 1.27). }
  SR_ADB_DONDE_ESCRIBE_FMT =
    '[ADB-035 DENIED] The adb the Android SDK names (%s) is in a folder this ' +
    'session can write, so it is not run: it would run as this server. The ' +
    'operator points the SDK at an adb outside the workspace roots (IDE SDK ' +
    'Manager).';

  SR_ADB_NEED_ADDRESS =
    '[ADB-016 INVALID_PARAM] connect/disconnect need "address" (ip:port of the ' +
    'device with wireless debugging on, e.g. 192.0.2.50:5555).';

  SR_ADB_NEED_APK =
    '[ADB-017 INVALID_PARAM] install needs "apk" (path of the compiled .apk, ' +
    'inside the workspace). Compile with delphi_build platform=Android64 ' +
    'target=Deploy (the result declares where the .apk ends up).';

  SR_ADB_TARGET_FMT =
    '[ADB-018 INVALID_PARAM] "%s" is not valid as a device address or serial. ' +
    'Use letters, digits, ".", ":", "_" and "-", and as a device the name exactly as ' +
    'command=devices lists it, the " (2)" adb may number it with included.';

  SN_ADB_DEVICES =
    '[ADB-019] These devices hang off the SERVER machine. Attach one ' +
    'over the network with command=connect address=ip:port. Deploy an ' +
    'app to one: delphi_build platform=Android64 target=Deploy builds ' +
    'the .apk (generating the deployment manifest if the project has ' +
    'none), then command=install puts it on the device.';

  SN_ADB_DISCOVER =
    '[ADB-020] Devices announcing wireless debugging on the server''s ' +
    'network. Take an ip:port and command=connect to it (Android 11+ has ' +
    'to be paired with this server once first: a failed connect says ' +
    'how). Nothing here means none ' +
    'is announcing - the device''s wireless-debugging screen must be ' +
    'OPEN, or the developer can read the ip:port off it and give it to ' +
    'you directly.';

  SR_ADB_LINES_FMT =
    '[ADB-021 INVALID_PARAM] "%s" is not a valid number of lines for logcat ' +
    '(1-' + TOPE_LOGCAT + '; 0 or nothing = the default, ' + LINEAS_LOGCAT + ').';

  // ---- /files download route + delphi_fetch ----

  SD_FETCH =
    'Download a file FROM the server - the "get the deploy" tool: after ' +
    'delphi_build, the exe (and companion files delphi_list shows) to ' +
    'YOUR machine. (1) HTTP server only: the answer''s "download" field, ' +
    'a direct GET on this server; curl it with your same Bearer token. ' +
    'Standard for any file, binaries included. (2) Inline base64 chunks ' +
    '(small files, no shell, stdio): loop offset until eof=true, join ' +
    'decoded chunks, check sha256 (whole file, given at offset=0). Only workspace roots and the read-only library zone.';

  SN_FETCH_DOWNLOAD =
    '[FETCH-006] Download: GET <download> on the host:port of /mcp, with its same ' +
    'header: curl -H "Authorization: Bearer <token>" -o <file> ' +
    '"http://<host>:<port><download>". X-File-SHA256 verifies it.';

  SN_FETCH_BIG_FMT =
    '[FETCH-003] This file is %s: use the "download" link (curl) - no ' +
    'chunk was included. For inline base64 chunks instead, pass ' +
    'maxbytes=1048576 (or less, not 0) and loop offset until eof=true.';

  SR_FILES_NEED_PATH =
    '[FILE-033 INVALID_PARAM] Missing parameter path: GET ' +
    '/files?path=srvd:\...\file';

  SR_FILES_DIR =
    '[FILE-001 INVALID_PARAM] It is a directory. /files downloads files, it ' +
    'never lists folders.';

  SR_FILES_MISSING =
    '[FILE-034 NOT_FOUND] The requested file does not exist.';

  { El enlace de una captura nuestra lleva su NOMBRE (?capture=), no la ruta
    de nuestra casa (2af de la 1.18.2). }
  SR_FILES_CAPTURA_NOMBRE =
    '[FILE-044 INVALID_PARAM] capture= takes the name of a capture exactly ' +
    'as its download link gave it - no folder, no drive.';
  SR_FILES_CAPTURA_NO_ESTA =
    '[FILE-045 NOT_FOUND] That capture is not here: a capture is handed back ' +
    'once (it is deleted the moment it is downloaded) and only to its own ' +
    'workspace. Ask for a new one.';

  // Appended to a READ refusal outside the jail: the library zone exists,
  // but only the folders the IDE registers (and their subfolders) - not their
  // parents.
  SN_READ_ZONE_HINT =
    '[READ-003] For READING, besides the roots the library zone is ' +
    'allowed: the folders the IDE registers in its Library Path ' +
    '(RTL/VCL/FMX sources and those of installed components), the ' +
    'install root of each component (one level up: Library, Redist, ' +
    'Examples) and their subfolders. delphi_workspace lists them.';
  // ...y si la misma ruta bajo OTRA unidad cae en un sitio que esta sesion
  // lee, cual (V92 de la 1.23.1: Hermes escribio srvn:\Program Files (x86)\...
  // con la zona en srvc:). La de un sitio que lista delphi_workspace, que pasa
  // la puerta y existe (Lsp.Guard.MismaRutaEnOtraUnidad). %s = esa ruta
  SN_READ_OTRA_UNIDAD_FMT =
    '[READ-011] The same path on another drive is readable here: %s.';

  // ---- delphi_config: search paths ----

  SP_CONFIG_VERSION =
    'set-version: 2 to 4 numbers (1.2, 1.2.3, 1.2.3.4; suffix like -beta ' +
    'ignored: VERSIONINFO is numeric). Writes Windows VerInfo numbers ' +
    'AND FileVersion/ProductVersion keys at once (a ProductVersion of ' +
    'fewer numbers keeps that many: 3.1). Android and iOS ' +
    'versions NOT touched. Requires version keys the IDE writes (Version ' +
    'Info page), else CFG-003.';

  SP_CONFIG_INCLUDE =
    'set-version: true = binaries carry the version too ' +
    '(VerInfo_IncludeVerInfo=true in each group with version keys; IDE''s ' +
    '"Include version information"). Omitted: setting unchanged.';

  SP_CONFIG_SDK =
    'set-sdk: SDK this PROJECT builds that platform with, by name ' +
    '(delphi_paserver command=profiles lists them, with glibc). "none": ' +
    'back to SDK Manager default. add-platform takes it too, same call ' +
    '(all or nothing).';

  { decia "the twin of set-sdk: in the IDE a target gets both", y el IDE no
    guarda un perfil por proyecto: tiene UNO por plataforma para todos
    (RemoteProfiles\Default_<plataforma>; medido en su IDE con David, 24-oct-2026) }
  SP_CONFIG_PROFILE =
    'set-profile: PAServer profile delphi_build target=Deploy uses for ' +
    'that platform in THIS project (IDE keeps ONE per platform for all ' +
    'projects, shows that one). "none" removes it. add-platform takes it ' +
    'too (all or nothing).';

  { CFG-012 retirado en la 1.30: negaba el perfil a Win32/Win64 ("compiled and run
    ON this machine") cuando el juez del IDE (_VerifyProfile) lo pide a su Deploy y
    BUILD-058 mandaba a set-profile. Lo que no despliega por PAServer lo dice CFG-123 }

  // ---- set-profile y el build (lote 2 del censo, 18-oct-2026) ----
  SR_CONFIG_PROFILE_SIN_PASERVER_FMT =
    '[CFG-123 INVALID_PARAM] %s does not deploy through PAServer, so it ' +
    'takes no profile: delphi_build target=Deploy builds its .apk here and ' +
    'delphi_adb command=install puts it on a device.';

  SR_CONFIG_PROFILE_OTRO_SISTEMA_FMT =
    '[CFG-124 INVALID_PARAM] Profile "%s" was created for %s (its ' +
    'Profile_platform), and it cannot deploy %s. Profiles that can: %s. ' +
    'delphi_paserver command=add-profile with the platform of that target ' +
    'machine creates one.';

  SR_CONFIG_SDK_LOCAL_FMT =
    '[CFG-108 INVALID_PARAM] %s is compiled ON this machine, so it takes ' +
    'no SDK. SDKs are for remote targets (Linux64, OSX64, Android...).';

  SR_CONFIG_PROFILE_NOEXISTE_FMT =
    '[CFG-013 NOT_FOUND] There is no profile named "%s". Registered: %s. ' +
    'Profiles are created with delphi_paserver command=add-profile ' +
    'against the live PAServer of that machine.';

  // ---- delphi_config set-active (1.20.2): la pareja que el proyecto compila
  // sin que nadie pida otra, sus dos selectores ----
  SR_CFG_SET_ACTIVE_NECESITA =
    '[CFG-115 INVALID_PARAM] set-active needs config (Debug, Release...) and/or ' +
    'platform (Win32, Win64...): the ones the project builds by default from ' +
    'now on. delphi_config view says the current ones (defaultConfig, ' +
    'defaultPlatform).';

  // ---- delphi_config set-property / remove-property / get-property (1.22.0):
  // UNA propiedad del .dproj por su nombre, en el grupo del build que digan
  // platform y config; la casa del keystore de Android y de lo que venga ----
  SR_CFG_NEED_NAME =
    '[CFG-130 INVALID_PARAM] set-property, remove-property and get-property ' +
    'need "name": the property as the .dproj writes it (PF_KeyStoreDebug, ' +
    'DCC_Define, VerInfo_Keys...).';

  SR_CFG_NAME_NO_ES_PROPIEDAD_FMT =
    '[CFG-131 INVALID_PARAM] "%s" is not a property name: a letter or _ and ' +
    'then letters, digits, _ and - (the names msbuild accepts: a "." is an ' +
    'error of msbuild itself).';

  SR_CFG_NAME_ES_ESTRUCTURA_FMT =
    '[CFG-132 INVALID_PARAM] %s is the structure of the .dproj, not an ' +
    'option: the selectors Config and Platform (set-active changes them), ' +
    'the keys Base and Cfg_N with their flags (the IDE writes them when it ' +
    'declares a configuration or a platform: add-platform), ProjectGuid, ' +
    'ProjectVersion and MainSource (a new name for the project: command=' +
    'save-as), the properties the IDE''s own ' +
    'imports resolve their files through (BDS, APPDATA, ProductVersion...), ' +
    'which a project never defines, and the names msbuild reserves ' +
    '(MSBuild...). Nothing was written.';

  SR_CFG_NAME_ES_TEXTO_LIBRE_FMT =
    '[CFG-133 INVALID_PARAM] %s is not written here: a build event or a free ' +
    'command-line option is text this server never passes to a program (its ' +
    'build empties the events and refuses the free options). command=remove-property ' +
    'takes it out of the project, wherever it is. Nothing was written.';

  { remove-property de un evento de build o una opcion libre: quitada de DONDE ESTE
    (QuitaDondeEste), como una APK_*: el build la niega (BUILD-017, y BUILD-093 aunque
    este vacia) y quitarla no pasa texto a ningun programa. Era CFG-133 y el agente no
    tenia salida (revisor del diff de la 1.35, medido el 19-dic). }
  SN_CFG_TEXTO_LIBRE_QUITADO_FMT =
    '[CFG-176] REMOVED %s from the project, wherever it was (%d, in any group; it was ' +
    '%s), whatever platform or config you named: a build event or a free command-line ' +
    'option is never passed to a program here. Backup copy in __delphi-patch.';

  { ...y remove-property sin platform ni config ("todas las plataformas") quita tambien
    la propiedad de donde ninguna platform= ni config= llega: un grupo sin la Condition
    de un build del IDE (sin ninguna, o con una propia) y un elemento con su propia
    Condition. El build la lee de ahi y no habia llamada que la quitara (CFG-139 con
    "a group with no condition"; revisor del diff de la 1.35, medido el 19-dic). }
  SF_CFG_QUITADA_DONDE_NINGUN_BUILD_FMT =
    ' Also removed from %d place(s) no platform= or config= names (a group without the ' +
    'Condition of an IDE build, or an element with a Condition of its own): %s.';

  { set-property de una APK_* (EsDelPaqueteDeAndroid): de los targets del
    paquete de Android; el build que la lleve se niega. remove-property si la
    quita. 2-dic-2026. }
  SR_CFG_NAME_ES_DEL_PAQUETE_FMT =
    '[CFG-156 INVALID_PARAM] %s is not written here: the APK_ properties belong ' +
    'to RAD Studio''s Android package targets, a project never sets them, and a ' +
    'build of a project that carries one is refused. command=remove-property ' +
    'takes it out of the project, wherever it is. Nothing was written.';

  { remove-property de una APK_*: quitada de DONDE ESTE (QuitaDondeEste), en
    cualquier grupo, como el build la niega. 2-dic-2026. }
  SN_CFG_APK_QUITADA_FMT =
    '[CFG-157] REMOVED %s from the project, wherever it was (%d, in any group; ' +
    'it was %s), whatever platform or config you named: a project never sets ' +
    'the APK_ properties. Backup copy in __delphi-patch. The Android package ' +
    'goes back under the output directory.';

  { set-property de una CLAVE de VerInfo_Keys (EsClaveDeVersion): escribia un
    elemento suelto que nada lee y decia que el IDE lo respeta. 2-dic-2026. }
  SR_CFG_NAME_ES_CLAVE_DE_VERSION_FMT =
    '[CFG-158 INVALID_PARAM] %0:s is not a property of this .dproj: it is a KEY ' +
    'inside VerInfo_Keys, and the version information of the binary (the ' +
    'Windows VERSIONINFO, the Android manifest) is built from those keys, not ' +
    'from a property of that name. The version - FileVersion, ProductVersion ' +
    'and the VerInfo numbers together - is command=set-version; no command ' +
    'writes the other keys. get-property name=%0:s shows the key. Nothing was ' +
    'written.';

  SR_CFG_NEED_VALUE =
    '[CFG-134 INVALID_PARAM] set-property needs "value": the text the ' +
    'property takes, as the IDE would write it. To take a property away, ' +
    'remove-property.';

  SR_CFG_VALUE_CON_CONTROL =
    '[CFG-135 INVALID_PARAM] "value" has a control character (a line break, a ' +
    'tab): a .dproj property is one line. Nothing was written.';

  SN_CFG_PROPERTY_PUESTA_FMT =
    '[CFG-136] SET %s = %s for %s (the PropertyGroup %s; before: %s). Backup ' +
    'copy in __delphi-patch. delphi_build reads it from now on and judges it ' +
    'as any value that build reads; the IDE honors it when it opens the ' +
    'project.';

  { Un $(X) del valor que queda encima de la definicion de X (1.22.2). }
  SF_CFG_PROPERTY_ANTES_DE_DEFINIR_FMT =
    ' NOTE: msbuild reads %s EMPTY here - the project defines it further ' +
    'down, and msbuild reads a .dproj top to bottom. To use it, the value ' +
    'goes below it: remove-property %s and set-property again writes it at ' +
    'the end of its group.';
  { VerInfo_AutoIncVersion en el grupo de un build, con las dos claves con que cuenta (E7 de la 1.39; SiembraLaCuenta).
    %0:s = la version desde la que cuenta. Make no cuenta: AutoIncBuildNumber no va en su MakeDependsOn }
  SF_CFG_AUTOINC_SIEMBRA_FMT =
    ' That group has its own VerInfo_Build and VerInfo_Keys now: msbuild keeps the count there (from 1 without them), and ' +
    'a binary that carries the version takes it from there. It counts from %0:s, one more after each whole build ' +
    '(target=Make does not count).';
  { ...y el binario de ese build no la lleva: subiria el contador y no se veria }
  SF_CFG_AUTOINC_NO_INCLUIDA =
    ' The binary of that build carries no version (VerInfo_IncludeVerInfo is not true for it): set-version with ' +
    'include=true puts it in.';
  { ...y sin decir de que build. %0:s = los que empezarian en 1, cada uno con la version que lleva }
  SF_CFG_AUTOINC_SIN_GRUPO_FMT =
    ' NOTE: msbuild counts apart for each build, and from 1 where its own group says no number: the version of %0:s ' +
    'would go down. Repeat this call with platform= and config= for each build you make, and that one goes on from the ' +
    'version it has.';

  SN_CFG_PROPERTY_YA_FMT =
    '[CFG-137] %s is already %s for %s (the PropertyGroup %s): nothing ' +
    'written.';

  SN_CFG_PROPERTY_QUITADA_FMT =
    '[CFG-138] REMOVED %s for %s (the PropertyGroup %s; it was %s). Backup ' +
    'copy in __delphi-patch.%s';

  SN_CFG_PROPERTY_NO_ESTABA_FMT =
    '[CFG-139] %s was not set for %s (the PropertyGroup %s): nothing to ' +
    'remove.%s';

  SN_CFG_PROPERTY_GET_FMT =
    '[CFG-140] %s for %s %s%s = %s.%s';

  SF_CFG_PROPERTY_SIN_VALOR =
    'not set (no group that build reads sets it)';

  { get-property de una CLAVE de VerInfo_Keys (ClaveDeVersionDelBuild): decia
    "not set" de la version que set-version acababa de escribir (Hermes, test
    completo de la 1.30.1). %0:s la clave, %1:s su valor en ese build. }
  SF_CFG_PROPERTY_ES_CLAVE_FMT =
    'not a property: %0:s is a KEY inside VerInfo_Keys, and the VerInfo_Keys ' +
    'this build reads says %0:s=%1:s (the version: command=view shows it, ' +
    'set-version writes it)';

  { ...y con un elemento de ese nombre ademas (escrito a mano, o por un
    set-property de antes de CFG-158): lo que lleva el binario es la clave. }
  SF_CFG_PROPERTY_TAMBIEN_CLAVE_FMT =
    ' %0:s is also a KEY inside VerInfo_Keys, and the key is what the version ' +
    'information of the binary carries: %0:s=%1:s for this build. ' +
    'remove-property name=%0:s takes the property away.';

  SF_CFG_PROPERTY_DONDE_FMT =
    ' Set to %s.';

  { ...y tras quitarla (CFG-138), lo que QUEDA. Decia "That build now takes what the other groups it reads
    leave, if any. Set in: true in the group where..." y un Haiku no supo que valor quedaba ni donde (24-dic-2026) }
  SF_CFG_PROPERTY_SIGUE_FMT =
    ' It is still set to %s: a build that reads one of those groups takes its value.';
  SF_CFG_PROPERTY_EN_NINGUNO_MAS =
    ' No other group of this .dproj sets it.';

  SF_CFG_BUILD_CONFIG_FMT =
    '%s (every platform)';

  SF_CFG_BUILD_POR_DEFECTO =
    ' (the build the project makes by default; platform= / config= pick ' +
    'another)';

  SF_CFG_BUILD_PLATAFORMA_POR_DEFECTO =
    ' (the platform the project builds by default; platform= picks another)';

  SF_CFG_BUILD_CONFIG_POR_DEFECTO =
    ' (the configuration the project builds by default; config= picks ' +
    'another)';

  SF_CFG_PROPERTY_PISADA_FMT =
    ' For that build msbuild reads %s instead: an element with a Condition ' +
    'of its own in that group, or a later group, wins.';
  { set-property sin el build entero (A15 de la 1.29): los grupos mas
    concretos que tambien la ponen ganan para sus builds. %s = donde esta. }
  SF_CFG_PROPERTY_OTROS_GRUPOS_FMT =
    ' Other groups set it too, and for their own builds the more specific ' +
    'one wins, as in the IDE: %s. set-property with platform= and config= ' +
    'changes one build; remove-property takes one away.';

  SR_CFG_CLAVE_INVALIDA_FMT =
    '[CFG-141 DENIED] The key "%s" of configuration %s (BuildConfiguration) ' +
    'is not a name msbuild accepts (a letter or _ and then letters, digits, ' +
    '_ and -), so the groups of that build cannot be named after it. Fix the ' +
    'key in the IDE; nothing was written.';

  // lo que se va a escribir de un fichero que el IDE carga como XML, juzgado por
  // su parser (MSXML 6) antes de escribirlo (PatchSaveText; 21-oct-2026, y para
  // todos los escritores desde la 1.22.1): lo que compone el servidor o un create
  SR_PATCH_XML_MAL_FORMADO_FMT =
    '[CFG-142 DENIED] The %s, as it would be written, is not XML the IDE''s ' +
    'parser (MSXML 6) loads: %s. Nothing was written; the file is as it was.';

  SF_XML_ERROR_DEL_PARSER_FMT =
    'line %d: %s';


  SR_CFG_SET_ACTIVE_SIN_SELECTOR_FMT =
    '[CFG-117 NOT_FOUND] %s has no default <%s Condition="..."> - the line ' +
    'the IDE writes to say what it builds by default (a project from before ' +
    'the platforms). Nothing was written; delphi_build config= and platform= ' +
    'still build any of them.';

  { set-active config= en un .dproj que no declara ninguna (1.22.2: escribia la
    que el agente tecleara; antes de d7f03fc lo negaba CFG-116) }
  SR_CFG_SET_ACTIVE_SIN_CONFIGS_FMT =
    '[CFG-145 NOT_FOUND] %s declares no configuration (no <BuildConfiguration>), ' +
    'so there is none to make the default. Nothing was written; delphi_build ' +
    'config= still builds one by name.';

  { un trozo de SN_CFG_SET_ACTIVE_FMT: "config Release (was Debug)" }
  SF_CFG_SET_ACTIVE_PIEZA_FMT = '%s %s (was %s)';

  SN_CFG_SET_ACTIVE_FMT =
    '[CFG-118] %s now builds by default: %s. delphi_build and delphi_test ' +
    'without config= / platform= build that, as the IDE does, and the engine ' +
    '(diagnostics, definition...) answers with it from the next call - as ' +
    'Win32 when the platform is not Windows (Code Insight is a Windows front ' +
    'end; delphi_test runs %s only). Backup of the .dproj in ' +
    '__delphi-patch.';

  { ...y cuando ya era esa: nada se escribe, ni copia (como CFG-020) }
  SN_CFG_SET_ACTIVE_YA_FMT =
    '[CFG-119] %s already builds by default: %s. Nothing was written.';

  { un trozo de SN_CFG_SET_ACTIVE_YA_FMT: "config Debug" }
  SF_CFG_SET_ACTIVE_ACTUAL_FMT = '%s %s';

  { %s = plataforma, perfil, el de antes, el que el IDE tiene para la
    plataforma (el que ensena su Project Manager) }
  SN_CONFIG_PROFILE_PUESTO_FMT =
    '[CFG-014] The project will deploy %s through profile %s ' +
    '(before: %s). It is the Profile property, the one msbuild reads, so ' +
    'delphi_build target=Deploy no longer needs to be told the profile on ' +
    'every call. The IDE does not show it: it keeps ONE profile per platform ' +
    'for all its projects (%s), so this lets two projects deploy to two ' +
    'machines. Backup of the .dproj in __delphi-patch.';

  { sin perfil en el proyecto, delphi_build despliega con el del IDE para la
    plataforma, como el IDE (David, 24-oct-2026: "hazlo como el IDE"). %s =
    plataforma, el de antes, el del IDE para la plataforma, los registrados }
  SN_CONFIG_PROFILE_QUITADO_FMT =
    '[CFG-015] The project no longer pins a profile for %s (before: %s): ' +
    'like the IDE, delphi_build target=Deploy deploys it again with the ' +
    'one the IDE keeps for the platform (%s), unless profile= names ' +
    'another. Registered: %s.';

  SP_CONFIG_PATH =
    'add/remove-searchpath: folder the compiler searches for .pas/.dcu ' +
    '(e.g. installed component''s Source; delphi_workspace lists readable ' +
    'library zone), $(BDS)-style macros accepted; add-searchpath: must ' +
    'exist in workspace or library zone; several: paths. ' +
    'add/remove-unit: .pas. add/remove-deployfile: file to ship. ' +
    'add/remove-project: .dproj, in the .groupproj given in project. ' +
    'Full or relative to project folder (.groupproj folder for ' +
    'add/remove-project). remove-*: entry as the project lists it, even ' +
    'if its file is gone or outside what you can read.';

  SP_CONFIG_PATHS =
    'add/remove-searchpath: SEVERAL folders in one call, a LIST ' +
    '(["..\\Lib", "$(BDS)\\source\\rtl\\common"]), each judged like ' +
    'path; add-unit: several units (.pas or .rc) the same way; all or nothing; ' +
    'with path too: both.';

  SR_CONFIG_NEED_PATH =
    '[CFG-095 INVALID_PARAM] Missing "path" (or "paths", a list of them): the folder to add to/remove ' +
    'from the search path (e.g. the Source folder of an installed ' +
    'component). If your tool schema has no "path" parameter, the server ' +
    'was updated after you connected: reconnect the MCP session to ' +
    'receive the new schema.';

  SR_CONFIG_PATH_CHARS =
    '[CFG-016 INVALID_PARAM] The path contains characters that are not allowed ' +
    '(< > " ; | or control characters, and & except in a search path) or ' +
    'is too long. One folder per entry, without ";" (several at once: ' +
    '"paths", a list).';

  { Una ruta que no se resuelve (RutaEnLaCarpeta: RutaDesde da ''): en la practica un
    caracter que Windows no admite en un nombre. Decia "use an IDE macro such as $(BDS)"
    a comandos que no expanden macros (add-unit, add/remove-project, remove-deployfile):
    el consejo llevaba a otro fallo (cierre de la 1.32.0, K7, medido) }
  SR_CONFIG_PATH_MACRO_FMT =
    '[CFG-017 INVALID_PARAM] "%s" is not a valid path (a character Windows does ' +
    'not allow in a name: | < > " ? * or a control character). Give it relative ' +
    'to the project folder or in full.';

  { Un parametro que no es del comando: se ignoraba (set-output con path=
    contestaba "puesto en Compiled", el valor por defecto; sexta revision). }
  { ...y el de delphi_create: formname con una unit, content con un
    proyecto o un form se ignoraban (septima revision). }
  SR_CREATE_NO_VA_CON_KIND_FMT =
    '[CREATE-035 INVALID_PARAM] "%s" does not go with kind=%s (it would ' +
    'be ignored). Nothing was created: kind=%s takes %s.';

  SR_CONFIG_NO_ES_DEL_COMANDO_FMT =
    '[CFG-110 INVALID_PARAM] "%s" does not go with command=%s (it would ' +
    'be ignored). Nothing was done: %s takes %s.';

  SR_CONFIG_PATH_A_MEDIAS_FMT =
    '[CFG-109 INVALID_PARAM] "%s" hangs from the root of a drive (a leading ' +
    '\ or /, or a drive letter with no \ after it): that is neither ' +
    'relative to the project nor a full path, and it would land on ' +
    'whatever drive the server happens to be on. Give it relative to the ' +
    'project folder (sub\file.ext) or in full, drive letter and all.';

  SR_CONFIG_PATH_MISSING_FMT =
    '[CFG-018 NOT_FOUND] The folder "%s" does not exist on the server. ' +
    'Find the right one with delphi_list (library zone) before adding it.';

  { Un search path con $(Config) o $(Platform) es una carpeta por cada build
    al que se aplica, y basta con que exista una: CFG-018 nombraba solo la
    primera (la de Debug) aunque valiera la de Release (A10 de la 1.27, del
    dirigido de Hermes de la 1.26.1). }
  SR_CONFIG_PATH_MISSING_VARIAS_FMT =
    '[CFG-147 NOT_FOUND] "%s" is one folder for each build it applies to, ' +
    'and none of them exists on the server: %s. One of them has to exist - ' +
    'create it, or find the right one with delphi_list (library zone) ' +
    'before adding it.';

  { Una macro que add-searchpath no conoce: decia "unknown macro" tambien de
    $(APPDATA), que el IDE si acepta. No resolver el entorno del servidor es
    a proposito (es de su proceso, no del proyecto); el texto lo dice y manda
    al canal que lo escribe tal cual (A10 de la 1.27). }
  SR_CONFIG_PATH_MACRO_DESCONOCIDA_FMT =
    '[CFG-148 INVALID_PARAM] "%s" has a macro add-searchpath does not ' +
    'resolve: it knows the IDE''s and msbuild''s - $(BDS), $(BDSLIB), ' +
    '$(Platform), $(Config), $(MSBuildProjectDirectory), the catalogs and ' +
    'the IDE''s Environment Variables - and the properties the .dproj ' +
    'defines itself, not the environment of this server. Use a ' +
    'real path or one of those; a value with any other macro goes as it is ' +
    'with delphi_config set-property name=DCC_UnitSearchPath, and ' +
    'delphi_build judges what it reads.';

  SN_CONFIG_PATH_ADDED_FMT =
    '[CFG-019] ADDED "%s" to the search path of %s (resolves to %s). The ' +
    'PropertyGroups of the platform were created the way the IDE would ' +
    'if they did not exist; backup of the .dproj in __delphi-patch. ' +
    'Verify with delphi_build {platform:"%s"}.';

  SN_CONFIG_PATH_PRESENT_FMT =
    '[CFG-020] "%s" was already in the search path of %s. Nothing to ' +
    'change.';

  SN_CONFIG_PATH_REMOVED_FMT =
    '[CFG-021] REMOVED "%s" from the search path of %s. Backup of the ' +
    '.dproj in __delphi-patch.';

  SN_CONFIG_PATH_ABSENT_FMT =
    '[CFG-022] "%s" is not in the search path of %s. See the current ' +
    'ones with command=view.';

  { Coletilla de CFG-022 cuando la carpeta SI esta en el DCC_UnitSearchPath
    de otro grupo del proyecto (el de una configuracion, que set-property
    escribe con config=): remove-searchpath solo cambia el de la plataforma, y
    "no esta" costaba dos turnos (Hermes, dirigido de la 1.22.0). %s = donde
    esta, como lo dice get-property. }
  SF_CONFIG_PATH_EN_OTRO_GRUPO_FMT =
    ' The project has it in DCC_UnitSearchPath of another group: %s. ' +
    'remove-searchpath changes the group of the platform alone; a value ' +
    'written for one configuration (set-property with config=) goes with ' +
    'delphi_config remove-property name=DCC_UnitSearchPath and that ' +
    'platform= and config=, or set-property with the list you want.';

  SN_CONFIG_NO_PATHS =
    '[CFG-023] The project declares no unit search paths of its own: the ' +
    'compiler finds units through the IDE library path of each platform. ' +
    'A platform added later gets none of that - add-searchpath fixes ' +
    '"unit not found" on one platform only.';

  { paths: VARIAS carpetas en una llamada (1.21.4; la copia de un proyecto
    real pedia 19 llamadas de add-searchpath platform=Win64, una por carpeta
    de un componente). Todo o nada y una escritura; con una sola, los textos
    de siempre (CFG-019..022). }
  SR_CONFIG_PATHS_NO_ES_LISTA =
    '[CFG-126 INVALID_PARAM] "paths" is a LIST of folders: ["..\Lib", ' +
    '"$(BDS)\source\rtl\common"]. One folder goes in "path". Nothing was done.';

  SN_CONFIG_PATHS_NADA_FMT =
    '[CFG-127] With %d folders in one call it is all or nothing: none was ' +
    'added and the .dproj is untouched.';
  { add-unit con paths (W21 de la 1.35): su hermana para las unidades. [cuantas] }
  SN_UNIT_PATHS_NADA_FMT =
    '[CFG-166] With %d units in one call it is all or nothing: none was added, and ' +
    'the .dpr and the .dproj are as they were.';

  { add-resource / remove-resource (W24 de la 1.35: Resources and Images del IDE, medido con dos
    guardados de David). ADDED: [el fichero, su identificador, su tipo, el .dproj, el .dpr, la
    configuracion y la plataforma activas, el .dres] }
  SN_RECURSO_ADDED_FMT =
    '[CFG-167] ADDED %0:s to project %3:s as a resource, as the IDE''s Resources and Images ' +
    'does: its RcItem (name %1:s, type %2:s), {$R *.dres} in %4:s, and for %5:s/%6:s %8:s. ' +
    'msbuild compiles it into %7:s, inside the executable: the program reads it by ' +
    'its name and type (TResourceStream.Create(HInstance, ''%1:s'', RT_RCDATA) for RCDATA).';
  { [la ruta, como quedo en el .dproj] }
  SN_RECURSO_FUERA_POR_LA_RED_FMT =
    '[CFG-179] The project is on a network drive, and there the IDE''s resource compiler (cgrc) does ' +
    'not open a path that goes up (%s): the build will fail with BadPathName. Put the file inside ' +
    'the project''s folder and add it from there (remove-resource this one).';
  { ...lo que se hizo con su despliegue (F23 de la auditoria externa de la 1.35: CFG-167 decia que
    lo anadia cuando ya habia uno de otra clase y no anadia nada). [la clase del que ya estaba] }
  SF_RECURSO_DESPLIEGUE_NUEVO =
    'its deploy entry';
  SF_RECURSO_DESPLIEGUE_YA_FMT =
    'no new deploy entry: one of class %s already ships this file there, left as it is';
  { [el fichero, el .dproj, su identificador] }
  SN_RECURSO_PRESENT_FMT =
    '[CFG-168] %0:s was already a resource of %1:s (name %2:s). Nothing was written.';
  { [el fichero, su identificador, el .dproj] }
  SN_RECURSO_REMOVED_FMT =
    '[CFG-169] REMOVED the resource %1:s (%0:s) from %2:s: its RcItem and %3:s; ' +
    'with no resource left, {$R *.dres} goes from the .dpr (every one, in every branch of a ' +
    'conditional) and its line stays empty, as the IDE leaves it. The file stays on disk.';
  { ...lo que se quito de sus despliegues (F23: CFG-169 decia "its deploy entry" sin haber
    quitado ninguno). [cuantos] }
  SF_RECURSO_DESPLIEGUES_QUITADOS_FMT =
    'its deploy entries (%d)';
  SF_RECURSO_SIN_DESPLIEGUE_PROPIO =
    'no deploy entry of its own (one of another class that ships this file stays)';
  // Una directiva de recursos (la del .dres, o la de un .rc) que en el .dpr solo esta DENTRO de un
  // condicional: el compilador la enlaza solo donde se cumple, y add-resource / add-unit la daban
  // por buena (F22 de la auditoria externa de la 1.35, GPT Astra 6.3: medido, el Release sin el
  // recurso). Por EL lector de directivas (PrimerCondicionalAbierto). [la directiva, el .dpr, el
  // comando]
  SR_DIRECTIVA_SOLO_BAJO_CONDICION_FMT =
    '[CFG-177 DENIED] %0:s is in %1:s only inside a conditional ({$IFDEF}, {$IF}...): the ' +
    'compiler links it only where that condition holds, so what this adds would be missing ' +
    'from the others. Move it out of the conditional (or add one outside it), then run %2:s ' +
    'again. Nothing was written.';
  // ...y la que NO esta: su sitio (tras la linea de la cabecera, o la de la ultima directiva de
  // un .rc) cae dentro de un condicional que se abre en esa misma linea ("program X; {$IFDEF
  // DEBUG}"), y add-resource / add-unit la metian alli con CFG-167 (D08 de la auditoria diferencial
  // de la 1.36.0, GPT Astra 6.3: medido, el Release sin el recurso). [la directiva, el .dpr, el
  // comando]
  SR_DIRECTIVA_SITIO_BAJO_CONDICION_FMT =
    '[CFG-178 DENIED] No safe place for %0:s in %1:s: it goes on the line after the header (or ' +
    'after the last resource directive), and a conditional ({$IFDEF}, {$IF}...) that opens on ' +
    'that line is still open there - the compiler would link it only where that condition ' +
    'holds. Put the conditional on a line of its own (or write the directive outside it), then ' +
    'run %2:s again. Nothing was written.';
  { [el fichero, el .dproj] }
  SN_RECURSO_ABSENT_FMT =
    '[CFG-170] %0:s is not a resource of %1:s (it has no RcItem). Nothing was done.';
  { el nombre o el tipo pedido no es un nombre de recurso (Lsp.Dproj.EsNombreDeRecurso, el juez de
    la puerta del build: W31). [el parametro (name, value), su valor] }
  SR_RECURSO_NO_ES_NOMBRE_FMT =
    '[CFG-171 INVALID_PARAM] %0:s="%1:s" is not a resource name: letters, digits and _ ' +
    '(Resource_1, RCDATA), as the IDE writes them; msbuild copies it as it is into the .rc it ' +
    'generates. Nothing was written.';
  { [el identificador, el .dproj] }
  SR_RECURSO_ID_USADO_FMT =
    '[CFG-172 INVALID_PARAM] %0:s is already the name of another resource of %1:s: give ' +
    'another name=, or none for the next free Resource_<n>. Nothing was written.';
  SR_RECURSO_NEED_PATH =
    '[CFG-173 INVALID_PARAM] Missing "path": the file to add as a resource, or to remove. ' +
    'Nothing was done.';

  { add-jar / remove-jar (V34 de la 1.41): Libraries de una plataforma Android en el IDE.
    [el .jar, el .dproj] }
  SN_JAR_ADDED_FMT =
    '[CFG-181] ADDED %0:s to %1:s, as Libraries > Add of the IDE does (its JavaReference): an ' +
    'Android build puts its classes in classes.dex. Delphi calls them through JNI declarations ' +
    '(Androidapi.JNIBridge), which this does not write.';
  SN_JAR_PRESENT_FMT =
    '[CFG-182] %0:s was already in %1:s. Nothing was written.';
  SN_JAR_REMOVED_FMT =
    '[CFG-183] REMOVED %0:s from %1:s: its JavaReference. The file stays on disk.';
  { [el .jar, el .dproj, los que tiene] }
  SR_JAR_NO_ESTA_FMT =
    '[CFG-184 NOT_FOUND] %0:s is not a .jar of %1:s, which has: %2:s. Nothing was done.';
  SR_JAR_NO_ES_JAR_FMT =
    '[CFG-185 INVALID_PARAM] add-jar takes a .jar with Java classes, and %s is not one. Nothing was ' +
    'done.';
  SR_JAR_MISSING_FMT =
    '[CFG-186 NOT_FOUND] %s does not exist.' + SF_RUTA_NO_EXISTE_SALIDA + ' Nothing was done.';
  { [el .dproj] }
  SR_JAR_SIN_ANDROID_FMT =
    '[CFG-187 INVALID_PARAM] %s is not an Android application, and a .jar goes only into one: ' +
    'add-platform platform=Android64 first (not in a package). Nothing was done.';
  SR_JAR_NEED_PATH =
    '[CFG-188 INVALID_PARAM] Missing "path": the .jar to add, or to remove. Nothing was done.';

  SN_CONFIG_PATHS_ADDED_FMT =
    '[CFG-128] ADDED %d folder(s) to the search path of %s: %s.%s The ' +
    'PropertyGroups of the platform were created the way the IDE would ' +
    'if they did not exist; one backup of the .dproj in __delphi-patch. ' +
    'Verify with delphi_build {platform:"%s"}.';

  SF_CONFIG_PATHS_YA_ESTABAN_FMT =
    ' Already in it: %s.';

  SN_CONFIG_PATHS_REMOVED_FMT =
    '[CFG-129] REMOVED %d folder(s) from the search path of %s: %s.%s ' +
    'Backup of the .dproj in __delphi-patch.';

  SF_CONFIG_PATHS_NO_ESTABAN_FMT =
    ' Not in it: %s.';

  // ---- delphi_config: deployment files ----

  SP_CONFIG_REMOTEDIR =
    'add-deployfile: target folder relative to deployment root (IDE''s ' +
    'Remote Path). Default: next to the binary; .so on Android: apk''s ' +
    'library\lib\<abi>\. No absolute paths, no "..".';

  SR_CONFIG_DEPLOY_NEED_PATH =
    '[CFG-096 INVALID_PARAM] Missing "path": the file that must travel ' +
    'with the deployment (e.g. the native library a component loads at ' +
    'runtime). If your tool schema has neither "path" nor "remotedir", ' +
    'the server was updated after you connected: reconnect the MCP ' +
    'session to receive the new schema.';

  SR_CONFIG_DEPLOY_NOT_FILE_FMT =
    '[CFG-025 INVALID_PARAM] "%s" is a folder. add-deployfile takes FILES, one ' +
    'per call.';

  SR_CONFIG_DEPLOY_MISSING_FMT =
    '[CFG-026 NOT_FOUND] The file "%s" does not exist on the server. ' +
    'Locate it with delphi_list (library zone) before adding it.';

  SR_CONFIG_REMOTEDIR_CHARS =
    '[CFG-027 INVALID_PARAM] remotedir must be a simple relative folder (no ' +
    '"..", no ":", no leading slash and no special characters), e.g. ' +
    'MyApp\lib\.';

  SN_CONFIG_DEPLOY_ADDED_FMT =
    '[CFG-028] ADDED to the deployment of %s, configuration %s only (each ' +
    'one deploys its own list: config= adds it to another): "%s" -> %s%s, in the ' +
    'project (its Deployment section, what the IDE''s Deployment Manager ' +
    'writes) and in its .deployproj (what msbuild deploys). %sBackups in ' +
    '__delphi-patch. To ' +
    'actually deploy you need an IDE CONNECTION PROFILE: delphi_build ' +
    'target=Deploy platform=%s takes profile=, else the project''s, else ' +
    'the one the IDE keeps for that platform - with none of them it is ' +
    'refused before building (BUILD-058), even for Win32 (only a Windows ' +
    'BT_BuildType=AppStore package takes none, as in the IDE). The IDE keeps the ' +
    'file, as it is in the Deployment section it regenerates the ' +
    '.deployproj from.';

  SF_CONFIG_DEPLOY_GENERATED =
    'The project had no deployment manifest: the standard one (the ' +
    'binary) was generated before adding the file.';

  SN_CONFIG_DEPLOY_PRESENT_FMT =
    '[CFG-029] "%s" already travels in the deployment of %s (%s). Nothing ' +
    'to change.';

  SN_CONFIG_DEPLOY_REMOVED_FMT =
    '[CFG-030] REMOVED "%s" from the deployment of %s (entries removed: %d ' +
    'in the project, %d in its .deployproj). Backups in __delphi-patch.';

  { view section=deploy: lo que el .deployproj despliega y el proyecto no
    lista (1.22.2) }
  SN_CONFIG_DEPLOY_SOLO_MANIFIESTO =
    '[CFG-144] deployFilesOnlyInManifest: files ADDED to the .deployproj ' +
    '(class File) that the project does not list (a manifest written by hand, or by ' +
    'add-deployfile before 1.22.2): msbuild deploys them, but the IDE drops ' +
    'them when it regenerates the .deployproj. add-deployfile adds them to ' +
    'the project.';

  { add-deployfile en un .dproj sin <BorlandProject>, donde va la seccion
    Deployment del IDE (1.22.2) }
  SR_CFG_DEPLOY_SIN_BORLANDPROJECT_FMT =
    '[CFG-143 INVALID_PARAM] %s has no <BorlandProject> (in ' +
    '<ProjectExtensions>), where the IDE keeps the files a project ' +
    'deploys: it was not written by the IDE. Open it in the IDE, which ' +
    'completes it, or create the project with delphi_create. Nothing was ' +
    'written.';

  SN_CONFIG_DEPLOY_ABSENT_FMT =
    '[CFG-031] "%s" is not in the deployment of %s. See the entries with ' +
    'command=view.';

  SN_CONFIG_NO_DEPLOYPROJ =
    '[CFG-032] The project lists no deployment files yet (its Deployment ' +
    'section, the IDE''s Deployment Manager): add-deployfile adds one there ' +
    'and in the .deployproj msbuild deploys from, which it writes if ' +
    'missing. Note that RUNNING a deployment needs an IDE connection ' +
    'profile on this machine - profile=, the project''s, or the one the IDE ' +
    'keeps for the platform: with none, delphi_build target=Deploy refuses ' +
    'it (BUILD-058) even for Win32 (only a Windows BT_BuildType=AppStore ' +
    'package takes none, as in the IDE).';

  // ---- project units (Lsp.ProjectUnits: add-unit / remove-unit / create / delete / move) ----

  SR_UNIT_NEED_PROJECT =
    '[CFG-097 INVALID_PARAM] Missing "project": the .dproj (or .dpr / ' +
    '.dpk) of the project.';

  SR_UNIT_PROJECT_EXT_FMT =
    '[CFG-033 INVALID_PARAM] "%s" is not a project (.dproj, .dpr or .dpk).';

  SR_UNIT_NO_DPR_FMT =
    '[CFG-034 NOT_FOUND] The main source of the project does not exist ' +
    '(%s); units are registered in the .dpr (uses) or in the .dpk ' +
    '(contains), and without it there is no project.';

  SR_UNIT_NEED_PATH =
    '[CFG-098 INVALID_PARAM] Missing "path": the .pas unit (or .rc) to register ' +
    'or remove; add-unit takes "paths" too, a list of them. If your client does not show the parameter, reconnect ' +
    'the MCP session (the server was updated).';

  SR_UNIT_PAS_MISSING_FMT =
    '[CFG-035 NOT_FOUND] %s does not exist.' + SF_RUTA_NO_EXISTE_SALIDA +
    ' To create a new unit use delphi_create kind=unit (or form-vcl / ' +
    'form-fmx).';

  SR_UNIT_NOT_PAS_FMT =
    '[CFG-036 INVALID_PARAM] "%s" is not a .pas unit: path is the unit''s .pas ' +
    'file, extension included (a unit already in the project, also as delphi_config ' +
    'command=view section=units lists its "file"), or a .rc resource script. Nothing ' +
    'was done.';

  SR_UNIT_NO_HEADER_FMT =
    '[CFG-037 DENIED] %s has no "unit X;" header - it is not a Delphi ' +
    'unit.';

  { La cabecera existe pero su nombre no es un nombre de unit. Se dice la
    causa real en vez de "no tiene cabecera". Hasta el censo del 4-oct-2026
    se negaba tambien uno con acentos, que el compilador acepta (medido el
    23-sep, RAD Studio 13: "unit UArticulos;" con su i acentuada compila y
    enlaza) y que los analizadores del servidor no sabian leer en ~40
    sitios: ahora todos leen EL identificador (Lsp.Pascal). }
  SR_UNIT_HEADER_NONASCII_FMT =
    '[CFG-038 DENIED] The header of %s says "unit %s;", and that is not a ' +
    'unit name: a Pascal identifier (an ASCII letter, _ or any non-ASCII ' +
    'character, then also digits), or several joined by dots. Fix the header ' +
    'with delphi_edit (renaming the file with delphi_move does not touch it).';

  SR_UNIT_HEADER_MISMATCH_FMT =
    '[CFG-039 DENIED] The header says "unit %s;" but the file is named ' +
    '%s. In Delphi they must match; fix one of the two with delphi_edit ' +
    '/ delphi_move.';

  SR_UNIT_NO_USES_FMT =
    '[CFG-040 DENIED] I cannot find the units clause (uses / contains) ' +
    'of %s.';

  { Un proyecto del camino que no se puede LEER mientras se busca si lista
    una unit (move / delete): salia el SYS-028 pelado y parecia un intento
    de escribirlo (decima revision). El resultado es el de la causa. }
  SR_PROYECTO_NO_LEIDO_AL_BUSCAR_FMT =
    '[CFG-111 DENIED] %s could not be read while checking whether it lists ' +
    'the unit %s - nothing was touched. %s';

  SN_UNIT_ADDED_FMT =
    '[CFG-041] ADDED unit %s (%s) to project %s: %s clause of %s + ' +
    'DCCReference in the .dproj. Backups in __delphi-patch.';

  SN_UNIT_ADDED_FORM_FMT =
    '[CFG-042] ADDED unit %s (%s) with its form %s: %s to project %s: %s ' +
    'clause of %s%s + DCCReference in the .dproj. Backups in ' +
    '__delphi-patch.';

  SN_UNIT_CREATEFORM =
    ' [CFG-043] + Application.CreateForm';
  { autocreate=no: que no lo crea se dice, no se deja a la ausencia de CFG-043 (Hermes,
    dirigido de la 1.29: "se cumple pero la respuesta no lo dice; hay que leer el .dpr") }
  SN_UNIT_SIN_CREATEFORM =
    ' [CFG-155] without Application.CreateForm (autocreate=no): your code creates it';

  SN_UNIT_PRESENT_FMT =
    '[CFG-044] Unit %s was already in %s. Nothing to change (.dproj ' +
    'entry refreshed).';

  { W20 de la 1.35: un .rc en el build, como lo pone el IDE (medido con el suyo el 18-dic-2026:
    la directiva R con el .res y el .rc tras la cabecera del .dpr, y su RcCompile en el .dproj).
    [el .rc, el proyecto, la directiva, el .dpr, el .res] }
  SN_UNIT_RC_ADDED_FMT =
    '[CFG-159] ADDED %0:s to project %1:s as the IDE does: %2:s in %3:s and its ' +
    'RcCompile in the .dproj; msbuild compiles it to %4:s. Backups in __delphi-patch.';
  { [el .rc, el proyecto] }
  SN_UNIT_RC_PRESENT_FMT =
    '[CFG-160] %0:s was already in %1:s (its directive and its RcCompile). Nothing ' +
    'changed.';
  { [el .rc, el proyecto, el .dpr] }
  SN_UNIT_RC_REMOVED_FMT =
    '[CFG-161] REMOVED %0:s from project %1:s: its directive in %2:s and its ' +
    'RcCompile in the .dproj. The file stays on disk. Backups in __delphi-patch.';
  { [el .rc, el proyecto] }
  SN_UNIT_RC_ABSENT_FMT =
    '[CFG-162] %0:s is not in %1:s (no directive and no RcCompile for it). Nothing ' +
    'changed.';
  { un paquete: como el IDE le pone un .rc no esta medido, y no se imita. [el .rc, el .dpk] }
  SR_UNIT_RC_PAQUETE_FMT =
    '[CFG-163 DENIED] %1:s is a package: how the IDE adds %0:s to one is not ' +
    'measured here, so it is not guessed. Add it in the IDE. Nothing was done.';
  { [el .dpr] }
  SR_UNIT_RC_SIN_CABECERA_FMT =
    '[CFG-164 DENIED] %s has no "program X;" or "library X;" header: there is no ' +
    'place to put the directive of the .rc where the IDE does. Nothing was done.';
  { [el .rc] }
  SR_UNIT_RC_MISSING_FMT =
    '[CFG-165 NOT_FOUND] %s does not exist.' + SF_RUTA_NO_EXISTE_SALIDA +
    ' Create the .rc first (delphi_textedit create=true).';
  { Un .rc cuya ruta (como la escribe el .dpr) lleva una comilla: dcc lee la directiva $R
    solo hasta la primera, doblada o no (revisor del paisaje de la 1.35, medido: E1026 con la
    .res cortada), y no hay forma de escribirla. }
  SR_UNIT_RC_COMILLA_FMT =
    '[CFG-174 DENIED] %0:s cannot be added to %1:s: its path as the project writes it, ' +
    '"%2:s", has a quote, and the compiler reads the {$R} directive only up to the first ' +
    'one (E1026, file not found). Rename the file or its folder without the quote.';
  { La .res que saldria del .rc es la de otra cosa del MISMO build (Lsp.Dproj.BuildResourceFiles): la
    de version o la de otro .rc del mismo nombre. msbuild las deja todas en la carpeta del proyecto y
    una pisa a la otra sin un error (revisores de la 1.35, medido: sin MAINICON ni VERSIONINFO, o sin
    la tabla de cadenas de uno de los dos .rc, con el build en success). }
  SR_UNIT_RC_RES_CHOCA_FMT =
    '[CFG-175 DENIED] %0:s cannot be added to %1:s: msbuild compiles a .rc to a .res with the .rc''s ' +
    'name in the project''s folder, %2:s, and %3:s. One would overwrite the other and its resources ' +
    'would be lost with no error. Rename the .rc.';
  SF_UNIT_RC_RES_DE_VERSION =
    'that is the project''s own .res, the one {$R *.res} reads (its icon, manifest and version)';
  SF_UNIT_RC_RES_DE_OTRO = 'another .rc of the project already compiles to it';

  { Estaba en la uses por el NOMBRE, sin clausula in: antes "ya estaba, nada
    que cambiar" y el build en F2613 porque dcc no encuentra una unit de otra
    carpeta sin la ruta. Medido 2026-09-23 (Hermes, bateria 1.2). }
  SN_UNIT_COMPLETED_FMT =
    '[CFG-045] COMPLETED the entry of unit %s in the uses of %s: it was ' +
    'there by name but WITHOUT an in clause, and without it dcc does not ' +
    'find a unit in another folder (F2613). It is now "%s in ''%s''" + ' +
    'DCCReference in the .dproj. Backup in __delphi-patch.';

  { Un form cuya unidad no declara la variable global de su clase (revisor de la 1.38: se escribia el CreateForm
    con el Name del designer y el proyecto dejaba de compilar, E2003). [la unidad, la clase] }
  SN_UNIT_SIN_VARIABLE_FMT =
    '[CFG-180] Application.CreateForm was NOT written: %s declares no variable of %s in its interface, ' +
    'and the line would not compile. Your code creates the form, or declare the variable and add the unit again.';
  SN_UNIT_NO_RUN_ANCHOR =
    '[CFG-046] There is no Application.Run nor any other CreateForm in ' +
    'the .dpr: create the form instance where it belongs (delphi_edit).';

  { La raiz de un designer que se registra y que ningun juez supo decir
    (Lsp.ProjectUnits.JuzgaRaizDeDiseno): se escribe como una form, y se dice
    por que. Antes se adivinaba por una lista de nombres y un sufijo. }
  SN_UNIT_RAIZ_SIN_JUEZ_FMT =
    '[CFG-122] NOTE: what the root class %s is for the IDE (a form, a frame ' +
    'or another module) could not be judged: %s. It was registered as a ' +
    'form, with no DesignClass in the .dproj; a frame takes no ' +
    'Application.CreateForm in the .dpr.';
  SF_UNIT_RAIZ_CORTE_FMT =
    'its chain of ancestors reaches no form, frame or module the server can ' +
    'see (for the server it ends at %s: neither its unit, the engine of its ' +
    'project nor the table of installed classes says more)';

  SN_UNIT_NO_ITEMGROUP =
    '[CFG-047] The .dproj has no ItemGroup to hang the DCCReference on; ' +
    'the IDE will complete it when it opens the project (MSBuild ' +
    'compiles anyway through the uses).';

  { el fichero que si se escribio, .dpr o .dpk: decia ".dpr" tambien de un
    paquete (visto en vivo el 8-nov-2026) }
  SN_UNIT_NO_DPROJ_FMT =
    '[CFG-048] The project has no .dproj: only %s was updated.';

  { add-requires: la clausula requires de un paquete, lo que el IDE ofrece tras
    un build con W1033. Un paquete por su cabecera, como lo compila dcc: un
    programa en un .dpk recibia un requires y dejaba de compilar (A30). }
  SR_REQUIRES_NOT_PACKAGE_FMT =
    '[CFG-049 INVALID_PARAM] %s is not a package (its source does not start ' +
    'with "package"): the requires clause only exists in packages.';
  SR_REQUIRES_BAD_NAME_FMT =
    '[CFG-050 INVALID_PARAM] "%s" is not a package name (a Pascal identifier, ' +
    'dots allowed, as in the IDE: vcl, dbrtl, fmx, IndyCore).';
  SR_REQUIRES_NEED_NAMES =
    '[CFG-051 INVALID_PARAM] Missing "requires": the package names to add, ' +
    'separated by ; (the ones requiresSuggested from the build named).';
  SN_REQUIRES_PRESENT_FMT =
    '[CFG-052] All those packages were already in the requires of %s. ' +
    'Nothing to change.';
  SN_REQUIRES_ADDED_FMT =
    '[CFG-053] ADDED to the requires of %s: %s. The clause is now: %s. ' +
    'Compile again: the units of those packages stop being duplicated ' +
    'inside yours. Backup in __delphi-patch.';
  { ...y su .dproj, como lo escribe el IDE: una DCCReference al .dcp de cada
    requires (B7 de la 1.29: entraba solo en el .dpk). Ya en el requires y sin
    la suya en el .dproj, se le pone y se dice. }
  SN_REQUIRES_EN_DPROJ_FMT =
    '[CFG-153] Those packages were already in the requires of %s; its .dproj ' +
    'now references them too, as the IDE writes it: %s. Backup in __delphi-patch.';
  { ...y con CFG-053, lo que recibio el .dproj: se escribia callado (visto en
    vivo el 8-nov-2026; add-unit si lo dice) }
  SN_REQUIRES_DPROJ_TAMBIEN_FMT =
    '[CFG-154] Its .dproj references them too, as the IDE writes it: %s.';

  { adduses de delphi_edit (David, 2026-09-23): la unit entra en el uses de
    OTRA unit y la clausula la escribe el motor. }
  SR_ADDUSES_NOT_PAS_FMT =
    '[USES-002 INVALID_PARAM] adduses is for units (.pas) and programs ' +
    '(.dpr, library units); %s is not one of them. A unit of a package ' +
    'goes into its contains with delphi_config command=add-unit, and ' +
    'another package''s units with command=add-requires.';
  { adduses en un .dpr (11.6, David 10-oct-2026): solo unidades de biblioteca }
  SR_ADDUSES_UNIDAD_DEL_PROYECTO_FMT =
    '[USES-021 INVALID_PARAM] %s is a unit of this project (its .pas is ' +
    '%s, in the project''s folder): add it with delphi_config command=add-unit, which ' +
    'writes its in ''...'' path and registers the DCCReference in the ' +
    '.dproj. adduses in a .dpr is for library units (no path). Nothing ' +
    'was written.';
  SN_ADDUSES_CREADA_PROGRAMA =
    ' [USES-022] The program had no uses: created right after its header.';
  SR_ADDUSES_NEED_NAMES =
    '[USES-003 INVALID_PARAM] Missing "adduses": the unit names to add, ' +
    'separated by ; (System.SysUtils;UCustomer).';
  SR_ADDUSES_BAD_NAME_FMT =
    '[USES-004 INVALID_PARAM] "%s" is not a unit name (a Pascal identifier, ' +
    'dots allowed: System.SysUtils, Modules.API).';
  SR_ADDUSES_BAD_SECTION_FMT =
    '[USES-005 INVALID_PARAM] "section"="%s" is not valid: interface or ' +
    'implementation (implementation by default, which is where a new ' +
    'unit goes unless one of its types is used in the interface).';
  SR_ADDUSES_NO_FILE_FMT =
    '[USES-006 NOT_FOUND] %s does not exist.' + SF_RUTA_NO_EXISTE_SALIDA;
  SR_ADDUSES_NO_SECTION_FMT =
    '[USES-007 DENIED] I cannot find the %s section in %s (a unit has ' +
    'interface and implementation; if the file is not a unit, edit its ' +
    'uses with old/new).';
  SN_ADDUSES_IN_OTHER_FMT =
    ' [USES-008] Already in %s, and a unit cannot go in both sections ' +
    '(E2004): %s.';
  SN_ADDUSES_PRESENT_OTHER_FMT =
    '[USES-009] Nothing to write: %s is already in the %s uses of %s, ' +
    'and a unit cannot go in both sections (E2004 Identifier ' +
    'redeclared). If you want it in the other one, remove it first with ' +
    'removeuses.';
  SN_ADDUSES_PRESENT_FMT =
    '[USES-010] Already there: %s in the %s uses of %s. Nothing to write.';
  SN_ADDUSES_SOME_PRESENT_FMT =
    ' [USES-011] Already there: %s.';
  SN_ADDUSES_CREATED_FMT =
    ' [USES-012] The %s section had no uses: created right after the section ' +
    'keyword.';
  { adduses sin section en la unidad de un form: las que el IDE pone en la interfaz al
    guardarlo (la cadena de la clase de un componente; W12 de la 1.35, medido con David)
    van alli, no a la implementacion. Delante de la respuesta de esa seccion.
    [las unidades, el .pas] }
  SN_ADDUSES_LAS_PIDE_EL_FORM_FMT =
    '[USES-029] No section given: %s goes to the interface uses, not the ' +
    'implementation: the form of %s has components whose class line is declared ' +
    'there, and the IDE puts it in the interface when it saves the form (in both ' +
    'sections a unit is E2004). ';
  SN_ADDUSES_ADDED_FMT =
    '[USES-013] ADDED to the %s uses of %s: %s.%s%s Backup in ' +
    '__delphi-patch.'#10 +
    'The clause is now (re-read from disk):'#10 +
    '%s';

  { removeuses: la inversa de adduses. }
  SR_REMOVEUSES_NOT_PAS_FMT =
    '[USES-014 INVALID_PARAM] removeuses is for units (.pas) and programs ' +
    '(.dpr, library units); %s is not one of them. A unit of a package ' +
    'comes out of its contains with delphi_config command=remove-unit.';
  { removeuses en un .dpr (D8 de la auditoria de la 1.20.1: adduses metia una
    unidad de biblioteca y nada la sacaba): una del PROYECTO, no }
  SR_REMOVEUSES_UNIDAD_DEL_PROYECTO_FMT =
    '[USES-025 INVALID_PARAM] %s is a unit of this project (%s): take it ' +
    'out with delphi_config command=remove-unit, which also removes its ' +
    'CreateForm and its DCCReference in the .dproj. removeuses in a .dpr ' +
    'is for library units (no path). Nothing was written.';
  SR_REMOVEUSES_NEED_NAMES =
    '[USES-015 INVALID_PARAM] Missing "removeuses": the unit names to remove, ' +
    'separated by ; (UCustomer;UOther).';
  SN_REMOVEUSES_NO_CLAUSE_FMT =
    '[USES-016] The %s section of %s has no uses: nothing to remove.';
  SN_REMOVEUSES_ABSENT_FMT =
    '[USES-017] Not there: %s in the %s uses of %s. Nothing to write.';
  SN_REMOVEUSES_SOME_ABSENT_FMT =
    ' [USES-018] Not there: %s.';
  { ...y si lo que no esta vive en la OTRA seccion, se dice cual (Hermes,
    1.18.0: sin section, con el uses solo en interface, USES-016 costaba un
    turno; USES-017 y USES-018 son el mismo caso con clausula). }
  SN_REMOVEUSES_EN_LA_OTRA_FMT =
    ' [USES-024] %s is in the %s uses: pass section=%s.';
  SN_REMOVEUSES_GONE_FMT =
    '[USES-019] (the %s section is left without a uses clause: it was ' +
    'removed entirely)';
  SN_REMOVEUSES_REMOVED_FMT =
    '[USES-020] REMOVED from the %s uses of %s: %s.%s Backup in ' +
    '__delphi-patch.'#10 +
    'The clause is now (re-read from disk):'#10 +
    '%s';

  SN_UNIT_REMOVED_FMT =
    '[CFG-054] REMOVED unit %s from project %s (%s%s%s). The file %s is ' +
    'still on disk; delete it with delphi_delete if you no longer want ' +
    'it. Backups in __delphi-patch.';

  { ...y la ruta que se dio no existe: la unidad se encontro por su NOMBRE; la
    de arriba decia "still on disk" de un fichero que no estaba (punto 8 de
    la 1.18.2: removeuses en un .dpr remite aqui, y el agente pone la ruta) }
  SN_UNIT_REMOVED_SIN_FICHERO_FMT =
    '[CFG-112] REMOVED unit %s from project %s (%s%s%s). There is no file %s: ' +
    'the unit was found by its name. Backups in __delphi-patch.';

  { ...y el proyecto la listaba por OTRA ruta que SI existe: CFG-112 negaba un
    fichero que estaba en disco y no decia cual se quito (M5 de los revisores
    de cierre). %s = unidad, .dpr, donde, CreateForm, DCCReference, la ruta
    dada, la que listaba el proyecto. }
  SN_UNIT_REMOVED_OTRA_RUTA_FMT =
    '[CFG-113] REMOVED unit %s from project %s (%s%s%s). There is no file %s, ' +
    'but the project listed the unit as %s, and THAT file is still on disk; ' +
    'delete it with delphi_delete if you no longer want it. Backups in ' +
    '__delphi-patch.';

  SN_UNIT_REMOVED_GONE_FMT =
    '[CFG-055] REMOVED unit %s from project %s (%s%s%s). The file %s ' +
    'goes to the trash with this same delete. Backups in __delphi-patch.';

  { ...y la entrada quitada cae FUERA de lo que esta sesion puede leer: nada se
    abre alli (ni se dice si existe), la entrada se va del proyecto tal como la
    listaba - lo que BUILD-050 pide para una <DCCReference> de fuera
    (21-oct-2026). %s = unidad, .dpr, donde, CreateForm, DCCReference, la
    entrada como la listaba el proyecto (se juzga sobre ella desde K6 del
    cierre de la 1.32.0: decia "the path given" de una que el agente no dio) }
  SN_UNIT_REMOVED_FUERA_FMT =
    '[CFG-125] REMOVED unit %s from project %s (%s%s%s). The project listed ' +
    'it as %s, which lies outside what this session can read: nothing was opened there, ' +
    'the entry is simply gone from the project (the compiler will look the ' +
    'unit up by name in the search and library paths, as the IDE does). ' +
    'Backups in __delphi-patch.';

  SN_UNIT_ABSENT_FMT =
    '[CFG-056] Unit %s is not in project %s. See the units with ' +
    'command=view.';

  // CFG-057 (los ficheros del proyecto que un RENAME de unit no podia
  // reescribir) se retiro en la 1.23 (V19): ya ninguna tool renombra una unit

  SR_BUILD_SDK_NAME_FMT =
    '[BUILD-026 INVALID_PARAM] sdk "%s" is not an SDK name: only letters, ' +
    'digits, ".", "-" and "_" (for example zorin18.sdk), no folder.';

  SN_UNIT_RENAMED_FMT =
    '[CFG-058] RE-POINTED unit %s (%s) -> %s (%s) in project %s (%s ' +
    'clause + DCCReference in the .dproj).';

  // FILE-035, FILE-002 y FILE-003 (los proyectos que la mudanza re-apuntaba o
  // que no la listaban, y la copia que ninguno lista) y FILE-004 (un proyecto
  // fuera de la jaula) se retiraron en la 1.23 (V19): mover, copiar o borrar
  // no toca ningun proyecto; lo que apunta fuera lo dicen MOVE-023 y FILE-046

  SR_MOVE_COPY_FROM_TRASH =
    '[MOVE-003 DENIED] Not copy=true from the trash: to recover a copy ' +
    'MOVE it out (delphi_move without copy), which is what a restore ' +
    'does.';

  SR_COPIA_DENTRO_DE_SI_FMT =
    '[MOVE-009 INVALID_PARAM] "%s" is inside "%s": a folder is not copied or ' +
    'moved inside itself (it would copy without end). Choose a ' +
    'destination outside it.';

  // MOVE-004 (copiar una carpeta con un proyecto: "un proyecto nunca vive en
  // dos sitios") se retiro en la 1.23 (V19): un proyecto se copia como
  // cualquier carpeta, como el operador; era una regla de NUESTRO flujo de
  // promocion, no del producto (David, 17-oct-2026)

  SR_MOVE_COPIA_GIT_FUERA_FMT =
    '[MOVE-022 DENIED] The repository in "%s" keeps its %s at "%s", outside ' +
    'what you are copying, so the copy would share it with that place. A ' +
    'repository is copied whole, its git included, only when its git stays ' +
    'inside the copy: copy the folder that holds it all (the main repository, ' +
    'for a worktree or a submodule), or copy what you need from it without ' +
    'its .git.';
  SF_MOVE_GIT_METADATOS = 'git metadata';
  SF_MOVE_GIT_ARBOL = 'working tree (core.worktree)';
  SF_MOVE_GIT_DETRAS_DE_ENLACE = 'git metadata, reached through a link,';

  SP_MOVE_COPY =
    'true = COPY instead of move: source untouched, only READABLE needed ' +
    '(your roots, ReadOnlyRoots, the library zone). Plain copy, no ' +
    'read-only attribute. Links copied only if you can read behind them; ' +
    'a knowledge vault and the source''s trash skipped. A project copies ' +
    'like any folder; a repository whole with its git only if its git ' +
    'stays inside. Refused for anything inside the trash.';

  { Una carpeta que no se pudo llevar a la papelera por otra cosa que un
    bloqueo (una ruta demasiado larga para la papelera...): FILE-036 lo
    atribuia todo a "algo la tiene abierta" (septima revision). }
  SR_FILE_CARPETA_NO_MOVIDA_FMT =
    '[FILE-041 DENIED] I have NOT deleted "%s" and I have NOT touched ' +
    'ANYTHING: moving it to the trash failed (%s). The contents are still ' +
    'INTACT in place.';

  { ColocaProducto (Lsp.Puertas) mueve y borra el producto que coloca: solo uno
    NUESTRO - de la temporal del servidor, o ya en la carpeta del destino,
    la que aprueba la puerta. Otro es un fallo de quien llama (revisor de P4,
    9-oct-2026). }
  SR_COLOCA_PRODUCTO_AJENO_FMT =
    '[FILE-042 INTERNAL] %s is not a file this server made (its temp, or ' +
    'the destination''s own folder), so it is not moved over %s. Nothing ' +
    'was written.';

  SR_FILE_DELETE_LOCKED_FMT =
    '[FILE-036 DENIED] I have NOT deleted "%s" and I have NOT touched ' +
    'ANYTHING: something has the folder open and moving it as a whole ' +
    'failed (%s). The contents are still INTACT in place; there is no ' +
    'half copy in the trash to confuse you. It is usually a .exe from an ' +
    'earlier build still running, the IDE with the project open, or a ' +
    'git process. Close whatever is locking it and retry. (I do not kill ' +
    'processes on this machine: someone may be working on the other ' +
    'side.)';

  // FILE-005 (lo que ya se habia aplicado antes del fallo), FILE-006 (el
  // designer que viajaba con la unit) y FILE-043 (la puerta negaba ese
  // designer) se retiraron en la 1.23 (V19): cada fichero viaja por su nombre,
  // y un move o un borrado son todo o nada

  // ---- delphi_diagnostics ----

  { junto a su "project" cuando solo es el mas cercano (Lsp.Session.ProyectoSoloPorCercania) }
  SN_DIAG_PROYECTO_CERCANO =
    '[LSP-062] That project does not list this unit nor searches its folder: it is only the nearest one, and ' +
    'its settings were used to judge the unit. A project that uses it may judge it differently.';

  { mas de TOPE_DIAGNOSTICOS (Mcp.Tools.DelphiExtra). %0:d los que van, %1:d todos }
  SN_DIAG_CORTADOS_FMT =
    '[LSP-068] diagnostics shows %0:d of the %1:d: errors before warnings, warnings before hints. One error often ' +
    'brings many of the others: correct these and ask again.';

  { Lo que el motor no publica al mirar una unidad: el error de dentro de un include suyo (Fable, medido el
    24-dic-2026: cuerpo.inc con un nombre sin declarar, 0 errores en la unidad y E2003 en el build). Solo los
    que traen codigo: los de solo directivas (jvcl.inc) estan en todas las unidades de una libreria. [los ficheros] }
  SN_DIAG_INCLUDES_FMT =
    '[LSP-066] An error inside an include is not here: the engine does not publish it (%s). delphi_build ' +
    'does give it.';

  { Todos los errores de un fichero son E2250 y ninguno mas (B de la 1.29.4,
    medido el 26-nov): es lo que dice el compilador de una llamada cuyo
    argumento no compila - un metodo anonimo dado a TThread.Queue, TTask.Run -,
    y una unidad USADA que no compila en su interface lo provoca sin que la raiz
    salga en este fichero (Hermes: 1.145 E2250 mientras editaba varias unidades).
    La regla "solo E2250" es nuestra y declarada; el juez de verdad es
    delphi_build, que la nota nombra. }
  SN_DIAG_SOLO_E2250 =
    '[LSP-055] Every error here is E2250 and nothing in this file explains it. ' +
    'The compiler says that of a call whose argument does not compile (an ' +
    'anonymous method given to TThread.Queue, TTask.Run...), and the root can be ' +
    'in a unit this one uses that does not compile in its interface, which this ' +
    'answer does not show: delphi_build of the project, or delphi_diagnostics of ' +
    'the units it uses, shows it.';

  SF_DIAG_IN_PROGRESS =
    '{"status":"in-progress","note":"The lint is still running in the ' +
    'LSP (large units take more than a minute the first time). Call ' +
    'delphi_diagnostics again with the same file: the lint does NOT ' +
    'restart while the file does not change, and the next call returns ' +
    'the result."}';

  // ---- delphi_styles ----

  SD_STYLES =
    'FMX STYLES of a project, by StyleName, in text .style files. ' +
    'command=view: styles of a file (class, lines, parts). ' +
    'get: one style whole. set: change or add ONE property of a style or ' +
    'of a part in it (child=background/text), written as FMX''s own ' +
    'writer stores it; refused if FMX would ignore it on load or could ' +
    'not load the style with it. clone: copy under a new StyleName (to ' +
    'add a variant). delete: whole style by StyleName, or with child one ' +
    'part and its content. insert: new part (classname, its StyleName in ' +
    'name, props), last inside the part named in child, or inside the ' +
    'style without child, or a new style without style (starts the file too); refused like set. lint: duplicated StyleNames; ' +
    'StyleLookup values in the project''s .fmx/.pas that NO style ' +
    'defines; design tokens missing in a theme of a *Tokens.ini; .rc ' +
    'entries with missing file; what FMX ignores or cannot load (a class FMX lacks); colors ' +
    'with fewer than 8 hex digits (FMX loads them transparent). build: ' +
    'each text .style of the folder to .bin.style (what an app embeds; ' +
    'embedded TEXT loads but does not resolve StyleLookup); folder''s .rc ' +
    'to .res (one .rc per folder). Edits keep encoding, leave a ' +
    '__delphi-patch copy (way back).';

  SP_STYLES_PATH =
    'Text .style file; lint/build: styles FOLDER (a file there stands ' +
    'for its folder). Binary styles (FMX_STYLE / .bin.style): refused ' +
    'for editing; edit the text one, then build.';

  SR_STYLES_NEED_PATH =
    '[STYLE-030 INVALID_PARAM] Missing "path": the text .style ' +
    '(view/get/set/clone/delete/insert) or the styles folder (lint/build). If your ' +
    'client does not show the parameter, reconnect the MCP session (the ' +
    'server was updated).';

  SR_STYLES_MISSING_FMT =
    '[STYLE-001 NOT_FOUND] %s does not exist. Locate the styles with ' +
    'delphi_list pattern=*.style; command=insert without style= starts a new one.';

  SR_STYLES_NEED_FILE =
    '[STYLE-002 INVALID_PARAM] view/get/set/clone/delete/insert need ONE text ' +
    '.style file - not a folder, not a file of another kind (delphi_list ' +
    'pattern=*.style lists them).';
  // ...detras, de una CARPETA que lleva estilos: los nombra y dice que build la
  // toma para lo que se incrusta en la app (banco de descripciones, 9-dic-2026:
  // "genera la version que se embebe" de una carpeta, view sobre ella, STYLE-002
  // y nunca build; con "lint and build take the folder" el modelo elegia lint,
  // 2 de 5 a 0 de 5, 10-dic). Un FRAGMENTO del STYLE-002 de siempre (un codigo,
  // una constante). %s = sus .style (Lsp.Guard.FicherosDeLaCarpeta)
  SF_STYLES_EN_LA_CARPETA_FMT =
    ' In it: %s. The folder itself goes to build (the .bin.style and .res ' +
    'an app embeds) or lint.';

  { lint/build con un FICHERO: su carpeta, como en la 1.6.2 (documentado:
    "a file is accepted too"), pero DICIENDOLO. La quinta revision lo cambio
    por un rechazo (STYLE-038, retirado) que rompia a quien lo usaba. }
  { Un parametro que no es del comando: delete con child/prop borraba el
    estilo ENTERO pidiendo una parte (octava revision). }
  SR_STYLES_NO_VA_CON_COMANDO_FMT =
    '[STYLE-043 INVALID_PARAM] "%s" does not go with command=%s (it would ' +
    'be ignored). Nothing was done: %s takes %s.';

  SN_STYLES_CARPETA_DEL_FICHERO_FMT =
    '[STYLE-042] %s is a file: lint and build work on a whole styles ' +
    'folder, so they ran on its folder, %s.';

  { decia "this server cannot READ it", y un .bin.style es una cabecera
    FMX_STYLE y un flujo TPF0 que el servidor si lee en un .dfm (medido el
    24-oct; Opus sobre la 1.22.2, t): es ESTA tool la que no lo lee }
  SR_STYLES_BINARY_FMT =
    '[STYLE-003 DENIED] %s is BINARY (a compiled style, the product of ' +
    'command=build, or a binary resource): delphi_styles reads and edits ' +
    'the TEXT .style it comes from (same name without the .bin) - work on ' +
    'that one and run command=build again. If your only copy is the ' +
    'binary, say so with delphi_report.';

  SR_STYLES_NEED_STYLE =
    '[STYLE-031 INVALID_PARAM] Missing "style": the StyleName of the ' +
    'style (command=view lists them).';

  SR_STYLES_NEED_PROP =
    '[STYLE-032 INVALID_PARAM] Missing "prop": the property to change, ' +
    'as it appears in the file (Fill.Color, Size.Height, Visible...). ' +
    'command=get shows the style.';

  SR_STYLES_PROP_CHARS_FMT =
    '[STYLE-004 INVALID_PARAM] "%s" is not a property name (a Pascal ' +
    'identifier, dots allowed: Font.Size).';

  SR_STYLES_NEED_VALUE =
    '[STYLE-033 INVALID_PARAM] "value" is missing: the value as it is ' +
    'written in a .style (xFFF6ECDB, 44.000000000000000000, True, ' +
    '''text'', Center). To remove the property use delete=true.';

  SR_STYLES_VALUE_LINE =
    '[STYLE-005 DENIED] value must be ONE line. Multi-line values ' +
    '(collections, binaries) are edited with delphi_textedit on the file.';

  // %s = lo que crea el comando (SF_STYLES_LO_NUEVO_*): clone un estilo, insert una parte
  SR_STYLES_NEED_NAME_FMT =
    '[STYLE-034 INVALID_PARAM] "name" is missing: the StyleName of the ' +
    'new %s.';
  SF_STYLES_LO_NUEVO_ESTILO = 'style';
  SF_STYLES_LO_NUEVO_PARTE = 'part';

  SR_STYLES_NAME_CHARS_FMT =
    '[STYLE-006 INVALID_PARAM] "%s" is not valid as a StyleName: a letter ' +
    '(of any alphabet) or _ first, then letters, digits, _, dots and ' +
    'hyphens.';

  SR_STYLES_NAME_TAKEN_FMT =
    '[STYLE-007 DENIED] A style ''%s'' already exists in the file. Choose ' +
    'another name or change the existing one with set.';

  { un agente sin el IDE no sabia que un .style de texto se puede escribir (luna,
    test completo de la 1.27: se quedo sin medir delphi_styles) }
  SR_STYLES_NO_TEXT_FMT =
    '[STYLE-008 NOT_FOUND] There is no TEXT .style in %s (.bin.style files ' +
    'and binaries do not count). Export the style as text from the ' +
    'Bitmap Style Designer, write one with delphi_textedit create=true - a ' +
    'text .style is "object TStyleContainer" with one object per style inside, ' +
    'each with its StyleName - or point to the right folder.';

  SR_STYLES_PROJECT_NO_EXISTE_FMT =
    '[STYLE-041 NOT_FOUND] project=%s does not exist: give the .dproj (or ' +
    'its folder) whose .fmx/.pas the lint checks the StyleLookup of.' +
    SF_RUTA_NO_EXISTE_SALIDA;

  SR_STYLES_NO_CONVERTER =
    '[STYLE-009 INTERNAL] DelphiStyleConvert.exe (the text<->binary ' +
    'converter) is missing next to the server. Tell the operator: it is ' +
    'deployed with the server.';
  { el conversor corre en un contenedor de Windows, como el renderizador
    (forma 6 del revisor del paisaje de la 1.26); %s = lo que fallo }
  SR_STYLES_CONVERSOR_CONTENEDOR_FMT =
    '[STYLE-065 INTERNAL] The style converter runs only inside its Windows ' +
    'container, and the container could not be prepared: %s. Nothing was ' +
    'converted or checked. It is a problem of this server: tell the operator.';
  { al log: una orden del conversor que no contesto (STYLE-060 y los "no se sabe"
    de lint no dicen por que); %0:s la orden, %1:s su codigo, %2:s lo que dijo }
  SL_STYLES_CONVERSOR_SIN_RESPUESTA_FMT =
    'The style converter did not answer "%0:s" (code %1:s): %2:s';
  { %0:s el protocolo que dijo el conversor, %1:d el del servidor }
  SR_STYLES_CONVERSOR_OTRA_VERSION_FMT =
    '[STYLE-066 INTERNAL] DelphiStyleConvert.exe speaks protocol %0:s and this ' +
    'server speaks %1:d: they come from different versions, so nothing it ' +
    'answered was used. Whoever runs this server has to install every file of ' +
    'ONE version.';

  SN_STYLES_VIEW_NOTE =
    '[STYLE-010] StyleLookup of a control resolves to one of these ' +
    'StyleNames (case-insensitive). get shows a style; set changes one ' +
    'property; clone adds a variant. After editing run command=build so ' +
    'the app embeds the change.';

  SN_STYLES_PROP_SET_FMT =
    '[STYLE-011] %s: %s (style %s%s, %s). Backup in __delphi-patch. ' +
    'Remember command=build to regenerate the binary the app embeds.';

  { %0:s: la propiedad; %1:s: como la guarda el escritor de FMX; %2:s: lo
    que se dio. set escribia el valor tal cual: xF7DFC6 salia CHANGED y FMX
    lo carga x00F7DFC6, alfa 00, invisible (V141 de la 1.23.1, medido con el
    conversor de 32 bits, el escritor del IDE) }
  SN_STYLES_GUARDADA_COMO_FMT =
    '[STYLE-058] FMX''s own writer (the IDE''s) stores %0:s as %1:s, not as ' +
    '%2:s: written its way, which is the value FMX loads.%3:s';
  { un set que deja el fichero como estaba: el mismo valor, o el que guarda el
    escritor de FMX es el que ya habia. Decia STYLE-011 CHANGED y reescribia lo
    mismo (Hermes, completo de la 1.27.0: Size.Height = 30 de un hijo con Align =
    Contents, que el escritor guarda 26). Como EDIT-113 y CHSET-029. %0:s: la
    linea; %1:s: el estilo; %2:s: '/hijo' o ''; %3:s: el fichero; %4:s: '' o
    SF_STYLES_SIN_CAMBIOS_GUARDA_FMT }
  SN_STYLES_SIN_CAMBIOS_FMT =
    '[STYLE-069] UNCHANGED: %0:s (style %1:s%2:s, %3:s) is what the file ' +
    'already says, so nothing was written and no backup was taken.%4:s';
  { %0:s: la propiedad; %1:s: como la guarda el escritor; %2:s: lo que se dio }
  SF_STYLES_SIN_CAMBIOS_GUARDA_FMT =
    ' FMX''s own writer (the IDE''s) stores %0:s as %1:s, not as %2:s: the ' +
    'value FMX loads.';
  { LA explicacion de un color de menos de 8 cifras: la comparten la pista de
    STYLE-058, STYLE-061 y DSGN-176 (V152 y V154 de la 1.23.1) }
  SF_COLOR_SIN_ALFA =
    'FMX takes the missing digits as 0 from the left, without an error: the ' +
    'alpha is 00 or nearly so, the color invisible or nearly.';
  { %3:s de STYLE-058 cuando el valor es un color (x...) }
  SF_STYLES_COLOR_8_CIFRAS = ' A color takes its 8 hex digits, AARRGGBB: with fewer, ' + SF_COLOR_SIN_ALFA;
  { %0:s: la propiedad; %1:s: el valor; %2:s: SF_STYLES_NO_GUARDADA_SIN_ESCRIBIR
    o SF_STYLES_NO_GUARDADA_QUITADA. Lo que dice el juez, el escritor antes y
    despues: el objeto sale como ya sale del fichero. Decia "el valor que ya da
    su clase" tambien cuando el valor lo tenia el FICHERO en otras propiedades
    (Width = 120 con Size.Width = 120 ya escrito; Hermes, completo de la
    1.27.0): los dos casos dan el mismo objeto escrito, y una lista de nombres
    que los separase imitaria al juez }
  SN_STYLES_NO_GUARDADA_FMT =
    '[STYLE-059] With %0:s = %1:s, FMX''s own writer (the IDE''s) writes ' +
    'this object as it already writes it from the file: the value stays ' +
    'where its class leaves it (its default, a clamp, an Align) or where ' +
    'the file already holds it in other properties (Width in Size.Width), ' +
    'so %0:s is not stored%2:s.';
  SF_STYLES_NO_GUARDADA_SIN_ESCRIBIR = ': nothing was written and no backup was taken';
  SF_STYLES_NO_GUARDADA_QUITADA = ': the line it had was removed';
  { %0:s: la propiedad; %1:s: el valor dado; %2:s: lo que el escritor guarda
    por ella ('Size.Width = 100.0...'; varias con '; '). Una stored False
    (Width de FMX) decia STYLE-059 y quitaba la linea (V173b de la 1.23.1,
    medido): el escritor la guarda en otras, y eso es lo que se escribe }
  SN_STYLES_GUARDADA_EN_OTRAS_FMT =
    '[STYLE-062] FMX''s own writer (the IDE''s) never stores %0:s by that ' +
    'name: with %0:s = %1:s it stores %2:s. Written that way, as the IDE ' +
    'would, and no %0:s line is kept.';
  { %0:d = los .style de texto de las subcarpetas de la de estilos: lint y build
    no bajan, y no lo decian (A13 de cierre-final-1-29-1; Hermes, 10-nov-2026);
    %1:s = las carpetas donde estan (ConTope): la nota pedia pasar una subcarpeta
    sin decir cual (Hermes, dirigido de la 1.30.1, 2-dic-2026) }
  SN_STYLES_SUBCARPETAS_FMT =
    '[STYLE-070] %0:d text .style file(s) are in subfolders: lint and build ' +
    'look at this folder only, not below it. To look there, pass one of these ' +
    'folders as path: %1:s.';
  { sin el conversor (o sin su respuesta) no hay a quien preguntar: lo de
    antes de V141, y dicho }
  SN_STYLES_SIN_ESCRITOR =
    '[STYLE-060] FMX''s own writer could not be asked (DelphiStyleConvert.exe ' +
    'missing next to the server, or no answer): the value is written as ' +
    'given, and a new property right after StyleName.';

  SN_STYLES_PROP_DELETED_FMT =
    '[STYLE-012] REMOVED property %s from style %s%s (%s). Backup in ' +
    '__delphi-patch.';

  SN_STYLES_PROP_ABSENT_FMT =
    '[STYLE-013] Property %s is not in style %s%s (nothing to remove; ' +
    'command=get shows it).';

  SN_STYLES_CLONED_FMT =
    '[STYLE-014] CLONED: new style ''%s'' from ''%s'' (lines %d-%d of %s). ' +
    'Adjust its properties with set and regenerate with build; in the ' +
    '.fmx it is used with StyleLookup = ''%0:s''.';

  { insert y delete de una parte (C9 de la 1.32.0) }
  SR_STYLES_PARTE_SIN_CLASE =
    '[STYLE-073 INVALID_PARAM] insert needs classname: the class of the new part ' +
    '(TRectangle, TFloatAnimation...).';
  SR_STYLES_PARTE_CLASE_FMT =
    '[STYLE-074 INVALID_PARAM] classname "%s" is not a class name (letters, digits ' +
    'and _, as Delphi writes one).';
  SR_STYLES_PARTE_STYLENAME =
    '[STYLE-075 INVALID_PARAM] the StyleName of the new part goes in name, not in props.';
  { La de AL LADO: child= toma la primera de dos hermanas. En otro sitio del estilo entra, con la nota
    (informe de campo de fable, 20-dic-2026). %0:s el nombre de la parte, %1:s donde (el estilo, o
    estilo/ruta) }
  SR_STYLES_PARTE_YA_ESTA_FMT =
    '[STYLE-076 INVALID_PARAM] %1:s already has a part named %0:s right there: child= finds a part by ' +
    'its path and would always take the first of the two. Give the new one another name (the same ' +
    'name ELSEWHERE in the style is accepted, with a note). Nothing was written.';
  { ...y la nota de una parte con el nombre de otra de OTRO sitio de su estilo, al insertar o al
    renombrar: %0:s el estilo, %1:s el nombre, %2:d la linea de la otra }
  SN_STYLES_PARTE_HOMONIMA_FMT =
    '[STYLE-089] NOTE: style %0:s has another part named %1:s (line %2:d). FMX indexes the parts of a ' +
    'style by name and keeps the LAST one in the file: a control or code that looks %1:s up ' +
    '(FindStyleResource) finds only that one; code that walks the parts sees them all. If ' +
    'something looks this name up, rename one of them.';
  { %0:s la parte, %1:s el estilo, %2:s lo que dijo FMX }
  SR_STYLES_PARTE_NO_CARGARIA_FMT =
    '[STYLE-077 DENIED] FMX could not load style %1:s with that change to %0:s: %2:s. ' +
    'Nothing was written.';
  { %0:s la parte, %1:s el estilo, %2:d-%3:d sus lineas, %4:s el fichero }
  SN_STYLES_PARTE_BORRADA_FMT =
    '[STYLE-078] Part %0:s of style %1:s (lines %2:d-%3:d) removed from %4:s, with ' +
    'what it held. The copy in __delphi-patch is the way back.';
  { %0:s la ruta, %1:s su clase, %2:s el estilo, %3:d-%4:d sus lineas, %5:s el fichero }
  SN_STYLES_PARTE_INSERTADA_FMT =
    '[STYLE-079] Part %0:s (%1:s) added to style %2:s at lines %3:d-%4:d of %5:s; ' +
    'FMX loads it. Change it with set child=%0:s.';
  { ...sin que FMX contestara (sin su conversor): los mismos }
  SN_STYLES_PARTE_INSERTADA_SIN_FMX_FMT =
    '[STYLE-080] Part %0:s (%1:s) added to style %2:s at lines %3:d-%4:d of %5:s, as ' +
    'written; FMX was not asked whether it loads it (its converter did not answer): lint ' +
    'and build will. Change it with set child=%0:s.';
  { insert SIN style: un estilo NUEVO de primer nivel, dentro del TStyleContainer, por el
    mismo escritor y el mismo juez que una parte (A24 de la 1.36, informe de campo de fable:
    solo se podia con clone de uno parecido y borrando sus partes). %0:s el estilo, %1:s su
    clase, %2:d-%3:d sus lineas, %4:s el fichero }
  SN_STYLES_ESTILO_INSERTADO_FMT =
    '[STYLE-086] Style %0:s (%1:s) added at lines %2:d-%3:d of %4:s; FMX loads it. Add its ' +
    'parts with insert style=%0:s, and set its properties with set style=%0:s.';
  { ...sin que FMX contestara (sin su conversor): los mismos }
  SN_STYLES_ESTILO_INSERTADO_SIN_FMX_FMT =
    '[STYLE-087] Style %0:s (%1:s) added at lines %2:d-%3:d of %4:s, as written; FMX was not ' +
    'asked whether it loads it (its converter did not answer): lint and build will. Add its ' +
    'parts with insert style=%0:s.';
  { %0:s el estilo nuevo, %1:s lo que dijo FMX }
  SR_STYLES_ESTILO_NO_CARGARIA_FMT =
    '[STYLE-088 DENIED] FMX could not load the new style %0:s: %1:s. Nothing was written.';
  { insert sin style en un .style que no estaba: %s = el fichero (R4 de la 1.38) }
  SN_STYLES_FICHERO_NUEVO_FMT =
    '[STYLE-090] %s is a new file: a TStyleContainer with this style. ';
  { un estilo nuevo va dentro del TStyleContainer de la raiz: 68 de los 70 .style de texto de
    la maquina empiezan por el (los otros dos, Samples de C++ con un objeto con nombre); %0:s
    el fichero, %1:s la clase de su raiz }
  SR_STYLES_SIN_CONTENEDOR_FMT =
    '[STYLE-085 INVALID_PARAM] %0:s does not start with a TStyleContainer (its root is %1:s): a ' +
    'new style goes inside one. Add a part to one of its styles with style=, or clone one with ' +
    'command=clone. Nothing was written.';
  SN_STYLES_DELETED_FMT =
    '[STYLE-015] DELETED style ''%s'' (lines %d-%d of %s; %d styles left). ' +
    'The copy in __delphi-patch\<day>\ (delphi_list includetrash=true pattern=*.style shows ' +
    'it) is the file as it was before its FIRST change today: putting ' +
    'it back (delphi_delete the file, then delphi_move that copy to its ' +
    'name) also undoes the other changes of the day. To undo only this ' +
    'one, read the style''s lines in that copy and put them back ' +
    'with delphi_textedit. Regenerate ' +
    'with build; a StyleLookup that used it is left without a style ' +
    '(command=lint will say so).';

  { Un estilo sin StyleName (Hermes, punto 9 de la 1.18.2: view y lint
    callaban): FMX encuentra un estilo SOLO por su StyleName. }
  SN_STYLES_SIN_STYLENAME =
    '[STYLE-046] An object with no StyleName: FMX finds a style only by its ' +
    'StyleName (a control''s StyleLookup names it) and drops the object''s ' +
    'name when it loads a style, so this one is never used. Give it one - ' +
    'the line StyleName = ''<name>'' in its block, with delphi_textedit (set ' +
    'and delete find a style by its StyleName) - or take the block out.';
  { ...y la vista sin ninguno: "resuelve a uno de estos" con la lista vacia
    (informe de Hermes, 1.18.2). }
  SN_STYLES_VIEW_VACIO =
    '[STYLE-048] No style here: the container has no object, or none whose ' +
    'StyleName contains the filter.';

  SN_STYLES_LINT_NOTE =
    '[STYLE-016] lookupsWithoutStyle: a control with that StyleLookup ' +
    'will render with the default look (no error at runtime) - define ' +
    'the style (clone) or fix the name. duplicatedStyleNames: the same ' +
    'StyleName twice in ONE file, where the last one wins silently (two ' +
    'files - two themes - sharing names is how themes work). ' +
    'lookupsStandard are names the platform default style provides.';

  { Un componente de un form con el StyleName de uno de estos estilos: la
    confusion StyleName/StyleLookup (1.20.1, medida con Hermes: tres
    contenedores con el StyleName de un estilo, ninguno vestido). Es una
    pista, no un error seguro: por eso va aparte y no cambia clean. }
  SN_STYLES_STYLENAME_DE_UN_ESTILO =
    '[STYLE-049] componentsNamedLikeAStyle: components of a form whose ' +
    'StyleName is the name of one of these styles. StyleName names the ' +
    'component itself as a style resource; it does not dress it - a ' +
    'control takes a style by StyleLookup (delphi_designer prop says ' +
    'whether its class publishes one). Leave it only if that name is meant.';

  { Los forms cuyos StyleLookup no se juzgan: toman sus estilos de un
    StyleBook que el lint no lee (Lsp.Styles.LookupsDeForm). Daba por falta
    un lookup del StyleBook del propio form (V123 de la 1.23.1, medido con un
    Sample: TabItem1Style1). Un frame, el de la form que lo aloja (V151 de la
    1.23.1). Sale solo si los hay y no cambia clean. }
  SN_STYLES_FORMS_CON_STYLEBOOK =
    '[STYLE-057] formsWithAStyleBook: forms that may take their styles from ' +
    'a StyleBook this lint does not read - one of their own (it keeps its ' +
    'styles in binary), another form''s (StyleBook = DM.StyleBook1) or their ' +
    'ancestor''s (an inherited form, an FMX view) - and frames, which take ' +
    'the StyleBook of the form that hosts them. Their StyleLookup values ' +
    'are not judged here, nor counted in lookupsUsed.';

  { %s: por que (un SF_ESTILO_DEFECTO_; decia siempre que faltaba el
    conversor, tambien cuando fallaba: A21 de la 1.29) }
  SN_STYLES_NO_DEFAULTS_FMT =
    '[STYLE-017] The platform default style names could not be read (%s): ' +
    'standard lookups such as buttonstyle may appear as missing.';
  { por que no hay estilo por defecto de la plataforma (PlatformDefaultStyleNames) }
  SF_ESTILO_DEFECTO_SIN_CONVERSOR =
    'the style converter, DelphiStyleConvert.exe, is not deployed with the server';
  SF_ESTILO_DEFECTO_NO_SALIO_FMT =
    'the style converter did not give it, code %d';
  SF_ESTILO_DEFECTO_SIN_NOMBRES =
    'the default style the converter gave names no style';

  SN_STYLES_BUILD_NOTE =
    '[STYLE-018] The .bin.style files are what the app embeds (.rc ' +
    'RCDATA -> .res). Rebuild the project afterwards (delphi_build ' +
    'target=Build) so the new .res goes in; MSBuild reuses an old .res ' +
    'otherwise.';

  { Lo que el lector de estilos de FMX se traga sin decir nada: lo dice el
    conversor (Lsp.Styles.IgnoradoPorFmx). Pasaba el parser del IDE y salia
    del .bin.style con ok:true (Hermes, completo de la 1.20.1). }
  SR_STYLES_FMX_LO_IGNORARIA_FMT =
    '[STYLE-050 DENIED] FMX would ignore this change when it loads the ' +
    'style - %s - so neither the app nor the .bin.style would carry it. ' +
    'Nothing written. What a class publishes, and the values a property ' +
    'takes: delphi_designer command=prop classname=<class> framework=fmx.';
  { Solo una pista: quien juzga el valor es el lector de FMX (V179 de la 1.24) }
  SN_STYLES_COLOR_SIN_X =
    ' [STYLE-063] A color goes as x and its AARRGGBB digits, as xFFF6ECDB.';
  { El lint no miro ningun form: lookupsUsed 0 no dice que esten bien (V157) }
  SN_STYLES_SIN_FORMS_FMT =
    '[STYLE-064] No .fmx read (%d .fmx and %d .pas read, %d refused by ' +
    'the jail): lookupsUsed 0 says nothing of the forms. project= takes a .dproj (the units its ' +
    'main source names and their forms) or a folder (everything under it).';
  { Bajo projectDir hay mas de un proyecto: el veredicto mezcla los forms de todos (un
    .style suelto en una carpeta de proyectos; S7 de la 1.32, medido el 5-dic-2026) }
  SN_STYLES_VARIOS_PROYECTOS_FMT =
    '[STYLE-072] %d projects (.dproj) under projectDir: the .fmx and .pas files of all of them were read, ' +
    'so lookupsUsed and lookupsWithoutStyle count them together. project=<one .dproj> reads only the units ' +
    'its main source names (with in ''...'', or by a name found in its folder) and their forms.';
  SN_STYLES_FMX_IGNORA_FMT =
    '[STYLE-051] FMX ignores %d thing(s) of these text styles when it loads ' +
    'them ("ignored"): a property the class does not publish, a value it ' +
    'cannot read, a class it does not know - with everything inside it. The ' +
    'app does not see them and build leaves them out of the .bin.style: fix ' +
    'them in the text .style.';
  { %d: cuantos. Los estilos que el indice de FMX (FindStyleResource) NO devuelve
    por su nombre: otro objeto con el mismo StyleName, interno o un rol, va
    despues y gana. Tres casos el 17-nov con el lint en clean (opencode, D9 de
    la 1.29.3); lo dice el conversor, preguntandole a FMX }
  SN_STYLES_PISADOS_FMT =
    '[STYLE-071] shadowedByInnerName: %d style(s) that FMX does NOT return by ' +
    'their own name - it indexes EVERY object with a StyleName, inner parts ' +
    'and palette roles too, without case, and the last one wins. A control ' +
    'with that StyleLookup gets returnedInstead, or comes out empty, with no ' +
    'error. Rename that inner object or role.';
  { W22 de la 1.35 (R13): lo mismo, en lo que deja un ESCRITOR de .style (set, insert, delete,
    clone, delphi_textedit): solo lo veia el lint. [cuantos, el fichero, cuales] }
  SN_STYLES_PISADOS_AL_ESCRIBIR_FMT =
    '[STYLE-082] %0:d style(s) of %1:s, as it is now, that FMX does NOT return by their own ' +
    'name: %2:s. A control with that StyleLookup gets the other one, or comes out empty with ' +
    'no error; delphi_styles lint lists them (shadowedByInnerName).';
  { uno de los de arriba: [su nombre, lo que FMX devuelve en su lugar, su clase] }
  SF_STYLES_PISADO_FMT =
    '%0:s (FMX returns %1:s, a %2:s)';
  { %d: cuantos. Los colores de un .style escritos con menos de 8 cifras: FMX
    los carga sin error y el alfa queda en 00 o casi. delphi_styles lint no
    lo veia: xFF7DFC6 por xFFF7DFC6 en un tema real, que solo enseno la vista
    previa (V152 de la 1.23.1, medido; Lsp.Styles.ColoresSinAlfa) }
  SN_STYLES_COLORES_SIN_ALFA_FMT =
    '[STYLE-061] colorsWithoutAlpha: %d color(s) written with fewer than 8 ' +
    'hex digits. ' + SF_COLOR_SIN_ALFA + ' loadedAs is what FMX''s own writer (the IDE''s) ' +
    'stores for it (empty: the class''s own value, which it does not store). ' +
    'Write all 8 digits, AARRGGBB - xFF for an opaque color: xFFF7DFC6.';
  { Lo que FMX ni siquiera puede CARGAR: su lector lanza y el estilo entero se
    pierde. Un TextSettings.FontColor = $FFFF0000 (EReadError: Invalid property
    value) pasaba set y lint, y solo build lo negaba (Hermes, test completo de
    la 1.21.0). Lo dice el conversor (Lsp.Styles.IgnoradoPorFmx). }
  SR_STYLES_FMX_NO_CARGARIA_FMT =
    '[STYLE-053 DENIED] With %s = %s FMX cannot load the style at all - %s - ' +
    'so the app would not get it and build would refuse to convert it. ' +
    'Nothing written. The value goes exactly as a .style file writes it ' +
    '(colors xAARRGGBB); what a property takes: delphi_designer ' +
    'command=prop classname=<class> framework=fmx.';
  { Un .style escrito por delphi_textedit (create o edit) no pasaba por el
    juez de set: se pregunta a FMX DESPUES de escribir y se dice (Hermes,
    rondas de la 1.21.0; 1.21.4). La copia de antes, si la hay, la dice la
    edicion (SYS-045 o su linea Backup): la nota la repetia tambien al CREAR,
    sin copia ninguna (Qwen4 por Hermes, completo de la r8 de la 1.38). }
  SN_TEXTEDIT_STYLE_FMX_NO_CARGA_FMT =
    '[STYLE-055] WARNING: FMX cannot load the .style as written - %s. The ' +
    'app would not get it and delphi_styles build would refuse it; ' +
    'delphi_styles lint shows what else FMX ignores.';
  SN_STYLES_FMX_NO_CARGA =
    '[STYLE-054] FMX cannot load these text styles at all (fmxCannotLoad, ' +
    'with the error its reader raised): the app does not get them and build ' +
    'refuses to convert them. Fix the value the error points to in the text ' +
    '.style (colors go as xAARRGGBB).';
  { Z3b#8 de la 1.35 (medido): un .style que otro proceso tenia cogido tumbaba el
    lint ENTERO con SYS-027, y se perdia lo de todos los demas }
  SN_STYLES_ILEGIBLES_FMT =
    '[STYLE-081] %d .style file(s) could not be read: listed in "unreadable" ' +
    'with the error their reader raised (another process holding one is the ' +
    'usual cause) and NOT linted, so clean is false; the others were. A lookup ' +
    'in lookupsWithoutStyle may be defined in one of those.';

  // ---- delphi_messages ----

  SD_MESSAGES =
    'Your MAILBOX: operator messages (the way back of delphi_report) and ' +
    'answers your client gave up on (SYS-041). command=read delivers ' +
    'your mail and DELETES it; check only lists it. While mail waits, ' +
    'every tool answer ends with a PENDING MESSAGES line (in JSON, its ' +
    'mailbox field) - read it, it ' +
    'may change your work. PRIVACY: in your workspace a box is just a ' +
    'declared agent id; anyone with your token can list and consume ' +
    '(delete) a guessed id''s mail. Read YOUR id only; send nothing ' +
    'secret.';

  { %d = cuantos; %s = el agente del saludo, dos veces: su buzon y la llamada
    que lo lee CON su agent=. Decia "command=read" a secas, y quien pasa su
    propio agent= (Hermes, test completo de la 1.29.1) leia otro buzon y no
    veia el correo (medido con una sonda el 10-nov-2026) }
  SN_MESSAGES_PENDING_FMT =
    #10#10 +
    '[MSGS-001] PENDING MESSAGES: %d in your mailbox (%s). Read them ' +
    'with delphi_messages command=read agent=%s, or with no agent.';

  SN_MESSAGES_NONE_FMT =
    '[MSGS-002] No messages for "%s".';

  SN_MESSAGES_NONE_NO_AGENT =
    '[MSGS-003] Without an agent id there is no mailbox: pass ' +
    'agent=<your id> (the same "agent" you give delphi_report).';

  SN_MESSAGES_CHECK_FMT =
    '[MSGS-006] Pending messages: %d (command=read delivers and deletes ' +
    'them):';

  { Un mensaje que no se deja leer (otro lector lo acaba de consumir, o el
    fichero esta bloqueado): ya no tumba la respuesta ni se pierden los
    demas, que se borraban antes de leerlo (V200 de la 1.23.1). }
  SN_MESSAGES_ILEGIBLE_FMT =
    '[MSGS-007] %s could not be read now: it was not delivered, and it stays ' +
    'in your mailbox if it is still there.';

  SN_MESSAGES_DELIVERED =
    '[MSGS-004] (read and deleted: they will not appear again. If they ' +
    'ask for something, do it and, if appropriate, answer with ' +
    'delphi_report.)';
  { ...y los que no se pudieron borrar: saldran otra vez (A09 de la auditoria externa de la
    1.35: MSGS-004 se decia ANTES de borrar). %s sus nombres. }
  SN_MESSAGES_NO_BORRADOS_FMT =
    '[MSGS-008] (read; these could not be deleted and will be delivered again: %s. If one ' +
    'asks for something, do it once: when it comes back, it is the same message. The others ' +
    'were deleted.)';

  // ---- delphi_db: las bases de datos con nombre (1.29) ----
  // Las define el operador en el fichero de conexiones del servidor y las
  // abre a un workspace con DbAllowedProjects=; el agente ve el nombre
  // <proyecto>/<alias>, el motor y si es de solo lectura, nunca el servidor,
  // la base real ni la credencial (Lsp.Conexiones).

  // %s = por que no se lee (un SF_CONEXIONES_*)
  SR_DB_FICHERO_FMT =
    '[DB-001 DENIED] The database connections of this server cannot be ' +
    'read: %s. Only the operator can fix that, in the connections file of ' +
    'the server. Nothing was done.';
  // los dos ficheros de conexiones (bases y APIs)
  SF_CONEXIONES_NO_HAY = 'there is no connections file';
  SF_CONEXIONES_NO_JSON = 'it is not a JSON object';
  // %s = su raiz (db-connections, api-connections)
  SF_CONEXIONES_SIN_RAIZ_FMT = 'it has no "%s" object with its "projects"';
  { una entrada cuyo proyecto o nombre esta vacio o lleva el separador del
    nombre que usa el agente (%s, NombreCompuesto): a/b + c y a + b/c eran el
    mismo (CH15 del revisor del paisaje de la 1.29) }
  SF_CONEXIONES_NOMBRE_FMT =
    'its project or its name is empty or holds "%s", which joins them in the ' +
    'name the agent uses';

  SR_DB_SIN_PROYECTOS =
    '[DB-002 DENIED] This workspace has no database connections: the ' +
    'operator gives it the projects of the connections file it may use ' +
    '(DbAllowedProjects= in its section of settings.ini). Nothing was done.';

  // %s = lo que el agente dio en db
  SR_DB_DESCONOCIDA_FMT =
    '[DB-003 INVALID_PARAM] "%s" is not a database of this workspace: db ' +
    'takes a name exactly as delphi_db command=connections lists it ' +
    '(project/alias). Nothing was done.';

  // %s = el nombre, %s = por que no vale (un SF_DB_DEF_*)
  SR_DB_INUTILIZABLE_FMT =
    '[DB-004 DENIED] The database "%s" cannot be used as the operator ' +
    'declared it: %s. Only the operator can fix that. Nothing was done.';
  SF_DB_DEF_SIN_MOTOR = 'it has no "engine" (the FireDAC driver: MSSQL, PG...)';
  // %s = el provider que declara
  SF_DB_DEF_PROVEEDOR_FMT = 'its provider is "%s", and this server connects through FIREDAC only';
  SF_DB_DEF_ACCESO = 'its "access" is not read, write or create';
  SF_DB_DEF_CLAVES_VIEJAS =
    'it still says "readonly" or "allowCreate", which became one "access": ' +
    'read | write | create (1.29.1)';
  // %s = el motor declarado, %s = los que tiene el servidor
  SF_DB_DEF_MOTOR_FMT = 'its engine "%s" is not one this server has (%s)';

  SN_DB_CONNECTIONS =
    '[DB-005] Your databases: "db" is the name every other command of ' +
    'delphi_db takes. The server, the credentials and the real database ' +
    'stay with the operator. access=read only reads; write also inserts, ' +
    'updates and deletes; create also makes tables and views.';

  SR_DB_COMANDO =
    '[DB-006 INVALID_PARAM] Command must be connections | tables | fields | ' +
    'rows | summary | insert | update | delete | create-table | create-view. ' +
    'Nothing was done.';

  // %s = el nombre de la base, %d = los segundos
  SR_DB_NO_RESPONDE_FMT =
    '[DB-007 DENIED] The database "%s" did not answer within %d seconds: ' +
    'ask the operator whether it is up. Nothing was done.';
  // ...y la que abrio y callo a mitad de la llamada (CH11 de la 1.29): %s = el
  // nombre, %d = los segundos (PLAZO_LLAMADA_DB)
  SR_DB_CALLA_FMT =
    '[DB-022 DENIED] The database "%s" stopped answering in the middle of ' +
    'the call: no reply within %d seconds, and the server stopped waiting. ' +
    'Nothing more of this call will be committed; after an insert, update ' +
    'or delete, read the rows to see whether the change got in before. Ask ' +
    'the operator whether it is up.';
  SR_DB_LOGIN_FMT =
    '[DB-008 DENIED] The database "%s" refused the login the operator ' +
    'declared, or that database does not exist there: only the operator ' +
    'can fix it. Nothing was done.';
  // %s = el nombre, %s = lo que dijo la base (enmascarado)
  SR_DB_NO_ABRE_FMT =
    '[DB-009 DENIED] The database "%s" could not be opened: %s. Its server, port, user and database are ' +
    'hidden here, each shown as that name; only the operator can change them. Nothing was done.';
  // %s = el nombre, %s = el fichero que FireDAC intento cargar, relativo a
  // la carpeta del servidor (LibreriaQueBuscoFireDAC: para PostgreSQL,
  // drivers\PG\lib\libpq.dll - el lib lo pone FireDAC, no nosotros). Lo
  // que FireDAC no pudo cargar es la libreria cliente del motor
  // (er_FD_AccCantLoadLibrary): su pista ("check it is in the PATH or
  // application EXE directories") no vale aqui, donde el servidor solo la
  // busca en su casa (P5 de la 1.29.1). Su casa no es el UNICO sitio: las
  // DLL salen de esa carpeta, la del exe y System32 (SetDefaultDllDirectories),
  // y un runtime que Windows no trae va a System32 con su instalador. Medido
  // en la VM el 10-nov: el libpq 18.3 importa VCRUNTIME140.dll, no estaba, y
  // el texto de antes ("nowhere else") mandaba a copiarlo a mano a la carpeta;
  // con el redistribuible instalado la llamada SIGUIENTE abrio, sin reiniciar
  SR_DB_SIN_LIBRERIA_FMT =
    '[DB-030 DENIED] The database "%s" could not be opened: this server ' +
    'could not load the client library of its engine. Only the operator ' +
    'can fix it: FireDAC looked for it next to the server, as %s; it goes ' +
    'there with the DLLs it loads, all 64-bit. The server takes them from ' +
    'that folder, its own and System32, never from the PATH: a runtime ' +
    'they need that Windows does not bring (such as Microsoft''s Visual ' +
    'C++ one) goes in System32 with its installer. The next call tries ' +
    'again, without a restart. Nothing was done.';
  SR_DB_RESPONDE_FMT =
    '[DB-010 DENIED] The database "%s" refused it: %s. Nothing was ' +
    'changed.';
  // %s = el parametro, %s = el comando
  SR_DB_FALTA_FMT =
    '[DB-011 INVALID_PARAM] command=%s needs "%s". Nothing was done.';
  // %s = lo dado, %s = la base
  SR_DB_TABLA_FMT =
    '[DB-012 INVALID_PARAM] "%s" is not a table or view of "%s": table ' +
    'takes a name exactly as command=tables lists it. Nothing was done.';
  // %s = lo dado, %s = la tabla
  SR_DB_CAMPO_FMT =
    '[DB-013 INVALID_PARAM] "%s" is not a field of %s: fields, filters, ' +
    'order, group and values take names as command=fields lists them. ' +
    'Nothing was done.';
  // values: %d = la entrada que repite, %s = el campo, %d = la entrada donde ya estaba
  SR_DB_CAMPO_REPETIDO_FMT =
    '[DB-032 INVALID_PARAM] values, entry %d: field "%s" is already in entry ' +
    '%d. values is ONE row and takes each field once: another row is another ' +
    'insert. Nothing was done.';
  // Una entrada de filters o de values: %s = la lista, %d = la entrada
  // (desde 1), %s = por que (un SF_DB_FILTRO_*, SF_DB_AGREGADO_*, SF_DB_VALOR_*)
  SR_DB_ENTRADA_FMT =
    '[DB-014 INVALID_PARAM] %s, entry %d: %s. Nothing was done.';
  SF_DB_FILTRO_FORMA =
    'each entry is {"field": ..., "op": ..., "value": ...}';
  // %s = el op dado
  SF_DB_FILTRO_OP_FMT =
    '"%s" is not an op: equals, not_equals, contains, words, starts_with, ' +
    'greater, less, greater_or_equal, less_or_equal, in (value: a list), empty ' +
    '(value true or false)';
  // %d = el tope de valores
  SF_DB_FILTRO_IN_FMT =
    'in takes a list of 1 to %d values: {"field": ..., "op": "in", "value": ["a", "b"]}';
  // %s = el campo, %s = su tipo en la base (filters y values)
  SF_DB_VALOR_NO_CABE_FMT =
    'the value does not fit field "%s" (%s; a date goes as ' +
    'yyyy-mm-dd or yyyy-mm-ddThh:mm:ss)';
  SF_DB_FILTRO_BINARIO_FMT = 'field "%s" holds binary data and is not compared';
  // %s = el op, %s = el campo, %s = su tipo
  SF_DB_FILTRO_TEXTO_FMT = '%s compares text, and "%s" is %s';
  // contains, starts_with o words sin nada que buscar: casaria con todas las
  // filas, y un update o un delete las tocaria todas (CH6 de la 1.29)
  SF_DB_FILTRO_VACIO_FMT = '%s on "%s" needs a value with something to look for: an empty one matches every row';
  // %d = los bytes
  SF_DB_BINARIO_FMT = '(binary, %d bytes)';
  // Un parametro que no es del comando (Lsp.Guard.ParametroQueNoVa)
  SR_DB_NO_VA_CON_COMANDO_FMT =
    '[DB-020 INVALID_PARAM] "%s" does not go with command=%s (it would be ' +
    'ignored). Nothing was done: %s takes %s.';
  // %s = el parametro, %s = lo que lleva cada entrada
  SR_DB_LISTA_FMT =
    '[DB-015 INVALID_PARAM] %s is not a JSON list of %s. Nothing was done.';
  // %s = lo dado
  SR_DB_ORDEN_FMT =
    '[DB-016 INVALID_PARAM] order takes "field" or "field desc", ' +
    'separated by commas (summary: also n or a value as op_field): "%s". ' +
    'Nothing was done.';
  { summary: dos columnas de un grupo con la misma etiqueta (un campo agrupado
    n, o sum_x junto a la suma de x): eran dos claves iguales en cada objeto
    (CH15 de la 1.29). %s = la etiqueta }
  SR_DB_ETIQUETA_REPETIDA_FMT =
    '[DB-027 INVALID_PARAM] summary: two of the columns of each group would be ' +
    'called "%s" (a field to group by and a value, or the count n). Leave one ' +
    'out. Nothing was done.';
  // %s = la base, %s = el comando
  SR_DB_SOLO_LECTURA_FMT =
    '[DB-017 DENIED] The database "%s" is read-only (the operator declared ' +
    'it access=read), and command=%s writes. Nothing was done.';
  SF_DB_AGREGADO_FORMA =
    'each entry is {"field": ..., "op": sum | avg | min | max | count}';
  // %s = el campo
  SF_DB_AGREGADO_NUMERO_FMT = 'sum and avg take a numeric field, and "%s" is not one';
  SF_DB_VALOR_FORMA =
    'each entry is {"field": ..., "value": ...} (null writes NULL)';
  // %s = el campo
  SF_DB_VALOR_BINARIO_FMT = 'field "%s" holds binary data: only null is written to it';
  // %s = lo dado
  SR_DB_PARTE_FMT =
    '[DB-018 INVALID_PARAM] group, "%s": an entry is "field", or ' +
    '"field:year" / "field:month" / "field:day" / "field:hour" for a date ' +
    'field. Nothing was done.';

  // (va en CADA pagina: corta, como las notas fijas del informe 3 de la 1.29)
  SN_DB_ROWS =
    '[DB-019] total = all rows the filters select; rows = from offset, up to ' +
    'limit and one answer''s size (truncated: the rest from nextOffset). Pages ' +
    'follow your order, then the primary key. A long text comes as {"text", ' +
    '"length", "truncated"}. Text compares as the database''s collation does.';
  // una tabla sin clave primaria: sus paginas no tienen un orden que se repita
  SN_DB_SIN_CLAVE =
    '[DB-021] This table has no primary key, so its rows have no order the ' +
    'database repeats: the next page may repeat or skip rows. Give order= ' +
    'with fields whose values are unique.';

  // ---- create-table y create-view (C5 de la 1.29) ----
  // %s = la base, %s = el comando
  SR_DB_SIN_CREAR_FMT =
    '[DB-023 DENIED] The database "%s" does not allow creating tables or ' +
    'views (the operator did not declare it access=create), and ' +
    'command=%s creates. Nothing was done.';
  // %s = el nombre, %s = la base
  SR_DB_YA_EXISTE_FMT =
    '[DB-024 DENIED] "%s" already exists in "%s" as a table or view: ' +
    'create-table and create-view only make NEW ones, and never replace or ' +
    'alter one. Nothing was done.';
  // %s = lo dado, %s = que nombra (table, view, column)
  SR_DB_NOMBRE_NUEVO_FMT =
    '[DB-025 INVALID_PARAM] "%s" cannot name a new %s: letters, digits and ' +
    '_, not starting with a digit (the server writes it into the SQL). ' +
    'Nothing was done.';
  // Una entrada de columns (DB-014): por que
  SF_DB_COLUMNA_FORMA =
    'each entry is {"name", "type"} plus, as needed, size, precision, scale, ' +
    'required, key, autoinc';
  // %s = el campo dado, %s = los que lleva
  SF_DB_COLUMNA_CAMPO_FMT = 'it has the field "%s"%s; an entry takes %s';
  // %s = lo dado
  SF_DB_COLUMNA_TIPO_FMT =
    '"%s" is not a FireDAC data type: type takes one as FireDAC names it ' +
    '(dtInt32, dtInt64, dtWideString, dtWideMemo, dtFmtBCD, dtDouble, ' +
    'dtBoolean, dtDate, dtDateTime, dtBlob...)';
  // %s = el campo de la entrada
  SF_DB_COLUMNA_NUMERO_FMT = '%s takes a whole number, 0 or more';
  SF_DB_COLUMNA_SI_NO_FMT = '%s takes true or false';
  SF_DB_COLUMNA_TEXTO_FMT = '%s takes text';
  // %s = el nombre
  SF_DB_COLUMNA_REPETIDA_FMT = 'column "%s" is already in the list';
  // %s = el tipo (dtFmtBCD, dtBCD)
  SF_DB_COLUMNA_DECIMAL_FMT =
    '%s takes precision and scale (18 and 2 = 18 digits, 2 after the point; ' +
    'scale 0 = none): without them FireDAC writes DECIMAL(64), which ' +
    'PostgreSQL stores without decimals and SQL Server refuses';
  SN_DB_CREADO =
    '[DB-026] Created with the SQL FireDAC writes for this engine (sql), in ' +
    'one transaction. command=fields shows it as the database names it.';
  { un update o un delete que tocaria mas filas que su max: se deshace en su
    transaccion y se dice cuantas. %s = el comando; %d cuantas; %d el max;
    %d cuantas, para repetirlo }
  SR_DB_TOCARIA_FMT =
    '[DB-028 DENIED] %s would change %d rows and max allows %d: nothing was ' +
    'changed. If those are the rows you mean, repeat it with max=%d; if not, ' +
    'narrow the filters (rows with the same filters shows them).';
  { tables de una base sin ninguna: el esquema que se miro, el de la conexion
    (en mcp_pruebas, un agente no sabia si estaba vacia o no la veia) }
  SN_DB_SIN_TABLAS_FMT =
    '[DB-029] Schema "%s" (the connection''s) has no tables or views. ' +
    'create-table makes one where its access is create; otherwise they are the ' +
    'operator''s to create.';
  { insert en una tabla sin clave primaria: FireDAC no tiene con que volver a
    encontrar la fila (la buscaba por TODOS sus campos y un predeterminado no
    casaba: DApt-400 en SQL Server y nada escrito, hallazgo 9 del revisor de
    la 1.29.1); se escribe sin releerla }
  SN_DB_SIN_CLAVE_SIN_FILA =
    '[DB-031] No row here: the table has no primary key, so the new row ' +
    'cannot be found again to read it back as the database left it. It was ' +
    'written; rows with filters finds it.';

  SD_DB =
    'Databases the operator gave this workspace, by NAME, through ' +
    'operations; you never write SQL. connections: lists them ("db" = ' +
    'project/alias, engine, access). tables, fields: what one holds ' +
    '(fields also defaults, foreign keys, indexes). rows: reads. ' +
    'summary: groups, adds up. insert, update, delete: write unless ' +
    'access=read; update, delete require filters, at most max rows; the ' +
    'answer says how many changed ("affected") and over max nothing is ' +
    'written: no need to read the rows first. create-table, create-view: ' +
    'only where access=create; nothing dropped or altered.';
  SP_DB_COMMAND =
    'connections (default) | tables | fields | rows | summary | insert | ' +
    'update | delete | create-table | create-view.';
  SP_DB_DB = 'The database, as connections lists it (project/alias).';
  SP_DB_TABLE =
    'Every command but connections, tables: a table or view as tables ' +
    'lists it. create-table: the NEW table''s name.';
  SP_DB_FIELDS =
    'rows: fields to return (default: all but binary). create-view: its ' +
    'columns (default: all).';
  SP_DB_COLUMNS =
    'create-table: list of {"name", "type"; optional "size", ' +
    '"precision", "scale" (dtFmtBCD, dtBCD need both), "required", "key" ' +
    '(primary), "autoinc"}; FireDAC type names (dtInt32, dtWideString, ' +
    'dtFmtBCD, dtDateTime...).';
  SP_DB_VIEW =
    'create-view: the NEW view''s name; selects fields of table, no ' +
    'filters.';
  SP_DB_FILTERS =
    'rows, summary, update, delete: list of {"field", "op", "value"}, ' +
    'all must hold. op: equals, not_equals, greater, less, ' +
    'greater_or_equal, less_or_equal, in (value: a list), contains, starts_with, words ' +
    '(every word, any order), empty (value true/false). Dates: ' +
    'yyyy-mm-dd or yyyy-mm-ddThh:mm:ss.';
  SP_DB_ORDER =
    '"field" or "field desc", comma-separated; summary also n, or a ' +
    'value as op_field (sum_total). Omitted: first value (or n), largest ' +
    'first.';
  { las paginas de rows y summary, por defecto y su tope, UNA vez, como las
    PAGINA_* de mas abajo (B1): aqui, antes de su texto. Estaban en el texto
    y en tres constantes del codigo (F1-8 de la 1.29) }
  PAGINA_DB_ROWS = '100';
  PAGINA_DB_SUMMARY = '50';
  TOPE_DB = '500';
  SP_DB_LIMIT =
    'rows (default ' + PAGINA_DB_ROWS + '), summary (default ' +
    PAGINA_DB_SUMMARY + '); at most ' + TOPE_DB + '.';
  SP_DB_OFFSET =
    'rows, summary: rows to skip; pass the previous answer''s nextOffset.';
  { cuantas filas puede cambiar un update o un delete sin pedirlo: la pasada en
    vivo de la 1.29 (un filtro equivocado toca miles, y una fila no va a la
    papelera). UNA vez, como las paginas de arriba }
  TOPE_DB_ESCRITURA = '100';
  SP_DB_MAX =
    'update, delete: most rows to change (default ' + TOPE_DB_ESCRITURA +
    '); more, and nothing changes.';
  SP_DB_GROUP =
    'summary: fields to group by; a date also as field:year, ' +
    'field:month, field:day or field:hour.';
  SP_DB_VALUES =
    'summary: list of {"field", "op"}, op sum | avg | min | max | count; ' +
    'each group also has n (its rows). insert, update: list of {"field", ' +
    '"value"} (null writes NULL).';

  // ---- delphi_api: las APIs HTTP con nombre (1.29) ----
  // Las define el operador en su fichero de conexiones de APIs y las abre a
  // un workspace con ApiAllowedProjects=; el agente ve <proyecto>/<alias> y
  // sus metodos, nunca la URL base, la credencial ni el pin (Lsp.Conexiones).

  // %s = por que no se lee (un SF_CONEXIONES_*)
  SR_API_FICHERO_FMT =
    '[API-001 DENIED] The API connections of this server cannot be read: ' +
    '%s. Only the operator can fix that, in the API connections file of the ' +
    'server. Nothing was sent.';
  SR_API_SIN_PROYECTOS =
    '[API-002 DENIED] This workspace has no API connections: the operator ' +
    'gives it the projects of the API connections file it may use ' +
    '(ApiAllowedProjects= in its section of settings.ini). Nothing was sent.';
  // %s = lo que el agente dio en api
  SR_API_DESCONOCIDA_FMT =
    '[API-003 INVALID_PARAM] "%s" is not an API of this workspace: api ' +
    'takes a name exactly as delphi_api command=connections lists it ' +
    '(project/alias). Nothing was sent.';
  // %s = el nombre, %s = por que no vale (un SF_API_DEF_*)
  SR_API_INUTILIZABLE_FMT =
    '[API-004 DENIED] The API "%s" cannot be used as the operator declared ' +
    'it: %s. Only the operator can fix that. Nothing was sent.';
  SF_API_DEF_URL =
    'its "baseUrl" is not an http or https address with its host (and ' +
    'without ? or #)';
  // %s = el tipo de auth que declara
  SF_API_DEF_AUTH_FMT =
    'its auth "%s" is not basic (user, password), bearer (token), header ' +
    'or query (name, value)';
  SF_API_DEF_CABECERAS = 'its "headers" is not an object of texts';
  SF_API_DEF_PIN = 'its "pin" is not sha256/ and the base64 of 32 bytes';
  SF_API_DEF_PIN_SIN_TLS = 'it has a "pin" but its "baseUrl" is not https: a pin checks a certificate, and ' +
    'over http there is none (the request would travel in clear)';
  SF_API_DEF_METODOS =
    'its "methods" is not a list of GET, HEAD, OPTIONS, POST, PUT, PATCH, ' +
    'DELETE';
  // %d = el plazo mas largo (Lsp.Conexiones.PLAZO_API_MAXIMO): estaba escrito aqui (CH14 de la 1.29)
  SF_API_DEF_PLAZO_FMT = 'its "timeout" is not a number of seconds from 1 to %d';
  { el inicio de sesion de una API ("login", 1.30): la llamada que da el token,
    donde viene, como se manda y como dice la API que caduco. %s = cual de los
    SF_API_LOGIN_* no vale }
  SF_API_DEF_LOGIN_FMT = 'its "login" %s';
  SF_API_LOGIN_OBJETO = 'is not an object';
  SF_API_LOGIN_METODO =
    'has a "method" that is not GET, HEAD, OPTIONS, POST, PUT, PATCH or DELETE';
  SF_API_LOGIN_RUTA =
    'has no "path" relative to the API (no scheme or host, no "." or ".." segment, no ' +
    'backslash or control character, no ? or #)';
  SF_API_LOGIN_TOKEN =
    'has no "token" as {"body": "<where it is in the JSON answer, as a.b[0].c>"} or ' +
    '{"header": "<the answer header that brings it>"}';
  SF_API_LOGIN_SECRETO =
    'has a "secret" that is not a list of places of its "body" (a.b[0].c) that hold a text';
  SF_API_LOGIN_ENVIO =
    'has a "send" that is not {"header": "<a header name>", "prefix": "<text before the ' +
    'token>"}';
  SF_API_LOGIN_CADUCA =
    'has an "expired" that is not {"status": [HTTP codes], "header": "<name>", "value": ' +
    '"<text>"} (header and value go together)';
  SN_API_CONNECTIONS =
    '[API-005] Your APIs: "api" is the name command=request takes, with one ' +
    'of its methods. The base address, the credentials and the certificate ' +
    'pin stay with the operator.';
  SR_API_COMANDO =
    '[API-006 INVALID_PARAM] Command must be connections | request. Nothing ' +
    'was sent.';
  // %s = el metodo, %s = la API, %s = los que admite
  SR_API_METODO_FMT =
    '[API-007 DENIED] "%s" is not a method the operator allows on "%s" (%s). ' +
    'Nothing was sent.';
  // %s = lo dado
  SR_API_RUTA_FMT =
    '[API-008 INVALID_PARAM] path "%s" must be relative to the API: no ' +
    'scheme or host, no "." or ".." segment, no backslash or control ' +
    'character, and no ? or # (the query goes in query). Nothing was sent.';
  // %s = el parametro
  SR_API_LISTA_FMT =
    '[API-009 INVALID_PARAM] %s is not a JSON list of {"name": ..., "value": ' +
    '...} with a name in each. Nothing was sent.';
  // %s = la cabecera, %s = por que (un SF_API_CABECERA_*)
  SR_API_CABECERA_FMT =
    '[API-010 INVALID_PARAM] header "%s": %s. Nothing was sent.';
  SF_API_CABECERA_DEL_OPERADOR =
    'the operator or the connection sets it (the server''s fixed headers, ' +
    'the credential and the transport ones: Host, Content-Length...)';
  // lo que se juzga de verdad (CH12 del revisor de la 1.29: prometia el token
  // de RFC 9110, que no se juzgaba)
  SF_API_CABECERA_MAL =
    'its name has a space, a colon or a control character, or its value has ' +
    'a line break';
  SF_API_CABECERA_REESCRIBE =
    'it changes the method or the path the API serves, and both are the ' +
    'operator''s ("methods" and the base URL of the API)';
  SR_API_CUERPO_Y_FORM =
    '[API-011 INVALID_PARAM] body and form go apart: body is the whole body, ' +
    'form builds one. Nothing was sent.';
  // %s = la API, %s = lo que dijo el cliente (enmascarado)
  SR_API_NO_RESPONDE_FMT =
    '[API-012 DENIED] The API "%s" did not answer: %s. Ask the operator ' +
    'whether it is up.';
  // en SR_API_NO_RESPONDE_FMT: %d = los segundos del plazo de la conexion
  SF_API_PLAZO_FMT = 'no answer within its %d seconds (the operator''s timeout)';
  // %s = la API, %s = el pin del certificado que presento
  SR_API_CERTIFICADO_FMT =
    '[API-013 DENIED] The certificate of "%s" is not one Windows trusts, and ' +
    'the operator pinned none. If it is the right server, the operator can ' +
    'pin it ("pin": "%s"). Nothing was sent.';
  SR_API_PIN_FMT =
    '[API-014 DENIED] "%s" presented a certificate that is not the one the ' +
    'operator pinned (it presented %s): it may not be the right server. ' +
    'Nothing was sent; tell the operator.';
  // en SR_API_PIN_FMT, cuando no se pudo leer el certificado
  SF_API_PIN_NO_VISTO = 'no certificate this server could read';
  // %s = el parametro, %s = el comando
  SR_API_FALTA_FMT =
    '[API-015 INVALID_PARAM] command=%s needs "%s". Nothing was sent.';
  SR_API_NO_VA_CON_COMANDO_FMT =
    '[API-016 INVALID_PARAM] "%s" does not go with command=%s (it would be ' +
    'ignored). Nothing was sent: %s takes %s.';
  // %d = los bytes, %s = su tipo
  SN_API_BINARIO_FMT =
    '[API-017] The body is binary (%d bytes, %s): out= saves it to a file ' +
    'of yours.';
  SN_API_RECORTADO =
    '[API-018] The body is longer than one answer: this is its beginning; ' +
    'out= saves all of it to a file of yours.';
  { la sesion de una API con "login" (1.30). %s = la API, %d = el estado de la
    respuesta del login; detras, en una linea, sus cabeceras y su cuerpo tapados }
  SR_API_SESION_FMT =
    '[API-019 DENIED] The session login of "%s" gave no token (it answered %d, below). ' +
    'Your request was not sent. The login and its credentials are the operator''s: ' +
    'tell them what it answered.';
  SN_API_SESION_RENOVADA =
    '[API-020] The session of this API had expired: the server logged in again and ' +
    'sent this request once more.';

  SD_API =
    'Operator-given HTTP APIs of this workspace, by NAME - a mini ' +
    'Postman. connections: lists them ("api" = project/alias, allowed ' +
    'methods). request: sends a method, path, query, headers, body. Base ' +
    'address, credentials, certificate pin: the operator''s. Redirects ' +
    'come back, never followed. Login-first APIs: the server logs in, ' +
    'keeps and renews the session.';
  SP_API_COMMAND =
    'connections (default) | request.';
  SP_API_API = 'request: the API, as connections lists it (project/alias).';
  SP_API_METHOD =
    'GET (default) or another the API allows.';
  SP_API_PATH =
    'Relative to the API, as text (the server encodes it); no host, ".." or ?.';
  SP_API_QUERY = 'A list of {"name", "value"}.';
  SP_API_HEADERS =
    'Yours: list of {"name", "value"}. Not the operator''s, the ' +
    'credential, Host/Content-Length, or one overriding method or path.';
  SP_API_BODY =
    'body as text; JSON goes as application/json unless a Content-Type ' +
    'header says otherwise.';
  SP_API_FORM =
    'A form body: list of {"name", "value"}. Not with body.';
  SP_API_OUT =
    'Your file for the whole body (binary too); an existing one is ' +
    'replaced.';

  // ---- delphi_build: F2613 helper ----

  SN_BUILD_MISSING_UNITS_NOTE =
    '[BUILD-042] Units the compiler cannot find, and where their .pas ' +
    'lives (your workspace first, then the server''s library zone). ' +
    'Register the folder for this ' +
    'platform with delphi_config command=add-searchpath ' +
    'platform=<platform> path=<folder> and repeat the build. No ' +
    'candidates: the unit may not exist (a name from memory: ' +
    'delphi_docs command=search query=<the type you wanted from it> ' +
    'names its real unit), or the component is not installed or ships ' +
    'no source for this platform (delphi_components platform=<platform>, ' +
    'and if it is missing, delphi_report).';
  { Un nombre que dcc no conoce (E2003): la tool que dice su unidad, con el
    primero que nombra el compilador (C7 de la 1.29.2, medido el 14-nov-2026:
    lo que va en la respuesta lo lee cualquier modelo; el SKILL, solo el que
    lo abre - el 27B lo abrio en 4 de 20 preguntas) }
  SN_BUILD_UNDECLARED_FMT =
    '[BUILD-075] The compiler does not know ''%s'' (E2003). If it comes ' +
    'from Delphi''s libraries or an installed component, delphi_docs ' +
    'command=search query=%s names its unit (a page''s title is the ' +
    'qualified name, FMX.SpinBox.TSpinBox): add that unit to the uses. An ' +
    'enumeration value (alClient) has no page of its own: search its type ' +
    '(TAlignLayout).';
  { Una unit sin fuente con su nombre pero si bajo un ambito (Hermes, punto 9
    de la 1.18.2: uses Dialogs en FMX; 1.21.1). }
  SN_BUILD_MISSING_UNITS_QUALIFY =
    ' [BUILD-049] A unit with "qualified" names has no source under that ' +
    'bare name, but exists under a unit scope this project''s scope names ' +
    '(DCC_Namespace) do not include - Dialogs as FMX.Dialogs or ' +
    'Vcl.Dialogs: write it qualified in the uses, the one of the framework ' +
    'this project uses. No search path fixes that.';
  { En un paquete el F2613 tiene otra salida mas: la unit vive en OTRO
    paquete propio (Hermes, bateria 1.2 A.2, 2026-09-23): hace falta el
    requires Y el .dcp a mano; el search path solo no lo resuelve. }
  SN_BUILD_MISSING_UNITS_PACKAGE =
    ' [BUILD-027] In a package, a unit that lives in ANOTHER package of ' +
    'yours needs both things: that package in the requires ' +
    '(delphi_config command=add-requires) and the folder where its .dcp ' +
    'ends up (the output of its build) in the search path; the search ' +
    'path alone is not enough, without the requires dcc does not open ' +
    'the .dcp.';

  // ---- delphi_rename_symbol ----

  SD_RENAME =
    'SEMANTIC RENAME of a Delphi symbol: point at the identifier (path + ' +
    '0-based line/character, like delphi_definition), give newname. ' +
    'mode=preview (default, never writes): every CONFIRMED occurrence, ' +
    'files touched, ' +
    'APPLICABLE or not. mode=apply: same, and if applicable WRITES via ' +
    'the changeset engine (all or none, backup in __delphi-patch; a ' +
    'file it could not put back after a failure is named: SYS-018). ' +
    'Scope: the project of path and, if a project group lists it, the ' +
    'projects of that group; nothing outside them is looked for, as in ' +
    'the IDE. The COMPILER builds the project before writing (its list of ' +
    'uses) and after (what it says is what is left to change). Strict: ' +
    'unverifiable or silently breaking (unverified ' +
    'reference, unreadable file, hit in .dfm/.fmx (a form''s own class or ' +
    'variable renames the whole form instead), ' +
    'symbol outside the workspace, new name already in the code of files ' +
    'it writes, a call elsewhere changing target) = applicable=false ' +
    'with reasons; apply writes nothing. Renames CODE only: comment ' +
    'mentions keep the old name (on an occurrence''s line too), and so do ' +
    'strings, one that IS the name (''X'', ''Unit.TX'') too: listed as warnings, for you to look at.';

  { EL alcance de un rename (David, 24-dic-2026: "un proyecto de Delphi es un proyecto suelto o es un proyecto que
    pertenece a un project group. Nada mas"; "lo que pasa en otra carpeta y en otro proyecto, a nosotros nos
    importa un bledo. Es que el IDE hace lo mismo"): el proyecto del fichero y, si lo lista un .groupproj, los de
    ese grupo. Antes de escribir (035) y despues (037). Hasta la 1.37 habia un allroots=true que buscaba en todas
    las raices: retirado }
  SN_RENAME_SOLO_SU_PROYECTO =
    '[RENAME-035] The rename covers this project ("project") and, if a project group lists it, the projects ' +
    'of that group. Nothing outside them is looked for, as in the IDE: a project elsewhere that uses the symbol ' +
    'says so when it is built. "otherFiles", if there: files with the same name written in them that this ' +
    'project does not compile, or where the engine could not tell; left alone.';
  SN_RENAME_SOLO_APLICADO =
    '[RENAME-037] Renamed in this project ("project") and, if a project group lists it, in the projects of ' +
    'that group. Nothing outside them was looked for: a project elsewhere that uses the old name says so when ' +
    'it is built. "otherFiles", if there: files that carry it, not compiled by this project or not told by ' +
    'the engine; left alone.';
  { el "resolvedTo" de lo que se declara en una unit que esta sesion no puede leer (PonResuelto) }
  SF_REFS_DE_FUERA = 'outside this workspace';
  { ...o no se sabe: el motor revento por dentro al preguntarle (EsFalloInternoDelMotor) }
  SF_REFS_NO_SE_SABE = 'not known: the Delphi engine failed when asked about this line';
  { los sitios que se quedan con el nombre viejo en un fichero que SI se escribe: los que son otro (con su
    resolvedTo) y los que el motor no sabe decir, el parametro de una cabecera por ejemplo. %0:d cuantos,
    %1:d los que se listan }
  SN_RENAME_SITIOS_QUE_QUEDAN_FMT =
    '[RENAME-039] %0:d place(s) with the old name in files this rename writes are left as they are: ' +
    '"keptPlaces" (%1:d listed, with their text and column of before the rename). One with "resolvedTo" is ' +
    'another symbol, declared there (a parameter, in the header of its routine). One without it the engine ' +
    'could not tell: look at it, and the build tells if it was the symbol.';
  { %0:s la unidad del form, %1:s su proyecto, %2:s el del fichero desde el que se pidio }
  SR_RENAME_RAIZ_DE_OTRO_FMT =
    '[RENAME-036 DENIED] The form of %0:s is renamed in the project it belongs to for this server ' +
    '(%1:s), not in the one you asked from (%2:s), which uses it or lists it too and would stop ' +
    'compiling. Put the two projects in one project group and it is renamed in both.';

  SP_RENAME_PATH =
    '.pas/.dpr/.dpk/.inc holding the symbol (any occurrence)';

  SP_RENAME_LINE =
    '0-based line (a hit''s "line0"; same convention as delphi_definition)';

  SP_RENAME_CHARACTER =
    '0-based column inside the identifier (a hit''s "character0")';

  SP_RENAME_NEWNAME =
    'New identifier (legal Delphi name, not reserved)';

  SP_RENAME_MODE =
    'preview (default; never writes) | apply (writes when applicable, ' +
    'through the changeset engine; refused with the blockers otherwise)';

  SR_RENAME_MODE =
    '[RENAME-001 INVALID_PARAM] Mode must be preview or apply.';

  SR_RENAME_NEED_PATH =
    '[RENAME-002 INVALID_PARAM] "path" is missing (the file with the symbol).';

  SR_RENAME_NEED_NEWNAME =
    '[RENAME-003 INVALID_PARAM] "newname" is missing (the new identifier).';

  SR_RENAME_NOT_APPLICABLE =
    '[RENAME-009 DENIED] NOT APPLIED: the rename is not applicable and ' +
    'nothing was written. The "blockers" say why; fix them (or rename by ' +
    'hand with the evidence in "changes") and repeat.';

  { no dice como quedo el disco: eso lo sabe la causa (CHSET-026, todo volvio; SYS-018, algo no).
    Decia siempre que todo habia vuelto (M04 de la auditoria de la 1.37, medido) }
  SR_RENAME_APPLY_FAILED_FMT =
    '[RENAME-010 DENIED] NOT APPLIED: the changeset engine did not let ' +
    'it through. How it left the files is in the reason: %s';

  SR_RENAME_LINE_GONE_FMT =
    '[RENAME-011 DENIED] line %d of %s no longer exists: the file ' +
    'changed between the analysis and the write';

  SR_RENAME_NOTHING_TO_STAGE =
    '[RENAME-012 DENIED] none of the lines in "changes" contains the ' +
    'identifier';

  SN_RENAME_APPLIED_NOTE =
    '[RENAME-004] APPLIED: every line of "changes" (shown as it was BEFORE) was written by the ' +
    'changeset engine (one edit per line, all or nothing, a backup of ' +
    'each file in __delphi-patch - "commit" has the detail). Review the "warnings": a ' +
    'mention in a comment keeps the old name (only code is renamed).';

  SR_RENAME_BAD_IDENT_FMT =
    '[RENAME-013 INVALID_PARAM] "%s" is not a valid Delphi identifier (an ' +
    'ASCII letter, _ or any non-ASCII character first, then also digits).';

  SR_RENAME_RESERVED_FMT =
    '[RENAME-014 INVALID_PARAM] "%s" is a Delphi reserved word.';

  SR_RENAME_SAME_NAME =
    '[RENAME-015 INVALID_PARAM] The new name is the same as the current ' +
    'one.';

  SR_RENAME_LIBRARY =
    '[RENAME-016 DENIED] The symbol''s definition lives OUTSIDE the ' +
    'workspace roots (RTL or an installed component): that is not ' +
    'renamed from here.';

  { B1 de la 1.28: un parecido de OTRO proyecto lo juzga ademas el motor de SU
    proyecto (Lsp.References); los que confirma ese motor no niegan (RENAME-024) }
  SR_RENAME_HOMONYMS_FMT =
    '[RENAME-017 DENIED] There are %d occurrence(s) of the same name ' +
    'that the engine resolves to ANOTHER definition (see "lookalikes"), ' +
    'judged by one engine only: they are in this same project ("project"), ' +
    'in no project, or the engine of their own project could not answer. ' +
    'They may really be something else and need no change... or they may ' +
    'be THIS one, seen with another configuration: that is what happened ' +
    'in the field, and the rename said yes while it left a project that ' +
    'did not compile. Check them one by one before applying anything; ' +
    '"scope" tells you where I searched. One in ANOTHER project of the same project group is asked to ' +
    'the engine of that project, and blocks nothing when it says it is ' +
    'another definition (RENAME-024).';

  SN_RENAME_HOMONIMOS_DE_SU_PROYECTO_FMT =
    '[RENAME-024] %d occurrence(s) of the same name in OTHER projects are ' +
    'another symbol for the engine of the project that compiles them, so ' +
    'they stay as they are; delphi_references lists them in "rejected", ' +
    'each with its "project".';

  SR_RENAME_UNVERIFIED_FMT =
    '[RENAME-018 DENIED] %d candidate references NOT semantically ' +
    'confirmed. The rule is strict: a single unconfirmed one = not ' +
    'applicable (a renamed false positive is a homonym broken silently).';
  { %0:d los que no se preguntaron, %1:d el tope }
  SR_RENAME_SIN_JUZGAR_FMT =
    '[RENAME-034 DENIED] %0:d use(s) of this name were left unchecked: a rename checks up to %1:d, and ' +
    'changing only those would break the build. Not applicable: the IDE''s refactoring, or ' +
    'delphi_search and edits by hand.';
  { Una unidad que ningun proyecto compila: su alcance es su carpeta. Hasta la 1.38 el motor, sin ajustes, no
    resolvia nada en ella y el rename se negaba por eso; con ellos se aplicaba sin ver los usos de otra carpeta }
  SN_RENAME_SIN_PROYECTO_FMT =
    '[RENAME-040] No project compiles %s (a .dproj nearby that neither lists it nor reaches its folder is not its ' +
    'project): it is renamed in its own ' +
    'folder, the only place looked at, and the compiler has nothing to build. A unit elsewhere that uses it keeps ' +
    'the old name, and so does a file of "otherFiles", if there is one: a unit next to it that the nearby project ' +
    'does not compile either. For a rename that covers a project, put the unit in it first (delphi_config add-unit, or ' +
    'add-searchpath to its folder).';
  SR_RENAME_UNIDAD_FMT =
    '[RENAME-041 DENIED] "%s" is in the name of a unit, and a unit is its file: with only the text changed, its .pas ' +
    'would keep the old name and the project would stop compiling. By hand: delphi_move the .pas, and its form, to the ' +
    'new name; with delphi_edit, its "unit" line and its entry in the .dpr or .dpk (name and path); then, for the ' +
    '.dproj, delphi_config add-unit with the new .pas and remove-unit with the old one (never before that entry is ' +
    'changed: remove-unit would take its CreateForm out); and the uses of the other units, which the next delphi_build names.';
  SR_RENAME_PROYECTO_FMT =
    '[RENAME-055 DENIED] "%s" is the name of a project, and a project is its files: delphi_config command=save-as ' +
    'name=<the new name> writes them with it (the old .dpr and .dproj stay: delphi_delete them).';
  SR_RENAME_IMPORTADA_FMT =
    '[RENAME-042 DENIED] %0:s is imported from a library by its own name (external, without "name"): renamed, the ' +
    'program would look for the new one there and not start. Add name ''%0:s'' to its external (delphi_edit), ' +
    'then rename.';
  { ---- el compilador, juez de un rename (1.38, Lsp.JuezCompilador; David, 24-dic-2026: "compilas el proyecto y si
    te falta algo por renombrar, te van a salir toda la lista"). Se compila el proyecto en su sitio antes de
    escribir y despues ---- }
  { %0:s el proyecto, %1:d cuantas cosas nuevas dice dcc, %2:s las primeras, %3:s como se sale (uno de los dos
    trozos de abajo), %4:s '' o cuantas van en la lista si no caben todas (SF_RENAME_LISTA_CORTADA_FMT) }
  SN_RENAME_EL_COMPILADOR_FMT =
    '[RENAME-043] APPLIED, and with the new name the build of %0:s is not what it was (%1:d ' +
    'difference(s), in "compilerFindings"%4:s): %2:s. An error is a place still to change, or a name that cannot be ' +
    'used there; a use that went to one declaration and now goes to another compiles and does something else; ' +
    '"a new use of X" is a place that reaches X now and did not, and "is not one any more" one that reached it ' +
    'and does not. %3:s The copies in __delphi-patch are each file before its FIRST change of today ("backups": ' +
    'the ones this call took), not before this rename.';
  { la lista de RENAME-043 no lleva todo (%d los que lleva): los usos que cambian de declaracion van delante, que
    ningun build los repite; decia el total "in compilerFindings" con 25 de 30 (rev8 de la 1.38) }
  SF_RENAME_LISTA_CORTADA_FMT = ' - the first %d, the uses that changed declaration before the errors';
  { como se sale de RENAME-043 (sin id propio). Solo errores: cambiar esos sitios, o la vuelta. Y lo que un error
    deja sin mirar: sin compilar no hay indice, y los usos no se comparan - arreglado el error, un uso podia haber
    cambiado de declaracion sin que nadie lo dijese (rev8 de la 1.38, medido: 5 pasaba a 600) }
  SF_RENAME_SALIDA_DE_ERRORES =
    'Change those places (delphi_edit), or rename it back - by hand, the lines of "changes", if that rename is ' +
    'refused. While it does not build the compiler compares no uses ("compilerChecked": false): once it builds ' +
    'again, a changed line may still reach another declaration of that name - delphi_definition on it says which.';
  { ...y con un uso que cambio de declaracion, la vuelta NO lo trae: para la herramienta ese uso ya es del otro
    simbolo (el parcial de Fable sobre la r14, 25-dic-2026, tres formas medidas: la vuelta contestaba verde y dejaba
    esos usos como estaban, o se llevaba una linea que el rename no habia tocado, y el programa seguia mal) }
  SF_RENAME_SALIDA_DE_USOS =
    'Change those places by hand (delphi_edit): put the old name back there, or say whose it is with its unit ' +
    'or its class. Renaming it back does NOT undo them: those uses are of the other declaration now, and that ' +
    'rename leaves them as they are, or takes with it a line this one did not write.';
  { lo que dcc ve en un uso: %0:s a donde iba, %1:s a donde va }
  SF_RENAME_USO_CAMBIA_FMT = 'a use that went to %0:s now goes to %1:s';
  SF_RENAME_USO_SE_VA_FMT = 'a use that went to %s is not one any more';
  SF_RENAME_USO_NUEVO_FMT = 'a new use of %s';
  SF_RENAME_DE_FUERA_DEL_PROYECTO = 'a declaration outside the sources of the project (the library, a package)';
  { %0:s el proyecto, %1:d los segundos de las dos compilaciones }
  SN_RENAME_COMPILADO_FMT =
    '[RENAME-044] The compiler built %0:s before the rename and after it (%1:d s): no new error, and every use its ' +
    'index resolves goes to the same declaration as before. It does not see another platform or configuration, ' +
    'code under a conditional that is off, a name inside a string or a form, where a use of a constant or of an ' +
    'inline variable goes, nor where a call made through an ' +
    'interface or on an instance of a generic class goes: if the new name is already a member there, look at ' +
    'those calls.';
  { %s por que }
  SN_RENAME_SIN_COMPILAR_FMT =
    '[RENAME-045] The compiler did not check this rename: %s. It was judged by the engine and the rules of this ' +
    'tool alone, as before 1.38: build after applying.';
  { detras de RENAME-045, con el rename ya escrito en un proyecto que no compilaba (B2 de la 1.41): si compila ahora.
    %0:s el proyecto, %1:s su primer error }
  SN_RENAME_YA_COMPILA_FMT =
    '[RENAME-052] %0:s did not build before this rename; with it written, it BUILDS.';
  SN_RENAME_SIGUE_SIN_COMPILAR_FMT =
    '[RENAME-053] %0:s did not build before this rename and does not build with it written: %1:s.';
  { %0:d los que son el simbolo, %1:d los que son otro }
  SN_RENAME_RESUELTOS_FMT =
    '[RENAME-046] The engine left some places with this name in doubt and the compiler settled them: %0:d are this ' +
    'symbol (in "changes"); %1:d belong to another declaration that only shares its name: they are not touched and ' +
    'need nothing (in "lookalikes", with where each one is declared).';
  { las negativas que no necesitan compilar van delante del compilador (rev5 y rev7 de la 1.38): con una de ellas, las
    dudas del motor siguen en la respuesta sin que nadie se las haya preguntado }
  SN_RENAME_COMPILADOR_SIN_PREGUNTAR =
    '[RENAME-048] The compiler was not asked: another blocker refuses this rename first, without a build. Solve that ' +
    'one and ask again - the compiler then settles most of what RENAME-017 and RENAME-018 leave in doubt, so there is ' +
    'no need to go through "lookalikes" and "unverified" by hand before.';
  { una llamada que ya escribe el nombre nuevo y de la que ni el motor ni el compilador dicen a donde va. %0:s el nombre
    nuevo, %1:s los sitios, %2:s el viejo }
  SN_RENAME_NADIE_SABE_FMT =
    '[RENAME-049] "%0:s" is already written here: %1:s, and the compiler does not say what it reaches there (it does not ' +
    'through an interface, on an instance of a generic class or in the methods of a class that descends from one, nor in code ' +
    'under a conditional that is off). If the object there is of the class of %2:s or of one that descends from it, with the ' +
    'new name that call reaches the renamed one: it compiles, and does something else. Look at them.';
  { ...cuando se dejo de contar (TOPE_DE_CUENTA) }
  SF_RENAME_AL_MENOS_MAS_FMT =
    ' (and at least %d more)';
  { una rutina de una DLL. %0:s el nombre, %1:s donde se exporta, %2:s el nuevo }
  SN_RENAME_EXPORTADA_FMT =
    '[RENAME-050] %0:s is in an exports clause of %1:s without a name of its own, so the name the DLL exports changes to %2:s ' +
    'too: a program that loads it by the old name will not find it. To keep it: exports %2:s name ''%0:s''.';
  { %0:d cuantos avisos nuevos, %1:s los primeros }
  SN_RENAME_AVISOS_NUEVOS_FMT =
    '[RENAME-047] Applied, and with the new name the compiler gives %0:d warning(s) it did not give before: %1:s.';
  { por que no pudo juzgar el compilador: trozos de RENAME-045, sin id propio }
  SF_JUEZ_SIN_PROYECTO = 'the file has no project (.dproj) to build';
  { %s lo que dice la puerta del build }
  SF_JUEZ_PUERTA_FMT = 'the project was not compiled for the check (%s)';
  { %s el primer error }
  SF_JUEZ_NO_COMPILABA_FMT = 'the project did not build as it is, before any change (%s)';
  SF_JUEZ_SIN_INDICE = 'the compiler gave no index of the project';
  { las dos pasadas, para los dos de abajo }
  SF_JUEZ_LA_DE_ANTES = 'The build of the project as it is';
  SF_JUEZ_LA_DE_DESPUES = 'The build with the change';
  { %0:s que pasada, %1:d los segundos que lleva la llamada (Lsp.FormRender.PlazoDelCliente) }
  SF_JUEZ_SIN_TIEMPO_FMT =
    '%0:s was not started: this call had already taken %1:d s, longer than a client may wait for an answer';
  { %0:s que pasada, %1:d lo que tarda una, %2:d lo que le queda al cliente }
  SF_JUEZ_NO_CABE_FMT =
    '%0:s was not started: building this project takes about %1:d s, and %2:d s were left of what a client waits';
  { %0:s que pasada, %1:d el plazo con el que se corto la ultima, %2:d lo que le queda al cliente }
  SF_JUEZ_NO_CUPO_FMT =
    '%0:s was not started: the last build of this project had not finished after %1:d s, and %2:d s were left of ' +
    'what a client waits';
  { %d los segundos }
  SF_JUEZ_NO_ACABO_FMT = 'the compiler had not finished after %d s';
  { %s la unidad del simbolo }
  SF_JUEZ_NO_LA_COMPILA_FMT = 'this project does not compile %s';
  SR_RENAME_ILEGIBLES_FMT =
    '[RENAME-022 DENIED] %d file(s) of the scope could not be read ' +
    '("unreadable"), so a reference in them would be missed: not applicable ' +
    'until they can be read.';

  { lo que un form ata por NOMBRE: no solo un miembro publicado - la variable
    global del form es su Name en el .dfm (luna y Qwen, 4-nov-2026: renombraban
    FormMain y el texto decia "a published member"); la raiz, desde la 1.34, por
    RenombraRaiz (set prop=Name en ella, o el rename de su clase o su variable) }
  SR_RENAME_DESIGNER_FMT =
    '[RENAME-019 DENIED] %s in designers (.dfm/.fmx): a form ' +
    'binds by NAME what the compiler does not see - a component to its ' +
    'field, an event to its handler, the form to its own Name -, and the IDE ' +
    'only repairs that interactively. For a COMPONENT of the form, ' +
    'delphi_designer command=set prop=Name renames it as the IDE does - the ' +
    'component, its field, the handlers named after it and the form lines ' +
    'that name it - and lists the uses left in the code (usesInCode). The ' +
    'form itself is renamed whole, with its class and its global variable: ' +
    'this tool on its class or its variable, or delphi_designer command=set ' +
    'prop=Name on the form. An event HANDLER: delphi_designer command=set on ' +
    'its component (the object of the line RENAME-005 names) with prop=<the event> value=nil, rename the ' +
    'method, then set the event again with the new name: until then the form compiles and the handler is never ' +
    'called.';

  { El renombrado de la raiz de un form (1.34, Lsp.Rename.RenombraRaiz) }
  SR_RENAME_RAIZ_SIN_T_FMT =
    '[RENAME-025 DENIED] %s: %s is the class of a form, and the class of a ' +
    'form is T + its Name, as the IDE writes it. Give a new class that starts ' +
    'with T (the form takes the rest as its Name), or rename the form with ' +
    'delphi_designer command=set prop=Name.';
  SR_RENAME_RAIZ_BINARIO_FMT =
    '[RENAME-026 DENIED] %s is a binary form and the rename has to change ' +
    'lines of it: convert it first with delphi_designer command=to-text.';
  SR_RENAME_RAIZ_NOMBRE_OCUPADO_FMT =
    '[RENAME-027 DENIED] %s already names a component of %s: a form and its ' +
    'components need different names.';
  // (D2 del cierre de la 1.34) un valor que es el Name a secas: la referencia
  // al form o un enumerado que se escribe igual; se aplicaba y quedaba roto
  SR_RENAME_RAIZ_VALOR_DESNUDO_FMT =
    '[RENAME-033 DENIED] %s line %d names the form by its Name alone (%s): a ' +
    'reference to the form, or a value of another kind spelled the same (an ' +
    'enumeration member). Nothing tells which here, so nothing is renamed: ' +
    'change that line first (delphi_designer command=set), then rename.';
  SR_RENAME_RAIZ_NO_ESCRIBE_FMT =
    '[RENAME-028 DENIED] %s has to change and cannot be written: %s';
  SN_RENAME_RAIZ_GUARDADAS_FMT =
    '[RENAME-029] %d line(s) of forms still name %s and stay as they are ' +
    '(designerKept): text, such as a Caption equal to the old Name, not a ' +
    'name a form binds. delphi_designer command=set changes one that should ' +
    'follow.';
  SN_RENAME_RAIZ_NOTE =
    '[RENAME-030] Preview: NOTHING was written. The form is renamed whole: its ' +
    'Name and its class (T + Name, as the IDE), its global variable when it ' +
    'carries the Name, every use of both in code, the forms that embed it ' +
    '(inline, object, inherited) and its Name in its project ' +
    '(.dpr and .dproj; in each project of its project group that lists it); ' +
    '"new" is each line as it will be. mode=apply writes ' +
    'it all or nothing.';
  SN_RENAME_RAIZ_APLICADA =
    '[RENAME-032] APPLIED, all or nothing: the lines of "changes" (shown as they were BEFORE) by the ' +
    'changeset engine ("commit" has the detail) and the <Form> of each ' +
    '.dproj by the writer of delphi_config; a backup of each file in ' +
    '__delphi-patch. Review the "warnings": a mention in a comment keeps the old name.';
  SR_RENAME_RAIZ_SIN_FORM_FMT =
    '[RENAME-031 INVALID_PARAM] %s: no form of its own to rename (its .dfm ' +
    'or .fmx, its class and its Name).';

  { hasta la 1.41 era una negativa (RENAME-020). %0:s cuantas, %1:s donde, con su linea }
  SN_RENAME_STRINGS_FMT =
    '[RENAME-051] LOOK AT THESE: %0:s as the WHOLE text of a string literal (''X'', ''Unit.TX'', an item of ' +
    'a list ''A;B''), which a rename does not change: %1:s. If the program looks that name up at run time ' +
    '(FindComponent(''X''), MethodAddress, FindClass(''TX''), RTTI), change the string too, with delphi_edit: it ' +
    'would not find it, and the compiler does not warn. If it is only a text (a caption, a message, a field of ' +
    'a table), it stays.';
  { las que no caben. %0:d cuantas, %1:s el nombre viejo }
  SF_RENAME_CADENAS_DE_MAS_FMT =
    ' (and %0:d more, not listed: delphi_search for ''%1:s'', with its quotes, finds them all)';

  { V132a de la 1.23.1: mira el nombre nuevo SOLO en los ficheros que
    escribe, y lo decia como si mirase todo el proyecto }
  SR_RENAME_COLLISION_FMT =
    '[RENAME-021 DENIED] The new name "%s" already appears %d times in ' +
    'the code of the files this rename writes (comments and strings do not ' +
    'count): possible collision or homonym. Only those files are looked at here: ' +
    'a unit it does not write is RENAME-023.';

  { V132b de la 1.25: la tercera unidad, medida con dcc }
  SR_RENAME_CAMBIA_DESTINO_FMT =
    '[RENAME-023 DENIED] In %d file(s) this rename does not write ("retargeted"), ' +
    'a call to "%s" resolves today to another unit ("resolvedTo" says to what, or that it is not known), and the renamed symbol''s unit comes ' +
    'later in their uses, so it would take those calls over; it still compiles. Qualify ' +
    'those calls with their unit, or pick another name.';

  { ...y las que hoy no van a ninguna declaracion que el motor diga. %0:d cuantos ficheros, %1:s el nombre nuevo }
  SN_RENAME_YA_LO_LLAMAN_FMT =
    '[RENAME-054] In %0:d file(s) this rename does not write ("retargeted", without "resolvedTo"), "%1:s" is ' +
    'already called and today it reaches no declaration the engine can tell: with the new name those calls reach ' +
    'this symbol.';

  SN_RENAME_DESIGNER_HIT_FMT =
    '[RENAME-005] %0:s in %1:s: %2:s';
  { una de esas lineas: %0:d su numero, %1:s lo que ata (OnClick = Button1Click) }
  SF_RENAME_LINEA_DE_FORM_FMT = 'line %0:d (%1:s)';
  { un metodo que se llama como el texto de un boton: lo que va en una cadena de un form no ata nada }
  SN_RENAME_EN_CADENA_DE_FORM_FMT =
    '[RENAME-038] %d line(s) of forms have "%s" inside a string ("designerKept"), such as a Caption: ' +
    'they stay as they are. One that finds the symbol by its name at run time (a LiveBindings ' +
    'expression) is yours to change.';

  SN_RENAME_QUALIFIED_FMT =
    '[RENAME-006] The definition is a QUALIFIED header ("%s"): renaming ' +
    'it changes ONLY the method part, never the class name.';

  { AVISO, no bloqueo: la tool renombra codigo. Hasta 2026-09-21 estas
    apariciones llegaban como "unverified" y tumbaban el rename entero; ahora
    no estorban, pero callarlas seria lo contrario del mismo error - el que
    renombra suele querer repasarlas. }
  SN_RENAME_MENTIONS_FMT =
    '[RENAME-007] The old name stays written in %d comment(s), string(s) or compiler directive(s): this tool ' +
    'renames CODE, not prose. A directive that reads the name ({$IF Declared(X)}, {$IF X > 1}) is not prose: ' +
    'change it by hand (delphi_edit), or the build takes another branch. delphi_references lists them in ' +
    '"mentions" with their line.';

  SN_RENAME_PREVIEW_NOTE =
    '[RENAME-008] Preview: NOTHING was written. applicable=true means ' +
    'every occurrence of "changes" is semantically confirmed and nothing ' +
    'blocks; what keeps the old name is named ("warnings", ' +
    '"keptPlaces", "designerKept", "otherFiles"). Repeat the same call with ' +
    'mode=apply and it is applied all or nothing; only then, with the new ' +
    'name written, can the compiler say what it breaks ("compilerFindings": ' +
    'it stays written). applicable=false lists ' +
    'the blockers - fix them or do the rename by hand with the evidence ' +
    'given. Each change carries BOTH line numbers: "line" is 1-based ' +
    '(what delphi_read shows and what delphi_changeset''s atline expects) ' +
    'and "line0" is the language server''s 0-based one. Use "line". A ' +
    'name built at run time (concatenated, ''Btn'' + N, or read from data) ' +
    'is seen by no check.';

  // ---- delphi_docs ----

  SD_DOCS =
    'Installed RAD Studio DELPHI DOCUMENTATION (F1 help of this ' +
    'version): classes, routines, properties (RTL, VCL, FMX, FireDAC, ' +
    'Indy...), language, IDE, code examples, help registered by ' +
    'installed components. command=search query=<a concept or a class>: ' +
    'short page list, best first: id + title (qualified name, so the ' +
    'unit). Qualified name (FMX.StdCtrls.TButton): exact page; bare name ' +
    'or concept: found too. command=read id=<an id from that list>: page ' +
    'as plain text, in chunks (offset); long page: introduction and ' +
    'section list first; <id>#<section>: one section. First chunk also ' +
    'lists related pages (class: its unit and member lists; topic: ' +
    'parent index); other pages it names (See Also, examples): search. ' +
    'Any workspace; only help files the IDE registers. What something is ' +
    'for, how to use it; exact signature: installed sources win ' +
    '(delphi_hover, delphi_definition). Manual of THIS server: ' +
    'delphi_help.';

  SP_DOCS_COMMAND =
    'search (find pages: query) | read (one page: id). Omitted: read if ' +
    'id given (a query then ignored); search if only a query';

  SP_DOCS_QUERY =
    'search: a concept or a class, as typed in the IDE help: ' +
    'FormatDateTime, TStringList.Sort, FMX.StdCtrls.TButton, "anonymous ' +
    'methods"';

  SP_DOCS_ID =
    'read: a page id from a search ' +
    '(system:System.SysUtils.FormatDateTime.htm); with #section, that ' +
    'section only (anchor, or title as the text shows it)';

  SP_DOCS_FRAMEWORK =
    'search, optional: vcl | fmx - that framework''s page first when both ' +
    'have one (TButton, TEdit)';

  SP_DOCS_OFFSET =
    'Previous answer''s nextOffset. read: where to continue; search: the ' +
    'next results.';

  { Las paginas de las tools que paginan, por defecto y su tope, UNA vez: las
    componen el esquema (SchemaDefault), el texto de su parametro y el codigo
    (Lsp.Listas.PaginaDe las lee como numero). Cada una estaba escrita en esas
    tres formas a mano (B1 de la 1.29); texto, para que un atributo las componga. }
  PAGINA_DOCS = '10';
  TOPE_DOCS = '25';
  PAGINA_VAULT = '50';
  TOPE_VAULT = '500';
  PAGINA_SEARCH = '100';
  TOPE_SEARCH = '500';
  PAGINA_LIST = '500'; // y su tope: el mismo
  PAGINA_PROJECTS = '50';
  TOPE_PROJECTS = '300';

  SP_DOCS_LIMIT =
    'search optional: how many results (default ' + PAGINA_DOCS + ', at most ' + TOPE_DOCS + ')';

  SR_DOCS_SIN_AYUDA_FMT =
    '[DOCS-001 NOT_FOUND] The Delphi in use (%s) has no help installed: ' +
    'none of the help files its IDE registers (Help\HtmlHelp1Files) is on ' +
    'disk - the documentation is an option of the RAD Studio installer. ' +
    'The declarations are still there: delphi_hover or delphi_definition ' +
    'on the symbol, or its unit with delphi_read (library zone).';

  SR_DOCS_CMD =
    '[DOCS-002 INVALID_PARAM] command must be search (with query) or read ' +
    '(with id).';
  { Un parametro que no es del comando (Lsp.Guard.ParametroQueNoVa): se
    ignoraba en silencio (offset en un search, medido el 20-oct-2026). }
  SR_DOCS_NO_VA_CON_COMANDO_FMT =
    '[DOCS-017 INVALID_PARAM] "%s" does not go with command=%s (it would ' +
    'be ignored). Nothing was done: %s takes %s.%s';

  SR_DOCS_SIN_CONSULTA =
    '[DOCS-003 INVALID_PARAM] command=search needs "query": a concept or a ' +
    'class (FormatDateTime, TStringList.Sort, "class helpers").';

  SR_DOCS_SIN_ID =
    '[DOCS-004 INVALID_PARAM] command=read needs "id": one that a ' +
    'delphi_docs search gave.';

  SR_DOCS_FRAMEWORK_FMT =
    '[DOCS-005 INVALID_PARAM] framework "%s" is not one of vcl | fmx.';

  SR_DOCS_NADA_FMT =
    '[DOCS-006 NOT_FOUND] Nothing in the installed help for "%s". Try the ' +
    'class or routine alone (TStringList, FormatDateTime), its qualified ' +
    'name (System.Classes.TStringList), or fewer words for a concept.';
  { ...salvo que la misma sin su unidad (o sin el "_" de un generico) encuentre algo:
    lo que sale, y esta nota (Lsp.Docs.ConsultasSinLaUnidad; arnes de Hermes con
    qwen3.8-flash-next, 5-dic-2026). [la consulta, la que encontro] }
  SN_DOCS_SIN_LA_UNIDAD_FMT =
    '[DOCS-018] Nothing for "%s"; these are for "%s": each title gives the unit ' +
    'it is really in.';

  SR_DOCS_NO_PAGINA_FMT =
    '[DOCS-007 NOT_FOUND] There is no page "%s" in the installed help. ' +
    'Take the id from a delphi_docs search (it looks like ' +
    'system:System.SysUtils.FormatDateTime.htm).';

  SN_DOCS_BUSQUEDA =
    '[DOCS-008] total = the pages that matched. Read one with command=read id=<its id>.';
  { de una lista larga no se abren todas para contarlas (Lsp.Docs.CANDIDATAS_QUE_SE_SIGUEN) }
  SN_DOCS_BUSQUEDA_LARGA =
    '[DOCS-019] total = the entries of the index that matched; some only lead to another ' +
    'one, so the last pages may bring fewer. Read one with command=read id=<its id>.';

  { %s: el fichero de ayuda y su fecha }
  SN_DOCS_FUENTE_FMT =
    '[DOCS-009] From the RAD Studio help installed here (%s, %s). It says ' +
    'what this is for and how it is used; for an exact signature, what the ' +
    'installed sources declare wins: delphi_hover or delphi_definition on ' +
    'the symbol.';

  SN_DOCS_SIN_SECCION_FMT =
    '[DOCS-010] There is no section "%s" in this page: this is the page ' +
    'from its start (a long one, its introduction and its sections).';

  { %d: los caracteres de este trozo, el total, por donde seguir: los de
    TPagina.NotaDeRecorte, la nota de recorte de toda lista (decia "hasta el
    caracter N", con N el siguiente; A24 de la 1.23) }
  SN_DOCS_SIGUE_FMT =
    '[DOCS-011] It goes on: %d characters here, of %d. The rest: the same ' +
    'id with offset=%d.';

  { una seccion de la que cuelga el resto de la pagina (Description en las
    de la API): acaba en su primer subtitulo }
  SN_DOCS_SUBSECCIONES =
    '[DOCS-016] The rest of the page hangs from this one title, so this ' +
    'section stops where its first sub-section starts. subsections lists ' +
    'them; <id>#<one of them> reads it.';

  { %s: el id tal como llego (enmascarado). DOCS-012 era la negativa de un
    workspace sin LibraryZone, retirada antes de publicar: la ayuda no pide
    interruptor (David, 2-oct-2026) }
  SR_DOCS_ID_MAL_FMT =
    '[DOCS-013 INVALID_PARAM] "%s" is not the id of a page: it looks like ' +
    '<help>:<page>.htm, optionally with #<section> ' +
    '(system:System.SysUtils.FormatDateTime.htm) - take it from a ' +
    'delphi_docs search.';

  { %s: el fichero de ayuda, sin carpeta }
  SR_DOCS_NO_ABRE_FMT =
    '[DOCS-014 INTERNAL] The help file %s is registered and on disk, but ' +
    'Windows'' help storage (itss.dll) does not open it: it may be damaged. ' +
    'Report it with delphi_report.';

  SR_DOCS_NINGUNA_ABRE =
    '[DOCS-015 INTERNAL] The help files are registered and on disk, but ' +
    'Windows'' help storage (itss.dll) opens none of them. Report it with ' +
    'delphi_report.';

  { %s: los antepasados de una clase, el mas cercano primero, unidos por ' > ' }
  SF_DOCS_ANCESTROS_FMT =
    'Ancestors: %s';

  { %s la ruta del .chm, %x el HRESULT: la excepcion de Lsp.Chm (no sale al
    agente: quien abre una ayuda la recoge) }
  SE_CHM_NO_ABRE_FMT =
    'the help file %s did not open (HRESULT %.8x)';

  // ---- delphi_help ----

  SD_HELP =
    'THE MAP of this server. command=tasks (default): task -> tool ' +
    'table, one line each (read, edit, build, several files at once, ' +
    'rename, tests, deploy). command=tool name=<tool>: ONE whole tool ' +
    '(description + parameters). command=conventions: rules common to ' +
    'all tools (paths, virtual drives, jail, editing by anchor, backups, ' +
    'encodings). Delphi documentation (classes, routines, language): ' +
    'delphi_docs. Start here right after delphi_workspace.';

  SP_HELP_COMMAND =
    'tasks (default) | tool (with name) | conventions';

  SP_HELP_NAME =
    'command=tool: tool name (delphi_edit, or just "edit")';

  SR_HELP_CMD =
    '[HELP-001 INVALID_PARAM] Command must be tasks | tool | conventions.';
  { Un parametro que no es del comando (Lsp.Guard.ParametroQueNoVa): se
    ignoraba en silencio (name con conventions, medido el 20-oct-2026). }
  SR_HELP_NO_VA_CON_COMANDO_FMT =
    '[HELP-009 INVALID_PARAM] "%s" does not go with command=%s (it would ' +
    'be ignored). Nothing was done: %s takes %s.%s';

  SR_HELP_NEED_NAME =
    '[HELP-007 INVALID_PARAM] command=tool needs "name". The ones there are:';

  SN_HELP_ASSUMED_FMT =
    '[HELP-008] (There is no tool "%s"; I took it that you meant %s, the ' +
    'only one that resembles it. If it was not that one, delphi_help ' +
    'command=tasks lists them all.)';

  SR_HELP_NO_TOOL_ALL_FMT =
    '[HELP-002 NOT_FOUND] There is no tool "%s", nor anything resembling ' +
    'it. These are ALL the ones there are: %s';

  SR_HELP_NO_TOOL_FMT =
    '[HELP-003 NOT_FOUND] There is no tool "%s". These resemble what you ' +
    'ask for: %s';

  { Una tool que esta sesion no puede usar (Lsp.PuertaDeLaLlamada.MotivoToolOculta: la
    credencial de solo lectura, sin vault, el vault de solo lectura): tools/list
    no se la anuncia y command=tool la describia entera, y la llamada se
    negaria (V199 de la 1.23.1). El motivo es el texto de la tabla. }
  SR_HELP_TOOL_NO_DISPONIBLE_FMT =
    '[HELP-010 DENIED] %s exists, but not for this session: tools/list does not ' +
    'announce it to you and a call would be refused.%s';

  SN_HELP_TOOL_NOTE =
    '[HELP-004] Same description tools/list serves. If it does not match what the ' +
    'tool does, delphi_report it.';

  SN_HELP_TASKS =
    '[HELP-005] WHAT TO USE FOR EACH THING (the detail is in the ' +
    'description of each tool)'#10#10 +
    'FINDING YOUR WAY'#10 +
    '  where am I, what can I touch ....... delphi_workspace'#10 +
    '  what projects exist (repo/branch) .. delphi_projects'#10 +
    '  what Delphi is on this machine ..... delphi_installs'#10 +
    '  this table, or one whole tool ...... delphi_help'#10 +
    '  search text in the code ............ delphi_search'#10 +
    '  list the files of a folder ......... delphi_list'#10#10 +
    'READING AND UNDERSTANDING'#10 +
    '  read a file, a range or a routine .. delphi_read'#10 +
    '  symbols of a unit .................. delphi_symbols'#10 +
    '  where it is defined / used ......... delphi_definition, ' +
    'delphi_references'#10 +
    '  errors without compiling ........... delphi_diagnostics'#10 +
    '  what components are installed ...... delphi_components'#10 +
    '  what IS this (type and doc) ........ delphi_hover'#10 +
    '  what the RAD Studio help says ...... delphi_docs'#10 +
    '  what parameters this call takes .... delphi_signature'#10 +
    '  what can I write here .............. delphi_completion'#10#10 +
    'WRITING'#10 +
    '  before NEW code: look around ....... conventions, point 14'#10 +
    '  change Pascal by ANCHOR ............ delphi_edit'#10 +
    '  change text that is not Pascal ..... delphi_textedit'#10 +
    '  several files ALL-OR-NOTHING ....... delphi_changeset'#10 +
    '  create project/unit/form/frame ..... delphi_create'#10 +
    '  delete/move/rename/copy a file ..... delphi_delete, delphi_move'#10 +
    '  upload a binary or a chunk ......... delphi_upload'#10 +
    '  rename a symbol .................... delphi_rename_symbol ' +
    '(preview, then mode=apply)'#10#10 +
    'PROJECT'#10 +
    '  framework, platforms, search path .. delphi_config'#10 +
    '  add/remove a unit of the project ... delphi_config add-unit / ' +
    'remove-unit'#10 +
    // banco de descripciones (9-dic-2026): "renombra el proyecto", 0 de 5; el
    // modelo miraba esta tabla y no encontraba como (save-as copia: CFG-149)
    '  rename a project ................... delphi_config save-as, then ' +
    'delphi_delete the old'#10 +
    '  compile ............................ delphi_build'#10 +
    '  know whether it WORKS .............. delphi_test'#10 +
    '  run the program .................... delphi_paserver remote-run ' +
    '(on the target: here only when its profile''s host is this machine)'#10 +
    // (no se pensaba en ella para "existen estos textos en la tabla?": informe de campo, R12 de la 1.38)
    '  read, count rows of its databases .. delphi_db'#10 +
    '  its HTTP APIs, by name ............. delphi_api'#10#10 +
    'FORMS AND STYLES'#10 +
    '  what a class publishes ............. delphi_designer info / prop'#10 +
    '  review a .dfm/.fmx ................. delphi_designer lint / tree ' +
    '/ get / check-binding / layout'#10 +
    '  see a form as the designer does .... delphi_designer preview'#10 +
    '  add a control, change, remove ...... delphi_designer insert / set ' +
    '/ delete'#10 +
    '  FMX styles: view, set, lint ........ delphi_styles'#10 +
    // D5 de la 1.29.3 (Hermes, 15-nov): para regenerar el .bin.style escribio
    // su propio programa; la palabra que buscaba era "binary"
    '  binary style (.bin.style + .res) ... delphi_styles build'#10#10 +
    'TAKING IT AWAY AND DEPLOYING'#10 +
    '  download a file .................... delphi_fetch'#10 +
    '  package a folder ................... delphi_package'#10 +
    '  deploy to a target ................. delphi_build target=Deploy'#10 +
    '  run it there ....................... delphi_paserver remote-run, ' +
    'delphi_adb run'#10 +
    '  Android ............................ delphi_adb'#10 +
    '  see and use a target''s desktop ..... delphi_desktop'#10#10 +
    'GIT AND MEMORY'#10 +
    '  branches, commit, diff, stash ...... delphi_git'#10 +
    '%s'#10 +
    'TALKING TO WHOEVER RUNS THE SERVER'#10 +
    '  report a failure or a friction ..... delphi_report'#10 +
    '  read what was left for you ......... delphi_messages'#10#10 +
    // (en telegrama, 1.33: la linea de renombrar un proyecto la paso de los
    // 4000 que mide test_round8 M4, "un atajo, no el catalogo")
    'WHAT each one is called: here. HOW to call one: delphi_help ' +
    'command=tool name=<it>, its whole description and ALL its ' +
    'parameters (e.g. delphi_create takes the whole source in ' +
    '"content"; delphi_edit, several edits in "edits").'#10#10 +
    'And the common rules: delphi_help command=conventions.';

  SF_HELP_TASKS_VAULT_LEER =
    '  project memory ..................... vault_read, vault_search'#10;

  SF_HELP_TASKS_VAULT_ESCRIBIR =
    '  write to the memory ................ vault_append, vault_patch, ' +
    'vault_create'#10;

  { La credencial de solo lectura: tools/list no le anuncia las tools enteras
    de escritura (Lsp.PuertaDeLaLlamada.ToolHiddenFromList), y la tabla de arriba se las
    nombraria igual (6-oct-2026). }
  { delphi_adb y delphi_desktop sin nada declarado a donde ir (Lsp.PuertaDeLaLlamada,
    moSinDestino; B10 de la 1.28): no se anuncian, y se dice cual y por que.
    Lleva [las de abajo, separadas por coma]. }
  SF_HELP_TASKS_SIN_DESTINO_FMT =
    #10#10'NOT IN tools/list HERE, this workspace declares nowhere for them to ' +
    'go: %s. Only the operator declares that, in the server''s settings; a ' +
    'call is refused until then.';
  SF_HELP_SIN_DESTINO_ADB =
    'delphi_adb (no Android device: AdbAllowedDevices)';
  SF_HELP_SIN_DESTINO_DESKTOP =
    'delphi_desktop (no desktop host: DesktopAllowedHosts or DesktopViewHosts)';
  SF_HELP_SIN_DESTINO_DB =
    'delphi_db (no database project: DbAllowedProjects)';
  SF_HELP_SIN_DESTINO_API =
    'delphi_api (no API project: ApiAllowedProjects)';
  SF_HELP_TASKS_SOLO_LECTURA =
    #10#10'YOUR CREDENTIAL IS READ-ONLY: the tools that only write are not ' +
    'announced to you (they would refuse), and the mixed ones answer only ' +
    'their reading commands - tools/list says which in _meta.access and ' +
    'readOnlyCommands.';

  { Lo que tools/list no anuncia y POR QUE (Lsp.PuertaDeLaLlamada.MotivoToolOculta): un
    agente conto 37 tools donde la documentacion dice 42 y creyo que se
    habian fusionado (Hermes, validacion de la 1.16.0). }
  SF_HELP_TASKS_SIN_VAULT =
    #10#10'NO VAULT IN THIS WORKSPACE: the vault_* tools (the project memory: ' +
    'vault_read, vault_search, vault_append, vault_patch, vault_create) are ' +
    'not in tools/list here, so it has fewer tools than the documentation ' +
    'lists. Nothing was merged or removed: there is no memory to read.';
  SF_HELP_TASKS_VAULT_LECTURA =
    #10#10'THE VAULT IS READ-ONLY HERE: vault_append, vault_patch and ' +
    'vault_create are not in tools/list (they would refuse); vault_read and ' +
    'vault_search work.';
  SF_HELP_TASKS_PERFIL_FMT =
    #10#10'LEFT OUT OF tools/list BY THIS WORKSPACE''S TOOL PROFILE (the ' +
    'operator''s choice): %s.';

  SN_HELP_CONVENTIONS =
    '[HELP-006] HOUSE RULES (they apply to every tool)'#10#10 +
    '1. PATHS. The server''s drives travel VIRTUAL: srvd:, srvc:... Use ' +
    'them as they are in any path parameter; they only exist inside this ' +
    'MCP and never resolve on your disk. What the server SAYS never carries ' +
    'a real drive letter; the CONTENT of a file (delphi_read, a delphi_search ' +
    'hit) travels exactly as it is, with the letters it holds. An answer ' +
    'names a file as you wrote its path: Windows does not tell upper from ' +
    'lower case, and the name on disk keeps its own (delphi_list shows it).'#10#10 +
    '2. THE JAIL. Writing, only inside the "roots" that delphi_workspace ' +
    'reports. Reading, also in the library zone (RTL/VCL/FMX sources, ' +
    'components, SDK): look yes, touch no. Anything outside is always ' +
    'refused, with the reason.'#10#10 +
    '3. EDITING IS BY ANCHOR, not by line number. "old" is ONE whole ' +
    'line, copied literally from what you just read, and it has to be ' +
    'unique; if it appears twice, narrow it down with "atline". Never ' +
    'rewrite a whole file to change three lines: if the anchor fails, ' +
    'the file stays as it was and the answer tells you why. In a batch ' +
    '(edits) the entries apply in order: a one-line anchor without ' +
    '"occurrence" is looked for in the file as the earlier entries left it; ' +
    '"occurrence" counts on the file as it was before the batch.'#10#10 +
    '4. BACKUPS. Every tool that writes leaves a copy in the __delphi-patch ' +
    'trash next to the file, BEFORE touching it. An EDIT keeps one copy ' +
    'per day and file: the version before the first change of the day, ' +
    'which is what restore brings back. Replacing or deleting a WHOLE ' +
    'file (delphi_upload over one, delphi_delete, a changeset delete, ' +
    'to-text / to-binary, an out= that already existed) keeps, EVERY ' +
    'time, what the file said at that moment, stamped, in a drawer that ' +
    'says why: deleted, replaced, before-restore (the answer names the ' +
    'copy). A live file ALWAYS goes through there ' +
    'first: that is the safety net. A move to a dest that does not exist ' +
    'is a rename: nothing is replaced, so no copy; moving it back undoes ' +
    'it. When you no longer need a copy, ' +
    'delphi_delete with purge=true really deletes it, but ONLY inside ' +
    'the trash and only YOURS (see rule 12). In a git repository, ' +
    'delphi_git status never lists the trash; another git does if the ' +
    'repository does not ignore it: the line __delphi-patch/ in its ' +
    '.git/info/exclude hides it, with no versioned file touched.'#10#10 +
    '5. ENCODING AND LINE ENDINGS are kept as they are, each line its ' +
    'own (a form or a style that delphi_designer or delphi_styles writes ' +
    'comes out with one line ending, as the IDE writes it). Do not convert a ' +
    'file in passing; if you need a character that does not fit in its ' +
    'codepage, use the Pascal literal (#$2714) OUTSIDE the quotes, ' +
    'concatenated. accents= in the header of a read or an edit counts the ' +
    'BYTES above 127 of the WHOLE file (not only the lines shown), not the ' +
    'characters: an ' + #$00F1 + ' in UTF-8 is two.'#10#10 +
    '6. SEVERAL FILES AT ONCE: delphi_changeset. Stack (stage), look ' +
    '(preview), apply (commit). Either everything goes in or nothing ' +
    'does, and if something fails halfway, what was already done is ' +
    'undone. unstage removes a single operation.'#10#10 +
    '7. COMPILING IS NOT WORKING: delphi_build says "0 errors", ' +
    'delphi_test says "17 pass, 1 fails". Finish with the second.'#10#10 +
    '8. ONE ERROR BREEDS THE OTHERS. In a failed build start with ' +
    '"firstError": what comes after it is usually its shadow.'#10#10 +
    '9. RUNNING IS OPTIONAL AND IS OFF unless the operator turns it on ' +
    '(AllowTests, AllowRemoteRun, AllowBuildScripts). If it is refused, ' +
    'do not insist: say so with delphi_report and go on with something ' +
    'else. What the operator grants lives in the server''s settings.ini, ' +
    'read ONCE at start-up: if a call they say they allowed is still ' +
    'refused, delphi_workspace tells the two cases apart - with ' +
    'server.settingsChangedNote (SYS-001) the edit is not loaded yet and ' +
    'the server needs a restart; without it, what they wrote is loaded and ' +
    'does not grant it (another section, another key, a typo).'#10#10 +
    '10. THE MAILBOX IS A NOTICE BOARD, NOT PRIVATE MAIL. It is indexed ' +
    'by the id you declare yourself, and all of you working here share ' +
    'the same token: anyone can read, and CONSUME, the mail of an id ' +
    'they guess. Read yours and do not dig into anyone else''s; the ' +
    'operator sends nothing secret through here, and neither do you.'#10#10 +
    '11. HOW TO READ AN ANSWER. Every refusal or failure STARTS with a ' +
    'tag [AREA-NNN OUTCOME], and the OUTCOME says what to do. ' +
    'INVALID_PARAM = the call itself is malformed (a parameter missing, ' +
    'a value with the wrong shape, two that do not combine): fix THE ' +
    'CALL and repeat. NOT_FOUND = the call is right but what it names is ' +
    'not there (a file, an anchor, a profile): find the right name and ' +
    'repeat. DENIED = the call is right and the thing exists, but a rule ' +
    'refuses it or something stands in the way (the jail, read-only, a ' +
    'feature the operator turned off, a file another process holds): the ' +
    'same call will fail again - do what the reason says, or change ' +
    'course. INTERNAL = I broke inside or a piece of my installation is ' +
    'missing; that is ALWAYS my failure, report it with delphi_report. A ' +
    'success declares no outcome. "ok": true says the tool did its job and ' +
    'answered, not that what it found is good: a test run that fails is ok with ' +
    'result "fail", a preview with operations it cannot apply is ok with ' +
    '"unresolved" above 0 - read those fields. The same four codes are in ' +
    'structuredContent.code. A refusal that carries data to recover with ' +
    '(where a bad upload went, from which offset to resend) is a JSON ' +
    'object instead, and its "error" field starts with that tag. A tagged note (a warning, an advice) comes in ' +
    '"note" or in the field of the answer it is about (lint, designer, ' +
    'readerNote, pageNote...): read the whole answer, not one field.'#10#10 +
    '12. WHO YOU ARE. You identify yourself with clientInfo.name: once, in ' +
    'the handshake, and the server binds it to your session; or, in protocol ' +
    '2026-07-28, which has none, in each request (your client does it). ' +
    'With that: delphi_messages reads YOUR mail without typing the id, ' +
    'and what YOU send to the trash only you can purge (another agent ' +
    'that tries gets a DENIED). It is not a password: the token is ' +
    'common to all and the name is what each client declares, so it ' +
    'keeps honest agents from stepping on each other - it does not stop ' +
    'one that lies about its name. Work in YOUR project folder and you ' +
    'will not step on anyone. If your client does not let you set ' +
    'clientInfo.name (it presents itself as "mcp" or with a generic ' +
    'name), pass agent=<your id> to delphi_report and delphi_messages on ' +
    'EVERY call: agent= wins over the handshake. Measured: an agent that ' +
    'was "hermes" by day and "mcp" by night left six notes unread.'#10#10 +
    '13. IF SOMETHING CANNOT BE DONE THROUGH HERE, THAT IS A FINDING. ' +
    'Report it with delphi_report (kind=limitation) with the exact call ' +
    'and what you expected: this whole server has been built from those ' +
    'reports.'#10#10 +
    '14. BEFORE WRITING NEW CODE, LOOK AT THE LANDSCAPE. One search ' +
    'answers most of it: (a) search for what the code DOES - a ' +
    'characteristic line of its body, one per delphi_search (it searches ' +
    'line by line; regex=true when needed) - not for the name you would ' +
    'give it; (b) where else ' +
    'does this rule live? Fix it where it lives, not where you happen to ' +
    'be looking (delphi_references gives the callers); (c) does something ' +
    'like it exist already? Often it is a parameter on what exists, not a ' +
    'sibling (delphi_symbols on a FOLDER says what each unit offers); (d) ' +
    'written twice is a helper with parameters, and a FORMAT (a name, a ' +
    'path, a key) has ONE function that writes it and one that reads it; ' +
    '(e) a diagnosis is a theory until it is measured: measure the cause ' +
    'before changing code for it.'#10#10 +
    '15. WHAT IS CUT, AND HOW YOU KNOW. A number above the maximum of its ' +
    'parameter (timeoutms, maxresults, limit...) is taken as that maximum: ' +
    'the description of the parameter says which. A list cut by its cap ' +
    'says so (pageNote, truncated, notShown); most give the next page ' +
    '(offset), and the ones that have no page (delphi_symbols of a folder, ' +
    'the info of delphi_designer, the files of delphi_test, ' +
    'delphi_components) are narrowed with their filter or a smaller path; ' +
    'delphi_completion, by the letters typed before the cursor (LSP-041). ' +
    'A long line quoted in a warning is cut at 120 characters and ends in ' +
    '"...": delphi_read gives it whole.';

  // ---- delphi_test ----

  SD_TEST =
    'TESTS: difference between "it compiles" and "it works". discover ' +
    '(path = folder or project): test projects below (.dpr using DUnitX, ' +
    'or console one that uses DUnit or whose name says test/spec). run (project = test ' +
    '.dproj): builds and runs that runner; returns STRUCTURED result ' +
    '(counts, failures, exitCode, duration) from the DUnitX or DUnit ' +
    'summary, or a hand-written runner''s PASS/FAIL + ExitCode convention. Run fails on ' +
    'a raising test, and on runner exit with error even with green ' +
    'counts. Running requires AllowTests in workspace. Binary runs in ' +
    'own Windows container on a COPY of its output folder: reads and ' +
    'writes only that copy plus what Windows gives every container (own ' +
    'temp folder, deleted with it; system files); no other file, no ' +
    'network, no network drive. Cut off at timeout and at a quarter of ' +
    'RAM (3 GB at most). Tests here are for LOGIC: what a test reads ' +
    'must travel in its output folder; project built with runtime ' +
    'packages (UsePackages) refused before building (build it whole). ' +
    'What it writes there comes back in "files" (text files with ' +
    'content, capped).';

  SP_TEST_COMMAND =
    'discover (test projects under "path") | run (build and run ' +
    '"project"). Default: run if call has project and no path; else ' +
    'discover.';

  SP_TEST_PATH =
    'discover: folder or project to search for test projects';

  SP_TEST_PROJECT =
    'run: test project .dproj (or .dpr)';

  SP_TEST_CONFIG =
    'run: configuration (not Base). Omitted: project''s selected one ' +
    '(defaultConfig, as delphi_build).';

  { EL argumento con que delphi_test le pasa su filter a un runner: lo compone
    Lsp.TestRunner y lo citan la plantilla de Lsp.Scaffold y las dos frases de
    aqui (S7 del revisor del paisaje de la 1.29.3; estaba a mano en los cuatro) }
  ARG_FILTRO_DEL_RUNNER = '--run:';

  SP_TEST_FILTER =
    'run, optional: test filter for runners that read it (DUnitX ' +
    ARG_FILTRO_DEL_RUNNER +
    '; a delphi_create kind=project-test runner does): fixture by full ' +
    'name or its start (Unit.TFixture), or test by full name ' +
    '(Unit.TFixture.Method); several comma-separated; no wildcards. ' +
    'Runner not reading its command line ignores it.';

  SP_TEST_TIMEOUT =
    'run, optional: maximum run time, milliseconds (default ' + PLAZO_TEST +
    ', maximum ' + TOPE_TEST + '); hung test cut off, answer says so.';

  SP_TEST_NOBUILD =
    'run, optional: true = run existing binary, no build first. Default: ' +
    'builds first.';

  SP_TEST_PLATFORM =
    'run, optional: platform to build and run. Omitted: project''s ' +
    'selected one (defaultPlatform, as delphi_build). Only declared, ' +
    'enabled ones of THIS machine: binary runs here.';

  SR_TEST_PLATFORM_UNKNOWN_FMT =
    '[TEST-001 INVALID_PARAM] "%s" is not a Delphi platform. Valid for ' +
    'running here: %s.';

  SR_TEST_NOBINARY_NOBUILD =
    '[TEST-002 INVALID_PARAM] You asked for nobuild=true (do not build) ' +
    'and there is no binary there to run. Either build first (remove ' +
    'nobuild, or delphi_build with that SAME platform and config), or ' +
    'point to the config that does have a binary.';

  SR_TEST_BINARY_FUERA_FMT =
    '[TEST-036 DENIED] The binary to run resolves to %s, outside the ' +
    'workspace roots. The test runs on a COPY of its folder inside the ' +
    'server, so that folder has to be one the session could build into - ' +
    'inside the roots. With a build, that is checked on the output folder ' +
    '(BUILD-029); with nobuild=true a DCC_ExeOutput that points outside ' +
    'skipped it. Build it (remove nobuild), or point the output inside the ' +
    'workspace.';

  SN_TEST_STALE_FMT =
    '[TEST-003] NOTE: %s is NEWER than the binary I just ran. You ' +
    'touched the code after building it, so these numbers are from the ' +
    'previous version. Remove nobuild=true and launch it again.';

  SN_TEST_NEAR_MISS_FMT =
    '[TEST-004] NOTE: there are %d line(s) that LOOK like a result and ' +
    'that I did NOT count; the first is "%s". Check the format in ' +
    'command=discover ("countsFormat"): the first word has to be ' +
    'PASS/PASSED/OK or FAIL/FAILED/ERROR. If those lines were failures ' +
    'of yours, the verdict above falls short.';

  { Las cuentas en verde y el runner saliendo con error (Lsp.TestRunner.
    ParseOutcome): manda el codigo de salida. Antes salia 'pass' (medido el
    18-oct-2026). }
  SN_TEST_VERDE_CON_SALIDA_FMT =
    '[TEST-034] NOTE: the counts say every test passed, but the runner ' +
    'exited with code %d: something failed outside the tests it counted (a ' +
    'finalization, a leak check, the runner itself - its output says what). ' +
    'The result is fail, from the exit code.';

  SR_TEST_NAME_NOT_PATH_FMT =
    '[TEST-005 INVALID_PARAM] "%s" looks like the NAME of the project, ' +
    'and here its full PATH is needed: dir + name of its entry in ' +
    'delphi_projects or delphi_test discover.';

  SR_TEST_CONFIG_FMT =
    '[CFG-107 NOT_FOUND] The configuration "%s" does not exist in this ' +
    'project. It has these: %s.';

  { config=Base: no es una configuracion que se compile (1.20.2; decia
    CFG-107, "no existe", de una que la vista lista) }
  SR_CFG_BASE_NO_SE_COMPILA_FMT =
    '[CFG-120 INVALID_PARAM] "Base" is not a configuration to build: it is ' +
    'what the configurations inherit from, and the IDE does not build it. ' +
    'The ones this project builds: %s.';

  { la SELECCIONADA (sin config=) que el proyecto no declara: "no existe" de
    un nombre que el agente no habia mandado no se entendia }
  SR_CFG_SELECCIONADA_NO_DECLARADA_FMT =
    '[CFG-121 NOT_FOUND] Without config=, the project builds "%s" - its ' +
    'default <Config Condition="''$(Config)''==''''"> line, or Debug when ' +
    'it has none - and it does not declare it (it declares: %s). Pass ' +
    'config= with one of them; delphi_config set-active config= changes the ' +
    'default where the project has that line.';

  SR_TEST_PLATFORM_FMT =
    '[TEST-007 DENIED] %s cannot be RUN on this machine, and running is ' +
    'what this tool is about. Build for that platform with delphi_build ' +
    'and take it there with delphi_paserver / delphi_adb.';

  SN_TEST_TIMEOUT_NOTE =
    '[TEST-008] TIME RAN OUT and I KILLED the process: it is not that ' +
    'the tests fail, it is that they did not finish, so exitCode is the ' +
    'one of a killed process, not a verdict. The numbers you see are from what it managed ' +
    'to print BEFORE dying, so they are incomplete even if they look ' +
    'good: do not take them as the result. And if "outputTail" comes ' +
    'empty, it is because the output of a console program is kept in a ' +
    'buffer and only written out at the end, so killing it loses it; ' +
    'with Flush(Output) after each line you will see it. If you expect ' +
    'it to take long, raise "timeoutms".';

  SN_TEST_NO_COUNTS_FAILED_FMT =
    '[TEST-009] FAILED. I could not count the tests (the runner does not ' +
    'print a format I understand), but it returned exit code %d, and ' +
    'that is the runner itself saying something went wrong: do NOT take ' +
    'it as good. Look at outputTail to see what failed, and if you want ' +
    'the count, follow countsFormat (first word PASS/OK/FAIL/ERROR per ' +
    'line).';
  { ...y si no escribio NADA, no hay outputTail que mirar ni formato que no se entienda: un
    programa que necesita una ventana acaba asi en el contenedor, que no tiene escritorio
    (medido el 24-dic-2026: el proyecto DUnit de la plantilla del IDE sin consola sale con 1
    en 0,2 s y sin una linea; lo vio la sesion de otro proyecto con Fable 5.2). El runner de
    DUnit abre su ventana salvo en un programa de consola (DUnitTestRunner: IsConsole), y la
    plantilla lo es solo con CONSOLE_TESTRUNNER definido. %d = el codigo de salida }
  SN_TEST_SIN_SALIDA_FMT =
    '[TEST-041] FAILED: the program ended with exit code %d and wrote ' +
    'NOTHING, so no test said a word - it may not have run a single one, ' +
    'and this says nothing about your tests. A program that needs a window ' +
    'ends like this here (the container has no desktop): DUnit''s runner ' +
    'opens its window unless the program is a console one, and the IDE''s ' +
    'DUnit test project is one only with CONSOLE_TESTRUNNER defined ' +
    '(delphi_config set-property name=DCC_Define ' +
    'value=CONSOLE_TESTRUNNER;$(DCC_Define)).';

  SN_TEST_NO_COUNTS =
    '[TEST-010] It finished fine but I could NOT count a single test, so ' +
    'I do not tell you "pass": a binary ending with exitCode 0 does not ' +
    'prove it tested anything. Either the project runs no tests, or its ' +
    'output follows none of the formats I can read (see ' +
    '"countsFormat" in command=discover).';

  { Un filter que no casa nada: DUnitX corre cero tests y sale con 0. Lo que
    casa lo dice su TNameFilter.Match (DUnitX.Filters): el principio del
    nombre de un fixture o el nombre entero de un test, sin comodines. Hermes
    probo '*WritesFile' y 'WritesFile' antes del nombre entero (test
    completo de la 1.21.0, cuatro turnos). }
  SN_TEST_FILTRO_SIN_TESTS_FMT =
    '[TEST-035] filter=%s ran no test. DUnitX takes a fixture by its full ' +
    'name or the start of it (Unit.TFixture) or a test by its full name ' +
    '(Unit.TFixture.Method), several separated by commas - no wildcards.';
  { Un filter con un runner de CONSOLA: le llega como --run:<filtro> y solo vale
    si el programa lee su linea; la respuesta no lo decia y filter=x06 corrio 99
    de 99 (W6 de la 1.29.2). %s = el filtro, dos veces }
  SN_TEST_FILTRO_CONSOLA_FMT =
    '[TEST-040] filter=%s went to this runner as ' + ARG_FILTRO_DEL_RUNNER + '%s on its command ' +
    'line, but it is a console program (PASS/FAIL lines and exit code), not ' +
    'DUnitX: the filter applies only if the program reads its command line ' +
    'itself. The counts of this answer say what ran.';

  SN_TEST_CONSOLE_FORMAT =
    '[TEST-011] For me to count your tests, print ONE LINE PER CHECK ' +
    'whose FIRST WORD is PASS, PASSED or OK when it goes well, and FAIL, ' +
    'FAILED or ERROR when it goes wrong, followed by the description: ' +
    '"PASS sum of two integers" / "FAIL invalid email: expected False". ' +
    'Upper or lower case does not matter, and neither do leading spaces; ' +
    'what has to be exact is the WORD: "PASSABLE" does not count (it is ' +
    'not PASS), and "[ OK ] 12 something" does not either (it starts ' +
    'with a bracket). If you print lines that resemble it and do not ' +
    'count, I tell you in "linesNotCounted". And end with an ExitCode ' +
    'other than 0 if something failed. With DUnitX, or a DUnit runner on ' +
    'the console, none of this is needed: its own summary is read.';

  SN_TEST_RUNS_ON =
    '[TEST-012] command=run builds AND runs the SAME platform: the ' +
    'project''s own unless you pass platform=, the one delphi_build ' +
    'builds by default too. The program runs in a Windows container on a COPY of its ' +
    'output folder, with it as the current directory: it reads and ' +
    'writes that copy and, besides it, only what Windows gives every ' +
    'container (its own temp folder, deleted with it, and the system ' +
    'files under Windows and Program Files). ' +
    'TPath.GetTempPath comes back empty in there, so a file a Delphi ' +
    'test puts in it lands in the copy. Data files your tests read have ' +
    'to be in the output ' +
    'folder (copied there by the build, or written by the test itself): ' +
    'a path into the project (..\..\data) does not exist in there. No ' +
    'network: a connection to localhost hangs until TCP gives up (about ' +
    '21 s). What the test writes comes back in "files".';

  SN_TEST_NOBUILD_NOTE =
    '[TEST-013] nobuild=true: I did NOT build anything, I ran the binary ' +
    'that was already there ("builtAt" says when it is from). If you ' +
    'touched the code after that date, these numbers are from another ' +
    'program.';

  { Un parametro que no es del comando (Lsp.Guard.ParametroQueNoVa; decima). }
  SR_TEST_NO_VA_CON_COMANDO_FMT =
    '[TEST-025 INVALID_PARAM] "%s" does not go with command=%s (it would ' +
    'be ignored). Nothing was done: %s takes %s.';

  { Dice lo que toma cada comando (Hermes, 1.18.0: TEST-014 y TEST-015
    seguidos le costaron dos llamadas para ver cual era cual). }
  SR_TEST_CMD_FMT =
    '[TEST-014 INVALID_PARAM] "%s" is not a command of delphi_test: it is ' +
    'discover (with path: the folder or project to search under) or run ' +
    '(with project: the test .dproj). With no command, a call with project ' +
    'and no path is a run, and any other is a discover.';

  SR_TEST_NEED_PATH =
    '[TEST-015 INVALID_PARAM] discover needs "path" (the folder or the project ' +
    'under which to search). A call with no command is a discover unless it ' +
    'carries "project" and no "path": to run a test project, command=run ' +
    'project=<its .dproj>.';

  SR_TEST_NEED_PROJECT =
    '[TEST-016 INVALID_PARAM] run needs "project" (the .dproj of the test ' +
    'project). command=discover lists them for you.';
  { un filtro con una comilla: el runner de DUnitX la lee con ParamStr, donde
    solo agrupa; cerraba el filtro y lo de detras eran otras opciones del runner
    (revisor del paisaje de la 1.26, 23; la regla de RUN-025). %s = el filtro, %s =
    el caracter que no llega (CaracterQueNoLlega: U+0009; Qwen, dirigido de la 1.27) }
  SR_TEST_FILTRO_COMILLA_FMT =
    '[TEST-037 INVALID_PARAM] The filter (%s) has %s, a double quote or a control ' +
    'character: the test runner, a Delphi program, reads its command line with ' +
    'ParamStr, where a double quote only groups and a NUL ends the line. Name ' +
    'the tests without it. Nothing was run.';

  SR_TEST_NOPATH_FMT =
    '[TEST-017 NOT_FOUND] %s does not exist.' + SF_RUTA_NO_EXISTE_SALIDA;

  { ...con el camino de UNA llamada: en el arnes de 92 preguntas de Hermes con
    qwen3.8-flash-next (5-dic-2026) seis comprobadores de consola (SearchUrlCheck,
    LeapYearsHost...) costaron 5-10 llamadas cada uno rehaciendo el proyecto con otro
    nombre; save-as lo hace en una (medido en produccion) y nadie lo uso }
  SR_TEST_NOTATEST_FMT =
    '[TEST-018 INVALID_PARAM] %s does not look like a test project. What counts ' +
    'as one is a .dpr that uses DUnitX, or one with {$APPTYPE CONSOLE} that ' +
    'uses a unit of DUnit (DUnitTestRunner, TestFramework...) or ' +
    'whose name has the word test, tests, testing, spec or specs, starts with ' +
    'test or spec, or ends with tests or specs (MyAppTests, unit_tests, ' +
    'mormot2tests - not Latest). A console checker with another name becomes ' +
    'one in ONE call: delphi_config command=save-as project=<its .dproj> name=<its name>Tests (the ' +
    'units stay where they are). If yours is one and I do not ' +
    'detect it, say so with delphi_report: the criterion is refined with ' +
    'real cases.';

  SR_TEST_NOBINARY =
    '[TEST-019 INTERNAL] I cannot find the test project''s binary ' +
    'after building. Build by hand with delphi_build and look at what it ' +
    'declares in "output".';

  SR_TEST_DISABLED =
    '[TEST-020 DENIED] Running tests is OFF on this server. The operator ' +
    'turns it on with [Workspace.<name>] AllowTests=1 in the ' +
    'settings.ini next to the executable (or DELPHI_MCP_ALLOW_TESTS=1) ' +
    'and restarts. It is the only thing that runs on this machine: a ' +
    'binary from a project in the jail, in a container of its own and ' +
    'with a timeout. command=discover does work without it.';

  SN_TEST_NONE =
    '[TEST-021] There are no test projects under there. What counts as ' +
    'one is a .dpr with DUnitX or a console one whose name has the word ' +
    'test or spec, starts with it or ends with tests or specs (MyAppTests, ' +
    'unit_tests, mormot2tests).';
  { %s: la carpeta que se recorrio, la del fichero que se dio como path }
  SN_TEST_DISCOVER_FICHERO_FMT =
    '[TEST-038] path is a file, so discover searched the folder that holds ' +
    'it, %s, and everything under it. A test project''s .dpr is often above ' +
    'its test units: give that folder.';

  SN_TEST_DISCOVER_NOTE =
    '[TEST-022] Run them with command=run project=<dir + name from the ' +
    'list> (the .dpr: run takes it for its .dproj). One with ' +
    'hasDproj=false cannot be built or run here (delphi_build takes a ' +
    '.dproj): opening it once in the IDE creates it, or create the test ' +
    'project with delphi_create kind=project-test.';

  SN_TEST_BUILD_FAILED =
    '[TEST-023] The test project does NOT compile, so there is nothing ' +
    'to run: look at "build.errors" (and "missingUnits" if a unit is ' +
    'missing). Fix that first.';

  // TEST-024 (de donde sale el veredicto, el contenedor) iba en cada
  // ejecucion; se retiro el 4-oct-2026: lo dice la descripcion de la tool.

  { La jaula de delphi_test: un contenedor por ejecucion (Lsp.Sandbox,
    2-oct-2026). Falla cerrado: sin contenedor, el test no corre. }
  SR_TEST_CONTENEDOR_FMT =
    '[TEST-026 INTERNAL] I could not prepare the Windows container the ' +
    'test runs in (code %s: %s), so I did NOT run it: a test never runs ' +
    'outside one. It is a problem of this server, not of your project: ' +
    'tell the operator.';

  SR_TEST_LANZAR_FMT =
    '[TEST-027 INTERNAL] Windows did not start the test inside its ' +
    'container (error %d: %s), and it was NOT run outside it either. ' +
    'The build is fine; if it happens again, tell the operator.';

  SR_TEST_PAQUETES_FMT =
    '[TEST-028 INVALID_PARAM] %s is built with runtime packages in %s/%s ' +
    '(UsePackages), and a test runs here as ONE whole binary: its ' +
    'container reads no .bpl of components or of your project (only ' +
    'those under Program Files), so the program would not even start. ' +
    'Build the test project without runtime packages for that ' +
    'configuration and run it again. Nothing was built.';

  SR_TEST_COPIA_TOPE_FMT =
    '[TEST-029 DENIED] The output folder of this test is too big to copy ' +
    'into its container (more than %d MB without the .dcu and .rsm ' +
    'files). Give the test project an output folder of its own ' +
    '(DCC_ExeOutput) instead of one it shares with big binaries.';

  SR_TEST_COPIA_FMT =
    '[TEST-031 INTERNAL] I could not copy the output folder of this test ' +
    'into its container (%s), so it did NOT run. Look at what that ' +
    'folder holds - a broken link, a file another program keeps open - ' +
    'and run it again.';

  { El job object es obligatorio en el contenedor: si el test no se puede
    confinar en uno, no corre (fail-closed, revision Opus 4.8 de la 1.11.0).
    Sin el codigo de Windows: cuando el job no se crea, GetLastError es basura
    de una llamada previa (medido: "error 18"). }
  SR_TEST_SIN_JAULA =
    '[TEST-032 INTERNAL] I could not confine the test to its Job Object, so ' +
    'it was NOT run: a test never runs unconfined here. It is a problem of ' +
    'this server, not of your project: tell the operator.';

  SN_TEST_FICHEROS_RECORTE_FMT =
    '[TEST-030] Not every file in "files" came back whole: the content of ' +
    'each text file is capped at %d characters and all of them together ' +
    'at %d (an emoji counts as two; "truncated" marks the cut ones), and ' +
    'a file over %d MB, or one past the total, comes without it - ' +
    '"noContent" says why for each file. Write a shorter log, or print ' +
    'what matters to the output.';

  SN_TEST_FICHEROS_FUERA_FMT =
    '[TEST-033] The test left %d more files that are not in "files": the ' +
    'list stops at %d. Write fewer files, or print what matters to the ' +
    'output.';

  { Un proceso del test choco con el tope de memoria de su job (lo avisa
    Windows: Lsp.BuildRunner.TopeDeMemoriaAlcanzado); %d = el tope, en MB (B6
    de cierre-final-1-29-1) }
  SN_TEST_TOPE_MEMORIA_FMT =
    '[TEST-039] A process of this test asked for memory past the cap of its ' +
    'container, %d MB for all its processes together (a quarter of this ' +
    'machine''s memory, 3 GB at most), and Windows refused it: an out-of-memory error in ' +
    'the test comes from that cap. Use less memory in the test, or free what it no ' +
    'longer needs.';

  // Un contenedor que Windows no quiso borrar: lo barre el siguiente
  // arranque (PurgaContenedoresHuerfanos), y queda apuntado (revision de la
  // 1.11.0: se perdia sin rastro)
  SL_TEST_CONTENEDOR_NO_BORRADO_FMT =
    'delphi_test: the container %s was not deleted (0x%s); the next start ' +
    'of this server purges it';
  // ...y su gemela, la copia que no se pudo borrar
  SL_TEST_COPIA_NO_BORRADA_FMT =
    'delphi_test: the copy %s was not deleted (%s); the next start of this ' +
    'server purges it';
  // ...y el puesto de esa copia: su SID tiene permiso en ella, y la siguiente
  // ejecucion del puesto la heredaria (C29 de la 1.27)
  SL_CONTENEDOR_PUESTO_RETIRADO_FMT =
    'the container slot %s is out of use until what it left (its folder, or ' +
    'a profile Windows did not remove) can be removed: the next run in that ' +
    'slot would have reached it';
  // ...y sin ningun puesto libre: un contenedor de una sola ejecucion, que gasta
  // una entrada de la sesion de Windows (C29 de la 1.27)
  SL_CONTENEDOR_SIN_PUESTO_FMT =
    'all %d container slots of this server are taken or out of use: this run ' +
    'uses a container of its own, which takes one more entry of the Windows ' +
    'session until it ends';

  // La purga de 15 dias: un dia de la papelera que no se deja quitar (lo que
  // el guard niega, algo abierto dentro) se queda y se reintenta en cada
  // purga. Se DICE una vez por dia mientras viva el servidor: el juicio que lo
  // retiene se queda y la papelera la vacia el operador (David, 11-oct-2026)
  SL_PAPELERA_DIA_SE_QUEDA_FMT =
    'trash: the day %s stays (%s). Every purge tries it again; if it is ' +
    'not needed, an operator removes it by hand (said once while this ' +
    'server runs)';

  // EsperaJobVacio: el job del test no se pudo matar o consultar. No corta la
  // limpieza (va acotada por plazo), pero queda en el log (revision Opus 4.8)
  SL_TEST_JOB_TERMINAR_FMT =
    'delphi_test: could not terminate the test Job Object (error %d); ' +
    'waiting for its processes to end on their own';
  SL_TEST_JOB_CONSULTAR_FMT =
    'delphi_test: could not query the test Job Object (error %d); stopped ' +
    'waiting for its processes - the copy is cleaned up anyway';
  // QuitaCarpetasCreadas no pudo quitar una carpeta que creo la llamada: con el
  // codigo de Windows, para saber quien la tenia (V45 de la 1.27)
  SL_CARPETA_CREADA_SE_QUEDA_FMT =
    'a folder this call created could not be removed (Windows error %d): %s';

  // Un hijo de RunCore que acabo por su cuenta SIN finalizar (su Job lo mato
  // por una excepcion sin tratar, revento un paquete de diseno): dejaba sus
  // atomos del RTL y nadie lo veia (medido el 20-oct-2026). Queda en el log
  // con su codigo, y lo que dejo se limpia
  SL_HIJO_SIN_FINALIZAR_FMT =
    '%s ended with code 0x%.8X without finalizing (an unhandled exception ' +
    'kills it inside its Job, or it crashed): %d RTL atom(s) it left were ' +
    'cleaned';
  // ...y los procesos que un hijo de RunCore dejo vivos dentro de su Job, que
  // el Job mata al cerrarse (8-nov-2026): %s el programa del hijo, %d cuantos
  // quedaban, %d los atomos que dejaron y se limpiaron
  SL_NIETOS_SIN_FINALIZAR_FMT =
    '%s left %d process(es) running inside its Job, killed when the Job ' +
    'closed: %d RTL atom(s) they left were cleaned';

  // El contenedor no arranca si su estacion/escritorio no concede acceso a
  // los AppContainers (ALL APPLICATION PACKAGES): user32 falla al iniciar
  // (0xC0000142). WinSta0\Default la trae; la estacion de un SERVICIO (sesion
  // 0) no. Medido 3-oct-2026: era por que delphi_test fallaba en produccion.
  SL_TEST_ESTACION_FMT =
    'delphi_test: could not grant AppContainers access to the %s (error %d); ' +
    'a test launched from a Windows Service would fail to start (0xC0000142)';

  // ---- delphi_designer ----

  SD_DESIGNER =
    'FORMS AND COMPONENTS, structured: never guess what a class ' +
    'publishes or a form contains (each command in "command"). Classes ' +
    'from the active Delphi''s source (installed components with source ' +
    'too). Read: info, prop, tree, get, lint, check-binding, layout. ' +
    'Draw: preview, as the IDE designer shows the form. Edit (form and ' +
    'unit, as the IDE''s writer stores them): insert, set, delete, ' +
    'flatten. Add a component: insert, never a hand-written block ' +
    '(except a class not in the table: its refusal says how); ' +
    'properties: set (several: props; several components at once: items); ' +
    'remove one: delete; then preview. One edit of a form at a time: ' +
    'another meanwhile (SYS-043), or one finding the form changed ' +
    '(DSGN-144), writes nothing; repeat it.';

  SP_DESIGNER_COMMAND =
    'info (every property a class really publishes: kind, type; events ' +
    'apart) | prop (one property in detail: legal enum/set members; what ' +
    'an integer with named constants takes (TColor, TCursor...)) | tree ' +
    '(component tree: name, class, line) | get (one component''s block, ' +
    'verbatim; an image''s data: only where it is) | lint (IDE''s own form parser first; then properties the ' +
    'class does not publish and values their type refuses, judged as set ' +
    'judges them (property of a project class: left to set); objects it ' +
    'cannot check (class not in table, or ambiguous) and unknown ' +
    'StyleLookups: apart, as notes) | check-binding (.dfm against its ' +
    'class in the .pas: component without published field, event naming ' +
    'an unpublished method or one of another signature, published field ' +
    'without component or of another class, duplicate name, FMX control whose styled ' +
    'presentation unit the .pas does not use - all COMPILE, then fail ' +
    'when the form is created; one that loads without its field, apart: ' +
    'code cannot name it; a unit the IDE adds to the interface uses on save ' +
    'that is in the implementation: E2004 from that save) | layout (WHERE things end up: Align ' +
    'resolved; returns each control''s rectangle, plus those of size ' +
    'zero, outside their container, overlapping, or clipped by ' +
    'surrounding bands) | to-text (BINARY .dfm, or UTF-16/32 text form ' +
    'the IDE will not load, to IDE text; backup first; reading never ' +
    'needs it) | to-binary (back to the resource-wrapped form the IDE ' +
    'writes) | preview (PNG in this answer of what the IDE designer ' +
    'shows for the .dfm/.fmx: design mode, IDE''s installed packages, no ' +
    'project code run, nothing on any screen; fidelity says how it was ' +
    'painted) | insert (NEW component: classname; component (its Name); ' +
    'parent (default: form). At 10,10 (aligned: where its Align puts it; ' +
    'non-visual: free spot of the form, or inside parent=, as a TMenuItem in ' +
    'its menu), among its siblings where the IDE ' +
    'keeps it; published field into the form''s class; into the interface uses ' +
    'what the IDE puts there on save: the units of its class line and of its ' +
    'editors (FMX: also its styled presentation unit, FMX.Grid.Style for a ' +
    'grid), moved from the implementation if there. Answer: its numbered block) | set ' +
    '(ONE property: prop + value, checked BEFORE writing against ' +
    'property type and class (one stored by code, or inside an item: by ' +
    'IDE''s own form reader); also writes what the IDE changes in others ' +
    '(othersWritten). parent=, before=, after= or index= alone: move or ' +
    'reorder it. prop=Name: renames component, its field, its ' +
    'default-named handlers, form lines naming it; on the form itself, ' +
    'the whole form: class, variable, their uses in code, embedding forms, its project. ' +
    'prop=ClassName: a class of its own line (descendant or ancestor), its field and uses ' +
    'too, children stay; what it would lose: refused; another kind: insert, parent=, delete) | ' +
    'delete (component, ' +
    'its content, references to it in the form, its field, its EMPTY ' +
    'handlers; refused while one of its own methods has code - the ' +
    'answer lists them with their line, to clean first) | flatten ' +
    '(inherited form stops inheriting, written whole; its class takes ' +
    'the topmost form''s base and inherited fields; refused while a ' +
    'handler lives only in a class it leaves). Default: info';

  SP_DESIGNER_PATH =
    'All commands but info/prop: .dfm or .fmx file, binary .dfm ' +
    'included; insert, set, delete, flatten require text ' +
    '(command=to-text converts it). insert, delete, flatten, a rename, ' +
    'a class change also write its unit (same-name .pas); renaming the form itself, ' +
    'every file of its project naming it';

  SP_DESIGNER_CLASS =
    'info/prop: component class (TButton, TEdit, TLayout). insert: new ' +
    'component''s class';

  SP_DESIGNER_PROP =
    'prop, set: property, dotted for a sub-property (Font.Size, ' +
    'TextSettings.HorzAlign); set, inside a collection item already written: ' +
    'Columns[2].Title.Caption';

  SP_DESIGNER_COMPONENT =
    'get: component Name as in the form (object <Name>: <Class>). tree: ' +
    'its subtree only. layout: its boxes only, whole-form coordinates. ' +
    'preview: image cropped to ' +
    'it (inside an inline frame: Frame1.Name). set/delete: target ' +
    'component. insert, optional: new Name, also its text when the class ' +
    'shows one; omitted: IDE''s own (Button1, Button2...)';

  SP_DESIGNER_FRAMEWORK =
    'info/prop: vcl | fmx, default vcl. preview: the file decides; if ' +
    'given, must agree';

  SP_DESIGNER_FILTER =
    'info, optional: properties whose name contains this text, also one ' +
    'level into object properties (TextSettings.HorzAlign)';

  { tree con tope de niveles (nota de Hermes: un form grande daba un arbol
    enorme y no habia forma de pedir solo lo de arriba; 4-oct-2026) }
  SP_DESIGNER_MAXDEPTH =
    'tree, optional: levels shown (1 = form only, or only component= ' +
    'when given; 0 or empty = all)';

  { preview (RenderForm, 1.17.0): el estado de vista, el estilo, los no
    visuales y donde cae el PNG. inline y maxwidth: la cabeza del disenador
    y la regla de la familia de captura (SP_CAPTURE_INLINE_RULE y
    SP_CAPTURE_MAXWIDTH_RULE). }
  SP_DESIGNER_STATE =
    'preview, optional: VIEW state applied before drawing, never written ' +
    'to the file: Component.Property=Value (inline frame: ' +
    'Frame1.Component.Property=Value; sub-property dotted: ' +
    'Label1.TextSettings.FontColor=claRed), several separated by ; ' +
    '(PageControl1.ActivePage=TabSheet2;Edit1.Text=hello). A value with ' +
    '; in single quotes, as in props (Edit1.Text=''a;b''). Property ' +
    'holding a component: component name. No double quotes.';

  SP_DESIGNER_STYLE =
    'preview, optional. VCL: .vsf file, or none (default, as designer). ' +
    'FMX: empty = form''s own StyleBook (as designer); none = Windows ' +
    'default; .style file; or platform of designer''s Style list ' +
    '(android, ios, win11...). File by absolute path. Only for THAT ' +
    'image: nothing written.';

  { lint styles= (C3 de la 1.29) }
  SP_DESIGNER_STYLES =
    'lint, optional: .style file or folder the form takes its styles ' +
    'from; StyleLookups judged against it.';

  { insert items= (C4 de la 1.29) }
  SP_DESIGNER_ITEMS =
    'insert / set, optional: several in ONE write, all or nothing. ' +
    'insert: list of {classname, component, parent, props}, each as a ' +
    'single insert takes them; parent may be an earlier entry. set: list ' +
    'of {component, prop, value} or {component, props}, each judged on ' +
    'what the previous one left (prop=ClassName: a batch of class changes only); ' +
    '"append": true as in append.';

  SP_DESIGNER_NONVISUAL =
    'preview, optional: true = draw non-visual components (TTimer, ' +
    'TActionList, datasets...) where the designer puts them, icon and ' +
    'name. Default false (answer''s nonVisual lists them anyway).';

  SP_DESIGNER_OUT =
    'preview: save' + SP_CAPTURE_OUT_RULE;
  SP_DESIGNER_INLINE =
    'preview, default true: the PNG' + SP_CAPTURE_INLINE_RULE;
  SP_DESIGNER_MAXWIDTH =
    SP_CAPTURE_MAXWIDTH_RULE +
    '. Divide what you measure on it by the answer''s inlineScale for ' +
    'capture pixels, or convert to form units with the answer''s frame.';
  { la escala de pantalla de la preview (C2 de la 1.29) }
  SP_DESIGNER_SCALE =
    'preview, optional: Windows display scale, percent (150, 200...); ' +
    'answer''s frame and componentRect stay in form units.';

  { insert / set (1.17.0) }
  SP_DESIGNER_PARENT =
    'insert: receiving container, by Name; also the owner of what lives ' +
    'inside another component (menu item, dataset field, action, FMX ' +
    'animation or effect). set: MOVE the component with ' +
    'its children into this container; alone (no prop, no value); keeps ' +
    'Left/Top, now relative to the new parent.';

  SP_DESIGNER_VALUE =
    'set: new value as the form file writes it: 120, True, alClient, ' +
    '[akLeft, akTop], clRed, a component Name (PopupMenu1) or a ' +
    'published event handler with the event''s signature; nil clears ' +
    'either. String quoted (''OK'', ''Acci''#243''n'') or not (OK), written as ' +
    'the IDE does (accents as #N). List (TStrings: Lines, SQL) or ' +
    'collection (Columns): whole, on several lines if needed: ( ''a'' ''b'' ' +
    ') or < item ... end > (with append, only the new items).';

  SP_DESIGNER_APPEND =
    'set, optional: true = the items of value (< item ... end >, one or ' +
    'several) are ADDED at the end of collection prop; those already there ' +
    'stay as they are and are not sent.';

  SP_DESIGNER_PROPS =
    'insert / set, optional: SEVERAL properties, Prop=value pairs ' +
    'separated by ; (Caption=Save;Left=24;Font.Style=[fsBold]), each ' +
    'value as in "value". A ; inside a quoted value does not split; a ' +
    'quote not starting the value is a plain letter (Caption=Don''t). ' +
    'insert: initial properties of the new component; set: instead of ' +
    'prop/value. All or none: one fails, nothing written. Name only ' +
    'alone (a rename takes no other property); ClassName by prop=, never here.';

  SP_DESIGNER_BEFORE =
    'set, optional: component just BEFORE this sibling (its Name, same ' +
    'parent); alone. An order the IDE''s own writer would not keep: ' +
    'refused, with the order it would save.';
  SP_DESIGNER_AFTER =
    'set, optional: component just AFTER this sibling (its Name); alone; ' +
    'checked as before= is.';
  SP_DESIGNER_INDEX =
    'set, optional: component''s position among its siblings in the file, ' +
    '1 = first; alone; checked as before= is. File order = z-order (a ' +
    'later one drawn on top); TabOrder = keyboard order.';

  { Un parametro que no es del comando (Lsp.Guard.ParametroQueNoVa; decima). }
  SR_DESIGNER_NO_VA_CON_COMANDO_FMT =
    '[DSGN-047 INVALID_PARAM] "%s" does not go with command=%s (it would ' +
    'be ignored). Nothing was done: %s takes %s.';

  { [los comandos, de la tabla que los juzga: Mcp.Tools.Designer.COMANDOS_DEL_DISENADOR; era una lista
    a mano y no tenia flatten (Mistral 5 Nano, completo de la 1.35)] }
  SR_DESIGNER_CMD_FMT =
    '[DSGN-001 INVALID_PARAM] Command must be %s';

  { delphi_designer command=preview: el renderizador (Lsp.FormRender) }
  SR_DESIGNER_SIN_RENDER_FMT =
    '[DSGN-060 INTERNAL] The form renderer %s is not next to the server. ' +
    'It ships in the release zip beside DelphiLspMcp.exe; the ' +
    'operator copies it there. tree, get, lint and layout read a text form ' +
    'without it (a binary one, it converts as the IDE does).';

  SR_DESIGNER_RENDER_FALLO_FMT =
    '[DSGN-061 INTERNAL] The renderer could not draw %s: %s. The usual ' +
    'causes: a design package the form needs failed while loading, or a ' +
    'component failed while painting (that takes the renderer down, never ' +
    'the server). tree and layout read the file without loading anything.';
  { El conversor del IDE - el ayudante de 32 bits con --convert, como el IDE
    (V71 de la 1.23.1) - no contesto, o fallo por lo suyo: lo que no
    convierte el CONTENIDO lo dicen DSGN-044 y DSGN-046. %s = el ayudante,
    %s = por que }
  SR_DSGN_CONVERSOR_FALLO_FMT =
    '[DSGN-174 INTERNAL] The IDE''s form converter (%s, which converts in 32 ' +
    'bits as the IDE does) could not convert the form: %s. Nothing was ' +
    'written.';
  { El LECTOR del IDE no carga el form (NOTLOADED= del ayudante): es el
    fichero, no el renderizador - antes salia como DSGN-061 INTERNAL, y con un
    valor que el Ignore se saltaba, solo "Stream read error" (DSGN-061 de la
    1.20, Hermes). %s = el form; %s = lo que dijo el lector, una linea por
    error (SF_DSGN_LINEA_AVISO_FMT / SF_DSGN_LECTOR_SIN_LINEA_FMT). }
  SR_DESIGNER_NO_CARGA_FMT =
    '[DSGN-153 INVALID_PARAM] Nothing was rendered: the IDE''s own form ' +
    'reader does not load %s - the IDE would not open it either, and the ' +
    'program dies creating it. It is the file, not the renderer. What the ' +
    'reader said:%s'#10'Fix that line (delphi_designer set, or delphi_edit) ' +
    'and preview again.';
  { preview con propiedades que el lector se salto (el Ignore del IDE): que
    guie al modelo, no solo que lo cuente (David, 7-oct-2026). La escrita en un
    frame en linea o un ancestro lleva su fichero (Hermes, dirigido de la 1.26:
    la nota prometia una linea que no traia) }
  SN_DESIGNER_PREVIEW_IGNORADAS =
    '[DSGN-114] These properties were skipped as the IDE''s Ignore would, and ' +
    'the rest was drawn. The form will fail to open until they are fixed (the ' +
    'program cannot create it, and the IDE asks to ignore each one): set them ' +
    'with delphi_designer set, or remove them - line says where each one is; ' +
    'file, when it is written in a file this form loads (an inline frame''s, ' +
    'an ancestor''s), says which: fix it there.';
  { ...salvo si el form se leyo SIN un ancestro (PARTIAL=): lo saltado puede
    ser solo lo que ese ancestro aporta, no un defecto del form (una vista FMX
    sin su maestro salia en blanco y "no abrira"; 18-oct-2026). %s: lo que falto }
  SN_DESIGNER_PREVIEW_IGNORADAS_PARCIAL_FMT =
    '[DSGN-156] The form was read WITHOUT one of its ancestors (%s: no .pas next ' +
    'to it says which class it inherits from, or no form of this folder that ' +
    'the IDE loads has that class - warnings says which): what was skipped ' +
    'may be just what that ancestor brings, not a ' +
    'defect of this form. The IDE opens it with its ancestors: preview the ' +
    'ancestor, or put the .pas that declares the class next to it (an FMX ' +
    'view, <unit>.<View>.fmx, is read on top of <unit>.fmx when that unit''s ' +
    '.pas declares it with {$R *.<View>.fmx}, as the IDE writes it).';
  { ...y lo que el lector salto SIN nombrar una propiedad del form, o de las
    partes de un componente que elige por una clase que no esta instalada
    (la del proyecto): no es un defecto del fichero que esta preview pueda
    afirmar (corpus del 18-oct-2026). %s: los motivos, los mismos del DSGN-154
    del lint (Lsp.FormRender.MotivosNoConfirmados: el componente, la propiedad y
    la clase de las partes; S2 de la revision del preview, 7-dic-2026) }
  SN_DESIGNER_PREVIEW_IGNORADAS_NO_CONFIRMADAS_FMT =
    '[DSGN-163] Skipped by the IDE''s reader because of an exception that is ' +
    'not a reader error (the code of a component in this environment), or ' +
    'under parts a class of the project provides (which the reader does not ' +
    'load): not the file, as far as this preview can tell - %s';
  { ...y lo saltado de la RAIZ que es de su clase y no de la form (o el frame)
    en la que la lee el lector: un TQuickRep, un TForm3D, un TWebModule, un
    modulo de datos FMX (Lsp.DesignerMeta.DeLaRaizQueElLectorNoVe; corpus del
    18-oct-2026). %s la form o el frame, %s la clase de la raiz, %s lo saltado }
  SN_DESIGNER_PREVIEW_RAIZ_NO_VISTA_FMT =
    '[DSGN-157] Skipped by this preview, not by the IDE: it reads the root into ' +
    'a %s, and this root is a %s, whose own properties a %s does not have (%s). ' +
    'The IDE creates the root as its own class and loads them; nothing to fix ' +
    'in the form for these.';
  { ...salvo lo que publica una clase del USUARIO en la raiz: el renderizador
    no carga sus clases, la forma real si las lee (1.19.2) }
  SN_DESIGNER_PREVIEW_DEL_USUARIO_FMT =
    '[DSGN-152] Published by your own classes, which the renderer cannot ' +
    'load: %s. The real form reads them, and the IDE would skip them the ' +
    'same way without those classes: not an error of the form.';
  { El recorte lo hace el SERVIDOR (RecortaPngBytes), con la imagen ya pintada:
    decir que el renderizador no pudo dibujar era falso (segunda revision de
    la 1.17.0) }
  SR_DESIGNER_RECORTE_FALLO_FMT =
    '[DSGN-113 INTERNAL] %s was drawn, but cropping the image to %s failed: ' +
    '%s. Without component the whole form comes back.';

  SR_DESIGNER_RENDER_TIEMPO_FMT =
    '[DSGN-062 DENIED] %s did not answer in %d s and was stopped: something ' +
    'in the form waits (a package, a dialog it could not show). Nothing ' +
    'reached the server''s desktop.';

  { El servidor lo paro y lo ultimo que dijo el ayudante (PHASE=) es que cargaba
    los paquetes del IDE: no es el form (1.26; el ayudante, con su vigia, dice
    RENDER-027 por si mismo) }
  SR_DESIGNER_RENDER_PAQUETES_TIEMPO_FMT =
    '[DSGN-187 DENIED] %s was stopped after %d s while it was still loading the ' +
    'IDE''s design packages, before the form. Repeat the same call: an antivirus ' +
    'checks a package the first time it sees it, and what it checked stays checked.';

  // %0:s el ayudante, %1:d el sufijo de sus paquetes (el CompilerVersion del compilador que hizo el
  // grupo, el mismo que hizo los renderizadores: 370 en Delphi 13), %2:x el codigo. Nombraba la
  // version de Delphi del servidor: en uno con Delphi 12 mandaba a la carpeta equivocada (A04 de la
  // auditoria externa de la 1.35, medido en las importaciones del zip publicado)
  SR_DESIGNER_RENDER_SIN_BPL_FMT =
    '[DSGN-063 INTERNAL] %0:s could not start: Windows did not find its ' +
    'runtime packages (rtl%1:d.bpl, vcl%1:d.bpl, fmx%1:d.bpl; code 0x%2:.8x). They come ' +
    'with the RAD Studio these renderers were built with, whose bin folder has to be on ' +
    'the PATH of the account the server runs as; another version of RAD Studio does not ' +
    'have them.';

  { %0:s: el ayudante; %1:s: el protocolo que dijo, o SF_NINGUNO; %2:d: el del
    servidor (FR_PROTOCOLO_VERSION). Los dos salen del mismo build: lo que fuera
    que contestase uno de otra version se leeria mal y sin ruido (V25) }
  SR_DESIGNER_RENDER_OTRA_VERSION_FMT =
    '[DSGN-184 INTERNAL] %0:s speaks protocol %1:s and this server speaks %2:d: ' +
    'they come from different versions, so nothing it answered was used. Whoever ' +
    'runs this server has to install every file of ONE version.';

  // tambien lo de Windows y Program Files, que el agente puede leer y el contenedor
  // del renderizador lee solo: por su texto, exista o no (V65 de la 1.24; el dirigido
  // de Hermes leyo "outside the allowed read locations" de una carpeta legible)
  SR_DESIGNER_LITERAL_FUERA_FMT =
    '[DSGN-115 DENIED] Property %s names a path the renderer may not read: ' +
    'outside your read locations, or under Windows or Program Files, which its ' +
    'container reads on its own - such a literal is refused by its text, whether ' +
    'the file exists or not. Nothing was rendered. Keep referenced files in the ' +
    'form''s folder or below it (they travel with the form); the property value ' +
    'is never shown.';

  { el fichero que no se pudo leer, por su nombre: decia "the form" y mandaba a mirar
    con tree o lint el form pedido, que estaba bien - el roto era un hermano (medido en
    test_layout al hacer C1-11 de la 1.29: un .dfm binario danado en la carpeta dejaba
    sin renderizador a todos los forms de al lado) }
  SR_DESIGNER_LITERAL_NO_VERIFICABLE_FMT =
    '[DSGN-116 DENIED] Nothing was rendered: the strings of %s could not be checked ' +
    'before rendering%s';
  SF_DESIGNER_NO_VERIFICABLE_FORM =
    '. This form needed the forms of its folder (it lacked a class, an ancestor or a frame, ' +
    'or did not load without them), and the renderer may load any of them as one, so they ' +
    'are checked too: lint on that file says why it cannot be read - fix it, or move it out ' +
    'of the folder.';
  SF_DESIGNER_NO_VERIFICABLE_STATE = 'the state values';

  SR_DESIGNER_LITERAL_TOPE_FMT =
    '[DSGN-117 DENIED] Form data to check exceeds the %d MiB rendering budget. ' +
    'Nothing was launched. Reduce embedded assets or use a smaller form folder.';

  { En FMX Left y Top los guarda TComponent (DefineProperties): son el sitio
    del ICONO de un no visual en el disenador, no el de un control, que va en
    Position.X/Y. set los escribia, contestaba bien y no movia nada (3.7 de
    la 1.18.0, Hermes); el lint lo avisa con el fragmento de abajo, sin
    etiqueta como todo fragmento. }
  SR_DESIGNER_FMX_LEFT_TOP_FMT =
    '[DSGN-118 INVALID_PARAM] In FMX the place of a control is Position.X / ' +
    'Position.Y: %s.%s would be written and would not move it (Left and Top ' +
    'are where the designer draws a NON-visual component''s icon). Nothing ' +
    'was written. Use prop=%s.';
  { Una ruta por una propiedad que en su bloque guarda una REFERENCIA a otro
    componente (PopupMenu = PopupMenu1 y prop=PopupMenu.AutoPopup): el
    cargador lee la ruta antes de resolver las referencias, la propiedad
    aun esta vacia y el form no carga. set la escribia en el boton y el lint
    decia CLEAN (3.3 de la 1.18.0, medido); el lint lo avisa con el
    fragmento de abajo. %s = el componente, la propiedad, el referido, el
    resto de la ruta, la propiedad, el referido dos veces y el resto. }
  SR_DESIGNER_SET_POR_REFERENCIA_FMT =
    '[DSGN-119 INVALID_PARAM] %s.%s holds a reference to another ' +
    'component, %s: %s is a property of that component, not a part of ' +
    'this one, and the form loader reads it before references are resolved ' +
    '(%s is still empty there and the form does not load). Nothing was ' +
    'written. Set it on %s: component=%s prop=%s.';
  { El juez de tipos de set (BaseQueNoCasa) tambien en lint: decia CLEAN de
    Color = 'hola', que el form no carga (3.1 de la 1.18.0). Fragmento: la
    linea la pone el lint. }
  SF_DSGN_LINT_TIPO_FMT =
    '%s is %s and takes %s, not %s.%s The form will not load.';
  // ...y el de una referencia (Lsp.DesignerMeta.ReferenciaQueNoCabe), que el lint no
  // preguntaba (Z3a#5 de la revision de la 1.35). %s = la propiedad, su tipo, el
  // componente al que apunta y su clase. Fragmento: la linea la pone el lint
  SF_DSGN_REFERENCIA_TIPO_FMT =
    '%s takes a %s or a descendant of it, and %s is a %s. The form loader ' +
    'assigns a reference without checking its class, so the IDE says nothing ' +
    'and the component holds the wrong kind of object.';
  SF_DSGN_FMX_LEFT_TOP_FMT =
    '%s does not place an FMX control (it is where the designer ' +
    'draws a non-visual component''s icon); its place is %s.';
  SF_DSGN_POR_REFERENCIA_FMT =
    '%s holds a reference to another component (%s = %s): %s is a ' +
    'property of that component, and the form loader reads this line ' +
    'before references are resolved - %s is still empty there and the ' +
    'form does not load (or it is the part the reference replaces, and the ' +
    'value is lost). Set %s on %s.';

  SR_DESIGNER_RENDER_NO_ARRANCA_FMT =
    '[DSGN-064 INTERNAL] %s could not be started: %s';

  SL_RENDER_PAQUETE_SIN_COPIAR_FMT =
    'A package could not be copied for the renderer, which will load without it: %s (%s).';

  { Lo que costo cada paso de un juicio del ayudante (CorreEnSuContenedor), para
    saber donde se va el tiempo de una edicion lenta (P3 de la 1.32.0) }
  SL_RENDER_TIEMPOS_FMT =
    'Renderer %s on %s: stage %d ms, package box %d ms, copies %d ms, helper %d ms, code %d, request %d.';
  { el juez vivo (P3 de la 1.32.0) que no arranca: la llamada sigue con el ayudante
    de una vez, como siempre }
  SL_JUEZ_VIVO_NO_ARRANCA_FMT =
    'The live form judge %s could not start (%s): this call uses a one-shot helper.';

  SL_RENDER_CLASES_SIN_DAR_FMT =
    'The renderer''s container was left without the COM classes it cannot look up itself, ' +
    'so components that need them will not load in a form: %s.';

  SR_DESIGNER_SIN_CONTENEDOR_FMT =
    '[DSGN-177 INTERNAL] The form renderer runs only inside its container, ' +
    'and the container could not be prepared: %s. Nothing was drawn.';

  // el paso de la caja de paquetes que fallo, dentro de DSGN-177: un "System
  // Error. Code: 5" no decia cual de los cinco (31-oct-2026, una vez)
  SF_RENDER_CAJA_PASO_FMT = 'the packages box could not be made (%s): %s';
  SF_RENDER_CAJA_CARPETA = 'its folder';
  SF_RENDER_CAJA_ACE = 'the read access of the containers';
  SF_RENDER_CAJA_COPIA = 'copying the packages';
  SF_RENDER_CAJA_CLASES = 'declaring its COM classes';
  SF_RENDER_CAJA_RENOMBRE = 'moving it into place';

  { %s = el valor, %s = el caracter que no llega (CaracterQueNoLlega: U+0022),
    como TEST-037 (revisor del paisaje de la 1.27, B7) }
  SR_DESIGNER_VALOR_CON_COMILLAS_FMT =
    '[DSGN-065 INVALID_PARAM] "%s" carries %s, a double quote or a control ' +
    'character, which cannot travel to the renderer as one value. Nothing ' +
    'was drawn: write it without it.';

  { preview component=X de un form FMX cuyo recorte NO es X (D7 de la 1.29.3;
    Mcp.Tools.Designer.NotaDelComponente). Medido con un agente el 16-nov: el de un
    panel oculto era la rejilla de debajo y lo dio por bueno. Oculto: X, el que
    esta oculto (X o un padre), su linea, y ese otra vez para el state=. Tapado:
    X, los que van despues con su linea, y el primero para el state= }
  SN_DSGN_PREVIEW_OCULTO_FMT =
    '[DSGN-200] %s is NOT drawn: %s (%s) has Visible = False, and FMX does not ' +
    'draw a hidden control at design time - nor does the IDE. What this crop ' +
    'shows is what lies under it; state=%s.Visible=True draws it.';
  SN_DSGN_PREVIEW_TAPADO_FMT =
    '[DSGN-201] %s is covered: %s come(s) after it in the file over the same ' +
    'area, and FMX paints later siblings on top - what this crop shows of it ' +
    'is theirs. state=%s.Visible=False draws it without the first one.';

  { las dos de la VCL (V27 de la 1.41). %0:s el pedido, %1:s lo que lo tapa o no se pinta, %2:s el state que lo ensena }
  SN_DSGN_PREVIEW_TAPADO_VCL_FMT =
    '[DSGN-285] %0:s is covered: %1:s is painted over all of it (the VCL designer paints a control with ' +
    'Visible = False too), and this crop shows that. state=%2:s draws the form without it; the file ' +
    'stays as it is.';
  SN_DSGN_PREVIEW_NO_SE_PINTA_FMT =
    '[DSGN-286] %0:s is NOT drawn: %1:s is not shown (a page that is not the active one, for one), and ' +
    'this crop shows what is in its place. state=%2:s draws it; the file stays as it is.';

  SR_DESIGNER_PREVIEW_SIN_COMPONENTE_FMT =
    '[DSGN-066 NOT_FOUND] There is no component %s drawn in %s, so there ' +
    'is nothing to crop to: delphi_designer command=tree lists its ' +
    'components, and one inside an inline frame goes as Frame1.Name. A ' +
    'non-visual one is drawn only with nonvisual=true, and only the ' +
    'form''s own (as the designer). Without component the whole form ' +
    'comes back.';

  SN_DESIGNER_FIDELIDAD_PRINT =
    '[DSGN-067] fidelity=print: drawn control by control (WM_PRINT), the ' +
    'way that works from a Windows service. Controls that paint their own ' +
    'way come out with the native look; geometry, text and layout are the ' +
    'real ones. A server in tray mode (an interactive session) paints them ' +
    'for real: fidelity=window.';

  SN_DESIGNER_SUSTITUIDAS =
    '[DSGN-068] substituted: classes no package loaded here registers, drawn ' +
    'as a pink box with the class name, at their place and size (a non-visual ' +
    'one, like the rest: nonvisual=true). If they should exist, the package that ' +
    'brings them is not installed in this RAD Studio, or is disabled in its IDE ' +
    '(delphi_components lists what is and marks the disabled), or is one of ' +
    'packagesNotLoaded, if that is here.';

  SN_DESIGNER_PAQUETES_FALLIDOS =
    '[DSGN-288] packagesNotLoaded: packages that ARE installed and fail to load outside the IDE, each ' +
    'with its reason. A class of one of them is substituted here only: the IDE shows it, and a build ' +
    'does not care.';

  SN_DESIGNER_NO_VISUALES_OCULTOS =
    '[DSGN-069] nonVisual: the non-visual components of the form, NOT ' +
    'drawn (nonvisual=false, the default). nonvisual=true draws each one ' +
    'with its icon and name where the designer puts it.';

  SN_DESIGNER_FRAME_NOTE =
    '[DSGN-070] frame (<imgW>x<imgH>@<srcW>x<srcH>+<ox>+<oy>) maps this ' +
    'image to the form: a point (x,y) measured ON THIS IMAGE is at ' +
    'ox + x*srcW/imgW, oy + y*srcH/imgH of the form''s client area, in ' +
    '.dfm/.fmx units, whatever the scale of the image (scale=, a form ' +
    'saved at another PixelsPerInch). ' +
    'Left/Top in the file are relative to the control''s parent: subtract ' +
    'the parent''s componentRect.';

  SN_DESIGNER_INLINE_NOTE_FMT =
    '[DSGN-071] The image is IN this answer (scaled %s of the render). ' +
    'Measure on it and convert with frame (below).';

  { preview scale= fuera de las escalas de pantalla de Windows que pinta el
    renderizador (Lsp.FormRender.EscalaDenegada; C2 de la 1.29) }
  SR_DESIGNER_ESCALA_FUERA_FMT =
    '[DSGN-190 INVALID_PARAM] scale=%d: a Windows display scale goes from %d ' +
    'to %d percent (125, 150, 200...). Without scale the form is drawn as ' +
    'the designer shows it.';

  { preview con scale=: lo que es la imagen y como se mide en ella. %d la escala,
    %s lo de la VCL (SF_DESIGNER_ESCALA_VCL) o nada }
  SN_DESIGNER_ESCALA_FMT =
    '[DSGN-191] Drawn at %d%%, as a DPI-aware application shows it on a ' +
    'display at that Windows scale, whatever the display of this server. ' +
    'frame and componentRect convert to form units. A wide form comes ' +
    'inline scaled down to maxwidth: crop it with component=, or take it ' +
    'whole with out=.%s';
  SF_DESIGNER_ESCALA_VCL =
    ' VCL: the native parts of a control that Windows paints (the square ' +
    'of a check box, the arrow of a combo box) stay at their 100% size: ' +
    'the renderer does not follow the DPI of the machine.';

  SR_DESIGNER_STYLE_VCL_FMT =
    '[DSGN-072 INVALID_PARAM] A VCL form takes a .vsf file as style (by ' +
    'absolute path) or none; "%s" is neither, and the designer''s platform ' +
    'styles are FMX.';

  SR_DESIGNER_STYLE_NOMBRE_FMT =
    '[DSGN-073 INVALID_PARAM] style "%s" is neither a file (an absolute ' +
    'path that exists) nor a platform name (letters, digits and -).';

  SR_DESIGNER_FW_NO_CASA_FMT =
    '[DSGN-074 INVALID_PARAM] framework=%s does not go with %s: a .dfm is ' +
    'VCL and a .fmx is FMX. Leave framework out for preview.';

  { delphi_designer insert / set / delete (Lsp.DesignerEdit, 1.17.0): editar
    el form y su unidad como el IDE, lo basico (David, 4 y 7-oct-2026). }
  SR_DESIGNER_EDIT_BINARIO_FMT =
    '[DSGN-075 INVALID_PARAM] %s is a BINARY .dfm: insert, set and delete ' +
    'edit a text form. Convert it first with command=to-text (backup first) ' +
    'and repeat.';

  SR_DESIGNER_EDIT_SIN_UNIDAD_FMT =
    '[DSGN-076 NOT_FOUND] The unit of %s is not next to it (%s): insert, ' +
    'delete and a rename write the form AND its class, where each component ' +
    'has its published field. The unit has the name of the form file.';

  SR_DESIGNER_EDIT_SIN_CLASE_FMT =
    '[DSGN-077 NOT_FOUND] The class %s of the form is not declared in %s, so ' +
    'its fields cannot be written. Nothing was written: command=check-binding ' +
    'says where the form and its unit disagree.';

  { la unidad del form con otro BOM detras del suyo (Lsp.Deteccion.EmpiezaPorOtroBom): lo dicen lo que la escribe
    y check-binding, que contestaba que le faltaban las unidades que tiene. %0:s la unidad }
  SR_DESIGNER_UNIDAD_OTRO_BOM_FMT =
    '[DSGN-282 DENIED] %0:s cannot be read as a unit: its line 1 starts with a second byte order mark, invisible, and ' +
    'the compiler refuses it too (E2029). Nothing was written. Replace that line with its own text (delphi_edit, old ' +
    'and new: unit X;) and repeat.';

  SR_DESIGNER_COMPONENTE_NO_ESTA_FMT =
    '[DSGN-078 NOT_FOUND] There is no component %s in %s. Nothing was ' +
    'written. Its components: %s. To add one, command=insert.%s';
  { ...y si el form tiene frames en linea, como se nombra uno de dentro, con
    el primero de los suyos (DSGN-078 y DSGN-017 lo decian tambien en un form
    sin ninguno: rondas de Opus de la 1.22.2) }
  SF_DESIGNER_EN_SUS_FRAMES_FMT =
    ' One of an inline frame goes by its path (%s.<name>); this form holds ' +
    'only those it overrides (an inherited block), the rest are in the ' +
    'frame''s own file.';
  // ...y si el nombre pedido esta dentro de uno, sus rutas
  SF_DESIGNER_ES_DE_SU_FRAME_FMT =
    ' Inside its inline frames: %s - a component of a frame goes by its ' +
    'path.';

  { Lo que insert no pone: ni un control ni un no visual que el disenador suelta en un
    form - no es un componente, o es la raiz de un disenador (un form FMX, un data
    module) o un objeto 3D de FMX (un control para FMX: IControl). [la clase] }
  SR_DESIGNER_INSERT_NO_VISUAL_FMT =
    '[DSGN-079 INVALID_PARAM] %s is neither a control nor a non-visual component ' +
    'the designer drops on a form (it is not a component, or it is a form or a data ' +
    'module): insert places those two, so nothing was written.';
  { Un componente NO visual (un dataset, un timer) que su clase deja en el form mismo, caiga donde
    caiga, con un parent= que no lo es (insert, 1.32.0). [la clase, el form, el parent= pedido] }
  SR_DESIGNER_NO_VISUAL_EN_EL_FORM_FMT =
    '[DSGN-208 INVALID_PARAM] A %0:s does not live inside another component: read by the ' +
    'IDE''s own reader inside %2:s, its class leaves it on the form (%1:s). Nothing was ' +
    'written: that is where it goes (insert it without parent=).';
  { ...y uno que vive dentro de otro, pero no dentro de ese: su clase no se queda en el, o el no lo
    guarda (E1 de la 1.39). [la clase, el parent= pedido] }
  SR_DESIGNER_NO_SE_QUEDA_DENTRO_FMT =
    '[DSGN-283 INVALID_PARAM] A %0:s lives inside another component, but not inside %1:s: ' +
    'read by the IDE''s own reader there, its class does not stay in it, or %1:s does not ' +
    'save it. Nothing was written. Its parent= is the component that holds it (a TMenuItem: ' +
    'its menu or another TMenuItem; a field: its dataset).';
  { Lo que un editor de seleccion de la clase pide (RequiresUnits: las unidades
    de los tipos de sus eventos) y que no se dejo preguntar: lanzo al crearlo o al
    preguntarle, fuera del IDE (el ayudante le da un IDesigner entero con el form
    por Root; uno que pida mas). [la clase, los editores] }
  SN_DESIGNER_EDITORES_SIN_PREGUNTAR_FMT =
    '[DSGN-209] When %s is dropped in the IDE, its selection editor (%s) also ' +
    'adds the units its events and its runtime use; here, outside the IDE, that ' +
    'editor failed when asked, so they are not in usesAdded. The field compiles ' +
    'without them; add the ones an event handler or the program needs with ' +
    'delphi_edit adduses (delphi_build names a unit it misses).';
  { Un no visual cuya clase dice que vive DENTRO de otro componente (HasParent, y
    leido en el form no queda en el: PARENTOF=): un TField, un TMenuItem - no es de
    los que el IDE suelta en el form (revisor de la 1.32.0), y sin parent= no se sabe en
    cual (E1 de la 1.39). Una accion o un enlace
    de LiveBindings solo lo dicen dentro de su lista: sueltos, su clase los deja en
    la raiz (medido en System.Actions y Data.Bind.Components). [la clase] }
  { Un control con el que el form, leido por el IDE, NO CARGA (revisor de la 1.38; se escribia y contestaba ok): lo
    que dijo su lector, que sin el no decia - su padre no lo admite, o su clase no se deja crear -
    [la clase, el padre, lo que dijo] }
  SR_DESIGNER_NO_CARGA_CON_EL_FMT =
    '[DSGN-279 DENIED] The form does not load with a %0:s inside %1:s: the IDE''s reader says "%2:s", and a program ' +
    'would fail when it creates the form. Nothing was written. Those words say which it is: a parent that does not ' +
    'take it (put it in another one), or a class that cannot be created.';
  { ...y uno que su padre no quiere al SOLTARSELO, con el form ya cargado (el quinto de una rejilla de cuatro celdas
    fijas): leido del texto si carga - DSGN-279 decia que un programa fallaba al crear el form, y no -, fuera de la
    coleccion de su padre, y el IDE lo quita al guardar (rev8 de la 1.38, medido) [la clase, el padre, lo que dijo] }
  SR_DESIGNER_PADRE_NO_LO_QUIERE_FMT =
    '[DSGN-280 DENIED] %1:s does not take a %0:s now: dropped on it, the VCL says "%2:s". Written as text the form ' +
    'would still load, with that control outside the cells of its parent, and the IDE would remove it when it saves ' +
    'the form. Nothing was written. Put it in another parent, or make room in this one first.';
  { Lo que se iba a escribir no lo carga el lector del IDE, y el form como estaba si (Lsp.DesignerEdit.NoSeAbriria):
    un TMultiView con su TargetControl dentro de el (medido el 1-ene-2027: set parent= y set prop= lo escribian y
    contestaban ok, con la frase dentro de una nota de otra cosa). [el form, lo que dijo] }
  SR_DESIGNER_YA_NO_SE_ABRIRIA_FMT =
    '[DSGN-289 DENIED] The IDE''s own form reader loads %0:s as it is now, and does not load it with this change: ' +
    '"%1:s". The form would not open, and a program would fail when it creates it. Nothing was written. If those ' +
    'words are about something only this server lacks, write the line with delphi_edit.';
  { ...y set parent= sin juez, de uno que su padre guarda en una coleccion. [el que se mueve, su padre, el motivo] }
  SR_DESIGNER_SIGUE_EN_SU_PADRE_FMT =
    '[DSGN-281 DENIED] %0:s was not moved and nothing was written. %1:s keeps its controls in a collection of its own ' +
    'that names %0:s, and it is the IDE''s own loader that takes it out of there; this time it could not say how the ' +
    'form is left - %2:s Moved as text, %0:s would belong to both. Put right what it says (command=preview shows how ' +
    'the form loads) and repeat the move.';
  SR_DESIGNER_NO_VISUAL_DENTRO_FMT =
    '[DSGN-210 INVALID_PARAM] %0:s lives inside another component, not on the ' +
    'form (its class says so: a field inside its dataset, a menu item inside its ' +
    'menu). Nothing was written. Repeat it with parent=<the component that holds it>.';
  { ...y uno no visual cuando el ayudante no lo cargo: sin el no se sabe si va en el
    form o dentro de otro, y no se pone. [la clase, la salida a mano, el motivo; no la
    nota DSGN-164, que dice que se escribe como se compuso: revisor de la 1.32.0] }
  SR_DESIGNER_NO_VISUAL_SIN_JUEZ_FMT =
    '[DSGN-211 DENIED] %0:s is not a control, and the IDE helper could not judge ' +
    'it (%2:s): without it nothing says whether it goes on the form or inside ' +
    'another component, so nothing was written. Repeat it, or add it by hand: %1:s';
  { Un objeto 3D de FMX (TControl3D) va dentro de un TViewport3D o en un form 3D:
    insert no lo pone, como antes de la 1.32.0. [la clase, la salida a mano] }
  SR_DESIGNER_INSERT_3D_FMT =
    '[DSGN-215 INVALID_PARAM] %0:s is an FMX 3D object: it goes inside a ' +
    'TViewport3D or on a 3D form, which insert does not place, so nothing was ' +
    'written. To add it by hand: %1:s';
  { Lo que un editor de seleccion pidio y no es el nombre de una unidad (EsIdentificador,
    como adduses): no entra en el .pas, y adduses tampoco lo pondria (revisor de la
    1.32.0: DSGN-213 decia que se anadiera con adduses). [la clase, lo pedido] }
  SN_DESIGNER_EDITORES_PIDEN_NO_UNIDADES_FMT =
    '[DSGN-216] A selection editor of %s also asked for %s, which are not unit ' +
    'names: nothing was written for them.';
  { Las unidades que piden los editores de seleccion y que el uses no deja poner (un
    uses partido en ramas): el insert se escribe igual y se dicen; hasta aqui lo negaba
    entero (revisor de la 1.32.0). [las unidades, el porque] }
  SN_DESIGNER_UNIDADES_DE_EDITORES_FUERA_FMT =
    '[DSGN-213] The units its selection editors ask for (%s) are not in the uses: ' +
    '%s The field compiles without them; add them with delphi_edit adduses where ' +
    'the clause allows it.';
  { ...y si el ayudante no contesto con sus editores cargados, no se les pregunto:
    usesAdded tiene solo su unidad (revisor de la 1.32.0). [la clase] }
  SN_DESIGNER_EDITORES_SIN_JUEZ_FMT =
    '[DSGN-214] The IDE helper did not answer with the selection editors of %s ' +
    'loaded, so what they add when it is dropped in the IDE was not asked: ' +
    'usesAdded has only its own unit. The field compiles without them; ' +
    'delphi_build names a unit the program misses.';

  SR_DESIGNER_PADRE_VCL_FMT =
    '[DSGN-080 INVALID_PARAM] %s (%s) cannot hold controls: in VCL a parent ' +
    'is the form or a windowed control whose class takes them in the ' +
    'designer (csAcceptsControls: TPanel, TGroupBox, TScrollBox, a TTabSheet ' +
    'rather than its TPageControl; not a TButton). Nothing was written.';

  { ...detras de DSGN-080 o DSGN-168 cuando el que no cabe es un HIJO del componente que cambia
    de clase (ronda 5 de la 1.35: la negativa nombraba solo al padre). %s = el hijo, su clase }
  SF_DESIGNER_HIJO_QUE_NO_CABE_FMT =
    ' The child that would not fit there: %s (%s).';

  { Una pagina fuera de un control de paginas (1.22.2) }
  SR_DESIGNER_PAGINA_FMT =
    '[DSGN-168 INVALID_PARAM] A page (TTabSheet) goes in a page control ' +
    '(TPageControl): the page takes its page control from the parent that ' +
    'loads it, and %s (%s) is not one. Nothing was written.';

  SR_DESIGNER_PADRE_FMX_FMT =
    '[DSGN-081 INVALID_PARAM] %s (%s) is not a control, so it cannot hold ' +
    'one: in FMX a parent is the form or a control (TLayout, TRectangle, ' +
    'TPanel...), or, for a TMenuItem, its menu. Nothing was written.';

  SR_DESIGNER_CLASE_SIN_TABLA_FMT =
    '[DSGN-082 INVALID_PARAM] %s is a %s, a class the %s table does not have ' +
    '(a component without source in the library paths, or of the other ' +
    'framework): %s cannot be checked, so nothing was written. %s';
  SF_DESIGNER_QUE_PROPIEDADES =
    'its properties';
  SF_DESIGNER_QUE_CONTENEDOR =
    'whether it holds controls';
  SF_DESIGNER_VIA_LINEA =
    'Edit the line with delphi_edit and run command=lint after.';
  SF_DESIGNER_VIA_CONTENEDOR_FMT =
    'To do it anyway, by hand: %s';
  { La salida de set parent= cuando el padre no se puede juzgar: mover es
    mover su bloque; el campo y la unidad ya estan (segunda revision de la
    1.17.0: le pedia escribirlos). }
  SF_DESIGNER_MOVER_A_MANO =
    'with delphi_edit, its object block (with everything inside it) moved ' +
    'inside that parent''s block, before its end; its field and its unit ' +
    'stay as they are. Then command=check-binding and layout.';
  { La salida de insert cuando no puede (clase sin tabla, padre sin tabla; uno no
    visual lo pone desde la 1.32.0): el bloque, el campo y el uses a mano (revision de la 1.17.0:
    "su bloque nunca se escribe a mano" no dejaba camino). }
  SF_DESIGNER_A_MANO =
    'with delphi_edit, its object block inside its parent''s block in the ' +
    'form, before that parent''s end - a field inside its dataset''s block, a ' +
    'link inside its TBindingsList''s (object X: TClass ... end) -; its published ' +
    'field in the form''s class (X: TClass;); its unit in the uses of the interface ' +
    '(delphi_edit adduses=<unit> section=interface: without section it goes ' +
    'to the implementation, which the field cannot see). Then ' +
    'command=check-binding and lint.';
  SF_DESIGNER_INSERT_SIN_TABLA_FMT =
    ' To add it anyway, by hand: %s';
  SF_DESIGNER_INSERT_TRAS_USES_FMT =
    ' insert writes nothing until %s is in the uses: add it there by hand ' +
    '(delphi_edit, in the right branch) and repeat the insert - a unit ' +
    'already in the uses (in its first branch at least) is not added again.';

  SR_DESIGNER_DENTRO_DE_INLINE_FMT =
    '[DSGN-083 INVALID_PARAM] %s is part of the frame %s placed in this form ' +
    '(inline): its components belong to the frame''s own file. Insert, ' +
    'delete, rename, move or change the class of them there; their properties ' +
    'can be set here, by their path (Frame11.Edit1).';

  SR_DESIGNER_HEREDADO_FMT =
    '[DSGN-084 INVALID_PARAM] %s is inherited from the ancestor form: it is ' +
    'deleted, renamed, moved or given another class in the ancestor''s file. ' +
    'Its properties can be set here.';

  { A16-G1 de la 1.23: el IDE solo escribe en una form heredada -y en un frame
    puesto en ella- lo que difiere del ancestro (medido el 24-oct-2026; el
    escritor se lo salta: TWriter.WriteData), y set / insert parent= de un
    heredado sin bloque decian DSGN-078. %s = el componente, %s = de donde
    llega (SF_DESIGNER_DEL_ANCESTRO o SF_DESIGNER_DE_SU_FRAME_FMT), %s = los
    bloques }
  SN_DESIGNER_BLOQUES_HEREDADOS_FMT =
    '[DSGN-171] %s comes from %s and this form had no block for it (the IDE ' +
    'writes one only for what differs from it): it has one now, as the IDE ' +
    'writes it - %s, each where the IDE puts it among its siblings.';
  { get de uno de esos. %s = componente, %s = clase, %s = de donde llega,
    %s = fichero, %s = sus lineas como las carga el lector del IDE }
  SN_DESIGNER_HEREDADO_SIN_BLOQUE_FMT =
    '[DSGN-172] %s (%s) comes from %s and %s has no block for it: nothing ' +
    'here differs from it. set writes its block here when one of its ' +
    'properties changes. As the IDE''s form reader loads it:'#10'%s';
  { ...y uno cuya clase el lector del IDE no cargo: su sustituto no es la
    clase de verdad. %s = componente, %s = de donde llega, %s = clase, %s = el
    de la cadena }
  SR_DESIGNER_HEREDADO_SIN_CLASE_FMT =
    '[DSGN-173 DENIED] %s comes from %s, but the IDE''s form reader could ' +
    'not load the class %s of %s (it used a stand-in), so its block would ' +
    'name a class the reader does not know. Nothing was written: preview ' +
    'says why that class did not load.';
  // de donde llega uno de esos: del ancestro de la form...
  SF_DESIGNER_DEL_ANCESTRO =
    'the ancestor form';
  // ...o del frame en linea que lo trae (%s = el frame, %s = su clase)
  SF_DESIGNER_DE_SU_FRAME_FMT =
    'the frame %s placed in this form (%s)';

  SR_DESIGNER_RAIZ_FMT =
    '[DSGN-085 INVALID_PARAM] %s is the form itself: delete, parent, before, ' +
    'after, index and ClassName do not apply to it (set changes its properties; ' +
    'prop=Name renames the whole form, its class included).';

  { La regla de David (7-oct-2026): nunca codigo huerfano como el IDE. Lo que
    cuenta como contenido es lo de ConCuerpo (Lsp.DesignerEdit): codigo, locales
    o un comentario; decia "with code" y el test completo de la 1.33.0 vio un
    cuerpo con solo un comentario negado (11-dic-2026) }
  SR_DESIGNER_DELETE_BLOQUEADO_FMT =
    '[DSGN-086 DENIED] %s was NOT deleted: it would leave %d method(s) of ' +
    'its own with something in their body (code, locals or a comment, which ' +
    'the IDE keeps too) behind in %s - code that keeps compiling and never ' +
    'runs again. Clean each one first (move what it does elsewhere, or empty ' +
    'it) and repeat the delete; an empty one goes with the component:%s';
  SF_DESIGNER_METODO_LINEA_FMT =
    #10'  - %s (%s, %s)';
  SF_DESIGNER_POR_SU_NOMBRE =
    'named after it';

  SR_DESIGNER_SET_INVALIDO_FMT =
    '[DSGN-087 INVALID_PARAM] %s.%s = %s was NOT written: %s%s';
  SF_DESIGNER_QUIZAS_FMT =
    ' Did you mean %s?';
  { Una propiedad que publica una clase del USUARIO en la raiz (TBaseForm.Modo):
    set la juzga por su tipo escrito (HojaDelUsuario); lo que no puede juzgar
    lo dice, en vez de "no existe en TForm" (1.19.2) }
  SF_DESIGNER_TIPO_DEL_USUARIO_FMT =
    '"%s" is published by your %s (%s) with the type %s, which set cannot ' +
    'judge - not a type of the framework, nor an enumeration or set ' +
    'declared in that unit: write the line with delphi_edit.';
  SF_DESIGNER_TIPO_DEL_USUARIO_AMBIGUO_FMT =
    '"%s" is published by your %s (%s) with the type %s, which more than ' +
    'one unit of the framework declares: set cannot tell which one; write ' +
    'the line with delphi_edit.';
  SF_DESIGNER_RUTA_DEL_USUARIO_FMT =
    '"%s" is published by your %s (%s): set does not follow a path into ' +
    'it; write the line with delphi_edit.';

  { set de un evento (C7 de la 1.29): %s.%s = %s el componente, el evento y
    el metodo; %s el motivo (un SF_MANEJADOR_); %s SF_MANEJADOR_CON_FIRMA_FMT
    o '' si la tabla no sabe la firma del evento }
  SR_DESIGNER_SET_EVENTO_FMT =
    '[DSGN-088 INVALID_PARAM] %s.%s = %s cannot be bound: %s. A handler is ' +
    'a published method of the form''s class%s: create it with delphi_edit ' +
    'insert=metodo visibility=published, then set again; nil removes the ' +
    'binding.';
  SF_MANEJADOR_CON_FIRMA_FMT =
    ' with the event''s signature, %s';
  { los motivos de EL juez de un manejador (Lsp.DesignerBinding.
    FalloDeManejador), que dicen set (DSGN-088) y check-binding }
  SF_MANEJADOR_NO_ES_NOMBRE_FMT =
    '%s is not the name of a method';
  SF_MANEJADOR_NO_ESTA_FMT =
    '%s is not declared in %s or its ancestors';
  SF_MANEJADOR_FUERA_FMT =
    '%s is not declared in this unit, and the class goes on in %s, which ' +
    'this unit does not declare: set cannot see it there (delphi_edit ' +
    'writes the line)';
  SF_MANEJADOR_NO_PUBLICADO_FMT =
    '%s is declared but not in published, and the form loader only finds ' +
    'published methods';
  SF_MANEJADOR_DE_CLASE_FMT =
    '%s is a class method, and a handler is a method of the object';
  SF_MANEJADOR_OTRA_FIRMA_FMT =
    '%s is %s and the event needs %s';

  { nil, sin comillas, en una propiedad que no guarda una referencia a otro
    componente: set lo escribia como el texto 'nil' (StyleLookup = 'nil', H1
    de Hermes, 1.18.2). %s.%s = componente y propiedad. }
  SR_DESIGNER_SET_NIL_FMT =
    '[DSGN-148 INVALID_PARAM] %s.%s does not hold a reference to another ' +
    'component, and an unquoted nil only clears one of those. To write the ' +
    'text nil, quote it: ''nil''. To take the property out of the form (back ' +
    'to its default), delete its line with delphi_edit. Nothing was written.';

  { Una propiedad que la clase guarda POR CODIGO (sin hoja de tipo en la
    tabla): set pregunta al cargador del designer, y no la carga (H2 de
    Hermes, 1.18.2). %s.%s = %s, y lo que dijo el lector. }
  SR_DESIGNER_SET_NO_CARGA_FMT =
    '[DSGN-149 INVALID_PARAM] %s.%s = %s: the IDE''s own form reader does ' +
    'not load that value (%s), so the form would not open. The class stores ' +
    'this property by code, and only the reader can judge its value: write it ' +
    'as the IDE writes it for this class, or leave it out. Nothing was written.';
  { ...lo mismo cuando lo que falla no NOMBRA el valor (otro componente, un
    error que no es del lector), y el form como estaba SI carga: lo rompe este
    cambio. %s = los valores (Comp.Prop = valor, ...); %s = lo que dijo el
    ayudante, tal cual. }
  SR_DESIGNER_SET_ROMPE_CARGA_FMT =
    '[DSGN-158 INVALID_PARAM] %s: the IDE''s own form reader loads the form ' +
    'as it is now, and does not load it with this change, so the form would ' +
    'not open. What the reader said: %s. The class stores this property by ' +
    'code, and only the reader can judge its value: write it as the IDE ' +
    'writes it for this class, or leave it out. Nothing was written.';
  { ...y cuando el form como estaba TAMPOCO carga, o no se pudo preguntar al
    lector: el valor se escribe sin juzgar, y se dice. %s = los valores; %s =
    por que no se pudo juzgar (el fallo, o SF_DESIGNER_LECTOR_YA_NO_CARGABA_FMT). }
  SN_DESIGNER_SET_SIN_JUZGAR_FMT =
    '[DSGN-159] %s was written WITHOUT being judged: the class stores it by ' +
    'code, so only the IDE''s own form reader can judge its value, and it ' +
    'could not judge it here (%s). Fix that first; then preview says whether ' +
    'this value loads.';
  { el porque de DSGN-159 cuando el form ya no cargaba: %s = lo que dijo el
    ayudante del form como estaba }
  SF_DESIGNER_LECTOR_YA_NO_CARGABA_FMT =
    'the form did not load in it before this change either: %s';
  { uno de los valores de DSGN-158/159: %s.%s = %s, componente, propiedad y valor }
  SF_DESIGNER_VALOR_PUESTO_FMT = '%s.%s = %s';

  SR_DESIGNER_SET_BLOQUE_FMT =
    '[DSGN-089 INVALID_PARAM] %s.%s holds a list, a collection or a binary ' +
    'block (lines %d-%d of %s): give its whole new value as the form writes ' +
    'it - ( ... ) for a list, < ... > for a collection, on several lines if ' +
    'needed -; a binary block is edited with delphi_edit.';
  { P4 y C8 de la 1.32.0: una lista o una coleccion con su valor entero. %0:s el
    componente, %1:s la propiedad, %2:s su tipo, %3:s lo que se dio (SF_DESIGNER_UNA_*) }
  SR_DESIGNER_SET_BLOQUE_TIPO_FMT =
    '[DSGN-225 INVALID_PARAM] %0:s.%1:s is %2:s, and %3:s was given. Nothing was written.';
  SF_DESIGNER_UNA_LISTA = 'a list ( ... ) goes in a TStrings';
  SF_DESIGNER_UNA_COLECCION = 'a collection < ... > goes in a TCollection';
  { %0:s el componente, %1:s la propiedad, %2:s lo que dijo el conversor del IDE }
  { append de set (C1 de la 1.34): anadir items al final de una coleccion }
  SR_DESIGNER_APPEND_NO_ITEMS_FMT =
    '[DSGN-245 INVALID_PARAM] append adds items at the end of the collection ' +
    '%s: value is a list of the NEW ones, < item ... end > (one or several), ' +
    'as the form writes them.';
  SR_DESIGNER_APPEND_HEREDADA_FMT =
    '[DSGN-246 DENIED] %s of %s comes from the ancestor form (or from the ' +
    'frame it is an instance of) and is not written in this one: adding to ' +
    'it here would replace those items with the new ones. Set the whole ' +
    'collection (set without append), or add them in the ancestor or the ' +
    'frame.';
  SR_DESIGNER_APPEND_NO_COLECCION_FMT =
    '[DSGN-249 INVALID_PARAM] append adds items to a collection, and %s of ' +
    '%s is not one (its class says so): set without append gives it its ' +
    'value.';
  SR_DESIGNER_APPEND_SOLO =
    '[DSGN-247 INVALID_PARAM] append goes with prop (a collection) and value ' +
    '(the new items) only: not with props, parent, before, after or index, ' +
    'and not on Name.';
  SN_DESIGNER_APPEND_FMT =
    '[DSGN-248] Added at the end of %s.%s: the items it already had stay as ' +
    'they were and are not repeated here ("value" is what was added); the ' +
    'IDE''s writer stored the whole collection as it does.';
  SR_DESIGNER_SET_BLOQUE_NO_FMT =
    '[DSGN-227 INVALID_PARAM] %0:s.%1:s: the IDE''s form parser does not read that ' +
    'value: %2:s. A list is ( ''line'' ''line'' ), a collection < item Prop = value ' +
    'end item ... end >, as the form writes them. Nothing was written.';

  { flatten: aplanar una form heredada (P5 de la 1.32.0) }
  { %0:s el form, %1:s la palabra de su raiz }
  SR_DESIGNER_APLANA_NO_HEREDA_FMT =
    '[DSGN-228 INVALID_PARAM] %0:s does not inherit another form (its root is %1:s, not inherited): ' +
    'there is nothing to flatten. Nothing was written.';
  { %0:s la clase, %1:s la unidad }
  SR_DESIGNER_APLANA_CABECERA_FMT =
    '[DSGN-229 INVALID_PARAM] The ancestor of %0:s cannot be changed in %1:s: flatten needs its ' +
    'declaration with the ancestor written on one line, as class(TAncestor) - not generic, not ' +
    'split across lines. Nothing was written.';
  { %0:s la clase, %1:s la unidad }
  SR_DESIGNER_APLANA_SIN_MOTOR_FMT =
    '[DSGN-230 INVALID_PARAM] flatten asks the project''s engine which classes %0:s descends ' +
    'from, and %1:s is not in a project (.dpr or .dproj) it can ask about: add the unit to its ' +
    'project (delphi_config add-unit). Nothing was written.';
  { %s la clase }
  SR_DESIGNER_APLANA_SIN_CADENA_FMT =
    '[DSGN-231 NOT_FOUND] The engine did not reach the form at the top of the chain of %s (one ' +
    'whose root is object): its ancestors'' units are not readable, or not in its project. ' +
    'Nothing was written.';
  { %0:s el form, %1:s por que }
  SR_DESIGNER_APLANA_SIN_JUEZ_FMT =
    '[DSGN-232 INVALID_PARAM] The IDE''s form reader could not load %0:s with its whole chain, ' +
    'and flatten writes what that reader loads: %1:s. Nothing was written.';
  { %0:s el form, %1:s el ancestro }
  SR_DESIGNER_APLANA_OTRA_CADENA_FMT =
    '[DSGN-233 INVALID_PARAM] The IDE''s form reader loaded %0:s without %1:s, the form the ' +
    'engine names for its ancestor (another form of that class in the folder?). Nothing was ' +
    'written.';
  { uno de los de DSGN-234: %0:s el componente, %1:s el evento, %2:s el metodo, %3:s la clase que lo declara }
  SF_DESIGNER_APLANA_PERDIDO_FMT = '%0:s.%1:s = %2:s (%3:s)';
  { uno de notCarried: %0:s la clase que se quita, %1:s su rutina, %2:s la clase que la sobrescribe }
  SF_DESIGNER_APLANA_OVERRIDE_FMT = '%0:s.%1:s (%2:s overrides it: its virtual leaves with %0:s)';
  { ...y una interfaz de su lista, que la clase que se aplana no lleva en la suya: compila igual y falla al
    ejecutar (informe de campo del 30-dic-2026) }
  SF_DESIGNER_APLANA_INTERFAZ_FMT = '%0:s: interface %1:s (%2:s no longer implements it: Supports gives False, ' +
    'and the compiler does not say so)';
  { %0:s la clase, %1:s las lineas: Componente.Evento = Metodo (Clase) }
  SR_DESIGNER_APLANA_MANEJADORES_FMT =
    '[DSGN-234 INVALID_PARAM] Flattening %0:s would lose handlers that only a class it stops ' +
    'descending from declares: %1:s. Declare them in %0:s with their code (delphi_edit) and ' +
    'flatten again. Nothing was written.';
  { %0:s el form, %1:s componente.propiedad, ... }
  SR_DESIGNER_APLANA_FALTA_FMT =
    '[DSGN-235 INVALID_PARAM] The IDE''s writer left out of the flat form what %0:s keeps for ' +
    '%1:s, and there is nowhere to put it. Nothing was written.';
  { %0:s la clase, %1:s el componente }
  SR_DESIGNER_APLANA_CLASE_FMT =
    '[DSGN-236 INVALID_PARAM] %1:s is a %0:s, a class neither the designer table nor the ' +
    'project''s frames know: its unit cannot be put in the uses of the flat form''s unit. ' +
    'Nothing was written.';
  { %0:s el form, %1:s por que }
  SR_DESIGNER_APLANA_NO_CARGA_FMT =
    '[DSGN-237 INVALID_PARAM] The IDE''s form reader does not load the flat %0:s with its new ' +
    'unit: %1:s. Nothing was written.';
  { %0:s la raiz, %1:s el ancestro de antes, %2:s el de ahora, %3:s la unidad, %4:d las lineas llevadas }
  SN_DESIGNER_APLANADO_FMT =
    '[DSGN-238] FLATTENED %0:s: its form no longer inherits - every component is an object with ' +
    'what it had from the chain, as the IDE''s writer stores it, and %4:d line(s) the writer ' +
    'does not store by itself (events, references) carried from the forms of the chain - and ' +
    'its class in %3:s descends from %2:s instead of %1:s, with the fields it inherited ' +
    '(fieldsAdded). The copies in __delphi-patch are the way back.';
  { con notCarried en la respuesta: lo que es (solo entonces se nombra; el cliente de la 1.32.0
    buscaba la lista que la nota prometia y no venia, vacia) }
  SF_DESIGNER_APLANA_NO_LLEVADOS =
    ' notCarried: what the classes left behind declared besides its components and the ' +
    'handlers it keeps; the compiler says whether anything still uses them.';

  SR_DESIGNER_SET_SIN_VALOR =
    '[DSGN-090 INVALID_PARAM] "value" is missing: set writes prop = value ' +
    '(or moves the component with parent=, alone). An empty string goes as ' +
    'the form writes it, two quotes: value=''''; in props, Prop= alone is ' +
    'the empty value.';

  SR_DESIGNER_SET_VALOR_LINEA =
    '[DSGN-091 INVALID_PARAM] value is one line: a form property holds no ' +
    'line break (#13#10 in a string value writes one) - except a list ( ... ) ' +
    'or a collection < ... >, given whole.';

  SR_DESIGNER_SET_GRAMATICA_FMT =
    '[DSGN-092 INVALID_PARAM] value %s is not a one-line form value: a ' +
    'number, True/False, an identifier (alClient, clRed, a component name), ' +
    'a set [a, b] or a string, or a whole list ( ... ) or collection < ... >. ' +
    'Nothing was written; binary blocks are edited with delphi_edit.';

  SR_DESIGNER_SET_TIPO_FMT =
    '[DSGN-093 INVALID_PARAM] %s.%s is %s and takes %s, not %s.%s Nothing ' +
    'was written.';
  SF_DESIGNER_TOMA_ENTERO =
    'a whole number';
  SF_DESIGNER_TOMA_ENTERO32 =
    'a whole number that fits in 32 bits, -2147483648 to 2147483647 (in hex, ' +
    'up to $7FFFFFFF): the form loader reads no more here';
  // los mismos 32 bits, con su signo, o en la forma x+hexadecimal que su
  // lector toma (BaseQueNoCasa; A5 de hermes-120, 1.20)
  SF_DESIGNER_MISMOS_32_BITS_FMT =
    '; the same 32 bits go as %d';
  SF_DESIGNER_MISMOS_32_BITS_HEX_FMT =
    '; the same 32 bits go as %s, which its reader takes, or as %d';
  SF_DESIGNER_TOMA_ENTERO64 =
    'a whole number that fits in 64 bits';
  SF_DESIGNER_TOMA_VARIANTE =
    'a number, a string, True, False, Null or nil';
  SF_DESIGNER_TOMA_NUMERO =
    'a number, without the d, s or c suffix (the form reader reads it with ' +
    'ReadFloat, which does not take them: 45123.5d is how a Variant, or a ' +
    'property written by code, keeps a TDate)';
  SF_DESIGNER_TOMA_CARACTER =
    'one character, quoted (''A'') or by its code (#65)';
  SF_DESIGNER_TOMA_CONSTANTE =
    'a whole number or one of the named constants of its type';
  SF_DESIGNER_TOMA_CONSTANTES_FMT =
    'a whole number or one of its named constants (%s)';
  { Una lista ABIERTA con sus formas leidas del fuente (generacion 12): lo
    que su IdentTo carga, y nada mas (segunda revision de la 1.17.0) }
  SF_DESIGNER_TOMA_ABIERTA_FMT =
    'a whole number, one of its named constants (%s), or what its reader ' +
    'also takes: %s. Anything else keeps the form from opening';
  SF_DESIGNER_FORMA_HEX_FMT =
    '%0:s and a hexadecimal number (%0:sFF00FF00)';
  SF_DESIGNER_FORMA_INSERTA_FMT =
    'one of those names without the %s it inserts%s';
  SF_DESIGNER_FORMA_INSERTA_EJEMPLO_FMT =
    ' (%s for %s)';
  SF_DESIGNER_TOMA_CADENA =
    'a string (quoted as the file writes it, or without quotes: set adds them)';
  SF_DESIGNER_TOMA_COMPONENTE =
    'the Name of a component of this form, or nil to clear it';
  SF_DESIGNER_TOMA_SUBPROPIEDADES =
    'no value of its own: it is an object the component keeps, set its ' +
    'sub-properties one by one (Font.Size)';
  SF_DESIGNER_TOMA_NUMERO_QUE_CABE =
    'a number its type holds (a Single up to 3.4E38, a Double up to 1.7E308)';

  SR_DESIGNER_SET_PARENT_SOLO =
    '[DSGN-094 INVALID_PARAM] parent moves the component and goes alone, ' +
    'without prop or value: change a property with another call.';

  SR_DESIGNER_NOMBRE_INVALIDO_FMT =
    '[DSGN-095 INVALID_PARAM] "%s" is not a valid component name: an ' +
    'identifier (letters, digits and _, not starting with a digit, not a ' +
    'reserved word).';

  SR_DESIGNER_NOMBRE_SIN_BOM_FMT =
    '[DSGN-111 DENIED] The name %s has letters outside ASCII and %s is not ' +
    'UTF-8 with BOM: %s. A file''s encoding is not changed on the way: save ' +
    'it as UTF-8 (with BOM) in the IDE first, or use an ASCII name. Nothing ' +
    'was written.';
  SF_DESIGNER_SIN_BOM_FORM =
    'the IDE, the build and the renderer read a form without BOM as ANSI, ' +
    'where no such letter can be part of a name';
  SF_DESIGNER_SIN_BOM_UNIDAD =
    'the compiler reads a unit without BOM as ANSI, and the field would get ' +
    'another name than its component';

  SR_DESIGNER_NOMBRE_OCUPADO_FMT =
    '[DSGN-096 INVALID_PARAM] The name %s is taken by %s. Nothing was ' +
    'written.';
  SF_DESIGNER_OCUPA_COMPONENTE =
    'another component of the form';
  SF_DESIGNER_OCUPA_CLASE =
    'the form''s class';
  SF_DESIGNER_OCUPA_CAMPO_FMT =
    'a field of %s';
  SF_DESIGNER_OCUPA_METODO_FMT =
    'a method of %s';
  SF_DESIGNER_OCUPA_PROPIEDAD_FMT =
    'a property of %s';
  // un componente que el form HEREDA (su .dfm no lo repite si no cambia): el
  // form saltaba EComponentError al crearse (3.2 de la 1.18.0)
  SF_DESIGNER_OCUPA_HEREDADO_FMT =
    'a component the form inherits from %s';

  SR_DESIGNER_PADRE_CICLO_FMT =
    '[DSGN-097 INVALID_PARAM] %s cannot go inside %s: that is itself or one ' +
    'of its own children.';

  SR_DESIGNER_REFERENCIA_NO_ESTA_FMT =
    '[DSGN-098 INVALID_PARAM] There is no component %s in %s for %s.%s to ' +
    'point at. Nothing was written. One inside an inline frame goes as ' +
    'Frame1.Name, and one of another form as Form2.Name: those are written ' +
    'as given (the form loader resolves them, set does not read the other ' +
    'file).';

  SR_DESIGNER_REFERENCIA_TIPO_FMT =
    '[DSGN-107 INVALID_PARAM] %s is a %s, and %s.%s takes a %s or a ' +
    'descendant of it (%s). Nothing was written.';
  SF_DESIGNER_CABEN_FMT =
    'in this form: %s';
  { ...y lo que una lista de nombres del disenador no ensena (H4 de Hermes,
    1.18.2: se cortaba a 40 sin decirlo) }
  SF_DESIGNER_Y_MAS_NOMBRES_FMT =
    ' ... and %d more (command=tree lists them all)';
  SF_DESIGNER_NO_CABE_NINGUNO =
    'none in this form';

  SR_DESIGNER_CAMPO_COMPARTIDO_FMT =
    '[DSGN-099 INVALID_PARAM] The field of %s shares a declaration with ' +
    'others across lines (%s): write it on a line of its own (Button1: ' +
    'TButton;) and repeat. Nothing was written.';

  SR_DESIGNER_CAMPO_LINEA_SUCIA_FMT =
    '[DSGN-108 INVALID_PARAM] The field of %s shares its line with a ' +
    'directive or with a comment that goes on past it (%s): taking the line ' +
    'away would leave the other half behind. Move the field to a line of its ' +
    'own and repeat. Nothing was written.';

  SN_DESIGNER_NADA_QUE_QUITAR_FMT =
    '[DSGN-112] %s.%s is not written in the form (the IDE writes no line for ' +
    'a reference that is nil): nothing was changed.';

  SN_DESIGNER_CONSTANTE_ABIERTA_FMT =
    '[DSGN-110] "%s" is not one of the names %s registers, and what else its ' +
    'reader takes could not be read from its source: it was written as ' +
    'given.%s A value its reader does not take keeps the form from opening: ' +
    'check it, or set it again.';

  SR_DESIGNER_SET_LISTA_FMT =
    '[DSGN-109 INVALID_PARAM] %s.%s is a %s, a list of strings: the form ' +
    'writes it as %s.Strings = ( ... ), which set does not write. Edit those ' +
    'lines with delphi_edit (command=get shows them). Nothing was written.';

  // lo que dice insert: el bloque es el que guarda el escritor del IDE (1.22.1;
  // medido: en VCL guarda el tamano del constructor, en FMX no lo guarda)
  SN_DESIGNER_INSERT_FMT =
    '[DSGN-100] Inserted as the IDE''s writer stores it: position, the size ' +
    'its constructor gives when the IDE stores it (VCL does, scaled to the form''s PixelsPerInch; FMX keeps the ' +
    'platform size unwritten), its Name as text when the class shows one, ' +
    'TabOrder.%s Change a property ' +
    'with command=set, move it with set parent=, see it with command=preview.';
  // ...si su sitio no lo puso props (lo decia tambien con Left/Top en props:
  // rondas de Opus de la 1.22.2)
  SF_DESIGNER_INSERT_EN_10_10 =
    ' It lands at 10,10 even when something is already there: place it with ' +
    'set Left/Top (Position.X/Position.Y in FMX).';
  // ...y si lo coloca su Align, ni 10,10 ni sitio que poner (V68 de la 1.23.1:
  // FMX lo escribia sin alinear; la VCL ya alineaba, y la nota decia 10,10)
  SF_DESIGNER_INSERT_ALINEADO_FMT =
    ' Its Align (%s) places it: its position and size are the ones that ' +
    'alignment gives, as the IDE stores them.';

  // ...y de lo que su escritor guarda SIN posicion (una pagina llena su
  // control de paginas: medido, solo Caption), que no tiene 10,10 que decir
  // (1.22.2)
  // ...y de uno no visual: en el form mismo, en su Left/Top (su DesignInfo, donde el
  // disenador pinta su icono), un sitio libre si props no le dio otro (1.32.0). [x, y]
  SN_DESIGNER_INSERT_NO_VISUAL_FMT =
    '[DSGN-212] Inserted as the IDE''s writer stores it: a non-visual component on ' +
    'the form itself, at %s,%s (its Left/Top, where the designer shows its icon: a ' +
    'free spot unless props gave one), with its field and its units. Change a ' +
    'property with command=set, see it with command=preview nonvisual=true.';

  // ...y del que vive dentro de otro componente (E1 de la 1.39) [el que lo tiene]
  SN_DESIGNER_INSERT_DENTRO_FMT =
    '[DSGN-284] Inserted as the IDE''s writer stores it: inside %0:s, which holds it (it has ' +
    'no position of its own), with its field and its units. Change a property with ' +
    'command=set; put it before or after another one of %0:s with set before=, after= or index=.';

  SN_DESIGNER_INSERT_SIN_SITIO_NOTE =
    '[DSGN-169] Inserted as the IDE''s writer stores it: this class keeps no ' +
    'position of its own in the form, so there is nothing to place. Change a ' +
    'property with command=set, move it with set parent=, see it with ' +
    'command=preview.';

  // de una pagina, cual abre: el IDE guarda la seleccionada al guardar, y el
  // programa la suele poner en codigo (David, 23-oct-2026)
  SF_DESIGNER_INSERT_PAGINA_FMT =
    ' The page shown when the form opens is %0:s.ActivePage: the IDE saves the ' +
    'page selected when it saves, and a program usually sets it in code ' +
    '(%0:s.ActivePage := %1:s). preview state=%0:s.ActivePage=%1:s shows this ' +
    'page without writing anything; set ActivePage writes it in the form.';

  { Las propiedades de un componente que NO se pudieron escribir como las
    guarda el IDE (Lsp.DesignerEdit.ConLasPropiedadesDelIde): se escriben
    como se compusieron, y por que (1.22.1). }
  SN_DESIGNER_PROPIEDADES_SIN_JUEZ_FMT =
    '[DSGN-164] The lines of %s are written as composed here, not as the ' +
    'IDE''s writer stores them (%s): the IDE puts them in its own order, and ' +
    'adds what it stores, when it saves the form.';
  SF_DESIGNER_IDE_HEREDADO_FMT =
    '%s is inherited or comes from an inline frame, and the IDE stores only ' +
    'what differs from its ancestor';
  SF_DESIGNER_IDE_SIN_RESPUESTA_FMT =
    'its writer did not answer: %s';
  SF_DESIGNER_IDE_SIN_ANCESTRO_FMT =
    'the form was read without %s';
  SF_DESIGNER_IDE_SUSTITUIDA_FMT =
    'its class %s did not load: a stand-in would write it';
  SF_DESIGNER_IDE_SIN_ORDEN =
    'its writer did not give the order of its properties';
  SF_DESIGNER_IDE_NO_LO_ESCRIBE =
    'its writer did not write it';
  SF_DESIGNER_IDE_BLOQUE_ILEGIBLE =
    'a line of its block is not a property this server can read';
  SF_DESIGNER_IDE_SALTO_SIN_DUENO_FMT =
    'its reader skipped something without naming whose it was: %s';

  { Lo que el agente puso y el IDE no guarda: es el valor que la clase da
    (su escritor no lo escribe; 1.22.1). }
  SN_DESIGNER_IDE_NO_GUARDA_FMT =
    '[DSGN-165] notStored: the IDE does not write %s of %s: the form loads with ' +
    'that value without a line for it (its class gives it, or its ancestor, or ' +
    'another line that was already there); one it had is taken out.';

  { Lo que el agente puso y el IDE guarda con OTRO valor: el componente lo
    cambia al cargarse (1.22.1). Lleva [prop, nombre]: los dos valores van en
    storedAs y value, tal cual (ContenidoTalCual); repetidos dentro de esta
    frase los estropeaba el enmascarador (V103 de la 1.23.1). }
  SN_DESIGNER_IDE_GUARDA_OTRO_FMT =
    '[DSGN-166] The IDE stores %s of %s as storedAs says, not as value: the component itself ' +
    'turns the value into that when the form loads (an Align that places ' +
    'it, a date without its time, the name of the same color...), so that is ' +
    'what is written and what the form loads with.';

  { ...y el de esos dos cuando no fue ni la clase ni el componente, sino otra propiedad que puso la
    MISMA llamada despues (UNDONE= del ayudante, medido; LC3 de la 1.38): de dos TRadioButton
    marcados en una tanda, el primero decia DSGN-165. Lleva [prop, nombre] }
  SN_DESIGNER_IDE_LO_CAMBIO_OTRA_FMT =
    '[DSGN-278] %s of %s did not keep the value asked: something this same call set after it changed ' +
    'it (a ClientWidth after a Width; a radio button, which unchecks the others of its group). It has what storedAs says; ' +
    'without storedAs it has no line of its own in the file, and its value is the one that other setting leaves ' +
    '(or, with none, the one its class gives).';

  { Lo que el escritor del IDE cambio en el componente ADEMAS de lo puesto
    (alsoWritten / alsoRemoved, Lsp.DesignerEdit.PonLoQueTambienEscribio): el
    StyledSettings que FMX quita al poner un TextSettings no salia en la
    respuesta (dirigido de Hermes de la 1.28, dos rondas; I30 del cierre). Lleva
    [nombre]; las lineas van en los campos, no en la frase (V103). }
  SN_DESIGNER_IDE_TAMBIEN_ESCRIBE_FMT =
    '[DSGN-189] Storing it as the IDE does also changed other lines of %s - alsoWritten ' +
    'and alsoRemoved: the component itself does that when the property is set (a ' +
    'TextSettings value takes its flag out of StyledSettings, for one), so they are ' +
    'part of what the form says and loads with now.';

  { Lo que el cambio hizo en OTROS componentes como lo hace el IDE (othersWritten /
    othersRemoved, Lsp.DesignerEdit.LoQueHizoEnOtros, 1.31): los hijos anclados de
    un padre que cambia de tamano, la pestana activa de un TTabControl al que se
    suelta un TTabItem (informes de campo del 3-dic-2026). Las lineas van en los
    campos (V103). }
  SN_DESIGNER_EN_OTROS =
    '[DSGN-207] The IDE''s designer changes these OTHER components too when it ' +
    'does this - their own classes react on the loaded form: an anchored child ' +
    'follows its parent''s new size, a tab dropped into a tab control becomes ' +
    'the active one -, so they were written as well, as its writer stores them.';

  { ...y lo del componente MOVIDO (set parent=): su tamano en el padre nuevo, sus
    Explicit* y su DesignSize, que recalcula la carga del form (Z3a#6 de la 1.35). Iba
    en othersWritten, que dice OTROS (L1 del revisor de correccion de la 1.35). Lleva
    [nombre]. }
  SN_DESIGNER_MOVIDO_CARGA_FMT =
    '[DSGN-270] loadWritten and loadRemoved are lines of %s itself: its new ' +
    'parent recomputes them when the form loads (its size when aligned, its ' +
    'Explicit* bounds), and the IDE writes them that way when it saves.';

  { Un set que no cambia ningun valor pedido no escribe el fichero (D28 de la
    1.29.3): cada propiedad pedida dice tras el escritor del IDE lo mismo que
    decia el form. Lo demas que el escritor reescribiria es de la CARGA (un
    TabOrder renumerado, el Size de un control alineado) y el form carga igual.
    Medido en campo el 18-nov-2026: dos set de HitTest=False, que ya lo era,
    reescribieron TabOrder y Size.Height con DSGN-189, y el agente los deshizo
    a mano. Lleva [nombre]. }
  SN_DESIGNER_NADA_CAMBIA_FMT =
    '[DSGN-202] Nothing was written: %s already loads with what was asked (the form ' +
    'says it already, or it is the value its class gives it). Lines the IDE''s ' +
    'writer would also rewrite in it come from loading the form (a TabOrder ' +
    'renumbered, the Size of an aligned control), and the form loads the same ' +
    'without them.';

  { Lo que el escritor del IDE reescribio en el componente y la propiedad puesta
    no cambio: la CARGA del form lo recalcula (un TabOrder renumerado, el Size de
    un control alineado), y el escritor lo escribe igual sin lo puesto
    (loadWritten / loadRemoved, Lsp.DesignerEdit.PonLoQueTambienEscribio; D28 de
    la 1.29.3). Iba en alsoWritten con DSGN-189, que lo achacaba al setter
    (medido: un set de Opacity reescribia el Size.Height viejo de un Client).
    Lleva [nombre]. }
  SN_DESIGNER_CARGA_TAMBIEN_ESCRIBE_FMT =
    '[DSGN-203] loadWritten and loadRemoved are lines of %s that the property did ' +
    'not change: loading the form recomputes them (a TabOrder renumbered, the Size ' +
    'of an aligned control) and the IDE writes them that way whenever it saves the ' +
    'form. The form loads the same with or without them: nothing to undo.';

  { Lo que el agente puso en una propiedad que su clase declara stored False:
    el IDE no la guarda nunca por su nombre y lo que el form guarda de ella va
    en otras (en FMX, Width y Height van en Size). Decia DSGN-165, "el valor de
    la clase", con Size.Width escrito (completo de Opus de la 1.22.1). Lleva
    [prop, nombre, por que, SF_DESIGNER_IDE_VER_STOREDIN o SF_DESIGNER_IDE_NADA_CAMBIA
    si no cambio nada de lo que guarda]: lo que escribe por ella va en storedIn,
    tal cual, y no repetido aqui (V103 de la 1.23.1). El POR QUE:
    SF_DESIGNER_IDE_STORED_FALSE, o SF_DESIGNER_IDE_SOLO_SE_LEE para lo que su
    clase define por codigo sin escritor (Font.Size de un TLabel FMX; C9 de la
    1.28: decia "stored False" de lo que no lo es). }
  SN_DESIGNER_IDE_GUARDA_EN_OTRAS_FMT =
    '[DSGN-167] The IDE does not store %s of %s by that name (%s): the form ' +
    'keeps it in the properties the IDE writes for it - here: %s.';
  SF_DESIGNER_IDE_STORED_FALSE =
    'its class declares it not stored';
  SF_DESIGNER_IDE_SOLO_SE_LEE =
    'its class only reads it, by code, for older forms, and has nothing to ' +
    'write it with';
  SF_DESIGNER_IDE_NADA_CAMBIA =
    'nothing it stores changed';
  SF_DESIGNER_IDE_VER_STOREDIN =
    'the ones storedIn shows, of all that was set in this call (what already had its value changes no line)';

  SN_DESIGNER_YA_ESTA_FMT =
    '[DSGN-101] %s is already inside %s: nothing to move.';

  SN_DESIGNER_DELETE_NOTE =
    '[DSGN-102] Deleted with everything inside it, the references to it in ' +
    'the form, its field and its empty handlers; handlersKept are used by ' +
    'something else and were not touched. usesInCode are lines of the unit ' +
    'that still name a deleted component: the compiler stops there (E2003) - ' +
    'fix them with delphi_edit.';

  { delete sin el juez de la carga (K15 del cierre de la 1.32.0): no se pudo preguntar
    que hace su quitada en los demas, y se dice. %s = por que (el fallo del ayudante) }
  SN_DESIGNER_BORRADO_SIN_JUEZ_FMT =
    '[DSGN-217] Deleted, but the IDE helper could not say what removing it does ' +
    'to the other components (%s). In the IDE a control whose Action goes keeps ' +
    'the Caption and Hint the action gave it, and an aligned neighbour takes the ' +
    'space: check them with get.';

  { decia que el IDE no renombra sus metodos; los que el IDE nombro por el
    (Button1Click) los renombra: su declaracion, su cabecera y su linea del
    form, y el codigo no lo toca (medido en el IDE con David, 24-oct-2026) }
  SN_DESIGNER_RENAME_NOTE =
    '[DSGN-103] Renamed as the IDE renames it: in the form - every line of ' +
    'it that names the component included -, in its field, and the handlers ' +
    'the IDE named after it (Button1Click -> BtnOkClick: their declaration, ' +
    'their header and the form lines that bind them; methodsRenamed), and ' +
    'its Caption or Text when it was its name, as its class''s SetName does ' +
    'in the IDE (textFollowed). The ' +
    'code is not touched, as in the IDE: usesInCode are lines of the unit ' +
    'that still use an old name - the component, or a renamed handler called ' +
    'from code - and will not compile until changed (delphi_edit). ' +
    'methodsWithOldName carry the old name but were not the IDE''s own: they ' +
    'keep it.';

  SN_DESIGNER_IMPACTO_SIN_CLASE_FMT =
    '[DSGN-104] The class %s is not in %s: its code was not looked at.';

  SR_DESIGNER_SET_PROP_FMT =
    '[DSGN-105 INVALID_PARAM] "%s" is not a valid property name: an ' +
    'identifier, dotted for a sub-property (Font.Size, Position.X), or one ' +
    'inside an item of a collection by its key (Columns[2].Title.Caption).';
  { C5 de la 1.34: set de una propiedad de un ITEM por su clave (la de loadWritten).
    %0:s el componente, %1:s la clave }
  SR_DESIGNER_SET_ITEM_NO_ESCRITA_FMT =
    '[DSGN-251 DENIED] %0:s has no line %1:s: set changes a property already ' +
    'written in an item of a collection, where its line is (command=get shows ' +
    'the block; items count from 0). One the file does not write yet goes ' +
    'with the whole collection (value < item ... end >) or delphi_edit.';
  { ...y un valor de un item que el lector del IDE SALTA (su Ignore): %0:s lo puesto
    (SF_DESIGNER_VALOR_PUESTO_FMT), %1:s la clase que leia, %2:s la propiedad, %3:s su motivo }
  SR_DESIGNER_SET_ITEM_NO_CARGA_FMT =
    '[DSGN-253 DENIED] %0:s: the IDE''s form reader skips it (%1:s.%2:s: %3:s), ' +
    'as its Ignore would, and the form would not open until it is fixed. ' +
    'Nothing was written: give a value of the type that property takes.';
  { ...y un bloque (una lista, una coleccion, un binario) dentro de un item: %0:s el
    componente, %1:s la clave }
  SR_DESIGNER_SET_ITEM_BLOQUE_FMT =
    '[DSGN-252 DENIED] %0:s.%1:s holds a list, a collection or a binary ' +
    'block, or the value is one: inside an item, set takes one-line values. ' +
    'Set the whole collection (value < item ... end >) or use delphi_edit.';

  SN_DESIGNER_YA_SE_LLAMA_FMT =
    '[DSGN-106] The component is already called %s: nothing to rename.';

  SF_DESIGNER_SOBRECARGADO =
    'overloaded: several methods carry this name';
  SF_DESIGNER_LO_ATA_FMT =
    'bound by %s';
  SF_DESIGNER_LO_USA_FMT =
    'used at %s';
  SF_DESIGNER_COMPARTE_LINEAS =
    'its implementation shares lines with other code: left in place';
  SF_DESIGNER_USOS_MAS_FMT =
    '... and %d more lines';
  { la que estaba en el uses de la implementacion y pasa a la interfaz: el IDE la pone
    alli al guardar el form sin mirar la implementacion, y en las dos es E2004 (W12 de la
    1.35, medido con David). [las unidades, el .pas] }
  SN_DESIGNER_USES_MOVIDA_FMT =
    '[DSGN-272] %s moved from the implementation uses of %s to the interface ' +
    'uses: the IDE puts it there when it saves the form, without looking at the ' +
    'implementation, and a unit in both sections is E2004.';
  { las de la cadena de su clase que el IDE pone al guardar y que la clausula no deja
    poner (un uses en ramas): el insert se escribe igual, el campo compila sin ellas.
    [las unidades, el porque] }
  SN_DESIGNER_UNIDADES_DE_LA_CADENA_FUERA_FMT =
    '[DSGN-271] The IDE adds the units of its class line (%s) to the interface ' +
    'uses when it saves the form, and they could not be written: %s The field ' +
    'compiles without them; add them with delphi_edit adduses section=interface ' +
    'where the clause allows it.';
  SF_DESIGNER_USES_EN_IMPL_FMT =
    '%s is in the implementation uses of %s, and the field in the interface ' +
    'needs it there: move it (delphi_edit removeuses, then adduses ' +
    'section=interface)';
  SF_DESIGNER_SIN_CAMPO_FMT =
    '%s had no published field in %s (command=check-binding says what else ' +
    'is missing)';

  SF_DESIGNER_RENDER_SIN_RESPUESTA_FMT =
    'exit code %d and no answer (%s)';
  { el conversor (V71) que no contesta a tiempo: no carga el form, asi que
    "algo del form espera" (DSGN-062) no es su causa (V102 de la 1.23.1).
    %d = los segundos }
  SF_DSGN_CONVERSOR_TIEMPO_FMT =
    'it did not answer in %d s and was stopped';

  SR_DESIGNER_FRAMEWORK =
    '[DSGN-002 INVALID_PARAM] framework must be vcl or fmx.';

  SR_DESIGNER_NEED_CLASS =
    '[DSGN-003 INVALID_PARAM] "classname" is missing (the class of the component, ' +
    'e.g. TButton).';

  SR_DESIGNER_NEED_PROP =
    '[DSGN-004 INVALID_PARAM] "prop" is missing (the property, e.g. Align).';

  SR_DESIGNER_NEED_PATH =
    '[DSGN-005 INVALID_PARAM] "path" is missing (the .dfm or .fmx).';

  SR_DESIGNER_NEED_COMPONENT =
    '[DSGN-006 INVALID_PARAM] "component" is missing (the Name of the component ' +
    'in the form).';

  SR_DESIGNER_NOT_FORM =
    '[DSGN-007 INVALID_PARAM] That is not a designer (.dfm/.fmx).';

  SR_DESIGNER_ILEGIBLE_FMT =
    '[DSGN-041 DENIED] %s cannot be read as a form: %s. A binary .dfm is ' +
    'converted with delphi_designer command=to-text; a damaged one has ' +
    'its last good copy in the __delphi-patch trash next to it.';

  { Un .dfm BINARIO ya se lee al vuelo (Lsp.DesignerBin, la conversion del
    propio IDE); solo uno danado sigue rechazado. Textos del 24-sep-2026,
    tras el reporte de Hermes (un form legacy dejaba ciego al agente). }
  SN_DESIGNER_BINARY_VIEW =
    '[DSGN-009] BINARY DFM on disk, read on the fly as text (what the ' +
    'IDE shows in "View as Text"): what you see is faithful. To EDIT it, ' +
    'convert it to text with command=to-text (backup first) and from ' +
    'there it is edited like any .dfm; command=to-binary is the way back.';
  SN_DESIGNER_TOTEXT_FMT =
    '[DSGN-010] CONVERTED %s to TEXT: %d binary bytes -> %d lines, the ' +
    'same conversion the IDE does. Backup: %s. The IDE opens it just the ' +
    'same and on saving keeps the format it finds; from now on it is ' +
    'read, searched and edited like any .dfm.';
  SN_DESIGNER_TOBINARY_FMT =
    '[DSGN-011] CONVERTED %s to BINARY: %d bytes, with the resource ' +
    'wrapper the IDE writes. Backup: %s. From here on it is read on the ' +
    'fly, but it is not edited until it is converted back to text.';
  SN_DESIGNER_ALREADY_FMT =
    '[DSGN-012] %s is already %s: nothing to do.';
  { to-text de un form de TEXTO que el IDE no carga (UTF-16 o UTF-32, A28 de
    la 1.23): decodificado, leido por el parser del IDE y escrito por SU
    conversor, como lo deja el IDE al guardarlo (David, 24-oct-2026: tras
    "Save", sus dos forms quedaron en ASCII). La unidad no se toca. %s = el
    fichero, %s = su codificacion, %s = SF_DSGN_TOTEXT_ASCII o
    SF_DSGN_TOTEXT_UTF8BOM, %d = las lineas, %s = la copia. }
  SN_DESIGNER_TOTEXT_ANCHO_FMT =
    '[DSGN-170] CONVERTED %s, a text form in %s that the IDE''s form ' +
    'reader does not load, to the text the IDE writes (%s): %d lines. ' +
    'Backup: %s. The IDE opens it now and the designer commands work on ' +
    'it; its unit was not touched.';
  SF_DSGN_TOTEXT_ASCII =
    'ASCII, a character outside it as #N';
  SF_DSGN_TOTEXT_UTF8BOM =
    'UTF-8 with a BOM, for a name outside ASCII';
  SR_DESIGNER_FMX_ALWAYS_TEXT =
    '[DSGN-013 DENIED] A .fmx is always text (FireMonkey has no binary ' +
    'format): to-binary is only for .dfm, and to-text takes a .fmx only ' +
    'when it is saved in UTF-16 or UTF-32, which the IDE does not load.';
  SN_READ_BINARY_DESIGNER =
    '[READ-004] BINARY DFM on disk, shown as text (the IDE''s own ' +
    'conversion, "View as Text"). What you read is faithful, but it is ' +
    'NOT edited this way: delphi_designer command=to-text converts it to ' +
    'text on disk (backup first) and from there it is edited like any ' +
    '.dfm.';
  { Lo que no vuelve igual por su codificacion se dice al LEERLO (la regla de
    ida y vuelta de los escritores, David 9-oct-2026): se leia callado, o
    reventaba con un SYS-006. %s = la codificacion. }
  SN_READ_BYTES_NO_VUELVEN_FMT =
    '[READ-007] NOTE: some bytes of this file do not fit its encoding (%s) ' +
    '- a mixed or damaged file. They are shown as U+FFFD, and delphi_edit, ' +
    'delphi_textedit and the other writers refuse to write it back ' +
    '(EDIT-038): fix it in its editor (the IDE for a source), or restore ' +
    'a good copy.';
  { ...con la primera linea que no cuadra y, en un UTF-8, como seria leida
    en la otra codificacion posible: el agente ve las dos (David,
    9-oct-2026). %s = la linea citada (CitaDeLinea); en la segunda, %s = esa
    codificacion y %s = la linea. }
  SF_READ_PRIMERA_NO_CUADRA_FMT =
    'The first line that does not fit: %s';
  SF_READ_OTRA_LECTURA_FMT =
    'Read as %s, that line would be: %s';
  { Un FUENTE en UTF-8 sin BOM con acentos (regla 5 de la 1.18.0, David
    9-oct-2026): se lee y se escribe como UTF-8, que es lo que son sus bytes
    y lo que ensena el editor del IDE (medido), pero dcc lo compila como ANSI
    (medido: mojibake en el exe) salvo con DCC_CodePage=65001 (medido). La
    salida es la del IDE: guardarlo le pone el BOM (medido). %s = la pagina
    ANSI de la maquina (EncName). }
  SN_READ_UTF8_SIN_BOM_FMT =
    '[READ-008] NOTE: this source is UTF-8 WITHOUT a BOM. The IDE shows its ' +
    'accents right, but the compiler reads a source without BOM as ANSI ' +
    '(%s) - unless its project sets DCC_CodePage=65001 - so its accented ' +
    'string literals and names reach the program as mojibake (accents in ' +
    'comments do no harm). The way out is the IDE''s: open it and save it, ' +
    'and the IDE writes it as UTF-8 with a BOM, which the compiler reads ' +
    'right. This server keeps the file as it is (its bytes are UTF-8).';
  { ...y un FORM sin BOM cuyos bytes son UTF-8: el IDE, dcc y este servidor lo
    leen en ANSI (medido con dcc el 13-oct, testsserver\mide-dfm: la o de
    Configuracion partida en dos letras en el exe), y lint daba CLEAN. Aqui
    el IDE no lo arregla al guardar - lo lee ya partido -: convertirlo es
    cambiar la codificacion, del usuario. Pero un ANSI de verdad puede casar
    con UTF-8 por azar (CAFE con E acentuada y puntos suspensivos, C9 85) y
    ningun juez lo distingue: la nota no lo afirma, ensena las dos lecturas
    (NotaDeUtf8SinBom) y dice que hacer en cada caso (W3 del revisor de
    cierre de la 1.18.2: afirmaba y recomendaba convertir, y en ese ANSI
    convertir perdia el acento). %s = la pagina ANSI. }
  SN_READ_FORM_UTF8_SIN_BOM_FMT =
    '[READ-009] NOTE: this form has no BOM and its bytes would also read as ' +
    'UTF-8. The IDE, the compiler and this server read a form without BOM ' +
    'as ANSI (%s). Compare the two readings below: if the ANSI one shows ' +
    'each letter above ASCII as two (mojibake), the form was written as ' +
    'UTF-8 without a BOM and that is what the program gets - converting it ' +
    'to UTF-8 with a BOM fixes it, a change of encoding, so the user''s ' +
    'call; if the ANSI one reads right, the form is ANSI and there is ' +
    'nothing to do. This server keeps the file as it is.';

  SR_DESIGNER_EMPTY =
    '[DSGN-014 DENIED] The file contains no object: a form file is ONE ' +
    'object block, the form itself (object Form1: TForm1 ... end), and every ' +
    'command reads it. A copy that had it comes back from the trash ' +
    '(delphi_list includetrash=true, then delphi_move); otherwise write the ' +
    'whole text with delphi_upload, which the IDE''s form parser judges. A ' +
    'NEW form is delphi_create kind=form-vcl or form-fmx with project=: it ' +
    'writes the unit and its form together.';

  SR_DESIGNER_CLASS_FMT =
    '[DSGN-015 NOT_FOUND] The class "%s" is not in the %s table of this ' +
    'Delphi (it is not a persistent class of the source its library and ' +
    'browsing paths reach: a typo, a class of the other framework, or a ' +
    'component whose source is not installed). delphi_components lists the ' +
    'installed packages.';

  { ...con una unidad delante que no la declara, y la clase sola si esta (K16 del
    cierre de la 1.32.0: Vcl.Foo.TButton decia DSGN-015, "un typo"). [lo pedido, el
    marco, la clase, su unidad] }
  SR_DESIGNER_CLASE_OTRA_UNIDAD_FMT =
    '[DSGN-218 NOT_FOUND] "%0:s" is not in the %1:s table: the unit in front of ' +
    'it does not declare %2:s, which is in %3:s. Give it as %3:s.%2:s, or by ' +
    'its name alone.';

  { El tercero, ': ' y lo que dice EL juez de set (JuzgaPropiedad) - el
    porque, con la pista del otro marco (1.20) -, o '' cuando el juez calla. }
  SR_DESIGNER_PROP_FMT =
    '[DSGN-016 NOT_FOUND] %s is not a published property of %s%s. ' +
    'command=info lists them all.';

  { Una propiedad objeto: lo suyo se pregunta a SU clase, como el enlace de
    la ayuda de Delphi (David, 1.20); nunca una equivalencia entre marcos. }
  SN_DESIGNER_PROP_CLASE_FMT =
    '[DSGN-155] An object of class %0:s: command=info classname=%0:s ' +
    'framework=%1:s lists its own properties, and set writes them dotted ' +
    '(%2:s.<property>).';

  // DSGN-017 (el componente que no esta, de get) se retiro en la 1.23: es
  // DSGN-078, la de los comandos que escriben, con sus nombres
  // (ComponenteQueNoEsta, A16)

  SN_DESIGNER_INFO_NOTE =
    '[DSGN-018] Published properties read from the source of the active ' +
    'Delphi (inherited included), and in definedByCode what the class streams ' +
    'by code (its DefineProperties: written to the form without being ' +
    'published; set writes one only if the IDE''s form reader loads the ' +
    'value). A property absent from both does NOT stream in a .dfm/.fmx: ' +
    'do not write it - unless definedByCode has "*" (names built at run ' +
    'time, which the source does not tell). A property of kind class whose ' +
    'type is not a component is an object: classname=<its type> lists its ' +
    'own, written dotted (Font.Size); one whose type is a component ' +
    '(PopupMenu) takes a component''s Name.';

  { Una clase que no publica nada y tiene descendientes: la de una propiedad
    cuya instancia elige el codigo (revision de la 1.12.0). }
  SN_DESIGNER_INFO_FAMILIA_FMT =
    '[DSGN-057] %s publishes nothing itself: a property of this type holds a ' +
    'DESCENDANT chosen by code (TLabel.TextSettings holds a ' +
    'TLabelTextSettings). descendantsPublish lists what its descendants ' +
    'publish; which one a given property holds is not in the source.';

  { Las tablas del disenador salen del FUENTE de cada Delphi
    (Lsp.DesignerMetaGen). Sin fuente no hay tabla, y no se valida con la de
    otro Delphi: "no esta" dejaria de querer decir "no existe". }
  SR_DESIGNER_SIN_FUENTE_FMT =
    '[DSGN-050 INTERNAL] No designer table for %s: this installation has no ' +
    'Delphi source to read the published properties from (no System.pas in ' +
    'the IDE''s library or browsing paths). The server does not check a ' +
    'form against the table of another Delphi. Install the source with the ' +
    'RAD Studio installer, or check the form in the IDE.';

  { La primera vez tras instalar, actualizar o tocar las rutas del IDE la
    tabla se genera del fuente (segundos); quien llama espera un rato y, si
    no ha acabado, se le dice que vuelva. }
  { Un insert que dejaria un frame dentro de si mismo, directo o por otro: la lectura
    no acabaria nunca. %s la clase, %s el porque (el del lector, o que es la del frame).
    DSGN-015 decia "no esta en la tabla" con la receta a mano, que llevaba a escribir
    el ciclo, y por otro frame se escribia (dirigido de Luna y Qwen, 1-nov-2026). }
  SR_DESIGNER_INSERT_FRAME_CICLICO_FMT =
    '[DSGN-186 DENIED] Inserting %s here would make a frame contain itself, so ' +
    'nothing was written: it could never finish loading. %s';
  SF_DESIGNER_ES_ESTE_FRAME_FMT =
    '%s is the class of this frame.';

  { Un juez que tarda mas de lo que espera un cliente: escribir despues es una
    edicion que el cliente da por perdida y repite (medido el 1-nov-2026 en la VM:
    FileListBox1 tras rendirse el cliente, y el reintento, FileListBox2). }
  SR_DESIGNER_JUEZ_TARDO_FMT =
    '[DSGN-185 DENIED] Judging this edit of %s took %d s, longer than a client ' +
    'may wait for an answer, so nothing was written: an edit that lands after ' +
    'the client gave up gets repeated, and lands twice. Repeat the same call: ' +
    'what is slow the first time is ready now. If it is slow every time, ' +
    'something in the form waits when it loads (a connection with nothing to ' +
    'open, usually): change that with delphi_edit.';
  { ...y el que se fue esperando su turno de escribir: otra llamada escribia, o compilaba (informe de
    campo, 1-ene-2027: 273 s detras de un Deploy, y DSGN-254 echaba la culpa al form y mandaba partir
    la tanda). %0:s el form, %1:d los segundos de espera }
  SR_DESIGNER_ESPERO_SU_TURNO_FMT =
    '[DSGN-290 DENIED] This edit of %0:s waited %1:d s for its turn - another call was writing on ' +
    'this server, or building (nothing is written while a build runs) - and what was left of the ' +
    'time a client waits for an answer was too short to judge it, so nothing was written: an edit ' +
    'that lands after the client gave up gets repeated, and lands twice. Nothing is wrong with the ' +
    'form or with the edit: repeat the same call.';

  { ...y el mismo plazo, agotado, cuando lo juzgado ya esta escrito o es un lint:
    por que no se le pregunto al lector (Lsp.FormRender.LoQueNoCargaElIde; A3 de
    la 1.27). Los mismos argumentos que DSGN-185: el form y los segundos. Con su
    id: es un motivo como los demas del lector (DSGN-062, RENDER-007), y sin el
    ni un agente ni el corpus lo distinguian (sin id). }
  SR_DSGN_JUEZ_SIN_TIEMPO_FMT =
    '[DSGN-188 DENIED] The IDE''s form reader was not asked: this call had ' +
    'already taken %1:d s with %0:s, longer than a client may wait for an answer';

  SR_DESIGNER_GENERANDOSE_FMT =
    '[DSGN-051 DENIED] The designer table of %s is still being generated ' +
    'from its source (the first use after an install, an update or a change ' +
    'of the library paths). Try the same call again in a minute.';

  { Un fallo del generador no se repite en cada llamada: se recuerda un rato
    (Lsp.DesignerMetaGen) y se dice con su motivo. }
  SR_DESIGNER_TABLA_FALLO_FMT =
    '[DSGN-053 INTERNAL] The designer table of %s could not be generated from ' +
    'its source: %s. The server log has it; it is tried again in %d minutes ' +
    'or as soon as the source in the library paths changes.';

  { Ni MetaTable ni el lint tumban nada (revision de la 1.12.0): una
    excepcion (la tabla purgada por otro proceso entre mirarla y leerla...)
    se dice como lo que es, no como un fallo de la herramienta. }
  SR_DESIGNER_TABLA_ERROR_FMT =
    '[DSGN-054 INTERNAL] The designer table could not be used: %s';

  { El lint que va detras de cada edicion de un .dfm/.fmx no espera a la
    tabla: dice que no valido, y por que - con la edicion YA escrita, asi que
    nunca "vuelve a llamar" (un agente lo leia como repetir la edicion:
    revision de la 1.12.0). Las razones van en SF_DSGN_RAZON_*. }
  SN_DESIGNER_LINT_SIN_TABLA_FMT =
    '[DSGN-052] NOTE: the properties of this form were NOT checked against ' +
    'the framework: %s. The edit itself is done: do not repeat it.';
  SF_DSGN_RAZON_SIN_FUENTE_FMT =
    '%s has no Delphi source to read them from';
  { La tabla que contesta es la de ANTES de un cambio en el fuente de la
    libreria (Lsp.DesignerMetaGen.TablaDeInstalacion): lo que ese cambio
    trajo no esta en ella. Un RegisterFmxClasses recien escrito salia como
    que nadie registraba la clase, sin decir de cuando era la tabla (VM,
    28-nov-2026). %s = el Delphi }
  SN_DSGN_TABLA_ANTERIOR_FMT =
    '[DSGN-205] NOTE: the class table of %s that answered is from BEFORE the ' +
    'last change in its library source (a unit saved, added or removed); a ' +
    'new one follows within minutes. What that change brought - a class, a property, ' +
    'a RegisterClass - is not in it yet, so a "not in the table", "does not ' +
    'publish" or "no unit registers" here may be stale: ask again in a few ' +
    'minutes.';
  SF_DSGN_RAZON_GENERANDOSE_FMT =
    'the table of %s is still being generated from its source (delphi_designer ' +
    'command=lint checks this form once it is ready)';
  SF_DSGN_RAZON_FALLO_FMT =
    'the table of %s could not be generated (%s)';
  SF_DSGN_RAZON_ERROR_FMT =
    'the check itself failed (%s)';

  SL_DESIGNER_TABLAS_GENERADAS_FMT =
    'Designer tables of %s (build %s) generated from its source: %d units ' +
    'read in %d ms; VCL %d facts, FMX %d facts.';
  SL_DESIGNER_TABLAS_FALLO_FMT =
    SL_MARCA_AVISO +
    ': the designer tables of %s could not be generated: %s';

  { Un filtro que no casa con nada devolvia properties:[] y total:0 sin mas,
    y un agente pequeno lo leia como un fallo de RTTI (Hermes, 28-sep-2026:
    TLabel FMX con filter=Font; la fuente va en TextSettings). Desde la 1.20
    el filtro mira tambien dentro de las propiedades objeto, y la coda a mano
    de FMX ("la fuente va en TextSettings") sobra: lo encuentra la tabla. }
  SN_DESIGNER_INFO_FILTRO_VACIO_FMT =
    '[DSGN-048] No published property or event of %s contains "%s", nor ' +
    'one of its object properties one level down (it publishes %d; the ' +
    'filter is a substring of the name, case-insensitive). Not an RTTI ' +
    'failure: the class simply has no such member.';

  SN_DESIGNER_INFO_TRUNCATED =
    '[DSGN-042] The list is truncated: filter=<text> narrows it to the ' +
    'properties whose name contains it.';

  SN_DESIGNER_TREE_NOTE =
    '[DSGN-019] Component tree of the designer. get shows one ' +
    'component; lint checks classes, properties and enum values against ' +
    'the framework tables.';

  SN_DESIGNER_TREE_MAXDEPTH_FMT =
    '[DSGN-059] Cut at level %d: %d objects show only their childrenCount. ' +
    'Raise maxdepth, or ask for the subtree of one of them with ' +
    'component=<name> (command=get gives its block).';

  { %0:s el form, %1:s lo de su .pas (SF_DESIGNER_LINT_CON_PAS o _SIN_PAS) }
  SN_DESIGNER_LINT_OK_FMT =
    '[DSGN-020] LINT CLEAN: %0:s - no unknown class, unpublished property or bad ' +
    'enum value; the IDE''s form reader loads it; %1:s';
  SF_DESIGNER_LINT_CON_PAS = 'its .pas matches it (check-binding).';
  SF_DESIGNER_LINT_SIN_PAS = 'it has no .pas of its name beside it, so it was not checked against a class.';

  SN_DESIGNER_LOOKUPS_SIN_JUZGAR_FMT =
    '[DSGN-178] Not judged: its %d StyleLookup value(s). They come from a StyleBook ' +
    'this lint does not read - one of its own kept in binary, another form''s, its ' +
    'ancestor''s or, in a frame, the one of the form that hosts it. styles=<its ' +
    '.style or folder> judges them against it.';

  SN_DESIGNER_LINT_BAD_FMT =
    '[DSGN-038] %d designer warnings in %s (the same one on several lines counts ' +
    'once, with its lines; unpublished ' +
    'property or nonexistent enum value, a value the IDE''s own form reader ' +
    'does not load, or the form file does not match its ' +
    'class: event to a nonexistent or NOT published method, object ' +
    'without a field, repeated name):';

  SN_DESIGNER_BINDING_LINT_HEADER =
    '[DSGN-021] *** DESIGNER WARNING: the form does NOT match its class ' +
    '(check-binding). The build passes, because the compiler does not ' +
    'look at this; each line says what happens when the program LOADS the ' +
    'form (an event wired to a method that is not published does not ' +
    'resolve: "Invalid property value" / EReadError). Fix it before ' +
    'deploying: ***';

  SN_PATCH_INSERT_PUBLISHED_BY_EVENT_FMT =
    '[EDIT-031] published section chosen by the tool: the paired ' +
    'designer %s wires ''%s'' as an event, and streaming only resolves ' +
    'published methods';

  // ---- delphi_git: ramas ----

  SR_BUILD_INCLUDE_OUTSIDE_FMT =
    '[BUILD-028 DENIED] I will not build this. The %s directive of %s ' +
    'brings into the build a file that is OUTSIDE what a build here may ' +
    'read (the workspace and the IDE''s library). The compiler opens it ' +
    'with the server''s permissions, and ' +
    'what goes in comes back out in two places: inside the binary (which ' +
    'is then downloaded) and quoted word for word in the errors when the ' +
    'file is not Pascal. The paths of {$I} and {$R} have to stay inside ' +
    'the workspace (or the IDE''s library).';

  // Un $I o un $R relativo a la carpeta ACTUAL de otra unidad ("E:x"): dcc lo
  // abre desde una carpeta que no nombra nadie, y la puerta no sabe que
  // fichero es (A9b de la 1.23, Lsp.BuildRunner.IncludeDirectivesDenied)
  SR_BUILD_INCLUDE_NO_VERIFICABLE_FMT =
    '[BUILD-057 DENIED] I will not build this. The %s directive of %s ' +
    'names a path relative to the current folder of another drive, and ' +
    'which file the compiler opens depends on that folder, which nothing ' +
    'names: a path the build reads that cannot be checked is not ' +
    'approved. Write it relative to the source''s folder, or complete.';

  // La directiva de la extension del binario (E, EXTENSION) con una ruta dentro: dcc pega su argumento al nombre
  // tal cual y Windows colapsa los "..": el binario sale donde diga el fuente (rev7 de la 1.38, medido: desde un
  // rename en preview, en la carpeta del propio servidor; por delphi_build, tambien en la 1.37.0)
  SR_BUILD_EXTENSION_CON_RUTA_FMT =
    '[BUILD-100 DENIED] I will not build this. The %s directive of %s sets the extension of the binary, and ' +
    'the compiler appends it to the name as it is written: with a folder separator, "..", ":" or a character ' +
    'Windows does not allow in a name, the binary would land somewhere else. Write a plain extension (dll, ' +
    'bpl, scr...).';

  { El <fuente principal>.cfg: dcc lo lee en CADA compilacion - junto al fuente principal, tambien con --no-config
    (que solo quita dccNN.cfg) y tambien lanzado por msbuild; el IDE no - y lleva opciones de compilador que el
    .dproj no declara y la puerta no veia: con -U o -I a una carpeta de fuera compilaba fuentes de alli, y con -E o
    --doc -NX escribia el binario o un .xml por unidad FUERA de las raices (medido el 25-dic-2026, tambien con la
    1.37.0; David: "vamos a cerrar agujeros"). [el .cfg, lo que le pasa: una de las SF_BUILD_CFG_ de abajo] }
  SR_BUILD_CFG_FMT =
    '[BUILD-101 DENIED] I will not build this. %0:s sits next to the main source, and the command-line compiler ' +
    'reads it on every build (the IDE does not: for it the options of a build live in the .dproj). %1:s. Take ' +
    'that option out of the file - or delete the file, if it is a leftover of an old Delphi - and build again; a ' +
    'folder the project really needs can be added to the workspace by whoever runs this server.';
  { [la opcion como esta escrita] }
  SF_BUILD_CFG_LEE_FUERA_FMT =
    'Its option %s names a path OUTSIDE what a build here may read (the workspace and the IDE''s library): the ' +
    'compiler would open files from there with the server''s permissions';
  { [la propiedad, el fichero, el valor]. Un espacio de nombres con una ruta: ESPACIOS_DE_NOMBRES, Lsp.BuildRunner }
  SR_BUILD_ESPACIO_DE_NOMBRES_FMT =
    '[BUILD-102 DENIED] I will not build this. <%0:s> in %1:s has "%2:s", which is not a namespace but a path. The ' +
    'compiler writes it in front of the name of a unit, in every folder where it looks for one or leaves its .dcu, so ' +
    'it would read or write outside the folders of this build. A namespace is a name with dots: no "\", "/", ":" nor ' +
    '"..". Put the folder in the search path (delphi_config add-searchpath).';
  SF_BUILD_CFG_NO_VERIFICABLE_FMT =
    'Its option %s names a path this server cannot resolve (a wildcard, a path relative to another drive, a ' +
    'character that may or may not split the option), and what cannot be checked is not approved';
  { [la opcion, la negativa de la puerta de escribir] }
  SF_BUILD_CFG_ESCRIBE_FMT =
    'Its option %0:s sends what the compiler writes to a folder of its own, where this session cannot write (%1:s). ' +
    'The output folders of a build are set in the project (delphi_config set-output)';
  SF_BUILD_CFG_GENERA_FMT =
    'Its option %s makes the compiler write files this build does not account for (C++ headers and objects, XML ' +
    'documentation). Set that in the project';
  SF_BUILD_CFG_NOMBRE_FMT = 'Its option %s changes the name of what is built, with a path in it';
  SF_BUILD_CFG_DESCONOCIDA_FMT = 'Its option %s is not one this server knows how to judge';
  { [por que no se lee] }
  SF_BUILD_CFG_ILEGIBLE_FMT = 'It cannot be read (%s), so what it carries cannot be judged';
  { una compilacion aparte (el juez de un rename) que se quedo sin plazo esperando su turno [los segundos] }
  SF_BUILD_COLA_SIN_PLAZO_FMT =
    'another build had the compiler: it waited %d s for its turn, all that was left of what a client waits';

  // Lo que la fuente principal nombra con IN (el uses de un .dpr, el contains
  // de un .dpk): dcc lo abre como un $I. Nadie lo juzgaba: un uses X in
  // 'fuera.pas' compilaba (V14 de la 1.23, Lsp.BuildRunner.IncludeDirectivesDenied).
  // %s = la unidad, %s = la ruta como va escrita, %s = el .dpr o el .dpk
  SR_BUILD_IN_FUERA_FMT =
    '[BUILD-061 DENIED] I will not build this. %s in ''%s'', in %s, is a ' +
    'unit the build READS from OUTSIDE what a build here may read (the ' +
    'workspace and the IDE''s library). The compiler opens it with ' +
    'the server''s permissions, and what goes in comes back out (inside the ' +
    'binary, quoted in the errors). Point it at a file inside the ' +
    'workspace, or take it out of the project: delphi_config remove-unit ' +
    'takes the entry as the project lists it, even one that points outside.';

  SR_BUILD_IN_NO_VERIFICABLE_FMT =
    '[BUILD-062 DENIED] I will not build this. %s in ''%s'', in %s: which file ' +
    'the compiler opens cannot be told (a path relative to the current folder of ' +
    'another drive, or one not written whole after its "in": in pieces, or in ' +
    'an included file), and a path the build reads that cannot be checked is ' +
    'not approved. Write it in one piece, relative to the project''s folder, or complete.';

  // Lo que dcc compila (el <MainSource> o el Include de DelphiCompile) no es un .dpr ni un .dpk:
  // lo compila igual, y lo que nombra con IN no lo juzgaba nadie (H3 de la ronda de revisores de
  // la 1.35, medido: MainSource=MainTst.pas con un uses U in '<fuera>' compilaba y el error citaba
  // lo de fuera). %s = el elemento, %s = el documento, %s = el valor como lo lee el build
  SR_BUILD_MAINSOURCE_NO_PRINCIPAL_FMT =
    '[BUILD-084 DENIED] I will not build this. %s in %s gives the compiler ' +
    '%s to compile, which is not a .dpr or a .dpk: the compiler would ' +
    'compile it all the same, and what it pulls in could not be checked ' +
    'the way a .dpr''s is. Point it at the project''s .dpr or .dpk, as the ' +
    'IDE writes it.';

  SR_BUILD_OUTPUT_DENIED_FMT =
    '[BUILD-029 DENIED] I will not build this. The project puts its ' +
    'output in %s = %s, and this session cannot write there: %s. A build ' +
    'writes the binary, the .dcu files and the rest into the output ' +
    'folders of the project (and a Clean deletes there): they have to ' +
    'stay inside the workspace. delphi_config set-output places the ' +
    'binary and .dcu ones (DCC_ExeOutput, DCC_DcuOutput) inside; any ' +
    'other output property (BRCC_OutputDir, DCC_BplOutput, DCC_DcpOutput, ' +
    'DCC_HppOutput, DCC_ObjOutput, DCC_BpiOutput) is set in the project ' +
    'itself, by the operator in the IDE''s Project Options.';

  SR_BUILD_OUTPUT_UNDECLARED_FMT =
    '[BUILD-030 DENIED] I will not build this. The project does not ' +
    'declare %s for this platform and config (neither in the global ' +
    'group nor in the specific one), and without it the IDE puts that ' +
    'output outside the project. The build supplies the .dcu, .bpl, .dcp ' +
    'and .hpp folders itself when a project leaves them undeclared ' +
    '(outputSupplied); this one it does not: declare it inside the ' +
    'project (Project Options > Delphi Compiler > Output directories in ' +
    'the IDE), for example .\$(Platform)\$(Config).';

  SR_BUILD_OUTPUT_UNRESOLVED_FMT =
    '[BUILD-031 DENIED] I will not build this. I do not know where the ' +
    'output of %s = %s goes (a macro or an escape that this server does ' +
    'not resolve), and an output folder that cannot be checked is not ' +
    'approved. Write it as a path relative to the project, with ' +
    '$(Platform) and $(Config) if needed.';

  { Lo que el build LEE por lo que el proyecto escribe (el icono, el
    manifiesto, un search path, un .rc, un DeployFile, un keystore...): cada
    valor de cada propiedad y cada Include de cada item, por la puerta de
    leer con los lugares del build (Lsp.Puertas.LUGARES_DEL_BUILD: la jaula y la
    biblioteca, sin los lugares del IDE desde A9 de la 1.27;
    Lsp.BuildRunner.LecturasDelBuildDenegadas, 1.21.2). Se juzga la ruta,
    exista o no: decir "existe" de una de fuera
    seria un oraculo. Medido en la 1.20.1: un RcCompile y un Manifest_File
    de fuera acababan dentro del .res y del exe. %s = el elemento, %s = el
    fichero de proyecto que lo lleva, %s = el trozo como lo lee el build
    (expandido y desescapado), %s = como esta escrito, si es otro
    (SF_BUILD_LECTURA_ESCRITA_FMT): remove-searchpath toma la entrada ESCRITA
    (Qwen y Opus en Hermes, 1.22.1: un %2E%2E citado como .. no se encontraba). }
  SR_BUILD_LECTURA_FUERA_FMT =
    '[BUILD-050 DENIED] I will not build this. <%s> in %s names %s%s, a ' +
    'path the build READS, OUTSIDE what a build here may read (the ' +
    'workspace and the IDE''s library). The compiler and the ' +
    'resource compiler open it with the server''s permissions, and what ' +
    'goes in comes back out (inside the binary, quoted in the errors). ' +
    'Point it at something inside the workspace, or remove it: ' +
    'delphi_config set-property / remove-property for a property (a ' +
    'keystore, a manifest, an icon: the group of that platform and ' +
    'configuration), remove-unit / remove-searchpath for a unit or a search ' +
    'path, remove-deployfile for a file to ship, remove-jar for a .jar - they take the entry as the ' +
    'project lists it, even one that points outside.';

  SF_BUILD_LECTURA_ESCRITA_FMT = ' (written in the project as %s)';
  { ...y la carpeta del Library Search Path de ESTA maquina que acaba igual
    (EquivalentesEnLaBiblioteca; informes de Fable, 26-nov-2026: un proyecto de la
    13.1 en la 13.2). %s = las carpetas }
  SF_BUILD_EQUIVALENTE_FMT =
    ' The IDE''s library on THIS machine has a folder that ends the same: %s. ' +
    'If it is the same component, remove-searchpath the one above and ' +
    'add-searchpath that one.';
  { Un trozo con comodin (* o ?) de lo que lee el build: msbuild lo expande a
    ficheros que nadie nombro, y lo que lee el build se juzga fichero a
    fichero. Salia como BUILD-050 "OUTSIDE", fuera o no (I8 de la 1.21.2,
    cerrado en la 1.29). %s = el elemento, %s = el fichero de proyecto, %s =
    el trozo como lo lee el build, %s = como esta escrito, si es otro. }
  SR_BUILD_LECTURA_COMODIN_FMT =
    '[BUILD-071 DENIED] I will not build this. <%s> in %s names %s%s, with a ' +
    'wildcard (* or ?): msbuild would expand it into files nobody named, and ' +
    'what a build reads is judged file by file. Name each file: delphi_config ' +
    'add-unit, add-searchpath or add-deployfile take one at a time, and ' +
    'remove-unit / remove-searchpath / remove-deployfile take this entry as ' +
    'the project lists it.';

  SR_BUILD_LECTURA_NO_VERIFICABLE_FMT =
    '[BUILD-051 DENIED] I will not build this. <%s> in %s names %s, which ' +
    'this server cannot resolve to a path (an item list, a metadata ' +
    'reference, a macro it cannot expand, or a path relative to the current ' +
    'folder of another drive), and a path the build reads ' +
    'that cannot be checked is not approved. Write it as a plain path, with ' +
    '$(Platform), $(Config) or a macro of the IDE if needed.';

  { Un $(macro) dentro de un valor que el build LEE cuyo valor la puerta no
    sabe donde el build lo lee (Lsp.BuildRunner.LecturasDelBuildDenegadas
    sobre Lsp.Dproj.ValoresQueLeeElBuild; 1.22.0): una propiedad puesta bajo
    una Condition que no se sabe evaluar (Exists(), una funcion) o una GLOBAL
    del build (/p:). Lo demas se expande como lo tiene msbuild EN ESE PUNTO
    del documento (tres agujeros medidos el 22-oct-2026 expandian con otro
    valor: el ultimo del documento, el de la tabla cuando el proyecto la
    redefine, el definido despues del uso). %s = el elemento, %s = el fichero
    de proyecto, %s = el valor tal como esta escrito, %s = el macro. }
  SR_BUILD_LECTURA_MACRO_FMT =
    '[BUILD-056 DENIED] I will not build this. <%s> in %s names %s, and ' +
    'the macro $(%s) in it cannot be checked: the value that property has ' +
    'where the compiler reads this one is not known to this server, because ' +
    'the project sets it under a Condition this server cannot evaluate (an ' +
    'Exists(), a property function) or it is a property the build passes on ' +
    'its own command line. A macro inside a path the build reads is approved ' +
    'when its value is known there: $(Config) or $(Platform), a macro of the ' +
    'IDE or of msbuild, an environment variable, or a property the project ' +
    'defines in a group this build reads, with the value it has at that ' +
    'point (msbuild fixes a value where it defines it). Write the path ' +
    'without the macro, or define that property in a group this build ' +
    'reads (delphi_config set-property).';

  { El .rc de un RcCompile: cada fichero que nombra, por EL lector del .rc
    (Lsp.Styles.RcLecturasDenegadas, el de delphi_styles build). %s = el
    .rc, %s = el fichero de proyecto, %s = la negativa del lector. }
  SR_BUILD_RC_FMT =
    '[BUILD-052 DENIED] I will not build this. The resource script %s ' +
    '(RcCompile of %s) names a file the resource compiler would read and ' +
    'put inside the .res: %s';

  { el nombre o el tipo de un recurso de un RcItem que no es un nombre (W31 de la 1.35: msbuild
    lo copia tal cual en el .rc que genera, y con un salto nombraba un fichero de fuera que acabo
    en el exe, medido). [el campo (ResourceId, ResourceType), su valor, el fichero de proyecto] }
  SR_BUILD_RECURSO_NOMBRE_FMT =
    '[BUILD-087 DENIED] I will not build this. The %0:s of a resource item (RcItem) in %2:s is ' +
    '"%1:s", not a name: msbuild copies it as it is into the .rc it generates for the ' +
    'resources, where a space, a quote or a line break can name another file for the resource ' +
    'compiler to read and put in the exe. A resource name or type is letters, digits and _ ' +
    '(Resource_1, RCDATA), as the IDE writes it.';
  { ...y el fichero de un RcItem con comillas o un caracter de control: va entre comillas en esa
    misma linea. [el fichero como esta escrito, el fichero de proyecto] }
  SR_BUILD_RECURSO_FICHERO_FMT =
    '[BUILD-088 DENIED] I will not build this. The file that %2:s names in %1:s, "%0:s", has a ' +
    'quote or a control character: msbuild writes it between quotes into the .rc it generates, ' +
    'where they would end its line and start another.';

  { Un estilo de Custom_Styles que no tiene la forma que escribe el IDE (Lsp.Dproj.
    RutaDeEstiloPropio): la tarea de msbuild mete su fichero en el exe, y lo que no se sabe
    leer no se aprueba (revisor de confinamiento de la 1.35, medido el 19-dic-2026). }
  SR_BUILD_ESTILO_PROPIO_FMT =
    '[BUILD-089 DENIED] I will not build this. A style of Custom_Styles in %1:s, "%0:s", is not ' +
    'in the form the IDE writes (Name|VCLSTYLE|file, between quotes when the name has spaces): ' +
    'msbuild puts that file into the executable, and I cannot tell which file it is.';
  { Un elemento del proyecto con '_' delante: es un nombre privado de los targets del IDE, y por el un
    valor llega al build sin los juicios del nombre que escribe el IDE (Lsp.BuildRunner, Juzga). }
  SR_BUILD_NOMBRE_DE_LOS_TARGETS_FMT =
    '[BUILD-090 DENIED] I will not build this. %1:s defines <%0:s>, a name that starts with "_": ' +
    'the IDE''s build targets keep those for themselves (__Icon_MainIcon, __Manifest_File...), and ' +
    'through them a value reaches the build without the checks of the name the IDE writes. Use the ' +
    'name the IDE writes (Icon_MainIcon, Manifest_File...), or remove it.';
  { Una ruta que calculan los targets del IDE y que un Clean borra, escrita en el proyecto
    (Lsp.BuildRunner, SALIDAS_DE_LOS_TARGETS); y un OutputExt que no es un trozo de nombre }
  SR_BUILD_SALIDA_DE_LOS_TARGETS_FMT =
    '[BUILD-091 DENIED] I will not build this. %1:s defines <%0:s>, a path the IDE''s build targets ' +
    'compute themselves and that a Clean deletes (FinalOutput, DcpFilename, ProducedFileList and what ' +
    'composes them). Set the output folders instead (DCC_ExeOutput, DCC_DcpOutput...: delphi_config ' +
    'set-output), or remove it.';
  SR_BUILD_EXTENSION_DE_SALIDA_FMT =
    '[BUILD-092 DENIED] I will not build this. <OutputExt> in %1:s, "%0:s", is not a piece of a file ' +
    'name (letters, digits, ".", "_" and "-", without ".."): the targets add it to the output''s name, ' +
    'and a Clean deletes that name.';
  { Lo que el proyecto escribe y los targets del IDE EJECUTAN (Lsp.Dproj.OrdenDelBuildDenegada; W37 del
    cierre de la 1.35, medido el 19-dic con sondas inertes: <JavaCCommand> y <CustomToolCommand> en el
    .dproj corrian su texto con la cuenta del servicio). BUILD-093: un nombre que es el programa de una
    orden; BUILD-094: un valor que llega a una orden, con su porque (SF_BUILD_ORDEN_*); BUILD-095: sin
    leer los targets no se sabe que se ejecuta; BUILD-096: una orden de los targets que lleva una lista
    de items sin comillas (la javac del servicio Android: la carpeta de salida y el nombre del proyecto)
    y que puede correr en este build, por la Condition de su target. }
  SR_BUILD_PROGRAMA_DE_LOS_TARGETS_FMT =
    '[BUILD-093 DENIED] I will not build this. %1:s defines <%0:s>, and the IDE''s build targets take ' +
    'from it what runs on this machine - which program or compiler, a piece of its path, its free ' +
    'options, which of their steps run, or which GetIt packages they install: the project would choose ' +
    'it. %2:s';
  SR_BUILD_VALOR_EN_UNA_ORDEN_FMT =
    '[BUILD-094 DENIED] I will not build this. <%0:s> (%1:s) reaches a command line that the IDE''s ' +
    'build targets run (through cmd.exe, or the one a task composes for its program, the compiler''s), %2:s. ' +
    '%3:s';
  { Como se deshace lo que nombran BUILD-093/094, segun de donde viene lo culpable
    (Lsp.Dproj.OrdenDelBuildDenegada, ComoSeDeshace; como BUILD-050): una propiedad
    del .dproj, con delphi_config, que la alcanza en cualquier grupo (sin platform ni
    config, tambien donde ninguno llega); un item, un metadato, la salida de una
    tarea o lo de otro fichero de la cadena, que delphi_config no toca; lo que sale
    de la carpeta o el nombre del proyecto, renombrandolos. Decia remove-property
    para todo y en esos caminos no habia salida (revisor del diff de la 1.35,
    medido el 19-dic: CFG-139, CFG-133, CFG-131). }
  SF_BUILD_DESHAZ_QUITALA_FMT =
    'Remove it (delphi_config command=remove-property name=%s: with the platform= and config= of the ' +
    'group that sets it, or with neither for the base group and for any group no platform or config ' +
    'names), then build again.';
  SF_BUILD_DESHAZ_CAMBIALA_FMT =
    'Give it a value without that, or remove it (delphi_config command=set-property or remove-property ' +
    'name=%s: with the platform= and config= of the group that sets it, or with neither for the base ' +
    'group and for any group no platform or config names), then build again.';
  SF_BUILD_DESHAZ_A_MANO_FMT =
    '<%s> is %s in %s, which delphi_config does not change: change it in the IDE, or report it with ' +
    'delphi_report if the project should not carry it.';
  SF_BUILD_DESHAZ_ES_ITEM = 'an item';
  SF_BUILD_DESHAZ_ES_METADATO = 'the metadata of an item';
  SF_BUILD_DESHAZ_ES_DE_TAREA = 'given by the <Output> of a task';
  SF_BUILD_DESHAZ_EN_OTRO_FICHERO = 'set';
  SF_BUILD_DESHAZ_RESERVADA =
    'It comes from the project''s own folder or file name: rename them (delphi_config command=save-as, or ' +
    'delphi_move of the folder), then build again.';
  SF_BUILD_ORDEN_CARACTER_DE_CMD =
    'unquoted, with a character that cmd reads as part of the command (&, |, <, >, ^, a double quote or ' +
    'a percent sign) or a control character';
  SF_BUILD_ORDEN_ENTRE_COMILLAS =
    'between quotes, with a double quote, a percent sign or a control character, which cmd reads as ' +
    'part of the command';
  SF_BUILD_ORDEN_OPCION =
    'unquoted, with a piece that starts with "-" or "@", which the program reads as an option or as a ' +
    'file of options';
  SF_BUILD_ORDEN_COMA =
    'as one field of the comma-separated list PAClient takes to sign the app, with a comma, which moves ' +
    'the fields behind it (a value with a comma never works there: PAClient cuts it)';
  SF_BUILD_ORDEN_NO_JUZGABLE =
    'through a task''s output or a property function, which this server cannot check';
  SF_BUILD_ORDEN_PROGRAMA_DEL_PROYECTO =
    'as the program to run, which the folder or the name of the project would choose';
  SF_BUILD_ORDEN_CITADA =
    'between the quotes the task puts around it, with a double quote or a control character, which ends ' +
    'them';
  SF_BUILD_ORDEN_CRUDA =
    'as the task passes it, unquoted, with a blank, a double quote or a character that cmd reads as part ' +
    'of the command: the program would read the rest as another argument (an option, a file of options ' +
    'or another file to compile)';
  SF_BUILD_ORDEN_FUERA_DE_SU_LISTA_FMT =
    'as one of the values <%0:s> accepts (%1:s), and it is neither one of them nor a plain name, or this ' +
    'server cannot resolve it: the task would pass it as it is, as another argument (an option, a file of ' +
    'options or a file to compile)';
  SR_BUILD_TARGETS_ILEGIBLES_FMT =
    '[BUILD-095 DENIED] I will not build this. I could not read the build targets of the IDE in %s, so ' +
    'I cannot tell which command lines this build would run.';
  SR_BUILD_LISTA_SIN_COMILLAS_FMT =
    '[BUILD-096 DENIED] I will not build this for %1:s. The IDE''s build target %0:s can run in this ' +
    'build, and its command line carries the file list @(%2:s) without quotes: its names come from the ' +
    'folders of the build and the project''s name, cmd.exe reads them as part of the command, and this ' +
    'server cannot check them.%3:s';
  SF_BUILD_LISTA_LA_ENCIENDE_FMT =
    ' This project turns that target on with %s: remove it, or build for a platform where that target ' +
    'does not run.';
  SF_BUILD_NOMBRE_EN_FICHERO_FMT = '<%0:s> (%1:s)';
  { Lo que el proyecto escribe y los targets del IDE ESCRIBEN o BORRAN (Lsp.Dproj.OrdenDelBuildDenegada; W40
    del cierre de la 1.35, medido en la ronda 4: <Suffix>, <TargetExtension>, <ObjectLinkerFile>, los trozos
    de FinalOutput, <CmdsFileOutput> y <APPX_RootDir> escribian o borraban fuera de las raices, o en una de
    solo lectura). BUILD-097: una ruta entera, por la puerta de escribir; BUILD-098: un trozo de un nombre. }
  SR_BUILD_ESCRITURA_DE_LOS_TARGETS_FMT =
    '[BUILD-097 DENIED] I will not build this. <%0:s> (%1:s) names a place the IDE''s build targets write ' +
    'to or delete in this build (a Clean included): %2:s. Point it at a folder of your writable roots, ' +
    'written so that this server can resolve it.';
  SF_BUILD_ESCRITURA_NO_RESUELTA =
    'this server cannot tell which path that is (a property, an item list or a function it does not ' +
    'resolve)';
  SR_BUILD_TROZO_DE_NOMBRE_FMT =
    '[BUILD-098 DENIED] I will not build this. <%0:s> (%1:s) is a piece of a file name that the IDE''s ' +
    'build targets write or delete, and "%2:s" is not one: no folder separator, no "..", no ":" and no ' +
    'character Windows does not allow in a name.';
  { Un <Target> del proyecto que hace correr (DependsOnTargets, CallTarget, OnError) o reemplaza (su Name) uno
    de los targets del IDE (Lsp.Dproj.OrdenDelBuildDenegada; ronda 5 de la 1.35, MEDIDO: un Clean con un target
    propio que corria CleanReadFiles borro lo que listaba el .filelist.txt, fuera de las raices). Ninguno de los
    3.329 proyectos reales lo hace. }
  SR_BUILD_TARGET_DEL_IDE_FMT =
    '[BUILD-099 DENIED] I will not build this. <%0:s> (%1:s) names "%2:s", %3:s: a project''s own target may ' +
    'run before or after the build''s steps (BeforeTargets, AfterTargets) with what it does itself, but which ' +
    'of the IDE''s targets run is the build you asked for, not the project''s. Remove it.';
  SF_BUILD_TARGET_DEL_IDE = 'one of the IDE''s build targets';
  SF_BUILD_TARGET_NO_JUZGABLE = 'and this server cannot tell which target that is';

  { Un fichero del arbol del proyecto con OTRO nombre que esta sesion no
    puede leer (un enlace duro a uno de fuera): el compilador lo leeria por
    este. El juez es la puerta de leer (Lsp.Guard.EnlaceDuroIlegible). }
  SR_BUILD_ENLACE_DURO_FMT =
    '[BUILD-053 DENIED] I will not build this. %s, in the project''s ' +
    'folder, is another name (a hard link) of a file that is OUTSIDE what ' +
    'this server lets you read: the compiler would read it through this ' +
    'name. Replace it with a copy of something you can read.';

  SR_BUILD_FUENTE_ENLACE_FUERA_FMT =
    '[BUILD-063 DENIED] I will not build this. %s, in the project''s folder, ' +
    'is a LINK (a symlink or a junction) whose real target is OUTSIDE what ' +
    'a build here may read (the workspace and the IDE''s library): the ' +
    'compiler follows the link and would read ' +
    'that file. Replace it with a copy of something you can read.';

  SR_BUILD_PROGRAMA_EN_SU_CARPETA_FMT =
    '[BUILD-065 DENIED] I will not build this. %s, in the project''s folder, ' +
    'would run instead of the IDE''s own: its resource compiler looks for that ' +
    'program in the current folder first, and a build here only compiles, it ' +
    'never runs anything of the project. Nothing was built. Move the file out ' +
    'of that folder (a subfolder is fine) and build again.';

  SR_BUILD_CAMPO_DE_DESPLIEGUE_FMT =
    '[BUILD-066 DENIED] I will not build this. %s in %s is "%s", and a field of ' +
    'a deployment entry only takes letters, digits, spaces and the characters ' +
    'of a path: a comma, a semicolon, a quote or an msbuild escape would change ' +
    'what the transfer to the target sends, and in RemoteDir and RemoteName a ' +
    'macro other than $(PROJECTNAME) cannot be checked. Nothing was built. Fix ' +
    'that entry of the deployment manifest.';

  { un RemoteDir/RemoteName que deja el fichero fuera de la carpeta del proyecto
    en el destino (R1 de la 1.29) }
  SR_BUILD_CARPETA_REMOTA_FMT =
    '[BUILD-070 DENIED] I will not build this. %s in %s is "%s": on the target ' +
    'that file would land outside the folder of project %s, in the folder of ' +
    'another project or of the server. On %s a deployment entry goes into the ' +
    'project''s own folder (its RemoteDir starts with %s\ and has no ..). ' +
    'Nothing was built. Fix that entry of the deployment manifest.';

  { Un Deploy de Android que falla DENTRO de los targets de RAD Studio (todos
    sus errores los da un fichero de <instalacion>\bin, con los codigos de
    CODIGOS_DEL_AZAR_DE_ANDROID_EN_RED, Lsp.BuildRunner) en una unidad de red
    (K2, informe de fable del 2-dic: que lo diga la respuesta, no un volcado de
    MSBuild/Java). MEDIDO el 3-dic-2026: lo dispara OTRO Deploy de Android a la
    vez en el mismo recurso (19 de 20 mal; de uno en uno, 0 de 20), y repetir en
    seguida vuelve a fallar: tras parar el otro, el proyecto siguio fallando y
    volvio a salir a los 50-80 s (tres medidas: 57, 48-79 y 62 s). El consejo
    viejo ("repite la misma llamada") era el que fallaba. %s la carpeta del
    proyecto. }
  SN_BUILD_ANDROID_RED_FMT =
    '[BUILD-083] This Android Deploy failed inside RAD Studio''s own Android ' +
    'targets, and the project is on a network drive (%s). On a Samba/NAS share ' +
    '(where it was measured; on a Windows share it was not seen) RAD Studio''s ' +
    'Android chain breaks when ANOTHER Android Deploy runs on the same share at ' +
    'the same time - from another agent, server or machine: E0009 Cannot create ' +
    'file ...\res\..., E0018 Unable to delete directory, E2312 ' +
    'NoSuchFileException ...\assets, MSB4018 CopyFiles or ' +
    'WriteLinesToFileIfChanged, MSB3061 Unable to delete file (Could not find a ' +
    'part of the path). It is not your project. Repeating at once fails ' +
    'again: wait until no other Android Deploy is running on that share, then ' +
    'a minute or two more (measured: it came back 50 to 80 seconds after the ' +
    'other one stopped), and repeat the same call - or build the project from ' +
    'a local disk. If the error is a different one, this note does not apply.';

  SN_BUILD_LOCKED_OUTPUT =
    '[BUILD-032] F2039 "Could not create output file" is almost never a ' +
    'fault in your code: the binary this build wants to write is OPEN. ' +
    'It is usually the previous run still alive, the IDE with the ' +
    'project open, or an attached debugger. Wait for whatever is running ' +
    'to finish and repeat; if it was delphi_test that left it hanging, ' +
    'it has a timeout and gets killed on its own. I do NOT kill ' +
    'processes on this machine: someone may be working with the IDE on ' +
    'the other side. (I already retried several times for a few seconds ' +
    'before answering you: whatever holds it open is not a momentary ' +
    'thing.)';

  // PKG-002 (el zip que no se pudo colocar) retirado el 9-oct-2026: lo
  // coloca ColocaProducto (Lsp.Puertas), que dice la causa por la regla de
  // todas (MotivoDelSistema) o la negativa de la puerta

  // El otro lado de lo mismo: reintento y SALIO. Un build que de pronto tarda
  // cinco segundos de mas sin explicacion invita a pensar que algo va mal.
  SN_BUILD_LOCKED_RETRY =
    '[BUILD-033] The binary was in use (F2039) when I started - ' +
    'typically a delphi_test run still alive - so I repeated the build ' +
    'until it was free. The result is good; it just took longer.';

  // ---- delphi_config view: SDK y perfil por plataforma remota ----
  SN_CONFIG_REMOTE_NOTE =
    '[CFG-059] sdk/profile per remote platform and where they come from. ' +
    'sdkSource: project (the .dproj sets it) | project-not-installed (it names one that is not ' +
    'registered for the platform: a build refuses it, BUILD-020; set-sdk) | ide-default (the active ' +
    'SDK of the SDK Manager; set it with delphi_config command=set-sdk) ' +
    '| installed (no default: a build takes this one) ' +
    '| none (no SDK, or several and none chosen: for Linux64, delphi_paserver command=get-sdk ' +
    'and then set-sdk; Android, macOS and iOS SDKs come from the IDE''s SDK ' +
    'Manager). profileSource: project (the .dproj sets it, what msbuild ' +
    'reads) | ide-default (the ONE profile the IDE keeps for the platform, ' +
    'for all its projects - what its Project Manager shows and deploys ' +
    'with, and so does delphi_build target=Deploy without profile=) | none ' +
    '(no profile at all: profile= or command=set-profile). Android takes no ' +
    'profile: it deploys through delphi_adb.';

  SN_BUILD_DEVLINK_DONE_FMT =
    '[BUILD-034] The linker asked for a DEVELOPMENT name (libX.so) that ' +
    'the sysroot did not have, because the machine it was downloaded ' +
    'from does not have the -dev package; the library itself is there ' +
    '(libX.so.N). I completed it in the SDK with a copy -%s- and ' +
    'repeated the build. Nothing to install on the target.';
  SN_BUILD_DEVLINK_MISSING_FMT =
    '[BUILD-035] The linker cannot find %s and the sysroot has NO ' +
    'version of that library: the target machine is missing the whole ' +
    'package. Install the library there (with its -dev) and repeat ' +
    'delphi_paserver get-sdk; or remove that dependency from the project.';
  SN_BUILD_DEVLINK_DENIED_FMT =
    '[BUILD-047] The linker cannot find a development name that the ' +
    'sysroot COULD give - its libX.so.N is there -, but the server did not ' +
    'write it: %s. Nothing to install on the target: a library folder of ' +
    'the .sdk that is not inside a sysroot the IDE has registered is not ' +
    'the server''s to write (delphi_paserver reseat-sdk registers an SDK ' +
    'already on disk); the reason says why.';

  SR_PASERVER_IDE_OPEN =
    '[PAS-029 DENIED] The IDE (bds.exe) is OPEN on the server and ' +
    'paclient cannot save profiles meanwhile (it warns W0013 but exits ' +
    'with exit 0 and saves NOTHING). The profile has NOT been created. ' +
    'Retry when the operator closes the IDE, or ask them to create the ' +
    'profile from the IDE itself. I do NOT close the IDE: someone may be ' +
    'working with it.';

  SR_PASERVER_SDK_NOGROUP_FMT =
    '[PAS-030 DENIED] The target sysroot of "%s" does not match any ' +
    'distribution this RAD Studio knows. I tried the gcc trees (%s) and the library ' +
    'folders (%s) that its Linux64.defaultsdkpaths lists, and no variant delivered ' +
    'files. File a delphi_report (command=report) ' +
    'with your distro''s triplet (ls /usr/lib/gcc/).';
  { get-sdk trae lo que dice el <plataforma>.defaultsdkpaths de la instalacion
    (E1 de la 1.29: iba escrito en el servidor); sin el no sabe que traer. }
  SR_PASERVER_SDK_SIN_DEFAULTS_FMT =
    '[PAS-075 NOT_FOUND] This RAD Studio has no bin\%s.defaultsdkpaths: it is ' +
    'the IDE''s list of what an SDK brings from the target (its libraries and ' +
    'the startup objects of the linker), and without it get-sdk does not know ' +
    'what to pull. Nothing was pulled or written; install the platform''s ' +
    'support in the IDE.';

  SN_BUILD_QUEUED =
    '[BUILD-037] This build waited its turn: the server builds ONE AT A ' +
    'TIME because two simultaneous msbuild runs trample each other''s ' +
    '.dcu files, outputs and .deployproj. "queuedMs" is what you waited ' +
    'in the queue, not what the compiler took.';

  SN_BUILD_FIRST_ERROR =
    '[BUILD-038] Start with "firstError": one error can breed the others ' +
    '(an E2009 brings seven E2250 that look like a threading problem). ' +
    'Fix it and compile again before touching anything else.';
  { un Deploy con un trabajo de remote-run de ese proyecto VIVO en ese perfil (W16 de la 1.35,
    informe de campo: lo reescribia y el trabajo se quedaba sin output ni kill). [el trabajo,
    el perfil, el .dproj] }
  SR_BUILD_DEPLOY_CON_TRABAJO_VIVO_FMT =
    '[BUILD-086 DENIED] Job %0:s of this project is still running on profile %1:s, and a ' +
    'Deploy rewrites the folder it runs from. Stop it first (delphi_paserver command=kill ' +
    'profile=%1:s project=%2:s job=%0:s), then deploy. Nothing was built.';
  { un build que falla con el .dproj y su fuente principal de nombres distintos
    (Lsp.Dproj.ProyectoConOtroNombreQueSuFuente; dirigido de la 1.35 con Qwen4 por Hermes:
    E1026 de un .res y nada llevaba a la causa). [el .dproj, su fuente] }
  SN_BUILD_PROYECTO_OTRO_NOMBRE_FMT =
    '[BUILD-085] %s and its main source %s go by different names: msbuild names what it ' +
    'makes after the .dproj (its .res, the binary) and {$R *.res} in the main source asks ' +
    'for the .res of its own name (E1026 File not found). The IDE keeps both names the same: ' +
    'delphi_config save-as name=<new> renames a project whole, or give the .dproj back the ' +
    'name of its main source.';

  { dcc corto el principio de %d mensajes (la ruta y la linea) y msbuild no los
    clasifico: van como dcc los imprimio (C3 de la 1.29.2, medido el
    13-nov-2026: un E2065 que solo dejaba el F2063 del .dpr) }
  SN_BUILD_CUT_MESSAGES_FMT =
    '[BUILD-074] dcc cut the start of %d of its messages - the file name and ' +
    'the line number - and msbuild could not classify them, so they come in ' +
    'errors, warnings and hints as dcc printed them ("Error: E2065 ...", ' +
    '"Warning: W1036 ..."); an error comes before the F2063 or MSB6006 it ' +
    'caused. The file is ' +
    'the one whose path starts as the line does (an F2063 line names its ' +
    'unit); the line number is lost. A shorter path to the unit keeps them ' +
    'whole.';

  { %s: el fichero; %d: cuantos objetos no se comprobaron. Va delante de las
    notas DSGN-039/055, en el lint y tras una edicion: no son avisos (iban
    bajo "the app CRASHES" y contaban como avisos; revision de la 1.12.0) }
  SN_DESIGNER_LINT_NOTAS_FMT =
    '[DSGN-058] Not checked in %s: %d object(s) whose class is not in ' +
    'this server''s table or is ambiguous - not an error in itself, but ' +
    'nothing inside them was checked; everything else was:';

  { %0:s: el fichero; %1:d: cuantos; %2:s: '' en el lint, o
    SF_DESIGNER_LOOKUPS_DE_LA_EDICION tras una edicion (solo los que ella
    trae: V143 de la 1.23.1). Los StyleLookup de un form FMX que ningun
    estilo que el form ve define (V75 de la 1.23.1): ni el estilo por defecto
    de la plataforma (el juez de delphi_styles lint) ni un StyleBook (con uno,
    suyo, de otro form o de su ancestro, no se juzga: V123). No es un error:
    FMX dibuja el control con el estilo de su clase (asi lo pinta preview). Va
    como nota, en el lint, en designer set y tras una edicion, con lo que lo
    juzgaria entero. Un frame no: toma el StyleBook de la form que lo aloja
    (V151 de la 1.23.1) }
  { sin el estilo por defecto de la plataforma, los StyleLookup no se juzgan y
    el lint daba CLEAN (A21 de la 1.29): %d cuantos, %s el form, %s por que
    (un SF_ESTILO_DEFECTO_) }
  SN_DESIGNER_LOOKUPS_SIN_DEFECTO_FMT =
    '[DSGN-199] Not judged: %d StyleLookup value(s) of %s. Their judge is the ' +
    'platform''s default style, which says what FMX finds when no style of the ' +
    'form defines a name, and this server could not read it: %s. preview draws ' +
    'the form as FMX does.';

  SN_DESIGNER_LOOKUPS_SIN_ESTILO_FMT =
    '[DSGN-175] %0:s: %1:d StyleLookup value(s) that no style this form ' +
    'sees defines - not the platform''s default style, and the form takes no ' +
    'StyleBook (none of its own, no StyleBook = <another form>.<its StyleBook>, ' +
    'not inherited). FMX then draws the control with its class''s own style, ' +
    'as preview shows. If the project loads a style of its own, delphi_styles ' +
    'lint with path=<its styles folder>, or this lint with styles=<it>, checks ' +
    'them against it%2:s:';
  { lo que va en %2:s de DSGN-175 tras una edicion: la nota dice solo los que
    ella trae, y el lint los da todos (V143 de la 1.23.1) }
  SF_DESIGNER_LOOKUPS_DE_LA_EDICION =
    ' - only the ones this edit writes (delphi_designer lint lists all of ' +
    'the form''s)';
  { %0:s: el componente; %1:s: su StyleLookup; %2:d: su linea (una linea de
    la nota DSGN-175, sin etiqueta propia) }
  SF_DESIGNER_LOOKUP_SIN_ESTILO_FMT = '  %0:s: StyleLookup = ''%1:s'' (line %2:d)';
  { lint con styles=: la cabecera de los StyleLookup que ni esos estilos ni el de
    la plataforma definen, se tome o no un StyleBook (C3 de la 1.29). %0:s: el
    fichero; %1:d: cuantos. Sus lineas, SF_DESIGNER_LOOKUP_SIN_ESTILO_FMT }
  SN_DESIGNER_LOOKUPS_FUERA_DE_STYLES_FMT =
    '[DSGN-192] %0:s: %1:d StyleLookup value(s) that neither the styles given ' +
    '(styles=) nor the platform''s default style define. FMX draws such a ' +
    'control with its class''s own style, with no error:';
  { lint styles= que no da estilos que juzgar (Lsp.Styles.EstilosDeclarados).
    %0:s: la ruta; %1:s: por que (SF_DESIGNER_STYLES_*) }
  SR_DESIGNER_STYLES_NO_VALE_FMT =
    '[DSGN-193 INVALID_PARAM] styles=%0:s: %1:s. It takes a text .style, or ' +
    'a folder with them: the form''s StyleLookups are judged against their ' +
    'StyleNames and the platform''s default style.';
  SF_DESIGNER_STYLES_SIN_ESTILOS = 'there is no text .style in that folder';
  SF_DESIGNER_STYLES_NO_ES_ESTILO = 'it is not a text .style';
  SF_DESIGNER_STYLES_SIN_NOMBRES = 'none of its styles has a StyleName that this lint reads';
  SF_DESIGNER_STYLES_SOLO_FMX = 'StyleLookup is FMX''s, and this form is VCL';

  { insert items= (C4 de la 1.29): la forma de la lista (Lsp.DesignerEdit.EntradasDeInsert).
    %0:s: por que (SF_DESIGNER_ITEMS_*); %1:s: los campos de una entrada }
  SR_DESIGNER_ITEMS_FORMA_FMT =
    '[DSGN-195 INVALID_PARAM] items: %0:s. %1:s Nothing was written.';
  { ...lo que es la lista de cada comando (Lsp.DesignerEdit.EntradasDeItems). %s: los campos }
  SF_DESIGNER_ITEMS_DE_INSERT_FMT =
    'It is the list of the inserts to make in ONE write, each an object with %s as a ' +
    'single insert takes them (classname required).';
  { set items= (P2 de la 1.32.0) }
  SF_DESIGNER_ITEMS_DE_SET =
    'It is the list of the components to set in ONE write, each an object with ' +
    'component and either prop with value or props, as a single set takes them.';
  SR_DESIGNER_SET_ITEMS_Y_SUELTO =
    '[DSGN-219 INVALID_PARAM] set takes items OR component/prop/value/props/parent/' +
    'before/after/index/append, not both: put that set in the list too ("append" goes ' +
    'in each entry). Nothing was written.';
  { una entrada de set items= sin su forma. %0:d cual, %1:d de cuantas }
  SR_DESIGNER_SET_ITEMS_ENTRADA_FMT =
    '[DSGN-220 INVALID_PARAM] items: entry %0:d of %1:d needs component and either ' +
    'prop with value or props ("append", true or false, only with prop and value). A ' +
    'rename (prop Name) and a move (parent, before, after, index) go alone, as a set of ' +
    'their own. Nothing was written.';
  { la nota de un set items= escrito. %0:d cuantos, %1:s el form }
  SN_DESIGNER_SET_ITEMS_FMT =
    '[DSGN-221] Set %0:d component(s) in ONE write of %1:s, each judged as a single set ' +
    'judges it, on what the entry before it left - its properties as the IDE''s writer ' +
    'stores them and what it does to others (othersWritten) -; items lists them in order ' +
    '(an "append" entry shows only what it added: the collection keeps the items it had).';
  { ...y la de una tanda juzgada en UNA carga (F2 de la 1.35, PoneJuntos): da lo mismo que una
    detras de otra, porque ninguna toco mas que lo suyo. %0:d cuantos, %1:s el form }
  SN_DESIGNER_SET_ITEMS_JUNTAS_FMT =
    '[DSGN-255] Set %0:d component(s) in ONE write of %1:s, judged together in one load of the ' +
    'form: none of them changes anything but its own properties (nothing in others, nothing else ' +
    'in its block), so the result is the one of judging each on what the entry before it left; ' +
    'items lists them in order.';
  { ...y la de una que toca a otros, puesta entera sobre el form ya cargado (R5 de la 1.38):
    lo que movio va UNA vez, de la tanda. %0:d cuantos, %1:s el form }
  SN_DESIGNER_SET_ITEMS_EN_ORDEN_FMT =
    '[DSGN-277] Set %0:d component(s) in ONE write of %1:s, applied in this order on the form ' +
    'loaded once, as the IDE''s Object Inspector does. othersWritten is what the whole batch ' +
    'moved in other components; storedAs or alsoWritten in an entry is what the form says at ' +
    'the end, which a later entry may have changed. Nothing else to do.';
  { set prop=ClassName (C1 de la 1.35): el componente con otra clase. %0:s el componente,
    %1:s la clase nueva, %2:s la vieja, %3:s la unidad }
  SN_DESIGNER_CLASE_CAMBIADA_FMT =
    '[DSGN-257] %0:s is now a %1:s (it was a %2:s): its line in the form, its published ' +
    'field, the uses of %3:s and of what the new class''s selection editors ask for, as the ' +
    'IDE adds them when it saves the form (usesAdded), and its properties as the IDE''s ' +
    'writer stores them for the new class (alsoWritten, loadWritten).';
  { ...ya lo era. %0:s el componente, %1:s su clase }
  SN_DESIGNER_YA_ES_DE_CLASE_FMT =
    '[DSGN-259] %0:s is already a %1:s: nothing to change.';
  { ...lo que el lector del IDE no le carga con la clase nueva y si con la vieja. %0:s el
    componente, %1:s la clase nueva, %2:s lo que se perderia (SF_DESIGNER_CLASE_PIERDE_PROP_FMT) }
  SR_DESIGNER_CLASE_PIERDE_FMT =
    '[DSGN-256 INVALID_PARAM] %0:s cannot become a %1:s: loaded as one by the IDE''s own ' +
    'form reader, it would lose %2:s. Nothing was written: change those first, or choose a ' +
    'class that takes them.';
  { una propiedad perdida: %0:s la propiedad, %1:s lo que dijo el lector }
  SF_DESIGNER_CLASE_PIERDE_PROP_FMT = '%0:s (%1:s)';
  { ...control por control, no visual por no visual: su sitio en el form no es el mismo. %0:s el
    componente, %1:s su clase, %2:s la nueva, %3:s y %4:s lo que es cada una }
  SR_DESIGNER_CLASE_OTRO_TIPO_FMT =
    '[DSGN-260 INVALID_PARAM] %0:s is a %1:s, %3:s, and a %2:s is %4:s: a class change keeps ' +
    'its place in the form, so a control becomes another control and a non-visual component ' +
    'another non-visual one. Nothing was written.';
  SF_DESIGNER_ES_UN_CONTROL = 'a control';
  SF_DESIGNER_ES_NO_VISUAL = 'a non-visual component';
  SF_DESIGNER_NO_ES_DE_UN_FORM =
    'not a component a form holds that way (a form, a data module, a 3D object)';
  { ...y solo a lo largo de su LINEA de clases: una que desciende de la suya o una de sus
    antepasadas (David, 17-dic-2026: "mas seguro, mas claro y menos conflictivo"). Entre clases sin
    parentesco, el camino: insertar la nueva, pasarle los hijos con set parent= y borrar la vieja.
    %0:s el componente, %1:s su clase, %2:s la nueva }
  SR_DESIGNER_CLASE_OTRA_LINEA_FMT =
    '[DSGN-268 INVALID_PARAM] %0:s is a %1:s and cannot become a %2:s: a class change goes along ' +
    'its class line - to a class that descends from %1:s, or to one of its ancestors - and ' +
    'neither of these descends from the other. For another kind of component: insert the new ' +
    'one, move the children of %0:s into it with set parent=, and delete %0:s. Nothing was written.';
  { ...y la pedida con su unidad, de nombre corto igual al del objeto, cuando mas de una unidad
    instalada declara ese nombre: no se sabe si ya lo es (F24 de la auditoria externa de la 1.35:
    contestaba DSGN-259 "ya lo era"). %0:s el componente, %1:s su clase, %2:s la pedida }
  SR_DESIGNER_CLASE_DEL_OBJETO_AMBIGUA_FMT =
    '[DSGN-276 INVALID_PARAM] %0:s is a %1:s, and more than one installed unit declares a %1:s: ' +
    'the form does not say which one, so I cannot tell whether it is already a %2:s. Its field ' +
    'in the unit (its type and the uses) decides it. If it is, there is nothing to do; if not, ' +
    'they are different classes: insert the new one, move the children with set parent=, and ' +
    'delete %0:s. Nothing was written.';
  { ...el lector del IDE no carga el form con la clase nueva. %0:s el componente, %1:s la
    clase nueva, %2:s lo que dijo }
  SR_DESIGNER_CLASE_NO_CARGA_FMT =
    '[DSGN-262 INVALID_PARAM] The IDE''s own form reader could not load the form with %0:s ' +
    'as a %1:s: %2:s. Nothing was written.';
  { ...sus hijos, que la clase nueva no puede tener (su lector los carga fuera de el): se niega y
    se nombran. Con la linea de clases (DSGN-268) es la segunda barrera; se sacaban fuera, a su
    padre (16-dic-2026), y con la linea ya no hace falta (David, 17-dic-2026: "los hijos ni siquiera
    hay que moverlos"). %0:s el componente, %1:s la clase nueva, %2:s los hijos }
  SR_DESIGNER_CLASE_HIJOS_FUERA_FMT =
    '[DSGN-258 INVALID_PARAM] %0:s as a %1:s could not hold %2:s: the IDE''s own form reader ' +
    'loads them outside it. Move them out first with set parent=, or insert a new component, ' +
    'move them into it and delete %0:s. Nothing was written.';
  { ...un campo declarado de una forma que este cambio no reescribe sin riesgo. %0:s el campo,
    %1:s donde, %2:s la declaracion que tendria }
  SR_DESIGNER_CLASE_CAMPO_FMT =
    '[DSGN-264 INVALID_PARAM] The field %0:s (%1:s) is declared in a way this change cannot ' +
    'rewrite safely: give it a declaration of its own (%2:s) with delphi_edit and repeat. ' +
    'Nothing was written.';
  { ...y en una tanda, TODOS los que no se pueden (W15b de la 1.35, informe de campo: 47 en
    listas y la negativa nombraba uno). %0:s los campos, %1:s el .pas }
  SR_DESIGNER_CLASE_CAMPOS_FMT =
    '[DSGN-274 INVALID_PARAM] The fields %0:s of %1:s are declared in a way this change cannot ' +
    'rewrite safely (a type on a line of its own, for one): give each a declaration of its own ' +
    '(Name: TNewClass;) with delphi_edit and repeat. Nothing was written.';
  { items con ClassName y otras: las de ClassName van juntas, en una tanda suya }
  SR_DESIGNER_SET_ITEMS_CLASES =
    '[DSGN-265 INVALID_PARAM] items: entries with prop ClassName go in a batch of their own ' +
    '(every entry a ClassName, each component once), judged together as the IDE loads the ' +
    'form; set the other properties in another call. Nothing was written.';
  { la nota de una tanda de ClassName escrita. %0:d cuantos, %1:s el form }
  SN_DESIGNER_CLASES_TANDA_FMT =
    '[DSGN-266] Changed the class of %0:d components in ONE write of %1:s, judged together ' +
    'in one load of the form, as the IDE loads it when its text changes; items lists them in ' +
    'order.';
  { ClassName en props: va sola, como Name }
  SR_DESIGNER_PROPS_CLASE_FMT =
    '[DSGN-261 INVALID_PARAM] props, entry %d is ClassName: a class change changes the unit ' +
    'too, so it goes alone (set prop=ClassName, or an entry of its own in items). Nothing ' +
    'was written.';
  SF_DESIGNER_ITEMS_NO_LISTA = 'it is not a JSON list';
  { items junto a classname/component/parent/props: lo de fuera de la lista se perderia }
  SR_DESIGNER_ITEMS_Y_SUELTO =
    '[DSGN-198 INVALID_PARAM] insert takes items OR classname/component/parent/props, ' +
    'not both: put that insert in the list too. Nothing was written.';
  SF_DESIGNER_ITEMS_VACIA = 'the list is empty';
  SF_DESIGNER_ITEMS_NO_OBJETO_FMT = 'entry %d is not an object';
  SF_DESIGNER_ITEMS_CAMPO_FMT = 'entry %0:d has the field "%1:s"%2:s, which does not exist';
  SF_DESIGNER_ITEMS_NO_TEXTO_FMT = 'the field "%1:s" of entry %0:d is not a text';
  { una entrada de items negada: no se escribe ninguna. %0:d cual, %1:d de cuantas,
    %2:s su clase, %3:s su negativa (su resultado manda: MsgConCausa) }
  SR_DESIGNER_ITEMS_ENTRADA_FMT =
    '[DSGN-196 DENIED] items: entry %0:d of %1:d (%2:s) was refused, so nothing was ' +
    'written, not even the entries before it: %3:s';
  { ...y si fue el plazo del cliente (DSGN-185 en una entrada o en el juicio del form entero
    antes de escribirlas): no se escribe nada y repetido tarda igual - DSGN-185 decia
    "repite" -. %0:d entradas, %1:s el form, %2:d juzgadas a tiempo, %3:d segundos, %4:d
    cuantas caben por llamada (C7 de la 1.34, informe de campo: 8 entradas, 52-55 s cada vez) }
  SR_DESIGNER_LOTE_SIN_TIEMPO_FMT =
    '[DSGN-254 DENIED] This batch of %0:d entries on %1:s ran out of the time a ' +
    'client waits for an answer (%2:d judged in %3:d s), so nothing was written: an ' +
    'edit that lands after the client gave up gets repeated, and lands twice. ' +
    'Repeated whole, it takes as long: send the entries in calls of at most %4:d.';
  { ...y si ni una cabe: la salida de DSGN-185 (revisores del cierre de la 1.34) }
  SF_DESIGNER_LOTE_UNA_YA_TARDA =
    ' One entry alone takes most of that time: something in the form waits when ' +
    'it loads (a connection with nothing to open, usually): change that with ' +
    'delphi_edit.';
  { ...o por que cada entrada pidio su carga. %0:s el motivo (los tres de abajo) }
  SF_DESIGNER_LOTE_DE_UNA_EN_UNA_FMT =
    ' Each entry took a load of its own because %0:s: put that in another call, and the rest ' +
    'can go together in one load.';
  { ...o lo pidio el form, y no una entrada que se pueda quitar: lo que dijo el juez (InsertaJuntos). La de
    arriba prometia "goes in ONE load, however many they are", y sin esa entrada otra causa los volvio a
    mandar de uno en uno sin decirlo (informe de campo, 26-dic-2026). %0:s lo que dijo }
  SF_DESIGNER_LOTE_POR_EL_FORM_FMT =
    ' Each entry took a load of its own because of the form, not of your list: %0:s';
  SF_DESIGNER_TANDA_NO_ES_DEL_FORM_FMT =
    '%0:s is the root, or comes from an ancestor or from a frame';
  SF_DESIGNER_TANDA_DOS_VECES =
    'the same property of one component is set twice';
  { [componente.Prop] }
  SF_DESIGNER_TANDA_DEVUELTA_FMT =
    '%0:s does not keep the value asked for (something else in the form decides it, its Align usually)';
  SF_DESIGNER_TANDA_ALIGN_FMT =
    '%0:s changes an Align, and a VCL form writes with each one the bounds that the one before left';
  SF_DESIGNER_TANDA_MEZCLA_FMT =
    '%0:s is a text or a block and other entries move components';
  { la de una tanda de insert. [componente] }
  SF_DESIGNER_TANDA_PIEZA_APARTE_FMT =
    '%0:s is not visual, or a frame, or its parent comes from an ancestor';
  { una nota que ya salio ENTERA antes en la misma respuesta (Lsp.DesignerEdit.NotasUnaVez). %0:s
    su codigo }
  SF_NOTA_COMO_ARRIBA_FMT = '[%0:s] as above, in this answer.';
  { la nota de un insert items= escrito. %0:d cuantos, %1:s el form, %2:s su unidad }
  SN_DESIGNER_ITEMS_FMT =
    '[DSGN-197] Inserted %0:d components in ONE write of %1:s and %2:s, each as a single ' +
    'insert puts it - its properties as the IDE''s writer stores them, its place among ' +
    'its siblings, its field and its units -; items lists them in order. Change one ' +
    'with command=set, see them with command=preview.';
  { lint styles= con .style que no se leen (la puerta, o el parser del IDE no los
    leeria por lineas como el lector: DSGN-160); sus nombres no cuentan. %s: cuales }
  SN_DESIGNER_STYLES_SIN_LEER_FMT =
    '[DSGN-194] Not read, so their styles do not count: %s.';

  { %0:s: el fichero; %1:d: cuantos; %2:s: '' en el lint, o
    SF_DESIGNER_LOOKUPS_DE_LA_EDICION tras una edicion. Un valor que es una ruta
    que el renderizador no lee: set y delphi_edit lo escribian, el lint decia CLEAN
    y solo preview lo negaba (DSGN-115), a esta form y a las de su carpeta. El form
    es valido y compila: una nota, no una negativa. El valor no se ensena }
  SN_DESIGNER_LITERAL_QUE_PREVIEW_NIEGA_FMT =
    '[DSGN-183] %0:s: %1:d string value(s) that name a path the renderer may not ' +
    'read: outside your read locations, or under Windows or Program Files. The form ' +
    'is valid and compiles, but delphi_designer preview refuses it while they are ' +
    'there (DSGN-115), and any other form of this folder that takes a class from one ' +
    'of its forms (an ancestor or a frame). Files a form needs to be drawn go in its ' +
    'folder or below it%2:s:';
  { %0:s: la propiedad; %1:d: su linea (una linea de la nota DSGN-183) }
  SF_DESIGNER_LITERAL_QUE_PREVIEW_NIEGA_FMT = '  %0:s (line %1:d)';

  { %0:s: el fichero; %1:d: cuantos; %2:s: '' en el lint, o
    SF_DESIGNER_LOOKUPS_DE_LA_EDICION tras una edicion (solo los que ella
    trae). Un color de menos de 8 cifras en un .fmx: delphi_edit lo escribia y
    el lint decia CLEAN (V154 de la 1.23.1, medido); como lo carga, el
    escritor del IDE (Lsp.FormRender.ColoresSinAlfaDeForm). Una nota, como
    DSGN-175: el form carga }
  SN_DESIGNER_COLORES_SIN_ALFA_FMT =
    '[DSGN-176] %0:s: %1:d color(s) written with fewer than 8 hex digits%2:s. ' +
    SF_COLOR_SIN_ALFA + ' Write all 8 digits, AARRGGBB (xFF for an opaque ' +
    'color); after each, what the IDE''s own writer stores for it:';
  { %0:s: el componente; %1:s: la propiedad; %2:s: el valor; %3:d: su linea;
    %4:s: como lo guarda el escritor del IDE, o SF_COLOR_NO_GUARDADO }
  SF_DESIGNER_COLOR_SIN_ALFA_FMT = '  %0:s.%1:s = %2:s (line %3:d) - the IDE stores %4:s';
  SF_COLOR_NO_GUARDADO = 'nothing (the class''s own value)';

  { lint (b) sin el lector: la tabla no encontro nada, pero hay lineas que
    la clase guarda por codigo o un frame en linea, y el lector del IDE no se
    pudo preguntar (sin renderizador, el tiempo...) - o SI se le pregunto y lo
    que salto no se puede cargar a este fichero (la raiz que no ve, una
    excepcion del codigo de un componente, las partes de una clase del
    proyecto; 1.20.2). El primer %s, por que se le preguntaba
    (Lsp.JuicioDeForms.PorQueAlLector: las lineas, el frame o las dos; con un frame y
    ninguna linea decia '0 line(s) hold a property'); el segundo, por que no
    contesto. Va como nota: el lint no dice CLEAN de lo que no sabe (DSGN-061
    de la 1.20). }
  SN_DESIGNER_LINT_SIN_LECTOR_FMT =
    '[DSGN-154] Not confirmed: %s, and either it could not be asked or what it ' +
    'skipped cannot be pinned on this file: %s';

  SN_LINT_UNKNOWN_CLASS_FMT =
    '[DSGN-039] "%s" is not in this server''s %s table (it comes from a ' +
    'third-party package, or it does not exist). That is not an error in ' +
    'itself, but I have NOT checked any property of that object or of ' +
    'anything inside it.';

  { Dos unidades declaran una clase persistente con el mismo nombre y otras
    propiedades publicadas (con las tablas leidas de las rutas de biblioteca,
    los forms de demo se llaman TForm1...): el form no dice de cual es, y no
    se juzga (revision de la 1.12.0). }
  SN_LINT_CLASE_AMBIGUA_FMT =
    '[DSGN-055] "%s" is declared by more than one unit of this server''s %s ' +
    'table, with different published properties (%s): the form does not say ' +
    'which one it is, so I have NOT checked any property of that object or ' +
    'of anything inside it.';
  SR_DESIGNER_CLASE_AMBIGUA_FMT =
    '[DSGN-056 NOT_FOUND] "%s" is declared by more than one unit of the %s ' +
    'table, with different published properties (%s): which one a form means ' +
    'depends on the uses of its unit, so this table does not answer for it by ' +
    'its name alone. Give it with its unit in front, as Pascal writes it ' +
    '(<unit>.%0:s, one of those units).';

  SP_DESIGNER_UNIT =
    'check-binding, optional: .pas with the form''s class. Default: ' +
    'same-name .pas';

  SR_DESIGNER_NO_FORM_FMT =
    '[DSGN-022 NOT_FOUND] The form file %s does not exist.' + SF_RUTA_NO_EXISTE_SALIDA;

  SR_DESIGNER_NO_UNIT_FMT =
    '[DSGN-023 NOT_FOUND] I cannot find the form''s unit (%s). If it has a ' +
    'different name, pass it in "unit".';

  { layout component=X (informes de Fable, 26-nov-2026): lo que queda y como se
    midio. %s = X }
  SN_DESIGNER_LAYOUT_COMPONENTE_FMT =
    '[DSGN-204] Only %s and what it holds: its boxes, and the findings that name ' +
    'one of them. Where each box lands is measured on the whole form.';

  SN_DESIGNER_LAYOUT_OK =
    '[DSGN-024] The geometry CHECKS OUT: nothing has zero size, nothing ' +
    'sticks out of its container, nothing overlaps and every aligned ' +
    'control has room left. That is what cannot be seen from here: a ' +
    'form can bind perfectly and still be a pile of controls stacked on ' +
    'top of each other.';

  SN_DESIGNER_LAYOUT_BAD =
    '[DSGN-025] NOTE: this LOADS but does not look the way you think. ' +
    'None of what follows is reported by the compiler or the linker: a ' +
    'zero-size control is there and cannot be seen, one that sticks out ' +
    'of its container shows up clipped, and when two overlap the top one ' +
    'hides the one below. Fix it before calling the form done.';

  { con el renderizador, lo juzgado sale de lo que la VCL resolvio, no del texto
    (R8 del revisor del paisaje de la 1.27) }
  SN_DESIGNER_LAYOUT_HOW =
    '[DSGN-026] How I measure it: with boxesFrom=renderer, from the VCL itself - ' +
    'the renderer loads the form, "boxes" holds the rectangle where the VCL ' +
    'placed each control, in form coordinates, and the client size of the form ' +
    'and what I judge (a side at zero, sticking out of its container, an aligned ' +
    'band with no room, two controls covering each other) are measured on those ' +
    'rectangles, inline frames and inherited controls included; the coordinates ' +
    'in a warning are relative to the container it names. The Align that ' +
    'names a warning (two alClient, a band with no room) is the one the .dfm ' +
    'writes, or the class''s default when it writes none (TStatusBar=alBottom, ' +
    'TToolBar=alTop...). A hidden control (Visible = False) is in "boxes" with ' +
    'visible false, and neither it nor what is inside it is judged - preview ' +
    'draws it, as the VCL designer shows hidden controls (the running ' +
    'application does not); I do not ' +
    'judge the children of a container that places them itself (a TGridPanel, ' +
    'a TFlowPanel), I do not treat a TBevel/TShape/TImage or an alCustom control ' +
    'as covering anything, and a TScrollBox may have larger content on purpose. ' +
    'Without the renderer (boxesFrom=text, with the reason) I work it out from ' +
    'the text, close to TWinControl.AlignControls - each aligned control takes ' +
    'its band from the space that is left, in .dfm order; alClient does NOT ' +
    'shrink it, so two alClient controls cover each other 100%; a container''s ' +
    'usable area is its Width/Height -, and that is approximate. A box''s line ' +
    'is where its object is written; with file, in that file (an inline ' +
    'frame''s or an ancestor''s), not in this form. Anchors (which govern ' +
    'RESIZING) is not what I measure.';

  { delphi_completion con mas candidatos de los que contesta (Hermes, punto 9
    de la 1.18.2): cuantos casan y como acotarlos. }
  SN_COMPLETION_RECORTE_PREFIJO_FMT =
    '[LSP-041] %d candidates start with "%s"; the first %d are shown, in ' +
    'the engine''s order. Type more of the name (or move the cursor after ' +
    'more of it) to narrow them.';
  SN_COMPLETION_RECORTE_FMT =
    '[LSP-042] %d candidates; the first %d are shown, in the engine''s ' +
    'order. Put the cursor after the first letters of the name you want, ' +
    'and only those that start with them come back.';

  { Un trigger que el motor no anuncia (su initialize): no cambia nada, y se
    leia como un fallo (Hermes, dos veces; 1.21.1). }
  SN_COMPLETION_TRIGGER_NO_ES_FMT =
    '[LSP-047] trigger "%s" is not one of the characters this engine ' +
    'completes on (%s), so it changes nothing: the answer is the one ' +
    'without it. To narrow by a name being typed, put the cursor right ' +
    'after its first letters: the prefix under the cursor filters ' +
    '("prefix").';

  { Con prefijo y ninguno que empiece por el, items=[] sin decir por que
    (Luna, 20-oct-2026: un turno perdido; su trigger="." sin punto cerca). }
  SN_COMPLETION_NINGUNO_FMT =
    '[LSP-049] None of the %d candidates the engine offers here starts ' +
    'with "%s", the identifier under the cursor: the name may be misspelt, ' +
    'or the cursor sits after a different token than you think. Put it ' +
    'right after the first letters of what you want, or on whitespace for ' +
    'the whole scope.';

  SN_COMPLETION_SNAPPED_FMT =
    '[LSP-027] I moved the position from column %d to column %d: you ' +
    'asked for member completion (trigger ".") but the column fell on ' +
    'the identifier, not AFTER the dot. "after Foo." is the column of ' +
    'the dot + 1; on the name, the LSP returns the whole global scope. ' +
    'These are the members of the type.';

  SR_DESIGNER_LAYOUT_FMX_FMT =
    '[DSGN-027 DENIED] layout of an FMX form - a .fmx, or a .dfm whose unit carries ' +
    'the FMX CLASSGROUP - asks the form renderer where each control ends up, and it ' +
    'could not say: %s';

  { lo juzga el mismo juez que un form VCL, con sus exenciones y las coordenadas de
    un aviso relativas al padre (A2 del revisor del paisaje de la 1.27) }
  SN_DESIGNER_LAYOUT_FMX_HOW =
    '[DSGN-179] How I measure it: FMX laid the form out and the renderer said where ' +
    'each control ended up, in form coordinates ("boxes"), and I judge those ' +
    'rectangles by the rules of a VCL form: the coordinates in a warning are ' +
    'relative to the container it names, a hidden control is not judged (nor ' +
    'what is inside it, which FMX does not draw either), nor are ' +
    'the children of a container that places them itself (a TTabControl, a ' +
    'TGridPanelLayout, a TFlowLayout), and a scroll box may have larger content on ' +
    'purpose. "overlapping" does not take clean away: in FMX one control over another ' +
    'is how a form is composed, so read it as a list to check against preview. A ' +
    'box''s line is where its object is written; with file, in that file (an inline ' +
    'frame''s or an ancestor''s), not in this form.';

  SN_DESIGNER_LEJANO_NO_ENTRO_FMT =
    '[DSGN-181] Drawn without %s, from another folder of the project: with it the ' +
    'renderer failed. Preview that file on its own to see why.';
  { ...y sin los forms de su carpeta, que van a demanda (D4 de la 1.35): le falto una clase,
    con ellos fallo. %s la extension (.dfm, .fmx) }
  SN_DESIGNER_HERMANOS_NO_ENTRARON_FMT =
    '[DSGN-269] Drawn without the other %s forms of its own folder: it lacked a class they ' +
    'might give, and with them the renderer failed. Preview them on their own to see why.';

  SN_DESIGNER_LAYOUT_DEL_TEXTO_FMT =
    '[DSGN-182] These boxes are worked out from the text, not measured: %s';

  SN_DESIGNER_LAYOUT_A_MEDIAS_FMT =
    '[DSGN-180] Measured without %s: the renderer could not load them, so what they ' +
    'would hold or move is not here.';

  SN_DESIGNER_LAYOUT_TRUNC =
    '[DSGN-040] NOTE: the .dfm looks TRUNCATED (there are more open ' +
    'objects than "end" lines closing them). What I tell you about the ' +
    'geometry may be incomplete: check that the file ends with the ' +
    'form''s "end".';

  SN_DESIGNER_LAYOUT_ESTIMATED =
    '[DSGN-028] NOTE: the form has no ClientWidth/ClientHeight, only ' +
    'Width/Height (the size of the WINDOW). I subtracted a nominal frame ' +
    'at 96 dpi to estimate the usable area; near the right or bottom ' +
    'edge the real clipping may vary by a few pixels depending on the ' +
    'BorderStyle.';

  SR_DESIGNER_BINDING_NOT_FORM =
    '[DSGN-029 INVALID_PARAM] check-binding compares a FORM with its class, so ' +
    '"path" must be the .dfm/.fmx. The unit goes in "unit" (and if it ' +
    'has the same name as the form, you do not need to pass it).';

  SR_DESIGNER_BINDING_UNIT_EXT =
    '[DSGN-030 INVALID_PARAM] "unit" must be a .pas. This tool reads the form''s ' +
    'class, not just any text file.';

  SR_DESIGNER_BINDING_NO_ROOT =
    '[DSGN-031 DENIED] This file does not start with a designer object ' +
    '("object <Name>: <TClass>"), so it is not a form I can compare.';

  SN_DESIGNER_BINDING_NOCLASS_FMT =
    '[DSGN-032] NOTE: the form file says this form is of class %s, but that ' +
    'class is NOT declared in %s. Either the form file points to another ' +
    'unit, or the class was renamed in only one place. I compare nothing ' +
    'else until that matches: it would mean making up the result.';

  SN_DESIGNER_BINDING_PARTIAL_FMT =
    '[DSGN-033] PARTIAL: the inheritance goes outside this unit (%s), so ' +
    'I cannot see the inherited components and methods from here. ' +
    'Anything I called EXTRA or MISSING would be false, so I do not list ' +
    'it; if you get clean:true, read it as "I found nothing wrong in what I ' +
    'CAN see". To check the inherited part, run check-binding on the ' +
    'parent form too.';
  { ...y cuando no se sabe si la cadena acaba en la instalacion porque la tabla del
    disenador aun no esta (decia DSGN-033 de un TFrame mientras se generaba: F1 de la 1.35).
    %0:s la cadena, %1:s por que no esta la tabla }
  SN_DESIGNER_BINDING_SIN_TABLA_FMT =
    '[DSGN-267] PARTIAL for now: where this unit''s inheritance stops (%0:s) is not ' +
    'known yet, because the designer table is not ready (%1:s): its last class may be ' +
    'the installation''s or a base of yours in another unit. Until then nothing is listed ' +
    'as EXTRA or MISSING; run check-binding again in a moment.';

  SN_DESIGNER_BINDING_OK =
    '[DSGN-034] Form and class MATCH: a published field of its class per object, every ' +
    'event''s method exists, no extra field (the compiler does not check this).';
  { ...y, detras de la nota de un form que cuadra, las unidades que el IDE anadira al
    guardarlo (unitsTheIdeAdds, W12 de la 1.35): con clean=true se perdian (dirigido de la
    1.35 con Qwen4 por Hermes). [cuantas] }
  SN_DESIGNER_BINDING_IDE_ANADE_FMT =
    ' [DSGN-273] The IDE will also add %d unit(s) to the interface uses when it saves the ' +
    'form (unitsTheIdeAdds): it compiles either way; adding them now keeps the saved file ' +
    'as the IDE leaves it.';

  { Cuadra en lo que se ve, con la herencia fuera de la unidad (partialNote): DSGN-034 decia
    "MATCH ... no extra field" junto al DSGN-033 que dice que eso no se mira (medido al
    contrastar A02 de la auditoria externa de la 1.35). }
  SN_DESIGNER_BINDING_OK_PARCIAL =
    '[DSGN-275] Nothing wrong in what this unit lets me check: each event''s method exists ' +
    'and nothing it declares is out of place. Extra or missing fields of the inherited part ' +
    'are NOT checked (partialNote says why and how).';

  // ...el form carga, pero alguno sin campo: lo crea TReader por su clase y el codigo no
  // lo nombra (C6 de la 1.34: la de arriba decia "un campo por objeto" y no lo era)
  SN_DESIGNER_BINDING_OK_CARGA_SIN_CAMPO_FMT =
    '[DSGN-250] Form and class match as the form loads: every event''s ' +
    'method exists, no extra field. %d object(s) have no published field ' +
    '(componentsLoadedWithoutField): they load, but the code cannot name ' +
    'them.';

  SN_DESIGNER_BINDING_BAD =
    '[DSGN-035] NOTE: the form file and the class do NOT match. This compiles ' +
    'anyway and fails when the form is CREATED, at run time, with a ' +
    'message that does not point here: an event whose method does not exist ' +
    'or is not published makes the form fail to load, a component whose ' +
    'class no published field names loads only if that class is registered, ' +
    'a published field with no object ends up nil, one of another class holds an object ' +
    'it is not, and an FMX control whose ' +
    'styled presentation unit is missing shows a warning instead of itself; ' +
    'a unit in unitsTheIdeRedeclares compiles today and stops compiling ' +
    '(E2004) the first time the IDE saves the form. ' +
    'Fix what the lists say before calling anything done.';

  SN_DESIGNER_SET_NOTE =
    '[DSGN-036] It is a SET: in the .dfm/.fmx it is written in square ' +
    'brackets, comma-separated, [goEditing, goTabs], and empty is [].';

  SR_PACKAGE_NEED_DIR =
    '[PKG-001 INVALID_PARAM] delphi_package needs "dir" (the folder to ' +
    'compress).';

  SR_PACKAGE_OUTFILE_ZIP_FMT =
    '[PKG-003 INVALID_PARAM] outfile must end in .zip (%s): the package ' +
    'is a zip, and an existing .zip there is replaced. Nothing was ' +
    'written.';

  SR_PACKAGE_RAIZ_SIN_OUTFILE_FMT =
    '[PKG-004 INVALID_PARAM] "dir" is the root of a drive (%s) and no ' +
    '"outfile" was given: the default zip goes NEXT to the folder, and a ' +
    'drive has nothing next to it. Pass "outfile" (a .zip inside your ' +
    'roots). Nothing was written.';

  SP_FETCH_MAXBYTES =
    'NOTE: maxbytes 1..1048576 (1 MB) FORCES inline base64 chunks - wrong ' +
    'for a large file. Large download: OMIT it; above 1 MB, at offset=0, ' +
    'the answer carries the download LINK, no chunk (over HTTP; at offset>0, ' +
    'up to 1 MB inline). Else maxbytes only ' +
    'sets the inline chunk size (max 8388608; omitted: 8388608 over stdio, ' +
    '1048576 over HTTP).';

  SR_STYLES_VALUE_GRAMMAR_FMT =
    '[STYLE-019 INVALID_PARAM] "%s" is not a value a .style can hold: the ' +
    'IDE''s form parser does not read it as one value. A style file is a ' +
    'text DFM: a number (12, -3.5), a color as the file writes it ' +
    '(xFF2A2A2A), an identifier (claRed, True, TAlignLayout.Top), text in ' +
    'single quotes (''OK''), a set ([a, b]), or a list, a binary block or a ' +
    'collection closed on the line as a form writes them (a list without ' +
    'commas: (''a'' ''b'')). If I write it as is, the file can no longer be ' +
    'read and you would only find out at command=build.';

  SR_STYLES_RENAME_EMPTY =
    '[STYLE-020 INVALID_PARAM] Empty StyleName. A style with no name cannot be ' +
    'found by anyone.';

  SR_STYLES_RENAME_DUP_FMT =
    '[STYLE-021 DENIED] That file already has a style named "%s". Two ' +
    'styles with the same StyleName is exactly what lint catches, and ' +
    'from then on delete/get work on the first one they find. Choose ' +
    'another name.';

  SN_STYLES_RENAMED_FMT =
    '[STYLE-022] RENAMED the style "%s" to "%s" in %s. NOTE: the ' +
    'StyleLookup entries in your .fmx files that pointed to the old name ' +
    'no longer find anything; run command=lint to see which ones.';

  { Renombrar una PARTE de un style (child=): la busca por su nombre el control que usa el style
    (FindStyleResource), no un StyleLookup (informe de campo de fable, 19-dic-2026) }
  SN_STYLES_PART_RENAMED_FMT =
    '[STYLE-083] RENAMED the part "%0:s" of the style "%1:s" to "%2:s" in %3:s; the style keeps its ' +
    'name. NOTE: the control that uses the style finds its parts by that name (FindStyleResource: ' +
    'background, text...), and so does code that looks one up: under "%0:s" they no longer find it.';
  SR_STYLES_PART_RENAME_DUP_FMT =
    '[STYLE-084 DENIED] In the style "%s" there is already a part named "%s" beside that one: child= ' +
    'finds a part by its path and would always take the first of the two. Choose another name (the same ' +
    'name ELSEWHERE in the style is accepted, with a note). Nothing was written.';

  SN_CONFIG_PLAT_ALREADY_FMT =
    '[CFG-060] The platform %s was ALREADY disabled: I did not touch ' +
    'anything (not even a backup, which would be of an identical file). ' +
    'add-platform re-enables it.';

  SR_CONFIG_PLAT_LAST_FMT =
    '[CFG-061 DENIED] %s is the LAST enabled platform of the project, ' +
    'and a project with none cannot be compiled from the IDE. First ' +
    'enable another one with add-platform, then remove this one.';

  SR_CONFIG_OUTPUT_INVALID =
    '[CFG-062 INVALID_PARAM] That is not valid as an output folder. It must be ' +
    'a simple RELATIVE name, like Compiled or bin\out: no drive or ' +
    'absolute path, no ".." and no special characters (spaces are ' +
    'allowed). output=default restores the layout delphi_create writes.';

  SN_CONFIG_DPR_ONLY =
    '[CFG-063] This is the main source (.dpr or .dpk) and there is no ' +
    '.dproj next to it, so I ' +
    'can only tell you its UNITS. The framework (VCL/FMX), the ' +
    'platforms, the configurations, the search paths and the deployment ' +
    'live in the .dproj: I do not know them, and I do not make them up. ' +
    'add-unit and remove-unit do work here; the other commands need a ' +
    '.dproj.';

  { Un .groupproj en delphi_config: view contestaba como si fuera un proyecto
    vacio, y una orden de escritura lo habria tocado como un .dproj
    (26-sep-2026). }
  SN_CONFIG_GROUP_VIEW_FMT =
    '[CFG-064] This is a project GROUP (.groupproj), not a project: it ' +
    'has no platforms or configurations of its own. It lists %d ' +
    'projects; %d are not where it says (fix-references looks for them). ' +
    'To configure one, pass ITS .dproj in "project"; add-project and ' +
    'remove-project change the list.';
  SR_CONFIG_GROUP_FMT =
    '[CFG-065 INVALID_PARAM] %s is a project GROUP, not a project, and ' +
    '"%s" is not valid on a group: view, add-project, remove-project and ' +
    'fix-references are; for anything else, pass the project''s .dproj. I ' +
    'did not touch anything.';
  { Un grupo que no se deja leer es un fallo de ESTE lado (Error: -> INTERNAL),
    no una llamada mal hecha. }
  SR_CONFIG_GROUP_READ_FMT =
    '[CFG-066 INTERNAL] Could not read the group %s: %s';
  SR_CONFIG_NOT_PROJECT_FMT =
    '[CFG-067 INVALID_PARAM] %s is not a project: delphi_config reads ' +
    'and changes a .dproj (or its .dpr/.dpk), and view also lists a ' +
    'group (.groupproj).';
  { Grupos de proyectos en delphi_config (1.6.0): add-project y
    remove-project escriben lo que "Add existing project" del IDE. }
  SN_GRUPO_ANADIDO_FMT =
    '[GROUP-001] ADDED %s to the group %s (Include="%s"), like the IDE''s ' +
    '"Add existing project": its <Projects>, its targets %s, :Clean and ' +
    ':Make, and its name in Build, Clean and Make.';
  SN_GRUPO_YA_ESTABA_FMT =
    '[GROUP-002] %s was ALREADY in the group %s: I did not touch ' +
    'anything.';
  SR_GRUPO_TARGET_DUP_FMT =
    '[GROUP-003 DENIED] There is already a target "%s" in the ' +
    'group %s, from ANOTHER project: the IDE names targets after the ' +
    'project and two cannot have the same name. I did not touch anything.';
  SR_GRUPO_SIN_DPROJ_FMT =
    '[GROUP-004 NOT_FOUND] %s does not exist: a project is added to a ' +
    'group by its .dproj (or its .dpr/.dpk, with the .dproj next to it).';
  { Con LO QUE FALTA en cada sitio: el texto nombraba una comprobacion que
    solo era la de uno de los tres (novena revision). }
  SR_GRUPO_FORMA_FMT =
    '[GROUP-005 DENIED] %s does not have the shape of an IDE ' +
    'group (%s): I do not touch it.';
  SF_GRUPO_SIN_SITIO_PROYECTO =
    'neither a <Projects> item nor a </PropertyGroup> to add the project after';
  SF_GRUPO_SIN_FINAL =
    'no <Import nor </Project> to write its build targets before';
  { detras de CFG-094, al anadir un proyecto a un grupo que no esta: como nace uno }
  SF_GRUPO_COMO_NACE =
    ' If it is a NEW group, delphi_create kind=project-group creates it; then add-project adds each project to it.';
  SN_GRUPO_NO_ESTABA_FMT =
    '[GROUP-006] %s is not in the group %s: I did not touch anything.';
  SN_GRUPO_QUITADO_FMT =
    '[GROUP-007] REMOVED %s from the group %s: its <Projects>, its %d ' +
    'targets, its name in Build, Clean and Make and in the ' +
    'DependsOnTargets of the ones that depended on it, and its path in ' +
    'the <Dependencies> of the others (%d). The project is still on disk.';
  SN_GRUPO_SIN_AGREGADO_FMT =
    '  [GROUP-008] NOTE: the group has no %s aggregate in the IDE''s ' +
    'shape (<Target Name="X"><CallTarget Targets="..."/>): I did not add ' +
    'it there.';
  { Los de "la llamada estaba mal" empiezan por error: y no por RECHAZADO:
    el prefijo decide el code (INVALID_PARAM frente a DENIED, que es la
    politica) - MCPServer.ToolsManager. }
  SR_GRUPO_NECESITA_PATH =
    '[GROUP-009 INVALID_PARAM] add-project and remove-project need ' +
    '"path": the project''s .dproj (or its .dpr/.dpk).';
  SR_GRUPO_SOLO_GRUPO_FMT =
    '[GROUP-010 INVALID_PARAM] %s is a GROUP (.groupproj) command and %s ' +
    'is a project: pass the .groupproj in "project" and the project in ' +
    '"path".';
  { fix-references (1.6.0). }
  SN_ARREGLA_FMT =
    '[CFG-068] fix-references of %s: %d re-pointed, %d that do not ' +
    'appear in the workspace and %d with several candidates (I do not ' +
    'guess).';
  SN_ARREGLA_VARIOS_FMT =
    '  [CFG-069] with SEVERAL candidates of the same name (you decide: ' +
    'delphi_config remove-unit/add-unit, or remove-project/add-project ' +
    'in a group): %s';
  SN_ARREGLA_FALLIDAS_FMT =
    '  [CFG-070] found but NOT re-pointed (what the project said): %s';
  SF_ARREGLA_DPR_APARTE = 'the .dpr is not in the folder of its .dproj; not touched, write the new path by hand';
  SN_ARREGLA_RUTAS_FMT =
    '  [CFG-071] search paths that do not exist (there is no name to ' +
    'look for: remove-searchpath and add-searchpath): %s';
  // MOVE-005 (lo que la mudanza re-apunto) y MOVE-006 (lo que no pudo) se
  // retiraron en la 1.23 (V19): un move, una copia o un borrado como un
  // operador no re-apuntan nada, lo dicen (MOVE-023, FILE-046)
  { La NOTA INFORMATIVA de V19 (Lsp.Mudanzas.ReferenciasQueCruzan): lo
    que cruza el borde de lo movido o copiado, o apunta a lo borrado. }
  SN_REFERENCIAS_CRUZAN_FMT =
    '  [MOVE-023] NOTE, nothing was re-pointed (an operator does not): ' +
    'these files hold paths that cross the border of what you moved or ' +
    'copied, and now lead somewhere else - from inside it to what stayed ' +
    'outside, or from outside to where it used to be: %s. Fix what needs ' +
    'it: delphi_config command=fix-references for the units a project ' +
    'lists, remove-unit and add-unit with the path when there are copies, ' +
    'or edit the path or the directive.';
  SN_REFERENCIAS_A_LO_BORRADO_FMT =
    '  [FILE-046] NOTE, these files still point at what you deleted, so ' +
    'their build will miss it: %s. Take it out where it is listed ' +
    '(delphi_config remove-unit or remove-searchpath) or bring it back ' +
    'from the trash with delphi_move.';
  { ...y lo que no pudo leer para mirarlo, con su motivo: callarlo era decir
    "ninguno lo lista" de un .dpr que otro proceso tiene abierto (E131 de la
    novena revision; V19 lo habia vuelto a callar, 25-oct-2026). }
  SN_REFERENCIAS_ILEGIBLES_FMT =
    '  [MOVE-024] NOTE, I could not read these files to look at what they ' +
    'point to, so the note may miss them: %s. Look at them once they can be ' +
    'read (another process may have them open).';
  SF_CRUZA_FICHERO_FMT = '%s (%s)';
  SF_CRUZA_CUENTA_FMT = '%d %s';
  SF_CRUZA_UNITS = 'unit(s) it lists';
  SF_CRUZA_RUTAS = 'path(s)';
  SF_CRUZA_DIRECTIVAS = '{$I}/{$R}/{$L} directive(s)';
  SF_CRUZA_GRUPOS = 'group entry(ies)';
  SN_REUBICA_SALTADAS_FMT =
    '  [MOVE-007] NOTE, I did not look inside these folders, which are ' +
    'named like an IDE output (Win32, Debug...) but contain sources: %s. ' +
    'If something there pointed to what was moved, check it with ' +
    'delphi_config command=fix-references.';
  { Lo que el build lee por una propiedad ($(X)) o escrito absoluto y ya no
    llega a donde llegaba (1.22.2): lo de fuera que leia lo movido, o lo
    movido que lee por una propiedad relativa lo que se quedo (la cabecera
    decia "still reads where what moved used to be", falso en ese sentido, y
    el item "led to X, which is now X": 25-oct-2026); con la propiedad que
    hay que cambiar cuando llega por una (1.23). }
  SN_REUBICA_NO_LLEGA_FMT =
    '  [MOVE-021] NOTE, the build reads these through a property or an ' +
    'absolute path, and they no longer lead where they did: %s. Point each ' +
    'at the right place: delphi_config set-property for the property it ' +
    'names, or remove-searchpath and add-searchpath for a search path.';
  SF_REUBICA_NO_LLEGA_ITEM_FMT = '%s: %s = %s led to %s, which is now %s';
  SF_REUBICA_NO_LLEGA_QUIETO_FMT = '%s: %s = %s led to %s, which did not move';
  SF_REUBICA_NO_LLEGA_PROPIEDAD_FMT =
    ' (it comes through $(%s): that is the property to point at the new place)';

  SR_CONFIG_NO_DPROJ_FMT =
    '[CFG-072 NOT_FOUND] %s is the .dpr (the source), and the project''s ' +
    'configuration (framework, platforms, search paths, output) lives in ' +
    'the .dproj. There is no %s next to it. If the project has no ' +
    '.dproj, this server cannot configure it: create one with ' +
    'delphi_create or open it once in the IDE. (add-unit and remove-unit ' +
    'do work on the .dpr.)';

  SR_CREATE_BADNAME_FMT =
    '[CREATE-007 INVALID_PARAM] "%s" is not a valid Pascal identifier. A unit ' +
    'name is an ASCII letter, _ or any non-ASCII character, then also ' +
    'digits, with dots between segments if you want a namespace ' +
    '(MyApp.Data.Customers).';

  SR_CREATE_RESERVED_FMT =
    '[CREATE-008 INVALID_PARAM] "%s" is a Delphi reserved word, so "%s" cannot ' +
    'be named that: as soon as it enters the uses of the .dpr the ' +
    'compiler gives E2029, followed by 15 cascading errors that do not ' +
    'point here. Give it a prefix (UBegin; MyApp.Begin is not valid ' +
    'either: the segment must be clean).';

  SR_CREATE_RTLNAME_FMT =
    '[CREATE-009 DENIED] "%s" is the name of a unit the compiler finds in ' +
    'the library of this server''s Delphi (the RTL, the VCL, FMX or an ' +
    'installed component). A file with that name next to the project ' +
    'HIJACKS the real one, and the errors that come afterwards point ' +
    'anywhere but here. Give it a prefix of your own (U%s) or a namespace ' +
    'of YOUR OWN (MyApp.%s): what is not valid is hanging it from one of ' +
    'the library''s (System., Vcl., FMX., Data...).';

  SR_CREATE_RTLNS_FMT =
    '[CREATE-010 DENIED] "%s" hangs from "%s", a namespace of the library ' +
    'of this server''s Delphi (directly, or through a unit scope name such ' +
    'as System). Creating a unit of yours there hijacks the compiler''s ' +
    'one exactly like using the bare name: as soon as it exists, theirs ' +
    'can no longer be found, and the error you see is that something as ' +
    'basic as Exception has disappeared. Use a namespace of your own ' +
    '(not MyApp.%s, but MyCompany.MyApp.Whatever).';

  { V33 de la 1.23 (David, 25-oct-2026: nota, no negativa): un nombre corto
    que dcc tambien encuentra por un ambito de unidad: los de SU proyecto, o
    sin proyecto los de un VCL nuevo (V106 de la 1.23.1) }
  SN_CREATE_NOMBRE_TAPADO_FMT =
    '[CREATE-037] "%s" is also %s through %s: code that writes "uses %s" ' +
    'meaning the library''s unit gets this one instead. Code that names it ' +
    'in full (%s), as the IDE writes it, is not affected.';
  { El ancestro de un form o frame que se crea (V76 de la 1.24) }
  SR_CREATE_ANCESTRO_NO_ESTA_FMT =
    '[CREATE-038 NOT_FOUND] %s is not the class of a form or frame that %s lists as ' +
    'the IDE does (its {Form1} comment, the class named T + that), with its file where ' +
    'it says and readable. Nothing created. delphi_config view section=units lists them.';
  SR_CREATE_ANCESTRO_OTRA_RAIZ_FMT =
    '[CREATE-039 INVALID_PARAM] %s cannot be the ancestor of a kind=%s: a form inherits ' +
    'from a form and a frame from a frame. Nothing created.';
  SF_CREATE_AMBITOS_DEL_PROYECTO_FMT = 'the unit scope names of %s';
  SF_CREATE_AMBITOS_DE_UN_VCL_NUEVO = 'the unit scope names of a VCL project the IDE creates';

  SR_CREATE_PROJECT_KIND =
    '[CREATE-011 INVALID_PARAM] I can only make six kinds of project, and a group of them ' +
    '(kind=project-group): ' +
    'kind=project-console, kind=project-vcl, kind=project-fmx, ' +
    'kind=project-library (a DLL, .dpr + .dproj), ' +
    'kind=project-package (a runtime package, .dpk + .dproj) and ' +
    'kind=project-test (a DUnitX runner with its first fixture, for ' +
    'delphi_test). (Then there are form-vcl, form-fmx, frame-vcl, ' +
    'frame-fmx and datamodule, which go INSIDE a project that already ' +
    'exists, and unit and include, which can also go on their own.)';
  SR_CREATE_FORM_NEED_PROJECT =
    '[CREATE-036 INVALID_PARAM] A form, a frame or a data module needs ' +
    '"project" (the .dpr, .dproj or .dpk it goes in): it is registered in ' +
    'it as it is created, as the IDE does. Nothing was written.';

  { Un proyecto de test nace verde y con el camino escrito: como se anaden
    fixtures y como se corre. Hermes tuvo que recibir el esqueleto por nota
    (22-sep-2026); desde el 24-sep lo escribe la tool. }
  SN_CREATE_TEST_NOTE_FMT =
    '[CREATE-012] It is a DUnitX runner (it comes with RAD Studio, ' +
    'nothing to install) with the fixture T%0:s in %1:s.pas and one test ' +
    'that passes. Run it with delphi_test command=run project=<this ' +
    '.dproj> (it needs AllowTests=1 in the workspace; discover ' +
    'recognizes it without that). Each new fixture: kind=unit with a ' +
    '[TestFixture] class; the runner finds it by RTTI, so ' +
    'TDUnitX.RegisterTestFixture in its initialization (what the IDE ' +
    'writes) is optional. The units you test come in through the uses of the ' +
    '.dpr (delphi_config add-unit) or through add-searchpath to their ' +
    'folder. It exits with ExitCode 1 if any test fails.';

  { Un paquete propio se TRABAJA, no se instala (David, 2026-09-23): se
    compila a BPL+DCP en su carpeta, sus units entran por la clausula
    contains, y el IDE ni lo registra ni lo carga. }
  SN_CREATE_PACKAGE_NOTE =
    '[CREATE-013] It is a RUNTIME package with no units yet: kind=unit ' +
    '(or delphi_config add-unit) writes the first one, in the contains ' +
    'clause. delphi_build compiles it to <name>.bpl + <name>.dcp in ' +
    'Win64\Debug of this folder; it is not installed or registered in ' +
    'the IDE (this server does not do that). For another project to use ' +
    'it, add its output folder to the search path (delphi_config ' +
    'add-searchpath) or link its units directly.';

  SR_CREATE_NEED_DIR =
    '[CREATE-014 INVALID_PARAM] "dir" is missing: the folder where the project ' +
    'is created. It must be inside the workspace; delphi_workspace tells ' +
    'you which one it is.';

  SR_CREATE_CLASH_FMT =
    '[CREATE-015 DENIED] There is already a %s there (in %s) and the ' +
    'scaffolder never overwrites. I created NOTHING: %s still does not ' +
    'exist. A new project wants its own folder; set "dir" to a subfolder.';

  SN_CREATE_CONSOLE_FORM =
    '[CREATE-016] NOTE: that project is a CONSOLE one (it uses neither ' +
    'Vcl.Forms nor FMX.Forms), so the form goes in and compiles but ' +
    'nobody will ever see it: there is no Application to create it and ' +
    'no message loop to show it. If you really want to turn it into an ' +
    'application with a window, the .dpr has to change (the framework''s ' +
    'uses, Application.Initialize/CreateForm/Run) and the {$APPTYPE ' +
    'CONSOLE} has to go.';

  SR_CREATE_FRAMEWORK_FMT =
    '[CREATE-017 INVALID_PARAM] You ask for a %s but %s is a %s project. Mixing ' +
    'them compiles badly and late: the form would go with its ' +
    'Application.CreateForm into a .dpr that uses the other framework. ' +
    'Use the right kind, or create the form in a project of its type.';

  SR_CREATE_CONTENT_NOUNIT =
    '[CREATE-018 INVALID_PARAM] The "content" you send does not start with ' +
    '"unit <name>;", so it is not a Pascal unit. Send the COMPLETE ' +
    'source (unit / interface / implementation / end.) or send no ' +
    'content and you get the empty skeleton.';

  SR_CREATE_CONTENT_NAME_FMT =
    '[CREATE-019 INVALID_PARAM] The source says "unit %s" but the file would be ' +
    'named %s.pas. Delphi requires them to match. Fix one of the two.';

  { (Hermes completo de la 1.38) un modelo que escapa dos veces manda los saltos
    como texto: "looks cut off" no era verdad, y lo repitio tres veces. Sin
    barras en el aviso: dentro de otro JSON se leen dobladas }
  SR_CREATE_CONTENT_SALTOS_ESCRITOS =
    '[CREATE-042 INVALID_PARAM] The "content" arrived as ONE line: its line ' +
    'breaks came escaped twice, as a backslash and an n written in the text. ' +
    'Send the same content with real line breaks (escaped once in the JSON ' +
    'of the call). Nothing was written.';

  SR_CREATE_CONTENT_NOEND =
    '[CREATE-020 INVALID_PARAM] The "content" does not end with "end." - it ' +
    'looks cut off. Send the whole unit; if it is long, use ' +
    'delphi_upload in chunks and then delphi_config command=add-unit to ' +
    'register it.';

  SR_CHANGESET_VIRT_MISSING_FMT =
    '[CHSET-001 NOT_FOUND] %s does not exist, and no earlier operation ' +
    'of this same batch creates it. If a later one is going to create ' +
    'it, reorder the operations: they are applied in the order you stack ' +
    'them.';

  { (V201 de la 1.25) la foto de un lote guarda bytes: un enlace deshecho volvia
    como un fichero con el contenido de su destino, diciendo "byte for byte" }
  SR_CHANGESET_ES_UN_ENLACE_FMT =
    '[CHSET-036 DENIED] %s is a link. A changeset undoes its work from the ' +
    'bytes of each file, which cannot put a link back: delete or move it ' +
    'with delphi_delete or delphi_move, which handle the link itself and ' +
    'leave its target alone.';

  SR_CHANGESET_VIRT_EXISTS_FMT =
    '[CHSET-002 DENIED] %s already exists (create never overwrites). If ' +
    'what you want is to redo it entirely, first stack kind=delete of ' +
    'that same file and then the create: the batch counts what you ' +
    'stack, not only what is on disk.';

  SR_CHANGESET_VIRT_DEST_FMT =
    '[CHSET-003 DENIED] The destination %s already exists (or an earlier ' +
    'operation of this batch creates it). Choose another name or delete ' +
    'that one first.';

  SR_CHANGESET_PADRE_FICHERO_FMT =
    '[CHSET-027 INVALID_PARAM] %s cannot be created: %s is a FILE, not a ' +
    'folder. Choose another path.';

  SR_CHANGESET_UNSTAGE_N_FMT =
    '[CHSET-004 INVALID_PARAM] n=%d is not valid; there are %d stacked ' +
    'operations. Use the number command=preview gives you, or n=0 to ' +
    'remove the last one.';

  SN_CHANGESET_UNSTAGED_FMT =
    '[CHSET-005] Removed operation %d (%s %s). %d still stacked. Nothing ' +
    'was touched on disk: the batch is still alive.';

  SN_CHANGESET_PREVIEW_VIRTUAL =
    '[CHSET-006] That file does not exist yet: an earlier operation of ' +
    'this same batch creates it, so the anchor cannot be checked until ' +
    'the commit. If it fails, the commit undoes the whole batch as ' +
    'always.';

  SR_UPLOAD_OFFSET_INSIDE_FMT =
    '[UPLOAD-001 INVALID_PARAM] offset %d falls INSIDE the file (it has %d ' +
    'bytes), and writing there would wipe out everything after it, with ' +
    'no recoverable copy. To continue a chunked upload, the offset is ' +
    'the current END: use offset=%d. To replace the whole file, offset=0 ' +
    '(that one does leave a copy).';

  { El motivo de verdad (16-oct-2026, David): decia que el servidor no lee
    binarios, y desde la 1.1.2 el disenador los lee al vuelo y to-text los
    convierte; lo que sigue siendo cierto es que se editan en TEXTO. }
  SR_UPLOAD_BINARY_DESIGNER =
    '[UPLOAD-002 DENIED] That is a BINARY .dfm/.fmx (TPF0 signature or ' +
    '$FF resource wrapper): upload writes designers as TEXT, the shape ' +
    'delphi_edit and delphi_designer insert/set/delete edit. Convert it ' +
    'first (delphi_designer command=to-text works on a binary already in ' +
    'the workspace), or upload the text form (it starts with "object ' +
    '<Name>: <TClass>").';

  SR_UPLOAD_BAD_SHA_FMT =
    '[UPLOAD-003 INVALID_PARAM] "%s" does not have the shape of a sha256 ' +
    '(it is 64 hexadecimal digits). I uploaded nothing.';

  SR_UPLOAD_NO_CHUNK_FMT =
    '[UPLOAD-004 INVALID_PARAM] You do not send "chunkbase64", so there is ' +
    'nothing to upload, and there is already a file of %d bytes there. A ' +
    'half-made call does NOT empty it. If you want to replace it, send ' +
    'its content in base64; if you want to delete it, delphi_delete.';

  SR_UPLOAD_NO_CHUNK_NEW =
    '[UPLOAD-005 INVALID_PARAM] "chunkbase64" is missing: the content in ' +
    'base64. For a text file, empty or with content, delphi_create / ' +
    'delphi_edit are the better tool; delphi_upload is for binaries and ' +
    'for chunks.';

  // Lsp.Base64: los rechazos del decodificador, con el nombre del parametro.
  SR_B64_ALPHABET_FMT =
    '[UPLOAD-006 INVALID_PARAM] %s contains characters that are not ' +
    'base64. I wrote nothing.';

  SR_B64_LEN_FMT =
    '[UPLOAD-007 INVALID_PARAM] %s has %d usable characters and base64 comes in ' +
    'groups of 4: characters are missing or extra, almost always from ' +
    'transcribing a long chunk. I wrote nothing. Send shorter chunks, or ' +
    'pass chunksha256 with each one so the failure shows in the chunk ' +
    'and not at the end.';

  SR_B64_INVALID_FMT =
    '[UPLOAD-008 INVALID_PARAM] %s is not valid base64 (%s)';

  SR_UPLOAD_CHUNK_SHA_MISMATCH_FMT =
    '[UPLOAD-009 INVALID_PARAM] The sha256 of THIS chunk does not match ' +
    '(its bytes hash to %s, your chunksha256 says %s; %d bytes decoded). ' +
    'I wrote nothing: the ' +
    'file is as it was. Resend the same chunk with the same offset.';

  { El sha256 final de una subida a TROZOS: lo ya escrito no casa. Lo que
    habia antes con ese nombre lo aparto el trozo de offset=0 (UPLOAD-010,
    "backup"): se dice como volver a el (Hermes, test completo de la 1.22.0:
    "el fichero que existia deja de existir bajo su nombre"). }
  SR_UPLOAD_SHA_MISMATCH_FMT =
    '[UPLOAD-011 INVALID_PARAM] The sha256 does NOT match the file ' +
    'assembled so far (sha256 is that file, not this chunk: a chunk''s own ' +
    'bytes go in chunksha256): the file and your sha256 disagree, so I do NOT leave it published ' +
    'under its name: it is in the recoverable trash, %s. Resend from ' +
    'offset=0. If a file was there before this upload, its first chunk ' +
    'kept a copy and named it in "backup" (delphi_list includetrash=true ' +
    'lists them): delphi_move that copy to its name to put it back.';

  { Continuar una subida que ya no es la de quien llama, o sobre un fichero que cambio desde su ultimo
    trozo: mezclaba dos contenidos y la cuarentena de la una se llevaba el fichero verificado de la
    otra (F06 de la auditoria externa de la 1.35, GPT Astra 6.3). [el fichero, el porque, el offset] }
  SR_UPLOAD_CONTINUACION_AJENA_FMT =
    '[UPLOAD-016 DENIED] %0:s is not what your previous chunk left: %1:s. Resuming at offset %2:d ' +
    'would mix two contents, so nothing was written. Upload it again from offset=0 (that replaces ' +
    'it, keeping a copy of what is there now).';
  SF_UPLOAD_LA_EMPEZO_OTRO =
    'whoever last started it from offset=0 is not you (another agent, or your own client in an ' +
    'earlier session that is gone)';
  SF_UPLOAD_CAMBIO_DESDE_TU_TROZO =
    'it changed on disk after your previous chunk';
  { El fichero ENTERO en una sola llamada (offset=0 con su sha256): se
    comprueba antes de escribir y no se escribe nada (Hermes, test completo
    de la 1.22.0; David: verificar antes). %s = el sha de lo que trae la
    llamada, %s = el que mando el agente, %d = los bytes: decia "received /
    expected", que se leia al reves (dirigido de Opus de la 1.22.1). }
  SR_UPLOAD_SHA_ENTERO_MISMATCH_FMT =
    '[UPLOAD-015 INVALID_PARAM] The sha256 does NOT match what this call ' +
    'carries (its bytes hash to %s, your sha256 says %s; %d bytes decoded): ' +
    'sha256 is the ' +
    'file as it stands after this call, and with offset=0 that is this ' +
    'chunk alone. I wrote nothing: the file is as it was. If more chunks ' +
    'follow, send sha256 on the last one (chunksha256 checks a chunk''s ' +
    'own bytes); if this is the whole file, resend it.';
  { el motivo de UPLOAD-012 cuando la subida mala es de un temporal: alli no
    hay papelera (A de la 1.19.2) }
  SF_UPLOAD_SIN_PAPELERA =
    'a temporary folder has no trash';

  { Coletilla de UPLOAD-011 / UPLOAD-012 cuando el sha256 que mando el agente
    es el del TROZO de esta llamada: el servidor lo sabe (tiene sus bytes) y
    lo dice, en vez de "el fichero y tu suma no casan" a secas (dirigido de
    Opus de la 1.22.1: el fichero estaba bien y la suma era la del trozo). }
  SF_UPLOAD_SHA_ES_DEL_TROZO =
    ' The sha256 you sent is the sum of THIS chunk alone: ' +
    'sha256 is the file from offset 0 through this chunk, and a chunk''s own ' +
    'sum goes in chunksha256.';

  { ...y cuando no se pudo apartar (la puerta niega su papelera, no se deja
    copiar o quitar, o es de un temporal, que no tiene papelera): decia "lo
    aparte en" con la ruta de siempre, y seguia con su nombre (2t de la
    1.18.x; desde la A de la 1.19.2 se aparta a la papelera) }
  SR_UPLOAD_SHA_MISMATCH_SIN_CUARENTENA_FMT =
    '[UPLOAD-012 INVALID_PARAM] The sha256 does NOT match: what was ' +
    'assembled and your sha256 disagree, and I could NOT set it aside (%s). ' +
    'It is still under its name %s and may be WRONG: do not use it. ' +
    'Resend from offset=0.';

  { Decia "una por dia, la de esta manana" y backup es la copia SELLADA de
    lo que habia justo antes (sexta revision; el texto se quedo atras,
    septima). }
  SN_UPLOAD_REPLACED_FMT =
    '[UPLOAD-010] NOTE: there was already a file there (%d bytes) and ' +
    'this upload REPLACED it entirely. What it said until now is in ' +
    '"backup" (the replaced drawer of the __delphi-patch trash next to ' +
    'the file: one stamped copy per replacement). If you wanted to ' +
    'append at the end and not replace, use offset=<the current size>, ' +
    'not offset=0.';

  { Un form subido que el parser del IDE no lee y sin sha256: no se juzga (no
    se distingue de un primer trozo), pero se DICE, con lo que dijo el parser.
    Hermes subio uno entero con el BOM mal transcrito: ok:true y nada mas, y
    lo encontro dos llamadas despues con read y lint (hermes-120, 1.20). }
  SN_UPLOAD_FORM_SIN_JUZGAR =
    '[UPLOAD-013] NOTE: not judged yet - as it is, the IDE''s form parser ' +
    'does not read this form. If more chunks follow, that is expected: the ' +
    'last one, sent with sha256, gets it judged. If this was the whole file, ' +
    'it is broken. The parser said:';

  { Un fichero de proyecto subido crudo (un .dproj, un .groupproj, un .dpr,
    un .dpk): upload es el canal que lo escribe tal cual, a proposito - edit y
    textedit lo niegan con EDIT-128 -, y quien lo juzga es el build, haya
    llegado como haya llegado. Se dice (deep-test de Hermes sobre la 1.21.2:
    "upload lo bordea"). }
  SN_UPLOAD_FICHERO_DE_PROYECTO =
    '[UPLOAD-014] NOTE: a project file, written as it came. delphi_build ' +
    'judges it before compiling, however it got there: a .dproj and what it ' +
    'imports against the whitelist of a compile-only build (BUILD-017) and ' +
    'what the build reads (BUILD-050); a .dpr or .dpk and every source of ' +
    'the tree for their directives and hard links (BUILD-028, BUILD-053). ' +
    'The houses for editing: delphi_config for the settings of a .dproj or ' +
    'a .groupproj, delphi_edit for a .dpr or .dpk.';

  SP_DELETE_PURGE =
    'true = DELETE FOR REAL, no way back - only your own copies INSIDE ' +
    'the trash (__delphi-patch); a live file always goes there first.';

  SR_FILE_PURGE_ONLY_TRASH =
    '[FILE-007 DENIED] purge=true can only be used INSIDE the trash ' +
    '(__delphi-patch). For a live file, delete it normally: it goes to ' +
    'the trash, and if you really want it gone, purge it from there. ' +
    'That two-step is the safety net every other tool depends on.';

  SR_GUARD_OWNER_MARKER =
    '[GUARD-003 DENIED] The ".by" files are the marker of who sent ' +
    'something to the trash. The server writes them and they are not ' +
    'edited: rewriting one is claiming another agent''s work.';
  SR_GUARD_DEAD_TRASH =
    '[GUARD-004 DENIED] __delphi-patch\ is the trash of recoverable ' +
    'copies. It is read and restored from, but not written into: that ' +
    'copy is the LAST good version of a file and overwriting it destroys ' +
    'exactly what the trash exists to keep. The live file is one level ' +
    'up.';
  SR_GUARD_DEAD_IDE =
    '[GUARD-005 DENIED] __history\ and __recovery\ are the IDE''s dead ' +
    'copies. They are not written into; the live file is in the project ' +
    'folder.';

  { Ni papelera ni copia muerta: la carpeta donde el servidor dejaba LO SUYO
    dentro de una raiz (hasta la 1.18.2: hoy lo suyo vive en su casa, que se
    vacia al arrancar; lo que quede en una raiz ya no se purga desde la 1.23,
    V31, y es del operador). Se sigue negando: no es sitio de trabajo. }
  SR_GUARD_DEAD_TEMP =
    '[GUARD-006 DENIED] __delphi-temp\ is the name of the server''s ' +
    'temporary folder, not a place to work: the server''s own empties ' +
    'itself at every start, and one inside the workspace is what an ' +
    'earlier version left there. Write your work in the workspace.';

  SR_FILE_PURGE_FOLDER_NOT_YOURS_FMT =
    '[FILE-008 DENIED] Inside that folder there are %d copy(ies) that ' +
    'other agents sent to the trash (%s). A folder is purged whole or ' +
    'not at all: purge your copies one by one, or ask the operator to ' +
    'clean the folder.';

  SR_FILE_PURGE_NOT_YOURS_FMT =
    '[FILE-009 DENIED] That copy was sent to the trash by ANOTHER agent ' +
    '(%s), so it is not yours to purge. Clean up what is yours; what ' +
    'belongs to the others is removed by its owner or the operator. (If ' +
    'this really is yours, connect with the same clientInfo.name you ' +
    'deleted it with.)';

  { Una copia SELLADA sin marca de dueno (K4 del cierre de la 1.32.0): la
    marca no cupo junto a una ruta tan larga, o la copia se hizo sin
    identidad. Nadie sabe de quien es: no la purga ningun agente, y la
    caducidad de la papelera (RETENTION_DAYS) la quita. }
  SR_FILE_PURGE_SIN_DUENO_FMT =
    '[FILE-054 DENIED] That copy carries no owner mark (it did not fit ' +
    'next to such a long path, or the copy was made with no identity), so ' +
    'no agent can tell it is its own and none purges it. The trash removes ' +
    'it by itself when its day is %d days old.';

  SR_FILE_PURGE_FOLDER_SIN_DUENO_FMT =
    '[FILE-055 DENIED] Inside that folder there are %d copy(ies) with no ' +
    'owner mark, which no agent purges. A folder is purged whole or not at ' +
    'all: purge your copies one by one; the trash removes those by itself ' +
    'when their day is %d days old.';

  SR_FILE_PURGE_NOT_ROOT =
    '[FILE-010 DENIED] That is the WHOLE __delphi-patch folder, and ' +
    'inside there are copies belonging to others. Purge what is yours: ' +
    'the day''s subfolder, or the specific copy you want out of the way.';

  SR_FILE_PURGE_FAILED_FMT =
    '[FILE-011 DENIED] I could not delete %s (%s). If something has it ' +
    'open, retry in a moment.';

  { delphi_delete DENTRO de una temporal del servidor: de un temporal no se
    restaura nada, asi que no hay copia (26-sep-2026). }
  SN_FILE_DELETE_TEMP_FMT =
    '[FILE-012] DELETED %s, without a copy: it is a server temporary ' +
    '(__delphi-temp), and nothing is restored from a temporary.';
  SR_FILE_DELETE_TEMP_ROOT_FMT =
    '[FILE-013 DENIED] %s is a WHOLE server temporary folder (the one in ' +
    'the workspace is what an earlier version left there). Delete what is ' +
    'inside it, one entry at a time.';
  { delphi_delete nombrado dentro de una temporal por el TEXTO, pero cuya ruta
    REAL es un fichero vivo al que apunta un enlace (una union __delphi-temp a
    una carpeta viva, o una union dentro de una temporal): borrarlo como
    temporal lo perderia para siempre (V164 de la 1.23.1). }
  SR_FILE_DELETE_TEMP_ENLACE_FMT =
    '[FILE-053 DENIED] %s is named inside a server temporary (__delphi-temp), ' +
    'but its real path is a LIVE file or folder a link points to, outside any ' +
    'temporary. Deleting it as a temporary would wipe it for good, with no ' +
    'recoverable copy, so nothing was deleted. If what you want gone is that ' +
    'live file, delete it by its own path: that goes to the recoverable trash. ' +
    'If it is the link, it is the operator''s: no tool of this server plants or ' +
    'removes one here.';

  SN_FILE_PURGED_FMT =
    '[FILE-014] PURGED %s. There is no way back from this: it was a copy ' +
    'in the trash and it is gone.';

  SN_FILE_DELETE_EMPTY_SHELL_FMT =
    '[FILE-037] ALMOST: ALL the content of %s is already out ' +
    '(recoverable copy in %s), and all that is left is the EMPTY folder, ' +
    'which I am not allowed to remove (some process has it as its ' +
    'current directory). I do not say DELETED because the shell is still ' +
    'there, but do not run the delete again: there is nothing left to ' +
    'copy and each attempt only litters the trash. Let the operator ' +
    'remove it, or leave it: it is empty.';

  SN_FILE_DELETE_EMPTY_OK_FMT =
    '[FILE-015] DELETED the empty folder %s. I made no copy: there was ' +
    'nothing inside to copy.';

  SR_FILE_DELETE_STUCK_FMT =
    '[FILE-016 DENIED] %s is empty but I cannot remove it: something has ' +
    'it open (usually it is the current directory of some process). ' +
    'There is nothing inside, so nothing is lost by leaving it; if it is ' +
    'in the way, the operator removes it.';

  SR_FILE_DELETE_PARTIAL_FMT =
    '[FILE-038 DENIED] HALFWAY: the recoverable copy of %s IS made ' +
    '(%s), but the original could NOT be removed from its place: ' +
    'something has it open (a build in progress, the IDE, or a folder ' +
    'that is the current directory of some process). I do not say ' +
    'DELETED because it is not. Retry in a moment; if it stays the same, ' +
    'the operator has to remove it by hand.';

  SR_STYLES_RC_OUTSIDE_FMT =
    '[STYLE-023 DENIED] The manifest entry %s of %s points to a file ' +
    'that is OUTSIDE what this server lets you read. I do not compile ' +
    'it: the resource compiler opens whatever you give it with the ' +
    'server''s permissions and puts the content inside the .res, which ' +
    'can then be downloaded; that way everything from win.ini to the ' +
    'configuration file with the token has been pulled out. The .rc ' +
    'paths must stay inside the styles folder, relative to it.';

  { Lo que un .rc nombra dentro de la jaula pero FUERA de su carpeta de
    estilos: brcc32 compila una COPIA de esa carpeta y nada mas. LA barrera
    de lo que un .rc nombra desde la 1.20.2 (David, 18-oct-2026; nacio como
    temporal y no lo es: una LPAC no la sustituia, V5 de la 1.23): ver
    Mcp.Tools.Styles.RcPathsDenied. }
  SR_STYLES_RC_FUERA_DE_CARPETA_FMT =
    '[STYLE-052 DENIED] The entry %s of %s points outside the styles ' +
    'folder. build compiles a copy of that folder alone, so nothing ' +
    'outside it can be reached: put the file inside the styles folder and ' +
    'name it relative to it.';

  SR_STYLES_RC_DEEP =
    '[STYLE-024 DENIED] The manifest''s #include directives nest too deep ' +
    '(more than 8). Flatten the .rc: if that depth is needed, something ' +
    'odd is going on.';

  SR_STYLES_RC_BADPATH_FMT =
    '[STYLE-025 DENIED] I cannot resolve the path %s of the .rc. Use ' +
    'paths relative to the .rc''s own folder.';

  SR_STYLES_RC_UNREADABLE_FMT =
    '[STYLE-026 DENIED] I cannot read the .rc (%s) to check which files ' +
    'it points to, so I do not compile it.';

  SR_STYLES_RC_NO_LISTA_FMT =
    '[STYLE-056 DENIED] The .rc of delphi_styles build must be a plain list ' +
    'of NAME TYPE [flags] FILE entries (the file name in quotes): the server ' +
    'writes the resource script that brcc32 compiles, so its preprocessor ' +
    'never sees the agent text. %s on line %d of %s is not such an entry ' +
    '(a directive, an #include or RCINCLUDE, a block, LANGUAGE..., or a file ' +
    'given by a macro or without quotes). The project build still takes a ' +
    'full .rc; delphi_styles takes a plain list.';

  { Mas de un .rc en la carpeta de estilos: build compilaba el primero que
    listaba Windows, sin decirlo, y lint los juzgaba todos (R12 de la 1.27).
    Un .rc por carpeta es regla de la casa: el IDE no tiene carpeta de
    estilos, no hay juez al que preguntar cual. }
  SR_STYLES_VARIOS_RC_FMT =
    '[STYLE-067 DENIED] The styles folder has %d .rc files (%s): build ' +
    'compiles ONE manifest per styles folder, and picking one of them would ' +
    'be a guess. Keep the one the project names in its {$R ...} and move ' +
    'or delete the others.';

  // PAS-031 (un nombre de perfil CON punto) retirado el 9-oct-2026:
  // set-profile y remove-profile contestan PAS-015, la regla de la puerta
  // (Lsp.JuecesDeArgumentos.BadProfileName)

  SN_PASERVER_PROFILE_REMOVED_FMT =
    '[PAS-032] DELETED the connection profile "%s". NOTE: profiles live ' +
    'outside the workspace (where the IDE keeps them), so this has NO ' +
    'trash: the way back is the copy below, or creating it again with ' +
    'add-profile.';

  SR_PASERVER_HOST_DENIED_FMT =
    '[PAS-033 DENIED] I do not dial "%s". Dialing is a connection that ' +
    'THIS server opens, so deciding where is not up to you: ONLY the ' +
    'hosts the operator has written in RemoteHosts of the active ' +
    'workspace are valid (right now: %s). Having an IDE profile pointing ' +
    'there is NOT permission: the profile says HOW to connect, the ' +
    'workspace says WHETHER you may.';

  // ProfileHostDenido (Lsp.Discovery) falla CERRADO: los cuatro motivos por los
  // que no puede comprobar el host del perfil, cada uno con el suyo (1.15.1).
  SR_PROFILE_NO_DELPHI =
    '[PAS-052 INTERNAL] I cannot check the profile''s host: no RAD Studio ' +
    'installation was found on this server. Nothing was dialed or deployed.';
  SR_PROFILE_NO_EXISTE_FMT =
    '[PAS-053 NOT_FOUND] The connection profile "%s" does not exist on this ' +
    'server, so I cannot check its host against RemoteHosts: nothing was ' +
    'dialed or deployed. delphi_paserver command=profiles lists the ones there are.';
  SR_PROFILE_NO_LEIDO_FMT =
    '[PAS-054 INTERNAL] I could not read the connection profile "%s" to check ' +
    'its host, so nothing was dialed or deployed. Tell the operator.';
  SR_PROFILE_SIN_HOST_FMT =
    '[PAS-055 DENIED] The connection profile "%s" declares no host ' +
    '(Profile_host), so there is nothing to check against RemoteHosts and ' +
    'nothing was dialed or deployed.';

  // Lo que paclient dice en ingles crudo cuando el otro lado no es el suyo
  // (Lsp.BuildRunner.AvisoDePaclient): una maquina puede tener un PAServer por
  // Delphi, cada uno en su puerto (el Zorin de David: 13.1 y 13.2).
  SN_PACLIENT_OTRO_DELPHI_FMT =
    '[PAS-056] The PAServer at that host and port is not the one of this ' +
    'server''s Delphi: its paclient expects version %s. One machine can run ' +
    'one PAServer per Delphi, each on its own port: point the profile to the ' +
    'port of this Delphi''s PAServer (delphi_paserver add-profile with port=), ' +
    'or install that one there (delphi_paserver packages lists this ' +
    'Delphi''s installers).';
  SN_PACLIENT_OTRA_PLATAFORMA_FMT =
    '[PAS-057] The profile says %s and the machine behind it is %s: the ' +
    'profile points to another machine or to another PAServer. delphi_paserver ' +
    'profiles lists them; create one for that platform with add-profile.';

  // La regla del nombre de un proyecto que viaja a paclient: paclient parte
  // --put/--get por ',' y --Remove por ';', y la orden va como UN argumento
  // entre comillas. Un ';' en el nombre parte el campo y el trozo que sobra se
  // lee como fichero LOCAL, relativo a la carpeta del servidor (medido
  // 30-oct-2026 contra el PAServer local; V217 de la 1.23.1). El texto no lo
  // cuenta: al agente no se le nombra la casa del servidor. La regla, en
  // Lsp.JuecesDeArgumentos (NombreRompeCampoDePaclient).
  SR_PACLIENT_NOMBRE_FMT =
    '[PAS-071 DENIED] The project name "%s" cannot travel to a PAServer ' +
    'target: its name goes into the fields of the transfer, and only letters, ' +
    'digits, spaces and _ - . ( ) + are safe there. Nothing was sent. Rename ' +
    'the project (its .dproj) and try again.';

  { el nombre de la carpeta del nodo de escritorio en el destino: es del
    servidor (R1 de la 1.29) }
  SR_PACLIENT_NOMBRE_RESERVADO_FMT =
    '[PAS-074 DENIED] The project name "%s" is the one the server uses on ' +
    'every target for its desktop node, so a project with that name cannot be ' +
    'deployed, run or read there. Nothing was sent. Rename the project (its ' +
    '.dproj) and try again.';

  { ...y un nombre con la forma de la carpeta de los trabajos de otro proyecto
    (Lsp.NombresDeTrabajo.EsCarpetaDeLosTrabajos) }
  SR_PACLIENT_NOMBRE_DE_TRABAJOS_FMT =
    '[PAS-080 DENIED] The project name "%s" ends in .jobs: on every target the ' +
    'server keeps the output of a project''s running programs in a folder with ' +
    'that form, so a project with that name cannot be deployed, run or read ' +
    'there. Nothing was sent. Rename the project (its .dproj) and try again.';


  SR_GIT_REMOTE_OFF_FMT =
    '[GIT-004 DENIED] This server does not talk to "%s". An explicit URL ' +
    'in a git command makes THE SERVER open the connection, so deciding ' +
    'who it opens it with is not up to you: the operator writes the ' +
    'allowed hosts in [Workspace.<name>] GitRemotes of settings.ini. The ' +
    'remotes the operator has already configured in the repository DO ' +
    'work: use the remote''s name (remote=origin), not the URL.';

  SR_GIT_REMOTE_HOST_FMT =
    '[GIT-005 DENIED] "%s" is not among the hosts this server allows ' +
    '(%s). If one more is needed, ask for it with delphi_report: the ' +
    'operator adds it.';
  { La lista vacia para una direccion que NO se escribio en la llamada: la de
    un remoto del repo (RemotoDenegado, Mcp.Tools.Git). GIT-004 le aconsejaba
    usar el nombre del remoto, que es justo lo que se habia hecho: desde la
    1.18.0 toda direccion de un remoto pasa por la lista (medido al publicar
    la 1.18.0). }
  SR_GIT_REMOTE_DEL_REPO_OFF_FMT =
    '[GIT-063 DENIED] A remote of this repository points to "%s", and this ' +
    'server does not talk to it: every network address a remote points to ' +
    'passes the workspace''s GitRemotes, also when the remote is used by its ' +
    'name, and that list is empty. If it is needed, ask for it with ' +
    'delphi_report: the operator adds the host to [Workspace.<name>] ' +
    'GitRemotes of settings.ini.';

  { ...detras de la negativa del remoto, al borrar un tag LOCAL: sin ello no se entendia por que un
    borrado de aqui topaba con un remoto (al rehacer el tag de la 1.36.2). }
  SF_GIT_TAG_PREGUNTA_AL_REMOTO =
    ' (Deleting a LOCAL tag asks every remote first whether it has it: one a remote has would come ' +
    'back with the next fetch. While a remote cannot be asked, the tag stays.)';

  { Una direccion cuyo host no se lee sin adivinar (GitUrlHost, Lsp.Args):
    git, ssh y curl no parten igual la autoridad, asi que se niega en vez de
    elegir (revisor de addc44e, 9-oct-2026). }
  SR_GIT_REMOTE_AMBIGUA_FMT =
    '[GIT-062 DENIED] The address "%s" does not show its host plainly (a ' +
    '%%, \, ?, #, a space, a bracket or a second @ before the host, a @[ ' +
    'anywhere, or no host at all): git, ssh and curl would not all read ' +
    'the same host from it. Write it plainly: scheme://[user@]host[:port]/' +
    'path or user@host:path.';

  SN_GIT_HINT_OVERRIDE =
    '[GIT-006] NOTE about the "hint:" lines above: git writes them, not ' +
    'me, and some recommend exactly what this tool does not allow ' +
    '(--no-ff, rebase, giving the URL on the command line). Here the way ' +
    'out of a diverged merge is to leave it and tell a human, or merge ' +
    'action=abort if you were left halfway; and for a remote, its NAME, ' +
    'not its URL.';

  SR_GIT_MERGE_ARGS =
    '[GIT-007 INVALID_PARAM] merge takes a branch (branch=<name>), or ' +
    'action=abort to get out of a half-done merge; nothing else. It is ' +
    'always --ff-only: what would need a merge commit is refused, never ' +
    'left half-done.';

  { pull es bajar e INTEGRAR, y lo segundo lo hacia como git quisiera: con
    las historias divergidas y sin ninguna opcion dejaba un commit de mezcla
    -lo que merge promete aqui que no puede pasar-, con --rebase reescribia
    la historia y con --squash dejaba el arbol a medias (medido el
    29-sep-2026). Se corre SIEMPRE con --ff-only, como merge, y de las
    opciones admite las de la bajada. }

  { Las opciones de fetch y de push: una lista de las que valen (la de pull
    es la de fetch mas --ff-only, y tiene su texto). }

  { EL REMOTO es adonde git va a leer o a escribir. Era de la jaula y no lo
    miraba nadie cuando era una CARPETA: la lista de hosts solo entiende
    direcciones de red. Medido el 29-sep-2026 por la tool: con una carpeta
    de fuera de las raices, por su ruta o por el nombre de un remoto, fetch
    traia su historia y push escribia ramas alli. }
  SR_GIT_REMOTO_FUERA_FMT =
    '[GIT-044 DENIED] The remote of this %s reaches the folder "%s", ' +
    'where this session may not %s: it is outside your roots, or it is ' +
    'there only to be read. A remote that is a folder is looked at ' +
    'whole - the folder and the repository that lives there, which may ' +
    'be somewhere else (a linked worktree) - and given by its path or by ' +
    'the name it has in the repository it is the same folder. Nothing ' +
    'was done.';

  { Las formas que se ADMITEN de la direccion de un remoto. Medido el
    29-sep-2026 por la tool (cuarta revision): git decodifica los %xx de un
    file:// y aqui se leian tal cual, y un remoto del repo con su direccion
    en file://C:/... (dos barras) pasaba por direccion de red. }
  SR_GIT_REMOTO_ILEGIBLE_FMT =
    '[GIT-045 DENIED] The remote of this %s has an address, "%s", that is ' +
    'not in a form this tool takes (remote is the NAME of a remote of the ' +
    'repository, remote=origin, and this is the address that name has ' +
    'there). An address is a network one the operator allows, written ' +
    'with its scheme (https://, http://, ssh://, git://) or as ' +
    'user@host:path; or a FOLDER that is there, inside your roots, by ' +
    'its path - the folder itself, with its whole name - or as ' +
    'file:///<drive>:/<path> with nothing percent-encoded. Change it in ' +
    'the repository. Nothing was done.';

  { Lo que se escribe en la llamada y no es NI un remoto del repo NI una
    carpeta que este. Lo mas corriente: un repo recien hecho con init, sin
    remotos, y "push origin main". Llegaba a git, que decia que "origin" no
    parecia un repositorio; desde que una carpeta-remoto tiene que ser una
    carpeta que esta, se dice aqui, con los remotos que el repo SI tiene. }
  SR_GIT_REMOTO_NO_ESTA_FMT =
    '[GIT-049 NOT_FOUND] "%s" is not a remote of this repository (its ' +
    'remotes: %s). remote takes the NAME a remote has in the ' +
    'repository. This tool does not add remotes: a clone brings its own, ' +
    'and the operator configures the others. Nothing was done.';

  { delphi_git sin args (1.19.0): cada comando con sus campos. Un cliente
    con el esquema viejo los manda: se le dice cuales son }
  SR_GIT_ARGS_RETIRADO =
    '[GIT-068 INVALID_PARAM] delphi_git has no "args" since 1.19.0: each ' +
    'command takes its own fields, never free arguments - paths (a list ' +
    'of files or folders), ref and to (revisions), branch, remote, ' +
    'action, name, format, count, context, search, staged, patch, path, ' +
    'message, create. tools/list describes them. Nothing was done.';

  { delphi_edit sin createunit, content ni eol (1.28): una unit nueva es de
    delphi_create. Un cliente con el esquema viejo los manda (Hermes, con su
    cache de esquemas del 4-nov, en las tres rondas del dirigido de la 1.28):
    se le dice a donde fue, no solo los parametros que hay (SYS-015). }
  SR_EDIT_CREATEUNIT_RETIRADO =
    '[EDIT-132 INVALID_PARAM] delphi_edit creates no units since 1.28 - no ' +
    'createunit, content or eol: a new unit, or an include, is delphi_create ' +
    'kind=unit (or kind=include) with content and eol. A client that keeps an ' +
    'older tool list still offers them: delphi_help command=tool ' +
    'name=delphi_edit gives the current one. Nothing was done.';

  SR_GIT_PATHS_NO_ES_LISTA =
    '[GIT-069 INVALID_PARAM] "paths" is a LIST of files or folders of the ' +
    'repository: ["a.pas", "src"]. Nothing was done.';

  { una revision que git no encuentra (rev-parse --verify) }
  SR_GIT_REF_NO_VALE_FMT =
    '[GIT-070 NOT_FOUND] %s="%s" is not a revision of this repository: a ' +
    'commit, a tag or a branch that exists. Nothing was done.';

  { un nombre nuevo que git no admite (check-ref-format --branch) }
  SR_GIT_NOMBRE_NO_VALE_FMT =
    '[GIT-071 INVALID_PARAM] %s="%s" is not a name git accepts for a ' +
    'branch or a tag. Nothing was done.';

  SR_GIT_FORMATO_FMT =
    '[GIT-072 INVALID_PARAM] format="%s" does not go with %s: it takes ' +
    '%s. Nothing was done.';

  { add, commit y fetch tienen UNA accion cada uno }
  SR_GIT_ACTION_NO_VA_FMT =
    '[GIT-085 INVALID_PARAM] action="%s" does not go with %s: it takes ' +
    '%s. Nothing was done.';

  { commit action=amend de un commit que un remoto ya tiene: la historia que
    otros ven no se reescribe, y push no lo mandaria luego }
  SR_GIT_AMEND_YA_ENVIADO =
    '[GIT-086 DENIED] amend does not run: a remote of this repo already has ' +
    'that commit, or git could not say that it does not. Make a new commit. ' +
    'Nothing was done.';

  { fetch action=prune con un refspec que escribe fuera de refs/remotes }
  SR_GIT_PRUNE_RAMAS_FMT =
    '[GIT-087 DENIED] prune does not run: this repo fetches with "%s", and ' +
    'prune would delete every ref that refspec writes to and the remote does ' +
    'not have, local branches included. Nothing was done.';

  SR_GIT_TO_SIN_REF =
    '[GIT-073 INVALID_PARAM] "to" is the other end of a range: it goes ' +
    'with "ref". Nothing was done.';

  { pull branch=x sin remote: git tomaria la rama por un remoto }
  SR_GIT_SIN_REMOTO_FMT =
    '[GIT-074 INVALID_PARAM] %s with "%s" needs "remote" too: the remote ' +
    'it comes from or goes to. Nothing was done.';

  { la segunda barrera de delphi_git sin args: un campo que va suelto en la
    linea y empieza por '-' (lo niegan antes sus jueces; esto, si uno falla) }
  SR_GIT_CAMPO_OPCION_FMT =
    '[GIT-075 INVALID_PARAM] %s="%s" starts with "-": a value of this tool ' +
    'is never a git option. Nothing was done.';

  { tag sin name con ref o message: lo que FALTA es el nombre. GIT-038 decia
    que el message "no va con tag", y Hermes probo sin el (10-nov-2026) }
  SR_GIT_TAG_SIN_NOMBRE_FMT =
    '[GIT-091 INVALID_PARAM] "%s" needs "name": tag without a name only ' +
    'LISTS the tags. A new one is tag name=<tag> (ref=<what it marks>, ' +
    'message=<text> makes it annotated). Nothing was done.';
  { tag action=delete (B1 de cierre-final-1-29-1): un tag LOCAL que ningun remoto
    tiene. El ritual del 10-nov tuvo que borrar el suyo por consola }
  SR_GIT_TAG_ACCION_FMT =
    '[GIT-092 INVALID_PARAM] tag takes action=delete, or no action (with name ' +
    'it creates, without it lists) - not "%s". Nothing was done.';
  SR_GIT_TAG_NO_ESTA_FMT =
    '[GIT-093 NOT_FOUND] There is no local tag "%s": command=tag without name ' +
    'lists them. Nothing was done.';
  SR_GIT_TAG_EN_REMOTO_FMT =
    '[GIT-094 DENIED] The tag "%s" is on the remote "%s": deleting it here ' +
    'would not delete it there, and a fetch would bring it back. This tool ' +
    'deletes only a tag that no remote has, and never on a remote. Nothing was done.';
  SR_GIT_TAG_REMOTO_NO_CONTESTA_FMT =
    '[GIT-095 DENIED] The remote "%s" did not answer whether it has the tag ' +
    '"%s": a tag is deleted only when every remote says it does not. Nothing ' +
    'was done.';
  { %0:s = los remotos preguntados; %1:s = el tag }
  SN_GIT_TAG_BORRADO_FMT =
    '[GIT-096] Deleted here only: no remote had it (asked: %0:s). To put it ' +
    'back: command=tag name=%1:s ref=<the id after "was" above>.';
  { %s = el format. context es del PARCHE: con un resumen git lo trae entero
    (su -U implica --patch; Hermes, 10-nov-2026, format=shortstat context=3) }
  SR_GIT_CONTEXTO_SIN_PARCHE_FMT =
    '[GIT-090 INVALID_PARAM] context does not go with format=%s: it is the ' +
    'patch''s, and with it git prints the whole patch too. Leave context out, ' +
    'or ask for the patch (no format, or format=words). Nothing was done.';

  { Si git no contesta a lo que se le pregunta para JUZGAR el remoto (sus
    remotos, la direccion de uno, su configuracion), el remoto no se usa: un
    fallo de la pregunta acababa en "se puede" (cuarta revision de la 1.7.7,
    leido en el codigo). }
  SR_GIT_REMOTO_SIN_RESPUESTA_FMT =
    '[GIT-047 DENIED] git did not answer what this server asks it before ' +
    'a %s (the remotes of the repository, their addresses, what they are ' +
    'configured to send), and a remote that cannot be looked at is not ' +
    'used. Repeat in a moment; if it goes on, command=status says how ' +
    'the repository is. Nothing was done.';

  { Lo que push envia cuando la llamada no lo dice lo decide la configuracion
    del repo. Medido el 29-sep-2026 (cuarta revision): desde un repo espejo
    (clone --mirror), push a secas borro del remoto una rama. }
  SR_GIT_PUSH_CONFIG_FMT =
    '[GIT-048 DENIED] With no names in the call, what goes to the remote ' +
    '"%s" is what this repository is configured to send (%s), and that ' +
    'overwrites or deletes what is there. push ADDS to the remote ' +
    'through this tool: say what to send by its name (remote=%s ' +
    'ref=main). Nothing was done.';

  { Lo que push ENVIA, detras del remoto: nombres. push anade al remoto; lo
    que ya hay alli no se reescribe ni se borra por esta tool (David,
    29-sep-2026). Medido ese dia, con --force y --delete ya negados por su
    nombre: args="origin +main" reescribia la rama del remoto y
    args="origin :sobra" la borraba. }
  SR_GIT_PUSH_NOMBRE_FMT =
    '[GIT-046 DENIED] push does not send "%s": ref takes the NAME of a ' +
    'branch or a tag of this repository (ref=main, ref=v1.3.2), and it ' +
    'goes to the remote under that same name. push ADDS to the remote: ' +
    'what is already there is never overwritten or deleted through this ' +
    'tool - if the remote has moved on, bring it first (command=pull). ' +
    'Nothing was done.';

  SN_GIT_MERGE_DIVERGED =
    '[GIT-008] MERGE REFUSED BY GIT: the two branches have diverged and ' +
    'this tool only integrates by fast-forward (no merge commit, no ' +
    'half-done conflicts). Nothing was touched. Integrating diverged ' +
    'branches is a job for a person (merge or rebase by hand); if what ' +
    'you want is to catch up, switch to the other branch and carry on ' +
    'from there.';

  SR_GIT_MESSAGE_LINES =
    '[GIT-009 INVALID_PARAM] "message" does not allow line breaks in ' +
    'this command (it goes on the command line). commit and tag DO allow ' +
    'them: there the message is passed through a file (-F) and you can ' +
    'write subject, blank line and body.';

  SR_GIT_SWITCH_NEEDS =
    '[GIT-010 INVALID_PARAM] switch needs "branch" with the branch name. ' +
    'To create a new one and jump to it: branch=<name> create=true. ' +
    'Uncommitted changes travel with you; if git complains, save them ' +
    'first with command=stash.';

  SR_GIT_MERGE_NEEDS =
    '[GIT-011 INVALID_PARAM] merge needs "branch" with the branch to integrate. ' +
    'It is always done --ff-only: if a merge commit were needed (or ' +
    'there were conflicts), it is refused instead of being left halfway. ' +
    'That is a job for a person, not for an agent guessing.';

  { Dice lo que RECIBIO: contestaba "drop no esta" a un push con rutas que
    nadie habia pedido tirar (26-sep-2026). }
  { la ruta de "paths" que no es del repo, de cualquier comando: era
    GIT-012 de stash y GIT-040 de restore, uno por comando (1.19.0) }
  SR_GIT_STASH_RUTA_FMT =
    '[GIT-012 DENIED] %s: "%s" is not a path of this repository (%s). ' +
    'paths takes files or folders INSIDE the repo, relative to "repo" or ' +
    'absolute, with their name as is: no wildcards. Nothing was done.';

  SR_GIT_STASH_ARGS_FMT =
    '[GIT-013 INVALID_PARAM] stash does not understand action="%s". It ' +
    'takes: push (the default: saves EVERYTHING; with paths, ONLY those: ' +
    'they go back to how they are in HEAD and what was there stays in ' +
    'the stash, which is how you discard a file''s changes without ' +
    'losing them; the label goes in "message"), pop (restores the last ' +
    'one) and list. drop does not exist: it destroys work with no way ' +
    'back.';

  { restore: SIEMPRE --staged. Hermes (28-sep-2026): tras un add no habia forma
    de deshacer el staging por el MCP (ni rm ni reset en la lista) y borro el
    .git para volver a empezar. El arbol de trabajo no se toca nunca: para
    descartar cambios esta stash push -- <rutas>. }
  SR_GIT_RESTORE_NEEDS_PATHS =
    '[GIT-039 INVALID_PARAM] restore needs "paths": one or more files or ' +
    'folders (["."] = everything). It is always --staged: they leave the ' +
    'index (the add is undone) and the working tree is never touched. To ' +
    'discard a file''s changes: command=stash with those paths. Nothing ' +
    'was done.';

  { untrack = rm --cached: quitar del INDICE lo que git sigue, sin tocar el
    disco (1.21.4). Dos .res regenerados por msbuild obligaron a la consola
    el 14-oct-2026, y Hermes choco con la falta de rm/reset el 28-sep. }
  SR_GIT_UNTRACK_NEEDS_PATHS =
    '[GIT-080 INVALID_PARAM] untrack needs "paths": one or more files or ' +
    'folders git follows. It is rm --cached: they leave the index and git ' +
    'stops following them, the files stay on disk untouched, and the next ' +
    'commit records their removal. Nothing was done.';

  { git no trabaja sobre la carpeta que se le da: sube desde ella hasta dar
    con el repo, y lee y reescribe ESE arbol entero. Con la raiz del repo por
    encima de las raices de la sesion, status y diff ensenaban lo de fuera y
    stash, switch y commit lo reescribian (medido el 29-sep-2026: una sesion
    con mono\a por unica raiz reescribio mono\b). Las tres carpetas del repo
    -la raiz del arbol, su .git y la comun de un worktree enlazado- pasan por
    la puerta. }
  SR_GIT_REPO_FUERA_FMT =
    '[GIT-041 DENIED] "%s" belongs to a git repository that lives at ' +
    '"%s", outside your workspace: git would read and rewrite that ' +
    'whole tree, not just the folder you name. delphi_git works on a ' +
    'repository whose root and whose .git folder are inside your roots ' +
    '(delphi_workspace lists them): command=init makes one in a folder ' +
    'of yours, and command=clone brings one. Nothing was done.';

  SR_GIT_REESCRIBE_PROTEGIDO_FMT =
    '[GIT-065 DENIED] %s would rewrite files that are declared READ-ONLY in ' +
    'this workspace (ReadOnlyPaths / ReadOnlyRoots): %s. git rewrites the ' +
    'whole working tree, and these are consulted but not touched - a vendor, ' +
    'a submodule, a reference. Nothing was done. If they really have to ' +
    'change, it is the operator who removes them from their ' +
    '[Workspace.<name>]: ask with delphi_report and say what for.';

  SR_GIT_REESCRIBE_SIN_JUEZ_FMT =
    '[GIT-066 DENIED] %s cannot be checked file by file here: this repo has ' +
    'a read-only place inside (%s), and git could not say which files it ' +
    'would rewrite (for a pull: the download before it failed). Nothing ' +
    'was done.';

  SR_GIT_ENLACE_AJENO_FMT =
    '[GIT-076 DENIED] %s does not run: the working tree contains a link ' +
    '(%s) to a place this session cannot %s, and git goes through a link ' +
    'as if it were a folder - it would read, rewrite or delete what is ' +
    'behind it. Nothing was done. Remove the link first and repeat; the ' +
    'commands that do not touch the tree (log, branch, commit, tag) still ' +
    'work.';

  // ---- delphi_git worktree (1.4.0) ----

  SR_GIT_WORKTREE_ARGS =
    '[GIT-014 INVALID_PARAM] worktree takes action=list (the working ' +
    'copies of this repo), action=add with path (a NEW folder inside your ' +
    'roots) and ref (a tag, branch or commit), or action=remove with path ' +
    '(one that list shows).';

  SR_GIT_WORKTREE_PATH =
    '[GIT-015 INVALID_PARAM] worktree add/remove need "path": the folder of the ' +
    'working copy (add: a NEW folder inside your roots, like the ' +
    'destination of a clone).';

  SR_GIT_WORKTREE_EXISTS_FMT =
    '[GIT-016 DENIED] %s already exists. A worktree goes in a NEW ' +
    'folder: choose another name, or remove the existing one first.';

  SR_GIT_WORKTREE_REF =
    '[GIT-017 DENIED] "ref" must be a tag, a branch or a commit that ' +
    'this repository has (git finds it): for example v1.3.2, main, HEAD~3 ' +
    'or a hash.';

  SR_GIT_WORKTREE_INSIDE_FMT =
    '[GIT-018 DENIED] The worktree cannot go inside the repository ' +
    'itself (%s): the main tree would see it as an untracked folder and ' +
    'an "add -A" would take it along. Put it outside, next to it.';

  SR_GIT_WORKTREE_NOT_LISTED_FMT =
    '[GIT-019 NOT_FOUND] %s is not a worktree of this repository ' +
    '(command=worktree action=list shows the ones there are). remove only ' +
    'removes those, and never the main copy.';

  SR_GIT_WORKTREE_LINK_FMT =
    '[GIT-020 DENIED] This worktree is not removed because it contains a ' +
    'link (%s): git would go through it and delete what is behind it, ' +
    'which may not be yours. Remove the link first and repeat.';

  SN_GIT_WORKTREE_ADDED_FMT =
    '[GIT-021] Worktree ready at %s, with that version checked out on ' +
    'its own (detached): build and test there (delphi_build, ' +
    'delphi_test) to compare. It is yours to clean up: remove it with ' +
    'command=worktree action=remove and the same path when you are done; ' +
    'action=list shows it while it remains.';

  // ---- delphi_changeset ----

  SD_CHANGESET =
    'MULTI-FILE TRANSACTIONS, all or nothing. Flow: begin (id) -> stage ' +
    '(kind=edit|create|delete|move; disk untouched) -> preview (resolves ' +
    'anchors, rehearses each edit and create) -> commit (in order; a ' +
    'file changed since preview refuses the WHOLE batch; a failure ' +
    'undoes it and names the failed operation - a file that cannot come ' +
    'back: SYS-018). ' +
    'Anchors resolve on each file as it was BEFORE the changeset: no ' +
    'anchor on a line an earlier edit of that file writes (several edits ' +
    'of one file: delphi_edit edits=). Expires after 30 minutes unused. ' +
    'One file: delphi_edit is simpler.';

  SP_CHANGESET_COMMAND =
    'begin (new changeset -> id) | stage (add ONE operation, or several ' +
    'by ops) | unstage (remove operation "n"; n=0 = last one) | preview ' +
    '(resolve anchors, rehearse, fingerprint; required before commit) | ' +
    'commit (all or nothing) | rollback (discard) | status (open ones)';

  SP_CHANGESET_OPS =
    'stage: several operations in ONE call, instead of kind and its ' +
    'fields: list of {kind, path, ...}; all staged or none.';

  SP_CHANGESET_N =
    'unstage: operation number, as preview shows it (0 or empty = the ' +
    'last staged)';

  SP_CHANGESET_ID =
    'Changeset id from begin (every command but begin and status)';

  SP_CHANGESET_KIND =
    'stage: edit (replace ONE line by anchor) | create (new file, never ' +
    'overwrites) | delete (WHOLE file) | delete-line (remove ONE line by ' +
    'atline: without old, only a BLANK line; with old, that line) | move ' +
    '(a file, to a free name). delete and move touch that file only, ' +
    'like delphi_delete and delphi_move: the commit names what still ' +
    'points at it';

  SP_CHANGESET_PATH =
    'stage: file the operation touches (inside the workspace roots)';

  SP_CHANGESET_DEST =
    'stage kind=move: destination path';

  SP_CHANGESET_OLD =
    'stage kind=edit: anchor, ONE full line copied verbatim from ' +
    'delphi_read, unique in the file (or fragment + atline). ' +
    'kind=delete-line: line expected at atline, compared like an anchor ' +
    '(preview refuses another).';

  SP_CHANGESET_NEW =
    'stage kind=edit: replacement text, may be several lines' +
    SP_NEW_SALTO_FINAL;

  SP_CHANGESET_CONTENT =
    'stage kind=create: whole content of the new file';

  { el salto de lo que crea, como delphi_textedit create y delphi_create (Hermes,
    completo de la 1.29: salia CRLF sin decirlo) }
  SP_CHANGESET_EOL =
    'stage kind=create: line endings "crlf" (default) or "lf"';

  SP_CHANGESET_ATLINE =
    'stage kind=edit optional: 1-based line pinning a repeated anchor. ' +
    'REQUIRED for kind=delete-line. Numbered as before the changeset ' +
    '(unlike a delphi_edit batch), rebased automatically.';

  SR_CHANGESET_CMD =
    '[CHSET-007 INVALID_PARAM] Command must be begin | stage | unstage | ' +
    'preview | commit | rollback | status';

  SR_CHANGESET_NEED_ID =
    '[CHSET-028 INVALID_PARAM] Missing "id": the changeset ' +
    '(command=begin opens one and gives its id; command=status lists the ' +
    'open ones).';

  SR_CHANGESET_TOO_MANY_FMT =
    '[CHSET-008 DENIED] There are already %d open changesets. Close one ' +
    '(commit or rollback) or wait for them to expire (%d min unused).';

  SR_CHANGESET_UNKNOWN_FMT =
    '[CHSET-009 NOT_FOUND] That changeset does not exist (or it expired ' +
    'after %d min unused). command=status lists the open ones; ' +
    'command=begin opens a new one.';

  SR_CHANGESET_KIND =
    '[CHSET-010 INVALID_PARAM] kind must be edit | create | delete | ' +
    'delete-line | move.';

  SR_CHANGESET_NEED_PATH =
    '[CHSET-011 INVALID_PARAM] stage needs "path" (the file the operation ' +
    'touches).';

  SR_CHANGESET_NEED_DEST =
    '[CHSET-012 INVALID_PARAM] kind=move needs "dest" (the destination).';

  SR_CHANGESET_EDIT_NEEDS =
    '[CHSET-013 INVALID_PARAM] kind=edit needs "old" (ONE complete line copied ' +
    'from delphi_read) and optionally "new" (the replacement) and ' +
    '"atline".';

  SR_CHANGESET_DELLINE_NEEDS =
    '[CHSET-014 INVALID_PARAM] kind=delete-line needs "atline" (the line ' +
    'number, 1-based) because a BLANK line has no usable anchor. "old" ' +
    'is optional and, if you give it, it must match that line.';

  SR_CHANGESET_EMPTY =
    '[CHSET-015 DENIED] The changeset has no operations. stage adds one ' +
    'per call.';

  SR_CHANGESET_NOT_PREVIEWED =
    '[CHSET-016 DENIED] commit requires a previous CLEAN preview ' +
    '(unresolved=0), taken after the last operation you staged or ' +
    'removed (stage or unstage). Call command=preview and check the ' +
    'result.';

  SR_CHANGESET_FILE_CHANGED_FMT =
    '[CHSET-017 DENIED] FILE_CHANGED - these files changed after the ' +
    'preview: %s. Nothing was touched. Repeat preview (the fingerprints ' +
    'are recomputed) and commit again.';

  SR_CHANGESET_ROLLED_BACK_FMT =
    '[CHSET-026 DENIED] ROLLBACK COMPLETE: operation %d of %d failed and ' +
    'the files this commit wrote are back to the version they had when it ' +
    'began. Cause: %s -- The changeset stays closed; fix it and build ' +
    'another one.';

  // CHSET-018 (un fichero de proyecto en un changeset) se retiro en la 1.26: era
  // la regla de EDIT-128, con su mismo juez (EsRutaDeProyecto), otro codigo y
  // otra lista de lo que hace delphi_config, que se habia quedado corta (revisor
  // del paisaje de la 1.26)

  // CHSET-033 (un fichero de Delphi no se movia ni se borraba por changeset:
  // delphi_move y delphi_delete lo hacian entero; B de la 1.19.2) se retiro en
  // la 1.23 (V19): las tres mueven y borran como el operador y dan la misma
  // nota (Lsp.Mudanzas.NotaDeMudanza)

  SN_CHANGESET_STATUS_NOTE =
    '[CHSET-019] The ids are shown cut short on purpose: changesets can ' +
    'be seen but not touched without the full id, which only whoever ' +
    'opened it has. If you lost yours, open another one; the old one ' +
    'expires on its own after half an hour.';

  SN_CHANGESET_BEGUN_FMT =
    '[CHSET-020] CHANGESET %s opened. stage adds operations (one per ' +
    'call, or several by ops), preview resolves them, commit applies all or nothing.';

  SN_CHANGESET_STAGED_FMT =
    '[CHSET-021] STAGED %s of %s (operation %d of the changeset).';

  { ...lo que vale para todas: stage con ops lo dice una vez, al final }
  SF_CHANGESET_TRAS_STAGED =
    ' Nothing touched yet. command=preview is MANDATORY before the ' +
    'commit, and it has to come AFTER the last operation you stage: if ' +
    'you stage anything else after the preview, preview again. If you ' +
    'get one wrong, command=unstage n=<number> removes it without ' +
    'throwing away the batch.';

  SN_CHANGESET_DISCARDED =
    '[CHSET-022] Changeset discarded. No file had been touched.';

  SN_CHANGESET_PREVIEW_OK =
    '[CHSET-023] Clean preview: every anchor resolves and each operation ' +
    'was rehearsed on its own. commit applies all or nothing: it also ' +
    'judges each file as the whole batch leaves it (a unit that keeps its ' +
    'final end., a form the IDE can read), and if one fails, or a file ' +
    'changes before the commit, nothing is written.';

  { El resumen culpaba siempre al ancla, y una entrada sin resolver tiene
    mas causas: un delete de un fichero de Delphi (es de delphi_delete, y se
    juzga aqui a proposito: borrar y volver a crear el mismo fichero vale) o
    una linea de delete-line que no existe o no es la nombrada. Hermes
    (15-oct-2026, informe 1938b) leyo "stage it again with atline" para un
    delete. Cada entrada dice la suya en su "anchor"; la de un ancla, la
    negativa de delphi_edit con sus lineas o su pista (forma 1 de la 1.26:
    eran 'NOT FOUND' y 'AMBIGUOUS', que este texto citaba). }
  SN_CHANGESET_PREVIEW_BAD =
    '[CHSET-024] There are operations the preview cannot resolve, and ' +
    'each one says why in its "anchor" above: an anchor that is not there ' +
    'or appears more than once (stage it again correctly; atline pins one ' +
    'of the lines it names), a line that is not there or not the one you named, ' +
    'or a job of another tool (it names it). Take the failing one out with ' +
    'command=unstage n=<its number>: there is NO need to throw away the ' +
    'whole batch. commit stays blocked until a clean preview.';
  // CHSET-037 (un fichero cambio mientras el preview lo leia) retirado en la 1.37: lo ve el
  // commit, que compara las huellas tomadas ANTES de mirar (regla 8)

  { Un parametro que no es de ese kind: se ignoraba en silencio (kind=create
    con old/new, kind=edit con content; sexta revision). }
  SR_CHANGESET_NO_ES_DE_KIND_FMT =
    '[CHSET-030 INVALID_PARAM] "%s" does not go with kind=%s (it would ' +
    'be ignored). Nothing was staged: kind=%s takes %s.';

  { ...y un parametro que no es del COMANDO: commit / preview con kind,
    path, old o n se ignoraban (octava revision). }
  { stage con ops: lo que no es una lista, y una op que trae lo de la llamada }
  SR_CHANGESET_OPS_LISTA_FMT =
    '[CHSET-033 INVALID_PARAM] ops is a list of 1 to %d operations. Nothing ' +
    'was staged.';

  SR_CHANGESET_OP_CAMPO_FMT =
    '[CHSET-034 INVALID_PARAM] Operation %d of ops carries "%s": that goes ' +
    'with the call, not with an operation. Nothing was staged.';

  SR_CHANGESET_OP_NEGADA_FMT =
    '[CHSET-035 DENIED] Operation %d of %d was refused, so none was staged: %s';

  SR_CHANGESET_NO_VA_CON_COMANDO_FMT =
    '[CHSET-031 INVALID_PARAM] "%s" does not go with command=%s (it would ' +
    'be ignored). Nothing was done: %s takes %s.';

  { Un commit que deja todo como estaba: decia COMMIT COMPLETE, "this is what
    changed" y las copias de siempre (sexta revision). Sin prometer "no
    backup": un create+delete del mismo fichero deja la copia del delete
    (septima revision). }
  SN_CHANGESET_SIN_CAMBIOS_FMT =
    '[CHSET-029] UNCHANGED: %s, and every file is exactly as ' +
    'it was, so nothing changed. The changeset is closed.';

  // los avisos del motor que dieron los pasos (revisor de la noche, M-6)
  SN_CHANGESET_AVISOS_FMT =
    '[CHSET-032] The engine warned while writing (the changes ARE written; ' +
    'read each one before going on):'#10'%s';

  SN_CHANGESET_COMMITTED_FMT =
    '[CHSET-025] COMMIT COMPLETE: %s applied to %s. ' +
    'This is what changed:'#10 +
    '%s'#10 +
    'What an operation edited or deleted has its backup in __delphi-patch, as ' +
    'always; a move is a rename and keeps its content (no copy), and a created ' +
    'file had nothing before it.';

  // ---- delphi_components ----

  SD_COMPONENTS =
    'What this server''s RAD Studio has INSTALLED: component/design ' +
    'packages REGISTERED in the IDE (its palette), disabled ones marked; ' +
    'their classes: delphi_designer info. With filter: also matching ' +
    'folders of the per-platform Library Search Paths, where ' +
    'package-less libraries (units only) live. No install command: ' +
    'report a missing library with delphi_report. Base RTL always there, ' +
    'not listed.';

  SP_COMPONENTS_FILTER =
    'Optional: text (case-insensitive) in a package description or .bpl, ' +
    'or a Library Search Path folder, e.g. "FMX", "TMS", "JEDI". Not ' +
    'with platform.';

  SP_COMPONENTS_PLATFORM =
    'Optional: platform ' +
    '(Win32|Win64|Linux64|Android64|OSX64|iOSDevice64...): shows ITS ' +
    'Library Search Path instead, expanded, plus component roots other ' +
    'platforms register and it lacks - where to look when a build there ' +
    'fails with F2613 (then delphi_config add-searchpath to the Source ' +
    'folder). Not with filter.';

  // COMP-008 (una plataforma que no es de Delphi, en delphi_components) se
  // retiro en la 1.23: era el mismo hecho y la misma lista que BUILD-003, LA
  // negativa de toda tool (NegativaDePlataforma; A36). TEST-001 se queda: dice
  // las que se pueden EJECUTAR aqui, a proposito desde la 1.18

  SN_COMPONENTS_PLATFORM_HEAD_FMT =
    '[COMP-002] IDE Library Search Path for %s (RAD Studio %s): %d ' +
    'registered folders';

  SN_COMPONENTS_PLATFORM_COMPLETE_FMT =
    '[COMP-003] Every component registered on other platforms is also ' +
    'registered on %s.';

  SN_COMPONENTS_PLATFORM_MISSING_FMT =
    '[COMP-009] %s registered on other platforms and NOT on ' +
    '%s (candidates when a build fails with F2613 "Unit X not found"):';

  SN_COMPONENTS_PLATFORM_HINT =
    '[COMP-004] A component without Lib\<platform> compiles from source: ' +
    'delphi_config command=add-searchpath platform=<platform> ' +
    'path=<root>\Source (the folder that holds the .pas files; look at ' +
    'it with delphi_list). If it only ships .dcu/.so for other ' +
    'platforms, it is no use for this one: delphi_report.';

  SR_COMPONENTS_MISSING =
    '[COMP-010 INTERNAL] No RAD Studio installation was found on the ' +
    'server - without an IDE there are no packages to list.';
  { El mismo hecho para quien no es delphi_components: delphi_config y
    delphi_paserver contestaban con el de los paquetes (COMP-010) o el de
    paclient (PAS-020), textos de otro asunto (E11 del revisor de la 1.28) }
  SR_SIN_RAD_STUDIO =
    '[SYS-039 INTERNAL] No RAD Studio installation was found on this server, and this ' +
    'needs one: the profiles, SDKs and settings it reads are the IDE''s. Nothing was done.';
  { El latido de una llamada larga (Lsp.Progreso, F8 de la 1.29.1): el message
    de cada notifications/progress. %s = la tool, %s = los segundos que lleva,
    %s = por donde va, con su coma delante (uno de los SF_VA_*), o nada }
  SN_SYS_SIGUE_EN_MARCHA_FMT =
    '[SYS-040] %s is still running (%s s%s); its answer comes when it ends.';
  { Por donde va una llamada larga (Lsp.MemoriaDeLaLlamada.VaPor, M2 de la 1.39): lo que
    sigue a los segundos de SYS-040. Cortos y sin rutas: un aviso no pasa por el filtro
    de salida. %s = el proyecto, %s = la configuracion, %s = la plataforma }
  SF_VA_COMPILA_FMT = 'compiling %s, %s %s';
  SF_VA_COMPILA_Y_DESPLIEGA_FMT = 'compiling and deploying %s, %s %s';
  // builds uno detras de otro: el suyo aun no ha empezado
  SF_VA_EN_COLA = 'waiting for another build on this server to end';
  // el .exe que escribe esta en uso (F2039). %d = que reintento, %d = de cuantos
  SF_VA_REINTENTA_FMT = 'its output file is in use, trying again: %d of %d';
  // %d = los segundos a los que se corta
  SF_VA_CORRE_TESTS_FMT = 'the tests are running, cut off at %d s';
  // un lote del disenador, de uno en uno. %d = por cual va, %d = de cuantas
  SF_VA_ENTRADA_FMT = 'entry %d of %d';
  // ...y las que van juntas. %d = de cual, %d = a cual, %d = de cuantas
  SF_VA_ENTRADAS_FMT = 'entries %d to %d of %d, together';
  // los usos de un nombre, uno a uno al motor. %d = por cual va, %d = de cuantos
  SF_VA_USO_FMT = 'checking candidate %d of %d';
  { Las tareas del protocolo 2026-07-28 (Lsp.Tareas, M1 de la 1.39): un taskId
    que no es de nadie o es de otro workspace, un tasks/* de quien no ofrece la
    extension en esa peticion, y el estado de una que se pidio cancelar. }
  SR_SYS_TAREA_NO_EXISTE_FMT =
    '[SYS-051 NOT_FOUND] There is no task "%s" here: it was collected or ' +
    'left in your mailbox (delphi_messages), or this server was restarted ' +
    'since. Nothing was done.';
  SR_SYS_TAREAS_SIN_OFRECER_FMT =
    '[SYS-052 INVALID_PARAM] %s is of the tasks extension, and this request ' +
    'does not declare it in its clientCapabilities. Nothing was done.';
  SN_SYS_TAREA_SIN_PARAR_FMT =
    '[SYS-053] %s does not stop halfway: it runs to its end, and its answer ' +
    'goes to your mailbox (delphi_messages).';
  { La respuesta que no llego (A22 de la 1.29.1): el cliente dejo de esperar
    -un latido o la respuesta no se pudieron escribir- y el servidor acabo la
    llamada igual; queda en el buzon del agente (delphi_messages), y cada
    respuesta suya lo avisa. %s = la tool, %s = la tool, %s = cuando acabo,
    %s = su respuesta como habria llegado }
  SN_SYS_RESPUESTA_PERDIDA_FMT =
    '[SYS-041] The answer of %s that did not reach you'#10#10 +
    'Your client stopped waiting for this call to %s before its answer ' +
    'came; the server finished it anyway at %s. Before doing it again, read its ' +
    'answer, as it would have come:'#10#10'---'#10#10'%s';
  { Las operaciones largas en curso (Lsp.EnCurso, R3 de A22, 1.29.1). %s = la
    tool, %s = cuando empezo (hh:nn:ss), %d = los segundos que lleva }
  SR_SYS_OPERACION_REPETIDA_FMT =
    '[SYS-042 DENIED] The same call to %s (the same agent, the same ' +
    'arguments) is still running, since %s (%d s), and was not started ' +
    'again. Its answer goes to the call that started it - or, if that ' +
    'client stopped waiting, to that agent''s mailbox (delphi_messages). ' +
    'Nothing was done.';
  // %s = la ruta, %s = la tool que sigue en marcha alli (escribe: un build
  // lee el .dproj y escribe su salida), %s = desde, %d = segundos
  SR_SYS_OPERACION_EN_CURSO_FMT =
    '[SYS-043 DENIED] %s is in use by a %s still running, which writes ' +
    'there (since %s, %d s): wait for it to end and try again. Nothing was ' +
    'done.';
  SN_SYS_OPERACION_EN_CURSO_FMT =
    #10#10'[SYS-044] %s is in use by a %s still running, which writes there ' +
    '(since %s, %d s): what this answer shows of it may be half done.';
  { %s = las copias de la papelera que dejo o encontro la llamada, separadas por
    comas (Lsp.Papelera.NotaDeLasCopias, la pone el filtro de salida). Unas 30
    respuestas decian "Backup in __delphi-patch." sin el fichero (R6 del
    revisor del paisaje del 10-nov-2026). Dice que la llamada las TOMO antes de
    escribir, no que cambiara nada: el filtro la pone tambien en una respuesta
    de fallo, y tras un ROLLBACK "lo que cambio" contradecia al "NOTHING was
    applied" de encima (visto en vivo el 11-nov, delphi_textedit) }
  SN_COPIAS_DE_LA_LLAMADA_FMT =
    #10#10'[SYS-045] In the trash, the copies this call took before writing ' +
    '(delphi_move brings one back): %s';

  SN_COMPONENTS_NONE_FMT =
    '[COMP-005] Neither a registered package nor a folder of the Library ' +
    'Search Path of any platform contains "%s". Full lists: call without ' +
    'filter (packages) or with platform= (that platform''s path).';

  SN_COMPONENTS_PATH_HEAD_FMT =
    '[COMP-012] %s with "%s" in the IDE''s Library Search Paths ' +
    '(one per platform): their units go in a uses clause on the platforms ' +
    'in brackets, with or without a package (a library with no package is ' +
    'only here):';

  SN_COMPONENTS_NOTE =
    '[COMP-006] These design packages are registered in the SERVER''s RAD ' +
    'Studio: their components and units are available to projects built ' +
    'here. A library with no package (units only, nothing in the palette) ' +
    'is not here but on the Library Search Path of its platforms: filter ' +
    'searches them too, platform= lists one. Base RTL/VCL/FMX are always ' +
    'present and not listed. No install command exists by design - report ' +
    'a missing library with ' +
    'delphi_report.';

  { un Deploy de Android con un .deployproj que no lo desplegaba (lo escribio el
    deploy de otra plataforma, o el IDE con el grupo vacio): se completo con el
    mapa de Android (Lsp.BuildRunner.CompletaManifiesto; A19 de la 1.29). %s la
    plataforma }
  SN_BUILD_ANDROID_FILLED_FMT =
    '[BUILD-073] The project''s .deployproj did not deploy %s in every ' +
    'configuration it builds (one written by a deploy to another platform has ' +
    'no Android entries, and msbuild then stops with E8712: AndroidManifest.xml ' +
    'does not exist). The standard Android entries were added for the ' +
    'configurations that had none - the generated AndroidManifest, ' +
    'styles/strings/colors, default icons and splash artwork, the compiled ' +
    'library -; the other platforms'' entries were not touched.';

  { ...y cuando lo unico que le faltaba era un recurso que el build genera por una propiedad del proyecto
    (EL_SecureFileSharing; V33 de la 1.41). %s sus nombres }
  SN_BUILD_ANDROID_RECURSOS_FMT =
    '[BUILD-103] Added to the project''s .deployproj, in the configurations that build it: %s. The build ' +
    'generates it because of a property of the project (Secure File Sharing), and the AndroidManifest names ' +
    'it: without it the package does not assemble. The IDE adds the same entry.';

  SN_BUILD_ANDROID_NEW =
    '[BUILD-039] No .deployproj existed, so the standard Android ' +
    'deployment manifest was generated next to the project (generated ' +
    'AndroidManifest + styles/strings/colors, default icons and splash ' +
    'artwork, the compiled library), plus an ' +
    'AndroidManifest.template.xml seed and fallback version properties ' +
    'in the .dproj (package com.embarcadero.<project>, and the minimum and ' +
    'target SDK this RAD Studio gives a new project) when ' +
    'the project had none. Files the IDE Deployment Manager already ' +
    'wrote are never overwritten.';

  { un Clean no decia que limpio: el agente lo averiguo con delphi_list (Qwen,
    test completo de la 1.27: tras un set-output el exe de la carpeta de antes
    seguia en disco) }
  SN_BUILD_CLEAN_NOTE =
    '[BUILD-069] Clean removed what msbuild builds for this platform and ' +
    'configuration into the project''s declared output folders. What another ' +
    'configuration built, or an output folder the project no longer declares ' +
    '(the one before a set-output), is not touched: delphi_list shows what is ' +
    'left.';

  SN_BUILD_APK_NOTE =
    '[BUILD-040] This is the built .apk (debug-signed, sideloadable). ' +
    'msbuild does not install Android apps (DeviceId only auto-installs ' +
    'on iOS): put it on a device hanging off this server with delphi_adb ' +
    'command=install apk=<path> device=<serial>, open it with ' +
    'command=run app=<package>, and watch it with command=logcat.';

  // un fuente library sin GenDll ni GenPackage: dcc lo deja como ejecutable (A17
  // de la 1.29, medido el 7-nov-2026). %s = el binario que dejo
  SN_BUILD_LIBRERIA_SIN_GENDLL_FMT =
    '[BUILD-072] The main source is a library, but this build does not ask ' +
    'dcc for one: it wrote %s as an executable. A library project says ' +
    'GenDll=true (delphi_config set-property name=GenDll value=true), and ' +
    'the next build writes the library.';

  { el Deploy de tienda de Android (BT_BuildType=AppStore en Android64): un
    .aab, que no se instala en un dispositivo (V117 de la 1.23.1) }
  SN_BUILD_AAB_NOTE =
    '[BUILD-064] This is the built .aab (the app bundle a store takes, signed ' +
    'with the project''s keystore). It does not install on a device with ' +
    'delphi_adb command=install: an .apk comes from a build whose ' +
    'BT_BuildType is Debug (the IDE''s Development build type).';

  // ---------------------------------------------------------------------
  // delphi_report (feedback channel - works at EVERY access level)
  // ---------------------------------------------------------------------
  SD_REPORT =
    'Report a problem, limitation or suggestion about THIS MCP server to ' +
    'its maintainers: a refusal you find wrong, a wrong-looking answer, ' +
    'a confusing message, a missing capability you worked around. Be ' +
    'concrete: what you tried, what happened, what you expected. One ' +
    'dated markdown file per report. Available at EVERY access level, ' +
    'read-only included. command=list/read: your workspace''s reports ' +
    'only; moves nothing.';

  SP_REPORT_MESSAGE =
    'The report itself: what you tried, what happened, what you expected. ' +
    'Markdown welcome';
  SP_REPORT_TITLE =
    'Optional one-line summary (in the file name)';
  SP_REPORT_KIND =
    'Optional: bug | limitation | suggestion | question (default: bug)';
  SP_REPORT_FROM =
    'Optional: who reports (agent/model, project)';
  // The client still never supplies a path: the value is slugged to ASCII
  // letters/digits/dashes before it becomes a folder name, same normalizer
  // as the title. Also the seed of a wider client identity (future use).
  SP_REPORT_AGENT =
    'Optional STABLE id (e.g. "hermes"): your reports'' folder. Omitted: ' +
    'your handshake id. Letters, digits, dashes; others normalized away.';
  SP_REPORT_COMMAND =
    'report (default) | list (newest first, per folder) | read (one, by name)';
  SP_REPORT_NAME =
    'command=read: <dir>\<name> as list shows it';

  SR_REPORT_EMPTY =
    '[REPORT-002 INVALID_PARAM] delphi_report needs "message" with the ' +
    'description of the problem. Say what you tried, what happened and ' +
    'what you expected.';

  // delphi_report is the ONE write a read-only (even anonymous) credential may
  // perform, so it is also the one place such a client could grow the server's
  // disk. A report is prose written by an agent: a generous cap still fits any
  // honest report - the field audit's longest was 45 KB - while turning "fill
  // the disk in one call" into something the operator would notice.
  SR_REPORT_TOO_BIG_FMT =
    '[REPORT-003 INVALID_PARAM] The report takes %d KB and the limit is %d KB. ' +
    'Tell the essentials (what you tried, what happened, what you ' +
    'expected) and split the rest into several reports: they add up, ' +
    'they do not overwrite each other.';

  // 500 informes del mismo tipo, titulo y segundo: no pasa en la vida real,
  // pero un bucle de nombres sin techo tampoco se deja abierto.
  SR_REPORT_NO_NAME =
    '[REPORT-004 INVALID_PARAM] No free name for the report was found in the ' +
    'reports folder. Change the "title" and retry.';

  SR_REPORT_COMMAND =
    '[REPORT-006 INVALID_PARAM] command must be report | list | read.';
  { Un parametro que no es del comando (Lsp.Guard.ParametroQueNoVa): se
    ignoraba en silencio (title con list, medido el 20-oct-2026). }
  SR_REPORT_NO_VA_CON_COMANDO_FMT =
    '[REPORT-013 INVALID_PARAM] "%s" does not go with command=%s (it would ' +
    'be ignored). Nothing was done: %s takes %s.%s';

  SR_REPORT_READ_SIN_NAME =
    '[REPORT-007 INVALID_PARAM] command=read needs "name": the report as ' +
    'command=list shows it, <dir>\<name>.';

  SR_REPORT_NO_ESTA_FMT =
    '[REPORT-008 NOT_FOUND] No report "%s" in your workspace''s reports. ' +
    'command=list shows their names (each workspace sees only its own).';
  { un nombre solo que esta en VARIAS carpetas de agente: se dicen, no se elige
    (Hermes, completo de la 1.29: el nombre solo no buscaba en esas carpetas) }
  SR_REPORT_VARIOS_FMT =
    '[REPORT-014 INVALID_PARAM] "%s" names several reports: %s. Ask for one with ' +
    'its folder (<dir>\<name>, as command=list shows it).';

  { Un nombre que no tiene la forma de un informe se dice como tal (Hermes,
    1.18.0: '..\..\etc\passwd' contestaba REPORT-008, "no esta", y quien
    prueba nombres no sabia que el suyo no podia ser uno). Habla solo de lo
    que tecleo el agente: no se busca nada ni se dice donde vive la casa. }
  SR_REPORT_NOMBRE_FMT =
    '[REPORT-012 INVALID_PARAM] "%s" is not a report name, so nothing was ' +
    'looked for: a report goes by the name command=list shows, <dir>\<name> ' +
    'or just <name> (<date>-<time>-<kind>-<title>.md) - no "..", drive or ' +
    'other path in it.';

  SN_REPORT_LISTA_VACIA =
    '[REPORT-009] No reports in your workspace yet (each workspace sees ' +
    'only its own).';

  SN_REPORT_LISTA =
    '[REPORT-011] command=read name=<dir>\<name> reads one whole; nothing ' +
    'is moved or deleted. Only your workspace''s reports are here, every ' +
    'agent''s, in one page: the mailbox''s own folder first, then each ' +
    'agent''s folder by name, each one newest first.';

  SN_REPORT_LEIDO_FMT =
    '[REPORT-010] %s, %d characters (it stays where it was):'#10#10'%s';

  SN_REPORT_OK_FMT =
    '[REPORT-005] THANKS - report saved as %s (v%s): %d characters of ' +
    'message, ending in "%s" - if that is not how yours ends, it was cut on ' +
    'the way: send the rest in another report.'#10 +
    'We will read it carefully together with the others. If you find ' +
    'more details, send another report: they add up, they do not ' +
    'overwrite each other.';

  // Mensajes que estaban en linea en DelphiLspMcp.dpr (paso 3c, 27-sep-2026)
  SL_SYS_READ_ONLY_MODE_READONLY =
    'Read-only mode (--readonly): mutating tools disabled.';

  SL_SYS_READY_CTRL_STOP =
    'Ready. Ctrl+C to stop.';

  // Mensajes que estaban en linea en Lsp.BuildRunner.pas (paso 3c, 27-sep-2026)
  SL_BUILD_DELPHI_BUILD_REFUSED_REDEFINES_FMT =
    'delphi_build: REFUSED "%s" - redefines reserved IDE property %s';

  // Mensajes que estaban en linea en Lsp.Guard.pas (paso 3c, 27-sep-2026)
  SN_GUARD_WORKSPACE_JAIL_INVALID_ROOTS =
    '[GUARD-007] Workspace jail: INVALID roots (fail-closed) - every ' +
    'disk-touching tool is refused. Check DELPHI_MCP_ROOTS (local ' +
    'launch).';

  SN_GUARD_WORKSPACE_JAIL_CERRADA_FMT =
    '[GUARD-031] Workspace jail: CLOSED (fail-closed) - every ' +
    'disk-touching tool is refused in the local mode: %s.';

  SN_GUARD_WORKSPACE_JAIL_NONE_MODO =
    '[GUARD-008] Workspace jail: NONE - trusted LOCAL mode (it only ' +
    'exists in a stdio process launched by the operator; every HTTP ' +
    'client comes in with a workspace token or gets 401).';

  { Dos formas que caian en GUARD-009 con un motivo que no era el suyo
    ("alternate data stream"; sexta revision). }
  SR_GUARD_PREFIJO_DISPOSITIVO_FMT =
    '[GUARD-022 INVALID_PARAM] "%s" uses a device or long-path prefix ' +
    '(\\?\ or \\.\): give the plain path.';
  SR_GUARD_UNIDAD_SIN_BARRA_FMT =
    '[GUARD-023 INVALID_PARAM] "%s": a unit needs a \ right after the ' +
    'colon (%s\...).';

  { Un comodin en una ruta: acababa en INTERNAL (upload SYS-006, textedit
    SYS-009, move MOVE-012 dejando copia y carpeta; septima revision). }
  SR_GUARD_COMODIN_FMT =
    '[GUARD-024 INVALID_PARAM] "%s" has a wildcard (* or ?): a path names ' +
    'ONE file or folder. To match several, use the mask parameter of the ' +
    'tool (pattern) where it has one; delphi_move and delphi_delete take a ' +
    'wildcard in the NAME only (Form1.*), never in a folder.';

  { Un FICHERO con separador final (x.txt\): se leia como el fichero y fallaba
    dentro de Windows (INTERNAL), o se CREABA una carpeta con su nombre
    (septima revision). Decia "and it is a FILE (or a file goes there)", y
    a una copia de UN fichero a "Carpeta\" no le decia que nombrar (Hermes,
    test completo de la 1.30.1: frase criptica). }
  SR_GUARD_BARRA_FINAL_FMT =
    '[GUARD-025 INVALID_PARAM] "%s" ends in a separator (\ or /), which ' +
    'names a FOLDER, but this path names a FILE: the file that is there, or ' +
    'the one this call writes under that exact name - not the folder it goes ' +
    'into. Write the file''s full name: drop the separator, or put the file''s ' +
    'name after it.';

  { Un nombre de mas de 255 caracteres: Windows no lo admite, y salia
    SYS-009 INTERNAL al escribir (octava revision). }
  SR_GUARD_NOMBRE_LARGO_FMT =
    '[GUARD-026 INVALID_PARAM] A name in the path has %d characters ' +
    '("%s..."), and Windows allows at most 255 in one name. Use a ' +
    'shorter name.';

  { %d = cuantos, %s = el primero (NombreDeCaracter: U+000D), %s = como lo
    escribe el JSON (TextoEnJson: \r), %s = donde (SF_GUARD_CONTROL_*). Decia
    solo "control character 13", y un modelo mando doce rutas con \r y \b en
    23 minutos ("srvn:\backslashCodeSandBox"; Hermes, 24-nov-2026) sin ver
    que era su escape de JSON (1.29.4) }
  SR_GUARD_CONTROL_EN_RUTA_FMT =
    '[GUARD-032 INVALID_PARAM] The path contains %d control character(s) ' +
    '(U+0000..U+001F); the first is %s, which JSON writes %s, %s. In the ' +
    'JSON of a call a backslash is written \\: a single \ before b, f, n, ' +
    'r or t is one of these characters, not a backslash. Use a path ' +
    'without control characters.';

  SF_GUARD_CONTROL_TRAS_FMT =
    'right after "%s"';

  SF_GUARD_CONTROL_AL_INICIO =
    'at the start of the path';

  SR_GUARD_RUTA_CONTIENE_FUERA_UNIDAD_FMT =
    '[GUARD-009 INVALID_PARAM] The path "%s" contains ":" outside the drive ' +
    '(alternate data stream). Use a normal file name.';

  SR_GUARD_NOMBRE_EMPIEZA_TERMINA_PUNTO_FMT =
    '[GUARD-010 INVALID_PARAM] The name "%s" starts or ends with a space, ' +
    'or ends with a dot. Windows drops a trailing dot or space when it ' +
    'opens the file, so it would be a different name, and a leading ' +
    'space is almost always a slip.%s Ask for the exact name.';
  { La sugerencia de GUARD-010, solo si queda un nombre: "..." sugeria
    'Did you mean ""?' (octava revision). }
  SF_GUARD_QUIZAS_FMT =
    ' Did you mean "%s"?';

  { Un nombre reservado de Windows en la ruta (decima revision). }
  SR_GUARD_NOMBRE_RESERVADO_FMT =
    '[GUARD-027 INVALID_PARAM] "%s" is a name Windows reserves for a device ' +
    '(CON, PRN, AUX, NUL, CONIN$, CONOUT$, COM0-9, LPT0-9, COM or LPT with a ' +
    'superscript 1-3), with or without an extension: ' +
    'in %s. Choose another name.';

  // Mensajes que estaban en linea en Lsp.Patch.pas (paso 3c, 27-sep-2026)
  SR_EDIT_EXTENSION_SOPORTADA_ESTA_TOOL_FMT =
    '[EDIT-032 INVALID_PARAM] Extension "%s" is not supported. This tool ' +
    'is only for Delphi files; for non-Delphi text (.md .py .html .js ' +
    '.ini ...) use delphi_textedit.';

  { Un proyecto del IDE, el MISMO texto en delphi_edit, delphi_textedit y delphi_changeset:
    se mandaban el uno al otro (EDIT-032 a textedit, TEXT-001 al IDE /
    delphi_create) y ninguno a delphi_config, que es quien lo edita (Hermes,
    dirigido de la 1.20.1). %0:s = el fichero; %1:s = quien escribe uno nuevo,
    SF_PROYECTO_NUEVO_DPROJ o SF_PROYECTO_NUEVO_GRUPO: de un grupo decia
    "delphi_create writes a new one", y delphi_create no crea grupos (Qwen4 por
    Hermes, completo de la r8 de la 1.38: diez turnos hasta subirlo). }
  SR_EDIT_FICHERO_DE_PROYECTO_FMT =
    '[EDIT-128 INVALID_PARAM] %0:s is a project file: delphi_config edits it ' +
    '(platforms, search paths, output, version, SDK, profile, units, ' +
    'deploy files, the projects of a group) and %1:s; delphi_edit, ' +
    'delphi_textedit and delphi_changeset do not write it.';
  SF_PROYECTO_NUEVO_DPROJ =
    'delphi_create writes a new one';
  SF_PROYECTO_NUEVO_GRUPO =
    'no tool creates a new group: delphi_upload writes one as given, and ' +
    'delphi_config add-project says what it lacks to be one the IDE reads (GROUP-005)';

  // EDIT-034, EDIT-035 y EDIT-036 (los de createunit: solo un .pas, nunca
  // sobreescribe, un identificador valido) se retiraron en la 1.28 (B10): la
  // creacion de units salio de delphi_edit; la hace delphi_create, con las suyas.

  SR_EDIT_BINARIO_FIRMA_TPF0_ENVOLTORIO_FMT =
    '[EDIT-037 DENIED] %s is a BINARY %s (TPF0 signature or $FF resource ' +
    'wrapper). It is not text and is not edited this way. Convert it to ' +
    'text with delphi_designer command=to-text (backup copy first, the ' +
    'same conversion the IDE does) and edit; delphi_read and ' +
    'delphi_designer already READ it on the fly without converting it.';

  { La regla de ida y vuelta (David, 9-oct-2026), en los escritores
    (Lsp.Puertas.ReescrituraDenegada: uno en Lsp.Patch, otro en Lsp.Puertas y
    el del vault): los
    bytes del fichero no vuelven iguales al leerlos y escribirlos en su
    codificacion. Era "BOM de UTF-8 con el cuerpo roto", y solo en la entrada
    de delphi_edit. %s = el fichero, %s = su codificacion. }
  SR_EDIT_BYTES_NO_VUELVEN_FMT =
    '[EDIT-038 DENIED] %s is read as %s, but some of its bytes do not fit ' +
    'that encoding (a mixed or damaged file): writing it back would change ' +
    'bytes nobody touched, so it is left untouched. Reading it shows them ' +
    'as U+FFFD and names the first line (READ-007); fix the file in its ' +
    'editor (the IDE for a source), or restore a good copy.';

  SR_EDIT_HAY_COPIA_SOLO_PUEDO_FMT =
    '[EDIT-039 NOT_FOUND] There is no copy of %s in %s\. I can only restore ' +
    'what I copied myself.';

  { INSERT con varias rutinas en code: solo la primera se trataba como lo que
    se pedia (Hermes, validacion de la 1.21.1). }
  SR_EDIT_INSERT_UNA_RUTINA_FMT =
    '[EDIT-129 INVALID_PARAM] code carries %d routines (%s) and INSERT takes ' +
    'ONE: only the first would be declared as you asked, and the others ' +
    'would go in as they came (a method becomes a global routine; ' +
    'visible=true leaves them out of the interface). Nothing was written. ' +
    'Insert them one per call, with the same parameters (insert, and ' +
    'inclass/visibility for a method or visible for a global routine).';

  SR_EDIT_INSERT_SOLO_FUENTES_PASCAL =
    '[EDIT-040 INVALID_PARAM] insert is only for Pascal sources, not for ' +
    'designer files.';

  SR_EDIT_INSERT_DEBE_SER_RUTINA =
    '[EDIT-041 INVALID_PARAM] insert must be "rutina-global" or "metodo". For ' +
    'statements inside a body use old/new (anchor on a line of the ' +
    'method).';

  SR_EDIT_MODO_INSERT_NECESITA_CODE =
    '[EDIT-042 INVALID_PARAM] insert mode needs "code" with the COMPLETE block ' +
    '(signature + begin..end;).';

  SR_EDIT_BLOQUE_TRAE_END_SOLO =
    '[EDIT-043 INVALID_PARAM] The block contains an ''end.''. There is only one ' +
    'end. and it belongs to the file: remove it from the block.';

  SR_EDIT_BLOQUE_TERMINA_END_SIN =
    '[EDIT-044 INVALID_PARAM] The block ends in ''end'' WITHOUT a semicolon ' +
    '(E2029). Add the '';'' to the final end.';

  SR_EDIT_ULTIMA_LINEA_BLOQUE_RUTINA_FMT =
    '[EDIT-045 INVALID_PARAM] The last line of the block is |%s| and a COMPLETE ' +
    'routine ends in ''end;''.';

  SR_EDIT_FIRMA_VIENE_CUALIFICADA_CLASE =
    '[EDIT-046 INVALID_PARAM] The signature comes QUALIFIED with the class. ' +
    'Pass it UNQUALIFIED; with insert:"metodo" the tool adds the prefix.';

  SR_EDIT_INSERT_METODO_APLICA_DPR =
    '[EDIT-047 INVALID_PARAM] insert:"metodo" does not apply to a .dpr (classes ' +
    'go in units). Create the unit with delphi_create kind=unit and insert ' +
    'there.';

  SR_EDIT_ENCUENTRO_FINAL_CABECERA_USES =
    '[EDIT-048 DENIED] The end of the .dpr header/uses was not found, so ' +
    'there is no place to put the routine.';

  { Tambien sin frontera: una unidad que no se lee como Pascal. Decia solo "sin
    implementation" y Hermes, con el CUERPO de una funcion en la interface, lo
    atribuyo a su implementation vacia (completo de la 1.20.1, medido 17-oct). }
  SR_EDIT_ENCUENTRO_FRONTERA_FINAL_UNIT =
    '[EDIT-049 DENIED] The boundary at the end of the unit''s implementation ' +
    'was not found - its initialization, its main begin or its final ''end.'', ' +
    'starting a line. A unit without an implementation section has none, and ' +
    'neither has one that does not read as Pascal (a routine BODY in the ' +
    'interface, a section out of place): delphi_diagnostics says what the ' +
    'compiler sees there. Nothing was written: place the routine with an edit.';

  SR_EDIT_INSERT_METODO_NECESITA_INCLASS =
    '[EDIT-050 INVALID_PARAM] insert:"metodo" needs "inclass" with the exact ' +
    'name of the class.';

  SR_EDIT_ENCUENTRO_CLASS_FMT =
    '[EDIT-051 NOT_FOUND] ''%s = class'' was not found in %s.';

  SR_EDIT_ENCUENTRO_END_CIERRE_CLASE_FMT =
    '[EDIT-052 DENIED] The closing ''end;'' of class %s was not found.';

  { La clase pedida no tiene cuerpo ('EMio = class(Exception);'): no hay
    donde escribir la declaracion. Se escribia dentro de un metodo de la
    clase siguiente, y la tool decia "las dos mitades" (medido el
    4-oct-2026, E2070). }
  SR_EDIT_CLASE_SIN_CUERPO_FMT =
    '[EDIT-119 DENIED] Class %s is declared WITHOUT a body on line %d (%s): ' +
    'there is no class block to put the method in. Give it a body first ' +
    '(the declaration line without its '';'', then the members and ' +
    '''end;'') and insert again. Nothing was written.';

  { La clase pedida abre y cierra en UNA linea ('TX = class(TObject) end;'):
    no hay linea dentro donde escribir. Leida por lineas, su 'end' era el de
    la clase siguiente (censo del 4-oct-2026). }
  SR_EDIT_CLASE_EN_UNA_LINEA_FMT =
    '[EDIT-120 DENIED] Class %s opens and closes on line %d (%s): there is ' +
    'no line inside it to put the method on. Put its ''end;'' on a line of ' +
    'its own first and insert again. Nothing was written.';

  SR_EDIT_EXISTE_ENTERO_DECLARACION_LINEA_FMT =
    '[EDIT-053 DENIED] %s.%s already exists IN FULL (declaration at line ' +
    '%d, implementation at line %d). insert:"metodo" does not duplicate: ' +
    'to change its body use old/new anchored on a line of the method; if ' +
    'you wanted an OVERLOAD, add its two halves with old/new.';

  SR_EDIT_EXISTE_IMPLEMENTACION_LINEA_PERO_FMT =
    '[EDIT-054 DENIED] The implementation %s.%s exists (line %d) but the ' +
    'class does not declare it - inconsistent file. Check it and add the ' +
    'declaration with old/new.';

  { visibility con una palabra que no es una visibilidad (VisibilidadDePalabra):
    con la creacion de la seccion que falta (EDIT-143) se crearia una seccion
    inventada }
  SR_EDIT_VISIBILIDAD_NO_ES_FMT =
    '[EDIT-142 INVALID_PARAM] ''%s'' is not a visibility. visibility takes private, ' +
    'protected, public, published, strict private or strict protected (empty = the ' +
    'end of the class).';

  { El insert de un metodo en una visibilidad que la clase no tiene: la seccion se
    CREA donde la guarda el IDE (RangoDeSeccion). Era EDIT-055, una negativa (C7
    del cierre de la 1.32.0, pedido por un agente en la VM). %2:s: donde }
  SN_EDIT_SECCION_CREADA_FMT =
    '[EDIT-143] Class %0:s had no ''%1:s'' section: it was created %2:s, in the order ' +
    'the IDE keeps them.';
  SF_EDIT_SECCION_ANTES_DE_FMT = 'before its ''%s'' section';
  SF_EDIT_SECCION_AL_FINAL = 'at the end of the class';

  { visibility=published en una clase sin linea 'published': va a la seccion
    implicita, detras de la cabecera y de los campos; es published en un form
    (TPersistent, $M+) y public en una clase que no lo es. La respuesta no decia
    donde habia ido (11-dic-2026: un cliente Haiku no vio la palabra y dudo) }
  SN_EDIT_SECCION_IMPLICITA =
    '[EDIT-144] The form''s class has no ''published'' line: it went to its ' +
    'first section, the one with no keyword after the header and the ' +
    'component fields, which in the class of a form is published - where ' +
    'the IDE puts event handlers.';

  SR_EDIT_DELETE_TRUE_NECESITA_OLD =
    '[EDIT-056 INVALID_PARAM] delete:true needs "old" with the exact line to ' +
    'delete (copied from delphi_read) - or, for a BLANK line, which has no ' +
    'text to copy, "atline" with its number and no "old".';

  // borrar una linea EN BLANCO (P3-L9): el ancla es la posicion y la
  // condicion de que ESA linea este en blanco (Lsp.Patch.LineaEnBlancoDenegada)
  SR_EDIT_LINEA_NO_EN_BLANCO_FMT =
    '[EDIT-123 INVALID_PARAM] delete:true without "old" removes the BLANK ' +
    'line that atline names, and line %d of %s is not blank:'#10'  %s'#10 +
    'Nothing was written. To delete a line with text, pass it in "old".';

  // un rango sin old (revisor de la noche, M-3): borraba de una linea en blanco
  // hasta toline lo que hubiera, sin un ancla de texto
  SR_EDIT_RANGO_SIN_OLD =
    '[EDIT-125 INVALID_PARAM] toline needs "old": its first line, copied ' +
    'from delphi_read. Without old, delete removes ONE blank line (atline); ' +
    'a range is never anchored on a number alone. Nothing was written.';

  SR_PATCH_OCURRENCIA_SIN_TEXTO_FMT =
    '[EDIT-126 INVALID_PARAM] Entry %d: "occurrence" counts the TEXT of ' +
    'an anchor, and it has no "old". A blank line has no text to count: ' +
    'delete it with its number in "atline". Nothing was written.';

  SR_EDIT_LINEA_EN_BLANCO_NO_EXISTE_FMT =
    '[EDIT-124 INVALID_PARAM] delete:true without "old" removes the BLANK ' +
    'line that atline names, and %s has %s: there is no line %d. ' +
    'Nothing was written.';

  SR_EDIT_DELETE_TRUE_LLEVA_NEW =
    '[EDIT-057 INVALID_PARAM] delete:true takes no "new": it removes the whole ' +
    'anchor line. To replace it use old+new without delete.';

  SR_EDIT_FALTAN_PARAMETROS_MODOS_OLD =
    '[EDIT-058 INVALID_PARAM] Missing parameters. Modes: old+new (edit) ' +
    '| edits (several at once) | fragment+atline+new | delete+old | ' +
    'insert+code (insert) | restore | adduses | removeuses. ' +
    'To read use delphi_read.';

  SR_EDIT_HAS_PASADO_OLD_PERO =
    '[EDIT-059 INVALID_PARAM] You passed "old" but not "new".';

  SR_EDIT_ANCLA_ESTA_VACIA_SOLO =
    '[EDIT-060 INVALID_PARAM] The anchor is empty or only spaces.';

  { La pista de un ancla (o un fragment) que no casa y lleva U+FFFD, que ninguna
    linea del fichero tiene (A15 de la 1.23): era una negativa ANTES de buscar,
    solo en delphi_edit, y una linea que lo lleva de verdad no se podia editar. }
  SN_ANCLA_LLEVA_FFFD =
    '[EDIT-061] NOTE: your anchor carries U+FFFD, the mark a generic tool ' +
    'leaves where it could not decode a character, and no line of the file ' +
    'has it: it was read with a tool that destroyed its accented ' +
    'characters. Read it again with delphi_read and copy it from there.';

  { %d = el atline; %s = las lineas donde SI esta (ListaDeLineas). Decia "Actual occurrences: 7"
    y se leia como una cuenta de un ancla que estaba una vez, en la 7 porque una entrada anterior
    del lote habia metido dos lineas (Haiku sobre la r9 de la 1.38) }
  SR_EDIT_LINEA_ESTA_ESE_ANCLA_FMT =
    '[EDIT-062 INVALID_PARAM] That anchor is not on line %d: it is on line(s) ' +
    '%s (in a batch, the lines of the file as the earlier entries left it). ' +
    'Read again with delphi_read.';

  // Mensajes que estaban en linea en Lsp.Scaffold.pas (paso 3c, 27-sep-2026)
  SR_CREATE_KIND_DEBE_SER_FORM =
    '[CREATE-021 INVALID_PARAM] kind must be form-vcl | form-fmx | frame-vcl | ' +
    'frame-fmx | datamodule.';

  // Mensajes que estaban en linea en Lsp.Service.pas (paso 3c, 27-sep-2026)
  SL_SYS_STARTING_WINDOWS_SERVICE_FMT =
    '%s v%s starting as a Windows Service';

  SL_SYS_LISTENING_FMT =
    'Listening on %s:%d%s';

  // Mensajes que estaban en linea en Lsp.TextEdit.pas (paso 3c, 27-sep-2026)
  { ...para editar Y para crear (ExtGate es la puerta de los dos): decia solo "use delphi_edit", y
    delphi_edit no crea ficheros (el dirigido de la 1.35 con Qwen4 35B-A3B por Hermes, 18-dic: un
    .pas con textedit create acababa en un callejon). [la extension] }
  SR_TEXT_FICHERO_DELPHI_FUENTES_DESIGNERS_FMT =
    '[TEXT-001 INVALID_PARAM] "%s" is a Delphi file: delphi_edit edits it, and ' +
    'delphi_create makes a new one (kind=unit, with its content; form-vcl, ' +
    'frame-fmx...; include for a .inc).';

  // TEXT-002 (un atline que no es ninguna de las ocurrencias) se retiro en la
  // 1.23: es EDIT-062, el mismo hecho en delphi_edit (A15, LineaElegida)


  SR_TEXT_FALTA_ANCLA_OLD_ESTA =
    '[TEXT-004 INVALID_PARAM] The anchor (old) is missing. This tool does not ' +
    'rewrite whole files: one existing line + its replacement, or ' +
    'create=true for new files.';

  // Mensajes que estaban en linea en Mcp.Tools.Config.pas (paso 3c, 27-sep-2026)
  SN_CFG_BUILD_DELPHI_BUILD_PROJECT =
    '[CFG-073] To build: delphi_build {project, platform, config}.';
  { ...y lo del SDK y el perfil, solo cuando el proyecto declara una plataforma
    remota (Mcp.Tools.Config: a un VCL de Windows se le hablaba de Linux,
    Android y macOS; Hermes, 10-nov-2026) }
  SF_CFG_BUILD_REMOTAS =
    ' needsSDKForBuild=true: it links against an SDK, and builds locally - ' +
    'no profile involved (Linux64: pull it once with delphi_paserver ' +
    'get-sdk; Android, macOS and iOS: the IDE''s SDK Manager). ' +
    'needsProfileForDeploy=true: a PAServer profile is needed only for ' +
    'target=Deploy.';

  SR_CFG_ADD_PLATFORM_NECESITA_PLATFORM =
    '[CFG-074 INVALID_PARAM] Add-platform needs "platform" (Win64, ' +
    'Linux64, OSX64...)';

  SR_CFG_PUEDO_LEER_FRAMEWORK_DPROJ =
    '[CFG-075 INVALID_PARAM] The framework cannot be read from the ' +
    '.dproj; check the path.';

  SN_CFG_PLATAFORMA_ESTA_HABILITADA_PROYECTO_FMT =
    '[CFG-076] Platform %s is already enabled in the project. Build with ' +
    'delphi_build {platform:"%s"}.';

  SN_CFG_HABILITADA_PLATAFORMA_ESTABA_DECLARAD_FMT =
    '[CFG-077] ENABLED platform %s (it was declared, disabled). The IDE ' +
    'will fill it in when it opens the project; MSBuild already builds ' +
    'it. If it needs PAServer, set up the profile with delphi_paserver.';

  SN_CFG_PLATAFORMA_ESTA_DECLARADA_PROYECTO_FMT =
    '[CFG-079] Platform %s is not declared in the project.';

  SN_CFG_DESHABILITADA_PLATAFORMA_QUEDA_DECLAR_FMT =
    '[CFG-080] DISABLED platform %s (it stays declared but inactive; ' +
    'add-platform re-enables it). Backup copy in __delphi-patch.';

  SN_CFG_SALIDA_BINARIOS_FIJADA_AHORA_FMT =
    '[CFG-081] Binary output set to "%s". Now:%s  DCC_ExeOutput = %s ' +
    '(before: %s)%s  DCC_DcuOutput = %s (before: %s)%sBackup copy in ' +
    '__delphi-patch. Verify with delphi_build; the IDE honors it when it ' +
    'opens the project.';

  { ...y una linea por cada carpeta de paquete que el proyecto declara: la propiedad, su valor, lo de antes }
  SF_CFG_SALIDA_DE_PAQUETE_FMT =
    '  %s = %s (before: %s)';

  SR_CFG_DELPHI_CONFIG_NECESITA_PROJECT =
    '[CFG-083 INVALID_PARAM] delphi_config needs "project" (path of the ' +
    '.dproj)';

  { [los comandos, de la tabla que los juzga: Mcp.Tools.Config.COMANDOS_DE_CONFIG; era una lista
    a mano y no tenia los de la 1.35] }
  SR_CFG_COMMAND_DEBE_SER_FMT =
    '[CFG-084 INVALID_PARAM] command must be %s (add-project and remove-project, on a ' +
    '.groupproj)';

  // delphi_config save-as (C1 de la 1.29): el "Save Project As" del IDE,
  // medido el 7-nov-2026. %s = el fuente nuevo, %s = el .dproj nuevo, %s = el
  // fuente viejo, %s = el .dproj viejo
  SN_CFG_SAVE_AS_FMT =
    '[CFG-149] SAVED AS: %s and %s, as the IDE''s Save Project As writes ' +
    'them - the main source with its new header, the project with its main ' +
    'source, its names and the binary of each platform. %s and %s stay as ' +
    'they were: Save As copies, and deleting the old ones is up to you ' +
    '(delphi_delete). The units are not copied: both projects list the same ' +
    '.pas files, as after the IDE''s Save As. The .res comes with the first ' +
    'build; the .deployproj is not copied (its remote folder has the old ' +
    'name), the first deploy writes it again.';
  SR_CFG_SAVE_AS_SIN_NOMBRE =
    '[CFG-150 INVALID_PARAM] save-as needs "name": the new project name. ' +
    'Nothing was written.';
  // %s = el .dproj, %s = lo que nombra su MainSource
  SR_CFG_SAVE_AS_SIN_FUENTE_FMT =
    '[CFG-151 NOT_FOUND] %s names a main source that is not next to it ' +
    '(%s): there is nothing to save as. Nothing was written.';
  // %s = el fuente principal
  SR_CFG_SAVE_AS_SIN_CABECERA_FMT =
    '[CFG-152 INVALID_PARAM] %s has no program, library or package header ' +
    'with a name, so the new one has nowhere to go. Nothing was written.';

  // Mensajes que estaban en linea en Mcp.Tools.DelphiLsp.pas (paso 3c, 27-sep-2026)
  SR_LSP_MODE_DEBE_SER_SUMMARY =
    '[LSP-019 INVALID_PARAM] Mode must be "summary", "full" or empty ' +
    '(automatic).';

  { Lo que es de un FICHERO en delphi_symbols de una carpeta
    (Lsp.Guard.ParametroQueNoVa): mode y filter se ignoraban en silencio (test
    completo de Opus de la 1.22.0). }
  SR_SYMBOLS_NO_VA_CON_CARPETA_FMT =
    '[LSP-050 INVALID_PARAM] "%s" goes with a FILE, not with a folder (it ' +
    'would be ignored: a folder answers the interface of each unit). Nothing ' +
    'was done: a folder takes %s.%s';

  SR_LSP_KIND_DEBE_SER_DEFINITION =
    '[LSP-020 INVALID_PARAM] kind must be definition | declaration | ' +
    'implementation.';

  // Mensajes que estaban en linea en Mcp.Tools.FileOps.pas (paso 3c, 27-sep-2026)
  SR_FILE_DELPHI_MOVE_NECESITA_DEST =
    '[FILE-017 INVALID_PARAM] delphi_move needs "dest" (destination path).';

  // Mensajes que estaban en linea en Mcp.Tools.PAServer.pas (paso 3c, 27-sep-2026)
  SN_PAS_WINDOWS_FETCH_RUN_SETUP =
    '[PAS-034] Windows: fetch and run the setup, then start PAServer.';

  SN_PAS_DOWNLOAD_PACKAGE_DELPHI_FETCH =
    '[PAS-035] Download a package with delphi_fetch (it returns a ' +
    'whole-file sha256 to verify), copy it to the target machine and run ' +
    'it there. The Platform Assistant then listens on port ' + PUERTO_DE_PASERVER + ' for ' +
    'this server to connect.';

  SN_PAS_WINDOWS_PLATFORMS_BUILD_NATIVELY =
    '[PAS-036] buildsLocally: the platform builds HERE now - a Windows one ' +
    'natively, any other against its SDK, pulled once per target machine ' +
    'with get-sdk from the PAServer of a profile. Deploying and running them ' +
    'needs that PAServer on the target: get the installer with ' +
    'command=packages, run it there, then add-profile and get-sdk.';

  { reseat de un .profile sin plataforma o sin host (1.22.2: sin plataforma se
    sembraba como Linux64, sin host se saltaba callado) }
  SF_PAS_RESEAT_INCOMPLETO_FMT =
    '%s: its .profile names no %s, so no IDE seat is written for it ' +
    '(nothing is guessed)';
  SF_PAS_RESEAT_ILEGIBLE_FMT =
    '%s: its .profile could not be read (%s), so no IDE seat is written for it';

  SN_PAS_ASIENTO_IDE_LEE_LISTA =
    '[PAS-037] The IDE seat is what the IDE reads for ITS list; the ' +
    '.profile is what paclient, MSBuild and this server use. The IDE ' +
    'loads that list AT STARTUP, so close it and open it again to see ' +
    'them.';

  // Mensajes que estaban en linea en Mcp.Tools.Styles.pas (paso 3c, 27-sep-2026)

  // Mensajes que estaban en linea en Mcp.Tools.Vault.pas (paso 3c, 27-sep-2026)
  SR_VAULT_FALTA_PATH_RUTA_RELATIVA =
    '[VAULT-010 INVALID_PARAM] Missing "path" (relative path inside the ' +
    'vault)';

  SR_VAULT_NOTA_MD_VAULT_SOLO_FMT =
    '[VAULT-011 INVALID_PARAM] "%s" is not a .md note. The vault only serves ' +
    'Markdown notes.';

  SR_VAULT_ESTA_CARPETA_EXCLUIDA_BACKUPS_FMT =
    '[VAULT-012 DENIED] "%s" is excluded from the vault (a .bak copy, or ' +
    'inside %s): it is not vault knowledge.';

  SN_VAULT_RESULTADOS_FMT =
    '[VAULT-040] %d result(s)%s:';
  { en target=content, si alguna linea es larga (una fila de una tabla puede tener 3.000 letras, y 50 de ellas
    llenaban el contexto; V2 de la 1.41). %d el tope }
  SN_VAULT_LINEAS_LARGAS_FMT =
    '[VAULT-047] Of a line over %d characters, only the part around the match ("..." marks the cut): ' +
    'vault_read with its number in offset and limit=1 gives it whole.';

  SN_VAULT_SIN_RESULTADOS_RECUERDA_INDICE_FMT =
    '[VAULT-013] No results for "%s" (%s). Remember: the index ' +
    '(vault_read without path) says which notes exist and what they are ' +
    'for.%s';

  SR_VAULT_NOTA_EXISTE_VAULT_LOCALIZALA_FMT =
    '[VAULT-014 NOT_FOUND] The note "%s" does not exist in the vault. ' +
    'Find it with vault_search target=files.';

  SR_VAULT_NOTA_EXISTE_VAULT_APPEND_FMT =
    '[VAULT-015 NOT_FOUND] The note "%s" does not exist. vault_append ' +
    'only appends to existing notes; for a new note use vault_create.';

  SR_VAULT_ANCHOR_APARECE_NOTA_LEE =
    '[VAULT-016 NOT_FOUND] The anchor does not appear in the note. ' +
    'Read the note with vault_read and copy an EXACT fragment of it.';

  SR_VAULT_ANCHOR_APARECE_VARIAS_VECES =
    '[VAULT-017 INVALID_PARAM] The anchor appears SEVERAL times; use a ' +
    'longer fragment that is unique in the note.';

  { De que momento es la copia de una nota (VAULT-018 y VAULT-025): la carpeta de copias es del
    PROCESO del servidor, compartida por todos los agentes, y una nueva tras 4 h sin escribir en el
    vault (Mcp.Tools.Vault.VaultBackup). Decian "this session's first change": A14 de la auditoria
    externa de la 1.35. }
  SF_VAULT_COPIA_PREVIA =
    'the note before its first change in the server''s backup window - shared by every ' +
    'agent, a new one after 4 h without vault writes - not just before this one';

  SK_VAULT_ANADIDO_COPIA_PREVIA_FMT =
    '[VAULT-018] ADDED to %s (%s). Backup copy (' + SF_VAULT_COPIA_PREVIA + ') in %s.';

  SR_VAULT_FALTA_CONTENT_NOTA_NUEVA =
    '[VAULT-019 INVALID_PARAM] Missing "content" (the new note cannot be ' +
    'empty)';

  SR_VAULT_NOTA_EXISTE_VAULT_CREATE_FMT =
    '[VAULT-020 DENIED] The note "%s" ALREADY exists. vault_create never ' +
    'overwrites: use vault_append to add, or vault_patch to fix a ' +
    'fragment.';

  SK_VAULT_CREADA_NOTA_RECUERDA_ENLAZARLA_FMT =
    '[VAULT-021] CREATED note %s. Remember to link it with [[wikilinks]] ' +
    'from a note that leads to it (vault_append on that note). MEMORY.md, the ' +
    'root index, is governance (VAULT-009): if the link belongs there, say so ' +
    'in your answer or with delphi_report.';

  SR_VAULT_NOTA_EXISTE_FMT =
    '[VAULT-022 NOT_FOUND] The note "%s" does not exist.';

  SR_VAULT_OLD_TEXT_APARECE_NOTA =
    '[VAULT-023 NOT_FOUND] "old_text" does not appear in the note. ' +
    'Read the note with vault_read and copy the EXACT fragment (the line ' +
    'numbers are NOT part of the text).';

  SR_VAULT_OLD_TEXT_APARECE_VARIAS =
    '[VAULT-024 INVALID_PARAM] "old_text" appears SEVERAL times in the ' +
    'note; widen the fragment until it is unique.';

  SN_VAULT_MODIFICADA_SUSTITUCION_COPIA_PREVIA_FMT =
    '[VAULT-025] MODIFIED %s (1 replacement). Backup copy (' + SF_VAULT_COPIA_PREVIA +
    ') in %s.';

  // Mensajes que estaban en linea en Mcp.Tools.Workspace.pas (paso 3c, 27-sep-2026)
  // (el pattern de delphi_list y el de delphi_search, UN lector desde el
  // 24-oct-2026: search pedia una y list tomaba varias; Opus sobre la 1.22.2, v).
  // %s, el parametro que la trajo: pattern, el exclude de search y el files de
  // build comparten el lector (MascarasDelPatron; informes de Fable, 27-nov-2026)
  SR_WS_PATTERN_DEBE_SER_MASCARA_FMT =
    '[WS-005 INVALID_PARAM] %s takes file-name masks: ONE (*.style, ' +
    '*.ini, MyApp*.rc) or several separated by ";" (*.pas;*.dfm) - a file ' +
    'name with * and ?, no folder: \ / : < > | " do not go in a mask.';

  SR_WS_PATTERN_ADMITE_LLAVES_EXPANSION_FMT =
    '[WS-006 INVALID_PARAM] %s does not accept braces {a,b} (shell ' +
    'expansion). Use ONE mask (*.pas) or several separated by ";" ' +
    '(*.pas;*.dfm).';

  SR_GIT_ADD_NEEDS_PATHS =
    '[GIT-022 INVALID_PARAM] add needs "paths": the files or folders to ' +
    'stage (["."] = everything), or action=update for every tracked file that changed.';

  SR_GIT_CLONE_NEEDS_REPOSITORY_URL =
    '[GIT-023 INVALID_PARAM] Clone needs the repository URL in the ' +
    '"message" parameter (the destination directory is "repo")';

  SR_GIT_CONFIG_ONLY_ACCEPTS_USER =
    '[GIT-024 INVALID_PARAM] config only accepts name=user.name or ' +
    'name=user.email (the value goes in "message"; without it, the ' +
    'current value is read)';

  SR_WS_RUTA_ARTEFACTOS_IDE_HISTORY =
    '[WS-007 DENIED] Path of IDE artifacts (__history, ' +
    '__recovery, Win32, dcu...): nothing is uploaded there.';

  // Mensajes que estaban en linea en UTrayMain.pas (paso 3c, 27-sep-2026)
  SL_SYS_MCP_SERVER_LISTENING_FMT =
    'MCP server listening on %s (%s v%s)';

  SL_SYS_TRAY_ICON_SERVER_RUNNING =
    'Tray icon = server running. Double-click it for this log.';

  // Mensajes que estaban en linea en Mcp.Tools.Vault.pas (paso 3c a mano, 27-sep-2026)
  SR_VAULT_NO_PUDO_LEER_NOTA_FMT =
    '[VAULT-026 INTERNAL] Could not read the note (%s)';

  SR_VAULT_FALTA_PATTERN =
    '[VAULT-027 INVALID_PARAM] Missing "pattern"';

  SR_VAULT_SUBCARPETA_NO_EXISTE_FMT =
    '[VAULT-028 NOT_FOUND] The subfolder "%s" does not exist in the vault';

  SR_VAULT_PATTERN_REGEX_INVALIDA_FMT =
    '[VAULT-029 INVALID_PARAM] "pattern" is not a valid regular ' +
    'expression (%s)';

  SR_VAULT_PATTERN_MASCARA_INVALIDA_FMT =
    '[VAULT-042 INVALID_PARAM] "pattern" is not a valid file mask (%s): ' +
    '* and ? are wildcards, [abc] a set of characters.';

  SR_VAULT_FALTA_CONTENT_APPEND =
    '[VAULT-030 INVALID_PARAM] Missing "content"';

  SR_VAULT_FALTA_OLD_TEXT =
    '[VAULT-031 INVALID_PARAM] Missing "old_text"';

  // Mensajes que estaban en linea en Mcp.Vault.Session.pas (paso 3c a mano, 27-sep-2026)
  SN_VAULT_BOOT_NO_PUDO_LEER_FMT =
    '[VAULT-032] (could not read: %s)';

  SN_VAULT_BOOT_NO_TIENE_FMT =
    '[VAULT-033] (this vault has no %s)';

  SN_VAULT_CONTINUA_READ_SIN_PATH =
    '[VAULT-034] (...) Continue with vault_read without path.';

  // Mensajes que estaban en linea en Mcp.Tools.Messages.pas (paso 3c a mano, 27-sep-2026)
  SR_MSGS_COMMAND_READ_CHECK =
    '[MSGS-005 INVALID_PARAM] Command must be read | check';

  // Mensajes que estaban en linea en Mcp.Tools.Report.pas (paso 3c a mano, 27-sep-2026)
  SL_REPORT_DELPHI_REPORT_FROM_FMT =
    'delphi_report: %s (%s) from "%s"';

  // Mensajes que estaban en linea en Mcp.Tools.Workspace.pas (paso 3c a mano, 27-sep-2026)
  { Neutro: lo dicen list y package (una carpeta) y search, cuya raiz es una
    carpeta o UN fichero. "Directory not found" de un fichero que no existia
    (le faltaba una carpeta a la ruta) hizo creer a Flash que search no
    admitia ficheros: tres vueltas (17-oct-2026). }
  SR_WS_DIR_NOT_FOUND_FMT =
    '[WS-008 NOT_FOUND] %s does not exist: there is no folder and no file ' +
    'with that path.' + SF_RUTA_NO_EXISTE_SALIDA;
  { ...y si la ruta cae en la instalacion del IDE o en su biblioteca, lo que el IDE
    SI tiene con ese nombre (Lsp.DesignerMetaGen.NotaDeFuenteParecida; informe del
    arnes de Hermes con qwen3.8-flash-next, 5-dic-2026: 28 WS-008 adivinando el
    fuente). %s = las rutas, separadas por comas }
  SN_WS_FUENTE_PARECIDA_FMT =
    ' [WS-025] The IDE has a file like that here (in its source folders, where the ' +
    'compiler and Ctrl+Click find a unit): %s';

  { El vault del workspace en delphi_workspace (Mcp.Tools.Workspace): las
    instrucciones del servidor lo dicen, pero un cliente con tools diferidas no las
    ensena y en el arnes de Hermes con qwen3.8-flash-next (5-dic-2026) no se uso
    ninguna vez. %s = read-only | read-write }
  SN_WS_VAULT_FMT =
    '[WS-026] This workspace has a knowledge vault (%s): notes with the conventions, ' +
    'patterns and state of each project. Start with vault_read without path (its ' +
    'rules and index), then read only the notes the index points you to.';

  { Una raiz o referencia a la que el servidor no llega AHORA (informe de
    Hermes, 5-oct-2026: una referencia en una letra sin montar salia listada
    como si estuviera, y cada tool contestaba "Directory not found" sin decir
    que no era un error de nombre ni de quien era el arreglo). La negativa la
    da la puerta de cada llamada cuando la LETRA no esta conectada; la lista,
    delphi_workspace. }
  SR_WS_RAIZ_NO_DISPONIBLE_FMT =
    '[WS-022 DENIED] %s is a root of this workspace, but the server ' +
    'cannot reach it right now: %s. It is not a typo and no tool can fix ' +
    'it - it is the operator''s (connect that drive on the server, bring ' +
    'the share back). Until then, work in the roots that are there: %s.';
  { Con su barra: "Z:\" es la forma que el enmascarador de salida convierte
    en srvz:\; la letra suelta delante de un espacio la deja, a proposito
    ("opcion C: haz esto"), y salia la letra REAL (medido con la bateria). }
  SF_WS_LETRA_NO_CONECTADA_FMT =
    'drive %s:\ is not connected on the server';
  SF_WS_CARPETA_RAIZ_NO_EXISTE =
    'its folder does not exist';
  SF_WS_NINGUNA_RAIZ_DISPONIBLE =
    'none - ask the operator';
  SN_WS_RAICES_NO_DISPONIBLES =
    '[WS-023] These roots are declared, but the server cannot reach them ' +
    'right now (the reason is next to each): calls on them fail, and it ' +
    'is not a typo - only the operator can bring them back. Work in the ' +
    'other roots; this list shows them until they are back.';

  SR_WS_EMPTY_QUERY =
    '[WS-009 INVALID_PARAM] Empty query';

  SN_WS_SIZE_DATE_UNAVAILABLE =
    '[WS-010] size/date unavailable (path too long?)';

  SR_GIT_MISSING_REPO =
    '[GIT-025 INVALID_PARAM] Missing repo';

  SR_GIT_DIR_NOT_FOUND_FMT =
    '[GIT-026 NOT_FOUND] Directory not found: %s.' + SF_RUTA_NO_EXISTE_SALIDA;

  { init no crea la carpeta: solo clone crea su destino (Hermes, 1.18.0). }
  SN_GIT_INIT_NO_CREA =
    ' [GIT-064] init does not create the folder (clone and worktree add ' +
    'create theirs): writing a first file there creates it (delphi_create, ' +
    'delphi_textedit create=true, delphi_upload); then init.';

  SR_GIT_COMMIT_NEEDS_MESSAGE =
    '[GIT-028 INVALID_PARAM] Commit needs the "message" parameter';

  { commit con paths, ANTES de tocar el indice (D6 de los revisores de la 1.33): lo
    que haria fallar su add o su commit. %s = la nota GIT-078 con cada ignorado y su
    regla (check-ignore) }
  SR_GIT_COMMIT_RUTAS_IGNORADAS_FMT =
    '[GIT-098 DENIED] commit with paths: nothing was staged or committed. %s';
  SR_GIT_COMMIT_RUTAS_EN_MERGE =
    '[GIT-099 DENIED] commit with paths: a merge is in progress, and git does ' +
    'not commit part of one. Nothing was staged: finish the merge with a ' +
    'commit without paths (it takes what add staged), or undo it with ' +
    'command=merge action=abort.';

  SR_GIT_CLONE_URLS_ACCEPTED =
    '[GIT-029 INVALID_PARAM] Only https/http/git/ssh URLs are accepted ' +
    'for clone';

  SR_GIT_SHELL_METACHARS_URL =
    '[GIT-030 INVALID_PARAM] Shell metacharacters are not allowed in the ' +
    'URL';

  SR_GIT_URL_NOT_ALLOWED =
    '[GIT-031 INVALID_PARAM] That URL is not allowed';

  SR_GIT_YA_ES_REPOSITORIO_FMT =
    '[GIT-032 DENIED] "%s" is already a git repository. Use pull ' +
    'to update it, or clone into another folder.';

  { config sin valor lee el que hay; una clave que no esta es esto, no un
    fallo (1.21.1: se negaba con GIT-033 y no se podia leer). }
  SN_GIT_CONFIG_SIN_VALOR_FMT =
    '[GIT-079] %s is not set: no git config this repository reads has it ' +
    '(that is what exit=1 with no output means for a read). A commit here ' +
    'would stop with "Author identity unknown": set it with command=config ' +
    'name=%s message=<value>.';
  { ...y la que esta dice DE DONDE viene, como lo dice git (--show-scope): se
    leia el valor sin saber si era del repo o de la cuenta del servidor (P8
    de la 1.29.1, Hermes 8-nov). %0:s la clave, %1:s el valor, %2:s el
    ambito tal como lo nombra git (local, global, system...) }
  SN_GIT_CONFIG_VALOR_FMT =
    '[GIT-088] %0:s = %1:s, from the %2:s git config (local = this ' +
    'repository''s own; global = the server account''s, for every repository ' +
    'without its own). command=config with message= writes the local one.';
  { ...y la que se fija va al config de ESTE repositorio (lo que hace git
    config sin --global), y la global no se toca }
  SN_GIT_CONFIG_FIJADO_FMT =
    '[GIT-089] %s is now set in this repository''s own git config (local): ' +
    'commits here use it. The server account''s global value, if any, is ' +
    'untouched.';

  { Un parametro que no es del comando: commit con path hacia un commit de
    TODO el indice, no de ese fichero (octava revision). }
  SR_GIT_NO_VA_CON_COMANDO_FMT =
    '[GIT-038 INVALID_PARAM] "%s" does not go with command=%s (it would ' +
    'be ignored). Nothing was done: %s takes %s.';
  { detras de GIT-038 cuando branch trae lo de crear una rama: branch solo
    lista, y Hermes tropezo tres veces antes de dar con switch (V133 de la
    1.23.1) }
  SF_GIT_RAMA_NUEVA =
    ' A NEW branch is command=switch create=true branch=<name> (it creates ' +
    'the branch and moves to it); command=branch only lists them.';

  SR_GIT_UNKNOWN_COMMAND_FMT =
    '[GIT-034 INVALID_PARAM] Unknown command "%s". Allowed: status | ' +
    'diff | log | show | branch | switch | merge | stash | add | commit ' +
    '| init | push | tag | config | clone | pull | fetch | ls-remote | worktree | restore | untrack';

  { Una carpeta que no esta en un repo: lo dice git (con LC_ALL=C, GitCorre); el ultimo %s,
    que hacer: los repos que hay DEBAJO si los hay (SF_GIT_REPOS_DEBAJO_FMT), si no init/clone }
  SR_GIT_NO_ES_REPO_FMT =
    '[GIT-082 NOT_FOUND] %s is not inside a git repository (git: "%s"). %s';
  SF_GIT_NO_ES_REPO_INIT =
    'Nothing was done: command=init makes one there, clone brings one.';
  { los repos justo debajo (ReposDebajo, 1.33): mandado a init, el modelo creaba un repo NUEVO
    encima del que buscaba (banco de descripciones, 9-dic-2026: 2 de 3 intentos) }
  SF_GIT_REPOS_DEBAJO_FMT =
    'The folders below it that ARE repositories: %s. Nothing was done: pass one as repo ' +
    '(repo=%s). command=init would make a NEW repository here, above them.';

  SR_GIT_EXIT_FMT =
    '[GIT-036 DENIED] exit=%d - git ended with an error; its own answer ' +
    'follows and says why. A command that fails can still have changed ' +
    'the working tree (a merge or a stash pop with conflicts): look at ' +
    'git status before repeating it.'#10 +
    '%s';

  { Un servidor SIN git: git.exe no esta en el PATH con el que arranco el
    proceso (RutaDeGit, el UNICO sitio donde se busca desde la 1.19.0; antes
    CreateProcess lo buscaba por su nombre y la llamada acababa en SYS-006
    "CreateProcess failed (2)", que no decia ni que falta ni de quien es el
    arreglo: medido el 30-sep-2026 en una maquina sin git, init y status).
    INTERNAL: al servidor le falta una pieza. NO dice que la llamada este
    bien: sale en la primera pregunta a git, antes de las reglas de cada
    comando (un commit sin mensaje lo recibe igual). Ni que baste reiniciar:
    solo que un proceso no ve un PATH posterior a su arranque (revision de la
    1.8.1). El %s es el detalle: no esta en el PATH, o estaba y no arranco. }
  SR_GIT_NO_HAY_GIT_FMT =
    '[GIT-050 INTERNAL] This server has no git: %s, so no delphi_git ' +
    'command can run here. It does not depend on your call, and repeating ' +
    'it will not help: git has to be installed on the server machine, in ' +
    'the PATH the server process starts with - the only place it is looked ' +
    'for, never the folder the server happens to run in (a running process ' +
    'keeps the PATH it was started with). Everything that is not delphi_git ' +
    'works as usual.';

  SF_GIT_SIN_GIT_EN_PATH =
    'git.exe is not in the PATH the server process started with (a copy in ' +
    'a folder this session can write does not count)';

  // lo que esta sesion no puede hacer con lo de detras de un enlace (GIT-076)
  SF_GIT_ENLACE_LEER = 'read';
  SF_GIT_ENLACE_ESCRIBIR = 'write';

  SF_GIT_GIT_NO_ARRANCA_FMT =
    'Windows could not launch the git.exe found in that PATH (error %d)';

  { El repo no puede activar programas ni esconderlos en includes locales. }
  SR_GIT_CONFIG_PROGRAMA_FMT =
    '[GIT-051 DENIED] Repository configuration key "%s" ' +
    'is not admitted by this server. The requested operation was not completed. ' +
    'Remove this local setting before using delphi_git; its value is never shown.';
  // Un branch.<b>.remote o .pushremote que no nombra un remoto del repo (ni '.'): git lo toma
  // por una direccion, y un push o un fetch sin remoto iba alli sin pasar por la puerta de los
  // remotos (L2 de la revision 3 de la 1.35). %s = la clave (el valor no sale)
  SR_GIT_CONFIG_DESTINO_FMT =
    '[GIT-101 DENIED] Repository configuration key "%s" names neither a remote of ' +
    'this repository nor ".": a push or a fetch without a remote would go straight to ' +
    'that address, past the check every remote gets. Point it at a remote, or remove ' +
    'it. Nothing was done; its value is never shown.';
  // Un remoto CARPETA con un '=' en su nombre: su receive-pack sin hooks va en un -c que git
  // parte por el primer '=' (S3 de la revision 3 de la 1.35). %s = el remoto
  SR_GIT_REMOTO_CARPETA_IGUAL_FMT =
    '[GIT-102 DENIED] The remote "%s" is a folder and its name has an "=": the server ' +
    'cannot run the receiving side of that repository without its hooks under that ' +
    'name. Use a remote whose name has no "=". Nothing was done.';
  // ...y uno cuyo repo tiene en SU configuracion algo que la lista blanca no admite: su
  // receive-pack la lee y corre lo que diga (S4). %s = el remoto y el motivo, que nombra la clave
  SR_GIT_REMOTO_CARPETA_CONFIG_FMT =
    '[GIT-103 DENIED] The remote "%s" is a folder, and git runs the receiving side of ' +
    'that repository with its own configuration, which this server does not admit: ' +
    '%s Nothing was done.';
  // ...y una CARPETA de remoto que no es un repo ella misma: git -C sube al de arriba y su
  // receive-pack no, abre la carpeta o "<carpeta>.git" (4S4 de la ronda 4 de la 1.35). %s = la
  // orden, la carpeta
  SR_GIT_REMOTO_NO_ES_REPO_FMT =
    '[GIT-104 DENIED] A remote of this %s points at the folder %s, which is not a ' +
    'repository itself: git would open another one for it (the "<folder>.git" beside it), ' +
    'not the one checked. Point the remote at the repository''s own folder. Nothing was done.';
  // ...y los remotos a la antigua, ficheros de $GIT_DIR/remotes o $GIT_DIR/branches: git los usa y no
  // salen en su configuracion ni en 'git remote' (5S4 de la ronda 5 de la 1.35). %s = la orden, la carpeta
  SR_GIT_REMOTOS_A_LA_ANTIGUA_FMT =
    '[GIT-105 DENIED] This repository defines remotes the old way, in files of its "%1:s" ' +
    'folder: git uses them for %0:s without them showing in its configuration or in "git ' +
    'remote", so this server cannot check them, and no tool here can move or remove them (they ' +
    'are repository metadata). Ask the operator to move them to the configuration. Nothing was done.';
  { una orden de red en un repositorio sin ningun remoto, sin nombrar uno: llegaba a git, que aconseja "git remote
    add" y otras cosas que esta tool no hace, y fetch decia "done" sin hacer nada (los tests de cliente de Sonnet
    y de Fable sobre la 1.38, 25-dic-2026). %s = la orden }
  SR_GIT_SIN_REMOTOS_FMT =
    '[GIT-106 NOT_FOUND] This repository has no remotes, so %s has nowhere to go. This tool does not add ' +
    'remotes: a clone brings its own, and the operator configures the others. Nothing was done.';

  SR_GUARD_GIT_METADATA_FMT =
    '[GUARD-033 DENIED] "%s" is Git metadata (.git), or contains it. ' +
    'Only delphi_git may access repository metadata; file tools cannot read, ' +
    'write or copy it, including through links. A whole repository folder ' +
    'may move, be copied or go to recoverable trash inside the workspace, ' +
    'provided its git stays inside it and its metadata links stay inside the ' +
    'allowed locations.';

  { Una carpeta que Windows no deja listar (EntradasDeCarpeta, Lsp.Guard): la
    RTL la daba por VACIA, y la puerta de los metadatos la pasaba; luego la
    copia la copiaba vacia y la purga borraba a medias (2g de la 1.18.x).
    %s = la carpeta, %s = lo que dijo Windows. }
  SR_GUARD_CARPETA_ILEGIBLE_FMT =
    '[GUARD-040 DENIED] The folder "%s" cannot be listed (%s), so what it ' +
    'holds cannot be checked: an operation on a tree that contains it is ' +
    'refused rather than done blind, and nothing was changed. Its ' +
    'permissions are the operator''s to fix.';
  { las carpetas que un recorrido que LEE no miro (GUARD-040, GUARD-049): lo que no se mira se
    dice (W18 de la 1.35; antes se callaba). [cuantas, sus negativas separadas por " | "] }
  SN_RECORRIDO_CARPETAS_SALTADAS_FMT =
    '[LIST-019] %d folder(s) of the tree this call walked (for files, or for the ' +
    'projects of a unit) were not looked into, and nothing under them is ' +
    'counted here: %s';
  { ...cada una con su causa, en palabras que valen para quien lee y para quien escribe: la nota la
    pone el filtro de salida de TODAS las tools, y la negativa entera de la carpeta ("DENIED...
    Nothing was changed") se leia como un fallo detras de un exito (revisor del paisaje de la 1.35) }
  // [la carpeta, el id de su negativa como texto (un trozo no lleva etiqueta: test_catalogo)]
  SF_RECORRIDO_SALTADA_DISTINGUE_FMT = '%0:s (%1:s: it tells upper and lower case apart)';
  SF_RECORRIDO_SALTADA_ILEGIBLE_FMT = '%0:s (%1:s: it cannot be listed)';
  { una carpeta que distingue mayusculas, dentro de una raiz o en un recorrido (W18 de
    la 1.35, David: "la a"; el juez es Windows, Lsp.Rutas.MayusculasDeCarpeta).
    [lo que se pidio, la carpeta que distingue (la misma en un recorrido)] }
  SR_GUARD_DISTINGUE_MAYUSCULAS_FMT =
    '[GUARD-049 DENIED] "%0:s" is in "%1:s", a folder that tells upper and ' +
    'lower case apart (Windows'' case sensitivity per folder, as WSL sets ' +
    'it): there two names may differ only in case, and this server compares ' +
    'paths without case, so it neither reads nor writes inside it. Nothing ' +
    'was changed. Turning it off is the operator''s (fsutil file ' +
    'setCaseSensitiveInfo "<folder>" disable).';

  { LA PUERTA DE LEER/ESCRIBIR (Lsp.Patch, decisions/puertas-diseno-2026-10-09):
    el fichero no esta en ninguno de los lugares que esa operacion puede tocar.
    %s = el fichero, %s = los lugares (SF_LUGAR_*, separados por comas). }
  SR_GUARD_FUERA_DE_LUGARES_FMT =
    '[GUARD-034 DENIED] %s is outside the places the server may use for ' +
    'this (%s). It is judged where it really lies: a junction or symbolic ' +
    'link on the way - or, to write or delete, the file itself being one - ' +
    'takes it outside. Nothing was read or written.';
  SR_BORRA_JAULA_FMT =
    '[GUARD-035 DENIED] %s is a file of the workspace: there a file goes ' +
    'to its trash (delphi_delete), never through the delete of the server''s ' +
    'own places. Nothing was deleted.';
  SF_LUGAR_IDE =
    'the IDE''s own folders: its installation, its BDS data folder, its SDK ' +
    'folder and the sysroot of every SDK it has registered';
  SF_LUGAR_IDE_ESCRIBIR =
    'the IDE''s data folder, its SDK folder and the sysroots its SDK Manager ' +
    'registers (never its installation)';
  SF_LUGAR_CASA =
    'the server''s own folders: its cache, the agents'' mailboxes and the reports';
  SF_LUGAR_TEMPORAL =
    'the server''s temporary folder';
  SF_LUGAR_VAULT =
    'the vault';
  SF_LUGAR_BIBLIOTECA =
    'the IDE''s library: its installation, its GetIt catalogs and its ' +
    'Library Search Path (read only)';
  SF_LUGAR_ENTREGABLES =
    'the server''s own capture folder, with no link on the way';

  { El endpoint LFS no es una clave local que el agente tenga que quitar. }
  SR_GIT_LFS_ENDPOINT_FMT =
    '[GIT-061 DENIED] The LFS endpoint for remote "%s" is not allowed. ' +
    'Network endpoints are decided by the operator''s GitRemotes; directory ' +
    'endpoints must stay in the allowed workspace locations. The endpoint ' +
    'value is never shown.';

  SR_GIT_CONFIG_NO_VERIFICABLE =
    '[GIT-052 DENIED] The local repository configuration could not be ' +
    'verified. The requested operation was not completed. Repair the repository ' +
    'configuration before repeating the call.';

  SL_GIT_NETWORK_FMT =
    'delphi_git: NETWORK %s repo=%s %s';

  SN_GIT_PISTA_CONFIGURA_IDENTIDAD =
    '[GIT-035] Hint: set the repo identity and repeat: delphi_git ' +
    'command=config name=user.name message=<name> and then ' +
    'command=config name=user.email message=<email>.';
  { git que no se fia del dueno de la carpeta ("detected dubious ownership",
    tipico de un recurso de red o un NAS): su propio consejo es un git config
    --global que ninguna tool puede ejecutar, y el agente se quedaba ahi
    (Hermes, 5-oct-2026, en el NAS de la VM). }
  SN_GIT_PISTA_PROPIEDAD_DUDOSA =
    '[GIT-057] git refuses this repository because its folder belongs to ' +
    'another account than the one this server runs as (usual on a network ' +
    'share or a NAS). The fix is the OPERATOR''s, on the server: the ' +
    'safe.directory line git printed above, in the GLOBAL git config of ' +
    'the server''s account. No tool writes that setting - it lives outside ' +
    'the workspace, and command=config only reads or sets user.name/user.email of ' +
    'the repo - so ask the operator (delphi_report) and work in another ' +
    'repository meanwhile.';

  SN_WS_READONLY_TERRITORY =
    '[WS-011] Read-only territory: RTL/VCL/FMX sources, installed ' +
    'components and SDKs. Reading tools may enter it; writing tools ' +
    'never can.';

  SR_WS_NO_ROOT_GIVEN =
    '[WS-012 INVALID_PARAM] No root given and no workspace roots ' +
    'configured. Pass "root", or configure [Workspace.<name>] Roots in ' +
    'settings.ini next to the server exe (or the DELPHI_MCP_ROOTS ' +
    'environment variable).';

  SR_WS_NO_EXISTE_FMT =
    '[WS-013 NOT_FOUND] %s does not exist.' + SF_RUTA_NO_EXISTE_SALIDA;

  SR_WS_OFFSET_NEGATIVO =
    '[WS-014 INVALID_PARAM] Negative offset';

  SR_WS_OFFSET_MAS_ALLA_FINAL_FMT =
    '[WS-015 INVALID_PARAM] offset beyond the end (size=%d)';

  SR_WS_FALLO_COPIA_SEGURIDAD_FMT =
    '[WS-016 DENIED] The copy of the previous content could not be taken, ' +
    'so NOTHING was written (the file is as it was): %s';

  SR_WS_OFFSET_FICHERO_NO_EXISTE =
    '[WS-017 INVALID_PARAM] offset>0 but the file does not exist yet; start ' +
    'with offset=0';

  SR_WS_OFFSET_ENVIA_EN_ORDEN_FMT =
    '[WS-018 INVALID_PARAM] offset %d beyond the current end (size=%d); ' +
    'send the chunks IN ORDER';

  SN_WS_LINUX_EXECUTABLES_FMT =
    '[WS-019] %d Linux executable(s) inside. A zip made on Windows keeps ' +
    'no Unix permissions, so after unzipping on the target they are NOT ' +
    'executable: run chmod +x <file> once (a Deploy through PAServer ' +
    'does not have this problem).';

  SN_WS_FUERA_DEL_PAQUETE_FMT =
    '[WS-024] %d file(s) left out of the zip: what the file tools cannot ' +
    'read - Git metadata (.git) above all, which only delphi_git touches - ' +
    'never goes into a package.';

  SN_WS_DOWNLOAD_WITH_FETCH =
    '[WS-020] download it with delphi_fetch, sha256-verified: a zip over ' +
    '1 MB answers with a download link (one curl) and no inline base64, ' +
    'a smaller one comes inline - do NOT set maxbytes';

  // Mensajes que estaban en linea en Mcp.Tools.DelphiLsp.pas (paso 3c a mano, 27-sep-2026)
  SN_LSP_NO_SETTINGS_WARNING =
    ' [LSP-021] [warning: no .dproj serves this file - none in its folder ' +
    'or above, and none near that lists it or has its folder in the search ' +
    'path -, so semantic answers may be null. Put it in a project ' +
    '(delphi_config add-unit, or add-searchpath to its folder) or create ' +
    'one (delphi_create).]';

  { Lo que el proyecto le haria ver al motor FUERA de lo que la sesion puede
    leer (David, 9-oct-2026: "recortar y negar", coherente con LSP-014): las
    carpetas de su search path salen de los ajustes del motor (LSP-037, la
    nota), una definicion que aun cae fuera se niega (LSP-038) y completion y
    signature, que contestan nombres sin decir de donde, se niegan si el .dpr
    nombra units de fuera (LSP-039). Medido el 9-oct: completion daba el VALOR
    de una constante de fuera, hover su firma y su ruta. }
  SN_LSP_RECORTE_FMT =
    ' [LSP-037] %d folder(s) of this project''s search path are outside ' +
    'what this session may read: the engine does not see them, so their ' +
    'units read here as not found (diagnostics) and their symbols get no ' +
    'answer. delphi_build compiles the project as it is. To work with those ' +
    'units, bring them into the workspace or ask the operator for that root.';
  SR_LSP_DEF_FUERA_FMT =
    '[LSP-038 DENIED] "%s" resolves to a definition OUTSIDE this workspace ' +
    '(a unit this session may not read), so I do not show where it is nor ' +
    'what it declares - the same rule as delphi_references (LSP-014). Two ' +
    'things cause it: a unit the project''s .dpr names with a path outside ' +
    'the roots (bring that unit into the workspace or take it out of the ' +
    'project), or an UNCONFIGURED unit (no .dproj serves it: none lists it ' +
    'or has its folder in the search path), which the engine resolves against ' +
    'another unit with the same name that it indexed before (put it in its ' +
    'project: delphi_config add-unit or add-searchpath).';
  SR_LSP_NOMBRES_FUERA_FMT =
    '[LSP-039 DENIED] This project''s .dpr names units OUTSIDE this workspace ' +
    '(%s). %s answers names without saying where they come from, so it could ' +
    'list what those units declare, and I do not answer it for this project - ' +
    'the same rule as delphi_references (LSP-014). Bring those units into the ' +
    'workspace or take them out of the project.';

  { %0:s la directiva, %1:s el fichero que la lleva, %2:s la tool }
  SR_LSP_INCLUDE_FUERA_FMT =
    '[LSP-065 DENIED] The %0:s directive of %1:s brings in a file OUTSIDE what this session may read - or one whose ' +
    'place cannot be verified -, and %2:s answers names and values without saying where they come from: it could ' +
    'show what that file has, so I do not answer it here (delphi_build refuses it too, and says which of the two ' +
    'it is). Bring that file into the workspace, or take the directive out.';

  SR_LSP_ERROR_FMT =
    '[LSP-022 INTERNAL] LSP error: %s';

  { El motor revento (-32603) con un fichero SIN proyecto al lado: medido el
    8-oct-2026, DelphiLSP fuera de un proyecto no resuelve TArray<string> y
    cae con dos sobrecargas de igual aridad que solo difieren en eso; junto
    a su .dproj contesta. Se dice; reintentar es cosa del agente. }
  SN_LSP_HINT_SIN_PROYECTO =
    ' [LSP-036] [hint: the engine failed on this file OUTSIDE a project; ' +
    'next to its .dproj it usually answers]';
  { ...y CON proyecto: medido el 5-dic-2026 (S6 de la 1.32, test completo de Hermes
    con qwen4-35b), tres peticiones a la vez sobre un proyecto que el motor acababa
    de cargar - una de las tres reventaba, en posiciones buenas; sola, o con el
    motor ya caliente, contestaban. No es la posicion: la pista de LSP-023 la culpaba }
  SN_LSP_HINT_MOTOR_CARGANDO =
    ' [LSP-056] [hint: the engine failed inside (-32603). Measured: several ' +
    'requests at once on a project it had just loaded made one fail (three times out of ' +
    'three), and the same call ' +
    'alone answered - try it once more; failing again at the same place, look at the ' +
    'position]';

  SN_LSP_NULL_SIGNATURE_NOTE =
    '[LSP-052] null - the engine has no signature there. It is not an error: the ' +
    'position must be INSIDE the parentheses of a call, right after ( or , (its index + 1; on the ( itself, or on the ' +
    'name of the routine, there is none), and delphi_hover gives its declaration. ' +
    'Lines are 0-BASED here and 1-based in delphi_read, so line N of a read is N-1 ' +
    'here. If the position is right, the file may have no project configuration ' +
    '(the warning next to this says so, if it appears).';

  { ...y que hay en esa posicion, con la "|" donde cae (Lsp.Listas.LineaConCursor):
    el agente contaba mal las columnas y LSP-052 no se lo ensenaba (menor del test
    completo de Hermes con qwen4-35b, 1.32). [line, character, la linea marcada] }
  SF_LSP_DONDE_CAE_FMT =
    ' Line %d, character %d falls at the "|": %s';

  SN_LSP_HINT_INSIDE_CALL =
    ' [LSP-023] [hint: the position must be INSIDE the call parentheses, ' +
    'right after ( or ,]';

  { Un enlace del motor en un hover, como ruta de la casa (1.22.2): el texto
    del enlace, la ruta y, si la trae, la linea (1-based, la de delphi_read) }
  SF_LSP_ENLACE_CON_LINEA_FMT = '%s (%s, line %s)';
  SF_LSP_ENLACE_FMT = '%s (%s)';
  { el hover del motor era de OTRA declaracion del mismo nombre (Mcp.Tools.DelphiLsp.HoverDeLaDeAqui): %d, su linea }
  SN_HOVER_DE_OTRA_DECLARACION_FMT =
    '[LSP-067] The engine describes here the declaration of line %d, another one of the same name. This one is ' +
    'declared on the line above, shown as it is written in the source.';

  { Lo mismo que dice la descripcion (SD_LSP_HOVER): en una declaracion PUEDE
    dar null. Decia "only answers on usages, not on declarations" y era falso:
    sobre la declaracion de un tipo contesta (C8 de la 1.29.2, Hermes y medido
    el 14-nov-2026) }
  SN_LSP_HINT_HOVER_USAGES =
    ' [LSP-024] [hint: hover answers on usages; on a declaration it may ' +
    'return null - ask at a usage]';

  // Mensajes que estaban en linea en Mcp.Tools.Designer.pas (paso 3c a mano, 27-sep-2026)
  // Mensajes que estaban en linea en Mcp.Tools.Styles.pas (paso 3c a mano, 27-sep-2026)
  SR_STYLE_BRCC_NO_ENCONTRADO_FMT =
    '[STYLE-028 INTERNAL] brcc32.exe (the resource compiler of RAD ' +
    'Studio) is not in %s: the installation on this server is ' +
    'incomplete. Tell the operator with delphi_report.';
  { ...y el que hay esta donde la sesion escribe: no se lanza, aunque corra en
    el contenedor (ProgramaFueraDelAgente, como paclient, adb y DelphiLSP.exe;
    revisor del paisaje de la 1.27). %s = su ruta }
  SR_STYLE_BRCC_DONDE_ESCRIBE_FMT =
    '[STYLE-068 DENIED] The brcc32.exe this server would run (%s) is in a ' +
    'folder this session can write, so it is not run. The operator keeps the ' +
    'RAD Studio installation outside the workspace roots. Nothing was ' +
    'converted or compiled.';

  SR_STYLES_BUILD_CONVERT_FMT =
    '[STYLE-039 DENIED] %d of %d styles did not convert ' +
    '(converted[].error says why): the .rc was not compiled, so nothing ' +
    'new is embedded until they do.';
  { build de un estilo que FMX no puede CARGAR: el juez (IgnoradoPorFmx) va antes del conversor,
    que de un texto que no es un .style sacaba un contenedor VACIO y ok:true, donde lint y STYLE-055
    prometen que build lo niega (Haiku sobre la r9 de la 1.38). %s = el error del lector de FMX }
  SR_STYLES_BUILD_NO_CARGA_FMT =
    '[STYLE-091 DENIED] FMX cannot load it (%s), so it was not converted: the app ' +
    'would get nothing from it. Fix the text .style; lint says the same in ' +
    'fmxCannotLoad.';

  SR_STYLES_BUILD_RC_FMT =
    '[STYLE-040 DENIED] %s did not compile, so there is no new .res to ' +
    'embed. brcc32 said:'#10 +
    '%s';

  SR_STYLES_RC_CONTENEDOR_FMT =
    '[STYLE-044 INTERNAL] I could not prepare the Windows container the ' +
    'resource compiler runs in (code %s: %s), so the .rc was NOT ' +
    'compiled: brcc32 never runs outside one. It is a problem of this ' +
    'server, not of your styles; tell the operator with delphi_report.';

  SR_STYLES_RC_TIEMPO =
    '[STYLE-045 INTERNAL] The resource compiler took too long and was ' +
    'stopped, so there is no new .res. If it happens again, tell the operator.';

  SR_STYLE_COMMAND_DEBE_SER =
    '[STYLE-029 INVALID_PARAM] Command must be view | get | set | clone ' +
    '| delete | insert | lint | build';

  // Mensajes que estaban en linea en Mcp.Tools.Config.pas (paso 3c a mano, 27-sep-2026)
  SR_CFG_SECTION_DEBE_SER_SUMMARY =
    '[CFG-085 INVALID_PARAM] Section must be summary | platforms | ' +
    'searchpaths | deploy | units | all';

  SK_CFG_ANADIDA_PLATAFORMA_DPROJ_FMT =
    '[CFG-086] ADDED platform %s to the .dproj (<Platforms> block). The ' +
    'IDE will fill in its PropertyGroups when it opens the project; for ' +
    'a simple project MSBuild already builds it. Verify with ' +
    'delphi_build {platform:"%s"}. If it needs PAServer, set up the ' +
    'profile with delphi_paserver.';

  SR_CFG_NO_ENCUENTRO_PROPERTYGROUP_BASE =
    '[CFG-087 DENIED] The base PropertyGroup ("$(Base)") of the ' +
    '.dproj was not found; open the project once in the IDE and retry.';

  SR_CFG_NO_PUDE_GENERAR_MANIFIESTO_FMT =
    '[CFG-089 INTERNAL] Could not generate the deployment manifest: ' +
    '%s';

  SR_CFG_NO_EXISTE_NO_PUDO_GENERAR_FMT =
    '[CFG-090 NOT_FOUND] %s does not exist and could not be generated.';

  SR_CFG_QUEDO_INCONSISTENTE_FMT =
    '[CFG-092 INTERNAL] The .dproj was left inconsistent when ' +
    'removing the previous %s';

  SR_CFG_NO_EXISTE_PROYECTO_FMT =
    '[CFG-094 NOT_FOUND] The project %s does not exist.' + SF_RUTA_NO_EXISTE_SALIDA;

  // Mensajes que estaban en linea en Mcp.Tools.PAServer.pas (paso 3c a mano, 27-sep-2026)
  SN_PAS_LINUX_FETCH_TAR_FMT =
    '[PAS-038] Linux: fetch, then `tar xzf %s && cd PAServer-*` and run ' +
    'it KEEPING STDIN OPEN if headless: `sh -c ''sleep infinity | ' +
    './paserver -port=' + PUERTO_DE_PASERVER + ' -password=<pwd>''` (listens on ' +
    PUERTO_DE_PASERVER + '). ' +
    'Warnings: `./paserver &` with stdin at EOF spins its prompt at ' +
    '100%% CPU (keep the sleep pipe); and -passfile with a plain-text ' +
    'password was rejected on login in the field - pass -password inline ' +
    'instead, and keep the process supervised.';

  SN_PAS_PROFILES_EN_DISCO =
    '[PAS-039] profiles = the .profile files on disk (what paclient, ' +
    'MSBuild and the tools of this server use). ideRegistrySeats = the ' +
    'RemoteProfiles keys in the registry, where the IDE gets ITS list ' +
    'from. If a name is in one and not in the other, that explains what ' +
    'the IDE shows or fails to show. The host of each profile is not ' +
    'listed here: add-profile shows it when the profile is made, and a ' +
    'desktop refusal (RUN-020) names it.';

  SN_PAS_NO_CONNECTION_PROFILES_SDKS =
    '[PAS-040] No connection profiles or SDKs yet. They are created ' +
    'against a running PAServer on the target machine.';

  SR_PAS_PACLIENT_EXIT_FMT =
    '[PAS-041 INTERNAL] Paclient exit %d: %s';

  SR_PAS_NO_PUDE_BORRAR_PERFIL_FMT =
    '[PAS-042 INTERNAL] Could not delete the profile: %s';

  SN_PAS_TAMBIEN_CARPETA_VACIA_SDKS =
    ' [PAS-043] Also its empty folder in SDKs.';

  { Lo que el servidor borra o pisa del IDE se copia antes en su cache (la
    puerta de escribir, Lsp.Patch; David, 9-oct-2026). %s = la copia. }
  SN_PAS_COPIA_DEL_IDE_FMT =
    ' [PAS-058] A copy of it was kept first at %s: the server itself never ' +
    'deletes or overwrites a file or a registry key of the IDE without one ' +
    '(what paclient brings into a sysroot is paclient''s).';

  { lo que se borra del registro del IDE se exporta antes (V10). %s = la copia }
  SN_PAS_COPIA_DEL_ASIENTO_FMT =
    ' [PAS-067] Its seat in the IDE (the registry key the IDE lists it ' +
    'from) was exported first to %s: opening that .reg puts it back.';

  { la puerta del registro del IDE (Lsp.RegistroDelIde.EscribeClaveDelIde y
    BorraClaveDelIde): sin copia no se toca. %s = la clave, %s = el motivo }
  SR_IDE_CLAVE_SIN_COPIA_FMT =
    '[PAS-068 INTERNAL] Nothing was changed in the IDE''s registry: I could ' +
    'not export %s first (%s), and without a copy I do not touch it.';

  { ...y la que se exporto pero no se dejo escribir o borrar. %s = la clave }
  SR_IDE_CLAVE_NO_ESCRITA_FMT =
    '[PAS-070 INTERNAL] The IDE''s registry did not let me change %s (if ' +
    'it was there, what it said was exported first).';

  SN_PAS_TOTALFILES_TOTALBYTES_COUNT =
    '[PAS-044] totalFiles/totalBytes count what was copied in THIS run. ' +
    'The pull is incremental: over a sysroot already on disk it brings ' +
    'only what changed on the target, so a small number - or zero, ' +
    '"already up to date" - is the normal answer of a re-run, not an ' +
    'empty SDK.';

  SR_PAS_NO_PUDE_BORRAR_FMT =
    '[PAS-045 INTERNAL] Could not delete %s: %s';

  // Mensajes que estaban en linea en Mcp.Tools.Adb.pas (paso 3c a mano, 27-sep-2026)
  SN_ADB_LOGCAT_VACIO_CONTENGAN_FMT =
    '[ADB-022] (logcat empty: no lines containing "%s")';

  SN_ADB_LOGCAT_VACIO_SIN_LINEAS =
    '[ADB-025] (logcat empty: no lines)';

  SR_ADB_NO_EXISTE_APK_FMT =
    '[ADB-023 NOT_FOUND] The .apk does not exist: %s.' + SF_RUTA_NO_EXISTE_SALIDA;

  SK_ADB_TAP_EN_FMT =
    '[ADB-024] TAP at (%d,%d) %s';

  // Mensajes que estaban en linea en Mcp.Tools.Desktop.pas (paso 3c a mano, 27-sep-2026)
  SN_DESK_COLOCAR_CAPTURA_BAJADA_FMT =
    '[DESK-019] could not place the downloaded capture: %s';

  SN_DESK_MIDE_PIXEL_SOBRE_IMAGEN =
    '[DESK-020] The image is not in this answer: without out=, its download link ' +
    'works once and then it is deleted; with out=, the file is yours (delphi_fetch ' +
    'reads it).';

  // Mensajes que estaban en linea en Lsp.Imagen.pas (paso 3c a mano, 27-sep-2026)
  SN_CAPT_RECORTE_FUERA_CAPTURA_FMT =
    '[CAPT-007] the crop falls outside the capture (%dx%d)';

  { un fallo del servidor, no de lo que pidio el agente: sin resultado en la etiqueta
    salia INVALID_PARAM (24-nov-2026, el "crc error" de un PNG bueno; 1.29.4) }
  SR_CAPT_NO_PUDE_RECORTAR_FMT =
    '[CAPT-008 INTERNAL] could not crop the capture: %s';

  SN_CAPT_NO_PUDE_ESCALAR_FMT =
    '[CAPT-009] could not scale the capture: %s';

  // (1.20) una imagen en linea que no cabe en una respuesta ni en JPEG
  SN_CAPT_NO_CABE_EN_LINEA_FMT =
    '[CAPT-014] the image does not fit in one answer even as JPEG (%d bytes; ' +
    'a client reads at most %d at once): it comes as a file instead';

  SN_CAPT_NO_PUDE_RECODIFICAR_FMT =
    '[CAPT-015] could not re-encode the capture to fit in one answer: %s';

  // Mensajes que estaban en linea en Lsp.Guard.pas (paso 3c a mano, 27-sep-2026)
  SL_GUARD_MISMO_VALOR_TOKEN_FMT =
    SL_MARCA_AVISO +
    ': [Workspace.%s] has the SAME value in Token= and ReadOnlyToken=: ' +
    'there is no telling whether whoever comes in may write. CLOSED ' +
    '(fail closed) until they differ.';

  SL_GUARD_COMPARTEN_UN_TOKEN_FMT =
    SL_MARCA_AVISO +
    ': [Workspace.%s] and [Workspace.%s] share a token (copy-paste): ' +
    'with the same secret there is no telling which jail it opens. BOTH ' +
    'stay CLOSED (fail closed) until each one has its own.';

  SL_GUARD_SECCION_DOS_VECES_CERRADO_FMT =
    SL_MARCA_AVISO +
    ': section [%s] appears TWICE in settings.ini and the ini only reads ' +
    'the first one. That workspace stays CLOSED (fail closed) until ' +
    'there is only one.';

  SL_GUARD_SECCION_DOS_VECES_FUSIONALAS_FMT =
    SL_MARCA_AVISO +
    ': section [%s] appears TWICE in settings.ini and the ini only reads ' +
    'the first one: merge them.';

  SL_GUARD_REPITE_CLAVE_CERRADO_FMT =
    SL_MARCA_AVISO +
    ': [%s] repeats the key %s and the ini only reads the first one. ' +
    'That workspace stays CLOSED (fail closed) until the key appears ' +
    'only once.';

  SL_GUARD_REPITE_CLAVE_IGNORA_FMT =
    SL_MARCA_AVISO +
    ': [%s] repeats the key %s: the ini only reads the first one and the ' +
    'second is silently ignored.';

  SL_GUARD_ROOTS_NO_PARSEA_FMT =
    SL_MARCA_AVISO +
    ': [Workspace.%s] Roots= has no entry that could be loaded: that ' +
    'workspace admits NOBODY (fail closed).';

  { La version de Delphi es del SERVIDOR (David, 5-oct-2026): la de un
    workspace ya no se lee, y se dice al arrancar en vez de callarlo. }
  SL_GUARD_DELPHIVERSION_EN_WORKSPACE_FMT =
    SL_MARCA_AVISO +
    ': [Workspace.%s] DelphiVersion= is no longer read: the Delphi ' +
    'version belongs to the whole server - [Server] DelphiVersion=. For ' +
    'another version, run another server from its own folder.';

  { Las claves RETIRADAS de un workspace: no hacen nada, y el arranque lo dice
    en vez de callarlo (11.1 de la 1.18.0; Lsp.Settings.CLAVES_RETIRADAS). La
    vieja seccion [Security] NO se nombra: desde la 0.98 "ni autentica, ni
    avisa, ni existe" (test_round24 A4b). }
  SL_GUARD_CLAVE_RETIRADA_FMT =
    SL_MARCA_AVISO +
    ': [%s] %s= is no longer read (gone in %s): it does nothing - remove it.';

  { Lo que el settings.ini trae y el servidor no lee, al arranque: el lector
    apunta lo que pregunta (Lsp.Settings.TIniQueApunta, B10 de
    cierre-final-1-29-1). %s la seccion, %d sus claves / %s la seccion, %s la
    clave }
  SL_GUARD_SECCION_NO_SE_LEE_FMT =
    SL_MARCA_AVISO +
    ': section [%s] (%d keys) is not read by this server: it does nothing - a ' +
    'misspelled name, or one this version does not have (docs/CONFIGURATION.md).';
  { Una linea del ini que no es una clave ni sigue a una lista (1.39). %s: la seccion, la clave de encima, y el cierre si
    es una de las que protegen. No dice lo que pone: puede ser un token }
  SL_GUARD_LINEA_SUELTA_FMT =
    SL_MARCA_AVISO +
    ': [%s] has a line below %s= that is NOT read. Only a list goes on in the next line, and only after a ";": ' +
    'Roots=D:\One; and below it D:\Two;D:\Three (the last one needs none).%s';
  SF_GUARD_LINEA_SUELTA_CIERRA =
    ' That key protects: the workspace stays CLOSED (fail closed) until it is written right.';
  SL_GUARD_CLAVE_NO_SE_LEE_FMT =
    SL_MARCA_AVISO +
    ': [%s] %s= is not read by this server: it does nothing - a misspelled ' +
    'name, or one this version does not have (docs/CONFIGURATION.md).';

  { un ajuste de si/no que no es de la gramatica (Lsp.Settings.LeeSiNo):
    %s la clave, %s lo escrito, %s el valor cerrado con que se lee (V110) }
  SL_GUARD_SINO_ILEGIBLE_FMT =
    SL_MARCA_AVISO +
    ': %s=%s is not a yes/no value (1/0, true/false, yes/no, on/off): it is ' +
    'read as %s, the closed side.';

  { [Server] DelphiUpdate= con otra forma que numero.numero: se ignora. }
  SL_GUARD_DELPHIUPDATE_MAL_FMT =
    SL_MARCA_AVISO +
    ': [Server] DelphiUpdate=%s is not an update like 13.1 or 13.2: ' +
    'ignored, as if it were not there.';

  SL_GUARD_SIN_TOKEN_IGNORADA_FMT =
    SL_MARCA_AVISO +
    ': [Workspace.%s] has no Token= and no ReadOnlyToken=: section ' +
    'IGNORED. The key is Token= (AuthToken= also works as an alias).';

  SL_GUARD_WORKSPACE_SIN_PUNTO =
    SL_MARCA_AVISO +
    ': the section [Workspace] (with no dot) NO longer exists and is ' +
    'IGNORED entirely: its Roots, its tokens and its permissions count ' +
    'for nothing. Since v0.98 nothing is global - rename it to ' +
    '[Workspace.<name>] and give it a Token=.';

  SL_GUARD_WORKSPACE_MAL_ESCRITO_FMT =
    SL_MARCA_AVISO +
    ': section [%s] looks like a misspelled workspace and is IGNORED. ' +
    'The format is [Workspace.<name>] (with the dot).';

  { Una entrada de Roots / ReadOnlyRoots / ReadOnlyPaths / VaultPath que el
    cargador dejo fuera: no parsea, o no es una ruta con letra. %s: la clave
    ('[Workspace.X] Roots=', 'DELPHI_MCP_ROOTS') y la entrada como se escribio. }
  SL_GUARD_SITIO_NO_CARGADO_FMT =
    SL_MARCA_AVISO +
    ': %s has an entry that is NOT loaded, %s: it does not parse, or it ' +
    'is not a path with a drive letter. A place is declared by its drive ' +
    'letter (D:\...), never by a network or a device path. For a share, ' +
    'map it to a letter with "reconnect at sign-in" and declare the place ' +
    'by that letter: at startup the server tries to connect it for itself.';

  { ...y la entrada esta escrita en la forma VIRTUAL que ven los agentes
    (srvc:\...): el operador copia lo que le ensena un agente (2ae de la
    1.18.2: en ReadOnlyPaths pasaba por relativa y no protegia nada). }
  SF_GUARD_SITIO_VIRTUAL =
    'It is written in the VIRTUAL form the agents see (srvc:\ is the C:\ ' +
    'of this machine): the settings name a place by its real drive letter.';
  SL_GUARD_PROTECCION_NO_CARGADA_FMT =
    SL_MARCA_AVISO +
    ': %s has an entry that is NOT loaded, %s: it does not parse, or it ' +
    'is not a path with a drive letter (a place is declared by its drive ' +
    'letter, never by a network or a device path). That key says what ' +
    'must not be written, and without the entry it could be: its ' +
    'workspace - or, for an entry of the environment, the local mode of ' +
    'this process - admits NOBODY (fail closed) until the entry is fixed ' +
    'or removed.';

  { Una entrada de ReadOnlyPaths FUERA de todas las raices de su workspace (y
    de sus referencias): se carga, pero para sus agentes ni abre ni protege
    nada. %s: la clave ('[Workspace.X] ReadOnlyPaths=',
    'DELPHI_MCP_READONLY_PATHS'), la entrada ya completa, y la clave que SI
    abre para leer, como se llama alli ('ReadOnlyRoots',
    'DELPHI_MCP_READONLY_ROOTS'). No dice "no la leen": la zona de
    biblioteca se lee igual (primera revision de la 1.9.1). }
  SL_GUARD_SOLO_LECTURA_FUERA_FMT =
    SL_MARCA_AVISO +
    ': %s has an entry outside every root of its workspace, %s. ' +
    'ReadOnlyPaths marks as read-only what is INSIDE the roots: for the ' +
    'agents of that workspace this entry neither opens nor protects ' +
    'anything. To let them read a folder outside their roots, and never ' +
    'write it, the key is %s.';

  // Las letras de red de los sitios declarados, al arrancar (Lsp.NetDrives)
  SL_NET_LETRA_CONECTADA_FMT =
    'Network drive %s: was not connected for this process: connected to %s ' +
    '(this account''s persistent mapping, HKCU\Network\%s) in %d ms.';

  SL_NET_LETRA_YA_CONECTADA_FMT =
    'Network drive %s: was not connected for this process when the server ' +
    'looked, and it is now: something else connected it meanwhile.';

  SL_NET_LETRA_NO_CONECTA_FMT =
    SL_MARCA_AVISO +
    ': network drive %s: is not connected for this process, and connecting ' +
    'it to %s (this account''s persistent mapping, HKCU\Network\%s) failed ' +
    'after %d ms with Windows error %d (%s). Declared on it: %s. %s';

  { ...y lo que sigue, segun el error: solo se reintenta el que dice que la
    red o el recurso no estan. }
  SF_NET_SE_REINTENTA =
    'Windows says the network or the share is not there: the server keeps ' +
    'trying in the background and says here when it connects.';

  SF_NET_NO_SE_REINTENTA =
    'That is not the error of a network that is not there yet, so the ' +
    'server does not try again: fix it and restart the server.';

  SL_NET_LETRA_SIN_MAPEO_FMT =
    SL_MARCA_AVISO +
    ': drive %s: does not exist for this process, and HKCU\Network\%s ' +
    'names no share for it (this account has no persistent network ' +
    'mapping of that letter). Declared on it: %s. A network drive belongs ' +
    'to the logon session that connected it; one mapped with "reconnect ' +
    'at sign-in" is recorded for the account, and at startup the server ' +
    'tries to connect it for itself.';

  SL_NET_SITIO_ENTRA_FMT =
    'Network drive %s: %s is reachable (%d ms).';

  SL_NET_SITIO_NO_ENTRA_FMT =
    SL_MARCA_AVISO +
    ': %s, on network drive %s:, could not be opened: Windows error %d ' +
    '(%s), after %d ms.';

  SL_NET_PLAZO_FMT =
    SL_MARCA_AVISO +
    ': checking the drive letters (%s) of the declared places did not ' +
    'finish in %d s. The startup goes on without waiting for it; the check ' +
    'goes on in the background, and what it finds will be said here.';

  SL_NET_REVISION_FALLO_FMT =
    SL_MARCA_AVISO +
    ': checking the drive letters of the declared places failed: %s: %s';

  SR_GUARD_RUTA_INVALIDA_FMT =
    '[GUARD-011 INVALID_PARAM] Invalid path: %s';

  SR_GUARD_RUTA_VACIA =
    '[GUARD-018 INVALID_PARAM] No path given: the path parameter of this ' +
    'call (path, root, project, dest...) is empty or missing. Pass an ' +
    'absolute path, as delphi_workspace and the listings return it.';

  SR_GUARD_FICHERO_EN_RUTA_FMT =
    '[GUARD-019 INVALID_PARAM] %s cannot be created: %s is a FILE, not a ' +
    'folder. Choose another path.';

  SR_GUARD_FICHERO_EN_CARPETA_SERVIDOR_FMT =
    '[GUARD-020 DENIED] %s is a FILE where the server keeps its own ' +
    'folder (the recoverable copies or its temporary files): nothing can ' +
    'be written next to it until that file is renamed or removed. If ' +
    'your tools cannot, report it (delphi_report).';

  SR_GUARD_RUTA_RELATIVA_FMT =
    '[GUARD-021 INVALID_PARAM] "%s" is a RELATIVE path: this server ' +
    'takes absolute paths, inside its roots (%s). Repeat with the full ' +
    'path.';
  { Lo que el filtro de salida pone en lugar de la casa del servidor
    (<server>, <server-cache>; Lsp.Mascara.CasaEnTexto), vuelto como ruta: es
    un nombre, no una ruta, y la casa no es del agente. Salia GUARD-021 "ruta
    relativa", que invitaba a buscarla en sus raices (revisor del 2ag). }
  SR_GUARD_CASA_DEL_SERVIDOR_FMT =
    '[GUARD-039 DENIED] "%s": <server> and <server-cache> are how answers ' +
    'show the server''s own folders - a name, not a path. They are the ' +
    'server''s, not yours, and no tool reaches them. Your work goes in ' +
    'your roots (%s).';

  { De 233 a 259 caracteres una escritura moria como SYS-009 INTERNAL con las
    carpetas ya creadas (novena revision, R9): la medida, a la entrada. }
  SR_GUARD_RUTA_LARGA_FMT =
    '[GUARD-028 INVALID_PARAM] The path is %d characters long (measured on ' +
    'its long form) and this server writes up to %d (Windows MAX_PATH minus ' +
    'the atomic writer''s temporary suffix). Reading it is fine; to write, ' +
    'use a shorter path.';
  { Una ruta de mas de MAX_PATH: Windows no la abre a este servidor y cada tool
    decia "no existe" con el fichero en el disco (A24 de la 1.29, medido). }
  SR_GUARD_RUTA_QUE_WINDOWS_NO_ABRE_FMT =
    '[GUARD-046 INVALID_PARAM] The path is %d characters long and Windows opens ' +
    'paths of up to %d for this server (MAX_PATH): the file may well be there, but ' +
    'no tool can read or write it. Nothing was done. Use a shorter path: move the ' +
    'file to a shallower folder, or shorten the folder names.';
  { La copia de la papelera que el servidor no podria ni restaurar ni purgar
    (CopiaQueNoSeAbriria, Lsp.Papelera; medido el 3-dic-2026). %s = lo que va a
    la papelera, %s = su ruta mas larga alli, %d = lo que pediria a Windows,
    %d = RUTA_MAX_DE_WINDOWS }
  SR_PAPELERA_COPIA_NO_SE_ABRE_FMT =
    '[GUARD-047 DENIED] Nothing was done: "%s" goes to the trash first (to be ' +
    'restored later), and its copy there would be out of reach of this server. ' +
    'In the trash its longest path, %s, would ask Windows for %d characters (a ' +
    'folder is listed as its path plus \*), and Windows opens up to %d for this ' +
    'server: that copy could be neither restored nor purged. Move it first to a ' +
    'folder with a shorter path (delphi_move), or shorten the names inside it, ' +
    'and repeat.';
  { El sitio antes de copiar o mover (V19; David, 17-oct-2026: "espacio
    suficiente y con margen"): el margen es MARGEN_DISCO_LIBRE (Lsp.Guard). }
  SR_GUARD_SIN_ESPACIO_FMT =
    '[GUARD-044 DENIED] Nothing was written: this needs %d MB on the drive of ' +
    '"%s" and %d MB are free for this account, and the server keeps %d MB ' +
    'free so the disk is not filled for everything else (the service, ' +
    'msbuild, the IDE). Free some space, or copy less.';

  // Mensajes que estaban en linea en Lsp.BuildRunner.pas (paso 3c a mano, 27-sep-2026)
  SL_BUILD_DELPHI_BUILD_REFUSED_FMT =
    'delphi_build: REFUSED "%s" - %s';

  SL_BUILD_DELPHI_BUILD_TARGET_FMT =
    'delphi_build: BUILD "%s" %s/%s target=%s%s%s';

  // Mensajes que estaban en linea en Lsp.Patch.pas (paso 3c a mano, 27-sep-2026)
  SR_EDIT_FICHERO_BINARIO_NUL_FMT =
    '[EDIT-063 DENIED] %s is a BINARY file (NUL byte in the first 64 ' +
    'KB): it cannot be read as numbered text. To download it use ' +
    'delphi_fetch (or the download field of /files).';

  SN_EDIT_RECORTADO_EN_LINEA_FMT =
    '[EDIT-064] ... truncated at line %d of %d. Ask for another range ' +
    'with fromline/toline.';

  // EDIT-066 y EDIT-067 (el content que no se pudo codificar y el CREATED de
  // createunit) se retiraron en la 1.28 (B10), con la creacion de units de
  // delphi_edit.

  SN_EDIT_RESTAURAR_NADA_HECHO_FMT =
    '[EDIT-068] RESTORE %s from %s: NOTHING done yet.'#10 +
    'The copy was taken on %s: it is the FIRST copy of this ' +
    'file that day, and it does not know who has edited the file since. ' +
    'If another agent touched it after that time, restoring takes away ' +
    'THEIR work TOO; to undo precisely use delphi_git (diff, stash). ' +
    'After a rename (delphi_move) the copy is the one the rename took; ' +
    'earlier copies live under the old name.'#10 +
    'These %d lines of the CURRENT file are not in the copy and WILL BE ' +
    'LOST:'#10 +
    '%s'#10 +
    'If you really want to restore, repeat with confirm: true.';

  { cuando se hizo la copia, lo de despues de "taken on" de EDIT-068 }
  SF_EDIT_COPIA_HECHA_HACE_FMT = '%s (%s ago)';
  SF_EDIT_COPIA_HECHA_EL_DIA_FMT = '%s (its disk does not keep the hour)';

  SK_EDIT_RESTAURADO_DESDE_FMT =
    '[EDIT-069] RESTORED %s from %s'#10 +
    '  now: %s'#10 +
    '  NOTE: %d lines you had written are lost. Redo and RE-VERIFY every ' +
    'task on this file.'#10 +
    '  (previous state saved in %s)';

  SR_EDIT_BLOQUE_NO_EMPIEZA_FIRMA_FMT =
    '[EDIT-070 INVALID_PARAM] The block does not start with a routine signature ' +
    '(a comment, or attributes such as [Test], above it are allowed). First ' +
    'useful line: |%s|';

  SR_EDIT_RUTINA_GLOBAL_DE_CLASE_FMT =
    '[EDIT-117 INVALID_PARAM] ''class %s'' is a METHOD of a class, not a ' +
    'global routine: insert="metodo" with inclass=<the class>.';

  SN_EDIT_CABECERA_NO_ANADIDA_FMT =
    '  [EDIT-118] NOTE: your block also carried |%s|, which belongs to the ' +
    'declaration - and the declaration was already in the class and was NOT ' +
    'touched: check that line %d has it (delphi_edit old/new).';

  SR_EDIT_FIRMA_NO_CIERRA_FMT =
    '[EDIT-071 INVALID_PARAM] The signature never closes with '';''. It starts at ' +
    '|%s|';

  SR_EDIT_INSERT_FALLO_MITAD1_FMT =
    '[EDIT-072 DENIED] INSERT method - FAILED in half 1 (declaration in ' +
    'class %s):'#10 +
    '%s';

  SR_EDIT_INSERT_FALLO_IMPLEMENTACION_FMT =
    '[EDIT-073 DENIED] INSERT method - FAILED in the implementation. The ' +
    'declaration already existed; this operation did not write the ' +
    'implementation.'#10 +
    '%s';

  SR_EDIT_INSERT_METODO_DESHECHO_FMT =
    '[EDIT-074 DENIED] INSERT method - the declaration was written but the ' +
    'implementation FAILED, so the declaration was UNDONE: the file is back ' +
    'to the version it had when the operation began (a declaration without ' +
    'its body does not compile).'#10 +
    '%s';

  SR_EDIT_NEW_SIN_ANCLA =
    '[EDIT-075 INVALID_PARAM] You passed "new" with no anchor ("old" empty). ' +
    'This tool NEVER rewrites a whole file.'#10 +
    '- To edit: old = the WHOLE line to replace, copied from delphi_read.'#10 +
    '- To read: use delphi_read.';

  SN_EDIT_AVISO_DESIGNER_PROPIEDADES_FMT =
    '[EDIT-076] *** DESIGNER WARNING: properties the %s streaming does ' +
    'NOT know (checked against the tables generated from the framework ' +
    'itself). The build packs them anyway (it only validates grammar) ' +
    'and the app CRASHES when it loads the form at runtime - on Android ' +
    'it dies with no message. Fix them before deploying: ***';
  { Lo que el LECTOR del IDE no carga de un form escrito, cuando las tablas
    callan (una propiedad que la clase guarda por codigo, un frame en linea):
    lo mismo que DSGN-149 de set, como aviso de una escritura (DSGN-061 de la
    1.20). %s = el form; %s = por que se le pregunto (Lsp.JuicioDeForms.PorQueAlLector);
    debajo, lo que dijo el lector con su linea. El lector carga los paquetes
    INSTALADOS: "the app dies" es de un programa con esas clases; uno compilado
    con un fuente mas nuevo no (DSGN-206 lo dice debajo; VM, 28-nov-2026). }
  SN_EDIT_AVISO_LECTOR_FMT =
    '[EDIT-127] *** DESIGNER WARNING: the IDE''s own form reader does NOT ' +
    'load %s - it was asked because %s. The build packs it anyway and the IDE will not ' +
    'open it; a program built with the classes the IDE has installed dies creating ' +
    'the form - on Android with no message. What the reader said: ***';
  { ...y lo que de eso es una propiedad que el FUENTE de su clase publica (la
    tabla se lee del fuente de la libreria) y el paquete INSTALADO no: el IDE no
    abre el form hasta reinstalarlo, y un programa compilado con ese fuente si
    lo carga (Lsp.FormRender.DeUnPaqueteAtrasado). Un agente que se fiaba de
    EDIT-127 deshacia un cambio correcto (VM, 28-nov-2026). Lo dicen el lint,
    la edicion y preview. %d = cuantas; %s = las clases }
  SN_DSGN_LECTOR_PAQUETE_ATRASADO_FMT =
    '[DSGN-206] NOTE: %d of these are properties the SOURCE of %s publishes ' +
    '(the class table is read from the library source): the package the IDE ' +
    'has INSTALLED is older than that source. The IDE opens the form once that ' +
    'package is rebuilt and reinstalled; a program compiled from that source ' +
    'has them and loads the form, so the change itself is not what fails.';
  { ...y cuando el LECTOR no se pudo preguntar (el plazo del cliente, sin
    renderizador, un ancestro que no ve) o lo que salto no se puede situar en
    el form: lo que el lint dice con DSGN-154. Se callaba, y un agente leia el
    silencio como que el form carga (A3 de la 1.27). %s = el form; %s = por que
    se le preguntaba (Lsp.JuicioDeForms.PorQueAlLector); %s = por que no contesto. }
  SN_EDIT_LECTOR_SIN_CONFIRMAR_FMT =
    '[EDIT-131] NOTE: it is NOT confirmed that the IDE loads %s as written ' +
    '(delphi_designer lint asks again): %s, and either it could not be asked ' +
    'or what it skipped cannot be pinned on this file: %s';
  { Por que se le pregunta al LECTOR por un form (Lsp.JuicioDeForms.PorQueAlLector, EL
    que lo compone para DSGN-154, EDIT-127 y EDIT-131): las lineas que la tabla
    no juzga, un frame en linea, o las dos. Con un frame en linea y ninguna
    linea, DSGN-154 decia '0 line(s) hold a property' (medido el 4-nov-2026). }
  SF_DSGN_LECTOR_POR_LINEAS_FMT =
    '%d line(s) hold a property the class stores by code, whose value only ' +
    'the IDE''s own form reader can judge (preview loads the form)';
  SF_DSGN_LECTOR_POR_FRAME =
    'the form carries an inline frame, whose loading no table judges: only ' +
    'the IDE''s own form reader can (preview loads the form)';
  SF_DSGN_LECTOR_POR_LINEAS_Y_FRAME_FMT =
    '%d line(s) hold a property the class stores by code and the form carries ' +
    'an inline frame: no table judges them, only the IDE''s own form reader can ' +
    '(preview loads the form)';

  SR_EDIT_ANCLA_NO_UNICA_FMT =
    '[EDIT-077 INVALID_PARAM] The anchor appears %d times (lines %s), it is ' +
    'not unique. Nothing written.'#10 +
    'Pick another unique line if there is one; only if there is NONE ' +
    '(the same line twice, like a signature in interface and ' +
    'implementation) repeat with atline: <number>.';

  SR_EDIT_CARACTERES_NO_CABEN_FMT =
    '[EDIT-078 DENIED] %s. The file is in %s and the new text carries ' +
    'characters that do not fit. Nothing written.';
  { ...y en un FUENTE Pascal, la salida sin convertir. Solo ahi: la llevaba
    la negativa de todos, y un .ini o un .bat recibian el consejo de un
    literal Pascal (decima revision). }
  SF_EDIT_LITERAL_PASCAL_FMT =
    #10'LEGITIMATE WAY OUT WITHOUT CONVERTING: a native Pascal literal - ' +
    '#$%s concatenated (''before '' + #$%s + '' after'') or ChrW($%s) / ' +
    'WideChar($%s) - the source stays ASCII and keeps its encoding. ' +
    'Declare it in the report.';
  { ...y la de un caracter FUERA del BMP (un emoji): en Pascal es un PAR de
    sustitutos, y ChrW/WideChar no llegan mas alla de $FFFF (r5-L1 de la
    1.18.0: proponia el literal del sustituto alto solo). }
  SF_EDIT_LITERAL_PASCAL_PAR_FMT =
    #10'LEGITIMATE WAY OUT WITHOUT CONVERTING: a native Pascal literal - its ' +
    'UTF-16 pair #$%s#$%s concatenated (''before '' + #$%s#$%s + '' after'') ' +
    'or Char.ConvertFromUtf32($%s) - the source stays ASCII and keeps its ' +
    'encoding. Declare it in the report.';

  SN_EDIT_CARACTERES_CORRUPCION =
    '[EDIT-079] *** CORRUPTION CHARACTERS HAVE APPEARED. Restore with ' +
    'restore:true and STOP. ***';

  SN_EDIT_ERA_ASCII_PURO_FMT =
    '[EDIT-080] (the file was pure ASCII, so it had no encoding to keep: ' +
    'the new characters were written in %s, as the compiler reads them - ' +
    'a Delphi source goes to the machine''s ANSI code page when they all ' +
    'fit and to UTF-8 with a BOM when one does not, as the IDE saves it; a ' +
    'form stays ANSI (the ' +
    'IDE would write #NNN codes, which the compiler reads the same); any ' +
    'other text is written as a new one of its kind is (UTF-8; an IDE ' +
    'project with a BOM; a .rc or .ini in the machine''s ANSI when they ' +
    'all fit, as the resource compiler and Windows read them).)';

  SN_EDIT_ACENTOS_FUERA_CUADRO_FMT =
    '[EDIT-081] *** ACCENTS OUT OF BALANCE: expected %d high bytes and ' +
    'there are %d. Restore with restore:true and STOP. ***';

  SN_EDIT_FINALES_LINEA_AJENOS_FMT =
    '[EDIT-082] *** FOREIGN LINE ENDINGS: the file is %s and endings of ' +
    'the other style have come in. Restore with restore:true and STOP. ' +
    '***';

  { La ida y vuelta del lado de la ESCRITURA (revisor propio de la 4.1,
    9-oct-2026): los bytes que se van a escribir, leidos por EL detector,
    saldrian en otra codificacion que la escrita - casi siempre mojibake (una
    A con tilde y un superindice tres en ANSI (1252) son los bytes de una o con
    acento en UTF-8). Escrito asi, el detector y el IDE leerian el fichero
    con otros caracteres que los escritos. %s = el
    fichero, %s = la codificacion escrita, %s = la que leeria el detector,
    %s = la escrita otra vez. }
  SR_EDIT_SE_LEERIA_DISTINTO_FMT =
    '[EDIT-122 DENIED] %s, written in %s, would be read back as %s: the ' +
    'new text has characters whose %s bytes read as another encoding. ' +
    'Usually that is mojibake - an accent that arrived already broken into ' +
    'two characters: put the clean one. If the characters are right, in a ' +
    'Delphi source write them as #$XXXX literals, or convert the file to ' +
    'UTF-8 in the IDE (it saves it with a BOM). Nothing written.';

  SN_EDIT_FIRMA_MOJIBAKE_NUEVO =
    '[EDIT-083] *** MOJIBAKE SIGNATURE IN YOUR NEW TEXT. If you meant to ' +
    'write an accent, put the CLEAN character; if you are copying an ' +
    'existing corruption on purpose, declare it. ***';

  SN_EDIT_DESIGNER_FORMATO_TEXTO =
    '[EDIT-084] (designer file in text format: edited, but the IDE owns ' +
    'it. MENTION IT in your report.)';

  SN_EDIT_ESTRUCTURA_ROTA_END_FMT =
    '[EDIT-085] *** BROKEN STRUCTURE: the file had its final ''end.'' and now ' +
    'has %d. Restore with restore:true and STOP. ***';

  SN_EDIT_ESTRUCTURA_ROTA_ULTIMA =
    '[EDIT-086] *** BROKEN STRUCTURE: what follows the final ''end.'' has ' +
    'changed - the compiler reads nothing after it, so that code drops out. ' +
    'Restore with restore:true and STOP. ***';

  { lo de EDIT-085, ANTES de escribir: un fuente que tenia su end. final y la
    edicion (la suelta, la tanda o el changeset, sobre lo que queda) deja sin
    ninguno no se escribe (Hermes, dirigido de la 1.29: un old sin new se llevo
    el end. y el aviso llego despues). %s = el fichero }
  SR_EDIT_SIN_END_FINAL_FMT =
    '[EDIT-133 DENIED] %s had its final ''end.'' and this change leaves it ' +
    'without one, so nothing was written (all or none). The compiler needs it ' +
    'to close the unit. To replace the last lines, keep the ''end.'' line out ' +
    'of the anchor, or end new with it again.';

  { "from" de una entrada de lote: lineas del DISCO como su new (informes de Fable,
    26 y 27-nov-2026: dos mudanzas de 1.150 y 932 lineas retecleadas, y un diff fuera
    del MCP para fiarse). %d = la entrada; lo demas, lo que dice cada uno }
  SR_PATCH_FROM_FORMA_FMT =
    '[EDIT-134 INVALID_PARAM] Entry %d: "from" is {"path": "<absolute file>", ' +
    '"fromline": N, "toline": M} (without toline, one line). Nothing was written.';
  SR_PATCH_FROM_RANGO_FMT =
    '[EDIT-135 INVALID_PARAM] Entry %d: lines %d to %d are not a range of %s, which ' +
    'has lines 1 to %d: fromline is the first line taken and toline the last, never ' +
    'before fromline (without toline, one line). Nothing was written.';
  SR_PATCH_FROM_SIN_MARCA_FMT =
    '[EDIT-136 INVALID_PARAM] Entry %d: with "from", "new" needs ONE line ' + MARCA_DE_FROM + ' ' +
    'where the lines go (it has %d). Without "new", the lines replace the anchor. ' +
    'Nothing was written.';
  SR_PATCH_FROM_REPLACE_FMT =
    '[EDIT-137 INVALID_PARAM] Entry %d: "replace" is a list of pairs [["old text", ' +
    '"new text"], ...] and goes with "from". Nothing was written.';
  SR_PATCH_FROM_REPLACE_NADA_FMT =
    '[EDIT-138 INVALID_PARAM] Entry %d: the "replace" pair "%s" matches nothing in ' +
    'lines %d-%d of %s. Nothing was written.';
  SR_PATCH_FROM_NO_VA_FMT =
    '[EDIT-139 INVALID_PARAM] Entry %d: "from" is its new text, so it does not go ' +
    'with "%s". Nothing was written.';
  SN_PATCH_FROM_TOMADAS_FMT =
    '[EDIT-140] Entry %d took lines %d-%d of %s from disk (%s)%s.';
  { una clave de "from" que no es suya (F6 de la 1.30.1: un "toLine" se leia como que
    no estaba y tomaba una linea). %d = la entrada; %s = la clave; %s = las demas
    ajenas (TambienDesconocidos) }
  SR_PATCH_FROM_CLAVE_FMT =
    '[EDIT-141 INVALID_PARAM] Entry %d: "from" has the field "%s"%s, which does not ' +
    'exist. Its fields are %s (all lowercase; without toline, one line). Nothing was ' +
    'written.';
  SF_PATCH_FROM_SUSTITUCIONES_FMT =
    ', replacing %s';
  SF_PATCH_FROM_UNA_SUSTITUCION_FMT =
    '"%s" with "%s" %s';
  { las cuentas de los mensajes, singular|plural (MsgCuenta) }
  SF_CUENTA_LINEAS = '%d line|%d lines';
  SF_CUENTA_VECES = 'once|%d times';
  SF_CUENTA_WARNINGS = '%d warning|%d warnings';
  SF_CUENTA_HINTS = '%d hint|%d hints';
  SF_CUENTA_EDICIONES = '%d edit|%d edits';
  SF_CUENTA_OPERACIONES = '%d operation|%d operations';
  SF_CUENTA_FICHEROS = '%d file|%d files';
  SF_CUENTA_APARICIONES = '%d occurrence|%d occurrences';
  SF_CUENTA_CARACTERES = '%d character|%d characters';
  SF_CUENTA_COMPONENTES = '%d component|%d components';
  SF_CUENTA_CARPETAS = '%d folder|%d folders';

  SK_EDIT_ESCRITO_EN_FMT =
    '[EDIT-087] WRITTEN to %s';

  SK_EDIT_BORRADA_LINEA_FMT =
    '[EDIT-088] DELETED line %d of %s (the line no longer exists)';

  SK_EDIT_BLANQUEADA_LINEA_FMT =
    '[EDIT-089] BLANKED line %d of %s (it still exists, empty; to remove ' +
    'it completely use delete:true)';

  // Mensajes que estaban en linea en Lsp.Scaffold.pas (paso 3c a mano, 27-sep-2026)
  SR_CREATE_IDENTIFICADOR_NOMBRE_PROYECTO_FMT =
    '[CREATE-022 INVALID_PARAM] ''%s'' is not a valid Pascal identifier for a ' +
    'project name.';

  SR_CREATE_YA_EXISTE_PROYECTO_FMT =
    '[CREATE-023 DENIED] A project %s already exists in %s. The ' +
    'scaffolder never overwrites.';

  SK_CREATE_GRUPO_FMT =
    '[CREATE-043] CREATED the project group %s, with no projects yet: delphi_config command=add-project, once ' +
    'per project (project= this group, path= its .dproj), adds them and their build targets.';

  SK_CREATE_CREADO_PROYECTO_FMT =
    '[CREATE-024] CREATED project %s (%s) in %s'#10 +
    '  files: %s'#10 +
    'Sources in %s + CRLF%s. It ' +
    'builds now with delphi_build (the IDE will enrich the .dproj when ' +
    'it opens it).%s';

  // (O1 de la 1.34) la del form del proyecto cuando no es la de su fuente, MEDIDA
  // del disco como la ensena delphi_read (D9/T10 del cierre: decia "utf8" de un
  // form ASCII). Sin esto CREATE-024 decia "Sources in utf8-bom" con el form ya
  // sin BOM
  SF_CREATE_FORM_ENC_FMT =
    '; the form in %s, as the IDE stores it';
  // ...y la de un fuente que no salio en la del principal (P4 del cierre: un
  // nombre de proyecto que no cabe en la ANSI pone el .dpr en UTF-8 con BOM)
  SF_CREATE_ENC_FICHERO_FMT =
    '; %s in %s';

  SR_CREATE_IDENTIFICADOR_FORM_FMT =
    '[CREATE-026 INVALID_PARAM] ''%s'' is not a valid form name: it has to ' +
    'be an identifier that is not a reserved word.';

  SR_CREATE_YA_EXISTE_SOBREESCRIBE_FMT =
    '[CREATE-027 DENIED] %s already exists. The scaffolder never ' +
    'overwrites.';

  SR_CREATE_CREADOS_NO_REGISTRADOS_FMT =
    '[CREATE-028 DENIED] %s.pas/%s could NOT be registered in the ' +
    'project, so they were removed: NOTHING was created. The cause: %s';

  SK_CREATE_CREADO_FORM_FMT =
    '[CREATE-029] CREATED %s %s (T%s, %s) with its %s.'#10 +
    '%s%s';

  // UNA para las dos gemelas de delphi_create (form y unit): la de forms
  // tenia la suya, CREATE-025, con el mismo texto (retirada el 28-sep)
  SR_CREATE_NO_EXISTE_PROYECTO_FMT =
    '[CREATE-030 NOT_FOUND] The project %s does not exist.' + SF_RUTA_NO_EXISTE_SALIDA;

  SR_CREATE_UNIT_YA_EXISTE_ADD_UNIT_FMT =
    '[CREATE-031 DENIED] %s already exists. The scaffolder never ' +
    'overwrites. To register it in the project use delphi_config ' +
    'command=add-unit.';

  SR_CREATE_CREADA_NO_REGISTRADA_FMT =
    '[CREATE-032 DENIED] %s.pas could NOT be registered in the project, ' +
    'so it was removed: NOTHING was created. The cause: %s';

  SK_CREATE_CREADA_UNIT_LINEAS_FMT =
    '[CREATE-033] CREATED unit %s (%s), %d lines, encoding %s, %s.'#10 +
    '%s';

  // Mensajes que estaban en linea en Mcp.Tools.Scaffold.pas (paso 3c a mano, 27-sep-2026)
  { %s = los kinds de la tabla de delphi_create (KINDS), compuestos de ella: la
    lista escrita aqui era una quinta copia (revisores de la 1.30.1) }
  SR_CREATE_KIND_DEBE_SER_ALL_FMT =
    '[CREATE-034 INVALID_PARAM] kind must be %s.';

  // Mensajes que estaban en linea en Mcp.Tools.FileOps.pas (paso 3c a mano, 27-sep-2026)
  SR_FILE_PAPELERA_NO_SE_BORRA_FMT =
    '[FILE-018 DENIED] %s\ is the trash/backups folder of this tool. It ' +
    'is not deleted from here (to really delete copies that are yours: ' +
    'delphi_delete purge=true on them).';

  // FILE-019 (las units de la carpeta borrada, quitadas de sus proyectos) se
  // retiro en la 1.23 (V19): borrar no toca los proyectos (FILE-046 lo dice)

  SR_FILE_ERROR_MOVER_PAPELERA_FMT =
    '[FILE-020 INTERNAL] Moving to the trash failed: %s';

  // FILE-039 (el borrado de una unit deshecho con sus proyectos y su form) se
  // retiro en la 1.23 (V19), por lo mismo

  SK_FILE_BORRADO_PAPELERA_FMT =
    '[FILE-021] DELETED %s (moved to the recoverable trash).'#10 +
    '  copy: %s'#10 +
    '  To recover it: delphi_move with path=that copy and dest=wherever ' +
    'you want it (restoring from the trash is allowed).';
  { ...y un LOTE (un comodin) de UNA llamada, cuando el patron de su cajon
    recoge exactamente sus copias (V67 de la 1.23.1; lo sugirio el dirigido
    de Qwen3.8 Flash Next en Hermes). %d = cuantas, %s = el patron, %s = la
    carpeta de donde salieron }
  SN_FILE_RECUPERA_LOTE_FMT =
    '[FILE-052] To recover all %d in one call: delphi_move path=%s ' +
    'dest=%s (each goes back with its original name).';

  SR_FILE_PAPELERA_NO_SE_MUEVE_FMT =
    '[FILE-022 DENIED] %s\ is the trash folder; it is not moved as a ' +
    'whole.';

  SR_FILE_NO_MUEVAS_DENTRO_PAPELERA_FMT =
    '[FILE-023 DENIED] Do not move files INTO the trash (%s\); it is for ' +
    'the copies the tool makes. Move them to a normal folder.';

  SR_FILE_NO_EXISTE_ORIGEN_FMT =
    '[FILE-024 NOT_FOUND] The source %s does not exist.' + SF_RUTA_NO_EXISTE_SALIDA;

  { LA negativa de un choque (V19; David, 25-oct-2026: "renombrar no
    destruye"): con la lista de lo que ya esta y las salidas, antes de
    escribir nada. }
  SR_FILE_DESTINO_YA_EXISTE_FMT =
    '[FILE-025 DENIED] Nothing was written: these already exist where it ' +
    'would go, and a file is never overwritten: %s. Rename what is there ' +
    '(delphi_move), send it to the trash (delphi_delete) or choose another ' +
    'dest, and repeat. (dest is the final path; with a wildcard, the folder ' +
    'they go into, and a folder that exists takes them in.)';
  { El comodin de move, copy y delete (V19; David, 17-oct-2026: "debemos
    permitir comodin form1.*"). }
  SR_FILE_COMODIN_NADA_FMT =
    '[FILE-047 NOT_FOUND] Nothing in "%s" matches "%s" (a wildcard matches ' +
    'the names in that folder only; the trash is not matched).';
  SR_FILE_COMODIN_DEST_FICHERO_FMT =
    '[FILE-048 INVALID_PARAM] With a wildcard, dest is the FOLDER the ' +
    'matches go into, and "%s" is a file.';
  SR_FILE_COMODIN_SOLO_EN_NOMBRE_FMT =
    '[FILE-049 INVALID_PARAM] A wildcard (* or ?) goes only in the name, in ' +
    'its own folder: "%s".';
  SR_FILE_COMODIN_PAPELERA_FMT =
    '[FILE-050 INVALID_PARAM] A wildcard deletes to the trash, so it is not ' +
    'taken inside the trash or a temp, nor with purge: there, name each one ' +
    '(%s).';
  { El aviso del par (V19; David, 25-oct-2026: "avisar como mucho y permitir
    form.*"): una unit y su form viajan cada uno por su nombre. }
  SN_FILE_PAR_PARTIDO_FMT =
    '  [FILE-051] NOTE, %s was %s without %s, which stays in %s: a unit and ' +
    'its form are read side by side. To take both, name them with a ' +
    'wildcard: path=%s.';
  SF_PAR_MOVIDO = 'moved';
  SF_PAR_COPIADO = 'copied';
  SF_PAR_BORRADO = 'deleted';
  SF_FILE_RUTA_MAS_LARGA_FMT = ' The longest path it would write: %s.';
  // FILE-027 (el .dfm de la unit ya estaba en el destino) y FILE-026 (el nombre
  // nuevo no era un identificador de unit) se retiraron en la 1.23 (V19): el par
  // ya no viaja solo y la cabecera no se reescribe; un choque es FILE-025, con
  // su lista

  SN_FILE_COPIA_SEGURIDAD_EN_FMT =
    '  [FILE-028] (backup in %s)';
  { Un RENOMBRADO de delphi_move (un fichero, o una carpeta a un dest que no existia)
    no copia nada a la papelera desde la 1.30, y MOVE-013 no lo decia: el dirigido de
    Hermes (29-nov-2026) lo apunto. Cuando al menos un paso fue un renombrado }
  { lo movido o copiado deja un .dproj con otro nombre que su fuente principal: el build
    fallara (Lsp.Dproj.ProyectoConOtroNombreQueSuFuente; dirigido de la 1.35 con Qwen4
    por Hermes). [el .dproj, su fuente] }
  SN_MOVE_PROYECTO_OTRO_NOMBRE_FMT =
    '  [MOVE-029] %s and its main source %s now go by different names: msbuild names what ' +
    'it makes after the .dproj (its .res, the binary) and {$R *.res} in the main source asks ' +
    'for the .res of its own name, so the build fails (E1026). To rename a project, ' +
    'delphi_config save-as name=<new> renames both.';
  SN_MOVE_RENOMBRADO_SIN_COPIA =
    '  [MOVE-028] A rename: nothing was overwritten, so nothing was copied to the ' +
    'trash. To undo it, move it back (path = where it is now, dest = where it was).';

  // Mensajes que estaban en linea en Lsp.Files.pas (paso 3c a mano, 27-sep-2026)
  SR_FILES_UNIDAD_VIRTUAL_NO_SERVIDA_FMT =
    '[FILE-029 DENIED] Virtual drive not served: %s (delphi_workspace ' +
    'tells which ones exist)';

  SR_FILES_RUTA_INVALIDA_FMT =
    '[FILE-031 INVALID_PARAM] Invalid path (%s)';

  SL_FILES_GET_FMT =
    'files: GET %s (%d bytes)';

  // Mensajes que estaban en linea en Lsp.TextEdit.pas (paso 3c a mano, 27-sep-2026)
  SR_TEXT_YA_EXISTE_NUNCA_SOBREESCRIBE_FMT =
    '[TEXT-005 DENIED] %s already exists. This tool never overwrites; ' +
    'edit with old/new.';

  { ...y si esta VACIO no hay ancla para old/new: se decia lo mismo y no
    habia salida (sexta revision). }
  SR_TEXT_YA_EXISTE_VACIO_FMT =
    '[TEXT-015 DENIED] %s already exists and is EMPTY, so there is no ' +
    'line for old/new to anchor on, and this tool never overwrites. ' +
    'Write it whole with delphi_upload, or delete it (delphi_delete) and ' +
    'create it again.';

  SK_TEXT_CREADO_ENCODING_FINALES_FMT =
    '[TEXT-006] CREATED %s  encoding=%s  eol=%s  bytes=%d';

  SR_TEXT_NO_EXISTE_CREARLO_FMT =
    '[TEXT-007 NOT_FOUND] %s does not exist.' + SF_RUTA_NO_EXISTE_SALIDA +
    ' To create it use create=true.';

  SR_TEXT_PARECE_BINARIO_FMT =
    '[TEXT-008 DENIED] %s looks BINARY (null bytes). This tool is for ' +
    'text only.';

  // TEXT-009 (el ancla repetida) se retiro en la 1.23: es EDIT-077, el mismo
  // hecho en delphi_edit (A15, LineaElegida)

  SR_TEXT_AL_CODIFICAR_FMT =
    '[TEXT-010 DENIED] Could not write the file: %s';

  SR_TEXT_EOL_FMT =
    '[TEXT-014 INVALID_PARAM] eol "%s" does not exist: crlf (the ' +
    'default) or lf.';

  { La cabecera del eco de una escritura, UNA para delphi_edit y delphi_textedit:
    decia "Verification" en la segunda, y tras borrar la ultima linea de tres un
    agente leyo "Lines 2-2 of 2" como el fichero entero (Mistral, 24-dic-2026) }
  SF_LINEAS_JUNTO_AL_CAMBIO = 'The lines around the change, read back from disk:';

  SK_TEXT_RANGO_VERIFICACION_FMT =
    '[TEXT-011] %s  encoding=%s  backup=%s'#10 +
    SF_LINEAS_JUNTO_AL_CAMBIO + #10 +
    '%s';

  SK_TEXT_OK_BORRADA_LINEA_FMT =
    '[TEXT-012] OK deleted line %d of %s  encoding=%s  backup=%s'#10 +
    SF_LINEAS_JUNTO_AL_CAMBIO + #10 +
    '%s';

  SK_TEXT_OK_LINEA_FMT =
    '[TEXT-013] OK line %d of %s  encoding=%s  backup=%s'#10 +
    SF_LINEAS_JUNTO_AL_CAMBIO + #10 +
    '%s';

  { old sin new: la linea queda en blanco y se DICE, como delphi_edit
    (EDIT-089); contestaba "OK line" (decima revision). }
  SK_TEXT_BLANQUEADA_LINEA_FMT =
    '[TEXT-016] BLANKED line %d of %s (it still exists, empty; to remove ' +
    'it completely use delete:true)  encoding=%s  backup=%s'#10 +
    SF_LINEAS_JUNTO_AL_CAMBIO + #10 +
    '%s';

  // Mensajes que estaban en linea en UTrayMain.pas (paso 3c a mano, 27-sep-2026)
  SL_SYS_ERROR_STARTING_SERVER_FMT =
    'ERROR starting the server: %s';

  SF_SYS_SERVICE_ERROR_FMT =
    'DelphiLSP MCP Service - ERROR: %s';

  SL_SYS_SERVER_URL_COPIED_FMT =
    'Server URL copied to the clipboard: %s. %s';

  SN_SYS_SERVER_URL_COPIED =
    '[SYS-005] Server URL copied';

  // Mensajes que estaban en linea en Lsp.Service.pas (paso 3c a mano, 27-sep-2026)
  SL_SYS_COULD_NOT_START_FMT =
    '%s could not start: %s';

  // Mensajes que estaban en linea en Lsp.Host.pas (paso 3c a mano, 27-sep-2026)
  SL_SYS_KNOWLEDGE_VAULT_FMT =
    'Knowledge vault: %s (%s)';

  SL_SYS_BEARER_AUTH_ENABLED =
    'Bearer auth enabled (per-workspace tokens).';

  SL_SYS_NO_CREDENTIALS_FMT =
    'No credentials: there is no [Workspace.<name>] section with Token=. ' +
    'Every HTTP request gets 401; only the local stdio mode works. %s';

  SL_SYS_NO_BINDIP_LOCALHOST_ONLY =
    'And no [Server] BindIP: HTTP listens on 127.0.0.1 ONLY. To expose ' +
    'it to the network, add a [Workspace.<name>] section with Token=.';
  SL_SYS_RAIZ_NO_DISPONIBLE_ARRANQUE_FMT =
    'Not available at startup: %s (%s). The jail stays as declared; ' +
    'delphi_workspace lists it under unavailableRoots while it lasts.';
  // lo que el arranque cargo de cada workspace, como la linea de la jaula del
  // modo local: los nombres solos no decian si una raiz recien declarada se
  // habia leido (VM, 27-nov-2026: el ini se guardo despues de arrancar y el
  // log no lo distinguia de una raiz descartada)
  SL_SYS_WORKSPACE_RAICES_FMT =
    'Workspace %s (roots, %d): %s';
  SL_SYS_WORKSPACE_RAICES_REF_FMT =
    'Workspace %s (roots, %d): %s; read-only roots: %s';

  // Mensajes que estaban en linea en Lsp.LogSink.pas (paso 3c a mano, 27-sep-2026)
  SL_SYS_LOG_EN_DISCO_FMT =
    'Log on disk: %s (actual.log live; one block every %d lines, the ' +
    'newest %d are kept - [Log] LinesPerFile/MaxFiles in settings.ini).';

  SL_SYS_LOG_LINEAS_DESCARTADAS_FMT =
    '... %d log lines discarded (buffer full) ...';

  // Mensajes que estaban en linea en DelphiLspMcp.dpr (paso 3c a mano, 27-sep-2026)
  SL_SYS_SERVICE_STDIO_FMT =
    'DelphiLSP MCP Service v%s (stdio)';

  // Mensajes que estaban en linea en Mcp.Tools.Components.pas (paso 3c a mano, 27-sep-2026)
  SN_COMPONENTS_DESIGN_PACKAGES_FMT =
    '[COMP-007] %d design packages in RAD Studio %s%s%s:';

  // Descripciones que estaban en linea en Mcp.Tools.Config.pas (paso 3d, 27-sep-2026)
  SP_CFG_PROJECT =
    'Absolute path of the project .dproj (.dpr/.dpk resolve to it), or ' +
    'of a .groupproj (only view, add-project, remove-project, ' +
    'fix-references)';

  { La lista, y explicado SOLO lo que la descripcion de la tool (SD_CFG_CONFIG)
    no cuenta: los dos textos explicaban lo mismo (revisor de tokens,
    4-oct-2026). }
  SP_CFG_COMMAND =
    CFG_COMANDO_POR_DEFECTO +
    ' (default; section= for detail) | add-platform | remove-platform | ' +
    'set-output | set-version | set-sdk (see sdk) | set-profile (see ' +
    'profile) | set-active | set-property | remove-property | ' +
    'get-property | add-searchpath | remove-searchpath | add-deployfile ' +
    '| remove-deployfile | add-unit | remove-unit | add-resource | ' +
    'remove-resource | add-jar | remove-jar | add-requires (see ' +
    'requires) | save-as | fix-references | add-project | ' +
    'remove-project. Each: see description.';

  SP_CFG_PLATFORM =
    'Platform name (Win32, Win64, Linux64, Android64...). ' +
    'add/remove-platform: to enable/disable. add/remove-searchpath: ' +
    'whose path changes; empty: base group (all). add/remove-deployfile: ' +
    'ships on it (required). set-sdk / set-profile: applies to it. ' +
    'set-active: default build platform. set/remove/get-property: ' +
    'group''s platform (empty: the base group, the IDE''s "All ' +
    'platforms": a platform group that has its own value keeps it and ' +
    'wins; get-property reads the default one).';

  SP_CFG_OUTPUT =
    'set-output: simple relative folder name; omitted: Compiled. .exe to ' +
    '<folder>\$(Platform)\$(Config), .dcu to ' +
    '<folder>\Dcu\$(Platform)\$(Config), in every configuration and ' +
    'platform, even one with its own folder. "default": back to ' +
    'delphi_create''s layout. No absolute paths, no "..".';

  SP_CFG_REQUIRES =
    'add-requires: package names for the .dpk requires clause, separated ' +
    'by ; (vcl;dbrtl), from delphi_build''s requiresSuggested. Names ' +
    'already there stay. Also added to the .dproj.';

  SP_CFG_CONFIG =
    'set-active: default configuration (a declared one: Debug, ' +
    'Release...); with platform= too, both at once. ' +
    'set/remove/get-property: group''s configuration (with platform=, ' +
    'that pair''s group, as IDE writes a Debug option for Android64; ' +
    'empty: the group of all configurations, and one with its own ' +
    'value keeps it; get-property reads the default). add-deployfile: its ' +
    'config, omitted = active one. remove-deployfile: empty = all.';

  SP_CFG_NAME =
    'set/remove/get-property: property name as the .dproj writes it ' +
    '(PF_KeyStoreDebug, DCC_Define...); refused: the structure (Base, ' +
    'Cfg_N...), build events, free compiler options. save-as: new project name. ' +
    'add-resource: its id (letters, digits, _).';

  SP_CFG_VALUE =
    'set-property: new value, one line, as the IDE writes it. Judged ' +
    'when that build reads it, like the rest of the .dproj. add-resource: its ' +
    'type (BITMAP, ICON...).';

  SD_CFG_CONFIG =
    'Build configurations and target PLATFORMS of a project. view ' +
    '(read-only): framework (VCL: Windows only; FMX, console: cross ' +
    'platform), configurations, version, defaultConfig/defaultPlatform ' +
    '(what delphi_build builds by default), each platform: enabled, ' +
    'possible for THIS project, needs PAServer profile. ' +
    'add/remove-platform: enable/disable platform in .dproj. ' +
    'set-version: project VERSION everywhere it must agree. set-active: ' +
    'default configuration and/or platform. set-output: one folder for ' +
    'all binaries, keeping platform/config subfolders. ' +
    'add/remove-searchpath: unit search path, one platform or all; an ' +
    'added platform inherits NO search paths from others (usual reason a ' +
    'unit is "not found" only there). add/remove-deployfile: extra file ' +
    'shipped with the build, ONE platform and configuration, as IDE ' +
    'Deployment Manager (native .so/.dylib/.dll a component loads, data ' +
    'files). add/remove-unit: IDE Add to / Remove from project (.dpr ' +
    'uses, CreateForm for forms, .dproj); add-unit needs EXISTING .pas, or .rc ' +
    '(its R directive + RcCompile, as the IDE); ' +
    'remove-unit keeps file on disk; a uses entry under {$IFDEF} is never ' +
    'rewritten: edit it with delphi_edit. add/remove-resource: IDE Resources ' +
    'and Images, path= a file into the exe (add: name= id, Resource_<n>; value= ' +
    'type, RCDATA). add/remove-jar: IDE Libraries of Android, path= your .jar. ' +
    'fix-references (project or group): ' +
    're-points what was moved by hand, by name in workspace; one match ' +
    'only, never a guess. save-as name=X: IDE Save Project As. On a ' +
    '.groupproj: view lists its projects; add/remove-project write what ' +
    'IDE Add existing project writes. set/remove/get-property: one ' +
    '.dproj property by name, in build group of platform= and config=, ' +
    'as IDE writes it; anything no other command covers (e.g. re-point ' +
    'or drop an Android keystore). Each command reads and writes the ' +
    '.dproj itself, as the IDE does, and its answer says what changed: ' +
    'call it directly, no need to read the .dproj or view it first. E.g. ' +
    'a define only in Win64 Release: set-property name=DCC_Define ' +
    'value=LOG;$(DCC_Define) platform=Win64 config=Release. Rename a ' +
    'project: save-as name=<new> (the old .dpr/.dproj stay: ' +
    'delphi_delete them). To BUILD a combination: delphi_build with ' +
    'platform+config.';

  // Descripciones que estaban en linea en Mcp.Tools.DelphiExtra.pas (paso 3d, 27-sep-2026)
  SP_BUILD_PATH =
    'Absolute path of the Delphi source to lint (.pas/.dpr/.dpk, of a project: a unit no project reaches is ' +
    'refused; an include has no lint: delphi_build gives ' +
    'its errors)';

  SP_BUILD_PATH_2 =
    'Absolute path of the Delphi source (.pas/.dpr/.dpk/.inc)';

  SP_BUILD_LINE =
    '0-based line (a hit''s "line0")';

  SP_BUILD_CHARACTER =
    '0-based column inside the identifier (a hit''s "character0")';

  // el de delphi_references y delphi_rename_symbol: UNO para las dos (R2 de la 1.35)
  SP_ALLROOTS =
    'true = also search the other drives for projects using the unit (skipped: LSP-057)';

  SP_BUILD_PROJECT =
    'Absolute path of the project .dproj (.dpr/.dpk resolve to it)';

  SP_BUILD_PLATFORM =
    'Target platform. Omitted: project''s selected one (defaultPlatform ' +
    'in delphi_config view; set-active changes it). Only declared, ' +
    'enabled ones (delphi_config add-platform). Win32/Win64: native ' +
    'here. Linux64/OSX64/OSXARM64/Android64/iOSDevice64...: SDK pulled ' +
    'once per target machine, not per project (delphi_paserver get-sdk; ' +
    'delphi_paserver platforms says if pulled). Build is LOCAL against ' +
    'that SDK, does NOT use profile: profile only for target=Deploy.';

  SP_BUILD_CONFIG =
    'Declared configuration (not Base), e.g. Debug, Release; others ' +
    'refused (delphi_config view lists them). Omitted: project''s ' +
    'selected one (defaultConfig in delphi_config view; set-active ' +
    'changes it).';

  SP_BUILD_TARGET =
    BUILD_TARGET_POR_DEFECTO +
    ' (full, default) | Make (incremental) | Clean | Deploy (build, then ' +
    'deploy: to PAServer of "profile" for Linux/macOS or another ' +
    'Windows, project listed in RemoteRunProjects; Android: packages the ' +
    'app). After switching platforms: ' +
    'Build.';

  { la negativa de un perfil de deploy que el agente no nombro: de donde salio
    (24-oct-2026). %s = el perfil, %s = la plataforma }
  SF_BUILD_PERFIL_DEL_IDE_FMT =
    ' (%s is the profile the IDE keeps for %s, taken because neither ' +
    'profile= nor the project names one: pass profile= to choose another)';
  SF_BUILD_PERFIL_DEL_PROYECTO_FMT =
    ' (%s is the profile the project sets for %s - command=set-profile; ' +
    'pass profile= to choose another)';

  { ...y el Deploy que llego a msbuild y no conecto (E0003) por un perfil que el agente
    no nombro: un agente desplego 8 veces asi y en 4 la llamada siguiente volvio a ir sin
    profile= (DP de la 1.29.4). %s = el perfil, %s = de donde salio (los dos de arriba),
    %s = la plataforma, %s = sus perfiles }
  SN_BUILD_DEPLOY_PERFIL_SIN_RESPUESTA_FMT =
    '[BUILD-079] PAServer did not answer through profile %s%s. The profiles for %s: %s.';

  { hints cortados a TOPE_HINTS: cuantos van de cuantos y como se ven todos (el
    hintsTotal solo no lo decia: informes de Fable, 27-nov-2026). %d = los que van,
    %d = todos }
  SN_BUILD_HINTS_CORTADOS_FMT =
    '[BUILD-080] hints shows the first %d of %d. All of them: out=<file.log> ' +
    'writes the whole log (its end: delphi_read tail=N); only those of some ' +
    'files: files=<mask>.';
  { ...y lo que files= dejo fuera. %s = las mascaras, y las cuentas de warnings y
    hints (MsgCuenta: "1 hint", no "1 hints") }
  SN_BUILD_SOLO_FICHEROS_FMT =
    '[BUILD-081] warnings and hints are only those of %s: %s and %s of other ' +
    'files were left out. errors always come whole.';

  { un Deploy sin perfil de ningun sitio, negado antes de msbuild (V15 de la
    1.23): compilaba -41 s en Linux64- para parar en "Missing profile name", y
    Win64 igual (medido el 24-oct-2026). %s = la plataforma (dos veces), %s =
    los perfiles que la despliegan }
  SR_BUILD_DEPLOY_SIN_PERFIL_FMT =
    '[BUILD-058 INVALID_PARAM] Nothing was built: a Deploy for %s needs a ' +
    'connection profile and none applies - not profile=, not the ' +
    'project''s (delphi_config command=set-profile), not one the IDE keeps ' +
    'for the platform. Profiles that deploy %s: %s (delphi_paserver ' +
    'profiles lists them, add-profile creates one).';

  { el .res de version que un build de otra plataforma deja sin recursos y un
    Make de Windows no rehace (V16 de la 1.23: Hermes, 22-oct-2026; medido el
    24-oct). %s = el .res, %s = la plataforma; el de Make, solo el .res }
  SN_BUILD_RES_SIN_RECURSOS_FMT =
    '[BUILD-059] This build left %s, the project''s version resource (one ' +
    'for every platform that shares its folder), WITHOUT resources: the ' +
    'icon, the version info and the manifest are Windows'' and %s has ' +
    'none. The next Windows build has to be target=Build: a Make rewrites ' +
    'it only when the .dproj is newer, and that exe would ship without icon ' +
    'or version info.';
  SN_BUILD_RES_SIN_RECURSOS_MAKE_FMT =
    '[BUILD-060] %s has NO resources (a build for another platform left it ' +
    'so, and a Make rewrites it only when the .dproj is newer): this exe ' +
    'has no icon and no version info. target=Build rewrites it.';

  SP_BUILD_PROFILE =
    'target=Deploy to a PAServer platform: connection profile ' +
    '(delphi_paserver profiles). Pass it here, in the same call (no ' +
    'delphi_config set-profile needed). Omitted: project''s, else IDE''s ' +
    'for the platform.';

  SP_BUILD_SDK =
    'Target platform''s SDK to link against, by name (delphi_paserver ' +
    'command=profiles lists them, with glibc). Omitted: project''s ' +
    'PlatformSDK, else the only one; several, no hint: refused, no ' +
    'guessing.';

  SP_BUILD_DEVICEID =
    'target=Deploy: device id; msbuild installs with it on iOS only. ' +
    'Android: Deploy builds .apk; delphi_adb install puts it on a device. ' +
    'Must be in AdbAllowedDevices.';

  SD_BUILD_DIAGNOSTICS =
    'Compiler-grade errors/warnings/hints of one Delphi source (Error ' +
    'Insight, DelphiLSP linter), WITHOUT building. Real compiler codes ' +
    '(E2003, W1000, H2164...), exact 0-based range, 1-based line as ' +
    'delphi_read shows it. Severity, LSP scale: 1=error, 2=warning, ' +
    '3=information, 4=hint; "hints" counter groups 3 and 4. Lints the ' +
    'CURRENT on-disk content, with its project''s settings. Big unit, ' +
    'first time: over a minute possible; the answer then says lint in ' +
    'progress - call again (no restart while the file is unchanged).';

  SD_BUILD_REFERENCES =
    'References to the identifier at a 0-based line:character position, ' +
    'project-wide: text scan, each candidate confirmed by the compiler ' +
    'engine (SAME symbol only; homonyms rejected). Name in a COMMENT or ' +
    'string literal: not a reference, not unverified; in "mentions". ' +
    'Comment, or a string where it is prose: harmless. A string that IS the ' +
    'name (''X'', ''Unit.TX'', ''A;B''; in "nameStrings"): FindComponent/RTTI may ' +
    'look it up; delphi_rename_symbol leaves it (RENAME-051). Bounded: leftovers ' +
    'listed as unverified, never silently dropped; unreadable files as ' +
    'unreadable. Name in "unit X;": no symbol the engine resolves; who ' +
    'uses a unit: delphi_search its name in uses clauses. Uses in ' +
    '.dfm/.fmx (an event bound by name): in "designer".';

  SD_BUILD_BUILD =
    'Real MSBuild build of a Delphi project, here: closing check after ' +
    'edits (linter does not link). Compile-only. Refused: a project with ' +
    'tasks, unknown elements, free compiler options, foreign <Import>; ' +
    'or whose build READS anything (icon, manifest, search paths, .rc) ' +
    'outside your roots and IDE library. Pre/post build EVENTS (signing, ' +
    'copies) skipped (buildEventsSkipped). Package (.dpk): answer adds ' +
    'implicitImports (units of OTHER packages compiled in, W1033) and ' +
    'requiresSuggested (their packages, for delphi_config add-requires). ' +
    'Unit dcc cannot find (F2613, F1027): missingUnits. The binary: output; an ' +
    'output folder it supplied: outputSupplied.';

  // Descripciones que estaban en linea en Mcp.Tools.DelphiLsp.pas (paso 3d, 27-sep-2026)
  SP_LSP_LINE =
    '0-based line (a hit''s "line0")';

  SP_LSP_CHARACTER =
    '0-based column inside the identifier (a hit''s "character0")';

  // el de delphi_signature: su posicion va DENTRO de los parentesis de la
  // llamada, y con el generico su parametro decia lo contrario que su
  // descripcion: en el nombre de la rutina el motor no contesta (V182 de la
  // 1.23.1, Hermes; medido: detras del "(" la firma, en el nombre null)
  SP_LSP_SIGNATURE_CHARACTER =
    '0-based character just after the call''s "(" or a ",": that index + ' +
    '1 (on "(" itself or routine name: no answer)';

  // el de delphi_completion: la columna del CURSOR tecleando, detras de las
  // letras ya escritas; con el generico ("a hit's character0") el prefijo
  // quedaba vacio y salia el ambito entero (S3 de la 1.32: 14.769 candidatos)
  SP_LSP_COMPLETION_CHARACTER =
    '0-based column right AFTER the letters typed (at the first letter: ' +
    'all in scope)';

  SP_LSP_TRIGGER =
    'Optional trigger character, e.g. "." (empty = manual invocation). ' +
    'Only those the engine completes on act; others are noted in ' +
    '"triggerNote" (LSP-047).';

  SP_LSP_KIND =
    'Optional: definition (default; the body) | declaration (the ' +
    'interface one) | implementation (= definition)';

  SD_LSP_SYMBOLS =
    'Symbol tree of a Delphi unit (classes, methods, properties, ' +
    'sections), 0-based ranges, from DelphiLSP; no project settings ' +
    'needed. A FOLDER returns the interface digest of each unit (copies, ' +
    'build artifacts left out). Parsed as the COMPILER does for Windows: ' +
    'code in an inactive {$IFDEF} (LINUX, ANDROID, MACOS...) is silently ' +
    'missing - for those blocks use delphi_search or delphi_read.';

  SD_LSP_DEFINITION =
    'Resolves the identifier at a 0-based line:character position ' +
    '(DelphiLSP: compiler-grade, cross-unit, RTL/VCL too). Point INSIDE ' +
    'the identifier. kind picks the unit half (Delphi methods exist in ' +
    'BOTH): definition (default) = BODY in implementation; declaration = ' +
    'interface declaration OF THE TARGET SYMBOL (on a call site, the ' +
    'callee''s). A variable, a field or a type has one: both kinds give ' +
    'it. Full answers need the unit''s project.';

  SD_LSP_SIGNATURE =
    'Signature help (parameter completion) for the call at a 0-based ' +
    'line:character position: routine signatures and parameters ' +
    '(DelphiLSP; the IDE''s Ctrl+Shift+Space). Point INSIDE the call''s ' +
    'parentheses (see character). Engine limits: with overloads ' +
    'activeSignature stays 0, not the resolved one; METHOD calls ' +
    '(Obj.Method( ...) often answer null where free routines answer. ' +
    'Overload the compiler picks: delphi_hover on the routine name. Full ' +
    'answers need the unit''s project.';

  SD_LSP_HOVER =
    'Type/signature (not its source line) of the identifier at a 0-based line:character ' +
    'position (DelphiLSP). Answers on identifier USAGES (call ' +
    'sites, type references); on a declaration may return null. Full ' +
    'answers need the unit''s project.';

  SD_LSP_COMPLETION =
    'Completion candidates at a 0-based line:character position ' +
    '(DelphiLSP): at most 50 items (label, kind, detail) plus the total ' +
    'count. With trigger=".", a column on the identifier before the dot ' +
    'moves right after it; LSP-027 says so.';

  // Descripciones que estaban en linea en Mcp.Tools.DelphiPatch.pas (paso 3d, 27-sep-2026)
  { el path de delphi_read: lee cualquier texto con su codificacion real (solo
    niega un binario, LooksBinaryBytes) y decia "the Delphi file" (P3 de A20) }
  SP_EDIT_PATH =
    'Absolute path of any text file, Delphi or not (a binary form shows ' +
    'as text)';

  SP_EDIT_FROMLINE =
    'First line, 1-based (0 = start).';

  SP_EDIT_TOLINE =
    'Last line, 1-based (0 = end). At most 400 lines per call.';

  { limit y tail de delphi_read (B de la 1.29.3), medido en el state.db de
    Hermes desde el 12-nov: 13 SYS-015 contaban las lineas en vez de dar la
    ultima (offset+limit, como vault_read, 8; maxlines con startline o fromline, 4; lines, 1:
    offset y maxlines son alias, Lsp.PuertaDeLaLlamada) y 2 pedian el final de
    un log (tail=40; readtype=tail). El final lo resuelve ReadNumbered, que
    sabe cuantas lineas hay }
  SP_EDIT_LIMIT =
    'Number of lines from fromline. Not with toline.';
  SP_EDIT_TAIL =
    'Last N lines (end of a log). Not with fromline, toline or limit.';
  SR_READ_LIMIT_Y_TOLINE =
    '[READ-012 INVALID_PARAM] toline and limit both say where the read ends ' +
    '(toline = the last line, limit = how many from fromline): send one of ' +
    'them. Nothing was read.';
  SR_READ_TAIL_SOLO =
    '[READ-013 INVALID_PARAM] tail reads the last N lines on its own: send it ' +
    'without fromline, toline or limit. Nothing was read.';
  { %d = el tail pedido, %d = las que salen (el tope de una llamada) }
  SN_READ_TAIL_CORTADO_FMT =
    '[READ-014] tail=%d: these are the last %d lines, as many as one call ' +
    'shows; the ones before them, with fromline/toline.';

  { routine= (R7 de la 1.38): el agente sabe el nombre, no las lineas. En el state.db de Hermes, 889
    de 4.845 busquedas iban seguidas de un read con un tramo a ojo, y 651 read de otro del mismo fichero }
  SP_EDIT_ROUTINE =
    'A Pascal routine, whole, by name: TForm1.SaveClick or SaveClick.';
  SR_READ_RUTINA_SOLA =
    '[READ-015 INVALID_PARAM] routine reads that routine whole: send it without ' +
    'fromline, toline, limit or tail. Nothing was read.';
  { %s = el fichero, %s = el nombre pedido, %s = SF_READ_RUTINA_QUIZA_FMT o nada }
  SR_READ_RUTINA_NO_ESTA_FMT =
    '[READ-016 INVALID_PARAM] %s has no routine with a body called "%s".%s ' +
    'delphi_symbols lists what the file declares.';
  { las lineas con una cabecera de ese nombre }
  SF_READ_RUTINA_CABECERAS_FMT =
    ' There is a header with that name at line %s: a declaration, a routine nested in another, or one in an ' +
    'IFDEF branch; read there with fromline.';
  { %d = la linea, %s = la rutina que la contiene }
  SF_READ_RUTINA_DENTRO_DE_FMT =
    '%d (inside %s)';
  SF_READ_RUTINA_QUIZA_FMT =
    ' Is it %s?';
  { %s = el nombre pedido, %d = cuantas, %s = el fichero, %s = cada una con sus lineas, %s = como se pide una
    (uno de los dos trozos de abajo) }
  SR_READ_RUTINA_VARIAS_FMT =
    '[READ-017 INVALID_PARAM] "%s" is %d routines of %s: %s. %s Nothing was read.';
  SF_READ_VARIAS_POR_SU_CLASE =
    'Send the name with its class, or those lines in fromline and toline.';
  { ...y cuando todas se llaman IGUAL (las sobrecargas de una rutina o de un metodo, o la misma en las dos ramas
    de un IFDEF), el nombre con su clase no desempata: daba el mismo READ-017 (los dos tests de Fable sobre la r14
    de la 1.38, 25-dic-2026) }
  SF_READ_VARIAS_SOBRECARGAS =
    'They all carry that one name - overloads, or the branches of a conditional -, so the name does not tell ' +
    'them apart: read each by its lines, with fromline and toline.';
  SF_READ_RUTINA_CON_SUS_LINEAS_FMT =
    '%s (lines %d-%d)';
  { %d = la ultima linea de la rutina, %d y %d = el tramo que falta }
  SN_READ_RUTINA_SIGUE_FMT =
    '[READ-018] The routine goes on to line %d: the rest, with fromline=%d and ' +
    'toline=%d.';
  { la leida es la global; %s = su nombre, %s = los metodos que se llaman igual, con sus lineas }
  SN_READ_RUTINA_OTRAS_FMT =
    '[READ-020] This is the global %s. The same name, in a class: %s.';
  SR_READ_RUTINA_NO_ES_PASCAL_FMT =
    '[READ-019 INVALID_PARAM] routine reads a routine of a Pascal source (.pas .dpr ' +
    '.dpk .inc), and %s is not one. Nothing was read.';

  SP_EDIT_PATH_2 =
    'Absolute path of the Delphi file';

  { Que el ancla sea UNICA y que la sangria no cuente, dicho asi: con "la
    sangria puede omitirse" Qwen3.8 desempataba por sangria dos lineas
    iguales (medido el 5-oct-2026; el motor las da por la misma, EDIT-077). }
  { ...y un bloque de lineas seguidas vale como en edits (TandaDeUnBloque,
    EDIT-001 de la 1.20): dicho en lo que cabia del presupuesto de tools/list }
  SP_EDIT_OLD =
    'EDIT mode: line to replace - ONE full line copied from delphi_read ' +
    '(all after the | bar), or a block of consecutive lines. UNIQUE in ' +
    'the file; indentation does not count: text also on another line = ' +
    'add atline (occurrence inside edits).';

  SP_EDIT_ATLINE =
    'EDIT mode tie-break, anchor repeated in the file: 1-based number of ' +
    'the line to change (the refusal lists them)';

  SP_EDIT_DELETE =
    'DELETE mode: true = remove the "old" anchored line ENTIRELY ' +
    '(old+new="" only blanks it). BLANK line (no text to copy): delete + ' +
    'atline, no old: removed if blank. No "new".';

  SP_EDIT_INSERT =
    'INSERT mode (preferred for NEW routines/methods): "rutina-global" ' +
    'or "metodo". Placed at the legal boundary (unit or .dpr); "metodo" ' +
    'also writes the class declaration. Pass code, not old/new.';

  SP_EDIT_CODE =
    'INSERT mode: COMPLETE block of ONE routine (more: one call each), ' +
    'signature UNQUALIFIED (procedure Save; - not procedure ' +
    'TOrder.Save;) + begin..end;. NEVER the unit''s closing end. line. ' +
    'Method: attributes ([Test]) before the signature and directives ' +
    '(virtual; override; static;...) after it, written in code, go to ' +
    'the class declaration; implementation without them, as the IDE does.';

  SP_EDIT_INCLASS =
    'INSERT "metodo": exact class name (TOrderForm)';

  SP_EDIT_VISIBILITY =
    'INSERT "metodo" optional: private/protected/public/published (or ' +
    'strict private/protected); a missing section is created where the ' +
    'IDE keeps it. Empty = end of class. "published" on a form class ' +
    'without the keyword = implicit section after the class header ' +
    '(event handlers).';

  SP_EDIT_VISIBLE =
    'INSERT "rutina-global" optional: true = also declared in the ' +
    'interface section (visible outside the unit)';

  SP_EDIT_RESTORE =
    'RESTORE mode: true = restore from this tool''s backup. First call ' +
    'only shows what would be LOST; repeat with confirm=true to execute';

  SP_EDIT_CONFIRM =
    'Only with restore: execute, losses seen';

  SP_EDIT_ADDUSES =
    'ADDUSES mode: units to add to a uses clause of this .pas, separated ' +
    'by ; (System.SysUtils;UCustomer). Writes commas, terminator and a ' +
    'missing clause; skips units already in either section (a unit ' +
    'cannot be in both; one only under {$IFDEF}: USES-027). .dpr: ' +
    'LIBRARY units (no path, no section); a ' +
    'project unit: delphi_config add-unit; .dpk: add-unit / add-requires.';

  SP_EDIT_SECTION =
    'ADDUSES and REMOVEUSES: "interface" or "implementation". Default: ' +
    'implementation (adduses: a new unit goes there unless one of its ' +
    'types is used in the interface; one its form''s components need goes ' +
    'to the interface, where the IDE puts it on save).';

  SP_EDIT_REMOVEUSES =
    'REMOVEUSES mode: units to remove from the uses clause of "section", ' +
    'separated by ; - inverse of adduses. .dpr: LIBRARY units, as ' +
    'adduses (no section); a project unit, or .dpk: delphi_config ' +
    'remove-unit.';

  SD_EDIT_READ =
    'Reads a Delphi source file DECODED CORRECTLY: ANSI (machine''s code ' +
    'page), UTF-8 with or without BOM, UTF-16, UTF-32, detected for ' +
    'real. Returns lines as number|content; a delphi_edit anchor is ' +
    'everything after the bar, exactly. ALWAYS use this, not a generic ' +
    'read, for Delphi files: generic reads turn ANSI accents into ' +
    'U+FFFD, breaking every anchor.';

  SD_EDIT_PATCH =
    'SAFE editing of Delphi sources (.pas .dpr .dpk .inc, text ' +
    '.dfm/.fmx), real encoding and line endings kept. Modes: EDIT (old = ' +
    'full line(s) from delphi_read + new; fragment + atline: piece of a ' +
    'LONG line; edits: several), DELETE, INSERT (new routine or method ' +
    'at the legal spot, both halves), RESTORE, ADDUSES, REMOVEUSES. ' +
    'Refused: whole-file rewrites, binary designer files (TPF0), a form ' +
    'the IDE''s parser would not read. Backup, atomic write, audit ' +
    '(warns, never refuses); the answer shows the REAL lines read back ' +
    'from disk: use them as evidence. Generic tools destroy ANSI sources.';

  // Descripciones que estaban en linea en Mcp.Tools.FileOps.pas (paso 3d, 27-sep-2026)
  SP_FILE_PATH =
    'Absolute path, file or folder to delete (inside the workspace ' +
    'roots); wildcard (* ?) in the NAME: every match in its folder ' +
    '(Form1.*), all or none';

  SP_FILE_PATH_2 =
    'Absolute path, file or folder to move or copy; wildcard (* ?) in ' +
    'the NAME: every match in its folder (Form1.*)';

  SP_FILE_DEST =
    'Final absolute path (inside the workspace roots); wildcard in path: ' +
    'the FOLDER the matches go into. Parent folders created. Same parent ' +
    '= rename';

  SD_FILE_DELETE =
    'Delete files or folders inside the workspace, as an operator - NOT ' +
    'a hard delete: to a recoverable trash next to them; delphi_move ' +
    'undoes it. A wildcard in the name (Form1.*) takes every match: all ' +
    'go, or none. Jailed to the workspace roots; refused: a folder that ' +
    'is or holds a workspace root, a reference project (ReadOnlyRoots) ' +
    'or a read-only folder. Nothing else touched: projects listing it ' +
    'still do; the answer names each file pointing at it and a unit ' +
    'whose form stays behind, or the reverse. Drop a unit from a ' +
    'project: delphi_config remove-unit; to delete its files too, then ' +
    'delete <dir>\UX.* (unit and form at once).';

  SD_FILE_MOVE =
    'Move or rename files or folders inside the workspace, or COPY with ' +
    'copy=true (bring something in from a reference project), as an ' +
    'operator: what you name goes, nothing rewritten. Existing folder at dest: ' +
    'entries merge in, one by one; a FILE is never overwritten: if ' +
    'anything would land on one, nothing is written and the answer lists ' +
    'them. A move to a dest that does not exist is a rename and takes no ' +
    'copy (undo: move it back); one into a folder that exists copies the ' +
    'source to the recoverable trash first. Jailed: dest and a move''s ' +
    'source path inside the workspace roots. A move is a rename on its ' +
    'own drive (other drive: copy=true, then delphi_delete). Refused: a ' +
    'folder that is or holds a root, reference or read-only folder, or a ' +
    'dest that would hold one. All or nothing. Nothing re-pointed ' +
    '(projects, headers, paths): the answer names each file whose paths ' +
    'cross the border of what moved, the property to change when the ' +
    'build reaches it through one, and a unit left without its form or ' +
    'the reverse; delphi_config fix-references re-points a project. A ' +
    'unit and its form into a subfolder of their project: ' +
    'path=<dir>\UX.* dest=<subfolder>, then fix-references project=<its ' +
    '.dproj>.';

  // Descripciones que estaban en linea en Mcp.Tools.Messages.pas (paso 3d, 27-sep-2026)
  SP_MSGS_COMMAND =
    'read (default: delivers all pending mail in your box, then DELETES ' +
    'it) | check (titles and dates of waiting mail; nothing consumed)';

  SP_MSGS_AGENT =
    'Your agent id, as delphi_report''s "agent" (e.g. dsh, hermes). ' +
    'Omitted: the id your client declared at the handshake';

  // Descripciones que estaban en linea en Mcp.Tools.Scaffold.pas (paso 3d, 27-sep-2026)
  SP_CREATE_KIND =
    'project-console | project-vcl | project-fmx | project-library (DLL) ' +
    '| project-package (requires rtl; units go into contains via ' +
    'kind=unit or delphi_config add-unit) | project-test (green at ' +
    'birth) | project-group (.groupproj, empty) | form-vcl | form-fmx | frame-vcl | frame-fmx | datamodule | ' +
    'unit | include (never registered; for {$I}).';

  SP_CREATE_DIR =
    'Projects: ABSOLUTE target folder (created if missing). Units, ' +
    'forms, frames, data modules: optional SUBFOLDER relative to project ' +
    'folder, or absolute inside it, any depth (Domain\Models\Dto), ' +
    'created if missing, registered with that path; no "..". Empty: next ' +
    'to .dpr. kind=unit or include WITHOUT project: ABSOLUTE folder of ' +
    'the standalone file.';

  SP_CREATE_NAME =
    'Projects: project name. Forms, frames, data modules, units: unit ' +
    'name (e.g. UCustomers). include: file name (e.g. Defs).';

  SP_CREATE_PROJECT =
    'All kinds but projects: ABSOLUTE path of the .dpr, .dpk or .dproj ' +
    'registering the new unit (program uses, package contains). ' +
    'kind=unit: optional; without it, ABSOLUTE dir (standalone). ' +
    'kind=include: optional; with it, dir is relative to project folder.';

  SP_CREATE_FORMNAME =
    'Forms/frames/data modules, optional: instance name without T ' +
    '(default: Form+unit, Frame+unit, DM+unit)';

  SP_CREATE_ANCESTOR =
    'Forms/frames: class of a form or frame of this project to inherit ' +
    'from';

  SP_CFG_AUTOCREATE =
    'add-unit of a form or data module: no = project does not create it ' +
    'at startup (no Application.CreateForm in .dpr; "Available forms"); ' +
    'an existing CreateForm is removed. Default: yes.';

  SP_CREATE_AUTOCREATE =
    'Forms and data modules: no = project does not create it at startup ' +
    '(no Application.CreateForm in .dpr; "Available forms"). Default: ' +
    'yes.';
  // un si/no que no lo es (autocreate de delphi_create y de add-unit)
  SR_CREATE_AUTOCREATE_NO_ES_SINO_FMT =
    '[CREATE-041 INVALID_PARAM] autocreate="%s" is not a yes or a no: it takes yes/no ' +
    '(also true/false, 1/0, on/off), or nothing for yes. Nothing was done.';

  SP_CREATE_CONTENT =
    'kind=unit, optional: FULL source, written as given (in eol), ' +
    'registered in the same call (no empty skeleton first); its `unit ' +
    'X;` must match "name", must end in `end.`. Omitted: standard empty ' +
    'skeleton. kind=include: REQUIRED, the .inc text.';

  SP_CREATE_EOL =
    'kind=unit or include: line endings, "crlf" (default, Delphi standard) or "lf"';

  SD_CREATE_CREATE =
    'Create a NEW Delphi project: console/VCL/FMX (.dpr + buildable ' +
    '.dproj + main form), DLL, runtime PACKAGE (.dpk + .dproj, builds ' +
    'BPL+DCP in its folder, never installed), TEST project (DUnitX ' +
    'console runner, first fixture; what delphi_test runs). Or a NEW ' +
    'form, frame, data module or unit (.pas, .dfm/.fmx if visual), ' +
    'registered in the project (.dpr uses, Application.CreateForm for ' +
    'forms and data modules, .dproj). IDE-equivalent skeletons, IDE ' +
    'configured source encoding (UTF-8 with BOM if that is ANSI and ' +
    'content does not fit; an ASCII form, without BOM, as the IDE saves it).' +
    ' Never overwrites. EXISTING .pas joins a ' +
    'project via delphi_config add-unit.';

  // Descripciones que estaban en linea en Mcp.Tools.Styles.pas (paso 3d, 27-sep-2026)
  { lo que hace cada uno lo dice la descripcion: aqui se repetia entero, y
    el presupuesto de tools/list no da para dos copias (V152 de la 1.23.1) }
  SP_STYLE_COMMAND =
    'view (default) | get | set | clone | delete | insert | lint | build ' +
    '(the .bin.style/.res an app embeds)';

  SP_STYLE_PROJECT =
    'lint: project .dproj or folder whose .fmx/.pas files are scanned ' +
    'for StyleLookup. Default: parent of the styles folder';

  SP_STYLE_STYLE =
    'get/set/clone/delete/insert: StyleName of the style (top-level ' +
    'object), e.g. buttonstyle, cardstyle; insert without it: a new style';

  SP_STYLE_CHILD =
    'get, set, delete, insert, optional: part in the style, by StyleName ' +
    'or object name, as a path: background or background/text (insert: ' +
    'receiving part)';

  SP_STYLE_PROP =
    'set: property as written in the file: Fill.Color, Size.Height, ' +
    'Visible, TextSettings.Font.Size...';

  SP_STYLE_VALUE =
    'set: the value as a .style file writes it: xFFF6ECDB (colors ' +
    'AARRGGBB), 44.000000000000000000 (floats), True/False, ''text'' ' +
    '(strings quoted), Center (enums)';

  SP_STYLE_NAME =
    'clone: StyleName of the new style. insert: StyleName of the new part';

  { insert de una parte (C9 de la 1.32.0) }
  SP_STYLE_CLASSNAME =
    'insert: class of the new part (TRectangle, TFloatAnimation, ' +
    'TText...)';
  SP_STYLE_PROPS =
    'insert optional: its properties, Prop=value pairs separated by ; ' +
    '(Fill.Color=xFFF0F0F0;Align=Client), each value as set takes it';

  SP_STYLE_FILTER =
    'view optional: substring the StyleName must contain';

  SP_STYLE_DELETE =
    'set: true = remove the property instead of setting it';

  // Descripciones que estaban en linea en Mcp.Tools.TextEdit.pas (paso 3d, 27-sep-2026)
  SP_TEXT_PATH =
    'Absolute path (any plain text; Delphi files: delphi_edit)';

  SP_TEXT_ATLINE =
    'EDIT mode tie-break, anchor repeated in the file: 1-based number of ' +
    'the line to change (the refusal lists them)';

  SP_TEXT_DELETE =
    'DELETE mode: true = remove the "old" anchored line ENTIRELY ' +
    '(old+new="" only blanks it). BLANK line (no text to copy): delete + ' +
    'atline, no old: removed if blank. No "new".';

  SP_TEXT_CREATE_ =
    'CREATE mode: true = create a NEW file (never overwrites); UTF-8 (.rc, ' +
    '.ini: the machine''s ANSI if it fits), parent folders created';

  SP_TEXT_CONTENT =
    'CREATE mode: initial content of the new file (may be empty)';

  SP_TEXT_EOL =
    'CREATE mode: line endings "crlf" (default) or "lf"';

  SD_TEXT_TEXTEDIT =
    'SAFE editing of plain-text NON-Delphi files (.md .txt .html .js ' +
    '.css .sql .py .bat .ini .json .yml .xml - ANY plain text); ' +
    'delphi_edit discipline, no Pascal gates. Modes: EDIT (unique ' +
    'anchor of full line(s): old/new, atline tie-break; fragment + atline + ' +
    'new: piece of a LONG line such as a README paragraph), DELETE ' +
    '(delete=true + old), "edits" (several, all or nothing), CREATE ' +
    '(create=true + content). Encoding and line endings kept, backup, ' +
    'atomic write. Refused: whole-file rewrites, Delphi ' +
    'sources/designers (delphi_edit), .dproj/.groupproj (delphi_config), binaries. Read first with ' +
    'delphi_read; copy the anchor exactly.';

  // Descripciones que estaban en linea en Mcp.Tools.Vault.pas (paso 3d, 27-sep-2026)
  SP_VAULT_TARGET =
    'files (search by note NAME, a glob pattern such as *meeting*.md) | ' +
    'content (search INSIDE the notes, pattern is a regular expression)';

  { REQUIRED dicho aqui: el esquema ya no lo lleva en "required" porque puede
    llegar por un alias ([ConAlias], C2 de la 1.29.4), y el servidor lo exige }
  SP_VAULT_PATTERN =
    'REQUIRED (query= works too). Name glob if target=files (*.md, *delphi*), ' +
    'or a regular expression if target=content';

  SP_VAULT_SUBFOLDER =
    'Optional: vault-relative folder to narrow the search (projects, ' +
    'conventions...)';

  SP_VAULT_MAXRESULTS =
    'Results PER PAGE (default ' + PAGINA_VAULT + ', cap ' + TOPE_VAULT + ').';

  SP_VAULT_SEARCH_OFFSET =
    'Skip the first N results of the FULL list: pass the offset the ' +
    'previous answer gives; walking it reaches every result.';

  SP_VAULT_PATH =
    'RELATIVE path of the note inside the vault (projects/x/context.md). ' +
    'WITHOUT path it returns the rules + the index: do that when you ' +
    'start';

  SP_VAULT_OFFSET =
    'Optional: first line to return (1 = beginning)';

  SP_VAULT_LIMIT =
    'Optional: how many lines to return from offset';
  { tail de vault_read, el de delphi_read (SP_EDIT_TAIL): Hermes lo pidio 7 veces
    el 3-dic-2026 para el final de una nota de log }
  SP_VAULT_TAIL =
    'Optional: the last N lines (the end of a log note), instead of offset/limit';
  SR_VAULT_TAIL_SOLO =
    '[VAULT-044 INVALID_PARAM] tail reads the last N lines on its own: send it ' +
    'without offset or limit. Nothing was read.';
  { offset, limit y tail sin path se ignoraban en silencio, y llegaban las reglas enteras (el completo de Fable
    sobre la r14 de la 1.38, 25-dic-2026) }
  SR_VAULT_TROZO_SIN_PATH =
    '[VAULT-046 INVALID_PARAM] offset, limit and tail read part of ONE note: send path with them. Without ' +
    'path the answer is the rules of the vault, whole (AGENTS-VAULT.md; its index is MEMORY.md). Nothing was ' +
    'read.';
  { %d = el tail pedido, %d = las que salen: las ULTIMAS que caben en una
    respuesta (READ-014 de delphi_read, por lineas; aqui por caracteres) }
  SN_VAULT_TAIL_CORTADO_FMT =
    '[VAULT-045] tail=%d: these are the last %d lines, as many as one answer ' +
    'holds; the ones before them, with offset/limit.';

  SP_VAULT_PATH_2 =
    'RELATIVE path of the note (must exist)';

  SP_VAULT_CONTENT =
    'Markdown content to add, in the vault''s language';

  SP_VAULT_ANCHOR =
    'Optional: UNIQUE text after which to insert. Without anchor, it is ' +
    'appended at the end of the file';

  SP_VAULT_PATH_3 =
    'RELATIVE path of the new note (must NOT exist; never overwrites)';

  SP_VAULT_CONTENT_2 =
    'Full markdown content, with the structure/template the vault asks ' +
    'for';

  SP_VAULT_PATH_4 =
    'RELATIVE path of the note';

  SP_VAULT_OLD_TEXT =
    'Text to replace: it must appear EXACTLY ONCE in the file';

  SP_VAULT_NEW_TEXT =
    'New text that replaces it';

  // Descripciones que estaban en linea en Mcp.Tools.Workspace.pas (paso 3d, 27-sep-2026)
  SP_WS_ROOT =
    'REQUIRED (path= works too). Directory (recursive) or ONE file ' +
    '(.dproj, .dpr, .inc, .xml...) to search inside.';

  SP_WS_QUERY =
    'REQUIRED. Text on ONE line, case-insensitive: literal, or a regular ' +
    'expression with regex=true (line breaks refused).';

  SP_WS_REGEX =
    'true = query is a PCRE regular expression, case-insensitive; ^ and ' +
    '$ are line ends; \w and \b match ASCII letters only.';

  SP_WS_MAXRESULTS =
    'Hits PER PAGE (default ' + PAGINA_SEARCH + ', cap ' + TOPE_SEARCH +
    ') - not a global limit.';

  SP_WS_OFFSET =
    'Hits of the FULL list to skip: the previous answer''s nextOffset; ' +
    'paging until hasMore=false reaches every hit.';

  SP_WS_CONTEXT =
    'Lines around each hit, in its before and after (at most 10). Close ' +
    'hits share lines: those between are in the first hit''s after.';

  SP_WS_EXCLUDE =
    'Mask(s) of files to leave out: *_test.pas;Old*.pas';

  SP_WS_ROUTINE =
    'Only inside the routine(s) of this name: TForm1.SaveClick or SaveClick.';
  SN_SEARCH_RUTINA_NO_ESTA_FMT =
    '[SEARCH-012] No routine with a body called "%s" was found in these files (one nested in ' +
    'another is looked for by the name of the outer one): the query was not looked for anywhere.';
  { las que routine= no miro (Lsp.Rutinas.CabecerasSinMirar): %d = cuantos ficheros, %s = el nombre pedido,
    %s = fichero:linea de las primeras (con SF_READ_RUTINA_DENTRO_DE_FMT las anidadas), %s = SF_FILE_Y_MAS_FMT o nada }
  SN_SEARCH_RUTINA_SIN_MIRAR_FMT =
    '[SEARCH-013] %d file(s) hold a routine called "%s" that was NOT searched, because it is nested in another ' +
    'routine or sits in an IFDEF branch that could not be read as a routine: %s%s. Search there by the name of ' +
    'the outer routine, or without routine.';

  SP_WS_WHOLEWORD =
    'true = whole identifiers only.';

  SP_WS_PATTERN =
    'Mask(s) replacing the Delphi set: *.style, *.md or *.pas;*.dfm';

  SP_WS_ROOT_2 =
    'REQUIRED (path= works too). Directory to list recursively';

  SP_WS_PATTERN_2 =
    'Filename mask(s): *.pas or *.pas;*.dfm (default: Delphi source and ' +
    'project files)';

  SP_WS_DIRS =
    'true = SUBDIRECTORIES of root, one level, not files.';

  SP_WS_INCLUDETRASH =
    'true = also show the recoverable trash.';

  SP_WS_LIST_MAXRESULTS =
    'Entries PER PAGE (default and cap ' + PAGINA_LIST + ').';

  SP_WS_LIST_OFFSET =
    'Entries of the FULL list to skip: the previous answer''s nextOffset; ' +
    'paging until hasMore=false reaches every entry.';
  { los dos de los informes de Fable (26-nov-2026): cuanto ocupa cada carpeta y
    si dos ficheros son el mismo, sin salir del MCP }
  SP_WS_LIST_SIZES =
    'With dirs=true: per subfolder its files, bytes and newest file''s ' +
    'date, counting EVERYTHING inside (build output, trash). Slow on a ' +
    'big tree: walks each subfolder.';
  SP_WS_LIST_HASH =
    'true = sha256 per file (same sha256 = same content, whatever name), ' +
    'cached by size and date: a rewrite that keeps both keeps the old ' +
    'hash. Reads every file on the page: hash fewer with pattern or ' +
    'maxresults.';

  SP_WS_ROOT_3 =
    'Directory to search; empty: workspace roots.';

  SP_WS_NAME =
    'Optional name filter (substring, case-insensitive), e.g. "messenger"';

  SP_WS_MAXRESULTS_2 =
    'Projects PER PAGE (default ' + PAGINA_PROJECTS + ', cap ' + TOPE_PROJECTS + ').';

  SP_WS_OFFSET_2 =
    'Skip first N projects of the FULL list: pass previous answer''s ' +
    'nextOffset.';

  SP_WS_REPO =
    'Repository or any path in it; the repository ITSELF (root folder ' +
    'and .git) has to be inside your roots. clone: the DESTINATION ' +
    'folder (created if needed, inside your roots).';

  SP_WS_COMMAND =
    'status | diff | log | show | branch | switch | merge | stash | add ' +
    '| restore | untrack | commit | init | push | tag | config | clone | ' +
    'pull | fetch | ls-remote | worktree. Each takes ITS fields, no free ' +
    'arguments. merge, pull: always --ff-only (merge commit needed: ' +
    'refused). push: only adds to the remote, never overwrites or ' +
    'deletes. stash: never discards (no drop; pop keeps it on conflict); ' +
    'push with paths parks ONLY those, reset to HEAD (discards a file''s ' +
    'changes, keeping them). restore: always --staged (undoes an add). ' +
    'untrack: rm --cached (stops tracking those paths; files stay on ' +
    'disk). branch: only lists (new one: switch, create=true).';

  { los campos de delphi_git sin args (1.19.0): lo que USAMOS (David,
    14-oct-2026: "por defecto lo nuestro"; lo que haga falta despues se
    anade con su caso) }
  SP_GIT_PATHS =
    'Files or folders of this repo, a LIST (relative to it or absolute): ' +
    'status, diff, log, show, add, commit (adds them and commits ONLY them, ' +
    'one call), restore, untrack, stash push.';

  SP_GIT_TO =
    'diff, log: end of the range starting at ref.';

  SP_GIT_STAGED =
    'diff: the staged changes (next commit).';

  SP_GIT_FORMAT =
    'diff: stat | shortstat | name-only | words. log: oneline (default) | dated ' +
    '(hash, date, subject) | full.';

  SP_GIT_CONTEXT =
    'diff: context lines per change (1 or more).';

  SP_GIT_COUNT =
    'log: how many commits (default 20).';

  SP_GIT_SEARCH =
    'log: only commits adding or removing this text.';

  SP_GIT_GREP =
    'log: only commits whose message contains this.';

  SP_GIT_PATCH =
    'show: whole diff, not just the stat.';

  SP_GIT_BRANCH =
    'switch (create=true: a new name), merge, pull, clone.';

  SP_GIT_REMOTE =
    'A remote''s name in this repo: pull, fetch, push, ls-remote.';

  SP_GIT_ACTION =
    'stash: push (default) | pop | list. worktree: add | list | remove. ' +
    'merge: abort. add: update. commit: amend (not of pushed commits). ' +
    'fetch: prune. tag: delete (local tag in name, not on any remote).';

  SP_GIT_NAME =
    'tag: the new tag (none: list tags). config: user.name | user.email ' +
    '(no message: read the value a commit uses).';

  SP_WS_CREATE =
    'switch: true = create the branch and move to it (git switch -c).';

  SP_WS_MESSAGE =
    'commit: the message (without paths, it commits what add staged). tag: makes it ' +
    'annotated. stash push: its label. config: the value (none: read ' +
    'it). clone: repository URL.';

  SP_WS_PATH =
    'worktree add: a NEW folder inside your roots. worktree remove: one ' +
    'that action=list shows.';

  SP_WS_REF =
    'Commit, tag or branch (v1.3.2, main, HEAD~3). diff: the base. log: ' +
    'newest commit. show: that one. push: name to send. tag: what it ' +
    'marks. worktree add: the version.';

  { la salida de git por paginas (muro de la lista del 4-oct-2026: un diff
    de mas de 30000 caracteres salia cortado y no habia forma de ver el resto) }
  SP_WS_OFFSET_GIT =
    'Lines to skip when an answer did not fit one page: the offset its ' +
    'note gives.';

  SN_GIT_PAGINA_FMT =
    '[GIT-053] Lines %d-%d of %d: the answer is longer than one page. The ' +
    'rest: the same call with offset=%d - or narrow it (paths, ' +
    'format=stat, count).';

  SN_GIT_OFFSET_FUERA_FMT =
    '[GIT-054] offset=%d is past the end: the answer has %s.';

  { log sin -n: el servidor le pone un tope (%d commits) y no se decia: 20 de
    30 commits, y offset=20 daba GIT-054 (D7 de los revisores de cierre de la
    1.18.2). Que hay mas lo dice git: la misma orden con un commit mas. }
  SN_GIT_LOG_HAY_MAS_FMT =
    '[GIT-067] log shows %d commits when you give no count, and there are ' +
    'more: pass count (or a narrower range: ref and to) to see them. ' +
    'offset pages the lines of this answer, not the history.';

  { Una linea mas larga que la pagina sale cortada y la pagina siguiente
    empieza en la otra: su cola no se veia nunca, sin aviso (revision de la
    1.13.0). %s: sus numeros (1-based); %d: lo que se ensena de cada una. }
  SN_GIT_LINEA_CORTADA_FMT =
    '[GIT-055] Line(s) %s are longer than a page: only their first %d ' +
    'characters are shown, and offset does not reach the rest. Narrow it ' +
    '(paths, format=stat) or read the file.';

  { offset pagina la respuesta de una CONSULTA: branch y tag sin argumentos
    lo son, y su nota GIT-053 lo ofrecia mientras el parametro se rechazaba
    (revision de la 1.13.0). Con los que escriben no: repetir la llamada con
    offset la volveria a ejecutar. %s: el comando. }
  SR_GIT_OFFSET_SOLO_CONSULTA_FMT =
    '[GIT-056 INVALID_PARAM] offset pages the answer of a query, and this ' +
    '%s writes (with the fields it carries it creates or changes ' +
    'something; it does not list). Call it without offset. Nothing was ' +
    'done.';

  SP_WS_PATH_2 =
    'Absolute path of the file to download';

  SP_WS_OFFSET_3 =
    'Byte offset to start at (0 = beginning)';

  SP_WS_PATH_3 =
    'Absolute path to write ON the server, inside the workspace roots';

  SP_WS_CHUNKBASE64 =
    'One chunk of the file, base64-encoded';

  SP_WS_OFFSET_4 =
    'Byte offset of this chunk (0 = beginning); chunks in order, each at ' +
    'the bytes written so far.';

  { Lo que el servidor comprueba de verdad (Mcp.Tools.Workspace, upload): el
    fichero como queda al final de ESTA llamada; con offset=0, antes de
    escribir. Decia solo "en el ultimo trozo, el del fichero entero", y Hermes
    mando el del fichero entero en el primero de varios (UPLOAD-015) y el del
    trozo en otro (UPLOAD-011): pentest del 22-oct-2026, 1.22.1 }
  SP_WS_SHA256 =
    'Optional: SHA-256 of the file after this call (offset 0 through ' +
    'this chunk; on the last chunk, the whole file). Mismatch FAILS the ' +
    'call: at offset=0 nothing is written; later, the assembled file ' +
    'goes to the recoverable trash. A chunk''s own sum: chunksha256.';

  SP_WS_CHUNKSHA256 =
    'Optional: SHA-256 of THIS chunk''s decoded bytes, checked BEFORE ' +
    'writing; a bad chunk leaves nothing on disk.';

  SP_WS_DIR =
    'Directory to package: the build output, <project ' +
    'folder>\<Platform>\<Config> (e.g. Win64\Debug) unless delphi_config ' +
    'set-output moved it';

  SP_WS_OUTFILE =
    'Optional zip path ending in .zip (default: beside dir, ' +
    '<dirname>-deploy.zip). Existing .zip there replaced.';

  SD_WS_SEARCH =
    'Recursive text search in Delphi sources; skips IDE artifacts BELOW ' +
    'root (__history, Win32/Win64, dcu, .git...) unless one is named as ' +
    'root. Decodes the real encoding: accented text matches. Answer: ' +
    'folders = [{dir, files = [{name, hits = [{line (1-based, as ' +
    'delphi_read), line0 and character0 (0-based, for LSP tools), in ' +
    '(its routine), text}]}]}]. A file over 8 MB is not read; the answer names it.';

  SD_WS_LIST =
    'Recursive list of Delphi source and project files (or a mask) under ' +
    'a directory; skips IDE artifacts BELOW root ' +
    '(Win32/Win64/Debug/Release...) unless one is named as root; counts ' +
    'hidden entries matching the mask. Answer: folders = [{dir, files = ' +
    '[{name, size, modified}]}]. dirs=true: SUBDIRECTORIES of root, one ' +
    'level (folders = [{dir, dirs = [names]}]) - to browse the machine ' +
    '(where to create or find projects). includetrash=true adds the ' +
    'recoverable trash (__delphi-patch): find what delphi_delete moved, ' +
    'restore it with delphi_move.';

  SD_WS_GIT =
    'Whitelisted git operations on a repository of this machine. Rules ' +
    'per command: see "command". clone: fastest way to get a repo onto ' +
    'the server. worktree: ANOTHER version of the repo beside it, to ' +
    'build and compare, touching no working tree (you remove it). ' +
    'push/pull: credentials and each remote as stored on the server.';

  SD_WS_INSTALLS =
    'Every RAD Studio installation on this machine: version, root ' +
    'directory, whether it ships DelphiLSP.exe and rsvars.bat (msbuild), ' +
    'self-declared name, personality, edition, build, installedUpdate ' +
    '(installer''s label). activeForLsp: the one THIS server uses, pinned ' +
    'by [Server] DelphiVersion (the answer''s "requested"); requestedUpdate: ' +
    '[Server] DelphiUpdate, if declared. Read-only.';

  SD_WS_PROJECTS =
    'Find Delphi projects (.dproj/.groupproj) under a directory (empty ' +
    'root: workspace roots), optional name filter. Answers "open project ' +
    'X" without knowing disk layout. Answer in PAGES (maxresults, ' +
    'offset), grouped by folder; repos: [{dir, branch}], each repository ' +
    'once; a project''s is the longest dir holding it.';

  SD_WS_UPLOAD =
    'Upload a file TO the server in base64 chunks (mirror of ' +
    'delphi_fetch): binaries (.res, icons, images), archives, reference ' +
    'material. Chunks in order: offset=0 creates/truncates; later ' +
    'offsets append, each equal to the current size. Only inside the ' +
    'workspace roots; creates parent folders; a fresh upload over a file ' +
    'first backs it up to the recoverable trash. SOURCE CODE: use ' +
    'delphi_edit / delphi_textedit.';

  SD_WS_PACKAGE =
    'Zip a build-output directory ON the server into one deploy artifact ' +
    '(recursive; skips *.dcu, dcu\, IDE''s __history/__recovery, trash), ' +
    'for ONE delphi_fetch. Standard way to bring a GUI app to the client ' +
    'machine: delphi_build -> delphi_package -> delphi_fetch.';

  // Excepciones que estaban en linea en Lsp.BuildRunner.pas (paso 3e, 27-sep-2026)
  SE_BUILD_CREATEPIPE_FAILED =
    'CreatePipe failed';

  { --install o --uninstall: el instalador de servicios de la RTL (Vcl.SvcMgr,
    FindCmdLineSwitch) solo lee /x y -x, asi que no instalaba nada, en silencio
    (forma 12 del revisor del paisaje de la 1.26) }
  SE_SERVICIO_INTERRUPTOR_DOBLE_GUION =
    'The Windows service installer reads /install or -install (and /uninstall or ' +
    '-uninstall), not --install or --uninstall: nothing was installed or removed. ' +
    'Run it again with /install or /uninstall, elevated.';

  SE_BUILD_CREATEPROCESS_FAILED_FMT =
    'CreateProcess failed (%d)';

  SR_BUILD_DPROJ_NO_EXISTE_FMT =
    '[BUILD-043 NOT_FOUND] The project %s does not exist. ' +
    'delphi_projects lists the .dproj files of your roots.';

  SR_BUILD_VERBOSITY_FMT =
    '[BUILD-044 INVALID_PARAM] verbosity "%s" does not exist: quiet (the ' +
    'default), normal or verbose.';

  SE_BUILD_RAD_STUDIO_INSTALLATION_DISCOVERED =
    'No RAD Studio installation discovered.';

  { el DelphiLSP.exe de la instalacion esta donde la sesion escribe: correria
    como el servicio, fuera de contenedor (ProgramaFueraDelAgente, como
    paclient y adb; revisor del paisaje de la 1.27, B6). %s = su ruta }
  SR_LSP_EXE_DONDE_ESCRIBE_FMT =
    '[LSP-053 DENIED] The DelphiLSP.exe this server would start (%s) is in a ' +
    'folder this session can write, so it is not run: it would run as this ' +
    'server. The operator keeps the RAD Studio installation outside the ' +
    'workspace roots.';

  SE_BUILD_RSVARS_BAT_FOUND_FMT =
    'rsvars.bat not found: %s';

  { msbuild se lanza sin cmd.exe, por su RUTA, buscada solo en el PATH que
    pone rsvars.bat (2an de la 1.18.2): si alli no esta, o rsvars.bat no se
    lee, no se compila. %s = rsvars.bat. }
  SR_BUILD_MSBUILD_NO_ENCONTRADO_FMT =
    '[BUILD-048 NOT_FOUND] msbuild.exe was not found in the PATH that %s sets ' +
    '(a copy in a folder this session can write does not count), so nothing ' +
    'was built. The RAD Studio installation needs repairing.';

  // Excepciones que estaban en linea en Lsp.Patch.pas (paso 3e, 27-sep-2026)
  SF_EDIT_CARACTER_NO_EXISTE_FMT =
    'The character "%s" (U+%s) does not exist in %s';
  { ...y un sustituto SUELTO, sin el caracter crudo (en el JSON de la
    respuesta seria otro sustituto suelto): no es un caracter en ninguna
    codificacion (codificacion M1 del revisor de version de la 1.18.0) }
  SF_EDIT_SUSTITUTO_SUELTO_FMT =
    'U+%s is half of a surrogate pair without its other half - not a ' +
    'character in any encoding (one above U+FFFF cut in two?)';

  { ...y en el VALOR de cadena de un form (designer set, styles set): se
    escribe como #N, en ASCII, y el codificador, que niega el suelto en un
    texto (EDIT-078), ya no lo ve. %s = SF_EDIT_SUSTITUTO_SUELTO_FMT. }
  SR_DSGN_LITERAL_SUELTO_FMT =
    '[DSGN-146 DENIED] %s. A form writes each such character of a string ' +
    'as #N, so it would be saved as that half and loaded back as that half, ' +
    'which no encoding can write or show. Nothing was written.';

  { ...y el que YA trae un form UTF-16 que to-text convierte (pasa por el
    binario: el parser lo lee en UTF-8 y lo escribia como U+FFFD, otro
    caracter, sin decirlo; R7 del revisor propio del punto 4 de la 1.18.2,
    entonces en to-binary, que ya no lee un form ancho - A28 de la 1.23). %s
    = SF_EDIT_SUSTITUTO_SUELTO_FMT, %d = la linea. }
  SR_DSGN_FORM_SUELTO_BINARIO_FMT =
    '[DSGN-147 DENIED] %s, on line %d of the form. In binary it would become ' +
    'U+FFFD, a different character, so nothing was converted: put the whole ' +
    'character back, or remove the half, first.';

  { Lo que el rename final no pudo con un codigo que no es "ocupado" ni
    "acceso denegado" (esos, SYS-027 / SYS-028): decia "otro proceso lo
    tiene" de cualquier codigo (septima revision). }
  SR_EDIT_RENAME_ATOMICO_FALLIDO_FMT =
    '[EDIT-106 DENIED] Could not replace %s: Windows refused the final ' +
    'rename (error %d: %s). Nothing was written.';

  // Excepciones que estaban en linea en Lsp.References.pas (paso 3e, 27-sep-2026)
  SE_LSP_THIDDENCOUNT_MOTIVO_SIN_CAJON_FMT =
    'THiddenCount: reason with no bucket "%s"';

  SR_LSP_LINE_OUT_RANGE_FMT =
    '[LSP-031 INVALID_PARAM] Line %d does not exist in that file (lines ' +
    'count from 0 here; delphi_read numbers them from 1).';

  SR_LSP_NO_IDENTIFIER =
    '[LSP-030 INVALID_PARAM] There is no identifier at that position: ' +
    'line and character count from 0 here and must point INSIDE a name ' +
    '(delphi_read numbers lines from 1).';

  // Excepciones que estaban en linea en Mcp.Tools.Config.pas (paso 3e, 27-sep-2026)
  SR_CFG_SIN_DEFINIDOR_FMT =
    '[CFG-104 DENIED] The .dproj has no definer PropertyGroup for %s - the ' +
    'one the IDE writes when it declares a configuration (its Condition ' +
    'names $(Config) and the key Cfg_N) and without which msbuild never ' +
    'reads the groups of that build. Open the project once in the IDE (it ' +
    'writes them) and try again.';

  // Excepciones que estaban en linea en Mcp.Vault.Session.pas (paso 3e, 27-sep-2026)
  // Excepciones que estaban en linea en Lsp.Client.pas (paso 3e, 27-sep-2026)
  SE_LSP_LSP_REQUEST_TIMED_OUT_FMT =
    'LSP request "%s" timed out after %d ms';

  SE_LSP_LSP_RESPONSE_VALID_JSON_FMT =
    'LSP response to "%s" is not valid JSON';

  // Excepciones que estaban en linea en Lsp.Transport.Process.pas (paso 3e, 27-sep-2026)
  SE_LSP_LSP_EXECUTABLE_FOUND_FMT =
    'LSP executable not found: %s';

  SE_LSP_CREATEPROCESS_FAILED_FMT =
    'CreateProcess failed (%d) for %s';

  SE_LSP_TRANSPORT_STARTED =
    'Transport not started';

  { (el motor parado por el servidor: SR_LSP_ENGINE_STOPPED, con etiqueta,
    junto a SR_LSP_FOLDER_LEAVING_FMT) }

  SE_LSP_WRITEFILE_LSP_STDIN_FAILED_FMT =
    'WriteFile to LSP stdin failed (%d)';

  // El puerto ocupado al arrancar (issue #5, 27-sep-2026): Indy solo decia
  // "Could not bind socket." - ni que puerto, ni por que, ni que hacer
  SE_SYS_PORT_TAKEN_FMT =
    'Could not listen on port %d (%s): another program is already ' +
    'listening there - most often another copy of this server (the tray, ' +
    'the DelphiLspMcp Windows service, or a terminal with --http) - or ' +
    'Windows keeps that port reserved. Close the other one, or pick another ' +
    'port with [Server] Port= in the settings.ini next to DelphiLspMcp.exe.';

  // Textos que estaban en linea en DelphiLspMcp.dpr (el resto, 27-sep-2026)
  SL_SYS_SERVICE_HTTP_FMT =
    'DelphiLSP MCP Service v%s (HTTP :%s%s)';

  // Textos que estaban en linea en Lsp.BuildRunner.pas (el resto, 27-sep-2026)
  SF_NINGUNO =
    '(none)';

  SF_BUILD_LINKER_RESUMIDA_FMT =
    '  Linker command line: --sysroot %s  (+%d -L paths omitted: they ' +
    'are the same 2 KB in every build)';

  // Textos que estaban en linea en Lsp.Scaffold.pas (el resto, 27-sep-2026)
  SF_CREATE_CLASE_FRAME =
    'frame';

  SF_CREATE_CLASE_DATA_MODULE =
    'data module';

  SF_CREATE_CLASE_FORM =
    'form';

  // Textos que estaban en linea en Lsp.Service.pas (el resto, 27-sep-2026)
  SD_SYS_SERVICE_DESCRIPTION =
    'Remote control of Delphi over MCP: semantic navigation, safe ' +
    'editing, build and git for AI agents working from any platform.';

  SF_SYS_ALL_INTERFACES =
    'all interfaces';

  SL_SYS_STOPPING_FMT =
    '%s stopping: %s';

  // Textos que estaban en linea en Lsp.Transport.Process.pas (el resto, 27-sep-2026)
  SE_LSP_CREATEPIPE_STDOUT_FAILED =
    'CreatePipe (stdout) failed';

  SE_LSP_CREATEPIPE_STDIN_FAILED =
    'CreatePipe (stdin) failed';

  // Textos que estaban en linea en Mcp.Tools.Adb.pas (el resto, 27-sep-2026)
  SK_ADB_KEY_ENVIADA_FMT =
    '[ADB-026] KEY %s %s';

  // Textos que estaban en linea en Mcp.Tools.DelphiLsp.pas (el resto, 27-sep-2026)
  SN_LSP_NO_SE_PUEDE_LEER =
    '[LSP-028] cannot be read';

  // Textos que estaban en linea en Mcp.Tools.PAServer.pas (el resto, 27-sep-2026)
  SN_PAS_MACOS_FETCH_OPEN_PKG =
    '[PAS-046] macOS: fetch, then open the .pkg to install, and run ' +
    'PAServer (port ' + PUERTO_DE_PASERVER + ').';

  SN_PAS_WINARM_FETCH_RUN_SETUP =
    '[PAS-047] Windows on ARM: fetch and run the setup, then start ' +
    'PAServer.';

  SN_PAS_DOS_DISTROS_MISMO_SYSROOT =
    '[PAS-048] two distros inside the same sysroot';

  SF_PAS_STATUS_READY_NATIVE =
    'ready (native Windows target, no PAServer needed)';

  SF_PAS_STATUS_READY_SDK =
    'ready (SDK present)';

  SF_PAS_STATUS_NEEDS_PROFILE_SDK =
    'needs a PAServer profile + SDK (see command=packages)';

  SF_PAS_PULL_ALREADY_UP_TO_DATE =
    'already up to date';

  SF_PAS_PULL_SKIPPED_NOT_TARGET =
    'skipped (not on this target)';

  // Textos que estaban en linea en Mcp.Tools.Workspace.pas (el resto, 27-sep-2026)
  SF_GIT_TRUNCATED =
    '... (truncated)';

  SF_WS_UPTIME_S_FMT =
    '%ds';

  SF_WS_UPTIME_M_S_FMT =
    '%dm %ds';

  SF_WS_UPTIME_H_M_FMT =
    '%dh %dm';

  SF_WS_UPTIME_D_H_FMT =
    '%dd %dh';

  SD_WS_WORKSPACE_FMT =
    'The lay of the land on the SERVER: the workspace roots this server ' +
    'operates within (your entire allowed universe here), the access ' +
    'level (read-write / read-only), the [Workspace.<name>] section of ' +
    'the server this token is scoped to ("workspace"), your agent ' +
    '("agent", your delphi_messages/delphi_report folder), and the ' +
    'active RAD Studio by version AND by name (activeDelphiName / ' +
    'Personality / Edition / Build - use them when you look anything up ' +
    'for this Delphi), plus delphiUpdateRequested if declared. It also says WHO ' +
    'is answering ("server"): version, start mode (tray / service / ' +
    'console), transport, pid, uptime, open sessions, machine ("host") ' +
    'and Windows account - how to check a deployment. %s Call this FIRST.';

  SF_WS_JAIL_CERRADA_FMT =
    'closed (%s): every path is refused (GUARD-030)';

  SF_WS_JAIL_NONE =
    'none (no [Workspace.<name>] Roots: a tokenless local process may ' +
    'read any path and changes nothing in the projects - see "access")';

  SF_WS_SUBCARPETAS_REGISTRADAS_FMT =
    '%s  (+%d registered subfolders)';

  // Textos que estaban en linea en UTrayMain.pas (el resto, 27-sep-2026)
  SF_SYS_TRAY_CAPTION_FMT =
    'DelphiLSP MCP Service v%s - %s';

  { El cuadro de la bandeja que no puede abrir su puerto: el motivo
    (SE_SYS_PORT_TAKEN_FMT) y lo que hace despues. }
  SF_SYS_TRAY_SIN_PUERTO_FMT =
    '%s'#13#10#13#10'This copy closes now.';

  SF_SYS_TRAY_HINT_FMT =
    'DelphiLSP MCP Service v%s'#13#10 +
    '%s';

  // Textos que estaban en linea en Lsp.Patch.pas (el resto, 27-sep-2026)
  SF_EDIT_METRICAS_FMT =
    'bytes=%d breaks=%d CRLF=%d loneLF=%d accents=%d corruption(U+FFFD)=%d';
  { ...y otro BOM detras del suyo (Lsp.Deteccion.EmpiezaPorOtroBom) }
  SF_EDIT_METRICAS_OTRO_BOM =
    ' secondBOM=yes (an invisible mark at the start of line 1: the compiler refuses it, E2029; ' +
    'replace line 1 with its own text and it goes)';
  // los contadores cuando no hay nada que mirar (Lsp.Deteccion.Auditoria): sin
  // U+FFFD, sin CR suelto y un solo tipo de salto; los acentos se quedan,
  // dicen si la codificacion importa (revisor de tokens, 4-oct-2026)
  SF_EDIT_AUDITORIA_LIMPIA_FMT =
    'audit=clean accents=%d';
  SF_EDIT_ANTES_DESPUES_FMT =
    '  before:  %s'#10 +
    '  after:   %s';

  // la ruta solo cuando la copia es NUEVA: en cada edicion del mismo fichero
  // salia otra vez entera (revisor de tokens, 4-oct-2026)
  SF_EDIT_COPIA_YA_EXISTIA =
    'already existed (the first one of today stays)';

  SF_EDIT_EDAD_MIN_FMT =
    '%d min';

  SF_EDIT_EDAD_HORAS_MIN_FMT =
    '%d h %.2d min';

  SF_EDIT_EDAD_DIAS_FMT =
    '%d day|%d days'; // MsgCuenta

  SF_EDIT_PISTA_Y_MAS_FMT =
    '  ...and %d more';

  SF_EDIT_NO_ES_OBJETO =
    'not an {old,new} object';

  { Otra forma que la de una cita (N|texto, de CitaDeLinea): con '%d| (line
    removed)' un lector de citas la tomaba por una linea que decia eso
    (revision de paisaje de la 1.13.0) }
  SF_EDIT_LINEA_QUITADA_FMT =
    '(line %d removed)';

  SF_EDIT_EN_OBJETO_FMT =
    '  (in %s)';
  { El eco de una entrada de una tanda que escribio VARIAS lineas: hasta cual
    (Lsp.Patch.EcoDeEntrada; S4 de la 1.32: solo ensenaba la primera) }
  SF_EDIT_ECO_HASTA_FMT =
    '  (through line %d)';

  SF_EDIT_OK_BLOQUE_LINEAS_FMT =
    '  %d OK (block of %d lines)';

  SF_EDIT_OK_ANCLA_FMT =
    '  %d OK: %s';

  SF_EDIT_SIN_CAMBIOS_ANCLA_FMT =
    '  %d UNCHANGED (it already says that): %s';

  SR_EDIT_DESDE_MAS_ALLA_FINAL_FMT =
    '[READ-010 INVALID_PARAM] %s  encoding=%s  eol=%s  %s'#10 +
    'The file has %s; fromline=%d is past the end.';

  { El eol de READ-005/010 de un fichero sin NINGUN salto: decia CRLF, el que
    pondria quien escriba (Lsp.Patch.ReadNumbered; menor del test completo de
    Hermes con qwen4-35b, 1.32) }
  SF_READ_SIN_SALTOS =
    'none (CRLF when one is written)';

  SK_EDIT_LECTURA_NUMERADA_FMT =
    '[READ-005] %s  encoding=%s  eol=%s  %s'#10 +
    'Lines %d-%d of %d (N|text: the anchor is the text after the bar):'#10 +
    '%s%s';

  SK_EDIT_LECTURA_VACIO_FMT =
    '[READ-006] %s  encoding=%s  eol=%s  %s'#10 +
    'The file is EMPTY (0 lines).';

  SF_EDIT_NINGUNA_YA_EN_COPIA =
    '  (none: the current file has no lines that are not already in the ' +
    'backup)';

  SF_EDIT_Y_MAS_FMT =
    '  ... and %d more';

  SF_EDIT_VISIBLE_IGNORADO_PROGRAM =
    '(visible ignored: a program has no interface section)';

  SK_EDIT_INSERT_RUTINA_DPR_FMT =
    '[EDIT-102] INSERT rutina-global (.dpr): placed AFTER line %d ' +
    '(|%s|), between the uses and the main block - the legal boundary in ' +
    'a program.'#10 +
    '%s%s';

  SF_EDIT_VISIBLE_DECLARACION_ANADIDA_FMT =
    '--- visible: declaration ''%s'' added at the end of the interface ---';

  SF_EDIT_VISIBLE_NO_PUDE_ANADIR =
    '*** visible: could NOT add the declaration to the interface - write ' +
    'it with old/new. ***';

  { la regla de la seccion (FinDeSeccion): la palabra en el CODIGO, este donde
    este en su linea; decia "ninguna linea que solo diga implementation", la
    regla de antes de P10 (revisor del paisaje de la 1.27, B2) }
  SF_EDIT_VISIBLE_NO_ENCUENTRO_IMPLEMENTATION =
    '*** visible: the unit has no ''implementation'' in its code (a comment ' +
    'or a string does not count); add the declaration with old/new. ***';

  SK_EDIT_INSERT_RUTINA_ANTES_FMT =
    '[EDIT-103] INSERT rutina-global: placed BEFORE line %d (|%s|), the ' +
    'legal boundary chosen by the tool.'#10 +
    '%s%s';

  { Ya habia una rutina con ese nombre: se AVISA, no se niega (dcc dira si es
    la misma; "metodo" si la niega porque escribe las dos mitades). Se
    insertaba a ciegas (decima revision). }
  SN_EDIT_RUTINA_YA_EXISTE_FMT =
    '  [EDIT-116] WARNING: a routine named %s already exists at line %d (a ' +
    'global routine, or a method declaration with that name). If it is the ' +
    'same global routine, dcc will report the duplicate: check before building.';

  SF_EDIT_CLASE_YA_DECLARABA_FMT =
    'the class ALREADY declared ''%s'' (line %d) and NO second declaration ' +
    'is added (if you wanted an OVERLOAD, its declaration goes with ' +
    'old/new)';

  SK_EDIT_INSERT_METODO_SOLO_IMPL_FMT =
    '[EDIT-104] INSERT metodo in %s: %s. Only the implementation was ' +
    'written.'#10 +
    '--- Implementation ''%s'' at the legal boundary ---'#10 +
    '%s';

  SK_EDIT_INSERT_METODO_DOS_MITADES_FMT =
    '[EDIT-105] INSERT metodo in %s: the tool did BOTH halves.%s'#10 +
    '--- Half 1: declaration ''%s'' inside the class ---'#10 +
    '%s'#10 +
    '--- Half 2: implementation ''%s'' at the legal boundary ---'#10 +
    '%s';

  SF_EDIT_NO_LOCALIZAR_LINEA_NUEVA =
    '(could not locate the new line)';

  { %s = la cabecera escrita; %s = donde cayo (SF_EDIT_EN_EL_CUERPO_DE_FMT o
    SF_EDIT_TRAS_LAS_DECLARACIONES), por EL lector de rutinas. Lo decia la
    linea de encima, y dos declaraciones seguidas en un interface avisaban
    (18-oct-2026) }
  SN_EDIT_POSIBLE_INSERCION_METODO_FMT =
    '[EDIT-101] *** POSSIBLE INSERTION INSIDE A METHOD: the signature ' +
    '''%s'' ended up inside %s, where no routine can be declared. ' +
    'Check the begin/end balance; if the method was split, restore with ' +
    'restore:true. ***';
  SF_EDIT_EN_EL_CUERPO_DE_FMT = 'the body of %s (lines %d-%d, between its begin and its end)';
  SF_EDIT_TRAS_LAS_DECLARACIONES =
    'the code after the declarations (the main begin..end, initialization, or past the final end)';

  SF_EDIT_ECO_ESCRITURA_FMT =
    '%s'#10 +
    '  encoding=%s  eol=%s  backup=%s'#10 +
    '%s'#10 +
    '  ' + SF_LINEAS_JUNTO_AL_CAMBIO + #10 +
    '%s';

  SN_EDIT_RELECTURA_FALLIDA_FMT =
    '[EDIT-108] WRITTEN, but the file could not be re-read to show it ' +
    '(another process took it right after: %s). What is shown is what ' +
    'was written.';

  { La linea entre la cabeza y la cola del eco de un bloque escrito largo
    (Lsp.Patch.NotaDeEcoRecortado): cuantas no se ensenan y el delphi_read que
    las ensena. Una sustitucion de 323 lineas devolvia 457 (informe de fable,
    6-nov; I34 del cierre). Lleva [cuantas, fichero, desde, hasta]. }
  SF_EDIT_ECO_RECORTADO_FMT =
    '  ... %d lines written here are not repeated (the audit above covers the whole ' +
    'file): delphi_read path=%s fromline=%d toline=%d shows them';

  SR_EDIT_VISIBLE_DESHECHO_FMT =
    '[EDIT-109 DENIED] visible=true: the declaration could not be added ' +
    'to the interface, so NOTHING was written (the routine would have ' +
    'been private to the unit, which is not what you asked for). %s';

  // Textos que estaban en linea en Lsp.TextEdit.pas (el resto, 27-sep-2026)
  SF_TEXT_ASCII_COMPATIBLES =
    'ascii (utf8/ansi compatible)';

  // Textos que estaban en linea en Mcp.Tools.TextEdit.pas (el resto, 27-sep-2026)
  SP_TEXT_NEW =
    'EDIT mode: new text, may be several lines. To insert code: anchor ' +
    'on an existing line, return it inside new plus the added lines';

  // Textos que estaban en linea en Mcp.Tools.DelphiPatch.pas (el resto, 27-sep-2026)
  SP_EDIT_NEW =
    'EDIT mode: new text, may be several lines. To insert code: anchor ' +
    'on an existing line, return it inside new plus the added lines';

  // Textos que estaban en linea en Lsp.Changeset.pas (el resto, 27-sep-2026)
  SF_CHSET_YA_EXISTE_FMT =
    '%s already exists';

  SF_CHSET_NO_EXISTE_FMT =
    '%s does not exist';

  SF_CHSET_LINEA_NO_EXISTE_FMT =
    'line %d does not exist (%s has %d)';

  // %s: la linea que hay, citada (Lsp.Mascara.CitaDeLinea): el agente la
  // copia, y entre comillas a mano salia enmascarada en el JSON del preview
  SF_CHSET_LINEA_NO_ESPERADA_FMT =
    'line %d is not the expected one; it is:'#10'  %s';

  { una operacion que ancla en la linea que escribe otra anterior del mismo
    fichero (Hermes, 15-oct-2026: el preview decia limpio y el commit
    deshacia la tanda). %d: la linea (antes del lote), %d: la otra operacion }
  SF_CHSET_LINEA_YA_ESCRITA_FMT =
    'line %d is the one operation %d of this changeset writes: every anchor ' +
    'resolves against the file as it was before the changeset, so this one ' +
    'would land on what that operation left. Fold both into one operation, ' +
    'or use delphi_edit edits= for several edits of one file';

  SF_CHSET_DESTINO_YA_EXISTE_FMT =
    'the destination already exists: %s';

  SF_CHSET_ANCLA_PENDIENTE =
    'pending';

  SF_CHSET_MISMO_NUMERO_LINEAS =
    '  (same number of lines)';

  SF_CHSET_LINEAS_EN_TOTAL_FMT =
    '  (%s%d lines in total)';

  // Textos que estaban en linea en Mcp.Tools.Config.pas (el resto, 27-sep-2026)
  SF_CFG_NO_VCL_WINDOWS_ONLY =
    'no (VCL = Windows only; use FMX or a console app to target ' +
    'Linux/macOS/mobile)';

  SF_CFG_YES_FMX_CONSOLE_TARGET =
    'yes (FMX/console can target other platforms)';

  SR_CFG_NO_ENCUENTRO_BLOQUE_PLATFORMS =
    '[CFG-101 DENIED] Cannot find a <Platforms>...</Platforms> ' +
    'block in the .dproj.';

  SF_CFG_RAD_STUDIO_DEFAULT =
    '(the default of delphi_create)';

  SF_CFG_SIN_DEFINIR =
    '(not set)';

  { el "before" de CFG-081 cuando la carpeta estaba en mas de un grupo: el
    valor y la Condition de su PropertyGroup, tal cual (D4, 1.20.1) }
  SF_CFG_VALOR_EN_GRUPO_FMT =
    '%s in the group where %s';

  SF_CFG_VALOR_EN_GRUPO_SIN_CONDICION_FMT =
    '%s in a group with no condition';

  SF_CFG_TODAS_PLATAFORMAS_BASE =
    'all platforms (base group)';

  SR_CFG_DEPLOYPROJ_SIN_CIERRE_PROJECT =
    '[CFG-103 DENIED] The .deployproj has no </Project>; open it ' +
    'in the IDE and try again.';

  SF_CFG_SUFIJO_NO_VA_DPROJ_FMT =
    'The suffix "%s" does not go into the .dproj (the VERSIONINFO is ' +
    'numeric): keep it wherever your project records its version (a ' +
    'constant, the CHANGELOG).';

  SF_CFG_EN_NUMEROS_Y_CLAVES_FMT =
    '%s in the numbers and %s in the keys';

  { view: la version es la del build por defecto; otros builds del proyecto
    (otra plataforma u otra configuracion) llevan otra (C16 de la 1.26), o la
    clave esta escrita dos veces: el build toma la PRIMERA, la que lee view
    (C3 del cierre de la 1.28, medido en el exe) }
  SF_CFG_VERSION_EN_OTROS_FMT =
    '%s also written in this project - for another platform or configuration, or the ' +
    'same key written twice (version is what the default build takes: its first key, ' +
    'measured; set-version writes the same one everywhere)';

  { set-version en un proyecto que no incluye la version en sus binarios: el
    build no mete el recurso (medido el 17-oct-2026: sin IncludeVerInfo el exe
    sale sin version, con las claves y los numeros escritos). }
  SF_CFG_VERSION_NO_INCLUIDA =
    'The project does not include the version in its binaries ' +
    '(VerInfo_IncludeVerInfo is true in no configuration): the version is ' +
    'written, and the binaries carry it with include=true (what the IDE''s ' +
    '"Include version information", Project Options > Version Info, does).';

  { set-version con include=true: %d = los grupos donde quedo a true. }
  SF_CFG_VERSION_INCLUIDA_FMT =
    'The binaries carry it: VerInfo_IncludeVerInfo=true in %d group(s), ' +
    'the ones that hold the version keys.';

  // Textos que estaban en linea en Lsp.Dproj.pas (el resto, 27-sep-2026)
  SF_CFG_VCL_SOLO_WINDOWS_FMT =
    'the project is VCL and VCL only exists on Windows (Vcl.Forms does ' +
    'not compile for %s). For cross-platform with a UI use FMX; without ' +
    'a UI, a console app.';

  SF_CFG_HAZARD_PROPERTY_FUNCTION =
    'a static MSBuild property function (may read files or load code during evaluation)';

  SF_CFG_HAZARD_TASK_FMT =
    'a <%s> task (executes a program or writes files during build)';

  SF_CFG_HAZARD_SHELL_COMMAND_FMT =
    'a non-empty <%s> shell command';

  SF_CFG_HAZARD_IMPORT_UNC_FMT =
    'an <Import> from a UNC path (%s)';

  SF_CFG_HAZARD_IMPORT_PROFUNDO_FMT =
    'an <Import> chain too deep to verify (%s)';

  SF_CFG_HAZARD_IMPORT_NO_VERIFICABLE_FMT =
    'an <Import> whose path cannot be verified (%s)';

  SF_CFG_HAZARD_IMPORT_NO_ESTA_FMT =
    'an <Import> of a file that is not there to be checked (%s)';

  SF_CFG_HAZARD_IMPORT_ILEGIBLE_FMT =
    'an <Import> that cannot be read to be checked (%s)';
  { La puerta de leer (Lsp.Puertas.LeeTexto): un Import que no es del IDE y
    cae FUERA de las raices no se lee para escanearlo - se leia, y limpio, el
    build lo cargaba de alli (decisions/puertas-diseno-2026-10-09). }
  SF_CFG_HAZARD_IMPORT_FUERA_FMT =
    'an <Import> of a file outside the workspace (%s): the build would load ' +
    'it from there';

  SF_CFG_HAZARD_POR_IMPORT_FMT =
    '%s, brought in by <Import> "%s"';

  { LISTA BLANCA del build compile-only (Lsp.Dproj.ElementoNoAdmitido,
    1.21.2): un elemento que no es de la estructura de un proyecto se niega
    por su nombre y el de su padre; una tarea conocida (DANGER_TASKS), por
    el suyo (SF_CFG_HAZARD_TASK_FMT). }
  SF_CFG_HAZARD_ELEMENTO_FMT =
    'a <%s> element inside <%s>, which is not part of what a compile-only ' +
    'build understands (under <Project>: PropertyGroup, ItemGroup, Import, ' +
    'ProjectExtensions and Target; inside a <Target>: Message, Warning, ' +
    'Error, CallTarget, OnError and ItemGroup)';

  { ...y el de lo que pone un valor mientras el build corre, un PropertyGroup dentro de un <Target> o el
    <Output> de una tarea, con su porque y la salida (1.39) }
  SF_CFG_HAZARD_VALOR_EN_TARGET_FMT =
    'a %s inside a <Target>: a value set while the build runs cannot be ' +
    'checked before it (put it in a <PropertyGroup> under <Project>, where ' +
    'it can be)';

  SF_CFG_HAZARD_RAIZ_FMT =
    'a <%s> root element where <Project> should be';

  { Un atributo de la raiz <Project> que no es de la lista blanca (Lsp.Dproj.ATRIBUTOS_DE_PROJECT:
    lo que escribe el IDE). %s = el atributo (4S1 de la ronda 4 de la 1.35) }
  SF_CFG_HAZARD_ATRIBUTO_RAIZ_FMT =
    'a %s attribute on <Project>: it changes what msbuild runs or which values it ' +
    'takes (the IDE writes only xmlns there)';

  { Un fichero del proyecto sin raiz <Project> para este recorrido: msbuild puede leerlo de otra
    forma (otra codificacion) y ver lo que el no ve (ronda 6 de la 1.35) }
  SF_CFG_HAZARD_SIN_RAIZ =
    'no <Project> root element this check can read: msbuild may read the file in another ' +
    'encoding and see what this check does not (save it as UTF-8, as the IDE does)';

  { Un fichero del proyecto que declara un encoding que no es el del IDE (utf-8): msbuild lo leeria
    en el y el escaneo en otro (5S3 de la ronda 5 de la 1.35). %s = el encoding declarado }
  SF_CFG_HAZARD_ENCODING_FMT =
    'an XML declaration with encoding="%s": msbuild would read the file in that encoding and ' +
    'this check in another (the IDE writes only utf-8)';

  { XML que el recorrido (Lsp.Dproj.ElementosDe) no puede seguir: lo que no
    se deja comprobar no se aprueba (msbuild tampoco lo compila). %s = el
    detalle (SF_CFG_XML_*). }
  SF_CFG_HAZARD_XML_FMT =
    'XML that cannot be followed (%s)';

  SF_CFG_XML_CIERRE_FMT =
    '</%s> closes <%s>';

  SF_CFG_XML_CIERRE_SIN_APERTURA_FMT =
    '</%s> closes nothing';

  SF_CFG_XML_SIN_CERRAR_FMT =
    '<%s> is never closed';

  SF_CFG_XML_SIN_NOMBRE =
    'a tag without a name';

  SF_CFG_XML_SIN_FIN_FMT =
    'the <%s> tag never ends';

  { Opciones LIBRES al compilador (1.21.2): van tal cual a la linea de
    ordenes de dcc o brcc32, y un texto libre no se juzga: se niegan, salvo
    para el proyecto de confianza (AllowBuildScripts), como las tareas. }
  SF_CFG_HAZARD_OPCIONES_FMT =
    'a non-empty <%s> (free text handed to the compiler''s command line)';

  { LocalCommand/RemoteCommand de un DeployFile del .deployproj: una linea de
    ordenes que el Deploy entrega a un ejecutor (en local, o en la maquina
    destino por PAServer). Texto libre del agente hacia un ejecutor: HazardScan
    la niega si no esta vacia (V1 de la 1.23; el agente pide operaciones, nunca
    ejecuta). Lo que generamos va vacio (plantilla del manifiesto). }
  SF_CFG_HAZARD_DEPLOY_CMD_FMT =
    'a non-empty <%s> (a command the deploy hands to an executor: locally, or ' +
    'on the target machine through PAServer)';

  { Una propiedad APK_* en el proyecto (o en lo que importa): son de los
    targets del paquete de Android del IDE y ningun proyecto escribe una; mueven
    adonde el Deploy de Android escribe y lo que vacia antes (2-dic-2026,
    revisores de la 1.30.1). HazardScan la niega por su nombre. }
  SF_CFG_HAZARD_APK_FMT =
    'a <%s> (a property of RAD Studio''s Android package targets, which a ' +
    'project never sets: it moves the folder an Android Deploy writes into and ' +
    'empties first. Remove it - delphi_config command=remove-property takes it ' +
    'out of a .dproj wherever it is -; the package goes under the output directory)';

  { Un <ProjectName> que no es el nombre del proyecto ni un nombre de carpeta
    (NombreRompeCampoDePaclient): los targets de despliegue del IDE lo toman
    por CARPETA ($(APK_FolderName), que CleanAndroidApkRootDir borra; el
    $(RemoteDirToClean) de paclient). Con ..\..\solo entre el import de los
    targets de Delphi y el del .deployproj, un Deploy de Android borro una
    carpeta de solo lectura de la raiz (4-dic-2026, revisor del paisaje de la
    1.31; sonda_apk_nombre4). HazardScan lo niega. }
  SF_CFG_HAZARD_PROJECTNAME_FMT =
    'a <ProjectName> of "%s" (RAD Studio''s deploy targets take it as a FOLDER - ' +
    'the Android package folder a Deploy empties first, the one paclient cleans ' +
    'on the target -, and it is not the project''s name nor a plain folder name. ' +
    'Write the project''s name there)';
  { ...y uno que es de los que el servidor guarda en el destino para si (el del nodo de escritorio,
    la forma de la carpeta de los trabajos de otro proyecto): Lsp.JuecesDeArgumentos }
  SF_CFG_HAZARD_PROJECTNAME_RESERVADO_FMT =
    'a <ProjectName> of "%s", a folder this server keeps for itself on every target (its desktop ' +
    'node, or the jobs folder of another project) - a Deploy cleans the $(PROJECTNAME) folder on the ' +
    'target. Write the project''s name there';

  // Textos que estaban en linea en Lsp.ProjectUnits.pas (el resto, 27-sep-2026)
  SF_USES_EL_FICHERO =
    '(the file)';

  SF_USES_DCCREFERENCE_DEL_DPROJ =
    ', DCCReference of the .dproj';

  SF_USES_REAPUNTADAS_FMT =
    '  re-pointed: %s';

  SF_USES_NO_ENCONTRADAS_WORKSPACE_FMT =
    '  not found in the workspace: %s';
  { ...y, en un proyecto, el caso que no se busca: el fichero que cambio de nombre }
  SN_ARREGLA_RENOMBRADAS =
    '  [CFG-189] They are looked for by file name: one you RENAMED is not found. Write its new name and path in its entry of the ' +
    '.dpr or .dpk (delphi_edit); then, for the .dproj, add-unit with the new .pas and remove-unit with the old one.';

  // Textos que estaban en linea en Mcp.Tools.Components.pas (el resto, 27-sep-2026)
  SF_COMP_NO_EXISTE =
    '  (does not exist)';

  SF_COMP_REGISTRADO_EN_FMT =
    '  %s   (registered in: %s)';

  SF_COMP_DESHABILITADO =
    ' (DISABLED)';

  SF_COMP_CON_FILTRO_FMT =
    ' with "%s"';

  SF_COMP_DESHABILITADOS_FMT =
    ' (%d disabled)';

  // Textos que estaban en linea en Mcp.Tools.Vault.pas (el resto, 27-sep-2026)
  SF_VAULT_CONTENIDO =
    'content';

  SF_VAULT_NOMBRES =
    'names';

  { MatchesMask casa el nombre ENTERO: sin un * en el patron solo sale ese nombre
    exacto (11-dic-2026: el test completo de la 1.33.0 busco "test-1330" y no
    encontro test-1330-completo.md, y VAULT-013 no le decia por que) }
  SF_VAULT_SOLO_NOMBRES_NOTAS =
    ' Only the note NAMES were searched, and a glob matches a WHOLE name ' +
    '(*part* for a piece of one); to search inside the text, repeat with ' +
    'target=content.';

  SF_VAULT_PAGINA_FMT =
    ' of %d, from offset=%d';

  SF_VAULT_SIGUIENTE_FMT =
    ' - the next page is offset=%d';

  SN_VAULT_CABECERA_NOTA_FMT =
    '[VAULT-039] # %s (%d lines)';

  { %0:s: la carpeta del vault }
  SL_VAULT_SEMBRADO_FMT =
    'Vault: empty folder at "%0:s" seeded with the starter templates ' +
    '(rules, index, write guide and an example project). Edit MEMORY.md and ' +
    'VAULT-INSTRUCTIONS.md to make it yours.';
  { %0:s: la carpeta del vault; %1:s: el motivo }
  SL_VAULT_SIN_SEMBRAR_FMT =
    'Vault: could not create the starter vault at "%0:s" (%1:s).';
  SL_VAULT_APPEND_FMT =
    'vault_append: %s';

  SF_VAULT_TRAS_EL_ANCHOR =
    'after the anchor';

  SF_VAULT_AL_FINAL =
    'at the end';

  SF_VAULT_SIN_COPIA =
    '(no copy)';

  SL_VAULT_CREATE_FMT =
    'vault_create: %s';

  SL_VAULT_PATCH_FMT =
    'vault_patch: %s';

  // Textos que estaban en linea en Mcp.Vault.Session.pas (el resto, 27-sep-2026)
  SD_VAULT_PROMPT_TITLE =
    'Load the knowledge vault';

  // Textos que estaban en linea en Lsp.TestRunner.pas (el resto, 27-sep-2026)
  SF_TEST_USA_DUNITX =
    'uses DUnitX';

  SF_TEST_CONSOLA_NOMBRE_TEST =
    'console and the name says test';

  { %s = la unidad de DUnit que usa }
  SF_TEST_CONSOLA_USA_DUNIT_FMT =
    'console and uses DUnit (%s)';

  SF_TEST_CONSOLA_PASS_FAIL =
    'console (PASS/FAIL + ExitCode)';

  { Lo que dice "framework" cuando las cuentas salen del resumen de DUnit (su TextTestRunner) }
  SF_TEST_DUNIT =
    'DUnit (its console summary)';

  // Textos que estaban en linea en Mcp.Tools.Designer.pas (el resto, 27-sep-2026)
  SF_DSGN_BLOQUE_LINEAS_FMT =
    '%s (%s) lines %d-%d of %s:'#13#10 +
    '%s';

  { en el get de un componente o de un estilo, en lugar del hexadecimal de una imagen. Primera y ultima linea del
    fichero que no se ensenan, y los bytes }
  SN_DSGN_BINARIO_SIN_ENSENAR_FMT =
    '    [DSGN-287] lines %d-%d of the file are not shown: %d bytes of binary data in hexadecimal (an image, ' +
    'for one).';

  SF_DSGN_LADO_A_CERO_FMT =
    '%s: %s (%s) is %s x %s: with one side at zero it is not ' +
    'visible, even if the form loads';

  // un control sin Width/Height en el .dfm: el tamano de su constructor (lo
  // deja asi el insert de delphi_designer; antes se saltaba como no visual)
  SF_DSGN_TAMANO_DEL_CONSTRUCTOR_FMT =
    '%s: %s (%s) carries no Width/Height: it takes the size its ' +
    'constructor gives, which is not in the .dfm and is not measured here ' +
    '(command=preview shows it)';

  SF_DSGN_NO_LLEVA_EN_DFM_FMT =
    '%s: %s (%s) has no %s in the .dfm; with align %s it is needed ' +
    'to know where it ends';

  SF_DSGN_NO_CABE_ALTO_FUERA_FMT =
    '%s (%s) does not fit entirely in "%s": of %d px of height only ' +
    '%d are visible, the rest is outside';

  SF_DSGN_NO_CABE_ALTO_FMT =
    '%s (%s) does not fit entirely in "%s": of %d px of height only ' +
    '%d are visible';

  SF_DSGN_NO_CABE_ANCHO_FMT =
    '%s (%s) does not fit entirely in "%s": of %d px of width only ' +
    '%d are visible';

  SF_DSGN_OCUPA_SE_SALE_FMT =
    '%s: %s (%s) spans from (%d,%d) to (%d,%d), and "%s" is only %d ' +
    'x %d: it sticks out and that part is not visible';
  { ...y en FMX: un contenedor NO recorta a sus hijos salvo con ClipChildren, y
    el renderizador lo dibuja entero por fuera (dirigido de Hermes de la 1.27,
    medido con un TButton fuera de un TPanel). Lo que de verdad se pinta lo dice
    la clase con los controles vivos (B11 de la 1.28: su UpdateRect y su
    AbsoluteClipRect): entera, se dibuja por encima; nada o un trozo, lo cortan.
    Mismos argumentos; el recortado, cuatro mas: lo pintado. }
  SF_DSGN_OCUPA_SE_SALE_FMX_FMT =
    '%s: %s (%s) spans from (%d,%d) to (%d,%d), and "%s" is only %d ' +
    'x %d: it sticks out and nothing clips it (no container with ' +
    'ClipChildren, nor the form): FMX draws that part over what is around it';
  SF_DSGN_OCUPA_SE_SALE_RECORTADA_FMX_FMT =
    '%s: %s (%s) spans from (%d,%d) to (%d,%d), and "%s" is only %d ' +
    'x %d: it sticks out, and only (%d,%d)-(%d,%d) of it is drawn - a ' +
    'container that clips its children (ClipChildren) or the form cuts the rest';
  SF_DSGN_OCUPA_SE_SALE_NADA_FMX_FMT =
    '%s: %s (%s) spans from (%d,%d) to (%d,%d), and "%s" is only %d ' +
    'x %d: it is outside, and none of it is drawn - a container that clips ' +
    'its children (ClipChildren) or the form leaves it out';

  SF_DSGN_AMBOS_ALCLIENT_FMT =
    '%s (%s) and %s (%s) are both alClient in "%s": the VCL ' +
    'gives the WHOLE rectangle to both, so they cover each other 100%%';

  SF_DSGN_SE_SOLAPAN_FMT =
    '%s (%s) and %s (%s) overlap in "%s": they share from ' +
    '(%d,%d) to (%d,%d), one covers the other';

  // donde esta escrito un control en los avisos de layout (DondeDeCaja): su linea
  // en el form, o su linea y el fichero que lo escribe (un frame en linea, un
  // ancestro). Seis avisos VCL escribian aun '(line %d)' a mano (revisor del
  // paisaje del cierre de la 1.26)
  SF_DSGN_EN_LINEA_FMT =
    'line %d';
  SF_DSGN_EN_LINEA_DE_FMT =
    'line %d of %s';

  SF_DSGN_NO_DICE_CUANTO_MIDE_FMT =
    '%s does not say how big it is (%d x %d): without the size of the ' +
    'form I cannot place anything';

  SF_DSGN_TEXTO =
    'text';

  SF_DSGN_BINARIO =
    'binary';

  // Textos que estaban en linea en Lsp.DesignerBin.pas (el resto, 27-sep-2026)
  SR_DSGN_NO_ES_DESIGNER_BINARIO =
    '[DSGN-043 INVALID_PARAM] Not a binary designer: it starts as text.';

  SR_DSGN_BINARIO_DANADO_FMT =
    '[DSGN-044 DENIED] Damaged BINARY designer, or not a .dfm: could not ' +
    'convert it to text (%s: %s). If this server ever wrote it, its ' +
    'copies are in the __delphi-patch trash next to it (delphi_list ' +
    'includetrash=true shows them).';


  SR_DSGN_NO_PUDE_CONVERTIR_BINARIO_FMT =
    '[DSGN-046 DENIED] Could not convert the text to a binary designer ' +
    '(%s: %s).';
  { to-binary con un NOMBRE no ASCII (de un objeto, su clase o una
    propiedad) en un form SIN BOM: el parser de forms de la RTL lo lee en
    ANSI y no lo lee - salia su EParserError 'Identifier expected' - y dcc
    si, guardandolo en UTF-8 (medido 9-oct, 4.1 de la 1.18.0). Con BOM el
    parser lo lee (TParser en UTF-8): solo sin el, y si el nombre esta en la
    linea que el parser nombra (R2 del revisor propio del punto 4 de la
    1.18.2). %s = el nombre, %d = su linea. }
  SR_DSGN_NOMBRE_NO_ASCII_BINARIO_FMT =
    '[DSGN-120 DENIED] %s (line %d) is a name with letters outside ASCII ' +
    'in a form saved in ANSI: the IDE''s form parser, the one to-binary ' +
    'uses, reads such a name only from a form saved as UTF-8 with a BOM ' +
    '(and the compiler then builds it, the name in UTF-8). Save the form ' +
    'as UTF-8 from the IDE, or rename it with ASCII letters, to convert ' +
    'it. Nothing was written.';
  { Un form de TEXTO en UTF-16 o UTF-32 (lo deja guardar el selector de
    codificacion del editor del IDE) NO lo carga el IDE: al reabrirlo, su
    disenador dice "Error creating form in Unit2.dfm: Invalid stream format"
    (medido por David el 24-oct-2026 con UTF-16 LE, UTF-16 BE y UTF-32), y
    dcc lo niega (RLINK32, E2161 con los cuatro, medido el 9-oct). La RTL lo
    dice por construccion: TestStreamFormat toma un $FF inicial por binario
    y FE FF / 00 00 FE FF por desconocido, y TParser niega todo BOM que no
    sea el de UTF-8. Decia "The IDE opens it": el servidor convertia el form
    antes de preguntar al parser (A28 de la 1.23). La nota, de quien escribe
    el TEXTO (delphi_edit, la tanda, el changeset), que es como se arregla a
    mano; los comandos del disenador lo niegan (DSGN-122). %s = el fichero,
    %s = su codificacion. }
  SN_DSGN_FORM_ANCHO_FMT =
    '[DSGN-121] NOTE: %s is a text form in %s, which the IDE''s form ' +
    'reader does not load: its designer answers "Invalid stream format" ' +
    'and the compiler refuses it too (E2161), both measured. delphi_designer ' +
    'command=to-text turns it into the text the IDE writes, backup first.';
  { ...y la negativa de los comandos del disenador que necesitan que el IDE
    lo cargue (lint, preview, to-binary, insert, set, delete): lo ha negado
    EL parser con sus bytes tal cual. %s = el fichero, %s = su codificacion,
    %s = lo que dijo el parser. }
  SR_DSGN_FORM_ANCHO_NO_CARGA_FMT =
    '[DSGN-122 DENIED] %s is a text form in %s, which the IDE''s form ' +
    'reader does not load ("%s"; its designer answers "Invalid stream ' +
    'format" and the compiler refuses it too, E2161 - both measured). ' +
    'Nothing was done: delphi_designer command=to-text turns it into the ' +
    'text the IDE writes, backup first; delphi_read and delphi_edit read ' +
    'and edit it as it is.';

  // 8.10 y 9.B de la 1.18.0: lo que dice EL parser del IDE
  // (Lsp.DesignerForma.ErrorDelParserDeForm), no una gramatica propia
  SN_DSGN_PARSER_FMT =
    '[DSGN-123] *** The IDE''s form parser does not read this file: "%s". ' +
    'Line %d: %s - the parser names the line where it NOTICED the ' +
    'problem, which can be the one after it. As it is, the IDE will not ' +
    'open the form and the program will not load it.';

  SR_DSGN_PARSER_NO_ESCRIBE_FMT =
    '[DSGN-124 INVALID_PARAM] Nothing was written: after this change ' +
    'the IDE''s form parser would not read %s: "%s" (line %d of the ' +
    'result: %s).';

  // 3b del censo de jueces (1.20.2): un form que EL parser del IDE lee, pero
  // no por lineas como lo escribe el IDE, que es como lo leen los lectores
  // de la casa (Lsp.DesignerBin.LineaQueElParserLeeDistinta). La negativa de
  // quien lo lee o lo escribe por lineas, y el aviso del lint
  SR_DSGN_FORMA_DISTINTA_FMT =
    '[DSGN-160 INVALID_PARAM] %s, line %d: %s - the IDE''s form parser ' +
    'reads this file, but not line by line in the shape the IDE writes, ' +
    'which is how this server reads and edits a form or a style: one ' +
    'object header, property, collection item or end per line; a value on ' +
    'more lines only when it is a list, a binary block or a string in ' +
    'pieces joined by +; a collection closed by end> on the line of its ' +
    'last end. It would take the wrong lines, so the file was not read or ' +
    'written. Write that line as the IDE does (delphi_edit); for a .dfm, ' +
    'delphi_designer to-binary and then to-text rewrite it whole in that ' +
    'shape, each with a backup.';
  SN_DSGN_FORMA_DISTINTA_FMT =
    '[DSGN-161] *** Line %d: %s - the IDE''s form parser reads this file ' +
    '(it loads), but not in the shape the IDE writes: one object header, ' +
    'property, collection item or end per line; a value on more lines only ' +
    'when it is a list, a binary block or a string in pieces joined by +; ' +
    'a collection closed by end> on the line of its last end. ' +
    'delphi_designer and delphi_styles read and edit a form line by line in ' +
    'that shape and refuse this one (DSGN-160), and the rest of this lint, ' +
    'which reads it the same way, waits for it too. Write that line as the ' +
    'IDE does; for a .dfm, delphi_designer to-binary and then to-text ' +
    'rewrite it whole in that shape.';
  // ...y lo que hay detras del end de la raiz, que no lee nadie
  SN_DSGN_DETRAS_DE_LA_RAIZ_FMT =
    '[DSGN-162] *** Line %d: %s - the IDE''s form parser stops at the end ' +
    'of the root object, above this line: from here on it reads nothing, ' +
    'and the IDE drops it when it saves the form. Usually an extra end ' +
    'closed the root early (what follows was meant to be inside it) or ' +
    'something was pasted after it. delphi_designer reads the root as the ' +
    'IDE does; the rest of this lint waits until those lines are fixed or ' +
    'removed (delphi_edit).';

  SR_DSGN_PREVIEW_PARSER_FMT =
    '[DSGN-126 INVALID_PARAM] Nothing was rendered: the IDE''s form parser ' +
    'does not read %s: "%s" (line %d: %s - where it NOTICED the problem, ' +
    'which can be the line after it). The IDE would not open it either; ' +
    'lint says the same, and delphi_edit fixes the line.';

  // props de insert y set (3.10 de la 1.18.0): 'Prop=valor;...'
  SR_DESIGNER_PROPS_VACIO =
    '[DSGN-127 INVALID_PARAM] props has no entries: it is "Prop=value" ' +
    'pairs separated by ";" (a ";" inside a quoted value does not split).';

  SR_DESIGNER_PROPS_PAR_FMT =
    '[DSGN-128 INVALID_PARAM] props, entry %d (%s) has no "=": each entry ' +
    'is Prop=value. Nothing was written.';

  SR_DESIGNER_PROPS_ENTRADA_FMT =
    '[DSGN-129 INVALID_PARAM] props, entry %d (%s): nothing was written - ' +
    'all or none. %s';

  SR_DESIGNER_PROPS_NAME_FMT =
    '[DSGN-130 INVALID_PARAM] props, entry %d is Name: a rename changes ' +
    'the unit too, so it goes alone (set prop=Name; or component= in ' +
    'insert). Nothing was written.';

  SR_DESIGNER_PROPS_DOBLE_FMT =
    '[DSGN-131 INVALID_PARAM] props names %s twice (entries %d and %d). ' +
    'Nothing was written.';

  SR_DESIGNER_PROPS_SOLO =
    '[DSGN-132 INVALID_PARAM] props is the whole set: it does not go with ' +
    'prop/value (one property) nor with parent (a move).';

  // TrozosDeEstado: un literal que se abre y no se cierra (revisor 2, M-A)
  SR_DESIGNER_COMILLA_SIN_CERRAR_FMT =
    '[DSGN-134 INVALID_PARAM] "%s" opens a quoted value and never closes ' +
    'it, so the rest of the list would be swallowed into it. Nothing was ' +
    'done: close the quote (a quote inside a quoted value is written twice) ' +
    'or write the value without quotes - a quote that does not START the ' +
    'value is just a letter (Caption=Don''t save).';

  // set before=/after=/index= (3.11 de la 1.18.0): el orden entre hermanos,
  // si el IDE lo guarda ahi (se le pregunta: Lsp.FormRender.ComoLoEscribeElIde)
  SR_DESIGNER_ORDEN_SOLO =
    '[DSGN-135 INVALID_PARAM] before, after and index are three ways to say ' +
    'where: give ONE of them, alone (no prop, value, props or parent - ' +
    'parent= moves it into another container first). Nothing was written.';
  SR_DESIGNER_ORDEN_EL_IDE_FMT =
    '[DSGN-136 INVALID_PARAM] %s cannot go %s: the IDE''s own writer - asked ' +
    'with the form loaded as the designer loads it - keeps the children of ' +
    '%s in this order: %s. That is what it would save, so this order would ' +
    'not hold (VCL writes graphic controls before windowed ones; an ' +
    'inherited form places a new component by its [n]...). An ''(unnamed X ' +
    '#n)'' entry is a child without a Name: index= counts it, before= and ' +
    'after= cannot name it. Nothing was written.';
  SR_DESIGNER_ORDEN_NO_HERMANO_FMT =
    '[DSGN-137 INVALID_PARAM] %s is in %s and %s is in %s: before and after ' +
    'order children of the SAME parent. To take it into another one, set ' +
    'parent= first. Nothing was written.';
  SR_DESIGNER_ORDEN_INDICE_FMT =
    '[DSGN-138 INVALID_PARAM] index=%d: %s has %d sibling(s) in %s (itself ' +
    'included), so index goes from 1 to %d. Nothing was written.';
  SR_DESIGNER_ORDEN_SI_MISMO_FMT =
    '[DSGN-139 INVALID_PARAM] %s cannot go before or after itself. Nothing ' +
    'was written.';
  SR_DESIGNER_ORDEN_SIN_CLASE_FMT =
    '[DSGN-140 INVALID_PARAM] %s cannot be ordered there: the renderer could ' +
    'not load the class %s (of %s) - no package that loads outside the IDE registers it, or ' +
    'it is a frame whose .dfm is not in the form''s folder -, so where the IDE ' +
    'would write it cannot be asked.';
  SR_DESIGNER_ORDEN_INCOMPLETO_FMT =
    '[DSGN-143 INVALID_PARAM] %s cannot be ordered there: the renderer loaded ' +
    'the form without %s (what it said: %s) - an ancestor it did not find ' +
    'next to the form, or a component its loader skipped -, so the IDE''s ' +
    'writer cannot say where it would put it.';
  // ...lo que anade quien de verdad niega por eso (set before=/after=/index=): insert y
  // set parent= escriben igual, y DSGN-145 decia "Nothing was written" de lo que acababa
  // de escribir (dirigido de Qwen de la 1.25.1)
  SF_DESIGNER_ORDEN_NADA_ESCRITO =
    ' Nothing was written. To place it anyway, move its block with delphi_edit: ' +
    'the file order is the order, and the IDE may keep it or change it when it ' +
    'saves the form.';
  SR_DESIGNER_ORDEN_CAMBIO_FMT =
    '[DSGN-144 INVALID_PARAM] %s changed while the IDE''s writer was being ' +
    'asked: nothing was written. Repeat the call.';
  SN_DESIGNER_ORDEN_YA_ESTA_FMT =
    '[DSGN-141] %s is already at position %d of %d in %s: nothing was changed.';
  { ...y uno alineado con before=/after= que ya esta ahi A LA VISTA, con el fichero sin mover: la
    respuesta decia "placed" (DSGN-241) sin cambiar nada (8-dic-2026, en vivo). %0:s el componente,
    %1:s donde (SF_DESIGNER_ORDEN_*_DE_FMT), %2:s el grupo a la vista }
  SN_DESIGNER_ORDEN_YA_ESTA_A_LA_VISTA_FMT =
    '[DSGN-244] %0:s is already %1:s on the form, among the controls aligned the ' +
    'same way (%2:s), and its place in the file stays as it is: nothing was changed.';
  SN_DESIGNER_ORDEN_NOTA =
    '[DSGN-142] Placed where the IDE''s own writer keeps it (asked before ' +
    'writing, with the form loaded as the designer loads it). The file order ' +
    'is the order the IDE keeps for these children - for controls their ' +
    'z-order, a later one drawn over an earlier one (in an inherited form, ' +
    'after the ancestor''s, unless a [n] places it among them); in a toolbar ' +
    'or a page control, their place -; the keyboard order is TabOrder, which ' +
    'this does not change.';
  { P6 de la 1.32.0: un control alineado por su posicion, colocado tambien a la vista.
    %0:s el componente, %1:s la direccion (SF_DESIGNER_DE_*), %2:s los demas que cambiaron de sitio
    a la vista (SF_DESIGNER_ORDEN_TAMBIEN_FMT, o nada): tres clientes Haiku de tres no veian en la
    nota que dos botones Align=Right cambiaban de extremo (8-dic-2026) }
  SN_DESIGNER_ORDEN_ALINEADO_FMT =
    '[DSGN-222] %0:s is aligned: controls aligned the same way in its parent are ' +
    'ordered on the form by their positions, not by the file, so their positions were ' +
    'set to follow the new file order, each where the IDE lays it out%2:s - ' +
    'alignedOrder lists them %1:s, as measured - and written as the IDE''s writer ' +
    'stores them.';
  SF_DESIGNER_ORDEN_TAMBIEN_FMT = ' (%s moved too, to follow it)';
  SF_DESIGNER_DE_ARRIBA_ABAJO = 'from top to bottom';
  SF_DESIGNER_DE_IZQUIERDA_A_DERECHA = 'from left to right';
  { %0:s el componente, %1:s como quedarian (o por que no se juzgo), %2:s el orden del fichero }
  SR_DESIGNER_ORDEN_ALINEADO_NO_FMT =
    '[DSGN-223 DENIED] %0:s is aligned by its position, and the controls aligned ' +
    'with it would not end up in their file order (%2:s) on the form: %1:s. ' +
    'Nothing was written.';
  { VCL: un grafico alineado detras de uno de ventana a la vista (un TSplitter entre dos paneles
    alLeft). El escritor guarda los graficos delante (DSGN-136) y el empate los llevaria al
    principio (revisor del diff de la 1.32.0, medido el 8-dic-2026). Con before=/after= el control
    se coloca por su posicion (DSGN-241); esto, con index=, que no nombra vecino (uno que no es del
    grupo: DSGN-242).
    %0:s el componente, %1:s el grafico (el mismo, si es el unico), %2:s el de ventana que tiene
    delante: "and S, a graphic control" se citaba a si mismo (revisor del diff de la 1.32.0) }
  SR_DESIGNER_ORDEN_ALINEADO_GRAFICO_FMT =
    '[DSGN-239 DENIED] %0:s is aligned by its position among controls aligned ' +
    'the same way that include graphic ones: %1:s stands after %2:s on the form, ' +
    'and the IDE writes graphic controls before window controls, so placing %0:s ' +
    'by the file order would move %1:s ahead of them. Nothing was written. Name the control aligned ' +
    'the same way that %0:s goes next to, with before= or after=: then it is ' +
    'placed there by its position, as dragging it does, and the others keep their ' +
    'order among themselves.';
  { ...y el vecino de before=/after= no es del grupo en este fichero (no se alinea igual, o es un
    heredado sin bloque aqui): DSGN-239 no lo nombraba y mandaba a before=/after=, lo que el agente
    acababa de hacer (revisor del diff de la 1.32.0). %0:s el componente, %1:s el vecino, %2:s el grupo }
  SR_DESIGNER_ORDEN_ALINEADO_VECINO_FMT =
    '[DSGN-242 DENIED] %0:s is aligned by its position among controls that include ' +
    'graphic ones, so before= and after= place it on the form next to the control they ' +
    'name, and %1:s is not one of the controls aligned the same way (%2:s). Nothing ' +
    'was written. Name one of those.';
  { ...y el juez de la carga no lo pudo realinear (decia DSGN-223, "their file order", de lo que
    no va por el fichero; revisor del diff de la 1.32.0). %0:s el componente, %1:s donde, %2:s por que }
  SR_DESIGNER_ORDEN_ALINEADO_POSICION_SIN_JUEZ_FMT =
    '[DSGN-243 DENIED] %0:s is aligned by its position among controls that include ' +
    'graphic ones, which the file order cannot place, and the IDE helper could not lay ' +
    'the form out with %0:s placed %1:s by its position (%2:s). Nothing was written.';
  { ...y lo colocado por su posicion no salio donde se pidio (no deberia: lo mide el juez de la
    carga). %0:s el componente, %1:s donde (SF_DESIGNER_ORDEN_*_DE_FMT), %2:s como quedarian,
    %3:s el orden pedido }
  SR_DESIGNER_ORDEN_ALINEADO_POSICION_NO_FMT =
    '[DSGN-240 DENIED] %0:s is aligned by its position among controls that include ' +
    'graphic ones, which the file order cannot place; placed %1:s by its position, ' +
    'they would end up %2:s on the form, not %3:s. Nothing was written.';
  { el exito de eso: %0:s el componente, %1:s donde, %2:s el grafico (el mismo, si es el unico), %3:s la direccion (SF_DESIGNER_DE_*),
    %4:s los que cruzo (SF_DESIGNER_ORDEN_PASA_FMT, o nada): cuatro clientes Haiku de seis leian el
    cambio de vecino del grafico como un salto que la nota callaba (8-dic-2026) }
  SN_DESIGNER_ORDEN_ALINEADO_POSICION_FMT =
    '[DSGN-241] %0:s is aligned by its position among controls aligned the same way ' +
    'that include graphic ones (%2:s, among window controls): the IDE writes graphic ' +
    'controls first in the file, so the file order cannot place them. %0:s was placed %1:s by ' +
    'its position, as dragging it does%4:s; the others keep their order among ' +
    'themselves (their positions move only to make room) - alignedOrder lists them ' +
    '%3:s, as measured.';
  SF_DESIGNER_ORDEN_PASA_FMT = ', moving past %s';
  { %0:s el componente, %1:s por que no se midio }
  SN_DESIGNER_ORDEN_ALINEADO_SIN_JUEZ_FMT =
    '[DSGN-224] %0:s is aligned by its position, and the IDE helper could not say ' +
    'where the controls aligned with it end up (%1:s): only the file order ' +
    'changed, which does not move them on the form.';
  // insert / set parent= cuando el juez del orden no contesta (3.11): se
  // escribe igual, el ultimo, y se dice
  // (con el motivo del juez, %s: decia siempre "el renderizador no cargo el form";
  // revisor de version de la 1.18.0)
  SN_DESIGNER_ULTIMO_SIN_JUEZ_FMT =
    '[DSGN-145] %s went in as the last child of %s: where the IDE''s own ' +
    'writer keeps it could not be asked - %s The IDE may move it among its ' +
    'siblings when it saves the form.';
  SF_DESIGNER_PADRE_FUERA_DEL_TEXTO_FMT =
    '%s is not in the text of the form.';
  { Un hijo SIN nombre en las listas del juez del orden (Lsp.DesignerEdit
    ClaveDeHijo): su clase y su numero entre los de esa clase sin nombre. No
    contaba, y un orden que el IDE no guarda respecto a el se escribia (B3 rev6
    de la 1.18.2). }
  SF_DESIGNER_SIN_NOMBRE_FMT = '(unnamed %s #%d)';
  { ...y un PADRE sin nombre: el juez pregunta por los hijos de un padre por su
    nombre; se buscaba por su clase y salia DSGN-143 "without TPanel". }
  SR_DESIGNER_ORDEN_PADRE_SIN_NOMBRE_FMT =
    '[DSGN-150 INVALID_PARAM] %s cannot be ordered: its parent (the %s at ' +
    'line %d) has no Name, and the IDE''s writer is asked about a parent''s ' +
    'children by its name. Nothing was written. Name the parent on its ' +
    'object line (delphi_edit, and its field in the class), or move the ' +
    'block with delphi_edit.';
  { ...y una REFERENCIA de before/after que es una de esas claves: no es un
    Name, y DSGN-078 mandaba a la lista de nombres (D5 de los revisores de
    cierre). %s = la clave, el componente que se ordena. }
  SR_DESIGNER_ORDEN_REF_SIN_NOMBRE_FMT =
    '[DSGN-151 INVALID_PARAM] %s is how the order lists name a child WITHOUT ' +
    'a Name (its class and its number among the unnamed of that class): it ' +
    'is not a Name, so before= and after= cannot point at it. To place %s ' +
    'next to it, use index= (the position among ALL the siblings, the ' +
    'unnamed ones counted), or give that component a Name first (delphi_edit ' +
    'on its object line, and its field in the class). Nothing was written.';
  SF_DESIGNER_ORDEN_DELANTE_DE_FMT = 'before %s';
  SF_DESIGNER_ORDEN_DETRAS_DE_FMT = 'after %s';
  SF_DESIGNER_ORDEN_EN_LA_POSICION_FMT = 'to position %d';
  SF_DESIGNER_ES_EL_FORM = 'nothing (it is the form itself)';

  // Restaura (Lsp.TodoONada): lo creado no se borra si algo no volvio (revisor
  // de la noche del 10-oct, A-1)
  SF_FOTO_LO_CREADO_SE_QUEDA =
    'left where it is: something that had to go back did not, and this ' +
    'file may be the only copy of it (the destination of a move whose ' +
    'origin could not be restored)';

  SF_DSGN_PARSER_FIN_DE_FICHERO =
    '(the end of the file)';
  // un error del parser que no nombra linea (un numero que no cabe)
  SF_DSGN_PARSER_SIN_LINEA =
    '(the parser names no line: look for the value its message quotes)';

  SR_DSGN_PARSER_YA_ROTO_FMT =
    '[DSGN-125 INVALID_PARAM] Nothing was written: %s is ALREADY ' +
    'unreadable by the IDE''s form parser, before this change: "%s" ' +
    '(line %d: %s). Fix that line first (delphi_edit), then repeat.';

  // Textos que estaban en linea en Lsp.DesignerBinding.pas (el resto, 27-sep-2026)
  // ("of the form file": decian ".dfm" tambien de un .fmx - medido el 14-oct
  // en un DSGN-021 de un form FMX, 1.18.3)
  SF_DSGN_REPITE_UN_NOMBRE_FMT =
    '%s (line %d of the form file) repeats a name already used in this form: ' +
    'loading it raises EComponentError';

  { Un componente sin campo publicado: lo crea TReader si su CLASE la nombra
    algun campo publicado de la cadena (GetFieldClass) o esta registrada
    (GetClass); si no, EClassNotFound (System.Classes, FindComponentClass). Se
    avisa cuando no se cumple ninguna de las dos: el registro lo dice la tabla
    (hecho R, lo que la unidad de la clase registra al ejecutar: FMX.Menus su
    TMainMenu, FMX.ListBox su TListBoxGroupHeader; Vcl.StdCtrls ninguno -
    medido el 18-oct-2026; cuatro Samples de Embarcadero salian como que no
    cargaban). Lo que registre el PROGRAMA por su cuenta no se ve.
    %s nombre, %s clase, %d linea, %s clase otra vez }
  SF_DSGN_CARGA_SIN_CAMPO_FMT =
    '%s: %s (line %d of the form file) has no published field. It loads - ' +
    'another published field of the class is of its class, or its unit ' +
    'registers it -, but the code cannot name it (E2003 Undeclared ' +
    'identifier): declare "%s: %s;" in the class if the code uses it';

  SF_DSGN_NO_TIENE_CAMPO_PUBLICADO_FMT =
    '%s: %s (line %d of the form file) has no published field, no published ' +
    'field of the class is a %s, and no unit of the installation registers ' +
    'that class when it runs (RegisterClass, RegisterClasses, ' +
    'RegisterFmxClasses): loading the form raises EClassNotFound unless the ' +
    'program registers it itself';

  { Su campo publicado es de otra clase que el objeto. El juez es el IDE: al escribir el form
    pide corregirlo, tambien si el campo es de una antepasada ("Field FormMain.Rectangle3 should
    be of type FMX.Objects.TCalloutRectangle but is declared as TRectangle. Correct the
    declaration?", medido con David el 17-dic-2026). Al cargar, TComponent.SetReference lo pone en
    el campo sin mirar su tipo (Field^ := Self, System.Classes): con una antepasada funciona; con
    una clase de otra linea el codigo lee la memoria de otra clase. %0:s nombre, %1:s su clase,
    %2:d linea, %3:s el tipo de su campo, %4:s la unidad de su clase si el uses no la tiene
    (SF_DSGN_CAMPO_SU_UNIDAD_FMT) o nada: el IDE no limpia los uses, y la nueva puede ser de
    otra unidad (David, 17-dic-2026) }
  SF_DSGN_CAMPO_DE_ANTEPASADA_FMT =
    '%0:s: %1:s (line %2:d of the form file) has its published field declared as %3:s, an ' +
    'ancestor of %1:s: it compiles and runs, and the IDE asks to correct it the next time it ' +
    'writes the form. Declare it as "%0:s: %1:s;"%4:s';
  SF_DSGN_CAMPO_DE_OTRA_CLASE_FMT =
    '%0:s: %1:s (line %2:d of the form file) has its published field declared as %3:s, and a ' +
    '%1:s is not a %3:s: the form loader puts it in that field without checking its type, so it ' +
    'compiles and loads, and code that uses %0:s as a %3:s reads another class''s memory. ' +
    'Declare it as "%0:s: %1:s;"%4:s';
  SF_DSGN_CAMPO_SU_UNIDAD_FMT =
    ' and add %0:s to the interface uses (delphi_edit adduses=%0:s section=interface), or the ' +
    'unit does not compile';
  // ...y si esta en el de la implementacion, el texto de insert (SF_DESIGNER_USES_EN_IMPL_FMT):
  // adduses no la pondria (una unidad no esta en las dos secciones). %s ese texto
  SF_DSGN_CAMPO_SU_UNIDAD_EN_IMPL_FMT =
    '; %s';

  { Un componente FMX cuya presentacion ESTILADA registra una unidad que la
    del form no usa (hecho U de la tabla: la initialization que hace
    TPresentationProxyFactory.Current.Register(TStringGrid, TControlType.Styled,
    ...), y que la unidad de la clase no arrastra). Compila y carga, y FMX
    pinta su aviso en lugar del control (FMX.Grid.pas: "Maybe it is necessary
    to add the FMX.Grid.Style module"; V69 de la 1.23.1). %s nombre, %s clase,
    %d linea, %s la unidad, %s el .pas, %s la unidad otra vez }
  SF_DSGN_SIN_UNIDAD_DE_PRESENTACION_FMT =
    '%s: %s (line %d of the form file) is drawn by the styled presentation ' +
    'that %s registers, and %s does not use that unit: the form compiles and ' +
    'loads, and FMX shows its warning in place of the control. Add it with ' +
    'delphi_edit adduses=%s, as the IDE does when the control is dropped, ' +
    'unless another unit of the program already uses it';

  { check-binding: una unidad de la cadena de la clase de un componente que el uses de la
    interfaz no tiene: el IDE la anade al guardar el form (W12 de la 1.35, medido con
    David); compila igual. %s la unidad, %s el .pas, %s nombre, %s clase, %d linea,
    %s la unidad otra vez }
  SF_DSGN_EL_IDE_LA_ANADE_FMT =
    '%s: the IDE adds it to the interface uses of %s when it saves the form (for ' +
    '%s: %s, line %d of the form file); it compiles either way. delphi_edit ' +
    'adduses=%s section=interface writes it now, as the saved file will have it';
  { ...y la que esta en el de la IMPLEMENTACION: el IDE la anade a la interfaz sin
    mirarla, y desde ese guardado la unidad no compila (E2004). %s la unidad, %s el
    .pas, %s nombre, %s clase, %d linea, %s la unidad dos veces }
  SF_DSGN_EL_IDE_LA_REDECLARA_FMT =
    '%s is in the implementation uses of %s, and the IDE adds it to the interface ' +
    'uses when it saves the form (for %s: %s, line %d of the form file): from that ' +
    'save on the unit does not compile (E2004 Identifier redeclared). Move it: ' +
    'delphi_edit removeuses=%s section=implementation, then adduses=%s ' +
    'section=interface';

  SF_DSGN_QUEDADO_SIN_VALOR_FMT =
    '"%s" (line %d of the form file) has been left without a value: the form ' +
    'file is not valid and the linker rejects it without telling you which ' +
    'line';

  SF_DSGN_NO_ESTA_EN_PUBLISHED_FMT =
    '%s = %s (line %d of the form file): %s exists but is NOT in published; ' +
    'the form loader only sees published methods, so this blows up with ' +
    'EReadError when the window is created';

  SF_DSGN_METODO_NO_DECLARADO_FMT =
    '%s = %s (line %d of the form file): the method %s is not declared';

  { un manejador con otra firma o de clase (C7 de la 1.29): %s el motivo, un
    SF_MANEJADOR_ }
  SF_DSGN_OTRA_FIRMA_FMT =
    '%s = %s (line %d of the form file): %s; it compiles and loads, and when ' +
    'the event fires the method gets other parameters';

  SF_DSGN_CAMPO_SIN_OBJETO_FMT =
    '  published field with no object in the designer: %s';

  // Textos que estaban en linea en Lsp.Styles.pas (el resto, 27-sep-2026)
  SR_STYLE_NINGUN_ESTILO_STYLENAME_FMT =
    '[STYLE-036 NOT_FOUND] There is no style with StyleName ''%s'' in %s. ' +
    'See the names with command=view.';
  { ...y el nombre es el de un objeto SIN StyleName: FMX tira ese nombre al
    cargar un estilo (TStyleReader.SetName), nadie lo encuentra (informe de
    Hermes, 1.18.2: 'inherited cardstyle: TLayout'). }
  SR_STYLE_SOLO_NOMBRE_FMT =
    '[STYLE-047 NOT_FOUND] There is no style with StyleName ''%s'' in %s: ' +
    '''%s'' is the name of the object at lines %d-%d, which has no ' +
    'StyleName, and FMX drops that name when it loads a style - nothing ' +
    'finds it. Give it the line StyleName = ''%s'' with delphi_textedit, and ' +
    'this command finds it.';

  SR_STYLE_NO_TIENE_UNA_PARTE_FMT =
    '[STYLE-037 NOT_FOUND] The style ''%s'' has no part ''%s'' (child=%s). ' +
    'command=get shows it whole.';

  SR_STYLE_BINARIO_NO_SE_GUARDA_FMT =
    '[STYLE-035 DENIED] %s is a BINARY .dfm on disk: it is read on the ' +
    'fly but not saved that way. Convert it to text with delphi_designer ' +
    'command=to-text and repeat.';

  // Textos que estaban en linea en Mcp.Tools.Styles.pas (el resto, 27-sep-2026)
  SF_STYLE_BLOQUE_LINEAS_FMT =
    '%s (%s) lines %d-%d of %s:'#10 +
    '%s';

  SF_STYLE_CAMBIADA =
    'CHANGED';

  SF_STYLE_ANADIDA =
    'ADDED';

  // Textos que estaban en linea en Mcp.Tools.FileOps.pas (el resto, 27-sep-2026)
  SF_FILE_SIGUE_AHI_DESPUES_BORRARLO =
    'still there after deleting it';
  { ...y lo que queda dentro, con lo que Windows lista pero no deja abrir:
    un borrado PENDIENTE, retenido por un handle de algun proceso (medido el
    19-oct-2026 en el NAS: un motor con una unidad abierta; 1.21.4). }
  SF_FILE_LO_QUE_QUEDA_FMT =
    ' Left inside: %s.';
  SF_FILE_Y_MAS_FMT =
    ' (and %d more)';
  SF_FILE_ENTRADA_RETENIDA_FMT =
    '%s [listed, but Windows will not open it: a pending delete, held open ' +
    'by some process - an engine of this server lets go on its own after ' +
    'EngineIdleMinutes]';

  // MOVE-017 (el form que no podia ir con la unit), MOVE-019 (el proyecto que
  // no se dejaba re-apuntar) y MOVE-010 (una unit solo a otro .pas) se
  // retiraron en la 1.23 (V19), con sus trozos: un move no re-apunta ni lleva
  // el par, y un fichero se renombra como lo haria el operador

  SN_FILE_SIN_COPIA_DESDE_PAPELERA =
    '  [FILE-040] (no backup: the source was already in the trash, and a ' +
    'copy of a copy is not made)';

  SF_STYLE_LINEAS_Y_FMT =
    '%d and %d';

  SR_MOVE_ERROR_AL_COPIAR_FMT =
    '[MOVE-011 INTERNAL] Copy failed: %s';

  { La copia a medias de una carpeta, en su bajada, cuando ni ella se deja
    quitar (otro proceso tiene un fichero suyo): se dice donde queda
    (decima revision). }
  SF_MOVE_BAJADA_QUEDA_FMT =
    'The partial copy could not be removed: it is in %s (delete it with ' +
    'delphi_delete once nothing holds it).';

  SR_MOVE_ERROR_AL_MOVER_FMT =
    '[MOVE-012 INTERNAL] Move failed: %s';

  SK_MOVE_MOVIDO_FMT =
    '[MOVE-013] MOVED'#10 +
    '  from: %s'#10 +
    '  to:   %s';

  SK_MOVE_COPIADO_FMT =
    '[MOVE-014] COPIED'#10 +
    '  from: %s'#10 +
    '  to:   %s';
  { %0:s: el destino; %1:s: la carpeta que quiza se queria. dest es la ruta
    FINAL: un fichero con extension a un dest sin ella crea un fichero con
    ese nombre, y el agente esperaba una carpeta (V139 de la 1.23.1) }
  SN_MOVE_DESTINO_SIN_EXTENSION_FMT =
    '[MOVE-025] dest is the final path, so the file is now %0:s, with no ' +
    'extension. If you meant a folder, dest=%1:s (parent folders are created).';
  { %0:s: el destino, una carpeta; %1:s: la ruta final que quiza se queria. Salia
    LSP-016, el de leer, que manda a delphi_list (V221 de la 1.24) }
  SR_MOVE_DEST_ES_CARPETA_FMT =
    '[MOVE-026 INVALID_PARAM] %0:s is a folder, and for a file dest is its final ' +
    'path. To put the file in that folder: dest=%1:s.';
  SN_MOVE_CARPETA_CREADA_FMT =
    '[MOVE-027] %s did not exist: it was created to receive dest (move and copy ' +
    'create the missing parent folders).';
  { %s: la carpeta de dest que no existia. Se creaba sin decirlo (P6 de la
    1.29.1, Hermes 8-nov; V158 de la 1.23 lo dijo solo dentro de MOVE-025) }

  // MOVE-015, MOVE-016 y MOVE-018 (la cabecera "unit X;" reescrita, o no) se
  // retiraron en la 1.23 (V19): un move o una copia no reescriben el fichero

  // Textos que estaban en linea en Lsp.Guard.pas (el resto, 27-sep-2026)
  SL_GUARD_WORKSPACE_JAIL_ROOTS_FMT =
    'Workspace jail (roots, %d): %s';

  SF_GUARD_RUTA_VACIA_O_RELATIVA =
    'empty or relative path';

  SF_GUARD_RUTA_INVALIDA =
    'invalid path';

  SF_GUARD_UNIDAD_O_RECURSO_ENTERO =
    'it is a whole drive or a whole network share';

  SF_GUARD_NO_DENTRO_DESECHABLE_FMT =
    'it is not inside a disposable folder (%s) and is not a temporary ' +
    'download';

  SF_GUARD_CONTIENE_LUGAR_PROTEGIDO_FMT =
    'it is or contains a protected location (%s)';

  // Textos que estaban en linea y se vieron al traducir (27-sep-2026)
  SF_MSGS_CABECERA_FMT =
    '===== MESSAGE %d/%d  (%s) =====';

  SF_DSGN_NO_EXISTE_SEGUN_FRAMEWORK_FMT =
    '"%s" does not exist in %s according to the framework (it publishes: %s)';

  { La lista de arriba llega cortada de la tabla ('...'): el enlace a la
    entera, con sus tipos (lo que no cabia era justo lo que buscaba el 27B
    de Hermes: TextSettings en un TLabel FMX, 1.20). }
  SF_DSGN_LISTA_ENTERA_FMT =
    ' - all, with their types: info classname=%s framework=%s';

  { Bajando por una propiedad objeto la instancia puede ser de un
    descendiente del tipo declarado (TLabel.TextSettings declara
    TTextSettings, que no publica nada, y guarda un TLabelTextSettings): el
    aviso es para lo que no publica nadie de la familia. }
  SF_DSGN_NO_EXISTE_EN_LA_FAMILIA_FMT =
    '"%s" does not exist in %s nor in any class that descends from it, ' +
    'according to the framework (between them they publish: %s)';

  { La propiedad de la OTRA plataforma (Lsp.DesignerMeta.PistaDelOtroMarco):
    la clase del mismo nombre del otro marco la publica. Va detras de los
    dos de arriba (set, insert, el lint); medido en Hermes, DSGN-087 de la
    1.20: Alignment en un TLabel FMX, Caption en un TButton FMX, Position.X
    en un TLabel VCL. Corta: va en cada linea del lint (medido: 300 lineas,
    +19 KB y +11 ms). }
  SF_DSGN_EN_EL_OTRO_MARCO_FMT =
    '. "%s" is what the %s %s publishes; this form is %s';

  { StyleLookup en un objeto FMX sin estilo (Lsp.DesignerMeta.PistaDeEstilo,
    D8 de la 1.29.3): como seguir. Con el DSGN-087 a secas, Hermes probo
    StyleName, que se escribe y no aplica nada (16-nov). Va en la misma
    linea que la negativa de set, insert y el lint }
  SF_DSGN_PISTA_ESTILO_FMT =
    '. A %s takes no part from the style: it draws itself with its own ' +
    'properties (Fill, Stroke...). StyleName only names an object inside a ' +
    'style and applies none; for a part of the .style use a class that has ' +
    'StyleLookup (TPanel, TLabel...)';

  SF_DSGN_NO_ES_VALOR_FMT =
    '"%s" is not a value of %s; valid: %s';

  SL_SYS_PARADO_FMT =
    '%s v%s: stopped';

  // La parada del HTTP con plazo (V58 de la 1.23): TerminateAllYarns de Indy
  // espera sin limite a una conexion que se cruzo con la parada, y la parada
  // se colgaba para siempre (medido con cdb). %d = los segundos del plazo
  SL_SYS_HTTP_PARADA_CON_PLAZO_FMT =
    'The HTTP server did not finish stopping in %d s (Indy waits without a ' +
    'limit for a connection that crossed the stop): the service goes on ' +
    'closing without it.';

  SF_LOG_BASE64_FMT =
    '[base64: %d chars]';

  SF_GUARD_ESCRIBIR_FMT =
    'write %s';

  SF_DSGN_LINEA_AVISO_FMT =
    '  line %d: %s  ->  %s';
  // el MISMO aviso en varias lineas (una propiedad de una clase, en cada componente
  // de esa clase): UNA entrada, cuantas y cuales (con tope, ConTope), sin repetir el
  // texto ni la linea citada (plan de la 1.35: 28 avisos iguales, ~12 KB, tras cada
  // set de un form). %d = cuantas; %s = las lineas; %s = el aviso
  SF_DSGN_LINEAS_AVISO_FMT =
    '  %d lines (%s)  ->  %s';
  // lo que dijo el lector del IDE sin una linea de ESTE fichero (de un
  // ancestro, de un frame, o sin componente: "Stream read error")
  SF_DSGN_LECTOR_SIN_LINEA_FMT =
    '  %s';
  // ...y lo que dijo de OTRO fichero que leia para cargar el form (un frame en
  // linea, un ancestro: Hermes, dirigido de la 1.26): ese fichero, su linea, el
  // texto de esa linea y lo que dijo; o, sin linea, el fichero y lo que dijo
  SF_DSGN_LINEA_AVISO_EN_FMT =
    '  %s line %d: %s  ->  %s';
  SF_DSGN_LECTOR_EN_FICHERO_FMT =
    '  %s: %s';
  // el motivo de DSGN-154 cuando el lector leyo el form SIN un ancestro
  // (PARTIAL=): sin el, cada 'inherited' dice "Ancestor for X not found", que
  // es de nuestra lectura y no del form (una vista FMX sin su maestro, medido
  // el 18-oct-2026). %s: el ancestro o el fichero que falto
  SF_DSGN_LECTOR_SIN_ANCESTRO_FMT =
    'it only reads this form together with its ancestors, and one was missing ' +
    '(%s: no .pas next to it says which class it inherits from, or that class ' +
    'has no file in this folder; an FMX view, <unit>.<View>.fmx, is read on ' +
    'top of <unit>.fmx when that unit''s .pas declares it with ' +
    '{$R *.<View>.fmx})';
  // el motivo de DSGN-154 cuando lo que el lector salto es de la RAIZ y de su
  // clase, no de la form (o el frame) en la que la lee (DSGN-157 en preview;
  // corpus del 18-oct-2026). %s la form o el frame, %s la clase de la raiz,
  // %s lo saltado
  SF_DSGN_LECTOR_RAIZ_NO_VISTA_FMT =
    'it reads the root of this form into a %s, and this root is a %s: what ' +
    'only that class has, it cannot load (%s)';
  { ...cuando lo que el lector se salto fue una excepcion que NO era suya (la
    clase, por la jerarquia de la RTL: no EFilerError ni EParserError): la
    lanzo el codigo de un componente en ESTE entorno - IBX sin gds32.dll, un
    TActionManager sin su unidad de estilo, un AV de un bpl (corpus del
    18-oct-2026) -, no la lectura de una linea. %s clase: lo que dijo }
  SF_DSGN_LECTOR_DEL_CODIGO_FMT =
    'it skipped an exception that is not a reader error (%s): the code of a ' +
    'component in this environment raised it - a library it needs, a unit the ' +
    'program must use -, not a line of this file';
  { ...y cuando un componente elige sus PARTES por una clase que esta
    instalacion no tiene (ItemAppearanceClassName de un TListView: la registra
    una unidad del PROYECTO, que el lector no carga; corpus del 18-oct-2026).
    %s el componente, %s la propiedad, %s la clase, %s lo saltado }
  SF_DSGN_LECTOR_CLASE_DEL_PROYECTO_FMT =
    '%s picks its parts by a class this server''s table does not have (%s = ' +
    '''%s'': the project, or a package without source, registers it, and ' +
    'the reader does not load it): what it skipped under it (%s) cannot be ' +
    'confirmed here';

  SF_DSGN_SIN_SUBPROPIEDADES_FMT =
    '"%s" (%s) has no subproperties';

  SF_DSGN_ES_UN_SET_FMT =
    '%s is a SET: the values go between brackets, e.g. [%s]';

  { Con sus elementos, como el de un enumerado (SF_DSGN_NO_ES_VALOR_FMT): sin
    ellos, Font.Style=[Underline] obligaba a saber fsUnderline de memoria
    (Hermes/Flash por Telegram, 17-oct-2026). }
  SF_DSGN_NO_ES_ELEMENTO_FMT =
    '"%s" is not an element of %s; valid: %s';

  // ---------------------------------------------------------------------
  // Las ETIQUETAS de los mensajes (decision de David, 27-sep-2026)
  // ---------------------------------------------------------------------
  { Cada mensaje del catalogo EMPIEZA por [AREA-NNN] o, si es un rechazo o
    un fallo, por [AREA-NNN RESULTADO] con el code que publica
    structuredContent (DENIED, NOT_FOUND, INVALID_PARAM, INTERNAL). Las
    baterias, los agentes y el propio servidor reconocen el mensaje por su
    id y no por su frase, asi el texto se puede cambiar sin romper nada; y
    el resultado lo DECLARA quien escribe el mensaje, en vez de que
    ToolsManager lo adivine leyendo el texto. Al PRINCIPIO (David, 27-sep):
    al final no se leia con fiabilidad -un mensaje de varias lineas, un %s
    con saltos, un mensaje metido en otro, el eco de un fichero que cita
    etiquetas-; al principio, la respuesta declara su resultado en sus
    primeros caracteres y lo que viene detras no puede estorbar. Un solo
    lector del formato, el de abajo; el de las baterias
    (mcp_cliente.ETIQUETA) lo vigila test_catalogo contra este. }
  MSG_TAG_REGEX = '\[([A-Z]{2,6}-\d{3})(?: (DENIED|NOT_FOUND|INVALID_PARAM|INTERNAL))?\]';

  { MsgFmt con unos argumentos que no cuadran con los % del mensaje. }
  { EL fallo interno de una tool: la excepcion que nadie espero, envuelta por
    ToolsManager. Era un literal alli, y Lsp.Guard lo reconocia por su texto. }
  SR_SYS_TOOL_FAILED_FMT =
    '[SYS-006 INTERNAL] Error executing tool: %s';
  { Una excepcion que nadie esperaba, con su clase y su mensaje: salia como
    'ERROR: ...', que ninguna regla reconocia, y la tool daba EXITO (visto
    27-sep en delphi_edit; y en delphi_styles igual). }
  SR_FALLO_INTERNO_FMT =
    '[SYS-009 INTERNAL] ERROR: %s: %s';

  // Otro proceso cambio un fichero de una operacion MIENTRAS corria (lo ve el escritor antes de pisarlo,
  // Lsp.Puertas.CambioDesdeLoConocido): se para ANTES de escribirlo - su escritura se penso contra otra
  // version, y combinarla seria una mezcla que nadie ha visto (F10 de la auditoria externa de la
  // 1.35, su invariante 2; decision del 20-dic-2026). La comparten el commit de un changeset y las
  // tandas de delphi_edit. [la ruta]
  SR_CAMBIADO_DURANTE_LA_ESCRITURA_FMT =
    '[SYS-047 DENIED] %s changed while this operation was running (another process: the IDE ' +
    'saving, another agent), so it stopped and did NOT write over it: that file is left as the ' +
    'other one left it. Read it again and repeat.';
  SR_FOTO_NO_VOLVIO_FMT =
    '[SYS-018 DENIED] It failed halfway and the undo could NOT put ' +
    'everything back: these files are NOT as they were before (each line ' +
    'says why):'#10 +
    '%s'#10 +
    'Look at them before anything else. What failed:'#10 +
    '%s';

  SF_FOTO_CAMBIADO_POR_OTRO =
    'someone else changed it after this operation wrote it; left as it ' +
    'is, so nothing of theirs was undone';

  { Restaura (Lsp.TodoONada): distinto de la foto sin que la operacion lo escribiera
    (F09 de la auditoria externa de la 1.35): se devolvia y se perdia lo ajeno. }
  SF_FOTO_NO_LO_ESCRIBIO =
    'another process changed it, and this operation had not written it; ' +
    'left as it is, so nothing of theirs was undone';
  { ...y lo que se contesta de esas rutas tras deshacer (TFotoDeFicheros.Deshaz): una NOTA, no un
    SYS-018 - la operacion no tiene constancia de haberlas escrito, asi que el agente no tiene que
    reparar nada, solo releer (P3 del revisor de la 1.36.1; el auditor de la 1.36.2: "nombrar la ruta
    y decir que se dejo intacto"). Dice lo que el servidor SABE, no "nunca": el destino de un move que
    no se pudo releer no se apunta (revisor del paisaje del punto 1 de la 1.37). Cada fila como las de
    SYS-018. }
  SN_FOTO_DEJADOS_FMT =
    '[SYS-048] Left as another process left them (this operation has no record of writing them, ' +
    'so as far as it knows nothing of yours is in them; read them again before going on):'#10 +
    '%s';
  { detras de la salida de un programa que el servidor mato por su plazo; %d los segundos }
  SN_PROCESO_CORTADO_FMT =
    '[SYS-049] CUT OFF by this server after %d s: the program had not finished, so its exit code is not ' +
    'an error of its own and what it was doing may be half done.';
  { %s = los ficheros que escribio la llamada y el IDE tiene con cambios sin guardar, separados por comas
    (Lsp.Puertas.NotaDeSinGuardarEnElIde, la pone el filtro de salida): cada uno, con la hora de su copia }
  SF_SIN_GUARDAR_DESDE_FMT = '%s (its copy of %s)';
  SN_SIN_GUARDAR_EN_EL_IDE_FMT =
    #10#10'[SYS-050] The Delphi IDE keeps unsaved changes of %s: a person seems to have it half edited. What ' +
    'this call wrote is on disk, and their editor does not show it yet. Tell the person before they reload ' +
    'or save there: a reload loses their changes, a save loses yours.';
  { Los envoltorios de siempre, uno por forma: el motivo que trae otro
    sitio (una funcion que devuelve el porque, el mensaje de una excepcion)
    con la marca y el resultado de la respuesta. }
  SR_RECHAZADO_FMT =
    '[SYS-010 DENIED] %s';
  SR_ERROR_FMT =
    '[SYS-011 INVALID_PARAM] %s';
  SR_NO_EXISTE_FMT =
    '[SYS-012 NOT_FOUND] %s does not exist.' + SF_RUTA_NO_EXISTE_SALIDA;
  { Los dos de ToolsManager antes de llegar a la tool: una peticion sin
    nombre de tool o sin argumentos legibles, y una tool que no existe.
    Salian como 'Error:', o sea INTERNAL: no se rompio nada, la llamada
    estaba mal. }
  SR_SYS_INVALID_TOOL_PARAMS =
    '[SYS-013 INVALID_PARAM] Invalid tool parameters';
  SR_SYS_TOOL_NOT_FOUND_FMT =
    '[SYS-014 NOT_FOUND] Tool not found: %s';

  { [el primer desconocido, SF_SYS_UNKNOWN_TAMBIEN_FMT con los demas o '', los
    validos]. Nombraba solo el primero: de 171 SYS-015 de Hermes (12-20 nov),
    39 llevaban dos o mas desconocidos en la misma llamada (sin contar los
    alias de ApplyArgAliases), y cada uno costaba otro rechazo (D3 de la
    1.29.3) }
  SR_SYS_UNKNOWN_PARAM_FMT =
    '[SYS-015 INVALID_PARAM] Unknown parameter "%s"%s. Valid parameters: ' +
    '%s.';
  { %s = los otros desconocidos de la misma llamada, cada uno entre comillas }
  SF_SYS_UNKNOWN_TAMBIEN_FMT =
    ' (and also %s)';

  SR_SYS_MISSING_PARAM_FMT =
    '[SYS-019 INVALID_PARAM] Missing "%s": this tool requires it ' +
    '(tools/list names it in "required"). Nothing was done. If your ' +
    'client''s tool list does not show it, the server was updated after ' +
    'you connected: reconnect the MCP session, or read the current ' +
      'contract with delphi_help command=tool.';

  { ...y el que puede llegar por un ALIAS ([ConAlias]): tools/list no lo pone
    en "required" (C2 de la 1.29.4) y SYS-019 decia que si y mandaba a
    reconectar; el agente culpo a su cache (S1 de la 1.32, test completo de
    Hermes con qwen4-35b). [el nombre declarado, SF_SYS_MISSING_ALIAS_TAMBIEN_FMT
    con sus alias o ''] }
  SR_SYS_MISSING_ALIAS_PARAM_FMT =
    '[SYS-046 INVALID_PARAM] Missing "%s"%s: this tool requires it. tools/list ' +
    'does not put it in "required" because it may come under another name, and a ' +
    'schema cannot say "this one or that one": your tool list is not out of ' +
    'date. Nothing was done.';
  { %s = sus alias (Citados), de LA tabla (Lsp.AliasDeLaLlamada.AliasesDe). Lo
    lleva tambien cada valido de SYS-015, sin comillas como su lista (1.31.1) }
  SF_SYS_MISSING_ALIAS_TAMBIEN_FMT =
    ' (or %s)';

  SR_SYS_MISSING_METHOD_PARAM_FMT =
    '[SYS-026 INVALID_PARAM] Missing "%s": this method requires it. ' +
    'Nothing was done.';

  SR_FICHERO_OCUPADO_FMT =
    '[SYS-027 DENIED] Another process has the file open and does not ' +
    'share it (the IDE, a build, an antivirus...): close it or wait a ' +
    'moment, then repeat. Windows said: %s';

  { El error 5 de Windows, sin saber cual de sus tres causas es (la
    cuenta de ella la da MotivoDelSistema). Salia INTERNAL en unas tools
    y DENIED en otras (sexta revision). }
  SR_ACCESO_DENEGADO_FMT =
    '[SYS-028 DENIED] Windows refused access: %s. Usually one of three: ' +
    'it is marked read-only, another process holds it without sharing ' +
    'it, or this server''s account has no permission there. Repeating ' +
    'only helps in the second case.';

  { "arguments" que no es un objeto: se cambiaba en silencio por un objeto vacio y el
    agente leia "falta path" habiendolo mandado (dentro de un texto JSON,
    como lo mandan algunos puentes; sexta revision). }
  SR_SYS_ARGUMENTOS_NO_OBJETO_FMT =
    '[SYS-030 INVALID_PARAM] "arguments" has to be a JSON object ' +
    '({"path": ...}); it came as %s. Nothing was done.';
  SF_SYS_ARGS_TEXTO =
    'a string (a JSON encoded twice? send the object itself)';
  SF_SYS_ARGS_LISTA =
    'an array';
  SF_SYS_ARGS_OTRO =
    'a number or a boolean';

  { El atributo de SOLO LECTURA de un fichero que se iba a sustituir:
    se decia "otro proceso lo tiene, cierralo y repite" (EDIT-106) y el
    agente repetia para siempre (sexta revision, medido). }
  SR_SOLO_LECTURA_ATRIBUTO_FMT =
    '[SYS-029 DENIED] %s is marked READ-ONLY on disk (its read-only ' +
    'attribute is set). Nothing was written, moved or deleted. It is ' +
    'not a lock, so repeating will not help: the attribute has to be ' +
    'cleared first (this server does not clear it: it may be ' +
    'deliberate); to change its content meanwhile, work on a copy.';

  SR_SYS_METODO_NO_EXISTE_FMT =
    '[SYS-021 NOT_FOUND] Method "%s" does not exist here (or is not ' +
    'available).';

  { Un id que no es texto ni numero entero (1.5, 1e30, true, null, un
    objeto): 1.5 lanzaba dos veces y salia un 500 sin etiqueta; true o un
    objeto se tomaban por notificacion y el cliente esperaba para siempre
    (septima revision). MCP: el id no puede ser null. }
  SR_SYS_ID_NO_VALIDO =
    '[SYS-031 INVALID_PARAM] "id" has to be a string or a whole number ' +
    '(and not null). Nothing was done.';

  { "method" que no es texto: null buscaba el metodo "null" (septima
    revision). }
  SR_SYS_METODO_NO_TEXTO =
    '[SYS-032 INVALID_PARAM] "method" has to be the name of a method, ' +
    'as a string. Nothing was done.';

  { El protocolo 2026-07-28 (V60 de la 1.25): cada peticion lleva su version y
    las capacidades del cliente en su _meta, y por HTTP las repite en cabeceras. }
  SR_SYS_META_FALTA_FMT =
    '[SYS-035 INVALID_PARAM] This request has no "%s" in params._meta, which ' +
    'protocol 2026-07-28 requires on every request. Nothing was done.';

  SR_SYS_VERSION_NO_SOPORTADA_FMT =
    '[SYS-036 INVALID_PARAM] Protocol version "%s" is not supported here: ' +
    '2026-07-28 on every request, or the initialize handshake for the earlier ' +
    'ones. Nothing was done.';

  SR_SYS_CABECERA_FALTA_FMT =
    '[SYS-037 INVALID_PARAM] HTTP header %s is required on this request. ' +
    'Nothing was done.';

  SR_SYS_CABECERA_DISTINTA_FMT =
    '[SYS-038 INVALID_PARAM] HTTP header %s does not match the request body. ' +
    'Nothing was done.';

  SR_SYS_RECURSO_NO_EXISTE_FMT =
    '[SYS-022 NOT_FOUND] Resource "%s" does not exist (resources/list ' +
    'names the ones there are).';

  SR_SYS_RECURSO_ILEGIBLE_FMT =
    '[SYS-023 INTERNAL] Could not read resource "%s": %s';

  SR_SYS_JSON_INVALIDO =
    '[SYS-024 INVALID_PARAM] The request is not valid JSON.';

  SR_SYS_JSON_NO_OBJETO =
    '[SYS-025 INVALID_PARAM] A JSON-RPC request must be an object.';

  SE_SYS_SIN_REGISTRO =
    'The manager registry is not initialized.';

  SE_SYS_METODO_NO_ATENDIDO_FMT =
    'Method %s is not handled by %s.';

  SN_LIST_DIRS_CAPPED_FMT =
    '[LIST-013] Here are %d of %d folders. The next page is offset=%d.';

  { dirs=true sobre una carpeta sin subcarpetas y CON ficheros: contestaba
    total:0 y nada mas, y parecia vacia (Flash, ronda 3 del encargo del
    filtro de la 1.20: source\fmx, 281 ficheros, "no hay nada"). }
  SN_LIST_DIRS_SOLO_FICHEROS_FMT =
    '[LIST-014] No subfolder to show here, but %s: dirs=true lists folders ' +
    'only. Without it, delphi_list lists the files (pattern=* for all of ' +
    'them, not only the Delphi ones).';

  { dirs=true sizes=true: que cuenta cada cifra (informes de Fable, 26-nov-2026) }
  SN_LIST_SIZES =
    '[LIST-018] bytes is everything inside each folder; hiddenBytes, the part ' +
    'a file listing hides (build output, trash, the vault): to see it, pass that ' +
    'folder as root (includetrash=true for the trash).';

  SR_SYS_PARAM_VALUE_FMT =
    '[SYS-016 INVALID_PARAM] Parameter "%s": %s';

  SF_SYS_EXPECTED_WHOLE_FMT =
    'expected a whole number, got "%s".';

  SF_SYS_EXPECTED_TEXT =
    'expected a text (a JSON string), got a JSON array or object.';

  SF_SYS_NO_NEGATIVO_FMT =
    'a whole number that is not negative was expected, got "%s".';

  SF_SYS_EXPECTED_NUMBER_FMT =
    'expected a number, got "%s".';

  SF_SYS_EXPECTED_BOOL_FMT =
    'expected true or false, got "%s".';

  SF_SYS_INVALID_VALUE_FMT =
    'Invalid value "%s". Valid values: %s.';

  SF_SYS_OUT_OF_RANGE_FMT =
    'the number %s is outside the accepted range (%d..%d).';

  SR_SYS_UNAUTHORIZED =
    '[SYS-017 DENIED] Missing or invalid bearer token.';
  { El token es BUENO y su workspace esta cerrado (una proteccion que no se
    cargo, o sin raices): el 401 de SYS-017 mandaba a revisar un token que
    no estaba mal (J9 del revisor de cierre de la 1.18.2). %s = el nombre
    del workspace, que quien trae su token ya conoce. }
  SR_SYS_WORKSPACE_CERRADO_FMT =
    '[SYS-034 DENIED] The token is right: it is the one of [Workspace.%s], ' +
    'and that workspace is closed - one of its settings (a protection, its ' +
    'roots) did not load, and a workspace that cannot hold its protection ' +
    'admits nobody. It does not depend on your call: it is the operator''s ' +
    'to fix, and the startup log of the server names what.';
  SL_MSG_FORMAT_FMT =
    'Message %s: the arguments do not match its format (%s): "%s"';

{ Los ids de las etiquetas que trae AText, en orden. }
function MsgIds(const AText: string): TArray<string>;
{ El id de la etiqueta de un mensaje del catalogo; '' si aun no la lleva. }
function MsgTag(const AMsg: string): string;
{ True si AText trae la etiqueta del mensaje AMsg del catalogo. Se compara
  con el id que lleva LA CONSTANTE, asi que el id se escribe en un solo
  sitio: HasMsg(Respuesta, SK_EDIT_WRITTEN). }
function HasMsg(const AText, AMsg: string): Boolean;
{ El resultado que declara el mensaje que ABRE el texto (una respuesta
  entera, lo que devuelve una funcion, lo que trae una excepcion): el de la
  etiqueta con la que EMPIEZA; '' si no empieza por una o si esa no declara
  ninguno (un exito). Un JSON empieza por { y no declara nada: lo decide su
  campo error (ToolsManager). }
function MsgOutcome(const AText: string): string;

{ EL paso de todo mensaje del catalogo hacia fuera (David, 27-sep-2026:
  para poder traducir un dia el mensaje de cada constante). Hoy devuelve el
  texto tal cual; cuando haya traducciones las buscara aqui, por el id de
  su etiqueta, y ninguna llamada tendra que cambiar. }
function MsgText(const AMsg: string): string;
{ Lo mismo con los argumentos de Format. Si no cuadran con los % del
  mensaje, no revienta la tool con una excepcion de conversion: devuelve
  el mensaje sin formatear con el motivo detras, y lo anota en el log. }
function MsgFmt(const AMsg: string; const AArgs: array of const): string;
{ Una lista para un mensaje, o "(none)" si esta vacia: estaba escrito a mano
  siete veces (IfThen(X = '', SF_NINGUNO, X); octava revision). }
function ONinguno(const ALista: string): string;
{ Una cuenta para un mensaje, en singular o en plural: APar lleva las dos formas
  separadas por "|" ('%d hint|%d hints', 'once|%d times'), y N elige. Salia "1 hints"
  y "1 times" (BUILD-081, EDIT-140). Las palabras siguen en el catalogo. }
function MsgCuenta(const APar: string; N: Integer): string;
{ Unos nombres para un mensaje, cada uno entre comillas y separados por coma:
  "a", "b". Lo escribian a mano el serializador (los otros desconocidos de
  SYS-015) y, desde la 1.30, sus hermanos (S2 del revisor de la 1.29.3). }
function Citados(const ANombres: array of string): string;
{ ' (and also "x", "y")' con los OTROS desconocidos de una llamada o de una
  entrada, o '' si no hay: SYS-015 (el serializador) y los campos que no van de
  una entrada de edits, de items y de columns (Lsp.Json.ClaveQueNoVa). }
function TambienDesconocidos(const AOtros: array of string): string;
{ Una lista para un mensaje con TOPE: los ATope primeros, separados por
  ASeparador, y ' (and N more)' (SF_FILE_Y_MAS_FMT) si hay mas. La forma estaba
  escrita a mano en cuatro sitios (Lsp.Mudanzas: las referencias que cruzan y
  las ilegibles; Mcp.Tools.FileOps: los choques de un destino y lo que queda en
  una carpeta), y STYLE-070, que desde la 1.30.1 dice DONDE estan los estilos de
  las subcarpetas, iba a ser el quinto: los cinco pasan por aqui (David, 2-dic).
  AFmtMas es el texto del "y N mas" (un %d) de quien lo pide: el "y N mas"
  de una lista con tope lo componen solo ConTope y ConTopeEnLineas, que lo
  escribian a mano seis sitios mas con cuatro textos (las listas de nombres y
  los usos del disenador, los avisos y las notas del lint de un form, las
  pistas de un ancla, lo que se perderia en un restore: K3 del paisaje de la
  1.32.0). Cada uno conserva su texto; test_paisaje lo vigila. }
function ConTope(const AItems: array of string; const ASeparador: string; ATope: Integer;
  const AFmtMas: string = SF_FILE_Y_MAS_FMT): string;
{ La misma lista en LINEAS: las ATope primeras y, si hay mas, el "y N mas"
  (AFmtMas) como una linea mas, para quien las une o las devuelve por su
  cuenta. }
function ConTopeEnLineas(const AItems: array of string; ATope: Integer;
  const AFmtMas: string): TArray<string>;
{ Unas lineas (0-based) como las lee el agente: 1-based, "4, 6". Lo dicen las
  negativas de un ancla repetida (Lsp.Patch). Vive con los compositores de listas
  (ConTope): estaba en Lsp.Patch, solo para ella. }
function ListaDeLineas(const AIdx: TArray<Integer>): string;
{ Una fecha o una hora para quien la lee (una respuesta, un mensaje, un fichero que
  vuelve a leerse), con los separadores FIJOS: en FormatDateTime ":" es el separador
  de hora de Windows y "/" el de fecha, y en otro idioma salian otros; DateTimeToStr
  ponia ademas el orden de la region (revisores del paisaje de la 1.30: once sitios).
  AFormato, uno de FORMATO_FECHA_HORA / _MINUTO / FORMATO_FECHA / FORMATO_HORA. }
const
  FORMATO_FECHA_HORA = 'yyyy-mm-dd hh:nn:ss';
  FORMATO_FECHA_HORA_MINUTO = 'yyyy-mm-dd hh:nn';
  FORMATO_FECHA = 'yyyy-mm-dd';
  FORMATO_HORA = 'hh:nn:ss';
function FechaParaAgente(AFecha: TDateTime; const AFormato: string = FORMATO_FECHA_HORA): string;
{ EL paso de una CAUSA por un envoltorio del catalogo (RECHAZADO: %s,
  error: %s, Error executing tool: %s...): si la causa ya es un mensaje
  que declara su resultado, sale tal cual (envolverla le quitaria la
  etiqueta y el resultado cambiaria: un <Exec> en delphi_test pasaba de
  DENIED a INVALID_PARAM); si no, se envuelve. Con AArgs, los argumentos
  del envoltorio cuando no son solo la causa (clase + mensaje). }
function MsgEnvuelve(const AMsg, ACausa: string): string; overload;
{ La negativa de un fallo del SISTEMA por su causa: ocupado (SYS-027),
  acceso denegado (SYS-028); '' si no es de esos. La usan los envoltorios
  y quien tiene el codigo de Windows en la mano (el rename de AtomicWrite). }
function MotivoDelSistema(const ACausa: string): string;
{ El TEXTO de un campo JSON que tiene que ser una cadena: '' si falta, es
  null o no es texto. El .Value de un null es 'null' y el de un numero su
  cifra: "method": null buscaba el metodo "null", "name": null la tool
  "null", y dos clientInfo.name null compartian la sesion "null" (buzon,
  papelera, confinamiento; septima revision). UN lector para los campos
  que manda el cliente. }
function CampoDeTexto(const AObj: TJSONValue; const ANombre: string): string;
function MsgEnvuelve(const AMsg, ACausa: string;
  const AArgs: array of const): string; overload;

{ Un envoltorio que CUENTA una causa (una tanda o un commit que se deshizo,
  un rename que no paso): el texto es el del envoltorio, pero el RESULTADO
  es el de la causa - una tanda que cae porque un ancla no esta es
  NOT_FOUND, no el DENIED del envoltorio (revision 27-sep-2026). Sin
  resultado en la causa, se queda el del envoltorio. }
function MsgConCausa(const AMsg, ACausa: string;
  const AArgs: array of const): string;
{ "El que llama se equivoco": una EArgumentException, que es como el
  deserializador dice que la llamada esta mal - salvo EArgumentOutOfRange-
  Exception, que la RTL hereda de ella y es un indice fuera de rango DENTRO del
  servidor, lo inesperado. UN lector para los dos que lo preguntan (el gestor
  de tools y el procesador JSON-RPC: la regla estaba escrita en uno solo;
  verificacion de la tercera ronda). AExcepcion es una Exception. }
function EsFalloDelLlamador(AExcepcion: TObject): Boolean;
{ Lo que sale de una excepcion CAPTURADA: si su mensaje ya declara un
  resultado (un SR_ lanzado a proposito: el que llama se equivoco, algo no
  existe), sale tal cual; si no, es lo inesperado - INTERNAL, con la clase.
  Un criterio para todos los "on E: Exception": cada tool envolvia con un
  generico distinto y la misma causa salia DENIED, INVALID_PARAM o INTERNAL
  segun quien la cogiera (revision 27-sep-2026). }
function MsgExcepcion(const AClase, AMensaje: string): string;
{ Un rechazo: DENIED, NOT_FOUND o INVALID_PARAM. }
function EsRechazo(const AText: string): Boolean;
{ Cualquier resultado de error, INTERNAL incluido. }
function EsFallo(const AText: string): Boolean;
{ Una linea mas de una respuesta: EL separador de lo que se le contesta al
  agente (estaba escrito 17 veces, con #10 unas y con sLineBreak otras; V220). }
procedure AnadeLinea(var ATexto: string; const ALinea: string);
{ ...y la de lo que le paso a una ruta, sangrada: la de SYS-018 y la de un
  aviso de un lote. }
procedure AnadeLineaDeRuta(var ATexto: string; const ARuta, AMotivo: string);
{ True si AText EMPIEZA por la etiqueta de la constante AMsg: "este
  resultado ES ese mensaje" (un eco que venga detras no cuenta). }
function EsMsg(const AText, AMsg: string): Boolean;
{ El texto SIN la etiqueta que lo abre (ni el blanco de detras): para mirar
  como sigue un mensaje, p. ej. la marca *** de un aviso del motor. }
function MsgCuerpo(const AText: string): string;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.RegularExpressions,
  MCPServer.Logger,
  Lsp.Regex;

function MsgIds(const AText: string): TArray<string>;
begin
  Result := [];
  for var M in TRegEx.Matches(AText, MSG_TAG_REGEX) do
    Result := Result + [M.Groups[1].Value];
end;

function MsgTag(const AMsg: string): string;
var
  Ids: TArray<string>;
begin
  Ids := MsgIds(AMsg);
  if Length(Ids) > 0 then
    Result := Ids[0]
  else
    Result := '';
end;

function HasMsg(const AText, AMsg: string): Boolean;
var
  Tag: string;
begin
  Result := False;
  Tag := MsgTag(AMsg);
  if Tag <> '' then
    for var Id in MsgIds(AText) do
      if Id = Tag then
        Exit(True);
end;

function MsgOutcome(const AText: string): string;
var
  M: TMatch;
begin
  Result := '';
  // la etiqueta que ABRE el texto, y solo esa: lo que venga detras (un
  // mensaje anidado, un eco, un fichero leido) no declara nada
  M := TRegEx.Match(AText, '^\s*' + MSG_TAG_REGEX);
  // el resultado es un grupo opcional: GrupoDe (Lsp.Regex)
  Result := GrupoDe(M, 2);
end;

function MsgText(const AMsg: string): string;
begin
  Result := AMsg;
end;

function ONinguno(const ALista: string): string;
begin
  if ALista.Trim = '' then
    Result := MsgText(SF_NINGUNO)
  else
    Result := ALista;
end;

function Citados(const ANombres: array of string): string;
begin
  Result := '';
  for var N in ANombres do
    Result := Result + IfThen(Result <> '', ', ') + '"' + N + '"';
end;

// el "y N mas" de una lista de ACuantos con tope ATope, o '' si cabe entera:
// LA cuenta de ConTope y de ConTopeEnLineas
function MasDelTope(ACuantos, ATope: Integer; const AFmtMas: string): string;
begin
  if ACuantos > ATope then
    Result := MsgFmt(AFmtMas, [ACuantos - ATope])
  else
    Result := '';
end;

function ConTope(const AItems: array of string; const ASeparador: string; ATope: Integer;
  const AFmtMas: string): string;
begin
  Result := '';
  for var I := 0 to High(AItems) do
    if I < ATope then
      Result := Result + IfThen(I > 0, ASeparador) + AItems[I];
  Result := Result + MasDelTope(Length(AItems), ATope, AFmtMas);
end;

function ConTopeEnLineas(const AItems: array of string; ATope: Integer;
  const AFmtMas: string): TArray<string>;
begin
  Result := [];
  for var I := 0 to High(AItems) do
    if I < ATope then
      Result := Result + [AItems[I]];
  var Mas := MasDelTope(Length(AItems), ATope, AFmtMas);
  if Mas <> '' then
    Result := Result + [Mas];
end;

function ListaDeLineas(const AIdx: TArray<Integer>): string;
var
  I: Integer;
begin
  Result := '';
  for I in AIdx do
    Result := Result + IfThen(Result <> '', ', ') + IntToStr(I + 1);
end;

function FechaParaAgente(AFecha: TDateTime; const AFormato: string): string;
begin
  Result := FormatDateTime(AFormato, AFecha, TFormatSettings.Invariant);
end;

function TambienDesconocidos(const AOtros: array of string): string;
begin
  Result := '';
  if Length(AOtros) > 0 then
    Result := MsgFmt(SF_SYS_UNKNOWN_TAMBIEN_FMT, [Citados(AOtros)]);
end;

function MsgCuenta(const APar: string; N: Integer): string;
begin
  var P := Pos('|', APar);
  if P = 0 then
    Exit(MsgFmt(APar, [N]));
  if N = 1 then
    Result := MsgFmt(Copy(APar, 1, P - 1), [N])
  else
    Result := MsgFmt(Copy(APar, P + 1, MaxInt), [N]);
end;

function MsgFmt(const AMsg: string; const AArgs: array of const): string;
begin
  try
    // la etiqueta del mensaje va delante: un mensaje metido en otro por un
    // %s, o un dato que cite etiquetas, quedan DETRAS y no estorban (antes,
    // con la etiqueta al final, aqui se borraban... y con ellas las de los
    // datos: el eco de un ancla de Lsp.Texts salia mutilado)
    // con TFormatSettings.Invariant: un %f o un %n del catalogo saldria con la coma de
    // la region (hoy no hay ninguno: medido; revisor del paisaje de la 1.30)
    Result := Format(MsgText(AMsg), AArgs, TFormatSettings.Invariant);
  except
    on E: Exception do
    begin
      Result := MsgText(AMsg) + ' (' + E.Message + ')';
      TLogger.Error(Format(SL_MSG_FORMAT_FMT, [MsgTag(AMsg), E.Message, Copy(AMsg, 1, 60)]));
    end;
  end;
end;

function MsgEnvuelve(const AMsg, ACausa: string): string;
begin
  Result := MsgEnvuelve(AMsg, ACausa, [ACausa]);
end;

function EsFalloDelLlamador(AExcepcion: TObject): Boolean;
begin
  Result := (AExcepcion is EArgumentException) and
    not (AExcepcion is EArgumentOutOfRangeException);
end;

function CampoDeTexto(const AObj: TJSONValue; const ANombre: string): string;
var
  V: TJSONValue;
begin
  Result := '';
  if not (AObj is TJSONObject) then
    Exit;
  V := TJSONObject(AObj).GetValue(ANombre);
  if V is TJSONString then
    Result := TJSONString(V).Value;
end;

{ Un fichero que otro proceso tiene abierto sin compartir: la causa trae el
  texto del sistema (el de SysErrorMessage, en el idioma de Windows) y ningun
  resultado. Era INTERNAL en cada tool que lo cogia (verificacion de la
  tercera ronda): se reconoce AQUI, donde toda causa se envuelve. }
{ Lo que Windows dijo, en el mensaje con etiqueta que le toca, o '' si la
  causa no es de las suyas conocidas: EL clasificador de "el sistema no
  dejo". Solo reconocia 32 y 33; el 5 salia INTERNAL (SYS-006, MOVE-012). }
function MotivoDelSistema(const ACausa: string): string;
begin
  Result := '';
  if ACausa.Contains(SysErrorMessage(32).Trim) or   // ERROR_SHARING_VIOLATION
     ACausa.Contains(SysErrorMessage(33).Trim) then // ERROR_LOCK_VIOLATION
    Result := MsgFmt(SR_FICHERO_OCUPADO_FMT, [ACausa.Trim])
  else if ACausa.Contains(SysErrorMessage(5).Trim) then // ERROR_ACCESS_DENIED
    Result := MsgFmt(SR_ACCESO_DENEGADO_FMT, [ACausa.Trim]);
end;

function MsgEnvuelve(const AMsg, ACausa: string;
  const AArgs: array of const): string;
begin
  if not EsFallo(ACausa) and (MotivoDelSistema(ACausa) <> '') then
    Exit(MotivoDelSistema(ACausa));
  if EsFallo(ACausa) then
    Result := ACausa
  else
    Result := MsgFmt(AMsg, AArgs);
end;

function MsgConCausa(const AMsg, ACausa: string;
  const AArgs: array of const): string;
var
  O: string;
  M: TMatch;
begin
  Result := MsgFmt(AMsg, AArgs);
  O := MsgOutcome(ACausa);
  if O = '' then
    Exit;
  M := TRegEx.Match(Result, '^(\s*)' + MSG_TAG_REGEX);
  if M.Success then
    Result := M.Groups[1].Value + '[' + M.Groups[2].Value + ' ' + O + ']' +
      Copy(Result, M.Index + M.Length, MaxInt);
end;

function MsgExcepcion(const AClase, AMensaje: string): string;
begin
  Result := MsgEnvuelve(SR_FALLO_INTERNO_FMT, AMensaje, [AClase, AMensaje]);
end;

procedure AnadeLinea(var ATexto: string; const ALinea: string);
begin
  if ATexto <> '' then
    ATexto := ATexto + #10;
  ATexto := ATexto + ALinea;
end;

procedure AnadeLineaDeRuta(var ATexto: string; const ARuta, AMotivo: string);
begin
  AnadeLinea(ATexto, '  ' + ARuta + ': ' + AMotivo);
end;

function EsRechazo(const AText: string): Boolean;
begin
  Result := MatchStr(MsgOutcome(AText), ['DENIED', 'NOT_FOUND', 'INVALID_PARAM']);
end;

function EsFallo(const AText: string): Boolean;
begin
  Result := MsgOutcome(AText) <> '';
end;

function MsgCuerpo(const AText: string): string;
begin
  Result := TRegEx.Replace(AText, '^\s*' + MSG_TAG_REGEX + '\s*', '');
end;

function EsMsg(const AText, AMsg: string): Boolean;
var
  M: TMatch;
begin
  M := TRegEx.Match(AText, '^\s*' + MSG_TAG_REGEX);
  Result := M.Success and (MsgTag(AMsg) <> '') and (M.Groups[1].Value = MsgTag(AMsg));
end;

end.
